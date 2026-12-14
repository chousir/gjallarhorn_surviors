class_name EventDirector
extends RefCounted
## 事件系統（對應難度的「事件強度／頻率」滑桿；03-formulas.md 第 19 節「事件」）：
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
## - 號角低鳴（定點防守，SX-42、M-47；ID 沿用 defense）：開局由 EventSchedule 排好這一局的時間
##   （defense.windows 每個窗一次；離任何頭目登場不到 boss_clearance 秒就平移，災主戰跳過；和其他
##   限時事件至少隔 events.global_gap 秒），位置用自己的亂數（不動世界亂數）。到時在玩家周圍 360°、
##   distance_min～max 的空地（界內留 clearance、不壓障礙物、走得到、不在軌道上）插一支號角（半徑 radius）。
##   玩家在圈內累計 start_time 秒才開始（之前不多生怪）；sink_time 秒沒開始就沉沒（不算失敗）。開始後在圈內
##   累計待滿 hold_time 秒就成功：以號角為中心 shockwave_radius 內的一般怪與菁英擊退、暈眩（頭目以上不受
##   影響），給一次免費三選一（至少一張 reward_min_quality 以上；BattleDraft.grant_free）。離圈 leave_grace
##   秒內進度凍結，之後每秒倒退 decay_per_second × hold_time；退回 0 就沉寂（算失敗）。進行期間每秒在畫面外
##   多生 spawn_rate × 敵人數量倍率 隻。到時若有號角還在場上、或火盆的菁英還活著（高張力互斥），每秒再試；
##   再試會碰到頭目登場前後或下一次號角時，這一次就放棄（不累積）。
## - 火山黑日（古代火盆，SX-42、M-47）：第一步（戰利品開啟時）用 BrazierLayout 在全圖放 brazier.count 座
##   （兩兩 ≥ min_spacing、離出生點 ≥ spawn_distance；放不下逐步放寬到 spacing_floor），用自己的亂數，不會熄滅。
##   在 light_radius 圈內累計 light_time 秒（進出不歸零）點燃，在 elite_distance_min～max 外生一隻火盆菁英
##   （HP 再 × elite_hp_multiplier）。菁英活著時其他火盆鎖住（不累計），災主登場後沒點的也鎖住。
##   菁英倒下（或生不出來）時在牠的位置必掉一樣東西：reward_gear_share 的機率是 reward_min_quality 以上的
##   永久裝備（沒有裝備掉落時改掉礦），否則一塊 reward_ore；再直升 instant_levels 級（每級照樣回血、
##   總傷成長，開升級三選一）。玩家在未點燃的火盆 dim_radius 內時天色變暗（darkness_target；災主戰中不暗）。
## - 逃竄金袋侏儒（SX-47、M-47.3）：GreedGnomes（events.gnome），時間軸和號角一起算 global_gap。
## - 熔角銘文殘碑（SX-43）：只在 Arena 打開時（arm_inscription：有登入角色、地圖在 inscription.maps、帳號紀錄
##   未滿 record_cap）每局放一塊：inscription.first_time 起，落點同火盆（pick_ahead，避開軌道）。在 radius
##   圈內累計 read_time 秒（進出不歸零）就讀完，公告 inscription_read（id 是讀完後的塊數）；寫紀錄與存檔由
##   Arena 負責。不給戰鬥獎勵、不受戰利品開關與事件間隔影響、不推遲其他事件，halt() 後（災主戰）
##   仍留在場上、照常可讀（SpawnDirector 在災主戰中只呼叫 step_inscription）。
##   位置用自己的亂數（arm_inscription 給的種子），不動世界亂數。
## 菁英小隊、號角、火盆只在戰利品開啟時發動。菁英小隊不在號角進行中發動，和圍攻潮、號角相隔 min_gap 秒以上
## （不然順延）。事件的亂數用 Battle 的世界亂數（菁英用戰利品亂數；號角的時間與位置用自己的）。不依賴場景樹。

