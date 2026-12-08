extends "res://tests/fixtures/baseline_test.gd"
## 符文鐵匠（S1.9-06、SX-11、S1.10-05）：成功率與費用（03-formulas.md 第 17 節的測試向量）、分頁與
## 清單（初始裝備不列、別的角色穿著中與已到上限鎖定）、不能精煉時什麼都不改、+1～+4 一萬次模擬必成功、
## +5 的成功率接近 60%、失敗時裝備從存檔移除而卡片退回收藏、碎掉穿著中的裝備（武器改穿初始武器）。
## 資料檔的檢查在 test_data_schema_gear 的 test_refine_data。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")
const SWORDSMAN: String = "swordsman"
const HOUND: String = "card_mob_cinder_hound"
const RAVEN: String = "card_mob_raven"
const ROOT: String = "user://test_saves/smith"
## 一萬次模擬（規劃書的完成條件）。
const SIMULATIONS: int = 10000

var _catalog: GearCatalog
var _smith: Smith
var _generator: GearGenerator


func before_all() -> void:
	super()
	# 卡片不限部位（部位限制在 test_cards 另外測）。
	_catalog = GearFixture.unslotted_catalog()
	_smith = Smith.from_game_data(_catalog)
	_generator = GearGenerator.new(_catalog)


func after_all() -> void:
	super()
	SaveStore.remove_tree(ROOT)


func _granted(account: Dictionary, id: String = "hero") -> Dictionary:
	var character: Dictionary = {
		"id": id, "name": "測試" + id, "class_id": SWORDSMAN, "base_level": 1
	}
	GearLoadout.grant_starter_gear(
		account, character, GameData.get_class_data(SWORDSMAN), _generator
	)
	return character


## 一件裝備加進倉庫並發 uid（照 GearDrops.deposit 的做法）。
func _store(
	account: Dictionary, base: String, quality: int = GearItem.QUALITY_EPIC, refine: int = 0
) -> Dictionary:
	var empty: Array[Dictionary] = []
	var item: Dictionary = GearItem.make(
		base, 1, quality, 30.0, empty, {}, _catalog.card_slots(quality), false
	)
	item[GearItem.KEY_REFINE] = refine
	var uid: int = maxi(1, int(account.get(GearLoadout.KEY_NEXT_UID, 1)))
	item[GearItem.KEY_UID] = uid
	account[GearLoadout.KEY_NEXT_UID] = uid + 1
	GearLoadout.storage(account).append(item)
	return item


## 足夠精煉很多次的礦石與碎銀。
func _rich(account: Dictionary) -> void:
	account[Trader.KEY_SILVER] = 1000000
	for ore_id: String in _smith.trader.ore_ids():
		Trader.ore_stock(account)[ore_id] = 100000


static func _uid(item: Dictionary) -> int:
	return int(item[GearItem.KEY_UID])


## 找一個種子：第一次擲 rate 的結果是 want（成功／失敗）。
static func _seed_for(rate: float, want: bool) -> int:
	for seed_value: int in range(1, 10000):
		if Rng.new(seed_value).chance(rate) == want:
			return seed_value
	return -1


# ---- 公式 ----


## 03-formulas.md 第 17 節的測試向量。
func test_formulas() -> void:
	var rates: Array = [1.0, 1.0, 1.0, 1.0, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1]
	assert_eq(Formulas.refine_success_rate(1, rates), 1.0, "+1 100%")
	assert_eq(Formulas.refine_success_rate(4, rates), 1.0, "+4 100%")
	assert_almost_eq(Formulas.refine_success_rate(5, rates), 0.6, 0.0001, "+5 60%")
	assert_almost_eq(Formulas.refine_success_rate(10, rates), 0.1, 0.0001, "+10 10%")
	assert_eq(Formulas.refine_success_rate(0, rates), 0.0, "+0 不是目標")
	assert_eq(Formulas.refine_success_rate(11, rates), 0.0, "超過上限")
	var silver: Array = [10, 15, 20, 25, 50, 75, 100, 150, 200, 300]
	assert_eq(Formulas.refine_cost(1, silver), 10, "+1 碎銀 10")
	assert_eq(Formulas.refine_cost(5, silver), 50, "+5 碎銀 50")
	assert_eq(Formulas.refine_cost(10, silver), 300, "+10 碎銀 300")
	assert_eq(Formulas.refine_cost(11, silver), 0, "超過上限")
	assert_eq(Formulas.refined_base_value(30.0, 5, 0.05), 37.5, "30 精煉 +5 → 37.5")


