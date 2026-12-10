extends AutoTestScenario
## expedition_flow（SV-11、S1.8-01～03、SX-08、S1.1-03）：從主城出發到結算回城的完整流程。
## 1. 主城 → 統領 → 選圖介面：灰燼原野可挑戰、廢棄礦坑未解鎖（還沒通關），
##    選礦坑看解鎖條件與建議戰備值（GS 40 = 初始裝備，差 220；M-34）；選最後一項試煉場看說明（不能調難度）。
## 2. 難度調整：拉滑桿，倍率與戰利品加成即時更新 → 確定 → 出發；遠征的怪物倍率 = 滑桿。
## 3. 陣亡 → 結算顯示 Base／Job 經驗與升級提示 → 返回號角堡（等級已更新、已存檔）。
## 4. 再找統領：沿用上次的難度 → 出發 → 通關 → 首次通關提示 → 再次遠征（同設定）→ 放棄 → 返回號角堡。
##    結算的統計欄有「等級差　經驗 ×n%」（SX-32）：通關那局 100%；放棄那局直接給打 25% 的結算經驗（截圖）。
## 5. 選圖介面顯示灰燼原野「已通關」，礦坑解鎖：戰備值不到建議值也能出發，寫出差距。
## 存檔放在 user://autotest_save/expedition_flow，每次先清空。戰鬥用灰燼原野，生成先關掉、經驗直接給。

const SAVE_ROOT: String = "user://autotest_save/expedition_flow"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const DEEPS: String = "map_nidavellir_deeps"
const NAME: String = "希爾德測試"
## 第一局陣亡前給的本局經驗（結算 Base = floor(800 × 0.35) = 280 → Base Lv.3）。
const DEATH_RUN_XP: float = 800.0
## 通關那局給的經驗（結算 Base = floor(2000 × 0.35 × 1.25) = 875）。
const CLEAR_RUN_XP: float = 2000.0
## 放棄那局給的經驗與經驗等級差的比例（結算經驗 80 × 25% = 20 → Base floor(20 × 0.35) = 7）。
const ABANDON_RUN_XP: float = 80.0
const ABANDON_LEVEL_RATIO: float = 0.25

var _hub: Hub
var _character_id: String = ""


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var profile: Dictionary = {
		"name": NAME,
		"class_id": "swordsman",
		"gender": "female",
		"appearance": {"hair": 1, "hair_color": "e3d3b0", "outfit_color": "4a5a70"},
	}
	var created: Dictionary = SaveManager.repository().create_character(profile)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	_character_id = str(created["id"])
	Session.select_character(created)
	if not await _go_to_hub():
		return
	await _map_select()
	await _difficulty_and_depart()
	await _die_and_return()
	await _clear_retry_abandon()
	await _cleared_mark()


func _go_to_hub() -> bool:
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	return check(_hub != null, "進入主城")


## 站到統領前面交談 → 選圖介面。
func _open_panel() -> ExpeditionPanel:
	var marshal: int = _hub.layout.npc_index("npc_marshal")
	_hub.motor.position = _hub.layout.npc_front(marshal, 1.4)
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var panel: ExpeditionPanel = _hub.hud.expedition
	check(panel.visible, "Space → 統領的選圖介面")
	return panel


