extends AutoTestScenario
## talent_tiers（M-44.2、SX-51）：天賦頁的「1 轉」「2 轉」分頁、初始已習得技能、2 轉鎖住的樣子。
## 1. 測試角色（劍士、Job Lv.12）進入主城 → C → 天賦頁：標題「劍士（1 轉）」；1 轉分頁列出普攻與三招基礎技能
##    「✓ 已習得（不耗點）」，停留時看說明（截圖 01）。
## 2. 加 3 點暫存 → 切到 2 轉分頁：三條 2 轉分支、初始技能；寫轉職條件、1 轉進度 0／50 與「需先點滿」；
##    點節點被拒絕、沒有暫存；停在節點上看說明與鎖住的原因（截圖 02）。
## 3. 切回 1 轉：暫存的 3 點還在；確定後 2 轉分頁的進度變 3／50（截圖 03）。
## --scale=canvas_items：1600×900 的正常縮放。存檔放在 user://autotest_save/talent_tiers，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/talent_tiers"
const SETTLE_FRAMES: int = 3
const JOB_LEVEL: int = 12
const EDGE: String = "tal_sw_edge"
const SECOND_NODE: String = "tal_rb_earth_quaker"

var _hub: Hub


func run() -> void:
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var created: Dictionary = (
		SaveManager
		. repository()
		. create_character(
			{
				"name": "托爾芬分頁",
				"class_id": "swordsman",
				"gender": "male",
				"appearance": {"hair": 0, "hair_color": "6b4a2f", "outfit_color": "2f4a6b"},
				"attributes":
				GameData.get_class_data("swordsman")["default_attributes"].duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	check_equal(int(created["job_tier"]), 1, "新角色是 1 轉")
	created["job_level"] = JOB_LEVEL
	Session.select_character(created)
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_JOB])
	check(
		panel.title_label.text.contains(
			tr("UI_CHARPANEL_CLASS_TIER") % [tr("CLASS_SWORDSMAN_NAME"), 1]
		),
		"標題寫職業階段（%s）" % panel.title_label.text
	)
	await _first_tier(panel.talent_page)
	await _second_tier(panel.talent_page)
	await _back_and_confirm(panel.talent_page)


func _first_tier(page: TalentPage) -> void:
	check_equal(page.tier, JobTier.FIRST, "預設 1 轉分頁")
	check_equal(
		page.innate_labels.keys(),
		["sw_basic", "sw_bash", "sw_whirlwind", "sw_provoke"],
		"已習得：普攻與三招基礎技能"
	)
	for skill_id: String in page.innate_labels:
		var expected: String = tr("UI_TALENT_INNATE") % tr("SKILL_%s_NAME" % skill_id.to_upper())
		check_equal(page.innate_labels[skill_id].text, expected, "標示已習得：%s" % skill_id)
	await move_mouse(page.innate_labels["sw_bash"].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("SKILL_SW_BASH_DESC")), "停留：狂擊的說明")
	check(page.detail_label.text.contains(tr("UI_TALENT_INNATE_NOTE")), "停留：不耗天賦點")
	_check_fits(page)
	await wait_seconds(0.2)
	await screenshot("01_first_tier")


func _second_tier(page: TalentPage) -> void:
	for k: int in 3:
		await _click(page.node_buttons[EDGE])
	check_equal(page.pending, {EDGE: 3}, "1 轉暫存 3 點")
	await _click(page.tier_buttons[JobTier.SECOND])
	check_equal(page.tier, JobTier.SECOND, "切到 2 轉分頁")
	check_equal(page.tree.branches.size(), 3, "三條 2 轉分支")
	check_equal(page.node_buttons.size(), 54, "54 個節點")
	check(page.innate_labels.has("rb_rune_slash"), "2 轉的初始技能")
	check(page.tier_locked(), "鎖住")
	for part: String in [
		tr("UI_TALENT_LOCK_PROMOTION"),
		tr("UI_TALENT_LOCK_PROGRESS") % [0, 50],
		tr("UI_TALENT_LOCK_FILL") % [50, 50]
	]:
		check(page.points_label.text.contains(part), "上方寫：%s" % part)
	await _click(page.node_buttons[SECOND_NODE])
	check_equal(page.message_label.text, tr(TalentPage.DENY_TIER), "點節點：還不能加點")
	check(page.pending.is_empty() and page.confirm_button.disabled, "沒有暫存")
	await move_mouse(page.node_buttons[SECOND_NODE].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("TAL_RB_EARTH_QUAKER_DESC")), "停留：節點說明")
	check(page.detail_label.text.contains(tr("UI_TALENT_LOCK_PROMOTION")), "停留：轉職條件（尚未開放）")
	_check_fits(page)
	await wait_seconds(0.2)
	await screenshot("02_second_tier_locked")


func _back_and_confirm(page: TalentPage) -> void:
	await _click(page.tier_buttons[JobTier.FIRST])
	check_equal(page.pending, {EDGE: 3}, "切回 1 轉：暫存還在")
	await _click(page.confirm_button)
	check_equal(TalentTree.talents_of(Session.character), {EDGE: 3}, "寫回角色檔")
	await _click(page.tier_buttons[JobTier.SECOND])
	check(
		page.points_label.text.contains(tr("UI_TALENT_LOCK_PROGRESS") % [3, 50]),
		"進度 3／50（%s）" % page.points_label.text
	)
	await wait_seconds(0.2)
	await screenshot("03_progress")


## 整頁不用捲動就看得完。
func _check_fits(page: TalentPage) -> void:
	var holder: ScrollContainer = page.get_parent() as ScrollContainer
	if check(holder != null, "天賦頁在捲動容器裡"):
		check(
			page.size.y <= holder.size.y + 0.5 and page.size.x <= holder.size.x + 0.5,
			"整頁放得下（%s / %s）" % [page.size, holder.size]
		)


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
