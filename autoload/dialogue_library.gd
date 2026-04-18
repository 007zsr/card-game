extends Node

var dialogue_definitions: Dictionary = {}


func _ready() -> void:
	_register_default_dialogues()


func has_dialogue(dialogue_id: String) -> bool:
	return dialogue_definitions.has(dialogue_id)


func get_dialogue_definition(dialogue_id: String) -> Dictionary:
	if not has_dialogue(dialogue_id):
		return {}
	return dialogue_definitions[dialogue_id].duplicate(true)


func register_dialogue_definition(dialogue_id: String, definition: Dictionary) -> void:
	if dialogue_id.is_empty():
		return
	var normalized := definition.duplicate(true)
	normalized["dialogue_id"] = dialogue_id
	dialogue_definitions[dialogue_id] = normalized


func get_registered_dialogue_ids() -> Array:
	return dialogue_definitions.keys()


func _register_default_dialogues() -> void:
	dialogue_definitions.clear()
	register_dialogue_definition("training_ground_welcome", _build_training_ground_welcome_dialogue())
	register_dialogue_definition("mentor_npc_greeting", _build_mentor_dialogue())
	register_dialogue_definition("sealed_tablet_branch", _build_tablet_dialogue())
	register_dialogue_definition("sparring_challenge", _build_sparring_challenge_dialogue())
	register_dialogue_definition("sparring_result", _build_sparring_result_dialogue())
	register_dialogue_definition("zhongzhou_palace_test_npc", _build_zhongzhou_palace_test_npc_dialogue())


func _build_training_ground_welcome_dialogue() -> Dictionary:
	return {
		"root_node_id": "welcome_entry",
		"nodes": {
			"welcome_entry": {
				"speaker": "演武场记录",
				"text": "你踏入中州演武场，新的通用对话系统已接入地图入口、按键交互与战斗回流链路。",
				"next_node_id": "welcome_followup",
				"enter_actions": [
					{
						"type": "mark_met",
						"key": "map_event.training_ground_welcome",
					},
				],
			},
			"welcome_followup": {
				"speaker": "演武场记录",
				"text": "右侧引路弟子可测试普通 NPC 对话，角落石碑可测试条件分支，执事可测试对话后开战与战后续谈。",
			},
		},
	}


func _build_mentor_dialogue() -> Dictionary:
	return {
		"root_node_id": "first_router",
		"nodes": {
			"first_router": {
				"show_conditions": [
					{
						"type": "met",
						"key": "npc.mentor_disciple",
						"expected": false,
					},
				],
				"next_node_id": "first_meet",
				"hidden_next_node_id": "repeat_router",
			},
			"repeat_router": {
				"next_node_id": "repeat_meet",
			},
			"first_meet": {
				"speaker": "引路弟子",
				"text": "初次见面，我负责带你熟悉演武场。靠近我后按 E，就能走正式交互入口，而不是临时脚本。",
				"next_node_id": "first_followup",
				"enter_actions": [
					{
						"type": "mark_met",
						"key": "npc.mentor_disciple",
					},
				],
			},
			"first_followup": {
				"speaker": "引路弟子",
				"text": "你之后再来找我，台词会根据统一状态层切换，不会因为切图或回主界面就忘记见过你。",
			},
			"repeat_meet": {
				"speaker": "引路弟子",
				"text": "又见面了。石碑那边能测条件选项，执事那边能测对话结束后通过 BattleRouter 进入战斗。",
			},
		},
	}


func _build_tablet_dialogue() -> Dictionary:
	return {
		"root_node_id": "tablet_intro",
		"nodes": {
			"tablet_intro": {
				"speaker": "封纹石碑",
				"text": "石碑表面流转着灵纹。你想测试哪一类分支？",
				"options": [
					{
						"text": "记录石碑口令",
						"actions": [
							{
								"type": "set_flag",
								"key": "dialogue.tablet_phrase_unlocked",
								"value": true,
							},
							{
								"type": "add_value",
								"key": "dialogue.tablet_study_count",
								"value": 1,
							},
							{
								"type": "add_tag",
								"tag": "tablet_reader",
							},
						],
						"next_node_id": "tablet_phrase_saved",
					},
					{
						"text": "查看隐藏刻痕",
						"show_conditions": [
							{
								"type": "flag",
								"key": "dialogue.tablet_phrase_unlocked",
								"expected": true,
							},
						],
						"next_node_id": "tablet_secret_message",
					},
					{
						"text": "离开石碑",
						"actions": [
							{
								"type": "end_dialogue",
							},
						],
					},
				],
			},
			"tablet_phrase_saved": {
				"speaker": "封纹石碑",
				"text": "石碑记下了你的回应。下次再来时，隐藏选项会由状态层决定是否出现。",
				"next_node_id": "tablet_afterglow",
			},
			"tablet_secret_message": {
				"speaker": "封纹石碑",
				"text": "刻痕中浮现一行字：只有统一动作执行器才能稳定修改变量，再让后续节点读到最新状态。",
				"next_node_id": "tablet_afterglow",
			},
			"tablet_afterglow": {
				"speaker": "封纹石碑",
				"text": "当前累计研读次数：{value:dialogue.tablet_study_count}",
			},
		},
	}


