extends Control

signal status_changed(message: String)

const MAP_INTERACTION_POINT_SCENE := preload("res://scenes/maps/map_interaction_point.tscn")
const InteractionTargetModel := preload("res://scripts/maps/interaction_target_model.gd")
const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")
const PLAYER_MARKER_SIZE := Vector2(22, 22)
const TARGET_MARKER_SIZE := Vector2(14, 14)
const PLAYER_SPEED := 250.0
const ARRIVAL_DISTANCE := 8.0

@onready var instruction_label: Label = $SceneLayout/InstructionLabel
@onready var map_frame: PanelContainer = $SceneLayout/MapFrame
@onready var map_viewport: Control = $SceneLayout/MapFrame/MapViewport
@onready var map_surface: ColorRect = $SceneLayout/MapFrame/MapViewport/MapSurface
@onready var obstacle_layer: Control = $SceneLayout/MapFrame/MapViewport/MapSurface/ObstacleLayer
@onready var point_layer: Control = $SceneLayout/MapFrame/MapViewport/MapSurface/PointLayer
@onready var target_marker: ColorRect = $SceneLayout/MapFrame/MapViewport/MapSurface/TargetMarker
@onready var player_marker: ColorRect = $SceneLayout/MapFrame/MapViewport/MapSurface/PlayerMarker

var current_map_id := ""
var current_spawn_id := ""
var map_definition: Dictionary = {}
var point_lookup: Dictionary = {}
var move_target: Variant = null
var pending_interaction_point_id := ""
var pending_auto_interaction_request: Dictionary = {}
var nearby_interaction_point_id := ""
var player_center := Vector2.ZERO
var auto_presence_by_point: Dictionary = {}
var overlay_blocked := false
var panel_overlay_blocked := false
var canvas_size := Vector2(820, 430)
var canvas_render_scale := 1.0
var canvas_render_offset := Vector2.ZERO
var canvas_draw_size := Vector2(820, 430)


func configure_scene(map_id: String, spawn_id: String) -> void:
	current_map_id = map_id
	current_spawn_id = spawn_id


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	map_viewport.mouse_filter = Control.MOUSE_FILTER_STOP
	map_surface.mouse_filter = Control.MOUSE_FILTER_PASS
	if not map_viewport.resized.is_connected(_on_map_viewport_resized):
		map_viewport.resized.connect(_on_map_viewport_resized)
	if not map_frame.resized.is_connected(_on_map_viewport_resized):
		map_frame.resized.connect(_on_map_viewport_resized)
	set_process(true)
	set_process_input(true)
	_build_scene()
	call_deferred("_refresh_canvas_layout")


func _process(delta: float) -> void:
	if overlay_blocked:
		_halt_movement()
		_refresh_nearby_interaction_point()
		_refresh_instruction_label()
		return
	if _is_dialogue_running():
		_halt_movement()
		_refresh_nearby_interaction_point()
		_refresh_instruction_label()
		return

	if move_target == null:
		_check_auto_activation_points()
		_refresh_nearby_interaction_point()
		_refresh_instruction_label()
		return

	var target_position: Vector2 = move_target
	var distance := player_center.distance_to(target_position)
	if distance <= ARRIVAL_DISTANCE:
		_set_player_center(target_position)
		_halt_movement(false)
		if not pending_interaction_point_id.is_empty():
			var completed_point_id := pending_interaction_point_id
			pending_interaction_point_id = ""
			_on_arrived_at_point(completed_point_id)
		_check_auto_activation_points()
		_refresh_nearby_interaction_point()
		_refresh_instruction_label()
		return

	var max_step := PLAYER_SPEED * delta
	var next_position := player_center.move_toward(target_position, max_step)
	_set_player_center(next_position)
	_check_auto_activation_points()
	_refresh_nearby_interaction_point()
	_refresh_instruction_label()