func _map_select() -> void:
	var panel: ExpeditionPanel = await _open_panel()
	check_equal(panel.map_buttons.size(), 3, "地圖清單兩張 + 最後一項試煉場")
	check(panel.has_proving(), "清單有試煉場")
	check_equal(panel.gs_label.text, tr("UI_EXPEDITION_GS") % 40, "你的戰備值 40（初始裝備）")
	check_equal(panel.catalog.map_id(panel.selected), ASHEN, "預設選灰燼原野")
	check_equal(panel.status_labels[0].text, tr("UI_EXPEDITION_OPEN"), "灰燼原野：可挑戰")
	check_equal(panel.status_labels[1].text, tr("UI_EXPEDITION_LOCKED"), "廢棄礦坑：未解鎖")
	check(panel.reason_labels[1].visible, "礦坑寫鎖定原因")
	check(not panel.reason_labels[1].text.contains("260"), "鎖定原因不寫戰備值（M-34）")
	check(panel.reason_labels[1].text.contains(tr("MAP_MAP_ASHEN_MARCHES_NAME")), "原因：通關灰燼原野")
	check(not panel.reason_labels[0].visible, "灰燼原野沒有鎖定原因")
	check(not panel.depart_button.disabled, "灰燼原野可以出發")
	check_equal(panel.detail_title.text, tr("MAP_MAP_ASHEN_MARCHES_NAME"), "右側標題只有地圖名")
	check_equal(panel.brief_label.text, tr("MAP_MAP_ASHEN_MARCHES_BRIEF"), "遠征簡介")
	check(panel.brief_label.visible, "遠征簡介看得到")
	check_equal(panel.boss_row.get_child_count(), 5, "頭目 4 隻 + 災主")
	check_equal(panel.monster_flow.get_child_count(), 6, "怪物 6 種")
	check_equal(panel.loot_label.text, ExpeditionPanel.loot_text(Vector2i(1, 1)), "掉落預覽：Tier 1")
	check(panel.unlock_label.text.contains("✓"), "灰燼原野的條件都打勾")
	await wait_seconds(0.2)
	await screenshot("01_map_select")
	await _click(panel.map_buttons[1])
	check_equal(panel.selected, 1, "點礦坑 → 選中礦坑")
	check(panel.depart_button.disabled, "鎖定的地圖不能出發")
	check(panel.unlock_label.text.contains("✗"), "解鎖條件有未滿足")
	check(
		panel.unlock_label.text.contains(ExpeditionPanel.recommended_line(260, 40)),
		"建議戰備值 260、你的 40、還差 220"
	)
	check_equal(panel.detail_title.text, tr("MAP_MAP_NIDAVELLIR_DEEPS_NAME"), "右側換成礦坑")
	check_equal(panel.brief_label.text, tr("MAP_MAP_NIDAVELLIR_DEEPS_BRIEF"), "礦坑的遠征簡介")
	check(panel.detail_info.text.contains(tr("MONSTER_BOSS_DVALINN_SHADE_NAME")), "礦坑的災主")
	await wait_seconds(0.2)
	await screenshot("02_locked_map")
	await _click(panel.depart_button)
	check(panel.visible, "按停用的出發沒有反應")
	await _click(panel.map_buttons[2])
	check(panel.is_proving(panel.selected), "點最後一項 → 選中試煉場")
	check(not panel.depart_button.disabled, "試煉場隨時可以出發")
	check(panel.difficulty_button.disabled, "試煉場不能調難度")
	check(panel.proving_label.visible and not panel.boss_row.visible, "右側換成試煉場的說明")
	check(not panel.brief_label.visible, "試煉場沒有遠征簡介")
	await wait_seconds(0.2)
	await screenshot("02b_proving_grounds")
	await _click(panel.map_buttons[0])
	check(not panel.difficulty_button.disabled, "回到灰燼原野可以調難度")
	check_equal(panel.selected, 0, "選回灰燼原野")


