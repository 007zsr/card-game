extends Node

const DEFAULT_START_MAP_ID := "zhongzhou_region"
const DEFAULT_WORLD_CANVAS := Vector2(820, 260)
const DEFAULT_REGION_CANVAS := Vector2(760, 420)

const REGION_EDGE_POINT_POSITIONS := {
	"north": Vector2(382, 92),
	"east": Vector2(664, 210),
	"south": Vector2(382, 360),
	"west": Vector2(96, 210),
}

const REGION_ENTRY_SPAWN_POSITIONS := {
	"north": Vector2(382, 128),
	"east": Vector2(628, 210),
	"south": Vector2(382, 330),
	"west": Vector2(132, 210),
}

const REGION_DIRECTION_ORDER := {
	"north": 0,
	"east": 1,
	"south": 2,
	"west": 3,
}

var region_topology_definitions: Dictionary = {}
var route_definitions: Dictionary = {}
var map_definitions: Dictionary = {}


func _ready() -> void:
	_ensure_topologies()
	_ensure_routes()
	_ensure_definitions()


func get_default_world_map_id() -> String:
	return DEFAULT_START_MAP_ID


func has_map(map_id: String) -> bool:
	_ensure_definitions()
	return map_definitions.has(map_id)


func get_map_definition(map_id: String) -> Dictionary:
	_ensure_definitions()
	if not map_definitions.has(map_id):
		return {}
	return map_definitions[map_id].duplicate(true)


func get_display_name(map_id: String) -> String:
	var definition := get_map_definition(map_id)
	return str(definition.get("display_name", map_id))


func get_region_display_name(map_id: String) -> String:
	var definition := get_map_definition(map_id)
	if definition.is_empty():
		return map_id

	var region_root_map_id := _resolve_region_root_id(definition)
	if region_root_map_id.is_empty():
		return map_id
	return str(get_region_topology(region_root_map_id).get("display_name", region_root_map_id))


func get_region_topologies() -> Dictionary:
	_ensure_topologies()
	return region_topology_definitions.duplicate(true)


func get_region_topology(region_id: String) -> Dictionary:
	_ensure_topologies()
	if not region_topology_definitions.has(region_id):
		return {}
	return region_topology_definitions[region_id].duplicate(true)


func get_region_id_for_map(map_id: String) -> String:
	var definition := get_map_definition(map_id)
	if definition.is_empty():
		return ""
	return _resolve_region_root_id(definition)


func get_region_neighbor_ids(region_id: String) -> Array:
	var topology := get_region_topology(region_id)
	var neighbors: Array = topology.get("neighbor_ids", [])
	return neighbors.duplicate(true)


func get_region_direction(source_region_id: String, target_region_id: String) -> String:
	var source_topology := get_region_topology(source_region_id)
	var target_topology := get_region_topology(target_region_id)
	if source_topology.is_empty() or target_topology.is_empty():
		return ""

	var source_position: Vector2 = source_topology.get("logical_position", Vector2.ZERO)
	var target_position: Vector2 = target_topology.get("logical_position", Vector2.ZERO)
	return _get_direction_from_positions(source_position, target_position)


func get_region_overview_position(region_id: String) -> Vector2:
	var topology := get_region_topology(region_id)
	return topology.get("overview_position", Vector2.ZERO)


func get_region_overview_edges() -> Array:
	var edges: Array = []
	var seen_keys: Dictionary = {}

	for region_id in get_region_topologies().keys():
		for neighbor_id in get_region_neighbor_ids(str(region_id)):
			var edge_key := _build_edge_key(str(region_id), str(neighbor_id))
			if seen_keys.has(edge_key):
				continue
			seen_keys[edge_key] = true
			edges.append({
				"source_region_id": str(region_id),
				"target_region_id": str(neighbor_id),
			})

	return edges


func get_region_edge_point_position(direction: String) -> Vector2:
	return REGION_EDGE_POINT_POSITIONS.get(direction, Vector2(382, 210))


func get_region_spawn_position(direction: String) -> Vector2:
	return REGION_ENTRY_SPAWN_POSITIONS.get(direction, Vector2(382, 210))


func get_spawn_position(map_id: String, spawn_id: String) -> Vector2:
	var definition := get_map_definition(map_id)
	if definition.is_empty():
		return Vector2.ZERO

	var spawns: Dictionary = definition.get("spawns", {})
	if spawns.has(spawn_id):
		return spawns[spawn_id]

	var default_spawn_id := str(definition.get("default_spawn_id", ""))
	if spawns.has(default_spawn_id):
		return spawns[default_spawn_id]

	return Vector2.ZERO


func get_point_definition(map_id: String, point_id: String) -> Dictionary:
	var definition := get_map_definition(map_id)
	if definition.is_empty():
		return {}

	var points: Array = definition.get("points", [])
	for point_data in points:
		if str(point_data.get("point_id", "")) == point_id:
			return point_data.duplicate(true)

	return {}


func get_point_access_state(_map_id: String, _point_id: String, _context: Dictionary = {}) -> Dictionary:
	return {
		"is_interactable": true,
		"disabled_reason": "",
	}


func get_route_definitions() -> Dictionary:
	_ensure_routes()
	return route_definitions.duplicate(true)


func get_route_definition(route_id: String) -> Dictionary:
	_ensure_routes()
	if not route_definitions.has(route_id):
		return {}
	return route_definitions[route_id].duplicate(true)


func get_route_ids_from_region(region_id: String) -> Array:
	_ensure_routes()
	var route_ids: Array = []
	for route_id in route_definitions.keys():
		var route_definition: Dictionary = route_definitions[route_id]
		if str(route_definition.get("from_state_id", "")) == region_id:
			route_ids.append(str(route_id))
	route_ids.sort()
	return route_ids


func get_route_ids_to_region(region_id: String) -> Array:
	_ensure_routes()
	var route_ids: Array = []
	for route_id in route_definitions.keys():
		var route_definition: Dictionary = route_definitions[route_id]
		if str(route_definition.get("to_state_id", "")) == region_id:
			route_ids.append(str(route_id))
	route_ids.sort()
	return route_ids


func get_reverse_route_id(route_id: String) -> String:
	return str(get_route_definition(route_id).get("reverse_route_id", ""))


func get_region_entry_routes(region_id: String) -> Array:
	var entry_routes: Array = []
	for route_id in get_route_ids_to_region(region_id):
		entry_routes.append(get_route_definition(str(route_id)))
	return entry_routes


func resolve_transition_request(source_map_id: String, point_data: Dictionary) -> Dictionary:
	var route_id := str(point_data.get("route_id", ""))
	if not route_id.is_empty():
		return _resolve_route_transition(source_map_id, point_data, route_id)
	return _resolve_direct_transition(source_map_id, point_data)


func _ensure_topologies() -> void:
	if not region_topology_definitions.is_empty():
		return
	region_topology_definitions = _build_region_topology_definitions()


func _ensure_routes() -> void:
	if not route_definitions.is_empty():
		return
	_ensure_topologies()
	route_definitions = _build_route_definitions()


func _ensure_definitions() -> void:
	if not map_definitions.is_empty():
		return
	_ensure_topologies()
	_ensure_routes()
	map_definitions = _build_map_definitions()


func _build_region_topology_definitions() -> Dictionary:
	var region_blueprints := _build_region_blueprints()
	var route_blueprints := _build_route_blueprints()
	var topologies: Dictionary = {}

	for region_id in region_blueprints.keys():
		var region_blueprint: Dictionary = region_blueprints[region_id]
		var topology := region_blueprint.duplicate(true)
		topology["neighbor_ids"] = _build_neighbor_ids_for_region(str(region_id), route_blueprints, region_blueprints)
		topologies[str(region_id)] = topology

	return topologies


func _build_map_definitions() -> Dictionary:
	return {
		"hanshuang_huangyuan_region": _build_hanshuang_huangyuan_duanjiao_liaowangtai_definition(),
		"hanshuang_huangyuan_huanglieren_canwu": _build_hanshuang_huangyuan_huanglieren_canwu_definition(),
		"hanshuang_huangyuan_canhuo_yingdi": _build_hanshuang_huangyuan_canhuo_yingdi_definition(),
		"hanshuang_huangyuan_maigu_xuepo": _build_hanshuang_huangyuan_maigu_xuepo_definition(),
		"hanshuang_huangyuan_guzhanchang_bianyuan": _build_hanshuang_huangyuan_guzhanchang_bianyuan_definition(),
		"hanshuang_huangyuan_donghe_liekou": _build_hanshuang_huangyuan_donghe_liekou_definition(),
		"hanshuang_huangyuan_shoushitai_yizhi": _build_hanshuang_huangyuan_shoushitai_yizhi_definition(),
		"beijiang_region": _build_beijiang_region_definition(),
		"donghai_lieguo_region": _build_donghai_lieguo_region_definition(),
		"donghai_lieguo_xuanyue_zong": _build_donghai_lieguo_xuanyue_zong_definition(),
		"donghai_lieguo_beishuo_guo": _build_donghai_lieguo_beishuo_guo_definition(),
		"donghai_lieguo_dongyan_guo": _build_donghai_lieguo_dongyan_guo_definition(),
		"donghai_lieguo_heluo_guo": _build_donghai_lieguo_heluo_guo_definition(),
		"donghai_lieguo_wuze_guo": _build_donghai_lieguo_wuze_guo_definition(),
		"donghai_lieguo_lanzhao_guo": _build_donghai_lieguo_lanzhao_guo_definition(),
		"donghai_lieguo_chuling_guo": _build_donghai_lieguo_chuling_guo_definition(),
		"donghai_lieguo_cangming_zong": _build_donghai_lieguo_cangming_zong_definition(),
		"xibian_dashan_region": _build_xibian_dashan_region_definition(),
		"zhongzhou_region": _build_zhongzhou_region_definition(),
		"luanxinghai_region": _build_luanxinghai_package_root_definition(),
		"luanxinghai_wangdong_dao": _build_luanxinghai_wangdong_dao_definition(),
		"luanxinghai_zhennan_dao": _build_luanxinghai_zhennan_dao_definition(),
		"luanxinghai_chenxing_zhou": _build_luanxinghai_chenxing_zhou_definition(),
		"luanxinghai_tianjing_jiao": _build_luanxinghai_tianjing_jiao_definition(),
		"luanxinghai_chenzhu_zhou": _build_luanxinghai_chenzhu_zhou_definition(),
		"luanxinghai_longgong": _build_luanxinghai_longgong_definition(),
		"huangsha_feicheng_region": _build_huangsha_feicheng_region_definition(),
		"huangsha_feicheng_fengshi_gudao": _build_huangsha_feicheng_fengshi_gudao_definition(),
		"huangsha_feicheng_maizhong_shayuan": _build_huangsha_feicheng_maizhong_shayuan_definition(),
		"huangsha_feicheng_kumin_jiuli": _build_huangsha_feicheng_kumin_jiuli_definition(),
		"huangsha_feicheng_qianzhu_chendian": _build_huangsha_feicheng_qianzhu_chendian_definition(),
		"huangsha_feicheng_liusha_bianguan": _build_huangsha_feicheng_liusha_bianguan_definition(),
		"nanman_region": _build_nanman_region_definition(),
		"dayu_region": _build_dayu_region_definition(),
		"dayu_tianshi_zuting": _build_dayu_tianshi_zuting_definition(),
		"dayu_zhenxiansi_zongfu": _build_dayu_zhenxiansi_zongfu_definition(),
		"dayu_bianguan": _build_dayu_bianguan_definition(),
		"dayu_luanxinghai_kou": _build_dayu_luanxinghai_kou_definition(),
	}


