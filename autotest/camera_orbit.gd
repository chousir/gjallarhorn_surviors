extends AutoTestScenario
## camera_orbit（SX-34）：環繞鏡頭在各種姿勢下，剛生的怪不入鏡；WASD 相對鏡頭；小地圖畫出鏡頭範圍。
##
## 1. 生怪不入鏡：4 個 yaw × 俯角 40／55／70 × 最近（24 公尺）／最遠（45 公尺，受依俯角的上限限制），
##    每個姿勢對地圖的每種一般怪與菁英各用生成器的 pick_position 生幾隻（同 spawn_batch 的環帶；
##    菁英的半徑最大），
##    在生成的那一幀（還沒推進戰鬥）把每隻怪投影到畫面上計數：
##    - 中心點入鏡的數量必須是 0（每個姿勢）；
##    - 「中心＋半徑＋身高」（腳下與頭頂各一圈點）入鏡的數量：最近距離必須是 0；最遠距離時畫面上緣
##      剛好貼著生怪帶內緣（0 餘裕），身體可能露出一點，只記錄（orbit.json 與 log），列入試玩。
## 2. WASD 相對鏡頭：4 個 yaw 各按住上、右，玩家在畫面上（用當下的鏡頭投影）往上、往右走。
## 3. 小地圖：鏡頭範圍的四個點就是鏡頭照到的地面四角；各 yaw 截圖（看梯形與北方標記）。
## 參數：--map=deeps 改用廢棄礦坑（預設灰燼原野）。結果寫進 <輸出目錄>/orbit.json。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const ASHEN_MAP: String = "map_ashen_marches"
const DEEPS_MAP: String = "map_nidavellir_deeps"
const SEED: int = 20261202
const YAWS: PackedFloat32Array = [0.0, 37.0, 135.0, 270.0]
const PITCHES: PackedFloat32Array = [40.0, 55.0, 70.0]
## 使用者距離：最近與最遠（實際距離另受依俯角的上限限制）。
const DISTANCES: PackedFloat32Array = [24.0, 45.0]
## 每種怪每個姿勢生幾隻。
const PER_TYPE: int = 10
## 投影身體時每一圈取幾個點。
const RING_POINTS: int = 16
const HOLD_SECONDS: float = 0.5
## 畫面上的移動方向和輸入方向的夾角餘弦下限。
const SCREEN_ALIGNMENT: float = 0.98
## 小地圖的鏡頭範圍與鏡頭照到的地面四角的容許誤差（公尺）。
const VIEW_TOLERANCE: float = 0.01

var _arena: Arena
var _battle: Battle
var _heights: PackedFloat32Array = []
var _poses: Array[Dictionary] = []


func run() -> void:
	Arena.map_override = DEEPS_MAP if get_arg("map", "ashen") == "deeps" else ASHEN_MAP
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入遠征場景"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_battle.combat_enabled = false
	if _battle.director != null:
		_battle.director.spawning_enabled = false
	_battle.enemies.clear()
	for monster: Dictionary in _battle.roster:
		_heights.append(float(monster.get("height", 0.0)))
	await wait_frames(2)
	_check_spawns()
	await _check_movement()
	_write_report()


# ---- 1. 生怪不入鏡 ----


func _check_spawns() -> void:
	var camera: FollowCamera = _arena.camera
	var kinds: PackedInt32Array = []
	var has_elite: bool = false
	for index: int in _battle.enemies.type_ids.size():
		var rank: int = _battle.enemies.type_rank[index]
		if rank == EnemyManager.RANK_NORMAL or rank == EnemyManager.RANK_ELITE:
			kinds.append(index)
			has_elite = has_elite or rank == EnemyManager.RANK_ELITE
	check(has_elite, "地圖有菁英種類（半徑最大的怪）")
	for yaw_deg: float in YAWS:
		for pitch: float in PITCHES:
			for wanted: float in DISTANCES:
				camera.snap_to(_battle.motor.position)
				camera.set_pose(deg_to_rad(yaw_deg), pitch, wanted)
				_battle.enemies.clear()
				var view: ViewFrame = _arena.view_frame()
				for type_index: int in kinds:
					for k: int in PER_TYPE:
						var point: Vector2 = _battle.spawner.pick_position(
							view, _battle.enemies.type_radius[type_index]
						)
						if point.is_finite():
							_battle.enemies.spawn(type_index, point)
				_count_pose(yaw_deg, wanted, kinds.size() * PER_TYPE)
	_battle.enemies.clear()
	camera.reset_view()


