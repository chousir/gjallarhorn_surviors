extends "res://tests/fixtures/boss_test.gd"
## 頭目的階段門檻（SX-40；03-formulas.md 第 29 節）：一下打不穿下一段的門檻、溢出的作廢，
## 換階段演出中的傷害全部作廢（數字灰色），最後一段沒有下限；不會補血、不會卡在門檻上。

const TRANSITION: float = 1.5
const HUGE: float = 1.0e6


func _phased_boss(hp_below: float = 0.5) -> BossController:
	_battle.boss_ai = {"phase_transition": TRANSITION}
	var phase: Dictionary = {"hp_below": hp_below, "skills": [_slam_self(2.0)], "tempo": 0.85}
	return _boss([_slam_self(2.0)], Vector2(6.0, 0.0), {"phases": [phase]})


func _hit(boss: BossController, amount: float, damage_type: int = HitLog.TYPE_PHYSICAL) -> int:
	var hits: HitLog = _battle.hits
	hits.strike(
		_battle.enemies, boss.index_in(_battle.enemies), amount, "sw_basic", false, damage_type
	)
	return hits.size() - 1


func test_one_hit_stops_at_the_threshold() -> void:
	var boss: BossController = _phased_boss()
	var enemies: EnemyManager = _battle.enemies
	var index: int = boss.index_in(enemies)
	var threshold: float = boss.max_hp * 0.5
	var hit: int = _hit(boss, HUGE)
	assert_almost_eq(enemies.hp[index], threshold, threshold * 1.0e-6, "停在 50% 的門檻上")
	assert_almost_eq(_battle.hits.dealt[hit], boss.max_hp * 0.5, 1.0, "只打進去到門檻的部分")
	assert_almost_eq(_battle.hits.voided[hit], HUGE - boss.max_hp * 0.5, 1.0, "溢出的作廢")
	assert_eq(_battle.hits.killed[hit], 0, "沒有打死")
	assert_false(_battle.hits.fully_voided(hit), "有打進去一部分：不是整下作廢")
	var second: int = _hit(boss, 100.0)
	assert_true(_battle.hits.fully_voided(second), "停在門檻上、還沒換段：整下作廢")
	assert_almost_eq(_battle.hits.dealt[second], 0.0, EPSILON, "沒有打進去")
	assert_almost_eq(enemies.hp[index], threshold, threshold * 1.0e-6, "HP 不變")


## 03-formulas.md 第 29 節的向量：HP 1,000、門檻 0.5、打 800 → 打進去 500、作廢 300；再打 100 → 整下作廢。
func test_formula_vector() -> void:
	var enemies: EnemyManager = _battle.enemies
	enemies.type_max_hp[enemies.type_index_of(BODY)] = 1000.0
	var boss: BossController = _phased_boss()
	assert_eq(boss.max_hp, 1000.0, "HP 1,000")
	var first: int = _hit(boss, 800.0)
	assert_almost_eq(_battle.hits.landed(first), 500.0, EPSILON, "打進去 500")
	assert_almost_eq(_battle.hits.voided[first], 300.0, EPSILON, "作廢 300")
	assert_almost_eq(enemies.hp[boss.index_in(enemies)], 500.0, EPSILON, "HP 500")
	var second: int = _hit(boss, 100.0)
	assert_true(_battle.hits.fully_voided(second), "再打 100：整下作廢")
	assert_eq(_battle.hits.number_kind(second), DamageNumberManager.KIND_VOIDED, "灰色數字")
	assert_almost_eq(_battle.hits.shown_value(second), 100.0, EPSILON, "照原數值顯示")


func test_transition_voids_everything_then_last_phase_has_no_floor() -> void:
	var boss: BossController = _phased_boss()
	var enemies: EnemyManager = _battle.enemies
	_hit(boss, HUGE)
	_run(DELTA * 2.0)
	assert_eq(boss.phase, 1, "停在門檻上就換段")
	assert_true(boss.is_transitioning(), "換階段演出")
	var index: int = boss.index_in(enemies)
	var hp_before: float = enemies.hp[index]
	var hit: int = _hit(boss, 50.0)
	assert_true(_battle.hits.fully_voided(hit), "演出中整下作廢")
	assert_eq(enemies.hp[index], hp_before, "演出中不扣血")
	var dot: int = _hit(boss, 30.0, HitLog.TYPE_DOT)
	assert_true(_battle.hits.fully_voided(dot), "持續傷害也作廢")
	_run(TRANSITION + DELTA * 3.0)
	assert_false(boss.is_transitioning(), "演出結束")
	assert_false(enemies.hp_floors.has(boss.uid), "最後一段：拿掉下限")
	var last: int = _hit(boss, HUGE)
	assert_eq(_battle.hits.killed[last], 1, "最後一段一下打死")


