class_name MapCatalog
extends RefCounted
## 統領的地圖清單（SV-11、S1.8-01、SX-08）：data/world/expeditions.json 的順序、等級區間、災主、
## 解鎖條件（前置地圖已通關）、建議戰備值、掉落階級。不依賴場景樹。
## 建議戰備值只是參考（M-34，使用者 12-08）：不夠也能出發，選圖介面寫出差距。
##
## 地圖本體（data/world/maps/<ID>.json）還沒做的地圖也可以列在清單裡，
## 這時視為「尚未開放」：條件都滿足也不能出發。地圖檔標了 "work_in_progress": true 的也一樣
## （版面先做好、怪物與頭目還沒做的地圖；用 built_maps 過濾）。
## 試煉場（proving_id，SX-18）不在清單裡：沒有等級、災主、解鎖條件與掉落，不算預設選擇；
## 統領介面把它放在清單最後一項。

## 解鎖狀態的鍵。
const KEY_UNLOCKED: String = "unlocked"
## 戰備值達到建議值（只是參考，不影響解鎖）。
const KEY_GS_OK: String = "gs_ok"
const KEY_REQUIRES_OK: String = "requires_ok"
const KEY_BUILT: String = "built"

## 清單中的地圖（data/world/expeditions.json 的 maps，依檔案順序）。
var entries: Array[Dictionary] = []
## 試煉場的地圖 ID（expeditions.json 的 proving_grounds；沒有時空字串）。
var proving_id: String = ""


static func from_data(data: Dictionary) -> MapCatalog:
	var catalog: MapCatalog = MapCatalog.new()
	for entry: Variant in data.get("maps", []):
		if entry is Dictionary:
			catalog.entries.append(entry)
	catalog.proving_id = str(data.get("proving_grounds", ""))
	return catalog


func count() -> int:
	return entries.size()


func map_id(index: int) -> String:
	if index < 0 or index >= entries.size():
		return ""
	return str(entries[index].get("id", ""))


func index_of(id: String) -> int:
	for i: int in entries.size():
		if map_id(i) == id:
			return i
	return -1


## 建議等級區間 (最低, 最高)。
func level_range(index: int) -> Vector2i:
	var values: Variant = entries[index].get("level_range", [])
	if values is Array and (values as Array).size() == 2:
		return Vector2i(int(values[0]), int(values[1]))
	return Vector2i.ZERO


func calamity(index: int) -> String:
	return str(entries[index].get("calamity", ""))


## 結算經驗的地圖倍率（M-36；沒有寫 = 1）。局內經驗不變，只乘在結算的 Base 經驗上。
func settlement_xp_multiplier(index: int) -> float:
	if index < 0 or index >= entries.size():
		return 1.0
	return float(entries[index].get("settlement_xp_multiplier", 1.0))


## 地圖 ID 的結算倍率；不在清單裡的地圖（試煉場、測試地圖）是 1。
func settlement_multiplier_of(map_id: String) -> float:
	return settlement_xp_multiplier(index_of(map_id))


## 建議戰備值（M-34；0 = 沒有建議）。
func recommended_gs(index: int) -> int:
	return int(entries[index].get("recommended_gs", 0))


## 前置地圖（要先通關的地圖 ID；沒有時空字串）。
func requires(index: int) -> String:
	return str(entries[index].get("requires", ""))


## 掉落的裝備階級 (最低, 最高)。
func gear_tiers(index: int) -> Vector2i:
	var values: Variant = entries[index].get("gear_tiers", [])
	if values is Array and (values as Array).size() == 2:
		return Vector2i(int(values[0]), int(values[1]))
	return Vector2i.ZERO


## 解鎖狀態（SX-08：前置通關、地圖本體要存在；戰備值只回報有沒有達到建議值）。
## gs：角色的戰備值；cleared：帳號已通關的地圖 ID；built：已完成的地圖本體（MapCatalog.built_maps(GameData.maps)）。
func status(index: int, gs: int, cleared: Array, built: Dictionary) -> Dictionary:
	var gs_ok: bool = gs >= recommended_gs(index)
	var prerequisite: String = requires(index)
	var requires_ok: bool = prerequisite.is_empty() or cleared.has(prerequisite)
	var is_built: bool = built.has(map_id(index))
	return {
		KEY_UNLOCKED: requires_ok and is_built,
		KEY_GS_OK: gs_ok,
		KEY_REQUIRES_OK: requires_ok,
		KEY_BUILT: is_built,
	}


func is_unlocked(index: int, cleared: Array, built: Dictionary) -> bool:
	return bool(status(index, 0, cleared, built)[KEY_UNLOCKED])


## 打開選圖介面時預設選哪一張：上次出發的地圖（仍解鎖時）→ 最後一張解鎖的地圖 → 第一張。
func default_index(cleared: Array, built: Dictionary, preferred_id: String = "") -> int:
	var preferred: int = index_of(preferred_id)
	if preferred >= 0 and is_unlocked(preferred, cleared, built):
		return preferred
	for i: int in range(entries.size() - 1, -1, -1):
		if is_unlocked(i, cleared, built):
			return i
	return 0 if not entries.is_empty() else -1


## 已完成、可以出發的地圖本體：從 maps（地圖 ID → 地圖檔，即 GameData.maps）去掉標了
## "work_in_progress": true 的。傳給 status 等函式的 built 用這個。
static func built_maps(maps: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for id: Variant in maps:
		var data: Variant = maps[id]
		if data is Dictionary and bool((data as Dictionary).get("work_in_progress", false)):
			continue
		result[id] = data
	return result


## 地圖本體的頭目與災主，依登場時間排序：[{id, time, calamity}]。
static func bosses(map_data: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in map_data.get("bosses", []):
		if entry is Dictionary:
			var boss: Dictionary = entry
			var item: Dictionary = {
				"id": str(boss.get("id", "")),
				"time": float(boss.get("time", 0.0)),
				"calamity": bool(boss.get("calamity", false)),
			}
			result.append(item)
	result.sort_custom(_earlier)
	return result


static func _earlier(a: Dictionary, b: Dictionary) -> bool:
	return float(a["time"]) < float(b["time"])
