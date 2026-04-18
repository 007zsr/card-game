extends SceneTree

const CardLibraryScript = preload("res://autoload/card_library.gd")
const CardEffectRegistryScript = preload("res://autoload/card_effect_registry.gd")
const ItemLibraryScript = preload("res://autoload/item_library.gd")
const MapLibraryScript = preload("res://autoload/map_library_runtime.gd")
const DialogueLibraryScript = preload("res://autoload/dialogue_library.gd")
const PlayerRuntimeScript = preload("res://autoload/player_runtime.gd")
const StatusLibraryScript = preload("res://scripts/battle/core/status_library.gd")

const REPORT_ROOT := "res://project_docs/总报告"
const STANDARD_ATTACK_RULE_ID := "standard_attack_nearest_random"
const STANDARD_ATTACK_RULE_DESC := "从左到右检查敌方第 1 列到第 5 列，找到第一个非空列后，只在该列内随机选择 1 个敌人；若 1~5 列都为空，则本次攻击无有效目标。"
const SLOT_LABELS := {
	"head": "头部",
	"weapon": "武器",
	"offhand": "副手",
	"clothes": "衣服",
	"shoes": "鞋子",
	"pants": "裤子",
}
const SUMMARY_REPORT_FILES := [
	"项目总报告.md",
	"功能图鉴.md",
	"人物图鉴.md",
	"卡牌图鉴.md",
	"地图图鉴.md",
	"任务图鉴.md",
	"装备图鉴.md",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var summary_data := _collect_summary_data()
	var report_payloads := _build_report_payloads(summary_data)
	var refreshed_reports: Array[String] = []

	for file_name in SUMMARY_REPORT_FILES:
		if not report_payloads.has(file_name):
			push_error("Missing summary report payload for %s" % file_name)
			quit(1)
			return
		_write_text("%s/%s" % [REPORT_ROOT, file_name], str(report_payloads[file_name]))
		refreshed_reports.append(file_name)

	print("SUMMARY_REPORT_REFRESH_OK\t%s" % JSON.stringify({
		"refreshed_reports": refreshed_reports,
		"card_template_count": int(summary_data.get("card_count", 0)),
		"equipment_template_count": int(summary_data.get("equipment_count", 0)),
		"map_definition_count": int(summary_data.get("map_count", 0)),
		"latest_validation_run_id": str(summary_data.get("latest_validation", {}).get("run_id", "")),
		"latest_validation_token": str(summary_data.get("latest_validation", {}).get("result_token", "")),
	}))
	quit(0)


func _collect_summary_data() -> Dictionary:
	var card_library: Node = CardLibraryScript.new()
	var item_library: Node = ItemLibraryScript.new()
	var map_library: Node = MapLibraryScript.new()
	var dialogue_library: Node = DialogueLibraryScript.new()
	var card_effect_registry: Node = CardEffectRegistryScript.new()
	var status_library = StatusLibraryScript.new()

	dialogue_library._register_default_dialogues()
	card_effect_registry._register_effects()
	map_library._ensure_definitions()

	var card_entries := _collect_card_entries(card_library)
	var item_entries := _collect_item_entries(item_library, card_library)
	var map_entries := _collect_map_entries(map_library)
	var npc_entries := _collect_npc_entries(map_entries)
	var latest_validation := _find_latest_successful_headless_result("battle_framework_validation")
	var runtime_counts := _collect_headless_run_counts()
	var document_counts := _collect_document_counts()
	var starting_loadout := _collect_starting_loadout()
	var status_template_ids: Array = status_library.get_template_ids()
	status_template_ids.sort()

	return {
		"today": Time.get_date_string_from_system(),
		"card_entries": card_entries,
		"card_count": card_entries.size(),
		"default_card_entries": _filter_card_group(card_entries, "default"),
		"equipment_grant_card_entries": _filter_card_group(card_entries, "equipment_grant"),
		"formal_card_entries": _filter_card_group(card_entries, "formal_template"),
		"item_entries": item_entries,
		"equipment_entries": _filter_item_group(item_entries, "equipment"),
		"equipment_count": _filter_item_group(item_entries, "equipment").size(),
		"grant_equipment_entries": _filter_item_group(item_entries, "grant_equipment"),
		"non_equipment_entries": _filter_item_group(item_entries, "non_equipment"),
		"map_entries": map_entries,
		"map_count": map_entries.size(),
		"npc_entries": npc_entries,
		"dialogue_count": dialogue_library.get_registered_dialogue_ids().size(),
		"latest_validation": latest_validation,
		"runtime_counts": runtime_counts,
		"document_counts": document_counts,
		"starting_loadout": starting_loadout,
		"formal_effect_ids": _collect_formal_effect_ids(card_effect_registry),
		"legacy_effect_alias_ids": _collect_legacy_effect_alias_ids(card_effect_registry),
		"status_template_ids": status_template_ids,
		"single_damage_template_ids": _collect_single_damage_template_ids(card_entries),
		"has_unified_multi_strike_builder": _file_contains("res://scripts/cards/effects/multi_strike_card_effect.gd", "build_damage_action"),
		"has_scene_host_shell": FileAccess.file_exists("res://scripts/ui/main_hub_shell.gd"),
		"has_item_container_service": FileAccess.file_exists("res://autoload/item_container_service.gd"),
		"has_task_runtime": FileAccess.file_exists("res://autoload/quest_runtime.gd"),
		"has_advance_quest_placeholder": _file_contains("res://scripts/dialogue/dialogue_action_executor_runtime.gd", "advance_quest"),
	}


func _collect_card_entries(card_library: Node) -> Array:
	var entries: Array = []
	for template_id in card_library.get_template_ids():
		var template: Dictionary = card_library.get_template(str(template_id))
		if template.is_empty():
			continue
		var tags: Array = template.get("tags", []).duplicate(true)
		var group := "formal_template"
		if str(template.get("template_id", "")) in ["slash", "energy_shield"]:
			group = "default"
		elif tags.has("equipment_grant") or str(template.get("template_id", "")) in ["greatsword_smash", "test_shield_guard"]:
			group = "equipment_grant"
		entries.append({
			"template_id": str(template.get("template_id", "")),
			"name": str(template.get("name", "")),
			"description": str(template.get("description", "")),
			"cost": int(template.get("cost", 0)),
			"card_type": str(template.get("card_type", "")),
			"type_label": str(template.get("type_label", "")),
			"effect_id": str(template.get("effect_id", "")),
			"target_rule_id": str(template.get("target_rule_id", "")),
			"keywords": template.get("keywords", []).duplicate(true),
			"tags": tags,
			"group": group,
			"is_standard_attack": str(template.get("target_rule_id", "")) == STANDARD_ATTACK_RULE_ID,
		})
	return entries


func _collect_item_entries(item_library: Node, card_library: Node) -> Array:
	var entries: Array = []
	for template_id in item_library.get_template_ids():
		var template: Dictionary = item_library.get_template(str(template_id))
		if template.is_empty():
			continue
		var effects: Array = template.get("effects", []).duplicate(true)
		var effect_labels: Array[String] = []
		var granted_cards: Array[String] = []
		for effect_entry in effects:
			var label := str(effect_entry.get("label", ""))
			if not label.is_empty():
				effect_labels.append(label)
			if str(effect_entry.get("effect_id", "")) == "grant_card_on_equip":
				var granted_template_id := str(effect_entry.get("target_card_template_id", ""))
				if not granted_template_id.is_empty():
					var card_template: Dictionary = card_library.get_template(granted_template_id)
					var granted_name := str(card_template.get("name", granted_template_id))
					granted_cards.append("%s（`%s`）" % [granted_name, granted_template_id])
		var allowed_slots: Array = template.get("allowed_slots", []).duplicate(true)
		var slot_id := ""
		if not allowed_slots.is_empty():
			slot_id = str(allowed_slots[0])
		var group := "non_equipment"
		if str(template.get("item_type", "")) == "equipment":
			group = "equipment"
			if not granted_cards.is_empty():
				group = "grant_equipment"
		entries.append({
			"template_id": str(template.get("template_id", "")),
			"name": str(template.get("name", "")),
			"description": str(template.get("description", "")),
			"item_type": str(template.get("item_type", "")),
			"item_type_label": str(template.get("item_type_label", "")),
			"equipment_type": str(template.get("equipment_type", "")),
			"slot_label": _slot_label_for_id(slot_id),
			"quality_label": str(template.get("quality_label", "")),
			"effect_labels": effect_labels,
			"granted_cards": granted_cards,
			"group": group,
		})
	return entries


func _collect_map_entries(map_library: Node) -> Array:
	var map_ids: Array = map_library.map_definitions.keys()
	map_ids.sort()
	var entries: Array = []
	for map_id_variant in map_ids:
		var map_id := str(map_id_variant)
		var definition: Dictionary = map_library.get_map_definition(map_id)
		if definition.is_empty():
			continue
		entries.append({
			"map_id": map_id,
			"display_name": str(definition.get("display_name", map_id)),
			"scene_type": str(definition.get("scene_type", "")),
			"parent_world_id": str(definition.get("parent_world_id", "")),
			"region_package_display_name": str(definition.get("region_package_display_name", definition.get("display_name", map_id))),
			"description": str(definition.get("description", "")),
			"points": definition.get("points", []).duplicate(true),
		})
	return entries


func _collect_npc_entries(map_entries: Array) -> Array:
	var npcs: Array = []
	for map_entry in map_entries:
		var points: Array = map_entry.get("points", [])
		for point in points:
			if str(point.get("target_type", "")) != "npc":
				continue
			npcs.append({
				"label": str(point.get("label", "")),
				"map_name": str(map_entry.get("display_name", "")),
				"dialogue_id": str(point.get("dialogue_id", "")),
				"description": str(point.get("description", "")),
			})
	return npcs


func _collect_formal_effect_ids(card_effect_registry: Node) -> Array:
	var effect_ids := [
		"draw_cards",
		"energy_shield_guard",
		"multi_strike_damage",
		"restore_health",
		"restore_spirit_qi",
		"single_damage",
	]
	var existing: Array[String] = []
	for effect_id in effect_ids:
		if card_effect_registry.has_effect(effect_id):
			existing.append(effect_id)
	return existing


func _collect_legacy_effect_alias_ids(card_effect_registry: Node) -> Array:
	var alias_ids := [
		"slash_damage",
		"greatsword_smash_damage",
	]
	var existing: Array[String] = []
	for effect_id in alias_ids:
		if card_effect_registry.has_effect(effect_id):
			existing.append(effect_id)
	return existing


func _collect_single_damage_template_ids(card_entries: Array) -> Array:
	var template_ids: Array[String] = []
	for card_entry in card_entries:
		if str(card_entry.get("effect_id", "")) == "single_damage":
			template_ids.append(str(card_entry.get("template_id", "")))
	return template_ids


func _collect_starting_loadout() -> Array:
	var entries: Array = []
	for loadout_entry in PlayerRuntimeScript.STARTING_CARD_LOADOUT:
		entries.append({
			"template_id": str(loadout_entry.get("template_id", "")),
			"copies": int(loadout_entry.get("copies", 0)),
		})
	return entries


func _collect_headless_run_counts() -> Dictionary:
	var counts := {}
	for run_dir_name in _list_subdirectories(ProjectSettings.globalize_path("res://logs/headless_runs")):
		var label := _read_headless_label("res://logs/headless_runs/%s" % run_dir_name)
		counts[label] = int(counts.get(label, 0)) + 1
	return counts


func _collect_document_counts() -> Dictionary:
	return {
		"active_requirements": _count_files("res://project_docs/现役需求"),
		"change_records": _count_files("res://project_docs/变更记录"),
		"regression_records": _count_files("res://project_docs/回归测试"),
	}


func _filter_card_group(card_entries: Array, group: String) -> Array:
	var filtered: Array = []
	for card_entry in card_entries:
		if str(card_entry.get("group", "")) == group:
			filtered.append(card_entry)
	return filtered


func _filter_item_group(item_entries: Array, group: String) -> Array:
	var filtered: Array = []
	for item_entry in item_entries:
		if str(item_entry.get("group", "")) == group:
			filtered.append(item_entry)
	return filtered


func _build_report_payloads(summary_data: Dictionary) -> Dictionary:
	return {
		"项目总报告.md": _build_project_summary(summary_data),
		"功能图鉴.md": _build_feature_summary(summary_data),
		"人物图鉴.md": _build_people_summary(summary_data),
		"卡牌图鉴.md": _build_card_summary(summary_data),
		"地图图鉴.md": _build_map_summary(summary_data),
		"任务图鉴.md": _build_task_summary(summary_data),
		"装备图鉴.md": _build_equipment_summary(summary_data),
	}


func _build_project_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("项目总报告", str(summary_data.get("today", "")))
	var latest_validation: Dictionary = summary_data.get("latest_validation", {})
	var validation_line := _format_validation_line(latest_validation)
	var runtime_counts: Dictionary = summary_data.get("runtime_counts", {})
	var battle_run_count := int(runtime_counts.get("battle_framework_validation", 0))
	var card_count := int(summary_data.get("card_count", 0))
	var equipment_count := int(summary_data.get("equipment_count", 0))
	var map_count := int(summary_data.get("map_count", 0))
	var dialogue_count := int(summary_data.get("dialogue_count", 0))
	var formal_cards: Array = summary_data.get("formal_card_entries", [])
	var grant_equipment_entries: Array = summary_data.get("grant_equipment_entries", [])

	lines.append("## 当前项目概况")
	lines.append("")
	lines.append("当前项目已经形成以现役主链为核心的可运行结构：")
	lines.append("")
	lines.append("- `PlayerRuntime` 继续作为玩家牌库、背包、装备与外部容器转移后的唯一运行时真值。")
	lines.append("- `CardLibrary` 当前登记 %s 张正式卡牌模板，`ItemLibrary` 当前登记 %s 个正式物品模板，其中装备模板 %s 个。" % [card_count, summary_data.get("item_entries", []).size(), equipment_count])
	lines.append("- `MapLibrary` 当前登记 %s 个地图定义；`DialogueLibrary` 当前登记 %s 组正式对话定义。" % [map_count, dialogue_count])
	lines.append("- 玩家默认基础牌组维持为 %s。" % _format_starting_loadout(summary_data.get("starting_loadout", [])))
	lines.append("")
	lines.append("## 最近已落地的现役扩展")
	lines.append("")
	lines.append("- 已正式入库的扩展卡牌：`%s`。" % _join_names_from_entries(formal_cards))
	lines.append("- 已正式接入装备授卡链的装备：`%s`。" % _join_names_from_entries(grant_equipment_entries))
	lines.append("- 单段伤害卡当前已统一收束到 `single_damage`，并保持 `常规攻击` 只负责目标规则；`lightning_spell` 的多段动作继续复用同一原子 `deal_damage`。")
	lines.append("- 中州固定箱与任务/对话临时奖励箱继续共用统一容器链，不再依赖测试箱硬编码内容。")
	lines.append("")
	lines.append("## 当前验证状态")
	lines.append("")
	lines.append("- 最新正式战斗框架验证：%s" % validation_line)
	lines.append("- 当前 `logs/headless_runs` 中 `battle_framework_validation` 标签目录数为 %s；治理口径仍要求每个 run label 最多保留 10 份。" % battle_run_count)
	lines.append("")
	lines.append("## 当前文档治理口径")
	lines.append("")
	lines.append("- 总报告固定为 7 份，并统一通过 `DOC_REFRESH_ALL_SUMMARIES` 刷新。")
	lines.append("- `DOC_REFRESH_ALL_SUMMARIES` 的现役顺序为：先检查 `logs/headless_runs`，再刷新 7 份总报告，最后检查 `project_docs/现役需求`、`project_docs/变更记录`、`project_docs/回归测试` 的 10 份上限。")
	lines.append("- 超额项统一进入 `trash/`，并继续遵守 `copy -> verify -> delete source`。")
	return "\n".join(lines) + "\n"


func _build_feature_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("功能图鉴", str(summary_data.get("today", "")))
	var formal_effect_ids: Array = summary_data.get("formal_effect_ids", [])
	var legacy_alias_ids: Array = summary_data.get("legacy_effect_alias_ids", [])
	var status_template_ids: Array = summary_data.get("status_template_ids", [])
	var single_damage_template_ids: Array = summary_data.get("single_damage_template_ids", [])
	var latest_validation: Dictionary = summary_data.get("latest_validation", {})

	lines.append("## 当前正式功能条目")
	lines.append("")
	lines.append("### 1. 主界面与页面壳层")
	lines.append("")
	lines.append("- 开始界面、主界面、地图页、装备页、我的卡牌页与共享模态层均已运行在现役主链上。")
	if bool(summary_data.get("has_scene_host_shell", false)):
		lines.append("- 主界面继续保留 `SceneHost + PanelOverlay` 壳层结构，场景层与功能面板层不再混写。")
	lines.append("")
	lines.append("### 2. 卡牌模板与统一效果入口")
	lines.append("")
	lines.append("- `CardLibrary` 当前登记 %s 张模板卡；其中正式模板扩展卡为 `%s`。" % [summary_data.get("card_count", 0), _join_names_from_entries(summary_data.get("formal_card_entries", []))])
	lines.append("- 当前正式效果入口：`%s`。" % "`, `".join(formal_effect_ids))
	lines.append("- 当前历史兼容别名：`%s`。" % "`, `".join(legacy_alias_ids))
	lines.append("- `slash / greatsword_smash / power_strike` 已统一绑定 `single_damage`：`%s`。" % "`, `".join(single_damage_template_ids))
	if bool(summary_data.get("has_unified_multi_strike_builder", false)):
		lines.append("- `multi_strike_damage` 当前只负责段数与每段重选目标，原子伤害动作继续复用 `single_damage_card_effect.gd` 的统一构造器。")
	lines.append("")
	lines.append("### 3. 一次性延迟状态与回合开始挂点")
	lines.append("")
	lines.append("- 当前正式状态模板：`%s`。" % "`, `".join(status_template_ids))
	lines.append("- `shield_spell` 与 `wall_run` 所需的“下回合开始触发 1 次”能力，当前已经通过统一状态主链中的 `next_turn_block / next_turn_draw` 落入同一状态层；旧 `*_once` id 仅保留兼容映射。")
	lines.append("")
	lines.append("### 4. 装备授卡、容器与对话链")
	lines.append("")
	lines.append("- 装备授卡继续统一走 `EquipmentService + EquipmentEffectRegistry + PlayerRuntime`，当前带授卡效果的装备模板共有 %s 个。" % summary_data.get("grant_equipment_entries", []).size())
	if bool(summary_data.get("has_item_container_service", false)):
		lines.append("- 固定场景箱与临时奖励箱继续共用统一 `ItemContainerService` 容器链。")
	lines.append("- `DialogueLibrary` 当前已登记 %s 组正式对话定义，并继续承接地图交互与奖励容器入口。" % summary_data.get("dialogue_count", 0))
	lines.append("")
	lines.append("### 5. 正式验证与治理")
	lines.append("")
	lines.append("- 当前正式战斗框架 wrapper：`tools/headless_runner/run_battle_framework_validation.ps1`。")
	lines.append("- 最新正式验证：%s" % _format_validation_line(latest_validation))
	lines.append("- 文档与运行时留存仍统一遵守 10 份上限与 `copy -> verify -> delete source`。")
	return "\n".join(lines) + "\n"


func _build_people_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("人物图鉴", str(summary_data.get("today", "")))
	var npc_entries: Array = summary_data.get("npc_entries", [])

	lines.append("## 当前正式条目")
	lines.append("")
	lines.append("### 1. 玩家主角")
	lines.append("")
	lines.append("- 当前定位：玩家控制角色")
	lines.append("- 当前状态：现役运行时主体")
	lines.append("- 当前说明：")
	lines.append("  - 角色属性、装备、背包、牌库与外部容器转移结果统一归 `PlayerRuntime` 管理。")
	lines.append("  - 后续战斗、地图与外部系统扩展继续沿统一运行时主链接入。")
	lines.append("")
	var index := 2
	for npc_entry in npc_entries:
		lines.append("### %s. %s" % [index, str(npc_entry.get("label", ""))])
		lines.append("")
		lines.append("- 当前定位：现役地图 NPC 交互点")
		lines.append("- 所在地图：%s" % str(npc_entry.get("map_name", "")))
		lines.append("- 对话入口：`%s`" % str(npc_entry.get("dialogue_id", "")))
		lines.append("- 当前说明：%s" % str(npc_entry.get("description", "")))
		lines.append("")
		index += 1
	lines.append("## 当前范围说明")
	lines.append("")
	lines.append("- 本图鉴只记录已经挂到现役地图交互点或玩家运行时主链上的正式人物条目。")
	lines.append("- 其余对话配置与战斗测试敌人仍作为系统验证资源，不单独扩展为人物图鉴正式条目。")
	return "\n".join(lines) + "\n"


func _build_card_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("卡牌图鉴", str(summary_data.get("today", "")))
	var default_cards: Array = summary_data.get("default_card_entries", [])
	var equipment_cards: Array = summary_data.get("equipment_grant_card_entries", [])
	var formal_cards: Array = summary_data.get("formal_card_entries", [])

	lines.append("## 当前系统口径")
	lines.append("")
	lines.append("- 卡牌模板唯一来源：`CardLibrary`")
	lines.append("- 卡牌行为统一入口：`CardEffectRegistry`")
	lines.append("- 玩家持有方式：单卡实例制")
	lines.append("- 外部系统对牌库的影响，最终都落到 `PlayerRuntime` 的牌库实例上")
	lines.append("- 玩家默认基础牌组：%s" % _format_starting_loadout(summary_data.get("starting_loadout", [])))
	lines.append("")
	lines.append("## 当前公共目标规则")
	lines.append("")
	lines.append("### 常规攻击")
	lines.append("")
	lines.append("- 规则 id：`%s`" % STANDARD_ATTACK_RULE_ID)
	lines.append("- 显示关键词：`常规攻击`")
	lines.append("- 当前规则：%s" % STANDARD_ATTACK_RULE_DESC)
	lines.append("")
	lines.append("## 当前卡牌条目")
	lines.append("")
	lines.append("### 默认基础卡")
	lines.append("")
	_append_card_entries(lines, default_cards, 1)
	lines.append("### 装备联动与测试卡")
	lines.append("")
	_append_card_entries(lines, equipment_cards, default_cards.size() + 1)
	lines.append("### 正式模板扩展卡")
	lines.append("")
	_append_card_entries(lines, formal_cards, default_cards.size() + equipment_cards.size() + 1)
	lines.append("## 当前相关链路说明")
	lines.append("")
	lines.append("- `lightning_spell` 与 `power_strike` 当前绑定 `%s`，属于“常规攻击”；其余新扩展卡不绑定该目标规则。" % STANDARD_ATTACK_RULE_ID)
	lines.append("- `slash / greatsword_smash / power_strike` 当前统一通过 `single_damage` 进入单段伤害执行链。")
	lines.append("- 装备授卡与撤卡继续通过统一外部授卡协议接入。")
	return "\n".join(lines) + "\n"


func _build_generic_map_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("地图图鉴", str(summary_data.get("today", "")))
	var map_entries: Array = summary_data.get("map_entries", [])
	var children_by_parent: Dictionary = {}
	var package_root_entries: Array = []
	var single_region_names: Array[String] = []
	var zhongzhou_points: Array = []
	var has_world_overview := false

	for map_entry in map_entries:
		var map_id := str(map_entry.get("map_id", ""))
		var parent_world_id := str(map_entry.get("parent_world_id", ""))
		if map_id == "world_overview":
			has_world_overview = true
		if map_id == "zhongzhou_region":
			zhongzhou_points = map_entry.get("points", [])
		if parent_world_id.is_empty():
			continue
		if not children_by_parent.has(parent_world_id):
			children_by_parent[parent_world_id] = []
		children_by_parent[parent_world_id].append(map_entry)

	for map_entry in map_entries:
		var map_id := str(map_entry.get("map_id", ""))
		if map_id == "zhongzhou_region" or str(map_entry.get("scene_type", "")) != "region":
			continue
		if children_by_parent.has(map_id):
			package_root_entries.append(map_entry)
		else:
			single_region_names.append(str(map_entry.get("display_name", "")))

	package_root_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("map_id", "")) < str(b.get("map_id", ""))
	)
	single_region_names.sort()

	lines.append("## 当前地图总口径")
	lines.append("")
	lines.append("- 当前地图主链：`MapLibrary + MapRuntime + MapRouter`")
	lines.append("- 当前登记地图定义数量：%s" % summary_data.get("map_count", 0))
	lines.append("- `world_overview` 当前是否仍在现役链：%s" % ("是" if has_world_overview else "否"))
	lines.append("")
	lines.append("## 当前已接入地图结构")
	lines.append("")

	for package_root_entry in package_root_entries:
		var root_map_id := str(package_root_entry.get("map_id", ""))
		var package_display_name := str(package_root_entry.get("region_package_display_name", package_root_entry.get("display_name", root_map_id)))
		var scene_names: Array[String] = [str(package_root_entry.get("display_name", root_map_id))]
		for child_entry in children_by_parent.get(root_map_id, []):
			scene_names.append(str(child_entry.get("display_name", "")))
		scene_names.sort()
		lines.append("### %s" % package_display_name)
		lines.append("")
		lines.append("- 当前定位：州级多场景合集")
		lines.append("- 当前子场景：%s" % "、".join(scene_names))
		lines.append("- 当前说明：%s" % str(package_root_entry.get("description", "")))
		lines.append("")

	lines.append("### 中州")
	lines.append("")
	lines.append("- 当前定位：现役州地图")
	lines.append("- 当前已挂接点位：")
	for point in zhongzhou_points:
		lines.append("  - `%s`：%s" % [str(point.get("point_id", "")), str(point.get("label", ""))])
	lines.append("")
	lines.append("### 其余单张州地图")
	lines.append("")
	lines.append("- 当前州地图：%s" % "、".join(single_region_names))
	lines.append("- 这些州当前主要承接州际出口，不额外拆分为多张州内场景。")
	return "\n".join(lines) + "\n"


