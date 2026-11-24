extends GutTest
## game/run/run_state.gd：本局等級、經驗、升級加成（S1.5-01）、受傷與死亡。

const RUN_LEVEL: Dictionary = {
	"xp_base": 5.0,
	"xp_linear": 4.0,
	"xp_quadratic": 0.6,
	"damage_per_level": 0.03,
	"hp_per_level": 0.005,
	"heal_ratio": 0.3
}
const EPSILON: float = 0.0001


func test_starts_at_level_one_with_full_hp() -> void:
	var run: RunState = RunState.new(100.0, RUN_LEVEL)
	assert_eq(run.level, 1, "本局從 Lv.1 開始（S1.1-01）")
	assert_eq(run.xp, 0.0, "經驗 0")
	assert_almost_eq(run.xp_to_next, 9.6, EPSILON, "升到 Lv.2 需要 9.6")
	assert_eq(run.max_hp, 100.0, "最大 HP 為職業基礎值")
	assert_eq(run.hp, 100.0, "滿血")
	assert_almost_eq(run.damage_multiplier(), 1.0, EPSILON, "傷害倍率 1")
	assert_true(run.is_alive(), "活著")


func test_level_up_applies_bonuses_and_heals() -> void:
	var run: RunState = RunState.new(100.0, RUN_LEVEL)
	run.take_hit(50.0)
	assert_eq(run.add_xp(9.6), 1, "剛好升一級")
	assert_eq(run.level, 2, "Lv.2")
	assert_almost_eq(run.xp, 0.0, EPSILON, "經驗歸零")
	assert_almost_eq(run.max_hp, 100.5, EPSILON, "最大 HP +0.5%")
	assert_almost_eq(run.hp, 50.0 + 100.5 * 0.3, EPSILON, "回復升級後最大 HP 的 30%")
	assert_almost_eq(run.damage_multiplier(), 1.03, EPSILON, "傷害 +3%")
	assert_almost_eq(run.xp_to_next, 15.4, EPSILON, "升到 Lv.3 需要 15.4")


func test_heal_does_not_exceed_max_hp() -> void:
	var run: RunState = RunState.new(100.0, RUN_LEVEL)
	run.take_hit(10.0)
	run.add_xp(9.6)
	assert_almost_eq(run.hp, run.max_hp, EPSILON, "回復不超過最大 HP")


func test_multiple_level_ups_keep_leftover_xp() -> void:
	var run: RunState = RunState.new(60.0, RUN_LEVEL)
	# 9.6 + 15.4 + 22.4 = 47.4，多 2.6。
	assert_eq(run.add_xp(50.0), 3, "一次升三級")
	assert_eq(run.level, 4, "Lv.4")
	assert_almost_eq(run.xp, 2.6, EPSILON, "多出來的經驗留到下一級")
	assert_almost_eq(run.xp_to_next, 30.6, EPSILON, "升到 Lv.5 需要 30.6")


func test_bonuses_do_not_compound() -> void:
	var run: RunState = RunState.new(100.0, RUN_LEVEL)
	while run.level < 30:
		run.add_xp(run.xp_to_next)
	assert_almost_eq(run.damage_multiplier(), 1.87, EPSILON, "Lv.30 傷害倍率 1.87（S1.5-02）")
	assert_almost_eq(run.max_hp, 114.5, EPSILON, "Lv.30 最大 HP 為基礎的 1.145 倍")


func test_damage_and_death() -> void:
	var run: RunState = RunState.new(60.0, RUN_LEVEL)
	assert_almost_eq(run.take_hit(25.0), 25.0, EPSILON, "扣 25（階段 1 不減免）")
	assert_almost_eq(run.hp, 35.0, EPSILON, "剩 35")
	assert_almost_eq(run.take_hit(100.0), 35.0, EPSILON, "最多扣到 0")
	assert_eq(run.hp, 0.0, "HP 0")
	assert_false(run.is_alive(), "死亡")
	assert_eq(run.take_hit(5.0), 0.0, "死亡後不再受傷")
	assert_eq(run.add_xp(100.0), 0, "死亡後不再升級")
	run.advance(1.0)
	assert_eq(run.elapsed, 0.0, "死亡後計時停止")


func test_advance_and_record_damage() -> void:
	var run: RunState = RunState.new(100.0, RUN_LEVEL)
	run.advance(0.5)
	run.advance(0.25)
	assert_almost_eq(run.elapsed, 0.75, EPSILON, "累計時間")
	run.record_damage("sw_basic", 12.0)
	run.record_damage("sw_basic", 8.0)
	run.record_damage("mg_basic", 5.0)
	assert_almost_eq(run.damage_by_source["sw_basic"], 20.0, EPSILON, "依來源累計")
	assert_almost_eq(run.damage_by_source["mg_basic"], 5.0, EPSILON, "另一個來源")
