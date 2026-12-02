class_name EventDirector
extends RefCounted
## 事件系統（對應難度的「事件強度／頻率」滑桿）：
## - 圍攻潮（D-11，必備）：第一波在 siege.first_time，之後每 interval ± interval_jitter 秒 ÷ 事件倍率。
##   頭目或災主登場的前後 quiet_around_boss 秒內不發動（順延到登場後 quiet_around_boss 秒）。
##   發動前 warning_time 秒預告（公告 siege_warning，warning_active 期間畫面邊緣閃紅）。
##   數量 = (base_count + count_per_minute × 已進行的分鐘數) × 敵人數量倍率 × 事件倍率；
##   沿「邏輯視野往外 ring_margin」的矩形（視野的局部座標，跟著 yaw 旋轉）一整圈平均分布
##   （每個點在自己的間隔內偏移 ± slot_jitter、往外的深度也隨機），壓到障礙物、
##   在地圖外或走不到的點略過，數量補到下一圈（往外 ring_depth）。怪種是目前時段的 siege_weights。
##   事件生的怪不受平時的同時上限（75%）限制，只受 EnemyManager 的容量限制。
## - 菁英小隊：elite_squad.first_time 起每 interval ± jitter 秒 ÷ 事件倍率，在畫面外一處生
##   min_count～max_count 隻菁英（D-13：一場的菁英數 = 寶箱的機會，事件會讓它增加）。
## - 定點防守：defense.first_time 起每 interval ± jitter 秒 ÷ 事件倍率，在玩家附近
##   distance_min～max 處標出半徑 radius 的烽火圈；time_limit 秒內在圈內累計待滿 hold_time 秒就成功，
##   烽火位置掉一個寶箱。進行期間每秒在畫面外多生 spawn_rate × 敵人數量倍率 隻。
## 菁英小隊與定點防守的獎勵是寶箱，所以只在戰利品開啟時發動；兩者不同時進行，和圍攻潮相隔
## min_gap 秒以上（不然順延）。事件的亂數用 Battle 的世界亂數（菁英用戰利品亂數）。不依賴場景樹。

const KIND_SIEGE_WARNING: String = "siege_warning"
const KIND_SIEGE: String = "siege"
const KIND_ELITE_SQUAD: String = "elite_squad"
const KIND_DEFENSE_START: String = "defense_start"
const KIND_DEFENSE_SUCCESS: String = "defense_success"
const KIND_DEFENSE_FAIL: String = "defense_fail"
## 兩個事件之間至少隔幾秒（秒）。
const MIN_GAP: float = 12.0
## 圍攻潮一圈最多試幾圈（每圈往外 ring_depth）。
const MAX_RINGS: int = 4
## 定點防守選位置最多試幾次。
const DEFENSE_ATTEMPTS: int = 16

## 下一波圍攻潮的發動時間；是否正在預告。
var next_siege_at: float = INF
var warning_active: bool = false
## 累計：圍攻潮波數、圍攻潮生成的怪、菁英小隊次數、定點防守成功／失敗次數。
var sieges: int = 0
var siege_spawned: int = 0
var last_siege_count: int = 0
var last_siege_at: float = -INF
var squads: int = 0
## 菁英小隊生成的菁英總數。
var squad_elites: int = 0
var defenses_won: int = 0
var defenses_lost: int = 0
var next_squad_at: float = INF
var next_defense_at: float = INF
## 定點防守：是否進行中、圈的中心、已待的時間、截止時間。
var defense_active: bool = false
var defense_center: Vector2 = Vector2.ZERO
var defense_radius: float = 0.0
var defense_held: float = 0.0
var defense_hold_time: float = 0.0
var defense_deadline: float = 0.0

var _director: WeakRef
var _quiet: float = 0.0
var _siege: Dictionary = {}
var _squad: Dictionary = {}
var _defense: Dictionary = {}
var _defense_backlog: float = 0.0
var _last_event_at: float = -INF


## config：平衡區段 events；director：所屬的生成導演（弱參照，避免循環參照）。
func _init(config: Dictionary, director: SpawnDirector) -> void:
	_director = weakref(director)
	_quiet = float(config.get("quiet_around_boss", 0.0))
	_siege = _sub(config, "siege")
	_squad = _sub(config, "elite_squad")
	_defense = _sub(config, "defense")
	next_siege_at = float(_siege.get("first_time", INF))
	next_squad_at = float(_squad.get("first_time", INF))
	next_defense_at = float(_defense.get("first_time", INF))


## 這一波圍攻潮的數量（已乘敵人數量與事件倍率）。
func siege_count(time: float) -> int:
	var director: SpawnDirector = _director.get_ref()
	var base: float = (
		float(_siege.get("base_count", 0.0))
		+ float(_siege.get("count_per_minute", 0.0)) * time / SpawnDirector.SECONDS_PER_MINUTE
	)
	return roundi(base * director.count_scale() * director.event_scale())


