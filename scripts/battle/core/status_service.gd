extends RefCounted

const StatusLibrary = preload("res://scripts/battle/core/status_library.gd")

var _status_library := StatusLibrary.new()
var _context = null
var _next_status_serial := 1


func attach_context(context) -> void:
	_context = context


func get_status_library() -> RefCounted:
	return _status_library


func has_status_definition(status_id: String) -> bool:
	return _status_library.has_template(status_id)


func get_status_definition(status_id: String) -> RefCounted:
	return _status_library.get_template(status_id)


func get_canonical_status_id(status_id: String) -> String:
	return _status_library.get_canonical_id(status_id)


func add_status(
	owner_unit_id: String,
	status_id: String,
	stacks: int,
	source: Dictionary = {},
	runtime_data: Dictionary = {}
) -> Dictionary:
	var canonical_status_id := get_canonical_status_id(status_id)
	if canonical_status_id.is_empty() or _context == null:
		return {}

	var definition: RefCounted = get_status_definition(canonical_status_id)
	if definition == null:
		return {}

	var status_entries: Array = _context.get_unit_status_entries(owner_unit_id)
	var existing_index: int = _find_existing_status_index(status_entries, canonical_status_id, bool(definition.is_stackable()))
	var remaining_triggers: int = int(definition.get_default_remaining_triggers())
	if runtime_data.has("remaining_triggers"):
		remaining_triggers = int(runtime_data.get("remaining_triggers", remaining_triggers))

	if existing_index != -1:
		var existing_entry: Dictionary = status_entries[existing_index].duplicate(true)
		existing_entry["status_id"] = canonical_status_id
		existing_entry["source"] = _merge_source(existing_entry.get("source", {}), source)
		existing_entry["flags"] = _merge_flags(existing_entry.get("flags", {}), runtime_data.get("flags", {}))
		existing_entry["marked_for_removal"] = false
		if bool(definition.is_stackable()):
			existing_entry["stacks"] = max(int(existing_entry.get("stacks", 0)) + stacks, 0)
		else:
			existing_entry["stacks"] = max(stacks, 0)
		if remaining_triggers >= 0:
			var existing_remaining := int(existing_entry.get("remaining_triggers", remaining_triggers))
			if existing_remaining < 0:
				existing_entry["remaining_triggers"] = existing_remaining
			else:
				existing_entry["remaining_triggers"] = max(existing_remaining, remaining_triggers)
		status_entries[existing_index] = existing_entry
		_context.set_unit_status_entries(owner_unit_id, _sanitize_status_entries(status_entries))
		return existing_entry.duplicate(true)

	var new_entry := {
		"status_entry_id": "status_%04d" % _next_status_serial,
		"status_id": canonical_status_id,
		"owner_unit_id": owner_unit_id,
		"stacks": max(stacks, 0),
		"remaining_triggers": remaining_triggers,
		"source": source.duplicate(true),
		"flags": runtime_data.get("flags", {}).duplicate(true),
		"marked_for_removal": false,
		"applied_order": _next_status_serial,
	}
	_next_status_serial += 1
	status_entries.append(new_entry)
	_context.set_unit_status_entries(owner_unit_id, _sanitize_status_entries(status_entries))
	return new_entry.duplicate(true)


func remove_status(owner_unit_id: String, status_id: String) -> Dictionary:
	var canonical_status_id := get_canonical_status_id(status_id)
	if canonical_status_id.is_empty() or _context == null:
		return {}

	var status_entries: Array = _context.get_unit_status_entries(owner_unit_id)
	for status_index in range(status_entries.size() - 1, -1, -1):
		var status_entry: Dictionary = status_entries[status_index]
		if str(status_entry.get("status_id", "")) != canonical_status_id:
			continue
		status_entries.remove_at(status_index)
		_context.set_unit_status_entries(owner_unit_id, _sanitize_status_entries(status_entries))
		return status_entry.duplicate(true)
	return {}


