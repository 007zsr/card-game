extends "res://tools/headless_runner/scenarios/validate_battle_framework.gd"

const RegionOverviewGraphScene = preload("res://scenes/maps/region_overview_graph.tscn")
const MainHubScene = preload("res://scenes/main_hub/main_hub.tscn")
const BattleSceneScene = preload("res://scenes/battle/battle_scene.tscn")
const MapPageScene = preload("res://scenes/pages/map_page.tscn")
const StatusPageScene = preload("res://scenes/pages/status_page.tscn")
const EquipmentPageScene = preload("res://scenes/pages/equipment_page.tscn")
const MyCardsPageScene = preload("res://scenes/cards/my_cards_page.tscn")
const SettingsContentScene = preload("res://scenes/shared/settings_content.tscn")

func _run_map_entry_validation() -> Dictionary:
	var map_library: Node = _root().get_node("MapLibrary")
	var battle_router: Node = _root().get_node("BattleRouter")
	var map_router: Node = _root().get_node("MapRouter")
	var map_runtime: Node = _root().get_node("MapRuntime")

	var point_data: Dictionary = map_library.get_point_definition("zhongzhou_region", "battle_standard_attack_5x5_test_point")
	if point_data.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou standard attack battle point.",
		}
	if str(point_data.get("battle_preset_id", "")) != "standard_attack_5x5_test":
		return {
			"ok": false,
			"message": "Zhongzhou standard attack battle point is missing the preset binding.",
		}

	var battle_request: Dictionary = battle_router.build_battle_request_by_preset("standard_attack_5x5_test")
	var enemies: Array = battle_request.get("enemies", [])
	if enemies.size() != 4:
		return {
			"ok": false,
			"message": "Standard attack preset should build 4 enemies.",
		}

	var expected_counts := {1: 2, 2: 1, 3: 1, 4: 0, 5: 0}
	var actual_counts := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	for enemy_data in enemies:
		var position: Dictionary = enemy_data.get("position", {})
		var column_index := int(position.get("column_index", 0))
		if actual_counts.has(column_index):
			actual_counts[column_index] = int(actual_counts.get(column_index, 0)) + 1

	for column_index in expected_counts.keys():
		if int(actual_counts.get(column_index, 0)) != int(expected_counts.get(column_index, 0)):
			return {
				"ok": false,
				"message": "Standard attack preset produced the wrong enemy count for column %s." % column_index,
			}

	var chest_point: Dictionary = map_library.get_point_definition("zhongzhou_region", "card_linkage_test_chest_point")
	if chest_point.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou card linkage chest point.",
		}
	if str(chest_point.get("interaction_type", "")) != "open_item_container":
		return {
			"ok": false,
			"message": "Card linkage chest point is missing the open_item_container interaction.",
		}
	if str(chest_point.get("container_id", "")) != "zhongzhou_linkage_test_chest":
		return {
			"ok": false,
			"message": "Card linkage chest point is missing the expected container binding.",
		}
	if str(chest_point.get("container_template_id", "")) != "zhongzhou_linkage_test_chest":
		return {
			"ok": false,
			"message": "Card linkage chest point is missing the expected template binding.",
		}
	if not str(chest_point.get("test_profile_id", "")).is_empty():
		return {
			"ok": false,
			"message": "Card linkage chest point should no longer reset runtime via test_profile_id.",
		}

	var supply_point: Dictionary = map_library.get_point_definition("zhongzhou_region", "supply_chest_point")
	if supply_point.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou supply chest point.",
		}
	if str(supply_point.get("interaction_type", "")) != "open_item_container":
		return {
			"ok": false,
			"message": "Supply chest point is missing the open_item_container interaction.",
		}
	if str(supply_point.get("container_id", "")) != "zhongzhou_supply_chest":
		return {
			"ok": false,
			"message": "Supply chest point is missing the expected container binding.",
		}
	if str(supply_point.get("container_template_id", "")) != "zhongzhou_supply_chest":
		return {
			"ok": false,
			"message": "Supply chest point is missing the expected template binding.",
		}

	if map_library.has_map("world_overview"):
		return {
			"ok": false,
			"message": "Legacy world_overview should no longer be an active map definition.",
		}
	if map_library.get_default_world_map_id() != "zhongzhou_region":
		return {
			"ok": false,
			"message": "Default active map should now start from Zhongzhou.",
		}

	var luanxinghai_validation_result := _validate_luanxinghai_package_truth(map_library)
	if not luanxinghai_validation_result.get("ok", false):
		return luanxinghai_validation_result
	var expected_luanxinghai_targets: Dictionary = luanxinghai_validation_result.get("expected_luanxinghai_targets", {})
	var donghai_validation_result := _validate_donghai_package_truth(map_library)
	if not donghai_validation_result.get("ok", false):
		return donghai_validation_result
	var expected_donghai_targets: Dictionary = donghai_validation_result.get("expected_donghai_targets", {})
	var huangsha_validation_result := _validate_huangsha_package_truth(map_library)
	if not huangsha_validation_result.get("ok", false):
		return huangsha_validation_result
	var expected_huangsha_targets: Dictionary = huangsha_validation_result.get("expected_huangsha_targets", {})
	var dayu_validation_result := _validate_dayu_package_truth(map_library)
	if not dayu_validation_result.get("ok", false):
		return dayu_validation_result
	var expected_dayu_targets: Dictionary = dayu_validation_result.get("expected_dayu_targets", {})

	var expected_hanshuang_targets := {
		"hanshuang_huangyuan_region": ["hanshuang_huangyuan_huanglieren_canwu"],
		"hanshuang_huangyuan_huanglieren_canwu": [
			"hanshuang_huangyuan_region",
			"hanshuang_huangyuan_canhuo_yingdi",
			"hanshuang_huangyuan_maigu_xuepo",
		],
		"hanshuang_huangyuan_canhuo_yingdi": [
			"hanshuang_huangyuan_huanglieren_canwu",
			"hanshuang_huangyuan_guzhanchang_bianyuan",
		],
		"hanshuang_huangyuan_maigu_xuepo": [
			"hanshuang_huangyuan_huanglieren_canwu",
			"hanshuang_huangyuan_guzhanchang_bianyuan",
			"hanshuang_huangyuan_donghe_liekou",
		],
		"hanshuang_huangyuan_guzhanchang_bianyuan": [
			"hanshuang_huangyuan_canhuo_yingdi",
			"hanshuang_huangyuan_maigu_xuepo",
			"hanshuang_huangyuan_shoushitai_yizhi",
			"beijiang_region",
		],
		"hanshuang_huangyuan_donghe_liekou": [
			"hanshuang_huangyuan_maigu_xuepo",
			"xibian_dashan_region",
		],
		"hanshuang_huangyuan_shoushitai_yizhi": [
			"hanshuang_huangyuan_guzhanchang_bianyuan",
		],
	}

	var expected_single_region_targets := {
		"beijiang_region": ["hanshuang_huangyuan_region", "donghai_lieguo_region", "zhongzhou_region"],
		"xibian_dashan_region": ["hanshuang_huangyuan_region", "huangsha_feicheng_region", "zhongzhou_region"],
		"zhongzhou_region": ["beijiang_region", "xibian_dashan_region", "luanxinghai_region", "nanman_region"],
		"nanman_region": ["huangsha_feicheng_region", "zhongzhou_region", "dayu_region"],
	}

	for map_id_key in expected_hanshuang_targets.keys():
		var hanshuang_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if hanshuang_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Hanshuang region map %s." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(hanshuang_definition.get("points", [])), expected_hanshuang_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Hanshuang region map %s has the wrong target graph." % str(map_id_key),
			}

	for map_id_key in expected_luanxinghai_targets.keys():
		var luanxinghai_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if luanxinghai_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Luanxinghai package map %s." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(luanxinghai_definition.get("points", [])), expected_luanxinghai_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Luanxinghai package map %s has the wrong target graph." % str(map_id_key),
			}

	for map_id_key in expected_donghai_targets.keys():
		var donghai_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if donghai_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Donghai package map %s." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(donghai_definition.get("points", [])), expected_donghai_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Donghai package map %s has the wrong target graph." % str(map_id_key),
			}

	for map_id_key in expected_huangsha_targets.keys():
		var huangsha_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if huangsha_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Huangsha package map %s." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(huangsha_definition.get("points", [])), expected_huangsha_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Huangsha package map %s has the wrong target graph." % str(map_id_key),
			}

	for map_id_key in expected_dayu_targets.keys():
		var dayu_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if dayu_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Dayu package map %s." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(dayu_definition.get("points", [])), expected_dayu_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Dayu package map %s has the wrong target graph." % str(map_id_key),
			}

	for map_id_key in expected_single_region_targets.keys():
		var region_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if region_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing active single-region map %s." % str(map_id_key),
			}
		if str(region_definition.get("scene_type", "")) != "region":
			return {
				"ok": false,
				"message": "Active state map %s should use scene_type = region." % str(map_id_key),
			}
		if str(region_definition.get("parent_world_id", "")).is_empty() == false:
			return {
				"ok": false,
				"message": "Active single-region map %s should not keep a legacy parent world binding." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(region_definition.get("points", [])), expected_single_region_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Active state map %s has the wrong state-exit graph." % str(map_id_key),
			}

	var topology_validation_result := _validate_region_topology_truth(map_library, expected_single_region_targets)
	if not topology_validation_result.get("ok", false):
		return topology_validation_result
	var route_entry_validation_result := _validate_route_entry_truth(map_library)
	if not route_entry_validation_result.get("ok", false):
		return route_entry_validation_result

	for exit_validation in [
		{"map_id": "zhongzhou_region", "point_id": "exit_to_beijiang", "direction": "north", "target_map_id": "beijiang_region", "label_snippet": "向北"},
		{"map_id": "zhongzhou_region", "point_id": "exit_to_xibian_dashan", "direction": "west", "target_map_id": "xibian_dashan_region", "label_snippet": "向西"},
		{"map_id": "zhongzhou_region", "point_id": "exit_to_luanxinghai", "direction": "east", "target_map_id": "luanxinghai_region", "label_snippet": "向东"},
		{"map_id": "zhongzhou_region", "point_id": "exit_to_nanman", "direction": "south", "target_map_id": "nanman_region", "label_snippet": "向南"},
		{"map_id": "beijiang_region", "point_id": "exit_to_hanshuang", "direction": "west", "target_map_id": "hanshuang_huangyuan_region", "label_snippet": "向西"},
		{"map_id": "beijiang_region", "point_id": "exit_to_donghai", "direction": "east", "target_map_id": "donghai_lieguo_region", "label_snippet": "向东"},
		{"map_id": "beijiang_region", "point_id": "exit_to_zhongzhou", "direction": "south", "target_map_id": "zhongzhou_region", "label_snippet": "向南"},
		{"map_id": "xibian_dashan_region", "point_id": "exit_to_hanshuang", "direction": "north", "target_map_id": "hanshuang_huangyuan_region", "label_snippet": "向北"},
		{"map_id": "xibian_dashan_region", "point_id": "exit_to_huangsha", "direction": "south", "target_map_id": "huangsha_feicheng_region", "label_snippet": "向南"},
		{"map_id": "xibian_dashan_region", "point_id": "exit_to_zhongzhou", "direction": "east", "target_map_id": "zhongzhou_region", "label_snippet": "向东"},
		{"map_id": "luanxinghai_region", "point_id": "exit_to_zhongzhou", "direction": "west", "target_map_id": "zhongzhou_region", "label_snippet": ""},
		{"map_id": "nanman_region", "point_id": "exit_to_huangsha", "direction": "west", "target_map_id": "huangsha_feicheng_region", "label_snippet": "向西"},
		{"map_id": "hanshuang_huangyuan_guzhanchang_bianyuan", "point_id": "exit_to_beijiang", "direction": "east", "target_map_id": "beijiang_region", "label_snippet": "向东"},
		{"map_id": "hanshuang_huangyuan_donghe_liekou", "point_id": "exit_to_xibian_dashan", "direction": "south", "target_map_id": "xibian_dashan_region", "label_snippet": "向南"},
		{"map_id": "donghai_lieguo_xuanyue_zong", "point_id": "exit_to_beijiang", "direction": "west", "target_map_id": "beijiang_region", "label_snippet": "向西"},
		{"map_id": "donghai_lieguo_cangming_zong", "point_id": "exit_to_luanxinghai", "direction": "south", "target_map_id": "luanxinghai_region", "label_snippet": "向南"},
		{"map_id": "luanxinghai_wangdong_dao", "point_id": "exit_to_donghai", "direction": "north", "target_map_id": "donghai_lieguo_region", "label_snippet": ""},
		{"map_id": "huangsha_feicheng_fengshi_gudao", "point_id": "exit_to_xibian_dashan", "direction": "north", "target_map_id": "xibian_dashan_region", "label_snippet": "向北"},
		{"map_id": "huangsha_feicheng_liusha_bianguan", "point_id": "exit_to_nanman", "direction": "east", "target_map_id": "nanman_region", "label_snippet": "向东"},
		{"map_id": "luanxinghai_zhennan_dao", "point_id": "exit_to_dayu", "direction": "south", "target_map_id": "dayu_region", "label_snippet": ""},
		{"map_id": "nanman_region", "point_id": "exit_to_dayu", "direction": "east", "target_map_id": "dayu_region", "label_snippet": ""},
		{"map_id": "dayu_bianguan", "point_id": "exit_to_nanman", "direction": "west", "target_map_id": "nanman_region", "label_snippet": ""},
		{"map_id": "dayu_luanxinghai_kou", "point_id": "exit_to_luanxinghai", "direction": "north", "target_map_id": "luanxinghai_region", "label_snippet": ""},
	]:
		var exit_validation_result := _validate_exit_point_direction(
			map_library,
			str(exit_validation.get("map_id", "")),
			str(exit_validation.get("point_id", "")),
			str(exit_validation.get("direction", "")),
			str(exit_validation.get("target_map_id", "")),
			str(exit_validation.get("label_snippet", ""))
		)
		if not exit_validation_result.get("ok", false):
			return exit_validation_result

	map_runtime.start_new_run()
	if str(map_runtime.current_scene_id) != "zhongzhou_region":
		return {
			"ok": false,
			"message": "Starting map runtime should land directly on Zhongzhou.",
		}
	if str(map_runtime.current_world_map_id) != "zhongzhou_region":
		return {
			"ok": false,
			"message": "Starting map runtime should keep Zhongzhou as the current state map.",
		}
	if str(map_runtime.current_spawn_id) != "new_game_spawn":
		return {
			"ok": false,
			"message": "Starting map runtime should use the Zhongzhou new_game_spawn anchor.",
		}

	map_runtime.apply_scene_context("donghai_lieguo_region", "entry_spawn", "", {}, {}, {})
	if str(map_runtime.current_scene_id) != "donghai_lieguo_region" or str(map_runtime.current_scene_type) != "region":
		return {
			"ok": false,
			"message": "Direct Donghai root entry should resolve to the Hengchuan region scene.",
		}
	if str(map_runtime.current_world_map_id) != "donghai_lieguo_region":
		return {
			"ok": false,
			"message": "Direct Donghai root entry should keep Donghai Lieguo as the current world map id.",
		}
	map_runtime.apply_scene_context("donghai_lieguo_xuanyue_zong", "from_beijiang", "donghai_lieguo_region", {}, {}, {})
	if str(map_runtime.current_scene_type) != "submap" or str(map_runtime.current_world_map_id) != "donghai_lieguo_region":
		return {
			"ok": false,
			"message": "Donghai child scenes should remain submaps under the Donghai Lieguo world id.",
		}
	map_runtime.apply_scene_context("huangsha_feicheng_region", "entry_spawn", "", {}, {}, {})
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_region" or str(map_runtime.current_scene_type) != "region":
		return {
			"ok": false,
			"message": "Direct Huangsha root entry should resolve to the Duancheng Waikuo region scene.",
		}
	if str(map_runtime.current_world_map_id) != "huangsha_feicheng_region":
		return {
			"ok": false,
			"message": "Direct Huangsha root entry should keep Huangsha Feicheng as the current world map id.",
		}
	map_runtime.apply_scene_context("huangsha_feicheng_liusha_bianguan", "from_nanman", "huangsha_feicheng_region", {}, {}, {})
	if str(map_runtime.current_scene_type) != "submap" or str(map_runtime.current_world_map_id) != "huangsha_feicheng_region":
		return {
			"ok": false,
			"message": "Huangsha child scenes should remain submaps under the Huangsha Feicheng world id.",
		}
	map_runtime.apply_scene_context("luanxinghai_region", "entry_spawn", "", {}, {}, {})
	if str(map_runtime.current_scene_id) != "luanxinghai_region" or str(map_runtime.current_scene_type) != "region":
		return {
			"ok": false,
			"message": "Direct Luanxinghai root entry should resolve to the Guixu Dao region scene.",
		}
	if str(map_runtime.current_world_map_id) != "luanxinghai_region":
		return {
			"ok": false,
			"message": "Direct Luanxinghai root entry should keep Luanxinghai as the current world map id.",
		}
	map_runtime.apply_scene_context("luanxinghai_wangdong_dao", "from_donghai", "luanxinghai_region", {}, {}, {})
	if str(map_runtime.current_scene_type) != "submap" or str(map_runtime.current_world_map_id) != "luanxinghai_region":
		return {
			"ok": false,
			"message": "Luanxinghai child scenes should remain submaps under the Luanxinghai world id.",
		}
	map_runtime.apply_scene_context("dayu_region", "entry_spawn", "", {}, {}, {})
	if str(map_runtime.current_scene_id) != "dayu_region" or str(map_runtime.current_scene_type) != "region":
		return {
			"ok": false,
			"message": "Direct Dayu root entry should resolve to the Yujing Huangdu region scene.",
		}
	if str(map_runtime.current_world_map_id) != "dayu_region":
		return {
			"ok": false,
			"message": "Direct Dayu root entry should keep Dayu as the current world map id.",
		}
	map_runtime.apply_scene_context("dayu_luanxinghai_kou", "from_luanxinghai", "dayu_region", {}, {}, {})
	if str(map_runtime.current_scene_type) != "submap" or str(map_runtime.current_world_map_id) != "dayu_region":
		return {
			"ok": false,
			"message": "Dayu child scenes should remain submaps under the Dayu world id.",
		}
	if not map_library.get_point_definition("dayu_tianshi_zuting", "path_to_bianguan").is_empty():
		return {
			"ok": false,
			"message": "Tianshi Zuting should not expose a forbidden direct path to Bianguan.",
		}
	if not map_library.get_point_definition("dayu_region", "path_to_luanxinghai_kou").is_empty():
		return {
			"ok": false,
			"message": "Yujing Huangdu should not expose a forbidden direct path to Luanxinghai Kou.",
		}
	if not map_library.get_point_definition("dayu_zhenxiansi_zongfu", "path_to_bianguan").is_empty():
		return {
			"ok": false,
			"message": "Zhenxiansi Zongfu should not expose a forbidden direct path to Bianguan.",
		}
	if not map_library.get_point_definition("luanxinghai_region", "path_to_longgong").is_empty():
		return {
			"ok": false,
			"message": "Guixu Dao should not expose a forbidden direct path to Longgong.",
		}
	if not map_library.get_point_definition("luanxinghai_region", "path_to_tianjing_jiao").is_empty():
		return {
			"ok": false,
			"message": "Guixu Dao should not expose a forbidden direct path to Tianjing Jiao.",
		}
	if not map_library.get_point_definition("luanxinghai_wangdong_dao", "path_to_longgong").is_empty():
		return {
			"ok": false,
			"message": "Wangdong Dao should not expose a forbidden direct path to Longgong.",
		}
	if not map_library.get_point_definition("luanxinghai_zhennan_dao", "path_to_longgong").is_empty():
		return {
			"ok": false,
			"message": "Zhennan Dao should not expose a forbidden direct path to Longgong.",
		}
	if not map_library.get_point_definition("luanxinghai_chenxing_zhou", "path_to_chenzhu_zhou").is_empty():
		return {
			"ok": false,
			"message": "Chenxing Zhou should not expose a forbidden direct path to Chenzhu Zhou.",
		}
	map_runtime.start_new_run()

	var overview_validation_result := _validate_region_overview_graph(map_library, "zhongzhou_region")
	if not overview_validation_result.get("ok", false):
		return overview_validation_result
	var ui_validation_result := await _validate_ui_shell_and_text_chain()
	if not ui_validation_result.get("ok", false):
		return ui_validation_result
	var map_page_regression_result: Dictionary = await _validate_map_page_interaction_shell(map_runtime)
	if not map_page_regression_result.get("ok", false):
		return map_page_regression_result

	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Zhongzhou should connect directly to Beijiang via a north exit.",
		}
	if str(map_runtime.current_scene_id) != "beijiang_region" or str(map_runtime.current_spawn_id) != "from_zhongzhou":
		return {
			"ok": false,
			"message": "Zhongzhou -> Beijiang should land on the Zhongzhou-facing Beijiang spawn.",
		}
	if not map_router.handle_interaction_point("beijiang_region", "exit_to_zhongzhou"):
		return {
			"ok": false,
			"message": "Beijiang should connect back to Zhongzhou via a south exit.",
		}
	if str(map_runtime.current_scene_id) != "zhongzhou_region" or str(map_runtime.current_spawn_id) != "from_beijiang":
		return {
			"ok": false,
			"message": "Beijiang -> Zhongzhou should land on the Beijiang-facing Zhongzhou spawn.",
		}

	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "Zhongzhou should connect directly to Xibian Dashan via a west exit.",
		}
	if str(map_runtime.current_scene_id) != "xibian_dashan_region" or str(map_runtime.current_spawn_id) != "from_zhongzhou":
		return {
			"ok": false,
			"message": "Zhongzhou -> Xibian Dashan should land on the Zhongzhou-facing Xibian spawn.",
		}
	if not map_router.handle_interaction_point("xibian_dashan_region", "exit_to_zhongzhou"):
		return {
			"ok": false,
			"message": "Xibian Dashan should connect back to Zhongzhou via an east exit.",
		}
	if str(map_runtime.current_scene_id) != "zhongzhou_region" or str(map_runtime.current_spawn_id) != "from_xibian_dashan":
		return {
			"ok": false,
			"message": "Xibian Dashan -> Zhongzhou should land on the Xibian-facing Zhongzhou spawn.",
		}

	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_luanxinghai"):
		return {
			"ok": false,
			"message": "Zhongzhou should connect directly to Luanxinghai via an east exit.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_region" or str(map_runtime.current_spawn_id) != "from_zhongzhou":
		return {
			"ok": false,
			"message": "Zhongzhou -> Luanxinghai should land on the Zhongzhou-facing Luanxinghai spawn.",
		}
	if not map_router.handle_interaction_point("luanxinghai_region", "exit_to_zhongzhou"):
		return {
			"ok": false,
			"message": "Luanxinghai should connect back to Zhongzhou via a west exit.",
		}
	if str(map_runtime.current_scene_id) != "zhongzhou_region" or str(map_runtime.current_spawn_id) != "from_luanxinghai":
		return {
			"ok": false,
			"message": "Luanxinghai -> Zhongzhou should land on the Luanxinghai-facing Zhongzhou spawn.",
		}

	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_nanman"):
		return {
			"ok": false,
			"message": "Zhongzhou should connect directly to Nanman via a south exit.",
		}
	if str(map_runtime.current_scene_id) != "nanman_region" or str(map_runtime.current_spawn_id) != "from_zhongzhou":
		return {
			"ok": false,
			"message": "Zhongzhou -> Nanman should land on the Zhongzhou-facing Nanman spawn.",
		}
	if not map_router.handle_interaction_point("nanman_region", "exit_to_zhongzhou"):
		return {
			"ok": false,
			"message": "Nanman should connect back to Zhongzhou via a north exit.",
		}
	if str(map_runtime.current_scene_id) != "zhongzhou_region" or str(map_runtime.current_spawn_id) != "from_nanman":
		return {
			"ok": false,
			"message": "Nanman -> Zhongzhou should land on the Nanman-facing Zhongzhou spawn.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Xibian Dashan before entering Huangsha Feicheng.",
		}
	if not map_router.handle_interaction_point("xibian_dashan_region", "exit_to_huangsha"):
		return {
			"ok": false,
			"message": "Xibian Dashan should connect directly to Huangsha Feicheng via Fengshi Gudao.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_fengshi_gudao" or str(map_runtime.current_spawn_id) != "from_xibian_dashan":
		return {
			"ok": false,
			"message": "Xibian Dashan -> Huangsha Feicheng should land on Fengshi Gudao with the Xibian-facing entry anchor.",
		}
	if str(map_runtime.current_world_map_id) != "huangsha_feicheng_region":
		return {
			"ok": false,
			"message": "Huangsha package entry should keep the root world map id while entering Fengshi Gudao.",
		}
	var xibian_to_huangsha_context: Dictionary = map_runtime.get_last_route_context()
	if str(xibian_to_huangsha_context.get("route_id", "")) != "xibian_dashan_to_huangsha_feicheng" or bool(xibian_to_huangsha_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Xibian Dashan -> Huangsha Feicheng should resolve through the dedicated Fengshi route without fallback.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_fengshi_gudao", "path_to_duancheng_waikuo"):
		return {
			"ok": false,
			"message": "Failed to move from Fengshi Gudao into Duancheng Waikuo.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_region" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Fengshi Gudao -> Duancheng Waikuo should land on the north-facing Duancheng entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_region", "path_to_maizhong_shayuan"):
		return {
			"ok": false,
			"message": "Failed to move from Duancheng Waikuo into Maizhong Shayuan.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_maizhong_shayuan" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Duancheng Waikuo -> Maizhong Shayuan should land on the west-facing Maizhong entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_maizhong_shayuan", "path_to_qianzhu_chendian"):
		return {
			"ok": false,
			"message": "Failed to move from Maizhong Shayuan into Qianzhu Chendian.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_qianzhu_chendian" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Maizhong Shayuan -> Qianzhu Chendian should land on the north-facing Qianzhu entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_qianzhu_chendian", "path_to_liusha_bianguan"):
		return {
			"ok": false,
			"message": "Failed to move from Qianzhu Chendian into Liusha Bianguan.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_liusha_bianguan" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Qianzhu Chendian -> Liusha Bianguan should land on the west-facing Liusha entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_liusha_bianguan", "exit_to_nanman"):
		return {
			"ok": false,
			"message": "Liusha Bianguan should exit east into Nanman.",
		}
	if str(map_runtime.current_scene_id) != "nanman_region" or str(map_runtime.current_spawn_id) != "from_huangsha":
		return {
			"ok": false,
			"message": "Liusha Bianguan -> Nanman should land on the Huangsha-facing Nanman spawn.",
		}
	var huangsha_to_nanman_context: Dictionary = map_runtime.get_last_route_context()
	if str(huangsha_to_nanman_context.get("route_id", "")) != "huangsha_feicheng_to_nanman" or bool(huangsha_to_nanman_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Huangsha Feicheng -> Nanman should resolve through the dedicated Liusha route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_nanman"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Nanman before entering Huangsha Feicheng from the east.",
		}
	if not map_router.handle_interaction_point("nanman_region", "exit_to_huangsha"):
		return {
			"ok": false,
			"message": "Nanman should connect directly to Huangsha Feicheng via Liusha Bianguan.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_liusha_bianguan" or str(map_runtime.current_spawn_id) != "from_nanman":
		return {
			"ok": false,
			"message": "Nanman -> Huangsha Feicheng should land on Liusha Bianguan with the Nanman-facing entry anchor.",
		}
	if str(map_runtime.current_world_map_id) != "huangsha_feicheng_region":
		return {
			"ok": false,
			"message": "Nanman -> Huangsha Feicheng should keep the root world map id while entering Liusha Bianguan.",
		}
	var nanman_to_huangsha_context: Dictionary = map_runtime.get_last_route_context()
	if str(nanman_to_huangsha_context.get("route_id", "")) != "nanman_to_huangsha_feicheng" or bool(nanman_to_huangsha_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Nanman -> Huangsha Feicheng should resolve through the dedicated Liusha entry route without fallback.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_liusha_bianguan", "path_to_qianzhu_chendian"):
		return {
			"ok": false,
			"message": "Failed to move from Liusha Bianguan back into Qianzhu Chendian.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_qianzhu_chendian" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Liusha Bianguan -> Qianzhu Chendian should land on the east-facing Qianzhu entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_qianzhu_chendian", "path_to_kumin_jiuli"):
		return {
			"ok": false,
			"message": "Failed to move from Qianzhu Chendian into Kumin Jiuli.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_kumin_jiuli" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Qianzhu Chendian -> Kumin Jiuli should land on the east-facing Kumin entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_kumin_jiuli", "path_to_duancheng_waikuo"):
		return {
			"ok": false,
			"message": "Failed to move from Kumin Jiuli into Duancheng Waikuo.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_region" or str(map_runtime.current_spawn_id) != "from_south":
		return {
			"ok": false,
			"message": "Kumin Jiuli -> Duancheng Waikuo should land on the south-facing Duancheng entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_region", "path_to_fengshi_gudao"):
		return {
			"ok": false,
			"message": "Failed to move from Duancheng Waikuo back into Fengshi Gudao.",
		}
	if str(map_runtime.current_scene_id) != "huangsha_feicheng_fengshi_gudao" or str(map_runtime.current_spawn_id) != "from_south":
		return {
			"ok": false,
			"message": "Duancheng Waikuo -> Fengshi Gudao should land on the south-facing Fengshi entry.",
		}
	if not map_router.handle_interaction_point("huangsha_feicheng_fengshi_gudao", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "Fengshi Gudao should exit north into Xibian Dashan.",
		}
	if str(map_runtime.current_scene_id) != "xibian_dashan_region" or str(map_runtime.current_spawn_id) != "from_huangsha":
		return {
			"ok": false,
			"message": "Fengshi Gudao -> Xibian Dashan should land on the Huangsha-facing Xibian spawn.",
		}
	var huangsha_to_xibian_context: Dictionary = map_runtime.get_last_route_context()
	if str(huangsha_to_xibian_context.get("route_id", "")) != "huangsha_feicheng_to_xibian_dashan" or bool(huangsha_to_xibian_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Huangsha Feicheng -> Xibian Dashan should resolve through the dedicated Fengshi return route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Beijiang before entering Donghai Lieguo.",
		}
	if not map_router.handle_interaction_point("beijiang_region", "exit_to_donghai"):
		return {
			"ok": false,
			"message": "Beijiang should connect directly to Donghai Lieguo via the Xuanyue route.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_xuanyue_zong" or str(map_runtime.current_spawn_id) != "from_beijiang":
		return {
			"ok": false,
			"message": "Beijiang -> Donghai Lieguo should land on Xuanyue Zong with the Beijiang-facing entry anchor.",
		}
	if str(map_runtime.current_world_map_id) != "donghai_lieguo_region":
		return {
			"ok": false,
			"message": "Donghai Lieguo package entry should keep the root world map id while entering Xuanyue Zong.",
		}
	var beijiang_to_donghai_context: Dictionary = map_runtime.get_last_route_context()
	if str(beijiang_to_donghai_context.get("route_id", "")) != "beijiang_to_donghai_lieguo" or bool(beijiang_to_donghai_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Beijiang -> Donghai Lieguo should resolve through the dedicated Xuanyue route without fallback.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_xuanyue_zong", "path_to_beishuo_guo"):
		return {
			"ok": false,
			"message": "Failed to move from Xuanyue Zong into Beishuo Guo.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_beishuo_guo" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Xuanyue Zong -> Beishuo Guo should land on the west-facing Beishuo entry.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_beishuo_guo", "path_to_hengchuan_guo"):
		return {
			"ok": false,
			"message": "Failed to move from Beishuo Guo into Hengchuan Guo.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_region" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Beishuo Guo -> Hengchuan Guo should land on the north-facing Hengchuan entry.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_region", "path_to_chuling_guo"):
		return {
			"ok": false,
			"message": "Failed to move from Hengchuan Guo into Chuling Guo.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_chuling_guo" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Hengchuan Guo -> Chuling Guo should land on the north-facing Chuling entry.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_chuling_guo", "path_to_cangming_zong"):
		return {
			"ok": false,
			"message": "Failed to move from Chuling Guo into Cangming Zong.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_cangming_zong" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Chuling Guo -> Cangming Zong should land on the west-facing Cangming entry.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_cangming_zong", "exit_to_luanxinghai"):
		return {
			"ok": false,
			"message": "Cangming Zong should exit south into Luanxinghai.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_wangdong_dao" or str(map_runtime.current_spawn_id) != "from_donghai":
		return {
			"ok": false,
			"message": "Cangming Zong -> Luanxinghai should land on Wangdong Dao with the Donghai-facing entry anchor.",
		}
	var donghai_to_luanxinghai_context: Dictionary = map_runtime.get_last_route_context()
	if str(donghai_to_luanxinghai_context.get("route_id", "")) != "donghai_lieguo_to_luanxinghai" or bool(donghai_to_luanxinghai_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Donghai Lieguo -> Luanxinghai should resolve through the dedicated Wangdong route without fallback.",
		}
	if not map_router.handle_interaction_point("luanxinghai_wangdong_dao", "path_to_tianjing_jiao"):
		return {
			"ok": false,
			"message": "Failed to move from Wangdong Dao into Tianjing Jiao on the Dayu chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_tianjing_jiao" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Wangdong Dao -> Tianjing Jiao should land on the north-facing Tianjing entry on the Dayu chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_tianjing_jiao", "path_to_longgong"):
		return {
			"ok": false,
			"message": "Failed to move from Tianjing Jiao into Longgong on the Dayu chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_longgong" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Tianjing Jiao -> Longgong should land on the north-facing Longgong entry on the Dayu chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_longgong", "path_to_chenzhu_zhou"):
		return {
			"ok": false,
			"message": "Failed to move from Longgong into Chenzhu Zhou on the Dayu chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_chenzhu_zhou" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Longgong -> Chenzhu Zhou should land on the west-facing Chenzhu entry on the Dayu chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenzhu_zhou", "path_to_zhennan_dao"):
		return {
			"ok": false,
			"message": "Failed to move from Chenzhu Zhou into Zhennan Dao on the Dayu chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_zhennan_dao" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Chenzhu Zhou -> Zhennan Dao should land on the west-facing Zhennan entry on the Dayu chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_zhennan_dao", "exit_to_dayu"):
		return {
			"ok": false,
			"message": "Zhennan Dao should exit south into Dayu on the Donghai-to-Dayu chain.",
		}
	if str(map_runtime.current_scene_id) != "dayu_luanxinghai_kou" or str(map_runtime.current_spawn_id) != "from_luanxinghai":
		return {
			"ok": false,
			"message": "Donghai Lieguo -> Luanxinghai -> Dayu should land on Luanxinghai Kou with the Luanxinghai-facing entry anchor.",
		}
	var donghai_chain_to_dayu_context: Dictionary = map_runtime.get_last_route_context()
	if str(donghai_chain_to_dayu_context.get("route_id", "")) != "luanxinghai_to_dayu" or bool(donghai_chain_to_dayu_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Donghai Lieguo -> Luanxinghai -> Dayu should resolve through the dedicated Zhennan exit route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_luanxinghai"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Luanxinghai before entering Donghai Lieguo from the south.",
		}
	if not map_router.handle_interaction_point("luanxinghai_region", "path_to_chenxing_zhou"):
		return {
			"ok": false,
			"message": "Failed to move from Guixu Dao into Chenxing Zhou on the Donghai chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_chenxing_zhou" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Guixu Dao -> Chenxing Zhou should land on the west-facing Chenxing entry on the Donghai chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenxing_zhou", "path_to_tianjing_jiao"):
		return {
			"ok": false,
			"message": "Failed to move from Chenxing Zhou into Tianjing Jiao on the Donghai chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_tianjing_jiao" or str(map_runtime.current_spawn_id) != "from_south":
		return {
			"ok": false,
			"message": "Chenxing Zhou -> Tianjing Jiao should land on the south-facing Tianjing entry on the Donghai chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_tianjing_jiao", "path_to_wangdong_dao"):
		return {
			"ok": false,
			"message": "Failed to move from Tianjing Jiao into Wangdong Dao.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_wangdong_dao" or str(map_runtime.current_spawn_id) != "from_south":
		return {
			"ok": false,
			"message": "Tianjing Jiao -> Wangdong Dao should land on the south-facing Wangdong entry.",
		}
	if not map_router.handle_interaction_point("luanxinghai_wangdong_dao", "exit_to_donghai"):
		return {
			"ok": false,
			"message": "Wangdong Dao should exit north into Donghai Lieguo.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_cangming_zong" or str(map_runtime.current_spawn_id) != "from_luanxinghai":
		return {
			"ok": false,
			"message": "Luanxinghai -> Donghai Lieguo should land on Cangming Zong with the Luanxinghai-facing entry anchor.",
		}
	var luanxinghai_to_donghai_context: Dictionary = map_runtime.get_last_route_context()
	if str(luanxinghai_to_donghai_context.get("route_id", "")) != "luanxinghai_to_donghai_lieguo" or bool(luanxinghai_to_donghai_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Luanxinghai -> Donghai Lieguo should resolve through the dedicated Wangdong entry route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Beijiang before validating the Donghai return edge.",
		}
	if not map_router.handle_interaction_point("beijiang_region", "exit_to_donghai"):
		return {
			"ok": false,
			"message": "Beijiang should reconnect to Donghai Lieguo for return-edge validation.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_xuanyue_zong", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Xuanyue Zong should return west into Beijiang.",
		}
	if str(map_runtime.current_scene_id) != "beijiang_region" or str(map_runtime.current_spawn_id) != "from_donghai":
		return {
			"ok": false,
			"message": "Xuanyue Zong -> Beijiang should land on the Donghai-facing Beijiang spawn.",
		}
	var donghai_to_beijiang_context: Dictionary = map_runtime.get_last_route_context()
	if str(donghai_to_beijiang_context.get("route_id", "")) != "donghai_lieguo_to_beijiang" or bool(donghai_to_beijiang_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Donghai Lieguo -> Beijiang should resolve through the dedicated Xuanyue return route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_nanman"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Nanman before entering Dayu from the west.",
		}
	if not map_router.handle_interaction_point("nanman_region", "exit_to_dayu"):
		return {
			"ok": false,
			"message": "Nanman should connect directly to Dayu via Bianguan.",
		}
	if str(map_runtime.current_scene_id) != "dayu_bianguan" or str(map_runtime.current_spawn_id) != "from_nanman":
		return {
			"ok": false,
			"message": "Nanman -> Dayu should land on Bianguan with the Nanman-facing entry anchor.",
		}
	if str(map_runtime.current_world_map_id) != "dayu_region":
		return {
			"ok": false,
			"message": "Dayu package entry should keep the root world map id while entering Bianguan.",
		}
	var nanman_to_dayu_context: Dictionary = map_runtime.get_last_route_context()
	if str(nanman_to_dayu_context.get("route_id", "")) != "nanman_to_dayu" or bool(nanman_to_dayu_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Nanman -> Dayu should resolve through the dedicated Bianguan route without fallback.",
		}
	if not map_router.handle_interaction_point("dayu_bianguan", "path_to_yujing_huangdu"):
		return {
			"ok": false,
			"message": "Failed to move from Bianguan into Yujing Huangdu.",
		}
	if str(map_runtime.current_scene_id) != "dayu_region" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Bianguan -> Yujing Huangdu should land on the west-facing Yujing entry.",
		}
	if not map_router.handle_interaction_point("dayu_region", "path_to_tianshi_zuting"):
		return {
			"ok": false,
			"message": "Failed to move from Yujing Huangdu into Tianshi Zuting.",
		}
	if str(map_runtime.current_scene_id) != "dayu_tianshi_zuting" or str(map_runtime.current_spawn_id) != "from_south":
		return {
			"ok": false,
			"message": "Yujing Huangdu -> Tianshi Zuting should land on the south-facing Tianshi entry.",
		}
	if not map_router.handle_interaction_point("dayu_tianshi_zuting", "path_to_zhenxiansi_zongfu"):
		return {
			"ok": false,
			"message": "Failed to move from Tianshi Zuting into Zhenxiansi Zongfu.",
		}
	if str(map_runtime.current_scene_id) != "dayu_zhenxiansi_zongfu" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Tianshi Zuting -> Zhenxiansi Zongfu should land on the west-facing Zhenxiansi entry.",
		}
	if not map_router.handle_interaction_point("dayu_zhenxiansi_zongfu", "path_to_luanxinghai_kou"):
		return {
			"ok": false,
			"message": "Failed to move from Zhenxiansi Zongfu into Luanxinghai Kou.",
		}
	if str(map_runtime.current_scene_id) != "dayu_luanxinghai_kou" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Zhenxiansi Zongfu -> Luanxinghai Kou should land on the west-facing Luanxinghai Kou entry.",
		}
	if not map_router.handle_interaction_point("dayu_luanxinghai_kou", "exit_to_luanxinghai"):
		return {
			"ok": false,
			"message": "Luanxinghai Kou should exit north into Luanxinghai.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_zhennan_dao" or str(map_runtime.current_spawn_id) != "from_dayu":
		return {
			"ok": false,
			"message": "Luanxinghai Kou -> Luanxinghai should land on Zhennan Dao with the Dayu-facing entry anchor.",
		}
	var dayu_to_luanxinghai_context: Dictionary = map_runtime.get_last_route_context()
	if str(dayu_to_luanxinghai_context.get("route_id", "")) != "dayu_to_luanxinghai" or bool(dayu_to_luanxinghai_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Dayu -> Luanxinghai should resolve through the dedicated Zhennan route without fallback.",
		}
	if not map_router.handle_interaction_point("luanxinghai_zhennan_dao", "path_to_chenzhu_zhou"):
		return {
			"ok": false,
			"message": "Failed to move from Zhennan Dao into Chenzhu Zhou on the Zhongzhou return chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_chenzhu_zhou" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Zhennan Dao -> Chenzhu Zhou should land on the east-facing Chenzhu entry on the Zhongzhou return chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenzhu_zhou", "path_to_longgong"):
		return {
			"ok": false,
			"message": "Failed to move from Chenzhu Zhou into Longgong on the Zhongzhou return chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_longgong" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Chenzhu Zhou -> Longgong should land on the east-facing Longgong entry on the Zhongzhou return chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_longgong", "path_to_chenxing_zhou"):
		return {
			"ok": false,
			"message": "Failed to move from Longgong into Chenxing Zhou on the Zhongzhou return chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_chenxing_zhou" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Longgong -> Chenxing Zhou should land on the east-facing Chenxing entry on the Zhongzhou return chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenxing_zhou", "path_to_guixu_dao"):
		return {
			"ok": false,
			"message": "Failed to move from Chenxing Zhou back into Guixu Dao on the Zhongzhou return chain.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_region" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Chenxing Zhou -> Guixu Dao should land on the east-facing Guixu entry on the Zhongzhou return chain.",
		}
	if not map_router.handle_interaction_point("luanxinghai_region", "exit_to_zhongzhou"):
		return {
			"ok": false,
			"message": "Guixu Dao should exit west into Zhongzhou on the Zhongzhou return chain.",
		}
	if str(map_runtime.current_scene_id) != "zhongzhou_region" or str(map_runtime.current_spawn_id) != "from_luanxinghai":
		return {
			"ok": false,
			"message": "Dayu -> Luanxinghai -> Zhongzhou should land on the Luanxinghai-facing Zhongzhou spawn.",
		}
	var dayu_chain_to_zhongzhou_context: Dictionary = map_runtime.get_last_route_context()
	if str(dayu_chain_to_zhongzhou_context.get("route_id", "")) != "luanxinghai_to_zhongzhou" or bool(dayu_chain_to_zhongzhou_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Dayu -> Luanxinghai -> Zhongzhou should resolve through the dedicated Guixu exit route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_luanxinghai"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Luanxinghai before entering Dayu from the north.",
		}
	if not map_router.handle_interaction_point("luanxinghai_region", "path_to_chenxing_zhou"):
		return {
			"ok": false,
			"message": "Failed to move from Guixu Dao into Chenxing Zhou.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_chenxing_zhou" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Guixu Dao -> Chenxing Zhou should land on the west-facing Chenxing entry.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenxing_zhou", "path_to_longgong"):
		return {
			"ok": false,
			"message": "Failed to move from Chenxing Zhou into Longgong.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_longgong" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Chenxing Zhou -> Longgong should land on the west-facing Longgong entry.",
		}
	if not map_router.handle_interaction_point("luanxinghai_longgong", "path_to_chenzhu_zhou"):
		return {
			"ok": false,
			"message": "Failed to move from Longgong into Chenzhu Zhou.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_chenzhu_zhou" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Longgong -> Chenzhu Zhou should land on the west-facing Chenzhu entry.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenzhu_zhou", "path_to_zhennan_dao"):
		return {
			"ok": false,
			"message": "Failed to move from Chenzhu Zhou into Zhennan Dao.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_zhennan_dao" or str(map_runtime.current_spawn_id) != "from_west":
		return {
			"ok": false,
			"message": "Chenzhu Zhou -> Zhennan Dao should land on the west-facing Zhennan entry.",
		}
	if not map_router.handle_interaction_point("luanxinghai_zhennan_dao", "exit_to_dayu"):
		return {
			"ok": false,
			"message": "Zhennan Dao should exit south into Dayu.",
		}
	if str(map_runtime.current_scene_id) != "dayu_luanxinghai_kou" or str(map_runtime.current_spawn_id) != "from_luanxinghai":
		return {
			"ok": false,
			"message": "Luanxinghai -> Dayu should land on Luanxinghai Kou with the Luanxinghai-facing entry anchor.",
		}
	var luanxinghai_to_dayu_context: Dictionary = map_runtime.get_last_route_context()
	if str(luanxinghai_to_dayu_context.get("route_id", "")) != "luanxinghai_to_dayu" or bool(luanxinghai_to_dayu_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Luanxinghai -> Dayu should resolve through the dedicated Zhennan entry route without fallback.",
		}
	if not map_router.handle_interaction_point("dayu_luanxinghai_kou", "path_to_zhenxiansi_zongfu"):
		return {
			"ok": false,
			"message": "Failed to move from Luanxinghai Kou back into Zhenxiansi Zongfu.",
		}
	if str(map_runtime.current_scene_id) != "dayu_zhenxiansi_zongfu" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Luanxinghai Kou -> Zhenxiansi Zongfu should land on the east-facing Zhenxiansi entry.",
		}
	if not map_router.handle_interaction_point("dayu_zhenxiansi_zongfu", "path_to_yujing_huangdu"):
		return {
			"ok": false,
			"message": "Failed to move from Zhenxiansi Zongfu into Yujing Huangdu.",
		}
	if str(map_runtime.current_scene_id) != "dayu_region" or str(map_runtime.current_spawn_id) != "from_north":
		return {
			"ok": false,
			"message": "Zhenxiansi Zongfu -> Yujing Huangdu should land on the north-facing Yujing entry.",
		}
	if not map_router.handle_interaction_point("dayu_region", "path_to_bianguan"):
		return {
			"ok": false,
			"message": "Failed to move from Yujing Huangdu back into Bianguan.",
		}
	if str(map_runtime.current_scene_id) != "dayu_bianguan" or str(map_runtime.current_spawn_id) != "from_east":
		return {
			"ok": false,
			"message": "Yujing Huangdu -> Bianguan should land on the east-facing Bianguan entry.",
		}
	if not map_router.handle_interaction_point("dayu_bianguan", "exit_to_nanman"):
		return {
			"ok": false,
			"message": "Bianguan should exit west into Nanman.",
		}
	if str(map_runtime.current_scene_id) != "nanman_region" or str(map_runtime.current_spawn_id) != "from_dayu":
		return {
			"ok": false,
			"message": "Bianguan -> Nanman should land on the Dayu-facing Nanman spawn.",
		}
	var dayu_to_nanman_context: Dictionary = map_runtime.get_last_route_context()
	if str(dayu_to_nanman_context.get("route_id", "")) != "dayu_to_nanman" or bool(dayu_to_nanman_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Dayu -> Nanman should resolve through the dedicated Bianguan return route without fallback.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Xibian Dashan before Hanshuang entry-B validation.",
		}
	if not map_router.handle_interaction_point("xibian_dashan_region", "exit_to_hanshuang"):
		return {
			"ok": false,
			"message": "Xibian Dashan should connect back to Hanshuang via a north exit.",
		}
	if str(map_runtime.current_scene_id) != "hanshuang_huangyuan_donghe_liekou" or str(map_runtime.current_spawn_id) != "from_xibian_dashan":
		return {
			"ok": false,
			"message": "Xibian Dashan -> Hanshuang should land directly on the Xibian-facing Donghe Liekou entry.",
		}
	var xibian_entry_route_context: Dictionary = map_runtime.get_last_route_context()
	if str(xibian_entry_route_context.get("route_id", "")) != "xibian_dashan_to_hanshuang_huangyuan" or bool(xibian_entry_route_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Xibian Dashan -> Hanshuang should resolve through the dedicated route edge without fallback.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_donghe_liekou", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "Hanshuang exit B should still return to Xibian Dashan from Donghe Liekou.",
		}
	if str(map_runtime.current_scene_id) != "xibian_dashan_region" or str(map_runtime.current_spawn_id) != "from_hanshuang":
		return {
			"ok": false,
			"message": "Hanshuang exit B should use the Hanshuang-facing spawn anchor in Xibian Dashan.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Failed to route from Zhongzhou to Beijiang before entering Hanshuang.",
		}
	if not map_router.handle_interaction_point("beijiang_region", "exit_to_hanshuang"):
		return {
			"ok": false,
			"message": "Beijiang should connect directly back to Hanshuang via a west exit.",
		}
	if str(map_runtime.current_scene_id) != "hanshuang_huangyuan_guzhanchang_bianyuan" or str(map_runtime.current_spawn_id) != "from_beijiang":
		return {
			"ok": false,
			"message": "Beijiang -> Hanshuang should land directly on the Beijiang-facing Guzhanchang Bianyuan entry.",
		}
	var beijiang_entry_route_context: Dictionary = map_runtime.get_last_route_context()
	if str(beijiang_entry_route_context.get("route_id", "")) != "beijiang_to_hanshuang_huangyuan" or bool(beijiang_entry_route_context.get("used_fallback", true)):
		return {
			"ok": false,
			"message": "Beijiang -> Hanshuang should resolve through the dedicated route edge without fallback.",
		}

	if not map_router.handle_interaction_point("hanshuang_huangyuan_guzhanchang_bianyuan", "path_to_maigu_xuepo"):
		return {
			"ok": false,
			"message": "Failed to move from Guzhanchang Bianyuan into Maigu Xuepo.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_maigu_xuepo", "path_to_donghe_liekou"):
		return {
			"ok": false,
			"message": "Failed to move from Maigu Xuepo into Donghe Liekou.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_donghe_liekou", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "Hanshuang exit B should lead into Xibian Dashan.",
		}
	if str(map_runtime.current_scene_id) != "xibian_dashan_region" or str(map_runtime.current_spawn_id) != "from_hanshuang":
		return {
			"ok": false,
			"message": "Hanshuang exit B should use the Hanshuang-facing spawn anchor in Xibian Dashan.",
		}

	if not map_router.handle_interaction_point("xibian_dashan_region", "exit_to_hanshuang"):
		return {
			"ok": false,
			"message": "Failed to route back from Xibian Dashan into Hanshuang for re-entry validation.",
		}
	if str(map_runtime.current_scene_id) != "hanshuang_huangyuan_donghe_liekou":
		return {
			"ok": false,
			"message": "Returning from Xibian Dashan should re-enter Hanshuang at Donghe Liekou.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_donghe_liekou", "path_to_maigu_xuepo"):
		return {
			"ok": false,
			"message": "Failed to move from Donghe Liekou back into Maigu Xuepo.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_maigu_xuepo", "path_to_guzhanchang_bianyuan"):
		return {
			"ok": false,
			"message": "Failed to move from Maigu Xuepo into Guzhanchang Bianyuan for exit A validation.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_guzhanchang_bianyuan", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Hanshuang exit A should lead into Beijiang.",
		}
	if str(map_runtime.current_scene_id) != "beijiang_region" or str(map_runtime.current_spawn_id) != "from_hanshuang":
		return {
			"ok": false,
			"message": "Hanshuang exit A should use the Hanshuang-facing spawn anchor in Beijiang.",
		}

	return {
		"ok": true,
		"details": {
			"map_entry_point": str(point_data.get("point_id", "")),
			"map_entry_preset": str(point_data.get("battle_preset_id", "")),
			"preset_enemy_count": enemies.size(),
			"card_linkage_chest_point": str(chest_point.get("point_id", "")),
			"default_active_map": map_library.get_default_world_map_id(),
			"default_spawn_id": "new_game_spawn",
			"map_definition_count": int(map_library.map_definitions.size()),
			"hanshuang_entry_from_beijiang_scene": "hanshuang_huangyuan_guzhanchang_bianyuan",
			"hanshuang_entry_from_xibian_scene": "hanshuang_huangyuan_donghe_liekou",
			"hanshuang_exit_a_target": "beijiang_region",
			"hanshuang_exit_b_target": "xibian_dashan_region",
			"donghai_root_scene": "donghai_lieguo_region",
			"donghai_root_display_name": "衡川国",
			"donghai_entry_from_beijiang_scene": "donghai_lieguo_xuanyue_zong",
			"donghai_entry_from_luanxinghai_scene": "donghai_lieguo_cangming_zong",
			"huangsha_root_scene": "huangsha_feicheng_region",
			"huangsha_root_display_name": "断城外廓",
			"huangsha_entry_from_xibian_scene": "huangsha_feicheng_fengshi_gudao",
			"huangsha_entry_from_nanman_scene": "huangsha_feicheng_liusha_bianguan",
			"dayu_root_scene": "dayu_region",
			"dayu_root_display_name": "铏炰含鐨囬兘",
			"dayu_entry_from_nanman_scene": "dayu_bianguan",
			"dayu_entry_from_luanxinghai_scene": "dayu_luanxinghai_kou",
			"luanxinghai_root_scene": "luanxinghai_region",
			"luanxinghai_root_display_name": "\u5f52\u589f\u5c9b",
			"luanxinghai_entry_from_zhongzhou_scene": "luanxinghai_region",
			"luanxinghai_entry_from_donghai_scene": "luanxinghai_wangdong_dao",
			"luanxinghai_entry_from_dayu_scene": "luanxinghai_zhennan_dao",
			"overview_region_count": int(overview_validation_result.get("region_count", 0)),
		},
	}


func _validate_luanxinghai_package_truth(map_library: Node) -> Dictionary:
	var map_count := int(map_library.map_definitions.size())
	if map_count != 38:
		return {
			"ok": false,
			"message": "Active map definition truth should contain exactly 38 scenes after expanding Luanxinghai.",
		}

	var expected_luanxinghai_targets := {
		"luanxinghai_wangdong_dao": [
			"donghai_lieguo_region",
			"luanxinghai_tianjing_jiao",
		],
		"luanxinghai_tianjing_jiao": [
			"luanxinghai_wangdong_dao",
			"luanxinghai_chenxing_zhou",
			"luanxinghai_longgong",
			"luanxinghai_chenzhu_zhou",
		],
		"luanxinghai_region": [
			"zhongzhou_region",
			"luanxinghai_chenxing_zhou",
		],
		"luanxinghai_chenxing_zhou": [
			"luanxinghai_region",
			"luanxinghai_tianjing_jiao",
			"luanxinghai_longgong",
		],
		"luanxinghai_longgong": [
			"luanxinghai_chenxing_zhou",
			"luanxinghai_tianjing_jiao",
			"luanxinghai_chenzhu_zhou",
		],
		"luanxinghai_chenzhu_zhou": [
			"luanxinghai_tianjing_jiao",
			"luanxinghai_longgong",
			"luanxinghai_zhennan_dao",
		],
		"luanxinghai_zhennan_dao": [
			"luanxinghai_chenzhu_zhou",
			"dayu_region",
		],
	}

	var expected_meta := {
		"luanxinghai_wangdong_dao": {
			"display_name": "\u671b\u4e1c\u5c9b",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 1,
			"grid_position": Vector2(2, -1),
			"neighbor_scene_ids": ["luanxinghai_tianjing_jiao"],
			"is_external_route_hub": true,
		},
		"luanxinghai_tianjing_jiao": {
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
		},
		"luanxinghai_region": {
			"display_name": "\u5f52\u589f\u5c9b",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 3,
			"grid_position": Vector2(0, 1),
			"neighbor_scene_ids": ["luanxinghai_chenxing_zhou"],
			"is_external_route_hub": true,
		},
		"luanxinghai_chenxing_zhou": {
			"display_name": "\u6c89\u661f\u6d32",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 4,
			"grid_position": Vector2(1, 1),
			"neighbor_scene_ids": ["luanxinghai_region", "luanxinghai_tianjing_jiao", "luanxinghai_longgong"],
			"is_external_route_hub": false,
		},
		"luanxinghai_longgong": {
			"display_name": "\u9f99\u5bab",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 5,
			"grid_position": Vector2(2, 1),
			"neighbor_scene_ids": ["luanxinghai_chenxing_zhou", "luanxinghai_tianjing_jiao", "luanxinghai_chenzhu_zhou"],
			"is_external_route_hub": false,
		},
		"luanxinghai_chenzhu_zhou": {
			"display_name": "\u6c89\u73e0\u6d32",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 6,
			"grid_position": Vector2(3, 1),
			"neighbor_scene_ids": ["luanxinghai_tianjing_jiao", "luanxinghai_longgong", "luanxinghai_zhennan_dao"],
			"is_external_route_hub": false,
		},
		"luanxinghai_zhennan_dao": {
			"display_name": "\u9547\u5357\u5c9b",
			"scene_type": "submap",
			"parent_world_id": "luanxinghai_region",
			"slot_index": 7,
			"grid_position": Vector2(4, 1),
			"neighbor_scene_ids": ["luanxinghai_chenzhu_zhou"],
			"is_external_route_hub": true,
		},
	}

	for map_id in expected_meta.keys():
		var definition: Dictionary = map_library.get_map_definition(str(map_id))
		if definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Luanxinghai package definition for %s." % str(map_id),
			}
		if str(definition.get("display_name", "")) != str(expected_meta[map_id].get("display_name", "")):
			return {
				"ok": false,
				"message": "Luanxinghai package scene %s uses the wrong display name." % str(map_id),
			}
		if str(definition.get("scene_type", "")) != str(expected_meta[map_id].get("scene_type", "")):
			return {
				"ok": false,
				"message": "Luanxinghai package scene %s uses the wrong scene_type." % str(map_id),
			}
		if str(definition.get("parent_world_id", "")) != str(expected_meta[map_id].get("parent_world_id", "")):
			return {
				"ok": false,
				"message": "Luanxinghai package scene %s uses the wrong parent_world_id." % str(map_id),
			}
		if str(definition.get("region_package_display_name", "")) != "\u4e71\u661f\u6d77":
			return {
				"ok": false,
				"message": "Luanxinghai package scene %s should keep the package display name as 乱星海." % str(map_id),
			}
		var meta_validation_result := _validate_luanxinghai_subregion_meta(definition, expected_meta[map_id])
		if not meta_validation_result.get("ok", false):
			return meta_validation_result

	return {
		"ok": true,
		"expected_luanxinghai_targets": expected_luanxinghai_targets,
	}


func _validate_luanxinghai_subregion_meta(definition: Dictionary, expected_meta: Dictionary) -> Dictionary:
	var map_id := str(definition.get("map_id", ""))
	var subregion_meta: Dictionary = definition.get("subregion_meta", {})
	if subregion_meta.is_empty():
		return {
			"ok": false,
			"message": "Luanxinghai package scene %s is missing subregion_meta." % map_id,
		}
	if str(subregion_meta.get("package_region_id", "")) != "luanxinghai_region":
		return {
			"ok": false,
			"message": "Luanxinghai package scene %s is missing the correct package_region_id." % map_id,
		}
	if int(subregion_meta.get("slot_index", 0)) != int(expected_meta.get("slot_index", 0)):
		return {
			"ok": false,
			"message": "Luanxinghai package scene %s has the wrong slot_index." % map_id,
		}
	if Vector2(subregion_meta.get("grid_position", Vector2(-1, -1))) != Vector2(expected_meta.get("grid_position", Vector2.ZERO)):
		return {
			"ok": false,
			"message": "Luanxinghai package scene %s has the wrong grid_position." % map_id,
		}
	if not _same_string_set(subregion_meta.get("neighbor_scene_ids", []), expected_meta.get("neighbor_scene_ids", [])):
		return {
			"ok": false,
			"message": "Luanxinghai package scene %s has the wrong neighbor_scene_ids set." % map_id,
		}
	if bool(subregion_meta.get("is_external_route_hub", false)) != bool(expected_meta.get("is_external_route_hub", false)):
		return {
			"ok": false,
			"message": "Luanxinghai package scene %s has the wrong is_external_route_hub flag." % map_id,
		}
	return {
		"ok": true,
	}


func _validate_donghai_package_truth(map_library: Node) -> Dictionary:
	var map_count := int(map_library.map_definitions.size())
	if map_count != 38:
		return {
			"ok": false,
			"message": "Active map definition truth should contain exactly 38 scenes after expanding Luanxinghai.",
		}

	var expected_donghai_targets := {
		"donghai_lieguo_xuanyue_zong": [
			"beijiang_region",
			"donghai_lieguo_beishuo_guo",
			"donghai_lieguo_heluo_guo",
		],
		"donghai_lieguo_beishuo_guo": [
			"donghai_lieguo_xuanyue_zong",
			"donghai_lieguo_dongyan_guo",
			"donghai_lieguo_region",
		],
		"donghai_lieguo_dongyan_guo": [
			"donghai_lieguo_beishuo_guo",
			"donghai_lieguo_wuze_guo",
		],
		"donghai_lieguo_heluo_guo": [
			"donghai_lieguo_xuanyue_zong",
			"donghai_lieguo_region",
			"donghai_lieguo_lanzhao_guo",
		],
		"donghai_lieguo_region": [
			"donghai_lieguo_beishuo_guo",
			"donghai_lieguo_heluo_guo",
			"donghai_lieguo_wuze_guo",
			"donghai_lieguo_chuling_guo",
		],
		"donghai_lieguo_wuze_guo": [
			"donghai_lieguo_dongyan_guo",
			"donghai_lieguo_region",
			"donghai_lieguo_cangming_zong",
		],
		"donghai_lieguo_lanzhao_guo": [
			"donghai_lieguo_heluo_guo",
			"donghai_lieguo_chuling_guo",
		],
		"donghai_lieguo_chuling_guo": [
			"donghai_lieguo_region",
			"donghai_lieguo_lanzhao_guo",
			"donghai_lieguo_cangming_zong",
		],
		"donghai_lieguo_cangming_zong": [
			"donghai_lieguo_wuze_guo",
			"donghai_lieguo_chuling_guo",
			"luanxinghai_region",
		],
	}

	var expected_meta := {
		"donghai_lieguo_xuanyue_zong": {
			"display_name": "玄岳宗",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 1,
			"grid_position": Vector2(0, 0),
			"neighbor_scene_ids": ["donghai_lieguo_beishuo_guo", "donghai_lieguo_heluo_guo"],
			"is_external_route_hub": true,
		},
		"donghai_lieguo_beishuo_guo": {
			"display_name": "北朔国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 2,
			"grid_position": Vector2(1, 0),
			"neighbor_scene_ids": ["donghai_lieguo_xuanyue_zong", "donghai_lieguo_dongyan_guo", "donghai_lieguo_region"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_dongyan_guo": {
			"display_name": "东燕国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 3,
			"grid_position": Vector2(2, 0),
			"neighbor_scene_ids": ["donghai_lieguo_beishuo_guo", "donghai_lieguo_wuze_guo"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_heluo_guo": {
			"display_name": "河洛国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 4,
			"grid_position": Vector2(0, 1),
			"neighbor_scene_ids": ["donghai_lieguo_xuanyue_zong", "donghai_lieguo_region", "donghai_lieguo_lanzhao_guo"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_region": {
			"display_name": "衡川国",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 5,
			"grid_position": Vector2(1, 1),
			"neighbor_scene_ids": ["donghai_lieguo_beishuo_guo", "donghai_lieguo_heluo_guo", "donghai_lieguo_wuze_guo", "donghai_lieguo_chuling_guo"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_wuze_guo": {
			"display_name": "吴泽国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 6,
			"grid_position": Vector2(2, 1),
			"neighbor_scene_ids": ["donghai_lieguo_dongyan_guo", "donghai_lieguo_region", "donghai_lieguo_cangming_zong"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_lanzhao_guo": {
			"display_name": "岚照国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 7,
			"grid_position": Vector2(0, 2),
			"neighbor_scene_ids": ["donghai_lieguo_heluo_guo", "donghai_lieguo_chuling_guo"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_chuling_guo": {
			"display_name": "楚陵国",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 8,
			"grid_position": Vector2(1, 2),
			"neighbor_scene_ids": ["donghai_lieguo_region", "donghai_lieguo_lanzhao_guo", "donghai_lieguo_cangming_zong"],
			"is_external_route_hub": false,
		},
		"donghai_lieguo_cangming_zong": {
			"display_name": "沧溟宗",
			"scene_type": "submap",
			"parent_world_id": "donghai_lieguo_region",
			"slot_index": 9,
			"grid_position": Vector2(2, 2),
			"neighbor_scene_ids": ["donghai_lieguo_wuze_guo", "donghai_lieguo_chuling_guo"],
			"is_external_route_hub": true,
		},
	}

	for map_id in expected_meta.keys():
		var definition: Dictionary = map_library.get_map_definition(str(map_id))
		if definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Donghai Lieguo package definition for %s." % str(map_id),
			}
		if str(definition.get("display_name", "")) != str(expected_meta[map_id].get("display_name", "")):
			return {
				"ok": false,
				"message": "Donghai package scene %s uses the wrong display name." % str(map_id),
			}
		if str(definition.get("scene_type", "")) != str(expected_meta[map_id].get("scene_type", "")):
			return {
				"ok": false,
				"message": "Donghai package scene %s uses the wrong scene_type." % str(map_id),
			}
		if str(definition.get("parent_world_id", "")) != str(expected_meta[map_id].get("parent_world_id", "")):
			return {
				"ok": false,
				"message": "Donghai package scene %s uses the wrong parent_world_id." % str(map_id),
			}
		if str(definition.get("region_package_display_name", "")) != "东海列国":
			return {
				"ok": false,
				"message": "Donghai package scene %s should keep 东海列国 as the package display name." % str(map_id),
			}
		var meta_validation_result := _validate_donghai_subregion_meta(definition, expected_meta[map_id])
		if not meta_validation_result.get("ok", false):
			return meta_validation_result

	return {
		"ok": true,
		"expected_donghai_targets": expected_donghai_targets,
	}


func _validate_donghai_subregion_meta(definition: Dictionary, expected_meta: Dictionary) -> Dictionary:
	var map_id := str(definition.get("map_id", ""))
	var subregion_meta: Dictionary = definition.get("subregion_meta", {})
	if subregion_meta.is_empty():
		return {
			"ok": false,
			"message": "Donghai package scene %s is missing subregion_meta." % map_id,
		}
	if str(subregion_meta.get("package_region_id", "")) != "donghai_lieguo_region":
		return {
			"ok": false,
			"message": "Donghai package scene %s is missing the correct package_region_id." % map_id,
		}
	if int(subregion_meta.get("slot_index", 0)) != int(expected_meta.get("slot_index", 0)):
		return {
			"ok": false,
			"message": "Donghai package scene %s has the wrong slot_index." % map_id,
		}
	if Vector2(subregion_meta.get("grid_position", Vector2(-1, -1))) != Vector2(expected_meta.get("grid_position", Vector2.ZERO)):
		return {
			"ok": false,
			"message": "Donghai package scene %s has the wrong grid_position." % map_id,
		}
	if not _same_string_set(subregion_meta.get("neighbor_scene_ids", []), expected_meta.get("neighbor_scene_ids", [])):
		return {
			"ok": false,
			"message": "Donghai package scene %s has the wrong neighbor_scene_ids set." % map_id,
		}
	if bool(subregion_meta.get("is_external_route_hub", false)) != bool(expected_meta.get("is_external_route_hub", false)):
		return {
			"ok": false,
			"message": "Donghai package scene %s has the wrong is_external_route_hub flag." % map_id,
		}
	return {
		"ok": true,
	}


func _validate_huangsha_package_truth(map_library: Node) -> Dictionary:
	var expected_huangsha_targets := {
		"huangsha_feicheng_fengshi_gudao": [
			"huangsha_feicheng_region",
			"xibian_dashan_region",
		],
		"huangsha_feicheng_region": [
			"huangsha_feicheng_fengshi_gudao",
			"huangsha_feicheng_maizhong_shayuan",
			"huangsha_feicheng_kumin_jiuli",
		],
		"huangsha_feicheng_maizhong_shayuan": [
			"huangsha_feicheng_region",
			"huangsha_feicheng_qianzhu_chendian",
		],
		"huangsha_feicheng_kumin_jiuli": [
			"huangsha_feicheng_region",
			"huangsha_feicheng_qianzhu_chendian",
		],
		"huangsha_feicheng_qianzhu_chendian": [
			"huangsha_feicheng_maizhong_shayuan",
			"huangsha_feicheng_kumin_jiuli",
			"huangsha_feicheng_liusha_bianguan",
		],
		"huangsha_feicheng_liusha_bianguan": [
			"huangsha_feicheng_qianzhu_chendian",
			"nanman_region",
		],
	}

	var expected_meta := {
		"huangsha_feicheng_fengshi_gudao": {
			"display_name": "风蚀古道",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 1,
			"grid_position": Vector2(0, 0),
			"neighbor_scene_ids": ["huangsha_feicheng_region"],
			"is_external_route_hub": true,
		},
		"huangsha_feicheng_region": {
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
		},
		"huangsha_feicheng_maizhong_shayuan": {
			"display_name": "埋钟沙原",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 3,
			"grid_position": Vector2(1, 1),
			"neighbor_scene_ids": ["huangsha_feicheng_region", "huangsha_feicheng_qianzhu_chendian"],
			"is_external_route_hub": false,
		},
		"huangsha_feicheng_kumin_jiuli": {
			"display_name": "枯民旧里",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 4,
			"grid_position": Vector2(0, 2),
			"neighbor_scene_ids": ["huangsha_feicheng_region", "huangsha_feicheng_qianzhu_chendian"],
			"is_external_route_hub": false,
		},
		"huangsha_feicheng_qianzhu_chendian": {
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
		},
		"huangsha_feicheng_liusha_bianguan": {
			"display_name": "流沙边关",
			"scene_type": "submap",
			"parent_world_id": "huangsha_feicheng_region",
			"slot_index": 6,
			"grid_position": Vector2(2, 2),
			"neighbor_scene_ids": ["huangsha_feicheng_qianzhu_chendian"],
			"is_external_route_hub": true,
		},
	}

	for map_id in expected_meta.keys():
		var definition: Dictionary = map_library.get_map_definition(str(map_id))
		if definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Huangsha Feicheng package definition for %s." % str(map_id),
			}
		if str(definition.get("display_name", "")) != str(expected_meta[map_id].get("display_name", "")):
			return {
				"ok": false,
				"message": "Huangsha package scene %s uses the wrong display name." % str(map_id),
			}
		if str(definition.get("scene_type", "")) != str(expected_meta[map_id].get("scene_type", "")):
			return {
				"ok": false,
				"message": "Huangsha package scene %s uses the wrong scene_type." % str(map_id),
			}
		if str(definition.get("parent_world_id", "")) != str(expected_meta[map_id].get("parent_world_id", "")):
			return {
				"ok": false,
				"message": "Huangsha package scene %s uses the wrong parent_world_id." % str(map_id),
			}
		if str(definition.get("region_package_display_name", "")) != "黄沙废城":
			return {
				"ok": false,
				"message": "Huangsha package scene %s should keep 黄沙废城 as the package display name." % str(map_id),
			}
		var meta_validation_result := _validate_huangsha_subregion_meta(definition, expected_meta[map_id])
		if not meta_validation_result.get("ok", false):
			return meta_validation_result

	return {
		"ok": true,
		"expected_huangsha_targets": expected_huangsha_targets,
	}


func _validate_huangsha_subregion_meta(definition: Dictionary, expected_meta: Dictionary) -> Dictionary:
	var map_id := str(definition.get("map_id", ""))
	var subregion_meta: Dictionary = definition.get("subregion_meta", {})
	if subregion_meta.is_empty():
		return {
			"ok": false,
			"message": "Huangsha package scene %s is missing subregion_meta." % map_id,
		}
	if str(subregion_meta.get("package_region_id", "")) != "huangsha_feicheng_region":
		return {
			"ok": false,
			"message": "Huangsha package scene %s is missing the correct package_region_id." % map_id,
		}
	if int(subregion_meta.get("slot_index", 0)) != int(expected_meta.get("slot_index", 0)):
		return {
			"ok": false,
			"message": "Huangsha package scene %s has the wrong slot_index." % map_id,
		}
	if Vector2(subregion_meta.get("grid_position", Vector2(-1, -1))) != Vector2(expected_meta.get("grid_position", Vector2.ZERO)):
		return {
			"ok": false,
			"message": "Huangsha package scene %s has the wrong grid_position." % map_id,
		}
	if not _same_string_set(subregion_meta.get("neighbor_scene_ids", []), expected_meta.get("neighbor_scene_ids", [])):
		return {
			"ok": false,
			"message": "Huangsha package scene %s has the wrong neighbor_scene_ids set." % map_id,
		}
	if bool(subregion_meta.get("is_external_route_hub", false)) != bool(expected_meta.get("is_external_route_hub", false)):
		return {
			"ok": false,
			"message": "Huangsha package scene %s has the wrong is_external_route_hub flag." % map_id,
		}
	return {
		"ok": true,
	}


func _validate_dayu_package_truth(map_library: Node) -> Dictionary:
	var expected_dayu_targets := {
		"dayu_tianshi_zuting": [
			"dayu_zhenxiansi_zongfu",
			"dayu_region",
		],
		"dayu_zhenxiansi_zongfu": [
			"dayu_tianshi_zuting",
			"dayu_region",
			"dayu_luanxinghai_kou",
		],
		"dayu_region": [
			"dayu_tianshi_zuting",
			"dayu_zhenxiansi_zongfu",
			"dayu_bianguan",
		],
		"dayu_bianguan": [
			"dayu_region",
			"nanman_region",
		],
		"dayu_luanxinghai_kou": [
			"dayu_zhenxiansi_zongfu",
			"luanxinghai_region",
		],
	}

	var expected_meta := {
		"dayu_tianshi_zuting": {
			"display_name": "天师祖庭",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 1,
			"grid_position": Vector2(0, 0),
			"neighbor_scene_ids": ["dayu_zhenxiansi_zongfu", "dayu_region"],
			"is_external_route_hub": false,
		},
		"dayu_zhenxiansi_zongfu": {
			"display_name": "镇仙司总府",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 2,
			"grid_position": Vector2(4, 0),
			"neighbor_scene_ids": ["dayu_tianshi_zuting", "dayu_region", "dayu_luanxinghai_kou"],
			"is_external_route_hub": false,
		},
		"dayu_region": {
			"display_name": "虞京皇都",
			"scene_type": "region",
			"parent_world_id": "",
			"slot_index": 3,
			"grid_position": Vector2(2, 2),
			"neighbor_scene_ids": ["dayu_tianshi_zuting", "dayu_zhenxiansi_zongfu", "dayu_bianguan"],
			"is_external_route_hub": false,
		},
		"dayu_bianguan": {
			"display_name": "边关",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 4,
			"grid_position": Vector2(-1, 2),
			"neighbor_scene_ids": ["dayu_region"],
			"is_external_route_hub": true,
		},
		"dayu_luanxinghai_kou": {
			"display_name": "乱星海口",
			"scene_type": "submap",
			"parent_world_id": "dayu_region",
			"slot_index": 5,
			"grid_position": Vector2(5, 0),
			"neighbor_scene_ids": ["dayu_zhenxiansi_zongfu"],
			"is_external_route_hub": true,
		},
	}

	for map_id in expected_meta.keys():
		var definition: Dictionary = map_library.get_map_definition(str(map_id))
		if definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Dayu package definition for %s." % str(map_id),
			}
		if str(definition.get("display_name", "")) != str(expected_meta[map_id].get("display_name", "")):
			return {
				"ok": false,
				"message": "Dayu package scene %s uses the wrong display name." % str(map_id),
			}
		if str(definition.get("scene_type", "")) != str(expected_meta[map_id].get("scene_type", "")):
			return {
				"ok": false,
				"message": "Dayu package scene %s uses the wrong scene_type." % str(map_id),
			}
		if str(definition.get("parent_world_id", "")) != str(expected_meta[map_id].get("parent_world_id", "")):
			return {
				"ok": false,
				"message": "Dayu package scene %s uses the wrong parent_world_id." % str(map_id),
			}
		if str(definition.get("region_package_display_name", "")) != "大虞":
			return {
				"ok": false,
				"message": "Dayu package scene %s should keep ?? as the package display name." % str(map_id),
			}
		var meta_validation_result := _validate_dayu_subregion_meta(definition, expected_meta[map_id])
		if not meta_validation_result.get("ok", false):
			return meta_validation_result

	return {
		"ok": true,
		"expected_dayu_targets": expected_dayu_targets,
	}


func _validate_dayu_subregion_meta(definition: Dictionary, expected_meta: Dictionary) -> Dictionary:
	var map_id := str(definition.get("map_id", ""))
	var subregion_meta: Dictionary = definition.get("subregion_meta", {})
	if subregion_meta.is_empty():
		return {
			"ok": false,
			"message": "Dayu package scene %s is missing subregion_meta." % map_id,
		}
	if str(subregion_meta.get("package_region_id", "")) != "dayu_region":
		return {
			"ok": false,
			"message": "Dayu package scene %s is missing the correct package_region_id." % map_id,
		}
	if int(subregion_meta.get("slot_index", 0)) != int(expected_meta.get("slot_index", 0)):
		return {
			"ok": false,
			"message": "Dayu package scene %s has the wrong slot_index." % map_id,
		}
	if Vector2(subregion_meta.get("grid_position", Vector2(-1, -1))) != Vector2(expected_meta.get("grid_position", Vector2.ZERO)):
		return {
			"ok": false,
			"message": "Dayu package scene %s has the wrong grid_position." % map_id,
		}
	if not _same_string_set(subregion_meta.get("neighbor_scene_ids", []), expected_meta.get("neighbor_scene_ids", [])):
		return {
			"ok": false,
			"message": "Dayu package scene %s has the wrong neighbor_scene_ids set." % map_id,
		}
	if bool(subregion_meta.get("is_external_route_hub", false)) != bool(expected_meta.get("is_external_route_hub", false)):
		return {
			"ok": false,
			"message": "Dayu package scene %s has the wrong is_external_route_hub flag." % map_id,
		}
	return {
		"ok": true,
	}


func _validate_region_topology_truth(map_library: Node, expected_single_region_targets: Dictionary) -> Dictionary:
	var topologies: Dictionary = map_library.get_region_topologies()
	if topologies.size() != 9:
		return {
			"ok": false,
			"message": "Region topology truth should contain exactly 9 active states.",
		}

	var expected_logical_positions := {
		"hanshuang_huangyuan_region": Vector2(0, 0),
		"beijiang_region": Vector2(1, 0),
		"donghai_lieguo_region": Vector2(2, 0),
		"xibian_dashan_region": Vector2(0, 1),
		"zhongzhou_region": Vector2(1, 1),
		"luanxinghai_region": Vector2(2, 1),
		"huangsha_feicheng_region": Vector2(0, 2),
		"nanman_region": Vector2(1, 2),
		"dayu_region": Vector2(2, 2),
	}
	for region_id in expected_logical_positions.keys():
		var topology: Dictionary = map_library.get_region_topology(str(region_id))
		if topology.is_empty():
			return {
				"ok": false,
				"message": "Missing topology entry for %s." % str(region_id),
			}
		if Vector2(topology.get("logical_position", Vector2(-1, -1))) != expected_logical_positions[region_id]:
			return {
				"ok": false,
				"message": "Topology entry %s has the wrong logical_position." % str(region_id),
			}
		if Vector2(topology.get("overview_position", Vector2.ZERO)) == Vector2.ZERO:
			return {
				"ok": false,
				"message": "Topology entry %s is missing the overview_position." % str(region_id),
			}

	var expected_topology_neighbors := expected_single_region_targets.duplicate(true)
	expected_topology_neighbors["hanshuang_huangyuan_region"] = ["beijiang_region", "xibian_dashan_region"]
	expected_topology_neighbors["donghai_lieguo_region"] = ["beijiang_region", "luanxinghai_region"]
	expected_topology_neighbors["luanxinghai_region"] = ["donghai_lieguo_region", "zhongzhou_region", "dayu_region"]
	expected_topology_neighbors["huangsha_feicheng_region"] = ["xibian_dashan_region", "nanman_region"]
	expected_topology_neighbors["dayu_region"] = ["luanxinghai_region", "nanman_region"]
	for region_id in expected_topology_neighbors.keys():
		if not _same_string_set(map_library.get_region_neighbor_ids(str(region_id)), expected_topology_neighbors[region_id]):
			return {
				"ok": false,
				"message": "Topology entry %s has the wrong neighbor set." % str(region_id),
			}

	for direction_expectation in [
		{"source": "hanshuang_huangyuan_region", "target": "beijiang_region", "direction": "east"},
		{"source": "hanshuang_huangyuan_region", "target": "xibian_dashan_region", "direction": "south"},
		{"source": "beijiang_region", "target": "zhongzhou_region", "direction": "south"},
		{"source": "xibian_dashan_region", "target": "huangsha_feicheng_region", "direction": "south"},
		{"source": "zhongzhou_region", "target": "nanman_region", "direction": "south"},
		{"source": "zhongzhou_region", "target": "xibian_dashan_region", "direction": "west"},
		{"source": "nanman_region", "target": "huangsha_feicheng_region", "direction": "west"},
		{"source": "nanman_region", "target": "dayu_region", "direction": "east"},
		{"source": "luanxinghai_region", "target": "donghai_lieguo_region", "direction": "north"},
		{"source": "luanxinghai_region", "target": "dayu_region", "direction": "south"},
	]:
		if map_library.get_region_direction(
			str(direction_expectation.get("source", "")),
			str(direction_expectation.get("target", ""))
		) != str(direction_expectation.get("direction", "")):
			return {
				"ok": false,
				"message": "Topology direction %s -> %s is wrong." % [
					str(direction_expectation.get("source", "")),
					str(direction_expectation.get("target", "")),
				],
			}

	return {
		"ok": true,
	}


func _validate_route_entry_truth(map_library: Node) -> Dictionary:
	var hanshuang_entries: Array = map_library.get_region_entry_routes("hanshuang_huangyuan_region")
	if hanshuang_entries.size() != 2:
		return {
			"ok": false,
			"message": "Hanshuang should expose exactly two route-driven external entry definitions.",
		}
	var donghai_entries: Array = map_library.get_region_entry_routes("donghai_lieguo_region")
	if donghai_entries.size() != 2:
		return {
			"ok": false,
			"message": "Donghai Lieguo should expose exactly two route-driven external entry definitions.",
		}
	var huangsha_entries: Array = map_library.get_region_entry_routes("huangsha_feicheng_region")
	if huangsha_entries.size() != 2:
		return {
			"ok": false,
			"message": "Huangsha Feicheng should expose exactly two route-driven external entry definitions.",
		}
	var luanxinghai_entries: Array = map_library.get_region_entry_routes("luanxinghai_region")
	if luanxinghai_entries.size() != 3:
		return {
			"ok": false,
			"message": "Luanxinghai should expose exactly three route-driven external entry definitions.",
		}
	var dayu_entries: Array = map_library.get_region_entry_routes("dayu_region")
	if dayu_entries.size() != 2:
		return {
			"ok": false,
			"message": "Dayu should expose exactly two route-driven external entry definitions.",
		}

	var expected_entry_targets := {
		"beijiang_to_hanshuang_huangyuan": {
			"scene_id": "hanshuang_huangyuan_guzhanchang_bianyuan",
			"spawn_id": "from_beijiang",
			"reverse_route_id": "hanshuang_huangyuan_to_beijiang",
			"reverse_source_map_id": "hanshuang_huangyuan_guzhanchang_bianyuan",
			"reverse_point_id": "exit_to_beijiang",
		},
		"xibian_dashan_to_hanshuang_huangyuan": {
			"scene_id": "hanshuang_huangyuan_donghe_liekou",
			"spawn_id": "from_xibian_dashan",
			"reverse_route_id": "hanshuang_huangyuan_to_xibian_dashan",
			"reverse_source_map_id": "hanshuang_huangyuan_donghe_liekou",
			"reverse_point_id": "exit_to_xibian_dashan",
		},
		"beijiang_to_donghai_lieguo": {
			"scene_id": "donghai_lieguo_xuanyue_zong",
			"spawn_id": "from_beijiang",
			"reverse_route_id": "donghai_lieguo_to_beijiang",
			"reverse_source_map_id": "donghai_lieguo_xuanyue_zong",
			"reverse_point_id": "exit_to_beijiang",
		},
		"luanxinghai_to_donghai_lieguo": {
			"scene_id": "donghai_lieguo_cangming_zong",
			"spawn_id": "from_luanxinghai",
			"reverse_route_id": "donghai_lieguo_to_luanxinghai",
			"reverse_source_map_id": "donghai_lieguo_cangming_zong",
			"reverse_point_id": "exit_to_luanxinghai",
		},
		"xibian_dashan_to_huangsha_feicheng": {
			"scene_id": "huangsha_feicheng_fengshi_gudao",
			"spawn_id": "from_xibian_dashan",
			"reverse_route_id": "huangsha_feicheng_to_xibian_dashan",
			"reverse_source_map_id": "huangsha_feicheng_fengshi_gudao",
			"reverse_point_id": "exit_to_xibian_dashan",
		},
		"nanman_to_huangsha_feicheng": {
			"scene_id": "huangsha_feicheng_liusha_bianguan",
			"spawn_id": "from_nanman",
			"reverse_route_id": "huangsha_feicheng_to_nanman",
			"reverse_source_map_id": "huangsha_feicheng_liusha_bianguan",
			"reverse_point_id": "exit_to_nanman",
		},
		"zhongzhou_to_luanxinghai": {
			"scene_id": "luanxinghai_region",
			"spawn_id": "from_zhongzhou",
			"reverse_route_id": "luanxinghai_to_zhongzhou",
			"reverse_source_map_id": "luanxinghai_region",
			"reverse_point_id": "exit_to_zhongzhou",
		},
		"donghai_lieguo_to_luanxinghai": {
			"scene_id": "luanxinghai_wangdong_dao",
			"spawn_id": "from_donghai",
			"reverse_route_id": "luanxinghai_to_donghai_lieguo",
			"reverse_source_map_id": "luanxinghai_wangdong_dao",
			"reverse_point_id": "exit_to_donghai",
		},
		"dayu_to_luanxinghai": {
			"scene_id": "luanxinghai_zhennan_dao",
			"spawn_id": "from_dayu",
			"reverse_route_id": "luanxinghai_to_dayu",
			"reverse_source_map_id": "luanxinghai_zhennan_dao",
			"reverse_point_id": "exit_to_dayu",
		},
		"nanman_to_dayu": {
			"scene_id": "dayu_bianguan",
			"spawn_id": "from_nanman",
			"reverse_route_id": "dayu_to_nanman",
			"reverse_source_map_id": "dayu_bianguan",
			"reverse_point_id": "exit_to_nanman",
		},
		"luanxinghai_to_dayu": {
			"scene_id": "dayu_luanxinghai_kou",
			"spawn_id": "from_luanxinghai",
			"reverse_route_id": "dayu_to_luanxinghai",
			"reverse_source_map_id": "dayu_luanxinghai_kou",
			"reverse_point_id": "exit_to_luanxinghai",
		},
	}

	for route_id in expected_entry_targets.keys():
		var route_definition: Dictionary = map_library.get_route_definition(str(route_id))
		if route_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing route definition %s." % str(route_id),
			}
		if str(route_definition.get("target_entry_scene_id", "")) != str(expected_entry_targets[route_id].get("scene_id", "")):
			return {
				"ok": false,
				"message": "Route %s resolves to the wrong entry scene." % str(route_id),
			}
		if str(route_definition.get("target_entry_anchor_id", "")) != str(expected_entry_targets[route_id].get("spawn_id", "")):
			return {
				"ok": false,
				"message": "Route %s resolves to the wrong entry anchor." % str(route_id),
			}
		if str(route_definition.get("reverse_route_id", "")) != str(expected_entry_targets[route_id].get("reverse_route_id", "")):
			return {
				"ok": false,
				"message": "Route %s is missing the expected reverse route mapping." % str(route_id),
			}
		var reverse_route_definition: Dictionary = map_library.get_route_definition(str(expected_entry_targets[route_id].get("reverse_route_id", "")))
		if reverse_route_definition.is_empty():
			return {
				"ok": false,
				"message": "Route %s is missing the reverse route definition payload." % str(route_id),
			}
		if str(reverse_route_definition.get("source_map_id", "")) != str(expected_entry_targets[route_id].get("reverse_source_map_id", "")):
			return {
				"ok": false,
				"message": "Route %s reverse edge resolves from the wrong source_map_id." % str(route_id),
			}
		if str(reverse_route_definition.get("point_id", "")) != str(expected_entry_targets[route_id].get("reverse_point_id", "")):
			return {
				"ok": false,
				"message": "Route %s reverse edge resolves from the wrong exit point id." % str(route_id),
			}
	return {
		"ok": true,
	}


func _validate_exit_point_direction(
	map_library: Node,
	map_id: String,
	point_id: String,
	expected_direction: String,
	expected_target_map_id: String,
	label_snippet: String
) -> Dictionary:
	var point_data: Dictionary = map_library.get_point_definition(map_id, point_id)
	if point_data.is_empty():
		return {
			"ok": false,
			"message": "Missing exit point %s on %s." % [point_id, map_id],
		}
	if str(point_data.get("target_map_id", "")) != expected_target_map_id:
		return {
			"ok": false,
			"message": "Exit point %s on %s targets the wrong state." % [point_id, map_id],
		}
	if Vector2(point_data.get("position", Vector2.ZERO)) != map_library.get_region_edge_point_position(expected_direction):
		return {
			"ok": false,
			"message": "Exit point %s on %s is placed on the wrong side of the map." % [point_id, map_id],
		}
	var point_label := str(point_data.get("label", ""))
	var point_description := str(point_data.get("description", ""))
	if label_snippet.is_empty():
		return {
			"ok": true,
		}
	if point_label.find(label_snippet) == -1 or point_description.find(label_snippet) == -1:
		return {
			"ok": false,
			"message": "Exit point %s on %s is missing the expected direction copy." % [point_id, map_id],
		}
	return {
		"ok": true,
	}


func _validate_region_overview_graph(map_library: Node, current_region_id: String) -> Dictionary:
	var graph: Control = RegionOverviewGraphScene.instantiate()
	graph.size = Vector2(860, 320)
	_root().add_child(graph)
	graph.call("refresh_graph", current_region_id)
	var snapshot: Dictionary = graph.call("get_rendered_region_snapshot")
	graph.queue_free()

	var topologies: Dictionary = map_library.get_region_topologies()
	if snapshot.size() != topologies.size():
		return {
			"ok": false,
			"message": "Region overview graph did not render every active state node.",
		}
	for region_id in topologies.keys():
		if not snapshot.has(region_id):
			return {
				"ok": false,
				"message": "Region overview graph is missing node %s." % str(region_id),
			}
		var node_snapshot: Dictionary = snapshot.get(region_id, {})
		var node_center := Vector2(node_snapshot.get("center", Vector2.ZERO))
		if node_center == Vector2.ZERO:
			return {
				"ok": false,
				"message": "Region overview graph node %s did not produce a rendered center." % str(region_id),
			}
		if str(region_id) == current_region_id and not bool(node_snapshot.get("is_current", false)):
			return {
				"ok": false,
				"message": "Region overview graph failed to highlight the current state node.",
			}
	for source_region_id in topologies.keys():
		var source_logical := Vector2(topologies.get(source_region_id, {}).get("logical_position", Vector2.ZERO))
		var source_center := Vector2(snapshot.get(source_region_id, {}).get("center", Vector2.ZERO))
		for target_region_id in topologies.keys():
			if source_region_id == target_region_id:
				continue
			var target_logical := Vector2(topologies.get(target_region_id, {}).get("logical_position", Vector2.ZERO))
			var target_center := Vector2(snapshot.get(target_region_id, {}).get("center", Vector2.ZERO))
			if source_logical.x < target_logical.x and source_center.x >= target_center.x:
				return {
					"ok": false,
					"message": "Region overview graph broke horizontal ordering for %s and %s." % [str(source_region_id), str(target_region_id)],
				}
			if source_logical.y < target_logical.y and source_center.y >= target_center.y:
				return {
					"ok": false,
					"message": "Region overview graph broke vertical ordering for %s and %s." % [str(source_region_id), str(target_region_id)],
				}
	return {
		"ok": true,
		"region_count": snapshot.size(),
	}


func _validate_map_page_interaction_shell(map_runtime: Node) -> Dictionary:
	map_runtime.start_new_run()
	_root().get_node("SceneRouter").consume_pending_main_hub_page()
	var main_hub := _mount_validation_control(MainHubScene, Vector2(1480, 820))
	if main_hub.has_method("_refresh_responsive_shell"):
		main_hub.call("_refresh_responsive_shell")
	await process_frame
	await process_frame
	if main_hub.has_method("_refresh_responsive_shell"):
		main_hub.call("_refresh_responsive_shell")

	var panel_overlay := main_hub.get_node_or_null("MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay") as Control
	var scene_host := main_hub.get_node_or_null("MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/SceneHost") as Control
	var scene_mount := main_hub.get_node_or_null("MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/SceneHost/SceneMount") as Control
	var map_page := main_hub.get_node_or_null("MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages/MapPage") as Control
	if panel_overlay == null or scene_host == null or scene_mount == null or map_page == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub did not expose the scene host and shared panel overlay through the new shell structure.",
		}
	if not main_hub.has_method("get_active_panel_key") or str(main_hub.call("get_active_panel_key")) != "":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub should default to zero open panels so the current scene remains the root display.",
		}
	if panel_overlay.visible:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub should keep the function panel overlay hidden until the player explicitly opens one.",
		}
	if scene_mount.get_child_count() != 1:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Scene host failed to keep exactly one active runtime scene mounted by default.",
		}
	if map_page.get_node_or_null("ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/MapMount") != null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map panel should no longer host the runtime scene directly; it must remain a read-only overlay panel.",
		}

	var overlay := scene_host.get_node_or_null("ItemContainerOverlay") as Control
	if overlay == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Scene host is missing the managed interaction overlay node.",
		}

	var map_scene := scene_mount.get_child(0) as Control
	if map_scene == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Mounted scene host child is not a Control-backed runtime scene.",
		}

	if map_scene.has_method("_refresh_canvas_layout"):
		map_scene.call("_refresh_canvas_layout")

	var map_viewport := map_scene.get_node_or_null("SceneLayout/MapFrame/MapViewport") as Control
	var map_surface := map_scene.get_node_or_null("SceneLayout/MapFrame/MapViewport/MapSurface") as Control
	var point_layer := map_scene.get_node_or_null("SceneLayout/MapFrame/MapViewport/MapSurface/PointLayer") as Control
	var player_marker := map_scene.get_node_or_null("SceneLayout/MapFrame/MapViewport/MapSurface/PlayerMarker") as ColorRect
	var instruction_label := map_scene.get_node_or_null("SceneLayout/InstructionLabel") as Label
	if map_viewport == null or map_surface == null or point_layer == null or player_marker == null or instruction_label == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Scene host regression mount is missing the expected viewport/business/input nodes.",
		}
	if map_surface.get_parent() != map_viewport:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map business canvas must be mounted under the dedicated layout viewport, not directly under the shell container.",
		}

	var render_state: Dictionary = map_scene.call("get_canvas_render_state")
	var viewport_size := Vector2(render_state.get("viewport_size", Vector2.ZERO))
	var draw_size := Vector2(render_state.get("draw_size", Vector2.ZERO))
	var draw_offset := Vector2(render_state.get("offset", Vector2.ZERO))
	if viewport_size == Vector2.ZERO or draw_size == Vector2.ZERO or float(render_state.get("scale", 0.0)) <= 0.0:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map layout viewport did not produce a valid render transform.",
		}
	if viewport_size.x < 320.0 or viewport_size.y < 180.0 or draw_size.x < 240.0 or draw_size.y < 140.0:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Default scene viewport collapsed below the minimum playable size after the MainHub UI refactor.",
		}

	var player_center := Vector2(map_scene.call("get_player_center"))
	var displayed_player := Vector2(map_scene.call("canvas_to_viewport_position", player_center))
	if not Rect2(draw_offset, draw_size).grow(2.0).has_point(displayed_player):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Player marker is no longer visible inside the rendered map area. viewport=%s draw=%s offset=%s player=%s displayed=%s" % [
				viewport_size,
				draw_size,
				draw_offset,
				player_center,
				displayed_player,
			],
		}
	if not bool(player_marker.visible):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Player marker node is unexpectedly hidden after the UI layout refactor.",
		}

	var empty_space_click := Vector2(map_scene.call("canvas_to_viewport_position", Vector2(700, 340)))
	var player_before_move := player_center
	if not bool(map_scene.call("request_move_to_viewport_position", empty_space_click)):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map viewport no longer forwards empty-space clicks into the existing move chain.",
		}
	for _step in range(8):
		map_scene.call("_process", 0.12)
	var player_after_move := Vector2(map_scene.call("get_player_center"))
	if player_after_move.distance_to(player_before_move) <= 1.0:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Scene runtime regression: player did not move after the viewport click was forwarded.",
		}

	_dispatch_main_hub_shortcut(main_hub, KEY_M)
	if not panel_overlay.visible or not map_page.visible or str(main_hub.call("get_active_panel_key")) != "map":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing M should expose the shared map overlay without replacing the runtime scene host.",
		}
	if scene_mount.get_child_count() != 1 or scene_mount.get_child(0) != map_scene:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Opening the map panel should not unload or replace the currently mounted runtime scene.",
		}
	if map_page.has_method("_refresh_responsive_layout"):
		map_page.call("_refresh_responsive_layout")
	if map_page.has_method("on_page_visibility_changed"):
		map_page.call("on_page_visibility_changed", true)
	var current_location_label := map_page.get_node_or_null("ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/CurrentLocationLabel") as Label
	var scene_points_body_label := map_page.get_node_or_null("ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/ScenePointsFrame/ScenePointsMargin/ScenePointsLayout/ScenePointsBodyLabel") as Label
	if current_location_label == null or scene_points_body_label == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map overlay is missing the current-location summary or scene-point summary labels.",
		}
	if current_location_label.text.find("当前州：中州") == -1 or scene_points_body_label.text.find("向北") == -1:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map overlay failed to summarize the active Zhongzhou scene through the shared truth chain.",
		}

	_dispatch_main_hub_shortcut(main_hub, KEY_I)
	if not panel_overlay.visible or str(main_hub.call("get_active_panel_key")) != "equipment" or scene_mount.get_child_count() != 1 or scene_mount.get_child(0) != map_scene:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing I from the map panel should switch to equipment without unloading the runtime scene.",
		}
	_dispatch_main_hub_shortcut(main_hub, KEY_I)
	if str(main_hub.call("get_active_panel_key")) != "equipment":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing I while already on equipment should keep the current page instead of toggling it closed.",
		}
	_dispatch_main_hub_shortcut(main_hub, KEY_M)
	if not panel_overlay.visible or str(main_hub.call("get_active_panel_key")) != "map" or scene_mount.get_child_count() != 1 or scene_mount.get_child(0) != map_scene:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing M from the equipment panel should switch back to the shared map panel.",
		}
	_dispatch_main_hub_cancel(main_hub)
	if panel_overlay.visible or str(main_hub.call("get_active_panel_key")) != "" or scene_mount.get_child_count() != 1 or scene_mount.get_child(0) != map_scene:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing Esc on a large panel should return MainHub to the pure scene view without unloading the active runtime scene.",
		}
	_dispatch_main_hub_shortcut(main_hub, KEY_I)
	if not panel_overlay.visible or str(main_hub.call("get_active_panel_key")) != "equipment":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing I from the main scene should open the shared equipment panel.",
		}
	_dispatch_main_hub_cancel(main_hub)
	if panel_overlay.visible or str(main_hub.call("get_active_panel_key")) != "":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing Esc on the equipment panel should return to the main scene.",
		}

	var chest_point := _find_map_point_node(point_layer, "card_linkage_test_chest_point")
	if chest_point == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map point layer is missing the Zhongzhou linkage chest interaction node.",
		}
	chest_point.emit_signal("pressed")
	if not bool(map_scene.call("has_pending_movement")):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Point click regression: clicking a target no longer starts the auto-approach chain.",
		}
	for _step in range(18):
		map_scene.call("_process", 0.12)
	if not overlay.visible:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Point click regression: arriving at the chest no longer opens the managed interaction overlay on the scene host.",
		}
	_dispatch_main_hub_shortcut(main_hub, KEY_I)
	if not overlay.visible or str(main_hub.call("get_active_panel_key")) != "":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Page shortcuts should be blocked while the chest modal is open.",
		}
	_dispatch_main_hub_cancel(main_hub)
	if overlay.visible or str(main_hub.call("get_active_panel_key")) != "":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing Esc with the chest open should close the chest modal before any page switch happens.",
		}

	var supply_chest_point := _find_map_point_node(point_layer, "supply_chest_point")
	if supply_chest_point == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map point layer is missing the Zhongzhou supply chest interaction node.",
		}
	supply_chest_point.emit_signal("pressed")
	for _step in range(18):
		map_scene.call("_process", 0.12)
	if not overlay.visible:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Supply chest failed to open through the managed scene-host overlay.",
		}
	if str(overlay.get("current_container_id")) != "zhongzhou_supply_chest":
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Supply chest opened the wrong runtime container id.",
		}
	_dispatch_main_hub_cancel(main_hub)
	if overlay.visible:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing Esc should close the supply chest overlay through the shared top-modal route.",
		}

	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var temp_container_ids_before: Array = []
	for container_id_variant in player_runtime.get_external_container_ids():
		var container_id := str(container_id_variant)
		if container_id.begins_with("temp_container_"):
			temp_container_ids_before.append(container_id)

	var dialogue_point := _find_map_point_node(point_layer, "dialogue_test_point")
	if dialogue_point == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map point layer is missing the Zhongzhou dialogue interaction node.",
		}
	dialogue_point.emit_signal("pressed")
	for _step in range(18):
		map_scene.call("_process", 0.12)
	var dialogue_runtime: Node = _root().get_node("DialogueRuntime")
	if not dialogue_runtime.is_dialogue_running():
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Dialogue interaction no longer starts the shared dialogue runtime from the map scene.",
		}
	dialogue_runtime.advance()
	dialogue_runtime.advance()
	var presentation_after_choice_entry: Dictionary = dialogue_runtime.get_presentation_snapshot()
	if not bool(presentation_after_choice_entry.get("waiting_for_option", false)):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Dialogue regression: expected the shared choice-entry node before opening the reward chest.",
		}
	dialogue_runtime.choose_option(2)
	await process_frame
	if dialogue_runtime.is_dialogue_running():
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Choosing the reward chest option should end dialogue before opening the temporary container.",
		}
	if not overlay.visible:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "The deferred reward-container action did not reopen the shared item container overlay.",
		}

	var temp_container_ids_after: Array = []
	for container_id_variant in player_runtime.get_external_container_ids():
		var container_id := str(container_id_variant)
		if container_id.begins_with("temp_container_"):
			temp_container_ids_after.append(container_id)
	var opened_temp_container_id := ""
	for container_id in temp_container_ids_after:
		if not temp_container_ids_before.has(container_id):
			opened_temp_container_id = container_id
			break
	if opened_temp_container_id.is_empty():
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Reward dialogue branch did not create a tracked temporary container runtime.",
		}
	if str(overlay.get("current_container_id")) != opened_temp_container_id:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Reward dialogue branch opened a temporary container, but the overlay is bound to a different id.",
		}

	var reward_take_all_button := overlay.get_node_or_null(
		"CenterContainer/PanelContainer/PanelMargin/ContentLayout/ActionRow/TakeAllButton"
	) as Button
	if reward_take_all_button == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Reward chest overlay is missing the shared TakeAll button.",
		}
	reward_take_all_button.emit_signal("pressed")
	await process_frame
	if not bool(_root().get_node("ItemContainerService").get_container_definition(opened_temp_container_id).get("is_empty", false)):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Reward chest should report empty immediately after taking all items.",
		}
	_dispatch_main_hub_cancel(main_hub)
	if overlay.visible:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Pressing Esc should close the temporary reward chest overlay after take-all.",
		}
	if player_runtime.has_external_container(opened_temp_container_id):
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Temporary reward chest should be released after the overlay closes on an empty container.",
		}

	var exit_point := _find_map_point_node(point_layer, "exit_to_beijiang")
	if exit_point == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map point layer is missing the Zhongzhou exit_to_beijiang node.",
		}
	exit_point.emit_signal("pressed")
	for _step in range(30):
		map_scene.call("_process", 0.12)
	if instruction_label.text.find("按 E") == -1:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "Map interaction regression: moving to a state exit no longer reaches the existing press-E interaction stage.",
		}

	var interact_event := InputEventKey.new()
	interact_event.pressed = true
	interact_event.keycode = KEY_E
	interact_event.physical_keycode = KEY_E
	map_scene.call("_input", interact_event)
	var final_scene_id := str(map_runtime.current_scene_id)
	main_hub.queue_free()
	if final_scene_id != "beijiang_region":
		return {
			"ok": false,
			"message": "Map interaction regression: press-E at the Zhongzhou Beijiang exit no longer routes through the existing transition chain.",
		}

	return {
		"ok": true,
		"details": {
			"default_active_panel": "",
			"map_viewport_size": viewport_size,
			"map_draw_size": draw_size,
			"player_display_position": displayed_player,
			"post_click_player_center": player_after_move,
			"exit_target_after_e": final_scene_id,
		},
	}


