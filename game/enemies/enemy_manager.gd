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
##    - 軟碰撞（D-12）：上面兩條只在「核心」（身體半徑 × core_ratio）之間是硬的；
##      核心以外、身體以內的重疊只以 soft_separation_rate 慢慢推開。空地上的怪會散開，
##      包圍圈裡被後排擠壓時身體可以重疊到核心為止，所以同一圈站得下更多隻。
## 3. 逐隻移動（用第 2 步修正過的速度）、推出玩家身體與障礙物、攻擊，再決定下一步想走的方向：
##    看得到玩家就直線前進，否則沿流場。移動仍然走到貼著玩家才停；攻擊看距離不看有沒有貼到：
##    身體表面到玩家身體表面在該種怪的攻擊距離內、攻擊間隔到了、沒被控制、看得到玩家就打一下
##    （每隻怪各自有攻擊間隔），所以第二排也打得到。
## 4. 移除死掉的怪（把最後一隻搬到空位上），重建空間雜湊格。
## 因此在兩次 step 之間，索引是穩定的，空間雜湊格也與位置一致，可供技能查詢。
## 新生成的怪在第一次 step 決定方向、進入空間雜湊格，第二次 step 才開始移動。
## 移動方式（追擊以外）與技能在 abilities（EnemyAbilities）。
## 地形特性（MapHazards.attach 給 puddles、fog；沒有時 null）：puddle_haste 的怪在水坑裡（含算水坑的
## 死後泥坑 mud_pools）、fog_veil 的怪
## 在霧裡（FogPatches.covers）時，追擊的速度乘上各自的 speed_multiplier（只乘追擊，招式的移動指令不乘），
## fog_veil 在霧裡另外記在 veiled（EnemyView 畫成半透明）。只查有這兩個特性的種類。
## 命中次數制（hit_count > 0 的種類，金袋侏儒，M-47.3）：不看傷害，直擊每次扣 1 格、扣完就死；扣一格後
## hit_interval 秒內的直擊不算；持續傷害不算。HP 跟著剩下的格數等比例走（血條照用）。
## 顯示由 EnemyView 讀取本物件；本物件不依賴場景樹，可在 headless 測試中直接使用。

## HP 是 32 位元浮點數，夾在下限上的值可能比下限多一點點：HP ≤ 下限 × (1 + 這個比例) 都算停在下限上
## （BossController 換段也用這個判定，否則會卡在門檻上打不下去）。
const FLOOR_TOLERANCE: float = 1.0e-5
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
## 怪物階級：一般、菁英、頭目、災主（data/monsters/ 的 rank；沒寫時為一般）。
const RANK_NORMAL: int = 0
const RANK_ELITE: int = 1
const RANK_MINIBOSS: int = 2
const RANK_BOSS: int = 3
const RANK_IDS: PackedStringArray = ["normal", "elite", "miniboss", "boss"]
## 地形特性（type_terrain 的位元）。
const TERRAIN_PUDDLE: int = 1
const TERRAIN_FOG: int = 2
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
## 生成時定下的傷害倍率（接觸、射擊、招式都乘它；隨時間成長，頭目與災主是 1）。
var damage_scales: PackedFloat32Array = []
## 生成當下的 HP 倍率（這隻怪的最大 HP = 種類最大 HP × 它；地圖危險依此扣比例）。
var hp_scales: PackedFloat32Array = []
## 怪物種類的索引（對應 type_* 陣列）。
var types: PackedInt32Array = []
var radii: PackedFloat32Array = []
## 每隻怪的唯一識別碼（生成時遞增，永不重複）。索引在移除後會變，跨幀記住某隻怪（詠唱鎖定）要用這個。
var uids: PackedInt32Array = []
## 受擊閃白的剩餘時間（秒）。
var flash_timers: PackedFloat32Array = []
## 距離下一次能造成接觸傷害的時間（秒）。
var attack_timers: PackedFloat32Array = []
## 回收用的紀錄（由 EnemySpawner 讀寫；時間是生成器的時鐘，負值 = 還沒有紀錄）：
## 開始待在畫面外的時間、目前為止最短的路徑距離、上一次路徑距離縮短的時間。
## 放在這裡是因為移除怪物時索引會變，這些陣列要跟著其他陣列一起搬。
var offscreen_since: PackedFloat32Array = []
var best_path: PackedFloat32Array = []
var progress_at: PackedFloat32Array = []

