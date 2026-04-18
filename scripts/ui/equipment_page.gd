extends MarginContainer

const ITEM_SLOT_SCENE := preload("res://scenes/items/item_slot.tscn")
const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")
const MENU_ACTION_EQUIP := 1
const MENU_ACTION_UNEQUIP := 2

@onready var body_layout: HSplitContainer = $ContentLayout/BodyLayout
@onready var equipment_column: VBoxContainer = $ContentLayout/BodyLayout/EquipmentColumn
@onready var equipment_slots_grid: GridContainer = $ContentLayout/BodyLayout/EquipmentColumn/EquipmentFrame/EquipmentMargin/EquipmentLayout/EquipmentSlotsGrid
@onready var detail_title_label: Label = $ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/DetailTitleLabel
@onready var detail_meta_label: Label = $ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/DetailMetaLabel
@onready var detail_effect_label: Label = $ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/DetailEffectLabel
@onready var detail_description_label: Label = $ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/DetailDescriptionLabel
@onready var primary_action_button: Button = $ContentLayout/BodyLayout/InventoryColumn/DetailFrame/DetailMargin/DetailLayout/PrimaryActionButton
@onready var bag_scroll: ScrollContainer = $ContentLayout/BodyLayout/InventoryColumn/BagFrame/BagMargin/BagLayout/BagScroll
@onready var bag_grid: GridContainer = $ContentLayout/BodyLayout/InventoryColumn/BagFrame/BagMargin/BagLayout/BagScroll/BagGrid
@onready var status_label: Label = $ContentLayout/StatusLabel
@onready var context_menu: PopupMenu = $ContextMenu

var equipment_slot_nodes: Dictionary = {}
var bag_slot_nodes: Array = []
var selected_slot_context: Dictionary = {}
var selected_instance_id := ""
var context_menu_context: Dictionary = {}


func _ready() -> void:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	player_runtime.items_changed.connect(_refresh_page)
	player_runtime.character_stats_changed.connect(_refresh_page)
	context_menu.id_pressed.connect(_on_context_menu_id_pressed)
	primary_action_button.pressed.connect(_on_primary_action_pressed)
	_build_slot_nodes()
	_refresh_page()
	call_deferred("_refresh_responsive_layout")


func get_equipment_slot_node(slot_id: String) -> Control:
	return equipment_slot_nodes.get(slot_id, null)


func get_bag_slot_node(slot_index: int) -> Control:
	if slot_index < 0 or slot_index >= bag_slot_nodes.size():
		return null
	return bag_slot_nodes[slot_index]


func has_blocking_modal_open() -> bool:
	return bool(context_menu.visible)


func request_close_top_modal() -> bool:
	if not context_menu.visible:
		return false
	context_menu.hide()
	return true


func can_accept_drop(target_context: Dictionary, drag_data: Dictionary) -> bool:
	var instance_id := str(drag_data.get("instance_id", ""))
	if instance_id.is_empty():
		return false

	var target_container := str(target_context.get("container", ""))
	match target_container:
		"equipment":
			return get_node("/root/EquipmentService").can_equip_item_to_slot(instance_id, str(target_context.get("slot_id", "")))
		"bag":
			return get_node("/root/EquipmentService").can_move_item_to_bag_slot(instance_id, int(target_context.get("slot_index", -1)))
		_:
			return false


func handle_drop(target_context: Dictionary, drag_data: Dictionary) -> void:
	var instance_id := str(drag_data.get("instance_id", ""))
	if instance_id.is_empty():
		return

	var result := {}
	match str(target_context.get("container", "")):
		"equipment":
			result = get_node("/root/EquipmentService").try_equip_item(instance_id, str(target_context.get("slot_id", "")), {})
		"bag":
			result = get_node("/root/EquipmentService").try_move_item_to_bag(instance_id, int(target_context.get("slot_index", -1)))
	_apply_operation_result(result, target_context)


