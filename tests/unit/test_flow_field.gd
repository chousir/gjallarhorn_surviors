extends GutTest
## core/flow_field.gd：流場的距離圖、繞障方向、直視判定、分幀計算。

const AGENT_RADIUS: float = 0.75
const CONFIG: Dictionary = {"flow_radius": 60.0, "flow_interval": 0.2, "flow_cells_per_frame": 40}
const TARGET: Vector2 = Vector2(-10.5, 0.5)
const MAX_WALK: int = 400
const TOLERANCE: Vector2 = Vector2(0.001, 0.001)


## 40×40 的地圖：中間一道直牆（x 0～2、z −10～10），右下一根圓柱，右上一個四面封死的小房間。
func _make_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [-10.0, 0.0],
				"obstacles":
				[
					{"shape": "box", "center": [1.0, 0.0], "size": [2.0, 20.0], "height": 3.0},
					{"shape": "cylinder", "center": [10.0, 12.0], "radius": 2.0, "height": 3.0},
					{"shape": "box", "center": [14.0, -17.0], "size": [8.0, 1.0], "height": 3.0},
					{"shape": "box", "center": [14.0, -11.0], "size": [8.0, 1.0], "height": 3.0},
					{"shape": "box", "center": [10.5, -14.0], "size": [1.0, 7.0], "height": 3.0},
					{"shape": "box", "center": [17.5, -14.0], "size": [1.0, 7.0], "height": 3.0},
				],
			}
		)
	)


func _make_open_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)


## 正式設定的牆邊成本（balance.json 的 enemies.flow_wall_cost）。
func _wall_cost_config() -> Dictionary:
	var config: Dictionary = CONFIG.duplicate()
	config["flow_wall_cost"] = int(GameData.get_balance_section("enemies").get("flow_wall_cost", 0))
	return config


func _build(map: ArenaMap, target: Vector2, config: Dictionary = CONFIG) -> FlowField:
	var field: FlowField = FlowField.new(map, AGENT_RADIUS, config)
	field.rebuild_now(target)
	return field


## 從 start 格沿著方向代碼一格一格走，直到走到「直視目標」的格子；回傳走了幾步，失敗回傳 -1。
## 途中檢查不進入障礙格、斜走不切角。
func _walk(field: FlowField, start: int) -> int:
	var cell: int = start
	for step: int in MAX_WALK:
		var code: int = field.codes[cell]
		if code == FlowField.CODE_DIRECT:
			return step
		if code < FlowField.CODE_FIRST_DIRECTION:
			return -1
		var direction: Vector2 = FlowField.DIRECTIONS[code - FlowField.CODE_FIRST_DIRECTION]
		var step_x: int = roundi(signf(direction.x))
		var step_y: int = roundi(signf(direction.y)) * field.width
		var next: int = cell + step_x + step_y
		if field.is_blocked(next):
			return -1
		if step_x != 0 and step_y != 0:
			if field.is_blocked(cell + step_x) or field.is_blocked(cell + step_y):
				return -1
		cell = next
	return -1


func test_open_field_is_all_direct() -> void:
	var field: FlowField = _build(_make_open_map(), Vector2(0.5, 0.5))
	var direct: int = 0
	var other: int = 0
	for y: int in range(2, field.height - 2):
		for x: int in range(2, field.width - 2):
			if field.codes[y * field.width + x] == FlowField.CODE_DIRECT:
				direct += 1
			else:
				other += 1
	assert_eq(other, 0, "空地上每一格都直視目標")
	assert_gt(direct, 1000, "有算到足夠多的格子")
	var from: Vector2 = Vector2(13.3, -7.2)
	var aim: Vector2 = Vector2(0.2, 0.4)
	assert_almost_eq(field.direction_at(from, aim), from.direction_to(aim), TOLERANCE, "直線朝向目標")


