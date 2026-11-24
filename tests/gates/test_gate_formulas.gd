extends GutTest
## 資料檔算式的閘門（data/stats/attributes.json，讀現行資料）：每條算式都能解析、只用到已知的輸入名、
## 用範例輸入算得出有限的數字；數值範圍合理（加點消耗 ≥ 1、最大 HP > 0、機率在 0～1……）。
## 也檢查留在程式裡的公式的係數（冷卻曲線、承傷、本局等級）。

const SAMPLE_VALUE: float = 10.0


func _sample(names: Dictionary[String, Array]) -> Dictionary:
	var sample: Dictionary = {}
	for id: String in names:
		for input_name: String in names[id]:
			sample[input_name] = SAMPLE_VALUE
	return sample


func test_allocation_formulas_evaluate() -> void:
	var config: Dictionary = GameData.get_balance_section(FormulaSet.ATTRIBUTES_SECTION)
	var problems: PackedStringArray = FormulaSet.check(
		config, FormulaSet.ALLOCATION_INPUTS, _sample(FormulaSet.ALLOCATION_INPUTS)
	)
	assert_eq(problems, PackedStringArray(), "balance.attributes 的算式")


func test_character_formulas_evaluate() -> void:
	var section: Dictionary = GameData.get_balance_section(FormulaSet.CHARACTER_SECTION)
	var inputs: Dictionary[String, Array] = FormulaSet.character_inputs()
	var problems: PackedStringArray = FormulaSet.check(section, inputs, _sample(inputs))
	assert_eq(problems, PackedStringArray(), "balance.attribute_formulas 的算式")
	for id: Variant in section:
		if not str(id).begins_with("_"):
			assert_true(inputs.has(str(id)), "%s 是程式認得的算式" % id)


func test_point_cost_and_points_per_level_ranges() -> void:
	var config: Dictionary = GameData.get_balance_section(FormulaSet.ATTRIBUTES_SECTION)
	var formulas: FormulaSet = FormulaSet.for_allocation(config)
	var max_value: int = int(config.get("max_value", 0))
	for value: int in range(int(config.get("initial_value", 1)), max_value):
		assert_gte(formulas.evaluate("point_cost", [value]), 1.0, "素質 %d 的加點消耗至少 1" % value)
	var max_level: int = int(
		GameData.get_balance_section("character_level").get("base_max_level", 1)
	)
	for level: int in range(2, max_level + 1):
		assert_gte(formulas.evaluate("points_per_level", [level]), 0.0, "升到 Lv.%d 的素質點不為負" % level)


## 兩職業用預設素質與很高的素質：衍生數值都在合理範圍。
func test_character_values_are_sane() -> void:
	for class_data: Dictionary in GameData.classes:
		var class_id: String = str(class_data.get("id", ""))
		var high: Dictionary = {}
		for stat_id: StringName in StatIds.ATTRIBUTES:
			high[String(stat_id)] = 99
		for attributes: Dictionary in [CharacterStats.default_attributes(class_data), high]:
			var stats: CharacterStats = CharacterStats.new(class_data, attributes, GameData.balance)
			var label: String = "%s %s" % [class_id, attributes]
			assert_gt(stats.max_hp(1, 1), 0.0, "%s：最大 HP > 0" % label)
			assert_gte(stats.atk(), 0.0, "%s：ATK ≥ 0" % label)
			assert_gte(stats.matk(), 0.0, "%s：MATK ≥ 0" % label)
			assert_gte(stats.haste(), 0.0, "%s：急速 ≥ 0" % label)
			for rate: float in [stats.crit_rate(), stats.double_cast_rate(), stats.evasion_rate()]:
				assert_between(rate, 0.0, 1.0, "%s：機率在 0～1" % label)
			assert_gte(stats.regen(), 0.0, "%s：每秒回復 ≥ 0" % label)
			assert_gt(stats.heal_multiplier(), 0.0, "%s：治療倍率 > 0" % label)
			assert_gt(stats.attack_interval(1.0), 0.0, "%s：普攻間隔 > 0" % label)
			for area: bool in [false, true]:
				assert_between(stats.cast_time(1.0, area), 0.0, 1.0, "%s：詠唱不變長" % label)


func test_code_formula_coefficients() -> void:
	var curve: Dictionary = GameData.get_balance_section("cooldown_curve")
	assert_gt(float(curve.get("haste_base", 0.0)), 0.0, "冷卻曲線的基準 > 0")
	var taken: Dictionary = GameData.get_balance_section("damage_taken")
	assert_between(float(taken.get("reduction_cap", -1.0)), 0.0, 1.0, "百分比減傷上限在 0～1")
	assert_gte(float(taken.get("min_damage", -1.0)), 0.0, "承傷最低值不為負")
	var run_level: Dictionary = GameData.get_balance_section("run_level")
	assert_gte(float(run_level.get("damage_per_level", -1.0)), 0.0, "本局每級傷害加成不為負")
	assert_gte(float(run_level.get("hp_per_level", -1.0)), 0.0, "本局每級最大 HP 加成不為負")
	assert_between(float(run_level.get("heal_ratio", -1.0)), 0.0, 1.0, "升級回復比例在 0～1")


## 閘門本身：寫錯的算式都要被抓到。
func test_check_catches_bad_formulas() -> void:
	var inputs: Dictionary[String, Array] = {
		"parse": ["value"],
		"unknown": ["value"],
		"ternary": ["value"],
		"comparison": ["value"],
		"infinite": ["value"],
		"missing": ["value"],
		"good": ["value"],
	}
	var section: Dictionary = {
		"parse": "value +",
		"unknown": "valu * 2",
		"ternary": "value if value > 1 else 2",
		"comparison": "value > 1",
		"infinite": "1.0 / (value - value)",
		"good": "floor(value / 4) + min(value, 2)",
	}
	var problems: PackedStringArray = FormulaSet.check(section, inputs, {"value": 10.0})
	assert_eq(problems.size(), 6, "六條有問題：%s" % ", ".join(problems))
	for id: String in ["parse", "unknown", "ternary", "comparison", "infinite", "missing"]:
		var found: bool = false
		for problem: String in problems:
			found = found or problem.begins_with(id + ": ")
		assert_true(found, "抓到 %s" % id)
	var formulas: FormulaSet = FormulaSet.new(section, inputs, "test")
	assert_eq(formulas.evaluate("good", [10]), 4.0, "整數輸入轉成浮點數：floor(10 / 4) + 2")
	assert_false(formulas.has("parse"), "解析失敗的算式不能用")
