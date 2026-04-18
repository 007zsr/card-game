extends RefCounted

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")

var _handlers_by_type: Dictionary = {}


func _init() -> void:
	_handlers_by_type = {
		BattleRules.COMMAND_DEAL_DAMAGE: Callable(self, "_execute_deal_damage"),
		BattleRules.COMMAND_HEAL: Callable(self, "_execute_heal"),
		BattleRules.COMMAND_GAIN_BLOCK: Callable(self, "_execute_gain_block"),
		BattleRules.COMMAND_DRAW_CARD: Callable(self, "_execute_draw_card"),
		BattleRules.COMMAND_MODIFY_ENERGY: Callable(self, "_execute_modify_energy"),
		BattleRules.COMMAND_MOVE_CARD: Callable(self, "_execute_move_card"),
		BattleRules.COMMAND_APPLY_STATUS: Callable(self, "_execute_apply_status"),
		BattleRules.COMMAND_REMOVE_STATUS: Callable(self, "_execute_remove_status"),
		BattleRules.COMMAND_EMIT_EVENT: Callable(self, "_execute_emit_event"),
	}


func execute(command: RefCounted, context) -> Dictionary:
	var command_type: String = str(command.command_type)
	var handler: Callable = _handlers_by_type.get(command_type, Callable())
	if not handler.is_valid():
		context.append_logic_log("Unhandled battle command: %s" % command_type)
		return {
			"ok": false,
			"command_type": command_type,
			"message": "Unhandled battle command",
		}

	return handler.call(command, context)


func _execute_deal_damage(command: RefCounted, context) -> Dictionary:
	var payload: Dictionary = command.payload.duplicate(true)
	payload["source_unit_id"] = str(command.source.get("unit_id", ""))
	payload["debug_label"] = str(payload.get("debug_label", command.debug_label))
	var target_unit_id := str(command.get_primary_target())
	if target_unit_id.is_empty():
		target_unit_id = _resolve_deferred_damage_target(command, context, payload)
	if target_unit_id.is_empty():
		context.append_logic_log("Damage command skipped because no valid target was resolved during execution.")
		return {"ok": false, "skipped": true}
	payload["target_unit_id"] = target_unit_id

	var calculate_event: Dictionary = context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_BEFORE_DAMAGE_CALCULATE,
		BattleRules.PHASE_BEFORE,
		payload,
		{
			"parent_command_id": str(command.command_id),
			"cancellable": true,
		}
	)
	if bool(calculate_event.get("canceled", false)):
		context.append_logic_log("Damage command canceled before calculation.")
		return {"ok": false, "canceled": true}

	payload = calculate_event.get("payload", {}).duplicate(true)
	var apply_event: Dictionary = context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_BEFORE_DAMAGE_APPLIED,
		BattleRules.PHASE_BEFORE,
		payload,
		{
			"parent_command_id": str(command.command_id),
			"cancellable": true,
		}
	)
	if bool(apply_event.get("canceled", false)):
		context.append_logic_log("Damage command canceled before apply.")
		return {"ok": false, "canceled": true}

	payload = apply_event.get("payload", {}).duplicate(true)
	var final_damage: int = max(int(payload.get("amount", 0)), 0)
	var resolution: Dictionary = context.apply_damage_to_unit(str(payload.get("target_unit_id", "")), final_damage)
	context.record_presentation_event({
		"type": "damage_applied",
		"source_unit_id": str(payload.get("source_unit_id", "")),
		"target_unit_id": str(payload.get("target_unit_id", "")),
		"amount": final_damage,
		"hp_loss": int(resolution.get("hp_loss", 0)),
		"block_absorbed": int(resolution.get("block_absorbed", 0)),
	})

	var after_payload: Dictionary = payload.duplicate(true)
	after_payload["resolved_amount"] = final_damage
	after_payload["block_absorbed"] = int(resolution.get("block_absorbed", 0))
	after_payload["hp_loss"] = int(resolution.get("hp_loss", 0))
	after_payload["remaining_hp"] = int(resolution.get("remaining_hp", 0))
	context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_AFTER_DAMAGE_APPLIED,
		BattleRules.PHASE_AFTER,
		after_payload,
		{"parent_command_id": str(command.command_id)}
	)

	if bool(resolution.get("killed", false)):
		context.event_bus.dispatch_event(
			context,
			BattleRules.EVENT_ON_UNIT_KILLED,
			BattleRules.PHASE_AFTER,
			{
				"source_unit_id": str(payload.get("source_unit_id", "")),
				"target_unit_id": str(payload.get("target_unit_id", "")),
				"unit_id": str(payload.get("target_unit_id", "")),
			},
			{"parent_command_id": str(command.command_id)}
		)

	return {"ok": true, "resolution": resolution}


