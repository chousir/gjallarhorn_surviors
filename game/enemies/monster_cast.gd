class_name MonsterCast
extends RefCounted
## 一隻怪放一招預警招式（MonsterAbilities.CAST_SKILLS）：預備（原地不動，地上顯示預警範圍
## windup 秒）→ 出招。頭目（BossController 依序輪流）與一般怪（EnemyAbilities，冷卻到了、
## 玩家在 range 內）共用這一套。招式的參數是展開後的技能資料（data/monsters/abilities.json）：
## - slam：圓形重擊。target = self（以自己為中心）或 player（玩家當下的位置）；count > 1 時每隔
##   spacing 秒在玩家當下的位置再補一個。inner_radius > 0 時是環（內圈安全）；pool_duration > 0 時
##   每個圓結算後留下毒池（每秒 pool_damage，持續 pool_duration 秒）。
## - cone：朝玩家的扇形（radius、angle_deg）。
## - line_charge：朝玩家的長條（length、width），預警結束時沿長條衝到底（dash_time 秒）；
##   pool_duration > 0 時長條結算後留下火痕（和重擊留池同一條路：每秒 pool_damage，持續 pool_duration
##   秒；撞牆提早停下時仍是整條預警長條）。
## - pounce：玩家位置的圓（radius），落地前 leap_time 秒起跳，落地時結算。
## - summon：在自己周圍一圈（radius）預告 count 個位置，時間到在那裡生成 monster
##   （同一隻怪同時存活的召喚物最多 count 隻）。
## - barrage：預警後向四周平均射出 count 發；waves > 1 時每隔 wave_interval 秒再射一波，
##   每波轉 rotate_deg 度。volley：朝玩家扇形射出 count 發（spread_deg）。
## - rockfall：玩家腳下一個圓，其餘 count − 1 個平均排在玩家周圍 spread 的距離上。
## - pool：同樣的排法放 count 個毒池（radius），結算後持續 duration 秒、每秒 damage。
## - blink：自己腳下的圓（radius），出招時瞬移到離玩家更遠 distance 的地方（被擋住就換方向）。
## - fog（只有頭目）：同落石的排法在玩家周圍標 count 個無傷害記號（霧區的大小 radius），出招時在
##   那裡放局部濃霧（FogPatches.add_patch，持續 duration 秒；地圖的霧停用或暫停時照常）。
## - carts（只有頭目）：腳下蓄力圈；出招時在離玩家至少 min_distance 的軌道格加開 count 台追擊的礦車
##   （GhostCarts.add_chaser：速度 speed、車身 radius、撞到玩家扣最大 HP 的 hit_ratio、同一台
##   hit_cooldown 秒內不再撞、lifetime 秒後消失；全場追擊的礦車最多 max_extra 台）。
## fog、carts 放不了（地圖沒有霧、沒有軌道、加開的礦車滿了、沒有夠遠的軌道格）時頭目不選（available）。
## 毒池每 Battle.player_statuses.tick 秒扣一下（玩家異常狀態的間隔；0 = 毒池不扣血）。
## 範圍與投射物的傷害乘上 damage_scale（難度的敵人傷害倍率），並帶著「施放者／招式」的來源 ID
## （Battle.damage_taken；受傷統計用）、招式的 element（屬性）與 status（命中時給玩家的異常狀態）。
## 頭目另外給：tempo（預備時間的倍數，第二階段變快）、guard_reach（有傷害的範圍加上貼身範圍：
## 結算時玩家離施放者中心「身體半徑 + guard_reach」以內也算命中）。同時結算的一組範圍（落石）與
## 多波彈幕只有第一個有貼身範圍（貼身時剛好一下）；環沒有（內圈本來就是安全區）。
## track（秒）> 0 的招：預備期間扇形與衝撞的方向、撲擊與「打玩家位置」的重擊位置一直跟著玩家，
## 到出招前 track 秒才鎖定（撲擊至少在起跳時鎖定）。衝撞與撲擊照鎖定時的方向與位置出招。
## 連續技的一步可以指定施放位置（anchor，BossController 依 at 給）：ANCHOR_POINT = 圓心固定在 point
## （重擊、撲擊的落點、落石與毒池的中心；不追蹤），ANCHOR_PLAYER = 重擊打玩家的位置（照 track 追蹤）。
## battle 只當參數傳進來，不保存。同一個物件可以重複使用（召喚物的紀錄跨招保留）。

