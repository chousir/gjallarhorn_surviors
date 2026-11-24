class_name FormulaSet
extends RefCounted
## 寫在資料檔的算式（data/stats/attributes.json；寫法見 data/README.md「算式」）。
## 每條算式用 Godot 的 Expression 解析一次並快取（同一段文字只解析一次）；
## 算出來的值由呼叫端快取（CharacterStats 在素質或裝備變動時才重算），不在每一下傷害時計算。
##
## 兩組算式：
## - 加點（平衡區段 attributes）：point_cost、points_per_level。
## - 角色數值（平衡區段 attribute_formulas）：每條都可以用六項素質（ATTRIBUTE_NAMES），
##   再加上各自的輸入（CHARACTER_INPUTS）。
## 輸入一律轉成浮點數再計算（Expression 的兩個整數相除是整數除法）。
## 解析失敗的算式記在 errors；計算時才遇到錯誤（缺算式、結果不是有限數字）就 push_error、回傳 0。
## 不依賴場景樹。

const ATTRIBUTES_SECTION: String = "attributes"
const CHARACTER_SECTION: String = "attribute_formulas"
## 六項素質在算式裡的名稱，順序對應 StatIds.ATTRIBUTES。
## 不用 str、int：它們是內建函式名，Expression 會解析失敗。
const ATTRIBUTE_NAMES: Array[String] = [
	"strength", "agility", "vitality", "intelligence", "dexterity", "luck"
]
## 加點算式的輸入名。
const ALLOCATION_INPUTS: Dictionary[String, Array] = {
	"point_cost": ["value"],
	"points_per_level": ["level"],
}
## 角色數值算式在六項素質之外的輸入名（依序接在六項素質後面）。
const CHARACTER_INPUTS: Dictionary[String, Array] = {
	"atk_melee": ["equipment_atk"],
	"atk_ranged": ["equipment_atk"],
	"matk": ["equipment_matk"],
	"haste": ["bonus"],
	"crit_rate": ["bonus"],
	"double_cast_rate": ["bonus"],
	"evasion_rate": ["bonus"],
	"max_hp": ["class_base", "class_growth", "base_level", "flat_bonus", "hp_pct_bonus"],
	"regen": ["bonus"],
	"heal_multiplier": [],
	"attack_interval": ["weapon_interval", "haste"],
	"cast_time_single": ["base_cast", "cast_speed"],
	"cast_time_area": ["base_cast", "cast_speed"],
}

## 算式文字 + 輸入名 → 解析好的 Expression（所有 FormulaSet 共用）。
static var _parsed: Dictionary[String, Expression] = {}

## 解析失敗或缺少的算式：「算式 ID：原因」。
var errors: PackedStringArray = []
var _expressions: Dictionary[String, Expression] = {}
var _section_name: String = ""


## section：平衡區段的內容（算式 ID → 文字）；inputs：算式 ID → 輸入名。
func _init(section: Dictionary, inputs: Dictionary[String, Array], section_name: String) -> void:
	_section_name = section_name
	for id: String in inputs:
		var text: Variant = section.get(id)
		if not text is String or (text as String).strip_edges().is_empty():
			errors.append("%s: missing" % id)
			continue
		var names: PackedStringArray = PackedStringArray(inputs[id])
		var expression: Expression = _parse(text, names)
		if expression == null:
			errors.append("%s: %s" % [id, _parse_error(text, names)])
			continue
		_expressions[id] = expression


## 加點算式（平衡區段 attributes 的 point_cost、points_per_level）。
static func for_allocation(config: Dictionary) -> FormulaSet:
	return FormulaSet.new(config, ALLOCATION_INPUTS, ATTRIBUTES_SECTION)


## 角色數值算式（平衡區段 attribute_formulas）。balance：平衡區段的全部內容。
static func for_character(balance: Dictionary) -> FormulaSet:
	var section: Variant = balance.get(CHARACTER_SECTION, {})
	return FormulaSet.new(
		section if section is Dictionary else {}, character_inputs(), CHARACTER_SECTION
	)


## 角色數值算式的完整輸入名（六項素質 + 各自的輸入）。
static func character_inputs() -> Dictionary[String, Array]:
	var result: Dictionary[String, Array] = {}
	for id: String in CHARACTER_INPUTS:
		var names: Array = ATTRIBUTE_NAMES.duplicate()
		names.append_array(CHARACTER_INPUTS[id])
		result[id] = names
	return result


func has(id: String) -> bool:
	return _expressions.has(id)


## 計算一條算式。inputs 依該算式輸入名的順序；整數會先轉成浮點數。
func evaluate(id: String, inputs: Array) -> float:
	var expression: Expression = _expressions.get(id)
	if expression == null:
		push_error("[FormulaSet] %s.%s 沒有可用的算式" % [_section_name, id])
		return 0.0
	var values: Array = []
	values.resize(inputs.size())
	for i: int in inputs.size():
		values[i] = float(inputs[i])
	var result: Variant = expression.execute(values, null, false)
	var problem: String = _result_problem(expression, result)
	if not problem.is_empty():
		push_error("[FormulaSet] %s.%s 計算失敗：%s" % [_section_name, id, problem])
		return 0.0
	return float(result)


## 資料閘門用：檢查一組算式。每條都要能解析、只用到已知的輸入名（用 sample 代入實際計算）、
## 算出有限的數字；不能用 if（Expression 的三元運算結果不可靠）。回傳問題清單（空 = 沒問題）。
static func check(
	section: Dictionary, inputs: Dictionary[String, Array], sample: Dictionary
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for id: String in inputs:
		var text: Variant = section.get(id)
		if not text is String:
			problems.append("%s: missing" % id)
			continue
		if (" %s " % text).contains(" if "):
			problems.append("%s: if is not supported" % id)
			continue
		var names: PackedStringArray = PackedStringArray(inputs[id])
		var expression: Expression = Expression.new()
		if expression.parse(text, names) != OK:
			problems.append("%s: %s" % [id, expression.get_error_text()])
			continue
		var values: Array = []
		for input_name: String in names:
			values.append(float(sample.get(input_name, 1.0)))
		var problem: String = _result_problem(expression, expression.execute(values, null, false))
		if not problem.is_empty():
			problems.append("%s: %s" % [id, problem])
	return problems


static func _parse(text: String, names: PackedStringArray) -> Expression:
	var key: String = "%s|%s" % [text, ",".join(names)]
	if _parsed.has(key):
		return _parsed[key]
	var expression: Expression = Expression.new()
	if expression.parse(text, names) != OK:
		return null
	_parsed[key] = expression
	return expression


static func _parse_error(text: String, names: PackedStringArray) -> String:
	var expression: Expression = Expression.new()
	expression.parse(text, names)
	return expression.get_error_text()


static func _result_problem(expression: Expression, result: Variant) -> String:
	if expression.has_execute_failed():
		return expression.get_error_text()
	if not (result is float or result is int):
		return "result is %s, not a number" % type_string(typeof(result))
	if not is_finite(float(result)):
		return "result is not finite"
	return ""
