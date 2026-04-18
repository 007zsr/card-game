extends RefCounted

signal snapshot_invalidated
signal battle_finished(result: String, payload: Dictionary)

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const BattleStateMachine = preload("res://scripts/battle/core/battle_state_machine.gd")
const ResolutionStack = preload("res://scripts/battle/core/resolution_stack.gd")
const BattleEventBus = preload("res://scripts/battle/core/battle_event_bus.gd")
const BattleCommandExecutor = preload("res://scripts/battle/core/battle_command_executor.gd")
const StatusService = preload("res://scripts/battle/core/status_service.gd")
const BattlePresentationBridge = preload("res://scripts/battle/core/battle_presentation_bridge.gd")
const TargetSelectorRegistry = preload("res://scripts/battle/core/target_selector_registry_runtime.gd")

const DealDamageCommand = preload("res://scripts/battle/core/commands/deal_damage_command.gd")
const HealCommand = preload("res://scripts/battle/core/commands/heal_command.gd")
const GainBlockCommand = preload("res://scripts/battle/core/commands/gain_block_command.gd")
const DrawCardCommand = preload("res://scripts/battle/core/commands/draw_card_command.gd")
const ModifyEnergyCommand = preload("res://scripts/battle/core/commands/modify_energy_command.gd")
const MoveCardCommand = preload("res://scripts/battle/core/commands/move_card_command.gd")
const ApplyStatusCommand = preload("res://scripts/battle/core/commands/apply_status_command.gd")
const RemoveStatusCommand = preload("res://scripts/battle/core/commands/remove_status_command.gd")

const RESOURCE_LABEL := "灵气"
const PLAYER_SPIRIT_QI_PER_TURN_KEY := "player_spirit_qi_per_turn"
const LEGACY_PLAYER_ENERGY_PER_TURN_KEY := "player_energy_per_turn"
const DEFAULT_BATTLE_CONFIG := {
	"battle_name": "Battle Test",
	PLAYER_SPIRIT_QI_PER_TURN_KEY: 100,
	"cards_per_turn": 5,
	"max_hand_size": -1,
}

var battle_request: Dictionary = {}
var battle_config: Dictionary = {}
var player_unit: Dictionary = {}
var enemy_units: Array = []
var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []
var exhaust_pile: Array = []
var log_entries: Array = []
var command_trace: Array = []
var event_history: Array = []
var turn_number := 0
var selected_enemy_id := ""
var battle_result := ""
var result_message := ""

var state_machine := BattleStateMachine.new()
var resolution_stack := ResolutionStack.new()
var event_bus := BattleEventBus.new()
var command_executor := BattleCommandExecutor.new()
var status_service := StatusService.new()
var modifier_service = status_service
var presentation_bridge := BattlePresentationBridge.new()
var target_selector_registry := TargetSelectorRegistry.new()
var random_number_generator := RandomNumberGenerator.new()

var _dependencies: Dictionary = {}
var _next_command_serial := 1
var _next_event_serial := 1
var _battle_finished_emitted := false


func initialize(request: Dictionary, dependencies: Dictionary = {}) -> void:
	_dependencies = dependencies.duplicate(true)
	battle_request = request.duplicate(true)
	random_number_generator.randomize()
	battle_config = DEFAULT_BATTLE_CONFIG.duplicate(true)
	for config_key in battle_request.get("config", {}).keys():
		battle_config[config_key] = battle_request.get("config", {})[config_key]
	if battle_request.has("battle_name"):
		battle_config["battle_name"] = battle_request.get("battle_name", battle_config.get("battle_name", "Battle Test"))
	_normalize_battle_config()

	state_machine.state_changed.connect(_on_state_changed)
	resolution_stack.stack_changed.connect(_on_stack_changed)
	status_service.attach_context(self)

	_build_player_unit()
	_build_enemy_units()
	_build_draw_pile()
	_assign_initial_enemy_intents()
	_apply_initial_statuses()

	if enemy_units.is_empty():
		_finalize_battle("setup_failed", "No enemies available.")
		snapshot_invalidated.emit()
		return

	turn_number = 1
	state_machine.transition_to(BattleRules.STATE_BATTLE_INIT, "battle_initialized")
	append_logic_log("Battle started: %s" % str(battle_config.get("battle_name", "Battle Test")))
	event_bus.dispatch_event(
		self,
		BattleRules.EVENT_ON_BATTLE_START,
		BattleRules.PHASE_AFTER,
		{
			"unit_id": "player",
			"turn_number": turn_number,
		}
	)
	resolve_commands(BattleRules.STATE_BATTLE_INIT, "battle_start_hooks")
	if is_battle_finished():
		return
	_start_player_turn(true)


func _normalize_battle_config() -> void:
	if battle_config.has(LEGACY_PLAYER_ENERGY_PER_TURN_KEY) and not battle_config.has(PLAYER_SPIRIT_QI_PER_TURN_KEY):
		battle_config[PLAYER_SPIRIT_QI_PER_TURN_KEY] = battle_config.get(LEGACY_PLAYER_ENERGY_PER_TURN_KEY, 100)
	battle_config.erase(LEGACY_PLAYER_ENERGY_PER_TURN_KEY)
	battle_config[PLAYER_SPIRIT_QI_PER_TURN_KEY] = 100
	battle_config["max_hand_size"] = -1


func _get_configured_spirit_qi_per_turn() -> int:
	return max(int(battle_config.get(PLAYER_SPIRIT_QI_PER_TURN_KEY, 100)), 0)


func allocate_command_id() -> String:
	var command_id := "cmd_%04d" % _next_command_serial
	_next_command_serial += 1
	return command_id


func allocate_event_id() -> String:
	var event_id := "evt_%04d" % _next_event_serial
	_next_event_serial += 1
	return event_id


