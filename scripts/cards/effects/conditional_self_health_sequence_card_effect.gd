extends "res://scripts/cards/effects/base_card_effect.gd"

const SequenceCardEffect = preload("res://scripts/cards/effects/sequence_card_effect.gd")

var _sequence_effect := SequenceCardEffect.new()


func get_effect_id() -> String:
	return "conditional_self_health_sequence"


func get_display_name() -> String:
	return "Conditional Self Health Sequence"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var description := str(card_template.get("description", ""))
	if not description.is_empty():
		return description
	var base_values: Dictionary = card_template.get("base_values", {})
	var primary_preview := _sequence_effect._build_preview_from_specs(card_template, base_values.get("primary_effects", []))
	var conditional_preview := _sequence_effect._build_preview_from_specs(card_template, base_values.get("conditional_effects", []))
	var threshold_percent := int(round(float(base_values.get("health_ratio_below", 0.0)) * 100.0))
	if conditional_preview.is_empty():
		return primary_preview
	return "%s若自身生命低于 %s%%，再%s" % [primary_preview, threshold_percent, conditional_preview]


func execute(card_template: Dictionary, card_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var battle_context = context.get("battle_context", null)
	if battle_context == null:
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Conditional self health sequence requires a battle context.",
		}

	var source_unit_id := str(context.get("source_unit_id", ""))
	if source_unit_id.is_empty():
		source_unit_id = str(battle_context.player_unit.get("unit_id", "player"))

	var base_values: Dictionary = card_template.get("base_values", {})
	var threshold_ratio := float(base_values.get("health_ratio_below", 0.0))
	if threshold_ratio <= 0.0:
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Conditional self health sequence is missing a positive health_ratio_below threshold.",
		}

	var actions: Array = _sequence_effect.build_actions_from_effect_specs(card_template, base_values.get("primary_effects", []))
	var condition_met: bool = bool(battle_context.is_unit_health_ratio_below(source_unit_id, threshold_ratio))
	if condition_met:
		actions.append_array(_sequence_effect.build_actions_from_effect_specs(card_template, base_values.get("conditional_effects", [])))
	else:
		battle_context.append_logic_log("%s 未追加条件效果：%s 当前生命未低于 %s%%。" % [
			str(card_template.get("name", "Card")),
			battle_context.get_unit_display_name(source_unit_id),
			int(round(threshold_ratio * 100.0)),
		])

	return {
		"ok": true,
		"effect_id": get_effect_id(),
		"display_name": get_display_name(),
		"preview_text": get_preview_text(card_template, card_instance),
		"message": "Conditional self health sequence translated into action descriptors.",
		"actions": actions,
		"context": context.duplicate(true),
		"condition_met": condition_met,
		"threshold_ratio": threshold_ratio,
	}
