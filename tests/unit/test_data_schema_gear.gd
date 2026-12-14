extends GutTest
## 永久裝備的資料檔驗證（04-architecture.md 第 9 節）：data/equipment/ 的 bases、
## data/equipment/affixes.json、平衡區段 gear、data/classes/ 的 starter_gear。
## 從 test_data_schema.gd 分出來（gdlint 每個檔案最多 20 個公開函式）。

const CLASS_IDS: Array[String] = ["swordsman", "mage"]


func _assert_positive(section: Dictionary, key: String, label: String) -> void:
	assert_true(section.has(key), "%s 有欄位 %s" % [label, key])
	assert_gt(float(section.get(key, 0.0)), 0.0, "%s.%s 為正數" % [label, key])


func test_equipment_bases() -> void:
	var weapons: Dictionary = GameData.get_balance_section("weapon_classes")
	var ids: Array[String] = []
	var weapon_classes: Dictionary[String, bool] = {}
	for entry: Variant in GameData.equipment_bases.get("bases", []):
		assert_true(entry is Dictionary, "裝備基底是物件")
		if not entry is Dictionary:
			continue
		var base: Dictionary = entry
		var id: String = str(base.get("id", ""))
		assert_true(id.begins_with("eq_"), "裝備基底 ID 以 eq_ 開頭：%s" % id)
		assert_false(ids.has(id), "裝備基底 ID 不重複：%s" % id)
		ids.append(id)
		var slot: String = str(base.get("slot", ""))
		assert_has(GearSlots.SLOT_TYPES, slot, "%s 的部位合法" % id)
		var owner: String = str(base.get("class", ""))
		assert_true(owner.is_empty() or CLASS_IDS.has(owner), "%s 的職業合法" % id)
		var stat: String = str(base.get("stat", ""))
		assert_true(int(base.get("min", 0)) > 0, "%s 的下限為正" % id)
		assert_lte(int(base.get("min", 0)), int(base.get("max", 0)), "%s 的範圍合法" % id)
		assert_eq(float(base.get("min", 0)), roundf(float(base.get("min", 0))), "%s 的下限是整數" % id)
		if slot == GearSlots.WEAPON:
			var weapon_class: String = str(base.get("weapon_class", ""))
			assert_true(weapons.has(weapon_class), "%s 的武器類別在 balance.weapon_classes" % id)
			assert_false(owner.is_empty(), "%s：武器限定職業" % id)
			weapon_classes[weapon_class] = true
			assert_has(["equipment_atk", "equipment_matk"], stat, "%s 的基礎數值是攻擊力" % id)
			# S1.9-01：Tier 1 武器 25～45。
			assert_gte(float(base.get("min", 0)), 25.0, "%s 的下限 ≥ 25" % id)
			assert_lte(float(base.get("max", 0)), 45.0, "%s 的上限 ≤ 45" % id)
		else:
			assert_false(base.has("weapon_class"), "%s：只有武器有武器類別" % id)
			assert_false(bool(base.get("blocks_shield", false)), "%s：只有武器會佔用盾牌欄" % id)
			assert_eq(stat, "def", "%s 的基礎數值是 DEF" % id)
	# SX-10：五種武器類別都有基底，而且就是 balance.weapon_classes 的全部。
	var expected: Array = weapons.keys()
	expected.sort()
	var actual: Array = weapon_classes.keys()
	actual.sort()
	assert_eq(actual, expected, "每種武器類別都有基底")


