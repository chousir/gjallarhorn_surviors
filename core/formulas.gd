class_name Formulas
extends RefCounted
## 公式集中處：全部是純函式，逐一對應 docs/design/03-formulas.md 的章節。
## 不依賴場景樹，可在 headless 測試中直接呼叫。
##
## 數值的放法：
## - 素質換算成角色數值（ATK、急速、爆擊、最大 HP、普攻間隔、詠唱……，第 1～8、10 節）的算式
##   寫在 data/stats/attributes.json，由 FormulaSet 計算，不在本檔。
## - 本檔留下每一下都要算的公式（技能傷害、承傷）與曲線的形狀（冷卻、本局等級、經驗……）；
##   它們的係數放在平衡區段，由呼叫端當參數傳進來。本檔不讀檔、不依賴 GameData。
## 百分比一律用小數表示（0.2 = 20%）。
## 規格值（烤肉 15%／至少 30、貫穿上限 75%、滑桿每項 20%、階級成長 10%、減傷上限 60%）也在資料檔，
## 由資料閘門（test_gate_formulas）鎖住；收益遞減曲線在 Curves，硬上限在 StatCaps。

# ---- 第 13 節：品質 ----
## 五種品質的最大序號（普通 0 … 傳說 4）。
const QUALITY_MAX_INDEX: int = 4

# ---- 第 21 節：結算經驗 ----
## 乘法的浮點誤差（例如 0.35 × 20 = 6.999…）不要讓 floor 少給 1 點。
const XP_EPSILON: float = 1e-6

# ==== 第 3 節：技能傷害【提案】 ====


## 單次傷害 = 基礎攻擊力 × 技能倍率 × (1 + 傷害加成) × 本局等級倍率 × (爆擊時) 爆擊傷害倍率 × (1 + 易傷)。
## run_level_multiplier：本局等級倍率（RunState.damage_multiplier）；
## crit_damage：爆擊傷害倍率（基礎 1.5 加上各來源，平衡區段 combat_stats.crit_damage_base）。
static func skill_damage(
	base_power: float,
	multiplier: float,
	damage_bonus: float,
	run_level_multiplier: float,
	is_crit: bool,
	crit_damage: float,
	vulnerability: float
) -> float:
	var amount: float = base_power * multiplier * (1.0 + damage_bonus) * run_level_multiplier
	if is_crit:
		amount *= crit_damage
	return amount * (1.0 + vulnerability)


## 第 3.2 節（M-51.2）：技能的基礎傷害 = 基礎攻擊力 × 技能倍率 + Σ(係數 × 數值) × 技能的加成倍率。
## 護甲、盾 DEF 這類換算項（盾擊、霸體反震、堅城的普攻）和攻擊力那一項吃同一份技能加成（品質、詞條、
## 鑽研），之後再一起乘傷害加成、本局等級與爆擊（skill_damage 的 multiplier 傳 1）。
## coefficients、values 同索引；skill_scale = 技能倍率 ÷ 基礎倍率（SkillInstance.skill_scale）。
static func power_with_terms(
	base_power: float,
	multiplier: float,
	coefficients: PackedFloat32Array,
	values: PackedFloat32Array,
	skill_scale: float
) -> float:
	var terms: float = 0.0
	for k: int in mini(coefficients.size(), values.size()):
		terms += coefficients[k] * values[k]
	return base_power * multiplier + terms * skill_scale


## 第 3 節【規格】：本局等級倍率 = 1 + 每級加成 × (本局等級 − 1)。
## 每級加成 0.03 在平衡區段 run_level.damage_per_level。
static func run_level_damage_multiplier(level: int, per_level: float) -> float:
	return 1.0 + per_level * float(level - 1)


# ==== 第 4 節：急速與冷卻【規格】 ====


## 冷卻倍率 = 基準 ÷ (基準 + 急速)。基準 100 在平衡區段 curves.cooldown.base。
static func cooldown_multiplier(haste: float, haste_base: float) -> float:
	return haste_base / (haste_base + haste)


