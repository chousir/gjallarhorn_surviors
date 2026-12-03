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
## 這一下實際打掉的 HP = min(amounts, 怪物被打之前的 HP)。吸血只算這個（溢出的傷害不算）。
var dealt: PackedFloat32Array = []
## 乘上目標易傷與魔物卡片「對某種怪的傷害」倍率之前的傷害。由這一下衍生的傷害（持續傷害的每跳、
## 擊殺爆炸、神祇的脈衝）要從這個值算：它們之後也經過 strike，倍率在那裡乘一次，不會重複。
var base_amounts: PackedFloat32Array = []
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
## 天賦 M5：對緩速或凍結中、凍結中、燃燒中的怪的直接命中傷害加成（0 = 沒有；持續傷害不算）。
## 和魔物卡片的倍率一樣乘在 base_amounts 之後（由這一下衍生的傷害不重複吃）。由 Battle.refresh_stats 填。
var bonus_vs_chilled: float = 0.0
var bonus_vs_frozen: float = 0.0
var bonus_vs_burning: float = 0.0
## 天賦金框「碎冰」（K6）：> 0 時，對凍結中的怪沒有爆擊的直接命中改為爆擊、傷害乘這個倍率
## （= 爆擊傷害倍率；爆擊是乘法，所以和當初擲中爆擊的結果相同）。0 = 沒有這個金框。
var frozen_crit_multiplier: float = 0.0


func size() -> int:
	return amounts.size()


func clear() -> void:
	positions.clear()
	indices.clear()
	amounts.clear()
	dealt.clear()
	base_amounts.clear()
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
## 技能的屬性，持續傷害用施加它的技能的）。
func strike(
	enemies: EnemyManager,
	index: int,
	amount: float,
	source_id: String,
	is_crit: bool = false,
	damage_type: int = TYPE_PHYSICAL,
	element: int = ElementIds.NEUTRAL
) -> bool:
	if not enemies.is_alive(index):
		return false
	var statuses: EnemyStatuses = enemies.statuses
	var direct: bool = damage_type != TYPE_DOT
	if direct and frozen_crit_multiplier > 0.0 and not is_crit:
		if statuses.freeze_remaining[index] > 0.0:
			amount *= frozen_crit_multiplier
			is_crit = true
	base_amounts.append(amount)
	amount *= 1.0 + statuses.vulnerability(index)
	var type_index: int = enemies.types[index]
	var affinity: int = AFFINITY_NORMAL
	var slot: int = element * type_count + type_index
	if slot < type_multipliers.size():
		amount *= type_multipliers[slot]
		affinity = type_affinities[slot]
	amount *= enemies.type_damage_taken[type_index]
	if direct and (bonus_vs_chilled != 0.0 or bonus_vs_frozen != 0.0 or bonus_vs_burning != 0.0):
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
	dealt.append(minf(amount, enemies.hp[index]))
	killed.append(1 if enemies.damage(index, amount) else 0)
	return true


## 地圖危險打中怪物 index：固定 amount 點（不乘易傷、卡片與異常狀態加成）。怪物已經死了就不算。
func strike_flat(enemies: EnemyManager, index: int, amount: float, source_id: String) -> bool:
	if not enemies.is_alive(index) or amount <= 0.0:
		return false
	base_amounts.append(amount)
	positions.append(enemies.positions[index])
	indices.append(index)
	types.append(enemies.types[index])
	amounts.append(amount)
	sources.append(source_id)
	crits.append(0)
	damage_types.append(TYPE_HAZARD)
	splash.append(0)
	affinities.append(AFFINITY_NORMAL)
	dealt.append(minf(amount, enemies.hp[index]))
	killed.append(1 if enemies.damage(index, amount) else 0)
	return true


## 把剛記下的那一下標成波及（strike 回傳 true 之後呼叫）。
func mark_splash() -> void:
	if not splash.is_empty():
		splash[splash.size() - 1] = 1


## M5：這隻怪目前的狀態給的傷害加成（緩速或凍結 + 凍結 + 燃燒，可以同時成立、相加）。
func status_bonus(statuses: EnemyStatuses, index: int) -> float:
	var bonus: float = 0.0
	var frozen: bool = statuses.freeze_remaining[index] > 0.0
	if frozen or statuses.slow_remaining[index] > 0.0:
		bonus += bonus_vs_chilled
	if frozen:
		bonus += bonus_vs_frozen
	if statuses.dot_remaining[index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN] > 0.0:
		bonus += bonus_vs_burning
	return bonus
