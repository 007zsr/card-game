extends Node

signal owned_cards_changed
signal character_stats_changed
signal items_changed

const ExternalStatLabels = preload("res://scripts/ui/external_stat_labels.gd")

const DEFAULT_CHARACTER_STATS := {
	"spirit_power": 12,
	"divine_sense": 8,
	"tenacity": 6,
}

const DEFAULT_BATTLE_PROFILE := {
	"display_name": "修士",
	"max_hp": 40,
}

const STARTING_CARD_LOADOUT := [
	{
		"template_id": "slash",
		"copies": 5,
	},
	{
		"template_id": "energy_shield",
		"copies": 5,
	},
]

const DEFAULT_BAG_CAPACITY := 18
const EQUIPMENT_SLOT_ORDER := [
	"head",
	"weapon",
	"offhand",
	"clothes",
	"shoes",
	"pants",
]

var base_character_stats: Dictionary = {}
var owned_card_instances: Array[Dictionary] = []
var next_card_instance_serial := 1
var owned_item_instances: Dictionary = {}
var next_item_instance_serial := 1
var bag_slot_instance_ids: Array[String] = []
var equipped_item_ids_by_slot: Dictionary = {}
var item_effect_cache_by_instance: Dictionary = {}
var external_container_definitions: Dictionary = {}
var external_container_slot_instance_ids: Dictionary = {}
var has_active_run := false


func start_new_game() -> void:
	_reset_runtime_state()
	_grant_starting_cards()
	if has_node("/root/ItemContainerService"):
		get_node("/root/ItemContainerService").initialize_default_containers_for_new_run()
	_emit_full_runtime_refresh()


func _reset_runtime_state() -> void:
	has_active_run = true
	base_character_stats = DEFAULT_CHARACTER_STATS.duplicate(true)
	owned_card_instances.clear()
	next_card_instance_serial = 1
	owned_item_instances.clear()
	next_item_instance_serial = 1
	bag_slot_instance_ids.clear()
	bag_slot_instance_ids.resize(DEFAULT_BAG_CAPACITY)
	for slot_index in range(DEFAULT_BAG_CAPACITY):
		bag_slot_instance_ids[slot_index] = ""
	equipped_item_ids_by_slot.clear()
	for slot_id in EQUIPMENT_SLOT_ORDER:
		equipped_item_ids_by_slot[slot_id] = ""
	item_effect_cache_by_instance.clear()
	external_container_definitions.clear()
	external_container_slot_instance_ids.clear()


func _emit_full_runtime_refresh() -> void:
	character_stats_changed.emit()
	owned_cards_changed.emit()
	items_changed.emit()


func _grant_starting_cards() -> void:
	for loadout_entry in STARTING_CARD_LOADOUT:
		var template_id := str(loadout_entry.get("template_id", loadout_entry.get("card_id", "")))
		var copies := int(loadout_entry.get("copies", 0))
		add_cards_by_template(template_id, copies, false)


func _create_card_instance(template_id: String, source_data: Dictionary = {}) -> Dictionary:
	var card_library: Node = get_node("/root/CardLibrary")
	if not card_library.has_template(template_id):
		return {}

	var normalized_source := _normalize_card_source(source_data)
	var card_instance := {
		"instance_id": "card_%04d" % next_card_instance_serial,
		"template_id": template_id,
		"card_id": template_id,
		"runtime_state": {},
		"grant_source_type": str(normalized_source.get("grant_source_type", "")),
		"grant_source_template_id": str(normalized_source.get("grant_source_template_id", "")),
		"grant_source_instance_id": str(normalized_source.get("grant_source_instance_id", "")),
		"grant_source_logic_id": str(normalized_source.get("grant_source_logic_id", "")),
		"grant_source_item_instance_id": str(normalized_source.get("grant_source_instance_id", "")),
		"grant_source_effect_id": str(normalized_source.get("grant_source_logic_id", "")),
		"grant_source_metadata": normalized_source.get("grant_source_metadata", {}).duplicate(true),
	}
	next_card_instance_serial += 1
	return card_instance


