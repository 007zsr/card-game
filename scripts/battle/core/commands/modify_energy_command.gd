extends "res://scripts/battle/core/battle_command.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func setup_energy(target_unit_id: String, amount: int, mode := "add", args: Dictionary = {}) -> RefCounted:
	var payload: Dictionary = args.get("payload", {}).duplicate(true)
	payload["amount"] = amount
	payload["mode"] = mode
	var source_data: Dictionary = args.get("source", {}).duplicate(true)
	if not source_data.has("unit_id"):
		source_data["unit_id"] = target_unit_id
	return setup_command(BattleRules.COMMAND_MODIFY_ENERGY, {
		"source": source_data,
		"targets": [target_unit_id],
		"payload": payload,
		"parent_command_id": str(args.get("parent_command_id", "")),
		"created_by_event_id": str(args.get("created_by_event_id", "")),
		"debug_label": str(args.get("debug_label", "modify_energy")),
	})
