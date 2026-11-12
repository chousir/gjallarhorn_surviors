extends GutTest
## game/camera/follow_camera.gd：焦點夾限（畫面不超出地圖）。

## 畫面範圍：焦點左右各 19、上方 14、下方 10（透視下前後不對稱）。
const EXTENTS: Rect2 = Rect2(-19.0, -14.0, 38.0, 24.0)
const BOUNDS: Rect2 = Rect2(-100.0, -100.0, 200.0, 200.0)


func test_focus_inside_is_unchanged() -> void:
	var point: Vector2 = Vector2(10.0, -20.0)
	assert_eq(FollowCamera.clamp_focus(point, EXTENTS, BOUNDS), point, "地圖中央不夾限")


func test_focus_is_clamped_at_edges() -> void:
	var clamped: Vector2 = FollowCamera.clamp_focus(Vector2(99.0, 99.0), EXTENTS, BOUNDS)
	assert_eq(clamped, Vector2(81.0, 90.0), "右下角：畫面右緣與下緣停在地圖邊界")
	var other: Vector2 = FollowCamera.clamp_focus(Vector2(-99.0, -99.0), EXTENTS, BOUNDS)
	assert_eq(other, Vector2(-81.0, -86.0), "左上角：上方看得比較遠，夾得比較多")


func test_map_narrower_than_view_is_centered() -> void:
	var narrow: Rect2 = Rect2(-10.0, -100.0, 20.0, 200.0)
	var clamped: Vector2 = FollowCamera.clamp_focus(Vector2(8.0, 0.0), EXTENTS, narrow)
	assert_eq(clamped.x, 0.0, "地圖比畫面窄時置中")
	assert_eq(clamped.y, 0.0, "另一軸照常")


func test_facing_to_yaw_points_forward() -> void:
	# 節點的前方是 -Z；旋轉後前方應指向朝向。
	var directions: Array[Vector2] = [
		Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-0.6, 0.8)
	]
	for facing: Vector2 in directions:
		var basis: Basis = Basis(Vector3.UP, Arena.facing_to_yaw(facing))
		var forward: Vector3 = basis * Vector3.FORWARD
		assert_almost_eq(
			Vector2(forward.x, forward.z), facing, Vector2(0.001, 0.001), "朝向 %s" % facing
		)