func _build_single_region_definition(
	map_id: String,
	display_name: String,
	background_color: Color,
	description: String,
	spawns: Dictionary,
	points: Array,
	obstacles: Array = [],
	default_spawn_id := "entry_spawn"
) -> Dictionary:
	var resolved_obstacles := obstacles.duplicate(true)
	if resolved_obstacles.is_empty():
		resolved_obstacles = _build_default_region_obstacles(map_id, display_name)

	return {
		"map_id": map_id,
		"display_name": display_name,
		"region_package_display_name": display_name,
		"scene_type": "region",
		"parent_world_id": "",
		"default_spawn_id": default_spawn_id,
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": background_color,
		"neighbors": _build_neighbor_lookup(map_id),
		"spawns": spawns.duplicate(true),
		"obstacles": resolved_obstacles,
		"points": points.duplicate(true),
		"description": description,
	}


func _build_topology_region_definition(
	region_id: String,
	description: String,
	extra_points: Array = [],
	extra_obstacles: Array = [],
	custom_spawns: Dictionary = {},
	default_spawn_id := "entry_spawn"
) -> Dictionary:
	var topology := get_region_topology(region_id)
	var spawns := custom_spawns.duplicate(true)
	var default_spawn_position: Vector2 = topology.get("default_spawn_position", Vector2(382, 210))
	if not spawns.has("entry_spawn"):
		spawns["entry_spawn"] = default_spawn_position
	if not spawns.has(default_spawn_id):
		spawns[default_spawn_id] = default_spawn_position

	for neighbor_id in _sort_region_neighbors_by_direction(region_id):
		var direction := get_region_direction(region_id, str(neighbor_id))
		var spawn_id := _build_spawn_id_for_region(str(neighbor_id))
		if not spawns.has(spawn_id):
			spawns[spawn_id] = get_region_spawn_position(direction)

	var points := _build_topology_region_exit_points(region_id)
	for extra_point in extra_points:
		points.append(extra_point)

	return _build_single_region_definition(
		region_id,
		str(topology.get("display_name", region_id)),
		topology.get("background_color", Color(0.18, 0.18, 0.18, 1.0)),
		description,
		spawns,
		points,
		extra_obstacles,
		default_spawn_id
	)


func _build_topology_region_exit_points(region_id: String) -> Array:
	return _build_cross_region_route_points(region_id, region_id)


func _build_region_connection_point(
	point_id: String,
	label: String,
	position: Vector2,
	target_map_id: String,
	target_spawn_id: String,
	description: String,
	target_type := "exit",
	extra_data: Dictionary = {}
) -> Dictionary:
	var point_definition := {
		"point_id": point_id,
		"label": label,
		"target_type": target_type,
		"interaction_type": "map_transition",
		"position": position,
		"interaction_shape": "circle",
		"interaction_radius": 52.0,
		"approach_mode": "range_edge",
		"supports_key_interaction": true,
		"target_map_id": target_map_id,
		"target_spawn_id": target_spawn_id,
		"description": description,
	}
	for key in extra_data.keys():
		point_definition[key] = extra_data[key]
	return point_definition


func _build_cross_region_route_points(source_map_id: String, source_region_id := "") -> Array:
	var points: Array = []
	var ordered_routes: Array = []
	var resolved_region_id := source_region_id if not str(source_region_id).is_empty() else get_region_id_for_map(source_map_id)
	for route_id in get_route_ids_from_region(str(resolved_region_id)):
		var route_definition := get_route_definition(str(route_id))
		if str(route_definition.get("source_map_id", "")) != source_map_id:
			continue
		ordered_routes.append(route_definition)

	ordered_routes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var direction_a := get_region_direction(str(a.get("from_state_id", "")), str(a.get("to_state_id", "")))
		var direction_b := get_region_direction(str(b.get("from_state_id", "")), str(b.get("to_state_id", "")))
		if _get_direction_order(direction_a) == _get_direction_order(direction_b):
			return str(a.get("route_id", "")) < str(b.get("route_id", ""))
		return _get_direction_order(direction_a) < _get_direction_order(direction_b)
	)

	for route_definition in ordered_routes:
		points.append(_build_route_exit_point(route_definition))
	return points


func _build_single_cross_region_route_point(source_map_id: String, source_region_id := "") -> Dictionary:
	var points := _build_cross_region_route_points(source_map_id, source_region_id)
	if points.is_empty():
		return {}
	return points[0]


func _build_route_exit_point(route_definition: Dictionary) -> Dictionary:
	var source_region_id := str(route_definition.get("from_state_id", ""))
	var target_region_id := str(route_definition.get("to_state_id", ""))
	var direction := get_region_direction(source_region_id, target_region_id)
	var target_display_name := str(get_region_topology(target_region_id).get("display_name", target_region_id))
	var route_name := str(route_definition.get("route_name", ""))
	var description_override := str(route_definition.get("description_override", ""))
	var label := _build_directional_exit_label(direction, target_display_name)
	var description := _build_directional_exit_description(direction, source_region_id, target_region_id)

	if not route_name.is_empty():
		label = "%s%s" % [_get_direction_action_prefix(direction), route_name]
		if description_override.is_empty():
			var source_display_name := str(get_region_topology(source_region_id).get("display_name", source_region_id))
			description = "通过 %s %s离开%s，进入%s。" % [
				route_name,
				_get_direction_action_prefix(direction),
				source_display_name,
				target_display_name,
			]
	else:
		description = description_override if not description_override.is_empty() else description

	return _build_region_connection_point(
		str(route_definition.get("point_id", "")),
		label,
		get_region_edge_point_position(direction),
		target_region_id,
		str(route_definition.get("target_entry_anchor_id", "")),
		description,
		"exit",
		{
			"route_id": str(route_definition.get("route_id", "")),
		}
	)


func _build_region_exit_point_from_topology(source_region_id: String, target_region_id: String) -> Dictionary:
	var direction := get_region_direction(source_region_id, target_region_id)
	var target_display_name := str(get_region_topology(target_region_id).get("display_name", target_region_id))
	return _build_region_connection_point(
		_build_exit_point_id_for_region(target_region_id),
		_build_directional_exit_label(direction, target_display_name),
		get_region_edge_point_position(direction),
		target_region_id,
		_build_spawn_id_for_region(source_region_id),
		_build_directional_exit_description(direction, source_region_id, target_region_id)
	)


func _build_named_cross_region_exit_point(
	source_region_id: String,
	point_id: String,
	route_name: String,
	position_map_id: String,
	target_region_id: String,
	description_override := ""
) -> Dictionary:
	var direction := get_region_direction(source_region_id, target_region_id)
	var description := description_override
	if description.is_empty():
		var source_display_name := str(get_region_topology(source_region_id).get("display_name", source_region_id))
		var target_display_name := str(get_region_topology(target_region_id).get("display_name", target_region_id))
		description = "通过 %s %s离开%s，进入%s。" % [
			route_name,
			_get_direction_action_prefix(direction),
			source_display_name,
			target_display_name,
		]
	return _build_region_connection_point(
		point_id,
		"%s%s" % [_get_direction_action_prefix(direction), route_name],
		get_region_edge_point_position(direction),
		target_region_id,
		_build_spawn_id_for_region(source_region_id),
		description
	)


func _build_beijiang_region_definition() -> Dictionary:
	return _build_topology_region_definition(
		"beijiang_region",
		"北疆当前按单张州地图承接州际出口，后续可在此基础上继续拆分更多州内场景。"
	)


func _build_donghai_lieguo_region_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_region")
	return _build_topology_region_definition(
		"donghai_lieguo_region",
		"东海列国当前按单张州地图承接与北疆、乱星海的州际连接。"
	)


func _build_donghai_lieguo_xuanyue_zong_definition() -> Dictionary:
	return _build_donghai_package_map_definition(
		"donghai_lieguo_xuanyue_zong",
		{
			"from_beijiang": get_region_spawn_position("west"),
		},
		[
			_build_single_cross_region_route_point("donghai_lieguo_xuanyue_zong", "donghai_lieguo_region"),
		]
	)


func _build_donghai_lieguo_beishuo_guo_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_beishuo_guo")


func _build_donghai_lieguo_dongyan_guo_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_dongyan_guo")


func _build_donghai_lieguo_heluo_guo_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_heluo_guo")


func _build_donghai_lieguo_wuze_guo_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_wuze_guo")


func _build_donghai_lieguo_lanzhao_guo_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_lanzhao_guo")


func _build_donghai_lieguo_chuling_guo_definition() -> Dictionary:
	return _build_donghai_package_map_definition("donghai_lieguo_chuling_guo")


func _build_donghai_lieguo_cangming_zong_definition() -> Dictionary:
	return _build_donghai_package_map_definition(
		"donghai_lieguo_cangming_zong",
		{
			"from_luanxinghai": get_region_spawn_position("south"),
		},
		[
			_build_single_cross_region_route_point("donghai_lieguo_cangming_zong", "donghai_lieguo_region"),
		]
	)


func _build_donghai_package_map_definition(
	map_id: String,
	extra_spawns: Dictionary = {},
	extra_points: Array = []
) -> Dictionary:
	var blueprints := _build_donghai_scene_blueprints()
	var blueprint: Dictionary = blueprints.get(map_id, {})
	if blueprint.is_empty():
		return {}

	var spawns := _build_donghai_package_spawns(map_id)
	for spawn_id in extra_spawns.keys():
		spawns[str(spawn_id)] = extra_spawns[spawn_id]

	var points := _build_donghai_internal_transition_points(map_id)
	for extra_point in extra_points:
		if extra_point is Dictionary and not extra_point.is_empty():
			points.append(extra_point)

	return {
		"map_id": map_id,
		"display_name": str(blueprint.get("display_name", map_id)),
		"scene_type": str(blueprint.get("scene_type", "submap")),
		"parent_world_id": str(blueprint.get("parent_world_id", "")),
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": blueprint.get("background_color", Color(0.18, 0.18, 0.18, 1.0)),
		"region_package_display_name": "东海列国",
		"neighbors": _build_neighbor_lookup("donghai_lieguo_region"),
		"spawns": spawns,
		"obstacles": [
			{
				"obstacle_id": "%s_region_marker" % map_id,
				"label": "东海列国 · %s" % str(blueprint.get("display_name", map_id)),
				"rect": Rect2(214, 86, 328, 118),
			},
		],
		"points": points,
		"description": str(blueprint.get("description", "")),
		"subregion_meta": _build_donghai_subregion_meta(map_id),
	}


