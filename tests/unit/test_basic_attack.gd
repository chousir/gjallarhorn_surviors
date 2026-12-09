extends "res://tests/fixtures/baseline_test.gd"
## game/combat/basic_attack.gd 與 hit_log.gd：自動索敵、冷卻、近戰扇形、發射投射物、命中紀錄。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const GRUNT: int = 0
const ELITE: int = 1
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_grunt",
		"max_hp": 20.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0
	},
	{
		"id": "mob_test_elite",
		"max_hp": 200.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0,
		"rank": "elite"
	},
]
const ENEMY_CONFIG: Dictionary = {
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
const MELEE: Dictionary = {
	"id": "sw_basic",
	"kind": "melee_single",
	"interval": 1.0,
	"scaling": "atk",
	"multiplier": 1.0,
	"range": 3.0
}
const RANGED: Dictionary = {
	"id": "mg_basic",
	"kind": "projectile",
	"interval": 0.5,
	"scaling": "matk",
	"multiplier": 1.0,
	"range": 10.0,
	"projectile_speed": 20.0,
	"projectile_radius": 0.25,
}
const PLAYER: Vector2 = Vector2.ZERO
const PLAYER_RADIUS: float = 0.45
const EPSILON: float = 0.0001
const VEC_EPSILON: Vector2 = Vector2(0.0001, 0.0001)

var _map: ArenaMap
var _enemies: EnemyManager
var _projectiles: ProjectileManager
var _log: HitLog
var _run: RunState
var _calculator: DamageCalculator


func before_each() -> void:
	super()
	_map = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)
	_enemies = EnemyManager.new(_map, MONSTERS, ENEMY_CONFIG)
	_projectiles = ProjectileManager.new(_map, {"capacity": 10, "lifetime_slack": 1.0})
	_log = HitLog.new()
	# ATK 10、MATK 7、素質全 0（沒有爆擊）：每一下的傷害 = 10 或 7 × 本局等級倍率。
	var stats: CharacterStats = (
		CharacterStats
		. new(
			{"attack_type": "melee"},
			{},
			{
				"combat_stats": {"crit_damage_base": 1.5},
				"attribute_formulas": GameData.get_balance_section("attribute_formulas"),
			}
		)
	)
	GearFixture.equip(stats, {GearFixture.KEY: {"equipment_atk": 10.0, "equipment_matk": 7.0}})
	_run = RunState.new(
		100.0,
		{
			"xp_base": 5.0,
			"xp_linear": 4.0,
			"xp_quadratic": 0.6,
			"damage_per_level": 0.03,
			"hp_per_level": 0.005,
			"heal_ratio": 0.3
		}
	)
	_calculator = DamageCalculator.new(stats, _run, Rng.new(1))


## 生成幾隻怪並重建空間雜湊格（正式流程中由 EnemyManager.step 重建）。
func _spawn(points: Array[Vector2]) -> void:
	for point: Vector2 in points:
		_enemies.spawn(GRUNT, point)
	_enemies.grid.rebuild(_enemies.positions, _enemies.count)


func _step(attack: BasicAttack, delta: float) -> bool:
	return attack.step(delta, PLAYER, PLAYER_RADIUS, _calculator, _enemies, _projectiles, _log)


func test_reads_config() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	assert_eq(attack.id, "sw_basic", "ID")
	assert_eq(attack.kind, BasicAttack.KIND_MELEE_SINGLE, "種類")
	assert_true(attack.is_melee(), "近戰")
	assert_eq(attack.target_count(), 1, "一次打一個目標")
	assert_almost_eq(attack.reach, 3.0, EPSILON, "射程")


func test_does_not_attack_without_target_in_range() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(8.0, 0.0)])
	for k: int in 10:
		assert_false(_step(attack, 0.25), "射程外的怪不會觸發攻擊")
	assert_eq(attack.attack_count, 0, "沒有出手")
	assert_eq(attack.cooldown, 0.0, "冷卻停在就緒，不累積")
	assert_eq(_log.size(), 0, "沒有命中")