## 收招後恢復追擊前的停頓（秒）。
const RECOVER_TIME: float = 0.5
## 彈幕蓄力時在腳下的預告圈 = 身體半徑 × 這個倍數。
const CHARGE_UP_RING: float = 1.8
## 召喚預告圈的半徑。
const SUMMON_MARK_RADIUS: float = 0.6
## 投射物飛行的距離（單位）。
const PROJECTILE_RANGE: float = 18.0
## 閃離被擋住時依序試的方向（離開玩家的方向轉幾度）。
const BLINK_TURNS_DEG: PackedFloat32Array = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
## 施放位置：照招式自己的寫法、固定在一點、玩家。
const ANCHOR_DEFAULT: int = 0
const ANCHOR_POINT: int = 1
const ANCHOR_PLAYER: int = 2
## 出完後以頭目當下的位置當終點的招（會移動自己）。
const MOVING_SKILLS: PackedStringArray = ["line_charge", "pounce", "blink"]
const FOG: String = "fog"
const CARTS: String = "carts"

## 正在預備（begin 之後、出招之前）。
var active: bool = false
## 目前這一招的資料。
var skill: Dictionary = {}
var damage_scale: float = 1.0
## 這一招的來源 ID（DamageTakenLog）。
var source: int = DamageTakenLog.NONE
## 施放者的怪物種類索引（玩家的種族抗性用）。
var attacker: int = PlayerResists.NO_ATTACKER

## 已經過的時間、預備時間、從預備開始到收招的時間（重擊有補圓時較長）、
## 補上的圓還剩幾個、下一個補圓的時間、是否已起跳。
var _elapsed: float = 0.0
var _windup: float = 0.0
var _duration: float = 0.0
var _followups: int = 0
var _next_followup: float = 0.0
var _leaped: bool = false
var _aim: Vector2 = Vector2.RIGHT
var _target: Vector2 = Vector2.ZERO
var _marks: PackedVector2Array = []
## 這一招的第一個範圍（追蹤時要轉向或移動的那個）與全部有傷害的範圍（貼身範圍跟著施放者）。
var _main: HazardField.Hazard = null
var _damaging: Array[HazardField.Hazard] = []
## 追蹤到這個時間點（預備開始起算）；不追蹤時是 0。
var _lock_at: float = 0.0
## 重擊與撲擊的位置是否跟著玩家（施放位置固定時不跟）。
var _follows_player: bool = false
var _guard_reach: float = 0.0
## 多波彈幕：總波數、波與波的間隔、已經射出的波數。
var _waves: int = 1
var _wave_spacing: float = 0.0
var _waves_fired: int = 0
## 召喚出來的怪的識別碼，依怪物 ID 分開（算同時存活數用）。
var _summons: Dictionary[String, PackedInt32Array] = {}


