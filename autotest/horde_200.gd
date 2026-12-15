extends AutoTestScenario
## horde_200：在灰盒地圖上一次生成一批怪（預設 200 隻，--count=<數量> 可改），確認
## 1. 生成點都在畫面外；
## 2. 怪群繞過障礙物、不壓進障礙物，最後圍住站著不動的玩家，彼此不疊成一團，並造成接觸傷害；
## 3. 受擊閃白、死亡移除；
## 4. 玩家移動時怪群跟上，流場每秒更新數次；
## 5. 自動生成器隨時間生成，新怪同樣出現在畫面外。
## 另外記錄怪物邏輯各段的耗時（平均與最大）與 FPS。
## 情境會替「一開始在長牆右側」的幾隻怪畫出足跡（白點），方便從截圖看出繞行路線。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const DEFAULT_COUNT: String = "200"
const SEED: int = 20261112
const SCREEN: Rect2 = Rect2(0.0, 0.0, 1920.0, 1080.0)
## 判定「壓進障礙物」時的容許誤差。
const OVERLAP_SLACK: float = 0.02
## 各階段的時間點（秒，從生成算起）。
const CONVERGING_SHOT_AT: float = 6.0
const FLOWING_SHOT_AT: float = 10.0
const SURROUNDED_AT: float = 24.0
## 「圍住」的判定範圍（離玩家多遠以內算在包圍圈上）。
const SURROUND_RADIUS: float = 7.0
const OCTANTS: int = 8
## 軟碰撞（D-12）：身體可以重疊，但任兩隻的中心距離至少是核心距離的這個比例。
const MIN_CORE_GAP_RATIO: float = 0.9
## 足跡：追蹤一開始在長牆（x = 7）右側、正對著牆的怪。
const TRACK_LIMIT: int = 8
const TRACK_MIN_X: float = 12.0
const TRACK_MAX_ABS_Z: float = 4.0
const TRAIL_SPACING: float = 0.7
const CHASE_SECONDS: float = 4.0
const SPAWNER_SECONDS: float = 10.0
const MIN_FLOW_BUILDS_PER_SECOND: float = 2.0
## 「多數已圍到玩家身邊」只在數量不超過這個值時檢查：
## 數量更多時玩家周圍塞滿了，後面的怪只能排隊，不代表有問題。
const STRICT_COUNT_LIMIT: int = 250
## 截圖存檔會讓接下來的一兩幀特別長；這幾幀不列入耗時統計，也不拿來驗證與時間有關的效果。
const SETTLE_FRAMES: int = 3

var _arena: Arena
var _enemies: EnemyManager
var _view: EnemyView
var _heights: PackedFloat32Array = []
var _tracked: PackedInt32Array = []
var _trail_points: PackedVector2Array = []
var _trail_mesh: SphereMesh
var _trail_material: StandardMaterial3D
var _obstacle_overlaps: int = 0
# 耗時統計（微秒）。
var _timing_sums: PackedFloat64Array = []
var _timing_max: PackedInt32Array = []
var _step_max: int = 0
var _frames: int = 0
var _frame_time_sum: float = 0.0
var _frame_time_max: float = 0.0
var _skip_samples: int = 0


func run() -> void:
	# 這個情境不測升級三選一：升級不停下來選卡。
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_enemies = _arena.enemies
	_view = _arena.get_node("%Enemies") as EnemyView
	for monster: Dictionary in GameData.map_monsters("map_test_arena"):
		_heights.append(float(monster.get("height", 0.0)))
	_timing_sums.resize(EnemyManager.TIMING_COUNT)
	_timing_max.resize(EnemyManager.TIMING_COUNT)
	_make_trail_resources()
	# 固定種子、清掉進場後自動生成的怪，改由情境指定數量。
	# 本情境只看怪群：玩家不攻擊、不受傷（被包圍 24 秒會死）。
	_arena.spawner.enabled = false
	_arena.battle.combat_enabled = false
	_arena.battle.player_damage_enabled = false
	_enemies.clear()
	_arena.rng.seed = SEED
	_arena.battle.reseed_combat()
	var count: int = get_arg("count", DEFAULT_COUNT).to_int()
	await _spawn_and_check_offscreen(count)
	await _converge_and_surround(count)
	await _check_hit_flash_and_kill()
	await _check_chase()
	await _check_auto_spawner()
	_report_timings(count)


# ---- 1. 生成 ----


