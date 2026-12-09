extends GutTest
## game/enemies/enemy_statuses.gd 與它在 EnemyManager 中的效果：持續傷害、緩速、凍結、暈眩、擊退、易傷、
## 控制抗性、擊退免疫，以及狀態跟著怪物搬移、重用的格位乾淨。

const GRUNT: int = 0
const BOSS: int = 1
const TANK: int = 2
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_grunt",
		"max_hp": 100.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0
	},
	{
		"id": "mob_test_boss",
		"max_hp": 1000.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0,
		"cc_resistance": 1.0,
		"knockback_immune": true,
	},
	{
		"id": "mob_test_tank",
		"max_hp": 500.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0,
		"cc_resistance": 0.5,
	},
]
const CONFIG: Dictionary = {
	"capacity": 50,
	"hash_cell_size": 2.0,
	"separation_stiffness": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 30.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const STATUS_CONFIG: Dictionary = {
	"dot_tick_interval": 0.5, "knockback_duration": 0.2, "max_knock_step_ratio": 0.5
}
## 疊層規則（M-37）：最多 10 層、每層 +20%、跳速吃急速、凍傷每層緩速 1%。
const STACK_CONFIG: Dictionary = {
	"dot_tick_interval": 0.5,
	"dot_haste_factor": 0.5,
	"dot_tick_min": 0.2,
	"dot_max_stacks": 10,
	"dot_stack_bonus": 0.2,
	"frostbite_slow_per_stack": 0.01,
	"dots":
	{"burn": {"ratio": 0.18, "duration": 3.0}, "frostbite": {"ratio": 0.1, "duration": 3.0}},
	"knockback_duration": 0.2,
	"max_knock_step_ratio": 0.5
}
const PLAYER: Vector2 = Vector2.ZERO
const PLAYER_RADIUS: float = 0.45
const FAR: Vector2 = Vector2(-18.0, -18.0)
const EPSILON: float = 0.001
const DELTA: float = 0.05

var _map: ArenaMap
var _enemies: EnemyManager
var _statuses: EnemyStatuses
var _log: HitLog


## 牆（x 4～5.5、z −5～5）。
func before_each() -> void:
	_map = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles":
				[{"shape": "box", "center": [4.75, 0.0], "size": [1.5, 10.0], "height": 2.0}],
			}
		)
	)
	_enemies = EnemyManager.new(_map, MONSTERS, CONFIG, STATUS_CONFIG)
	_statuses = _enemies.statuses
	_log = HitLog.new()


func _tick(seconds: float, player: Vector2 = FAR) -> void:
	var steps: int = roundi(seconds / DELTA)
	for k: int in steps:
		_enemies.step(DELTA, player, PLAYER_RADIUS)
		_statuses.tick(DELTA, _enemies, _log)


# ---- 持續傷害 ----


func test_dot_ticks_through_hit_log_with_source() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_statuses.apply_dot(0, EnemyStatuses.Dot.BURN, 10.0, 1.6, "mg_fire_bolt")
	assert_eq(_statuses.flags[0] & EnemyStatuses.FLAG_BURN, EnemyStatuses.FLAG_BURN, "燃燒旗標")
	_tick(1.0)
	assert_eq(_log.size(), 2, "0.5、1.0 秒各跳一次")
	_tick(1.0)
	assert_eq(_log.size(), 3, "1.6 秒內共三跳")
	assert_almost_eq(_enemies.hp[0], 70.0, EPSILON, "扣 3 × 10")
	assert_eq(_log.sources[0], "mg_fire_bolt", "記在施加它的技能底下")
	assert_eq(_log.damage_types[0], HitLog.TYPE_DOT, "傷害類型是持續傷害")
	assert_eq(_log.crits[0], 0, "持續傷害不爆擊")
	assert_eq(_statuses.flags[0], 0, "時間到旗標清除")
	assert_eq(_statuses.total_dot_ticks, 3, "累計跳數")


func test_dot_reapply_keeps_strongest() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_statuses.apply_dot(0, EnemyStatuses.Dot.POISON, 5.0, 1.0, "weak")
	_statuses.apply_dot(0, EnemyStatuses.Dot.POISON, 8.0, 0.6, "strong")
	_statuses.apply_dot(0, EnemyStatuses.Dot.POISON, 2.0, 3.0, "long")
	var slot: int = EnemyStatuses.Dot.POISON
	assert_almost_eq(_statuses.dot_damage[slot], 8.0, EPSILON, "每跳取較高者")
	assert_eq(_statuses.dot_source[slot], "strong", "來源跟著較高的那一個")
	assert_almost_eq(_statuses.dot_remaining[slot], 3.0, EPSILON, "時間取較長者")


