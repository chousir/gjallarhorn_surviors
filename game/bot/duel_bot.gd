class_name DuelBot
extends RunBot
## 頭目對戰（BossDuel）用的 bot。對戰以外（mode = OFF）和 RunBot 完全相同。
## - DODGE（會閃的）：讀預警（Battle.hazards，就是 ThreatView 畫的那一份資料）。
##   1. 身體在還沒結算、有傷害的預警範圍裡（含貼身範圍）時：16 個方向各量「走多遠才出得去」
##      （沿路被障礙物擋住的方向不算），取最短的；走得到（距離 ÷ 移速 + WALK_MARGIN ≤ 最早結算的剩餘時間）
##      就走；走不到而閃避能用時朝「落下後還要走的最少」的方向閃避（落點安全最好），否則照最短的方向走。
##   2. 不在範圍裡：照 RunBot 走位（避開預警、投射物、怪群），但不撿東西、不開寶箱、不吃烤肉，
##      也不因為被召喚物包圍而閃避（閃避留給預警）。
##   閃避只找安全落點，不故意靠無敵時間硬吃招式。
## - STAND（不閃的）：只追著頭目輸出：近戰走到普攻射程的 MELEE_APPROACH_RATIO 內、遠程在射程內就站著；
##   不看預警、不躲投射物、不閃避。
## 選卡照 RunBot.pick_card。參數都是 bot 的行為設定，不是遊戲數值。

enum Mode { OFF, DODGE, STAND }

## 量出口時每隔多遠看一次、最遠看多遠（公尺）。
const EXIT_STEP: float = 0.25
const EXIT_LIMIT: float = 14.0
## 走路逃離時多留的秒數（每幀才決定一次方向，加上身體加速）。
const WALK_MARGIN: float = 0.1

var mode: int = Mode.OFF
## 對戰中的頭目（EnemyManager 的 uid；0 = 沒有）。
var target_uid: int = 0


func decide(battle: Battle, delta: float) -> Vector2:
	match mode:
		Mode.STAND:
			return _stand(battle, delta)
		Mode.DODGE:
			return _duel_dodge(battle, delta)
	return super(battle, delta)


func _pick_goal(battle: Battle, position: Vector2, hp_ratio: float) -> Vector2:
	if mode == Mode.DODGE:
		return Vector2.INF
	return super(battle, position, hp_ratio)


func _duel_dodge(battle: Battle, delta: float) -> Vector2:
	wants_dodge = false
	var motor: PlayerMotor = battle.motor
	var deadline: float = _deadline(battle, motor.position)
	if deadline == INF:
		return _move(battle, delta)
	_detour_timer = 0.0
	var speed: float = maxf(motor.move_speed * motor.speed_scale, 0.1)
	var best: Vector2 = Vector2.ZERO
	var best_distance: float = INF
	for direction: Vector2 in _directions:
		var distance: float = _exit_distance(battle, motor.position, direction)
		if distance < best_distance:
			best_distance = distance
			best = direction
	if best_distance / speed + WALK_MARGIN <= deadline or not dodge.can_dodge(battle):
		return best
	var dash: Vector2 = _dash_direction(battle)
	if dash == Vector2.ZERO:
		return best
	wants_dodge = true
	return dash


## 玩家（中心在 point）所在的預警範圍裡最早結算的剩餘秒數；不在任何範圍裡時 INF。
func _deadline(battle: Battle, point: Vector2) -> float:
	var radius: float = battle.motor.radius
	var left: float = INF
	for hazard: HazardField.Hazard in battle.hazards.hazards:
		if not _deadly(hazard):
			continue
		if hazard.touches(point, radius) or hazard.guards(point):
			left = minf(left, maxf(hazard.windup - hazard.elapsed, 0.0))
	return left


## 點 point 在不在任何還沒結算、有傷害的預警範圍（含貼身範圍）裡。
func _in_danger(battle: Battle, point: Vector2) -> bool:
	var radius: float = battle.motor.radius
	for hazard: HazardField.Hazard in battle.hazards.hazards:
		if _deadly(hazard) and (hazard.touches(point, radius) or hazard.guards(point)):
			return true
	return false


## 從 from 朝 direction 走多遠才離開全部預警；被障礙物擋住或 EXIT_LIMIT 內出不去時 INF。
func _exit_distance(battle: Battle, from: Vector2, direction: Vector2) -> float:
	var radius: float = battle.motor.radius
	var previous: Vector2 = from
	var steps: int = ceili(EXIT_LIMIT / EXIT_STEP)
	for k: int in range(1, steps + 1):
		var point: Vector2 = from + direction * (EXIT_STEP * k)
		if not battle.map.segment_clear(previous, point, radius):
			return INF
		if not _in_danger(battle, point):
			return EXIT_STEP * k
		previous = point
	return INF


## 閃避的方向：落下後還要走的距離最短的（落點安全 = 0）；每個方向都出不去時 Vector2.ZERO。
func _dash_direction(battle: Battle) -> Vector2:
	var motor: PlayerMotor = battle.motor
	var best: Vector2 = Vector2.ZERO
	var best_left: float = INF
	for direction: Vector2 in _directions:
		var landing: Vector2 = DodgeRules.blink_landing(
			battle.map, motor.position, direction, motor.dodge_distance, motor.radius
		)
		var left: float = (
			_exit_distance(battle, landing, direction) if _in_danger(battle, landing) else 0.0
		)
		if left < best_left:
			best_left = left
			best = direction
	return best


static func _deadly(hazard: HazardField.Hazard) -> bool:
	return not hazard.resolved and hazard.damage > 0.0


func _stand(battle: Battle, delta: float) -> Vector2:
	wants_dodge = false
	var motor: PlayerMotor = battle.motor
	if _detour_timer > 0.0:
		_detour_timer -= delta
		return _detour
	var enemies: EnemyManager = battle.enemies
	var index: int = enemies.index_of_uid(target_uid)
	if index == EnemyManager.NONE:
		return Vector2.ZERO
	var offset: Vector2 = enemies.positions[index] - motor.position
	var gap: float = offset.length() - enemies.type_radius[enemies.types[index]]
	var reach: float = battle.attack.reach
	var stop: float = reach * MELEE_APPROACH_RATIO if battle.attack.is_melee() else reach
	var direction: Vector2 = Vector2.ZERO if gap <= stop else offset.normalized()
	_track_stuck(motor, direction, delta)
	return direction
