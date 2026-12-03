extends "res://tests/fixtures/baseline_test.gd"
## 03-formulas.md 第 1～3、5～10、12～16 節的測試向量（第 4、11 節與本局等級在 test_formulas.gd）。
## 第 1～8、10 節的素質算式在 data/stats/attributes.json，由 FormulaSet 計算；係數都從凍結快照讀，
## 所以這些向量同時確認快照與 03-formulas.md 一致。

const TOLERANCE: float = 0.0005
## 冷卻縮減點數（平衡區段 curves.cooldown 的 separate_cap、separate_half）。
const CD_CAP: float = 0.25
const CD_HALF: float = 20.0


func _attributes() -> Dictionary:
	return GameData.get_balance_section("attributes")


func _curve(key: String) -> Dictionary:
	return GameData.get_balance_section("curves").get(key, {})


func _caps() -> StatCaps:
	return StatCaps.from_balance(GameData.balance)


func _haste_base() -> float:
	return float(_curve("cooldown").get("base", 0.0))


func _run_level() -> Dictionary:
	return GameData.get_balance_section("run_level")


func _cost(value: int) -> int:
	return floori(FormulaSet.for_allocation(_attributes()).evaluate("point_cost", [value]))


## 角色數值算式：attributes 是 {算式裡的素質名稱: 值}（沒列的素質是 0），extra 依該算式自己的輸入順序。
func _eval(id: String, attributes: Dictionary, extra: Array = []) -> float:
	var inputs: Array = []
	for attribute_name: String in FormulaSet.ATTRIBUTE_NAMES:
		inputs.append(float(attributes.get(attribute_name, 0.0)))
	inputs.append_array(extra)
	return FormulaSet.for_character(GameData.balance).evaluate(id, inputs)


## 算式算完再由 caps 夾上界（CharacterStats 的做法）。
func _capped(id: String, cap_id: String, attributes: Dictionary, extra: Array = []) -> float:
	return _caps().clamp_value(cap_id, _eval(id, attributes, extra))


# ---- 第 1 節：素質 ----


## 測試向量：v=1 → 2；v=10 → 2；v=11 → 3；v=50 → 6。另外補文件表格的 98 → 11。
func test_attribute_point_cost_vectors() -> void:
	for vector: Array in [[1, 2], [10, 2], [11, 3], [20, 3], [21, 4], [50, 6], [98, 11]]:
		var value: int = vector[0]
		var expected: int = vector[1]
		assert_eq(_cost(value), expected, "素質 %d → %d 消耗 %d 點" % [value, value + 1, expected])


## 測試向量：48 點全加單一素質可從 1 升到 20（1→11 花 20 點，11→20 花 27 點，剩 1 點）。
func test_creation_points_into_one_attribute() -> void:
	var spent: int = 0
	for value: int in range(1, 11):
		spent += _cost(value)
	assert_eq(spent, 20, "1 → 11 花 20 點")
	var points: int = AttributeAllocation.creation_points(_attributes())
	assert_eq(points, 48, "創角 48 點")
	var value: int = 1
	while points >= _cost(value):
		points -= _cost(value)
		value += 1
	assert_eq(value, 20, "48 點全加單一素質升到 20")
	assert_eq(points, 1, "剩 1 點")


func test_attribute_points_per_base_level() -> void:
	var formulas: FormulaSet = FormulaSet.for_allocation(_attributes())
	assert_eq(formulas.evaluate("points_per_level", [2]), 3.0, "升到 Lv.2 得 3 點")
	assert_eq(formulas.evaluate("points_per_level", [5]), 4.0, "升到 Lv.5 得 4 點")
	assert_eq(formulas.evaluate("points_per_level", [99]), 22.0, "升到 Lv.99 得 22 點")


func test_haste_from_agi() -> void:
	var haste: float = _eval("haste", {"agility": 99}, [0.0])
	assert_almost_eq(haste, 66.33, TOLERANCE, "99 AGI = 66.33 急速")
	assert_almost_eq(
		Formulas.cooldown_multiplier(haste, _haste_base()),
		0.601,
		TOLERANCE,
		"99 AGI 約 −40% 冷卻（S1.7-08）"
	)


# ---- 第 2 節：ATK 與 MATK ----


