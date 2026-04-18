extends "res://scripts/battle/core/battle_command.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func setup_move(card_instance_id: String, from_zone: String, to_zone: String, args: Dictionary = {}) -> RefCounted:
	var payload: Dictionary = args.get("payload", {}).duplicate(true)
	payload["card_instance_id"] = card_instance_id
	payload["from_zone"] = from_zone
	payload["to_zone"] = to_zone
	var source_data: Dictionary = args.get("source", {}).duplicate(true)
	if not source_data.has("unit_id"):
		source_data["unit_id"] = str(args.get("owner_unit_id", "player"))
	return setup_command(BattleRules.COMMAND_MOVE_CARD, {
		"source": source_data,
		"targets": [],
		"payload": payload,
		"parent_command_id": str(args.get("parent_command_id", "")),
		"created_by_event_id": str(args.get("created_by_event_id", "")),
		"debug_label": str(args.get("debug_label", "move_card")),
	})