## 舊的詞綴結構與詞綴表（legacy；新的附加能力在閘門 test_gate_gear_affixes）。
func test_equipment_affixes() -> void:
	var data: Dictionary = GameData.equipment_affixes.get("legacy", {})
	var structure: Variant = data.get("quality_structure", [])
	assert_true(structure is Array and (structure as Array).size() == 5, "五種品質的詞綴結構")
	var groups: Array[String] = ["main", "offense", "defense", "legendary"]
	var ids: Array[String] = []
	var known_stats: Array[String] = []
	for stat_id: StringName in [
		StatIds.CRIT_BONUS,
		StatIds.HASTE,
		StatIds.AREA_BONUS,
		StatIds.PIERCE_BONUS,
		StatIds.HP_FLAT,
		StatIds.ARMOR,
		StatIds.MOVE_SPEED_BONUS,
		StatIds.EVASION_BONUS
	]:
		known_stats.append(String(stat_id))
	for stat_id: StringName in StatIds.ATTRIBUTES:
		known_stats.append(String(stat_id))
	known_stats.append("skill_damage")
	for entry: Variant in data.get("affixes", []):
		var affix: Dictionary = entry if entry is Dictionary else {}
		var id: String = str(affix.get("id", ""))
		assert_false(id.is_empty() or ids.has(id), "詞綴 ID 不為空且不重複：%s" % id)
		ids.append(id)
		assert_has(groups, str(affix.get("group", "")), "%s 的組別合法" % id)
		assert_has(known_stats, str(affix.get("stat", "")), "%s 的數值 ID 合法" % id)
		assert_gt(float(affix.get("min", 0.0)), 0.0, "%s 的下限為正" % id)
		assert_lte(float(affix.get("min", 0.0)), float(affix.get("max", 0.0)), "%s 的範圍合法" % id)
		assert_gt(float(affix.get("step", 0.0)), 0.0, "%s 有取值間隔" % id)
		for owner: Variant in affix.get("classes", []):
			assert_has(CLASS_IDS, str(owner), "%s 限定的職業合法" % id)
		for slot: Variant in affix.get("slots", []):
			assert_has(GearSlots.SLOT_TYPES, str(slot), "%s 限定的部位合法" % id)
		for weapon_class: Variant in affix.get("weapon_classes", []):
			assert_true(
				GameData.get_balance_section("weapon_classes").has(str(weapon_class)),
				"%s 限定的武器類別合法" % id
			)
	for attribute: StringName in StatIds.ATTRIBUTES:
		assert_has(ids, String(attribute), "主要素質 %s 有詞綴" % attribute)


func test_balance_gear() -> void:
	var gear: Dictionary = GameData.get_balance_section("gear")
	for key: String in ["tier_count", "gs_per_tier", "gs_per_refine", "max_refine"]:
		_assert_positive(gear, key, "balance.gear")
	for key: String in ["affix_tier_growth", "refine_base_bonus", "blocks_shield_gs_multiplier"]:
		_assert_positive(gear, key, "balance.gear")
	for key: String in ["quality_gs_coefficients", "card_slots"]:
		var values: Variant = gear.get(key)
		assert_true(values is Array and (values as Array).size() == 5, "gear.%s 有五種品質" % key)


func test_starter_gear() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	for entry: Dictionary in GameData.classes:
		var class_id: String = str(entry.get("id", ""))
		var list: Variant = entry.get("starter_gear")
		assert_true(list is Array and not (list as Array).is_empty(), "%s 有初始裝備" % class_id)
		var has_weapon: bool = false
		for item: Variant in list if list is Array else []:
			var base_id: String = str((item as Dictionary).get("base", ""))
			assert_true(
				catalog.is_wearable(base_id, class_id), "%s 穿得了初始裝備 %s" % [class_id, base_id]
			)
			var base: Dictionary = catalog.base(base_id)
			var value: float = float((item as Dictionary).get("value", 0.0))
			assert_between(
				value,
				float(base.get("min", 0)),
				float(base.get("max", 0)),
				"%s 的初始裝備 %s 在 Tier 1 範圍內" % [class_id, base_id]
			)
			if catalog.slot_of(base_id) == GearSlots.WEAPON:
				has_weapon = true
				assert_eq(
					str(base.get("weapon_class", "")),
					str(entry.get("default_weapon", "")),
					"%s 的初始武器是預設武器類別" % class_id
				)
		assert_true(has_weapon, "%s 的初始裝備有武器" % class_id)


