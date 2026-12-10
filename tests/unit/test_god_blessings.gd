extends "res://tests/fixtures/baseline_test.gd"
## 一般神祇（D-15、SX-15）：資料、每個詞條的精確數值、物理／魔法傷害只影響對應的技能、重複拿相加、
## 職業過濾、寶箱抽樣的比例、不佔道具欄、和轉化神祇並存、同一組同一位只出一張、重抽卡片（同一位神祇、
## 可能一樣）、放逐與專注、卡片與 HUD 的文字。用正式的職業、技能、道具、神祇資料。

const EPSILON: float = 1e-4
const SAMPLES: int = 10000
const REROLLS: int = 2000
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
## 02-naming.md 的六位（順序 = 六項素質）。
const BLESSING_IDS: PackedStringArray = [
	"god_modi", "god_hermod", "god_idunn", "god_mimir", "god_bragi", "god_norns"
]
## 12 個詞條會用到的數值 ID。
const AFFIX_STATS: PackedStringArray = [
	"str",
	"physical_damage_bonus",
	"agi",
	"haste",
	"vit",
	"hp_pct",
	"int",
	"magical_damage_bonus",
	"dex",
	"cast_speed",
	"luk",
	"crit_bonus",
]
const FILL_ITEMS: PackedStringArray = ["elx_crit", "bls_area", "dish_str", "elx_hp", "bls_wisdom"]

var _battle: Battle


func _setup(class_id: String = "swordsman") -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(47),
		GameData.skills
	)
	_battle.spawner.enabled = false
	_battle.affix_table = GameData.affixes
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods
	for id: String in DraftPrivileges.IDS:
		_battle.privileges.set_level(id, 99)


func _blessing_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for god_id: String in GameData.gods:
		if RunBlessings.is_blessing(GameData.gods[god_id]):
			result.append(GameData.gods[god_id])
	return result


## 一張一般神祇卡（指定品質，兩個詞條都照第 13 節線性取值；M-38 一張卡同時給兩個）。
func _full_card(god_id: String, quality: int) -> DraftCard:
	var card: DraftCard = DraftCard.blessing(god_id, _battle.blessings.has_god(god_id), 1.0)
	card.quality = quality
	for affix: Dictionary in RunBlessings.affixes_of(GameData.gods[god_id]):
		card.values.append(
			Formulas.quality_value(float(affix["min"]), float(affix["max"]), quality)
		)
	return card


## 只看一個詞條的卡：stat 照品質取值、另一個詞條是 0（逐項檢查每個詞條有讀它的地方）。
func _card(god_id: String, stat: String, quality: int) -> DraftCard:
	var card: DraftCard = _full_card(god_id, quality)
	var affixes: Array[Dictionary] = RunBlessings.affixes_of(GameData.gods[god_id])
	for k: int in affixes.size():
		if str(affixes[k]["stat"]) != stat:
			card.values[k] = 0.0
	return card


## 拿一張只看 stat 的卡，回傳 stat 加了多少。
func _take(god_id: String, stat: String, quality: int) -> float:
	var card: DraftCard = _card(god_id, stat, quality)
	_battle.apply_card(card)
	var affixes: Array[Dictionary] = RunBlessings.affixes_of(GameData.gods[god_id])
	for k: int in affixes.size():
		if str(affixes[k]["stat"]) == stat:
			return card.values[k]
	return 0.0


## 卡池裡的一般神祇（排序）。
func _offered_gods(context: DraftContext = null) -> PackedStringArray:
	var ids: PackedStringArray = []
	var source: DraftContext = context if context != null else _battle.draft_context()
	for card: DraftCard in DraftPool.blessing_candidates(source):
		if not ids.has(card.item_id):
			ids.append(card.item_id)
	ids.sort()
	return ids


func _block_values() -> Dictionary:
	var values: Dictionary = {}
	for stat: String in AFFIX_STATS:
		values[stat] = _battle.stats.block.value_of(StringName(stat))
	return values


# ---- 資料 ----


