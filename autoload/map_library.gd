extends Node

const DEFAULT_START_MAP_ID := "hanshuang_huangyuan_region"
const DEFAULT_WORLD_CANVAS := Vector2(820, 430)
const DEFAULT_REGION_CANVAS := Vector2(760, 420)

var map_definitions: Dictionary = {}


func _ready() -> void:
	_ensure_definitions()


func get_default_world_map_id() -> String:
	return DEFAULT_START_MAP_ID


func has_map(map_id: String) -> bool:
	_ensure_definitions()
	return map_definitions.has(map_id)


func get_map_definition(map_id: String) -> Dictionary:
	_ensure_definitions()
	if not has_map(map_id):
		return {}
	return map_definitions[map_id].duplicate(true)


func get_display_name(map_id: String) -> String:
	var definition := get_map_definition(map_id)
	return str(definition.get("display_name", map_id))


func get_region_display_name(map_id: String) -> String:
	var definition := get_map_definition(map_id)
	if definition.is_empty():
		return map_id

	var region_root_map_id := str(definition.get("parent_world_id", ""))
	if not region_root_map_id.is_empty() and has_map(region_root_map_id):
		var root_definition := get_map_definition(region_root_map_id)
		return str(root_definition.get("region_package_display_name", root_definition.get("display_name", region_root_map_id)))

	return str(definition.get("region_package_display_name", definition.get("display_name", map_id)))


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


func get_point_access_state(map_id: String, point_id: String, context: Dictionary = {}) -> Dictionary:
	var point_data := get_point_definition(map_id, point_id)
	if point_data.is_empty():
		return {
			"is_interactable": false,
			"disabled_reason": "未找到交互点。",
		}

	return {
		"is_interactable": true,
		"disabled_reason": "",
	}


func _ensure_definitions() -> void:
	if not map_definitions.is_empty():
		return
	map_definitions = _build_map_definitions()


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
		"xibian_dashan_region": _build_xibian_dashan_region_definition(),
		"zhongzhou_region": _build_zhongzhou_region_definition(),
		"luanxinghai_region": _build_luanxinghai_region_definition(),
		"huangsha_feicheng_region": _build_huangsha_feicheng_region_definition(),
		"nanman_region": _build_nanman_region_definition(),
		"dayu_region": _build_dayu_region_definition(),
	}


func _build_region_connection_point(
	point_id: String,
	label: String,
	position: Vector2,
	target_map_id: String,
	target_spawn_id: String,
	description: String,
	target_type := "exit"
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


func _build_single_region_definition(
	map_id: String,
	display_name: String,
	background_color: Color,
	description: String,
	spawns: Dictionary,
	points: Array
) -> Dictionary:
	return {
		"map_id": map_id,
		"display_name": display_name,
		"region_package_display_name": display_name,
		"scene_type": "region",
		"parent_world_id": "",
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": background_color,
		"neighbors": {},
		"spawns": spawns.duplicate(true),
		"obstacles": [
			{
				"obstacle_id": "%s_region_marker" % map_id,
				"label": "%s 州地图" % display_name,
				"rect": Rect2(214, 86, 328, 118),
			},
		],
		"points": points.duplicate(true),
		"description": description,
	}


func _build_beijiang_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"beijiang_region",
		"北疆",
		Color(0.45, 0.56, 0.67, 1.0),
		"北疆当前按单张州地图承接州际出口，后续可在此基础上继续拆分更多州内场景。",
		{
			"entry_spawn": Vector2(132, 314),
			"from_hanshuang": Vector2(132, 314),
			"from_donghai": Vector2(618, 146),
			"from_zhongzhou": Vector2(382, 298),
		},
		[
			_build_region_connection_point(
				"exit_to_hanshuang",
				"前往寒霜荒原",
				Vector2(108, 206),
				"hanshuang_huangyuan_region",
				"from_beijiang",
				"离开北疆，经边关山线进入寒霜荒原。"
			),
			_build_region_connection_point(
				"exit_to_donghai",
				"前往东海列国",
				Vector2(646, 118),
				"donghai_lieguo_region",
				"from_beijiang",
				"顺着北地海岸线进入东海列国。"
			),
			_build_region_connection_point(
				"exit_to_zhongzhou",
				"前往中州",
				Vector2(382, 332),
				"zhongzhou_region",
				"from_beijiang",
				"沿官道南下进入中州。"
			),
		]
	)


func _build_donghai_lieguo_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"donghai_lieguo_region",
		"东海列国",
		Color(0.34, 0.53, 0.72, 1.0),
		"东海列国当前按单张州地图承接与北疆、乱星海的州际连接。",
		{
			"entry_spawn": Vector2(144, 148),
			"from_beijiang": Vector2(144, 148),
			"from_luanxinghai": Vector2(382, 298),
		},
		[
			_build_region_connection_point(
				"exit_to_beijiang",
				"前往北疆",
				Vector2(116, 128),
				"beijiang_region",
				"from_donghai",
				"沿北海旧港折返北疆。"
			),
			_build_region_connection_point(
				"exit_to_luanxinghai",
				"前往乱星海",
				Vector2(382, 332),
				"luanxinghai_region",
				"from_donghai",
				"乘潮南下，进入乱星海。"
			),
		]
	)