func test_costs_from_data() -> void:
	var account: Dictionary = {}
	var item: Dictionary = _store(account, "eq_broadsword")
	assert_eq(_smith.target_level(item), 1, "+0 → +1")
	assert_eq(_smith.success_rate(item), 1.0, "+1 必成功")
	assert_false(_smith.can_fail(item), "+1 不會失敗")
	assert_eq(_smith.ore_id(item), "ore_bog_iron", "+1 用沼鐵礦")
	assert_eq(_smith.ore_cost(item), 1, "+1 礦石 1 個")
	assert_eq(_smith.silver_cost(item), 10, "+1 碎銀 10")
	item[GearItem.KEY_REFINE] = 4
	assert_almost_eq(_smith.success_rate(item), 0.6, 0.0001, "+4 → +5 60%")
	assert_true(_smith.can_fail(item), "+5 會失敗")
	assert_eq(_smith.ore_id(item), "ore_star_iron", "+5 用星隕鐵")
	item[GearItem.KEY_REFINE] = 9
	assert_eq(_smith.ore_id(item), "ore_rune_steel", "+10 用符文鋼錠")
	assert_almost_eq(_smith.success_rate(item), 0.1, 0.0001, "+10 10%")


func test_preview_does_not_touch_item() -> void:
	var account: Dictionary = {}
	var item: Dictionary = _store(account, "eq_broadsword", GearItem.QUALITY_EPIC, 2)
	var after: Dictionary = _smith.preview(item)
	assert_eq(GearItem.refine(after), 3, "預覽是 +3")
	assert_eq(GearItem.refine(item), 2, "原本的還是 +2")
	assert_almost_eq(
		GearItem.base_value(after, _catalog),
		30.0 * 1.15 * 1.15,
		0.0001,
		"預覽的基礎數值 = 30 × 精煉 +3（1.15）× 史詩武器的品質倍率（1.15）"
	)
	assert_gt(GearItem.gear_score(after, _catalog), GearItem.gear_score(item, _catalog), "戰備值上升")


# ---- 清單與鎖定 ----


func test_tabs_and_listing() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(account)
	var other: Dictionary = _granted(account, "other")
	var sword: Dictionary = _store(account, "eq_broadsword")
	var helm: Dictionary = _store(account, "eq_iron_helm")
	var amulet: Dictionary = _store(account, "eq_amulet")
	assert_eq(Smith.TABS, PackedStringArray(["weapon", "armor", ""]), "武器、防具、全部（S1.10-05）")
	var all: Array[Dictionary] = _smith.items(account, hero)
	assert_eq(all.size(), 3, "全部 = 3 件掉落；兩個角色的初始裝備都不列")
	for item: Dictionary in all:
		assert_false(GearItem.is_starter(item), "初始裝備不列")
	var weapons: Array[Dictionary] = _smith.items(account, hero, Smith.CATEGORY_WEAPON)
	assert_eq(weapons.size(), 1, "武器 1 件")
	assert_eq(_uid(weapons[0]), _uid(sword), "武器頁是長劍")
	var armor: Array[Dictionary] = _smith.items(account, hero, Smith.CATEGORY_ARMOR)
	assert_eq(armor.size(), 2, "防具頁：頭盔與護符（飾品歸防具）")
	assert_true(armor.has(helm) and armor.has(amulet), "防具頁有頭盔與護符")
	assert_eq(_smith.items(account, other).size(), 3, "別的角色也看得到掉落")


