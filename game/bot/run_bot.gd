class_name RunBot
extends KiteBot
## 整局 bot：給 bot_run 情境與 headless 整局模擬（BotRun）用，取代只會風箏的 KiteBot。
## 跟真人一樣只決定鍵盤方向（Battle.move_player），選卡另外由 pick_card 決定。
##
## 每一幀：
## 1. 目標：在頭目的預警範圍裡 → 先離開；碎銀夠就去開最近的寶箱；HP 不滿時去吃烤肉；
##    號角在場上就走進號角圈；HP 夠時去點附近的古代火盆；否則撿最近的魂晶或碎銀；都沒有時近戰走向最近的怪、遠程原地輸出。
## 2. 16 個方向打分數：朝目標加分；朝怪群扣分（近的怪扣很多、遠的怪扣一點，所以會往「怪少的方向」走；
##    HP 越低怪群的扣分越重，D-12：被包圍會快速掉血）；朝地圖邊緣、會踩進預警範圍的方向扣分；
##    分數最高的方向被障礙物擋住就換下一個。
## 3. 沒有目標、附近也沒有威脅時：遠程原地不動、近戰走向最近的怪（同 KiteBot）。
## 4. 閃避（BotDodge）：逃不出預警範圍或被包圍時改朝安全的方向閃避（wants_dodge）。
## 參數都是 bot 的行為設定，不是遊戲平衡數值（不放 data/）。

## 打分數的方向數。
const DIRECTION_COUNT: int = 16
## 看多遠的怪：近距離（強烈避開）與遠距離（偏好怪少的一側）。
const NEAR_RADIUS: float = 4.5
const FAR_RADIUS: float = 14.0
## 近、遠距離怪群的權重。
const NEAR_WEIGHT: float = 1.0
const FAR_WEIGHT: float = 0.05
## 目標的權重（HP 滿時；HP 越低越在意怪群，目標的權重相對變小）。
const GOAL_WEIGHT: float = 1.6
const LOW_HP_GOAL_FACTOR: float = 0.35
## 撿東西的搜尋半徑：魂晶與碎銀、烤肉、寶箱、號角圈、金袋侏儒（古代火盆不限距離）。
const LOOT_RADIUS: float = 12.0
const MEAT_RADIUS: float = 30.0
const CHEST_RADIUS: float = 60.0
const BEACON_RADIUS: float = 30.0
const GNOME_RADIUS: float = 25.0
## 去火盆時沿最短路往前看幾格（BrazierLayout.step_field），以及路網用的單位半徑比玩家多留的邊距。
const BRAZIER_LOOKAHEAD: int = 4
const BRAZIER_PATH_MARGIN: float = 0.1
## HP 比例低於這個值才去吃烤肉（滿血吃浪費）。
const MEAT_HP_RATIO: float = 0.8
## 往前看多遠判斷「這個方向會撞牆／踩進預警範圍」。
const PROBE_DISTANCE: float = 1.2
const HAZARD_PROBE: PackedFloat32Array = [1.0, 2.5, 4.0]
const HAZARD_PENALTY: float = 6.0
## 在預警範圍裡時，朝「離開的方向」的權重（目標權重的倍數）。
const ESCAPE_FACTOR: float = 2.5
## 敵方投射物：往前預測的時間點、多近算會被打到（加在雙方半徑上）、扣分、看多遠的投射物。
const PROJECTILE_TIMES: PackedFloat32Array = [0.2, 0.45, 0.7]
const PROJECTILE_MARGIN: float = 0.3
const PROJECTILE_PENALTY: float = 2.5
const PROJECTILE_RADIUS: float = 9.0
## 菁英、頭目在怪群分數裡的倍數。
const ELITE_WEIGHT: float = 2.0
const BOSS_WEIGHT: float = 4.0
## 遠程職業比近戰更在意怪群（沒有近戰的回復手段、HP 也低）。
const RANGED_CROWD_FACTOR: float = 1.8
## 地圖邊緣：離邊緣多近開始扣分。
const EDGE_RANGE: float = 12.0
const EDGE_PENALTY: float = 1.5
## 卡片分數（pick_card）：新技能、神祇、一般神祇、強化卡依詞條、道具依數值，品質每級加分。
const SCORE_NEW_SKILL: float = 100.0
const SCORE_GOD: float = 70.0
const SCORE_GOD_REFINE: float = 55.0
const SCORE_BLESSING: float = 25.0
## 還沒有神祇時的一般神祇卡：一局只能一位（SX-07），先拿一般神祇就拿不到轉化神祇，所以排在道具之後。
const SCORE_FIRST_BLESSING: float = 5.0
const SCORE_ITEM_DEFAULT: float = 15.0
const SCORE_ITEM_UPGRADE: float = 8.0
const SCORE_PER_QUALITY: float = 5.0
## 普攻的強化卡打折（技能的強化比較划算）。
const BASIC_AFFIX_FACTOR: float = 0.6
const AFFIX_SCORES: Dictionary[String, float] = {
	"projectiles": 40.0,
	"targets": 40.0,
	"pulses": 40.0,
	"damage": 35.0,
	"cooldown": 32.0,
	"area": 28.0,
	"pierce": 18.0,
	"duration": 16.0,
	"range": 12.0,
	"speed": 6.0,
}
const ITEM_SCORES: Dictionary[String, float] = {
	"damage_bonus": 40.0,
	"periodic_heal": 36.0,
	"damage_reduction": 34.0,
	"hp_flat": 34.0,
	"haste": 30.0,
	"area_bonus": 26.0,
	"xp_gain": 24.0,
	"lifesteal": 22.0,
	"crit_damage_bonus": 20.0,
	"crit_bonus": 20.0,
	"vit": 22.0,
}
## HP 比例低於這個值時不去撿魂晶與碎銀（只吃烤肉、躲怪）。
const LOOT_HP_RATIO: float = 0.5
## HP 比例不低於這個值才引怪去炸場地機關（BotProps）。
const LURE_HP_RATIO: float = 0.6
## 有偏好技能時（平衡矩陣的流派）：偏好的新技能加分、其他新技能的分數，偏好技能的強化卡倍數。
const SCORE_PREFERRED_BONUS: float = 20.0
const SCORE_OTHER_SKILL: float = 45.0
const PREFERRED_AFFIX_FACTOR: float = 1.3

