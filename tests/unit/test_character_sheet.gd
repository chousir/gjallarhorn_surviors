extends "res://tests/fixtures/baseline_test.gd"
## 角色面板的狀態頁與配點（S1.1-04、S1.2-03、SV-13、SX-02）：角色檔 → 戰鬥數值、
## Base 升級的素質點以遞增消耗分配（下限 = 已存檔的值）、確定後寫回並存檔、衍生數值總覽、
## 遠征使用角色的真實素質與 Base 等級（取代階段 3 的固定範本）、角色面板的操作。

const ROOT: String = "user://test_saves/character_sheet"

var _attributes: Dictionary


func before_all() -> void:
	super()
	_attributes = GameData.get_balance_section("attributes")


func after_all() -> void:
	super()
	SaveStore.remove_tree(ROOT)


func _mage(attributes: Dictionary, base_level: int = 1, unspent: int = 0) -> Dictionary:
	return {
		"name": "測試法師",
		"class_id": "mage",
		"base_level": base_level,
		"base_xp": 0,
		"job_level": 0,
		"job_xp": 0,
		"attributes": attributes,
		"unspent_points": unspent,
	}


## 發初始裝備（account 是同一個帳號檔，讓兩個角色共用倉庫）。
func _wearing_starter(character: Dictionary, account: Dictionary) -> Dictionary:
	character["id"] = "test_%s_%d" % [str(character.get("class_id", "")), account.size()]
	GearLoadout.grant_starter_gear(
		account,
		character,
		GameData.get_class_data(str(character.get("class_id", ""))),
		GearGenerator.new(GearCatalog.from_game_data())
	)
	return character


func _battle(class_id: String) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	return Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(7),
		GameData.skills
	)


func test_attributes_of_fills_missing_with_initial_value() -> void:
	var values: Dictionary = CharacterSheet.attributes_of({"attributes": {"int": 20}}, _attributes)
	assert_eq(values.size(), StatIds.ATTRIBUTES.size(), "六項都有")
	assert_eq(int(values["int"]), 20, "存檔的值")
	assert_eq(int(values["str"]), 1, "缺的用初始值 1")
	assert_eq(int(CharacterSheet.attributes_of({}, _attributes)["luk"]), 1, "沒有 attributes 欄位")


## 角色檔的素質與穿著的裝備換成 ATK／MATK（03-formulas.md 第 2 節；初始武器 35）。
func test_stats_of_uses_saved_attributes() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var account: Dictionary = {}
	var character: Dictionary = _wearing_starter(_mage({"int": 20, "dex": 10, "str": 2}), account)
	var mage: CharacterStats = CharacterSheet.stats_of(
		character, GameData.get_class_data("mage"), GameData.balance, account, catalog
	)
	assert_almost_eq(mage.matk(), 35.0 + 3.0 * 20.0, 0.001, "MATK = 35 + 3 × INT")
	assert_almost_eq(mage.atk(), 2.0 + 3.0 * 10.0, 0.001, "遠程 ATK = STR + 3 × DEX")
	var bare: CharacterStats = CharacterSheet.stats_of(
		character, GameData.get_class_data("mage"), GameData.balance
	)
	assert_almost_eq(bare.matk(), 3.0 * 20.0, 0.001, "不給裝備資料時沒有武器")
	var swordsman: Dictionary = _mage({"str": 30})
	swordsman["class_id"] = "swordsman"
	swordsman = _wearing_starter(swordsman, account)
	var stats: CharacterStats = CharacterSheet.stats_of(
		swordsman, GameData.get_class_data("swordsman"), GameData.balance, account, catalog
	)
	assert_almost_eq(stats.atk(), 35.0 + 3.0 * 30.0, 0.001, "近戰 ATK = 35 + 3 × STR")
	assert_true(stats.has_shield, "初始的鳶盾")
	assert_almost_eq(stats.block.value_of(StatIds.DEF), 6.0 + 8.0 + 5.0, 0.001, "盾、鎖甲、護腿的 DEF")


