extends Node

const ItemContainerLibraryScript = preload("res://autoload/item_container_library.gd")

var container_library := ItemContainerLibraryScript.new()
var next_temporary_container_serial := 1


func initialize_default_containers_for_new_run() -> void:
	for template_id_variant in container_library.get_bootstrap_template_ids():
		var template_id := str(template_id_variant)
		var template: Dictionary = container_library.get_template(template_id)
		var container_id := str(template.get("default_container_id", template_id))
		_ensure_container_created(container_id, {
			"container_template_id": template_id,
		}, false)


func has_container_template(template_id: String) -> bool:
	return container_library.has_template(template_id)


func get_container_template(template_id: String) -> Dictionary:
	return container_library.get_template(template_id)


func ensure_container_ready(container_id: String, request_data: Dictionary = {}) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if player_runtime.has_external_container(container_id):
		return _success("容器已就绪。", {
			"container_id": container_id,
			"definition": get_container_definition(container_id),
		})
	return _ensure_container_created(container_id, request_data, true)


func create_temporary_container(item_entries: Array, metadata: Dictionary = {}) -> Dictionary:
	var container_id := str(metadata.get("container_id", ""))
	if container_id.is_empty():
		container_id = _allocate_temporary_container_id(str(metadata.get("source_type", "temporary_reward")))
	var request_data := metadata.duplicate(true)
	request_data["item_entries"] = item_entries.duplicate(true)
	request_data["source_type"] = str(request_data.get("source_type", "temporary_reward"))
	request_data["lifecycle_type"] = str(request_data.get("lifecycle_type", "temporary"))
	request_data["auto_destroy_when_empty"] = bool(request_data.get("auto_destroy_when_empty", true))
	request_data["is_repeatable"] = bool(request_data.get("is_repeatable", false))
	return _ensure_container_created(container_id, request_data, true)


func release_temporary_container(container_id: String) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var definition: Dictionary = player_runtime.get_external_container_definition(container_id)
	if definition.is_empty():
		return _success("容器已不存在。", {
			"container_id": container_id,
		})

	var metadata: Dictionary = definition.get("metadata", {})
	var lifecycle_type := str(metadata.get("lifecycle_type", ""))
	var auto_destroy_when_empty := bool(metadata.get("auto_destroy_when_empty", false))
	if lifecycle_type != "temporary" and not auto_destroy_when_empty:
		return _success("该容器关闭后无需回收。", {
			"container_id": container_id,
		})
	if not _is_container_empty(container_id):
		return _success("容器仍有物品，暂不回收。", {
			"container_id": container_id,
			"remaining_item_count": _count_container_items(container_id),
		})

	var removal_result: Dictionary = player_runtime.remove_external_container(container_id, true, false)
	if removal_result.is_empty():
		return _fail("临时容器回收失败。", {
			"container_id": container_id,
		})
	return _success("临时容器已回收。", {
		"container_id": container_id,
	})


func get_container_definition(container_id: String) -> Dictionary:
	var definition: Dictionary = get_node("/root/PlayerRuntime").get_external_container_definition(container_id)
	if definition.is_empty():
		return {}

	var metadata: Dictionary = definition.get("metadata", {}).duplicate(true)
	var remaining_item_count := _count_container_items(container_id)
	definition["remaining_item_count"] = remaining_item_count
	definition["is_empty"] = remaining_item_count == 0
	definition["is_completed"] = remaining_item_count == 0
	definition["source_type"] = str(metadata.get("source_type", "generic"))
	definition["lifecycle_type"] = str(metadata.get("lifecycle_type", "persistent"))
	definition["container_template_id"] = str(metadata.get("container_template_id", ""))
	definition["is_repeatable"] = bool(metadata.get("is_repeatable", false))
	definition["auto_destroy_when_empty"] = bool(metadata.get("auto_destroy_when_empty", false))
	return definition


