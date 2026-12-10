extends AutoTestScenario
## legacy_rework（M-01～M-03）：企劃重編前的舊存檔（tests/fixtures/legacy_rework）讀進遊戲。
## 1. 夾具放進情境的存檔目錄 → 開存檔：帳號檔 3 → 4 退款的通知出現在主畫面的通知列（3 件、808 碎銀、
##    46 印記、3 張卡）→ 選角畫面：兩個角色的天賦重置通知（Ragn、Sefa）。截圖 01。
## 2. 進入魔法師 Sefa：原本穿的符文書已刪，改穿初始法杖 → 主城 C → 裝備頁：武器欄是古木法杖、
##    法杖的戰備值不再 ×2（夾具只穿武器，全身 10）→ 盾牌欄可以選、候選有鳶盾 → 穿上（M-03）。截圖 02。
## 3. 角色檔與帳號檔已存：魔法師穿著法杖與鳶盾、天賦是空的、天賦配置版本是現行的。
## 存檔放在 user://autotest_save/legacy_rework，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/legacy_rework"
const FIXTURE: String = "res://tests/fixtures/legacy_rework/"
const CHARACTERS: PackedStringArray = ["hero_sw", "hero_mg"]
const MAGE_ID: String = "hero_mg"
const SETTLE_FRAMES: int = 3
## 夾具的鳶盾、初始法杖的 uid。
const SHIELD_UID: int = 3
const STAFF_UID: int = 2

var _front: FrontEnd
var _hub: Hub


func run() -> void:
	_front = get_tree().current_scene as FrontEnd
	if not check(_front != null, "主場景是 FrontEnd"):
		return
	SaveStore.remove_tree(SAVE_ROOT)
	_copy(FIXTURE + "account_v3.json", SAVE_ROOT.path_join(SaveRepository.ACCOUNT_FILE))
	for id: String in CHARACTERS:
		_copy(FIXTURE + "characters/%s.json" % id, SAVE_ROOT.path_join("characters/%s.json" % id))
	_front._close_notices()
	SaveManager.open(SAVE_ROOT)
	await wait_frames(SETTLE_FRAMES)
	await _notices()
	await _mage_equipment()
	_saved()


func _copy(source: String, target: String) -> void:
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(source))
	file.close()


func _notices() -> void:
	check(_front.notice_bar.visible, "通知列出現")
	var refund: String = _front.notice_label.text
	for part: String in ["3", "808", "46"]:
		check(refund.contains(part), "退款通知有 %s：%s" % [part, refund])
	check_equal(int(SaveManager.account()["silver"]), 1558, "帳號的碎銀 500 + 808，再加 5 → 6 的礦石退款 250")
	_front.show_select()
	await wait_frames(SETTLE_FRAMES)
	var text: String = _front.notice_label.text
	for name: String in ["Ragn", "Sefa"]:
		check(text.contains(name), "天賦重置通知：%s" % name)
	check_equal(_front.select_screen.characters.size(), 2, "選角畫面兩個角色")
	await wait_seconds(0.3)
	await screenshot("01_notices")


func _mage_equipment() -> void:
	var mage: Dictionary = {}
	for data: Dictionary in _front.select_screen.characters:
		if str(data.get("id", "")) == MAGE_ID:
			mage = data
	if not check(not mage.is_empty(), "找到魔法師"):
		return
	_front.enter_character(mage)
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	check_equal(GearLoadout.uid_in(Session.character, "weapon"), STAFF_UID, "改穿初始法杖")
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	check(page.slot_buttons["weapon"].text.contains(tr("GEAR_EQ_OAK_STAFF")), "武器欄：古木法杖")
	check_equal(page.score_label.text, tr("UI_GEAR_TOTAL_SCORE") % "10", "全身戰備值 10：只穿法杖，T1 普通不再 ×2")
	await _click(page.slot_buttons["shield"])
	if not check(page.candidates.row_buttons.has(SHIELD_UID), "盾牌欄的候選有鳶盾"):
		return
	await _click(page.candidates.row_buttons[SHIELD_UID])
	await _click(page.candidates.equip_buttons[SHIELD_UID])
	check_equal(GearLoadout.uid_in(Session.character, "shield"), SHIELD_UID, "魔法師穿上鳶盾")
	check(page.slot_buttons["shield"].text.contains(tr("GEAR_EQ_KITE_SHIELD")), "盾牌欄：鳶盾")
	page.preview.face(0.4)
	await wait_seconds(0.3)
	await screenshot("02_mage_shield")
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)


func _saved() -> void:
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var saved: Dictionary = repo.load_character(MAGE_ID)
	check_equal(GearLoadout.uid_in(saved, "weapon"), STAFF_UID, "角色檔：法杖")
	check_equal(GearLoadout.uid_in(saved, "shield"), SHIELD_UID, "角色檔：鳶盾")
	check(TalentTree.talents_of(saved).is_empty(), "角色檔：天賦是空的")
	check_equal(
		int(saved[SaveSchema.KEY_TALENT_LAYOUT]),
		TalentTree.layouts_of(GameData.talents)["mage"],
		"角色檔：天賦配置版本是現行的"
	)


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
