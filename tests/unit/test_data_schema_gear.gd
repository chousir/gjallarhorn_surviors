extends GutTest
## 永久裝備的資料檔驗證（WP5.1；04-architecture.md 第 9 節）：data/equipment_bases.json、
## equipment_affixes.json、balance.json 的 gear、classes.json 的 starter_gear。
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


func test_equipment_affixes() -> void:
	var data: Dictionary = GameData.equipment_affixes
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
