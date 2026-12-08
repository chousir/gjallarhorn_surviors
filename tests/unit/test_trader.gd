extends "res://tests/fixtures/baseline_test.gd"
## 侏儒行商（S1.10-02～04、SX-11）：售價公式（03-formulas.md 第 16.2 節的測試向量）、販賣頁的分類與
## 鎖定（自己穿著、別的角色穿著、初始裝備）、卡片的標記（累加、上限、歸零、減一張）、一鍵標記低於某品質、
## 成交（倉庫、收藏、碎銀、盟約印記、賣掉的裝備上的卡片放回收藏）、購買礦石。資料檔的檢查在
## test_data_schema_gear 的 test_trader_data。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")
const SWORDSMAN: String = "swordsman"
const HOUND: String = "card_mob_cinder_hound"
const RAVEN: String = "card_mob_raven"
const RAVAGER: String = "card_mini_pyre_ravager"

var _catalog: GearCatalog
var _trader: Trader
var _generator: GearGenerator


func before_all() -> void:
	super()
	# 卡片不限部位（部位限制在 test_cards 另外測）。
	_catalog = GearFixture.unslotted_catalog()
	_trader = Trader.from_game_data(_catalog)
	_generator = GearGenerator.new(_catalog)


func _character(id: String = "hero") -> Dictionary:
	return {"id": id, "name": "測試" + id, "class_id": SWORDSMAN, "base_level": 1}


func _granted(account: Dictionary, id: String = "hero") -> Dictionary:
	var character: Dictionary = _character(id)
	GearLoadout.grant_starter_gear(
		account, character, GameData.get_class_data(SWORDSMAN), _generator
	)
	return character


## 一件裝備加進倉庫並發 uid（照 GearDrops.deposit 的做法）。
func _store(
	account: Dictionary, base: String, tier: int, quality: int, refine: int = 0
) -> Dictionary:
	var empty: Array[Dictionary] = []
	var item: Dictionary = GearItem.make(
		base, tier, quality, 10.0, empty, {}, _catalog.card_slots(quality), false
	)
	item[GearItem.KEY_REFINE] = refine
	var uid: int = maxi(1, int(account.get(GearLoadout.KEY_NEXT_UID, 1)))
	item[GearItem.KEY_UID] = uid
	account[GearLoadout.KEY_NEXT_UID] = uid + 1
	GearLoadout.storage(account).append(item)
	return item


static func _uid(item: Dictionary) -> int:
	return int(item[GearItem.KEY_UID])


func _boss_card() -> String:
	for monster: Dictionary in GameData.monsters:
		if str(monster.get("rank", "")) == "boss":
			return GearDrops.card_id(str(monster["id"]))
	return ""


# ---- 售價 ----


## 03-formulas.md 第 16.2 節的測試向量。
func test_sell_formulas() -> void:
	assert_eq(Formulas.gear_sell_silver(10.0, 2.0), 20, "T1 普通：戰備值 10 → 20 碎銀")
	assert_eq(Formulas.gear_sell_silver(12.5, 2.0), 25, "T1 優良：12.5 → 25")
	assert_eq(Formulas.gear_sell_silver(36.0, 2.0), 72, "T2 稀有 +3：36 → 72")
	assert_eq(Formulas.gear_sell_marks(1, 0), 0, "普通沒有印記")
	assert_eq(Formulas.gear_sell_marks(2, 4), 8, "T2 史詩：4 × 2 = 8")
	assert_eq(Formulas.gear_sell_marks(10, 8), 80, "T10 傳說：8 × 10 = 80")


func test_item_prices() -> void:
	var account: Dictionary = {}
	var common: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_COMMON)
	var rare: Dictionary = _store(account, "eq_iron_helm", 2, GearItem.QUALITY_RARE, 3)
	var legendary: Dictionary = _store(account, "eq_amulet", 10, GearItem.QUALITY_LEGENDARY, 10)
	var two_handed: Dictionary = _store(account, "eq_greatsword", 1, GearItem.QUALITY_COMMON)
	assert_eq(_trader.gear_silver(common), 20, "T1 普通 = 20 碎銀")
	assert_eq(_trader.gear_marks(common), 0, "普通 0 印記")
	assert_eq(_trader.gear_silver(rare), 72, "T2 稀有 +3：戰備值 36 → 72")
	assert_eq(_trader.gear_marks(rare), 4, "稀有每階 2 × 2 階")
	assert_eq(_trader.gear_silver(legendary), 540, "T10 傳說 +10：戰備值 270 → 540")
	assert_eq(_trader.gear_marks(legendary), 80, "傳說每階 8 × 10 階")
	assert_eq(_trader.gear_silver(two_handed), 40, "佔用盾牌欄的武器戰備值 ×2 → 40")