## Base 升級的素質點（S1.2-03 的遞增消耗）：下限是已存檔的值，退回只退這次加的。
func test_allocation_starts_from_saved_values() -> void:
	var character: Dictionary = _mage({"int": 10}, 3, 7)
	var allocation: AttributeAllocation = CharacterSheet.allocation_of(character, _attributes)
	assert_eq(allocation.remaining, 7, "可分配 = unspent_points")
	assert_false(allocation.can_lower("int"), "不能低於已存檔的 10")
	assert_eq(allocation.raise_cost("int"), 2, "10 → 11 消耗 2")
	assert_true(allocation.raise("int"))
	assert_eq(allocation.raise_cost("int"), 3, "11 → 12 消耗 3")
	assert_true(allocation.raise("int"))
	assert_eq(allocation.remaining, 2, "7 − 2 − 3")
	assert_false(allocation.can_raise("int"), "剩 2 點買不起 3 點")
	assert_true(allocation.raise("luk"), "LUK 1 → 2 消耗 2")
	assert_eq(allocation.remaining, 0)
	assert_true(allocation.lower("int"), "退回這次加的")
	assert_eq(allocation.remaining, 3, "退回 3 點")
	allocation.reset()
	assert_eq(allocation.remaining, 7, "重置退回全部")
	assert_eq(int(allocation.values["int"]), 10, "回到存檔的值")
	var broken: Dictionary = _mage({}, 1, -5)
	assert_eq(CharacterSheet.allocation_of(broken, _attributes).remaining, 0, "負的點數當 0")


## 確定配點寫回角色檔，存檔後讀回來一樣（S1.1-04：已分配素質點是角色獨立的）。
func test_commit_round_trips_through_save() -> void:
	SaveStore.remove_tree(ROOT)
	var creation: AttributeAllocation = AttributeAllocation.for_creation(_attributes)
	var profile: Dictionary = CharacterProfile.build(
		"配點", "mage", "female", 0, "c8a165", "8a4fc4", creation
	)
	var repo: SaveRepository = SaveRepository.new(ROOT, GameData.get_balance_section("save"))
	repo.load_account()
	var created: Dictionary = repo.create_character(profile)
	created["unspent_points"] = 12
	var allocation: AttributeAllocation = CharacterSheet.allocation_of(created, _attributes)
	for i: int in 3:
		assert_true(allocation.raise("int"))
	assert_true(allocation.raise("vit"))
	CharacterSheet.commit(created, allocation)
	assert_eq(int(created["attributes"]["int"]), 4, "INT 1 → 4")
	assert_eq(int(created["unspent_points"]), 12 - 8, "消耗 4 × 2")
	assert_true(repo.save_character(created))
	var loaded: Dictionary = repo.load_character(str(created["id"]))
	assert_eq(int(loaded["attributes"]["int"]), 4, "存檔後 INT 4")
	assert_eq(int(loaded["attributes"]["vit"]), 2, "存檔後 VIT 2")
	assert_eq(loaded["unspent_points"], 4, "存檔後剩 4 點")
	var again: AttributeAllocation = CharacterSheet.allocation_of(loaded, _attributes)
	assert_false(again.can_lower("int"), "確定後不能退回")


func test_derived_rows_follow_attributes() -> void:
	var class_data: Dictionary = GameData.get_class_data("mage")
	var low: CharacterStats = CharacterStats.new(class_data, {"agi": 1, "luk": 1}, GameData.balance)
	var high: CharacterStats = CharacterStats.new(
		class_data, {"agi": 50, "luk": 40, "dex": 50, "vit": 30}, GameData.balance
	)
	var low_rows: Dictionary = _by_id(CharacterSheet.derived(low, 1, GameData.balance))
	var high_rows: Dictionary = _by_id(CharacterSheet.derived(high, 10, GameData.balance))
	assert_eq(low_rows.size(), CharacterSheet.DERIVED_IDS.size(), "每一列都有")
	assert_almost_eq(float(low_rows["max_hp"]), low.max_hp(1, 1), 0.001, "最大 HP 用 Base 等級")
	assert_almost_eq(float(high_rows["max_hp"]), high.max_hp(10, 1), 0.001, "Base Lv.10")
	assert_almost_eq(float(high_rows["haste"]), 0.67 * 50.0, 0.001, "急速 = 0.67 × AGI")
	assert_almost_eq(
		float(high_rows["cooldown"]),
		1.0 - 100.0 / (100.0 + 33.5),
		0.0001,
		"冷卻縮短 = 1 − 100 ÷ (100 + 急速)"
	)
	assert_almost_eq(float(high_rows["cast_single"]), 0.5, 0.0001, "DEX 50：單體詠唱 −50%")
	assert_almost_eq(float(high_rows["cast_area"]), 50.0 / 150.0, 0.0001, "範圍詠唱 −33%")
	assert_almost_eq(float(high_rows["crit_rate"]), 0.12, 0.0001, "爆擊 = 0.3% × LUK")
	assert_almost_eq(
		float(high_rows["evasion"]), 0.1 + 0.04, 0.0001, "迴避 = 0.2% × AGI + 0.1% × LUK"
	)
	assert_almost_eq(float(high_rows["double_cast"]), 0.05 + 0.02, 0.0001, "二重詠唱")
	assert_almost_eq(float(high_rows["regen"]), 3.0, 0.0001, "回復 = 0.1 × VIT")
	assert_almost_eq(float(high_rows["heal"]), 0.6, 0.0001, "治療 +2% × VIT")
	assert_almost_eq(float(low_rows["crit_damage"]), 1.5, 0.0001, "爆擊傷害基礎 ×1.5")
	assert_lt(
		float(high_rows["attack_interval"]), float(low_rows["attack_interval"]), "AGI／DEX 縮短普攻間隔"
	)
	assert_almost_eq(float(low_rows["armor"]), 0.0, 0.0001, "魔法師護甲 0")