## 這一局選過的卡（報告用）：「種類:技能或道具:詞條」。
var picks: PackedStringArray = []
## 偏好的技能（含普攻）；空 = 沒有偏好（整合測試與平衡報告的 bot）。
var preferred_skills: PackedStringArray = []

## 閃避規則（configure_dodge 之前不閃避）。
var dodge: BotDodge = BotDodge.new()

var _directions: PackedVector2Array = []
var _scores: PackedFloat32Array = []
var _sectors: PackedFloat32Array = []
## 每座火盆的步數場（第一次要去火盆時算；鍵 = 火盆序號）。
var _brazier_fields: Dictionary[int, PackedInt32Array] = {}


func _init() -> void:
	for k: int in DIRECTION_COUNT:
		_directions.append(Vector2.RIGHT.rotated(TAU * float(k) / float(DIRECTION_COUNT)))
	_scores.resize(DIRECTION_COUNT)
	_sectors.resize(DIRECTION_COUNT)


## 閃避規則的門檻（tools/balance_profiles.json 的 bot_dodge；空字典 = 不閃避）。
func configure_dodge(config: Dictionary) -> void:
	dodge.configure(config)


## 決定這一幀的鍵盤方向（長度 0 或 1）；要閃避時 wants_dodge 為 true，回傳閃避的方向。
func decide(battle: Battle, delta: float) -> Vector2:
	var direction: Vector2 = _move(battle, delta)
	wants_dodge = false
	if not dodge.can_dodge(battle):
		return direction
	var motor: PlayerMotor = battle.motor
	var escape: Vector2 = _hazard_escape(battle, motor.position, motor.radius)
	var dodge_direction: Vector2 = dodge.pick(battle, self, direction, escape, _directions)
	if dodge_direction == Vector2.ZERO:
		return direction
	wants_dodge = true
	return dodge_direction