func _difficulty_and_depart() -> void:
	var panel: ExpeditionPanel = _hub.hud.expedition
	await _click(panel.difficulty_button)
	var difficulty: DifficultyPanel = panel.difficulty_panel
	check(difficulty.visible, "難度調整打開")
	check_equal(difficulty.total_label.text, tr("UI_EXPEDITION_LOOT_TOTAL") % 0, "預設 +0%")
	difficulty.sliders[DifficultySettings.ENEMY_COUNT].value = 1.0
	difficulty.sliders[DifficultySettings.ENEMY_HP].value = 0.5
	await wait_frames(SETTLE_FRAMES)
	check_equal(difficulty.value_labels[DifficultySettings.ENEMY_COUNT].text, "×3.0", "數量 ×3.0")
	check_equal(difficulty.value_labels[DifficultySettings.ENEMY_HP].text, "×1.5", "血量 ×1.5")
	check(
		difficulty.bonus_labels[DifficultySettings.ENEMY_COUNT].text.contains("20"), "數量 +20% 戰利品"
	)
	check(difficulty.bonus_labels[DifficultySettings.ENEMY_HP].text.contains("10"), "血量 +10% 戰利品")
	check_equal(difficulty.total_label.text, tr("UI_EXPEDITION_LOOT_TOTAL") % 30, "合計 +30%")
	# 用滑鼠點速度滑桿的右端：拉滿。
	var speed: HSlider = difficulty.sliders[DifficultySettings.ENEMY_SPEED]
	var rect: Rect2 = speed.get_global_rect()
	await click(Vector2(rect.end.x - 2.0, rect.get_center().y))
	await wait_frames(SETTLE_FRAMES)
	check_equal(speed.value, 1.0, "點滑桿右端 → 拉滿")
	check_equal(difficulty.value_labels[DifficultySettings.ENEMY_SPEED].text, "×1.5", "速度 ×1.5")
	check_equal(difficulty.total_label.text, tr("UI_EXPEDITION_LOOT_TOTAL") % 50, "合計 +50%")
	await screenshot("03_difficulty")
	await _click(difficulty.confirm_button)
	check(not difficulty.visible, "確定 → 關閉難度調整")
	check(panel.visible, "回到選圖介面")
	check_equal(panel.loot_bonus_label.text, tr("UI_EXPEDITION_LOOT_TOTAL") % 50, "選圖介面顯示 +50%")
	await screenshot("04_map_select_with_difficulty")
	await _click(panel.depart_button)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	check_equal(arena.map_id, ASHEN, "灰燼原野")
	check_equal(arena.battle.class_id, "swordsman", "角色的職業")
	var director: SpawnDirector = arena.battle.director
	check(director != null and director.difficulty == arena.difficulty, "生成導演用這一局的難度")
	check_equal(arena.difficulty.multiplier(DifficultySettings.ENEMY_COUNT), 3.0, "怪物數量 ×3")
	check_equal(arena.difficulty.multiplier(DifficultySettings.ENEMY_HP), 1.5, "怪物血量 ×1.5")
	check_equal(arena.difficulty.multiplier(DifficultySettings.ENEMY_SPEED), 1.5, "怪物速度 ×1.5")
	check_equal(arena.difficulty.multiplier(DifficultySettings.ENEMY_DAMAGE), 1.0, "傷害沒動")
	check(Arena.requested_difficulty.is_empty(), "指定的難度用過就清掉")
	var last: Dictionary = SaveManager.account().get("last_expedition", {})
	check_equal(str(last.get("map_id", "")), ASHEN, "帳號檔記住上次的地圖")


## 給經驗 → 陣亡 → 結算 → 返回號角堡。
func _die_and_return() -> void:
	var arena: Arena = get_tree().current_scene as Arena
	if arena == null:
		return
	arena.battle.director.spawning_enabled = false
	arena.set_ambience("noon", "clear")
	arena.battle.run.add_xp(DEATH_RUN_XP)
	await wait_frames(SETTLE_FRAMES)
	arena.battle.run.take_hit(arena.battle.run.hp + 1000.0)
	await wait_frames(10)
	var panel: ResultPanel = arena.hud.result_panel
	check(panel.visible, "陣亡 → 結算")
	check_equal(panel.title.text, tr("UI_RESULT_TITLE"), "標題：陣亡")
	check(panel.hub_button.visible and panel.retry_button.visible, "返回號角堡與再次遠征")
	for button: Button in panel.restart_buttons:
		check(not button.visible, "從主城出發時沒有「以〇〇重新開始」")
	check(panel.reward_labels[0].text.contains("+280"), "Base 經驗 +280")
	# Job 經驗 = floor(Base 經驗 × reward_job_ratio)（現行資料是 1.15，M-36）。
	check(panel.reward_labels[1].text.contains("+322"), "Job 經驗 +322")
	check(panel.level_up_label.visible, "升級提示")
	check(panel.level_up_label.text.contains("Lv.1 → Lv.3"), "Base Lv.1 → Lv.3")
	check(panel.level_up_label.text.contains("+6"), "素質點 +6")
	check(panel.level_up_label.text.contains("Job Lv.0 → Lv.2"), "Job Lv.0 → Lv.2")
	check(panel.stats_label.text.contains("+50%"), "統計欄寫戰利品加成")
	var saved: Dictionary = _reload_character()
	check_equal(int(saved.get("base_level", 0)), 3, "角色檔：Base Lv.3")
	check_equal(int(saved.get("job_level", -1)), 2, "角色檔：Job Lv.2")
	check_equal(int(saved.get("unspent_points", 0)), 6, "角色檔：素質點 6")
	await screenshot("05_result_defeat")
	await _click(panel.hub_button)
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "返回號角堡 → 主城"):
		return
	check(_hub.hud.level_label.text.contains("Base Lv.3"), "主城左上：Base Lv.3")
	check(_hub.hud.level_label.text.contains("Job Lv.2"), "主城左上：Job Lv.2")
	await wait_seconds(0.3)
	await screenshot("06_back_in_hub")


