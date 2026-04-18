extends Control

const BASE_NODE_SIZE := Vector2(132, 44)
const DEFAULT_NODE_COLOR := Color(0.82, 0.86, 0.94, 0.98)
const CURRENT_NODE_COLOR := Color(0.98, 0.84, 0.36, 0.98)
const EDGE_COLOR := Color(0.52, 0.64, 0.78, 0.95)
const CURRENT_EDGE_COLOR := Color(0.98, 0.84, 0.36, 0.92)

var current_region_id := ""
var node_controls: Dictionary = {}
var rendered_centers: Dictionary = {}
var rendered_node_size := BASE_NODE_SIZE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild_graph()


func refresh_graph(next_current_region_id: String) -> void:
	current_region_id = next_current_region_id
	_rebuild_graph()


func get_rendered_region_snapshot() -> Dictionary:
	var snapshot := {}
	for region_id in node_controls.keys():
		var node: Button = node_controls[region_id]
		snapshot[region_id] = {
			"center": rendered_centers.get(region_id, node.position + node.size / 2.0),
			"is_current": str(region_id) == current_region_id,
			"label": node.text,
		}
	return snapshot


func _rebuild_graph() -> void:
	if not is_inside_tree() or not has_node("/root/MapLibrary"):
		return

	for child in get_children():
		remove_child(child)
		child.queue_free()
	node_controls.clear()
	rendered_centers.clear()

	var map_library: Node = get_node("/root/MapLibrary")
	var topologies: Dictionary = map_library.get_region_topologies()
	var ordered_region_ids: Array = topologies.keys()
	ordered_region_ids.sort()
	var layout_data := _build_layout_data(topologies)
	rendered_node_size = layout_data.get("node_size", BASE_NODE_SIZE)
	var center_lookup: Dictionary = layout_data.get("centers", {})

	for region_id in ordered_region_ids:
		var topology: Dictionary = topologies.get(region_id, {})
		var node := Button.new()
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.focus_mode = Control.FOCUS_NONE
		node.flat = false
		node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		node.custom_minimum_size = rendered_node_size
		node.size = rendered_node_size
		node.text = str(topology.get("display_name", region_id))
		node.tooltip_text = _build_region_tooltip(str(region_id), topology)
		var center := Vector2(center_lookup.get(region_id, Vector2.ZERO))
		node.position = center - rendered_node_size / 2.0
		node.modulate = CURRENT_NODE_COLOR if str(region_id) == current_region_id else DEFAULT_NODE_COLOR
		add_child(node)
		node_controls[region_id] = node
		rendered_centers[region_id] = center

	queue_redraw()


func _draw() -> void:
	if not has_node("/root/MapLibrary"):
		return

	var map_library: Node = get_node("/root/MapLibrary")
	for edge_data in map_library.get_region_overview_edges():
		var source_region_id := str(edge_data.get("source_region_id", ""))
		var target_region_id := str(edge_data.get("target_region_id", ""))
		if not node_controls.has(source_region_id) or not node_controls.has(target_region_id):
			continue

		var source_node: Button = node_controls[source_region_id]
		var target_node: Button = node_controls[target_region_id]
		var edge_color := EDGE_COLOR
		if source_region_id == current_region_id or target_region_id == current_region_id:
			edge_color = CURRENT_EDGE_COLOR

		draw_line(
			rendered_centers.get(source_region_id, source_node.position + source_node.size / 2.0),
			rendered_centers.get(target_region_id, target_node.position + target_node.size / 2.0),
			edge_color,
			4.0,
			true
		)


func _build_region_tooltip(region_id: String, topology: Dictionary) -> String:
	var label := str(topology.get("display_name", region_id))
	var current_suffix := ""
	if region_id == current_region_id:
		current_suffix = "\n当前位置"
	return "%s%s" % [label, current_suffix]


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		call_deferred("_rebuild_graph")


func _build_layout_data(topologies: Dictionary) -> Dictionary:
	var region_ids: Array = topologies.keys()
	if region_ids.is_empty():
		return {
			"centers": {},
			"node_size": BASE_NODE_SIZE,
		}

	var min_position := Vector2(INF, INF)
	var max_position := Vector2(-INF, -INF)
	for region_id in region_ids:
		var point := Vector2(topologies.get(region_id, {}).get("overview_position", Vector2.ZERO))
		min_position.x = min(min_position.x, point.x)
		min_position.y = min(min_position.y, point.y)
		max_position.x = max(max_position.x, point.x)
		max_position.y = max(max_position.y, point.y)

	var logical_size := max_position - min_position
	logical_size.x = max(logical_size.x, 1.0)
	logical_size.y = max(logical_size.y, 1.0)

	var usable_size := size
	if usable_size == Vector2.ZERO:
		usable_size = custom_minimum_size
	if usable_size == Vector2.ZERO:
		usable_size = Vector2(860, 320)

	var padding_x: float = clamp(usable_size.x * 0.08, 24.0, 54.0)
	var padding_y: float = clamp(usable_size.y * 0.14, 20.0, 46.0)
	var available_size := Vector2(
		max(usable_size.x - padding_x * 2.0, 120.0),
		max(usable_size.y - padding_y * 2.0, 100.0)
	)
	var scale_factor: float = min(
		available_size.x / logical_size.x,
		available_size.y / logical_size.y
	)
	scale_factor = clamp(scale_factor, 0.85, 1.8)

	var node_scale: float = clamp(scale_factor, 0.95, 1.28)
	var node_size: Vector2 = BASE_NODE_SIZE * node_scale
	var scaled_graph_size := logical_size * scale_factor
	var origin := Vector2(
		(usable_size.x - scaled_graph_size.x) * 0.5,
		(usable_size.y - scaled_graph_size.y) * 0.5
	)

	var centers := {}
	for region_id in region_ids:
		var logical_point := Vector2(topologies.get(region_id, {}).get("overview_position", Vector2.ZERO))
		centers[region_id] = origin + (logical_point - min_position) * scale_factor

	return {
		"centers": centers,
		"node_size": node_size,
	}
