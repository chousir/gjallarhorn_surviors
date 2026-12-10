extends SceneTree
## 調參工作台（tools/balance_workbench.html）的兩個資料檔。頁面用 file:// 開，不能 fetch，所以資料
## 包成 <script> 載入的 .js：
## - tools/workbench/wb_data.js：data/ 每個 JSON 的原文、docs/schema/ 的原文、翻譯表。資料改了要重產
##   （頁面也有「讀取 data 資料夾」按鈕，可以不重產直接讀最新的 JSON）。
## - tools/workbench/wb_golden.js：黃金向量。用這裡寫死的固定參數組呼叫遊戲的公式（Curves、Formulas、
##   QualityModel、EffectiveAttributes、FormulaSet）算出，不讀 data/，所以改資料不會讓它過時；
##   改公式程式才會。node 的 tools/workbench/test_wb.js 拿它比對 JS 鏡像（wb_formulas.js）。
##   錨點 tests/fixtures/balance_anchors.json 也一起放進來（頁面的錨點燈號讀這裡）。
## 用法：
##   Godot --headless --path . --script res://tools/build_workbench.gd
##     兩個都產生。
##   Godot --headless --path . --script res://tools/build_workbench.gd -- --check=1
##     只檢查 wb_golden.js 與 wb_data.js 是不是最新（不一致時 push_error、離開碼 1；check.ps1 會跑）。

const DATA_DIR: String = "res://data"
const SCHEMA_DIR: String = "res://docs/schema"
const STRINGS_PATH: String = "res://data/strings/zh_TW.csv"
const ANCHORS_PATH: String = "res://tests/fixtures/balance_anchors.json"
const DATA_OUT: String = "res://tools/workbench/wb_data.js"
const GOLDEN_OUT: String = "res://tools/workbench/wb_golden.js"
const SKIP_DIRS: PackedStringArray = ["strings"]
const HEADER: String = "// 由 tools/build_workbench.gd 產生，不要手改。\n"