func test_locks() -> void:
	var account: Dictionary = {}
	_granted(account)
	var item: Dictionary = _store(account, "eq_iron_helm")
	var maxed: Dictionary = _store(account, "eq_iron_helm", GearItem.QUALITY_EPIC, 10)
	assert_eq(_smith.lock_reason(item), Smith.LOCK_NONE, "可以精煉")
	assert_eq(_smith.lock_reason(item, {_uid(item): "洛基"}), Smith.LOCK_WORN_BY_OTHER, "別的角色穿著中")
	assert_eq(_smith.lock_reason(maxed), Smith.LOCK_MAX, "+10 已到上限")


# ---- 不能精煉時 ----


func test_denials_change_nothing() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(account)
	var starter_uid: int = GearLoadout.uid_in(hero, GearSlots.WEAPON)
	var item: Dictionary = _store(account, "eq_broadsword")
	var maxed: Dictionary = _store(account, "eq_broadsword", GearItem.QUALITY_EPIC, 10)
	var rng: Rng = Rng.new(7)
	var cases: Array = [
		[999, {}, Smith.DENY_MISSING, "不存在的 uid"],
		[starter_uid, {}, Smith.DENY_STARTER, "初始裝備"],
		[_uid(maxed), {}, Smith.DENY_MAX, "已到上限"],
		[_uid(item), {_uid(item): "洛基"}, Smith.DENY_LOCKED, "別的角色穿著中"],
		[_uid(item), {}, Smith.DENY_ORE, "沒有礦石"],
	]
	account[Trader.KEY_SILVER] = 5
	for case: Array in cases:
		var before: Dictionary = account.duplicate(true)
		var state: int = rng.state
		var result: Dictionary = _smith.refine(account, hero, int(case[0]), rng, case[1])
		assert_eq(result[Smith.KEY_REASON], case[2], str(case[3]))
		assert_eq(account, before, "%s：帳號檔沒變" % case[3])
		assert_eq(rng.state, state, "%s：沒有擲亂數" % case[3])
	Trader.ore_stock(account)["ore_bog_iron"] = 1
	var before_silver: Dictionary = account.duplicate(true)
	var silver_result: Dictionary = _smith.refine(account, hero, _uid(item), rng)
	assert_eq(silver_result[Smith.KEY_REASON], Smith.DENY_SILVER, "碎銀不足（5 < 10）")
	assert_eq(account, before_silver, "碎銀不足：帳號檔沒變")
	assert_eq(Trader.ore_count(account, "ore_bog_iron"), 1, "礦石沒扣")


# ---- 成功與失敗 ----


## +1～+4 一萬次模擬必成功：每次用不同的種子，從 +0 精煉到 +4，透過真正的 refine。
func test_refine_one_to_four_never_fails() -> void:
	var failures: int = 0
	for seed_value: int in SIMULATIONS:
		var account: Dictionary = {}
		_rich(account)
		var item: Dictionary = _store(account, "eq_iron_helm")
		var rng: Rng = Rng.new(seed_value + 1)
		for level: int in range(1, 5):
			var result: Dictionary = _smith.refine(account, {}, _uid(item), rng)
			if result[Smith.KEY_REASON] != Smith.OK or not bool(result[Smith.KEY_SUCCESS]):
				failures += 1
		if GearItem.refine(item) != 4 or GearLoadout.find(account, _uid(item)).is_empty():
			failures += 1
	assert_eq(failures, 0, "%d 次 +1～+4 全部成功" % SIMULATIONS)


func test_success_rate_at_five_is_about_sixty_percent() -> void:
	var rng: Rng = Rng.new(2026)
	var successes: int = 0
	for k: int in SIMULATIONS:
		var account: Dictionary = {}
		_rich(account)
		var item: Dictionary = _store(account, "eq_iron_helm", GearItem.QUALITY_EPIC, 4)
		if bool(_smith.refine(account, {}, _uid(item), rng)[Smith.KEY_SUCCESS]):
			successes += 1
	var ratio: float = float(successes) / SIMULATIONS
	assert_between(ratio, 0.57, 0.63, "+5 成功率約 60%%（實際 %.3f）" % ratio)


