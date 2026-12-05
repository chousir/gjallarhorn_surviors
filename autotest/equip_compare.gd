extends AutoTestScenario
## equip_compare（SV-13、SX-09、SX-10、S1.9-03、S1.8-01）：角色面板的裝備頁、背包、比較、穿脫。
## 1. 測試角色（劍士 Base Lv.5）進入 → 補發初始裝備（GS 40）。倉庫放 6 件掉落：T2 稀有闊劍、T1 史詩
##    雙手巨劍、T2 優良鐵盔、T1 傳說護符、法師的符文法袍（職業不符）、另一個角色穿著的臂環。
## 2. C → 裝備頁（8 欄分在預覽兩側、全身戰備值）→ 背包（新取得、職業不符、別人穿著中、沒有「穿上」）
##    → 點巨劍：比較表換下闊劍與鳶盾（DEF 是損失，紅字）→ 排序、篩選。
## 3. 裝備頁點武器欄 →「此欄位可替換」點 T2 闊劍 →「比較」格 →「裝備」；頭部欄穿上鐵盔（有 2 個插槽）
##    → 狀態頁的 ATK、DEF 減傷、最大 HP 和 CharacterSheet 一致 → 鐵盔點空的插槽、選卡鑲上 → 卸下鐵盔
##    → 武器欄換巨劍：盾牌欄被佔用、沒有候選 → 階級的 tooltip。
## 4. 關閉 → 角色檔與帳號檔已存（穿著、新取得已清掉）→ 統領的選圖介面顯示新的戰備值
##    → 出發：遠征的武器類別是雙手劍、沒有盾、ATK = 巨劍。
## 存檔放在 user://autotest_save/equip_compare，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/equip_compare"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "芙蕾雅裝備"
const OTHER_NAME: String = "洛基借用"
const EPSILON: float = 0.01
## 頭部的卡（鐵盔能鑲）與武器的卡（鐵盔不能鑲，挑卡清單不列）。
const CARD: String = "card_mob_ember_thrower"
const WEAPON_CARD: String = "card_mini_pyre_ravager"

var _hub: Hub
var _character_id: String = ""
var _catalog: GearCatalog
## 放進倉庫的掉落：名稱 → uid。
var _uids: Dictionary[String, int] = {}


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
	await _equipment_page()
	await _bag_and_compare()
	await _equip_and_status()
	await _two_handed()
	await _saved_and_expedition()


## 建角色、補發初始裝備、放 6 件掉落；另一個角色（魔法師）穿著臂環。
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
	var other: Dictionary = repo.create_character(
		{"name": OTHER_NAME, "class_id": "mage", "gender": "male"}
	)
	if not check(not created.is_empty() and not other.is_empty(), "建立兩個測試角色"):
		return false
	created["base_level"] = 5
	_character_id = str(created["id"])
	var account: Dictionary = SaveManager.account()
	var generator: GearGenerator = GearGenerator.new(_catalog)
	var drop_list: Array[Dictionary] = []
	for spec: Array in [
		["broadsword", "eq_broadsword", 2, GearItem.QUALITY_EPIC, "swordsman", 11],
		["greatsword", "eq_greatsword", 1, GearItem.QUALITY_LEGENDARY, "swordsman", 12],
		["helm", "eq_iron_helm", 2, GearItem.QUALITY_UNCOMMON, "swordsman", 13],
		["amulet", "eq_amulet", 1, GearItem.QUALITY_LEGENDARY, "swordsman", 14],
		["robe", "eq_rune_robe", 1, GearItem.QUALITY_RARE, "mage", 15],
		["ring", "eq_arm_ring", 1, GearItem.QUALITY_UNCOMMON, "mage", 16],
	]:
		var item: Dictionary = generator.generate(
			str(spec[1]), int(spec[2]), int(spec[3]), str(spec[4]), Rng.new(int(spec[5]))
		)
		drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item})
	# 鐵盔改成 2 個插槽、收藏放 1 張卡（裝備頁鑲卡用）。
	(drop_list[2][GearDrops.KEY_ITEM] as Dictionary)[GearItem.KEY_CARDS] = ["", ""]
	CardSockets.collection(account)[CARD] = 1
	CardSockets.collection(account)[WEAPON_CARD] = 1
	var stored: Array = GearDrops.deposit(account, drop_list)[GearDrops.KEY_GEAR_LIST]
	var names: Array[String] = ["broadsword", "greatsword", "helm", "amulet", "robe", "ring"]
	for i: int in names.size():
		_uids[names[i]] = int((stored[i] as Dictionary)[GearItem.KEY_UID])
	# 另一個角色：發初始裝備並穿上臂環（存檔，讓 Session.worn_by_others 從檔案讀到）。
	GearLoadout.grant_starter_gear(account, other, GameData.get_class_data("mage"), generator)
	check_equal(
		GearLoadout.equip(account, other, _uids["ring"], _catalog), GearLoadout.OK, "洛基穿上臂環"
	)
	check(repo.save_character(other), "存洛基的角色檔")
	check(repo.save_character(created), "存測試角色")
	Session.select_character(created)
	check(bool(created[GearLoadout.KEY_STARTER_GRANTED]), "進入時補發初始裝備")
	_uids["starter_sword"] = GearLoadout.uid_in(created, "weapon")
	_uids["starter_shield"] = GearLoadout.uid_in(created, "shield")
	check_equal(GearLoadout.gear_score(account, created, _catalog), 40.0, "初始裝備的 GS 40")
	return true