## 每一列都有名稱與數值格式的翻譯；百分比列 × 100 顯示。
func test_derived_rows_have_translations() -> void:
	for id: String in CharacterSheet.DERIVED_IDS:
		for key: String in ["UI_STAT_%s" % id.to_upper(), "UI_STAT_%s_VALUE" % id.to_upper()]:
			assert_ne(TranslationServer.translate(key), key, "缺翻譯：%s" % key)
	assert_eq(CharacterPanel.format_derived("crit_rate", 0.123), "12.3%", "百分比列")
	assert_eq(CharacterPanel.format_derived("matk", 74.0), "74", "整數列")
	for tab: String in CharacterPanel.TABS:
		var key: String = "UI_CHARPANEL_TAB_%s" % tab.to_upper()
		assert_ne(TranslationServer.translate(key), key, "缺分頁名稱：%s" % key)
		if not CharacterPanel.OPEN_TABS.has(tab):
			var soon: String = "UI_CHARPANEL_%s_SOON" % tab.to_upper()
			assert_ne(TranslationServer.translate(soon), soon, "缺佔位說明：%s" % soon)


## 遠征使用角色的真實素質與 Base 等級：技能的每擊傷害跟著變、HP 補滿。
func test_arena_applies_character_to_battle() -> void:
	var battle: Battle = _battle("mage")
	var template_int: float = battle.stats.attribute(StatIds.INT)
	var template_hit: float = SkillTooltip.per_hit(battle, CharacterStats.SCALING_MATK, 1.0)
	Arena.apply_character(battle, _mage({"int": 40, "vit": 10}, 10), {})
	assert_ne(template_int, 40.0, "前提：固定範本不是 40")
	assert_almost_eq(battle.stats.attribute(StatIds.INT), 40.0, 0.001, "INT = 角色檔的值")
	assert_almost_eq(battle.stats.attribute(StatIds.DEX), 1.0, 0.001, "沒分配的是 1，不是範本")
	assert_eq(battle.base_level, 10, "Base 等級")
	assert_almost_eq(battle.run.max_hp, battle.stats.max_hp(10, 1), 0.001, "最大 HP 含 Base 成長")
	assert_almost_eq(battle.run.hp, battle.run.max_hp, 0.001, "HP 補滿")
	var hit: float = SkillTooltip.per_hit(battle, CharacterStats.SCALING_MATK, 1.0)
	assert_almost_eq(hit, 35.0 + 3.0 * 40.0, 0.001, "每擊傷害 = MATK（倍率 1、本局 Lv.1）")
	assert_gt(hit, template_hit, "比固定範本高")
	battle.refresh_stats()
	assert_almost_eq(battle.run.max_hp, battle.stats.max_hp(10, 1), 0.001, "重算時仍用 Base 等級")
	var other: Battle = _battle("swordsman")
	var before: float = other.stats.attribute(StatIds.INT)
	Arena.apply_character(other, _mage({"int": 40}, 10), {})
	assert_eq(other.stats.attribute(StatIds.INT), before, "職業不同時不套用")
	assert_eq(other.base_level, 1)