## 每種曲線的參數組。新增曲線種類卻沒有在這裡加參數組時會報錯（JS 鏡像也要跟著加）。
const CURVE_PARAMS: Dictionary = {
	"linear": [{}],
	"soft_cap":
	[
		{"threshold": 0.7, "cap": 2.0},
		{"threshold": 50.0, "cap": 150.0},
		{"threshold": 1.0, "cap": 0.5},
		{"threshold": 0.0, "cap": 1.0},
	],
	"hyperbolic": [{"cap": 2.0}, {"cap": 0.5}, {"cap": 0.0}],
	"ratio": [{"constant": 80.0}, {"constant": 100.0}, {"constant": 0.0}],
	"inverse": [{"base": 100.0}, {"base": 50.0}, {"base": 0.0}],
	"saturating":
	[{"cap": 0.25, "half": 20.0}, {"cap": 1.0, "half": 0.0}, {"cap": 0.0, "half": 5.0}],
	"halving":
	[
		{"base": 0.5, "floor": 0.01},
		{"base": 0.8, "floor": 0.0},
		{"base": 1.5, "floor": 0.2},
		{"base": -0.5, "floor": 0.05},
	],
	"grace_linear":
	[
		{"grace": 4.0, "step": 0.2, "floor": 0.1},
		{"grace": 0.0, "step": 0.5, "floor": 0.0},
		{"grace": 2.0, "step": -0.3, "floor": 0.2},
		{"grace": 4.0, "step": 0.2, "floor": 1.5},
	],
}
const CURVE_INPUTS: Array = [
	-1.0e13,
	-999999.0,
	-5.0,
	-1.0,
	-0.5,
	0.0,
	0.1,
	0.5,
	0.69,
	0.7,
	0.71,
	1.0,
	1.33,
	2.0,
	3.0,
	20.0,
	49.0,
	50.0,
	51.0,
	66.33,
	67.0,
	100.0,
	150.0,
	300.0,
	999999.0,
	1.0e13
]
## 角色數值的算式樣本：輸入名、算式、幾組輸入。含整數字面值的除法（Godot 是整數除法）、
## min／max 回傳勝出那個參數的型別、round 的 0.5 遠離零等 Expression 的細節。
const FORMULA_CASES: Array = [
	["equipment_atk + 3 * strength", ["equipment_atk", "strength"], [[40, 13], [0, 99]]],
	["0.67 * agility + bonus", ["agility", "bonus"], [[99, 0], [4, 12.5]]],
	[
		"max(0.2, weapon_interval * 100 / (100 + (haste + 0.17 * dexterity)))",
		["weapon_interval", "haste", "dexterity"],
		[[1.0, 0, 1], [1.2, 66.33, 99], [0.5, 900, 99]],
	],
	[
		"base_cast * max(0.0, 1 - dexterity / 100) * 100 / (100 + cast_speed)",
		["base_cast", "dexterity", "cast_speed"],
		[[0.5, 30, 0], [1.0, 120, 50]],
	],
	[
		"(class_base + class_growth * base_level + flat_bonus) * (1 + 0.02 * vitality + hp_pct_bonus)",
		["class_base", "class_growth", "base_level", "flat_bonus", "vitality", "hp_pct_bonus"],
		[[100, 5, 1, 0, 7, 0], [80, 4, 50, 25, 60, 0.15]],
	],
	["floor((value - 1) / 10) + 2", ["value"], [[1], [10], [11], [99]]],
	["floor(level / 5) + 3", ["level"], [[1], [5], [99]]],
	["7 / 2 + x", ["x"], [[0], [0.5]]],
	["7 % 3 + x", ["x"], [[0], [1.5]]],
	["-x + 2 * -3", ["x"], [[1.5], [-4]]],
	["pow(x, 2) + sqrt(abs(x))", ["x"], [[2], [-9]]],
	["clamp(x, 0, 10) / 4", ["x"], [[-1], [5], [12]]],
	["round(x) + round(-x)", ["x"], [[2.5], [0.49], [-1.5]]],
	["min(x, 3, 5) + max(x, 3, 5)", ["x"], [[1], [4], [9]]],
	["max(1, 2) / 4 + x * 0", ["x"], [[1]]],
	["max(1, 2.5) / 2 + x * 0", ["x"], [[1]]],
	["ceil(x) + floor(-x)", ["x"], [[1.2], [-1.2]]],
	["minf(x, 1) + maxf(x, 2) + clampf(x, 0.5, 1.5)", ["x"], [[0.2], [3]]],
	["floor(7 / 2) + ceil(9 / 4) + abs(-3) + x", ["x"], [[0]]],
	["sign(x) + signf(x) + fmod(x, 3) + exp(x * 0) + log(x * x + 1)", ["x"], [[2.5], [-7]]],
	["PI * x + TAU", ["x"], [[1]]],
	["(x + 1) * (x - 1) / 4 - 10 / 4 + 10.0 / 4", ["x"], [[3]]],
]

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var check: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--check" or argument.begins_with("--check="):
			check = argument != "--check=0"
	quit(_run(check))
	return true


func _run(check: bool) -> int:
	var golden: String = golden_text()
	if golden.is_empty():
		return 1
	if check:
		var stale: PackedStringArray = []
		for pair: Array in [[GOLDEN_OUT, golden], [DATA_OUT, data_text()]]:
			var current: String = FileAccess.get_file_as_string(pair[0]).replace("\r\n", "\n")
			if current != pair[1]:
				stale.append(pair[0])
		if not stale.is_empty():
			push_error(
				"[build_workbench] %s 不是最新的：資料、公式程式或錨點改過了，請重跑 build_workbench.gd" % "、".join(stale)
			)
			return 1
		print("[build_workbench] FINISHED wb_golden.js、wb_data.js 是最新的")
		return 0
	var ok: bool = _write(GOLDEN_OUT, golden) and _write(DATA_OUT, data_text())
	print("[build_workbench] FINISHED 產生 %s、%s" % [DATA_OUT, GOLDEN_OUT])
	return 0 if ok else 1


