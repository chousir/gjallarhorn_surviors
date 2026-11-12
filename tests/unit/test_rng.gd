extends GutTest
## core/rng.gd：可指定種子的亂數服務（03-formulas.md 第 20 節）。

const SAMPLES: int = 20000


func _sequence(rng: Rng, length: int) -> PackedFloat32Array:
	var values: PackedFloat32Array = []
	for index: int in length:
		values.append(rng.randf())
	return values


func test_same_seed_gives_same_sequence() -> void:
	assert_eq(_sequence(Rng.new(1234), 20), _sequence(Rng.new(1234), 20), "同種子同序列")


func test_different_seeds_give_different_sequences() -> void:
	assert_ne(_sequence(Rng.new(1), 20), _sequence(Rng.new(2), 20), "不同種子不同序列")


func test_setting_seed_restarts_sequence() -> void:
	var rng: Rng = Rng.new(77)
	var first: PackedFloat32Array = _sequence(rng, 10)
	rng.seed = 77
	assert_eq(rng.seed, 77, "讀回種子")
	assert_eq(_sequence(rng, 10), first, "重設同一個種子後序列從頭開始")


func test_random_seed_is_readable_and_reproducible() -> void:
	var rng: Rng = Rng.new()
	var first: PackedFloat32Array = _sequence(rng, 10)
	assert_eq(_sequence(Rng.new(rng.seed), 10), first, "隨機取的種子可以讀出來重現")


func test_ranges() -> void:
	var rng: Rng = Rng.new(5)
	for index: int in 200:
		var value: float = rng.randf_range(-2.0, 3.0)
		assert_between(value, -2.0, 3.0, "randf_range 在範圍內")
		var whole: int = rng.randi_range(1, 3)
		assert_between(whole, 1, 3, "randi_range 在範圍內")


func test_chance_edges_and_frequency() -> void:
	var rng: Rng = Rng.new(9)
	assert_false(rng.chance(0.0), "機率 0 一定不中")
	assert_false(rng.chance(-1.0), "負機率一定不中")
	assert_true(rng.chance(1.0), "機率 1 一定中")
	assert_true(rng.chance(2.0), "超過 1 一定中")
	var hits: int = 0
	for index: int in SAMPLES:
		if rng.chance(0.25):
			hits += 1
	assert_almost_eq(float(hits) / SAMPLES, 0.25, 0.02, "機率 25% 的命中比例")


func test_pick_weighted_follows_weights() -> void:
	var rng: Rng = Rng.new(11)
	var weights: PackedFloat32Array = [1.0, 0.0, 3.0]
	var counts: PackedInt32Array = [0, 0, 0]
	for index: int in SAMPLES:
		counts[rng.pick_weighted(weights)] += 1
	assert_eq(counts[1], 0, "權重 0 的項目不會被抽到")
	assert_almost_eq(float(counts[0]) / SAMPLES, 0.25, 0.02, "權重 1：3 的比例")
	assert_almost_eq(float(counts[2]) / SAMPLES, 0.75, 0.02, "權重 1：3 的比例")


func test_pick_weighted_without_valid_weights() -> void:
	var rng: Rng = Rng.new(3)
	assert_eq(rng.pick_weighted(PackedFloat32Array()), -1, "空陣列")
	assert_eq(rng.pick_weighted(PackedFloat32Array([0.0, 0.0])), -1, "全部為 0")
	assert_eq(rng.pick_weighted(PackedFloat32Array([0.0, 2.0])), 1, "只有一個有權重")
