class_name DodgeRules
extends RefCounted
## 閃避（SX-37，03-formulas.md 第 25 節）的純計算：方向與瞬移的落點。不依賴場景樹。
## 劍士衝刺（dash）、魔法師瞬移（blink）；狀態、冷卻與無敵時間在 PlayerMotor。

const KIND_DASH: String = "dash"
const KIND_BLINK: String = "blink"
## 瞬移落點的二分搜尋做到這個精度（公尺）。落點比這個值還近就留在原地（PlayerMotor）。
const LANDING_PRECISION: float = 0.01
## 向量長度平方小於這個值視為沒有方向。
const DIRECTION_EPSILON: float = 0.000001


## 閃避的方向（單位向量）：有移動輸入時照輸入（已相對鏡頭）；沒有輸入、正在點地移動時照往下一個
## 轉折點的方向（path_direction，沒有點地移動時是零向量）；都沒有時照面向。
static func direction(input: Vector2, path_direction: Vector2, facing: Vector2) -> Vector2:
	for candidate: Vector2 in [input, path_direction, facing]:
		if candidate.length_squared() > DIRECTION_EPSILON:
			return candidate.normalized()
	return Vector2(0.0, 1.0)


## 瞬移的落點：從 from 沿 direction（單位向量）最多 distance 公尺；半徑 radius 的圓一路不碰到障礙物、
## 不出地圖。路徑被擋時停在剛好擋住之前（沿線段二分搜尋到 LANDING_PRECISION），所以不會越過障礙物。
static func blink_landing(
	map: ArenaMap, from: Vector2, direction_unit: Vector2, distance: float, radius: float
) -> Vector2:
	var target: Vector2 = from + direction_unit * distance
	if map.segment_clear(from, target, radius):
		return target
	# 線段越短越不容易碰到東西（短的是長的的一部分），所以可以二分。
	var low: float = 0.0
	var high: float = 1.0
	while (high - low) * distance > LANDING_PRECISION:
		var middle: float = (low + high) * 0.5
		if map.segment_clear(from, from.lerp(target, middle), radius):
			low = middle
		else:
			high = middle
	return from.lerp(target, low)
