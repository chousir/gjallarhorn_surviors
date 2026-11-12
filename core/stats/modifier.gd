class_name Modifier
extends RefCounted
## 一筆數值修正（04-architecture.md 第 6 節）：對某個數值（stat_id）加上固定值、百分比或乘數，
## 並記住來源，讓 tooltip 能列出各來源各貢獻多少（SV-05），也能整批移除同一來源的修正。

## 修正方式。最終值 = (Σ FLAT) × (1 + Σ ADD_PCT) × Π MULT。
enum Kind { FLAT, ADD_PCT, MULT }

## 來源種類。
enum SourceKind { BASE, ATTRIBUTE, EQUIPMENT, CARD, TALENT, RUN_LEVEL, RUN_ITEM, GOD, BUFF, PET }

## 被修正的數值 ID（見 StatIds）。
var stat_id: StringName = &""
var kind: Kind = Kind.FLAT
## FLAT：加上的值；ADD_PCT：加上的比例（0.1 = +10%）；MULT：乘上的倍率（1.1 = ×1.1）。
var value: float = 0.0
## 來源的識別碼（例如裝備實例 ID、天賦節點 ID、技能 ID）。remove_by_source 依此移除。
var source_id: String = ""
var source_kind: SourceKind = SourceKind.BASE


func _init(
	stat: StringName,
	modifier_kind: Kind,
	amount: float,
	source: String,
	from_kind: SourceKind = SourceKind.BASE
) -> void:
	stat_id = stat
	kind = modifier_kind
	value = amount
	source_id = source
	source_kind = from_kind


static func flat(
	stat: StringName, amount: float, source: String, from_kind: SourceKind = SourceKind.BASE
) -> Modifier:
	return Modifier.new(stat, Kind.FLAT, amount, source, from_kind)


static func add_pct(
	stat: StringName, amount: float, source: String, from_kind: SourceKind = SourceKind.BASE
) -> Modifier:
	return Modifier.new(stat, Kind.ADD_PCT, amount, source, from_kind)


static func mult(
	stat: StringName, amount: float, source: String, from_kind: SourceKind = SourceKind.BASE
) -> Modifier:
	return Modifier.new(stat, Kind.MULT, amount, source, from_kind)