func _spawn_and_check_offscreen(count: int) -> void:
	var spawned: int = _arena.spawner.spawn_batch(count, _arena.view_frame())
	check_equal(spawned, count, "指定數量全部生成")
	check_equal(_enemies.count, count, "場上的怪物數")
	check_equal(_count_on_screen(0, _enemies.count), 0, "生成當下沒有任何一隻（從腳到頭）在畫面內")
	var per_type: PackedInt32Array = []
	per_type.resize(_enemies.type_ids.size())
	for index: int in _enemies.count:
		per_type[_enemies.types[index]] += 1
		var start: Vector2 = _enemies.positions[index]
		if (
			_tracked.size() < TRACK_LIMIT
			and start.x > TRACK_MIN_X
			and absf(start.y) < TRACK_MAX_ABS_Z
		):
			_tracked.append(index)
			_trail_points.append(Vector2.INF)
	# 只看一般怪：菁英版的種類（EliteRoster）與事件怪不由一般的生成產生。
	for type_index: int in _enemies.type_ids.size():
		if not _enemies.type_ids[type_index].begins_with("mob_test_"):
			continue
		if _enemies.type_rank[type_index] != EnemyManager.RANK_NORMAL:
			continue
		check(per_type[type_index] > 0, "有生成 %s" % _enemies.type_ids[type_index])
	check(_tracked.size() > 0, "有怪從長牆的正右方出發（追蹤 %d 隻）" % _tracked.size())
	print("[horde_200] 生成 %d 隻，各種類：%s" % [count, per_type])
	await wait_frames(2)
	var drawn: int = 0
	for type_index: int in per_type.size():
		drawn += _view.visible_count(type_index)
		check_equal(_view.visible_count(type_index), per_type[type_index], "MultiMesh 實例數與該種類的數量一致")
	check_equal(drawn, count, "畫出的實例總數")
	await screenshot("01_spawned_offscreen")


# ---- 2. 繞障與包圍 ----


func _converge_and_surround(count: int) -> void:
	var elapsed: float = 0.0
	var shots_taken: int = 0
	_skip_samples = SETTLE_FRAMES
	while elapsed < SURROUNDED_AT:
		await wait_frames(1)
		elapsed += get_process_delta_time()
		_sample_frame()
		if shots_taken == 0 and elapsed >= CONVERGING_SHOT_AT:
			shots_taken = 1
			await screenshot("02_converging")
			_skip_samples = SETTLE_FRAMES
		elif shots_taken == 1 and elapsed >= FLOWING_SHOT_AT:
			shots_taken = 2
			await screenshot("03_flowing_around_obstacles")
			_skip_samples = SETTLE_FRAMES
	check_equal(_obstacle_overlaps, 0, "過程中怪物壓進障礙物的次數")
	check_equal(_enemies.count, count, "沒有怪消失")
	var player: Vector2 = _arena.motor.position
	var octants: PackedInt32Array = []
	octants.resize(OCTANTS)
	var near: int = 0
	for index: int in _enemies.count:
		var offset: Vector2 = _enemies.positions[index] - player
		if offset.length() < SURROUND_RADIUS:
			near += 1
			octants[int(fposmod(offset.angle(), TAU) / (TAU / OCTANTS)) % OCTANTS] += 1
	var empty_octants: int = 0
	for octant: int in OCTANTS:
		if octants[octant] == 0:
			empty_octants += 1
	check_equal(empty_octants, 0, "玩家八個方位都有怪（各方位數量 %s）" % octants)
	if count <= STRICT_COUNT_LIMIT:
		check(near * 3 > count, "至少三分之一的怪已圍在玩家 %.0f 單位內（%d 隻）" % [SURROUND_RADIUS, near])
	var shape: Vector2 = _pair_shape()
	var worst: float = shape.x
	check(
		shape.y >= MIN_CORE_GAP_RATIO,
		(
			"任兩隻怪的中心距離 ≥ 核心距離的 %.1f 倍（%.2f；身體最深重疊 %.0f%%）"
			% [MIN_CORE_GAP_RATIO, shape.y, worst * 100.0]
		)
	)
	check(_enemies.total_hits > 0, "圍住後有造成接觸傷害（%d 次）" % _enemies.total_hits)
	var arrived: int = 0
	for index: int in _tracked:
		if _enemies.positions[index].x < 6.0:
			arrived += 1
	# 繞牆的速度改由 headless 測試驗證（test_crowd_pressure 的長牆通過）：視窗模式每幀
	# 時間不同、結果不可重現，這一項曾經偶發失敗。這裡只記錄數字，看截圖。
	print("[horde_200] 從長牆右側出發的 %d 隻中，%d 隻已繞到牆的左側" % [_tracked.size(), arrived])
	print(
		(
			"[horde_200] 包圍：%.0f 單位內 %d 隻、最深重疊 %.0f%%、接觸 %d 次（傷害 %.0f）"
			% [
				SURROUND_RADIUS,
				near,
				worst * 100.0,
				_enemies.total_hits,
				_enemies.total_contact_damage
			]
		)
	)
	await screenshot("04_surrounded")


