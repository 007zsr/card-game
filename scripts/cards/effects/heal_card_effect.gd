extends "res://scripts/cards/effects/base_card_effect.gd"


func get_effect_id() -> String:
	return "restore_health"


func get_display_name() -> String:
	return "Restore Health"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var heal_amount := int(base_values.get("heal", 0))
	return "恢复自身 %s 点生命。" % heal_amount


func build_actions(card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	var heal_amount := int(base_values.get("heal", 0))
	if heal_amount <= 0:
		return []
	return [
		{
			"action": "heal",
			"target": "self",
			"amount": heal_amount,
		},
	]
