extends AutoTestScenario
## card_socket（SV-13 的卡片頁與裝備頁的插槽、S1.9-05）：卡片收藏、依部位鑲嵌與卸除，
## 只有穿著中的裝備上的卡片生效。
## 1. 測試角色（劍士）進入 → 補發初始裝備。倉庫放兩件掉落：T1 優良鐵盔（1 插槽，先穿上）、T1 傳說護符
##    （3 插槽，M-30，在背包）。收藏：灰霧獵殺者 ×1、焦翅渡鴉 ×1、餘燼投擲者 ×2、焚村戰鬼 ×1，再加一張資料裡沒有
##    的卡（不列出）。
## 2. C → 卡片頁（只看）：收藏 4 種 5 張、部位分頁附張數；「頭部」分頁只有投擲者卡；選投擲者卡看詳細資料
##    （卡片正面：屬性、種族、不寫效果；張數、沒有鑲）→ 點卡片翻到背面（效果、可插部位）→
##    換焚村戰鬼卡回到正面（頭目卡的正面截圖）→ 選回投擲者卡。
## 3. 裝備頁 → 頭部 → 點空插槽：挑卡清單只列頭部的卡（投擲者），灰霧獵殺者與渡鴉不列 → 鑲上：收藏 2 → 1、
##    DEX +3。穿上護符 → 飾品 1 → 第 1 格只列渡鴉 → 鑲上；第 2 格沒有可以鑲的（寫出部位）；3 格都看得到（截圖）。
## 4. 卡片頁：投擲者卡的詳細資料列出「鐵盔（穿著中・頭部）」。背包選護符：詳細資料列出鑲著的渡鴉卡。
## 5. 裝備頁卸下鐵盔上的投擲者卡（免費）→ 回到收藏、DEX 回到原值 → 再鑲回去。
## 5b. 狀態頁的「種族與屬性」（SX-38）：暫時把厄斯克卡（對頭目、對災主）鑲進護符第 2 格 → 列出兩行 → 卸下、
##     從收藏移除（之後的存檔檢查不受影響）。
## 6. 關閉 → 帳號檔已存（收藏張數、裝備上的卡）→ 出發：遠征的 DEX +3、LUK +2。
## 存檔放在 user://autotest_save/card_socket，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/card_socket"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "芙蕾雅鑲卡"
const STALKER: String = "card_mini_fog_stalker"
const RAVEN: String = "card_mob_raven"
const THROWER: String = "card_mob_ember_thrower"
const RAVAGER: String = "card_mini_pyre_ravager"
const ESK: String = "card_boss_esk"
const UNKNOWN: String = "card_mob_deleted"
const EPSILON: float = 0.01

var _hub: Hub
var _character_id: String = ""
var _catalog: GearCatalog
var _helm: int = 0
var _amulet: int = 0


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	_catalog = GearCatalog.from_game_data()
	if not _setup_save():
		return
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	await _cards_page()
	await _socket_helm()
	await _socket_amulet()
	await _card_detail_and_bag()
	await _remove_and_reinsert()
	await _status_affinity()
	await _saved_and_expedition()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": NAME,
				"class_id": "swordsman",
				"gender": "female",
				"appearance": {"hair": 1, "hair_color": "d9b26a", "outfit_color": "6b2f2f"},
				"attributes": (swordsman.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	_character_id = str(created["id"])
	var account: Dictionary = SaveManager.account()
	var generator: GearGenerator = GearGenerator.new(_catalog)
	var drop_list: Array[Dictionary] = [
		_gear(
			generator.generate(
				"eq_iron_helm", 1, GearItem.QUALITY_UNCOMMON, "swordsman", Rng.new(21)
			)
		),
		_gear(
			generator.generate("eq_amulet", 1, GearItem.QUALITY_LEGENDARY, "swordsman", Rng.new(22))
		),
	]
	for card: String in [STALKER, RAVEN, THROWER, THROWER, RAVAGER]:
		drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: card})
	var stored: Array = GearDrops.deposit(account, drop_list)[GearDrops.KEY_GEAR_LIST]
	_helm = int((stored[0] as Dictionary)[GearItem.KEY_UID])
	_amulet = int((stored[1] as Dictionary)[GearItem.KEY_UID])
	CardSockets.collection(account)[UNKNOWN] = 1
	Session.select_character(created)
	check_equal(GearLoadout.equip(account, created, _helm, _catalog), GearLoadout.OK, "穿上鐵盔")
	check(repo.save_character(created), "存測試角色")
	check(SaveManager.save_account(), "存帳號檔")
	check_equal(CardSockets.slots(GearLoadout.find(account, _helm)).size(), 1, "優良：1 插槽")
	check_equal(CardSockets.slots(GearLoadout.find(account, _amulet)).size(), 3, "傳說：3 插槽")
	return true