## 各種怪的資料（索引 = 種類索引，順序同建構時傳入的清單）。
var type_ids: PackedStringArray = []
var type_speed: PackedFloat32Array = []
var type_radius: PackedFloat32Array = []
var type_max_hp: PackedFloat32Array = []
var type_damage: PackedFloat32Array = []
## 每一下之間的攻擊間隔（秒）；data/monsters/ 的 attack_interval，沒寫時用 enemies.contact_interval。
var type_attack_interval: PackedFloat32Array = []
## 攻擊距離：身體表面到玩家身體表面（D-12）；data/monsters/ 的 attack_range，
## 沒寫時用 enemies.default_attack_range（再沒有就用 contact_range）。
var type_attack_range: PackedFloat32Array = []
## 怪物階級（RANK_*，索敵優先順序用，S1.4-09）。
var type_rank: PackedInt32Array = []
## 受到玩家傷害的倍率（特性 armored；沒有時為 1）。
var type_damage_taken: PackedFloat32Array = []
## 推擠時的重量（半徑平方）：大隻的比較推不動。
var type_mass: PackedFloat32Array = []
## 地形特性（TERRAIN_* 的組合；沒有時 0）與各自的移速倍率（沒有時 1）。
var type_terrain: PackedByteArray = []
var type_puddle_haste: PackedFloat32Array = []
var type_fog_veil: PackedFloat32Array = []
## 各種怪的菁英版的種類索引（EliteRoster；沒有菁英版時為 NONE）。
var type_elite: PackedInt32Array = []
## 命中次數制：每種怪要打幾下（0 = 照 HP）、兩下之間的受擊間隔（秒）。
var type_hit_count: PackedInt32Array = []
var type_hit_interval: PackedFloat32Array = []
## 目前出現過的最大怪物半徑（範圍查詢與成對處理的粗篩用）。一開始是一般怪的最大半徑；
## 菁英比較大，生成第一隻時才調高（spawn），所以沒有菁英的戰鬥查詢範圍不受影響。
var max_radius: float = 0.0
## 受擊閃白的總時間（秒）。
var hit_flash_time: float = 0.0
## 生成時的 HP 與傷害倍率（生成導演依時間設定；之後生成的怪才適用）。
var hp_scale: float = 1.0
var damage_scale: float = 1.0
## 全體移速倍率（緩和期 ×0.6，S1.4-11）。
var speed_scale: float = 1.0
## 頭目與災主對障礙物的碰撞半徑上限（地圖的縫最窄 3.0，大隻的頭目也要走得過；
## balance 的 enemies.boss_wall_radius）。
var boss_wall_radius: float = 0.0
## 頭目的 HP 下限（唯一識別碼 → HP；BossController 設定）：damage 不會把 HP 打到這個值以下，
## 多出來的傷害作廢（階段門檻、換階段演出，03-formulas.md 第 29 節）。只在 HP 高於下限時夾，不會補血。
var hp_floors: Dictionary = {}
## 上一次 damage 被下限擋掉的傷害（沒擋時 0）。
var last_voided: float = 0.0
## 命中次數制的怪：唯一識別碼 → 還要打幾下、下一下最早何時算（abilities.clock）。
var hits_left: Dictionary[int, int] = {}
var hit_ready_at: Dictionary[int, float] = {}
## 命中次數制被打完最後一格的唯一識別碼（使用者取走後自己刪；despawn、清場不會進來）。
var hit_count_kills: PackedInt32Array = []

## 這一步對玩家造成的每一次接觸傷害（未經護甲與減傷的原始值）；每次 step 開頭清空。
var step_hits: PackedFloat32Array = []
## 與 step_hits 同索引：打出這一下的怪物種類、怪物索引（這一步內有效）。
var step_hit_types: PackedInt32Array = []
var step_hit_indices: PackedInt32Array = []
## 這一步遠程怪射出的投射物：出發點、怪物種類、傷害（Battle 交給 HostileProjectiles，朝玩家飛）。
var step_shots: PackedVector2Array = []
var step_shot_types: PackedInt32Array = []
var step_shot_damage: PackedFloat32Array = []
## 累計的接觸次數、接觸傷害、擊殺數。
var total_hits: int = 0
var total_contact_damage: float = 0.0
var total_kills: int = 0
## 上一次 step 各段的耗時（微秒），索引見 TIMING_*。
var timings: PackedInt32Array = []

