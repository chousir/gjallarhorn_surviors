class_name Formulas
extends RefCounted
## 公式集中處：全部是純函式，逐一對應 docs/design/03-formulas.md 的章節。
## 不依賴場景樹，可在 headless 測試中直接呼叫。
##
## 數值的放法：
## - 【規格】的數值（原始需求明定、不可任意更動）是公式結構的一部分，寫成本檔的常數。
## - 【提案】的數值（待使用者審稿、之後要調整）放在 data/balance.json，由呼叫端當參數傳進來；
##   本檔不讀檔、不依賴 GameData，所以測試可以直接給任意係數。
## 百分比一律用小數表示（0.2 = 20%）。

# ---- 第 1 節：素質【規格】 ----
## 創角的初始素質點（S1.2-02）。
const CREATION_ATTRIBUTE_POINTS: int = 48
## 近戰職業每點 STR 的 ATK；遠程職業每點 STR 的 ATK（S1.7-01）。
const MELEE_ATK_PER_STR: float = 3.0
const RANGED_ATK_PER_STR: float = 1.0
## 每點 AGI 的急速與迴避（S1.7-02）。
const HASTE_PER_AGI: float = 0.67
const EVASION_PER_AGI: float = 0.002
## 每點 VIT 的最大 HP%、HP／秒、治療量%（S1.7-03）。
const HP_PCT_PER_VIT: float = 0.02
const REGEN_PER_VIT: float = 0.1
const HEAL_PCT_PER_VIT: float = 0.02
## 每點 INT 的 MATK（S1.7-04）。
const MATK_PER_INT: float = 3.0
## 每點 DEX 的二重詠唱；遠程職業每點 DEX 的 ATK（S1.7-05）。
const DOUBLE_CAST_PER_DEX: float = 0.001
const RANGED_ATK_PER_DEX: float = 3.0
## 每點 LUK 的爆擊、迴避、二重詠唱（S1.7-06）。
const CRIT_PER_LUK: float = 0.003
const EVASION_PER_LUK: float = 0.001
const DOUBLE_CAST_PER_LUK: float = 0.0005

# ---- 第 3、4 節 ----
## 03-formulas.md 第 4 節：急速換算冷卻的基準值（公式結構的一部分，屬【規格】，不是平衡參數）。
const HASTE_BASE: float = 100.0
## S1.5-01【規格】：本局每升 1 級，總傷害 +3%。
const RUN_LEVEL_DAMAGE_PER_LEVEL: float = 0.03
## S1.5-01【規格】：本局每升 1 級，最大 HP +0.5%。
const RUN_LEVEL_HP_PER_LEVEL: float = 0.005
## S1.5-01、S1.7-14【規格】：本局升級時立即回復最大 HP 的 30%。
const RUN_LEVEL_HEAL_RATIO: float = 0.3

# ---- 第 6 節：詠唱【規格：達門檻瞬發】 ----
const CAST_DEX_THRESHOLD_SINGLE: float = 100.0
const CAST_DEX_THRESHOLD_AREA: float = 150.0
## 詠唱速度換算的基準值（與急速同一種形式）。
const CAST_SPEED_BASE: float = 100.0

# ---- 第 7 節：上限【規格】 ----
const CRIT_RATE_CAP: float = 1.0
const DOUBLE_CAST_CAP: float = 1.0

# ---- 第 9 節：承傷【規格】 ----
## 百分比減傷上限 60%（S1.7-10）。
const DAMAGE_REDUCTION_CAP: float = 0.6
## 承傷的最低值（S1.7-10）。
const MIN_DAMAGE_TAKEN: float = 1.0

# ---- 第 10 節：回復【規格】 ----
## 烤肉回復最大 HP 的 15%，至少 30 點（S1.7-12）。
const MEAT_HEAL_RATIO: float = 0.15
const MEAT_HEAL_MIN: float = 30.0

# ---- 第 12 節：貫穿【規格】 ----
const PIERCE_CHANCE_CAP: float = 0.75