## 走路的方向（不含閃避）。
func _move(battle: Battle, delta: float) -> Vector2:
	var motor: PlayerMotor = battle.motor
	var position: Vector2 = motor.position
	if _detour_timer > 0.0:
		_detour_timer -= delta
		return _detour
	var hp_ratio: float = clampf(battle.run.hp / maxf(battle.run.max_hp, 1.0), 0.0, 1.0)
	# 往哪裡走、多想去（長度 = 權重）：在預警範圍裡時是離開的方向（權重放大），否則是目標的方向。
	var pull: Vector2 = _hazard_escape(battle, position, motor.radius) * ESCAPE_FACTOR
	var in_hazard: bool = pull != Vector2.ZERO
	if not in_hazard:
		var goal: Vector2 = _pick_goal(battle, position, hp_ratio)
		if goal != Vector2.INF and goal.distance_squared_to(position) > 0.01:
			pull = (goal - position).normalized()
	var threat: Vector2 = _threat(battle, position)
	var melee: bool = battle.attack.is_melee()
	var limit: float = (
		lerpf(ranged_threat_limit, melee_threat_limit, hp_ratio) if melee else ranged_threat_limit
	)
	var direction: Vector2 = Vector2.ZERO
	var dodge: bool = _projectile_incoming(battle, position, motor.radius)
	if pull == Vector2.ZERO and threat.length() <= limit and not dodge:
		direction = _seek_enemy(battle, position, melee)
	else:
		direction = _best_direction(battle, position, pull, hp_ratio)
	_track_stuck(motor, direction, delta)
	return direction


## 選一張卡（升級或寶箱，看 battle.current_draft()）；回傳索引，沒有卡時回傳 -1。
func pick_card(battle: Battle) -> int:
	var cards: Array[DraftCard] = battle.current_draft()
	var best: int = -1
	var best_score: float = -INF
	for index: int in cards.size():
		var score: float = card_score(battle, cards[index])
		if score > best_score:
			best_score = score
			best = index
	if best >= 0:
		var card: DraftCard = cards[best]
		var target: String = card.skill_id if card.item_id.is_empty() else card.item_id
		picks.append("%d:%s:%s" % [card.kind, target, card.affix_id])
	return best


## 一張卡的分數（越高越想要）。
func card_score(battle: Battle, card: DraftCard) -> float:
	var quality: float = float(maxi(card.quality, 0)) * SCORE_PER_QUALITY
	match card.kind:
		DraftCard.Kind.NEW_SKILL:
			return _new_skill_score(card.skill_id)
		DraftCard.Kind.GOD:
			return SCORE_GOD_REFINE if card.upgrade else SCORE_GOD
		DraftCard.Kind.GOD_BLESSING, DraftCard.Kind.GOD_FORTUNE:
			if GodSlot.held(battle).is_empty():
				return SCORE_FIRST_BLESSING + quality
			return SCORE_BLESSING + quality
		DraftCard.Kind.ITEM:
			var stat: String = str(battle.inventory.table().get(card.item_id, {}).get("stat", ""))
			var base: float = ITEM_SCORES.get(stat, SCORE_ITEM_DEFAULT)
			return base + quality + (SCORE_ITEM_UPGRADE if card.upgrade else 0.0)
	var affix: float = AFFIX_SCORES.get(card.affix_id, SCORE_ITEM_DEFAULT)
	if preferred_skills.has(card.skill_id):
		affix *= PREFERRED_AFFIX_FACTOR
	elif card.skill_id == battle.attack.id:
		affix *= BASIC_AFFIX_FACTOR
	return affix + quality


func _new_skill_score(skill_id: String) -> float:
	if preferred_skills.is_empty():
		return SCORE_NEW_SKILL
	if preferred_skills.has(skill_id):
		return SCORE_NEW_SKILL + SCORE_PREFERRED_BONUS
	return SCORE_OTHER_SKILL


## 這一幀要去的地方；沒有時回傳 Vector2.INF。
func _pick_goal(battle: Battle, position: Vector2, hp_ratio: float) -> Vector2:
	if battle.loot_enabled and battle.silver >= float(battle.chests.price()):
		var chest: Vector2 = _nearest(battle.chests.positions, position, CHEST_RADIUS)
		if chest != Vector2.INF:
			return chest
	if battle.meat_enabled and hp_ratio < MEAT_HP_RATIO:
		var meat: PickupManager = battle.meat.pickups
		var food: Vector2 = _nearest_pickup(meat, position, MEAT_RADIUS)
		if food != Vector2.INF:
			return food
	var beacon: Vector2 = _beacon(battle, position)
	if beacon != Vector2.INF:
		return beacon
	if hp_ratio < LOOT_HP_RATIO:
		return Vector2.INF
	var chase: Vector2 = _gnome(battle, position)
	if chase == Vector2.INF and hp_ratio >= LURE_HP_RATIO:
		chase = BotProps.lure_point(battle, position)
	if chase == Vector2.INF:
		chase = _brazier(battle, position)
	if chase != Vector2.INF:
		return chase
	var shard: Vector2 = _nearest_pickup(battle.pickups, position, LOOT_RADIUS)
	if battle.loot_enabled:
		var coin: Vector2 = _nearest_pickup(battle.silver_pickups, position, LOOT_RADIUS)
		if (
			coin != Vector2.INF
			and (
				shard == Vector2.INF
				or coin.distance_squared_to(position) < shard.distance_squared_to(position)
			)
		):
			shard = coin
		var crate: Vector2 = BotProps.crate_point(battle, position)
		if (
			crate != Vector2.INF
			and (
				shard == Vector2.INF
				or crate.distance_squared_to(position) < shard.distance_squared_to(position)
			)
		):
			shard = crate
	return shard


