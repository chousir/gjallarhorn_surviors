extends "res://tests/fixtures/baseline_test.gd"
## 技能尺度與冷卻（03-formulas.md 第 4、5 節與「收益遞減曲線與上限」，SX-25、D-14 作廢）：
## 範圍 soft cap、射程與移速雙曲、冷卻卡併入急速、來源曲線（ScaleCurves）。
## 用明確參數測：戰鬥用的平衡區段是快照複製一份、只換掉 curves（TARGET_CURVES 是新規則，
## OLD_CURVES 是舊規則：全部 linear、冷卻卡走獨立的 25% 曲線）。

const TOLERANCE: float = 0.0005
const EPSILON: float = 0.000001
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
## respones 的目標參數（現行資料切換後的值）。
const TARGET_CURVES: Dictionary = {
	"cooldown": {"type": "inverse", "base": 100.0, "card_points": "haste_pool"},
	"area": {"type": "soft_cap", "threshold": 0.7, "cap": 2.0},
	"attack_range": {"type": "hyperbolic", "cap": 2.0},
	"move_speed": {"type": "hyperbolic", "cap": 2.0},
}
## 舊規則（D-14 作廢前）：不遞減、冷卻卡走獨立曲線。
const OLD_CURVES: Dictionary = {
	"cooldown":
	{
		"type": "inverse",
		"base": 100.0,
		"card_points": "separate",
		"separate_cap": 0.25,
		"separate_half": 20.0
	},
	"area": {"type": "linear"},
	"attack_range": {"type": "linear"},
	"move_speed": {"type": "linear"},
}
const MAGE_CLASS: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
}

# ==== 曲線本身 ====


func test_anchors() -> void:
	var scales: ScaleCurves = ScaleCurves.from_curves(TARGET_CURVES)
	assert_almost_eq(scales.area(1.33), 1.1244, TOLERANCE, "範圍 +133% → +112.4%")
	assert_almost_eq(scales.attack_range(1.33), 0.7988, TOLERANCE, "射程 +133% → +79.9%")
	assert_almost_eq(scales.move_speed(1.33), 0.7988, TOLERANCE, "移速 +133% → +79.9%")
	assert_true(scales.pools_cooldown_points, "card_points = haste_pool")


## 範圍 69／70／71%：門檻前每 1% 就是 1%，門檻後開始遞減，門檻處斜率連續。
func test_area_marginal_around_threshold() -> void:
	var scales: ScaleCurves = ScaleCurves.from_curves(TARGET_CURVES)
	var below: float = scales.area(0.70) - scales.area(0.69)
	var above: float = scales.area(0.71) - scales.area(0.70)
	assert_almost_eq(scales.area(0.69), 0.69, EPSILON, "69% 不變")
	assert_almost_eq(scales.area(0.70), 0.70, EPSILON, "70% 不變")
	assert_almost_eq(below, 0.01, EPSILON, "69 → 70：+1%")
	assert_lt(above, below, "70 → 71：開始遞減")
	assert_gt(above, 0.0099, "斜率連續：71% 的邊際只少一點點")
	assert_lt(scales.area(100.0), 2.0, "趨近上限 +200%")


## 負的射程與移速（緩速、灰燼風暴另外相乘；這裡是負的加成）不被壓縮。
func test_negative_bonus_is_not_compressed() -> void:
	var scales: ScaleCurves = ScaleCurves.from_curves(TARGET_CURVES)
	assert_almost_eq(scales.move_speed(-0.3), -0.3, EPSILON, "移速 −30%")
	assert_almost_eq(scales.attack_range(-0.2), -0.2, EPSILON, "射程 −20%")
	assert_almost_eq(scales.area(-0.1), -0.1, EPSILON, "範圍 −10%")


## 沒有設定（new()、空的 curves）與明寫的舊規則 = 舊行為：不遞減、冷卻卡走獨立曲線。
func test_defaults_are_old_behaviour() -> void:
	for scales: ScaleCurves in [
		ScaleCurves.new(), ScaleCurves.from_curves({}), ScaleCurves.from_curves(OLD_CURVES)
	]:
		assert_false(scales.pools_cooldown_points, "冷卻卡不併入急速")
		assert_eq(scales.area(1.33), 1.33, "範圍 linear")
		assert_eq(scales.attack_range(1.33), 1.33, "射程 linear")
		assert_eq(scales.move_speed(1.33), 1.33, "移速 linear")


