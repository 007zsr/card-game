extends RefCounted

const DEFAULT_SHAPE := "circle"
const DEFAULT_APPROACH_MODE := "range_edge"
const DEFAULT_RADIUS := 84.0
const RANGE_EPSILON := 1.0


static func build_config(point_data: Dictionary) -> Dictionary:
	var position := Vector2(point_data.get("position", Vector2.ZERO))
	var interaction_origin := Vector2(point_data.get("interaction_origin", position))
	var interaction_offset := Vector2(point_data.get("interaction_offset", Vector2.ZERO))
	var interaction_shape := str(point_data.get("interaction_shape", DEFAULT_SHAPE))
	var interaction_radius := float(point_data.get("interaction_radius", DEFAULT_RADIUS))
	var approach_mode := str(point_data.get("approach_mode", DEFAULT_APPROACH_MODE))
	var preferred_stop_point: Variant = point_data.get("preferred_stop_point", null)
	var interaction_size := Vector2(point_data.get("interaction_size", Vector2(interaction_radius * 2.0, interaction_radius * 2.0)))

	var resolved_preferred_stop_point: Variant = null
	if preferred_stop_point is Vector2:
		resolved_preferred_stop_point = Vector2(preferred_stop_point) + interaction_offset

	return {
		"point_id": str(point_data.get("point_id", "")),
		"target_type": str(point_data.get("target_type", "")),
		"origin": interaction_origin + interaction_offset,
		"shape": interaction_shape,
		"radius": interaction_radius,
		"size": interaction_size,
		"approach_mode": approach_mode,
		"preferred_stop_point": resolved_preferred_stop_point,
		"supports_auto_interact_on_click": bool(point_data.get("supports_click_auto_interaction", str(point_data.get("activation_mode", "arrival")) == "interact")),
		"supports_key_interact": bool(point_data.get("supports_key_interaction", str(point_data.get("activation_mode", "arrival")) == "interact")),
	}


static func is_in_range(world_position: Vector2, point_data: Dictionary) -> bool:
	var config := build_config(point_data)
	match str(config.get("shape", DEFAULT_SHAPE)):
		"rect":
			return _is_in_rect_range(world_position, config)
		_:
			return _is_in_circle_range(world_position, config)


static func solve_approach_point(world_position: Vector2, point_data: Dictionary) -> Vector2:
	var config := build_config(point_data)
	if is_in_range(world_position, point_data):
		return world_position

	match str(config.get("approach_mode", DEFAULT_APPROACH_MODE)):
		"preferred_stop_point":
			var preferred_stop_point: Variant = config.get("preferred_stop_point", null)
			if preferred_stop_point is Vector2:
				return preferred_stop_point
		_:
			pass

	match str(config.get("shape", DEFAULT_SHAPE)):
		"rect":
			return _solve_rect_boundary_point(world_position, config)
		_:
			return _solve_circle_boundary_point(world_position, config)


static func _is_in_circle_range(world_position: Vector2, config: Dictionary) -> bool:
	return world_position.distance_to(Vector2(config.get("origin", Vector2.ZERO))) <= float(config.get("radius", DEFAULT_RADIUS)) + RANGE_EPSILON


static func _is_in_rect_range(world_position: Vector2, config: Dictionary) -> bool:
	var origin := Vector2(config.get("origin", Vector2.ZERO))
	var half_size := Vector2(config.get("size", Vector2.ZERO)) * 0.5
	var rect := Rect2(origin - half_size, half_size * 2.0).grow(RANGE_EPSILON)
	return rect.has_point(world_position)


static func _solve_circle_boundary_point(world_position: Vector2, config: Dictionary) -> Vector2:
	var origin := Vector2(config.get("origin", Vector2.ZERO))
	var radius := float(config.get("radius", DEFAULT_RADIUS))
	var direction := world_position - origin
	if direction.length_squared() <= 0.0001:
		direction = Vector2.DOWN
	else:
		direction = direction.normalized()
	return origin + direction * radius


static func _solve_rect_boundary_point(world_position: Vector2, config: Dictionary) -> Vector2:
	var origin := Vector2(config.get("origin", Vector2.ZERO))
	var half_size := Vector2(config.get("size", Vector2.ZERO)) * 0.5
	var delta := world_position - origin

	if delta.length_squared() <= 0.0001:
		return origin + Vector2(0.0, half_size.y)

	var scaled_x: float = abs(delta.x) / max(half_size.x, 0.001)
	var scaled_y: float = abs(delta.y) / max(half_size.y, 0.001)
	if scaled_x >= scaled_y:
		return origin + Vector2(sign(delta.x) * half_size.x, clamp(delta.y, -half_size.y, half_size.y))
	return origin + Vector2(clamp(delta.x, -half_size.x, half_size.x), sign(delta.y) * half_size.y)
