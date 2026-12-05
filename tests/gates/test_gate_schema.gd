extends GutTest
## 閘門：資料檔符合 docs/schema/ 的 JSON Schema（讀現行資料）。
## - 每個 schema 用 x-data 列出它管的資料檔（相對專案根目錄，可用 * 萬用字元），每一條都要對到檔案。
## - 對到的檔逐一驗證：型別、enum、範圍、必要欄位、不得有未記載的欄位（additionalProperties: false）。
## - schema 的每個欄位都要有 description（調參指南由它產生）。
## - 數值核心的資料檔（CORE_FILES）一定要有 schema。
## - 技能的跨欄位規則：skill_type = tags[0]；damage_category 和 scaling 一致，不造成傷害的是 none。
##   格式範例 tests/fixtures/skill_examples/ 也要符合技能的 schema 與這些規則。
## 驗證器在 schema_checks.gd。

const SchemaChecks = preload("res://tests/gates/schema_checks.gd")
const SCHEMA_DIR: String = "res://docs/schema"
const SCHEMA_SUFFIX: String = ".schema.json"
const DATA_KEY: String = "x-data"
const DATA_ROOT: String = "res://data"
## 一定要有 schema 的資料檔（數值核心；相對專案根目錄）。
const CORE_FILES: PackedStringArray = [
	"data/stats/curves.json",
	"data/stats/attributes.json",
	"data/stats/combat.json",
	"data/stats/quality.json",
	"data/draft/level_up.json",
	"data/draft/gods.json",
	"data/draft/run_items.json",
	"data/economy/loot.json",
	"data/equipment/affixes.json",
	"data/equipment/weapons.json",
	"data/economy/potions.json",
	"data/progression/levels.json",
	"data/world/director.json",
	"data/economy/refine.json",
	"data/economy/trader.json",
	"data/draft/privileges.json",
	"data/engine/camera.json",
	"data/combat/elements.json",
	"data/monsters/statuses.json",
	"data/monsters/abilities.json",
]
const LEVEL_UP_PATH: String = "res://data/draft/level_up.json"
## 升級卡詞條的 scale → 這種尺度一定要有的欄位。
const SCALE_FIELDS: Dictionary = {
	"linear": ["min", "max"],
	"multiplier": ["base"],
	"integer": [],
}
const SKILLS_PATTERN: String = "data/skills/*/*.json"
const SKILL_SCHEMA_PATH: String = "res://docs/schema/skill.schema.json"
## 技能的格式範例：不在 data/ 底下，另外驗證。
const SKILL_EXAMPLES_DIR: String = "res://tests/fixtures/skill_examples"
const SKILL_EXAMPLES: PackedStringArray = ["ex_spell_blade", "ex_sword_dance"]
## scaling → damage_category（S1.7-07；不造成傷害的技能是 none）。
const CATEGORY_BY_SCALING: Dictionary[String, String] = {
	"atk": "physical", "matk": "magical", "hybrid": "both"
}
const CATEGORY_NONE: String = "none"
const SAMPLE_SCHEMA: Dictionary = {
	"type": "object",
	"required": ["id", "rate"],
	"additionalProperties": false,
	"properties":
	{
		"id": {"type": "string", "description": "ID"},
		"rate": {"type": "number", "minimum": 0, "maximum": 1, "description": "機率"},
		"kind": {"enum": ["a", "b"], "description": "種類"},
		"count": {"type": "integer", "description": "個數"},
		"list":
		{
			"type": "array",
			"maxItems": 2,
			"items": {"$ref": "#/definitions/tag"},
			"description": "清單"
		},
		"map": {"type": "object", "additionalProperties": {"type": "number"}, "description": "對照"},
	},
	"definitions": {"tag": {"type": "string", "enum": ["x", "y"]}},
}

# --- 自我測試 ---


func test_self_check_accepts_good_sample() -> void:
	var good: Dictionary = {
		"_doc": "說明",
		"id": "a",
		"rate": 0.5,
		"kind": "b",
		"count": 3.0,
		"list": ["x", "y"],
		"map": {"p": 1, "q": 2.5},
	}
	assert_eq(SchemaChecks.validate(good, SAMPLE_SCHEMA, SAMPLE_SCHEMA), PackedStringArray())