func _equipment_page() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	if not check(panel.visible, "C → 角色面板"):
		return
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	check(page.visible and not panel.placeholder_page.visible, "裝備頁已開放")
	check(page.slot_buttons["weapon"].text.contains(tr("GEAR_EQ_BROADSWORD")), "武器欄：鍛鋼闊劍")
	check(page.slot_buttons["head"].text.contains(tr("UI_GEAR_SLOT_EMPTY")), "頭部是空的")
	check_equal(page.score_label.text, tr("UI_GEAR_TOTAL_SCORE") % "40", "全身戰備值 40")
	check(page.unequip_button.disabled, "武器欄不能卸下")
	page.preview.face(0.4)
	await wait_seconds(0.3)
	await screenshot("01_equipment")


func _bag_and_compare() -> void:
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_BAG])
	var bag: BagPage = panel.bag_page
	check(bag.visible, "背包頁")
	check_equal(bag.row_buttons.size(), 6, "6 件（法師的初始裝備看不到）")
	check_equal(bag.count_label.text, tr("UI_GEAR_BAG_COUNT") % [6, 5], "新取得 5 件（洛基穿上的臂環已不是新的）")
	check(bag.row_buttons[_uids["robe"]].text.contains(tr("UI_GEAR_ROW_CLASS")), "法袍：職業不符")
	check(
		bag.row_buttons[_uids["ring"]].text.contains(tr("UI_GEAR_ROW_WORN_BY_OTHER")), "臂環：別的角色穿著中"
	)
	check(not "equip_button" in bag, "背包沒有「穿上」")
	await wait_seconds(0.2)
	await screenshot("02_bag")
	await _click(bag.row_buttons[_uids["greatsword"]])
	check_equal(bag.selected_uid, _uids["greatsword"], "選取巨劍")
	check(
		not bool(GearLoadout.find(SaveManager.account(), _uids["greatsword"])[GearItem.KEY_NEW]),
		"選取後清掉新取得"
	)
	var detail: GearDetailBox = bag.detail
	check(detail.compare_header.text.contains(tr("GEAR_EQ_KITE_SHIELD")), "比較：換下鳶盾")
	check(detail.compare_header.text.contains(tr("GEAR_EQ_BROADSWORD")), "比較：換下闊劍")
	_check_two_handed_rows(detail)
	await wait_seconds(0.2)
	await screenshot("03_compare_two_handed")
	await _click(bag.row_buttons[_uids["ring"]])
	check(detail.note_label.text.contains(OTHER_NAME), "別人穿著的：說明誰穿著")
	await _click(bag.sort_buttons[GearBag.SORT_GEAR_SCORE])
	var order: Array[Dictionary] = bag.visible_items()
	var sorted_ok: bool = true
	for i: int in order.size() - 1:
		if GearItem.gear_score(order[i], _catalog) < GearItem.gear_score(order[i + 1], _catalog):
			sorted_ok = false
	check(sorted_ok, "依戰備值排序（大的在前）")
	await _click(bag.filter_buttons["weapon"])
	check_equal(bag.row_buttons.size(), 2, "篩選武器：2 件")
	await wait_seconds(0.2)
	await screenshot("04_sorted_filtered")
	await _click(bag.filter_buttons[GearBag.FILTER_ALL])


## 換下闊劍與鳶盾的比較表：DEF 下降紅字、ATK 上升綠字。
func _check_two_handed_rows(detail: GearDetailBox) -> void:
	if check(detail.delta_labels.has("def"), "有 DEF 列"):
		check(detail.delta_labels["def"].text.begins_with("▼"), "DEF 下降（盾牌的）")
		check_equal(
			detail.delta_labels["def"].get_theme_color("font_color"), GearText.DOWN_COLOR, "下降是紅字"
		)
	if check(detail.delta_labels.has("equipment_atk"), "有 ATK 列"):
		check(detail.delta_labels["equipment_atk"].text.begins_with("▲"), "ATK 上升")
		check_equal(
			detail.delta_labels["equipment_atk"].get_theme_color("font_color"),
			GearText.UP_COLOR,
			"上升是綠字"
		)


