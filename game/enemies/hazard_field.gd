class_name HazardField
extends RefCounted
## 帶預警的攻擊範圍（頭目與災主的攻擊）。每個範圍先在地上顯示 windup 秒（由外框往內填滿），
## 時間到的那一步結算：玩家的身體碰到範圍就受到一下傷害（原始值，由 Battle 套用迴避、護甲與減傷）。
## 頭目的範圍另外有「貼身範圍」（guard_center、guard_reach）：結算時玩家中心在這個距離內也算命中，
## 頭目身邊沒有安全區（BossController）。每個範圍帶著元素（打中時給玩家的異常狀態）。
## 結算後再留 LINGER 秒給顯示端閃一下，然後移除。傷害為 0 的範圍只是預告（召喚的位置、彈幕蓄力）。
## 持續的範圍（毒池：persist > 0）：結算後再留 persist 秒，每 tick 秒檢查一次，玩家碰到就受到
## tick_damage（第一下在結算後 tick 秒）；結算那一下照 damage（0 = 沒有）。
## 形狀：圓（中心、半徑）、扇形（起點、方向、半徑、半角）、長條（起點、方向、長度、半寬）、
## 環（中心、外半徑、內半徑；站在內圈裡面不會被打到）。
## 數量很少（同時十幾個以內），所以用物件陣列。不依賴場景樹。

const SHAPE_CIRCLE: int = 0
const SHAPE_CONE: int = 1
const SHAPE_LINE: int = 2
const SHAPE_RING: int = 3
## 結算後留在畫面上的時間（秒）。
const LINGER: float = 0.25


## 一個範圍。size：圓 = (半徑, 0)、扇形 = (半徑, 半角)、長條 = (長度, 半寬)、環 = (外半徑, 內半徑)。
class Hazard:
	extends RefCounted
	var shape: int = SHAPE_CIRCLE
	var origin: Vector2 = Vector2.ZERO
	var direction: Vector2 = Vector2.RIGHT
	var size: Vector2 = Vector2.ZERO
	var windup: float = 0.0
	var elapsed: float = 0.0
	var damage: float = 0.0
	var resolved: bool = false
	## 來源 ID（DamageTakenLog；受傷統計用）。
	var source: int = DamageTakenLog.NONE
	## 屬性（elements 平衡區段的 ID；空字串 = 沒寫）與命中玩家時給的異常狀態（hit_statuses 的 ID；空 = 不給）。
	var element: String = ""
	var status: String = ""
	## 攻擊方的怪物種類索引（玩家的種族抗性用；PlayerResists.NO_ATTACKER = 沒有）。
	var attacker: int = PlayerResists.NO_ATTACKER
	## 貼身範圍：玩家中心離 guard_center 不超過 guard_reach 時也算命中（0 = 沒有）。
	var guard_center: Vector2 = Vector2.ZERO
	var guard_reach: float = 0.0
	## 持續：結算後再留幾秒、每幾秒扣一下、每下的傷害、已經扣了幾下（0 = 不持續）。
	var persist: float = 0.0
	var tick: float = 0.0
	var tick_damage: float = 0.0
	var ticks_done: int = 0
	## 最大 HP 百分比的傷害（地圖危險的落石；0～1）。由 MapHazards 結算，這裡不扣，只讓顯示端畫成
	## 有傷害的紅色（不是紫色的預告）。
	var percent: float = 0.0
	## 發動這一招的怪（EnemyManager.uids；0 = 不屬於任何怪：陣亡爆燃、地圖危險）。發動者死亡時，
	## 還沒結算的範圍一起取消（cancel_owners）。
	var owner_uid: int = 0

	## 結算後還在持續中（毒池）。
	func persisting() -> bool:
		return resolved and persist > 0.0 and elapsed < windup + persist

	## 玩家（中心在 point）是否在貼身範圍內。
	func guards(point: Vector2) -> bool:
		return (
			guard_reach > 0.0
			and point.distance_squared_to(guard_center) <= guard_reach * guard_reach
		)

	## 預警的進度（0～1）。
	func progress() -> float:
		return clampf(elapsed / windup, 0.0, 1.0) if windup > 0.0 else 1.0

	## 半徑 pad 的圓（玩家的身體）是否碰到這個範圍。
	func touches(point: Vector2, pad: float) -> bool:
		var offset: Vector2 = point - origin
		var inside: bool = false
		match shape:
			SHAPE_CIRCLE:
				var reach: float = size.x + pad
				inside = offset.length_squared() <= reach * reach
			SHAPE_RING:
				var distance: float = offset.length()
				inside = distance <= size.x + pad and distance >= size.y - pad
			SHAPE_CONE:
				var distance: float = offset.length()
				if distance <= pad:
					inside = true
				elif distance <= size.x + pad:
					# 角度放寬「身體半徑對應的角度」，邊緣擦到也算。
					var slack: float = asin(minf(1.0, pad / distance))
					inside = absf(direction.angle_to(offset)) <= size.y + slack
			SHAPE_LINE:
				var along: float = offset.dot(direction)
				inside = (
					along >= -pad
					and along <= size.x + pad
					and absf(offset.dot(direction.orthogonal())) <= size.y + pad
				)
		return inside


