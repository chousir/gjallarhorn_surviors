class_name CharacterStats
extends RefCounted
## 一個角色的戰鬥數值：StatBlock（各來源的修正）+ 依資料檔的算式（FormulaSet，data/stats/attributes.json）
## 換算的衍生數值（ATK、MATK、爆擊……）。衍生數值依 StatBlock.version 快取：素質或裝備變動時才重算。
## 不依賴場景樹；局內與局外（角色面板）都用同一份計算。
##
## 建立時放入的基礎修正（來源種類 BASE）：
## - 六項素質：attributes。遠征時由 Arena.apply_character 換成角色檔的值（CharacterSheet）；
##   沒有登入角色（直接開遠征場景、headless 測試）時是 data/classes/ 的 default_attributes。
## - 職業基礎護甲：data/classes/ 的 base_armor。
## 永久裝備不在這裡：由 GearLoadout.apply 加上（來源 gear:<uid>），並決定 weapon_class 與
## has_shield。
const CLASS_SOURCE: String = "class"
const ATTRIBUTE_SOURCE: String = "attributes"
const ATTACK_TYPE_MELEE: String = "melee"
## 技能的攻擊力來源（S1.7-07）：ATK、MATK，或兩者相加。
const SCALING_ATK: String = "atk"
const SCALING_MATK: String = "matk"
const SCALING_HYBRID: String = "hybrid"

var block: StatBlock = StatBlock.new()
## 職業的近戰（melee）或遠程（ranged）。ATK 公式（03-formulas.md 第 2 節）依「目前武器類別」的
## attack_type（平衡區段 weapon_classes）決定；武器類別沒有寫時才用這個（S1.7-01、S1.7-05）。
var attack_type: String = ""
## 目前的武器類別（平衡區段 weapon_classes 的 ID）與是否持盾；決定普攻間隔與技能的武器限制。
## 有永久裝備時由 GearLoadout.apply 依穿著的武器與盾牌決定；建立時是 data/classes/ 的 default_weapon／
## default_shield（沒有裝備的測試資料用；除錯面板可切換）。
var weapon_class: String = ""
var has_shield: bool = false
## 盾牌本身的 DEF（基礎 + 精煉 + 盾上的詞條，不含鑲的卡片；GearLoadout.apply 設定）。盾擊的換算項用它（PowerTerms）。
var shield_def: float = 0.0
## 冷卻縮減點數的上限與半值點數（平衡區段 curves.cooldown 的 separate_cap、separate_half；
## 第 4 節，D-14）。技能與普攻算冷卻時讀這裡（Formulas 不讀檔）。
var cooldown_points_cap: float = 0.0
var cooldown_points_half: float = 0.0
## 冷卻曲線的基準值（平衡區段 curves.cooldown.base；第 4 節）。
var haste_base: float = 0.0
## 範圍、射程、移速、冷卻卡併入急速、來源曲線（平衡區段 curves；ScaleCurves）。
## Battle 把同一個參考給技能與普攻。
var scales: ScaleCurves = ScaleCurves.new()
## 承傷的百分比減傷上限與最低傷害（平衡區段 caps 的 damage_reduction、min_damage_taken；第 9 節）。
var damage_reduction_cap: float = 0.0
var min_damage_taken: float = 0.0
## 承傷的取整方式（平衡區段 caps.damage_rounding：none、round；缺少時 none）。
var damage_rounding: String = StatCaps.ROUNDING_NONE
## 素質有效點數的曲線（平衡區段 curves.attribute；EffectiveAttributes）。算式讀的是有效點數；
## attribute() 回傳的是素質總值（配點 + 加成）。
var attribute_curve: Dictionary = {}
## 硬上限表（平衡區段 caps）：爆擊、二重詠唱、迴避在算式算完後由這裡夾上界；貫穿由 Battle 讀。
var caps: StatCaps
## 資料檔的角色數值算式。
var formulas: FormulaSet
## 溢位爆傷的換算比例（combat_stats.crit_overflow_ratio；沒寫 = 0，不轉換）。
var crit_overflow_ratio: float = 0.0

