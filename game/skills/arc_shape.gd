class_name ArcShape
extends RefCounted
## 扇形判定（WP3B.2 起由普攻的被動「橫掃」使用；原本在 ArcBehavior，主動技能橫掃退場後搬到這裡）。
## 怪物的身體只要有一部分進入扇形就算在裡面；貼在玩家身上的怪不論方向都算（揮刀的人身邊沒有死角）。
## 只做幾何，不檢查視線（呼叫端用 Targeting.visible_only 過濾）。不依賴場景樹。

## 怪物中心幾乎與玩家重疊時，視為在扇形內。
const MIN_DISTANCE: float = 0.0001


## 以 center 為圓心、朝 aim（單位向量）、半徑 radius、半角 half_angle（弧度）的扇形內的所有怪物索引。
static func targets(
	enemies: EnemyManager,
	center: Vector2,
	player_radius: float,
	aim: Vector2,
	radius: float,
	half_angle: float
) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for index: int in enemies.query_circle(center, radius):
		var offset: Vector2 = enemies.positions[index] - center
		var distance: float = offset.length()
		var body: float = enemies.radii[index]
		if distance <= body + player_radius or distance < MIN_DISTANCE:
			result.append(index)
			continue
		# 身體的一部分進入扇形：中心偏離 aim 的角度 ≤ 半角 + 身體所張的半角。
		var spread: float = asin(minf(1.0, body / distance))
		if absf(aim.angle_to(offset)) <= half_angle + spread:
			result.append(index)
	return result