## 目前的範圍（含結算後還在閃的）。
var hazards: Array[Hazard] = []
## 這一步結算時打中玩家的每一下（原始傷害）、來源 ID、異常狀態、攻擊方與屬性索引；每次 step 開頭清空。
var step_hits: PackedFloat32Array = []
var step_hit_sources: PackedInt32Array = []
var step_hit_statuses: PackedStringArray = []
var step_hit_attackers: PackedInt32Array = []
var step_hit_elements: PackedByteArray = []
## 這一步結算、有傷害的範圍（場地互動物件查怪物的攻擊用）；每次 step 開頭清空。
var step_resolved: Array[Hazard] = []
## 累計結算數、打中玩家的次數。
var total_resolved: int = 0
var total_hits: int = 0


func add_circle(center: Vector2, radius: float, windup: float, damage: float) -> Hazard:
	return _add(SHAPE_CIRCLE, center, Vector2.RIGHT, Vector2(radius, 0.0), windup, damage)


## 環：中心 center、外半徑 outer、內半徑 inner（內圈是安全的）。
func add_ring(center: Vector2, outer: float, inner: float, windup: float, damage: float) -> Hazard:
	return _add(SHAPE_RING, center, Vector2.RIGHT, Vector2(outer, inner), windup, damage)


## 扇形：從 origin 朝 direction、半徑 radius、總張角 angle（弧度）。
func add_cone(
	origin: Vector2, direction: Vector2, radius: float, angle: float, windup: float, damage: float
) -> Hazard:
	return _add(SHAPE_CONE, origin, direction, Vector2(radius, angle * 0.5), windup, damage)


## 長條：從 origin 朝 direction、長 length、寬 width。
func add_line(
	origin: Vector2, direction: Vector2, length: float, width: float, windup: float, damage: float
) -> Hazard:
	return _add(SHAPE_LINE, origin, direction, Vector2(length, width * 0.5), windup, damage)


func clear() -> void:
	hazards.clear()


## 發動者死亡（SX-54）：這些怪還沒結算的範圍（預警、召喚標記、蓄力圈）全部取消，圖形一起消失；
## 已經結算、還在持續的範圍（毒池）照舊。回傳取消了幾個。
func cancel_owners(owners: PackedInt32Array) -> int:
	if owners.is_empty() or hazards.is_empty():
		return 0
	var kept: Array[Hazard] = []
	for hazard: Hazard in hazards:
		if hazard.owner_uid != 0 and not hazard.resolved and owners.has(hazard.owner_uid):
			continue
		kept.append(hazard)
	var cancelled: int = hazards.size() - kept.size()
	hazards = kept
	return cancelled


## 前進一步：時間到的範圍結算（碰到玩家就記一下傷害），閃完的移除。
func step(delta: float, player_position: Vector2, player_radius: float) -> void:
	step_hits.clear()
	step_hit_sources.clear()
	step_hit_statuses.clear()
	step_hit_attackers.clear()
	step_hit_elements.clear()
	step_resolved.clear()
	if delta <= 0.0:
		return
	var kept: Array[Hazard] = []
	for hazard: Hazard in hazards:
		hazard.elapsed += delta
		if not hazard.resolved and hazard.elapsed >= hazard.windup:
			hazard.resolved = true
			total_resolved += 1
			if hazard.damage > 0.0:
				step_resolved.append(hazard)
			if (
				hazard.damage > 0.0
				and (
					hazard.touches(player_position, player_radius) or hazard.guards(player_position)
				)
			):
				_hit(hazard, hazard.damage)
		if hazard.resolved and hazard.tick > 0.0:
			_step_persist(hazard, player_position, player_radius)
		if not hazard.resolved or hazard.elapsed < hazard.windup + maxf(LINGER, hazard.persist):
			kept.append(hazard)
	hazards = kept


## 持續的範圍：結算後每 tick 秒一下（到 persist 秒為止），玩家碰到就扣 tick_damage。
func _step_persist(hazard: Hazard, player_position: Vector2, player_radius: float) -> void:
	var due: int = mini(
		floori((hazard.elapsed - hazard.windup) / hazard.tick), floori(hazard.persist / hazard.tick)
	)
	while hazard.ticks_done < due:
		hazard.ticks_done += 1
		if hazard.tick_damage > 0.0 and hazard.touches(player_position, player_radius):
			_hit(hazard, hazard.tick_damage)


func _hit(hazard: Hazard, amount: float) -> void:
	step_hits.append(amount)
	step_hit_sources.append(hazard.source)
	step_hit_statuses.append(hazard.status)
	step_hit_attackers.append(hazard.attacker)
	step_hit_elements.append(ElementIds.index_of(hazard.element))
	total_hits += 1


func _add(
	shape: int, origin: Vector2, direction: Vector2, size: Vector2, windup: float, damage: float
) -> Hazard:
	var hazard: Hazard = Hazard.new()
	hazard.shape = shape
	hazard.origin = origin
	hazard.direction = direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	hazard.size = size
	hazard.windup = windup
	hazard.damage = damage
	hazards.append(hazard)
	return hazard
