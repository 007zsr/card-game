extends "res://scripts/cards/effects/base_card_effect.gd"

const ApplyStatusCardEffect = preload("res://scripts/cards/effects/apply_status_card_effect.gd")
const StatusLibrary = preload("res://scripts/battle/core/status_library.gd")

var _apply_status_effect := ApplyStatusCardEffect.new()
var _status_library := StatusLibrary.new()


func get_effect_id() -> String:
	return "conditional_apply_status_effect"


func get_display_name() -> String:
	return "Conditional Apply Status"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var required_status_id := str(base_values.get("required_status_id", ""))
	var required_min_stacks: int = max(int(base_values.get("required_status_min_stacks", 1)), 1)
	var status_id := str(base_values.get("status_id", ""))
	var stacks := int(base_values.get("status_stacks", 0))
	var required_display_name := _get_status_display_name(required_status_id)
	var status_display_name := _get_status_display_name(status_id)
	var condition_text: String = "目标已有%s" % required_display_name
	if required_min_stacks > 1:
		condition_text = "目标至少有 %s 层%s" % [required_min_stacks, required_display_name]
	return "若%s，则令目标获得 %s %s 层。" % [condition_text, status_display_name, stacks]


func execute(card_template: Dictionary, card_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var battle_context = context.get("battle_context", null)
	if battle_context == null:
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Conditional apply status requires a battle context.",
		}

	var target_unit_id := str(context.get("target_unit_id", ""))
	if target_unit_id.is_empty():
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Conditional apply status requires a resolved target.",
		}

	var base_values: Dictionary = card_template.get("base_values", {})
	var required_status_id := str(base_values.get("required_status_id", ""))
	var required_min_stacks: int = max(int(base_values.get("required_status_min_stacks", 1)), 1)
	if required_status_id.is_empty():
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Conditional apply status is missing required_status_id.",
		}

	var required_status: Dictionary = battle_context.status_service.get_status(target_unit_id, required_status_id)
	if int(required_status.get("stacks", 0)) < required_min_stacks:
		battle_context.append_logic_log("%s 未生效：%s 当前不满足 %s 条件。" % [
			str(card_template.get("name", "Card")),
			battle_context.get_unit_display_name(target_unit_id),
			_get_status_display_name(required_status_id),
		])
		return {
			"ok": true,
			"effect_id": get_effect_id(),
			"display_name": get_display_name(),
			"preview_text": get_preview_text(card_template, card_instance),
			"message": "Condition not met.",
			"actions": [],
			"context": context.duplicate(true),
			"condition_met": false,
		}

	var actions: Array = _apply_status_effect.build_actions(card_template, card_instance, context)
	if actions.is_empty():
		return {
			"ok": false,
			"effect_id": get_effect_id(),
			"message": "Conditional apply status could not build apply_status actions.",
		}

	return {
		"ok": true,
		"effect_id": get_effect_id(),
		"display_name": get_display_name(),
		"preview_text": get_preview_text(card_template, card_instance),
		"message": "Condition met.",
		"actions": actions,
		"context": context.duplicate(true),
		"condition_met": true,
	}


func _get_status_display_name(status_id: String) -> String:
	var definition: RefCounted = _status_library.get_template(status_id)
	if definition == null:
		return status_id
	return definition.get_display_name()