## 開始預備：放預警範圍、讓怪原地停住。index：施放者在 EnemyManager 的索引。
## tempo：預備時間的倍數；guard：貼身範圍（身體半徑之外再加的距離，0 = 沒有）；
## anchor、point：施放位置（ANCHOR_*）。
func begin(
	battle: Battle,
	index: int,
	data: Dictionary,
	scale: float,
	tempo: float = 1.0,
	guard: float = 0.0,
	anchor: int = ANCHOR_DEFAULT,
	point: Vector2 = Vector2.ZERO
) -> void:
	skill = data
	damage_scale = scale
	active = true
	var enemies: EnemyManager = battle.enemies
	var position: Vector2 = enemies.positions[index]
	var player: Vector2 = battle.motor.position
	_elapsed = 0.0
	_windup = float(skill.get("windup", 1.0)) * tempo
	_duration = _windup
	_main = null
	_damaging.clear()
	_guard_reach = enemies.radii[index] + guard if guard > 0.0 else 0.0
	var track: float = float(skill.get("track", 0.0))
	if str(skill.get("id", "")) == "pounce":
		track = maxf(track, float(skill.get("leap_time", 0.2))) if track > 0.0 else 0.0
	_lock_at = maxf(0.0, _windup - track) if track > 0.0 else 0.0
	_followups = 0
	_leaped = false
	_marks.clear()
	_waves = 1
	_wave_spacing = 0.0
	_waves_fired = 0
	_aim = (player - position).normalized() if player != position else Vector2.RIGHT
	_target = point if anchor == ANCHOR_POINT else player
	var kind: String = str(skill.get("id", ""))
	_follows_player = (
		anchor == ANCHOR_PLAYER
		or (
			anchor == ANCHOR_DEFAULT
			and (kind == "pounce" or str(skill.get("target", "")) == "player")
		)
	)
	attacker = enemies.types[index]
	source = battle.damage_taken.source_id(
		enemies.type_ids[enemies.types[index]], str(skill.get("id", ""))
	)
	var hazards: HazardField = battle.hazards
	var first_new: int = hazards.hazards.size()
	var damage: float = float(skill.get("damage", 0.0)) * damage_scale
	var hazard: HazardField.Hazard = null
	match str(skill.get("id", "")):
		"slam":
			var center: Vector2 = position if str(skill.get("target", "self")) == "self" else player
			if anchor != ANCHOR_DEFAULT:
				center = _target
			hazard = _slam_at(battle, center, damage)
			_followups = maxi(0, int(skill.get("count", 1)) - 1)
			_next_followup = float(skill.get("spacing", 0.0))
			_duration = _windup + _next_followup * _followups
		"cone":
			hazard = hazards.add_cone(
				position,
				_aim,
				float(skill.get("radius", 1.0)),
				deg_to_rad(float(skill.get("angle_deg", 90.0))),
				_windup,
				damage
			)
		"line_charge":
			hazard = hazards.add_line(
				position,
				_aim,
				float(skill.get("length", 1.0)),
				float(skill.get("width", 1.0)),
				_windup,
				damage
			)
			var lasting: float = float(skill.get("pool_duration", 0.0))
			if lasting > 0.0:
				_make_pool(
					battle, hazard, float(skill.get("pool_damage", 0.0)) * damage_scale, lasting
				)
		"pounce":
			hazard = hazards.add_circle(_target, float(skill.get("radius", 1.0)), _windup, damage)
		"summon":
			var amount: int = int(skill.get("count", 1))
			var ring: float = float(skill.get("radius", 2.0))
			for k: int in amount:
				var spot: Vector2 = battle.map.clamp_to_bounds(
					position + Vector2.RIGHT.rotated(TAU * k / amount) * ring, SUMMON_MARK_RADIUS
				)
				_marks.append(spot)
				hazards.add_circle(spot, SUMMON_MARK_RADIUS, _windup, 0.0)
		"barrage", "volley":
			hazards.add_circle(position, enemies.radii[index] * CHARGE_UP_RING, _windup, 0.0)
			if str(skill.get("id", "")) == "barrage":
				_waves = maxi(1, int(skill.get("waves", 1)))
				_wave_spacing = float(skill.get("wave_interval", 0.0)) * tempo
				_duration = _windup + _wave_spacing * (_waves - 1)
		"rockfall", "pool":
			hazard = _scatter_hazards(battle, _target, position, damage)
		"blink":
			hazard = hazards.add_circle(position, float(skill.get("radius", 1.0)), _windup, damage)
		FOG:
			var size: float = float(skill.get("radius", 1.0))
			_marks = _scatter_spots(
				battle,
				_target,
				position,
				maxi(1, int(skill.get("count", 1))),
				float(skill.get("spread", 0.0)),
				size
			)
			for spot: Vector2 in _marks:
				hazards.add_circle(spot, size, _windup, 0.0)
		CARTS:
			hazards.add_circle(position, enemies.radii[index] * CHARGE_UP_RING, _windup, 0.0)
	if hazard != null:
		_main = hazard
		_mark_damaging(hazard, position)
	_stamp_owner(battle, index, first_new)
	# 預備期間原地不動（撲擊與衝鋒到時候另外下指令）。
	enemies.command(index, Vector2.ZERO, _duration)


