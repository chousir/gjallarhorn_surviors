class_name GreedGnomes
extends RefCounted
## 逃竄金袋侏儒（M-47.3、SX-47；03-formulas.md 第 19 節「事件」）。EventDirector 擁有、在戰利品開啟時每步呼叫。
## 參數在平衡區段 events.gnome；沒有這一段、或這張圖的種類表沒有 monster 時不出現。
## - 時間軸：開局用 EventSchedule.plan_pushed 排好（windows 各一隻；在場上的 life 秒碰到頭目登場就延後
##   boss_push 秒；和號角隔 global_gap 秒；災主登場前 calamity_cutoff 秒起不排），用自己的亂數。
## - 生成：玩家周圍 360°、spawn_distance_min～max 的空地（找不到每秒再試，retry_time 秒還不行就放棄這一隻）。
##   同時最多一隻。
## - 命中次數制、免疫擊退與凍結暈眩在 EnemyManager／EnemyStatuses（怪物資料的 hit_count 等）。
## - 移動：每步下移動指令（EnemyManager.command）。
##   - 逃竄：遠離玩家的方向左右 flee_spread_deg 內取 flee_directions 個方向，往前 flee_lookahead 公尺的點
##     要走得過（不壓障礙物、在界內）；分數 = cos(偏離角) + density_weight × 那裡 density_radius 內的怪物數，
##     取最高的（往怪堆裡鑽）。都走不過時照遠離的方向（撞牆沿邊滑）。
##   - 嘲諷：離玩家 ≥ taunt_distance 而且冷卻好了（生成後也要等 taunt_cooldown），停 taunt_time 秒。
##   - 逃生：在場 portal_at 秒時在遠離玩家的方向 portal_distance 公尺開傳送門並衝過去；滿 life 秒消失（沒有懲罰）。
##   - 緩速最多壓到 min_slowed_speed（下指令時把速度除以緩速倍率補回來）。
## - 碎銀：跑的時候每 trail_interval 秒在腳下掉 trail_silver 的局內碎銀；每被扣一格噴 hit_silver。
## - 打倒（life 秒內；看 EnemyManager.hit_count_kills，被清場、despawn 不算）：在牠的位置噴
##   reward_silver_pieces 份、合計 reward_run_silver 的局內碎銀；局外碎銀
##   reward_home_silver_per_tier × 地圖最高裝備階級（RunState.home_silver，結算時帶回）；reward_gear_min～max
##   件地圖最高階的永久裝備（品質權重 reward_quality_base，吃發現率，至少稀有）；reward_card_chance 的機率
##   一張這張地圖的魔物卡（階級權重 reward_card_ranks，同階級均勻）。

const KIND_APPEAR: String = "gnome_appear"
const KIND_KILLED: String = "gnome_killed"
const KIND_ESCAPED: String = "gnome_escaped"
const PHASE_FLEE: int = 0
const PHASE_TAUNT: int = 1
const PHASE_PORTAL: int = 2
## 至少稀有（品質序號）。
const MIN_REWARD_QUALITY: int = 2
## 傳送門落點找不到空地時，左右轉幾次（每次 30°）。
const PORTAL_TURNS: int = 6
## 剛生成時的傳送門顯示幾秒。
const GATE_FLASH: float = 1.0

## 排好的時間（秒）與下一隻的序號。
var times: PackedFloat32Array = []
var stage: int = 0
var next_at: float = INF
## 場上那一隻的唯一識別碼（0 = 沒有）與狀態。
var uid: int = 0
var born_at: float = 0.0
var phase: int = PHASE_FLEE
var phase_until: float = 0.0
var next_taunt_at: float = 0.0
var next_trail_at: float = 0.0
var hits_seen: int = 0
var position: Vector2 = Vector2.INF
## 傳送門（逃生時，或剛生成的 GATE_FLASH 秒內；沒有時 INF）。
var gate_point: Vector2 = Vector2.INF
var gate_until: float = -INF
## 統計：生成、打倒、逃掉、放棄（沒地方生）、嘲諷次數；帶回主城的碎銀合計。
var spawned: int = 0
var killed: int = 0
var escaped: int = 0
var skipped: int = 0
var taunts: int = 0
var home_silver_given: int = 0

var _config: Dictionary = {}
var _rng: Rng
var _type_index: int = -2
var _halted: bool = false


