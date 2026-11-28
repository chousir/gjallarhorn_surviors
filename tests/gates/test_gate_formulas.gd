extends GutTest
## 資料檔算式的閘門（data/stats/attributes.json，讀現行資料）：每條算式都能解析、只用到已知的輸入名、
## 用範例輸入算得出有限的數字；數值範圍合理（加點消耗 ≥ 1、最大 HP > 0、機率在 0～1……）。
## 也檢查留在程式裡的公式的係數（冷卻曲線、承傷、本局等級）、收益遞減曲線與上限表（curves.json），
## 以及搬進資料檔的規格值。

const SAMPLE_VALUE: float = 10.0
## curves 一定要有的曲線（程式會讀）。
const CURVE_KEYS: PackedStringArray = [
	"attribute", "cooldown", "def", "area", "attack_range", "move_speed", "exp_level"
]
const ROUNDING_MODES: PackedStringArray = ["none", "round"]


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
	var cooldown: Dictionary = _curves().get("cooldown", {})
	assert_gt(float(cooldown.get("base", 0.0)), 0.0, "冷卻曲線的基準 > 0")
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	assert_between(caps.limit(StatCaps.DAMAGE_REDUCTION), 0.0, 1.0, "百分比減傷上限在 0～1")
	assert_gte(caps.limit(StatCaps.MIN_DAMAGE_TAKEN), 0.0, "承傷最低值不為負")
	var run_level: Dictionary = GameData.get_balance_section("run_level")
	assert_gte(float(run_level.get("damage_per_level", -1.0)), 0.0, "本局每級傷害加成不為負")
	assert_gte(float(run_level.get("hp_per_level", -1.0)), 0.0, "本局每級最大 HP 加成不為負")
	assert_between(float(run_level.get("heal_ratio", -1.0)), 0.0, 1.0, "升級回復比例在 0～1")


## 收益遞減曲線（平衡區段 curves）：每條的種類是 Curves 認得的，參數是有限的數字；
## 輸入 0～很大都算得出有限值。上限表（caps）的數字不為負，damage_rounding 是 none 或 round。
func test_curves_and_caps() -> void:
	var curves: Dictionary = _curves()
	for key: String in CURVE_KEYS:
		assert_true(curves.has(key), "curves 有 %s" % key)
	for key: Variant in curves:
		var id: String = str(key)
		if id.begins_with("_") or id == "by_source":
			continue
		var definition: Variant = curves[key]
		assert_true(definition is Dictionary, "curves.%s 是物件" % id)
		if not definition is Dictionary:
			continue
		var type: String = str((definition as Dictionary).get("type", ""))
		assert_has(Curves.TYPES, type, "curves.%s 的種類" % id)
		for x: float in [0.0, 0.5, 1.0, 50.0, 1.0e6]:
			var y: float = Curves.apply(definition, x)
			assert_false(is_nan(y) or is_inf(y), "curves.%s(%s) 是有限數字" % [id, x])
	var caps: Dictionary = GameData.get_balance_section(StatCaps.SECTION)
	for key: Variant in caps:
		var value: Variant = caps[key]
		if str(key).begins_with("_") or str(key) == StatCaps.DAMAGE_ROUNDING:
			continue
		assert_true(value is float or value is int, "caps.%s 是數字" % key)
		assert_gte(float(value), 0.0, "caps.%s 不為負" % key)
	assert_has(
		ROUNDING_MODES, str(caps.get(StatCaps.DAMAGE_ROUNDING, "")), "caps.damage_rounding 的值"
	)


## 規格值（01-spec.md 標【規格】的數字）搬進資料檔後由這裡鎖住：要改請先改規格。
func test_spec_values_are_locked() -> void:
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	assert_almost_eq(caps.limit(StatCaps.PIERCE_CHANCE), 0.75, 1e-9, "貫穿上限 75%（S1.5-07）")
	assert_almost_eq(caps.limit(StatCaps.DAMAGE_REDUCTION), 0.6, 1e-9, "百分比減傷上限 60%（S1.7-10）")
	var meat: Dictionary = GameData.get_balance_section("meat")
	assert_almost_eq(float(meat.get("heal_ratio", 0.0)), 0.15, 1e-9, "烤肉回復 15%（S1.7-12）")
	assert_almost_eq(float(meat.get("heal_min", 0.0)), 30.0, 1e-9, "烤肉至少 30（S1.7-12）")
	var difficulty: Dictionary = GameData.get_balance_section("difficulty")
	assert_almost_eq(
		float(difficulty.get(DifficultySettings.LOOT_PER_SLIDER_KEY, 0.0)),
		0.2,
		1e-9,
		"滑桿每項戰利品 +20%（S1.8-03）"
	)
	var gear: Dictionary = GameData.get_balance_section("gear")
	assert_almost_eq(float(gear.get("base_tier_growth", 0.0)), 0.1, 1e-9, "裝備階級成長 10%（S1.9-02）")


func _curves() -> Dictionary:
	return GameData.get_balance_section("curves")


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
