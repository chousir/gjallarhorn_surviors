class_name EnemyManager
extends RefCounted
## 一般怪的管理器（04-architecture.md 第 5 節）：所有一般怪都存在這裡的幾個 Packed 陣列裡
## （結構陣列），沒有任何節點。座標是 XZ 平面的 Vector2(x, z)。
##
## 每一步（step）依序：
## 1. 推進流場（FlowField，分幀重算）。
## 2. 處理互相靠近的每一對怪物（用上一步結束時建好的空間雜湊格找出來）：
##    - 讓路：前面那隻走得比自己慢（或已經停下）時，去掉自己朝它前進的速度分量，只留側向的，
##      於是後排的怪會沿著前排滑到空位，一圈一圈圍住玩家，而不是全部往中心擠成一團。
##      同時被兩隻擋住、往哪邊滑都會撞上另一隻時就停下來（卡進兩隻之間的凹處）。
##    - 推擠：已經重疊的兩隻沿連線方向各推開一部分，重的推得少。
##    - 軟碰撞（WP3A.3，D-12）：上面兩條只在「核心」（身體半徑 × core_ratio）之間是硬的；
##      核心以外、身體以內的重疊只以 soft_separation_rate 慢慢推開。空地上的怪會散開，
##      包圍圈裡被後排擠壓時身體可以重疊到核心為止，所以同一圈站得下更多隻。
## 3. 逐隻移動（用第 2 步修正過的速度）、推出玩家身體與障礙物、攻擊，再決定下一步想走的方向：
##    看得到玩家就直線前進，否則沿流場。移動仍然走到貼著玩家才停；攻擊看距離不看有沒有貼到：
##    身體表面到玩家身體表面在該種怪的攻擊距離內、攻擊間隔到了、沒被控制、看得到玩家就打一下
##    （每隻怪各自有攻擊間隔），所以第二排也打得到。
## 4. 移除死掉的怪（把最後一隻搬到空位上），重建空間雜湊格。
## 因此在兩次 step 之間，索引是穩定的，空間雜湊格也與位置一致，可供技能查詢。
## 新生成的怪在第一次 step 決定方向、進入空間雜湊格，第二次 step 才開始移動。
## 顯示由 EnemyView 讀取本物件；本物件不依賴場景樹，可在 headless 測試中直接使用。

## timings 的索引：上一次 step 各段的耗時（微秒）。
const TIMING_FLOW: int = 0
const TIMING_PAIRS: int = 1
const TIMING_ADVANCE: int = 2
const TIMING_REBUILD: int = 3
const TIMING_COUNT: int = 4
## 處理成對怪物時，每一格要看的鄰格數（右、左下、下、右下）。
const FORWARD_CELLS: int = 4
## 沒有這種怪／生成失敗。
const NONE: int = -1
## 怪物階級：一般、菁英、頭目、災主（monsters.json 的 rank；沒寫時為一般）。
const RANK_NORMAL: int = 0
const RANK_ELITE: int = 1
const RANK_MINIBOSS: int = 2
const RANK_BOSS: int = 3
const RANK_IDS: PackedStringArray = ["normal", "elite", "miniboss", "boss"]
## 行為（WP3.5；monsters.json 的 behavior，沒寫時為 standard）：
## 標準（沿流場追玩家）、衝撞（靠近時停頓再直線衝刺）、跳躍（走一下停一下）、飛行（無視地形直線飛）、
## 遠程（保持距離、射投射物）、包抄（遠處從側面繞過來）、頭目（由 BossController 下指令）。
## 順序有意義：飛行與頭目排最後，碰撞時「behavior < BEHAVIOR_FLYING」= 照一般方式撞障礙物（熱迴圈只比一次）。
const BEHAVIOR_STANDARD: int = 0
const BEHAVIOR_CHARGE: int = 1
const BEHAVIOR_HOP: int = 2
const BEHAVIOR_RANGED: int = 3
const BEHAVIOR_FLANK: int = 4
const BEHAVIOR_FLYING: int = 5
const BEHAVIOR_BOSS: int = 6
const BEHAVIOR_IDS: PackedStringArray = [
	"standard", "charge", "hop", "ranged", "flank", "flying", "boss"
]
## 每隻怪的行為階段（phases）：一般、預備（衝撞前的停頓）、衝刺、停頓（跳躍之間）、
## 執行指令（command：照指定的速度走一段時間，頭目的預備、衝撞與撲擊）。
const PHASE_IDLE: int = 0
const PHASE_WINDUP: int = 1
const PHASE_DASH: int = 2
const PHASE_PAUSE: int = 3
const PHASE_COMMAND: int = 4
## 行為參數（type_params）每種怪佔幾格，以及各行為依序用到的欄位（結尾 _deg 的換成弧度）。
const PARAM_STRIDE: int = 5
const BEHAVIOR_PARAM_KEYS: Dictionary = {
	BEHAVIOR_CHARGE:
	["charge_range", "charge_windup", "charge_time", "charge_speed_multiplier", "charge_cooldown"],
	BEHAVIOR_HOP: ["hop_time", "hop_pause", "hop_speed_multiplier"],
	BEHAVIOR_RANGED: ["keep_distance", "retreat_distance", "projectile_speed", "projectile_radius"],
	BEHAVIOR_FLANK: ["flank_distance", "flank_angle_deg"],
}
## 兩隻怪幾乎疊在同一點時，距離小於這個值就改用固定的方向推開。
const MIN_SEPARATION_DISTANCE: float = 0.0001
## 讓路時判定「仍然朝第一個擋路者前進」的速度門檻（單位／秒）。
const YIELD_EPSILON: float = 0.0001

