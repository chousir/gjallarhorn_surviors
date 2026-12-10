extends AutoTestScenario
## skald_ui（S1.10-06、S1.6-08 的局外升級）：吟遊史官的兩個分頁、領取、升級特權、成就通知、
## 升級後進遠征的次數。
## 1. 測試角色（魔法師、Job Lv.15）；帳號已通關灰燼邊疆、擊殺 12000、精煉 9 次、傳頌點數 0。
## 2. 主城 → 史官：強化分頁（兩個階段那一行：階段一 29 點、階段二 47 點鎖定；圓點的方框是階段二；
##    每局次數寫階段一的上限；升級按鈕因點數不夠停用）；標題下是序章台詞（只通關灰燼邊疆，SX-43）。
## 3. 成就分頁：可領取 4 個（通關 3、Job 15 的 2、千殺 2、萬殺 2；M-42 的成就表）→ 領一個 → 全部領取 = 9 點。
## 4. 強化：專注升兩級（3 + 5）到階段一上限 →「階段二鎖定」；重抽卡片升一級（1）→ 剩 0 點；帳號檔已存。
## 5. 精煉成功第 10 次 → 畫面上方通知「爐火初燃」。
## 6. 出發 → 遠征：專注 2 次、重抽卡片 3 次、重抽全部 1 次（初始）。
## 7. 陣亡（帳號累積擊殺 49995，這一局 10 隻）→ 結算畫面「成就達成 1 項」與一塊通知（五萬殺、+2）。
## 存檔放在 user://autotest_save/skald_ui，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/skald_ui"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "布拉吉之友"
const JOB_LEVEL: int = 15
const CLAIM_TOTAL: int = 9
const KILLS_BEFORE_RUN: int = 49995
const RUN_KILLS: int = 10