func get_container_slot_view_models(container_id: String) -> Array:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_library: Node = get_node("/root/ItemLibrary")
	var slot_view_models: Array = []
	var slot_count: int = player_runtime.get_external_container_slot_count(container_id)

	for slot_index in range(slot_count):
		var instance_id: String = player_runtime.get_external_container_slot_instance_id(container_id, slot_index)
		var item_view_model: Dictionary = {}
		if not instance_id.is_empty():
			item_view_model = item_library.build_item_view_model(player_runtime.get_item_instance(instance_id))
		slot_view_models.append({
			"container_id": container_id,
			"slot_index": slot_index,
			"instance_id": instance_id,
			"item_view_model": item_view_model,
		})

	return slot_view_models


func take_item_to_player_bag(container_id: String, instance_id: String, target_bag_slot := -1) -> Dictionary:
	var transfer_result := _transfer_external_item_to_bag_v2(container_id, instance_id, target_bag_slot, true)
	if not bool(transfer_result.get("ok", false)):
		return transfer_result
	var payload: Dictionary = transfer_result.get("payload", {}).duplicate(true)
	payload["container_is_empty"] = _is_container_empty(container_id)
	transfer_result["payload"] = payload
	return transfer_result


func take_all_to_player_bag(container_id: String) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_external_container(container_id):
		return _fail("未找到该容器。")

	var transferred_instance_ids: Array = []
	var blocked_instance_ids: Array = []
	var encountered_instance := false
	var slot_count: int = player_runtime.get_external_container_slot_count(container_id)
	for slot_index in range(slot_count):
		var instance_id: String = player_runtime.get_external_container_slot_instance_id(container_id, slot_index)
		if instance_id.is_empty():
			continue
		encountered_instance = true
		var transfer_result: Dictionary = _transfer_external_item_to_bag_v2(container_id, instance_id, -1, false)
		if bool(transfer_result.get("ok", false)):
			transferred_instance_ids.append(instance_id)
		else:
			blocked_instance_ids.append(instance_id)

	if not encountered_instance:
		return _fail("箱子当前为空。", {
			"container_is_empty": true,
		})

	if not transferred_instance_ids.is_empty():
		player_runtime.commit_item_runtime_changes(false)

	if transferred_instance_ids.is_empty():
		return _fail("背包已满，箱子中的物品未被取出。", {
			"transferred_instance_ids": transferred_instance_ids,
			"blocked_instance_ids": blocked_instance_ids,
			"container_is_empty": _is_container_empty(container_id),
		})

	var message := "已拿取 %s 件物品。" % transferred_instance_ids.size()
	if not blocked_instance_ids.is_empty():
		message = "已拿取 %s 件物品，另有 %s 件因背包已满仍留在箱子中。" % [
			transferred_instance_ids.size(),
			blocked_instance_ids.size(),
		]
	return _success(message, {
		"transferred_instance_ids": transferred_instance_ids,
		"blocked_instance_ids": blocked_instance_ids,
		"container_is_empty": _is_container_empty(container_id),
	})


func _legacy_take_all_to_player_bag(container_id: String) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_external_container(container_id):
		return _fail("未找到该容器。")

	var transferred_instance_ids: Array = []
	var blocked_instance_ids: Array = []
	var encountered_instance := false
	var slot_count: int = player_runtime.get_external_container_slot_count(container_id)
	for slot_index in range(slot_count):
		var instance_id: String = player_runtime.get_external_container_slot_instance_id(container_id, slot_index)
		if instance_id.is_empty():
			continue
		encountered_instance = true
		var transfer_result: Dictionary = _transfer_external_item_to_bag(container_id, instance_id, -1, false)
		if bool(transfer_result.get("ok", false)):
			transferred_instance_ids.append(instance_id)
		else:
			blocked_instance_ids.append(instance_id)

	if not encountered_instance:
		return _fail("箱子当前为空。")

	if not transferred_instance_ids.is_empty():
		player_runtime.commit_item_runtime_changes(false)

	if transferred_instance_ids.is_empty():
		return _fail("背包已满，箱子中的物品未被取出。", {
			"transferred_instance_ids": transferred_instance_ids,
			"blocked_instance_ids": blocked_instance_ids,
		})

	var message := "已拿取 %s 件物品。" % transferred_instance_ids.size()
	if not blocked_instance_ids.is_empty():
		message = "已拿取 %s 件物品，%s 件因背包已满留在箱子里。" % [
			transferred_instance_ids.size(),
			blocked_instance_ids.size(),
		]
	return _success(message, {
		"transferred_instance_ids": transferred_instance_ids,
		"blocked_instance_ids": blocked_instance_ids,
	})