## 號角在場上（等待中也去：自願接戰一律接）而且不遠時，回傳圈心（站進圈裡後照樣避開怪群，
## 被擠出去再走回來）；否則 Vector2.INF。
func _beacon(battle: Battle, position: Vector2) -> Vector2:
	if battle.director == null or battle.director.events == null:
		return Vector2.INF
	var events: EventDirector = battle.director.events
	if not events.defense_active:
		return Vector2.INF
	if events.defense_center.distance_to(position) > BEACON_RADIUS:
		return Vector2.INF
	return events.defense_center


## 金袋侏儒在場上而且不遠時（HP 夠時才追）回傳牠的位置，否則 Vector2.INF。
func _gnome(battle: Battle, position: Vector2) -> Vector2:
	if battle.director == null or battle.director.events == null:
		return Vector2.INF
	var gnomes: GreedGnomes = battle.director.events.gnomes
	if not gnomes.active() or gnomes.position.distance_to(position) > GNOME_RADIUS:
		return Vector2.INF
	return gnomes.position


## 路程最近、還能點的火盆（不限距離；HP 夠時才去，點燃會生菁英；鎖住時不去）：沿最短路往前
## BRAZIER_LOOKAHEAD 格的位置（站在路網外時直接朝火盆）。沒有時 Vector2.INF。
func _brazier(battle: Battle, position: Vector2) -> Vector2:
	if battle.director == null or battle.director.events == null:
		return Vector2.INF
	var events: EventDirector = battle.director.events
	if events.braziers_locked():
		return Vector2.INF
	var map: ArenaMap = battle.map
	var cell: Vector2i = map.cell_of(position)
	var width: int = map.grid_size().x
	var best: int = -1
	var best_steps: int = 0
	for k: int in events.brazier_points.size():
		if events.brazier_lit[k] != 0:
			continue
		if not _brazier_fields.has(k):
			var radius: float = battle.motor.radius + BRAZIER_PATH_MARGIN
			_brazier_fields[k] = BrazierLayout.step_field(map, radius, events.brazier_points[k])
		var steps: int = _brazier_fields[k][cell.y * width + cell.x]
		if steps < 0:
			steps = int(position.distance_to(events.brazier_points[k]) / map.cell_size) * 2
		if best < 0 or steps < best_steps:
			best = k
			best_steps = steps
	if best < 0:
		return Vector2.INF
	return _downhill(map, _brazier_fields[best], cell, events.brazier_points[best])


## 從 cell 沿步數場往下走 BRAZIER_LOOKAHEAD 格的格子中心；cell 不在場上時回傳 target。
static func _downhill(
	map: ArenaMap, field: PackedInt32Array, cell: Vector2i, target: Vector2
) -> Vector2:
	var size: Vector2i = map.grid_size()
	if field[cell.y * size.x + cell.x] < 0:
		return target
	var at: Vector2i = cell
	for k: int in BRAZIER_LOOKAHEAD:
		var here: int = field[at.y * size.x + at.x]
		if here <= 0:
			return target
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next: Vector2i = at + step
			if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y:
				continue
			var value: int = field[next.y * size.x + next.x]
			if value >= 0 and value < here:
				at = next
				break
	return map.cell_center(at)