## 現行資料的一般神祇都完整：詞條一是它的素質、最小 < 最大、顯示方式、翻譯、名稱、不是轉化神祇。
func test_live_blessings_are_complete() -> void:
	use_live_data()
	var attributes: PackedStringArray = []
	for stat_id: StringName in StatIds.ATTRIBUTES:
		attributes.append(String(stat_id))
	for god: Dictionary in _blessing_data():
		var god_id: String = str(god["id"])
		var affixes: Array[Dictionary] = RunBlessings.affixes_of(god)
		assert_gt(affixes.size(), 0, "%s 有詞條" % god_id)
		assert_has(attributes, str(god.get("attribute", "")), "%s 對應一項素質" % god_id)
		for affix: Dictionary in affixes:
			var stat: String = str(affix["stat"])
			assert_lt(float(affix["min"]), float(affix["max"]), "%s／%s：最小 < 最大" % [god_id, stat])
			assert_has(
				["flat", "percent"], str(affix.get("display", "")), "%s／%s 的顯示方式" % [god_id, stat]
			)
			var key: String = "ITEM_STAT_%s" % stat.to_upper()
			assert_ne(TranslationServer.translate(key), key, "%s 有翻譯" % key)
		assert_ne(GodModifier.name_of(god_id), "GOD_%s_NAME" % god_id.to_upper(), "%s 有名稱" % god_id)
		assert_null(GodModifier.create(god), "%s 不是轉化神祇" % god_id)


## 設計的數值與順序（02-naming.md、03-formulas.md 第 14.2 節；在快照上檢查）。
func test_data_six_gods_two_affixes_each() -> void:
	var data: Array[Dictionary] = _blessing_data()
	var ids: PackedStringArray = []
	var attributes: PackedStringArray = []
	var stats: PackedStringArray = []
	for god: Dictionary in data:
		var god_id: String = str(god["id"])
		ids.append(god_id)
		var affixes: Array[Dictionary] = RunBlessings.affixes_of(god)
		assert_eq(affixes.size(), 2, "%s 有兩個詞條" % god_id)
		var attribute: String = str(god.get("attribute", ""))
		attributes.append(attribute)
		assert_eq(str(affixes[0]["stat"]), attribute, "%s 的詞條一是它的素質" % god_id)
		assert_eq(float(affixes[0]["min"]), 1.0, "%s：素質 +1" % god_id)
		assert_eq(float(affixes[0]["max"]), 5.0, "%s：素質 +5" % god_id)
		for affix: Dictionary in affixes:
			var stat: String = str(affix["stat"])
			stats.append(stat)
			assert_lt(float(affix["min"]), float(affix["max"]), "%s／%s：最小 < 最大" % [god_id, stat])
			assert_has(
				["flat", "percent"], str(affix.get("display", "")), "%s／%s 的顯示方式" % [god_id, stat]
			)
			var key: String = "ITEM_STAT_%s" % stat.to_upper()
			assert_ne(TranslationServer.translate(key), key, "%s 有翻譯" % key)
		assert_ne(GodModifier.name_of(god_id), "GOD_%s_NAME" % god_id.to_upper(), "%s 有名稱" % god_id)
		assert_null(GodModifier.create(god), "%s 不是轉化神祇" % god_id)
	assert_eq(ids, BLESSING_IDS, "六位一般神祇（02-naming.md 的 ID 與順序）")
	var expected: PackedStringArray = []
	for stat_id: StringName in StatIds.ATTRIBUTES:
		expected.append(String(stat_id))
	assert_eq(attributes, expected, "各對應一項素質")
	assert_eq(stats, AFFIX_STATS, "12 個詞條的數值")
	assert_eq(GameData.gods["god_modi"].get("classes"), ["swordsman"], "摩迪只給劍士")
	assert_eq(GameData.gods["god_mimir"].get("classes"), ["mage"], "密米爾只給魔法師")
	var gods_config: Dictionary = GameData.get_balance_section("gods")
	assert_eq(float(gods_config["chest_weight_total"]), 1.0, "神祇卡合計權重 1（= 一件道具）")
	assert_eq(int(gods_config["max_per_chest"]), 1, "每箱最多一張神祇卡")


## 03-formulas.md 第 14.2 節的數值範圍。
func test_data_value_ranges() -> void:
	var expected: Dictionary = {
		"physical_damage_bonus": [0.1, 0.2],
		"haste": [4.0, 10.0],
		"hp_pct": [0.06, 0.15],
		"magical_damage_bonus": [0.1, 0.2],
		"cast_speed": [6.0, 15.0],
		"crit_bonus": [0.01, 0.05],
	}
	var seen: int = 0
	for god: Dictionary in _blessing_data():
		var affix: Dictionary = RunBlessings.affixes_of(god)[1]
		var stat: String = str(affix["stat"])
		assert_true(expected.has(stat), "%s 的詞條二是 %s" % [god["id"], stat])
		var pair: Array = expected.get(stat, [0.0, 0.0])
		assert_almost_eq(float(affix["min"]), float(pair[0]), EPSILON, "%s 最小值" % stat)
		assert_almost_eq(float(affix["max"]), float(pair[1]), EPSILON, "%s 最大值" % stat)
		seen += 1
	assert_eq(seen, 6, "六位各一個")


# ---- 數值 ----


