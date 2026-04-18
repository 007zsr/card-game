extends RefCounted

var external_action_handlers: Dictionary = {}


func register_action_handler(action_type: String, handler: Callable) -> void:
	if action_type.is_empty() or not handler.is_valid():
		return
	external_action_handlers[action_type] = handler


func unregister_action_handler(action_type: String) -> void:
	external_action_handlers.erase(action_type)


func execute_actions(actions: Array, context: Dictionary = {}) -> Dictionary:
	var result := {
		"requested_next_node_id": "",
		"should_end_dialogue": false,
		"deferred_actions": [],
	}

	for action_data in actions:
		if not (action_data is Dictionary):
			continue
		_apply_action(action_data, context, result)

	return result


func run_deferred_actions(actions: Array, context: Dictionary = {}) -> void:
	for action_data in actions:
		if not (action_data is Dictionary):
			continue

		var action_type := str(action_data.get("type", ""))
		match action_type:
			"start_battle":
				_get_battle_router().start_battle(action_data.get("battle_request", {}).duplicate(true))
			"open_shop", "advance_quest":
				if external_action_handlers.has(action_type):
					var handler: Callable = external_action_handlers[action_type]
					handler.call(action_data, context)
				else:
					push_warning("Dialogue deferred action not wired: %s payload=%s" % [action_type, JSON.stringify(action_data)])
			"open_reward_container":
				if external_action_handlers.has(action_type):
					var reward_handler: Callable = external_action_handlers[action_type]
					reward_handler.call(action_data, context)
				elif not _run_reward_container_fallback(action_data, context):
					push_warning("Dialogue deferred action not wired: %s payload=%s" % [action_type, JSON.stringify(action_data)])
			_:
				push_warning("Unknown deferred dialogue action: %s" % action_type)


func _apply_action(action_data: Dictionary, context: Dictionary, result: Dictionary) -> void:
	var action_type := str(action_data.get("type", ""))
	var state: Node = _get_state()
	var player_runtime: Node = _get_player_runtime()

	match action_type:
		"", "noop":
			return
		"goto_node":
			result["requested_next_node_id"] = str(action_data.get("node_id", action_data.get("next_node_id", "")))
		"end_dialogue":
			result["should_end_dialogue"] = true
		"set_flag":
			state.set_flag(str(action_data.get("key", "")), bool(action_data.get("value", true)))
		"clear_flag":
			state.clear_flag(str(action_data.get("key", "")))
		"add_value":
			state.add_value(str(action_data.get("key", "")), action_data.get("value", 0.0))
		"set_value":
			state.set_value(str(action_data.get("key", "")), action_data.get("value", 0.0))
		"add_tag":
			state.add_tag(str(action_data.get("tag", action_data.get("key", ""))))
		"remove_tag":
			state.remove_tag(str(action_data.get("tag", action_data.get("key", ""))))
		"mark_met":
			state.mark_met(str(action_data.get("key", "")))
		"grant_item":
			var item_template_id := str(action_data.get("template_id", ""))
			var added_item: Dictionary = player_runtime.add_item_instance_to_bag(item_template_id, -1, true)
			if added_item.is_empty():
				push_warning("Failed to grant item: %s" % item_template_id)
		"grant_card":
			var card_template_id := str(action_data.get("template_id", ""))
			var card_amount: int = maxi(int(action_data.get("amount", 1)), 0)
			var added_cards: Array = player_runtime.grant_cards_from_source(
				card_template_id,
				card_amount,
				_build_card_grant_source(action_data, context),
				true
			)
			if added_cards.is_empty():
				push_warning("Failed to grant card: %s" % card_template_id)
		"start_battle":
			result["deferred_actions"].append({
				"type": "start_battle",
				"battle_request": _build_battle_request(action_data, context),
			})
		"open_shop", "advance_quest", "open_reward_container":
			result["deferred_actions"].append(action_data.duplicate(true))
		_:
			if external_action_handlers.has(action_type):
				var handler: Callable = external_action_handlers[action_type]
				handler.call(action_data, context)
			else:
				push_warning("Unknown dialogue action: %s" % action_type)


