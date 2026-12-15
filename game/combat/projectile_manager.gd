class_name ProjectileManager
extends RefCounted
## 玩家投射物的管理器（04-architecture.md 第 5 節）：結構陣列 + 固定容量，不建立節點。
## 座標是 XZ 平面的 Vector2(x, z)。
##
## 每一步，每個投射物從目前位置直線走到下一個位置，以線段判定沿途第一個碰到的怪物
## （EnemyManager.query_segment），所以截圖造成的長幀也不會穿過小隻的怪。
## 命中一隻怪就消失；有貫穿機率的投射物每穿過一隻怪重新擲骰（03-formulas.md 第 12 節），成功就繼續飛。
## 必定穿透（目標詞條，SX-29）先用、不擲骰；每顆穿過的總數到 pierce_limit 後，下一次命中就消失。
## 碰到障礙物、離開地圖或飛完射程也消失。
## 同一輪（volley）的多發打到同一隻怪時，第 2 發起 × 那一輪的衰減（魔力彈 65%，M-51.3）；打到別隻照常。
## 容量滿了再發射的投射物直接放棄（fire 回傳 false）。
## 移除時把最後一個搬到空位，所以索引不穩定，外部不要保存索引。不依賴場景樹。

## 每顆投射物記住最近穿過的幾隻怪。
const PIERCE_MEMORY: int = 4
## 追蹤彈依距離算轉向速率時，距離的下限（幾乎貼在目標上時不讓速率變成無限大）。
const MIN_HOMING_DISTANCE: float = 0.05

var count: int = 0
var capacity: int = 0
var positions: PackedVector2Array = []
## 速度（單位／秒）。
var velocities: PackedVector2Array = []
var radii: PackedFloat32Array = []
var damages: PackedFloat32Array = []
## 剩餘的飛行時間（秒）。
var lifetimes: PackedFloat32Array = []
var sources: PackedStringArray = []
## 攻擊的屬性索引（ElementIds）。
var elements: PackedInt32Array = []
## 發射時是否判定為爆擊（1 = 爆擊；傷害在發射當下就決定）。
var crits: PackedByteArray = []
## 爆擊時的爆擊倍率（沒爆擊 1；HitLog 用來算未爆擊的傷害）。
var crit_multipliers: PackedFloat32Array = []
## 傷害類型（HitLog.TYPE_*）。
var damage_types: PackedByteArray = []
## 追蹤：目標怪物的唯一識別碼（0 = 不追蹤）、上次找到牠的索引（快取）、每秒最多轉多少弧度。
## 魔力彈另有兩項：開始轉向前還要直飛多久（秒；散開後才收攏），以及隨距離加快的係數 gain
## ——每秒最多轉 max(turn_rate, gain × 速度 ÷ 離目標的距離)：越接近轉得越快。對不動的目標，
## 偏角 φ 的變化率 = (速度 ÷ 距離) × (sin φ − gain)，所以 gain > 1 時偏角一定縮小、不會繞著目標打轉
## （目標以速度 u 橫移時要 gain > 1 + u ÷ 速度）。gain = 0 是固定速率（英靈彈）。
var homing_uids: PackedInt32Array = []
var homing_indices: PackedInt32Array = []
var turn_rates: PackedFloat32Array = []
var homing_delays: PackedFloat32Array = []
var homing_gains: PackedFloat32Array = []
## 貫穿（S1.5-07、第 12 節）：每顆的貫穿機率，以及最近穿過的 PIERCE_MEMORY 隻怪的唯一識別碼
## （環狀記錄；投射物在一隻怪的身體裡會停留好幾幀，不記下來會在重疊的兩隻之間來回打）。
var pierce_chances: PackedFloat32Array = []
var pierced: PackedInt32Array = []
var pierced_counts: PackedInt32Array = []
## 每顆還剩幾次必定穿透（不擲骰）。
var sure_pierces: PackedInt32Array = []
## 同一輪的編號（0 = 不屬於任何一輪、不衰減）與這一輪打到同一隻怪時第 2 發起的倍率。
var volleys: PackedInt32Array = []
var volley_falloffs: PackedFloat32Array = []
## 每顆最多穿過幾隻（caps.pierce_targets；Battle 設定）。0 = 不限。
var pierce_limit: int = 0
## 貫穿擲骰用的亂數（Battle 給戰鬥亂數）；只有貫穿機率 > 0 的投射物會擲。
var rng: Rng
## 累計發射數、命中數、因容量不足而放棄的發射數。
var total_fired: int = 0
var total_hits: int = 0
var total_dropped: int = 0
## 場地互動物件（MapInteractables.attach 接上；沒有時 null）。
var interactables: MapInteractables = null

