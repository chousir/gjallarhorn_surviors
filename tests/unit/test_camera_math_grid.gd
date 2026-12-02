extends GutTest
## 環繞鏡頭在所有允許的姿勢下，畫面照到的地面都在邏輯視野 + 生怪邊距之內（剛生的怪不會入鏡）。
## 用真的 FollowCamera（1600×900 的 SubViewport、16:9）把四個畫面角射到地面，再用和 Arena.view_frame
## 一樣的 ViewFrame（同一個焦點與 yaw）換回局部座標比對：同時驗證距離上限與 yaw 的轉向一致。
## 範圍與邏輯視野讀現行資料（凍結快照沒有俯角與距離的範圍欄位）。

const VIEWPORT_SIZE: Vector2i = Vector2i(1600, 900)
const BOUNDS: Rect2 = Rect2(-200.0, -200.0, 400.0, 400.0)
## 不在原點的焦點：pivot 的換算也要對。
const FOCUS: Vector2 = Vector2(37.0, -12.0)
const YAW_STEP_DEG: float = 15.0
const PITCH_STEP_DEG: float = 1.0
const DISTANCE_STEP: float = 1.0
## 距離上限時角落剛好落在邊界上（ViewFrame.contains 不含右、下兩邊），放一點寬容。
const SLACK: float = 1e-3


func test_footprint_stays_inside_the_logic_view_for_every_pose() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	add_child_autofree(viewport)
	var camera: FollowCamera = FollowCamera.new()
	viewport.add_child(camera)
	camera.current = true
	var config: Dictionary = GameData.get_balance_section("camera")
	var margin: float = float(GameData.get_balance_section("spawner")["view_margin"])
	camera.configure(config, BOUNDS, margin)
	camera.snap_to(FOCUS)
	var half: Vector2 = CameraMath.logic_half(
		ViewFrame.half_from(config),
		camera.pitch_deg,
		camera.distance,
		camera.fov,
		float(VIEWPORT_SIZE.x) / VIEWPORT_SIZE.y,
		margin
	)
	assert_eq(half, ViewFrame.half_from(config), "16:9 時邏輯視野就是 logic_view_half")
	var pitches: Vector2 = camera.pitch_range()
	var distances: Vector2 = camera.distance_range()
	var poses: int = 0
	var failures: PackedStringArray = []
	var pitch: float = pitches.x
	while pitch <= pitches.y + 1e-6:
		for wanted: float in _distances(distances):
			for step: int in range(int(360.0 / YAW_STEP_DEG)):
				var yaw: float = deg_to_rad(step * YAW_STEP_DEG)
				camera.set_pose(yaw, pitch, wanted)
				var frame: ViewFrame = ViewFrame.around(FOCUS, half, camera.yaw).grown(
					margin + SLACK
				)
				var corners: PackedVector2Array = camera.ground_corners()
				poses += 1
				if corners.size() != 4:
					failures.append(
						"%.0f° %.1f 公尺 yaw %.0f°：照不到地面" % [pitch, wanted, step * YAW_STEP_DEG]
					)
					continue
				for corner: Vector2 in corners:
					if not frame.contains(corner):
						failures.append(
							(
								"%.0f° %.1f 公尺（實際 %.2f）yaw %.0f°：%s 在外（局部 %s）"
								% [
									pitch,
									wanted,
									camera.distance,
									step * YAW_STEP_DEG,
									corner,
									frame.to_local(corner) - FOCUS
								]
							)
						)
		pitch += PITCH_STEP_DEG
	gut.p("檢查 %d 種姿勢" % poses)
	assert_gt(poses, 5000, "格子有走完")
	assert_eq(failures.size(), 0, "地面範圍都在邏輯視野 + 邊距內：%s" % "; ".join(failures.slice(0, 5)))


## 使用者距離 24、25……到 45（實際距離另受俯角的上限限制，所以 45 也代表「拉到上限」）。
func _distances(limits: Vector2) -> PackedFloat32Array:
	var result: PackedFloat32Array = []
	var value: float = limits.x
	while value < limits.y:
		result.append(value)
		value += DISTANCE_STEP
	result.append(limits.y)
	return result
