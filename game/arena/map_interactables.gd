class_name MapInteractables
extends RefCounted
## 場地互動物件（M-46、SX-46；03-formulas.md 第 31 節）：地圖檔 interactables 的戰術機關（hazard_prop）與
## 可破壞資源物（breakable_loot）。自己管物件（陣列），不進 EnemyManager，自動索敵選不到（普攻只有射程內
## 沒有怪時才會打資源物，見 BasicAttack；機關只會被順帶打到）。不擋路、不依賴場景樹。共用規則在平衡區段
## interactables。
## - 開局放好（place，用自己的亂數）：每種物件擲 spawn_count 個，有 cluster 的一群一群放（群中心照間距、
##   群內在 cluster_spread 內）；界內、不壓障礙物、從出生點走得到、不在礦車軌道上（BrazierLayout.spot_ok），
##   離出生點至少 spawn_distance、和其他群至少 min_spacing（放不下逐步放寬到 spacing_floor）。
## - 受擊：玩家的攻擊在算怪物的同一個地方另外呼叫 hit_circle／hit_line／hit_arc／hit_entering；怪物的攻擊在 step
##   裡查（結算的預警範圍、衝刺中的怪）。同一個來源在同一步對同一個物件最多算一下。
## - 打滿 hit_count 下就觸發；打了一下而且有 telegraph_sec 時進入預備（HazardField 加一個紅色的預告圈：
##   ThreatView 畫、bot 會躲；傷害由這裡結算），倒數完也觸發。觸發的先排隊，下一次 step 開頭一起引爆
##   （效果在 InteractableEffects；玩家的攻擊在 step 之後，統一晚一步），那一步的清單在 step_triggered；
##   one_shot 消失，respawn 進入充能，respawn_sec 秒後重新出現。
## - 連鎖（chain_trigger）：引爆時效果半徑內同一種、完好或預備中的物件在 chain_delay 秒後引爆。
## - 暫停（set_paused；頭目對戰用）：物件全部藏起來、打不到、計時停住，恢復後照原本的狀態繼續。

const KEY_SECTION: String = "interactables"
const ID_PREFIX: String = "ia_"
## 離玩家這麼遠以內的物件才檢查命中（公尺；比所有攻擊的射程與鏡頭範圍都大）。
const ACTIVE_RANGE: float = 40.0
## 投射物查物件的格子大小與邊距（公尺）：一步的位移加投射物半徑不超過邊距時只查起點那一格。
const CELL: float = 4.0
const CELL_MARGIN: float = 2.0
const KIND_HAZARD: String = "hazard_prop"
const KIND_LOOT: String = "breakable_loot"
const KINDS: PackedStringArray = ["hazard_prop", "breakable_loot"]
const LIFE_ONE_SHOT: String = "one_shot"
const LIFE_RESPAWN: String = "respawn"
const LIFECYCLES: PackedStringArray = ["one_shot", "respawn"]
const STATE_IDLE: int = 0
const STATE_ARMED: int = 1
const STATE_CHARGING: int = 2
const STATE_GONE: int = 3
const SEED_OFFSET: int = 90127
## 怪物攻擊的來源 ID（預警範圍、衝刺）。
const SOURCE_MONSTER: String = "monster"
const SOURCE_DASH: String = "monster_dash"