func _find_map_point_node(point_layer: Control, point_id: String) -> Button:
	for child in point_layer.get_children():
		if child is Button and str(child.get("point_id")) == point_id:
			return child as Button
	return null


func _dispatch_main_hub_shortcut(main_hub: Control, keycode: int) -> void:
	var key_event := InputEventKey.new()
	key_event.pressed = true
	key_event.keycode = keycode
	key_event.physical_keycode = keycode
	main_hub.call("_unhandled_input", key_event)


func _dispatch_main_hub_cancel(main_hub: Control) -> void:
	var cancel_event := InputEventAction.new()
	cancel_event.action = "ui_cancel"
	cancel_event.pressed = true
	main_hub.call("_unhandled_input", cancel_event)


func _validate_ui_shell_and_text_chain() -> Dictionary:
	var theme_path := str(ProjectSettings.get_setting("gui/theme/custom", ""))
	if theme_path != "res://ui/theme/app_theme.tres":
		return {
			"ok": false,
			"message": "Project theme should point to the shared app_theme.tres resource.",
		}
	if not ResourceLoader.exists(theme_path):
		return {
			"ok": false,
			"message": "Shared UI theme resource is missing.",
		}
	var theme_resource := load(theme_path) as Theme
	if theme_resource == null or theme_resource.default_font == null:
		return {
			"ok": false,
			"message": "Shared UI theme failed to load the project-level Chinese font resource.",
		}

	_root().get_node("SceneRouter").consume_pending_main_hub_page()
	var main_hub := _mount_validation_control(MainHubScene, Vector2(1480, 820))
	if main_hub.get_node_or_null("MarginContainer/RootLayout/PageHeader") == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub is missing the shared page header shell.",
		}
	if main_hub.get_node_or_null("MarginContainer/RootLayout/NavigationBar") == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub is missing the shared bottom navigation shell.",
		}
	if main_hub.get_node_or_null("MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/SceneHost") == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub is missing the always-mounted scene host slot.",
		}
	if main_hub.get_node_or_null("MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay") == null:
		main_hub.queue_free()
		return {
			"ok": false,
			"message": "MainHub is missing the shared function panel overlay slot.",
		}
	for nav_expectation in [
		{"path": "MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/MapButton", "text": "地图"},
		{"path": "MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/StatusButton", "text": "当前状态"},
		{"path": "MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/EquipmentButton", "text": "装备"},
		{"path": "MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/CardsButton", "text": "我的卡牌"},
		{"path": "MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/SettingsButton", "text": "设置"},
	]:
		var nav_button := main_hub.get_node_or_null(str(nav_expectation.get("path", ""))) as Button
		if nav_button == null or nav_button.text != str(nav_expectation.get("text", "")):
			main_hub.queue_free()
			return {
				"ok": false,
				"message": "MainHub navigation text chain is not using the expected Chinese labels.",
			}
		if not nav_button.toggle_mode:
			main_hub.queue_free()
			return {
				"ok": false,
				"message": "MainHub bottom buttons should now use toggle mode rather than forced tab-only buttons.",
			}
	main_hub.queue_free()

	var map_page := _mount_validation_control(MapPageScene, Vector2(1480, 820))
	var map_overview_label := map_page.get_node_or_null("ContentSplit/InfoColumn/RegionOverviewFrame/RegionOverviewMargin/RegionOverviewLayout/RegionOverviewLabel") as Label
	var map_split := map_page.get_node_or_null("ContentSplit") as HSplitContainer
	var current_location_label := map_page.get_node_or_null("ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/CurrentLocationLabel") as Label
	var scene_points_body_label := map_page.get_node_or_null("ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/ScenePointsFrame/ScenePointsMargin/ScenePointsLayout/ScenePointsBodyLabel") as Label
	if map_overview_label == null or map_overview_label.text != "州际方位总览":
		map_page.queue_free()
		return {
			"ok": false,
			"message": "Map page still contains the wrong Chinese overview label.",
		}
	if map_split == null or map_split.split_offset <= 0:
		map_page.queue_free()
		return {
			"ok": false,
			"message": "Map page did not build the shared split content layout.",
		}
	if current_location_label == null or scene_points_body_label == null:
		map_page.queue_free()
		return {
			"ok": false,
			"message": "Map page is missing the read-only current-location summary or scene-point summary labels.",
		}
	if map_page.get_node_or_null("ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/MapMount") != null:
		map_page.queue_free()
		return {
			"ok": false,
			"message": "Map page should now remain a read-only panel and must not mount the runtime scene directly.",
		}
	map_page.queue_free()

	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var equipment_service: Node = _root().get_node("EquipmentService")
	player_runtime.start_new_game()
	var status_page := _mount_validation_control(StatusPageScene, Vector2(1480, 820))
	var status_split := status_page.get_node_or_null("ContentSplit") as HSplitContainer
	if status_split == null or status_split.split_offset <= 0:
		status_page.queue_free()
		return {
			"ok": false,
			"message": "Status page did not adopt the responsive split layout.",
		}
	var runtime_summary_label := status_page.get_node_or_null("ContentSplit/OverviewColumn/OverviewFrame/OverviewMargin/OverviewLayout/RuntimeSummaryLabel") as Label
	var spirit_power_title_label := status_page.get_node_or_null("ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/SpiritPowerTitleLabel") as Label
	var divine_sense_title_label := status_page.get_node_or_null("ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/DivineSenseTitleLabel") as Label
	var tenacity_title_label := status_page.get_node_or_null("ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/TenacityTitleLabel") as Label
	if runtime_summary_label == null or spirit_power_title_label == null or divine_sense_title_label == null or tenacity_title_label == null:
		status_page.queue_free()
		return {
			"ok": false,
			"message": "Status page is missing the external stat summary or title labels.",
		}
	if runtime_summary_label.text.find("修为 12") == -1 or runtime_summary_label.text.find("神石 8") == -1 or runtime_summary_label.text.find("肉体强度 6") == -1:
		status_page.queue_free()
		return {
			"ok": false,
			"message": "Status page summary did not switch to the unified external stat labels.",
		}
	if spirit_power_title_label.text != "修为" or divine_sense_title_label.text != "神石" or tenacity_title_label.text != "肉体强度":
		status_page.queue_free()
		return {
			"ok": false,
			"message": "Status page detail labels did not switch to the unified external stat labels.",
		}
	status_page.queue_free()

	player_runtime.start_new_game()
	equipment_service.add_item_to_bag("training_blade")
	equipment_service.add_item_to_bag("training_talisman")
	var equipment_page := _mount_validation_control(EquipmentPageScene, Vector2(1480, 820))
	var wide_bag_columns := int((equipment_page.get_node("ContentLayout/BodyLayout/InventoryColumn/BagFrame/BagMargin/BagLayout/BagScroll/BagGrid") as GridContainer).columns)
	equipment_page.call("_on_slot_clicked", {
		"container": "bag",
		"slot_index": 0,
	})
	var detail_effect_label := equipment_page.get_node_or_null("ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/DetailEffectLabel") as Label
	if detail_effect_label == null or detail_effect_label.text.find("修为 +2") == -1:
		equipment_page.queue_free()
		return {
			"ok": false,
			"message": "Equipment page effect preview did not switch spirit_power to the external label '修为'.",
		}
	equipment_page.call("_on_slot_clicked", {
		"container": "bag",
		"slot_index": 1,
	})
	var detail_description_label := equipment_page.get_node_or_null("ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/DetailDescriptionLabel") as Label
	if detail_effect_label.text.find("神石 +1") == -1 or detail_description_label == null or detail_description_label.text.find("神石") == -1:
		equipment_page.queue_free()
		return {
			"ok": false,
			"message": "Equipment page still leaks the old divine_sense wording in item details.",
		}
	equipment_page.size = Vector2(1180, 720)
	equipment_page.call("_refresh_responsive_layout")
	var compact_bag_columns := int((equipment_page.get_node("ContentLayout/BodyLayout/InventoryColumn/BagFrame/BagMargin/BagLayout/BagScroll/BagGrid") as GridContainer).columns)
	if wide_bag_columns < 4 or compact_bag_columns >= wide_bag_columns:
		equipment_page.queue_free()
		return {
			"ok": false,
			"message": "Equipment page did not adapt bag columns responsively.",
		}
	equipment_page.queue_free()

	var cards_page := _mount_validation_control(MyCardsPageScene, Vector2(1480, 820))
	var wide_card_columns := int((cards_page.get_node("ContentLayout/CardGridScroll/CardGrid") as GridContainer).columns)
	cards_page.size = Vector2(1180, 720)
	cards_page.call("_refresh_responsive_layout")
	var compact_card_columns := int((cards_page.get_node("ContentLayout/CardGridScroll/CardGrid") as GridContainer).columns)
	if wide_card_columns < 4 or compact_card_columns >= wide_card_columns:
		cards_page.queue_free()
		return {
			"ok": false,
			"message": "My Cards page did not adapt card columns responsively.",
		}
	cards_page.queue_free()

	var settings_page := _mount_validation_control(SettingsContentScene, Vector2(1480, 820))
	var settings_split := settings_page.get_node_or_null("ContentSplit") as HSplitContainer
	if settings_split == null or settings_split.split_offset <= 0:
		settings_page.queue_free()
		return {
			"ok": false,
			"message": "Settings content did not adopt the shared split-shell placeholder.",
	}
	settings_page.queue_free()

	var battle_scene_validation_result := await _validate_battle_scene_status_bar()
	if not battle_scene_validation_result.get("ok", false):
		return battle_scene_validation_result

	return {
		"ok": true,
	}


