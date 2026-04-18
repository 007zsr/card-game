extends PanelContainer

signal slot_clicked(slot_context: Dictionary)
signal slot_double_clicked(slot_context: Dictionary)
signal slot_right_clicked(slot_context: Dictionary, global_position: Vector2)

@onready var slot_label: Label = $SlotMargin/SlotLayout/SlotLabel
@onready var icon_rect: ColorRect = $SlotMargin/SlotLayout/IconRect
@onready var icon_label: Label = $SlotMargin/SlotLayout/IconRect/IconLabel
@onready var item_name_label: Label = $SlotMargin/SlotLayout/ItemNameLabel
@onready var item_meta_label: Label = $SlotMargin/SlotLayout/ItemMetaLabel

var slot_context: Dictionary = {}
var current_item_view_model: Dictionary = {}
var drop_validator: Callable = Callable()
var drop_handler: Callable = Callable()
var is_selected := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_configure_display_children_input(self)
	_refresh_visuals()


func setup(context: Dictionary, validator: Callable, handler: Callable) -> void:
	slot_context = context.duplicate(true)
	drop_validator = validator
	drop_handler = handler
	if is_node_ready():
		_refresh_visuals()


func bind_item(item_view_model: Dictionary, selected := false) -> void:
	current_item_view_model = item_view_model.duplicate(true)
	is_selected = selected
	_refresh_visuals()


func get_slot_context() -> Dictionary:
	return slot_context.duplicate(true)


func get_current_instance_id() -> String:
	return str(current_item_view_model.get("instance_id", ""))


func build_drag_payload() -> Dictionary:
	var instance_id := get_current_instance_id()
	if instance_id.is_empty():
		return {}
	return {
		"instance_id": instance_id,
		"source_context": get_slot_context(),
	}


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return

	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed:
		return

	match mouse_event.button_index:
		MOUSE_BUTTON_LEFT:
			if mouse_event.double_click:
				slot_double_clicked.emit(get_slot_context())
			else:
				slot_clicked.emit(get_slot_context())
		MOUSE_BUTTON_RIGHT:
			slot_right_clicked.emit(get_slot_context(), get_global_mouse_position())


func _get_drag_data(_at_position: Vector2) -> Variant:
	var drag_payload := build_drag_payload()
	if drag_payload.is_empty():
		return null

	var preview_panel := PanelContainer.new()
	var preview_label := Label.new()
	preview_label.text = str(current_item_view_model.get("name", drag_payload.get("instance_id", "")))
	preview_panel.add_child(preview_label)
	set_drag_preview(preview_panel)

	return drag_payload


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not drop_validator.is_valid():
		return false
	if not (data is Dictionary):
		return false
	return bool(drop_validator.call(get_slot_context(), data))


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not drop_handler.is_valid():
		return
	if not (data is Dictionary):
		return
	drop_handler.call(get_slot_context(), data)


func _refresh_visuals() -> void:
	if not is_node_ready():
		return

	var style_box := StyleBoxFlat.new()
	style_box.bg_color = Color(0.121569, 0.141176, 0.180392, 1)
	style_box.border_width_left = 2
	style_box.border_width_top = 2
	style_box.border_width_right = 2
	style_box.border_width_bottom = 2
	style_box.border_color = Color(0.286275, 0.313726, 0.376471, 1)
	style_box.corner_radius_top_left = 8
	style_box.corner_radius_top_right = 8
	style_box.corner_radius_bottom_left = 8
	style_box.corner_radius_bottom_right = 8

	if is_selected:
		style_box.border_color = Color(0.960784, 0.784314, 0.337255, 1)

	if current_item_view_model.is_empty():
		slot_label.text = str(slot_context.get("display_name", "Slot"))
		icon_rect.color = Color(0.2, 0.223529, 0.25098, 1)
		icon_label.text = "--"
		item_name_label.text = "空槽"
		item_meta_label.text = str(slot_context.get("empty_hint", "等待放入物品"))
		tooltip_text = str(slot_context.get("display_name", "Slot"))
	else:
		slot_label.text = str(slot_context.get("display_name", "Slot"))
		icon_rect.color = current_item_view_model.get("icon_color", Color(0.25, 0.25, 0.25, 1))
		icon_label.text = str(current_item_view_model.get("icon_label", "ITEM"))
		item_name_label.text = str(current_item_view_model.get("name", "物品"))
		item_meta_label.text = str(current_item_view_model.get("quality_label", "普通"))
		tooltip_text = "%s\n%s" % [
			current_item_view_model.get("name", "物品"),
			current_item_view_model.get("description", ""),
		]

	add_theme_stylebox_override("panel", style_box)


func _configure_display_children_input(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			var control_child := child as Control
			control_child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_configure_display_children_input(child)