func _build_sparring_challenge_dialogue() -> Dictionary:
	return {
		"root_node_id": "challenge_intro",
		"nodes": {
			"challenge_intro": {
				"speaker": "演武执事",
				"text": "想试试完整链路吗？你可以先听规则，也可以直接动手。",
				"options": [
					{
						"text": "先听规则",
						"next_node_id": "challenge_rules",
					},
					{
						"text": "动手",
						"actions": [
							{
								"type": "set_flag",
								"key": "dialogue.sparring_started",
								"value": true,
							},
							{
								"type": "start_battle",
								"battle_name": "演武切磋",
								"return_page_key": "map",
								"enemies": [
									{
										"template_id": "training_dummy",
										"position": {
											"row_index": 3,
											"column_index": 1,
										},
									},
								],
								"post_battle_dialogue_by_result": {
									"victory": "sparring_result",
									"defeat": "sparring_result",
									"setup_failed": "sparring_result",
								},
							},
							{
								"type": "end_dialogue",
							},
						],
					},
					{
						"text": "改日再来",
						"actions": [
							{
								"type": "end_dialogue",
							},
						],
					},
				],
			},
			"challenge_rules": {
				"speaker": "演武执事",
				"text": "切磋结束后，你会先从战斗场景返回主界面，再自动进入同一套对话运行器承接战后事件。",
				"options": [
					{
						"text": "现在开始",
						"actions": [
							{
								"type": "start_battle",
								"battle_name": "演武切磋",
								"return_page_key": "map",
								"enemies": [
									{
										"template_id": "training_dummy",
										"position": {
											"row_index": 3,
											"column_index": 1,
										},
									},
								],
								"post_battle_dialogue_by_result": {
									"victory": "sparring_result",
									"defeat": "sparring_result",
									"setup_failed": "sparring_result",
								},
							},
							{
								"type": "end_dialogue",
							},
						],
					},
					{
						"text": "先记下规则",
						"actions": [
							{
								"type": "set_flag",
								"key": "dialogue.sparring_rules_read",
								"value": true,
							},
						],
						"next_node_id": "rules_saved",
					},
				],
			},
			"rules_saved": {
				"speaker": "演武执事",
				"text": "规则已经记下了。你下次再来时，这个状态也会从统一对话状态层里读出来。",
			},
		},
	}


func _build_sparring_result_dialogue() -> Dictionary:
	return {
		"root_node_id": "victory_router",
		"nodes": {
			"victory_router": {
				"show_conditions": [
					{
						"type": "context_value",
						"path": "battle_result.result",
						"op": "==",
						"value": "victory",
					},
				],
				"next_node_id": "victory_result",
				"hidden_next_node_id": "defeat_router",
			},
			"defeat_router": {
				"show_conditions": [
					{
						"type": "context_value",
						"path": "battle_result.result",
						"op": "==",
						"value": "defeat",
					},
				],
				"next_node_id": "defeat_result",
				"hidden_next_node_id": "fallback_router",
			},
			"fallback_router": {
				"next_node_id": "fallback_result",
			},
			"victory_result": {
				"speaker": "演武执事",
				"text": "不错，这次切磋胜了。战斗结算返回后再接对话的链路已经跑通。",
				"enter_actions": [
					{
						"type": "set_flag",
						"key": "dialogue.sparring_won_once",
						"value": true,
					},
				],
			},
			"defeat_result": {
				"speaker": "演武执事",
				"text": "这次败了也没关系。关键是战斗结果已经能作为上下文重新进入通用对话系统。",
			},
			"fallback_result": {
				"speaker": "演武执事",
				"text": "战斗结果未命中特定分支，但战后回流对话已经通过统一入口接上。",
			},
		},
	}