func play_card_instance(instance_id: String) -> Dictionary:
	if not state_machine.is_input_allowed() or is_battle_finished():
		return {
			"ok": false,
			"message": "Input is not allowed in the current battle state.",
		}

	var hand_index := _find_hand_index(instance_id)
	if hand_index == -1:
		return {
			"ok": false,
			"message": "Card is not in hand.",
		}

	var card_instance: Dictionary = hand[hand_index].duplicate(true)
	var card_template: Dictionary = _get_card_library().get_template(str(card_instance.get("template_id", card_instance.get("card_id", ""))))
	if card_template.is_empty():
		return {
			"ok": false,
			"message": "Missing card template.",
		}

	var cost := int(card_template.get("cost", 0))
	if cost > int(player_unit.get("energy", 0)):
		append_logic_log("%s 灵气不足。" % str(card_template.get("name", "卡牌")))
		snapshot_invalidated.emit()
		return {
			"ok": false,
			"message": "灵气不足。",
		}

	var target_unit_id := ""
	var target_rule_id := str(card_template.get("target_rule_id", ""))
	if str(card_template.get("target_type", "")) == "enemy" and target_rule_id.is_empty():
		target_unit_id = _get_selected_enemy_unit_id()
		if target_unit_id.is_empty():
			append_logic_log("No valid enemy target is selected.")
			snapshot_invalidated.emit()
			return {
				"ok": false,
				"message": "Missing enemy target.",
			}
	elif str(card_template.get("target_type", "")) != "enemy":
		target_unit_id = str(player_unit.get("unit_id", "player"))

	var before_event := event_bus.dispatch_event(
		self,
		BattleRules.EVENT_BEFORE_CARD_PLAYED,
		BattleRules.PHASE_BEFORE,
		{
			"unit_id": str(player_unit.get("unit_id", "player")),
			"source_unit_id": str(player_unit.get("unit_id", "player")),
			"target_unit_id": target_unit_id,
			"card_instance_id": instance_id,
			"card_template_id": str(card_template.get("template_id", "")),
			"energy_cost": cost,
		},
		{
			"cancellable": true,
		}
	)
	if bool(before_event.get("canceled", false)):
		append_logic_log("Card play canceled by a hook.")
		return {
			"ok": false,
			"message": "Card play canceled.",
		}
	resolve_commands(BattleRules.STATE_PLAYER_ACTION_WINDOW, "before_card_played_hooks")
	if is_battle_finished():
		return {
			"ok": false,
			"message": "Battle already finished during pre-play hooks.",
		}

	var effect_result: Dictionary = _get_card_effect_registry().execute_effect(
		str(card_template.get("effect_id", "")),
		card_template,
		card_instance,
		{
			"battle_context": self,
			"source_unit_id": str(player_unit.get("unit_id", "player")),
			"source_side": BattleRules.SIDE_PLAYER,
			"target_unit_id": target_unit_id,
			"target_rule_id": target_rule_id,
			"selected_enemy_id": _get_selected_enemy_unit_id(),
		}
	)
	if not bool(effect_result.get("ok", false)):
		append_logic_log("Playing %s failed: %s" % [str(card_template.get("name", "Card")), str(effect_result.get("message", "Unknown error"))])
		snapshot_invalidated.emit()
		return effect_result

	queue_command(ModifyEnergyCommand.new().setup_energy(
		str(player_unit.get("unit_id", "player")),
		-cost,
		"add",
		{
			"debug_label": "spend_energy_for_card",
			"payload": {
				"card_instance_id": instance_id,
			},
		}
	))
	_queue_action_sequence(effect_result.get("actions", []), {
		"source_unit_id": str(player_unit.get("unit_id", "player")),
		"source_side": BattleRules.SIDE_PLAYER,
		"target_unit_id": target_unit_id,
		"target_rule_id": target_rule_id,
		"card_instance_id": instance_id,
		"card_template_id": str(card_template.get("template_id", "")),
		"effect_id": str(card_template.get("effect_id", "")),
		"debug_label": str(card_template.get("name", "Card")),
	})
	queue_command(MoveCardCommand.new().setup_move(
		instance_id,
		BattleRules.ZONE_HAND,
		BattleRules.ZONE_DISCARD,
		{
			"owner_unit_id": str(player_unit.get("unit_id", "player")),
			"debug_label": "card_to_discard",
		}
	))
	resolve_commands(BattleRules.STATE_PLAYER_ACTION_WINDOW, "player_card_resolution")
	if is_battle_finished():
		var finished_play_result: Dictionary = effect_result.duplicate(true)
		finished_play_result["ok"] = true
		finished_play_result["actions"] = effect_result.get("actions", []).duplicate(true)
		return finished_play_result

	event_bus.dispatch_event(
		self,
		BattleRules.EVENT_AFTER_CARD_PLAYED,
		BattleRules.PHASE_AFTER,
		{
			"unit_id": str(player_unit.get("unit_id", "player")),
			"source_unit_id": str(player_unit.get("unit_id", "player")),
			"target_unit_id": target_unit_id,
			"card_instance_id": instance_id,
			"card_template_id": str(card_template.get("template_id", "")),
			"energy_cost": cost,
		}
	)
	resolve_commands(BattleRules.STATE_PLAYER_ACTION_WINDOW, "after_card_played_hooks")
	append_logic_log("%s was played." % str(card_template.get("name", "Card")))
	snapshot_invalidated.emit()
	var play_result: Dictionary = effect_result.duplicate(true)
	play_result["ok"] = true
	play_result["actions"] = effect_result.get("actions", []).duplicate(true)
	return play_result


func end_player_turn() -> void:
	if not state_machine.is_input_allowed() or is_battle_finished():
		return

	state_machine.transition_to(BattleRules.STATE_TURN_END, "player_end_turn")
	append_logic_log("Player ends the turn.")
	event_bus.dispatch_event(
		self,
		BattleRules.EVENT_ON_TURN_END,
		BattleRules.PHASE_AFTER,
		{
			"unit_id": str(player_unit.get("unit_id", "player")),
			"source_unit_id": str(player_unit.get("unit_id", "player")),
			"turn_number": turn_number,
			"side": BattleRules.SIDE_PLAYER,
		}
	)
	resolve_commands(BattleRules.STATE_TURN_END, "player_turn_end_hooks")

	for card_instance in hand.duplicate(true):
		queue_command(MoveCardCommand.new().setup_move(
			str(card_instance.get("instance_id", "")),
			BattleRules.ZONE_HAND,
			BattleRules.ZONE_DISCARD,
			{
				"owner_unit_id": str(player_unit.get("unit_id", "player")),
				"debug_label": "end_turn_discard",
			}
		))
	resolve_commands(BattleRules.STATE_TURN_END, "player_end_turn_discard")
	if is_battle_finished():
		return

	_run_enemy_turn()


func select_enemy(unit_id: String) -> void:
	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return
	if not _is_enemy_targetable(enemy_units[enemy_index]):
		return
	selected_enemy_id = unit_id
	snapshot_invalidated.emit()


func queue_command(command: RefCounted) -> RefCounted:
	return resolution_stack.push_command(command, self)


