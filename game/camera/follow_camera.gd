class_name FollowCamera
extends Camera3D
## 戰鬥鏡頭：固定俯角、窄視角透視、平滑跟隨，並夾限在地圖邊界。
##
## 鏡頭對準的地面點稱為「焦點」（XZ 平面的 Vector2）。每幀把焦點往目標平滑靠近，再夾限焦點。
## 透視下畫面照到的地面是上寬下窄的梯形，夾限用的是梯形內接的矩形（見 view_extents）：
## 這樣走到地圖邊緣時，畫面最下方那一列也還照得到邊界，玩家不會跑出畫面；
## 另外再放寬 edge_margin，玩家走到角落時離畫面邊框還有一點距離。
## 地圖外的部分由 Arena 鋪較暗的地面補上。
## 參數來自 平衡區段 的 "camera" 區段（見 configure）。

## 地面高度（Y）。
const GROUND_HEIGHT: float = 0.0

## 俯角（度），0 = 水平、90 = 正上方。
var pitch_deg: float = 55.0
## 鏡頭到焦點的距離。
var distance: float = 40.0
## 跟隨速率（每秒）：越大越緊；每幀靠近 1 - e^(-速率 × 幀時間) 的比例，與幀率無關。
var follow_rate: float = 8.0
## 鏡頭可以照到地圖外的寬度，讓玩家走到地圖邊緣時不會貼著畫面邊框。
var edge_margin: float = 0.0
## 地圖範圍；空矩形表示不夾限。
var bounds: Rect2 = Rect2()
## 目前的焦點。
var focus: Vector2 = Vector2.ZERO


## camera：平衡區段 的 "camera" 區段。
func configure(camera: Dictionary, map_bounds: Rect2) -> void:
	pitch_deg = float(camera.get("pitch_deg", pitch_deg))
	distance = float(camera.get("distance", distance))
	follow_rate = float(camera.get("follow_rate", follow_rate))
	fov = float(camera.get("fov_deg", fov))
	edge_margin = float(camera.get("edge_margin", edge_margin))
	bounds = map_bounds


## 直接對準目標（不做平滑），例如剛進場時。
func snap_to(target: Vector2) -> void:
	focus = target
	_apply_focus()


## 每幀呼叫：平滑跟隨目標。
func follow(target: Vector2, delta: float) -> void:
	focus = focus.lerp(target, 1.0 - exp(-follow_rate * delta))
	_apply_focus()


## 畫面一定照得到的地面矩形（梯形的內接矩形），以相對焦點的位移表示。
## x 取左右兩側較窄的一邊（畫面下緣），z 取上緣到下緣。鏡頭照不到地面時回傳空矩形。
func view_extents() -> Rect2:
	var hits: Array[Vector2] = _ground_corners()
	if hits.is_empty():
		return Rect2()
	var low: Vector2 = Vector2(maxf(hits[0].x, hits[2].x), maxf(hits[0].y, hits[1].y))
	var high: Vector2 = Vector2(minf(hits[1].x, hits[3].x), minf(hits[2].y, hits[3].y))
	return Rect2(low, high - low)


## 涵蓋畫面照到的所有地面的矩形（梯形的外接矩形），世界座標。
## 在這個矩形外的地面一定不在畫面上（情境的入鏡檢查用；生怪看 Arena.view_frame 的邏輯視野）。
## 鏡頭照不到地面時回傳空矩形。
func view_bounds() -> Rect2:
	var hits: Array[Vector2] = _ground_corners()
	if hits.is_empty():
		return Rect2()
	var result: Rect2 = Rect2(hits[0] + focus, Vector2.ZERO)
	for index: int in range(1, hits.size()):
		result = result.expand(hits[index] + focus)
	return result


## 把焦點夾在「extents 矩形不超出地圖」的範圍內。地圖比畫面還窄的軸改為置中。
## extents：畫面範圍相對焦點的位移（見 view_extents）；map_bounds：地圖範圍。
static func clamp_focus(point: Vector2, extents: Rect2, map_bounds: Rect2) -> Vector2:
	var low: Vector2 = map_bounds.position - extents.position
	var high: Vector2 = map_bounds.end - extents.end
	var result: Vector2 = point
	result.x = (low.x + high.x) * 0.5 if low.x > high.x else clampf(point.x, low.x, high.x)
	result.y = (low.y + high.y) * 0.5 if low.y > high.y else clampf(point.y, low.y, high.y)
	return result


## 畫面四個角照到的地面點（相對焦點的位移），順序：左上、右上、左下、右下。
## 任何一角照不到地面時回傳空陣列。
func _ground_corners() -> Array[Vector2]:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var hits: Array[Vector2] = []
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size]:
		var origin: Vector3 = project_ray_origin(corner)
		var direction: Vector3 = project_ray_normal(corner)
		if direction.y >= 0.0:
			return []
		var hit: Vector3 = origin + direction * ((GROUND_HEIGHT - origin.y) / direction.y)
		hits.append(Vector2(hit.x, hit.z) - focus)
	return hits


func _apply_focus() -> void:
	_place_at(focus)
	if bounds.has_area():
		var extents: Rect2 = view_extents()
		if extents.has_area():
			focus = clamp_focus(focus, extents, bounds.grow(edge_margin))
			_place_at(focus)


func _place_at(point: Vector2) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	var target: Vector3 = Vector3(point.x, GROUND_HEIGHT, point.y)
	position = target + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	look_at(target, Vector3.UP)