const KIND_SIEGE_WARNING: String = "siege_warning"
const KIND_SIEGE: String = "siege"
const KIND_ELITE_SQUAD: String = "elite_squad"
const KIND_DEFENSE_START: String = "defense_start"
const KIND_DEFENSE_SUCCESS: String = "defense_success"
const KIND_DEFENSE_FAIL: String = "defense_fail"
## 號角插在地上（等玩家走進圈裡）。
const KIND_DEFENSE_APPEAR: String = "defense_appear"
const KIND_BRAZIER_APPEAR: String = "brazier_appear"
const KIND_BRAZIER_LIT: String = "brazier_lit"
const KIND_BRAZIER_CLEARED: String = "brazier_cleared"
const KIND_INSCRIPTION_APPEAR: String = "inscription_appear"
const KIND_INSCRIPTION_READ: String = "inscription_read"
## events.min_gap 沒寫時：兩個事件之間至少隔幾秒。
const DEFAULT_MIN_GAP: float = 12.0
## 圍攻潮一圈最多試幾圈（每圈往外 ring_depth）。
const MAX_RINGS: int = 4
## 定點防守、火盆、火盆的菁英選位置最多試幾次。
const DEFENSE_ATTEMPTS: int = 16
const ELITE_ATTEMPTS: int = 8
## 號角亂數的種子差（和世界亂數的種子錯開）。
const HORN_SEED_OFFSET: int = 70019
const BRAZIER_SEED_OFFSET: int = 70051
const GNOME_SEED_OFFSET: int = 70081
## 被擋住或放不下時，幾秒後再試。
const RETRY_DELAY: float = 1.0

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
## 下一支號角的時間（INF = 這一局沒有了；情境與測試設成 INF 就不出號角）。
var next_defense_at: float = INF
## 開局排好的號角時間（EventSchedule.plan）；下一支是第幾個。
var horn_times: PackedFloat32Array = []
var horn_stage: int = 0
## 號角：是否在場上（等待中或進行中）、是否已開始、圈的中心、已待的時間。
var defense_active: bool = false
var defense_started: bool = false
var defense_center: Vector2 = Vector2.ZERO
var defense_radius: float = 0.0
var defense_held: float = 0.0
var defense_hold_time: float = 0.0
## 號角開始前：在圈內累計的秒數、需要的秒數、沒人理而沉沒的時間。
var defense_arming: float = 0.0
var defense_start_time: float = 0.0
var defense_sink_at: float = 0.0
## 號角進行中連續在圈外的秒數。
var defense_outside: float = 0.0
## 號角沒人理而沉沒的次數、被擋住而放棄的次數；震波的次數與最近一次的中心（顯示用）。
var defenses_ignored: int = 0
var horns_skipped: int = 0
var shockwaves: int = 0
var last_shockwave_at: Vector2 = Vector2.ZERO
## 火盆：位置、是否已點燃、累計站了幾秒、熄滅的時間（每座一筆；熄滅的移除，點燃的留著）。
var brazier_points: PackedVector2Array = []
var brazier_lit: PackedByteArray = []
var brazier_progress: PackedFloat32Array = []
## 每座的菁英打完了沒（打完的圖示移除）。
var brazier_cleared: PackedByteArray = []
## 開局要不要放火盆（情境與測試在第一步之前設成 false 就不放；之後用 clear_braziers）。
var braziers_enabled: bool = true
## 累計：放了幾座、點燃幾座、熄滅幾座；火盆生出的菁英數。
var braziers_placed: int = 0
var braziers_lit: int = 0
var brazier_elites: int = 0
## 打完菁英、給了獎勵的座數；直升的等級合計。
var braziers_cleared: int = 0
var brazier_levels: int = 0
## 現在這隻火盆菁英的 uid 與牠的火盆（0／−1 = 沒有；同時只會有一隻，牠活著時其他火盆鎖住、不插號角）。
var brazier_elite_uid: int = 0
var brazier_elite_of: int = -1
## 災主登場後沒點的火盆鎖住。
var braziers_halted: bool = false
## 熔角銘文殘碑：是否要放（arm_inscription）、是否在場上、位置、已讀的秒數、讀完了沒有、
## 開局時帳號已有的塊數、下一次嘗試放置的時間。
var inscription_armed: bool = false
var inscription_active: bool = false
var inscription_point: Vector2 = Vector2.INF
var inscription_progress: float = 0.0
var inscription_read: bool = false
var inscriptions_before: int = 0
var next_inscription_at: float = INF

