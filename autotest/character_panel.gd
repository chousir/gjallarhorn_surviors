extends AutoTestScenario
## character_panel（SV-13、S1.1-04、S1.2-03、SX-02）：角色面板的狀態頁與配點，配點前後各出發一次，
## 比對普攻 tooltip 的每擊傷害。
## 1. 測試角色（魔法師、Base Lv.6、推薦配點、25 點未分配）→ 出發 → 遠征用角色的真實素質與 Base 等級、
##    頭像框是角色名；滑鼠停在普攻上看 tooltip（截圖）→ 放棄 → 返回號角堡。
## 2. C → 角色面板（狀態頁）：等級與經驗、剩餘 25 點、衍生數值；INT 加 5、VIT 加 2（按鈕顯示本次消耗，
##    右欄顯示「目前 → 配點後」）→ 確定配點 → 角色檔已存；其他分頁是佔位。
## 3. 再出發 → tooltip 的每擊傷害 = 配點前 + 倍率 × 3 × 5（MATK 每點 INT +3）、最大 HP 變高。
## 4. 回主城 → 狀態頁「重置素質」：碎銀不夠時停用並寫原因；給碎銀 → 確認視窗列出返還與花費（截圖）
##    → Esc 只關確認視窗 → 再按、確定 → 素質都回到 1、返還點數、扣碎銀，角色檔與帳號檔已存（截圖）。
## 存檔放在 user://autotest_save/character_panel，每次先清空。戰鬥用灰燼原野，生成先關掉。
## 參數 --attr-curve=soft_cap（SX-26）：把素質曲線換成 soft_cap（門檻 --threshold，預設 10；
## 上限 --cap，預設 30），只走第 1 步再開狀態頁，確認效果說明前面有「有效 n」（截圖 09）後結束。
## 預設資料（linear）時第 2 步確認效果說明沒有「有效」。

const SAVE_ROOT: String = "user://autotest_save/character_panel"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "伊敦測試"
const BASE_LEVEL: int = 6
const UNSPENT: int = 25
const INT_RAISES: int = 5
const VIT_RAISES: int = 2

var _hub: Hub
var _character_id: String = ""
## 配點前的普攻每擊傷害與最大 HP。
var _hit_before: float = 0.0
var _max_hp_before: float = 0.0
var _int_before: int = 0


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var mage: Dictionary = GameData.get_class_data("mage")
	var profile: Dictionary = {
		"name": NAME,
		"class_id": "mage",
		"gender": "female",
		"appearance": {"hair": 3, "hair_color": "c8a165", "outfit_color": "2f6b4f"},
		"attributes": (mage.get("default_attributes", {}) as Dictionary).duplicate(),
		"unspent_points": UNSPENT,
	}
	var created: Dictionary = SaveManager.repository().create_character(profile)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	created["base_level"] = BASE_LEVEL
	created["base_xp"] = 300
	created["job_level"] = 2
	created["job_xp"] = 40
	check(SaveManager.save_character(created), "存角色檔")
	_character_id = str(created["id"])
	_int_before = int(created["attributes"]["int"])
	Session.select_character(created)
	if has_arg("attr-curve"):
		await _effective_points()
		return
	await _expedition_before()
	await _allocate()
	await _expedition_after()
	await _reset_attributes()


func _expedition_before() -> void:
	var arena: Arena = await _depart()
	if arena == null:
		return
	var battle: Battle = arena.battle
	check_equal(int(battle.stats.attribute(StatIds.INT)), _int_before, "遠征的 INT = 角色檔")
	check_equal(int(battle.stats.attribute(StatIds.STR)), 1, "STR = 角色檔的 1")
	check_equal(battle.base_level, BASE_LEVEL, "遠征的 Base 等級 = 角色檔")
	check_equal(battle.run.max_hp, battle.stats.max_hp(BASE_LEVEL, 1), "最大 HP 含 Base 成長")
	check_equal(battle.run.hp, battle.run.max_hp, "HP 是滿的")
	check(arena.hud.player_frame.name_label.text.contains(NAME), "頭像框是角色名")
	_hit_before = SkillTooltip.per_hit(battle, battle.attack.scaling, battle.attack.multiplier)
	_max_hp_before = battle.run.max_hp
	await _basic_tooltip(arena, _hit_before)
	await screenshot("01_tooltip_before")
	await _abandon_and_return(arena)


