class_name ScaleCurves
extends RefCounted
## 技能尺度、移速與冷卻的曲線（03-formulas.md 第 4、5 節與「收益遞減曲線與上限」；平衡區段 curves 的
## area、attack_range、move_speed、cooldown、by_source；SX-25）。
## CharacterStats 建立一份（stats.scales）；SkillInstance、BasicAttack 持有同一個參考（Battle 同步）。
## 沒有同步的實例用 new() 的預設：曲線全是 linear、冷卻走舊的獨立縮減曲線（冷卻卡獨立縮減的舊行為）。
##
## - 範圍：所有來源（範圍詞條含天賦、area_bonus、破陣的 burst_area）先加總，再過一次 curves.area。
## - 射程、移速：加成過 curves.attack_range／move_speed。負值不過曲線（Curves 對負值不壓縮），
##   緩速、灰燼風暴照舊另外相乘。
## - 冷卻：curves.cooldown.card_points 是 haste_pool 時，冷卻卡（含天賦）的點數加進這個技能的急速
##   （Formulas.pooled_cooldown）；separate 或缺少時走舊的獨立縮減曲線（D-14，Formulas.actual_cooldown）。
## - 來源曲線 by_source：某個來源給的某個數值先在來源內加總、過自己的曲線，再和其他來源相加。
##   card = 升級卡給技能的詞條；talent = 天賦給技能的詞條與天賦的數值修正；run_item = 局內道具的數值修正。
##   potion（限時藥水）之後再接。空的 = 不遞減。數值修正只看 FLAT（這些加成都是相加的 FLAT）。
## 曲線在建立時先解析成數字，每幀呼叫（環繞火焰的半徑）不查字典。不依賴場景樹。

const CARD_POINTS_POOL: String = "haste_pool"
const SOURCE_CARD: String = "card"
const SOURCE_TALENT: String = "talent"
const SOURCE_RUN_ITEM: String = "run_item"
## by_source 的來源 → StatBlock 修正的來源種類（數值加成用；升級卡只給技能詞條，不在這裡）。
const STAT_SOURCE_KINDS: Dictionary[String, Modifier.SourceKind] = {
	SOURCE_RUN_ITEM: Modifier.SourceKind.RUN_ITEM,
	SOURCE_TALENT: Modifier.SourceKind.TALENT,
}

## 冷卻卡點數是否併入急速（curves.cooldown.card_points == haste_pool）。
var pools_cooldown_points: bool = false
## curves.cooldown 的定義（inverse；Formulas.pooled_cooldown 用）。
var cooldown_curve: Dictionary = {}

var _area: Shape = Shape.new({})
var _attack_range: Shape = Shape.new({})
var _move_speed: Shape = Shape.new({})
## 來源 → {數值或詞條 ID → 曲線定義}；只留有定義的來源。
var _by_source: Dictionary = {}


## balance：平衡區段的全部內容（讀 curves）。
static func from_balance(balance: Dictionary) -> ScaleCurves:
	var curves: Variant = balance.get("curves", {})
	return from_curves(curves if curves is Dictionary else {})


## curves：平衡區段 curves 的內容（測試可以直接給）。
static func from_curves(curves: Dictionary) -> ScaleCurves:
	var result: ScaleCurves = ScaleCurves.new()
	result._area = Shape.new(_dict(curves, "area"))
	result._attack_range = Shape.new(_dict(curves, "attack_range"))
	result._move_speed = Shape.new(_dict(curves, "move_speed"))
	result.cooldown_curve = _dict(curves, "cooldown")
	result.pools_cooldown_points = (
		str(result.cooldown_curve.get("card_points", "")) == CARD_POINTS_POOL
	)
	var by_source: Dictionary = _dict(curves, "by_source")
	for source: Variant in by_source:
		var defs: Variant = by_source[source]
		if defs is Dictionary and not (defs as Dictionary).is_empty():
			result._by_source[str(source)] = defs
	return result


## 範圍加成合計 → 曲線後的加成（範圍倍率 = 1 + 這個值）。
func area(total: float) -> float:
	return _area.apply(total)


## 射程加成 → 曲線後的加成。
func attack_range(bonus: float) -> float:
	return _attack_range.apply(bonus)


## 移速加成 → 曲線後的加成。
func move_speed(bonus: float) -> float:
	return _move_speed.apply(bonus)


## 某個來源給某個詞條的合計過來源曲線（沒有定義時照原值）。
func source_affix(source: String, affix_id: String, value: float) -> float:
	if _by_source.is_empty():
		return value
	var defs: Variant = _by_source.get(source)
	if defs == null:
		return value
	var definition: Variant = (defs as Dictionary).get(affix_id)
	if not definition is Dictionary:
		return value
	return Curves.apply(definition, value)


## 數值加成（StatBlock 的 FLAT 合計），其中道具、天賦給的部分先過各自的來源曲線。
func stat_bonus(block: StatBlock, stat_id: StringName) -> float:
	var value: float = block.value_of(stat_id)
	if _by_source.is_empty():
		return value
	for source: String in STAT_SOURCE_KINDS:
		var defs: Variant = _by_source.get(source)
		if defs == null:
			continue
		var definition: Variant = (defs as Dictionary).get(String(stat_id))
		if not definition is Dictionary:
			continue
		var part: float = block.contribution_by_source_kind(stat_id, STAT_SOURCE_KINDS[source]).get(
			Modifier.Kind.FLAT, 0.0
		)
		value += Curves.apply(definition, part) - part
	return value


static func _dict(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key, {})
	return value if value is Dictionary else {}


## 先解析好的一條曲線：linear、soft_cap、hyperbolic 直接用數字算；其他種類交給 Curves.apply。
class Shape:
	extends RefCounted

	enum Kind { LINEAR, SOFT_CAP, HYPERBOLIC, OTHER }

	var kind: Kind = Kind.LINEAR
	var threshold: float = 0.0
	var cap: float = 0.0
	var definition: Dictionary = {}

	func _init(curve: Dictionary) -> void:
		definition = curve
		threshold = float(curve.get("threshold", 0.0))
		cap = float(curve.get("cap", 0.0))
		match str(curve.get("type", Curves.TYPE_LINEAR)):
			Curves.TYPE_LINEAR:
				kind = Kind.LINEAR
			Curves.TYPE_SOFT_CAP:
				kind = Kind.SOFT_CAP
			Curves.TYPE_HYPERBOLIC:
				kind = Kind.HYPERBOLIC
			_:
				kind = Kind.OTHER

	func apply(x: float) -> float:
		match kind:
			Kind.LINEAR:
				return x
			Kind.SOFT_CAP:
				return Curves.soft_cap(x, threshold, cap) if not is_nan(x) else 0.0
			Kind.HYPERBOLIC:
				return Curves.hyperbolic(x, cap) if not is_nan(x) else 0.0
		return Curves.apply(definition, x)
