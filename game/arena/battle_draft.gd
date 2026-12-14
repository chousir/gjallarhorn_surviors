class_name BattleDraft
extends RefCounted
## Battle 的升級卡輔助（battle.gd 已到 1000 行上限）：套用強化卡、把卡片給的數量合計填進卡池快照、
## 事件給的免費三選一。全部是靜態函式、不持有 Battle。
##
## 免費三選一（號角守成，SX-42）：排在 Battle.bonus_drafts（每筆是保底的最低品質序號），和升級的
## pending_levels 分開，所以不佔升級的次數；畫面同升級三選一（升級的先選，再選免費的）。
## 關閉升級三選一（draft_enabled）時不排。


## 給一次免費三選一（至少一張 floor_quality 品質以上）。
static func grant_free(battle: Battle, floor_quality: int) -> void:
	if battle.draft_enabled:
		battle.bonus_drafts.append(floor_quality)


## 還有幾次三選一要選（升級加免費的）。
static func drafts_left(battle: Battle) -> int:
	return battle.pending_levels + battle.bonus_drafts.size()


## 目前這次是不是免費三選一（升級的都選完了才輪到）。
static func is_free(battle: Battle) -> bool:
	return battle.pending_levels <= 0 and not battle.bonus_drafts.is_empty()


## 抽這一次的卡（count 張）；免費三選一另外保底品質。
static func draw(battle: Battle, count: int) -> Array[DraftCard]:
	var context: DraftContext = battle.draft_context()
	var cards: Array[DraftCard] = DraftPool.draw(context, battle.draft_rng, count)
	keep_floor(battle, cards, context)
	return cards


## 免費三選一的保底（重抽、放逐換卡之後也照樣；context 沒給時現建）。
static func keep_floor(
	battle: Battle, cards: Array[DraftCard], context: DraftContext = null
) -> void:
	if not is_free(battle) or cards.is_empty():
		return
	var used: DraftContext = context if context != null else battle.draft_context()
	DraftPool.raise_to_floor(used, battle.draft_rng, cards, battle.bonus_drafts[0])


## 這一次選完（或沒有卡可選而跳過）：先扣升級，再扣免費的。
static func consume(battle: Battle) -> void:
	if battle.pending_levels > 0:
		battle.pending_levels -= 1
	elif not battle.bonus_drafts.is_empty():
		battle.bonus_drafts.remove_at(0)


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