func test_atk_and_matk() -> void:
	assert_almost_eq(
		_eval("atk_melee", {"strength": 20}, [30.0]), 90.0, TOLERANCE, "近戰：30 + 3 × 20"
	)
	assert_almost_eq(
		_eval("atk_ranged", {"strength": 20, "dexterity": 10}, [30.0]),
		80.0,
		TOLERANCE,
		"遠程：30 + 20 + 3 × 10"
	)
	assert_almost_eq(
		_eval("matk", {"intelligence": 25}, [40.0]), 115.0, TOLERANCE, "MATK：40 + 3 × 25"
	)
	assert_almost_eq(Formulas.attack_with_pct(90.0, 0.03), 92.7, TOLERANCE, "ATK% 3%")
	assert_almost_eq(Formulas.attack_with_pct(115.0, 0.0), 115.0, TOLERANCE, "沒有 MATK%")


# ---- 第 3 節：技能傷害 ----


func test_skill_damage_pipeline() -> void:
	var crit_damage: float = float(
		GameData.get_balance_section("combat_stats").get("crit_damage_base", 0.0)
	)
	var per_level: float = float(_run_level().get("damage_per_level", 0.0))
	var lv30: float = Formulas.run_level_damage_multiplier(30, per_level)
	assert_almost_eq(crit_damage, 1.5, TOLERANCE, "爆擊傷害基礎 150%")
	assert_almost_eq(
		Formulas.skill_damage(100.0, 2.0, 0.0, 1.0, false, crit_damage, 0.0),
		200.0,
		TOLERANCE,
		"100 × 2"
	)
	assert_almost_eq(
		Formulas.skill_damage(100.0, 2.0, 0.5, 1.0, false, crit_damage, 0.0),
		300.0,
		TOLERANCE,
		"傷害加成 +50%"
	)
	assert_almost_eq(
		Formulas.skill_damage(100.0, 2.0, 0.0, lv30, false, crit_damage, 0.0),
		374.0,
		TOLERANCE,
		"本局 Lv.30 ×1.87（S1.5-02：與其他加成相乘）"
	)
	assert_almost_eq(
		Formulas.skill_damage(100.0, 2.0, 0.0, 1.0, true, crit_damage, 0.0),
		300.0,
		TOLERANCE,
		"爆擊 ×1.5"
	)
	assert_almost_eq(
		Formulas.skill_damage(100.0, 2.0, 0.5, lv30, true, crit_damage, 0.2),
		100.0 * 2.0 * 1.5 * 1.87 * 1.5 * 1.2,
		TOLERANCE,
		"全部相乘：加成、等級、爆擊、易傷"
	)


# ---- 第 4 節：實際冷卻 ----


func test_actual_cooldown() -> void:
	# 第 4 節的測試向量（D-14）：縮減比例 = 0.25 × 點數 ÷ (點數 + 20)，和急速相乘。
	var vectors: Array[Array] = [
		[4.0, 100.0, 0.0, 2.0],
		[4.0, 0.0, 6.0, 3.769],
		[4.0, 0.0, 60.0, 3.25],
		[5.0, 8.4, 18.0, 4.066],
		[4.0, 0.0, 1000000.0, 3.0],
	]
	for v: Array in vectors:
		assert_almost_eq(
			Formulas.actual_cooldown(v[0], v[1], _haste_base(), v[2], CD_CAP, CD_HALF),
			float(v[3]),
			0.001,
			"基礎 %s、急速 %s、點數 %s" % [v[0], v[1], v[2]]
		)
	assert_almost_eq(
		Formulas.cooldown_reduction_ratio(20.0, CD_CAP, CD_HALF), 0.125, TOLERANCE, "20 點 = 上限的一半"
	)
	assert_eq(Formulas.cooldown_reduction_ratio(0.0, CD_CAP, CD_HALF), 0.0, "0 點不縮減")


## 點數從 0 到 10000：冷卻單調遞減、邊際遞減，而且永遠高於基礎 × 0.75（上限 25%）。
func test_cooldown_points_never_exceed_cap() -> void:
	var previous: float = INF
	var previous_gain: float = INF
	var points: float = 0.0
	var step: float = 1.0
	while points <= 10000.0:
		var actual: float = Formulas.actual_cooldown(
			4.0, 0.0, _haste_base(), points, CD_CAP, CD_HALF
		)
		assert_gt(actual, 3.0, "%s 點仍高於 75%%" % points)
		if previous < INF:
			assert_lt(actual, previous, "%s 點比少一點的短" % points)
			# 每一點的平均效益（步長不同時仍可比較）。
			var gain: float = (previous - actual) / step
			assert_lte(gain, previous_gain + 1e-9, "%s 點的邊際效益不增加" % points)
			previous_gain = gain
		previous = actual
		step = 1.0 if points < 100.0 else 250.0
		points += step


