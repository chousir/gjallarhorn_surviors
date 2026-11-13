extends GutTest
## game/combat/damage_number_manager.gd：物件池輪流使用、壽命、上升、玩家受傷數字的合併。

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


func _merging(merge: float) -> DamageNumberManager:
	var config: Dictionary = CONFIG.duplicate()
	config["player_hit_merge"] = merge
	return DamageNumberManager.new(config)


func test_player_hits_merge_within_window() -> void:
	var numbers: DamageNumberManager = _merging(0.25)
	var first: int = numbers.add_player_hit(Vector2(1.0, 1.0), 3.0)
	assert_eq(numbers.kinds[first], DamageNumberManager.KIND_PLAYER_HIT, "紅色受傷數字")
	numbers.step(0.1)
	var serial: int = numbers.serials[first]
	assert_eq(numbers.add_player_hit(Vector2(5.0, 5.0), 4.0), first, "0.25 秒內加到同一個數字")
	assert_almost_eq(numbers.values[first], 7.0, EPSILON, "3 + 4")
	assert_eq(numbers.serials[first], serial + 1, "顯示端會更新文字")
	assert_eq(numbers.positions[first], Vector2(1.0, 1.0), "位置維持第一下的")
	assert_eq(numbers.total_spawned, 1, "只顯示一個")
	numbers.step(0.2)
	var second: int = numbers.add_player_hit(Vector2(2.0, 2.0), 5.0)
	assert_ne(second, first, "超過 0.25 秒開新的數字")
	assert_almost_eq(numbers.values[second], 5.0, EPSILON, "新數字從 5 開始")
	assert_almost_eq(numbers.values[first], 7.0, EPSILON, "舊數字不變")


func test_player_hit_not_merged_into_reused_slot() -> void:
	var numbers: DamageNumberManager = _merging(0.25)
	var first: int = numbers.add_player_hit(Vector2.ZERO, 3.0)
	# 池子只有 3 格：再顯示 3 個怪物的傷害數字，受傷數字的格位被覆蓋。
	for k: int in 3:
		numbers.spawn(Vector2.ZERO, 10.0)
	var second: int = numbers.add_player_hit(Vector2.ZERO, 4.0)
	assert_eq(numbers.kinds[second], DamageNumberManager.KIND_PLAYER_HIT, "開新的受傷數字")
	assert_almost_eq(numbers.values[second], 4.0, EPSILON, "不加到被覆蓋的格位（%d）" % first)


func test_player_hits_without_merge_config_are_separate() -> void:
	var numbers: DamageNumberManager = _merging(0.0)
	var first: int = numbers.add_player_hit(Vector2.ZERO, 3.0)
	assert_ne(numbers.add_player_hit(Vector2.ZERO, 4.0), first, "合併時間 0 = 每一下一個數字")


func test_twenty_hits_per_second_use_few_slots() -> void:
	var numbers: DamageNumberManager = DamageNumberManager.new(
		GameData.get_balance_section("damage_numbers")
	)
	# 被包圍時每秒二十下，跑 3 秒：受傷數字同時最多 lifetime ÷ 0.25 + 1 個。
	var peak: int = 0
	for step: int in 180:
		if step % 3 == 0:
			numbers.add_player_hit(Vector2.ZERO, 2.0)
		numbers.step(1.0 / 60.0)
		peak = maxi(peak, numbers.active_count())
	var limit: int = ceili(numbers.lifetime / numbers.player_hit_merge) + 1
	assert_lte(peak, limit, "同時最多 %d 個受傷數字（%d）" % [limit, peak])
	assert_almost_eq(numbers.total_spawned, ceili(3.0 / 0.25), 1, "約每 0.25 秒一個")
