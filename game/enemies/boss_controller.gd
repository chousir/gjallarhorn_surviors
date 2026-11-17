class_name BossController
extends RefCounted
## 一隻頭目或災主的行為（WP3.5）。頭目本身是 EnemyManager 裡的一筆（行為 boss），所以技能命中、
## 異常狀態、傷害數字、擊殺都和一般怪一樣；這裡只決定它什麼時候停下來、放哪一招。
##
## 狀態：追擊（照流場走向玩家、接觸攻擊照常）→ 冷卻 attack_cooldown 秒到了就依序換下一招 →
## 預備（原地不動，地上顯示預警範圍 windup 秒）→ 出招（範圍結算、衝撞、撲擊、召喚、彈幕）→
## 收招 RECOVER_TIME 秒 → 追擊。招式（monsters.json 的 attacks）：
## - slam：圓形重擊。target = self（以自己為中心）或 player（玩家當下的位置）；count > 1 時每隔
##   spacing 秒在玩家當下的位置再補一個。
## - cone：朝玩家的扇形（radius、angle_deg）。
## - charge：朝玩家的長條（length、width），預警結束時沿長條衝到底（dash_time 秒）。
## - pounce：玩家位置的圓（radius），落地前 leap_time 秒起跳，落地時結算。
## - summon：在自己周圍一圈（radius）預告 count 個位置，時間到在那裡生成 monster
##   （同時存活的召喚物最多 count 隻）。
## - barrage：預警後向四周平均射出 count 發；volley：朝玩家扇形射出 count 發（spread_deg）。
## 範圍與投射物的傷害乘上難度的敵人傷害倍率（damage_scale）。不依賴場景樹。

const STATE_CHASE: int = 0
const STATE_WINDUP: int = 1
const STATE_RECOVER: int = 2
## 收招後恢復追擊前的停頓（秒）。
const RECOVER_TIME: float = 0.5
## 登場後第一招前的時間 = attack_cooldown × 這個比例。
const FIRST_ATTACK_RATIO: float = 0.6
## 彈幕蓄力時在頭目腳下的預告圈 = 身體半徑 × 這個倍數。
const CHARGE_UP_RING: float = 1.8
## 召喚預告圈的半徑。
const SUMMON_MARK_RADIUS: float = 0.6
## 投射物飛行的距離（單位）。
const PROJECTILE_RANGE: float = 18.0

## 頭目的識別碼與種類。
var uid: int = 0
var type_index: int = -1
var monster_id: String = ""
## 災主（擊殺 = 通關）。
var calamity: bool = false
## 登場時的 HP（血條用）。
var max_hp: float = 0.0
var state: int = STATE_CHASE
## 目前（或下一個）招式的索引。
var attack_index: int = 0
## 累計出了幾招（測試用）。
var attacks_done: int = 0
## 範圍與投射物的傷害倍率（難度）。
var damage_scale: float = 1.0

var _attacks: Array[Dictionary] = []
var _cooldown: float = 0.0
var _timer: float = 0.0
## 目前這一招：已經過的時間、預備時間、補上的圓還剩幾個、下一個補圓的時間、是否已起跳。
var _elapsed: float = 0.0
var _windup: float = 0.0
## 這一招從預備開始到收招的時間（重擊有補圓時較長）。
var _duration: float = 0.0
var _followups: int = 0
var _next_followup: float = 0.0
var _leaped: bool = false
var _aim: Vector2 = Vector2.RIGHT
var _target: Vector2 = Vector2.ZERO
var _marks: PackedVector2Array = []
## 召喚出來的怪的識別碼（算同時存活數用）。
var _summons: PackedInt32Array = []


## data：monsters.json 的頭目資料；index：它在 EnemyManager 的索引（剛生成）。
func _init(enemies: EnemyManager, index: int, data: Dictionary, is_calamity: bool) -> void:
	uid = enemies.uids[index]
	type_index = enemies.types[index]
	monster_id = str(data.get("id", ""))
	calamity = is_calamity
	max_hp = enemies.hp[index]
	_cooldown = float(data.get("attack_cooldown", 1.0))
	for entry: Variant in data.get("attacks", []):
		if entry is Dictionary:
			_attacks.append(entry)
	_timer = _cooldown * FIRST_ATTACK_RATIO


## 目前的索引；已經死亡時回傳 EnemyManager.NONE。
func index_in(enemies: EnemyManager) -> int:
	return enemies.index_of_uid(uid)


## 前進一步（在 EnemyManager.step 之後）。回傳頭目是否還活著。
func step(battle: Battle, delta: float) -> bool:
	var enemies: EnemyManager = battle.enemies
	var index: int = index_in(enemies)
	if index == EnemyManager.NONE:
		return false
	if _attacks.is_empty():
		return true
	_timer -= delta
	match state:
		STATE_CHASE:
			if _timer <= 0.0 and enemies.statuses.can_act(index):
				_begin(battle, index)
		STATE_WINDUP:
			_elapsed += delta
			_step_windup(battle, index)
		STATE_RECOVER:
			if _timer <= 0.0:
				state = STATE_CHASE
				_timer = _cooldown
	return true


## 現在的招式資料。
func current_attack() -> Dictionary:
	return _attacks[attack_index] if not _attacks.is_empty() else {}


