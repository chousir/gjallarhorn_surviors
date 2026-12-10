extends GutTest
## 收益遞減曲線 Curves 與硬上限表 StatCaps（03-formulas.md「收益遞減曲線與上限」，SX-25）。
## 用明確參數測（respones 第十節的目標值），不讀資料檔：現行資料可能還是舊語意（linear、DEF 100）。

const TOLERANCE: float = 0.0005
const AREA: Dictionary = {"type": "soft_cap", "threshold": 0.7, "cap": 2.0}
const RANGE: Dictionary = {"type": "hyperbolic", "cap": 2.0}
const DEF: Dictionary = {"type": "ratio", "constant": 80.0}
const COOLDOWN: Dictionary = {"type": "inverse", "base": 100.0}
const EXP_LEVEL: Dictionary = {"type": "halving", "base": 0.5, "floor": 0.01}
const OLD_POINTS: Dictionary = {"type": "saturating", "cap": 0.25, "half": 20.0}
## 寬容線性（M-36）：高 4 級以內 100%，之後每級 −20%，最低 10%。
const GRACE: Dictionary = {"type": "grace_linear", "grace": 4.0, "step": 0.2, "floor": 0.1}
const ALL: Array[Dictionary] = [
	{"type": "linear"}, AREA, RANGE, DEF, COOLDOWN, EXP_LEVEL, OLD_POINTS, GRACE
]


## 第十節第 1 項中屬於曲線的錨點。
func test_anchors() -> void:
	assert_almost_eq(Curves.apply(AREA, 1.33), 1.1244, TOLERANCE, "範圍 +133% → +112.4%")
	assert_almost_eq(Curves.apply(RANGE, 1.33), 0.7988, TOLERANCE, "射程 +133% → +79.9%")
	assert_almost_eq(Curves.apply(DEF, 67.0), 0.4558, TOLERANCE, "DEF 67 → 45.6%")
	assert_almost_eq(Curves.apply(DEF, 20.0), 0.2, TOLERANCE, "DEF 20 → 20%")
	assert_almost_eq(Curves.apply(COOLDOWN, 100.0), 0.5, TOLERANCE, "急速 100 → 剩 50%")
	assert_almost_eq(Curves.apply(COOLDOWN, 300.0), 0.25, TOLERANCE, "急速 300 → 剩 25%")
	assert_almost_eq(Curves.apply(COOLDOWN, 0.67 * 99.0), 0.6012, TOLERANCE, "99 AGI → 剩 60.1%")
	assert_almost_eq(Curves.apply(EXP_LEVEL, 3.0), 0.125, TOLERANCE, "高 3 級 → 12.5%")
	assert_almost_eq(Curves.apply(EXP_LEVEL, 20.0), 0.01, TOLERANCE, "高 20 級 → 下限 1%")
	assert_almost_eq(Curves.apply(EXP_LEVEL, -5.0), 1.0, TOLERANCE, "怪物等級較高 → 100%")


## 寬容線性（M-36）的向量：等級差 ≤ 0 → 1、4 → 1、5 → 0.8、8 → 0.2、9 → 0.1（下限）、100 → 0.1。
func test_grace_linear_vectors() -> void:
	var cases: Dictionary[float, float] = {
		-3.0: 1.0, 0.0: 1.0, 4.0: 1.0, 5.0: 0.8, 6.0: 0.6, 8.0: 0.2, 9.0: 0.1, 100.0: 0.1
	}
	for x: float in cases:
		assert_almost_eq(Curves.apply(GRACE, x), cases[x], TOLERANCE, "高 %s 級" % x)
	var negative_step: Dictionary = {
		"type": "grace_linear", "grace": 2.0, "step": -0.3, "floor": 0.2
	}
	assert_almost_eq(Curves.apply(negative_step, 10.0), 1.0, TOLERANCE, "step 小於 0 當成 0")


## 舊的冷卻縮減點數曲線和 Formulas.cooldown_reduction_ratio 一致（搬家後行為不變）。
func test_saturating_matches_old_points() -> void:
	for points: float in [0.0, 6.0, 18.0, 60.0]:
		assert_almost_eq(
			Curves.apply(OLD_POINTS, points),
			Formulas.cooldown_reduction_ratio(points, 0.25, 20.0),
			1e-9,
			"點數 %s" % points
		)
	assert_almost_eq(
		Curves.apply({"type": "inverse", "base": 100.0}, 42.0),
		Formulas.cooldown_multiplier(42.0, 100.0),
		1e-9,
		"inverse 等於冷卻倍率"
	)


## soft_cap 在門檻前是 y = x，門檻處左右斜率都是 1（連續），之後邊際遞減、不超過上限。
func test_soft_cap_slope_is_continuous() -> void:
	var step: float = 0.0001
	var left: float = (Curves.apply(AREA, 0.7) - Curves.apply(AREA, 0.7 - step)) / step
	var right: float = (Curves.apply(AREA, 0.7 + step) - Curves.apply(AREA, 0.7)) / step
	assert_almost_eq(left, 1.0, 0.001, "門檻左側斜率 1")
	assert_almost_eq(right, 1.0, 0.001, "門檻右側斜率 1")
	assert_almost_eq(Curves.apply(AREA, 0.5), 0.5, 1e-9, "門檻前不變")
	var gain_69: float = Curves.apply(AREA, 0.70) - Curves.apply(AREA, 0.69)
	var gain_70: float = Curves.apply(AREA, 0.71) - Curves.apply(AREA, 0.70)
	var gain_71: float = Curves.apply(AREA, 0.72) - Curves.apply(AREA, 0.71)
	assert_almost_eq(gain_69, 0.01, 1e-9, "69 → 70% 的邊際增量是 1%")
	assert_lt(gain_70, gain_69, "過了門檻後邊際增量變小")
	assert_lt(gain_71, gain_70, "邊際增量持續變小")
	assert_lt(Curves.apply(AREA, 1.0e6), 2.0, "永遠不到上限")
	assert_almost_eq(Curves.apply(AREA, 1.0e6), 2.0, 0.001, "趨近上限")