func _transfer_external_item_to_bag_v2(
	container_id: String,
	instance_id: String,
	target_bag_slot := -1,
	emit_change := true
) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_external_container(container_id):
		return _fail("未找到该容器。")

	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	var location: Dictionary = item_instance.get("location", {})
	if str(location.get("container", "")) != "external":
		return _fail("该物品当前不在外部容器中。")
	if str(location.get("container_id", "")) != container_id:
		return _fail("该物品不属于当前容器。")

	var resolved_bag_slot := target_bag_slot
	if resolved_bag_slot == -1:
		resolved_bag_slot = player_runtime.get_first_empty_bag_slot_index()
	if resolved_bag_slot < 0 or resolved_bag_slot >= player_runtime.get_bag_capacity():
		return _fail("背包已满。")
	if not player_runtime.get_bag_slot_instance_id(resolved_bag_slot).is_empty():
		return _fail("目标背包格已被占用。")

	player_runtime.set_external_container_slot_instance_id(container_id, int(location.get("slot_index", -1)), "")
	player_runtime.set_bag_slot_instance_id(resolved_bag_slot, instance_id)
	item_instance["location"] = {
		"container": "bag",
		"slot_index": resolved_bag_slot,
	}
	player_runtime.set_item_instance(item_instance)
	if emit_change:
		player_runtime.commit_item_runtime_changes(false)
	return _success("物品已放入背包。", {
		"instance_id": instance_id,
		"bag_slot_index": resolved_bag_slot,
	})


func _transfer_external_item_to_bag(
	container_id: String,
	instance_id: String,
	target_bag_slot := -1,
	emit_change := true
) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_external_container(container_id):
		return _fail("未找到该容器。")

	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	var location: Dictionary = item_instance.get("location", {})
	if str(location.get("container", "")) != "external":
		return _fail("该物品当前不在外部容器中。")
	if str(location.get("container_id", "")) != container_id:
		return _fail("该物品不属于当前容器。")

	var resolved_bag_slot := target_bag_slot
	if resolved_bag_slot == -1:
		resolved_bag_slot = player_runtime.get_first_empty_bag_slot_index()
	if resolved_bag_slot < 0 or resolved_bag_slot >= player_runtime.get_bag_capacity():
		return _fail("背包已满。")
	if not player_runtime.get_bag_slot_instance_id(resolved_bag_slot).is_empty():
		return _fail("目标背包格已被占用。")

	player_runtime.set_external_container_slot_instance_id(container_id, int(location.get("slot_index", -1)), "")
	player_runtime.set_bag_slot_instance_id(resolved_bag_slot, instance_id)
	item_instance["location"] = {
		"container": "bag",
		"slot_index": resolved_bag_slot,
	}
	player_runtime.set_item_instance(item_instance)
	if emit_change:
		player_runtime.commit_item_runtime_changes(false)
	return _success("物品已放入背包。", {
		"instance_id": instance_id,
		"bag_slot_index": resolved_bag_slot,
	})


