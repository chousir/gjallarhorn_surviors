class_name MultiTargetBehavior
extends SkillBehavior
## 多目標：同時打射程內依優先順序的前 count 個目標，每個目標各自判定爆擊。
## 灰盒特效：從玩家到每個目標各一道光。（英靈彈的追蹤彈道在 WP2.5 再做。）


func fire(battle: Battle, skill: SkillInstance, _target: int, _at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	for index: int in Targeting.best_targets(battle.enemies, origin, skill.reach(), skill.count()):
		var position: Vector2 = battle.enemies.positions[index]
		if strike(battle, skill, index):
			battle.effects.add_line(origin, position, effect_color(skill))