var _base_hp: float = 0.0
var _hp_per_level: float = 0.0
var _crit_damage_base: float = 0.0
## DEF% 的曲線（平衡區段 curves.def，ratio）。
var _def_curve: Dictionary = {}
## 武器類別 ID → 近戰／遠程（平衡區段 weapon_classes 的 attack_type）。
var _weapon_attack_types: Dictionary[String, String] = {}
var _hp_per_run_level: float = 0.0
## 衍生數值的快取（對應 block.version）；_attribute_values 是六項素質，算式輸入的前六個。
var _cache_version: int = -1
var _cache: Dictionary[StringName, float] = {}
var _attribute_values: Array = []
var _interval_input: float = NAN
var _interval_extra_haste: float = NAN
var _interval_value: float = 0.0


## class_data：data/classes/ 的一個職業；attributes：素質 ID → 值；balance：平衡區段 的全部內容。
func _init(class_data: Dictionary, attributes: Dictionary, balance: Dictionary) -> void:
	attack_type = str(class_data.get("attack_type", ATTACK_TYPE_MELEE))
	weapon_class = str(class_data.get("default_weapon", ""))
	has_shield = bool(class_data.get("default_shield", false))
	_base_hp = float(class_data.get("base_hp", 0.0))
	_hp_per_level = float(class_data.get("hp_per_base_level", 0.0))
	var combat: Dictionary = _section(balance, "combat_stats")
	_crit_damage_base = float(combat.get("crit_damage_base", 1.0))
	crit_overflow_ratio = float(combat.get("crit_overflow_ratio", 0.0))
	var curves: Dictionary = _section(balance, "curves")
	_def_curve = _section(curves, "def")
	attribute_curve = _section(curves, "attribute")
	var cooldown: Dictionary = _section(curves, "cooldown")
	cooldown_points_cap = float(cooldown.get("separate_cap", 0.0))
	cooldown_points_half = float(cooldown.get("separate_half", 0.0))
	haste_base = float(cooldown.get("base", 0.0))
	scales = ScaleCurves.from_curves(curves)
	caps = StatCaps.from_balance(balance)
	damage_reduction_cap = caps.limit_or(StatCaps.DAMAGE_REDUCTION, 1.0)
	min_damage_taken = caps.limit(StatCaps.MIN_DAMAGE_TAKEN)
	damage_rounding = caps.text(StatCaps.DAMAGE_ROUNDING, StatCaps.ROUNDING_NONE)
	var weapons: Dictionary = _section(balance, "weapon_classes")
	for weapon_id: Variant in weapons:
		var weapon: Variant = weapons[weapon_id]
		if weapon is Dictionary and (weapon as Dictionary).has("attack_type"):
			_weapon_attack_types[str(weapon_id)] = str((weapon as Dictionary)["attack_type"])
	_hp_per_run_level = float(_section(balance, "run_level").get("hp_per_level", 0.0))
	formulas = FormulaSet.for_character(balance)
	for stat_id: StringName in StatIds.ATTRIBUTES:
		block.add_modifier(
			Modifier.flat(
				stat_id,
				float(attributes.get(String(stat_id), 0.0)),
				ATTRIBUTE_SOURCE,
				Modifier.SourceKind.ATTRIBUTE
			)
		)
	block.add_modifier(
		Modifier.flat(StatIds.ARMOR, float(class_data.get("base_armor", 0.0)), CLASS_SOURCE)
	)


## 職業資料的預設素質：創角的推薦配點，也是沒有登入角色時（直接開遠征場景、測試）的素質。
static func default_attributes(class_data: Dictionary) -> Dictionary:
	var attributes: Variant = class_data.get("default_attributes", {})
	return attributes if attributes is Dictionary else {}


func attribute(stat_id: StringName) -> float:
	return block.value_of(stat_id)