func _create_item_instance(template_id: String) -> Dictionary:
	var item_library: Node = get_node("/root/ItemLibrary")
	if not item_library.has_template(template_id):
		return {}

	var item_instance := {
		"instance_id": "item_%04d" % next_item_instance_serial,
		"template_id": template_id,
		"owner_id": "player",
		"location": {},
		"runtime_state": {},
	}
	next_item_instance_serial += 1
	return item_instance


func get_character_stats() -> Dictionary:
	var final_stats := base_character_stats.duplicate(true)
	for effect_state in item_effect_cache_by_instance.values():
		var stat_modifiers: Dictionary = effect_state.get("stat_modifiers", {})
		for stat_key in stat_modifiers.keys():
			final_stats[stat_key] = int(final_stats.get(stat_key, 0)) + int(stat_modifiers[stat_key])
	return final_stats


func build_battle_player_payload() -> Dictionary:
	return {
		"unit_id": "player",
		"display_name": str(DEFAULT_BATTLE_PROFILE.get("display_name", "主角")),
		"max_hp": int(DEFAULT_BATTLE_PROFILE.get("max_hp", 40)),
		"current_hp": int(DEFAULT_BATTLE_PROFILE.get("max_hp", 40)),
	}


func get_character_stat_rows() -> Array:
	return ExternalStatLabels.build_rows(get_character_stats())


func get_external_character_stat_label(stat_key: String) -> String:
	return ExternalStatLabels.get_label(stat_key)


func build_external_character_summary_text() -> String:
	return ExternalStatLabels.build_summary(get_character_stats())


func get_owned_card_instances() -> Array:
	var instances: Array = []
	for card_instance in owned_card_instances:
		instances.append(card_instance.duplicate(true))
	return instances


func get_owned_card_view_models(show_instance_id := false) -> Array:
	var view_models: Array = []
	var card_library: Node = get_node("/root/CardLibrary")

	for card_instance in owned_card_instances:
		var view_model: Dictionary = card_library.build_card_view_model(card_instance, show_instance_id)
		if view_model.is_empty():
			continue
		view_models.append(view_model)

	return view_models


func add_card_by_template(template_id: String, emit_change := true, source_data: Dictionary = {}) -> Dictionary:
	var normalized_source := _normalize_card_source(source_data)
	var card_instance := _create_card_instance(template_id, normalized_source)
	if card_instance.is_empty():
		return {}

	owned_card_instances.append(card_instance)
	if emit_change:
		owned_cards_changed.emit()
	return card_instance.duplicate(true)


func add_cards_by_template(template_id: String, copies: int, emit_change := true, source_data: Dictionary = {}) -> Array:
	var added_instances: Array = []
	for _copy_index in range(max(copies, 0)):
		var card_instance: Dictionary = add_card_by_template(template_id, false, source_data)
		if not card_instance.is_empty():
			added_instances.append(card_instance)

	if emit_change and not added_instances.is_empty():
		owned_cards_changed.emit()

	return added_instances


func grant_cards_from_source(template_id: String, copies: int, source_data: Dictionary, emit_change := true) -> Array:
	var normalized_source := _normalize_card_source(source_data)
	if normalized_source.is_empty():
		return []
	return add_cards_by_template(template_id, copies, emit_change, normalized_source)


func remove_card_instance(instance_id: String, emit_change := true) -> Dictionary:
	var instance_index := _find_card_instance_index(instance_id)
	if instance_index == -1:
		return {}

	var removed_instance: Dictionary = owned_card_instances[instance_index].duplicate(true)
	owned_card_instances.remove_at(instance_index)
	if emit_change:
		owned_cards_changed.emit()
	return removed_instance


func remove_first_card_by_template(template_id: String, emit_change := true) -> Dictionary:
	for instance_index in range(owned_card_instances.size()):
		var card_instance: Dictionary = owned_card_instances[instance_index]
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) != template_id:
			continue

		var removed_instance: Dictionary = card_instance.duplicate(true)
		owned_card_instances.remove_at(instance_index)
		if emit_change:
			owned_cards_changed.emit()
		return removed_instance

	return {}


func remove_cards_by_source(source_data: Dictionary, emit_change := true, template_id := "") -> Array:
	return revoke_cards_from_source(source_data, template_id, -1, emit_change)


