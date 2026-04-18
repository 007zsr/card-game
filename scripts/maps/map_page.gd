extends MarginContainer

const UILayoutMetrics := preload("res://scripts/ui/ui_layout_metrics.gd")

@onready var content_split: HSplitContainer = $ContentSplit
@onready var info_column: VBoxContainer = $ContentSplit/InfoColumn
@onready var details_column: VBoxContainer = $ContentSplit/DetailsColumn
@onready var scene_title_label: Label = $ContentSplit/InfoColumn/SceneSummaryFrame/SceneSummaryMargin/SceneSummaryLayout/SceneTitleLabel
@onready var scene_meta_label: Label = $ContentSplit/InfoColumn/SceneSummaryFrame/SceneSummaryMargin/SceneSummaryLayout/SceneMetaLabel
@onready var region_overview_graph: Control = $ContentSplit/InfoColumn/RegionOverviewFrame/RegionOverviewMargin/RegionOverviewLayout/RegionOverviewGraph
@onready var status_label: Label = $ContentSplit/InfoColumn/StatusFrame/StatusMargin/StatusLayout/StatusLabel
@onready var current_location_label: Label = $ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/CurrentLocationLabel
@onready var scene_points_body_label: Label = $ContentSplit/DetailsColumn/MapFrame/MapMargin/MapLayout/ScenePointsFrame/ScenePointsMargin/ScenePointsLayout/ScenePointsBodyLabel


func _ready() -> void:
	get_node("/root/MapRuntime").context_changed.connect(_refresh_context)
	_refresh_context(get_node("/root/MapRuntime").get_context_snapshot())
	call_deferred("_refresh_responsive_layout")

func set_host_status(message: String) -> void:
	status_label.text = message

func on_page_visibility_changed(is_visible_now: bool) -> void:
	if not is_visible_now:
		return
	_refresh_context(get_node("/root/MapRuntime").get_context_snapshot())
	call_deferred("_refresh_responsive_layout")


func _refresh_context(context: Dictionary, map_definition: Dictionary = {}) -> void:
	var resolved_definition: Dictionary = map_definition
	if resolved_definition.is_empty():
		resolved_definition = get_node("/root/MapLibrary").get_map_definition(str(context.get("current_scene_id", "")))

	var scene_name: String = str(resolved_definition.get("display_name", "未加载地图"))
	var scene_type: String = str(context.get("current_scene_type", ""))
	var current_region_id := str(context.get("current_world_map_id", ""))
	var region_name: String = get_node("/root/MapLibrary").get_region_display_name(current_region_id)

	scene_title_label.text = scene_name
	if scene_type == "submap":
		scene_meta_label.text = "当前层级：州内场景 | 所属州：%s" % region_name
	else:
		scene_meta_label.text = "当前层级：州地图 | 当前州：%s" % region_name
	current_location_label.text = _build_location_summary(context, resolved_definition, region_name)
	scene_points_body_label.text = _build_scene_points_summary(resolved_definition)
	status_label.text = "地图面板用于查看当前州、州际方位和当前场景摘要；关闭后会回到常态场景。"
	if region_overview_graph != null and is_instance_valid(region_overview_graph) and region_overview_graph.has_method("refresh_graph"):
		region_overview_graph.call("refresh_graph", current_region_id)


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

	info_column.custom_minimum_size.x = UILayoutMetrics.clamp_int(int(page_size.x * 0.26), 320, 420)
	details_column.custom_minimum_size.x = UILayoutMetrics.clamp_int(int(page_size.x * 0.31), 360, 560)
	content_split.split_offset = UILayoutMetrics.choose_split_offset(page_size.x, int(page_size.x * 0.29), 320, 0.4)
	region_overview_graph.custom_minimum_size.y = UILayoutMetrics.clamp_int(int(page_size.y * 0.28), 280, 390)


func _build_location_summary(context: Dictionary, map_definition: Dictionary, region_name: String) -> String:
	var scene_type := str(context.get("current_scene_type", ""))
	var layer_text := "州地图"
	if scene_type == "submap":
		layer_text = "州内场景"
	return "当前州：%s\n当前场景：%s\n当前层级：%s\n当前出生锚点：%s" % [
		region_name,
		str(map_definition.get("display_name", "未加载场景")),
		layer_text,
		str(context.get("current_spawn_id", "未记录")),
	]


func _build_scene_points_summary(map_definition: Dictionary) -> String:
	var points: Array = map_definition.get("points", [])
	if points.is_empty():
		return "当前场景没有配置出口、入口或交互点。"

	var lines: Array[String] = []
	var map_library: Node = get_node("/root/MapLibrary")
	for point_data in points:
		var label := str(point_data.get("label", point_data.get("point_id", "未命名点位")))
		var interaction_type := str(point_data.get("interaction_type", ""))
		var target_label := ""
		var target_map_id := str(point_data.get("target_map_id", ""))
		if not target_map_id.is_empty():
			target_label = map_library.get_display_name(target_map_id)
		elif interaction_type == "return_parent":
			target_label = "返回上层州地图"

		if not target_label.is_empty():
			lines.append("• %s -> %s" % [label, target_label])
			continue

		var description := str(point_data.get("description", "可交互"))
		lines.append("• %s：%s" % [label, description])

	return "\n".join(lines)