# ==== 冷卻併入急速 ====


func test_pooled_cooldown_anchors() -> void:
	var curve: Dictionary = TARGET_CURVES["cooldown"]
	assert_almost_eq(Formulas.pooled_cooldown(1.0, 100.0, 0.0, curve), 0.5, TOLERANCE, "急速 100")
	assert_almost_eq(Formulas.pooled_cooldown(1.0, 300.0, 0.0, curve), 0.25, TOLERANCE, "急速 300")
	var agi_99: float = 0.67 * 99.0
	assert_almost_eq(
		Formulas.pooled_cooldown(1.0, agi_99, 0.0, curve), 0.6012, TOLERANCE, "99 AGI → 剩 60.1%"
	)
	assert_almost_eq(
		Formulas.pooled_cooldown(5.0, agi_99, 6.0, curve),
		5.0 / (1.0 + (agi_99 + 6.0) / 100.0),
		EPSILON,
		"冷卻卡 6 點和 99 AGI 合算"
	)
	assert_almost_eq(
		Formulas.pooled_cooldown(5.0, 0.0, 300.0, curve), 1.25, EPSILON, "冷卻點數沒有 25% 上限"
	)


## 技能冷卻讀 stats.scales：學會的技能和卡片預覽（沒有經過 Battle 同步）算出同一個值。
func test_skill_cooldown_pools_card_points() -> void:
	var battle: Battle = _battle("swordsman", TARGET_CURVES)
	var stats: CharacterStats = battle.stats
	var data: Dictionary = GameData.get_skill("sw_bash")
	var skill: SkillInstance = battle.learn_skill(data)
	var base: float = skill.base_cooldown()
	assert_almost_eq(skill.cooldown(stats), base / (1.0 + stats.haste() / 100.0), EPSILON, "沒有冷卻卡")
	skill.add_affix(SkillInstance.AFFIX_COOLDOWN, 30.0)
	var expected: float = base / (1.0 + (stats.haste() + 30.0) / 100.0)
	assert_almost_eq(skill.cooldown(stats), expected, EPSILON, "30 點併入急速")
	var preview: SkillInstance = SkillInstance.new(data, null)
	preview.add_affix(SkillInstance.AFFIX_COOLDOWN, 30.0)
	assert_almost_eq(preview.cooldown(stats), expected, EPSILON, "卡片預覽的冷卻相同")
	skill.add_affix(SkillInstance.AFFIX_COOLDOWN, 70.0)
	assert_lt(
		skill.cooldown(stats), base * 0.75 * 100.0 / (100.0 + stats.haste()), "100 點：縮減超過舊的 25% 上限"
	)


## 天賦給技能的冷卻點數同樣併入。
func test_talent_cooldown_points_join_haste() -> void:
	var battle: Battle = _battle("swordsman", TARGET_CURVES)
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("sw_bash"))
	skill.talent_affixes = {SkillInstance.AFFIX_COOLDOWN: 20.0}
	var haste: float = battle.stats.haste()
	assert_almost_eq(
		skill.cooldown(battle.stats),
		skill.base_cooldown() / (1.0 + (haste + 20.0) / 100.0),
		EPSILON,
		"天賦 20 點"
	)


## 普攻：冷卻點數加在算式的急速上；拿到冷卻卡後間隔立刻變（快取的鍵含冷卻點數）。
func test_basic_attack_interval_pools_points() -> void:
	for class_id: String in ["swordsman", "mage"]:
		var battle: Battle = _battle(class_id, TARGET_CURVES)
		var stats: CharacterStats = battle.stats
		var haste: float = stats.haste() + 0.17 * stats.attribute(StatIds.DEX)
		var base: float = battle.basic_attack_base_interval()
		assert_almost_eq(
			battle.basic_attack_interval(),
			base * 100.0 / (100.0 + haste),
			EPSILON,
			"%s 沒有點數" % class_id
		)
		battle.apply_card(_card(battle.attack.id, SkillInstance.AFFIX_COOLDOWN, 6.0))
		battle.apply_card(_card(battle.attack.id, SkillInstance.AFFIX_COOLDOWN, 12.0))
		assert_almost_eq(
			battle.basic_attack_interval(),
			maxf(0.2, base * 100.0 / (100.0 + haste + 18.0)),
			EPSILON,
			"%s 兩張冷卻卡 6 + 12 併入急速" % class_id
		)


