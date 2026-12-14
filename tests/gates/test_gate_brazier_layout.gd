extends GutTest
## 閘門：古代火盆的開局擺放（M-47.2、SX-42；03-formulas.md 第 19 節「事件」）。每張有災主的地圖，用現行資料的
## events.brazier 與遊戲同一個 BrazierLayout.layout（界內、不壓障礙物、從出生點走得到、不在礦車軌道上），
## 幾個種子都放得下 count 座，兩兩至少 spacing_floor、離出生點至少 spawn_distance。

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6, 7, 8]


## 一張地圖、一個種子的問題清單（空的 = 通過）。
static func layout_problems(
	map: ArenaMap, config: Dictionary, seed_value: int
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var count: int = int(config.get("count", 0))
	var points: PackedVector2Array = BrazierLayout.layout(map, config, Rng.new(seed_value))
	if points.size() < count:
		problems.append("種子 %d 只放得下 %d／%d 座" % [seed_value, points.size(), count])
	var spacing_floor: float = float(config.get("spacing_floor", 0.0))
	if points.size() > 1 and BrazierLayout.min_gap(points) < spacing_floor - 1e-3:
		problems.append(
			"種子 %d 的間距 %.1f 小於 %.1f" % [seed_value, BrazierLayout.min_gap(points), spacing_floor]
		)
	var spawn_distance: float = float(config.get("spawn_distance", 0.0))
	for point: Vector2 in points:
		if point.distance_to(map.spawn) < spawn_distance:
			problems.append("種子 %d 的 %s 離出生點太近" % [seed_value, point])
	return problems


func test_maps_fit_all_braziers() -> void:
	var config: Dictionary = GameData.get_balance_section("events").get("brazier", {})
	assert_gt(int(config.get("count", 0)), 0, "有火盆")
	var checked: int = 0
	for map_id: String in GameData.maps:
		var map_data: Dictionary = GameData.get_map(map_id)
		if not _has_calamity(map_data):
			continue
		checked += 1
		var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
		for seed_value: int in SEEDS:
			var problems: PackedStringArray = layout_problems(map, config, seed_value)
			assert_true(problems.is_empty(), "%s：%s" % [map_id, "；".join(problems)])
	assert_gte(checked, 2, "至少檢查兩張有災主的地圖")


## 自我檢查：擠不下的地圖要被抓到。
func test_gate_catches_crowded_map() -> void:
	var map: ArenaMap = ArenaMap.from_layout(
		{"bounds": {"min": [-20, -20], "max": [20, 20]}, "spawn": [0, 0]}
	)
	var config: Dictionary = {
		"count": 6,
		"min_spacing": 32.0,
		"spacing_floor": 24.0,
		"spacing_step": 2.0,
		"spawn_distance": 10.0,
		"placement_attempts": 50,
		"clearance": 1.5,
	}
	assert_false(layout_problems(map, config, 1).is_empty(), "40 公尺見方放不下 6 座")


static func _has_calamity(map_data: Dictionary) -> bool:
	for boss: Variant in map_data.get("bosses", []):
		if boss is Dictionary and bool((boss as Dictionary).get("calamity", false)):
			return true
	return false
