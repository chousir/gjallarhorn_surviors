class_name StatBlock
extends RefCounted
## 一組可被修正的數值（04-architecture.md 第 6 節）。每個數值的最終值
## = (Σ FLAT) × (1 + Σ ADD_PCT) × Π MULT，只計算該數值 ID 的修正。
## 沒有任何 FLAT 修正的數值，最終值是 0（基礎值也是一筆 SourceKind.BASE 的 FLAT 修正）。
##
## 架構文件寫的是 get(stat_id)，但 get 是 Object 內建的方法，不能覆寫，所以改叫 value_of。
## 最終值有快取，新增或移除修正時只清掉受影響數值的快取。
## 素質 → 衍生數值（STR → ATK 等）的換算不在這裡，由 CharacterStats 依資料檔的算式（FormulaSet）計算。
## 不依賴場景樹。

## 修正每變動一次加 1；上層（CharacterStats）依它判斷衍生數值的快取是否過期。
var version: int = 0

var _modifiers: Array[Modifier] = []
var _cache: Dictionary[StringName, float] = {}


func add_modifier(modifier: Modifier) -> void:
	_modifiers.append(modifier)
	_cache.erase(modifier.stat_id)
	version += 1


## 移除某個來源的全部修正，回傳移除幾筆。
func remove_by_source(source_id: String) -> int:
	var kept: Array[Modifier] = []
	var removed: int = 0
	for modifier: Modifier in _modifiers:
		if modifier.source_id == source_id:
			_cache.erase(modifier.stat_id)
			removed += 1
		else:
			kept.append(modifier)
	_modifiers = kept
	if removed > 0:
		version += 1
	return removed


## 移除來源 ID 以 prefix 開頭的全部修正（例如所有永久裝備 "gear:"），回傳移除幾筆。
func remove_by_source_prefix(prefix: String) -> int:
	var kept: Array[Modifier] = []
	var removed: int = 0
	for modifier: Modifier in _modifiers:
		if modifier.source_id.begins_with(prefix):
			_cache.erase(modifier.stat_id)
			removed += 1
		else:
			kept.append(modifier)
	_modifiers = kept
	if removed > 0:
		version += 1
	return removed


func clear() -> void:
	_modifiers.clear()
	_cache.clear()
	version += 1


## 數值的最終值。
func value_of(stat_id: StringName) -> float:
	if _cache.has(stat_id):
		return _cache[stat_id]
	var flat_total: float = 0.0
	var pct_total: float = 0.0
	var mult_total: float = 1.0
	for modifier: Modifier in _modifiers:
		if modifier.stat_id != stat_id:
			continue
		match modifier.kind:
			Modifier.Kind.FLAT:
				flat_total += modifier.value
			Modifier.Kind.ADD_PCT:
				pct_total += modifier.value
			Modifier.Kind.MULT:
				mult_total *= modifier.value
	var result: float = flat_total * (1.0 + pct_total) * mult_total
	_cache[stat_id] = result
	return result


## 某種修正方式的合計（FLAT、ADD_PCT 為相加；MULT 為相乘）。
func total_of(stat_id: StringName, kind: Modifier.Kind) -> float:
	var total: float = 1.0 if kind == Modifier.Kind.MULT else 0.0
	for modifier: Modifier in _modifiers:
		if modifier.stat_id != stat_id or modifier.kind != kind:
			continue
		if kind == Modifier.Kind.MULT:
			total *= modifier.value
		else:
			total += modifier.value
	return total


## 某個數值的所有修正（依加入順序），tooltip 用來列出各來源的貢獻。
func modifiers_of(stat_id: StringName) -> Array[Modifier]:
	var result: Array[Modifier] = []
	for modifier: Modifier in _modifiers:
		if modifier.stat_id == stat_id:
			result.append(modifier)
	return result


## 某種來源種類對某個數值的修正合計，回傳 {kind: 合計}（只列出有修正的方式）。
func contribution_by_source_kind(
	stat_id: StringName, source_kind: Modifier.SourceKind
) -> Dictionary[Modifier.Kind, float]:
	var result: Dictionary[Modifier.Kind, float] = {}
	for modifier: Modifier in _modifiers:
		if modifier.stat_id != stat_id or modifier.source_kind != source_kind:
			continue
		if modifier.kind == Modifier.Kind.MULT:
			result[modifier.kind] = result.get(modifier.kind, 1.0) * modifier.value
		else:
			result[modifier.kind] = result.get(modifier.kind, 0.0) + modifier.value
	return result


func modifier_count() -> int:
	return _modifiers.size()
