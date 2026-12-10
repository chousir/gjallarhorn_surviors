extends AutoTestScenario
## blessings_ui：一般神祇（D-15、SX-15）。
## 1. 正式遊玩的寶箱卡池有 5 位一般神祇（劍士沒有密米爾）；連開幾個寶箱都抽得到一般神祇卡。
##    為了截圖把三張固定成摩迪 STR（稀有）、伊登 最大 HP（傳說）、爆擊靈藥（截圖）。
## 2. 按 1 選摩迪：ATK +9、道具欄仍是 0、左上角頭像框下面出現神祇圖示；滑鼠停在圖示上顯示 tooltip（截圖）。
## 3. 再開寶箱：摩迪的卡寫「+1」與合計（截圖）；滑鼠點它下方的「重抽」：仍是摩迪、次數 −1（截圖）；
##    滑鼠點卡：圖示變成 ×2。
##    同一組的諾恩三女神卡寫「變換」與「取代摩迪」（一局只能一位神祇，SX-07）。
## 4. 第三個寶箱用變換神祇選伊登的最大 HP：摩迪整個拿掉（ATK 回到原本）、圖示仍是一格、最大 HP 增加、
##    tooltip 是伊登的（截圖）；滑鼠移開後 tooltip 消失。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261123
const SETTLE_FRAMES: int = 3
const EPSILON: float = 0.001
## 第 1 步連開幾次寶箱來確認卡池真的會出一般神祇卡。
const NATURAL_DRAWS: int = 40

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
	check(not _arena.hud.blessing_bar.visible, "還沒有一般神祇：圖示列不顯示")
	await _first_chest()
	await _hud_tooltip()
	await _owned_and_reroll()
	await _swap_god()


## 一張指定品質的一般神祇卡（兩個詞條同時給，數值照第 13 節線性取值）。
func _card(god_id: String, quality: int) -> DraftCard:
	var card: DraftCard = DraftCard.blessing(god_id, _battle.blessings.has_god(god_id), 1.0)
	card.quality = quality
	for affix: Dictionary in RunBlessings.affixes_of(GameData.gods[god_id]):
		card.values.append(
			Formulas.quality_value(float(affix["min"]), float(affix["max"]), quality)
		)
	return card


func _item_card(item_id: String, quality: int) -> DraftCard:
	var data: Dictionary = GameData.run_items[item_id]
	var card: DraftCard = DraftCard.item(item_id, _battle.inventory.has_item(item_id), 1.0)
	card.quality = quality
	card.value = Formulas.quality_value(float(data["min"]), float(data["max"]), quality)
	return card


## 走進寶箱打開它，再把三張卡換成指定的（卡池真的會出這些卡，第 1 步已確認）。
func _open_chest_with(cards: Array[DraftCard]) -> void:
	_battle.silver = 500.0
	_battle.chests.place(_battle.motor.position + Vector2(0.6, 0.0))
	await wait_frames(4)
	check(_panel.visible and _battle.draft_mode() == Battle.DRAFT_CHEST, "打開寶箱")
	_battle.chest_cards = cards
	_panel.visible = false
	_panel.sync()
	await wait_frames(2)


func _first_chest() -> void:
	var offered: PackedStringArray = []
	for card: DraftCard in DraftPool.blessing_candidates(_battle.draft_context()):
		if not offered.has(card.item_id):
			offered.append(card.item_id)
	offered.sort()
	check_equal(
		offered,
		PackedStringArray(["god_bragi", "god_hermod", "god_idunn", "god_modi", "god_norns"]),
		"正式遊玩的卡池有 5 位一般神祇（劍士沒有密米爾）"
	)
	var context: DraftContext = _battle.draft_context()
	var natural: int = 0
	for n: int in NATURAL_DRAWS:
		for card: DraftCard in DraftPool.draw_items(
			context, _battle.loot_rng, 3, context.item_weight
		):
			if card.kind == DraftCard.Kind.GOD_BLESSING:
				natural += 1
	check(natural > 0, "%d 次寶箱抽到 %d 張一般神祇卡" % [NATURAL_DRAWS, natural])
	await _open_chest_with([_card("god_modi", 2), _card("god_idunn", 4), _item_card("elx_crit", 1)])
	check_equal(_panel.cards.size(), 3, "三張卡")
	var modi: Dictionary = _panel.card_texts[0]
	check_equal(str(modi["kind"]), tr("UI_CARD_KIND_GOD"), "類型「神祇」")
	check_equal(str(modi["badge"]), tr("UI_CARD_NEW"), "新的寫「新！」")
	check_equal(str(modi["name"]), GodModifier.name_of("god_modi"), "名稱")
	check_equal(str(modi["subtitle"]), tr("UI_GOD_DOMAIN") % "STR", "副標「司掌 STR」")
	check_equal(
		str(modi["body"]),
		"STR +3\n%s +15%%" % tr("ITEM_STAT_PHYSICAL_DAMAGE_BONUS"),
		"兩個詞條同時給（M-38）"
	)
	check_equal(str(modi["quality"]), tr("QUALITY_RARE"), "品質照擲（這張是稀有）")
	var idunn: Dictionary = _panel.card_texts[1]
	check_equal(
		str(idunn["body"]), "VIT +5\n%s +15%%" % tr("ITEM_STAT_HP_PCT"), "伊登：VIT +5、最大 HP +15%"
	)
	check_equal(str(idunn["quality"]), tr("QUALITY_LEGENDARY"), "傳說")
	_check_layout()
	await screenshot("01_chest_blessings")
	await wait_frames(SETTLE_FRAMES)