## 每個詞條以最低與最高品質：那一項數值剛好增加卡上的數值，其他 11 項不變。
func test_every_affix_adds_exactly_its_value() -> void:
	use_live_data()
	var checked: int = 0
	for god: Dictionary in _blessing_data():
		var god_id: String = str(god["id"])
		var class_id: String = "mage" if god_id == "god_mimir" else "swordsman"
		for affix: Dictionary in RunBlessings.affixes_of(god):
			var stat: String = str(affix["stat"])
			for quality: int in [0, 4]:
				_setup(class_id)
				var before: Dictionary = _block_values()
				var value: float = _take(god_id, stat, quality)
				var expected: float = float(affix["min"]) if quality == 0 else float(affix["max"])
				assert_almost_eq(
					value, expected, EPSILON, "%s／%s 品質 %d 的數值" % [god_id, stat, quality]
				)
				var after: Dictionary = _block_values()
				for other: String in AFFIX_STATS:
					var delta: float = float(after[other]) - float(before[other])
					assert_almost_eq(
						delta,
						value if other == stat else 0.0,
						EPSILON,
						"%s／%s 品質 %d：%s 的變化" % [god_id, stat, quality, other]
					)
				checked += 1
	assert_eq(checked, 24, "12 個詞條 × 2 個品質")


## M-38：一張卡同時給兩個詞條（同一個品質），其他數值不變。
func test_one_card_gives_both_affixes() -> void:
	use_live_data()
	for god: Dictionary in _blessing_data():
		var god_id: String = str(god["id"])
		var class_id: String = "mage" if god_id == "god_mimir" else "swordsman"
		for quality: int in [0, 4]:
			_setup(class_id)
			var before: Dictionary = _block_values()
			_battle.apply_card(_full_card(god_id, quality))
			var after: Dictionary = _block_values()
			var expected: Dictionary = {}
			for affix: Dictionary in RunBlessings.affixes_of(god):
				expected[str(affix["stat"])] = float(affix["min" if quality == 0 else "max"])
			for other: String in AFFIX_STATS:
				assert_almost_eq(
					float(after[other]) - float(before[other]),
					float(expected.get(other, 0.0)),
					EPSILON,
					"%s 品質 %d：%s 的變化" % [god_id, quality, other]
				)
			assert_eq(_battle.blessings.count_of(god_id), 1, "%s 算一張" % god_id)


## 每個詞條都有讀它的地方：角色的衍生數值照公式改變（素質詞條用最高品質 +5）。
func test_attribute_affixes_change_derived_stats() -> void:
	_setup("swordsman")
	var stats: CharacterStats = _battle.stats
	var atk: float = stats.atk()
	_take("god_modi", "str", 4)
	assert_almost_eq(stats.atk() - atk, 15.0, EPSILON, "STR +5：近戰 ATK +15")
	var haste: float = stats.haste()
	var evasion: float = stats.evasion_rate()
	_take("god_hermod", "agi", 4)
	assert_almost_eq(stats.haste() - haste, 5.0 * 0.67, EPSILON, "AGI +5：急速 +3.35")
	assert_almost_eq(stats.evasion_rate() - evasion, 0.01, EPSILON, "AGI +5：迴避 +1%")
	var class_data: Dictionary = GameData.get_class_data("swordsman")
	var vit: float = stats.attribute(StatIds.VIT)
	var hp: float = _battle.run.hp
	_take("god_idunn", "vit", 4)
	var expected_hp: float = (
		(float(class_data["base_hp"]) + float(class_data["hp_per_base_level"]))
		* (1.0 + 0.02 * (vit + 5.0))
	)
	assert_almost_eq(_battle.run.max_hp, expected_hp, 0.01, "VIT +5：最大 HP 照第 8 節")
	assert_almost_eq(_battle.run.hp - hp, expected_hp - hp, 0.01, "增加的最大 HP 同時補進目前 HP")
	var double_cast: float = stats.double_cast_rate()
	_take("god_bragi", "dex", 4)
	assert_almost_eq(stats.double_cast_rate() - double_cast, 0.005, EPSILON, "DEX +5：二重詠唱 +0.5%")
	var crit: float = stats.crit_rate()
	_take("god_norns", "luk", 4)
	assert_almost_eq(stats.crit_rate() - crit, 0.015, EPSILON, "LUK +5：爆擊率 +1.5%")
	_setup("mage")
	var matk: float = _battle.stats.matk()
	_take("god_mimir", "int", 4)
	assert_almost_eq(_battle.stats.matk() - matk, 15.0, EPSILON, "INT +5：MATK +15")