## expected：想生的數量（抽不到位置的會少一些，要九成以上）。
func _count_pose(yaw_deg: float, wanted: float, expected: int) -> void:
	var camera: FollowCamera = _arena.camera
	var enemies: EnemyManager = _battle.enemies
	var centers: int = 0
	var bodies: int = 0
	var worst: float = 0.0
	for index: int in enemies.count:
		var type_index: int = enemies.types[index]
		var at: Vector2 = enemies.positions[index]
		if _on_screen(Vector3(at.x, 0.0, at.y)):
			centers += 1
		var poke: float = _body_poke(at, enemies.type_radius[type_index], _heights[type_index])
		if poke > 0.0:
			bodies += 1
			worst = maxf(worst, poke)
	var near: bool = wanted == DISTANCES[0]
	var label: String = "yaw %.0f°、俯角 %.0f°、%.1f 公尺" % [yaw_deg, camera.pitch_deg, camera.distance]
	check(enemies.count >= expected * 0.9, "%s：生了 %d／%d 隻" % [label, enemies.count, expected])
	check(centers == 0, "%s：生成那一幀中心點入鏡 %d 隻" % [label, centers])
	if near:
		check(bodies == 0, "%s：最近距離時身體入鏡 %d 隻" % [label, bodies])
	print(
		(
			"[camera_orbit] %s：%d 隻，中心入鏡 %d，身體入鏡 %d（最多露出 %.1f 像素）"
			% [label, enemies.count, centers, bodies, worst]
		)
	)
	(
		_poses
		. append(
			{
				"yaw_deg": yaw_deg,
				"pitch_deg": camera.pitch_deg,
				"user_distance": wanted,
				"distance": camera.distance,
				"spawned": enemies.count,
				"centers_on_screen": centers,
				"bodies_on_screen": bodies,
				"worst_poke_px": worst,
			}
		)
	)


func _on_screen(point: Vector3) -> bool:
	var camera: FollowCamera = _arena.camera
	if camera.is_position_behind(point):
		return false
	return get_viewport().get_visible_rect().has_point(camera.unproject_position(point))


## 腳下與頭頂各一圈點（半徑 radius）投影到畫面，回傳最深入畫面的像素數（都在畫面外時是 0）。
func _body_poke(at: Vector2, radius: float, height: float) -> float:
	var camera: FollowCamera = _arena.camera
	var screen: Rect2 = get_viewport().get_visible_rect()
	var deepest: float = 0.0
	for level: float in [0.0, height]:
		for k: int in RING_POINTS:
			var offset: Vector2 = Vector2.from_angle(TAU * k / RING_POINTS) * radius
			var point: Vector3 = Vector3(at.x + offset.x, level, at.y + offset.y)
			if camera.is_position_behind(point):
				continue
			var pixel: Vector2 = camera.unproject_position(point)
			if not screen.has_point(pixel):
				continue
			var inside: float = minf(
				minf(pixel.x - screen.position.x, screen.end.x - pixel.x),
				minf(pixel.y - screen.position.y, screen.end.y - pixel.y)
			)
			deepest = maxf(deepest, maxf(inside, 0.001))
	return deepest


# ---- 2. WASD 相對鏡頭、3. 小地圖 ----


func _check_movement() -> void:
	var camera: FollowCamera = _arena.camera
	var minimap: MinimapHud = _arena.hud.minimap
	for step: int in YAWS.size():
		var yaw_deg: float = YAWS[step]
		camera.set_pose(deg_to_rad(yaw_deg), 55.0, 40.0)
		for action: StringName in [&"move_up", &"move_right"]:
			var expected: Vector2 = Vector2(0.0, -1.0) if action == &"move_up" else Vector2.RIGHT
			var start: Vector2 = _battle.motor.position
			await press_action(action)
			await wait_seconds(HOLD_SECONDS)
			await release_action(action)
			await wait_frames(2)
			var end: Vector2 = _battle.motor.position
			var from: Vector2 = camera.unproject_position(Vector3(start.x, 0.0, start.y))
			var to: Vector2 = camera.unproject_position(Vector3(end.x, 0.0, end.y))
			var alignment: float = (to - from).normalized().dot(expected)
			check(
				end.distance_to(start) > 1.0 and alignment > SCREEN_ALIGNMENT,
				(
					"yaw %.0f°：按 %s，玩家在畫面上的移動方向 %s（和輸入的餘弦 %.3f）"
					% [yaw_deg, action, (to - from).normalized(), alignment]
				)
			)
		await wait_frames(2)
		minimap.collect_markers()
		var corners: PackedVector2Array = camera.ground_corners()
		var expected_view: PackedVector2Array = [corners[0], corners[1], corners[3], corners[2]]
		var same: bool = minimap.view_points.size() == 4
		for k: int in mini(4, minimap.view_points.size()):
			same = same and minimap.view_points[k].distance_to(expected_view[k]) < VIEW_TOLERANCE
		check(same, "yaw %.0f°：小地圖的鏡頭範圍是鏡頭照到的地面四角" % yaw_deg)
		minimap.queue_redraw()
		await screenshot("%02d_yaw%d" % [step + 1, roundi(yaw_deg)])
	camera.reset_view()


func _write_report() -> void:
	var far_bodies: int = 0
	var worst: float = 0.0
	for pose: Dictionary in _poses:
		if float(pose["user_distance"]) != DISTANCES[0]:
			far_bodies += int(pose["bodies_on_screen"])
		worst = maxf(worst, float(pose["worst_poke_px"]))
	var report: Dictionary = {
		"map": Arena.map_override,
		"poses": _poses,
		"far_bodies_on_screen": far_bodies,
		"worst_poke_px": worst,
	}
	print("[camera_orbit] 最遠距離時身體入鏡共 %d 隻、最多露出 %.1f 像素" % [far_bodies, worst])
	var file: FileAccess = FileAccess.open(output_dir.path_join("orbit.json"), FileAccess.WRITE)
	if check(file != null, "寫入 orbit.json"):
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