func _build_map_summary(summary_data: Dictionary) -> String:
	return _build_generic_map_summary(summary_data)
	var lines: Array[String] = _build_report_preamble("地图图鉴", str(summary_data.get("today", "")))
	var map_entries: Array = summary_data.get("map_entries", [])
	var hanshuang_child_names: Array[String] = []
	var other_region_names: Array[String] = []
	var zhongzhou_points: Array = []
	var has_world_overview := false
	for map_entry in map_entries:
		var map_id := str(map_entry.get("map_id", ""))
		if map_id == "world_overview":
			has_world_overview = true
		if str(map_entry.get("parent_world_id", "")) == "hanshuang_huangyuan_region":
			hanshuang_child_names.append(str(map_entry.get("display_name", "")))
		elif str(map_entry.get("scene_type", "")) == "region" and map_id not in ["hanshuang_huangyuan_region", "zhongzhou_region"]:
			other_region_names.append(str(map_entry.get("display_name", "")))
		elif map_id == "zhongzhou_region":
			zhongzhou_points = map_entry.get("points", [])
	hanshuang_child_names.sort()
	other_region_names.sort()

	lines.append("## 当前地图总口径")
	lines.append("")
	lines.append("- 当前地图主链：`MapLibrary + MapRuntime + MapRouter`")
	lines.append("- 当前登记地图定义数量：%s" % summary_data.get("map_count", 0))
	lines.append("- `world_overview` 当前是否仍在现役链：%s" % ("是" if has_world_overview else "否"))
	lines.append("")
	lines.append("## 当前已接入地图结构")
	lines.append("")
	lines.append("### 寒霜荒原")
	lines.append("")
	lines.append("- 当前定位：州级多场景合集")
	lines.append("- 当前子场景：%s" % "、".join(hanshuang_child_names))
	lines.append("- 当前说明：寒霜荒原继续承接州内多场景浏览与州际回流入口。")
	lines.append("")
	lines.append("### 中州")
	lines.append("")
	lines.append("- 当前定位：现役州地图")
	lines.append("- 当前已挂接点位：")
	for point in zhongzhou_points:
		lines.append("  - `%s`：%s" % [str(point.get("point_id", "")), str(point.get("label", ""))])
	lines.append("")
	lines.append("### 其余单张州地图")
	lines.append("")
	lines.append("- 当前州地图：%s" % "、".join(other_region_names))
	lines.append("- 这些州当前主要承接州际出口，不额外拆分为多张州内场景。")
	return "\n".join(lines) + "\n"


