class_name DraftPool
extends RefCounted
## 升級三選一（04-architecture.md 第 8 節、S1.5-03～07、SX-03、SX-06）。純邏輯，不依賴場景樹。
##
## 候選池：
## - 新技能卡：本職業的技能中，「基礎技能（SX-03）或已解鎖」、還沒學會、目前武器能施放、沒被放逐；
##   技能欄滿 4 格後不再出現（SX-06）。
## - 強化卡：已學會的技能與普攻，各自資料 affix_pool 裡的每個詞條；達到張數上限的詞條不再出現
##   （資料的 max_stacks，0 = 不設上限）；貫穿機率合計達 75% 後不再出現（S1.5-07）。
##   數量拆成投射物、目標、脈衝三個詞條（SkillInstance.COUNT_AFFIXES），每個技能只會有其中幾種。
##   數量的上限（S1.5-05）：詞條的 cap 指向 caps 的鍵（card_projectiles 3、card_targets 4、card_pulses 4），
##   只算卡片給的量（context.card_counts）；到了就不再出現，剩下的量不足卡面數值時夾成剩下的量（count_room）。
##   詞條有 fixed_quality 時照擲品質、再改成那個品質（+投射物永遠普通 +1）。
## 權重【提案】：每個新技能 1；每個已有技能（含普攻）的強化卡合計 1，平均分給它可抽的詞條；
## 專注的技能 ×3。
## 抽三張【提案】：依權重不放回抽，同一個技能只出一張；不同技能不夠三個時，用同技能的其他詞條補，
## 仍不夠就少於三張（0 張時 Battle 直接跳過這次升級）。
## 新技能優先（SX-06 2026-11-27 修訂，draft 區段 new_skill_priority）：開啟時技能欄未滿，先從新技能卡
## 依權重抽（不重複），不足三張才照上面的規則補強化卡。重抽全部走 draw，同樣優先；重抽單張與放逐的
## 換卡（replacement_pool）照舊。
## 強化卡的品質依第 13 節的機率（含發現率）判定，數值依詞條的 scale 取值（affix_value）。新技能卡也擲品質（SX-17），
## 數值是學到時的品質加成（draft 區段的 new_skill_quality_bonus，依品質序號取值）。
##
## 寶箱（S1.6-02～04、SV-10）：item_candidates／draw_items。
## - 候選：這個職業抽得到的道具（資料的 classes；射程祝福只有劍士）；道具欄滿格（run_items.slots）後只剩已持有的。
## - 同性質道具（S1.6-02 的修訂）：持有某組（資料的 group）的任一件後，同組其他道具不再出現；
##   已持有那件的升級照出。
## - 權重【提案】：每件道具相同（run_items 的 item_weight）。抽三張不重複；不夠就少於三張。
## - 每張都有品質（同第 13 節，含發現率），數值 = 最小值 + (最大值 − 最小值) × 品質 ÷ 4。
## 神祇卡的權重（SX-07）：轉化、一般、雙效三類合計 god_chest_total（和道具權重直接相比，不乘 item_weight），
## 平均分給這一刻可出的神祇（god_share，每位一張卡）；專注的神祇再 ×3。同一個寶箱最多
## god_max_per_chest 張神祇卡，抽滿後只從道具抽（draw_items、replacement_pool、DraftActions.reroll_all）。
## 轉化神祇（S1.6-05～07、SX-07）：god_candidates。
## - 只出本局已擁有技能的神祇（S1.6-06；普攻沒有神祇，M-12），而且是這個職業的。
## - 一局只能有一位神祇（SX-07）：轉化神祇與一般神祇共用一個位置（held_god）。已經有神祇時只出同一位
##   （精煉，S1.6-07；一般神祇是累加）；沒有變換神祇特權時不出其他神祇，有特權時任何一位都會出。
## - 精煉到上限後不再出現。品質固定傳說；不佔道具欄。
## 一般神祇（D-15、SX-15、M-38）：blessing_candidates，每位一張卡，同時給兩個詞條。
## - 只出這個職業抽得到的（資料的 classes）；不佔道具欄；拿過的照樣出現（數值相加）；和轉化神祇一樣受 SX-07 限制。
## - 同一組卡裡同一位只出一張（DraftCard.conflicts_with）。品質擲一次，各詞條依自己的最小最大值線性取值。
## 雙效神祇（SX-30）：fortune_candidates，每位一張卡；規則同一般神祇。
## 抽選特權（S1.6-08）：放逐的技能、道具、神祇都不出現（已擁有的技能不出強化卡、已持有的道具
## 不出升級卡）；專注的權重 × 3。重抽與放逐的換卡用 replacement／replacement_pool（規則見該函式）。