## 目前的怪物數；下列各陣列只有前 count 個有效。
var count: int = 0
## 最多同時存在幾隻（陣列長度）。
var capacity: int = 0
var positions: PackedVector2Array = []
## 上一步實際用來移動的速度（單位／秒；停下來時為零）。
var velocities: PackedVector2Array = []
var hp: PackedFloat32Array = []
## 怪物種類的索引（對應 type_* 陣列）。
var types: PackedInt32Array = []
var radii: PackedFloat32Array = []
## 每隻怪的唯一識別碼（生成時遞增，永不重複）。索引在移除後會變，跨幀記住某隻怪（詠唱鎖定）要用這個。
var uids: PackedInt32Array = []
## 受擊閃白的剩餘時間（秒）。
var flash_timers: PackedFloat32Array = []
## 距離下一次能造成接觸傷害的時間（秒）。
var attack_timers: PackedFloat32Array = []
## 回收用的紀錄（WP3A.4，由 EnemySpawner 讀寫；時間是生成器的時鐘，負值 = 還沒有紀錄）：
## 開始待在畫面外的時間、目前為止最短的路徑距離、上一次路徑距離縮短的時間。
## 放在這裡是因為移除怪物時索引會變，這些陣列要跟著其他陣列一起搬。
var offscreen_since: PackedFloat32Array = []
var best_path: PackedFloat32Array = []
var progress_at: PackedFloat32Array = []
## 行為狀態（WP3.5）：階段（PHASE_*）、階段剩餘時間（PHASE_IDLE 時是衝撞的冷卻倒數）、
## 階段的速度（衝刺與指令；單位／秒）。
var phases: PackedInt32Array = []
var phase_timers: PackedFloat32Array = []
var phase_velocities: PackedVector2Array = []

## 各種怪的資料（索引 = 種類索引，順序同建構時傳入的清單）。
var type_ids: PackedStringArray = []
var type_speed: PackedFloat32Array = []
var type_radius: PackedFloat32Array = []
var type_max_hp: PackedFloat32Array = []
var type_damage: PackedFloat32Array = []
## 每一下之間的攻擊間隔（秒）；monsters.json 的 attack_interval，沒寫時用 enemies.contact_interval。
var type_attack_interval: PackedFloat32Array = []
## 攻擊距離：身體表面到玩家身體表面（D-12）；monsters.json 的 attack_range，
## 沒寫時用 enemies.default_attack_range（再沒有就用 contact_range）。
var type_attack_range: PackedFloat32Array = []
## 怪物階級（RANK_*，索敵優先順序用，S1.4-09）。
var type_rank: PackedInt32Array = []
## 推擠時的重量（半徑平方）：大隻的比較推不動。
var type_mass: PackedFloat32Array = []
## 行為（BEHAVIOR_*）與行為參數（每種 PARAM_STRIDE 格，見 BEHAVIOR_PARAM_KEYS）。
var type_behavior: PackedInt32Array = []
var type_params: PackedFloat32Array = []
## 各種怪的菁英版的種類索引（EliteRoster；沒有菁英版時為 NONE）。
var type_elite: PackedInt32Array = []
## 目前出現過的最大怪物半徑（範圍查詢與成對處理的粗篩用）。一開始是一般怪的最大半徑；
## 菁英比較大，生成第一隻時才調高（spawn），所以沒有菁英的戰鬥查詢範圍和以前完全相同。
var max_radius: float = 0.0
## 受擊閃白的總時間（秒）。
var hit_flash_time: float = 0.0
## 生成時的 HP 倍率（生成導演依時間設定；之後生成的怪才適用）。
var hp_scale: float = 1.0
## 全體移速倍率（緩和期 ×0.6，S1.4-11）。
var speed_scale: float = 1.0
## 頭目與災主對障礙物的碰撞半徑上限（地圖的縫最窄 3.0，大隻的頭目也要走得過；
## balance 的 enemies.boss_wall_radius）。
var boss_wall_radius: float = 0.0

