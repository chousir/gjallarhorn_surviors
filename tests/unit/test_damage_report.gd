extends "res://tests/fixtures/baseline_test.gd"
## 傷害統計（S1.4-02）與技能 tooltip（SV-05）：DamageReport 的排序、DPS、佔比，與實際戰鬥中手算的總和一致；
## SkillTooltip 的每擊傷害等於公式、冷卻含急速與詞條、強化與天賦來源列出正確。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const CLASS_DATA: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"default_weapon": "one_hand_sword",
	"default_shield": false,
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0},
	"basic_attack": "sw_basic",
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}


func _battle() -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		CLASS_DATA,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(9),
		GameData.skills
	)
	GearFixture.equip(battle.stats, CLASS_DATA)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	return battle


func test_rows_sorted_with_dps_and_share() -> void:
	var rows: Array[Dictionary] = DamageReport.rows({"a": 100.0, "b": 300.0, "c": 100.0}, 10.0)
	assert_eq(rows.size(), 3, "三列")
	assert_eq(rows[0][DamageReport.KEY_ID], "b", "總傷害最高的在最前")
	assert_almost_eq(float(rows[0][DamageReport.KEY_DPS]), 30.0, EPSILON, "DPS = 300 ÷ 10")
	assert_almost_eq(float(rows[0][DamageReport.KEY_SHARE]), 0.6, EPSILON, "佔比 60%")
	assert_eq(rows[1][DamageReport.KEY_ID], "a", "同分依 ID 排序")
	assert_almost_eq(DamageReport.total({"a": 100.0, "b": 300.0}), 400.0, EPSILON, "合計")
	assert_eq(DamageReport.rows({}, 5.0).size(), 0, "沒有傷害時沒有列")
	assert_eq(
		float(DamageReport.rows({"a": 10.0}, 0.0)[0][DamageReport.KEY_DPS]), 0.0, "時間 0 時 DPS 為 0"
	)


func test_report_matches_hand_calculated_battle() -> void:
	var battle: Battle = _battle()
	battle.attack.multiplier = 0.0
	# 拿掉狂擊的流血（跳傷也記在狂擊底下），只比直擊。
	var bash: Dictionary = GameData.get_skill("sw_bash").duplicate(true)
	bash["on_hit"] = []
	battle.learn_skill(bash)
	var index: int = battle.enemies.spawn(
		battle.enemies.type_index_of("mob_test_brute"), Vector2(2.0, 0.0)
	)
	battle.enemies.statuses.apply_stun(index, battle.enemies.types[index], 999.0)
	for k: int in roundi(3.2 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	# 狂擊在 0 秒與 3 秒各打一下：2 × ATK 40 × 2.2 = 176。
	var rows: Array[Dictionary] = DamageReport.rows(battle.run.damage_by_source, battle.run.elapsed)
	assert_eq(rows[0][DamageReport.KEY_ID], "sw_bash", "狂擊在第一列")
	assert_almost_eq(float(rows[0][DamageReport.KEY_TOTAL]), 176.0, EPSILON, "總傷害 = 手算的 176")
	assert_almost_eq(
		float(rows[0][DamageReport.KEY_DPS]),
		176.0 / battle.run.elapsed,
		EPSILON,
		"DPS = 176 ÷ 經過時間"
	)
	assert_almost_eq(float(rows[0][DamageReport.KEY_SHARE]), 1.0, EPSILON, "普攻倍率 0，狂擊佔 100%")


func test_tooltip_values_follow_formulas() -> void:
	var battle: Battle = _battle()
	var bash: SkillInstance = battle.learn_skill(GameData.get_skill("sw_bash"))
	assert_almost_eq(
		SkillTooltip.per_hit(battle, "atk", bash.multiplier()), 88.0, EPSILON, "每擊 40 × 2.2"
	)
	battle.run.level = 30
	assert_almost_eq(
		SkillTooltip.per_hit(battle, "atk", bash.multiplier()),
		88.0 * 1.87,
		EPSILON,
		"本局 Lv.30 ×1.87"
	)
	bash.add_affix(SkillInstance.AFFIX_DAMAGE, 0.2)
	bash.add_affix(SkillInstance.AFFIX_COOLDOWN, 10.0)
	battle.stats.block.add_modifier(Modifier.flat(StatIds.HASTE, 100.0, "test"))
	var text: String = "\n".join(SkillTooltip.lines(battle, bash))
	# 冷卻點數併入急速（SX-25）：3 ÷ (1 + (100 + 10) ÷ 100) = 1.4286 秒，比基礎值短 52%。
	assert_string_contains(
		text,
		SkillTooltip.tr_key("UI_TOOLTIP_COOLDOWN_REDUCED") % [3.0 / 2.1, 52],
		"冷卻含急速與冷卻點數，並寫出縮短的百分比"
	)
	assert_string_contains(text, "%s +20%%" % SkillTooltip.tr_key("AFFIX_DAMAGE"), "強化來源列出傷害 +20%")
	assert_string_contains(text, "%s +10" % SkillTooltip.tr_key("AFFIX_COOLDOWN"), "強化來源列出冷卻縮減 +10")
	assert_string_contains(
		text,
		SkillTooltip.tr_key("UI_TOOLTIP_TALENTS") % SkillTooltip.tr_key("UI_TOOLTIP_NONE"),
		"還沒有天賦"
	)
	battle.stats.block.add_modifier(
		Modifier.flat(StatIds.DAMAGE_BONUS, 0.1, "talent_x", Modifier.SourceKind.TALENT)
	)
	assert_string_contains(SkillTooltip.talent_text(battle.stats), "damage_bonus +0.10", "天賦來源列出貢獻")


func test_basic_attack_tooltip() -> void:
	var battle: Battle = _battle()
	var text: String = "\n".join(SkillTooltip.basic_lines(battle))
	assert_string_contains(text, SkillTooltip.tr_key("SKILL_SW_BASIC_NAME"), "名稱是揮砍")
	assert_string_contains(
		text, SkillTooltip.tr_key("UI_TOOLTIP_PER_HIT") % 40.0, "每擊 ATK 40 × 1.0"
	)