func _allocate() -> void:
	if _hub == null:
		return
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	if not check(panel.visible, "C → 角色面板"):
		return
	check_equal(panel.current_tab, CharacterPanel.TAB_STATUS, "預設在狀態頁")
	check(panel.status_page.visible and not panel.placeholder_page.visible, "顯示狀態頁")
	check(panel.base_label.text.contains("Base Lv.%d" % BASE_LEVEL), "Base 等級")
	check(panel.base_label.text.contains("300"), "Base 經驗")
	check(panel.job_label.text.contains("Job Lv.2"), "Job 等級")
	check_equal(panel.points_label.text, tr("UI_CHARPANEL_POINTS") % UNSPENT, "剩餘 25 點")
	check(panel.confirm_button.disabled, "還沒配點時不能確定")
	check(not panel.minus_buttons["int"].visible or panel.minus_buttons["int"].disabled, "不能低於存檔的值")
	check_equal(panel.plus_buttons["int"].text, tr("UI_CREATE_ATTR_COST") % 3, "INT 13 → 14 消耗 3")
	check_equal(panel.effect_labels["int"].text, tr("UI_ATTR_INT_EFFECT"), "素質不遞減：沒有「有效 n」")
	await wait_seconds(0.2)
	await screenshot("02_status_page")
	var expected_remaining: int = UNSPENT
	for i: int in INT_RAISES:
		expected_remaining -= panel.allocation.raise_cost("int")
		await _click(panel.plus_buttons["int"])
	for i: int in VIT_RAISES:
		expected_remaining -= panel.allocation.raise_cost("vit")
		await _click(panel.plus_buttons["vit"])
	check_equal(panel.allocation.remaining, expected_remaining, "點按鈕扣掉遞增的消耗")
	check_equal(
		panel.value_labels["int"].text,
		"%d (+%d)" % [_int_before + INT_RAISES, INT_RAISES],
		"INT 顯示這次加的"
	)
	check(panel.pending_labels["matk"].text.begins_with("→"), "MATK 顯示配點後的值")
	check(panel.pending_labels["max_hp"].text.begins_with("→"), "最大 HP 顯示配點後的值")
	check(panel.pending_labels["crit_rate"].text.is_empty(), "爆擊率沒變")
	check(not panel.confirm_button.disabled, "可以確定")
	await wait_seconds(0.2)
	await screenshot("03_pending")
	await _click(panel.confirm_button)
	var saved: Dictionary = _reload_character()
	check_equal(int(saved["attributes"]["int"]), _int_before + INT_RAISES, "角色檔：INT")
	check_equal(int(saved["unspent_points"]), expected_remaining, "角色檔：剩下的點數")
	check(panel.pending_labels["matk"].text.is_empty(), "確定後沒有待定的值")
	check(not panel.minus_buttons["int"].visible or panel.minus_buttons["int"].disabled, "確定後不能退回")
	await wait_seconds(0.2)
	await screenshot("04_committed")
	# 沒確定就關閉 = 取消。
	await _click(panel.plus_buttons["luk"])
	await _click(panel.tab_buttons[CharacterPanel.TAB_PETS])
	check(panel.pets_page.visible and not panel.status_page.visible, "寵物頁（WP6.2）")
	check(panel.pets_page.empty_label.visible, "還沒有寵物：寫怎麼取得")
	await wait_seconds(0.2)
	await screenshot("05_pets_tab")
	await _same_size_tabs(panel)
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉角色面板")
	check_equal(int(_reload_character()["attributes"]["luk"]), 1, "沒確定的 LUK 沒有存")
	check_equal(int(Session.character["attributes"]["luk"]), 1, "記憶體中的角色也沒有改")