func _validate_battle_scene_status_bar() -> Dictionary:
	var battle_router: Node = _root().get_node("BattleRouter")
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	player_runtime.start_new_game()

	var shield_card: Dictionary = _find_card_instance_by_template(player_runtime, "energy_shield")
	if shield_card.is_empty():
		return {
			"ok": false,
			"message": "Battle scene status-bar validation is missing the energy_shield runtime card instance.",
		}

	battle_router.pending_battle_request = {
		"battle_name": "Battle UI Status Validation",
		"return_page_key": "cards",
		"player": {
			"unit_id": "player",
			"display_name": "修士",
			"max_hp": 200,
			"current_hp": 200,
			"starting_statuses": [
				{
					"status_id": "strength",
					"stacks": 2,
					"source": {
						"unit_id": "player",
					},
				},
				{
					"status_id": "poison",
					"stacks": 3,
					"source": {
						"unit_id": "player",
					},
				},
				{
					"status_id": "chaoshi",
					"stacks": 2,
					"source": {
						"unit_id": "player",
					},
				},
			],
		},
		"player_deck": [shield_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "状态假人",
				"max_hp": 200,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
				"starting_statuses": [
					{
						"status_id": "poison",
						"stacks": 3,
						"source": {
							"unit_id": "player",
						},
					},
				],
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"battle_name": "Battle UI Status Validation",
		},
	}

	var battle_scene := _mount_validation_control(BattleSceneScene, Vector2(1480, 820))
	await process_frame

	var player_status_bar := battle_scene.get_node_or_null(
		"MarginContainer/RootLayout/BodyLayout/LeftColumn/PlayerFrame/PlayerMargin/PlayerLayout/PlayerStatusBar"
	)
	if player_status_bar == null or int(player_status_bar.get_child_count()) < 3:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene player info area is missing the shared status bar mount or its status badges.",
		}
	var first_player_status := player_status_bar.get_child(0) as Label
	if first_player_status == null or str(first_player_status.tooltip_text).is_empty():
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene player status badges should expose tooltip text from the unified status truth.",
		}
	var chaoshi_badge := _find_status_badge(player_status_bar, "潮势")
	if chaoshi_badge == null or str(chaoshi_badge.text) != "潮势 2":
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene should render the formal chaoshi badge as visible status name plus stack count.",
		}
	if str(chaoshi_badge.tooltip_text).find("不会自动触发") == -1:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Chaoshi badge tooltip should explain that the status has no automatic trigger or decay.",
		}

	var enemy_grid := battle_scene.get_node_or_null(
		"MarginContainer/RootLayout/BodyLayout/RightColumn/EnemyFieldFrame/EnemyFieldMargin/EnemyFieldLayout/EnemyGrid"
	) as GridContainer
	if enemy_grid == null:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene is missing the enemy field grid while validating status-bar mounting.",
		}
	var occupied_enemy_slot: Button = null
	for slot in enemy_grid.get_children():
		if slot is Button and not str(slot.get("unit_id")).is_empty():
			occupied_enemy_slot = slot as Button
			break
	if occupied_enemy_slot == null:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene did not render the expected occupied enemy slot for status-bar validation.",
		}
	var enemy_status_bar := occupied_enemy_slot.get_node_or_null("ContentMargin/ContentLayout/StatusBar")
	if enemy_status_bar == null or int(enemy_status_bar.get_child_count()) != 1:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Enemy slot should mount the shared status bar and show the poisoned runtime badge.",
		}
	if str(occupied_enemy_slot.tooltip_text).find("中毒") == -1:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Enemy slot tooltip should read from the shared status truth and include the poison description.",
		}

	battle_scene.battle_context.end_player_turn()
	await process_frame
	await process_frame
	chaoshi_badge = _find_status_badge(player_status_bar, "潮势")
	if chaoshi_badge == null or str(chaoshi_badge.text) != "潮势 2":
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Chaoshi should still be visible at 2 stacks after passing a full turn in the battle scene.",
		}

	battle_scene.battle_context.apply_status("player", "chaoshi", 1, {"unit_id": "player"})
	await process_frame
	chaoshi_badge = _find_status_badge(player_status_bar, "潮势")
	if chaoshi_badge == null or str(chaoshi_badge.text) != "潮势 3":
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene should refresh the shared status bar after adding more chaoshi through the unified interface.",
		}

	battle_scene.battle_context.consume_status("player", "chaoshi", 2)
	await process_frame
	chaoshi_badge = _find_status_badge(player_status_bar, "潮势")
	if chaoshi_badge == null or str(chaoshi_badge.text) != "潮势 1":
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene should refresh the shared status bar after consuming chaoshi through the unified interface.",
		}

	battle_scene.battle_context.clear_status("player", "chaoshi")
	await process_frame
	if _find_status_badge(player_status_bar, "潮势") != null:
		battle_scene.queue_free()
		return {
			"ok": false,
			"message": "Battle scene should remove the chaoshi badge after the unified clear interface empties the status.",
		}

	battle_scene.queue_free()
	return {
		"ok": true,
	}


