extends AutoTestScenario
## create_character：標題 → 設定 → 選角（空）→ 創角（外觀、加點顯示本次消耗、點數不足時停用、
## 重置、推薦配點）→ 建立 → 再建一個魔法師 → 刪除（二次確認）→ 重新讀檔 → 進入（主城）。
## 存檔放在 user://autotest_save/create_character，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/create_character"
const SETTLE_FRAMES: int = 3
const FIRST_NAME: String = "索爾薇"
const SECOND_NAME: String = "測試法師"

var _front: FrontEnd


func run() -> void:
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	_front = get_tree().current_scene as FrontEnd
	if not check(_front != null, "主場景是 FrontEnd"):
		return
	_front.show_title()
	await wait_frames(SETTLE_FRAMES)
	check(_front.title_screen.visible, "標題畫面")
	await screenshot("01_title")
	await _settings()
	await _click(_front.title_screen.start_button)
	await _select_empty()
	await _create_first()
	await _create_second_and_delete()
	await _reload_and_enter()


func _settings() -> void:
	await _click(_front.title_screen.settings_button)
	var panel: SettingsPanel = _front.settings_panel
	check(panel.visible, "設定選單打開")
	panel.set_volume(GameSettings.KEY_MASTER_VOLUME, 0.5)
	var bus: int = AudioServer.get_bus_index(&"Master")
	check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.01, "主音量 50% 立即套用")
	check(AudioServer.get_bus_index(&"Music") >= 0, "有音樂匯流排")
	check(AudioServer.get_bus_index(&"SFX") >= 0, "有音效匯流排")
	panel.set_camera_sensitivity(1.53)
	panel.set_camera_flag(FollowCamera.SETTING_WHEEL_ZOOM, false)
	check_equal(panel.sensitivity_label.text, "×1.5", "靈敏度倍率對齊滑桿的間距")
	check(not panel.wheel_zoom_check.button_pressed, "滾輪縮放的勾選跟著設定")
	await screenshot("02_settings")
	await wait_frames(SETTLE_FRAMES)
	await _click(panel.back_button)
	check(not panel.visible, "返回關閉設定選單")
	var saved: Dictionary = _read_json("account.json")
	check_equal(float(saved.get("settings", {}).get("master_volume", -1.0)), 0.5, "設定寫進帳號檔")
	var saved_settings: Dictionary = saved.get("settings", {})
	var saved_scale: float = float(saved_settings.get(FollowCamera.SETTING_SENSITIVITY, -1.0))
	check(absf(saved_scale - 1.5) < 1e-6, "鏡頭靈敏度寫進帳號檔（%s）" % saved_scale)
	check_equal(saved_settings.get(FollowCamera.SETTING_WHEEL_ZOOM, true), false, "滾輪縮放開關寫進帳號檔")
	panel.set_volume(GameSettings.KEY_MASTER_VOLUME, 1.0)
	panel.set_camera_sensitivity(1.0)
	panel.set_camera_flag(FollowCamera.SETTING_WHEEL_ZOOM, true)


func _select_empty() -> void:
	var select: CharacterSelect = _front.select_screen
	check(select.visible, "開始 → 選角畫面")
	check_equal(select.slot_buttons.size(), 10, "10 格（SX-01）")
	check(select.enter_button.disabled, "沒有角色時不能進入")
	check(select.delete_button.disabled, "沒有角色時不能刪除")
	await screenshot("03_select_empty")
	await wait_frames(SETTLE_FRAMES)
	await _click(select.slot_buttons[0])
	check(_front.create_screen.visible, "點空格 → 創角畫面")


func _create_first() -> void:
	var create: CharacterCreate = _front.create_screen
	check(create.create_button.disabled, "沒有名稱時不能建立")
	_type_name(create, FIRST_NAME)
	check(not create.create_button.disabled, "輸入名稱後可以建立")
	await _click(create.gender_buttons[1])
	await _click(create.hair_buttons[2])
	await _click(create.hair_color_buttons[3])
	await _click(create.outfit_color_buttons[1])
	check_equal(create.preview.avatar.hair_part_count(), 2, "預覽換成女性第 3 種髮型（2 個幾何體）")
	check_equal(create.plus_buttons["str"].text, tr("UI_CREATE_ATTR_COST") % 2, "STR 1 → 本次消耗 2")
	for i: int in 10:
		await _click(create.plus_buttons["str"])
	check_equal(create.allocation.values["str"], 11, "加 10 點到 11")
	check_equal(create.allocation.remaining, 28, "1→11 花 20 點")
	check_equal(create.plus_buttons["str"].text, tr("UI_CREATE_ATTR_COST") % 3, "STR 11 → 本次消耗 3")
	check_equal(create.points_label.text, tr("UI_CREATE_POINTS") % [28, 48], "剩餘點數顯示")
	for i: int in 3:
		await _click(create.plus_buttons["vit"])
	await _click(create.plus_buttons["agi"])
	create.preview.face(0.35)
	await screenshot("04_create_allocating")
	await wait_frames(SETTLE_FRAMES)
	await _spend_until_short(create)
	await _click(create.reset_button)
	check_equal(create.allocation.remaining, 48, "重置退回全部點數")
	await _click(create.recommend_button)
	check_equal(create.allocation.values["str"], 13, "套用劍士推薦配點")
	check_equal(create.allocation.remaining, 0, "推薦配點用完 48 點")
	check(create.plus_buttons["luk"].disabled, "點數用完時加點按鈕停用")
	await screenshot("05_create_recommended")
	await wait_frames(SETTLE_FRAMES)
	await _click(create.create_button)
	var select: CharacterSelect = _front.select_screen
	check(select.visible, "建立後回到選角畫面")
	check_equal(select.characters.size(), 1, "一個角色")
	check_equal(select.selected, 0, "選中新角色")
	check(select.slot_buttons[0].text.begins_with(FIRST_NAME), "格子顯示名稱")
	check(select.slot_buttons[0].text.contains("Base Lv.1"), "格子顯示 Base 等級")
	var saved: Dictionary = select.characters[0]
	check_equal(saved["class_id"], "swordsman", "職業")
	check_equal(saved["gender"], "female", "性別")
	check_equal(int(saved["appearance"]["hair"]), 2, "髮型")
	check_equal(int(saved["attributes"]["str"]), 13, "素質寫進角色檔")
	select.preview.face(0.35)
	await screenshot("06_select_one")
	await wait_frames(SETTLE_FRAMES)


