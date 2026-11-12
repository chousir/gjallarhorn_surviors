class_name SingleTargetBehavior
extends SkillBehavior
## 單體：打一個目標（數量詞條讓它依優先順序多打幾個不同的目標）。鎖定的目標在詠唱期間死亡時，
## 改打當下最優先的目標【提案】；沒有目標就落空（仍進入冷卻）。
## 灰盒特效：從玩家到目標的一道光。


func fire(battle: Battle, skill: SkillInstance, target: int, _at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	var amount: int = skill.count()
	var targets: PackedInt32Array = []
	if target != EnemyManager.NONE:
		targets.append(target)
	for index: int in Targeting.best_targets(battle.enemies, origin, skill.reach(), amount):
		if targets.size() >= amount:
			break
		if not targets.has(index):
			targets.append(index)
	for index: int in targets:
		var position: Vector2 = battle.enemies.positions[index]
		if strike(battle, skill, index):
			battle.effects.add_line(origin, position, effect_color(skill))