func _build_task_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("任务图鉴", str(summary_data.get("today", "")))
	lines.append("## 当前任务系统状态")
	lines.append("")
	if bool(summary_data.get("has_task_runtime", false)):
		lines.append("- 已检测到正式任务运行时入口文件。")
	else:
		lines.append("- 当前项目尚未检测到正式 `QuestRuntime` 级别的任务运行时入口。")
	if bool(summary_data.get("has_advance_quest_placeholder", false)):
		lines.append("- 对话动作层仍保留 `advance_quest` 预留挂点，但尚未形成完整任务主链。")
	lines.append("- 因此当前没有正式完成中的任务线可登记为现役任务条目。")
	lines.append("")
	lines.append("## 当前记录口径")
	lines.append("")
	lines.append("- 已完成任务线：暂无正式接入并可追踪的任务线。")
	lines.append("- 当前进行中的任务线：暂无正式接入并可追踪的任务线。")
	lines.append("- 当前主推进下一步：将任务系统从预留动作挂点继续接入正式运行时真值。")
	return "\n".join(lines) + "\n"


func _build_equipment_summary(summary_data: Dictionary) -> String:
	var lines: Array[String] = _build_report_preamble("装备图鉴", str(summary_data.get("today", "")))
	var equipment_entries: Array = summary_data.get("equipment_entries", [])
	var grant_equipment_entries: Array = summary_data.get("grant_equipment_entries", [])
	var non_equipment_entries: Array = summary_data.get("non_equipment_entries", [])
	var training_entries: Array = []
	var other_equipment_entries: Array = []
	for entry in equipment_entries:
		if str(entry.get("group", "")) == "grant_equipment":
			continue
		training_entries.append(entry)
	for entry in grant_equipment_entries:
		other_equipment_entries.append(entry)

	lines.append("## 当前系统口径")
	lines.append("")
	lines.append("- 物品模板统一来自 `ItemLibrary`。")
	lines.append("- 玩家背包、装备槽与物品实例真值统一来自 `PlayerRuntime`。")
	lines.append("- 装备、卸下、替换、交换与拖拽统一走 `EquipmentService`。")
	lines.append("- 当前正式装备模板数量：%s；其中授卡装备数量：%s。" % [equipment_entries.size(), grant_equipment_entries.size()])
	lines.append("")
	lines.append("## 当前正式接入的装备模板")
	lines.append("")
	lines.append("### 基础训练与验证装备")
	lines.append("")
	_append_item_entries(lines, training_entries, true)
	lines.append("### 装备授卡与联动装备")
	lines.append("")
	_append_item_entries(lines, other_equipment_entries, true)
	lines.append("### 非装备物品")
	lines.append("")
	_append_item_entries(lines, non_equipment_entries, false)
	lines.append("## 当前效果范围说明")
	lines.append("")
	lines.append("- 当前正式效果主要覆盖属性修正、装备授卡与按来源精准撤卡。")
	lines.append("- 已落地到 `ItemLibrary` 的新装备会在再次执行 `DOC_REFRESH_ALL_SUMMARIES` 时自动进入本图鉴。")
	return "\n".join(lines) + "\n"


