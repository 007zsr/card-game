extends Control

const ENEMY_SLOT_SCENE := preload("res://scenes/battle/enemy_slot.tscn")
const HAND_CARD_SCENE := preload("res://scenes/battle/hand_card.tscn")
const BattleContext = preload("res://scripts/battle/core/battle_context.gd")
const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")

@onready var battle_title_label: Label = $MarginContainer/RootLayout/TopBar/BattleTitleLabel
@onready var turn_status_label: Label = $MarginContainer/RootLayout/TopBar/TurnStatusLabel
@onready var result_label: Label = $MarginContainer/RootLayout/TopBar/ResultLabel
@onready var return_button: Button = $MarginContainer/RootLayout/TopBar/ReturnButton
@onready var player_stats_label: Label = $MarginContainer/RootLayout/BodyLayout/LeftColumn/PlayerFrame/PlayerMargin/PlayerLayout/PlayerStatsLabel
@onready var player_status_bar = $MarginContainer/RootLayout/BodyLayout/LeftColumn/PlayerFrame/PlayerMargin/PlayerLayout/PlayerStatusBar
@onready var pile_status_label: Label = $MarginContainer/RootLayout/BodyLayout/LeftColumn/PlayerFrame/PlayerMargin/PlayerLayout/PileStatsLabel
@onready var battle_log_label: RichTextLabel = $MarginContainer/RootLayout/BodyLayout/LeftColumn/LogFrame/LogMargin/BattleLogLabel
@onready var enemy_grid: GridContainer = $MarginContainer/RootLayout/BodyLayout/RightColumn/EnemyFieldFrame/EnemyFieldMargin/EnemyFieldLayout/EnemyGrid
@onready var enemy_hint_label: Label = $MarginContainer/RootLayout/BodyLayout/RightColumn/EnemyFieldFrame/EnemyFieldMargin/EnemyFieldLayout/EnemyHintLabel
@onready var hand_container: HBoxContainer = $MarginContainer/RootLayout/BottomFrame/BottomMargin/BottomLayout/HandScroll/HandCards
@onready var selected_target_label: Label = $MarginContainer/RootLayout/BottomFrame/BottomMargin/BottomLayout/ControlsRow/SelectedTargetLabel
@onready var energy_label: Label = $MarginContainer/RootLayout/BottomFrame/BottomMargin/BottomLayout/ControlsRow/EnergyLabel
@onready var end_turn_button: Button = $MarginContainer/RootLayout/BottomFrame/BottomMargin/BottomLayout/ControlsRow/EndTurnButton

var battle_context: RefCounted = null
var battle_request: Dictionary = {}
var enemy_slot_nodes: Array = []
var _reported_battle_finish := false


