extends GutTest
## 閘門：資料的跨欄位規則（讀現行資料）。檢查邏輯在 data_rules.gd。
## - 寶箱道具（S1.6-02）：每件都有合法的 group；加同一個 stat 的道具必須同組。

const DataRules = preload("res://tests/gates/data_rules.gd")
const RUN_ITEMS_PATH: String = "res://data/draft/run_items.json"


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func test_self_check_item_groups() -> void:
	var good: Array = [
		{"id": "a", "stat": "damage_bonus", "group": "damage"},
		{"id": "b", "stat": "damage_bonus", "group": "damage"},
		{"id": "c", "stat": "str", "group": "attribute"},
		{"id": "d", "stat": "agi", "group": "attribute"},
	]
	assert_eq(DataRules.item_group_problems(good), PackedStringArray(), "好樣本通過")
	var missing: Array = [{"id": "a", "stat": "str"}]
	assert_eq(DataRules.item_group_problems(missing).size(), 1, "缺 group 擋下")
	var illegal: Array = [{"id": "a", "stat": "str", "group": "Bad Group"}]
	assert_eq(DataRules.item_group_problems(illegal).size(), 1, "不合法的組名擋下")
	var split: Array = [
		{"id": "a", "stat": "damage_bonus", "group": "damage"},
		{"id": "b", "stat": "damage_bonus", "group": "b"},
	]
	assert_eq(DataRules.item_group_problems(split).size(), 1, "同 stat 不同組擋下")


func test_run_items_groups() -> void:
	var items: Array = _read_json(RUN_ITEMS_PATH).get("items", [])
	assert_gt(items.size(), 0, "讀到道具")
	var problems: PackedStringArray = DataRules.item_group_problems(items)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))
