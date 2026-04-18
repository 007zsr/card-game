extends Control

const DIALOGUE_PANEL_SCENE := preload("res://scenes/dialogue/dialogue_panel.tscn")
const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")

const PANEL_SHELL_DATA := {
	"map": {
		"title": "地图面板",
		"subtitle": "查看当前州、九州方位和当前场景摘要；关闭后回到常态场景。",
	},
	"status": {
		"title": "当前状态",
		"subtitle": "查看玩家运行时属性、状态摘要与后续扩展挂点，不改动当前场景。",
	},
	"equipment": {
		"title": "装备与背包",
		"subtitle": "装备栏、统一背包、详情面板与拖拽操作继续共用 EquipmentService。",
	},
	"cards": {
		"title": "我的卡牌",
		"subtitle": "按单卡实例展示当前持有卡牌，并保留统一战斗测试入口。",
	},
	"settings": {
		"title": "设置",
		"subtitle": "当前现役设置入口与后续显示、音量、按键扩展挂点。",
	},
}

@onready var chrome_margin: MarginContainer = $MarginContainer
@onready var root_layout: VBoxContainer = $MarginContainer/RootLayout
@onready var page_header: PanelContainer = $MarginContainer/RootLayout/PageHeader
@onready var header_margin: MarginContainer = $MarginContainer/RootLayout/PageHeader/HeaderMargin
@onready var page_title_label: Label = $MarginContainer/RootLayout/PageHeader/HeaderMargin/HeaderLayout/PageTitleLabel
@onready var page_subtitle_label: Label = $MarginContainer/RootLayout/PageHeader/HeaderMargin/HeaderLayout/PageSubtitleLabel
@onready var content_margin: MarginContainer = $MarginContainer/RootLayout/ContentFrame/ContentMargin
@onready var content_stack: Control = $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack
@onready var scene_host: Control = $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/SceneHost
@onready var panel_overlay: Control = $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay
@onready var panel_margin: MarginContainer = $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin
@onready var panel_pages_root: Control = $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages
@onready var navigation_bar: PanelContainer = $MarginContainer/RootLayout/NavigationBar
@onready var nav_margin: MarginContainer = $MarginContainer/RootLayout/NavigationBar/NavMargin
@onready var nav_buttons_row: HBoxContainer = $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons

@onready var pages := {
	"map": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages/MapPage,
	"status": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages/StatusPage,
	"equipment": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages/EquipmentPage,
	"cards": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages/MyCardsPage,
	"settings": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentStack/PanelOverlay/PanelMargin/PanelShell/PanelShellMargin/PanelPages/SettingsPage,
}

@onready var nav_buttons := {
	"map": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/MapButton,
	"status": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/StatusButton,
	"equipment": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/EquipmentButton,
	"cards": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/CardsButton,
	"settings": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/SettingsButton,
}

var active_panel := ""
var dialogue_panel: Control = null


func _enter_tree() -> void:
	_register_dialogue_action_handlers()


func _ready() -> void:
	_mount_dialogue_panel()
	_bind_navigation()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	get_node("/root/DialogueRuntime").dialogue_running_changed.connect(_on_dialogue_running_changed)
	get_node("/root/MapRuntime").context_changed.connect(_on_map_context_changed)
	_register_dialogue_action_handlers()

	var pending_page := str(get_node("/root/SceneRouter").consume_pending_main_hub_page())
	if not pending_page.is_empty() and pages.has(pending_page):
		active_panel = pending_page

	_apply_panel_state()
	_refresh_navigation_lock()
	get_node("/root/DialogueRuntime").start_pending_dialogue_if_needed()
	call_deferred("_refresh_responsive_shell")


func _exit_tree() -> void:
	if has_node("/root/DialogueRuntime"):
		get_node("/root/DialogueRuntime").action_executor.unregister_action_handler("open_reward_container")


func _register_dialogue_action_handlers() -> void:
	if has_node("/root/DialogueRuntime"):
		get_node("/root/DialogueRuntime").action_executor.register_action_handler(
			"open_reward_container",
			Callable(self, "_handle_open_reward_container")
		)


