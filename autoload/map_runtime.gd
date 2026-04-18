extends Node

signal context_changed(context: Dictionary)

var current_world_map_id := ""
var current_scene_id := ""
var current_scene_type := ""
var current_spawn_id := ""
var previous_scene_id := ""
var return_target: Dictionary = {}
var pending_target: Dictionary = {}
var last_route_context: Dictionary = {}


func start_new_run() -> void:
	var map_library: Node = get_node("/root/MapLibrary")
	var default_map_id: String = map_library.get_default_world_map_id()
	apply_scene_context(
		default_map_id,
		"",
		"",
		{},
		{},
		{
			"transition_kind": "new_game_start",
			"source_map_id": "",
			"source_state_id": "",
			"target_state_id": default_map_id,
			"route_id": "",
			"resolved_scene_id": default_map_id,
			"resolved_spawn_id": "new_game_spawn",
			"used_fallback": false,
			"fallback_reason": "",
		}
	)


func apply_scene_context(
	scene_id: String,
	spawn_id: String,
	previous_id: String,
	new_return_target: Dictionary = {},
	new_pending_target: Dictionary = {},
	new_route_context: Dictionary = {}
) -> void:
	var map_library: Node = get_node("/root/MapLibrary")
	var definition: Dictionary = map_library.get_map_definition(scene_id)
	if definition.is_empty():
		return

	current_scene_id = scene_id
	current_scene_type = str(definition.get("scene_type", "world"))
	current_world_map_id = _resolve_world_map_id(definition)
	current_spawn_id = spawn_id if not spawn_id.is_empty() else str(definition.get("default_spawn_id", ""))
	previous_scene_id = previous_id
	return_target = new_return_target.duplicate(true)
	pending_target = new_pending_target.duplicate(true)
	last_route_context = new_route_context.duplicate(true)
	context_changed.emit(get_context_snapshot())


func set_pending_target(target_data: Dictionary) -> void:
	pending_target = target_data.duplicate(true)
	context_changed.emit(get_context_snapshot())


func clear_pending_target() -> void:
	if pending_target.is_empty():
		return
	pending_target.clear()
	context_changed.emit(get_context_snapshot())


func get_return_target() -> Dictionary:
	return return_target.duplicate(true)


func get_last_route_context() -> Dictionary:
	return last_route_context.duplicate(true)


func get_context_snapshot() -> Dictionary:
	return {
		"current_world_map_id": current_world_map_id,
		"current_scene_id": current_scene_id,
		"current_scene_type": current_scene_type,
		"current_spawn_id": current_spawn_id,
		"previous_scene_id": previous_scene_id,
		"return_target": return_target.duplicate(true),
		"pending_target": pending_target.duplicate(true),
		"last_route_context": last_route_context.duplicate(true),
	}


func _resolve_world_map_id(definition: Dictionary) -> String:
	var scene_type := str(definition.get("scene_type", "world"))
	if scene_type == "submap":
		return str(definition.get("parent_world_id", definition.get("map_id", "")))
	return str(definition.get("map_id", ""))