var map: ArenaMap
## 地形特性用的水坑與霧（MapHazards.attach；頭目對戰暫停時水坑是 null）。
var puddles: Puddles = null
var fog: FogPatches = null
## 死後的泥坑（DeathFire.from_roster 給；沒有時 null）：算水坑的那幾灘也讓 puddle_haste 的怪提速。
## 倒數在 step 推進。
var mud_pools: MudPools = null
## 每隻：fog_veil 的怪這一步在霧裡（1）。
var veiled: PackedByteArray = []
## 異常狀態、移動方式與技能（同索引、同容量）。
var statuses: EnemyStatuses
var abilities: EnemyAbilities
var grid: SpatialHash
var flow: FlowField

## 這一步移除的怪（死亡或回收）的 uid；每次 step 開頭清空（Battle 用來取消它們的預警）。
var step_removed_uids: PackedInt32Array = []
## 推進過幾步（暫停、選卡時不變）：每幀重畫的一方用它判斷 step_* 是不是已經處理過。
var steps: int = 0
## 這一步移除的怪裡被擊殺的（回收、清場不算）：位置、種類、死前的速度；每次 step 開頭清空（EnemyVat 放屍體用）。
var step_deaths: PackedVector2Array = []
var step_death_types: PackedInt32Array = []
var step_death_velocities: PackedVector2Array = []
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
## 有沒有任何種類有地形特性（沒有時熱迴圈不看 type_terrain）。
var _any_terrain: bool = false
## 不必檢查攻擊視線的最大距離的平方：怪物所在的格子附近沒有障礙物（障礙物索引的餘裕是
## 最大半徑 + 一格）時，這個距離內的線段不可能穿過障礙物。
var _sight_free_sq: float = 0.0
## 每格是否可能碰到障礙物或地圖邊界；格陣列與 FlowField 相同（外圍多一圈，一律為 1）。
var _near_obstacle: PackedByteArray = []
var _dead: PackedInt32Array = []
## 每隻：是不是被打死的（_dead 裡回收的是 0）。
var _killed: PackedByteArray = []
var _next_uid: int = 0
## 場上可能有頭目或災主（生成時設定；推開小怪時掃一遍，找不到就清掉）。
var _has_big: bool = false


## monsters：data/monsters/ 的怪物清單；config：平衡區段 的 "enemies" 區段；
## status_config：平衡區段 的 "statuses" 區段（沒給時持續傷害與擊退不生效）。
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
		type_damage_taken.append(float(monster.get(MonsterAbilities.KEY_DAMAGE_TAKEN, 1.0)))
		type_mass.append(radius * radius)
		var terrain: int = 0
		if monster.has(MonsterAbilities.KEY_PUDDLE_HASTE):
			terrain |= TERRAIN_PUDDLE
		if monster.has(MonsterAbilities.KEY_FOG_VEIL):
			terrain |= TERRAIN_FOG
		type_terrain.append(terrain)
		type_puddle_haste.append(float(monster.get(MonsterAbilities.KEY_PUDDLE_HASTE, 1.0)))
		type_fog_veil.append(float(monster.get(MonsterAbilities.KEY_FOG_VEIL, 1.0)))
		_any_terrain = _any_terrain or terrain != 0
		type_elite.append(NONE)
		type_hit_count.append(maxi(0, int(monster.get(MonsterAbilities.KEY_HIT_COUNT, 0))))
		type_hit_interval.append(float(monster.get(MonsterAbilities.KEY_HIT_INTERVAL, 0.0)))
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
	# 沒寫的欄位取「沒有軟碰撞」的值：核心 = 身體、沒有弱推力、攻擊距離 = 停下的距離。
	_core_ratio = float(config.get("core_ratio", 1.0))
	_soft_rate = float(config.get("soft_separation_rate", 0.0))
	abilities = EnemyAbilities.new(monsters, capacity, config)
	var default_range: float = float(config.get("default_attack_range", _contact_range))
	for type_index: int in monsters.size():
		var monster: Dictionary = monsters[type_index]
		type_attack_interval.append(float(monster.get("attack_interval", _contact_interval)))
		# 會射擊的怪：攻擊距離是射擊技能的 range。
		var reach: float = float(monster.get("attack_range", default_range))
		if abilities.type_shot_slot[type_index] != EnemyAbilities.NONE:
			reach = abilities.shot_param(type_index, EnemyAbilities.SHOT_RANGE)
		type_attack_range.append(reach)
	hit_flash_time = float(config.get("hit_flash_time", 0.0))
	boss_wall_radius = float(config.get("boss_wall_radius", _base_radius))
	positions.resize(capacity)
	velocities.resize(capacity)
	_desired.resize(capacity)
	_blockers.resize(capacity)
	hp.resize(capacity)
	damage_scales.resize(capacity)
	hp_scales.resize(capacity)
	types.resize(capacity)
	radii.resize(capacity)
	flash_timers.resize(capacity)
	attack_timers.resize(capacity)
	offscreen_since.resize(capacity)
	best_path.resize(capacity)
	progress_at.resize(capacity)
	uids.resize(capacity)
	veiled.resize(capacity)
	_killed.resize(capacity)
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
	damage_scales[index] = damage_scale
	hp_scales[index] = hp_scale
	types[index] = type_index
	radii[index] = radius
	max_radius = maxf(max_radius, radius)
	flash_timers[index] = 0.0
	attack_timers[index] = 0.0
	veiled[index] = 0
	_next_uid += 1
	uids[index] = _next_uid
	statuses.reset(index)
	_reset_recycle(index)
	abilities.reset(index)
	if type_hit_count[type_index] > 0:
		hits_left[_next_uid] = type_hit_count[type_index]
		hit_ready_at[_next_uid] = -INF
	if type_rank[type_index] >= RANK_MINIBOSS:
		_has_big = true
	count += 1
	return index


