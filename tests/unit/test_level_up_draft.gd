extends "res://tests/fixtures/baseline_test.gd"
## 升級三選一接上戰鬥：每個卡池會出的（技能, 詞條）組合都真的改變技能的運作、貫穿、普攻詞條、
## 升級排隊（連續升多級、選完重建卡池、沒有候選時跳過、升級與死亡同一步）。

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
## 各行為（含它的管理器）實際讀取的有效值；新增行為時要補上，下面的測試才會檢查到。
const BEHAVIOR_READS: Dictionary = {
	"single": ["multiplier", "cooldown", "reach", "count", "pierce"],
	"multi": ["multiplier", "cooldown", "reach", "count"],
	"projectile":
	[
		"multiplier",
		"cooldown",
		"reach",
		"count",
		"speed",
		"projectile_radius",
		"pierce",
		"sure_pierces"
	],
	"area": ["multiplier", "cooldown", "reach", "area"],
	"control": ["multiplier", "cooldown", "reach", "area"],
	"zone": ["multiplier", "cooldown", "reach", "area", "duration"],
	"orbit": ["multiplier", "cooldown", "count", "orbit_radius", "duration", "angular_speed"],
	"buff": ["cooldown", "reach", "duration"],
	"line": ["multiplier", "cooldown", "reach"],
	"chain": ["multiplier", "cooldown", "reach", "count"],
	"fire_wall": ["multiplier", "cooldown", "reach", "wall_length", "duration"],
}

var _battle: Battle


func _make(class_id: String) -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.spawner.enabled = false
	return battle


func _scaled(skill: SkillInstance, key: String, affix: String) -> float:
	return skill.param(key) * (1.0 + skill.affix(affix))


## 技能目前的有效值（行為與管理器讀到的那些）。
func _signature(battle: Battle, skill: SkillInstance) -> Dictionary:
	return {
		"multiplier": skill.multiplier(),
		"cooldown": skill.cooldown(battle.stats),
		"reach": skill.reach(),
		"count": skill.count(),
		"area": skill.area(),
		"duration": skill.duration(),
		"speed": skill.speed(),
		"pierce": skill.pierce_chance(),
		"sure_pierces": ProjectileBehavior.sure_pierces(skill),
		"projectile_radius": _scaled(skill, "radius", SkillInstance.AFFIX_AREA),
		"orbit_radius": _scaled(skill, "orbit_radius", SkillInstance.AFFIX_AREA),
		"angular_speed": _scaled(skill, "angular_speed", SkillInstance.AFFIX_SPEED),
		"wall_length": _scaled(skill, "length", SkillInstance.AFFIX_AREA),
	}


# ---- 每張卡都有作用 ----


func test_every_pool_affix_exists_in_table() -> void:
	use_live_data()
	for skill_id: String in GameData.skills:
		for affix: Variant in GameData.skills[skill_id].get("affix_pool", []):
			assert_true(
				GameData.affixes.has(str(affix)),
				"%s 的詞條 %s 在 draft/level_up.json" % [skill_id, affix]
			)


func test_every_offered_affix_changes_what_the_behavior_reads() -> void:
	use_live_data()
	for skill_id: String in GameData.skills:
		var data: Dictionary = GameData.skills[skill_id]
		var behavior: String = str(data.get("behavior", ""))
		if behavior == "basic_attack":
			continue
		assert_true(
			BEHAVIOR_READS.has(behavior), "%s 的行為 %s 列在 BEHAVIOR_READS" % [skill_id, behavior]
		)
		var reads: Array = BEHAVIOR_READS.get(behavior, [])
		for affix: Variant in data.get("affix_pool", []):
			var battle: Battle = _make(str(data.get("class", "")))
			var skill: SkillInstance = battle.learn_skill(data)
			var before: Dictionary = _signature(battle, skill)
			var top: float = DraftPool.affix_value(battle.draft_context(), str(affix), 4)
			skill.add_affix(str(affix), top)
			var after: Dictionary = _signature(battle, skill)
			var changed: PackedStringArray = []
			for key: Variant in reads:
				if not is_equal_approx(float(before[key]), float(after[key])):
					changed.append(str(key))
			assert_false(changed.is_empty(), "%s 的詞條 %s 會改變行為讀到的值" % [skill_id, affix])