func test_second_affixes_change_derived_stats() -> void:
	_setup("swordsman")
	var stats: CharacterStats = _battle.stats
	var haste: float = stats.haste()
	_take("god_hermod", "haste", 0)
	assert_almost_eq(stats.haste() - haste, 4.0, EPSILON, "急速 +4")
	var bash: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_bash"))
	var cooldown: float = bash.cooldown(stats)
	_take("god_hermod", "haste", 4)
	assert_almost_eq(stats.haste() - haste, 14.0, EPSILON, "再 +10 = +14")
	assert_lt(bash.cooldown(stats), cooldown, "急速讓狂擊的冷卻變短")
	var class_data: Dictionary = GameData.get_class_data("swordsman")
	var vit: float = stats.attribute(StatIds.VIT)
	_take("god_idunn", "hp_pct", 4)
	var expected_hp: float = (
		(float(class_data["base_hp"]) + float(class_data["hp_per_base_level"]))
		* (1.0 + 0.02 * vit + 0.15)
	)
	assert_almost_eq(_battle.run.max_hp, expected_hp, 0.01, "最大 HP +15%（和 VIT 的百分比相加）")
	var cast_speed: float = stats.bonus(StatIds.CAST_SPEED)
	var burst: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_flame_burst"))
	var cast: float = burst.cast_time(stats)
	_take("god_bragi", "cast_speed", 4)
	assert_almost_eq(stats.bonus(StatIds.CAST_SPEED) - cast_speed, 15.0, EPSILON, "詠唱速度 +15")
	assert_almost_eq(burst.cast_time(stats), cast * 100.0 / 115.0, EPSILON, "烈焰爆斬的詠唱照第 6 節變短")
	var crit: float = stats.crit_rate()
	_take("god_norns", "crit_bonus", 4)
	assert_almost_eq(stats.crit_rate() - crit, 0.05, EPSILON, "爆擊率 +5%")


## 物理傷害只加在以 ATK（或 ATK + MATK）計算的，魔法傷害只加在以 MATK 計算的；和傷害靈藥相加。
func test_physical_and_magical_bonus_only_touch_their_scaling() -> void:
	_setup("swordsman")
	var physical: float = SkillTooltip.per_hit(_battle, CharacterStats.SCALING_ATK, 1.0)
	var magical: float = SkillTooltip.per_hit(_battle, CharacterStats.SCALING_MATK, 1.0)
	var hybrid: float = SkillTooltip.per_hit(_battle, CharacterStats.SCALING_HYBRID, 1.0)
	_take("god_modi", "physical_damage_bonus", 4)
	assert_almost_eq(
		SkillTooltip.per_hit(_battle, CharacterStats.SCALING_ATK, 1.0),
		physical * 1.2,
		0.001,
		"物理 +20%"
	)
	assert_almost_eq(
		SkillTooltip.per_hit(_battle, CharacterStats.SCALING_MATK, 1.0), magical, 0.001, "魔法傷害不變"
	)
	assert_almost_eq(
		SkillTooltip.per_hit(_battle, CharacterStats.SCALING_HYBRID, 1.0),
		hybrid * 1.2,
		0.001,
		"兩者相加的算物理"
	)
	assert_almost_eq(_battle.stats.damage_bonus(), 0.0, EPSILON, "通用的傷害加成不變")
	# 實際擲出來的傷害（沒爆擊的那一下）和 tooltip 一致。
	for n: int in 50:
		var rolled: float = _battle.calculator.roll(CharacterStats.SCALING_ATK, 1.0)
		if not _battle.calculator.last_crit:
			assert_almost_eq(rolled, physical * 1.2, 0.001, "DamageCalculator 也吃到物理 +20%")
			break
	# 和傷害靈藥相加（不是相乘）。
	_battle.add_item("elx_damage", 0.1, 0)
	assert_almost_eq(
		SkillTooltip.per_hit(_battle, CharacterStats.SCALING_ATK, 1.0),
		physical * 1.3,
		0.001,
		"20% + 10% = +30%"
	)
	_setup("mage")
	physical = SkillTooltip.per_hit(_battle, CharacterStats.SCALING_ATK, 1.0)
	magical = SkillTooltip.per_hit(_battle, CharacterStats.SCALING_MATK, 1.0)
	_take("god_mimir", "magical_damage_bonus", 0)
	assert_almost_eq(
		SkillTooltip.per_hit(_battle, CharacterStats.SCALING_MATK, 1.0),
		magical * 1.1,
		0.001,
		"魔法 +10%"
	)
	assert_almost_eq(
		SkillTooltip.per_hit(_battle, CharacterStats.SCALING_ATK, 1.0), physical, 0.001, "物理傷害不變"
	)
	for n: int in 50:
		var rolled: float = _battle.calculator.roll(CharacterStats.SCALING_MATK, 1.0)
		if not _battle.calculator.last_crit:
			assert_almost_eq(rolled, magical * 1.1, 0.001, "DamageCalculator 也吃到魔法 +10%")
			break