## 專注的權重倍率（S1.6-08【規格】：×3）。
const FOCUS_MULTIPLIER: float = 3.0
const AFFIX_PIERCE: String = "pierce"
## 詞條數值的尺度（level_up.json 的 affixes[].scale）。
const SCALE_LINEAR: String = "linear"
const SCALE_MULTIPLIER: String = "multiplier"
const SCALE_INTEGER: String = "integer"
## 詞條的 fixed_quality：這個詞條的卡固定是這個品質序號。
const FIXED_QUALITY: String = "fixed_quality"
## draft 區段的開關：技能欄未滿時新技能優先（SX-06；鍵缺少時 false = 舊規則）。
const NEW_SKILL_PRIORITY: String = "new_skill_priority"


## 建立候選池（每張卡已含權重，還沒有品質）。
static func candidates(context: DraftContext) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	if context.slots_used < context.max_slots:
		for skill: Dictionary in context.class_skills:
			if _offers_new_skill(context, skill):
				result.append(
					DraftCard.new_skill(str(skill.get("id", "")), _weight(context, skill))
				)
	var upgradable: Array[Dictionary] = []
	if not context.basic_skill.is_empty():
		upgradable.append(context.basic_skill)
	for skill: Dictionary in context.class_skills:
		if context.owned.has(str(skill.get("id", ""))):
			upgradable.append(skill)
	for skill: Dictionary in upgradable:
		var skill_id: String = str(skill.get("id", ""))
		if context.banished.has(skill_id):
			continue
		var affixes: PackedStringArray = []
		for affix: Variant in skill.get("affix_pool", []):
			if _affix_available(context, skill_id, str(affix)):
				affixes.append(str(affix))
		for affix: String in affixes:
			result.append(
				DraftCard.affix(skill_id, affix, _weight(context, skill) / affixes.size())
			)
	return result


## 抽 count 張（見檔頭的規則），強化卡附上品質與數值。
## exclude：不抽這些卡（重抽全部時排除畫面上的卡）。
static func draw(
	context: DraftContext, rng: Rng, count: int, exclude: Array[DraftCard] = []
) -> Array[DraftCard]:
	var pool: Array[DraftCard] = without(candidates(context), exclude)
	var picked: Array[DraftCard] = []
	var used_skills: PackedStringArray = []
	# 新技能優先（SX-06 2026-11-27 修訂）：技能欄未滿時先抽新技能卡（滿欄時卡池沒有新技能卡）。
	# 關閉時完全不經過這一段（亂數用量和舊規則相同）。
	if bool(context.config.get(NEW_SKILL_PRIORITY, false)):
		while picked.size() < count:
			var card: DraftCard = _pick(_of_kind(pool, DraftCard.Kind.NEW_SKILL), rng)
			if card == null:
				break
			picked.append(card)
			used_skills.append(card.skill_id)
			pool.erase(card)
	# 第一輪：不同技能。
	while picked.size() < count:
		var allowed: Array[DraftCard] = []
		for card: DraftCard in pool:
			if not used_skills.has(card.skill_id):
				allowed.append(card)
		var card: DraftCard = _pick(allowed, rng)
		if card == null:
			break
		picked.append(card)
		used_skills.append(card.skill_id)
		pool.erase(card)
	# 第二輪：不夠三張時，用已出現技能的其他詞條補。
	while picked.size() < count:
		var card: DraftCard = _pick(pool, rng)
		if card == null:
			break
		picked.append(card)
		pool.erase(card)
	for card: DraftCard in picked:
		finish(context, rng, card)
	return picked


