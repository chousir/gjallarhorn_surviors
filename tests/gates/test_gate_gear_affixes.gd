extends GutTest
## 閘門：裝備附加能力（SX-39，phase-06g-gear-affixes.md）。讀現行資料；檢查邏輯在 gear_affix_rules.gd。
## - 行數表等於 [0,1,2,3,4]，長度等於品質數。
## - 每個武器系列與部位組的第 1～3 行都有池而且不空；盾牌沒有池；傳說池不空。
## - 每條詞條 stat／stats 擇一、min ≤ max、step > 0、數值是已知鍵或合法的目標鍵、target 合法；
##   同一個 ID 在各池與舊詞綴都是同一個數值（顯示文字共用 GEAR_AFFIX_<ID>），而且有顯示文字；
##   第 1 行的詞條另有名稱前綴 GEAR_PREFIX_<ID>（裝備名稱用第一條的前綴，02-naming.md）。
## - 每個武器基底有合法的 series，魔法系列 ⇔ 基礎數值是 MATK。
## - 傳說池（第 4 行）沒有增傷類。

const Rules = preload("res://tests/gates/gear_affix_rules.gd")
const STAT_IDS_PATH: String = "res://core/stats/stat_ids.gd"
const CSV_PATH: String = "res://data/strings/zh_TW.csv"
const CLASS_IDS: PackedStringArray = ["swordsman", "mage"]
const SLOTS: PackedStringArray = ["weapon", "head", "shield", "accessory"]

const GOOD_ENTRY: Dictionary = {"id": "hp", "stat": "hp_flat", "min": 10, "max": 25, "step": 1}


func _known_stats() -> PackedStringArray:
	var result: PackedStringArray = []
	var constants: Dictionary = (load(STAT_IDS_PATH) as Script).get_script_constant_map()
	for value: Variant in constants.values():
		if value is StringName:
			result.append(String(value))
	return result


func _targets() -> Dictionary:
	var races: PackedStringArray = PackedStringArray(GameData.balance.get("races", []))
	return {
		StatIds.DAMAGE_VS_PREFIX: races + EnemyManager.RANK_IDS,
		StatIds.DAMAGE_VS_ELEMENT_PREFIX: ElementIds.IDS,
		StatIds.RESIST_RACE_PREFIX: races,
		StatIds.RESIST_ELEMENT_PREFIX: ElementIds.IDS,
	}


## 只有一個部位組（head → armor）的最小樣本，每個池一條。
func _sample() -> Dictionary:
	var line: Array = [GOOD_ENTRY]
	return {
		"lines_by_quality": [0, 1, 2, 3, 4],
		"slot_groups": {"head": "armor", "accessory": "accessory"},
		"pools":
		{
			"melee": [line, line, line],
			"ranged": [line, line, line],
			"magic": [line, line, line],
			"armor": [line, line, line],
			"accessory": [line, line, line],
		},
		"legendary_pool": line,
	}


func test_self_check_lines() -> void:
	assert_eq(Rules.line_problems(_sample(), 5), PackedStringArray(), "好樣本")
	var bad: Dictionary = _sample()
	bad["lines_by_quality"] = [0, 1, 2, 3, 3]
	assert_eq(Rules.line_problems(bad, 5).size(), 1, "金色不是 4 行")
	assert_eq(Rules.line_problems(_sample(), 6).size(), 1, "長度和品質數不同")


func test_self_check_pools() -> void:
	assert_eq(Rules.pool_problems(_sample(), SLOTS, "weapon", "shield"), PackedStringArray(), "好樣本")
	var shield: Dictionary = _sample()
	shield["slot_groups"]["shield"] = "armor"
	assert_eq(Rules.pool_problems(shield, SLOTS, "weapon", "shield").size(), 1, "盾牌有池")
	var empty: Dictionary = _sample()
	empty["pools"]["magic"] = [[GOOD_ENTRY], [], [GOOD_ENTRY]]
	assert_eq(Rules.pool_problems(empty, SLOTS, "weapon", "shield").size(), 1, "空的池")
	var missing: Dictionary = _sample()
	missing["slot_groups"].erase("head")
	missing["pools"].erase("ranged")
	assert_eq(Rules.pool_problems(missing, SLOTS, "weapon", "shield").size(), 2, "漏部位、漏系列")