func test_cells_behind_wall_are_not_direct_and_lead_around() -> void:
	var field: FlowField = _build(_make_map(), TARGET)
	var behind: int = field.cell_index_of(Vector2(8.5, 0.5))
	assert_gte(field.codes[behind], FlowField.CODE_FIRST_DIRECTION, "牆後面的格子有流場方向")
	var steps: int = _walk(field, behind)
	assert_gt(steps, 8, "沿流場走得到看得見目標的地方（%d 步）" % steps)


func test_every_reached_cell_leads_to_target() -> void:
	_check_every_reached_cell(CONFIG)


func test_every_reached_cell_leads_to_target_with_wall_cost() -> void:
	_check_every_reached_cell(_wall_cost_config())


func _check_every_reached_cell(config: Dictionary) -> void:
	var field: FlowField = _build(_make_map(), TARGET, config)
	var followed: int = 0
	var failures: int = 0
	for y: int in range(1, field.height - 1):
		for x: int in range(1, field.width - 1):
			var cell: int = y * field.width + x
			# 障礙格（外擴範圍內）的方向只是「走回可行走格」，另有測試。
			if field.codes[cell] < FlowField.CODE_FIRST_DIRECTION or field.is_blocked(cell):
				continue
			followed += 1
			if _walk(field, cell) < 0:
				failures += 1
	assert_gt(followed, 300, "有足夠多的格子需要沿流場走（%d）" % followed)
	assert_eq(failures, 0, "每一格沿流場走都到得了，途中不進障礙格、不切角")


func test_direct_flag_agrees_with_segment_check() -> void:
	_check_direct_flag(CONFIG)


## 牆邊成本會改變展開順序，直視判定依賴「較近的格子先展開」，所以另外驗證。
func test_direct_flag_agrees_with_segment_check_with_wall_cost() -> void:
	_check_direct_flag(_wall_cost_config())


func _check_direct_flag(config: Dictionary) -> void:
	var map: ArenaMap = _make_map()
	var field: FlowField = _build(map, TARGET, config)
	var target_center: Vector2 = field.cell_center(field.cell_index_of(TARGET))
	var direct: int = 0
	var wrongly_direct: int = 0
	var missed: int = 0
	for y: int in range(1, field.height - 1):
		for x: int in range(1, field.width - 1):
			var cell: int = y * field.width + x
			var center: Vector2 = field.cell_center(cell)
			if field.codes[cell] == FlowField.CODE_DIRECT:
				direct += 1
				# 標成直視的格子：格中心到目標的直線不能穿過任何障礙物。
				if not map.segment_clear(center, target_center, 0.05):
					wrongly_direct += 1
			elif not field.is_blocked(cell):
				# 直線離障礙物還很遠（外擴半徑再加兩格）卻沒標成直視，就是漏判。
				if map.segment_clear(center, target_center, AGENT_RADIUS + 2.0):
					missed += 1
	assert_gt(direct, 300, "有足夠多直視的格子（%d）" % direct)
	assert_eq(wrongly_direct, 0, "標成直視的格子都真的看得到目標")
	assert_eq(missed, 0, "視線寬敞的格子都有標成直視")


func test_target_inside_blocked_band() -> void:
	# 玩家（半徑比怪小）貼著牆的左側：這一格在怪物的外擴範圍內。
	var target: Vector2 = Vector2(-0.5, 0.5)
	var field: FlowField = _build(_make_map(), target)
	var target_cell: int = field.cell_index_of(target)
	assert_true(field.is_blocked(target_cell), "目標格被外擴範圍蓋住")
	assert_eq(field.codes[target_cell], FlowField.CODE_DIRECT, "目標格本身標成直視")
	var same_side: int = field.cell_index_of(Vector2(-8.5, 0.5))
	assert_eq(field.codes[same_side], FlowField.CODE_DIRECT, "同一側的空地看得到目標")
	var behind: int = field.cell_index_of(Vector2(8.5, 0.5))
	assert_gt(_walk(field, behind), 8, "牆另一側的格子仍然繞得過來")


