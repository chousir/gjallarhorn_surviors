extends "res://tests/fixtures/baseline_test.gd"
## 穿戴（SX-09、SX-10、SV-13）：初始裝備的發放與刪角色時移除、穿上與卸下的規則（職業、別的角色
## 穿著中、雙手武器與盾牌、飾品兩欄、武器欄只能換）、套進 CharacterStats（武器類別、持盾、數值）、
## 穿脫後狀態頁的數值、遠征套用角色的裝備、詞綴在戰鬥裡的讀取端（移動速度、貫穿、指定技能傷害）。
## 背包、排序、比較在 test_gear_bag。

const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"
const ROOT: String = "user://test_saves/gear_loadout"
const EPSILON: float = 0.0001

var _catalog: GearCatalog
var _generator: GearGenerator


func before_all() -> void:
	super()
	_catalog = GearCatalog.from_game_data()
	_generator = GearGenerator.new(_catalog)


func after_all() -> void:
	SaveStore.remove_tree(ROOT)
	SaveManager.open(SaveManager.default_root())
	Session.clear_character()
	super()


func _character(class_id: String, id: String = "hero") -> Dictionary:
	return {"id": id, "name": "測試" + id, "class_id": class_id, "base_level": 1}


## 一件指定數值的裝備，加進倉庫並發 uid（照 GearDrops.deposit 的做法）。
static func _store(account: Dictionary, item: Dictionary) -> int:
	var uid: int = maxi(1, int(account.get(GearLoadout.KEY_NEXT_UID, 1)))
	item[GearItem.KEY_UID] = uid
	account[GearLoadout.KEY_NEXT_UID] = uid + 1
	GearLoadout.storage(account).append(item)
	return uid


static func _plain(base: String, value: float, tier: int = 1) -> Dictionary:
	var empty: Array[Dictionary] = []
	return GearItem.make(base, tier, GearItem.QUALITY_COMMON, value, empty, {}, 0, false)


func _granted(class_id: String, account: Dictionary, id: String = "hero") -> Dictionary:
	var character: Dictionary = _character(class_id, id)
	GearLoadout.grant_starter_gear(
		account, character, GameData.get_class_data(class_id), _generator
	)
	return character


# ---- 初始裝備 ----


func test_starter_gear_granted_once() -> void:
	var account: Dictionary = {"next_gear_uid": 7}
	var character: Dictionary = _character(SWORDSMAN)
	assert_true(
		GearLoadout.grant_starter_gear(
			account, character, GameData.get_class_data(SWORDSMAN), _generator
		),
		"第一次發放"
	)
	var worn: Dictionary[String, Dictionary] = GearLoadout.equipped_items(account, character)
	assert_eq(worn.keys(), ["weapon", "armor", "shield", "bottom"], "劍士：武器、護甲、盾牌、下衣（依欄位順序）")
	assert_eq(GearLoadout.uid_in(character, "weapon"), 7, "從 next_gear_uid 發號")
	assert_eq(int(account["next_gear_uid"]), 11, "發了 4 個號")
	for item: Dictionary in worn.values():
		assert_true(GearItem.is_starter(item), "初始裝備")
		assert_false(bool(item[GearItem.KEY_NEW]), "初始裝備不標新取得")
		assert_eq(str(item[GearItem.KEY_OWNER]), "hero", "記下角色")
	assert_true(bool(character[GearLoadout.KEY_STARTER_GRANTED]), "標記發過了")
	assert_almost_eq(GearLoadout.gear_score(account, character, _catalog), 40.0, EPSILON, "GS 40")
	# 卸光再進來也不會再發。
	for slot: String in GearSlots.EQUIP_SLOTS:
		GearLoadout.unequip(character, slot)
	assert_false(
		GearLoadout.grant_starter_gear(
			account, character, GameData.get_class_data(SWORDSMAN), _generator
		),
		"不再發放"
	)
	assert_eq(GearLoadout.storage(account).size(), 4, "倉庫還是 4 件")
	var mage: Dictionary = _granted(MAGE, account, "sage")
	assert_eq(GearLoadout.worn_items(account, mage).size(), 3, "魔法師：法杖、法袍、長褲")
	assert_almost_eq(
		GearLoadout.gear_score(account, mage, _catalog), 30.0, EPSILON, "魔法師 GS 30（法杖可以持盾，不再 ×2）"
	)


