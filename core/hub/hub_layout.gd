class_name HubLayout
extends RefCounted
## 主城（號角堡・盟誓廣場，WP4.3）的版面與 NPC：純邏輯，不依賴場景樹，可以 headless 測試。
## 資料來自 data/hub.json（GameData.hub）：layout 的格式和遠征地圖相同（04-architecture.md 第 9 節），
## 另有 NPC 清單（ID、功能、站位、朝向、灰盒外觀）與互動半徑。
##
## - NPC 本身是碰撞體（半徑 npc_radius 的圓），玩家不能穿過。
## - 互動（S1.4-05）：玩家中心到 NPC 中心的距離 ≤ interact_radius 時可以交談；同時有好幾位時取最近的。

## NPC 的功能：統領出發遠征（WP4.4 換成完整的選圖介面）、行商買賣（WP5.5）、鐵匠精煉（WP5.6）、
## 史官的成就與特權（WP6.1）、馴獸師的寵物（WP6.2）；其他尚未實作的開「即將開放」視窗。
const SERVICE_EXPEDITION: String = "expedition"
const SERVICE_TRADER: String = "trader"
const SERVICE_SMITH: String = "smith"
const SERVICE_SKALD: String = "skald"
const SERVICE_BEASTMASTER: String = "beastmaster"
const SERVICE_COMING_SOON: String = "coming_soon"
## NPC 碰撞圓柱的高度（只影響視線判定，主城沒有用到）。
const NPC_HEIGHT: float = 1.8

var id: String = ""
## 地圖（含 NPC 的碰撞圓）。
var map: ArenaMap
var npc_ids: PackedStringArray = []
var npc_positions: PackedVector2Array = []
## 朝向（單位向量，XZ 平面）。
var npc_facings: PackedVector2Array = []
var npc_services: PackedStringArray = []
## 每位 NPC 的原始資料（外觀等顯示用的欄位）。
var npc_data: Array[Dictionary] = []
var npc_radius: float = 0.5
var interact_radius: float = 2.0


## 由 data/hub.json 的內容建立。
static func from_data(data: Dictionary) -> HubLayout:
	var hub: HubLayout = HubLayout.new()
	hub.id = str(data.get("id", ""))
	hub.npc_radius = float(data.get("npc_radius", hub.npc_radius))
	hub.interact_radius = float(data.get("interact_radius", hub.interact_radius))
	hub.map = ArenaMap.from_layout(data.get("layout", {}))
	for entry: Variant in data.get("npcs", []):
		if not entry is Dictionary:
			continue
		var npc: Dictionary = entry
		var position: Vector2 = to_vector2(npc.get("position", []))
		var facing: Vector2 = to_vector2(npc.get("facing", []))
		hub.npc_ids.append(str(npc.get("id", "")))
		hub.npc_positions.append(position)
		hub.npc_facings.append(facing.normalized() if facing != Vector2.ZERO else Vector2(0.0, 1.0))
		hub.npc_services.append(str(npc.get("service", SERVICE_COMING_SOON)))
		hub.npc_data.append(npc)
		hub.map.add_circle(position, hub.npc_radius, NPC_HEIGHT)
	return hub


func npc_count() -> int:
	return npc_ids.size()


## NPC ID 的索引；沒有時 -1。
func npc_index(npc_id: String) -> int:
	return npc_ids.find(npc_id)


## 玩家站在 point 時可以交談的 NPC：中心距離 ≤ interact_radius 的最近一位（一樣近時取資料順序在前的）；
## 沒有時回傳 -1。
func npc_in_reach(point: Vector2) -> int:
	var best: int = -1
	var best_distance: float = INF
	var reach: float = interact_radius * interact_radius
	for i: int in npc_positions.size():
		var distance: float = point.distance_squared_to(npc_positions[i])
		if distance <= reach and distance < best_distance:
			best = i
			best_distance = distance
	return best


## 從 NPC 前方（朝向那一側）走過去時，交談位置：NPC 中心往朝向 distance 的點。
func npc_front(index: int, distance: float) -> Vector2:
	return npc_positions[index] + npc_facings[index] * distance


## NPC 名稱的翻譯 ID（npc_marshal → NPC_MARSHAL_NAME）。
static func name_key(npc_id: String) -> String:
	return npc_id.to_upper() + "_NAME"


## NPC 功能說明的翻譯 ID（即將開放的視窗內文）。
static func desc_key(npc_id: String) -> String:
	return npc_id.to_upper() + "_DESC"


## JSON 的 [x, z] → Vector2；格式不對時是零向量。
static func to_vector2(values: Variant) -> Vector2:
	if values is Array and (values as Array).size() >= 2:
		var list: Array = values
		return Vector2(float(list[0]), float(list[1]))
	return Vector2.ZERO