# ---- 第 5 節：普攻間隔 ----


func test_attack_interval() -> void:
	var weapons: Dictionary = GameData.get_balance_section("weapon_classes")
	var expected: Dictionary[String, float] = {
		"one_hand_sword": 1.0, "two_hand_sword": 1.25, "spear": 1.15, "staff": 1.2, "rune_book": 1.0
	}
	for weapon_id: String in expected:
		var weapon: Dictionary = weapons.get(weapon_id, {})
		assert_almost_eq(
			float(weapon.get("attack_interval", 0.0)),
			expected[weapon_id],
			TOLERANCE,
			"%s 的基礎間隔" % weapon_id
		)
	assert_almost_eq(_eval("attack_interval", {}, [1.0, 0.0]), 1.0, TOLERANCE, "沒有急速：武器基礎間隔")
	assert_almost_eq(_eval("attack_interval", {}, [1.2, 100.0]), 0.6, TOLERANCE, "普攻急速 100：間隔減半")
	assert_almost_eq(
		_eval("attack_interval", {"dexterity": 100}, [1.27, 10.0]),
		1.0,
		TOLERANCE,
		"普攻急速 = 10 + 0.17 × 100 = 27"
	)
	assert_almost_eq(_eval("attack_interval", {}, [1.0, 10000.0]), 0.2, TOLERANCE, "下限 0.20 秒")


# ---- 第 6 節：詠唱時間 ----


## 測試向量：單體 DEX 100 → 0；範圍 DEX 150 → 0；範圍 DEX 75 → 基礎 × 0.5；DEX 0、詠唱速度 100 → 基礎 × 0.5。
func test_cast_time_vectors() -> void:
	var single: String = "cast_time_single"
	var area: String = "cast_time_area"
	assert_almost_eq(_eval(single, {"dexterity": 100}, [2.0, 0.0]), 0.0, TOLERANCE, "單體 DEX 100 瞬發")
	assert_almost_eq(_eval(area, {"dexterity": 150}, [2.0, 0.0]), 0.0, TOLERANCE, "範圍 DEX 150 瞬發")
	assert_almost_eq(_eval(area, {"dexterity": 75}, [2.0, 0.0]), 1.0, TOLERANCE, "範圍 DEX 75 減半")
	assert_almost_eq(_eval(single, {}, [2.0, 100.0]), 1.0, TOLERANCE, "詠唱速度 100 減半")
	assert_almost_eq(_eval(single, {"dexterity": 200}, [2.0, 0.0]), 0.0, TOLERANCE, "超過門檻仍是 0，不會變負")
	assert_almost_eq(
		_eval(area, {"dexterity": 100}, [2.0, 0.0]), 2.0 / 3.0, TOLERANCE, "範圍技能 DEX 100 還沒瞬發"
	)


# ---- 第 7 節：爆擊、二重詠唱、迴避 ----


func test_crit_double_cast_evasion() -> void:
	assert_almost_eq(_eval("crit_rate", {"luck": 50}, [0.05]), 0.2, TOLERANCE, "LUK 50 × 0.3% + 5%")
	assert_almost_eq(
		_capped("crit_rate", StatCaps.CRIT_RATE, {"luck": 300}, [0.5]), 1.0, TOLERANCE, "爆擊上限 100%"
	)
	assert_almost_eq(
		_eval("double_cast_rate", {"dexterity": 100, "luck": 40}, [0.0]),
		0.12,
		TOLERANCE,
		"DEX 100 × 0.1% + LUK 40 × 0.05%"
	)
	assert_almost_eq(
		_capped(
			"double_cast_rate", StatCaps.DOUBLE_CAST_RATE, {"dexterity": 1000, "luck": 1000}, [0.0]
		),
		1.0,
		TOLERANCE,
		"二重詠唱上限 100%"
	)
	assert_almost_eq(
		_eval("evasion_rate", {"agility": 100, "luck": 50}, [0.0]),
		0.25,
		TOLERANCE,
		"AGI 100 × 0.2% + LUK 50 × 0.1%"
	)
	assert_almost_eq(
		_capped("evasion_rate", StatCaps.EVASION, {"agility": 400, "luck": 100}, [0.0]),
		0.5,
		TOLERANCE,
		"迴避上限 50%"
	)


