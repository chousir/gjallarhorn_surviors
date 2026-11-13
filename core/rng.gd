class_name Rng
extends RefCounted
## 可指定種子的亂數服務（03-formulas.md 第 20 節）。
##
## 所有機率判定都經過這裡；測試與 bot 模擬給固定種子，同一個種子一定得到同一串結果。
## 不依賴場景樹。

## 建構時傳入這個值表示「隨機取一個種子」。
const RANDOM_SEED: int = -1

## 目前的種子。指定後亂數序列從頭開始。
var seed: int:
	get:
		return _seed
	set(value):
		_seed = value
		_generator.seed = value

## 產生器目前的狀態（唯讀；測試用來確認某個操作沒有用到亂數）。
var state: int:
	get:
		return _generator.state

var _seed: int = 0
var _generator: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_value: int = RANDOM_SEED) -> void:
	if seed_value == RANDOM_SEED:
		_generator.randomize()
		seed = int(_generator.randi())
	else:
		seed = seed_value


## [0, 1] 的均勻亂數。
func randf() -> float:
	return _generator.randf()


## [from, to] 的均勻亂數。
func randf_range(from: float, to: float) -> float:
	return _generator.randf_range(from, to)


## [from, to]（含兩端）的整數。
func randi_range(from: int, to: int) -> int:
	return _generator.randi_range(from, to)


## 以 probability（0～1）的機率回傳 true；≤ 0 一定是 false，≥ 1 一定是 true。
func chance(probability: float) -> bool:
	if probability <= 0.0:
		return false
	if probability >= 1.0:
		return true
	return _generator.randf() < probability


## 依權重抽一個索引；權重不可為負。全部為 0 或陣列為空時回傳 -1。
func pick_weighted(weights: PackedFloat32Array) -> int:
	var total: float = 0.0
	for weight: float in weights:
		total += maxf(weight, 0.0)
	if total <= 0.0:
		return -1
	var roll: float = _generator.randf() * total
	var last_valid: int = -1
	for index: int in weights.size():
		var weight: float = maxf(weights[index], 0.0)
		if weight <= 0.0:
			continue
		last_valid = index
		if roll < weight:
			return index
		roll -= weight
	# 浮點誤差讓 roll 剛好落在總和上時，回傳最後一個有權重的項目。
	return last_valid
