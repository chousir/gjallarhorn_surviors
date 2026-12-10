extends AutoTestScenario
## talent_swordsman（S1.3-01～08、SX-04；07-talents.md 第 5 節）：劍士的天賦頁、加點規則、確定、
## 重置、遠征套用。
## 1. 測試角色（劍士、Job Lv.12、帳號碎銀 500）進入主城 → C → 天賦頁：三條分支、剩餘 12 點。
## 2. 武器分支：先點第 2 列的輕刃之道 → 拒絕（列沒開）；鋒刃淬鍊 ×5 → 第 2 列開了；狂擊鑽研 ×5 →
##    前兩列 10 點開第 3 列；巨劍之道 1（限雙手劍，穿單手劍 →「未生效」）；右鍵鋒刃淬鍊 → 拒絕（第 3 列
##    的點靠它）；輕刃之道 1；第 13 點 → 拒絕（點數不夠）；點數用完時節點分得出「只差點數」與「列沒開」，
##    滑鼠停留逐項列出 ✓／✗（截圖）；右鍵巨劍之道 → 拿回、再點回去。
## 3. 確定 → 角色檔已存；說明區顯示巨劍之道的「未生效」。
## 4. 重置：按一下跳確認視窗（截圖 04；取消、Esc 都不扣）→ 確定 → 碎銀 500 − 一次的花費（rules.reset_silver）、天賦清空。
## 5. 狂怒分支：迅斬 ×5、橫掃 ×3、狂戰怒吼、鷹眼 ×3 → 確定 → 關閉 → 存檔 → 出發：橫掃 3 級（職業檔的比例，80%）、
##    卡池只有狂戰怒吼一個綠框、爆擊率 +6%。滑鼠停在嗜血撕裂（1 級 35%）截 05b。
## 存檔放在 user://autotest_save/talent_swordsman，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/talent_swordsman"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "托爾芬天賦"
const JOB_LEVEL: int = 12
const SILVER: int = 500
const EPSILON: float = 0.0001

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
	await _open_page()
	await _weapon_branch()
	await _confirm()
	await _reset()
	await _fury_and_expedition()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": NAME,
				"class_id": "swordsman",
				"gender": "male",
				"appearance": {"hair": 0, "hair_color": "6b4a2f", "outfit_color": "2f4a6b"},
				"attributes": (swordsman.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	_character_id = str(created["id"])
	created["job_level"] = JOB_LEVEL
	SaveManager.account()[TalentTree.KEY_SILVER] = SILVER
	Session.select_character(created)
	check(repo.save_character(created), "存測試角色")
	check(SaveManager.save_account(), "存帳號檔")
	return true


func _page() -> TalentPage:
	return _hub.hud.character_panel.talent_page


func _open_page() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	if not check(panel.visible, "C → 角色面板"):
		return
	await _click(panel.tab_buttons[CharacterPanel.TAB_JOB])
	var page: TalentPage = _page()
	check(page.visible and not panel.placeholder_page.visible, "天賦頁已開放")
	check_equal(page.tree.branches.size(), 3, "三條分支")
	check_equal(page.node_buttons.size(), 53, "53 個節點（WP6M.4b：三條分支各 50 點）")
	check_equal(page.remaining(), JOB_LEVEL, "剩餘 = Job 等級")
	check(page.confirm_button.disabled and page.reset_button.disabled, "沒有點數時不能確定、重置")
	await move_mouse(page.node_buttons["tal_sw_cleave"].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("TAL_SW_CLEAVE_NAME")), "說明區：橫掃")
	await wait_seconds(0.2)
	await screenshot("01_empty")


