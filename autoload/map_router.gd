extends Node

const MAP_SCENE := preload("res://scenes/maps/map_scene.tscn")

var host_page: Control = null
var current_map_scene: Control = null


func register_host(page: Control) -> void:
	host_page = page
	ensure_map_ready()


func unregister_host(page: Control) -> void:
	if host_page != page:
		return
	host_page = null
	current_map_scene = null


func ensure_map_ready() -> void:
	var map_runtime: Node = get_node("/root/MapRuntime")
	if str(map_runtime.current_scene_id).is_empty():
		map_runtime.start_new_run()
	_load_current_scene()


func handle_interaction_point(source_map_id: String, point_id: String) -> bool:
	var map_library: Node = get_node("/root/MapLibrary")
	var map_runtime: Node = get_node("/root/MapRuntime")
	var point_data: Dictionary = map_library.get_point_definition(source_map_id, point_id)
	if point_data.is_empty():
		return false
	var access_state: Dictionary = map_library.get_point_access_state(source_map_id, point_id, map_runtime.get_context_snapshot())
	if not bool(access_state.get("is_interactable", true)):
		if host_page != null and is_instance_valid(host_page):
			host_page.set_host_status(str(access_state.get("disabled_reason", "当前无法前往该区域。")))
		return false

	var interaction_type := str(point_data.get("interaction_type", ""))
	match interaction_type:
		"map_transition":
			var return_context := _build_transition_return_context(point_data)
			var transition_resolution: Dictionary = map_library.resolve_transition_request(source_map_id, point_data)
			_transition_to_map(transition_resolution, source_map_id, return_context)
			return true
		"enter_submap":
			var return_context: Dictionary = {
				"map_id": source_map_id,
				"spawn_id": str(point_data.get("return_spawn_id", "")),
				"scene_type": "world",
				"point_id": point_id,
			}
			var transition_resolution: Dictionary = map_library.resolve_transition_request(source_map_id, point_data)
			_transition_to_map(transition_resolution, source_map_id, return_context)
			return true
		"return_parent":
			var return_target: Dictionary = get_node("/root/MapRuntime").get_return_target()
			if return_target.is_empty():
				if host_page != null and is_instance_valid(host_page):
					host_page.set_host_status("当前没有可返回的大地图目标。")
				return false
			_transition_to_map(
				{
					"scene_id": str(return_target.get("map_id", "")),
					"spawn_id": str(return_target.get("spawn_id", "")),
					"route_context": {
						"transition_kind": "return_parent",
						"source_map_id": source_map_id,
						"source_state_id": map_library.get_region_id_for_map(source_map_id),
						"target_state_id": map_library.get_region_id_for_map(str(return_target.get("map_id", ""))),
						"route_id": "",
						"resolved_scene_id": str(return_target.get("map_id", "")),
						"resolved_spawn_id": str(return_target.get("spawn_id", "")),
						"used_fallback": false,
						"fallback_reason": "",
					},
				},
				source_map_id,
				{}
			)
			return true
		"battle_placeholder":
			return _start_battle_from_point(source_map_id, point_id, point_data)
		"battle":
			return _start_battle_from_point(source_map_id, point_id, point_data)
		"open_item_container":
			return _open_item_container_from_point(source_map_id, point_id, point_data)
		"dialogue_placeholder":
			return _start_dialogue_from_point(source_map_id, point_id, point_data)
		"dialogue":
			return _start_dialogue_from_point(source_map_id, point_id, point_data)
		_:
			if host_page != null and is_instance_valid(host_page):
				host_page.set_host_status("未识别的地图交互类型：%s" % interaction_type)
			return false


func _transition_to_map(transition_resolution: Dictionary, previous_scene_id: String, return_context: Dictionary) -> void:
	var target_map_id := str(transition_resolution.get("scene_id", ""))
	if target_map_id.is_empty():
		return

	get_node("/root/MapRuntime").apply_scene_context(
		target_map_id,
		str(transition_resolution.get("spawn_id", "")),
		previous_scene_id,
		return_context,
		{},
		transition_resolution.get("route_context", {})
	)
	_load_current_scene()


