extends AutoTestScenario
## pet_ui（S1.10-07、SV-13）：馴獸師的餵食、配件（未解鎖 → 購買）、進化（兩次確認）、
## 還沒有的寵物顯示蛋的來源；角色面板寵物頁選出戰；結算的孵化與親密度。
## 1. 測試角色（魔法師）；帳號：盟約印記 200、幼狼親密度 450（熟悉）。
## 2. 主城 → 馴獸師：選到幼狼，配件「未解鎖」、購買配件停用（截圖 01）。
## 3. 餵食一次 → 550（親密）→ 購買配件（20）→ 穿著中（截圖 02）。
## 4. 選幼渡鴉（未取得）：沒打倒過餘燼縱火祭司時來源寫「？？？」與說明（截圖 03）；帳號加上
##    slain:mini_ember_priest 的紀錄後重新整理，寫出餘燼縱火祭司與灰燼原野（截圖 03b）；沒有按鈕。
## 5. 回到幼狼：餵食 4 次 → 950（摯愛）→ 進化跳確認視窗（截圖 04a；取消、Esc 都不進化）
##    → 確定進化成霜牙狼（截圖 04）；印記 200 − 4 − 20 − 16 − 60 = 100。
## 6. Esc 關閉；帳號檔已存。C 角色面板 → 寵物頁 → 點霜牙狼出戰（截圖 05）；角色檔 pet = pet_wolf；
##    狀態頁的爆擊率、爆擊傷害比出戰前高（霜牙狼 +7.5%、獸骨項圈進化 +10%）（截圖 06）。
## 7. 結算（直接呼叫 Session.settle_expedition，撿到幼渡鴉的蛋、陣亡）→ 孵化幼渡鴉、霜牙狼親密度 +25。
## 存檔放在 user://autotest_save/pet_ui，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/pet_ui"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const WOLF: String = "pet_wolf"
const RAVEN: String = "pet_raven"
const MARKS: int = 200

var _hub: Hub
var _keeper: PetKeeper


func run() -> void:
	Arena.map_override = ""
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	_keeper = PetKeeper.from_game_data()
	if not _setup_save():
		return
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	await _open()
	await _feed_and_accessory()
	await _not_owned()
	await _evolve()
	await _character_tab()
	_settle()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var mage: Dictionary = GameData.get_class_data("mage")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": "艾拉的朋友",
				"class_id": "mage",
				"gender": "female",
				"appearance": {"hair": 2, "hair_color": "8c5a2b", "outfit_color": "3f6b3a"},
				"attributes": (mage.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	var account: Dictionary = SaveManager.account()
	account[PetKeeper.KEY_MARKS] = MARKS
	_keeper.hatch(account, WOLF)
	PetKeeper.entry(account, WOLF)[PetKeeper.KEY_INTIMACY] = 450
	Session.select_character(created)
	return true


func _panel() -> BeastmasterPanel:
	return _hub.hud.beastmaster


func _open() -> void:
	var beastmaster: int = _hub.layout.npc_index("npc_beastmaster")
	_hub.motor.position = _hub.layout.npc_front(beastmaster, 1.4)
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var panel: BeastmasterPanel = _panel()
	if not check(panel.visible and _hub.hud.is_modal(), "馴獸師視窗"):
		return
	check_equal(panel.selected, WOLF, "預設選已經有的幼狼")
	check(panel.stage_label.text.contains(tr("UI_PET_STAGE_1")), "熟悉（%s）" % panel.stage_label.text)
	check(panel.accessory_label.text.contains(tr("UI_PET_ACCESSORY_LOCKED")), "配件未解鎖")
	check(panel.accessory_button.disabled, "熟悉不能買配件")
	check(panel.evolve_button.disabled, "不能進化")
	check(panel.pet_buttons[RAVEN].text.contains(tr("UI_PET_NOT_OWNED")), "幼渡鴉未取得")
	await wait_seconds(0.2)
	await screenshot("01_beastmaster")


func _feed_and_accessory() -> void:
	var panel: BeastmasterPanel = _panel()
	await _click(panel.feed_button)
	check_equal(int(PetKeeper.entry(panel.account, WOLF)[PetKeeper.KEY_INTIMACY]), 550, "餵食 +100")
	check(panel.stage_label.text.contains(tr("UI_PET_STAGE_2")), "親密")
	check(not panel.accessory_button.disabled, "親密：可以買配件")
	await _click(panel.accessory_button)
	check_equal(int(panel.account[PetKeeper.KEY_MARKS]), MARKS - 4 - 20, "餵食 4、配件 20")
	check(panel.accessory_label.text.contains(tr("UI_PET_ACCESSORY_WORN")), "穿著中")
	check_equal(panel.accessory_button.text, tr("UI_PET_UNEQUIP"), "按鈕換成卸下")
	await wait_seconds(0.2)
	await screenshot("02_accessory")


func _not_owned() -> void:
	var panel: BeastmasterPanel = _panel()
	await _click(panel.pet_buttons[RAVEN])
	check_equal(panel.selected, RAVEN, "選幼渡鴉")
	check(panel.source_label.visible, "寫蛋的來源")
	var priest: String = tr(EventHud.monster_name_key("mini_ember_priest"))
	check(panel.source_label.text.contains(tr("UI_PET_EGG_SOURCE_UNKNOWN")), "沒打倒過：？？？")
	check(not panel.source_label.text.contains(priest), "沒打倒過：不寫餘燼縱火祭司")
	check(not panel.feed_button.visible and not panel.evolve_button.visible, "未取得：沒有按鈕")
	await wait_seconds(0.2)
	await screenshot("03_not_owned")
	Achievements.add_record(panel.account, Achievements.SLAIN_PREFIX + "mini_ember_priest", 1)
	panel.refresh()
	await wait_frames(SETTLE_FRAMES)
	check(panel.source_label.text.contains(priest), "打倒過：來源寫餘燼縱火祭司")
	check(panel.source_label.text.contains(tr(ExpeditionPanel.map_name_key(ASHEN))), "打倒過：寫灰燼原野")
	check(not panel.source_label.text.contains(tr("UI_PET_EGG_SOURCE_UNKNOWN")), "打倒過：沒有問號")
	await wait_seconds(0.2)
	await screenshot("03b_source_known")


func _evolve() -> void:
	var panel: BeastmasterPanel = _panel()
	await _click(panel.pet_buttons[WOLF])
	for k: int in 4:
		await _click(panel.feed_button)
	check(panel.stage_label.text.contains(tr("UI_PET_STAGE_3")), "摯愛")
	check(not panel.evolve_button.disabled, "摯愛且穿著配件：可以進化")
	await _click(panel.evolve_button)
	var dialog: ConfirmDialog = panel.confirm_dialog
	check(dialog.visible, "按一下：跳出確認視窗")
	var marks: int = int(panel.account[PetKeeper.KEY_MARKS])
	check_equal(
		dialog.body_label.text,
		tr("UI_PET_EVOLVE_BODY") % [tr("PET_WOLF_NAME"), tr("PET_FROST_FANG_NAME"), 60, marks],
		"內文寫進化後的名稱、花費與持有印記"
	)
	check(not bool(PetKeeper.entry(panel.account, WOLF)[PetKeeper.KEY_EVOLVED]), "還沒進化")
	await wait_seconds(0.2)
	await screenshot("04a_evolve_confirm")
	await _click(dialog.cancel_button)
	check(not dialog.visible and panel.visible, "取消：只關確認視窗")
	check(not bool(PetKeeper.entry(panel.account, WOLF)[PetKeeper.KEY_EVOLVED]), "取消不進化")
	check_equal(int(panel.account[PetKeeper.KEY_MARKS]), marks, "取消不扣印記")
	await _click(panel.evolve_button)
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not dialog.visible and panel.visible, "Esc 只關確認視窗")
	await _click(panel.evolve_button)
	await _click(dialog.confirm_button)
	check(bool(PetKeeper.entry(panel.account, WOLF)[PetKeeper.KEY_EVOLVED]), "進化")
	check_equal(panel.name_label.text, tr("PET_FROST_FANG_NAME"), "名稱換成霜牙狼")
	check_equal(int(panel.account[PetKeeper.KEY_MARKS]), 100, "200 − 4 − 20 − 16 − 60")
	check(panel.effect_label.text.contains("7.5"), "摯愛爆擊率 5%% × 1.5（%s）" % panel.effect_label.text)
	check_equal(
		panel.effect_label.text,
		tr("UI_PET_EFFECT") % tr("PET_WOLF_EFFECT").format({"value": "7.5"}),
		"霜牙狼的效果是爆擊率"
	)
	check(
		not panel.accessory_label.text.contains("{"), "配件說明的佔位都有填（%s）" % panel.accessory_label.text
	)
	await wait_seconds(0.2)
	await screenshot("04_evolved")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉")
	var saved: Dictionary = (
		SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save")).load_account()
	)
	check_equal(int(saved[PetKeeper.KEY_MARKS]), 100, "帳號檔：盟約印記")
	check(bool(PetKeeper.entry(saved, WOLF)[PetKeeper.KEY_EVOLVED]), "帳號檔：已進化")