func test_self_check_blocks_bad_samples() -> void:
	var cases: Array[Dictionary] = [
		{"id": "a"},
		{"id": 1, "rate": 0.5},
		{"id": "a", "rate": 1.5},
		{"id": "a", "rate": -0.1},
		{"id": "a", "rate": 0.5, "kind": "c"},
		{"id": "a", "rate": 0.5, "count": 1.5},
		{"id": "a", "rate": 0.5, "list": ["x", "z"]},
		{"id": "a", "rate": 0.5, "list": ["x", "y", "x"]},
		{"id": "a", "rate": 0.5, "map": {"p": "1"}},
		{"id": "a", "rate": 0.5, "extra": true},
		{"id": "a", "rate": 0.5, "_doc": 3},
	]
	for sample: Dictionary in cases:
		var problems: PackedStringArray = SchemaChecks.validate(
			sample, SAMPLE_SCHEMA, SAMPLE_SCHEMA
		)
		assert_eq(problems.size(), 1, "%s 擋下一個問題：%s" % [sample, problems])


func test_self_check_missing_ref_and_description() -> void:
	var broken: Dictionary = {
		"type": "object",
		"properties":
		{"a": {"type": "number"}, "b": {"$ref": "#/definitions/none", "description": "b"}},
	}
	var problems: PackedStringArray = SchemaChecks.undocumented(broken, broken)
	assert_eq(problems.size(), 2, "缺 description 與找不到的 $ref：%s" % problems)
	assert_false(SchemaChecks.validate({"b": 1}, broken, broken).is_empty(), "驗證時也報 $ref")
	assert_eq(SchemaChecks.undocumented(SAMPLE_SCHEMA, SAMPLE_SCHEMA), PackedStringArray())


# --- 實際檢查 ---


func test_schemas_are_documented_and_match_files() -> void:
	var schemas: Dictionary = _schemas()
	assert_gt(schemas.size(), 0, "docs/schema/ 有 schema")
	for name: String in schemas:
		var schema: Dictionary = schemas[name]
		assert_eq(SchemaChecks.undocumented(schema, schema), PackedStringArray(), "%s 的寫法" % name)
		var patterns: Variant = schema.get(DATA_KEY, [])
		assert_true(patterns is Array and not (patterns as Array).is_empty(), "%s 有 x-data" % name)
		for pattern: Variant in patterns if patterns is Array else []:
			assert_false(_matching(str(pattern)).is_empty(), "%s 的 %s 對到檔案" % [name, pattern])


func test_data_files_match_schemas() -> void:
	var schemas: Dictionary = _schemas()
	for name: String in schemas:
		var schema: Dictionary = schemas[name]
		for pattern: Variant in schema.get(DATA_KEY, []):
			for path: String in _matching(str(pattern)):
				var data: Dictionary = DataLoader.load_json_dictionary(path)
				var problems: PackedStringArray = SchemaChecks.validate(data, schema, schema, path)
				assert_true(problems.is_empty(), "%s：\n%s" % [path, "\n".join(problems)])


func test_core_files_have_schemas() -> void:
	var covered: Dictionary = {}
	for schema: Dictionary in _schemas().values():
		for pattern: Variant in schema.get(DATA_KEY, []):
			for path: String in _matching(str(pattern)):
				covered[path] = true
	var required: PackedStringArray = CORE_FILES.duplicate()
	required.append_array(_relative_all(_matching(SKILLS_PATTERN)))
	for relative: String in required:
		assert_true(covered.has("res://" + relative), "%s 有 schema" % relative)


## 技能的跨欄位規則（SX-28）。enum 本身由 schema 檢查。
func test_skill_explicit_fields_are_consistent() -> void:
	var skills: PackedStringArray = _matching(SKILLS_PATTERN)
	assert_gt(skills.size(), 0, "有技能檔")
	_check_explicit_fields(skills)