func _legacy_transfer_external_item_to_bag(
	container_id: String,
	instance_id: String,
	target_bag_slot := -1,
	emit_change := true
) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_external_container(container_id):
		return _fail("未找到该容器。")

	var item_instance: Dictionary = player_runtime.get_item_instance(instance_id)
	if item_instance.is_empty():
		return _fail("未找到该物品实例。")

	var location: Dictionary = item_instance.get("location", {})
	if str(location.get("container", "")) != "external":
		return _fail("该物品当前不在外部容器中。")
	if str(location.get("container_id", "")) != container_id:
		return _fail("该物品不属于当前容器。")

	var resolved_bag_slot := target_bag_slot
	if resolved_bag_slot == -1:
		resolved_bag_slot = player_runtime.get_first_empty_bag_slot_index()
	if resolved_bag_slot < 0 or resolved_bag_slot >= player_runtime.get_bag_capacity():
		return _fail("背包已满。")
	if not player_runtime.get_bag_slot_instance_id(resolved_bag_slot).is_empty():
		return _fail("目标背包格已被占用。")

	player_runtime.set_external_container_slot_instance_id(container_id, int(location.get("slot_index", -1)), "")
	player_runtime.set_bag_slot_instance_id(resolved_bag_slot, instance_id)
	item_instance["location"] = {
		"container": "bag",
		"slot_index": resolved_bag_slot,
	}
	player_runtime.set_item_instance(item_instance)
	if emit_change:
		player_runtime.commit_item_runtime_changes(false)
	return _success("物品已放入背包。", {
		"instance_id": instance_id,
		"bag_slot_index": resolved_bag_slot,
	})


func _ensure_container_created(container_id: String, request_data: Dictionary, emit_change: bool) -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var item_library: Node = get_node("/root/ItemLibrary")
	if player_runtime.has_external_container(container_id):
		return _success("容器已存在。", {
			"container_id": container_id,
			"definition": get_container_definition(container_id),
		})

	var template: Dictionary = _resolve_template_for_request(container_id, request_data)
	var resolved_entries: Array = _resolve_item_entries(request_data, template)
	if resolved_entries.is_empty():
		return _fail("该容器没有可创建的物品内容。", {
			"container_id": container_id,
		})

	for entry in resolved_entries:
		var entry_data := entry as Dictionary
		var item_template_id := str(entry_data.get("template_id", ""))
		if item_template_id.is_empty() or not item_library.has_template(item_template_id):
			return _fail("容器物品模板不存在。", {
				"container_id": container_id,
				"template_id": item_template_id,
			})

	var slot_count := _resolve_slot_count(request_data, template, resolved_entries)
	var metadata := _build_container_metadata(container_id, request_data, template, slot_count)
	player_runtime.define_external_container(container_id, slot_count, metadata)

	for entry in resolved_entries:
		var entry_data := entry as Dictionary
		var item_result: Dictionary = player_runtime.add_item_instance_to_external_container(
			str(entry_data.get("template_id", "")),
			container_id,
			int(entry_data.get("preferred_slot", -1)),
			false
		)
		if item_result.is_empty():
			player_runtime.remove_external_container(container_id, false, true)
			return _fail("容器初始化失败，无法放入物品。", {
				"container_id": container_id,
				"template_id": str(entry_data.get("template_id", "")),
			})

	if emit_change:
		player_runtime.commit_item_runtime_changes(false)

	return _success("容器已创建。", {
		"container_id": container_id,
		"definition": get_container_definition(container_id),
	})


func _resolve_template_for_request(container_id: String, request_data: Dictionary) -> Dictionary:
	var template_id := str(request_data.get("container_template_id", request_data.get("template_id", "")))
	if template_id.is_empty() and container_library.has_template(container_id):
		template_id = container_id
	if template_id.is_empty():
		return {}
	return container_library.get_template(template_id)


func _resolve_item_entries(request_data: Dictionary, template: Dictionary) -> Array:
	var raw_entries: Array = []
	var candidates := [
		request_data.get("item_entries", null),
		request_data.get("reward_items", null),
		request_data.get("items", null),
		template.get("item_entries", null),
	]
	for candidate in candidates:
		if candidate is Array and not (candidate as Array).is_empty():
			raw_entries = (candidate as Array).duplicate(true)
			break
	return _expand_item_entries(raw_entries)


