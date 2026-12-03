extends "res://tests/fixtures/baseline_test.gd"
## 永久裝備的資料與生成（S1.9-01～04、SX-09～10；03-formulas.md 第 16、17 節）：
## 每種品質的詞綴結構（抽樣）、階級成長、詞綴的限定條件、傳說技能的職業、同種子重現、
## 戰備值、數值修正、初始裝備、名稱。
## 測的是舊詞綴的生成路徑（資料沒有 pools 時）：快照的 catalog 清掉 pools，改讀 legacy 的結構與詞綴。
## 附加能力（pools）的生成在 test_gear_lines.gd。

const SAMPLES: int = 300
const SEED: int = 51
const TOLERANCE: float = 0.0001
const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"

var _catalog: GearCatalog
var _generator: GearGenerator


func before_all() -> void:
	super()
	_catalog = GearCatalog.from_game_data()
	_catalog.pools = {}
	_generator = GearGenerator.new(_catalog)


func _affix_ids(item: Dictionary, group: String) -> Array[String]:
	var result: Array[String] = []
	for affix: Dictionary in GearItem.affixes(item):
		var id: String = str(affix.get(GearItem.KEY_ID, ""))
		if _group_of(id) == group:
			result.append(id)
	return result


func _group_of(affix_id: String) -> String:
	for affix: Dictionary in _catalog.affixes:
		if str(affix.get("id", "")) == affix_id:
			return str(affix.get("group", ""))
	return ""


func _affix(affix_id: String) -> Dictionary:
	for affix: Dictionary in _catalog.affixes:
		if str(affix.get("id", "")) == affix_id:
			return affix
	return {}


## 抽樣用的基底：每個部位、每個職業的每一個基底，輪流使用。
func _all_bases() -> Array[String]:
	var result: Array[String] = []
	for base_id: String in _catalog.bases:
		result.append(base_id)
	return result


# ---- 品質的詞綴結構（S1.9-04） ----


func test_quality_structure_by_sampling() -> void:
	var rng: Rng = Rng.new(SEED)
	var bases: Array[String] = _all_bases()
	for quality: int in 5:
		for i: int in SAMPLES:
			var base_id: String = bases[i % bases.size()]
			# 每輪基底換一次職業，兩職業都能穿的基底兩種職業都會抽到。
			var owner: String = SWORDSMAN if floori(float(i) / bases.size()) % 2 == 0 else MAGE
			var tier: int = 1 + i % _catalog.tier_count()
			var item: Dictionary = _generator.generate(base_id, tier, quality, owner, rng)
			_check_structure(item, quality, owner)


func _check_structure(item: Dictionary, quality: int, owner: String) -> void:
	var label: String = "品質 %d 的 %s" % [quality, GearItem.base_id(item)]
	var main: Array[String] = _affix_ids(item, GearCatalog.GROUP_MAIN)
	var offense: Array[String] = _affix_ids(item, GearCatalog.GROUP_OFFENSE)
	var defense: Array[String] = _affix_ids(item, GearCatalog.GROUP_DEFENSE)
	var expected: Array = [[0, 0, 0], [1, 0, 0], [1, 1, 0], [2, 1, 1], [2, 1, 1]][quality]
	assert_eq([main.size(), offense.size(), defense.size()], expected, "%s：主要素質、攻擊類、防禦類的數量" % label)
	assert_eq(
		GearItem.affixes(item).size(), expected[0] + expected[1] + expected[2], "%s：沒有多的詞綴" % label
	)
	if main.size() == 2:
		assert_ne(main[0], main[1], "%s：兩項主要素質不同" % label)
	var bonus: Dictionary = GearItem.legendary(item)
	assert_eq(not bonus.is_empty(), quality == GearItem.QUALITY_LEGENDARY, "%s：只有傳說有技能詞綴" % label)
	if not bonus.is_empty():
		var skill_id: String = str(bonus.get(GearItem.KEY_SKILL, ""))
		var wearer: String = _catalog.effective_class(GearItem.base_id(item), owner)
		assert_has(_catalog.legendary_skills(wearer), skill_id, "%s：傳說技能屬於 %s" % [label, wearer])
		var value: float = float(bonus.get(GearItem.KEY_VALUE, 0.0))
		assert_between(value, 0.1 - TOLERANCE, 0.2 + TOLERANCE, "%s：技能傷害 +10%%～20%%" % label)
	assert_eq(
		(item.get(GearItem.KEY_CARDS, []) as Array).size(),
		[0, 1, 1, 2, 2][quality],
		"%s：卡片插槽數" % label
	)
	for affix: Dictionary in GearItem.affixes(item):
		_check_affix_allowed(item, affix, owner, label)