func test_card_prices_by_rank() -> void:
	assert_eq(_trader.card_rank(HOUND), "normal", "一般怪")
	assert_eq(_trader.card_rank(RAVAGER), "miniboss", "頭目")
	assert_eq(_trader.card_rank(_boss_card()), "boss", "災主")
	assert_eq(_trader.card_rank("card_mob_nothing"), "normal", "不認得的怪當一般怪")
	assert_eq([_trader.card_silver(HOUND), _trader.card_marks(HOUND)], [30, 2], "一般 30／2")
	assert_eq([_trader.card_silver(RAVAGER), _trader.card_marks(RAVAGER)], [100, 6], "頭目")
	assert_eq([_trader.card_silver(_boss_card()), _trader.card_marks(_boss_card())], [250, 15])


# ---- 分類與鎖定 ----


func test_categories() -> void:
	var categories: PackedStringArray = Trader.categories()
	assert_eq(categories.size(), 8, "S1.10-02：8 類")
	assert_eq(categories[0], GearSlots.WEAPON, "第一類是武器")
	assert_eq(categories[7], Trader.CATEGORY_CARD, "最後一類是卡片")
	assert_has(categories, GearSlots.BOTTOM, "下衣（原本的披肩）")
	assert_does_not_have(categories, GearSlots.ACCESSORY_1, "飾品兩欄合成一類")


func test_sale_list_and_locks() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(account)
	var other: Dictionary = _granted(account, "other")
	var spare_helm: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_UNCOMMON)
	_store(account, "eq_amulet", 2, GearItem.QUALITY_RARE)
	var other_ring: Dictionary = _store(account, "eq_arm_ring", 1, GearItem.QUALITY_COMMON)
	assert_eq(GearLoadout.equip(account, other, _uid(other_ring), _catalog), GearLoadout.OK, "別人穿上")
	var worn_by_others: Dictionary = GearBag.worn_by_others([other], "hero")
	var hero_weapon: Dictionary = GearLoadout.find(account, GearLoadout.uid_in(hero, "weapon"))
	assert_eq(Trader.lock_reason(spare_helm, hero, worn_by_others), Trader.LOCK_NONE, "背包裡的")
	assert_eq(Trader.lock_reason(hero_weapon, hero, worn_by_others), Trader.LOCK_WORN, "自己穿著")
	assert_eq(
		Trader.lock_reason(other_ring, hero, worn_by_others), Trader.LOCK_WORN_BY_OTHER, "別人穿著"
	)
	var hero_shield: Dictionary = GearLoadout.find(account, GearLoadout.uid_in(hero, "shield"))
	GearLoadout.equipped(hero).erase("shield")
	assert_eq(Trader.lock_reason(hero_shield, hero, worn_by_others), Trader.LOCK_STARTER, "卸下的初始盾牌")
	var listed: Array[Dictionary] = _trader.sale_gear(account, hero)
	assert_has(listed, spare_helm, "背包裡的列出")
	assert_has(listed, hero_weapon, "穿著的也列出（鎖定）")
	assert_has(listed, other_ring, "別人穿著的也列出（鎖定）")
	var other_weapon: Dictionary = GearLoadout.find(account, GearLoadout.uid_in(other, "weapon"))
	assert_does_not_have(listed, other_weapon, "別的角色的初始裝備看不到")
	assert_eq(_trader.category_of(listed[0]), GearSlots.WEAPON, "依部位的順序：武器在前")
	assert_has(listed, hero_shield, "卸下的初始裝備也列出（鎖定）")
	var extra_helm: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_COMMON)
	var heads: Array[Dictionary] = _trader.sale_gear(account, hero, GearSlots.HEAD)
	assert_eq(heads, [spare_helm, extra_helm], "同部位依戰備值由高到低（優良在普通之前）")
	assert_eq(_trader.sale_gear(account, hero, GearSlots.SHIELD), [hero_shield], "盾牌只有初始的")
	assert_true(_trader.sale_gear(account, hero, Trader.CATEGORY_CARD).is_empty(), "卡片類沒有裝備")
	# 可以賣的件數：頭盔兩件、護符一件（初始裝備與別人穿著的不算）。
	assert_eq(_trader.sellable_count(account, hero, worn_by_others, GearSlots.HEAD), 2, "頭部 2")
	assert_eq(_trader.sellable_count(account, hero, worn_by_others, GearSlots.SHIELD), 0, "盾牌 0")
	assert_eq(_trader.sellable_count(account, hero, worn_by_others, GearSlots.ACCESSORY), 1, "飾品 1")
	account["cards"] = {HOUND: 3}
	assert_eq(
		_trader.sellable_count(account, hero, worn_by_others, Trader.CATEGORY_CARD), 3, "卡片 3 張"
	)
	assert_eq(
		_trader.sellable_count(account, hero, worn_by_others, Trader.CATEGORY_ALL), 6, "全部 = 3 + 3"
	)