func request_move_to_position(target_position: Vector2) -> bool:
	if overlay_blocked:
		return false
	if _is_dialogue_running():
		return false

	var resolved_target := _resolve_move_target(target_position)
	move_target = resolved_target
	pending_interaction_point_id = ""
	_clear_pending_auto_interaction_request()
	target_marker.visible = true
	_set_target_marker(resolved_target)
	status_changed.emit("正在移动到目标位置。")
	return true


func request_move_to_viewport_position(viewport_position: Vector2) -> bool:
	if not _is_viewport_position_inside_canvas(viewport_position):
		return false
	return request_move_to_position(_viewport_to_canvas_position(viewport_position))


func canvas_to_viewport_position(canvas_position: Vector2) -> Vector2:
	return canvas_render_offset + canvas_position * canvas_render_scale


func get_canvas_render_state() -> Dictionary:
	return {
		"viewport_size": map_viewport.size if map_viewport != null else Vector2.ZERO,
		"canvas_size": canvas_size,
		"offset": canvas_render_offset,
		"scale": canvas_render_scale,
		"draw_size": canvas_draw_size,
	}


func request_interaction(point_id: String, auto_interact_on_arrival := false) -> bool:
	if overlay_blocked:
		return false
	if _is_dialogue_running():
		return false
	if not point_lookup.has(point_id):
		status_changed.emit("未找到交互点：%s" % point_id)
		return false

	var point_data: Dictionary = point_lookup[point_id]
	if not _is_point_interactable(point_data):
		status_changed.emit(str(point_data.get("disabled_reason", "当前无法前往该区域。")))
		return false
	if _is_point_within_interaction_range(point_data):
		_clear_pending_auto_interaction_request()
		return _trigger_point(point_id)

	var approach_position := InteractionTargetModel.solve_approach_point(player_center, point_data)
	var resolved_target := _resolve_move_target(approach_position)
	move_target = resolved_target
	pending_interaction_point_id = point_id
	if auto_interact_on_arrival and _supports_click_auto_interaction(point_data):
		pending_auto_interaction_request = {
			"point_id": point_id,
			"request_type": "click_auto_interact",
		}
	else:
		_clear_pending_auto_interaction_request()
	target_marker.visible = true
	_set_target_marker(resolved_target)
	status_changed.emit(_build_approach_status(point_data))
	return true


func has_pending_movement() -> bool:
	return move_target != null


func get_player_center() -> Vector2:
	return player_center


func get_current_map_id() -> String:
	return current_map_id


func set_status_message(message: String) -> void:
	instruction_label.text = message


func get_available_point_ids() -> Array:
	return point_lookup.keys()


func set_overlay_blocked(blocked: bool) -> void:
	overlay_blocked = blocked
	if overlay_blocked:
		_halt_movement()
	_refresh_instruction_label()


func set_panel_overlay_blocked(blocked: bool) -> void:
	panel_overlay_blocked = blocked
	if panel_overlay_blocked:
		_halt_movement()
	_refresh_instruction_label()


func _build_scene() -> void:
	var map_library: Node = get_node("/root/MapLibrary")
	map_definition = map_library.get_map_definition(current_map_id)
	if map_definition.is_empty():
		return
	player_center = map_library.get_spawn_position(current_map_id, current_spawn_id)

	canvas_size = map_definition.get("canvas_size", Vector2(820, 430))
	map_surface.custom_minimum_size = Vector2.ZERO
	map_surface.size = canvas_size
	map_surface.color = map_definition.get("background_color", Color(0.18, 0.18, 0.18, 1.0))
	instruction_label.text = "点击空地移动；点击交互目标会先靠近，进入范围后再触发交互。"
	if not map_viewport.gui_input.is_connected(_on_map_viewport_gui_input):
		map_viewport.gui_input.connect(_on_map_viewport_gui_input)

	_clear_children(obstacle_layer)
	_clear_children(point_layer)
	point_lookup.clear()
	auto_presence_by_point.clear()
	nearby_interaction_point_id = ""

	for obstacle_data in map_definition.get("obstacles", []):
		_add_obstacle(obstacle_data)

	for point_data in map_definition.get("points", []):
		_add_interaction_point(point_data)

	target_marker.color = Color(0.98, 0.84, 0.36, 0.95)
	target_marker.custom_minimum_size = TARGET_MARKER_SIZE
	target_marker.size = TARGET_MARKER_SIZE
	target_marker.visible = false
	player_marker.color = Color(0.95, 0.95, 0.97, 1.0)
	player_marker.custom_minimum_size = PLAYER_MARKER_SIZE
	player_marker.size = PLAYER_MARKER_SIZE

	player_center = _resolve_move_target(player_center)
	_set_player_center(player_center)
	_refresh_nearby_interaction_point()
	_refresh_instruction_label()
	_refresh_canvas_layout()


