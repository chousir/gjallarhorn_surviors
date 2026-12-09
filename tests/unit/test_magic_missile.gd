extends "res://tests/fixtures/baseline_test.gd"
## 魔力彈（D-09 修訂）：基礎 1 發、數量卡每張 +1；全部鎖定同一個目標，以「玩家 → 目標」為中線
## 扇形散開（相鄰 24°、總張角最多 90°），發射後追蹤；目標先死的不再轉向。
## 前半用 BasicAttack + EnemyManager 直接測幾何；後半用實際資料（Battle）測整個流程。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const GRUNT: int = 0
const RUNNER: int = 1
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_grunt",
		"max_hp": 1000000.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0
	},
	{
		"id": "mob_test_runner",
		"max_hp": 1000000.0,
		"move_speed": 3.8,
		"radius": 0.35,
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
## 和 data/skills/mage/mg_basic.json 相同的散射與追蹤設定（傷害、間隔另訂，方便算）。
const MISSILE: Dictionary = {
	"id": "mg_basic",
	"kind": "projectile",
	"interval": 1.0,
	"scaling": "matk",
	"multiplier": 1.0,
	"range": 14.0,
	"projectile_speed": 18.0,
	"projectile_radius": 0.25,
	"projectile_count": 1,
	"spread_deg": 24.0,
	"max_spread_deg": 90.0,
	"homing": true,
	"straight_fraction": 0.4,
	"turn_rate_deg": 60.0,
	"homing_gain": 1.5,
}
const PLAYER: Vector2 = Vector2.ZERO
const PLAYER_RADIUS: float = 0.45
const DELTA: float = 1.0 / 60.0
const EPSILON: float = 0.0001
const ANGLE_EPSILON: float = 0.001
const MAGE: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"default_weapon": "staff",
	"default_shield": false,
	"base_hp": 60.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_matk": 40.0},
	"basic_attack": "mg_basic",
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)

var _map: ArenaMap
var _enemies: EnemyManager
var _projectiles: ProjectileManager
var _log: HitLog
var _calculator: DamageCalculator