## 把一隻活著的怪搬到 position（回收）：保留 HP、種類與識別碼，清掉速度、異常狀態、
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
	abilities.reset(index)


## 讓一隻怪照 velocity（單位／秒）走 duration 秒（預警招式的預備、衝鋒、撲擊）。
## velocity 為零 = 原地停住。期間仍會攻擊、被推擠與受控制（緩速會打折）。
## 只對 abilities.type_active 的種類有效（追擊又沒有技能的怪，熱迴圈不看階段）。
func command(index: int, velocity: Vector2, duration: float) -> void:
	if not is_alive(index):
		return
	abilities.command(index, velocity, duration)
	_desired[index] = velocity


## 難度倍率（S1.8-02）：所有種類的 HP、傷害、移速乘上倍率。建立後、生成任何怪之前呼叫一次。
## speed_curve：移速乘完倍率後再過的曲線（平衡區段 curves.enemy_speed，SX-50；空的 = 不限）。
func scale_types(
	hp_multiplier: float,
	damage_multiplier: float,
	speed_multiplier: float,
	speed_curve: Dictionary = {}
) -> void:
	for type_index: int in type_ids.size():
		type_max_hp[type_index] *= hp_multiplier
		type_damage[type_index] *= damage_multiplier
		type_speed[type_index] *= speed_multiplier
		if not speed_curve.is_empty():
			type_speed[type_index] = Curves.apply(speed_curve, type_speed[type_index])


func _reset_recycle(index: int) -> void:
	offscreen_since[index] = -1.0
	best_path[index] = INF
	progress_at[index] = -1.0


## 移除所有怪物。
func clear() -> void:
	count = 0
	hits_left.clear()
	hit_ready_at.clear()
	hit_count_kills.clear()
	max_radius = _base_radius
	_dead.clear()
	_killed.fill(0)
	hp_floors.clear()
	grid.rebuild(positions, 0)


## 讓一隻活著的怪消失（不算擊殺、不掉落；下一次 step 才真正移除）。
func despawn(index: int) -> void:
	if not is_alive(index):
		return
	hp[index] = 0.0
	_dead.append(index)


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


