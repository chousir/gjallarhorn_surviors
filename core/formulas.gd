class_name Formulas
extends RefCounted
## 公式集中處：全部是純函式，逐一對應 docs/design/03-formulas.md 的章節。
## 不依賴場景樹，可在 headless 測試中直接呼叫。

## 03-formulas.md 第 4 節：急速換算冷卻的基準值（公式結構的一部分，屬【規格】，不是平衡參數）。
const HASTE_BASE: float = 100.0


## 03-formulas.md 第 4 節【規格】：冷卻倍率 = 100 ÷ (100 + 急速)。
static func cooldown_multiplier(haste: float) -> float:
	return HASTE_BASE / (HASTE_BASE + haste)
