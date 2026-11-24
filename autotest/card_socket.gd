extends AutoTestScenario
## card_socket（WP5.4；SV-13 的卡片頁、S1.9-05）：卡片收藏、鑲嵌、卸除，只有穿著中的裝備上的卡片生效。
## 1. 測試角色（劍士）進入 → 補發初始裝備。倉庫放兩件掉落：T1 優良鐵盔（1 插槽，先穿上）、T1 史詩護符
##    （2 插槽，在背包）。收藏：荒原野豬 ×2、食腐渡鴉 ×1、巨牙野豬王 ×1，再加一張資料裡沒有的卡（不列出）。
## 2. C → 卡片頁：收藏 3 種、可鑲嵌的裝備（穿著中的鐵盔在前，背包的護符在後；初始裝備沒有插槽不列）。
## 3. 選野豬卡 → 鑲進鐵盔：收藏 2 → 1、鑲嵌中 1；狀態頁 ATK +9（STR +3）。選渡鴉卡 → 鑲進背包的護符：
##    數值不變（沒穿著不生效）。背包選護符：詳細資料列出鑲著的卡，比較表算進卡片的 LUK。
## 4. 卸下鐵盔上的野豬卡（免費）→ 回到收藏、ATK 回到原值 → 再鑲回去；野豬王卡鑲進護符第 2 格並穿上護符。
## 5. 關閉 → 帳號檔已存（收藏張數、裝備上的卡）→ 出發：遠征的 STR +3、LUK +2、對野獸傷害 ×1.15。
## 存檔放在 user://autotest_save/card_socket，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/card_socket"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "芙蕾雅鑲卡"
const BOAR: String = "card_mob_boar"
const RAVEN: String = "card_mob_raven"
const BOAR_KING: String = "card_mini_boar_king"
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
	await _socket_and_status()
	await _bag_detail()
	await _remove_and_wear()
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
		_gear(generator.generate("eq_amulet", 1, GearItem.QUALITY_EPIC, "swordsman", Rng.new(22))),
	]
	for card: String in [BOAR, BOAR, RAVEN, BOAR_KING]:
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
	check_equal(CardSockets.slots(GearLoadout.find(account, _amulet)).size(), 2, "史詩：2 插槽")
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
	check_equal(page.card_buttons.keys(), [BOAR, RAVEN, BOAR_KING], "收藏 3 種（依資料順序；沒有的卡不列）")
	check_equal(page.summary_label.text, tr("UI_CARD_PAGE_SUMMARY") % [3, 4], "收藏 3 種 4 張")
	check(page.card_buttons[BOAR].text.contains("STR +3"), "野豬卡的效果")
	check(page.card_buttons[BOAR_KING].text.contains(tr("CARD_TARGET_BEAST")), "野豬王卡：對野獸")
	var sockets: Array = page.socket_buttons.keys()
	check_equal(sockets, ["%d:0" % _helm, "%d:0" % _amulet, "%d:1" % _amulet], "鐵盔在前、護符在後")
	check(page.socket_buttons["%d:0" % _helm].disabled, "沒選卡時不能鑲")
	await wait_seconds(0.2)
	await screenshot("01_cards_page")


func _socket_and_status() -> void:
	var panel: CharacterPanel = _panel()
	var page: CardsPage = panel.cards_page
	var before: Dictionary = _derived()
	await _click(page.card_buttons[BOAR])
	check_equal(page.selected_card, BOAR, "選取野豬卡")
	await _click(page.socket_buttons["%d:0" % _helm])
	var account: Dictionary = SaveManager.account()
	check_equal(CardSockets.count(account, BOAR), 1, "收藏 2 → 1")
	check_equal(CardSockets.socketed_count(account, BOAR), 1, "鑲嵌中 1")
	check(page.socket_buttons["%d:0" % _helm].text.contains(CardText.name_of(BOAR)), "插槽顯示卡名")
	var worn: Dictionary = _derived()
	check(absf(worn["atk"] - before["atk"] - 9.0) < EPSILON, "穿著中：ATK +9（STR +3）")
	await _click(page.card_buttons[RAVEN])
	await _click(page.socket_buttons["%d:0" % _amulet])
	check_equal(CardSockets.count(account, RAVEN), 0, "渡鴉卡鑲進護符")
	check_equal(page.selected_card, "", "用完的卡取消選取")
	var unworn: Dictionary = _derived()
	check(absf(unworn["crit_rate"] - worn["crit_rate"]) < 0.00001, "護符沒穿著：LUK 不生效")
	await wait_seconds(0.2)
	await screenshot("02_socketed")
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	check_equal(
		panel.derived_labels["atk"].text,
		CharacterPanel.format_derived("atk", worn["atk"]),
		"狀態頁的 ATK 含卡片"
	)
	await wait_seconds(0.2)
	await screenshot("03_status_with_card")


