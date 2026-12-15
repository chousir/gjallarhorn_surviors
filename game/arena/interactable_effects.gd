class_name InteractableEffects
extends RefCounted
## 戰術機關的引爆效果（M-46 hazard_prop、SX-46；03-formulas.md 第 31 節）：敵我雙效。MapInteractables 擁有。
## - 對怪（地圖檔 enemy_effect）：半徑 radius 內的怪受到 max_hp_ratio（頭目、災主 boss_max_hp_ratio）× 最大 HP
##   的傷害（HitLog.strike_flat：帶屬性 element 的相剋、不是直擊、預設吃堅甲，ignore_armor 時不吃；經
##   EnemyManager.damage，頭目的階段門檻照樣有效）；burn_stacks 層燃燒（每層每跳 = 這一下 × 燃燒的比例）、
##   knockback 公尺擊退（從中心往外）。
## - 對玩家（player_effect）：身體碰到半徑就受到 max_hp_ratio × 最大 HP（照 MapHazards 的扣血：無敵跳過、
##   護盾吸收、受傷效果），status 給 hit_statuses 的狀態、status_time 秒。由 Battle 在承傷階段呼叫 apply_player_hits。
## - 有 duration 的（岩漿噴發口）引爆後留一塊持續區，每 zone_tick 秒：區內的怪上 burn_stacks 層燃燒（每層每跳
##   burn_max_hp_ratio × 最大 HP；頭目 boss_burn_max_hp_ratio）與 vulnerable 易傷；區內的玩家受到
##   tick_max_hp_ratio × 最大 HP、slow 的緩速。持續區在 HazardField 畫成紅色的範圍（只有顯示）。

const KEY_ENEMY: String = "enemy_effect"
const KEY_PLAYER: String = "player_effect"
const SOURCE_MONSTER: String = "map_interactable"
const BLAST_COLOR: Color = Color(1.0, 0.55, 0.15)

## 持續區：中心、半徑、剩下的秒數、下一跳的倒數、哪一種。
var zone_centers: PackedVector2Array = []
var zone_radii: PackedFloat32Array = []
var zone_remaining: PackedFloat32Array = []
var zone_ticks: PackedFloat32Array = []
var zone_types: PackedInt32Array = []
## 每塊持續區畫在 HazardField 的範圍。
var zone_shown: Array[HazardField.Hazard] = []
## 這一步要扣玩家的：最大 HP 比例、來源種類索引、異常狀態 ID 與秒數、緩速（begin_step 清空）。
var step_player_ratios: PackedFloat32Array = []
var step_player_types: PackedInt32Array = []
var step_player_statuses: PackedStringArray = []
var step_player_status_times: PackedFloat32Array = []
var step_player_slows: PackedFloat32Array = []
## 累計：打到怪、打到玩家的次數。
var total_mob_hits: int = 0
var total_player_hits: int = 0

var _zone_tick: float = 0.5


func _init(config: Dictionary) -> void:
	_zone_tick = maxf(0.05, float(config.get("zone_tick", 0.5)))


## 拿掉全部持續區（圖形一起）。
func clear() -> void:
	for shown: HazardField.Hazard in zone_shown:
		shown.persist = 0.0
		shown.elapsed = shown.windup + HazardField.LINGER
		shown.resolved = true
	zone_shown.clear()
	zone_centers.clear()
	zone_radii.clear()
	zone_remaining.clear()
	zone_ticks.clear()
	zone_types.clear()


## 物件 k 引爆。
func detonate(battle: Battle, props: MapInteractables, k: int) -> void:
	var type: int = props.types[k]
	var spec: Dictionary = props.type_specs[type]
	var center: Vector2 = props.positions[k]
	var radius: float = float(spec.get("radius", 0.0))
	var enemy: Dictionary = spec.get(KEY_ENEMY, {})
	var source: String = props.type_ids[type]
	var enemies: EnemyManager = battle.enemies
	battle.effects.add_ring(center, radius, BLAST_COLOR)
	for index: int in enemies.query_circle(center, radius):
		if enemies.is_alive(index):
			_burst_enemy(battle, index, enemy, center, source)
	var player: Dictionary = spec.get(KEY_PLAYER, {})
	var reach: float = radius + battle.motor.radius
	if (
		float(player.get("max_hp_ratio", 0.0)) > 0.0
		and battle.motor.position.distance_squared_to(center) <= reach * reach
	):
		step_player_ratios.append(float(player.get("max_hp_ratio", 0.0)))
		step_player_types.append(type)
		step_player_statuses.append(str(player.get("status", "")))
		step_player_status_times.append(float(player.get("status_time", 0.0)))
		step_player_slows.append(0.0)
	var duration: float = float(spec.get("duration", 0.0))
	if duration > 0.0:
		zone_centers.append(center)
		zone_radii.append(radius)
		zone_remaining.append(duration)
		zone_ticks.append(0.0)
		zone_types.append(type)
		var shown: HazardField.Hazard = battle.hazards.add_circle(center, radius, 0.0, 0.0)
		shown.persist = duration
		shown.percent = maxf(float(player.get("tick_max_hp_ratio", 0.0)), 0.001)
		zone_shown.append(shown)