func test_success_costs_and_level() -> void:
	var account: Dictionary = {Trader.KEY_SILVER: 100, Trader.KEY_ORES: {"ore_bog_iron": 2}}
	var item: Dictionary = _store(account, "eq_iron_helm")
	var result: Dictionary = _smith.refine(account, {}, _uid(item), Rng.new(1))
	assert_eq(result[Smith.KEY_REASON], Smith.OK, "可以精煉")
	assert_true(result[Smith.KEY_SUCCESS], "成功")
	assert_false(result[Smith.KEY_DESTROYED], "沒碎")
	assert_eq(result[Smith.KEY_LEVEL], 1, "到 +1")
	assert_eq(GearItem.refine(item), 1, "裝備是 +1")
	assert_eq(account[Trader.KEY_SILVER], 90, "扣碎銀 10")
	assert_eq(Trader.ore_count(account, "ore_bog_iron"), 1, "扣礦石 1")
	_smith.refine(account, {}, _uid(item), Rng.new(1))
	assert_false((account[Trader.KEY_ORES] as Dictionary).has("ore_bog_iron"), "用完的礦石從帳號檔移除")


## 失敗：裝備從存檔移除，鑲在上面的卡片退回收藏，費用照扣。存檔來回一次確認。
func test_failure_removes_item_and_returns_cards() -> void:
	SaveStore.remove_tree(ROOT)
	var repo: SaveRepository = SaveRepository.new(ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = repo.load_account()
	account[Trader.KEY_SILVER] = 500
	Trader.ore_stock(account)["ore_star_iron"] = 3
	var item: Dictionary = _store(account, "eq_iron_helm", GearItem.QUALITY_EPIC, 4)
	var other: Dictionary = _store(account, "eq_iron_helm", GearItem.QUALITY_EPIC, 4)
	CardSockets.collection(account)[HOUND] = 2
	CardSockets.collection(account)[RAVEN] = 1
	assert_eq(CardSockets.insert(account, item, 0, HOUND, _catalog), CardSockets.OK, "鑲獵犬")
	assert_eq(CardSockets.insert(account, item, 1, RAVEN, _catalog), CardSockets.OK, "鑲渡鴉")
	assert_eq(CardSockets.socketed_count(account, HOUND), 1, "獵犬鑲著 1 張")
	var uid: int = _uid(item)
	var seed_value: int = _seed_for(_smith.success_rate(item), false)
	assert_gt(seed_value, 0, "找得到失敗的種子")
	var result: Dictionary = _smith.refine(account, {}, uid, Rng.new(seed_value))
	assert_eq(result[Smith.KEY_REASON], Smith.OK, "可以精煉")
	assert_false(result[Smith.KEY_SUCCESS], "失敗")
	assert_true(result[Smith.KEY_DESTROYED], "碎掉")
	assert_eq(result[Smith.KEY_LEVEL], 4, "碎掉前是 +4")
	assert_eq(result[Smith.KEY_RETURNED_CARDS], PackedStringArray([HOUND, RAVEN]), "退回的卡片")
	assert_true(Smith.cards_on(result[Smith.KEY_ITEM]).is_empty(), "碎掉的那件上面已經沒有卡")
	assert_true(repo.save_account(), "存檔")
	var loaded: Dictionary = (
		SaveRepository.new(ROOT, GameData.get_balance_section("save")).load_account()
	)
	assert_true(GearLoadout.find(loaded, uid).is_empty(), "存檔裡沒有那件裝備")
	assert_false(GearLoadout.find(loaded, _uid(other)).is_empty(), "另一件還在")
	assert_eq(CardSockets.socketed_count(loaded, HOUND), 0, "獵犬卡不再鑲著")
	assert_eq(CardSockets.socketed_count(loaded, RAVEN), 0, "渡鴉卡不再鑲著")
	assert_eq(CardSockets.count(loaded, HOUND), 2, "獵犬卡退回收藏（1 + 退回的 1）")
	assert_eq(CardSockets.count(loaded, RAVEN), 1, "渡鴉卡退回收藏（0 + 退回的 1）")
	assert_eq(int(loaded[Trader.KEY_SILVER]), 450, "失敗也扣碎銀 50")
	assert_eq(Trader.ore_count(loaded, "ore_star_iron"), 2, "失敗也扣星隕鐵 1")


func test_failure_unequips_worn_armor() -> void:
	var account: Dictionary = {}
	_rich(account)
	var hero: Dictionary = _granted(account)
	var helm: Dictionary = _store(account, "eq_iron_helm", GearItem.QUALITY_EPIC, 4)
	assert_eq(GearLoadout.equip(account, hero, _uid(helm), _catalog), GearLoadout.OK, "穿上頭盔")
	var seed_value: int = _seed_for(_smith.success_rate(helm), false)
	var result: Dictionary = _smith.refine(account, hero, _uid(helm), Rng.new(seed_value))
	assert_true(result[Smith.KEY_DESTROYED], "碎掉")
	assert_eq(result[Smith.KEY_UNEQUIPPED], GearSlots.HEAD, "頭部欄空出來")
	assert_eq(GearLoadout.uid_in(hero, GearSlots.HEAD), 0, "角色檔的頭部欄是空的")
	assert_eq(result[Smith.KEY_REEQUIPPED], 0, "不是武器，不改穿")


func test_failure_of_worn_weapon_wears_starter_weapon() -> void:
	var account: Dictionary = {}
	_rich(account)
	var hero: Dictionary = _granted(account)
	var starter_weapon: int = GearLoadout.uid_in(hero, GearSlots.WEAPON)
	var starter_shield: int = GearLoadout.uid_in(hero, GearSlots.SHIELD)
	var greatsword: Dictionary = _store(account, "eq_greatsword", GearItem.QUALITY_EPIC, 4)
	assert_eq(GearLoadout.equip(account, hero, _uid(greatsword), _catalog), GearLoadout.OK, "穿上雙手劍")
	assert_eq(GearLoadout.uid_in(hero, GearSlots.SHIELD), 0, "雙手劍卸下盾牌")
	var seed_value: int = _seed_for(_smith.success_rate(greatsword), false)
	var result: Dictionary = _smith.refine(account, hero, _uid(greatsword), Rng.new(seed_value))
	assert_true(result[Smith.KEY_DESTROYED], "碎掉")
	assert_eq(result[Smith.KEY_UNEQUIPPED], GearSlots.WEAPON, "武器欄")
	assert_eq(result[Smith.KEY_REEQUIPPED], starter_weapon, "改穿初始武器")
	assert_eq(GearLoadout.uid_in(hero, GearSlots.WEAPON), starter_weapon, "武器欄是初始長劍")
	assert_eq(GearLoadout.uid_in(hero, GearSlots.SHIELD), 0, "盾牌不會自動穿回（在背包裡）")
	assert_false(GearLoadout.find(account, starter_shield).is_empty(), "初始盾牌還在倉庫")


func test_success_keeps_worn_item() -> void:
	var account: Dictionary = {}
	_rich(account)
	var hero: Dictionary = _granted(account)
	var helm: Dictionary = _store(account, "eq_iron_helm", GearItem.QUALITY_EPIC, 4)
	GearLoadout.equip(account, hero, _uid(helm), _catalog)
	var seed_value: int = _seed_for(_smith.success_rate(helm), true)
	var result: Dictionary = _smith.refine(account, hero, _uid(helm), Rng.new(seed_value))
	assert_true(result[Smith.KEY_SUCCESS], "成功")
	assert_eq(GearItem.refine(helm), 5, "+5")
	assert_eq(GearLoadout.uid_in(hero, GearSlots.HEAD), _uid(helm), "照樣穿著")


## 安全等級（介面的「+1～+n 不會失敗」）從成功率表算：從 +1 起連續 100% 的最後一級。成功率表自己給。
func test_safe_level_from_rates() -> void:
	var cases: Array = [
		[[1.0, 1.0, 1.0, 1.0, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1], 4, "+1～+4 是 100%"],
		[[1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 10, "全部 100%：上限"],
		[[0.9, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 0, "+1 就可能失敗：0"],
		[[1.0, 1.0, 0.5, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 2, "中間斷掉就停"],
	]
	for case: Array in cases:
		var config: Dictionary = _smith.config.duplicate(true)
		config["success_rates"] = case[0]
		var smith: Smith = Smith.new(_catalog, config, _smith.trader)
		assert_eq(smith.max_level(), 10, "上限 +10")
		assert_eq(smith.safe_level(), case[1], case[2])
