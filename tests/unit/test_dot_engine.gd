extends "res://tests/fixtures/baseline_test.gd"
## 持續傷害引擎 I（03-formulas.md 第 9.1 節，M-37）在戰鬥中：4 系的狀態倍率與時間（statuses.dots）、
## 疊層與跳傷、跳速吃急速、基準是未爆擊的直擊、品質的狀態時間有套到持續傷害、天賦的 multiplier 加在表上、
## 凍傷的緩速。規則本身（不經過技能）在 test_enemy_statuses。

const MAGE: String = "mage"
const EPSILON: float = 0.0001
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const BRUTE: String = "mob_test_brute"
const BURN: int = EnemyStatuses.Dot.BURN

var _battle: Battle


func before_each() -> void:
	super()
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(MAGE),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	_battle.spawner.enabled = false


func _dummy(position: Vector2) -> int:
	var index: int = _battle.enemies.spawn(_battle.enemies.type_index_of(BRUTE), position)
	_battle.enemies.hp[index] = 1.0e9
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


func _slot(index: int, kind: int) -> int:
	return index * EnemyStatuses.DOT_KINDS + kind


func test_table_from_data() -> void:
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var ratios: Array[float] = []
	var durations: Array[float] = []
	for kind: int in EnemyStatuses.DOT_KINDS:
		ratios.append(statuses.dot_ratio(kind))
		durations.append(statuses.dot_duration(kind))
	assert_eq(EnemyStatuses.DOT_IDS[EnemyStatuses.Dot.FROSTBITE], "frostbite")
	for k: int in ratios.size():
		assert_almost_eq(ratios[k], [0.18, 0.18, 0.16, 0.1][k], EPSILON, "倍率 %d" % k)
		assert_almost_eq(durations[k], [3.0, 3.0, 4.0, 3.0][k], EPSILON, "時間 %d" % k)
	assert_eq(statuses.max_stacks, 10, "最多 10 層")


## 火矢（燃燒，沒有自己的倍率）：單層跳傷 = 未爆擊傷害 × 0.18；時間 3 秒；一下 1 層。
func test_skill_burn_uses_table() -> void:
	var bolt: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	_battle.skills.apply_statuses(_battle, bolt, enemy, 100.0)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var bonus: float = 1.0 + _battle.stats.bonus(StatIds.DOT_BONUS)
	assert_almost_eq(statuses.dot_damage[_slot(enemy, BURN)], 18.0 * bonus, EPSILON, "× 0.18")
	assert_almost_eq(statuses.dot_remaining[_slot(enemy, BURN)], 3.0, EPSILON, "3 秒")
	assert_eq(statuses.dot_stacks[_slot(enemy, BURN)], 1)
	_battle.skills.apply_statuses(_battle, bolt, enemy, 50.0)
	assert_eq(statuses.dot_stacks[_slot(enemy, BURN)], 2, "較低的一下只疊層")
	assert_almost_eq(statuses.dot_damage[_slot(enemy, BURN)], 18.0 * bonus, EPSILON, "基準不變")
	assert_almost_eq(
		statuses.dot_tick_damage(enemy, BURN), 18.0 * bonus * 1.2, EPSILON, "2 層 × 1.2"
	)


## 天賦的 multiplier（M4，例如引燃 +0.1／級）加在表的倍率上，不是取代它。
func test_talent_multiplier_adds_to_table() -> void:
	var tree: TalentTree = TalentTree.from_game_data(MAGE)
	var loadout: TalentLoadout = TalentLoadout.build(
		tree, {"tal_mg_kindle": 1}, _battle.stats.weapon_class, _battle.stats.has_shield
	)
	_battle.apply_talents(loadout, GameData.passives, tree.low_hp_threshold)
	var bolt: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	_battle.skills.apply_statuses(_battle, bolt, enemy, 100.0)
	var bonus: float = 1.0 + _battle.stats.bonus(StatIds.DOT_BONUS)
	assert_almost_eq(
		_battle.enemies.statuses.dot_damage[_slot(enemy, BURN)],
		100.0 * (0.18 + 0.1) * bonus,
		EPSILON,
		"0.18 + 0.1"
	)


