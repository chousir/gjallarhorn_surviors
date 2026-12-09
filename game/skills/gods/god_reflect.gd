class_name GodReflect
extends GodModifier
## 海姆達爾（挑釁）：被挑釁的怪（身上有挑釁給的「易傷」）每對玩家出手一次，自己受到
## 「ATK × damage_ratio」的反傷【提案】（記在挑釁名下；被迴避的那一下也算）。
## 易傷目前只有挑釁會給，所以用 EnemyStatuses.vulnerability > 0 判斷「被挑釁」。

var reflected: int = 0


func on_player_hit(battle: Battle, enemy: int) -> void:
	if not battle.enemies.is_alive(enemy) or battle.enemies.statuses.vulnerability(enemy) <= 0.0:
		return
	var amount: float = battle.calculator.roll(CharacterStats.SCALING_ATK, value("damage_ratio"))
	var source: SkillInstance = skill_of(battle)
	if battle.hits.strike(
		battle.enemies,
		enemy,
		amount,
		skill_id,
		battle.calculator.last_crit,
		battle.calculator.last_type,
		source.element if source != null else ElementIds.NEUTRAL,
		battle.calculator.last_crit_multiplier
	):
		reflected += 1