# ==== wb_golden.js ====


static func golden_text() -> String:
	var anchors: Variant = JSON.parse_string(FileAccess.get_file_as_string(ANCHORS_PATH))
	if not anchors is Dictionary:
		push_error("[build_workbench] 讀不到錨點：%s" % ANCHORS_PATH)
		return ""
	var curves: Array = _golden_curves()
	if curves.is_empty():
		return ""
	var golden: Dictionary = {
		"curves": curves,
		"damage_taken": _golden_damage(),
		"quality": _golden_quality(),
		"upgrades": _golden_upgrades(),
		"cooldown": _golden_cooldown(),
		"effective_attributes": _golden_attributes(),
		"formulas": _golden_formulas(),
		"card_drop": _golden_card_drop(),
		"element_damage": _golden_element_damage(),
		"attack_pct": _golden_attack_pct(),
		"crit_overflow": _golden_crit_overflow(),
		"anchors": anchors,
	}
	return _module("WB_GOLDEN", JSON.stringify(golden, "\t", true, true))


static func _golden_curves() -> Array:
	var result: Array = []
	for type: String in Curves.TYPES:
		if not CURVE_PARAMS.has(type):
			push_error("[build_workbench] 曲線種類 %s 沒有黃金向量的參數組" % type)
			return []
		for params: Dictionary in CURVE_PARAMS[type]:
			var definition: Dictionary = params.duplicate()
			definition["type"] = type
			var inputs: Array = CURVE_INPUTS.duplicate()
			inputs.append_array([NAN, INF, -INF])
			var outputs: Array = []
			for x: float in inputs:
				outputs.append(_number(Curves.apply(definition, x)))
			result.append(
				{"definition": definition, "inputs": _numbers(inputs), "outputs": outputs}
			)
	return result


static func _golden_damage() -> Array:
	var result: Array = []
	for rounding: String in [StatCaps.ROUNDING_NONE, StatCaps.ROUNDING_ROUND]:
		for raw: float in [1.0, 2.5, 55.5, 80.0, 1000.0]:
			for armor: float in [0.0, 4.0, 100.0]:
				for reduction: float in [-0.1, 0.1, 0.9]:
					for def_pct: float in [0.0, 0.2, 1.5]:
						for minimum: float in [0.0, 1.0]:
							var args: Array = [
								raw, armor, reduction, def_pct, 0.6, minimum, rounding
							]
							var hit: float = Formulas.damage_taken(
								raw, armor, reduction, def_pct, 0.6, minimum, rounding
							)
							result.append({"args": args, "hit": hit})
	# 種族與屬性抗性（在扣護甲之前；含負值與超過 1 的夾取）。
	for race: float in [-0.2, 0.25, 0.5, 1.5]:
		for element: float in [0.0, 0.3]:
			for raw: float in [10.0, 50.0]:
				var args: Array = [
					raw, 10.0, 0.1, 0.2, 0.6, 1.0, StatCaps.ROUNDING_ROUND, race, element
				]
				var hit: float = Formulas.damage_taken(
					raw, 10.0, 0.1, 0.2, 0.6, 1.0, StatCaps.ROUNDING_ROUND, race, element
				)
				result.append({"args": args, "hit": hit})
	for evasion: float in [-0.2, 0.0, 0.05, 0.5, 1.2]:
		var average: float = Formulas.average_damage_taken(55.0, evasion)
		result.append({"average_args": [55.0, evasion], "average": average})
	return result


static func _golden_quality() -> Array:
	var configs: Array = [
		{"quality_base": [54.4, 24.7, 12.9, 6.5, 1.5], "discovery_model": "exponential"},
		{
			"quality_base": [50.0, 28.0, 15.0, 6.0, 1.0],
			"discovery_model": "shift",
			"quality_shift_per_10pct": 5.0,
			"quality_shift_split": [2.0, 1.5, 1.0, 0.5],
		},
	]
	var result: Array = []
	for config: Dictionary in configs:
		for discovery: float in [NAN, -1.0, 0.0, 0.1, 0.5, 1.0, 3.0, 100.0]:
			var weights: PackedFloat32Array = QualityModel.weights(config, discovery)
			var excluded: Array = []
			for min_quality: int in [1, 2]:
				excluded.append(Array(QualityModel.without_below(weights, min_quality)))
			(
				result
				. append(
					{
						"config": config,
						"discovery": _number(discovery),
						"weights": Array(weights),
						"without_below_1_2": excluded,
					}
				)
			)
	return result


