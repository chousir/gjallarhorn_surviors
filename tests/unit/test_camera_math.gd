extends "res://tests/fixtures/baseline_test.gd"
## CameraMath：鏡頭地面範圍與距離上限（docs/reports/3d-terrain-evaluation.md 第 3.4 節的表，四捨五入到 0.1）。
## 表以凍結快照的邏輯視野與生怪邊距為前提，所以在快照上跑。

const ASPECT: float = 16.0 / 9.0
const FOV: float = 30.0
## 表的數字四捨五入到 0.1。
const TOLERANCE: float = 0.051
## 俯角 → [前, 後, 半寬]（40 公尺時）。
const FOOTPRINTS: Dictionary[float, Array] = {
	70.0: [12.6, 10.4, 21.1],
	60.0: [14.6, 10.7, 22.5],
	55.0: [16.1, 11.0, 23.5],
	50.0: [18.0, 11.4, 24.6],
	45.0: [20.7, 12.0, 26.0],
	40.0: [24.5, 12.6, 28.0],
}
## 俯角 → 距離上限（不含陰影的 45 公尺上限）。
const MAX_DISTANCES: Dictionary[float, float] = {
	70.0: 51.2,
	60.0: 46.4,
	55.0: 42.2,
	50.0: 37.7,
	45.0: 32.8,
	40.0: 27.8,
	35.0: 22.5,
	30.0: 17.0,
	20.0: 5.7,
}
const VIEWPORT_SIZE: Vector2i = Vector2i(1600, 900)


func test_footprint_matches_the_table() -> void:
	for pitch: float in FOOTPRINTS:
		var expected: Array = FOOTPRINTS[pitch]
		var hits: PackedVector2Array = CameraMath.footprint(pitch, 40.0, FOV, ASPECT)
		assert_eq(hits.size(), 4, "%s° 四個角都照到地面" % pitch)
		# 畫面上緣是 −Z（前方），半寬取四個角的最大值（遠端比近端寬）。
		assert_almost_eq(
			-minf(hits[0].y, hits[1].y), float(expected[0]), TOLERANCE, "%s° 前" % pitch
		)
		assert_almost_eq(maxf(hits[2].y, hits[3].y), float(expected[1]), TOLERANCE, "%s° 後" % pitch)
		assert_almost_eq(_half_width(hits), float(expected[2]), TOLERANCE, "%s° 半寬" % pitch)


func test_footprint_corner_order_and_symmetry() -> void:
	var hits: PackedVector2Array = CameraMath.footprint(55.0, 40.0, FOV, ASPECT)
	assert_lt(hits[0].x, 0.0, "左上在左")
	assert_gt(hits[1].x, 0.0, "右上在右")
	assert_lt(hits[0].y, hits[2].y, "上緣比下緣遠")
	assert_almost_eq(hits[0].x, -hits[1].x, 1e-4, "左右對稱")
	assert_almost_eq(hits[2].x, -hits[3].x, 1e-4, "左右對稱")
	assert_almost_eq(hits[2].x, -16.0, 0.05, "近端半寬約 16 公尺")


func test_footprint_is_empty_when_the_top_ray_misses() -> void:
	assert_eq(CameraMath.footprint(14.0, 40.0, FOV, ASPECT).size(), 0, "上緣射線朝上")


func test_footprint_scales_with_distance_and_dip() -> void:
	var near: PackedVector2Array = CameraMath.footprint(55.0, 20.0, FOV, ASPECT)
	var far: PackedVector2Array = CameraMath.footprint(55.0, 40.0, FOV, ASPECT)
	for index: int in range(4):
		assert_almost_eq(far[index].x, near[index].x * 2.0, 1e-4, "沒有落差時和距離成正比")
		assert_almost_eq(far[index].y, near[index].y * 2.0, 1e-4, "沒有落差時和距離成正比")
	# 第 3.4 節：前方地面低 δ，畫面遠端多露出 δ ÷ tan(俯角 − 半視角)。
	var dipped: PackedVector2Array = CameraMath.footprint(55.0, 40.0, FOV, ASPECT, 2.0)
	var extra: float = far[0].y - dipped[0].y
	assert_almost_eq(extra, 2.0 / tan(deg_to_rad(40.0)), 0.01, "多露出 2 ÷ tan 40°")


func test_max_distance_matches_the_table() -> void:
	for pitch: float in MAX_DISTANCES:
		assert_almost_eq(
			CameraMath.max_distance(pitch, FOV, ASPECT, _half(), _margin()),
			MAX_DISTANCES[pitch],
			TOLERANCE,
			"%s° 的距離上限" % pitch
		)


func test_max_distance_is_the_boundary() -> void:
	var limit: Vector2 = _half() + Vector2(_margin(), _margin())
	for pitch: float in [40.0, 55.0, 70.0]:
		var best: float = CameraMath.max_distance(pitch, FOV, ASPECT, _half(), _margin())
		assert_true(_fits(CameraMath.footprint(pitch, best - 0.01, FOV, ASPECT), limit), "上限內塞得進")
		assert_false(_fits(CameraMath.footprint(pitch, best + 0.01, FOV, ASPECT), limit), "超過就塞不進")


## 第 3.4 節：2 公尺落差下 55° 的上限從 42.2 降到 36.3。
func test_max_distance_with_dip() -> void:
	assert_almost_eq(
		CameraMath.max_distance(55.0, FOV, ASPECT, _half(), _margin(), 2.0),
		36.3,
		TOLERANCE,
		"落差 2 公尺"
	)
	assert_eq(CameraMath.max_distance(10.0, FOV, ASPECT, _half(), _margin()), 0.0, "照不到地面是 0")


## 和實際的 Camera3D（1600×900、預設 keep_aspect）逐角比對：視角是垂直視角、角的順序一致。
func test_footprint_matches_camera3d() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	add_child_autofree(viewport)
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	viewport.add_child(camera)
	camera.current = true
	for pitch: float in [40.0, 55.0, 70.0]:
		var pitch_rad: float = deg_to_rad(pitch)
		camera.position = Vector3(0.0, sin(pitch_rad), cos(pitch_rad)) * 40.0
		camera.look_at(Vector3.ZERO, Vector3.UP)
		var expected: PackedVector2Array = CameraMath.footprint(pitch, 40.0, FOV, ASPECT)
		var size: Vector2 = Vector2(VIEWPORT_SIZE)
		var corners: Array[Vector2] = [
			Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size
		]
		for index: int in range(4):
			var origin: Vector3 = camera.project_ray_origin(corners[index])
			var direction: Vector3 = camera.project_ray_normal(corners[index])
			var hit: Vector3 = origin + direction * (-origin.y / direction.y)
			assert_almost_eq(hit.x, expected[index].x, 0.05, "%s° 第 %d 角 x" % [pitch, index])
			assert_almost_eq(hit.z, expected[index].y, 0.05, "%s° 第 %d 角 z" % [pitch, index])


func _half_width(hits: PackedVector2Array) -> float:
	var result: float = 0.0
	for hit: Vector2 in hits:
		result = maxf(result, absf(hit.x))
	return result


func _fits(hits: PackedVector2Array, limit: Vector2) -> bool:
	for hit: Vector2 in hits:
		if absf(hit.x) > limit.x or absf(hit.y) > limit.y:
			return false
	return true


func _half() -> Vector2:
	return ViewFrame.half_from(GameData.get_balance_section("camera"))


## 生怪帶離邏輯視野的距離：鏡頭照到的地面不能超過這裡。
func _margin() -> float:
	return float(GameData.get_balance_section("spawner")["view_margin"])
