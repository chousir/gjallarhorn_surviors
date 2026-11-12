class_name ProjectileBehavior
extends SkillBehavior
## 投射物：朝目標（或鎖定的位置）發射 count 顆，在 spread_deg 的扇形內平均散開；每顆在發射時各自判定爆擊。
## 命中與障礙物交給 ProjectileManager（命中即消失；貫穿在階段 3）。飛行距離 = 射程。


func fire(battle: Battle, skill: SkillInstance, target: int, at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	var aim_at: Vector2 = battle.enemies.positions[target] if target != EnemyManager.NONE else at
	var forward: Vector2 = aim_at - origin
	if forward.length_squared() <= 0.0:
		forward = battle.motor.facing
	forward = forward.normalized()
	var amount: int = skill.count()
	var spread: float = deg_to_rad(skill.param("spread_deg"))
	for k: int in amount:
		var offset: float = 0.0
		if amount > 1:
			offset = lerpf(-spread * 0.5, spread * 0.5, float(k) / float(amount - 1))
		var damage: float = battle.calculator.roll(skill.scaling(), skill.multiplier())
		battle.projectiles.fire(
			origin + forward * battle.motor.radius,
			forward.rotated(offset),
			skill.speed(),
			skill.param("radius"),
			damage,
			skill.reach(),
			skill.id,
			battle.calculator.last_crit,
			battle.calculator.last_type
		)