## 舊角色（加入裝備之前建立的）讀進來沒有旗標：登入時補發並存檔；刪除角色時它的初始裝備一起刪。
func test_session_grants_and_repository_purges() -> void:
	SaveStore.remove_tree(ROOT)
	var repo: SaveRepository = SaveManager.open(ROOT)
	var created: Dictionary = repo.create_character(
		{"name": "舊角色", "class_id": MAGE, "gender": "female"}
	)
	assert_false(bool(created[GearLoadout.KEY_STARTER_GRANTED]), "新角色檔的預設是還沒發")
	var other: Dictionary = repo.create_character(
		{"name": "另一位", "class_id": SWORDSMAN, "gender": "male"}
	)
	Session.select_character(created)
	assert_eq(GearLoadout.storage(repo.account).size(), 3, "法師的 3 件進倉庫")
	var reloaded: Dictionary = repo.load_character(str(created["id"]))
	assert_true(bool(reloaded[GearLoadout.KEY_STARTER_GRANTED]), "角色檔已存旗標")
	assert_eq(int(reloaded["equipped"]["weapon"]), 1, "角色檔已存穿著")
	SaveManager.open(ROOT)
	assert_eq(GearLoadout.storage(SaveManager.account()).size(), 3, "帳號檔已存倉庫")
	Session.select_character(other)
	assert_eq(GearLoadout.storage(SaveManager.account()).size(), 7, "劍士再 4 件")
	assert_eq(Session.worn_by_others().size(), 3, "從劍士看：法師穿著的 3 件")
	SaveManager.repository().delete_character(str(created["id"]))
	var left: Array = GearLoadout.storage(SaveManager.account())
	assert_eq(left.size(), 4, "刪掉法師後只剩劍士的初始裝備")
	for item: Variant in left:
		assert_eq(str((item as Dictionary)[GearItem.KEY_OWNER]), str(other["id"]), "留下的是劍士的")
	Session.clear_character()


# ---- 穿上與卸下 ----


func test_equip_checks_class_owner_and_other_characters() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var sage: Dictionary = _granted(MAGE, account, "sage")
	var robe: int = GearLoadout.uid_in(sage, "armor")
	assert_eq(
		GearLoadout.check_equip(account, hero, robe, _catalog), GearLoadout.DENY_OWNER, "別的角色的初始裝備"
	)
	var staff: int = _store(account, _plain("eq_oak_staff", 30.0))
	assert_eq(
		GearLoadout.check_equip(account, hero, staff, _catalog), GearLoadout.DENY_CLASS, "劍士不能拿法杖"
	)
	var helm: int = _store(account, _plain("eq_iron_helm", 5.0))
	assert_eq(
		GearLoadout.check_equip(account, hero, helm, _catalog, {helm: "別人"}),
		GearLoadout.DENY_WORN_BY_OTHER,
		"別的角色穿著中"
	)
	assert_eq(GearLoadout.check_equip(account, hero, 999, _catalog), GearLoadout.DENY_MISSING)
	var weapon: int = GearLoadout.uid_in(hero, "weapon")
	assert_eq(
		GearLoadout.check_equip(account, hero, weapon, _catalog),
		GearLoadout.DENY_ALREADY_WORN,
		"已經穿著"
	)
	assert_eq(GearLoadout.equip(account, hero, helm, _catalog), GearLoadout.OK, "頭部是空的")
	assert_eq(GearLoadout.uid_in(hero, "head"), helm)
	assert_eq(GearLoadout.equip(account, hero, staff, _catalog), GearLoadout.DENY_CLASS, "不合法時不改")
	assert_eq(GearLoadout.uid_in(hero, "weapon"), weapon, "武器沒變")


