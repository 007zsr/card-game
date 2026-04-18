extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const GainBlockCommand = preload("res://scripts/battle/core/commands/gain_block_command.gd")


func get_status_id() -> String:
	return "next_turn_block"


func get_display_name() -> String:
	return "下回合护盾"


func get_icon_text() -> String:
	return "盾"


func get_default_priority() -> int:
	return 40


func get_default_remaining_triggers() -> int:
	return 1


func get_hook_registrations(_status_runtime: Dictionary) -> Array:
	return [
		{
			"hook_id": "next_turn_block_trigger",
			"event_type": BattleRules.EVENT_ON_TURN_START,
			"phase": BattleRules.PHASE_AFTER,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, status_runtime: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "next_turn_block_trigger":
		return

	var owner_unit_id := str(status_runtime.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("unit_id", "")) != owner_unit_id:
		return

	var amount: int = max(int(status_runtime.get("stacks", 0)), 0)
	if amount > 0:
		context.queue_command(GainBlockCommand.new().setup_block(
			owner_unit_id,
			amount,
			{
				"source_unit_id": str(status_runtime.get("source", {}).get("unit_id", owner_unit_id)),
				"created_by_event_id": str(event.get("event_id", "")),
				"debug_label": "next_turn_block_status",
			}
		))
		context.append_logic_log("%s触发：%s 获得 %s 点护盾。" % [
			get_display_name(),
			context.get_unit_display_name(owner_unit_id),
			amount,
		])

	context.status_service.remove_status_entry(owner_unit_id, str(status_runtime.get("status_entry_id", "")))


func build_tooltip_text(status_runtime: Dictionary) -> String:
	return "自己的下一次回合开始时，获得 %s 点护盾，然后移除。" % int(status_runtime.get("stacks", 0))