## 種類（地圖檔的一項一種）。
var type_ids: PackedStringArray = []
var type_specs: Array[Dictionary] = []
## 是不是可破壞資源物。
var type_loot: PackedByteArray = []
var type_hit_count: PackedInt32Array = []
var type_telegraph: PackedFloat32Array = []
var type_respawn: PackedFloat32Array = []
var type_body: PackedFloat32Array = []
var type_one_shot: PackedByteArray = []
## 每個物件：位置、種類、狀態、已挨幾下、倒數（預備或充能）。
var positions: PackedVector2Array = []
var types: PackedInt32Array = []
var states: PackedInt32Array = []
var hits: PackedInt32Array = []
var timers: PackedFloat32Array = []
## 這一步引爆的物件（見檔頭）。
var step_triggered: PackedInt32Array = []
## 引爆效果與持續區。
var effects: InteractableEffects
## 預告圈畫在這裡（attach 給 battle.hazards；null 時不畫）。
var hazards: HazardField = null
## 資源物的掉落與補充。
var loot: InteractableLoot
## 擺放、掉落、補充用的亂數（attach 給）。
var rng: Rng = Rng.new(0)
## 累計：挨打、觸發的次數（測試與報告用）。
var total_hits: int = 0
var total_triggered: int = 0
var paused: bool = false
## 投射物查物件用的格子（CELL 公尺）：格 → 身體外 CELL_MARGIN 內碰得到這一格的物件（不拿掉消失的）。
## ProjectileManager 每顆先直接查這裡，絕大多數的格子沒有物件，省下一次函式呼叫。
var cells: Dictionary[Vector2i, PackedInt32Array] = {}

var _config: Dictionary = {}
## 這一步已經算過的（物件, 來源）。
var _struck: Dictionary[String, bool] = {}
var _max_body: float = 0.0
## 玩家 ACTIVE_RANGE 公尺內的物件（每次 step 重算，新放的直接加入）：命中檢查只看這些。
var _near: PackedInt32Array = []
## 地圖與可達格、軌道（place 記下來，補充時用）。
var _map: ArenaMap = null
var _reached: PackedByteArray = []
var _rails: RailNetwork = null
## 觸發、等下一次 step 引爆的物件。
var _pending: PackedInt32Array = []
## 物件 → 它的預告圈。
var _previews: Dictionary[int, HazardField.Hazard] = {}


## entries：地圖檔的 interactables；config：平衡區段 interactables。
func _init(entries: Array, config: Dictionary) -> void:
	_config = config
	effects = InteractableEffects.new(config)
	var loot_config: Variant = config.get(InteractableLoot.KEY_SECTION, {})
	loot = InteractableLoot.new(loot_config if loot_config is Dictionary else {})
	for value: Variant in entries:
		if not value is Dictionary:
			continue
		var spec: Dictionary = value
		type_ids.append(str(spec.get("id", "")))
		type_specs.append(spec)
		type_hit_count.append(maxi(1, int(spec.get("hit_count", 1))))
		type_telegraph.append(maxf(0.0, float(spec.get("telegraph_sec", 0.0))))
		type_respawn.append(maxf(0.0, float(spec.get("respawn_sec", 0.0))))
		var body: float = maxf(0.0, float(spec.get("body_radius", 0.0)))
		type_body.append(body)
		_max_body = maxf(_max_body, body)
		type_loot.append(1 if str(spec.get("kind", "")) == KIND_LOOT else 0)
		type_one_shot.append(1 if str(spec.get("lifecycle", "")) != LIFE_RESPAWN else 0)


## 依地圖檔給 battle 建立並放好物件（地圖沒有 interactables 時 battle.interactables 維持 null）。
## 在玩家就位之後呼叫。普攻與投射物也接上（打得到物件）。
static func attach(battle: Battle, map_data: Dictionary) -> void:
	var entries: Variant = map_data.get(KEY_SECTION, [])
	if not entries is Array or (entries as Array).is_empty():
		return
	var manager: MapInteractables = MapInteractables.new(
		entries, GameData.get_balance_section(KEY_SECTION)
	)
	manager.rng = Rng.new(battle.rng.seed + SEED_OFFSET)
	manager.place(battle.map, battle.map.spawn, manager.rng)
	manager.hazards = battle.hazards
	battle.interactables = manager
	battle.attack.interactables = manager
	battle.projectiles.interactables = manager