## 這一步對玩家造成的每一次接觸傷害（未經護甲與減傷的原始值）；每次 step 開頭清空。
var step_hits: PackedFloat32Array = []
## 與 step_hits 同索引：打出這一下的怪物種類、怪物索引（這一步內有效）。
var step_hit_types: PackedInt32Array = []
var step_hit_indices: PackedInt32Array = []
## 這一步遠程怪射出的投射物：出發點與怪物種類（Battle 交給 HostileProjectiles，朝玩家飛）。
var step_shots: PackedVector2Array = []
var step_shot_types: PackedInt32Array = []
## 累計的接觸次數、接觸傷害、擊殺數。
var total_hits: int = 0
var total_contact_damage: float = 0.0
var total_kills: int = 0
## 上一次 step 各段的耗時（微秒），索引見 TIMING_*。
var timings: PackedInt32Array = []

var map: ArenaMap
## 異常狀態（同索引、同容量）。
var statuses: EnemyStatuses
var grid: SpatialHash
var flow: FlowField

## 下一步想用的速度（朝玩家或沿流場；會在處理成對怪物時被「讓路」修正）。
var _desired: PackedVector2Array = []
## 這一步第一個擋住自己的怪的方向（單位向量；零向量 = 還沒被擋）。
var _blockers: PackedVector2Array = []
var _stiffness: float = 0.0
## 核心半徑 ÷ 身體半徑（D-12）：核心之間硬碰撞（讓路、推開），核心以外、身體以內只有弱推力。
var _core_ratio: float = 1.0
## 核心以外的重疊被推開的速度（單位／秒，重疊到核心邊緣時的值；越淺越慢）。
var _soft_rate: float = 0.0
var _yield_margin: float = 0.0
var _contact_range: float = 0.0
var _contact_interval: float = 0.0
## 一般怪的最大半徑：流場的障礙物外擴、障礙物索引的餘裕都以它為準（和有沒有菁英無關）。
## 菁英對障礙物的碰撞半徑不超過它，所以流場走得過的縫，再大隻的菁英也走得過。
var _base_radius: float = 0.0
## 不必檢查攻擊視線的最大距離的平方：怪物所在的格子附近沒有障礙物（障礙物索引的餘裕是
## 最大半徑 + 一格）時，這個距離內的線段不可能穿過障礙物。
var _sight_free_sq: float = 0.0
## 每格是否可能碰到障礙物或地圖邊界；格陣列與 FlowField 相同（外圍多一圈，一律為 1）。
var _near_obstacle: PackedByteArray = []
var _dead: PackedInt32Array = []
var _next_uid: int = 0
## 場上可能有頭目或災主（生成時設定；推開小怪時掃一遍，找不到就清掉）。
var _has_big: bool = false


## monsters：data/monsters.json 的怪物清單；config：balance.json 的 "enemies" 區段；
## status_config：balance.json 的 "statuses" 區段（沒給時持續傷害與擊退不生效）。
func _init(
	arena_map: ArenaMap,
	monsters: Array[Dictionary],
	config: Dictionary,
	status_config: Dictionary = {}
) -> void:
	map = arena_map
	for monster: Dictionary in monsters:
		var radius: float = float(monster.get("radius", 0.0))
		type_ids.append(str(monster.get("id", "")))
		type_speed.append(float(monster.get("move_speed", 0.0)))
		type_radius.append(radius)
		type_max_hp.append(float(monster.get("max_hp", 0.0)))
		type_damage.append(float(monster.get("contact_damage", 0.0)))
		type_rank.append(maxi(0, RANK_IDS.find(str(monster.get("rank", "normal")))))
		type_mass.append(radius * radius)
		type_elite.append(NONE)
		_add_behavior(monster)
		# 流場外擴與障礙物索引以「一般怪」的最大半徑為準；菁英、頭目比較大，另外處理。
		if not EliteRoster.is_elite(monster) and type_rank[type_rank.size() - 1] == RANK_NORMAL:
			_base_radius = maxf(_base_radius, radius)
	for index: int in monsters.size():
		var base: int = type_ids.find(str(monsters[index].get(EliteRoster.KEY_BASE, "")))
		if EliteRoster.is_elite(monsters[index]) and base >= 0:
			type_elite[base] = index
	max_radius = _base_radius
	capacity = int(config.get("capacity", 0))
	_stiffness = float(config.get("separation_stiffness", 0.0))
	_yield_margin = float(config.get("yield_margin", 0.0))
	_contact_range = float(config.get("contact_range", 0.0))
	_contact_interval = float(config.get("contact_interval", 0.0))
	# 沒寫的欄位取「與 WP3A.3 之前相同」的值：核心 = 身體、沒有弱推力、攻擊距離 = 停下的距離。
	_core_ratio = float(config.get("core_ratio", 1.0))
	_soft_rate = float(config.get("soft_separation_rate", 0.0))
	var default_range: float = float(config.get("default_attack_range", _contact_range))
	for monster: Dictionary in monsters:
		type_attack_interval.append(float(monster.get("attack_interval", _contact_interval)))
		type_attack_range.append(float(monster.get("attack_range", default_range)))
	hit_flash_time = float(config.get("hit_flash_time", 0.0))
	boss_wall_radius = float(config.get("boss_wall_radius", _base_radius))
	positions.resize(capacity)
	velocities.resize(capacity)
	_desired.resize(capacity)
	_blockers.resize(capacity)
	hp.resize(capacity)
	types.resize(capacity)
	radii.resize(capacity)
	flash_timers.resize(capacity)
	attack_timers.resize(capacity)
	offscreen_since.resize(capacity)
	best_path.resize(capacity)
	progress_at.resize(capacity)
	phases.resize(capacity)
	phase_timers.resize(capacity)
	phase_velocities.resize(capacity)
	uids.resize(capacity)
	timings.resize(TIMING_COUNT)
	statuses = EnemyStatuses.new(capacity, monsters, status_config, map.cell_size)
	# 障礙物索引多留一格的餘裕：移動前所在的格子若不必檢查，移動後也一定碰不到障礙物。
	map.build_obstacle_index(max_radius + map.cell_size)
	_sight_free_sq = (max_radius + map.cell_size) * (max_radius + map.cell_size)
	grid = SpatialHash.new(map.bounds, float(config.get("hash_cell_size", 1.0)))
	flow = FlowField.new(map, max_radius + float(config.get("flow_margin", 0.0)), config)
	_build_near_obstacle(map.obstacle_near_cells())