func _ready() -> void:
	return_button.pressed.connect(_on_return_button_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	_build_enemy_grid_slots()
	_initialize_battle()


func _build_enemy_grid_slots() -> void:
	if not enemy_slot_nodes.is_empty():
		return

	enemy_grid.columns = BattleRules.ENEMY_FIELD_COLUMNS
	for _slot_index in range(BattleRules.ENEMY_FIELD_ROWS * BattleRules.ENEMY_FIELD_COLUMNS):
		var slot := ENEMY_SLOT_SCENE.instantiate()
		slot.enemy_selected.connect(_on_enemy_selected)
		enemy_grid.add_child(slot)
		enemy_slot_nodes.append(slot)


func _initialize_battle() -> void:
	var battle_router: Node = get_node("/root/BattleRouter")
	battle_request = battle_router.consume_battle_request()
	if battle_request.is_empty():
		_show_setup_failure("No battle request was received.")
		return

	battle_context = BattleContext.new()
	battle_context.snapshot_invalidated.connect(_refresh_ui)
	battle_context.battle_finished.connect(_on_battle_finished)
	battle_context.initialize(battle_request, {
		"card_library": get_node("/root/CardLibrary"),
		"card_effect_registry": get_node("/root/CardEffectRegistry"),
		"enemy_library": get_node("/root/EnemyLibrary"),
	})
	_refresh_ui()


func _show_setup_failure(message: String) -> void:
	result_label.visible = true
	result_label.text = message
	turn_status_label.text = "Battle Setup Failed"
	battle_title_label.text = "Battle"
	energy_label.text = "灵气：0/0"
	selected_target_label.text = "Target: None"
	player_stats_label.text = message
	player_status_bar.bind_statuses([])
	pile_status_label.text = ""
	battle_log_label.text = message
	return_button.visible = true
	end_turn_button.disabled = true
	_refresh_enemy_grid([], "")
	_refresh_hand([])


func _on_battle_finished(result: String, payload: Dictionary) -> void:
	if _reported_battle_finish:
		return
	_reported_battle_finish = true
	get_node("/root/BattleRouter").finish_battle(result, payload)


func _on_return_button_pressed() -> void:
	get_node("/root/BattleRouter").return_to_main_hub()


func _on_enemy_selected(unit_id: String) -> void:
	if battle_context == null:
		return
	battle_context.select_enemy(unit_id)


func _on_hand_card_play_requested(instance_id: String) -> void:
	if battle_context == null:
		return
	battle_context.play_card_instance(instance_id)


func _on_end_turn_pressed() -> void:
	if battle_context == null:
		return
	battle_context.end_player_turn()


func _refresh_ui() -> void:
	if battle_context == null:
		return

	var snapshot: Dictionary = battle_context.build_ui_snapshot()
	var player_unit: Dictionary = snapshot.get("player_unit", {})
	var player_statuses: Array = snapshot.get("player_statuses", [])

	battle_title_label.text = str(snapshot.get("battle_name", "Battle"))
	turn_status_label.text = battle_context.build_turn_status_text()
	result_label.visible = str(snapshot.get("state", "")) == BattleRules.STATE_BATTLE_END
	result_label.text = str(snapshot.get("result_message", ""))
	energy_label.text = "%s：%s/%s" % [
		str(snapshot.get("resource_label", "灵气")),
		int(snapshot.get("current_spirit_qi", int(player_unit.get("energy", 0)))),
		int(snapshot.get("max_spirit_qi", int(player_unit.get("max_energy", 0)))),
	]
	selected_target_label.text = "Target: %s" % str(snapshot.get("selected_enemy_name", "None"))
	player_stats_label.text = "%s\nHP %s/%s\nBlock %s\nSpirit %s / Insight %s / Tenacity %s" % [
		str(player_unit.get("display_name", "Player")),
		int(player_unit.get("current_hp", 0)),
		int(player_unit.get("max_hp", 0)),
		int(player_unit.get("block", 0)),
		get_node("/root/PlayerRuntime").get_character_stats().get("spirit_power", 0),
		get_node("/root/PlayerRuntime").get_character_stats().get("divine_sense", 0),
		get_node("/root/PlayerRuntime").get_character_stats().get("tenacity", 0),
	]
	player_status_bar.bind_statuses(player_statuses)

	pile_status_label.text = "Draw %s / Hand %s / Discard %s" % [
		int(snapshot.get("draw_count", 0)),
		int(snapshot.get("hand_count", 0)),
		int(snapshot.get("discard_count", 0)),
	]
	return_button.visible = str(snapshot.get("state", "")) == BattleRules.STATE_BATTLE_END
	end_turn_button.disabled = not battle_context.can_end_turn()
	_refresh_enemy_grid(snapshot.get("enemy_units", []), str(snapshot.get("selected_enemy_id", "")))
	_refresh_hand(snapshot.get("hand_view_models", []))
	battle_log_label.text = "\n".join(snapshot.get("log_entries", []))
	enemy_hint_label.text = "Enemy 5x5 field. Positions use row-column labels such as 2-1 and 3-3."


func _refresh_enemy_grid(enemy_units: Array, selected_enemy_id := "") -> void:
	for slot_index in range(enemy_slot_nodes.size()):
		var row_index := int(slot_index / BattleRules.ENEMY_FIELD_COLUMNS) + 1
		var column_index := int(slot_index % BattleRules.ENEMY_FIELD_COLUMNS) + 1
		var enemy_for_slot = _get_enemy_at_position(enemy_units, row_index, column_index)
		var slot_data := {
			"row_index": row_index,
			"column_index": column_index,
			"occupied": enemy_for_slot != null,
		}

		if enemy_for_slot != null:
			var intent_label := str(enemy_for_slot.get("current_intent", {}).get("label", "Idle"))
			slot_data["unit_id"] = enemy_for_slot.get("unit_id", "")
			slot_data["display_name"] = enemy_for_slot.get("display_name", "Enemy")
			slot_data["current_hp"] = enemy_for_slot.get("current_hp", 0)
			slot_data["max_hp"] = enemy_for_slot.get("max_hp", 0)
			slot_data["block"] = enemy_for_slot.get("block", 0)
			slot_data["alive"] = enemy_for_slot.get("alive", true)
			slot_data["selected"] = str(enemy_for_slot.get("unit_id", "")) == selected_enemy_id
			slot_data["intent_label"] = intent_label
			slot_data["status_view_models"] = enemy_for_slot.get("status_view_models", [])

		enemy_slot_nodes[slot_index].bind_slot(slot_data)


func _refresh_hand(hand_view_models: Array) -> void:
	for child in hand_container.get_children():
		hand_container.remove_child(child)
		child.queue_free()

	for card_view_model in hand_view_models:
		var hand_card := HAND_CARD_SCENE.instantiate()
		hand_card.play_requested.connect(_on_hand_card_play_requested)
		hand_container.add_child(hand_card)
		hand_card.bind_card(card_view_model)


func _get_enemy_at_position(enemy_units: Array, row_index: int, column_index: int):
	for enemy in enemy_units:
		if int(enemy.get("row_index", -1)) == row_index and int(enemy.get("column_index", -1)) == column_index:
			return enemy
	return null