## 對一隻怪造成傷害並觸發受擊閃白；回傳這一下是否把它打死。被 hp_floors 擋掉的部分記在 last_voided。
## 死掉的怪在下一次 step 才真正移除，在那之前索引不變。direct：直擊（持續傷害是 false；命中次數制用）。
func damage(index: int, amount: float, direct: bool = true) -> bool:
	last_voided = 0.0
	if not is_alive(index):
		return false
	if not hits_left.is_empty() and hits_left.has(uids[index]):
		return _count_hit(index, amount, direct)
	flash_timers[index] = hit_flash_time
	if not hp_floors.is_empty():
		var floor_hp: float = float(hp_floors.get(uids[index], 0.0))
		if floor_hp > 0.0 and hp[index] - amount < floor_hp:
			var room: float = hp[index] - floor_hp
			if room <= floor_hp * FLOOR_TOLERANCE:
				room = 0.0
			last_voided = amount - room
			hp[index] = minf(hp[index], floor_hp)
			return false
	hp[index] -= amount
	if hp[index] > 0.0:
		return false
	_dead.append(index)
	_killed[index] = 1
	total_kills += 1
	return true


## 命中次數制的一下（見檔頭）：不算的那一下整個作廢（last_voided = amount）。
func _count_hit(index: int, amount: float, direct: bool) -> bool:
	var uid: int = uids[index]
	if not direct or abilities.clock < hit_ready_at[uid]:
		last_voided = amount
		return false
	flash_timers[index] = hit_flash_time
	var type_index: int = types[index]
	var left: int = hits_left[uid] - 1
	hits_left[uid] = left
	hit_ready_at[uid] = abilities.clock + type_hit_interval[type_index]
	var full: float = type_max_hp[type_index] * hp_scales[index]
	hp[index] = full * float(left) / float(type_hit_count[type_index])
	if left > 0:
		return false
	hp[index] = 0.0
	_dead.append(index)
	_killed[index] = 1
	total_kills += 1
	hit_count_kills.append(uid)
	return true


## 身體與「center 為圓心、radius 為半徑的圓」重疊的所有活著的怪物索引。
## 鑽在地下與隱形中的怪（abilities.hidden）不算：打不到、不會被選為目標。
func query_circle(center: Vector2, radius: float) -> PackedInt32Array:
	var result: PackedInt32Array = []
	var hidden: PackedByteArray = abilities.hidden
	for index: int in grid.query_circle(center, radius + max_radius):
		if index >= count or hp[index] <= 0.0 or hidden[index] != 0:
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
	var hidden: PackedByteArray = abilities.hidden
	for index: int in grid.query_circle(middle, half.length() + radius + max_radius):
		if index >= count or hp[index] <= 0.0 or hidden[index] != 0:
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
	step_shot_damage.clear()
	step_removed_uids.clear()
	step_deaths.clear()
	step_death_types.clear()
	step_death_velocities.clear()
	if delta <= 0.0:
		return
	steps += 1
	var started: int = Time.get_ticks_usec()
	if mud_pools != null:
		mud_pools.step(delta)
	flow.advance(player_position, delta)
	var after_flow: int = Time.get_ticks_usec()
	_resolve_pairs(delta)
	if _has_big:
		_push_from_big()
	var after_pairs: int = Time.get_ticks_usec()
	abilities.clock += delta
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
	var active: PackedByteArray = abilities.type_active
	var sleepy: PackedByteArray = abilities.type_sleepy
	var reach_sq: PackedFloat64Array = abilities.type_reach_sq
	var ability_clock: float = abilities.clock
	var shooters: PackedInt32Array = abilities.type_shot_slot
	var walls: PackedByteArray = abilities.type_wall
	var chase_scale: float = speed_scale
	var terrain_on: bool = _any_terrain and (puddles != null or fog != null or mud_pools != null)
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
		var chase_speed: float = type_speed[type_index] * chase_scale
		if terrain_on and type_terrain[type_index] != 0:
			chase_speed *= _terrain_factor(i, type_index, position)
		if distance_sq > stop * stop:
			var code: int = codes[cell]
			var direction: Vector2 = (
				directions[code - first_direction]
				if code >= first_direction
				else to_player / sqrt(distance_sq)
			)
			_desired[i] = direction * chase_speed
		else:
			# 貼到玩家：停下來。
			_desired[i] = Vector2.ZERO
			if distance_sq < touch * touch:
				position = _push_out_of_player(position, player_position, touch)
		# 一般階段的追擊怪，技能都在冷卻或玩家在技能範圍外時，behave 的結果就是追擊的速度。
		if (
			active[type_index] != 0
			and not (
				sleepy[type_index] != 0
				and abilities.phases[i] == EnemyAbilities.PHASE_IDLE
				and (distance_sq > reach_sq[type_index] or abilities.wake_at[i] > ability_clock)
			)
		):
			_desired[i] = abilities.behave(
				i,
				type_index,
				_desired[i],
				to_player,
				touch,
				delta,
				type_speed[type_index] * chase_scale,
				uids[i],
				can_act
			)
		# 攻擊看距離、不看有沒有貼到（D-12）：第二排也打得到。間隔到了、沒被控制、看得到玩家才打；
		# 附近沒有障礙物而且距離不遠時，中間不可能隔著牆，不必檢查視線。
		if (
			distance_sq <= attack_reach * attack_reach
			and attack_timers[i] <= 0.0
			and hp[i] > 0.0
			and type_damage[type_index] > 0.0
			and can_act
			and abilities.hidden[i] == 0
			and (
				(_near_obstacle[cell] == 0 and distance_sq <= _sight_free_sq)
				or map.line_of_sight(position, player_position)
			)
		):
			attack_timers[i] = type_attack_interval[type_index]
			if shooters[type_index] != EnemyAbilities.NONE:
				step_shots.append(position)
				step_shot_types.append(type_index)
				step_shot_damage.append(
					(
						type_damage[type_index]
						* damage_scales[i]
						* DotEffects.enemy_damage_factor(self, i)
					)
				)
			else:
				var hit: float = (
					type_damage[type_index]
					* damage_scales[i]
					* DotEffects.enemy_damage_factor(self, i)
				)
				step_hits.append(hit)
				step_hit_types.append(type_index)
				step_hit_indices.append(i)
				total_hits += 1
				total_contact_damage += hit
		var wall: int = walls[type_index]
		if wall == EnemyAbilities.WALL_NORMAL:
			if _near_obstacle[cell] != 0:
				position = map.resolve_circle_indexed(position, minf(radius, wall_radius))
		elif wall == EnemyAbilities.WALL_FLYING:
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