## 雙手武器穿上時盾牌回到背包；穿著雙手武器時不能裝盾牌；換回單手劍後可以再裝。
func test_two_handed_weapon_and_shield() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var sword: int = GearLoadout.uid_in(hero, "weapon")
	var shield: int = GearLoadout.uid_in(hero, "shield")
	var greatsword: int = _store(account, _plain("eq_greatsword", 40.0))
	var item: Dictionary = GearLoadout.find(account, greatsword)
	assert_eq(
		GearLoadout.displaced_slots(hero, item, _catalog, "weapon"),
		PackedStringArray(["weapon", "shield"]),
		"換下單手劍與盾牌"
	)
	assert_eq(GearLoadout.equip(account, hero, greatsword, _catalog), GearLoadout.OK)
	assert_eq(GearLoadout.uid_in(hero, "weapon"), greatsword)
	assert_eq(GearLoadout.uid_in(hero, "shield"), 0, "盾牌卸下")
	assert_false(bool(item[GearItem.KEY_NEW]), "穿上後不再是新取得")
	assert_eq(
		GearLoadout.equip(account, hero, shield, _catalog),
		GearLoadout.DENY_SHIELD_BLOCKED,
		"雙手武器時不能裝盾"
	)
	assert_eq(GearLoadout.equip(account, hero, sword, _catalog), GearLoadout.OK, "換回單手劍")
	assert_eq(GearLoadout.equip(account, hero, shield, _catalog), GearLoadout.OK, "盾牌可以再裝")


func test_weapon_cannot_be_unequipped() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	assert_false(GearLoadout.can_unequip(hero, "weapon"), "武器欄只能換")
	assert_false(GearLoadout.unequip(hero, "weapon"))
	assert_ne(GearLoadout.uid_in(hero, "weapon"), 0, "武器還在")
	assert_true(GearLoadout.unequip(hero, "shield"), "盾牌可以卸")
	assert_false(GearLoadout.unequip(hero, "shield"), "已經是空的")
	assert_false(GearLoadout.unequip(hero, "head"), "頭部本來就空")


## 飾品兩欄：先放空的（點選了有裝備的那欄也一樣）；都滿時換掉點選的那欄，沒點選就換單件戰備值低的；
## 同一件換欄。
func test_accessory_slots() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var rare: Dictionary = _plain("eq_amulet", 2.0)
	rare[GearItem.KEY_QUALITY] = GearItem.QUALITY_RARE
	var a: int = _store(account, rare)
	var b: int = _store(account, _plain("eq_arm_ring", 2.0))
	var c: int = _store(account, _plain("eq_arm_ring", 3.0))
	assert_eq(GearLoadout.equip(account, hero, a, _catalog), GearLoadout.OK)
	assert_eq(GearLoadout.uid_in(hero, "accessory_1"), a, "第一欄")
	var third: Dictionary = GearLoadout.find(account, c)
	assert_eq(
		GearLoadout.target_slot(account, hero, third, _catalog, "accessory_1"),
		"accessory_2",
		"有空欄就放空欄，即使點選的是有裝備的那欄"
	)
	assert_eq(GearLoadout.equip(account, hero, b, _catalog, {}, "accessory_1"), GearLoadout.OK)
	assert_eq(GearLoadout.uid_in(hero, "accessory_2"), b, "第二欄是空的")
	assert_eq(GearLoadout.uid_in(hero, "accessory_1"), a, "點選的那欄不動")
	assert_eq(
		GearLoadout.target_slot(account, hero, third, _catalog),
		"accessory_2",
		"都滿時換戰備值低的（普通 10 < 稀有 15）"
	)
	assert_eq(
		GearLoadout.target_slot(account, hero, third, _catalog, "accessory_1"),
		"accessory_1",
		"兩欄都有時換掉點選的那欄"
	)
	assert_eq(GearLoadout.equip(account, hero, c, _catalog, {}, "accessory_1"), GearLoadout.OK)
	assert_eq(GearLoadout.uid_in(hero, "accessory_1"), c)
	assert_eq(GearLoadout.uid_in(hero, "accessory_2"), b, "另一欄不動")
	assert_eq(
		GearLoadout.equip(account, hero, b, _catalog, {}, "accessory_1"), GearLoadout.OK, "同一件換欄"
	)
	assert_eq(GearLoadout.uid_in(hero, "accessory_1"), b)
	assert_eq(GearLoadout.uid_in(hero, "accessory_2"), 0, "原本那欄空出來")


