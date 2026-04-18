extends RefCounted


func get_status_id() -> String:
	return "base_status"


func get_template_id() -> String:
	return get_status_id()


func get_display_name() -> String:
	return get_status_id()


func get_icon_text() -> String:
	return get_display_name().left(1)


func is_stackable() -> bool:
	return true


func get_default_priority() -> int:
	return 100


func get_default_remaining_triggers() -> int:
	return -1


func get_hook_registrations(_status_runtime: Dictionary) -> Array:
	return []


func handle_hook(_hook_id: String, _status_runtime: Dictionary, _event: Dictionary, _context) -> void:
	return


func build_summary_text(status_runtime: Dictionary) -> String:
	var stacks := int(status_runtime.get("stacks", 0))
	if stacks > 0:
		return "%s x%s" % [get_display_name(), stacks]
	return get_display_name()


func build_tooltip_text(status_runtime: Dictionary) -> String:
	return build_summary_text(status_runtime)