## 每條曲線在 0～很大之間單調：遞增的（加成、DEF%）不減，遞減的（剩餘冷卻、經驗倍率）不增。
func test_monotonic() -> void:
	var inputs: Array[float] = [0.0, 0.1, 0.5, 0.7, 0.71, 1.0, 1.33, 3.0, 20.0, 100.0, 1.0e6]
	for definition: Dictionary in ALL:
		var decreasing: bool = str(definition["type"]) in ["inverse", "halving", "grace_linear"]
		var previous: float = Curves.apply(definition, inputs[0])
		for index: int in range(1, inputs.size()):
			var value: float = Curves.apply(definition, inputs[index])
			if decreasing:
				assert_lte(value, previous, "%s 在 %s 不增" % [definition["type"], inputs[index]])
			else:
				assert_gte(value, previous, "%s 在 %s 不減" % [definition["type"], inputs[index]])
			previous = value


## NaN 回傳 0；±∞ 與極大值不產生 NaN 或 ∞；負值依種類處理。
func test_nan_infinite_and_negative() -> void:
	for definition: Dictionary in ALL:
		var type: String = str(definition["type"])
		assert_eq(Curves.apply(definition, NAN), 0.0, "%s：NaN → 0" % type)
		for x: float in [INF, -INF, 999999.0, -999999.0, 1.0e30]:
			var y: float = Curves.apply(definition, x)
			assert_false(is_nan(y) or is_inf(y), "%s(%s) 是有限數字：%s" % [type, x, y])
	assert_almost_eq(Curves.apply({"type": "linear"}, -0.3), -0.3, 1e-9, "linear 照算負值")
	assert_almost_eq(Curves.apply(AREA, -0.2), -0.2, 1e-9, "soft_cap 不壓縮負值")
	assert_almost_eq(Curves.apply(RANGE, -0.2), -0.2, 1e-9, "hyperbolic 不壓縮負值（緩速另外相乘）")
	assert_eq(Curves.apply(DEF, -10.0), 0.0, "ratio 的負值夾到 0")
	assert_eq(Curves.apply(OLD_POINTS, -5.0), 0.0, "saturating 的負值是 0")
	assert_eq(Curves.apply(COOLDOWN, -150.0), 1.0, "inverse 的負值夾到 0（不發散）")


## 參數退化時的處理：上限 ≤ 門檻、上限 0、常數 0、基準 0。
func test_degenerate_parameters() -> void:
	var flat: Dictionary = {"type": "soft_cap", "threshold": 1.0, "cap": 0.5}
	assert_almost_eq(Curves.apply(flat, 2.0), 0.5, 1e-9, "上限 ≤ 門檻時直接夾到上限")
	assert_almost_eq(
		Curves.apply({"type": "hyperbolic", "cap": 0.0}, 3.0), 3.0, 1e-9, "上限 0 = 不設上限"
	)
	assert_eq(Curves.apply({"type": "ratio", "constant": 0.0}, 5.0), 1.0, "常數 0：任何正值都是 100%")
	assert_eq(Curves.apply({"type": "inverse", "base": 0.0}, 5.0), 1.0, "基準 0：冷卻不變")
	assert_almost_eq(Curves.apply({}, 0.4), 0.4, 1e-9, "沒寫種類 = linear")


func test_unknown_type_reports_error() -> void:
	assert_almost_eq(Curves.apply({"type": "bogus"}, 0.4), 0.4, 1e-9, "不認得的種類照原值")
	assert_push_error("不認得的曲線種類")


## StatCaps：0 = 不設上限、只夾上界、limit_or 的後備值、非數字的上限當 0。
func test_stat_caps() -> void:
	var caps: StatCaps = StatCaps.new(
		{"evasion": 0.5, "card_targets": 0, "damage_rounding": "round", "min_damage_taken": 1}
	)
	assert_almost_eq(caps.clamp_value("evasion", 0.8), 0.5, 1e-9, "超過上限夾到 0.5")
	assert_almost_eq(caps.clamp_value("evasion", 0.3), 0.3, 1e-9, "沒超過不變")
	assert_almost_eq(caps.clamp_value("evasion", -0.1), -0.1, 1e-9, "不夾下界")
	assert_almost_eq(caps.clamp_value("card_targets", 9.0), 9.0, 1e-9, "0 = 不設上限")
	assert_almost_eq(caps.clamp_value("missing", 9.0), 9.0, 1e-9, "缺少 = 不設上限")
	assert_almost_eq(caps.limit_or("card_targets", 1.0), 1.0, 1e-9, "0 時用後備值")
	assert_almost_eq(caps.limit_or("evasion", 1.0), 0.5, 1e-9, "有值時用上限")
	assert_eq(caps.limit("damage_rounding"), 0.0, "文字不是數字上限")
	assert_eq(caps.text("damage_rounding"), "round")
	assert_eq(caps.limit("min_damage_taken"), 1.0, "整數也讀得到")
	var from_balance: StatCaps = StatCaps.from_balance({"caps": {"evasion": 0.25}})
	assert_almost_eq(from_balance.limit("evasion"), 0.25, 1e-9, "from_balance 讀 caps 區段")