func resolve_commands(resume_state: String, reason := "") -> void:
	if not resolution_stack.has_pending_commands() or is_battle_finished():
		return

	state_machine.transition_to(BattleRules.STATE_COMMAND_RESOLVING, reason)
	resolution_stack.resolve_until_empty(self, command_executor)
	if not is_battle_finished():
		state_machine.transition_to(resume_state, "%s_resolved" % reason)
	snapshot_invalidated.emit()


func is_battle_finished() -> bool:
	return state_machine.is_finished()


func record_event(event_data: Dictionary) -> void:
	event_history.append(event_data.duplicate(true))
	if event_history.size() > 120:
		event_history = event_history.slice(event_history.size() - 120, event_history.size())
	append_command_trace("event %s/%s" % [str(event_data.get("event_type", "")), str(event_data.get("phase", ""))])


func append_logic_log(message: String) -> void:
	log_entries.append(message)
	if log_entries.size() > 24:
		log_entries = log_entries.slice(log_entries.size() - 24, log_entries.size())


func append_command_trace(message: String) -> void:
	command_trace.append(message)
	if command_trace.size() > 120:
		command_trace = command_trace.slice(command_trace.size() - 120, command_trace.size())


func record_presentation_event(event_data: Dictionary) -> void:
	presentation_bridge.record_event(event_data)


func apply_damage_to_unit(target_unit_id: String, damage: int) -> Dictionary:
	if target_unit_id == str(player_unit.get("unit_id", "player")):
		var block_absorbed: int = min(int(player_unit.get("block", 0)), damage)
		var hp_loss: int = max(damage - block_absorbed, 0)
		player_unit["block"] = int(player_unit.get("block", 0)) - block_absorbed
		player_unit["current_hp"] = max(int(player_unit.get("current_hp", 0)) - hp_loss, 0)
		append_logic_log("%s takes %s damage." % [get_unit_display_name(target_unit_id), hp_loss])
		return {
			"block_absorbed": block_absorbed,
			"hp_loss": hp_loss,
			"remaining_hp": int(player_unit.get("current_hp", 0)),
			"killed": int(player_unit.get("current_hp", 0)) <= 0,
		}

	var enemy_index := _find_enemy_index(target_unit_id)
	if enemy_index == -1:
		return {}

	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	var enemy_block_absorbed: int = min(int(enemy.get("block", 0)), damage)
	var enemy_hp_loss: int = max(damage - enemy_block_absorbed, 0)
	enemy["block"] = int(enemy.get("block", 0)) - enemy_block_absorbed
	enemy["current_hp"] = max(int(enemy.get("current_hp", 0)) - enemy_hp_loss, 0)
	if int(enemy.get("current_hp", 0)) <= 0:
		enemy["alive"] = false
		enemy["current_intent"] = {}
		append_logic_log("%s is defeated." % str(enemy.get("display_name", "Enemy")))
	else:
		append_logic_log("%s takes %s damage." % [str(enemy.get("display_name", "Enemy")), enemy_hp_loss])
	enemy_units[enemy_index] = enemy
	_ensure_selected_enemy()
	return {
		"block_absorbed": enemy_block_absorbed,
		"hp_loss": enemy_hp_loss,
		"remaining_hp": int(enemy.get("current_hp", 0)),
		"killed": not bool(enemy.get("alive", true)),
	}


func gain_block_for_unit(target_unit_id: String, amount: int) -> Dictionary:
	if target_unit_id == str(player_unit.get("unit_id", "player")):
		player_unit["block"] = int(player_unit.get("block", 0)) + amount
		append_logic_log("%s gains %s block." % [get_unit_display_name(target_unit_id), amount])
		return {
			"current_block": int(player_unit.get("block", 0)),
		}

	var enemy_index := _find_enemy_index(target_unit_id)
	if enemy_index == -1:
		return {}

	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	enemy["block"] = int(enemy.get("block", 0)) + amount
	enemy_units[enemy_index] = enemy
	append_logic_log("%s gains %s block." % [str(enemy.get("display_name", "Enemy")), amount])
	return {
		"current_block": int(enemy.get("block", 0)),
	}


func heal_unit(target_unit_id: String, amount: int) -> Dictionary:
	if amount <= 0:
		return {
			"healed_amount": 0,
			"current_hp": int(player_unit.get("current_hp", 0)) if target_unit_id == str(player_unit.get("unit_id", "player")) else 0,
		}

	if target_unit_id == str(player_unit.get("unit_id", "player")):
		var current_hp: int = int(player_unit.get("current_hp", 0))
		var max_hp: int = int(player_unit.get("max_hp", current_hp))
		var healed_amount: int = max(min(amount, max_hp - current_hp), 0)
		player_unit["current_hp"] = clampi(current_hp + healed_amount, 0, max_hp)
		if healed_amount > 0:
			append_logic_log("%s recovers %s HP." % [get_unit_display_name(target_unit_id), healed_amount])
		return {
			"healed_amount": healed_amount,
			"current_hp": int(player_unit.get("current_hp", 0)),
			"max_hp": max_hp,
		}

	var enemy_index := _find_enemy_index(target_unit_id)
	if enemy_index == -1:
		return {}

	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	var enemy_current_hp: int = int(enemy.get("current_hp", 0))
	var enemy_max_hp: int = int(enemy.get("max_hp", enemy_current_hp))
	var enemy_healed_amount: int = max(min(amount, enemy_max_hp - enemy_current_hp), 0)
	enemy["current_hp"] = clampi(enemy_current_hp + enemy_healed_amount, 0, enemy_max_hp)
	enemy_units[enemy_index] = enemy
	if enemy_healed_amount > 0:
		append_logic_log("%s recovers %s HP." % [str(enemy.get("display_name", "Enemy")), enemy_healed_amount])
	return {
		"healed_amount": enemy_healed_amount,
		"current_hp": int(enemy.get("current_hp", 0)),
		"max_hp": enemy_max_hp,
	}


func draw_cards_for_unit(owner_unit_id: String, amount: int) -> Dictionary:
	if owner_unit_id != str(player_unit.get("unit_id", "player")):
		return {}

	var drawn_cards: Array = []
	for _draw_index in range(amount):
		if draw_pile.is_empty():
			_shuffle_discard_into_draw_pile()
		if draw_pile.is_empty():
			break
		var drawn_card: Dictionary = draw_pile.pop_back().duplicate(true)
		hand.append(drawn_card)
		drawn_cards.append(drawn_card)

	if not drawn_cards.is_empty():
		append_logic_log("Draw %s card(s)." % drawn_cards.size())
	return {
		"drawn_count": drawn_cards.size(),
		"drawn_cards": drawn_cards,
	}