func _weapon_branch() -> void:
	var page: TalentPage = _page()
	await _click(page.node_buttons["tal_sw_light_blade"])
	check_equal(page.message_label.text, tr(TalentTree.DENY_ROW), "第 2 列還沒開")
	for k: int in 5:
		await _click(page.node_buttons["tal_sw_edge"])
	check(page.tree.row_open(page.pending, "sw_weapon", 2), "5 點開第 2 列")
	for k: int in 5:
		await _click(page.node_buttons["tal_sw_bash_study"])
	await _click(page.node_buttons["tal_sw_great_blade"])
	await click(page.node_buttons["tal_sw_edge"].get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await wait_frames(2)
	check_equal(page.message_label.text, tr(TalentTree.DENY_BREAKS), "右鍵：第 3 列的點靠前兩列的 10 點")
	await _click(page.node_buttons["tal_sw_light_blade"])
	check_equal(
		page.pending,
		{
			"tal_sw_edge": 5,
			"tal_sw_bash_study": 5,
			"tal_sw_great_blade": 1,
			"tal_sw_light_blade": 1
		},
		"暫存 12 點"
	)
	check_equal(page.remaining(), 0, "剩 0 點")
	await _click(page.node_buttons["tal_sw_sword_wave"])
	check_equal(page.message_label.text, tr(TalentTree.DENY_NO_POINTS), "點數不夠")
	await _hints_without_points(page)
	await click(
		page.node_buttons["tal_sw_great_blade"].get_global_rect().get_center(), MOUSE_BUTTON_RIGHT
	)
	await wait_frames(2)
	check(not page.pending.has("tal_sw_great_blade"), "右鍵拿回巨劍之道")
	await _click(page.node_buttons["tal_sw_great_blade"])
	check(page.tag_text("tal_sw_great_blade") == tr("UI_TALENT_INACTIVE"), "巨劍之道：未生效（單手劍）")
	check(page.has_pending() and not page.confirm_button.disabled, "可以確定")
	await move_mouse(page.node_buttons["tal_sw_great_blade"].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("UI_TALENT_WEAPON_TWO_HAND_SWORD")), "說明區：限雙手劍、未生效")
	await wait_seconds(0.2)
	await screenshot("02_pending")


## 點數用完：劍氣只差點數（不變暗、等級字變橘），第 4 列的節點列沒開（變暗）；停留時逐項列出條件。
func _hints_without_points(page: TalentPage) -> void:
	check_equal(page.node_state("tal_sw_sword_wave"), TalentPage.STATE_NO_POINTS, "劍氣：只差點數")
	check_equal(page.node_state("tal_sw_edge"), TalentPage.STATE_MAXED, "鋒刃淬鍊：已滿級")
	var locked: String = ""
	for node_id: String in page.tree.branch_nodes("sw_weapon"):
		if int(page.tree.nodes[node_id].get("row", 0)) == 4:
			locked = node_id
			break
	if not check(not locked.is_empty(), "武器分支有第 4 列"):
		return
	check_equal(page.node_state(locked), TalentPage.STATE_LOCKED, "第 4 列：列沒開")
	check(
		page.node_buttons["tal_sw_sword_wave"].modulate != page.node_buttons[locked].modulate,
		"兩種被擋的樣式不同"
	)
	check_equal(
		page.points_label.get_theme_color("font_color"), TalentPage.INACTIVE_COLOR, "0 點：紅字"
	)
	await move_mouse(page.node_buttons[locked].get_global_rect().get_center())
	await wait_frames(2)
	var points: String = tr("UI_TALENT_COND_NG") % (tr("UI_TALENT_COND_POINTS") % 0)
	check(page.detail_label.text.contains(points), "說明區：✗ 剩餘點數 0")
	var row: String = (
		tr("UI_TALENT_COND_NG")
		% (
			tr("UI_TALENT_COND_ROW")
			% [TalentConditions.points_before(page.tree, page.pending, "sw_weapon", 4), 15]
		)
	)
	check(page.detail_label.text.contains(row), "說明區：✗ 列門檻")
	await wait_seconds(0.2)
	await screenshot("02b_hints_no_points")


