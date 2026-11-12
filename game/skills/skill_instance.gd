class_name SkillInstance
extends RefCounted
## 本局持有的一個主動技能（04-architecture.md 第 7 節）：資料、等級、已取得的詞條、冷卻與詠唱狀態。
## 數值一律從 data/skills/<id>.json 讀；詞條（S1.5-04）只改變這裡算出來的有效值，行為腳本不必知道詞條。
##
## 詞條的套用方式【提案】（數值本身在階段 3 的 affixes.json）：
## - damage、range、area、duration、speed：相加後乘上 (1 + 合計)。
## - cooldown：每張各自相乘 (1 − 值)（03-formulas.md 第 4 節「相乘」）。
## - count、targets：直接加上（取整數）。
## - pierce：相加，上限 75%（第 12 節；投射物每穿過一隻怪重新擲骰，ProjectileManager）。
## 不依賴場景樹。

const AFFIX_DAMAGE: String = "damage"
const AFFIX_COOLDOWN: String = "cooldown"
const AFFIX_COUNT: String = "count"
const AFFIX_RANGE: String = "range"
const AFFIX_AREA: String = "area"
const AFFIX_DURATION: String = "duration"
const AFFIX_SPEED: String = "speed"
const AFFIX_TARGETS: String = "targets"
const AFFIX_PIERCE: String = "pierce"
## 詠唱門檻的種類（資料的 cast_threshold）：單體 100 DEX、範圍 150 DEX 瞬發（S1.7-05）。
const CAST_THRESHOLD_AREA: String = "area"
## 冷卻倍率的下限，避免詞條疊到 0。
const MIN_COOLDOWN_MULTIPLIER: float = 0.05

var id: String = ""
var data: Dictionary = {}
var behavior: SkillBehavior
## 技能等級（每拿到一張強化卡 +1；階段 3 接上卡池）。
var level: int = 1
## 詞條合計（cooldown 存的是連乘後的倍率）。
var affixes: Dictionary[String, float] = {}

## 冷卻剩餘時間（秒）；0 = 就緒。
var cooldown_remaining: float = 0.0
## 是否正在詠唱，以及詠唱的剩餘與總時間。
var casting: bool = false
var cast_remaining: float = 0.0
var cast_total: float = 0.0
## 詠唱開始時鎖定的目標（S1.4-07）：怪物的唯一識別碼與最後已知位置。
var locked_uid: int = 0
var locked_position: Vector2 = Vector2.ZERO
## 持續性效果（增益、環繞）的剩餘時間；0 = 沒有生效。
var effect_remaining: float = 0.0
## 累計施放次數與二重詠唱觸發次數。
var cast_count: int = 0
var double_cast_count: int = 0

var _params: Dictionary = {}


func _init(skill_data: Dictionary, skill_behavior: SkillBehavior) -> void:
	data = skill_data
	id = str(data.get("id", ""))
	behavior = skill_behavior
	var params: Variant = data.get("params", {})
	_params = params if params is Dictionary else {}
	affixes[AFFIX_COOLDOWN] = 1.0


## 取得一張強化詞條。
func add_affix(affix: String, amount: float) -> void:
	if affix == AFFIX_COOLDOWN:
		affixes[affix] = affixes.get(affix, 1.0) * (1.0 - amount)
	else:
		affixes[affix] = affixes.get(affix, 0.0) + amount


func affix(affix_id: String) -> float:
	return affixes.get(affix_id, 0.0)


## 資料 params 裡的數值。
func param(key: String, default_value: float = 0.0) -> float:
	return float(_params.get(key, default_value))


func param_value(key: String) -> Variant:
	return _params.get(key)


func scaling() -> String:
	return str(data.get("scaling", CharacterStats.SCALING_ATK))


## 技能倍率 = 基礎倍率 × (1 + 傷害詞條)。
func multiplier() -> float:
	return float(data.get("base_multiplier", 0.0)) * (1.0 + affix(AFFIX_DAMAGE))


## 實際冷卻（第 4 節）：基礎冷卻 × 急速倍率 × 冷卻詞條倍率。
func cooldown(stats: CharacterStats) -> float:
	var affix_multiplier: float = maxf(MIN_COOLDOWN_MULTIPLIER, affixes.get(AFFIX_COOLDOWN, 1.0))
	return Formulas.actual_cooldown(
		float(data.get("base_cooldown", 0.0)), stats.haste(), affix_multiplier
	)


## 詠唱時間（第 6 節）。
func cast_time(stats: CharacterStats) -> float:
	var threshold: float = (
		Formulas.CAST_DEX_THRESHOLD_AREA
		if str(data.get("cast_threshold", "")) == CAST_THRESHOLD_AREA
		else Formulas.CAST_DEX_THRESHOLD_SINGLE
	)
	return Formulas.cast_time(
		float(data.get("base_cast", 0.0)),
		stats.attribute(StatIds.DEX),
		threshold,
		stats.cast_speed()
	)


## 觸發距離（射程）。
func reach() -> float:
	return float(data.get("range", 0.0)) * (1.0 + affix(AFFIX_RANGE))


## 數量（投射物、目標、環繞物……）。
func count() -> int:
	return maxi(1, int(param(AFFIX_COUNT, 1.0)) + int(affix(AFFIX_COUNT)))


## 範圍半徑（params.radius × (1 + 範圍詞條)）。
func area() -> float:
	return param("radius") * (1.0 + affix(AFFIX_AREA))


func duration() -> float:
	return param("duration") * (1.0 + affix(AFFIX_DURATION))


func speed() -> float:
	return param("speed") * (1.0 + affix(AFFIX_SPEED))


## 貫穿機率（第 12 節：所有來源加總，上限 75%）。
func pierce_chance() -> float:
	return Formulas.pierce_chance(affix(AFFIX_PIERCE))


## 武器限制（S1.3-08 的精神；資料的 requires_weapon、requires_shield）：不符合時技能留在欄位上但不會施放。
func requirements_met(stats: CharacterStats) -> bool:
	var weapons: Variant = data.get("requires_weapon", [])
	if weapons is Array and not (weapons as Array).is_empty():
		if not (weapons as Array).has(stats.weapon_class):
			return false
	if bool(data.get("requires_shield", false)) and not stats.has_shield:
		return false
	return true


## 命中時附加的異常狀態（資料的 on_hit）。
func on_hit() -> Array:
	var list: Variant = data.get("on_hit", [])
	return list if list is Array else []
