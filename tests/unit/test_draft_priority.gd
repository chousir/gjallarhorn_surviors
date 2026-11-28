extends GutTest
## 新技能優先（SX-06 2026-11-27 修訂）與卡池規則（8 類技能不出非法詞條）。
## 優先的規則用明確參數（config 的 new_skill_priority 直接指定），技能與詞條是現行資料；
## 最後一項確認現行資料打開了開關。

const SAMPLES: int = 1000
const TYPE_SAMPLES: int = 2000
## 加上三個基礎技能，學得到 6 個新技能（預設單手劍持盾）。
const SWORD_UNLOCKED: PackedStringArray = ["sw_sword_wave", "sw_shield_slam", "sw_endure"]


func _context(
	class_id: String, owned: PackedStringArray, unlocked: PackedStringArray, priority: Variant
) -> DraftContext:
	var context: DraftContext = DraftContext.new()
	var class_data: Dictionary = GameData.get_class_data(class_id)
	for skill_id: String in GameData.skills:
		var skill: Dictionary = GameData.skills[skill_id]
		if str(skill.get("class", "")) != class_id:
			continue
		if str(skill.get("behavior", "")) == "basic_attack":
			context.basic_skill = skill
		else:
			context.class_skills.append(skill)
	context.owned = owned
	context.slots_used = owned.size()
	context.unlocked = unlocked
	context.weapon_class = str(class_data.get("default_weapon", ""))
	context.has_shield = bool(class_data.get("default_shield", false))
	context.affix_table = GameData.affixes
	context.config = GameData.get_balance_section("draft").merged(
		GameData.get_balance_section("quality")
	)
	context.config.erase(DraftPool.NEW_SKILL_PRIORITY)
	if priority != null:
		context.config[DraftPool.NEW_SKILL_PRIORITY] = bool(priority)
	return context


func _kinds(cards: Array[DraftCard], kind: DraftCard.Kind) -> int:
	var total: int = 0
	for card: DraftCard in cards:
		if card.kind == kind:
			total += 1
	return total


func _signature(cards: Array[DraftCard]) -> String:
	var parts: PackedStringArray = []
	for card: DraftCard in cards:
		parts.append(
			"%d:%s:%s:%d:%.4f" % [card.kind, card.skill_id, card.affix_id, card.quality, card.value]
		)
	return "|".join(parts)


# ---- 新技能優先 ----


func test_open_slots_draw_new_skills_first() -> void:
	var context: DraftContext = _context("swordsman", [], SWORD_UNLOCKED, true)
	var rng: Rng = Rng.new(7)
	for sample: int in SAMPLES:
		var cards: Array[DraftCard] = DraftPool.draw(context, rng, 3)
		var skills: Dictionary = {}
		for card: DraftCard in cards:
			skills[card.skill_id] = true
		if cards.size() != 3 or _kinds(cards, DraftCard.Kind.NEW_SKILL) != 3 or skills.size() != 3:
			fail_test("學得到 6 個新技能時三張都是不重複的新技能：%s" % _signature(cards))
			return
	pass_test("%d 次都是三張新技能" % SAMPLES)


func test_too_few_new_skills_top_up_with_upgrades() -> void:
	# 學會了重擊與旋風斬、沒有解鎖：學得到的新技能只剩挑釁。
	var context: DraftContext = _context("swordsman", ["sw_bash", "sw_whirlwind"], [], true)
	var rng: Rng = Rng.new(11)
	for sample: int in SAMPLES:
		var cards: Array[DraftCard] = DraftPool.draw(context, rng, 3)
		if cards.size() != 3 or _kinds(cards, DraftCard.Kind.NEW_SKILL) != 1:
			fail_test("一張新技能 + 兩張強化：%s" % _signature(cards))
			return
		if cards[0].kind != DraftCard.Kind.NEW_SKILL or cards[0].skill_id != "sw_provoke":
			fail_test("新技能卡排在第一張而且是挑釁：%s" % _signature(cards))
			return
		if cards[1].skill_id == cards[2].skill_id:
			fail_test("補上的強化卡仍然先選不同技能：%s" % _signature(cards))
			return
	pass_test("%d 次都是一張新技能 + 兩張不同技能的強化" % SAMPLES)


func test_full_slots_only_upgrades() -> void:
	var owned: PackedStringArray = ["sw_bash", "sw_whirlwind", "sw_provoke", "sw_endure"]
	var context: DraftContext = _context("swordsman", owned, SWORD_UNLOCKED, true)
	var rng: Rng = Rng.new(13)
	for sample: int in SAMPLES:
		if _kinds(DraftPool.draw(context, rng, 3), DraftCard.Kind.NEW_SKILL) > 0:
			fail_test("技能欄滿 4 格仍出新技能卡")
			return
	pass_test("滿欄只出強化卡")


