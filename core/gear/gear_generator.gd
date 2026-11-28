class_name GearGenerator
extends RefCounted
## 裝備生成器（S1.9-01～04）：給定基底、階級、品質，擲出基礎數值與詞綴。不依賴場景樹。
##
## - 基礎數值：在基底的 Tier 1 範圍（整數）均勻取一個值，乘上階級成長（03-formulas.md 第 16 節）後四捨五入。
## - 詞綴：依品質的詞綴結構（GearCatalog.structure）從各組抽，同一組不重複；數值在 Tier 1 範圍內
##   以 step 為間隔均勻取值，乘上詞綴的階級成長後對齊 step（tier_scaled 為 false 的不成長）。
## - 傳說詞綴：從職業的技能中均勻抽一個（GearCatalog.legendary_skills）。
## - 不發 uid（由加入倉庫的人用帳號檔的 next_gear_uid 發號）。
## 機率判定都走 Rng，同一個種子得到同一件裝備。

var catalog: GearCatalog


func _init(gear_catalog: GearCatalog) -> void:
	catalog = gear_catalog


## 生成一件裝備。class_id：兩職業都能穿的基底（飾品等）用來決定詞綴與傳說技能的職業，
## 通常是掉落時的角色職業；限定職業的基底一律用基底的職業。
## 基底不存在時回傳空字典（並回報錯誤）；階級與品質超出範圍時夾回範圍內。
func generate(base_id: String, tier: int, quality: int, class_id: String, rng: Rng) -> Dictionary:
	if not catalog.has_base(base_id):
		push_error("[GearGenerator] 沒有這個裝備基底：%s" % base_id)
		return {}
	var clamped_tier: int = clampi(tier, 1, maxi(1, catalog.tier_count()))
	var clamped_quality: int = clampi(quality, 0, maxi(0, catalog.quality_count() - 1))
	var base: Dictionary = catalog.base(base_id)
	var tier1: float = _roll_step(rng, float(base.get("min", 0)), float(base.get("max", 0)), 1.0)
	var growth: float = float(catalog.config.get("base_tier_growth", 0.0))
	var value: float = roundf(Formulas.tier_base_value(tier1, clamped_tier, growth))
	var shape: Dictionary = catalog.structure(clamped_quality)
	var rolled: Array[Dictionary] = []
	for group: String in [
		GearCatalog.GROUP_MAIN, GearCatalog.GROUP_OFFENSE, GearCatalog.GROUP_DEFENSE
	]:
		var count: int = int(shape.get(group, 0))
		if count > 0:
			rolled.append_array(_roll_group(group, count, base_id, class_id, clamped_tier, rng))
	var bonus: Dictionary = {}
	if bool(shape.get("legendary", false)):
		bonus = _roll_legendary(base_id, class_id, clamped_tier, rng)
	return GearItem.make(
		base_id,
		clamped_tier,
		clamped_quality,
		value,
		rolled,
		bonus,
		catalog.card_slots(clamped_quality),
		false
	)


## 職業的初始裝備（data/classes/ 的 starter_gear：[{base, value}]）：Tier 1、普通、數值固定、
## 不可精煉、不可販賣。不用亂數；uid 由呼叫端發號。
func starter_gear(class_data: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in class_data.get("starter_gear", []):
		if not entry is Dictionary:
			continue
		var base_id: String = str((entry as Dictionary).get("base", ""))
		if not catalog.has_base(base_id):
			push_error("[GearGenerator] 初始裝備的基底不存在：%s" % base_id)
			continue
		var empty: Array[Dictionary] = []
		result.append(
			GearItem.make(
				base_id,
				1,
				GearItem.QUALITY_COMMON,
				float((entry as Dictionary).get("value", 0.0)),
				empty,
				{},
				catalog.card_slots(GearItem.QUALITY_COMMON),
				true
			)
		)
	return result


## 從一組詞綴中不重複地抽 count 個；候選不夠時抽完為止。
func _roll_group(
	group: String, count: int, base_id: String, class_id: String, tier: int, rng: Rng
) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = catalog.affix_candidates(group, base_id, class_id)
	var result: Array[Dictionary] = []
	for i: int in count:
		if candidates.is_empty():
			break
		var index: int = rng.randi_range(0, candidates.size() - 1)
		var affix: Dictionary = candidates[index]
		candidates.remove_at(index)
		(
			result
			. append(
				{
					GearItem.KEY_ID: str(affix.get("id", "")),
					GearItem.KEY_STAT: str(affix.get("stat", "")),
					GearItem.KEY_VALUE: roll_affix_value(affix, tier, rng),
				}
			)
		)
	return result


func _roll_legendary(base_id: String, class_id: String, tier: int, rng: Rng) -> Dictionary:
	var skills: PackedStringArray = catalog.legendary_skills(
		catalog.effective_class(base_id, class_id)
	)
	var affix: Dictionary = catalog.legendary_affix()
	if skills.is_empty() or affix.is_empty():
		return {}
	var skill_id: String = skills[rng.randi_range(0, skills.size() - 1)]
	return {GearItem.KEY_SKILL: skill_id, GearItem.KEY_VALUE: roll_affix_value(affix, tier, rng)}


## 擲一個詞綴的數值：Tier 1 範圍內以 step 為間隔均勻取值，再乘上階級成長並對齊 step。
func roll_affix_value(affix: Dictionary, tier: int, rng: Rng) -> float:
	var step: float = float(affix.get("step", 0.0))
	var tier1: float = _roll_step(
		rng, float(affix.get("min", 0.0)), float(affix.get("max", 0.0)), step
	)
	if not bool(affix.get("tier_scaled", true)):
		return tier1
	var scaled: float = Formulas.affix_tier_value(
		tier1, tier, float(catalog.config.get("affix_tier_growth", 0.0))
	)
	return snappedf(scaled, step) if step > 0.0 else scaled


## [minimum, maximum] 之間、以 step 為間隔的均勻取值（step ≤ 0 時為連續均勻）。
static func _roll_step(rng: Rng, minimum: float, maximum: float, step: float) -> float:
	if maximum <= minimum:
		return minimum
	if step <= 0.0:
		return rng.randf_range(minimum, maximum)
	var steps: int = roundi((maximum - minimum) / step)
	return snappedf(minimum + step * float(rng.randi_range(0, steps)), step)
