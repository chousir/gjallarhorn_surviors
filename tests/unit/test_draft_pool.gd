extends GutTest
## 升級三選一（core/draft，S1.5-03～07、SX-03、SX-06、03-formulas.md 第 13 節）：品質機率、候選池的過濾、
## 上限規則，以及固定種子抽樣一萬次確認所有規則都成立。用實際的技能與詞條資料。

const SAMPLES: int = 10000
const EPSILON: float = 0.001


func _context(
	class_id: String, owned: PackedStringArray, unlocked: PackedStringArray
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
	return context


## 測上限規則用：數量卡改成最多 cap 張（資料的 max_stacks；現行資料是 0 = 不設上限）。
func _with_count_cap(context: DraftContext, cap: int) -> DraftContext:
	var table: Dictionary = context.affix_table.duplicate(true)
	for affix_id: String in SkillInstance.COUNT_AFFIXES:
		(table[affix_id] as Dictionary)["max_stacks"] = cap
	context.affix_table = table
	return context


func _ids(cards: Array[DraftCard], kind: DraftCard.Kind) -> PackedStringArray:
	var ids: PackedStringArray = []
	for card: DraftCard in cards:
		if card.kind == kind:
			ids.append(card.skill_id)
	ids.sort()
	return ids


# ---- 品質 ----


## 舊的移轉模型（discovery_model = shift）的測試向量，用明確參數（現行資料是指數模型，見 test_quality_rules）。
func test_quality_weights_shift_with_discovery() -> void:
	var base: PackedFloat32Array = PackedFloat32Array([50.0, 28.0, 15.0, 6.0, 1.0])
	var shift: float = 5.0
	var split: PackedFloat32Array = PackedFloat32Array([2.0, 1.5, 1.0, 0.5])
	assert_eq(Formulas.quality_weights(0.0, base, shift, split), base, "發現率 0：50／28／15／6／1")
	var ten: PackedFloat32Array = Formulas.quality_weights(0.1, base, shift, split)
	for index: int in 5:
		assert_almost_eq(
			ten[index], [45.0, 30.0, 16.5, 7.0, 1.5][index], EPSILON, "發現率 10%% 第 %d 種品質" % index
		)
	var full: PackedFloat32Array = Formulas.quality_weights(1.0, base, shift, split)
	assert_almost_eq(full[0], 0.0, EPSILON, "發現率 100%：普通降到 0")
	assert_eq(Formulas.quality_weights(2.0, base, shift, split), full, "再高的發現率不再有效果")


# ---- 候選池 ----


func test_new_skill_cards_follow_sx03_and_weapon() -> void:
	var context: DraftContext = _context("swordsman", [], [])
	var ids: PackedStringArray = _ids(DraftPool.candidates(context), DraftCard.Kind.NEW_SKILL)
	assert_eq(
		ids, PackedStringArray(["sw_bash", "sw_provoke", "sw_whirlwind"]), "沒有解鎖時只有三個基礎技能（SX-03）"
	)
	context.unlocked = ["sw_spear_thrust", "sw_shield_slam", "sw_endure"]
	ids = _ids(DraftPool.candidates(context), DraftCard.Kind.NEW_SKILL)
	assert_true(ids.has("sw_endure"), "解鎖的技能進卡池")
	assert_true(ids.has("sw_shield_slam"), "持盾（預設單手劍 + 鳶盾）時有盾牌猛擊")
	assert_false(ids.has("sw_spear_thrust"), "沒拿長矛不出長矛貫刺")
	context.weapon_class = "spear"
	context.has_shield = false
	ids = _ids(DraftPool.candidates(context), DraftCard.Kind.NEW_SKILL)
	assert_true(ids.has("sw_spear_thrust"), "拿長矛就出長矛貫刺")
	assert_false(ids.has("sw_shield_slam"), "沒持盾就不出盾牌猛擊")


func test_full_slots_offer_only_upgrades() -> void:
	var context: DraftContext = _context(
		"swordsman",
		["sw_bash", "sw_whirlwind", "sw_provoke", "sw_endure"],
		["sw_endure", "sw_sword_wave"]
	)
	var cards: Array[DraftCard] = DraftPool.candidates(context)
	assert_eq(_ids(cards, DraftCard.Kind.NEW_SKILL).size(), 0, "4 格滿了只出強化卡（SX-06）")
	assert_gt(cards.size(), 0, "仍有強化卡")


func test_owned_skill_weights_sum_to_one() -> void:
	var context: DraftContext = _context("mage", ["mg_fire_ball"], [])
	var total: float = 0.0
	for card: DraftCard in DraftPool.candidates(context):
		if card.skill_id == "mg_fire_ball":
			total += card.weight
	assert_almost_eq(total, 1.0, EPSILON, "一個已有技能的強化卡權重合計 1")


func test_caps_remove_count_and_pierce() -> void:
	var context: DraftContext = _with_count_cap(_context("mage", ["mg_fire_ball"], []), 3)
	context.affix_stacks = {"mg_fire_ball": {"projectiles": 3}}
	context.pierce_totals = {"mg_fire_ball": 0.75}
	context.pierce_cap = 0.75
	for card: DraftCard in DraftPool.candidates(context):
		assert_false(
			card.skill_id == "mg_fire_ball" and card.affix_id in ["projectiles", "pierce"],
			"資料寫上限 3 時數量 +3、貫穿 75%% 之後不再出現：%s" % card.affix_id
		)


## 魔力彈的數量卡（S1.5-05）：抽到的卡每張 +1 發（投射物卡固定普通）；卡片給的量到資料的上限
## （詞條的 cap 指向 caps；沒有 cap 時不設上限）後不再出現。
func test_magic_bolt_count_cards_follow_data_cap() -> void:
	assert_has(GameData.get_skill("mg_basic").get("affix_pool", []), "projectiles", "魔力彈的卡池有投射物")
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	var spec: Dictionary = GameData.affixes["projectiles"]
	var cap: int = int(caps.limit(str(spec.get("cap", ""))))
	var rng: Rng = Rng.new(3)
	for given: int in [0, 1, 2, 3, 10]:
		var context: DraftContext = _context("mage", [], [])
		context.caps = caps
		context.card_counts = {"mg_basic": {"projectiles": float(given)}}
		var offered: bool = false
		for card: DraftCard in DraftPool.candidates(context):
			if card.skill_id == "mg_basic" and card.affix_id == "projectiles":
				offered = true
				DraftPool.finish(context, rng, card)
				assert_almost_eq(card.value, 1.0, EPSILON, "每張 +1 發")
		var expected: bool = cap <= 0 or given < cap
		assert_eq(offered, expected, "卡片已給 %d 發時%s出數量卡" % [given, "" if expected else "不"])


func test_fewer_than_three_and_zero() -> void:
	var context: DraftContext = _with_count_cap(_context("swordsman", [], []), 3)
	context.class_skills = []
	# 卡池只有傷害、數量、射程的普攻，數量卡上限 3 張已拿滿：只剩傷害與射程兩個詞條。
	var basic: Dictionary = GameData.get_skill("sw_basic").duplicate(true)
	basic["affix_pool"] = ["damage", "targets", "range"]
	context.basic_skill = basic
	context.affix_stacks = {"sw_basic": {"targets": 3}}
	var cards: Array[DraftCard] = DraftPool.draw(context, Rng.new(1), 3)
	assert_eq(cards.size(), 2, "只剩普攻的兩個詞條：兩張")
	context.basic_skill = {}
	assert_eq(DraftPool.draw(context, Rng.new(1), 3).size(), 0, "沒有候選時 0 張")


# ---- 一萬次抽樣 ----


func test_sampling_respects_all_rules() -> void:
	var rng: Rng = Rng.new(20261119)
	var quality_counts: PackedInt32Array = [0, 0, 0, 0, 0]
	var affix_cards: int = 0
	var basic_count_cards: int = 0
	for sample: int in SAMPLES:
		var mage: DraftContext = _with_count_cap(
			_context("mage", ["mg_fire_ball", "mg_frost_bolt"], ["mg_blizzard"]), 3
		)
		mage.affix_stacks = {"mg_fire_ball": {"projectiles": 3}}
		# 這裡測品質分布與上限，要新技能與強化卡混著出（新技能優先另見 test_draft_priority）。
		mage.config[DraftPool.NEW_SKILL_PRIORITY] = false
		var cards: Array[DraftCard] = DraftPool.draw(mage, rng, 3)
		var skills: PackedStringArray = []
		for card: DraftCard in cards:
			if skills.has(card.skill_id):
				fail_test("同一組出現重複的技能：%s" % card.skill_id)
			skills.append(card.skill_id)
			if card.kind == DraftCard.Kind.NEW_SKILL:
				if not card.skill_id in ["mg_fire_bolt", "mg_einherjar_bolts", "mg_blizzard"]:
					fail_test("新技能卡只能是基礎技能或已解鎖的：%s" % card.skill_id)
			elif (GameData.affixes.get(card.affix_id, {}) as Dictionary).has("fixed_quality"):
				# 固定品質的詞條（+投射物永遠普通）不算進品質分布。
				if card.quality != int(GameData.affixes[card.affix_id]["fixed_quality"]):
					fail_test("%s 應該是固定品質" % card.affix_id)
				if card.skill_id == "mg_basic" and card.affix_id == "projectiles":
					basic_count_cards += 1
			else:
				affix_cards += 1
				quality_counts[card.quality] += 1
				if card.skill_id == "mg_basic" and card.affix_id == "projectiles":
					basic_count_cards += 1
				if card.skill_id == "mg_fire_ball" and card.affix_id == "projectiles":
					fail_test("資料寫上限 3 時，火球術的數量已 +3 仍出現數量卡")
		if cards.size() != 3:
			fail_test("應該抽到三張，實際 %d 張" % cards.size())
	assert_gt(basic_count_cards, 0, "魔力彈會出數量卡（S1.5-06 取消，共 %d 張）" % basic_count_cards)
	# 品質分布接近資料的基礎權重（發現率 0；容許 1.5 個百分點）。
	var weights: PackedFloat32Array = QualityModel.weights(_context("mage", [], []).config, 0.0)
	var weight_total: float = 0.0
	for weight: float in weights:
		weight_total += weight
	for quality: int in 5:
		assert_almost_eq(
			float(quality_counts[quality]) / affix_cards,
			weights[quality] / weight_total,
			0.015,
			"品質 %d 的比例" % quality
		)
	var full: DraftContext = _context(
		"swordsman", ["sw_bash", "sw_whirlwind", "sw_provoke", "sw_endure"], ["sw_endure"]
	)
	for sample: int in SAMPLES:
		for card: DraftCard in DraftPool.draw(full, rng, 3):
			if card.kind == DraftCard.Kind.NEW_SKILL:
				fail_test("技能欄滿了仍出現新技能卡")
	pass_test("一萬次抽樣完成")
