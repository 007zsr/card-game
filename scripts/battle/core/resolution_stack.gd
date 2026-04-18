extends RefCounted

signal stack_changed(stack_size: int)

var _stack: Array = []
var _is_resolving := false


func push_command(command: RefCounted, context) -> RefCounted:
	if command == null:
		return null
	if str(command.command_id) == "" or str(command.command_id) == "pending":
		command.command_id = context.allocate_command_id()
	_stack.append(command)
	context.append_command_trace("queue %s [%s]" % [str(command.command_type), str(command.command_id)])
	stack_changed.emit(_stack.size())
	return command


func clear() -> void:
	_stack.clear()
	stack_changed.emit(0)


func has_pending_commands() -> bool:
	return not _stack.is_empty()


func size() -> int:
	return _stack.size()


func resolve_until_empty(context, executor) -> void:
	if _is_resolving:
		return

	_is_resolving = true
	while not _stack.is_empty():
		if context.is_battle_finished():
			_stack.clear()
			break

		var command: RefCounted = _stack.pop_back()
		stack_changed.emit(_stack.size())
		context.on_command_resolution_started(command)
		executor.execute(command, context)
		context.on_command_resolution_finished(command)

		if context.is_battle_finished():
			_stack.clear()
			break

	_is_resolving = false
	stack_changed.emit(_stack.size())
