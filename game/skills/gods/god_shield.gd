class_name GodShield
extends GodModifier
## 馬格尼（霸體）：霸體生效期間，玩家每次實際被扣的 HP × shield_ratio 轉為護盾【提案】。
## - 護盾先於 HP 吸收之後受到的傷害（RunState.absorb）；被護盾吸收的部分不再轉為護盾。
## - 上限 = 最大 HP × cap_ratio；霸體結束（或換掉神祇）時護盾消失。
## 沒有霸體增益時完全不作用。

## 累計轉成護盾的量（測試與情境用）。
var granted: float = 0.0


func on_player_damaged(battle: Battle, amount: float) -> void:
	if not _enduring(battle):
		return
	var run: RunState = battle.run
	var before: float = run.shield
	run.shield = minf(run.max_hp * value("cap_ratio"), before + amount * value("shield_ratio"))
	granted += run.shield - before


func step(battle: Battle, _delta: float) -> void:
	if battle.run.shield > 0.0 and not _enduring(battle):
		battle.run.shield = 0.0


func _enduring(battle: Battle) -> bool:
	var skill: SkillInstance = skill_of(battle)
	return skill != null and BuffBehavior.is_active(skill)