# ---- 生成、傷害、查詢 ----


## 怪物 ID → 種類索引；沒有時回傳 NONE。
func type_index_of(monster_id: String) -> int:
	return type_ids.find(monster_id)


## 在 position 生成一隻怪，回傳它的索引；已達上限或種類不存在時回傳 NONE。
## 位置會被夾進地圖內。
func spawn(type_index: int, position: Vector2) -> int:
	if count >= capacity or type_index < 0 or type_index >= type_ids.size():
		return NONE
	var index: int = count
	var radius: float = type_radius[type_index]
	positions[index] = map.clamp_to_bounds(position, radius)
	velocities[index] = Vector2.ZERO
	_desired[index] = Vector2.ZERO
	hp[index] = type_max_hp[type_index] * hp_scale
	types[index] = type_index
	radii[index] = radius
	max_radius = maxf(max_radius, radius)
	flash_timers[index] = 0.0
	attack_timers[index] = 0.0
	_next_uid += 1
	uids[index] = _next_uid
	statuses.reset(index)
	_reset_recycle(index)
	_reset_phase(index)
	if type_rank[type_index] >= RANK_MINIBOSS:
		_has_big = true
	count += 1
	return index


## 把一隻活著的怪搬到 position（回收，WP3A.4）：保留 HP、種類與識別碼，清掉速度、異常狀態、
## 受擊閃白與回收紀錄。空間雜湊格要到這一步結束重建時才更新。
func relocate(index: int, position: Vector2) -> void:
	if not is_alive(index):
		return
	positions[index] = map.clamp_to_bounds(position, radii[index])
	velocities[index] = Vector2.ZERO
	_desired[index] = Vector2.ZERO
	flash_timers[index] = 0.0
	statuses.reset(index)
	_reset_recycle(index)
	_reset_phase(index)


## 讓一隻怪照 velocity（單位／秒）走 duration 秒（頭目的預備、衝撞、撲擊；WP3.5）。
## velocity 為零 = 原地停住。期間仍會攻擊、被推擠與受控制（緩速會打折）。
## 只對標準以外的行為有效（標準怪的熱迴圈不看階段；目前只有頭目用）。
func command(index: int, velocity: Vector2, duration: float) -> void:
	if not is_alive(index):
		return
	phases[index] = PHASE_COMMAND
	phase_timers[index] = duration
	phase_velocities[index] = velocity
	_desired[index] = velocity


## 一種怪的行為參數（BEHAVIOR_PARAM_KEYS 的第 slot 個）。
func type_param(type_index: int, slot: int) -> float:
	return type_params[type_index * PARAM_STRIDE + slot]


## 難度倍率（S1.8-02，WP3.5）：所有種類的 HP、傷害、移速乘上倍率。建立後、生成任何怪之前呼叫一次。
func scale_types(hp_multiplier: float, damage_multiplier: float, speed_multiplier: float) -> void:
	for type_index: int in type_ids.size():
		type_max_hp[type_index] *= hp_multiplier
		type_damage[type_index] *= damage_multiplier
		type_speed[type_index] *= speed_multiplier


func _add_behavior(monster: Dictionary) -> void:
	var behavior: int = maxi(0, BEHAVIOR_IDS.find(str(monster.get("behavior", "standard"))))
	type_behavior.append(behavior)
	var keys: Array = BEHAVIOR_PARAM_KEYS.get(behavior, [])
	for slot: int in PARAM_STRIDE:
		var value: float = 0.0
		if slot < keys.size():
			var key: String = str(keys[slot])
			value = float(monster.get(key, 0.0))
			if key.ends_with("_deg"):
				value = deg_to_rad(value)
		type_params.append(value)


func _reset_phase(index: int) -> void:
	phases[index] = PHASE_IDLE
	phase_timers[index] = 0.0
	phase_velocities[index] = Vector2.ZERO


func _reset_recycle(index: int) -> void:
	offscreen_since[index] = -1.0
	best_path[index] = INF
	progress_at[index] = -1.0


