extends PanelContainer

@onready var cost_label: Label = $CardMargin/CardLayout/HeaderRow/CostLabel
@onready var type_label: Label = $CardMargin/CardLayout/HeaderRow/TypeLabel
@onready var name_label: Label = $CardMargin/CardLayout/NameLabel
@onready var art_area: ColorRect = $CardMargin/CardLayout/ArtArea
@onready var art_label: Label = $CardMargin/CardLayout/ArtArea/CenterContainer/ArtLabel
@onready var description_label: Label = $CardMargin/CardLayout/DescriptionLabel
@onready var rarity_label: Label = $CardMargin/CardLayout/FooterRow/RarityLabel
@onready var instance_label: Label = $CardMargin/CardLayout/FooterRow/InstanceLabel


func bind_card(card_data: Dictionary) -> void:
	cost_label.text = str(card_data.get("cost", 0))
	type_label.text = str(card_data.get("type_label", ""))
	name_label.text = str(card_data.get("name", "未知卡牌"))
	art_label.text = str(card_data.get("art_label", "卡面"))
	description_label.text = str(card_data.get("description", ""))
	rarity_label.text = str(card_data.get("rarity_label", ""))
	instance_label.visible = bool(card_data.get("show_instance_id", false))
	instance_label.text = str(card_data.get("instance_id", ""))

	var art_color = card_data.get("art_color", Color(0.2, 0.2, 0.2, 1))
	if art_color is Color:
		art_area.color = art_color
