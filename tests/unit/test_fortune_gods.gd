extends "res://tests/fixtures/baseline_test.gd"
## 雙效神祇（SX-30）：一張卡兩個詞條同時生效、重複取得相加、和一般神祇與轉化神祇共用一個位置、
## 卡池的品質與數值、寶箱抽樣（現行資料的權重）、卡片與神祇列的文字。
## 寶箱的權重：三類神祇合計 gods.chest_weight_total，平均分給這一刻可出的神祇（SX-07）。

const EPSILON: float = 1e-6
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const FORTUNE_IDS: PackedStringArray = ["god_njord", "god_freyr", "god_fulla"]

var _battle: Battle


func _setup(class_id: String = "swordsman") -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(31),
		GameData.skills
	)
	_battle.spawner.enabled = false
	_battle.affix_table = GameData.affixes
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods


## 一張雙效神祇卡（指定品質，數值照第 13 節線性取值）。
func _card(god_id: String, quality: int) -> DraftCard:
	var card: DraftCard = DraftCard.fortune(god_id, _battle.blessings.has_god(god_id), 1.0)
	card.quality = quality
	for affix: Dictionary in RunBlessings.affixes_of(GameData.gods[god_id]):
		card.values.append(
			Formulas.quality_value(float(affix["min"]), float(affix["max"]), quality)
		)
	return card


func _context() -> DraftContext:
	return _battle.draft_context()


func _stat(id: String) -> float:
	return _battle.stats.bonus(StringName(id))


func test_card_gives_both_affixes() -> void:
	_setup()
	var before: Array[float] = [_stat("discovery"), _stat("silver_gain")]
	var card: DraftCard = _card("god_njord", 2)
	assert_almost_eq(card.values[0], 0.15, EPSILON, "稀有的發現率 = 10% + 10% × 2/4")
	assert_almost_eq(card.values[1], 0.2, EPSILON, "稀有的碎銀 = 10% + 20% × 2/4")
	_battle.apply_card(card)
	assert_almost_eq(_stat("discovery") - before[0], 0.15, EPSILON, "發現率 +15%")
	assert_almost_eq(_stat("silver_gain") - before[1], 0.2, EPSILON, "碎銀 +20%")
	assert_eq(_battle.blessings.count_of("god_njord"), 1, "一張")
	assert_eq(GodSlot.held(_battle), "god_njord", "佔住神祇的位置")
	assert_eq(_battle.inventory.order.size(), 0, "不佔道具欄")


func test_cards_accumulate() -> void:
	_setup()
	var base: float = _stat("xp_gain")
	_battle.apply_card(_card("god_freyr", 0))
	_battle.apply_card(_card("god_freyr", 4))
	assert_eq(_battle.blessings.count_of("god_freyr"), 2, "兩張")
	assert_almost_eq(_battle.blessings.total_of("god_freyr", "xp_gain"), 0.3, EPSILON, "10% + 20%")
	assert_almost_eq(
		_battle.blessings.total_of("god_freyr", "silver_gain"), 0.4, EPSILON, "10% + 30%"
	)
	assert_almost_eq(_stat("xp_gain") - base, 0.3, EPSILON, "經驗加成相加")
	var lines: PackedStringArray = BlessingBarHud.tooltip_lines(_battle.blessings, "god_freyr")
	assert_eq(lines.size(), 3, "神祇列的 tooltip：全名 + 兩個詞條（%s）" % "／".join(lines))
	assert_eq(BlessingBarHud.slot_text(_battle.blessings, "god_freyr"), "弗雷\n×2", "格子寫 ×2")


## SX-07：拿了雙效神祇後只出同一位；變換神祇特權換成一般神祇時，雙效神祇的數值全部移除。
func test_shares_the_god_slot() -> void:
	_setup()
	_battle.apply_card(_card("god_fulla", 3))
	var context: DraftContext = _context()
	assert_eq(DraftPool.god_candidates(context).size(), 0, "不出轉化神祇")
	assert_eq(DraftPool.blessing_candidates(context).size(), 0, "不出一般神祇")
	var fortune: Array[DraftCard] = DraftPool.fortune_candidates(context)
	assert_eq(fortune.size(), 1, "只出芙拉")
	assert_eq(fortune[0].item_id, "god_fulla", "芙拉")
	assert_true(fortune[0].upgrade, "已經拿過")
	_battle.privileges.set_level(DraftPrivileges.SWAP_GOD, 99)
	context = _context()
	assert_eq(DraftPool.fortune_candidates(context).size(), 3, "有變換神祇特權時三位都出")
	assert_gt(DraftPool.blessing_candidates(context).size(), 0, "一般神祇也出")
	var base_discovery: float = (
		_stat("discovery") - _battle.blessings.total_of("god_fulla", "discovery")
	)
	var affix: Dictionary = RunBlessings.affix_of(GameData.gods["god_modi"], "str")
	var swap: DraftCard = DraftCard.blessing("god_modi", "str", false, 1.0)
	swap.quality = 0
	swap.value = float(affix["min"])
	_battle.apply_card(swap)
	assert_false(_battle.blessings.has_god("god_fulla"), "芙拉被換掉")
	assert_almost_eq(_stat("discovery"), base_discovery, EPSILON, "芙拉的發現率移除")
	assert_eq(GodSlot.held(_battle), "god_modi", "換成摩迪")


