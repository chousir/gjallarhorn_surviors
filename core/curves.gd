class_name Curves
extends RefCounted
## 收益遞減曲線（03-formulas.md「收益遞減曲線與上限」、平衡區段 curves，data/stats/curves.json）。
## 全部是純函式；曲線定義是資料檔的一個物件：{"type": 種類, 參數…}。不依賴場景樹。
##
## 種類（x 是加成或點數，百分比用小數）：
## - linear：y = x（不遞減）。
## - soft_cap：x ≤ T 時 y = x；x > T 時 y = T + (C − T)(x − T) / ((C − T) + (x − T))。
##   門檻 T（threshold）處斜率連續（= 1），往上趨近上限 C（cap）。C ≤ T 時 y = min(x, C)。
## - hyperbolic：y = x / (1 + x / C)，趨近上限 C（cap）；C ≤ 0 表示不設上限（y = x）。
## - ratio：y = x / (x + K)（constant K），用於 DEF%。
## - inverse：剩餘比例 y = 1 / (1 + x / B)（base B），用於冷卻。
## - saturating：y = C × x / (x + H)（cap C、half H），舊的冷卻縮減點數。
## - halving：y = max(F, B^max(0, x))（base B、floor F）。
## - grace_linear：x ≤ G 時 y = 1；之後 y = max(F, 1 − S × (x − G))（grace G、step S、floor F），
##   經驗等級差（x = Base 等級 − 怪物等級；M-36）。S 小於 0 當成 0。
##
## 防呆：輸入 NaN 回傳 0；±∞ 先夾到 ±MAX_INPUT（不溢位）。負值：linear 照算；soft_cap、hyperbolic
## 不壓縮（照原值，緩速等負加成另外相乘）；ratio、saturating 回傳 0；inverse 的 x 夾到 0（負急速不
## 讓冷卻變長，避免 x ≤ −B 時發散）；halving 依定義 max(0, x)。
## 定義裡的其他鍵（例如 enabled、source、card_points）由呼叫端讀，這裡不管。

const TYPE_LINEAR: String = "linear"
const TYPE_SOFT_CAP: String = "soft_cap"
const TYPE_HYPERBOLIC: String = "hyperbolic"
const TYPE_RATIO: String = "ratio"
const TYPE_INVERSE: String = "inverse"
const TYPE_SATURATING: String = "saturating"
const TYPE_HALVING: String = "halving"
const TYPE_GRACE_LINEAR: String = "grace_linear"
const TYPES: PackedStringArray = [
	TYPE_LINEAR,
	TYPE_SOFT_CAP,
	TYPE_HYPERBOLIC,
	TYPE_RATIO,
	TYPE_INVERSE,
	TYPE_SATURATING,
	TYPE_HALVING,
	TYPE_GRACE_LINEAR,
]
## 輸入的絕對值上限：極大值先夾到這裡再算，避免 ∞ / ∞。
const MAX_INPUT: float = 1.0e12


## 依定義套用曲線。不認得的種類回報錯誤並照原值回傳。
static func apply(definition: Dictionary, x: float) -> float:
	if is_nan(x):
		return 0.0
	var value: float = clampf(x, -MAX_INPUT, MAX_INPUT)
	var type: String = str(definition.get("type", TYPE_LINEAR))
	match type:
		TYPE_LINEAR:
			return value
		TYPE_SOFT_CAP:
			return soft_cap(value, _param(definition, "threshold"), _param(definition, "cap"))
		TYPE_HYPERBOLIC:
			return hyperbolic(value, _param(definition, "cap"))
		TYPE_RATIO:
			return ratio(value, _param(definition, "constant"))
		TYPE_INVERSE:
			return inverse(value, _param(definition, "base"))
		TYPE_SATURATING:
			return saturating(value, _param(definition, "cap"), _param(definition, "half"))
		TYPE_HALVING:
			return halving(value, _param(definition, "base"), _param(definition, "floor"))
		TYPE_GRACE_LINEAR:
			return grace_linear(
				value,
				_param(definition, "grace"),
				_param(definition, "step"),
				_param(definition, "floor")
			)
	push_error("[Curves] 不認得的曲線種類：%s" % type)
	return value


static func soft_cap(x: float, threshold: float, cap: float) -> float:
	if x <= threshold:
		return x
	if cap <= threshold:
		return minf(x, cap)
	var room: float = cap - threshold
	var over: float = x - threshold
	return threshold + room * over / (room + over)


static func hyperbolic(x: float, cap: float) -> float:
	if x <= 0.0 or cap <= 0.0:
		return x
	return x / (1.0 + x / cap)


static func ratio(x: float, constant: float) -> float:
	if x <= 0.0:
		return 0.0
	if constant <= 0.0:
		return 1.0
	return x / (x + constant)


static func inverse(x: float, base: float) -> float:
	if base <= 0.0:
		return 1.0
	return 1.0 / (1.0 + maxf(0.0, x) / base)


static func saturating(x: float, cap: float, half: float) -> float:
	if x <= 0.0 or cap <= 0.0:
		return 0.0
	return cap * x / (x + maxf(0.0, half))


static func halving(x: float, base: float, floor_value: float) -> float:
	return maxf(floor_value, pow(clampf(base, 0.0, 1.0), maxf(0.0, x)))


static func grace_linear(x: float, grace: float, step: float, floor_value: float) -> float:
	if x <= grace:
		return 1.0
	return maxf(floor_value, 1.0 - maxf(0.0, step) * (x - grace))


static func _param(definition: Dictionary, key: String) -> float:
	return float(definition.get(key, 0.0))