func test_blocked_band_cells_point_back_to_open_cells() -> void:
	var field: FlowField = _build(_make_map(), TARGET)
	# 牆右側緊貼牆面的格子（x = 2.5）在外擴範圍內，但旁邊就是可行走格。
	var hugging: int = field.cell_index_of(Vector2(2.5, 0.5))
	assert_true(field.is_blocked(hugging), "貼牆的格子在外擴範圍內")
	var code: int = field.codes[hugging]
	assert_gte(code, FlowField.CODE_FIRST_DIRECTION, "貼牆的格子有離開的方向")
	var direction: Vector2 = FlowField.DIRECTIONS[code - FlowField.CODE_FIRST_DIRECTION]
	var next: Vector2 = field.cell_center(hugging) + direction.sign()
	assert_false(field.is_blocked(field.cell_index_of(next)), "照著走一格就回到可行走格")
	# 所有有方向的障礙格：照著走一格一定回到可行走格。
	var band: int = 0
	var stuck: int = 0
	for y: int in range(1, field.height - 1):
		for x: int in range(1, field.width - 1):
			var cell: int = y * field.width + x
			if not field.is_blocked(cell) or field.codes[cell] < FlowField.CODE_FIRST_DIRECTION:
				continue
			band += 1
			var way: Vector2 = FlowField.DIRECTIONS[
				field.codes[cell] - FlowField.CODE_FIRST_DIRECTION
			]
			if field.is_blocked(field.cell_index_of(field.cell_center(cell) + way.sign())):
				stuck += 1
	assert_gt(band, 100, "有足夠多貼著障礙物或邊界的格子（%d）" % band)
	assert_eq(stuck, 0, "貼著障礙物的格子都指向相鄰的可行走格")
	# 牆的正中央（四周都是障礙格）沒有方向，退回直線前進。
	var inside: int = field.cell_index_of(Vector2(1.0, 0.5))
	assert_eq(field.codes[inside], FlowField.CODE_NONE, "牆內深處沒有方向")


func test_unreachable_cells_fall_back_to_straight_line() -> void:
	var field: FlowField = _build(_make_map(), TARGET)
	var room: Vector2 = Vector2(14.5, -13.5)
	assert_false(field.is_blocked(field.cell_index_of(room)), "小房間內部是可行走格")
	assert_eq(field.codes[field.cell_index_of(room)], FlowField.CODE_NONE, "四面封死的房間算不到")
	assert_almost_eq(
		field.direction_at(room, TARGET), room.direction_to(TARGET), TOLERANCE, "算不到時直線朝向目標"
	)


func test_cells_beyond_flow_radius_are_not_computed() -> void:
	var config: Dictionary = CONFIG.duplicate()
	config["flow_radius"] = 6.0
	var field: FlowField = _build(_make_open_map(), Vector2(0.5, 0.5), config)
	var inside: int = field.cell_index_of(Vector2(4.5, 0.5))
	var outside: int = field.cell_index_of(Vector2(8.5, 0.5))
	var diagonal: int = field.cell_index_of(Vector2(5.5, 5.5))
	assert_eq(field.codes[inside], FlowField.CODE_DIRECT, "範圍內有算到")
	assert_eq(field.codes[outside], FlowField.CODE_NONE, "超出範圍不算")
	assert_eq(field.codes[diagonal], FlowField.CODE_NONE, "斜向以路徑距離計（斜走 5 格 = 7 格遠）")


func test_sliced_build_equals_one_shot_build() -> void:
	_check_sliced_build(CONFIG)


func test_sliced_build_equals_one_shot_build_with_wall_cost() -> void:
	_check_sliced_build(_wall_cost_config())