func _add_obstacle(obstacle_data: Dictionary) -> void:
	var obstacle_rect: Rect2 = obstacle_data.get("rect", Rect2())

	var obstacle_node := ColorRect.new()
	obstacle_node.color = Color(0.32, 0.35, 0.38, 1.0)
	obstacle_node.position = obstacle_rect.position
	obstacle_node.custom_minimum_size = obstacle_rect.size
	obstacle_node.size = obstacle_rect.size
	obstacle_layer.add_child(obstacle_node)

	var label := Label.new()
	label.text = str(obstacle_data.get("label", obstacle_data.get("obstacle_id", "Obstacle")))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.anchor_right = 1.0
	label.anchor_bottom = 1.0
	obstacle_node.add_child(label)


func _add_interaction_point(point_data: Dictionary) -> void:
	var point_id := str(point_data.get("point_id", ""))
	var access_state: Dictionary = get_node("/root/MapLibrary").get_point_access_state(
		current_map_id,
		point_id,
		get_node("/root/MapRuntime").get_context_snapshot()
	)
	var resolved_point_data := point_data.duplicate(true)
	for key in access_state.keys():
		resolved_point_data[key] = access_state[key]

	var point_node := MAP_INTERACTION_POINT_SCENE.instantiate()
	point_node.setup(resolved_point_data)
	point_node.position = Vector2(resolved_point_data.get("position", Vector2.ZERO)) - point_node.custom_minimum_size / 2.0
	point_node.point_selected.connect(_on_point_selected)
	point_layer.add_child(point_node)
	point_lookup[point_id] = resolved_point_data


func _on_map_viewport_gui_input(event: InputEvent) -> void:
	if overlay_blocked:
		return
	if panel_overlay_blocked:
		return
	if _is_dialogue_running():
		return
	if not (event is InputEventMouseButton):
		return

	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
		return
	var viewport_position := map_viewport.get_local_mouse_position()
	request_move_to_viewport_position(viewport_position)


func _on_point_selected(point_id: String) -> void:
	if overlay_blocked:
		return
	if panel_overlay_blocked:
		return
	if _is_dialogue_running():
		return
	request_interaction(point_id, true)


func _input(event: InputEvent) -> void:
	if overlay_blocked:
		return
	if panel_overlay_blocked:
		return
	if _is_dialogue_running():
		return
	if move_target != null:
		return
	if nearby_interaction_point_id.is_empty():
		return
	if not _is_map_interact_event(event):
		return
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
	_trigger_point(nearby_interaction_point_id)


func _set_player_center(world_position: Vector2) -> void:
	player_center = world_position
	player_marker.position = player_center - PLAYER_MARKER_SIZE / 2.0


func _set_target_marker(world_position: Vector2) -> void:
	target_marker.position = world_position - TARGET_MARKER_SIZE / 2.0


