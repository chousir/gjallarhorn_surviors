extends "res://tests/fixtures/baseline_test.gd"
## 魔物卡片（S1.9-05、SV-13）：卡片資料、收藏與鑲嵌的張數、鑲嵌的拒絕條件、只有穿著中的裝備上的
## 卡片生效（未穿著、穿著、換裝後）、比較表算進卡片、可鑲嵌的裝備清單、資料裡沒有的卡、戰鬥裡的讀取端
## （素質、對某種怪的傷害、擊殺回復）與公式 03-formulas.md 第 16.1 節。資料檔的檢查在 test_data_schema_gear。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")
const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"
const EPSILON: float = 0.0001
const MINER: String = "card_mob_dvergr_miner"
const RAVEN: String = "card_mob_raven"
const ANY_SLOT: String = "card_mob_t_any_slot"
const GRUNT: String = "mob_test_grunt"

var _catalog: GearCatalog
var _cards: CardCatalog
var _generator: GearGenerator


func before_all() -> void:
	super()
	# 卡片不限部位（部位限制在 test_cards 另外測）。
	_catalog = GearFixture.unslotted_catalog()
	_cards = _catalog.cards
	_generator = GearGenerator.new(_catalog)


func _character(class_id: String, id: String = "hero") -> Dictionary:
	return {"id": id, "name": "測試" + id, "class_id": class_id, "base_level": 1}


func _granted(class_id: String, account: Dictionary, id: String = "hero") -> Dictionary:
	var character: Dictionary = _character(class_id, id)
	GearLoadout.grant_starter_gear(
		account, character, GameData.get_class_data(class_id), _generator
	)
	return character


## 一件有 slots 個插槽的裝備，加進倉庫並發 uid（照 GearDrops.deposit 的做法）。
static func _store(account: Dictionary, base: String, value: float, slots: int) -> Dictionary:
	var empty: Array[Dictionary] = []
	var item: Dictionary = GearItem.make(
		base, 1, GearItem.QUALITY_UNCOMMON, value, empty, {}, slots, false
	)
	var uid: int = maxi(1, int(account.get(GearLoadout.KEY_NEXT_UID, 1)))
	item[GearItem.KEY_UID] = uid
	account[GearLoadout.KEY_NEXT_UID] = uid + 1
	GearLoadout.storage(account).append(item)
	return item


static func _uid(item: Dictionary) -> int:
	return int(item[GearItem.KEY_UID])


func _derived(character: Dictionary, account: Dictionary) -> Dictionary:
	var class_data: Dictionary = GameData.get_class_data(str(character["class_id"]))
	var result: Dictionary = {}
	for row: Dictionary in CharacterSheet.derived(
		CharacterSheet.stats_of(character, class_data, GameData.balance, account, _catalog),
		1,
		GameData.balance
	):
		result[str(row[CharacterSheet.KEY_ID])] = float(row[CharacterSheet.KEY_VALUE])
	return result


func _battle(class_id: String) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	return Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(3),
		GameData.skills
	)


# ---- 資料與公式 ----


func test_catalog_reads_cards() -> void:
	assert_true(_cards.has_card(MINER), "有狂化侏儒礦工卡片")
	assert_false(_cards.has_card("card_mob_nothing"), "沒有的卡")
	assert_eq(_cards.ids()[0], "card_mob_draugr", "依檔案順序")
	var values: Dictionary[StringName, float] = _cards.stat_values(RAVEN)
	assert_almost_eq(values[StatIds.LUK], 2.0, EPSILON, "渡鴉：LUK +2")
	assert_almost_eq(values[StatIds.DISCOVERY], 0.05, EPSILON, "渡鴉：發現率 +5%")
	assert_true(_cards.stat_values("card_mob_nothing").is_empty(), "沒有的卡沒有效果")
	assert_true(_cards.is_target("animal") and _cards.is_target("boss"), "種族與階級都能當目標")
	assert_false(_cards.is_target("no_such_race"), "沒有的目標")
	# 直接建立的 GearCatalog（測試資料）沒有卡片資料 = 不套卡片。
	assert_null(GearCatalog.new({}, {}, {}, {}, []).cards, "測試資料的 catalog 沒有卡片")


