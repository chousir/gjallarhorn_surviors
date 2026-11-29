class_name Puddles
extends RefCounted
## 水坑（SX-22；地圖檔 hazards.puddles）：固定位置的圓形水坑，玩家站在上面（中心點在圓內）
## 移速 × move_multiplier，和異常狀態的緩速相乘（Battle.move_player）；怪物不受影響、不扣血、不擋路，
## 也不影響尋路。circles 每筆是 [x, z, 半徑]。不依賴場景樹。

const KEY_MOVE_MULTIPLIER: String = "move_multiplier"
const KEY_CIRCLES: String = "circles"

var move_multiplier: float = 1.0
var centers: PackedVector2Array = []
var radii: PackedFloat32Array = []


func _init(config: Dictionary) -> void:
	move_multiplier = clampf(float(config.get(KEY_MOVE_MULTIPLIER, 1.0)), 0.0, 1.0)
	for entry: Variant in config.get(KEY_CIRCLES, []):
		if entry is Array and (entry as Array).size() == 3:
			var circle: Array = entry
			centers.append(Vector2(float(circle[0]), float(circle[1])))
			radii.append(maxf(0.0, float(circle[2])))


func size() -> int:
	return centers.size()


## 這個點在不在某個水坑裡。
func contains(point: Vector2) -> bool:
	for k: int in centers.size():
		if point.distance_squared_to(centers[k]) <= radii[k] * radii[k]:
			return true
	return false


## 站在這個點的玩家移速倍率（水坑裡 move_multiplier，否則 1）。
func speed_multiplier(point: Vector2) -> float:
	return move_multiplier if contains(point) else 1.0
