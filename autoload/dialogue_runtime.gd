extends Node

signal dialogue_started(presentation: Dictionary)
signal dialogue_updated(presentation: Dictionary)
signal dialogue_ended(result: Dictionary)
signal dialogue_running_changed(is_running: bool)

const DialogueConditionEvaluatorScript := preload("res://scripts/dialogue/dialogue_condition_evaluator.gd")
const DialogueActionExecutorScript := preload("res://scripts/dialogue/dialogue_action_executor_runtime.gd")
const MAX_NODE_REDIRECT_DEPTH := 32

var condition_evaluator := DialogueConditionEvaluatorScript.new()
var action_executor := DialogueActionExecutorScript.new()

var session_serial := 0
var current_dialogue_id := ""
var current_dialogue_definition: Dictionary = {}
var current_node_id := ""
var current_context: Dictionary = {}
var current_presentation: Dictionary = {}
var visible_option_source_indices: Array[int] = []
var queued_deferred_actions: Array = []
var pending_dialogue_request: Dictionary = {}


func is_dialogue_running() -> bool:
	return not current_dialogue_id.is_empty()


func start_dialogue(dialogue_id: String, context: Dictionary = {}) -> bool:
	if is_dialogue_running():
		push_warning("已有对话正在进行，拒绝重复开启：%s" % dialogue_id)
		return false

	var dialogue_definition: Dictionary = _get_library().get_dialogue_definition(dialogue_id)
	if dialogue_definition.is_empty():
		push_warning("未找到对话定义：%s" % dialogue_id)
		return false

	current_dialogue_id = dialogue_id
	current_dialogue_definition = dialogue_definition
	current_context = _normalize_context(context)
	current_node_id = ""
	current_presentation.clear()
	visible_option_source_indices.clear()
	queued_deferred_actions.clear()
	session_serial += 1

	var root_node_id := str(dialogue_definition.get("root_node_id", ""))
	if root_node_id.is_empty():
		_finish_dialogue("invalid_root", false, false)
		return false

	var did_enter := _enter_node(root_node_id, true, 0)
	if not did_enter and not is_dialogue_running():
		return false
	return did_enter


func queue_dialogue(dialogue_id: String, context: Dictionary = {}) -> void:
	pending_dialogue_request = {
		"dialogue_id": dialogue_id,
		"context": context.duplicate(true),
	}


func start_pending_dialogue_if_needed() -> bool:
	if is_dialogue_running() or pending_dialogue_request.is_empty():
		return false

	var queued_request := pending_dialogue_request.duplicate(true)
	pending_dialogue_request.clear()
	return start_dialogue(str(queued_request.get("dialogue_id", "")), queued_request.get("context", {}))


func advance() -> bool:
	if not is_dialogue_running():
		return false
	if bool(current_presentation.get("waiting_for_option", false)):
		return false

	var node_data := _get_current_node_definition()
	var next_node_id := str(node_data.get("next_node_id", node_data.get("next", "")))
	if next_node_id.is_empty():
		_finish_dialogue("completed")
		return true

	return _enter_node(next_node_id, false, 0)


func choose_option(option_index: int) -> bool:
	if not is_dialogue_running():
		return false
	if not bool(current_presentation.get("waiting_for_option", false)):
		return false
	if option_index < 0 or option_index >= visible_option_source_indices.size():
		return false

	var node_data := _get_current_node_definition()
	var options: Array = node_data.get("options", [])
	var source_index := visible_option_source_indices[option_index]
	if source_index < 0 or source_index >= options.size():
		return false

	var option_data: Dictionary = options[source_index]
	var execution_result := action_executor.execute_actions(option_data.get("actions", []), _build_action_context(node_data, option_data))
	_queue_deferred_actions(execution_result.get("deferred_actions", []))

	var requested_next_node_id := str(execution_result.get("requested_next_node_id", ""))
	var next_node_id := requested_next_node_id if not requested_next_node_id.is_empty() else str(option_data.get("next_node_id", option_data.get("next", "")))

	if bool(execution_result.get("should_end_dialogue", false)):
		_finish_dialogue("option_end")
		return true

	if next_node_id.is_empty():
		_finish_dialogue("completed")
		return true

	return _enter_node(next_node_id, false, 0)


func abort_dialogue() -> void:
	if not is_dialogue_running():
		return
	_finish_dialogue("aborted", false, false)


func get_presentation_snapshot() -> Dictionary:
	return current_presentation.duplicate(true)


func get_current_context_snapshot() -> Dictionary:
	return current_context.duplicate(true)