func _resolve_deferred_damage_target(command: RefCounted, context, payload: Dictionary) -> String:
	var target_rule_id := str(payload.get("target_rule_id", ""))
	if target_rule_id.is_empty():
		return ""
	var selection_result: Dictionary = context.target_selector_registry.select_target(target_rule_id, context, {
		"source_unit_id": str(command.source.get("unit_id", "")),
		"card_instance_id": str(payload.get("card_instance_id", "")),
		"card_template_id": str(payload.get("card_template_id", "")),
		"debug_label": str(payload.get("debug_label", command.debug_label)),
		"hit_index": int(payload.get("hit_index", 0)),
	})
	return str(selection_result.get("target_unit_id", ""))


func _execute_heal(command: RefCounted, context) -> Dictionary:
	var target_unit_id: String = str(command.get_primary_target())
	var amount: int = max(int(command.payload.get("amount", 0)), 0)
	var resolution: Dictionary = context.heal_unit(target_unit_id, amount)
	context.record_presentation_event({
		"type": "hp_restored",
		"target_unit_id": target_unit_id,
		"amount": int(resolution.get("healed_amount", 0)),
		"current_hp": int(resolution.get("current_hp", 0)),
	})
	return {"ok": not resolution.is_empty(), "resolution": resolution}


func _execute_gain_block(command: RefCounted, context) -> Dictionary:
	var payload: Dictionary = command.payload.duplicate(true)
	payload["source_unit_id"] = str(command.source.get("unit_id", ""))
	payload["target_unit_id"] = str(command.get_primary_target())

	var before_event: Dictionary = context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_BEFORE_BLOCK_GAIN,
		BattleRules.PHASE_BEFORE,
		payload,
		{
			"parent_command_id": str(command.command_id),
			"cancellable": true,
		}
	)
	if bool(before_event.get("canceled", false)):
		context.append_logic_log("Block gain canceled.")
		return {"ok": false, "canceled": true}

	payload = before_event.get("payload", {}).duplicate(true)
	var resolution: Dictionary = context.gain_block_for_unit(str(payload.get("target_unit_id", "")), max(int(payload.get("amount", 0)), 0))
	context.record_presentation_event({
		"type": "block_gained",
		"target_unit_id": str(payload.get("target_unit_id", "")),
		"amount": int(payload.get("amount", 0)),
		"current_block": int(resolution.get("current_block", 0)),
	})

	var after_payload: Dictionary = payload.duplicate(true)
	after_payload["current_block"] = int(resolution.get("current_block", 0))
	context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_AFTER_BLOCK_GAIN,
		BattleRules.PHASE_AFTER,
		after_payload,
		{"parent_command_id": str(command.command_id)}
	)
	return {"ok": true, "resolution": resolution}


func _execute_draw_card(command: RefCounted, context) -> Dictionary:
	var owner_unit_id: String = str(command.get_primary_target())
	var amount: int = max(int(command.payload.get("amount", 0)), 0)
	var resolution: Dictionary = context.draw_cards_for_unit(owner_unit_id, amount)
	context.record_presentation_event({
		"type": "cards_drawn",
		"owner_unit_id": owner_unit_id,
		"drawn_count": int(resolution.get("drawn_count", 0)),
	})
	return {"ok": true, "resolution": resolution}


