extends GutTest
## 防禦與素質（03-formulas.md 第 1、7、9、10 節，SX-25、SX-26）：承傷取整、計入迴避的平均承傷、
## 迴避上限、吸血每秒額度（HealBudget）、素質有效點數（EffectiveAttributes）。
## 用明確參數測，不依賴資料的值（新舊規則都測：取整與不取整、迴避 50% 與 75%、吸血有無額度、素質遞減與 linear）。

const TOLERANCE: float = 0.0001
const DEF_80: Dictionary = {"type": "ratio", "constant": 80.0}
const SOFT_CAP: Dictionary = {"type": "soft_cap", "threshold": 50.0, "cap": 150.0}
const MAGE_CLASS: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
}


## respones 第十節的承傷錨點：Hit 80、Armor 4、DR 10%、DEF 20（常數 80 → 20%）→ 54.72 → 四捨五入 55。
func test_damage_taken_anchor() -> void:
	var def_pct: float = Curves.apply(DEF_80, 20.0)
	assert_almost_eq(def_pct, 0.2, TOLERANCE, "DEF 20 → 20%")
	var exact: float = Formulas.damage_taken(80.0, 4.0, 0.1, def_pct, 0.6, 1.0)
	assert_almost_eq(exact, 54.72, TOLERANCE, "不取整（none，預設）：76 × 0.9 × 0.8")
	var rounded: float = Formulas.damage_taken(
		80.0, 4.0, 0.1, def_pct, 0.6, 1.0, StatCaps.ROUNDING_ROUND
	)
	assert_eq(rounded, 55.0, "round：55")
	assert_almost_eq(
		Formulas.average_damage_taken(rounded, 0.05), 52.25, TOLERANCE, "迴避 5% → 平均 52.25"
	)


func test_rounding_half_up_and_minimum() -> void:
	var round_mode: String = StatCaps.ROUNDING_ROUND
	assert_eq(Formulas.damage_taken(3.5, 0.0, 0.0, 0.0, 0.6, 1.0, round_mode), 4.0, "0.5 進位")
	assert_eq(Formulas.damage_taken(2.49, 0.0, 0.0, 0.0, 0.6, 1.0, round_mode), 2.0, "2.49 → 2")
	assert_eq(Formulas.damage_taken(0.4, 0.0, 0.0, 0.0, 0.6, 1.0, round_mode), 1.0, "取整後最低 1")
	assert_eq(Formulas.damage_taken(5.0, 10.0, 0.0, 0.0, 0.6, 1.0, round_mode), 1.0, "護甲比傷害高：1")
	assert_almost_eq(
		Formulas.damage_taken(3.5, 0.0, 0.0, 0.0, 0.6, 1.0, StatCaps.ROUNDING_NONE),
		3.5,
		TOLERANCE,
		"none：不取整"
	)


func test_average_damage_clamps_evasion() -> void:
	assert_almost_eq(Formulas.average_damage_taken(40.0, 0.0), 40.0, TOLERANCE, "迴避 0")
	assert_almost_eq(Formulas.average_damage_taken(40.0, 0.5), 20.0, TOLERANCE, "迴避 50%")
	assert_almost_eq(Formulas.average_damage_taken(40.0, 1.5), 0.0, TOLERANCE, "迴避夾到 100%")
	assert_almost_eq(Formulas.average_damage_taken(40.0, -0.2), 40.0, TOLERANCE, "負的迴避夾到 0")


## 迴避、爆擊、二重詠唱由 caps 夾上界（換成 50% 的上限）；承傷的取整方式由 caps 讀。
func test_caps_clamp_evasion_and_read_rounding() -> void:
	var balance: Dictionary = _balance({"evasion": 0.5, "damage_rounding": "round"}, {})
	var stats: CharacterStats = CharacterStats.new(MAGE_CLASS, {"agi": 99, "luk": 99}, balance)
	stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, 0.4, "test"))
	assert_almost_eq(stats.evasion_rate(), 0.5, TOLERANCE, "AGI 99、LUK 99、+40% → 夾到 50%")
	assert_eq(stats.damage_rounding, StatCaps.ROUNDING_ROUND, "取整方式")
	var old: CharacterStats = CharacterStats.new(MAGE_CLASS, {}, _balance({"evasion": 0.75}, {}))
	assert_eq(old.damage_rounding, StatCaps.ROUNDING_NONE, "沒有寫取整方式：none（舊行為）")


