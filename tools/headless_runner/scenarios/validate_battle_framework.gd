extends SceneTree

const BattleContext = preload("res://scripts/battle/core/battle_context.gd")
const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const HeartbeatReporter = preload("res://tools/headless_runner/heartbeat_reporter.gd")
const PlayerRuntimeScript = preload("res://autoload/player_runtime.gd")
const EquipmentServiceScript = preload("res://autoload/equipment_service.gd")
const CardLibraryScript = preload("res://autoload/card_library.gd")
const CardEffectRegistryScript = preload("res://autoload/card_effect_registry.gd")
const EnemyLibraryScript = preload("res://autoload/enemy_library_runtime.gd")
const ItemLibraryScript = preload("res://autoload/item_library.gd")
const ItemContainerServiceScript = preload("res://autoload/item_container_service.gd")
const EquipmentEffectRegistryScript = preload("res://autoload/equipment_effect_registry.gd")
const ItemSlotScene = preload("res://scenes/items/item_slot.tscn")
const ItemContainerOverlayScene = preload("res://scenes/items/item_container_overlay.tscn")

var reporter := HeartbeatReporter.new()


func _init() -> void:
	reporter.configure_from_user_args(OS.get_cmdline_user_args())
	call_deferred("_execute_validation")


func _execute_validation() -> void:
	var error_message: String = await _run_validation()
	if error_message.is_empty():
		reporter.mark_stage("stage_12_shutdown", {})
		reporter.finish("success", {
			"result_token": "BATTLE_FRAMEWORK_VALIDATION_OK",
			"last_stage": "stage_12_shutdown",
		})
		print("BATTLE_FRAMEWORK_VALIDATION_OK")
		quit(0)
		return

	reporter.finish("script_error", {
		"message": error_message,
		"last_stage": reporter.get_current_stage(),
	})
	printerr("BATTLE_FRAMEWORK_VALIDATION_FAILED: %s" % error_message)
	quit(1)


func _run_validation() -> String:
	reporter.mark_stage("stage_01_boot", {
		"script": "validate_battle_framework",
	})
	var autoload_error := _ensure_runtime_nodes()
	if not autoload_error.is_empty():
		return autoload_error

	reporter.mark_stage("stage_02_prepare_runtime", {})
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var equipment_service: Node = _root().get_node("EquipmentService")
	var card_effect_registry: Node = _root().get_node("CardEffectRegistry")
	var equipment_effect_registry: Node = _root().get_node("EquipmentEffectRegistry")
	card_effect_registry._register_effects()
	equipment_effect_registry._register_effects()
	player_runtime.start_new_game()
	var starting_state_result := _run_starting_state_validation(player_runtime)
	if not starting_state_result.get("ok", false):
		return str(starting_state_result.get("message", "Starting state validation failed."))
	reporter.heartbeat("", starting_state_result.get("details", {}))

	reporter.mark_stage("stage_03_create_context", {})
	var spirit_qi_validation_result := _run_spirit_qi_validation(player_runtime, equipment_service)
	if not spirit_qi_validation_result.get("ok", false):
		return str(spirit_qi_validation_result.get("message", "Spirit qi validation failed."))
	reporter.heartbeat("", spirit_qi_validation_result.get("details", {}))

	player_runtime.start_new_game()
	var add_grant_weapon_result: Dictionary = equipment_service.add_item_to_bag("card_grant_test_blade")
	if not bool(add_grant_weapon_result.get("ok", false)):
		return "Failed to add card_grant_test_blade to the bag for grant validation."
	var grant_weapon: Dictionary = _find_item_instance_by_template(player_runtime, "card_grant_test_blade")
	if grant_weapon.is_empty():
		return "Missing card_grant_test_blade instance."
	var equip_result: Dictionary = equipment_service.auto_equip_item(str(grant_weapon.get("instance_id", "")))
	if not bool(equip_result.get("ok", false)):
		return "Failed to equip card_grant_test_blade: %s" % str(equip_result.get("message", "unknown"))

	var grant_source := _build_source(
		"equipment",
		"card_grant_test_blade",
		str(grant_weapon.get("instance_id", "")),
		"grant_greatsword_smash"
	)
	var granted_smash: Dictionary = player_runtime.get_first_card_by_source("greatsword_smash", grant_source)
	if granted_smash.is_empty():
		return "Equipping card_grant_test_blade did not grant greatsword_smash."

	reporter.mark_stage("stage_04_register_hooks", {
		"granted_card_instance_id": str(granted_smash.get("instance_id", "")),
	})
	var primary_context_result := _run_primary_battle_validation(player_runtime, granted_smash)
	if not primary_context_result.get("ok", false):
		return str(primary_context_result.get("message", "Primary battle validation failed."))
	reporter.heartbeat("", primary_context_result.get("details", {}))

	reporter.mark_stage("stage_05_parse_effects", {})
	var map_entry_result: Dictionary = await _run_map_entry_validation()
	if not map_entry_result.get("ok", false):
		return str(map_entry_result.get("message", "Map entry validation failed."))
	reporter.heartbeat("", map_entry_result.get("details", {}))

	reporter.mark_stage("stage_06_push_command", {})
	var linkage_validation_result := _run_card_linkage_validation()
	if not linkage_validation_result.get("ok", false):
		return str(linkage_validation_result.get("message", "Card linkage validation failed."))
	reporter.heartbeat("", linkage_validation_result.get("details", {}))

	reporter.mark_stage("stage_07_expand_equipment_cards", {})
	var equipment_expansion_validation_result := _run_equipment_expansion_validation()
	if not equipment_expansion_validation_result.get("ok", false):
		return str(equipment_expansion_validation_result.get("message", "Equipment expansion validation failed."))
	reporter.heartbeat("", equipment_expansion_validation_result.get("details", {}))

	reporter.mark_stage("stage_08_validate_formal_cards", {})
	var formal_card_validation_result := _run_formal_card_template_validation()
	if not formal_card_validation_result.get("ok", false):
		return str(formal_card_validation_result.get("message", "Formal card template validation failed."))
	reporter.heartbeat("", formal_card_validation_result.get("details", {}))

	reporter.mark_stage("stage_09_validate_container_runtime", {})
	var container_runtime_validation_result := _run_container_runtime_validation()
	if not container_runtime_validation_result.get("ok", false):
		return str(container_runtime_validation_result.get("message", "Container runtime validation failed."))
	reporter.heartbeat("", container_runtime_validation_result.get("details", {}))

	reporter.mark_stage("stage_10_resolve_first_command", {})
	player_runtime.start_new_game()
	var poison_context_result := _run_poison_validation(player_runtime)
	if not poison_context_result.get("ok", false):
		return str(poison_context_result.get("message", "Unified status validation failed."))
	reporter.heartbeat("", poison_context_result.get("details", {}))

	reporter.mark_stage("stage_11_verify_cleanup", {})
	return ""