func _build_donghai_package_spawns(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_donghai_scene_blueprints().get(map_id, {})
	var spawns := {
		"entry_spawn": Vector2(382, 210),
	}
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var direction := _get_donghai_direction_between_scenes(map_id, str(neighbor_map_id))
		if direction.is_empty():
			continue
		spawns["from_%s" % direction] = get_region_spawn_position(direction)
	return spawns


func _build_donghai_internal_transition_points(map_id: String) -> Array:
	var blueprint: Dictionary = _build_donghai_scene_blueprints().get(map_id, {})
	var ordered_neighbors: Array = []
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var resolved_neighbor_map_id := str(neighbor_map_id)
		var direction := _get_donghai_direction_between_scenes(map_id, resolved_neighbor_map_id)
		if direction.is_empty():
			continue
		ordered_neighbors.append({
			"direction": direction,
			"target_map_id": resolved_neighbor_map_id,
			"order": _get_direction_order(direction),
		})

	ordered_neighbors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("order", 99)) == int(b.get("order", 99)):
			return str(a.get("target_map_id", "")) < str(b.get("target_map_id", ""))
		return int(a.get("order", 99)) < int(b.get("order", 99))
	)

	var points: Array = []
	for entry in ordered_neighbors:
		points.append(_build_donghai_internal_transition_point(
			map_id,
			str(entry.get("target_map_id", "")),
			str(entry.get("direction", ""))
		))
	return points


func _build_donghai_internal_transition_point(source_map_id: String, target_map_id: String, direction: String) -> Dictionary:
	var source_blueprint: Dictionary = _build_donghai_scene_blueprints().get(source_map_id, {})
	var target_blueprint: Dictionary = _build_donghai_scene_blueprints().get(target_map_id, {})
	var target_display_name := str(target_blueprint.get("display_name", target_map_id))
	var target_spawn_direction := _get_opposite_direction(direction)
	return _build_map_transition_point(
		"path_to_%s" % str(target_blueprint.get("scene_key", target_map_id)),
		_build_directional_exit_label(direction, target_display_name),
		get_region_edge_point_position(direction),
		target_map_id,
		"%s前往%s。" % [
			str(source_blueprint.get("display_name", source_map_id)),
			target_display_name,
		],
		"entrance",
		"from_%s" % target_spawn_direction
	)


func _build_donghai_subregion_meta(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_donghai_scene_blueprints().get(map_id, {})
	return {
		"package_region_id": "donghai_lieguo_region",
		"slot_index": int(blueprint.get("slot_index", 0)),
		"grid_position": blueprint.get("grid_position", Vector2.ZERO),
		"neighbor_scene_ids": blueprint.get("neighbor_scene_ids", []).duplicate(true),
		"is_external_route_hub": bool(blueprint.get("is_external_route_hub", false)),
	}


func _build_donghai_scene_blueprints() -> Dictionary:
	return {
		"donghai_lieguo_region": {
			"scene_key": "hengchuan_guo",
			"display_name": "衡川国",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 5,
			"grid_position": Vector2(1, 1),
			"neighbor_scene_ids": [
				"donghai_lieguo_beishuo_guo",
				"donghai_lieguo_heluo_guo",
				"donghai_lieguo_wuze_guo",
				"donghai_lieguo_chuling_guo",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.67, 0.58, 0.33, 1.0),
			"description": "东海列国当前正式州包根场景，默认落点固定为衡川国。",
		},
		"donghai_lieguo_xuanyue_zong": {
			"scene_key": "xuanyue_zong",
			"display_name": "玄岳宗",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 1,
			"grid_position": Vector2(0, 0),
			"neighbor_scene_ids": [
				"donghai_lieguo_beishuo_guo",
				"donghai_lieguo_heluo_guo",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.45, 0.49, 0.57, 1.0),
			"description": "玄岳宗当前作为东海列国西向州际出口宗门格与州内上角锚点。",
		},
		"donghai_lieguo_beishuo_guo": {
			"scene_key": "beishuo_guo",
			"display_name": "北朔国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 2,
			"grid_position": Vector2(1, 0),
			"neighbor_scene_ids": [
				"donghai_lieguo_xuanyue_zong",
				"donghai_lieguo_dongyan_guo",
				"donghai_lieguo_region",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.50, 0.58, 0.70, 1.0),
			"description": "北朔国当前作为东海列国北侧军镇边国占位区域。",
		},
		"donghai_lieguo_dongyan_guo": {
			"scene_key": "dongyan_guo",
			"display_name": "东燕国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 3,
			"grid_position": Vector2(2, 0),
			"neighbor_scene_ids": [
				"donghai_lieguo_beishuo_guo",
				"donghai_lieguo_wuze_guo",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.32, 0.56, 0.72, 1.0),
			"description": "东燕国当前作为东海列国东北海贸前线国占位区域。",
		},
		"donghai_lieguo_heluo_guo": {
			"scene_key": "heluo_guo",
			"display_name": "河洛国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 4,
			"grid_position": Vector2(0, 1),
			"neighbor_scene_ids": [
				"donghai_lieguo_xuanyue_zong",
				"donghai_lieguo_region",
				"donghai_lieguo_lanzhao_guo",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.57, 0.51, 0.31, 1.0),
			"description": "河洛国当前作为东海列国粮道之国占位区域。",
		},
		"donghai_lieguo_wuze_guo": {
			"scene_key": "wuze_guo",
			"display_name": "吴泽国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 6,
			"grid_position": Vector2(2, 1),
			"neighbor_scene_ids": [
				"donghai_lieguo_dongyan_guo",
				"donghai_lieguo_region",
				"donghai_lieguo_cangming_zong",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.32, 0.61, 0.56, 1.0),
			"description": "吴泽国当前作为东海列国水网之国占位区域。",
		},
		"donghai_lieguo_lanzhao_guo": {
			"scene_key": "lanzhao_guo",
			"display_name": "岚照国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 7,
			"grid_position": Vector2(0, 2),
			"neighbor_scene_ids": [
				"donghai_lieguo_heluo_guo",
				"donghai_lieguo_chuling_guo",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.49, 0.43, 0.54, 1.0),
			"description": "岚照国当前作为东海列国矿铁之国占位区域。",
		},
		"donghai_lieguo_chuling_guo": {
			"scene_key": "chuling_guo",
			"display_name": "楚陵国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 8,
			"grid_position": Vector2(1, 2),
			"neighbor_scene_ids": [
				"donghai_lieguo_region",
				"donghai_lieguo_lanzhao_guo",
				"donghai_lieguo_cangming_zong",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.58, 0.44, 0.40, 1.0),
			"description": "楚陵国当前作为东海列国古礼之国占位区域。",
		},
		"donghai_lieguo_cangming_zong": {
			"scene_key": "cangming_zong",
			"display_name": "沧溟宗",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 9,
			"grid_position": Vector2(2, 2),
			"neighbor_scene_ids": [
				"donghai_lieguo_wuze_guo",
				"donghai_lieguo_chuling_guo",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.24, 0.44, 0.64, 1.0),
			"description": "沧溟宗当前作为东海列国南向州际出口宗门格与临海大宗占位区域。",
		},
	}


func _get_donghai_direction_between_scenes(source_map_id: String, target_map_id: String) -> String:
	var blueprints := _build_donghai_scene_blueprints()
	var source_position: Vector2 = blueprints.get(source_map_id, {}).get("grid_position", Vector2.ZERO)
	var target_position: Vector2 = blueprints.get(target_map_id, {}).get("grid_position", Vector2.ZERO)
	return _get_direction_from_positions(source_position, target_position)


func _build_xibian_dashan_region_definition() -> Dictionary:
	return _build_topology_region_definition(
		"xibian_dashan_region",
		"西边大山当前按单张州地图承接寒霜荒原、黄沙废城与中州的州际出口。"
	)


func _build_luanxinghai_region_definition() -> Dictionary:
	return _build_topology_region_definition(
		"luanxinghai_region",
		"乱星海当前按单张州地图承接东海列国、中州和大虞之间的州际出口。"
	)


func _build_luanxinghai_package_root_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition(
		"luanxinghai_region",
		{
			"from_zhongzhou": get_region_spawn_position("west"),
		},
		[
			_build_single_cross_region_route_point("luanxinghai_region"),
		]
	)


func _build_luanxinghai_wangdong_dao_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition(
		"luanxinghai_wangdong_dao",
		{
			"from_donghai": get_region_spawn_position("north"),
		},
		[
			_build_single_cross_region_route_point("luanxinghai_wangdong_dao"),
		]
	)


func _build_luanxinghai_zhennan_dao_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition(
		"luanxinghai_zhennan_dao",
		{
			"from_dayu": get_region_spawn_position("south"),
		},
		[
			_build_single_cross_region_route_point("luanxinghai_zhennan_dao"),
		]
	)


func _build_luanxinghai_chenxing_zhou_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition("luanxinghai_chenxing_zhou")


func _build_luanxinghai_tianjing_jiao_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition("luanxinghai_tianjing_jiao")


func _build_luanxinghai_chenzhu_zhou_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition("luanxinghai_chenzhu_zhou")


func _build_luanxinghai_longgong_definition() -> Dictionary:
	return _build_luanxinghai_package_map_definition("luanxinghai_longgong")


func _build_luanxinghai_package_map_definition(
	map_id: String,
	extra_spawns: Dictionary = {},
	extra_points: Array = []
) -> Dictionary:
	var blueprints := _build_luanxinghai_scene_blueprints()
	var blueprint: Dictionary = blueprints.get(map_id, {})
	if blueprint.is_empty():
		return {}

	var spawns := _build_luanxinghai_package_spawns(map_id)
	for spawn_id in extra_spawns.keys():
		spawns[str(spawn_id)] = extra_spawns[spawn_id]

	var points := _build_luanxinghai_internal_transition_points(map_id)
	for extra_point in extra_points:
		if extra_point is Dictionary and not extra_point.is_empty():
			points.append(extra_point)

	return {
		"map_id": map_id,
		"display_name": str(blueprint.get("display_name", map_id)),
		"scene_type": str(blueprint.get("scene_type", "submap")),
		"parent_world_id": str(blueprint.get("parent_world_id", "")),
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": blueprint.get("background_color", Color(0.18, 0.18, 0.18, 1.0)),
		"region_package_display_name": "\u4e71\u661f\u6d77",
		"neighbors": _build_neighbor_lookup("luanxinghai_region"),
		"spawns": spawns,
		"obstacles": [
			{
				"obstacle_id": "%s_region_marker" % map_id,
				"label": "\u4e71\u661f\u6d77 - %s" % str(blueprint.get("display_name", map_id)),
				"rect": Rect2(214, 86, 328, 118),
			},
		],
		"points": points,
		"description": str(blueprint.get("description", "")),
		"subregion_meta": _build_luanxinghai_subregion_meta(map_id),
	}


func _build_luanxinghai_package_spawns(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_luanxinghai_scene_blueprints().get(map_id, {})
	var spawns := {
		"entry_spawn": Vector2(382, 210),
	}
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var direction := _get_luanxinghai_direction_between_scenes(map_id, str(neighbor_map_id))
		if direction.is_empty():
			continue
		spawns["from_%s" % direction] = get_region_spawn_position(direction)
	return spawns


func _build_luanxinghai_internal_transition_points(map_id: String) -> Array:
	var blueprint: Dictionary = _build_luanxinghai_scene_blueprints().get(map_id, {})
	var ordered_neighbors: Array = []
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var resolved_neighbor_map_id := str(neighbor_map_id)
		var direction := _get_luanxinghai_direction_between_scenes(map_id, resolved_neighbor_map_id)
		if direction.is_empty():
			continue
		ordered_neighbors.append({
			"direction": direction,
			"target_map_id": resolved_neighbor_map_id,
			"order": _get_direction_order(direction),
		})

	ordered_neighbors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("order", 99)) == int(b.get("order", 99)):
			return str(a.get("target_map_id", "")) < str(b.get("target_map_id", ""))
		return int(a.get("order", 99)) < int(b.get("order", 99))
	)

	var points: Array = []
	for entry in ordered_neighbors:
		points.append(_build_luanxinghai_internal_transition_point(
			map_id,
			str(entry.get("target_map_id", "")),
			str(entry.get("direction", ""))
		))
	return points