## 移除所有怪物。
func clear() -> void:
	count = 0
	max_radius = _base_radius
	_dead.clear()
	grid.rebuild(positions, 0)


## 唯一識別碼 → 目前的索引；已死亡或已移除時回傳 NONE。
func index_of_uid(uid: int) -> int:
	if uid <= 0:
		return NONE
	for index: int in count:
		if uids[index] == uid:
			return index if hp[index] > 0.0 else NONE
	return NONE


func is_alive(index: int) -> bool:
	return index >= 0 and index < count and hp[index] > 0.0


## 對一隻怪造成傷害並觸發受擊閃白；回傳這一下是否把它打死。
## 死掉的怪在下一次 step 才真正移除，在那之前索引不變。
func damage(index: int, amount: float) -> bool:
	if not is_alive(index):
		return false
	hp[index] -= amount
	flash_timers[index] = hit_flash_time
	if hp[index] > 0.0:
		return false
	_dead.append(index)
	total_kills += 1
	return true


## 身體與「center 為圓心、radius 為半徑的圓」重疊的所有活著的怪物索引。
func query_circle(center: Vector2, radius: float) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for index: int in grid.query_circle(center, radius + max_radius):
		if index >= count or hp[index] <= 0.0:
			continue
		var reach: float = radius + radii[index]
		if positions[index].distance_squared_to(center) <= reach * reach:
			result.append(index)
	return result


## 從 from 走到 to、半徑 radius 的圓（投射物）沿途第一個碰到的活著的怪物；沒有時回傳 NONE。
## 以線段判定，所以就算一幀走得很遠也不會穿過小隻的怪。
## skip：要略過的怪物唯一識別碼（貫穿的投射物剛穿過的怪），取 skip[skip_from] 起的 skip_count 個。
func query_segment(
	from: Vector2,
	to: Vector2,
	radius: float,
	skip: PackedInt32Array = PackedInt32Array(),
	skip_from: int = 0,
	skip_count: int = 0
) -> int:
	var half: Vector2 = (to - from) * 0.5
	var middle: Vector2 = from + half
	var first: int = NONE
	var first_along: float = INF
	for index: int in grid.query_circle(middle, half.length() + radius + max_radius):
		if index >= count or hp[index] <= 0.0:
			continue
		if skip_count > 0 and _skipped(uids[index], skip, skip_from, skip_count):
			continue
		var center: Vector2 = positions[index]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, from, to)
		var reach: float = radius + radii[index]
		if closest.distance_squared_to(center) > reach * reach:
			continue
		var along: float = closest.distance_squared_to(from)
		if along < first_along:
			first_along = along
			first = index
	return first


static func _skipped(uid: int, skip: PackedInt32Array, skip_from: int, skip_count: int) -> bool:
	for k: int in skip_count:
		if skip[skip_from + k] == uid:
			return true
	return false


# ---- 每一步 ----


## 前進一步。player_position／player_radius：玩家的位置與碰撞半徑。
func step(delta: float, player_position: Vector2, player_radius: float) -> void:
	step_hits.clear()
	step_hit_types.clear()
	step_hit_indices.clear()
	step_shots.clear()
	step_shot_types.clear()
	if delta <= 0.0:
		return
	var started: int = Time.get_ticks_usec()
	flow.advance(player_position, delta)
	var after_flow: int = Time.get_ticks_usec()
	_resolve_pairs(delta)
	if _has_big:
		_push_from_big()
	var after_pairs: int = Time.get_ticks_usec()
	_advance_all(delta, player_position, player_radius)
	var after_advance: int = Time.get_ticks_usec()
	_flush_removals()
	grid.rebuild(positions, count)
	var finished: int = Time.get_ticks_usec()
	timings[TIMING_FLOW] = after_flow - started
	timings[TIMING_PAIRS] = after_pairs - after_flow
	timings[TIMING_ADVANCE] = after_advance - after_pairs
	timings[TIMING_REBUILD] = finished - after_advance