static func _golden_upgrades() -> Array:
	var result: Array = []
	for mode: String in [
		QualityModel.LEGENDARY_DUAL,
		QualityModel.LEGENDARY_MULTIPLIER_3X,
		QualityModel.LEGENDARY_NONE
	]:
		var config: Dictionary = {
			"upgrade_multipliers": [1.0, 1.25, 1.5, 2.0, 3.0],
			"integer_upgrades": [1, 1, 1, 2, 3],
			"legendary_upgrade_mode": mode,
		}
		for quality: int in [-1, 0, 1, 2, 3, 4, 5]:
			(
				result
				. append(
					{
						"config": config,
						"quality": quality,
						"factor": QualityModel.upgrade_factor(config, quality),
						"integer": QualityModel.integer_upgrade(config, quality),
					}
				)
			)
	return result


static func _golden_cooldown() -> Array:
	var result: Array = []
	var curve: Dictionary = {"type": Curves.TYPE_INVERSE, "base": 100.0}
	for base_cooldown: float in [1.0, 3.5, 12.0]:
		for haste: float in [0.0, 66.33, 300.0]:
			for points: float in [0.0, 6.0, 30.0]:
				(
					result
					. append(
						{
							"args": [base_cooldown, haste, points],
							"pooled": Formulas.pooled_cooldown(base_cooldown, haste, points, curve),
							"separate":
							Formulas.actual_cooldown(
								base_cooldown, haste, 100.0, points, 0.25, 20.0
							),
						}
					)
				)
	return result


static func _golden_attributes() -> Array:
	var curves: Array = [
		{"type": Curves.TYPE_LINEAR},
		{"type": Curves.TYPE_SOFT_CAP, "threshold": 50.0, "cap": 150.0, "source": "total"},
		{"type": Curves.TYPE_SOFT_CAP, "threshold": 50.0, "cap": 150.0, "source": "allocated"},
		{"type": Curves.TYPE_SOFT_CAP, "threshold": 10.0, "cap": 30.0, "source": "allocated"},
		{"type": Curves.TYPE_HYPERBOLIC, "cap": 80.0},
	]
	var result: Array = []
	for curve: Dictionary in curves:
		for allocated: float in [0.0, 30.0, 49.0, 50.0, 51.0, 99.0, 120.0]:
			for bonus: float in [0.0, 10.0, 40.0]:
				var block: StatBlock = StatBlock.new()
				block.add_modifier(
					Modifier.flat(StatIds.STR, allocated, "attr", Modifier.SourceKind.ATTRIBUTE)
				)
				block.add_modifier(
					Modifier.flat(StatIds.STR, bonus, "gear", Modifier.SourceKind.EQUIPMENT)
				)
				var value: float = EffectiveAttributes.value(block, StatIds.STR, curve)
				result.append(
					{"curve": curve, "allocated": allocated, "bonus": bonus, "value": value}
				)
	return result


static func _golden_element_damage() -> Array:
	var result: Array = []
	for chart: float in [0.5, 1.0, 1.5]:
		for race: float in [0.0, 0.15]:
			for rank: float in [0.0, 0.1]:
				for element: float in [0.0, 0.2, -0.1]:
					var args: Array = [chart, race, rank, element]
					var value: float = Formulas.element_damage_multiplier(
						chart, race, rank, element
					)
					result.append({"args": args, "value": value})
	return result


static func _golden_attack_pct() -> Array:
	var result: Array = []
	for value: float in [0.0, 90.0, 115.5]:
		for pct: float in [0.0, 0.03, 0.125]:
			result.append({"args": [value, pct], "value": Formulas.attack_with_pct(value, pct)})
	return result