## pull：想去的方向，長度是權重（目標 1、離開預警範圍 ESCAPE_FACTOR）。
func _best_direction(battle: Battle, position: Vector2, pull: Vector2, hp_ratio: float) -> Vector2:
	_fill_sectors(battle, position)
	var crowd_scale: float = 1.0 / lerpf(LOW_HP_GOAL_FACTOR, 1.0, hp_ratio)
	if not battle.attack.is_melee():
		crowd_scale *= RANGED_CROWD_FACTOR
	# 離地圖邊緣不到 EDGE_RANGE 時，朝外的方向扣分（越靠近邊緣扣越多）。
	var radius: float = battle.motor.radius
	var speed: float = battle.motor.move_speed
	var inner: Rect2 = battle.map.bounds.grow(-EDGE_RANGE)
	var outward: Vector2 = (
		position
		- Vector2(
			clampf(position.x, inner.position.x, inner.end.x),
			clampf(position.y, inner.position.y, inner.end.y)
		)
	)
	var edge_push: float = minf(outward.length() / EDGE_RANGE, 1.0) * EDGE_PENALTY
	var outward_direction: Vector2 = outward.normalized() if edge_push > 0.0 else Vector2.ZERO
	for k: int in DIRECTION_COUNT:
		var direction: Vector2 = _directions[k]
		var crowd: float = 0.0
		for s: int in DIRECTION_COUNT:
			var facing: float = direction.dot(_directions[s])
			if facing > 0.0:
				crowd += _sectors[s] * facing * facing
		var score: float = GOAL_WEIGHT * direction.dot(pull) - crowd * crowd_scale
		score -= edge_push * maxf(0.0, direction.dot(outward_direction))
		for distance: float in HAZARD_PROBE:
			if hazard_at(battle, position + direction * distance, radius):
				score -= HAZARD_PENALTY
		_scores[k] = score - _projectile_penalty(battle, position, direction * speed, radius)
	# 分數最高、而且沒有被障礙物擋住的方向。
	for attempt: int in DIRECTION_COUNT:
		var best: int = 0
		for k: int in DIRECTION_COUNT:
			if _scores[k] > _scores[best]:
				best = k
		var probe: Vector2 = position + _directions[best] * PROBE_DISTANCE
		if battle.map.segment_clear(position, probe, radius):
			return _directions[best]
		_scores[best] = -INF
	return Vector2.ZERO


## 把附近的怪依方向分到 16 格：近的怪權重 1 / 距離²、遠的怪權重 FAR_WEIGHT / 距離。
func _fill_sectors(battle: Battle, position: Vector2) -> void:
	_sectors.fill(0.0)
	var enemies: EnemyManager = battle.enemies
	var step: float = TAU / float(DIRECTION_COUNT)
	for index: int in enemies.query_circle(position, FAR_RADIUS):
		var offset: Vector2 = enemies.positions[index] - position
		var type_index: int = enemies.types[index]
		# 距離量到身體表面（頭目很大），太近時不要讓分數爆量。
		var gap: float = offset.length() - enemies.type_radius[type_index]
		var distance_sq: float = maxf(gap * absf(gap), MIN_DISTANCE_SQ)
		var weight: float = FAR_WEIGHT / sqrt(distance_sq)
		if distance_sq < NEAR_RADIUS * NEAR_RADIUS:
			weight += NEAR_WEIGHT / distance_sq
		if enemies.type_damage[type_index] <= 0.0:
			continue
		var rank: int = enemies.type_rank[type_index]
		if rank >= EnemyManager.RANK_MINIBOSS:
			weight *= BOSS_WEIGHT
		elif rank == EnemyManager.RANK_ELITE:
			weight *= ELITE_WEIGHT
		var sector: int = posmod(roundi(offset.angle() / step), DIRECTION_COUNT)
		_sectors[sector] += weight


## 以 velocity 移動時，PROJECTILE_TIMES 的各時間點會被幾發敵方投射物打到（× PROJECTILE_PENALTY）。
func _projectile_penalty(
	battle: Battle, position: Vector2, velocity: Vector2, radius: float
) -> float:
	var hostile: HostileProjectiles = battle.hostile
	var penalty: float = 0.0
	var reach_sq: float = PROJECTILE_RADIUS * PROJECTILE_RADIUS
	for index: int in hostile.count:
		var shot: Vector2 = hostile.positions[index]
		if shot.distance_squared_to(position) > reach_sq:
			continue
		var limit: float = hostile.radii[index] + radius + PROJECTILE_MARGIN
		for time: float in PROJECTILE_TIMES:
			if time > hostile.remaining[index]:
				break
			var gap: Vector2 = shot + hostile.velocities[index] * time - position - velocity * time
			if gap.length_squared() < limit * limit:
				penalty += PROJECTILE_PENALTY
				break
	return penalty