func move_card_between_zones(card_instance_id: String, from_zone: String, to_zone: String) -> Dictionary:
	var source_zone: Array = _get_zone_reference(from_zone)
	var target_zone: Array = _get_zone_reference(to_zone)
	var card_index := _find_card_in_zone(source_zone, card_instance_id)
	if card_index == -1:
		return {}

	var card_instance: Dictionary = source_zone[card_index].duplicate(true)
	source_zone.remove_at(card_index)
	target_zone.append(card_instance)
	return {
		"card_instance": card_instance,
		"from_zone": from_zone,
		"to_zone": to_zone,
	}


func modify_unit_energy(target_unit_id: String, amount: int, mode := "add") -> Dictionary:
	if target_unit_id != str(player_unit.get("unit_id", "player")):
		return {}

	var current_energy := int(player_unit.get("energy", 0))
	var max_energy := get_player_max_spirit_qi()
	match mode:
		"set":
			player_unit["energy"] = clampi(amount, 0, max_energy)
		_:
			player_unit["energy"] = clampi(current_energy + amount, 0, max_energy)

	append_logic_log("%s 灵气变为 %s/%s。" % [get_unit_display_name(target_unit_id), int(player_unit.get("energy", 0)), max_energy])
	return {
		"current_energy": int(player_unit.get("energy", 0)),
		"max_energy": max_energy,
	}


func build_ui_snapshot() -> Dictionary:
	var player_snapshot := player_unit.duplicate(true)
	player_snapshot["status_view_models"] = status_service.build_status_view_models(str(player_unit.get("unit_id", "player")))
	return {
		"battle_name": str(battle_config.get("battle_name", "Battle Test")),
		"state": state_machine.get_state(),
		"turn_number": turn_number,
		"player_field_spec": {
			"rows": BattleRules.PLAYER_FIELD_ROWS,
			"columns": BattleRules.PLAYER_FIELD_COLUMNS,
		},
		"enemy_field_spec": {
			"rows": BattleRules.ENEMY_FIELD_ROWS,
			"columns": BattleRules.ENEMY_FIELD_COLUMNS,
		},
		"resource_label": RESOURCE_LABEL,
		"current_spirit_qi": get_player_current_spirit_qi(),
		"max_spirit_qi": get_player_max_spirit_qi(),
		"player_unit": player_snapshot,
		"enemy_units": _duplicate_enemy_units(),
		"draw_count": draw_pile.size(),
		"hand_count": hand.size(),
		"discard_count": discard_pile.size(),
		"selected_enemy_id": selected_enemy_id,
		"selected_enemy_name": get_unit_display_name(_get_selected_enemy_unit_id()),
		"log_entries": log_entries.duplicate(true),
		"battle_result": battle_result,
		"result_message": result_message,
		"hand_view_models": _build_hand_view_models(),
		"player_statuses": status_service.build_status_view_models(str(player_unit.get("unit_id", "player"))),
	}


func build_turn_status_text() -> String:
	match state_machine.get_state():
		BattleRules.STATE_PLAYER_ACTION_WINDOW:
			return "Turn %s - Player" % turn_number
		BattleRules.STATE_COMMAND_RESOLVING:
			return "Turn %s - Resolving" % turn_number
		BattleRules.STATE_TURN_END:
			return "Turn %s - Turn End" % turn_number
		BattleRules.STATE_ENEMY_TURN:
			return "Turn %s - Enemy" % turn_number
		BattleRules.STATE_BATTLE_END:
			return "Battle End"
		_:
			return "Battle Setup"


func get_unit_display_name(unit_id: String) -> String:
	if unit_id == str(player_unit.get("unit_id", "player")):
		return str(player_unit.get("display_name", "Player"))
	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return "Unknown"
	return str(enemy_units[enemy_index].get("display_name", "Enemy"))


func get_unit_current_hp(unit_id: String) -> int:
	if unit_id == str(player_unit.get("unit_id", "player")):
		return int(player_unit.get("current_hp", 0))
	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return 0
	return int(enemy_units[enemy_index].get("current_hp", 0))


func get_unit_max_hp(unit_id: String) -> int:
	if unit_id == str(player_unit.get("unit_id", "player")):
		return int(player_unit.get("max_hp", 0))
	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return 0
	return int(enemy_units[enemy_index].get("max_hp", 0))


func get_unit_health_ratio(unit_id: String) -> float:
	var max_hp := get_unit_max_hp(unit_id)
	if max_hp <= 0:
		return 0.0
	return float(get_unit_current_hp(unit_id)) / float(max_hp)


func is_unit_health_ratio_below(unit_id: String, threshold_ratio: float) -> bool:
	return get_unit_health_ratio(unit_id) < threshold_ratio


func get_unit_status_entries(unit_id: String) -> Array:
	var container: Dictionary = _get_unit_status_runtime(unit_id)
	var status_entries: Array = container.get("entries", [])
	var duplicated_entries: Array = []
	for status_entry in status_entries:
		duplicated_entries.append(status_entry.duplicate(true))
	return duplicated_entries


func set_unit_status_entries(unit_id: String, status_entries: Array) -> void:
	if unit_id == str(player_unit.get("unit_id", "player")):
		var player_status_runtime: Dictionary = _get_unit_status_runtime(unit_id)
		player_status_runtime["entries"] = status_entries.duplicate(true)
		player_unit["status_runtime"] = player_status_runtime
		return

	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return
	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	var status_runtime: Dictionary = enemy.get("status_runtime", _create_empty_status_runtime())
	status_runtime["entries"] = status_entries.duplicate(true)
	enemy["status_runtime"] = status_runtime
	enemy_units[enemy_index] = enemy


func get_unit_status_view_models(unit_id: String) -> Array:
	return status_service.build_status_view_models(unit_id)


func apply_status(
	unit_id: String,
	status_id: String,
	stacks: int,
	source: Dictionary = {},
	runtime_data: Dictionary = {}
) -> Dictionary:
	var status_entry: Dictionary = status_service.add_status(unit_id, status_id, stacks, source, runtime_data)
	if not status_entry.is_empty():
		snapshot_invalidated.emit()
	return status_entry


func get_status(unit_id: String, status_id: String) -> Dictionary:
	return status_service.get_status(unit_id, status_id)