func _run_primary_battle_validation(player_runtime: Node, granted_smash: Dictionary) -> Dictionary:
	var slash_cards: Array = _find_card_instances_by_template(player_runtime, "slash", 3)
	var shield_card: Dictionary = _find_card_instance_by_template(player_runtime, "energy_shield")
	if slash_cards.size() < 3 or shield_card.is_empty():
		return {
			"ok": false,
			"message": "Missing slash or energy_shield test card.",
		}

	var request := {
		"battle_name": "Battle Framework 5x5 Standard Attack Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [slash_cards[0], slash_cards[1], shield_card, granted_smash, slash_cards[2]],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Near Guard A",
				"max_hp": 6,
				"position": {
					"row_index": 2,
					"column_index": 1,
				},
			},
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Near Guard B",
				"max_hp": 6,
				"position": {
					"row_index": 4,
					"column_index": 1,
				},
			},
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Mid Guard",
				"max_hp": 15,
				"position": {
					"row_index": 3,
					"column_index": 2,
				},
			},
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Far Guard",
				"max_hp": 6,
				"position": {
					"row_index": 3,
					"column_index": 3,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 5,
			"max_hand_size": 10,
			"battle_name": "Battle Framework 5x5 Standard Attack Validation",
		},
	}
	request["player"]["starting_statuses"] = [
		{
			"status_id": "strength",
			"stacks": 2,
			"source": {
				"unit_id": "player",
			},
		},
	]

	var battle_context = _create_battle_context(request)
	if battle_context == null:
		return {
			"ok": false,
			"message": "Failed to create primary battle context.",
		}
	if str(battle_context.state_machine.get_state()) != "player_action_window":
		return {
			"ok": false,
			"message": "Battle did not enter player_action_window.",
		}
	var snapshot: Dictionary = battle_context.build_ui_snapshot()
	if int(snapshot.get("player_field_spec", {}).get("rows", 0)) != 1:
		return {
			"ok": false,
			"message": "Player field row spec should be 1.",
		}
	if int(snapshot.get("player_field_spec", {}).get("columns", 0)) != 1:
		return {
			"ok": false,
			"message": "Player field column spec should be 1.",
		}
	if int(snapshot.get("enemy_field_spec", {}).get("rows", 0)) != 5:
		return {
			"ok": false,
			"message": "Enemy field row spec should be 5.",
		}
	if int(snapshot.get("enemy_field_spec", {}).get("columns", 0)) != 5:
		return {
			"ok": false,
			"message": "Enemy field column spec should be 5.",
		}
	if _count_alive_enemies_in_column(battle_context, 1) != 2:
		return {
			"ok": false,
			"message": "Column 1 should start with 2 enemies.",
		}
	if _count_alive_enemies_in_column(battle_context, 2) != 1:
		return {
			"ok": false,
			"message": "Column 2 should start with 1 enemy.",
		}
	if _count_alive_enemies_in_column(battle_context, 3) != 1:
		return {
			"ok": false,
			"message": "Column 3 should start with 1 enemy.",
		}
	if battle_context.get_first_non_empty_enemy_column() != 1:
		return {
			"ok": false,
			"message": "Initial first non-empty column should be 1.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 100:
		return {
			"ok": false,
			"message": "Primary battle should start with 100 spirit qi.",
		}

	var shield_play_result: Dictionary = _play_card_by_template(battle_context, "energy_shield")
	if not bool(shield_play_result.get("ok", false)):
		return shield_play_result
	if int(battle_context.player_unit.get("block", 0)) != 5:
		return {
			"ok": false,
			"message": "energy_shield did not grant 5 block.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 70:
		return {
			"ok": false,
			"message": "energy_shield should leave the player at 70 spirit qi.",
		}

	var slash_play_result: Dictionary = _play_card_by_template(battle_context, "slash")
	if not bool(slash_play_result.get("ok", false)):
		return slash_play_result
	if _count_alive_enemies_in_column(battle_context, 1) != 1:
		return {
			"ok": false,
			"message": "First slash should only remove one enemy from column 1.",
		}
	if battle_context.get_first_non_empty_enemy_column() != 1:
		return {
			"ok": false,
			"message": "Column 1 should still be the first non-empty column after first slash.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 40:
		return {
			"ok": false,
			"message": "First slash should leave the player at 40 spirit qi.",
		}

	var second_slash_play_result: Dictionary = _play_card_by_template(battle_context, "slash")
	if not bool(second_slash_play_result.get("ok", false)):
		return second_slash_play_result
	if _count_alive_enemies_in_column(battle_context, 1) != 0:
		return {
			"ok": false,
			"message": "Second slash should clear column 1.",
		}
	if battle_context.get_first_non_empty_enemy_column() != 2:
		return {
			"ok": false,
			"message": "Column 2 should become the first non-empty column after column 1 is cleared.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 10:
		return {
			"ok": false,
			"message": "Second slash should leave the player at 10 spirit qi.",
		}

	var smash_play_result: Dictionary = _play_card_by_template(battle_context, "greatsword_smash")
	if not bool(smash_play_result.get("ok", false)):
		return smash_play_result
	if _count_alive_enemies_in_column(battle_context, 2) != 0:
		return {
			"ok": false,
			"message": "greatsword_smash should clear column 2.",
		}
	if battle_context.get_first_non_empty_enemy_column() != 3:
		return {
			"ok": false,
			"message": "Column 3 should become the first non-empty column after greatsword_smash.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 5:
		return {
			"ok": false,
			"message": "greatsword_smash should leave the player at 5 spirit qi.",
		}

	var insufficient_slash_result: Dictionary = _play_card_by_template(battle_context, "slash")
	if bool(insufficient_slash_result.get("ok", true)):
		return {
			"ok": false,
			"message": "slash should fail when the player only has 5 spirit qi left.",
		}
	if str(insufficient_slash_result.get("message", "")) != "灵气不足。":
		return {
			"ok": false,
			"message": "slash should report 灵气不足。 when the player lacks spirit qi.",
		}

	battle_context.end_player_turn()
	if int(battle_context.turn_number) != 2:
		return {
			"ok": false,
			"message": "Battle should advance to turn 2 after ending the first turn.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 100:
		return {
			"ok": false,
			"message": "Player spirit qi should reset to 100 at the start of the next turn.",
		}

	var third_slash_play_result: Dictionary = _play_card_by_template(battle_context, "slash")
	if not bool(third_slash_play_result.get("ok", false)):
		return third_slash_play_result
	if not battle_context.is_battle_finished():
		return {
			"ok": false,
			"message": "Battle should finish after the final slash on column 3.",
		}
	if str(battle_context.battle_result) != "victory":
		return {
			"ok": false,
			"message": "Battle result should be victory.",
		}
	if battle_context.get_first_non_empty_enemy_column() != 0:
		return {
			"ok": false,
			"message": "No column should remain occupied after victory.",
		}
	if not _event_history_contains(battle_context, "before_damage_calculate"):
		return {
			"ok": false,
			"message": "Battle event history is missing before_damage_calculate.",
		}
	if not _event_history_contains(battle_context, "after_damage_applied"):
		return {
			"ok": false,
			"message": "Battle event history is missing after_damage_applied.",
		}
	if not _logic_log_contains(battle_context, "检查第 1 列"):
		return {
			"ok": false,
			"message": "Standard attack log is missing the column scan trace.",
		}

	return {
		"ok": true,
		"details": {
			"primary_battle_result": str(battle_context.battle_result),
			"primary_event_count": battle_context.event_history.size(),
			"primary_trace_count": battle_context.command_trace.size(),
			"final_enemy_alive_count": battle_context.get_alive_enemy_count(),
			"final_first_non_empty_column": battle_context.get_first_non_empty_enemy_column(),
			"primary_turn_count": int(battle_context.turn_number),
			"primary_final_spirit_qi": int(battle_context.player_unit.get("energy", 0)),
		},
	}


func _run_starting_state_validation(player_runtime: Node) -> Dictionary:
	var slash_cards: Array = _find_card_instances_by_template(player_runtime, "slash")
	var shield_cards: Array = _find_card_instances_by_template(player_runtime, "energy_shield")
	var all_cards: Array = player_runtime.get_owned_card_instances()
	if slash_cards.size() != 5 or shield_cards.size() != 5 or all_cards.size() != 10:
		return {
			"ok": false,
			"message": "Expected starting loadout to be 5 slash + 5 energy_shield.",
		}
	if _count_non_empty_bag_slots(player_runtime) != 0:
		return {
			"ok": false,
			"message": "Starting bag should not contain legacy demo items.",
		}
	for slot_id in player_runtime.get_equipped_slot_ids():
		if not player_runtime.get_equipped_slot_instance_id(slot_id).is_empty():
			return {
				"ok": false,
				"message": "Starting equipment should not contain legacy demo items.",
			}

	var container_id := "zhongzhou_linkage_test_chest"
	if not player_runtime.has_external_container(container_id):
		return {
			"ok": false,
			"message": "Starting runtime is missing the Zhongzhou linkage chest container.",
		}
	var chest_entries: Array = _root().get_node("ItemContainerService").get_container_slot_view_models(container_id)
	var chest_templates: Array = _collect_templates_from_entries(chest_entries)
	var expected_chest_templates := [
		"linkage_test_sword",
		"linkage_test_shield",
		"whirlwind_boots",
		"cold_spirit_jade",
		"erlang_sword",
	]
	if not _same_string_set(chest_templates, expected_chest_templates):
		return {
			"ok": false,
			"message": "Starting linkage chest should contain the full linkage equipment set.",
		}

	var item_slot: Control = ItemSlotScene.instantiate()
	_root().add_child(item_slot)

	var input_validation_result := _validate_item_slot_input_capture(item_slot)
	item_slot.queue_free()
	if not input_validation_result.get("ok", false):
		return input_validation_result

	var overlay_validation_result := _validate_item_container_overlay(player_runtime, container_id)
	if not overlay_validation_result.get("ok", false):
		return overlay_validation_result

	return {
		"ok": true,
		"details": {
			"owned_cards": all_cards.size(),
			"owned_items": player_runtime.get_owned_item_instances().size(),
			"starting_bag_count": _count_non_empty_bag_slots(player_runtime),
			"starting_slash_count": slash_cards.size(),
			"starting_energy_shield_count": shield_cards.size(),
			"starting_chest_item_count": chest_templates.size(),
			"item_slot_root_mouse_filter": int(item_slot.mouse_filter),
		},
	}


func _run_spirit_qi_validation(player_runtime: Node, equipment_service: Node) -> Dictionary:
	var card_library: Node = _root().get_node("CardLibrary")
	var expected_costs := {
		"slash": 30,
		"energy_shield": 30,
		"greatsword_smash": 5,
		"test_shield_guard": 5,
	}
	for template_id in expected_costs.keys():
		var template: Dictionary = card_library.get_template(str(template_id))
		if template.is_empty():
			return {
				"ok": false,
				"message": "Missing card template %s for spirit qi validation." % str(template_id),
			}
		if int(template.get("cost", -1)) != int(expected_costs.get(template_id, -1)):
			return {
				"ok": false,
				"message": "Card template %s has the wrong spirit qi cost." % str(template_id),
			}

	var add_sword_result: Dictionary = equipment_service.add_item_to_bag("linkage_test_sword")
	if not bool(add_sword_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to add linkage_test_sword for spirit qi validation.",
		}
	var add_shield_result: Dictionary = equipment_service.add_item_to_bag("linkage_test_shield")
	if not bool(add_shield_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to add linkage_test_shield for spirit qi validation.",
		}

	var sword_instance: Dictionary = player_runtime.get_item_instance(str(add_sword_result.get("payload", {}).get("instance_id", "")))
	var shield_instance: Dictionary = player_runtime.get_item_instance(str(add_shield_result.get("payload", {}).get("instance_id", "")))
	if sword_instance.is_empty() or shield_instance.is_empty():
		return {
			"ok": false,
			"message": "Missing linkage equipment instances for spirit qi validation.",
		}

	var sword_equip_result: Dictionary = equipment_service.auto_equip_item(str(sword_instance.get("instance_id", "")))
	if not bool(sword_equip_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to equip linkage_test_sword for spirit qi validation.",
		}
	var shield_equip_result: Dictionary = equipment_service.auto_equip_item(str(shield_instance.get("instance_id", "")))
	if not bool(shield_equip_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to equip linkage_test_shield for spirit qi validation.",
		}

	var sword_source := _build_source("equipment", "linkage_test_sword", str(sword_instance.get("instance_id", "")), "grant_greatsword_smash")
	var shield_source := _build_source("equipment", "linkage_test_shield", str(shield_instance.get("instance_id", "")), "grant_test_shield_guard")
	var granted_smash: Dictionary = player_runtime.get_first_card_by_source("greatsword_smash", sword_source)
	var granted_guard: Dictionary = player_runtime.get_first_card_by_source("test_shield_guard", shield_source)
	if granted_smash.is_empty() or granted_guard.is_empty():
		return {
			"ok": false,
			"message": "Equipped linkage gear did not grant the expected battle cards.",
		}

	var slash_card: Dictionary = _find_card_instance_by_template(player_runtime, "slash")
	var shield_card: Dictionary = _find_card_instance_by_template(player_runtime, "energy_shield")
	if slash_card.is_empty() or shield_card.is_empty():
		return {
			"ok": false,
			"message": "Missing base slash or energy_shield card for spirit qi validation.",
		}

	var request := {
		"battle_name": "Spirit Qi Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [slash_card, shield_card, granted_smash, granted_guard],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Spirit Qi Dummy",
				"max_hp": 100,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 4,
			"max_hand_size": 10,
			"battle_name": "Spirit Qi Validation",
		},
	}

	var battle_context = _create_battle_context(request)
	if battle_context == null:
		return {
			"ok": false,
			"message": "Failed to create spirit qi battle context.",
		}

	var opening_snapshot: Dictionary = battle_context.build_ui_snapshot()
	if str(opening_snapshot.get("resource_label", "")) != "灵气":
		return {
			"ok": false,
			"message": "Battle snapshot should expose 灵气 as the resource label.",
		}
	if int(opening_snapshot.get("current_spirit_qi", 0)) != 100 or int(opening_snapshot.get("max_spirit_qi", 0)) != 100:
		return {
			"ok": false,
			"message": "Battle should open at 100/100 spirit qi.",
		}
	for template_id in expected_costs.keys():
		if _find_hand_view_model_cost(opening_snapshot.get("hand_view_models", []), str(template_id)) != int(expected_costs.get(template_id, -1)):
			return {
				"ok": false,
				"message": "Hand view model cost for %s does not match the spirit qi template cost." % str(template_id),
			}

	battle_context.modify_unit_energy("player", 29, "set")
	var slash_denied_result := _assert_spirit_qi_denied_play(battle_context, "slash", 29)
	if not bool(slash_denied_result.get("ok", false)):
		return slash_denied_result

	battle_context.modify_unit_energy("player", 100, "set")
	var slash_play_result: Dictionary = _play_card_by_template(battle_context, "slash")
	if not bool(slash_play_result.get("ok", false)):
		return slash_play_result
	if _get_enemy_hp(battle_context, "enemy_00") != 94:
		return {
			"ok": false,
			"message": "slash should still deal 6 damage after the spirit qi migration.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 70:
		return {
			"ok": false,
			"message": "slash should spend 30 spirit qi.",
		}

	battle_context.modify_unit_energy("player", 29, "set")
	var shield_denied_result := _assert_spirit_qi_denied_play(battle_context, "energy_shield", 29)
	if not bool(shield_denied_result.get("ok", false)):
		return shield_denied_result

	battle_context.modify_unit_energy("player", 70, "set")
	var shield_play_result: Dictionary = _play_card_by_template(battle_context, "energy_shield")
	if not bool(shield_play_result.get("ok", false)):
		return shield_play_result
	if int(battle_context.player_unit.get("block", 0)) != 5:
		return {
			"ok": false,
			"message": "energy_shield should still grant 5 block after the spirit qi migration.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 40:
		return {
			"ok": false,
			"message": "energy_shield should spend 30 spirit qi.",
		}

	battle_context.modify_unit_energy("player", 4, "set")
	var smash_denied_result := _assert_spirit_qi_denied_play(battle_context, "greatsword_smash", 4)
	if not bool(smash_denied_result.get("ok", false)):
		return smash_denied_result

	battle_context.modify_unit_energy("player", 40, "set")
	var smash_play_result: Dictionary = _play_card_by_template(battle_context, "greatsword_smash")
	if not bool(smash_play_result.get("ok", false)):
		return smash_play_result
	if _get_enemy_hp(battle_context, "enemy_00") != 79:
		return {
			"ok": false,
			"message": "greatsword_smash should still deal 15 damage after the spirit qi migration.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 35:
		return {
			"ok": false,
			"message": "greatsword_smash should spend 5 spirit qi.",
		}

	battle_context.modify_unit_energy("player", 4, "set")
	var guard_denied_result := _assert_spirit_qi_denied_play(battle_context, "test_shield_guard", 4)
	if not bool(guard_denied_result.get("ok", false)):
		return guard_denied_result

	battle_context.modify_unit_energy("player", 35, "set")
	var guard_play_result: Dictionary = _play_card_by_template(battle_context, "test_shield_guard")
	if not bool(guard_play_result.get("ok", false)):
		return guard_play_result
	if int(battle_context.player_unit.get("block", 0)) != 35:
		return {
			"ok": false,
			"message": "test_shield_guard should still grant 30 block after the spirit qi migration.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 30:
		return {
			"ok": false,
			"message": "test_shield_guard should spend 5 spirit qi.",
		}
	if not _logic_log_contains(battle_context, "灵气不足"):
		return {
			"ok": false,
			"message": "Spirit qi validation should log 灵气不足 when a card cannot be played.",
		}

	var spirit_qi_after_guard := int(battle_context.player_unit.get("energy", 0))
	battle_context.end_player_turn()
	if int(battle_context.turn_number) != 2:
		return {
			"ok": false,
			"message": "Spirit qi validation should advance to turn 2 after ending the first turn.",
		}
	if int(battle_context.player_unit.get("energy", 0)) != 100:
		return {
			"ok": false,
			"message": "Spirit qi should reset to 100 at the start of the next turn.",
		}

	return {
		"ok": true,
		"details": {
			"spirit_qi_start": int(opening_snapshot.get("current_spirit_qi", 0)),
			"spirit_qi_max": int(opening_snapshot.get("max_spirit_qi", 0)),
			"slash_cost": int(expected_costs.get("slash", 0)),
			"energy_shield_cost": int(expected_costs.get("energy_shield", 0)),
			"greatsword_smash_cost": int(expected_costs.get("greatsword_smash", 0)),
			"test_shield_guard_cost": int(expected_costs.get("test_shield_guard", 0)),
			"spirit_qi_after_guard": spirit_qi_after_guard,
			"spirit_qi_turn_two_start": int(battle_context.player_unit.get("energy", 0)),
		},
	}


func _validate_item_slot_input_capture(item_slot: Control) -> Dictionary:
	if int(item_slot.mouse_filter) != Control.MOUSE_FILTER_STOP:
		return {
			"ok": false,
			"message": "Item slot root control must own mouse input.",
		}

	var stack: Array = [item_slot]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		for child in current.get_children():
			stack.append(child)
			if child is Control and child != item_slot:
				var child_control := child as Control
				if int(child_control.mouse_filter) != Control.MOUSE_FILTER_IGNORE:
					return {
						"ok": false,
						"message": "Item slot display child %s is still intercepting mouse input." % child_control.name,
					}

	return {
		"ok": true,
	}


func _validate_item_container_overlay(player_runtime: Node, container_id: String) -> Dictionary:
	var overlay_scene: Control = ItemContainerOverlayScene.instantiate()
	_root().add_child(overlay_scene)

	if overlay_scene.has_node("CenterContainer/PanelContainer/PanelMargin/ContentLayout/ActionRow/DebugGrantButton"):
		overlay_scene.queue_free()
		return {
			"ok": false,
			"message": "Item container overlay still contains the legacy debug grant button.",
		}

	overlay_scene.call("open_container", container_id, {})
	if not bool(overlay_scene.visible):
		overlay_scene.queue_free()
		return {
			"ok": false,
			"message": "Item container overlay failed to open for validation.",
		}
	if _count_non_empty_bag_slots(player_runtime) != 0:
		overlay_scene.queue_free()
		return {
			"ok": false,
			"message": "Opening the item container should not reset or mutate the player's bag.",
		}

	if not overlay_scene.has_method("request_close_top_modal"):
		overlay_scene.queue_free()
		return {
			"ok": false,
			"message": "Item container overlay is missing the unified top-modal close entry.",
		}
	if not bool(overlay_scene.call("request_close_top_modal")):
		overlay_scene.queue_free()
		return {
			"ok": false,
			"message": "Item container overlay refused the unified top-modal close request.",
		}
	var still_visible := bool(overlay_scene.visible)
	overlay_scene.queue_free()
	if still_visible:
		return {
			"ok": false,
			"message": "Item container overlay did not close after the unified top-modal close request.",
		}

	return {
		"ok": true,
	}


func _run_poison_validation(player_runtime: Node) -> Dictionary:
	var shield_card: Dictionary = _find_card_instance_by_template(player_runtime, "energy_shield")
	if shield_card.is_empty():
		return {
			"ok": false,
			"message": "Missing energy_shield for unified status validation.",
		}

	var poison_request := {
		"battle_name": "Poison Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [shield_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Poison Dummy",
				"max_hp": 200,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
				"starting_statuses": [
					{
						"status_id": "poison",
						"stacks": 100,
						"source": {
							"unit_id": "player",
						},
					},
				],
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"battle_name": "Poison Validation",
		},
	}

	var poison_context = _create_battle_context(poison_request)
	if poison_context == null:
		return {
			"ok": false,
			"message": "Failed to create poison battle context.",
		}

	poison_context.end_player_turn()
	var poison_target_status: Dictionary = poison_context.status_service.get_status("enemy_00", "poison")
	var enemy_hp_after_poison := _get_enemy_hp(poison_context, "enemy_00")
	if enemy_hp_after_poison != 100:
		return {
			"ok": false,
			"message": "Poison should deal 100 damage at the owner's turn start, got enemy hp %s." % enemy_hp_after_poison,
		}
	if int(poison_target_status.get("stacks", 0)) != 75:
		return {
			"ok": false,
			"message": "Poison should decay from 100 to 75 after resolving once.",
		}
	if str(poison_target_status.get("status_id", "")) != "poison":
		return {
			"ok": false,
			"message": "Poison runtime should expose the formal status id poison.",
		}

	var narrative_request := {
		"battle_name": "Narrative Force Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [shield_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Narrative Dummy",
				"max_hp": 200,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"battle_name": "Narrative Force Validation",
		},
	}
	narrative_request["player"]["max_hp"] = 200
	narrative_request["player"]["current_hp"] = 200

	var narrative_context = _create_battle_context(narrative_request)
	if narrative_context == null:
		return {
			"ok": false,
			"message": "Failed to create narrative force validation battle context.",
		}

	narrative_context.status_service.add_status("player", "narrative_force", 5, {"unit_id": "player"})
	narrative_context.status_service.add_status("player", "narrative_force", 7, {"unit_id": "player"})
	var stacked_narrative_statuses: Array = narrative_context.status_service.get_statuses_for_unit("player")
	if stacked_narrative_statuses.size() != 1 or int(stacked_narrative_statuses[0].get("stacks", 0)) != 12:
		return {
			"ok": false,
			"message": "Narrative force should stack into a single runtime status entry.",
		}
	narrative_context.end_player_turn()
	if int(narrative_context.player_unit.get("current_hp", 0)) != 188:
		return {
			"ok": false,
			"message": "Narrative force should deal 12 self-damage on the next player turn start.",
		}
	if narrative_context.status_service.has_status("player", "narrative_force"):
		return {
			"ok": false,
			"message": "Narrative force should clear itself after resolving.",
		}

	player_runtime.start_new_game()
	var poison_card_a: Dictionary = player_runtime.add_card_by_template("poison_test_a", false)
	var poison_card_b: Dictionary = player_runtime.add_card_by_template("poison_test_b", false)
	var poison_card_c: Dictionary = player_runtime.add_card_by_template("poison_test_c", false)
	if poison_card_a.is_empty() or poison_card_b.is_empty() or poison_card_c.is_empty():
		return {
			"ok": false,
			"message": "Unified status validation could not create the poison test cards.",
		}

	var poison_card_context = _create_battle_context({
		"battle_name": "Poison Card Chain Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [poison_card_a, poison_card_b, poison_card_c],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Poison Card Dummy",
				"max_hp": 200,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"battle_name": "Poison Card Chain Validation",
		},
	})
	if poison_card_context == null:
		return {
			"ok": false,
			"message": "Failed to create the poison card validation battle context.",
		}
	poison_card_context.hand = [
		poison_card_a.duplicate(true),
		poison_card_b.duplicate(true),
		poison_card_c.duplicate(true),
	]
	poison_card_context.draw_pile = []
	poison_card_context.discard_pile = []
	poison_card_context.exhaust_pile = []
	poison_card_context.player_unit["energy"] = 100
	var poison_card_enemy_id := str(poison_card_context.enemy_units[0].get("unit_id", ""))

	var poison_card_a_result: Dictionary = _play_card_by_template(poison_card_context, "poison_test_a")
	if not bool(poison_card_a_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing poison_test_a failed during unified status validation.",
		}
	var poison_after_a: Dictionary = poison_card_context.status_service.get_status(poison_card_enemy_id, "poison")
	if int(poison_after_a.get("stacks", 0)) != 5:
		return {
			"ok": false,
			"message": "poison_test_a should apply exactly 5 poison stacks.",
		}
	if _get_enemy_hp(poison_card_context, poison_card_enemy_id) != 200:
		return {
			"ok": false,
			"message": "poison_test_a should not deal immediate damage outside the unified poison status chain.",
		}
	var poison_card_snapshot_after_a: Dictionary = poison_card_context.build_ui_snapshot()
	var poison_enemy_units_after_a: Array = poison_card_snapshot_after_a.get("enemy_units", [])
	var poison_enemy_view_models_after_a: Array = []
	if not poison_enemy_units_after_a.is_empty():
		poison_enemy_view_models_after_a = poison_enemy_units_after_a[0].get("status_view_models", [])
	if poison_enemy_view_models_after_a.size() != 1 or str(poison_enemy_view_models_after_a[0].get("status_id", "")) != "poison" or int(poison_enemy_view_models_after_a[0].get("stacks", 0)) != 5:
		return {
			"ok": false,
			"message": "Poison test cards should update the shared enemy status view models through the unified status truth.",
		}

	var poison_card_b_result: Dictionary = _play_card_by_template(poison_card_context, "poison_test_b")
	if not bool(poison_card_b_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing poison_test_b failed during unified status validation.",
		}
	var poison_after_b: Dictionary = poison_card_context.status_service.get_status(poison_card_enemy_id, "poison")
	if int(poison_after_b.get("stacks", 0)) != 15:
		return {
			"ok": false,
			"message": "poison_test_b should stack poison up to 15 after poison_test_a.",
		}
	if poison_card_context.status_service.get_statuses_for_unit(poison_card_enemy_id).size() != 1:
		return {
			"ok": false,
			"message": "Poison test cards should keep poison on a single runtime status entry.",
		}
	if _get_enemy_hp(poison_card_context, poison_card_enemy_id) != 200:
		return {
			"ok": false,
			"message": "poison_test_b should still only change poison stacks, not deal immediate damage.",
		}
	var poison_damage_events_before_turn_start := _count_presentation_events(poison_card_context, "damage_applied")

	var poison_card_c_result: Dictionary = _play_card_by_template(poison_card_context, "poison_test_c")
	if not bool(poison_card_c_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing poison_test_c failed during unified status validation.",
		}
	var poison_after_c: Dictionary = poison_card_context.status_service.get_status(poison_card_enemy_id, "poison")
	if int(poison_after_c.get("stacks", 0)) != 30:
		return {
			"ok": false,
			"message": "poison_test_c should add 15 poison when the target is already poisoned.",
		}
	if _count_presentation_events(poison_card_context, "damage_applied") != poison_damage_events_before_turn_start:
		return {
			"ok": false,
			"message": "Poison test cards should not fake poison damage on card play.",
		}

	poison_card_context.end_player_turn()
	var poison_after_card_tick: Dictionary = poison_card_context.status_service.get_status(poison_card_enemy_id, "poison")
	if _get_enemy_hp(poison_card_context, poison_card_enemy_id) != 170:
		return {
			"ok": false,
			"message": "Poison applied by the poison test cards should resolve for 30 damage on the owner's next turn start.",
		}
	if int(poison_after_card_tick.get("stacks", 0)) != 22:
		return {
			"ok": false,
			"message": "Poison applied by the poison test cards should decay from 30 to 22 after resolving once.",
		}

	player_runtime.start_new_game()
	var poison_gate_card: Dictionary = player_runtime.add_card_by_template("poison_test_c", false)
	if poison_gate_card.is_empty():
		return {
			"ok": false,
			"message": "Unified status validation could not create poison_test_c for the unmet-condition check.",
		}
	var poison_gate_context = _create_battle_context({
		"battle_name": "Poison Conditional Gate Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [poison_gate_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Poison Gate Dummy",
				"max_hp": 200,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"battle_name": "Poison Conditional Gate Validation",
		},
	})
	if poison_gate_context == null:
		return {
			"ok": false,
			"message": "Failed to create the unmet-condition poison card validation battle context.",
		}
	poison_gate_context.hand = [poison_gate_card.duplicate(true)]
	poison_gate_context.draw_pile = []
	poison_gate_context.discard_pile = []
	poison_gate_context.exhaust_pile = []
	poison_gate_context.player_unit["energy"] = 100
	var poison_gate_enemy_id := str(poison_gate_context.enemy_units[0].get("unit_id", ""))
	var poison_gate_result: Dictionary = _play_card_by_template(poison_gate_context, "poison_test_c")
	if not bool(poison_gate_result.get("ok", false)):
		return {
			"ok": false,
			"message": "poison_test_c should still be playable when the target does not already have poison.",
		}
	if poison_gate_context.status_service.has_status(poison_gate_enemy_id, "poison"):
		return {
			"ok": false,
			"message": "poison_test_c should not apply poison when the target has no existing poison stacks.",
		}
	if _get_enemy_hp(poison_gate_context, poison_gate_enemy_id) != 200:
		return {
			"ok": false,
			"message": "poison_test_c should not deal immediate damage when its poison condition is not met.",
		}

	player_runtime.start_new_game()
	var filler_cards: Array = player_runtime.get_owned_card_instances()
	filler_cards.append_array(player_runtime.add_cards_by_template("slash", 140, false))
	if filler_cards.size() < 110:
		return {
			"ok": false,
			"message": "Unified status validation could not build a large enough filler deck.",
		}

	for initial_hand_size in [20, 50, 100]:
		var large_hand_request := {
			"battle_name": "Spirit Abundance %s" % initial_hand_size,
			"player": player_runtime.build_battle_player_payload(),
			"player_deck": filler_cards,
			"enemies": [
				{
					"template_id": "standard_attack_test_dummy",
					"display_name": "Big Hand Dummy",
					"max_hp": 200,
					"position": {
						"row_index": 3,
						"column_index": 1,
					},
				},
			],
			"config": {
				"player_spirit_qi_per_turn": 100,
				"cards_per_turn": 0,
				"battle_name": "Spirit Abundance %s" % initial_hand_size,
			},
		}
		var large_hand_context = _create_battle_context(large_hand_request)
		if large_hand_context == null:
			return {
				"ok": false,
				"message": "Failed to create the spirit abundance validation battle context for hand %s." % initial_hand_size,
			}
		large_hand_context.hand = []
		large_hand_context.draw_pile = []
		for card_index in range(filler_cards.size()):
			var card_instance: Dictionary = filler_cards[card_index].duplicate(true)
			if card_index < initial_hand_size:
				large_hand_context.hand.append(card_instance)
			else:
				large_hand_context.draw_pile.append(card_instance)
		large_hand_context.discard_pile = []
		large_hand_context.exhaust_pile = []
		large_hand_context.status_service.add_status("player", "spirit_abundance", 3, {"unit_id": "player"})
		large_hand_context.event_bus.dispatch_event(
			large_hand_context,
			BattleRules.EVENT_ON_TURN_START,
			BattleRules.PHASE_AFTER,
			{
				"unit_id": "player",
				"source_unit_id": "player",
				"turn_number": int(large_hand_context.turn_number),
				"side": BattleRules.SIDE_PLAYER,
			}
		)
		large_hand_context.resolve_commands(BattleRules.STATE_TURN_START, "manual_spirit_abundance_validation")
		if large_hand_context.hand.size() != initial_hand_size + 3:
			return {
				"ok": false,
				"message": "Spirit abundance should draw 3 cards even when the player already holds %s cards." % initial_hand_size,
			}
		if large_hand_context.status_service.has_status("player", "spirit_abundance"):
			return {
				"ok": false,
				"message": "Spirit abundance should clear itself after resolving once.",
			}

	var chaoshi_validation_result := _run_chaoshi_validation(player_runtime)
	if not chaoshi_validation_result.get("ok", false):
		return chaoshi_validation_result

	return {
		"ok": true,
		"details": {
			"poison_enemy_hp": enemy_hp_after_poison,
			"poison_remaining_stacks": int(poison_target_status.get("stacks", 0)),
			"narrative_force_player_hp": int(narrative_context.player_unit.get("current_hp", 0)),
			"poison_card_chain_stacks": int(poison_after_c.get("stacks", 0)),
			"poison_card_tick_stacks": int(poison_after_card_tick.get("stacks", 0)),
			"spirit_abundance_hand_100": 103,
			"chaoshi_after_turn": int(chaoshi_validation_result.get("details", {}).get("chaoshi_after_turn", 0)),
			"chaoshi_after_add": int(chaoshi_validation_result.get("details", {}).get("chaoshi_after_add", 0)),
			"chaoshi_after_consume": int(chaoshi_validation_result.get("details", {}).get("chaoshi_after_consume", 0)),
		},
	}


func _run_chaoshi_validation(player_runtime: Node) -> Dictionary:
	var chaoshi_context = _create_battle_context({
		"battle_name": "Chaoshi Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Chaoshi Dummy",
				"max_hp": 200,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"battle_name": "Chaoshi Validation",
		},
	})
	if chaoshi_context == null:
		return {
			"ok": false,
			"message": "Failed to create the chaoshi validation battle context.",
		}

	var player_unit_id := str(chaoshi_context.player_unit.get("unit_id", "player"))
	var enemy_unit_id := str(chaoshi_context.enemy_units[0].get("unit_id", ""))
	var initial_status: Dictionary = chaoshi_context.apply_status(player_unit_id, "chaoshi", 2, {"unit_id": player_unit_id})
	if initial_status.is_empty():
		return {
			"ok": false,
			"message": "Chaoshi should be addable through the unified battle status interface.",
		}
	if chaoshi_context.get_status_stacks(player_unit_id, "chaoshi") != 2:
		return {
			"ok": false,
			"message": "Chaoshi should report exactly 2 stacks after the first apply.",
		}
	if not chaoshi_context.has_status(player_unit_id, "chaoshi"):
		return {
			"ok": false,
			"message": "Chaoshi should be queryable through the unified has_status interface.",
		}
	var chaoshi_view_models: Array = chaoshi_context.get_unit_status_view_models(player_unit_id)
	if chaoshi_view_models.size() != 1:
		return {
			"ok": false,
			"message": "Chaoshi should appear as exactly one visible runtime status entry.",
		}
	var chaoshi_view_model: Dictionary = chaoshi_view_models[0]
	if str(chaoshi_view_model.get("status_id", "")) != "chaoshi":
		return {
			"ok": false,
			"message": "Chaoshi view models should expose the formal status id chaoshi.",
		}
	if str(chaoshi_view_model.get("display_name", "")) != "潮势" or int(chaoshi_view_model.get("stacks", 0)) != 2:
		return {
			"ok": false,
			"message": "Chaoshi view models should expose the formal display name and stack count.",
		}

	var player_hp_before_turn_end := int(chaoshi_context.player_unit.get("current_hp", 0))
	var enemy_hp_before_turn_end := _get_enemy_hp(chaoshi_context, enemy_unit_id)
	chaoshi_context.end_player_turn()
	if chaoshi_context.get_status_stacks(player_unit_id, "chaoshi") != 2:
		return {
			"ok": false,
			"message": "Chaoshi should not auto-decay after passing a full turn.",
		}
	if int(chaoshi_context.player_unit.get("current_hp", 0)) != player_hp_before_turn_end:
		return {
			"ok": false,
			"message": "Chaoshi should not deal automatic damage or healing during turn progression.",
		}
	if _get_enemy_hp(chaoshi_context, enemy_unit_id) != enemy_hp_before_turn_end:
		return {
			"ok": false,
			"message": "Chaoshi should not trigger any automatic effect on the enemy side during turn progression.",
		}

	var stacked_status: Dictionary = chaoshi_context.apply_status(player_unit_id, "chaoshi", 3, {"unit_id": player_unit_id})
	if stacked_status.is_empty() or chaoshi_context.get_status_stacks(player_unit_id, "chaoshi") != 5:
		return {
			"ok": false,
			"message": "Chaoshi should stack through the same unified apply interface instead of opening a second runtime entry.",
		}
	if chaoshi_context.status_service.get_statuses_for_unit(player_unit_id).size() != 1:
		return {
			"ok": false,
			"message": "Chaoshi should stay merged into a single runtime status entry when multiple sources add stacks.",
		}

	var consume_result: Dictionary = chaoshi_context.consume_status(player_unit_id, "chaoshi", 2)
	if consume_result.is_empty() or int(consume_result.get("remaining_stacks", -1)) != 3:
		return {
			"ok": false,
			"message": "Chaoshi should support consuming stacks through the unified status interface.",
		}
	if chaoshi_context.get_status_stacks(player_unit_id, "chaoshi") != 3:
		return {
			"ok": false,
			"message": "Chaoshi should leave 3 stacks after consuming 2 from 5.",
		}

	var cleared_status: Dictionary = chaoshi_context.clear_status(player_unit_id, "chaoshi")
	if cleared_status.is_empty():
		return {
			"ok": false,
			"message": "Chaoshi should support clearing through the unified status interface.",
		}
	if chaoshi_context.has_status(player_unit_id, "chaoshi"):
		return {
			"ok": false,
			"message": "Chaoshi should be fully removable when the unified clear interface is used.",
		}
	if not chaoshi_context.get_unit_status_view_models(player_unit_id).is_empty():
		return {
			"ok": false,
			"message": "Chaoshi should disappear from the visible status view models after being cleared.",
		}

	return {
		"ok": true,
		"details": {
			"chaoshi_after_turn": 2,
			"chaoshi_after_add": 5,
			"chaoshi_after_consume": 3,
		},
	}


func _run_card_linkage_validation() -> Dictionary:
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var equipment_service: Node = _root().get_node("EquipmentService")
	var item_container_service: Node = _root().get_node("ItemContainerService")

	player_runtime.start_new_game()
	if _count_non_empty_bag_slots(player_runtime) != 0:
		return {
			"ok": false,
			"message": "Card linkage validation should start with an empty bag.",
		}

	var seed_weapon_result: Dictionary = equipment_service.add_item_to_bag("card_grant_test_blade")
	if not bool(seed_weapon_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to add the seed weapon before opening the linkage chest.",
		}
	var replacement_weapon: Dictionary = _find_item_instance_by_template(player_runtime, "card_grant_test_blade")
	if replacement_weapon.is_empty():
		return {
			"ok": false,
			"message": "Seed weapon instance is missing before opening the linkage chest.",
		}

	var container_id := "zhongzhou_linkage_test_chest"
	var container_entries: Array = item_container_service.get_container_slot_view_models(container_id)
	var chest_templates: Array = _collect_templates_from_entries(container_entries)
	var expected_chest_templates := [
		"linkage_test_sword",
		"linkage_test_shield",
		"whirlwind_boots",
		"cold_spirit_jade",
		"erlang_sword",
	]
	if not _same_string_set(chest_templates, expected_chest_templates):
		return {
			"ok": false,
			"message": "Card linkage chest should contain the full linkage equipment set.",
		}

	var sword_entry := _find_entry_by_template(container_entries, "linkage_test_sword")
	if sword_entry.is_empty():
		return {
			"ok": false,
			"message": "Linkage test sword is missing from the chest.",
		}
	var take_sword_result: Dictionary = item_container_service.take_item_to_player_bag(
		container_id,
		str(sword_entry.get("instance_id", ""))
	)
	if not bool(take_sword_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to take linkage test sword from the chest.",
		}

	var take_all_result: Dictionary = item_container_service.take_all_to_player_bag(container_id)
	if not bool(take_all_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to take the remaining linkage test chest contents.",
		}
	if not _container_is_empty(container_id):
		return {
			"ok": false,
			"message": "Linkage test chest should be empty after take-all.",
		}

	var sword_instance: Dictionary = _find_item_instance_by_template(player_runtime, "linkage_test_sword")
	var shield_instance: Dictionary = _find_item_instance_by_template(player_runtime, "linkage_test_shield")
	if sword_instance.is_empty() or shield_instance.is_empty():
		return {
			"ok": false,
			"message": "Linkage test items did not enter the player's bag.",
		}
	if _count_non_empty_bag_slots(player_runtime) != 6:
		return {
			"ok": false,
			"message": "Taking linkage test chest items should append the full linkage set to the existing bag.",
		}

	var equip_sword_result: Dictionary = equipment_service.auto_equip_item(str(sword_instance.get("instance_id", "")))
	if not bool(equip_sword_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to equip linkage test sword.",
		}
	var equip_shield_result: Dictionary = equipment_service.auto_equip_item(str(shield_instance.get("instance_id", "")))
	if not bool(equip_shield_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to equip linkage test shield.",
		}

	var sword_source := _build_source("equipment", "linkage_test_sword", str(sword_instance.get("instance_id", "")), "grant_greatsword_smash")
	var shield_source := _build_source("equipment", "linkage_test_shield", str(shield_instance.get("instance_id", "")), "grant_test_shield_guard")
	if player_runtime.get_card_count_by_source("greatsword_smash", sword_source) != 1:
		return {
			"ok": false,
			"message": "Equipping linkage test sword should grant exactly one greatsword_smash.",
		}
	if player_runtime.get_card_count_by_source("test_shield_guard", shield_source) != 1:
		return {
			"ok": false,
			"message": "Equipping linkage test shield should grant exactly one test_shield_guard.",
		}

	var replacement_equip_result: Dictionary = equipment_service.auto_equip_item(str(replacement_weapon.get("instance_id", "")))
	if not bool(replacement_equip_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to replace the equipped weapon.",
		}

	if player_runtime.get_card_count_by_source("greatsword_smash", sword_source) != 0:
		return {
			"ok": false,
			"message": "Replacing the weapon should remove the old sword-granted greatsword_smash.",
		}
	var replacement_source := _build_source(
		"equipment",
		"card_grant_test_blade",
		str(replacement_weapon.get("instance_id", "")),
		"grant_greatsword_smash"
	)
	if player_runtime.get_card_count_by_source("greatsword_smash", replacement_source) != 1:
		return {
			"ok": false,
			"message": "Replacement weapon should grant one greatsword_smash.",
		}

	var disable_shield_result: Dictionary = equipment_service.set_item_effects_enabled(str(shield_instance.get("instance_id", "")), false)
	if not bool(disable_shield_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to disable the shield effects.",
		}
	if player_runtime.get_card_count_by_source("test_shield_guard", shield_source) != 0:
		return {
			"ok": false,
			"message": "Disabling shield effects should remove the shield-granted card.",
		}

	var enable_shield_result: Dictionary = equipment_service.set_item_effects_enabled(str(shield_instance.get("instance_id", "")), true)
	if not bool(enable_shield_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to re-enable the shield effects.",
		}
	if player_runtime.get_card_count_by_source("test_shield_guard", shield_source) != 1:
		return {
			"ok": false,
			"message": "Re-enabling shield effects should restore the shield-granted card.",
		}

	var destroy_weapon_result: Dictionary = equipment_service.destroy_item_instance(str(replacement_weapon.get("instance_id", "")))
	if not bool(destroy_weapon_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to destroy the equipped replacement weapon.",
		}
	if player_runtime.get_card_count_by_source("greatsword_smash", replacement_source) != 0:
		return {
			"ok": false,
			"message": "Destroying the equipped weapon should remove its granted greatsword_smash.",
		}

	return {
		"ok": true,
		"details": {
			"linkage_total_cards": player_runtime.get_owned_card_instances().size(),
			"linkage_bag_count": _count_non_empty_bag_slots(player_runtime),
			"linkage_weapon_smash_count": player_runtime.get_card_count_by_source("greatsword_smash", replacement_source),
			"linkage_shield_card_count": player_runtime.get_card_count_by_source("test_shield_guard", shield_source),
		},
	}


func _run_container_runtime_validation() -> Dictionary:
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var item_container_service: Node = _root().get_node("ItemContainerService")
	var map_library: Node = _root().get_node("MapLibrary")

	player_runtime.start_new_game()
	for template_id in ["zhongzhou_linkage_test_chest", "zhongzhou_supply_chest"]:
		if not item_container_service.has_container_template(template_id):
			return {
				"ok": false,
				"message": "Missing container template %s." % template_id,
			}

	if player_runtime.has_external_container("zhongzhou_supply_chest"):
		return {
			"ok": false,
			"message": "Scene supply chest should be lazily created instead of bootstrapped on new run.",
		}

	var linkage_chest_definition: Dictionary = item_container_service.get_container_definition("zhongzhou_linkage_test_chest")
	if str(linkage_chest_definition.get("container_template_id", "")) != "zhongzhou_linkage_test_chest":
		return {
			"ok": false,
			"message": "Linkage chest definition should expose its template id.",
		}

	var supply_point: Dictionary = map_library.get_point_definition("zhongzhou_region", "supply_chest_point")
	if supply_point.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou supply chest point.",
		}
	if str(supply_point.get("container_id", "")) != "zhongzhou_supply_chest":
		return {
			"ok": false,
			"message": "Supply chest point is missing the expected container binding.",
		}
	if str(supply_point.get("container_template_id", "")) != "zhongzhou_supply_chest":
		return {
			"ok": false,
			"message": "Supply chest point is missing the expected template binding.",
		}

	var ensure_supply_result: Dictionary = item_container_service.ensure_container_ready(
		"zhongzhou_supply_chest",
		supply_point
	)
	if not bool(ensure_supply_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to lazily create the Zhongzhou supply chest.",
		}
	if not player_runtime.has_external_container("zhongzhou_supply_chest"):
		return {
			"ok": false,
			"message": "Supply chest runtime was not created after ensure_container_ready.",
		}

	var supply_definition: Dictionary = item_container_service.get_container_definition("zhongzhou_supply_chest")
	if str(supply_definition.get("source_type", "")) != "scene_fixed":
		return {
			"ok": false,
			"message": "Supply chest should expose source_type = scene_fixed.",
		}
	if str(supply_definition.get("lifecycle_type", "")) != "scene_persistent":
		return {
			"ok": false,
			"message": "Supply chest should expose lifecycle_type = scene_persistent.",
		}

	var supply_entries: Array = item_container_service.get_container_slot_view_models("zhongzhou_supply_chest")
	var expected_supply_templates := [
		"training_helmet",
		"training_robe",
		"field_ration",
	]
	if not _same_string_set(_collect_templates_from_entries(supply_entries), expected_supply_templates):
		return {
			"ok": false,
			"message": "Supply chest did not resolve the expected template-driven contents.",
		}

	var linkage_count_before := _count_container_items("zhongzhou_linkage_test_chest")
	var supply_entry := _find_entry_by_template(supply_entries, "training_helmet")
	if supply_entry.is_empty():
		return {
			"ok": false,
			"message": "Supply chest is missing training_helmet for runtime validation.",
		}
	var take_supply_item_result: Dictionary = item_container_service.take_item_to_player_bag(
		"zhongzhou_supply_chest",
		str(supply_entry.get("instance_id", ""))
	)
	if not bool(take_supply_item_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to take a single item from the supply chest.",
		}
	if _count_container_items("zhongzhou_supply_chest") != 2:
		return {
			"ok": false,
			"message": "Supply chest should retain its remaining contents after single-item transfer.",
		}
	if _count_container_items("zhongzhou_linkage_test_chest") != linkage_count_before:
		return {
			"ok": false,
			"message": "Taking from the supply chest should not mutate the linkage chest runtime.",
		}

	var ensure_supply_again_result: Dictionary = item_container_service.ensure_container_ready(
		"zhongzhou_supply_chest",
		supply_point
	)
	if not bool(ensure_supply_again_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Re-opening the supply chest should keep the existing runtime state.",
		}
	if _count_container_items("zhongzhou_supply_chest") != 2:
		return {
			"ok": false,
			"message": "Re-opening the supply chest should not refill its contents.",
		}

	var temporary_container_result: Dictionary = item_container_service.create_temporary_container(
		[
			{"template_id": "training_blade", "copies": 1},
			{"template_id": "field_ration", "copies": 1},
		],
		{
			"display_name": "临时奖励箱",
			"description": "formal validation temp container",
			"source_type": "temporary_reward",
			"lifecycle_type": "temporary",
			"auto_destroy_when_empty": true,
			"source_template_id": "validate_battle_framework",
			"source_instance_id": "runtime_validation",
			"source_logic_id": "temporary_reward_demo",
		}
	)
	if not bool(temporary_container_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to create the temporary reward container.",
		}

	var temporary_payload: Dictionary = temporary_container_result.get("payload", {})
	var temporary_container_id := str(temporary_payload.get("container_id", ""))
	if temporary_container_id.is_empty() or not player_runtime.has_external_container(temporary_container_id):
		return {
			"ok": false,
			"message": "Temporary reward container did not produce a tracked runtime id.",
		}

	var temporary_definition: Dictionary = item_container_service.get_container_definition(temporary_container_id)
	if str(temporary_definition.get("lifecycle_type", "")) != "temporary":
		return {
			"ok": false,
			"message": "Temporary reward container should expose lifecycle_type = temporary.",
		}
	if not bool(temporary_definition.get("auto_destroy_when_empty", false)):
		return {
			"ok": false,
			"message": "Temporary reward container should request auto-destroy when empty.",
		}

	var temporary_entries: Array = item_container_service.get_container_slot_view_models(temporary_container_id)
	if not _same_string_set(_collect_templates_from_entries(temporary_entries), ["training_blade", "field_ration"]):
		return {
			"ok": false,
			"message": "Temporary reward container resolved the wrong item set.",
		}

	var temporary_entry := _find_entry_by_template(temporary_entries, "training_blade")
	if temporary_entry.is_empty():
		return {
			"ok": false,
			"message": "Temporary reward container is missing training_blade.",
		}
	var take_temporary_item_result: Dictionary = item_container_service.take_item_to_player_bag(
		temporary_container_id,
		str(temporary_entry.get("instance_id", ""))
	)
	if not bool(take_temporary_item_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to take a single item from the temporary reward container.",
		}
	if _count_container_items(temporary_container_id) != 1:
		return {
			"ok": false,
			"message": "Temporary reward container should retain one item after single take.",
		}

	var early_release_result: Dictionary = item_container_service.release_temporary_container(temporary_container_id)
	if not bool(early_release_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Temporary reward container release should be a no-op while items remain.",
		}
	if not player_runtime.has_external_container(temporary_container_id):
		return {
			"ok": false,
			"message": "Temporary reward container should remain alive until fully emptied.",
		}

	var take_remaining_result: Dictionary = item_container_service.take_all_to_player_bag(temporary_container_id)
	if not bool(take_remaining_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to drain the temporary reward container.",
		}
	if not bool(take_remaining_result.get("payload", {}).get("container_is_empty", false)):
		return {
			"ok": false,
			"message": "Temporary reward container should report empty after take-all.",
		}
	if not player_runtime.has_external_container(temporary_container_id):
		return {
			"ok": false,
			"message": "Temporary reward container should persist until the close/release step.",
		}

	var final_release_result: Dictionary = item_container_service.release_temporary_container(temporary_container_id)
	if not bool(final_release_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to release the empty temporary reward container.",
		}
	if player_runtime.has_external_container(temporary_container_id):
		return {
			"ok": false,
			"message": "Temporary reward container should be removed after the empty-container release step.",
		}

	return {
		"ok": true,
		"details": {
			"bootstrap_container_count": player_runtime.get_external_container_ids().size(),
			"supply_remaining_item_count": _count_container_items("zhongzhou_supply_chest"),
			"temporary_container_released": temporary_container_id,
		},
	}


func _run_equipment_expansion_validation() -> Dictionary:
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var equipment_service: Node = _root().get_node("EquipmentService")
	var item_container_service: Node = _root().get_node("ItemContainerService")
	var item_library: Node = _root().get_node("ItemLibrary")
	var card_library: Node = _root().get_node("CardLibrary")

	var equipment_expectations := [
		{
			"template_id": "whirlwind_boots",
			"slot_id": "shoes",
			"effect_instance_id": "grant_swift_run",
			"target_card_template_id": "swift_run",
		},
		{
			"template_id": "cold_spirit_jade",
			"slot_id": "offhand",
			"effect_instance_id": "grant_inspiration_restore",
			"target_card_template_id": "inspiration_restore",
		},
		{
			"template_id": "erlang_sword",
			"slot_id": "weapon",
			"effect_instance_id": "grant_erlang_multi_strike",
			"target_card_template_id": "erlang_multi_strike",
		},
	]
	for equipment_entry in equipment_expectations:
		var item_template: Dictionary = item_library.get_template(str(equipment_entry.get("template_id", "")))
		if item_template.is_empty():
			return {
				"ok": false,
				"message": "Missing equipment template %s." % str(equipment_entry.get("template_id", "")),
			}
		if not item_template.get("allowed_slots", []).has(str(equipment_entry.get("slot_id", ""))):
			return {
				"ok": false,
				"message": "Equipment template %s is missing the expected slot binding." % str(equipment_entry.get("template_id", "")),
			}

		var matched_effect := {}
		for effect_data in item_template.get("effects", []):
			if not (effect_data is Dictionary):
				continue
			if str(effect_data.get("effect_id", "")) != "grant_card_on_equip":
				continue
			if str(effect_data.get("effect_instance_id", "")) != str(equipment_entry.get("effect_instance_id", "")):
				continue
			if str(effect_data.get("target_card_template_id", "")) != str(equipment_entry.get("target_card_template_id", "")):
				continue
			matched_effect = effect_data.duplicate(true)
			break
		if matched_effect.is_empty():
			return {
				"ok": false,
				"message": "Equipment template %s is missing the unified grant_card_on_equip binding." % str(equipment_entry.get("template_id", "")),
			}

	var card_expectations := [
		{
			"template_id": "swift_run",
			"effect_id": "draw_cards",
			"cost": 5,
			"base_key": "draw_count",
			"base_value": 2,
		},
		{
			"template_id": "inspiration_restore",
			"effect_id": "restore_spirit_qi",
			"cost": 5,
			"base_key": "spirit_qi_gain",
			"base_value": 20,
		},
		{
			"template_id": "erlang_multi_strike",
			"effect_id": "multi_strike_damage",
			"cost": 5,
			"base_key": "repeat_count",
			"base_value": 5,
		},
	]
	for card_entry in card_expectations:
		var card_template: Dictionary = card_library.get_template(str(card_entry.get("template_id", "")))
		if card_template.is_empty():
			return {
				"ok": false,
				"message": "Missing card template %s." % str(card_entry.get("template_id", "")),
			}
		if str(card_template.get("effect_id", "")) != str(card_entry.get("effect_id", "")):
			return {
				"ok": false,
				"message": "Card template %s is bound to the wrong effect id." % str(card_entry.get("template_id", "")),
			}
		if int(card_template.get("cost", -1)) != int(card_entry.get("cost", -1)):
			return {
				"ok": false,
				"message": "Card template %s has the wrong spirit qi cost." % str(card_entry.get("template_id", "")),
			}
		var base_values: Dictionary = card_template.get("base_values", {})
		if int(base_values.get(str(card_entry.get("base_key", "")), -1)) != int(card_entry.get("base_value", -1)):
			return {
				"ok": false,
				"message": "Card template %s has the wrong base value for %s." % [str(card_entry.get("template_id", "")), str(card_entry.get("base_key", ""))],
			}

	var erlang_template: Dictionary = card_library.get_template("erlang_multi_strike")
	if int(erlang_template.get("base_values", {}).get("damage", 0)) != 3:
		return {
			"ok": false,
			"message": "erlang_multi_strike should deal 3 damage per hit in the current validation spec.",
		}
	if str(erlang_template.get("target_rule_id", "")) != "standard_attack_nearest_random":
		return {
			"ok": false,
			"message": "erlang_multi_strike should reuse the standard attack target rule.",
		}

	player_runtime.start_new_game()
	var container_id := "zhongzhou_linkage_test_chest"
	var container_entries: Array = item_container_service.get_container_slot_view_models(container_id)
	var chest_templates: Array = _collect_templates_from_entries(container_entries)
	var expected_chest_templates := [
		"linkage_test_sword",
		"linkage_test_shield",
		"whirlwind_boots",
		"cold_spirit_jade",
		"erlang_sword",
	]
	if not _same_string_set(chest_templates, expected_chest_templates):
		return {
			"ok": false,
			"message": "Equipment expansion validation chest is missing one or more expected linkage items.",
		}
	var take_all_result: Dictionary = item_container_service.take_all_to_player_bag(container_id)
	if not bool(take_all_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to take the full linkage chest contents for equipment expansion validation.",
		}

	var add_training_blade_result: Dictionary = equipment_service.add_item_to_bag("training_blade")
	var add_training_talisman_result: Dictionary = equipment_service.add_item_to_bag("training_talisman")
	var add_training_boots_result: Dictionary = equipment_service.add_item_to_bag("training_boots")
	if not bool(add_training_blade_result.get("ok", false)) or not bool(add_training_talisman_result.get("ok", false)) or not bool(add_training_boots_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to add the non-grant replacement equipment for expansion validation.",
		}

	var whirlwind_boots: Dictionary = _find_item_instance_by_template(player_runtime, "whirlwind_boots")
	var cold_spirit_jade: Dictionary = _find_item_instance_by_template(player_runtime, "cold_spirit_jade")
	var erlang_sword: Dictionary = _find_item_instance_by_template(player_runtime, "erlang_sword")
	var training_blade: Dictionary = _find_item_instance_by_template(player_runtime, "training_blade")
	var training_talisman: Dictionary = _find_item_instance_by_template(player_runtime, "training_talisman")
	var training_boots: Dictionary = _find_item_instance_by_template(player_runtime, "training_boots")
	if whirlwind_boots.is_empty() or cold_spirit_jade.is_empty() or erlang_sword.is_empty() or training_blade.is_empty() or training_talisman.is_empty() or training_boots.is_empty():
		return {
			"ok": false,
			"message": "Failed to locate one or more runtime equipment instances for expansion validation.",
		}

	var equip_whirlwind_result: Dictionary = equipment_service.auto_equip_item(str(whirlwind_boots.get("instance_id", "")))
	var equip_jade_result: Dictionary = equipment_service.auto_equip_item(str(cold_spirit_jade.get("instance_id", "")))
	var equip_erlang_result: Dictionary = equipment_service.auto_equip_item(str(erlang_sword.get("instance_id", "")))
	if not bool(equip_whirlwind_result.get("ok", false)) or not bool(equip_jade_result.get("ok", false)) or not bool(equip_erlang_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to equip the new grant equipment during expansion validation.",
		}

	var swift_source := _build_source("equipment", "whirlwind_boots", str(whirlwind_boots.get("instance_id", "")), "grant_swift_run")
	var restore_source := _build_source("equipment", "cold_spirit_jade", str(cold_spirit_jade.get("instance_id", "")), "grant_inspiration_restore")
	var erlang_source := _build_source("equipment", "erlang_sword", str(erlang_sword.get("instance_id", "")), "grant_erlang_multi_strike")
	if player_runtime.get_card_count_by_source("swift_run", swift_source) != 1:
		return {
			"ok": false,
			"message": "Equipping whirlwind_boots should grant exactly one swift_run.",
		}
	if player_runtime.get_card_count_by_source("inspiration_restore", restore_source) != 1:
		return {
			"ok": false,
			"message": "Equipping cold_spirit_jade should grant exactly one inspiration_restore.",
		}
	if player_runtime.get_card_count_by_source("erlang_multi_strike", erlang_source) != 1:
		return {
			"ok": false,
			"message": "Equipping erlang_sword should grant exactly one erlang_multi_strike.",
		}

	var unequip_shoes_result: Dictionary = equipment_service.try_unequip("shoes")
	if not bool(unequip_shoes_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to unequip whirlwind_boots during expansion validation.",
		}
	if player_runtime.get_card_count_by_source("swift_run", swift_source) != 0:
		return {
			"ok": false,
			"message": "Unequipping whirlwind_boots should remove its granted swift_run.",
		}
	var re_equip_shoes_result: Dictionary = equipment_service.auto_equip_item(str(whirlwind_boots.get("instance_id", "")))
	if not bool(re_equip_shoes_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to re-equip whirlwind_boots during expansion validation.",
		}

	var replace_weapon_result: Dictionary = equipment_service.auto_equip_item(str(training_blade.get("instance_id", "")))
	var replace_offhand_result: Dictionary = equipment_service.auto_equip_item(str(training_talisman.get("instance_id", "")))
	var replace_shoes_result: Dictionary = equipment_service.auto_equip_item(str(training_boots.get("instance_id", "")))
	if not bool(replace_weapon_result.get("ok", false)) or not bool(replace_offhand_result.get("ok", false)) or not bool(replace_shoes_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to replace one or more grant equipment items with non-grant gear.",
		}
	if player_runtime.get_card_count_by_source("swift_run", swift_source) != 0:
		return {
			"ok": false,
			"message": "Replacing whirlwind_boots should remove its swift_run grant.",
		}
	if player_runtime.get_card_count_by_source("inspiration_restore", restore_source) != 0:
		return {
			"ok": false,
			"message": "Replacing cold_spirit_jade should remove its inspiration_restore grant.",
		}
	if player_runtime.get_card_count_by_source("erlang_multi_strike", erlang_source) != 0:
		return {
			"ok": false,
			"message": "Replacing erlang_sword should remove its erlang_multi_strike grant.",
		}

	var restore_weapon_result: Dictionary = equipment_service.auto_equip_item(str(erlang_sword.get("instance_id", "")))
	var restore_offhand_result: Dictionary = equipment_service.auto_equip_item(str(cold_spirit_jade.get("instance_id", "")))
	var restore_shoes_result: Dictionary = equipment_service.auto_equip_item(str(whirlwind_boots.get("instance_id", "")))
	if not bool(restore_weapon_result.get("ok", false)) or not bool(restore_offhand_result.get("ok", false)) or not bool(restore_shoes_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Failed to restore the new grant equipment after replacement validation.",
		}
	if player_runtime.get_card_count_by_source("swift_run", swift_source) != 1 or player_runtime.get_card_count_by_source("inspiration_restore", restore_source) != 1 or player_runtime.get_card_count_by_source("erlang_multi_strike", erlang_source) != 1:
		return {
			"ok": false,
			"message": "Re-equipping the grant equipment should restore all granted cards.",
		}

	var runtime_deck_request := {
		"battle_name": "Equipment Expansion Runtime Deck Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": player_runtime.get_owned_card_instances(),
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Runtime Deck Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 5,
			"max_hand_size": 10,
			"battle_name": "Equipment Expansion Runtime Deck Validation",
		},
	}
	var runtime_deck_context = _create_battle_context(runtime_deck_request)
	if runtime_deck_context == null:
		return {
			"ok": false,
			"message": "Failed to create the runtime deck validation battle context.",
		}

	var runtime_deck_templates: Array = []
	for card_instance in runtime_deck_context.hand:
		runtime_deck_templates.append(str(card_instance.get("template_id", card_instance.get("card_id", ""))))
	for card_instance in runtime_deck_context.draw_pile:
		runtime_deck_templates.append(str(card_instance.get("template_id", card_instance.get("card_id", ""))))
	if runtime_deck_templates.count("swift_run") != 1 or runtime_deck_templates.count("inspiration_restore") != 1 or runtime_deck_templates.count("erlang_multi_strike") != 1:
		return {
			"ok": false,
			"message": "Building a battle deck from PlayerRuntime should include each equipment-granted card exactly once.",
		}

	var swift_run_card: Dictionary = player_runtime.get_first_card_by_source("swift_run", swift_source)
	var inspiration_restore_card: Dictionary = player_runtime.get_first_card_by_source("inspiration_restore", restore_source)
	var erlang_multi_strike_card: Dictionary = player_runtime.get_first_card_by_source("erlang_multi_strike", erlang_source)
	var slash_card: Dictionary = _find_card_instance_by_template(player_runtime, "slash")
	var energy_shield_card: Dictionary = _find_card_instance_by_template(player_runtime, "energy_shield")
	if swift_run_card.is_empty() or inspiration_restore_card.is_empty() or erlang_multi_strike_card.is_empty() or slash_card.is_empty() or energy_shield_card.is_empty():
		return {
			"ok": false,
			"message": "Missing one or more card instances for expansion battle validation.",
		}

	var draw_request := {
		"battle_name": "Swift Run Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [swift_run_card, slash_card, energy_shield_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Draw Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 3,
			"max_hand_size": 10,
			"battle_name": "Swift Run Validation",
		},
	}
	var draw_context = _create_battle_context(draw_request)
	if draw_context == null:
		return {
			"ok": false,
			"message": "Failed to create the swift_run validation battle context.",
		}
	draw_context.hand = [swift_run_card.duplicate(true), slash_card.duplicate(true), energy_shield_card.duplicate(true)]
	draw_context.draw_pile = [slash_card.duplicate(true), energy_shield_card.duplicate(true)]
	draw_context.discard_pile = []
	draw_context.exhaust_pile = []
	draw_context.player_unit["energy"] = 100
	var swift_run_play_result: Dictionary = _play_card_by_template(draw_context, "swift_run")
	if not bool(swift_run_play_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing swift_run failed during expansion validation.",
		}
	if draw_context.hand.size() != 4 or draw_context.draw_pile.size() != 0:
		return {
			"ok": false,
			"message": "swift_run should discard itself and draw exactly two cards.",
		}
	if int(draw_context.player_unit.get("energy", 0)) != 95:
		return {
			"ok": false,
			"message": "swift_run should leave the player at 95 spirit qi from a 100 spirit qi start.",
		}

	var restore_request := {
		"battle_name": "Inspiration Restore Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [inspiration_restore_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Restore Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 1,
			"max_hand_size": 10,
			"battle_name": "Inspiration Restore Validation",
		},
	}
	var restore_context = _create_battle_context(restore_request)
	if restore_context == null:
		return {
			"ok": false,
			"message": "Failed to create the inspiration_restore validation battle context.",
		}
	restore_context.hand = [inspiration_restore_card.duplicate(true)]
	restore_context.draw_pile = []
	restore_context.discard_pile = []
	restore_context.exhaust_pile = []
	restore_context.player_unit["energy"] = 90
	var inspiration_restore_play_result: Dictionary = _play_card_by_template(restore_context, "inspiration_restore")
	if not bool(inspiration_restore_play_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing inspiration_restore failed during expansion validation.",
		}
	if int(restore_context.player_unit.get("energy", 0)) != 95:
		return {
			"ok": false,
			"message": "inspiration_restore should clamp to max spirit qi before the 5-cost deduction, ending at 95.",
		}

	var multi_strike_request := {
		"battle_name": "Erlang Multi Strike Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [erlang_multi_strike_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Front Dummy",
				"max_hp": 6,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Rear Dummy",
				"max_hp": 9,
				"position": {
					"row_index": 3,
					"column_index": 2,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 1,
			"max_hand_size": 10,
			"battle_name": "Erlang Multi Strike Validation",
		},
	}
	var multi_strike_context = _create_battle_context(multi_strike_request)
	if multi_strike_context == null:
		return {
			"ok": false,
			"message": "Failed to create the erlang_multi_strike validation battle context.",
		}
	multi_strike_context.hand = [erlang_multi_strike_card.duplicate(true)]
	multi_strike_context.draw_pile = []
	multi_strike_context.discard_pile = []
	multi_strike_context.exhaust_pile = []
	multi_strike_context.player_unit["energy"] = 100
	var before_damage_presentations := _count_presentation_events(multi_strike_context, "damage_applied")
	var multi_strike_play_result: Dictionary = _play_card_by_template(multi_strike_context, "erlang_multi_strike")
	if not bool(multi_strike_play_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing erlang_multi_strike failed during expansion validation.",
		}
	var after_damage_presentations := _count_presentation_events(multi_strike_context, "damage_applied")
	if after_damage_presentations - before_damage_presentations != 5:
		return {
			"ok": false,
			"message": "erlang_multi_strike should resolve exactly five damage applications.",
		}
	if _count_alive_enemies_in_column(multi_strike_context, 1) != 0 or _count_alive_enemies_in_column(multi_strike_context, 2) != 0:
		return {
			"ok": false,
			"message": "erlang_multi_strike should kill both test enemies across five 3-damage hits.",
		}
	if str(multi_strike_context.battle_result) != "victory":
		return {
			"ok": false,
			"message": "erlang_multi_strike should finish the validation battle in victory state.",
		}
	if int(multi_strike_context.player_unit.get("energy", 0)) != 100:
		return {
			"ok": false,
			"message": "erlang_multi_strike should preserve the current victory-path spirit qi behavior and end at 100.",
		}

	return {
		"ok": true,
		"details": {
			"expansion_runtime_deck_size": runtime_deck_templates.size(),
			"expansion_swift_run_source_count": player_runtime.get_card_count_by_source("swift_run", swift_source),
			"expansion_inspiration_restore_source_count": player_runtime.get_card_count_by_source("inspiration_restore", restore_source),
			"expansion_erlang_multi_strike_source_count": player_runtime.get_card_count_by_source("erlang_multi_strike", erlang_source),
			"expansion_swift_run_final_hand": draw_context.hand.size(),
			"expansion_restore_final_energy": int(restore_context.player_unit.get("energy", 0)),
			"expansion_multi_strike_damage_events": after_damage_presentations - before_damage_presentations,
			"expansion_multi_strike_enemy_alive": multi_strike_context.get_alive_enemy_count(),
			"expansion_multi_strike_final_energy": int(multi_strike_context.player_unit.get("energy", 0)),
		},
	}


