extends GutTest
## 永久裝備實例（S1.9-04、SX-09；03-formulas.md 第 16、17 節）：戰備值的測試向量、
## 數值修正、初始裝備、名稱、裝備欄。生成器的抽樣測試在 test_gear.gd。

const SEED: int = 51
const TOLERANCE: float = 0.0001
const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"

var _catalog: GearCatalog
var _generator: GearGenerator


func before_all() -> void:
	_catalog = GearCatalog.from_game_data()
	_generator = GearGenerator.new(_catalog)


# ---- 戰備值（第 16 節） ----


func test_item_gear_score_vectors() -> void:
	# 單件戰備值 = (10 × 階級 + 2 × 精煉) × 品質係數 × 欄位倍率（SX-48：精煉項也乘品質）。
	assert_almost_eq(Formulas.item_gear_score(1, 1.0, 0, 10.0, 2.0, 1.0), 10.0, TOLERANCE, "T1 普通")
	assert_almost_eq(
		Formulas.item_gear_score(2, 1.5, 3, 10.0, 2.0, 1.0), 39.0, TOLERANCE, "T2 稀有 +3"
	)
	assert_almost_eq(
		Formulas.item_gear_score(10, 2.5, 10, 10.0, 2.0, 1.0), 300.0, TOLERANCE, "T10 傳說 +10"
	)
	assert_almost_eq(Formulas.item_gear_score(1, 1.25, 0, 10.0, 2.0, 1.0), 12.5, TOLERANCE, "T1 優良")
	assert_almost_eq(
		Formulas.item_gear_score(1, 1.0, 0, 10.0, 2.0, 2.0), 20.0, TOLERANCE, "雙手 T1 普通"
	)
	assert_almost_eq(
		Formulas.item_gear_score(2, 2.0, 4, 10.0, 2.0, 2.0), 112.0, TOLERANCE, "雙手 T2 史詩 +4"
	)


func test_gear_score_from_catalog() -> void:
	var sword: Dictionary = _generator.generate("eq_broadsword", 2, 2, "", Rng.new(SEED))
	sword[GearItem.KEY_REFINE] = 3
	assert_almost_eq(GearItem.gear_score(sword, _catalog), 39.0, TOLERANCE, "單手劍 T2 稀有 +3")
	var staff: Dictionary = _generator.generate("eq_oak_staff", 1, 0, "", Rng.new(SEED))
	assert_almost_eq(GearItem.gear_score(staff, _catalog), 10.0, TOLERANCE, "法杖可以持盾（M-03），不 ×2")
	var ring: Dictionary = _generator.generate("eq_arm_ring", 1, 1, MAGE, Rng.new(SEED))
	assert_almost_eq(
		GearItem.total_gear_score([sword, staff, ring], _catalog), 61.5, TOLERANCE, "全身相加"
	)


## 插卡加戰備值（SX-48）：一般怪卡 5、頭目卡 15、災主卡 30，不乘雙手劍的 ×2；賣價不算卡片。
func test_card_gear_score() -> void:
	var greatsword: Dictionary = _generator.generate("eq_greatsword", 1, 4, "", Rng.new(SEED))
	assert_eq(CardSockets.slots(greatsword).size(), 3, "橘裝 3 槽（M-30）")
	var bare: float = GearItem.gear_score(greatsword, _catalog)
	assert_almost_eq(bare, 50.0, TOLERANCE, "雙手 T1 傳說：10 × 2.5 × 2")
	greatsword[GearItem.KEY_CARDS] = ["card_mob_raven", "card_mini_pyre_ravager", "card_boss_esk"]
	assert_almost_eq(GearItem.card_gear_score(greatsword, _catalog), 50.0, TOLERANCE, "5 + 15 + 30")
	assert_almost_eq(GearItem.gear_score(greatsword, _catalog), 100.0, TOLERANCE, "50 + 50，卡片不 ×2")
	assert_almost_eq(GearItem.gear_score(greatsword, _catalog, false), 50.0, TOLERANCE, "不算卡片")
	greatsword[GearItem.KEY_CARDS] = ["card_mob_nothing", "", ""]
	assert_almost_eq(GearItem.gear_score(greatsword, _catalog), 50.0, TOLERANCE, "不認得的卡 0")


