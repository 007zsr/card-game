extends Node

const ApplyStatusCardEffect = preload("res://scripts/cards/effects/apply_status_card_effect.gd")
const ConditionalApplyStatusCardEffect = preload("res://scripts/cards/effects/conditional_apply_status_card_effect.gd")
const ConditionalSelfHealthSequenceCardEffect = preload("res://scripts/cards/effects/conditional_self_health_sequence_card_effect.gd")
const ConsumeUpToStatusBonusDamageCardEffect = preload("res://scripts/cards/effects/consume_up_to_status_bonus_damage_card_effect.gd")
const DrawCardEffect = preload("res://scripts/cards/effects/draw_card_effect.gd")
const HealCardEffect = preload("res://scripts/cards/effects/heal_card_effect.gd")
const MultiStrikeCardEffect = preload("res://scripts/cards/effects/multi_strike_card_effect.gd")
const RestoreSpiritQiCardEffect = preload("res://scripts/cards/effects/restore_spirit_qi_card_effect.gd")
const SequenceCardEffect = preload("res://scripts/cards/effects/sequence_card_effect.gd")
const ShieldCardEffect = preload("res://scripts/cards/effects/shield_card_effect.gd")
const SingleDamageCardEffect = preload("res://scripts/cards/effects/single_damage_card_effect.gd")
const StatusComboCardEffect = preload("res://scripts/cards/effects/status_combo_card_effect.gd")

const SINGLE_DAMAGE_LEGACY_EFFECT_IDS := [
	"slash_damage",
	"greatsword_smash_damage",
]

var effects_by_id: Dictionary = {}


func _ready() -> void:
	_register_effects()


func _register_effects() -> void:
	effects_by_id.clear()
	var single_damage_effect := SingleDamageCardEffect.new()
	_register_effect(single_damage_effect)
	for legacy_effect_id in SINGLE_DAMAGE_LEGACY_EFFECT_IDS:
		_register_effect_alias(legacy_effect_id, single_damage_effect)
	_register_effect(ApplyStatusCardEffect.new())
	_register_effect(ConditionalApplyStatusCardEffect.new())
	_register_effect(ConditionalSelfHealthSequenceCardEffect.new())
	_register_effect(ConsumeUpToStatusBonusDamageCardEffect.new())
	_register_effect(DrawCardEffect.new())
	_register_effect(HealCardEffect.new())
	_register_effect(MultiStrikeCardEffect.new())
	_register_effect(RestoreSpiritQiCardEffect.new())
	_register_effect(SequenceCardEffect.new())
	_register_effect(ShieldCardEffect.new())
	_register_effect(StatusComboCardEffect.new())


func _register_effect(effect: RefCounted) -> void:
	effects_by_id[effect.get_effect_id()] = effect


func _register_effect_alias(effect_id: String, effect: RefCounted) -> void:
	effects_by_id[effect_id] = effect


func has_effect(effect_id: String) -> bool:
	return effects_by_id.has(effect_id)


func get_effect(effect_id: String) -> RefCounted:
	return effects_by_id.get(effect_id, null)


func get_effect_preview_text(effect_id: String, card_template: Dictionary, card_instance: Dictionary = {}) -> String:
	var effect := get_effect(effect_id)
	if effect == null:
		return "Effect entry is not registered."
	return effect.get_preview_text(card_template, card_instance)


func execute_effect(effect_id: String, card_template: Dictionary, card_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var effect := get_effect(effect_id)
	if effect == null:
		return {
			"ok": false,
			"effect_id": effect_id,
			"message": "Effect entry is not registered.",
		}

	return effect.execute(card_template, card_instance, context)