## director：要讀頭目時間表；horn_times：已排好的號角（一起算 gap）。
func _init(
	config: Dictionary,
	director: SpawnDirector,
	horn_times: PackedFloat32Array,
	gap: float,
	seed_value: int
) -> void:
	_config = config
	_rng = Rng.new(seed_value)
	if config.is_empty():
		return
	var cutoff: float = director.calamity_time() - float(config.get("calamity_cutoff", 0.0))
	times = EventSchedule.plan_pushed(
		EventSchedule.read_windows(config.get("windows", [])),
		director.boss_times(),
		float(config.get("life", 0.0)),
		float(config.get("boss_push", 0.0)),
		cutoff,
		horn_times,
		gap,
		_rng
	)
	next_at = times[0] if not times.is_empty() else INF


func config() -> Dictionary:
	return _config


func active() -> bool:
	return uid != 0


## 災主戰：不再生成，場上的那一隻直接消失（不算逃掉）。
func halt(battle: Battle) -> void:
	var index: int = _find(battle.enemies)
	if index != EnemyManager.NONE:
		battle.enemies.despawn(index)
	disable()


## 不再生成，也不再管場上的那一隻（測試、頭目對戰清場用；要移除那一隻請用 halt）。
func disable() -> void:
	_halted = true
	next_at = INF
	uid = 0
	gate_point = Vector2.INF


func step(battle: Battle, director: SpawnDirector, delta: float) -> void:
	if _halted or _config.is_empty():
		return
	var now: float = director.elapsed
	if uid != 0:
		_step_active(battle, director, delta, now)
	elif now >= next_at:
		_try_spawn(battle, director, now)


## 這一局的種類索引（種類表沒有時 NONE）。
func type_index(enemies: EnemyManager) -> int:
	if _type_index == -2:
		_type_index = enemies.type_index_of(str(_config.get("monster", "")))
	return _type_index


## 現在這一隻剩幾格（沒有時 0；HUD 用）。
func hits_left(enemies: EnemyManager) -> int:
	return int(enemies.hits_left.get(uid, 0)) if uid != 0 else 0


## 現在這一隻還剩幾秒（沒有時 0；HUD 用）。
func time_left(now: float) -> float:
	return maxf(0.0, born_at + float(_config.get("life", 0.0)) - now) if uid != 0 else 0.0


func _try_spawn(battle: Battle, director: SpawnDirector, now: float) -> void:
	var type: int = type_index(battle.enemies)
	var point: Vector2 = Vector2.INF
	if type != EnemyManager.NONE:
		point = EventDirector.pick_ahead(
			battle,
			PI,
			float(_config.get("spawn_distance_min", 0.0)),
			float(_config.get("spawn_distance_max", 0.0)),
			float(_config.get("clearance", 1.0)),
			_rng
		)
	var index: int = battle.enemies.spawn(type, point) if point.is_finite() else EnemyManager.NONE
	if index == EnemyManager.NONE:
		if type == EnemyManager.NONE or now >= times[stage] + float(_config.get("retry_time", 0.0)):
			skipped += 1
			_advance()
		else:
			next_at = now + 1.0
		return
	uid = battle.enemies.uids[index]
	born_at = now
	phase = PHASE_FLEE
	next_taunt_at = now + float(_config.get("taunt_cooldown", 0.0))
	next_trail_at = now + float(_config.get("trail_interval", 0.0))
	hits_seen = battle.enemies.hits_left.get(uid, 0)
	position = point
	gate_point = point
	gate_until = now + GATE_FLASH
	spawned += 1
	_advance()
	director.announce(KIND_APPEAR, KIND_APPEAR)


func _advance() -> void:
	stage += 1
	next_at = times[stage] if stage < times.size() else INF