## 每幀取樣：障礙物重疊、足跡、耗時。
func _sample_frame() -> void:
	for index: int in _enemies.count:
		var radius: float = _enemies.radii[index] - OVERLAP_SLACK
		if _arena.map.overlaps_circle(_enemies.positions[index], radius):
			_obstacle_overlaps += 1
	for slot: int in _tracked.size():
		var point: Vector2 = _enemies.positions[_tracked[slot]]
		if _trail_points[slot].distance_to(point) >= TRAIL_SPACING:
			_trail_points[slot] = point
			_drop_trail(point)
	if _skip_samples > 0:
		_skip_samples -= 1
		return
	var step_total: int = 0
	for stage: int in EnemyManager.TIMING_COUNT:
		var cost: int = _enemies.timings[stage]
		_timing_sums[stage] += cost
		_timing_max[stage] = maxi(_timing_max[stage], cost)
		step_total += cost
	_step_max = maxi(_step_max, step_total)
	var frame_time: float = get_process_delta_time()
	_frames += 1
	_frame_time_sum += frame_time
	_frame_time_max = maxf(_frame_time_max, frame_time)


## x = 身體最深的重疊比例；y = 任兩隻中心距離 ÷ 核心距離的最小值。
func _pair_shape() -> Vector2:
	var core_ratio: float = float(GameData.get_balance_section("enemies").get("core_ratio", 1.0))
	var worst: float = 0.0
	var tightest: float = INF
	for a: int in _enemies.count:
		for b: int in range(a + 1, _enemies.count):
			var reach: float = _enemies.radii[a] + _enemies.radii[b]
			var gap: float = _enemies.positions[a].distance_to(_enemies.positions[b])
			worst = maxf(worst, (reach - gap) / reach)
			tightest = minf(tightest, gap / (reach * core_ratio))
	return Vector2(worst, tightest)


# ---- 3. 受擊閃白與死亡 ----


func _check_hit_flash_and_kill() -> void:
	# 等上一張截圖造成的長幀過去，否則閃白會在下一張截圖之前就結束。
	await wait_frames(SETTLE_FRAMES)
	var player: Vector2 = _arena.motor.position
	var struck: PackedInt32Array = []
	# 打包圍圈上編號為偶數的怪（傷害很小，不會死）。
	for index: int in _enemies.query_circle(player, SURROUND_RADIUS):
		if index % 2 == 0:
			_enemies.damage(index, 0.01)
			struck.append(index)
	check(struck.size() > 5, "打中包圍圈上的怪（%d 隻）" % struck.size())
	await wait_frames(2)
	var flashing: int = 0
	for index: int in struck:
		if _enemies.flash_timers[index] > 0.0:
			flashing += 1
	check_equal(flashing, struck.size(), "被打中的怪都在閃白")
	await screenshot("05_hit_flash")
	await wait_seconds(_enemies.hit_flash_time + 0.2)
	flashing = 0
	for index: int in struck:
		if _enemies.flash_timers[index] > 0.0:
			flashing += 1
	check_equal(flashing, 0, "閃白結束")
	# 打死貼著玩家的那一圈。
	var before: int = _enemies.count
	var killed: int = 0
	for index: int in _enemies.query_circle(player, 2.0):
		if _enemies.damage(index, 100000.0):
			killed += 1
	check(killed > 3, "打死貼著玩家的一圈（%d 隻）" % killed)
	await wait_frames(2)
	check_equal(_enemies.count, before - killed, "死掉的怪已移除")
	var drawn: int = 0
	for type_index: int in _enemies.type_ids.size():
		drawn += _view.visible_count(type_index)
	check_equal(drawn, _enemies.count, "畫出的實例數跟著減少")
	check_equal(_enemies.query_circle(player, 1.5).size(), 0, "玩家身邊暫時空出來")
	await screenshot("06_inner_ring_killed")


# ---- 4. 玩家移動，怪群跟上 ----


func _check_chase() -> void:
	var motor: PlayerMotor = _arena.motor
	var start: Vector2 = motor.position
	var builds_before: int = _enemies.flow.build_count
	_skip_samples = SETTLE_FRAMES
	await press_action(&"move_left")
	await press_action(&"move_up")
	var elapsed: float = 0.0
	while elapsed < CHASE_SECONDS:
		await wait_frames(1)
		elapsed += get_process_delta_time()
		_sample_frame()
	await release_action(&"move_left")
	await release_action(&"move_up")
	var builds: int = _enemies.flow.build_count - builds_before
	check(
		motor.position.distance_to(start) > 10.0,
		"玩家穿出包圍並走了一段（%.1f 單位）" % motor.position.distance_to(start)
	)
	check(
		builds >= CHASE_SECONDS * MIN_FLOW_BUILDS_PER_SECOND,
		"移動期間流場每秒至少更新 %.0f 次（%.1f 秒內 %d 次）" % [MIN_FLOW_BUILDS_PER_SECOND, elapsed, builds]
	)
	check_equal(_obstacle_overlaps, 0, "追逐過程中怪物壓進障礙物的次數")
	print("[horde_200] 追逐：%.1f 秒內流場更新 %d 次" % [elapsed, builds])
	await screenshot("07_chasing")


