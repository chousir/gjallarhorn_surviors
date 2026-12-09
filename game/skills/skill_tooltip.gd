class_name SkillTooltip
extends RefCounted
## 技能的拆解 tooltip（SV-05）：名稱下兩行是技能標示（SX-28，SkillLabels：類型・物理／吃 ATK・近戰／屬性・目標規則），
## 接著每擊傷害、總傷害、冷卻（冷卻點數併入急速時另列急速合計）、
## 射程與範圍加成（曲線前後）、數量、必定穿透、爆擊、二重詠唱、強化來源、天賦來源。
## 全部由目前的數值即時算出（CharacterStats、SkillInstance 的詞條、RunState），所以和實際傷害一致。
## 文字走翻譯表；本類別只組字串，不建立介面。不依賴場景樹。

const NONE_KEY: String = "UI_TOOLTIP_NONE"
## 詞條 ID → 翻譯鍵。
const AFFIX_KEYS: Dictionary[String, String] = {
	"damage": "AFFIX_DAMAGE",
	"cooldown": "AFFIX_COOLDOWN",
	"projectiles": "AFFIX_PROJECTILES",
	"pulses": "AFFIX_PULSES",
	"range": "AFFIX_RANGE",
	"area": "AFFIX_AREA",
	"duration": "AFFIX_DURATION",
	"speed": "AFFIX_SPEED",
	"targets": "AFFIX_TARGETS",
	"pierce": "AFFIX_PIERCE",
	"strength": "AFFIX_STRENGTH",
}
## 天賦來源要列出的數值（目前的傷害、爆擊、急速類）。
const TALENT_STATS: Array[StringName] = [
	&"damage_bonus", &"crit_bonus", &"crit_damage_bonus", &"haste", &"double_cast_bonus"
]


## 技能每一擊的傷害（不含爆擊、不含目標易傷）：(基礎攻擊力 × 倍率 + 換算項) × (1 + 傷害加成) × 本局等級倍率。
static func per_hit(
	battle: Battle, scaling: String, multiplier: float, flat_power: float = 0.0
) -> float:
	return Formulas.skill_damage(
		battle.stats.base_power(scaling) * multiplier + flat_power,
		1.0,
		battle.stats.damage_bonus(scaling),
		battle.run.damage_multiplier(),
		false,
		battle.stats.crit_damage(),
		0.0
	)


## 主動技能的 tooltip（第一行是名稱與等級）。
static func lines(battle: Battle, skill: SkillInstance) -> PackedStringArray:
	var stats: CharacterStats = battle.stats
	var result: PackedStringArray = [
		(
			"%s  %s"
			% [
				tr_key("SKILL_%s_NAME" % skill.id.to_upper()),
				tr_key("UI_SKILLBAR_LEVEL") % skill.level
			]
		),
		(
			tr_key("UI_TOOLTIP_PER_HIT")
			% per_hit(
				battle,
				skill.scaling(),
				skill.multiplier(),
				PowerTerms.of_skill(skill, battle.stats)
			)
		),
		tr_key("UI_TOOLTIP_TOTAL") % float(battle.run.damage_by_source.get(skill.id, 0.0)),
		cooldown_line(skill.cooldown(stats), skill.base_cooldown()),
	]
	result = _with_labels(result, skill.data)
	var range_raw: float = skill.affix(SkillInstance.AFFIX_RANGE)
	var area_raw: float = (
		skill.affix(SkillInstance.AFFIX_AREA) + skill.area_bonus + skill.burst_area
	)
	result.append_array(
		_scale_lines(
			stats,
			skill.affix(SkillInstance.AFFIX_COOLDOWN),
			[range_raw, skill.scales.attack_range(range_raw)],
			[area_raw, skill.area_multiplier() - 1.0]
		)
	)
	result.append(tr_key("UI_TOOLTIP_COUNT") % skill.count())
	# 投射物技能的目標詞條是每發的必定穿透（SX-29），不在數量裡。
	if skill.behavior is ProjectileBehavior and ProjectileBehavior.sure_pierces(skill) > 0:
		result.append(tr_key("UI_TOOLTIP_SURE_PIERCE") % ProjectileBehavior.sure_pierces(skill))
	if skill.pierce_chance() > 0.0:
		result.append(tr_key("UI_TOOLTIP_PIERCE") % (skill.pierce_chance() * 100.0))
	result.append_array(_shared_lines(battle, skill.crit_bonus()))
	result.append(tr_key("UI_TOOLTIP_AFFIXES") % affix_text(skill))
	result.append(tr_key("UI_TOOLTIP_TALENTS") % talent_text(stats, skill.talent_affixes))
	result.append_array(god_lines(battle, skill.id))
	return result


