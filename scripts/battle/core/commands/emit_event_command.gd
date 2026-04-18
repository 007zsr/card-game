extends "res://scripts/battle/core/battle_command.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func setup_emit(event_type: String, phase: String, args: Dictionary = {}) -> RefCounted:
	var payload: Dictionary = args.get("payload", {}).duplicate(true)
	payload["event_type"] = event_type
	payload["phase"] = phase
	return setup_command(BattleRules.COMMAND_EMIT_EVENT, {
		"source": args.get("source", {}).duplicate(true),
		"targets": args.get("targets", []).duplicate(true),
		"payload": payload,
		"parent_command_id": str(args.get("parent_command_id", "")),
		"created_by_event_id": str(args.get("created_by_event_id", "")),
		"debug_label": str(args.get("debug_label", "emit_event")),
	})