func get_status_stacks(unit_id: String, status_id: String) -> int:
	return status_service.get_status_stacks(unit_id, status_id)


func consume_status(unit_id: String, status_id: String, stacks: int) -> Dictionary:
	var consume_result: Dictionary = status_service.consume_status(unit_id, status_id, stacks)
	if not consume_result.is_empty():
		snapshot_invalidated.emit()
	return consume_result


func clear_status(unit_id: String, status_id: String) -> Dictionary:
	var removed_status: Dictionary = status_service.clear_status(unit_id, status_id)
	if not removed_status.is_empty():
		snapshot_invalidated.emit()
	return removed_status


func remove_status(unit_id: String, status_id: String) -> Dictionary:
	return clear_status(unit_id, status_id)


func has_status(unit_id: String, status_id: String) -> bool:
	return status_service.has_status(unit_id, status_id)


func get_enemy_at_grid(row_index: int, column_index: int):
	for enemy in enemy_units:
		if int(enemy.get("row_index", -1)) == row_index and int(enemy.get("column_index", -1)) == column_index:
			return enemy
	return null


func get_enemy_position_label(enemy: Dictionary) -> String:
	return "%s-%s" % [
		int(enemy.get("row_index", 0)),
		int(enemy.get("column_index", 0)),
	]


func get_alive_enemies_in_column(column_index: int) -> Array:
	if column_index < 1 or column_index > BattleRules.ENEMY_FIELD_COLUMNS:
		return []

	var alive_enemies: Array = []
	for enemy in enemy_units:
		if int(enemy.get("column_index", -1)) != column_index:
			continue
		if not _is_enemy_targetable(enemy):
			continue
		alive_enemies.append(enemy.duplicate(true))

	alive_enemies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("row_index", 0)) < int(b.get("row_index", 0))
	)
	return alive_enemies


func get_first_non_empty_enemy_column() -> int:
	for column_index in range(1, BattleRules.ENEMY_FIELD_COLUMNS + 1):
		if not get_alive_enemies_in_column(column_index).is_empty():
			return column_index
	return 0


func get_random_alive_enemy_in_column(column_index: int) -> Dictionary:
	var alive_enemies: Array = get_alive_enemies_in_column(column_index)
	if alive_enemies.is_empty():
		return {}
	var selected_index := random_number_generator.randi_range(0, alive_enemies.size() - 1)
	return alive_enemies[selected_index].duplicate(true)


func get_alive_enemy_count() -> int:
	var alive_count := 0
	for enemy in enemy_units:
		if bool(enemy.get("alive", false)):
			alive_count += 1
	return alive_count


func can_end_turn() -> bool:
	return state_machine.get_state() == BattleRules.STATE_PLAYER_ACTION_WINDOW


func get_player_current_spirit_qi() -> int:
	return int(player_unit.get("energy", 0))


func get_player_max_spirit_qi() -> int:
	return int(player_unit.get("max_energy", _get_configured_spirit_qi_per_turn()))


func get_selected_enemy_name() -> String:
	return get_unit_display_name(_get_selected_enemy_unit_id())


func get_player_status_summary() -> Array:
	return status_service.build_status_summary(str(player_unit.get("unit_id", "player")))


func get_player_modifier_summary() -> Array:
	return get_player_status_summary()


func on_command_resolution_started(command: RefCounted) -> void:
	append_command_trace("resolve %s [%s]" % [str(command.command_type), str(command.command_id)])


func on_command_resolution_finished(command: RefCounted) -> void:
	append_command_trace("done %s [%s]" % [str(command.command_type), str(command.command_id)])
	_check_battle_end()


func _build_player_unit() -> void:
	var player_data: Dictionary = battle_request.get("player", {})
	var max_hp := int(player_data.get("max_hp", 40))
	player_unit = {
		"unit_id": str(player_data.get("unit_id", "player")),
		"display_name": str(player_data.get("display_name", "Player")),
		"max_hp": max_hp,
		"current_hp": int(player_data.get("current_hp", max_hp)),
		"block": 0,
		"energy": 0,
		"max_energy": _get_configured_spirit_qi_per_turn(),
		"starting_statuses": _normalize_starting_statuses(player_data),
		"status_runtime": _create_empty_status_runtime(),
	}


func _build_enemy_units() -> void:
	enemy_units.clear()
	var enemy_requests: Array = battle_request.get("enemies", [])
	var enemy_library: Node = _get_enemy_library()

	for enemy_index in range(enemy_requests.size()):
		var enemy_request: Dictionary = enemy_requests[enemy_index]
		var template_id := str(enemy_request.get("template_id", ""))
		var enemy_template: Dictionary = enemy_library.get_template(template_id)
		if enemy_template.is_empty():
			continue

		var position: Dictionary = enemy_request.get("position", {}).duplicate(true)
		if position.is_empty() and enemy_request.has("grid_position"):
			var legacy_grid_position: Dictionary = enemy_request.get("grid_position", {})
			position = {
				"row_index": int(legacy_grid_position.get("row", int(enemy_template.get("default_row_index", enemy_template.get("default_row", 1))))),
				"column_index": int(legacy_grid_position.get("col", int(enemy_template.get("default_column_index", enemy_template.get("default_col", enemy_index + 1))))),
			}

		var row_index := clampi(
			int(position.get("row_index", position.get("distance_line", int(enemy_template.get("default_row_index", enemy_template.get("default_distance_line", enemy_template.get("default_row", 1))))))),
			1,
			BattleRules.ENEMY_FIELD_ROWS
		)
		var column_index := clampi(
			int(position.get("column_index", position.get("slot_index", int(enemy_template.get("default_column_index", enemy_template.get("default_slot_index", enemy_template.get("default_col", enemy_index + 1))))))),
			1,
			BattleRules.ENEMY_FIELD_COLUMNS
		)
		var max_hp := int(enemy_request.get("max_hp", int(enemy_template.get("max_hp", 20))))
		var can_be_targeted := bool(enemy_request.get("can_be_targeted", enemy_template.get("can_be_targeted", true)))

		enemy_units.append({
			"unit_id": "enemy_%02d" % enemy_index,
			"template_id": template_id,
			"display_name": str(enemy_request.get("display_name", enemy_template.get("display_name", "Enemy"))),
			"max_hp": max_hp,
			"current_hp": max_hp,
			"block": 0,
			"row_index": row_index,
			"column_index": column_index,
			"position_label": "%s-%s" % [row_index, column_index],
			"can_be_targeted": can_be_targeted,
			"intent_cycle": enemy_template.get("intent_cycle", []).duplicate(true),
			"next_intent_index": 0,
			"current_intent": {},
			"alive": true,
			"starting_statuses": _normalize_starting_statuses(enemy_request),
			"status_runtime": _create_empty_status_runtime(),
		})

	if not enemy_units.is_empty():
		selected_enemy_id = str(enemy_units[0].get("unit_id", ""))


