extends RefCounted

const StatusLibrary = preload("res://scripts/battle/core/status_library.gd")

var _status_library := StatusLibrary.new()
var _modifier_instances_by_owner: Dictionary = {}
var _next_modifier_serial := 1
var _global_modifiers: Array = []


func add_modifier(owner_unit_id: String, template_id: String, stacks: int, source: Dictionary = {}, duration_policy: Dictionary = {}) -> Dictionary:
	if not _status_library.has_template(template_id):
		return {}

	var template: RefCounted = _status_library.get_template(template_id)
	var modifier_instance := {
		"modifier_instance_id": "modifier_%04d" % _next_modifier_serial,
		"modifier_template_id": template_id,
		"owner_unit_id": owner_unit_id,
		"source": source.duplicate(true),
		"stacks": stacks,
		"duration_policy": duration_policy.duplicate(true),
		"priority": int(duration_policy.get("priority", template.get_default_priority())),
		"applied_order": _next_modifier_serial,
	}
	_next_modifier_serial += 1

	if not _modifier_instances_by_owner.has(owner_unit_id):
		_modifier_instances_by_owner[owner_unit_id] = []
	_modifier_instances_by_owner[owner_unit_id].append(modifier_instance.duplicate(true))
	return modifier_instance


func remove_modifier(owner_unit_id: String, template_id: String) -> Dictionary:
	if not _modifier_instances_by_owner.has(owner_unit_id):
		return {}

	var modifier_list: Array = _modifier_instances_by_owner.get(owner_unit_id, [])
	for modifier_index in range(modifier_list.size() - 1, -1, -1):
		var modifier_instance: Dictionary = modifier_list[modifier_index]
		if str(modifier_instance.get("modifier_template_id", "")) != template_id:
			continue
		modifier_list.remove_at(modifier_index)
		_modifier_instances_by_owner[owner_unit_id] = modifier_list
		return modifier_instance

	return {}


func remove_modifier_instance(owner_unit_id: String, modifier_instance_id: String) -> Dictionary:
	if not _modifier_instances_by_owner.has(owner_unit_id):
		return {}

	var modifier_list: Array = _modifier_instances_by_owner.get(owner_unit_id, [])
	for modifier_index in range(modifier_list.size() - 1, -1, -1):
		var modifier_instance: Dictionary = modifier_list[modifier_index]
		if str(modifier_instance.get("modifier_instance_id", "")) != modifier_instance_id:
			continue
		modifier_list.remove_at(modifier_index)
		_modifier_instances_by_owner[owner_unit_id] = modifier_list
		return modifier_instance

	return {}


func get_modifiers_for_unit(owner_unit_id: String) -> Array:
	var modifiers: Array = []
	for modifier_instance in _modifier_instances_by_owner.get(owner_unit_id, []):
		modifiers.append(modifier_instance.duplicate(true))
	return modifiers


func build_modifier_summary(owner_unit_id: String) -> Array:
	var summary: Array = []
	for modifier_instance in _modifier_instances_by_owner.get(owner_unit_id, []):
		var template: RefCounted = _status_library.get_template(str(modifier_instance.get("modifier_template_id", "")))
		if template == null:
			continue
		summary.append(template.build_summary_text(modifier_instance))
	return summary


func collect_hooks(event_type: String, phase: String, event: Dictionary) -> Array:
	var listeners: Array = []
	var relevant_owner_ids: Array = []
	var payload: Dictionary = event.get("payload", {})

	var source_unit_id := str(payload.get("source_unit_id", ""))
	var target_unit_id := str(payload.get("target_unit_id", ""))
	var owner_unit_id := str(payload.get("unit_id", ""))

	for candidate_unit_id in [source_unit_id, target_unit_id, owner_unit_id]:
		if candidate_unit_id.is_empty():
			continue
		if relevant_owner_ids.has(candidate_unit_id):
			continue
		relevant_owner_ids.append(candidate_unit_id)

	for candidate_unit_id in relevant_owner_ids:
		for modifier_instance in _modifier_instances_by_owner.get(candidate_unit_id, []):
			var template: RefCounted = _status_library.get_template(str(modifier_instance.get("modifier_template_id", "")))
			if template == null:
				continue
			for hook_registration in template.get_hook_registrations(modifier_instance):
				if str(hook_registration.get("event_type", "")) != event_type:
					continue
				if str(hook_registration.get("phase", "")) != phase:
					continue
				listeners.append({
					"modifier_instance": modifier_instance,
					"template": template,
					"hook_id": str(hook_registration.get("hook_id", "")),
					"priority": int(hook_registration.get("priority", modifier_instance.get("priority", 100))),
					"applied_order": int(modifier_instance.get("applied_order", 0)),
				})

	for modifier_instance in _global_modifiers:
		var template: RefCounted = _status_library.get_template(str(modifier_instance.get("modifier_template_id", "")))
		if template == null:
			continue
		for hook_registration in template.get_hook_registrations(modifier_instance):
			if str(hook_registration.get("event_type", "")) != event_type:
				continue
			if str(hook_registration.get("phase", "")) != phase:
				continue
			listeners.append({
				"modifier_instance": modifier_instance,
				"template": template,
				"hook_id": str(hook_registration.get("hook_id", "")),
				"priority": int(hook_registration.get("priority", modifier_instance.get("priority", 100))),
				"applied_order": int(modifier_instance.get("applied_order", 0)),
			})

	listeners.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("priority", 0)) == int(b.get("priority", 0)):
			return int(a.get("applied_order", 0)) < int(b.get("applied_order", 0))
		return int(a.get("priority", 0)) < int(b.get("priority", 0))
	)
	return listeners