## 逃竄金袋侏儒。
var gnomes: GreedGnomes

var _director: WeakRef
var _quiet: float = 0.0
var _siege: Dictionary = {}
var _squad: Dictionary = {}
var _defense: Dictionary = {}
var _brazier: Dictionary = {}
var _inscription: Dictionary = {}
var _inscription_rng: Rng
var _horn_rng: Rng
var _brazier_rng: Rng
var _braziers_done_placing: bool = false
## 火盆菁英最後的位置（倒下那一步已經被移除時用）。
var _brazier_elite_at: Vector2 = Vector2.INF
var _defense_backlog: float = 0.0
var _last_event_at: float = -INF
var _min_gap: float = DEFAULT_MIN_GAP
## 號角的安全時段（EventSchedule.safe_segments；被擋住後再試時用）與全域冷卻。
var _horn_segments: Array[Vector2] = []
var _global_gap: float = 0.0


## config：平衡區段 events；director：所屬的生成導演（弱參照，避免循環參照；頭目表要先讀好）；
## seed_value：世界亂數的種子（號角的時間軸與位置用它衍生的亂數）。
func _init(config: Dictionary, director: SpawnDirector, seed_value: int = 0) -> void:
	_director = weakref(director)
	_quiet = float(config.get("quiet_around_boss", 0.0))
	_siege = _sub(config, "siege")
	_squad = _sub(config, "elite_squad")
	_defense = _sub(config, "defense")
	_brazier = _sub(config, "brazier")
	_inscription = _sub(config, "inscription")
	_min_gap = float(config.get("min_gap", DEFAULT_MIN_GAP))
	_global_gap = float(config.get("global_gap", 0.0))
	next_siege_at = float(_siege.get("first_time", INF))
	next_squad_at = float(_squad.get("first_time", INF))
	_horn_rng = Rng.new(seed_value + HORN_SEED_OFFSET)
	_brazier_rng = Rng.new(seed_value + BRAZIER_SEED_OFFSET)
	_horn_segments = EventSchedule.safe_segments(
		director.boss_times(), director.calamity_time(), float(_defense.get("boss_clearance", 0.0))
	)
	horn_times = EventSchedule.plan(
		EventSchedule.read_windows(_defense.get("windows", [])),
		_horn_segments,
		PackedFloat32Array(),
		_global_gap,
		_horn_rng,
		director.calamity_time()
	)
	next_defense_at = horn_times[0] if not horn_times.is_empty() else INF
	gnomes = GreedGnomes.new(
		_sub(config, "gnome"), director, horn_times, _global_gap, seed_value + GNOME_SEED_OFFSET
	)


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
	if not _braziers_done_placing and battle.loot_enabled:
		place_braziers(battle)
	if brazier_elite_uid != 0:
		_check_brazier_elite(battle)
	if not brazier_points.is_empty():
		_step_braziers(battle, director, delta, view)
	if inscription_armed:
		step_inscription(battle, delta)
	if not battle.loot_enabled:
		return
	if now >= next_squad_at:
		next_squad_at = _ready_or_later(now, next_squad_at)
		if now >= next_squad_at:
			_start_squad(battle, director, view)
			next_squad_at = now + _interval(battle, _squad, director)
	if now >= next_defense_at:
		if defense_active or _brazier_elite_alive(battle):
			_retry_horn(now)
		elif _start_defense(battle, director):
			_next_horn()
		else:
			_retry_horn(now)
	gnomes.step(battle, director, delta)


## 災主戰中：殘碑照常，火盆菁英倒下照樣給獎勵（沒點的火盆鎖住），金袋侏儒消失。SpawnDirector 在災主戰中呼叫。
func step_halted(battle: Battle, delta: float) -> void:
	gnomes.halt(battle)
	if inscription_armed:
		step_inscription(battle, delta)
	if brazier_elite_uid != 0:
		_check_brazier_elite(battle)


## 停掉所有事件（災主戰）：預告中的圍攻潮取消、號角收起（不算成敗）、沒點的火盆鎖住，之後不再發動。
func halt() -> void:
	warning_active = false
	defense_active = false
	defense_started = false
	next_siege_at = INF
	next_squad_at = INF
	next_defense_at = INF
	braziers_halted = true