static func _golden_crit_overflow() -> Array:
	var result: Array = []
	for crit_damage: float in [1.5, 2.1]:
		for raw: float in [-0.1, 0.4, 1.0, 1.3, 2.45]:
			for ratio: float in [0.0, 1.5]:
				var args: Array = [crit_damage, raw, ratio]
				var value: float = Formulas.crit_damage_with_overflow(crit_damage, raw, ratio)
				var rate: float = Formulas.effective_crit_rate(raw)
				result.append({"args": args, "value": value, "rate": rate})
	return result


static func _golden_card_drop() -> Array:
	var result: Array = []
	for base: float in [0.0001, 0.005, 0.01]:
		for loot_bonus: float in [0.0, 0.6, 1.0]:
			for discovery: float in [-1.0, 0.0, 0.3, 1.0, 3.0]:
				for cap: float in [0.0, 0.5, 1.0]:
					var args: Array = [base, loot_bonus, discovery, cap]
					(
						result
						. append(
							{
								"args": args,
								"value":
								Formulas.card_drop_chance(base, loot_bonus, discovery, cap),
							}
						)
					)
	return result


static func _golden_formulas() -> Array:
	var result: Array = []
	for case: Array in FORMULA_CASES:
		var text: String = case[0]
		var names: Array = case[1]
		var formulas: FormulaSet = FormulaSet.new({"f": text}, {"f": names}, "golden")
		if not formulas.errors.is_empty():
			push_error("[build_workbench] 算式樣本解析失敗：%s %s" % [text, formulas.errors])
			continue
		for inputs: Array in case[2]:
			(
				result
				. append(
					{
						"text": text,
						"names": names,
						"inputs": inputs,
						"value": formulas.evaluate("f", inputs),
					}
				)
			)
	return result


# ==== wb_data.js ====


static func data_text() -> String:
	var files: Dictionary = {}
	_collect(DATA_DIR, files)
	var schemas: Dictionary = {}
	for file: String in DirAccess.get_files_at(SCHEMA_DIR):
		if file.ends_with(".json"):
			schemas["docs/schema/" + file] = _read(SCHEMA_DIR.path_join(file))
	var data: Dictionary = {"files": files, "schemas": schemas, "strings": _strings()}
	return _module("WB_DATA", JSON.stringify(data, "", true))


static func _collect(dir: String, files: Dictionary) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".json"):
			var path: String = dir.path_join(file)
			files[path.trim_prefix("res://")] = _read(path)
	for sub: String in DirAccess.get_directories_at(dir):
		if not SKIP_DIRS.has(sub):
			_collect(dir.path_join(sub), files)


static func _strings() -> Dictionary:
	var result: Dictionary = {}
	var file: FileAccess = FileAccess.open(STRINGS_PATH, FileAccess.READ)
	if file == null:
		push_error("[build_workbench] 讀不到翻譯表：%s" % STRINGS_PATH)
		return result
	file.get_csv_line()
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2 and not row[0].is_empty():
			result[row[0]] = row[1]
	return result


# ==== 共用 ====


## 非有限數字在 JSON 裡寫成字串（"nan"、"inf"、"-inf"），JS 端再轉回。
static func _number(x: float) -> Variant:
	if is_nan(x):
		return "nan"
	if is_inf(x):
		return "inf" if x > 0.0 else "-inf"
	return x


static func _numbers(values: Array) -> Array:
	var result: Array = []
	for x: float in values:
		result.append(_number(x))
	return result


## 頁面用 <script> 載入（全域變數），node 用 require（module.exports）。
static func _module(name: String, json: String) -> String:
	return (
		HEADER
		+ "var %s = %s;\n" % [name, json]
		+ 'if (typeof module !== "undefined") {\n\tmodule.exports = %s;\n}\n' % name
	)


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r\n", "\n")


static func _write(path: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("[build_workbench] 寫不進 %s" % path)
		return false
	file.store_string(text)
	file.close()
	return true