## ATK（第 2 節）：近戰用算式 atk_melee，遠程用 atk_ranged；近戰或遠程看目前的武器類別。再乘 (1 + atk_pct)。
## 快取的鍵就是算式 ID，所以換武器類別（不一定改到 block）也不會拿到另一種的舊值。
func atk() -> float:
	var type: String = _weapon_attack_types.get(weapon_class, attack_type)
	var id: StringName = &"atk_melee" if type == ATTACK_TYPE_MELEE else &"atk_ranged"
	if _cached(id):
		return _cache[id]
	var value: float = _evaluate(String(id), [block.value_of(StatIds.EQUIPMENT_ATK)])
	return _store(id, Formulas.attack_with_pct(value, block.value_of(StatIds.ATK_PCT)))


func matk() -> float:
	if _cached(&"matk"):
		return _cache[&"matk"]
	var value: float = _evaluate("matk", [block.value_of(StatIds.EQUIPMENT_MATK)])
	return _store(&"matk", Formulas.attack_with_pct(value, block.value_of(StatIds.MATK_PCT)))


## 技能的基礎攻擊力（S1.7-07）：scaling 為 atk、matk 或 hybrid（兩者相加）。
func base_power(scaling: String) -> float:
	match scaling:
		SCALING_ATK:
			return atk()
		SCALING_MATK:
			return matk()
		SCALING_HYBRID:
			return atk() + matk()
	push_error("[CharacterStats] 不認得的攻擊力來源：%s" % scaling)
	return 0.0


## 傷害加成（第 3 節的「加總的傷害加成」，0.1 = +10%）。
## 給了 scaling 時再加上那一類傷害的加成（一般神祇摩迪、密米爾）：以 MATK 計算的是魔法傷害，
## 以 ATK 或兩者相加計算的是物理傷害（和 DamageCalculator 的傷害類型同一種分法）。
func damage_bonus(scaling: String = "") -> float:
	var total: float = block.value_of(StatIds.DAMAGE_BONUS)
	if scaling == SCALING_MATK:
		total += block.value_of(StatIds.MAGICAL_DAMAGE_BONUS)
	elif not scaling.is_empty():
		total += block.value_of(StatIds.PHYSICAL_DAMAGE_BONUS)
	return total


## 急速 = 算式 haste（素質換算 + 其他來源）。
func haste() -> float:
	if _cached(&"haste"):
		return _cache[&"haste"]
	return _store(&"haste", _evaluate("haste", [block.value_of(StatIds.HASTE)]))


func crit_rate() -> float:
	if _cached(&"crit_rate"):
		return _cache[&"crit_rate"]
	return _store(&"crit_rate", caps.clamp_value(StatCaps.CRIT_RATE, raw_crit_rate()))


## 面板爆擊率，不封頂（溢位爆傷用；超過 100% 的部分換成爆傷，M-51.1）。
func raw_crit_rate() -> float:
	if _cached(&"raw_crit_rate"):
		return _cache[&"raw_crit_rate"]
	return _store(&"raw_crit_rate", _evaluate("crit_rate", [block.value_of(StatIds.CRIT_BONUS)]))


## 爆擊傷害倍率 = 基礎（平衡區段）+ 各來源加成。
func crit_damage() -> float:
	return _crit_damage_base + block.value_of(StatIds.CRIT_DAMAGE_BONUS)


func double_cast_rate() -> float:
	if _cached(&"double_cast_rate"):
		return _cache[&"double_cast_rate"]
	var bonus_value: float = block.value_of(StatIds.DOUBLE_CAST_BONUS)
	var value: float = _evaluate("double_cast_rate", [bonus_value])
	return _store(&"double_cast_rate", caps.clamp_value(StatCaps.DOUBLE_CAST_RATE, value))


func evasion_rate() -> float:
	if _cached(&"evasion_rate"):
		return _cache[&"evasion_rate"]
	var bonus_value: float = block.value_of(StatIds.EVASION_BONUS)
	var value: float = _evaluate("evasion_rate", [bonus_value])
	return _store(&"evasion_rate", caps.clamp_value(StatCaps.EVASION, value))