var _map: ArenaMap
## 射程換算飛行時間時多給的比例（飛到射程邊緣的怪還在移動）。
var _lifetime_slack: float = 1.0
## 進行中的每一輪：打過的怪（唯一識別碼）與還在飛的顆數；最後一顆消失時刪掉這一輪。
var _volley_hits: Dictionary[int, PackedInt32Array] = {}
var _volley_live: Dictionary[int, int] = {}
var _next_volley: int = 0


## config：平衡區段 的 "projectiles" 區段。
func _init(map: ArenaMap, config: Dictionary) -> void:
	_map = map
	capacity = int(config.get("capacity", 0))
	_lifetime_slack = float(config.get("lifetime_slack", 1.0))
	positions.resize(capacity)
	velocities.resize(capacity)
	radii.resize(capacity)
	damages.resize(capacity)
	lifetimes.resize(capacity)
	sources.resize(capacity)
	elements.resize(capacity)
	crits.resize(capacity)
	crit_multipliers.resize(capacity)
	damage_types.resize(capacity)
	homing_uids.resize(capacity)
	homing_indices.resize(capacity)
	turn_rates.resize(capacity)
	homing_delays.resize(capacity)
	homing_gains.resize(capacity)
	pierce_chances.resize(capacity)
	pierced.resize(capacity * PIERCE_MEMORY)
	pierced_counts.resize(capacity)
	sure_pierces.resize(capacity)
	volleys.resize(capacity)
	volley_falloffs.resize(capacity)


## 從 origin 往 direction（單位向量）發射；飛行距離是 range 乘上 lifetime_slack。
## 容量已滿時放棄並回傳 false。
func fire(
	origin: Vector2,
	direction: Vector2,
	speed: float,
	radius: float,
	damage: float,
	reach: float,
	source_id: String,
	is_crit: bool = false,
	damage_type: int = HitLog.TYPE_PHYSICAL,
	element: int = ElementIds.NEUTRAL
) -> bool:
	if count >= capacity or speed <= 0.0:
		total_dropped += 1
		return false
	positions[count] = origin
	velocities[count] = direction * speed
	radii[count] = radius
	damages[count] = damage
	lifetimes[count] = reach / speed * _lifetime_slack
	sources[count] = source_id
	elements[count] = element
	crits[count] = 1 if is_crit else 0
	crit_multipliers[count] = 1.0
	damage_types[count] = damage_type
	homing_uids[count] = 0
	homing_indices[count] = EnemyManager.NONE
	turn_rates[count] = 0.0
	homing_delays[count] = 0.0
	homing_gains[count] = 0.0
	pierce_chances[count] = 0.0
	pierced_counts[count] = 0
	sure_pierces[count] = 0
	volleys[count] = 0
	volley_falloffs[count] = 1.0
	count += 1
	total_fired += 1
	return true


## 最後發射的那一顆爆擊時的爆擊倍率（DamageCalculator.last_crit_multiplier）。
func set_last_crit_multiplier(multiplier: float) -> void:
	if count > 0:
		crit_multipliers[count - 1] = multiplier


## 開一個新的一輪，回傳它的編號（給 set_last_volley）。
func new_volley() -> int:
	_next_volley += 1
	_volley_hits[_next_volley] = PackedInt32Array()
	_volley_live[_next_volley] = 0
	return _next_volley


## 讓最後發射的那一顆屬於第 volley 輪；falloff：這一輪打到同一隻怪時第 2 發起的倍率。
func set_last_volley(volley: int, falloff: float) -> void:
	if count == 0 or not _volley_live.has(volley):
		return
	volleys[count - 1] = volley
	volley_falloffs[count - 1] = falloff
	_volley_live[volley] += 1