## data/cards/：每種怪物（含頭目與災主，不含 mob_test_*）一張卡、ID = card_ + 怪物 ID、
## 效果的數值 ID 都有讀取端（素質、已知的數值、對某種怪的傷害的目標存在、指定技能存在）；
## 每種怪物的種族都在 races 裡；每張卡都寫了 slots（非空、不重複、都是部位 ID）。
func test_cards_data() -> void:
	var cards: CardCatalog = CardCatalog.from_game_data()
	assert_gt(cards.races.size(), 0, "有種族清單")
	var known: Array[String] = [
		"str",
		"agi",
		"vit",
		"int",
		"dex",
		"luk",
		"crit_bonus",
		"haste",
		"area_bonus",
		"pierce_bonus",
		"hp_flat",
		"hp_pct",
		"armor",
		"move_speed_bonus",
		"evasion_bonus",
		"dot_bonus",
		"discovery",
		"kill_heal",
	]
	var monster_ids: Array[String] = []
	for monster: Dictionary in GameData.monsters:
		var monster_id: String = str(monster.get("id", ""))
		monster_ids.append(monster_id)
		assert_has(cards.races, str(monster.get("race", "")), "%s 的種族合法" % monster_id)
		if (
			monster_id.begins_with("mob_test_")
			or monster_id.begins_with(GameData.EVENT_MONSTER_PREFIX)
		):
			continue
		assert_true(cards.has_card(GearDrops.card_id(monster_id)), "%s 有對應的卡片" % monster_id)
	for card_id: String in cards.ids():
		assert_true(card_id.begins_with(GearDrops.CARD_PREFIX), "卡片 ID 以 card_ 開頭：%s" % card_id)
		assert_has(monster_ids, GearDrops.card_monster(card_id), "%s 對應的怪物存在" % card_id)
		var slots: Variant = cards.cards[card_id].get(CardCatalog.KEY_SLOTS)
		assert_true(slots is Array and not (slots as Array).is_empty(), "%s 寫了 slots" % card_id)
		if slots is Array:
			var seen: Array[String] = []
			for slot_type: Variant in slots:
				assert_has(
					GearSlots.SLOT_TYPES, str(slot_type), "%s 的部位合法：%s" % [card_id, slot_type]
				)
				assert_does_not_have(seen, str(slot_type), "%s 的部位不重複" % card_id)
				seen.append(str(slot_type))
		var effects: Array[Dictionary] = cards.effects(card_id)
		assert_gt(effects.size(), 0, "%s 有效果" % card_id)
		for effect: Dictionary in effects:
			var stat: String = str(effect.get("stat", ""))
			assert_gt(float(effect.get("value", 0.0)), 0.0, "%s 的 %s 為正數" % [card_id, stat])
			if stat.begins_with(StatIds.DAMAGE_VS_PREFIX):
				var target: String = stat.substr(StatIds.DAMAGE_VS_PREFIX.length())
				assert_true(cards.is_target(target), "%s 的目標存在：%s" % [card_id, target])
			elif stat.begins_with(StatIds.BASIC_ON_HIT_PREFIX):
				var status: String = stat.substr(StatIds.BASIC_ON_HIT_PREFIX.length())
				assert_has(EnemyStatuses.DOT_IDS, status, "%s 的狀態是持續傷害：%s" % [card_id, status])
				assert_true(float(effect.get("value", 0.0)) <= 1.0, "%s 的機率不超過 1" % card_id)
			elif stat.begins_with(StatIds.SKILL_DAMAGE_PREFIX):
				var skill: String = stat.substr(StatIds.SKILL_DAMAGE_PREFIX.length())
				assert_true(GameData.skills.has(skill), "%s 指定的技能存在：%s" % [card_id, skill])
			else:
				assert_has(known, stat, "%s 的數值有讀取端：%s" % [card_id, stat])
			var name: String = GearText.stat_name(stat)
			assert_false(name.contains("UI_GEAR_STATNAME_"), "缺數值名稱：%s" % stat)
			assert_false(name.contains("STATUS_"), "缺狀態名稱：%s" % stat)
	for target: String in cards.races + cards.rank_targets:
		var key: String = GearText.target_name_key(target)
		assert_ne(TranslationServer.translate(key), key, "缺目標名稱：%s" % key)


