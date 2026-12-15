class_name BotProps
extends RefCounted
## RunBot 怎麼用場地機關（M-46）【提案】：附近完好的機關，效果半徑裡聚了夠多怪時，站到機關背對怪群的
## 那一側——怪、機關、自己排成一線，普攻與投射物打向怪群時順路打到機關。遠程站在爆炸半徑外；近戰站在
## 揮砍打得到的距離，預備的預警圈出來後照一般的預警離開（或閃避）。
## 資源物：順路的走過去打碎，碎銀袋走過去撿。參數是 bot 的行為設定，不是遊戲數值。

## 走去打碎的資源物最遠多遠（順路才去）。
const CRATE_RANGE: float = 8.0
## 看多遠的機關、效果半徑裡至少幾隻怪才值得炸。
const LURE_RANGE: float = 10.0
const LURE_COUNT: int = 6
## 近戰離機關（中心）多遠：普攻射程的比例；遠程離爆炸邊緣多遠（公尺）。
const MELEE_STAND_RATIO: float = 0.8
const RANGED_MARGIN: float = 1.5


## 引怪要站的位置；沒有值得炸的機關時 Vector2.INF。
static func lure_point(battle: Battle, position: Vector2) -> Vector2:
	var props: MapInteractables = battle.interactables
	if props == null or props.paused:
		return Vector2.INF
	var enemies: EnemyManager = battle.enemies
	var best: Vector2 = Vector2.INF
	var best_count: int = LURE_COUNT - 1
	for k: int in props.count():
		if props.states[k] != MapInteractables.STATE_IDLE:
			continue
		var point: Vector2 = props.positions[k]
		if point.distance_squared_to(position) > LURE_RANGE * LURE_RANGE:
			continue
		var spec: Dictionary = props.spec(k)
		if str(spec.get("kind", "")) != MapInteractables.KIND_HAZARD:
			continue
		var radius: float = float(spec.get("radius", 0.0))
		var near: PackedInt32Array = enemies.query_circle(point, radius)
		if near.size() <= best_count:
			continue
		var center: Vector2 = Vector2.ZERO
		for index: int in near:
			center += enemies.positions[index]
		center /= float(near.size())
		var away: Vector2 = (point - center).normalized()
		if away == Vector2.ZERO:
			away = (position - point).normalized()
		var stand: float = (
			battle.attack.reach * MELEE_STAND_RATIO
			if battle.attack.is_melee()
			else minf(radius + RANGED_MARGIN, battle.attack.reach * MELEE_STAND_RATIO)
		)
		best = point + away * stand
		best_count = near.size()
	return best


## 最近的碎銀袋或完好的資源物（CRATE_RANGE 內）；沒有時 Vector2.INF。
static func crate_point(battle: Battle, position: Vector2) -> Vector2:
	var props: MapInteractables = battle.interactables
	if props == null or not battle.loot_enabled:
		return Vector2.INF
	var best: Vector2 = Vector2.INF
	var best_sq: float = CRATE_RANGE * CRATE_RANGE
	for index: int in props.loot.bags.count:
		var bag_sq: float = props.loot.bags.positions[index].distance_squared_to(position)
		if bag_sq < best_sq:
			best_sq = bag_sq
			best = props.loot.bags.positions[index]
	for k: int in props.count():
		if props.type_loot[props.types[k]] == 0 or not props.is_live(k):
			continue
		var distance_sq: float = props.positions[k].distance_squared_to(position)
		if distance_sq < best_sq:
			best_sq = distance_sq
			best = props.positions[k]
	return best
