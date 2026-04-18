extends "res://scripts/cards/effects/base_card_effect.gd"

const SingleDamageCardEffect = preload("res://scripts/cards/effects/single_damage_card_effect.gd")


func get_effect_id() -> String:
	return "consume_up_to_status_bonus_damage"


func get_display_name() -> String:
	return "Consume Up To Status Bonus Damage"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var description := str(card_template.get("description", ""))
	if not description.is_empty():
		return description
	return "Deal base damage, then consume up to the configured status cap for bonus damage."


func execute(card_template: Dictionary, card_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var battle_context = context.get("battle_context", null)
	if battle_context == null:
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Consume-up-to bonus damage requires a battle context.",
		}

	var source_unit_id := str(context.get("source_unit_id", ""))
	if source_unit_id.is_empty():
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Consume-up-to bonus damage requires a source unit.",
		}

	var base_values: Dictionary = card_template.get("base_values", {})
	var status_id := str(base_values.get("status_id", ""))
	var max_consume_stacks: int = max(int(base_values.get("max_consume_stacks", 0)), 0)
	var base_damage: int = int(base_values.get("damage", 0))
	var bonus_damage_per_stack: int = int(base_values.get("bonus_damage_per_stack", 0))
	if status_id.is_empty() or base_damage <= 0 or bonus_damage_per_stack <= 0:
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Consume-up-to bonus damage is missing required numeric values.",
		}

	var status_stacks_before: int = battle_context.get_status_stacks(source_unit_id, status_id)
	var consumed_status_stacks: int = min(status_stacks_before, max_consume_stacks)
	if consumed_status_stacks > 0:
		var consume_result: Dictionary = battle_context.consume_status(source_unit_id, status_id, consumed_status_stacks)
		consumed_status_stacks = int(consume_result.get("consumed_stacks", 0))
		if consumed_status_stacks > 0:
			battle_context.append_logic_log("%s consumes %s stack(s) of %s." % [
				str(card_template.get("name", "Card")),
				consumed_status_stacks,
				status_id,
			])

	var actions: Array = []
	var base_damage_action := SingleDamageCardEffect.build_damage_action(card_template, context, {
		"amount": base_damage,
		"damage_kind": get_effect_id(),
	})
	if not base_damage_action.is_empty():
		actions.append(base_damage_action)
	for bonus_index in range(consumed_status_stacks):
		var bonus_damage_action := SingleDamageCardEffect.build_damage_action(card_template, context, {
			"amount": bonus_damage_per_stack,
			"damage_kind": get_effect_id(),
			"hit_index": bonus_index + 2,
		})
		if bonus_damage_action.is_empty():
			continue
		actions.append(bonus_damage_action)

	return {
		"ok": true,
		"effect_id": get_effect_id(),
		"display_name": get_display_name(),
		"preview_text": get_preview_text(card_template, card_instance),
		"message": "Consume-up-to bonus damage translated into action descriptors.",
		"actions": actions,
		"context": context.duplicate(true),
		"status_stacks_before": status_stacks_before,
		"consumed_status_stacks": consumed_status_stacks,
	}
