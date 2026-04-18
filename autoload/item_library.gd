extends Node

const TEMPLATE_ORDER := [
	"training_helmet",
	"training_blade",
	"training_talisman",
	"training_robe",
	"training_boots",
	"training_pants",
	"backup_blade",
	"card_grant_test_blade",
	"linkage_test_sword",
	"linkage_test_shield",
	"whirlwind_boots",
	"cold_spirit_jade",
	"erlang_sword",
	"field_ration",
]

const ITEM_TEMPLATES := {
	"training_helmet": {
		"template_id": "training_helmet",
		"name": "测试头盔",
		"description": "原型阶段使用的基础头盔，用于验证头盔槽位与属性修正接口。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "helmet",
		"allowed_slots": ["head"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "HEAD",
		"icon_color": Color(0.345098, 0.419608, 0.552941, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "tenacity",
				"value": 1,
				"label": "肉体强度 +1",
			},
		],
	},
	"training_blade": {
		"template_id": "training_blade",
		"name": "测试武器",
		"description": "基础训练短刀，用于验证武器装备、替换与属性提升。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "weapon",
		"allowed_slots": ["weapon"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "BLADE",
		"icon_color": Color(0.65098, 0.317647, 0.25098, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "spirit_power",
				"value": 2,
				"label": "修为 +2",
			},
		],
	},
	"training_talisman": {
		"template_id": "training_talisman",
		"name": "测试副手",
		"description": "灵符副手，用于验证副手槽位与神石修正。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "offhand",
		"allowed_slots": ["offhand"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "CHARM",
		"icon_color": Color(0.247059, 0.490196, 0.588235, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "divine_sense",
				"value": 1,
				"label": "神石 +1",
			},
		],
	},
	"training_robe": {
		"template_id": "training_robe",
		"name": "测试衣服",
		"description": "简易道袍，用于验证衣服槽位与属性修正挂点。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "clothes",
		"allowed_slots": ["clothes"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "ROBE",
		"icon_color": Color(0.392157, 0.317647, 0.572549, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "tenacity",
				"value": 1,
				"label": "肉体强度 +1",
			},
		],
	},
	"training_boots": {
		"template_id": "training_boots",
		"name": "测试鞋子",
		"description": "基础步云靴，用于验证鞋子槽位与属性刷新链。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "shoes",
		"allowed_slots": ["shoes"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "BOOTS",
		"icon_color": Color(0.25098, 0.478431, 0.278431, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "tenacity",
				"value": 1,
				"label": "肉体强度 +1",
			},
		],
	},
	"training_pants": {
		"template_id": "training_pants",
		"name": "测试裤子",
		"description": "基础下装，用于验证裤子槽位与实例流转。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "pants",
		"allowed_slots": ["pants"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "PANTS",
		"icon_color": Color(0.6, 0.443137, 0.247059, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "tenacity",
				"value": 2,
				"label": "肉体强度 +2",
			},
		],
	},
	"backup_blade": {
		"template_id": "backup_blade",
		"name": "备用武器",
		"description": "第二把测试武器，用于验证替换与交换。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "weapon",
		"allowed_slots": ["weapon"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "SPARE",
		"icon_color": Color(0.745098, 0.356863, 0.227451, 1),
		"effects": [
			{
				"effect_id": "stat_modifier",
				"stat": "spirit_power",
				"value": 1,
				"label": "修为 +1",
			},
		],
	},
	"card_grant_test_blade": {
		"template_id": "card_grant_test_blade",
		"name": "测试小剑",
		"description": "用于验证装备触发卡牌增减链路。装备时会向牌库授予一张“巨剑猛击”，卸下时撤销。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "weapon",
		"allowed_slots": ["weapon"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "CARD+",
		"icon_color": Color(0.823529, 0.466667, 0.203922, 1),
		"effects": [
			{
				"effect_id": "grant_card_on_equip",
				"effect_instance_id": "grant_greatsword_smash",
				"target_card_template_id": "greatsword_smash",
				"amount": 1,
				"label": "装备时加入巨剑猛击 x1",
			},
		],
	},
	"linkage_test_sword": {
		"template_id": "linkage_test_sword",
		"name": "联动测试剑",
		"description": "中州联动测试专用武器。装备后会通过统一外部授卡协议授予一张“巨剑猛击”。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "weapon",
		"allowed_slots": ["weapon"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "GSWD",
		"icon_color": Color(0.788235, 0.415686, 0.215686, 1),
		"effects": [
			{
				"effect_id": "grant_card_on_equip",
				"effect_instance_id": "grant_greatsword_smash",
				"target_card_template_id": "greatsword_smash",
				"amount": 1,
				"label": "装备时加入巨剑猛击 x1",
			},
		],
	},
	"linkage_test_shield": {
		"template_id": "linkage_test_shield",
		"name": "联动测试盾",
		"description": "中州联动测试专用副手。装备后会通过统一外部授卡协议授予一张“测试盾姿”。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "offhand",
		"allowed_slots": ["offhand"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "SHLD",
		"icon_color": Color(0.211765, 0.490196, 0.721569, 1),
		"effects": [
			{
				"effect_id": "grant_card_on_equip",
				"effect_instance_id": "grant_test_shield_guard",
				"target_card_template_id": "test_shield_guard",
				"amount": 1,
				"label": "装备时加入测试盾姿 x1",
			},
		],
	},
	"whirlwind_boots": {
		"template_id": "whirlwind_boots",
		"name": "旋风鞋",
		"description": "轻灵步法所用的法鞋。装备后会通过统一外部授卡协议授予一张“疾走”。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "shoes",
		"allowed_slots": ["shoes"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "WIND",
		"icon_color": Color(0.25098, 0.65098, 0.517647, 1),
		"effects": [
			{
				"effect_id": "grant_card_on_equip",
				"effect_instance_id": "grant_swift_run",
				"target_card_template_id": "swift_run",
				"amount": 1,
				"label": "装备时加入疾走 x1",
			},
		],
	},
	"cold_spirit_jade": {
		"template_id": "cold_spirit_jade",
		"name": "寒灵宝玉",
		"description": "凝着寒意的护身宝玉。装备后会通过统一外部授卡协议授予一张“灵感恢复”。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "offhand",
		"allowed_slots": ["offhand"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "JADE",
		"icon_color": Color(0.243137, 0.556863, 0.764706, 1),
		"effects": [
			{
				"effect_id": "grant_card_on_equip",
				"effect_instance_id": "grant_inspiration_restore",
				"target_card_template_id": "inspiration_restore",
				"amount": 1,
				"label": "装备时加入灵感恢复 x1",
			},
		],
	},
	"erlang_sword": {
		"template_id": "erlang_sword",
		"name": "二郎神之剑",
		"description": "以演示规格接入的神兵长剑。装备后会通过统一外部授卡协议授予一张“天眼连斩”。",
		"item_type": "equipment",
		"item_type_label": "装备",
		"equipment_type": "weapon",
		"allowed_slots": ["weapon"],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "ERLG",
		"icon_color": Color(0.807843, 0.709804, 0.301961, 1),
		"effects": [
			{
				"effect_id": "grant_card_on_equip",
				"effect_instance_id": "grant_erlang_multi_strike",
				"target_card_template_id": "erlang_multi_strike",
				"amount": 1,
				"label": "装备时加入天眼连斩 x1",
			},
		],
	},
	"field_ration": {
		"template_id": "field_ration",
		"name": "行军口粮",
		"description": "非装备类测试物品，用于验证统一物品系统可扩展到普通道具。",
		"item_type": "consumable",
		"item_type_label": "道具",
		"equipment_type": "",
		"allowed_slots": [],
		"quality": "common",
		"quality_label": "普通",
		"icon_label": "ITEM",
		"icon_color": Color(0.356863, 0.356863, 0.356863, 1),
		"effects": [],
	},
}


func has_template(template_id: String) -> bool:
	return ITEM_TEMPLATES.has(template_id)


func get_template(template_id: String) -> Dictionary:
	if not has_template(template_id):
		return {}
	return ITEM_TEMPLATES[template_id].duplicate(true)


func get_template_ids() -> Array:
	return TEMPLATE_ORDER.duplicate()


func is_equipment_template(template_id: String) -> bool:
	var item_template := get_template(template_id)
	return str(item_template.get("item_type", "")) == "equipment"


func build_item_view_model(item_instance: Dictionary) -> Dictionary:
	var template_id := str(item_instance.get("template_id", ""))
	var item_template: Dictionary = get_template(template_id)
	if item_template.is_empty():
		return {}

	var effect_registry: Node = get_node("/root/EquipmentEffectRegistry")
	var allowed_slots: Array = item_template.get("allowed_slots", []).duplicate(true)
	return {
		"instance_id": str(item_instance.get("instance_id", "")),
		"template_id": template_id,
		"name": str(item_template.get("name", template_id)),
		"description": str(item_template.get("description", "")),
		"item_type": str(item_template.get("item_type", "")),
		"item_type_label": str(item_template.get("item_type_label", "")),
		"equipment_type": str(item_template.get("equipment_type", "")),
		"allowed_slots": allowed_slots,
		"is_equippable": str(item_template.get("item_type", "")) == "equipment" and not allowed_slots.is_empty(),
		"quality": str(item_template.get("quality", "")),
		"quality_label": str(item_template.get("quality_label", "")),
		"icon_label": str(item_template.get("icon_label", "")),
		"icon_color": item_template.get("icon_color", Color(0.25, 0.25, 0.25, 1)),
		"location": item_instance.get("location", {}).duplicate(true),
		"runtime_state": item_instance.get("runtime_state", {}).duplicate(true),
		"effect_preview": effect_registry.get_effect_preview_text(item_template, item_instance),
	}
