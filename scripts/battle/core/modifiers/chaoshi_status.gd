extends "res://scripts/battle/core/modifiers/base_status_template.gd"


func get_status_id() -> String:
	return "chaoshi"


func get_display_name() -> String:
	return "潮势"


func get_icon_text() -> String:
	return "潮"


func get_default_priority() -> int:
	return 60


func build_summary_text(status_runtime: Dictionary) -> String:
	var stacks: int = int(status_runtime.get("stacks", 0))
	if stacks > 0:
		return "%s %s" % [get_display_name(), stacks]
	return get_display_name()


func build_tooltip_text(status_runtime: Dictionary) -> String:
	return "正式 Buff。当前层数为 %s；不会自动触发、不会自动衰减，只会在外部效果调用时变化。" % int(status_runtime.get("stacks", 0))
