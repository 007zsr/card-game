extends Control

const ITEM_CONTAINER_OVERLAY_SCENE := preload("res://scenes/items/item_container_overlay.tscn")

signal scene_context_changed(context: Dictionary, map_definition: Dictionary)

@onready var scene_mount: Control = $SceneMount

var current_map_scene: Control = null
var item_container_overlay: Control = null
var panel_overlay_blocked := false


func _ready() -> void:
	get_node("/root/MapRuntime").context_changed.connect(_on_context_changed)
	get_node("/root/MapRouter").register_host(self)
	_mount_item_container_overlay()
	_on_context_changed(get_node("/root/MapRuntime").get_context_snapshot())


func _exit_tree() -> void:
	if has_node("/root/MapRouter"):
		get_node("/root/MapRouter").unregister_host(self)


func mount_map_scene(next_scene: Control, context: Dictionary, map_definition: Dictionary) -> void:
	close_item_container()
	_clear_scene_mount()

	scene_mount.add_child(next_scene)
	current_map_scene = next_scene
	next_scene.anchor_right = 1.0
	next_scene.anchor_bottom = 1.0
	next_scene.grow_horizontal = Control.GROW_DIRECTION_BOTH
	next_scene.grow_vertical = Control.GROW_DIRECTION_BOTH

	_apply_scene_block_state()
	scene_context_changed.emit(context.duplicate(true), map_definition.duplicate(true))


func set_host_status(message: String) -> void:
	if current_map_scene != null and is_instance_valid(current_map_scene) and current_map_scene.has_method("set_status_message"):
		current_map_scene.call("set_status_message", message)


func open_item_container(container_id: String, point_data: Dictionary = {}) -> void:
	if item_container_overlay == null:
		return
	var ensure_result: Dictionary = get_node("/root/ItemContainerService").ensure_container_ready(
		container_id,
		point_data.duplicate(true)
	)
	if not bool(ensure_result.get("ok", false)):
		set_host_status(str(ensure_result.get("message", "容器打开失败。")))
		return
	item_container_overlay.call("open_container", container_id, point_data)
	_apply_scene_block_state()


func close_item_container() -> void:
	if item_container_overlay != null and bool(item_container_overlay.visible):
		item_container_overlay.call("close_overlay")
	_apply_scene_block_state()


func has_blocking_modal_open() -> bool:
	if item_container_overlay == null or not is_instance_valid(item_container_overlay):
		return false
	if item_container_overlay.has_method("has_blocking_modal_open"):
		return bool(item_container_overlay.call("has_blocking_modal_open"))
	return bool(item_container_overlay.visible)


func request_close_top_modal() -> bool:
	if item_container_overlay == null or not is_instance_valid(item_container_overlay):
		return false
	if item_container_overlay.has_method("request_close_top_modal"):
		return bool(item_container_overlay.call("request_close_top_modal"))
	if bool(item_container_overlay.visible):
		item_container_overlay.call("close_overlay")
		return true
	return false


func set_function_panel_blocked(blocked: bool) -> void:
	if panel_overlay_blocked == blocked:
		return
	panel_overlay_blocked = blocked
	if blocked:
		close_item_container()
	_apply_scene_block_state()


func get_current_map_scene() -> Control:
	return current_map_scene


func _on_context_changed(context: Dictionary) -> void:
	var current_scene_id := str(context.get("current_scene_id", ""))
	var map_definition: Dictionary = get_node("/root/MapLibrary").get_map_definition(current_scene_id)
	scene_context_changed.emit(context.duplicate(true), map_definition)


func _mount_item_container_overlay() -> void:
	item_container_overlay = ITEM_CONTAINER_OVERLAY_SCENE.instantiate()
	add_child(item_container_overlay)
	item_container_overlay.overlay_closed.connect(_on_item_container_overlay_closed)


func _on_item_container_overlay_closed(closed_container_id: String) -> void:
	if not closed_container_id.is_empty():
		get_node("/root/ItemContainerService").release_temporary_container(closed_container_id)
	_apply_scene_block_state()


func _apply_scene_block_state() -> void:
	var item_overlay_visible := item_container_overlay != null and bool(item_container_overlay.visible)
	if current_map_scene == null or not is_instance_valid(current_map_scene):
		return
	if current_map_scene.has_method("set_overlay_blocked"):
		current_map_scene.call("set_overlay_blocked", item_overlay_visible)
	if current_map_scene.has_method("set_panel_overlay_blocked"):
		current_map_scene.call("set_panel_overlay_blocked", panel_overlay_blocked)


func _clear_scene_mount() -> void:
	for child in scene_mount.get_children():
		scene_mount.remove_child(child)
		child.queue_free()