## 拿掉全部火盆、之後不再放（情境與測試用；現在的火盆菁英照樣是一般菁英）。
func clear_braziers() -> void:
	brazier_points.clear()
	brazier_lit.clear()
	brazier_progress.clear()
	brazier_cleared.clear()
	brazier_elite_uid = 0
	brazier_elite_of = -1
	braziers_enabled = false
	_braziers_done_placing = true


## 這一局不出金袋侏儒（測試、情境、頭目對戰清場用）。
func clear_gnomes() -> void:
	gnomes.disable()


## 沒點的火盆現在是否鎖住（有火盆菁英活著、或災主戰）。
func braziers_locked() -> bool:
	return braziers_halted or brazier_elite_uid != 0


## 火盆的圖示要不要畫（沒點的，或點了但菁英還沒打完的）。
func brazier_marked(k: int) -> bool:
	return brazier_cleared[k] == 0


## 這一局要放一塊殘碑（Arena 判斷過 wants_inscription 才呼叫）。recorded：帳號已有的塊數；seed_value：放置用的亂數種子。
## 資料沒有 inscription 時不做事。
func arm_inscription(recorded: int, seed_value: int) -> void:
	if _inscription.is_empty():
		return
	inscription_armed = true
	inscriptions_before = recorded
	_inscription_rng = Rng.new(seed_value)
	next_inscription_at = float(_inscription.get("first_time", 0.0))


## 這張地圖、帳號已有 recorded 塊時，這一局要不要放殘碑（events 是平衡區段 events）。
static func wants_inscription(events: Dictionary, map_id: String, recorded: int) -> bool:
	var config: Dictionary = _sub(events, "inscription")
	if config.is_empty():
		return false
	var maps: Variant = config.get("maps", [])
	return (
		maps is Array
		and (maps as Array).has(map_id)
		and recorded < int(config.get("record_cap", 0))
	)


## 殘碑的設定（顯示用：圈半徑、讀完要幾秒、上限）。
func inscription_config() -> Dictionary:
	return _inscription


## 天色該暗多少（0～1）：玩家在未點燃的火盆 dim_radius 內時 1，否則 0。Arena 依此漸變光照。
func darkness_target(player: Vector2) -> float:
	if braziers_halted:
		return 0.0
	var radius: float = float(_brazier.get("dim_radius", 0.0))
	for k: int in brazier_points.size():
		if brazier_lit[k] == 0 and brazier_points[k].distance_to(player) <= radius:
			return 1.0
	return 0.0


## 火盆的設定（顯示用：點燃圈半徑、漸暗的幅度與時間、玩家的燈）。
func brazier_config() -> Dictionary:
	return _brazier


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


## 插一支號角（等玩家走進圈）；找不到位置時回傳 false。
func _start_defense(battle: Battle, director: SpawnDirector) -> bool:
	var point: Vector2 = pick_ahead(
		battle,
		PI,
		float(_defense.get("distance_min", 0.0)),
		float(_defense.get("distance_max", 0.0)),
		float(_defense.get("clearance", 1.0)),
		_horn_rng
	)
	if not point.is_finite():
		return false
	defense_active = true
	defense_started = false
	defense_center = point
	defense_radius = float(_defense.get("radius", 1.0))
	defense_held = 0.0
	defense_arming = 0.0
	defense_outside = 0.0
	defense_hold_time = float(_defense.get("hold_time", 0.0))
	defense_start_time = float(_defense.get("start_time", 0.0))
	defense_sink_at = director.elapsed + float(_defense.get("sink_time", 0.0))
	_last_event_at = director.elapsed
	director.announce(KIND_DEFENSE_APPEAR, KIND_DEFENSE_APPEAR)
	return true


## 這一次的號角出來了：換下一個排好的時間。
func _next_horn() -> void:
	horn_stage += 1
	next_defense_at = horn_times[horn_stage] if horn_stage < horn_times.size() else INF


