extends GutTest
## 閘門：號角低鳴的時間軸（M-47、SX-42；03-formulas.md 第 19 節「事件」）。每張有災主的地圖，
## 用現行資料的 events.defense.windows 算出的每個時間窗都不是空的，而且整段都離頭目（含災主）登場
## 至少 boss_clearance 秒、在災主之前；相鄰兩個窗的間隔至少 events.global_gap 秒（不必再往後推）。


## 一張地圖的問題清單（空的 = 通過）。bosses：[{time, calamity}]。
static func horn_problems(
	windows: Array[Vector2], bosses: Array, clearance: float, gap: float
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var times: PackedFloat32Array = []
	var calamity_at: float = INF
	for boss: Variant in bosses:
		if not boss is Dictionary:
			continue
		var at: float = float((boss as Dictionary).get("time", INF))
		times.append(at)
		if bool((boss as Dictionary).get("calamity", false)):
			calamity_at = minf(calamity_at, at)
	if windows.is_empty():
		problems.append("沒有時間窗")
	var segments: Array[Vector2] = EventSchedule.safe_segments(times, calamity_at, clearance)
	var previous_end: float = -INF
	for window: Vector2 in windows:
		var ranges: Array[Vector2] = EventSchedule.window_ranges(window, segments, calamity_at)
		if ranges.is_empty():
			problems.append("時間窗 %s 排不進去" % window)
			continue
		for range_value: Vector2 in ranges:
			if range_value.y >= calamity_at:
				problems.append("時間窗 %s 到了災主之後（%s）" % [window, range_value])
			for at: float in times:
				if range_value.x < at + clearance and range_value.y > at - clearance:
					problems.append(
						"時間窗 %s 的 %s 離頭目（%.0f 秒）不到 %.0f 秒" % [window, range_value, at, clearance]
					)
		if ranges[0].x - previous_end < gap:
			problems.append("時間窗 %s 和前一個不到 %.0f 秒" % [window, gap])
		previous_end = ranges[ranges.size() - 1].y
	return problems


func test_self_check() -> void:
	var bosses: Array = [
		{"time": 150.0},
		{"time": 300.0},
		{"time": 450.0},
		{"time": 600.0},
		{"time": 720.0, "calamity": true}
	]
	var good: Array[Vector2] = [Vector2(90, 135), Vector2(285, 330), Vector2(480, 525)]
	assert_eq(horn_problems(good, bosses, 40.0, 35.0), PackedStringArray(), "規劃書的三個窗")
	var empty: Array[Vector2] = []
	assert_eq(horn_problems(empty, bosses, 40.0, 35.0).size(), 1, "沒有窗")
	var late: Array[Vector2] = [Vector2(800, 830)]
	assert_gt(horn_problems(late, bosses, 40.0, 35.0).size(), 0, "災主之後排不進去")
	var crowded: Array[Vector2] = [Vector2(90, 100), Vector2(101, 105)]
	assert_gt(horn_problems(crowded, bosses, 40.0, 35.0).size(), 0, "兩個窗太近")
	var wide_clearance: Array[Vector2] = [Vector2(90, 135)]
	assert_gt(
		(
			horn_problems(
				wide_clearance, [{"time": 100.0}, {"time": 130.0, "calamity": true}], 100.0, 35.0
			)
			. size()
		),
		0,
		"整張圖都不安全"
	)


func test_maps_have_horn_windows() -> void:
	var events: Dictionary = GameData.get_balance_section("events")
	var defense: Dictionary = events.get("defense", {})
	var windows: Array[Vector2] = EventSchedule.read_windows(defense.get("windows", []))
	var checked: int = 0
	for map_id: String in GameData.maps:
		var bosses: Variant = GameData.get_map(map_id).get("bosses", [])
		if not bosses is Array or not _has_calamity(bosses):
			continue
		checked += 1
		assert_eq(
			horn_problems(
				windows,
				bosses,
				float(defense.get("boss_clearance", 0.0)),
				float(events.get("global_gap", 0.0))
			),
			PackedStringArray(),
			map_id
		)
	assert_gte(checked, 2, "兩張正式地圖都檢查到")


static func _has_calamity(bosses: Array) -> bool:
	for boss: Variant in bosses:
		if boss is Dictionary and bool((boss as Dictionary).get("calamity", false)):
			return true
	return false