# ==== 吸血每秒額度 ====


func test_heal_budget_zero_is_unlimited() -> void:
	var budget: HealBudget = HealBudget.new(0.0)
	assert_false(budget.is_limited(), "0 = 不限")
	assert_eq(budget.allowance(500.0, 100.0), 500.0, "照原量")
	budget.spend(500.0)
	budget.refill(1.0, 100.0)
	assert_eq(budget.allowance(500.0, 100.0), 500.0, "扣了也一樣")


func test_heal_budget_caps_within_a_second() -> void:
	var budget: HealBudget = HealBudget.new(0.03)
	assert_almost_eq(budget.allowance(100.0, 1000.0), 30.0, TOLERANCE, "一開始是滿的：最大 HP 3%")
	budget.spend(30.0)
	assert_almost_eq(budget.allowance(100.0, 1000.0), 0.0, TOLERANCE, "同一瞬間用完")
	budget.refill(0.5, 1000.0)
	assert_almost_eq(budget.allowance(100.0, 1000.0), 15.0, TOLERANCE, "半秒回補 1.5%")
	budget.spend(10.0)
	assert_almost_eq(budget.allowance(100.0, 1000.0), 5.0, TOLERANCE, "只扣實際回復的 10")
	budget.refill(10.0, 1000.0)
	assert_almost_eq(budget.allowance(100.0, 1000.0), 30.0, TOLERANCE, "回補不超過容量")
	budget.refill(0.0, 2000.0)
	budget.refill(1.0, 2000.0)
	assert_almost_eq(budget.allowance(100.0, 2000.0), 60.0, TOLERANCE, "最大 HP 變高：容量跟著變")


## 持續吸血一秒（每 1/60 秒申請一次）：一秒內最多回「容量 + 一秒的回補」= 6%，之後每秒 3%。
func test_heal_budget_sustained_rate() -> void:
	var run: RunState = RunState.new(1000.0, {})
	run.lifesteal_budget = HealBudget.new(0.03)
	run.hp = 1.0
	var healed: float = 0.0
	for k: int in 60:
		run.advance(1.0 / 60.0)
		healed += run.heal_lifesteal(1000.0)
	assert_almost_eq(healed, 60.0, 1.0, "第一秒：滿的 30 + 回補 30")
	healed = 0.0
	for k: int in 120:
		run.advance(1.0 / 60.0)
		healed += run.heal_lifesteal(1000.0)
	assert_almost_eq(healed, 60.0, 0.5, "之後兩秒：每秒 30")


func test_lifesteal_at_full_hp_keeps_budget() -> void:
	var run: RunState = RunState.new(1000.0, {})
	run.lifesteal_budget = HealBudget.new(0.03)
	assert_eq(run.heal_lifesteal(50.0), 0.0, "HP 滿的：回 0")
	run.hp = 900.0
	assert_almost_eq(run.heal_lifesteal(50.0), 30.0, TOLERANCE, "額度沒有被滿血時的吸血用掉")
	assert_almost_eq(run.heal(50.0), 50.0, TOLERANCE, "其他回復不受額度限制")


# ==== 素質有效點數 ====