static func _gear(item: Dictionary) -> Dictionary:
	return {GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item}


func _panel() -> CharacterPanel:
	return _hub.hud.character_panel


func _cards_page() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _panel()
	if not check(panel.visible, "C → 角色面板"):
		return
	await _click(panel.tab_buttons[CharacterPanel.TAB_CARDS])
	var page: CardsPage = panel.cards_page
	check(page.visible and not panel.placeholder_page.visible, "卡片頁已開放")
	check_equal(
		page.card_buttons.keys(), [THROWER, RAVEN, RAVAGER, STALKER], "收藏 4 種（依資料順序；沒有的卡不列）"
	)
	check_equal(page.summary_label.text, tr("UI_CARD_PAGE_SUMMARY") % [4, 5], "收藏 4 種 5 張")
	check(page.card_buttons[STALKER].text.contains(tr("RACE_DEMON")), "灰霧獵殺者卡：對惡魔")
	check(page.card_buttons[RAVAGER].text.contains(tr("RACE_ANIMAL")), "焚村戰鬼卡：對動物")
	var head_text: String = tr("UI_CARD_PAGE_TAB") % [GearText.slot_name(GearSlots.HEAD), 2]
	check_equal(page.filter_buttons[GearSlots.HEAD].text, head_text, "頭部分頁：投擲者 2 張")
	var weapon_text: String = tr("UI_CARD_PAGE_TAB") % [GearText.slot_name(GearSlots.WEAPON), 2]
	check_equal(page.filter_buttons[GearSlots.WEAPON].text, weapon_text, "武器分頁：灰霧獵殺者 + 焚村戰鬼")
	await _click(page.card_buttons[THROWER])
	check_equal(page.selected_card, THROWER, "選取投擲者卡")
	var detail: String = page.detail_label.text
	check(detail.contains(tr("UI_CARD_PAGE_COUNTS") % [2, 0]), "收藏 2、鑲嵌中 0")
	check(detail.contains(tr("UI_CARD_PAGE_NOT_SOCKETED")), "沒有鑲")
	var face: CardFace = page.card_face
	var thrower: Dictionary = CardsPage.source_monster(THROWER)
	check(face.visible and not face.showing_back, "選卡：顯示正面")
	check(face.front.visible and not face.back.visible, "正面的內容")
	check_equal(
		face.element_label.text,
		tr(GearText.element_name_key(CardFace.element_of(thrower))),
		"正面：投擲者的屬性"
	)
	check_equal(
		face.race_label.text, tr(GearText.target_name_key(str(thrower["race"]))), "正面：投擲者的種族"
	)
	check(not face.front.visible or not _visible_text(face.front).contains("DEX"), "正面不寫效果")
	await wait_seconds(0.2)
	await screenshot("01_cards_page")
	await _click(face)
	await wait_seconds(CardFace.FLIP_SECONDS + 0.1)
	check(face.showing_back and face.back.visible and not face.front.visible, "點卡片：翻到背面")
	check(face.effects_label.text.contains("DEX +3"), "背面：投擲者卡的效果")
	check_equal(
		face.slots_label.text,
		tr("UI_CARD_PAGE_SLOTS") % GearText.slot_name(GearSlots.HEAD),
		"背面：可插部位"
	)
	await screenshot("01b_card_back")
	await _click(page.card_buttons[RAVAGER])
	check(not face.showing_back, "換一張卡：回到正面")
	await wait_seconds(0.2)
	await screenshot("01c_boss_card_front")
	await _click(page.card_buttons[THROWER])
	await _click(page.filter_buttons[GearSlots.HEAD])
	check_equal(page.card_buttons.keys(), [THROWER], "頭部分頁只有投擲者卡")
	check_equal(page.selected_card, THROWER, "選取的卡在這一頁，保留")
	await wait_seconds(0.2)
	await screenshot("02_cards_head_tab")