## 寶箱的候選道具（每張卡已含權重與是否為升級，還沒有品質）。
static func item_candidates(context: DraftContext, item_weight: float = 1.0) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	var held_groups: PackedStringArray = []
	for data: Dictionary in context.items:
		if context.owned_items.has(str(data.get("id", ""))):
			held_groups.append(item_group(data))
	for data: Dictionary in context.items:
		var item_id: String = str(data.get("id", ""))
		if not RunInventory.allowed_for(data, context.class_id):
			continue
		var owned: bool = context.owned_items.has(item_id)
		if not owned and (context.item_slots_full or held_groups.has(item_group(data))):
			continue
		if context.banished.has(item_id):
			continue
		result.append(DraftCard.item(item_id, owned, item_weight * _focus(context, item_id)))
	return result


## 道具的組別（資料的 group；沒寫時自成一組，組名 = 道具 ID）。
static func item_group(data: Dictionary) -> String:
	var group: String = str(data.get("group", ""))
	return group if not group.is_empty() else str(data.get("id", ""))


## 這一刻寶箱可出的神祇（三類合計）每位分到的權重 = god_chest_total ÷ 位數；沒有可出的神祇時是 0。
## 是 0 時三個 *_candidates 都回傳空的（神祇卡不進卡池、不用亂數）。
static func god_share(context: DraftContext) -> float:
	var count: int = 0
	for data: Dictionary in context.gods:
		if _offers_god(context, data):
			count += 1
	for data: Dictionary in context.blessings:
		if _offers_blessing(context, data) and not RunBlessings.affixes_of(data).is_empty():
			count += 1
	for data: Dictionary in context.fortune_gods:
		if _offers_blessing(context, data):
			count += 1
	return context.god_chest_total / count if count > 0 else 0.0


## 寶箱的候選神祇。
static func god_candidates(context: DraftContext) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	var share: float = god_share(context)
	if share <= 0.0:
		return result
	for data: Dictionary in context.gods:
		if not _offers_god(context, data):
			continue
		var god_id: String = str(data.get("id", ""))
		result.append(
			DraftCard.god(god_id, god_id == context.active_god, share * _focus(context, god_id))
		)
	return result


## 寶箱的候選一般神祇：每位一張卡（同時給素質與戰鬥數值，M-38）。
static func blessing_candidates(context: DraftContext) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	var share: float = god_share(context)
	if share <= 0.0:
		return result
	for data: Dictionary in context.blessings:
		if not _offers_blessing(context, data) or RunBlessings.affixes_of(data).is_empty():
			continue
		var god_id: String = str(data.get("id", ""))
		var owned: bool = context.owned_blessings.has(god_id)
		result.append(DraftCard.blessing(god_id, owned, share * _focus(context, god_id)))
	return result


## 寶箱的候選雙效神祇：每位一張卡。
static func fortune_candidates(context: DraftContext) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	var share: float = god_share(context)
	if share <= 0.0:
		return result
	for data: Dictionary in context.fortune_gods:
		if not _offers_blessing(context, data):
			continue
		var god_id: String = str(data.get("id", ""))
		var owned: bool = context.owned_blessings.has(god_id)
		result.append(DraftCard.fortune(god_id, owned, share * _focus(context, god_id)))
	return result


## 這張卡是不是神祇卡（轉化、一般、雙效；每箱上限 god_max_per_chest 算的就是這些）。
static func is_god_card(card: DraftCard) -> bool:
	return (
		card.kind in [DraftCard.Kind.GOD, DraftCard.Kind.GOD_BLESSING, DraftCard.Kind.GOD_FORTUNE]
	)