func test_attacks_immediately_when_target_enters_range_then_waits_interval() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(2.0, 0.0)])
	assert_true(_step(attack, 0.1), "射程內有怪就立刻出手")
	assert_eq(_log.size(), 1, "打中一隻")
	assert_almost_eq(_log.amounts[0], 10.0, EPSILON, "固定傷害")
	assert_eq(_log.sources[0], "sw_basic", "來源是普攻的技能 ID")
	assert_almost_eq(attack.aim, Vector2.RIGHT, VEC_EPSILON, "朝向目標")
	assert_false(_step(attack, 0.5), "間隔未到")
	assert_false(_step(attack, 0.4), "間隔未到")
	assert_true(_step(attack, 0.1), "間隔 1 秒後再次出手")
	assert_eq(attack.attack_count, 2, "共出手兩次")


func test_damage_uses_multiplier() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(2.0, 0.0)])
	_run.level = 10
	_step(attack, 0.1)
	assert_almost_eq(_log.amounts[0], 12.7, EPSILON, "傷害乘上本局等級倍率")


func test_targets_nearest_enemy() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(2.5, 0.0), Vector2(0.0, -1.5), Vector2(-2.8, 0.0)])
	assert_eq(attack.nearest_target(PLAYER, _enemies), 1, "最近的是正上方那隻")
	_step(attack, 0.1)
	assert_almost_eq(attack.aim, Vector2(0.0, -1.0), VEC_EPSILON, "朝最近的怪揮")


## D-09：揮砍只打一隻，即使旁邊、背後貼著別的怪（扇形是技能「橫掃」，見 test_sw_skills）。
func test_melee_hits_only_one_target() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(0.85, 0.0), Vector2(2.0, 1.2), Vector2(-0.9, 0.0), Vector2(0.0, 1.0)])
	assert_true(_step(attack, 0.1), "出手")
	assert_eq(_log.size(), 1, "一刀只打中一隻")
	assert_eq(_log.indices[0], 0, "打最近的那隻")
	assert_eq(attack.last_targets, PackedVector2Array([Vector2(0.85, 0.0)]), "記下目標位置（畫光束用）")


## 索敵優先（S1.4-09）：射程內有菁英時打菁英，即使一般怪比較近。
func test_melee_prefers_elite() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(1.0, 0.0)])
	_enemies.spawn(ELITE, Vector2(0.0, 2.5))
	_enemies.grid.rebuild(_enemies.positions, _enemies.count)
	_step(attack, 0.1)
	assert_eq(_log.size(), 1, "只打一隻")
	assert_eq(_log.indices[0], 1, "打菁英")
	assert_almost_eq(attack.aim, Vector2(0.0, 1.0), VEC_EPSILON, "朝菁英揮")


## 數量詞條：每張多打一個不同的目標，依優先順序（S1.5-04 單體標籤）。
func test_melee_count_affix_hits_more_distinct_targets() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_spawn([Vector2(1.0, 0.0), Vector2(0.0, 1.5), Vector2(-2.0, 0.0), Vector2(0.0, -2.5)])
	attack.add_affix(SkillInstance.AFFIX_TARGETS, 1.0)
	attack.add_affix(SkillInstance.AFFIX_TARGETS, 1.0)
	assert_eq(attack.target_count(), 3, "兩張數量卡：一次打三個")
	assert_eq(attack.count(), 3, "tooltip 的數量")
	assert_eq(attack.level, 3, "等級 +2")
	_step(attack, 0.1)
	var struck: PackedInt32Array = _log.indices.duplicate()
	struck.sort()
	assert_eq(struck, PackedInt32Array([0, 1, 2]), "最近的三隻，各一下、不重複")
	_log.clear()
	_enemies.clear()
	_spawn([Vector2(1.0, 0.0)])
	_step(attack, 1.0)
	assert_eq(_log.size(), 1, "目標不夠時只打得到的那幾隻，不會重複打同一隻")


func test_projectile_attack_fires_toward_target() -> void:
	var attack: BasicAttack = BasicAttack.new(RANGED)
	_spawn([Vector2(0.0, 6.0)])
	assert_true(_step(attack, 0.1), "出手")
	assert_eq(_projectiles.count, 1, "發射一顆投射物")
	assert_almost_eq(_projectiles.velocities[0], Vector2(0.0, 20.0), VEC_EPSILON, "朝目標飛")
	assert_almost_eq(
		_projectiles.positions[0], Vector2(0.0, PLAYER_RADIUS), VEC_EPSILON, "從玩家身體邊緣出發"
	)
	assert_almost_eq(_projectiles.damages[0], 7.0, EPSILON, "傷害")
	assert_eq(_projectiles.sources[0], "mg_basic", "來源")
	assert_eq(_log.size(), 0, "還沒有命中")


