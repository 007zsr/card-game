extends Control

signal overlay_closed(closed_container_id: String)

const ITEM_SLOT_SCENE := preload("res://scenes/items/item_slot.tscn")
const MENU_ACTION_TAKE := 1

@onready var background: ColorRect = $Background
@onready var title_label: Label = $CenterContainer/PanelContainer/PanelMargin/ContentLayout/HeaderRow/TitleLabel
@onready var subtitle_label: Label = $CenterContainer/PanelContainer/PanelMargin/ContentLayout/SubtitleLabel
@onready var take_all_button: Button = $CenterContainer/PanelContainer/PanelMargin/ContentLayout/ActionRow/TakeAllButton
@onready var close_button: Button = $CenterContainer/PanelContainer/PanelMargin/ContentLayout/ActionRow/CloseButton
@onready var status_label: Label = $CenterContainer/PanelContainer/PanelMargin/ContentLayout/StatusLabel
@onready var slot_grid: GridContainer = $CenterContainer/PanelContainer/PanelMargin/ContentLayout/SlotScroll/SlotGrid
@onready var context_menu: PopupMenu = $ContextMenu

var slot_nodes: Array = []
var current_container_id := ""
var current_point_data: Dictionary = {}
var selected_instance_id := ""
var context_menu_context: Dictionary = {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	take_all_button.pressed.connect(_on_take_all_pressed)
	close_button.pressed.connect(close_overlay)
	context_menu.id_pressed.connect(_on_context_menu_id_pressed)
	get_node("/root/PlayerRuntime").items_changed.connect(_refresh_if_open)


func has_blocking_modal_open() -> bool:
	return bool(visible) or bool(context_menu.visible)


func request_close_top_modal() -> bool:
	if context_menu.visible:
		context_menu.hide()
		return true
	if visible:
		close_overlay()
		return true
	return false


func open_container(container_id: String, point_data: Dictionary = {}) -> void:
	current_container_id = container_id
	current_point_data = point_data.duplicate(true)
	selected_instance_id = ""
	status_label.text = "支持全部拿取、双击单件拿取和右键单件拿取。"
	visible = true
	_rebuild_slot_nodes()
	_refresh_overlay()


func close_overlay() -> void:
	if not visible:
		return
	var closed_container_id := current_container_id
	visible = false
	current_container_id = ""
	current_point_data.clear()
	selected_instance_id = ""
	context_menu.hide()
	get_viewport().gui_release_focus()
	overlay_closed.emit(closed_container_id)


func _refresh_if_open() -> void:
	if not visible:
		return
	_refresh_overlay()


func _rebuild_slot_nodes() -> void:
	for child in slot_grid.get_children():
		slot_grid.remove_child(child)
		child.queue_free()
	slot_nodes.clear()

	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var slot_count: int = player_runtime.get_external_container_slot_count(current_container_id)
	for slot_index in range(slot_count):
		var slot_node := ITEM_SLOT_SCENE.instantiate()
		slot_node.setup({
			"container": "external",
			"container_id": current_container_id,
			"slot_index": slot_index,
			"display_name": "箱格 %02d" % (slot_index + 1),
			"empty_hint": "当前为空",
		}, _can_accept_drop, _handle_drop)
		slot_node.slot_clicked.connect(_on_slot_clicked)
		slot_node.slot_double_clicked.connect(_on_slot_double_clicked)
		slot_node.slot_right_clicked.connect(_on_slot_right_clicked)
		slot_grid.add_child(slot_node)
		slot_nodes.append(slot_node)


func _refresh_overlay() -> void:
	var container_definition: Dictionary = get_node("/root/ItemContainerService").get_container_definition(current_container_id)
	title_label.text = str(container_definition.get("display_name", current_point_data.get("label", "测试箱")))
	subtitle_label.text = "物品先进入背包，再通过现役装备页执行装备/卸下。"
	var slot_entries: Array = get_node("/root/ItemContainerService").get_container_slot_view_models(current_container_id)
	take_all_button.disabled = bool(container_definition.get("is_empty", false))
	for slot_index in range(min(slot_entries.size(), slot_nodes.size())):
		var slot_entry: Dictionary = slot_entries[slot_index]
		var instance_id := str(slot_entry.get("instance_id", ""))
		slot_nodes[slot_index].bind_item(slot_entry.get("item_view_model", {}), instance_id == selected_instance_id)

	if slot_entries.is_empty():
		status_label.text = "当前没有可显示的容器格。"
	elif _container_is_empty(slot_entries):
		status_label.text = "箱子当前已空。"
	elif status_label.text.is_empty():
		status_label.text = "支持全部拿取、双击单件拿取和右键单件拿取。"


func _container_is_empty(slot_entries: Array) -> bool:
	for slot_entry in slot_entries:
		if not str((slot_entry as Dictionary).get("instance_id", "")).is_empty():
			return false
	return true


func _on_slot_clicked(slot_context: Dictionary) -> void:
	selected_instance_id = _get_instance_id_from_context(slot_context)
	_refresh_overlay()


func _on_slot_double_clicked(slot_context: Dictionary) -> void:
	_take_from_context(slot_context)


func _on_slot_right_clicked(slot_context: Dictionary, global_position: Vector2) -> void:
	var instance_id := _get_instance_id_from_context(slot_context)
	if instance_id.is_empty():
		return

	context_menu_context = slot_context.duplicate(true)
	selected_instance_id = instance_id
	context_menu.clear()
	context_menu.add_item("拿取", MENU_ACTION_TAKE)
	context_menu.position = Vector2i(global_position)
	context_menu.popup()
	_refresh_overlay()


func _on_context_menu_id_pressed(action_id: int) -> void:
	if action_id != MENU_ACTION_TAKE:
		return
	_take_from_context(context_menu_context)


func _on_take_all_pressed() -> void:
	var result: Dictionary = get_node("/root/ItemContainerService").take_all_to_player_bag(current_container_id)
	_apply_operation_result(result)


func _take_from_context(slot_context: Dictionary) -> void:
	var instance_id := _get_instance_id_from_context(slot_context)
	if instance_id.is_empty():
		return
	var result: Dictionary = get_node("/root/ItemContainerService").take_item_to_player_bag(
		str(slot_context.get("container_id", "")),
		instance_id
	)
	_apply_operation_result(result)


func _apply_operation_result(result: Dictionary) -> void:
	status_label.text = str(result.get("message", ""))
	_refresh_overlay()


func _get_instance_id_from_context(slot_context: Dictionary) -> String:
	return get_node("/root/PlayerRuntime").get_external_container_slot_instance_id(
		str(slot_context.get("container_id", current_container_id)),
		int(slot_context.get("slot_index", -1))
	)


func _can_accept_drop(_target_context: Dictionary, _drag_data: Dictionary) -> bool:
	return false


func _handle_drop(_target_context: Dictionary, _drag_data: Dictionary) -> void:
	pass