## cards 裡有幾張神祇卡。
static func god_card_count(cards: Array[DraftCard]) -> int:
	var count: int = 0
	for card: DraftCard in cards:
		if is_god_card(card):
			count += 1
	return count


## 拿掉神祇卡，只留道具卡。
static func without_gods(cards: Array[DraftCard]) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	for card: DraftCard in cards:
		if not is_god_card(card):
			result.append(card)
	return result


## 寶箱的候選池：道具 + 神祇 + 一般神祇 + 雙效神祇。
static func chest_candidates(context: DraftContext, item_weight: float = 1.0) -> Array[DraftCard]:
	var pool: Array[DraftCard] = item_candidates(context, item_weight)
	pool.append_array(god_candidates(context))
	pool.append_array(blessing_candidates(context))
	pool.append_array(fortune_candidates(context))
	return pool


## 寶箱抽 count 張不重複的卡（同一位一般神祇只出一張；神祇卡最多 god_max_per_chest 張），附上品質與數值。
static func draw_items(
	context: DraftContext,
	rng: Rng,
	count: int,
	item_weight: float = 1.0,
	exclude: Array[DraftCard] = []
) -> Array[DraftCard]:
	var pool: Array[DraftCard] = without(chest_candidates(context, item_weight), exclude)
	var picked: Array[DraftCard] = []
	while picked.size() < count:
		if god_card_count(picked) >= context.god_max_per_chest:
			pool = without_gods(pool)
		var card: DraftCard = _pick(pool, rng)
		if card == null:
			break
		picked.append(card)
		pool = without(pool, [card])
	for card: DraftCard in picked:
		finish(context, rng, card)
	return picked


## 抽中之後擲品質與數值：強化卡依詞條、道具卡依道具的最小最大值、一般神祇卡依那個詞條的最小最大值、
## 新技能卡依品質加成表；（轉化）神祇卡不用。
static func finish(context: DraftContext, rng: Rng, card: DraftCard) -> void:
	if card.kind == DraftCard.Kind.GOD:
		return
	card.quality = roll_quality(context, rng)
	if card.kind == DraftCard.Kind.AFFIX:
		var spec: Dictionary = context.affix_table.get(card.affix_id, {})
		if spec.has(FIXED_QUALITY):
			card.quality = int(spec[FIXED_QUALITY])
	set_value(context, card)


## 保底品質（號角守成的免費三選一，SX-42）：cards 裡沒有一張達到 floor 時，隨機挑一張品質可變的卡
## （不是 fixed_quality 的詞條、不是轉化神祇卡）改成 floor 品質並重算數值。已有一張達到、或沒有可改的卡時不動，也不用亂數。
static func raise_to_floor(
	context: DraftContext, rng: Rng, cards: Array[DraftCard], floor_quality: int
) -> void:
	var eligible: Array[DraftCard] = []
	for card: DraftCard in cards:
		if card.quality >= floor_quality:
			return
		if card.kind == DraftCard.Kind.GOD:
			continue
		if (
			card.kind != DraftCard.Kind.AFFIX
			or not context.affix_table.get(card.affix_id, {}).has(FIXED_QUALITY)
		):
			eligible.append(card)
	if eligible.is_empty():
		return
	var chosen: DraftCard = eligible[rng.randi_range(0, eligible.size() - 1)]
	chosen.quality = floor_quality
	set_value(context, chosen)


