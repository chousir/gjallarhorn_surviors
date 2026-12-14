class_name EnemyAbilities
extends RefCounted
## 一般怪的移動方式與技能（data/monsters/ 的 move、skills，展開見 MonsterAbilities）。
## 與 EnemyManager 同索引、同容量（像 EnemyStatuses）：生成時 reset、移除時 move。
##
## 每種怪：一個移動方式、最多 MAX_SKILLS 個技能。每隻怪：一個行為階段（PHASE_*）與每個技能的冷卻。
## - 移動方式：chase（沿流場追玩家，EnemyManager 算好的速度）、flying（無視地形直線飛）、
##   flank（遠處從側面繞過來）、hop（走一下停一下）、burrow（離玩家遠時鑽進地下加速前進，
##   到 surface_distance 內鑽出來，至少待 surface_time 秒才再鑽下去）。
## - 隱形（特性 stealth）：生成後隱形，離玩家 stealth_reveal 以內或過了 stealth_time 秒現身，之後
##   不再隱形。
## - 鑽在地下與隱形中的怪 hidden = 1：EnemyManager 的範圍查詢略過它（打不到、不會被選為目標），
##   它也不攻擊、不放招。
## - charge：冷卻好了、離玩家夠近時停下預備，預備結束朝預備開始時的玩家方向直線衝刺。
## - shoot：保持距離、太近就後退；攻擊改成射投射物（EnemyManager 記在 step_shots）。
## - 預警招式（MonsterAbilities.CAST_SKILLS）：冷卻好了、玩家在 range 內、沒被控制時記下來，
##   Battle 在 EnemyManager.step 之後呼叫 step_casts 用 MonsterCast 放招（同時預備中的招式最多
##   cast_limit 個，超過時那一招這次不放，冷卻照算）。
## 頭目與災主的招式由 BossController 輪流放，不放進這裡的技能格；這裡只處理它的移動與指令。

## 行為階段：一般、預備（衝撞前的停頓）、衝刺、停頓（跳躍之間）、
## 執行指令（command：照指定的速度走一段時間，預警招式的預備、衝鋒與撲擊）。
const PHASE_IDLE: int = 0
const PHASE_WINDUP: int = 1
const PHASE_DASH: int = 2
const PHASE_PAUSE: int = 3
const PHASE_COMMAND: int = 4
const MOVE_CHASE: int = 0
const MOVE_FLYING: int = 1
const MOVE_FLANK: int = 2
const MOVE_HOP: int = 3
const MOVE_BURROW: int = 4
const MOVE_FLEE: int = 5
const MOVE_IDS: PackedStringArray = ["chase", "flying", "flank", "hop", "burrow", "flee"]
const SKILL_CHARGE: int = 0
const SKILL_SHOOT: int = 1
const SKILL_CAST: int = 2
const NONE: int = -1
const MAX_SKILLS: int = MonsterAbilities.MAX_SKILLS
## 碰撞：一般（撞障礙物）、飛行（只夾在地圖內）、大隻（頭目，碰撞半徑有上限）。
const WALL_NORMAL: int = 0
const WALL_FLYING: int = 1
const WALL_BIG: int = 2
## 參數（type_move_params、type_skill_params）每項佔幾格，以及各項依序用到的參數（_deg 換成弧度）。
const PARAM_STRIDE: int = 5
const MOVE_PARAM_KEYS: Dictionary = {
	MOVE_FLANK: ["distance", "angle_deg"],
	MOVE_HOP: ["hop_time", "pause", "speed_multiplier"],
	MOVE_BURROW: ["surface_distance", "speed_multiplier", "surface_time"],
}
const SKILL_PARAM_KEYS: Dictionary = {
	SKILL_CHARGE: ["range", "windup", "dash_time", "speed_multiplier", "cooldown"],
	SKILL_SHOOT:
	["range", "keep_distance", "retreat_distance", "projectile_speed", "projectile_radius"],
	SKILL_CAST: ["range", "cooldown"],
}
## shoot 的參數格。
const SHOT_RANGE: int = 0
const SHOT_SPEED: int = 3
const SHOT_RADIUS: int = 4