func _build_luanxinghai_internal_transition_point(source_map_id: String, target_map_id: String, direction: String) -> Dictionary:
	var source_blueprint: Dictionary = _build_luanxinghai_scene_blueprints().get(source_map_id, {})
	var target_blueprint: Dictionary = _build_luanxinghai_scene_blueprints().get(target_map_id, {})
	var target_display_name := str(target_blueprint.get("display_name", target_map_id))
	var target_spawn_direction := _get_opposite_direction(direction)
	return _build_map_transition_point(
		"path_to_%s" % str(target_blueprint.get("scene_key", target_map_id)),
		_build_directional_exit_label(direction, target_display_name),
		_build_luanxinghai_internal_transition_position(source_map_id, target_map_id, direction),
		target_map_id,
		"%s to %s." % [
			str(source_blueprint.get("display_name", source_map_id)),
			target_display_name,
		],
		"entrance",
		"from_%s" % target_spawn_direction
	)


func _build_luanxinghai_internal_transition_position(source_map_id: String, target_map_id: String, direction: String) -> Vector2:
	if source_map_id == "luanxinghai_tianjing_jiao" and direction == "south":
		if target_map_id == "luanxinghai_chenxing_zhou":
			return Vector2(258, 326)
		if target_map_id == "luanxinghai_longgong":
			return Vector2(382, 338)
		if target_map_id == "luanxinghai_chenzhu_zhou":
			return Vector2(506, 326)
	return get_region_edge_point_position(direction)


func _build_luanxinghai_subregion_meta(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_luanxinghai_scene_blueprints().get(map_id, {})
	return {
		"package_region_id": "luanxinghai_region",
		"slot_index": int(blueprint.get("slot_index", 0)),
		"grid_position": blueprint.get("grid_position", Vector2.ZERO),
		"neighbor_scene_ids": blueprint.get("neighbor_scene_ids", []).duplicate(true),
		"is_external_route_hub": bool(blueprint.get("is_external_route_hub", false)),
	}


func _build_luanxinghai_scene_blueprints() -> Dictionary:
	return {
		"luanxinghai_wangdong_dao": {
			"scene_key": "wangdong_dao",
			"display_name": "\u671b\u4e1c\u5c9b",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 1,
			"grid_position": Vector2(2, -1),
			"neighbor_scene_ids": [
				"luanxinghai_tianjing_jiao",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.31, 0.46, 0.70, 1.0),
			"description": "Luanxinghai eastern outer-island route hub placeholder.",
		},
		"luanxinghai_tianjing_jiao": {
			"scene_key": "tianjing_jiao",
			"display_name": "\u5929\u955c\u7901",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 2,
			"grid_position": Vector2(2, 0),
			"neighbor_scene_ids": [
				"luanxinghai_wangdong_dao",
				"luanxinghai_chenxing_zhou",
				"luanxinghai_longgong",
				"luanxinghai_chenzhu_zhou",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.45, 0.64, 0.79, 1.0),
			"description": "Luanxinghai northern inner-reef placeholder.",
		},
		"luanxinghai_region": {
			"scene_key": "guixu_dao",
			"display_name": "\u5f52\u589f\u5c9b",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 3,
			"grid_position": Vector2(0, 1),
			"neighbor_scene_ids": [
				"luanxinghai_chenxing_zhou",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.25, 0.39, 0.61, 1.0),
			"description": "Luanxinghai package root scene; default and Zhongzhou-facing landing point.",
		},
		"luanxinghai_chenxing_zhou": {
			"scene_key": "chenxing_zhou",
			"display_name": "\u6c89\u661f\u6d32",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 4,
			"grid_position": Vector2(1, 1),
			"neighbor_scene_ids": [
				"luanxinghai_region",
				"luanxinghai_tianjing_jiao",
				"luanxinghai_longgong",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.24, 0.47, 0.58, 1.0),
			"description": "Luanxinghai western inner-island placeholder.",
		},
		"luanxinghai_longgong": {
			"scene_key": "longgong",
			"display_name": "\u9f99\u5bab",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 5,
			"grid_position": Vector2(2, 1),
			"neighbor_scene_ids": [
				"luanxinghai_chenxing_zhou",
				"luanxinghai_tianjing_jiao",
				"luanxinghai_chenzhu_zhou",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.55, 0.63, 0.78, 1.0),
			"description": "Luanxinghai center palace placeholder.",
		},
		"luanxinghai_chenzhu_zhou": {
			"scene_key": "chenzhu_zhou",
			"display_name": "\u6c89\u73e0\u6d32",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 6,
			"grid_position": Vector2(3, 1),
			"neighbor_scene_ids": [
				"luanxinghai_tianjing_jiao",
				"luanxinghai_longgong",
				"luanxinghai_zhennan_dao",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.30, 0.52, 0.67, 1.0),
			"description": "Luanxinghai southern inner-island placeholder.",
		},
		"luanxinghai_zhennan_dao": {
			"scene_key": "zhennan_dao",
			"display_name": "\u9547\u5357\u5c9b",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 7,
			"grid_position": Vector2(4, 1),
			"neighbor_scene_ids": [
				"luanxinghai_chenzhu_zhou",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.26, 0.40, 0.59, 1.0),
			"description": "Luanxinghai southern outer-island route hub placeholder.",
		},
	}


func _get_luanxinghai_direction_between_scenes(source_map_id: String, target_map_id: String) -> String:
	var blueprints := _build_luanxinghai_scene_blueprints()
	var source_position: Vector2 = blueprints.get(source_map_id, {}).get("grid_position", Vector2.ZERO)
	var target_position: Vector2 = blueprints.get(target_map_id, {}).get("grid_position", Vector2.ZERO)
	return _get_direction_from_positions(source_position, target_position)


func _build_huangsha_feicheng_region_definition() -> Dictionary:
	return _build_huangsha_feicheng_package_map_definition("huangsha_feicheng_region")


func _build_huangsha_feicheng_fengshi_gudao_definition() -> Dictionary:
	return _build_huangsha_feicheng_package_map_definition(
		"huangsha_feicheng_fengshi_gudao",
		{
			"from_xibian_dashan": get_region_spawn_position("north"),
		},
		[
			_build_single_cross_region_route_point("huangsha_feicheng_fengshi_gudao", "huangsha_feicheng_region"),
		]
	)


func _build_huangsha_feicheng_maizhong_shayuan_definition() -> Dictionary:
	return _build_huangsha_feicheng_package_map_definition("huangsha_feicheng_maizhong_shayuan")


func _build_huangsha_feicheng_kumin_jiuli_definition() -> Dictionary:
	return _build_huangsha_feicheng_package_map_definition("huangsha_feicheng_kumin_jiuli")


func _build_huangsha_feicheng_qianzhu_chendian_definition() -> Dictionary:
	return _build_huangsha_feicheng_package_map_definition("huangsha_feicheng_qianzhu_chendian")


func _build_huangsha_feicheng_liusha_bianguan_definition() -> Dictionary:
	return _build_huangsha_feicheng_package_map_definition(
		"huangsha_feicheng_liusha_bianguan",
		{
			"from_nanman": get_region_spawn_position("east"),
		},
		[
			_build_single_cross_region_route_point("huangsha_feicheng_liusha_bianguan", "huangsha_feicheng_region"),
		]
	)


func _build_huangsha_feicheng_package_map_definition(
	map_id: String,
	extra_spawns: Dictionary = {},
	extra_points: Array = []
) -> Dictionary:
	var blueprints := _build_huangsha_feicheng_scene_blueprints()
	var blueprint: Dictionary = blueprints.get(map_id, {})
	if blueprint.is_empty():
		return {}

	var spawns := _build_huangsha_feicheng_package_spawns(map_id)
	for spawn_id in extra_spawns.keys():
		spawns[str(spawn_id)] = extra_spawns[spawn_id]

	var points := _build_huangsha_feicheng_internal_transition_points(map_id)
	for extra_point in extra_points:
		if extra_point is Dictionary and not extra_point.is_empty():
			points.append(extra_point)

	return {
		"map_id": map_id,
		"display_name": str(blueprint.get("display_name", map_id)),
		"scene_type": str(blueprint.get("scene_type", "submap")),
		"parent_world_id": str(blueprint.get("parent_world_id", "")),
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": blueprint.get("background_color", Color(0.18, 0.18, 0.18, 1.0)),
		"region_package_display_name": "黄沙废城",
		"neighbors": _build_neighbor_lookup("huangsha_feicheng_region"),
		"spawns": spawns,
		"obstacles": [
			{
				"obstacle_id": "%s_region_marker" % map_id,
				"label": "黄沙废城 · %s" % str(blueprint.get("display_name", map_id)),
				"rect": Rect2(214, 86, 328, 118),
			},
		],
		"points": points,
		"description": str(blueprint.get("description", "")),
		"subregion_meta": _build_huangsha_feicheng_subregion_meta(map_id),
	}


func _build_huangsha_feicheng_package_spawns(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_huangsha_feicheng_scene_blueprints().get(map_id, {})
	var spawns := {
		"entry_spawn": Vector2(382, 210),
	}
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var direction := _get_huangsha_feicheng_direction_between_scenes(map_id, str(neighbor_map_id))
		if direction.is_empty():
			continue
		spawns["from_%s" % direction] = get_region_spawn_position(direction)
	return spawns


func _build_huangsha_feicheng_internal_transition_points(map_id: String) -> Array:
	var blueprint: Dictionary = _build_huangsha_feicheng_scene_blueprints().get(map_id, {})
	var ordered_neighbors: Array = []
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var resolved_neighbor_map_id := str(neighbor_map_id)
		var direction := _get_huangsha_feicheng_direction_between_scenes(map_id, resolved_neighbor_map_id)
		if direction.is_empty():
			continue
		ordered_neighbors.append({
			"direction": direction,
			"target_map_id": resolved_neighbor_map_id,
			"order": _get_direction_order(direction),
		})

	ordered_neighbors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("order", 99)) == int(b.get("order", 99)):
			return str(a.get("target_map_id", "")) < str(b.get("target_map_id", ""))
		return int(a.get("order", 99)) < int(b.get("order", 99))
	)

	var points: Array = []
	for entry in ordered_neighbors:
		points.append(_build_huangsha_feicheng_internal_transition_point(
			map_id,
			str(entry.get("target_map_id", "")),
			str(entry.get("direction", ""))
		))
	return points


func _build_huangsha_feicheng_internal_transition_point(source_map_id: String, target_map_id: String, direction: String) -> Dictionary:
	var source_blueprint: Dictionary = _build_huangsha_feicheng_scene_blueprints().get(source_map_id, {})
	var target_blueprint: Dictionary = _build_huangsha_feicheng_scene_blueprints().get(target_map_id, {})
	var target_display_name := str(target_blueprint.get("display_name", target_map_id))
	var target_spawn_direction := _get_opposite_direction(direction)
	return _build_map_transition_point(
		"path_to_%s" % str(target_blueprint.get("scene_key", target_map_id)),
		_build_directional_exit_label(direction, target_display_name),
		get_region_edge_point_position(direction),
		target_map_id,
		"%s前往%s。" % [
			str(source_blueprint.get("display_name", source_map_id)),
			target_display_name,
		],
		"entrance",
		"from_%s" % target_spawn_direction
	)