## 依卡片目前的品質算數值（finish 擲完品質之後、raise_to_floor 改品質之後）。
static func set_value(context: DraftContext, card: DraftCard) -> void:
	if card.kind == DraftCard.Kind.NEW_SKILL:
		card.value = new_skill_bonus(context.config, card.quality)
	elif card.kind == DraftCard.Kind.AFFIX:
		card.value = affix_value(context, card.affix_id, card.quality)
		var room: float = count_room(context, card.skill_id, card.affix_id)
		if room >= 0.0:
			card.value = minf(card.value, room)
	elif card.kind == DraftCard.Kind.ITEM:
		var data: Dictionary = {}
		for entry: Dictionary in context.items:
			if str(entry.get("id", "")) == card.item_id:
				data = entry
				break
		card.value = Formulas.quality_value(
			float(data.get("min", 0.0)), float(data.get("max", 0.0)), card.quality
		)
	elif card.kind == DraftCard.Kind.GOD_BLESSING or card.kind == DraftCard.Kind.GOD_FORTUNE:
		card.values.clear()
		var table: Array[Dictionary] = (
			context.blessings if card.kind == DraftCard.Kind.GOD_BLESSING else context.fortune_gods
		)
		for entry: Dictionary in table:
			if str(entry.get("id", "")) != card.item_id:
				continue
			for affix: Dictionary in RunBlessings.affixes_of(entry):
				card.values.append(
					Formulas.quality_value(
						float(affix.get("min", 0.0)), float(affix.get("max", 0.0)), card.quality
					)
				)


## 換掉畫面上第 index 張卡時可以換成的卡：
## - 寶箱：其他道具或神祇（「同欄位換道具」），不含畫面上已有的卡；其他卡的神祇卡已達每箱上限時只換道具。
## - 寶箱、narrow、一般神祇卡：同一位神祇的那張卡（使用者指定「含原本那個」，品質重擲）。
## - 升級、narrow（重抽單張）：強化卡換成同技能的任一個可抽詞條，**含原本那個**（使用者指定，
##   品質重擲）；新技能卡換成其他新技能（不含畫面上已有的）。
## - 升級、放逐後補位：整個卡池，優先其他卡沒有出現的技能（一個技能一張）。
static func replacement_pool(
	context: DraftContext, shown: Array[DraftCard], index: int, chest: bool, narrow: bool
) -> Array[DraftCard]:
	var old: DraftCard = shown[index]
	var result: Array[DraftCard] = []
	if chest and narrow and old.kind == DraftCard.Kind.GOD_BLESSING:
		for card: DraftCard in blessing_candidates(context):
			if card.item_id == old.item_id:
				result.append(card)
		return result
	if chest:
		var rest: Array[DraftCard] = shown.duplicate()
		rest.remove_at(index)
		var pool: Array[DraftCard] = without(chest_candidates(context, context.item_weight), shown)
		return without_gods(pool) if god_card_count(rest) >= context.god_max_per_chest else pool
	if narrow and old.kind == DraftCard.Kind.AFFIX:
		# 強化卡（S1.6-08 補充）：同技能目前可抽的全部詞條，含原本那個（可能抽到一樣的）；
		# 只排除畫面上的其他卡。
		var others: Array[DraftCard] = shown.duplicate()
		others.remove_at(index)
		for card: DraftCard in without(candidates(context), others):
			if card.kind == DraftCard.Kind.AFFIX and card.skill_id == old.skill_id:
				result.append(card)
		return result
	var pool: Array[DraftCard] = without(candidates(context), shown)
	if narrow:
		for card: DraftCard in pool:
			if card.kind != old.kind:
				continue
			if card.kind == DraftCard.Kind.AFFIX and card.skill_id != old.skill_id:
				continue
			result.append(card)
		return result
	var others: PackedStringArray = []
	for k: int in shown.size():
		if k != index:
			others.append(shown[k].skill_id)
	for card: DraftCard in pool:
		if not others.has(card.skill_id):
			result.append(card)
	return result if not result.is_empty() else pool


## 從 replacement_pool 依權重抽一張並擲品質；沒有可換的卡時回傳 null（不用到亂數）。
static func replacement(
	context: DraftContext, rng: Rng, shown: Array[DraftCard], index: int, chest: bool, narrow: bool
) -> DraftCard:
	var pool: Array[DraftCard] = replacement_pool(context, shown, index, chest, narrow)
	if pool.is_empty():
		return null
	var card: DraftCard = _pick(pool, rng)
	finish(context, rng, card)
	return card


