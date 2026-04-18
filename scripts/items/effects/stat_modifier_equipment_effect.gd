extends RefCounted

const ExternalStatLabels = preload("res://scripts/ui/external_stat_labels.gd")


func get_effect_id() -> String:
	return "stat_modifier"


func evaluate(effect_entry: Dictionary, _item_template: Dictionary, _item_instance: Dictionary, _context: Dictionary = {}) -> Dictionary:
	var stat_key := str(effect_entry.get("stat", ""))
	var modifier_value := int(effect_entry.get("value", 0))
	if stat_key.is_empty() or modifier_value == 0:
		return {
			"stat_modifiers": {},
			"label": "",
		}

	var label := ExternalStatLabels.format_modifier(stat_key, modifier_value)
	if label.is_empty():
		label = str(effect_entry.get("label", "%s %+d" % [stat_key, modifier_value]))
	return {
		"stat_modifiers": {
			stat_key: modifier_value,
		},
		"label": label,
	}
