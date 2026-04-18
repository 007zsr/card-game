extends Button

signal enemy_selected(unit_id: String)

var unit_id := ""


func bind_slot(slot_data: Dictionary) -> void:
	var row_index := int(slot_data.get("row_index", 1))
	var column_index := int(slot_data.get("column_index", 1))
	var occupied := bool(slot_data.get("occupied", false))

	if not occupied:
		unit_id = ""
		disabled = true
		button_pressed = false
		text = "%s-%s\n空位" % [distance_line, slot_index]
		return

	unit_id = str(slot_data.get("unit_id", ""))
	disabled = not bool(slot_data.get("alive", true))
	button_pressed = bool(slot_data.get("selected", false))
	text = "%s-%s\n%s\nHP %s/%s\n格挡 %s\n%s" % [
		distance_line,
		slot_index,
		slot_data.get("display_name", "敌人"),
		slot_data.get("current_hp", 0),
		slot_data.get("max_hp", 0),
		slot_data.get("block", 0),
		slot_data.get("intent_label", "待机"),
	]


func _pressed() -> void:
	if unit_id.is_empty():
		return
	enemy_selected.emit(unit_id)