# ---- 第 13 節：品質 ----
## 五種品質的最大序號（普通 0 … 傳說 4）。
const QUALITY_MAX_INDEX: int = 4

# ---- 第 15 節：難度滑桿【規格】 ----
## 每個滑桿全滿時的戰利品加成。
const LOOT_BONUS_PER_SLIDER: float = 0.2

# ---- 第 16 節：裝備階級【規格，解讀為線性】 ----
const TIER_GROWTH: float = 0.1

# ---- 第 21 節：結算經驗 ----
## 乘法的浮點誤差（例如 0.35 × 20 = 6.999…）不要讓 floor 少給 1 點。
const XP_EPSILON: float = 1e-6

# ==== 第 1 節：素質 ====


## 03-formulas.md 第 1 節【提案】：素質目前值為 value 時，升到 value + 1 的消耗
## = floor((value − 1) ÷ step) + base。balance.json 的 attributes（point_cost_base、point_cost_step）。
static func attribute_point_cost(value: int, cost_base: int, cost_step: int) -> int:
	return floori(float(value - 1) / float(cost_step)) + cost_base


## 把素質從 from_value 升到 to_value 的總消耗（逐點相加）。
static func attribute_cost_between(
	from_value: int, to_value: int, cost_base: int, cost_step: int
) -> int:
	var total: int = 0
	for value: int in range(from_value, to_value):
		total += attribute_point_cost(value, cost_base, cost_step)
	return total


## 03-formulas.md 第 1 節【提案】：Base 升到 new_level 時得到的素質點 = floor(new_level ÷ divisor) + base。
## balance.json 的 attributes（points_per_level_base、points_per_level_divisor）。
static func attribute_points_for_level(new_level: int, points_base: int, divisor: int) -> int:
	return floori(float(new_level) / float(divisor)) + points_base


## 第 1 節【規格】：AGI 換算的急速。
static func haste_from_agi(agi: float) -> float:
	return HASTE_PER_AGI * agi


# ==== 第 2 節：ATK 與 MATK【規格】 ====


## 近戰 ATK = 裝備 ATK + 3 × STR。
static func melee_atk(equipment_atk: float, strength: float) -> float:
	return equipment_atk + MELEE_ATK_PER_STR * strength


## 遠程 ATK = 裝備 ATK + STR + 3 × DEX。
static func ranged_atk(equipment_atk: float, strength: float, dexterity: float) -> float:
	return equipment_atk + RANGED_ATK_PER_STR * strength + RANGED_ATK_PER_DEX * dexterity


## MATK = 裝備 MATK + 3 × INT。
static func matk(equipment_matk: float, intelligence: float) -> float:
	return equipment_matk + MATK_PER_INT * intelligence


# ==== 第 3 節：技能傷害【提案】 ====


## 單次傷害 = 基礎攻擊力 × 技能倍率 × (1 + 傷害加成) × 本局等級倍率 × (爆擊時) 爆擊傷害倍率 × (1 + 易傷)。
## crit_damage：爆擊傷害倍率（基礎 1.5 加上各來源，balance.json 的 combat_stats.crit_damage_base）。
static func skill_damage(
	base_power: float,
	multiplier: float,
	damage_bonus: float,
	run_level: int,
	is_crit: bool,
	crit_damage: float,
	vulnerability: float
) -> float:
	var amount: float = (
		base_power * multiplier * (1.0 + damage_bonus) * run_level_damage_multiplier(run_level)
	)
	if is_crit:
		amount *= crit_damage
	return amount * (1.0 + vulnerability)


## 第 3 節【規格】：本局等級倍率 = 1 + 0.03 × (本局等級 − 1)。
static func run_level_damage_multiplier(level: int) -> float:
	return 1.0 + RUN_LEVEL_DAMAGE_PER_LEVEL * float(level - 1)


# ==== 第 4 節：急速與冷卻【規格】 ====


## 冷卻倍率 = 100 ÷ (100 + 急速)。
static func cooldown_multiplier(haste: float) -> float:
	return HASTE_BASE / (HASTE_BASE + haste)