## 重複拿：數值相加、張數累計、每位神祇只有一個來源（不重複疊加修飾器）；另一個詞條各自累計。
func test_repeat_adds_up() -> void:
	_setup("swordsman")
	var blessings: RunBlessings = _battle.blessings
	var atk: float = _battle.stats.atk()
	_take("god_modi", "str", 1)
	var modifiers: int = _battle.stats.block.modifier_count()
	_take("god_modi", "str", 2)
	assert_almost_eq(blessings.total_of("god_modi", "str"), 5.0, EPSILON, "STR 2 + 3 = 5")
	assert_almost_eq(_battle.stats.atk() - atk, 15.0, EPSILON, "ATK +15")
	assert_eq(_battle.stats.block.modifier_count(), modifiers, "同一個詞條再拿不增加修飾器")
	_take("god_modi", "physical_damage_bonus", 0)
	assert_eq(blessings.count_of("god_modi"), 3, "拿了三張")
	assert_eq(blessings.order, PackedStringArray(["god_modi"]), "同一位只佔一格")
	assert_almost_eq(blessings.total_of("god_modi", "str"), 5.0, EPSILON, "另一個詞條不影響 STR 的合計")
	assert_almost_eq(
		blessings.total_of("god_modi", "physical_damage_bonus"), 0.1, EPSILON, "物理傷害 +10%"
	)
	# SX-07：一局只能一位神祇；換成另一位（變換神祇）時原本那一位整個拿掉。
	_take("god_norns", "luk", 0)
	assert_eq(_battle.blessings.order, PackedStringArray(["god_norns"]), "換成諾恩三女神")
	assert_almost_eq(_battle.stats.atk(), atk, EPSILON, "摩迪的 STR 移除")


# ---- 卡池 ----


func test_class_filter_and_weights() -> void:
	_setup("swordsman")
	assert_eq(
		_offered_gods(),
		PackedStringArray(["god_bragi", "god_hermod", "god_idunn", "god_modi", "god_norns"]),
		"劍士遇到 5 位（沒有密米爾）"
	)
	var weights: Dictionary = {}
	var cards: Array[DraftCard] = DraftPool.blessing_candidates(_battle.draft_context())
	assert_eq(cards.size(), 5, "每位一張（M-38）")
	for card: DraftCard in cards:
		assert_eq(card.kind, DraftCard.Kind.GOD_BLESSING, "一般神祇卡")
		assert_false(card.upgrade, "還沒拿過")
		weights[card.item_id] = float(weights.get(card.item_id, 0.0)) + card.weight
	# 合計 1 平均分給 8 位：5 位一般神祇 + 3 位雙效神祇（還沒學技能，沒有轉化神祇）。
	for god_id: String in weights:
		assert_almost_eq(float(weights[god_id]), 1.0 / 8.0, EPSILON, "%s 的權重 1／8" % god_id)
	_setup("mage")
	assert_eq(
		_offered_gods(),
		PackedStringArray(["god_bragi", "god_hermod", "god_idunn", "god_mimir", "god_norns"]),
		"魔法師遇到 5 位（沒有摩迪）"
	)
	# 轉化神祇的卡池不含一般神祇；一般神祇不能當成轉化神祇取得。
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		assert_false(BLESSING_IDS.has(card.item_id), "轉化神祇的候選沒有 %s" % card.item_id)
	assert_false(_battle.add_god("god_idunn"), "一般神祇不佔神祇的位置")
	assert_null(_battle.god, "沒有變成轉化神祇")


