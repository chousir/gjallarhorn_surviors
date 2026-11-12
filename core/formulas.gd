class_name Formulas
extends RefCounted
## 公式集中處：全部是純函式，逐一對應 docs/design/03-formulas.md 的章節。
## 不依賴場景樹，可在 headless 測試中直接呼叫。

## 03-formulas.md 第 4 節：急速換算冷卻的基準值（公式結構的一部分，屬【規格】，不是平衡參數）。
const HASTE_BASE: float = 100.0
## S1.5-01【規格】：本局每升 1 級，總傷害 +3%。
const RUN_LEVEL_DAMAGE_PER_LEVEL: float = 0.03
## S1.5-01【規格】：本局每升 1 級，最大 HP +0.5%。
const RUN_LEVEL_HP_PER_LEVEL: float = 0.005
## S1.5-01、S1.7-14【規格】：本局升級時立即回復最大 HP 的 30%。
const RUN_LEVEL_HEAL_RATIO: float = 0.3


## 03-formulas.md 第 4 節【規格】：冷卻倍率 = 100 ÷ (100 + 急速)。
static func cooldown_multiplier(haste: float) -> float:
	return HASTE_BASE / (HASTE_BASE + haste)


# ---- 本局等級（03-formulas.md 第 3、8、10、11 節；S1.5-01）----


## 03-formulas.md 第 3 節【規格】：本局等級倍率 = 1 + 0.03 × (本局等級 − 1)。
static func run_level_damage_multiplier(level: int) -> float:
	return 1.0 + RUN_LEVEL_DAMAGE_PER_LEVEL * float(level - 1)


## 03-formulas.md 第 8 節【規格】：最大 HP 的本局等級倍率 = 1 + 0.005 × (本局等級 − 1)。
## 每次都由基礎值重算，不是每升一級乘上 1.005（那樣會複利）。
static func run_level_hp_multiplier(level: int) -> float:
	return 1.0 + RUN_LEVEL_HP_PER_LEVEL * float(level - 1)


## 03-formulas.md 第 10 節【規格】：升級回復量 = 最大 HP × 30%（以升級後的最大 HP 計）。
static func run_level_heal(max_hp: float) -> float:
	return max_hp * RUN_LEVEL_HEAL_RATIO


## 03-formulas.md 第 11 節【提案】：升到下一級所需經驗 = a + b × L + c × L²（L = 目前本局等級）。
## 係數在 balance.json 的 run_level（xp_base、xp_linear、xp_quadratic）。
static func run_level_xp_to_next(
	level: int, xp_base: float, xp_linear: float, xp_quadratic: float
) -> float:
	var current: float = float(level)
	return xp_base + xp_linear * current + xp_quadratic * current * current