func _build_report_preamble(title: String, today: String) -> Array[String]:
	return [
		"# %s" % title,
		"",
		"## 文档元信息",
		"- 文档标题：%s" % title,
		"- 文档类型：对外总报告",
		"- 面向对象：外部查看者、策划、协作者",
		"- 更新方式：manual",
		"- 最近更新时间：%s" % today,
		"- 当前状态：现行",
		"",
		"## 更新规则",
		"",
		"本文档只允许在收到固定指令 `DOC_REFRESH_ALL_SUMMARIES` 后，与其余 6 份总报告一起统一刷新。",
		"",
	]


func _append_card_entries(lines: Array[String], entries: Array, start_index: int) -> void:
	var index := start_index
	for card_entry in entries:
		lines.append("### %s. %s" % [index, str(card_entry.get("name", ""))])
		lines.append("")
		lines.append("- 模板 id：`%s`" % str(card_entry.get("template_id", "")))
		lines.append("- 类型：%s" % str(card_entry.get("type_label", "")))
		lines.append("- 费用：%s 灵气" % int(card_entry.get("cost", 0)))
		lines.append("- 效果：%s" % str(card_entry.get("description", "")))
		lines.append("- 效果入口：`%s`" % str(card_entry.get("effect_id", "")))
		lines.append("- 是否属于常规攻击：%s" % ("是" if bool(card_entry.get("is_standard_attack", false)) else "否"))
		var target_rule_id := str(card_entry.get("target_rule_id", ""))
		lines.append("- 目标规则：%s" % ("`%s`" % target_rule_id if not target_rule_id.is_empty() else "无"))
		lines.append("")
		index += 1


