extends GutTest
## game/combat/basic_attack.gd 與 hit_log.gd：自動索敵、冷卻、近戰扇形、發射投射物、命中紀錄。

const GRUNT: int = 0
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_grunt",
		"max_hp": 20.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0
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
	"kind": "melee_arc",
	"interval": 1.0,
	"scaling": "atk",
	"multiplier": 1.0,
	"range": 3.0,
	"arc_deg": 90.0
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
	var stats: CharacterStats = CharacterStats.new(
		{"attack_type": "melee", "starter_weapon": {"equipment_atk": 10.0, "equipment_matk": 7.0}},
		{},
		{"combat_stats": {"crit_damage_base": 1.5}}
	)
	_run = RunState.new(100.0, {"xp_base": 5.0, "xp_linear": 4.0, "xp_quadratic": 0.6})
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
	assert_eq(attack.kind, BasicAttack.KIND_MELEE_ARC, "種類")
	assert_almost_eq(attack.half_arc, deg_to_rad(45.0), EPSILON, "半角")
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


func test_melee_hits_everything_in_the_arc_only() -> void:
	var attack: BasicAttack = BasicAttack.new(MELEE)
	# 目標在右方（最近）；扇形 90 度朝右。玩家半徑 0.45 + 怪物半徑 0.5 = 0.95 以內算貼身。
	_spawn(
		[
			Vector2(0.85, 0.0),  # 0：目標（最近）
			Vector2(2.5, 1.5),  # 1：右下約 31 度，在扇形內
			Vector2(2.0, -2.0),  # 2：右上 45 度，邊界上
			Vector2(-2.0, 0.0),  # 3：正後方，不在扇形內
			Vector2(0.0, 2.5),  # 4：正下方 90 度，不在扇形內
			Vector2(3.6, 0.0),  # 5：射程外（身體邊緣 3.1）
			Vector2(-0.9, 0.0),  # 6：貼在玩家身上（背後也打得到）
		]
	)
	_step(attack, 0.1)
	var struck: PackedInt32Array = attack.targets_in_arc(PLAYER, PLAYER_RADIUS, _enemies)
	struck.sort()
	assert_eq(struck, PackedInt32Array([0, 1, 2, 6]), "扇形內、與貼身的怪")
	assert_eq(_log.size(), 4, "一刀打中四隻")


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