func test_sale_cards_only_collection() -> void:
	var account: Dictionary = {"cards": {HOUND: 1, RAVEN: 0, "card_mob_nothing": 2}}
	var helm: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_EPIC)
	assert_eq(CardSockets.insert(account, helm, 0, HOUND, _catalog), CardSockets.OK, "鑲上")
	assert_eq(_trader.sale_cards(account).size(), 0, "鑲著的不能賣、0 張與資料裡沒有的不列")
	account["cards"][RAVEN] = 2
	assert_eq(_trader.sale_cards(account), PackedStringArray([RAVEN]), "收藏中的才列")


# ---- 標記 ----


func test_card_marks_accumulate_and_wrap() -> void:
	var selection: TraderSelection = TraderSelection.new()
	assert_eq(selection.click_card(HOUND, 2), 1, "點一下標一張")
	assert_eq(selection.click_card(HOUND, 2), 2, "再點一下兩張")
	assert_eq(selection.click_card(HOUND, 2), 0, "超過收藏的張數 → 歸零")
	assert_false(selection.cards.has(HOUND), "歸零時不留")
	selection.click_card(HOUND, 2)
	selection.click_card(HOUND, 2)
	assert_eq(selection.unclick_card(HOUND), 1, "減一張")
	assert_eq(selection.unclick_card(HOUND), 0, "減到 0")
	assert_eq(selection.unclick_card(HOUND), 0, "不低於 0")
	assert_true(selection.is_empty(), "沒有標記")
	assert_true(selection.toggle_gear(7), "裝備點一下標記")
	assert_false(selection.toggle_gear(7), "再點一下取消")


func test_mark_below_quality() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(account)
	var common: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_COMMON)
	var uncommon: Dictionary = _store(account, "eq_iron_boots", 1, GearItem.QUALITY_UNCOMMON)
	var rare: Dictionary = _store(account, "eq_amulet", 1, GearItem.QUALITY_RARE)
	var selection: TraderSelection = TraderSelection.new()
	var added: int = _trader.mark_below_quality(selection, account, hero, {}, GearItem.QUALITY_RARE)
	assert_eq(added, 2, "低於稀有：普通與優良兩件（穿著的初始裝備不算）")
	assert_true(selection.is_gear_marked(_uid(common)), "普通標記")
	assert_true(selection.is_gear_marked(_uid(uncommon)), "優良標記")
	assert_false(selection.is_gear_marked(_uid(rare)), "稀有不標記")
	GearLoadout.equipped(hero).erase("shield")
	assert_eq(
		_trader.mark_below_quality(selection, account, hero, {}, GearItem.QUALITY_RARE),
		0,
		"卸下的初始裝備也不標記；已標記的不重算"
	)
	assert_true(selection.cards.is_empty(), "卡片不動")


# ---- 成交 ----


