class_name ProjectileBehavior
extends SkillBehavior
## 投射物：朝目標（或鎖定的位置）發射 count 顆，在 spread_deg 的扇形內平均散開；每顆在發射時各自判定爆擊。
## 命中與障礙物交給 ProjectileManager（命中即消失，除非貫穿成功）。飛行距離 = 射程。
## 範圍詞條放大投射物本身的判定半徑；貫穿詞條給每顆貫穿機率（S1.5-07）。
## 目標詞條（SX-29）：每顆必定多穿過這麼多隻（不擲骰），用完才擲貫穿機率；每顆穿過的總數有上限
## （caps.pierce_targets，ProjectileManager.pierce_limit）。
## params.homing > 0：追蹤彈（英靈彈），每顆依優先順序分到一個目標（目標比彈數少時輪流），
## 每秒最多轉 params.turn_rate 弧度。


func fire(battle: Battle, skill: SkillInstance, target: int, at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	var aim_at: Vector2 = battle.enemies.positions[target] if target != EnemyManager.NONE else at
	var forward: Vector2 = aim_at - origin
	if forward.length_squared() <= 0.0:
		forward = battle.motor.facing
	forward = forward.normalized()
	var amount: int = skill.count()
	var spread: float = deg_to_rad(skill.param("spread_deg"))
	var radius: float = skill.param("radius") * skill.area_multiplier()
	var pierce: float = skill.pierce_chance()
	var sure: int = sure_pierces(skill)
	var homing_targets: PackedInt32Array = []
	if skill.param("homing") > 0.0:
		homing_targets = Targeting.best_targets(battle.enemies, origin, skill.reach(), amount)
	for k: int in amount:
		var offset: float = 0.0
		if amount > 1:
			offset = lerpf(-spread * 0.5, spread * 0.5, float(k) / float(amount - 1))
		var damage: float = battle.calculator.roll(
			skill.scaling(), skill.multiplier(), skill.crit_bonus(), skill.crit_damage_bonus()
		)
		var fired: bool = battle.projectiles.fire(
			origin + forward * battle.motor.radius,
			forward.rotated(offset),
			skill.speed(),
			radius,
			damage,
			skill.reach(),
			skill.id,
			battle.calculator.last_crit,
			battle.calculator.last_type,
			skill.element
		)
		if fired and battle.calculator.last_crit:
			battle.projectiles.set_last_crit_multiplier(battle.calculator.last_crit_multiplier)
		if fired and (pierce > 0.0 or sure > 0):
			battle.projectiles.set_last_pierce(pierce, sure)
		if fired and not homing_targets.is_empty():
			battle.projectiles.set_last_homing(
				_homing_uid(battle, homing_targets, k), skill.param("turn_rate")
			)


## 每顆的必定穿透次數 = 目標詞條的合計（強化卡與天賦）。
static func sure_pierces(skill: SkillInstance) -> int:
	return maxi(0, int(skill.affix(SkillInstance.AFFIX_TARGETS)))


static func _homing_uid(battle: Battle, targets: PackedInt32Array, k: int) -> int:
	if targets.is_empty():
		return 0
	return battle.enemies.uids[targets[k % targets.size()]]
