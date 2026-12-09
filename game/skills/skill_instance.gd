class_name SkillInstance
extends RefCounted
## 本局持有的一個主動技能（04-architecture.md 第 7 節）：資料、等級、已取得的詞條、冷卻與詠唱狀態。
## 數值一律從 data/skills/<職業>/<id>.json 讀；詞條（S1.5-04）只改變這裡算出來的有效值，行為腳本不必知道詞條。
##
## 詞條的套用方式【提案】（數值本身在 data/draft/level_up.json 的 affixes）：
## - damage、duration、speed：相加後乘上 (1 + 合計)。
## - range：射程 = 基礎 × (1 + curves.attack_range(合計))；area：範圍詞條和角色的範圍加成、破陣
##   加總後過一次 curves.area（ScaleCurves）。
## - cooldown：冷卻點數。curves.cooldown.card_points = haste_pool 時加進這個技能的急速
##   （冷卻 = 基礎 × 1 / (1 + (急速 + 點數) / 100)）；separate 時換成獨立的縮減比例（上限 25%、
##   邊際遞減），和角色急速相乘（03-formulas.md 第 4 節）。
## - 詞條的來源曲線（curves.by_source 的 card、talent）：卡片與天賦各自加總、先過自己的曲線再相加。
## - 數量（projectiles 投射物、targets 目標、pulses 脈衝；COUNT_AFFIXES）：直接加上（取整數）。
##   投射物技能（behavior = projectile）的 targets 不加數量，是每發的必定穿透（SX-29，
##   ProjectileBehavior.sure_pierces）。
## - pierce：相加，上限 75%（第 12 節；投射物每穿過一隻怪重新擲骰，ProjectileManager）。
## 不依賴場景樹。

const AFFIX_DAMAGE: String = "damage"
const AFFIX_COOLDOWN: String = "cooldown"
const AFFIX_RANGE: String = "range"
const AFFIX_AREA: String = "area"
const AFFIX_DURATION: String = "duration"
const AFFIX_SPEED: String = "speed"
const AFFIX_PROJECTILES: String = "projectiles"
const AFFIX_TARGETS: String = "targets"
const AFFIX_PULSES: String = "pulses"
## 整數的數量詞條（卡面與 tooltip 顯示整數）。
const COUNT_AFFIXES: PackedStringArray = [AFFIX_PROJECTILES, AFFIX_TARGETS, AFFIX_PULSES]
## targets 是必定穿透（不加數量）的行為。
const BEHAVIOR_PROJECTILE: String = "projectile"
## 技能參數裡的基礎數量（params.count）。
const PARAM_COUNT: String = "count"
const AFFIX_PIERCE: String = "pierce"
## 品質加成加在哪裡（資料的 quality_stat，SX-17）：技能倍率、持續時間（含命中時的異常狀態時間）、增益的數值。
const QUALITY_DAMAGE: String = "damage"
const QUALITY_DURATION: String = "duration"
const QUALITY_STRENGTH: String = "strength"
const QUALITY_STATS: Array[String] = [QUALITY_DAMAGE, QUALITY_DURATION, QUALITY_STRENGTH]
## 詠唱門檻的種類（資料的 cast_threshold）：單體 100 DEX、範圍 150 DEX 瞬發（S1.7-05）。
const CAST_THRESHOLD_AREA: String = "area"

var id: String = ""
var data: Dictionary = {}
## 技能的屬性索引（ElementIds；傷害管線用）。
var element: int = ElementIds.NEUTRAL
var behavior: SkillBehavior
## 技能等級（每拿到一張強化卡 +1）。
var level: int = 1
## 詞條合計。
var affixes: Dictionary[String, float] = {}
## 掛在這個技能上的神祇（沒有時為 null）。
var god: GodModifier = null
## 角色的範圍加成（範圍靈藥、範圍祝福）：由 Battle 設定，和範圍詞條相加。
var area_bonus: float = 0.0
## 永久裝備的貫穿機率加成（和詞條相加）與這個技能的傷害加成（傳說詞綴，和傷害詞條相加）。
## Battle 在學會技能與 refresh_stats 時同步。
var pierce_bonus: float = 0.0
var gear_damage_bonus: float = 0.0
## 貫穿機率的上限（平衡區段 caps.pierce_chance；Battle 同步）。1 = 沒有上限。
var pierce_cap: float = 1.0
## 範圍與射程的曲線、詞條的來源曲線（CharacterStats.scales；Battle 同步）。預設全部 linear。
## 冷卻不讀這裡：cooldown(stats) 讀 stats.scales（預覽用的實例沒有經過 Battle 同步）。
var scales: ScaleCurves = ScaleCurves.new()
## 天賦給這個技能的詞條（TalentLoadout.skill_affixes；M3）：和強化卡的詞條相加（affix()），
## 但不算張數（卡池的張數上限只看 Battle.affix_stacks）。學會技能與套用天賦時由 Battle 設定。
var talent_affixes: Dictionary = {}
## 新技能卡的品質（SX-17；起手技能沒有經過卡片，是 DraftCard.NO_QUALITY）與學到時的加成，
## 加在資料 quality_stat 指定的地方（SkillQuality）。由 Battle.apply_card 設定。
var quality: int = DraftCard.NO_QUALITY
var quality_bonus: float = 0.0
## 強化卡的品質另外給的技能傷害合計（詞條的 quality_damage；目前是數量卡），和傷害詞條相加。
var affix_quality_damage: float = 0.0
## 金框「破陣」（K1）：這一次施放必定爆擊、範圍再加上 burst_area。SkillCaster 在發動前後設定與清除。
var forced_crit: bool = false
var burst_area: float = 0.0
## 技能的加成倍率 = (1 + 傷害詞條 + 品質加成 + 數量卡的品質傷害 + 永久裝備的這個技能傷害加成)
## （× 神祇的倍率）。攻擊力那一項與換算項（PowerTerms）都乘它。
var skill_scale: float:
	get = _get_skill_scale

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
	element = ElementIds.of_skill(data)
	behavior = skill_behavior
	var params: Variant = data.get("params", {})
	_params = params if params is Dictionary else {}


