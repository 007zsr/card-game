extends "res://scripts/battle/core/battle_command.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func setup_status(target_unit_id: String, template_id: String, stacks: int, args: Dictionary = {}) -> RefCounted:
	var payload: Dictionary = args.get("payload", {}).duplicate(true)
	payload["status_id"] = template_id
	payload["stacks"] = stacks
	payload["runtime_data"] = args.get("runtime_data", {}).duplicate(true)
	var source_data: Dictionary = args.get("source", {}).duplicate(true)
	return setup_command(BattleRules.COMMAND_APPLY_STATUS, {
		"source": source_data,
		"targets": [target_unit_id],
		"payload": payload,
		"parent_command_id": str(args.get("parent_command_id", "")),
		"created_by_event_id": str(args.get("created_by_event_id", "")),
		"debug_label": str(args.get("debug_label", "apply_status")),
	})
