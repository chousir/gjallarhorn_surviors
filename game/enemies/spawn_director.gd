class_name SpawnDirector
extends RefCounted
## 生成導演（03-formulas.md 第 19 節）：依地圖的波次表決定一局什麼時候生什麼怪。
## 取代 EnemySpawner 的定時生成（EnemySpawner 仍負責生成位置、「走得到」的檢查與回收）。
##
## - 生成率（隻／秒）：波次表 rate 的折線（秒 → 隻／秒）× 敵人數量倍率；緩和期（前 grace_time 秒）
##   再 × grace_rate_multiplier，怪物移速 × grace_speed_multiplier（S1.4-11）。
## - 怪種：波次表 segments 依時間分段，每段有各種一般怪的權重；成群的怪（group_size）一次生一群。
## - 同時上限：平時的生成只用到 base_max_alive × 敵人數量倍率 × normal_share（75%），其餘留給事件
##   （事件可以生到 EnemyManager 的容量為止）。
## - HP 與傷害隨時間成長：波次表 hp_scale、damage_scale 的折線（生成當下定下；頭目、災主不受影響）。
## - 菁英（D-13）：第一批在 first_elite 秒，之後每 elite_interval ± elite_jitter 秒（依時段）÷ 事件倍率；
##   一批 elite_count 隻（依時段，沒寫 = 1），種類依當時的權重抽。只在戰利品開啟（Battle.loot_enabled）時才出。
## - 災主戰（CalamityPhase）：災主登場後不清場、同時上限、多為菁英、事件停止。
## - 頭目與災主（SV-12）：地圖的 bosses（ID、登場秒數、calamity），生在畫面外更遠的地方
##   （boss_extra_margin），由 BossController 驅動；擊殺災主 = 通關（RunState.cleared）。
## - 事件（圍攻潮、菁英小隊、號角低鳴、古代火盆）在 EventDirector。
## 亂數都用 Battle 的世界亂數（菁英用戰利品亂數，和 EnemySpawner 的暫用菁英相同）。不依賴場景樹。

const SECONDS_PER_MINUTE: float = 60.0
## announcements 的種類（HUD 依此顯示橫幅）。
## 怪物移速的上限曲線在平衡區段 curves 的這個鍵（SX-50）。
const ENEMY_SPEED_CURVE: String = "enemy_speed"
const ANNOUNCE_BOSS: String = "boss"
const ANNOUNCE_CALAMITY: String = "calamity"

## 已進行的時間（秒；選卡與寶箱期間不前進）。
var elapsed: float = 0.0
## false = 不生成任何東西（一般怪、菁英、頭目、事件都停；回收與頭目的行為照常）。情境與除錯用。
var spawning_enabled: bool = true
var difficulty: DifficultySettings
## 事件（圍攻潮、菁英小隊、號角低鳴、古代火盆）。
var events: EventDirector
## 場上的頭目與災主。
var bosses: Array[BossController] = []
## 這一步的公告（{"kind": 種類, "id": 怪物或事件 ID}）；每步開頭清空。
var announcements: Array[Dictionary] = []
## 這一局所有的公告（HUD 依自己讀到的位置往後讀，所以兩步之間加的公告也看得到）。
var history: Array[Dictionary] = []
## 累計：一般生成、菁英、頭目登場數。
var spawned_total: int = 0
var elites_spawned: int = 0
var bosses_spawned: int = 0
var next_elite_at: float = INF
## 範圍攻擊與投射物的傷害倍率（難度的敵人傷害）。
var damage_scale: float = 1.0
var calamity: CalamityPhase