func _build_slot_nodes() -> void:
	var equipment_service: Node = get_node("/root/EquipmentService")

	for slot_definition in equipment_service.get_slot_definitions():
		var slot_node := ITEM_SLOT_SCENE.instantiate()
		slot_node.setup({
			"container": "equipment",
			"slot_id": str(slot_definition.get("slot_id", "")),
			"display_name": str(slot_definition.get("display_name", "")),
			"empty_hint": "拖入可装备到此槽位的物品",
		}, can_accept_drop, handle_drop)
		slot_node.slot_clicked.connect(_on_slot_clicked)
		slot_node.slot_double_clicked.connect(_on_slot_double_clicked)
		slot_node.slot_right_clicked.connect(_on_slot_right_clicked)
		equipment_slots_grid.add_child(slot_node)
		equipment_slot_nodes[str(slot_definition.get("slot_id", ""))] = slot_node

	var bag_capacity: int = get_node("/root/PlayerRuntime").get_bag_capacity()
	for slot_index in range(bag_capacity):
		var bag_slot := ITEM_SLOT_SCENE.instantiate()
		bag_slot.setup({
			"container": "bag",
			"slot_index": slot_index,
			"display_name": "背包 %02d" % (slot_index + 1),
			"empty_hint": "拖入物品，或等待发放",
		}, can_accept_drop, handle_drop)
		bag_slot.slot_clicked.connect(_on_slot_clicked)
		bag_slot.slot_double_clicked.connect(_on_slot_double_clicked)
		bag_slot.slot_right_clicked.connect(_on_slot_right_clicked)
		bag_grid.add_child(bag_slot)
		bag_slot_nodes.append(bag_slot)


func _refresh_page() -> void:
	var equipment_service: Node = get_node("/root/EquipmentService")

	for slot_entry in equipment_service.get_equipped_slot_view_models():
		var slot_id := str(slot_entry.get("slot_id", ""))
		var slot_node: Control = equipment_slot_nodes.get(slot_id, null)
		if slot_node == null:
			continue
		var instance_id := str(slot_entry.get("instance_id", ""))
		slot_node.bind_item(slot_entry.get("item_view_model", {}), instance_id == selected_instance_id)

	var bag_slots: Array = equipment_service.get_bag_slot_view_models()
	for slot_entry in bag_slots:
		var slot_index := int(slot_entry.get("slot_index", -1))
		if slot_index < 0 or slot_index >= bag_slot_nodes.size():
			continue
		var instance_id := str(slot_entry.get("instance_id", ""))
		bag_slot_nodes[slot_index].bind_item(slot_entry.get("item_view_model", {}), instance_id == selected_instance_id)

	_refresh_detail_panel()


func _on_slot_clicked(slot_context: Dictionary) -> void:
	selected_slot_context = slot_context.duplicate(true)
	selected_instance_id = _get_instance_id_from_context(slot_context)
	_refresh_page()


func _on_slot_double_clicked(slot_context: Dictionary) -> void:
	var instance_id := _get_instance_id_from_context(slot_context)
	if instance_id.is_empty():
		return

	var result := {}
	match str(slot_context.get("container", "")):
		"bag":
			result = get_node("/root/EquipmentService").auto_equip_item(instance_id)
		"equipment":
			result = get_node("/root/EquipmentService").try_unequip(str(slot_context.get("slot_id", "")))
	_apply_operation_result(result, slot_context)


func _on_slot_right_clicked(slot_context: Dictionary, global_position: Vector2) -> void:
	var instance_id := _get_instance_id_from_context(slot_context)
	if instance_id.is_empty():
		return

	selected_slot_context = slot_context.duplicate(true)
	selected_instance_id = instance_id
	context_menu_context = slot_context.duplicate(true)
	context_menu.clear()

	match str(slot_context.get("container", "")):
		"bag":
			var item_view_model: Dictionary = get_node("/root/ItemLibrary").build_item_view_model(get_node("/root/PlayerRuntime").get_item_instance(instance_id))
			if bool(item_view_model.get("is_equippable", false)):
				context_menu.add_item("装备", MENU_ACTION_EQUIP)
		"equipment":
			context_menu.add_item("卸下", MENU_ACTION_UNEQUIP)

	if context_menu.item_count == 0:
		_refresh_page()
		return

	context_menu.position = Vector2i(global_position)
	context_menu.popup()
	_refresh_page()


func _on_context_menu_id_pressed(action_id: int) -> void:
	var result := {}
	match action_id:
		MENU_ACTION_EQUIP:
			var instance_id := _get_instance_id_from_context(context_menu_context)
			result = get_node("/root/EquipmentService").auto_equip_item(instance_id)
		MENU_ACTION_UNEQUIP:
			result = get_node("/root/EquipmentService").try_unequip(str(context_menu_context.get("slot_id", "")))
		_:
			return

	_apply_operation_result(result, context_menu_context)