## 有地形特性的怪站在 position 時追擊速度的倍率，順便記下 veiled[i]（fog_veil 在霧裡）。
func _terrain_factor(i: int, type_index: int, position: Vector2) -> float:
	var terrain: int = type_terrain[type_index]
	var factor: float = 1.0
	if (
		(terrain & TERRAIN_PUDDLE) != 0
		and (
			(puddles != null and puddles.contains(position))
			or (mud_pools != null and mud_pools.in_puddle(position))
		)
	):
		factor *= type_puddle_haste[type_index]
	var in_fog: bool = (terrain & TERRAIN_FOG) != 0 and fog != null and fog.covers(position)
	if in_fog:
		factor *= type_fog_veil[type_index]
	veiled[i] = 1 if in_fog else 0
	return factor


## 頭目與災主的身體比空間雜湊格的一格還大，成對處理會漏掉，所以另外把重疊的一般怪推到核心距離外
## 。頭目很重：只推別隻、自己不動。場上沒有頭目時不做事。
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
		step_removed_uids.append(uids[index])
		if _killed[index] != 0:
			_killed[index] = 0
			step_deaths.append(positions[index])
			step_death_types.append(types[index])
			step_death_velocities.append(velocities[index])
		if not hp_floors.is_empty():
			hp_floors.erase(uids[index])
		if not hits_left.is_empty():
			hits_left.erase(uids[index])
			hit_ready_at.erase(uids[index])
		if statuses.full_pending > 0:
			for kind: int in EnemyStatuses.DOT_KINDS:
				statuses.clear_full(index * EnemyStatuses.DOT_KINDS + kind)
		if index != last:
			positions[index] = positions[last]
			velocities[index] = velocities[last]
			_desired[index] = _desired[last]
			hp[index] = hp[last]
			damage_scales[index] = damage_scales[last]
			hp_scales[index] = hp_scales[last]
			types[index] = types[last]
			radii[index] = radii[last]
			flash_timers[index] = flash_timers[last]
			attack_timers[index] = attack_timers[last]
			offscreen_since[index] = offscreen_since[last]
			best_path[index] = best_path[last]
			progress_at[index] = progress_at[last]
			uids[index] = uids[last]
			veiled[index] = veiled[last]
			statuses.move(last, index)
			abilities.move(last, index)
		count = last
	_dead.clear()
