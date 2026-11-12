class_name HitLog
extends RefCounted
## 這一步玩家對怪物造成的每一下傷害（普攻、投射物共用）。
##
## 攻擊端呼叫 strike：立刻扣怪物的 HP（同一步後面的攻擊才知道牠已經死了），
## 並在當下記下怪物的位置與種類——怪物死後下一次 EnemyManager.step 就會被移除、索引會變，
## 所以掉落與傷害數字只能用這裡記下的值，不能事後再用索引去查。
## Battle 每一步開頭清空、結尾統一處理（傷害數字、累計傷害、擊殺、魂晶）。不依賴場景樹。

var positions: PackedVector2Array = []
var amounts: PackedFloat32Array = []
## 這一下是否把怪物打死（1 = 打死）。
var killed: PackedByteArray = []
## 被打的怪物種類索引。
var types: PackedInt32Array = []
## 傷害來源的技能 ID（例如 sw_basic）。
var sources: PackedStringArray = []


func size() -> int:
	return amounts.size()


func clear() -> void:
	positions.clear()
	amounts.clear()
	killed.clear()
	types.clear()
	sources.clear()


## 對怪物 index 造成 amount 點傷害並記錄；怪物已經死了就不算，回傳 false。
func strike(enemies: EnemyManager, index: int, amount: float, source_id: String) -> bool:
	if not enemies.is_alive(index):
		return false
	positions.append(enemies.positions[index])
	types.append(enemies.types[index])
	amounts.append(amount)
	sources.append(source_id)
	killed.append(1 if enemies.damage(index, amount) else 0)
	return true