# ---- 5. 自動生成器 ----


func _check_auto_spawner() -> void:
	var spawner: EnemySpawner = _arena.spawner
	# 先清到同時上限以下，生成器才會繼續生成。
	_enemies.clear()
	spawner.enabled = true
	var elapsed: float = 0.0
	var seen: int = 0
	var on_screen_at_spawn: int = 0
	while elapsed < SPAWNER_SECONDS:
		await wait_frames(1)
		elapsed += get_process_delta_time()
		# 這一幀新生成的怪排在陣列最後面；生成後已經過了一步，還來不及走進畫面。
		if _enemies.count > seen:
			on_screen_at_spawn += _count_on_screen(seen, _enemies.count)
			seen = _enemies.count
	spawner.enabled = false
	# 期望數量跟著 平衡區段 的生成率，容許一半的誤差。
	var expected: float = spawner.current_rate() * SPAWNER_SECONDS
	check(
		seen >= maxi(1, floori(expected * 0.5)),
		"%.0f 秒內自動生成了 %d 隻（生成率估計 %.1f 隻）" % [SPAWNER_SECONDS, seen, expected]
	)
	check_equal(on_screen_at_spawn, 0, "自動生成的怪出現時都在畫面外")
	check(spawner.current_rate() > 0.0, "生成率為正（%.2f 隻／秒）" % spawner.current_rate())
	print("[horde_200] 自動生成：%.1f 秒內 %d 隻，目前 %.2f 隻／秒" % [elapsed, seen, spawner.current_rate()])
	var view: Rect2 = _arena.camera.view_bounds()
	print(
		(
			"[horde_200] 畫面範圍 %.1f × %.1f（中心相對玩家 %s）、抽不到生成點 %d 次、回收 %d 次"
			% [
				view.size.x,
				view.size.y,
				view.get_center() - _arena.motor.position,
				spawner.pick_failures,
				spawner.recycled_total
			]
		)
	)
	await screenshot("08_auto_spawner")


# ---- 共用 ----


## 索引 from ..< to 的怪當中，有幾隻的腳或頭頂落在畫面內。
func _count_on_screen(from: int, to: int) -> int:
	var camera: FollowCamera = _arena.camera
	var on_screen: int = 0
	for index: int in range(from, to):
		var point: Vector2 = _enemies.positions[index]
		var height: float = _heights[_enemies.types[index]]
		var feet: Vector3 = Vector3(point.x, 0.0, point.y)
		var head: Vector3 = Vector3(point.x, height, point.y)
		if (
			SCREEN.has_point(camera.unproject_position(feet))
			or SCREEN.has_point(camera.unproject_position(head))
		):
			on_screen += 1
	return on_screen


func _report_timings(count: int) -> void:
	if _frames == 0:
		return
	var labels: PackedStringArray = ["流場", "成對處理", "逐隻移動", "重建雜湊格"]
	var total_mean: float = 0.0
	for stage: int in EnemyManager.TIMING_COUNT:
		var mean: float = _timing_sums[stage] / _frames
		total_mean += mean
		print("[horde_200] %s：平均 %.0f µs、最大 %d µs" % [labels[stage], mean, _timing_max[stage]])
	print(
		(
			"[horde_200] %d 隻怪的邏輯：平均 %.2f ms、最大 %.2f ms；取樣 %d 幀，平均 %.1f FPS、最慢的一幀 %.1f ms"
			% [
				count,
				total_mean / 1000.0,
				_step_max / 1000.0,
				_frames,
				_frames / _frame_time_sum,
				_frame_time_max * 1000.0
			]
		)
	)


func _make_trail_resources() -> void:
	_trail_mesh = SphereMesh.new()
	_trail_mesh.radius = 0.14
	_trail_mesh.height = 0.28
	_trail_material = StandardMaterial3D.new()
	_trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_material.albedo_color = Color(0.97, 0.97, 0.97)


func _drop_trail(point: Vector2) -> void:
	var dot: MeshInstance3D = MeshInstance3D.new()
	dot.mesh = _trail_mesh
	dot.material_override = _trail_material
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot.position = Vector3(point.x, 0.1, point.y)
	_arena.add_child(dot)
