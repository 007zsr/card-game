extends RefCounted

const STATE_BATTLE_INIT := "battle_init"
const STATE_TURN_START := "turn_start"
const STATE_PLAYER_ACTION_WINDOW := "player_action_window"
const STATE_COMMAND_RESOLVING := "command_resolving"
const STATE_TURN_END := "turn_end"
const STATE_ENEMY_TURN := "enemy_turn"
const STATE_ROUND_CLEANUP := "round_cleanup"
const STATE_BATTLE_END := "battle_end"

const PHASE_BEFORE := "before"
const PHASE_AFTER := "after"

const EVENT_ON_BATTLE_START := "on_battle_start"
const EVENT_ON_TURN_START := "on_turn_start"
const EVENT_ON_TURN_END := "on_turn_end"
const EVENT_BEFORE_CARD_PLAYED := "before_card_played"
const EVENT_AFTER_CARD_PLAYED := "after_card_played"
const EVENT_BEFORE_DAMAGE_CALCULATE := "before_damage_calculate"
const EVENT_BEFORE_DAMAGE_APPLIED := "before_damage_applied"
const EVENT_AFTER_DAMAGE_APPLIED := "after_damage_applied"
const EVENT_BEFORE_BLOCK_GAIN := "before_block_gain"
const EVENT_AFTER_BLOCK_GAIN := "after_block_gain"
const EVENT_ON_STATUS_APPLIED := "on_status_applied"
const EVENT_ON_STATUS_REMOVED := "on_status_removed"
const EVENT_ON_UNIT_KILLED := "on_unit_killed"

const COMMAND_DEAL_DAMAGE := "deal_damage"
const COMMAND_HEAL := "heal"
const COMMAND_GAIN_BLOCK := "gain_block"
const COMMAND_DRAW_CARD := "draw_card"
const COMMAND_MODIFY_ENERGY := "modify_energy"
const COMMAND_MOVE_CARD := "move_card"
const COMMAND_APPLY_STATUS := "apply_status"
const COMMAND_REMOVE_STATUS := "remove_status"
const COMMAND_EMIT_EVENT := "emit_event"

const ZONE_DRAW := "draw_pile"
const ZONE_HAND := "hand"
const ZONE_DISCARD := "discard_pile"
const ZONE_EXHAUST := "exhaust_pile"

const SIDE_PLAYER := "player"
const SIDE_ENEMY := "enemy"

const PLAYER_FIELD_ROWS := 1
const PLAYER_FIELD_COLUMNS := 1
const ENEMY_FIELD_ROWS := 5
const ENEMY_FIELD_COLUMNS := 5

const TARGET_RULE_STANDARD_ATTACK := "standard_attack_nearest_random"
