extends RefCounted

var command_id := "pending"
var command_type := ""
var source: Dictionary = {}
var targets: Array = []
var payload: Dictionary = {}
var parent_command_id := ""
var created_by_event_id := ""
var debug_label := ""


func setup_command(next_type: String, args: Dictionary = {}) -> RefCounted:
	command_type = next_type
	source = args.get("source", {}).duplicate(true)
	targets = args.get("targets", []).duplicate(true)
	payload = args.get("payload", {}).duplicate(true)
	parent_command_id = str(args.get("parent_command_id", ""))
	created_by_event_id = str(args.get("created_by_event_id", ""))
	debug_label = str(args.get("debug_label", next_type))
	if args.has("command_id"):
		command_id = str(args.get("command_id", "pending"))
	return self


func get_primary_target() -> String:
	if targets.is_empty():
		return ""
	return str(targets[0])


func to_debug_dict() -> Dictionary:
	return {
		"command_id": command_id,
		"command_type": command_type,
		"source": source.duplicate(true),
		"targets": targets.duplicate(true),
		"payload": payload.duplicate(true),
		"parent_command_id": parent_command_id,
		"created_by_event_id": created_by_event_id,
		"debug_label": debug_label,
	}

