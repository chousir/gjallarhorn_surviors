extends "res://tests/fixtures/baseline_test.gd"
## core/formulas.gd 的測試。每個案例對應 docs/design/03-formulas.md 的測試向量；係數從凍結快照讀。

## 文件的測試向量寫到小數第 3 位，容許誤差取半個末位。
const TOLERANCE: float = 0.0005

## 03-formulas.md 第 4 節：[急速, 冷卻倍率]
const COOLDOWN_VECTORS: Array[Array] = [
	[0.0, 1.000],
	[66.33, 0.601],
	[100.0, 0.500],
	[300.0, 0.250],
]
## 03-formulas.md 第 3 節（S1.5-01、S1.5-02）：[本局等級, 傷害倍率]
const RUN_LEVEL_DAMAGE_VECTORS: Array[Array] = [
	[1, 1.00],
	[30, 1.87],
]


func _haste_base() -> float:
	var curves: Dictionary = GameData.get_balance_section("curves")
	return float((curves.get("cooldown", {}) as Dictionary).get("base", 0.0))


func _run_level(key: String) -> float:
	return float(GameData.get_balance_section("run_level").get(key, 0.0))


func test_cooldown_multiplier_vectors() -> void:
	for vector: Array in COOLDOWN_VECTORS:
		var haste: float = vector[0]
		var expected: float = vector[1]
		assert_almost_eq(
			Formulas.cooldown_multiplier(haste, _haste_base()),
			expected,
			TOLERANCE,
			"急速 %s 的冷卻倍率" % haste
		)


func test_cooldown_multiplier_decreases_with_haste() -> void:
	assert_lt(
		Formulas.cooldown_multiplier(50.0, _haste_base()),
		Formulas.cooldown_multiplier(10.0, _haste_base()),
		"急速越高，冷卻倍率越低"
	)


func test_run_level_damage_multiplier_vectors() -> void:
	for vector: Array in RUN_LEVEL_DAMAGE_VECTORS:
		var level: int = vector[0]
		var expected: float = vector[1]
		assert_almost_eq(
			Formulas.run_level_damage_multiplier(level, _run_level("damage_per_level")),
			expected,
			TOLERANCE,
			"本局 Lv.%d 的傷害倍率" % level
		)


func test_run_level_damage_adds_three_percent_per_level() -> void:
	for level: int in range(1, 30):
		assert_almost_eq(
			(
				Formulas.run_level_damage_multiplier(level + 1, _run_level("damage_per_level"))
				- Formulas.run_level_damage_multiplier(level, _run_level("damage_per_level"))
			),
			0.03,
			TOLERANCE,
			"Lv.%d → Lv.%d 傷害 +3%%" % [level, level + 1]
		)


func test_run_level_hp_multiplier() -> void:
	assert_almost_eq(
		Formulas.run_level_hp_multiplier(1, _run_level("hp_per_level")),
		1.0,
		TOLERANCE,
		"Lv.1 最大 HP 倍率 1"
	)
	assert_almost_eq(
		Formulas.run_level_hp_multiplier(2, _run_level("hp_per_level")),
		1.005,
		TOLERANCE,
		"Lv.2 最大 HP +0.5%"
	)
	# 由基礎值線性計算，不是每級乘 1.005 的複利（1.005^29 ≈ 1.1556）。
	assert_almost_eq(
		Formulas.run_level_hp_multiplier(30, _run_level("hp_per_level")),
		1.145,
		TOLERANCE,
		"Lv.30 最大 HP 倍率 1.145"
	)


func test_run_level_heal_is_thirty_percent() -> void:
	assert_almost_eq(
		Formulas.run_level_heal(100.0, _run_level("heal_ratio")), 30.0, TOLERANCE, "最大 HP 100 回復 30"
	)
	assert_almost_eq(
		Formulas.run_level_heal(60.3, _run_level("heal_ratio")),
		18.09,
		TOLERANCE,
		"最大 HP 60.3 回復 18.09"
	)