func _expand_item_entries(raw_entries: Array) -> Array:
	var expanded_entries: Array = []
	for raw_entry in raw_entries:
		var template_id := ""
		var copies := 1
		var preferred_slot := -1
		if raw_entry is String:
			template_id = str(raw_entry)
		elif raw_entry is Dictionary:
			var entry_data := raw_entry as Dictionary
			template_id = str(entry_data.get("template_id", entry_data.get("item_template_id", "")))
			copies = maxi(int(entry_data.get("copies", entry_data.get("amount", 1))), 0)
			preferred_slot = int(entry_data.get("preferred_slot", entry_data.get("slot_index", -1)))
		if template_id.is_empty() or copies <= 0:
			continue
		for copy_index in range(copies):
			var resolved_slot := preferred_slot
			if resolved_slot >= 0:
				resolved_slot += copy_index
			expanded_entries.append({
				"template_id": template_id,
				"preferred_slot": resolved_slot,
			})
	return expanded_entries


func _resolve_slot_count(request_data: Dictionary, template: Dictionary, entries: Array) -> int:
	var slot_count := maxi(
		int(request_data.get("slot_count", template.get("slot_count", 0))),
		entries.size()
	)
	for entry in entries:
		slot_count = maxi(slot_count, int((entry as Dictionary).get("preferred_slot", -1)) + 1)
	return maxi(slot_count, entries.size())


func _build_container_metadata(
	container_id: String,
	request_data: Dictionary,
	template: Dictionary,
	slot_count: int
) -> Dictionary:
	var metadata: Dictionary = {}
	if template.has("metadata"):
		metadata = template.get("metadata", {}).duplicate(true)
	for key in request_data.keys():
		metadata[key] = request_data[key]

	var template_id := str(template.get("template_id", metadata.get("container_template_id", "")))
	metadata["container_id"] = container_id
	metadata["container_template_id"] = template_id
	metadata["display_name"] = str(metadata.get("display_name", template.get("display_name", container_id)))
	metadata["description"] = str(metadata.get("description", template.get("description", "")))
	metadata["source_type"] = str(metadata.get("source_type", template.get("source_type", "generic")))
	metadata["lifecycle_type"] = str(metadata.get("lifecycle_type", template.get("lifecycle_type", "persistent")))
	metadata["is_repeatable"] = bool(metadata.get("is_repeatable", template.get("is_repeatable", false)))
	metadata["auto_destroy_when_empty"] = bool(
		metadata.get("auto_destroy_when_empty", template.get("auto_destroy_when_empty", false))
	)
	metadata["slot_count"] = slot_count
	metadata["point_id"] = str(metadata.get("point_id", ""))
	metadata["trigger_source"] = str(metadata.get("trigger_source", ""))
	metadata["source_template_id"] = str(metadata.get("source_template_id", ""))
	metadata["source_instance_id"] = str(metadata.get("source_instance_id", ""))
	metadata["source_logic_id"] = str(metadata.get("source_logic_id", ""))
	return metadata


func _allocate_temporary_container_id(source_type: String) -> String:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var normalized_source_type := source_type.strip_edges().replace(" ", "_")
	if normalized_source_type.is_empty():
		normalized_source_type = "temporary"
	var container_id := ""
	while container_id.is_empty() or player_runtime.has_external_container(container_id):
		container_id = "temp_container_%s_%04d" % [normalized_source_type, next_temporary_container_serial]
		next_temporary_container_serial += 1
	return container_id


func _count_container_items(container_id: String) -> int:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var count := 0
	var slot_count: int = player_runtime.get_external_container_slot_count(container_id)
	for slot_index in range(slot_count):
		if not player_runtime.get_external_container_slot_instance_id(container_id, slot_index).is_empty():
			count += 1
	return count


func _is_container_empty(container_id: String) -> bool:
	return _count_container_items(container_id) == 0


func _success(message: String, payload: Dictionary = {}) -> Dictionary:
	return {
		"ok": true,
		"message": message,
		"payload": payload.duplicate(true),
	}


func _fail(message: String, payload: Dictionary = {}) -> Dictionary:
	return {
		"ok": false,
		"message": message,
		"payload": payload.duplicate(true),
	}