## 波次表：生成率與 HP 倍率的折線（x = 秒）。
var _rate_points: PackedVector2Array = []
var _hp_points: PackedVector2Array = []
var _damage_points: PackedVector2Array = []
## 時段：開始秒數、各種類的生成權重、菁英間隔、圍攻潮的權重。
var _segment_starts: PackedFloat32Array = []
var _segment_weights: Array[PackedFloat32Array] = []
var _segment_siege: Array[PackedFloat32Array] = []
var _segment_elite: PackedFloat32Array = []
var _segment_elite_count: PackedInt32Array = []
var _elite_jitter: float = 0.0
## 每種怪一次生幾隻（group_size，沒寫 = 1）與成群的散布半徑。
var _group_sizes: PackedInt32Array = []
var _group_spread: PackedFloat32Array = []
## 頭目表：種類索引、登場秒數、是否災主、是否已登場。
var _boss_types: PackedInt32Array = []
var _boss_times: PackedFloat32Array = []
var _boss_calamity: Array[bool] = []
var _boss_spawned: Array[bool] = []
var _boss_data: Array[Dictionary] = []
var _grace_time: float = 0.0
var _grace_rate: float = 1.0
var _grace_speed: float = 1.0
var _normal_cap: int = 0
var _boss_margin: float = 0.0
var _count_scale: float = 1.0
var _event_scale: float = 1.0
var _backlog: float = 0.0


## battle：要接手生成的戰鬥（建立後 Battle.director 指向本物件）；map_data：data/world/maps/<ID>.json；
## balance：平衡區段；settings：難度（null = 預設難度）。
## 建立時就把難度的 HP、傷害、移速倍率套到怪物種類上，並關掉 EnemySpawner 的定時生成。
func _init(
	battle: Battle, map_data: Dictionary, balance: Dictionary, settings: DifficultySettings = null
) -> void:
	difficulty = (
		settings if settings != null else DifficultySettings.new(_section(balance, "difficulty"))
	)
	var config: Dictionary = _section(balance, "director")
	var enemies: EnemyManager = battle.enemies
	enemies.scale_types(
		difficulty.multiplier(DifficultySettings.ENEMY_HP),
		difficulty.multiplier(DifficultySettings.ENEMY_DAMAGE),
		difficulty.multiplier(DifficultySettings.ENEMY_SPEED),
		_section(balance, "curves").get(ENEMY_SPEED_CURVE, {})
	)
	damage_scale = difficulty.multiplier(DifficultySettings.ENEMY_DAMAGE)
	enemies.abilities.damage_scale = damage_scale
	_count_scale = difficulty.multiplier(DifficultySettings.ENEMY_COUNT)
	_event_scale = difficulty.multiplier(DifficultySettings.EVENTS)
	_grace_time = float(config.get("grace_time", 0.0))
	_grace_rate = float(config.get("grace_rate_multiplier", 1.0))
	_grace_speed = float(config.get("grace_speed_multiplier", 1.0))
	_boss_margin = float(config.get("boss_extra_margin", 0.0))
	_normal_cap = floori(
		(
			float(config.get("base_max_alive", 0))
			* _count_scale
			* float(config.get("normal_share", 1.0))
		)
	)
	calamity = CalamityPhase.new(_section(config, "calamity"))
	_read_waves(battle, map_data.get("waves", {}))
	_read_bosses(battle, map_data.get("bosses", []))
	battle.spawner.auto_spawn = false
	events = EventDirector.new(_section(balance, "events"), self, battle.rng.seed)


## 目前的生成率（隻／秒，已乘敵人數量倍率與緩和期倍率）。
func current_rate() -> float:
	var rate: float = _polyline(_rate_points, elapsed) * _count_scale
	return rate * _grace_rate if in_grace() else rate


func in_grace() -> bool:
	return elapsed < _grace_time


## 平時生成的同時上限（基礎上限 × 敵人數量倍率 × 75%）。
func normal_cap() -> int:
	return _normal_cap


## 事件的數量與頻率倍率（難度的事件滑桿）。
func event_scale() -> float:
	return _event_scale


## 敵人數量倍率。
func count_scale() -> float:
	return _count_scale


## 目前時段的索引。
func segment_at(time: float) -> int:
	var found: int = 0
	for k: int in _segment_starts.size():
		if time >= _segment_starts[k]:
			found = k
	return found


## 某時段的圍攻潮怪種權重（索引 = 種類索引）。
func siege_weights(segment: int) -> PackedFloat32Array:
	return _segment_siege[segment] if segment < _segment_siege.size() else PackedFloat32Array()


## 各頭目的登場秒數（事件避開頭目登場前後用）。
func boss_times() -> PackedFloat32Array:
	return _boss_times


