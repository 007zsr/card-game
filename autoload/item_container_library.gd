extends RefCounted

const TEMPLATE_ORDER := [
	"zhongzhou_linkage_test_chest",
	"zhongzhou_supply_chest",
]

const CONTAINER_TEMPLATES := {
	"zhongzhou_linkage_test_chest": {
		"template_id": "zhongzhou_linkage_test_chest",
		"display_name": "中州联动测试箱",
		"description": "用于验证统一箱子主链与装备授卡联动的场景固定箱。",
		"source_type": "scene_fixed",
		"lifecycle_type": "scene_persistent",
		"slot_count": 6,
		"bootstrap_on_new_run": true,
		"is_repeatable": false,
		"auto_destroy_when_empty": false,
		"item_entries": [
			{"template_id": "linkage_test_sword", "copies": 1},
			{"template_id": "linkage_test_shield", "copies": 1},
			{"template_id": "whirlwind_boots", "copies": 1},
			{"template_id": "cold_spirit_jade", "copies": 1},
			{"template_id": "erlang_sword", "copies": 1},
		],
	},
	"zhongzhou_supply_chest": {
		"template_id": "zhongzhou_supply_chest",
		"display_name": "中州补给箱",
		"description": "中州场景固定补给箱，用于验证正式可复用箱子主链。",
		"source_type": "scene_fixed",
		"lifecycle_type": "scene_persistent",
		"slot_count": 4,
		"bootstrap_on_new_run": false,
		"is_repeatable": false,
		"auto_destroy_when_empty": false,
		"item_entries": [
			{"template_id": "training_helmet", "copies": 1},
			{"template_id": "training_robe", "copies": 1},
			{"template_id": "field_ration", "copies": 1},
		],
	},
}


func has_template(template_id: String) -> bool:
	return CONTAINER_TEMPLATES.has(template_id)


func get_template(template_id: String) -> Dictionary:
	if not has_template(template_id):
		return {}
	return CONTAINER_TEMPLATES[template_id].duplicate(true)


func get_template_ids() -> Array:
	return TEMPLATE_ORDER.duplicate()


func get_bootstrap_template_ids() -> Array:
	var bootstrap_ids: Array = []
	for template_id in TEMPLATE_ORDER:
		var template: Dictionary = get_template(template_id)
		if bool(template.get("bootstrap_on_new_run", false)):
			bootstrap_ids.append(template_id)
	return bootstrap_ids