func test_effective_points_by_source() -> void:
	var block: StatBlock = _attribute_block(60.0, 20.0)
	assert_eq(EffectiveAttributes.allocated_of(block, StatIds.STR), 60.0, "配點")
	assert_eq(EffectiveAttributes.value(block, StatIds.STR, {}), 80.0, "沒有曲線：總值")
	assert_eq(EffectiveAttributes.value(block, StatIds.STR, {"type": "linear"}), 80.0, "linear：總值")
	var total: Dictionary = SOFT_CAP.merged({"source": "total"})
	assert_almost_eq(
		EffectiveAttributes.value(block, StatIds.STR, total),
		Curves.soft_cap(80.0, 50.0, 150.0),
		TOLERANCE,
		"total：曲線(60 + 20)"
	)
	var allocated: Dictionary = SOFT_CAP.merged({"source": "allocated"})
	assert_almost_eq(
		EffectiveAttributes.value(block, StatIds.STR, allocated),
		Curves.soft_cap(60.0, 50.0, 150.0) + 20.0,
		TOLERANCE,
		"allocated：曲線(60) + 20"
	)
	assert_gt(
		EffectiveAttributes.value(block, StatIds.STR, allocated),
		EffectiveAttributes.value(block, StatIds.STR, total),
		"加成不遞減時比較高"
	)


## 連續性（測試參數門檻 50、上限 150）：門檻前每點 +1，門檻後每點的增量嚴格遞減。
func test_effective_points_marginal_gain() -> void:
	var gains: Array[float] = []
	for points: float in [49.0, 50.0, 51.0, 100.0]:
		var block: StatBlock = _attribute_block(points, 0.0)
		var lower: StatBlock = _attribute_block(points - 1.0, 0.0)
		gains.append(
			(
				EffectiveAttributes.value(block, StatIds.STR, SOFT_CAP)
				- EffectiveAttributes.value(lower, StatIds.STR, SOFT_CAP)
			)
		)
	assert_almost_eq(gains[0], 1.0, TOLERANCE, "48 → 49：+1")
	assert_almost_eq(gains[1], 1.0, TOLERANCE, "49 → 50：+1（門檻處）")
	assert_lt(gains[2], 1.0, "50 → 51：小於 1")
	assert_gt(gains[2], 0.98, "門檻處斜率連續（沒有跳一階）")
	assert_lt(gains[3], gains[2], "99 → 100 比 50 → 51 少")
	assert_gt(gains[3], 0.0, "仍然遞增")


## 角色數值算式讀有效點數；attribute() 仍是素質總值。
func test_formulas_use_effective_points() -> void:
	var curve: Dictionary = {"type": "soft_cap", "threshold": 10.0, "cap": 30.0, "source": "total"}
	var stats: CharacterStats = CharacterStats.new(MAGE_CLASS, {"int": 20}, _balance({}, curve))
	var effective: float = Curves.soft_cap(20.0, 10.0, 30.0)
	assert_eq(stats.attribute(StatIds.INT), 20.0, "attribute() 是總值")
	assert_almost_eq(stats.matk(), 3.0 * effective, TOLERANCE, "MATK = 3 × 有效 INT")
	var linear: CharacterStats = CharacterStats.new(MAGE_CLASS, {"int": 20}, _balance({}, {}))
	assert_almost_eq(linear.matk(), 60.0, TOLERANCE, "linear：3 × 20")


## 現行資料的素質換算算式，加上指定的 caps 與素質曲線（其他區段照現行資料）。
func _balance(caps: Dictionary, attribute_curve: Dictionary) -> Dictionary:
	var balance: Dictionary = {
		"attribute_formulas": GameData.get_balance_section("attribute_formulas").duplicate(true),
		"combat_stats": {"crit_damage_base": 1.5},
		"caps": caps,
		"curves": {"attribute": attribute_curve, "def": DEF_80},
	}
	return balance


func _attribute_block(allocated: float, bonus: float) -> StatBlock:
	var block: StatBlock = StatBlock.new()
	block.add_modifier(
		Modifier.flat(StatIds.STR, allocated, "attributes", Modifier.SourceKind.ATTRIBUTE)
	)
	if bonus != 0.0:
		block.add_modifier(Modifier.flat(StatIds.STR, bonus, "card", Modifier.SourceKind.CARD))
	return block
