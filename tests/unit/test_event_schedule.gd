extends GutTest
## 事件時間軸（EventSchedule，M-47、SX-42；03-formulas.md 第 19 節「事件」）：安全時段、時間窗的切與平移、
## 全域冷卻、往後推。向量是規劃書 phase-06o 的號角時間：1:30～1:50、5:40～6:25、8:10～8:45。

const ASHEN_BOSSES: PackedFloat32Array = [150.0, 300.0, 450.0, 600.0, 720.0]
const DEEPS_BOSSES: PackedFloat32Array = [150.0, 300.0, 450.0, 600.0, 840.0]
const CLEARANCE: float = 40.0
const GAP: float = 35.0


func _windows() -> Array[Vector2]:
	return [Vector2(90.0, 135.0), Vector2(285.0, 330.0), Vector2(480.0, 525.0)]


func test_safe_segments_cut_around_bosses() -> void:
	var segments: Array[Vector2] = EventSchedule.safe_segments(ASHEN_BOSSES, 720.0, CLEARANCE)
	var expected: Array[Vector2] = [
		Vector2(0, 110), Vector2(190, 260), Vector2(340, 410), Vector2(490, 560), Vector2(640, 680)
	]
	assert_eq(segments, expected, "灰燼邊疆：災主 12:00 之前扣掉每個頭目前後 40 秒")
	var deeps: Array[Vector2] = EventSchedule.safe_segments(DEEPS_BOSSES, 840.0, CLEARANCE)
	assert_eq(deeps[deeps.size() - 1], Vector2(640, 800), "尼達維勒深淵：災主 14:00")
	var none: Array[Vector2] = EventSchedule.safe_segments(PackedFloat32Array(), INF, CLEARANCE)
	assert_eq(none.size(), 1, "沒有頭目：一整段")
	assert_eq(none[0].y, INF, "沒有災主：到無限遠")


func test_exact_clearance_is_safe() -> void:
	var segments: Array[Vector2] = EventSchedule.safe_segments(ASHEN_BOSSES, 720.0, CLEARANCE)
	assert_true(EventSchedule.is_safe(110.0, segments), "剛好差 40 秒算安全")
	assert_false(EventSchedule.is_safe(110.5, segments), "差不到 40 秒")
	assert_false(EventSchedule.is_safe(700.0, segments), "災主前 40 秒內")
	assert_false(EventSchedule.is_safe(730.0, segments), "災主戰期間")


func test_plan_vectors_on_both_maps() -> void:
	var expected: Array[Vector2] = [Vector2(90, 110), Vector2(340, 385), Vector2(490, 525)]
	for bosses: PackedFloat32Array in [ASHEN_BOSSES, DEEPS_BOSSES]:
		var segments: Array[Vector2] = EventSchedule.safe_segments(
			bosses, bosses[bosses.size() - 1], CLEARANCE
		)
		var windows: Array[Vector2] = _windows()
		for k: int in windows.size():
			var ranges: Array[Vector2] = EventSchedule.window_ranges(windows[k], segments)
			assert_eq(ranges, [expected[k]] as Array[Vector2], "第 %d 個窗" % (k + 1))


func test_blocked_window_slides_to_nearest_side() -> void:
	var segments: Array[Vector2] = [Vector2(0, 100), Vector2(300, 400)]
	assert_eq(
		EventSchedule.window_ranges(Vector2(110, 150), segments),
		[Vector2(60, 100)] as Array[Vector2],
		"前面的時段比較近：往前平移，長度不變"
	)
	assert_eq(
		EventSchedule.window_ranges(Vector2(250, 290), segments),
		[Vector2(300, 340)] as Array[Vector2],
		"後面的時段比較近：往後平移"
	)
	assert_eq(
		EventSchedule.window_ranges(Vector2(150, 250), segments),
		[Vector2(300, 400)] as Array[Vector2],
		"一樣近時往後"
	)
	var narrow: Array[Vector2] = [Vector2(0, 100), Vector2(300, 310)]
	assert_eq(
		EventSchedule.window_ranges(Vector2(250, 290), narrow),
		[Vector2(300, 310)] as Array[Vector2],
		"平移後超出時段的部分切掉"
	)
	var empty: Array[Vector2] = []
	assert_true(EventSchedule.window_ranges(Vector2(0, 10), empty).is_empty(), "沒有安全時段")
	assert_true(
		EventSchedule.window_ranges(Vector2(800, 830), segments, 720.0).is_empty(),
		"窗在災主之後：跳過，不往前平移"
	)