func _build_huangsha_feicheng_subregion_meta(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_huangsha_feicheng_scene_blueprints().get(map_id, {})
	return {
		"package_region_id": "huangsha_feicheng_region",
		"slot_index": int(blueprint.get("slot_index", 0)),
		"grid_position": blueprint.get("grid_position", Vector2.ZERO),
		"neighbor_scene_ids": blueprint.get("neighbor_scene_ids", []).duplicate(true),
		"is_external_route_hub": bool(blueprint.get("is_external_route_hub", false)),
	}


func _build_huangsha_feicheng_scene_blueprints() -> Dictionary:
	return {
		"huangsha_feicheng_fengshi_gudao": {
			"scene_key": "fengshi_gudao",
			"display_name": "风蚀古道",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 1,
			"grid_position": Vector2(0, 0),
			"neighbor_scene_ids": [
				"huangsha_feicheng_region",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.72, 0.62, 0.40, 1.0),
			"description": "风蚀古道当前作为黄沙废城北向州际出口与州包上层入口的正式区域。",
		},
		"huangsha_feicheng_region": {
			"scene_key": "duancheng_waikuo",
			"display_name": "断城外廓",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 2,
			"grid_position": Vector2(0, 1),
			"neighbor_scene_ids": [
				"huangsha_feicheng_fengshi_gudao",
				"huangsha_feicheng_maizhong_shayuan",
				"huangsha_feicheng_kumin_jiuli",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.66, 0.56, 0.34, 1.0),
			"description": "黄沙废城当前正式州包根场景，无上下文进入时默认落点固定为断城外廓。",
		},
		"huangsha_feicheng_maizhong_shayuan": {
			"scene_key": "maizhong_shayuan",
			"display_name": "埋钟沙原",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 3,
			"grid_position": Vector2(1, 1),
			"neighbor_scene_ids": [
				"huangsha_feicheng_region",
				"huangsha_feicheng_qianzhu_chendian",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.79, 0.66, 0.41, 1.0),
			"description": "埋钟沙原当前作为黄沙废城东侧沙原占位区域，继续沿用统一州包切图链。",
		},
		"huangsha_feicheng_kumin_jiuli": {
			"scene_key": "kumin_jiuli",
			"display_name": "枯民旧里",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 4,
			"grid_position": Vector2(0, 2),
			"neighbor_scene_ids": [
				"huangsha_feicheng_region",
				"huangsha_feicheng_qianzhu_chendian",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.58, 0.49, 0.34, 1.0),
			"description": "枯民旧里当前作为黄沙废城下层旧聚落占位区域，只承接州内固定路由。",
		},
		"huangsha_feicheng_qianzhu_chendian": {
			"scene_key": "qianzhu_chendian",
			"display_name": "千柱沉殿",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 5,
			"grid_position": Vector2(1, 2),
			"neighbor_scene_ids": [
				"huangsha_feicheng_maizhong_shayuan",
				"huangsha_feicheng_kumin_jiuli",
				"huangsha_feicheng_liusha_bianguan",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.47, 0.40, 0.31, 1.0),
			"description": "千柱沉殿当前作为黄沙废城深层遗迹占位区域，负责汇接两条州内支路。",
		},
		"huangsha_feicheng_liusha_bianguan": {
			"scene_key": "liusha_bianguan",
			"display_name": "流沙边关",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 6,
			"grid_position": Vector2(2, 2),
			"neighbor_scene_ids": [
				"huangsha_feicheng_qianzhu_chendian",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.64, 0.48, 0.28, 1.0),
			"description": "流沙边关当前作为黄沙废城通往南蛮的正式州际出口区域。",
		},
	}


func _get_huangsha_feicheng_direction_between_scenes(source_map_id: String, target_map_id: String) -> String:
	var blueprints := _build_huangsha_feicheng_scene_blueprints()
	var source_position: Vector2 = blueprints.get(source_map_id, {}).get("grid_position", Vector2.ZERO)
	var target_position: Vector2 = blueprints.get(target_map_id, {}).get("grid_position", Vector2.ZERO)
	return _get_direction_from_positions(source_position, target_position)


func _build_nanman_region_definition() -> Dictionary:
	return _build_topology_region_definition(
		"nanman_region",
		"南蛮当前按单张州地图承接黄沙废城、中州和大虞之间的州际出口。"
	)


func _build_dayu_region_definition() -> Dictionary:
	return _build_dayu_package_map_definition("dayu_region")


func _build_dayu_tianshi_zuting_definition() -> Dictionary:
	return _build_dayu_package_map_definition("dayu_tianshi_zuting")


func _build_dayu_zhenxiansi_zongfu_definition() -> Dictionary:
	return _build_dayu_package_map_definition("dayu_zhenxiansi_zongfu")


func _build_dayu_bianguan_definition() -> Dictionary:
	return _build_dayu_package_map_definition(
		"dayu_bianguan",
		{
			"from_nanman": get_region_spawn_position("west"),
		},
		[
			_build_single_cross_region_route_point("dayu_bianguan", "dayu_region"),
		]
	)


func _build_dayu_luanxinghai_kou_definition() -> Dictionary:
	return _build_dayu_package_map_definition(
		"dayu_luanxinghai_kou",
		{
			"from_luanxinghai": get_region_spawn_position("north"),
		},
		[
			_build_single_cross_region_route_point("dayu_luanxinghai_kou", "dayu_region"),
		]
	)


func _build_dayu_package_map_definition(
	map_id: String,
	extra_spawns: Dictionary = {},
	extra_points: Array = []
) -> Dictionary:
	var blueprints := _build_dayu_scene_blueprints()
	var blueprint: Dictionary = blueprints.get(map_id, {})
	if blueprint.is_empty():
		return {}

	var spawns := _build_dayu_package_spawns(map_id)
	for spawn_id in extra_spawns.keys():
		spawns[str(spawn_id)] = extra_spawns[spawn_id]

	var points := _build_dayu_internal_transition_points(map_id)
	for extra_point in extra_points:
		if extra_point is Dictionary and not extra_point.is_empty():
			points.append(extra_point)

	return {
		"map_id": map_id,
		"display_name": str(blueprint.get("display_name", map_id)),
		"scene_type": str(blueprint.get("scene_type", "submap")),
		"parent_world_id": str(blueprint.get("parent_world_id", "")),
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": blueprint.get("background_color", Color(0.18, 0.18, 0.18, 1.0)),
		"region_package_display_name": "大虞",
		"neighbors": _build_neighbor_lookup("dayu_region"),
		"spawns": spawns,
		"obstacles": [
			{
				"obstacle_id": "%s_region_marker" % map_id,
				"label": "大虞 - %s" % str(blueprint.get("display_name", map_id)),
				"rect": Rect2(214, 86, 328, 118),
			},
		],
		"points": points,
		"description": str(blueprint.get("description", "")),
		"subregion_meta": _build_dayu_subregion_meta(map_id),
	}


func _build_dayu_package_spawns(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_dayu_scene_blueprints().get(map_id, {})
	var spawns := {
		"entry_spawn": Vector2(382, 210),
	}
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var direction := _get_dayu_direction_between_scenes(map_id, str(neighbor_map_id))
		if direction.is_empty():
			continue
		spawns["from_%s" % direction] = get_region_spawn_position(direction)
	return spawns


func _build_dayu_internal_transition_points(map_id: String) -> Array:
	var blueprint: Dictionary = _build_dayu_scene_blueprints().get(map_id, {})
	var ordered_neighbors: Array = []
	for neighbor_map_id in blueprint.get("neighbor_scene_ids", []):
		var resolved_neighbor_map_id := str(neighbor_map_id)
		var direction := _get_dayu_direction_between_scenes(map_id, resolved_neighbor_map_id)
		if direction.is_empty():
			continue
		ordered_neighbors.append({
			"direction": direction,
			"target_map_id": resolved_neighbor_map_id,
			"order": _get_direction_order(direction),
		})

	ordered_neighbors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("order", 99)) == int(b.get("order", 99)):
			return str(a.get("target_map_id", "")) < str(b.get("target_map_id", ""))
		return int(a.get("order", 99)) < int(b.get("order", 99))
	)

	var points: Array = []
	for entry in ordered_neighbors:
		points.append(_build_dayu_internal_transition_point(
			map_id,
			str(entry.get("target_map_id", "")),
			str(entry.get("direction", ""))
		))
	return points


func _build_dayu_internal_transition_point(source_map_id: String, target_map_id: String, direction: String) -> Dictionary:
	var source_blueprint: Dictionary = _build_dayu_scene_blueprints().get(source_map_id, {})
	var target_blueprint: Dictionary = _build_dayu_scene_blueprints().get(target_map_id, {})
	var target_display_name := str(target_blueprint.get("display_name", target_map_id))
	var target_spawn_direction := _get_opposite_direction(direction)
	return _build_map_transition_point(
		"path_to_%s" % str(target_blueprint.get("scene_key", target_map_id)),
		_build_directional_exit_label(direction, target_display_name),
		_build_dayu_internal_transition_position(source_map_id, target_map_id, direction),
		target_map_id,
		"%s to %s." % [
			str(source_blueprint.get("display_name", source_map_id)),
			target_display_name,
		],
		"entrance",
		"from_%s" % target_spawn_direction
	)


func _build_dayu_internal_transition_position(source_map_id: String, target_map_id: String, direction: String) -> Vector2:
	if source_map_id == "dayu_region" and direction == "north":
		if target_map_id == "dayu_tianshi_zuting":
			return Vector2(258, 112)
		if target_map_id == "dayu_zhenxiansi_zongfu":
			return Vector2(506, 112)
	return get_region_edge_point_position(direction)


func _build_dayu_subregion_meta(map_id: String) -> Dictionary:
	var blueprint: Dictionary = _build_dayu_scene_blueprints().get(map_id, {})
	return {
		"package_region_id": "dayu_region",
		"slot_index": int(blueprint.get("slot_index", 0)),
		"grid_position": blueprint.get("grid_position", Vector2.ZERO),
		"neighbor_scene_ids": blueprint.get("neighbor_scene_ids", []).duplicate(true),
		"is_external_route_hub": bool(blueprint.get("is_external_route_hub", false)),
	}


func _build_dayu_scene_blueprints() -> Dictionary:
	return {
		"dayu_tianshi_zuting": {
			"scene_key": "tianshi_zuting",
			"display_name": "天师祖庭",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 1,
			"grid_position": Vector2(0, 0),
			"neighbor_scene_ids": [
				"dayu_zhenxiansi_zongfu",
				"dayu_region",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.60, 0.58, 0.72, 1.0),
			"description": "Dayu northwest internal node placeholder.",
		},
		"dayu_zhenxiansi_zongfu": {
			"scene_key": "zhenxiansi_zongfu",
			"display_name": "镇仙司总府",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 2,
			"grid_position": Vector2(4, 0),
			"neighbor_scene_ids": [
				"dayu_tianshi_zuting",
				"dayu_region",
				"dayu_luanxinghai_kou",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.44, 0.43, 0.57, 1.0),
			"description": "Dayu northeast internal node placeholder.",
		},
		"dayu_region": {
			"scene_key": "yujing_huangdu",
			"display_name": "虞京皇都",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 3,
			"grid_position": Vector2(2, 2),
			"neighbor_scene_ids": [
				"dayu_tianshi_zuting",
				"dayu_zhenxiansi_zongfu",
				"dayu_bianguan",
			],
			"is_external_route_hub": false,
			"background_color": Color(0.62, 0.45, 0.38, 1.0),
			"description": "Dayu root package scene with the default no-context landing point.",
		},
		"dayu_bianguan": {
			"scene_key": "bianguan",
			"display_name": "边关",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 4,
			"grid_position": Vector2(-1, 2),
			"neighbor_scene_ids": [
				"dayu_region",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.54, 0.39, 0.28, 1.0),
			"description": "Dayu west-facing external exit hub to Nanman.",
		},
		"dayu_luanxinghai_kou": {
			"scene_key": "luanxinghai_kou",
			"display_name": "乱星海口",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 5,
			"grid_position": Vector2(5, 0),
			"neighbor_scene_ids": [
				"dayu_zhenxiansi_zongfu",
			],
			"is_external_route_hub": true,
			"background_color": Color(0.32, 0.45, 0.63, 1.0),
			"description": "Dayu north-facing external exit hub to Luanxinghai.",
		},
	}