## 普攻（揮砍、魔力彈）的卡池同樣：每個詞條都要改變普攻讀到的值（揮砍的數量 = 一次打幾個目標）。
func test_every_basic_attack_affix_changes_the_attack() -> void:
	use_live_data()
	for skill_id: String in GameData.skills:
		var data: Dictionary = GameData.skills[skill_id]
		if str(data.get("behavior", "")) != "basic_attack":
			continue
		for affix: Variant in data.get("affix_pool", []):
			var battle: Battle = _make(str(data.get("class", "")))
			var attack: BasicAttack = battle.attack
			assert_eq(attack.id, skill_id, "%s 是 %s 的普攻" % [skill_id, data.get("class")])
			var before: Array = [
				attack.multiplier, attack.reach, attack.count(), battle.basic_attack_interval()
			]
			attack.add_affix(
				str(affix), DraftPool.affix_value(battle.draft_context(), str(affix), 4)
			)
			var after: Array = [
				attack.multiplier, attack.reach, attack.count(), battle.basic_attack_interval()
			]
			assert_ne(after, before, "%s 的詞條 %s 會改變普攻讀到的值" % [skill_id, affix])


func test_basic_attack_affixes() -> void:
	_battle = _make("swordsman")
	var attack: BasicAttack = _battle.attack
	var base_multiplier: float = attack.multiplier
	var base_reach: float = attack.reach
	_battle.apply_card(_card("sw_basic", "damage", 0.2))
	_battle.apply_card(_card("sw_basic", "range", 0.1))
	_battle.apply_card(_card("sw_basic", "targets", 1.0))
	assert_almost_eq(attack.multiplier, base_multiplier * 1.2, EPSILON, "傷害詞條 +20%")
	# 射程加成過雙曲曲線 x / (1 + x / 2)（SX-25）：+10% → +9.52%。
	assert_almost_eq(attack.reach, base_reach * (1.0 + 0.1 / 1.05), EPSILON, "射程詞條 +10% 過曲線")
	assert_eq(attack.target_count(), 2, "數量詞條 +1：一次打兩個目標")
	assert_eq(attack.level, 4, "三張強化卡：Lv.4")
	assert_eq(_battle.affix_stacks["sw_basic"], {"damage": 1, "range": 1, "targets": 1}, "記下張數")


## 普攻的冷卻點數加進普攻急速（SX-25）：間隔 = 武器間隔 × 100 ÷ (100 + 急速 + 0.17 × DEX + 點數)。
func test_basic_attack_cooldown_points() -> void:
	for class_id: String in ["swordsman", "mage"]:
		_battle = _make(class_id)
		var stats: CharacterStats = _battle.stats
		var haste: float = stats.haste() + 0.17 * stats.attribute(StatIds.DEX)
		var base: float = _battle.basic_attack_base_interval()
		assert_almost_eq(
			_battle.basic_attack_interval(),
			base * 100.0 / (100.0 + haste),
			EPSILON,
			"%s 沒有點數" % class_id
		)
		_battle.apply_card(_card(_battle.attack.id, "cooldown", 7.5))
		_battle.apply_card(_card(_battle.attack.id, "cooldown", 12.0))
		assert_almost_eq(
			_battle.basic_attack_interval(),
			base * 100.0 / (100.0 + haste + 19.5),
			EPSILON,
			"%s 兩張冷卻 7.5 + 12 點併入急速" % class_id
		)