## 裝備頁：點欄 → 點候選（比較格）→「裝備」。
func _equip_from_page(page: EquipmentPage, slot: String, name: String) -> void:
	await _click(page.slot_buttons[slot])
	var uid: int = _uids[name]
	if not check(page.candidates.row_buttons.has(uid), "%s 欄的候選有 %s" % [slot, name]):
		return
	await _click(page.candidates.row_buttons[uid])
	check_equal(page.candidate_uid, uid, "比較格顯示 %s" % name)
	check(page.compare.delta_labels.has(GearBag.STAT_GEAR_SCORE), "比較格有戰備值列")
	await _click(page.candidates.equip_buttons[uid])
	check_equal(GearLoadout.uid_in(Session.character, slot), uid, "穿上 %s" % name)


func _equip_and_status() -> void:
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	var before: Dictionary = _derived()
	await _click(page.slot_buttons["weapon"])
	check(page.candidates.row_buttons.has(_uids["greatsword"]), "武器候選：巨劍")
	check(not page.candidates.row_buttons.has(_uids["robe"]), "法袍不是武器候選")
	check(page.compare.delta_labels.is_empty(), "還沒點候選：比較格只有說明")
	await _equip_from_page(page, "weapon", "broadsword")
	check(page.candidates.row_buttons.has(_uids["starter_sword"]), "換下的初始闊劍成為候選")
	await _click(page.slot_buttons["accessory_1"])
	check(not page.candidates.row_buttons.has(_uids["ring"]), "別人穿著的臂環不是候選")
	await _equip_from_page(page, "head", "helm")
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	var after: Dictionary = _derived()
	var sword: Dictionary = GearLoadout.find(SaveManager.account(), _uids["broadsword"])
	var values: Dictionary[StringName, float] = GearItem.stat_values(sword, _catalog)
	var expected_atk: float = Formulas.attack_with_pct(
		(
			before["atk"]
			+ (values.get(StatIds.EQUIPMENT_ATK, 0.0) - 35.0)
			+ 3.0 * values.get(StatIds.STR, 0.0)
		),
		values.get(StatIds.ATK_PCT, 0.0)
	)
	check(
		absf(after["atk"] - expected_atk) < EPSILON,
		(
			"ATK %.1f → %.1f =（原本 + 武器 ATK 差 + 3 × STR）×（1 + ATK%%）= %.1f"
			% [before["atk"], after["atk"], expected_atk]
		)
	)
	check(after["def"] > before["def"], "DEF 減傷變高")
	for id: String in ["atk", "def", "max_hp", "crit_rate"]:
		check_equal(
			panel.derived_labels[id].text,
			CharacterPanel.format_derived(id, after[id]),
			"狀態頁的 %s = 角色檔 + 裝備" % id
		)
	await wait_seconds(0.2)
	await screenshot("06_status_after_equip")
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	await _click(page.slot_buttons["head"])
	await _sockets(page)
	await _click(page.slot_buttons["head"])
	check(not page.unequip_button.disabled, "頭部可以卸下")
	await _click(page.unequip_button)
	check_equal(GearLoadout.uid_in(Session.character, "head"), 0, "卸下鐵盔")
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	var removed: Dictionary = _derived()
	check_equal(
		panel.derived_labels["def"].text,
		CharacterPanel.format_derived("def", removed["def"]),
		"卸下後狀態頁的 DEF 減傷更新"
	)
	check(removed["def"] < after["def"], "DEF 減傷回到沒有頭盔的值")


## 鐵盔的插槽：點空的第 1 格 → 列出收藏中能鑲頭部的卡 → 點卡鑲上；武器欄點巨劍，截圖裝備頁三格。
func _sockets(page: EquipmentPage) -> void:
	var helm: Dictionary = GearLoadout.find(SaveManager.account(), _uids["helm"])
	if not check_equal(page.sockets.socket_buttons.size(), 2, "鐵盔 2 個插槽"):
		return
	await _click(page.sockets.socket_buttons[0])
	check(page.sockets.picker.visible, "點空格：列出收藏的卡")
	if not check(page.sockets.card_buttons.has(CARD), "列出頭部的卡"):
		return
	check(not page.sockets.card_buttons.has(WEAPON_CARD), "武器的卡不列（只能鑲武器）")
	await wait_seconds(0.2)
	await screenshot("05a_socket_picker")
	await _click(page.sockets.card_buttons[CARD])
	check_equal(CardSockets.slots(helm), PackedStringArray([CARD, ""]), "鑲進第 1 格")
	check_equal(CardSockets.count(SaveManager.account(), CARD), 0, "收藏扣一張")
	check(page.sockets.socket_buttons[0].text.contains(CardText.name_of(CARD)), "插槽顯示卡名")
	await _click(page.slot_buttons["weapon"])
	await _click(page.candidates.row_buttons[_uids["greatsword"]])
	await wait_seconds(0.3)
	await screenshot("05_equipment_three_boxes")