## 一直加 STR 直到點數不足：按鈕停用、仍顯示本次消耗。
func _spend_until_short(create: CharacterCreate) -> void:
	var guard: int = 0
	while not create.plus_buttons["str"].disabled and guard < 40:
		await _click(create.plus_buttons["str"])
		guard += 1
	var cost: int = create.allocation.raise_cost("str")
	check(create.allocation.remaining < cost, "停用時剩餘點數小於本次消耗")
	check_equal(create.plus_buttons["str"].text, tr("UI_CREATE_ATTR_COST") % cost, "停用時仍顯示本次消耗")
	var value: int = create.allocation.values["str"]
	await _click(create.plus_buttons["str"])
	check_equal(create.allocation.values["str"], value, "停用的按鈕按了沒有作用")


func _create_second_and_delete() -> void:
	var select: CharacterSelect = _front.select_screen
	await _click(select.create_button)
	var create: CharacterCreate = _front.create_screen
	check(create.visible, "建立角色按鈕 → 創角畫面")
	check_equal(create.allocation.remaining, 48, "創角畫面重新開始")
	_type_name(create, SECOND_NAME)
	await _click(create.class_buttons[1])
	check_equal(create.current_class_id(), "mage", "選魔法師")
	check_equal(create.class_description_label.text, tr("CLASS_MAGE_DESC"), "職業說明")
	await _click(create.recommend_button)
	check_equal(create.allocation.values["int"], 13, "魔法師推薦配點")
	await _click(create.create_button)
	check_equal(select.characters.size(), 2, "兩個角色")
	check_equal(select.selected, 1, "選中新角色")
	await _click(select.delete_button)
	check(select.confirm_panel.visible, "刪除先跳出確認")
	check(select.confirm_label.text.contains(SECOND_NAME), "確認視窗顯示角色名")
	await screenshot("07_delete_confirm")
	await wait_frames(SETTLE_FRAMES)
	await _click(select.confirm_cancel_button)
	check_equal(select.characters.size(), 2, "取消時不刪除")
	await _click(select.delete_button)
	await _click(select.confirm_delete_button)
	check_equal(select.characters.size(), 1, "確定刪除後剩一個")
	check_equal(SaveManager.repository().character_count(), 1, "角色檔刪除")


func _reload_and_enter() -> void:
	# 主檔損毀：從備份還原，畫面上方顯示提示。
	var file: FileAccess = FileAccess.open(SAVE_ROOT.path_join("account.json"), FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	SaveManager.open(SAVE_ROOT)
	_front.show_select()
	check(_front.notice_bar.visible, "存檔提示顯示")
	check(_front.notice_label.text.contains("account.json"), "提示說明哪個檔案從備份還原")
	await screenshot("07b_save_notice")
	await wait_frames(SETTLE_FRAMES)
	await _click(_front.notice_close_button)
	check(not _front.notice_bar.visible, "提示可以關閉")
	var select: CharacterSelect = _front.select_screen
	check_equal(select.characters.size(), 1, "重新讀檔後角色還在")
	check_equal(str(select.characters[0]["name"]), FIRST_NAME, "重新讀檔後名稱")
	await _click(select.enter_button)
	await wait_frames(10)
	var hub: Hub = get_tree().current_scene as Hub
	check(hub != null, "進入 → 主城（WP4.3）")
	check_equal(str(Session.character.get("name", "")), FIRST_NAME, "Session 記住角色")
	check_equal(
		str(_read_json("account.json").get("last_character_id", "")),
		str(Session.character.get("id", "")),
		"帳號檔記住上次的角色"
	)
	if hub != null:
		check_equal(hub.hud.name_label.text, FIRST_NAME, "主城左上顯示角色名")
	await wait_seconds(0.5)
	await screenshot("08_hub")


func _type_name(create: CharacterCreate, text: String) -> void:
	create.name_edit.text = text
	create.name_edit.text_changed.emit(text)


func _click(button: Control) -> void:
	await click(button.get_global_rect().get_center())
	await wait_frames(2)


func _read_json(relative: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(SAVE_ROOT.path_join(relative))
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	return json.data
