extends RefCounted

var external_condition_handlers: Dictionary = {}


func register_external_condition(condition_id: String, handler: Callable) -> void:
	if condition_id.is_empty() or not handler.is_valid():
		return
	external_condition_handlers[condition_id] = handler


func unregister_external_condition(condition_id: String) -> void:
	external_condition_handlers.erase(condition_id)


func evaluate_all(conditions: Array, context: Dictionary = {}) -> bool:
	for condition in conditions:
		if not evaluate_condition(condition, context):
			return false
	return true


func evaluate_condition(condition: Dictionary, context: Dictionary = {}) -> bool:
	if condition.is_empty():
		return true

	var condition_type := str(condition.get("type", ""))
	match condition_type:
		"", "always":
			return true
		"flag":
			return _evaluate_flag_condition(condition)
		"value":
			return _evaluate_value_condition(condition)
		"tag":
			return _evaluate_tag_condition(condition)
		"met":
			return _evaluate_met_condition(condition)
		"dialogue_seen":
			return _evaluate_dialogue_seen_condition(condition)
		"node_seen":
			return _evaluate_node_seen_condition(condition)
		"first_time":
			return _evaluate_first_time_condition(condition)
		"context_value":
			return _evaluate_context_value_condition(condition, context)
		"external":
			return _evaluate_external_condition(condition, context)
		_:
			push_warning("未识别的对话条件类型：%s" % condition_type)
			return false


func _evaluate_flag_condition(condition: Dictionary) -> bool:
	var state: Node = _get_state()
	var flag_key := str(condition.get("key", ""))
	var op := str(condition.get("op", "=="))
	var expected := bool(condition.get("expected", true))

	match op:
		"exists":
			return state.has_flag(flag_key)
		"not_exists":
			return not state.has_flag(flag_key)
		"!=":
			return state.get_flag(flag_key) != expected
		_:
			return state.get_flag(flag_key) == expected


func _evaluate_value_condition(condition: Dictionary) -> bool:
	var state: Node = _get_state()
	var actual_value: float = state.get_value(str(condition.get("key", "")), float(condition.get("default", 0.0)))
	return _compare_values(actual_value, condition.get("value", 0.0), str(condition.get("op", "==")))


func _evaluate_tag_condition(condition: Dictionary) -> bool:
	var state: Node = _get_state()
	var tag_key := str(condition.get("tag", condition.get("key", "")))
	var expected := bool(condition.get("expected", true))
	return state.has_tag(tag_key) == expected


func _evaluate_met_condition(condition: Dictionary) -> bool:
	var state: Node = _get_state()
	var met_key := str(condition.get("key", ""))
	var expected := bool(condition.get("expected", true))
	return state.has_met(met_key) == expected


func _evaluate_dialogue_seen_condition(condition: Dictionary) -> bool:
	var state: Node = _get_state()
	var dialogue_id := str(condition.get("dialogue_id", condition.get("key", "")))
	var expected := bool(condition.get("expected", true))
	return state.has_seen_dialogue(dialogue_id) == expected


func _evaluate_node_seen_condition(condition: Dictionary) -> bool:
	var state: Node = _get_state()
	var dialogue_id := str(condition.get("dialogue_id", ""))
	var node_id := str(condition.get("node_id", condition.get("key", "")))
	var expected := bool(condition.get("expected", true))
	return state.has_seen_node(dialogue_id, node_id) == expected


func _evaluate_first_time_condition(condition: Dictionary) -> bool:
	var scope := str(condition.get("scope", "met"))
	var key := str(condition.get("key", ""))
	match scope:
		"dialogue":
			return not _get_state().has_seen_dialogue(key)
		"met":
			return not _get_state().has_met(key)
		_:
			push_warning("未识别的 first_time scope：%s" % scope)
			return false


func _evaluate_context_value_condition(condition: Dictionary, context: Dictionary) -> bool:
	var actual_value: Variant = _resolve_context_path(context, str(condition.get("path", "")))
	return _compare_values(actual_value, condition.get("value", null), str(condition.get("op", "==")))


func _evaluate_external_condition(condition: Dictionary, context: Dictionary) -> bool:
	var condition_id := str(condition.get("condition_id", condition.get("id", "")))
	if not external_condition_handlers.has(condition_id):
		push_warning("未注册外部对话条件：%s" % condition_id)
		return false
	var handler: Callable = external_condition_handlers[condition_id]
	return bool(handler.call(condition, context))


func _compare_values(actual_value: Variant, expected_value: Variant, op: String) -> bool:
	match op:
		"!=":
			return actual_value != expected_value
		">":
			return float(actual_value) > float(expected_value)
		">=":
			return float(actual_value) >= float(expected_value)
		"<":
			return float(actual_value) < float(expected_value)
		"<=":
			return float(actual_value) <= float(expected_value)
		_:
			return actual_value == expected_value


func _resolve_context_path(context: Dictionary, path: String) -> Variant:
	if path.is_empty():
		return null

	var current: Variant = context
	for segment in path.split("."):
		if current is Dictionary and current.has(segment):
			current = current[segment]
			continue
		return null
	return current


func _get_state() -> Node:
	return Engine.get_main_loop().root.get_node("DialogueState")
