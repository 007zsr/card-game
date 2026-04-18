extends Node

signal state_changed

var flag_values: Dictionary = {}
var numeric_values: Dictionary = {}
var tag_set: Dictionary = {}
var seen_dialogues: Dictionary = {}
var seen_nodes: Dictionary = {}
var met_keys: Dictionary = {}


func reset_state() -> void:
	flag_values.clear()
	numeric_values.clear()
	tag_set.clear()
	seen_dialogues.clear()
	seen_nodes.clear()
	met_keys.clear()
	state_changed.emit()


func has_flag(flag_key: String) -> bool:
	return flag_values.has(flag_key)


func get_flag(flag_key: String, default_value := false) -> bool:
	return bool(flag_values.get(flag_key, default_value))


func set_flag(flag_key: String, value := true) -> void:
	if flag_key.is_empty():
		return
	flag_values[flag_key] = bool(value)
	state_changed.emit()


func clear_flag(flag_key: String) -> void:
	if not flag_values.erase(flag_key):
		return
	state_changed.emit()


func get_value(value_key: String, default_value := 0.0) -> float:
	return float(numeric_values.get(value_key, default_value))


func set_value(value_key: String, value: Variant) -> void:
	if value_key.is_empty():
		return
	numeric_values[value_key] = float(value)
	state_changed.emit()


func add_value(value_key: String, delta: Variant) -> float:
	if value_key.is_empty():
		return 0.0
	var next_value := get_value(value_key) + float(delta)
	numeric_values[value_key] = next_value
	state_changed.emit()
	return next_value


func has_tag(tag_key: String) -> bool:
	return tag_set.has(tag_key)


func add_tag(tag_key: String) -> void:
	if tag_key.is_empty():
		return
	tag_set[tag_key] = true
	state_changed.emit()


func remove_tag(tag_key: String) -> void:
	if not tag_set.erase(tag_key):
		return
	state_changed.emit()


func get_tags() -> Array:
	return tag_set.keys()


func has_seen_dialogue(dialogue_id: String) -> bool:
	return seen_dialogues.has(dialogue_id)


func mark_dialogue_seen(dialogue_id: String) -> void:
	if dialogue_id.is_empty():
		return
	seen_dialogues[dialogue_id] = true
	state_changed.emit()


func has_seen_node(dialogue_id: String, node_id: String) -> bool:
	return seen_nodes.has(_compose_node_key(dialogue_id, node_id))


func mark_node_seen(dialogue_id: String, node_id: String) -> void:
	var combined_key := _compose_node_key(dialogue_id, node_id)
	if combined_key.is_empty():
		return
	seen_nodes[combined_key] = true
	state_changed.emit()


func has_met(met_key: String) -> bool:
	return met_keys.has(met_key)


func mark_met(met_key: String) -> void:
	if met_key.is_empty():
		return
	met_keys[met_key] = true
	state_changed.emit()


func clear_met(met_key: String) -> void:
	if not met_keys.erase(met_key):
		return
	state_changed.emit()


func build_snapshot() -> Dictionary:
	return {
		"flags": flag_values.duplicate(true),
		"values": numeric_values.duplicate(true),
		"tags": get_tags(),
		"seen_dialogues": seen_dialogues.keys(),
		"seen_nodes": seen_nodes.keys(),
		"met_keys": met_keys.keys(),
	}


func load_snapshot(snapshot: Dictionary) -> void:
	reset_state()

	flag_values = snapshot.get("flags", {}).duplicate(true)
	numeric_values = snapshot.get("values", {}).duplicate(true)
	for tag_key in snapshot.get("tags", []):
		tag_set[str(tag_key)] = true
	for dialogue_id in snapshot.get("seen_dialogues", []):
		seen_dialogues[str(dialogue_id)] = true
	for node_key in snapshot.get("seen_nodes", []):
		seen_nodes[str(node_key)] = true
	for met_key in snapshot.get("met_keys", []):
		met_keys[str(met_key)] = true
	state_changed.emit()


func _compose_node_key(dialogue_id: String, node_id: String) -> String:
	if dialogue_id.is_empty() or node_id.is_empty():
		return ""
	return "%s::%s" % [dialogue_id, node_id]