func _hud_tooltip() -> void:
	var bar: BlessingBarHud = _arena.hud.blessing_bar
	var atk: float = _battle.stats.atk()
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(not _panel.visible, "按 1 選摩迪，介面關閉")
	check(
		absf(_battle.stats.atk() - atk - 9.0) < EPSILON,
		"STR +3：ATK +9（%.0f → %.0f）" % [atk, _battle.stats.atk()]
	)
	check_equal(_battle.inventory.count(), 0, "不佔道具欄")
	check(
		(
			_arena.hud.item_bar.count_label.text
			== tr("UI_CHEST_SLOTS") % [0, _battle.inventory.max_slots]
		),
		"道具列仍是 0／n（%s）" % _arena.hud.item_bar.count_label.text
	)
	check(_battle.god == null, "不佔轉化神祇的位置")
	check(bar.visible, "左上角出現神祇圖示列")
	check_equal(bar.slots.size(), 1, "一格")
	# 道具列在下方技能列的上面，神祇圖示列留在左上角頭像框的下面。
	var frame_bottom: float = _arena.hud.player_frame.bottom()
	var slot: Rect2 = bar.slots[0].get_global_rect()
	check(slot.position.y >= frame_bottom, "在頭像框下面（%.0f ≥ %.0f）" % [slot.position.y, frame_bottom])
	await move_mouse(slot.get_center())
	await wait_frames(2)
	check(bar.tooltip.visible, "滑鼠停在圖示上顯示 tooltip")
	check_equal(
		bar.tooltip_label.text,
		(
			"%s\nSTR +3\n%s +15%%"
			% [GodModifier.name_of("god_modi"), tr("ITEM_STAT_PHYSICAL_DAMAGE_BONUS")]
		),
		"tooltip：全名與每個詞條的合計"
	)
	var size: Vector2 = get_viewport().get_visible_rect().size
	check(Rect2(Vector2.ZERO, size).encloses(bar.tooltip.get_global_rect()), "tooltip 在畫面內")
	await screenshot("02_hud_tooltip")
	await wait_frames(SETTLE_FRAMES)