func _build_transition_return_context(point_data: Dictionary) -> Dictionary:
	var target_return_map_id := str(point_data.get("target_return_map_id", ""))
	var target_return_spawn_id := str(point_data.get("target_return_spawn_id", ""))
	if target_return_map_id.is_empty() and target_return_spawn_id.is_empty():
		return {}

	return {
		"map_id": target_return_map_id,
		"spawn_id": target_return_spawn_id,
		"scene_type": str(point_data.get("target_return_scene_type", "world")),
		"point_id": str(point_data.get("point_id", "")),
	}


func _load_current_scene() -> void:
	if host_page == null or not is_instance_valid(host_page):
		return

	var map_runtime: Node = get_node("/root/MapRuntime")
	var context: Dictionary = map_runtime.get_context_snapshot()
	var current_scene_id: String = str(context.get("current_scene_id", ""))
	if current_scene_id.is_empty():
		return

	var map_definition: Dictionary = get_node("/root/MapLibrary").get_map_definition(current_scene_id)
	if map_definition.is_empty():
		return

	var next_scene: Control = MAP_SCENE.instantiate()
	next_scene.call("configure_scene", current_scene_id, str(context.get("current_spawn_id", "")))
	current_map_scene = next_scene
	host_page.mount_map_scene(next_scene, context, map_definition)


func _start_dialogue_from_point(source_map_id: String, point_id: String, point_data: Dictionary) -> bool:
	var dialogue_id := str(point_data.get("dialogue_id", ""))
	if dialogue_id.is_empty():
		if host_page != null and is_instance_valid(host_page):
			host_page.set_host_status("该交互点未配置 dialogue_id。")
		return false

	var started: bool = get_node("/root/DialogueRuntime").start_dialogue(
		dialogue_id,
		_build_dialogue_context(source_map_id, point_id, point_data)
	)
	if host_page != null and is_instance_valid(host_page):
		var status_text := "对话启动失败。"
		if started:
			status_text = "正在交互：%s" % str(point_data.get("label", point_id))
		host_page.set_host_status(status_text)
	return started


func _start_battle_from_point(source_map_id: String, point_id: String, point_data: Dictionary) -> bool:
	var battle_request: Dictionary = point_data.get("battle_request", {})
	if battle_request.is_empty():
		var battle_router: Node = get_node("/root/BattleRouter")
		var battle_preset_id := str(point_data.get("battle_preset_id", ""))
		if not battle_preset_id.is_empty():
			battle_request = battle_router.build_battle_request_by_preset(battle_preset_id)
		else:
			battle_request = battle_router.build_test_battle_request()
		battle_request["return_page_key"] = "map"
		battle_request["battle_name"] = str(point_data.get("label", "地图战斗测试"))
	battle_request["map_trigger_context"] = _build_dialogue_context(source_map_id, point_id, point_data)
	get_node("/root/BattleRouter").start_battle(battle_request)
	return true


func _open_item_container_from_point(_source_map_id: String, _point_id: String, point_data: Dictionary) -> bool:
	var container_id := str(point_data.get("container_id", ""))
	if container_id.is_empty():
		if host_page != null and is_instance_valid(host_page):
			host_page.set_host_status("该交互点未配置容器 ID。")
		return false

	if host_page == null or not is_instance_valid(host_page) or not host_page.has_method("open_item_container"):
		return false

	host_page.call("open_item_container", container_id, point_data.duplicate(true))
	if host_page != null and is_instance_valid(host_page):
		host_page.set_host_status("测试箱已打开。")
	return true


func _build_dialogue_context(source_map_id: String, point_id: String, point_data: Dictionary) -> Dictionary:
	return {
		"trigger_source": "map_point",
		"map_id": source_map_id,
		"map_display_name": get_node("/root/MapLibrary").get_display_name(source_map_id),
		"point_id": point_id,
		"trigger_entity_key": str(point_data.get("npc_key", point_id)),
		"trigger_label": str(point_data.get("label", point_id)),
		"point_data": point_data.duplicate(true),
		"map_context": get_node("/root/MapRuntime").get_context_snapshot(),
	}