## 冷卻縮減點數的縮減比例（D-14）= 上限 × 點數 ÷ (點數 + 半值點數)：邊際遞減、永遠小於上限。
## 上限【使用者】0.25、半值點數【提案】20，在平衡區段 curves.cooldown 的 separate_cap、separate_half。
static func cooldown_reduction_ratio(points: float, cap: float, half_points: float) -> float:
	if points <= 0.0 or cap <= 0.0:
		return 0.0
	return cap * points / (points + maxf(0.0, half_points))


## 實際冷卻 = 基礎冷卻 × 100 ÷ (100 + 急速) × (1 − 縮減比例)。急速不受縮減上限限制，兩者相乘。
static func actual_cooldown(
	base_cooldown: float,
	haste: float,
	haste_base: float,
	cooldown_points: float,
	cap: float,
	half_points: float
) -> float:
	return (
		base_cooldown
		* cooldown_multiplier(haste, haste_base)
		* (1.0 - cooldown_reduction_ratio(cooldown_points, cap, half_points))
	)


## 冷卻卡併入急速（curves.cooldown.card_points = haste_pool；SX-25，D-14 作廢）：
## 實際冷卻 = 基礎冷卻 × 曲線(急速 + 這個技能的冷卻點數)。curve 是 curves.cooldown（inverse：
## 1 / (1 + x / 100)），所以急速 100 → 50%、300 → 25%，沒有獨立的 25% 上限。
static func pooled_cooldown(
	base_cooldown: float, haste: float, cooldown_points: float, curve: Dictionary
) -> float:
	return base_cooldown * Curves.apply(curve, haste + cooldown_points)


## 最大 HP 的本局等級倍率 = 1 + 每級加成 × (本局等級 − 1)【規格】；每級加成 0.005 在平衡區段
## run_level.hp_per_level。每次都由基礎值重算，不是每升一級乘上 1.005（那樣會複利）。
## 最大 HP 本身（第 8 節）是 data/stats/attributes.json 的算式 max_hp。
static func run_level_hp_multiplier(level: int, per_level: float) -> float:
	return 1.0 + per_level * float(level - 1)


# ==== 第 9 節：承傷【規格】 ====


## 裝備 DEF% = 總 DEF ÷ (總 DEF + 常數)【提案：常數 100，平衡區段 curves.def.constant】。
## 角色身上的 DEF% 由 CharacterStats 依 curves.def 走 Curves（同一條 ratio 曲線）。
static func def_percent(total_def: float, constant: float) -> float:
	if total_def <= 0.0:
		return 0.0
	return total_def / (total_def + constant)


## 未迴避時的最終傷害 = max(最低, 取整((怪物傷害 × (1 − 種族抗性) × (1 − 屬性抗性) − 固定護甲)
## × (1 − 百分比減傷) × (1 − 裝備 DEF%)))，百分比減傷以 reduction_cap 為上限。上限 0.6、最低 1、
## 取整方式在平衡區段 caps（damage_reduction、min_damage_taken、damage_rounding：none 不取整、
## round 四捨五入，0.5 進位）。兩種抗性由呼叫端夾過各自的上限，這裡再夾在 0～1。
## 迴避在呼叫端先判定（成功就是 Miss、傷害 0）。
static func damage_taken(
	raw_damage: float,
	armor: float,
	reduction: float,
	def_pct: float,
	reduction_cap: float,
	minimum: float,
	rounding: String = StatCaps.ROUNDING_NONE,
	race_resist: float = 0.0,
	element_resist: float = 0.0
) -> float:
	var capped: float = clampf(reduction, 0.0, reduction_cap)
	var resisted: float = (
		raw_damage
		* (1.0 - clampf(race_resist, 0.0, 1.0))
		* (1.0 - clampf(element_resist, 0.0, 1.0))
	)
	var value: float = (resisted - armor) * (1.0 - capped) * (1.0 - clampf(def_pct, 0.0, 1.0))
	if rounding == StatCaps.ROUNDING_ROUND:
		value = floorf(value + 0.5)
	return maxf(minimum, value)