func _build_battle_request(action_data: Dictionary, context: Dictionary) -> Dictionary:
	var player_runtime: Node = _get_player_runtime()
	if not player_runtime.has_active_run:
		player_runtime.start_new_game()

	var battle_request: Dictionary = action_data.get("battle_request", {}).duplicate(true)
	if battle_request.is_empty():
		battle_request = {
			"battle_name": str(action_data.get("battle_name", "对话触发战斗")),
			"return_page_key": str(action_data.get("return_page_key", "map")),
			"player": player_runtime.build_battle_player_payload(),
			"player_deck": player_runtime.get_owned_card_instances(),
			"enemies": action_data.get("enemies", []).duplicate(true),
			"config": action_data.get("config", {}).duplicate(true),
		}

	if not battle_request.has("player"):
		battle_request["player"] = player_runtime.build_battle_player_payload()
	if not battle_request.has("player_deck"):
		battle_request["player_deck"] = player_runtime.get_owned_card_instances()
	if not battle_request.has("return_page_key"):
		battle_request["return_page_key"] = str(action_data.get("return_page_key", "map"))
	if action_data.has("post_battle_dialogue_id"):
		battle_request["post_battle_dialogue_id"] = str(action_data.get("post_battle_dialogue_id", ""))
	if action_data.has("post_battle_dialogue_by_result"):
		battle_request["post_battle_dialogue_by_result"] = action_data.get("post_battle_dialogue_by_result", {}).duplicate(true)
	battle_request["dialogue_context"] = context.duplicate(true)
	return battle_request


func _run_reward_container_fallback(action_data: Dictionary, context: Dictionary) -> bool:
	var root: Window = Engine.get_main_loop().root
	if not root.has_node("ItemContainerService") or not root.has_node("MapRouter"):
		return false

	var reward_items := _resolve_reward_item_entries(action_data)
	if reward_items.is_empty():
		return false

	var metadata := _build_reward_container_metadata(action_data, context)
	var create_result: Dictionary = root.get_node("ItemContainerService").create_temporary_container(
		reward_items,
		metadata
	)
	if not bool(create_result.get("ok", false)):
		return false

	var payload: Dictionary = create_result.get("payload", {})
	var container_id := str(payload.get("container_id", ""))
	if container_id.is_empty():
		return false

	var map_router: Node = root.get_node("MapRouter")
	var host_page: Variant = map_router.get("host_page")
	if host_page == null or not is_instance_valid(host_page):
		return false
	if not host_page.has_method("open_item_container"):
		return false

	host_page.call("open_item_container", container_id, metadata)
	return true


func _resolve_reward_item_entries(action_data: Dictionary) -> Array:
	for candidate in [
		action_data.get("item_entries", null),
		action_data.get("reward_items", null),
		action_data.get("items", null),
	]:
		if candidate is Array and not (candidate as Array).is_empty():
			return (candidate as Array).duplicate(true)
	return []


func _build_reward_container_metadata(action_data: Dictionary, context: Dictionary) -> Dictionary:
	var trigger_context: Dictionary = context.get("trigger_context", {})
	var metadata := action_data.duplicate(true)
	metadata["display_name"] = str(metadata.get("display_name", "任务奖励箱"))
	metadata["description"] = str(
		metadata.get("description", "该奖励容器会复用统一箱子拿取链，领取后直接落入玩家背包。")
	)
	metadata["source_type"] = str(metadata.get("source_type", "temporary_reward"))
	metadata["lifecycle_type"] = str(metadata.get("lifecycle_type", "temporary"))
	metadata["auto_destroy_when_empty"] = bool(metadata.get("auto_destroy_when_empty", true))
	metadata["trigger_source"] = str(trigger_context.get("trigger_source", "dialogue"))
	metadata["source_template_id"] = str(
		metadata.get("source_template_id", context.get("dialogue_id", "dialogue_reward_container"))
	)
	metadata["source_instance_id"] = str(
		metadata.get("source_instance_id", trigger_context.get("trigger_entity_key", "dialogue_reward"))
	)
	metadata["source_logic_id"] = str(
		metadata.get("source_logic_id", context.get("node_id", "reward_container"))
	)
	return metadata


func _get_state() -> Node:
	return Engine.get_main_loop().root.get_node("DialogueState")


func _get_player_runtime() -> Node:
	return Engine.get_main_loop().root.get_node("PlayerRuntime")


func _get_battle_router() -> Node:
	return Engine.get_main_loop().root.get_node("BattleRouter")


func _build_card_grant_source(action_data: Dictionary, context: Dictionary) -> Dictionary:
	return {
		"grant_source_type": str(action_data.get("grant_source_type", action_data.get("source_type", "dialogue"))),
		"grant_source_template_id": str(
			action_data.get(
				"grant_source_template_id",
				action_data.get("source_template_id", context.get("dialogue_id", "dialogue_grant"))
			)
		),
		"grant_source_instance_id": str(
			action_data.get(
				"grant_source_instance_id",
				action_data.get(
					"source_instance_id",
					context.get("trigger_entity_key", context.get("map_id", "dialogue_source"))
				)
			)
		),
		"grant_source_logic_id": str(
			action_data.get(
				"grant_source_logic_id",
				action_data.get("source_logic_id", action_data.get("template_id", "grant_card"))
			)
		),
		"grant_source_metadata": {
			"trigger_source": str(context.get("trigger_source", "dialogue")),
		},
	}
