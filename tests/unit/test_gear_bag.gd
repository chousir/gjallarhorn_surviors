extends GutTest
## 背包與比較（SV-13）：背包列出哪些、部位篩選、三種排序、「新取得」、別的角色穿著中的、
## 比較（換下的 vs 換上的，雙手武器連盾牌一起算）、比較列與詳細資料的文字、角色面板的穿脫流程。

const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"
const EPSILON: float = 0.0001

var _catalog: GearCatalog
var _generator: GearGenerator


func before_all() -> void:
	_catalog = GearCatalog.from_game_data()
	_generator = GearGenerator.new(_catalog)


static func _store(account: Dictionary, item: Dictionary) -> int:
	var uid: int = maxi(1, int(account.get(GearLoadout.KEY_NEXT_UID, 1)))
	item[GearItem.KEY_UID] = uid
	account[GearLoadout.KEY_NEXT_UID] = uid + 1
	GearLoadout.storage(account).append(item)
	return uid


static func _item(base: String, tier: int, quality: int, value: float) -> Dictionary:
	var empty: Array[Dictionary] = []
	var item: Dictionary = GearItem.make(base, tier, quality, value, empty, {}, 0, false)
	return item


func _hero(account: Dictionary, class_id: String = SWORDSMAN, id: String = "hero") -> Dictionary:
	var character: Dictionary = {"id": id, "name": id, "class_id": class_id}
	GearLoadout.grant_starter_gear(
		account, character, GameData.get_class_data(class_id), _generator
	)
	return character


static func _uids(list: Array[Dictionary]) -> Array[int]:
	var result: Array[int] = []
	for item: Dictionary in list:
		result.append(int(item[GearItem.KEY_UID]))
	return result


## 背包 = 看得到、自己沒穿著的；別的角色的初始裝備看不到，別的角色穿著的掉落裝備看得到。
func test_bag_lists_visible_unworn_items() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	var sage: Dictionary = _hero(account, MAGE, "sage")
	assert_eq(GearBag.items(account, hero).size(), 0, "初始裝備都穿著、法師的看不到")
	var helm: int = _store(account, _item("eq_iron_helm", 1, 0, 5.0))
	var ring: int = _store(account, _item("eq_arm_ring", 1, 0, 2.0))
	GearLoadout.equip(account, sage, ring, _catalog)
	assert_eq(_uids(GearBag.items(account, hero)), [helm, ring], "頭盔與法師穿著的臂環")
	var worn: Dictionary = GearBag.worn_by_others([hero, sage], "hero")
	assert_eq(str(worn.get(ring, "")), "sage", "臂環是法師穿著的")
	assert_false(worn.has(helm))
	assert_eq(
		GearLoadout.check_equip(account, hero, ring, _catalog, worn),
		GearLoadout.DENY_WORN_BY_OTHER,
		"不能穿"
	)
	GearLoadout.unequip(hero, "shield")
	assert_true(_uids(GearBag.items(account, hero)).has(2), "卸下的盾牌（uid 2）回到背包")


func test_filter_and_sorts() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	var a: int = _store(account, _item("eq_broadsword", 2, GearItem.QUALITY_COMMON, 30.0))
	var b: int = _store(account, _item("eq_iron_helm", 1, GearItem.QUALITY_EPIC, 5.0))
	var c: int = _store(account, _item("eq_greatsword", 1, GearItem.QUALITY_UNCOMMON, 40.0))
	var d: int = _store(account, _item("eq_iron_boots", 1, GearItem.QUALITY_COMMON, 4.0))
	var bag: Array[Dictionary] = GearBag.items(account, hero)
	assert_eq(_uids(GearBag.filter(bag, "weapon", _catalog)), [a, c], "只有武器")
	assert_eq(_uids(GearBag.filter(bag, GearBag.FILTER_ALL, _catalog)), [a, b, c, d], "全部")
	# 戰備值：a 20、b 20、c 25（雙手 ×2）、d 10。
	assert_eq(
		_uids(GearBag.sorted(bag, GearBag.SORT_TIER, _catalog)),
		[a, c, b, d],
		"階級：T2 在前；同階依戰備值、再依新的在前"
	)
	assert_eq(
		_uids(GearBag.sorted(bag, GearBag.SORT_QUALITY, _catalog)),
		[b, c, a, d],
		"品質：史詩、優良、普通（同品質時戰備值高的在前）"
	)
	assert_eq(
		_uids(GearBag.sorted(bag, GearBag.SORT_GEAR_SCORE, _catalog)),
		[c, b, a, d],
		"戰備值：25、20（新的在前）、10"
	)