func _find_status_badge(status_bar: Node, status_name: String) -> Label:
	if status_bar == null:
		return null
	for child in status_bar.get_children():
		if child is Label and str((child as Label).text).begins_with(status_name):
			return child as Label
	return null


func _mount_validation_control(scene: PackedScene, desired_size: Vector2) -> Control:
	var root_window := _root()
	if root_window is Window:
		(root_window as Window).size = Vector2i(desired_size)

	var host := Control.new()
	host.name = "ValidationMountHost_%s" % str(Time.get_ticks_usec())
	host.custom_minimum_size = desired_size
	host.size = desired_size
	_root().add_child(host)

	var control: Control = scene.instantiate()
	host.add_child(control)
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BOTH
	control.custom_minimum_size = Vector2.ZERO
	control.size = desired_size
	control.tree_exited.connect(host.queue_free)
	if control.has_method("_refresh_responsive_layout"):
		control.call("_refresh_responsive_layout")
	return control


func _ensure_runtime_nodes() -> String:
	var required_nodes := [
		{"name": "PlayerRuntime", "script": preload("res://autoload/player_runtime.gd")},
		{"name": "EquipmentService", "script": preload("res://autoload/equipment_service.gd")},
		{"name": "CardLibrary", "script": preload("res://autoload/card_library.gd")},
		{"name": "CardEffectRegistry", "script": preload("res://autoload/card_effect_registry.gd")},
		{"name": "BattleRouter", "script": preload("res://autoload/battle_router_runtime.gd")},
		{"name": "EnemyLibrary", "script": preload("res://autoload/enemy_library_runtime.gd")},
		{"name": "ItemLibrary", "script": preload("res://autoload/item_library.gd")},
		{"name": "ItemContainerService", "script": preload("res://autoload/item_container_service.gd")},
		{"name": "MapLibrary", "script": preload("res://autoload/map_library_runtime.gd")},
		{"name": "EquipmentEffectRegistry", "script": preload("res://autoload/equipment_effect_registry.gd")},
	]
	for node_entry in required_nodes:
		var node_name := str(node_entry.get("name", ""))
		if _root().has_node(node_name):
			continue
		var script_resource = node_entry.get("script", null)
		if script_resource == null:
			return "Missing bootstrap script for %s." % node_name
		var node = script_resource.new()
		node.name = node_name
		_root().add_child(node)

	for node_name in [
		"PlayerRuntime",
		"EquipmentService",
		"CardLibrary",
		"CardEffectRegistry",
		"BattleRouter",
		"EnemyLibrary",
		"ItemLibrary",
		"ItemContainerService",
		"MapLibrary",
		"EquipmentEffectRegistry",
	]:
		var ready_node = _wait_for_runtime_node(node_name)
		if ready_node == null:
			return "Runtime node %s was not ready." % node_name
	return ""
