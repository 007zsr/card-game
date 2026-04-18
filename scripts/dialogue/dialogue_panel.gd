extends Control

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $BottomDock/DialogueFrame
@onready var speaker_label: Label = $BottomDock/DialogueFrame/DialogueMargin/DialogueLayout/HeaderRow/SpeakerLabel
@onready var status_label: Label = $BottomDock/DialogueFrame/DialogueMargin/DialogueLayout/HeaderRow/StatusLabel
@onready var avatar_placeholder: PanelContainer = $BottomDock/DialogueFrame/DialogueMargin/DialogueLayout/BodyRow/AvatarPlaceholder
@onready var text_label: RichTextLabel = $BottomDock/DialogueFrame/DialogueMargin/DialogueLayout/BodyRow/ContentColumn/TextLabel
@onready var continue_label: Label = $BottomDock/DialogueFrame/DialogueMargin/DialogueLayout/BodyRow/ContentColumn/ContinueLabel
@onready var options_container: VBoxContainer = $BottomDock/DialogueFrame/DialogueMargin/DialogueLayout/BodyRow/ContentColumn/OptionsContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_input(true)
	var runtime: Node = get_node("/root/DialogueRuntime")
	runtime.dialogue_started.connect(_render_presentation)
	runtime.dialogue_updated.connect(_render_presentation)
	runtime.dialogue_ended.connect(_on_dialogue_ended)
	_clear_options()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if bool(get_node("/root/DialogueRuntime").get_presentation_snapshot().get("waiting_for_option", false)):
		return

	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		get_node("/root/DialogueRuntime").advance()
		return

	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			get_viewport().set_input_as_handled()
			get_node("/root/DialogueRuntime").advance()


func has_blocking_modal_open() -> bool:
	return bool(visible)


func request_close_top_modal() -> bool:
	if not visible:
		return false
	get_node("/root/DialogueRuntime").abort_dialogue()
	return true


func _render_presentation(presentation: Dictionary) -> void:
	visible = true
	dimmer.visible = true
	panel.visible = true
	speaker_label.text = str(presentation.get("speaker", ""))
	speaker_label.visible = not speaker_label.text.is_empty()
	status_label.text = "按空格 / 回车继续" if not bool(presentation.get("waiting_for_option", false)) else "请选择一项"
	text_label.text = str(presentation.get("text", ""))
	continue_label.visible = bool(presentation.get("show_continue_hint", false))
	continue_label.text = "点击空白处、空格或回车继续"
	avatar_placeholder.visible = true
	_refresh_options(presentation.get("options", []))


func _refresh_options(options: Array) -> void:
	_clear_options()
	options_container.visible = not options.is_empty()
	continue_label.visible = options.is_empty()

	for option_data in options:
		var option_button := Button.new()
		option_button.text = str(option_data.get("text", ""))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.custom_minimum_size = Vector2(0, 42)
		option_button.focus_mode = Control.FOCUS_ALL
		option_button.pressed.connect(_on_option_pressed.bind(int(option_data.get("index", 0))))
		options_container.add_child(option_button)

	if options_container.get_child_count() > 0:
		var first_button := options_container.get_child(0) as Button
		first_button.grab_focus()


func _clear_options() -> void:
	for child in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()


func _on_option_pressed(option_index: int) -> void:
	get_node("/root/DialogueRuntime").choose_option(option_index)


func _on_dialogue_ended(_result: Dictionary) -> void:
	visible = false
	_clear_options()