func _unhandled_input(event: InputEvent) -> void:
	if _is_text_input_focused():
		return

	if event.is_action_pressed("ui_cancel"):
		if _request_close_top_modal():
			get_viewport().set_input_as_handled()
			return
		if not active_panel.is_empty():
			close_all_panels()
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		return

	var target_panel := _resolve_shortcut_panel(event)
	if target_panel.is_empty():
		return
	if _has_blocking_modal_open() or get_node("/root/DialogueRuntime").is_dialogue_running():
		get_viewport().set_input_as_handled()
		return
	if active_panel == target_panel:
		get_viewport().set_input_as_handled()
		return
	show_page(target_panel)
	get_viewport().set_input_as_handled()


func _bind_navigation() -> void:
	for panel_key in nav_buttons.keys():
		var button: Button = nav_buttons[panel_key]
		button.pressed.connect(_on_nav_button_pressed.bind(panel_key))


func _on_nav_button_pressed(panel_key: String) -> void:
	if get_node("/root/DialogueRuntime").is_dialogue_running():
		return
	toggle_panel(panel_key)


func toggle_panel(panel_key: String) -> void:
	if active_panel == panel_key:
		close_all_panels()
		return
	show_page(panel_key)


func show_page(panel_key: String) -> void:
	if panel_key.is_empty():
		close_all_panels()
		return
	if get_node("/root/DialogueRuntime").is_dialogue_running() and panel_key != active_panel:
		return
	if not pages.has(panel_key):
		return
	active_panel = panel_key
	_apply_panel_state()


func close_all_panels() -> void:
	active_panel = ""
	_apply_panel_state()


func get_active_panel_key() -> String:
	return active_panel


func _resolve_shortcut_panel(event: InputEvent) -> String:
	if not (event is InputEventKey):
		return ""
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return ""
	if key_event.keycode == KEY_M or key_event.physical_keycode == KEY_M:
		return "map"
	if key_event.keycode == KEY_I or key_event.physical_keycode == KEY_I:
		return "equipment"
	return ""


func _has_blocking_modal_open() -> bool:
	if dialogue_panel != null and is_instance_valid(dialogue_panel) and dialogue_panel.has_method("has_blocking_modal_open"):
		if bool(dialogue_panel.call("has_blocking_modal_open")):
			return true

	var active_page: Control = pages.get(active_panel, null)
	if active_page != null and is_instance_valid(active_page) and active_page.has_method("has_blocking_modal_open"):
		if bool(active_page.call("has_blocking_modal_open")):
			return true

	if scene_host != null and is_instance_valid(scene_host) and scene_host.has_method("has_blocking_modal_open"):
		if bool(scene_host.call("has_blocking_modal_open")):
			return true

	return false


func _request_close_top_modal() -> bool:
	if dialogue_panel != null and is_instance_valid(dialogue_panel) and dialogue_panel.has_method("request_close_top_modal"):
		if bool(dialogue_panel.call("request_close_top_modal")):
			return true

	var active_page: Control = pages.get(active_panel, null)
	if active_page != null and is_instance_valid(active_page) and active_page.has_method("request_close_top_modal"):
		if bool(active_page.call("request_close_top_modal")):
			return true

	if scene_host != null and is_instance_valid(scene_host) and scene_host.has_method("request_close_top_modal"):
		if bool(scene_host.call("request_close_top_modal")):
			return true

	return false


func _is_text_input_focused() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner == null:
		return false
	return focus_owner is LineEdit or focus_owner is TextEdit or focus_owner is CodeEdit