## 每種怪：移動方式（MOVE_*）與參數、技能（每種 MAX_SKILLS 格，SKILL_* 或 NONE）與參數、
## 預警招式的資料（同格；其他技能是空物件）。
var type_move: PackedInt32Array = []
var type_move_params: PackedFloat32Array = []
var type_skills: PackedInt32Array = []
var type_skill_params: PackedFloat32Array = []
var type_casts: Array[Dictionary] = []
## 每種怪有幾個技能（技能格從 0 起連續放）。
var type_skill_counts: PackedInt32Array = []
## 熱迴圈用的旗標：要不要呼叫 behave（追擊又沒有技能的不必）、射擊技能在第幾格（NONE = 近戰）、
## 碰撞方式（WALL_*）。
var type_active: PackedByteArray = []
## EnemyManager 可以略過 behave 的種類（追擊、沒有射擊、不會隱形，見 EnemyManager._advance_all）與
## 它的技能最遠的 range 平方：一般階段時，技能都在冷卻或玩家在這之外，behave 的結果就是追擊的速度。
var type_sleepy: PackedByteArray = []
var type_reach_sq: PackedFloat64Array = []
var type_shot_slot: PackedInt32Array = []
var type_wall: PackedByteArray = []
## 隱形：現身距離（0 = 不會隱形）與最長秒數。
var type_stealth_reveal: PackedFloat32Array = []
var type_stealth_time: PackedFloat32Array = []

## 每隻怪：階段、階段剩餘時間、階段的速度（衝刺與指令；單位／秒）、衝撞用的是第幾格、
## 各技能冷卻好的時刻（clock，每隻 MAX_SKILLS 格）與其中最早的、這一步要開始的預警招式
## （技能格或 NONE）、放招的狀態。
var phases: PackedInt32Array = []
var phase_timers: PackedFloat32Array = []
var phase_velocities: PackedVector2Array = []
var phase_slots: PackedInt32Array = []
var skill_ready: PackedFloat64Array = []
var wake_at: PackedFloat64Array = []
var pending: PackedInt32Array = []
var casts: Array[MonsterCast] = []
## 鑽在地下或隱形中（1 = 範圍查詢略過、不攻擊、不放招）；鑽地與隱形的計時（負值 = 剛生成，
## 鑽地：鑽出來後還要待多久；隱形：還能隱形多久，0 = 已現身）。
var hidden: PackedByteArray = []
var conceal_timers: PackedFloat32Array = []
## 同時預備中的預警招式上限（balance 的 enemies.cast_limit）。
var cast_limit: int = 0
## 預警招式的傷害倍率（難度；生成導演設定）。
var damage_scale: float = 1.0

## 技能冷卻用的時鐘（秒；EnemyManager.step 每步加 delta）。冷卻記成「好了的時刻」，略過 behave
## 的怪也不必逐幀倒數。
var clock: float = 0.0

## 可能有預警招式要開始或正在預備（step_casts 掃一遍，沒有就清掉）。
var _any_casts: bool = false


## monsters：種類表（展開過的怪物資料）；config：平衡區段 enemies。
func _init(monsters: Array[Dictionary], capacity: int, config: Dictionary) -> void:
	cast_limit = int(config.get("cast_limit", 0))
	for monster: Dictionary in monsters:
		_add_type(monster)
	phases.resize(capacity)
	phase_timers.resize(capacity)
	phase_velocities.resize(capacity)
	phase_slots.resize(capacity)
	skill_ready.resize(capacity * MAX_SKILLS)
	wake_at.resize(capacity)
	pending.resize(capacity)
	casts.resize(capacity)
	hidden.resize(capacity)
	conceal_timers.resize(capacity)


## 一種怪的技能參數（第 slot 格技能的第 param 個參數）。
func skill_param(type_index: int, slot: int, param: int) -> float:
	return type_skill_params[(type_index * MAX_SKILLS + slot) * PARAM_STRIDE + param]


## 射擊技能的參數（沒有射擊技能時為 0）。
func shot_param(type_index: int, param: int) -> float:
	var slot: int = type_shot_slot[type_index]
	return skill_param(type_index, slot, param) if slot != NONE else 0.0


func reset(index: int) -> void:
	phases[index] = PHASE_IDLE
	phase_timers[index] = 0.0
	phase_velocities[index] = Vector2.ZERO
	phase_slots[index] = NONE
	pending[index] = NONE
	casts[index] = null
	hidden[index] = 0
	conceal_timers[index] = -1.0
	wake_at[index] = 0.0
	for slot: int in MAX_SKILLS:
		skill_ready[index * MAX_SKILLS + slot] = 0.0