func test_dot_kill_is_recorded() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.hp[0] = 15.0
	# 暈眩讓牠留在原地，方便比對死亡位置。
	_statuses.apply_stun(0, GRUNT, 10.0)
	_statuses.apply_dot(0, EnemyStatuses.Dot.BLEED, 10.0, 5.0, "sw_bleed")
	_tick(1.5)
	assert_eq(_log.size(), 2, "第二跳打死後不再跳")
	assert_eq(_log.killed[1], 1, "持續傷害的擊殺有記錄（會掉魂晶、算擊殺）")
	assert_eq(_log.positions[1], Vector2(-10.0, 10.0), "記下死亡位置")


# ---- 疊層（M-37） ----


func _use_stacks() -> void:
	_enemies = EnemyManager.new(_map, MONSTERS, CONFIG, STACK_CONFIG)
	_statuses = _enemies.statuses


## 沒寫疊層參數時照舊：不疊層、不吃急速、沒有表。
func test_missing_stack_config_keeps_old_rules() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	for k: int in 3:
		_statuses.apply_dot(0, EnemyStatuses.Dot.BURN, 10.0, 3.0, "a")
	assert_eq(_statuses.dot_stacks[EnemyStatuses.Dot.BURN], 1, "最多 1 層")
	assert_almost_eq(_statuses.dot_tick_damage(0, EnemyStatuses.Dot.BURN), 10.0, EPSILON)
	_statuses.set_haste(100.0)
	assert_almost_eq(_statuses.tick_interval, 0.5, EPSILON, "不吃急速")
	assert_almost_eq(_statuses.dot_ratio(EnemyStatuses.Dot.BURN), 0.0, EPSILON, "沒有表")


func test_stacks_add_and_scale_ticks() -> void:
	_use_stacks()
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.hp[0] = 1.0e6
	var burn: int = EnemyStatuses.Dot.BURN
	_statuses.apply_dot(0, burn, 10.0, 3.0, "a")
	_statuses.apply_dot(0, burn, 10.0, 3.0, "a", ElementIds.NEUTRAL, 2)
	assert_eq(_statuses.dot_stacks[burn], 3, "1 + 2 層")
	assert_almost_eq(_statuses.dot_tick_damage(0, burn), 10.0 * 1.4, EPSILON, "3 層 × 1.4")
	_tick(0.5)
	assert_almost_eq(_log.amounts[0], 14.0, EPSILON, "跳傷含疊層")
	_statuses.apply_dot(0, burn, 10.0, 3.0, "a", ElementIds.NEUTRAL, 20)
	assert_eq(_statuses.dot_stacks[burn], 10, "最多 10 層")
	assert_almost_eq(_statuses.dot_tick_damage(0, burn), 28.0, EPSILON, "10 層 2.8 倍")


func test_stronger_hit_overwrites_weaker_only_stacks() -> void:
	_use_stacks()
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	var burn: int = EnemyStatuses.Dot.BURN
	_statuses.apply_dot(0, burn, 10.0, 1.0, "weak")
	_statuses.apply_dot(0, burn, 15.0, 3.0, "strong")
	_statuses.apply_dot(0, burn, 5.0, 2.0, "weaker")
	assert_almost_eq(_statuses.dot_damage[burn], 15.0, EPSILON, "較高的覆寫基準")
	assert_eq(_statuses.dot_source[burn], "strong")
	assert_eq(_statuses.dot_stacks[burn], 3, "較低的只疊層")
	assert_almost_eq(_statuses.dot_remaining[burn], 3.0, EPSILON, "時間取較長者")


func test_stacks_reset_when_expired() -> void:
	_use_stacks()
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.hp[0] = 1.0e6
	var burn: int = EnemyStatuses.Dot.BURN
	_statuses.apply_dot(0, burn, 10.0, 1.0, "a", ElementIds.NEUTRAL, 5)
	_tick(1.5)
	assert_eq(_statuses.dot_stacks[burn], 0, "到期歸零")
	_statuses.apply_dot(0, burn, 4.0, 1.0, "b")
	assert_eq(_statuses.dot_stacks[burn], 1, "重新從 1 層")
	assert_almost_eq(_statuses.dot_damage[burn], 4.0, EPSILON, "新的基準")


func test_tick_interval_from_haste() -> void:
	_use_stacks()
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.hp[0] = 1.0e6
	_statuses.set_haste(100.0)
	assert_almost_eq(_statuses.tick_interval, 0.5 / 1.5, EPSILON, "急速 100")
	_statuses.apply_dot(0, EnemyStatuses.Dot.BURN, 1.0, 1.0, "a")
	_tick(1.0)
	assert_eq(_log.size(), 3, "1 秒 3 跳")
	_statuses.set_haste(300.0)
	assert_almost_eq(_statuses.tick_interval, 0.2, EPSILON, "急速 300 剛好下限")
	_statuses.set_haste(1000.0)
	assert_almost_eq(_statuses.tick_interval, 0.2, EPSILON, "不低於 0.2")