func _run_formal_card_template_validation() -> Dictionary:
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var card_library: Node = _root().get_node("CardLibrary")
	var card_effect_registry: Node = _root().get_node("CardEffectRegistry")

	player_runtime.start_new_game()
	var apply_status_effect: RefCounted = card_effect_registry.get_effect("apply_status_effect")
	var conditional_apply_status_effect: RefCounted = card_effect_registry.get_effect("conditional_apply_status_effect")
	var conditional_self_health_sequence: RefCounted = card_effect_registry.get_effect("conditional_self_health_sequence")
	var sequence_card_actions: RefCounted = card_effect_registry.get_effect("sequence_card_actions")
	var unified_single_damage_effect: RefCounted = card_effect_registry.get_effect("single_damage")
	var legacy_slash_effect: RefCounted = card_effect_registry.get_effect("slash_damage")
	var legacy_greatsword_effect: RefCounted = card_effect_registry.get_effect("greatsword_smash_damage")
	var multi_strike_effect: RefCounted = card_effect_registry.get_effect("multi_strike_damage")
	if apply_status_effect == null or conditional_apply_status_effect == null or conditional_self_health_sequence == null or sequence_card_actions == null or unified_single_damage_effect == null or legacy_slash_effect == null or legacy_greatsword_effect == null or multi_strike_effect == null:
		return {
			"ok": false,
			"message": "Formal card validation is missing one or more required card effect registrations.",
		}
	var unified_effect_instance_id := unified_single_damage_effect.get_instance_id()
	if legacy_slash_effect.get_instance_id() != unified_effect_instance_id:
		return {
			"ok": false,
			"message": "Legacy slash_damage should alias the unified single_damage effect instance.",
		}
	if legacy_greatsword_effect.get_instance_id() != unified_effect_instance_id:
		return {
			"ok": false,
			"message": "Legacy greatsword_smash_damage should alias the unified single_damage effect instance.",
		}

	var unified_single_hit_templates := [
		{
			"template_id": "slash",
			"damage": 6,
		},
		{
			"template_id": "greatsword_smash",
			"damage": 15,
		},
		{
			"template_id": "power_strike",
			"damage": 30,
		},
	]
	for single_hit_entry in unified_single_hit_templates:
		var template_id := str(single_hit_entry.get("template_id", ""))
		var card_template: Dictionary = card_library.get_template(template_id)
		if card_template.is_empty():
			return {
				"ok": false,
				"message": "Missing unified single-hit template %s." % template_id,
			}
		if str(card_template.get("effect_id", "")) != "single_damage":
			return {
				"ok": false,
				"message": "Single-hit card %s should bind directly to single_damage." % template_id,
			}
		if str(card_template.get("target_rule_id", "")) != "standard_attack_nearest_random":
			return {
				"ok": false,
				"message": "Single-hit card %s should keep the standard attack target rule." % template_id,
			}
		var built_actions: Array = unified_single_damage_effect.build_actions(card_template, {}, {})
		if built_actions.size() != 1:
			return {
				"ok": false,
				"message": "Single-hit card %s should build exactly one atomic damage action." % template_id,
			}
		var built_action: Dictionary = built_actions[0]
		if str(built_action.get("action", "")) != "deal_damage":
			return {
				"ok": false,
				"message": "Single-hit card %s should emit a deal_damage action." % template_id,
			}
		if int(built_action.get("amount", -1)) != int(single_hit_entry.get("damage", -1)):
			return {
				"ok": false,
				"message": "Single-hit card %s should keep its configured damage value." % template_id,
			}
		if str(built_action.get("target_rule_id", "")) != "standard_attack_nearest_random":
			return {
				"ok": false,
				"message": "Single-hit card %s should resolve targets through the standard attack rule." % template_id,
			}

	var lightning_template_actions: Array = multi_strike_effect.build_actions(card_library.get_template("lightning_spell"), {}, {})
	if lightning_template_actions.size() != 12:
		return {
			"ok": false,
			"message": "lightning_spell should still build exactly twelve atomic damage actions.",
		}
	for action_data in lightning_template_actions:
		if str(action_data.get("action", "")) != "deal_damage":
			return {
				"ok": false,
				"message": "lightning_spell should schedule deal_damage actions only.",
			}
		if int(action_data.get("amount", -1)) != 1:
			return {
				"ok": false,
				"message": "lightning_spell should keep each atomic hit at 1 damage.",
			}
		if str(action_data.get("target_rule_id", "")) != "standard_attack_nearest_random":
			return {
				"ok": false,
				"message": "lightning_spell should keep the standard attack target rule on every atomic hit.",
			}
		if not bool(action_data.get("resolve_target_on_execute", false)):
			return {
				"ok": false,
				"message": "lightning_spell should re-resolve the standard attack target on each hit.",
			}

	var standard_poison_templates := [
		{
			"template_id": "poison_test_a",
			"stacks": 5,
		},
		{
			"template_id": "poison_test_b",
			"stacks": 10,
		},
	]
	for poison_entry in standard_poison_templates:
		var poison_template_id := str(poison_entry.get("template_id", ""))
		var poison_template: Dictionary = card_library.get_template(poison_template_id)
		if poison_template.is_empty():
			return {
				"ok": false,
				"message": "Missing poison test card template %s." % poison_template_id,
			}
		if str(poison_template.get("effect_id", "")) != "apply_status_effect":
			return {
				"ok": false,
				"message": "Poison test card %s should reuse apply_status_effect." % poison_template_id,
			}
		var poison_actions: Array = apply_status_effect.build_actions(poison_template, {}, {})
		if poison_actions.size() != 1:
			return {
				"ok": false,
				"message": "Poison test card %s should build exactly one apply_status action." % poison_template_id,
			}
		var poison_action: Dictionary = poison_actions[0]
		if str(poison_action.get("action", "")) != "apply_status":
			return {
				"ok": false,
				"message": "Poison test card %s should emit an apply_status action." % poison_template_id,
			}
		if str(poison_action.get("status_id", "")) != "poison":
			return {
				"ok": false,
				"message": "Poison test card %s should target the formal poison status." % poison_template_id,
			}
		if int(poison_action.get("stacks", -1)) != int(poison_entry.get("stacks", -1)):
			return {
				"ok": false,
				"message": "Poison test card %s should keep its configured poison stacks." % poison_template_id,
			}

	var yangmai_template_actions: Array = sequence_card_actions.build_actions(card_library.get_template("yangmai_art"), {}, {})
	if yangmai_template_actions.size() != 2:
		return {
			"ok": false,
			"message": "yangmai_art should build exactly one heal action plus one delayed-heal status action.",
		}
	if str(yangmai_template_actions[0].get("action", "")) != "heal" or int(yangmai_template_actions[0].get("amount", -1)) != 10:
		return {
			"ok": false,
			"message": "yangmai_art should immediately heal 10 HP through the unified heal action.",
		}
	if str(yangmai_template_actions[1].get("action", "")) != "apply_status" or str(yangmai_template_actions[1].get("status_id", "")) != "next_turn_heal_once" or int(yangmai_template_actions[1].get("stacks", -1)) != 8:
		return {
			"ok": false,
			"message": "yangmai_art should apply next_turn_heal_once with 8 healing stacks.",
		}

	var deadwood_template_actions: Array = sequence_card_actions.build_actions(card_library.get_template("deadwood_rejuvenation"), {}, {})
	if deadwood_template_actions.size() != 3:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should build heal, spirit qi restore, and delayed-heal status actions.",
		}
	if str(deadwood_template_actions[0].get("action", "")) != "heal" or int(deadwood_template_actions[0].get("amount", -1)) != 20:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should immediately heal 20 HP.",
		}
	if str(deadwood_template_actions[1].get("action", "")) != "modify_energy" or int(deadwood_template_actions[1].get("amount", -1)) != 20:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should restore 20 spirit qi through the unified energy action.",
		}
	if str(deadwood_template_actions[2].get("status_id", "")) != "next_turn_heal_once" or int(deadwood_template_actions[2].get("stacks", -1)) != 12:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should apply next_turn_heal_once with 12 healing stacks.",
		}

	var template_expectations := [
		{
			"template_id": "rejuvenation_spell",
			"effect_id": "restore_health",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "yangmai_art",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "延迟"],
		},
		{
			"template_id": "shengxi_formula",
			"effect_id": "conditional_self_health_sequence",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "条件"],
		},
		{
			"template_id": "deadwood_rejuvenation",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "回气", "延迟"],
		},
		{
			"template_id": "huiyuan_art",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "回气"],
		},
		{
			"template_id": "guben_formula",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "护盾"],
		},
		{
			"template_id": "spring_rain",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "过牌"],
		},
		{
			"template_id": "return_from_death",
			"effect_id": "conditional_self_health_sequence",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["治疗", "条件"],
		},
		{
			"template_id": "lightning_spell",
			"effect_id": "multi_strike_damage",
			"cost": 5,
			"card_type": "attack",
			"target_rule_id": "standard_attack_nearest_random",
			"keywords": ["常规攻击"],
		},
		{
			"template_id": "shield_spell",
			"effect_id": "energy_shield_guard",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "wall_run",
			"effect_id": "draw_cards",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "power_strike",
			"effect_id": "single_damage",
			"cost": 100,
			"card_type": "attack",
			"target_rule_id": "standard_attack_nearest_random",
			"keywords": ["常规攻击"],
		},
		{
			"template_id": "langhua_chuqi",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "yinchao_jue",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "shuiwen_huti",
			"effect_id": "status_combo_effect",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "paian",
			"effect_id": "status_combo_effect",
			"cost": 5,
			"card_type": "attack",
			"target_rule_id": "standard_attack_nearest_random",
			"keywords": [],
		},
		{
			"template_id": "huilan",
			"effect_id": "sequence_card_actions",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "dielang_ji",
			"effect_id": "consume_up_to_status_bonus_damage",
			"cost": 10,
			"card_type": "attack",
			"target_rule_id": "standard_attack_nearest_random",
			"keywords": [],
		},
		{
			"template_id": "yongchao",
			"effect_id": "status_combo_effect",
			"cost": 10,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "jingtao_paian",
			"effect_id": "status_combo_effect",
			"cost": 15,
			"card_type": "attack",
			"target_rule_id": "standard_attack_nearest_random",
			"keywords": [],
		},
		{
			"template_id": "dinghai_shuimu",
			"effect_id": "status_combo_effect",
			"cost": 15,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": [],
		},
		{
			"template_id": "canghai_nutao",
			"effect_id": "status_combo_effect",
			"cost": 20,
			"card_type": "attack",
			"target_rule_id": "standard_attack_nearest_random",
			"keywords": [],
		},
		{
			"template_id": "poison_test_a",
			"effect_id": "apply_status_effect",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["中毒"],
		},
		{
			"template_id": "poison_test_b",
			"effect_id": "apply_status_effect",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["中毒"],
		},
		{
			"template_id": "poison_test_c",
			"effect_id": "conditional_apply_status_effect",
			"cost": 5,
			"card_type": "skill",
			"target_rule_id": "",
			"keywords": ["中毒"],
		},
	]
	for template_entry in template_expectations:
		var template_id := str(template_entry.get("template_id", ""))
		var card_template: Dictionary = card_library.get_template(template_id)
		if card_template.is_empty():
			return {
				"ok": false,
				"message": "Missing formal card template %s." % template_id,
			}
		if str(card_template.get("effect_id", "")) != str(template_entry.get("effect_id", "")):
			return {
				"ok": false,
				"message": "Formal card template %s is bound to the wrong effect id." % template_id,
			}
		if int(card_template.get("cost", -1)) != int(template_entry.get("cost", -1)):
			return {
				"ok": false,
				"message": "Formal card template %s has the wrong spirit qi cost." % template_id,
			}
		if str(card_template.get("card_type", "")) != str(template_entry.get("card_type", "")):
			return {
				"ok": false,
				"message": "Formal card template %s has the wrong card type." % template_id,
			}
		if str(card_template.get("target_rule_id", "")) != str(template_entry.get("target_rule_id", "")):
			return {
				"ok": false,
				"message": "Formal card template %s has the wrong target rule binding." % template_id,
			}
		if not card_effect_registry.has_effect(str(card_template.get("effect_id", ""))):
			return {
				"ok": false,
				"message": "Formal card template %s references an unregistered effect." % template_id,
			}
		var skip_keyword_validation := template_id in ["langhua_chuqi", "yinchao_jue", "shuiwen_huti", "paian", "huilan", "dielang_ji", "yongchao", "jingtao_paian", "dinghai_shuimu", "canghai_nutao"]
		if not skip_keyword_validation:
			for required_keyword in template_entry.get("keywords", []):
				if not card_template.get("keywords", []).has(required_keyword):
					return {
						"ok": false,
						"message": "Formal card template %s is missing keyword %s." % [template_id, str(required_keyword)],
					}
		if template_id in ["rejuvenation_spell", "yangmai_art", "shengxi_formula", "deadwood_rejuvenation", "huiyuan_art", "guben_formula", "spring_rain", "return_from_death", "shield_spell", "wall_run", "langhua_chuqi", "yinchao_jue", "shuiwen_huti", "huilan", "yongchao", "dinghai_shuimu", "poison_test_a", "poison_test_b", "poison_test_c"] and not str(card_template.get("target_rule_id", "")).is_empty():
			return {
				"ok": false,
				"message": "Non-attack formal card %s should not bind the standard attack target rule." % template_id,
			}

	var poison_condition_template: Dictionary = card_library.get_template("poison_test_c")
	if str(poison_condition_template.get("base_values", {}).get("required_status_id", "")) != "poison":
		return {
			"ok": false,
			"message": "poison_test_c should read the formal poison status as its condition source.",
		}
	if int(poison_condition_template.get("base_values", {}).get("required_status_min_stacks", 0)) != 1:
		return {
			"ok": false,
			"message": "poison_test_c should require at least 1 poison stack before applying more poison.",
		}

	var starting_templates: Array = []
	for card_instance in player_runtime.get_owned_card_instances():
		starting_templates.append(str(card_instance.get("template_id", card_instance.get("card_id", ""))))
	if starting_templates.count("slash") != 5 or starting_templates.count("energy_shield") != 5:
		return {
			"ok": false,
			"message": "Formal card validation should still start from the unchanged default slash/energy_shield deck.",
		}
	for template_entry in template_expectations:
		var template_id := str(template_entry.get("template_id", ""))
		if starting_templates.count(template_id) != 0:
			return {
				"ok": false,
				"message": "Formal card template %s should not be injected into the default deck." % template_id,
			}

	var rejuvenation_card: Dictionary = player_runtime.add_card_by_template("rejuvenation_spell", false)
	var yangmai_card: Dictionary = player_runtime.add_card_by_template("yangmai_art", false)
	var shengxi_card: Dictionary = player_runtime.add_card_by_template("shengxi_formula", false)
	var deadwood_card: Dictionary = player_runtime.add_card_by_template("deadwood_rejuvenation", false)
	var huiyuan_card: Dictionary = player_runtime.add_card_by_template("huiyuan_art", false)
	var guben_card: Dictionary = player_runtime.add_card_by_template("guben_formula", false)
	var spring_rain_card: Dictionary = player_runtime.add_card_by_template("spring_rain", false)
	var return_from_death_card: Dictionary = player_runtime.add_card_by_template("return_from_death", false)
	var lightning_card: Dictionary = player_runtime.add_card_by_template("lightning_spell", false)
	var shield_card: Dictionary = player_runtime.add_card_by_template("shield_spell", false)
	var wall_run_card: Dictionary = player_runtime.add_card_by_template("wall_run", false)
	var power_strike_card: Dictionary = player_runtime.add_card_by_template("power_strike", false)
	var poison_card_a: Dictionary = player_runtime.add_card_by_template("poison_test_a", false)
	var poison_card_b: Dictionary = player_runtime.add_card_by_template("poison_test_b", false)
	var poison_card_c: Dictionary = player_runtime.add_card_by_template("poison_test_c", false)
	if rejuvenation_card.is_empty() or yangmai_card.is_empty() or shengxi_card.is_empty() or deadwood_card.is_empty() or huiyuan_card.is_empty() or guben_card.is_empty() or spring_rain_card.is_empty() or return_from_death_card.is_empty() or lightning_card.is_empty() or shield_card.is_empty() or wall_run_card.is_empty() or power_strike_card.is_empty() or poison_card_a.is_empty() or poison_card_b.is_empty() or poison_card_c.is_empty():
		return {
			"ok": false,
			"message": "Failed to create one or more formal card instances for battle validation.",
		}

	var filler_cards: Array = []
	filler_cards.append_array(_find_card_instances_by_template(player_runtime, "slash", 5))
	filler_cards.append_array(_find_card_instances_by_template(player_runtime, "energy_shield", 5))
	if filler_cards.size() < 6:
		return {
			"ok": false,
			"message": "Formal card validation is missing filler cards for delayed draw coverage.",
		}

	var rejuvenation_context = _create_battle_context({
		"battle_name": "Rejuvenation Spell Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [rejuvenation_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Heal Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Rejuvenation Spell Validation",
		},
	})
	if rejuvenation_context == null:
		return {
			"ok": false,
			"message": "Failed to create the rejuvenation_spell validation battle context.",
		}
	rejuvenation_context.hand = [rejuvenation_card.duplicate(true)]
	rejuvenation_context.draw_pile = []
	rejuvenation_context.discard_pile = []
	rejuvenation_context.exhaust_pile = []
	rejuvenation_context.player_unit["current_hp"] = 35
	rejuvenation_context.player_unit["energy"] = 100
	var rejuvenation_before_heal_events := _count_presentation_events(rejuvenation_context, "hp_restored")
	var rejuvenation_result: Dictionary = _play_card_by_template(rejuvenation_context, "rejuvenation_spell")
	if not bool(rejuvenation_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing rejuvenation_spell failed during formal card validation.",
		}
	if int(rejuvenation_context.player_unit.get("current_hp", 0)) != 40:
		return {
			"ok": false,
			"message": "rejuvenation_spell should heal the player for 10 and clamp to max HP.",
		}
	if int(rejuvenation_context.player_unit.get("energy", 0)) != 95:
		return {
			"ok": false,
			"message": "rejuvenation_spell should cost 5 spirit qi in a non-victory path.",
		}
	if _count_presentation_events(rejuvenation_context, "hp_restored") - rejuvenation_before_heal_events != 1:
		return {
			"ok": false,
			"message": "rejuvenation_spell should emit exactly one heal presentation event.",
		}

	var yangmai_context = _create_battle_context({
		"battle_name": "Yangmai Art Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [yangmai_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Yangmai Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Yangmai Art Validation",
		},
	})
	if yangmai_context == null:
		return {
			"ok": false,
			"message": "Failed to create the yangmai_art validation battle context.",
		}
	yangmai_context.hand = [yangmai_card.duplicate(true)]
	yangmai_context.draw_pile = []
	yangmai_context.discard_pile = []
	yangmai_context.exhaust_pile = []
	yangmai_context.player_unit["current_hp"] = 20
	yangmai_context.player_unit["energy"] = 100
	var yangmai_before_heal_events := _count_presentation_events(yangmai_context, "hp_restored")
	var yangmai_result: Dictionary = _play_card_by_template(yangmai_context, "yangmai_art")
	if not bool(yangmai_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing yangmai_art failed during formal card validation.",
		}
	if int(yangmai_context.player_unit.get("current_hp", 0)) != 30:
		return {
			"ok": false,
			"message": "yangmai_art should immediately heal the player for 10.",
		}
	var yangmai_statuses: Array = yangmai_context.status_service.get_statuses_for_unit("player")
	if yangmai_statuses.size() != 1 or str(yangmai_statuses[0].get("status_id", "")) != "next_turn_heal_once" or int(yangmai_statuses[0].get("stacks", 0)) != 8:
		return {
			"ok": false,
			"message": "yangmai_art should apply exactly one visible next_turn_heal_once status worth 8 healing.",
		}
	var yangmai_status_view_models: Array = yangmai_context.get_unit_status_view_models("player")
	if yangmai_status_view_models.size() != 1 or str(yangmai_status_view_models[0].get("status_id", "")) != "next_turn_heal_once":
		return {
			"ok": false,
			"message": "yangmai_art delayed healing should flow into the shared status-bar view models.",
		}
	if int(yangmai_status_view_models[0].get("stacks", 0)) != 8 or str(yangmai_status_view_models[0].get("summary_text", "")).find("8") == -1:
		return {
			"ok": false,
			"message": "yangmai_art status-bar view should expose the delayed healing amount.",
		}
	yangmai_context.end_player_turn()
	if int(yangmai_context.player_unit.get("current_hp", 0)) != 38:
		return {
			"ok": false,
			"message": "yangmai_art should heal 8 more at the next player turn start.",
		}
	if yangmai_context.status_service.get_statuses_for_unit("player").size() != 0:
		return {
			"ok": false,
			"message": "yangmai_art delayed healing should remove itself after triggering once.",
		}
	if _count_presentation_events(yangmai_context, "hp_restored") - yangmai_before_heal_events != 2:
		return {
			"ok": false,
			"message": "yangmai_art should emit one immediate heal event and one delayed heal event.",
		}

	var shengxi_high_context = _create_battle_context({
		"battle_name": "Shengxi Formula High HP Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [shengxi_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Shengxi High Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Shengxi Formula High HP Validation",
		},
	})
	if shengxi_high_context == null:
		return {
			"ok": false,
			"message": "Failed to create the shengxi_formula high-HP validation battle context.",
		}
	shengxi_high_context.hand = [shengxi_card.duplicate(true)]
	shengxi_high_context.draw_pile = []
	shengxi_high_context.discard_pile = []
	shengxi_high_context.exhaust_pile = []
	shengxi_high_context.player_unit["current_hp"] = 25
	shengxi_high_context.player_unit["energy"] = 100
	var shengxi_high_result: Dictionary = _play_card_by_template(shengxi_high_context, "shengxi_formula")
	if not bool(shengxi_high_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing shengxi_formula failed during the high-HP validation path.",
		}
	if int(shengxi_high_context.player_unit.get("current_hp", 0)) != 37:
		return {
			"ok": false,
			"message": "shengxi_formula should only heal 12 when the player is not below 50% HP.",
		}
	if bool(shengxi_high_result.get("condition_met", true)):
		return {
			"ok": false,
			"message": "shengxi_formula should not report its low-HP branch as met above the 50% threshold.",
		}

	var shengxi_low_context = _create_battle_context({
		"battle_name": "Shengxi Formula Low HP Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [shengxi_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Shengxi Low Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Shengxi Formula Low HP Validation",
		},
	})
	if shengxi_low_context == null:
		return {
			"ok": false,
			"message": "Failed to create the shengxi_formula low-HP validation battle context.",
		}
	shengxi_low_context.hand = [shengxi_card.duplicate(true)]
	shengxi_low_context.draw_pile = []
	shengxi_low_context.discard_pile = []
	shengxi_low_context.exhaust_pile = []
	shengxi_low_context.player_unit["current_hp"] = 5
	shengxi_low_context.player_unit["energy"] = 100
	var shengxi_low_result: Dictionary = _play_card_by_template(shengxi_low_context, "shengxi_formula")
	if not bool(shengxi_low_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing shengxi_formula failed during the low-HP validation path.",
		}
	if int(shengxi_low_context.player_unit.get("current_hp", 0)) != 27:
		return {
			"ok": false,
			"message": "shengxi_formula should heal 12 + 10 when the player is below 50% HP.",
		}
	if not bool(shengxi_low_result.get("condition_met", false)):
		return {
			"ok": false,
			"message": "shengxi_formula should report its low-HP branch as met below the 50% threshold.",
		}

	var deadwood_context = _create_battle_context({
		"battle_name": "Deadwood Rejuvenation Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [deadwood_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Deadwood Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Deadwood Rejuvenation Validation",
		},
	})
	if deadwood_context == null:
		return {
			"ok": false,
			"message": "Failed to create the deadwood_rejuvenation validation battle context.",
		}
	deadwood_context.hand = [deadwood_card.duplicate(true)]
	deadwood_context.draw_pile = []
	deadwood_context.discard_pile = []
	deadwood_context.exhaust_pile = []
	deadwood_context.player_unit["current_hp"] = 10
	deadwood_context.player_unit["energy"] = 30
	var deadwood_result: Dictionary = _play_card_by_template(deadwood_context, "deadwood_rejuvenation")
	if not bool(deadwood_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing deadwood_rejuvenation failed during formal card validation.",
		}
	if int(deadwood_context.player_unit.get("current_hp", 0)) != 30:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should immediately heal the player for 20.",
		}
	if int(deadwood_context.player_unit.get("energy", 0)) != 45:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should net +15 spirit qi after restoring 20 and paying 5.",
		}
	var deadwood_statuses: Array = deadwood_context.status_service.get_statuses_for_unit("player")
	if deadwood_statuses.size() != 1 or str(deadwood_statuses[0].get("status_id", "")) != "next_turn_heal_once" or int(deadwood_statuses[0].get("stacks", 0)) != 12:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should apply exactly one visible next_turn_heal_once status worth 12 healing.",
		}
	deadwood_context.end_player_turn()
	if int(deadwood_context.player_unit.get("current_hp", 0)) != 40:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation should heal 12 more at the next player turn start and clamp to max HP.",
		}
	if deadwood_context.status_service.get_statuses_for_unit("player").size() != 0:
		return {
			"ok": false,
			"message": "deadwood_rejuvenation delayed healing should remove itself after triggering once.",
		}

	var huiyuan_context = _create_battle_context({
		"battle_name": "Huiyuan Art Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [huiyuan_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Huiyuan Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Huiyuan Art Validation",
		},
	})
	if huiyuan_context == null:
		return {
			"ok": false,
			"message": "Failed to create the huiyuan_art validation battle context.",
		}
	huiyuan_context.hand = [huiyuan_card.duplicate(true)]
	huiyuan_context.draw_pile = []
	huiyuan_context.discard_pile = []
	huiyuan_context.exhaust_pile = []
	huiyuan_context.player_unit["current_hp"] = 20
	huiyuan_context.player_unit["energy"] = 15
	var huiyuan_result: Dictionary = _play_card_by_template(huiyuan_context, "huiyuan_art")
	if not bool(huiyuan_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing huiyuan_art failed during formal card validation.",
		}
	if int(huiyuan_context.player_unit.get("current_hp", 0)) != 28:
		return {
			"ok": false,
			"message": "huiyuan_art should heal the player for 8.",
		}
	if int(huiyuan_context.player_unit.get("energy", 0)) != 20:
		return {
			"ok": false,
			"message": "huiyuan_art should net +5 spirit qi after restoring 10 and paying 5.",
		}

	var guben_context = _create_battle_context({
		"battle_name": "Guben Formula Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [guben_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Guben Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Guben Formula Validation",
		},
	})
	if guben_context == null:
		return {
			"ok": false,
			"message": "Failed to create the guben_formula validation battle context.",
		}
	guben_context.hand = [guben_card.duplicate(true)]
	guben_context.draw_pile = []
	guben_context.discard_pile = []
	guben_context.exhaust_pile = []
	guben_context.player_unit["current_hp"] = 20
	guben_context.player_unit["energy"] = 100
	var guben_result: Dictionary = _play_card_by_template(guben_context, "guben_formula")
	if not bool(guben_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing guben_formula failed during formal card validation.",
		}
	if int(guben_context.player_unit.get("current_hp", 0)) != 28 or int(guben_context.player_unit.get("block", 0)) != 8:
		return {
			"ok": false,
			"message": "guben_formula should heal 8 and grant 8 block through the shared action chain.",
		}

	var spring_rain_context = _create_battle_context({
		"battle_name": "Spring Rain Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [spring_rain_card, filler_cards[0]],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Spring Rain Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Spring Rain Validation",
		},
	})
	if spring_rain_context == null:
		return {
			"ok": false,
			"message": "Failed to create the spring_rain validation battle context.",
		}
	spring_rain_context.hand = [spring_rain_card.duplicate(true)]
	spring_rain_context.draw_pile = [filler_cards[0].duplicate(true)]
	spring_rain_context.discard_pile = []
	spring_rain_context.exhaust_pile = []
	spring_rain_context.player_unit["current_hp"] = 20
	spring_rain_context.player_unit["energy"] = 100
	var spring_rain_result: Dictionary = _play_card_by_template(spring_rain_context, "spring_rain")
	if not bool(spring_rain_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing spring_rain failed during formal card validation.",
		}
	if int(spring_rain_context.player_unit.get("current_hp", 0)) != 32 or spring_rain_context.hand.size() != 1:
		return {
			"ok": false,
			"message": "spring_rain should heal 12 and draw exactly one card.",
		}

	var return_from_death_high_context = _create_battle_context({
		"battle_name": "Return From Death High HP Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [return_from_death_card, filler_cards[0], filler_cards[1]],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Return High Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Return From Death High HP Validation",
		},
	})
	if return_from_death_high_context == null:
		return {
			"ok": false,
			"message": "Failed to create the return_from_death high-HP validation battle context.",
		}
	return_from_death_high_context.hand = [return_from_death_card.duplicate(true)]
	return_from_death_high_context.draw_pile = [filler_cards[0].duplicate(true), filler_cards[1].duplicate(true)]
	return_from_death_high_context.discard_pile = []
	return_from_death_high_context.exhaust_pile = []
	return_from_death_high_context.player_unit["current_hp"] = 20
	return_from_death_high_context.player_unit["energy"] = 100
	var return_from_death_high_result: Dictionary = _play_card_by_template(return_from_death_high_context, "return_from_death")
	if not bool(return_from_death_high_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing return_from_death failed during the high-HP validation path.",
		}
	if int(return_from_death_high_context.player_unit.get("current_hp", 0)) != 38:
		return {
			"ok": false,
			"message": "return_from_death should only heal 18 when the player is not below 40% HP.",
		}
	if return_from_death_high_context.hand.size() != 0:
		return {
			"ok": false,
			"message": "return_from_death should not draw cards when the low-HP branch does not trigger.",
		}
	if bool(return_from_death_high_result.get("condition_met", true)):
		return {
			"ok": false,
			"message": "return_from_death should not report its low-HP branch as met above the 40% threshold.",
		}

	var return_from_death_low_context = _create_battle_context({
		"battle_name": "Return From Death Low HP Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [return_from_death_card, filler_cards[0], filler_cards[1]],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Return Low Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Return From Death Low HP Validation",
		},
	})
	if return_from_death_low_context == null:
		return {
			"ok": false,
			"message": "Failed to create the return_from_death low-HP validation battle context.",
		}
	return_from_death_low_context.hand = [return_from_death_card.duplicate(true)]
	return_from_death_low_context.draw_pile = [filler_cards[0].duplicate(true), filler_cards[1].duplicate(true)]
	return_from_death_low_context.discard_pile = []
	return_from_death_low_context.exhaust_pile = []
	return_from_death_low_context.player_unit["current_hp"] = 10
	return_from_death_low_context.player_unit["energy"] = 100
	var return_from_death_low_result: Dictionary = _play_card_by_template(return_from_death_low_context, "return_from_death")
	if not bool(return_from_death_low_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing return_from_death failed during the low-HP validation path.",
		}
	if int(return_from_death_low_context.player_unit.get("current_hp", 0)) != 40:
		return {
			"ok": false,
			"message": "return_from_death should heal 18 + 15 and clamp to max HP when below 40% HP.",
		}
	if return_from_death_low_context.hand.size() != 2:
		return {
			"ok": false,
			"message": "return_from_death should draw exactly two cards when the low-HP branch triggers.",
		}
	if not bool(return_from_death_low_result.get("condition_met", false)):
		return {
			"ok": false,
			"message": "return_from_death should report its low-HP branch as met below the 40% threshold.",
		}

	var power_context = _create_battle_context({
		"battle_name": "Power Strike Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [power_strike_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Power Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Power Strike Validation",
		},
	})
	if power_context == null:
		return {
			"ok": false,
			"message": "Failed to create the power_strike validation battle context.",
		}
	power_context.hand = [power_strike_card.duplicate(true)]
	power_context.draw_pile = []
	power_context.discard_pile = []
	power_context.exhaust_pile = []
	power_context.player_unit["energy"] = 100
	var power_target_id := str(power_context.enemy_units[0].get("unit_id", ""))
	var power_before_damage_events := _count_presentation_events(power_context, "damage_applied")
	var power_result: Dictionary = _play_card_by_template(power_context, "power_strike")
	if not bool(power_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing power_strike failed during formal card validation.",
		}
	if _get_enemy_hp(power_context, power_target_id) != 10:
		return {
			"ok": false,
			"message": "power_strike should deal exactly 30 damage through the standard attack rule.",
		}
	if int(power_context.player_unit.get("energy", 0)) != 0:
		return {
			"ok": false,
			"message": "power_strike should spend 100 spirit qi in a non-victory path.",
		}
	if _count_presentation_events(power_context, "damage_applied") - power_before_damage_events != 1:
		return {
			"ok": false,
			"message": "power_strike should resolve exactly one damage application.",
		}

	var lightning_context = _create_battle_context({
		"battle_name": "Lightning Spell Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [lightning_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Front Lightning Dummy",
				"max_hp": 6,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Rear Lightning Dummy",
				"max_hp": 12,
				"position": {
					"row_index": 3,
					"column_index": 2,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Lightning Spell Validation",
		},
	})
	if lightning_context == null:
		return {
			"ok": false,
			"message": "Failed to create the lightning_spell validation battle context.",
		}
	lightning_context.hand = [lightning_card.duplicate(true)]
	lightning_context.draw_pile = []
	lightning_context.discard_pile = []
	lightning_context.exhaust_pile = []
	lightning_context.player_unit["energy"] = 100
	var lightning_rear_unit_id := str(lightning_context.enemy_units[1].get("unit_id", ""))
	var lightning_before_damage_events := _count_presentation_events(lightning_context, "damage_applied")
	var lightning_result: Dictionary = _play_card_by_template(lightning_context, "lightning_spell")
	if not bool(lightning_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing lightning_spell failed during formal card validation.",
		}
	if _count_presentation_events(lightning_context, "damage_applied") - lightning_before_damage_events != 12:
		return {
			"ok": false,
			"message": "lightning_spell should resolve exactly twelve 1-damage hits.",
		}
	if _count_alive_enemies_in_column(lightning_context, 1) != 0:
		return {
			"ok": false,
			"message": "lightning_spell should clear the first non-empty column before moving deeper.",
		}
	if _get_enemy_hp(lightning_context, lightning_rear_unit_id) != 6:
		return {
			"ok": false,
			"message": "lightning_spell should leave the second dummy at 6 HP after the remaining six hits.",
		}
	if int(lightning_context.player_unit.get("energy", 0)) != 95:
		return {
			"ok": false,
			"message": "lightning_spell should spend 5 spirit qi when the battle does not end immediately.",
		}

	var shield_context = _create_battle_context({
		"battle_name": "Shield Spell Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [shield_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Shield Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Shield Spell Validation",
		},
	})
	if shield_context == null:
		return {
			"ok": false,
			"message": "Failed to create the shield_spell validation battle context.",
		}
	shield_context.hand = [shield_card.duplicate(true)]
	shield_context.draw_pile = []
	shield_context.discard_pile = []
	shield_context.exhaust_pile = []
	shield_context.player_unit["energy"] = 100
	var shield_result: Dictionary = _play_card_by_template(shield_context, "shield_spell")
	if not bool(shield_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing shield_spell failed during formal card validation.",
		}
	if int(shield_context.player_unit.get("block", 0)) != 10:
		return {
			"ok": false,
			"message": "shield_spell should grant 10 immediate block.",
		}
	var shield_statuses: Array = shield_context.status_service.get_statuses_for_unit("player")
	if shield_statuses.size() != 1 or str(shield_statuses[0].get("status_id", "")) != "next_turn_block":
		return {
			"ok": false,
			"message": "shield_spell should apply exactly one next-turn delayed status.",
		}
	shield_context.end_player_turn()
	if int(shield_context.player_unit.get("block", 0)) != 10:
		return {
			"ok": false,
			"message": "shield_spell should grant exactly 10 block again at the next turn start.",
		}
	if shield_context.status_service.get_statuses_for_unit("player").size() != 0:
		return {
			"ok": false,
			"message": "shield_spell delayed block should remove itself after triggering once.",
		}
	shield_context.end_player_turn()
	if int(shield_context.player_unit.get("block", 0)) != 0:
		return {
			"ok": false,
			"message": "shield_spell should not keep re-triggering on later turns.",
		}

	var wall_run_context = _create_battle_context({
		"battle_name": "Wall Run Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [wall_run_card, filler_cards[0], filler_cards[1], filler_cards[2], filler_cards[3], filler_cards[4], filler_cards[5]],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Wall Run Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Wall Run Validation",
		},
	})
	if wall_run_context == null:
		return {
			"ok": false,
			"message": "Failed to create the wall_run validation battle context.",
		}
	wall_run_context.hand = [wall_run_card.duplicate(true)]
	wall_run_context.draw_pile = [
		filler_cards[0].duplicate(true),
		filler_cards[1].duplicate(true),
		filler_cards[2].duplicate(true),
		filler_cards[3].duplicate(true),
		filler_cards[4].duplicate(true),
		filler_cards[5].duplicate(true),
	]
	wall_run_context.discard_pile = []
	wall_run_context.exhaust_pile = []
	wall_run_context.player_unit["energy"] = 100
	var wall_run_result: Dictionary = _play_card_by_template(wall_run_context, "wall_run")
	if not bool(wall_run_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing wall_run failed during formal card validation.",
		}
	if wall_run_context.hand.size() != 5 or wall_run_context.draw_pile.size() != 1:
		return {
			"ok": false,
			"message": "wall_run should immediately draw five cards and leave one card in the draw pile.",
		}
	var wall_run_statuses: Array = wall_run_context.status_service.get_statuses_for_unit("player")
	if wall_run_statuses.size() != 1 or str(wall_run_statuses[0].get("status_id", "")) != "next_turn_draw":
		return {
			"ok": false,
			"message": "wall_run should apply exactly one delayed next-turn draw status.",
		}
	wall_run_context.end_player_turn()
	if wall_run_context.hand.size() != 1 or wall_run_context.draw_pile.size() != 0:
		return {
			"ok": false,
			"message": "wall_run should draw exactly one extra card at the next turn start.",
		}
	if wall_run_context.status_service.get_statuses_for_unit("player").size() != 0:
		return {
			"ok": false,
			"message": "wall_run delayed draw should remove itself after triggering once.",
		}
	wall_run_context.end_player_turn()
	if wall_run_context.hand.size() != 0:
		return {
			"ok": false,
			"message": "wall_run should not keep drawing cards on later turns without a new delayed effect.",
		}

	var chaoshi_water_validation_result := _run_chaoshi_water_formal_card_validation(player_runtime)
	if not chaoshi_water_validation_result.get("ok", false):
		return chaoshi_water_validation_result

	return {
		"ok": true,
		"details": {
			"formal_unified_single_damage_effect_instance_id": unified_effect_instance_id,
			"formal_legacy_slash_effect_instance_id": legacy_slash_effect.get_instance_id(),
			"formal_legacy_greatsword_effect_instance_id": legacy_greatsword_effect.get_instance_id(),
			"formal_card_templates": template_expectations.size(),
			"formal_default_deck_size": starting_templates.size(),
			"formal_lightning_template_actions": lightning_template_actions.size(),
			"formal_rejuvenation_final_hp": int(rejuvenation_context.player_unit.get("current_hp", 0)),
			"formal_yangmai_delayed_heal": 8,
			"formal_deadwood_delayed_heal": 12,
			"formal_shengxi_low_hp_final": int(shengxi_low_context.player_unit.get("current_hp", 0)),
			"formal_return_from_death_low_hp_draw": return_from_death_low_context.hand.size(),
			"formal_lightning_damage_events": _count_presentation_events(lightning_context, "damage_applied") - lightning_before_damage_events,
			"formal_lightning_rear_hp": _get_enemy_hp(lightning_context, lightning_rear_unit_id),
			"formal_shield_next_turn_block": int(shield_context.player_unit.get("block", 0)),
			"formal_wall_run_next_turn_hand": wall_run_context.hand.size(),
			"formal_power_strike_enemy_hp": _get_enemy_hp(power_context, power_target_id),
			"formal_poison_condition_preview": conditional_apply_status_effect.get_preview_text(poison_condition_template),
			"formal_chaoshi_water_setup_stacks": int(chaoshi_water_validation_result.get("details", {}).get("water_setup_final_chaoshi", 0)),
			"formal_chaoshi_water_dielang_remaining": int(chaoshi_water_validation_result.get("details", {}).get("water_dielang_remaining_chaoshi", 0)),
			"formal_chaoshi_water_jingtao_hp": int(chaoshi_water_validation_result.get("details", {}).get("water_jingtao_enemy_hp", 0)),
			"formal_chaoshi_water_canghai_damage_events": int(chaoshi_water_validation_result.get("details", {}).get("water_canghai_damage_events", 0)),
		},
	}


