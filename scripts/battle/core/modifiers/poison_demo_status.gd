extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const DealDamageCommand = preload("res://scripts/battle/core/commands/deal_damage_command.gd")


func get_template_id() -> String:
	return "poison_demo"


func get_display_name() -> String:
	return "Poison Demo"


func get_hook_registrations(_modifier_instance: Dictionary) -> Array:
	return [
		{
			"hook_id": "poison_turn_start_ping",
			"event_type": BattleRules.EVENT_ON_TURN_START,
			"phase": BattleRules.PHASE_AFTER,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, modifier_instance: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "poison_turn_start_ping":
		return

	var owner_unit_id := str(modifier_instance.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("unit_id", "")) != owner_unit_id:
		return

	var damage_amount: int = max(int(modifier_instance.get("stacks", 0)), 1)
	var command: RefCounted = DealDamageCommand.new().setup_damage(
		str(modifier_instance.get("source", {}).get("unit_id", owner_unit_id)),
		owner_unit_id,
		damage_amount,
		{
			"payload": {
				"damage_kind": "poison_demo",
				"debug_label": get_display_name(),
			},
			"created_by_event_id": str(event.get("event_id", "")),
			"debug_label": "poison_demo_tick",
		}
	)
	context.queue_command(command)
	context.append_logic_log("%s schedules %s damage on %s." % [get_display_name(), damage_amount, context.get_unit_display_name(owner_unit_id)])
