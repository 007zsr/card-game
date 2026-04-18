extends Control

const DIALOGUE_PANEL_SCENE := preload("res://scenes/dialogue/dialogue_panel.tscn")
const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")

const PAGE_SHELL_DATA := {
	"map": {
		"title": "地图与州际路由",
		"subtitle": "查看当前州、州际方位、交互提示与场景主体，统一沿用现役地图主链。",
	},
	"status": {
		"title": "当前状态",
		"subtitle": "查看玩家运行时属性、状态摘要与后续扩展挂点，不再把信息挤在左上角。",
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
@onready var content_frame: PanelContainer = $MarginContainer/RootLayout/ContentFrame
@onready var content_margin: MarginContainer = $MarginContainer/RootLayout/ContentFrame/ContentMargin
@onready var content_pages_root: Control = $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentPages
@onready var navigation_bar: PanelContainer = $MarginContainer/RootLayout/NavigationBar
@onready var nav_margin: MarginContainer = $MarginContainer/RootLayout/NavigationBar/NavMargin
@onready var nav_buttons_row: HBoxContainer = $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons

@onready var pages := {
	"map": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentPages/MapPage,
	"status": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentPages/StatusPage,
	"equipment": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentPages/EquipmentPage,
	"cards": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentPages/MyCardsPage,
	"settings": $MarginContainer/RootLayout/ContentFrame/ContentMargin/ContentPages/SettingsPage,
}

@onready var nav_buttons := {
	"map": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/MapButton,
	"status": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/StatusButton,
	"equipment": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/EquipmentButton,
	"cards": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/CardsButton,
	"settings": $MarginContainer/RootLayout/NavigationBar/NavMargin/NavButtons/SettingsButton,
}

var active_page := "map"
var dialogue_panel: Control = null


func _ready() -> void:
	_mount_dialogue_panel()
	_bind_navigation()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	get_node("/root/DialogueRuntime").dialogue_running_changed.connect(_on_dialogue_running_changed)
	var pending_page := str(get_node("/root/SceneRouter").consume_pending_main_hub_page())
	if not pending_page.is_empty():
		active_page = pending_page
	show_page(active_page)
	_refresh_navigation_lock()
	get_node("/root/DialogueRuntime").start_pending_dialogue_if_needed()
	call_deferred("_refresh_responsive_shell")


func _bind_navigation() -> void:
	for page_key in nav_buttons.keys():
		var button: Button = nav_buttons[page_key]
		button.pressed.connect(_on_nav_button_pressed.bind(page_key))


func _on_nav_button_pressed(page_key: String) -> void:
	if get_node("/root/DialogueRuntime").is_dialogue_running():
		return
	show_page(page_key)


func show_page(page_key: String) -> void:
	if get_node("/root/DialogueRuntime").is_dialogue_running() and page_key != active_page:
		return
	if not pages.has(page_key):
		return

	active_page = page_key

	for key in pages.keys():
		var page: Control = pages[key]
		page.visible = key == active_page
		if page.has_method("on_page_visibility_changed"):
			page.call("on_page_visibility_changed", key == active_page)

	for key in nav_buttons.keys():
		var button: Button = nav_buttons[key]
		button.button_pressed = key == active_page

	_refresh_shell_header()


func _mount_dialogue_panel() -> void:
	dialogue_panel = DIALOGUE_PANEL_SCENE.instantiate()
	add_child(dialogue_panel)


func _on_dialogue_running_changed(_is_running: bool) -> void:
	_refresh_navigation_lock()


func _refresh_navigation_lock() -> void:
	var is_locked: bool = get_node("/root/DialogueRuntime").is_dialogue_running()
	for button in nav_buttons.values():
		var nav_button := button as Button
		nav_button.disabled = is_locked


func _refresh_shell_header() -> void:
	var page_data: Dictionary = PAGE_SHELL_DATA.get(active_page, {})
	page_title_label.text = str(page_data.get("title", "主页面"))
	page_subtitle_label.text = str(page_data.get("subtitle", ""))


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
	content_pages_root.custom_minimum_size.y = max(int(view_size.y * 0.52), 520)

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