## 這一次被擋住或放不下：RETRY_DELAY 秒後的下一個安全時間再試；會碰到下一次號角（差不到 global_gap）
## 或沒有安全時間了，這一次就放棄。
func _retry_horn(now: float) -> void:
	var later: float = EventSchedule.next_free(
		now + RETRY_DELAY, _horn_segments, PackedFloat32Array(), 0.0
	)
	var next_planned: float = (
		horn_times[horn_stage + 1] if horn_stage + 1 < horn_times.size() else INF
	)
	if is_finite(later) and later <= next_planned - _global_gap:
		next_defense_at = later
		return
	horns_skipped += 1
	_next_horn()


## 現在的火盆菁英還活著。
func _brazier_elite_alive(battle: Battle) -> bool:
	if brazier_elite_uid <= 0:
		return false
	var index: int = battle.enemies.index_of_uid(brazier_elite_uid)
	return index != EnemyManager.NONE and battle.enemies.hp[index] > 0.0


func _begin_defense(director: SpawnDirector) -> void:
	defense_started = true
	_defense_backlog = 0.0
	_last_event_at = director.elapsed
	director.announce(KIND_DEFENSE_START, KIND_DEFENSE_START)


func _step_defense(
	battle: Battle, director: SpawnDirector, delta: float, now: float, view: ViewFrame
) -> void:
	var inside: bool = battle.motor.position.distance_to(defense_center) <= defense_radius
	if not defense_started:
		if inside:
			defense_arming += delta
		if defense_arming >= defense_start_time:
			_begin_defense(director)
		elif now >= defense_sink_at:
			defense_active = false
			defenses_ignored += 1
		return
	if inside:
		defense_held += delta
		defense_outside = 0.0
	else:
		defense_outside += delta
		var grace: float = float(_defense.get("leave_grace", 0.0))
		var decaying: float = minf(delta, defense_outside - grace)
		if decaying > 0.0:
			defense_held = maxf(
				0.0,
				(
					defense_held
					- (float(_defense.get("decay_per_second", 0.0)) * defense_hold_time * decaying)
				)
			)
	_defense_backlog += float(_defense.get("spawn_rate", 0.0)) * director.count_scale() * delta
	var weights: PackedFloat32Array = director.siege_weights(director.segment_at(now))
	while _defense_backlog >= 1.0:
		_defense_backlog -= 1.0
		director.spawn_from(battle, weights, view, 1)
	if defense_held >= defense_hold_time:
		defense_active = false
		defense_started = false
		defenses_won += 1
		_shockwave(battle)
		BattleDraft.grant_free(battle, int(_defense.get("reward_min_quality", 0)))
		director.announce(KIND_DEFENSE_SUCCESS, KIND_DEFENSE_SUCCESS)
	elif defense_held <= 0.0 and defense_outside > float(_defense.get("leave_grace", 0.0)):
		defense_active = false
		defense_started = false
		defenses_lost += 1
		director.announce(KIND_DEFENSE_FAIL, KIND_DEFENSE_FAIL)


## 號角的震波：shockwave_radius 內（碰到身體就算）的一般怪與菁英往外擊退、暈眩；頭目以上不受影響。
func _shockwave(battle: Battle) -> void:
	var radius: float = float(_defense.get("shockwave_radius", 0.0))
	if radius <= 0.0:
		return
	var distance: float = float(_defense.get("shockwave_knockback", 0.0))
	var stun: float = float(_defense.get("shockwave_stun", 0.0))
	var enemies: EnemyManager = battle.enemies
	for i: int in enemies.count:
		var type_index: int = enemies.types[i]
		if enemies.type_rank[type_index] >= EnemyManager.RANK_MINIBOSS or enemies.hp[i] <= 0.0:
			continue
		var away: Vector2 = enemies.positions[i] - defense_center
		if away.length() > radius + enemies.radii[i]:
			continue
		if away.length_squared() < 1e-6:
			away = Vector2.RIGHT
		enemies.statuses.apply_stun(i, type_index, stun)
		enemies.statuses.apply_knockback(i, type_index, away, distance)
	shockwaves += 1
	last_shockwave_at = defense_center