## 開局放物件（見檔頭）。
func place(map: ArenaMap, spawn: Vector2, with_rng: Rng) -> void:
	_map = map
	_reached = BrazierLayout.reachable_cells(map, _max_body, spawn)
	_rails = RailNetwork.from_tiles(map.tiles)
	var centers: PackedVector2Array = []
	for type: int in type_ids.size():
		var spec: Dictionary = type_specs[type]
		var amount: int = _roll_range(spec.get("spawn_count", [0, 0]), with_rng)
		var placed: int = 0
		while placed < amount:
			var group: int = mini(
				amount - placed, maxi(1, _roll_range(spec.get("cluster", [1, 1]), with_rng))
			)
			var center: Vector2 = _find_spot(centers, with_rng)
			if not center.is_finite():
				break
			centers.append(center)
			placed += _place_group(center, type, group, with_rng)


## 補 amount 個資源物（種類均勻）：離完好的物件照擺放的間距，落點還要通過 allowed。
## 回傳補了幾個。
func add_loot(amount: int, allowed: Callable) -> int:
	var kinds: PackedInt32Array = []
	for type: int in type_ids.size():
		if type_loot[type] != 0:
			kinds.append(type)
	if kinds.is_empty() or _map == null:
		return 0
	var taken: PackedVector2Array = []
	for k: int in count():
		if states[k] != STATE_GONE:
			taken.append(positions[k])
	var added: int = 0
	for n: int in amount:
		var point: Vector2 = _find_spot(taken, rng, allowed)
		if not point.is_finite():
			break
		taken.append(point)
		_add(point, kinds[rng.randi_range(0, kinds.size() - 1)])
		added += 1
	return added


## 完好的資源物有幾個。
func live_loot() -> int:
	var total: int = 0
	for k: int in count():
		if type_loot[types[k]] != 0 and states[k] != STATE_GONE:
			total += 1
	return total


## 一個合法的落點（離 taken 至少 min_spacing，放不下逐步放寬；allowed 有給時也要通過）；沒有時 Vector2.INF。
func _find_spot(
	taken: PackedVector2Array, with_rng: Rng, allowed: Callable = Callable()
) -> Vector2:
	var clearance: float = float(_config.get("clearance", 1.0))
	var spacing: float = float(_config.get("min_spacing", 0.0))
	var lowest: float = minf(spacing, float(_config.get("spacing_floor", spacing)))
	var step_size: float = maxf(0.1, float(_config.get("spacing_step", 1.0)))
	while true:
		var ok: Callable = func(point: Vector2) -> bool:
			return (
				(not allowed.is_valid() or bool(allowed.call(point)))
				and not _near_any(taken, point, spacing)
				and BrazierLayout.spot_ok(_map, _reached, _rails, point, clearance)
			)
		var found: PackedVector2Array = BrazierLayout.place(
			_map.bounds, _map.spawn, 1, _place_config(), ok, with_rng
		)
		if not found.is_empty():
			return found[0]
		if spacing <= lowest:
			break
		spacing = maxf(lowest, spacing - step_size)
	return Vector2.INF


## 給 BrazierLayout.place 的設定：間距由 _find_spot 自己放寬，這裡只給離出生點與嘗試次數。
func _place_config() -> Dictionary:
	return {
		"spawn_distance": _config.get("spawn_distance", 0.0),
		"placement_attempts": _config.get("placement_attempts", 1),
	}


## 在 center 周圍放一群（第一個在中心），回傳放了幾個。
func _place_group(center: Vector2, type: int, group: int, with_rng: Rng) -> int:
	_add(center, type)
	var members: PackedVector2Array = [center]
	var spread: float = float(_config.get("cluster_spread", 0.0))
	var gap: float = float(_config.get("cluster_gap", 0.0))
	var clearance: float = float(_config.get("clearance", 1.0))
	for k: int in group - 1:
		for attempt: int in maxi(1, int(_config.get("cluster_attempts", 1))):
			var point: Vector2 = (
				center
				+ Vector2.from_angle(with_rng.randf() * TAU) * with_rng.randf_range(gap, spread)
			)
			if (
				BrazierLayout.spot_ok(_map, _reached, _rails, point, clearance)
				and not _near_any(members, point, gap)
			):
				_add(point, type)
				members.append(point)
				break
	return members.size()


