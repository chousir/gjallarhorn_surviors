class_name SkillInstance
extends RefCounted
## 本局持有的一個主動技能（04-architecture.md 第 7 節）：資料、等級、已取得的詞條、冷卻與詠唱狀態。
## 數值一律從 data/skills/<id>.json 讀；詞條（S1.5-04）只改變這裡算出來的有效值，行為腳本不必知道詞條。
##
## 詞條的套用方式【提案】（數值本身在階段 3 的 affixes.json）：
## - damage、range、area、duration、speed：相加後乘上 (1 + 合計)。
## - cooldown：冷卻縮減點數，相加後換成縮減比例（上限 25%、邊際遞減），和角色急速相乘
##   （03-formulas.md 第 4 節；WP3B.1 起）。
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

var id: String = ""
var data: Dictionary = {}
var behavior: SkillBehavior
## 技能等級（每拿到一張強化卡 +1；階段 3 接上卡池）。
var level: int = 1
## 詞條合計。
var affixes: Dictionary[String, float] = {}
## 掛在這個技能上的神祇（WP3.3；沒有時為 null）。
var god: GodModifier = null
## 角色的範圍加成（範圍靈藥、範圍祝福；WP3.2）：由 Battle 設定，和範圍詞條相加。
var area_bonus: float = 0.0
## 永久裝備的貫穿機率加成（和詞條相加）與這個技能的傷害加成（傳說詞綴，和傷害詞條相加；WP5.3）。
## Battle 在學會技能與 refresh_stats 時同步。
var pierce_bonus: float = 0.0
var gear_damage_bonus: float = 0.0
## 天賦給這個技能的詞條（WP5.7，TalentLoadout.skill_affixes；M3）：和強化卡的詞條相加（affix()），
## 但不算張數（卡池的張數上限只看 Battle.affix_stacks）。學會技能與套用天賦時由 Battle 設定。
var talent_affixes: Dictionary = {}
## 金框「破陣」（K1）：這一次施放必定爆擊、範圍再加上 burst_area。SkillCaster 在發動前後設定與清除。
var forced_crit: bool = false
var burst_area: float = 0.0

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


## 取得一張強化詞條。
func add_affix(affix: String, amount: float) -> void:
	affixes[affix] = affixes.get(affix, 0.0) + amount


func affix(affix_id: String) -> float:
	return affixes.get(affix_id, 0.0) + float(talent_affixes.get(affix_id, 0.0))


## 資料 params 裡的數值（有神祇時乘上神祇的倍率、再加上神祇的加值）。
func param(key: String, default_value: float = 0.0) -> float:
	var base: float = float(_params.get(key, default_value))
	if god == null:
		return base
	return base * god.param_scale(key) + god.param_add(key)


func param_value(key: String) -> Variant:
	return _params.get(key)


func scaling() -> String:
	return str(data.get("scaling", CharacterStats.SCALING_ATK))


## 技能倍率 = 基礎倍率 × (1 + 傷害詞條 + 永久裝備的這個技能傷害加成)（× 神祇的倍率）。
func multiplier() -> float:
	var value: float = (
		float(data.get("base_multiplier", 0.0)) * (1.0 + affix(AFFIX_DAMAGE) + gear_damage_bonus)
	)
	return value if god == null else value * god.multiplier_scale()


## 這個技能額外的爆擊率與爆擊傷害（神祇提爾；破陣的這一次必定爆擊）。
func crit_bonus() -> float:
	var bonus: float = 0.0 if god == null else god.crit_bonus()
	return 1.0 if forced_crit else bonus


func crit_damage_bonus() -> float:
	return 0.0 if god == null else god.crit_damage_bonus()


## 實際冷卻（第 4 節）：基礎冷卻 × 100 ÷ (100 + 急速) × (1 − 冷卻縮減點數的縮減比例)。
func cooldown(stats: CharacterStats) -> float:
	return Formulas.actual_cooldown(
		base_cooldown(),
		stats.haste(),
		affix(AFFIX_COOLDOWN),
		stats.cooldown_points_cap,
		stats.cooldown_points_half
	)


func base_cooldown() -> float:
	return float(data.get("base_cooldown", 0.0))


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
	return param("radius") * area_multiplier()


## 範圍倍率 = 1 + 範圍詞條（含天賦）+ 角色的範圍加成 + 破陣的加成（半徑、投射物判定、環繞半徑、
## 火牆長度都用它）。
func area_multiplier() -> float:
	return 1.0 + affix(AFFIX_AREA) + area_bonus + burst_area


func duration() -> float:
	return param("duration") * (1.0 + affix(AFFIX_DURATION))


func speed() -> float:
	return param("speed") * (1.0 + affix(AFFIX_SPEED))


## 貫穿機率（第 12 節：所有來源加總，上限 75%）：詞條 + 永久裝備。
func pierce_chance() -> float:
	return Formulas.pierce_chance(affix(AFFIX_PIERCE) + pierce_bonus)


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