func test_hit_log_records_kill_with_position_and_type() -> void:
	_spawn([Vector2(1.0, 2.0)])
	assert_true(_log.strike(_enemies, 0, 5.0, "sw_basic"), "第一下")
	assert_true(_log.strike(_enemies, 0, 50.0, "sw_basic"), "第二下打死")
	assert_false(_log.strike(_enemies, 0, 5.0, "sw_basic"), "已經死了不再記錄")
	assert_eq(_log.size(), 2, "兩筆")
	assert_eq(_log.killed[0], 0, "第一下沒打死")
	assert_eq(_log.killed[1], 1, "第二下打死")
	assert_eq(_log.positions[1], Vector2(1.0, 2.0), "記下死亡位置")
	assert_eq(_log.types[1], GRUNT, "記下種類")
	_log.clear()
	assert_eq(_log.size(), 0, "清空")


## 普攻的二重詠唱（M-05）：每次出手擲一次，成功就免費再打一次（第二次不再擲、不算出手次數）。
func test_double_cast_attacks_twice() -> void:
	_calculator.stats.block.add_modifier(Modifier.flat(StatIds.DOUBLE_CAST_BONUS, 1.0, "test"))
	_spawn([Vector2(1.5, 0.0)])
	_enemies.hp[0] = 1.0e6
	var attack: BasicAttack = BasicAttack.new(MELEE)
	assert_true(_step(attack, 0.0), "出手")
	assert_eq(_log.size(), 2, "打兩下")
	assert_eq(attack.attack_count, 1, "出手次數只算一次")
	assert_eq(attack.double_cast_count, 1)
	_log.clear()
	_step(attack, 1.0)
	assert_eq(_log.size(), 2, "每次冷卻正好兩下（第二下不再擲）")
	assert_eq(attack.double_cast_count, 2)


## 二重詠唱率 0 時不擲骰（不動戰鬥亂數）、也不多打。
func test_no_double_cast_at_zero_rate() -> void:
	_spawn([Vector2(1.5, 0.0)])
	_enemies.hp[0] = 1.0e6
	var attack: BasicAttack = BasicAttack.new(MELEE)
	_step(attack, 0.0)
	assert_eq(_log.size(), 1)
	assert_eq(attack.double_cast_count, 0)


## 魔力彈（M-51.3）：同一輪的多發打到同一隻怪，第 2 發起 65%；4 發合計 2.95 倍。
func test_volley_falloff_on_same_target() -> void:
	_spawn([Vector2(4.0, 0.0)])
	_enemies.hp[0] = 1.0e6
	var config: Dictionary = RANGED.duplicate()
	config["projectile_count"] = 4
	config["spread_deg"] = 0.0
	config["same_target_falloff"] = 0.65
	var attack: BasicAttack = BasicAttack.new(config)
	_step(attack, 0.0)
	assert_eq(_projectiles.volley_count(), 1, "開了一輪")
	for k: int in 30:
		_projectiles.step(1.0 / 30.0, _enemies, _log)
	assert_eq(_log.size(), 4, "四發都打到")
	var total: float = 0.0
	for k: int in _log.size():
		total += _log.amounts[k]
	assert_almost_eq(total, 7.0 * 2.95, EPSILON, "1 + 3 × 0.65")
	assert_eq(_projectiles.volley_count(), 0, "打完的輪刪掉")


## 二重詠唱的第二輪是新的一輪：第一發不衰減。
func test_double_cast_volley_is_separate() -> void:
	_calculator.stats.block.add_modifier(Modifier.flat(StatIds.DOUBLE_CAST_BONUS, 1.0, "test"))
	_spawn([Vector2(4.0, 0.0)])
	_enemies.hp[0] = 1.0e6
	var config: Dictionary = RANGED.duplicate()
	config["projectile_count"] = 2
	config["spread_deg"] = 0.0
	config["same_target_falloff"] = 0.65
	var attack: BasicAttack = BasicAttack.new(config)
	_step(attack, 0.0)
	assert_eq(_projectiles.volley_count(), 2, "兩輪")
	for k: int in 30:
		_projectiles.step(1.0 / 30.0, _enemies, _log)
	var full: int = 0
	for k: int in _log.size():
		if absf(_log.amounts[k] - 7.0) < EPSILON:
			full += 1
	assert_eq(_log.size(), 4)
	assert_eq(full, 2, "每輪第一發 100%")