func _add(point: Vector2, type: int) -> void:
	positions.append(point)
	types.append(type)
	states.append(STATE_IDLE)
	hits.append(0)
	timers.append(0.0)
	_near.append(positions.size() - 1)
	var reach: Vector2 = Vector2.ONE * (type_body[type] + CELL_MARGIN)
	var low: Vector2i = Vector2i(((point - reach) / CELL).floor())
	var high: Vector2i = Vector2i(((point + reach) / CELL).floor())
	for x: int in range(low.x, high.x + 1):
		for y: int in range(low.y, high.y + 1):
			var cell: Vector2i = Vector2i(x, y)
			var members: PackedInt32Array = cells.get(cell, PackedInt32Array())
			members.append(positions.size() - 1)
			cells[cell] = members


## 物件數（含消失的）。
func count() -> int:
	return positions.size()


## 看得到、打得到（沒消失、沒在充能、沒暫停）。
func is_live(k: int) -> bool:
	return not paused and (states[k] == STATE_IDLE or states[k] == STATE_ARMED)


## 效果半徑。
func effect_radius(k: int) -> float:
	return float(type_specs[types[k]].get("radius", 0.0))


## 身體半徑。
func body_radius(k: int) -> float:
	return type_body[types[k]]


## 這個物件的資料（地圖檔的那一項）。
func spec(k: int) -> Dictionary:
	return type_specs[types[k]]


## 暫停時預告圈、排隊中的引爆與持續區一起拿掉（預備中的恢復後照倒數，不再畫圈）。
func set_paused(on: bool) -> void:
	paused = on
	if on:
		for k: int in _previews.keys():
			_drop_preview(k)
		_pending.clear()
		effects.clear()


## 全部拿掉（測試與情境用）。
func clear() -> void:
	for k: int in count():
		states[k] = STATE_GONE
	set_paused(paused)


## 離 point 最近、身體在 reach 內、種類是 kind 的活物件（普攻沒有怪可打時找資源物）；沒有時 -1。
func nearest(point: Vector2, reach: float, kind: String) -> int:
	var best: int = -1
	var best_gap: float = INF
	for k: int in _near:
		if not is_live(k) or str(type_specs[types[k]].get("kind", "")) != kind:
			continue
		var gap: float = positions[k].distance_to(point) - type_body[types[k]]
		if gap <= reach and gap < best_gap:
			best = k
			best_gap = gap
	return best


## 圓形範圍（中心 center、半徑 radius）碰到身體的活物件各挨一下。
func hit_circle(center: Vector2, radius: float, source: String) -> void:
	for k: int in _near:
		if is_live(k):
			var reach: float = radius + type_body[types[k]]
			if positions[k].distance_squared_to(center) <= reach * reach:
				strike(k, source)


## 線段 from–to（加上半寬 half_width）碰到身體的活物件各挨一下。
func hit_line(from: Vector2, to: Vector2, half_width: float, source: String) -> void:
	for k: int in _near:
		if is_live(k):
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(positions[k], from, to)
			var reach: float = half_width + type_body[types[k]]
			if closest.distance_squared_to(positions[k]) <= reach * reach:
				strike(k, source)


## 扇形（圓心 center、朝 aim、半徑 radius、半角 half_angle）碰到身體的活物件各挨一下（同 ArcShape：
## 身體一部分進入就算，貼著圓心的不論方向都算）。
func hit_arc(
	center: Vector2, radius: float, aim: Vector2, half_angle: float, pad: float, source: String
) -> void:
	for k: int in _near:
		if not is_live(k):
			continue
		var offset: Vector2 = positions[k] - center
		var distance: float = offset.length()
		var body: float = type_body[types[k]]
		if distance > radius + body:
			continue
		if distance <= body + pad:
			strike(k, source)
			continue
		var spread: float = asin(minf(1.0, body / distance))
		if absf(aim.angle_to(offset)) <= half_angle + spread:
			strike(k, source)


