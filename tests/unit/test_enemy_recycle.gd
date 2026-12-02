extends GutTest
## 回收（docs/plans/phase-03a-review-fixes.md 第 2.2 節）：畫面外、流場沒算到／太遠／
## 路徑距離沒有縮短的一般怪，搬到新的、走得到的生成點；畫面內與正常前進的怪不搬；菁英以上不搬。

const DELTA: float = 1.0 / 30.0
const PLAYER: Vector2 = Vector2.ZERO
const PLAYER_RADIUS: float = 0.45
const GRUNT: int = 0
const ELITE: int = 1
const MONSTERS: Array[Dictionary] = [
	{"id": "mob_test_grunt", "max_hp": 20.0, "move_speed": 3.0, "radius": 0.5, "spawn_weight": 1.0},
	{
		"id": "mob_test_elite",
		"max_hp": 200.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"spawn_weight": 0.0,
		"rank": "elite"
	},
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
## 畫面範圍（以玩家為中心）。
const VIEW: Rect2 = Rect2(-12.0, -8.0, 24.0, 16.0)

var _map: ArenaMap
var _manager: EnemyManager
var _spawner: EnemySpawner
## 目前的玩家位置（畫面範圍以它為中心）。
var _player: Vector2 = PLAYER


## 140×140 的地圖：右下角有一個四面封死的房間（流場算不到裡面）。
func before_each() -> void:
	_map = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-70.0, -70.0], "max": [70.0, 70.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles":
				[
					{"shape": "box", "center": [40.0, 30.0], "size": [20.0, 1.0], "height": 3.0},
					{"shape": "box", "center": [40.0, 50.0], "size": [20.0, 1.0], "height": 3.0},
					{"shape": "box", "center": [30.0, 40.0], "size": [1.0, 20.0], "height": 3.0},
					{"shape": "box", "center": [50.0, 40.0], "size": [1.0, 20.0], "height": 3.0},
				],
			}
		)
	)
	_manager = EnemyManager.new(_map, MONSTERS, ENEMY_CONFIG)
	_spawner = EnemySpawner.new(_manager, _map, Rng.new(7), MONSTERS, SPAWNER_CONFIG)


## 跑 seconds 秒（生成器 → 怪物，和 Battle 相同的順序）。每次有怪被搬走時，檢查新的位置合格，
## 回傳被搬過的唯一識別碼。
func _run(seconds: float) -> Dictionary[int, bool]:
	var moved: Dictionary[int, bool] = {}
	for step: int in roundi(seconds / DELTA):
		var before: Dictionary[int, Vector2] = {}
		for index: int in _manager.count:
			before[_manager.uids[index]] = _manager.positions[index]
		_spawner.step(DELTA, _view())
		for index: int in _manager.count:
			var uid: int = _manager.uids[index]
			if before.has(uid) and before[uid].distance_to(_manager.positions[index]) > 2.0:
				moved[uid] = true
				_check_spawn_point(_manager.positions[index], _manager.radii[index])
		_manager.step(DELTA, _player, PLAYER_RADIUS)
	return moved


func _view() -> ViewFrame:
	return ViewFrame.from_rect(Rect2(VIEW.position + _player, VIEW.size))


func _check_spawn_point(point: Vector2, radius: float) -> void:
	var visible: Rect2 = _view().rect.grow(float(SPAWNER_CONFIG["view_margin"]))
	assert_false(visible.has_point(point), "搬到畫面外（%s）" % point)
	assert_false(_map.overlaps_circle(point, radius), "不壓到障礙物（%s）" % point)
	var path: float = _manager.flow.distance_at(point)
	var straight: float = point.distance_to(_manager.flow.target_point())
	assert_gte(path, 0.0, "流場算得到新的位置（%s）" % point)
	assert_lte(path, straight * 2.0, "路徑 %.1f ≤ 直線 %.1f × 2" % [path, straight])


func test_unreachable_and_far_enemies_are_recycled() -> void:
	# 10 隻在封死的房間裡（流場算不到）、10 隻在遠處空地（超過 recycle_distance，也超過流場範圍）。
	for k: int in 10:
		_manager.spawn(GRUNT, Vector2(34.0 + k, 36.0 + (k % 3) * 3.0))
		_manager.spawn(GRUNT, Vector2(-60.0 + k * 2.0, -60.0))
	var moved: Dictionary[int, bool] = _run(float(SPAWNER_CONFIG["recycle_offscreen_time"]) + 1.0)
	assert_eq(
		moved.size(), 20, "20 隻都在 %.0f 秒內被搬走" % (SPAWNER_CONFIG["recycle_offscreen_time"] + 1.0)
	)
	assert_eq(_spawner.recycled_total, 20, "回收次數")
	assert_eq(_manager.count, 20, "回收不會讓怪消失")
	for index: int in _manager.count:
		assert_eq(_manager.hp[index], 20.0, "保留 HP")


func test_visible_and_advancing_enemies_are_kept() -> void:
	# 畫面內 10 隻、畫面外但正常朝玩家走來的 10 隻（路徑距離 14～18，要走 4 秒以上才進畫面）。
	for k: int in 10:
		_manager.spawn(GRUNT, Vector2.from_angle(TAU * k / 10.0) * 6.0)
		_manager.spawn(GRUNT, Vector2.from_angle(TAU * k / 10.0 + 0.3) * (16.0 + k % 3))
	var moved: Dictionary[int, bool] = _run(60.0)
	assert_eq(moved.size(), 0, "60 秒內一隻都沒有被搬")
	assert_eq(_spawner.recycled_total, 0, "回收次數為 0")


