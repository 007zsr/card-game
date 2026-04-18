extends RefCounted


func get_effect_id() -> String:
	return "grant_card_on_equip"


func evaluate(effect_entry: Dictionary, item_template: Dictionary, item_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var amount: int = max(int(effect_entry.get("amount", 1)), 0)
	var card_template_id: String = str(effect_entry.get("target_card_template_id", ""))
	var effect_instance_id: String = str(effect_entry.get("effect_instance_id", effect_entry.get("effect_id", "")))
	if card_template_id.is_empty() or effect_instance_id.is_empty() or amount <= 0:
		return {
			"desired_card_grants": [],
			"label": "",
		}

	return {
		"desired_card_grants": [
			{
				"template_id": card_template_id,
				"amount": amount,
				"source": _build_source_data(item_template, item_instance, effect_instance_id, context),
			},
		],
		"label": str(effect_entry.get("label", "装备时加入 %s x%s" % [card_template_id, amount])),
	}


func apply(effect_entry: Dictionary, _item_template: Dictionary, item_instance: Dictionary, context: Dictionary = {}) -> Dictionary:
	var amount: int = max(int(effect_entry.get("amount", 1)), 0)
	var card_template_id: String = str(effect_entry.get("target_card_template_id", ""))
	var effect_instance_id: String = str(effect_entry.get("effect_instance_id", effect_entry.get("effect_id", "")))
	var preview_only: bool = bool(context.get("preview_only", false))
	if card_template_id.is_empty() or effect_instance_id.is_empty() or amount <= 0:
		return {
			"granted_card_instance_ids": [],
			"label": "",
		}

	var label: String = str(effect_entry.get("label", "装备时加入 %s x%s" % [card_template_id, amount]))
	if preview_only:
		return {
			"granted_card_instance_ids": [],
			"label": label,
		}

	var source_data: Dictionary = _build_source_data(_item_template, item_instance, effect_instance_id, context)
	var player_runtime: Node = Engine.get_main_loop().root.get_node("PlayerRuntime")
	var existing_count: int = player_runtime.get_card_count_by_source(card_template_id, source_data)
	var missing_count: int = max(amount - existing_count, 0)
	var granted_instances: Array = []
	if missing_count > 0:
		granted_instances = player_runtime.grant_cards_from_source(card_template_id, missing_count, source_data, true)
	var granted_instance_ids: Array = []
	for granted_instance in granted_instances:
		granted_instance_ids.append(str(granted_instance.get("instance_id", "")))

	return {
		"granted_card_instance_ids": granted_instance_ids,
		"label": label,
	}


func remove(effect_entry: Dictionary, _item_template: Dictionary, item_instance: Dictionary, _context: Dictionary = {}) -> Dictionary:
	var card_template_id: String = str(effect_entry.get("target_card_template_id", ""))
	var effect_instance_id: String = str(effect_entry.get("effect_instance_id", effect_entry.get("effect_id", "")))
	if card_template_id.is_empty() or effect_instance_id.is_empty():
		return {
			"removed_card_instance_ids": [],
		}

	var player_runtime: Node = Engine.get_main_loop().root.get_node("PlayerRuntime")
	var removed_instances: Array = player_runtime.revoke_cards_from_source(
		_build_source_data(_item_template, item_instance, effect_instance_id, _context),
		card_template_id,
		-1,
		true
	)
	var removed_instance_ids: Array = []
	for removed_instance in removed_instances:
		removed_instance_ids.append(str(removed_instance.get("instance_id", "")))

	return {
		"removed_card_instance_ids": removed_instance_ids,
}


func _build_source_data(
	item_template: Dictionary,
	item_instance: Dictionary,
	effect_instance_id: String,
	context: Dictionary = {}
) -> Dictionary:
	return {
		"grant_source_type": "equipment",
		"grant_source_template_id": str(item_template.get("template_id", item_instance.get("template_id", ""))),
		"grant_source_instance_id": str(item_instance.get("instance_id", "")),
		"grant_source_logic_id": effect_instance_id,
		"grant_source_metadata": {
			"item_template_id": str(item_instance.get("template_id", "")),
			"effect_id": effect_instance_id,
			"slot_id": str(context.get("slot_id", "")),
		},
	}