func _normalize_starting_statuses(source_data: Dictionary) -> Array:
	var normalized_statuses: Array = []
	var raw_statuses: Array = source_data.get("starting_statuses", source_data.get("starting_modifiers", []))
	for status_variant in raw_statuses:
		if not (status_variant is Dictionary):
			continue
		var status_seed: Dictionary = status_variant.duplicate(true)
		var status_id := str(status_seed.get("status_id", status_seed.get("template_id", "")))
		if status_id.is_empty():
			continue
		normalized_statuses.append({
			"status_id": status_id,
			"stacks": max(int(status_seed.get("stacks", 0)), 0),
			"source": status_seed.get("source", {}).duplicate(true),
			"remaining_triggers": int(status_seed.get("remaining_triggers", status_seed.get("trigger_count", -1))),
		})
	return normalized_statuses


func _create_empty_status_runtime() -> Dictionary:
	return {
		"entries": [],
	}


func _get_unit_status_runtime(unit_id: String) -> Dictionary:
	if unit_id == str(player_unit.get("unit_id", "player")):
		if not player_unit.has("status_runtime"):
			player_unit["status_runtime"] = _create_empty_status_runtime()
		return player_unit.get("status_runtime", _create_empty_status_runtime())

	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return _create_empty_status_runtime()
	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	if not enemy.has("status_runtime"):
		enemy["status_runtime"] = _create_empty_status_runtime()
		enemy_units[enemy_index] = enemy
	return enemy_units[enemy_index].get("status_runtime", _create_empty_status_runtime())


func _is_enemy_targetable(enemy: Dictionary) -> bool:
	if not bool(enemy.get("alive", false)):
		return false
	if not bool(enemy.get("can_be_targeted", true)):
		return false
	var row_index := int(enemy.get("row_index", -1))
	var column_index := int(enemy.get("column_index", -1))
	if row_index < 1 or row_index > BattleRules.ENEMY_FIELD_ROWS:
		return false
	if column_index < 1 or column_index > BattleRules.ENEMY_FIELD_COLUMNS:
		return false
	return true


func _build_draw_pile() -> void:
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	exhaust_pile.clear()

	for card_instance in battle_request.get("player_deck", []):
		draw_pile.append(card_instance.duplicate(true))
	draw_pile.shuffle()


func _assign_initial_enemy_intents() -> void:
	for enemy_index in range(enemy_units.size()):
		_assign_next_enemy_intent(enemy_index)


func _assign_next_enemy_intent(enemy_index: int) -> void:
	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	if not bool(enemy.get("alive", true)):
		enemy["current_intent"] = {}
		enemy_units[enemy_index] = enemy
		return

	var intent_cycle: Array = enemy.get("intent_cycle", [])
	if intent_cycle.is_empty():
		enemy["current_intent"] = {
			"type": "idle",
			"value": 0,
			"label": "Idle",
		}
		enemy_units[enemy_index] = enemy
		return

	var next_intent_index := int(enemy.get("next_intent_index", 0))
	var intent_template: Dictionary = intent_cycle[next_intent_index % intent_cycle.size()].duplicate(true)
	enemy["current_intent"] = intent_template
	enemy["next_intent_index"] = (next_intent_index + 1) % intent_cycle.size()
	enemy_units[enemy_index] = enemy


func _apply_initial_statuses() -> void:
	for status_seed in player_unit.get("starting_statuses", []):
		var player_runtime_data := {}
		if int(status_seed.get("remaining_triggers", -1)) >= 0:
			player_runtime_data["remaining_triggers"] = int(status_seed.get("remaining_triggers", -1))
		status_service.add_status(
			str(player_unit.get("unit_id", "player")),
			str(status_seed.get("status_id", "")),
			max(int(status_seed.get("stacks", 0)), 0),
			status_seed.get("source", {}),
			player_runtime_data
		)

	for enemy in enemy_units:
		for status_seed in enemy.get("starting_statuses", []):
			var enemy_runtime_data := {}
			if int(status_seed.get("remaining_triggers", -1)) >= 0:
				enemy_runtime_data["remaining_triggers"] = int(status_seed.get("remaining_triggers", -1))
			status_service.add_status(
				str(enemy.get("unit_id", "")),
				str(status_seed.get("status_id", "")),
				max(int(status_seed.get("stacks", 0)), 0),
				status_seed.get("source", {}),
				enemy_runtime_data
			)


func _start_player_turn(is_first_turn := false) -> void:
	if is_battle_finished():
		return

	state_machine.transition_to(BattleRules.STATE_TURN_START, "player_turn_start")
	if not is_first_turn:
		_clear_block_for_unit(str(player_unit.get("unit_id", "player")))

	append_logic_log("Turn %s starts for player." % turn_number)
	event_bus.dispatch_event(
		self,
		BattleRules.EVENT_ON_TURN_START,
		BattleRules.PHASE_AFTER,
		{
			"unit_id": str(player_unit.get("unit_id", "player")),
			"source_unit_id": str(player_unit.get("unit_id", "player")),
			"turn_number": turn_number,
			"side": BattleRules.SIDE_PLAYER,
		}
	)
	resolve_commands(BattleRules.STATE_TURN_START, "player_turn_start_hooks")
	if is_battle_finished():
		return

	queue_command(ModifyEnergyCommand.new().setup_energy(
		str(player_unit.get("unit_id", "player")),
		get_player_max_spirit_qi(),
		"set",
		{
			"debug_label": "reset_player_spirit_qi",
		}
	))
	queue_command(DrawCardCommand.new().setup_draw(
		str(player_unit.get("unit_id", "player")),
		int(battle_config.get("cards_per_turn", 5)),
		{
			"debug_label": "draw_turn_cards",
		}
	))
	resolve_commands(BattleRules.STATE_TURN_START, "player_turn_start_commands")
	if is_battle_finished():
		return

	state_machine.transition_to(BattleRules.STATE_PLAYER_ACTION_WINDOW, "player_turn_ready")
	snapshot_invalidated.emit()