## 詞綴的限定：職業、部位（貫穿只在防具與遠程武器）、武器類別；數值在範圍 × 階級成長之內。
func _check_affix_allowed(
	item: Dictionary, affix: Dictionary, owner: String, label: String
) -> void:
	var data: Dictionary = _affix(str(affix.get(GearItem.KEY_ID, "")))
	var base_id: String = GearItem.base_id(item)
	var wearer: String = _catalog.effective_class(base_id, owner)
	if data.has("classes"):
		assert_has(data["classes"], wearer, "%s：%s 限定的職業" % [label, data.get("id")])
	if data.has("slots"):
		assert_has(
			data["slots"], _catalog.slot_of(base_id), "%s：%s 限定的部位" % [label, data.get("id")]
		)
	if _catalog.slot_of(base_id) == GearSlots.WEAPON and data.has("weapon_classes"):
		assert_has(
			data["weapon_classes"],
			str(_catalog.base(base_id).get("weapon_class", "")),
			"%s：%s 限定的武器類別" % [label, data.get("id")]
		)
	assert_eq(
		str(affix.get(GearItem.KEY_STAT, "")), str(data.get("stat", "")), "%s：數值 ID 照資料" % label
	)
	var growth: float = 1.0 + 0.1 * float(GearItem.tier(item) - 1)
	var step: float = float(data.get("step", 0.0))
	var value: float = float(affix.get(GearItem.KEY_VALUE, 0.0))
	assert_between(
		value,
		float(data.get("min", 0.0)) * growth - step,
		float(data.get("max", 0.0)) * growth + step,
		"%s：%s 的數值在範圍內" % [label, data.get("id")]
	)


func test_pierce_only_on_armor_and_ranged_weapons() -> void:
	for base_id: String in _catalog.bases:
		var ids: Array[String] = []
		for affix: Dictionary in _catalog.affix_candidates(
			GearCatalog.GROUP_OFFENSE, base_id, SWORDSMAN
		):
			ids.append(str(affix.get("id", "")))
		var slot: String = _catalog.slot_of(base_id)
		var weapon_class: String = str(_catalog.base(base_id).get("weapon_class", ""))
		var expected: bool = (
			slot in ["head", "armor", "shield", "bottom", "boots"]
			or weapon_class in ["staff", "rune_book"]
		)
		assert_eq(ids.has("pierce"), expected, "%s 能不能出貫穿" % base_id)


func test_main_attributes_follow_class() -> void:
	var sword: PackedStringArray = _main_ids("eq_amulet", SWORDSMAN)
	var mage: PackedStringArray = _main_ids("eq_amulet", MAGE)
	assert_eq(sword, PackedStringArray(["str", "agi", "vit", "dex", "luk"]), "劍士的飾品不出 INT")
	assert_eq(mage, PackedStringArray(["agi", "vit", "int", "dex", "luk"]), "魔法師的飾品不出 STR")
	# 限定職業的基底一律照基底的職業，不管呼叫端給什麼。
	assert_eq(_main_ids("eq_oak_staff", SWORDSMAN), mage, "法杖照魔法師的詞綴池")


