extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func get_template_id() -> String:
	return "strength_demo"


func get_display_name() -> String:
	return "Strength Demo"


func get_hook_registrations(_modifier_instance: Dictionary) -> Array:
	return [
		{
			"hook_id": "strength_damage_bonus",
			"event_type": BattleRules.EVENT_BEFORE_DAMAGE_CALCULATE,
			"phase": BattleRules.PHASE_BEFORE,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, modifier_instance: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "strength_damage_bonus":
		return

	var owner_unit_id := str(modifier_instance.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("source_unit_id", "")) != owner_unit_id:
		return
	if int(payload.get("amount", 0)) <= 0:
		return

	var bonus := int(modifier_instance.get("stacks", 0))
	payload["amount"] = int(payload.get("amount", 0)) + bonus
	event["payload"] = payload
	context.append_logic_log("%s adds %s damage to %s." % [get_display_name(), bonus, str(payload.get("debug_label", "damage"))])