## pool 裡和 exclude 都不衝突的卡（不同的卡；一般神祇是不同的神祇）。
static func without(pool: Array[DraftCard], exclude: Array[DraftCard]) -> Array[DraftCard]:
	if exclude.is_empty():
		return pool
	var result: Array[DraftCard] = []
	for card: DraftCard in pool:
		var excluded: bool = false
		for other: DraftCard in exclude:
			if card.conflicts_with(other):
				excluded = true
				break
		if not excluded:
			result.append(card)
	return result


## 依第 13 節的機率（含發現率）擲品質序號 0～4（QualityModel：發現率模型在 quality 區段）。
static func roll_quality(context: DraftContext, rng: Rng) -> int:
	return QualityModel.roll(context.config, context.discovery, rng)


## 新技能卡在某品質的加成（draft 區段的 new_skill_quality_bonus；沒有這個欄位時是 0）。
static func new_skill_bonus(config: Dictionary, quality: int) -> float:
	return _by_quality(config.get("new_skill_quality_bonus", []), quality)


## 強化卡的詞條另外給的技能傷害（詞條資料的 quality_damage，依品質序號取值；數量卡用，沒有時是 0）。
static func affix_quality_damage(affix_table: Dictionary, affix_id: String, quality: int) -> float:
	var spec: Dictionary = affix_table.get(affix_id, {})
	return _by_quality(spec.get("quality_damage", []), quality)


static func _by_quality(list: Variant, quality: int) -> float:
	if not list is Array or (list as Array).is_empty() or quality < 0:
		return 0.0
	var values: Array = list
	return float(values[mini(quality, values.size() - 1)])


## 詞條在某品質的數值，依詞條的 scale（data/draft/level_up.json；沒寫時是 linear）：
## - linear：第 13 節，最小值 + (最大值 − 最小值) × 品質 ÷ 4。
## - multiplier：base × quality 區段的 upgrade_multipliers[品質]；傳說依 legendary_upgrade_mode
##   （dual_epic_plus_rare = base × (史詩倍率 + 稀有倍率)，QualityModel.upgrade_factor）。
## - integer：quality 區段的 integer_upgrades[品質]（整數；傳說 dual = 史詩值 + 稀有值）。
static func affix_value(context: DraftContext, affix_id: String, quality: int) -> float:
	var spec: Dictionary = context.affix_table.get(affix_id, {})
	match str(spec.get("scale", SCALE_LINEAR)):
		SCALE_MULTIPLIER:
			return (
				float(spec.get("base", 0.0)) * QualityModel.upgrade_factor(context.config, quality)
			)
		SCALE_INTEGER:
			return float(QualityModel.integer_upgrade(context.config, quality))
	return Formulas.quality_value(float(spec.get("min", 0.0)), float(spec.get("max", 0.0)), quality)


## 傳說 dual 的強化卡的兩個組成值 [史詩值, 稀有值]（卡面列出「史詩 + 稀有」用）；不是 multiplier 或
## integer 尺度、不是傳說或模式不是 dual 時回傳空陣列。
static func legendary_parts(
	context: DraftContext, affix_id: String, quality: int
) -> PackedFloat32Array:
	var spec: Dictionary = context.affix_table.get(affix_id, {})
	var scale: String = str(spec.get("scale", SCALE_LINEAR))
	if scale == SCALE_INTEGER:
		return QualityModel.integer_parts(context.config, quality)
	if scale != SCALE_MULTIPLIER:
		return PackedFloat32Array()
	var parts: PackedFloat32Array = QualityModel.legendary_parts(context.config, quality)
	var base: float = float(spec.get("base", 0.0))
	for index: int in parts.size():
		parts[index] *= base
	return parts


