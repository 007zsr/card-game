extends Node

const EQUIPMENT_SLOT_ORDER := [
	"head",
	"weapon",
	"offhand",
	"clothes",
	"shoes",
	"pants",
]

const EQUIPMENT_SLOT_DEFINITIONS := {
	"head": {
		"slot_id": "head",
		"display_name": "头盔",
	},
	"weapon": {
		"slot_id": "weapon",
		"display_name": "武器",
	},
	"offhand": {
		"slot_id": "offhand",
		"display_name": "副手",
	},
	"clothes": {
		"slot_id": "clothes",
		"display_name": "衣服",
	},
	"shoes": {
		"slot_id": "shoes",
		"display_name": "鞋子",
	},
	"pants": {
		"slot_id": "pants",
		"display_name": "裤子",
	},
}


func get_equipment_slot_order() -> Array:
	return EQUIPMENT_SLOT_ORDER.duplicate()


func get_slot_definition(slot_id: String) -> Dictionary:
	if not EQUIPMENT_SLOT_DEFINITIONS.has(slot_id):
		return {}
	return EQUIPMENT_SLOT_DEFINITIONS[slot_id].duplicate(true)


func get_slot_definitions() -> Array:
	var definitions: Array = []
	for slot_id in EQUIPMENT_SLOT_ORDER:
		definitions.append(get_slot_definition(slot_id))
	return definitions


func add_item_to_bag(template_id: String, preferred_slot_index := -1) -> Dictionary:
	var item_instance: Dictionary = get_node("/root/PlayerRuntime").add_item_instance_to_bag(template_id, preferred_slot_index, false)
	if item_instance.is_empty():
		return _fail("背包已满或模板不存在。")

	get_node("/root/PlayerRuntime").commit_item_runtime_changes(false)
	return _success("已将物品放入背包。", {
		"instance_id": str(item_instance.get("instance_id", "")),
	})


func auto_equip_item(instance_id: String) -> Dictionary:
	var item_template: Dictionary = _get_item_template_for_instance(instance_id)
	if item_template.is_empty():
		return _fail("未找到该物品实例。")

	var allowed_slots: Array = item_template.get("allowed_slots", [])
	if allowed_slots.is_empty():
		return _fail("该物品不可装备。")

	return try_equip_item(instance_id, str(allowed_slots[0]), {})


func try_equip_item(instance_id: String, target_slot_id := "", options: Dictionary = {}) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	var item_template: Dictionary = _get_item_template_for_instance(instance_id)
	if item_template.is_empty():
		return _fail("未找到对应物品模板。")
	if str(item_template.get("item_type", "")) != "equipment":
		return _fail("该物品不可装备。")

	var resolved_slot_id := _resolve_target_slot(item_template, target_slot_id)
	if resolved_slot_id.is_empty():
		return _fail("未找到可用的装备槽。")

	var allowed_slots: Array = item_template.get("allowed_slots", [])
	if not allowed_slots.has(resolved_slot_id):
		return _fail("该物品不能装备到这个槽位。")

	var location: Dictionary = item_instance.get("location", {})
	if str(location.get("container", "")) != "bag":
		return _fail("只有背包中的物品才能直接装备。")

	var source_bag_slot := int(location.get("slot_index", -1))
	if source_bag_slot < 0 or source_bag_slot >= player_runtime.get_bag_capacity():
		return _fail("该物品当前不在有效背包格中。")

	var occupied_instance_id: String = player_runtime.get_equipped_slot_instance_id(resolved_slot_id)
	if occupied_instance_id.is_empty():
		player_runtime.set_bag_slot_instance_id(source_bag_slot, "")
		item_instance["location"] = {
			"container": "equipment",
			"slot_id": resolved_slot_id,
		}
		player_runtime.set_item_instance(item_instance)
		player_runtime.set_equipped_slot_instance_id(resolved_slot_id, instance_id)
		_sync_equipped_state()
		player_runtime.commit_item_runtime_changes(true)
		return _success("装备成功。", {
			"equipped_slot_id": resolved_slot_id,
		})

	var occupied_instance: Dictionary = player_runtime.get_item_instance(occupied_instance_id)
	if occupied_instance.is_empty():
		return _fail("目标槽位状态异常。")

	player_runtime.set_bag_slot_instance_id(source_bag_slot, occupied_instance_id)
	occupied_instance["location"] = {
		"container": "bag",
		"slot_index": source_bag_slot,
	}
	player_runtime.set_item_instance(occupied_instance)

	item_instance["location"] = {
		"container": "equipment",
		"slot_id": resolved_slot_id,
	}
	player_runtime.set_item_instance(item_instance)
	player_runtime.set_equipped_slot_instance_id(resolved_slot_id, instance_id)
	_sync_equipped_state()
	player_runtime.commit_item_runtime_changes(true)
	return _success("装备替换成功。", {
		"equipped_slot_id": resolved_slot_id,
		"returned_instance_id": occupied_instance_id,
	})