func _append_item_entries(lines: Array[String], entries: Array, include_slot: bool) -> void:
	var index := 1
	for item_entry in entries:
		lines.append("### %s. %s" % [index, str(item_entry.get("name", ""))])
		lines.append("")
		lines.append("- 模板 id：`%s`" % str(item_entry.get("template_id", "")))
		lines.append("- 类型：%s" % str(item_entry.get("item_type_label", "")))
		if include_slot:
			lines.append("- 槽位：%s" % str(item_entry.get("slot_label", "无")))
		lines.append("- 描述：%s" % str(item_entry.get("description", "")))
		var effect_labels: Array = item_entry.get("effect_labels", [])
		lines.append("- 装备效果：%s" % ("；".join(effect_labels) if not effect_labels.is_empty() else "无额外效果"))
		var granted_cards: Array = item_entry.get("granted_cards", [])
		lines.append("- 是否授予卡牌：%s" % ("是" if not granted_cards.is_empty() else "否"))
		lines.append("- 授予卡牌：%s" % ("；".join(granted_cards) if not granted_cards.is_empty() else "无"))
		lines.append("")
		index += 1


func _join_names_from_entries(entries: Array) -> String:
	var names: Array[String] = []
	for entry in entries:
		names.append(str(entry.get("name", "")))
	return "、".join(names)


