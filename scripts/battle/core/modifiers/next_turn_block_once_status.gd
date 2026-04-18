extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const GainBlockCommand = preload("res://scripts/battle/core/commands/gain_block_command.gd")


func get_template_id() -> String:
	return "next_turn_block_once"


func get_display_name() -> String:
	return "Next Turn Block"


func get_hook_registrations(_modifier_instance: Dictionary) -> Array:
	return [
		{
			"hook_id": "next_turn_block_once_trigger",
			"event_type": BattleRules.EVENT_ON_TURN_START,
			"phase": BattleRules.PHASE_AFTER,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, modifier_instance: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "next_turn_block_once_trigger":
		return

	var owner_unit_id := str(modifier_instance.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("unit_id", "")) != owner_unit_id:
		return

	var amount: int = max(int(modifier_instance.get("duration_policy", {}).get("trigger_amount", 0)), 0)
	var modifier_instance_id := str(modifier_instance.get("modifier_instance_id", ""))
	if amount > 0:
		context.queue_command(GainBlockCommand.new().setup_block(
			owner_unit_id,
			amount,
			{
				"source_unit_id": str(modifier_instance.get("source", {}).get("unit_id", owner_unit_id)),
				"created_by_event_id": str(event.get("event_id", "")),
				"debug_label": "next_turn_block_once",
			}
		))
		context.append_logic_log("%s triggers and grants %s block to %s." % [get_display_name(), amount, context.get_unit_display_name(owner_unit_id)])
	context.modifier_service.remove_modifier_instance(owner_unit_id, modifier_instance_id)


func build_summary_text(modifier_instance: Dictionary) -> String:
	var amount: int = int(modifier_instance.get("duration_policy", {}).get("trigger_amount", 0))
	return "Next turn: gain %s block" % amount