## 冷卻點數依品質：基礎 6 × 強化倍率 1／1.25／1.5／2，傳說 = 史詩 + 稀有 = 21（SX-27）。
func test_cooldown_points_by_quality() -> void:
	_battle = _make("swordsman")
	var expected: PackedFloat32Array = [6.0, 7.5, 9.0, 12.0, 21.0]
	for quality: int in 5:
		assert_almost_eq(
			DraftPool.affix_value(_battle.draft_context(), "cooldown", quality),
			expected[quality],
			EPSILON,
			"品質 %d" % quality
		)


## 揮砍的數量卡不設上限（S1.5-05）。
func test_basic_attack_count_card_has_no_cap() -> void:
	_battle = _make("swordsman")
	for k: int in 3:
		_battle.apply_card(_card("sw_basic", "targets", 1.0))
	assert_eq(_battle.attack.target_count(), 4, "三張：一次打四個")
	var offered: bool = false
	for card: DraftCard in DraftPool.candidates(_battle.draft_context()):
		offered = offered or (card.skill_id == "sw_basic" and card.affix_id == "targets")
	assert_true(offered, "三張之後仍會出揮砍的數量卡")


func test_projectile_area_scales_hit_radius() -> void:
	_battle = _make("swordsman")
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_sword_wave"))
	skill.add_affix(SkillInstance.AFFIX_AREA, 0.3)
	skill.behavior.fire(_battle, skill, EnemyManager.NONE, Vector2(5.0, 0.0))
	assert_gt(_battle.projectiles.count, 0, "發射了劍氣")
	assert_almost_eq(
		_battle.projectiles.radii[0], skill.param("radius") * 1.3, EPSILON, "判定半徑 ×1.3"
	)


# ---- 貫穿 ----


func _line_of_dummies(battle: Battle) -> Array[int]:
	var brute: int = battle.enemies.type_index_of("mob_test_brute")
	var result: Array[int] = []
	for x: float in [3.0, 3.4, 3.8]:
		var index: int = battle.enemies.spawn(brute, Vector2(x, 0.0))
		battle.enemies.statuses.apply_stun(index, brute, 999.0)
		result.append(index)
	return result


func _fire_test_bolt(battle: Battle, pierce: float) -> void:
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.projectiles.fire(Vector2(0.5, 0.0), Vector2.RIGHT, 8.0, 0.2, 1.0, 20.0, "test_bolt")
	if pierce > 0.0:
		battle.projectiles.set_last_pierce(pierce)
	for k: int in 120:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))


func test_pierce_hits_each_overlapping_enemy_once() -> void:
	_battle = _make("mage")
	var dummies: Array[int] = _line_of_dummies(_battle)
	var hp: PackedFloat32Array = []
	for index: int in dummies:
		hp.append(_battle.enemies.hp[index])
	_fire_test_bolt(_battle, 1.0)
	for k: int in dummies.size():
		assert_almost_eq(hp[k] - _battle.enemies.hp[dummies[k]], 1.0, EPSILON, "重疊的第 %d 隻只被打一下" % k)


func test_no_pierce_stops_at_first() -> void:
	_battle = _make("mage")
	var dummies: Array[int] = _line_of_dummies(_battle)
	var hp: PackedFloat32Array = []
	for index: int in dummies:
		hp.append(_battle.enemies.hp[index])
	_fire_test_bolt(_battle, 0.0)
	var hit: int = 0
	for k: int in dummies.size():
		if _battle.enemies.hp[dummies[k]] < hp[k]:
			hit += 1
	assert_eq(hit, 1, "沒有貫穿：只打第一隻")
	assert_eq(_battle.projectiles.count, 0, "命中後消失")


func test_pierce_chance_is_capped() -> void:
	_battle = _make("mage")
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	for k: int in 10:
		skill.add_affix(SkillInstance.AFFIX_PIERCE, 0.1)
	assert_almost_eq(skill.pierce_chance(), 0.75, EPSILON, "貫穿上限 75%%")


# ---- 升級排隊 ----


func _card(skill_id: String, affix: String, value: float) -> DraftCard:
	var card: DraftCard = DraftCard.affix(skill_id, affix, 1.0)
	card.quality = 0
	card.value = value
	return card


