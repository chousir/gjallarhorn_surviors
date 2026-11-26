extends GutTest
## 地圖規範（core/map_rules.gd、04-architecture.md 第 9 節）。
## data/world/maps/ 中沒有標 "rules_exempt": true 的地圖都要通過三條規則；規則本身用小地圖驗證
## （一張合格、每條規則各一張不合格）。規則 2 的門檻每張地圖可以在地圖檔的 rules 自己設
## （max_detour_p95、max_detour；沒寫時用下面的預設：礦坑要有死路與袋狀空間，放寬到 2.6／4.0）。

## 規則 2：相距 10～40 單位的點對，路徑 ÷ 直線的第 95 百分位與最大值（預設；地圖檔的 rules 可以改）。
const PAIR_DISTANCE: Vector2 = Vector2(10.0, 40.0)
const MAX_P95_RATIO: float = 2.0
const MAX_RATIO: float = 3.0
## 25 個起點 × 每個 20 個終點 = 500 組。
const SOURCES: int = 25
const PER_SOURCE: int = 20
## 規則 3：縫隙不是 0 就是至少這麼寬（最大怪物直徑的兩倍）。
const MIN_GAP: float = 3.0
const SEED: int = 4242


func _agent_radius() -> float:
	var largest: float = 0.0
	for monster: Dictionary in GameData.map_monsters("map_test_arena"):
		largest = maxf(largest, float(monster.get("radius", 0.0)))
	return largest + float(GameData.get_balance_section("enemies").get("flow_margin", 0.0))


func _map(obstacles: Array, half: float = 30.0) -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-half, -half], "max": [half, half]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": obstacles,
			}
		)
	)


func _box(center: Vector2, size: Vector2) -> Dictionary:
	return {"shape": "box", "center": [center.x, center.y], "size": [size.x, size.y], "height": 3.0}


func _cylinder(center: Vector2, radius: float) -> Dictionary:
	return {"shape": "cylinder", "center": [center.x, center.y], "radius": radius, "height": 3.0}


## 回傳 [第 95 百分位, 最大值]。
func _ratio_stats(map: ArenaMap) -> Vector2:
	var ratios: PackedFloat32Array = MapRules.detour_ratios(
		map, _agent_radius(), Rng.new(SEED), SOURCES, PER_SOURCE, PAIR_DISTANCE
	)
	assert_eq(ratios.size(), SOURCES * PER_SOURCE, "取到 %d 組點" % (SOURCES * PER_SOURCE))
	ratios.sort()
	return Vector2(ratios[int(ratios.size() * 0.95)], ratios[ratios.size() - 1])


## 地圖檔的 rules 裡的規則 2 門檻：[第 95 百分位, 最大值]。
static func detour_limits(map_data: Dictionary) -> Vector2:
	var rules: Dictionary = map_data.get("rules", {})
	return Vector2(
		float(rules.get("max_detour_p95", MAX_P95_RATIO)), float(rules.get("max_detour", MAX_RATIO))
	)


## 三條規則都檢查；回傳不合格的描述（空 = 合格）。limits：規則 2 的 [第 95 百分位, 最大值]。
func _violations(
	map: ArenaMap, limits: Vector2 = Vector2(MAX_P95_RATIO, MAX_RATIO)
) -> PackedStringArray:
	var result: PackedStringArray = []
	var cut_off: int = MapRules.disconnected_cells(map, _agent_radius())
	if cut_off > 0:
		result.append("有 %d 格可行走格與主要區域不連通" % cut_off)
	var stats: Vector2 = _ratio_stats(map)
	if stats.x > limits.x or stats.y > limits.y:
		result.append(
			"路徑 ÷ 直線：第 95 百分位 %.2f、最大 %.2f（門檻 %.2f／%.2f）" % [stats.x, stats.y, limits.x, limits.y]
		)
	var gaps: PackedStringArray = MapRules.narrow_gaps(map, MIN_GAP)
	if not gaps.is_empty():
		result.append("縫隙太窄：%s" % ", ".join(gaps))
	return result