## 處理互相靠近的每一對怪物：讓路（修正 _desired）與推擠（修正 positions）。
## 每一對只處理一次：同一格裡只看串列中排在後面的，鄰格只看「右、左下、下、右下」四格。
## 讓路比較的是對方「上一步實際的速度」，所以效果一幀傳一排：最內圈先停，下一幀輪到第二圈。
## 軟碰撞（D-12）：讓路、「被兩隻擋住就停」與硬推擠只在核心距離（半徑和 × core_ratio）內生效；
## 核心以外、身體以內的重疊只以 soft_separation_rate 的速度慢慢推開，所以沒有壓力時怪會散開，
## 後排往前擠時會被壓縮到核心為止。
func _resolve_pairs(delta: float) -> void:
	var head: PackedInt32Array = grid.cell_head
	var next: PackedInt32Array = grid.next_item
	var cells: PackedInt32Array = grid.item_cells
	var width: int = grid.width
	var forward: PackedInt32Array = [1, width - 1, width, width + 1]
	# 迴圈內只用區域變數（比讀成員快）。Packed 陣列是寫入時複製：第一次寫入時複製一份，
	# 迴圈結束再整份放回成員，每一步只多複製一次。
	var pos: PackedVector2Array = positions
	var want: PackedVector2Array = _desired
	var blocked: PackedVector2Array = _blockers
	var vel: PackedVector2Array = velocities
	var rad: PackedFloat32Array = radii
	var kinds: PackedInt32Array = types
	var masses: PackedFloat32Array = type_mass
	var core_ratio: float = _core_ratio
	var margin: float = _yield_margin
	var stiffness: float = _stiffness
	var largest: float = max_radius
	var soft_step: float = _soft_rate * delta
	# 上一次重建之後才生成的怪還不在格子裡，下一步才參與。
	var total: int = mini(count, grid.item_count)
	blocked.fill(Vector2.ZERO)
	for i: int in total:
		var position: Vector2 = pos[i]
		var desired: Vector2 = want[i]
		var blocker: Vector2 = blocked[i]
		var velocity: Vector2 = vel[i]
		var radius: float = rad[i]
		var mass: float = masses[kinds[i]]
		# 先用「對方是最大隻」的距離粗篩，大部分的候選在這裡就排除，不必再讀對方的半徑。
		# 會互相影響的最遠距離是身體半徑和（推擠）與核心距離 + 讓路距離（讓路）的較大者。
		var widest: float = maxf(radius + largest, (radius + largest) * core_ratio + margin)
		var widest_sq: float = widest * widest
		var cell: int = cells[i]
		var other: int = next[i]
		var lane: int = 0
		while true:
			while other >= 0:
				var offset: Vector2 = pos[other] - position
				var distance_sq: float = offset.length_squared()
				if distance_sq >= widest_sq:
					other = next[other]
					continue
				var reach: float = radius + rad[other]
				var core: float = reach * core_ratio
				var near: float = core + margin
				var near_sq: float = near * near
				if distance_sq < near_sq or distance_sq < reach * reach:
					var distance: float = sqrt(distance_sq)
					var normal: Vector2 = (
						offset / distance
						if distance > MIN_SEPARATION_DISTANCE
						else Vector2.RIGHT.rotated(float(i * 7 + other * 13))
					)
					if distance_sq < near_sq:
						# 讓路：我朝對方靠近的速度（相對於對方上一步的速度）歸零；對方對我也一樣。
						var closing: float = (desired - vel[other]).dot(normal)
						if closing > 0.0:
							desired -= normal * closing
							if blocker == Vector2.ZERO:
								blocker = normal
							elif desired.dot(blocker) > YIELD_EPSILON:
								desired = Vector2.ZERO
						var other_desired: Vector2 = want[other]
						closing = (velocity - other_desired).dot(normal)
						if closing > 0.0:
							other_desired += normal * closing
							var other_blocker: Vector2 = blocked[other]
							if other_blocker == Vector2.ZERO:
								blocked[other] = -normal
							elif other_desired.dot(other_blocker) > YIELD_EPSILON:
								other_desired = Vector2.ZERO
							want[other] = other_desired
					# 推擠：核心重疊時推開重疊量的一部分；只有身體重疊時依深度慢慢推開，不超過重疊量。
					var push: float = 0.0
					if distance < core:
						push = (core - distance) * stiffness
					elif distance < reach:
						var overlap: float = reach - distance
						push = minf(overlap, soft_step * overlap / (reach - core))
					if push > 0.0:
						var other_mass: float = masses[kinds[other]]
						var share: float = other_mass / (mass + other_mass)
						position -= normal * (push * share)
						pos[other] += normal * (push * (1.0 - share))
				other = next[other]
			if lane == FORWARD_CELLS:
				break
			other = head[cell + forward[lane]]
			lane += 1
		pos[i] = position
		want[i] = desired
		blocked[i] = blocker
	positions = pos
	_desired = want
	_blockers = blocked