func try_unequip(slot_id: String, target_bag_slot := -1) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var equipped_instance_id: String = player_runtime.get_equipped_slot_instance_id(slot_id)
	if equipped_instance_id.is_empty():
		return _fail("该槽位当前没有装备。")

	return try_move_item_to_bag(equipped_instance_id, target_bag_slot)


func try_move_item_to_bag(instance_id: String, target_bag_slot := -1) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	var location: Dictionary = item_instance.get("location", {})
	var container := str(location.get("container", ""))
	match container:
		"bag":
			return _move_bag_item(instance_id, target_bag_slot)
		"equipment":
			return _move_equipped_item_to_bag(instance_id, target_bag_slot)
		_:
			return _fail("未知的物品位置。")


func destroy_item_instance(instance_id: String) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	player_runtime.remove_item_instance(instance_id, false)
	_sync_equipped_state()
	player_runtime.commit_item_runtime_changes(true)
	return _success("物品已销毁。")


func set_item_effects_enabled(instance_id: String, enabled: bool) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	var runtime_state: Dictionary = item_instance.get("runtime_state", {}).duplicate(true)
	runtime_state["effects_disabled"] = not enabled
	item_instance["runtime_state"] = runtime_state
	player_runtime.set_item_instance(item_instance)
	_sync_equipped_state()
	player_runtime.commit_item_runtime_changes(true)
	return _success("装备效果状态已更新。")


func sync_equipment_effects() -> void:
	_sync_equipped_state()


func can_equip_item_to_slot(instance_id: String, slot_id: String) -> bool:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return false

	var location: Dictionary = item_instance.get("location", {})
	if str(location.get("container", "")) != "bag":
		return false

	var item_template: Dictionary = _get_item_template_for_instance(instance_id)
	if item_template.is_empty():
		return false

	return item_template.get("allowed_slots", []).has(slot_id)


func can_move_item_to_bag_slot(instance_id: String, target_bag_slot: int) -> bool:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not _is_valid_bag_slot(target_bag_slot):
		return false

	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return false

	var location: Dictionary = item_instance.get("location", {})
	var target_occupant_id: String = player_runtime.get_bag_slot_instance_id(target_bag_slot)
	if str(location.get("container", "")) == "bag":
		return true

	if str(location.get("container", "")) != "equipment":
		return false

	if target_occupant_id.is_empty():
		return true

	var source_slot_id := str(location.get("slot_id", ""))
	var occupant_template: Dictionary = _get_item_template_for_instance(target_occupant_id)
	return occupant_template.get("allowed_slots", []).has(source_slot_id)


func get_bag_slot_view_models() -> Array:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_library: Node = get_node("/root/ItemLibrary")
	var slots: Array = []

	for slot_index in range(player_runtime.get_bag_capacity()):
		var instance_id: String = player_runtime.get_bag_slot_instance_id(slot_index)
		var view_model: Dictionary = {}
		if not instance_id.is_empty():
			view_model = item_library.build_item_view_model(player_runtime.get_item_instance(instance_id))

		slots.append({
			"slot_index": slot_index,
			"instance_id": instance_id,
			"item_view_model": view_model,
		})

	return slots


func get_equipped_slot_view_models() -> Array:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_library: Node = get_node("/root/ItemLibrary")
	var slots: Array = []

	for slot_id in EQUIPMENT_SLOT_ORDER:
		var instance_id: String = player_runtime.get_equipped_slot_instance_id(slot_id)
		var view_model: Dictionary = {}
		if not instance_id.is_empty():
			view_model = item_library.build_item_view_model(player_runtime.get_item_instance(instance_id))

		slots.append({
			"slot_id": slot_id,
			"instance_id": instance_id,
			"item_view_model": view_model,
			"slot_definition": get_slot_definition(slot_id),
		})

	return slots


func _move_bag_item(instance_id: String, target_bag_slot: int) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not _is_valid_bag_slot(target_bag_slot):
		return _fail("目标背包格无效。")

	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	var location: Dictionary = item_instance.get("location", {})
	var source_bag_slot := int(location.get("slot_index", -1))
	if source_bag_slot == -1:
		return _fail("该物品不在背包中。")
	if source_bag_slot == target_bag_slot:
		return _success("物品已在该背包格。", {}, false)

	var target_occupant_id: String = player_runtime.get_bag_slot_instance_id(target_bag_slot)
	player_runtime.set_bag_slot_instance_id(source_bag_slot, target_occupant_id)
	player_runtime.set_bag_slot_instance_id(target_bag_slot, instance_id)

	item_instance["location"] = {
		"container": "bag",
		"slot_index": target_bag_slot,
	}
	player_runtime.set_item_instance(item_instance)

	if not target_occupant_id.is_empty():
		var target_occupant: Dictionary = player_runtime.get_item_instance(target_occupant_id)
		target_occupant["location"] = {
			"container": "bag",
			"slot_index": source_bag_slot,
		}
		player_runtime.set_item_instance(target_occupant)

	player_runtime.commit_item_runtime_changes(false)
	return _success("背包位置已更新。")


