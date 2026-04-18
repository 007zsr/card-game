extends MarginContainer

const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")

@onready var content_split: HSplitContainer = $ContentSplit
@onready var overview_column: VBoxContainer = $ContentSplit/OverviewColumn
@onready var runtime_summary_label: Label = $ContentSplit/OverviewColumn/OverviewFrame/OverviewMargin/OverviewLayout/RuntimeSummaryLabel
@onready var spirit_power_title_label: Label = $ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/SpiritPowerTitleLabel
@onready var spirit_power_value_label: Label = $ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/SpiritPowerValueLabel
@onready var divine_sense_title_label: Label = $ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/DivineSenseTitleLabel
@onready var divine_sense_value_label: Label = $ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/DivineSenseValueLabel
@onready var tenacity_title_label: Label = $ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/TenacityTitleLabel
@onready var tenacity_value_label: Label = $ContentSplit/DetailsColumn/StatsFrame/StatsMargin/StatsLayout/StatsGrid/TenacityValueLabel


func _ready() -> void:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	player_runtime.character_stats_changed.connect(_refresh_stats)
	_apply_stat_labels()
	_refresh_stats()
	call_deferred("_refresh_responsive_layout")


func _refresh_stats() -> void:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	var stat_rows_by_key: Dictionary = {}
	for stat_row in player_runtime.get_character_stat_rows():
		var row: Dictionary = stat_row
		stat_rows_by_key[str(row.get("key", ""))] = row

	spirit_power_value_label.text = str(stat_rows_by_key.get("spirit_power", {}).get("value", 0))
	divine_sense_value_label.text = str(stat_rows_by_key.get("divine_sense", {}).get("value", 0))
	tenacity_value_label.text = str(stat_rows_by_key.get("tenacity", {}).get("value", 0))
	runtime_summary_label.text = player_runtime.build_external_character_summary_text()


func _apply_stat_labels() -> void:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	spirit_power_title_label.text = player_runtime.get_external_character_stat_label("spirit_power")
	divine_sense_title_label.text = player_runtime.get_external_character_stat_label("divine_sense")
	tenacity_title_label.text = player_runtime.get_external_character_stat_label("tenacity")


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

	overview_column.custom_minimum_size.x = UILayoutMetrics.clamp_int(int(page_size.x * 0.28), 320, 420)
	content_split.split_offset = UILayoutMetrics.choose_split_offset(page_size.x, int(page_size.x * 0.34), 340, 0.42)