## 預備經過的秒數（預讀的身體脈動用）。
func elapsed() -> float:
	return _elapsed


## 這一招的預備秒數（已乘節奏）與瞄準方向（頭目模型對齊動作與朝向用）。
func windup_duration() -> float:
	return _windup


func aim_direction() -> Vector2:
	return _aim


## 這一招的終點（連續技下一步的 at = end）：會移動自己的招（衝撞、撲擊、閃離）是施放者當下的位置，
## 其他有圓心的招是第一個範圍的圓心，再其次是施放者當下的位置。出完（而且移動停下）後呼叫。
func end_point(enemies: EnemyManager, index: int) -> Vector2:
	if not MOVING_SKILLS.has(str(skill.get("id", ""))) and _main != null:
		if _main.shape == HazardField.SHAPE_CIRCLE or _main.shape == HazardField.SHAPE_RING:
			return _main.origin
	return enemies.positions[index]


## 前進一步（預備中）。回傳這一步是否出招（出招後 active 變回 false）。
func advance(battle: Battle, index: int, delta: float) -> bool:
	_elapsed += delta
	var enemies: EnemyManager = battle.enemies
	var kind: String = str(skill.get("id", ""))
	if kind == "slam" and _followups > 0 and _elapsed >= _next_followup:
		_followups -= 1
		_next_followup += float(skill.get("spacing", 0.0))
		var first_new: int = battle.hazards.hazards.size()
		var followup: HazardField.Hazard = _slam_at(
			battle, battle.motor.position, float(skill.get("damage", 0.0)) * damage_scale
		)
		_mark_damaging(followup, enemies.positions[index])
		_stamp_owner(battle, index, first_new)
	if _elapsed < _lock_at:
		_track(battle, kind)
	for hazard: HazardField.Hazard in _damaging:
		hazard.guard_center = enemies.positions[index]
	if kind == "pounce" and not _leaped:
		var leap_time: float = float(skill.get("leap_time", 0.2))
		if _elapsed >= _windup - leap_time:
			_leaped = true
			var position: Vector2 = enemies.positions[index]
			enemies.command(index, (_target - position) / leap_time, leap_time)
	if kind == "barrage":
		while _waves_fired < _waves and _elapsed >= _windup + _wave_spacing * _waves_fired:
			_barrage_wave(battle, enemies.positions[index])
	# 補上的圓（重擊 count > 1）與後面幾波彈幕也要等到最後一個結算完才收招。
	if _elapsed < _duration:
		return false
	_release(battle, index, kind)
	active = false
	return true


## 追蹤中：方向與目標位置跟著玩家。
func _track(battle: Battle, kind: String) -> void:
	var player: Vector2 = battle.motor.position
	if _main == null or player == _main.origin:
		return
	match kind:
		"cone", "line_charge":
			_aim = (player - _main.origin).normalized()
			_main.direction = _aim
		"pounce", "slam":
			if _follows_player:
				_target = player
				_main.origin = player