func revoke_cards_from_source(source_data: Dictionary, template_id := "", amount := -1, emit_change := true) -> Array:
	var normalized_source := _normalize_card_source(source_data)
	if normalized_source.is_empty():
		return []

	var removed_instances: Array = []
	for instance_index in range(owned_card_instances.size() - 1, -1, -1):
		if amount >= 0 and removed_instances.size() >= amount:
			break
		var card_instance: Dictionary = owned_card_instances[instance_index]
		if not _matches_card_source(card_instance, normalized_source):
			continue
		if not template_id.is_empty() and str(card_instance.get("template_id", card_instance.get("card_id", ""))) != template_id:
			continue

		removed_instances.append(card_instance.duplicate(true))
		owned_card_instances.remove_at(instance_index)

	if emit_change and not removed_instances.is_empty():
		owned_cards_changed.emit()

	return removed_instances


func sync_card_grants_for_source_type(source_type: String, desired_grants: Array, emit_change := true) -> Dictionary:
	var desired_by_key: Dictionary = {}
	for grant_entry in desired_grants:
		if not (grant_entry is Dictionary):
			continue
		var template_id := str(grant_entry.get("template_id", ""))
		var amount: int = maxi(int(grant_entry.get("amount", 0)), 0)
		var source_data: Dictionary = _normalize_card_source(grant_entry.get("source", grant_entry.get("source_data", {})))
		if template_id.is_empty() or amount <= 0 or source_data.is_empty():
			continue
		if str(source_data.get("grant_source_type", "")) != source_type:
			continue
		var grant_key := _build_card_grant_key(template_id, source_data)
		if not desired_by_key.has(grant_key):
			desired_by_key[grant_key] = {
				"template_id": template_id,
				"amount": 0,
				"source": source_data,
			}
		desired_by_key[grant_key]["amount"] = int(desired_by_key[grant_key].get("amount", 0)) + amount

	var current_instances_by_key: Dictionary = {}
	for card_instance in owned_card_instances:
		var card_source: Dictionary = _normalize_card_source(card_instance)
		if str(card_source.get("grant_source_type", "")) != source_type:
			continue
		var template_id := str(card_instance.get("template_id", card_instance.get("card_id", "")))
		var grant_key := _build_card_grant_key(template_id, card_source)
		if not current_instances_by_key.has(grant_key):
			current_instances_by_key[grant_key] = []
		current_instances_by_key[grant_key].append(card_instance.duplicate(true))

	var added_instances: Array = []
	var removed_instances: Array = []
	var all_keys: Array = current_instances_by_key.keys()
	for desired_key in desired_by_key.keys():
		if not all_keys.has(desired_key):
			all_keys.append(desired_key)

	for grant_key in all_keys:
		var desired_entry: Dictionary = desired_by_key.get(grant_key, {})
		var current_instances: Array = current_instances_by_key.get(grant_key, [])
		var desired_count := int(desired_entry.get("amount", 0))
		var current_count := current_instances.size()

		if current_count > desired_count:
			for remove_index in range(desired_count, current_count):
				var removed_instance: Dictionary = remove_card_instance(
					str(current_instances[remove_index].get("instance_id", "")),
					false
				)
				if not removed_instance.is_empty():
					removed_instances.append(removed_instance)

		if current_count < desired_count:
			var missing_count := desired_count - current_count
			var new_instances: Array = add_cards_by_template(
				str(desired_entry.get("template_id", "")),
				missing_count,
				false,
				desired_entry.get("source", {})
			)
			for card_instance in new_instances:
				added_instances.append(card_instance)

	if emit_change and (not added_instances.is_empty() or not removed_instances.is_empty()):
		owned_cards_changed.emit()

	return {
		"added_instances": added_instances,
		"removed_instances": removed_instances,
	}


func replace_card_instance(instance_id: String, new_template_id: String, emit_change := true) -> Dictionary:
	var card_library: Node = get_node("/root/CardLibrary")
	if not card_library.has_template(new_template_id):
		return {}

	var instance_index := _find_card_instance_index(instance_id)
	if instance_index == -1:
		return {}

	var updated_instance: Dictionary = owned_card_instances[instance_index].duplicate(true)
	updated_instance["template_id"] = new_template_id
	updated_instance["card_id"] = new_template_id
	owned_card_instances[instance_index] = updated_instance
	if emit_change:
		owned_cards_changed.emit()
	return updated_instance.duplicate(true)


