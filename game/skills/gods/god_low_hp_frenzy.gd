class_name GodLowHpFrenzy
extends GodModifier
## 芬里爾之血（旋風斬）：HP 低於 hp_threshold 時，旋風斬的範圍 × area_scale，每一下回復
## 「實際打掉的 HP × lifesteal」的 HP【提案】。範圍在每一步依當下的 HP 重新判斷
## （跟著玩家的區域每一步重讀半徑，ZoneManager）。

## 只記 RunState（不記 Battle：Battle 持有神祇，互相持有會形成循環參照而無法釋放）。
var _run: RunState


func on_attach(battle: Battle) -> void:
	_run = battle.run


func frenzied() -> bool:
	if _run == null or _run.max_hp <= 0.0:
		return false
	return _run.hp / _run.max_hp < value("hp_threshold")


func param_scale(key: String) -> float:
	if key == "radius" and frenzied():
		return value("area_scale")
	return 1.0


func on_hit(battle: Battle, k: int) -> void:
	if frenzied():
		battle.run.heal_lifesteal(battle.hits.dealt[k] * value("lifesteal"))
