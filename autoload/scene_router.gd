extends Node

const START_MENU_SCENE := "res://scenes/start_menu/start_menu.tscn"
const MAIN_HUB_SCENE := "res://scenes/main_hub/main_hub.tscn"

var pending_main_hub_page := ""


func go_to_start_menu() -> void:
	pending_main_hub_page = ""
	get_tree().change_scene_to_file(START_MENU_SCENE)


func start_new_game_flow() -> void:
	get_node("/root/PlayerRuntime").start_new_game()
	get_node("/root/MapRuntime").start_new_run()
	go_to_main_hub("")


func go_to_main_hub(page_key := "") -> void:
	pending_main_hub_page = page_key
	get_tree().change_scene_to_file(MAIN_HUB_SCENE)


func consume_pending_main_hub_page() -> String:
	var page_key := pending_main_hub_page
	pending_main_hub_page = ""
	return page_key