func test_self_check_entries() -> void:
	var known: PackedStringArray = ["hp_flat", "crit_bonus"]
	var targets: Dictionary = {"damage_vs:": PackedStringArray(["boss", "animal"])}
	assert_eq(Rules.entry_problems(_sample(), known, targets, CLASS_IDS), PackedStringArray(), "好")
	var bad: Dictionary = _sample()
	bad["legendary_pool"] = [
		{"id": "a", "stat": "hp_flat", "stats": ["crit_bonus"], "min": 1, "max": 2, "step": 1},
		{"id": "b", "stat": "crit_bonus", "min": 3, "max": 2, "step": 0},
		{"id": "c", "stat": "lightning_bonus", "min": 1, "max": 2, "step": 1},
		{"id": "d", "stats": ["damage_vs:boss", "damage_vs:beast"], "min": 1, "max": 2, "step": 1},
		{"id": "e", "stat": "damage_vs", "target": "rank", "min": 1, "max": 2, "step": 1},
		{"id": "f", "stat": "resist_race", "target": "element", "min": 1, "max": 2, "step": 1},
		{"id": "hp", "stat": "crit_bonus", "min": 1, "max": 2, "step": 1, "classes": ["thief"]},
	]
	var problems: PackedStringArray = Rules.entry_problems(bad, known, targets, CLASS_IDS)
	# a 兩者都有；b min > max、step 0；c 未知鍵；d 不合法的目標；e target 不合法；f 前綴不對；
	# hp 職業不合法、和其他池的 hp 數值不同。
	assert_eq(problems.size(), 9, "\n".join(problems))


func test_self_check_legendary() -> void:
	assert_eq(Rules.legendary_problems(_sample()), PackedStringArray(), "好樣本")
	var bad: Dictionary = _sample()
	bad["legendary_pool"] = [
		{"id": "x", "stat": "atk_pct", "min": 1, "max": 2, "step": 1},
		{
			"id": "y",
			"stat": "damage_vs_element",
			"target": "element",
			"min": 1,
			"max": 2,
			"step": 1
		},
		{"id": "z", "stats": ["damage_vs:boss"], "min": 1, "max": 2, "step": 1},
	]
	assert_eq(Rules.legendary_problems(bad).size(), 3, "三條增傷類都擋下")


func test_self_check_series() -> void:
	var good: Array = [
		{"id": "s", "slot": "weapon", "series": "melee", "stat": "equipment_atk"},
		{"id": "m", "slot": "weapon", "series": "magic", "stat": "equipment_matk"},
		{"id": "h", "slot": "head", "stat": "def"},
	]
	assert_eq(Rules.series_problems(good, "weapon"), PackedStringArray(), "好樣本")
	var bad: Array = [
		{"id": "s", "slot": "weapon", "series": "magic", "stat": "equipment_atk"},
		{"id": "m", "slot": "weapon", "series": "bow", "stat": "equipment_matk"},
		{"id": "n", "slot": "weapon", "stat": "equipment_atk"},
	]
	assert_eq(Rules.series_problems(bad, "weapon").size(), 3, "三個都擋下")


func test_gear_affixes() -> void:
	var data: Dictionary = GameData.equipment_affixes
	var quality_count: int = (
		(GameData.get_balance_section("quality").get("quality_base", []) as Array).size()
	)
	var problems: PackedStringArray = Rules.line_problems(data, quality_count)
	problems.append_array(
		Rules.pool_problems(data, GearSlots.SLOT_TYPES, GearSlots.WEAPON, GearSlots.SHIELD)
	)
	problems.append_array(Rules.entry_problems(data, _known_stats(), _targets(), CLASS_IDS))
	problems.append_array(Rules.legendary_problems(data))
	problems.append_array(
		Rules.series_problems(GameData.equipment_bases.get("bases", []), GearSlots.WEAPON)
	)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))


func test_affix_strings() -> void:
	var keys: Dictionary[String, bool] = {}
	for line: String in FileAccess.get_file_as_string(CSV_PATH).split("\n"):
		keys[line.get_slice(",", 0)] = true
	for entry: Dictionary in Rules.all_entries(GameData.equipment_affixes):
		var key: String = GearItem.affix_text_key(str(entry.get("id", "")))
		assert_true(keys.has(key), "%s 有顯示文字" % key)
	for lines: Variant in (GameData.equipment_affixes.get("pools", {}) as Dictionary).values():
		for entry: Variant in (lines as Array)[0]:
			var prefix: String = GearItem.affix_prefix_key(str((entry as Dictionary).get("id", "")))
			assert_true(keys.has(prefix), "%s 有名稱前綴" % prefix)
