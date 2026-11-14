class_name GodRingWall
extends GodModifier
## 穆斯貝爾之子（火牆）：火牆改為以「發動當下玩家的位置」為中心的一圈【提案】，留在原地不跟著玩家。
## - 半徑 = ring_radius × 技能的範圍倍率；由 segments 段直線火牆圍成正多邊形（每段的中點在半徑上、
##   相鄰兩段在頂點相接），每一段都是 WallManager 的一般火牆：燃燒，並把非災主的怪推回牠所在的那一側，
##   所以圈外的怪進不來、發動時已經在圈內的怪出不去。
## - 傷害 × damage_scale（資料的 multiplier_value）。站在頂點、同時碰到兩段的怪會被兩段各打一下。

const MIN_SEGMENTS: int = 3

## 累計築了幾圈（測試與情境用）。
var rings: int = 0


func ring_radius(skill: SkillInstance) -> float:
	return value("ring_radius") * skill.area_multiplier()


func place(battle: Battle, skill: SkillInstance) -> void:
	var count: int = maxi(MIN_SEGMENTS, roundi(value("segments")))
	var radius: float = ring_radius(skill)
	var center: Vector2 = battle.motor.position
	var half_length: float = radius * tan(PI / count)
	for k: int in count:
		var outward: Vector2 = Vector2.from_angle(TAU * k / count)
		var middle: Vector2 = center + outward * radius
		var along: Vector2 = outward.orthogonal()
		battle.walls.add_segment(skill, middle - along * half_length, middle + along * half_length)
	rings += 1