## 神祇卡合計權重 0：寶箱不出任何神祇卡（三類的候選都是空的）。
func test_zero_total_never_draws_gods() -> void:
	_setup()
	var context: DraftContext = _battle.draft_context()
	assert_eq(context.god_chest_total, 1.0, "資料的合計權重 1")
	context.god_chest_total = 0.0
	assert_true(DraftPool.fortune_candidates(context).is_empty(), "沒有雙效神祇")
	assert_true(DraftPool.blessing_candidates(context).is_empty(), "沒有一般神祇")
	assert_true(DraftPool.god_candidates(context).is_empty(), "沒有轉化神祇")
	var rng: Rng = Rng.new(7)
	for n: int in 500:
		for card: DraftCard in DraftPool.draw_items(context, rng, 3):
			assert_false(DraftPool.is_god_card(card), "寶箱不出神祇卡")


## 卡池：每位一張，權重 = 合計 1 ÷ 可出的神祇位數；擲品質後兩個數值都依同一個品質取值；放逐與專注。
func test_pool_rules() -> void:
	_setup()
	var context: DraftContext = _context()
	var ids: PackedStringArray = []
	# 劍士還沒學技能：維達（普攻）+ 5 位一般神祇 + 3 位雙效神祇 = 9 位。
	for card: DraftCard in DraftPool.fortune_candidates(context):
		ids.append(card.item_id)
		assert_almost_eq(card.weight, 1.0 / 9.0, EPSILON, "權重 1／9")
	assert_eq(ids, FORTUNE_IDS, "三位各一張")
	context.banished = PackedStringArray(["god_njord"])
	context.focused = PackedStringArray(["god_freyr"])
	var cards: Array[DraftCard] = DraftPool.fortune_candidates(context)
	assert_eq(cards.size(), 2, "放逐的不出")
	assert_almost_eq(cards[0].weight, DraftPool.FOCUS_MULTIPLIER / 8.0, EPSILON, "放逐後剩 8 位，專注 ×3")
	var rng: Rng = Rng.new(5)
	for n: int in 200:
		var card: DraftCard = DraftCard.fortune("god_njord", false, 1.0)
		DraftPool.finish(context, rng, card)
		assert_eq(card.values.size(), 2, "兩個數值")
		var expected: Array[float] = _card("god_njord", card.quality).values
		assert_almost_eq(card.values[0], expected[0], EPSILON, "發現率依品質 %d" % card.quality)
		assert_almost_eq(card.values[1], expected[1], EPSILON, "碎銀依品質 %d" % card.quality)


func test_card_text() -> void:
	_setup()
	var card: DraftCard = _card("god_njord", 2)
	var texts: Dictionary = LevelUpPanel.describe(card, _battle)
	assert_eq(str(texts["subtitle"]), tr("UI_GOD_FORTUNE"), "副標寫雙效神祇")
	assert_eq(str(texts["body"]), "發現率 +15%\n碎銀獲取 +20%", "兩行效果")
	assert_eq(str(texts["badge"]), tr("UI_CARD_NEW"), "新！")
	_battle.apply_card(card)
	var again: DraftCard = _card("god_njord", 4)
	texts = LevelUpPanel.describe(again, _battle)
	assert_eq(str(texts["body"]), "發現率 +20%（合計 +35%）\n碎銀獲取 +30%（合計 +50%）", "拿過時附上合計")
	assert_eq(str(texts["badge"]), tr("UI_CARD_UPGRADE_BADGE"), "+1")


## 現行資料：寶箱抽得到三位雙效神祇，每張都有兩個數值。
func test_live_chest_draws_fortune_gods() -> void:
	use_live_data()
	_setup()
	var context: DraftContext = _battle.draft_context()
	assert_almost_eq(context.god_chest_total, 1.0, EPSILON, "現行資料的神祇卡合計權重 1")
	var seen: Dictionary = {}
	var rng: Rng = Rng.new(11)
	for n: int in 1000:
		for card: DraftCard in DraftPool.draw_items(context, rng, 3):
			if card.kind == DraftCard.Kind.GOD_FORTUNE:
				seen[card.item_id] = true
				assert_eq(card.values.size(), 2, "%s 有兩個數值" % card.item_id)
	assert_eq(seen.size(), 3, "三位都抽得到（%s）" % str(seen.keys()))