## 03-formulas.md 第 16.1 節的測試向量。
func test_target_damage_multiplier() -> void:
	assert_almost_eq(Formulas.target_damage_multiplier(0.0, 0.0), 1.0, EPSILON, "沒有卡片 = 1.0")
	assert_almost_eq(Formulas.target_damage_multiplier(0.15, 0.0), 1.15, EPSILON, "對野獸 +15%")
	assert_almost_eq(Formulas.target_damage_multiplier(0.15, 0.1), 1.25, EPSILON, "種族與階級相加")


# ---- 收藏與鑲嵌 ----


func test_insert_and_remove_bookkeeping() -> void:
	var account: Dictionary = {"cards": {MINER: 2}}
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 2)
	assert_eq(CardSockets.first_empty(helm), 0, "第一個空插槽")
	assert_eq(CardSockets.insert(account, helm, 1, MINER, _catalog), CardSockets.OK, "鑲進第 2 格")
	assert_eq(CardSockets.slots(helm), PackedStringArray(["", MINER]), "寫進那一格")
	assert_eq(CardSockets.count(account, MINER), 1, "收藏扣一張")
	assert_eq(CardSockets.socketed_count(account, MINER), 1, "鑲嵌中一張")
	assert_eq(CardSockets.insert(account, helm, 0, MINER, _catalog), CardSockets.OK, "最後一張")
	assert_false((account["cards"] as Dictionary).has(MINER), "用完時從收藏移除這個鍵")
	assert_eq(CardSockets.owned_ids(account, _cards), PackedStringArray([MINER]), "全鑲上了仍列出")
	assert_eq(CardSockets.first_empty(helm), -1, "沒有空插槽")
	assert_eq(CardSockets.remove(account, helm, 1), MINER, "卸下第 2 格")
	assert_eq(CardSockets.remove(account, helm, 1), "", "已經空了")
	assert_eq(CardSockets.remove(account, helm, 5), "", "沒有那一格")
	assert_eq(CardSockets.count(account, MINER), 1, "免費卸下，回到收藏")
	assert_eq(CardSockets.socketed_count(account, MINER), 1, "另一格還鑲著")
	assert_eq(CardSockets.owned_ids({}, _cards).size(), 0, "沒有卡片時清單是空的")


func test_insert_denials() -> void:
	var account: Dictionary = {"cards": {MINER: 1, "card_mob_nothing": 3}}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var ring: Dictionary = _store(account, "eq_amulet", 2.0, 1)
	assert_eq(
		CardSockets.insert(account, ring, 0, "card_mob_nothing", _catalog),
		CardSockets.DENY_UNKNOWN,
		"資料裡沒有的卡"
	)
	assert_eq(
		CardSockets.insert(account, ring, 0, RAVEN, _catalog), CardSockets.DENY_NONE_LEFT, "收藏沒有"
	)
	assert_eq(CardSockets.insert(account, ring, 1, MINER, _catalog), CardSockets.DENY_NO_SLOT, "超出")
	assert_eq(
		CardSockets.insert(account, ring, -1, MINER, _catalog), CardSockets.DENY_NO_SLOT, "負數"
	)
	var starter: Dictionary = GearLoadout.find(account, GearLoadout.uid_in(hero, "weapon"))
	assert_eq(
		CardSockets.insert(account, starter, 0, MINER, _catalog),
		CardSockets.DENY_NO_SLOT,
		"初始裝備（普通）沒有插槽"
	)
	account["cards"][MINER] = 2
	CardSockets.insert(account, ring, 0, MINER, _catalog)
	assert_eq(
		CardSockets.insert(account, ring, 0, MINER, _catalog), CardSockets.DENY_FILLED, "已經有卡"
	)
	assert_eq(CardSockets.count(account, MINER), 1, "被拒絕時不扣")


# ---- 只有穿著中的裝備上的卡片生效（S1.9-05） ----


