class_name BattleDraft
extends RefCounted
## Battle 的升級卡輔助（battle.gd 已到 1000 行上限）：套用強化卡、把卡片給的數量合計填進卡池快照。
## 全部是靜態函式、不持有 Battle。


## 套用一張強化卡：替技能（或普攻）加上詞條，技能等級 +1（普攻的等級由 BasicAttack.add_affix 加）。
## 張數記在 Battle.affix_stacks；詞條帶 quality_damage 時另給技能傷害（凍結快照的數量卡）。
static func apply_affix(battle: Battle, card: DraftCard) -> void:
	var stacks: Dictionary = battle.affix_stacks.get(card.skill_id, {})
	stacks[card.affix_id] = int(stacks.get(card.affix_id, 0)) + 1
	battle.affix_stacks[card.skill_id] = stacks
	var extra_damage: float = DraftPool.affix_quality_damage(
		battle.affix_table, card.affix_id, card.quality
	)
	if card.skill_id == battle.attack.id:
		battle.attack.add_affix(card.affix_id, card.value)
		if extra_damage > 0.0:
			battle.attack.add_quality_damage(extra_damage)
		return
	var skill: SkillInstance = battle.skills.get_skill(card.skill_id)
	if skill != null:
		skill.add_affix(card.affix_id, card.value)
		skill.affix_quality_damage += extra_damage
		skill.level += 1


## 卡片給的數量（投射物、目標、脈衝）與硬上限表（S1.5-05：caps.card_* 只算升級卡給的；
## 普攻與技能的 affixes 只有卡片的量，天賦的在 talent_affixes）。
static func fill_counts(battle: Battle, context: DraftContext) -> void:
	context.caps = battle.stats.caps
	context.card_counts[battle.attack.id] = card_counts(battle.attack.affixes)
	for skill: SkillInstance in battle.skills.skills:
		context.card_counts[skill.id] = card_counts(skill.affixes)


## affixes（詞條 ID → 合計）裡的數量詞條。
static func card_counts(affixes: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for affix_id: String in SkillInstance.COUNT_AFFIXES:
		if affixes.has(affix_id):
			result[affix_id] = float(affixes[affix_id])
	return result