## 凍傷每層緩速 1%，和緩速分開相乘；不算「緩速中」；不吃控制抗性（免疫的頭目也慢）。
func test_frostbite_slow() -> void:
	_use_stacks()
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.spawn(BOSS, Vector2(10.0, 10.0))
	var frost: int = EnemyStatuses.Dot.FROSTBITE
	_statuses.apply_dot(0, frost, 1.0, 3.0, "a", ElementIds.NEUTRAL, 5)
	assert_ne(_statuses.flags[0] & EnemyStatuses.FLAG_FROSTBITE, 0, "凍傷旗標")
	assert_almost_eq(_statuses.speed_factor(0), 0.95, EPSILON, "5 層慢 5%")
	assert_false(_statuses.is_chilled(0), "凍傷不算緩速中")
	_statuses.apply_slow(0, GRUNT, 0.6, 3.0)
	assert_almost_eq(_statuses.speed_factor(0), 0.6 * 0.95, EPSILON, "和緩速相乘")
	assert_true(_statuses.is_chilled(0))
	_statuses.apply_dot(1, frost, 1.0, 3.0, "a", ElementIds.NEUTRAL, 10)
	assert_almost_eq(_statuses.speed_factor(1), 0.9, EPSILON, "免疫控制的頭目也慢 10%")


# ---- 控制 ----


func test_slow_reduces_movement() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.spawn(GRUNT, Vector2(-10.0, -10.0))
	_tick(0.1, Vector2(-10.0, 0.0))
	_statuses.apply_slow(0, GRUNT, 0.5, 5.0)
	var start_a: Vector2 = _enemies.positions[0]
	var start_b: Vector2 = _enemies.positions[1]
	_tick(1.0, Vector2(-10.0, 0.0))
	var moved_a: float = _enemies.positions[0].distance_to(start_a)
	var moved_b: float = _enemies.positions[1].distance_to(start_b)
	assert_almost_eq(
		moved_a, moved_b * 0.5, 0.05, "緩速 50%% 走一半的距離（%.2f vs %.2f）" % [moved_a, moved_b]
	)


func test_freeze_and_stun_stop_movement_and_contact() -> void:
	_enemies.spawn(GRUNT, Vector2(1.0, 0.0))
	_enemies.spawn(GRUNT, Vector2(-8.0, 8.0))
	_tick(0.1, PLAYER)
	_statuses.apply_freeze(0, GRUNT, 2.0)
	_statuses.apply_stun(1, GRUNT, 2.0)
	var frozen_at: Vector2 = _enemies.positions[0]
	var stunned_at: Vector2 = _enemies.positions[1]
	var hits_before: int = _enemies.total_hits
	_tick(1.5, PLAYER)
	assert_true(_enemies.positions[0].distance_to(frozen_at) < EPSILON, "凍結不動")
	assert_true(_enemies.positions[1].distance_to(stunned_at) < EPSILON, "暈眩不動")
	assert_eq(_enemies.total_hits, hits_before, "凍結的怪貼著玩家也不攻擊")
	_tick(1.0, PLAYER)
	assert_gt(_enemies.total_hits, hits_before, "解除後恢復攻擊")
	assert_gt(_enemies.positions[1].distance_to(stunned_at), 0.5, "解除後恢復移動")


func test_cc_resistance_and_immunity() -> void:
	_enemies.spawn(BOSS, Vector2(-10.0, 10.0))
	_enemies.spawn(TANK, Vector2(-10.0, -10.0))
	_statuses.apply_freeze(0, BOSS, 2.0)
	_statuses.apply_slow(0, BOSS, 0.5, 2.0)
	_statuses.apply_stun(1, TANK, 2.0)
	assert_eq(_statuses.freeze_remaining[0], 0.0, "抗性 1 免疫凍結")
	assert_eq(_statuses.slow_remaining[0], 0.0, "抗性 1 免疫緩速")
	assert_eq(_statuses.flags[0], 0, "沒有任何旗標")
	assert_almost_eq(_statuses.stun_remaining[1], 1.0, EPSILON, "抗性 0.5 時間減半")
	var before: Vector2 = _enemies.positions[0]
	_statuses.apply_knockback(0, BOSS, Vector2.RIGHT, 3.0)
	_tick(0.5)
	assert_true(_enemies.positions[0].x <= before.x + 0.5, "免疫擊退")