func _run_enemy_turn() -> void:
	if is_battle_finished():
		return

	state_machine.transition_to(BattleRules.STATE_ENEMY_TURN, "enemy_turn_start")
	_clear_enemy_block_for_new_turn()

	for enemy_index in range(enemy_units.size()):
		var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
		if not bool(enemy.get("alive", true)):
			continue

		event_bus.dispatch_event(
			self,
			BattleRules.EVENT_ON_TURN_START,
			BattleRules.PHASE_AFTER,
			{
				"unit_id": str(enemy.get("unit_id", "")),
				"source_unit_id": str(enemy.get("unit_id", "")),
				"turn_number": turn_number,
				"side": BattleRules.SIDE_ENEMY,
			}
		)
		resolve_commands(BattleRules.STATE_ENEMY_TURN, "enemy_turn_start_hooks")
		if is_battle_finished():
			return

		_queue_enemy_intent(enemy)
		resolve_commands(BattleRules.STATE_ENEMY_TURN, "enemy_intent_resolution")
		if is_battle_finished():
			return

		event_bus.dispatch_event(
			self,
			BattleRules.EVENT_ON_TURN_END,
			BattleRules.PHASE_AFTER,
			{
				"unit_id": str(enemy.get("unit_id", "")),
				"source_unit_id": str(enemy.get("unit_id", "")),
				"turn_number": turn_number,
				"side": BattleRules.SIDE_ENEMY,
			}
		)
		resolve_commands(BattleRules.STATE_ENEMY_TURN, "enemy_turn_end_hooks")
		if is_battle_finished():
			return

	for enemy_index in range(enemy_units.size()):
		_assign_next_enemy_intent(enemy_index)

	state_machine.transition_to(BattleRules.STATE_ROUND_CLEANUP, "enemy_turn_cleanup")
	turn_number += 1
	_start_player_turn(false)


func _queue_enemy_intent(enemy: Dictionary) -> void:
	var intent: Dictionary = enemy.get("current_intent", {}).duplicate(true)
	var intent_type := str(intent.get("type", "idle"))
	var intent_value := int(intent.get("value", 0))
	match intent_type:
		"attack":
			append_logic_log("%s uses intent: attack %s." % [str(enemy.get("display_name", "Enemy")), intent_value])
			queue_command(DealDamageCommand.new().setup_damage(
				str(enemy.get("unit_id", "")),
				str(player_unit.get("unit_id", "player")),
				intent_value,
				{
					"payload": {
						"damage_kind": "enemy_intent",
						"debug_label": str(intent.get("label", "Enemy Attack")),
					},
					"debug_label": "enemy_attack_intent",
				}
			))
		"defend":
			append_logic_log("%s uses intent: defend %s." % [str(enemy.get("display_name", "Enemy")), intent_value])
			queue_command(GainBlockCommand.new().setup_block(
				str(enemy.get("unit_id", "")),
				intent_value,
				{
					"source_unit_id": str(enemy.get("unit_id", "")),
					"debug_label": "enemy_defend_intent",
				}
			))
		_:
			append_logic_log("%s waits." % str(enemy.get("display_name", "Enemy")))


func _queue_action_sequence(actions: Array, execution_context: Dictionary) -> void:
	for action_index in range(actions.size() - 1, -1, -1):
		var command = _build_command_from_action(actions[action_index], execution_context)
		if command != null:
			queue_command(command)


func _build_command_from_action(action_data: Dictionary, execution_context: Dictionary):
	var action_type := str(action_data.get("action", ""))
	var source_unit_id := str(execution_context.get("source_unit_id", ""))
	var resolve_target_on_execute := bool(action_data.get("resolve_target_on_execute", false))
	var target_unit_id := ""
	if not resolve_target_on_execute:
		target_unit_id = _resolve_action_target(action_data, execution_context)
		if target_unit_id.is_empty():
			append_logic_log("Skip %s because no valid target was resolved." % action_type)
			return null

	match action_type:
		"deal_damage":
			var damage_payload := {
				"damage_kind": str(action_data.get("damage_kind", execution_context.get("effect_id", ""))),
				"card_instance_id": str(execution_context.get("card_instance_id", "")),
				"card_template_id": str(execution_context.get("card_template_id", "")),
				"debug_label": str(execution_context.get("debug_label", action_type)),
				"hit_index": int(action_data.get("hit_index", 0)),
			}
			if resolve_target_on_execute:
				damage_payload["target_rule_id"] = str(action_data.get("target_rule_id", execution_context.get("target_rule_id", "")))
			return DealDamageCommand.new().setup_damage(
				source_unit_id,
				target_unit_id,
				int(action_data.get("amount", 0)),
				{
					"payload": damage_payload,
					"debug_label": "card_deal_damage",
				}
			)
		"heal":
			return HealCommand.new().setup_heal(
				target_unit_id,
				int(action_data.get("amount", 0)),
				{
					"source": {
						"unit_id": source_unit_id,
					},
					"debug_label": "card_heal",
				}
			)
		"gain_block":
			return GainBlockCommand.new().setup_block(
				target_unit_id,
				int(action_data.get("amount", 0)),
				{
					"source_unit_id": source_unit_id,
					"debug_label": "card_gain_block",
				}
			)
		"draw_card":
			return DrawCardCommand.new().setup_draw(
				target_unit_id,
				int(action_data.get("amount", 0)),
				{
					"debug_label": "card_draw",
				}
			)
		"modify_energy":
			return ModifyEnergyCommand.new().setup_energy(
				target_unit_id,
				int(action_data.get("amount", 0)),
				str(action_data.get("mode", "add")),
				{
					"source": {
						"unit_id": source_unit_id,
					},
					"debug_label": "card_modify_energy",
				}
			)
		"apply_status":
			return ApplyStatusCommand.new().setup_status(
				target_unit_id,
				str(action_data.get("status_id", action_data.get("modifier_template_id", ""))),
				int(action_data.get("stacks", 0)),
				{
					"source": {
						"unit_id": source_unit_id,
					},
					"runtime_data": action_data.get("runtime_data", action_data.get("duration_policy", {})),
					"debug_label": "card_apply_status",
				}
			)
		"remove_status":
			return RemoveStatusCommand.new().setup_remove(
				target_unit_id,
				str(action_data.get("status_id", action_data.get("modifier_template_id", ""))),
				{
					"source": {
						"unit_id": source_unit_id,
					},
					"debug_label": "card_remove_status",
				}
			)
		_:
			append_logic_log("Unknown action descriptor: %s" % action_type)
			return null