func test_panel_confirm_writes_character() -> void:
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	var character: Dictionary = _mage({"int": 10, "dex": 5}, 4, 9)
	watch_signals(panel)
	panel.open(character)
	assert_true(panel.visible)
	assert_eq(panel.current_tab, CharacterPanel.TAB_STATUS, "預設在狀態頁")
	assert_true(panel.confirm_button.disabled, "沒有變動時不能確定")
	assert_false(panel.confirm(), "沒有變動")
	assert_eq(panel.plus_buttons["int"].text, tr("UI_CREATE_ATTR_COST") % 2, "顯示本次消耗")
	panel.raise_attribute("int")
	assert_true(panel.has_pending())
	assert_eq(panel.value_labels["int"].text, "11 (+1)", "顯示這次加的")
	assert_false(panel.pending_labels["matk"].text.is_empty(), "MATK 顯示配點後的值")
	assert_true(panel.pending_labels["armor"].text.is_empty(), "沒變的列不顯示")
	panel.select_tab(CharacterPanel.TAB_PETS)
	assert_false(panel.status_page.visible, "切到寵物頁")
	assert_true(panel.pets_page.visible, "寵物頁已開放（WP6.2）")
	panel.select_tab(CharacterPanel.TAB_STATUS)
	assert_true(panel.confirm())
	assert_signal_emitted(panel, "committed")
	assert_eq(int(character["attributes"]["int"]), 11, "寫回角色檔")
	assert_eq(int(character["unspent_points"]), 7, "9 − 2")
	assert_false(panel.has_pending(), "確定後沒有待定的配點")
	panel.raise_attribute("dex")
	panel.close()
	assert_eq(int(character["attributes"]["dex"]), 5, "沒確定就關閉 = 取消")
	panel.open(character)
	assert_eq(panel.allocation.remaining, 7, "重新打開：剩下的點數")


func _by_id(rows: Array[Dictionary]) -> Dictionary:
	var result: Dictionary = {}
	for row: Dictionary in rows:
		result[str(row[CharacterSheet.KEY_ID])] = row[CharacterSheet.KEY_VALUE]
	return result


## 狀態頁的「重置素質」（SX-23）：有沒確定的配點、碎銀不夠時停用並寫出原因；確認視窗列出返還與花費，
## Esc 只關確認視窗；確定後素質回到初始值、返還點數、扣碎銀，發 attributes_reset。
func test_panel_attribute_reset() -> void:
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	panel._attributes_config = panel._attributes_config.duplicate()
	panel._attributes_config["reset_silver_per_point"] = 2
	var character: Dictionary = _mage({"int": 12, "dex": 3}, 4, 5)
	var account: Dictionary = {"silver": 53}
	watch_signals(panel)
	panel.open(character, account)
	assert_eq(panel.attr_reset_button.text, tr("UI_ATTR_RESET_BUTTON") % 54, "花費 (23 + 4) × 2")
	assert_true(panel.attr_reset_button.disabled, "差 1 碎銀：停用")
	assert_eq(panel.attr_reset_note.text, tr(AttributeReset.DENY_SILVER), "寫出原因")
	assert_eq(panel.request_attribute_reset(), AttributeReset.DENY_SILVER)
	assert_false(panel.reset_dialog.visible, "不開確認視窗")
	account["silver"] = 60
	panel.raise_attribute("int")
	assert_true(panel.attr_reset_button.disabled, "有沒確定的配點：停用")
	assert_eq(panel.attr_reset_note.text, tr(CharacterPanel.DENY_ATTR_PENDING))
	panel.reset()
	assert_false(panel.attr_reset_button.disabled, "取消配點後可以按")
	assert_eq(panel.request_attribute_reset(), AttributeReset.OK)
	assert_true(panel.reset_dialog.visible, "打開確認視窗")
	assert_eq(panel.reset_dialog.body_label.text, tr("UI_ATTR_RESET_BODY") % [1, 27, 54, 60])
	panel.close()
	assert_false(panel.reset_dialog.visible, "Esc 先關確認視窗")
	assert_true(panel.visible, "面板還開著")
	panel.request_attribute_reset()
	panel.reset_dialog.confirm_button.pressed.emit()
	assert_signal_emitted(panel, "attributes_reset")
	assert_false(panel.reset_dialog.visible, "確定後關閉")
	assert_eq(int(account["silver"]), 6, "60 − 54")
	assert_eq(int(character["attributes"]["int"]), 1, "INT 回到 1")
	assert_eq(int(character["attributes"]["dex"]), 1, "DEX 回到 1")
	assert_eq(int(character["unspent_points"]), 32, "5 + 27")
	assert_eq(panel.allocation.remaining, 32, "配點狀態跟著更新")
	assert_true(panel.attr_reset_button.disabled, "都在初始值：停用")
	assert_eq(panel.attr_reset_note.text, tr(AttributeReset.DENY_EMPTY))
