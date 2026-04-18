extends "res://scripts/cards/effects/base_card_effect.gd"

const SequenceCardEffect = preload("res://scripts/cards/effects/sequence_card_effect.gd")
const SingleDamageCardEffect = preload("res://scripts/cards/effects/single_damage_card_effect.gd")

var _sequence_effect := SequenceCardEffect.new()


func get_effect_id() -> String:
	return "status_combo_effect"


func get_display_name() -> String:
	return "Status Combo Effect"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var description := str(card_template.get("description", ""))
	if not description.is_empty():
		return description
	return "Resolve the card through the shared status-aware combo pipeline."


func execute(card_template: Dictionary, card_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var battle_context = context.get("battle_context", null)
	if battle_context == null:
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Status combo effect requires a battle context.",
		}

	var base_values: Dictionary = card_template.get("base_values", {})
	var status_id := str(base_values.get("status_id", ""))
	if status_id.is_empty():
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Status combo effect is missing status_id.",
		}

	var status_owner_unit_id := _resolve_status_owner_unit_id(base_values, context)
	if status_owner_unit_id.is_empty():
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Status combo effect could not resolve the status owner.",
		}

	var required_status_min_stacks: int = max(int(base_values.get("required_status_min_stacks", 1)), 1)
	var status_stacks_before: int = battle_context.get_status_stacks(status_owner_unit_id, status_id)
	var condition_met: bool = status_stacks_before >= required_status_min_stacks
	var actions: Array = []
	var replace_primary_with_conditional: bool = bool(base_values.get("replace_primary_with_conditional", false))

	if condition_met and replace_primary_with_conditional:
		actions.append_array(_build_effect_actions(card_template, base_values.get("conditional_effects", []), context))
	else:
		actions.append_array(_build_effect_actions(card_template, base_values.get("primary_effects", []), context))
		if condition_met:
			actions.append_array(_build_effect_actions(card_template, base_values.get("conditional_effects", []), context))
		else:
			actions.append_array(_build_effect_actions(card_template, base_values.get("else_effects", []), context))

	var consumed_status_stacks: int = 0
	var consume_status_stacks: int = max(int(base_values.get("consume_status_stacks_on_condition", 0)), 0)
	if condition_met and consume_status_stacks > 0:
		var consume_result: Dictionary = battle_context.consume_status(status_owner_unit_id, status_id, consume_status_stacks)
		consumed_status_stacks = int(consume_result.get("consumed_stacks", 0))
		if consumed_status_stacks > 0:
			battle_context.append_logic_log("%s consumes %s stack(s) of %s." % [
				str(card_template.get("name", "Card")),
				consumed_status_stacks,
				status_id,
			])
	elif not condition_met:
		battle_context.append_logic_log("%s bonus condition was not met." % str(card_template.get("name", "Card")))

	return {
		"ok": true,
		"effect_id": get_effect_id(),
		"display_name": get_display_name(),
		"preview_text": get_preview_text(card_template, card_instance),
		"message": "Status combo effect translated into action descriptors.",
		"actions": actions,
		"context": context.duplicate(true),
		"condition_met": condition_met,
		"status_stacks_before": status_stacks_before,
		"consumed_status_stacks": consumed_status_stacks,
		"status_owner_unit_id": status_owner_unit_id,
	}


func _resolve_status_owner_unit_id(base_values: Dictionary, context: Dictionary) -> String:
	var status_source := str(base_values.get("status_source", "self"))
	match status_source:
		"target", "enemy", "selected_enemy":
			return str(context.get("target_unit_id", ""))
		"player", "self":
			return str(context.get("source_unit_id", ""))
		_:
			return str(context.get("source_unit_id", ""))


func _build_effect_actions(card_template: Dictionary, effect_specs: Array, context: Dictionary) -> Array:
	var actions: Array = []
	for effect_spec_variant in effect_specs:
		if not (effect_spec_variant is Dictionary):
			continue
		actions.append_array(_build_actions_for_effect_spec(card_template, effect_spec_variant, context))
	return actions


func _build_actions_for_effect_spec(card_template: Dictionary, effect_spec: Dictionary, context: Dictionary) -> Array:
	var kind := str(effect_spec.get("kind", ""))
	match kind:
		"deal_damage":
			var damage_action := _build_damage_action(card_template, effect_spec, context)
			return [damage_action] if not damage_action.is_empty() else []
		"multi_strike_damage":
			return _build_multi_strike_actions(card_template, effect_spec, context)
		_:
			return _sequence_effect.build_actions_from_effect_specs(card_template, [effect_spec])


func _build_damage_action(card_template: Dictionary, effect_spec: Dictionary, context: Dictionary) -> Dictionary:
	var damage_amount := int(effect_spec.get("amount", effect_spec.get("damage", 0)))
	if damage_amount <= 0:
		return {}

	var override_data := {
		"amount": damage_amount,
		"damage_kind": str(effect_spec.get("damage_kind", get_effect_id())),
	}
	var explicit_target_unit_id := _resolve_explicit_target_unit_id(effect_spec, context)
	if not explicit_target_unit_id.is_empty():
		override_data["target_unit_id"] = explicit_target_unit_id
	var target_rule_override := str(effect_spec.get("target_rule_id", ""))
	if not target_rule_override.is_empty():
		override_data["target_rule_id"] = target_rule_override
	if bool(effect_spec.get("resolve_target_on_execute", false)):
		override_data["resolve_target_on_execute"] = true
	if effect_spec.has("hit_index"):
		override_data["hit_index"] = int(effect_spec.get("hit_index", 0))
	return SingleDamageCardEffect.build_damage_action(card_template, context, override_data)


func _build_multi_strike_actions(card_template: Dictionary, effect_spec: Dictionary, context: Dictionary) -> Array:
	var damage_amount := int(effect_spec.get("amount", effect_spec.get("damage", 0)))
	var repeat_count := int(effect_spec.get("repeat_count", 0))
	if damage_amount <= 0 or repeat_count <= 0:
		return []

	var actions: Array = []
	var explicit_target_unit_id := _resolve_explicit_target_unit_id(effect_spec, context)
	var target_rule_id := str(effect_spec.get("target_rule_id", card_template.get("target_rule_id", "")))
	for hit_index in range(repeat_count):
		var override_data := {
			"amount": damage_amount,
			"damage_kind": str(effect_spec.get("damage_kind", get_effect_id())),
			"hit_index": hit_index + 1,
		}
		if not explicit_target_unit_id.is_empty():
			override_data["target_unit_id"] = explicit_target_unit_id
		elif not target_rule_id.is_empty():
			override_data["target_rule_id"] = target_rule_id
			override_data["resolve_target_on_execute"] = true
		var action := SingleDamageCardEffect.build_damage_action(card_template, context, override_data)
		if action.is_empty():
			continue
		actions.append(action)
	return actions


func _resolve_explicit_target_unit_id(effect_spec: Dictionary, context: Dictionary) -> String:
	var target := str(effect_spec.get("target", ""))
	match target:
		"self", "player":
			return str(context.get("source_unit_id", ""))
		"target", "enemy", "selected_enemy":
			return ""
		_:
			return ""
