extends RefCounted


func get_effect_id() -> String:
	return "base_effect"


func get_display_name() -> String:
	return "Base Effect"


func get_preview_text(_card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	return "Translate the card effect into atomic battle actions."


func build_actions(_card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	return []


func execute(card_template: Dictionary, card_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var actions := build_actions(card_template, card_instance, context)
	return {
		"ok": true,
		"effect_id": get_effect_id(),
		"display_name": get_display_name(),
		"preview_text": get_preview_text(card_template, card_instance),
		"message": "Effect translated into action descriptors.",
		"actions": actions,
		"context": context.duplicate(true),
	}