func test_focus_and_banish_still_apply() -> void:
	# 專注（×3）：學得到三個基礎技能、只抽一張時，專注的那個佔 3／5。
	var context: DraftContext = _context("swordsman", [], [], true)
	context.focused = ["sw_provoke"]
	var rng: Rng = Rng.new(17)
	var hits: int = 0
	var draws: int = 5000
	for sample: int in draws:
		if DraftPool.draw(context, rng, 1)[0].skill_id == "sw_provoke":
			hits += 1
	assert_almost_eq(float(hits) / draws, 0.6, 0.03, "專注的新技能 ×3（%d／%d）" % [hits, draws])
	# 放逐：放逐的技能不出現；剩兩個新技能時第三張補強化卡。
	context.focused = []
	context.banished = ["sw_provoke"]
	for sample: int in SAMPLES:
		var cards: Array[DraftCard] = DraftPool.draw(context, rng, 3)
		for card: DraftCard in cards:
			if card.skill_id == "sw_provoke":
				fail_test("放逐的技能不出現")
				return
		if _kinds(cards, DraftCard.Kind.NEW_SKILL) != 2 or cards.size() != 3:
			fail_test("兩個新技能 + 一張強化：%s" % _signature(cards))
			return
	pass_test("專注與放逐照舊")


func test_reroll_all_keeps_priority() -> void:
	# 重抽全部（draw 帶 exclude）：排除畫面上的三張新技能後，剩下的三個新技能仍然優先。
	var context: DraftContext = _context("swordsman", [], SWORD_UNLOCKED, true)
	var rng: Rng = Rng.new(19)
	for sample: int in SAMPLES:
		var shown: Array[DraftCard] = DraftPool.draw(context, rng, 3)
		var fresh: Array[DraftCard] = DraftPool.draw(context, rng, 3, shown)
		if _kinds(fresh, DraftCard.Kind.NEW_SKILL) != 3:
			fail_test("重抽全部後三張仍是新技能：%s" % _signature(fresh))
			return
		for card: DraftCard in fresh:
			for old: DraftCard in shown:
				if card.skill_id == old.skill_id:
					fail_test("重抽全部不會抽到畫面上的技能")
					return
	pass_test("重抽全部同樣新技能優先")


func test_switch_off_is_old_rule() -> void:
	# 鍵缺少與 false 完全相同（同一個種子抽到一樣的卡，亂數用量不變）；舊規則下新技能與強化卡混著出。
	var missing: DraftContext = _context("swordsman", ["sw_bash"], SWORD_UNLOCKED, null)
	var off: DraftContext = _context("swordsman", ["sw_bash"], SWORD_UNLOCKED, false)
	var rng_a: Rng = Rng.new(23)
	var rng_b: Rng = Rng.new(23)
	var mixed: int = 0
	for sample: int in SAMPLES:
		var a: Array[DraftCard] = DraftPool.draw(missing, rng_a, 3)
		var b: Array[DraftCard] = DraftPool.draw(off, rng_b, 3)
		if _signature(a) != _signature(b):
			fail_test("鍵缺少與 false 抽到不同的卡")
			return
		if _kinds(a, DraftCard.Kind.AFFIX) > 0:
			mixed += 1
	assert_gt(mixed, 0, "關閉時技能欄未滿也會出強化卡（%d 次）" % mixed)


func test_live_data_turns_priority_on() -> void:
	assert_true(
		bool(GameData.get_balance_section("draft").get(DraftPool.NEW_SKILL_PRIORITY, false)),
		"現行資料：新技能優先"
	)


# ---- 8 類技能不出非法詞條（respones 第十節） ----


## 每一類技能（現行資料）都學會、技能欄裝滿，各抽 2000 次：強化卡的詞條都在 level_up.json 的
## tags[skill_type] 裡，而且每一類都真的抽到過強化卡。
func test_eight_skill_types_only_offer_legal_affixes() -> void:
	var tag_table: Dictionary = GameData.skill_tags.get("tags", {})
	assert_eq(tag_table.size(), 8, "8 類技能")
	var rng: Rng = Rng.new(20261128)
	for skill_type: String in tag_table:
		var legal: Array = tag_table[skill_type]
		var offered: int = 0
		for class_id: String in ["swordsman", "mage"]:
			var context: DraftContext = _type_context(class_id, skill_type)
			if context == null:
				continue
			for sample: int in TYPE_SAMPLES:
				for card: DraftCard in DraftPool.draw(context, rng, 3):
					if card.kind != DraftCard.Kind.AFFIX:
						fail_test("技能欄滿了仍出新技能卡")
						return
					var data: Dictionary = GameData.get_skill(card.skill_id)
					if str(data.get("skill_type", "")) != skill_type:
						fail_test("%s 不是 %s 類" % [card.skill_id, skill_type])
						return
					if not legal.has(card.affix_id):
						fail_test("%s（%s）出了非法詞條 %s" % [card.skill_id, skill_type, card.affix_id])
						return
					offered += 1
		assert_gt(offered, 0, "%s 類抽到過強化卡（%d 張）" % [skill_type, offered])


## 只有 skill_type 這一類的技能（含普攻）可以強化的卡池；這個職業沒有這一類時回傳 null。
func _type_context(class_id: String, skill_type: String) -> DraftContext:
	var context: DraftContext = _context(class_id, [], [], true)
	var of_type: Array[Dictionary] = []
	for skill: Dictionary in context.class_skills:
		if str(skill.get("skill_type", "")) == skill_type:
			of_type.append(skill)
	if str(context.basic_skill.get("skill_type", "")) != skill_type:
		context.basic_skill = {}
	if of_type.is_empty() and context.basic_skill.is_empty():
		return null
	context.class_skills = of_type
	for skill: Dictionary in of_type:
		context.owned.append(str(skill.get("id", "")))
	context.slots_used = context.max_slots
	return context
