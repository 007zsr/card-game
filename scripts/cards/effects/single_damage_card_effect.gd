extends "res://scripts/cards/effects/base_card_effect.gd"


func get_effect_id() -> String:
	return "single_damage"


func get_display_name() -> String:
	return "Single Damage"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var damage := int(base_values.get("damage", 0))
	if str(card_template.get("target_rule_id", "")) == "standard_attack_nearest_random":
		return "常规攻击：对最靠左非空列中的随机 1 个敌人造成 %s 点伤害。" % damage
	return "对单个目标造成 %s 点伤害。" % damage


static func build_damage_action(card_template: Dictionary, context: Dictionary = {}, override_data: Dictionary = {}) -> Dictionary:
	var base_values: Dictionary = card_template.get("base_values", {})
	var damage := int(override_data.get("amount", base_values.get("damage", 0)))
	if damage <= 0:
		return {}

	var target_rule_id := str(override_data.get("target_rule_id", card_template.get("target_rule_id", "")))
	var target_unit_id := str(override_data.get("target_unit_id", context.get("target_unit_id", "")))
	if target_rule_id.is_empty() and target_unit_id.is_empty():
		return {}

	var action := {
		"action": "deal_damage",
		"amount": damage,
		"damage_kind": str(override_data.get("damage_kind", "single_damage")),
	}
	if not target_rule_id.is_empty():
		action["target_rule_id"] = target_rule_id
	if not target_unit_id.is_empty():
		action["target_unit_id"] = target_unit_id
	if bool(override_data.get("resolve_target_on_execute", false)):
		action["resolve_target_on_execute"] = true
	if override_data.has("hit_index"):
		action["hit_index"] = int(override_data.get("hit_index", 0))
	return action


func build_actions(card_template: Dictionary, _card_instance: Dictionary, context: Dictionary = {}) -> Array:
	var action := build_damage_action(card_template, context, {
		"damage_kind": get_effect_id(),
	})
	if action.is_empty():
		return []
	return [action]
