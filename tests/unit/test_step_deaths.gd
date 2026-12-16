extends GutTest
## EnemyManager.steps 與 step_deaths、step_death_types、step_death_velocities（EnemyVat 用來放屍體）：
## 只記被擊殺的（回收、清場不算），每隻記一次；停住的步不前進；移除時搬動位子不會記錯隻。

const SLOW: int = 0
const FAST: int = 1
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_slow",
		"max_hp": 50.0,
		"move_speed": 1.0,
		"radius": 0.4,
		"contact_damage": 1.0
	},
	{
		"id": "mob_test_fast",
		"max_hp": 10.0,
		"move_speed": 4.0,
		"radius": 0.4,
		"contact_damage": 1.0
	},
]
const CONFIG: Dictionary = {
	"capacity": 120,
	"hash_cell_size": 2.0,
	"separation_stiffness": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 60.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const DELTA: float = 1.0 / 60.0
const PLAYER_RADIUS: float = 0.45
const HUGE_DAMAGE: float = 1.0e6
## 被打死的怪下一步才移除，那一步還會走最後一小段（或被推開一點）：位置的容許誤差（公尺）。
const LAST_STEP: float = 0.3

var _manager: EnemyManager


func before_each() -> void:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)
	_manager = EnemyManager.new(map, MONSTERS, CONFIG)


func _step(delta: float = DELTA) -> void:
	_manager.step(delta, Vector2.ZERO, PLAYER_RADIUS)


func test_kill_is_recorded_in_the_step_that_removes_it() -> void:
	_manager.spawn(SLOW, Vector2(10.0, 0.0))
	_manager.spawn(FAST, Vector2(0.0, 12.0))
	_manager.spawn(SLOW, Vector2(-10.0, 0.0))
	for k: int in 10:
		_step()
	assert_eq(_manager.step_deaths.size(), 0, "沒有死的")
	var at: Vector2 = _manager.positions[1]
	assert_true(_manager.damage(1, HUGE_DAMAGE), "打死中間那隻")
	_step()
	assert_eq(_manager.count, 2, "移除了")
	assert_eq(_manager.step_death_types, PackedInt32Array([FAST]), "種類")
	assert_eq(_manager.step_deaths.size(), 1, "記一次")
	assert_lt(_manager.step_deaths[0].distance_to(at), LAST_STEP, "死亡位置")
	assert_lt(_manager.step_death_velocities[0].y, 0.0, "死前朝玩家走")
	_step()
	assert_eq(_manager.step_deaths.size(), 0, "下一步就清掉")
	assert_eq(_manager.step_death_types.size(), 0)
	assert_eq(_manager.step_death_velocities.size(), 0)


func test_despawn_and_clear_are_not_deaths() -> void:
	for k: int in 4:
		_manager.spawn(SLOW, Vector2(6.0 + k * 3.0, 0.0))
	_manager.despawn(0)
	_manager.damage(3, HUGE_DAMAGE)
	_step()
	assert_eq(_manager.step_removed_uids.size(), 2, "兩隻都移除")
	assert_eq(_manager.step_deaths.size(), 1, "只有被打死的算")
	_manager.damage(0, HUGE_DAMAGE)
	_manager.clear()
	_manager.spawn(FAST, Vector2(8.0, 0.0))
	_manager.despawn(0)
	_step()
	assert_eq(_manager.step_deaths.size(), 0, "清場前的擊殺不會算到後來用同一格的怪")


func test_steps_only_count_when_time_moves() -> void:
	_manager.spawn(SLOW, Vector2(10.0, 0.0))
	assert_eq(_manager.steps, 0)
	_step()
	_step()
	assert_eq(_manager.steps, 2)
	_step(0.0)
	assert_eq(_manager.steps, 2, "停住的步不算")


## 長時間隨機生成、擊殺、回收：每一步的紀錄依移除的順序，就是那一步移除的、被打死的怪。
func test_bookkeeping_matches_random_kills() -> void:
	var rng: Rng = Rng.new(20261216)
	var recorded: int = 0
	var wrong: int = 0
	for k: int in 1500:
		while _manager.count < 100 and rng.randf() < 0.8:
			var spot: Vector2 = Vector2.from_angle(rng.randf() * TAU) * (5.0 + rng.randf() * 30.0)
			_manager.spawn(rng.randi_range(SLOW, FAST), spot)
		# 這一步打死的：識別碼 → [種類, 位置]。
		var killed: Dictionary[int, Array] = {}
		for hit: int in rng.randi_range(0, 4):
			if _manager.count == 0:
				break
			var index: int = rng.randi_range(0, _manager.count - 1)
			if rng.randf() < 0.3:
				_manager.despawn(index)
			elif _manager.damage(index, HUGE_DAMAGE):
				killed[_manager.uids[index]] = [_manager.types[index], _manager.positions[index]]
		_step()
		var slot: int = 0
		for uid: int in _manager.step_removed_uids:
			if not killed.has(uid):
				continue
			if (
				slot >= _manager.step_deaths.size()
				or _manager.step_death_types[slot] != int(killed[uid][0])
				or _manager.step_deaths[slot].distance_to(killed[uid][1]) > LAST_STEP
			):
				wrong += 1
			slot += 1
		if slot != killed.size() or slot != _manager.step_deaths.size():
			wrong += 1
		recorded += _manager.step_deaths.size()
	assert_eq(wrong, 0, "每一步的數量、種類、位置都對得上")
	assert_gt(recorded, 1000, "真的殺了很多隻")
	assert_eq(recorded, _manager.total_kills, "累計等於擊殺總數")