func test_data_maps_follow_rules() -> void:
	var exempt: int = 0
	var checked: int = 0
	for map_id: String in GameData.maps:
		var data: Dictionary = GameData.maps[map_id]
		if bool(data.get("rules_exempt", false)):
			exempt += 1
			continue
		checked += 1
		var map: ArenaMap = ArenaMap.from_layout(data.get("layout", {}))
		var limits: Vector2 = detour_limits(data)
		var problems: PackedStringArray = _violations(map, limits)
		var stats: Vector2 = _ratio_stats(map)
		gut.p(
			(
				"%s：路徑 ÷ 直線 第 95 百分位 %.2f、最大 %.2f（門檻 %.2f／%.2f）"
				% [map_id, stats.x, stats.y, limits.x, limits.y]
			)
		)
		assert_eq(problems.size(), 0, "%s 符合地圖規範：%s" % [map_id, "; ".join(problems)])
	assert_true(
		bool(GameData.get_map("map_test_arena").get("rules_exempt", false)), "測試地圖（長牆是測試用的）標為豁免"
	)
	gut.p("地圖規範：檢查 %d 張、豁免 %d 張" % [checked, exempt])


## 規則 2 的門檻：沒寫 rules 的地圖用預設，礦坑放寬（死路與袋狀空間）；灰燼原野維持預設。
func test_detour_limits_per_map() -> void:
	assert_eq(detour_limits({}), Vector2(MAX_P95_RATIO, MAX_RATIO), "沒寫時用預設 2.0／3.0")
	assert_eq(
		detour_limits({"rules": {"max_detour_p95": 2.6, "max_detour": 4.0}}),
		Vector2(2.6, 4.0),
		"地圖檔自己設"
	)
	assert_eq(
		detour_limits(GameData.get_map("map_nidavellir_deeps")), Vector2(2.6, 4.0), "礦坑 2.6／4.0"
	)
	assert_eq(
		detour_limits(GameData.get_map("map_ashen_marches")),
		Vector2(MAX_P95_RATIO, MAX_RATIO),
		"灰燼原野維持原本的門檻"
	)


func test_open_map_with_scattered_props_passes() -> void:
	var map: ArenaMap = _map(
		[
			_box(Vector2(-10.0, -10.0), Vector2(3.0, 2.0)),
			_box(Vector2(-8.5, -10.0), Vector2(1.0, 4.0)),  # 與上一個相接（縫隙 0）
			_cylinder(Vector2(10.0, 8.0), 1.5),
			_cylinder(Vector2(14.5, 8.0), 1.5),  # 中心距 4.5 − 半徑和 3 = 縫隙 1.5
			_box(Vector2(0.0, 15.0), Vector2(6.0, 2.0)),
		]
	)
	# 第 4 個圓柱與第 3 個的縫隙是 1.5，用來確認規則 3 抓得到；合格版本把它拿掉。
	assert_eq(MapRules.narrow_gaps(map, MIN_GAP).size(), 1, "縫隙 1.5 的那一組被抓到")
	var good: ArenaMap = _map(
		[
			_box(Vector2(-10.0, -10.0), Vector2(3.0, 2.0)),
			_box(Vector2(-8.5, -10.0), Vector2(1.0, 4.0)),
			_cylinder(Vector2(10.0, 8.0), 1.5),
			_cylinder(Vector2(16.0, 8.0), 1.5),
			_box(Vector2(0.0, 15.0), Vector2(6.0, 2.0)),
		]
	)
	var problems: PackedStringArray = _violations(good)
	assert_eq(problems.size(), 0, "零散的小障礙物合格：%s" % "; ".join(problems))
	var stats: Vector2 = _ratio_stats(good)
	gut.p("合格地圖：路徑 ÷ 直線 第 95 百分位 %.2f、最大 %.2f" % [stats.x, stats.y])


