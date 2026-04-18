extends Button

signal enemy_selected(unit_id: String)

@onready var main_label: Label = $ContentMargin/ContentLayout/MainLabel
@onready var status_bar = $ContentMargin/ContentLayout/StatusBar

var unit_id := ""


func bind_slot(slot_data: Dictionary) -> void:
	var row_index := int(slot_data.get("row_index", 1))
	var column_index := int(slot_data.get("column_index", 1))
	var occupied := bool(slot_data.get("occupied", false))

	if not occupied:
		unit_id = ""
		disabled = true
		button_pressed = false
		main_label.text = "%s-%s\n空位" % [row_index, column_index]
		status_bar.bind_statuses([], false)
		tooltip_text = ""
		return

	unit_id = str(slot_data.get("unit_id", ""))
	disabled = not bool(slot_data.get("alive", true))
	button_pressed = bool(slot_data.get("selected", false))
	main_label.text = "%s-%s\n%s\nHP %s/%s\n格挡 %s\n%s" % [
		row_index,
		column_index,
		slot_data.get("display_name", "敌人"),
		slot_data.get("current_hp", 0),
		slot_data.get("max_hp", 0),
		slot_data.get("block", 0),
		slot_data.get("intent_label", "待机"),
	]
	var status_view_models: Array = slot_data.get("status_view_models", [])
	status_bar.bind_statuses(status_view_models, false)
	tooltip_text = status_bar.build_combined_tooltip(status_view_models)


func _pressed() -> void:
	if unit_id.is_empty():
		return
	enemy_selected.emit(unit_id)
