class_name RunBlessings
extends RefCounted
## 本局取得的一般神祇（D-15、SX-15）：6 位、各對應一項素質，不轉化技能。
## - 資料在 data/draft/gods.json，kind = "blessing"：
##   {id, kind, classes, affixes: [{stat, min, max, display}]}。
## - 一張卡 = 一位神祇 + 一個詞條 + 品質；選了就把數值**加**到角色上，可以重複拿、沒有上限。
## - 雙效神祇（kind = "fortune"，SX-30）也記在這裡（add_fortune）：一張卡同時加上全部詞條，其餘同上。
## - 不佔道具欄（RunInventory）；和轉化神祇（GodModifier）共用「一局只能有一位神祇」（SX-07，GodSlot）。
## - 每位神祇在 StatBlock 裡是一個來源（"god_blessing:<ID>"），每個拿過的詞條一筆 FLAT 修飾器；
##   再拿到時整個來源換掉，所以不會重複疊加。和道具加同一項數值時各自相加（例如赫爾莫德的急速 + 冷卻祝福）。
## 不依賴場景樹。

const KIND: String = "blessing"
## 雙效神祇（SX-30）：同樣是 {affixes}，但一張卡同時給全部詞條；和一般神祇、轉化神祇共用「只能一位」。
const KIND_FORTUNE: String = "fortune"
const SOURCE_PREFIX: String = "god_blessing:"

## 取得順序（HUD 圖示列的顯示順序）。
var order: PackedStringArray = []
## 神祇 ID → 拿過幾張卡。
var counts: Dictionary[String, int] = {}
## 神祇 ID → {數值 ID: 合計}。
var totals: Dictionary[String, Dictionary] = {}

## 神祇 ID → 取得時的資料（顯示用）。
var _data: Dictionary[String, Dictionary] = {}


## 這筆 data/draft/gods.json 的資料是一般神祇嗎（沒寫 kind 的是轉化神祇）。
static func is_blessing(data: Dictionary) -> bool:
	return str(data.get("kind", "")) == KIND


## 這筆資料是雙效神祇嗎（kind = fortune）。寶箱卡池的權重和其他神祇共用 balance.gods.chest_weight_total。
static func is_fortune(data: Dictionary) -> bool:
	return str(data.get("kind", "")) == KIND_FORTUNE


## 這筆資料是轉化神祇嗎（沒寫 kind；轉化一個技能，GodModifier）。
static func is_transform(data: Dictionary) -> bool:
	return str(data.get("kind", "")).is_empty()


## 這位神祇的詞條清單（資料的順序）。
static func affixes_of(data: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var affixes: Variant = data.get("affixes", [])
	if affixes is Array:
		for entry: Variant in affixes as Array:
			if entry is Dictionary:
				result.append(entry)
	return result


## 這位神祇加在 stat 上的那個詞條；沒有時回傳空字典。
static func affix_of(data: Dictionary, stat: String) -> Dictionary:
	for affix: Dictionary in affixes_of(data):
		if str(affix.get("stat", "")) == stat:
			return affix
	return {}


func has_god(god_id: String) -> bool:
	return counts.has(god_id)


func count_of(god_id: String) -> int:
	return counts.get(god_id, 0)


## 這位神祇在 stat 上的合計（沒拿過是 0）。
func total_of(god_id: String, stat: String) -> float:
	var entry: Dictionary = totals.get(god_id, {})
	return float(entry.get(stat, 0.0))


func data_of(god_id: String) -> Dictionary:
	return _data.get(god_id, {})


## 取得一張卡：data 是這位神祇的資料、stat 是卡上的詞條。不是一般神祇或沒有這個詞條時回傳 false。
func add(data: Dictionary, stat: String, value: float) -> bool:
	var god_id: String = str(data.get("id", ""))
	if not is_blessing(data) or affix_of(data, stat).is_empty():
		push_error("[RunBlessings] 不認得的一般神祇或詞條：%s／%s" % [god_id, stat])
		return false
	if not has_god(god_id):
		order.append(god_id)
		counts[god_id] = 0
		totals[god_id] = {}
		_data[god_id] = data
	counts[god_id] += 1
	totals[god_id][stat] = total_of(god_id, stat) + value
	return true


## 取得一張雙效神祇卡（SX-30）：values 依資料 affixes 的順序，全部同時加上。
## 不是雙效神祇或數值個數不合時回傳 false。
func add_fortune(data: Dictionary, values: Array[float]) -> bool:
	var god_id: String = str(data.get("id", ""))
	var affixes: Array[Dictionary] = affixes_of(data)
	if not is_fortune(data) or affixes.size() != values.size():
		push_error("[RunBlessings] 不認得的雙效神祇或數值個數不合：%s" % god_id)
		return false
	if not has_god(god_id):
		order.append(god_id)
		counts[god_id] = 0
		totals[god_id] = {}
		_data[god_id] = data
	counts[god_id] += 1
	for k: int in affixes.size():
		var stat: String = str(affixes[k].get("stat", ""))
		totals[god_id][stat] = total_of(god_id, stat) + values[k]
	return true


## 把這位神祇目前的效果寫進 block（先移除舊的）。
func apply_to(block: StatBlock, god_id: String) -> void:
	var source: String = SOURCE_PREFIX + god_id
	block.remove_by_source(source)
	var entry: Dictionary = totals.get(god_id, {})
	for stat: String in entry:
		block.add_modifier(
			Modifier.flat(StringName(stat), float(entry[stat]), source, Modifier.SourceKind.GOD)
		)