func _resolve_move_target(target_position: Vector2) -> Vector2:
	if map_definition.is_empty():
		return target_position

	var canvas_size: Vector2 = map_definition.get("canvas_size", Vector2.ZERO)
	var padding := PLAYER_MARKER_SIZE.x / 2.0 + 4.0
	return Vector2(
		clamp(target_position.x, padding, canvas_size.x - padding),
		clamp(target_position.y, padding, canvas_size.y - padding)
	)


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _on_arrived_at_point(point_id: String) -> void:
	var point_data: Dictionary = point_lookup.get(point_id, {})
	if point_data.is_empty():
		return
	if not _is_point_within_interaction_range(point_data):
		_clear_pending_auto_interaction_request()
		status_changed.emit("尚未进入 %s 的交互范围。" % str(point_data.get("label", "目标")))
		return
	if _is_interact_mode(point_data):
		nearby_interaction_point_id = point_id
		if _should_auto_interact_on_arrival(point_id, point_data):
			_clear_pending_auto_interaction_request()
			_trigger_point(point_id)
			return
		status_changed.emit(_build_nearby_interaction_status(point_data))
		return
	_clear_pending_auto_interaction_request()
	_trigger_point(point_id)


func _trigger_point(point_id: String) -> bool:
	if not is_inside_tree():
		return false
	if not point_lookup.has(point_id):
		return false

	var point_data: Dictionary = point_lookup[point_id]
	if not _is_point_interactable(point_data):
		status_changed.emit(str(point_data.get("disabled_reason", "当前无法前往该区域。")))
		return false
	var once_key := str(point_data.get("trigger_once_key", ""))
	if not once_key.is_empty() and get_node("/root/DialogueState").has_met(once_key):
		return false

	_halt_movement()
	var map_router := get_node_or_null("/root/MapRouter")
	if map_router == null:
		return false
	var handled: bool = bool(map_router.call("handle_interaction_point", current_map_id, point_id))
	if handled and not once_key.is_empty():
		get_node("/root/DialogueState").mark_met(once_key)
	return handled


func _check_auto_activation_points() -> void:
	for point_id in point_lookup.keys():
		var point_data: Dictionary = point_lookup[point_id]
		if str(point_data.get("activation_mode", "arrival")) != "auto":
			continue

		var is_inside := _is_point_within_interaction_range(point_data)
		var was_inside := bool(auto_presence_by_point.get(point_id, false))
		auto_presence_by_point[point_id] = is_inside
		if not is_inside or was_inside:
			continue
		if _trigger_point(point_id):
			break


func _refresh_nearby_interaction_point() -> void:
	nearby_interaction_point_id = ""
	if _is_dialogue_running():
		return

	var nearest_distance := INF
	for point_id in point_lookup.keys():
		var point_data: Dictionary = point_lookup[point_id]
		if not _supports_key_interaction(point_data):
			continue
		if not _is_point_interactable(point_data):
			continue
		if not _is_point_within_interaction_range(point_data):
			continue

		var distance := player_center.distance_to(_get_interaction_origin(point_data))
		if distance < nearest_distance:
			nearest_distance = distance
			nearby_interaction_point_id = point_id


func _refresh_instruction_label() -> void:
	if overlay_blocked:
		instruction_label.text = "测试箱已打开，地图移动与交互暂时冻结。"
		return
	if panel_overlay_blocked:
		instruction_label.text = "功能面板已打开，常态场景输入暂时冻结。"
		return
	if _is_dialogue_running():
		instruction_label.text = "对话进行中，地图输入已冻结。"
		return

	if move_target != null and not pending_interaction_point_id.is_empty():
		instruction_label.text = _build_approach_status(point_lookup.get(pending_interaction_point_id, {}))
		return

	if not nearby_interaction_point_id.is_empty():
		var point_data: Dictionary = point_lookup.get(nearby_interaction_point_id, {})
		instruction_label.text = _build_nearby_interaction_status(point_data)
		return

	instruction_label.text = "点击空地移动；直接点击目标会自动靠近，进入范围后按 E 交互。"


func _build_approach_status(point_data: Dictionary) -> String:
	if point_data.is_empty():
		return "正在前往交互点。"
	if _is_interact_mode(point_data):
		if _should_auto_interact_on_arrival(str(point_data.get("point_id", "")), point_data):
			return "正在靠近 %s，到位后将自动交互。" % str(point_data.get("label", "目标"))
		return "正在靠近 %s，到位后可按 E 交互。" % str(point_data.get("label", "目标"))
	return str(point_data.get("description", "正在前往交互点。"))


