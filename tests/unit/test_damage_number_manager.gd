extends GutTest
## game/combat/damage_number_manager.gd：物件池輪流使用、壽命、上升。

const CONFIG: Dictionary = {"capacity": 3, "lifetime": 0.5, "rise_speed": 2.0, "start_height": 1.0}
const EPSILON: float = 0.0001


func test_spawn_and_expire() -> void:
	var numbers: DamageNumberManager = DamageNumberManager.new(CONFIG)
	assert_eq(numbers.active_count(), 0, "一開始沒有數字")
	var slot: int = numbers.spawn(Vector2(1.0, 2.0), 12.0)
	assert_eq(numbers.active_count(), 1, "顯示一個")
	assert_almost_eq(numbers.height_of(slot), 1.0, EPSILON, "起始高度")
	numbers.step(0.25)
	assert_almost_eq(numbers.height_of(slot), 1.5, EPSILON, "往上升")
	assert_true(numbers.is_active(slot), "還在顯示")
	numbers.step(0.25)
	assert_false(numbers.is_active(slot), "壽命到了就消失")


func test_pool_reuses_oldest_slot() -> void:
	var numbers: DamageNumberManager = DamageNumberManager.new(CONFIG)
	var slots: PackedInt32Array = []
	for k: int in 4:
		slots.append(numbers.spawn(Vector2.ZERO, float(k)))
	assert_eq(slots, PackedInt32Array([0, 1, 2, 0]), "滿了就覆蓋最舊的格位")
	assert_eq(numbers.values[0], 3.0, "最新的數值")
	assert_eq(numbers.serials[0], 2, "格位被使用兩次")
	assert_eq(numbers.active_count(), 3, "最多同時 3 個")
	assert_eq(numbers.total_spawned, 4, "累計數量")
	numbers.clear()
	assert_eq(numbers.active_count(), 0, "清空")