## 再出發（沿用難度）→ 通關 → 再次遠征 → 放棄 → 返回號角堡。
func _clear_retry_abandon() -> void:
	if _hub == null:
		return
	var panel: ExpeditionPanel = await _open_panel()
	check_equal(panel.loot_bonus_label.text, tr("UI_EXPEDITION_LOOT_TOTAL") % 50, "沿用上次的難度")
	check_equal(panel.catalog.map_id(panel.selected), ASHEN, "沿用上次的地圖")
	await _click(panel.depart_button)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "第二次出發"):
		return
	check_equal(arena.difficulty.multiplier(DifficultySettings.ENEMY_COUNT), 3.0, "難度沿用")
	arena.battle.director.spawning_enabled = false
	arena.set_ambience("noon", "clear")
	arena.battle.run.add_xp(CLEAR_RUN_XP)
	await wait_frames(SETTLE_FRAMES)
	arena.battle.run.cleared = true
	await wait_frames(10)
	var result: ResultPanel = arena.hud.result_panel
	check(result.visible, "通關 → 結算")
	check_equal(result.title.text, tr("UI_RESULT_CLEARED"), "標題：遠征成功")
	check(result.reward_labels[0].text.contains("+875"), "通關 Base 經驗 +875（×1.25）")
	check(
		result.stats_label.text.contains(tr("UI_RESULT_LEVEL_RATIO") % "100"),
		"等級差 ×100%%（%s）" % result.stats_label.text.replace("\n", "／")
	)
	check(
		result.level_up_label.text.contains(
			tr("UI_RESULT_FIRST_CLEAR") % tr("MAP_MAP_ASHEN_MARCHES_NAME")
		),
		"首次通關提示"
	)
	check(SaveManager.account().get("cleared_maps", []).has(ASHEN), "帳號檔記下通關")
	await screenshot("07_result_cleared")
	var level_after_clear: int = int(_reload_character().get("base_level", 0))
	await _click(result.retry_button)
	await wait_frames(10)
	arena = get_tree().current_scene as Arena
	if not check(arena != null, "再次遠征 → 遠征場景"):
		return
	check(not arena.hud.result_panel.visible, "新的一局")
	check_equal(arena.map_id, ASHEN, "再次遠征：同一張地圖")
	check_equal(arena.difficulty.multiplier(DifficultySettings.ENEMY_COUNT), 3.0, "再次遠征：同難度")
	arena.battle.director.spawning_enabled = false
	arena.battle.run.add_xp(ABANDON_RUN_XP, ABANDON_RUN_XP * ABANDON_LEVEL_RATIO, ABANDON_RUN_XP)
	arena.abandon()
	await wait_frames(10)
	result = arena.hud.result_panel
	check_equal(result.title.text, tr("UI_RESULT_ABANDONED"), "放棄遠征也結算")
	check(result.reward_labels[0].text.contains("+7"), "結算經驗 20：Base +7")
	check(
		result.stats_label.text.contains(tr("UI_RESULT_LEVEL_RATIO") % "25"),
		"等級差 ×25%%（%s）" % result.stats_label.text.replace("\n", "／")
	)
	await screenshot("07b_result_level_ratio")
	check(not result.level_up_label.visible, "沒有升級就沒有提示")
	check_equal(int(_reload_character().get("base_level", 0)), level_after_clear, "等級不變")
	await _click(result.hub_button)
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	check(_hub != null, "返回號角堡")


func _cleared_mark() -> void:
	if _hub == null:
		return
	var panel: ExpeditionPanel = await _open_panel()
	check_equal(panel.status_labels[0].text, tr("UI_EXPEDITION_CLEARED"), "灰燼原野：已通關")
	check(not panel.reason_labels[1].visible, "礦坑沒有鎖定原因（戰備值不鎖地圖）")
	check_equal(panel.status_labels[1].text, tr("UI_EXPEDITION_OPEN"), "礦坑：可挑戰")
	await _click(panel.map_buttons[1])
	var clear_line: String = (
		tr("UI_EXPEDITION_COND_CLEAR") % ["✓", tr("MAP_MAP_ASHEN_MARCHES_NAME")]
	)
	check(panel.unlock_label.text.contains(clear_line), "通關條件打勾")
	check(panel.unlock_label.text.contains("220"), "建議戰備值的差距 220")
	check(not panel.depart_button.disabled, "礦坑可以出發")
	await wait_seconds(0.2)
	await screenshot("08_cleared_mark")


func _reload_character() -> Dictionary:
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	return repo.load_character(_character_id)


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
