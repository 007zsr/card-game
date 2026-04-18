extends "res://scripts/battle/core/battle_command.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func setup_remove(target_unit_id: String, template_id: String, args: Dictionary = {}) -> RefCounted:
	var payload: Dictionary = args.get("payload", {}).duplicate(true)
	payload["status_id"] = template_id
	var source_data: Dictionary = args.get("source", {}).duplicate(true)
	return setup_command(BattleRules.COMMAND_REMOVE_STATUS, {
		"source": source_data,
		"targets": [target_unit_id],
		"payload": payload,
		"parent_command_id": str(args.get("parent_command_id", "")),
		"created_by_event_id": str(args.get("created_by_event_id", "")),
		"debug_label": str(args.get("debug_label", "remove_status")),
	})