func remove_status_entry(owner_unit_id: String, status_entry_id: String) -> Dictionary:
	if status_entry_id.is_empty() or _context == null:
		return {}

	var status_entries: Array = _context.get_unit_status_entries(owner_unit_id)
	for status_index in range(status_entries.size() - 1, -1, -1):
		var status_entry: Dictionary = status_entries[status_index]
		if str(status_entry.get("status_entry_id", "")) != status_entry_id:
			continue
		status_entries.remove_at(status_index)
		_context.set_unit_status_entries(owner_unit_id, _sanitize_status_entries(status_entries))
		return status_entry.duplicate(true)
	return {}


func set_status_stacks(owner_unit_id: String, status_entry_id: String, stacks: int) -> Dictionary:
	if status_entry_id.is_empty() or _context == null:
		return {}

	var status_entries: Array = _context.get_unit_status_entries(owner_unit_id)
	for status_index in range(status_entries.size()):
		var status_entry: Dictionary = status_entries[status_index].duplicate(true)
		if str(status_entry.get("status_entry_id", "")) != status_entry_id:
			continue
		status_entry["stacks"] = max(stacks, 0)
		status_entries[status_index] = status_entry
		_context.set_unit_status_entries(owner_unit_id, _sanitize_status_entries(status_entries))
		return status_entry.duplicate(true)
	return {}


func get_statuses_for_unit(owner_unit_id: String) -> Array:
	if _context == null:
		return []
	return _sanitize_status_entries(_context.get_unit_status_entries(owner_unit_id))


func get_modifiers_for_unit(owner_unit_id: String) -> Array:
	return get_statuses_for_unit(owner_unit_id)


func get_status(owner_unit_id: String, status_id: String) -> Dictionary:
	var canonical_status_id := get_canonical_status_id(status_id)
	if canonical_status_id.is_empty():
		return {}
	for status_entry in get_statuses_for_unit(owner_unit_id):
		if str(status_entry.get("status_id", "")) == canonical_status_id:
			return status_entry.duplicate(true)
	return {}


func get_status_stacks(owner_unit_id: String, status_id: String) -> int:
	return int(get_status(owner_unit_id, status_id).get("stacks", 0))


func has_status(owner_unit_id: String, status_id: String) -> bool:
	return not get_status(owner_unit_id, status_id).is_empty()


func clear_status(owner_unit_id: String, status_id: String) -> Dictionary:
	return remove_status(owner_unit_id, status_id)


func consume_status(owner_unit_id: String, status_id: String, stacks: int) -> Dictionary:
	var current_status: Dictionary = get_status(owner_unit_id, status_id)
	if current_status.is_empty() or stacks <= 0:
		return {}

	var current_stacks: int = int(current_status.get("stacks", 0))
	var remaining_stacks: int = max(current_stacks - stacks, 0)
	var status_entry_id: String = str(current_status.get("status_entry_id", ""))
	var result_entry: Dictionary = {}
	var removed: bool = false

	if remaining_stacks > 0:
		result_entry = set_status_stacks(owner_unit_id, status_entry_id, remaining_stacks)
	else:
		result_entry = remove_status_entry(owner_unit_id, status_entry_id)
		removed = true

	return {
		"status_id": str(current_status.get("status_id", "")),
		"owner_unit_id": owner_unit_id,
		"previous_stacks": current_stacks,
		"consumed_stacks": min(current_stacks, max(stacks, 0)),
		"remaining_stacks": remaining_stacks,
		"removed": removed,
		"status_entry": result_entry,
	}


func build_status_summary(owner_unit_id: String) -> Array:
	var summary: Array = []
	for status_entry in get_statuses_for_unit(owner_unit_id):
		var definition: RefCounted = get_status_definition(str(status_entry.get("status_id", "")))
		if definition == null:
			continue
		summary.append(definition.build_summary_text(status_entry))
	return summary


func build_modifier_summary(owner_unit_id: String) -> Array:
	return build_status_summary(owner_unit_id)


