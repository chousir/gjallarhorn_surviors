class_name HitLog
extends RefCounted
## 這一步玩家對怪物造成的每一下傷害（普攻、投射物共用）。
##
## 攻擊端呼叫 strike：立刻扣怪物的 HP（同一步後面的攻擊才知道牠已經死了），
## 並在當下記下怪物的位置與種類——怪物死後下一次 EnemyManager.step 就會被移除、索引會變，
## 所以掉落與傷害數字只能用這裡記下的值，不能事後再用索引去查。
## Battle 每一步開頭清空、結尾統一處理（傷害數字、累計傷害、擊殺、魂晶）。不依賴場景樹。

## 傷害類型（04-architecture 的 DamageEvent 以本類別的一列表示，不為每一下配置物件）。
const TYPE_PHYSICAL: int = 0
const TYPE_MAGIC: int = 1
const TYPE_DOT: int = 2
## 地圖危險（礦車、落石）打中怪：固定扣牠最大 HP 的比例，不乘易傷與卡片、不吸血、不記在技能的累計傷害。
const TYPE_HAZARD: int = 3
## 這一下的屬性相剋（傷害數字的顏色）：一般、打到弱點（倍率 > 1）、被剋（倍率 < 1）。
const AFFINITY_NORMAL: int = 0
const AFFINITY_WEAK: int = 1
const AFFINITY_RESISTED: int = 2

var positions: PackedVector2Array = []
## 被打的怪物索引（只在這一步內有效：下一次 EnemyManager.step 之後索引會變）。
var indices: PackedInt32Array = []
var amounts: PackedFloat32Array = []
## 這一下實際打掉的 HP = min(amounts − voided, 怪物被打之前的 HP)。吸血只算這個（溢出的傷害不算）。
var dealt: PackedFloat32Array = []
## 這一下被頭目的 HP 下限擋掉的傷害（EnemyManager.hp_floors；階段門檻、換階段演出），沒擋時 0。
var voided: PackedFloat32Array = []
## 乘上目標易傷與魔物卡片「對某種怪的傷害」倍率之前的傷害。由這一下衍生的傷害（持續傷害的每跳、
## 擊殺爆炸、神祇的脈衝）要從這個值算：它們之後也經過 strike，倍率在那裡乘一次，不會重複。
var base_amounts: PackedFloat32Array = []
## base_amounts 去掉爆擊的部分（爆擊的 ÷ 這一下的爆擊倍率）：持續傷害的基準是未爆擊的直擊（M-37）。
var plain_amounts: PackedFloat32Array = []
## 這一下是否把怪物打死（1 = 打死）。
var killed: PackedByteArray = []
## 被打的怪物種類索引。
var types: PackedInt32Array = []
## 傷害來源的技能 ID（例如 sw_basic）。
var sources: PackedStringArray = []
## 這一下是否爆擊（1 = 爆擊）。
var crits: PackedByteArray = []
## 傷害類型（TYPE_*）。
var damage_types: PackedByteArray = []
## 是否為「波及」（1 = 普攻被動橫掃打到的其他怪）：傷害照算、照樣掉落，
## 但不觸發神祇的命中掛點（SkillCaster.apply_gods）。
var splash: PackedByteArray = []
## 這一下的屬性相剋（AFFINITY_*）。
var affinities: PackedByteArray = []
## 攻擊屬性 × 怪物種類 → 倍率（Formulas.element_damage_multiplier：相剋 × 魔物卡片的「對某種怪」）。
## 索引 = 屬性索引（ElementIds）× type_count + 種類索引。由 Battle.refresh_stats 填；
## 空的時當作 1.0（沒有相剋表，也沒有任何「對某種怪」的加成）。
var type_multipliers: PackedFloat32Array = []
var type_count: int = 0
## 和 type_multipliers 同索引：相剋的結果（AFFINITY_*）。
var type_affinities: PackedByteArray = []
## 天賦 M5：對緩速或凍結中、凍結中、燃燒中、流血中的怪的直接命中傷害加成（0 = 沒有；持續傷害不算）。
## 和魔物卡片的倍率一樣乘在 base_amounts 之後（由這一下衍生的傷害不重複吃）。由 refresh_status_bonuses 填。
var bonus_vs_chilled: float = 0.0
var bonus_vs_frozen: float = 0.0
var bonus_vs_burning: float = 0.0
var bonus_vs_bleeding: float = 0.0
## 天賦金框「碎冰」（K6）：對凍結中（含凍傷達層數，counts_as_frozen）的怪的直接命中必定爆擊，總爆擊率多算 1.0（溢位的部分換成爆傷，M-51.1）。
## 投射物在發射時就擲完爆擊、那時還不知道打到誰，所以不在擲骰時處理，而是在這裡把倍率換成必爆的倍率：
## 沒擲中爆擊的 × frozen_crit_multiplier；已經擲中的 × frozen_crit_multiplier ÷ rolled_crit_multiplier。
## 兩個倍率由 set_frozen_crit 用面板爆擊率算（魔法師的技能沒有自己的爆擊加成）。0 = 沒有這個金框。
var frozen_crit_multiplier: float = 0.0
var rolled_crit_multiplier: float = 0.0
## bonus_vs_* 有任何一個不是 0。
var _any_status_bonus: bool = false