func _format_starting_loadout(loadout_entries: Array) -> String:
	var parts: Array[String] = []
	for loadout_entry in loadout_entries:
		parts.append("`%s` × %s" % [str(loadout_entry.get("template_id", "")), int(loadout_entry.get("copies", 0))])
	return " + ".join(parts)


func _format_validation_line(validation_data: Dictionary) -> String:
	if validation_data.is_empty():
		return "暂无成功结果。"
	return "`%s`（token：`%s`，完成时间：%s）" % [
		str(validation_data.get("run_id", "")),
		str(validation_data.get("result_token", "")),
		str(validation_data.get("end_time_utc", "")),
	]


func _slot_label_for_id(slot_id: String) -> String:
	return str(SLOT_LABELS.get(slot_id, slot_id if not slot_id.is_empty() else "无"))


func _count_files(relative_path: String) -> int:
	var absolute_path := ProjectSettings.globalize_path(relative_path)
	var directory := DirAccess.open(absolute_path)
	if directory == null:
		return 0
	var count := 0
	directory.list_dir_begin()
	while true:
		var entry_name := directory.get_next()
		if entry_name.is_empty():
			break
		if directory.current_is_dir() or entry_name.begins_with("."):
			continue
		count += 1
	directory.list_dir_end()
	return count