## 進行中的輪數（測試用：確認打完的輪有刪掉）。
func volley_count() -> int:
	return _volley_live.size()


## 讓最後發射的那一顆變成追蹤彈：追蹤唯一識別碼 uid 的怪，每秒最多轉 turn_rate 弧度；
## 先直飛 delay 秒才開始轉向；gain > 0 時越接近目標轉得越快（見 homing_gains 的說明）。
func set_last_homing(uid: int, turn_rate: float, delay: float = 0.0, gain: float = 0.0) -> void:
	if count == 0 or uid <= 0:
		return
	homing_uids[count - 1] = uid
	turn_rates[count - 1] = turn_rate
	homing_delays[count - 1] = delay
	homing_gains[count - 1] = gain


## 讓最後發射的那一顆有貫穿機率 chance（每穿過一隻怪重新擲骰）；sure：必定穿透幾隻（先用，不擲骰）。
func set_last_pierce(chance: float, sure: int = 0) -> void:
	if count == 0:
		return
	pierce_chances[count - 1] = chance
	sure_pierces[count - 1] = maxi(0, sure)


func clear() -> void:
	count = 0
	_volley_hits.clear()
	_volley_live.clear()


## 前進一步：移動、命中（記到 log）、移除消失的投射物。
func step(delta: float, enemies: EnemyManager, hit_log: HitLog) -> void:
	if delta <= 0.0:
		return
	var near: PackedByteArray = _map.obstacle_near_cells()
	var size: Vector2i = _map.grid_size()
	var prop_cells: Dictionary[Vector2i, PackedInt32Array] = {}
	if interactables != null:
		prop_cells = interactables.cells
	var origin: Vector2 = _map.bounds.position
	var cell_size: float = _map.cell_size
	var i: int = 0
	while i < count:
		if homing_uids[i] > 0:
			_steer(i, delta, enemies)
		var from: Vector2 = positions[i]
		var to: Vector2 = from + velocities[i] * delta
		var radius: float = radii[i]
		var chance: float = pierce_chances[i]
		var target: int = EnemyManager.NONE
		# 場地互動物件：飛進物件身體的那一步算一下，不擋下、不消耗投射物。
		# 這一步飛得短（比格子的餘裕小）而且起點那一格附近沒有物件：不必查。
		if (
			interactables != null
			and (
				prop_cells.has(Vector2i((from / MapInteractables.CELL).floor()))
				or absf(to.x - from.x) + absf(to.y - from.y) + radius > MapInteractables.CELL_MARGIN
			)
		):
			interactables.hit_entering(from, to, radius, sources[i])
		# 穿過一隻之後還在牠身體裡：必定穿透用完的那幾顆也要跳過記住的怪。
		if chance > 0.0 or sure_pierces[i] > 0 or pierced_counts[i] > 0:
			target = enemies.query_segment(
				from, to, radius, pierced, i * PIERCE_MEMORY, mini(pierced_counts[i], PIERCE_MEMORY)
			)
		else:
			target = enemies.query_segment(from, to, radius)
		var gone: bool = false
		if target != EnemyManager.NONE:
			var uid: int = enemies.uids[target]
			hit_log.strike(
				enemies,
				target,
				damages[i] * _volley_scale(i, uid),
				sources[i],
				crits[i] != 0,
				damage_types[i],
				elements[i],
				crit_multipliers[i]
			)
			total_hits += 1
			gone = not _passes_through(i, chance)
			if not gone:
				pierced[i * PIERCE_MEMORY + pierced_counts[i] % PIERCE_MEMORY] = uid
				pierced_counts[i] += 1
				# 貫穿了自己追的那一隻：之後直線飛（否則會繞回來追牠）。
				if uid == homing_uids[i]:
					homing_uids[i] = 0
		if not gone:
			# 終點那一格附近沒有障礙物或地圖邊界就不必查線段（同 ArenaMap.cell_of，展開省下每顆三次函式呼叫）。
			# 索引的範圍（最大怪物半徑 + 一格）遠大於一步的移動距離加半徑，只看終點就夠；地圖外的點落在邊緣格，
			# 邊緣格一律算「附近有邊界」。沒有建立索引時一律要查。
			var local: Vector2 = (to - origin) / cell_size
			var cell: int = (
				clampi(int(local.y), 0, size.y - 1) * size.x + clampi(int(local.x), 0, size.x - 1)
			)
			if (
				(near.is_empty() or near[cell] != 0)
				and not _map.segment_clear_indexed(from, to, radius)
			):
				gone = true
			else:
				lifetimes[i] -= delta
				gone = lifetimes[i] <= 0.0
		if gone:
			_remove(i)
			continue
		positions[i] = to
		i += 1