## 把第 from 隻的狀態搬到 to（EnemyManager 移除死掉的怪時）。
func move(from: int, to: int) -> void:
	phases[to] = phases[from]
	phase_timers[to] = phase_timers[from]
	phase_velocities[to] = phase_velocities[from]
	phase_slots[to] = phase_slots[from]
	pending[to] = pending[from]
	casts[to] = casts[from]
	casts[from] = null
	hidden[to] = hidden[from]
	conceal_timers[to] = conceal_timers[from]
	wake_at[to] = wake_at[from]
	for slot: int in MAX_SKILLS:
		skill_ready[to * MAX_SKILLS + slot] = skill_ready[from * MAX_SKILLS + slot]


## 讓一隻怪照 velocity 走 duration 秒（EnemyManager.command）。
func command(index: int, velocity: Vector2, duration: float) -> void:
	phases[index] = PHASE_COMMAND
	phase_timers[index] = duration
	phase_velocities[index] = velocity


## 依移動方式、技能與階段修正第 i 隻下一步想走的速度。desired：追擊的速度（EnemyManager 算好的）；
## to_player：到玩家中心；touch：兩者半徑和；speed：這種怪現在的追擊速率；can_act：沒被控制。
func behave(
	i: int,
	type_index: int,
	desired: Vector2,
	to_player: Vector2,
	touch: float,
	delta: float,
	speed: float,
	uid: int,
	can_act: bool
) -> Vector2:
	var phase: int = phases[i]
	var timer: float = phase_timers[i] - delta
	phase_timers[i] = timer
	var own: int = i * MAX_SKILLS
	var skill_count: int = type_skill_counts[type_index]
	if phase == PHASE_COMMAND:
		if timer > 0.0:
			return phase_velocities[i]
		phases[i] = PHASE_IDLE
		phase = PHASE_IDLE
		phase_timers[i] = 0.0
		timer = 0.0
	var first: int = type_index * MAX_SKILLS
	if phase == PHASE_WINDUP or phase == PHASE_DASH:
		return _charging(i, first + phase_slots[i], phase, timer, desired)
	var distance_sq: float = to_player.length_squared()
	var result: Vector2 = desired
	if type_stealth_reveal[type_index] > 0.0:
		_stealth(i, type_index, distance_sq, delta)
	var move_mode: int = type_move[type_index]
	if move_mode == MOVE_BURROW:
		result = _burrow(i, type_index * PARAM_STRIDE, desired, distance_sq, delta)
	elif move_mode != MOVE_CHASE:
		result = _move(i, type_index, phase, timer, desired, to_player, distance_sq, uid)
	if hidden[i] != 0:
		# 地下與隱形中：不放招，冷卻照算。
		return result
	var now: float = clock
	for slot: int in skill_count:
		var ready: float = skill_ready[own + slot]
		var skill: int = type_skills[first + slot]
		var base: int = (first + slot) * PARAM_STRIDE
		if skill == SKILL_SHOOT:
			# 身體表面的距離：太近就後退，在保持距離內就站著射。
			var gap: float = sqrt(distance_sq) - touch
			if gap < type_skill_params[base + 2] and distance_sq > 0.0:
				result = -to_player.normalized() * speed
			elif gap < type_skill_params[base + 1]:
				result = Vector2.ZERO
		elif ready > now:
			continue
		elif skill == SKILL_CHARGE:
			var reach: float = type_skill_params[base]
			if distance_sq <= reach * reach and distance_sq > 0.0:
				phases[i] = PHASE_WINDUP
				phase_slots[i] = slot
				phase_timers[i] = type_skill_params[base + 1]
				phase_velocities[i] = (
					to_player.normalized() * (speed * type_skill_params[base + 3])
				)
				return Vector2.ZERO
		elif skill == SKILL_CAST:
			var cast_reach: float = type_skill_params[base]
			if can_act and pending[i] == NONE and distance_sq <= cast_reach * cast_reach:
				skill_ready[own + slot] = now + type_skill_params[base + 1]
				pending[i] = slot
				_any_casts = true
	var earliest: float = INF
	for slot: int in skill_count:
		earliest = minf(earliest, skill_ready[own + slot])
	wake_at[i] = earliest
	return result


