extends GutTest
## game/pickups/pickup_manager.gd：魂晶的掉落、顏色階級、磁吸、拾取、容量滿時合併。

const CONFIG: Dictionary = {
	"capacity": 4,
	"magnet_radius": 3.0,
	"collect_radius": 0.5,
	"attract_speed": 5.0,
	"attract_acceleration": 10.0,
	"shard_tiers": [1.0, 4.0, 15.0],
}
const EPSILON: float = 0.0001

var _pickups: PickupManager


func before_each() -> void:
	_pickups = PickupManager.new(CONFIG)


func test_tiers_by_value() -> void:
	assert_eq(_pickups.tier_of(1.0), 0, "1 → 藍")
	assert_eq(_pickups.tier_of(3.9), 0, "3.9 → 藍")
	assert_eq(_pickups.tier_of(4.0), 1, "4 → 綠")
	assert_eq(_pickups.tier_of(14.0), 1, "14 → 綠")
	assert_eq(_pickups.tier_of(15.0), 2, "15 → 紅")
	assert_eq(_pickups.tier_of(500.0), 2, "更多仍是紅")


func test_shard_outside_magnet_stays() -> void:
	_pickups.drop(Vector2(10.0, 0.0), 2.0)
	for k: int in 30:
		_pickups.step(0.1, Vector2.ZERO)
	assert_eq(_pickups.count, 1, "磁吸範圍外的魂晶不動")
	assert_eq(_pickups.positions[0], Vector2(10.0, 0.0), "位置不變")
	assert_eq(_pickups.speeds[0], 0.0, "沒被吸住")


func test_magnet_pulls_and_collects() -> void:
	_pickups.drop(Vector2(2.5, 0.0), 2.0)
	_pickups.step(0.1, Vector2.ZERO)
	# 速度 5 + 加速度 10 × 0.1 = 6，這一步飛 0.6。
	assert_almost_eq(_pickups.positions[0].x, 1.9, EPSILON, "進入磁吸範圍就飛向玩家")
	var collected: float = 0.0
	for k: int in 10:
		_pickups.step(0.1, Vector2.ZERO)
		collected += _pickups.collected_xp
	assert_eq(_pickups.count, 0, "飛到玩家身上就被拾取")
	assert_almost_eq(collected, 2.0, EPSILON, "得到經驗")
	assert_eq(_pickups.total_collected, 1, "拾取數")


func test_attracted_shard_keeps_following() -> void:
	_pickups.drop(Vector2(2.9, 0.0), 1.0)
	_pickups.step(0.05, Vector2.ZERO)
	# 玩家跑到磁吸範圍外，被吸住的魂晶仍然追上來。
	var player: Vector2 = Vector2(-4.0, 0.0)
	var collected: float = 0.0
	for k: int in 40:
		_pickups.step(0.05, player)
		collected += _pickups.collected_xp
	assert_almost_eq(collected, 1.0, EPSILON, "被吸住的魂晶最後還是被拾取")


func test_does_not_overshoot_on_long_frame() -> void:
	_pickups.drop(Vector2(2.0, 0.0), 3.0)
	_pickups.step(1.0, Vector2.ZERO)
	assert_almost_eq(_pickups.collected_xp, 3.0, EPSILON, "長幀時直接拾取，不會飛過頭")
	assert_eq(_pickups.count, 0, "已移除")


func test_collects_several_in_one_step() -> void:
	_pickups.drop(Vector2(0.3, 0.0), 1.0)
	_pickups.drop(Vector2(0.0, -0.4), 2.0)
	_pickups.step(0.001, Vector2.ZERO)
	assert_almost_eq(_pickups.collected_xp, 3.0, EPSILON, "同一步拾取兩顆")


func test_full_capacity_merges_value() -> void:
	for k: int in 4:
		_pickups.drop(Vector2(10.0 + k, 0.0), 1.0)
	_pickups.drop(Vector2(-10.0, 0.0), 5.0)
	assert_eq(_pickups.count, 4, "數量不超過容量")
	assert_eq(_pickups.total_merged, 1, "記錄合併")
	var total: float = 0.0
	for index: int in _pickups.count:
		total += _pickups.values[index]
	assert_almost_eq(total, 9.0, EPSILON, "經驗沒有遺失")
	assert_eq(_pickups.tiers[0], 1, "合併後 6 點變成綠色")


func test_ignores_zero_value() -> void:
	_pickups.drop(Vector2.ZERO, 0.0)
	assert_eq(_pickups.count, 0, "沒有經驗的怪不掉魂晶")
