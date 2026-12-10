extends GutTest
## 閘門：成就表只引用存在的地圖與 ID（M-42，讀現行資料）。檢查邏輯在 data_rules.gd 的 achievement_problems。

const DataRules = preload("res://tests/gates/data_rules.gd")
const KINDS: PackedStringArray = [
	"clear_map", "slay", "job_level", "kills", "refines", "card_kinds"
]


func test_self_check() -> void:
	var good: Array = [
		{"id": "ach_a", "kind": "clear_map", "target": "map_a", "goal": 1, "points": 3},
		{"id": "ach_b", "kind": "slay", "target": "boss_a", "goal": 1, "points": 1},
		{"id": "ach_c", "kind": "kills", "goal": 10, "points": 2},
	]
	var maps: PackedStringArray = ["map_a"]
	var bosses: PackedStringArray = ["boss_a"]
	assert_eq(DataRules.achievement_problems(good, KINDS, maps, bosses).size(), 0, "好樣本")
	var bad: Array = [
		{"id": "ach_a", "kind": "clear_map", "target": "map_gone", "goal": 1, "points": 3},
		{"id": "ach_a", "kind": "slay", "target": "mob_a", "goal": 1, "points": 1},
		{"id": "ach_c", "kind": "kills", "target": "map_a", "goal": 10, "points": 2},
		{"id": "ach_d", "kind": "nope", "goal": 1, "points": 1},
		{"id": "ach_e", "kind": "kills", "goal": 0, "points": 0},
	]
	assert_eq(DataRules.achievement_problems(bad, KINDS, maps, bosses).size(), 6, "壞樣本：6 項")


func test_live_achievements() -> void:
	assert_eq(Array(Achievements.KINDS), Array(KINDS), "種類和 Achievements.KINDS 一致")
	var maps: PackedStringArray = []
	var bosses: PackedStringArray = []
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	for i: int in catalog.count():
		maps.append(catalog.map_id(i))
		for monster: Dictionary in GameData.map_monsters(catalog.map_id(i)):
			if ["miniboss", "boss"].has(str(monster.get("rank", ""))):
				bosses.append(str(monster.get("id", "")))
	var problems: PackedStringArray = DataRules.achievement_problems(
		GameData.achievements, KINDS, maps, bosses
	)
	assert_eq(Array(problems), [], "成就表")
