extends RefCounted
## 裝備附加能力（SX-39，data/equipment/affixes.json）的跨欄位規則，由 test_gate_gear_affixes.gd 使用。
## 輸入是已解析的資料，回傳違規清單（空 = 通過），所以能用壞樣本自我測試。

## 各品質的行數（白 0、綠 1、藍 2、紫 3、金 4）。
const EXPECTED_LINES: Array = [0, 1, 2, 3, 4]
## 第 1～3 行各有自己的池；第 4 行是共用的傳說池。
const POOL_LINES: int = 3
## 武器基底的系列（只決定詞條池）。
const SERIES: PackedStringArray = ["melee", "ranged", "magic"]
const SERIES_MAGIC: String = "magic"
## 要擲目標的詞條：target → 允許的 stat 前綴（生成時接上「:<目標>」）。
const TARGET_STATS: Dictionary = {
	"element": ["damage_vs_element", "resist_element"],
	"race": ["damage_vs", "resist_race"],
}
## 傳說池不能有的增傷類數值（使用者：第 4 行不要增傷類）；開頭符合 DAMAGE_PREFIXES 的也不行。
const DAMAGE_STATS: PackedStringArray = [
	"damage_bonus",
	"physical_damage_bonus",
	"magical_damage_bonus",
	"dot_bonus",
	"equipment_atk",
	"equipment_matk",
	"atk_pct",
	"matk_pct",
]
const DAMAGE_PREFIXES: PackedStringArray = ["skill_damage", "damage_vs"]


## 行數表：等於 EXPECTED_LINES，而且長度等於品質數。
static func line_problems(affixes: Dictionary, quality_count: int) -> PackedStringArray:
	var problems: PackedStringArray = []
	var lines: Variant = affixes.get("lines_by_quality")
	if not lines is Array:
		return PackedStringArray(["沒有 lines_by_quality"])
	var values: Array = []
	for value: Variant in lines:
		values.append(int(value))
	if values != EXPECTED_LINES:
		problems.append("lines_by_quality 應為 %s，實際是 %s" % [EXPECTED_LINES, values])
	if values.size() != quality_count:
		problems.append("lines_by_quality 有 %d 項，品質有 %d 種" % [values.size(), quality_count])
	return problems