func _on_primary_action_pressed() -> void:
	if selected_slot_context.is_empty():
		return

	var instance_id := _get_instance_id_from_context(selected_slot_context)
	var result := {}
	match str(selected_slot_context.get("container", "")):
		"bag":
			if instance_id.is_empty():
				return
			result = get_node("/root/EquipmentService").auto_equip_item(instance_id)
		"equipment":
			result = get_node("/root/EquipmentService").try_unequip(str(selected_slot_context.get("slot_id", "")))
	_apply_operation_result(result, selected_slot_context)


func _apply_operation_result(result: Dictionary, fallback_context: Dictionary = {}) -> void:
	if result.is_empty():
		return

	status_label.text = str(result.get("message", ""))
	if bool(result.get("ok", false)):
		if not fallback_context.is_empty():
			selected_slot_context = fallback_context.duplicate(true)
		selected_instance_id = _get_instance_id_from_context(selected_slot_context)
	_refresh_page()


func _refresh_detail_panel() -> void:
	var has_selection := not selected_slot_context.is_empty()
	var instance_id := _get_instance_id_from_context(selected_slot_context)

	if has_selection and not instance_id.is_empty():
		var item_view_model: Dictionary = get_node("/root/ItemLibrary").build_item_view_model(get_node("/root/PlayerRuntime").get_item_instance(instance_id))
		detail_title_label.text = str(item_view_model.get("name", "物品"))
		detail_meta_label.text = "%s | %s" % [
			item_view_model.get("item_type_label", "物品"),
			item_view_model.get("quality_label", "普通"),
		]
		detail_effect_label.text = "效果：%s" % item_view_model.get("effect_preview", "无额外效果")
		detail_description_label.text = str(item_view_model.get("description", ""))
		primary_action_button.visible = true
		if str(selected_slot_context.get("container", "")) == "bag" and bool(item_view_model.get("is_equippable", false)):
			primary_action_button.text = "装备"
			primary_action_button.disabled = false
		elif str(selected_slot_context.get("container", "")) == "equipment":
			primary_action_button.text = "卸下"
			primary_action_button.disabled = false
		else:
			primary_action_button.text = "不可装备"
			primary_action_button.disabled = true
		return

	if has_selection and str(selected_slot_context.get("container", "")) == "equipment":
		var slot_definition: Dictionary = get_node("/root/EquipmentService").get_slot_definition(str(selected_slot_context.get("slot_id", "")))
		detail_title_label.text = str(slot_definition.get("display_name", "装备槽"))
		detail_meta_label.text = "当前为空"
		detail_effect_label.text = "效果：等待装备后生效"
		detail_description_label.text = "从右侧背包拖入、双击背包中的装备，或右键菜单执行装备。"
	else:
		detail_title_label.text = "选择一个物品"
		detail_meta_label.text = "左侧查看装备，右侧查看背包"
		detail_effect_label.text = "效果：未选择"
		detail_description_label.text = "支持拖拽、双击和右键菜单。底层逻辑统一走 EquipmentService。"

	primary_action_button.visible = false
	primary_action_button.disabled = true


func _get_instance_id_from_context(slot_context: Dictionary) -> String:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	match str(slot_context.get("container", "")):
		"bag":
			return player_runtime.get_bag_slot_instance_id(int(slot_context.get("slot_index", -1)))
		"equipment":
			return player_runtime.get_equipped_slot_instance_id(str(slot_context.get("slot_id", "")))
		_:
			return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		call_deferred("_refresh_responsive_layout")


func _refresh_responsive_layout() -> void:
	var page_size := size
	if page_size == Vector2.ZERO:
		page_size = get_viewport_rect().size
	if page_size == Vector2.ZERO:
		return

	var padding := UILayoutMetrics.page_padding(page_size)
	add_theme_constant_override("margin_left", padding)
	add_theme_constant_override("margin_top", padding)
	add_theme_constant_override("margin_right", padding)
	add_theme_constant_override("margin_bottom", padding)

	equipment_column.custom_minimum_size.x = UILayoutMetrics.clamp_int(int(page_size.x * 0.24), 300, 380)
	body_layout.split_offset = UILayoutMetrics.choose_split_offset(page_size.x, int(page_size.x * 0.33), 320, 0.42)

	var equipment_width: float = max(equipment_column.size.x, equipment_column.custom_minimum_size.x)
	equipment_slots_grid.columns = UILayoutMetrics.choose_columns(equipment_width, 132, 2, 3)
	var bag_width: float = max(max(bag_scroll.size.x, page_size.x * 0.46), 420.0)
	bag_grid.columns = UILayoutMetrics.choose_columns(bag_width, 132, 3, 6)
