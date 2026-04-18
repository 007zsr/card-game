extends Button

signal point_selected(point_id: String)

var point_id := ""
var point_definition: Dictionary = {}


func setup(definition: Dictionary) -> void:
	point_definition = definition.duplicate(true)
	point_id = str(point_definition.get("point_id", ""))
	text = str(point_definition.get("label", point_id))
	tooltip_text = _build_tooltip_text()
	flat = false
	focus_mode = Control.FOCUS_NONE
	var is_interactable := bool(point_definition.get("is_interactable", true))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_interactable else Control.CURSOR_FORBIDDEN
	modulate = Color(1.0, 1.0, 1.0, 1.0) if is_interactable else Color(0.62, 0.66, 0.72, 0.92)


func _ready() -> void:
	pressed.connect(_emit_selected)


func _emit_selected() -> void:
	point_selected.emit(point_id)


func _build_tooltip_text() -> String:
	var description := str(point_definition.get("description", ""))
	var disabled_reason := str(point_definition.get("disabled_reason", ""))
	if not disabled_reason.is_empty():
		if description.is_empty():
			return disabled_reason
		return "%s\n%s" % [description, disabled_reason]
	var target_type := str(point_definition.get("target_type", ""))
	match str(point_definition.get("activation_mode", "arrival")):
		"interact":
			match target_type:
				"npc":
					return "%s\n靠近后按 E 交谈；直接点击会自动靠近并交谈。" % description
				"exit", "entrance":
					return "%s\n靠近后按 E 进入。" % description
				_:
					return "%s\n靠近后按 E 交互。" % description
		"auto":
			return "%s\n靠近后会自动触发。" % description
		_:
			return description