func _is_interact_mode(point_data: Dictionary) -> bool:
	return str(point_data.get("activation_mode", "arrival")) == "interact"


func _is_point_within_interaction_range(point_data: Dictionary) -> bool:
	return InteractionTargetModel.is_in_range(player_center, point_data)


func _get_interaction_origin(point_data: Dictionary) -> Vector2:
	return Vector2(InteractionTargetModel.build_config(point_data).get("origin", Vector2.ZERO))


func _halt_movement(clear_pending := true) -> void:
	move_target = null
	target_marker.visible = false
	if clear_pending:
		pending_interaction_point_id = ""
		_clear_pending_auto_interaction_request()


func _supports_key_interaction(point_data: Dictionary) -> bool:
	return bool(InteractionTargetModel.build_config(point_data).get("supports_key_interact", false))


func _supports_click_auto_interaction(point_data: Dictionary) -> bool:
	return bool(InteractionTargetModel.build_config(point_data).get("supports_auto_interact_on_click", false))


func _is_point_interactable(point_data: Dictionary) -> bool:
	return bool(point_data.get("is_interactable", true))


func _should_auto_interact_on_arrival(point_id: String, point_data: Dictionary) -> bool:
	if not _supports_click_auto_interaction(point_data):
		return false
	return str(pending_auto_interaction_request.get("point_id", "")) == point_id


func _clear_pending_auto_interaction_request() -> void:
	pending_auto_interaction_request.clear()


func _is_dialogue_running() -> bool:
	if not is_inside_tree():
		return false
	var dialogue_runtime := get_node_or_null("/root/DialogueRuntime")
	if dialogue_runtime == null:
		return false
	return bool(dialogue_runtime.call("is_dialogue_running"))


func _build_nearby_interaction_status(point_data: Dictionary) -> String:
	var label := str(point_data.get("label", "目标"))
	match str(point_data.get("target_type", "")):
		"npc":
			return "已靠近 %s，按 E 交谈。" % label
		"exit", "entrance":
			return "已靠近 %s，按 E 进入。" % label
		_:
			return "已靠近 %s，按 E 交互。" % label


func _is_map_interact_event(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == KEY_E or key_event.physical_keycode == KEY_E


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		call_deferred("_refresh_canvas_layout")


func _on_map_viewport_resized() -> void:
	call_deferred("_refresh_canvas_layout")


func _refresh_canvas_layout() -> void:
	if map_viewport == null or map_surface == null:
		return
	if canvas_size == Vector2.ZERO:
		return

	var viewport_size := map_viewport.size
	if viewport_size == Vector2.ZERO and map_frame != null:
		viewport_size = map_frame.size
		if viewport_size != Vector2.ZERO:
			map_viewport.size = viewport_size
	if viewport_size == Vector2.ZERO:
		return

	var fitted_rect: Dictionary = UILayoutMetrics.fit_rect(viewport_size, canvas_size, 16.0)
	canvas_render_offset = Vector2(fitted_rect.get("offset", Vector2.ZERO))
	canvas_render_scale = max(float(fitted_rect.get("scale", 1.0)), 0.001)
	canvas_draw_size = canvas_size * canvas_render_scale
	map_surface.position = canvas_render_offset
	map_surface.scale = Vector2.ONE * canvas_render_scale


func _viewport_to_canvas_position(viewport_position: Vector2) -> Vector2:
	if canvas_render_scale <= 0.0:
		return viewport_position
	return (viewport_position - canvas_render_offset) / canvas_render_scale


func _is_viewport_position_inside_canvas(viewport_position: Vector2) -> bool:
	var draw_rect := Rect2(canvas_render_offset, canvas_draw_size)
	return draw_rect.has_point(viewport_position)