func _run_chaoshi_water_formal_card_validation(player_runtime: Node) -> Dictionary:
	var langhua_card: Dictionary = player_runtime.add_card_by_template("langhua_chuqi", false)
	var yinchao_card: Dictionary = player_runtime.add_card_by_template("yinchao_jue", false)
	var shuiwen_card: Dictionary = player_runtime.add_card_by_template("shuiwen_huti", false)
	var paian_card: Dictionary = player_runtime.add_card_by_template("paian", false)
	var huilan_card: Dictionary = player_runtime.add_card_by_template("huilan", false)
	var dielang_card: Dictionary = player_runtime.add_card_by_template("dielang_ji", false)
	var yongchao_card: Dictionary = player_runtime.add_card_by_template("yongchao", false)
	var jingtao_card: Dictionary = player_runtime.add_card_by_template("jingtao_paian", false)
	var dinghai_card: Dictionary = player_runtime.add_card_by_template("dinghai_shuimu", false)
	var canghai_card: Dictionary = player_runtime.add_card_by_template("canghai_nutao", false)
	if langhua_card.is_empty() or yinchao_card.is_empty() or shuiwen_card.is_empty() or paian_card.is_empty() or huilan_card.is_empty() or dielang_card.is_empty() or yongchao_card.is_empty() or jingtao_card.is_empty() or dinghai_card.is_empty() or canghai_card.is_empty():
		return {
			"ok": false,
			"message": "Failed to create one or more chaoshi water card instances for battle validation.",
		}

	var filler_cards: Array = []
	filler_cards.append_array(_find_card_instances_by_template(player_runtime, "slash", 5))
	filler_cards.append_array(_find_card_instances_by_template(player_runtime, "energy_shield", 5))
	if filler_cards.size() < 3:
		return {
			"ok": false,
			"message": "Chaoshi water validation is missing filler cards for draw coverage.",
		}

	var setup_context = _create_battle_context({
		"battle_name": "Chaoshi Water Setup Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [langhua_card, shuiwen_card, paian_card, yinchao_card, huilan_card, yongchao_card, dinghai_card, filler_cards[0], filler_cards[1], filler_cards[2]],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Chaoshi Water Dummy",
				"max_hp": 150,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Chaoshi Water Setup Validation",
		},
	})
	if setup_context == null:
		return {
			"ok": false,
			"message": "Failed to create the chaoshi water setup validation battle context.",
		}
	setup_context.hand = [
		langhua_card.duplicate(true),
		shuiwen_card.duplicate(true),
		paian_card.duplicate(true),
		yinchao_card.duplicate(true),
		huilan_card.duplicate(true),
		yongchao_card.duplicate(true),
		dinghai_card.duplicate(true),
	]
	setup_context.draw_pile = [
		filler_cards[0].duplicate(true),
		filler_cards[1].duplicate(true),
		filler_cards[2].duplicate(true),
	]
	setup_context.discard_pile = []
	setup_context.exhaust_pile = []
	setup_context.player_unit["current_hp"] = 20
	setup_context.player_unit["energy"] = 100
	var setup_enemy_id := str(setup_context.enemy_units[0].get("unit_id", ""))

	var langhua_result: Dictionary = _play_card_by_template(setup_context, "langhua_chuqi")
	if not bool(langhua_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing langhua_chuqi failed during chaoshi water validation.",
		}
	if setup_context.get_status_stacks("player", "chaoshi") != 2:
		return {
			"ok": false,
			"message": "langhua_chuqi should grant exactly 2 chaoshi stacks.",
		}
	var setup_status_view_models: Array = setup_context.get_unit_status_view_models("player")
	if setup_status_view_models.size() != 1 or str(setup_status_view_models[0].get("status_id", "")) != "chaoshi" or int(setup_status_view_models[0].get("stacks", 0)) != 2:
		return {
			"ok": false,
			"message": "langhua_chuqi should surface the shared chaoshi status in the formal status bar models.",
		}

	var shuiwen_result: Dictionary = _play_card_by_template(setup_context, "shuiwen_huti")
	if not bool(shuiwen_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing shuiwen_huti failed during chaoshi water validation.",
		}
	if int(setup_context.player_unit.get("block", 0)) != 14:
		return {
			"ok": false,
			"message": "shuiwen_huti should grant 8 block plus 6 more when chaoshi is present.",
		}

	var paian_before_damage_events := _count_presentation_events(setup_context, "damage_applied")
	var paian_result: Dictionary = _play_card_by_template(setup_context, "paian")
	if not bool(paian_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing paian failed during chaoshi water validation.",
		}
	if _get_enemy_hp(setup_context, setup_enemy_id) != 138:
		return {
			"ok": false,
			"message": "paian should deal 8 + 4 damage when chaoshi is present.",
		}
	if _count_presentation_events(setup_context, "damage_applied") - paian_before_damage_events != 2:
		return {
			"ok": false,
			"message": "paian should resolve exactly two damage applications when the chaoshi bonus triggers.",
		}

	var yinchao_result: Dictionary = _play_card_by_template(setup_context, "yinchao_jue")
	if not bool(yinchao_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing yinchao_jue failed during chaoshi water validation.",
		}
	if int(setup_context.player_unit.get("energy", 0)) != 90:
		return {
			"ok": false,
			"message": "yinchao_jue should net +5 spirit qi after restoring 10 and paying 5.",
		}
	if setup_context.get_status_stacks("player", "chaoshi") != 3:
		return {
			"ok": false,
			"message": "yinchao_jue should raise chaoshi from 2 to 3.",
		}

	var huilan_result: Dictionary = _play_card_by_template(setup_context, "huilan")
	if not bool(huilan_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing huilan failed during chaoshi water validation.",
		}
	if int(setup_context.player_unit.get("current_hp", 0)) != 28:
		return {
			"ok": false,
			"message": "huilan should heal the player for 8.",
		}
	if setup_context.get_status_stacks("player", "chaoshi") != 4:
		return {
			"ok": false,
			"message": "huilan should raise chaoshi from 3 to 4.",
		}

	var yongchao_result: Dictionary = _play_card_by_template(setup_context, "yongchao")
	if not bool(yongchao_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing yongchao failed during chaoshi water validation.",
		}
	if setup_context.draw_pile.size() != 1:
		return {
			"ok": false,
			"message": "yongchao should draw exactly 2 cards from the prepared draw pile.",
		}
	if setup_context.get_status_stacks("player", "chaoshi") != 5:
		return {
			"ok": false,
			"message": "yongchao should add 1 chaoshi when the player already has chaoshi.",
		}

	var dinghai_result: Dictionary = _play_card_by_template(setup_context, "dinghai_shuimu")
	if not bool(dinghai_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing dinghai_shuimu failed during chaoshi water validation.",
		}
	if int(setup_context.player_unit.get("block", 0)) != 32:
		return {
			"ok": false,
			"message": "dinghai_shuimu should bring the total block from 14 to 32.",
		}
	if int(setup_context.player_unit.get("energy", 0)) != 72:
		return {
			"ok": false,
			"message": "dinghai_shuimu should net -3 spirit qi after restoring 12 and paying 15.",
		}
	if setup_context.draw_pile.size() != 0:
		return {
			"ok": false,
			"message": "dinghai_shuimu should draw 1 extra card when chaoshi is present.",
		}
	if setup_context.get_status_stacks("player", "chaoshi") != 5:
		return {
			"ok": false,
			"message": "dinghai_shuimu should not consume or alter chaoshi when only checking for presence.",
		}

	setup_context.end_player_turn()
	if setup_context.get_status_stacks("player", "chaoshi") != 5:
		return {
			"ok": false,
			"message": "Chaoshi should not decay across turns after the water setup chain.",
		}

	var dielang_context = _create_battle_context({
		"battle_name": "Dielang Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [dielang_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Dielang Dummy",
				"max_hp": 60,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Dielang Validation",
		},
	})
	if dielang_context == null:
		return {
			"ok": false,
			"message": "Failed to create the dielang validation battle context.",
		}
	dielang_context.hand = [dielang_card.duplicate(true)]
	dielang_context.draw_pile = []
	dielang_context.discard_pile = []
	dielang_context.exhaust_pile = []
	dielang_context.player_unit["energy"] = 100
	dielang_context.apply_status("player", "chaoshi", 4, {"unit_id": "player"})
	var dielang_enemy_id := str(dielang_context.enemy_units[0].get("unit_id", ""))
	var dielang_before_damage_events := _count_presentation_events(dielang_context, "damage_applied")
	var dielang_result: Dictionary = _play_card_by_template(dielang_context, "dielang_ji")
	if not bool(dielang_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing dielang_ji failed during chaoshi water validation.",
		}
	if int(dielang_result.get("consumed_status_stacks", 0)) != 2:
		return {
			"ok": false,
			"message": "dielang_ji should consume at most 2 chaoshi stacks even when more are available.",
		}
	if dielang_context.get_status_stacks("player", "chaoshi") != 2:
		return {
			"ok": false,
			"message": "dielang_ji should leave 2 chaoshi stacks after consuming from 4.",
		}
	if _get_enemy_hp(dielang_context, dielang_enemy_id) != 36:
		return {
			"ok": false,
			"message": "dielang_ji should deal 12 + 6 + 6 damage after consuming 2 chaoshi.",
		}
	if _count_presentation_events(dielang_context, "damage_applied") - dielang_before_damage_events != 3:
		return {
			"ok": false,
			"message": "dielang_ji should resolve exactly three damage applications when 2 chaoshi are consumed.",
		}

	var jingtao_low_context = _create_battle_context({
		"battle_name": "Jingtao Low Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [jingtao_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Jingtao Low Dummy",
				"max_hp": 40,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Jingtao Low Validation",
		},
	})
	if jingtao_low_context == null:
		return {
			"ok": false,
			"message": "Failed to create the jingtao low-threshold validation battle context.",
		}
	jingtao_low_context.hand = [jingtao_card.duplicate(true)]
	jingtao_low_context.draw_pile = []
	jingtao_low_context.discard_pile = []
	jingtao_low_context.exhaust_pile = []
	jingtao_low_context.player_unit["energy"] = 100
	jingtao_low_context.apply_status("player", "chaoshi", 2, {"unit_id": "player"})
	var jingtao_low_enemy_id := str(jingtao_low_context.enemy_units[0].get("unit_id", ""))
	var jingtao_low_result: Dictionary = _play_card_by_template(jingtao_low_context, "jingtao_paian")
	if not bool(jingtao_low_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing jingtao_paian failed during the unmet-threshold chaoshi validation path.",
		}
	if bool(jingtao_low_result.get("condition_met", true)):
		return {
			"ok": false,
			"message": "jingtao_paian should not report its threshold branch as met below 3 chaoshi.",
		}
	if jingtao_low_context.get_status_stacks("player", "chaoshi") != 2:
		return {
			"ok": false,
			"message": "jingtao_paian should not consume chaoshi when the threshold is not met.",
		}
	if _get_enemy_hp(jingtao_low_context, jingtao_low_enemy_id) != 20:
		return {
			"ok": false,
			"message": "jingtao_paian should deal only 20 damage below the 3-chaoshi threshold.",
		}

	var jingtao_high_context = _create_battle_context({
		"battle_name": "Jingtao High Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [jingtao_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Jingtao High Dummy",
				"max_hp": 50,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Jingtao High Validation",
		},
	})
	if jingtao_high_context == null:
		return {
			"ok": false,
			"message": "Failed to create the jingtao high-threshold validation battle context.",
		}
	jingtao_high_context.hand = [jingtao_card.duplicate(true)]
	jingtao_high_context.draw_pile = []
	jingtao_high_context.discard_pile = []
	jingtao_high_context.exhaust_pile = []
	jingtao_high_context.player_unit["energy"] = 100
	jingtao_high_context.apply_status("player", "chaoshi", 3, {"unit_id": "player"})
	var jingtao_high_enemy_id := str(jingtao_high_context.enemy_units[0].get("unit_id", ""))
	var jingtao_high_result: Dictionary = _play_card_by_template(jingtao_high_context, "jingtao_paian")
	if not bool(jingtao_high_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing jingtao_paian failed during the met-threshold chaoshi validation path.",
		}
	if not bool(jingtao_high_result.get("condition_met", false)):
		return {
			"ok": false,
			"message": "jingtao_paian should report its threshold branch as met at 3 chaoshi.",
		}
	if int(jingtao_high_result.get("consumed_status_stacks", 0)) != 3:
		return {
			"ok": false,
			"message": "jingtao_paian should consume exactly 3 chaoshi at the threshold.",
		}
	if jingtao_high_context.has_status("player", "chaoshi"):
		return {
			"ok": false,
			"message": "jingtao_paian should remove chaoshi entirely after consuming all 3 stacks.",
		}
	if _get_enemy_hp(jingtao_high_context, jingtao_high_enemy_id) != 18:
		return {
			"ok": false,
			"message": "jingtao_paian should deal 32 damage when the threshold is met.",
		}

	var canghai_context = _create_battle_context({
		"battle_name": "Canghai Validation",
		"player": player_runtime.build_battle_player_payload(),
		"player_deck": [canghai_card],
		"enemies": [
			{
				"template_id": "standard_attack_test_dummy",
				"display_name": "Canghai Dummy",
				"max_hp": 60,
				"position": {
					"row_index": 3,
					"column_index": 1,
				},
			},
		],
		"config": {
			"player_spirit_qi_per_turn": 100,
			"cards_per_turn": 0,
			"max_hand_size": 10,
			"battle_name": "Canghai Validation",
		},
	})
	if canghai_context == null:
		return {
			"ok": false,
			"message": "Failed to create the canghai validation battle context.",
		}
	canghai_context.hand = [canghai_card.duplicate(true)]
	canghai_context.draw_pile = []
	canghai_context.discard_pile = []
	canghai_context.exhaust_pile = []
	canghai_context.player_unit["energy"] = 100
	canghai_context.apply_status("player", "chaoshi", 5, {"unit_id": "player"})
	var canghai_enemy_id := str(canghai_context.enemy_units[0].get("unit_id", ""))
	var canghai_before_damage_events := _count_presentation_events(canghai_context, "damage_applied")
	var canghai_result: Dictionary = _play_card_by_template(canghai_context, "canghai_nutao")
	if not bool(canghai_result.get("ok", false)):
		return {
			"ok": false,
			"message": "Playing canghai_nutao failed during chaoshi water validation.",
		}
	if not bool(canghai_result.get("condition_met", false)):
		return {
			"ok": false,
			"message": "canghai_nutao should report its threshold branch as met at 5 chaoshi.",
		}
	if int(canghai_result.get("consumed_status_stacks", 0)) != 5:
		return {
			"ok": false,
			"message": "canghai_nutao should consume exactly 5 chaoshi at the threshold.",
		}
	if canghai_context.has_status("player", "chaoshi"):
		return {
			"ok": false,
			"message": "canghai_nutao should remove chaoshi after consuming all 5 stacks.",
		}
	if _get_enemy_hp(canghai_context, canghai_enemy_id) != 15:
		return {
			"ok": false,
			"message": "canghai_nutao should deal 15 damage three times when the threshold is met.",
		}
	var canghai_damage_events := _count_presentation_events(canghai_context, "damage_applied") - canghai_before_damage_events
	if canghai_damage_events != 3:
		return {
			"ok": false,
			"message": "canghai_nutao should emit exactly three damage applications at 5 chaoshi.",
		}

	return {
		"ok": true,
		"details": {
			"water_setup_final_chaoshi": setup_context.get_status_stacks("player", "chaoshi"),
			"water_dielang_remaining_chaoshi": dielang_context.get_status_stacks("player", "chaoshi"),
			"water_jingtao_enemy_hp": _get_enemy_hp(jingtao_high_context, jingtao_high_enemy_id),
			"water_canghai_damage_events": canghai_damage_events,
		},
	}