## 這個詞條在這個技能還能給多少（詞條的 cap 指向 context.caps 的鍵，只算卡片給的量）；
## 沒有上限時回傳 -1。
static func count_room(context: DraftContext, skill_id: String, affix_id: String) -> float:
	var spec: Dictionary = context.affix_table.get(affix_id, {})
	var cap: float = context.caps.limit(str(spec.get("cap", "")))
	if cap <= 0.0:
		return -1.0
	var given: Dictionary = context.card_counts.get(skill_id, {})
	return maxf(0.0, cap - float(given.get(affix_id, 0.0)))


static func _offers_new_skill(context: DraftContext, skill: Dictionary) -> bool:
	var skill_id: String = str(skill.get("id", ""))
	if context.owned.has(skill_id) or context.banished.has(skill_id):
		return false
	if not bool(skill.get("is_basic_skill", false)) and not context.unlocked.has(skill_id):
		return false
	return _castable(context, skill)


## 目前的武器能不能施放（不能施放的技能不出新技能卡，否則會佔一格卻永遠不發動）。
static func _castable(context: DraftContext, skill: Dictionary) -> bool:
	return StartSkill.castable(skill, context.weapon_class, context.has_shield)


static func _affix_available(context: DraftContext, skill_id: String, affix: String) -> bool:
	if not context.affix_table.has(affix):
		return false
	var stacks: Dictionary = context.affix_stacks.get(skill_id, {})
	var max_stacks: int = int((context.affix_table[affix] as Dictionary).get("max_stacks", 0))
	if max_stacks > 0 and int(stacks.get(affix, 0)) >= max_stacks:
		return false
	if is_zero_approx(count_room(context, skill_id, affix)):
		return false
	if affix == AFFIX_PIERCE:
		return float(context.pierce_totals.get(skill_id, 0.0)) < context.pierce_cap
	return true


## 本局目前的神祇（轉化神祇優先，其次是拿過的一般神祇；沒有時為空字串）。
static func held_god(context: DraftContext) -> String:
	if not context.active_god.is_empty():
		return context.active_god
	return context.owned_blessings[0] if not context.owned_blessings.is_empty() else ""


## 轉化神祇能不能出現：本職業、本局已擁有對應技能、SX-07、精煉未滿、沒被放逐。
static func _offers_god(context: DraftContext, data: Dictionary) -> bool:
	var god_id: String = str(data.get("id", ""))
	var skill_id: String = str(data.get("skill", ""))
	if str(data.get("class", "")) != context.class_id:
		return false
	if not context.owned.has(skill_id):
		return false
	if not _god_allowed(context, god_id) or context.banished.has(god_id):
		return false
	return god_id != context.active_god or context.god_refine < context.god_max_refine


## 一般神祇與雙效神祇能不能出現：本職業抽得到、沒被放逐、SX-07。
static func _offers_blessing(context: DraftContext, data: Dictionary) -> bool:
	var god_id: String = str(data.get("id", ""))
	if not RunInventory.allowed_for(data, context.class_id) or context.banished.has(god_id):
		return false
	return _god_allowed(context, god_id)


## SX-07：沒有神祇、就是目前那一位、或有變換神祇特權時才出現。
static func _god_allowed(context: DraftContext, god_id: String) -> bool:
	var held: String = held_god(context)
	return held.is_empty() or held == god_id or context.god_swap


static func _weight(context: DraftContext, skill: Dictionary) -> float:
	return _focus(context, str(skill.get("id", "")))


static func _focus(context: DraftContext, target_id: String) -> float:
	return FOCUS_MULTIPLIER if context.focused.has(target_id) else 1.0


static func _of_kind(cards: Array[DraftCard], kind: DraftCard.Kind) -> Array[DraftCard]:
	var result: Array[DraftCard] = []
	for card: DraftCard in cards:
		if card.kind == kind:
			result.append(card)
	return result


static func _pick(cards: Array[DraftCard], rng: Rng) -> DraftCard:
	if cards.is_empty():
		return null
	var weights: PackedFloat32Array = []
	for card: DraftCard in cards:
		weights.append(card.weight)
	var index: int = rng.pick_weighted(weights)
	return cards[index] if index >= 0 else null