## time 是否在某個頭目登場的前後 quiet 秒內；是的話回傳順延到的時間，否則回傳 time。
func postponed(time: float) -> float:
	var director: SpawnDirector = _director.get_ref()
	var result: float = time
	for boss_time: float in director.boss_times():
		if absf(result - boss_time) < _quiet:
			result = boss_time + _quiet
	return result


func step(battle: Battle, delta: float, view: ViewFrame) -> void:
	var director: SpawnDirector = _director.get_ref()
	var now: float = director.elapsed
	_step_siege(battle, director, now, view)
	if defense_active:
		_step_defense(battle, director, delta, now, view)
	if not battle.loot_enabled:
		return
	if now >= next_squad_at:
		next_squad_at = _ready_or_later(now, next_squad_at)
		if now >= next_squad_at:
			_start_squad(battle, director, view)
			next_squad_at = now + _interval(battle, _squad, director)
	if now >= next_defense_at:
		next_defense_at = _ready_or_later(now, next_defense_at)
		if now >= next_defense_at:
			if _start_defense(battle, director):
				next_defense_at = now + _interval(battle, _defense, director)
			else:
				next_defense_at = now + 1.0


## 停掉所有事件（災主戰）：預告中的圍攻潮取消、進行中的定點防守結束（不算成敗），之後不再發動。
func halt() -> void:
	warning_active = false
	defense_active = false
	next_siege_at = INF
	next_squad_at = INF
	next_defense_at = INF


## 立刻發動一波圍攻潮（不預告；情境與測試用），回傳生了幾隻。
func trigger_siege(battle: Battle, view: ViewFrame) -> int:
	var director: SpawnDirector = _director.get_ref()
	return _spawn_siege(battle, director, director.elapsed, view)


func _step_siege(battle: Battle, director: SpawnDirector, now: float, view: ViewFrame) -> void:
	var warning: float = float(_siege.get("warning_time", 0.0))
	if not warning_active and now >= next_siege_at - warning:
		var moved: float = postponed(next_siege_at)
		if moved > next_siege_at:
			next_siege_at = moved
			return
		warning_active = true
		director.announce(KIND_SIEGE_WARNING, KIND_SIEGE)
	if warning_active and now >= next_siege_at:
		warning_active = false
		_spawn_siege(battle, director, now, view)
		next_siege_at = now + _interval(battle, _siege, director)


func _spawn_siege(battle: Battle, director: SpawnDirector, now: float, view: ViewFrame) -> int:
	var wanted: int = siege_count(now)
	var weights: PackedFloat32Array = director.siege_weights(director.segment_at(now))
	var enemies: EnemyManager = battle.enemies
	var margin: float = float(_siege.get("ring_margin", 0.0))
	var depth: float = float(_siege.get("ring_depth", 0.0))
	var jitter: float = float(_siege.get("slot_jitter", 0.0))
	var spawned: int = 0
	var ring: int = 0
	while spawned < wanted and ring < MAX_RINGS and enemies.count < enemies.capacity:
		var rect: Rect2 = view.rect.grow(margin + depth * ring)
		var remaining: int = wanted - spawned
		var phase: float = battle.rng.randf()
		for k: int in remaining:
			var type_index: int = battle.rng.pick_weighted(weights)
			if type_index < 0:
				break
			var along: float = (
				(float(k) + phase + battle.rng.randf_range(-jitter, jitter)) / remaining
			)
			var point: Vector2 = view.to_world(
				_on_rect(rect, along) + _outward(rect, along) * battle.rng.randf() * depth * 0.5
			)
			var radius: float = enemies.type_radius[type_index]
			if (
				not battle.map.bounds.grow(-radius).has_point(point)
				or battle.map.overlaps_circle(point, radius)
				or not battle.spawner.is_reachable(point)
			):
				continue
			if enemies.spawn(type_index, point) == EnemyManager.NONE:
				break
			spawned += 1
		ring += 1
	sieges += 1
	siege_spawned += spawned
	last_siege_count = spawned
	last_siege_at = now
	_last_event_at = now
	director.announce(KIND_SIEGE, KIND_SIEGE)
	return spawned


func _start_squad(battle: Battle, director: SpawnDirector, view: ViewFrame) -> void:
	var amount: int = battle.loot_rng.randi_range(
		int(_squad.get("min_count", 1)), int(_squad.get("max_count", 1))
	)
	var spread: float = float(_squad.get("spread", 0.0))
	var center: Vector2 = battle.spawner.pick_position(view, battle.enemies.max_radius)
	if not center.is_finite():
		return
	var made: int = 0
	for k: int in amount:
		var spot: Vector2 = center + Vector2.RIGHT.rotated(TAU * k / amount) * spread * 0.5
		# 那個位置壓到障礙物時改生在小隊的中心（之後會被推開）。
		if (
			director.spawn_elite(battle, view, spot) != EnemyManager.NONE
			or director.spawn_elite(battle, view, center) != EnemyManager.NONE
		):
			made += 1
	squads += 1
	squad_elites += made
	_last_event_at = director.elapsed
	director.announce(KIND_ELITE_SQUAD, str(made))


