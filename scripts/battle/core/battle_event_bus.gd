extends RefCounted


func dispatch_event(context, event_type: String, phase: String, payload: Dictionary = {}, meta: Dictionary = {}) -> Dictionary:
	var event: Dictionary = {
		"event_id": context.allocate_event_id(),
		"event_type": event_type,
		"phase": phase,
		"parent_command_id": str(meta.get("parent_command_id", "")),
		"cancellable": bool(meta.get("cancellable", false)),
		"canceled": false,
		"payload": payload.duplicate(true),
	}
	context.record_event(event)

	var listeners: Array = context.modifier_service.collect_hooks(event_type, phase, event)
	for listener in listeners:
		var template: RefCounted = listener.get("template", null)
		if template == null:
			continue
		template.handle_hook(
			str(listener.get("hook_id", "")),
			listener.get("status_entry", {}).duplicate(true),
			event,
			context
		)
		if bool(event.get("cancellable", false)) and bool(event.get("canceled", false)):
			break

	context.record_event(event)
	return event