func test_cards_apply_only_when_worn() -> void:
	var account: Dictionary = {"cards": {MINER: 1}}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 1)
	var bare: Dictionary = _derived(hero, account)
	CardSockets.insert(account, helm, 0, MINER, _catalog)
	var unworn: Dictionary = _derived(hero, account)
	for id: String in bare:
		assert_almost_eq(unworn[id], bare[id], EPSILON, "未穿著：卡片不生效（%s）" % id)
	GearLoadout.equip(account, hero, _uid(helm), _catalog)
	var worn: Dictionary = _derived(hero, account)
	var def_curve: Dictionary = GameData.get_balance_section("curves")["def"]
	var helm_def: float = Formulas.def_percent(19.0 + 5.0, float(def_curve["constant"]))
	assert_almost_eq(worn["def"], helm_def, EPSILON, "頭盔本身的 DEF")
	assert_almost_eq(worn["atk"] - bare["atk"], 12.0, EPSILON, "穿著：STR +4 → ATK +12")
	# 換裝：同一欄換上另一頂沒有卡的頭盔 → 卡片跟著舊頭盔回到背包、不再生效。
	var other: Dictionary = _store(account, "eq_iron_helm", 5.0, 1)
	GearLoadout.equip(account, hero, _uid(other), _catalog)
	var swapped: Dictionary = _derived(hero, account)
	assert_almost_eq(swapped["atk"], bare["atk"], EPSILON, "換裝後：卡片不生效")
	assert_almost_eq(swapped["def"], helm_def, EPSILON, "新頭盔的 DEF 照算")
	GearLoadout.equip(account, hero, _uid(helm), _catalog)
	assert_almost_eq(_derived(hero, account)["atk"] - bare["atk"], 12.0, EPSILON, "換回來又生效")
	# 穿著中卸下卡片 → 立刻不生效；卸下裝備 → 回到原值。
	CardSockets.remove(account, helm, 0)
	assert_almost_eq(_derived(hero, account)["atk"], bare["atk"], EPSILON, "卸下卡片")
	CardSockets.insert(account, helm, 0, MINER, _catalog)
	GearLoadout.unequip(hero, "head")
	var removed: Dictionary = _derived(hero, account)
	for id: String in bare:
		assert_almost_eq(removed[id], bare[id], EPSILON, "卸下裝備後回到原值（%s）" % id)


## 卡片的修正值是自己的來源（card:<uid>:<插槽>、種類 CARD），重套時不會重複累加。
func test_apply_replaces_card_modifiers() -> void:
	var account: Dictionary = {"cards": {MINER: 2}}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 2)
	CardSockets.insert(account, helm, 0, MINER, _catalog)
	CardSockets.insert(account, helm, 1, MINER, _catalog)
	GearLoadout.equip(account, hero, _uid(helm), _catalog)
	var stats: CharacterStats = CharacterStats.new(
		GameData.get_class_data(SWORDSMAN), {}, GameData.balance
	)
	var base_str: float = stats.attribute(StatIds.STR)
	for k: int in 3:
		GearLoadout.apply(
			stats,
			GearLoadout.worn_items(account, hero),
			_catalog,
			GameData.get_class_data(SWORDSMAN)
		)
	assert_almost_eq(stats.attribute(StatIds.STR) - base_str, 8.0, EPSILON, "兩張 STR +4，套三次不累加")
	var mods: Array[Modifier] = CardSockets.modifiers(helm, _cards)
	assert_eq(mods.size(), 2, "每張卡一個修正")
	assert_eq(mods[1].source_id, "card:%d:1" % _uid(helm), "來源 = card:uid:插槽")
	assert_eq(mods[0].source_kind, Modifier.SourceKind.CARD, "種類 CARD")


func test_compare_counts_cards() -> void:
	var account: Dictionary = {"cards": {MINER: 1}}
	var with_card: Dictionary = _store(account, "eq_iron_helm", 5.0, 1)
	var plain: Dictionary = _store(account, "eq_iron_helm", 5.0, 1)
	CardSockets.insert(account, with_card, 0, MINER, _catalog)
	var rows: Array[Dictionary] = GearBag.compare([plain], [with_card], _catalog)
	var str_row: Dictionary = {}
	for row: Dictionary in rows:
		if str(row[GearBag.KEY_STAT]) == "str":
			str_row = row
	assert_false(str_row.is_empty(), "比較表有 STR 列（來自卡片）")
	assert_almost_eq(float(str_row.get(GearBag.KEY_BEFORE, 0.0)), 4.0, EPSILON, "換下的那件有 +4")
	assert_almost_eq(float(str_row.get(GearBag.KEY_AFTER, -1.0)), 0.0, EPSILON, "換上的沒有")