## 第一隻災主的登場秒數（沒有災主時 INF；事件的時間軸到這裡為止）。
func calamity_time() -> float:
	var result: float = INF
	for k: int in _boss_times.size():
		if _boss_calamity[k]:
			result = minf(result, _boss_times[k])
	return result


## 前進一步（取代 EnemySpawner.step 的生成；回收仍由 EnemySpawner 做）。
func step(battle: Battle, delta: float, view: ViewFrame) -> void:
	announcements.clear()
	if delta <= 0.0:
		return
	elapsed += delta
	var enemies: EnemyManager = battle.enemies
	enemies.speed_scale = _grace_speed if in_grace() else 1.0
	enemies.hp_scale = _polyline(_hp_points, elapsed)
	enemies.damage_scale = _polyline(_damage_points, elapsed)
	battle.spawner.step(delta, view)
	if not spawning_enabled:
		return
	_spawn_normal(battle, delta, view)
	if battle.loot_enabled and not calamity.active and elapsed >= next_elite_at:
		var made: int = 0
		for k: int in _segment_elite_count[segment_at(elapsed)]:
			if spawn_elite(battle, view, Vector2.INF) != EnemyManager.NONE:
				made += 1
		if made > 0:
			var interval: float = _segment_elite[segment_at(elapsed)]
			next_elite_at = (
				elapsed
				+ (
					(interval + battle.loot_rng.randf_range(-_elite_jitter, _elite_jitter))
					/ _event_scale
				)
			)
	for k: int in _boss_times.size():
		if not _boss_spawned[k] and elapsed >= _boss_times[k]:
			if spawn_boss(battle, k, view) != EnemyManager.NONE:
				_boss_spawned[k] = true
	if not calamity.active:
		events.step(battle, delta, view)
	elif events.inscription_armed:
		events.step_inscription(battle, delta)


## 頭目與災主的行為（在 EnemyManager.step 之後）。災主死亡 = 通關（有拾取時間時先清場倒數，VictoryLap）。
func step_bosses(battle: Battle, delta: float) -> void:
	var alive: Array[BossController] = []
	for boss: BossController in bosses:
		if boss.step(battle, delta):
			alive.append(boss)
		elif boss.calamity:
			battle.victory.request()
	bosses = alive


## 讓第 k 個頭目立刻登場（計時到了、情境與除錯用），回傳索引；放不下時回傳 NONE（下一步再試）。
func spawn_boss(battle: Battle, k: int, view: ViewFrame) -> int:
	var enemies: EnemyManager = battle.enemies
	var type_index: int = _boss_types[k]
	if type_index < 0:
		return EnemyManager.NONE
	var point: Vector2 = battle.spawner.pick_position(
		view.grown(_boss_margin), enemies.type_radius[type_index]
	)
	if not point.is_finite():
		return EnemyManager.NONE
	var index: int = _spawn_unscaled(enemies, type_index, point)
	if index == EnemyManager.NONE:
		return index
	var boss: BossController = _attach_boss(enemies, index, _boss_data[k], _boss_calamity[k])
	if _boss_calamity[k] and calamity.enabled():
		calamity.begin(boss)
		events.halt()
	return index


## 在 at 直接放一隻頭目或災主（不看登場時間；情境與測試用），回傳它的控制器；失敗時回傳 null。
func place_boss(battle: Battle, monster_id: String, at: Vector2) -> BossController:
	var enemies: EnemyManager = battle.enemies
	var type_index: int = enemies.type_index_of(monster_id)
	if type_index < 0:
		return null
	var index: int = _spawn_unscaled(enemies, type_index, at)
	if index == EnemyManager.NONE:
		return null
	var data: Dictionary = battle.roster[type_index]
	return _attach_boss(enemies, index, data, str(data.get("rank", "")) == "boss")


## 頭目與災主不吃隨時間成長的 HP 與傷害倍率。
static func _spawn_unscaled(enemies: EnemyManager, type_index: int, at: Vector2) -> int:
	var saved_hp: float = enemies.hp_scale
	var saved_damage: float = enemies.damage_scale
	enemies.hp_scale = 1.0
	enemies.damage_scale = 1.0
	var index: int = enemies.spawn(type_index, at)
	enemies.hp_scale = saved_hp
	enemies.damage_scale = saved_damage
	return index