func _gain_levels(battle: Battle, levels: int) -> void:
	var config: Dictionary = GameData.get_balance_section("run_level")
	var run: RunState = battle.run
	var xp: float = run.xp_to_next - run.xp
	for k: int in range(1, levels):
		xp += Formulas.run_level_xp_to_next(
			run.level + k,
			float(config.get("xp_base", 0.0)),
			float(config.get("xp_linear", 0.0)),
			float(config.get("xp_quadratic", 0.0))
		)
	battle.pickups.drop(battle.motor.position, xp + 0.01)
	for k: int in 10:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if battle.run.level > 1 or battle.is_over():
			return


func test_multiple_levels_queue_and_pause() -> void:
	_battle = _make("swordsman")
	_battle.draft_enabled = true
	_gain_levels(_battle, 2)
	assert_eq(_battle.run.level, 3, "一次撿到兩級")
	assert_eq(_battle.pending_levels, 2, "排了兩次選卡")
	var elapsed: float = _battle.run.elapsed
	for k: int in 30:
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_almost_eq(_battle.run.elapsed, elapsed, EPSILON, "選卡期間計時停止")
	var first: Array[DraftCard] = _battle.current_draft()
	assert_eq(first.size(), 3, "三張卡")
	var new_skill: int = -1
	for k: int in first.size():
		if first[k].kind == DraftCard.Kind.NEW_SKILL:
			new_skill = k
	assert_gt(new_skill, -1, "沒有技能時一定有新技能卡")
	var chosen: String = first[new_skill].skill_id
	assert_true(_battle.choose_card(new_skill), "選卡成功")
	assert_true(_battle.skills.has_skill(chosen), "學會了 %s" % chosen)
	assert_eq(_battle.pending_levels, 1, "還有一次")
	var second: Array[DraftCard] = _battle.current_draft()
	for card: DraftCard in second:
		assert_false(
			card.kind == DraftCard.Kind.NEW_SKILL and card.skill_id == chosen, "卡池依新狀態重建：不再出已學會的技能"
		)
	_battle.choose_card(0)
	assert_false(_battle.awaiting_draft(), "處理完")
	_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_gt(_battle.run.elapsed, elapsed, "選完繼續計時")


func test_no_candidates_skip_the_level() -> void:
	_battle = _make("swordsman")
	_battle.affix_table = {}
	_battle.draft_enabled = true
	for skill_id: String in ["sw_bash", "sw_whirlwind", "sw_provoke", "sw_flame_burst"]:
		_battle.learn_skill(GameData.get_skill(skill_id))
	_gain_levels(_battle, 1)
	assert_eq(_battle.current_draft().size(), 0, "技能欄滿、沒有詞條：0 張")
	assert_false(_battle.awaiting_draft(), "直接跳過，不卡住")


func test_level_and_death_in_same_step() -> void:
	_battle = _make("swordsman")
	_battle.draft_enabled = true
	_battle.combat_enabled = false
	var brute: int = _battle.enemies.type_index_of("mob_test_brute")
	for k: int in 12:
		_battle.enemies.spawn(brute, _battle.motor.position + Vector2(0.3, 0.0).rotated(k * 0.5))
	_battle.run.hp = 0.5
	_gain_levels(_battle, 1)
	assert_true(_battle.is_over(), "死亡")
	assert_false(_battle.awaiting_draft(), "死亡後不進選卡")