func _run_map_entry_validation() -> Dictionary:
	var map_library: Node = _root().get_node("MapLibrary")
	var battle_router: Node = _root().get_node("BattleRouter")
	var map_router: Node = _root().get_node("MapRouter")
	var map_runtime: Node = _root().get_node("MapRuntime")
	var point_data: Dictionary = map_library.get_point_definition("zhongzhou_region", "battle_standard_attack_5x5_test_point")
	if point_data.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou standard attack battle point.",
		}
	if str(point_data.get("battle_preset_id", "")) != "standard_attack_5x5_test":
		return {
			"ok": false,
			"message": "Zhongzhou standard attack battle point is missing the preset binding.",
		}

	var battle_request: Dictionary = battle_router.build_battle_request_by_preset("standard_attack_5x5_test")
	var enemies: Array = battle_request.get("enemies", [])
	if enemies.size() != 4:
		return {
			"ok": false,
			"message": "Standard attack preset should build 4 enemies.",
		}

	var expected_counts := {1: 2, 2: 1, 3: 1, 4: 0, 5: 0}
	var actual_counts := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	for enemy_data in enemies:
		var position: Dictionary = enemy_data.get("position", {})
		var column_index := int(position.get("column_index", 0))
		if actual_counts.has(column_index):
			actual_counts[column_index] = int(actual_counts.get(column_index, 0)) + 1

	for column_index in expected_counts.keys():
		if int(actual_counts.get(column_index, 0)) != int(expected_counts.get(column_index, 0)):
			return {
				"ok": false,
				"message": "Standard attack preset produced the wrong enemy count for column %s." % column_index,
			}

	var chest_point: Dictionary = map_library.get_point_definition("zhongzhou_region", "card_linkage_test_chest_point")
	if chest_point.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou card linkage chest point.",
		}
	if str(chest_point.get("interaction_type", "")) != "open_item_container":
		return {
			"ok": false,
			"message": "Card linkage chest point is missing the open_item_container interaction.",
		}
	if str(chest_point.get("container_id", "")) != "zhongzhou_linkage_test_chest":
		return {
			"ok": false,
			"message": "Card linkage chest point is missing the expected container binding.",
		}
	if str(chest_point.get("container_template_id", "")) != "zhongzhou_linkage_test_chest":
		return {
			"ok": false,
			"message": "Card linkage chest point is missing the expected template binding.",
		}
	if not str(chest_point.get("test_profile_id", "")).is_empty():
		return {
			"ok": false,
			"message": "Card linkage chest point should no longer reset runtime via test_profile_id.",
		}

	var supply_point: Dictionary = map_library.get_point_definition("zhongzhou_region", "supply_chest_point")
	if supply_point.is_empty():
		return {
			"ok": false,
			"message": "Missing Zhongzhou supply chest point.",
		}
	if str(supply_point.get("interaction_type", "")) != "open_item_container":
		return {
			"ok": false,
			"message": "Supply chest point is missing the open_item_container interaction.",
		}
	if str(supply_point.get("container_id", "")) != "zhongzhou_supply_chest":
		return {
			"ok": false,
			"message": "Supply chest point is missing the expected container binding.",
		}
	if str(supply_point.get("container_template_id", "")) != "zhongzhou_supply_chest":
		return {
			"ok": false,
			"message": "Supply chest point is missing the expected template binding.",
		}

	if map_library.has_map("world_overview"):
		return {
			"ok": false,
			"message": "Legacy world_overview should no longer be an active map definition.",
		}
	if map_library.get_default_world_map_id() != "hanshuang_huangyuan_region":
		return {
			"ok": false,
			"message": "Default active map should now start from Hanshuang entry map.",
		}

	var expected_hanshuang_targets := {
		"hanshuang_huangyuan_region": ["hanshuang_huangyuan_huanglieren_canwu"],
		"hanshuang_huangyuan_huanglieren_canwu": [
			"hanshuang_huangyuan_region",
			"hanshuang_huangyuan_canhuo_yingdi",
			"hanshuang_huangyuan_maigu_xuepo",
		],
		"hanshuang_huangyuan_canhuo_yingdi": [
			"hanshuang_huangyuan_huanglieren_canwu",
			"hanshuang_huangyuan_guzhanchang_bianyuan",
		],
		"hanshuang_huangyuan_maigu_xuepo": [
			"hanshuang_huangyuan_huanglieren_canwu",
			"hanshuang_huangyuan_guzhanchang_bianyuan",
			"hanshuang_huangyuan_donghe_liekou",
		],
		"hanshuang_huangyuan_guzhanchang_bianyuan": [
			"hanshuang_huangyuan_canhuo_yingdi",
			"hanshuang_huangyuan_maigu_xuepo",
			"hanshuang_huangyuan_shoushitai_yizhi",
			"beijiang_region",
		],
		"hanshuang_huangyuan_donghe_liekou": [
			"hanshuang_huangyuan_maigu_xuepo",
			"xibian_dashan_region",
		],
		"hanshuang_huangyuan_shoushitai_yizhi": [
			"hanshuang_huangyuan_guzhanchang_bianyuan",
		],
	}

	var expected_single_region_targets := {
		"beijiang_region": ["hanshuang_huangyuan_region", "donghai_lieguo_region", "zhongzhou_region"],
		"donghai_lieguo_region": ["beijiang_region", "luanxinghai_region"],
		"xibian_dashan_region": ["hanshuang_huangyuan_region", "huangsha_feicheng_region", "zhongzhou_region"],
		"zhongzhou_region": ["beijiang_region", "xibian_dashan_region", "luanxinghai_region", "nanman_region"],
		"luanxinghai_region": ["donghai_lieguo_region", "zhongzhou_region", "dayu_region"],
		"huangsha_feicheng_region": ["xibian_dashan_region", "nanman_region"],
		"nanman_region": ["huangsha_feicheng_region", "zhongzhou_region", "dayu_region"],
		"dayu_region": ["luanxinghai_region", "nanman_region"],
	}

	for map_id_key in expected_hanshuang_targets.keys():
		var hanshuang_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if hanshuang_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing Hanshuang region map %s." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(hanshuang_definition.get("points", [])), expected_hanshuang_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Hanshuang region map %s has the wrong target graph." % str(map_id_key),
			}

	for map_id_key in expected_single_region_targets.keys():
		var region_definition: Dictionary = map_library.get_map_definition(str(map_id_key))
		if region_definition.is_empty():
			return {
				"ok": false,
				"message": "Missing active single-region map %s." % str(map_id_key),
			}
		if str(region_definition.get("scene_type", "")) != "region":
			return {
				"ok": false,
				"message": "Active state map %s should use scene_type = region." % str(map_id_key),
			}
		if str(region_definition.get("parent_world_id", "")).is_empty() == false:
			return {
				"ok": false,
				"message": "Active single-region map %s should not keep a legacy parent world binding." % str(map_id_key),
			}
		if not _same_string_set(_collect_point_target_map_ids(region_definition.get("points", [])), expected_single_region_targets[map_id_key]):
			return {
				"ok": false,
				"message": "Active state map %s has the wrong state-exit graph." % str(map_id_key),
			}
		for region_point in region_definition.get("points", []):
			if not (region_point is Dictionary):
				continue
			if str(region_point.get("interaction_type", "")) == "return_parent":
				return {
					"ok": false,
					"message": "Active state map %s still contains a legacy return_parent point." % str(map_id_key),
				}
			var point_label := str(region_point.get("label", ""))
			var point_description := str(region_point.get("description", ""))
			if point_label.find("九州总览") >= 0 or point_description.find("九州总览") >= 0:
				return {
					"ok": false,
					"message": "Active state map %s still exposes legacy world-overview wording." % str(map_id_key),
				}

	map_runtime.start_new_run()
	if str(map_runtime.current_scene_id) != "hanshuang_huangyuan_region":
		return {
			"ok": false,
			"message": "Starting map runtime should land directly on Hanshuang entry map.",
		}
	if str(map_runtime.current_world_map_id) != "hanshuang_huangyuan_region":
		return {
			"ok": false,
			"message": "Starting map runtime should not keep a hidden world_overview parent.",
		}

	if not map_router.handle_interaction_point("hanshuang_huangyuan_region", "path_to_huanglieren_canwu"):
		return {
			"ok": false,
			"message": "Failed to move from 断角瞭望台 to 荒猎人残屋.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_huanglieren_canwu", "path_to_maigu_xuepo"):
		return {
			"ok": false,
			"message": "Failed to move from 荒猎人残屋 to 埋骨雪坡.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_maigu_xuepo", "path_to_donghe_liekou"):
		return {
			"ok": false,
			"message": "Failed to move from 埋骨雪坡 to 冻河裂口.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_donghe_liekou", "exit_to_xibian_dashan"):
		return {
			"ok": false,
			"message": "冻河裂口 should exit into 西边大山.",
		}
	if str(map_runtime.current_scene_id) != "xibian_dashan_region":
		return {
			"ok": false,
			"message": "Exit B should land on xibian_dashan_region.",
		}
	if str(map_runtime.current_world_map_id) != "xibian_dashan_region":
		return {
			"ok": false,
			"message": "Xibian Dashan should now be a direct active state map, not a child of world_overview.",
		}
	if not map_router.handle_interaction_point("xibian_dashan_region", "exit_to_zhongzhou"):
		return {
			"ok": false,
			"message": "Xibian Dashan should connect directly to Zhongzhou via state exit.",
		}
	if str(map_runtime.current_scene_id) != "zhongzhou_region":
		return {
			"ok": false,
			"message": "Xibian Dashan -> Zhongzhou should land on zhongzhou_region.",
		}
	if not map_router.handle_interaction_point("zhongzhou_region", "exit_to_nanman"):
		return {
			"ok": false,
			"message": "Zhongzhou should connect directly to Nanman via state exit.",
		}
	if str(map_runtime.current_scene_id) != "nanman_region":
		return {
			"ok": false,
			"message": "Zhongzhou -> Nanman should land on nanman_region.",
		}
	if not map_router.handle_interaction_point("nanman_region", "exit_to_dayu"):
		return {
			"ok": false,
			"message": "Nanman should connect directly to Dayu via state exit.",
		}
	if str(map_runtime.current_scene_id) != "dayu_bianguan":
		return {
			"ok": false,
			"message": "Nanman -> Dayu should land on dayu_bianguan.",
		}
	if not map_router.handle_interaction_point("dayu_bianguan", "path_to_yujing_huangdu"):
		return {
			"ok": false,
			"message": "Bianguan should connect inward to Yujing Huangdu.",
		}
	if not map_router.handle_interaction_point("dayu_region", "path_to_zhenxiansi_zongfu"):
		return {
			"ok": false,
			"message": "Yujing Huangdu should connect inward to Zhenxiansi Zongfu.",
		}
	if not map_router.handle_interaction_point("dayu_zhenxiansi_zongfu", "path_to_luanxinghai_kou"):
		return {
			"ok": false,
			"message": "Zhenxiansi Zongfu should connect inward to Luanxinghai Kou.",
		}
	if not map_router.handle_interaction_point("dayu_luanxinghai_kou", "exit_to_luanxinghai"):
		return {
			"ok": false,
			"message": "Luanxinghai Kou should connect directly to Luanxinghai via the dedicated package exit.",
		}
	if str(map_runtime.current_scene_id) != "luanxinghai_zhennan_dao":
		return {
			"ok": false,
			"message": "Dayu -> Luanxinghai should land on luanxinghai_zhennan_dao.",
		}
	if not map_router.handle_interaction_point("luanxinghai_zhennan_dao", "path_to_chenzhu_zhou"):
		return {
			"ok": false,
			"message": "Zhennan Dao should connect inward to Chenzhu Zhou.",
		}
	if not map_router.handle_interaction_point("luanxinghai_chenzhu_zhou", "path_to_longgong"):
		return {
			"ok": false,
			"message": "Chenzhu Zhou should connect inward to Longgong.",
		}
	if not map_router.handle_interaction_point("luanxinghai_longgong", "path_to_tianjing_jiao"):
		return {
			"ok": false,
			"message": "Longgong should connect inward to Tianjing Jiao.",
		}
	if not map_router.handle_interaction_point("luanxinghai_tianjing_jiao", "path_to_wangdong_dao"):
		return {
			"ok": false,
			"message": "Tianjing Jiao should connect outward to Wangdong Dao.",
		}
	if not map_router.handle_interaction_point("luanxinghai_wangdong_dao", "exit_to_donghai"):
		return {
			"ok": false,
			"message": "Wangdong Dao should connect directly to Donghai Lieguo via the dedicated package exit.",
		}
	if str(map_runtime.current_scene_id) != "donghai_lieguo_cangming_zong":
		return {
			"ok": false,
			"message": "Luanxinghai -> Donghai Lieguo should land on donghai_lieguo_cangming_zong.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_cangming_zong", "path_to_chuling_guo"):
		return {
			"ok": false,
			"message": "Cangming Zong should connect inward to Chuling Guo.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_chuling_guo", "path_to_hengchuan_guo"):
		return {
			"ok": false,
			"message": "Chuling Guo should connect inward to Hengchuan Guo.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_region", "path_to_heluo_guo"):
		return {
			"ok": false,
			"message": "Hengchuan Guo should connect inward to Heluo Guo.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_heluo_guo", "path_to_xuanyue_zong"):
		return {
			"ok": false,
			"message": "Heluo Guo should connect outward to Xuanyue Zong.",
		}
	if not map_router.handle_interaction_point("donghai_lieguo_xuanyue_zong", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "Xuanyue Zong should connect directly to Beijiang via the dedicated package exit.",
		}
	if str(map_runtime.current_scene_id) != "beijiang_region":
		return {
			"ok": false,
			"message": "Donghai Lieguo -> Beijiang should land on beijiang_region.",
		}
	if not map_router.handle_interaction_point("beijiang_region", "exit_to_hanshuang"):
		return {
			"ok": false,
			"message": "Beijiang should connect directly back to Hanshuang via state exit.",
		}
	if str(map_runtime.current_scene_id) != "hanshuang_huangyuan_region":
		return {
			"ok": false,
			"message": "Beijiang -> Hanshuang should land on Hanshuang entry map.",
		}
	if str(map_runtime.current_spawn_id) != "from_beijiang":
		return {
			"ok": false,
			"message": "Beijiang -> Hanshuang should use the Beijiang-facing spawn anchor.",
		}

	map_runtime.start_new_run()
	if not map_router.handle_interaction_point("hanshuang_huangyuan_region", "path_to_huanglieren_canwu"):
		return {
			"ok": false,
			"message": "Failed to move from 断角瞭望台 to 荒猎人残屋 for exit A validation.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_huanglieren_canwu", "path_to_canhuo_yingdi"):
		return {
			"ok": false,
			"message": "Failed to move from 荒猎人残屋 to 残火营地.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_canhuo_yingdi", "path_to_guzhanchang_bianyuan"):
		return {
			"ok": false,
			"message": "Failed to move from 残火营地 to 冰封古战场边缘.",
		}
	if not map_router.handle_interaction_point("hanshuang_huangyuan_guzhanchang_bianyuan", "exit_to_beijiang"):
		return {
			"ok": false,
			"message": "冰封古战场边缘 should exit directly into 北疆.",
		}
	if str(map_runtime.current_scene_id) != "beijiang_region":
		return {
			"ok": false,
			"message": "Exit A should land on beijiang_region.",
		}
	if str(map_runtime.current_spawn_id) != "from_hanshuang":
		return {
			"ok": false,
			"message": "Hanshuang exit A should use the Hanshuang-facing spawn anchor in Beijiang.",
		}

	return {
		"ok": true,
		"details": {
			"map_entry_point": str(point_data.get("point_id", "")),
			"map_entry_preset": str(point_data.get("battle_preset_id", "")),
			"preset_enemy_count": enemies.size(),
			"card_linkage_chest_point": str(chest_point.get("point_id", "")),
			"default_active_map": map_library.get_default_world_map_id(),
			"hanshuang_region_entry": "hanshuang_huangyuan_region",
			"hanshuang_exit_a_target": "beijiang_region",
			"hanshuang_exit_b_target": "xibian_dashan_region",
		},
	}