func test_sell_updates_account() -> void:
	var account: Dictionary = {"silver": 5, "marks": 1, "cards": {HOUND: 2, RAVAGER: 1}}
	var hero: Dictionary = _granted(account)
	var other: Dictionary = _granted(account, "other")
	var helm: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_UNCOMMON)
	var ring: Dictionary = _store(account, "eq_amulet", 2, GearItem.QUALITY_EPIC)
	var other_ring: Dictionary = _store(account, "eq_arm_ring", 1, GearItem.QUALITY_COMMON)
	GearLoadout.equip(account, other, _uid(other_ring), _catalog)
	var worn_by_others: Dictionary = GearBag.worn_by_others([other], "hero")
	var hero_weapon_uid: int = GearLoadout.uid_in(hero, "weapon")
	var selection: TraderSelection = TraderSelection.new()
	selection.toggle_gear(_uid(helm))
	selection.toggle_gear(_uid(ring))
	selection.toggle_gear(_uid(other_ring))
	selection.toggle_gear(hero_weapon_uid)
	selection.toggle_gear(999)
	selection.set_card(HOUND, 5)
	selection.set_card(RAVAGER, 1)
	var preview: Dictionary = _trader.totals(selection, account, hero, worn_by_others)
	# 頭盔 12.5 × 2 = 25 碎銀、1 印記；護符 T2 史詩：戰備值 40 → 80 碎銀、8 印記；
	# 獵犬卡 2 張（標了 5 張，收藏只有 2）60 碎銀、4 印記；頭目卡 100 碎銀、6 印記。
	assert_eq(preview[Trader.KEY_SILVER], 25 + 80 + 60 + 100, "碎銀合計（鎖定的、不存在的不算）")
	assert_eq(preview[Trader.KEY_MARKS], 1 + 8 + 4 + 6, "印記合計")
	assert_eq(preview[Trader.KEY_GEAR_COUNT], 2, "裝備 2 件")
	assert_eq(preview[Trader.KEY_CARD_COUNT], 3, "卡片 3 張")
	var summary: Dictionary = _trader.sell(selection, account, hero, worn_by_others)
	assert_eq(summary[Trader.KEY_SILVER], preview[Trader.KEY_SILVER], "成交 = 預覽")
	assert_eq(account["silver"], 5 + 265, "碎銀加上")
	assert_eq(account["marks"], 1 + 19, "印記加上")
	assert_true(GearLoadout.find(account, _uid(helm)).is_empty(), "頭盔從倉庫移除")
	assert_true(GearLoadout.find(account, _uid(ring)).is_empty(), "護符從倉庫移除")
	assert_false(GearLoadout.find(account, _uid(other_ring)).is_empty(), "別人穿著的還在")
	assert_false(GearLoadout.find(account, hero_weapon_uid).is_empty(), "自己穿著的還在")
	assert_false((account["cards"] as Dictionary).has(HOUND), "獵犬卡賣光，鍵刪掉")
	assert_false((account["cards"] as Dictionary).has(RAVAGER), "頭目卡賣光")
	assert_true(selection.is_empty(), "成交後清空標記")
	var again: Dictionary = _trader.sell(selection, account, hero, worn_by_others)
	assert_eq(again[Trader.KEY_SILVER], 0, "沒有標記時什麼都不賣")
	assert_eq(account["silver"], 270, "碎銀不變")


func test_sell_starter_rejected() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(account)
	var shield_uid: int = GearLoadout.uid_in(hero, "shield")
	GearLoadout.equipped(hero).erase("shield")
	var selection: TraderSelection = TraderSelection.new()
	selection.toggle_gear(shield_uid)
	var summary: Dictionary = _trader.sell(selection, account, hero)
	assert_eq(summary[Trader.KEY_GEAR_COUNT], 0, "初始裝備不能賣")
	assert_false(GearLoadout.find(account, shield_uid).is_empty(), "還在倉庫")
	assert_eq(int(account.get("silver", 0)), 0, "沒有碎銀")


