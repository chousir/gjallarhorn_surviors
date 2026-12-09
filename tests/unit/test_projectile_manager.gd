extends GutTest
## game/combat/projectile_manager.gd 與 EnemyManager.query_segment：飛行、命中第一隻、長幀不穿透、
## 障礙物、射程、容量。

const RUNNER: int = 0
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_runner",
		"max_hp": 8.0,
		"move_speed": 4.0,
		"radius": 0.35,
		"contact_damage": 3.0
	},
]
const ENEMY_CONFIG: Dictionary = {
	"capacity": 50,
	"hash_cell_size": 2.0,
	"separation_stiffness": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 30.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const SPEED: float = 20.0
const RADIUS: float = 0.25
const VEC_EPSILON: Vector2 = Vector2(0.0001, 0.0001)

var _map: ArenaMap
var _enemies: EnemyManager
var _projectiles: ProjectileManager
var _log: HitLog


## 中間一道牆（x 4～5、z −3～3）。
func before_each() -> void:
	_map = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles":
				[{"shape": "box", "center": [4.5, 0.0], "size": [1.0, 6.0], "height": 2.0}],
			}
		)
	)
	_enemies = EnemyManager.new(_map, MONSTERS, ENEMY_CONFIG)
	_projectiles = ProjectileManager.new(_map, {"capacity": 3, "lifetime_slack": 1.0})
	_log = HitLog.new()


func _spawn(points: Array[Vector2]) -> void:
	for point: Vector2 in points:
		_enemies.spawn(RUNNER, point)
	_enemies.grid.rebuild(_enemies.positions, _enemies.count)


func _fire(origin: Vector2, direction: Vector2, reach: float = 15.0) -> bool:
	return _projectiles.fire(origin, direction, SPEED, RADIUS, 5.0, reach, "mg_basic")


func test_flies_straight_and_expires_after_range() -> void:
	_fire(Vector2(0.0, 0.0), Vector2(0.0, 1.0), 10.0)
	_projectiles.step(0.1, _enemies, _log)
	assert_almost_eq(_projectiles.positions[0], Vector2(0.0, 2.0), VEC_EPSILON, "每秒 20 單位")
	for k: int in 3:
		_projectiles.step(0.1, _enemies, _log)
	assert_eq(_projectiles.count, 1, "還在飛（8 單位）")
	_projectiles.step(0.15, _enemies, _log)
	assert_eq(_projectiles.count, 0, "飛完射程 10 就消失")


func test_hits_first_enemy_along_path_only() -> void:
	_spawn([Vector2(-6.0, 0.0), Vector2(-3.0, 0.2)])
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	# 一步走 6 單位，同時掃過兩隻：只打中比較近的那隻。
	_projectiles.step(0.3, _enemies, _log)
	assert_eq(_log.size(), 1, "只命中一次")
	assert_eq(_log.positions[0], Vector2(-3.0, 0.2), "命中路徑上第一隻")
	assert_eq(_projectiles.count, 0, "命中後消失（階段 1 沒有貫穿）")
	assert_eq(_projectiles.total_hits, 1, "命中數")


func test_long_frame_does_not_tunnel_through_small_enemy() -> void:
	_spawn([Vector2(0.0, -5.0)])
	_fire(Vector2(0.0, 0.0), Vector2(0.0, -1.0))
	# 0.5 秒走 10 單位，一步就越過了半徑 0.35 的怪。
	_projectiles.step(0.5, _enemies, _log)
	assert_eq(_log.size(), 1, "仍然命中")


func test_misses_enemy_beside_path() -> void:
	_spawn([Vector2(-3.0, 0.7)])
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	_projectiles.step(0.3, _enemies, _log)
	assert_eq(_log.size(), 0, "離路徑 0.7 > 半徑和 0.6，沒有命中")
	assert_eq(_projectiles.count, 1, "繼續飛")


func test_dead_enemy_does_not_absorb_projectile() -> void:
	_spawn([Vector2(-3.0, 0.0)])
	_enemies.damage(0, 100.0)
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	_projectiles.step(0.3, _enemies, _log)
	assert_eq(_log.size(), 0, "已死的怪不會擋下投射物")


func test_obstacle_stops_projectile() -> void:
	_enemies.grid.rebuild(_enemies.positions, 0)
	_fire(Vector2(0.0, 0.0), Vector2(1.0, 0.0))
	_projectiles.step(0.1, _enemies, _log)
	assert_eq(_projectiles.count, 1, "還沒到牆")
	_projectiles.step(0.1, _enemies, _log)
	assert_eq(_projectiles.count, 0, "撞到 x = 4 的牆就消失")
	assert_eq(_log.size(), 0, "沒有命中任何怪")