## 重擊的一個圓（或環），有寫 pool_duration 時結算後留下毒池。
func _slam_at(battle: Battle, center: Vector2, damage: float) -> HazardField.Hazard:
	var radius: float = float(skill.get("radius", 1.0))
	var inner: float = float(skill.get("inner_radius", 0.0))
	var hazard: HazardField.Hazard = (
		battle.hazards.add_ring(center, radius, inner, _windup, damage)
		if inner > 0.0
		else battle.hazards.add_circle(center, radius, _windup, damage)
	)
	var lasting: float = float(skill.get("pool_duration", 0.0))
	if lasting > 0.0:
		_make_pool(battle, hazard, float(skill.get("pool_damage", 0.0)) * damage_scale, lasting)
	return hazard


## 落石、毒池、放霧的位置：玩家腳下一個，其餘 amount − 1 個平均排在玩家周圍 spread 的距離上
## （從施放者那一側開始），夾在地圖內（留 margin）。
static func _scatter_spots(
	battle: Battle, player: Vector2, caster: Vector2, amount: int, spread: float, margin: float
) -> PackedVector2Array:
	var start: Vector2 = (caster - player).normalized() if caster != player else Vector2.RIGHT
	var spots: PackedVector2Array = [player]
	for k: int in range(1, amount):
		var offset: Vector2 = start.rotated(TAU * (k - 1) / (amount - 1)) * spread
		spots.append(battle.map.clamp_to_bounds(player + offset, margin))
	return spots


## 落石與毒池（排法見 _scatter_spots）。回傳第一個（玩家腳下，有貼身範圍）；其他的只帶來源與元素。
func _scatter_hazards(
	battle: Battle, player: Vector2, caster: Vector2, damage: float
) -> HazardField.Hazard:
	var pool: bool = str(skill.get("id", "")) == "pool"
	var radius: float = float(skill.get("radius", 1.0))
	var spots: PackedVector2Array = _scatter_spots(
		battle,
		player,
		caster,
		maxi(1, int(skill.get("count", 1))),
		float(skill.get("spread", 0.0)),
		radius
	)
	var first: HazardField.Hazard = null
	for k: int in spots.size():
		var hazard: HazardField.Hazard = battle.hazards.add_circle(
			spots[k], radius, _windup, 0.0 if pool else damage
		)
		if pool:
			_make_pool(battle, hazard, damage, float(skill.get("duration", 0.0)))
		if k == 0:
			first = hazard
		else:
			hazard.source = source
			hazard.element = str(skill.get("element", ""))
			hazard.status = str(skill.get("status", ""))
			hazard.attacker = attacker
	return first


## 讓範圍結算後持續 duration 秒，每秒 per_second 傷害（間隔照玩家異常狀態的 tick）。
func _make_pool(
	battle: Battle, hazard: HazardField.Hazard, per_second: float, duration: float
) -> void:
	var tick: float = battle.player_statuses.tick
	if tick <= 0.0 or duration <= 0.0:
		return
	hazard.persist = duration
	hazard.tick = tick
	hazard.tick_damage = per_second * tick


## 這一招剛放的範圍（hazards 陣列 first 之後的）記上發動者，發動者死亡時一起取消。
static func _stamp_owner(battle: Battle, index: int, first: int) -> void:
	var placed: Array[HazardField.Hazard] = battle.hazards.hazards
	for k: int in range(first, placed.size()):
		placed[k].owner_uid = battle.enemies.uids[index]


## 有傷害的範圍：來源、元素、貼身範圍（環沒有貼身範圍）。
func _mark_damaging(hazard: HazardField.Hazard, caster: Vector2) -> void:
	hazard.source = source
	hazard.element = str(skill.get("element", ""))
	hazard.status = str(skill.get("status", ""))
	hazard.attacker = attacker
	if hazard.damage <= 0.0 or hazard.shape == HazardField.SHAPE_RING:
		return
	hazard.guard_center = caster
	hazard.guard_reach = _guard_reach
	_damaging.append(hazard)