# ---- 第 8 節：最大 HP ----


func test_max_hp() -> void:
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var mage: Dictionary = GameData.get_class_data("mage")
	assert_eq(float(swordsman.get("base_hp", 0.0)), 100.0, "劍士基礎 100")
	assert_eq(float(swordsman.get("hp_per_base_level", 0.0)), 5.0, "劍士每級 5")
	assert_eq(float(swordsman.get("base_armor", 0.0)), 2.0, "劍士基礎護甲 2")
	assert_eq(float(mage.get("base_hp", 0.0)), 80.0, "魔法師基礎 80（WP6.5）")
	assert_eq(float(mage.get("hp_per_base_level", 0.0)), 5.0, "魔法師每級 5（WP6.5）")
	assert_eq(float(mage.get("base_armor", -1.0)), 0.0, "魔法師基礎護甲 0（S1.2-05）")
	assert_almost_eq(
		_eval("max_hp", {}, [100.0, 5.0, 1, 0.0, 0.0]), 105.0, TOLERANCE, "劍士 Base 1、VIT 0"
	)
	assert_almost_eq(
		_eval("max_hp", {"vitality": 50}, [100.0, 5.0, 10, 20.0, 0.1]),
		170.0 * 2.1,
		TOLERANCE,
		"(100 + 50 + 20) × (1 + 1.0 + 0.1)"
	)
	var hp_per_level: float = float(_run_level().get("hp_per_level", 0.0))
	assert_almost_eq(
		Formulas.run_level_hp_multiplier(30, hp_per_level), 1.145, TOLERANCE, "本局 Lv.30 ×1.145"
	)


# ---- 第 9 節：承傷 ----


## 測試向量：怪物 50、護甲 10、減傷 20%、DEF% 0 → 32；怪物 5、護甲 10 → 1；減傷來源合計 90% → 以 60% 計。
func test_damage_taken_vectors() -> void:
	var cap: float = _caps().limit(StatCaps.DAMAGE_REDUCTION)
	var minimum: float = _caps().limit(StatCaps.MIN_DAMAGE_TAKEN)
	assert_almost_eq(
		Formulas.damage_taken(50.0, 10.0, 0.2, 0.0, cap, minimum),
		32.0,
		TOLERANCE,
		"50、護甲 10、減傷 20%"
	)
	assert_almost_eq(
		Formulas.damage_taken(5.0, 10.0, 0.0, 0.0, cap, minimum), 1.0, TOLERANCE, "護甲比傷害高：最低 1"
	)
	assert_almost_eq(
		Formulas.damage_taken(100.0, 0.0, 0.9, 0.0, cap, minimum), 40.0, TOLERANCE, "減傷 90% 以 60% 計"
	)
	assert_almost_eq(
		Formulas.damage_taken(100.0, 0.0, 0.0, 0.5, cap, minimum), 50.0, TOLERANCE, "DEF% 50%"
	)


func test_def_percent() -> void:
	var constant: float = float(_curve("def").get("constant", 0.0))
	assert_almost_eq(constant, 80.0, TOLERANCE, "DEF% 常數 80（SX-25）")
	assert_almost_eq(Formulas.def_percent(80.0, constant), 0.5, TOLERANCE, "DEF 80 → 50%")
	assert_almost_eq(Formulas.def_percent(0.0, constant), 0.0, TOLERANCE, "DEF 0 → 0%")
	assert_almost_eq(Formulas.def_percent(240.0, constant), 0.75, TOLERANCE, "DEF 240 → 75%")
	assert_almost_eq(Formulas.def_percent(100.0, 100.0), 0.5, TOLERANCE, "舊常數 100：DEF 100 → 50%")


# ---- 第 10 節：生命回復 ----