func _get_dayu_direction_between_scenes(source_map_id: String, target_map_id: String) -> String:
	var blueprints := _build_dayu_scene_blueprints()
	var source_position: Vector2 = blueprints.get(source_map_id, {}).get("grid_position", Vector2.ZERO)
	var target_position: Vector2 = blueprints.get(target_map_id, {}).get("grid_position", Vector2.ZERO)
	return _get_direction_from_positions(source_position, target_position)


func _build_zhongzhou_region_definition() -> Dictionary:
	return _build_topology_region_definition(
		"zhongzhou_region",
		"中州当前作为现役地图主链的唯一新开局默认出生州，并继续承载正式测试内容与交互点。",
		[
			{
				"point_id": "battle_test_point",
				"label": "中州试战点",
				"target_type": "battle",
				"interaction_type": "battle",
				"position": Vector2(568, 268),
				"interaction_shape": "circle",
				"interaction_radius": 88.0,
				"approach_mode": "range_edge",
				"supports_click_auto_interaction": true,
				"supports_key_interaction": true,
				"description": "中州现役测试战斗入口，点击后移动靠近并通过统一 BattleRouter 进入测试战斗。",
			},
			{
				"point_id": "battle_standard_attack_5x5_test_point",
				"label": "中州 5x5 常规攻击试战点",
				"target_type": "battle",
				"interaction_type": "battle",
				"battle_preset_id": "standard_attack_5x5_test",
				"position": Vector2(520, 158),
				"interaction_shape": "circle",
				"interaction_radius": 88.0,
				"approach_mode": "range_edge",
				"supports_click_auto_interaction": true,
				"supports_key_interaction": true,
				"description": "中州现役 5x5 常规攻击测试战斗入口，验证距离层 2 / 1 / 1 / 0 / 0 布局和统一目标规则。",
			},
			{
				"point_id": "card_linkage_test_chest_point",
				"label": "中州联动测试箱",
				"target_type": "container",
				"interaction_type": "open_item_container",
				"activation_mode": "interact",
				"container_id": "zhongzhou_linkage_test_chest",
				"container_template_id": "zhongzhou_linkage_test_chest",
				"position": Vector2(248, 262),
				"interaction_shape": "circle",
				"interaction_radius": 88.0,
				"approach_mode": "range_edge",
				"supports_click_auto_interaction": true,
				"supports_key_interaction": true,
				"description": "打开中州联动测试箱。箱内只保留联动测试剑与联动测试盾。",
			},
			{
				"point_id": "supply_chest_point",
				"label": "Supply Chest",
				"target_type": "container",
				"interaction_type": "open_item_container",
				"activation_mode": "interact",
				"container_id": "zhongzhou_supply_chest",
				"container_template_id": "zhongzhou_supply_chest",
				"position": Vector2(306, 302),
				"interaction_shape": "circle",
				"interaction_radius": 88.0,
				"approach_mode": "range_edge",
				"supports_click_auto_interaction": true,
				"supports_key_interaction": true,
				"description": "Open the Zhongzhou supply chest to validate reusable scene-container bootstrap.",
			},
			{
				"point_id": "dialogue_test_point",
				"label": "中州试言弟子",
				"target_type": "npc",
				"interaction_type": "dialogue",
				"activation_mode": "interact",
				"interaction_radius": 92.0,
				"supports_click_auto_interaction": true,
				"supports_key_interaction": true,
				"npc_key": "npc.zhongzhou_palace_test_npc",
				"position": Vector2(382, 220),
				"interaction_shape": "circle",
				"approach_mode": "range_edge",
				"dialogue_id": "zhongzhou_palace_test_npc",
				"description": "中州现役测试对话点，仍然通过统一对话入口读取正式配置并写入统一状态层。",
			},
		],
		[
			{
				"obstacle_id": "zhongzhou_hall_outline",
				"label": "中州大殿",
				"rect": Rect2(258, 84, 246, 92),
			},
			{
				"obstacle_id": "zhongzhou_side_plaza",
				"label": "演武台",
				"rect": Rect2(496, 224, 136, 88),
			},
		],
		{
			"entry_spawn": Vector2(132, 334),
			"new_game_spawn": Vector2(132, 334),
		},
		"new_game_spawn"
	)


func _build_hanshuang_huangyuan_duanjiao_liaowangtai_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_region",
		"断角瞭望台",
		Color(0.71, 0.80, 0.88, 1.0),
		"寒霜荒原入口哨塔，当前作为州内浏览起点，不再承接所有外部州际回流落点。",
		{
			"entry_spawn": Vector2(136, 312),
		},
		[
			_build_map_transition_point(
				"path_to_huanglieren_canwu",
				"前往荒猎人残屋",
				Vector2(560, 190),
				"hanshuang_huangyuan_huanglieren_canwu",
				"沿着风雪旧路前往荒猎人残屋。"
			),
		],
		"region",
		""
	)


func _build_hanshuang_huangyuan_huanglieren_canwu_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_huanglieren_canwu",
		"荒猎人残屋",
		Color(0.63, 0.66, 0.72, 1.0),
		"猎人残屋坍塌在雪线边缘，向三条旧路分岔。",
		{
			"entry_spawn": Vector2(154, 212),
		},
		[
			_build_map_transition_point(
				"path_to_duanjiao_liaowangtai",
				"返回断角瞭望台",
				Vector2(112, 178),
				"hanshuang_huangyuan_region",
				"沿旧风向标折返断角瞭望台。"
			),
			_build_map_transition_point(
				"path_to_canhuo_yingdi",
				"前往残火营地",
				Vector2(534, 122),
				"hanshuang_huangyuan_canhuo_yingdi",
				"顺着仍有余温的风向标前往残火营地。"
			),
			_build_map_transition_point(
				"path_to_maigu_xuepo",
				"前往埋骨雪坡",
				Vector2(520, 300),
				"hanshuang_huangyuan_maigu_xuepo",
				"沿被掩埋的旧辙前往埋骨雪坡。"
			),
		]
	)


func _build_hanshuang_huangyuan_canhuo_yingdi_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_canhuo_yingdi",
		"残火营地",
		Color(0.54, 0.42, 0.34, 1.0),
		"营地火盆只剩暗红余烬，是通往古战场边缘的前站。",
		{
			"entry_spawn": Vector2(150, 276),
		},
		[
			_build_map_transition_point(
				"path_to_huanglieren_canwu",
				"返回荒猎人残屋",
				Vector2(120, 208),
				"hanshuang_huangyuan_huanglieren_canwu",
				"顺着风雪遮掩的营地绳桩退回残屋。"
			),
			_build_map_transition_point(
				"path_to_guzhanchang_bianyuan",
				"前往冰封古战场边缘",
				Vector2(562, 190),
				"hanshuang_huangyuan_guzhanchang_bianyuan",
				"穿过余烬外缘，前往冰封古战场边缘。"
			),
		]
	)


func _build_hanshuang_huangyuan_maigu_xuepo_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_maigu_xuepo",
		"埋骨雪坡",
		Color(0.84, 0.88, 0.90, 1.0),
		"雪坡下埋着旧兵刃和尸骸，继续向东可分往古战场或冻河。",
		{
			"entry_spawn": Vector2(148, 164),
		},
		[
			_build_map_transition_point(
				"path_to_huanglieren_canwu",
				"返回荒猎人残屋",
				Vector2(122, 110),
				"hanshuang_huangyuan_huanglieren_canwu",
				"顺着破旧木桩回到荒猎人残屋。"
			),
			_build_map_transition_point(
				"path_to_guzhanchang_bianyuan",
				"前往冰封古战场边缘",
				Vector2(530, 122),
				"hanshuang_huangyuan_guzhanchang_bianyuan",
				"翻过雪坡高处，向冰封古战场边缘推进。"
			),
			_build_map_transition_point(
				"path_to_donghe_liekou",
				"前往冻河裂口",
				Vector2(546, 294),
				"hanshuang_huangyuan_donghe_liekou",
				"沿着断裂冰层滑向冻河裂口。"
			),
		]
	)


func _build_hanshuang_huangyuan_guzhanchang_bianyuan_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_guzhanchang_bianyuan",
		"冰封古战场边缘",
		Color(0.58, 0.67, 0.77, 1.0),
		"旧战旗与断枪冻结在风雪里，这里保留了寒霜荒原东向前往北疆的正式州际出口。",
		{
			"entry_spawn": Vector2(166, 224),
			"from_beijiang": get_region_spawn_position("east"),
		},
		[
			_build_map_transition_point(
				"path_to_canhuo_yingdi",
				"返回残火营地",
				Vector2(112, 118),
				"hanshuang_huangyuan_canhuo_yingdi",
				"循着残火的烟痕退回营地。"
			),
			_build_map_transition_point(
				"path_to_maigu_xuepo",
				"返回埋骨雪坡",
				Vector2(118, 286),
				"hanshuang_huangyuan_maigu_xuepo",
				"穿回雪坡外沿，回到埋骨雪坡。"
			),
			_build_map_transition_point(
				"path_to_shoushitai_yizhi",
				"前往守誓台遗址",
				Vector2(514, 112),
				"hanshuang_huangyuan_shoushitai_yizhi",
				"越过冻结战场，向守誓台遗址前进。"
			),
			_build_single_cross_region_route_point("hanshuang_huangyuan_guzhanchang_bianyuan", "hanshuang_huangyuan_region"),
		]
	)


func _build_hanshuang_huangyuan_donghe_liekou_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_donghe_liekou",
		"冻河裂口",
		Color(0.46, 0.65, 0.82, 1.0),
		"冰河在这里断成深沟，裂岩旧道当前作为寒霜荒原南向前往西边大山的正式州际出口。",
		{
			"entry_spawn": Vector2(150, 152),
			"from_xibian_dashan": get_region_spawn_position("south"),
		},
		[
			_build_map_transition_point(
				"path_to_maigu_xuepo",
				"返回埋骨雪坡",
				Vector2(116, 124),
				"hanshuang_huangyuan_maigu_xuepo",
				"沿冰缝边缘退回埋骨雪坡。"
			),
			_build_single_cross_region_route_point("hanshuang_huangyuan_donghe_liekou", "hanshuang_huangyuan_region"),
		]
	)