func _socket_helm() -> void:
	var panel: CharacterPanel = _panel()
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	await _click(page.slot_buttons[GearSlots.HEAD])
	if not check_equal(page.sockets.socket_buttons.size(), 1, "鐵盔 1 個插槽"):
		return
	var before: float = _dex()
	await _click(page.sockets.socket_buttons[0])
	check(page.sockets.picker.visible, "點空格：挑卡清單")
	check_equal(page.sockets.card_buttons.keys(), [THROWER], "只列頭部的卡（灰霧獵殺者、渡鴉、焚村戰鬼不列）")
	await wait_seconds(0.2)
	await screenshot("03_helm_picker")
	await _click(page.sockets.card_buttons[THROWER])
	var account: Dictionary = SaveManager.account()
	check_equal(CardSockets.count(account, THROWER), 1, "收藏 2 → 1")
	check_equal(CardSockets.socketed_count(account, THROWER), 1, "鑲嵌中 1")
	check(page.sockets.socket_buttons[0].text.contains(CardText.name_of(THROWER)), "插槽顯示卡名")
	check(absf(_dex() - before - 3.0) < EPSILON, "穿著中：DEX +3")


func _socket_amulet() -> void:
	var panel: CharacterPanel = _panel()
	var page: EquipmentPage = panel.equipment_page
	check_equal(panel.equip_item(_amulet), GearLoadout.OK, "穿上護符")
	await _click(page.slot_buttons[GearSlots.ACCESSORY_1])
	if not check_equal(page.sockets.socket_buttons.size(), 3, "護符 3 個插槽"):
		return
	await _click(page.sockets.socket_buttons[0])
	check(page.sockets.picker.visible, "點空格：挑卡清單")
	check_equal(page.sockets.card_buttons.keys(), [RAVEN], "飾品只列渡鴉")
	await _click(page.sockets.card_buttons[RAVEN])
	var account: Dictionary = SaveManager.account()
	check_equal(CardSockets.count(account, RAVEN), 0, "渡鴉卡鑲進護符")
	await _click(page.sockets.socket_buttons[1])
	check(page.sockets.picker.visible, "第 2 格的挑卡清單")
	check(page.sockets.card_buttons.is_empty(), "沒有可以鑲進飾品的卡")
	check_equal(
		page.sockets.picker_hint.text,
		tr("UI_GEAR_SOCKET_NONE") % GearText.slot_name(GearSlots.ACCESSORY),
		"寫出部位"
	)
	(panel.page_holders[page] as ScrollContainer).ensure_control_visible(page.sockets.picker_hint)
	await wait_seconds(0.2)
	await screenshot("04_amulet_no_card")


func _card_detail_and_bag() -> void:
	var panel: CharacterPanel = _panel()
	await _click(panel.tab_buttons[CharacterPanel.TAB_CARDS])
	var page: CardsPage = panel.cards_page
	check_equal(page.filter_slot, GearSlots.HEAD, "切回卡片頁：分頁照舊")
	await _click(page.filter_buttons[CardsPage.FILTER_ALL])
	check_equal(page.selected_card, THROWER, "投擲者卡仍是選取的")
	var helm_name: String = GearText.name_of(GearLoadout.find(SaveManager.account(), _helm))
	var where: String = tr("UI_CARD_PAGE_WORN") % GearText.equip_slot_name(GearSlots.HEAD)
	check(
		page.detail_label.text.contains(tr("UI_CARD_PAGE_HOLDER_ROW") % [helm_name, where]),
		"鑲在：鐵盔（穿著中・頭部）"
	)
	check(page.detail_label.text.contains(tr("UI_CARD_PAGE_COUNTS") % [1, 1]), "收藏 1、鑲嵌中 1")
	await wait_seconds(0.2)
	await screenshot("05_card_detail_socketed")
	await _click(panel.tab_buttons[CharacterPanel.TAB_BAG])
	var bag: BagPage = panel.bag_page
	panel.unequip_slot(GearSlots.ACCESSORY_1)
	bag.refresh()
	await wait_frames(2)
	await _click(bag.row_buttons[_amulet])
	var line_found: bool = false
	for child: Node in bag.detail.lines_box.get_children():
		if child is Label and (child as Label).text.contains(CardText.name_of(RAVEN)):
			line_found = true
	check(line_found, "背包的詳細資料列出鑲著的渡鴉卡")
	await wait_seconds(0.2)
	await screenshot("06_bag_detail_cards")
	check_equal(panel.equip_item(_amulet), GearLoadout.OK, "再穿上護符")


func _remove_and_reinsert() -> void:
	var panel: CharacterPanel = _panel()
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	await _click(page.slot_buttons[GearSlots.HEAD])
	var with_card: float = _dex()
	await _click(page.sockets.socket_buttons[0])
	var account: Dictionary = SaveManager.account()
	check_equal(CardSockets.count(account, THROWER), 2, "卸下免費，回到收藏")
	check(absf(_dex() - (with_card - 3.0)) < EPSILON, "卸下後 DEX 回到原值")
	await _click(page.sockets.socket_buttons[0])
	await _click(page.sockets.card_buttons[THROWER])
	check_equal(
		CardSockets.slots(GearLoadout.find(account, _helm)), PackedStringArray([THROWER]), "鑲回去"
	)
	await wait_seconds(0.2)
	await screenshot("07_helm_socketed")


