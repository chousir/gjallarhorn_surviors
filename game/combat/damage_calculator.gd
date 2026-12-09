class_name DamageCalculator
extends RefCounted
## 玩家對怪物的單次傷害（03-formulas.md 第 3 節）：
## 基礎攻擊力（ATK／MATK／兩者相加，依技能）× 技能倍率 × (1 + 傷害加成) × 本局等級倍率 × (爆擊時) 爆擊傷害倍率。
## 爆擊（第 3.1 節，M-51.1）：總爆擊率 = 面板（不封頂）＋這一下的爆擊加成；實際爆擊率 min(1, 總爆擊率)，
## 超過 1 的部分 × crit_overflow_ratio 加進這一下的爆擊傷害倍率。
## 傷害加成 = 通用的 + 這一類（物理或魔法）的（CharacterStats.damage_bonus(scaling)）。
## 目標的易傷在命中時由 HitLog.strike 依目標狀態另外乘上。
## 爆擊用自己的亂數來源（Battle.combat_rng），不影響生成器的亂數序列。
## 不依賴場景樹。

var stats: CharacterStats
var run: RunState
var rng: Rng
## 上一次 roll 是否爆擊，以及傷害類型（HitLog.TYPE_*：ATK 或混合為物理、MATK 為魔法）。
var last_crit: bool = false
## 上一次 roll 爆擊時的爆擊倍率（含溢位）；沒爆擊時 1。HitLog.strike 用它算未爆擊的傷害（持續傷害的基準）。
var last_crit_multiplier: float = 1.0
var last_type: int = HitLog.TYPE_PHYSICAL


func _init(character: CharacterStats, run_state: RunState, combat_rng: Rng) -> void:
	stats = character
	run = run_state
	rng = combat_rng


## 算出一下傷害（含爆擊判定），是否爆擊記在 last_crit。crit_bonus／crit_damage_bonus：
## 這一下額外的爆擊率與爆擊傷害（神祇提爾、破陣的必爆 1.0；平常是 0）。
## flat_power：換算項的傷害（護甲、盾 DEF；第 3.2 節），加在「基礎攻擊力 × 倍率」上再一起乘加成與爆擊。
func roll(
	scaling: String,
	multiplier: float,
	crit_bonus: float = 0.0,
	crit_damage_bonus: float = 0.0,
	flat_power: float = 0.0
) -> float:
	var raw: float = stats.raw_crit_rate() + crit_bonus
	last_crit = rng.chance(Formulas.effective_crit_rate(raw))
	last_type = (
		HitLog.TYPE_MAGIC if scaling == CharacterStats.SCALING_MATK else HitLog.TYPE_PHYSICAL
	)
	var crit_damage: float = Formulas.crit_damage_with_overflow(
		stats.crit_damage() + crit_damage_bonus, raw, stats.crit_overflow_ratio
	)
	last_crit_multiplier = crit_damage if last_crit else 1.0
	return Formulas.skill_damage(
		stats.base_power(scaling) * multiplier + flat_power,
		1.0,
		stats.damage_bonus(scaling),
		run.damage_multiplier(),
		last_crit,
		crit_damage,
		0.0
	)
