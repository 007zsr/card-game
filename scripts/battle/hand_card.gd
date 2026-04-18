extends Button

signal play_requested(instance_id: String)

var instance_id := ""


func bind_card(card_data: Dictionary) -> void:
	instance_id = str(card_data.get("instance_id", ""))
	disabled = not bool(card_data.get("playable", false))
	text = "[%s灵气] %s\n%s\n%s" % [
		card_data.get("cost", 0),
		card_data.get("name", "未知卡牌"),
		card_data.get("type_label", ""),
		card_data.get("description", ""),
	]


func _pressed() -> void:
	if instance_id.is_empty():
		return
	play_requested.emit(instance_id)