func test_leaving_map_removes_projectile() -> void:
	_enemies.grid.rebuild(_enemies.positions, 0)
	_fire(Vector2(0.0, 18.0), Vector2(0.0, 1.0))
	_projectiles.step(0.2, _enemies, _log)
	assert_eq(_projectiles.count, 0, "飛出地圖邊界就消失")


func test_capacity_drops_extra_shots() -> void:
	for k: int in 3:
		assert_true(_fire(Vector2.ZERO, Vector2.UP), "第 %d 顆" % (k + 1))
	assert_false(_fire(Vector2.ZERO, Vector2.UP), "滿了")
	assert_eq(_projectiles.count, 3, "數量不超過容量")
	assert_eq(_projectiles.total_dropped, 1, "記錄放棄的發射數")


func test_removal_keeps_remaining_projectiles() -> void:
	_spawn([Vector2(-3.0, 0.0)])
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	_fire(Vector2(0.0, 0.0), Vector2(0.0, 1.0))
	_fire(Vector2(0.0, 0.0), Vector2(0.0, -1.0))
	_projectiles.step(0.2, _enemies, _log)
	assert_eq(_projectiles.count, 2, "命中的那顆移除，其他兩顆保留")
	var directions: Array[Vector2] = [_projectiles.velocities[0], _projectiles.velocities[1]]
	assert_has(directions, Vector2(0.0, SPEED), "往下的還在")
	assert_has(directions, Vector2(0.0, -SPEED), "往上的還在")


## 同一輪打到同一隻怪才衰減；貫穿到別隻照常 100%（M-51.3）。
func test_volley_falloff_only_on_same_target() -> void:
	_spawn([Vector2(-2.0, 0.0), Vector2(-3.5, 0.0)])
	_enemies.hp[0] = 1.0e6
	_enemies.hp[1] = 1.0e6
	var volley: int = _projectiles.new_volley()
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	_projectiles.set_last_volley(volley, 0.65)
	_projectiles.set_last_pierce(0.0, 1)
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	_projectiles.set_last_volley(volley, 0.65)
	for k: int in 20:
		_projectiles.step(1.0 / 30.0, _enemies, _log)
	# 第一顆打 0（100%）再穿過去打 1（別隻 100%）；第二顆打 0（同一隻，65%）。
	var by_target: Dictionary = {0: [], 1: []}
	for k: int in _log.size():
		(by_target[_log.indices[k]] as Array).append(_log.amounts[k])
	assert_eq(by_target[1], [5.0], "貫穿到別隻不衰減")
	var first: Array = by_target[0]
	first.sort()
	assert_almost_eq(float(first[0]), 5.0 * 0.65, 0.0001, "同一隻第 2 發 65%")
	assert_almost_eq(float(first[1]), 5.0, 0.0001)
	assert_eq(_projectiles.volley_count(), 0, "全部消失後刪掉這一輪")


## 搬移移除時，輪的編號跟著搬；clear 也清掉進行中的輪。
func test_removal_keeps_volley_membership() -> void:
	_spawn([Vector2(-3.0, 0.0)])
	var volley: int = _projectiles.new_volley()
	_fire(Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	_projectiles.set_last_volley(volley, 0.65)
	_fire(Vector2(0.0, 0.0), Vector2(0.0, 1.0))
	_fire(Vector2(0.0, 0.0), Vector2(0.0, -1.0))
	_projectiles.set_last_volley(volley, 0.65)
	_projectiles.step(0.2, _enemies, _log)
	assert_eq(_projectiles.count, 2)
	assert_eq(_projectiles.volleys[0], volley, "最後一顆搬到空位，編號跟著搬")
	assert_eq(_projectiles.volleys[1], 0, "沒加入的那顆")
	assert_eq(_projectiles.volley_count(), 1, "還有一顆在飛")
	_projectiles.clear()
	assert_eq(_projectiles.volley_count(), 0)


## 爆擊的投射物帶著爆擊倍率：命中時 HitLog 記下未爆擊的傷害（持續傷害的基準）。
func test_crit_multiplier_reaches_hit_log() -> void:
	_spawn([Vector2(-3.0, 0.0)])
	_projectiles.fire(Vector2.ZERO, Vector2(-1.0, 0.0), SPEED, RADIUS, 9.0, 15.0, "x", true)
	_projectiles.set_last_crit_multiplier(1.8)
	_projectiles.step(0.2, _enemies, _log)
	assert_eq(_log.size(), 1)
	assert_almost_eq(_log.plain_amounts[0], 5.0, 0.0001, "9 ÷ 1.8")
	assert_almost_eq(_log.base_amounts[0], 9.0, 0.0001)