func _check_sliced_build(config: Dictionary) -> void:
	var map: ArenaMap = _make_map()
	var expected: FlowField = _build(map, TARGET, config)
	var field: FlowField = _build(map, Vector2(12.5, 5.5), config)
	var old_codes: PackedByteArray = field.codes.duplicate()
	var calls: int = 0
	var disturbed: bool = false
	while field.build_count < 2 and calls < 1000:
		field.advance(TARGET, 0.25)
		calls += 1
		if field.build_count < 2 and field.codes != old_codes:
			disturbed = true
	assert_gt(calls, 10, "分成多次才算完（%d 次）" % calls)
	assert_false(disturbed, "計算途中，使用中的結果不變")
	assert_false(field.is_building(), "算完")
	assert_eq(field.target_cell, expected.target_cell, "目標格已更新")
	assert_true(field.codes == expected.codes, "分幀算出的結果與一次算完相同")


func test_rebuild_only_when_target_cell_changes_and_interval_elapsed() -> void:
	var field: FlowField = FlowField.new(_make_open_map(), AGENT_RADIUS, CONFIG)
	assert_eq(field.target_cell, FlowField.NO_CELL, "一開始沒有結果")
	field.advance(Vector2(0.5, 0.5), 0.016)
	assert_eq(field.build_count, 1, "第一次呼叫立刻算完")
	field.advance(Vector2(0.9, 0.1), 1.0)
	assert_false(field.is_building(), "目標還在同一格，不重算")
	field.rebuild_now(Vector2(0.5, 0.5))
	field.advance(Vector2(5.5, 0.5), 0.05)
	assert_false(field.is_building(), "間隔未到，不重算")
	field.advance(Vector2(5.5, 0.5), 0.2)
	assert_true(field.is_building(), "換格且間隔已到，開始重算")


func test_distance_at_is_path_length() -> void:
	var map: ArenaMap = _make_map()
	var unbuilt: FlowField = FlowField.new(map, AGENT_RADIUS, CONFIG)
	assert_lt(unbuilt.distance_at(Vector2(-5.5, 0.5)), 0.0, "還沒有結果時是負值")
	assert_eq(unbuilt.target_point(), Vector2.INF, "還沒有結果時沒有目標點")
	var field: FlowField = _build(map, TARGET)
	assert_eq(field.target_point(), field.cell_center(field.cell_index_of(TARGET)), "目標點 = 目標格中心")
	assert_almost_eq(field.distance_at(TARGET), 0.0, 0.001, "目標格是 0")
	assert_almost_eq(field.distance_at(Vector2(-4.5, 0.5)), 6.0, 0.001, "同一列往右 6 格 = 6")
	assert_almost_eq(field.distance_at(Vector2(-6.5, 4.5)), 5.6, 0.001, "斜走 4 格 = 4 × 1.4")
	var behind: float = field.distance_at(Vector2(8.5, 0.5))
	var straight: float = Vector2(8.5, 0.5).distance_to(field.target_point())
	assert_gt(behind, straight * 1.5, "牆後的路徑距離比直線遠很多（%.1f 對 %.1f）" % [behind, straight])
	assert_lt(field.distance_at(Vector2(14.5, -13.5)), 0.0, "封死的房間算不到")
	assert_lt(field.distance_at(Vector2(1.0, 0.5)), 0.0, "牆內深處算不到")
	var hugging: Vector2 = Vector2(2.5, 0.5)
	assert_true(field.is_blocked(field.cell_index_of(hugging)), "貼牆的格子在外擴範圍內")
	var beside: float = field.distance_at(Vector2(3.5, 0.5))
	assert_between(
		field.distance_at(hugging), beside, beside + 1.5, "貼牆的格子也有距離 = 旁邊的可行走格再多一步（不會被當成算不到）"
	)


