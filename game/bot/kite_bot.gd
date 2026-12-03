class_name KiteBot
extends RefCounted
## 簡易自動操作：只決定每一幀的鍵盤方向，跟真人一樣透過 Battle.move_player 移動。
## 給 headless 測試與情境驗證「兩個職業都能從 Lv.1 打到 Lv.10」用；完整一局的 bot 是 BotRun。
##
## 每一幀：
## 1. 附近怪物的「威脅」= 每隻怪從牠指向玩家、強度與距離成反比的向量加總；地圖邊緣也會推開玩家。
## 2. 威脅很大時什麼都不管，朝威脅方向退開（風箏）；附近有魂晶時，邊避開怪物邊去撿；
##    否則威脅超過門檻就退開。
## 3. 沒有危險也沒有魂晶時，近戰職業走向最近的怪（進入揮砍範圍），遠程職業原地輸出（太遠才靠近）。
## 4. 被障礙物卡住（想走卻幾乎沒動）時，暫時改往側邊繞。
## 參數都是 bot 的行為設定，不是遊戲平衡數值。

## 計算威脅時看多遠的怪。
const DANGER_RADIUS: float = 6.0
## 威脅門檻：近戰職業能忍受較近的怪，遠程職業早一點退。
const MELEE_THREAT_LIMIT: float = 1.2
const RANGED_THREAT_LIMIT: float = 0.55
## 威脅超過門檻的這個倍數時，連魂晶都不撿，直接退開。
const PANIC_FACTOR: float = 2.0
## 太近的怪（距離平方的下限）不要讓威脅爆量。
const MIN_DISTANCE_SQ: float = 0.25
## 撿魂晶、找怪的範圍。
const SHARD_SEARCH_RADIUS: float = 12.0
const ENEMY_SEARCH_RADIUS: float = 18.0
## 近戰職業靠近到普攻射程的這個比例就停下。
const MELEE_APPROACH_RATIO: float = 0.7
## 離地圖邊緣多近開始被推回中間，以及推力。
const EDGE_MARGIN: float = 15.0
const EDGE_PUSH: float = 0.15
## 卡住判定：想走時，實際速度低於移速的這個比例且持續這麼久，就往側邊繞這麼久。
const STUCK_SPEED_RATIO: float = 0.3
const STUCK_TIME: float = 0.25
const DETOUR_TIME: float = 0.6

## 目前使用的門檻（預設為上面的常數；測試可以調整）。
var melee_threat_limit: float = MELEE_THREAT_LIMIT
var ranged_threat_limit: float = RANGED_THREAT_LIMIT
var panic_factor: float = PANIC_FACTOR
## 近戰的門檻是否隨 HP 比例降低（見 decide）。
var cautious_when_hurt: bool = true
## 這一幀要不要按閃避（decide 設定；KiteBot 不閃避，RunBot 見 BotDodge）。
var wants_dodge: bool = false

var _stuck_timer: float = 0.0
var _detour_timer: float = 0.0
var _detour: Vector2 = Vector2.ZERO


## 決定這一幀的鍵盤方向（長度 0 或 1）。
func decide(battle: Battle, delta: float) -> Vector2:
	var motor: PlayerMotor = battle.motor
	var position: Vector2 = motor.position
	if _detour_timer > 0.0:
		_detour_timer -= delta
		return _detour
	var melee: bool = battle.attack.is_melee()
	var limit: float = ranged_threat_limit
	if melee:
		# 近戰受傷時越來越謹慎：門檻隨 HP 比例從近戰的值降到遠程的值（揮砍是單體，
		# 照固定的近戰門檻貼近怪群，有的種子會在低等級被打死）。
		var hp_ratio: float = clampf(battle.run.hp / maxf(battle.run.max_hp, 1.0), 0.0, 1.0)
		limit = (
			lerpf(ranged_threat_limit, melee_threat_limit, hp_ratio)
			if cautious_when_hurt
			else melee_threat_limit
		)
	var threat: Vector2 = _threat(battle, position)
	var shard: Vector2 = _nearest_shard(battle, position)
	var direction: Vector2 = Vector2.ZERO
	if threat.length() > limit * panic_factor:
		direction = threat.normalized()
	elif shard != Vector2.INF:
		# 撿魂晶時仍然避開怪物：朝魂晶的方向加上威脅。
		direction = ((shard - position).normalized() + threat).normalized()
	elif threat.length() > limit:
		direction = threat.normalized()
	else:
		direction = _seek_enemy(battle, position, melee)
	_track_stuck(motor, direction, delta)
	return direction


func _threat(battle: Battle, position: Vector2) -> Vector2:
	var enemies: EnemyManager = battle.enemies
	var threat: Vector2 = Vector2.ZERO
	for index: int in enemies.query_circle(position, DANGER_RADIUS):
		var away: Vector2 = position - enemies.positions[index]
		threat += away / maxf(away.length_squared(), MIN_DISTANCE_SQ)
	var inner: Rect2 = battle.map.bounds.grow(-EDGE_MARGIN)
	threat.x += (
		EDGE_PUSH * (maxf(0.0, inner.position.x - position.x) - maxf(0.0, position.x - inner.end.x))
	)
	threat.y += (
		EDGE_PUSH * (maxf(0.0, inner.position.y - position.y) - maxf(0.0, position.y - inner.end.y))
	)
	return threat


## 搜尋範圍內最近的魂晶位置；沒有時回傳 Vector2.INF。
func _nearest_shard(battle: Battle, position: Vector2) -> Vector2:
	var pickups: PickupManager = battle.pickups
	var best: Vector2 = Vector2.INF
	var best_sq: float = SHARD_SEARCH_RADIUS * SHARD_SEARCH_RADIUS
	for index: int in pickups.count:
		var distance_sq: float = pickups.positions[index].distance_squared_to(position)
		if distance_sq < best_sq:
			best_sq = distance_sq
			best = pickups.positions[index]
	return best


## 沒有危險也沒有魂晶時：近戰走向最近的怪，遠程只在怪太遠時靠近，否則原地。
func _seek_enemy(battle: Battle, position: Vector2, melee: bool) -> Vector2:
	var enemies: EnemyManager = battle.enemies
	var nearest: int = EnemyManager.NONE
	var nearest_sq: float = INF
	for index: int in enemies.query_circle(position, ENEMY_SEARCH_RADIUS):
		var distance_sq: float = enemies.positions[index].distance_squared_to(position)
		if distance_sq < nearest_sq:
			nearest_sq = distance_sq
			nearest = index
	if nearest == EnemyManager.NONE:
		return Vector2.ZERO
	var reach: float = battle.attack.reach
	var stop: float = reach * MELEE_APPROACH_RATIO if melee else reach
	if nearest_sq <= stop * stop:
		return Vector2.ZERO
	return (enemies.positions[nearest] - position).normalized()


func _track_stuck(motor: PlayerMotor, direction: Vector2, delta: float) -> void:
	if direction == Vector2.ZERO or motor.velocity.length() > motor.move_speed * STUCK_SPEED_RATIO:
		_stuck_timer = 0.0
		return
	_stuck_timer += delta
	if _stuck_timer >= STUCK_TIME:
		_stuck_timer = 0.0
		_detour_timer = DETOUR_TIME
		_detour = direction.orthogonal()
