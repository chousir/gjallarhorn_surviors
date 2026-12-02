extends "res://tests/fixtures/baseline_test.gd"
## 不可逆操作的確認視窗（SX-04、SX-23、09-pets.md 第 4.1 節）：按一下只打開 ConfirmDialog、
## 取消不扣費也不改資料、確定才執行；Esc 只關確認視窗。天賦重置、素質重置、寵物進化、放棄遠征共用同一種視窗。

const SWORDSMAN: String = "swordsman"
const BASH_STUDY: String = "tal_sw_bash_study"
const WOLF: String = "pet_wolf"


func _swordsman(talents: Dictionary) -> Dictionary:
	return {
		"name": "測試劍士",
		"class_id": SWORDSMAN,
		"base_level": 10,
		"base_xp": 0,
		"job_level": 10,
		"job_xp": 0,
		"attributes": {"str": 5},
		"unspent_points": 0,
		"talents": talents,
	}


func _reset_silver() -> int:
	return int(GameData.talents.get("rules", {}).get("reset_silver", 0))


func test_dialog_runs_action_only_on_confirm() -> void:
	var dialog: ConfirmDialog = ConfirmDialog.new()
	add_child_autofree(dialog)
	var calls: Array[int] = []
	var action: Callable = func() -> void: calls.append(1)
	dialog.open("標題", "內文", "確定", action)
	assert_true(dialog.visible, "打開")
	assert_eq(dialog.title_label.text, "標題")
	assert_eq(dialog.confirm_button.text, "確定")
	assert_eq(dialog.cancel_button.text, tr("UI_CONFIRM_CANCEL"))
	dialog.cancel_button.pressed.emit()
	assert_false(dialog.visible, "取消：關閉")
	assert_eq(calls.size(), 0, "取消不執行")
	dialog.confirm_button.pressed.emit()
	assert_eq(calls.size(), 0, "關閉後按確定不執行")
	dialog.open("標題", "內文", "確定", action, false)
	assert_true(dialog.confirm_button.disabled, "不能確定時停用")
	dialog.confirm()
	assert_eq(calls.size(), 0, "停用時不執行")
	dialog.open("標題", "內文", "確定", action)
	assert_false(dialog.confirm_button.disabled, "重新打開恢復可按")
	dialog.confirm_button.pressed.emit()
	assert_false(dialog.visible, "確定：關閉")
	assert_eq(calls.size(), 1, "確定：執行一次")


func test_talent_reset_needs_confirm() -> void:
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	var cost: int = _reset_silver()
	var character: Dictionary = _swordsman({BASH_STUDY: 5})
	var account: Dictionary = {"silver": cost + 40}
	panel.open(character, account)
	panel.select_tab(CharacterPanel.TAB_JOB)
	var page: TalentPage = panel.talent_page
	watch_signals(page)
	assert_eq(page.confirm_dialog, panel.reset_dialog, "天賦頁和素質重置共用角色面板的確認視窗")
	page.reset_button.pressed.emit()
	assert_true(panel.reset_dialog.visible, "按一下：只打開確認視窗")
	assert_eq(panel.reset_dialog.title_label.text, tr("UI_TALENT_RESET_TITLE"))
	assert_eq(
		panel.reset_dialog.body_label.text,
		tr("UI_TALENT_RESET_BODY") % [5, cost, cost + 40],
		"內文：返還點數、花費、持有碎銀"
	)
	assert_eq(int(account["silver"]), cost + 40, "還沒扣碎銀")
	assert_eq(TalentTree.talents_of(character), {BASH_STUDY: 5}, "還沒清空")
	panel.reset_dialog.cancel_button.pressed.emit()
	assert_false(panel.reset_dialog.visible, "取消：關閉")
	assert_eq(int(account["silver"]), cost + 40, "取消不扣碎銀")
	assert_eq(TalentTree.talents_of(character), {BASH_STUDY: 5}, "取消不清空")
	assert_signal_not_emitted(page, "talents_changed")
	page.reset_button.pressed.emit()
	panel.close()
	assert_false(panel.reset_dialog.visible, "Esc 先關確認視窗")
	assert_true(panel.visible, "面板還開著")
	page.reset_button.pressed.emit()
	panel.reset_dialog.confirm_button.pressed.emit()
	assert_false(panel.reset_dialog.visible, "確定：關閉")
	assert_eq(int(account["silver"]), 40, "確定：扣 %d 碎銀" % cost)
	assert_eq(TalentTree.talents_of(character), {}, "確定：清空天賦")
	assert_eq(page.remaining(), 10, "點數全部退回")
	assert_signal_emitted(page, "talents_changed")


