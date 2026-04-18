extends RefCounted

var presentation_events: Array = []


func record_event(event_data: Dictionary) -> void:
	presentation_events.append(event_data.duplicate(true))


func peek_events() -> Array:
	var events: Array = []
	for event_data in presentation_events:
		events.append(event_data.duplicate(true))
	return events


func clear() -> void:
	presentation_events.clear()