## 初始裝備的 GS 遠低於礦坑的建議值（M-34）；灰燼邊疆的掉落（Tier 1～2）T2 稀有 +4 一整套就達到。
func test_starter_gear_score_below_second_map() -> void:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var threshold: int = catalog.recommended_gs(catalog.index_of("map_nidavellir_deeps"))
	# 劍士 4 件（闊劍、鳶盾、鎖甲、護腿）、魔法師 3 件（法杖不再 ×2，M-03），每件 T1 普通 10。
	var expected: Dictionary[String, float] = {"swordsman": 40.0, "mage": 30.0}
	for class_data: Dictionary in GameData.classes:
		var starter: Array[Dictionary] = _generator.starter_gear(class_data)
		var score: float = GearItem.total_gear_score(starter, _catalog)
		var class_id: String = str(class_data.get("id"))
		assert_almost_eq(score, expected[class_id], TOLERANCE, "%s 的初始裝備 GS" % class_id)
		assert_lt(score, float(threshold), "初始裝備不到礦坑的建議值")
	# 7 件（盾牌欄由雙手劍補）Tier 2 稀有 +4 = 8 × (20 + 8) × 1.5 = 336 ≥ 260。
	var full: Array[Dictionary] = []
	for base_id: String in [
		"eq_greatsword",
		"eq_iron_helm",
		"eq_chain_mail",
		"eq_chain_greaves",
		"eq_iron_boots",
		"eq_amulet",
		"eq_arm_ring"
	]:
		var item: Dictionary = _generator.generate(
			base_id, 2, GearItem.QUALITY_RARE, SWORDSMAN, Rng.new(SEED)
		)
		item[GearItem.KEY_REFINE] = 4
		full.append(item)
	assert_almost_eq(GearItem.total_gear_score(full, _catalog), 336.0, TOLERANCE, "T2 稀有 +4 一整套")
	assert_gte(GearItem.total_gear_score(full, _catalog), float(threshold), "達到礦坑的建議值")


# ---- 數值修正與名稱 ----


func test_modifiers_sum_base_and_affixes() -> void:
	var item: Dictionary = (
		GearItem
		. make(
			"eq_broadsword",
			1,
			GearItem.QUALITY_LEGENDARY,
			30.0,
			[
				{"id": "str", "stat": "str", "value": 3.0},
				{"id": "dex", "stat": "dex", "value": 2.0},
				{"id": "crit", "stat": "crit_bonus", "value": 0.03},
				{"id": "hp", "stat": "hp_flat", "value": 12.0},
			],
			{"skill": "sw_bash", "value": 0.15},
			2,
			false
		)
	)
	item[GearItem.KEY_UID] = 7
	item[GearItem.KEY_REFINE] = 2
	var block: StatBlock = StatBlock.new()
	for modifier: Modifier in GearItem.modifiers(item, _catalog):
		assert_eq(modifier.source_id, "gear:7", "來源 ID")
		assert_eq(modifier.source_kind, Modifier.SourceKind.EQUIPMENT, "來源種類是裝備")
		block.add_modifier(modifier)
	assert_almost_eq(
		block.value_of(StatIds.EQUIPMENT_ATK),
		33.0 * GearItem.quality_power(item, _catalog),
		TOLERANCE,
		"ATK 30 精煉 +2 = ×1.1，再乘傳說武器的品質倍率"
	)
	assert_almost_eq(block.value_of(StatIds.STR), 3.0, TOLERANCE, "STR")
	assert_almost_eq(block.value_of(StatIds.CRIT_BONUS), 0.03, TOLERANCE, "爆擊")
	assert_almost_eq(block.value_of(StatIds.skill_damage("sw_bash")), 0.15, TOLERANCE, "狂擊傷害")
	block.remove_by_source("gear:7")
	assert_almost_eq(block.value_of(StatIds.STR), 0.0, TOLERANCE, "卸下後移除")


func test_starter_gear() -> void:
	var sword_class: Dictionary = GameData.get_class_data(SWORDSMAN)
	var starter: Array[Dictionary] = _generator.starter_gear(sword_class)
	var slots: PackedStringArray = []
	for item: Dictionary in starter:
		assert_true(GearItem.is_starter(item), "%s 是初始裝備" % GearItem.base_id(item))
		assert_false(bool(item[GearItem.KEY_NEW]), "初始裝備不標記為新取得")
		assert_eq(GearItem.tier(item), 1, "Tier 1")
		assert_eq(GearItem.quality(item), GearItem.QUALITY_COMMON, "普通")
		assert_true(GearItem.affixes(item).is_empty(), "沒有詞綴")
		assert_true(_catalog.is_wearable(GearItem.base_id(item), SWORDSMAN), "劍士穿得了")
		slots.append(_catalog.slot_of(GearItem.base_id(item)))
	assert_eq(slots, PackedStringArray(["weapon", "shield", "armor", "bottom"]), "劍士：武器、盾牌、上衣、下衣")
	# 初始武器的數值是 35（和加入裝備之前的暫用武器相同，普攻的平衡不變）。
	assert_eq(float(starter[0][GearItem.KEY_VALUE]), 35.0, "初始武器 35 ATK")
	var mage: Array[Dictionary] = _generator.starter_gear(GameData.get_class_data(MAGE))
	assert_eq(GearItem.base_id(mage[0]), "eq_oak_staff", "魔法師的初始武器是法杖")
	assert_eq(
		GearItem.stat_values(mage[0], _catalog).get(StatIds.EQUIPMENT_MATK, 0.0),
		35.0,
		"初始法杖 35 MATK（等於原本的暫用武器）"
	)


