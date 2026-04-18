extends "res://scripts/cards/effects/base_card_effect.gd"

const StatusLibrary = preload("res://scripts/battle/core/status_library.gd")

var _status_library := StatusLibrary.new()


func get_effect_id() -> String:
	return "sequence_card_actions"


func get_display_name() -> String:
	return "Sequence Card Actions"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var description := str(card_template.get("description", ""))
	if not description.is_empty():
		return description
	return _build_preview_from_specs(card_template, _extract_effect_specs(card_template))


func build_actions(card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	return build_actions_from_effect_specs(card_template, _extract_effect_specs(card_template))


func build_actions_from_effect_specs(card_template: Dictionary, effect_specs: Array) -> Array:
	var actions: Array = []
	for effect_spec_variant in effect_specs:
		if not (effect_spec_variant is Dictionary):
			continue
		var action_data := _build_action_from_effect_spec(card_template, effect_spec_variant)
		if action_data.is_empty():
			continue
		actions.append(action_data)
	return actions


func _extract_effect_specs(card_template: Dictionary) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	return base_values.get("effects", [])


func _build_action_from_effect_spec(card_template: Dictionary, effect_spec: Dictionary) -> Dictionary:
	var kind := str(effect_spec.get("kind", ""))
	var target := str(effect_spec.get("target", "self" if str(card_template.get("target_type", "")) == "self" else "target"))
	match kind:
		"heal":
			var heal_amount := int(effect_spec.get("amount", 0))
			if heal_amount <= 0:
				return {}
			return {
				"action": "heal",
				"target": target,
				"amount": heal_amount,
			}
		"restore_spirit_qi":
			var spirit_qi_amount := int(effect_spec.get("amount", 0))
			if spirit_qi_amount == 0:
				return {}
			return {
				"action": "modify_energy",
				"target": target,
				"amount": spirit_qi_amount,
				"mode": "add",
			}
		"draw_cards":
			var draw_amount := int(effect_spec.get("amount", 0))
			if draw_amount <= 0:
				return {}
			return {
				"action": "draw_card",
				"target": target,
				"amount": draw_amount,
			}
		"gain_block":
			var block_amount := int(effect_spec.get("amount", 0))
			if block_amount <= 0:
				return {}
			return {
				"action": "gain_block",
				"target": target,
				"amount": block_amount,
			}
		"apply_status":
			var status_id := str(effect_spec.get("status_id", ""))
			var stacks := int(effect_spec.get("stacks", effect_spec.get("amount", 0)))
			if status_id.is_empty() or stacks <= 0:
				return {}
			var action_data := {
				"action": "apply_status",
				"target": target,
				"status_id": status_id,
				"stacks": stacks,
			}
			if effect_spec.has("runtime_data"):
				action_data["runtime_data"] = effect_spec.get("runtime_data", {}).duplicate(true)
			return action_data
		_:
			return {}


func _build_preview_from_specs(card_template: Dictionary, effect_specs: Array) -> String:
	var preview_parts: Array = []
	for effect_spec_variant in effect_specs:
		if not (effect_spec_variant is Dictionary):
			continue
		var preview_part := _build_effect_preview(card_template, effect_spec_variant)
		if preview_part.is_empty():
			continue
		preview_parts.append(preview_part)
	return "。".join(preview_parts) + ("。" if not preview_parts.is_empty() else "")


func _build_effect_preview(card_template: Dictionary, effect_spec: Dictionary) -> String:
	var kind := str(effect_spec.get("kind", ""))
	var target_label := _get_target_label(card_template, effect_spec)
	match kind:
		"heal":
			return "恢复%s %s 点生命" % [target_label, int(effect_spec.get("amount", 0))]
		"restore_spirit_qi":
			return "恢复%s %s 点灵气" % [target_label, int(effect_spec.get("amount", 0))]
		"draw_cards":
			return "抽 %s 张牌" % int(effect_spec.get("amount", 0))
		"gain_block":
			return "获得 %s 点护盾" % int(effect_spec.get("amount", 0))
		"apply_status":
			var status_id := str(effect_spec.get("status_id", ""))
			var definition: RefCounted = _status_library.get_template(status_id)
			var status_name := status_id
			if definition != null:
				status_name = definition.get_display_name()
			return "给予%s%s %s" % [target_label, status_name, int(effect_spec.get("stacks", effect_spec.get("amount", 0)))]
		_:
			return ""


func _get_target_label(card_template: Dictionary, effect_spec: Dictionary) -> String:
	var target := str(effect_spec.get("target", "self" if str(card_template.get("target_type", "")) == "self" else "target"))
	if target == "self":
		return "自身"
	if target == "player":
		return "玩家"
	return "目标"