## 取得一張強化詞條。
func add_affix(affix: String, amount: float) -> void:
	affixes[affix] = affixes.get(affix, 0.0) + amount


## 詞條合計 = 強化卡 + 天賦（各自先過 curves.by_source 的 card、talent 曲線；預設照原值）。
func affix(affix_id: String) -> float:
	return (
		scales.source_affix(ScaleCurves.SOURCE_CARD, affix_id, affixes.get(affix_id, 0.0))
		+ scales.source_affix(
			ScaleCurves.SOURCE_TALENT, affix_id, float(talent_affixes.get(affix_id, 0.0))
		)
	)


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


## 技能倍率 = 基礎倍率 × skill_scale。
func multiplier() -> float:
	return float(data.get("base_multiplier", 0.0)) * skill_scale


## 這個技能額外的爆擊率與爆擊傷害（神祇提爾；破陣的這一次必定爆擊：再加 1.0，溢位的部分換成爆傷）。
func crit_bonus() -> float:
	var bonus: float = 0.0 if god == null else god.crit_bonus()
	return bonus + 1.0 if forced_crit else bonus


func crit_damage_bonus() -> float:
	return 0.0 if god == null else god.crit_damage_bonus()


## 實際冷卻（第 4 節）。冷卻點數併入急速（stats.scales.pools_cooldown_points）時：
## 基礎冷卻 × 1 / (1 + (急速 + 冷卻點數) / 100)；否則基礎冷卻 × 100 ÷ (100 + 急速) × (1 − 縮減比例)。
func cooldown(stats: CharacterStats) -> float:
	if stats.scales.pools_cooldown_points:
		return Formulas.pooled_cooldown(
			base_cooldown(), stats.haste(), affix(AFFIX_COOLDOWN), stats.scales.cooldown_curve
		)
	return Formulas.actual_cooldown(
		base_cooldown(),
		stats.haste(),
		stats.haste_base,
		affix(AFFIX_COOLDOWN),
		stats.cooldown_points_cap,
		stats.cooldown_points_half
	)


func base_cooldown() -> float:
	return float(data.get("base_cooldown", 0.0))


## 詠唱時間（第 6 節）。
func cast_time(stats: CharacterStats) -> float:
	var area: bool = str(data.get("cast_threshold", "")) == CAST_THRESHOLD_AREA
	return stats.cast_time(float(data.get("base_cast", 0.0)), area)


## 觸發距離（射程）= 基礎 × (1 + curves.attack_range(射程詞條))。
func reach() -> float:
	return float(data.get("range", 0.0)) * (1.0 + scales.attack_range(affix(AFFIX_RANGE)))


## 數量（投射物、目標、環繞物……）= 參數 count + 數量詞條的合計（投射物、目標、脈衝；強化卡與天賦）。
## 投射物技能的目標詞條不算在這裡（每發的必定穿透）。
func count() -> int:
	var bonus: float = 0.0
	var pierces: bool = str(data.get("behavior", "")) == BEHAVIOR_PROJECTILE
	for affix_id: String in COUNT_AFFIXES:
		if not (pierces and affix_id == AFFIX_TARGETS):
			bonus += affix(affix_id)
	return maxi(1, int(param(PARAM_COUNT, 1.0)) + int(bonus))


## 範圍半徑（params.radius × (1 + 範圍詞條)）。
func area() -> float:
	return param("radius") * area_multiplier()


## 範圍倍率 = 1 + curves.area(範圍詞條（含天賦）+ 角色的範圍加成 + 破陣的加成)：所有來源先加總、
## 只過一次曲線（半徑、投射物判定、環繞半徑、火牆長度都用它）。
func area_multiplier() -> float:
	return 1.0 + scales.area(affix(AFFIX_AREA) + area_bonus + burst_area)


func duration() -> float:
	return (
		param("duration")
		* (1.0 + affix(AFFIX_DURATION) + SkillQuality.bonus_for(self, QUALITY_DURATION))
	)


func speed() -> float:
	return param("speed") * (1.0 + affix(AFFIX_SPEED))


## 貫穿機率（第 12 節：所有來源加總，上限 75%）：詞條 + 永久裝備。
func pierce_chance() -> float:
	return Formulas.pierce_chance(affix(AFFIX_PIERCE) + pierce_bonus, pierce_cap)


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


func _get_skill_scale() -> float:
	var bonus: float = (
		affix(AFFIX_DAMAGE)
		+ SkillQuality.bonus_for(self, QUALITY_DAMAGE)
		+ affix_quality_damage
		+ gear_damage_bonus
	)
	return 1.0 + bonus if god == null else (1.0 + bonus) * god.multiplier_scale()