func _move_equipped_item_to_bag(instance_id: String, target_bag_slot: int) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	var location: Dictionary = item_instance.get("location", {})
	var source_slot_id := str(location.get("slot_id", ""))
	if source_slot_id.is_empty():
		return _fail("该物品当前不在装备栏。")

	var resolved_bag_slot := target_bag_slot
	if resolved_bag_slot == -1:
		resolved_bag_slot = player_runtime.get_first_empty_bag_slot_index()
	if not _is_valid_bag_slot(resolved_bag_slot):
		return _fail("没有可用的背包格。")

	var target_occupant_id: String = player_runtime.get_bag_slot_instance_id(resolved_bag_slot)
	if target_occupant_id.is_empty():
		player_runtime.set_equipped_slot_instance_id(source_slot_id, "")
		player_runtime.set_bag_slot_instance_id(resolved_bag_slot, instance_id)
		item_instance["location"] = {
			"container": "bag",
			"slot_index": resolved_bag_slot,
		}
		player_runtime.set_item_instance(item_instance)
		_sync_equipped_state()
		player_runtime.commit_item_runtime_changes(true)
		return _success("卸下成功。", {
			"bag_slot_index": resolved_bag_slot,
		})

	var target_template: Dictionary = _get_item_template_for_instance(target_occupant_id)
	if not target_template.get("allowed_slots", []).has(source_slot_id):
		return _fail("目标背包格已被占用，且无法交换。")

	var target_item: Dictionary = player_runtime.get_item_instance(target_occupant_id)
	player_runtime.set_bag_slot_instance_id(resolved_bag_slot, instance_id)
	item_instance["location"] = {
		"container": "bag",
		"slot_index": resolved_bag_slot,
	}
	player_runtime.set_item_instance(item_instance)

	target_item["location"] = {
		"container": "equipment",
		"slot_id": source_slot_id,
	}
	player_runtime.set_item_instance(target_item)
	player_runtime.set_equipped_slot_instance_id(source_slot_id, target_occupant_id)
	_sync_equipped_state()
	player_runtime.commit_item_runtime_changes(true)
	return _success("装备交换成功。", {
		"equipped_slot_id": source_slot_id,
		"bag_slot_index": resolved_bag_slot,
	})


func _resolve_target_slot(item_template: Dictionary, target_slot_id: String) -> String:
	var allowed_slots: Array = item_template.get("allowed_slots", [])
	if not target_slot_id.is_empty():
		return target_slot_id
	if allowed_slots.size() == 1:
		return str(allowed_slots[0])
	return ""


func _sync_equipped_state() -> void:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var effect_registry: Node = get_node("/root/EquipmentEffectRegistry")
	var equipped_instance_ids: Dictionary = {}
	var desired_card_grants: Array = []

	for slot_id in EQUIPMENT_SLOT_ORDER:
		var instance_id: String = player_runtime.get_equipped_slot_instance_id(slot_id)
		if instance_id.is_empty():
			continue
		equipped_instance_ids[instance_id] = true
		var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
		var item_template: Dictionary = _get_item_template_for_instance(instance_id)
		if item_instance.is_empty() or item_template.is_empty():
			player_runtime.clear_item_effect_state(instance_id)
			continue
		if not _is_item_effects_active(item_instance):
			player_runtime.clear_item_effect_state(instance_id)
			continue

		var effect_payload: Dictionary = effect_registry.build_item_effect_state(item_template, item_instance, {
			"slot_id": slot_id,
		})
		player_runtime.set_item_effect_state(instance_id, effect_payload)
		for desired_card_grant in effect_payload.get("desired_card_grants", []):
			if desired_card_grant is Dictionary:
				desired_card_grants.append(desired_card_grant.duplicate(true))

	for item_instance in player_runtime.get_owned_item_instances():
		var instance_id := str(item_instance.get("instance_id", ""))
		var location: Dictionary = item_instance.get("location", {})
		if str(location.get("container", "")) != "equipment" or not equipped_instance_ids.has(instance_id):
			player_runtime.clear_item_effect_state(instance_id)

	player_runtime.sync_card_grants_for_source_type("equipment", desired_card_grants, true)


func _is_item_effects_active(item_instance: Dictionary) -> bool:
	var runtime_state: Dictionary = item_instance.get("runtime_state", {})
	return not bool(runtime_state.get("effects_disabled", false))


func _get_item_template_for_instance(instance_id: String) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return {}
	return get_node("/root/ItemLibrary").get_template(str(item_instance.get("template_id", "")))


func _is_valid_bag_slot(slot_index: int) -> bool:
	var bag_capacity: int = get_node("/root/PlayerRuntime").get_bag_capacity()
	return slot_index >= 0 and slot_index < bag_capacity


func _success(message: String, payload: Dictionary = {}, refresh_ui := true) -> Dictionary:
	return {
		"ok": true,
		"message": message,
		"payload": payload.duplicate(true),
		"refresh_ui": refresh_ui,
	}


func _fail(message: String) -> Dictionary:
	return {
		"ok": false,
		"message": message,
		"payload": {},
		"refresh_ui": false,
	}
