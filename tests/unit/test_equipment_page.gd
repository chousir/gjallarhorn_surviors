extends GutTest
## 角色面板的裝備頁與面板尺寸（SV-13）：「此欄位可替換」只列這一欄現在能穿的、比較照實際會換下的算
## （飾品有空欄時比較對象是空的）、卡片插槽在裝備頁鑲上與卸下、六個分頁的面板一樣大。

const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"
const MINER: String = "card_mob_dvergr_miner"
const THROWER: String = "card_mob_ember_thrower"

var _catalog: GearCatalog
var _generator: GearGenerator


func before_all() -> void:
	_catalog = GearCatalog.from_game_data()
	_generator = GearGenerator.new(_catalog)


func _hero(account: Dictionary, class_id: String = SWORDSMAN, id: String = "hero") -> Dictionary:
	var character: Dictionary = {"id": id, "name": id, "class_id": class_id, "base_level": 1}
	GearLoadout.grant_starter_gear(
		account, character, GameData.get_class_data(class_id), _generator
	)
	return character


## 一件裝備加進倉庫並發 uid（slots：卡片插槽數）。
static func _store(account: Dictionary, base: String, value: float, slots: int = 0) -> int:
	var empty: Array[Dictionary] = []
	var item: Dictionary = GearItem.make(
		base, 1, GearItem.QUALITY_UNCOMMON, value, empty, {}, slots, false
	)
	var uid: int = maxi(1, int(account.get(GearLoadout.KEY_NEXT_UID, 1)))
	item[GearItem.KEY_UID] = uid
	account[GearLoadout.KEY_NEXT_UID] = uid + 1
	GearLoadout.storage(account).append(item)
	return uid


static func _uids(list: Array[Dictionary]) -> Array[int]:
	var result: Array[int] = []
	for item: Dictionary in list:
		result.append(int(item[GearItem.KEY_UID]))
	return result


func _panel(hero: Dictionary, account: Dictionary) -> CharacterPanel:
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	panel.open(hero, account, {})
	panel.select_tab(CharacterPanel.TAB_EQUIPMENT)
	return panel


## 候選：只列這一欄的部位、職業能穿、別的角色沒穿著；戰備值大的在前；雙手武器時盾牌欄沒有候選。
func test_candidates_filter() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	var weak: int = _store(account, "eq_iron_helm", 2.0)
	var strong: int = _store(account, "eq_iron_helm", 6.0)
	var taken: int = _store(account, "eq_iron_helm", 4.0)
	var staff: int = _store(account, "eq_oak_staff", 9.0)
	_store(account, "eq_arm_ring", 3.0)
	var others: Dictionary = {taken: "別人"}
	assert_eq(
		_uids(GearBag.candidates(account, hero, "head", _catalog, others)),
		[strong, weak] as Array[int],
		"頭部：戰備值大的在前；別人穿著的不列"
	)
	assert_false(_uids(GearBag.candidates(account, hero, "weapon", _catalog)).has(staff), "劍士不能拿法杖")
	var greatsword: int = _store(account, "eq_greatsword", 9.0)
	var shield: int = _store(account, "eq_kite_shield", 3.0)
	assert_true(_uids(GearBag.candidates(account, hero, "shield", _catalog)).has(shield))
	assert_eq(GearLoadout.equip(account, hero, greatsword, _catalog), GearLoadout.OK)
	assert_true(GearBag.candidates(account, hero, "shield", _catalog).is_empty(), "雙手武器時不能裝盾")


## 飾品：點了有裝備的飾品 1，另一欄空著時穿上會放空欄，比較對象是空的（不是飾品 1 那件）。
func test_accessory_compare_follows_target() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	var first: int = _store(account, "eq_amulet", 2.0)
	var second: int = _store(account, "eq_arm_ring", 3.0)
	assert_eq(GearLoadout.equip(account, hero, first, _catalog), GearLoadout.OK)
	var panel: CharacterPanel = _panel(hero, account)
	var page: EquipmentPage = panel.equipment_page
	page.select_slot("accessory_1")
	assert_true(page.candidates.row_buttons.has(second))
	page.select_candidate(second)
	var none: Array[Dictionary] = []
	assert_eq(
		page.compare.compare_header.text, BagPage.compare_title("accessory_2", none), "比較對象是空的飾品 2"
	)
	page.candidates.equip_buttons[second].pressed.emit()
	assert_eq(GearLoadout.uid_in(hero, "accessory_1"), first, "飾品 1 不動")
	assert_eq(GearLoadout.uid_in(hero, "accessory_2"), second, "放進空的飾品 2")
	var third: int = _store(account, "eq_arm_ring", 4.0)
	page.select_slot("accessory_1")
	page.candidates.equip_buttons[third].pressed.emit()
	assert_eq(GearLoadout.uid_in(hero, "accessory_1"), third, "兩欄都有時換掉點選的那欄")
	assert_eq(GearLoadout.uid_in(hero, "accessory_2"), second)