## 冷卻縮減點數的縮減比例（D-14，WP3B.1）= 上限 × 點數 ÷ (點數 + 半值點數)：邊際遞減、永遠小於上限。
## 上限【使用者】0.25、半值點數【提案】20，都在 balance.json 的 cooldown_points。
static func cooldown_reduction_ratio(points: float, cap: float, half_points: float) -> float:
	if points <= 0.0 or cap <= 0.0:
		return 0.0
	return cap * points / (points + maxf(0.0, half_points))


## 實際冷卻 = 基礎冷卻 × 100 ÷ (100 + 急速) × (1 − 縮減比例)。急速不受縮減上限限制，兩者相乘。
static func actual_cooldown(
	base_cooldown: float, haste: float, cooldown_points: float, cap: float, half_points: float
) -> float:
	return (
		base_cooldown
		* cooldown_multiplier(haste)
		* (1.0 - cooldown_reduction_ratio(cooldown_points, cap, half_points))
	)


# ==== 第 5 節：普攻間隔【提案】 ====


## 普攻急速 = 急速 + 0.17 × DEX（balance.json 的 combat_stats.attack_haste_per_dex）。
static func attack_haste(haste: float, dexterity: float, haste_per_dex: float) -> float:
	return haste + haste_per_dex * dexterity


## 普攻間隔 = max(下限, 武器基礎間隔 × 100 ÷ (100 + 普攻急速))。
## 下限在 balance.json 的 combat_stats.attack_interval_min；武器基礎間隔在 weapon_classes。
static func attack_interval(
	weapon_interval: float, attack_haste_value: float, minimum: float
) -> float:
	return maxf(minimum, weapon_interval * HASTE_BASE / (HASTE_BASE + attack_haste_value))


# ==== 第 6 節：詠唱時間 ====


## 詠唱時間 = 基礎詠唱 × max(0, 1 − DEX ÷ 門檻) × 100 ÷ (100 + 詠唱速度)。
## 門檻【規格】：單體技能 CAST_DEX_THRESHOLD_SINGLE、範圍技能 CAST_DEX_THRESHOLD_AREA；線性縮短【提案】。
static func cast_time(
	base_cast: float, dexterity: float, threshold: float, cast_speed: float
) -> float:
	var dex_factor: float = maxf(0.0, 1.0 - dexterity / threshold)
	return base_cast * dex_factor * CAST_SPEED_BASE / (CAST_SPEED_BASE + cast_speed)


# ==== 第 7 節：爆擊、二重詠唱、迴避 ====


## 爆擊率 = LUK × 0.3% + 其他來源，上限 100%。
static func crit_rate(luck: float, bonus: float) -> float:
	return minf(CRIT_RATE_CAP, CRIT_PER_LUK * luck + bonus)


## 二重詠唱率 = DEX × 0.1% + LUK × 0.05% + 其他來源，上限 100%。
static func double_cast_rate(dexterity: float, luck: float, bonus: float) -> float:
	return minf(
		DOUBLE_CAST_CAP, DOUBLE_CAST_PER_DEX * dexterity + DOUBLE_CAST_PER_LUK * luck + bonus
	)


## 迴避率 = AGI × 0.2% + LUK × 0.1% + 其他來源，上限 cap【提案 75%，balance.json 的 combat_stats.evasion_cap】。
static func evasion_rate(agility: float, luck: float, bonus: float, cap: float) -> float:
	return minf(cap, EVASION_PER_AGI * agility + EVASION_PER_LUK * luck + bonus)


# ==== 第 8 節：最大 HP【提案】 ====


## 最大 HP = (職業基礎 + 職業成長 × Base 等級 + 固定 HP 加成) × (1 + 0.02 × VIT + 其他 HP%)
##         × (1 + 0.005 × (本局等級 − 1))。職業基礎與成長在 classes.json（base_hp、hp_per_base_level）。
static func max_hp(
	class_base: float,
	class_growth: float,
	base_level: int,
	flat_bonus: float,
	vitality: float,
	hp_pct_bonus: float,
	run_level: int
) -> float:
	return (
		(class_base + class_growth * float(base_level) + flat_bonus)
		* (1.0 + HP_PCT_PER_VIT * vitality + hp_pct_bonus)
		* run_level_hp_multiplier(run_level)
	)