func _execute_modify_energy(command: RefCounted, context) -> Dictionary:
	var target_unit_id: String = str(command.get_primary_target())
	var amount: int = int(command.payload.get("amount", 0))
	var mode: String = str(command.payload.get("mode", "add"))
	var resolution: Dictionary = context.modify_unit_energy(target_unit_id, amount, mode)
	context.record_presentation_event({
		"type": "energy_modified",
		"target_unit_id": target_unit_id,
		"mode": mode,
		"amount": amount,
		"current_energy": int(resolution.get("current_energy", 0)),
	})
	return {"ok": true, "resolution": resolution}


func _execute_move_card(command: RefCounted, context) -> Dictionary:
	var resolution: Dictionary = context.move_card_between_zones(
		str(command.payload.get("card_instance_id", "")),
		str(command.payload.get("from_zone", "")),
		str(command.payload.get("to_zone", ""))
	)
	context.record_presentation_event({
		"type": "card_moved",
		"card_instance_id": str(command.payload.get("card_instance_id", "")),
		"from_zone": str(command.payload.get("from_zone", "")),
		"to_zone": str(command.payload.get("to_zone", "")),
	})
	return {"ok": not resolution.is_empty(), "resolution": resolution}


func _execute_apply_status(command: RefCounted, context) -> Dictionary:
	var target_unit_id: String = str(command.get_primary_target())
	var status_id: String = str(command.payload.get("status_id", command.payload.get("modifier_template_id", "")))
	var stacks: int = max(int(command.payload.get("stacks", 0)), 0)
	var status_entry: Dictionary = context.status_service.add_status(
		target_unit_id,
		status_id,
		stacks,
		command.source,
		command.payload.get("runtime_data", command.payload.get("duration_policy", {}))
	)
	if status_entry.is_empty():
		return {"ok": false, "message": "Failed to apply status"}

	context.append_logic_log("%s 获得状态 %s x%s。" % [context.get_unit_display_name(target_unit_id), status_id, stacks])
	context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_ON_STATUS_APPLIED,
		BattleRules.PHASE_AFTER,
		{
			"source_unit_id": str(command.source.get("unit_id", "")),
			"target_unit_id": target_unit_id,
			"unit_id": target_unit_id,
			"status_id": status_id,
			"stacks": stacks,
		},
		{"parent_command_id": str(command.command_id)}
	)
	return {"ok": true, "status_entry": status_entry}


func _execute_remove_status(command: RefCounted, context) -> Dictionary:
	var target_unit_id: String = str(command.get_primary_target())
	var status_id: String = str(command.payload.get("status_id", command.payload.get("modifier_template_id", "")))
	var removed_status: Dictionary = context.status_service.remove_status(target_unit_id, status_id)
	if removed_status.is_empty():
		return {"ok": false, "message": "Status not found"}

	context.append_logic_log("%s 失去状态 %s。" % [context.get_unit_display_name(target_unit_id), status_id])
	context.event_bus.dispatch_event(
		context,
		BattleRules.EVENT_ON_STATUS_REMOVED,
		BattleRules.PHASE_AFTER,
		{
			"source_unit_id": str(command.source.get("unit_id", "")),
			"target_unit_id": target_unit_id,
			"unit_id": target_unit_id,
			"status_id": status_id,
		},
		{"parent_command_id": str(command.command_id)}
	)
	return {"ok": true, "status_entry": removed_status}


func _execute_emit_event(command: RefCounted, context) -> Dictionary:
	var event_type: String = str(command.payload.get("event_type", ""))
	var phase: String = str(command.payload.get("phase", BattleRules.PHASE_AFTER))
	var payload: Dictionary = command.payload.duplicate(true)
	payload.erase("event_type")
	payload.erase("phase")
	var event: Dictionary = context.event_bus.dispatch_event(
		context,
		event_type,
		phase,
		payload,
		{"parent_command_id": str(command.command_id)}
	)
	return {"ok": true, "event": event}
