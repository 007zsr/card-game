extends "res://scripts/battle/core/battle_command.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func setup_draw(owner_unit_id: String, amount: int, args: Dictionary = {}) -> RefCounted:
	var payload: Dictionary = args.get("payload", {}).duplicate(true)
	payload["amount"] = amount
	var source_data: Dictionary = args.get("source", {}).duplicate(true)
	source_data["unit_id"] = owner_unit_id
	return setup_command(BattleRules.COMMAND_DRAW_CARD, {
		"source": source_data,
		"targets": [owner_unit_id],
		"payload": payload,
		"parent_command_id": str(args.get("parent_command_id", "")),
		"created_by_event_id": str(args.get("created_by_event_id", "")),
		"debug_label": str(args.get("debug_label", "draw_card")),
	})