# ---- 數值 ----


## 套進 CharacterStats：數值修正、武器類別、持盾；重複套用不會疊加。
func test_apply_sets_weapon_class_shield_and_modifiers() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var class_data: Dictionary = GameData.get_class_data(SWORDSMAN)
	var stats: CharacterStats = CharacterStats.new(
		class_data, CharacterStats.default_attributes(class_data), GameData.balance
	)
	GearLoadout.apply(stats, GearLoadout.worn_items(account, hero), _catalog, class_data)
	GearLoadout.apply(stats, GearLoadout.worn_items(account, hero), _catalog, class_data)
	assert_almost_eq(stats.block.value_of(StatIds.EQUIPMENT_ATK), 35.0, EPSILON, "不疊加")
	assert_almost_eq(stats.block.value_of(StatIds.DEF), 19.0, EPSILON, "盾 6 + 鎖甲 8 + 護腿 5")
	assert_eq(stats.weapon_class, "one_hand_sword")
	assert_true(stats.has_shield)
	assert_almost_eq(stats.shield_def, 6.0, EPSILON, "盾擊的盾 DEF 只算盾牌（M-51.2）")
	var greatsword: int = _store(account, _plain("eq_greatsword", 36.0))
	GearLoadout.equip(account, hero, greatsword, _catalog)
	GearLoadout.apply(stats, GearLoadout.worn_items(account, hero), _catalog, class_data)
	assert_eq(stats.weapon_class, "two_hand_sword", "武器類別跟著武器")
	assert_false(stats.has_shield, "盾牌被換下")
	assert_eq(stats.shield_def, 0.0, "沒有盾：盾 DEF 0")
	assert_almost_eq(stats.block.value_of(StatIds.EQUIPMENT_ATK), 36.0, EPSILON)
	assert_almost_eq(stats.block.value_of(StatIds.DEF), 13.0, EPSILON, "少了盾的 6")
	GearLoadout.apply(stats, [], _catalog, class_data)
	assert_eq(stats.weapon_class, "one_hand_sword", "沒有武器時用職業預設")
	assert_almost_eq(stats.block.value_of(StatIds.EQUIPMENT_ATK), 0.0, EPSILON, "全部移除")


## 完成條件：穿脫裝備後狀態頁的數值正確（CharacterSheet.derived 的 ATK、DEF 減傷、最大 HP、爆擊率）。
func test_status_values_follow_equipment() -> void:
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	hero["attributes"] = {"str": 10, "agi": 1, "vit": 1, "int": 1, "dex": 1, "luk": 1}
	var helm: Dictionary = _plain("eq_iron_helm", 6.0)
	helm[GearItem.KEY_QUALITY] = GearItem.QUALITY_EPIC
	var affixes: Array[Dictionary] = [
		{"id": "str", "stat": "str", "value": 4.0},
		{"id": "crit", "stat": "crit_bonus", "value": 0.03},
		{"id": "hp", "stat": "hp_flat", "value": 20.0},
	]
	helm[GearItem.KEY_AFFIXES] = affixes
	var uid: int = _store(account, helm)
	var before: Dictionary = _derived(hero, account)
	assert_eq(GearLoadout.equip(account, hero, uid, _catalog), GearLoadout.OK)
	var after: Dictionary = _derived(hero, account)
	assert_almost_eq(after["atk"] - before["atk"], 12.0, EPSILON, "STR +4 → ATK +12")
	assert_almost_eq(
		after["max_hp"] - before["max_hp"],
		20.0 * (1.0 + 0.02 * 1.0),
		EPSILON,
		"最大 HP +20（× VIT 的百分比）"
	)
	assert_almost_eq(after["crit_rate"] - before["crit_rate"], 0.03, EPSILON, "爆擊 +3%")
	var def_constant: float = float(GameData.get_balance_section("curves")["def"]["constant"])
	assert_almost_eq(
		after["def"], Formulas.def_percent(19.0 + 6.0, def_constant), EPSILON, "DEF 19 + 6"
	)
	GearLoadout.unequip(hero, "head")
	var removed: Dictionary = _derived(hero, account)
	for id: String in before:
		assert_almost_eq(removed[id], before[id], EPSILON, "卸下後回到原值：%s" % id)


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