func test_knockback_step_cap_keeps_total_distance() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_statuses.apply_knockback(0, GRUNT, Vector2.LEFT, 2.0)
	# 速度 2 ÷ 0.2 = 10 單位／秒；長幀（1 秒）一步也最多 0.5 格，剩下的下一步繼續推。
	assert_almost_eq(_statuses.consume_knock(0, 1.0).length(), 0.5, EPSILON, "每步位移有上限")
	assert_almost_eq(_statuses.consume_knock(0, 0.02).length(), 0.2, EPSILON, "短幀：10 × 0.02")
	assert_almost_eq(_statuses.knock_remaining[0], 1.3, EPSILON, "剩下的距離")
	var total: float = 0.0
	for k: int in 10:
		total += _statuses.consume_knock(0, 1.0).length()
	assert_almost_eq(total, 1.3, EPSILON, "總距離不因長幀而減少")


func test_knockback_moves_enemy() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_tick(DELTA)
	# 先暈眩，排除怪物自己走路的位移。
	_statuses.apply_stun(0, GRUNT, 2.0)
	var start: Vector2 = _enemies.positions[0]
	_statuses.apply_knockback(0, GRUNT, Vector2.LEFT, 2.0)
	_tick(0.5)
	assert_almost_eq(start.x - _enemies.positions[0].x, 2.0, 0.01, "被推開 2 單位")
	assert_almost_eq(_enemies.positions[0].y, start.y, 0.01, "只往擊退方向")
	assert_eq(_statuses.flags[0] & EnemyStatuses.FLAG_KNOCKBACK, 0, "擊退結束")


func test_knockback_respects_wall_and_map_edge() -> void:
	_enemies.spawn(GRUNT, Vector2(3.0, 0.0))
	_enemies.spawn(GRUNT, Vector2(19.0, -15.0))
	_tick(0.05, Vector2(-10.0, 0.0))
	_statuses.apply_knockback(0, GRUNT, Vector2.RIGHT, 6.0)
	_statuses.apply_knockback(1, GRUNT, Vector2.RIGHT, 6.0)
	for k: int in 10:
		_enemies.step(0.1, Vector2(-10.0, 0.0), PLAYER_RADIUS)
		_statuses.tick(0.1, _enemies, _log)
		assert_false(_map.overlaps_circle(_enemies.positions[0], 0.5 - 0.02), "被擊退也不會穿進牆")
	assert_true(_enemies.positions[0].x < 4.0, "停在牆的左側（x = %.2f）" % _enemies.positions[0].x)
	assert_true(_enemies.positions[1].x <= 20.0 - 0.5 + EPSILON, "不會被推出地圖")


func test_vulnerability_multiplies_damage() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.grid.rebuild(_enemies.positions, _enemies.count)
	_statuses.apply_vulnerable(0, 0.25, 2.0)
	_log.strike(_enemies, 0, 20.0, "sw_basic")
	assert_almost_eq(_log.amounts[0], 25.0, EPSILON, "易傷 25%：20 → 25")
	assert_almost_eq(_enemies.hp[0], 75.0, EPSILON, "實際扣 25")
	_tick(2.5)
	_log.clear()
	_log.strike(_enemies, 0, 20.0, "sw_basic")
	assert_almost_eq(_log.amounts[0], 20.0, EPSILON, "易傷結束")


# ---- 搬移與重用 ----


func test_status_follows_enemy_through_removal_and_slot_is_clean() -> void:
	_enemies.spawn(GRUNT, Vector2(-10.0, 10.0))
	_enemies.spawn(GRUNT, Vector2(-10.0, -10.0))
	_statuses.apply_freeze(1, GRUNT, 5.0)
	_statuses.apply_dot(1, EnemyStatuses.Dot.BURN, 3.0, 5.0, "burner")
	_enemies.damage(0, 1000.0)
	_enemies.step(DELTA, FAR, PLAYER_RADIUS)
	assert_eq(_enemies.count, 1, "第一隻死亡移除")
	assert_eq(_enemies.positions[0], Vector2(-10.0, -10.0), "第二隻搬到索引 0")
	assert_gt(_statuses.freeze_remaining[0], 4.0, "凍結跟著搬過來")
	assert_eq(_statuses.dot_source[EnemyStatuses.Dot.BURN], "burner", "燃燒跟著搬過來")
	assert_eq(_statuses.dot_stacks[EnemyStatuses.Dot.BURN], 1, "層數跟著搬過來")
	_enemies.spawn(GRUNT, Vector2(10.0, 10.0))
	assert_eq(_statuses.flags[1], 0, "重用的格位沒有殘留狀態")
	assert_eq(_statuses.freeze_remaining[1], 0.0, "凍結歸零")
	assert_eq(_statuses.speed_factor(1), 1.0, "速度倍率正常")
	assert_eq(_statuses.dot_stacks[1 * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN], 0, "層數歸零")
