class_name SingleTargetBehavior
extends SkillBehavior
## 單體：打一個目標（數量詞條讓它依優先順序多打幾個不同的目標）。鎖定的目標在詠唱期間死亡、
## 或已經看不到（D-10）時，改打當下最優先的目標【提案】；沒有目標就落空（仍進入冷卻）。
## 資料 params 可選：hits（對每個目標連打幾下，預設 1）、lifesteal（造成傷害的這個比例回復成 HP，
## 技能自己的吸血，和角色的吸血數值分開）。
## 灰盒特效：從玩家到目標的一道光。


func fire(battle: Battle, skill: SkillInstance, target: int, _at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	var amount: int = skill.count()
	var targets: PackedInt32Array = []
	# 詠唱期間玩家移動，鎖定的目標可能已經在牆後（D-10）：看不到就改打當下最優先的目標。
	if target != EnemyManager.NONE and Targeting.can_see(battle.enemies, origin, target):
		targets.append(target)
	for index: int in Targeting.best_targets(battle.enemies, origin, skill.reach(), amount):
		if targets.size() >= amount:
			break
		if not targets.has(index):
			targets.append(index)
	var hits: int = maxi(1, int(skill.param("hits", 1.0)))
	var lifesteal: float = skill.param("lifesteal")
	var dealt: float = 0.0
	for index: int in targets:
		var position: Vector2 = battle.enemies.positions[index]
		for k: int in hits:
			dealt += strike_amount(battle, skill, index)
		battle.effects.add_line(origin, position, effect_color(skill))
	if lifesteal > 0.0 and dealt > 0.0:
		battle.run.heal(dealt * lifesteal)
