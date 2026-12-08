extends AutoTestScenario
## monster_review（Godot_Monster_QA.json 固定鏡頭驗收情境）：
## 在灰燼原野固定晴朗正午光照下，驗證正式 UV2 VAT 怪物（預設 mob_draugr）的 4 支動作、
## 死亡末幀貼地、異常狀態染色／受擊閃白／菁英 VAT 金框、200 隻怪群自動切換低模與屍體池、
## 以及 55° 正式戰鬥鏡頭的可讀性與零錯誤執行。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const DEFAULT_MONSTER_ID: String = "mob_draugr"
const DEFAULT_TIME: String = "noon"
const DEFAULT_WEATHER: String = "clear"

var _arena: Arena
var _enemy_view: EnemyView
var _close_camera: Camera3D


func run() -> void:
	var monster_id: String = get_arg("monster", DEFAULT_MONSTER_ID)
	var vat_id: String = get_arg("vat-id", monster_id)
	var shadow_mode: String = get_arg("shadow", EnemyView.SHADOW_CSM)
	if not check(not EnemyView.vat_asset_dir(vat_id).is_empty(), "找得到怪物 VAT 資產：%s" % vat_id):
		return
	EnemyView.vat_enabled = true
	EnemyView.vat_fallback_id = vat_id if vat_id != monster_id else ""
	EnemyView.shadow_mode = shadow_mode
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "mage"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_enemy_view = _arena.get_node("%Enemies") as EnemyView
	_arena.spawner.enabled = false
	if _arena.battle.director != null:
		_arena.battle.director.spawning_enabled = false
	_arena.battle.player_damage_enabled = false
	_arena.battle.combat_enabled = false
	_arena.enemies.clear()
	_arena.set_ambience(get_arg("time", DEFAULT_TIME), get_arg("weather", DEFAULT_WEATHER))

	var type_idx: int = _arena.enemies.type_index_of(monster_id)
	var elite_idx: int = _arena.enemies.type_index_of(monster_id + "_elite")
	if not check(type_idx >= 0, "地圖名單含怪物 %s" % monster_id):
		return
	if not check(_enemy_view.is_vat_type(type_idx), "%s 已啟用 UV2 VAT MultiMesh" % monster_id):
		return
	check(
		_enemy_view.find_children("*", "SpringBoneSimulator3D", true, false).is_empty(),
		"怪群顯示節點不含任何 SpringBoneSimulator3D"
	)

	var asset: EnemyView.VatAsset = _enemy_view.vat_asset_of(type_idx)
	# 靜態擺拍期間暫停 Arena._process，避免單體走離鏡頭且遠離玩家灰盒膠囊
	_arena.set_process(false)
	var anchor: Vector2 = _arena.motor.position + Vector2(16.0, 0.0)

	# 1. 單體特寫：Idle / Move 4 相位 / Attack 峰值 / Death 末幀貼地
	_close_camera = Camera3D.new()
	_close_camera.fov = 34.0
	_arena.add_child(_close_camera)
	_close_camera.current = true

	_arena.enemies.spawn(type_idx, anchor)
	_enemy_view.review_yaw_override = 0.0
	var vat_sc: float = _enemy_view.vat_scale_of(type_idx)
	var h: float = maxf(asset.height_m * vat_sc, 0.5)
	var hover_y: float = asset.hover_z_m * vat_sc
	var mid_y: float = hover_y * 0.72 + h * 0.50
	var cam_y: float = hover_y * 0.85 + h * 0.78
	var dist_c: float = maxf(3.0, (h + hover_y) * 2.15)
	var death_anchor: Vector2 = (
		anchor if h < 1.35 else (anchor + Vector2(0.0, -0.55 * maxf(1.0, vat_sc)))
	)

	await _capture_pose(
		"01_idle_oblique_side", EnemyView.CLIP_IDLE, 0.30, anchor, 42.0, dist_c, cam_y, mid_y
	)
	await _capture_pose(
		"02_move_loop_00", EnemyView.CLIP_MOVE, 0.00, anchor, 72.0, dist_c, cam_y * 0.92, mid_y
	)
	await _capture_pose(
		"03_move_loop_25", EnemyView.CLIP_MOVE, 0.25, anchor, 72.0, dist_c, cam_y * 0.92, mid_y
	)
	await _capture_pose(
		"04_move_loop_50", EnemyView.CLIP_MOVE, 0.50, anchor, 72.0, dist_c, cam_y * 0.92, mid_y
	)
	await _capture_pose(
		"05_move_loop_75", EnemyView.CLIP_MOVE, 0.75, anchor, 72.0, dist_c, cam_y * 0.92, mid_y
	)
	await _capture_pose(
		"06_attack_peak",
		EnemyView.CLIP_ATTACK,
		asset.attack_peak_ratio,
		anchor,
		56.0 if h < 1.35 else 40.0,
		dist_c * 1.08,
		cam_y,
		mid_y
	)
	await _capture_pose(
		"07_death_final_ground",
		EnemyView.CLIP_DEATH,
		0.999,
		death_anchor,
		72.0 if h < 1.35 else 82.0,
		dist_c,
		0.72,
		0.20
	)
	if get_arg("side-gait", "off") == "on":
		var side_dist: float = maxf(3.3, h * 2.55)
		await _capture_pose(
			"10_gait_side_tuck",
			EnemyView.CLIP_MOVE,
			0.00,
			anchor,
			88.0,
			side_dist,
			mid_y + 0.12,
			mid_y
		)
		await _capture_pose(
			"11_gait_side_front_reach",
			EnemyView.CLIP_MOVE,
			0.167,
			anchor,
			88.0,
			side_dist,
			mid_y + 0.12,
			mid_y
		)
		await _capture_pose(
			"12_gait_side_rear_push",
			EnemyView.CLIP_MOVE,
			0.50,
			anchor,
			88.0,
			side_dist,
			mid_y + 0.12,
			mid_y
		)

	# 2. 狀態染色（正常／燃燒／凍結／中毒／受擊閃白／菁英 VAT 金框）並排檢查
	_arena.enemies.clear()
	_enemy_view.review_clip_override = EnemyView.CLIP_IDLE
	_enemy_view.review_phase_override = 0.25
	_enemy_view.review_yaw_override = 0.0
	var row_center: Vector2 = anchor
	var row_scale: float = maxf(1.0, h / 1.8)
	var row_step: float = (1.8 if hover_y > 0.1 else 1.2) * row_scale
	var offsets: Array[float] = [
		-2.5 * row_step,
		-1.5 * row_step,
		-0.5 * row_step,
		0.5 * row_step,
		1.5 * row_step,
		2.5 * row_step
	]
	var ids_spawned: PackedInt32Array = []
	for i: int in offsets.size():
		var ti: int = elite_idx if (i == 5 and elite_idx >= 0) else type_idx
		ids_spawned.append(_arena.enemies.spawn(ti, row_center + Vector2(offsets[i], 0.0)))
	_arena.enemies.statuses.flags[ids_spawned[1]] = EnemyStatuses.FLAG_BURN
	_arena.enemies.statuses.flags[ids_spawned[2]] = EnemyStatuses.FLAG_FREEZE
	_arena.enemies.statuses.flags[ids_spawned[3]] = EnemyStatuses.FLAG_POISON
	_arena.enemies.flash_timers[ids_spawned[4]] = _arena.enemies.hit_flash_time
	_aim_close_camera(
		row_center,
		8.0,
		(8.2 + hover_y * 4.2) * row_scale,
		(2.35 + hover_y * 0.75) * row_scale,
		(0.92 + hover_y * 0.65) * row_scale
	)
	_enemy_view.sync(0.0, _arena.motor.position)
	await wait_frames(3)
	await screenshot("08_status_elite_flash")

	# 3. 切回 55° 戰鬥鏡頭並恢復 Arena._process：200 隻怪群自動切換 Horde 低模＋擊殺屍體池
	_enemy_view.review_clip_override = -1
	_enemy_view.review_yaw_override = NAN
	_close_camera.current = false
	_close_camera.queue_free()
	_arena.camera.current = true
	if PilotAvatar.available():
		_arena._build_pilot_avatar()
	_arena.set_process(true)

	_arena.enemies.clear()
	var center: Vector2 = _arena.motor.position
	for k: int in 200:
		var ang: float = float(k) * 2.39996323
		var dist: float = 3.2 + sqrt(float(k)) * 0.95
		var pos: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
		var ti: int = elite_idx if (k % 25 == 0 and elite_idx >= 0) else type_idx
		_arena.enemies.spawn(ti, pos)

	await wait_frames(2)
	check(_enemy_view.is_using_horde_lod(type_idx), "200 隻同屏自動切換至怪群低模層（Horde LOD）")

	# 讓怪群朝玩家奔跑 0.45 秒，接著擊殺前排 22 隻測試死亡屍體池，再推進 0.95 秒截圖
	await wait_seconds(0.45)
	var killed: int = 0
	for idx: int in range(_arena.enemies.count - 1, -1, -1):
		if _arena.enemies.positions[idx].distance_to(center) < 7.2 and killed < 22:
			if _arena.enemies.damage(idx, 99999.0):
				killed += 1
	await wait_frames(3)
	check(
		_enemy_view.active_corpse_count() > 0, "擊殺後屍體池啟動（%d 具）" % _enemy_view.active_corpse_count()
	)
	await wait_seconds(0.95)
	await screenshot("09_combat_55deg_horde_200")


func _capture_pose(
	shot_name: String,
	clip_id: int,
	phase: float,
	pos: Vector2,
	yaw_deg: float,
	dist: float,
	cam_y: float,
	target_y: float
) -> void:
	_enemy_view.review_clip_override = clip_id
	_enemy_view.review_phase_override = phase
	_aim_close_camera(pos, yaw_deg, dist, cam_y, target_y)
	_enemy_view.sync(0.0, _arena.motor.position)
	await wait_frames(3)
	await screenshot(shot_name)


func _aim_close_camera(
	pos: Vector2, yaw_deg: float, dist: float, cam_y: float, target_y: float
) -> void:
	var rad: float = deg_to_rad(yaw_deg)
	var target: Vector3 = Vector3(pos.x, target_y, pos.y)
	# 模型正面朝 +Z，鏡頭置於正面偏右 yaw_deg 的斜側視角
	var offset: Vector3 = Vector3(sin(rad) * dist, cam_y - target_y, cos(rad) * dist)
	_close_camera.look_at_from_position(target + offset, target, Vector3.UP)