## 池的涵蓋：每個武器系列與 slot_groups 用到的部位組都有第 1～3 行的池，而且不空；slot_groups
## 涵蓋武器與盾牌以外的每個部位，不得有盾牌；傳說池不空。slot_types：GearSlots.SLOT_TYPES。
static func pool_problems(
	affixes: Dictionary, slot_types: PackedStringArray, weapon: String, shield: String
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var groups: Dictionary = affixes.get("slot_groups", {})
	var pools: Dictionary = affixes.get("pools", {})
	if groups.has(shield):
		problems.append("盾牌不能有附加能力（slot_groups 不得有 %s）" % shield)
	if groups.has(weapon):
		problems.append("武器依 series 找池，slot_groups 不得有 %s" % weapon)
	for slot: String in slot_types:
		if slot != weapon and slot != shield and not groups.has(slot):
			problems.append("部位 %s 沒有對應的部位組" % slot)
	for slot: Variant in groups:
		if not slot_types.has(str(slot)):
			problems.append("slot_groups 的部位 %s 不存在" % slot)
	var needed: PackedStringArray = SERIES.duplicate()
	for group: Variant in groups.values():
		if not needed.has(str(group)):
			needed.append(str(group))
	for group: String in needed:
		var lines: Variant = pools.get(group)
		if not lines is Array or (lines as Array).size() != POOL_LINES:
			problems.append("池 %s 應有第 1～%d 行" % [group, POOL_LINES])
			continue
		for line: int in POOL_LINES:
			var pool: Variant = (lines as Array)[line]
			if not pool is Array or (pool as Array).is_empty():
				problems.append("池 %s 第 %d 行是空的" % [group, line + 1])
	var legendary: Variant = affixes.get("legendary_pool")
	if not legendary is Array or (legendary as Array).is_empty():
		problems.append("傳說池是空的")
	return problems


## 每條詞條：stat 與 stats 擇一、min ≤ max、step > 0、數值是已知鍵（有 target 時是合法的前綴，
## stats 的每一項是已知鍵或「前綴:合法目標」）、職業合法；同一個 ID 在各池（含 legacy）都是同一個數值。
## targets：stats 前綴（damage_vs:、damage_vs_element:、resist_race:、resist_element:）→ 合法的目標。
static func entry_problems(
	affixes: Dictionary, known: PackedStringArray, targets: Dictionary, classes: PackedStringArray
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var signature: Dictionary[String, String] = {}
	for entry: Dictionary in all_entries(affixes):
		var id: String = str(entry.get("id", ""))
		var where: String = "詞條 %s" % id
		if id.is_empty():
			problems.append("有詞條沒有 id")
		var has_stat: bool = entry.has("stat")
		var has_stats: bool = entry.has("stats")
		if has_stat == has_stats:
			problems.append("%s 的 stat 與 stats 要擇一" % where)
		if float(entry.get("min", 0.0)) > float(entry.get("max", 0.0)):
			problems.append("%s 的 min 大於 max" % where)
		if float(entry.get("step", 0.0)) <= 0.0:
			problems.append("%s 的 step 要大於 0" % where)
		problems.append_array(_stat_problems(entry, where, known, targets))
		for owner: Variant in entry.get("classes", []):
			if not classes.has(str(owner)):
				problems.append("%s 限定的職業 %s 不存在" % [where, owner])
		var key: String = _signature(entry)
		if signature.has(id) and signature[id] != key:
			problems.append("%s 在不同池的數值不同（%s ≠ %s）" % [where, signature[id], key])
		signature[id] = key
	for entry: Variant in (affixes.get("legacy", {}) as Dictionary).get("affixes", []):
		var id: String = str((entry as Dictionary).get("id", ""))
		var key: String = _signature(entry)
		if signature.has(id) and signature[id] != key:
			problems.append("詞條 %s 和舊詞綴的數值不同（%s ≠ %s）" % [id, signature[id], key])
	return problems


## 傳說池（第 4 行）不得有增傷類。
static func legendary_problems(affixes: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Variant in affixes.get("legendary_pool", []):
		for stat: String in _stats_of(entry):
			if _is_damage(stat):
				problems.append("傳說池的 %s 是增傷類" % stat)
	return problems


## 武器基底：series 合法，而且魔法系列 ⇔ 基礎數值是 equipment_matk。
static func series_problems(bases: Array, weapon: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Variant in bases:
		var base: Dictionary = entry
		if str(base.get("slot", "")) != weapon:
			continue
		var id: String = str(base.get("id", ""))
		var series: String = str(base.get("series", ""))
		if not SERIES.has(series):
			problems.append("%s 的 series「%s」不合法" % [id, series])
			continue
		var magic: bool = str(base.get("stat", "")) == "equipment_matk"
		if (series == SERIES_MAGIC) != magic:
			problems.append("%s 的 series %s 和基礎數值 %s 不一致" % [id, series, base.get("stat")])
	return problems


## 第 1～3 行的池與傳說池裡的每一條詞條（不含 legacy）。
static func all_entries(affixes: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lines: Variant in (affixes.get("pools", {}) as Dictionary).values():
		for pool: Variant in lines if lines is Array else []:
			for entry: Variant in pool if pool is Array else []:
				if entry is Dictionary:
					result.append(entry)
	for entry: Variant in affixes.get("legendary_pool", []):
		if entry is Dictionary:
			result.append(entry)
	return result


static func _stat_problems(
	entry: Dictionary, where: String, known: PackedStringArray, targets: Dictionary
) -> PackedStringArray:
	var problems: PackedStringArray = []
	if entry.has("target"):
		var target: String = str(entry["target"])
		if not TARGET_STATS.has(target):
			problems.append("%s 的 target「%s」不合法" % [where, target])
		elif not (TARGET_STATS[target] as Array).has(str(entry.get("stat", ""))):
			problems.append("%s 的 stat 不是 %s 能接的前綴" % [where, target])
		return problems
	for stat: String in _stats_of(entry):
		if known.has(stat):
			continue
		var ok: bool = false
		for prefix: String in targets:
			if stat.begins_with(prefix):
				ok = (targets[prefix] as PackedStringArray).has(stat.substr(prefix.length()))
		if not ok:
			problems.append("%s 的數值 %s 不是已知鍵" % [where, stat])
	return problems


static func _stats_of(entry: Variant) -> PackedStringArray:
	if not entry is Dictionary:
		return PackedStringArray()
	var data: Dictionary = entry
	if data.has("stats"):
		return PackedStringArray(data["stats"])
	return PackedStringArray([str(data.get("stat", ""))])


static func _signature(entry: Variant) -> String:
	var data: Dictionary = entry
	return (
		"%s%s"
		% [",".join(_stats_of(data)), ":" + str(data["target"]) if data.has("target") else ""]
	)


static func _is_damage(stat: String) -> bool:
	if DAMAGE_STATS.has(stat):
		return true
	for prefix: String in DAMAGE_PREFIXES:
		if stat.begins_with(prefix):
			return true
	return false