# ==== 範圍、射程、移速 ====


## 範圍：詞條、角色的範圍加成、破陣全部加總後只過一次曲線。
func test_area_sums_all_sources_before_curve() -> void:
	var battle: Battle = _battle("mage", TARGET_CURVES)
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	skill.add_affix(SkillInstance.AFFIX_AREA, 0.5)
	skill.talent_affixes = {SkillInstance.AFFIX_AREA: 0.2}
	skill.area_bonus = 0.33
	skill.burst_area = 0.3
	assert_almost_eq(
		skill.area_multiplier(), 1.0 + Curves.soft_cap(1.33, 0.7, 2.0), EPSILON, "合計 +133%"
	)
	assert_almost_eq(skill.area_multiplier(), 2.1244, TOLERANCE, "→ +112.4%")
	assert_almost_eq(skill.area(), skill.param("radius") * 2.1244, TOLERANCE, "半徑跟著倍率")


func test_skill_reach_uses_range_curve() -> void:
	var battle: Battle = _battle("mage", TARGET_CURVES)
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	var base: float = float(skill.data.get("range", 0.0))
	skill.add_affix(SkillInstance.AFFIX_RANGE, 1.33)
	assert_almost_eq(skill.reach(), base * 1.7988, TOLERANCE, "射程 +133% → +79.9%")


## 普攻射程：射程詞條 + 射程祝福加總後過射程曲線。
func test_basic_attack_reach_uses_range_curve() -> void:
	var battle: Battle = _battle("swordsman", TARGET_CURVES)
	var attack: BasicAttack = battle.attack
	battle.apply_card(_card(attack.id, SkillInstance.AFFIX_RANGE, 1.0))
	attack.set_reach_bonus(0.33)
	assert_almost_eq(attack.reach, attack.base_reach * 1.7988, TOLERANCE, "+133% → +79.9%")


func test_move_speed_curve_and_slow() -> void:
	var battle: Battle = _battle("swordsman", TARGET_CURVES)
	var base: float = battle.motor.base_move_speed
	battle.stats.block.add_modifier(Modifier.flat(StatIds.MOVE_SPEED_BONUS, 1.33, "test"))
	battle.refresh_stats()
	assert_almost_eq(battle.motor.move_speed, base * 1.7988, TOLERANCE, "+133% → +79.9%")
	battle.stats.block.remove_by_source("test")
	battle.stats.block.add_modifier(Modifier.flat(StatIds.MOVE_SPEED_BONUS, -0.2, "test"))
	battle.refresh_stats()
	assert_almost_eq(battle.motor.move_speed, base * 0.8, EPSILON, "−20% 不過曲線")


# ==== 來源曲線 ====


## by_source.card：卡片給的詞條先過自己的曲線，天賦給的不受影響。
func test_card_source_curve_on_affixes() -> void:
	var curves: Dictionary = TARGET_CURVES.duplicate(true)
	var damage_curve: Dictionary = {"type": "soft_cap", "threshold": 0.2, "cap": 0.5}
	curves["by_source"] = {"card": {"damage": damage_curve}}
	var battle: Battle = _battle("mage", curves)
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	skill.add_affix(SkillInstance.AFFIX_DAMAGE, 0.6)
	skill.talent_affixes = {SkillInstance.AFFIX_DAMAGE: 0.1}
	var expected: float = Curves.soft_cap(0.6, 0.2, 0.5) + 0.1
	assert_almost_eq(skill.affix(SkillInstance.AFFIX_DAMAGE), expected, EPSILON, "卡片的先壓")
	assert_almost_eq(
		skill.multiplier(),
		float(skill.data.get("base_multiplier", 0.0)) * (1.0 + expected),
		EPSILON,
		"倍率用壓過的值"
	)
	battle.apply_card(_card(battle.attack.id, SkillInstance.AFFIX_DAMAGE, 0.6))
	assert_almost_eq(
		battle.attack.multiplier,
		battle.attack.base_multiplier * (1.0 + Curves.soft_cap(0.6, 0.2, 0.5)),
		EPSILON,
		"普攻同一條"
	)


