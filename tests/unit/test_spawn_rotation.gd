extends "res://tests/fixtures/baseline_test.gd"
## 生怪跟著邏輯視野旋轉：生成點、回收、圍攻潮、頭目都以旋轉後的矩形判斷「畫面外」；
## 寬螢幕的邏輯半寬。yaw 0 的結果和改動前逐位元相同，由 test_bot_run 與其他用凍結快照的測試保證。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 4242
const DELTA: float = 1.0 / 30.0
## 測試的鏡頭 yaw（度）。
const YAWS: Array[float] = [90.0, 37.0]
## 邊界上的點（環帶深度 0）算在矩形外，比較時留的誤差。
const EPSILON: float = 1.0e-3
const PICKS: int = 200

const GRUNT: int = 0
const MONSTERS: Array[Dictionary] = [
	{"id": "mob_test_grunt", "max_hp": 20.0, "move_speed": 0.0, "radius": 0.5, "spawn_weight": 1.0},
]
const ENEMY_CONFIG: Dictionary = {
	"capacity": 100,
	"hash_cell_size": 1.6,
	"separation_stiffness": 1.0,
	"core_ratio": 0.75,
	"soft_separation_rate": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 50.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const SPAWNER_CONFIG: Dictionary = {
	"max_alive": 100,
	"base_rate": 0.0,
	"rate_growth_per_minute": 0.0,
	"view_margin": 3.0,
	"band_width": 6.0,
	"placement_attempts": 8,
	"max_path_ratio": 2.0,
	"recycle_offscreen_time": 4.0,
	"recycle_distance": 45.0,
	"recycle_stall_time": 3.0,
	"recycle_per_step": 4,
	"recycle_check_interval": 0.25,
}
## 回收測試的視野（以原點為中心）。
const RECYCLE_RECT: Rect2 = Rect2(-12.0, -8.0, 24.0, 16.0)

var _map_data: Dictionary


func before_all() -> void:
	super()
	_map_data = GameData.get_map(MAP_ID)


func _make() -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(_map_data.get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.director = SpawnDirector.new(battle, _map_data, GameData.balance)
	return battle


func _frame(battle: Battle, yaw_deg: float) -> ViewFrame:
	return ViewFrame.around(
		battle.motor.position,
		ViewFrame.half_from(GameData.get_balance_section("camera")),
		deg_to_rad(yaw_deg)
	)


func _spawner_config() -> Dictionary:
	return GameData.get_balance_section("spawner")


## 點在 frame 外推 margin 的矩形之外（局部座標；邊界上的點也算外面）。
func _outside(frame: ViewFrame, margin: float, world: Vector2) -> bool:
	return not frame.rect.grow(margin - EPSILON).has_point(frame.to_local(world))


func test_spawn_points_follow_the_rotated_band() -> void:
	var margin: float = float(_spawner_config()["view_margin"])
	var band: float = float(_spawner_config()["band_width"])
	for yaw: float in YAWS:
		var battle: Battle = _make()
		var frame: ViewFrame = _frame(battle, yaw)
		var unrotated: Rect2 = ViewFrame.around(frame.pivot, frame.rect.size * 0.5).rect
		var picked: int = 0
		var inside_unrotated: int = 0
		for k: int in PICKS:
			var point: Vector2 = battle.spawner.pick_position(frame, 0.5)
			if not point.is_finite():
				continue
			picked += 1
			assert_true(_outside(frame, margin, point), "yaw %.0f：%s 在旋轉後的視野＋邊距外" % [yaw, point])
			assert_true(
				frame.rect.grow(margin + band + EPSILON).has_point(frame.to_local(point)),
				"yaw %.0f：%s 在環帶內" % [yaw, point]
			)
			if unrotated.grow(margin).has_point(point):
				inside_unrotated += 1
		assert_gt(picked, PICKS / 2, "yaw %.0f：大部分抽得到位置" % yaw)
		assert_gt(inside_unrotated, 0, "yaw %.0f：有些點落在沒旋轉的視野裡（環帶真的轉了）" % yaw)


func test_recycle_uses_the_rotated_frame() -> void:
	var margin: float = float(SPAWNER_CONFIG["view_margin"])
	for yaw: float in YAWS:
		var map: ArenaMap = ArenaMap.from_layout(
			{
				"bounds": {"min": [-70.0, -70.0], "max": [70.0, 70.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0]
			}
		)
		var manager: EnemyManager = EnemyManager.new(map, MONSTERS, ENEMY_CONFIG)
		var spawner: EnemySpawner = EnemySpawner.new(
			manager, map, Rng.new(7), MONSTERS, SPAWNER_CONFIG
		)
		var frame: ViewFrame = ViewFrame.new(Vector2.ZERO, deg_to_rad(yaw), RECYCLE_RECT)
		var unrotated: Rect2 = RECYCLE_RECT.grow(margin)
		# 在旋轉後的視野裡、沒旋轉的視野外：不回收。
		var corner: Vector2 = RECYCLE_RECT.end + Vector2(margin, margin) - Vector2(0.5, 0.5)
		var kept_at: Vector2 = frame.to_world(corner)
		# 在沒旋轉的視野裡、旋轉後的視野外：回收。
		var moved_at: Vector2 = -corner
		assert_false(unrotated.has_point(kept_at), "前提：%s 在沒旋轉的視野外" % kept_at)
		assert_true(unrotated.has_point(moved_at), "前提：%s 在沒旋轉的視野裡" % moved_at)
		assert_true(_outside(frame, margin, moved_at), "前提：%s 在旋轉後的視野外" % moved_at)
		var kept: int = manager.uids[manager.spawn(GRUNT, kept_at)]
		var moved: int = manager.uids[manager.spawn(GRUNT, moved_at)]
		var seconds: float = float(SPAWNER_CONFIG["recycle_offscreen_time"]) + 1.0
		for step: int in roundi(seconds / DELTA):
			spawner.step(DELTA, frame)
			manager.step(DELTA, Vector2.ZERO, 0.45)
		for index: int in manager.count:
			var position: Vector2 = manager.positions[index]
			if manager.uids[index] == kept:
				assert_eq(position, kept_at, "yaw %.0f：旋轉後視野裡的怪不搬" % yaw)
			elif manager.uids[index] == moved:
				assert_ne(position, moved_at, "yaw %.0f：旋轉後視野外的怪被搬走" % yaw)
				assert_true(_outside(frame, margin, position), "yaw %.0f：搬到旋轉後的視野外" % yaw)
		assert_eq(spawner.recycled_total, 1, "yaw %.0f：只回收一隻" % yaw)


func test_siege_ring_follows_the_rotated_frame() -> void:
	var ring_margin: float = float(GameData.get_balance_section("events")["siege"]["ring_margin"])
	for yaw: float in YAWS:
		var battle: Battle = _make()
		var frame: ViewFrame = _frame(battle, yaw)
		var spawned: int = battle.director.events.trigger_siege(battle, frame)
		assert_gt(spawned, 0, "yaw %.0f：圍攻潮有生怪" % yaw)
		for index: int in battle.enemies.count:
			var position: Vector2 = battle.enemies.positions[index]
			assert_true(
				_outside(frame, ring_margin, position), "yaw %.0f：%s 在旋轉後的圈外" % [yaw, position]
			)


func test_boss_arrives_outside_the_rotated_frame() -> void:
	var margin: float = (
		float(_spawner_config()["view_margin"])
		+ float(GameData.get_balance_section("director")["boss_extra_margin"])
	)
	for yaw: float in YAWS:
		var battle: Battle = _make()
		var frame: ViewFrame = _frame(battle, yaw)
		var index: int = battle.director.spawn_boss(battle, 0, frame)
		assert_ne(index, EnemyManager.NONE, "yaw %.0f：頭目登場" % yaw)
		var position: Vector2 = battle.enemies.positions[index]
		assert_true(_outside(frame, margin, position), "yaw %.0f：頭目在旋轉後的視野＋邊距外" % yaw)


## 成群的怪散在 group_spread 內，可能進到邊距裡，所以這裡只檢查邏輯視野本身。
func test_battle_step_spawns_in_the_rotated_band() -> void:
	var battle: Battle = _make()
	battle.director.elapsed = 60.0
	var frame: ViewFrame = _frame(battle, 90.0)
	var before: int = battle.enemies.count
	for k: int in roundi(2.0 / DELTA):
		var count: int = battle.enemies.count
		battle.step(DELTA, frame)
		for index: int in range(count, battle.enemies.count):
			assert_true(_outside(frame, 0.0, battle.enemies.positions[index]), "新生成的怪在旋轉後的視野外")
	assert_gt(battle.enemies.count, before, "兩秒內有生怪")


func test_wide_screen_logic_half() -> void:
	var camera: Dictionary = GameData.get_balance_section("camera")
	var half: Vector2 = ViewFrame.half_from(camera)
	var margin: float = float(_spawner_config()["view_margin"])
	var pitch: float = float(camera["pitch_deg"])
	var distance: float = float(camera["distance"])
	var fov: float = float(camera["fov_deg"])
	assert_eq(
		CameraMath.logic_half(half, pitch, distance, fov, 16.0 / 9.0, margin), half, "16:9 用原本的半寬"
	)
	var wide: Vector2 = CameraMath.logic_half(half, pitch, distance, fov, 32.0 / 9.0, margin)
	var corners: PackedVector2Array = CameraMath.footprint(pitch, distance, fov, 32.0 / 9.0)
	var widest: float = 0.0
	for corner: Vector2 in corners:
		widest = maxf(widest, absf(corner.x))
	assert_gt(wide.x, half.x, "32:9 的半寬變寬")
	assert_almost_eq(wide.x, widest - margin, 1e-4, "半寬 = 地面範圍半寬 − 邊距")
	assert_eq(wide.y, half.y, "半高不變")
