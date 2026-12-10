class_name StatIds
extends RefCounted
## 數值 ID 一覽（StatBlock 與 Modifier 的 stat_id）。資料檔（裝備、天賦、卡片、靈藥）用的是同一組字串。
## 百分比類的數值一律存小數（0.1 = 10%）。

# 六項素質（03-formulas.md 第 1 節）。
const STR: StringName = &"str"
const AGI: StringName = &"agi"
const VIT: StringName = &"vit"
const INT: StringName = &"int"
const DEX: StringName = &"dex"
const LUK: StringName = &"luk"

# 攻擊（第 2、3 節）。「equipment_atk／matk」是素質換算之前的裝備攻擊力。
const EQUIPMENT_ATK: StringName = &"equipment_atk"
const EQUIPMENT_MATK: StringName = &"equipment_matk"
## 總 ATK／MATK 的百分比（乘在素質算式的結果上；03-formulas.md 第 2 節）。
const ATK_PCT: StringName = &"atk_pct"
const MATK_PCT: StringName = &"matk_pct"
const DAMAGE_BONUS: StringName = &"damage_bonus"
## 只加在物理／魔法傷害上的加成（一般神祇摩迪、密米爾），和 damage_bonus 相加。
## 物理 = 以 ATK（或 ATK + MATK）計算的技能與普攻；魔法 = 以 MATK 計算的。
const PHYSICAL_DAMAGE_BONUS: StringName = &"physical_damage_bonus"
const MAGICAL_DAMAGE_BONUS: StringName = &"magical_damage_bonus"
const CRIT_DAMAGE_BONUS: StringName = &"crit_damage_bonus"

# 速度（第 4～6 節）。
const HASTE: StringName = &"haste"
const CAST_SPEED: StringName = &"cast_speed"

# 機率（第 7 節）：素質以外的加成。
const CRIT_BONUS: StringName = &"crit_bonus"
const DOUBLE_CAST_BONUS: StringName = &"double_cast_bonus"
const EVASION_BONUS: StringName = &"evasion_bonus"

# 生存（第 8～10 節）。
const HP_FLAT: StringName = &"hp_flat"
const HP_PCT: StringName = &"hp_pct"
const ARMOR: StringName = &"armor"
const DAMAGE_REDUCTION: StringName = &"damage_reduction"
const DEF: StringName = &"def"
const REGEN_BONUS: StringName = &"regen_bonus"
const LIFESTEAL: StringName = &"lifesteal"

# 其他。
const MOVE_SPEED: StringName = &"move_speed"
const PICKUP_RADIUS: StringName = &"pickup_radius"
# 局內道具（S1.6-03）。比例型：0.1 = +10%。
## 發現率（升級與寶箱卡片的品質，03-formulas.md 第 13 節）。
const DISCOVERY: StringName = &"discovery"
## 持續傷害（毒、燃燒、流血）加成。
const DOT_BONUS: StringName = &"dot_bonus"
## 技能範圍加成（和範圍詞條相加）。
const AREA_BONUS: StringName = &"area_bonus"
## 獲得經驗加成、碎銀獲取加成。
const XP_GAIN: StringName = &"xp_gain"
const SILVER_GAIN: StringName = &"silver_gain"
## 近戰普攻的射程加成。
const MELEE_RANGE_BONUS: StringName = &"melee_range_bonus"
## 每隔一段時間（平衡區段 run_items.periodic_heal_interval）回復最大 HP 的比例。
const PERIODIC_HEAL: StringName = &"periodic_heal"

# 永久裝備的詞綴（03-formulas.md 第 16 節）。
## 所有投射物的貫穿機率加成（和詞條、被動相加，第 12 節的上限照舊）。
const PIERCE_BONUS: StringName = &"pierce_bonus"
## 移動速度加成（比例：0.05 = +5%）。
const MOVE_SPEED_BONUS: StringName = &"move_speed_bonus"
## 單一技能的傷害加成（傳說詞綴）：數值 ID 是 SKILL_DAMAGE_PREFIX + 技能 ID，用 skill_damage() 取得。
const SKILL_DAMAGE_PREFIX: String = "skill_damage:"

# 魔物卡片（03-formulas.md 第 16.1 節）。
## 每擊殺一隻怪回復的 HP（固定值）。
const KILL_HEAL: StringName = &"kill_heal"
## 對某種怪的傷害加成：數值 ID 是 DAMAGE_VS_PREFIX + 目標（data/cards/ 的種族或階級），用 damage_vs() 取得。
const DAMAGE_VS_PREFIX: String = "damage_vs:"
## 普攻命中時上 1 層持續傷害的機率（魔物卡片）：數值 ID 是 BASIC_ON_HIT_PREFIX + 狀態（burn、bleed、poison、
## frostbite）。
const BASIC_ON_HIT_PREFIX: String = "basic_on_hit:"
## 對某種屬性的怪的傷害加成（SX-38，裝備詞條）：DAMAGE_VS_ELEMENT_PREFIX + 屬性 ID，用 damage_vs_element() 取得。
const DAMAGE_VS_ELEMENT_PREFIX: String = "damage_vs_element:"
## 種族與屬性抗性（SX-38，03-formulas.md 第 9 節）：RESIST_RACE_PREFIX + 攻擊方的種族、
## RESIST_ELEMENT_PREFIX + 攻擊的屬性，用 resist_race()／resist_element() 取得。
const RESIST_RACE_PREFIX: String = "resist_race:"
const RESIST_ELEMENT_PREFIX: String = "resist_element:"

# 魔法師天賦（07-talents.md 7.6 的 M5）。
## 對「目前處於某種狀態」的怪的直接命中傷害加成：數值 ID 是 DAMAGE_VS_STATUS_PREFIX + 狀態（TARGET_STATUSES）。
const DAMAGE_VS_STATUS_PREFIX: String = "damage_vs_status:"
## chilled = 緩速或凍結中、frozen = 凍結中或凍傷達層數（HitLog.counts_as_frozen）、
## burning = 燃燒中、bleeding = 流血中（劍士斬血重勢）。
const STATUS_CHILLED: String = "chilled"
const STATUS_FROZEN: String = "frozen"
const STATUS_BURNING: String = "burning"
const STATUS_BLEEDING: String = "bleeding"
const TARGET_STATUSES: PackedStringArray = [
	STATUS_CHILLED, STATUS_FROZEN, STATUS_BURNING, STATUS_BLEEDING
]

## 六項素質，依 03-formulas.md 第 1 節的順序。
const ATTRIBUTES: Array[StringName] = [STR, AGI, VIT, INT, DEX, LUK]


## 某個技能的傷害加成的數值 ID（傳說詞綴）。
static func skill_damage(skill_id: String) -> StringName:
	return StringName(SKILL_DAMAGE_PREFIX + skill_id)


## 對某種怪（種族或階級）的傷害加成的數值 ID（魔物卡片）。
static func damage_vs(target: String) -> StringName:
	return StringName(DAMAGE_VS_PREFIX + target)


## 對某種屬性的怪的傷害加成的數值 ID。
static func damage_vs_element(element: String) -> StringName:
	return StringName(DAMAGE_VS_ELEMENT_PREFIX + element)


static func resist_race(race: String) -> StringName:
	return StringName(RESIST_RACE_PREFIX + race)


static func resist_element(element: String) -> StringName:
	return StringName(RESIST_ELEMENT_PREFIX + element)


## 對處於某種狀態的怪的傷害加成的數值 ID（M5）。
static func damage_vs_status(status: String) -> StringName:
	return StringName(DAMAGE_VS_STATUS_PREFIX + status)