func _build_xibian_dashan_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"xibian_dashan_region",
		"西边大山",
		Color(0.45, 0.36, 0.27, 1.0),
		"西边大山当前按单张州地图承接寒霜荒原、黄沙废城与中州的州际出口。",
		{
			"entry_spawn": Vector2(142, 132),
			"from_hanshuang": Vector2(142, 132),
			"from_huangsha": Vector2(142, 300),
			"from_zhongzhou": Vector2(612, 208),
		},
		[
			_build_region_connection_point(
				"exit_to_hanshuang",
				"前往寒霜荒原",
				Vector2(112, 96),
				"hanshuang_huangyuan_region",
				"from_xibian_dashan",
				"沿裂岩旧道北上，进入寒霜荒原。"
			),
			_build_region_connection_point(
				"exit_to_huangsha",
				"前往黄沙废城",
				Vector2(126, 330),
				"huangsha_feicheng_region",
				"from_xibian_dashan",
				"穿过山口旧道，前往黄沙废城。"
			),
			_build_region_connection_point(
				"exit_to_zhongzhou",
				"前往中州",
				Vector2(648, 208),
				"zhongzhou_region",
				"from_xibian_dashan",
				"经西岭驿道进入中州。"
			),
		]
	)


func _build_luanxinghai_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"luanxinghai_region",
		"乱星海",
		Color(0.19, 0.28, 0.45, 1.0),
		"乱星海当前按单张州地图承接东海列国、中州和大虞之间的州际出口。",
		{
			"entry_spawn": Vector2(382, 128),
			"from_donghai": Vector2(382, 128),
			"from_zhongzhou": Vector2(148, 212),
			"from_dayu": Vector2(382, 302),
		},
		[
			_build_region_connection_point(
				"exit_to_donghai",
				"前往东海列国",
				Vector2(382, 92),
				"donghai_lieguo_region",
				"from_luanxinghai",
				"借海潮北返东海列国。"
			),
			_build_region_connection_point(
				"exit_to_zhongzhou",
				"前往中州",
				Vector2(108, 210),
				"zhongzhou_region",
				"from_luanxinghai",
				"沿内海商道进入中州。"
			),
			_build_region_connection_point(
				"exit_to_dayu",
				"前往大虞",
				Vector2(382, 334),
				"dayu_region",
				"from_luanxinghai",
				"循海流南下，进入大虞。"
			),
		]
	)


func _build_huangsha_feicheng_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"huangsha_feicheng_region",
		"黄沙废城",
		Color(0.63, 0.51, 0.31, 1.0),
		"黄沙废城当前按单张州地图承接西边大山与南蛮之间的州际出口。",
		{
			"entry_spawn": Vector2(382, 126),
			"from_xibian_dashan": Vector2(382, 126),
			"from_nanman": Vector2(612, 210),
		},
		[
			_build_region_connection_point(
				"exit_to_xibian_dashan",
				"前往西边大山",
				Vector2(382, 94),
				"xibian_dashan_region",
				"from_huangsha",
				"沿旧商道折返西边大山。"
			),
			_build_region_connection_point(
				"exit_to_nanman",
				"前往南蛮",
				Vector2(648, 210),
				"nanman_region",
				"from_huangsha",
				"穿过沙海边缘进入南蛮。"
			),
		]
	)


func _build_nanman_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"nanman_region",
		"南蛮",
		Color(0.26, 0.47, 0.30, 1.0),
		"南蛮当前按单张州地图承接黄沙废城、中州和大虞之间的州际出口。",
		{
			"entry_spawn": Vector2(146, 210),
			"from_huangsha": Vector2(146, 210),
			"from_zhongzhou": Vector2(382, 126),
			"from_dayu": Vector2(616, 210),
		},
		[
			_build_region_connection_point(
				"exit_to_huangsha",
				"前往黄沙废城",
				Vector2(108, 210),
				"huangsha_feicheng_region",
				"from_nanman",
				"沿南境旧道返回黄沙废城。"
			),
			_build_region_connection_point(
				"exit_to_zhongzhou",
				"前往中州",
				Vector2(382, 92),
				"zhongzhou_region",
				"from_nanman",
				"循北路关隘进入中州。"
			),
			_build_region_connection_point(
				"exit_to_dayu",
				"前往大虞",
				Vector2(650, 210),
				"dayu_region",
				"from_nanman",
				"沿东南古道前往大虞。"
			),
		]
	)