## 最大 HP（第 8 節）= 算式 max_hp × 本局等級倍率（平衡區段 run_level.hp_per_level）。
func max_hp(base_level: int, run_level: int) -> float:
	var inputs: Array = [
		_base_hp,
		_hp_per_level,
		base_level,
		block.value_of(StatIds.HP_FLAT),
		block.value_of(StatIds.HP_PCT),
	]
	return (
		_evaluate("max_hp", inputs) * Formulas.run_level_hp_multiplier(run_level, _hp_per_run_level)
	)


## 普攻間隔（第 5 節）：weapon_interval 是武器的基礎間隔（冷卻卡走舊曲線時已乘上縮減比例）；
## extra_haste 是併入急速的普攻冷卻點數（curves.cooldown.card_points = haste_pool），
## 加在算式的 haste 上。Battle 每一幀都會問，所以同一組輸入、同一版數值只算一次（冷卻卡在普攻的
## 詞條裡、不在 block，所以兩個輸入都要當快取的鍵）。
func attack_interval(weapon_interval: float, extra_haste: float = 0.0) -> float:
	if (
		_cached(&"attack_interval")
		and weapon_interval == _interval_input
		and extra_haste == _interval_extra_haste
	):
		return _interval_value
	_interval_input = weapon_interval
	_interval_extra_haste = extra_haste
	_interval_value = _evaluate("attack_interval", [weapon_interval, haste() + extra_haste])
	_cache[&"attack_interval"] = _interval_value
	return _interval_value


## 詠唱時間（第 6 節）：範圍技能用 cast_time_area，其他用 cast_time_single。
func cast_time(base_cast: float, area: bool) -> float:
	var id: String = "cast_time_area" if area else "cast_time_single"
	return _evaluate(id, [base_cast, block.value_of(StatIds.CAST_SPEED)])


func armor() -> float:
	return block.value_of(StatIds.ARMOR)


func damage_reduction() -> float:
	return block.value_of(StatIds.DAMAGE_REDUCTION)


## 裝備 DEF%（第 9 節）：總 DEF 過曲線 curves.def（ratio：DEF ÷ (DEF + 常數)）。
func def_percent() -> float:
	return Curves.apply(_def_curve, block.value_of(StatIds.DEF))


## 自然回復（HP／秒）。
func regen() -> float:
	if _cached(&"regen"):
		return _cache[&"regen"]
	return _store(&"regen", _evaluate("regen", [block.value_of(StatIds.REGEN_BONUS)]))


## 治療量倍率（烤肉等）。
func heal_multiplier() -> float:
	if _cached(&"heal_multiplier"):
		return _cache[&"heal_multiplier"]
	return _store(&"heal_multiplier", _evaluate("heal_multiplier", []))


## 只是「各來源相加」的數值（局內道具的發現率、持續傷害、範圍、經驗、碎銀、近戰射程、定時回復、
## 吸血）：比例，0.1 = +10%。詠唱速度（CAST_SPEED）也從這裡讀，它是點數（和急速同一種換算）。
func bonus(stat_id: StringName) -> float:
	return block.value_of(stat_id)


## 快取是否有這個值；數值變動過（block.version 不同）就整個清掉。
func _cached(key: StringName) -> bool:
	if block.version != _cache_version:
		_cache.clear()
		_attribute_values.clear()
		_cache_version = block.version
		return false
	return _cache.has(key)


func _store(key: StringName, value: float) -> float:
	_cache[key] = value
	return value


## 用六項素質（有效點數）+ extra 計算一條角色數值算式。
func _evaluate(id: String, extra: Array) -> float:
	if _attribute_values.is_empty() or block.version != _cache_version:
		_cached(&"")
		for stat_id: StringName in StatIds.ATTRIBUTES:
			_attribute_values.append(EffectiveAttributes.value(block, stat_id, attribute_curve))
	var inputs: Array = _attribute_values.duplicate()
	inputs.append_array(extra)
	return formulas.evaluate(id, inputs)


static func _section(balance: Dictionary, key: String) -> Dictionary:
	var section: Variant = balance.get(key, {})
	return section if section is Dictionary else {}
