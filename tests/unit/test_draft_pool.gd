extends GutTest
## 升級三選一（core/draft，S1.5-03～07、SX-03、SX-06、03-formulas.md 第 13 節）：品質機率、候選池的過濾、
## 上限規則，以及固定種子抽樣一萬次確認所有規則都成立；寶箱的同性質道具與神祇卡權重（S1.6-02、SX-07）。
## 用實際的技能、詞條與道具資料。

const SAMPLES: int = 10000
const EPSILON: float = 0.001
const CHEST_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
## 頻率的容許誤差（規劃書：目標 ±3%）。
const RATIO_TOLERANCE: float = 0.03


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
	context.unlocked = ["sw_shield_slam", "sw_endure"]
	ids = _ids(DraftPool.candidates(context), DraftCard.Kind.NEW_SKILL)
	assert_true(ids.has("sw_endure"), "解鎖的技能進卡池")
	assert_true(ids.has("sw_shield_slam"), "持盾（預設單手劍 + 鳶盾）時有盾牌猛擊")
	context.weapon_class = "two_hand_sword"
	context.has_shield = false
	ids = _ids(DraftPool.candidates(context), DraftCard.Kind.NEW_SKILL)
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


# ---- 寶箱：同性質道具、神祇卡的權重與每箱上限 ----