func _main_ids(base_id: String, owner: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for affix: Dictionary in _catalog.affix_candidates(GearCatalog.GROUP_MAIN, base_id, owner):
		result.append(str(affix.get("id", "")))
	return result


func test_legendary_skills_exclude_basic_attacks_and_buffs() -> void:
	var sword: PackedStringArray = _catalog.legendary_skills(SWORDSMAN)
	assert_false(sword.has("sw_basic"), "普攻不在傳說技能中")
	assert_false(sword.has("sw_endure"), "沒有傷害的霸體不在傳說技能中")
	assert_true(sword.has("sw_bash"), "狂擊在傳說技能中")
	for skill_id: String in sword:
		assert_true(skill_id.begins_with("sw_"), "劍士的傳說技能 %s" % skill_id)
	for skill_id: String in _catalog.legendary_skills(MAGE):
		assert_true(skill_id.begins_with("mg_"), "魔法師的傳說技能 %s" % skill_id)
	assert_false(_catalog.legendary_skills(MAGE).has("mg_basic"), "魔力彈不在傳說技能中")


# ---- 基礎數值與階級成長（S1.9-01～02、第 16 節） ----


func test_weapon_base_value_in_spec_range() -> void:
	var rng: Rng = Rng.new(SEED)
	for base_id: String in _catalog.bases_for(GearSlots.WEAPON):
		for i: int in 100:
			var item: Dictionary = _generator.generate(base_id, 1, 0, "", rng)
			assert_between(
				float(item[GearItem.KEY_VALUE]), 25.0, 45.0, "%s 的 Tier 1 在 25～45" % base_id
			)


func test_tier_growth_vectors() -> void:
	# 03-formulas.md 第 16 節的測試向量：Tier 1 為 40 → Tier 2 = 44、Tier 10 = 76。
	var growth: float = float(GameData.get_balance_section("gear").get("base_tier_growth", 0.0))
	assert_almost_eq(Formulas.tier_base_value(40.0, 2, growth), 44.0, TOLERANCE, "Tier 2")
	assert_almost_eq(Formulas.tier_base_value(40.0, 10, growth), 76.0, TOLERANCE, "Tier 10")
	assert_almost_eq(Formulas.affix_tier_value(5.0, 10, 0.1), 9.5, TOLERANCE, "詞綴 Tier 10")
	assert_almost_eq(Formulas.affix_tier_value(5.0, 1, 0.1), 5.0, TOLERANCE, "詞綴 Tier 1")


func test_generated_value_grows_with_tier() -> void:
	# 同一個種子 → 同一個 Tier 1 擲骰；不同階級只差階級成長。
	for tier: int in [1, 2, 5, 10]:
		var item: Dictionary = _generator.generate("eq_greatsword", tier, 0, "", Rng.new(SEED))
		var tier1: float = float(
			_generator.generate("eq_greatsword", 1, 0, "", Rng.new(SEED))[GearItem.KEY_VALUE]
		)
		assert_eq(
			float(item[GearItem.KEY_VALUE]),
			roundf(tier1 * (1.0 + 0.1 * float(tier - 1))),
			"Tier %d 的基礎數值" % tier
		)


func test_armor_def_scales_with_tier() -> void:
	var tier1: float = float(
		_generator.generate("eq_chain_mail", 1, 0, "", Rng.new(SEED))[GearItem.KEY_VALUE]
	)
	var tier10: float = float(
		_generator.generate("eq_chain_mail", 10, 0, "", Rng.new(SEED))[GearItem.KEY_VALUE]
	)
	assert_eq(tier10, roundf(tier1 * 1.9), "防具 DEF 同比例放大（S1.9-02）")


func test_tier_and_quality_are_clamped() -> void:
	var item: Dictionary = _generator.generate("eq_amulet", 99, 9, SWORDSMAN, Rng.new(SEED))
	assert_eq(GearItem.tier(item), _catalog.tier_count(), "階級夾在上限")
	assert_eq(GearItem.quality(item), GearItem.QUALITY_LEGENDARY, "品質夾在傳說")
	item = _generator.generate("eq_amulet", 0, -1, SWORDSMAN, Rng.new(SEED))
	assert_eq(GearItem.tier(item), 1, "階級至少 1")
	assert_eq(GearItem.quality(item), GearItem.QUALITY_COMMON, "品質至少普通")


func test_unknown_base_returns_empty() -> void:
	var item: Dictionary = _generator.generate("eq_missing", 1, 0, "", Rng.new(SEED))
	assert_true(item.is_empty(), "不存在的基底回傳空字典")
	assert_push_error("沒有這個裝備基底")


# ---- 可重現 ----


func test_same_seed_same_item() -> void:
	for quality: int in 5:
		var first: Dictionary = _generator.generate(
			"eq_arm_ring", 3, quality, MAGE, Rng.new(SEED + quality)
		)
		var second: Dictionary = _generator.generate(
			"eq_arm_ring", 3, quality, MAGE, Rng.new(SEED + quality)
		)
		assert_eq(first, second, "品質 %d：同一個種子得到同一件" % quality)


func test_instance_schema() -> void:
	var item: Dictionary = _generator.generate("eq_iron_helm", 2, 3, "", Rng.new(SEED))
	for key: String in [
		GearItem.KEY_UID,
		GearItem.KEY_BASE,
		GearItem.KEY_TIER,
		GearItem.KEY_QUALITY,
		GearItem.KEY_VALUE,
		GearItem.KEY_REFINE,
		GearItem.KEY_AFFIXES,
		GearItem.KEY_LEGENDARY,
		GearItem.KEY_CARDS,
		GearItem.KEY_STARTER,
		GearItem.KEY_NEW
	]:
		assert_true(item.has(key), "實例有欄位 %s" % key)
	assert_eq(int(item[GearItem.KEY_UID]), 0, "生成器不發 uid")
	assert_eq(GearItem.refine(item), 0, "新裝備沒有精煉")
	assert_true(bool(item[GearItem.KEY_NEW]), "新裝備標記為新取得")
	assert_false(GearItem.is_starter(item), "掉落的裝備不是初始裝備")
	# 存檔是 JSON：存讀一輪後內容不變（數字可能變成浮點數，比較時用 GearItem 的取值函式）。
	var restored: Variant = JSON.parse_string(JSON.stringify(item))
	assert_true(restored is Dictionary, "可以存成 JSON")
	assert_eq(GearItem.tier(restored), 2, "存讀後階級不變")
	assert_eq(GearItem.affixes(restored).size(), GearItem.affixes(item).size(), "存讀後詞綴不變")