## 自建卡片資料的目錄（_catalog 拿掉了 slots = 不限部位）：礦工只能武器、渡鴉頭部或飾品、不限部位卡不寫 slots。
func _slotted_catalog() -> GearCatalog:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	catalog.cards = (
		CardCatalog
		. new(
			{
				"cards":
				[
					{"id": MINER, "slots": ["weapon"], "effects": [{"stat": "str", "value": 3}]},
					{
						"id": RAVEN,
						"slots": ["head", "accessory"],
						"effects": [{"stat": "luk", "value": 2}]
					},
					{"id": ANY_SLOT, "effects": [{"stat": "kill_heal", "value": 0.5}]},
				]
			}
		)
	)
	return catalog


func test_card_slots_from_data() -> void:
	var cards: CardCatalog = _slotted_catalog().cards
	assert_eq(cards.slots_of(MINER), PackedStringArray(["weapon"]), "礦工：武器")
	assert_eq(cards.slots_of(RAVEN), PackedStringArray(["head", "accessory"]), "渡鴉：兩個部位")
	assert_eq(cards.slots_of(ANY_SLOT), GearSlots.SLOT_TYPES, "沒寫 slots：不限部位")
	assert_eq(cards.slots_of("card_mob_nothing"), GearSlots.SLOT_TYPES, "資料裡沒有的卡：不限（鑲嵌另外擋）")
	assert_true(cards.fits(RAVEN, GearSlots.ACCESSORY), "渡鴉可以進飾品")
	assert_false(cards.fits(MINER, GearSlots.HEAD), "礦工不能進頭部")


func test_insert_checks_slot_type() -> void:
	var catalog: GearCatalog = _slotted_catalog()
	var account: Dictionary = {"cards": {MINER: 2, RAVEN: 1, ANY_SLOT: 1}}
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 2)
	var sword: Dictionary = _store(account, "eq_broadsword", 5.0, 2)
	assert_eq(
		CardSockets.insert(account, helm, 0, MINER, catalog), CardSockets.DENY_WRONG_SLOT, "礦工不能鑲頭盔"
	)
	assert_eq(int(account["cards"][MINER]), 2, "被擋時收藏不變")
	assert_eq(CardSockets.slots(helm), PackedStringArray(["", ""]), "被擋時插槽不變")
	assert_eq(CardSockets.insert(account, helm, 0, RAVEN, catalog), CardSockets.OK, "渡鴉可以鑲頭盔")
	assert_eq(
		CardSockets.insert(account, helm, 1, ANY_SLOT, catalog), CardSockets.OK, "沒寫 slots 的卡不限"
	)
	assert_eq(CardSockets.insert(account, sword, 0, MINER, catalog), CardSockets.OK, "礦工可以鑲武器")


func test_holders() -> void:
	var account: Dictionary = {"cards": {MINER: 3}}
	var sword: Dictionary = _store(account, "eq_broadsword", 5.0, 2)
	var other_sword: Dictionary = _store(account, "eq_broadsword", 5.0, 1)
	_store(account, "eq_broadsword", 5.0, 1)
	CardSockets.insert(account, sword, 0, MINER, _catalog)
	CardSockets.insert(account, sword, 1, MINER, _catalog)
	CardSockets.insert(account, other_sword, 0, MINER, _catalog)
	var uids: Array[int] = []
	for item: Dictionary in CardSockets.holders(account, MINER):
		uids.append(_uid(item))
	assert_eq(uids, [_uid(sword), _uid(other_sword)], "鑲兩張的那件列一次，沒鑲的不列")
	assert_true(CardSockets.holders(account, RAVEN).is_empty(), "沒鑲的卡：空的")


func test_return_misplaced() -> void:
	var catalog: GearCatalog = _slotted_catalog()
	var account: Dictionary = {"cards": {RAVEN: 1}}
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 3)
	var sword: Dictionary = _store(account, "eq_broadsword", 5.0, 1)
	var unknown_base: Dictionary = _store(account, "eq_removed_base", 5.0, 1)
	helm[GearItem.KEY_CARDS] = [MINER, RAVEN, "card_mob_deleted"]
	sword[GearItem.KEY_CARDS] = [MINER]
	unknown_base[GearItem.KEY_CARDS] = [MINER]
	assert_eq(CardSockets.return_misplaced(account, catalog), 1, "退回 1 張")
	assert_eq(
		CardSockets.slots(helm),
		PackedStringArray(["", RAVEN, "card_mob_deleted"]),
		"頭盔：礦工退回，渡鴉與資料裡沒有的卡留著"
	)
	assert_eq(CardSockets.slots(sword), PackedStringArray([MINER]), "武器上的礦工不動")
	assert_eq(CardSockets.slots(unknown_base), PackedStringArray([MINER]), "認不得的基底不動")
	assert_eq(int(account["cards"][MINER]), 1, "礦工回到收藏")
	assert_eq(int(account["cards"][RAVEN]), 1, "渡鴉收藏不變")
	assert_eq(CardSockets.return_misplaced(account, catalog), 0, "再跑一次沒有可退的")