func _build_dayu_region_definition() -> Dictionary:
	return _build_single_region_definition(
		"dayu_region",
		"大虞",
		Color(0.46, 0.31, 0.38, 1.0),
		"大虞当前按单张州地图承接乱星海与南蛮之间的州际出口。",
		{
			"entry_spawn": Vector2(382, 126),
			"from_luanxinghai": Vector2(382, 126),
			"from_nanman": Vector2(146, 210),
		},
		[
			_build_region_connection_point(
				"exit_to_luanxinghai",
				"前往乱星海",
				Vector2(382, 92),
				"luanxinghai_region",
				"from_dayu",
				"循海湾北返，进入乱星海。"
			),
			_build_region_connection_point(
				"exit_to_nanman",
				"前往南蛮",
				Vector2(108, 210),
				"nanman_region",
				"from_dayu",
				"沿西南山路进入南蛮。"
			),
		]
	)


func _build_hanshuang_huangyuan_duanjiao_liaowangtai_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_region",
		"断角瞭望台",
		Color(0.71, 0.80, 0.88, 1.0),
		"寒霜荒原入口哨塔，现作为西北角区域包的默认落点。",
		{
			"entry_spawn": Vector2(136, 312),
			"from_beijiang": Vector2(138, 146),
			"from_xibian_dashan": Vector2(136, 324),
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
		"旧战旗与断枪冻结在风雪里，这里也是前往北疆断城关的唯一跨区出口。",
		{
			"entry_spawn": Vector2(166, 224),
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
			_build_region_exit_point(
				"exit_to_beijiang",
				"出口A 断城关",
				Vector2(558, 300),
				"beijiang_region",
				"from_hanshuang",
				"通过断城关离开寒霜荒原，进入北疆。"
			),
		]
	)


func _build_hanshuang_huangyuan_donghe_liekou_definition() -> Dictionary:
	return _build_hanshuang_region_map_definition(
		"hanshuang_huangyuan_donghe_liekou",
		"冻河裂口",
		Color(0.46, 0.65, 0.82, 1.0),
		"冰河在这里断成深沟，裂岩旧道是前往西边大山的唯一跨区出口。",
		{
			"entry_spawn": Vector2(150, 152),
		},
		[
			_build_map_transition_point(
				"path_to_maigu_xuepo",
				"返回埋骨雪坡",
				Vector2(116, 124),
				"hanshuang_huangyuan_maigu_xuepo",
				"沿冰缝边缘退回埋骨雪坡。"
			),
			_build_region_exit_point(
				"exit_to_xibian_dashan",
				"出口B 裂岩旧道",
				Vector2(556, 224),
				"xibian_dashan_region",
				"from_hanshuang",
				"穿过裂岩旧道离开寒霜荒原，进入西边大山。"
			),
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
		"neighbors": {},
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


func _build_region_exit_point(
	point_id: String,
	label: String,
	position: Vector2,
	target_map_id: String,
	target_spawn_id: String,
	description: String
) -> Dictionary:
	return _build_map_transition_point(
		point_id,
		label,
		position,
		target_map_id,
		description,
		"exit",
		target_spawn_id
	)


func _build_zhongzhou_region_definition() -> Dictionary:
	return {
		"map_id": "zhongzhou_region",
		"display_name": "中州",
		"region_package_display_name": "中州",
		"scene_type": "region",
		"parent_world_id": "",
		"default_spawn_id": "entry_spawn",
		"canvas_size": DEFAULT_REGION_CANVAS,
		"background_color": Color(0.19, 0.25, 0.19, 1.0),
		"neighbors": {},
		"spawns": {
			"entry_spawn": Vector2(132, 334),
			"from_beijiang": Vector2(382, 128),
			"from_xibian_dashan": Vector2(132, 210),
			"from_luanxinghai": Vector2(632, 210),
			"from_nanman": Vector2(382, 330),
		},
		"obstacles": [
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
		"points": [
			_build_region_connection_point(
				"exit_to_beijiang",
				"前往北疆",
				Vector2(382, 92),
				"beijiang_region",
				"from_zhongzhou",
				"沿北路关隘离开中州，进入北疆。"
			),
			_build_region_connection_point(
				"exit_to_xibian_dashan",
				"前往西边大山",
				Vector2(96, 210),
				"xibian_dashan_region",
				"from_zhongzhou",
				"沿西岭驿道离开中州，进入西边大山。"
			),
			_build_region_connection_point(
				"exit_to_luanxinghai",
				"前往乱星海",
				Vector2(664, 210),
				"luanxinghai_region",
				"from_zhongzhou",
				"沿东侧水路离开中州，进入乱星海。"
			),
			_build_region_connection_point(
				"exit_to_nanman",
				"前往南蛮",
				Vector2(382, 364),
				"nanman_region",
				"from_zhongzhou",
				"经南路山隘离开中州，进入南蛮。"
			),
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
				"description": "打开中州联动测试箱，按统一容器模板读取联动装备测试内容。",
			},
			{
				"point_id": "supply_chest_point",
				"label": "中州补给箱",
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
				"description": "打开中州补给箱，验证场景固定箱按模板首次生成并保持独立状态。",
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
	}