## by_source.run_item：道具給的範圍加成先過曲線，神祇給的照原值相加。
func test_run_item_source_curve_on_stats() -> void:
	var item_curve: Dictionary = {"type": "soft_cap", "threshold": 0.3, "cap": 0.6}
	var scales: ScaleCurves = ScaleCurves.from_curves(
		{"by_source": {"run_item": {"area_bonus": item_curve}}}
	)
	var stats: CharacterStats = CharacterStats.new(MAGE_CLASS, {}, GameData.balance)
	var kind_item: Modifier.SourceKind = Modifier.SourceKind.RUN_ITEM
	var kind_god: Modifier.SourceKind = Modifier.SourceKind.GOD
	stats.block.add_modifier(Modifier.flat(StatIds.AREA_BONUS, 0.5, "item_a", kind_item))
	stats.block.add_modifier(Modifier.flat(StatIds.AREA_BONUS, 0.4, "item_b", kind_item))
	stats.block.add_modifier(Modifier.flat(StatIds.AREA_BONUS, 0.25, "god", kind_god))
	assert_almost_eq(
		scales.stat_bonus(stats.block, StatIds.AREA_BONUS),
		Curves.soft_cap(0.9, 0.3, 0.6) + 0.25,
		EPSILON,
		"道具 0.9 先壓，神祇 0.25 照加"
	)
	assert_almost_eq(
		ScaleCurves.new().stat_bonus(stats.block, StatIds.AREA_BONUS), 1.15, EPSILON, "沒有曲線"
	)


# ==== tooltip ====


func test_tooltip_lists_haste_pool_and_curved_area() -> void:
	var battle: Battle = _battle("mage", TARGET_CURVES)
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	skill.add_affix(SkillInstance.AFFIX_COOLDOWN, 6.0)
	skill.add_affix(SkillInstance.AFFIX_AREA, 1.33)
	var text: String = "\n".join(SkillTooltip.lines(battle, skill))
	var haste: float = battle.stats.haste()
	var pool: String = (
		SkillTooltip.tr_key("UI_TOOLTIP_HASTE_POOL")
		% [
			SkillTooltip.points_text(haste),
			"6",
			SkillTooltip.points_text(haste + 6.0),
		]
	)
	assert_string_contains(text, pool, "急速合計")
	assert_string_contains(text, "範圍加成 +133%（曲線後 +112%）", "範圍曲線前後")
	var old: Battle = _battle("mage", OLD_CURVES)
	var old_skill: SkillInstance = old.learn_skill(GameData.get_skill("mg_fire_ball"))
	old_skill.add_affix(SkillInstance.AFFIX_AREA, 0.2)
	var old_text: String = "\n".join(SkillTooltip.lines(old, old_skill))
	assert_false(old_text.contains("冷卻點數"), "舊設定不寫急速合計")
	assert_string_contains(old_text, "範圍加成 +20%", "沒有壓縮時只寫一個數")
	assert_false(old_text.contains("曲線後"), "沒有壓縮時不寫曲線後")


# ==== 工具 ====


## 快照的平衡區段複製一份，只把 curves 的幾條換成 overrides（空的 = 快照原樣）。
func _battle(class_id: String, overrides: Dictionary) -> Battle:
	var balance: Dictionary = GameData.balance.duplicate(true)
	var curves: Dictionary = balance.get("curves", {})
	for key: String in overrides:
		curves[key] = overrides[key]
	balance["curves"] = curves
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		balance,
		Rng.new(5),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.spawner.enabled = false
	return battle


func _card(skill_id: String, affix: String, value: float) -> DraftCard:
	var card: DraftCard = DraftCard.affix(skill_id, affix, 1.0)
	card.quality = 0
	card.value = value
	return card