## 預備結束的那一刻：衝鋒、召喚、射擊（範圍的傷害由 HazardField 自己結算）。
func _release(battle: Battle, index: int, kind: String) -> void:
	var enemies: EnemyManager = battle.enemies
	var position: Vector2 = enemies.positions[index]
	match kind:
		"line_charge":
			var dash_time: float = float(skill.get("dash_time", 0.5))
			enemies.command(index, _aim * (float(skill.get("length", 1.0)) / dash_time), dash_time)
		"summon":
			# 同一種召喚物同時存活最多 count 隻（沒人清的話不會越召越多）。
			var monster: String = str(skill.get("monster", ""))
			var summoned: int = enemies.type_index_of(monster)
			var room: int = int(skill.get("count", 1)) - alive_summons(enemies, monster)
			var list: PackedInt32Array = _summons.get(monster, PackedInt32Array())
			for spot: Vector2 in _marks:
				if room <= 0:
					break
				if battle.map.overlaps_circle(spot, enemies.type_radius[maxi(summoned, 0)]):
					continue
				var index_spawned: int = enemies.spawn(summoned, spot)
				if index_spawned != EnemyManager.NONE:
					list.append(enemies.uids[index_spawned])
					room -= 1
			_summons[monster] = list
		"barrage":
			while _waves_fired < _waves:
				_barrage_wave(battle, position)
		"blink":
			_blink(battle, index)
		FOG:
			_release_fog(battle)
			enemies.command(index, Vector2.ZERO, RECOVER_TIME)
		CARTS:
			_release_carts(battle)
			enemies.command(index, Vector2.ZERO, RECOVER_TIME)
		"volley":
			var amount: int = int(skill.get("count", 1))
			var spread: float = deg_to_rad(float(skill.get("spread_deg", 0.0)))
			var aim: Vector2 = (battle.motor.position - position).normalized()
			var directions: Array[Vector2] = []
			for k: int in amount:
				var offset: float = (
					0.0
					if amount == 1
					else lerpf(-spread * 0.5, spread * 0.5, float(k) / (amount - 1))
				)
				directions.append(aim.rotated(offset))
			_fire_all(battle, position, directions)
		_:
			enemies.command(index, Vector2.ZERO, RECOVER_TIME)


## fog、carts 現在放不放得了（其他招一律 true）：地圖有霧；地圖有軌道、加開的礦車沒滿、
## 有離玩家至少 min_distance 的軌道格。頭目選招與連續技的步用（BossController）。
static func available(battle: Battle, data: Dictionary) -> bool:
	var hazards: MapHazards = battle.map_hazards
	match str(data.get("id", "")):
		FOG:
			return hazards != null and hazards.fog != null
		CARTS:
			if hazards == null or hazards.carts == null:
				return false
			var carts: GhostCarts = hazards.carts
			return (
				carts.chaser_count() < int(data.get("max_extra", 0))
				and carts.has_cell_beyond(
					battle.motor.position, float(data.get("min_distance", 0.0))
				)
			)
	return true


## 在預備時標好的位置放霧（時間用 FogPatches.clock）。
func _release_fog(battle: Battle) -> void:
	var fog: FogPatches = battle.map_hazards.fog if battle.map_hazards != null else null
	if fog == null:
		return
	var now: float = FogPatches.clock(battle)
	var size: float = float(skill.get("radius", 1.0))
	var lasting: float = float(skill.get("duration", 0.0))
	for spot: Vector2 in _marks:
		fog.add_patch(spot, size, now, now + lasting, true)


## 加開追擊的礦車：位置在出招這一刻選（離玩家至少 min_distance），不超過全場上限 max_extra。
func _release_carts(battle: Battle) -> void:
	var carts: GhostCarts = battle.map_hazards.carts if battle.map_hazards != null else null
	if carts == null:
		return
	var room: int = mini(
		int(skill.get("count", 1)), int(skill.get("max_extra", 0)) - carts.chaser_count()
	)
	if room <= 0:
		return
	var player: Vector2 = battle.motor.position
	for cell: Vector2i in carts.plan_cells(room, player, float(skill.get("min_distance", 0.0))):
		carts.add_chaser(
			cell,
			player,
			float(skill.get("speed", 0.0)),
			float(skill.get("radius", 0.0)),
			float(skill.get("lifetime", 0.0)),
			float(skill.get("hit_ratio", 0.0)),
			float(skill.get("hit_cooldown", 0.0)),
			source
		)


