extends GutTest
## 神祇：馬格尼（霸體 → 護盾）與穆斯貝爾之子（環形火牆）。做法同 test_gods：掛點直接呼叫
## 驗證精確數值，再各跑一段有對照組的實際戰鬥確認接線。分檔是因為 gdlint 限制一個檔 20 個公開方法。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const POWER: float = 40.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const SWORDSMAN: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"default_weapon": "one_hand_sword",
	"default_shield": false,
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0},
	"basic_attack": "sw_basic",
}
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

var _battle: Battle
var _brute: int = 0
var _grunt: int = 0


func _setup(class_data: Dictionary) -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		class_data,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(9),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, class_data)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_battle.affix_table = GameData.affixes
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods
	_brute = _battle.enemies.type_index_of("mob_test_brute")
	_grunt = _battle.enemies.type_index_of("mob_test_grunt")


func _silence_basic() -> void:
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = 999.0


## 學技能並掛上它的神祇（refine 層精煉）。
func _with_god(skill_id: String, refine: int = 0) -> SkillInstance:
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
	var god_id: String = str(GameData.get_skill(skill_id).get("god", ""))
	assert_true(_battle.add_god(god_id), "取得 %s" % god_id)
	_battle.god.refine = refine
	_battle.god.on_attach(_battle)
	return skill


## 不會走動、HP 很多的假人。
func _dummy(at: Vector2, type_index: int = -1) -> int:
	var kind: int = _brute if type_index < 0 else type_index
	var index: int = _battle.enemies.spawn(kind, at)
	_battle.enemies.statuses.apply_stun(index, kind, 999.0)
	_battle.enemies.hp[index] = 100000.0
	# 範圍查詢用的空間格只在 EnemyManager.step 裡重建；手動呼叫神祇前先重建，新生成的怪才查得到。
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


