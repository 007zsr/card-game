extends "res://scripts/cards/effects/base_card_effect.gd"


func get_effect_id() -> String:
	return "draw_cards"


func get_display_name() -> String:
	return "Draw Cards"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var draw_count := int(base_values.get("draw_count", 0))
	var next_turn_draw_count := int(base_values.get("next_turn_draw_count", 0))
	if next_turn_draw_count > 0:
		return "抽 %s 张牌。下回合开始时，再抽 %s 张牌。" % [draw_count, next_turn_draw_count]
	return "抽 %s 张牌。" % draw_count
	return "抽 %s 张牌。" % draw_count


func build_actions(card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	var draw_count := int(base_values.get("draw_count", 0))
	var next_turn_draw_count := int(base_values.get("next_turn_draw_count", 0))
	if draw_count <= 0 and next_turn_draw_count <= 0:
		return []
	if next_turn_draw_count > 0:
		var actions: Array = []
		if draw_count > 0:
			actions.append({
				"action": "draw_card",
				"target": "self",
				"amount": draw_count,
			})
		actions.append({
			"action": "apply_status",
			"target": "self",
			"status_id": "next_turn_draw",
			"stacks": next_turn_draw_count,
		})
		return actions
	return [
		{
			"action": "draw_card",
			"target": "self",
			"amount": draw_count,
		},
	]
