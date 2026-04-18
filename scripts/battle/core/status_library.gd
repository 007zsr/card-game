extends RefCounted

const PoisonStatus = preload("res://scripts/battle/core/modifiers/poison_status.gd")
const ChaoshiStatus = preload("res://scripts/battle/core/modifiers/chaoshi_status.gd")
const StrengthStatus = preload("res://scripts/battle/core/modifiers/strength_status.gd")
const NextTurnBlockStatus = preload("res://scripts/battle/core/modifiers/next_turn_block_status.gd")
const NextTurnDrawStatus = preload("res://scripts/battle/core/modifiers/next_turn_draw_status.gd")
const NextTurnHealOnceStatus = preload("res://scripts/battle/core/modifiers/next_turn_heal_once_status.gd")
const NarrativeForceStatus = preload("res://scripts/battle/core/modifiers/narrative_force_status.gd")
const SpiritAbundanceStatus = preload("res://scripts/battle/core/modifiers/spirit_abundance_status.gd")

var _templates_by_id: Dictionary = {}
var _aliases_by_id: Dictionary = {}


func _init() -> void:
	_templates_by_id = {
		"poison": PoisonStatus.new(),
		"chaoshi": ChaoshiStatus.new(),
		"strength": StrengthStatus.new(),
		"next_turn_block": NextTurnBlockStatus.new(),
		"next_turn_draw": NextTurnDrawStatus.new(),
		"next_turn_heal_once": NextTurnHealOnceStatus.new(),
		"narrative_force": NarrativeForceStatus.new(),
		"spirit_abundance": SpiritAbundanceStatus.new(),
	}
	_aliases_by_id = {
		"poison_demo": "poison",
		"strength_demo": "strength",
		"next_turn_block_once": "next_turn_block",
		"next_turn_draw_once": "next_turn_draw",
	}


func has_template(template_id: String) -> bool:
	return _templates_by_id.has(get_canonical_id(template_id))


func get_template(template_id: String) -> RefCounted:
	return _templates_by_id.get(get_canonical_id(template_id), null)


func get_canonical_id(template_id: String) -> String:
	if _templates_by_id.has(template_id):
		return template_id
	return str(_aliases_by_id.get(template_id, ""))


func get_template_ids() -> Array:
	return _templates_by_id.keys().duplicate()
