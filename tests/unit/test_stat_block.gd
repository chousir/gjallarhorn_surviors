extends GutTest
## core/stats/stat_block.gd 與 modifier.gd：最終值 = (Σ FLAT) × (1 + Σ ADD_PCT) × Π MULT、來源移除、快取、
## 依來源列出貢獻（04-architecture.md 第 6 節）。

const EPSILON: float = 0.0001


func test_empty_stat_is_zero() -> void:
	var block: StatBlock = StatBlock.new()
	assert_eq(block.value_of(StatIds.HASTE), 0.0, "沒有任何修正時為 0")


func test_formula_combines_three_kinds() -> void:
	var block: StatBlock = StatBlock.new()
	block.add_modifier(
		Modifier.flat(StatIds.EQUIPMENT_ATK, 30.0, "weapon_1", Modifier.SourceKind.EQUIPMENT)
	)
	block.add_modifier(
		Modifier.flat(StatIds.EQUIPMENT_ATK, 10.0, "card_1", Modifier.SourceKind.CARD)
	)
	block.add_modifier(
		Modifier.add_pct(StatIds.EQUIPMENT_ATK, 0.1, "talent_1", Modifier.SourceKind.TALENT)
	)
	block.add_modifier(
		Modifier.add_pct(StatIds.EQUIPMENT_ATK, 0.15, "elixir_1", Modifier.SourceKind.RUN_ITEM)
	)
	block.add_modifier(Modifier.mult(StatIds.EQUIPMENT_ATK, 1.2, "god_1", Modifier.SourceKind.GOD))
	block.add_modifier(
		Modifier.mult(StatIds.EQUIPMENT_ATK, 0.5, "debuff_1", Modifier.SourceKind.BUFF)
	)
	# (30 + 10) × (1 + 0.25) × (1.2 × 0.5) = 30
	assert_almost_eq(
		block.value_of(StatIds.EQUIPMENT_ATK), 30.0, EPSILON, "(Σ FLAT) × (1 + Σ ADD_PCT) × Π MULT"
	)
	assert_almost_eq(
		block.total_of(StatIds.EQUIPMENT_ATK, Modifier.Kind.FLAT), 40.0, EPSILON, "FLAT 合計"
	)
	assert_almost_eq(
		block.total_of(StatIds.EQUIPMENT_ATK, Modifier.Kind.ADD_PCT), 0.25, EPSILON, "ADD_PCT 合計"
	)
	assert_almost_eq(
		block.total_of(StatIds.EQUIPMENT_ATK, Modifier.Kind.MULT), 0.6, EPSILON, "MULT 連乘"
	)


func test_modifiers_only_affect_their_stat() -> void:
	var block: StatBlock = StatBlock.new()
	block.add_modifier(Modifier.flat(StatIds.STR, 10.0, "base"))
	block.add_modifier(Modifier.add_pct(StatIds.AGI, 0.5, "talent"))
	assert_eq(block.value_of(StatIds.STR), 10.0, "STR 不受 AGI 的百分比影響")
	assert_eq(block.value_of(StatIds.AGI), 0.0, "只有百分比、沒有 FLAT 時為 0")


func test_remove_by_source_and_cache() -> void:
	var block: StatBlock = StatBlock.new()
	block.add_modifier(Modifier.flat(StatIds.ARMOR, 5.0, "base"))
	block.add_modifier(Modifier.flat(StatIds.ARMOR, 3.0, "shield_7", Modifier.SourceKind.EQUIPMENT))
	block.add_modifier(
		Modifier.add_pct(StatIds.HP_PCT, 0.1, "shield_7", Modifier.SourceKind.EQUIPMENT)
	)
	assert_eq(block.value_of(StatIds.ARMOR), 8.0, "加上盾牌")
	assert_eq(block.remove_by_source("shield_7"), 2, "移除盾牌的兩筆修正")
	assert_eq(block.value_of(StatIds.ARMOR), 5.0, "快取已更新")
	assert_eq(block.remove_by_source("missing"), 0, "不存在的來源")
	block.add_modifier(Modifier.flat(StatIds.ARMOR, 1.0, "buff"))
	assert_eq(block.value_of(StatIds.ARMOR), 6.0, "新增後快取已更新")
	assert_eq(block.modifier_count(), 2, "剩兩筆")
	block.clear()
	assert_eq(block.value_of(StatIds.ARMOR), 0.0, "清空")


func test_contributions_for_tooltip() -> void:
	var block: StatBlock = StatBlock.new()
	block.add_modifier(
		Modifier.add_pct(StatIds.DAMAGE_BONUS, 0.1, "card_a", Modifier.SourceKind.CARD)
	)
	block.add_modifier(
		Modifier.add_pct(StatIds.DAMAGE_BONUS, 0.05, "talent_a", Modifier.SourceKind.TALENT)
	)
	block.add_modifier(
		Modifier.add_pct(StatIds.DAMAGE_BONUS, 0.03, "talent_b", Modifier.SourceKind.TALENT)
	)
	block.add_modifier(Modifier.mult(StatIds.DAMAGE_BONUS, 1.1, "god", Modifier.SourceKind.GOD))
	var talents: Dictionary[Modifier.Kind, float] = block.contribution_by_source_kind(
		StatIds.DAMAGE_BONUS, Modifier.SourceKind.TALENT
	)
	assert_almost_eq(talents[Modifier.Kind.ADD_PCT], 0.08, EPSILON, "天賦合計 +8%")
	assert_false(talents.has(Modifier.Kind.FLAT), "天賦沒有 FLAT")
	var gods: Dictionary[Modifier.Kind, float] = block.contribution_by_source_kind(
		StatIds.DAMAGE_BONUS, Modifier.SourceKind.GOD
	)
	assert_almost_eq(gods[Modifier.Kind.MULT], 1.1, EPSILON, "神祇 ×1.1")
	var all: Array[Modifier] = block.modifiers_of(StatIds.DAMAGE_BONUS)
	assert_eq(all.size(), 4, "四筆修正")
	assert_eq(all[0].source_id, "card_a", "依加入順序")
	assert_eq(all[0].source_kind, Modifier.SourceKind.CARD, "記住來源種類")


func test_attribute_ids() -> void:
	assert_eq(StatIds.ATTRIBUTES.size(), 6, "六項素質")
	assert_eq(StatIds.ATTRIBUTES[0], StatIds.STR, "順序同 03-formulas.md 第 1 節")