func _list_subdirectories(absolute_path: String) -> Array[String]:
	var result: Array[String] = []
	var directory := DirAccess.open(absolute_path)
	if directory == null:
		return result
	directory.list_dir_begin()
	while true:
		var entry_name := directory.get_next()
		if entry_name.is_empty():
			break
		if entry_name.begins_with("."):
			continue
		if directory.current_is_dir():
			result.append(entry_name)
	directory.list_dir_end()
	result.sort()
	return result


func _read_headless_label(relative_run_dir: String) -> String:
	var meta_payload := _read_json_file("%s/meta.json" % relative_run_dir)
	if not meta_payload.is_empty():
		var label := str(meta_payload.get("label", "")).strip_edges()
		if not label.is_empty():
			return label
	var run_dir_name := relative_run_dir.get_file()
	var parts := run_dir_name.split("_", false, 1)
	if parts.size() == 2 and not str(parts[1]).is_empty():
		return str(parts[1])
	return run_dir_name


func _find_latest_successful_headless_result(label: String) -> Dictionary:
	var latest_payload := {}
	for run_dir_name in _list_subdirectories(ProjectSettings.globalize_path("res://logs/headless_runs")):
		var relative_run_dir := "res://logs/headless_runs/%s" % run_dir_name
		if _read_headless_label(relative_run_dir) != label:
			continue
		var result_payload := _read_json_file("%s/result.json" % relative_run_dir)
		if result_payload.is_empty():
			continue
		if str(result_payload.get("status", "")) != "success":
			continue
		if latest_payload.is_empty() or run_dir_name > str(latest_payload.get("run_id", "")):
			var script_reported: Dictionary = result_payload.get("script_reported_result", {})
			var details: Dictionary = script_reported.get("details", {})
			latest_payload = {
				"run_id": run_dir_name,
				"end_time_utc": str(result_payload.get("end_time_utc", "")),
				"result_token": str(details.get("result_token", "")),
			}
	return latest_payload


func _read_json_file(relative_path: String) -> Dictionary:
	var absolute_path := ProjectSettings.globalize_path(relative_path)
	if not FileAccess.file_exists(absolute_path):
		return {}
	var file := FileAccess.open(absolute_path, FileAccess.READ)
	if file == null:
		return {}
	var payload_text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(payload_text)
	if parsed is Dictionary:
		return parsed
	return {}


func _file_contains(relative_path: String, needle: String) -> bool:
	var absolute_path := ProjectSettings.globalize_path(relative_path)
	if not FileAccess.file_exists(absolute_path):
		return false
	var file := FileAccess.open(absolute_path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	return text.contains(needle)


func _write_text(relative_path: String, content: String) -> void:
	var absolute_path := ProjectSettings.globalize_path(relative_path)
	DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	var file := FileAccess.open(absolute_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open %s for writing." % absolute_path)
		quit(1)
		return
	file.store_string(content)
	file.close()