## 計入迴避的平均承傷 = 每下傷害 × (1 − 迴避)（工作台與角色面板用；迴避夾在 0～1）。
static func average_damage_taken(hit_damage: float, evasion: float) -> float:
	return hit_damage * (1.0 - clampf(evasion, 0.0, 1.0))


## 地圖危險的傷害（第 9.3 節）：最大 HP × 比例（0～1）。不擲迴避、不扣護甲、不乘減傷與 DEF%。
static func max_hp_percent_damage(max_hp: float, ratio: float) -> float:
	return maxf(0.0, max_hp) * clampf(ratio, 0.0, 1.0)


# ==== 第 10 節：生命回復【規格】 ====
# 自然回復與治療量倍率是 data/stats/attributes.json 的算式 regen、heal_multiplier。


## 烤肉回復量 = max(最低, 最大 HP × 比例) × 治療量倍率（CharacterStats.heal_multiplier）。
## 比例 15%、最低 30【規格 S1.7-12】在平衡區段 meat 的 heal_ratio、heal_min（MeatSupply 讀）。
static func meat_heal(
	max_hp_value: float, heal_multiplier: float, ratio: float, minimum: float
) -> float:
	return maxf(minimum, max_hp_value * ratio) * heal_multiplier


## 升級回復量 = 最大 HP × 比例（以升級後的最大 HP 計；比例 0.3 在平衡區段 run_level.heal_ratio）。
static func run_level_heal(max_hp_value: float, ratio: float) -> float:
	return max_hp_value * ratio


# ==== 第 11 節：本局經驗曲線【提案】 ====


## 升到下一級所需經驗 = a + b × L + c × L²（L = 目前本局等級）。
## 係數在平衡區段 run_level（xp_base、xp_linear、xp_quadratic）。
static func run_level_xp_to_next(
	level: int, xp_base: float, xp_linear: float, xp_quadratic: float
) -> float:
	var current: float = float(level)
	return xp_base + xp_linear * current + xp_quadratic * current * current


# ==== 第 12 節：貫穿【規格】 ====


## 每穿過一個敵人的貫穿機率 = min(上限, 所有來源加總)。上限 75%【規格 S1.5-07】在平衡區段
## caps.pierce_chance（StatCaps.PIERCE_CHANCE）。
static func pierce_chance(total: float, cap: float) -> float:
	return clampf(total, 0.0, cap)


# ==== 第 13 節：品質 ====


## 區間型數值依品質線性取值：最小值 + (最大值 − 最小值) × (品質序號 ÷ 4)。
static func quality_value(minimum: float, maximum: float, quality_index: int) -> float:
	var index: int = clampi(quality_index, 0, QUALITY_MAX_INDEX)
	return minimum + (maximum - minimum) * float(index) / float(QUALITY_MAX_INDEX)


## 第 13 節【提案】：品質機率（權重，五種品質依序為普通、優良、稀有、史詩、傳說）。
## 發現率每 10% 從「普通」移走 shift 個百分點，依 split（2：1.5：1：0.5）分給較高的四種品質；
## 普通降到 0 之後，再高的發現率不再有效果。base、shift、split 在平衡區段 quality。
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


## 第 13 節（SX-27）：指數發現率模型。e = d / (1 + d)，第 i 級權重 = 基礎 × (1 + e)^i，
## 再正規化回基礎權重的總和（單位維持百分點）。d 夾到 ≥ 0。
static func quality_weights_exponential(
	discovery: float, base: PackedFloat32Array
) -> PackedFloat32Array:
	var d: float = maxf(0.0, discovery) if not is_nan(discovery) else 0.0
	var growth: float = 1.0 + d / (1.0 + d)
	var weights: PackedFloat32Array = base.duplicate()
	var base_total: float = 0.0
	var total: float = 0.0
	for index: int in weights.size():
		base_total += base[index]
		weights[index] = base[index] * pow(growth, float(index))
		total += weights[index]
	if total <= 0.0:
		return weights
	for index: int in weights.size():
		weights[index] *= base_total / total
	return weights