func test_stalled_enemy_offscreen_is_recycled() -> void:
	# 被凍結在畫面外、路徑算得到也不遠：路徑距離一直沒有縮短。
	var index: int = _manager.spawn(GRUNT, Vector2(20.0, 0.0))
	_manager.statuses.apply_freeze(index, GRUNT, 30.0)
	assert_ne(_manager.statuses.flags[index], 0, "凍結中")
	var moved: Dictionary[int, bool] = _run(9.0)
	assert_eq(moved.size(), 1, "停住超過 recycle_stall_time 的怪被搬走")
	assert_eq(_manager.statuses.flags[0], 0, "搬走時清掉異常狀態")


func test_elites_are_never_recycled() -> void:
	var elite_start: Vector2 = Vector2(-60.0, -60.0)
	_manager.spawn(ELITE, elite_start)
	_manager.spawn(GRUNT, Vector2(-60.0, 60.0))
	var moved: Dictionary[int, bool] = _run(8.0)
	assert_eq(moved.size(), 1, "只有一般怪被搬")
	for index: int in _manager.count:
		if _manager.types[index] == ELITE:
			assert_false(moved.has(_manager.uids[index]), "菁英沒被搬")


func test_disabled_spawner_does_not_recycle() -> void:
	_spawner.enabled = false
	_manager.spawn(GRUNT, Vector2(-60.0, -60.0))
	var moved: Dictionary[int, bool] = _run(8.0)
	assert_eq(moved.size(), 0, "停用自動生成時也不回收")


func test_recycle_bookkeeping_follows_removal() -> void:
	for k: int in 3:
		_manager.spawn(GRUNT, Vector2(-60.0 + k * 3.0, -60.0))
	_run(2.0)
	assert_gte(_manager.offscreen_since[2], 0.0, "已經開始記錄畫面外的時間")
	var last_uid: int = _manager.uids[2]
	var since: float = _manager.offscreen_since[2]
	var best: float = _manager.best_path[2]
	_manager.damage(0, 1000.0)
	_manager.step(DELTA, PLAYER, PLAYER_RADIUS)
	assert_eq(_manager.uids[0], last_uid, "最後一隻搬到空位")
	assert_eq(_manager.offscreen_since[0], since, "回收紀錄跟著搬")
	assert_eq(_manager.best_path[0], best, "最短路徑紀錄跟著搬")
	var moved: Dictionary[int, bool] = _run(4.0)
	assert_eq(moved.size(), 2, "剩下的兩隻照樣被回收")


func test_without_recycle_config_nothing_moves() -> void:
	var config: Dictionary = SPAWNER_CONFIG.duplicate()
	for key: String in [
		"recycle_offscreen_time",
		"recycle_distance",
		"recycle_stall_time",
		"recycle_per_step",
		"recycle_check_interval"
	]:
		config.erase(key)
	_spawner = EnemySpawner.new(_manager, _map, Rng.new(7), MONSTERS, config)
	_manager.spawn(GRUNT, Vector2(-60.0, -60.0))
	assert_eq(_run(8.0).size(), 0, "沒寫回收設定時不回收（WP3A.4 之前的行為）")


func test_recycle_per_step_limit() -> void:
	for k: int in 40:
		_manager.spawn(GRUNT, Vector2(-60.0 + k, -60.0))
	var most: int = 0
	var seen: int = 0
	for step: int in roundi(8.0 / DELTA):
		_spawner.step(DELTA, ViewFrame.from_rect(VIEW))
		most = maxi(most, _spawner.recycled_total - seen)
		seen = _spawner.recycled_total
		_manager.step(DELTA, PLAYER, PLAYER_RADIUS)
	assert_eq(seen, 40, "40 隻都被搬走")
	assert_lte(
		most, int(SPAWNER_CONFIG["recycle_per_step"]), "每一步最多搬 recycle_per_step 隻（%d）" % most
	)


func test_never_seen_enemy_approaching_from_afar_is_kept() -> void:
	# 從沒進過畫面、在空地上從 29 單位外走來（畫面加邊距的右緣是 15，要走 4.7 秒才進畫面）。
	_manager.spawn(GRUNT, Vector2(29.0, 0.0))
	var moved: Dictionary[int, bool] = _run(10.0)
	assert_eq(moved.size(), 0, "一直在前進的怪沒被搬")
	assert_lt(_manager.positions[0].distance_to(_player), 3.0, "走到了玩家身邊")


func test_enemy_left_behind_walking_back_is_kept() -> void:
	# 先在畫面內，玩家瞬間移到 30 單位外並停住：怪在畫面外走回來（要好幾秒），一路在前進。
	_manager.spawn(GRUNT, Vector2(4.0, 0.0))
	_run(1.0)
	_player = Vector2(-30.0, 0.0)
	var moved: Dictionary[int, bool] = _run(12.0)
	assert_eq(moved.size(), 0, "被甩在後面、正在走回來的怪沒被搬")
	assert_lt(_manager.positions[0].distance_to(_player), 3.0, "走回到玩家身邊")


func test_enemy_falling_behind_a_fleeing_player_is_recycled() -> void:
	# 玩家一直以 5 單位／秒往左跑（每一步移動一點），怪（3 單位／秒）越落越遠：路徑距離只增不減。
	_manager.spawn(GRUNT, Vector2(4.0, 0.0))
	var moved: Dictionary[int, bool] = {}
	for step: int in roundi(12.0 / DELTA):
		_player.x -= 5.0 * DELTA
		moved.merge(_run(DELTA))
	assert_eq(moved.size(), 1, "追不上逃跑玩家的怪被搬到前面")