## 最大 HP 的本局等級倍率 = 1 + 0.005 × (本局等級 − 1)【規格】。
## 每次都由基礎值重算，不是每升一級乘上 1.005（那樣會複利）。
static func run_level_hp_multiplier(level: int) -> float:
	return 1.0 + RUN_LEVEL_HP_PER_LEVEL * float(level - 1)


# ==== 第 9 節：承傷【規格】 ====


## 裝備 DEF% = 總 DEF ÷ (總 DEF + 常數)【提案：常數 100，balance.json 的 combat_stats.def_constant】。
static func def_percent(total_def: float, constant: float) -> float:
	if total_def <= 0.0:
		return 0.0
	return total_def / (total_def + constant)


## 未迴避時的最終傷害 = max(1, (怪物傷害 − 固定護甲) × (1 − 百分比減傷) × (1 − 裝備 DEF%))，
## 百分比減傷以 60% 為上限。迴避在呼叫端先判定（成功就是 Miss、傷害 0）。
static func damage_taken(
	raw_damage: float, armor: float, reduction: float, def_pct: float
) -> float:
	var capped: float = clampf(reduction, 0.0, DAMAGE_REDUCTION_CAP)
	return maxf(
		MIN_DAMAGE_TAKEN, (raw_damage - armor) * (1.0 - capped) * (1.0 - clampf(def_pct, 0.0, 1.0))
	)


# ==== 第 10 節：生命回復【規格】 ====


## 自然回復（HP／秒）= 0.1 × VIT + 裝備／祝福。
static func natural_regen(vitality: float, bonus: float) -> float:
	return REGEN_PER_VIT * vitality + bonus


## 治療量倍率 = 1 + 0.02 × VIT。
static func heal_multiplier(vitality: float) -> float:
	return 1.0 + HEAL_PCT_PER_VIT * vitality


## 烤肉回復量 = max(30, 最大 HP × 15%) × (1 + 0.02 × VIT)。
static func meat_heal(max_hp_value: float, vitality: float) -> float:
	return maxf(MEAT_HEAL_MIN, max_hp_value * MEAT_HEAL_RATIO) * heal_multiplier(vitality)


## 升級回復量 = 最大 HP × 30%（以升級後的最大 HP 計）。
static func run_level_heal(max_hp_value: float) -> float:
	return max_hp_value * RUN_LEVEL_HEAL_RATIO


# ==== 第 11 節：本局經驗曲線【提案】 ====


## 升到下一級所需經驗 = a + b × L + c × L²（L = 目前本局等級）。
## 係數在 balance.json 的 run_level（xp_base、xp_linear、xp_quadratic）。
static func run_level_xp_to_next(
	level: int, xp_base: float, xp_linear: float, xp_quadratic: float
) -> float:
	var current: float = float(level)
	return xp_base + xp_linear * current + xp_quadratic * current * current


# ==== 第 12 節：貫穿【規格】 ====


## 每穿過一個敵人的貫穿機率 = min(75%, 所有來源加總)。
static func pierce_chance(total: float) -> float:
	return clampf(total, 0.0, PIERCE_CHANCE_CAP)


# ==== 第 13 節：品質 ====


## 區間型數值依品質線性取值：最小值 + (最大值 − 最小值) × (品質序號 ÷ 4)。
static func quality_value(minimum: float, maximum: float, quality_index: int) -> float:
	var index: int = clampi(quality_index, 0, QUALITY_MAX_INDEX)
	return minimum + (maximum - minimum) * float(index) / float(QUALITY_MAX_INDEX)


