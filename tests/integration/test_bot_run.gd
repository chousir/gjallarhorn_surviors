extends "res://tests/fixtures/baseline_test.gd"
## 整局驗收：RunBot 帶練過的角色（灰燼原野的進度範本：Base 10／Job 10／Tier 1 優良 +4 一整套）
## 在灰燼原野、預設難度、正式遊玩的設定（三選一、寶箱、烤肉、神祇）下玩一局，headless、固定種子與 delta。兩個職業都要打倒災主，而且升級速度在範圍內。
## 角色由 tools/balance_profile.gd 照凍結的 tests/fixtures/balance_profiles.json 建（和平衡矩陣同一條路）；
## 流派選起手技能等於職業預設的那一個（劍士狂擊、魔法師火矢）。
## bot 對種子很敏感；改了戰鬥數值或 bot 之後這裡翻盤，先用 tools/balance_matrix.gd 掃多個種子。

const BUILDER_PATH: String = "res://tools/balance_profile.gd"
const PROFILES_PATH: String = "res://tests/fixtures/balance_profiles.json"
const MAP_ID: String = "map_ashen_marches"
const PROFILES: Dictionary[String, String] = {"swordsman": "sw_weapon", "mage": "mg_fire"}
## 為什麼是這個種子：見 docs/reports/phase-06-balance.md 的「整合測試」一節。
const SEED: int = 2
## 打倒災主後的上限：災主登場後再玩這麼多秒。
const AFTER_CALAMITY: float = 300.0
## 開局的火盆菁英直升 2 級（M-47.2），bot 在前 35 秒點兩座，Lv.5 比經驗曲線的目標（1:10）早。
const LV5_RANGE: Vector2 = Vector2(25.0, 60.0)
const CALAMITY_LEVEL_RANGE: Vector2i = Vector2i(26, 36)


func _play(class_id: String) -> BotRun:
	var builder: GDScript = load(BUILDER_PATH)
	var config: Dictionary = builder.load_config(PROFILES_PATH)
	var made: Dictionary = builder.create_run(config, PROFILES[class_id], MAP_ID, SEED, null)
	var problems: PackedStringArray = made["built"]["problems"]
	assert_true(problems.is_empty(), "%s：角色建得出來 %s" % [class_id, problems])
	var run: BotRun = made["run"]
	if run == null:
		return null
	run.play(_calamity_time() + AFTER_CALAMITY)
	gut.p("%s：%s" % [class_id, JSON.stringify(run.summary())])
	gut.p("%s 等級曲線：%s" % [class_id, run.level_times])
	return run


func _calamity_time() -> float:
	for entry: Variant in GameData.get_map(MAP_ID).get("bosses", []):
		if entry is Dictionary and bool((entry as Dictionary).get("calamity", false)):
			return float((entry as Dictionary).get("time", 0.0))
	return 0.0


func _check(class_id: String) -> void:
	var run: BotRun = _play(class_id)
	if run == null:
		return
	var battle: Battle = run.battle
	assert_gt(run.calamity_at, 0.0, "%s：災主登場" % class_id)
	assert_eq(run.arrivals.size(), 5, "%s：4 隻頭目 + 災主都登場" % class_id)
	assert_true(bool(run.summary()["cleared"]), "%s：打倒災主" % class_id)
	var lv5: float = run.time_of_level(5)
	assert_between(lv5, LV5_RANGE.x, LV5_RANGE.y, "%s：Lv.5 的時間" % class_id)
	assert_between(
		run.calamity_level, CALAMITY_LEVEL_RANGE.x, CALAMITY_LEVEL_RANGE.y, "%s：災主登場時的等級" % class_id
	)
	assert_gt(run.chests_opened, 0, "%s：開過寶箱" % class_id)
	assert_eq(battle.skills.skills.size(), battle.skills.max_slots, "%s：技能欄滿" % class_id)
	assert_gt(battle.meat.total_eaten, 0, "%s：吃過烤肉" % class_id)


func test_swordsman_clears_calamity() -> void:
	_check("swordsman")


func test_mage_clears_calamity() -> void:
	_check("mage")