func _owned_and_reroll() -> void:
	var bar: BlessingBarHud = _arena.hud.blessing_bar
	await _open_chest_with(
		[_card("god_modi", 1), _card("god_norns", 0), _item_card("bls_haste", 3)]
	)
	var modi: Dictionary = _panel.card_texts[0]
	check_equal(str(modi["badge"]), tr("UI_CARD_UPGRADE_BADGE"), "拿過的神祇寫「+1」")
	check_equal(
		str(modi["body"]),
		"STR +2（合計 +5）\n%s +12.5%%（合計 +27.5%%）" % tr("ITEM_STAT_PHYSICAL_DAMAGE_BONUS"),
		"拿過：每行附上合計"
	)
	var norns: Dictionary = _panel.card_texts[1]
	check_equal(str(norns["badge"]), tr("UI_GOD_SWAP_BADGE"), "另一位神祇寫「變換」")
	check_equal(str(norns["warning"]), "取代摩迪：1 張的效果移除", "寫出被取代的神祇")
	_check_layout()
	await screenshot("03_chest_owned")
	await wait_frames(SETTLE_FRAMES)
	var uses: int = _battle.privileges.uses(DraftPrivileges.REROLL_CARD)
	var reroll: Button = _panel.privilege_buttons[0][DraftPrivileges.REROLL_CARD]
	check(not reroll.disabled, "一般神祇卡的「重抽」可以按")
	await click(reroll.get_global_rect().get_center())
	await wait_frames(3)
	check(_panel.visible, "按重抽不會選到卡")
	var card: DraftCard = _battle.chest_cards[0]
	check_equal(card.kind, DraftCard.Kind.GOD_BLESSING, "重抽後仍是一般神祇卡")
	check_equal(card.item_id, "god_modi", "仍是摩迪（品質 %d）" % card.quality)
	check_equal(_battle.privileges.uses(DraftPrivileges.REROLL_CARD), uses - 1, "重抽 −1")
	check_equal(
		str(_panel.card_texts[0]["body"]),
		str(LevelUpPanel.describe(card, _battle)["body"]),
		"面板和目前的卡一致（%s）" % str(_panel.card_texts[0]["body"]).replace("\n", "／")
	)
	check_equal(_battle.chest_cards[1].item_id, "god_norns", "其他卡不變")
	await screenshot("04_after_reroll")
	await wait_frames(SETTLE_FRAMES)
	var stat: String = "str"
	var before: float = _battle.blessings.total_of("god_modi", stat)
	await click(_panel.cards[0].get_global_rect().get_center())
	await wait_frames(3)
	check(not _panel.visible, "滑鼠點卡，介面關閉")
	check_equal(_battle.blessings.count_of("god_modi"), 2, "摩迪 2 張")
	check(
		absf(_battle.blessings.total_of("god_modi", stat) - before - card.values[0]) < EPSILON,
		"%s 的合計加上這張卡的數值" % stat
	)
	check_equal(bar.slots.size(), 1, "同一位仍是一格")
	var label: Label = bar.slots[0].get_child(0) as Label
	check_equal(label.text, BlessingBarHud.slot_text(_battle.blessings, "god_modi"), "圖示寫 ×2")
	check(label.text.contains("×2"), "圖示文字（%s）" % label.text.replace("\n", " "))


func _swap_god() -> void:
	var bar: BlessingBarHud = _arena.hud.blessing_bar
	var max_hp: float = _battle.run.max_hp
	var modi_str: float = _battle.blessings.total_of("god_modi", "str")
	var atk_without_modi: float = _battle.stats.atk() - modi_str * _atk_per_str()
	_battle.privileges.set_level(DraftPrivileges.SWAP_GOD, 1)
	await _open_chest_with([_card("god_idunn", 4), _card("god_hermod", 2), _item_card("elx_hp", 0)])
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check_equal(_battle.privileges.uses(DraftPrivileges.SWAP_GOD), 0, "用掉一次變換神祇")
	check_equal(_battle.blessings.order, PackedStringArray(["god_idunn"]), "只剩伊登")
	check_equal(bar.slots.size(), 1, "仍是一格")
	check(
		absf(_battle.stats.atk() - atk_without_modi) < EPSILON,
		"摩迪的 STR %.0f 拿掉（ATK %.0f → %.0f）" % [modi_str, atk_without_modi, _battle.stats.atk()]
	)
	check(
		_battle.run.max_hp > max_hp * 1.1,
		"伊登 最大 HP +15%%（%.0f → %.0f）" % [max_hp, _battle.run.max_hp]
	)
	await move_mouse(bar.slots[0].get_global_rect().get_center())
	await wait_frames(2)
	check(bar.tooltip.visible, "伊登那一格的 tooltip")
	check_equal(
		bar.tooltip_label.text,
		"%s\nVIT +5\n%s +15%%" % [GodModifier.name_of("god_idunn"), tr("ITEM_STAT_HP_PCT")],
		"tooltip 是伊登的"
	)
	await screenshot("05_hud_swapped_god")
	await wait_frames(SETTLE_FRAMES)
	await move_mouse(Vector2(960.0, 500.0))
	await wait_frames(2)
	check(not bar.tooltip.visible, "滑鼠移開後 tooltip 消失")


## 每點 STR 給的 ATK（近戰職業）。
func _atk_per_str() -> float:
	var block: StatBlock = _battle.stats.block
	var before: float = _battle.stats.atk()
	block.add_modifier(Modifier.flat(StatIds.STR, 1.0, "probe"))
	var after: float = _battle.stats.atk()
	block.remove_by_source("probe")
	return after - before


## 卡片、按鈕、提示都在畫面內，沒有疊到下方的技能列。
func _check_layout() -> void:
	var height: float = get_viewport().get_visible_rect().size.y
	var bottom: float = height - LevelUpPanel.BOTTOM_RESERVED
	check(_panel.title.get_global_rect().position.y >= 0.0, "標題在畫面內")
	check(
		_panel.footer.get_global_rect().end.y <= bottom + 1.0,
		"提示的下緣 %.0f ≤ %.0f" % [_panel.footer.get_global_rect().end.y, bottom]
	)
