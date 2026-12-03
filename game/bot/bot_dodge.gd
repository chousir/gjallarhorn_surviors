class_name BotDodge
extends RefCounted
## RunBot 的閃避規則（SX-37）。門檻在 tools/balance_profiles.json 的 bot_dodge（bot 的設定，不是遊戲數值）；
## 沒有設定（configure 收到空字典）時不閃避。
##
## 1. 預警：身體在還沒結算、會扣血的預警範圍裡（含頭目的貼身範圍），而且照 bot 這一幀要走的方向
##    走完剩下的預警時間（+ hazard_slack 秒）仍然在範圍裡或被擋住時，朝最接近「離開方向」的安全方向閃避。
## 2. 被包圍：半徑 crowd_radius 內（量到怪的身體）超過 crowd_count 隻，而且有一個方向的落點與路徑中點
##    clear_radius 內都沒有怪時，朝最接近 bot 這一幀要走的方向的那一個閃避。
## 安全的方向：落點照瞬移的規則找（路徑被擋就停在擋住之前，衝刺也用這個落點判斷），離原地至少
## min_landing_ratio × 閃避距離，而且落點不在任何預警範圍或礦車的光帶裡。
## 閃避不能用（職業沒有閃避、冷卻中、衝刺中、定身）時什麼都不算，bot 的走法和沒有這套規則時完全相同。

## 規則的種類（記錄用）。
enum Reason { NONE, HAZARD, CROWD }

const KEY_CROWD_RADIUS: String = "crowd_radius"
const KEY_CROWD_COUNT: String = "crowd_count"
const KEY_CLEAR_RADIUS: String = "clear_radius"
const KEY_MIN_LANDING_RATIO: String = "min_landing_ratio"
const KEY_HAZARD_SLACK: String = "hazard_slack"
## 方向向量長度平方小於這個值視為沒有方向。
const DIRECTION_EPSILON: float = 0.000001
## 判斷走不走得出預警範圍時，沿路每隔多遠檢查一次（公尺）。
const WALK_PROBE_STEP: float = 0.5

var enabled: bool = false
var crowd_radius: float = 0.0
var crowd_count: int = 0
var clear_radius: float = 0.0
var min_landing_ratio: float = 0.0
var hazard_slack: float = 0.0
## 上一次 pick 回傳方向時的理由，與兩種理由各自的次數。
var last_reason: int = Reason.NONE
var hazard_dodges: int = 0
var crowd_dodges: int = 0


func configure(config: Dictionary) -> void:
	enabled = not config.is_empty()
	crowd_radius = float(config.get(KEY_CROWD_RADIUS, 0.0))
	crowd_count = int(config.get(KEY_CROWD_COUNT, 0))
	clear_radius = float(config.get(KEY_CLEAR_RADIUS, 0.0))
	min_landing_ratio = float(config.get(KEY_MIN_LANDING_RATIO, 0.0))
	hazard_slack = float(config.get(KEY_HAZARD_SLACK, 0.0))


## 現在按下閃避會不會發動（不會的話 bot 不按，免得把拒絕數灌高）。
func can_dodge(battle: Battle) -> bool:
	var motor: PlayerMotor = battle.motor
	return (
		enabled
		and not motor.dodge_kind.is_empty()
		and motor.dodge_cooldown_left <= 0.0
		and not motor.is_dashing()
		and not battle.player_statuses.is_rooted()
		and not battle.is_over()
	)


## 要閃避的方向（單位向量）；不閃避時 Vector2.ZERO。bot：提供預警範圍的判斷；move：bot 這一幀要走的
## 方向；escape：離開預警範圍的方向（不在範圍裡時是零向量）；directions：候選方向（單位向量）。
func pick(
	battle: Battle, bot: RunBot, move: Vector2, escape: Vector2, directions: PackedVector2Array
) -> Vector2:
	last_reason = Reason.NONE
	if not can_dodge(battle):
		return Vector2.ZERO
	var direction: Vector2 = Vector2.ZERO
	if _trapped(battle, bot, move, escape):
		direction = _safest(
			battle, bot, escape if escape != Vector2.ZERO else move, directions, false
		)
		if direction != Vector2.ZERO:
			last_reason = Reason.HAZARD
			hazard_dodges += 1
			return direction
	if crowd_count > 0 and _crowd(battle) > crowd_count:
		direction = _safest(battle, bot, move, directions, true)
		if direction != Vector2.ZERO:
			last_reason = Reason.CROWD
			crowd_dodges += 1
	return direction


