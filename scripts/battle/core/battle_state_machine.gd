extends RefCounted

signal state_changed(previous_state: String, next_state: String, reason: String)

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")

var current_state := BattleRules.STATE_BATTLE_INIT
var history: Array = []


func transition_to(next_state: String, reason := "") -> void:
	if current_state == next_state:
		return

	var previous_state := current_state
	current_state = next_state
	history.append({
		"from": previous_state,
		"to": next_state,
		"reason": reason,
	})
	state_changed.emit(previous_state, next_state, reason)


func get_state() -> String:
	return current_state


func is_input_allowed() -> bool:
	return current_state == BattleRules.STATE_PLAYER_ACTION_WINDOW


func is_resolving() -> bool:
	return current_state == BattleRules.STATE_COMMAND_RESOLVING


func is_finished() -> bool:
	return current_state == BattleRules.STATE_BATTLE_END