func test_three_phases_walk_through_in_order() -> void:
	_battle.boss_ai = {"phase_transition": TRANSITION}
	var phases: Array = [
		{"hp_below": 0.7, "skills": [_slam_self(2.0)]},
		{"hp_below": 0.3, "skills": [_slam_self(2.0)]},
	]
	var boss: BossController = _boss([_slam_self(2.0)], Vector2(6.0, 0.0), {"phases": phases})
	var enemies: EnemyManager = _battle.enemies
	var floors: PackedFloat32Array = []
	var died: bool = false
	for k: int in roundi(30.0 / DELTA):
		var index: int = boss.index_in(enemies)
		if index == EnemyManager.NONE:
			died = true
			break
		if not floors.has(enemies.hp[index]):
			floors.append(enemies.hp[index])
		_hit(boss, HUGE)
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_true(died, "每一步都打 100 萬：經過兩次換段後打死")
	assert_eq(boss.phase, 2, "兩段都進過")
	assert_almost_eq(floors[1], boss.max_hp * 0.7, 1.0, "第一次停在 70%")
	assert_almost_eq(floors[2], boss.max_hp * 0.3, 1.0, "第二次停在 30%")


func test_odd_hp_does_not_stick_on_the_threshold() -> void:
	# max_hp × hp_below 不能用 32 位元浮點數精確表示時，夾在門檻上的 HP 會比門檻多一點點，仍要換段。
	_battle.boss_ai = {"phase_transition": TRANSITION}
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of(BODY)
	enemies.type_max_hp[type] = 12345.678
	var phase: Dictionary = {"hp_below": 0.37, "skills": [_slam_self(2.0)]}
	var boss: BossController = _boss([_slam_self(2.0)], Vector2(6.0, 0.0), {"phases": [phase]})
	for k: int in 3:
		_hit(boss, 1234.5)
	for k: int in 10:
		_hit(boss, 777.7)
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(boss.phase, 1, "換段")


func test_never_raises_hp() -> void:
	var boss: BossController = _phased_boss()
	var enemies: EnemyManager = _battle.enemies
	var index: int = boss.index_in(enemies)
	enemies.hp[index] = boss.max_hp * 0.2
	var hit: int = _hit(boss, 10.0)
	assert_almost_eq(enemies.hp[index], boss.max_hp * 0.2, 0.01, "HP 已經在門檻下：不補回門檻")
	assert_true(_battle.hits.fully_voided(hit), "還沒換段：作廢")


func test_numbers_and_damage_records() -> void:
	var boss: BossController = _phased_boss()
	var numbers: DamageNumberManager = _battle.damage_numbers
	var half: float = boss.max_hp * 0.5
	_hit(boss, half + 400.0)
	_hit(boss, 250.0)
	_battle._resolve_hits()
	var kinds: Array = []
	var values: Array = []
	for slot: int in numbers.capacity:
		if numbers.is_active(slot):
			kinds.append(numbers.kinds[slot])
			values.append(roundi(numbers.values[slot]))
	assert_eq(
		kinds,
		[DamageNumberManager.KIND_NORMAL, DamageNumberManager.KIND_VOIDED],
		"打進去一部分：一般數字；整下作廢：灰色"
	)
	assert_eq(values, [roundi(half), 250], "一般數字只算打進去的；灰色照原數值")
	assert_almost_eq(
		float(_battle.run.damage_by_source.get("sw_basic", 0.0)), half, 1.0, "技能累計傷害不算作廢的"
	)


func test_calamity_still_clears_the_run() -> void:
	_battle.boss_ai = {"phase_transition": TRANSITION}
	var enemies: EnemyManager = _battle.enemies
	var monster_id: String = "boss_frostmane"
	var index: int = enemies.spawn(enemies.type_index_of(monster_id), Vector2(6.0, 0.0))
	var boss: BossController = BossController.new(
		enemies, index, GameData.get_monster(monster_id), true
	)
	_battle.director.bosses.append(boss)
	assert_gt(boss.threshold_hp(), 0.0, "霜鬃有第二階段")
	for k: int in roundi(20.0 / DELTA):
		if _battle.run.cleared:
			break
		if boss.index_in(enemies) != EnemyManager.NONE:
			_hit(boss, HUGE)
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(boss.phase, 1, "經過換段")
	assert_true(_battle.run.cleared, "打倒災主：通關")