## 還活著的召喚物數量（順便把死掉的從清單移除）。monster：只算這一種；空字串 = 全部。
func alive_summons(enemies: EnemyManager, monster: String = "") -> int:
	var total: int = 0
	for key: String in _summons:
		var alive: PackedInt32Array = []
		for summon_uid: int in _summons[key]:
			if enemies.index_of_uid(summon_uid) != EnemyManager.NONE:
				alive.append(summon_uid)
		_summons[key] = alive
		if monster.is_empty() or key == monster:
			total += alive.size()
	return total


## 彈幕的一波：四周平均 count 發，第 n 波轉 n × rotate_deg 度；貼身補一下只在第一波。
func _barrage_wave(battle: Battle, from: Vector2) -> void:
	var amount: int = int(skill.get("count", 1))
	var turn: float = deg_to_rad(float(skill.get("rotate_deg", 0.0))) * _waves_fired
	var directions: Array[Vector2] = []
	for k: int in amount:
		directions.append(Vector2.RIGHT.rotated(TAU * k / amount + turn))
	_fire_all(battle, from, directions, _waves_fired == 0)
	_waves_fired += 1


## 閃離：從玩家那裡往外瞬移 distance；落點被擋住就依序換方向，都不行就留在原地。
func _blink(battle: Battle, index: int) -> void:
	var enemies: EnemyManager = battle.enemies
	var position: Vector2 = enemies.positions[index]
	var player: Vector2 = battle.motor.position
	var away: Vector2 = (position - player).normalized() if position != player else Vector2.RIGHT
	var distance: float = float(skill.get("distance", 0.0))
	var radius: float = enemies.radii[index]
	for turn: float in BLINK_TURNS_DEG:
		var spot: Vector2 = battle.map.clamp_to_bounds(
			position + away.rotated(deg_to_rad(turn)) * distance, radius
		)
		if not battle.map.overlaps_circle(spot, radius):
			enemies.positions[index] = spot
			enemies.velocities[index] = Vector2.ZERO
			break
	enemies.command(index, Vector2.ZERO, RECOVER_TIME)


## 射出一整組；有貼身範圍、玩家在範圍內、又沒有任何一發的路線會碰到玩家時，補一下必中
## （用一個立刻結算的範圍；有一發會碰到時就交給那一發，所以貼身時剛好一下）。guard = false 不補。
func _fire_all(
	battle: Battle, from: Vector2, directions: Array[Vector2], guard: bool = true
) -> void:
	var player: Vector2 = battle.motor.position
	var reach: float = float(skill.get("projectile_radius", 0.3)) + battle.motor.radius
	var covered: bool = false
	for direction: Vector2 in directions:
		_fire(battle, from, direction)
		var offset: Vector2 = player - from
		if offset.dot(direction) >= 0.0 and absf(direction.cross(offset)) <= reach:
			covered = true
	if not guard or _guard_reach <= 0.0 or covered or from.distance_to(player) > _guard_reach:
		return
	var damage: float = float(skill.get("damage", 0.0)) * damage_scale
	var guard_hit: HazardField.Hazard = battle.hazards.add_circle(from, 0.0, 0.0, damage)
	_mark_damaging(guard_hit, from)


func _fire(battle: Battle, from: Vector2, direction: Vector2) -> void:
	var speed: float = float(skill.get("projectile_speed", 1.0))
	battle.hostile.fire(
		from,
		direction * speed,
		float(skill.get("projectile_radius", 0.3)),
		float(skill.get("damage", 0.0)) * damage_scale,
		PROJECTILE_RANGE / speed,
		source,
		str(skill.get("status", "")),
		attacker,
		ElementIds.index_of(str(skill.get("element", "")))
	)
