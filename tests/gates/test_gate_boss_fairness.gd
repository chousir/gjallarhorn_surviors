extends GutTest
## 閘門：頭目招式的公平性（SX-20；模型在 core/boss_fairness.gd）。讀現行資料的全部頭目與災主：
## - 每一招（登場時的招式表與各階段）都不是「衝刺也逃不出」。
## - 連招間隔、重擊補圓間隔、彈幕波間隔不少於 boss_ai.fairness_min_gap；要衝刺的招連續落下時，
##   間隔不少於衝刺冷卻 + boss_ai.fairness_dash_margin。
## - 環狀彈幕在走得到的距離上放得下身體。
## 扇形不追蹤（track 是 0）照舊由 test_gate_data_rules 檢查。

const BIG_RANKS: PackedStringArray = ["miniboss", "boss"]


func _config() -> Dictionary:
	return BossFairness.config_from(
		GameData.balance, GameData.get_class_data("swordsman").get("dodge", {})
	)


func _problems(monster: Dictionary, config: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	for row: Dictionary in BossFairness.monster_rows(monster, config):
		for problem: String in row["problems"]:
			problems.append(
				(
					"%s 第 %d 段第 %d 招 %s：%s"
					% [row["monster"], row["phase"], row["index"], row["skill"], problem]
				)
			)
	return problems


# --- 自我測試 ---


func test_self_check_flags_unfair_and_combo() -> void:
	var config: Dictionary = _config()
	var fair: Dictionary = {
		"id": "mini_sample",
		"radius": 1.0,
		"skills": [{"id": "slam", "target": "player", "radius": 1.5, "windup": 1.0}],
	}
	assert_eq(_problems(fair, config).size(), 0, "走得掉的招沒有問題")
	var unfair: Dictionary = {
		"id": "mini_sample",
		"radius": 1.0,
		"skills": [{"id": "slam", "target": "self", "radius": 9.0, "windup": 0.5}],
	}
	assert_eq(_problems(unfair, config).size(), 1, "衝刺也逃不出")
	var combo: Dictionary = {
		"id": "mini_sample",
		"radius": 1.0,
		"skills": [],
		"phases":
		[
			{
				"tempo": 1.0,
				"skills":
				[
					{
						"id": "pounce",
						"radius": 3.5,
						"windup": 0.8,
						"combo": {"repeat": 2.0, "interval": 0.2},
					}
				],
			}
		],
	}
	var found: PackedStringArray = _problems(combo, config)
	assert_eq(found.size(), 2, "連招太密、每段都要衝刺：%s" % "\n".join(found))


# --- 現行資料 ---


func test_every_boss_skill_is_fair() -> void:
	var config: Dictionary = _config()
	var problems: PackedStringArray = []
	var bosses: int = 0
	for monster: Dictionary in GameData.monsters:
		if not BIG_RANKS.has(str(monster.get("rank", ""))):
			continue
		bosses += 1
		problems.append_array(_problems(monster, config))
	assert_gt(bosses, 0, "有頭目")
	assert_true(problems.is_empty(), "不公平的招式：\n" + "\n".join(problems))
