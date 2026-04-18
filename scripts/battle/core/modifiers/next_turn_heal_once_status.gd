extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const HealCommand = preload("res://scripts/battle/core/commands/heal_command.gd")


func get_status_id() -> String:
	return "next_turn_heal_once"


func get_display_name() -> String:
	return "下回合回春"


func get_icon_text() -> String:
	return "春"


func get_default_priority() -> int:
	return 45


func get_default_remaining_triggers() -> int:
	return 1


func get_hook_registrations(_status_runtime: Dictionary) -> Array:
	return [
		{
			"hook_id": "next_turn_heal_once_trigger",
			"event_type": BattleRules.EVENT_ON_TURN_START,
			"phase": BattleRules.PHASE_AFTER,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, status_runtime: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "next_turn_heal_once_trigger":
		return

	var owner_unit_id := str(status_runtime.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("unit_id", "")) != owner_unit_id:
		return

	var amount: int = max(int(status_runtime.get("stacks", 0)), 0)
	if amount > 0:
		context.queue_command(HealCommand.new().setup_heal(
			owner_unit_id,
			amount,
			{
				"source": {
					"unit_id": str(status_runtime.get("source", {}).get("unit_id", owner_unit_id)),
				},
				"created_by_event_id": str(event.get("event_id", "")),
				"debug_label": "next_turn_heal_once_status",
			}
		))
		context.append_logic_log("%s触发：%s 恢复 %s 点生命。" % [
			get_display_name(),
			context.get_unit_display_name(owner_unit_id),
			amount,
		])

	context.status_service.remove_status_entry(owner_unit_id, str(status_runtime.get("status_entry_id", "")))


func build_tooltip_text(status_runtime: Dictionary) -> String:
	return "自己的下一次回合开始时，恢复 %s 点生命，然后移除。" % int(status_runtime.get("stacks", 0))