## 普攻的 tooltip（數量 = 近戰一次打幾個目標、投射物一次發射幾發；冷卻 = 目前的普攻間隔）。
static func basic_lines(battle: Battle) -> PackedStringArray:
	var attack: BasicAttack = battle.attack
	var result: PackedStringArray = [
		tr_key("SKILL_%s_NAME" % attack.id.to_upper()),
		tr_key("UI_TOOLTIP_PER_HIT") % per_hit(battle, attack.scaling, attack.multiplier),
		tr_key("UI_TOOLTIP_TOTAL") % float(battle.run.damage_by_source.get(attack.id, 0.0)),
		cooldown_line(attack.interval, battle.basic_attack_base_interval()),
	]
	result = _with_labels(result, GameData.get_skill(attack.id))
	var reach_raw: float = attack.affixes.get(SkillInstance.AFFIX_RANGE, 0.0) + attack.reach_bonus
	var reach_curved: float = (
		attack.reach / attack.base_reach - 1.0 if attack.base_reach > 0.0 else 0.0
	)
	result.append_array(
		_scale_lines(
			battle.stats,
			attack.affix_total(SkillInstance.AFFIX_COOLDOWN),
			[reach_raw, reach_curved],
			[0.0, 0.0]
		)
	)
	result.append(tr_key("UI_TOOLTIP_COUNT") % attack.count())
	# 普攻的被動：橫掃的波及比例、魔力彈的貫穿機率。
	if attack.cleave_ratio > 0.0:
		result.append(tr_key("UI_TOOLTIP_CLEAVE") % (attack.cleave_ratio * 100.0))
	if attack.pierce_chance() > 0.0:
		result.append(tr_key("UI_TOOLTIP_PIERCE") % (attack.pierce_chance() * 100.0))
	if attack.count() > 1 and attack.same_target_falloff < 1.0:
		result.append(tr_key("UI_TOOLTIP_SAME_TARGET") % (attack.same_target_falloff * 100.0))
	result.append_array(_shared_lines(battle))
	result.append(tr_key("UI_TOOLTIP_TALENTS") % talent_text(battle.stats, attack.talent_affixes))
	result.append_array(god_lines(battle, attack.id))
	return result


