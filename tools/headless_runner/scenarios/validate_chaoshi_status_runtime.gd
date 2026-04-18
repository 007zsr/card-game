extends "res://tools/headless_runner/scenarios/validate_battle_framework_runtime.gd"


func _run_validation() -> String:
	reporter.mark_stage("stage_01_boot", {
		"script": "validate_chaoshi_status_runtime",
	})
	var autoload_error := _ensure_runtime_nodes()
	if not autoload_error.is_empty():
		return autoload_error

	reporter.mark_stage("stage_02_prepare_runtime", {})
	var player_runtime: Node = _root().get_node("PlayerRuntime")
	var card_effect_registry: Node = _root().get_node("CardEffectRegistry")
	var equipment_effect_registry: Node = _root().get_node("EquipmentEffectRegistry")
	card_effect_registry._register_effects()
	equipment_effect_registry._register_effects()
	player_runtime.start_new_game()

	var chaoshi_logic_result: Dictionary = _run_chaoshi_validation(player_runtime)
	if not chaoshi_logic_result.get("ok", false):
		return str(chaoshi_logic_result.get("message", "Chaoshi logic validation failed."))
	reporter.heartbeat("", chaoshi_logic_result.get("details", {}))

	reporter.mark_stage("stage_03_validate_battle_scene", {})
	var battle_scene_validation_result: Dictionary = await _validate_battle_scene_status_bar()
	if not battle_scene_validation_result.get("ok", false):
		return str(battle_scene_validation_result.get("message", "Chaoshi battle scene validation failed."))
	reporter.heartbeat("", {
		"battle_scene_status_bar": "chaoshi_ok",
	})

	reporter.mark_stage("stage_04_shutdown", {})
	return ""
