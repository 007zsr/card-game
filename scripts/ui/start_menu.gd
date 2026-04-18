extends Control

@onready var settings_overlay: ColorRect = $SettingsOverlay


func _ready() -> void:
	settings_overlay.visible = false


func _on_start_game_pressed() -> void:
	get_node("/root/SceneRouter").start_new_game_flow()


func _on_settings_pressed() -> void:
	settings_overlay.visible = true


func _on_close_settings_pressed() -> void:
	settings_overlay.visible = false


func _on_exit_game_pressed() -> void:
	if OS.has_feature("editor"):
		print("编辑器环境下收到退出请求，跳过实际退出。")
		return

	get_tree().quit()