func test_name_keys() -> void:
	var common: Dictionary = GearItem.make("eq_broadsword", 1, 0, 30.0, [], {}, 0, false)
	assert_eq(GearItem.name_keys(common), PackedStringArray(["", "GEAR_EQ_BROADSWORD"]), "普通沒有前綴")
	assert_eq(GearItem.display_name(common), "鍛鋼闊劍", "普通的名稱")
	var affixed: Array[Dictionary] = [{"id": "str", "stat": "str", "value": 3.0}]
	var uncommon: Dictionary = GearItem.make("eq_broadsword", 1, 1, 30.0, affixed, {}, 1, false)
	assert_eq(GearItem.display_name(uncommon), "力量之・鍛鋼闊劍", "02-naming.md 的例子")
	var legendary: Dictionary = GearItem.make(
		"eq_broadsword", 1, 4, 30.0, affixed, {"skill": "sw_bash", "value": 0.1}, 2, false
	)
	assert_eq(GearItem.display_name(legendary), "狂擊之・鍛鋼闊劍", "傳說用技能名當前綴")


func test_every_base_and_affix_has_text() -> void:
	for base_id: String in _catalog.bases:
		var key: String = GearItem.base_name_key(base_id)
		assert_ne(TranslationServer.translate(key), key, "%s 有名稱" % base_id)
	for affix: Dictionary in _catalog.affixes:
		var affix_id: String = str(affix.get("id", ""))
		var text_key: String = GearItem.affix_text_key(affix_id)
		assert_ne(TranslationServer.translate(text_key), text_key, "%s 有說明" % affix_id)
		if str(affix.get("group", "")) == GearCatalog.GROUP_MAIN:
			var prefix_key: String = GearItem.affix_prefix_key(affix_id)
			assert_ne(TranslationServer.translate(prefix_key), prefix_key, "%s 有前綴" % affix_id)
	for slot_type: String in GearSlots.SLOT_TYPES:
		var slot_key: String = "GEAR_SLOT_" + slot_type.to_upper()
		assert_ne(TranslationServer.translate(slot_key), slot_key, "部位 %s 有名稱" % slot_type)


func test_equip_slots() -> void:
	assert_eq(GearSlots.EQUIP_SLOTS.size(), 8, "8 個裝備欄（SX-09）")
	assert_eq(GearSlots.type_of("accessory_2"), GearSlots.ACCESSORY, "飾品第二欄")
	assert_eq(GearSlots.type_of("shield"), GearSlots.SHIELD, "盾牌欄")
	assert_eq(GearSlots.type_of("cape"), "", "不認得的欄位")
	assert_eq(GearSlots.equip_slots_for(GearSlots.ACCESSORY).size(), 2, "飾品兩欄")
	for slot_type: String in GearSlots.SLOT_TYPES:
		assert_false(_catalog.bases_for(slot_type).is_empty(), "部位 %s 有基底" % slot_type)
	# 盾牌兩職業都能裝（M-03）；魔法師的法杖不佔用盾牌欄，雙手劍才佔用。
	assert_false(_catalog.bases_for(GearSlots.SHIELD, MAGE).is_empty(), "魔法師有盾牌可穿")
	for base_id: String in _catalog.bases_for(GearSlots.WEAPON, MAGE):
		assert_false(_catalog.blocks_shield(base_id), "%s 可以配盾" % base_id)
	assert_false(_catalog.blocks_shield("eq_broadsword"), "單手劍可以配盾")
	assert_true(_catalog.blocks_shield("eq_greatsword"), "雙手劍佔用盾牌欄")


## 舊詞綴的裝備（tests/fixtures/legacy_gear，附加能力之前的程式生成）用現行資料算：數值與戰備值和當時相同。
func test_legacy_fixture_items() -> void:
	var fixture: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/legacy_gear/legacy_save.json")
	)
	var items: Array = fixture["account"]["gear_storage"]
	var expected: Array = fixture["expected"]["items"]
	assert_eq(items.size(), expected.size(), "夾具的裝備與預期一樣多")
	for i: int in items.size():
		var item: Dictionary = items[i]
		var want: Dictionary = expected[i]
		var values: Dictionary[StringName, float] = GearItem.stat_values(item, _catalog)
		for key: String in want["stat_values"]:
			assert_almost_eq(
				values.get(StringName(key), INF),
				float(want["stat_values"][key]),
				TOLERANCE,
				"第 %d 件的 %s" % [i + 1, key]
			)
		assert_almost_eq(
			GearItem.gear_score(item, _catalog),
			float(want["gear_score"]),
			TOLERANCE,
			"第 %d 件的戰備值" % [i + 1]
		)