## 在預警範圍裡，照 move 走完剩下的時間仍然出不去。
func _trapped(battle: Battle, bot: RunBot, move: Vector2, escape: Vector2) -> bool:
	if escape == Vector2.ZERO:
		return false
	var motor: PlayerMotor = battle.motor
	var time_left: float = INF
	for hazard: HazardField.Hazard in battle.hazards.hazards:
		if not RunBot.harmful(hazard):
			continue
		if hazard.touches(motor.position, motor.radius) or hazard.guards(motor.position):
			time_left = minf(time_left, maxf(hazard.windup - hazard.elapsed, 0.0))
	if time_left == INF:
		# 只在礦車的光帶裡：沒有倒數，照走得開走不開判斷（看 hazard_slack 秒後）。
		time_left = 0.0
	var walk: Vector2 = (move if move.length_squared() > DIRECTION_EPSILON else escape).normalized()
	var reach: float = motor.move_speed * motor.speed_scale * (time_left + hazard_slack)
	# 沿路往前看：先走出範圍就不算困住，先被擋住或走完還在範圍裡就算。
	var previous: Vector2 = motor.position
	var probes: int = ceili(reach / WALK_PROBE_STEP)
	for k: int in range(1, probes + 1):
		var point: Vector2 = motor.position + walk * minf(k * WALK_PROBE_STEP, reach)
		if not battle.map.segment_clear(previous, point, motor.radius):
			return true
		if not bot.hazard_at(battle, point, motor.radius) and not _guarded(battle, point):
			return false
		previous = point
	return true


## 落點會不會在頭目的貼身範圍裡（還沒結算的）。
func _guarded(battle: Battle, point: Vector2) -> bool:
	for hazard: HazardField.Hazard in battle.hazards.hazards:
		if RunBot.harmful(hazard) and hazard.guards(point):
			return true
	return false


## 半徑 crowd_radius 內的怪（量到身體）。
func _crowd(battle: Battle) -> int:
	return battle.enemies.query_circle(battle.motor.position, crowd_radius).size()


## directions 裡安全、而且最接近 prefer 的方向；沒有時 Vector2.ZERO。need_clear：落點與路徑中點附近
## 不能有怪（被包圍時）。prefer 是零向量時取第一個安全的方向。
func _safest(
	battle: Battle, bot: RunBot, prefer: Vector2, directions: PackedVector2Array, need_clear: bool
) -> Vector2:
	var motor: PlayerMotor = battle.motor
	var best: Vector2 = Vector2.ZERO
	var best_dot: float = -INF
	var aim: Vector2 = (
		prefer.normalized() if prefer.length_squared() > DIRECTION_EPSILON else prefer
	)
	for direction: Vector2 in directions:
		var landing: Vector2 = DodgeRules.blink_landing(
			battle.map, motor.position, direction, motor.dodge_distance, motor.radius
		)
		var travel: float = landing.distance_to(motor.position)
		if travel < motor.dodge_distance * min_landing_ratio:
			continue
		if bot.hazard_at(battle, landing, motor.radius) or _guarded(battle, landing):
			continue
		if need_clear:
			var middle: Vector2 = motor.position.lerp(landing, 0.5)
			if (
				not battle.enemies.query_circle(landing, clear_radius).is_empty()
				or not battle.enemies.query_circle(middle, clear_radius).is_empty()
			):
				continue
		var dot: float = direction.dot(aim)
		if dot > best_dot:
			best_dot = dot
			best = direction
	return best