func _two_handed() -> void:
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	await _click(page.slot_buttons["weapon"])
	await _click(page.candidates.row_buttons[_uids["greatsword"]])
	var header: String = page.compare.compare_header.text
	check(header.contains(tr("GEAR_EQ_KITE_SHIELD")), "比較格：換下鳶盾")
	check(header.contains(tr("GEAR_EQ_BROADSWORD")), "比較格：換下闊劍")
	_check_two_handed_rows(page.compare)
	var rect: Rect2 = _panel_rect(panel)
	check(rect.position.y >= 0.0 and rect.end.y <= 1080.0, "面板在畫面內（%s）" % str(rect))
	var scroll: ScrollContainer = panel.page_holders[page] as ScrollContainer
	check(await wheel_scrolls(scroll, "裝備頁"), "長比較表時裝備頁要捲動")
	await wait_seconds(0.2)
	await screenshot("07_compare_long")
	await _click(page.candidates.equip_buttons[_uids["greatsword"]])
	check_equal(GearLoadout.uid_in(Session.character, "weapon"), _uids["greatsword"], "穿上巨劍")
	check_equal(GearLoadout.uid_in(Session.character, "shield"), 0, "盾牌卸下")
	check(page.slot_buttons["shield"].text.contains(tr("UI_GEAR_SLOT_BLOCKED")), "盾牌欄被雙手武器佔用")
	await _click(page.slot_buttons["shield"])
	check(page.candidates.row_buttons.is_empty(), "雙手武器時盾牌欄沒有候選")
	check(page.candidates.empty_label.visible, "候選寫（沒有）")
	check_equal(page.detail.name_label.text, tr("UI_GEAR_SHIELD_BLOCKED_SLOT"), "說明盾牌欄被佔用")
	await _click(page.slot_buttons["weapon"])
	await move_mouse(page.detail.summary_label.get_global_rect().get_center())
	await wait_seconds(1.2)
	await screenshot("08_two_handed_tier_tip")


func _saved_and_expedition() -> void:
	var panel: CharacterPanel = _hub.hud.character_panel
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉角色面板")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = repo.load_account()
	var saved: Dictionary = repo.load_character(_character_id)
	check_equal(int(saved["equipped"]["weapon"]), _uids["greatsword"], "角色檔：武器是巨劍")
	check(not saved["equipped"].has("shield"), "角色檔：沒有盾")
	check(not saved["equipped"].has("head"), "角色檔：頭部已卸下")
	for name: String in ["broadsword", "greatsword", "helm", "ring"]:
		check(
			not bool(GearLoadout.find(account, _uids[name])[GearItem.KEY_NEW]),
			"帳號檔：%s 不再是新取得" % name
		)
	check(bool(GearLoadout.find(account, _uids["amulet"])[GearItem.KEY_NEW]), "沒看過的護符還是新取得")
	var gs: int = _hub.gear_score()
	check_equal(
		float(gs),
		floorf(GearLoadout.gear_score(account, saved, _catalog) + 0.0001),
		"主城的戰備值 = 存檔的穿著"
	)
	check(gs > 40, "戰備值 40 → %d" % gs)
	_hub.open_expedition()
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hub.hud.expedition.gs_label.text, tr("UI_EXPEDITION_GS") % gs, "選圖介面的戰備值")
	await wait_seconds(0.2)
	await screenshot("09_expedition_gs")
	_hub.hud.expedition.close()
	Session.start_expedition(ASHEN)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	var battle: Battle = arena.battle
	battle.director.spawning_enabled = false
	check_equal(battle.stats.weapon_class, "two_hand_sword", "遠征的武器類別 = 巨劍")
	check(not battle.stats.has_shield, "遠征沒有盾")
	var greatsword: Dictionary = GearLoadout.find(SaveManager.account(), _uids["greatsword"])
	check(
		(
			absf(
				(
					battle.stats.block.value_of(StatIds.EQUIPMENT_ATK)
					- GearItem.stat_values(greatsword, _catalog).get(StatIds.EQUIPMENT_ATK, 0.0)
				)
			)
			< EPSILON
		),
		"遠征的裝備 ATK = 巨劍（基礎數值 + 附加能力的 ATK）"
	)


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


## 角色面板外框（PanelContainer）在畫面上的範圍。
static func _panel_rect(panel: CharacterPanel) -> Rect2:
	for child: Node in panel.get_children():
		if child is PanelContainer:
			return (child as PanelContainer).get_global_rect()
	return Rect2()


## 點一個控制項（在捲動容器裡的先捲到看得見；外層的頁面捲動與內層的清單捲動都要）。
func _click(control: Control) -> void:
	var parent: Node = control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(control)
			await wait_frames(2)
		parent = parent.get_parent()
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