## 品質的狀態時間（quality_stat: duration）套到持續傷害（原本沒有套）。
func test_quality_duration_applies_to_dot() -> void:
	var data: Dictionary = GameData.get_skill("mg_fire_bolt").duplicate(true)
	data["quality_stat"] = SkillInstance.QUALITY_DURATION
	var bolt: SkillInstance = SkillInstance.new(data, null)
	bolt.quality_bonus = 0.2
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	_battle.skills.apply_statuses(_battle, bolt, enemy, 100.0)
	assert_almost_eq(
		_battle.enemies.statuses.dot_remaining[_slot(enemy, BURN)], 3.0 * 1.2, EPSILON, "3 × 1.2"
	)


## 持續傷害的基準是未爆擊的直擊：同一個技能，爆擊與沒爆擊的一下給的單層跳傷相同。
func test_dot_base_ignores_crit() -> void:
	var bolt: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	var calm: int = _dummy(Vector2(3.0, 0.0))
	var crit: int = _dummy(Vector2(-3.0, 0.0))
	var calculator: DamageCalculator = _battle.calculator
	for pair: Array in [[calm, -9.0], [crit, 1.0]]:
		var first: int = _battle.hits.size()
		var amount: float = calculator.roll(bolt.scaling(), bolt.multiplier(), float(pair[1]))
		_battle.hits.strike(
			_battle.enemies,
			int(pair[0]),
			amount,
			bolt.id,
			calculator.last_crit,
			calculator.last_type,
			bolt.element,
			calculator.last_crit_multiplier
		)
		_battle.skills.apply_on_hit(_battle, first)
	assert_eq(_battle.hits.crits[1], 1, "第二下爆擊")
	assert_gt(_battle.hits.base_amounts[1], _battle.hits.base_amounts[0] * 1.4, "爆擊的直擊比較高")
	assert_almost_eq(_battle.hits.plain_amounts[1], _battle.hits.plain_amounts[0], 0.01)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	assert_almost_eq(
		statuses.dot_damage[_slot(crit, BURN)], statuses.dot_damage[_slot(calm, BURN)], 0.01
	)


## 每一筆命中的陣列長度一致（直擊、地圖危險、持續傷害）。
func test_hit_log_arrays_stay_aligned() -> void:
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	var hits: HitLog = _battle.hits
	hits.strike(_battle.enemies, enemy, 10.0, "a", true, HitLog.TYPE_MAGIC, 0, 2.0)
	hits.strike_flat(_battle.enemies, enemy, 5.0, "hazard")
	hits.strike(_battle.enemies, enemy, 3.0, "a", false, HitLog.TYPE_DOT)
	assert_almost_eq(hits.plain_amounts[0], 5.0, EPSILON, "10 ÷ 2")
	for array: Variant in [
		hits.positions,
		hits.indices,
		hits.amounts,
		hits.dealt,
		hits.voided,
		hits.base_amounts,
		hits.plain_amounts,
		hits.killed,
		hits.types,
		hits.sources,
		hits.crits,
		hits.damage_types,
		hits.splash,
		hits.affinities,
	]:
		assert_eq(array.size(), 3)
	hits.clear()
	assert_eq(hits.plain_amounts.size(), 0, "clear 也清掉")


## 跳速吃玩家的急速（Battle 每一步設定）。
func test_tick_interval_follows_haste() -> void:
	_battle.step(1.0 / 60.0, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var expected: float = Formulas.dot_tick_interval(0.5, _battle.stats.haste(), 0.5, 0.2)
	assert_almost_eq(statuses.tick_interval, expected, EPSILON)
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.HASTE, 500.0, "test"))
	_battle.step(1.0 / 60.0, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_almost_eq(statuses.tick_interval, 0.2, EPSILON, "下限 0.2 秒")
