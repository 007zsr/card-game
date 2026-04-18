extends MarginContainer

const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")

@onready var content_split: HSplitContainer = $ContentSplit


func _ready() -> void:
	call_deferred("_refresh_responsive_layout")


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
	content_split.split_offset = UILayoutMetrics.choose_split_offset(page_size.x, int(page_size.x * 0.5), 360, 0.58)