## 沒有登入角色的遠征穿職業的初始裝備（取代暫用武器）；有角色時換成角色穿著的。
func test_battle_wears_starter_or_character_gear() -> void:
	var battle: Battle = _battle(SWORDSMAN)
	assert_almost_eq(battle.stats.block.value_of(StatIds.EQUIPMENT_ATK), 35.0, EPSILON, "初始闊劍")
	assert_almost_eq(battle.stats.block.value_of(StatIds.DEF), 19.0, EPSILON, "初始防具")
	assert_true(battle.stats.has_shield)
	var account: Dictionary = {}
	var hero: Dictionary = _granted(SWORDSMAN, account)
	var greatsword: int = _store(account, _plain("eq_greatsword", 44.0, 2))
	GearLoadout.equip(account, hero, greatsword, _catalog)
	Arena.apply_character(battle, hero, account)
	assert_almost_eq(battle.stats.block.value_of(StatIds.EQUIPMENT_ATK), 44.0, EPSILON, "角色的巨劍")
	assert_eq(battle.stats.weapon_class, "two_hand_sword", "普攻間隔與技能限制跟著武器")
	assert_false(battle.stats.has_shield, "沒有盾")
	assert_almost_eq(
		battle.basic_attack_base_interval(),
		float(GameData.get_balance_section("weapon_classes")["two_hand_sword"]["attack_interval"]),
		EPSILON,
		"雙手劍的普攻間隔"
	)
	var slam: SkillInstance = battle.learn_skill(GameData.skills["sw_shield_slam"])
	assert_false(slam.requirements_met(battle.stats), "盾擊需要盾牌")
	# 還沒拿過初始裝備的角色（例如情境直接指定 Session.character）在套用時補發。
	var fresh: Battle = _battle(MAGE)
	var empty_account: Dictionary = {}
	Arena.apply_character(fresh, _character(MAGE, "new"), empty_account)
	assert_almost_eq(fresh.stats.block.value_of(StatIds.EQUIPMENT_MATK), 35.0, EPSILON, "補發的法杖")
	assert_eq(GearLoadout.storage(empty_account).size(), 3, "補發進帳號檔")


