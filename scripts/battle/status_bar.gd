extends HFlowContainer


func bind_statuses(status_view_models: Array, allow_tooltip_hover := true) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	visible = not status_view_models.is_empty()
	for status_view_model_variant in status_view_models:
		if not (status_view_model_variant is Dictionary):
			continue
		var status_view_model: Dictionary = status_view_model_variant
		var badge := Label.new()
		badge.text = _build_badge_text(status_view_model)
		badge.tooltip_text = str(status_view_model.get("tooltip_text", ""))
		badge.mouse_filter = Control.MOUSE_FILTER_STOP if allow_tooltip_hover else Control.MOUSE_FILTER_IGNORE
		add_child(badge)


func build_combined_tooltip(status_view_models: Array) -> String:
	var lines: Array = []
	for status_view_model_variant in status_view_models:
		if not (status_view_model_variant is Dictionary):
			continue
		var status_view_model: Dictionary = status_view_model_variant
		var line := str(status_view_model.get("summary_text", ""))
		var tooltip_text := str(status_view_model.get("tooltip_text", ""))
		if not tooltip_text.is_empty():
			line += "\n" + tooltip_text
		lines.append(line)
	return "\n\n".join(lines)


func _build_badge_text(status_view_model: Dictionary) -> String:
	var display_name: String = str(status_view_model.get("display_name", ""))
	var icon_text: String = str(status_view_model.get("icon_text", ""))
	var badge_name: String = display_name if not display_name.is_empty() else icon_text
	var stacks: int = int(status_view_model.get("stacks", 0))
	if stacks > 0:
		return "%s %s" % [badge_name, stacks]
	return badge_name