## 第 13 節【提案】：品質機率（權重，五種品質依序為普通、優良、稀有、史詩、傳說）。
## 發現率每 10% 從「普通」移走 shift 個百分點，依 split（2：1.5：1：0.5）分給較高的四種品質；
## 普通降到 0 之後，再高的發現率不再有效果。base、shift、split 在 balance.json 的 draft。
static func quality_weights(
	discovery: float, base: PackedFloat32Array, shift_per_10pct: float, split: PackedFloat32Array
) -> PackedFloat32Array:
	var weights: PackedFloat32Array = base.duplicate()
	var moved: float = minf(maxf(0.0, discovery) * 10.0 * shift_per_10pct, weights[0])
	weights[0] -= moved
	var split_total: float = 0.0
	for share: float in split:
		split_total += share
	for index: int in split.size():
		weights[index + 1] += moved * split[index] / split_total
	return weights


# ==== 第 14 節：寶箱價格【提案】 ====


## 第 n 個寶箱價格 = a + b × n + c × n²（n 從 0 起算）。balance.json 的 chest_price。
static func chest_price(
	opened: int, price_base: float, price_linear: float, price_quadratic: float
) -> int:
	var n: float = float(opened)
	return roundi(price_base + price_linear * n + price_quadratic * n * n)


# ==== 第 15 節：難度滑桿與戰利品 ====


## 戰利品加成 = 20% × (t₁ + … + t₅)【規格】；每個 t 夾在 0～1。
static func loot_bonus(sliders: PackedFloat32Array) -> float:
	var total: float = 0.0
	for position: float in sliders:
		total += clampf(position, 0.0, 1.0)
	return LOOT_BONUS_PER_SLIDER * total


## 每局裝備掉落上限 = floor(基礎 + 每單位加成 × 戰利品加成)【範圍 4～8 為規格，內插為提案】。
## balance.json 的 loot（drop_cap_base、drop_cap_per_bonus）。
static func equipment_drop_cap(bonus: float, cap_base: float, cap_per_bonus: float) -> int:
	return floori(cap_base + cap_per_bonus * bonus)


# ==== 第 16 節：裝備數值 ====


## Tier n 基礎 = Tier 1 基礎 × (1 + 0.1 × (n − 1))【規格，解讀為線性】。
static func tier_base_value(tier1_value: float, tier: int) -> float:
	return tier1_value * (1.0 + TIER_GROWTH * float(tier - 1))


## 第 16 節【提案】：詞綴數值的階級成長 = Tier 1 數值 × (1 + growth × (n − 1))。
## growth 在 balance.json 的 gear.affix_tier_growth。
static func affix_tier_value(tier1_value: float, tier: int, growth: float) -> float:
	return tier1_value * (1.0 + growth * float(tier - 1))


## 第 16 節【提案】：單件戰備值 = (每階 × 階級 × 品質係數 + 每精煉 × 精煉等級) × 欄位倍率。
## 欄位倍率：會佔用盾牌欄的武器（雙手武器、魔法師的武器）為 gear.blocks_shield_gs_multiplier，其餘 1。
static func item_gear_score(
	tier: int,
	quality_coefficient: float,
	refine: int,
	per_tier: float,
	per_refine: float,
	slot_multiplier: float
) -> float:
	return (
		(per_tier * float(tier) * quality_coefficient + per_refine * float(refine))
		* slot_multiplier
	)


## 第 16.1 節【提案】：魔物卡片「對某種怪的傷害 +n%」的倍率 = 1 + 對牠的種族的加成 + 對牠的階級的加成
## （兩種相加，再和目標易傷相乘）。沒有卡片時正好是 1.0。
static func target_damage_multiplier(family_bonus: float, rank_bonus: float) -> float:
	return 1.0 + family_bonus + rank_bonus


## 第 16.2 節【提案】：裝備賣給行商的碎銀 = round(每點戰備值的碎銀 × 單件戰備值)（含精煉與欄位倍率）。
static func gear_sell_silver(gear_score: float, silver_per_gear_score: float) -> int:
	return roundi(silver_per_gear_score * gear_score)


## 第 16.2 節【提案】：裝備賣給行商的盟約印記 = 品質的每階印記 × 階級。
static func gear_sell_marks(tier: int, marks_per_tier: int) -> int:
	return marks_per_tier * maxi(0, tier)