func _apply_panel_state() -> void:
	var panel_visible := not active_panel.is_empty()
	if scene_host != null and is_instance_valid(scene_host):
		if panel_visible and scene_host.has_method("close_item_container"):
			scene_host.call("close_item_container")
		if scene_host.has_method("set_function_panel_blocked"):
			scene_host.call("set_function_panel_blocked", panel_visible)

	panel_overlay.visible = panel_visible

	for key in pages.keys():
		var page: Control = pages[key]
		var is_visible_now: bool = panel_visible and key == active_panel
		page.visible = is_visible_now
		if page.has_method("on_page_visibility_changed"):
			page.call("on_page_visibility_changed", is_visible_now)
		if is_visible_now and page.has_method("_refresh_responsive_layout"):
			page.call("_refresh_responsive_layout")

	for key in nav_buttons.keys():
		var button: Button = nav_buttons[key]
		button.button_pressed = panel_visible and key == active_panel

	_refresh_shell_header()


func _mount_dialogue_panel() -> void:
	dialogue_panel = DIALOGUE_PANEL_SCENE.instantiate()
	add_child(dialogue_panel)


func _on_dialogue_running_changed(_is_running: bool) -> void:
	_refresh_navigation_lock()


func _on_map_context_changed(_context: Dictionary) -> void:
	if active_panel.is_empty():
		_refresh_shell_header()


func _refresh_navigation_lock() -> void:
	var is_locked: bool = get_node("/root/DialogueRuntime").is_dialogue_running()
	for button in nav_buttons.values():
		var nav_button := button as Button
		nav_button.disabled = is_locked


func _refresh_shell_header() -> void:
	if not active_panel.is_empty():
		var panel_data: Dictionary = PANEL_SHELL_DATA.get(active_panel, {})
		page_title_label.text = str(panel_data.get("title", "功能面板"))
		page_subtitle_label.text = str(panel_data.get("subtitle", ""))
		return

	var map_runtime: Node = get_node("/root/MapRuntime")
	var map_library: Node = get_node("/root/MapLibrary")
	var context: Dictionary = map_runtime.get_context_snapshot()
	var current_scene_id := str(context.get("current_scene_id", ""))
	var map_definition: Dictionary = map_library.get_map_definition(current_scene_id)
	var scene_name: String = str(map_definition.get("display_name", "当前场景"))
	var region_name: String = map_library.get_region_display_name(str(context.get("current_world_map_id", "")))
	var scene_type: String = str(context.get("current_scene_type", ""))
	var layer_text := "州地图"
	if scene_type == "submap":
		layer_text = "州内场景"

	page_title_label.text = scene_name
	page_subtitle_label.text = "当前层级：%s | 当前州：%s。底部按钮现在是可开可关的功能面板；全部关闭时保持常态场景显示。" % [
		layer_text,
		region_name,
	]


func _on_viewport_size_changed() -> void:
	call_deferred("_refresh_responsive_shell")