## 03-formulas.md 第 11 節【提案】：5 + 4L + 0.6L²。
func test_run_level_xp_curve() -> void:
	assert_almost_eq(Formulas.run_level_xp_to_next(1, 5.0, 4.0, 0.6), 9.6, TOLERANCE, "L=1")
	assert_almost_eq(Formulas.run_level_xp_to_next(9, 5.0, 4.0, 0.6), 89.6, TOLERANCE, "L=9")
	assert_almost_eq(Formulas.run_level_xp_to_next(29, 5.0, 4.0, 0.6), 625.6, TOLERANCE, "L=29")
	var total: float = 0.0
	for level: int in range(1, 10):
		total += Formulas.run_level_xp_to_next(level, 5.0, 4.0, 0.6)
	assert_almost_eq(total, 396.0, TOLERANCE, "Lv.1 → Lv.10 共需 396 經驗")


## 03-formulas.md 第 26 節：相剋 × (1 + 對種族 + 對階級 + 對屬性)。
func test_element_damage_multiplier() -> void:
	assert_almost_eq(Formulas.element_damage_multiplier(1.0, 0.0, 0.0, 0.0), 1.0, TOLERANCE, "無相剋")
	assert_almost_eq(Formulas.element_damage_multiplier(1.5, 0.0, 0.0, 0.0), 1.5, TOLERANCE, "弱點")
	assert_almost_eq(Formulas.element_damage_multiplier(0.5, 0.0, 0.0, 0.0), 0.5, TOLERANCE, "被剋")
	assert_almost_eq(
		Formulas.element_damage_multiplier(1.5, 0.15, 0.1, 0.0), 1.875, TOLERANCE, "1.5 × 1.25"
	)
	assert_almost_eq(
		Formulas.element_damage_multiplier(0.5, 0.15, 0.0, 0.2), 0.675, TOLERANCE, "0.5 × 1.35"
	)
	# 命中 10、燃燒倍率 0.2：火打地，那一下 15，燃燒每跳 2 × 1.5 = 3（不是 2 × 1.5²）。
	var hit: float = 10.0 * Formulas.element_damage_multiplier(1.5, 0.0, 0.0, 0.0)
	assert_almost_eq(hit, 15.0, TOLERANCE, "命中")
	assert_almost_eq(
		10.0 * 0.2 * Formulas.element_damage_multiplier(1.5, 0.0, 0.0, 0.0), 3.0, TOLERANCE, "每跳"
	)


## 03-formulas.md 第 9 節：種族與屬性抗性在扣固定護甲之前乘；抗性 0 時和舊公式相同。
func test_damage_taken_resists() -> void:
	var none: String = StatCaps.ROUNDING_NONE
	assert_eq(
		Formulas.damage_taken(80.0, 4.0, 0.1, 0.2, 0.6, 1.0, none, 0.0, 0.0),
		Formulas.damage_taken(80.0, 4.0, 0.1, 0.2, 0.6, 1.0, none),
		"抗性 0 = 舊公式"
	)
	assert_almost_eq(
		Formulas.damage_taken(50.0, 10.0, 0.0, 0.0, 0.6, 1.0, none, 0.5, 0.0),
		15.0,
		TOLERANCE,
		"50 × 0.5 − 10（不是 (50 − 10) × 0.5 = 20）"
	)
	assert_almost_eq(
		Formulas.damage_taken(100.0, 5.0, 0.0, 0.0, 0.6, 1.0, none, 0.5, 0.5),
		20.0,
		TOLERANCE,
		"兩種抗性相乘"
	)
	assert_almost_eq(
		Formulas.damage_taken(80.0, 4.0, 0.1, 0.2, 0.6, 1.0, none, 0.25, 0.0),
		40.32,
		TOLERANCE,
		"(60 − 4) × 0.9 × 0.8"
	)
	assert_almost_eq(
		Formulas.damage_taken(50.0, 10.0, 0.0, 0.0, 0.6, 1.0, none, -0.2, 0.0),
		40.0,
		TOLERANCE,
		"負的抗性當 0"
	)
	assert_almost_eq(
		Formulas.damage_taken(50.0, 10.0, 0.0, 0.0, 0.6, 1.0, none, 1.5, 0.0),
		1.0,
		TOLERANCE,
		"超過 1 當 1：剩最低 1"
	)


