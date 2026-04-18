extends Node

const ENEMY_TEMPLATES := {
	"training_dummy": {
		"template_id": "training_dummy",
		"display_name": "测试假人",
		"max_hp": 28,
		"art_label": "假人",
		"template_color": Color(0.537255, 0.419608, 0.262745, 1),
		"default_distance_line": 1,
		"default_slot_index": 1,
		"intent_cycle": [
			{
				"type": "attack",
				"value": 6,
				"label": "攻击 6",
			},
			{
				"type": "defend",
				"value": 5,
				"label": "防御 5",
			},
			{
				"type": "idle",
				"value": 0,
				"label": "待机",
			},
		],
	},
	"standard_attack_test_dummy": {
		"template_id": "standard_attack_test_dummy",
		"display_name": "站位假人",
		"max_hp": 15,
		"art_label": "站位假人",
		"template_color": Color(0.427451, 0.486275, 0.290196, 1),
		"default_distance_line": 1,
		"default_slot_index": 1,
		"intent_cycle": [
			{
				"type": "idle",
				"value": 0,
				"label": "待机",
			},
		],
	},
}


func has_template(template_id: String) -> bool:
	return ENEMY_TEMPLATES.has(template_id)


func get_template(template_id: String) -> Dictionary:
	if not has_template(template_id):
		return {}
	return ENEMY_TEMPLATES[template_id].duplicate(true)
