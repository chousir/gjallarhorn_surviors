class_name ArcBehavior
extends SkillBehavior
## 扇形（橫掃 sw_cleave，WP3A.1、SX-14）：以玩家為圓心、朝鎖定的目標揮出半徑 = 範圍（params.radius ×
## (1 + 範圍詞條)）、張角 = params.arc_deg 的扇形，打中裡面的所有怪物。
## 怪物的身體只要有一部分進入扇形就算打中；貼在玩家身上的怪不論方向都打得到（原本揮砍的判定，D-09 後
## 揮砍改為單體，扇形搬到這裡）。觸發距離就是扇形的半徑（範圍詞條放大後，觸發距離跟著放大）。
## 視線（D-10【提案】）：從玩家看不到的怪不受影響；扇形範圍內沒有障礙物時略過檢查。
## 灰盒特效：Arena 依 last_aim 畫出扇形（沿用原本揮砍的扇形顯示）。

## 怪物中心幾乎與玩家重疊時，視為在扇形內。
const MIN_DISTANCE: float = 0.0001

## 最近一次揮出的方向（單位向量）與半徑，給顯示端畫扇形。
var last_aim: Vector2 = Vector2(0.0, 1.0)
var last_radius: float = 0.0


func find_target(battle: Battle, skill: SkillInstance) -> int:
	return Targeting.best_target(battle.enemies, battle.motor.position, skill.area())


func fire(battle: Battle, skill: SkillInstance, _target: int, at: Vector2) -> void:
	var center: Vector2 = battle.motor.position
	var offset: Vector2 = at - center
	if offset.length() > MIN_DISTANCE:
		last_aim = offset.normalized()
	last_radius = skill.area()
	var targets: PackedInt32Array = targets_in_arc(
		battle.enemies, center, battle.motor.radius, last_aim, last_radius, half_arc(skill)
	)
	for index: int in Targeting.visible_only(battle.enemies, center, last_radius, targets):
		strike(battle, skill, index)


## 扇形的半角（弧度）。
static func half_arc(skill: SkillInstance) -> float:
	return deg_to_rad(skill.param("arc_deg")) * 0.5


## 朝 aim、半徑 radius、半角 half_angle 的扇形會打中的所有怪物索引。
static func targets_in_arc(
	enemies: EnemyManager,
	center: Vector2,
	player_radius: float,
	aim: Vector2,
	radius: float,
	half_angle: float
) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for index: int in enemies.query_circle(center, radius):
		var offset: Vector2 = enemies.positions[index] - center
		var distance: float = offset.length()
		var body: float = enemies.radii[index]
		if distance <= body + player_radius or distance < MIN_DISTANCE:
			result.append(index)
			continue
		# 身體的一部分進入扇形：中心偏離 aim 的角度 ≤ 半角 + 身體所張的半角。
		var spread: float = asin(minf(1.0, body / distance))
		if absf(aim.angle_to(offset)) <= half_angle + spread:
			result.append(index)
	return result