## 站著不動的話，接下來會不會被敵方投射物打到。
func _projectile_incoming(battle: Battle, position: Vector2, radius: float) -> bool:
	return (
		battle.hostile.count > 0
		and _projectile_penalty(battle, position, Vector2.ZERO, radius) > 0.0
	)


## 站在預警範圍裡時，離開的方向（圓：背離圓心；扇形與長條：往側邊）；不在範圍裡時回傳 Vector2.ZERO。
## 礦車前方的預警光帶也算（往側邊離開）。
func _hazard_escape(battle: Battle, position: Vector2, pad: float) -> Vector2:
	var escape: Vector2 = Vector2.ZERO
	for hazard: HazardField.Hazard in battle.hazards.hazards:
		if not harmful(hazard) or not hazard.touches(position, pad):
			continue
		var offset: Vector2 = position - hazard.origin
		if hazard.shape == HazardField.SHAPE_CIRCLE:
			escape += offset.normalized() if offset.length_squared() > 0.0001 else Vector2.RIGHT
		else:
			var side: Vector2 = hazard.direction.orthogonal()
			escape += side if offset.dot(side) >= 0.0 else -side
	var carts: GhostCarts = _carts(battle)
	if carts != null:
		for cart: int in carts.count():
			if _cart_live(battle, cart) and _in_cart_lane(carts, cart, position, pad):
				var side: Vector2 = carts.heading_vector(cart).orthogonal()
				escape += side if (position - carts.positions[cart]).dot(side) >= 0.0 else -side
	return escape.normalized()


## 點 point（半徑 pad 的身體）是否在還沒結算的預警範圍或礦車的預警光帶裡（有傷害的才算）。
func hazard_at(battle: Battle, point: Vector2, pad: float) -> bool:
	for hazard: HazardField.Hazard in battle.hazards.hazards:
		if harmful(hazard) and hazard.touches(point, pad):
			return true
	var carts: GhostCarts = _carts(battle)
	if carts != null:
		for cart: int in carts.count():
			if _cart_live(battle, cart) and _in_cart_lane(carts, cart, point, pad):
				return true
	return false


## 還沒結算、會扣血的預警範圍：固定傷害，或落石、場地機關這類扣最大 HP 比例的（percent；
## 機關的持續區結算後也算）。
static func harmful(hazard: HazardField.Hazard) -> bool:
	if hazard.percent > 0.0 and hazard.persisting():
		return true
	return not hazard.resolved and (hazard.damage > 0.0 or hazard.percent > 0.0)


static func _carts(battle: Battle) -> GhostCarts:
	return battle.map_hazards.carts if battle.map_hazards != null else null


## 第 cart 台礦車會不會撞人（地圖危險暫停時，地圖自己的礦車不算）。
static func _cart_live(battle: Battle, cart: int) -> bool:
	return battle.map_hazards.carts.live(cart, battle.map_hazards.paused)


## 點 point 是否在第 cart 台礦車的車身到預警光終點之間（寬度 = 車身半徑 + pad）。
static func _in_cart_lane(carts: GhostCarts, cart: int, point: Vector2, pad: float) -> bool:
	var start: Vector2 = carts.positions[cart]
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
		point, start, carts.warn_end(cart)
	)
	var reach: float = carts.cart_radius(cart) + pad
	return closest.distance_squared_to(point) < reach * reach


func _nearest_pickup(pickups: PickupManager, position: Vector2, radius: float) -> Vector2:
	var best: Vector2 = Vector2.INF
	var best_sq: float = radius * radius
	for index: int in pickups.count:
		var distance_sq: float = pickups.positions[index].distance_squared_to(position)
		if distance_sq < best_sq:
			best_sq = distance_sq
			best = pickups.positions[index]
	return best


func _nearest(points: PackedVector2Array, position: Vector2, radius: float) -> Vector2:
	var best: Vector2 = Vector2.INF
	var best_sq: float = radius * radius
	for point: Vector2 in points:
		var distance_sq: float = point.distance_squared_to(position)
		if distance_sq < best_sq:
			best_sq = distance_sq
			best = point
	return best
