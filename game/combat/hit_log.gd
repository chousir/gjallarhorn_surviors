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

var positions: PackedVector2Array = []
## 被打的怪物索引（只在這一步內有效：下一次 EnemyManager.step 之後索引會變）。
var indices: PackedInt32Array = []
var amounts: PackedFloat32Array = []
## 乘上魔物卡片「對某種怪的傷害」倍率之前的傷害（已含易傷；WP5.4）。由這一下衍生的傷害（持續傷害的每跳、
## 擊殺爆炸、神祇的脈衝）要從這個值算：它們之後也經過 strike，倍率在那裡乘一次，不會重複。沒有卡片時 = amounts。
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
## 是否為「波及」（1 = 普攻被動橫掃打到的其他怪；WP3B.2）：傷害照算、照樣掉落，
## 但不觸發神祇的命中掛點（SkillCaster.apply_gods）。
var splash: PackedByteArray = []
## 怪物種類索引 → 魔物卡片的「對某種怪的傷害」倍率（Formulas.target_damage_multiplier；WP5.4）。
## 由 Battle.refresh_stats 填；空的或種類超出範圍時當作 1.0。
var type_multipliers: PackedFloat32Array = []


func size() -> int:
	return amounts.size()


func clear() -> void:
	positions.clear()
	indices.clear()
	amounts.clear()
	base_amounts.clear()
	killed.clear()
	types.clear()
	sources.clear()
	crits.clear()
	damage_types.clear()
	splash.clear()


## 對怪物 index 造成 amount 點傷害並記錄；怪物已經死了就不算，回傳 false。
## 目標的易傷在這裡乘上（03-formulas.md 第 3 節的 × (1 + 目標易傷%)），魔物卡片的「對某種怪的傷害」
## 也在這裡乘上（第 16.1 節）；記錄的是實際造成的傷害。
func strike(
	enemies: EnemyManager,
	index: int,
	amount: float,
	source_id: String,
	is_crit: bool = false,
	damage_type: int = TYPE_PHYSICAL
) -> bool:
	if not enemies.is_alive(index):
		return false
	amount *= 1.0 + enemies.statuses.vulnerability(index)
	var type_index: int = enemies.types[index]
	base_amounts.append(amount)
	if type_index < type_multipliers.size():
		amount *= type_multipliers[type_index]
	positions.append(enemies.positions[index])
	indices.append(index)
	types.append(type_index)
	amounts.append(amount)
	sources.append(source_id)
	crits.append(1 if is_crit else 0)
	damage_types.append(damage_type)
	splash.append(0)
	killed.append(1 if enemies.damage(index, amount) else 0)
	return true


## 把剛記下的那一下標成波及（strike 回傳 true 之後呼叫）。
func mark_splash() -> void:
	if not splash.is_empty():
		splash[splash.size() - 1] = 1