func _build_zhongzhou_palace_test_npc_dialogue() -> Dictionary:
	return {
		"root_node_id": "first_meet_router",
		"nodes": {
			"first_meet_router": {
				"show_conditions": [
					{
						"type": "met",
						"key": "npc.zhongzhou_palace_test_npc",
						"expected": false,
					},
				],
				"next_node_id": "first_intro",
				"hidden_next_node_id": "returning_router",
			},
			"first_intro": {
				"speaker": "测试弟子",
				"text": "这里是中州大殿的测试 NPC。我自己不保存对白内容，只负责通过统一入口拉起 `zhongzhou_palace_test_npc` 这份对话配置。",
				"next_node_id": "first_intro_followup",
				"enter_actions": [
					{
						"type": "mark_met",
						"key": "npc.zhongzhou_palace_test_npc",
					},
				],
			},
			"first_intro_followup": {
				"speaker": "测试弟子",
				"text": "你现在可以选一个测试分支，我会把结果写进统一状态层；之后再来交互时，就会走不同台词。",
				"next_node_id": "choice_entry",
			},
			"choice_entry": {
				"speaker": "测试弟子",
				"text": "这轮要验证哪一项？",
				"options": [
					{
						"text": "验证普通问候分支",
						"actions": [
							{
								"type": "set_flag",
								"key": "dialogue.zhongzhou_palace_test_greeted",
								"value": true,
							},
							{
								"type": "add_value",
								"key": "dialogue.zhongzhou_palace_test_visit_score",
								"value": 1,
							},
						],
						"next_node_id": "greet_response",
					},
					{
						"text": "记录测试口令",
						"actions": [
							{
								"type": "set_flag",
								"key": "dialogue.zhongzhou_palace_test_protocol",
								"value": true,
							},
							{
								"type": "add_value",
								"key": "dialogue.zhongzhou_palace_test_visit_score",
								"value": 2,
							},
						],
						"next_node_id": "protocol_response",
					},
					{
						"text": "打开统一奖励箱",
						"actions": [
							{
								"type": "set_flag",
								"key": "dialogue.zhongzhou_palace_reward_box_opened",
								"value": true,
							},
							{
								"type": "add_value",
								"key": "dialogue.zhongzhou_palace_test_visit_score",
								"value": 3,
							},
							{
								"type": "open_reward_container",
								"display_name": "试炼奖励箱",
								"description": "该奖励箱用于验证临时生成箱也复用统一容器链。",
								"item_entries": [
									{
										"template_id": "training_helmet",
										"copies": 1,
									},
									{
										"template_id": "field_ration",
										"copies": 1,
									},
									{
										"template_id": "cold_spirit_jade",
										"copies": 1,
									},
								],
							},
							{
								"type": "end_dialogue",
							},
						],
					},
					{
						"text": "今天先到这里",
						"actions": [
							{
								"type": "end_dialogue",
							},
						],
					},
				],
			},
			"greet_response": {
				"speaker": "测试弟子",
				"text": "已记录普通问候分支。当前测试值累计：{value:dialogue.zhongzhou_palace_test_visit_score}。",
			},
			"protocol_response": {
				"speaker": "测试弟子",
				"text": "已记录测试口令分支。下次再来时，我会直接读统一状态层告诉你：这不是 NPC 本地 bool，而是正式对话状态。",
			},
			"returning_router": {
				"show_conditions": [
					{
						"type": "flag",
						"key": "dialogue.zhongzhou_palace_test_protocol",
						"expected": true,
					},
				],
				"next_node_id": "protocol_revisit",
				"hidden_next_node_id": "greet_router",
			},
			"greet_router": {
				"show_conditions": [
					{
						"type": "flag",
						"key": "dialogue.zhongzhou_palace_test_greeted",
						"expected": true,
					},
				],
				"next_node_id": "greet_revisit",
				"hidden_next_node_id": "neutral_revisit",
			},
			"protocol_revisit": {
				"speaker": "测试弟子",
				"text": "你上次选的是“记录测试口令”。这次再次交互时，分支是通过统一状态层读出来的，当前测试值：{value:dialogue.zhongzhou_palace_test_visit_score}。",
			},
			"greet_revisit": {
				"speaker": "测试弟子",
				"text": "你上次只验证了普通问候分支，所以这次我给你展示的是再次交互台词，而不是初见流程。",
			},
			"neutral_revisit": {
				"speaker": "测试弟子",
				"text": "我们已经见过面了，但你还没写入测试分支变量；这证明“首次见面”和“选项结果”是两套独立状态。",
			},
		},
	}