## 素質曲線換成 soft_cap：狀態頁每項素質的效果說明前面寫有效點數；INT 超過門檻，有效點數比總值低。
func _effective_points() -> void:
	var curves: Dictionary = GameData.balance["curves"]
	var original: Dictionary = (curves["attribute"] as Dictionary).duplicate()
	var threshold: float = get_arg("threshold", "10").to_float()
	var cap: float = get_arg("cap", "30").to_float()
	curves["attribute"] = {
		"type": get_arg("attr-curve"), "threshold": threshold, "cap": cap, "source": "total"
	}
	await _expedition_before()
	if _hub != null:
		await tap_action(&"open_character_panel")
		await wait_frames(SETTLE_FRAMES)
		var panel: CharacterPanel = _hub.hud.character_panel
		var effective: float = Curves.soft_cap(float(_int_before), threshold, cap)
		check(effective < float(_int_before), "INT %d 超過門檻：有效 %.1f" % [_int_before, effective])
		check_equal(
			panel.effect_labels["int"].text,
			tr("UI_ATTR_EFFECTIVE") % effective + "　" + tr("UI_ATTR_INT_EFFECT"),
			"效果說明前面寫有效點數"
		)
		check(
			panel.effect_labels["str"].text.begins_with(tr("UI_ATTR_EFFECTIVE") % 1.0),
			"STR 1：有效 1.0"
		)
		await wait_seconds(0.2)
		await screenshot("09_effective_soft_cap")
		await tap_action(&"pause")
		await wait_frames(SETTLE_FRAMES)
	curves["attribute"] = original


func _expedition_after() -> void:
	if _hub == null:
		return
	var arena: Arena = await _depart()
	if arena == null:
		return
	var battle: Battle = arena.battle
	check_equal(int(battle.stats.attribute(StatIds.INT)), _int_before + INT_RAISES, "遠征的 INT 已更新")
	var hit: float = SkillTooltip.per_hit(battle, battle.attack.scaling, battle.attack.multiplier)
	var expected: float = _hit_before + battle.attack.multiplier * 3.0 * INT_RAISES
	check(absf(hit - expected) < 0.01, "每擊傷害 %.1f → %.1f（+倍率 × 15 MATK）" % [_hit_before, hit])
	check(
		battle.run.max_hp > _max_hp_before,
		"最大 HP %.0f → %.0f" % [_max_hp_before, battle.run.max_hp]
	)
	await _basic_tooltip(arena, hit)
	await screenshot("06_tooltip_after")
	await _abandon_and_return(arena)


func _reset_attributes() -> void:
	if _hub == null:
		return
	var account: Dictionary = SaveManager.account()
	account["silver"] = 0
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	if not check(panel.visible and panel.status_page.visible, "C → 狀態頁"):
		return
	var config: Dictionary = GameData.get_balance_section("attributes")
	var character: Dictionary = Session.character
	var refund: int = AttributeReset.refund(character, config)
	var cost: int = AttributeReset.cost(character, config)
	check(refund > 0 and cost > 0, "有可以重置的點數（返還 %d、花費 %d）" % [refund, cost])
	check_equal(cost, int(config.get("reset_silver", 0)), "一次固定 reset_silver 碎銀")
	check(panel.attr_reset_button.disabled, "碎銀 0：停用")
	check_equal(panel.attr_reset_note.text, tr(AttributeReset.DENY_SILVER), "寫出原因")
	await wait_seconds(0.2)
	await screenshot("07_reset_no_silver")
	account["silver"] = cost + 7
	panel.refresh()
	check(not panel.attr_reset_button.disabled, "碎銀夠：可以按")
	var unspent_before: int = int(character["unspent_points"])
	await _click(panel.attr_reset_button)
	check(panel.reset_dialog.visible, "確認視窗")
	check_equal(
		panel.reset_dialog.body_label.text,
		tr("UI_ATTR_RESET_BODY") % [int(config.get("initial_value", 1)), refund, cost, cost + 7],
		"列出返還與花費"
	)
	await wait_seconds(0.2)
	await screenshot("08_reset_confirm")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.reset_dialog.visible and panel.visible, "Esc 只關確認視窗")
	await _click(panel.attr_reset_button)
	await _click(panel.reset_dialog.confirm_button)
	check(not panel.reset_dialog.visible, "確定後關閉")
	check_equal(int(account["silver"]), 7, "扣 %d 碎銀" % cost)
	var saved: Dictionary = _reload_character()
	for attribute: StringName in StatIds.ATTRIBUTES:
		check_equal(int(saved["attributes"][String(attribute)]), 1, "角色檔：%s 回到 1" % attribute)
	check_equal(int(saved["unspent_points"]), unspent_before + refund, "角色檔：返還 %d 點" % refund)
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	check_equal(int(repo.load_account()["silver"]), 7, "帳號檔：碎銀已存")
	check_equal(
		panel.points_label.text, tr("UI_CHARPANEL_POINTS") % (unspent_before + refund), "剩餘素質點"
	)
	await wait_seconds(0.2)
	await screenshot("09_after_reset")


