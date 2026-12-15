extends GutTest
## 閘門：2 轉職業（M-21、M-44；讀現行資料，檢查邏輯在 data_rules.gd 的 promotion_problems）。
## available 是 false 的職業只供預覽，天賦節點可以沒有效果；改成 true 就要求每個節點有效果、綠框與初始
## 技能都有技能資料。12 條分支各 50 點、各 1 個金框由 test_talent_data 檢查。

const DataRules = preload("res://tests/gates/data_rules.gd")


func test_self_check_promotions() -> void:
	var talents: Dictionary = {
		"branches": [{"id": "x_one", "class": "x_two"}],
		"nodes": [{"id": "tal_x", "class": "x_two", "frame": "skill", "effects": []}],
	}
	var closed: Dictionary = {
		"id": "x_two",
		"parent_class": "x",
		"available": false,
		"innate_skills": [{"branch": "x_one", "id": "x_base"}],
	}
	var ids: PackedStringArray = ["x"]
	assert_eq(
		DataRules.promotion_problems([closed], ids, talents, {}), PackedStringArray(), "沒開放：只供預覽"
	)
	assert_eq(DataRules.promotion_problems([closed], [], talents, {}).size(), 1, "沒有 1 轉職業擋下")
	var uncovered: Dictionary = closed.duplicate()
	uncovered["innate_skills"] = []
	assert_eq(DataRules.promotion_problems([uncovered], ids, talents, {}).size(), 1, "分支沒有初始技擋下")
	var open: Dictionary = closed.duplicate()
	open["available"] = true
	assert_eq(
		DataRules.promotion_problems([open], ids, talents, {}).size(), 3, "開放：沒效果、綠框沒學技能、沒有初始技資料都擋下"
	)
	var ready: Dictionary = talents.duplicate(true)
	ready["nodes"][0]["effects"] = [{"type": "skill", "skill": "x_new"}]
	var skills: Dictionary = {"x_base": {"class": "x_two"}, "x_new": {"class": "x_two"}}
	assert_eq(
		DataRules.promotion_problems([open], ids, ready, skills), PackedStringArray(), "資料齊全通過"
	)
	skills.erase("x_new")
	assert_eq(DataRules.promotion_problems([open], ids, ready, skills).size(), 1, "綠框的技能沒有資料擋下")


func test_promotions() -> void:
	assert_eq(GameData.promotions.size(), GameData.classes.size(), "每個 1 轉職業一個 2 轉職業")
	var ids: PackedStringArray = []
	for entry: Dictionary in GameData.classes:
		ids.append(str(entry["id"]))
		assert_false(GameData.get_promotion(str(entry["id"])).is_empty(), "%s 的 2 轉" % entry["id"])
	var problems: PackedStringArray = DataRules.promotion_problems(
		GameData.promotions, ids, GameData.talents, GameData.skills
	)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))
