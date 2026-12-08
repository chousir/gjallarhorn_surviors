class_name HostileProjectiles
extends RefCounted
## 敵方投射物：遠程怪（餘燼投擲者、鐵鏈抓捕手）的射擊、頭目的彈幕。以陣列 + 固定容量實作，沒有節點。
## 直線飛行；這一步的路徑（線段）碰到玩家就造成一下傷害並消失；被障礙物擋住、飛出地圖或飛完射程也消失。
## 傷害是原始值，由 Battle 和接觸傷害一樣套用迴避、護甲與減傷（03-formulas.md 第 9 節）。
## 每一發帶著來源 ID（DamageTakenLog；受傷統計用）、異常狀態（hit_statuses 的 ID，打中時給玩家；空字串 = 沒有）、
## 攻擊方的怪物種類索引與屬性索引（玩家的種族與屬性抗性用）。
## 不依賴場景樹。

## 遠程怪的箭飛行的距離 = 攻擊距離 × 這個倍數。
const RANGE_SLACK: float = 1.5

var count: int = 0
var capacity: int = 0
var positions: PackedVector2Array = []
var velocities: PackedVector2Array = []
var radii: PackedFloat32Array = []
var damages: PackedFloat32Array = []
## 剩餘的飛行時間（秒）。
var remaining: PackedFloat32Array = []
var sources: PackedInt32Array = []
var statuses: PackedStringArray = []
var attackers: PackedInt32Array = []
var elements: PackedByteArray = []
## 這一步打中玩家的每一下（原始傷害）、來源 ID、異常狀態、攻擊方與屬性；每次 step 開頭清空。
var step_hits: PackedFloat32Array = []
var step_hit_sources: PackedInt32Array = []
var step_hit_statuses: PackedStringArray = []
var step_hit_attackers: PackedInt32Array = []
var step_hit_elements: PackedByteArray = []
## 累計發射數、命中數（測試與報告用）。
var total_fired: int = 0
var total_hits: int = 0

var _map: ArenaMap


func _init(map: ArenaMap, max_count: int) -> void:
	_map = map
	capacity = max_count
	positions.resize(capacity)
	velocities.resize(capacity)
	radii.resize(capacity)
	damages.resize(capacity)
	remaining.resize(capacity)
	sources.resize(capacity)
	statuses.resize(capacity)
	attackers.resize(capacity)
	elements.resize(capacity)


## 從 from 以 velocity（單位／秒）發射，飛 lifetime 秒。容量滿了回傳 false（放棄這一發）。
func fire(
	from: Vector2,
	velocity: Vector2,
	radius: float,
	damage: float,
	lifetime: float,
	source: int = DamageTakenLog.NONE,
	status: String = "",
	attacker: int = PlayerResists.NO_ATTACKER,
	element: int = ElementIds.NEUTRAL
) -> bool:
	if count >= capacity or lifetime <= 0.0:
		return false
	positions[count] = from
	velocities[count] = velocity
	radii[count] = radius
	damages[count] = damage
	remaining[count] = lifetime
	sources[count] = source
	statuses[count] = status
	attackers[count] = attacker
	elements[count] = element
	count += 1
	total_fired += 1
	return true


## 這一步遠程怪射出的箭（EnemyManager.step_shots）朝 target 發射：一般怪的射擊是無屬性，
## 攻擊方是射手的種類。
func fire_shots(
	enemies: EnemyManager, target: Vector2, target_radius: float, log: DamageTakenLog
) -> void:
	for k: int in enemies.step_shots.size():
		var type_index: int = enemies.step_shot_types[k]
		var from: Vector2 = enemies.step_shots[k]
		var speed: float = enemies.abilities.shot_param(type_index, EnemyAbilities.SHOT_SPEED)
		if speed <= 0.0 or from == target:
			continue
		var reach: float = (
			enemies.type_attack_range[type_index] + enemies.type_radius[type_index] + target_radius
		)
		fire(
			from,
			(target - from).normalized() * speed,
			enemies.abilities.shot_param(type_index, EnemyAbilities.SHOT_RADIUS),
			enemies.step_shot_damage[k],
			reach * RANGE_SLACK / speed,
			log.shot_source(type_index),
			"",
			type_index
		)


func clear() -> void:
	count = 0


## 前進一步，記下這一步打中玩家的傷害。
func step(delta: float, player_position: Vector2, player_radius: float) -> void:
	step_hits.clear()
	step_hit_sources.clear()
	step_hit_statuses.clear()
	step_hit_attackers.clear()
	step_hit_elements.clear()
	if delta <= 0.0:
		return
	var index: int = 0
	while index < count:
		var from: Vector2 = positions[index]
		var to: Vector2 = from + velocities[index] * delta
		var reach: float = radii[index] + player_radius
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(player_position, from, to)
		if closest.distance_squared_to(player_position) <= reach * reach:
			step_hits.append(damages[index])
			step_hit_sources.append(sources[index])
			step_hit_statuses.append(statuses[index])
			step_hit_attackers.append(attackers[index])
			step_hit_elements.append(elements[index])
			total_hits += 1
			_remove(index)
			continue
		remaining[index] -= delta
		if (
			remaining[index] <= 0.0
			or not _map.bounds.has_point(to)
			or not _map.line_of_sight_indexed(from, to)
		):
			_remove(index)
			continue
		positions[index] = to
		index += 1


## 把最後一發搬到空位。
func _remove(index: int) -> void:
	var last: int = count - 1
	if index != last:
		positions[index] = positions[last]
		velocities[index] = velocities[last]
		radii[index] = radii[last]
		damages[index] = damages[last]
		remaining[index] = remaining[last]
		sources[index] = sources[last]
		statuses[index] = statuses[last]
		attackers[index] = attackers[last]
		elements[index] = elements[last]
	count = last