func _step_active(battle: Battle, director: SpawnDirector, delta: float, now: float) -> void:
	var enemies: EnemyManager = battle.enemies
	var index: int = _find(enemies)
	if index != EnemyManager.NONE:
		position = enemies.positions[index]
	var slain: int = enemies.hit_count_kills.find(uid)
	if slain >= 0:
		enemies.hit_count_kills.remove_at(slain)
		_reward(battle, director)
		return
	if index == EnemyManager.NONE or enemies.hp[index] <= 0.0:
		# 被清場或 despawn（不是打完最後一格）：沒有獎勵。
		uid = 0
		gate_point = Vector2.INF
		return
	var left: int = int(enemies.hits_left.get(uid, 0))
	if left < hits_seen:
		_scatter(battle, position, float(_config.get("hit_silver", 0.0)), 1)
		hits_seen = left
	var age: float = now - born_at
	if age >= float(_config.get("life", 0.0)):
		escaped += 1
		uid = 0
		gate_point = Vector2.INF
		enemies.despawn(index)
		director.announce(KIND_ESCAPED, KIND_ESCAPED)
		return
	if now >= next_trail_at and phase != PHASE_TAUNT:
		battle.silver_pickups.drop(position, float(_config.get("trail_silver", 0.0)))
		next_trail_at = now + float(_config.get("trail_interval", 0.0))
	var velocity: Vector2 = _velocity(battle, index, now, age)
	enemies.command(index, velocity, delta * 2.0)


## 這一步要走的速度（見檔頭）。
func _velocity(battle: Battle, index: int, now: float, age: float) -> Vector2:
	var enemies: EnemyManager = battle.enemies
	var player: Vector2 = battle.motor.position
	var away: Vector2 = position - player
	var distance: float = away.length()
	away = away / distance if distance > 1e-4 else Vector2.RIGHT
	var direction: Vector2 = Vector2.ZERO
	if phase == PHASE_PORTAL or age >= float(_config.get("portal_at", INF)):
		if phase != PHASE_PORTAL:
			phase = PHASE_PORTAL
			gate_point = _portal_spot(battle, away)
			gate_until = INF
		var to_gate: Vector2 = gate_point - position
		direction = to_gate.normalized() if to_gate.length() > 0.5 else Vector2.ZERO
	elif phase == PHASE_TAUNT and now < phase_until:
		return Vector2.ZERO
	elif distance >= float(_config.get("taunt_distance", INF)) and now >= next_taunt_at:
		var taunt: float = float(_config.get("taunt_time", 0.0))
		phase = PHASE_TAUNT
		phase_until = now + taunt
		next_taunt_at = now + taunt + float(_config.get("taunt_cooldown", 0.0))
		taunts += 1
		return Vector2.ZERO
	else:
		phase = PHASE_FLEE
		direction = _flee_direction(battle, index, away)
	var speed: float = enemies.type_speed[enemies.types[index]]
	var factor: float = enemies.statuses.speed_factor(index)
	if factor > 0.0 and factor < 1.0:
		var floor_speed: float = minf(speed, float(_config.get("min_slowed_speed", 0.0)))
		speed = maxf(speed * factor, floor_speed) / factor
	return direction * speed


## 逃竄的方向（見檔頭）。
func _flee_direction(battle: Battle, index: int, away: Vector2) -> Vector2:
	var enemies: EnemyManager = battle.enemies
	var map: ArenaMap = battle.map
	var radius: float = enemies.radii[index]
	var lookahead: float = float(_config.get("flee_lookahead", 0.0))
	var density_radius: float = float(_config.get("density_radius", 0.0))
	var weight: float = float(_config.get("density_weight", 0.0))
	var spread: float = deg_to_rad(float(_config.get("flee_spread_deg", 0.0)))
	var count: int = maxi(1, int(_config.get("flee_directions", 1)))
	var inner: Rect2 = map.bounds.grow(-radius)
	var best: Vector2 = away
	var best_score: float = -INF
	for k: int in count:
		var offset: float = 0.0 if count == 1 else spread * (float(k) / float(count - 1) - 0.5)
		var direction: Vector2 = away.rotated(offset)
		var probe: Vector2 = position + direction * lookahead
		if not inner.has_point(probe) or map.overlaps_circle(probe, radius):
			continue
		var crowd: int = enemies.query_circle(probe, density_radius).size()
		var score: float = cos(offset) + weight * float(crowd)
		if score > best_score:
			best_score = score
			best = direction
	return best


