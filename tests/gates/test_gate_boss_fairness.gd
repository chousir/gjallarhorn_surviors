extends GutTest
## 閘門：頭目招式的公平性（SX-20；模型在 core/boss_fairness.gd）。讀現行資料的全部頭目與災主：
## - 每一招（登場時的招式表與各階段）都不是「衝刺也逃不出」。
## - 連招間隔、重擊補圓間隔、彈幕波間隔不少於 boss_ai.fairness_min_gap；要衝刺的招連續落下時，
##   間隔不少於衝刺冷卻 + boss_ai.fairness_dash_margin。
## - 環狀彈幕在走得到的距離上放得下身體。
## - 連續技（sequences）的步間：空檔不少於 fairness_min_gap；整串裡相鄰兩次要衝刺的落下間隔不少於
##   衝刺冷卻 + fairness_dash_margin（BossFairness.sequence_problems）。步的招式存在、at 與 delay 合法
##   由 MonsterAbilities 展開時檢查（這裡重新展開現行的怪物檔）。
## - 起手預告與換階段演出的秒數在資料裡（boss_ai.sequence_tell、phase_transition 大於 0）。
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
	var chained: Dictionary = {
		"id": "mini_sample",
		"radius": 1.0,
		"skills":
		[
			{"id": "slam", "target": "self", "radius": 4.5, "windup": 1.0},
			{"id": "slam", "target": "player", "radius": 1.5, "windup": 1.0},
		],
		"sequences":
		[
			{"id": "ok", "steps": [{"index": 0}, {"index": 1, "delay": 0.5}]},
			{"id": "tight", "steps": [{"index": 1}, {"index": 0, "delay": 0.1}]},
			{"id": "dashes", "steps": [{"index": 0}, {"index": 0, "delay": 1.0}]},
		],
	}
	found = _problems(chained, config)
	assert_eq(found.size(), 2, "連續技空檔太短、兩次衝刺太近：%s" % "\n".join(found))


## 加開礦車照可用時間與逃離距離評（太近太快 = 衝刺也逃不出）；放霧沒有傷害，不評。
func test_self_check_carts_and_fog() -> void:
	var config: Dictionary = _config()
	var carts: Dictionary = {
		"id": "mini_sample",
		"radius": 1.0,
		"skills":
		[
			{"id": "carts", "windup": 1.0, "min_distance": 10.0, "speed": 7.0, "radius": 0.9},
			{"id": "fog", "windup": 1.0, "radius": 6.0},
		],
	}
	assert_eq(_problems(carts, config).size(), 0, "夠遠的加開礦車、放霧都沒有問題")
	var rows: Array[Dictionary] = BossFairness.monster_rows(carts, config)
	assert_eq(rows.size(), 1, "只評加開礦車，放霧不評")
	var close: Dictionary = carts.duplicate(true)
	var skill: Dictionary = close["skills"][0]
	skill["min_distance"] = 2.0
	skill["speed"] = 10.0
	skill["radius"] = 2.5
	assert_eq(_problems(close, config).size(), 1, "太近太快的加開礦車：衝刺也逃不出")


# --- 現行資料 ---


## 現行的怪物檔重新展開一次：連續技的步（招式存在、at、delay、phase 裡的招式表）沒有問題。
func test_live_monsters_resolve_without_problems() -> void:
	var raw: Array[Dictionary] = []
	for path: String in GameData.list_json_files("res://data/monsters"):
		var data: Dictionary = GameData.load_json_dictionary(path)
		for group: String in ["mobs", "minibosses", "bosses"]:
			for entry: Variant in data.get(group, []):
				raw.append(entry)
	var ids: Dictionary = {}
	for monster: Dictionary in raw:
		ids[str(monster.get("id", ""))] = true
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	for monster: Dictionary in raw:
		library.resolve(monster, ids)
	assert_gt(raw.size(), 0, "讀到怪物")
	assert_eq(library.problems, PackedStringArray(), "怪物資料展開沒有問題")


func test_pre_read_timings_are_in_data() -> void:
	var boss_ai: Dictionary = GameData.balance.get("boss_ai", {})
	assert_gt(float(boss_ai.get("sequence_tell", 0.0)), 0.0, "連續技的起手預告")
	assert_gt(float(boss_ai.get("phase_transition", 0.0)), 0.0, "換階段的站定演出")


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