func build_status_view_models(owner_unit_id: String) -> Array:
	var view_models: Array = []
	for status_entry in get_statuses_for_unit(owner_unit_id):
		var definition: RefCounted = get_status_definition(str(status_entry.get("status_id", "")))
		if definition == null:
			continue
		view_models.append({
			"status_entry_id": str(status_entry.get("status_entry_id", "")),
			"status_id": str(status_entry.get("status_id", "")),
			"display_name": definition.get_display_name(),
			"icon_text": definition.get_icon_text(),
			"stacks": int(status_entry.get("stacks", 0)),
			"summary_text": definition.build_summary_text(status_entry),
			"tooltip_text": definition.build_tooltip_text(status_entry),
			"priority": int(definition.get_default_priority()),
			"applied_order": int(status_entry.get("applied_order", 0)),
		})
	return view_models


func collect_hooks(event_type: String, phase: String, event: Dictionary) -> Array:
	if _context == null:
		return []

	var listeners: Array = []
	var relevant_owner_ids: Array = []
	var payload: Dictionary = event.get("payload", {})
	var source_unit_id := str(payload.get("source_unit_id", ""))
	var target_unit_id := str(payload.get("target_unit_id", ""))
	var owner_unit_id := str(payload.get("unit_id", ""))

	for candidate_unit_id in [source_unit_id, target_unit_id, owner_unit_id]:
		if candidate_unit_id.is_empty() or relevant_owner_ids.has(candidate_unit_id):
			continue
		relevant_owner_ids.append(candidate_unit_id)

	for candidate_unit_id in relevant_owner_ids:
		for status_entry in get_statuses_for_unit(candidate_unit_id):
			var definition: RefCounted = get_status_definition(str(status_entry.get("status_id", "")))
			if definition == null:
				continue
			for hook_registration in definition.get_hook_registrations(status_entry):
				if str(hook_registration.get("event_type", "")) != event_type:
					continue
				if str(hook_registration.get("phase", "")) != phase:
					continue
				listeners.append({
					"status_entry": status_entry,
					"template": definition,
					"hook_id": str(hook_registration.get("hook_id", "")),
					"priority": int(hook_registration.get("priority", definition.get_default_priority())),
					"applied_order": int(status_entry.get("applied_order", 0)),
				})

	listeners.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("priority", 0)) == int(b.get("priority", 0)):
			return int(a.get("applied_order", 0)) < int(b.get("applied_order", 0))
		return int(a.get("priority", 0)) < int(b.get("priority", 0))
	)
	return listeners


func _sanitize_status_entries(status_entries: Array) -> Array:
	var sanitized_entries: Array = []
	for status_entry_variant in status_entries:
		if not (status_entry_variant is Dictionary):
			continue
		var status_entry: Dictionary = status_entry_variant.duplicate(true)
		if bool(status_entry.get("marked_for_removal", false)):
			continue
		if int(status_entry.get("stacks", 0)) <= 0:
			continue
		sanitized_entries.append(status_entry)

	sanitized_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var definition_a: RefCounted = get_status_definition(str(a.get("status_id", "")))
		var definition_b: RefCounted = get_status_definition(str(b.get("status_id", "")))
		var priority_a := int(a.get("applied_order", 0))
		if definition_a != null:
			priority_a = int(definition_a.get_default_priority())
		var priority_b := int(b.get("applied_order", 0))
		if definition_b != null:
			priority_b = int(definition_b.get_default_priority())
		if priority_a == priority_b:
			return int(a.get("applied_order", 0)) < int(b.get("applied_order", 0))
		return priority_a < priority_b
	)
	return sanitized_entries


func _find_existing_status_index(status_entries: Array, canonical_status_id: String, stackable: bool) -> int:
	if not stackable:
		return -1
	for status_index in range(status_entries.size()):
		if str(status_entries[status_index].get("status_id", "")) == canonical_status_id:
			return status_index
	return -1


func _merge_source(existing_source: Dictionary, new_source: Dictionary) -> Dictionary:
	var merged_source := existing_source.duplicate(true)
	for source_key in new_source.keys():
		merged_source[source_key] = new_source[source_key]
	return merged_source


func _merge_flags(existing_flags: Dictionary, new_flags: Dictionary) -> Dictionary:
	var merged_flags := existing_flags.duplicate(true)
	for flag_key in new_flags.keys():
		merged_flags[flag_key] = new_flags[flag_key]
	return merged_flags