func _resolve_action_target(action_data: Dictionary, execution_context: Dictionary) -> String:
	if action_data.has("target_unit_id"):
		var explicit_target_unit_id := str(action_data.get("target_unit_id", ""))
		if not explicit_target_unit_id.is_empty():
			return explicit_target_unit_id

	var target_rule_id := str(action_data.get("target_rule_id", execution_context.get("target_rule_id", "")))
	if not target_rule_id.is_empty():
		var selection_result: Dictionary = target_selector_registry.select_target(target_rule_id, self, {
			"source_unit_id": str(execution_context.get("source_unit_id", "")),
			"card_template_id": str(execution_context.get("card_template_id", "")),
			"card_instance_id": str(execution_context.get("card_instance_id", "")),
			"debug_label": str(execution_context.get("debug_label", action_data.get("action", "action"))),
		})
		return str(selection_result.get("target_unit_id", ""))

	var target_type := str(action_data.get("target", "target"))
	match target_type:
		"self":
			return str(execution_context.get("source_unit_id", ""))
		"selected_enemy", "enemy", "target":
			return str(execution_context.get("target_unit_id", _get_selected_enemy_unit_id()))
		"player":
			return str(player_unit.get("unit_id", "player"))
		_:
			return str(execution_context.get("target_unit_id", ""))


func _clear_block_for_unit(unit_id: String) -> void:
	if unit_id == str(player_unit.get("unit_id", "player")):
		if int(player_unit.get("block", 0)) > 0:
			append_logic_log("%s block is cleared." % get_unit_display_name(unit_id))
		player_unit["block"] = 0
		return

	var enemy_index := _find_enemy_index(unit_id)
	if enemy_index == -1:
		return
	var enemy: Dictionary = enemy_units[enemy_index].duplicate(true)
	if int(enemy.get("block", 0)) > 0:
		append_logic_log("%s block is cleared." % str(enemy.get("display_name", "Enemy")))
	enemy["block"] = 0
	enemy_units[enemy_index] = enemy


func _clear_enemy_block_for_new_turn() -> void:
	for enemy in enemy_units:
		_clear_block_for_unit(str(enemy.get("unit_id", "")))


func _shuffle_discard_into_draw_pile() -> void:
	if discard_pile.is_empty():
		return
	while not discard_pile.is_empty():
		draw_pile.append(discard_pile.pop_back())
	draw_pile.shuffle()
	append_logic_log("Discard pile was shuffled into draw pile.")


func _get_selected_enemy_unit_id() -> String:
	if selected_enemy_id.is_empty():
		_ensure_selected_enemy()
	return selected_enemy_id


func _ensure_selected_enemy() -> void:
	if not selected_enemy_id.is_empty():
		var existing_index := _find_enemy_index(selected_enemy_id)
		if existing_index != -1 and _is_enemy_targetable(enemy_units[existing_index]):
			return
	for enemy in enemy_units:
		if _is_enemy_targetable(enemy):
			selected_enemy_id = str(enemy.get("unit_id", ""))
			return
	selected_enemy_id = ""


func _find_enemy_index(unit_id: String) -> int:
	for enemy_index in range(enemy_units.size()):
		if str(enemy_units[enemy_index].get("unit_id", "")) == unit_id:
			return enemy_index
	return -1


func _find_hand_index(instance_id: String) -> int:
	for hand_index in range(hand.size()):
		if str(hand[hand_index].get("instance_id", "")) == instance_id:
			return hand_index
	return -1


func _find_card_in_zone(zone_cards: Array, card_instance_id: String) -> int:
	for card_index in range(zone_cards.size()):
		if str(zone_cards[card_index].get("instance_id", "")) == card_instance_id:
			return card_index
	return -1


func _get_zone_reference(zone_name: String) -> Array:
	match zone_name:
		BattleRules.ZONE_DRAW:
			return draw_pile
		BattleRules.ZONE_HAND:
			return hand
		BattleRules.ZONE_DISCARD:
			return discard_pile
		BattleRules.ZONE_EXHAUST:
			return exhaust_pile
		_:
			return []


func _build_hand_view_models() -> Array:
	var view_models: Array = []
	var card_library: Node = _get_card_library()
	for card_instance in hand:
		var view_model: Dictionary = card_library.build_card_view_model(card_instance, false)
		if view_model.is_empty():
			continue
		view_model["playable"] = _can_play_card(view_model)
		view_models.append(view_model)
	return view_models


func _can_play_card(card_view_model: Dictionary) -> bool:
	if state_machine.get_state() != BattleRules.STATE_PLAYER_ACTION_WINDOW:
		return false
	if int(card_view_model.get("cost", 0)) > int(player_unit.get("energy", 0)):
		return false
	if str(card_view_model.get("card_type", "")) == "attack":
		if str(card_view_model.get("target_rule_id", "")).is_empty() and _get_selected_enemy_unit_id().is_empty():
			return false
	return true


func _duplicate_enemy_units() -> Array:
	var duplicated_units: Array = []
	for enemy in enemy_units:
		var duplicated_enemy: Dictionary = enemy.duplicate(true)
		duplicated_enemy["status_view_models"] = status_service.build_status_view_models(str(enemy.get("unit_id", "")))
		duplicated_units.append(duplicated_enemy)
	return duplicated_units


func _check_battle_end() -> bool:
	if int(player_unit.get("current_hp", 0)) <= 0:
		_finalize_battle("defeat", "Battle Defeat")
		return true
	if get_alive_enemy_count() <= 0:
		_finalize_battle("victory", "Battle Victory")
		return true
	return false


func _finalize_battle(result: String, message: String) -> void:
	if _battle_finished_emitted:
		return
	state_machine.transition_to(BattleRules.STATE_BATTLE_END, "battle_finished")
	battle_result = result
	result_message = message
	_battle_finished_emitted = true
	append_logic_log(message)
	battle_finished.emit(result, {
		"turn_number": turn_number,
		"result_message": message,
	})
	snapshot_invalidated.emit()


func _on_state_changed(_previous_state: String, _next_state: String, _reason: String) -> void:
	snapshot_invalidated.emit()


func _on_stack_changed(_stack_size: int) -> void:
	snapshot_invalidated.emit()


func _get_card_library() -> Node:
	return _dependencies.get("card_library", null)


func _get_card_effect_registry() -> Node:
	return _dependencies.get("card_effect_registry", null)


func _get_enemy_library() -> Node:
	return _dependencies.get("enemy_library", null)