## 只抽一張時，每位一般神祇出現的比例 = 這位的權重 ÷ 卡池總權重；兩個詞條的數值都依品質取值。
func test_chest_sampling_matches_weights() -> void:
	_setup("swordsman")
	var context: DraftContext = _battle.draft_context()
	var total_weight: float = 0.0
	for card: DraftCard in DraftPool.chest_candidates(context, context.item_weight):
		total_weight += card.weight
	# 劍士：26 件道具 + 神祇卡合計 1（5 位一般神祇、3 位雙效神祇各 1／8）。
	assert_almost_eq(total_weight, 27.0, EPSILON, "卡池總權重")
	for card: DraftCard in DraftPool.blessing_candidates(context):
		assert_almost_eq(card.weight, 1.0 / 8.0, EPSILON, "每位一張（%s）" % card.item_id)
	var per_god: float = (1.0 / 8.0) / total_weight
	var rng: Rng = Rng.new(5)
	var gods: Dictionary = {}
	var qualities: Dictionary = {}
	for n: int in SAMPLES:
		var card: DraftCard = DraftPool.draw_items(context, rng, 1, context.item_weight)[0]
		if card.kind != DraftCard.Kind.GOD_BLESSING:
			continue
		gods[card.item_id] = int(gods.get(card.item_id, 0)) + 1
		qualities[card.quality] = int(qualities.get(card.quality, 0)) + 1
		var affixes: Array[Dictionary] = RunBlessings.affixes_of(GameData.gods[card.item_id])
		assert_eq(card.values.size(), affixes.size(), "兩個詞條都有數值（%s）" % card.item_id)
		for k: int in mini(affixes.size(), card.values.size()):
			assert_almost_eq(
				card.values[k],
				Formulas.quality_value(
					float(affixes[k]["min"]), float(affixes[k]["max"]), card.quality
				),
				EPSILON,
				"數值依品質線性取值（%s）" % card.item_id
			)
	assert_eq(gods.size(), 5, "五位都出現（%s）" % [gods])
	var all: int = 0
	for god_id: String in gods:
		var share: float = float(gods[god_id]) / SAMPLES
		all += int(gods[god_id])
		assert_almost_eq(share, per_god, 0.002, "%s 的比例 %.4f（期望 %.4f）" % [god_id, share, per_god])
	assert_almost_eq(float(all) / SAMPLES, 5.0 * per_god, 0.005, "一般神祇合計的比例")
	assert_gt(qualities.size(), 2, "品質會擲，不是固定的（%s）" % [qualities])


## 不佔道具欄；同一組三張裡同一位只出一張；拿到任何一位之後，沒有變換神祇特權就不再出現（SX-07）。
func test_independent_of_item_slots_but_one_god_only() -> void:
	_setup("swordsman")
	for item_id: String in FILL_ITEMS:
		if not _battle.inventory.is_full():
			_battle.add_item(item_id, float(GameData.run_items[item_id]["min"]), 0)
	assert_true(_battle.inventory.is_full(), "道具欄滿格")
	assert_eq(_offered_gods().size(), 5, "道具欄滿時仍出 5 位")
	var rng: Rng = Rng.new(11)
	var context: DraftContext = _battle.draft_context()
	var with_god: int = 0
	for n: int in REROLLS:
		var cards: Array[DraftCard] = DraftPool.draw_items(context, rng, 3, context.item_weight)
		var gods: int = DraftPool.god_card_count(cards)
		assert_true(gods <= 1, "每箱最多一張神祇卡（%d）" % gods)
		if gods > 0:
			with_god += 1
	# 道具欄滿：4 件已持有的道具 + 神祇卡合計 1，三張裡有神祇卡的機率 3／5。
	var ratio: float = float(with_god) / REROLLS
	assert_almost_eq(ratio, 0.6, 0.03, "滿欄時寶箱有神祇卡的比例（%.3f）" % ratio)
	_take("god_hermod", "agi", 2)
	assert_eq(_battle.inventory.count(), _battle.inventory.max_slots, "拿了一般神祇，道具欄不變")
	_battle.privileges.set_level(DraftPrivileges.SWAP_GOD, 0)
	assert_eq(_offered_gods(), PackedStringArray(["god_hermod"]), "沒有變換神祇時只出赫爾莫德")
	for card: DraftCard in DraftPool.blessing_candidates(_battle.draft_context()):
		assert_true(card.upgrade, "拿過的標成 +1")
	assert_true(DraftPool.god_candidates(_battle.draft_context()).is_empty(), "也不出轉化神祇")
	_battle.privileges.set_level(DraftPrivileges.SWAP_GOD, 1)
	assert_eq(_offered_gods().size(), 5, "有變換神祇時任何一位都會出")
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	assert_false(DraftPool.god_candidates(_battle.draft_context()).is_empty(), "轉化神祇也會出")


## 選卡流程：寶箱的一般神祇卡選了就生效、寶箱關閉。
func test_choosing_chest_card_applies() -> void:
	_setup("swordsman")
	_battle.chest_cards = [_card("god_modi", "str", 2)]
	assert_true(_battle.awaiting_draft(), "寶箱等待選卡")
	var atk: float = _battle.stats.atk()
	assert_true(_battle.choose_card(0), "選第一張")
	assert_false(_battle.awaiting_draft(), "寶箱關閉")
	assert_almost_eq(_battle.stats.atk() - atk, 9.0, EPSILON, "STR +3 = ATK +9")
	assert_eq(_battle.blessings.count_of("god_modi"), 1, "記下摩迪 1 張")


# ---- 抽選特權 ----