func test_enclosed_room_is_disconnected() -> void:
	var map: ArenaMap = _map(
		[
			_box(Vector2(10.0, 5.0), Vector2(10.0, 1.0)),
			_box(Vector2(10.0, 15.0), Vector2(10.0, 1.0)),
			_box(Vector2(5.0, 10.0), Vector2(1.0, 11.0)),
			_box(Vector2(15.0, 10.0), Vector2(1.0, 11.0)),
		]
	)
	assert_gt(MapRules.disconnected_cells(map, _agent_radius()), 10, "封死的房間裡的格子不連通")
	assert_eq(MapRules.disconnected_cells(_map([]), _agent_radius()), 0, "空地全部連通")


func test_long_wall_breaks_detour_rule() -> void:
	# 從左邊界延伸到 x = 26 的長牆：牆兩側相距不遠的點要繞一大圈。
	var map: ArenaMap = _map([_box(Vector2(-2.0, 0.0), Vector2(56.0, 1.0))])
	assert_eq(MapRules.disconnected_cells(map, _agent_radius()), 0, "仍然連通")
	var stats: Vector2 = _ratio_stats(map)
	gut.p("長牆地圖：路徑 ÷ 直線 第 95 百分位 %.2f、最大 %.2f" % [stats.x, stats.y])
	assert_gt(stats.y, MAX_RATIO, "長牆造成的繞路超過上限（最大 %.2f）" % stats.y)


## 相接的方塊算同一個障礙物。L 形的牆拆成三塊時，同一面牆裡不相鄰的兩塊之間的「縫隙」
## 被第三塊填滿，不算窄縫；兩面不同的牆之間的窄縫照樣抓得到。
func test_touching_boxes_form_one_obstacle() -> void:
	var map: ArenaMap = _map(
		[
			_box(Vector2(0.0, 0.0), Vector2(6.0, 2.0)),  # 上橫：x −3～3、z −1～1
			_box(Vector2(-2.0, 2.0), Vector2(2.0, 2.0)),  # 左下：x −3～−1、z 1～3（接上橫）
			_box(Vector2(2.0, 2.0), Vector2(2.0, 2.0)),  # 右下：x 1～3、z 1～3（接上橫，與左下相隔 2）
		]
	)
	assert_eq(MapRules.narrow_gaps(map, MIN_GAP).size(), 0, "同一面牆裡的凹口不算窄縫")
	var apart: ArenaMap = _map(
		[
			_box(Vector2(-2.0, 2.0), Vector2(2.0, 2.0)),
			_box(Vector2(2.0, 2.0), Vector2(2.0, 2.0)),
		]
	)
	assert_eq(MapRules.narrow_gaps(apart, MIN_GAP).size(), 1, "沒有相連時，相隔 2 的兩塊是窄縫")


func test_shape_gap() -> void:
	var box_a: Dictionary = {"rect": Rect2(0.0, 0.0, 2.0, 2.0)}
	var box_b: Dictionary = {"rect": Rect2(3.5, 0.0, 2.0, 2.0)}
	var box_c: Dictionary = {"rect": Rect2(2.0, 1.0, 2.0, 2.0)}
	var box_d: Dictionary = {"rect": Rect2(5.0, 6.0, 1.0, 1.0)}
	var circle_a: Dictionary = {"center": Vector2(1.0, 5.0), "radius": 1.0}
	var circle_b: Dictionary = {"center": Vector2(4.0, 5.0), "radius": 1.0}
	assert_almost_eq(MapRules.shape_gap(box_a, box_b), 1.5, 0.001, "方塊與方塊：水平縫隙")
	assert_almost_eq(MapRules.shape_gap(box_a, box_c), 0.0, 0.001, "相接的方塊：0")
	assert_almost_eq(MapRules.shape_gap(box_a, box_d), 5.0, 0.001, "斜對角：3 × 4 → 5")
	assert_almost_eq(MapRules.shape_gap(box_a, circle_a), 2.0, 0.001, "方塊與圓柱")
	assert_almost_eq(
		MapRules.shape_gap(circle_b, box_a), sqrt(13.0) - 1.0, 0.001, "圓柱與方塊角落（到 (2, 2)）"
	)
	assert_almost_eq(MapRules.shape_gap(circle_a, circle_b), 1.0, 0.001, "圓柱與圓柱")