func _chest_battle(class_id: String = "swordsman") -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(CHEST_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(31),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.god_table = GameData.gods
	return battle


func _take_item(battle: Battle, item_id: String) -> void:
	assert_true(
		battle.add_item(item_id, float(GameData.run_items[item_id]["min"]), 0), "拿 %s" % item_id
	)


## 卡池裡每位神祇的權重合計（神祇 ID → 權重）。
func _god_weights(context: DraftContext) -> Dictionary:
	var weights: Dictionary = {}
	for card: DraftCard in DraftPool.chest_candidates(context, context.item_weight):
		if DraftPool.is_god_card(card):
			weights[card.item_id] = float(weights.get(card.item_id, 0.0)) + card.weight
	return weights


## 固定種子抽 SAMPLES 個寶箱：有神祇卡的比例；每箱最多一張神祇卡。
func _god_ratio(context: DraftContext, seed: int) -> float:
	var rng: Rng = Rng.new(seed)
	var hits: int = 0
	var over: int = 0
	for n: int in SAMPLES:
		var gods: int = DraftPool.god_card_count(
			DraftPool.draw_items(context, rng, 3, context.item_weight)
		)
		if gods > context.god_max_per_chest:
			over += 1
		if gods > 0:
			hits += 1
	assert_eq(over, 0, "每箱最多 %d 張神祇卡" % context.god_max_per_chest)
	return float(hits) / SAMPLES


## 同性質道具：持有同組的任一件後，同組其他道具不出現；已持有那件的升級照出；其他組不受影響。
func test_chest_item_groups() -> void:
	var battle: Battle = _chest_battle()
	_take_item(battle, "dish_str")
	_take_item(battle, "elx_damage")
	var offered: Dictionary = {}
	for card: DraftCard in DraftPool.item_candidates(battle.draft_context()):
		offered[card.item_id] = card.upgrade
	assert_true(bool(offered.get("dish_str", false)), "力量料理的升級照出")
	assert_true(bool(offered.get("elx_damage", false)), "傷害靈藥的升級照出")
	for item_id: String in [
		"dish_agi", "dish_vit", "dish_int", "dish_dex", "dish_luk", "bls_damage"
	]:
		assert_false(offered.has(item_id), "%s 和持有的道具同組，不出現" % item_id)
	for item_id: String in ["elx_area", "bls_area", "elx_cast", "bls_cast", "elx_crit"]:
		assert_true(offered.has(item_id), "%s 不同組，照出" % item_id)
	# 一般規則：沒持有的道具，出不出現只看組別有沒有被持有（職業可抽的道具）。
	var held: PackedStringArray = [
		DraftPool.item_group(GameData.run_items["dish_str"]),
		DraftPool.item_group(GameData.run_items["elx_damage"])
	]
	for item_id: String in GameData.run_items:
		var data: Dictionary = GameData.run_items[item_id]
		if item_id in ["dish_str", "elx_damage"] or not RunInventory.allowed_for(data, "swordsman"):
			continue
		assert_eq(
			offered.has(item_id), not held.has(DraftPool.item_group(data)), "%s 的組別過濾" % item_id
		)
	# 沒寫 group 的道具自成一組。
	assert_eq(DraftPool.item_group({"id": "elx_x"}), "elx_x", "沒寫 group 時組名 = 道具 ID")


## 神祇卡的權重（SX-07）：選定前合計 1、平均分給可出的每位；選定後只剩那一位，權重 1。
func test_chest_god_weights() -> void:
	var battle: Battle = _chest_battle()
	var weights: Dictionary = _god_weights(battle.draft_context())
	var total: float = 0.0
	for god_id: String in weights:
		total += float(weights[god_id])
	assert_almost_eq(total, 1.0, EPSILON, "選定前：神祇卡合計 1（= 一件道具）")
	assert_gt(weights.size(), 3, "三類神祇都在（%s）" % [weights.keys()])
	for god_id: String in weights:
		assert_almost_eq(
			float(weights[god_id]),
			1.0 / weights.size(),
			EPSILON,
			"%s 平均分到 1／%d" % [god_id, weights.size()]
		)
	# 一般神祇：選定後只剩它的一張卡（M-38：一張卡同時給兩個詞條），權重 1。
	var card: DraftCard = DraftCard.blessing("god_hermod", false, 1.0)
	card.quality = 0
	card.values = _min_values("god_hermod")
	battle.apply_card(card)
	var cards: Array[DraftCard] = []
	for candidate: DraftCard in DraftPool.chest_candidates(battle.draft_context()):
		if DraftPool.is_god_card(candidate):
			cards.append(candidate)
	assert_eq(cards.size(), 1, "選定赫爾莫德後只剩它的一張卡")
	for candidate: DraftCard in cards:
		assert_eq(candidate.item_id, "god_hermod", "只出赫爾莫德")
		assert_almost_eq(candidate.weight, 1.0, EPSILON, "權重 1")
	# 轉化神祇：選定後只剩它的精煉卡，權重 1。
	var other: Battle = _chest_battle()
	other.learn_skill(GameData.get_skill("sw_shield_slam"))
	assert_true(other.add_god("god_vidar"), "拿維達")
	assert_eq(_god_weights(other.draft_context()), {"god_vidar": 1.0}, "只剩維達的精煉，權重 1")


## 固定種子一萬次：三張裡有神祇卡的機率 = 3 ÷ (道具數 + 1)（神祇卡合計 1、每箱最多一張）。
## 選定前：劍士 26 件道具 → 3／27；選定後、道具欄滿 4 格 → 3／5。
func test_chest_god_frequency() -> void:
	var battle: Battle = _chest_battle()
	var context: DraftContext = battle.draft_context()
	var items: int = DraftPool.item_candidates(context, context.item_weight).size()
	var ratio: float = _god_ratio(context, 20261130)
	gut.p("寶箱有神祇卡：選定前 %.3f（%d 件道具，期望 %.3f）" % [ratio, items, 3.0 / (items + 1)])
	assert_almost_eq(ratio, 3.0 / (items + 1), RATIO_TOLERANCE, "選定前 %.3f（%d 件道具）" % [ratio, items])
	assert_almost_eq(ratio, 0.11, RATIO_TOLERANCE, "選定前約 11%%（%.3f）" % ratio)
	# 轉化神祇 + 道具欄滿。
	for item_id: String in ["elx_crit", "elx_hp", "elx_evasion", "bls_haste"]:
		_take_item(battle, item_id)
	assert_true(battle.inventory.is_full(), "道具欄滿")
	battle.learn_skill(GameData.get_skill("sw_shield_slam"))
	assert_true(battle.add_god("god_vidar"), "拿維達")
	ratio = _god_ratio(battle.draft_context(), 20261131)
	gut.p("寶箱有神祇卡：轉化神祇、滿欄 %.3f（期望 0.600）" % ratio)
	assert_almost_eq(ratio, 0.6, RATIO_TOLERANCE, "轉化神祇、滿欄 %.3f" % ratio)
	# 一般神祇 + 道具欄滿。
	var blessed: Battle = _chest_battle()
	for item_id: String in ["elx_crit", "elx_hp", "elx_evasion", "bls_haste"]:
		_take_item(blessed, item_id)
	var card: DraftCard = DraftCard.blessing("god_idunn", false, 1.0)
	card.quality = 0
	card.values = _min_values("god_idunn")
	blessed.apply_card(card)
	ratio = _god_ratio(blessed.draft_context(), 20261132)
	gut.p("寶箱有神祇卡：一般神祇、滿欄 %.3f（期望 0.600）" % ratio)
	assert_almost_eq(ratio, 0.6, RATIO_TOLERANCE, "一般神祇、滿欄 %.3f" % ratio)


## 每箱上限也管換卡：畫面上已有神祇卡時，換另一張只會換成道具；畫面上沒有時可以換成神祇。
func test_chest_replacement_respects_god_limit() -> void:
	var battle: Battle = _chest_battle()
	var context: DraftContext = battle.draft_context()
	var shown: Array[DraftCard] = [
		DraftCard.fortune("god_njord", false, 1.0),
		DraftCard.item("elx_crit", false, 1.0),
		DraftCard.item("elx_hp", false, 1.0)
	]
	for narrow: bool in [true, false]:
		for card: DraftCard in DraftPool.replacement_pool(context, shown, 1, true, narrow):
			assert_false(DraftPool.is_god_card(card), "已有神祇卡時只換道具（%s）" % card.item_id)
	var gods: int = 0
	for card: DraftCard in DraftPool.replacement_pool(context, shown, 0, true, false):
		if DraftPool.is_god_card(card):
			gods += 1
	assert_gt(gods, 0, "換掉的就是那張神祇卡時，可以換成其他神祇")


## 一般神祇每個詞條的最小值（品質普通的卡）。
static func _min_values(god_id: String) -> Array[float]:
	var values: Array[float] = []
	for affix: Dictionary in RunBlessings.affixes_of(GameData.gods[god_id]):
		values.append(float(affix["min"]))
	return values