func _begin(battle: Battle, index: int) -> void:
	var attack: Dictionary = current_attack()
	var enemies: EnemyManager = battle.enemies
	var position: Vector2 = enemies.positions[index]
	var player: Vector2 = battle.motor.position
	state = STATE_WINDUP
	_elapsed = 0.0
	_windup = float(attack.get("windup", 1.0))
	_duration = _windup
	_followups = 0
	_leaped = false
	_marks.clear()
	_aim = (player - position).normalized() if player != position else Vector2.RIGHT
	_target = player
	var hazards: HazardField = battle.hazards
	var damage: float = float(attack.get("damage", 0.0)) * damage_scale
	match str(attack.get("kind", "")):
		"slam":
			var center: Vector2 = (
				position if str(attack.get("target", "self")) == "self" else player
			)
			hazards.add_circle(center, float(attack.get("radius", 1.0)), _windup, damage)
			_followups = maxi(0, int(attack.get("count", 1)) - 1)
			_next_followup = float(attack.get("spacing", 0.0))
			_duration = _windup + _next_followup * _followups
		"cone":
			hazards.add_cone(
				position,
				_aim,
				float(attack.get("radius", 1.0)),
				deg_to_rad(float(attack.get("angle_deg", 90.0))),
				_windup,
				damage
			)
		"charge":
			hazards.add_line(
				position,
				_aim,
				float(attack.get("length", 1.0)),
				float(attack.get("width", 1.0)),
				_windup,
				damage
			)
		"pounce":
			hazards.add_circle(player, float(attack.get("radius", 1.0)), _windup, damage)
		"summon":
			var amount: int = int(attack.get("count", 1))
			var ring: float = float(attack.get("radius", 2.0))
			for k: int in amount:
				var spot: Vector2 = battle.map.clamp_to_bounds(
					position + Vector2.RIGHT.rotated(TAU * k / amount) * ring, SUMMON_MARK_RADIUS
				)
				_marks.append(spot)
				hazards.add_circle(spot, SUMMON_MARK_RADIUS, _windup, 0.0)
		"barrage", "volley":
			hazards.add_circle(position, enemies.radii[index] * CHARGE_UP_RING, _windup, 0.0)
	# 預備期間原地不動（撲擊與衝撞到時候另外下指令）。
	enemies.command(index, Vector2.ZERO, _duration)


func _step_windup(battle: Battle, index: int) -> void:
	var attack: Dictionary = current_attack()
	var enemies: EnemyManager = battle.enemies
	var kind: String = str(attack.get("kind", ""))
	if kind == "slam" and _followups > 0 and _elapsed >= _next_followup:
		_followups -= 1
		_next_followup += float(attack.get("spacing", 0.0))
		battle.hazards.add_circle(
			battle.motor.position,
			float(attack.get("radius", 1.0)),
			_windup,
			float(attack.get("damage", 0.0)) * damage_scale
		)
	if kind == "pounce" and not _leaped:
		var leap_time: float = float(attack.get("leap_time", 0.2))
		if _elapsed >= _windup - leap_time:
			_leaped = true
			var position: Vector2 = enemies.positions[index]
			enemies.command(index, (_target - position) / leap_time, leap_time)
	# 補上的圓（重擊 count > 1）也要等到最後一個結算完才收招。
	if _elapsed < _duration:
		return
	_release(battle, index, attack, kind)
	attacks_done += 1
	attack_index = (attack_index + 1) % _attacks.size()
	state = STATE_RECOVER
	_timer = RECOVER_TIME


## 預備結束的那一刻：衝撞、召喚、射擊（範圍的傷害由 HazardField 自己結算）。
func _release(battle: Battle, index: int, attack: Dictionary, kind: String) -> void:
	var enemies: EnemyManager = battle.enemies
	var position: Vector2 = enemies.positions[index]
	match kind:
		"charge":
			var dash_time: float = float(attack.get("dash_time", 0.5))
			enemies.command(index, _aim * (float(attack.get("length", 1.0)) / dash_time), dash_time)
		"summon":
			# 同時存活的召喚物最多 count 隻（沒人清的話不會越召越多）。
			var summoned: int = enemies.type_index_of(str(attack.get("monster", "")))
			var room: int = int(attack.get("count", 1)) - _alive_summons(enemies)
			for spot: Vector2 in _marks:
				if room <= 0:
					break
				if battle.map.overlaps_circle(spot, enemies.type_radius[maxi(summoned, 0)]):
					continue
				var index_spawned: int = enemies.spawn(summoned, spot)
				if index_spawned != EnemyManager.NONE:
					_summons.append(enemies.uids[index_spawned])
					room -= 1
		"barrage":
			var amount: int = int(attack.get("count", 1))
			for k: int in amount:
				_fire(battle, position, Vector2.RIGHT.rotated(TAU * k / amount), attack)
		"volley":
			var amount: int = int(attack.get("count", 1))
			var spread: float = deg_to_rad(float(attack.get("spread_deg", 0.0)))
			var aim: Vector2 = (battle.motor.position - position).normalized()
			for k: int in amount:
				var offset: float = (
					0.0
					if amount == 1
					else lerpf(-spread * 0.5, spread * 0.5, float(k) / (amount - 1))
				)
				_fire(battle, position, aim.rotated(offset), attack)
		_:
			enemies.command(index, Vector2.ZERO, RECOVER_TIME)


## 還活著的召喚物數量（順便把死掉的從清單移除）。
func _alive_summons(enemies: EnemyManager) -> int:
	var alive: PackedInt32Array = []
	for summon_uid: int in _summons:
		if enemies.index_of_uid(summon_uid) != EnemyManager.NONE:
			alive.append(summon_uid)
	_summons = alive
	return alive.size()


func _fire(battle: Battle, from: Vector2, direction: Vector2, attack: Dictionary) -> void:
	var speed: float = float(attack.get("projectile_speed", 1.0))
	battle.hostile.fire(
		from,
		direction * speed,
		float(attack.get("projectile_radius", 0.3)),
		float(attack.get("damage", 0.0)) * damage_scale,
		PROJECTILE_RANGE / speed
	)