## 普攻的揮砍：以玩家為圓心、朝 aim、半徑 reach 的扇形（半角取 melee_half_arc_deg 與橫掃半角的大者）。
func hit_swing(
	center: Vector2, pad: float, aim: Vector2, reach: float, cleave_half_arc: float, source: String
) -> void:
	var half: float = maxf(
		deg_to_rad(float(_config.get("melee_half_arc_deg", 0.0))), cleave_half_arc
	)
	hit_arc(center, reach, aim, half, pad, source)


## 投射物：這一步從 from 飛到 to（半徑 radius），起點在身體外、線段碰到身體時才算（穿過去的那幾步不重複算；
## 資源物一下就碎，貼著它射出的也算）。
## 物件不會擋下或消耗投射物。
func hit_entering(from: Vector2, to: Vector2, radius: float, source: String) -> void:
	var candidates: PackedInt32Array = _near
	if absf(to.x - from.x) + absf(to.y - from.y) + radius <= CELL_MARGIN:
		var cell: Vector2i = Vector2i((from / CELL).floor())
		if not cells.has(cell):
			return
		candidates = cells[cell]
	for k: int in candidates:
		if not is_live(k):
			continue
		var reach: float = radius + type_body[types[k]]
		if positions[k].distance_squared_to(from) <= reach * reach and type_loot[types[k]] == 0:
			continue
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(positions[k], from, to)
		if closest.distance_squared_to(positions[k]) <= reach * reach:
			strike(k, source)


## 物件 k 挨一下（同一個來源在同一步只算一下）。打滿 hit_count 下就觸發；第一下有預備時間時開始倒數。
func strike(k: int, source: String) -> void:
	if not is_live(k):
		return
	var key: String = "%d|%s" % [k, source]
	if _struck.has(key):
		return
	_struck[key] = true
	total_hits += 1
	hits[k] += 1
	var type: int = types[k]
	if hits[k] >= type_hit_count[type]:
		_trigger(k)
	elif states[k] == STATE_IDLE and type_telegraph[type] > 0.0:
		_arm(k, type_telegraph[type])


## 進入預備：timer 秒後引爆，畫預告圈。
func _arm(k: int, timer: float) -> void:
	states[k] = STATE_ARMED
	timers[k] = timer
	_drop_preview(k)
	if hazards == null:
		return
	var spec: Dictionary = type_specs[types[k]]
	var preview: HazardField.Hazard = hazards.add_circle(
		positions[k], float(spec.get("radius", 0.0)), timer, 0.0
	)
	# 傷害 0、比例 > 0：畫成紅色、bot 會躲，HazardField 不結算（同落石）。
	var player: Dictionary = spec.get(InteractableEffects.KEY_PLAYER, {})
	preview.percent = maxf(float(player.get("max_hp_ratio", 0.0)), 0.001)
	_previews[k] = preview


## 拿掉物件 k 的預告圈（已結算的照 HazardField 自己移除）。
func _drop_preview(k: int) -> void:
	if not _previews.has(k):
		return
	var preview: HazardField.Hazard = _previews[k]
	_previews.erase(k)
	if not preview.resolved:
		preview.resolved = true
		preview.elapsed = preview.windup + HazardField.LINGER


## ID 是不是場地互動物件的（傷害統計的來源、名稱用）。
static func is_prop_id(id: String) -> bool:
	return id.begins_with(ID_PREFIX)


## 物件名稱的翻譯鍵（地圖檔的 name）。
static func name_key(id: String) -> String:
	return "INTERACTABLE_%s_NAME" % id.to_upper()