func test_distance_survives_sliced_rebuild() -> void:
	var map: ArenaMap = _make_map()
	var expected: FlowField = _build(map, TARGET)
	var field: FlowField = _build(map, Vector2(12.5, 5.5))
	var old_lengths: PackedInt32Array = field.lengths.duplicate()
	var disturbed: bool = false
	var calls: int = 0
	while field.build_count < 2 and calls < 1000:
		field.advance(TARGET, 0.25)
		calls += 1
		if field.build_count < 2 and field.lengths != old_lengths:
			disturbed = true
	assert_false(disturbed, "計算途中，使用中的距離不變")
	assert_true(field.lengths == expected.lengths, "分幀算出的距離與一次算完相同")


## 從 start 沿流場走到直視目標的格子，回傳經過幾個「緊鄰障礙物外擴範圍」的格子；失敗回傳 -1。
func _wall_cells_on_path(field: FlowField, start: int) -> int:
	var cell: int = start
	var touched: int = 0
	for step: int in MAX_WALK:
		var code: int = field.codes[cell]
		if code == FlowField.CODE_DIRECT:
			return touched
		if code < FlowField.CODE_FIRST_DIRECTION:
			return -1
		var direction: Vector2 = FlowField.DIRECTIONS[code - FlowField.CODE_FIRST_DIRECTION]
		cell += roundi(signf(direction.x)) + roundi(signf(direction.y)) * field.width
		for offset: int in [1, -1, field.width, -field.width]:
			if field.is_blocked(cell + offset):
				touched += 1
				break
	return -1


func test_wall_cost_keeps_paths_off_the_wall() -> void:
	var map: ArenaMap = _make_map()
	var plain: FlowField = _build(map, TARGET)
	var config: Dictionary = CONFIG.duplicate()
	config["flow_wall_cost"] = 12
	var costly: FlowField = _build(map, TARGET, config)
	var plain_touch: int = 0
	var costly_touch: int = 0
	for z: float in [-6.5, -2.5, 0.5, 3.5, 7.5]:
		var start: int = plain.cell_index_of(Vector2(6.5, z))
		plain_touch += _wall_cells_on_path(plain, start)
		var touched: int = _wall_cells_on_path(costly, start)
		assert_gte(touched, 0, "有牆邊成本時仍然走得到（z = %.1f）" % z)
		costly_touch += touched
	assert_lt(costly_touch, plain_touch, "牆邊成本讓路徑少貼牆（%d 對 %d 格）" % [costly_touch, plain_touch])
	# 牆邊成本不算進距離：同一格的距離只會因為繞開牆邊而略長，不會多出成本。
	var point: Vector2 = Vector2(8.5, 0.5)
	var extra: float = costly.distance_at(point) - plain.distance_at(point)
	assert_between(extra, 0.0, 2.0, "距離只多繞開牆邊的那一點（%.2f）" % extra)


func test_wall_cost_is_clamped_below_bucket_count() -> void:
	var config: Dictionary = CONFIG.duplicate()
	config["flow_wall_cost"] = 1000
	var field: FlowField = _build(_make_map(), TARGET, config)
	var behind: int = field.cell_index_of(Vector2(8.5, 0.5))
	assert_gt(_walk(field, behind), 8, "成本過大時夾在上限內，流場仍然正確")


func test_target_jitter_on_cell_boundary_does_not_rebuild() -> void:
	var field: FlowField = FlowField.new(_make_open_map(), AGENT_RADIUS, CONFIG)
	field.rebuild_now(Vector2(6.9, 0.5))
	var builds: int = field.build_count
	# 玩家在 x = 7 的格線兩側來回晃（WP3A.4：這會讓目標格每次重算都換邊）。
	for k: int in 40:
		field.advance(Vector2(7.1 if k % 2 == 0 else 6.9, 0.5), 0.25)
	assert_false(field.is_building(), "在格線兩側晃不重算")
	assert_eq(field.build_count, builds, "計算次數不變")
	field.advance(Vector2(8.1, 0.5), 0.25)
	assert_true(field.is_building(), "離目標格中心超過一格就重算")