func _damage_of(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


## 馬格尼：霸體生效期間，實際扣掉的 HP × 50%（每層 +5%）轉為護盾，上限最大 HP × 30%；護盾先吸收之後的
## 傷害；霸體結束時消失。
func test_magni_endure_turns_damage_into_shield() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var endure: SkillInstance = _with_god("sw_endure")
	var run: RunState = _battle.run
	_battle.god.on_player_damaged(_battle, 20.0)
	assert_almost_eq(run.shield, 0.0, EPSILON, "霸體沒有生效時不轉護盾")
	endure.effect_remaining = 6.0
	_battle.god.on_player_damaged(_battle, 20.0)
	assert_almost_eq(run.shield, 10.0, EPSILON, "受到 20 → 護盾 10（50%）")
	assert_almost_eq(run.absorb(4.0), 0.0, EPSILON, "護盾先吸收：4 點完全吸收")
	assert_almost_eq(run.shield, 6.0, EPSILON, "護盾剩 6")
	assert_almost_eq(run.absorb(10.0), 4.0, EPSILON, "護盾不夠：剩下 4 點扣 HP")
	assert_almost_eq(run.shield, 0.0, EPSILON, "護盾用完")
	_battle.god.on_player_damaged(_battle, 500.0)
	assert_almost_eq(run.shield, run.max_hp * 0.3, EPSILON, "上限 = 最大 HP × 30%")
	run.shield = 0.0
	_battle.god.refine = 10
	_battle.god.on_player_damaged(_battle, 10.0)
	assert_almost_eq(run.shield, 10.0, EPSILON, "精煉 10：100% 轉為護盾")
	_battle.god.step(_battle, DELTA)
	assert_almost_eq(run.shield, 10.0, EPSILON, "霸體還在：護盾留著")
	endure.effect_remaining = 0.0
	_battle.god.step(_battle, DELTA)
	assert_almost_eq(run.shield, 0.0, EPSILON, "霸體結束：護盾消失")


## 實際戰鬥：四隻會出手的怪圍著打，有馬格尼時扣的 HP 比較少；霸體結束後護盾歸零。
func test_magni_shield_in_battle() -> void:
	var lost: Array[float] = []
	for with_god: bool in [false, true]:
		_setup(SWORDSMAN)
		_silence_basic()
		_battle.player_damage_enabled = true
		var endure: SkillInstance = null
		if with_god:
			endure = _with_god("sw_endure")
		else:
			endure = _battle.learn_skill(GameData.get_skill("sw_endure"))
		for k: int in 4:
			var walker: int = _battle.enemies.spawn(_grunt, Vector2.from_angle(TAU * k / 4.0) * 1.5)
			_battle.enemies.hp[walker] = 100000.0
		while endure.cast_count == 0:
			_run(DELTA)
		_run(5.0)
		lost.append(_battle.run.max_hp - _battle.run.hp)
		if with_god:
			var god: GodShield = _battle.god as GodShield
			assert_gt(god.granted, 0.0, "實戰中有傷害轉為護盾")
			assert_lte(_battle.run.shield, _battle.run.max_hp * 0.3 + EPSILON, "不超過上限")
			while BuffBehavior.is_active(endure):
				_run(DELTA)
			_run(DELTA)
			assert_almost_eq(_battle.run.shield, 0.0, EPSILON, "霸體結束後護盾歸零")
	assert_gt(lost[0], 0.0, "對照組有受傷（%.1f）" % lost[0])
	assert_lt(lost[1], lost[0], "有馬格尼時扣的 HP 比較少（%.1f < %.1f）" % [lost[1], lost[0]])


## 穆斯貝爾之子：火牆改為以玩家為中心、半徑 3（每層 +0.1）的一圈（8 段相接的直線火牆），傷害 × 100%（每層 +8%）。
func test_muspel_fire_wall_rings_the_player() -> void:
	_setup(MAGE)
	_silence_basic()
	var wall: SkillInstance = _with_god("mg_fire_wall")
	var god: GodRingWall = _battle.god as GodRingWall
	var walls: WallManager = _battle.walls
	var center: Vector2 = _battle.motor.position
	god.place(_battle, wall)
	assert_eq(walls.count(), 8, "八段")
	for k: int in 8:
		var middle: Vector2 = (walls.starts[k] + walls.ends[k]) * 0.5
		assert_almost_eq(middle.distance_to(center), 3.0, EPSILON, "第 %d 段的中點在半徑 3 上" % k)
		assert_almost_eq(
			walls.starts[k].distance_to(walls.ends[(k + 1) % 8]), 0.0, EPSILON, "第 %d 段和下一段相接" % k
		)
	# 碰到圈的假人：每一下 = MATK × 0.5。
	var index: int = _dummy(center + Vector2(3.0, 0.0))
	walls.step(_battle, DELTA)
	var struck: int = 0
	for k: int in _battle.hits.size():
		if _battle.hits.indices[k] == index:
			struck += 1
			assert_almost_eq(_battle.hits.amounts[k], POWER * 0.5, EPSILON, "每一下 MATK × 0.5")
	assert_gt(struck, 0, "圈上的怪被燒到")
	walls.clear()
	god.refine = 5
	assert_almost_eq(god.ring_radius(wall), 3.5, EPSILON, "精煉 5：半徑 3.5")
	assert_almost_eq(wall.multiplier(), 0.5 * 1.4, EPSILON, "精煉 5：傷害 × 1.4")
	wall.add_affix(SkillInstance.AFFIX_AREA, 0.2)
	assert_almost_eq(god.ring_radius(wall), 3.5 * 1.2, EPSILON, "範圍詞條放大半徑")


## 實際戰鬥：圈外走過來的怪被擋在圈外（沒有神祇的對照組走到玩家身邊）。
func test_muspel_ring_keeps_walkers_out() -> void:
	var nearest: Array[float] = []
	for with_god: bool in [false, true]:
		_setup(MAGE)
		_silence_basic()
		var wall: SkillInstance = null
		if with_god:
			wall = _with_god("mg_fire_wall")
		else:
			wall = _battle.learn_skill(GameData.get_skill("mg_fire_wall"))
		var walkers: PackedInt32Array = []
		for k: int in 6:
			var at: Vector2 = Vector2.from_angle(TAU * (k + 0.5) / 6.0) * 7.0
			var walker: int = _battle.enemies.spawn(_grunt, at)
			_battle.enemies.hp[walker] = 100000.0
			walkers.append(walker)
		while wall.cast_count == 0:
			_run(DELTA)
		_run(4.0)
		var closest: float = INF
		for walker: int in walkers:
			closest = minf(closest, _battle.enemies.positions[walker].length())
		nearest.append(closest)
		if with_god:
			assert_eq((_battle.god as GodRingWall).rings, 1, "築了一圈")
			assert_eq(_battle.walls.count(), 8, "八段都還在")
			assert_gt(_battle.walls.total_pushes, 0, "有怪被推回去")
			assert_gt(_damage_of("mg_fire_wall"), 0.0, "圈上的怪被燒到")
	assert_lt(nearest[0], 2.0, "對照組：怪走到玩家身邊（%.2f）" % nearest[0])
	assert_gt(nearest[1], 2.0, "有穆斯貝爾之子：怪被擋在圈外（%.2f）" % nearest[1])
