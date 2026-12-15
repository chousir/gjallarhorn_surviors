extends AutoTestScenario
## privileges_ui：抽選特權的介面（S1.6-08、SV-08）。等級由除錯面板設定。
## 0. 按 F1 打開除錯面板，在「抽選特權等級」的欄位輸入：專注 2、變換神祇 9（欄位夾在上限 2）再改成 1；面板在畫面內（截圖）。
## 1. 升級：每張卡下方「重抽」「專注」「放逐」與剩餘次數，卡片組下方「重抽全部」（截圖）。
## 2. 滑鼠點第一張卡下方的「專注」：介面不關閉（沒有選到卡）、卡上標示 ×3、次數 −1（截圖）。
## 3. 點第二張的「重抽」、第三張的「放逐」、再點「重抽全部」：每次面板上的卡都和 Battle 目前的卡一致，
##    次數各 −1；放逐的對象之後的卡池沒有它（截圖）。按 1 選卡，介面關閉。
## 4. 寶箱：已有提爾（精煉 2），變換神祇 1 次。把第二張換成維達（卡池真的會出維達，先檢查），卡上寫「變換」，
##    品質那一行是「取代提爾：精煉 2 歸零」（截圖）；滑鼠點它：神祇換成維達、精煉 0、變換神祇用完。
## 5. 次數用完時按鈕變灰，點了也沒反應。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261121
const SETTLE_FRAMES: int = 3

var _arena: Arena
var _battle: Battle
var _panel: LevelUpPanel


func run() -> void:
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = true
	Arena.run_loot = true
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_panel = _arena.hud.level_up
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_arena.debug_panel.set_invincible(true)
	check_equal(_battle.privileges.uses(DraftPrivileges.REROLL_ALL), 1, "初始：重抽全部 1 次")
	check_equal(_battle.privileges.uses(DraftPrivileges.FOCUS), 0, "初始：專注 0 次")
	await _debug_panel()
	await _level_up()
	await _focus()
	await _reroll_and_banish()
	await _swap_god()


## 透過除錯面板的欄位（SpinBox）設定等級：值改變時本局次數跟著重設。
func _debug_panel() -> void:
	var debug: DebugPanel = _arena.debug_panel
	await tap_action(DebugPanel.ACTION_TOGGLE)
	await wait_frames(2)
	check(debug.panel.visible, "按 F1 打開除錯面板")
	var boxes: Dictionary[String, SpinBox] = debug.privilege_boxes
	check_equal(boxes.size(), DraftPrivileges.IDS.size(), "五種特權各一個欄位")
	check_equal(int(boxes[DraftPrivileges.REROLL_CARD].value), 2, "欄位顯示目前的等級（重抽卡片 2）")
	boxes[DraftPrivileges.FOCUS].value = 2
	boxes[DraftPrivileges.SWAP_GOD].value = 9
	boxes[DraftPrivileges.REROLL_CARD].value = 3
	boxes[DraftPrivileges.BANISH].value = 2
	await wait_frames(2)
	check_equal(_battle.privileges.uses(DraftPrivileges.FOCUS), 2, "欄位設專注 2：本局 2 次")
	check_equal(int(boxes[DraftPrivileges.SWAP_GOD].value), 2, "變換神祇輸入 9，欄位夾在上限 2")
	boxes[DraftPrivileges.SWAP_GOD].value = 1
	await wait_frames(2)
	check_equal(_battle.privileges.uses(DraftPrivileges.SWAP_GOD), 1, "變換神祇 1 次")
	check_equal(_battle.privileges.uses(DraftPrivileges.REROLL_CARD), 3, "重抽卡片 3 次")
	var height: float = get_viewport().get_visible_rect().size.y
	var bottom: float = debug.panel.get_global_rect().end.y
	check(bottom <= height, "除錯面板的下緣 %.0f 在畫面內（%.0f）" % [bottom, height])
	await screenshot("00_debug_panel")
	await tap_action(DebugPanel.ACTION_TOGGLE)
	await wait_frames(2)
	check(not debug.panel.visible, "再按 F1 關閉")


