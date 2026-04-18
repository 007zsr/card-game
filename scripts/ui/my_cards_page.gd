extends MarginContainer

const CARD_ENTRY_SCENE := preload("res://scenes/cards/card_entry.tscn")
const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")
const SCROLL_STEP := 120
const SHOW_INSTANCE_IDS_IN_UI := false

@onready var scroll_container: ScrollContainer = $ContentLayout/CardGridScroll
@onready var card_grid: GridContainer = $ContentLayout/CardGridScroll/CardGrid
@onready var empty_label: Label = $ContentLayout/EmptyStateLabel
@onready var test_battle_button: Button = $ContentLayout/TestBattleButton


func _ready() -> void:
	get_node("/root/PlayerRuntime").owned_cards_changed.connect(_refresh_cards)
	scroll_container.gui_input.connect(_on_scroll_gui_input)
	test_battle_button.pressed.connect(_on_test_battle_pressed)
	_refresh_cards()
	call_deferred("_refresh_responsive_layout")


func _refresh_cards() -> void:
	for child in card_grid.get_children():
		card_grid.remove_child(child)
		child.queue_free()

	var card_view_models: Array = get_node("/root/PlayerRuntime").get_owned_card_view_models(SHOW_INSTANCE_IDS_IN_UI)
	empty_label.visible = card_view_models.is_empty()
	scroll_container.scroll_vertical = 0

	for card_view_model in card_view_models:
		var card_entry := CARD_ENTRY_SCENE.instantiate()
		card_grid.add_child(card_entry)
		card_entry.bind_card(card_view_model)
	call_deferred("_refresh_responsive_layout")


func _on_scroll_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return

	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed:
		return

	if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll_container.scroll_vertical = max(scroll_container.scroll_vertical - SCROLL_STEP, 0)
		scroll_container.accept_event()
	elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var max_scroll := int(scroll_container.get_v_scroll_bar().max_value)
		scroll_container.scroll_vertical = min(scroll_container.scroll_vertical + SCROLL_STEP, max_scroll)
		scroll_container.accept_event()


func _on_test_battle_pressed() -> void:
	var battle_router: Node = get_node("/root/BattleRouter")
	battle_router.start_battle(battle_router.build_test_battle_request())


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
	var available_width: float = max(max(scroll_container.size.x, page_size.x - padding * 2.0), 360.0)
	card_grid.columns = UILayoutMetrics.choose_columns(available_width, 210, 2, 6)