func _start_defense(battle: Battle, director: SpawnDirector) -> bool:
	var radius: float = float(_defense.get("radius", 1.0))
	for attempt: int in DEFENSE_ATTEMPTS:
		var distance: float = battle.rng.randf_range(
			float(_defense.get("distance_min", 0.0)), float(_defense.get("distance_max", 0.0))
		)
		var point: Vector2 = (
			battle.motor.position + Vector2.RIGHT.rotated(battle.rng.randf() * TAU) * distance
		)
		if (
			battle.map.bounds.grow(-radius).has_point(point)
			and not battle.map.overlaps_circle(point, radius * 0.5)
			and battle.spawner.is_reachable(point)
		):
			defense_active = true
			defense_center = point
			defense_radius = radius
			defense_held = 0.0
			defense_hold_time = float(_defense.get("hold_time", 0.0))
			defense_deadline = director.elapsed + float(_defense.get("time_limit", 0.0))
			_defense_backlog = 0.0
			_last_event_at = director.elapsed
			director.announce(KIND_DEFENSE_START, KIND_DEFENSE_START)
			return true
	return false


func _step_defense(
	battle: Battle, director: SpawnDirector, delta: float, now: float, view: ViewFrame
) -> void:
	if battle.motor.position.distance_to(defense_center) <= defense_radius:
		defense_held += delta
	_defense_backlog += float(_defense.get("spawn_rate", 0.0)) * director.count_scale() * delta
	var weights: PackedFloat32Array = director.siege_weights(director.segment_at(now))
	while _defense_backlog >= 1.0:
		_defense_backlog -= 1.0
		director.spawn_from(battle, weights, view, 1)
	if defense_held >= defense_hold_time:
		defense_active = false
		defenses_won += 1
		if not battle.chests.drop_at(defense_center, battle.map):
			battle.silver_pickups.drop(defense_center, battle.chests.overflow_silver)
		director.announce(KIND_DEFENSE_SUCCESS, KIND_DEFENSE_SUCCESS)
	elif now >= defense_deadline:
		defense_active = false
		defenses_lost += 1
		director.announce(KIND_DEFENSE_FAIL, KIND_DEFENSE_FAIL)


## 事件要等到：不在頭目登場前後、沒有別的事件進行中、離上一個事件與下一波圍攻潮夠遠。
func _ready_or_later(now: float, wanted: float) -> float:
	var at: float = postponed(wanted)
	if defense_active or warning_active:
		at = maxf(at, now + 1.0)
	at = maxf(at, _last_event_at + MIN_GAP)
	if next_siege_at - at < MIN_GAP and next_siege_at > at:
		at = maxf(at, next_siege_at + MIN_GAP)
	return at


static func _interval(battle: Battle, config: Dictionary, director: SpawnDirector) -> float:
	var jitter: float = float(config.get("interval_jitter", 0.0))
	return (
		(float(config.get("interval", INF)) + battle.rng.randf_range(-jitter, jitter))
		/ director.event_scale()
	)


## 矩形周長上的點：fraction（0～1，超出時取餘數）從左上角順時針。
static func _on_rect(rect: Rect2, fraction: float) -> Vector2:
	var perimeter: float = (rect.size.x + rect.size.y) * 2.0
	var along: float = fposmod(fraction, 1.0) * perimeter
	if along < rect.size.x:
		return Vector2(rect.position.x + along, rect.position.y)
	along -= rect.size.x
	if along < rect.size.y:
		return Vector2(rect.end.x, rect.position.y + along)
	along -= rect.size.y
	if along < rect.size.x:
		return Vector2(rect.end.x - along, rect.end.y)
	along -= rect.size.x
	return Vector2(rect.position.x, rect.end.y - along)


## 周長上那一點往外的方向。
static func _outward(rect: Rect2, fraction: float) -> Vector2:
	var point: Vector2 = _on_rect(rect, fraction)
	if is_equal_approx(point.y, rect.position.y):
		return Vector2.UP
	if is_equal_approx(point.x, rect.end.x):
		return Vector2.RIGHT
	if is_equal_approx(point.y, rect.end.y):
		return Vector2.DOWN
	return Vector2.LEFT


static func _sub(config: Dictionary, key: String) -> Dictionary:
	var section: Variant = config.get(key, {})
	return section if section is Dictionary else {}