func test_new_marks() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	var drop: Dictionary = _generator.generate("eq_iron_helm", 1, 1, SWORDSMAN, Rng.new(5))
	assert_true(bool(drop[GearItem.KEY_NEW]), "掉落的裝備是新取得")
	_store(account, drop)
	assert_eq(GearBag.new_count(GearBag.items(account, hero)), 1)
	assert_true(GearBag.mark_seen(drop), "看過")
	assert_false(GearBag.mark_seen(drop), "第二次沒有改變（不必存檔）")
	assert_eq(GearBag.new_count(GearBag.items(account, hero)), 0)


## 比較：換上的 vs 換下的；雙手武器把盾牌也算成損失；第一列是戰備值。
func test_compare_rows() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	var greatsword: Dictionary = _item("eq_greatsword", 2, GearItem.QUALITY_UNCOMMON, 44.0)
	var affixes: Array[Dictionary] = [{"id": "str", "stat": "str", "value": 3.0}]
	greatsword[GearItem.KEY_AFFIXES] = affixes
	_store(account, greatsword)
	var replaced: Array[Dictionary] = GearBag.replaced_items(account, hero, greatsword, _catalog)
	assert_eq(replaced.size(), 2, "換下闊劍與鳶盾")
	var added: Array[Dictionary] = [greatsword]
	var rows: Array[Dictionary] = GearBag.compare(added, replaced, _catalog)
	var by_stat: Dictionary = {}
	for row: Dictionary in rows:
		by_stat[row[GearBag.KEY_STAT]] = row
	assert_eq(str(rows[0][GearBag.KEY_STAT]), GearBag.STAT_GEAR_SCORE, "第一列是戰備值")
	assert_almost_eq(float(rows[0][GearBag.KEY_BEFORE]), 20.0, EPSILON, "闊劍 10 + 鳶盾 10")
	assert_almost_eq(float(rows[0][GearBag.KEY_AFTER]), 50.0, EPSILON, "T2 優良雙手：10×2×1.25×2")
	assert_almost_eq(float(by_stat["equipment_atk"][GearBag.KEY_BEFORE]), 35.0, EPSILON)
	assert_almost_eq(
		float(by_stat["equipment_atk"][GearBag.KEY_AFTER]),
		44.0 * GearItem.quality_power(greatsword, _catalog),
		EPSILON,
		"優良武器乘品質倍率（gear.weapon_power_by_quality）"
	)
	assert_almost_eq(float(by_stat["def"][GearBag.KEY_BEFORE]), 6.0, EPSILON, "盾的 DEF 是損失")
	assert_almost_eq(float(by_stat["def"][GearBag.KEY_AFTER]), 0.0, EPSILON)
	assert_almost_eq(float(by_stat["str"][GearBag.KEY_AFTER]), 3.0, EPSILON)
	var order: Array[String] = []
	for row: Dictionary in rows:
		order.append(str(row[GearBag.KEY_STAT]))
	assert_eq(order, ["gear_score", "equipment_atk", "def", "str"], "列的順序")
	var empty: Array[Dictionary] = []
	var into_empty: Array[Dictionary] = GearBag.compare(added, empty, _catalog)
	assert_almost_eq(float(into_empty[0][GearBag.KEY_BEFORE]), 0.0, EPSILON, "空欄的比較從 0 開始")


func test_compare_text() -> void:
	assert_eq(GearText.delta_text("equipment_atk", 35.0, 44.0), "▲9")
	assert_eq(GearText.delta_text("def", 6.0, 0.0), "▼6")
	assert_eq(GearText.delta_text("crit_bonus", 0.02, 0.05), "▲3.0%")
	assert_eq(GearText.delta_text("armor", 1.0, 1.0), tr("UI_GEAR_SAME"))
	assert_eq(GearText.delta_color(1.0, 2.0), GearText.UP_COLOR)
	assert_eq(GearText.delta_color(2.0, 1.0), GearText.DOWN_COLOR)
	assert_eq(GearText.stat_value("gear_score", 12.5), "12.5")
	assert_eq(GearText.stat_value("armor", 1.0), "1.0")
	assert_eq(GearText.stat_name("equipment_atk"), "ATK")
	assert_eq(
		GearText.stat_name(String(StatIds.skill_damage("mg_fire_bolt"))),
		tr("UI_GEAR_STATNAME_SKILL_DAMAGE") % tr("SKILL_MG_FIRE_BOLT_NAME")
	)