func _attach_boss(
	enemies: EnemyManager, index: int, data: Dictionary, calamity: bool
) -> BossController:
	var boss: BossController = BossController.new(enemies, index, data, calamity)
	boss.damage_scale = damage_scale
	bosses.append(boss)
	bosses_spawned += 1
	announce(ANNOUNCE_CALAMITY if calamity else ANNOUNCE_BOSS, boss.monster_id)
	return boss


## 發一則公告（HUD 顯示橫幅）。
## text：顯示用的翻譯鍵（可省略，HUD 用這個種類的預設文字）。
func announce(kind: String, id: String, text: String = "") -> void:
	var entry: Dictionary = {"kind": kind, "id": id}
	if not text.is_empty():
		entry["text"] = text
	announcements.append(entry)
	history.append(entry)


## 生一隻菁英，回傳索引。near 有限時生在它附近（菁英小隊），否則生在畫面外的環帶上。
## 種類依目前時段的權重抽；抽不到位置或已達容量時回傳 NONE。
func spawn_elite(battle: Battle, view: ViewFrame, near: Vector2) -> int:
	var enemies: EnemyManager = battle.enemies
	var weights: PackedFloat32Array = _segment_weights[segment_at(elapsed)].duplicate()
	for type_index: int in weights.size():
		if enemies.type_elite[type_index] == EnemyManager.NONE:
			weights[type_index] = 0.0
	var base: int = battle.loot_rng.pick_weighted(weights)
	if base < 0:
		return EnemyManager.NONE
	var type_index: int = enemies.type_elite[base]
	var point: Vector2 = near
	if not near.is_finite():
		point = battle.spawner.pick_position(view, enemies.type_radius[type_index])
	elif battle.map.overlaps_circle(near, enemies.type_radius[type_index]):
		point = Vector2.INF
	if not point.is_finite():
		return EnemyManager.NONE
	var index: int = enemies.spawn(type_index, point)
	if index != EnemyManager.NONE:
		elites_spawned += 1
	return index


## 依權重抽一種怪，在畫面外生一隻（成群的怪生一群，散在 group_spread 內）。回傳生了幾隻。
## limit：最多生幾隻（含成群）。
func spawn_from(battle: Battle, weights: PackedFloat32Array, view: ViewFrame, limit: int) -> int:
	var type_index: int = battle.rng.pick_weighted(weights)
	if type_index < 0 or limit <= 0:
		return 0
	var radius: float = battle.enemies.type_radius[type_index]
	var point: Vector2 = battle.spawner.pick_position(view, radius)
	if not point.is_finite():
		return 0
	return spawn_group(battle, type_index, point, limit)


## 在 point 生一隻 type_index（成群的怪生一群，最多 limit 隻），回傳生了幾隻。
func spawn_group(battle: Battle, type_index: int, point: Vector2, limit: int) -> int:
	var enemies: EnemyManager = battle.enemies
	var size: int = mini(_group_sizes[type_index], limit)
	var spawned: int = 0
	for k: int in size:
		var spot: Vector2 = point
		if k > 0:
			spot += (
				Vector2.RIGHT.rotated(battle.rng.randf() * TAU)
				* (_group_spread[type_index] * sqrt(battle.rng.randf()))
			)
			if battle.map.overlaps_circle(spot, enemies.type_radius[type_index]):
				continue
		if enemies.spawn(type_index, spot) == EnemyManager.NONE:
			break
		spawned += 1
	spawned_total += spawned
	return spawned


func _spawn_normal(battle: Battle, delta: float, view: ViewFrame) -> void:
	var enemies: EnemyManager = battle.enemies
	var room: int = calamity.room(enemies) if calamity.active else _normal_cap - enemies.count
	if room <= 0:
		_backlog = 0.0
		return
	_backlog += current_rate() * delta
	var weights: PackedFloat32Array = _segment_weights[segment_at(elapsed)]
	var elites: bool = calamity.active and battle.loot_enabled
	while _backlog >= 1.0 and room > 0:
		var made: int = 0
		if elites and battle.loot_rng.chance(calamity.elite_share):
			made = 1 if spawn_elite(battle, view, Vector2.INF) != EnemyManager.NONE else 0
		else:
			# 災主戰一次只生一隻（成群的怪也是），菁英的比例才是「隻數」的比例。
			made = spawn_from(battle, weights, view, 1 if calamity.active else room)
		# 成群的一次算好幾隻；抽不到位置的那一隻放棄（不卡住）。
		_backlog -= float(maxi(made, 1))
		room -= made


