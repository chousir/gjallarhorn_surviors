extends GutTest
## data/*.json 的欄位驗證（04-architecture.md 第 9 節）：必要欄位、ID 唯一、數值合理。
## 每新增一種資料檔，就在這裡補上它的驗證。

const MAP_ID_PREFIX: String = "map_"
const SHAPES: Array[String] = ["box", "cylinder"]


func _assert_positive(section: Dictionary, key: String, label: String) -> void:
	assert_true(section.has(key), "%s 有欄位 %s" % [label, key])
	assert_gt(float(section.get(key, 0.0)), 0.0, "%s.%s 為正數" % [label, key])


func _is_pair(value: Variant) -> bool:
	if not value is Array or (value as Array).size() != 2:
		return false
	var pair: Array = value
	return (pair[0] is float or pair[0] is int) and (pair[1] is float or pair[1] is int)


func test_balance_player() -> void:
	var player: Dictionary = GameData.get_balance_section("player")
	for key: String in ["move_speed", "radius", "turn_rate"]:
		_assert_positive(player, key, "balance.player")


func test_balance_camera() -> void:
	var camera: Dictionary = GameData.get_balance_section("camera")
	for key: String in ["pitch_deg", "fov_deg", "distance", "follow_rate"]:
		_assert_positive(camera, key, "balance.camera")
	assert_lt(float(camera.get("pitch_deg", 0.0)), 90.0, "俯角小於 90 度")
	assert_true(camera.has("edge_margin"), "balance.camera 有欄位 edge_margin")
	assert_gte(float(camera.get("edge_margin", -1.0)), 0.0, "edge_margin 不為負")
	# 視角的一半要小於俯角，畫面上緣才照得到地面（鏡頭夾限需要）。
	assert_lt(
		float(camera.get("fov_deg", 0.0)) * 0.5, float(camera.get("pitch_deg", 0.0)), "畫面上緣照得到地面"
	)


func test_balance_navigation() -> void:
	var navigation: Dictionary = GameData.get_balance_section("navigation")
	for key: String in ["grid_margin", "stuck_time", "stuck_progress_ratio"]:
		_assert_positive(navigation, key, "balance.navigation")
	assert_lt(float(navigation.get("stuck_progress_ratio", 1.0)), 1.0, "卡住判定比例小於 1")


func test_maps_have_ids_matching_file_names() -> void:
	var files: PackedStringArray = GameData.list_json_files(GameData.MAPS_DIR)
	assert_gt(files.size(), 0, "至少有一張地圖")
	var seen: Dictionary[String, bool] = {}
	for path: String in files:
		var data: Dictionary = GameData.load_json_dictionary(path)
		var map_id: String = str(data.get("id", ""))
		assert_eq(map_id, path.get_file().get_basename(), "地圖 ID 與檔名一致：%s" % path)
		assert_true(map_id.begins_with(MAP_ID_PREFIX), "地圖 ID 以 map_ 開頭：%s" % map_id)
		assert_false(seen.has(map_id), "地圖 ID 不重複：%s" % map_id)
		seen[map_id] = true


func test_map_layouts() -> void:
	for map_id: String in GameData.maps:
		_check_layout(map_id, GameData.get_map(map_id).get("layout", {}))


func _check_layout(map_id: String, layout: Dictionary) -> void:
	var bounds: Dictionary = layout.get("bounds", {})
	assert_true(_is_pair(bounds.get("min")) and _is_pair(bounds.get("max")), "%s 有邊界" % map_id)
	_assert_positive(layout, "cell_size", map_id)
	assert_true(_is_pair(layout.get("spawn")), "%s 有出生點" % map_id)
	var obstacles: Array = layout.get("obstacles", [])
	for index: int in obstacles.size():
		_check_obstacle("%s 障礙物 #%d" % [map_id, index], obstacles[index])
	var map: ArenaMap = ArenaMap.from_layout(layout)
	assert_true(map.bounds.has_area(), "%s 邊界有面積" % map_id)
	var radius: float = float(GameData.get_balance_section("player").get("radius", 0.0))
	assert_false(map.overlaps_circle(map.spawn, radius), "%s 出生點沒有被擋住" % map_id)


func _check_obstacle(label: String, obstacle: Dictionary) -> void:
	var shape: String = str(obstacle.get("shape", ""))
	assert_has(SHAPES, shape, "%s 的形狀合法" % label)
	assert_true(_is_pair(obstacle.get("center")), "%s 有中心點" % label)
	_assert_positive(obstacle, "height", label)
	if shape == "box":
		var size: Variant = obstacle.get("size")
		assert_true(_is_pair(size), "%s 有尺寸" % label)
		if _is_pair(size):
			assert_gt(float(size[0]), 0.0, "%s 寬度為正" % label)
			assert_gt(float(size[1]), 0.0, "%s 深度為正" % label)
	elif shape == "cylinder":
		_assert_positive(obstacle, "radius", label)
