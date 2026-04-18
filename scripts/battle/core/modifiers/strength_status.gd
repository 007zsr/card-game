extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func get_status_id() -> String:
	return "strength"


func get_display_name() -> String:
	return "力量"


func get_icon_text() -> String:
	return "力"


func get_hook_registrations(_status_runtime: Dictionary) -> Array:
	return [
		{
			"hook_id": "strength_damage_bonus",
			"event_type": BattleRules.EVENT_BEFORE_DAMAGE_CALCULATE,
			"phase": BattleRules.PHASE_BEFORE,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, status_runtime: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "strength_damage_bonus":
		return

	var owner_unit_id := str(status_runtime.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("source_unit_id", "")) != owner_unit_id:
		return
	if int(payload.get("amount", 0)) <= 0:
		return

	var bonus := int(status_runtime.get("stacks", 0))
	payload["amount"] = int(payload.get("amount", 0)) + bonus
	event["payload"] = payload
	context.append_logic_log("%s使 %s 的伤害提高 %s。" % [
		get_display_name(),
		context.get_unit_display_name(owner_unit_id),
		bonus,
	])


func build_tooltip_text(_status_runtime: Dictionary) -> String:
	return "造成伤害前，令来源伤害额外提高等同层数的数值。"

