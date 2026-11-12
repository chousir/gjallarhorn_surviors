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
const DAMAGE_BONUS: StringName = &"damage_bonus"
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

## 六項素質，依 03-formulas.md 第 1 節的順序。
const ATTRIBUTES: Array[StringName] = [STR, AGI, VIT, INT, DEX, LUK]
