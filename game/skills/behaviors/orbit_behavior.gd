class_name OrbitBehavior
extends SkillBehavior
## 環繞：count 個環繞物以 orbit_radius 繞著玩家轉 duration 秒（由 OrbitManager 處理），
## 每 tick_interval 秒對碰到的怪各打一下。射程內有敵人才啟動；持續中再次施放只會重新計時。
## 二重詠唱不重複發動【提案】。


func fire(battle: Battle, skill: SkillInstance, _target: int, _at: Vector2) -> void:
	battle.orbits.activate(skill)


func allows_double_cast() -> bool:
	return false
