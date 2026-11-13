class_name RunInventory
extends RefCounted
## 本局持有的寶箱道具（靈藥、祝福、料理；S1.6-02～04、SV-10，WP3.2）。
## - 最多 max_slots 件（S1.6-02）。抽到已持有的道具是「升級」：等級 +1、數值加上這張卡的數值，不佔新格【提案】。
## - 每件道具在 StatBlock 裡是一個來源（"run_item:<ID>"）的 FLAT 修飾器，升級時整個換掉，所以同一件道具
##   不會重複疊加；不同道具加同一項數值時各自相加（例如傷害靈藥 + 傷害祝福）。
## - 豐收祝福的 legendary_extra：抽到傳說品質時另外加上這項數值（S1.6-03「最高品質另加發現率」）。
## 不依賴場景樹。

const SOURCE_PREFIX: String = "run_item:"
const LEGENDARY_QUALITY: int = 4

var max_slots: int = 0
## 取得順序（道具列的顯示順序）。
var order: PackedStringArray = []
## 道具 ID → 等級（第一次取得為 1）。
var levels: Dictionary[String, int] = {}
## 道具 ID → 主要數值的合計。
var totals: Dictionary[String, float] = {}
## 道具 ID → legendary_extra 數值的合計。
var extras: Dictionary[String, float] = {}

var _table: Dictionary[String, Dictionary] = {}


## table：GameData.run_items（ID → 資料）；slots：道具欄上限。
func _init(table: Dictionary[String, Dictionary], slots: int) -> void:
	_table = table
	max_slots = slots


func has_item(item_id: String) -> bool:
	return levels.has(item_id)


func count() -> int:
	return order.size()


func is_full() -> bool:
	return order.size() >= max_slots


func level_of(item_id: String) -> int:
	return levels.get(item_id, 0)


func data_of(item_id: String) -> Dictionary:
	return _table.get(item_id, {})


## 道具表（ID → 資料）。
func table() -> Dictionary[String, Dictionary]:
	return _table


## 取得一件道具（新的佔一格；已有的升級）。道具不存在或欄位已滿時回傳 false。
func add(item_id: String, value: float, quality: int) -> bool:
	if not _table.has(item_id):
		push_error("[RunInventory] 不認得的道具：%s" % item_id)
		return false
	if not has_item(item_id):
		if is_full():
			return false
		order.append(item_id)
		levels[item_id] = 0
		totals[item_id] = 0.0
	levels[item_id] += 1
	totals[item_id] += value
	var extra: Variant = _table[item_id].get("legendary_extra")
	if quality >= LEGENDARY_QUALITY and extra is Dictionary:
		extras[item_id] = extras.get(item_id, 0.0) + float((extra as Dictionary).get("value", 0.0))
	return true


## 把這件道具目前的效果寫進 block（先移除舊的）。
func apply_to(block: StatBlock, item_id: String) -> void:
	var source: String = SOURCE_PREFIX + item_id
	block.remove_by_source(source)
	if not has_item(item_id):
		return
	var data: Dictionary = _table[item_id]
	block.add_modifier(
		Modifier.flat(
			StringName(str(data.get("stat", ""))),
			totals[item_id],
			source,
			Modifier.SourceKind.RUN_ITEM
		)
	)
	var extra: Variant = data.get("legendary_extra")
	if extras.has(item_id) and extra is Dictionary:
		block.add_modifier(
			Modifier.flat(
				StringName(str((extra as Dictionary).get("stat", ""))),
				extras[item_id],
				source,
				Modifier.SourceKind.RUN_ITEM
			)
		)


## 這件道具可以被這個職業抽到嗎（資料的 classes；沒寫 = 全部職業）。
static func allowed_for(data: Dictionary, class_id: String) -> bool:
	var classes: Variant = data.get("classes", [])
	if not classes is Array or (classes as Array).is_empty():
		return true
	return (classes as Array).has(class_id)
