extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const DealDamageCommand = preload("res://scripts/battle/core/commands/deal_damage_command.gd")


func get_status_id() -> String:
	return "narrative_force"


func get_display_name() -> String:
	return "叙力"


func get_icon_text() -> String:
	return "叙"


func get_default_priority() -> int:
	return 20


func get_default_remaining_triggers() -> int:
	return 1


func get_hook_registrations(_status_runtime: Dictionary) -> Array:
	return [
		{
			"hook_id": "narrative_force_trigger",
			"event_type": BattleRules.EVENT_ON_TURN_START,
			"phase": BattleRules.PHASE_AFTER,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, status_runtime: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "narrative_force_trigger":
		return

	var owner_unit_id := str(status_runtime.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("unit_id", "")) != owner_unit_id:
		return

	var damage_amount: int = max(int(status_runtime.get("stacks", 0)), 0)
	if damage_amount > 0:
		context.queue_command(DealDamageCommand.new().setup_damage(
			str(status_runtime.get("source", {}).get("unit_id", owner_unit_id)),
			owner_unit_id,
			damage_amount,
			{
				"payload": {
					"damage_kind": "status_narrative_force",
					"debug_label": get_display_name(),
				},
				"created_by_event_id": str(event.get("event_id", "")),
				"debug_label": "status_narrative_force_tick",
			}
		))
		context.append_logic_log("%s触发：%s 受到 %s 点伤害。" % [
			get_display_name(),
			context.get_unit_display_name(owner_unit_id),
			damage_amount,
		])

	context.status_service.remove_status_entry(owner_unit_id, str(status_runtime.get("status_entry_id", "")))


func build_tooltip_text(status_runtime: Dictionary) -> String:
	return "自己的下一次回合开始时，受到 %s 点伤害，然后移除。" % int(status_runtime.get("stacks", 0))