func _bag_detail() -> void:
	var panel: CharacterPanel = _panel()
	await _click(panel.tab_buttons[CharacterPanel.TAB_BAG])
	var bag: BagPage = panel.bag_page
	await _click(bag.row_buttons[_amulet])
	var detail: GearDetailBox = bag.detail
	var line_found: bool = false
	for child: Node in detail.lines_box.get_children():
		if child is Label and (child as Label).text.contains(CardText.name_of(RAVEN)):
			line_found = true
	check(line_found, "詳細資料列出鑲著的渡鴉卡")
	check(detail.delta_labels.has("luk"), "比較表算進卡片的 LUK")
	await wait_seconds(0.2)
	await screenshot("04_bag_detail_cards")


func _remove_and_wear() -> void:
	var panel: CharacterPanel = _panel()
	await _click(panel.tab_buttons[CharacterPanel.TAB_CARDS])
	var page: CardsPage = panel.cards_page
	var with_card: Dictionary = _derived()
	await _click(page.socket_buttons["%d:0" % _helm])
	var account: Dictionary = SaveManager.account()
	check_equal(CardSockets.count(account, BOAR), 2, "卸下免費，回到收藏")
	check(absf(_derived()["atk"] - (with_card["atk"] - 9.0)) < EPSILON, "卸下後 ATK 回到原值")
	await _click(page.card_buttons[BOAR])
	await _click(page.socket_buttons["%d:0" % _helm])
	await _click(page.card_buttons[BOAR_KING])
	await _click(page.socket_buttons["%d:1" % _amulet])
	check_equal(
		CardSockets.slots(GearLoadout.find(account, _amulet)),
		PackedStringArray([RAVEN, BOAR_KING]),
		"護符：渡鴉 + 野豬王"
	)
	check_equal(panel.equip_item(_amulet), GearLoadout.OK, "穿上護符")
	panel.select_tab(CharacterPanel.TAB_CARDS)
	await wait_frames(SETTLE_FRAMES)
	check(page.socket_buttons.keys()[1] == "%d:0" % _amulet, "穿上後護符排在穿著中")
	await wait_seconds(0.2)
	await screenshot("05_all_worn")


func _saved_and_expedition() -> void:
	var panel: CharacterPanel = _panel()
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉角色面板")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = repo.load_account()
	check_equal(int(account["cards"].get(BOAR, 0)), 1, "帳號檔：野豬卡收藏 1")
	check(not account["cards"].has(RAVEN), "帳號檔：渡鴉卡都鑲上了")
	check_equal(int(account["cards"].get(UNKNOWN, 0)), 1, "帳號檔：沒有的卡保留")
	check_equal(
		CardSockets.slots(GearLoadout.find(account, _helm)), PackedStringArray([BOAR]), "帳號檔：鐵盔的卡"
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
	var bare: CharacterStats = CharacterSheet.stats_of(
		saved, GameData.get_class_data("swordsman"), GameData.balance, {}, null
	)
	check(
		absf(battle.stats.attribute(StatIds.STR) - bare.attribute(StatIds.STR) - 3.0) < EPSILON,
		"遠征的 STR +3（野豬卡）"
	)
	check(
		absf(battle.stats.attribute(StatIds.LUK) - bare.attribute(StatIds.LUK) - 2.0) < EPSILON,
		"遠征的 LUK +2（渡鴉卡）"
	)
	var boar_type: int = -1
	for k: int in battle.roster.size():
		if str(battle.roster[k].get("id", "")) == "mob_boar":
			boar_type = k
	if check(boar_type >= 0, "灰燼原野有荒原野豬"):
		check(absf(battle.hits.type_multipliers[boar_type] - 1.15) < 0.0001, "對野獸傷害 ×1.15（野豬王卡）")


func _derived() -> Dictionary:
	var character: Dictionary = Session.character
	var class_data: Dictionary = GameData.get_class_data(str(character["class_id"]))
	var result: Dictionary = {}
	for row: Dictionary in CharacterSheet.derived(
		CharacterSheet.stats_of(
			character, class_data, GameData.balance, SaveManager.account(), _catalog
		),
		int(character.get("base_level", 1)),
		GameData.balance
	):
		result[str(row[CharacterSheet.KEY_ID])] = float(row[CharacterSheet.KEY_VALUE])
	return result


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
