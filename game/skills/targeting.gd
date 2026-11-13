class_name Targeting
extends RefCounted
## 自動索敵（S1.4-06、S1.4-09）：射程內（以怪物身體計）的活怪當中，階級高的優先
## （菁英／頭目／災主優先於一般怪；同時有多種時取階級最高的【提案】），同階級取最近的。
## 視線（D-10）：只挑從索敵中心看得到的怪（ArenaMap.line_of_sight 到怪物中心）。範圍內沒有障礙物時
## 整個略過檢查；有障礙物時依優先順序由前往後檢查，取夠數量就停，不會對每個候選都檢查。
## 普攻與所有技能共用；範圍類技能的命中也用 visible_only 過濾。不依賴場景樹。


## 最優先的一個看得到的目標；沒有時回傳 EnemyManager.NONE。
## 依掃描順序只在「比目前最好的更優先」時才檢查視線，所以檢查次數遠少於候選數。
static func best_target(enemies: EnemyManager, center: Vector2, reach: float) -> int:
	var check_sight: bool = needs_sight(enemies, center, reach)
	var best: int = EnemyManager.NONE
	var best_rank: int = -1
	var best_distance_sq: float = INF
	for index: int in enemies.query_circle(center, reach):
		var rank: int = enemies.type_rank[enemies.types[index]]
		var distance_sq: float = enemies.positions[index].distance_squared_to(center)
		if rank < best_rank or (rank == best_rank and distance_sq >= best_distance_sq):
			continue
		if check_sight and not enemies.map.line_of_sight(center, enemies.positions[index]):
			continue
		best = index
		best_rank = rank
		best_distance_sq = distance_sq
	return best


## 依優先順序排好的前 count 個看得到的目標（多目標技能用）。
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
	var check_sight: bool = needs_sight(enemies, center, reach)
	var result: PackedInt32Array = []
	for candidate: Vector3 in candidates:
		if result.size() >= count:
			break
		var index: int = int(candidate.z)
		if check_sight and not enemies.map.line_of_sight(center, enemies.positions[index]):
			continue
		result.append(index)
	return result


## 從 from 看不看得到怪物 index。
static func can_see(enemies: EnemyManager, from: Vector2, index: int) -> bool:
	return enemies.map.line_of_sight(from, enemies.positions[index])


## 只留下從 from 看得到的怪（範圍類技能的命中）。radius：indices 所在範圍的半徑（以怪物身體計，
## 同 query_circle 的半徑），範圍內沒有障礙物時原樣回傳。
static func visible_only(
	enemies: EnemyManager, from: Vector2, radius: float, indices: PackedInt32Array
) -> PackedInt32Array:
	if not needs_sight(enemies, from, radius):
		return indices
	var result: PackedInt32Array = []
	for index: int in indices:
		if enemies.map.line_of_sight(from, enemies.positions[index]):
			result.append(index)
	return result


## 以 center 為中心、半徑 reach（以怪物身體計）的範圍內有沒有可能擋住視線的障礙物。
## 範圍內的怪物中心離 center 最多 reach + 最大怪物半徑，所以只要這個圓內沒有障礙物，全部都看得到。
static func needs_sight(enemies: EnemyManager, center: Vector2, reach: float) -> bool:
	return enemies.map.obstacle_within(center, reach + enemies.max_radius)
