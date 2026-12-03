class_name TypeMultipliers
extends RefCounted
## 玩家打怪的「攻擊屬性 × 怪物種類」倍率表（03-formulas.md 第 26 節、第 16.1 節）：
## 相剋（element_chart）× (1 + 對種族 + 對階級 + 對屬性)，算好放進 HitLog，熱迴圈只查陣列。
## 不依賴場景樹。


## 依目前的數值重建 hits 的倍率表。races、ranks、elements：每種怪的種族、階級、屬性 ID（同種類索引）；
## chart：chart_from 的結果（空的 = 全部 ×1）。全部是 1.0 時清空（HitLog 不多乘）。
static func fill(
	hits: HitLog,
	stats: CharacterStats,
	races: PackedStringArray,
	ranks: PackedStringArray,
	elements: PackedStringArray,
	chart: PackedFloat32Array
) -> void:
	var types: int = races.size()
	var multipliers: PackedFloat32Array = []
	var affinities: PackedByteArray = []
	multipliers.resize(ElementIds.COUNT * types)
	affinities.resize(ElementIds.COUNT * types)
	var any: bool = false
	for k: int in types:
		var race_bonus: float = stats.bonus(StatIds.damage_vs(races[k]))
		var rank_bonus: float = stats.bonus(StatIds.damage_vs(ranks[k]))
		var element_bonus: float = stats.bonus(StatIds.damage_vs_element(elements[k]))
		var defender: int = ElementIds.index_of(elements[k])
		for attacker: int in ElementIds.COUNT:
			var factor: float = 1.0
			if not chart.is_empty():
				factor = chart[attacker * ElementIds.COUNT + defender]
			var slot: int = attacker * types + k
			multipliers[slot] = Formulas.element_damage_multiplier(
				factor, race_bonus, rank_bonus, element_bonus
			)
			affinities[slot] = affinity_of(factor)
			any = any or multipliers[slot] != 1.0
	hits.type_count = types
	hits.type_multipliers = multipliers if any else PackedFloat32Array()
	hits.type_affinities = affinities if any else PackedByteArray()


## 相剋倍率 → HitLog.AFFINITY_*（> 1 弱點、< 1 被剋）。
static func affinity_of(factor: float) -> int:
	if factor > 1.0:
		return HitLog.AFFINITY_WEAK
	if factor < 1.0:
		return HitLog.AFFINITY_RESISTED
	return HitLog.AFFINITY_NORMAL


## 平衡區段 element_chart（攻擊屬性 → 防守屬性 → 倍率）→ 依 ElementIds 索引攤平的陣列
## （攻擊索引 × ElementIds.COUNT + 防守索引）；沒有這張表時是空的。
static func chart_from(section: Dictionary) -> PackedFloat32Array:
	var chart: PackedFloat32Array = []
	if section.is_empty():
		return chart
	chart.resize(ElementIds.COUNT * ElementIds.COUNT)
	for attacker: int in ElementIds.COUNT:
		var row: Variant = section.get(ElementIds.IDS[attacker], {})
		for defender: int in ElementIds.COUNT:
			var value: float = 1.0
			if row is Dictionary:
				value = float((row as Dictionary).get(ElementIds.IDS[defender], 1.0))
			chart[attacker * ElementIds.COUNT + defender] = value
	return chart