func test_sell_returns_socketed_cards() -> void:
	var account: Dictionary = {"cards": {HOUND: 1, RAVEN: 1}}
	var hero: Dictionary = _granted(account)
	var helm: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_EPIC)
	assert_eq(CardSockets.insert(account, helm, 0, HOUND, _catalog), CardSockets.OK, "鑲 1")
	assert_eq(CardSockets.insert(account, helm, 1, RAVEN, _catalog), CardSockets.OK, "鑲 2")
	var selection: TraderSelection = TraderSelection.new()
	selection.toggle_gear(_uid(helm))
	assert_eq(
		_trader.socketed_in_marked(selection, account, hero), {HOUND: 1, RAVEN: 1}, "確認畫面要列的卡"
	)
	var preview: Dictionary = _trader.totals(selection, account, hero)
	assert_eq(preview[Trader.KEY_SILVER], 40, "卡片不算進售價（T1 史詩：戰備值 20 → 40）")
	var summary: Dictionary = _trader.sell(selection, account, hero)
	assert_eq(summary[Trader.KEY_RETURNED], {HOUND: 1, RAVEN: 1}, "摘要列出放回收藏的卡")
	assert_eq(CardSockets.count(account, HOUND), 1, "獵犬卡回到收藏")
	assert_eq(CardSockets.count(account, RAVEN), 1, "渡鴉卡回到收藏")
	assert_eq(CardSockets.socketed_count(account, HOUND), 0, "沒有鑲著的了")
	assert_eq(summary[Trader.KEY_CARD_COUNT], 0, "放回的卡沒有被賣掉")


func test_sell_cards_before_returning() -> void:
	# 同一次成交：標記賣 1 張獵犬卡，又賣掉一件鑲著獵犬卡的裝備 → 放回的那張留在收藏。
	var account: Dictionary = {"cards": {HOUND: 2}}
	var hero: Dictionary = _granted(account)
	var helm: Dictionary = _store(account, "eq_iron_helm", 1, GearItem.QUALITY_RARE)
	CardSockets.insert(account, helm, 0, HOUND, _catalog)
	var selection: TraderSelection = TraderSelection.new()
	selection.toggle_gear(_uid(helm))
	selection.set_card(HOUND, 1)
	var summary: Dictionary = _trader.sell(selection, account, hero)
	assert_eq(summary[Trader.KEY_CARD_COUNT], 1, "賣 1 張")
	assert_eq(CardSockets.count(account, HOUND), 1, "放回的那張留著")


# ---- 購買礦石 ----


func test_buy_ore() -> void:
	var account: Dictionary = {"silver": 250}
	var ore_id: String = _trader.ore_ids()[0]
	var price: int = _trader.ore_price(ore_id)
	assert_gt(price, 0, "有價格")
	assert_eq(_trader.buy(account, ore_id, 1), Trader.OK, "買 1 個")
	assert_eq(Trader.ore_count(account, ore_id), 1, "礦石 +1")
	assert_eq(account["silver"], 250 - price, "扣碎銀")
	var bulk: int = _trader.bulk_count()
	assert_eq(bulk, 10, "一次 10 個")
	assert_eq(_trader.buy(account, ore_id, bulk), Trader.OK, "買 10 個")
	assert_eq(Trader.ore_count(account, ore_id), 11, "礦石 11")
	assert_eq(account["silver"], 250 - price * 11, "扣 11 個的錢")
	var silver_before: int = account["silver"]
	assert_eq(_trader.buy(account, ore_id, bulk), Trader.DENY_SILVER, "碎銀不足")
	assert_eq(account["silver"], silver_before, "不足時不扣")
	assert_eq(Trader.ore_count(account, ore_id), 11, "不足時不加")
	assert_eq(_trader.buy(account, "ore_nothing", 1), Trader.DENY_UNKNOWN, "沒有的礦石")
	assert_eq(_trader.buy(account, ore_id, 0), Trader.DENY_COUNT, "數量 0")


func test_ore_for_refine() -> void:
	var ids: PackedStringArray = _trader.ore_ids()
	assert_eq(_trader.ore_for_refine(1), ids[0], "+1 用第一種")
	assert_eq(_trader.ore_for_refine(4), ids[0], "+4 用第一種")
	assert_eq(_trader.ore_for_refine(5), ids[1], "+5 用第二種")
	assert_eq(_trader.ore_for_refine(10), ids[ids.size() - 1], "+10 用最後一種")
	assert_eq(_trader.ore_for_refine(0), "", "+0 不用")
	assert_eq(_trader.ore_for_refine(11), "", "超過上限")
