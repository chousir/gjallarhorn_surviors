class_name EffectiveAttributes
extends RefCounted
## 素質的有效點數（03-formulas.md 第 1 節、SX-26；平衡區段 curves.attribute）。
## 有效點數是角色數值算式（attribute_formulas）實際讀到的素質值：
## - source = total：有效 = 曲線(配點 + 加成)。
## - source = allocated：有效 = 曲線(配點) + 加成（裝備、卡片、天賦等加成不遞減）。
## 配點是來源種類 ATTRIBUTE 的固定值修正；加成是其他來源。曲線是 linear（預設、不遞減）或沒有
## 定義時，有效點數就是素質總值（直接回傳 value_of，不拆開相加，數字一位不差）。不依賴場景樹。

const SOURCE_TOTAL: String = "total"
const SOURCE_ALLOCATED: String = "allocated"


## curve：curves.attribute 的定義（可以是空的）。
static func value(block: StatBlock, stat_id: StringName, curve: Dictionary) -> float:
	var total: float = block.value_of(stat_id)
	if is_linear(curve):
		return total
	if str(curve.get("source", SOURCE_TOTAL)) == SOURCE_ALLOCATED:
		var allocated: float = allocated_of(block, stat_id)
		return Curves.apply(curve, allocated) + (total - allocated)
	return Curves.apply(curve, total)


## 配點（來源種類 ATTRIBUTE 的固定值合計）。
static func allocated_of(block: StatBlock, stat_id: StringName) -> float:
	var parts: Dictionary[Modifier.Kind, float] = block.contribution_by_source_kind(
		stat_id, Modifier.SourceKind.ATTRIBUTE
	)
	return parts.get(Modifier.Kind.FLAT, 0.0)


## 曲線不遞減（linear 或沒有定義）：角色面板不必顯示「有效 n」。
static func is_linear(curve: Dictionary) -> bool:
	return str(curve.get("type", Curves.TYPE_LINEAR)) == Curves.TYPE_LINEAR
