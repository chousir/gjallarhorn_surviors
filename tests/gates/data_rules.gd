extends RefCounted
## 資料的跨欄位規則（JSON Schema 表達不了的），由 test_gate_data_rules.gd 使用。
## 每個函式的輸入是已解析的資料，回傳違規清單（空 = 通過），所以能用壞樣本自我測試。

## 組名的樣子（同 run_items.schema.json 的 group pattern）。
const GROUP_PATTERN: String = "^[a-z][a-z0-9_]*$"


## 寶箱道具的組別（S1.6-02 的同性質道具）：每件都有合法的 group；加同一個 stat 的道具必須同組。
static func item_group_problems(items: Array) -> PackedStringArray:
	var problems: PackedStringArray = []
	var pattern: RegEx = RegEx.create_from_string(GROUP_PATTERN)
	var group_of_stat: Dictionary = {}
	var first_of_stat: Dictionary = {}
	for entry: Variant in items:
		var data: Dictionary = entry if entry is Dictionary else {}
		var item_id: String = str(data.get("id", "?"))
		var group: Variant = data.get("group")
		if not group is String or pattern.search(group) == null:
			problems.append("%s：group 缺少或不合法（%s）" % [item_id, str(group)])
			continue
		var stat: String = str(data.get("stat", ""))
		if not group_of_stat.has(stat):
			group_of_stat[stat] = group
			first_of_stat[stat] = item_id
		elif group_of_stat[stat] != group:
			problems.append(
				(
					"%s（%s）和 %s（%s）都加 %s，必須同組"
					% [item_id, group, first_of_stat[stat], group_of_stat[stat], stat]
				)
			)
	return problems
