extends "res://scripts/cards/effects/base_card_effect.gd"


func get_effect_id() -> String:
	return "restore_spirit_qi"


func get_display_name() -> String:
	return "Restore Spirit Qi"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var spirit_qi_gain := int(base_values.get("spirit_qi_gain", 0))
	return "恢复 %s 点灵气。" % spirit_qi_gain


func build_actions(card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	var spirit_qi_gain := int(base_values.get("spirit_qi_gain", 0))
	if spirit_qi_gain <= 0:
		return []
	return [
		{
			"action": "modify_energy",
			"target": "self",
			"amount": spirit_qi_gain,
			"mode": "add",
		},
	]