## 開始這一步記下的預警招式、推進預備中的（在 EnemyManager.step 之後；索引在兩次 step 之間穩定）。
func step_casts(battle: Battle, delta: float) -> void:
	if not _any_casts:
		return
	var enemies: EnemyManager = battle.enemies
	var active: int = 0
	for i: int in enemies.count:
		var cast: MonsterCast = casts[i]
		if cast == null or not cast.active:
			continue
		if enemies.hp[i] <= 0.0:
			cast.active = false
		elif not cast.advance(battle, i, delta):
			active += 1
	for i: int in enemies.count:
		var slot: int = pending[i]
		if slot == NONE:
			continue
		pending[i] = NONE
		if active >= cast_limit or enemies.hp[i] <= 0.0:
			continue
		if casts[i] == null:
			casts[i] = MonsterCast.new()
		casts[i].begin(
			battle,
			i,
			type_casts[enemies.types[i] * MAX_SKILLS + slot],
			damage_scale * enemies.damage_scales[i] * DotEffects.enemy_damage_factor(enemies, i)
		)
		active += 1
	_any_casts = active > 0


## 移動方式（一般與停頓階段）。
func _move(
	i: int,
	type_index: int,
	phase: int,
	timer: float,
	desired: Vector2,
	to_player: Vector2,
	distance_sq: float,
	uid: int
) -> Vector2:
	var base: int = type_index * PARAM_STRIDE
	match type_move[type_index]:
		MOVE_FLYING, MOVE_FLEE:
			# 飛行：不看流場（流場會繞過障礙物），直線朝玩家飛。逃竄：直接遠離玩家（金袋侏儒平常由
			# GreedGnomes 下移動指令，這是沒有指令時的退路）。
			if desired != Vector2.ZERO and distance_sq > 0.0:
				var away: float = -1.0 if type_move[type_index] == MOVE_FLEE else 1.0
				return to_player * (away * desired.length() / sqrt(distance_sq))
		MOVE_FLANK:
			# 離玩家遠時往側面偏（左右依識別碼的奇偶），越近偏得越少，到 distance 以內直接衝。
			var reach: float = type_move_params[base]
			var distance: float = sqrt(distance_sq)
			if distance > reach and reach > 0.0:
				var weight: float = minf(1.0, (distance - reach) / reach)
				var side: float = 1.0 if uid % 2 == 0 else -1.0
				return desired.rotated(type_move_params[base + 1] * weight * side)
		MOVE_HOP:
			# 以 speed_multiplier 倍速走 hop_time 秒，停 pause 秒，重複。
			if phase == PHASE_PAUSE:
				if timer > 0.0:
					return Vector2.ZERO
				phases[i] = PHASE_IDLE
				phase_timers[i] = type_move_params[base]
			elif timer <= 0.0:
				phases[i] = PHASE_PAUSE
				phase_timers[i] = type_move_params[base + 1]
				return Vector2.ZERO
			return desired * type_move_params[base + 2]
	return desired


## 鑽地：離玩家超過 surface_distance、而且鑽出來後待滿 surface_time 秒時鑽下去，在地下以
## speed_multiplier 倍速前進；到 surface_distance 以內鑽出來。剛生成的怪離玩家遠就直接鑽下去。
func _burrow(i: int, base: int, desired: Vector2, distance_sq: float, delta: float) -> Vector2:
	var surface: float = type_move_params[base]
	var near: bool = distance_sq <= surface * surface
	if hidden[i] != 0:
		if not near:
			return desired * type_move_params[base + 1]
		hidden[i] = 0
		conceal_timers[i] = type_move_params[base + 2]
		return desired
	var timer: float = conceal_timers[i] - delta
	conceal_timers[i] = timer
	if timer <= 0.0 and not near:
		hidden[i] = 1
		return desired * type_move_params[base + 1]
	return desired