## 重抽卡片（S1.6-08 補充）：永遠是同一位神祇（一位只有一張卡），品質重擲。
func test_reroll_card_stays_on_same_god() -> void:
	_setup("swordsman")
	var context: DraftContext = _battle.draft_context()
	var shown: Array[DraftCard] = [
		_card("god_idunn", "vit", 0),
		DraftCard.item("elx_crit", false, 1.0),
		_card("god_norns", "luk", 0)
	]
	var rng: Rng = Rng.new(23)
	var qualities: Dictionary = {}
	for n: int in REROLLS:
		var card: DraftCard = DraftPool.replacement(context, rng, shown, 0, true, true)
		assert_eq(card.kind, DraftCard.Kind.GOD_BLESSING, "還是一般神祇卡")
		assert_eq(card.item_id, "god_idunn", "同一位神祇")
		assert_eq(card.values.size(), 2, "兩個詞條")
		qualities[card.quality] = true
	assert_gt(qualities.size(), 2, "品質重擲")
	# 道具卡的重抽：畫面上已經有神祇卡（每箱上限 1），只換成其他道具。
	for n: int in REROLLS:
		var card: DraftCard = DraftPool.replacement(context, rng, shown, 1, true, true)
		assert_false(DraftPool.is_god_card(card), "畫面上已有神祇卡時只換道具")
		assert_false(card.same_as(shown[1]), "不換成原本那件道具")
	# 畫面上沒有神祇卡時，道具卡可以換成神祇（五位一般神祇都會出現），但不換成畫面上的道具。
	var items: Array[DraftCard] = [
		DraftCard.item("elx_hp", false, 1.0),
		DraftCard.item("elx_crit", false, 1.0),
		DraftCard.item("elx_area", false, 1.0)
	]
	var other_gods: Dictionary = {}
	for n: int in REROLLS:
		var card: DraftCard = DraftPool.replacement(context, rng, items, 1, true, true)
		assert_false(card.same_as(items[0]) or card.same_as(items[2]), "不換成畫面上的道具")
		if card.kind == DraftCard.Kind.GOD_BLESSING:
			other_gods[card.item_id] = true
	assert_eq(other_gods.size(), 5, "可以換成一般神祇（%s）" % [other_gods.keys()])
	# 實際操作：扣一次、仍是同一位。
	_battle.chest_cards = shown
	var uses: int = _battle.privileges.uses(DraftPrivileges.REROLL_CARD)
	assert_true(DraftActions.can_reroll_card(_battle, 0), "一般神祇卡有次數就能重抽")
	assert_true(DraftActions.reroll_card(_battle, 0), "重抽")
	assert_eq(_battle.chest_cards[0].item_id, "god_idunn", "仍是伊登")
	assert_eq(_battle.privileges.uses(DraftPrivileges.REROLL_CARD), uses - 1, "扣一次")
	assert_true(_battle.chest_cards[1].same_as(shown[1]), "其他卡不變")


func test_reroll_all_banish_and_focus() -> void:
	_setup("swordsman")
	var shown: Array[DraftCard] = [
		_card("god_idunn", "vit", 0), _card("god_modi", "str", 0), _card("god_norns", "luk", 0)
	]
	# 重抽全部：畫面上的三位都不會再出現（不同詞條也不行）。
	var context: DraftContext = _battle.draft_context()
	var rng: Rng = Rng.new(3)
	for n: int in 500:
		for card: DraftCard in DraftPool.draw_items(context, rng, 3, context.item_weight, shown):
			assert_false(["god_idunn", "god_modi", "god_norns"].has(card.item_id), "重抽全部不出畫面上的神祇")
	# 專注：這位神祇的卡權重 × 3。
	_battle.chest_cards = shown
	assert_true(DraftActions.focus(_battle, 1), "專注摩迪")
	assert_true(
		DraftActions.is_focused(_battle, _card("god_modi", "physical_damage_bonus", 0)), "同一位的卡標 ×3"
	)
	# 每位 1／8（8 位）；摩迪 ×3。
	for card: DraftCard in DraftPool.blessing_candidates(_battle.draft_context()):
		assert_almost_eq(
			card.weight,
			(3.0 if card.item_id == "god_modi" else 1.0) / 8.0,
			EPSILON,
			"%s 的權重" % card.item_id
		)
	# 放逐：對象是這位神祇，之後不再出現；畫面上那張換成別的。
	assert_true(DraftActions.banish(_battle, 0), "放逐伊登")
	assert_eq(_battle.chest_cards.size(), 3, "換了一張，仍是三張")
	for card: DraftCard in _battle.chest_cards:
		assert_ne(card.item_id, "god_idunn", "畫面上沒有伊登")
	assert_false(_offered_gods().has("god_idunn"), "卡池不再出伊登")
	assert_eq(_offered_gods().size(), 4, "剩 4 位")
	rng = Rng.new(8)
	context = _battle.draft_context()
	for n: int in 500:
		for card: DraftCard in DraftPool.draw_items(context, rng, 3, context.item_weight):
			assert_ne(card.item_id, "god_idunn", "抽樣也不出現")