## 從主城（或目前的場景）出發到灰燼原野，關掉生成、固定光線。
func _depart() -> Arena:
	Session.start_expedition(ASHEN)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return null
	arena.battle.director.spawning_enabled = false
	arena.set_ambience("noon", "clear")
	await wait_frames(SETTLE_FRAMES)
	return arena


## 滑鼠停在普攻那一格：tooltip 的每擊傷害 = expected。
func _basic_tooltip(arena: Arena, expected: float) -> void:
	var bar: SkillBarHud = arena.hud.skill_bar
	await move_mouse(bar.slots[0].get_global_rect().get_center())
	await wait_frames(3)
	check(bar.tooltip.visible, "滑鼠停在普攻上顯示 tooltip")
	var per_hit_text: String = tr("UI_TOOLTIP_PER_HIT") % expected
	check(bar.tooltip_label.text.contains(per_hit_text), "tooltip：%s" % per_hit_text)


func _abandon_and_return(arena: Arena) -> void:
	await move_mouse(Vector2(960.0, 300.0))
	arena.abandon()
	await wait_frames(10)
	var result: ResultPanel = arena.hud.result_panel
	check(result.visible, "放棄 → 結算")
	await _click(result.hub_button)
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	check(_hub != null, "返回號角堡")
	await wait_frames(SETTLE_FRAMES)


## 六個分頁輪流點：面板外框的位置與大小都一樣；內容比面板高的頁面用滾輪往下捲得動。
func _same_size_tabs(panel: CharacterPanel) -> void:
	var expected: Rect2 = panel.panel_box.get_global_rect()
	check_equal(expected.size, CharacterPanel.PANEL_SIZE, "面板固定大小")
	for tab: String in CharacterPanel.TABS:
		await _click(panel.tab_buttons[tab])
		await wait_frames(2)
		check_equal(panel.panel_box.get_global_rect(), expected, "%s 頁的面板大小與位置不變" % tab)
		var holder: Control = panel.page_holders.get(_page_of(panel, tab), null)
		if holder is ScrollContainer:
			await wheel_scrolls(holder as ScrollContainer, tab)
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	await wait_seconds(0.2)
	await screenshot("05b_equipment_tab")


static func _page_of(panel: CharacterPanel, tab: String) -> Control:
	var pages: Dictionary[String, Control] = {
		CharacterPanel.TAB_EQUIPMENT: panel.equipment_page,
		CharacterPanel.TAB_BAG: panel.bag_page,
		CharacterPanel.TAB_CARDS: panel.cards_page,
		CharacterPanel.TAB_PETS: panel.pets_page,
		CharacterPanel.TAB_STATUS: panel.status_page,
		CharacterPanel.TAB_JOB: panel.talent_page,
	}
	return pages.get(tab, null)


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)


func _reload_character() -> Dictionary:
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	return repo.load_character(_character_id)
