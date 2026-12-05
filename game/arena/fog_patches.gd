class_name FogPatches
extends RefCounted
## 灰燼原野的局部濃霧（SX-22；地圖檔 hazards.fog_patches；取代原本全畫面變暗的灰燼風暴）。
## - 時間：第一次在 first_time，之後每隔 interval（[最小, 最大] 秒，從上一次出現算）在玩家附近冒出
##   count 個圓形霧區；中心在玩家 distance 公尺內的隨機點（夾在地圖邊界內），半徑 radius，持續
##   duration 秒，開始與結束各用 fade 秒漸變。區間都是 [最小, 最大]，用 MapHazards 的亂數（不動戰鬥
##   與生成的亂數序列）。
## - 頭目或災主登場的前後 quiet_around_boss 秒內不出新霧區，順延到登場後（沿用
##   EventDirector.postponed）；災主登場後不再出新的，還在的開始淡出（沿用灰燼風暴的規則）。
## - 效果只有顯示：霧區裡的一般怪與菁英看不見（EnemyView 不畫、小地圖不標），判定照舊。頭目與災主、
##   地面預警、掉落物照常看得見。漸變強度到 HIDE_STRENGTH 才開始藏；離玩家 reveal_radius 以內的怪
##   一律看得見（不論玩家在不在霧裡，免得被看不見的怪貼身打）。不扣血、不減速。
## - 怪物的招式 fog 也放霧區（add_patch 的 by_monster；MonsterCast）：停用（halted）與暫停都不擋它，
##   之後照常淡入淡出、藏怪。特性 fog_veil 的怪用 covers 判斷在不在霧裡（不扣掉玩家身邊的看清圈）。
## - 暫停（paused，MapHazards 的對戰暫停）：地圖自己的霧區當作不存在——不出新的、不停用、不移除、
##   不藏怪；招式放的照常。恢復後地圖的照原本的時間繼續。
## 時間用生成導演的時鐘（clock：director.elapsed）；沒有生成導演的地圖用本局時間、不順延。不依賴場景樹。

const KEY_FIRST_TIME: String = "first_time"
const KEY_INTERVAL: String = "interval"
const KEY_COUNT: String = "count"
const KEY_RADIUS: String = "radius"
const KEY_DISTANCE: String = "distance"
const KEY_DURATION: String = "duration"
const KEY_FADE: String = "fade"
const KEY_REVEAL_RADIUS: String = "reveal_radius"
## 漸變強度到這個值以上，霧區才藏怪（淡入一半時怪消失、淡出一半時怪出現）。
const HIDE_STRENGTH: float = 0.5

var first_time: float = INF
var interval: Vector2 = Vector2.ZERO
var count: Vector2i = Vector2i.ZERO
var radius: Vector2 = Vector2.ZERO
var distance: Vector2 = Vector2.ZERO
var duration: Vector2 = Vector2.ZERO
var fade: float = 0.0
var reveal_radius: float = 0.0
## 下一次出現的時間；是否已停用（災主登場）。
var next_at: float = INF
var halted: bool = false
## 目前還在的霧區（含淡出中）：中心、半徑、開始與結束時間、是不是怪物的招式放的（1）。
var centers: PackedVector2Array = []
var radii: PackedFloat32Array = []
var starts: PackedFloat32Array = []
var ends: PackedFloat32Array = []
var by_monster: PackedByteArray = []
## 上一次 refresh 時是否暫停（地圖自己的霧區不算）。
var paused: bool = false
## 每一次出現的時間與每個霧區的中心（測試與報告用）。
var spawn_times: PackedFloat32Array = []
var spawned_centers: PackedVector2Array = []

var _rng: Rng
var _bounds: Rect2 = Rect2()
## 上一次 refresh 的結果：正在藏怪的霧區（中心與半徑平方）、玩家位置。
var _hide_centers: PackedVector2Array = []
var _hide_radii_sq: PackedFloat32Array = []
var _player: Vector2 = Vector2.ZERO


func _init(config: Dictionary, rng: Rng, bounds: Rect2 = Rect2()) -> void:
	_rng = rng
	_bounds = bounds
	first_time = float(config.get(KEY_FIRST_TIME, INF))
	interval = _span(config, KEY_INTERVAL)
	var counts: Vector2 = _span(config, KEY_COUNT)
	count = Vector2i(int(counts.x), int(counts.y))
	radius = _span(config, KEY_RADIUS)
	distance = _span(config, KEY_DISTANCE)
	duration = _span(config, KEY_DURATION)
	fade = maxf(0.0, float(config.get(KEY_FADE, 0.0)))
	reveal_radius = maxf(0.0, float(config.get(KEY_REVEAL_RADIUS, 0.0)))
	next_at = first_time


## 霧區用的時鐘：生成導演的時間；沒有生成導演時用本局時間。
static func clock(battle: Battle) -> float:
	return battle.director.elapsed if battle.director != null else battle.run.elapsed


## 前進一步：災主登場就停、時間到就冒出新的霧區、拿掉結束的，最後更新藏怪的判定。
## pause：暫停中（只更新招式放的霧區）。
func step(battle: Battle, pause: bool = false) -> void:
	var director: SpawnDirector = battle.director
	var now: float = clock(battle)
	if not pause and not halted and director != null and _calamity_arrived(director):
		halt(now)
	if not pause and not halted and now >= next_at:
		var moved: float = director.events.postponed(next_at) if director != null else next_at
		if moved > next_at:
			next_at = moved
		else:
			spawn(now, battle.motor.position)
	refresh(now, battle.motor.position, pause)


