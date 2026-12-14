class_name DraftActions
extends RefCounted
## 抽選特權的操作（S1.6-08、SV-08）：對升級三選一與寶箱畫面上的卡使用。全部是靜態函式、不持有 Battle
## （Battle 持有 privileges；互相持有的 RefCounted 會 leak）。
##
## 共同規則【提案】：
## - 沒有次數、不在選卡中、或這次操作什麼都不會改變時回傳 false：不扣次數、不用到亂數。
## - 升級用 Battle.draft_rng、寶箱用 Battle.loot_rng（和抽卡同一條亂數）。換上的卡重新擲品質。
## - 重抽全部：從卡池（排除畫面上的卡）重抽同樣張數；不夠時用原本的卡補（寶箱的神祇卡不超過每箱上限）。
## - 重抽卡片：只換那一張（DraftPool.replacement_pool 的 narrow：強化卡從同技能的全部詞條重抽、
##   可能抽到一樣的，新技能換新技能、寶箱換其他道具或神祇）。
## - 放逐：那張卡的對象（技能／道具／神祇）本局不再出現；畫面上同一個對象的卡都換成卡池裡的其他卡，
##   沒有可換的就拿掉那張；會讓畫面上一張卡都不剩時不允許。
## - 專注：對象之後的權重 × 3（同一個對象只能專注一次）；畫面上的卡不換，只標示 ×3。
## - 變換神祇不在這裡：有次數時卡池會出其他神祇，選了才扣（Battle.apply_card）。


## 畫面上的卡（不在選卡中時是空的）。
static func shown(battle: Battle) -> Array[DraftCard]:
	if not battle.awaiting_draft():
		return []
	return battle.current_draft()


static func can_reroll_all(battle: Battle) -> bool:
	var cards: Array[DraftCard] = shown(battle)
	if battle.privileges.uses(DraftPrivileges.REROLL_ALL) <= 0 or cards.is_empty():
		return false
	var context: DraftContext = battle.draft_context()
	var pool: Array[DraftCard] = (
		DraftPool.chest_candidates(context, context.item_weight)
		if _chest(battle)
		else DraftPool.candidates(context)
	)
	return not DraftPool.without(pool, cards).is_empty()


static func reroll_all(battle: Battle) -> bool:
	if not can_reroll_all(battle):
		return false
	var cards: Array[DraftCard] = shown(battle)
	var context: DraftContext = battle.draft_context()
	var fresh: Array[DraftCard] = []
	if _chest(battle):
		fresh = DraftPool.draw_items(
			context, battle.loot_rng, cards.size(), context.item_weight, cards
		)
	else:
		fresh = DraftPool.draw(context, battle.draft_rng, cards.size(), cards)
	for card: DraftCard in cards:
		if fresh.size() >= cards.size():
			break
		if (
			_chest(battle)
			and DraftPool.is_god_card(card)
			and DraftPool.god_card_count(fresh) >= context.god_max_per_chest
		):
			continue
		fresh.append(card)
	_set_cards(battle, fresh)
	battle.privileges.spend(DraftPrivileges.REROLL_ALL)
	return true


static func can_reroll_card(battle: Battle, index: int) -> bool:
	var cards: Array[DraftCard] = shown(battle)
	if battle.privileges.uses(DraftPrivileges.REROLL_CARD) <= 0:
		return false
	if index < 0 or index >= cards.size():
		return false
	return not (
		DraftPool
		. replacement_pool(battle.draft_context(), cards, index, _chest(battle), true)
		. is_empty()
	)


static func reroll_card(battle: Battle, index: int) -> bool:
	if not can_reroll_card(battle, index):
		return false
	var cards: Array[DraftCard] = shown(battle).duplicate()
	cards[index] = DraftPool.replacement(
		battle.draft_context(), _rng(battle), cards, index, _chest(battle), true
	)
	_set_cards(battle, cards)
	battle.privileges.spend(DraftPrivileges.REROLL_CARD)
	return true


static func can_banish(battle: Battle, index: int) -> bool:
	var cards: Array[DraftCard] = shown(battle)
	if battle.privileges.uses(DraftPrivileges.BANISH) <= 0:
		return false
	if index < 0 or index >= cards.size():
		return false
	var target: String = DraftPrivileges.target_of(cards[index])
	for card: DraftCard in cards:
		if DraftPrivileges.target_of(card) != target:
			return true
	var context: DraftContext = _banished_context(battle, target)
	return not DraftPool.replacement_pool(context, cards, index, _chest(battle), false).is_empty()


static func banish(battle: Battle, index: int) -> bool:
	if not can_banish(battle, index):
		return false
	var cards: Array[DraftCard] = shown(battle).duplicate()
	var target: String = DraftPrivileges.target_of(cards[index])
	var context: DraftContext = _banished_context(battle, target)
	var result: Array[DraftCard] = []
	for k: int in cards.size():
		if DraftPrivileges.target_of(cards[k]) != target:
			result.append(cards[k])
			continue
		var replacement: DraftCard = DraftPool.replacement(
			context, _rng(battle), cards, k, _chest(battle), false
		)
		if replacement != null:
			result.append(replacement)
			# 下一張要換的卡不可以和這張重複。
			cards[k] = replacement
	battle.privileges.banished.append(target)
	var focused_at: int = battle.privileges.focused.find(target)
	if focused_at >= 0:
		battle.privileges.focused.remove_at(focused_at)
	_set_cards(battle, result)
	battle.privileges.spend(DraftPrivileges.BANISH)
	return true


static func can_focus(battle: Battle, index: int) -> bool:
	var cards: Array[DraftCard] = shown(battle)
	if battle.privileges.uses(DraftPrivileges.FOCUS) <= 0:
		return false
	if index < 0 or index >= cards.size():
		return false
	return not battle.privileges.focused.has(DraftPrivileges.target_of(cards[index]))


static func focus(battle: Battle, index: int) -> bool:
	if not can_focus(battle, index):
		return false
	battle.privileges.focused.append(DraftPrivileges.target_of(shown(battle)[index]))
	battle.privileges.spend(DraftPrivileges.FOCUS)
	return true


## 這張卡的對象是否專注中（卡上標示 ×3）。
static func is_focused(battle: Battle, card: DraftCard) -> bool:
	return battle.privileges.focused.has(DraftPrivileges.target_of(card))


static func _chest(battle: Battle) -> bool:
	return battle.draft_mode() == Battle.DRAFT_CHEST


static func _rng(battle: Battle) -> Rng:
	return battle.loot_rng if _chest(battle) else battle.draft_rng


static func _set_cards(battle: Battle, cards: Array[DraftCard]) -> void:
	if _chest(battle):
		battle.chest_cards = cards
	else:
		BattleDraft.keep_floor(battle, cards)
		battle.draft_cards = cards


static func _banished_context(battle: Battle, target: String) -> DraftContext:
	var context: DraftContext = battle.draft_context()
	context.banished.append(target)
	return context