## 開局放火盆（見檔頭；第一步呼叫，之後不再放）。落點規則在 BrazierLayout.spot_ok（閘門共用）。
func place_braziers(battle: Battle) -> void:
	_braziers_done_placing = true
	if not braziers_enabled or _brazier.is_empty():
		return
	var points: PackedVector2Array = BrazierLayout.layout(battle.map, _brazier, _brazier_rng)
	for point: Vector2 in points:
		brazier_points.append(point)
		brazier_lit.append(0)
		brazier_progress.append(0.0)
		brazier_cleared.append(0)
	braziers_placed = points.size()
	if not points.is_empty():
		var director: SpawnDirector = _director.get_ref()
		director.announce(KIND_BRAZIER_APPEAR, str(points.size()))


func _step_braziers(battle: Battle, director: SpawnDirector, delta: float, view: ViewFrame) -> void:
	if braziers_locked():
		return
	var radius: float = float(_brazier.get("light_radius", 0.0))
	var needed: float = float(_brazier.get("light_time", 0.0))
	for k: int in brazier_points.size():
		if brazier_lit[k] != 0:
			continue
		if battle.motor.position.distance_to(brazier_points[k]) <= radius:
			brazier_progress[k] += delta
		if brazier_progress[k] >= needed:
			brazier_lit[k] = 1
			braziers_lit += 1
			brazier_elite_of = k
			director.announce(KIND_BRAZIER_LIT, KIND_BRAZIER_LIT)
			if not _brazier_elite(battle, director, view, brazier_points[k]):
				_brazier_reward(battle, brazier_points[k])
			return


## 火盆菁英倒下了沒有：死掉的怪要到下一步的 EnemyManager.step 才移除，而這裡在它之前，
## 所以 HP 歸零的那隻還在陣列裡（倒下 → 給獎勵）。整批清掉（災主勝利清場）時不在陣列裡：不給，只放掉牠。
func _check_brazier_elite(battle: Battle) -> void:
	var enemies: EnemyManager = battle.enemies
	for index: int in enemies.count:
		if enemies.uids[index] != brazier_elite_uid:
			continue
		_brazier_elite_at = enemies.positions[index]
		if enemies.hp[index] <= 0.0:
			_brazier_reward(battle, _brazier_elite_at)
		return
	brazier_elite_uid = 0
	brazier_elite_of = -1


## 火盆菁英的獎勵（見檔頭），at：掉落的位置。
func _brazier_reward(battle: Battle, at: Vector2) -> void:
	if brazier_elite_of >= 0 and brazier_elite_of < brazier_cleared.size():
		brazier_cleared[brazier_elite_of] = 1
	brazier_elite_uid = 0
	brazier_elite_of = -1
	braziers_cleared += 1
	var drop: Dictionary = {}
	var gear_share: float = float(_brazier.get("reward_gear_share", 0.0))
	if battle.gear_drops != null and battle.gear_rng.chance(gear_share):
		var item: Dictionary = battle.gear_drops.roll_item(
			int(_brazier.get("reward_min_quality", 0)), false, battle.stats.bonus(StatIds.DISCOVERY)
		)
		if not item.is_empty():
			drop = {GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item}
	var ore: String = str(_brazier.get("reward_ore", ""))
	if drop.is_empty() and not ore.is_empty():
		drop = GearDrops.ore_drop(ore)
	if not drop.is_empty():
		battle.drop_field.drop(at, drop, battle.map, battle.gear_rng)
	var levels: int = battle.run.grant_instant_levels(int(_brazier.get("instant_levels", 0)))
	brazier_levels += levels
	if battle.draft_enabled:
		battle.pending_levels += levels
	var director: SpawnDirector = _director.get_ref()
	director.announce(KIND_BRAZIER_CLEARED, str(levels))


## 點燃後的菁英：在火盆外 elite_distance_min～max 的環上找空地（找不到就生在畫面外），HP × elite_hp_multiplier。
## 生不出來時回傳 false。
func _brazier_elite(
	battle: Battle, director: SpawnDirector, view: ViewFrame, center: Vector2
) -> bool:
	var enemies: EnemyManager = battle.enemies
	var index: int = EnemyManager.NONE
	for attempt: int in ELITE_ATTEMPTS:
		var distance: float = battle.rng.randf_range(
			float(_brazier.get("elite_distance_min", 0.0)),
			float(_brazier.get("elite_distance_max", 0.0))
		)
		var point: Vector2 = center + Vector2.RIGHT.rotated(battle.rng.randf() * TAU) * distance
		if (
			not battle.map.bounds.grow(-enemies.max_radius).has_point(point)
			or not battle.spawner.is_reachable(point)
		):
			continue
		index = director.spawn_elite(battle, view, point)
		if index != EnemyManager.NONE:
			break
	if index == EnemyManager.NONE:
		index = director.spawn_elite(battle, view, Vector2.INF)
	if index == EnemyManager.NONE:
		return false
	var multiplier: float = float(_brazier.get("elite_hp_multiplier", 1.0))
	enemies.hp[index] *= multiplier
	enemies.hp_scales[index] *= multiplier
	brazier_elites += 1
	brazier_elite_uid = enemies.uids[index]
	_brazier_elite_at = enemies.positions[index]
	return true