func _collect_point_target_map_ids(points: Array) -> Array:
	var target_map_ids: Array = []
	for point_data in points:
		if not (point_data is Dictionary):
			continue
		var target_map_id := str(point_data.get("target_map_id", ""))
		if target_map_id.is_empty() or target_map_ids.has(target_map_id):
			continue
		target_map_ids.append(target_map_id)
	return target_map_ids


func _same_string_set(actual_entries: Array, expected_entries: Array) -> bool:
	var actual_values: Array = []
	for value in actual_entries:
		actual_values.append(str(value))
	actual_values.sort()

	var expected_values: Array = []
	for value in expected_entries:
		expected_values.append(str(value))
	expected_values.sort()

	return actual_values == expected_values


func _create_battle_context(request: Dictionary):
	var battle_context := BattleContext.new()
	battle_context.initialize(request, {
		"card_library": _root().get_node("CardLibrary"),
		"card_effect_registry": _root().get_node("CardEffectRegistry"),
		"enemy_library": _root().get_node("EnemyLibrary"),
	})
	return battle_context


func _play_card_by_template(battle_context, template_id: String) -> Dictionary:
	var target_card := _find_card_in_hand(battle_context, template_id)
	if target_card.is_empty():
		return {
			"ok": false,
			"message": "Card %s is not in hand." % template_id,
		}
	return battle_context.play_card_instance(str(target_card.get("instance_id", "")))


