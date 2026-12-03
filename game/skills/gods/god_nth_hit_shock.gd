class_name GodNthHitShock
extends GodModifier
## 維達（揮砍，普攻）：每第 every 下命中，在目標位置造成半徑 radius 的震擊【提案】，
## 對目標以外的怪造成「普攻倍率 × damage_ratio」的傷害（記在揮砍名下）。

const COLOR: Color = Color(0.85, 0.9, 1.0)

## 累計命中數（第 every 下觸發）。
var hit_count: int = 0
var shocks: int = 0


func on_hit(battle: Battle, k: int) -> void:
	hit_count += 1
	var every: int = maxi(1, roundi(value("every")))
	if hit_count % every != 0:
		return
	shocks += 1
	var center: Vector2 = battle.hits.positions[k]
	var radius: float = value("radius")
	battle.effects.add_ring(center, radius, COLOR)
	strike_circle(
		battle,
		center,
		radius,
		battle.attack.scaling,
		battle.attack.multiplier * value("damage_ratio"),
		battle.attack.id,
		battle.attack.element,
		battle.hits.indices[k]
	)