## 第 3.1 節（M-51.1）：溢位爆傷的測試向量。
func test_crit_overflow_vectors() -> void:
	assert_almost_eq(Formulas.effective_crit_rate(0.4), 0.4, 1e-9, "沒超過")
	assert_almost_eq(Formulas.effective_crit_rate(1.3), 1.0, 1e-9, "封頂 100%")
	assert_almost_eq(Formulas.effective_crit_rate(-0.2), 0.0, 1e-9, "不低於 0")
	assert_almost_eq(Formulas.crit_damage_with_overflow(1.5, 0.4, 1.5), 1.5, 1e-9, "沒溢位")
	assert_almost_eq(Formulas.crit_damage_with_overflow(1.5, 1.0, 1.5), 1.5, 1e-9, "剛好 100%")
	assert_almost_eq(Formulas.crit_damage_with_overflow(1.5, 1.3, 1.5), 1.95, 1e-9, "溢位 30% → +45%")
	assert_almost_eq(
		Formulas.crit_damage_with_overflow(1.5, 2.0, 1.5), 3.0, 1e-9, "面板 100% 再必爆 → +150%"
	)
	assert_almost_eq(Formulas.crit_damage_with_overflow(1.8, 1.25, 0.0), 1.8, 1e-9, "比例 0")


## 第 3.2 節（M-51.2）：護甲與盾 DEF 的換算項。
func test_power_with_terms_vectors() -> void:
	var slam: PackedFloat32Array = [3.0, 25.0]
	var values: PackedFloat32Array = [20.0, 5.0]
	assert_almost_eq(
		Formulas.power_with_terms(100.0, 2.4, slam, values, 1.0), 425.0, TOLERANCE, "盾擊"
	)
	assert_almost_eq(
		Formulas.power_with_terms(100.0, 2.4 * 1.36, slam, values, 1.36),
		578.0,
		TOLERANCE,
		"加成倍率對兩項都生效"
	)
	assert_almost_eq(
		Formulas.power_with_terms(100.0, 1.2, [15.0], [8.0], 1.0), 240.0, TOLERANCE, "霸體反震"
	)
	assert_almost_eq(
		Formulas.power_with_terms(40.0, 1.0, [18.0], [10.0], 1.0), 220.0, TOLERANCE, "堅城的揮砍"
	)
	assert_almost_eq(Formulas.power_with_terms(100.0, 2.0, [], [], 1.5), 200.0, TOLERANCE, "沒有換算項")


## 第 9.1 節（M-37）：跳傷間隔與疊層倍率。
func test_dot_vectors() -> void:
	assert_almost_eq(Formulas.dot_tick_interval(0.5, 0.0, 0.5, 0.2), 0.5, 1e-9, "急速 0")
	assert_almost_eq(Formulas.dot_tick_interval(0.5, 100.0, 0.5, 0.2), 0.5 / 1.5, 1e-9, "急速 100")
	assert_almost_eq(Formulas.dot_tick_interval(0.5, 300.0, 0.5, 0.2), 0.2, 1e-9, "急速 300")
	assert_almost_eq(Formulas.dot_tick_interval(0.5, 1000.0, 0.5, 0.2), 0.2, 1e-9, "下限")
	assert_almost_eq(Formulas.dot_tick_interval(0.5, 100.0, 0.0, 0.0), 0.5, 1e-9, "係數 0")
	assert_almost_eq(Formulas.dot_stack_multiplier(1, 0.2), 1.0, 1e-9, "1 層")
	assert_almost_eq(Formulas.dot_stack_multiplier(10, 0.2), 2.8, 1e-9, "10 層")
	assert_almost_eq(Formulas.dot_stack_multiplier(0, 0.2), 1.0, 1e-9, "0 層不低於 1")