func _character_tab() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	if not check(panel.visible, "C → 角色面板"):
		return
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	var crit_before: String = panel.derived_labels["crit_rate"].text
	var crit_damage_before: String = panel.derived_labels["crit_damage"].text
	await _click(panel.tab_buttons[CharacterPanel.TAB_PETS])
	check(panel.pets_page.visible, "寵物頁")
	check(not panel.pets_page.empty_label.visible, "有寵物")
	check(not panel.pets_page.pet_buttons[RAVEN].visible, "沒有的不列")
	await _click(panel.pets_page.pet_buttons[WOLF])
	check_equal(PetKeeper.active_of(Session.character, SaveManager.account()), WOLF, "出戰")
	check(panel.pets_page.pet_buttons[WOLF].text.contains(tr("UI_PETS_PAGE_ACTIVE")), "標出戰中")
	await wait_seconds(0.2)
	await screenshot("05_pets_tab")
	var saved: Dictionary = SaveManager.repository().load_character(str(Session.character["id"]))
	check_equal(str(saved.get(PetKeeper.KEY_ACTIVE, "")), WOLF, "角色檔：pet")
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	var crit_after: String = panel.derived_labels["crit_rate"].text
	var crit_damage_after: String = panel.derived_labels["crit_damage"].text
	check(crit_after != crit_before, "狀態頁：爆擊率 %s → %s" % [crit_before, crit_after])
	check(
		crit_damage_after != crit_damage_before,
		"狀態頁：爆擊傷害 %s → %s" % [crit_damage_before, crit_damage_after]
	)
	await wait_seconds(0.2)
	await screenshot("06_status_crit")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)


func _settle() -> void:
	var drop_list: Array[Dictionary] = [PetEggs.drop_data(RAVEN)]
	var summary: Dictionary = Session.settle_expedition(100.0, false, ASHEN, drop_list, 5)
	check_equal(Array(summary[Session.KEY_PETS_HATCHED]), [RAVEN], "結算：孵化幼渡鴉")
	check_equal(int(summary[Session.KEY_PET_GAIN]["gain"]), 25, "陣亡：出戰的寵物 +25")
	check_equal(
		int(PetKeeper.entry(SaveManager.account(), WOLF)[PetKeeper.KEY_INTIMACY]), 975, "950 + 25"
	)


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