## 素質重置原本就有確認視窗；這裡只確認取消不扣碎銀（其他在 test_character_sheet）。
func test_attribute_reset_cancel_keeps_silver() -> void:
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	var character: Dictionary = _swordsman({})
	character["attributes"] = {"str": 12}
	var account: Dictionary = {"silver": 500}
	panel.open(character, account)
	watch_signals(panel)
	assert_eq(panel.request_attribute_reset(), AttributeReset.OK)
	assert_true(panel.reset_dialog.visible, "打開確認視窗")
	assert_eq(panel.reset_dialog.title_label.text, tr("UI_ATTR_RESET_TITLE"))
	panel.reset_dialog.cancel_button.pressed.emit()
	assert_eq(int(account["silver"]), 500, "取消不扣碎銀")
	assert_eq(int(character["attributes"]["str"]), 12, "取消不重置")
	assert_signal_not_emitted(panel, "attributes_reset")


func test_pet_evolve_needs_confirm() -> void:
	var panel: BeastmasterPanel = BeastmasterPanel.new()
	add_child_autofree(panel)
	var keeper: PetKeeper = PetKeeper.from_game_data()
	var cost: int = int(keeper.rule("evolve_cost"))
	var intimacy: int = int(keeper.rule("max_intimacy"))
	var account: Dictionary = {
		"marks": cost + 5,
		"pets":
		[{"id": WOLF, "intimacy": intimacy, "accessory": true, "equipped": true, "evolved": false}],
	}
	panel.open(account, keeper)
	panel.select(WOLF)
	watch_signals(panel)
	assert_eq(panel.press_evolve(), PetKeeper.OK)
	assert_true(panel.confirm_dialog.visible, "按一下：只打開確認視窗")
	assert_eq(
		panel.confirm_dialog.body_label.text,
		tr("UI_PET_EVOLVE_BODY") % [tr("PET_WOLF_NAME"), tr("PET_FROST_FANG_NAME"), cost, cost + 5]
	)
	assert_false(bool(PetKeeper.entry(account, WOLF)["evolved"]), "還沒進化")
	panel.confirm_dialog.cancel_button.pressed.emit()
	assert_false(bool(PetKeeper.entry(account, WOLF)["evolved"]), "取消不進化")
	assert_eq(int(account["marks"]), cost + 5, "取消不扣印記")
	assert_signal_not_emitted(panel, "changed")
	panel.press_evolve()
	panel.close()
	assert_false(panel.confirm_dialog.visible, "Esc 先關確認視窗")
	assert_true(panel.visible, "視窗還開著")
	panel.press_evolve()
	panel.confirm_dialog.confirm_button.pressed.emit()
	assert_true(bool(PetKeeper.entry(account, WOLF)["evolved"]), "確定：進化")
	assert_eq(int(account["marks"]), 5, "確定：扣 %d 印記" % cost)
	assert_signal_emitted(panel, "changed")


func test_pause_abandon_needs_confirm() -> void:
	var menu: PauseMenu = PauseMenu.new()
	add_child_autofree(menu)
	watch_signals(menu)
	menu.open()
	menu.abandon_button.pressed.emit()
	assert_true(menu.visible and menu.confirm_dialog.visible, "按一下：只打開確認視窗")
	assert_eq(menu.confirm_dialog.title_label.text, tr("UI_PAUSE_ABANDON_TITLE"))
	menu.confirm_dialog.cancel_button.pressed.emit()
	assert_true(menu.visible, "取消：選單還在")
	assert_signal_not_emitted(menu, "abandon_confirmed")
	menu.abandon_button.pressed.emit()
	menu.close()
	menu.open()
	assert_false(menu.confirm_dialog.visible, "重新打開選單時沒有殘留的確認視窗")
	menu.abandon_button.pressed.emit()
	menu.confirm_dialog.confirm_button.pressed.emit()
	assert_signal_emitted(menu, "abandon_confirmed")
	assert_false(menu.visible, "確定：關閉選單")