func _level_up() -> void:
	_battle.pickups.drop(_battle.motor.position, _battle.run.xp_to_next - _battle.run.xp + 0.01)
	await wait_frames(6)
	check(_panel.visible, "升級：出現選卡介面")
	check_equal(_panel.privilege_buttons.size(), 3, "三張卡各有一排特權按鈕")
	var buttons: Dictionary = _panel.privilege_buttons[0]
	check_equal(
		(buttons[DraftPrivileges.FOCUS] as Button).text, tr("UI_PRIVILEGE_FOCUS") % 2, "「專注 2」"
	)
	check_equal(
		(buttons[DraftPrivileges.BANISH] as Button).text, tr("UI_PRIVILEGE_BANISH") % 2, "「放逐 2」"
	)
	check_equal(
		(buttons[DraftPrivileges.REROLL_CARD] as Button).text,
		tr("UI_PRIVILEGE_REROLL") % 3,
		"「重抽 3」"
	)
	check_equal(_panel.reroll_all_button.text, tr("UI_PRIVILEGE_REROLL_ALL") % 1, "「重抽全部 1」")
	_check_layout()
	_check_synced("升級")
	await screenshot("01_levelup_buttons")


func _focus() -> void:
	var target: String = DraftPrivileges.target_of(_battle.draft_cards[0])
	await _click(_panel.privilege_buttons[0][DraftPrivileges.FOCUS])
	check(_panel.visible and _battle.pending_levels == 1, "點特權按鈕不會選到卡")
	check(_battle.privileges.focused.has(target), "專注 %s" % target)
	check_equal(str(_panel.card_texts[0]["focus"]), tr("UI_CARD_FOCUSED"), "第一張卡標示 ×3")
	var focus_button: Button = _panel.privilege_buttons[0][DraftPrivileges.FOCUS]
	check_equal(focus_button.text, tr("UI_PRIVILEGE_FOCUS") % 1, "「專注 1」")
	check(focus_button.disabled, "同一張不能再專注（按鈕變灰）")
	await screenshot("02_focus")


func _reroll_and_banish() -> void:
	var before: Array[DraftCard] = _battle.draft_cards.duplicate()
	await _click(_panel.privilege_buttons[1][DraftPrivileges.REROLL_CARD])
	check(not _battle.draft_cards[1].same_as(before[1]), "第二張換了")
	check(_battle.draft_cards[0].same_as(before[0]), "第一張不變")
	_check_synced("重抽卡片")
	var banished: String = DraftPrivileges.target_of(_battle.draft_cards[2])
	await _click(_panel.privilege_buttons[2][DraftPrivileges.BANISH])
	check(_battle.privileges.banished.has(banished), "放逐 %s" % banished)
	for card: DraftCard in _battle.draft_cards:
		check(DraftPrivileges.target_of(card) != banished, "畫面上沒有被放逐的對象")
	var pool_has: bool = false
	for card: DraftCard in DraftPool.candidates(_battle.draft_context()):
		pool_has = pool_has or DraftPrivileges.target_of(card) == banished
	check(not pool_has, "卡池裡沒有被放逐的對象")
	_check_synced("放逐")
	var shown: Array[DraftCard] = _battle.draft_cards.duplicate()
	await _click(_panel.reroll_all_button)
	for card: DraftCard in _battle.draft_cards:
		for old: DraftCard in shown:
			check(not card.same_as(old), "重抽全部：%s 是新的卡" % card.skill_id)
	_check_synced("重抽全部")
	check_equal(_battle.privileges.uses(DraftPrivileges.REROLL_CARD), 2, "重抽 3 → 2")
	check_equal(_battle.privileges.uses(DraftPrivileges.BANISH), 1, "放逐 2 → 1")
	check_equal(_battle.privileges.uses(DraftPrivileges.REROLL_ALL), 0, "重抽全部 1 → 0")
	check(_panel.reroll_all_button.disabled, "重抽全部用完：按鈕變灰")
	await screenshot("03_after_privileges")
	var cards: Array[DraftCard] = _battle.draft_cards.duplicate()
	await _click(_panel.reroll_all_button)
	check(_battle.draft_cards[0].same_as(cards[0]), "按鈕變灰時點了沒反應")
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(not _panel.visible, "按 1 選卡，介面關閉")