# ==== 第 14 節：寶箱價格【提案】 ====


## 第 n 個寶箱價格 = a + b × n + c × n²（n 從 0 起算）。平衡區段 chest_price。
static func chest_price(
	opened: int, price_base: float, price_linear: float, price_quadratic: float
) -> int:
	var n: float = float(opened)
	return roundi(price_base + price_linear * n + price_quadratic * n * n)


# ==== 第 15 節：難度滑桿與戰利品 ====


## 戰利品加成 = 每項 × (t₁ + … + t₅)；每個 t 夾在 0～1。每項 20%【規格 S1.8-03】在平衡區段
## difficulty.loot_bonus_per_slider。
static func loot_bonus(sliders: PackedFloat32Array, per_slider: float) -> float:
	var total: float = 0.0
	for position: float in sliders:
		total += clampf(position, 0.0, 1.0)
	return per_slider * total


## 卡片掉落機率 = 階級機率 × (1 + 戰利品加成) × (1 + min(發現率, 上限))。發現率是角色的（不含戰利品
## 加成），負值當 0；上限 0 = 不設上限（同 caps 的慣例）。
static func card_drop_chance(
	base: float, loot_bonus_value: float, discovery: float, discovery_cap: float
) -> float:
	var counted: float = maxf(0.0, discovery)
	if discovery_cap > 0.0:
		counted = minf(counted, discovery_cap)
	return maxf(0.0, base) * (1.0 + maxf(0.0, loot_bonus_value)) * (1.0 + counted)


# ==== 第 16 節：裝備數值 ====


## 第 2 節：ATK（或 MATK）的百分比加成乘在素質算式的結果上 = 算式結果 × (1 + 百分比)（SX-39 的 ATK%、MATK%）。
static func attack_with_pct(formula_value: float, pct: float) -> float:
	return formula_value * (1.0 + pct)


## 第 9.1 節（M-37）：持續傷害的跳傷間隔 = max(下限, 基礎 ÷ (1 + 係數 × 急速 ÷ 100))。
static func dot_tick_interval(
	base: float, haste: float, haste_factor: float, minimum: float
) -> float:
	return maxf(minimum, base / maxf(0.01, 1.0 + haste_factor * haste / 100.0))


## 第 9.1 節（M-37）：疊層的跳傷倍率 = 1 + 每層加成 × (層數 − 1)。
static func dot_stack_multiplier(stacks: int, per_stack: float) -> float:
	return 1.0 + per_stack * float(maxi(0, stacks - 1))


## 第 3.1 節（M-51.1）：這一下實際的爆擊率 = min(1, 總爆擊率)；總爆擊率 = 面板（不封頂）＋技能的
## 爆擊加成＋（必爆時）1.0。
static func effective_crit_rate(raw_crit: float) -> float:
	return clampf(raw_crit, 0.0, 1.0)


## 第 3.1 節（M-51.1）：溢位爆傷。爆擊傷害倍率 = 原本的倍率 + max(0, 總爆擊率 − 1) × ratio（ratio 1.5）。
static func crit_damage_with_overflow(crit_damage: float, raw_crit: float, ratio: float) -> float:
	return crit_damage + maxf(0.0, raw_crit - 1.0) * ratio


## Tier n 基礎 = Tier 1 基礎 × (1 + 成長 × (n − 1))【規格，解讀為線性】。成長 0.1【規格 S1.9-02】在平衡區段
## gear.base_tier_growth（詞綴的成長是另一個係數 gear.affix_tier_growth）。
static func tier_base_value(tier1_value: float, tier: int, growth: float) -> float:
	return tier1_value * (1.0 + growth * float(tier - 1))


