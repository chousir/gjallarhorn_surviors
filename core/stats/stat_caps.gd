class_name StatCaps
extends RefCounted
## 硬上限表（平衡區段 caps，data/stats/curves.json；03-formulas.md「收益遞減曲線與上限」）。
## 數字的上限：值 0（或缺少）表示不設上限。min_damage_taken 是下限、damage_rounding 是文字，
## 各自由讀取的人用 limit()／text() 拿值，不走 clamp_value。不依賴場景樹。

const SECTION: String = "caps"
const DAMAGE_REDUCTION: String = "damage_reduction"
const MIN_DAMAGE_TAKEN: String = "min_damage_taken"
const DAMAGE_ROUNDING: String = "damage_rounding"
const EVASION: String = "evasion"
const CRIT_RATE: String = "crit_rate"
const DOUBLE_CAST_RATE: String = "double_cast_rate"
const PIERCE_CHANCE: String = "pierce_chance"
const LIFESTEAL_PER_SECOND: String = "lifesteal_per_second"
## 每一發最多穿過幾隻（必定穿透 + 機率貫穿合計；S1.5-07）。
const PIERCE_TARGETS: String = "pierce_targets"
## 卡片掉落時角色的發現率最多算到多少（03-formulas.md 第 15 節）。
const CARD_DISCOVERY: String = "card_discovery"
## 種族抗性、屬性抗性的上限（各自算，和百分比減傷的上限分開；03-formulas.md 第 9 節）。
const RESIST_RACE: String = "resist_race"
const RESIST_ELEMENT: String = "resist_element"
## damage_rounding 的值：none 不取整、round 四捨五入（0.5 進位）。
const ROUNDING_NONE: String = "none"
const ROUNDING_ROUND: String = "round"

var _values: Dictionary = {}


## caps：平衡區段 caps 的內容。
func _init(caps: Dictionary = {}) -> void:
	_values = caps


## 從平衡區段的全部內容建立（balance 是 GameData.balance）。
static func from_balance(balance: Dictionary) -> StatCaps:
	var section: Variant = balance.get(SECTION, {})
	return StatCaps.new(section if section is Dictionary else {})


## 上限的數值；缺少或不是數字時是 0（不設上限）。
func limit(id: String) -> float:
	var value: Variant = _values.get(id, 0.0)
	return float(value) if value is float or value is int else 0.0


## 上限是 0（不設上限）時用 fallback，否則用上限。給「一定要有個上界」的公式用（例如百分比減傷）。
func limit_or(id: String, fallback: float) -> float:
	var value: float = limit(id)
	return value if value > 0.0 else fallback


## 只夾上界：x 超過上限就回傳上限；上限 0 表示不設上限。不夾下界（原本的算式也沒有）。
func clamp_value(id: String, x: float) -> float:
	var cap: float = limit(id)
	return minf(x, cap) if cap > 0.0 else x


func text(id: String, fallback: String = "") -> String:
	return str(_values.get(id, fallback))
