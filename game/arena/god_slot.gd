class_name GodSlot
extends RefCounted
## 一局只能有一位神祇（SX-07、SX-15）：轉化神祇（Battle.god）與一般神祇（Battle.blessings）共用一個位置。
## 拿到任何一位之後，卡池只出同一位（DraftPool.held_god）；用「變換神祇」特權換成另一位時，
## 原本那一位整個拿掉（轉化神祇從技能上卸下、護盾歸零；一般神祇的數值全部移除）。
## 只有靜態函式，不持有 Battle。


## 目前持有的神祇 ID（沒有時為空字串）。
static func held(battle: Battle) -> String:
	if battle.god != null:
		return battle.god.id
	return battle.blessings.order[0] if not battle.blessings.order.is_empty() else ""


## 要取得 god_id 之前：已經持有其他神祇時用掉一次變換神祇並拿掉原本那一位。
static func prepare_for(battle: Battle, god_id: String) -> void:
	var current: String = held(battle)
	if current.is_empty() or current == god_id:
		return
	battle.privileges.spend(DraftPrivileges.SWAP_GOD)
	clear(battle)


## 拿掉全部神祇（轉化與一般），數值回到原樣。
static func clear(battle: Battle) -> void:
	if battle.god != null:
		var skill: SkillInstance = battle.skills.get_skill(battle.god.skill_id)
		if skill != null:
			skill.god = null
		battle.run.shield = 0.0
		battle.god = null
	for god_id: String in battle.blessings.order:
		battle.stats.block.remove_by_source(RunBlessings.SOURCE_PREFIX + god_id)
	battle.blessings = RunBlessings.new()
	battle.refresh_stats()
