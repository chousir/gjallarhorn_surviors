extends GutTest
## 閘門：主城 NPC 的進度台詞（SX-43；讀現行資料）。檢查邏輯在 data_rules.gd 的 hub_line_problems：
## text 在翻譯表、條件只用 cleared／record_min、cleared 的地圖存在、紀錄 key 合法、count ≥ 1、
## 熔角銘文的塊數不超過 events.inscription.record_cap；第 1～record_cap 塊的碑文（動態組出的鍵）都在翻譯表。

const DataRules = preload("res://tests/gates/data_rules.gd")
const CSV_PATH: String = "res://data/strings/zh_TW.csv"


func test_self_check_hub_lines() -> void:
	var maps: PackedStringArray = ["map_a"]
	var keys: Dictionary = {"LINE_A": true, "LINE_B": true}
	var good: Array = [
		{
			"id": "npc_a",
			"lines":
			[
				{"text": "LINE_A"},
				{"when": {"cleared": "map_a"}, "text": "LINE_B"},
				{
					"when": {"record_min": {"key": "horn_inscriptions", "count": 3}},
					"text": "LINE_B"
				},
				{"when": {"record_min": {"key": "slain:mini_a", "count": 1}}, "text": "LINE_A"},
			]
		}
	]
	assert_eq(DataRules.hub_line_problems(good, maps, keys, 3), PackedStringArray(), "好樣本")
	var bad_lines: Array = [
		{"text": "LINE_MISSING"},
		{"when": {"cleared": "map_z"}, "text": "LINE_A"},
		{"when": {"record_min": {"key": "made_up", "count": 1}}, "text": "LINE_A"},
		{"when": {"record_min": {"key": "kills", "count": 0}}, "text": "LINE_A"},
		{"when": {"record_min": {"key": "horn_inscriptions", "count": 4}}, "text": "LINE_A"},
		{"when": {"weather": "rain"}, "text": "LINE_A"},
		{"when": {"record_min": 3}, "text": "LINE_A"},
	]
	for line: Dictionary in bad_lines:
		var problems: PackedStringArray = DataRules.hub_line_problems(
			[{"id": "npc_a", "lines": [line]}], maps, keys, 3
		)
		assert_eq(problems.size(), 1, "%s 擋下一個問題：%s" % [line, problems])


func test_hub_lines() -> void:
	var keys: Dictionary = {}
	for row: String in FileAccess.get_file_as_string(CSV_PATH).split("\n"):
		keys[row.get_slice(",", 0)] = true
	var maps: PackedStringArray = []
	for map_id: String in GameData.maps:
		maps.append(map_id)
	var inscription: Dictionary = GameData.get_balance_section("events").get("inscription", {})
	var cap: int = int(inscription.get("record_cap", 0))
	assert_gt(cap, 0, "熔角銘文有上限")
	var npcs: Array = GameData.hub.get("npcs", [])
	var problems: PackedStringArray = DataRules.hub_line_problems(npcs, maps, keys, cap)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))
	for npc_id: String in ["npc_skald", "npc_smith", "npc_trader"]:
		assert_gt(HubLines.lines_of(GameData.hub, npc_id).size(), 1, "%s 有進度台詞" % npc_id)


func test_inscription_texts_exist() -> void:
	var keys: Dictionary = {}
	for row: String in FileAccess.get_file_as_string(CSV_PATH).split("\n"):
		keys[row.get_slice(",", 0)] = true
	var inscription: Dictionary = GameData.get_balance_section("events").get("inscription", {})
	var cap: int = int(inscription.get("record_cap", 0))
	assert_gt(cap, 0, "熔角銘文有上限")
	for n: int in range(1, cap + 1):
		var key: String = EventHud.INSCRIPTION_TEXT_KEY % n
		assert_true(keys.has(key), "第 %d 塊碑文 %s 在翻譯表" % [n, key])