func _build_hanshuang_huangyuan_shoushitai_yizhi_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_shoushitai_yizhi",
		"守誓台遗址",
		Color(0.70, 0.74, 0.80, 1.0),
		"守誓台遗址仍被风雪包围，当前只保留结构占位与回退链。",
		{
			"entry_spawn": Vector2(552, 206),
		},
		[
			_build_map_transition_point(
				"path_to_guzhanchang_bianyuan",
				"返回冰封古战场边缘",
				Vector2(154, 206),
				"hanshuang_huangyuan_guzhanchang_bianyuan",
				"沿着破碎石阶退回冰封古战场边缘。"
			),
		]
	)


func _build_hanshuang_region_map_definition(
	map_id: String,
	display_name: String,
	background_color: Color,
	description: String,
	spawns: Dictionary,
	points: Array,
	scene_type := "submap",
	parent_region_id := "hanshuang_huangyuan_region"
) -> Dictionary:
	return {
		"map_id": map_id,
		"display_name": display_name,
		"scene_type": scene_type,
		"parent_world_id": parent_region_id,
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": background_color,
		"region_package_display_name": "寒霜荒原",
		"neighbors": _build_neighbor_lookup("hanshuang_huangyuan_region"),
		"spawns": spawns.duplicate(true),
		"obstacles": [
			{
				"obstacle_id": "%s_region_marker" % map_id,
				"label": "寒霜荒原 · %s" % display_name,
				"rect": Rect2(214, 86, 328, 118),
			},
		],
		"points": points.duplicate(true),
		"description": description,
	}


func _build_map_transition_point(
	point_id: String,
	label: String,
	position: Vector2,
	target_map_id: String,
	description: String,
	target_type := "entrance",
	target_spawn_id := ""
) -> Dictionary:
	return {
		"point_id": point_id,
		"label": label,
		"target_type": target_type,
		"interaction_type": "map_transition",
		"position": position,
		"interaction_shape": "circle",
		"interaction_radius": 52.0,
		"approach_mode": "range_edge",
		"supports_key_interaction": true,
		"target_map_id": target_map_id,
		"target_spawn_id": target_spawn_id,
		"description": description,
	}


func _resolve_route_transition(source_map_id: String, point_data: Dictionary, route_id: String) -> Dictionary:
	var route_definition := get_route_definition(route_id)
	if route_definition.is_empty():
		return _resolve_direct_transition(source_map_id, point_data, "missing_route_definition:%s" % route_id)

	var target_state_id := str(route_definition.get("to_state_id", ""))
	var target_scene_id := str(route_definition.get("target_entry_scene_id", target_state_id))
	var target_spawn_id := str(route_definition.get("target_entry_anchor_id", ""))
	var fallback_reason := ""

	if target_scene_id.is_empty() or not has_map(target_scene_id):
		fallback_reason = "missing_target_entry_scene"
		target_scene_id = target_state_id
	if target_scene_id.is_empty() or not has_map(target_scene_id):
		fallback_reason = "missing_target_state_scene"
		target_scene_id = str(point_data.get("target_map_id", ""))
	if target_scene_id.is_empty():
		return {}

	var target_definition := get_map_definition(target_scene_id)
	if target_definition.is_empty():
		return {}

	if target_spawn_id.is_empty() or not _map_has_spawn_id(target_scene_id, target_spawn_id):
		if fallback_reason.is_empty():
			fallback_reason = "missing_target_entry_anchor"
		target_spawn_id = str(target_definition.get("default_spawn_id", ""))

	return _build_transition_resolution(
		source_map_id,
		target_scene_id,
		target_spawn_id,
		{
			"transition_kind": "route_edge",
			"source_map_id": source_map_id,
			"source_state_id": str(route_definition.get("from_state_id", get_region_id_for_map(source_map_id))),
			"target_state_id": target_state_id,
			"route_id": route_id,
			"reverse_route_id": str(route_definition.get("reverse_route_id", "")),
			"resolved_scene_id": target_scene_id,
			"resolved_spawn_id": target_spawn_id,
			"requested_target_scene_id": str(route_definition.get("target_entry_scene_id", "")),
			"requested_target_spawn_id": str(route_definition.get("target_entry_anchor_id", "")),
			"used_fallback": not fallback_reason.is_empty(),
			"fallback_reason": fallback_reason,
		}
	)


func _resolve_direct_transition(source_map_id: String, point_data: Dictionary, forced_fallback_reason := "") -> Dictionary:
	var target_scene_id := str(point_data.get("target_map_id", ""))
	if target_scene_id.is_empty():
		return {}

	var target_definition := get_map_definition(target_scene_id)
	if target_definition.is_empty():
		return {}

	var requested_spawn_id := str(point_data.get("target_spawn_id", ""))
	var fallback_reason := forced_fallback_reason
	var resolved_spawn_id := requested_spawn_id
	if resolved_spawn_id.is_empty() or not _map_has_spawn_id(target_scene_id, resolved_spawn_id):
		if fallback_reason.is_empty() and not resolved_spawn_id.is_empty():
			fallback_reason = "missing_direct_target_spawn"
		resolved_spawn_id = str(target_definition.get("default_spawn_id", ""))

	return _build_transition_resolution(
		source_map_id,
		target_scene_id,
		resolved_spawn_id,
		{
			"transition_kind": "direct_map_transition",
			"source_map_id": source_map_id,
			"source_state_id": get_region_id_for_map(source_map_id),
			"target_state_id": get_region_id_for_map(target_scene_id),
			"route_id": "",
			"reverse_route_id": "",
			"resolved_scene_id": target_scene_id,
			"resolved_spawn_id": resolved_spawn_id,
			"requested_target_scene_id": target_scene_id,
			"requested_target_spawn_id": requested_spawn_id,
			"used_fallback": not fallback_reason.is_empty(),
			"fallback_reason": fallback_reason,
		}
	)


func _build_transition_resolution(
	source_map_id: String,
	target_scene_id: String,
	target_spawn_id: String,
	route_context: Dictionary
) -> Dictionary:
	var resolved_context := route_context.duplicate(true)
	if bool(resolved_context.get("used_fallback", false)):
		_warn_transition_fallback(source_map_id, resolved_context)
	return {
		"scene_id": target_scene_id,
		"spawn_id": target_spawn_id,
		"target_state_id": str(resolved_context.get("target_state_id", get_region_id_for_map(target_scene_id))),
		"route_context": resolved_context,
	}


func _map_has_spawn_id(map_id: String, spawn_id: String) -> bool:
	if spawn_id.is_empty():
		return false
	var definition := get_map_definition(map_id)
	if definition.is_empty():
		return false
	var spawns: Dictionary = definition.get("spawns", {})
	return spawns.has(spawn_id)


func _warn_transition_fallback(source_map_id: String, route_context: Dictionary) -> void:
	push_warning(
		"Map transition fallback: %s -> %s via %s (%s)" % [
			source_map_id,
			str(route_context.get("target_state_id", route_context.get("resolved_scene_id", ""))),
			str(route_context.get("route_id", "direct")),
			str(route_context.get("fallback_reason", "unknown")),
		]
	)


func _build_route_definitions() -> Dictionary:
	var definitions: Dictionary = {}
	for route_blueprint in _build_route_blueprints():
		var normalized := _normalize_route_blueprint(route_blueprint)
		definitions[str(normalized.get("route_id", ""))] = normalized

	for route_id in definitions.keys():
		var route_definition: Dictionary = definitions[route_id]
		route_definition["reverse_route_id"] = _find_reverse_route_id(definitions, str(route_id))
		definitions[route_id] = route_definition

	return definitions


func _normalize_route_blueprint(route_blueprint: Dictionary) -> Dictionary:
	var from_state_id := str(route_blueprint.get("from_state_id", ""))
	var to_state_id := str(route_blueprint.get("to_state_id", ""))
	return {
		"route_id": str(route_blueprint.get("route_id", "")),
		"from_state_id": from_state_id,
		"to_state_id": to_state_id,
		"source_map_id": str(route_blueprint.get("source_map_id", from_state_id)),
		"point_id": str(route_blueprint.get("point_id", _build_exit_point_id_for_region(to_state_id))),
		"route_name": str(route_blueprint.get("route_name", "")),
		"description_override": str(route_blueprint.get("description_override", "")),
		"target_entry_scene_id": str(route_blueprint.get("target_entry_scene_id", to_state_id)),
		"target_entry_anchor_id": str(route_blueprint.get("target_entry_anchor_id", _build_spawn_id_for_region(from_state_id))),
		"reverse_route_id": "",
	}


func _find_reverse_route_id(definitions: Dictionary, route_id: String) -> String:
	if not definitions.has(route_id):
		return ""
	var route_definition: Dictionary = definitions[route_id]
	var from_state_id := str(route_definition.get("from_state_id", ""))
	var to_state_id := str(route_definition.get("to_state_id", ""))
	for candidate_id in definitions.keys():
		var candidate: Dictionary = definitions[candidate_id]
		if str(candidate.get("from_state_id", "")) == to_state_id and str(candidate.get("to_state_id", "")) == from_state_id:
			return str(candidate_id)
	return ""


func _build_region_blueprints() -> Dictionary:
	return {
		"hanshuang_huangyuan_region": {
			"region_id": "hanshuang_huangyuan_region",
			"point_key": "hanshuang",
			"display_name": "寒霜荒原",
			"logical_position": Vector2(0, 0),
			"overview_position": Vector2(118, 56),
			"default_spawn_position": Vector2(136, 312),
			"background_color": Color(0.71, 0.80, 0.88, 1.0),
		},
		"beijiang_region": {
			"region_id": "beijiang_region",
			"point_key": "beijiang",
			"display_name": "北疆",
			"logical_position": Vector2(1, 0),
			"overview_position": Vector2(410, 56),
			"default_spawn_position": Vector2(132, 314),
			"background_color": Color(0.45, 0.56, 0.67, 1.0),
		},
		"donghai_lieguo_region": {
			"region_id": "donghai_lieguo_region",
			"point_key": "donghai",
			"display_name": "东海列国",
			"logical_position": Vector2(2, 0),
			"overview_position": Vector2(702, 56),
			"default_spawn_position": Vector2(144, 148),
			"background_color": Color(0.34, 0.53, 0.72, 1.0),
		},
		"xibian_dashan_region": {
			"region_id": "xibian_dashan_region",
			"point_key": "xibian_dashan",
			"display_name": "西边大山",
			"logical_position": Vector2(0, 1),
			"overview_position": Vector2(118, 140),
			"default_spawn_position": Vector2(142, 132),
			"background_color": Color(0.45, 0.36, 0.27, 1.0),
		},
		"zhongzhou_region": {
			"region_id": "zhongzhou_region",
			"point_key": "zhongzhou",
			"display_name": "中州",
			"logical_position": Vector2(1, 1),
			"overview_position": Vector2(410, 140),
			"default_spawn_position": Vector2(132, 334),
			"background_color": Color(0.19, 0.25, 0.19, 1.0),
		},
		"luanxinghai_region": {
			"region_id": "luanxinghai_region",
			"point_key": "luanxinghai",
			"display_name": "乱星海",
			"logical_position": Vector2(2, 1),
			"overview_position": Vector2(702, 140),
			"default_spawn_position": Vector2(382, 128),
			"background_color": Color(0.19, 0.28, 0.45, 1.0),
		},
		"huangsha_feicheng_region": {
			"region_id": "huangsha_feicheng_region",
			"point_key": "huangsha",
			"display_name": "黄沙废城",
			"logical_position": Vector2(0, 2),
			"overview_position": Vector2(118, 224),
			"default_spawn_position": Vector2(382, 126),
			"background_color": Color(0.63, 0.51, 0.31, 1.0),
		},
		"nanman_region": {
			"region_id": "nanman_region",
			"point_key": "nanman",
			"display_name": "南蛮",
			"logical_position": Vector2(1, 2),
			"overview_position": Vector2(410, 224),
			"default_spawn_position": Vector2(146, 210),
			"background_color": Color(0.26, 0.47, 0.30, 1.0),
		},
		"dayu_region": {
			"region_id": "dayu_region",
			"point_key": "dayu",
			"display_name": "大虞",
			"logical_position": Vector2(2, 2),
			"overview_position": Vector2(702, 224),
			"default_spawn_position": Vector2(382, 126),
			"background_color": Color(0.46, 0.31, 0.38, 1.0),
		},
	}