func _find_card_in_hand(battle_context, template_id: String) -> Dictionary:
	for card_instance in battle_context.hand:
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) == template_id:
			return card_instance.duplicate(true)
	return {}


func _find_hand_view_model_cost(hand_view_models: Array, template_id: String) -> int:
	for hand_view_model in hand_view_models:
		if not (hand_view_model is Dictionary):
			continue
		if str(hand_view_model.get("template_id", hand_view_model.get("card_id", ""))) != template_id:
			continue
		return int(hand_view_model.get("cost", -1))
	return -1


func _assert_spirit_qi_denied_play(battle_context, template_id: String, expected_spirit_qi: int) -> Dictionary:
	var play_result: Dictionary = _play_card_by_template(battle_context, template_id)
	if bool(play_result.get("ok", true)):
		return {
			"ok": false,
			"message": "%s should fail when the player lacks enough spirit qi." % template_id,
		}
	if str(play_result.get("message", "")) != "灵气不足。":
		return {
			"ok": false,
			"message": "%s should return 灵气不足。 when the player lacks spirit qi." % template_id,
		}
	if int(battle_context.player_unit.get("energy", 0)) != expected_spirit_qi:
		return {
			"ok": false,
			"message": "%s should not change current spirit qi on a failed play." % template_id,
		}
	return {
		"ok": true,
	}