## 逐隻移動、推出玩家與障礙物、接觸傷害、計時器，並決定下一步想走的方向。
func _advance_all(delta: float, player_position: Vector2, player_radius: float) -> void:
	var codes: PackedByteArray = flow.codes
	var flow_width: int = flow.width
	var directions: PackedVector2Array = FlowField.DIRECTIONS
	var first_direction: int = FlowField.CODE_FIRST_DIRECTION
	var origin: Vector2 = flow.origin
	var inv_cell: float = flow.inv_cell_size
	var status_flags: PackedInt32Array = statuses.flags
	var wall_radius: float = _base_radius
	var behaviors: PackedInt32Array = type_behavior
	var chase_scale: float = speed_scale
	for i: int in count:
		var velocity: Vector2 = _desired[i]
		var knock: Vector2 = Vector2.ZERO
		var can_act: bool = true
		if status_flags[i] != 0:
			# 凍結、暈眩：不動也不攻擊；緩速：速度打折；擊退：另外加上被推開的位移（每步不到一格）。
			can_act = statuses.can_act(i)
			velocity = velocity * statuses.speed_factor(i) if can_act else Vector2.ZERO
			knock = statuses.consume_knock(i, delta)
		var position: Vector2 = positions[i] + velocity * delta + knock
		velocities[i] = velocity
		var radius: float = radii[i]
		var to_player: Vector2 = player_position - position
		var distance_sq: float = to_player.length_squared()
		var type_index: int = types[i]
		var touch: float = radius + player_radius
		var stop: float = touch + _contact_range
		var attack_reach: float = touch + type_attack_range[type_index]
		# 怪物都在地圖內（生成與碰撞會夾住；推擠最多推出去不到一格，落在外圈），格座標不必再夾。
		var cell: int = (
			int((position.y - origin.y) * inv_cell) * flow_width
			+ int((position.x - origin.x) * inv_cell)
		)
		var behavior: int = behaviors[type_index]
		if distance_sq > stop * stop:
			var code: int = codes[cell]
			var direction: Vector2 = (
				directions[code - first_direction]
				if code >= first_direction
				else to_player / sqrt(distance_sq)
			)
			_desired[i] = direction * (type_speed[type_index] * chase_scale)
		else:
			# 貼到玩家：停下來。
			_desired[i] = Vector2.ZERO
			if distance_sq < touch * touch:
				position = _push_out_of_player(position, player_position, touch)
		if behavior != BEHAVIOR_STANDARD:
			_desired[i] = _behave(i, behavior, to_player, distance_sq, touch, delta)
		# 攻擊看距離、不看有沒有貼到（D-12）：第二排也打得到。間隔到了、沒被控制、看得到玩家才打；
		# 附近沒有障礙物而且距離不遠時，中間不可能隔著牆，不必檢查視線。
		if (
			distance_sq <= attack_reach * attack_reach
			and attack_timers[i] <= 0.0
			and hp[i] > 0.0
			and can_act
			and (
				(_near_obstacle[cell] == 0 and distance_sq <= _sight_free_sq)
				or map.line_of_sight(position, player_position)
			)
		):
			attack_timers[i] = type_attack_interval[type_index]
			if behavior == BEHAVIOR_RANGED:
				step_shots.append(position)
				step_shot_types.append(type_index)
			else:
				var hit: float = type_damage[type_index]
				step_hits.append(hit)
				step_hit_types.append(type_index)
				step_hit_indices.append(i)
				total_hits += 1
				total_contact_damage += hit
		if behavior < BEHAVIOR_FLYING:
			if _near_obstacle[cell] != 0:
				position = map.resolve_circle_indexed(position, minf(radius, wall_radius))
		elif behavior == BEHAVIOR_FLYING:
			# 飛行：不撞障礙物，只夾在地圖內。
			position = map.clamp_to_bounds(position, radius)
		else:
			position = map.resolve_circle(position, minf(radius, boss_wall_radius))
		positions[i] = position
		var attack_timer: float = attack_timers[i]
		if attack_timer > 0.0:
			attack_timers[i] = attack_timer - delta
		var flash_timer: float = flash_timers[i]
		if flash_timer > 0.0:
			flash_timers[i] = flash_timer - delta


## 行為（WP3.5）：依行為與階段修正第 i 隻下一步想走的速度（_desired[i] 已經是「標準」的追擊速度）。
## distance_sq：到玩家中心的距離平方；touch：兩者半徑和。
func _behave(
	i: int, behavior: int, to_player: Vector2, distance_sq: float, touch: float, delta: float
) -> Vector2:
	var desired: Vector2 = _desired[i]
	var phase: int = phases[i]
	var timer: float = phase_timers[i] - delta
	phase_timers[i] = timer
	if phase == PHASE_COMMAND:
		if timer > 0.0:
			return phase_velocities[i]
		phases[i] = PHASE_IDLE
		phase = PHASE_IDLE
		phase_timers[i] = 0.0
		timer = 0.0
	var base: int = types[i] * PARAM_STRIDE
	var result: Vector2 = desired
	match behavior:
		BEHAVIOR_CHARGE:
			result = _behave_charge(i, base, phase, timer, desired, to_player, distance_sq)
		BEHAVIOR_HOP:
			result = _behave_hop(i, base, phase, timer, desired)
		BEHAVIOR_RANGED:
			# 身體表面的距離：太近就後退，在保持距離內就站著射。
			var gap: float = sqrt(distance_sq) - touch
			if gap < type_params[base + 1] and distance_sq > 0.0:
				result = -to_player.normalized() * (type_speed[types[i]] * speed_scale)
			elif gap < type_params[base]:
				result = Vector2.ZERO
		BEHAVIOR_FLYING:
			# 不看流場（流場會繞過障礙物），直線朝玩家飛。
			if desired != Vector2.ZERO and distance_sq > 0.0:
				result = to_player * (desired.length() / sqrt(distance_sq))
		BEHAVIOR_FLANK:
			# 離玩家遠時往側面偏（左右依識別碼的奇偶），越近偏得越少，到 flank_distance 以內直接衝。
			var reach: float = type_params[base]
			var distance: float = sqrt(distance_sq)
			if distance > reach and reach > 0.0:
				var weight: float = minf(1.0, (distance - reach) / reach)
				var side: float = 1.0 if uids[i] % 2 == 0 else -1.0
				result = desired.rotated(type_params[base + 1] * weight * side)
	return result