## 技能標示（SX-28）插在名稱那一行後面。
static func _with_labels(lines: PackedStringArray, data: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = lines.slice(0, 1)
	result.append_array(SkillLabels.tooltip_lines(data))
	result.append_array(lines.slice(1))
	return result


## 掛在這個技能上的神祇：「神祇：名稱　精煉 n」與效果說明；沒有時不加行。
static func god_lines(battle: Battle, skill_id: String) -> PackedStringArray:
	var god: GodModifier = battle.god
	if god == null or god.skill_id != skill_id:
		return []
	return [
		tr_key("UI_TOOLTIP_GOD") % [GodModifier.name_of(god.id), god.refine],
		god.description(),
	]


## 冷卻那一行：實際秒數，比基礎值短時加上縮短的百分比（例：「冷卻 3.96 秒（−21%）」）。
static func cooldown_line(actual: float, base: float) -> String:
	var reduced: int = roundi((1.0 - actual / base) * 100.0) if base > 0.0 else 0
	if reduced <= 0:
		return tr_key("UI_TOOLTIP_COOLDOWN") % actual
	return tr_key("UI_TOOLTIP_COOLDOWN_REDUCED") % [actual, reduced]


## 冷卻點數併入急速時的急速合計（「急速 66.3 + 冷卻點數 6 = 72.3」），以及射程、範圍加成
## （曲線前後；曲線沒有壓縮時只寫一個數）。range_pair、area_pair：[曲線前, 曲線後]，0 不列。
static func _scale_lines(
	stats: CharacterStats, cooldown_points: float, range_pair: Array, area_pair: Array
) -> PackedStringArray:
	var result: PackedStringArray = []
	if stats.scales.pools_cooldown_points:
		var haste: float = stats.haste()
		result.append(
			(
				tr_key("UI_TOOLTIP_HASTE_POOL")
				% [
					points_text(haste),
					points_text(cooldown_points),
					points_text(haste + cooldown_points)
				]
			)
		)
	result.append_array(_curved_line("UI_TOOLTIP_RANGE", range_pair))
	result.append_array(_curved_line("UI_TOOLTIP_AREA", area_pair))
	return result


## 「射程加成 +30%」或「範圍加成 +133%（曲線後 +112%）」；加成 0 時不列。
static func _curved_line(key: String, pair: Array) -> PackedStringArray:
	var raw: float = float(pair[0])
	var curved: float = float(pair[1])
	if is_zero_approx(raw):
		return []
	if absf(raw - curved) < 0.0005:
		return [tr_key(key) % (raw * 100.0)]
	return [tr_key(key + "_CURVED") % [raw * 100.0, curved * 100.0]]


## 點數的寫法：整數不帶小數（6），否則一位小數（7.5）。
static func points_text(value: float) -> String:
	return ("%.1f" % value).trim_suffix(".0")


## 已取得的強化詞條（例：傷害 +20%、冷卻縮減 +13.5、數量 +1），加上新技能卡的品質加成
## （例：品質（稀有）傷害 +10%）與數量卡的品質傷害（SX-17）。
static func affix_text(skill: SkillInstance) -> String:
	var parts: PackedStringArray = []
	if skill.quality_bonus > 0.0:
		parts.append(
			(
				tr_key("UI_TOOLTIP_QUALITY")
				% [
					tr_key(LevelUpPanel.QUALITY_KEYS[clampi(skill.quality, 0, 4)]),
					LevelUpPanel.affix_line(SkillQuality.stat(skill), skill.quality_bonus)
				]
			)
		)
	if skill.affix_quality_damage > 0.0:
		parts.append(
			(
				tr_key("UI_TOOLTIP_COUNT_QUALITY")
				% LevelUpPanel.affix_line(SkillInstance.AFFIX_DAMAGE, skill.affix_quality_damage)
			)
		)
	var ids: Array = skill.affixes.keys()
	ids.sort()
	for affix_id: Variant in ids:
		var key: String = str(affix_id)
		var value: float = skill.affixes[key]
		var label: String = tr_key(AFFIX_KEYS.get(key, key))
		if key == SkillInstance.AFFIX_COOLDOWN:
			if value != 0.0:
				parts.append("%s +%s" % [label, points_text(value)])
		elif key in SkillInstance.COUNT_AFFIXES:
			parts.append("%s +%d" % [label, int(value)])
		elif value != 0.0:
			parts.append("%s +%.0f%%" % [label, value * 100.0])
	return "、".join(parts) if not parts.is_empty() else tr_key(NONE_KEY)


## 天賦對傷害類數值的貢獻，加上天賦給這個技能的詞條（例：「持續時間 +30%」「數量 +1」）。
static func talent_text(stats: CharacterStats, affixes: Dictionary = {}) -> String:
	var parts: PackedStringArray = []
	for affix_id: Variant in affixes:
		var key: String = str(affix_id)
		var value: float = float(affixes[affix_id])
		var label: String = tr_key(AFFIX_KEYS.get(key, key))
		if key == SkillInstance.AFFIX_COOLDOWN:
			parts.append("%s +%s" % [label, points_text(value)])
		elif key in SkillInstance.COUNT_AFFIXES:
			parts.append("%s +%d" % [label, int(value)])
		else:
			parts.append("%s +%.0f%%" % [label, value * 100.0])
	for stat_id: StringName in TALENT_STATS:
		var contribution: Dictionary[Modifier.Kind, float] = (
			stats.block.contribution_by_source_kind(stat_id, Modifier.SourceKind.TALENT)
		)
		for kind: Modifier.Kind in contribution:
			parts.append("%s %+.2f" % [String(stat_id), contribution[kind]])
	return "、".join(parts) if not parts.is_empty() else tr_key(NONE_KEY)


## crit_bonus：這個技能自己的爆擊加成（神祇提爾），和 DamageCalculator.roll 一樣：爆擊率上限 100%，
## 超過的部分換成爆傷（M-51.1，另列一行）。
static func _shared_lines(battle: Battle, crit_bonus: float = 0.0) -> PackedStringArray:
	var raw: float = battle.stats.raw_crit_rate() + crit_bonus
	var result: PackedStringArray = [
		tr_key("UI_TOOLTIP_CRIT") % (Formulas.effective_crit_rate(raw) * 100.0)
	]
	var overflow: float = Formulas.crit_damage_with_overflow(
		0.0, raw, battle.stats.crit_overflow_ratio
	)
	if overflow > 0.0:
		result.append(tr_key("UI_TOOLTIP_CRIT_OVERFLOW") % (overflow * 100.0))
	result.append(tr_key("UI_TOOLTIP_DOUBLE_CAST") % (battle.stats.double_cast_rate() * 100.0))
	return result


## 翻譯（在沒有場景樹的測試裡也能用）。
static func tr_key(key: String) -> String:
	return TranslationServer.translate(key)