## 重抽全部的補位（DraftActions.reroll_all）：新抽的卡已有神祇卡時，不再用原本的神祇卡補（每箱最多一張）。
## 道具欄滿、畫面是「赫爾莫德 + 兩件已持有的道具」、第三件被放逐：卡池只剩一件道具 + 其他神祇，
## 新抽兩張（一件道具 + 一張神祇卡）後要補一張，只能補原本的道具。
func test_reroll_all_backfill_keeps_god_limit() -> void:
	_setup("swordsman")
	for item_id: String in FILL_ITEMS:
		if not _battle.inventory.is_full():
			_battle.add_item(item_id, float(GameData.run_items[item_id]["min"]), 0)
	var owned: PackedStringArray = _battle.inventory.order
	_battle.privileges.banished = PackedStringArray([owned[2]])
	for n: int in 50:
		_battle.privileges.set_level(DraftPrivileges.REROLL_ALL, 1)
		_battle.chest_cards = [
			_card("god_hermod", "agi", 0),
			DraftCard.item(owned[0], true, 1.0),
			DraftCard.item(owned[1], true, 1.0)
		]
		assert_true(DraftActions.reroll_all(_battle), "重抽全部")
		var gods: int = DraftPool.god_card_count(_battle.chest_cards)
		assert_true(gods <= 1, "重抽後最多一張神祇卡（%d）" % gods)
		assert_eq(_battle.chest_cards.size(), 3, "補滿三張")
	_battle.chest_cards = []


# ---- 文字 ----


func test_card_and_hud_texts() -> void:
	_setup("swordsman")
	var texts: Dictionary = LevelUpPanel.describe(_full_card("god_modi", 2), _battle)
	assert_eq(str(texts["kind"]), TranslationServer.translate("UI_CARD_KIND_GOD"), "類型「神祇」")
	assert_eq(str(texts["badge"]), TranslationServer.translate("UI_CARD_NEW"), "新！")
	assert_eq(str(texts["name"]), "摩迪（勇武）", "名稱")
	assert_eq(str(texts["subtitle"]), "司掌 STR", "副標")
	assert_eq(str(texts["body"]), "STR +3\n物理傷害 +15%", "兩個詞條同時給（M-38）")
	assert_eq(str(texts["quality"]), TranslationServer.translate("QUALITY_RARE"), "品質")
	assert_eq(
		LevelUpPanel.frame_color(_card("god_modi", "str", 2)),
		LevelUpPanel.QUALITY_COLORS[2],
		"外框依品質"
	)
	_battle.apply_card(_full_card("god_modi", 2))
	texts = LevelUpPanel.describe(_full_card("god_modi", 1), _battle)
	assert_eq(str(texts["badge"]), TranslationServer.translate("UI_CARD_UPGRADE_BADGE"), "拿過的寫 +1")
	assert_eq(str(texts["body"]), "STR +2（合計 +5）\n物理傷害 +12.5%（合計 +27.5%）", "每行附上合計")
	_battle.apply_card(_full_card("god_modi", 4))
	var blessings: RunBlessings = _battle.blessings
	assert_eq(BlessingBarHud.slot_text(blessings, "god_modi"), "摩迪\n×2", "圖示：名字與張數")
	assert_eq(
		BlessingBarHud.tooltip_lines(blessings, "god_modi"),
		PackedStringArray(["摩迪（勇武）", "STR +8", "物理傷害 +35%"]),
		"tooltip：每個詞條的合計"
	)
	texts = LevelUpPanel.describe(_full_card("god_idunn", 0), _battle)
	assert_eq(str(texts["badge"]), TranslationServer.translate("UI_GOD_SWAP_BADGE"), "換成另一位寫「變換」")
	assert_eq(str(texts["warning"]), "取代摩迪：2 張的效果移除", "寫出被取代的神祇")
	_take("god_idunn", "hp_pct", 0)
	assert_eq(
		BlessingBarHud.tooltip_lines(_battle.blessings, "god_idunn"),
		PackedStringArray(["伊登（青春女神）", "最大 HP +6%"]),
		"只列合計不是 0 的詞條"
	)
	assert_eq(DraftPrivileges.target_of(_card("god_idunn", "vit", 0)), "god_idunn", "特權的對象是神祇")