func get_card_instance(instance_id: String) -> Dictionary:
	var instance_index := _find_card_instance_index(instance_id)
	if instance_index == -1:
		return {}
	return owned_card_instances[instance_index].duplicate(true)


func get_first_card_by_source(template_id: String, source_data: Dictionary) -> Dictionary:
	var normalized_source := _normalize_card_source(source_data)
	for card_instance in owned_card_instances:
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) != template_id:
			continue
		if _matches_card_source(card_instance, normalized_source):
			return card_instance.duplicate(true)
	return {}


func get_card_count_by_template(template_id: String) -> int:
	var count := 0
	for card_instance in owned_card_instances:
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) == template_id:
			count += 1
	return count


func get_card_count_by_source(template_id: String, source_data: Dictionary) -> int:
	var normalized_source := _normalize_card_source(source_data)
	var count := 0
	for card_instance in owned_card_instances:
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) != template_id:
			continue
		if _matches_card_source(card_instance, normalized_source):
			count += 1
	return count


func add_item_instance_to_bag(template_id: String, preferred_bag_slot := -1, emit_change := true) -> Dictionary:
	var item_instance := _create_item_instance(template_id)
	if item_instance.is_empty():
		return {}

	var target_slot_index := preferred_bag_slot
	if not _is_valid_bag_slot(target_slot_index) or not get_bag_slot_instance_id(target_slot_index).is_empty():
		target_slot_index = get_first_empty_bag_slot_index()

	if target_slot_index == -1:
		return {}

	item_instance["location"] = {
		"container": "bag",
		"slot_index": target_slot_index,
	}
	owned_item_instances[item_instance.get("instance_id", "")] = item_instance.duplicate(true)
	bag_slot_instance_ids[target_slot_index] = str(item_instance.get("instance_id", ""))
	if emit_change:
		commit_item_runtime_changes(false)
	return item_instance.duplicate(true)


func add_item_instance_to_external_container(
	template_id: String,
	container_id: String,
	preferred_slot := -1,
	emit_change := true
) -> Dictionary:
	if not has_external_container(container_id):
		return {}

	var item_instance := _create_item_instance(template_id)
	if item_instance.is_empty():
		return {}

	var target_slot_index := preferred_slot
	if not _is_valid_external_container_slot(container_id, target_slot_index) \
		or not get_external_container_slot_instance_id(container_id, target_slot_index).is_empty():
		target_slot_index = get_first_empty_external_container_slot_index(container_id)

	if target_slot_index == -1:
		return {}

	item_instance["location"] = {
		"container": "external",
		"container_id": container_id,
		"slot_index": target_slot_index,
	}
	owned_item_instances[item_instance.get("instance_id", "")] = item_instance.duplicate(true)
	set_external_container_slot_instance_id(container_id, target_slot_index, str(item_instance.get("instance_id", "")))
	if emit_change:
		commit_item_runtime_changes(false)
	return item_instance.duplicate(true)


func has_item_instance(instance_id: String) -> bool:
	return owned_item_instances.has(instance_id)


func get_item_instance(instance_id: String) -> Dictionary:
	if not has_item_instance(instance_id):
		return {}
	return owned_item_instances[instance_id].duplicate(true)


func get_owned_item_instances() -> Array:
	var instances: Array = []
	for item_instance in owned_item_instances.values():
		instances.append(item_instance.duplicate(true))
	return instances


func set_item_instance(item_instance: Dictionary) -> void:
	var instance_id := str(item_instance.get("instance_id", ""))
	if instance_id.is_empty():
		return
	owned_item_instances[instance_id] = item_instance.duplicate(true)


func remove_item_instance(instance_id: String, emit_change := true) -> Dictionary:
	if not has_item_instance(instance_id):
		return {}

	var item_instance: Dictionary = owned_item_instances[instance_id].duplicate(true)
	var location: Dictionary = item_instance.get("location", {})
	match str(location.get("container", "")):
		"bag":
			set_bag_slot_instance_id(int(location.get("slot_index", -1)), "")
		"equipment":
			set_equipped_slot_instance_id(str(location.get("slot_id", "")), "")
		"external":
			set_external_container_slot_instance_id(
				str(location.get("container_id", "")),
				int(location.get("slot_index", -1)),
				""
			)

	clear_item_effect_state(instance_id)
	owned_item_instances.erase(instance_id)
	if emit_change:
		commit_item_runtime_changes(true)
	return item_instance