func test_regen_and_meat() -> void:
	assert_almost_eq(_eval("regen", {"vitality": 30}, [1.0]), 4.0, TOLERANCE, "0.1 × 30 + 1")
	var heal: float = _eval("heal_multiplier", {"vitality": 50})
	assert_almost_eq(heal, 2.0, TOLERANCE, "VIT 50 治療量 +100%")
	var meat: Dictionary = GameData.get_balance_section("meat")
	var ratio: float = float(meat.get("heal_ratio", 0.0))
	var minimum: float = float(meat.get("heal_min", 0.0))
	assert_almost_eq(
		Formulas.meat_heal(100.0, 1.0, ratio, minimum), 30.0, TOLERANCE, "15% 不到 30 時以 30 計"
	)
	assert_almost_eq(
		Formulas.meat_heal(400.0, 1.0, ratio, minimum), 60.0, TOLERANCE, "最大 HP 400 回 60"
	)
	assert_almost_eq(
		Formulas.meat_heal(400.0, heal, ratio, minimum), 120.0, TOLERANCE, "VIT 50 治療量 ×2"
	)


# ---- 第 12 節：貫穿 ----


func test_pierce_chance_cap() -> void:
	var cap: float = _caps().limit(StatCaps.PIERCE_CHANCE)
	assert_almost_eq(Formulas.pierce_chance(0.3, cap), 0.3, TOLERANCE, "30%")
	assert_almost_eq(Formulas.pierce_chance(1.2, cap), 0.75, TOLERANCE, "上限 75%")


# ---- 第 13 節：品質 ----


## 例：爆擊靈藥 1／2／3／4／5%；傷害靈藥 10／12.5／15／17.5／20%。
func test_quality_value_examples() -> void:
	var crit: PackedFloat32Array = [0.01, 0.02, 0.03, 0.04, 0.05]
	var damage: PackedFloat32Array = [0.1, 0.125, 0.15, 0.175, 0.2]
	for quality: int in 5:
		assert_almost_eq(
			Formulas.quality_value(0.01, 0.05, quality),
			crit[quality],
			TOLERANCE,
			"爆擊靈藥品質 %d" % quality
		)
		assert_almost_eq(
			Formulas.quality_value(0.1, 0.2, quality),
			damage[quality],
			TOLERANCE,
			"傷害靈藥品質 %d" % quality
		)


# ---- 第 14 節：寶箱價格 ----


## 測試向量：n=0 → 30；n=1 → 57；n=2 → 86；n=3 → 117。
func test_chest_price_vectors() -> void:
	var config: Dictionary = GameData.get_balance_section("chest_price")
	for vector: Array in [[0, 30], [1, 57], [2, 86], [3, 117]]:
		var opened: int = vector[0]
		var expected: int = vector[1]
		assert_eq(
			Formulas.chest_price(
				opened,
				float(config.get("base", 0.0)),
				float(config.get("linear", 0.0)),
				float(config.get("quadratic", 0.0))
			),
			expected,
			"第 %d 個寶箱" % opened
		)


# ---- 第 15 節：難度滑桿與戰利品 ----


## 測試向量：全 0 → 加成 0%；單一全滿 → 20%；全滿 → 100%；三項全滿 → 60%。
func test_loot_vectors() -> void:
	var vectors: Array[Array] = [
		[PackedFloat32Array([0, 0, 0, 0, 0]), 0.0],
		[PackedFloat32Array([1, 0, 0, 0, 0]), 0.2],
		[PackedFloat32Array([1, 1, 1, 1, 1]), 1.0],
		[PackedFloat32Array([1, 1, 1, 0, 0]), 0.6],
	]
	for vector: Array in vectors:
		var sliders: PackedFloat32Array = vector[0]
		var per_slider: float = float(
			GameData.get_balance_section("difficulty").get("loot_bonus_per_slider", 0.0)
		)
		var bonus: float = Formulas.loot_bonus(sliders, per_slider)
		assert_almost_eq(bonus, vector[1], TOLERANCE, "滑桿 %s 的戰利品加成" % vector[0])


# ---- 第 16 節：裝備階級 ----


func test_tier_base_value() -> void:
	var growth: float = float(GameData.get_balance_section("gear").get("base_tier_growth", 0.0))
	assert_almost_eq(Formulas.tier_base_value(40.0, 1, growth), 40.0, TOLERANCE, "Tier 1")
	assert_almost_eq(Formulas.tier_base_value(40.0, 3, growth), 48.0, TOLERANCE, "Tier 3 = ×1.2")