func size() -> int:
	return amounts.size()


## 依目標狀態的傷害加成（數值 damage_vs_status:<狀態>，Battle.refresh_stats 每步呼叫）。
func refresh_status_bonuses(stats: CharacterStats) -> void:
	bonus_vs_chilled = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_CHILLED))
	bonus_vs_frozen = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_FROZEN))
	bonus_vs_burning = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_BURNING))
	bonus_vs_bleeding = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_BLEEDING))
	_any_status_bonus = (
		bonus_vs_chilled != 0.0
		or bonus_vs_frozen != 0.0
		or bonus_vs_burning != 0.0
		or bonus_vs_bleeding != 0.0
	)


## 碎冰（K6）的兩個倍率；stats 為 null = 沒有這個金框。
func set_frozen_crit(stats: CharacterStats) -> void:
	if stats == null:
		frozen_crit_multiplier = 0.0
		rolled_crit_multiplier = 0.0
		return
	var raw: float = stats.raw_crit_rate()
	var ratio: float = stats.crit_overflow_ratio
	frozen_crit_multiplier = Formulas.crit_damage_with_overflow(
		stats.crit_damage(), raw + 1.0, ratio
	)
	rolled_crit_multiplier = Formulas.crit_damage_with_overflow(stats.crit_damage(), raw, ratio)


func clear() -> void:
	positions.clear()
	indices.clear()
	amounts.clear()
	dealt.clear()
	voided.clear()
	base_amounts.clear()
	plain_amounts.clear()
	killed.clear()
	types.clear()
	sources.clear()
	crits.clear()
	damage_types.clear()
	splash.clear()
	affinities.clear()


## 對怪物 index 造成 amount 點傷害並記錄；怪物已經死了就不算，回傳 false。
## 目標的易傷在這裡乘上（03-formulas.md 第 3 節的 × (1 + 目標易傷%)），屬性相剋與魔物卡片的
## 「對某種怪的傷害」也在這裡乘上（第 26 節、第 16.1 節），怪物的堅甲（受到的傷害倍率
## type_damage_taken）也是；記錄的是實際造成的傷害。element：攻擊的屬性索引（ElementIds；
## 技能的屬性，持續傷害用施加它的技能的）。crit_multiplier：爆擊時這一下的爆擊倍率
## （DamageCalculator.last_crit_multiplier；算 plain_amounts 用）。
func strike(
	enemies: EnemyManager,
	index: int,
	amount: float,
	source_id: String,
	is_crit: bool = false,
	damage_type: int = TYPE_PHYSICAL,
	element: int = ElementIds.NEUTRAL,
	crit_multiplier: float = 1.0
) -> bool:
	if not enemies.is_alive(index):
		return false
	var statuses: EnemyStatuses = enemies.statuses
	var direct: bool = damage_type != TYPE_DOT
	var plain: float = amount / crit_multiplier if is_crit and crit_multiplier > 0.0 else amount
	if direct and frozen_crit_multiplier > 0.0 and counts_as_frozen(statuses, index):
		if is_crit:
			amount *= frozen_crit_multiplier / rolled_crit_multiplier
		else:
			amount *= frozen_crit_multiplier
		is_crit = true
	base_amounts.append(amount)
	plain_amounts.append(plain)
	amount *= 1.0 + statuses.vulnerability(index)
	var type_index: int = enemies.types[index]
	var affinity: int = AFFINITY_NORMAL
	var slot: int = element * type_count + type_index
	if slot < type_multipliers.size():
		amount *= type_multipliers[slot]
		affinity = type_affinities[slot]
	amount *= enemies.type_damage_taken[type_index]
	if direct and _any_status_bonus:
		amount *= 1.0 + status_bonus(statuses, index)
	positions.append(enemies.positions[index])
	indices.append(index)
	types.append(type_index)
	amounts.append(amount)
	sources.append(source_id)
	crits.append(1 if is_crit else 0)
	damage_types.append(damage_type)
	splash.append(0)
	affinities.append(affinity)
	_apply(enemies, index, amount, direct)
	return true


