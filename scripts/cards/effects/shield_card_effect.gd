extends "res://scripts/cards/effects/base_card_effect.gd"


func get_effect_id() -> String:
	return "energy_shield_guard"


func get_display_name() -> String:
	return "Energy Shield"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var shield := int(base_values.get("shield", 0))
	var next_turn_shield := int(base_values.get("next_turn_shield", 0))
	if next_turn_shield > 0:
		return "获得 %s 点护盾。下回合开始时，再获得 %s 点护盾。" % [shield, next_turn_shield]
	return "获得 %s 点护盾。" % shield
	return "Gain %s block." % shield


func build_actions(card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	var shield := int(base_values.get("shield", 0))
	var next_turn_shield := int(base_values.get("next_turn_shield", 0))
	if next_turn_shield > 0:
		var actions: Array = []
		if shield > 0:
			actions.append({
				"action": "gain_block",
				"target": "self",
				"amount": shield,
			})
		actions.append({
			"action": "apply_status",
			"target": "self",
			"status_id": "next_turn_block",
			"stacks": next_turn_shield,
		})
		return actions
	return [
		{
			"action": "gain_block",
			"target": "self",
			"amount": shield,
		},
	]