## 卡片插槽：點空格列出收藏中能鑲這個部位的卡、點一張鑲上；點已鑲的那格卸下回到收藏；都發 gear_changed
## （存檔）。卡片資料自己給（投擲者只能頭部、礦工只能武器），不讀現行資料的部位。
func test_sockets_on_equipment_page() -> void:
	var account: Dictionary = {"cards": {THROWER: 1, MINER: 1}}
	var hero: Dictionary = _hero(account)
	var helm: int = _store(account, "eq_iron_helm", 3.0, 2)
	assert_eq(GearLoadout.equip(account, hero, helm, _catalog), GearLoadout.OK)
	var panel: CharacterPanel = _panel(hero, account)
	panel.catalog.cards = (
		CardCatalog
		. new(
			{
				"cards":
				[
					{"id": MINER, "slots": ["weapon"], "effects": [{"stat": "str", "value": 3}]},
					{"id": THROWER, "slots": ["head"], "effects": [{"stat": "dex", "value": 3}]},
				]
			}
		)
	)
	watch_signals(panel)
	var page: EquipmentPage = panel.equipment_page
	page.select_slot("head")
	assert_true(page.sockets.visible, "有插槽時顯示")
	assert_eq(page.sockets.socket_buttons.size(), 2)
	assert_false(page.sockets.picker.visible, "還沒點空格")
	page.sockets.socket_buttons[1].pressed.emit()
	assert_true(page.sockets.picker.visible, "點空格列出卡片")
	assert_eq(page.sockets.card_buttons.keys(), [THROWER], "只列能鑲頭部的卡")
	page.sockets.card_buttons[THROWER].pressed.emit()
	var item: Dictionary = GearLoadout.find(account, helm)
	assert_eq(CardSockets.slots(item), PackedStringArray(["", THROWER]), "鑲進點的那一格")
	assert_eq(CardSockets.count(account, THROWER), 0, "收藏扣一張")
	assert_false(page.sockets.picker.visible, "鑲完收起")
	assert_signal_emit_count(panel, "gear_changed", 1)
	page.sockets.socket_buttons[0].pressed.emit()
	assert_true(page.sockets.card_buttons.is_empty(), "頭部的卡用完：礦工卡也不列")
	assert_eq(
		page.sockets.picker_hint.text,
		tr("UI_GEAR_SOCKET_NONE") % GearText.slot_name(GearSlots.HEAD),
		"寫出部位"
	)
	page.sockets.socket_buttons[1].pressed.emit()
	assert_eq(CardSockets.slots(item), PackedStringArray(["", ""]), "點已鑲的那格卸下")
	assert_eq(CardSockets.count(account, THROWER), 1, "回到收藏")
	assert_signal_emit_count(panel, "gear_changed", 2)
	page.select_slot("weapon")
	var weapon: Dictionary = GearLoadout.find(account, GearLoadout.uid_in(hero, "weapon"))
	assert_eq(page.sockets.visible, not CardSockets.slots(weapon).is_empty(), "沒有插槽時隱藏")


## 六個分頁的面板一樣大（固定 PANEL_SIZE；內容多的頁面在裡面捲動，不撐大面板）。
func test_every_tab_same_size() -> void:
	for class_id: String in [SWORDSMAN, MAGE]:
		var account: Dictionary = {}
		var hero: Dictionary = _hero(account, class_id)
		for k: int in 12:
			_store(account, "eq_iron_helm", 2.0 + k)
		var panel: CharacterPanel = _panel(hero, account)
		for tab: String in CharacterPanel.TABS:
			panel.select_tab(tab)
			await get_tree().process_frame
			await get_tree().process_frame
			assert_eq(
				panel.panel_box.size, CharacterPanel.PANEL_SIZE, "%s %s 的面板大小" % [class_id, tab]
			)
		panel.select_tab(CharacterPanel.TAB_EQUIPMENT)
		for slot: String in GearSlots.EQUIP_SLOTS:
			panel.equipment_page.select_slot(slot)
			await get_tree().process_frame
			assert_eq(
				panel.panel_box.size, CharacterPanel.PANEL_SIZE, "%s 裝備頁 %s" % [class_id, slot]
			)
