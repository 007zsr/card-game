extends Node

const BATTLE_SCENE := "res://scenes/battle/battle_scene.tscn"

var pending_battle_request: Dictionary = {}
var active_battle_request: Dictionary = {}
var last_battle_result: Dictionary = {}
var pending_return_page_key := ""
var pending_post_battle_dialogue_request: Dictionary = {}


func has_pending_battle() -> bool:
	return not pending_battle_request.is_empty()


func start_battle(battle_request: Dictionary) -> void:
	pending_battle_request = _normalize_battle_request(battle_request)
	active_battle_request = pending_battle_request.duplicate(true)
	last_battle_result = {}
	pending_return_page_key = str(pending_battle_request.get("return_page_key", ""))
	pending_post_battle_dialogue_request.clear()
	get_tree().change_scene_to_file(BATTLE_SCENE)


func consume_battle_request() -> Dictionary:
	var request := pending_battle_request.duplicate(true)
	pending_battle_request.clear()
	return request


func finish_battle(result: String, payload: Dictionary = {}) -> void:
	last_battle_result = {
		"result": result,
		"payload": payload.duplicate(true),
	}
	_prepare_post_battle_dialogue_request()


func return_to_main_hub() -> void:
	if not pending_post_battle_dialogue_request.is_empty():
		get_node("/root/DialogueRuntime").queue_dialogue(
			str(pending_post_battle_dialogue_request.get("dialogue_id", "")),
			pending_post_battle_dialogue_request.get("context", {})
		)
		pending_post_battle_dialogue_request.clear()
	get_node("/root/SceneRouter").go_to_main_hub(pending_return_page_key)
	pending_return_page_key = ""
	active_battle_request.clear()


func build_test_battle_request() -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_active_run:
		player_runtime.start_new_game()

	return {
		"battle_name": "测试战斗",
		"return_page_key": "cards",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": player_runtime.get_owned_card_instances(),
		"enemies": [
			{
				"template_id": "training_dummy",
				"position": {
					"distance_line": 1,
					"slot_index": 3,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 5,
			"battle_name": "测试战斗",
		},
	}


func build_battle_request_by_preset(preset_id: String) -> Dictionary:
	match preset_id:
		"standard_attack_5x5_test":
			return build_standard_attack_5x5_test_battle_request()
		_:
			return build_test_battle_request()


func build_standard_attack_5x5_test_battle_request() -> Dictionary:
	var player_runtime: Node = get_node("/root/PlayerRuntime")
	if not player_runtime.has_active_run:
		player_runtime.start_new_game()

	return {
		"battle_name": "5x5 常规攻击试战",
		"return_page_key": "map",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": player_runtime.get_owned_card_instances(),
		"enemies": [
			_build_enemy_entry("近卫甲", 6, 1, 2),
			_build_enemy_entry("近卫乙", 6, 1, 4),
			_build_enemy_entry("次近守卫", 15, 2, 3),
			_build_enemy_entry("中距守卫", 6, 3, 3),
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 5,
			"battle_name": "5x5 常规攻击试战",
		},
	}


func _normalize_battle_request(battle_request: Dictionary) -> Dictionary:
	var normalized := battle_request.duplicate(true)
	if not normalized.has("config"):
		normalized["config"] = {}
	if not normalized.has("player"):
		normalized["player"] = {}
	if not normalized.has("player_deck"):
		normalized["player_deck"] = []
	if not normalized.has("enemies"):
		normalized["enemies"] = []
	if not normalized.has("return_page_key"):
		normalized["return_page_key"] = ""
	return normalized


func _build_enemy_entry(display_name: String, max_hp: int, distance_line: int, slot_index: int) -> Dictionary:
	return {
		"template_id": "standard_attack_test_dummy",
		"display_name": display_name,
		"max_hp": max_hp,
		"position": {
			"distance_line": distance_line,
			"slot_index": slot_index,
		},
	}


func _prepare_post_battle_dialogue_request() -> void:
	var dialogue_id := str(active_battle_request.get("post_battle_dialogue_id", ""))
	var dialogue_by_result: Dictionary = active_battle_request.get("post_battle_dialogue_by_result", {})
	if dialogue_id.is_empty() and dialogue_by_result.has(str(last_battle_result.get("result", ""))):
		dialogue_id = str(dialogue_by_result.get(str(last_battle_result.get("result", "")), ""))

	if dialogue_id.is_empty():
		pending_post_battle_dialogue_request.clear()
		return

	pending_post_battle_dialogue_request = {
		"dialogue_id": dialogue_id,
		"context": {
			"trigger_source": "battle_result",
			"battle_result": last_battle_result.duplicate(true),
			"battle_request": active_battle_request.duplicate(true),
			"return_page_key": pending_return_page_key,
		},
	}