func test_next_free_pushes_past_gap_and_unsafe_time() -> void:
	var segments: Array[Vector2] = EventSchedule.safe_segments(ASHEN_BOSSES, 720.0, CLEARANCE)
	assert_eq(EventSchedule.next_free(100.0, segments, PackedFloat32Array(), GAP), 100.0, "不動")
	assert_eq(
		EventSchedule.next_free(100.0, segments, PackedFloat32Array([90.0]), GAP),
		190.0,
		"推到 125 落在頭目前後，再推到下一個安全時段的開頭"
	)
	assert_eq(
		EventSchedule.next_free(200.0, segments, PackedFloat32Array([180.0]), GAP),
		215.0,
		"和已排的事件隔 35 秒"
	)
	assert_eq(EventSchedule.next_free(690.0, segments, PackedFloat32Array(), GAP), INF, "災主之前沒地方了")


func test_plan_is_reproducible_and_inside_ranges() -> void:
	var segments: Array[Vector2] = EventSchedule.safe_segments(ASHEN_BOSSES, 720.0, CLEARANCE)
	var expected: Array[Vector2] = [Vector2(90, 110), Vector2(340, 385), Vector2(490, 525)]
	for seed_value: int in [1, 2, 3, 20261211]:
		var times: PackedFloat32Array = EventSchedule.plan(
			_windows(), segments, PackedFloat32Array(), GAP, Rng.new(seed_value)
		)
		var again: PackedFloat32Array = EventSchedule.plan(
			_windows(), segments, PackedFloat32Array(), GAP, Rng.new(seed_value)
		)
		assert_eq(times, again, "同一個種子結果相同")
		assert_eq(times.size(), 3, "三支號角")
		for k: int in times.size():
			assert_between(
				times[k], expected[k].x, expected[k].y, "種子 %d 第 %d 支" % [seed_value, k + 1]
			)


func test_plan_respects_taken_events() -> void:
	var segments: Array[Vector2] = EventSchedule.safe_segments(ASHEN_BOSSES, 720.0, CLEARANCE)
	var taken: PackedFloat32Array = [95.0]
	var windows: Array[Vector2] = [Vector2(90.0, 100.0)]
	var times: PackedFloat32Array = EventSchedule.plan(windows, segments, taken, GAP, Rng.new(7))
	assert_eq(times, PackedFloat32Array([190.0]), "撞到別的事件就往後推（推過頭目前後再推）")
	assert_eq(taken, PackedFloat32Array([95.0]), "不改動傳進來的 taken")


func test_plan_skips_windows_after_calamity() -> void:
	var segments: Array[Vector2] = EventSchedule.safe_segments(ASHEN_BOSSES, 720.0, CLEARANCE)
	var windows: Array[Vector2] = [
		Vector2(670.0, 680.0), Vector2(675.0, 680.0), Vector2(730.0, 760.0)
	]
	var times: PackedFloat32Array = EventSchedule.plan(
		windows, segments, PackedFloat32Array(), GAP, Rng.new(3), 720.0
	)
	assert_eq(times.size(), 1, "第二個推過災主就不排；第三個在災主戰期間")


func test_read_windows_skips_bad_entries() -> void:
	var windows: Array[Vector2] = EventSchedule.read_windows([[1, 2], [3], "x", [4.0, 5.0]])
	assert_eq(windows, [Vector2(1, 2), Vector2(4, 5)] as Array[Vector2], "只留兩個數字的")
	assert_true(EventSchedule.read_windows(null).is_empty(), "不是陣列")