func before_each() -> void:
	super()
	_map = ArenaMap.from_layout(OPEN_MAP)
	_enemies = EnemyManager.new(_map, MONSTERS, ENEMY_CONFIG)
	_projectiles = ProjectileManager.new(_map, {"capacity": 20, "lifetime_slack": 1.15})
	_log = HitLog.new()
	var stats: CharacterStats = (
		CharacterStats
		. new(
			{"attack_type": "ranged"},
			{},
			{
				"combat_stats": {"crit_damage_base": 1.5},
				"attribute_formulas": GameData.get_balance_section("attribute_formulas"),
			}
		)
	)
	GearFixture.equip(stats, {GearFixture.KEY: {"equipment_matk": 7.0}})
	var run: RunState = RunState.new(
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
	_calculator = DamageCalculator.new(stats, run, Rng.new(1))


func _attack(extra_shots: int = 0, overrides: Dictionary = {}) -> BasicAttack:
	var config: Dictionary = MISSILE.duplicate()
	config.merge(overrides, true)
	var attack: BasicAttack = BasicAttack.new(config)
	for k: int in extra_shots:
		attack.add_affix(SkillInstance.AFFIX_PROJECTILES, 1.0)
	return attack


func _spawn(type_index: int, at: Vector2) -> int:
	var index: int = _enemies.spawn(type_index, at)
	_enemies.grid.rebuild(_enemies.positions, _enemies.count)
	return index


func _fire(attack: BasicAttack) -> bool:
	return attack.step(DELTA, PLAYER, PLAYER_RADIUS, _calculator, _enemies, _projectiles, _log)


## 每顆投射物的飛行方向偏離 center 的角度（度），由小到大。
func _angles_deg(center: Vector2) -> PackedFloat32Array:
	var angles: Array[float] = []
	for k: int in _projectiles.count:
		angles.append(rad_to_deg(center.angle_to(_projectiles.velocities[k])))
	angles.sort()
	return PackedFloat32Array(angles)


## 只推進投射物（怪不動），直到全部消失或超過 seconds；每一步先呼叫 before_step（可以用來移動目標）。
func _fly(seconds: float, before_step: Callable = Callable()) -> void:
	for k: int in roundi(seconds / DELTA):
		if before_step.is_valid():
			before_step.call()
			_enemies.grid.rebuild(_enemies.positions, _enemies.count)
		_projectiles.step(DELTA, _enemies, _log)
		if _projectiles.count == 0:
			return


## 第 k 顆投射物的飛行方向和「朝向目標」差幾弧度。
func _aim_error(k: int, target: int) -> float:
	var toward: Vector2 = _enemies.positions[target] - _projectiles.positions[k]
	return absf(_projectiles.velocities[k].angle_to(toward))


func _hits_on(index: int) -> int:
	var total: int = 0
	for k: int in _log.size():
		if _log.indices[k] == index:
			total += 1
	return total


# ---- 發射 ----


func test_base_is_one_shot_along_the_center_line() -> void:
	var attack: BasicAttack = _attack()
	var target: int = _spawn(GRUNT, Vector2(0.0, 6.0))
	assert_eq(attack.count(), 1, "基礎 1 發")
	assert_true(_fire(attack), "出手")
	assert_eq(_projectiles.count, 1, "一顆")
	assert_almost_eq(
		_projectiles.velocities[0], Vector2(0.0, 18.0), Vector2(EPSILON, EPSILON), "沿中線"
	)
	assert_eq(_projectiles.homing_uids[0], _enemies.uids[target], "追蹤目標")
	assert_almost_eq(_projectiles.turn_rates[0], deg_to_rad(60.0), EPSILON, "沿中線的轉向速率 = 下限")
	assert_eq(_projectiles.homing_delays[0], 0.0, "沿中線的一發射出就追蹤")


## 數量 +1：兩發都鎖定同一隻（旁邊有別的怪也一樣），初始方向是中線 ±12°。
func test_two_shots_fan_out_at_the_same_target() -> void:
	var attack: BasicAttack = _attack(1)
	var target: int = _spawn(GRUNT, Vector2(6.0, 0.0))
	_spawn(GRUNT, Vector2(6.5, 2.0))
	_spawn(GRUNT, Vector2(0.0, -8.0))
	assert_eq(attack.count(), 2, "兩發")
	_fire(attack)
	assert_eq(_projectiles.count, 2, "發射兩顆")
	var angles: PackedFloat32Array = _angles_deg(Vector2.RIGHT)
	assert_almost_eq(angles[0], -12.0, ANGLE_EPSILON, "一發偏 −12°")
	assert_almost_eq(angles[1], 12.0, ANGLE_EPSILON, "一發偏 +12°")
	for k: int in 2:
		assert_eq(_projectiles.homing_uids[k], _enemies.uids[target], "第 %d 發鎖定最近的那一隻" % k)
		assert_almost_eq(
			_projectiles.positions[k],
			Vector2(PLAYER_RADIUS, 0.0),
			Vector2(EPSILON, EPSILON),
			"同一個發射點"
		)


## 相鄰 24°：3 發 = −24／0／24，4 發 = ±12、±36（共 72°）；5 發原本 96° 超過上限，等比縮成 90°。
func test_spread_spacing_and_cap() -> void:
	var expected: Dictionary[int, PackedFloat32Array] = {
		3: PackedFloat32Array([-24.0, 0.0, 24.0]),
		4: PackedFloat32Array([-36.0, -12.0, 12.0, 36.0]),
		5: PackedFloat32Array([-45.0, -22.5, 0.0, 22.5, 45.0]),
		6: PackedFloat32Array([-45.0, -27.0, -9.0, 9.0, 27.0, 45.0]),
	}
	for amount: int in expected:
		before_each()
		var attack: BasicAttack = _attack(0, {"projectile_count": amount})
		_spawn(GRUNT, Vector2(0.0, -7.0))
		_fire(attack)
		var angles: PackedFloat32Array = _angles_deg(Vector2.UP)
		assert_eq(angles.size(), amount, "%d 發" % amount)
		for k: int in amount:
			assert_almost_eq(
				angles[k], expected[amount][k], ANGLE_EPSILON, "%d 發的第 %d 發" % [amount, k]
			)


## 偏離中線的先直飛「距離 × 40%」才開始轉向；沿中線的一發射出就追蹤。每發都帶著轉向速率的下限與係數。
func test_off_center_shots_fly_straight_first() -> void:
	var attack: BasicAttack = _attack(3)
	assert_eq(attack.shot_delay(0.0, 9.0), 0.0, "沿中線的不必等")
	var wide: float = deg_to_rad(36.0)
	assert_almost_eq(attack.shot_delay(wide, 9.0), 0.4 * 9.0 / 18.0, EPSILON, "直飛 3.6 單位 = 0.2 秒")
	assert_almost_eq(attack.shot_delay(-wide, 9.0), 0.2, EPSILON, "左右對稱")
	var target: int = _spawn(GRUNT, Vector2(9.45, 0.0))
	_fire(attack)
	for k: int in 4:
		assert_almost_eq(_projectiles.homing_delays[k], 0.2, EPSILON, "第 %d 發先直飛 0.2 秒" % k)
		assert_almost_eq(_projectiles.turn_rates[k], deg_to_rad(60.0), EPSILON, "轉向速率的下限")
		assert_almost_eq(_projectiles.homing_gains[k], 1.5, EPSILON, "隨距離加快的係數")
	var before: PackedVector2Array = _projectiles.velocities.slice(0, 4)
	# 0.2 秒 = 12 步：前 11 步完全不轉。
	for tick: int in 11:
		_projectiles.step(DELTA, _enemies, _log)
	assert_eq(_projectiles.velocities.slice(0, 4), before, "直飛期間方向不變")
	var errors: PackedFloat32Array = []
	for k: int in 4:
		errors.append(_aim_error(k, target))
	for tick: int in 6:
		_projectiles.step(DELTA, _enemies, _log)
	for k: int in 4:
		assert_lt(_aim_error(k, target), errors[k] - 0.05, "第 %d 發開始轉向目標" % k)


## 追蹤的轉向速率 = max(下限, 係數 × 速度 ÷ 離目標的距離)：越接近轉得越快；係數 0 = 固定速率。
func test_homing_turn_rate_grows_as_it_closes_in() -> void:
	var target: int = _spawn(GRUNT, Vector2(0.0, 30.0))
	var uid: int = _enemies.uids[target]
	var slow: float = deg_to_rad(30.0)
	# 三顆都朝 +X 飛、目標在 +Y 方向（要轉 90°）：固定速率、離目標 6、離目標 3。
	var origins: PackedVector2Array = [Vector2(0.0, 24.0), Vector2(0.0, 24.0), Vector2(0.0, 27.0)]
	var gains: PackedFloat32Array = [0.0, 1.5, 1.5]
	for k: int in 3:
		_projectiles.fire(origins[k], Vector2.RIGHT, 18.0, 0.25, 1.0, 14.0, "test")
		_projectiles.set_last_homing(uid, slow, 0.0, gains[k])
	_projectiles.step(DELTA, _enemies, _log)
	var turned: PackedFloat32Array = []
	for k: int in 3:
		turned.append(Vector2.RIGHT.angle_to(_projectiles.velocities[k]))
	assert_almost_eq(turned[0], slow * DELTA, EPSILON, "係數 0：固定速率")
	assert_almost_eq(turned[1], 1.5 * 18.0 / 6.0 * DELTA, EPSILON, "離目標 6：1.5 × 18 ÷ 6 弧度／秒")
	assert_almost_eq(turned[2], 1.5 * 18.0 / 3.0 * DELTA, EPSILON, "離目標 3：快一倍")


# ---- 飛行 ----


## 4 發打同一隻（小隻、半徑 0.35），從貼身到射程邊緣的各種距離都全部命中：
## 沒有一發繞著目標打轉、也沒有一發飛過頭。
func test_all_shots_reach_the_target_at_any_distance() -> void:
	for distance: float in [1.0, 1.6, 2.2, 3.0, 4.0, 5.5, 8.0, 11.0, 13.8]:
		before_each()
		var attack: BasicAttack = _attack(3)
		var target: int = _spawn(RUNNER, Vector2(distance, 0.0).rotated(0.7))
		_fire(attack)
		assert_eq(_projectiles.count, 4, "距離 %.1f：發射 4 顆" % distance)
		_fly(2.0)
		assert_eq(_hits_on(target), 4, "距離 %.1f：4 發全部命中" % distance)
		assert_eq(_projectiles.count, 0, "距離 %.1f：沒有還在飛的" % distance)


## 目標橫向移動（每秒 3.8）時仍然全部命中：追蹤有效。
func test_shots_track_a_moving_target() -> void:
	for start: float in [4.0, 9.0]:
		before_each()
		var attack: BasicAttack = _attack(3)
		var target: int = _spawn(RUNNER, Vector2(start, -1.5))
		_fire(attack)
		var move: Callable = func() -> void: _enemies.positions[target] += Vector2(0.0, 3.8 * DELTA)
		_fly(2.0, move)
		assert_eq(_hits_on(target), 4, "起點距離 %.0f：橫向移動的目標被 4 發全部追上" % start)


## 散開後收攏：兩發飛到一半時彼此分開（看得出扇形），最後都打在目標上。
func test_two_shots_spread_then_converge() -> void:
	var attack: BasicAttack = _attack(1)
	var target: int = _spawn(GRUNT, Vector2(10.0, 0.0))
	_fire(attack)
	var widest: float = 0.0
	for k: int in roundi(1.0 / DELTA):
		_projectiles.step(DELTA, _enemies, _log)
		if _projectiles.count == 2:
			widest = maxf(widest, absf(_projectiles.positions[0].y - _projectiles.positions[1].y))
	assert_gt(widest, 1.5, "飛行途中兩發最遠相隔 %.2f（看得出散開）" % widest)
	assert_eq(_hits_on(target), 2, "兩發都命中")


# ---- 實際資料（Battle） ----


func _battle() -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		MAGE,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(6),
		GameData.skills
	)
	GearFixture.equip(battle.stats, MAGE)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	return battle