func _status_affinity() -> void:
	var panel: CharacterPanel = _panel()
	var account: Dictionary = SaveManager.account()
	check(panel.affinity_label != null, "狀態頁有「種族與屬性」")
	var amulet: Dictionary = GearLoadout.find(account, _amulet)
	CardSockets.collection(account)[ESK] = 1
	check_equal(CardSockets.insert(account, amulet, 1, ESK, _catalog), CardSockets.OK, "鑲上厄斯克卡")
	panel.refresh()
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	await wait_frames(SETTLE_FRAMES)
	var expected: String = (
		"\n"
		. join(
			[
				"%s　%s" % [GearText.stat_name("damage_vs:miniboss"), "10.0%"],
				"%s　%s" % [GearText.stat_name("damage_vs:boss"), "10.0%"],
			]
		)
	)
	check_equal(panel.affinity_label.text, expected, "列出對頭目、對災主的傷害")
	await screenshot("07b_status_affinity")
	check_equal(CardSockets.remove(account, amulet, 1), ESK, "卸下厄斯克卡")
	CardSockets.collection(account).erase(ESK)
	panel.refresh()
	check_equal(panel.affinity_label.text, tr("UI_CHARPANEL_AFFINITY_NONE"), "卸下後沒有")


func _saved_and_expedition() -> void:
	var panel: CharacterPanel = _panel()
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉角色面板")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = repo.load_account()
	check_equal(int(account["version"]), SaveSchema.ACCOUNT_VERSION, "帳號檔是目前版本")
	check_equal(int(account["cards"].get(THROWER, 0)), 1, "帳號檔：投擲者卡收藏 1")
	check(not account["cards"].has(RAVEN), "帳號檔：渡鴉卡鑲上了")
	check_equal(int(account["cards"].get(UNKNOWN, 0)), 1, "帳號檔：沒有的卡保留")
	check_equal(
		CardSockets.slots(GearLoadout.find(account, _helm)),
		PackedStringArray([THROWER]),
		"帳號檔：鐵盔的卡"
	)
	check_equal(
		CardSockets.slots(GearLoadout.find(account, _amulet)),
		PackedStringArray([RAVEN, "", ""]),
		"帳號檔：護符的卡"
	)
	var saved: Dictionary = repo.load_character(_character_id)
	check_equal(int(saved["equipped"]["accessory_1"]), _amulet, "角色檔：穿著護符")
	Session.start_expedition(ASHEN)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	var battle: Battle = arena.battle
	battle.director.spawning_enabled = false
	# 穿著同樣的裝備、不算卡片：差值就是卡片給的。
	var no_cards: GearCatalog = GearCatalog.from_game_data()
	no_cards.cards = null
	var bare: CharacterStats = CharacterSheet.stats_of(
		saved, GameData.get_class_data("swordsman"), GameData.balance, account, no_cards
	)
	check(
		absf(battle.stats.attribute(StatIds.DEX) - bare.attribute(StatIds.DEX) - 3.0) < EPSILON,
		"遠征的 DEX +3（投擲者卡）"
	)
	check(
		absf(battle.stats.attribute(StatIds.LUK) - bare.attribute(StatIds.LUK) - 2.0) < EPSILON,
		"遠征的 LUK +2（渡鴉卡）"
	)


## 目前角色穿著的裝備算出的 DEX。
func _dex() -> float:
	var character: Dictionary = Session.character
	var class_data: Dictionary = GameData.get_class_data(str(character["class_id"]))
	return (
		CharacterSheet
		. stats_of(character, class_data, GameData.balance, SaveManager.account(), _catalog)
		. attribute(StatIds.DEX)
	)


## 先把控制項捲進每一層 ScrollContainer 的可見範圍（像玩家用滾輪），再點它的中心。
## 一個容器底下所有 Label 的文字。
static func _visible_text(root: Node) -> String:
	var parts: PackedStringArray = []
	for node: Node in root.find_children("*", "Label", true, false):
		parts.append((node as Label).text)
	return " ".join(parts)


func _click(control: Control) -> void:
	var node: Node = control.get_parent()
	while node != null:
		if node is ScrollContainer:
			(node as ScrollContainer).ensure_control_visible(control)
		node = node.get_parent()
	await wait_frames(2)
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