func _build_neighbor_ids_for_region(region_id: String, route_blueprints: Array, region_blueprints: Dictionary) -> Array:
	var neighbor_ids: Array = []
	for route_blueprint in route_blueprints:
		if str(route_blueprint.get("from_state_id", "")) != region_id:
			continue
		var target_region_id := str(route_blueprint.get("to_state_id", ""))
		if not neighbor_ids.has(target_region_id):
			neighbor_ids.append(target_region_id)

	neighbor_ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		var source_position: Vector2 = region_blueprints.get(region_id, {}).get("logical_position", Vector2.ZERO)
		var direction_a := _get_direction_from_positions(source_position, region_blueprints.get(str(a), {}).get("logical_position", Vector2.ZERO))
		var direction_b := _get_direction_from_positions(source_position, region_blueprints.get(str(b), {}).get("logical_position", Vector2.ZERO))
		if _get_direction_order(direction_a) == _get_direction_order(direction_b):
			return str(a) < str(b)
		return _get_direction_order(direction_a) < _get_direction_order(direction_b)
	)
	return neighbor_ids


func _build_route_blueprints() -> Array:
	var routes: Array = []
	_append_bidirectional_route_blueprint(routes, "hanshuang_huangyuan_region", "beijiang_region", {
		"source_map_id": "hanshuang_huangyuan_guzhanchang_bianyuan",
		"point_id": "exit_to_beijiang",
		"route_name": "出口A 断城关",
		"description_override": "通过断城关向东离开寒霜荒原，进入北疆。",
	}, {}, {
		"target_entry_scene_id": "hanshuang_huangyuan_guzhanchang_bianyuan",
		"target_entry_anchor_id": "from_beijiang",
	}, {})
	_append_bidirectional_route_blueprint(routes, "hanshuang_huangyuan_region", "xibian_dashan_region", {
		"source_map_id": "hanshuang_huangyuan_donghe_liekou",
		"point_id": "exit_to_xibian_dashan",
		"route_name": "出口B 裂岩旧道",
		"description_override": "穿过裂岩旧道向南离开寒霜荒原，进入西边大山。",
	}, {}, {
		"target_entry_scene_id": "hanshuang_huangyuan_donghe_liekou",
		"target_entry_anchor_id": "from_xibian_dashan",
	}, {})
	_append_bidirectional_route_blueprint(routes, "beijiang_region", "donghai_lieguo_region", {}, {
		"source_map_id": "donghai_lieguo_xuanyue_zong",
		"point_id": "exit_to_beijiang",
	}, {}, {
		"target_entry_scene_id": "donghai_lieguo_xuanyue_zong",
		"target_entry_anchor_id": "from_beijiang",
	})
	_append_bidirectional_route_blueprint(routes, "beijiang_region", "zhongzhou_region")
	_append_bidirectional_route_blueprint(routes, "xibian_dashan_region", "zhongzhou_region")
	_append_bidirectional_route_blueprint(routes, "xibian_dashan_region", "huangsha_feicheng_region", {}, {
		"source_map_id": "huangsha_feicheng_fengshi_gudao",
		"point_id": "exit_to_xibian_dashan",
	}, {}, {
		"target_entry_scene_id": "huangsha_feicheng_fengshi_gudao",
		"target_entry_anchor_id": "from_xibian_dashan",
	})
	_append_bidirectional_route_blueprint(routes, "zhongzhou_region", "luanxinghai_region", {}, {
		"source_map_id": "luanxinghai_region",
		"point_id": "exit_to_zhongzhou",
	}, {}, {
		"target_entry_scene_id": "luanxinghai_region",
		"target_entry_anchor_id": "from_zhongzhou",
	})
	_append_bidirectional_route_blueprint(routes, "zhongzhou_region", "nanman_region")
	_append_bidirectional_route_blueprint(routes, "donghai_lieguo_region", "luanxinghai_region", {
		"source_map_id": "donghai_lieguo_cangming_zong",
		"point_id": "exit_to_luanxinghai",
	}, {
		"source_map_id": "luanxinghai_wangdong_dao",
		"point_id": "exit_to_donghai",
	}, {
		"target_entry_scene_id": "donghai_lieguo_cangming_zong",
		"target_entry_anchor_id": "from_luanxinghai",
	}, {
		"target_entry_scene_id": "luanxinghai_wangdong_dao",
		"target_entry_anchor_id": "from_donghai",
	})
	_append_bidirectional_route_blueprint(routes, "luanxinghai_region", "dayu_region", {
		"source_map_id": "luanxinghai_zhennan_dao",
		"point_id": "exit_to_dayu",
	}, {
		"source_map_id": "dayu_luanxinghai_kou",
		"point_id": "exit_to_luanxinghai",
	}, {
		"target_entry_scene_id": "luanxinghai_zhennan_dao",
		"target_entry_anchor_id": "from_dayu",
	}, {
		"target_entry_scene_id": "dayu_luanxinghai_kou",
		"target_entry_anchor_id": "from_luanxinghai",
	})
	_append_bidirectional_route_blueprint(routes, "huangsha_feicheng_region", "nanman_region", {
		"source_map_id": "huangsha_feicheng_liusha_bianguan",
		"point_id": "exit_to_nanman",
	}, {}, {
		"target_entry_scene_id": "huangsha_feicheng_liusha_bianguan",
		"target_entry_anchor_id": "from_nanman",
	}, {})
	_append_bidirectional_route_blueprint(routes, "nanman_region", "dayu_region", {}, {
		"source_map_id": "dayu_bianguan",
		"point_id": "exit_to_nanman",
	}, {}, {
		"target_entry_scene_id": "dayu_bianguan",
		"target_entry_anchor_id": "from_nanman",
	})
	return routes


func _append_bidirectional_route_blueprint(
	routes: Array,
	state_a_id: String,
	state_b_id: String,
	options_a_to_b: Dictionary = {},
	options_b_to_a: Dictionary = {},
	entry_options_a_from_b: Dictionary = {},
	entry_options_b_from_a: Dictionary = {}
) -> void:
	routes.append(_build_route_blueprint_data(state_a_id, state_b_id, options_a_to_b, entry_options_b_from_a))
	routes.append(_build_route_blueprint_data(state_b_id, state_a_id, options_b_to_a, entry_options_a_from_b))


func _build_route_blueprint_data(
	from_state_id: String,
	to_state_id: String,
	route_options: Dictionary = {},
	entry_options: Dictionary = {}
) -> Dictionary:
	var route_id := "%s_to_%s" % [from_state_id.replace("_region", ""), to_state_id.replace("_region", "")]
	var route_blueprint := {
		"route_id": route_id,
		"from_state_id": from_state_id,
		"to_state_id": to_state_id,
	}
	for key in route_options.keys():
		route_blueprint[key] = route_options[key]
	for key in entry_options.keys():
		route_blueprint[key] = entry_options[key]
	return route_blueprint


func _build_default_region_obstacles(map_id: String, display_name: String) -> Array:
	return [
		{
			"obstacle_id": "%s_region_marker" % map_id,
			"label": "%s 州地图" % display_name,
			"rect": Rect2(214, 86, 328, 118),
		},
	]


func _build_neighbor_lookup(region_id: String) -> Dictionary:
	var neighbor_lookup := {}
	for neighbor_id in get_region_neighbor_ids(region_id):
		neighbor_lookup[get_region_direction(region_id, str(neighbor_id))] = str(neighbor_id)
	return neighbor_lookup


func _sort_region_neighbors_by_direction(region_id: String) -> Array:
	var ordered_entries: Array = []
	for neighbor_id in get_region_neighbor_ids(region_id):
		ordered_entries.append({
			"region_id": str(neighbor_id),
			"order": _get_direction_order(get_region_direction(region_id, str(neighbor_id))),
		})

	ordered_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("order", 99)) == int(b.get("order", 99)):
			return str(a.get("region_id", "")) < str(b.get("region_id", ""))
		return int(a.get("order", 99)) < int(b.get("order", 99))
	)

	var ordered_ids: Array = []
	for entry in ordered_entries:
		ordered_ids.append(str(entry.get("region_id", "")))
	return ordered_ids


func _get_direction_order(direction: String) -> int:
	return int(REGION_DIRECTION_ORDER.get(direction, 99))


func _build_spawn_id_for_region(region_id: String) -> String:
	return "from_%s" % _get_region_point_key(region_id)


func _build_exit_point_id_for_region(region_id: String) -> String:
	return "exit_to_%s" % _get_region_point_key(region_id)


func _get_region_point_key(region_id: String) -> String:
	var topology := get_region_topology(region_id)
	return str(topology.get("point_key", region_id.replace("_region", "")))


func _build_directional_exit_label(direction: String, target_display_name: String) -> String:
	return "%s前往%s" % [_get_direction_action_prefix(direction), target_display_name]


func _build_directional_exit_description(direction: String, source_region_id: String, target_region_id: String) -> String:
	var source_display_name := str(get_region_topology(source_region_id).get("display_name", source_region_id))
	var target_display_name := str(get_region_topology(target_region_id).get("display_name", target_region_id))
	return "%s离开%s，进入%s。" % [
		_get_direction_action_prefix(direction),
		source_display_name,
		target_display_name,
	]


func _get_direction_from_positions(source_position: Vector2, target_position: Vector2) -> String:
	var delta := target_position - source_position
	if absf(delta.x) > absf(delta.y):
		return "east" if delta.x > 0.0 else "west"
	if absf(delta.y) > 0.0:
		return "south" if delta.y > 0.0 else "north"
	if absf(delta.x) > 0.0:
		return "east" if delta.x > 0.0 else "west"
	return ""


func _get_opposite_direction(direction: String) -> String:
	match direction:
		"north":
			return "south"
		"east":
			return "west"
		"south":
			return "north"
		"west":
			return "east"
		_:
			return ""


func _get_direction_action_prefix(direction: String) -> String:
	match direction:
		"north":
			return "向北"
		"east":
			return "向东"
		"south":
			return "向南"
		"west":
			return "向西"
		_:
			return "前往"


func _resolve_region_root_id(definition: Dictionary) -> String:
	var parent_world_id := str(definition.get("parent_world_id", ""))
	if not parent_world_id.is_empty():
		return parent_world_id
	return str(definition.get("map_id", ""))


func _build_edge_key(source_region_id: String, target_region_id: String) -> String:
	if source_region_id < target_region_id:
		return "%s|%s" % [source_region_id, target_region_id]
	return "%s|%s" % [target_region_id, source_region_id]
