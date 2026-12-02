class_name ViewFrame
extends RefCounted
## 邏輯視野：生怪與回收用的「畫面範圍」，和實際鏡頭脫鉤。
##
## 局部座標是把世界座標繞 pivot 轉 yaw 的座標系（鏡頭朝向永遠是局部的 −Z）；rect 是局部座標的矩形。
## 換算：world = pivot + (local − pivot).rotated(−yaw)。yaw == 0 時局部座標就是世界座標，
## 各函式直接回傳原值、不做加減，結果和不經過本類別逐位元相同（凍結基準靠這一點）。
## 半寬由 camera.json 的 logic_view_half 決定（half_from）；這是唯一的來源，閘門擋寫死的值。

const HALF_KEY: String = "logic_view_half"

var pivot: Vector2 = Vector2.ZERO
## 弧度；鏡頭繞 Y 軸轉的角度（0 = 朝 −Z）。
var yaw: float = 0.0
var rect: Rect2 = Rect2()


func _init(
	frame_pivot: Vector2 = Vector2.ZERO, frame_yaw: float = 0.0, frame_rect: Rect2 = Rect2()
) -> void:
	pivot = frame_pivot
	yaw = frame_yaw
	rect = frame_rect


## 以 center 為中心、半寬 half 的視野（pivot 也是 center）。
static func around(center: Vector2, half: Vector2, frame_yaw: float = 0.0) -> ViewFrame:
	return ViewFrame.new(center, frame_yaw, Rect2(center - half, half * 2.0))


## 不旋轉的視野，直接用 rect（pivot 取中心；yaw 0 時 pivot 不影響結果）。
static func from_rect(frame_rect: Rect2) -> ViewFrame:
	return ViewFrame.new(frame_rect.get_center(), 0.0, frame_rect)


## camera：平衡區段的 "camera" 區段。缺欄位時回報錯誤並回傳零向量。
static func half_from(camera: Dictionary) -> Vector2:
	var value: Variant = camera.get(HALF_KEY)
	if not (value is Array and (value as Array).size() == 2):
		push_error("[ViewFrame] camera 區段缺 %s（[半寬, 半高]）" % HALF_KEY)
		return Vector2.ZERO
	return Vector2(float(value[0]), float(value[1]))


func to_world(local: Vector2) -> Vector2:
	if yaw == 0.0:
		return local
	return pivot + (local - pivot).rotated(-yaw)


func to_local(world: Vector2) -> Vector2:
	if yaw == 0.0:
		return world
	return pivot + (world - pivot).rotated(yaw)


## 世界座標的點是否在視野內（邊界規則同 Rect2.has_point）。
func contains(world: Vector2) -> bool:
	return rect.has_point(to_local(world))


func grown(margin: float) -> ViewFrame:
	return ViewFrame.new(pivot, yaw, rect.grow(margin))


## 視野在世界座標的外接矩形；yaw == 0 時就是 rect。
func aabb() -> Rect2:
	if yaw == 0.0:
		return rect
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end]
	corners.append(Vector2(rect.position.x, rect.end.y))
	var result: Rect2 = Rect2(to_world(corners[0]), Vector2.ZERO)
	for index: int in range(1, corners.size()):
		result = result.expand(to_world(corners[index]))
	return result