func _swap_god() -> void:
	_arena.debug_panel.learn("sw_bash")
	_arena.debug_panel.learn("sw_shield_slam")
	_battle.add_god("god_tyr")
	_battle.add_god("god_tyr")
	_battle.add_god("god_tyr")
	check_equal(_battle.god.refine, 2, "提爾精煉 2")
	var offered: PackedStringArray = []
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		offered.append(card.item_id)
	check(offered.has("god_vidar"), "有變換神祇：卡池會出維達（%s）" % ", ".join(offered))
	_battle.silver = 100.0
	_battle.chests.place(_battle.motor.position + Vector2(0.6, 0.0))
	await wait_frames(4)
	check(_panel.visible and _battle.draft_mode() == Battle.DRAFT_CHEST, "打開寶箱")
	# 抽到哪幾張是亂數；為了截圖固定把第二張換成維達（上面已確認卡池真的會出維達）。
	# 另一張剛好也抽到維達時，把原本的第二張搬過去，畫面上才不會有兩張維達。
	for k: int in _battle.chest_cards.size():
		if k != 1 and _battle.chest_cards[k].item_id == "god_vidar":
			_battle.chest_cards[k] = _battle.chest_cards[1]
	_battle.chest_cards[1] = DraftCard.god("god_vidar", false, 2.0)
	_panel.visible = false
	_panel.sync()
	await wait_frames(2)
	var texts: Dictionary = _panel.card_texts[1]
	check_equal(str(texts["badge"]), tr("UI_GOD_SWAP_BADGE"), "維達的卡寫「變換」")
	var warning: String = tr("UI_GOD_SWAP") % [GodModifier.name_of("god_tyr").get_slice("（", 0), 2]
	check_equal(str(texts["warning"]), warning, "寫出取代提爾、精煉 2 歸零")
	_check_layout()
	await screenshot("04_chest_swap")
	await wait_frames(SETTLE_FRAMES)
	await click(_panel.cards[1].get_global_rect().get_center())
	await wait_frames(3)
	check(not _panel.visible, "選了維達，介面關閉")
	check_equal(_battle.god.id, "god_vidar", "神祇換成維達")
	check_equal(_battle.god.refine, 0, "精煉歸零")
	check(_battle.skills.get_skill("sw_bash").god == null, "狂擊不再有提爾")
	check_equal(_battle.privileges.uses(DraftPrivileges.SWAP_GOD), 0, "變換神祇用完")
	offered.clear()
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		offered.append(card.item_id)
	check(not offered.has("god_tyr"), "之後不再出提爾（%s）" % ", ".join(offered))


## 面板上的卡和 Battle 目前的卡一致（用了特權之後要重建）。
func _check_synced(label: String) -> void:
	var cards: Array[DraftCard] = DraftActions.shown(_battle)
	check_equal(_panel.card_texts.size(), cards.size(), "%s：面板 %d 張" % [label, cards.size()])
	for k: int in mini(cards.size(), _panel.card_texts.size()):
		var expected: Dictionary = LevelUpPanel.describe(cards[k], _battle)
		check_equal(
			str(_panel.card_texts[k]["name"]),
			str(expected["name"]),
			"%s：第 %d 張是 %s" % [label, k + 1, expected["name"]]
		)


## 卡片、按鈕、「重抽全部」、提示都在畫面內，沒有疊到下方的技能列。
func _check_layout() -> void:
	var height: float = get_viewport().get_visible_rect().size.y
	var bottom: float = height - LevelUpPanel.BOTTOM_RESERVED
	check(_panel.title.get_global_rect().position.y >= 0.0, "標題在畫面內")
	check(
		_panel.footer.get_global_rect().end.y <= bottom + 1.0,
		"提示的下緣 %.0f ≤ %.0f" % [_panel.footer.get_global_rect().end.y, bottom]
	)
	var card: Rect2 = _panel.cards[0].get_global_rect()
	var row: Rect2 = (
		(_panel.privilege_buttons[0][DraftPrivileges.FOCUS] as Button).get_global_rect()
	)
	check(row.position.y >= card.end.y, "特權按鈕在卡片下方")


func _click(button: Button) -> void:
	await wait_frames(SETTLE_FRAMES)
	await click(button.get_global_rect().get_center())
	await wait_frames(3)
