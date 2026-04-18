extends "res://scripts/cards/effects/base_card_effect.gd"


func get_effect_id() -> String:
	return "greatsword_smash_damage"


func get_display_name() -> String:
	return "Greatsword Smash"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	return preload("res://scripts/cards/effects/single_damage_card_effect.gd").new().get_preview_text(card_template, _card_instance)


func build_actions(card_template: Dictionary, _card_instance: Dictionary, context: Dictionary = {}) -> Array:
	return preload("res://scripts/cards/effects/single_damage_card_effect.gd").new().build_actions(card_template, _card_instance, context)