# ==== 第 17 節：精煉 ====


## 第 17 節【提案】：精煉後的基礎數值 = 基礎 × (1 + 每級加成 × 精煉等級)。
static func refined_base_value(base_value: float, refine: int, bonus_per_level: float) -> float:
	return base_value * (1.0 + bonus_per_level * float(refine))


## 第 17 節：精煉到 target_level 的成功率（+1～+4 = 100%【規格】，+5 起【提案】）。rates 是 balance.json 的
## refine.success_rates，索引 = 目標等級 − 1；超出表的範圍（目標 < 1 或超過上限）回傳 0。
static func refine_success_rate(target_level: int, rates: Array) -> float:
	if target_level < 1 or target_level > rates.size():
		return 0.0
	return clampf(float(rates[target_level - 1]), 0.0, 1.0)


## 第 17 節【提案】：精煉到 target_level 的費用（礦石個數或碎銀），從每級的表取值；超出範圍回傳 0。
static func refine_cost(target_level: int, costs: Array) -> int:
	if target_level < 1 or target_level > costs.size():
		return 0
	return maxi(0, int(costs[target_level - 1]))


# ==== 第 18 節：抽選特權的局外升級【提案】（WP6.1） ====


## 特權已經升了 bought 級（= 目前等級 − 初始等級）時，再升一級的傳頌點數 = base + floor(step × bought)。
## base、step 在 balance.json 的 privileges.<特權>.cost_base／cost_step。
static func privilege_upgrade_cost(bought: int, base: int, step: float) -> int:
	return maxi(0, base + floori(step * float(maxi(0, bought)) + XP_EPSILON))


# ==== 第 22 節：寵物【提案】（WP6.2，docs/design/09-pets.md） ====


## 親密度的階段（0 = 生疏、1 = 熟悉、2 = 親密、3 = 摯愛）：thresholds 是各階段的起點（遞增）。
static func pet_stage(intimacy: int, thresholds: PackedInt32Array) -> int:
	var stage: int = 0
	for index: int in thresholds.size():
		if intimacy >= thresholds[index]:
			stage = index
	return stage


## 加親密度：只升不降，夾在 0～上限。
static func pet_intimacy_after(current: int, gain: int, max_intimacy: int) -> int:
	return clampi(current + maxi(0, gain), 0, max_intimacy)


## 寵物效果的數值 = 這個階段的值 × (進化時 evolved_multiplier)。階段超出清單時用最後一個。
static func pet_effect_value(
	values: PackedFloat32Array, stage: int, evolved: bool, evolved_multiplier: float
) -> float:
	if values.is_empty():
		return 0.0
	var value: float = values[clampi(stage, 0, values.size() - 1)]
	return value * evolved_multiplier if evolved else value


# ==== 第 21 節：Base／Job 經驗與遠征結算【提案】 ====


## Base 或 Job 從 level 升到下一級所需經驗 = round(a + b × L + c × L²)。
## 係數在 balance.json 的 character_level（base_xp、job_xp 的 base、linear、quadratic）。
static func character_xp_to_next(
	level: int, xp_base: float, xp_linear: float, xp_quadratic: float
) -> int:
	var current: float = float(level)
	return roundi(xp_base + xp_linear * current + xp_quadratic * current * current)


## 結算的 Base 經驗 = floor(本局累積經驗 × 比例 × (通關時 1 + 通關加成))。死亡、放棄也照算（S1.1-03）。
static func expedition_base_xp(
	run_xp: float, ratio: float, cleared: bool, clear_bonus: float
) -> int:
	var scale: float = ratio * (1.0 + clear_bonus if cleared else 1.0)
	return floori(maxf(0.0, run_xp) * scale + XP_EPSILON)


## 結算的 Job 經驗 = floor(Base 經驗 × 比例)。
static func expedition_job_xp(base_xp: int, ratio: float) -> int:
	return floori(float(base_xp) * ratio + XP_EPSILON)