func _refresh_responsive_shell() -> void:
	var view_size := get_viewport_rect().size
	if view_size == Vector2.ZERO:
		return

	var metrics: Dictionary = UILayoutMetrics.shell_metrics(view_size)
	chrome_margin.add_theme_constant_override("margin_left", int(metrics.get("outer_margin_x", 24)))
	chrome_margin.add_theme_constant_override("margin_top", int(metrics.get("outer_margin_y", 24)))
	chrome_margin.add_theme_constant_override("margin_right", int(metrics.get("outer_margin_x", 24)))
	chrome_margin.add_theme_constant_override("margin_bottom", int(metrics.get("outer_margin_y", 24)))
	root_layout.add_theme_constant_override("separation", int(metrics.get("section_gap", 18)))

	var header_padding := int(metrics.get("header_padding", 24))
	header_margin.add_theme_constant_override("margin_left", header_padding)
	header_margin.add_theme_constant_override("margin_top", header_padding)
	header_margin.add_theme_constant_override("margin_right", header_padding)
	header_margin.add_theme_constant_override("margin_bottom", header_padding)
	page_header.custom_minimum_size.y = int(metrics.get("header_min_height", 108))

	var content_padding := int(metrics.get("content_padding", 14))
	content_margin.add_theme_constant_override("margin_left", content_padding)
	content_margin.add_theme_constant_override("margin_top", content_padding)
	content_margin.add_theme_constant_override("margin_right", content_padding)
	content_margin.add_theme_constant_override("margin_bottom", content_padding)
	content_stack.custom_minimum_size.y = max(int(view_size.y * 0.52), 520)

	var panel_outer_margin := content_padding + 10
	panel_margin.add_theme_constant_override("margin_left", panel_outer_margin)
	panel_margin.add_theme_constant_override("margin_top", panel_outer_margin)
	panel_margin.add_theme_constant_override("margin_right", panel_outer_margin)
	panel_margin.add_theme_constant_override("margin_bottom", panel_outer_margin)
	panel_pages_root.custom_minimum_size.y = max(int(view_size.y * 0.48), 500)

	nav_margin.add_theme_constant_override("margin_left", content_padding)
	nav_margin.add_theme_constant_override("margin_top", content_padding)
	nav_margin.add_theme_constant_override("margin_right", content_padding)
	nav_margin.add_theme_constant_override("margin_bottom", content_padding)
	nav_buttons_row.add_theme_constant_override("separation", int(metrics.get("nav_gap", 12)))
	navigation_bar.custom_minimum_size.y = int(metrics.get("nav_bar_height", 90))

	page_title_label.add_theme_font_size_override("font_size", int(metrics.get("title_size", 30)))
	page_subtitle_label.add_theme_font_size_override("font_size", int(metrics.get("subtitle_size", 17)))

	var button_height := int(metrics.get("nav_button_height", 52))
	for button in nav_buttons.values():
		var nav_button := button as Button
		nav_button.custom_minimum_size.y = button_height

	if scene_host != null and is_instance_valid(scene_host) and scene_host.has_method("get_current_map_scene"):
		var current_map_scene := scene_host.call("get_current_map_scene") as Control
		if current_map_scene != null and is_instance_valid(current_map_scene) and current_map_scene.has_method("_refresh_canvas_layout"):
			current_map_scene.call("_refresh_canvas_layout")


func _handle_open_reward_container(action_data: Dictionary, context: Dictionary) -> void:
	var reward_items: Array = []
	for candidate in [
		action_data.get("item_entries", null),
		action_data.get("reward_items", null),
		action_data.get("items", null),
	]:
		if candidate is Array and not (candidate as Array).is_empty():
			reward_items = (candidate as Array).duplicate(true)
			break

	var trigger_context: Dictionary = context.get("trigger_context", {})
	var metadata := action_data.duplicate(true)
	metadata["display_name"] = str(metadata.get("display_name", "任务奖励箱"))
	metadata["description"] = str(
		metadata.get("description", "该奖励容器会复用统一箱子拿取链，领取后直接落入玩家背包。")
	)
	metadata["source_type"] = str(metadata.get("source_type", "temporary_reward"))
	metadata["lifecycle_type"] = str(metadata.get("lifecycle_type", "temporary"))
	metadata["auto_destroy_when_empty"] = bool(metadata.get("auto_destroy_when_empty", true))
	metadata["trigger_source"] = str(trigger_context.get("trigger_source", "dialogue"))
	metadata["source_template_id"] = str(
		metadata.get("source_template_id", context.get("dialogue_id", "dialogue_reward_container"))
	)
	metadata["source_instance_id"] = str(
		metadata.get("source_instance_id", trigger_context.get("trigger_entity_key", "dialogue_reward"))
	)
	metadata["source_logic_id"] = str(
		metadata.get("source_logic_id", context.get("node_id", "reward_container"))
	)

	var create_result: Dictionary = get_node("/root/ItemContainerService").create_temporary_container(
		reward_items,
		metadata
	)
	if not bool(create_result.get("ok", false)):
		if scene_host != null and is_instance_valid(scene_host) and scene_host.has_method("set_host_status"):
			scene_host.call("set_host_status", str(create_result.get("message", "奖励容器创建失败。")))
		return

	close_all_panels()
	var payload: Dictionary = create_result.get("payload", {})
	if scene_host != null and is_instance_valid(scene_host) and scene_host.has_method("open_item_container"):
		scene_host.call(
			"open_item_container",
			str(payload.get("container_id", "")),
			metadata
		)
