extends RefCounted

const BattleRules = preload("res://scripts/battle/core/battle_rules.gd")


func get_rule_display_name(rule_id: String) -> String:
	match rule_id:
		BattleRules.TARGET_RULE_STANDARD_ATTACK:
			return "常规攻击"
		_:
			return rule_id


func select_target(rule_id: String, context, execution_context: Dictionary = {}) -> Dictionary:
	match rule_id:
		BattleRules.TARGET_RULE_STANDARD_ATTACK:
			return _select_standard_attack(context, execution_context)
		_:
			context.append_logic_log("Unknown target rule: %s." % rule_id)
			return {}


func _select_standard_attack(context, execution_context: Dictionary) -> Dictionary:
	var rule_name := get_rule_display_name(BattleRules.TARGET_RULE_STANDARD_ATTACK)
	var actor_name := str(execution_context.get("debug_label", "攻击"))
	var source_unit_id := str(execution_context.get("source_unit_id", ""))
	if not source_unit_id.is_empty():
		actor_name = "%s/%s" % [context.get_unit_display_name(source_unit_id), actor_name]

	for column_index in range(1, BattleRules.ENEMY_FIELD_COLUMNS + 1):
		var candidates: Array = context.get_alive_enemies_in_column(column_index)
		if candidates.is_empty():
			context.append_logic_log("%s 检查第 %s 列：无可选目标。" % [rule_name, column_index])
			continue

		var selected_enemy: Dictionary = context.get_random_alive_enemy_in_column(column_index)
		if selected_enemy.is_empty():
			context.append_logic_log("%s 检查第 %s 列：候选为空。" % [rule_name, column_index])
			continue

		var position_label: String = context.get_enemy_position_label(selected_enemy)
		context.append_logic_log("%s 通过 %s 命中第 %s 列的 %s（%s）。" % [
			actor_name,
			rule_name,
			column_index,
			position_label,
			str(selected_enemy.get("display_name", "Enemy")),
		])
		return {
			"rule_id": BattleRules.TARGET_RULE_STANDARD_ATTACK,
			"rule_name": rule_name,
			"target_unit_id": str(selected_enemy.get("unit_id", "")),
			"row_index": int(selected_enemy.get("row_index", 0)),
			"column_index": int(selected_enemy.get("column_index", 0)),
			"position_label": position_label,
			"target_display_name": str(selected_enemy.get("display_name", "")),
		}

	context.append_logic_log("%s 未找到任何有效目标。" % rule_name)
	return {}
