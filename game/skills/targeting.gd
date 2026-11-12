class_name Targeting
extends RefCounted
## 自動索敵（S1.4-06、S1.4-09）：射程內（以怪物身體計）的活怪當中，階級高的優先
## （菁英／頭目／災主優先於一般怪；同時有多種時取階級最高的【提案】），同階級取最近的。
## 普攻與所有技能共用。不依賴場景樹。


## 最優先的一個目標；沒有時回傳 EnemyManager.NONE。
static func best_target(enemies: EnemyManager, center: Vector2, reach: float) -> int:
	var best: int = EnemyManager.NONE
	var best_rank: int = -1
	var best_distance_sq: float = INF
	for index: int in enemies.query_circle(center, reach):
		var rank: int = enemies.type_rank[enemies.types[index]]
		var distance_sq: float = enemies.positions[index].distance_squared_to(center)
		if rank > best_rank or (rank == best_rank and distance_sq < best_distance_sq):
			best = index
			best_rank = rank
			best_distance_sq = distance_sq
	return best


## 依優先順序排好的前 count 個目標（多目標技能用）。
static func best_targets(
	enemies: EnemyManager, center: Vector2, reach: float, count: int
) -> PackedInt32Array:
	var candidates: Array[Vector3] = []
	for index: int in enemies.query_circle(center, reach):
		var rank: int = enemies.type_rank[enemies.types[index]]
		var distance_sq: float = enemies.positions[index].distance_squared_to(center)
		# 排序鍵：階級高的在前（取負號），同階級近的在前。
		candidates.append(Vector3(-rank, distance_sq, index))
	candidates.sort()
	var result: PackedInt32Array = []
	for k: int in mini(count, candidates.size()):
		result.append(int(candidates[k].z))
	return result
