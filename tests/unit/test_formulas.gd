extends GutTest
## core/formulas.gd 的測試。每個案例對應 docs/design/03-formulas.md 的測試向量。

## 文件的測試向量寫到小數第 3 位，容許誤差取半個末位。
const TOLERANCE: float = 0.0005

## 03-formulas.md 第 4 節：[急速, 冷卻倍率]
const COOLDOWN_VECTORS: Array[Array] = [
	[0.0, 1.000],
	[66.33, 0.601],
	[100.0, 0.500],
	[300.0, 0.250],
]


func test_cooldown_multiplier_vectors() -> void:
	for vector: Array in COOLDOWN_VECTORS:
		var haste: float = vector[0]
		var expected: float = vector[1]
		assert_almost_eq(
			Formulas.cooldown_multiplier(haste), expected, TOLERANCE, "急速 %s 的冷卻倍率" % haste
		)


func test_cooldown_multiplier_decreases_with_haste() -> void:
	assert_lt(Formulas.cooldown_multiplier(50.0), Formulas.cooldown_multiplier(10.0), "急速越高，冷卻倍率越低")