func _confirm() -> void:
	var page: TalentPage = _page()
	await _click(page.confirm_button)
	check(not page.has_pending(), "確定後沒有暫存")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var saved: Dictionary = repo.load_character(_character_id)
	check_equal(TalentTree.talents_of(saved), page.saved, "角色檔已存")
	await click(page.node_buttons["tal_sw_edge"].get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await wait_frames(2)
	check_equal(page.message_label.text, tr(TalentTree.DENY_SAVED), "確定後不能單點拿回")
	await wait_seconds(0.2)
	await screenshot("03_confirmed")


func _reset() -> void:
	var page: TalentPage = _page()
	check(not page.reset_button.disabled, "可以重置")
	var talents_before: Dictionary = TalentTree.talents_of(Session.character)
	var points: int = page.tree.total(page.saved)
	await _click(page.reset_button)
	var dialog: ConfirmDialog = page.confirm_dialog
	check(dialog.visible, "按一下：跳出確認視窗")
	var cost: int = _reset_cost()
	check(cost > 0 and cost <= SILVER, "重置一次 %d 碎銀" % cost)
	check_equal(page.reset_button.text, tr("UI_TALENT_RESET") % cost, "按鈕寫出花費")
	check_equal(
		dialog.body_label.text,
		tr("UI_TALENT_RESET_BODY") % [points, cost, SILVER],
		"內文寫返還點數、花費與持有碎銀"
	)
	check(not dialog.confirm_button.disabled, "碎銀夠：確定可以按")
	check_equal(int(SaveManager.account()[TalentTree.KEY_SILVER]), SILVER, "開視窗不扣碎銀")
	await wait_seconds(0.2)
	await screenshot("04_reset_confirm")
	await _click(dialog.cancel_button)
	check(not dialog.visible, "取消：關閉")
	check_equal(int(SaveManager.account()[TalentTree.KEY_SILVER]), SILVER, "取消不扣碎銀")
	check_equal(TalentTree.talents_of(Session.character), talents_before, "取消不清天賦")
	await _click(page.reset_button)
	await tap_action(&"pause")
	await wait_frames(2)
	check(not dialog.visible and page.is_visible_in_tree(), "Esc 只關確認視窗")
	await _click(page.reset_button)
	await _click(dialog.confirm_button)
	check(not dialog.visible, "確定後關閉")
	check_equal(int(SaveManager.account()[TalentTree.KEY_SILVER]), SILVER - cost, "扣 %d 碎銀" % cost)
	check_equal(TalentTree.talents_of(Session.character), {}, "天賦清空")
	check_equal(page.remaining(), JOB_LEVEL, "點數全部退回")


## 天賦重置一次的碎銀（資料檔 talents/rules.json）。
func _reset_cost() -> int:
	return int(GameData.talents.get("rules", {}).get("reset_silver", 0))


func _fury_and_expedition() -> void:
	var page: TalentPage = _page()
	for node_id: String in [
		"tal_sw_swift_cut",
		"tal_sw_swift_cut",
		"tal_sw_swift_cut",
		"tal_sw_swift_cut",
		"tal_sw_swift_cut",
		"tal_sw_cleave",
		"tal_sw_cleave",
		"tal_sw_cleave",
		"tal_sw_berserk_roar",
		"tal_sw_hawk_eye",
		"tal_sw_hawk_eye",
		"tal_sw_hawk_eye",
	]:
		await _click(page.node_buttons[node_id])
	check_equal(page.remaining(), 0, "狂怒 12 點")
	check(page.confirm(), "確定")
	await move_mouse(page.node_buttons["tal_sw_blood_rage"].get_global_rect().get_center())
	await wait_frames(2)
	await wait_seconds(0.2)
	await screenshot("05_fury")
	await move_mouse(page.node_buttons["tal_sw_bleed_edge"].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("TAL_SW_BLEED_EDGE_NAME")), "說明區：嗜血撕裂")
	check(page.detail_label.text.contains("35%"), "說明區：1 級 35%")
	await wait_seconds(0.2)
	await screenshot("05b_bleed_edge")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	check_equal(
		int(repo.load_account()[TalentTree.KEY_SILVER]), SILVER - _reset_cost(), "帳號檔：重置後的碎銀"
	)
	var saved: Dictionary = repo.load_character(_character_id)
	check_equal(int(TalentTree.talents_of(saved).get("tal_sw_cleave", 0)), 3, "角色檔：橫掃 3")
	Session.start_expedition(ASHEN)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	var battle: Battle = arena.battle
	battle.director.spawning_enabled = false
	var full_cleave: float = float(GameData.passives["passive_cleave"]["values"][2])
	check(
		absf(battle.attack.cleave_ratio - full_cleave) < EPSILON,
		"遠征：橫掃 3 級（%.0f%%）" % (full_cleave * 100.0)
	)
	check_equal(Array(battle.draft_context().unlocked), ["sw_berserk_roar"], "卡池的綠框只有狂戰怒吼")
	check(
		(
			absf(
				(
					(
						battle
						. stats
						. block
						. contribution_by_source_kind(
							StatIds.CRIT_BONUS, Modifier.SourceKind.TALENT
						)
						. get(Modifier.Kind.FLAT, 0.0)
					)
					- 0.06
				)
			)
			< EPSILON
		),
		"遠征：天賦的爆擊率 +6%"
	)
	await wait_seconds(0.5)
	await screenshot("06_expedition")


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