func _read_waves(battle: Battle, waves_value: Variant) -> void:
	var waves: Dictionary = waves_value if waves_value is Dictionary else {}
	var enemies: EnemyManager = battle.enemies
	_rate_points = _points(waves.get("rate", []))
	_hp_points = _points(waves.get("hp_scale", []))
	_damage_points = _points(waves.get("damage_scale", []))
	_elite_jitter = float(waves.get("elite_jitter", 0.0))
	next_elite_at = float(waves.get("first_elite", INF))
	for monster: Dictionary in battle.roster:
		_group_sizes.append(maxi(1, int(monster.get("group_size", 1))))
		_group_spread.append(float(monster.get("group_spread", 0.0)))
	for entry: Variant in waves.get("segments", []):
		var segment: Dictionary = entry if entry is Dictionary else {}
		_segment_starts.append(float(segment.get("start", 0.0)))
		_segment_weights.append(_weights(enemies, segment.get("weights", {})))
		_segment_siege.append(_weights(enemies, segment.get("siege_weights", {})))
		_segment_elite.append(float(segment.get("elite_interval", INF)))
		_segment_elite_count.append(maxi(1, int(segment.get("elite_count", 1))))
	if _segment_starts.is_empty():
		_segment_starts.append(0.0)
		_segment_weights.append(PackedFloat32Array())
		_segment_siege.append(PackedFloat32Array())
		_segment_elite.append(INF)
		_segment_elite_count.append(1)


func _read_bosses(battle: Battle, list: Variant) -> void:
	for entry: Variant in list if list is Array else []:
		var boss: Dictionary = entry if entry is Dictionary else {}
		var monster_id: String = str(boss.get("id", ""))
		var type_index: int = battle.enemies.type_index_of(monster_id)
		if type_index < 0:
			push_error("[SpawnDirector] 頭目不在這場的怪物表裡：%s" % monster_id)
		_boss_types.append(type_index)
		_boss_times.append(float(boss.get("time", INF)))
		_boss_calamity.append(bool(boss.get("calamity", false)))
		_boss_spawned.append(false)
		_boss_data.append(battle.roster[type_index] if type_index >= 0 else {})


## {怪物 ID: 權重} → 依種類索引的權重陣列（沒列到的 0）。
static func _weights(enemies: EnemyManager, table: Variant) -> PackedFloat32Array:
	var weights: PackedFloat32Array = []
	weights.resize(enemies.type_ids.size())
	if table is Dictionary:
		for monster_id: Variant in table:
			var type_index: int = enemies.type_index_of(str(monster_id))
			if type_index < 0:
				push_error("[SpawnDirector] 波次表的怪不在這場的怪物表裡：%s" % monster_id)
				continue
			weights[type_index] = float((table as Dictionary)[monster_id])
	return weights


static func _points(list: Variant) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for entry: Variant in list if list is Array else []:
		var pair: Array = entry if entry is Array else []
		if pair.size() == 2:
			points.append(Vector2(float(pair[0]), float(pair[1])))
	return points


## 折線在 x 的值（x 超出範圍時取端點的值；沒有點時是 1）。
static func _polyline(points: PackedVector2Array, x: float) -> float:
	if points.is_empty():
		return 1.0
	if x <= points[0].x:
		return points[0].y
	for k: int in range(1, points.size()):
		if x <= points[k].x:
			var a: Vector2 = points[k - 1]
			var b: Vector2 = points[k]
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)) if b.x > a.x else b.y
	return points[points.size() - 1].y


static func _section(balance: Dictionary, key: String) -> Dictionary:
	var section: Variant = balance.get(key, {})
	return section if section is Dictionary else {}
