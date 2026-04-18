extends Node

const StatModifierEquipmentEffect = preload("res://scripts/items/effects/stat_modifier_equipment_effect.gd")
const GrantCardOnEquipEffect = preload("res://scripts/items/effects/grant_card_on_equip_effect.gd")

var effects_by_id: Dictionary = {}


func _ready() -> void:
	_register_effects()


func _register_effects() -> void:
	effects_by_id.clear()
	_register_effect(StatModifierEquipmentEffect.new())
	_register_effect(GrantCardOnEquipEffect.new())


func _register_effect(effect: RefCounted) -> void:
	effects_by_id[effect.get_effect_id()] = effect


func get_effect(effect_id: String) -> RefCounted:
	return effects_by_id.get(effect_id, null)


func get_effect_preview_text(item_template: Dictionary, item_instance: Dictionary = {}) -> String:
	var evaluated_effects := build_item_effect_state(item_template, item_instance, {
		"preview_only": true,
	})
	var effect_lines: Array = evaluated_effects.get("effect_lines", [])
	if effect_lines.is_empty():
		return "无额外效果"
	return ", ".join(effect_lines)


func build_item_effect_state(item_template: Dictionary, item_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var result := {
		"stat_modifiers": {},
		"effect_lines": [],
		"desired_card_grants": [],
	}

	var effect_entries: Array = item_template.get("effects", [])
	for effect_entry in effect_entries:
		var effect_id := str(effect_entry.get("effect_id", ""))
		var effect := get_effect(effect_id)
		if effect == null:
			continue

		var effect_result: Dictionary = {}
		if effect.has_method("evaluate"):
			effect_result = effect.evaluate(effect_entry, item_template, item_instance, context)
		elif effect.has_method("apply"):
			effect_result = effect.apply(effect_entry, item_template, item_instance, context)

		var stat_modifiers: Dictionary = effect_result.get("stat_modifiers", {})
		for stat_key in stat_modifiers.keys():
			result["stat_modifiers"][stat_key] = int(result["stat_modifiers"].get(stat_key, 0)) + int(stat_modifiers[stat_key])

		var label := str(effect_result.get("label", ""))
		if not label.is_empty():
			result["effect_lines"].append(label)

		var desired_card_grants: Array = effect_result.get("desired_card_grants", [])
		for desired_grant in desired_card_grants:
			if desired_grant is Dictionary:
				result["desired_card_grants"].append(desired_grant.duplicate(true))

	return result


func apply_item_effects(item_template: Dictionary, item_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var result := {
		"stat_modifiers": {},
		"effect_lines": [],
		"granted_card_instance_ids": [],
	}

	var effect_entries: Array = item_template.get("effects", [])
	for effect_entry in effect_entries:
		var effect_id := str(effect_entry.get("effect_id", ""))
		var effect := get_effect(effect_id)
		if effect == null:
			continue

		var effect_result: Dictionary = {}
		if effect.has_method("apply"):
			effect_result = effect.apply(effect_entry, item_template, item_instance, context)
		elif effect.has_method("evaluate"):
			effect_result = effect.evaluate(effect_entry, item_template, item_instance, context)
		var stat_modifiers: Dictionary = effect_result.get("stat_modifiers", {})
		for stat_key in stat_modifiers.keys():
			result["stat_modifiers"][stat_key] = int(result["stat_modifiers"].get(stat_key, 0)) + int(stat_modifiers[stat_key])

		var label := str(effect_result.get("label", ""))
		if not label.is_empty():
			result["effect_lines"].append(label)

		var granted_card_instance_ids: Array = effect_result.get("granted_card_instance_ids", [])
		for granted_card_instance_id in granted_card_instance_ids:
			result["granted_card_instance_ids"].append(str(granted_card_instance_id))

	return result


func remove_item_effects(item_template: Dictionary, item_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var result := {
		"instance_id": str(item_instance.get("instance_id", "")),
		"removed_card_instance_ids": [],
	}

	var effect_entries: Array = item_template.get("effects", [])
	for effect_entry in effect_entries:
		var effect_id := str(effect_entry.get("effect_id", ""))
		var effect := get_effect(effect_id)
		if effect == null or not effect.has_method("remove"):
			continue

		var effect_result: Dictionary = effect.remove(effect_entry, item_template, item_instance, context)
		var removed_card_instance_ids: Array = effect_result.get("removed_card_instance_ids", [])
		for removed_card_instance_id in removed_card_instance_ids:
			result["removed_card_instance_ids"].append(str(removed_card_instance_id))

	return result