func _burst_enemy(
	battle: Battle, index: int, effect: Dictionary, center: Vector2, source: String
) -> void:
	var enemies: EnemyManager = battle.enemies
	var type_index: int = enemies.types[index]
	var boss: bool = enemies.type_rank[type_index] >= EnemyManager.RANK_MINIBOSS
	var ratio: float = float(
		effect.get("boss_max_hp_ratio" if boss else "max_hp_ratio", effect.get("max_hp_ratio", 0.0))
	)
	var element: int = ElementIds.index_of(str(effect.get("element", "")))
	var amount: float = MapHazards.mob_damage(enemies, index, ratio)
	if amount > 0.0:
		var armor: bool = not bool(effect.get("ignore_armor", false))
		if battle.hits.strike_flat(enemies, index, amount, source, element, armor):
			total_mob_hits += 1
	if not enemies.is_alive(index):
		return
	var stacks: int = int(effect.get("burn_stacks", 0))
	var statuses: EnemyStatuses = enemies.statuses
	if stacks > 0 and amount > 0.0:
		var burn: int = EnemyStatuses.DOT_IDS.find("burn")
		statuses.apply_dot(
			index,
			burn,
			amount * statuses.dot_ratio(burn),
			statuses.dot_duration(burn),
			source,
			element,
			stacks
		)
	var knock: float = float(effect.get("knockback", 0.0))
	var away: Vector2 = enemies.positions[index] - center
	if knock > 0.0:
		statuses.apply_knockback(
			index, type_index, away.normalized() if away != Vector2.ZERO else Vector2.RIGHT, knock
		)


## 持續區倒數、每 zone_tick 秒跳一下；到時間的移除。
func step(battle: Battle, props: MapInteractables, delta: float) -> void:
	var z: int = 0
	while z < zone_centers.size():
		zone_remaining[z] -= delta
		zone_ticks[z] -= delta
		while zone_ticks[z] <= 0.0 and zone_remaining[z] > 0.0:
			zone_ticks[z] += _zone_tick
			_zone_tick_once(battle, props, z)
		if zone_remaining[z] <= 0.0:
			zone_centers.remove_at(z)
			zone_radii.remove_at(z)
			zone_remaining.remove_at(z)
			zone_ticks.remove_at(z)
			zone_types.remove_at(z)
			zone_shown.remove_at(z)
			continue
		z += 1


func _zone_tick_once(battle: Battle, props: MapInteractables, z: int) -> void:
	var type: int = zone_types[z]
	var spec: Dictionary = props.type_specs[type]
	var center: Vector2 = zone_centers[z]
	var radius: float = zone_radii[z]
	var effect: Dictionary = spec.get(KEY_ENEMY, {})
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	var element: int = ElementIds.index_of(str(effect.get("element", "")))
	var burn: int = EnemyStatuses.DOT_IDS.find("burn")
	var stacks: int = int(effect.get("burn_stacks", 0))
	var vulnerable: float = float(effect.get("vulnerable", 0.0))
	for index: int in enemies.query_circle(center, radius):
		if not enemies.is_alive(index):
			continue
		var boss: bool = enemies.type_rank[enemies.types[index]] >= EnemyManager.RANK_MINIBOSS
		var ratio: float = float(
			effect.get("boss_burn_max_hp_ratio" if boss else "burn_max_hp_ratio", 0.0)
		)
		if stacks > 0 and ratio > 0.0:
			statuses.apply_dot(
				index,
				burn,
				MapHazards.mob_damage(enemies, index, ratio),
				statuses.dot_duration(burn),
				props.type_ids[type],
				element,
				stacks
			)
		if vulnerable > 0.0:
			statuses.apply_vulnerable(index, vulnerable, _zone_tick * 2.0)
	var player: Dictionary = spec.get(KEY_PLAYER, {})
	var reach: float = radius + battle.motor.radius
	if battle.motor.position.distance_squared_to(center) <= reach * reach:
		step_player_ratios.append(float(player.get("tick_max_hp_ratio", 0.0)))
		step_player_types.append(type)
		step_player_statuses.append("")
		step_player_status_times.append(0.0)
		step_player_slows.append(float(player.get("slow", 0.0)))


## 扣玩家這一步的（Battle 在承傷階段呼叫；照 MapHazards.apply_player_hits）。無敵時整步作廢。
func apply_player_hits(battle: Battle, props: MapInteractables) -> void:
	if battle.motor.is_invulnerable():
		return
	for k: int in step_player_ratios.size():
		if battle.is_over():
			return
		_hurt_player(battle, props, k)


## 每一步開頭清掉上一步要扣玩家的（關掉玩家受傷時不會累積）。
func begin_step() -> void:
	step_player_ratios.clear()
	step_player_types.clear()
	step_player_statuses.clear()
	step_player_status_times.clear()
	step_player_slows.clear()


func _hurt_player(battle: Battle, props: MapInteractables, k: int) -> void:
	var run: RunState = battle.run
	var source: int = battle.damage_taken.source_id(
		SOURCE_MONSTER, props.type_ids[step_player_types[k]]
	)
	var slow: float = step_player_slows[k]
	if slow > 0.0:
		battle.player_statuses.apply(
			{"id": PlayerStatuses.SLOW, "strength": slow, "duration": _zone_tick * 2.0}, 0.0, source
		)
	var amount: float = run.max_hp_percent(step_player_ratios[k])
	if amount <= 0.0:
		return
	battle.damage_taken.record(source, amount)
	var dealt: float = run.take_hit(run.absorb(amount))
	if battle.test_invincible:
		run.hp = run.max_hp
	battle.damage_numbers.add_player_hit(battle.motor.position, dealt)
	battle.step_hits_taken += 1
	total_player_hits += 1
	if battle.god != null and dealt > 0.0:
		battle.god.on_player_damaged(battle, dealt)
	var status: String = step_player_statuses[k]
	if status != "" and battle.status_table.has(status):
		var spec: Variant = (battle.status_table[status] as Dictionary).get("effect", {})
		if spec is Dictionary:
			var timed: Dictionary = (spec as Dictionary).duplicate()
			if step_player_status_times[k] > 0.0:
				timed["duration"] = step_player_status_times[k]
			battle.player_statuses.apply(timed, amount, source)