## 前進一步（view：玩家這一步的邏輯視野，補充資源物用）：引爆排隊的、打碎資源物、清掉這一步的紀錄、持續區、怪物的攻擊打物件、預備倒數到了觸發、充能完的重新出現。
func step(battle: Battle, delta: float, view: ViewFrame) -> void:
	step_triggered = _pending.duplicate()
	_pending.clear()
	_struck.clear()
	effects.begin_step()
	_refresh_near(battle.motor.position)
	if paused:
		return
	for k: int in step_triggered:
		if type_loot[types[k]] != 0:
			loot.smash(battle, self, k)
			continue
		effects.detonate(battle, self, k)
		if bool(type_specs[types[k]].get("chain_trigger", false)):
			_chain(k)
	effects.step(battle, self, delta)
	loot.step(self, view, delta)
	_monster_hits(battle)
	for k: int in count():
		match states[k]:
			STATE_ARMED:
				timers[k] -= delta
				if timers[k] <= 0.0:
					_trigger(k)
			STATE_CHARGING:
				timers[k] -= delta
				if timers[k] <= 0.0:
					states[k] = STATE_IDLE
					hits[k] = 0


func _refresh_near(center: Vector2) -> void:
	_near.clear()
	for k: int in count():
		if (
			states[k] != STATE_GONE
			and positions[k].distance_squared_to(center) <= ACTIVE_RANGE * ACTIVE_RANGE
		):
			_near.append(k)


## 怪物的攻擊：這一步結算、有傷害的預警範圍（頭目與一般怪的招式、陣亡爆燃）與衝刺中的怪。
func _monster_hits(battle: Battle) -> void:
	var resolved: Array[HazardField.Hazard] = battle.hazards.step_resolved
	for h: int in resolved.size():
		var hazard: HazardField.Hazard = resolved[h]
		for k: int in _near:
			if is_live(k) and hazard.touches(positions[k], type_body[types[k]]):
				strike(k, "%s#%d" % [SOURCE_MONSTER, h])
	if _near.is_empty():
		return
	# 衝刺中的怪很少：先挑出來再對物件查距離。
	var enemies: EnemyManager = battle.enemies
	var phases: PackedInt32Array = enemies.abilities.phases
	for index: int in enemies.count:
		if phases[index] != EnemyAbilities.PHASE_DASH:
			continue
		for k: int in _near:
			var reach: float = type_body[types[k]] + enemies.radii[index]
			if (
				is_live(k)
				and positions[k].distance_squared_to(enemies.positions[index]) <= reach * reach
			):
				strike(k, SOURCE_DASH)


## 物件 k 引爆了：效果半徑內同一種、完好或預備中的在 chain_delay 秒後引爆（已經更快的不變）。
func _chain(k: int) -> void:
	var delay: float = float(_config.get("chain_delay", 0.25))
	var radius: float = float(type_specs[types[k]].get("radius", 0.0))
	for other: int in count():
		if other == k or types[other] != types[k] or not is_live(other):
			continue
		if positions[other].distance_to(positions[k]) > radius:
			continue
		if states[other] == STATE_IDLE or timers[other] > delay:
			_arm(other, delay)


## 扣玩家這一步的引爆與持續區（Battle 在承傷階段呼叫）。
func apply_player_hits(battle: Battle) -> void:
	effects.apply_player_hits(battle, self)


func _trigger(k: int) -> void:
	_pending.append(k)
	_drop_preview(k)
	total_triggered += 1
	hits[k] = 0
	var type: int = types[k]
	if type_one_shot[type] != 0 or type_respawn[type] <= 0.0:
		states[k] = STATE_GONE
	else:
		states[k] = STATE_CHARGING
		timers[k] = type_respawn[type]


## 可以為 null 的 battle.interactables：技能的命中點用這幾個（一行接上）。
static func circle(battle: Battle, center: Vector2, radius: float, source: String) -> void:
	if battle.interactables != null:
		battle.interactables.hit_circle(center, radius, source)


static func line(
	battle: Battle, from: Vector2, to: Vector2, half_width: float, source: String
) -> void:
	if battle.interactables != null:
		battle.interactables.hit_line(from, to, half_width, source)


static func _roll_range(value: Variant, rng: Rng) -> int:
	if value is Array and (value as Array).size() == 2:
		return rng.randi_range(int(value[0]), int(value[1]))
	return int(value) if value is float or value is int else 0


static func _near_any(points: PackedVector2Array, point: Vector2, spacing: float) -> bool:
	for other: Vector2 in points:
		if other.distance_to(point) < spacing:
			return true
	return false
