class_name BuffBehavior
extends SkillBehavior
## 增益：給自己加上資料 params.modifiers 的數值修正（× 品質加成，SkillQuality），持續 duration 秒。
## 修正的來源 ID 是 "skill:<技能 ID>"，再次施放時先移除舊的再加上（重新計時，不疊加）；
## 時間到就移除，數值回到原樣。二重詠唱不重複發動【提案】。
## （霸體的免疫擊退與硬直要等玩家有擊退與硬直機制；目前以資料中的護甲與減傷代表。）
## 荊棘反震（霸體，M-51.2）：params.thorns 有寫時，生效期間這一步玩家被打中（Battle.step_hits_taken：
## 不含被迴避、無敵時的；含被護盾吸收的、地圖危險的【提案】），就對半徑 radius（× 範圍倍率）內看得到的怪
## 各打一下：power_terms 的換算項（1.2 × ATK ＋ 15 × 護甲，第 3.2 節、PowerTerms），照常擲爆擊、吃堅城的傷害加成。
## 內置冷卻 icd 秒。命中記在這個技能底下（沒有 on_hit、沒有神祇），結算在 SkillCaster.step 裡。

const SOURCE_PREFIX: String = "skill:"
const KIND_IDS: Dictionary[String, Modifier.Kind] = {
	"flat": Modifier.Kind.FLAT, "add_pct": Modifier.Kind.ADD_PCT, "mult": Modifier.Kind.MULT
}
## 施放時在玩家腳下閃一下的圓的半徑（只是灰盒特效）。
const FLASH_RADIUS: float = 1.2
const PARAM_THORNS: String = "thorns"

## 荊棘反震的內置冷卻剩餘（秒）與累計次數（測試、情境用）。
var thorns_wait: float = 0.0
var thorns_pulses: int = 0


func fire(battle: Battle, skill: SkillInstance, _target: int, _at: Vector2) -> void:
	var source: String = SOURCE_PREFIX + skill.id
	battle.stats.block.remove_by_source(source)
	var list: Variant = skill.param_value("modifiers")
	if list is Array:
		for entry: Variant in list as Array:
			if entry is Dictionary:
				var spec: Dictionary = entry
				battle.stats.block.add_modifier(
					Modifier.new(
						StringName(str(spec.get("stat", ""))),
						KIND_IDS.get(str(spec.get("kind", "flat")), Modifier.Kind.FLAT),
						float(spec.get("value", 0.0)) * SkillQuality.strength_scale(skill),
						source,
						Modifier.SourceKind.BUFF
					)
				)
	skill.effect_remaining = skill.duration()
	battle.refresh_stats()
	battle.effects.add_ring(battle.motor.position, FLASH_RADIUS, effect_color(skill))


func allows_double_cast() -> bool:
	return false


func step(battle: Battle, skill: SkillInstance, delta: float) -> void:
	thorns_wait = maxf(0.0, thorns_wait - delta)
	if skill.effect_remaining <= 0.0:
		return
	if battle.step_hits_taken > 0 and thorns_wait <= 0.0:
		var thorns: Variant = skill.param_value(PARAM_THORNS)
		if thorns is Dictionary:
			_thorns(battle, skill, thorns)
	skill.effect_remaining -= delta
	if skill.effect_remaining <= 0.0:
		skill.effect_remaining = 0.0
		battle.stats.block.remove_by_source(SOURCE_PREFIX + skill.id)
		battle.refresh_stats()


## 這個技能的增益目前是否生效。
static func is_active(skill: SkillInstance) -> bool:
	return skill.effect_remaining > 0.0


func _thorns(battle: Battle, skill: SkillInstance, spec: Dictionary) -> void:
	thorns_wait = float(spec.get("icd", 0.0))
	thorns_pulses += 1
	var enemies: EnemyManager = battle.enemies
	var center: Vector2 = battle.motor.position
	var radius: float = float(spec.get("radius", 0.0)) * skill.area_multiplier()
	var flat: float = PowerTerms.flat(battle.stats, spec.get(PowerTerms.KEY), skill.skill_scale)
	battle.effects.add_ring(center, radius, effect_color(skill))
	var calculator: DamageCalculator = battle.calculator
	MapInteractables.circle(battle, center, radius, skill.id)
	var inside: PackedInt32Array = enemies.query_circle(center, radius)
	for index: int in Targeting.visible_only(enemies, center, radius, inside):
		var amount: float = calculator.roll(
			CharacterStats.SCALING_ATK, 0.0, skill.crit_bonus(), 0.0, flat
		)
		battle.hits.strike(
			enemies,
			index,
			amount,
			skill.id,
			calculator.last_crit,
			calculator.last_type,
			skill.element,
			calculator.last_crit_multiplier
		)