var _hub: Hub
var _character_id: String = ""


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	if not _setup_save():
		return
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	await _upgrade_tab_empty()
	await _claim()
	await _upgrade()
	await _refine_toast()
	await _expedition()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var mage: Dictionary = GameData.get_class_data("mage")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": NAME,
				"class_id": "mage",
				"gender": "male",
				"appearance": {"hair": 1, "hair_color": "9aa0a6", "outfit_color": "3b4a6b"},
				"attributes": (mage.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	_character_id = str(created["id"])
	created["job_level"] = JOB_LEVEL
	check(repo.save_character(created), "存測試角色")
	var account: Dictionary = SaveManager.account()
	account["cleared_maps"] = [ASHEN]
	Achievements.add_record(account, Achievements.RECORD_KILLS, 12000)
	Achievements.add_record(account, Achievements.RECORD_REFINES, 9)
	account[PrivilegeShop.KEY_SAGA] = 0
	# select_character 會補登 Job 等級（Achievements.sync）。
	Session.select_character(created)
	check_equal(
		Achievements.record_of(account, Achievements.RECORD_JOB_LEVEL), JOB_LEVEL, "選角時補登 Job"
	)
	return true


func _panel() -> SkaldPanel:
	return _hub.hud.skald


func _upgrade_tab_empty() -> void:
	_hub.open_skald()
	await wait_frames(SETTLE_FRAMES)
	var panel: SkaldPanel = _panel()
	if not check(panel.visible and _hub.hud.is_modal(), "史官視窗"):
		return
	check_equal(panel.current_tab, SkaldPanel.TAB_UPGRADE, "預設在強化分頁")
	check_equal(
		panel.dot_labels[DraftPrivileges.REROLL_CARD].text, "●●○○○○□□□□", "重抽卡片 2／6，階段二 4 格"
	)
	check_equal(
		panel.uses_labels[DraftPrivileges.FOCUS].text, tr("UI_SKALD_USES") % [0, 2], "專注 0／2"
	)
	check_equal(
		panel.stage_label.text,
		tr("UI_SKALD_STAGES") % [29, 47, tr("UI_SKALD_STAGE_TWO_LOCKED")],
		"兩個階段：29 點、47 點鎖定"
	)
	for id: String in DraftPrivileges.IDS:
		check(panel.upgrade_buttons[id].disabled, "沒有點數：%s 不能升" % id)
	check(panel.tab_buttons[SkaldPanel.TAB_ACHIEVEMENTS].text.contains("4"), "成就分頁標示 4 個可領取")
	check(panel.line_label.visible, "標題下有台詞")
	check_equal(panel.line_label.text, tr("NPC_SKALD_LINE_PROLOGUE"), "史官的序章台詞")
	await wait_seconds(0.2)
	await screenshot("01_upgrade_empty")


func _claim() -> void:
	var panel: SkaldPanel = _panel()
	await _click(panel.tab_buttons[SkaldPanel.TAB_ACHIEVEMENTS])
	check(panel.achievement_page.visible and not panel.upgrade_page.visible, "成就分頁")
	var claimable: Array = []
	for id: String in panel.claim_buttons:
		if panel.claim_buttons[id].visible:
			claimable.append(id)
	claimable.sort()
	check_equal(
		claimable,
		["ach_clear_ashen_marches", "ach_job_15", "ach_kills_1000", "ach_kills_10000"],
		"可領取的 4 個"
	)
	check_equal(panel.progress_labels["ach_kills_50000"].text, "12000／50000", "進度")
	check_equal(panel.state_labels["ach_kills_50000"].text, tr("UI_SKALD_STATE_LOCKED"), "未達成")
	await wait_seconds(0.2)
	await screenshot("02_achievements")
	await _click(panel.claim_buttons["ach_clear_ashen_marches"])
	check_equal(int(panel.account[PrivilegeShop.KEY_SAGA]), 3, "領取通關：+3")
	check_equal(
		panel.state_labels["ach_clear_ashen_marches"].text, tr("UI_SKALD_STATE_CLAIMED"), "已領取"
	)
	await _click(panel.claim_all_button)
	check_equal(int(panel.account[PrivilegeShop.KEY_SAGA]), CLAIM_TOTAL, "全部領取：共 9 點")
	check(panel.claim_all_button.disabled, "沒有可以領的了")
	await wait_seconds(0.2)
	await screenshot("03_claimed")


func _upgrade() -> void:
	var panel: SkaldPanel = _panel()
	await _click(panel.tab_buttons[SkaldPanel.TAB_UPGRADE])
	await _click(panel.upgrade_buttons[DraftPrivileges.FOCUS])
	await _click(panel.upgrade_buttons[DraftPrivileges.FOCUS])
	await _click(panel.upgrade_buttons[DraftPrivileges.REROLL_CARD])
	check_equal(int(panel.account[PrivilegeShop.KEY_SAGA]), 0, "9 − 3 − 5 − 1 = 0")
	check_equal(panel.dot_labels[DraftPrivileges.FOCUS].text, "●●□", "專注到階段一上限，階段二 1 格")
	check_equal(
		panel.upgrade_buttons[DraftPrivileges.FOCUS].text, tr("UI_SKALD_STAGE_LOCKED"), "階段二鎖定"
	)
	check(panel.upgrade_buttons[DraftPrivileges.FOCUS].disabled, "鎖定時不能按")
	check(panel.upgrade_buttons[DraftPrivileges.REROLL_ALL].disabled, "重抽全部要 2 點，不夠")
	check_equal(
		PrivilegeShop.check_upgrade(panel.account, panel.config, DraftPrivileges.FOCUS),
		PrivilegeShop.DENY_STAGE,
		"規則：階段二鎖定"
	)
	await wait_seconds(0.2)
	await screenshot("04_upgraded")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉")
	var saved: Dictionary = (
		SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save")).load_account()
	)
	check_equal(int(saved[PrivilegeShop.KEY_SAGA]), 0, "帳號檔：傳頌點數")
	check_equal(int(saved[PrivilegeShop.KEY_LEVELS][DraftPrivileges.FOCUS]), 2, "帳號檔：專注 2")
	check_equal(int(saved["achievements"].get("ach_kills_10000", 0)), 1, "帳號檔：已領取")


## 精煉成功的回報（SmithPanel 發 changed、last_result 成功）：第 10 次達成「爐火初燃」。
func _refine_toast() -> void:
	_hub.hud.smith.last_result = {Smith.KEY_SUCCESS: true}
	_hub.hud.smith.changed.emit()
	await wait_frames(SETTLE_FRAMES)
	var toast: AchievementToast = _hub.hud.achievement_toast
	check_equal(toast.plates.size(), 1, "通知 1 塊")
	if toast.plates.size() > 0:
		var text: String = (toast.plates[0].get_child(0).get_child(0) as Label).text
		check(text.contains(tr("ACH_REFINES_10_NAME")), "通知：爐火初燃（%s）" % text)
	await wait_seconds(0.3)
	await screenshot("05_refine_toast")


func _expedition() -> void:
	Session.start_expedition(ASHEN)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	var battle: Battle = arena.battle
	battle.director.spawning_enabled = false
	check_equal(battle.privileges.uses(DraftPrivileges.FOCUS), 2, "遠征：專注 2 次")
	check_equal(battle.privileges.uses(DraftPrivileges.REROLL_CARD), 3, "遠征：重抽卡片 3 次")
	check_equal(battle.privileges.uses(DraftPrivileges.REROLL_ALL), 1, "遠征：重抽全部 1 次")
	var account: Dictionary = SaveManager.account()
	Achievements.records(account)[Achievements.RECORD_KILLS] = KILLS_BEFORE_RUN
	battle.run.kills = RUN_KILLS
	battle.run.take_hit(battle.run.hp + 1000.0)
	await wait_frames(10)
	var result: ResultPanel = arena.hud.result_panel
	if not check(result.visible, "結算畫面"):
		return
	check(result.level_up_label.text.contains(tr("UI_RESULT_ACHIEVEMENTS") % 1), "結算：成就達成 1 項")
	var toast: AchievementToast = arena.hud.achievement_toast
	check_equal(toast.plates.size(), 1, "結算的通知只有一塊")
	if toast.plates.size() > 0:
		var text: String = (toast.plates[0].get_child(0).get_child(0) as Label).text
		check(
			text.contains(tr("ACH_KILLS_50000_NAME")) and text.contains("+2"), "列出名稱與點數（%s）" % text
		)
	await wait_seconds(0.5)
	await screenshot("06_result_toast")


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