## 號角守成的免費三選一（SX-42）：排在升級之後、不佔升級次數、至少一張保底品質以上。
func test_free_draft_after_levels_with_quality_floor() -> void:
	_battle = _make("swordsman")
	_battle.draft_enabled = true
	_gain_levels(_battle, 1)
	BattleDraft.grant_free(_battle, QualityModel.QUALITY_RARE)
	assert_eq(_battle.pending_levels, 1, "升級的次數不變")
	assert_eq(BattleDraft.drafts_left(_battle), 2, "升級加免費共兩次")
	assert_false(BattleDraft.is_free(_battle), "先選升級的")
	_battle.current_draft()
	_battle.choose_card(0)
	assert_eq(_battle.pending_levels, 0, "升級選完")
	assert_true(BattleDraft.is_free(_battle), "輪到免費的")
	assert_eq(_battle.draft_mode(), Battle.DRAFT_LEVEL, "畫面同升級三選一")
	var cards: Array[DraftCard] = _battle.current_draft()
	assert_eq(cards.size(), 3, "三張卡")
	assert_true(_has_quality(cards, QualityModel.QUALITY_RARE), "至少一張稀有以上")
	var level: int = _battle.run.level
	_battle.choose_card(0)
	assert_false(_battle.awaiting_draft(), "選完")
	assert_eq(_battle.run.level, level, "不升級")


## 保底：不論種子，每次免費三選一都至少有一張保底品質；畫面上的卡被重抽後照樣保底。
func test_free_draft_floor_holds_across_seeds_and_reroll() -> void:
	for seed_value: int in 12:
		_battle = _make("mage")
		_battle.draft_enabled = true
		_battle.draft_rng.seed = 100 + seed_value
		BattleDraft.grant_free(_battle, QualityModel.QUALITY_EPIC)
		assert_true(
			_has_quality(_battle.current_draft(), QualityModel.QUALITY_EPIC), "種子 %d" % seed_value
		)
		var rerolled: Array[DraftCard] = DraftPool.draw(
			_battle.draft_context(), _battle.draft_rng, 3
		)
		for card: DraftCard in rerolled:
			card.quality = 0
		DraftActions._set_cards(_battle, rerolled)
		assert_true(
			_has_quality(_battle.current_draft(), QualityModel.QUALITY_EPIC),
			"種子 %d：重抽後照樣保底" % seed_value
		)


func test_raise_to_floor_recomputes_value_and_skips_fixed_quality() -> void:
	_battle = _make("swordsman")
	var context: DraftContext = _battle.draft_context()
	var cards: Array[DraftCard] = DraftPool.draw(context, _battle.draft_rng, 3)
	assert_gt(cards.size(), 0, "抽得到卡")
	for card: DraftCard in cards:
		card.quality = 0
		DraftPool.set_value(context, card)
	DraftPool.raise_to_floor(context, Rng.new(5), cards, QualityModel.QUALITY_RARE)
	var raised: Array[DraftCard] = []
	for card: DraftCard in cards:
		if card.quality == QualityModel.QUALITY_RARE:
			raised.append(card)
	assert_eq(raised.size(), 1, "只改一張")
	var expected: DraftCard = DraftCard.new()
	expected.kind = raised[0].kind
	expected.skill_id = raised[0].skill_id
	expected.affix_id = raised[0].affix_id
	expected.quality = QualityModel.QUALITY_RARE
	DraftPool.set_value(context, expected)
	assert_almost_eq(raised[0].value, expected.value, EPSILON, "數值照新品質重算")
	var before: int = Rng.new(5).randi_range(0, 1000)
	var rng: Rng = Rng.new(5)
	DraftPool.raise_to_floor(context, rng, cards, QualityModel.QUALITY_RARE)
	assert_eq(rng.randi_range(0, 1000), before, "已有一張達標時不動、不用亂數")
	var fixed: Dictionary = context.affix_table.duplicate()
	var fixed_card: DraftCard = DraftCard.affix("sw_basic", "fixed_probe", 1.0)
	fixed["fixed_probe"] = {"fixed_quality": 0}
	context.affix_table = fixed
	fixed_card.quality = 0
	var only_fixed: Array[DraftCard] = [fixed_card]
	DraftPool.raise_to_floor(context, Rng.new(1), only_fixed, QualityModel.QUALITY_RARE)
	assert_eq(fixed_card.quality, 0, "固定品質的詞條不改")


func _has_quality(cards: Array[DraftCard], at_least: int) -> bool:
	for card: DraftCard in cards:
		if card.quality >= at_least:
			return true
	return false