func test_unknown_cards_are_skipped() -> void:
	var account: Dictionary = {"cards": {"card_mob_deleted": 2, MINER: 1}}
	assert_eq(CardSockets.owned_ids(account, _cards), PackedStringArray([MINER]), "資料裡沒有的卡不列")
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 1)
	(helm[GearItem.KEY_CARDS] as Array)[0] = "card_mob_deleted"
	assert_true(CardSockets.stat_values(helm, _cards).is_empty(), "沒有效果")
	assert_eq(CardSockets.modifiers(helm, _cards).size(), 0, "沒有修正值")
	assert_eq(CardSockets.remove(account, helm, 0), "card_mob_deleted", "還是可以卸下")
	assert_eq(int(account["cards"]["card_mob_deleted"]), 3, "放回收藏（資料保留）")


# ---- 戰鬥裡的讀取端 ----


## 遠征套用角色穿著的裝備時，上面的卡片一起生效（Arena.apply_character → GearLoadout.apply）。
func test_battle_applies_worn_cards() -> void:
	var account: Dictionary = {"cards": {MINER: 1}}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var helm: Dictionary = _store(account, "eq_iron_helm", 5.0, 1)
	CardSockets.insert(account, helm, 0, MINER, _catalog)
	var battle: Battle = _battle(SWORDSMAN)
	Arena.apply_character(battle, hero, account)
	var bare_str: float = battle.stats.attribute(StatIds.STR)
	GearLoadout.equip(account, hero, _uid(helm), _catalog)
	Arena.apply_character(battle, hero, account)
	assert_almost_eq(battle.stats.attribute(StatIds.STR) - bare_str, 4.0, EPSILON, "STR +4")


func test_damage_vs_target_in_battle() -> void:
	var battle: Battle = _battle(MAGE)
	assert_eq(battle.hits.type_multipliers.size(), 0, "沒有卡片時不多乘")
	var source: String = CardSockets.SOURCE_PREFIX + "1:0"
	battle.stats.block.add_modifier(
		Modifier.flat(StatIds.damage_vs("human"), 0.15, source, Modifier.SourceKind.CARD)
	)
	battle.stats.block.add_modifier(
		Modifier.flat(StatIds.damage_vs("normal"), 0.1, source, Modifier.SourceKind.CARD)
	)
	battle.refresh_stats()
	assert_eq(
		battle.hits.type_multipliers.size(),
		battle.roster.size() * ElementIds.COUNT,
		"每個屬性 × 每種怪一個倍率"
	)
	var grunt: int = battle.enemies.type_index_of(GRUNT)
	var index: int = battle.enemies.spawn(grunt, Vector2(3.0, 3.0))
	assert_true(battle.hits.strike(battle.enemies, index, 10.0, "mg_basic"), "命中")
	assert_eq(str(battle.roster[grunt].get("race", "")), "human", "前提：測試怪是人類型")
	assert_eq(str(battle.roster[grunt].get("rank", "normal")), "normal", "前提：一般怪")
	assert_almost_eq(battle.hits.amounts[0], 10.0 * 1.25, EPSILON, "種族與階級的加成相加")
	battle.stats.block.remove_by_source_prefix(CardSockets.SOURCE_PREFIX)
	battle.refresh_stats()
	assert_eq(battle.hits.type_multipliers.size(), 0, "移除後恢復")


