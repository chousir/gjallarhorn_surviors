extends GutTest
## 整局驗收（WP3.7 完成條件）：RunBot 在灰燼原野、預設難度、正式遊玩的設定（三選一、寶箱、烤肉、神祇）
## 下玩一局，headless、固定種子與 delta。兩個職業都要活著進入災主戰（12:00），而且升級速度在
## 03-formulas.md 第 11 節校正後的範圍內（約 1:10 達 Lv.5、災主登場時約 Lv.30）。
## 每個職業約 40～60 秒（實際時間）。種子是 WP3.7 校正時兩職業都通過的那一個；bot 對種子很敏感，
## 改了戰鬥數值或 bot 之後這裡翻盤，先用 tools/bot_sweep.gd 掃多個種子確認是數值還是 bot 的問題。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 3
## 災主登場後再玩這麼多秒（確認進入災主戰後沒有立刻出錯）。
const AFTER_CALAMITY: float = 5.0
## 校正目標的容許範圍（03-formulas.md 第 11 節）。
const LV5_RANGE: Vector2 = Vector2(50.0, 100.0)
const CALAMITY_LEVEL_RANGE: Vector2i = Vector2i(26, 34)


func _play(class_id: String) -> BotRun:
	# 正式遊玩一定帶起手技能（WP5.8，07-talents.md 第 9 節 S7）：用職業的預設（劍士狂擊、魔法師火矢）。
	var start_skill: String = str(GameData.get_class_data(class_id).get(StartSkill.DEFAULT_KEY, ""))
	var run: BotRun = BotRun.create(GameData, class_id, MAP_ID, SEED, null, start_skill)
	var limit: float = _calamity_time() + AFTER_CALAMITY
	run.play(limit)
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
	var battle: Battle = run.battle
	assert_gt(run.calamity_at, 0.0, "%s：災主登場" % class_id)
	assert_true(battle.run.is_alive(), "%s：災主登場後仍活著（進入災主戰）" % class_id)
	assert_eq(run.arrivals.size(), 5, "%s：4 隻頭目 + 災主都登場" % class_id)
	var lv5: float = run.time_of_level(5)
	assert_between(lv5, LV5_RANGE.x, LV5_RANGE.y, "%s：Lv.5 的時間（目標約 70 秒）" % class_id)
	assert_between(
		run.calamity_level,
		CALAMITY_LEVEL_RANGE.x,
		CALAMITY_LEVEL_RANGE.y,
		"%s：災主登場時的等級（目標約 30）" % class_id
	)
	assert_gt(run.chests_opened, 0, "%s：開過寶箱" % class_id)
	assert_eq(battle.skills.skills.size(), SkillCaster.MAX_SLOTS, "%s：技能欄滿" % class_id)
	assert_gt(battle.meat.total_eaten, 0, "%s：吃過烤肉" % class_id)


func test_swordsman_reaches_calamity() -> void:
	_check("swordsman")


func test_mage_reaches_calamity() -> void:
	_check("mage")