## 格式範例（tests/fixtures/skill_examples/：劍舞、法師混合技；不進遊戲）符合技能的 schema 與跨欄位規則。
func test_skill_examples_are_valid() -> void:
	var schema: Dictionary = DataLoader.load_json_dictionary(SKILL_SCHEMA_PATH)
	var paths: PackedStringArray = []
	for file: String in DirAccess.get_files_at(SKILL_EXAMPLES_DIR):
		if file.ends_with(".json"):
			paths.append(SKILL_EXAMPLES_DIR.path_join(file))
	assert_eq(paths.size(), SKILL_EXAMPLES.size(), "格式範例的數量")
	for example_id: String in SKILL_EXAMPLES:
		assert_has(paths, SKILL_EXAMPLES_DIR.path_join(example_id + ".json"), example_id)
	for path: String in paths:
		var data: Dictionary = DataLoader.load_json_dictionary(path)
		var problems: PackedStringArray = SchemaChecks.validate(data, schema, schema, path)
		assert_true(problems.is_empty(), "%s：\n%s" % [path, "\n".join(problems)])
	_check_explicit_fields(paths)
	var blade: Dictionary = DataLoader.load_json_dictionary(
		SKILL_EXAMPLES_DIR.path_join("ex_spell_blade.json")
	)
	assert_eq(str(blade.get("damage_category", "")), "both", "混合技是 both")
	var dance: Dictionary = DataLoader.load_json_dictionary(
		SKILL_EXAMPLES_DIR.path_join("ex_sword_dance.json")
	)
	var pulses: Array = (dance.get("params", {}) as Dictionary).get("pulses", [])
	var multipliers: Array = []
	for pulse: Variant in pulses:
		multipliers.append(float((pulse as Dictionary).get("multiplier", 0.0)))
	assert_eq(multipliers, [1.0, 0.8, 0.8], "劍舞三段的倍率")


func _check_explicit_fields(paths: PackedStringArray) -> void:
	for path: String in paths:
		var skill: Dictionary = DataLoader.load_json_dictionary(path)
		var skill_id: String = str(skill.get("id", path))
		var tags: Array = skill.get("tags", [])
		assert_false(tags.is_empty(), "%s 有標籤" % skill_id)
		if not tags.is_empty():
			assert_eq(
				str(skill.get("skill_type", "")), str(tags[0]), "%s：skill_type = tags[0]" % skill_id
			)
		var category: String = str(skill.get("damage_category", ""))
		if float(skill.get("base_multiplier", 0.0)) <= 0.0:
			assert_eq(category, CATEGORY_NONE, "%s 不造成傷害：none" % skill_id)
		else:
			var expected: String = CATEGORY_BY_SCALING.get(str(skill.get("scaling", "")), "")
			assert_eq(category, expected, "%s：damage_category 和 scaling 一致" % skill_id)


## 升級卡詞條依 scale 要有對應的欄位（linear 要 min、max；multiplier 要 base）。
func test_affix_scale_fields() -> void:
	var level_up: Dictionary = DataLoader.load_json_dictionary(LEVEL_UP_PATH)
	var affixes: Array = level_up.get("affixes", [])
	assert_gt(affixes.size(), 0, "有升級卡詞條")
	for entry: Variant in affixes:
		var affix: Dictionary = entry
		var scale: String = str(affix.get("scale", ""))
		assert_true(SCALE_FIELDS.has(scale), "%s 的 scale 合法：%s" % [affix.get("id"), scale])
		for field: Variant in SCALE_FIELDS.get(scale, []):
			assert_true(affix.has(field), "%s（%s）有 %s" % [affix.get("id"), scale, field])


func _schemas() -> Dictionary:
	var result: Dictionary = {}
	for file: String in DirAccess.get_files_at(SCHEMA_DIR):
		if not file.ends_with(SCHEMA_SUFFIX):
			continue
		var schema: Dictionary = DataLoader.load_json_dictionary(SCHEMA_DIR.path_join(file))
		if not schema.is_empty():
			result[file] = schema
	return result


## 符合 pattern（相對專案根目錄、可用 *）的資料檔，res:// 路徑。
func _matching(pattern: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for path: String in DataLoader.list_json_files(DATA_ROOT):
		if path.match("res://" + pattern):
			result.append(path)
	return result


func _relative_all(paths: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	for path: String in paths:
		result.append(path.trim_prefix("res://"))
	return result