## 隱形：剛生成時開始隱形，離玩家 stealth_reveal 以內或時間到就現身，之後不再隱形。
func _stealth(i: int, type_index: int, distance_sq: float, delta: float) -> void:
	var timer: float = conceal_timers[i]
	if timer < 0.0:
		hidden[i] = 1
		conceal_timers[i] = type_stealth_time[type_index]
		return
	if hidden[i] == 0:
		return
	timer -= delta
	var reveal: float = type_stealth_reveal[type_index]
	if timer <= 0.0 or distance_sq <= reveal * reveal:
		hidden[i] = 0
		timer = 0.0
	conceal_timers[i] = timer


## 衝撞的預備與衝刺。slot_index：技能格在 type_skills 的索引。
func _charging(i: int, slot_index: int, phase: int, timer: float, desired: Vector2) -> Vector2:
	var base: int = slot_index * PARAM_STRIDE
	if phase == PHASE_WINDUP:
		if timer > 0.0:
			return Vector2.ZERO
		phases[i] = PHASE_DASH
		phase_timers[i] = type_skill_params[base + 2]
		return phase_velocities[i]
	if timer > 0.0:
		return phase_velocities[i]
	phases[i] = PHASE_IDLE
	phase_timers[i] = 0.0
	skill_ready[i * MAX_SKILLS + slot_index % MAX_SKILLS] = clock + type_skill_params[base + 4]
	return desired


func _add_type(monster: Dictionary) -> void:
	var move: Dictionary = monster.get("move", {})
	var move_mode: int = maxi(0, MOVE_IDS.find(str(move.get("id", ""))))
	type_move.append(move_mode)
	type_move_params.append_array(_params(move, MOVE_PARAM_KEYS.get(move_mode, [])))
	var big: bool = str(monster.get("rank", "normal")) in ["miniboss", "boss"]
	var skills: Array = [] if big else monster.get("skills", [])
	var shot_slot: int = NONE
	var reach: float = 0.0
	for slot: int in MAX_SKILLS:
		var entry: Dictionary = skills[slot] if slot < skills.size() else {}
		var skill: int = _skill_kind(str(entry.get("id", "")))
		type_skills.append(skill)
		type_casts.append(entry if skill == SKILL_CAST else {})
		type_skill_params.append_array(_params(entry, SKILL_PARAM_KEYS.get(skill, [])))
		if skill == SKILL_SHOOT and shot_slot == NONE:
			shot_slot = slot
		if skill == SKILL_CHARGE or skill == SKILL_CAST:
			# 用存進參數表的值（和 behave 比的同一個數）。
			reach = maxf(reach, type_skill_params[type_skill_params.size() - PARAM_STRIDE])
	type_shot_slot.append(shot_slot)
	type_skill_counts.append(mini(skills.size(), MAX_SKILLS))
	var reveal: float = float(monster.get(MonsterAbilities.KEY_STEALTH_REVEAL, 0.0))
	type_stealth_reveal.append(reveal)
	type_stealth_time.append(float(monster.get(MonsterAbilities.KEY_STEALTH_TIME, 0.0)))
	var active: bool = big or move_mode != MOVE_CHASE or not skills.is_empty() or reveal > 0.0
	type_active.append(1 if active else 0)
	var sleepy: bool = (
		active and not big and move_mode == MOVE_CHASE and shot_slot == NONE and reveal <= 0.0
	)
	type_sleepy.append(1 if sleepy else 0)
	type_reach_sq.append(reach * reach)
	var wall: int = WALL_NORMAL
	if move_mode == MOVE_FLYING:
		wall = WALL_FLYING
	elif big:
		wall = WALL_BIG
	type_wall.append(wall)


static func _skill_kind(skill_id: String) -> int:
	if skill_id.is_empty():
		return NONE
	if skill_id == "charge":
		return SKILL_CHARGE
	if skill_id == "shoot":
		return SKILL_SHOOT
	return SKILL_CAST if MonsterAbilities.CAST_SKILLS.has(skill_id) else NONE


## 依 keys 的順序取出 PARAM_STRIDE 格參數（沒有的補 0）。
static func _params(entry: Dictionary, keys: Array) -> PackedFloat32Array:
	var values: PackedFloat32Array = []
	for slot: int in PARAM_STRIDE:
		var value: float = 0.0
		if slot < keys.size():
			var key: String = str(keys[slot])
			value = float(entry.get(key, 0.0))
			if key.ends_with("_deg"):
				value = deg_to_rad(value)
		values.append(value)
	return values