## 第 i 顆打到 uid 的倍率：同一輪已經有一發打過牠就是這一輪的衰減，否則 1（並記下牠）。
func _volley_scale(i: int, uid: int) -> float:
	var volley: int = volleys[i]
	if volley == 0:
		return 1.0
	var struck: PackedInt32Array = _volley_hits[volley]
	if struck.has(uid):
		return volley_falloffs[i]
	struck.append(uid)
	_volley_hits[volley] = struck
	return 1.0


## 第 i 顆能不能穿過剛打到的怪：到上限就不能；有必定穿透先用（不擲骰）；否則擲貫穿機率。
func _passes_through(i: int, chance: float) -> bool:
	if pierce_limit > 0 and pierced_counts[i] >= pierce_limit:
		return false
	if sure_pierces[i] > 0:
		sure_pierces[i] -= 1
		return true
	return chance > 0.0 and rng != null and rng.chance(chance)


## 追蹤彈：朝目標轉向（每秒最多 turn_rate 弧度）。目標死亡、或貫穿過目標之後就直線飛（不換目標）。
## 目標的索引先用快取，對不上識別碼時才重新搜尋（只在有怪被移除之後發生）。
func _steer(i: int, delta: float, enemies: EnemyManager) -> void:
	if homing_delays[i] > 0.0:
		homing_delays[i] -= delta
		return
	var index: int = homing_indices[i]
	if index < 0 or index >= enemies.count or enemies.uids[index] != homing_uids[i]:
		index = enemies.index_of_uid(homing_uids[i])
		homing_indices[i] = index
		if index == EnemyManager.NONE:
			homing_uids[i] = 0
			return
	var velocity: Vector2 = velocities[i]
	var to_target: Vector2 = enemies.positions[index] - positions[i]
	var wanted: float = velocity.angle_to(to_target)
	var rate: float = turn_rates[i]
	if homing_gains[i] > 0.0:
		rate = maxf(
			rate,
			homing_gains[i] * velocity.length() / maxf(to_target.length(), MIN_HOMING_DISTANCE)
		)
	var limit: float = rate * delta
	velocities[i] = velocity.rotated(clampf(wanted, -limit, limit))


func _remove(index: int) -> void:
	var last: int = count - 1
	var volley: int = volleys[index]
	if volley != 0:
		_volley_live[volley] -= 1
		if _volley_live[volley] <= 0:
			_volley_live.erase(volley)
			_volley_hits.erase(volley)
	if index != last:
		positions[index] = positions[last]
		velocities[index] = velocities[last]
		radii[index] = radii[last]
		damages[index] = damages[last]
		lifetimes[index] = lifetimes[last]
		sources[index] = sources[last]
		elements[index] = elements[last]
		crits[index] = crits[last]
		crit_multipliers[index] = crit_multipliers[last]
		damage_types[index] = damage_types[last]
		homing_uids[index] = homing_uids[last]
		homing_indices[index] = homing_indices[last]
		turn_rates[index] = turn_rates[last]
		homing_delays[index] = homing_delays[last]
		homing_gains[index] = homing_gains[last]
		pierce_chances[index] = pierce_chances[last]
		pierced_counts[index] = pierced_counts[last]
		sure_pierces[index] = sure_pierces[last]
		volleys[index] = volleys[last]
		volley_falloffs[index] = volley_falloffs[last]
		for k: int in PIERCE_MEMORY:
			pierced[index * PIERCE_MEMORY + k] = pierced[last * PIERCE_MEMORY + k]
	count = last
