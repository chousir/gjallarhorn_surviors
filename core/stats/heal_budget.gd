class_name HealBudget
extends RefCounted
## 吸血的每秒額度（03-formulas.md 第 10 節、SX-25；平衡區段 caps.lifesteal_per_second）。
## 令牌桶：容量與每秒回補都是「目前最大 HP × ratio」；ratio 0 表示不限（照原量回復）。
## 只管吸血（角色吸血、嗜血連斬、芬里爾之血）；擊殺回復、自然回復、烤肉、升級回復不經過這裡。
## 扣的是「實際回復的量」：HP 滿的時候吸血不消耗額度。不依賴場景樹。

## 每秒額度佔最大 HP 的比例；0 = 不限。
var ratio: float = 0.0
## 目前剩下的額度（HP）。負數表示「還沒用過」，第一次用時視為滿的。
var tokens: float = -1.0


func _init(per_second_ratio: float = 0.0) -> void:
	ratio = maxf(0.0, per_second_ratio)


func is_limited() -> bool:
	return ratio > 0.0


## 經過 delta 秒：依目前最大 HP 回補，最多回到容量。
func refill(delta: float, max_hp: float) -> void:
	if not is_limited():
		return
	var capacity: float = maxf(0.0, max_hp) * ratio
	if tokens < 0.0:
		tokens = capacity
		return
	tokens = minf(capacity, tokens + capacity * maxf(0.0, delta))


## 想回復 amount 時這次最多能回多少（不扣額度）。
func allowance(amount: float, max_hp: float) -> float:
	if not is_limited():
		return amount
	if tokens < 0.0:
		tokens = maxf(0.0, max_hp) * ratio
	return clampf(amount, 0.0, tokens)


## 實際回復了 healed，從額度扣掉。
func spend(healed: float) -> void:
	if is_limited() and healed > 0.0:
		tokens = maxf(0.0, tokens - healed)