func get_bag_capacity() -> int:
	return bag_slot_instance_ids.size()


func get_bag_slot_instance_id(slot_index: int) -> String:
	if not _is_valid_bag_slot(slot_index):
		return ""
	return bag_slot_instance_ids[slot_index]


func set_bag_slot_instance_id(slot_index: int, instance_id: String) -> void:
	if not _is_valid_bag_slot(slot_index):
		return
	bag_slot_instance_ids[slot_index] = instance_id


func get_equipped_slot_instance_id(slot_id: String) -> String:
	return str(equipped_item_ids_by_slot.get(slot_id, ""))


func set_equipped_slot_instance_id(slot_id: String, instance_id: String) -> void:
	if not equipped_item_ids_by_slot.has(slot_id):
		return
	equipped_item_ids_by_slot[slot_id] = instance_id


func get_equipped_slot_ids() -> Array:
	return EQUIPMENT_SLOT_ORDER.duplicate()


func define_external_container(container_id: String, slot_count: int, metadata: Dictionary = {}) -> void:
	if container_id.is_empty():
		return
	var container_slots: Array[String] = []
	container_slots.resize(max(slot_count, 0))
	for slot_index in range(container_slots.size()):
		container_slots[slot_index] = ""
	external_container_definitions[container_id] = {
		"container_id": container_id,
		"slot_count": container_slots.size(),
		"display_name": str(metadata.get("display_name", container_id)),
		"description": str(metadata.get("description", "")),
		"metadata": metadata.duplicate(true),
	}
	external_container_slot_instance_ids[container_id] = container_slots


func has_external_container(container_id: String) -> bool:
	return external_container_slot_instance_ids.has(container_id)


func get_external_container_definition(container_id: String) -> Dictionary:
	if not has_external_container(container_id):
		return {}
	return external_container_definitions.get(container_id, {}).duplicate(true)


func get_external_container_ids() -> Array:
	return external_container_slot_instance_ids.keys()


func get_external_container_slot_instance_id(container_id: String, slot_index: int) -> String:
	if not _is_valid_external_container_slot(container_id, slot_index):
		return ""
	var slot_instance_ids: Array = external_container_slot_instance_ids.get(container_id, [])
	return str(slot_instance_ids[slot_index])


func set_external_container_slot_instance_id(container_id: String, slot_index: int, instance_id: String) -> void:
	if not _is_valid_external_container_slot(container_id, slot_index):
		return
	var slot_instance_ids: Array = external_container_slot_instance_ids.get(container_id, [])
	slot_instance_ids[slot_index] = instance_id
	external_container_slot_instance_ids[container_id] = slot_instance_ids


func get_external_container_slot_count(container_id: String) -> int:
	return int(get_external_container_definition(container_id).get("slot_count", 0))


func get_first_empty_external_container_slot_index(container_id: String, excluded_slots: Array = []) -> int:
	var slot_count := get_external_container_slot_count(container_id)
	for slot_index in range(slot_count):
		if excluded_slots.has(slot_index):
			continue
		if get_external_container_slot_instance_id(container_id, slot_index).is_empty():
			return slot_index
	return -1


func remove_external_container(container_id: String, emit_change := true, destroy_items := false) -> Dictionary:
	if not has_external_container(container_id):
		return {}

	var removed_instance_ids: Array = []
	var slot_instance_ids: Array = external_container_slot_instance_ids.get(container_id, []).duplicate()
	for instance_id_variant in slot_instance_ids:
		var instance_id := str(instance_id_variant)
		if instance_id.is_empty():
			continue
		if not destroy_items:
			return {}
		remove_item_instance(instance_id, false)
		removed_instance_ids.append(instance_id)

	var removed_definition: Dictionary = external_container_definitions.get(container_id, {}).duplicate(true)
	external_container_definitions.erase(container_id)
	external_container_slot_instance_ids.erase(container_id)
	if emit_change:
		commit_item_runtime_changes(false)
	return {
		"container_id": container_id,
		"definition": removed_definition,
		"removed_instance_ids": removed_instance_ids,
	}


