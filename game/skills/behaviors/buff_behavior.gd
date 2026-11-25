class_name BuffBehavior
extends SkillBehavior
## 增益：給自己加上資料 params.modifiers 的數值修正（× 品質加成，SkillQuality），持續 duration 秒。
## 修正的來源 ID 是 "skill:<技能 ID>"，再次施放時先移除舊的再加上（重新計時，不疊加）；
## 時間到就移除，數值回到原樣。二重詠唱不重複發動【提案】。
## （霸體的免疫擊退與硬直要等玩家有擊退與硬直機制；目前以資料中的護甲與減傷代表。）

const SOURCE_PREFIX: String = "skill:"
const KIND_IDS: Dictionary[String, Modifier.Kind] = {
	"flat": Modifier.Kind.FLAT, "add_pct": Modifier.Kind.ADD_PCT, "mult": Modifier.Kind.MULT
}
## 施放時在玩家腳下閃一下的圓的半徑（只是灰盒特效）。
const FLASH_RADIUS: float = 1.2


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
	if skill.effect_remaining <= 0.0:
		return
	skill.effect_remaining -= delta
	if skill.effect_remaining <= 0.0:
		skill.effect_remaining = 0.0
		battle.stats.block.remove_by_source(SOURCE_PREFIX + skill.id)
		battle.refresh_stats()


## 這個技能的增益目前是否生效。
static func is_active(skill: SkillInstance) -> bool:
	return skill.effect_remaining > 0.0