## 第 16 節【提案】：詞綴數值的階級成長 = Tier 1 數值 × (1 + growth × (n − 1))。
## growth 在平衡區段 gear.affix_tier_growth。
static func affix_tier_value(tier1_value: float, tier: int, growth: float) -> float:
	return tier1_value * (1.0 + growth * float(tier - 1))


## 第 16 節（SX-48，M-31）：單件戰備值（不含插卡）= (每階 × 階級 + 每精煉 × 精煉等級) × 品質係數 × 欄位倍率。
## 欄位倍率：會佔用盾牌欄的武器（雙手劍）為 gear.blocks_shield_gs_multiplier，其餘 1。插卡另外加（GearItem）。
static func item_gear_score(
	tier: int,
	quality_coefficient: float,
	refine: int,
	per_tier: float,
	per_refine: float,
	slot_multiplier: float
) -> float:
	return (
		(per_tier * float(tier) + per_refine * float(refine))
		* quality_coefficient
		* slot_multiplier
	)


## 第 16.1 節【提案】：魔物卡片「對某種怪的傷害 +n%」的倍率 = 1 + 對牠的種族的加成 + 對牠的階級的加成
## （兩種相加，再和目標易傷相乘）。沒有卡片時正好是 1.0。
static func target_damage_multiplier(race_bonus: float, rank_bonus: float) -> float:
	return 1.0 + race_bonus + rank_bonus


## 第 26 節【使用者 ±50%，細節提案】：屬性相剋與「對某種怪」的倍率
## = 相剋倍率 × (1 + 對種族 + 對階級 + 對屬性)。相剋倍率查 element_chart（攻擊方 → 防守方）；
## 三種「對某種怪」的加成相加。沒有相剋（×1）又沒有加成時正好是 1.0。
static func element_damage_multiplier(
	chart: float, race_bonus: float, rank_bonus: float, element_bonus: float
) -> float:
	return chart * (target_damage_multiplier(race_bonus, rank_bonus) + element_bonus)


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


## 第 17 節：精煉到 target_level 的成功率（+1～+4 = 100%【規格】，+5 起【提案】）。rates 是 平衡區段 的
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


# ==== 第 18 節：抽選特權的局外升級【提案】 ====


## 特權已經升了 bought 級（= 目前等級 − 初始等級）時，再升一級的傳頌點數 = base + floor(step × bought)。
## base、step 在平衡區段 privileges.<特權>.cost_base／cost_step。
static func privilege_upgrade_cost(bought: int, base: int, step: float) -> int:
	return maxi(0, base + floori(step * float(maxi(0, bought)) + XP_EPSILON))


# ==== 第 22 節：寵物【提案】（docs/design/09-pets.md） ====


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
## 係數在平衡區段 character_level（base_xp、job_xp 的 base、linear、quadratic）。
static func character_xp_to_next(
	level: int, xp_base: float, xp_linear: float, xp_quadratic: float
) -> int:
	var current: float = float(level)
	return roundi(xp_base + xp_linear * current + xp_quadratic * current * current)


## 結算的 Base 經驗 = floor(本局累積經驗 × 比例 × (通關時 1 + 通關加成) × 地圖的結算倍率)。
## 死亡、放棄也照算（S1.1-03）。地圖的結算倍率是 M-36 的 settlement_xp_multiplier（局內經驗不變）。
static func expedition_base_xp(
	run_xp: float, ratio: float, cleared: bool, clear_bonus: float, map_multiplier: float = 1.0
) -> int:
	var scale: float = ratio * (1.0 + clear_bonus if cleared else 1.0) * maxf(0.0, map_multiplier)
	return floori(maxf(0.0, run_xp) * scale + XP_EPSILON)


## 結算的 Job 經驗 = floor(Base 經驗 × 比例)。
static func expedition_job_xp(base_xp: int, ratio: float) -> int:
	return floori(float(base_xp) * ratio + XP_EPSILON)