## 詞綴的讀取端：移動速度、貫穿（技能與投射物普攻）、指定技能傷害。
func test_affix_consumers_in_battle() -> void:
	var battle: Battle = _battle(MAGE)
	var base_speed: float = battle.motor.move_speed
	var bolt: SkillInstance = battle.learn_skill(GameData.skills["mg_fire_bolt"])
	var multiplier: float = bolt.multiplier()
	var pierce: float = bolt.pierce_chance()
	var attack_pierce: float = battle.attack.pierce_chance()
	var source: String = GearItem.SOURCE_PREFIX + "99"
	for modifier: Modifier in [
		Modifier.flat(StatIds.MOVE_SPEED_BONUS, 0.05, source, Modifier.SourceKind.EQUIPMENT),
		Modifier.flat(StatIds.PIERCE_BONUS, 0.04, source, Modifier.SourceKind.EQUIPMENT),
		Modifier.flat(
			StatIds.skill_damage("mg_fire_bolt"), 0.15, source, Modifier.SourceKind.EQUIPMENT
		),
	]:
		battle.stats.block.add_modifier(modifier)
	battle.refresh_stats()
	# 移速加成過雙曲曲線 x / (1 + x / 2)（SX-25）：+5% → +4.878%。
	assert_almost_eq(
		battle.motor.move_speed, base_speed * (1.0 + 0.05 / 1.025), EPSILON, "移動速度 +5% 過曲線"
	)
	assert_almost_eq(bolt.pierce_chance(), pierce + 0.04, EPSILON, "技能的貫穿 +4%")
	assert_almost_eq(battle.attack.pierce_chance(), attack_pierce + 0.04, EPSILON, "魔力彈的貫穿 +4%")
	var base_multiplier: float = float(GameData.skills["mg_fire_bolt"]["base_multiplier"])
	assert_almost_eq(bolt.multiplier(), multiplier + base_multiplier * 0.15, EPSILON, "火矢傷害 +15%")
	var later: SkillInstance = battle.learn_skill(GameData.skills["mg_frost_bolt"])
	assert_almost_eq(
		later.pierce_chance(), Formulas.pierce_chance(0.04, later.pierce_cap), EPSILON, "之後學的技能也有"
	)
	assert_almost_eq(
		later.multiplier(),
		float(GameData.skills["mg_frost_bolt"]["base_multiplier"]),
		EPSILON,
		"別的技能沒有傷害加成"
	)
	battle.stats.block.remove_by_source_prefix(GearItem.SOURCE_PREFIX)
	battle.refresh_stats()
	assert_almost_eq(battle.motor.move_speed, base_speed, EPSILON, "移除後恢復")
	assert_almost_eq(bolt.multiplier(), multiplier, EPSILON)


## 礦坑的建議戰備值（M-34）：初始裝備遠低於建議值；第一張地圖掉得到的最高階、稀有品質（藍）+4 穿滿全身
## 就達到（範本角色「礦坑 T2 藍 +4」的前身）。
func test_second_map_recommended_gs_reachable() -> void:
	var maps: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var need: int = maps.recommended_gs(1)
	assert_gt(need, 0, "第二張地圖有建議戰備值")
	var top_tier: int = maps.gear_tiers(0).y
	for class_id: String in [SWORDSMAN, MAGE]:
		var account: Dictionary = {}
		var hero: Dictionary = _granted(class_id, account)
		var starter: float = GearLoadout.gear_score(account, hero, _catalog)
		assert_lt(starter, float(need), "%s：初始裝備 %.0f 不到建議值" % [class_id, starter])
		var rng: Rng = Rng.new(11)
		for slot_type: String in GearSlots.SLOT_TYPES:
			var bases: PackedStringArray = _catalog.bases_for(slot_type, class_id)
			if bases.is_empty():
				continue  # 魔法師沒有盾牌
			for k: int in GearSlots.equip_slots_for(slot_type).size():
				var item: Dictionary = _generator.generate(
					bases[0], top_tier, GearItem.QUALITY_RARE, class_id, rng
				)
				item[GearItem.KEY_REFINE] = 4
				var target: String = GearSlots.equip_slots_for(slot_type)[k]
				GearLoadout.equip(account, hero, _store(account, item), _catalog, {}, target)
		var score: int = floori(GearLoadout.gear_score(account, hero, _catalog) + EPSILON)
		gut.p(
			"%s：初始 %.0f → Tier %d 稀有 +4 穿滿 %d（建議 %d）" % [class_id, starter, top_tier, score, need]
		)
		assert_gte(score, need, "%s：Tier %d 稀有 +4 穿滿 %d" % [class_id, top_tier, score])
		assert_true(
			bool(maps.status(1, score, [], {})[MapCatalog.KEY_GS_OK]), "%s：達到建議值" % class_id
		)
