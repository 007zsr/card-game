extends "res://scripts/battle/core/modifiers/base_status_template.gd"

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")
const DealDamageCommand = preload("res://scripts/battle/core/commands/deal_damage_command.gd")


func get_status_id() -> String:
	return "poison"


func get_display_name() -> String:
	return "中毒"


func get_icon_text() -> String:
	return "毒"


func get_default_priority() -> int:
	return 10


func get_hook_registrations(_status_runtime: Dictionary) -> Array:
	return [
		{
			"hook_id": "poison_tick",
			"event_type": BattleRules.EVENT_ON_TURN_START,
			"phase": BattleRules.PHASE_AFTER,
			"priority": get_default_priority(),
		},
	]


func handle_hook(hook_id: String, status_runtime: Dictionary, event: Dictionary, context) -> void:
	if hook_id != "poison_tick":
		return

	var owner_unit_id := str(status_runtime.get("owner_unit_id", ""))
	var payload: Dictionary = event.get("payload", {})
	if str(payload.get("unit_id", "")) != owner_unit_id:
		return

	var stacks: int = max(int(status_runtime.get("stacks", 0)), 0)
	if stacks <= 0:
		context.status_service.remove_status_entry(owner_unit_id, str(status_runtime.get("status_entry_id", "")))
		return

	context.queue_command(DealDamageCommand.new().setup_damage(
		str(status_runtime.get("source", {}).get("unit_id", owner_unit_id)),
		owner_unit_id,
		stacks,
		{
			"payload": {
				"damage_kind": "status_poison",
				"debug_label": get_display_name(),
			},
			"created_by_event_id": str(event.get("event_id", "")),
			"debug_label": "status_poison_tick",
		}
	))

	var decayed_stacks := maxi(int(floor(float(stacks) * 0.75)), 0)
	if decayed_stacks > 0:
		context.status_service.set_status_stacks(
			owner_unit_id,
			str(status_runtime.get("status_entry_id", "")),
			decayed_stacks
		)
	else:
		context.status_service.remove_status_entry(owner_unit_id, str(status_runtime.get("status_entry_id", "")))

	context.append_logic_log("%s触发：%s 受到 %s 点伤害，剩余 %s 层。" % [
		get_display_name(),
		context.get_unit_display_name(owner_unit_id),
		stacks,
		decayed_stacks,
	])


func build_tooltip_text(_status_runtime: Dictionary) -> String:
	return "自己的回合开始时，受到等同层数的伤害，然后层数变为当前的 75% 向下取整。"