## 傳送門：遠離玩家的方向 portal_distance 公尺；那裡不能站就左右轉著找，都不行就在原地。
func _portal_spot(battle: Battle, away: Vector2) -> Vector2:
	var map: ArenaMap = battle.map
	var reach: float = float(_config.get("portal_distance", 0.0))
	var clearance: float = float(_config.get("clearance", 1.0))
	for turn: int in PORTAL_TURNS + 1:
		var side: float = 1.0 if turn % 2 == 0 else -1.0
		var angle: float = deg_to_rad(30.0) * float((turn + 1) / 2) * side
		var point: Vector2 = position + away.rotated(angle) * reach
		if (
			map.bounds.grow(-clearance).has_point(point)
			and not map.overlaps_circle(point, clearance)
		):
			return point
	return position


## 打倒的獎勵（見檔頭）。
func _reward(battle: Battle, director: SpawnDirector) -> void:
	var at: Vector2 = position
	uid = 0
	gate_point = Vector2.INF
	killed += 1
	_scatter(
		battle,
		at,
		float(_config.get("reward_run_silver", 0.0)),
		maxi(1, int(_config.get("reward_silver_pieces", 1)))
	)
	var home: int = 0
	if battle.gear_drops != null:
		home = int(_config.get("reward_home_silver_per_tier", 0)) * battle.gear_drops.top_tier()
		var weights: Array = _config.get("reward_quality_base", [])
		var discovery: float = battle.stats.bonus(StatIds.DISCOVERY)
		var pieces: int = battle.gear_rng.randi_range(
			int(_config.get("reward_gear_min", 0)), int(_config.get("reward_gear_max", 0))
		)
		for k: int in pieces:
			var item: Dictionary = battle.gear_drops.roll_item_weighted(
				weights, MIN_REWARD_QUALITY, discovery
			)
			if not item.is_empty():
				battle.drop_field.drop(
					at,
					{GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item},
					battle.map,
					battle.gear_rng
				)
	battle.run.home_silver += home
	home_silver_given += home
	if (
		battle.gear_drops != null
		and battle.gear_rng.chance(float(_config.get("reward_card_chance", 0.0)))
	):
		var card_monster: String = _pick_card_monster(battle)
		if not card_monster.is_empty():
			battle.drop_field.drop(
				at,
				{
					GearDrops.KEY_KIND: GearDrops.KIND_CARD,
					GearDrops.KEY_CARD: GearDrops.card_id(card_monster)
				},
				battle.map,
				battle.gear_rng
			)
	director.announce(KIND_KILLED, str(home))


## 這張地圖的魔物卡：先依 reward_card_ranks 抽階級（這張圖沒有的階級不抽），同階級的怪均勻。
func _pick_card_monster(battle: Battle) -> String:
	var by_rank: Dictionary[String, PackedStringArray] = {}
	for type: int in battle.type_card_monsters.size():
		var monster: String = battle.type_card_monsters[type]
		var rank: String = battle.type_rank_ids[type]
		if monster.is_empty() or monster.begins_with(GameData.EVENT_MONSTER_PREFIX):
			continue
		if not by_rank.has(rank):
			by_rank[rank] = PackedStringArray()
		if not by_rank[rank].has(monster):
			by_rank[rank].append(monster)
	var ranks: Dictionary = _config.get("reward_card_ranks", {})
	var ids: PackedStringArray = []
	var weights: PackedFloat32Array = []
	for rank: Variant in ranks:
		if by_rank.has(str(rank)):
			ids.append(str(rank))
			weights.append(float(ranks[rank]))
	var pick: int = battle.gear_rng.pick_weighted(weights)
	if pick < 0:
		return ""
	var pool: PackedStringArray = by_rank[ids[pick]]
	return pool[battle.gear_rng.randi_range(0, pool.size() - 1)]


## 在 at 附近 burst_radius 內噴 pieces 份、合計 total 的局內碎銀。
func _scatter(battle: Battle, at: Vector2, total: float, pieces: int) -> void:
	if total <= 0.0:
		return
	var reach: float = float(_config.get("burst_radius", 0.0))
	for k: int in pieces:
		var offset: Vector2 = Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf() * reach
		var point: Vector2 = battle.map.clamp_to_bounds(at + offset, 0.2)
		battle.silver_pickups.drop(point, total / float(pieces))


## 場上那一隻的索引（清掉了就是 NONE）。
func _find(enemies: EnemyManager) -> int:
	if uid == 0:
		return EnemyManager.NONE
	for index: int in enemies.count:
		if enemies.uids[index] == uid:
			return index
	return EnemyManager.NONE