func set_item_effect_state(instance_id: String, effect_state: Dictionary) -> void:
	if effect_state.is_empty():
		item_effect_cache_by_instance.erase(instance_id)
		return
	item_effect_cache_by_instance[instance_id] = effect_state.duplicate(true)


func clear_item_effect_state(instance_id: String) -> void:
	item_effect_cache_by_instance.erase(instance_id)


func get_first_empty_bag_slot_index(excluded_slots: Array = []) -> int:
	for slot_index in range(bag_slot_instance_ids.size()):
		if excluded_slots.has(slot_index):
			continue
		if bag_slot_instance_ids[slot_index].is_empty():
			return slot_index
	return -1


func commit_item_runtime_changes(emit_stats := true) -> void:
	items_changed.emit()
	if emit_stats:
		character_stats_changed.emit()


func get_item_effect_state(instance_id: String) -> Dictionary:
	return item_effect_cache_by_instance.get(instance_id, {}).duplicate(true)


func _find_card_instance_index(instance_id: String) -> int:
	for instance_index in range(owned_card_instances.size()):
		if str(owned_card_instances[instance_index].get("instance_id", "")) == instance_id:
			return instance_index
	return -1


func _normalize_card_source(source_data: Dictionary) -> Dictionary:
	if source_data.is_empty():
		return {}
	var source_type := str(source_data.get("grant_source_type", source_data.get("source_type", "")))
	if source_type == "equipment_grant":
		source_type = "equipment"
	var source_template_id := str(
		source_data.get("grant_source_template_id", source_data.get("source_template_id", ""))
	)
	var source_instance_id := str(
		source_data.get(
			"grant_source_instance_id",
			source_data.get("source_instance_id", source_data.get("grant_source_item_instance_id", ""))
		)
	)
	var source_logic_id := str(
		source_data.get(
			"grant_source_logic_id",
			source_data.get("source_logic_id", source_data.get("grant_source_effect_id", ""))
		)
	)
	if source_type.is_empty() and source_template_id.is_empty() and source_instance_id.is_empty() and source_logic_id.is_empty():
		return {}
	return {
		"grant_source_type": source_type,
		"grant_source_template_id": source_template_id,
		"grant_source_instance_id": source_instance_id,
		"grant_source_logic_id": source_logic_id,
		"grant_source_item_instance_id": source_instance_id,
		"grant_source_effect_id": source_logic_id,
		"grant_source_metadata": source_data.get("grant_source_metadata", {}).duplicate(true),
	}


func _matches_card_source(card_instance: Dictionary, source_data: Dictionary) -> bool:
	if source_data.is_empty():
		return false
	return str(card_instance.get("grant_source_type", "")) == str(source_data.get("grant_source_type", "")) \
		and str(card_instance.get("grant_source_template_id", "")) == str(source_data.get("grant_source_template_id", "")) \
		and str(card_instance.get("grant_source_instance_id", card_instance.get("grant_source_item_instance_id", ""))) == str(source_data.get("grant_source_instance_id", source_data.get("grant_source_item_instance_id", ""))) \
		and str(card_instance.get("grant_source_logic_id", card_instance.get("grant_source_effect_id", ""))) == str(source_data.get("grant_source_logic_id", source_data.get("grant_source_effect_id", "")))


func _build_card_grant_key(template_id: String, source_data: Dictionary) -> String:
	var normalized_source := _normalize_card_source(source_data)
	return "%s|%s|%s|%s|%s" % [
		template_id,
		str(normalized_source.get("grant_source_type", "")),
		str(normalized_source.get("grant_source_template_id", "")),
		str(normalized_source.get("grant_source_instance_id", "")),
		str(normalized_source.get("grant_source_logic_id", "")),
	]




func _is_valid_bag_slot(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < bag_slot_instance_ids.size()


func _is_valid_external_container_slot(container_id: String, slot_index: int) -> bool:
	return has_external_container(container_id) and slot_index >= 0 and slot_index < get_external_container_slot_count(container_id)
