extends AutoTestScenario
## equip_compare（WP5.3；SV-13、SX-09、SX-10、S1.9-03、S1.8-01）：角色面板的裝備頁、背包、比較、穿脫。
## 1. 測試角色（劍士 Base Lv.5）進入 → 補發初始裝備（GS 40）。倉庫放 6 件掉落：T2 稀有闊劍、T1 史詩
##    雙手巨劍、T2 優良鐵盔、T1 傳說護符、法師的符文法袍（職業不符）、另一個角色穿著的臂環。
## 2. C → 裝備頁（8 欄、預覽、全身戰備值）→ 背包（新取得、職業不符、別人穿著中）→ 點巨劍：比較表
##    換下闊劍與鳶盾（DEF 是損失，紅字）→ 排序、篩選。
## 3. 穿上 T2 闊劍與鐵盔 → 狀態頁的 ATK、DEF 減傷、最大 HP 和 CharacterSheet 一致 → 卸下鐵盔回到原值
##    → 穿上巨劍：盾牌欄被佔用、盾牌不能裝 → 階級的 tooltip。
## 4. 關閉 → 角色檔與帳號檔已存（穿著、新取得已清掉）→ 統領的選圖介面顯示新的戰備值
##    → 出發：遠征的武器類別是雙手劍、沒有盾、ATK = 巨劍。
## 存檔放在 user://autotest_save/equip_compare，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/equip_compare"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "芙蕾雅裝備"
const OTHER_NAME: String = "洛基借用"
const EPSILON: float = 0.01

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
		["broadsword", "eq_broadsword", 2, GearItem.QUALITY_RARE, "swordsman", 11],
		["greatsword", "eq_greatsword", 1, GearItem.QUALITY_EPIC, "swordsman", 12],
		["helm", "eq_iron_helm", 2, GearItem.QUALITY_UNCOMMON, "swordsman", 13],
		["amulet", "eq_amulet", 1, GearItem.QUALITY_LEGENDARY, "swordsman", 14],
		["robe", "eq_rune_robe", 1, GearItem.QUALITY_RARE, "mage", 15],
		["ring", "eq_arm_ring", 1, GearItem.QUALITY_UNCOMMON, "mage", 16],
	]:
		var item: Dictionary = generator.generate(
			str(spec[1]), int(spec[2]), int(spec[3]), str(spec[4]), Rng.new(int(spec[5]))
		)
		drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item})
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
	check(bag.equip_button.disabled, "沒選取時不能穿")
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
	check(detail.delta_labels.has("def"), "有 DEF 列")
	if detail.delta_labels.has("def"):
		check(detail.delta_labels["def"].text.begins_with("▼"), "DEF 下降（盾牌的）")
		check_equal(
			detail.delta_labels["def"].get_theme_color("font_color"), GearText.DOWN_COLOR, "下降是紅字"
		)
	check(detail.delta_labels["equipment_atk"].text.begins_with("▲"), "ATK 上升")
	check_equal(
		detail.delta_labels["equipment_atk"].get_theme_color("font_color"),
		GearText.UP_COLOR,
		"上升是綠字"
	)
	check(not bag.equip_button.disabled, "巨劍可以穿")
	await wait_seconds(0.2)
	await screenshot("03_compare_two_handed")
	await _click(bag.row_buttons[_uids["ring"]])
	check(bag.equip_button.disabled, "別人穿著的不能穿")
	check(detail.note_label.text.contains(OTHER_NAME), "說明誰穿著")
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


func _equip_and_status() -> void:
	var panel: CharacterPanel = _hub.hud.character_panel
	var bag: BagPage = panel.bag_page
	var before: Dictionary = _derived()
	await _click(bag.row_buttons[_uids["broadsword"]])
	await _click(bag.equip_button)
	check_equal(GearLoadout.uid_in(Session.character, "weapon"), _uids["broadsword"], "穿上 T2 闊劍")
	check(not bag.row_buttons.has(_uids["broadsword"]), "穿上後不在背包")
	check(bag.row_buttons.has(_uids["starter_sword"]), "換下的初始闊劍回到背包")
	await _click(bag.row_buttons[_uids["helm"]])
	await _click(bag.equip_button)
	check_equal(GearLoadout.uid_in(Session.character, "head"), _uids["helm"], "穿上鐵盔")
	await _click(panel.tab_buttons[CharacterPanel.TAB_STATUS])
	var after: Dictionary = _derived()
	var sword: Dictionary = GearLoadout.find(SaveManager.account(), _uids["broadsword"])
	var str_bonus: float = GearItem.stat_values(sword, _catalog).get(StatIds.STR, 0.0)
	check(
		(
			absf(
				(
					after["atk"]
					- before["atk"]
					- (GearItem.base_value(sword, _catalog) - 35.0)
					- 3.0 * str_bonus
				)
			)
			< EPSILON
		),
		"ATK %.0f → %.0f = 武器差 + 3 × STR 詞綴" % [before["atk"], after["atk"]]
	)
	check(after["def"] > before["def"], "DEF 減傷變高")
	for id: String in ["atk", "def", "max_hp", "crit_rate"]:
		check_equal(
			panel.derived_labels[id].text,
			CharacterPanel.format_derived(id, after[id]),
			"狀態頁的 %s = 角色檔 + 裝備" % id
		)
	await wait_seconds(0.2)
	await screenshot("05_status_after_equip")
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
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


func _two_handed() -> void:
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	var page: EquipmentPage = panel.equipment_page
	await _click(page.slot_buttons["weapon"])
	await _click(page.change_button)
	var bag: BagPage = panel.bag_page
	check_equal(panel.current_tab, CharacterPanel.TAB_BAG, "更換 → 背包")
	check_equal(bag.filter_slot, "weapon", "只列武器")
	await _click(bag.row_buttons[_uids["greatsword"]])
	# 換下的是 T2 稀有闊劍 + 鳶盾：比較表最長的情況之一，面板不能超出畫面。
	var rect: Rect2 = _panel_rect(panel)
	check(rect.position.y >= 0.0 and rect.end.y <= 1080.0, "面板在畫面內（%s）" % str(rect))
	await wait_seconds(0.2)
	await screenshot("06_compare_long")
	await _click(bag.equip_button)
	check_equal(GearLoadout.uid_in(Session.character, "shield"), 0, "盾牌卸下")
	await _click(bag.filter_buttons["shield"])
	if check(bag.row_buttons.has(_uids["starter_shield"]), "鳶盾在背包"):
		await _click(bag.row_buttons[_uids["starter_shield"]])
		check(bag.equip_button.disabled, "雙手武器時不能裝盾")
		check_equal(bag.detail.note_label.text, tr("UI_GEAR_DENY_SHIELD_BLOCKED"), "說明原因")
	await move_mouse(bag.detail.summary_label.get_global_rect().get_center())
	await wait_seconds(1.2)
	await screenshot("07_shield_blocked_tier_tip")
	await _click(panel.tab_buttons[CharacterPanel.TAB_EQUIPMENT])
	check(page.slot_buttons["shield"].text.contains(tr("UI_GEAR_SLOT_BLOCKED")), "盾牌欄被雙手武器佔用")
	await _click(page.slot_buttons["shield"])
	check(page.change_button.disabled, "盾牌欄被佔用時不能更換")
	await wait_seconds(0.2)
	await screenshot("08_equipment_two_handed")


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
					- GearItem.base_value(greatsword, _catalog)
				)
			)
			< EPSILON
		),
		"遠征的裝備 ATK = 巨劍"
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


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