func _dummy(battle: Battle, at: Vector2) -> int:
	var brute: int = battle.enemies.type_index_of("mob_test_brute")
	var index: int = battle.enemies.spawn(brute, at)
	battle.enemies.statuses.apply_stun(index, brute, 999.0)
	return index


func test_data_matches_the_design() -> void:
	var battle: Battle = _battle()
	var attack: BasicAttack = battle.attack
	assert_eq(attack.count(), 1, "基礎 1 發")
	assert_almost_eq(attack.multiplier, 1.6, EPSILON, "倍率 1.6")
	assert_true(attack.homing, "會追蹤")
	assert_almost_eq(rad_to_deg(attack.spread), 24.0, ANGLE_EPSILON, "相鄰 24°")
	assert_almost_eq(rad_to_deg(attack.max_spread), 90.0, ANGLE_EPSILON, "總張角最多 90°")
	# 三張數量卡：4 發，全部打在同一隻上（旁邊的不受傷）。
	for k: int in 3:
		attack.add_affix(SkillInstance.AFFIX_PROJECTILES, 1.0)
	var target: int = _dummy(battle, Vector2(7.0, 0.0))
	var aside: int = _dummy(battle, Vector2(7.0, 5.5))
	var full_hp: float = battle.enemies.hp[aside]
	# 4 發共 64 × 2.95（同一輪打同一隻，第 2 發起 65%，M-51.3），超過慢而硬的 HP：先把目標的 HP 加高，不讓牠中途死掉。
	battle.enemies.hp[target] = 10000.0
	battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(battle.projectiles.count, 4, "4 發")
	attack.cooldown = 999.0
	for k: int in roundi(1.2 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	# HP 是 float32：10000 附近相鄰兩個值差 2^-10（0.00098）。
	assert_almost_eq(
		10000.0 - battle.enemies.hp[target], 40.0 * 1.6 * 2.95, 0.01, "4 發都打在目標上（同目標衰減）"
	)
	assert_eq(battle.enemies.hp[aside], full_hp, "旁邊的怪沒被打")


## 目標在飛行中死亡：還在飛的那幾發不再轉向（方向不變）、不會改追別的怪，直線飛完射程。
func test_shots_fly_straight_after_the_target_dies() -> void:
	var battle: Battle = _battle()
	battle.attack.add_affix(SkillInstance.AFFIX_PROJECTILES, 1.0)
	var target: int = _dummy(battle, Vector2(9.0, 0.0))
	# 另一隻比目標遠（不會先被當成目標），也不在兩發的直線上。
	var other: int = _dummy(battle, Vector2(4.0, 10.0))
	var other_uid: int = battle.enemies.uids[other]
	battle.step(DELTA, ViewFrame.from_rect(VIEW))
	battle.attack.cooldown = 999.0
	assert_eq(battle.projectiles.count, 2, "兩發在飛")
	var directions: PackedVector2Array = battle.projectiles.velocities.slice(0, 2)
	battle.enemies.damage(target, 1.0e9)
	# 目標在兩發還在直飛時死亡。過了直飛的那一段（9 × 40% ÷ 18 = 0.19 秒）之後也沒有轉向。
	for tick: int in 24:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(battle.projectiles.count, 2, "目標死了，兩發還在飛")
	for k: int in 2:
		assert_eq(battle.projectiles.homing_uids[k], 0, "第 %d 發不再追蹤" % k)
		assert_eq(battle.projectiles.velocities[k], directions[k], "第 %d 發的方向沒有變" % k)
	for tick: int in roundi(1.2 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(battle.projectiles.count, 0, "飛完射程後消失")
	var survivor: int = battle.enemies.index_of_uid(other_uid)
	assert_eq(
		battle.enemies.hp[survivor],
		battle.enemies.type_max_hp[battle.enemies.types[survivor]],
		"沒有改打別的怪"
	)
	assert_eq(float(battle.run.damage_by_source.get("mg_basic", 0.0)), 0.0, "魔力彈沒有造成傷害")