func test_kill_heal_in_battle() -> void:
	var battle: Battle = _battle(SWORDSMAN)
	battle.stats.block.add_modifier(
		Modifier.flat(StatIds.KILL_HEAL, 0.5, "card:1:0", Modifier.SourceKind.CARD)
	)
	battle.refresh_stats()
	battle.run.hp = battle.run.max_hp - 10.0
	for k: int in 3:
		var grunt: int = battle.enemies.type_index_of(GRUNT)
		var index: int = battle.enemies.spawn(grunt, Vector2(3.0 + k, 3.0))
		battle.hits.strike(battle.enemies, index, 99999.0, "sw_basic")
	battle._resolve_hits()
	assert_eq(battle.run.kills, 3, "擊殺 3 隻")
	assert_almost_eq(battle.run.hp, battle.run.max_hp - 10.0 + 1.5, EPSILON, "每隻回復 0.5")


## 持續傷害只乘一次「對某種怪的傷害」：燃燒的每跳從乘倍率之前的傷害（HitLog.base_amounts）算，
## 每跳經過 strike 時再乘一次（不是 1.15²）。
func test_damage_vs_target_applies_once_to_dot() -> void:
	var battle: Battle = _battle(MAGE)
	battle.stats.block.add_modifier(
		Modifier.flat(StatIds.damage_vs("human"), 0.15, "card:1:0", Modifier.SourceKind.CARD)
	)
	battle.refresh_stats()
	battle.learn_skill(GameData.skills["mg_fire_ball"])
	var index: int = battle.enemies.spawn(0, Vector2(3.0, 3.0))
	battle.hits.strike(battle.enemies, index, 10.0, "mg_fire_ball")
	assert_almost_eq(battle.hits.base_amounts[0], 10.0, EPSILON, "乘倍率之前")
	assert_almost_eq(battle.hits.amounts[0], 11.5, EPSILON, "實際造成")
	battle.skills.apply_on_hit(battle, 0)
	battle.hits.clear()
	battle.enemies.statuses.tick(1.0, battle.enemies, battle.hits)
	assert_gt(battle.hits.size(), 0, "燃燒跳了")
	var burn: float = 0.0
	for spec: Dictionary in GameData.skills["mg_fire_ball"]["on_hit"]:
		if str(spec.get("status", "")) == "burn":
			burn = (
				battle.enemies.statuses.dot_ratio(EnemyStatuses.Dot.BURN)
				+ float(spec.get("multiplier", 0.0))
			)
	var per_tick: float = 10.0 * burn * (1.0 + battle.stats.bonus(StatIds.DOT_BONUS))
	assert_almost_eq(
		battle.hits.base_amounts[0], per_tick, EPSILON, "每跳的基礎 = 命中 × 燃燒倍率（statuses.dots ＋ 技能的加成）"
	)
	assert_almost_eq(battle.hits.amounts[0], per_tick * 1.15, EPSILON, "每跳只乘一次 1.15")


## 目標易傷也只乘一次：燃燒的每跳從乘易傷之前的傷害算，每跳經過 strike 時再乘一次（不是 1.2²）。
func test_vulnerability_applies_once_to_dot() -> void:
	var battle: Battle = _battle(MAGE)
	battle.learn_skill(GameData.skills["mg_fire_ball"])
	var index: int = battle.enemies.spawn(0, Vector2(3.0, 3.0))
	battle.enemies.statuses.apply_vulnerable(index, 0.2, 30.0)
	battle.hits.strike(battle.enemies, index, 10.0, "mg_fire_ball")
	assert_almost_eq(battle.hits.base_amounts[0], 10.0, EPSILON, "乘易傷之前")
	assert_almost_eq(battle.hits.amounts[0], 12.0, EPSILON, "實際造成 × 1.2")
	battle.skills.apply_on_hit(battle, 0)
	battle.hits.clear()
	battle.enemies.statuses.tick(1.0, battle.enemies, battle.hits)
	assert_gt(battle.hits.size(), 0, "燃燒跳了")
	var burn: float = 0.0
	for spec: Dictionary in GameData.skills["mg_fire_ball"]["on_hit"]:
		if str(spec.get("status", "")) == "burn":
			burn = (
				battle.enemies.statuses.dot_ratio(EnemyStatuses.Dot.BURN)
				+ float(spec.get("multiplier", 0.0))
			)
	var per_tick: float = 10.0 * burn * (1.0 + battle.stats.bonus(StatIds.DOT_BONUS))
	assert_almost_eq(battle.hits.amounts[0], per_tick * 1.2, EPSILON, "每跳只乘一次 1.2")