## 跳躍：以 hop_speed_multiplier 倍速走 hop_time 秒，停 hop_pause 秒，重複。
func _behave_hop(i: int, base: int, phase: int, timer: float, desired: Vector2) -> Vector2:
	if phase == PHASE_PAUSE:
		if timer > 0.0:
			return Vector2.ZERO
		phases[i] = PHASE_IDLE
		phase_timers[i] = type_params[base]
	elif timer <= 0.0:
		phases[i] = PHASE_PAUSE
		phase_timers[i] = type_params[base + 1]
		return Vector2.ZERO
	return desired * type_params[base + 2]


## 衝撞：一般時照常追；冷卻好了、離玩家夠近時停下預備，預備結束朝預備開始時的玩家方向直線衝刺。
func _behave_charge(
	i: int,
	base: int,
	phase: int,
	timer: float,
	desired: Vector2,
	to_player: Vector2,
	distance_sq: float
) -> Vector2:
	if phase == PHASE_WINDUP:
		if timer > 0.0:
			return Vector2.ZERO
		phases[i] = PHASE_DASH
		phase_timers[i] = type_params[base + 2]
		return phase_velocities[i]
	if phase == PHASE_DASH:
		if timer > 0.0:
			return phase_velocities[i]
		phases[i] = PHASE_IDLE
		phase_timers[i] = type_params[base + 4]
		return desired
	var reach: float = type_params[base]
	if timer <= 0.0 and distance_sq <= reach * reach and distance_sq > 0.0:
		phases[i] = PHASE_WINDUP
		phase_timers[i] = type_params[base + 1]
		phase_velocities[i] = (
			to_player.normalized() * (type_speed[types[i]] * speed_scale * type_params[base + 3])
		)
		return Vector2.ZERO
	return desired


## 頭目與災主的身體比空間雜湊格的一格還大，成對處理會漏掉，所以另外把重疊的一般怪推到核心距離外
## （WP3.5）。頭目很重：只推別隻、自己不動。場上沒有頭目時不做事。
func _push_from_big() -> void:
	var found: bool = false
	for i: int in count:
		if type_rank[types[i]] < RANK_MINIBOSS or hp[i] <= 0.0:
			continue
		found = true
		var center: Vector2 = positions[i]
		var radius: float = radii[i]
		for other: int in grid.query_circle(center, radius + max_radius):
			if other == i or other >= count:
				continue
			var reach: float = (radius + radii[other]) * _core_ratio
			var offset: Vector2 = positions[other] - center
			var distance_sq: float = offset.length_squared()
			if distance_sq >= reach * reach:
				continue
			var distance: float = sqrt(distance_sq)
			var normal: Vector2 = (
				offset / distance if distance > MIN_SEPARATION_DISTANCE else Vector2.RIGHT
			)
			positions[other] = center + normal * reach
	_has_big = found


## 把地圖的「需要檢查障礙物」格（無外圈）複製成與流場相同的格陣列，外圈一律要檢查。
func _build_near_obstacle(source: PackedByteArray) -> void:
	var size: Vector2i = map.grid_size()
	_near_obstacle.resize(flow.width * flow.height)
	_near_obstacle.fill(1)
	for y: int in size.y:
		var from: int = y * size.x
		var to: int = (y + 1) * flow.width + 1
		for x: int in size.x:
			_near_obstacle[to + x] = source[from + x]


static func _push_out_of_player(
	position: Vector2, player_position: Vector2, touch: float
) -> Vector2:
	var offset: Vector2 = position - player_position
	var distance: float = offset.length()
	if distance < MIN_SEPARATION_DISTANCE:
		return player_position + Vector2.RIGHT * touch
	return player_position + offset / distance * touch


## 移除死掉的怪：由後往前，把最後一隻搬到空位上。
func _flush_removals() -> void:
	if _dead.is_empty():
		return
	_dead.sort()
	for k: int in range(_dead.size() - 1, -1, -1):
		var index: int = _dead[k]
		var last: int = count - 1
		if index != last:
			positions[index] = positions[last]
			velocities[index] = velocities[last]
			_desired[index] = _desired[last]
			hp[index] = hp[last]
			types[index] = types[last]
			radii[index] = radii[last]
			flash_timers[index] = flash_timers[last]
			attack_timers[index] = attack_timers[last]
			offscreen_since[index] = offscreen_since[last]
			best_path[index] = best_path[last]
			progress_at[index] = progress_at[last]
			uids[index] = uids[last]
			phases[index] = phases[last]
			phase_timers[index] = phase_timers[last]
			phase_velocities[index] = phase_velocities[last]
			statuses.move(last, index)
		count = last
	_dead.clear()