## 每個詞綴的數值 ID 都有比較列的名稱；詳細資料的每一行都有內容。
func test_every_stat_has_display_text() -> void:
	var stats: Array[String] = ["equipment_atk", "equipment_matk", "def"]
	for affix: Dictionary in _catalog.affixes:
		if str(affix["group"]) != GearCatalog.GROUP_LEGENDARY:
			stats.append(str(affix["stat"]))
	for stat: String in stats:
		var key: String = "UI_GEAR_STATNAME_" + stat.to_upper()
		assert_ne(tr(key), key, "缺比較列名稱：%s" % key)
		assert_true(GearBag.STAT_ORDER.has(stat), "比較列的順序有 %s" % stat)
	for slot: String in GearSlots.EQUIP_SLOTS:
		var key: String = "UI_GEAR_EQUIP_SLOT_" + slot.to_upper()
		assert_ne(tr(key), key, "缺裝備欄名稱：%s" % key)
	for reason: String in [
		GearLoadout.DENY_MISSING,
		GearLoadout.DENY_OWNER,
		GearLoadout.DENY_CLASS,
		GearLoadout.DENY_WORN_BY_OTHER,
		GearLoadout.DENY_SHIELD_BLOCKED,
		GearLoadout.DENY_ALREADY_WORN,
	]:
		var key: String = "UI_GEAR_DENY_" + reason.to_upper()
		assert_ne(tr(key), key, "缺原因：%s" % key)
	for quality: int in 5:
		var item: Dictionary = _generator.generate(
			"eq_oak_staff", 2, quality, MAGE, Rng.new(quality + 1)
		)
		for line: String in GearText.detail_lines(item, _catalog):
			assert_false(line.is_empty() or line.contains("GEAR_"), "詳細資料：%s" % line)


## 角色面板：背包選取清掉新取得；裝備頁點欄 →「此欄位可替換」選一件看比較 →「裝備」穿上；卸下；
## 都發 gear_changed。背包沒有「穿上」。
func test_panel_equip_flow() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _hero(account)
	hero["name"] = "測試劍士"
	var drop: Dictionary = _generator.generate("eq_iron_helm", 2, 2, SWORDSMAN, Rng.new(8))
	var uid: int = _store(account, drop)
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	watch_signals(panel)
	panel.open(hero, account, {})
	panel.select_tab(CharacterPanel.TAB_BAG)
	assert_true(panel.bag_page.visible and not panel.status_page.visible, "背包頁")
	assert_true(panel.bag_page.row_buttons.has(uid), "列出頭盔")
	assert_false("equip_button" in panel.bag_page, "背包沒有穿上")
	panel.bag_page.select_item(uid)
	assert_false(bool(drop[GearItem.KEY_NEW]), "選取後不再是新取得")
	assert_signal_emit_count(panel, "gear_changed", 1, "清掉新取得要存檔")
	assert_true(panel.bag_page.detail.delta_labels.has(GearBag.STAT_GEAR_SCORE), "顯示比較")
	panel.select_tab(CharacterPanel.TAB_EQUIPMENT)
	var page: EquipmentPage = panel.equipment_page
	page.select_slot("head")
	assert_true(page.candidates.row_buttons.has(uid), "此欄位可替換列出頭盔")
	assert_true(page.compare.delta_labels.is_empty(), "還沒選候選時沒有比較表")
	page.candidates.row_buttons[uid].pressed.emit()
	assert_eq(page.candidate_uid, uid)
	assert_true(page.compare.delta_labels.has(GearBag.STAT_GEAR_SCORE), "比較格顯示")
	page.candidates.equip_buttons[uid].pressed.emit()
	assert_eq(GearLoadout.uid_in(hero, "head"), uid, "穿上了")
	assert_signal_emit_count(panel, "gear_changed", 2)
	assert_false(page.candidates.row_buttons.has(uid), "穿上的不再是候選")
	assert_eq(page.candidate_uid, 0, "比較格清空")
	assert_false(page.unequip_button.disabled)
	page.unequip_button.pressed.emit()
	assert_eq(GearLoadout.uid_in(hero, "head"), 0, "卸下了")
	assert_signal_emit_count(panel, "gear_changed", 3)
	page.select_slot("weapon")
	assert_true(page.unequip_button.disabled, "武器不能卸")
