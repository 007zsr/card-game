extends "res://scripts/cards/effects/base_card_effect.gd"

const StatusLibrary = preload("res://scripts/battle/core/status_library.gd")

var _status_library := StatusLibrary.new()


func get_effect_id() -> String:
	return "apply_status_effect"


func get_display_name() -> String:
	return "Apply Status"


func get_preview_text(card_template: Dictionary, _card_instance: Dictionary = {}) -> String:
	var base_values: Dictionary = card_template.get("base_values", {})
	var status_id := str(base_values.get("status_id", ""))
	var stacks := int(base_values.get("status_stacks", 0))
	var definition: RefCounted = _status_library.get_template(status_id)
	var display_name := status_id
	if definition != null:
		display_name = definition.get_display_name()
	var target_text := "目标"
	if str(card_template.get("target_type", "")) == "self":
		target_text = "自身"
	return "令%s获得 %s %s 层。" % [target_text, display_name, stacks]


func build_actions(card_template: Dictionary, _card_instance: Dictionary, _context: Dictionary = {}) -> Array:
	var base_values: Dictionary = card_template.get("base_values", {})
	var status_id := str(base_values.get("status_id", ""))
	var stacks := int(base_values.get("status_stacks", 0))
	if status_id.is_empty() or stacks <= 0:
		return []

	return [
		{
			"action": "apply_status",
			"target": "self" if str(card_template.get("target_type", "")) == "self" else "target",
			"status_id": status_id,
			"stacks": stacks,
		},
	]