## 現在就在玩家附近冒出一批霧區（情境與測試也用它）。下一批從現在算 interval。
func spawn(now: float, player: Vector2) -> void:
	var amount: int = _rng.randi_range(count.x, count.y)
	for k: int in amount:
		var angle: float = _rng.randf() * TAU
		var reach: float = _rng.randf_range(distance.x, distance.y)
		var size: float = _rng.randf_range(radius.x, radius.y)
		var lasting: float = _rng.randf_range(duration.x, duration.y)
		var center: Vector2 = player + Vector2.from_angle(angle) * reach
		if _bounds.has_area():
			center = center.clamp(_bounds.position, _bounds.end)
		add_patch(center, size, now, now + lasting)
		spawned_centers.append(center)
	spawn_times.append(now)
	next_at = now + _rng.randf_range(interval.x, interval.y)


## 直接放一個霧區（招式 fog、情境、測試、壓力測試用）。end 可以是 INF（不會結束）。
## monster：怪物的招式放的（暫停時照常）。
func add_patch(
	center: Vector2, size: float, start: float, end: float, monster: bool = false
) -> void:
	centers.append(center)
	radii.append(size)
	starts.append(start)
	ends.append(end)
	by_monster.append(1 if monster else 0)


## 拿掉怪物的招式放的霧區（頭目對戰結束時；對戰的時鐘會倒回去）。
func clear_monster_patches() -> void:
	for k: int in range(centers.size() - 1, -1, -1):
		if by_monster[k] != 0:
			_remove(k)


## 停用：不再出新的霧區，還在的從現在開始淡出。
func halt(now: float) -> void:
	halted = true
	next_at = INF
	for k: int in ends.size():
		ends[k] = minf(ends[k], maxf(now, starts[k]) + fade)


## 第 k 個霧區的漸變強度 0～1：開始後 fade 秒內漸強、結束前 fade 秒內漸弱。
func strength(k: int, now: float) -> float:
	if now < starts[k] or now >= ends[k]:
		return 0.0
	if fade <= 0.0:
		return 1.0
	return clampf(minf(now - starts[k], ends[k] - now) / fade, 0.0, 1.0)


## 拿掉已結束的霧區，再算出正在藏怪的霧區（EnemyView 與小地圖每幀用 conceals 查）。
## pause：暫停中，地圖自己的霧區不移除也不算（只看招式放的）。
func refresh(now: float, player: Vector2, pause: bool = false) -> void:
	_player = player
	paused = pause
	for k: int in range(ends.size() - 1, -1, -1):
		if now >= ends[k] and counts(k):
			_remove(k)
	_hide_centers.clear()
	_hide_radii_sq.clear()
	for k: int in centers.size():
		if counts(k) and strength(k, now) >= HIDE_STRENGTH:
			_hide_centers.append(centers[k])
			_hide_radii_sq.append(radii[k] * radii[k])


## 目前有沒有霧區在藏怪（沒有時 EnemyView 不必逐隻查）。
func hiding() -> bool:
	return not _hide_centers.is_empty()


## 這個位置的一般怪或菁英看不看得見：在藏怪的霧區裡、而且離玩家超過 reveal_radius 就看不見。
## 頭目與災主不用問這裡（呼叫端依等級略過）。用上一次 refresh 的結果。
func conceals(position: Vector2) -> bool:
	if _hide_centers.is_empty():
		return false
	if position.distance_squared_to(_player) <= reveal_radius * reveal_radius:
		return false
	for k: int in _hide_centers.size():
		if position.distance_squared_to(_hide_centers[k]) <= _hide_radii_sq[k]:
			return true
	return false


## 這隻怪看不看得見：一般怪與菁英照 conceals；頭目與災主一律看得見。
func conceals_enemy(enemies: EnemyManager, index: int) -> bool:
	return (
		enemies.type_rank[enemies.types[index]] < EnemyManager.RANK_MINIBOSS
		and conceals(enemies.positions[index])
	)


## 這個位置在不在霧裡（特性 fog_veil 用）：和 conceals 同一批霧區，但不扣掉玩家身邊的看清圈。
## 用上一次 refresh 的結果。
func covers(position: Vector2) -> bool:
	for k: int in _hide_centers.size():
		if position.distance_squared_to(_hide_centers[k]) <= _hide_radii_sq[k]:
			return true
	return false


## 第 k 個霧區現在算不算（暫停時只算招式放的）。
func counts(k: int) -> bool:
	return not paused or by_monster[k] != 0


func _remove(k: int) -> void:
	centers.remove_at(k)
	radii.remove_at(k)
	starts.remove_at(k)
	ends.remove_at(k)
	by_monster.remove_at(k)


static func _span(config: Dictionary, key: String) -> Vector2:
	var value: Variant = config.get(key, [0.0, 0.0])
	if value is Array and (value as Array).size() == 2:
		var pair: Array = value
		return Vector2(maxf(0.0, float(pair[0])), maxf(0.0, float(pair[1])))
	var single: float = maxf(0.0, float(value)) if value is float or value is int else 0.0
	return Vector2(single, single)


static func _calamity_arrived(director: SpawnDirector) -> bool:
	for boss: BossController in director.bosses:
		if boss.calamity:
			return true
	return false
