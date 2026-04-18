extends RefCounted

const HEARTBEAT_PREFIX := "HEADLESS_AGENT_HEARTBEAT\t"
const STAGE_PREFIX := "HEADLESS_AGENT_STAGE\t"
const RESULT_PREFIX := "HEADLESS_AGENT_RESULT\t"

var _config: Dictionary = {}
var _current_stage := ""


static func parse_user_args(user_args: PackedStringArray) -> Dictionary:
	var parsed := {
		"script_args": [],
	}
	var index := 0
	while index < user_args.size():
		var token := str(user_args[index])
		if not token.begins_with("--"):
			parsed["script_args"].append(token)
			index += 1
			continue

		var key := token.trim_prefix("--").replace("-", "_")
		var next_index := index + 1
		if next_index < user_args.size() and not str(user_args[next_index]).begins_with("--"):
			parsed[key] = str(user_args[next_index])
			index += 2
			continue

		parsed[key] = true
		index += 1
	return parsed


func configure_from_user_args(user_args: PackedStringArray) -> void:
	_config = parse_user_args(user_args)


func get_script_args() -> Array:
	return _config.get("script_args", []).duplicate(true)


func get_current_stage() -> String:
	return _current_stage


func mark_stage(stage: String, details: Dictionary = {}) -> void:
	_current_stage = stage
	var payload := _build_payload("stage", details)
	print("%s%s" % [STAGE_PREFIX, JSON.stringify(payload)])
	_write_heartbeat_snapshot(payload)


func heartbeat(stage: String = "", details: Dictionary = {}) -> void:
	if not stage.is_empty():
		_current_stage = stage
	var payload := _build_payload("heartbeat", details)
	print("%s%s" % [HEARTBEAT_PREFIX, JSON.stringify(payload)])
	_write_heartbeat_snapshot(payload)


func finish(status: String, details: Dictionary = {}) -> void:
	var payload := _build_payload("result", details)
	payload["status"] = status
	print("%s%s" % [RESULT_PREFIX, JSON.stringify(payload)])
	_write_heartbeat_snapshot(payload)


func _build_payload(event_type: String, details: Dictionary) -> Dictionary:
	return {
		"event_type": event_type,
		"run_id": str(_config.get("agent_run_id", "")),
		"label": str(_config.get("agent_label", "")),
		"stage": _current_stage,
		"timestamp_unix": Time.get_unix_time_from_system(),
		"timestamp_iso": Time.get_datetime_string_from_system(true, true),
		"details": details.duplicate(true),
	}


func _write_heartbeat_snapshot(payload: Dictionary) -> void:
	var heartbeat_file := str(_config.get("heartbeat_file", ""))
	if heartbeat_file.is_empty():
		return

	var heartbeat_payload := payload.duplicate(true)
	heartbeat_payload["stage"] = _current_stage
	var heartbeat_dir := heartbeat_file.get_base_dir()
	if not heartbeat_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(heartbeat_dir)
	var file := FileAccess.open(heartbeat_file, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(heartbeat_payload))
	file.flush()
