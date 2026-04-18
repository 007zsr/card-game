extends "res://scripts/cards/effects/base_card_effect.gd"

const SingleDamageCardEffect = preload("res://scripts/cards/effects/single_damage_card_effect.gd")


func get_effect_id() -> String:
	return "multi_strike_damage"


func get_display_name() -> String:
	return "Multi Strike"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var damage := int(base_values.get("damage", 0))
	var repeat_count := int(base_values.get("repeat_count", 0))
	if str(card_template.get("target_rule_id", "")) == "standard_attack_nearest_random":
		return "常规攻击：按现役攻击规则连续结算 %s 段，每段造成 %s 点伤害。" % [repeat_count, damage]
	return "连续结算 %s 段伤害，每段造成 %s 点伤害。" % [repeat_count, damage]


func build_actions(card_template: Dictionary, _card_instance: Dictionary, context: Dictionary = {}) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	var damage := int(base_values.get("damage", 0))
	var repeat_count := int(base_values.get("repeat_count", 0))
	var target_rule_id := str(card_template.get("target_rule_id", ""))
	if damage <= 0 or repeat_count <= 0:
		return []

	var actions: Array = []
	for hit_index in range(repeat_count):
		# Multi-strike only controls repeat timing and per-hit target resolution.
		# Each atomic hit still reuses the shared single-hit damage action builder.
		var action := SingleDamageCardEffect.build_damage_action(card_template, context, {
			"amount": damage,
			"damage_kind": get_effect_id(),
			"hit_index": hit_index + 1,
			"resolve_target_on_execute": not target_rule_id.is_empty(),
			"target_rule_id": target_rule_id,
		})
		if action.is_empty():
			continue
		actions.append(action)
	return actions
