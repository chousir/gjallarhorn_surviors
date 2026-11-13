class_name GodKillHeal
extends GodModifier
## 芙蕾雅（連鎖閃電）：連鎖閃電每打死一隻怪，回復最大 HP × heal_ratio【提案】。

var healed: float = 0.0


func on_hit(battle: Battle, k: int) -> void:
	if battle.hits.killed[k] != 0:
		healed += battle.run.heal(battle.run.max_hp * value("heal_ratio"))