## 殘碑的放置與解讀（災主戰中其他事件停了，殘碑照常；SpawnDirector 另外呼叫）。
func step_inscription(battle: Battle, delta: float) -> void:
	if inscription_read:
		return
	var director: SpawnDirector = _director.get_ref()
	var now: float = director.elapsed
	if not inscription_active:
		if now < next_inscription_at:
			return
		var point: Vector2 = pick_ahead(
			battle,
			deg_to_rad(float(_inscription.get("fan_deg", 360.0))) * 0.5,
			float(_inscription.get("distance_min", 0.0)),
			float(_inscription.get("distance_max", 0.0)),
			float(_inscription.get("clearance", 1.0)),
			_inscription_rng
		)
		if not point.is_finite():
			next_inscription_at = now + 1.0
			return
		inscription_active = true
		inscription_point = point
		director.announce(KIND_INSCRIPTION_APPEAR, KIND_INSCRIPTION_APPEAR)
		return
	if (
		battle.motor.position.distance_to(inscription_point)
		<= float(_inscription.get("radius", 0.0))
	):
		inscription_progress += delta
	if inscription_progress >= float(_inscription.get("read_time", 0.0)):
		inscription_active = false
		inscription_read = true
		var total: int = mini(inscriptions_before + 1, int(_inscription.get("record_cap", 0)))
		director.announce(KIND_INSCRIPTION_READ, str(total))


## 玩家移動方向（facing）前方、半角 half_angle 的扇形裡，距離 distance_min～max 的空地：在地圖內留 clearance、
## 不壓障礙物、走得到，也不在礦車軌道上。找不到時回傳 Vector2.INF。rng 沒給時用世界亂數。
static func pick_ahead(
	battle: Battle,
	half_angle: float,
	distance_min: float,
	distance_max: float,
	clearance: float,
	rng: Rng = null
) -> Vector2:
	var random: Rng = rng if rng != null else battle.rng
	var facing: Vector2 = battle.motor.facing
	if facing.length_squared() < 1e-6:
		facing = Vector2.DOWN
	var heading: float = facing.angle()
	for attempt: int in DEFENSE_ATTEMPTS:
		var angle: float = heading + random.randf_range(-half_angle, half_angle)
		var distance: float = random.randf_range(distance_min, distance_max)
		var point: Vector2 = battle.motor.position + Vector2.RIGHT.rotated(angle) * distance
		if (
			battle.map.bounds.grow(-clearance).has_point(point)
			and not battle.map.overlaps_circle(point, clearance)
			and battle.spawner.is_reachable(point)
			and not _on_rails(battle, point, clearance)
		):
			return point
	return Vector2.INF


static func _on_rails(battle: Battle, point: Vector2, clearance: float) -> bool:
	if battle.map_hazards == null or battle.map_hazards.carts == null:
		return false
	return BrazierLayout.on_rails(battle.map_hazards.carts.network, point, clearance)


## 菁英小隊要等到：不在頭目登場前後、沒有別的事件進行中（號角或圍攻潮預告）、離上一個事件與下一波
## 圍攻潮夠遠（min_gap）。等待中的號角不擋。
func _ready_or_later(now: float, wanted: float) -> float:
	var at: float = postponed(wanted)
	if defense_started or warning_active:
		at = maxf(at, now + 1.0)
	at = maxf(at, _last_event_at + _min_gap)
	if next_siege_at - at < _min_gap and next_siege_at > at:
		at = maxf(at, next_siege_at + _min_gap)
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
