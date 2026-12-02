extends GutTest
## ViewFrame：邏輯視野的換算。yaw 0 逐位元恆等；來回換算；方向慣例（yaw 90° 時畫面上方是 −X）。

## 任意的半寬（換算和實際的邏輯視野無關）。
const HALF: Vector2 = Vector2(20.0, 11.0)
const PIVOT: Vector2 = Vector2(13.37, -42.125)
## 不是整數、會在加減時遺失位元的點，都在 pivot 附近的生怪範圍內（Vector2 是 32 位元浮點，
## 離 pivot 兩百公尺時來回誤差會到 2e-5）。
const ODD_POINTS: Array[Vector2] = [
	Vector2(0.1, 0.2),
	Vector2(-23.456789, -18.7654321),
	Vector2(1e-7, -3.3333333),
	Vector2(77.7, 0.3)
]


func test_yaw_zero_is_identity() -> void:
	var frame: ViewFrame = ViewFrame.around(PIVOT, HALF)
	for point: Vector2 in ODD_POINTS:
		assert_true(frame.to_world(point) == point, "to_world 原值：%s" % point)
		assert_true(frame.to_local(point) == point, "to_local 原值：%s" % point)
		assert_eq(frame.contains(point), frame.rect.has_point(point), "contains 同 Rect2：%s" % point)
	var expected: Rect2 = Rect2(PIVOT - HALF, HALF * 2.0)
	assert_true(frame.rect == expected, "around 的矩形和原本的寫法相同")
	assert_true(frame.aabb() == expected, "aabb 就是 rect")
	assert_true(frame.grown(3.0).aabb() == expected.grow(3.0), "grown 同 Rect2.grow")


func test_round_trip() -> void:
	for yaw_deg: float in [37.0, 90.0, 180.0, -125.0, 359.0]:
		var frame: ViewFrame = ViewFrame.around(PIVOT, HALF, deg_to_rad(yaw_deg))
		for point: Vector2 in ODD_POINTS:
			var back: Vector2 = frame.to_local(frame.to_world(point))
			assert_lt(back.distance_to(point), 1e-5, "%s° 來回：%s" % [yaw_deg, point])
			assert_almost_eq(
				frame.to_world(point).distance_to(PIVOT),
				point.distance_to(PIVOT),
				1e-4,
				"繞 pivot 轉"
			)


## 第 3.4 節：鏡頭偏移 (cos p·sin ψ, sin p, cos p·cos ψ)，畫面上方 = (0, −1).rotated(−ψ)。
func test_sign_convention() -> void:
	var frame: ViewFrame = ViewFrame.around(PIVOT, HALF, deg_to_rad(90.0))
	var up: Vector2 = frame.to_world(PIVOT + Vector2(0.0, -10.0))
	assert_lt(up.distance_to(PIVOT + Vector2(-10.0, 0.0)), 1e-4, "yaw 90°：畫面上方是 −X")
	var right: Vector2 = frame.to_world(PIVOT + Vector2(10.0, 0.0))
	assert_lt(right.distance_to(PIVOT + Vector2(0.0, -10.0)), 1e-4, "yaw 90°：畫面右方是 −Z")


func test_contains_follows_rotation() -> void:
	var frame: ViewFrame = ViewFrame.around(PIVOT, HALF, deg_to_rad(90.0))
	# 轉 90° 後視野在世界上是 22 寬、40 高。
	assert_true(frame.contains(PIVOT + Vector2(0.0, 18.0)), "沿 Z 18 公尺在內")
	assert_false(frame.contains(PIVOT + Vector2(18.0, 0.0)), "沿 X 18 公尺在外")
	assert_true(frame.grown(8.0).contains(PIVOT + Vector2(18.0, 0.0)), "外推 8 公尺後在內")


func test_aabb_covers_rotated_rect() -> void:
	var frame: ViewFrame = ViewFrame.around(PIVOT, HALF, deg_to_rad(90.0))
	var box: Rect2 = frame.aabb()
	assert_almost_eq(box.size.x, 22.0, 1e-4, "轉 90° 寬高對調")
	assert_almost_eq(box.size.y, 40.0, 1e-4, "轉 90° 寬高對調")
	var tilted: ViewFrame = ViewFrame.around(PIVOT, HALF, deg_to_rad(37.0))
	var tilted_box: Rect2 = tilted.aabb().grow(1e-4)
	for corner: Vector2 in [
		tilted.rect.position,
		tilted.rect.end,
		Vector2(tilted.rect.position.x, tilted.rect.end.y),
		Vector2(tilted.rect.end.x, tilted.rect.position.y),
	]:
		assert_true(tilted_box.has_point(tilted.to_world(corner)), "外接矩形包住四個角")


func test_half_from_camera_config() -> void:
	assert_eq(ViewFrame.half_from({"logic_view_half": [30.0, 12.5]}), Vector2(30.0, 12.5))
	var live: Vector2 = ViewFrame.half_from(GameData.get_balance_section("camera"))
	assert_gt(live.x, 0.0, "現行資料有邏輯視野")
	assert_gt(live.y, 0.0, "現行資料有邏輯視野")