func _enter_node(node_id: String, is_session_start: bool, depth: int) -> bool:
	if depth > MAX_NODE_REDIRECT_DEPTH:
		push_warning("对话节点跳转超过安全深度：%s" % current_dialogue_id)
		_finish_dialogue("loop_guard", false, false)
		return false

	var resolved_node_id := _resolve_visible_node(node_id)
	if resolved_node_id.is_empty():
		_finish_dialogue("no_visible_node", false, false)
		return false

	var node_data := _get_node_definition(resolved_node_id)
	current_node_id = resolved_node_id

	var enter_result := action_executor.execute_actions(node_data.get("enter_actions", []), _build_action_context(node_data))
	_queue_deferred_actions(enter_result.get("deferred_actions", []))

	var forced_next_node_id := str(enter_result.get("requested_next_node_id", ""))
	if not forced_next_node_id.is_empty():
		return _enter_node(forced_next_node_id, is_session_start, depth + 1)

	if bool(enter_result.get("should_end_dialogue", false)):
		_finish_dialogue("enter_action_end")
		return true

	var visible_options := _collect_visible_options(node_data.get("options", []))
	var resolved_text := _render_text(str(node_data.get("text", "")))
	var next_node_id := str(node_data.get("next_node_id", node_data.get("next", "")))

	if resolved_text.is_empty() and visible_options.is_empty() and not next_node_id.is_empty():
		return _enter_node(next_node_id, is_session_start, depth + 1)

	_get_state().mark_node_seen(current_dialogue_id, resolved_node_id)
	current_presentation = {
		"session_id": session_serial,
		"dialogue_id": current_dialogue_id,
		"node_id": resolved_node_id,
		"speaker": str(node_data.get("speaker", "")),
		"text": resolved_text,
		"options": visible_options.duplicate(true),
		"waiting_for_option": not visible_options.is_empty(),
		"show_continue_hint": visible_options.is_empty(),
		"avatar_key": str(node_data.get("avatar_key", "")),
		"context": current_context.duplicate(true),
	}

	if is_session_start:
		dialogue_running_changed.emit(true)
		dialogue_started.emit(get_presentation_snapshot())
	else:
		dialogue_updated.emit(get_presentation_snapshot())

	return true


func _finish_dialogue(reason: String, mark_dialogue_seen := true, run_deferred_actions := true) -> void:
	var result := {
		"reason": reason,
		"dialogue_id": current_dialogue_id,
		"node_id": current_node_id,
		"context": current_context.duplicate(true),
		"presentation": current_presentation.duplicate(true),
	}

	var deferred_actions := queued_deferred_actions.duplicate(true)
	var finished_dialogue_id := current_dialogue_id

	current_dialogue_id = ""
	current_dialogue_definition.clear()
	current_node_id = ""
	current_context.clear()
	current_presentation.clear()
	visible_option_source_indices.clear()
	queued_deferred_actions.clear()

	if mark_dialogue_seen and not finished_dialogue_id.is_empty():
		_get_state().mark_dialogue_seen(finished_dialogue_id)

	dialogue_ended.emit(result)
	dialogue_running_changed.emit(false)

	if run_deferred_actions and not deferred_actions.is_empty():
		action_executor.run_deferred_actions(deferred_actions, result.get("context", {}))


func _resolve_visible_node(start_node_id: String) -> String:
	var node_id := start_node_id
	var redirect_depth := 0
	while not node_id.is_empty() and redirect_depth <= MAX_NODE_REDIRECT_DEPTH:
		var node_data := _get_node_definition(node_id)
		if node_data.is_empty():
			return ""
		if condition_evaluator.evaluate_all(node_data.get("show_conditions", []), current_context):
			return node_id
		node_id = str(node_data.get("hidden_next_node_id", node_data.get("fallback_node_id", node_data.get("next_node_id", node_data.get("next", "")))))
		redirect_depth += 1
	return ""


func _collect_visible_options(option_definitions: Array) -> Array:
	var visible_options: Array = []
	visible_option_source_indices.clear()

	for option_index in range(option_definitions.size()):
		var option_data: Dictionary = option_definitions[option_index]
		if not condition_evaluator.evaluate_all(option_data.get("show_conditions", []), current_context):
			continue

		visible_option_source_indices.append(option_index)
		visible_options.append({
			"index": visible_options.size(),
			"text": _render_text(str(option_data.get("text", ""))),
		})

	return visible_options


func _render_text(source_text: String) -> String:
	if source_text.find("{value:") == -1:
		return source_text

	var regex := RegEx.new()
	var compile_error := regex.compile("\\{value:([^}]+)\\}")
	if compile_error != OK:
		return source_text

	var rendered_text := source_text
	var matches := regex.search_all(source_text)
	for match_result in matches:
		var value_key := str(match_result.get_string(1))
		var actual_value: float = _get_state().get_value(value_key)
		var value_text := str(int(actual_value)) if is_equal_approx(actual_value, round(actual_value)) else str(actual_value)
		rendered_text = rendered_text.replace(match_result.get_string(0), value_text)
	return rendered_text


func _queue_deferred_actions(actions: Array) -> void:
	for action_data in actions:
		queued_deferred_actions.append(action_data.duplicate(true))


func _build_action_context(node_data: Dictionary, option_data: Dictionary = {}) -> Dictionary:
	return {
		"dialogue_id": current_dialogue_id,
		"node_id": current_node_id,
		"node": node_data.duplicate(true),
		"option": option_data.duplicate(true),
		"trigger_context": current_context.duplicate(true),
	}


func _normalize_context(context: Dictionary) -> Dictionary:
	var normalized := context.duplicate(true)
	if not normalized.has("trigger_source"):
		normalized["trigger_source"] = "unknown"
	return normalized


func _get_current_node_definition() -> Dictionary:
	return _get_node_definition(current_node_id)


func _get_node_definition(node_id: String) -> Dictionary:
	var nodes: Dictionary = current_dialogue_definition.get("nodes", {})
	if not nodes.has(node_id):
		return {}
	return nodes[node_id].duplicate(true)


func _get_library() -> Node:
	return get_node("/root/DialogueLibrary")


func _get_state() -> Node:
	return get_node("/root/DialogueState")