## 行商：平衡區段 trader 與 data/economy/refine.json 的 ores。
func test_trader_data() -> void:
	var config: Dictionary = GameData.get_balance_section("trader")
	assert_gt(float(config.get("silver_per_gear_score", 0.0)), 0.0, "每點戰備值的碎銀為正數")
	var marks: Array = config.get("marks_per_tier_by_quality", [])
	assert_eq(marks.size(), GearItem.QUALITY_TEXT_IDS.size(), "每種品質都有印記")
	for k: int in marks.size():
		assert_true(int(marks[k]) >= 0, "印記不為負")
		if k > 0:
			assert_true(int(marks[k]) >= int(marks[k - 1]), "品質越高印記不減")
	var prices: Dictionary = config.get("card_prices", {})
	for monster: Dictionary in GameData.monsters:
		var card_owner: String = str(monster.get("id", ""))
		if (
			card_owner.begins_with("mob_test_")
			or card_owner.begins_with(GameData.EVENT_MONSTER_PREFIX)
		):
			continue
		var rank: String = str(monster.get("rank", ""))
		assert_true(prices.has(rank), "卡片售價有 %s 階級" % rank)
	for rank: Variant in prices:
		var price: Dictionary = prices[rank]
		assert_gt(int(price.get("silver", 0)), 0, "%s 卡片的碎銀為正數" % rank)
		assert_true(int(price.get("marks", -1)) >= 0, "%s 卡片的印記不為負" % rank)
	assert_gt(int(config.get("bulk_count", 0)), 1, "一次買多個的數量 > 1")
	var trader: Trader = Trader.from_game_data()
	assert_gt(trader.ores.size(), 0, "有礦石")
	var max_refine: int = int(GameData.get_balance_section("gear").get("max_refine", 0))
	var covered: Dictionary = {}
	for ore: Dictionary in trader.ores:
		var ore_id: String = str(ore.get("id", ""))
		assert_true(ore_id.begins_with("ore_"), "礦石 ID 以 ore_ 開頭：%s" % ore_id)
		if OreSale.is_for_sale(ore):
			assert_gt(int(ore.get("price", 0)), 0, "%s 有價格" % ore_id)
		var low: int = int(ore.get("refine_min", 0))
		var high: int = int(ore.get("refine_max", 0))
		assert_true(low >= 1 and low <= high and high <= max_refine, "%s 的精煉範圍合法" % ore_id)
		for level: int in range(low, high + 1):
			assert_false(covered.has(level), "+%d 只有一種礦石" % level)
			covered[level] = true
		for suffix: String in ["_NAME", "_DESC"]:
			var text_id: String = ore_id.to_upper() + suffix
			assert_ne(TranslationServer.translate(text_id), text_id, "缺翻譯：%s" % text_id)
	assert_eq(covered.size(), max_refine, "+1～+%d 每一級都有礦石" % max_refine)
	assert_gt(trader.ore_ids(true).size(), 0, "行商至少賣一種")
	for reason: String in [
		Trader.DENY_UNKNOWN,
		Trader.DENY_NOT_SOLD,
		Trader.DENY_COUNT,
		Trader.DENY_DAILY,
		Trader.DENY_SILVER
	]:
		var key: String = "UI_TRADER_DENY_" + reason.to_upper()
		assert_ne(TranslationServer.translate(key), key, "缺翻譯：%s" % key)


## 鐵匠：平衡區段 refine。成功率在 (0, 1]，越高級越難；+1～+6 必須是 100%（M-29），一開始的上限不超過最高。
func test_refine_data() -> void:
	var config: Dictionary = GameData.get_balance_section("refine")
	var max_refine: int = int(GameData.get_balance_section("gear").get("max_refine", 0))
	var rates: Array = config.get("success_rates", [])
	assert_eq(rates.size(), max_refine, "每一級都有成功率")
	for level: int in range(1, 7):
		assert_eq(float(rates[level - 1]), 1.0, "+%d 必成功（M-29）" % level)
	var base_max: int = int(config.get("base_max_refine", 0))
	assert_true(base_max >= 1 and base_max <= max_refine, "一開始的上限在 1～最高之間")
	assert_false(str(config.get("unlock_max_refine_map", "")).is_empty(), "有放寬上限的條件")
	for level: int in range(1, rates.size() + 1):
		var rate: float = float(rates[level - 1])
		assert_true(rate > 0.0 and rate <= 1.0, "+%d 的成功率在 (0, 1]" % level)
		if level > 1:
			assert_true(rate <= float(rates[level - 2]), "+%d 的成功率不高於前一級" % level)
	for key: String in ["ores_by_level", "silver_by_level"]:
		var costs: Array = config.get(key, [])
		assert_eq(costs.size(), max_refine, "%s 每一級都有" % key)
		for level: int in range(1, costs.size() + 1):
			assert_gt(int(costs[level - 1]), 0, "%s +%d 為正數" % [key, level])
	for reason: String in [
		Smith.DENY_MISSING,
		Smith.DENY_STARTER,
		Smith.DENY_LOCKED,
		Smith.DENY_MAX,
		Smith.DENY_NO_ORE_TYPE,
		Smith.DENY_ORE,
		Smith.DENY_SILVER,
	]:
		var key: String = "UI_SMITH_DENY_" + reason.to_upper()
		assert_ne(TranslationServer.translate(key), key, "缺翻譯：%s" % key)
	for lock: String in [Smith.LOCK_WORN_BY_OTHER, Smith.LOCK_MAX]:
		var key: String = "UI_SMITH_LOCK_" + lock.to_upper()
		assert_ne(TranslationServer.translate(key), key, "缺翻譯：%s" % key)
