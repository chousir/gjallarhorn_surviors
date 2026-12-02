class_name CameraMath
extends RefCounted
## 環繞鏡頭的幾何（純函式，不依賴場景樹）：畫面四個角照到的地面範圍、地面範圍塞進邏輯視野的最大距離、
## 移動輸入相對鏡頭的換算。
##
## 座標：以焦點為原點、鏡頭朝向為 −Z 的局部 XZ 平面（Vector2 的 y 是 Z）；鏡頭在焦點的 +Z 上方，
## 偏移 (0, sin 俯角, cos 俯角) × 距離（和 FollowCamera 一樣）。視角是垂直視角，水平視角由長寬比推得
## （Camera3D 預設 keep_aspect = KEEP_HEIGHT，見 docs/dev-notes.md）。
## dip：參考面往下多少公尺的平面（地面比焦點低時，畫面遠端多露出的部分）。

## 四個角的順序：左上、右上、左下、右下（同 FollowCamera._ground_corners）。
const CORNERS: Array[Vector2] = [
	Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, -1.0)
]


## 畫面四個角射到「焦點下方 dip 公尺」平面的點（局部座標，順序見 CORNERS）。
## 任一角的射線不往下（照不到該平面）時回傳空陣列。
static func footprint(
	pitch_deg: float, distance: float, vfov_deg: float, aspect: float, dip: float = 0.0
) -> PackedVector2Array:
	var result: PackedVector2Array = []
	var origin: Vector3 = _origin(pitch_deg, distance)
	for corner: Vector2 in CORNERS:
		var direction: Vector3 = _corner_direction(pitch_deg, vfov_deg, aspect, corner)
		if direction.y >= 0.0:
			return PackedVector2Array()
		var hit: Vector3 = origin + direction * ((-dip - origin.y) / direction.y)
		result.append(Vector2(hit.x, hit.z))
	return result


## 地面範圍剛好塞進 ±(half + margin) 的最大距離（地面範圍對距離是一次函數，逐角逐軸解）。
## 照不到地面、或距離 0 時就塞不進時回傳 0。
static func max_distance(
	pitch_deg: float, vfov_deg: float, aspect: float, half: Vector2, margin: float, dip: float = 0.0
) -> float:
	var near: PackedVector2Array = footprint(pitch_deg, 0.0, vfov_deg, aspect, dip)
	var far: PackedVector2Array = footprint(pitch_deg, 1.0, vfov_deg, aspect, dip)
	if near.is_empty() or far.is_empty():
		return 0.0
	var limit: Vector2 = half + Vector2(margin, margin)
	var best: float = INF
	for index: int in range(near.size()):
		var slope: Vector2 = far[index] - near[index]
		best = minf(best, _axis_limit(near[index].x, slope.x, limit.x))
		best = minf(best, _axis_limit(near[index].y, slope.y, limit.y))
	return maxf(best, 0.0)


## 寬螢幕的邏輯半寬：半寬取 max(half.x, 地面範圍半寬 − margin)，半高不變。
## camera.json 的預設鏡頭在 16:9 時就是 half（平衡與測試一律以 16:9 為準）。照不到地面時回傳 half。
static func logic_half(
	half: Vector2, pitch_deg: float, distance: float, vfov_deg: float, aspect: float, margin: float
) -> Vector2:
	var widest: float = 0.0
	for corner: Vector2 in footprint(pitch_deg, distance, vfov_deg, aspect):
		widest = maxf(widest, absf(corner.x))
	return Vector2(maxf(half.x, widest - margin), half.y)


## 移動輸入（畫面方向：x 正 = 畫面右、y 負 = 畫面上）→ 世界 XZ 方向：繞 −yaw 轉，和 ViewFrame 的換算一致。
## yaw == 0.0 時直接回傳原值（保證和不轉的結果位元一致）。
static func relative_move(input: Vector2, yaw: float) -> Vector2:
	if yaw == 0.0:
		return input
	return input.rotated(-yaw)


## |start + slope × d| ≤ limit 成立的最大 d（d ≥ 0）。
static func _axis_limit(start: float, slope: float, limit: float) -> float:
	if absf(start) > limit:
		return 0.0
	if slope > 0.0:
		return (limit - start) / slope
	if slope < 0.0:
		return (-limit - start) / slope
	return INF


static func _origin(pitch_deg: float, distance: float) -> Vector3:
	var pitch: float = deg_to_rad(pitch_deg)
	return Vector3(0.0, sin(pitch), cos(pitch)) * distance


## corner：(±1, ±1)，x 正 = 畫面右、y 正 = 畫面上。
static func _corner_direction(
	pitch_deg: float, vfov_deg: float, aspect: float, corner: Vector2
) -> Vector3:
	var pitch: float = deg_to_rad(pitch_deg)
	var forward: Vector3 = Vector3(0.0, -sin(pitch), -cos(pitch))
	var up: Vector3 = Vector3(0.0, cos(pitch), -sin(pitch))
	var half_tan: float = tan(deg_to_rad(vfov_deg) * 0.5)
	return forward + Vector3.RIGHT * (corner.x * half_tan * aspect) + up * (corner.y * half_tan)