## 地圖危險、場地機關打中怪物 index：固定 amount 點（不乘易傷、卡片與異常狀態加成；不是直擊）。
## element ≥ 0 時乘上屬性相剋，armor 時乘上怪物的堅甲（場地機關用）。怪物已經死了就不算。
func strike_flat(
	enemies: EnemyManager,
	index: int,
	amount: float,
	source_id: String,
	element: int = -1,
	armor: bool = false
) -> bool:
	if not enemies.is_alive(index) or amount <= 0.0:
		return false
	var affinity: int = AFFINITY_NORMAL
	var slot: int = element * type_count + enemies.types[index]
	if element >= 0 and slot < type_multipliers.size():
		amount *= type_multipliers[slot]
		affinity = type_affinities[slot]
	if armor:
		amount *= enemies.type_damage_taken[enemies.types[index]]
	base_amounts.append(amount)
	plain_amounts.append(amount)
	positions.append(enemies.positions[index])
	indices.append(index)
	types.append(enemies.types[index])
	amounts.append(amount)
	sources.append(source_id)
	crits.append(0)
	damage_types.append(TYPE_HAZARD)
	splash.append(0)
	affinities.append(affinity)
	_apply(enemies, index, amount, false)
	return true


## 扣怪物的 HP（頭目的 HP 下限在 EnemyManager.damage 裡夾），記下實際打掉的、被擋掉的、有沒有打死。
## direct：直擊（持續傷害、地圖危險是 false；命中次數制的怪只算直擊）。
func _apply(enemies: EnemyManager, index: int, amount: float, direct: bool = true) -> void:
	var before: float = enemies.hp[index]
	var died: bool = enemies.damage(index, amount, direct)
	var lost: float = enemies.last_voided
	voided.append(lost)
	dealt.append(minf(amount - lost, before))
	killed.append(1 if died else 0)


## 這一下的傷害整個被擋掉（打在頭目的階段門檻或換階段演出上）。
func fully_voided(hit: int) -> bool:
	return voided[hit] > 0.0 and voided[hit] >= amounts[hit]


## 這一下打進去的傷害（扣掉被頭目的 HP 下限擋掉的）。
func landed(hit: int) -> float:
	return amounts[hit] - voided[hit]


## 傷害數字顯示的數值：打進去的；整下被擋掉時是原本的數值。
func shown_value(hit: int) -> float:
	return amounts[hit] if fully_voided(hit) else landed(hit)


## 這一下算不算進傷害統計（RunState.record_damage）：地圖危險不算，玩家引爆的場地機關算。
func counted(hit: int) -> bool:
	return damage_types[hit] != TYPE_HAZARD or MapInteractables.is_prop_id(sources[hit])


## 傷害數字的種類（DamageNumberManager.KIND_*）：整下被擋掉優先（灰色），再來爆擊、持續傷害、
## 屬性相剋（03-formulas.md 第 26、29 節）。
func number_kind(hit: int) -> int:
	if fully_voided(hit):
		return DamageNumberManager.KIND_VOIDED
	if crits[hit] != 0:
		return DamageNumberManager.KIND_CRIT
	if damage_types[hit] == TYPE_DOT:
		return DamageNumberManager.KIND_DOT
	match affinities[hit]:
		AFFINITY_WEAK:
			return DamageNumberManager.KIND_WEAK
		AFFINITY_RESISTED:
			return DamageNumberManager.KIND_RESISTED
	return DamageNumberManager.KIND_NORMAL


## 把剛記下的那一下標成波及（strike 回傳 true 之後呼叫）。
func mark_splash() -> void:
	if not splash.is_empty():
		splash[splash.size() - 1] = 1


## 碎冰、裂冰眼中的「凍結」：凍結中，或凍傷達 frostbite_frozen_stacks 層（M-44 第 3 點④）。
static func counts_as_frozen(statuses: EnemyStatuses, index: int) -> bool:
	if statuses.freeze_remaining[index] > 0.0:
		return true
	if statuses.frostbite_frozen_stacks <= 0:
		return false
	var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.FROSTBITE
	return (
		statuses.dot_remaining[slot] > 0.0
		and statuses.dot_stacks[slot] >= statuses.frostbite_frozen_stacks
	)


## M5：這隻怪目前的狀態給的傷害加成（緩速或凍結 + 凍結 + 燃燒 + 流血，可以同時成立、相加）。
func status_bonus(statuses: EnemyStatuses, index: int) -> float:
	var bonus: float = 0.0
	var frozen: bool = statuses.freeze_remaining[index] > 0.0
	if frozen or statuses.slow_remaining[index] > 0.0:
		bonus += bonus_vs_chilled
	if counts_as_frozen(statuses, index):
		bonus += bonus_vs_frozen
	var base: int = index * EnemyStatuses.DOT_KINDS
	if statuses.dot_remaining[base + EnemyStatuses.Dot.BURN] > 0.0:
		bonus += bonus_vs_burning
	if statuses.dot_remaining[base + EnemyStatuses.Dot.BLEED] > 0.0:
		bonus += bonus_vs_bleeding
	return bonus