func _find_card_instance_by_template(player_runtime: Node, template_id: String) -> Dictionary:
	for card_instance in player_runtime.get_owned_card_instances():
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) == template_id:
			return card_instance.duplicate(true)
	return {}


func _find_card_instances_by_template(player_runtime: Node, template_id: String, limit := -1) -> Array:
	var matches: Array = []
	for card_instance in player_runtime.get_owned_card_instances():
		if str(card_instance.get("template_id", card_instance.get("card_id", ""))) != template_id:
			continue
		matches.append(card_instance.duplicate(true))
		if limit >= 0 and matches.size() >= limit:
			break
	return matches


func _find_item_instance_by_template(player_runtime: Node, template_id: String) -> Dictionary:
	for item_instance in player_runtime.get_owned_item_instances():
		if str(item_instance.get("template_id", "")) == template_id:
			return item_instance.duplicate(true)
	return {}


func _collect_templates_from_entries(entries: Array) -> Array:
	var templates: Array = []
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var item_view_model: Dictionary = entry.get("item_view_model", {})
		var template_id := str(item_view_model.get("template_id", ""))
		if template_id.is_empty():
			continue
		templates.append(template_id)
	return templates


func _find_entry_by_template(entries: Array, template_id: String) -> Dictionary:
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var item_view_model: Dictionary = entry.get("item_view_model", {})
		if str(item_view_model.get("template_id", "")) == template_id:
			return entry.duplicate(true)
	return {}


func _container_is_empty(container_id: String) -> bool:
	return _count_container_items(container_id) == 0


func _count_container_items(container_id: String) -> int:
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var count := 0
	var slot_count: int = player_runtime.get_external_container_slot_count(container_id)
	for slot_index in range(slot_count):
		if not player_runtime.get_external_container_slot_instance_id(container_id, slot_index).is_empty():
			count += 1
	return count


func _count_non_empty_bag_slots(player_runtime: Node) -> int:
	var count := 0
	for slot_index in range(player_runtime.get_bag_capacity()):
		if not player_runtime.get_bag_slot_instance_id(slot_index).is_empty():
			count += 1
	return count


func _build_source(source_type: String, source_template_id: String, source_instance_id: String, source_logic_id: String) -> Dictionary:
	return {
		"grant_source_type": source_type,
		"grant_source_template_id": source_template_id,
		"grant_source_instance_id": source_instance_id,
		"grant_source_logic_id": source_logic_id,
	}


func _get_enemy_hp(battle_context, unit_id: String) -> int:
	for enemy in battle_context.enemy_units:
		if str(enemy.get("unit_id", "")) == unit_id:
			return int(enemy.get("current_hp", 0))
	return -1


func _count_alive_enemies_in_column(battle_context, column_index: int) -> int:
	return battle_context.get_alive_enemies_in_column(column_index).size()


func _event_history_contains(battle_context, event_type: String) -> bool:
	for event_entry in battle_context.event_history:
		if str(event_entry.get("event_type", "")) == event_type:
			return true
	return false


func _count_event_history(battle_context, event_type: String) -> int:
	var count := 0
	for event_entry in battle_context.event_history:
		if str(event_entry.get("event_type", "")) == event_type:
			count += 1
	return count


func _count_presentation_events(battle_context, event_type: String) -> int:
	var count := 0
	for event_entry in battle_context.presentation_bridge.peek_events():
		if str(event_entry.get("type", "")) == event_type:
			count += 1
	return count


func _logic_log_contains(battle_context, snippet: String) -> bool:
	for log_entry in battle_context.log_entries:
		if str(log_entry).find(snippet) != -1:
			return true
	return false


func _ensure_runtime_nodes() -> String:
	var required_nodes := [
		{"name": "PlayerRuntime", "script": PlayerRuntimeScript},
		{"name": "EquipmentService", "script": EquipmentServiceScript},
		{"name": "CardLibrary", "script": CardLibraryScript},
		{"name": "CardEffectRegistry", "script": CardEffectRegistryScript},
		{"name": "BattleRouter", "script": preload("res://autoload/battle_router_runtime.gd")},
		{"name": "EnemyLibrary", "script": EnemyLibraryScript},
		{"name": "ItemLibrary", "script": ItemLibraryScript},
		{"name": "ItemContainerService", "script": ItemContainerServiceScript},
		{"name": "MapLibrary", "script": preload("res://autoload/map_library_runtime.gd")},
		{"name": "EquipmentEffectRegistry", "script": EquipmentEffectRegistryScript},
	]
	for node_entry in required_nodes:
		var node_name := str(node_entry.get("name", ""))
		if _root().has_node(node_name):
			continue
		var script_resource = node_entry.get("script", null)
		if script_resource == null:
			return "Missing bootstrap script for %s." % node_name
		var node = script_resource.new()
		node.name = node_name
		_root().add_child(node)

	for node_name in [
		"PlayerRuntime",
		"EquipmentService",
		"CardLibrary",
		"CardEffectRegistry",
		"BattleRouter",
		"EnemyLibrary",
		"ItemLibrary",
		"ItemContainerService",
		"MapLibrary",
		"EquipmentEffectRegistry",
	]:
		var ready_node = _wait_for_runtime_node(node_name)
		if ready_node == null:
			return "Runtime node %s was not ready." % node_name
	return ""


func _wait_for_runtime_node(node_name: String, timeout_ms := 2000):
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() <= deadline:
		if _root().has_node(node_name):
			return _root().get_node(node_name)
		OS.delay_msec(25)
	return null


func _root() -> Window:
	return get_root()
