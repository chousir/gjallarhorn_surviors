class_name BossController
extends RefCounted
## 一隻頭目或災主的出招順序。頭目本身是 EnemyManager 裡的一筆（rank 是 miniboss／boss），所以技能命中、
## 異常狀態、傷害數字、擊殺都和一般怪一樣；這裡只決定它什麼時候停下來、放哪一招。
##
## 狀態：追擊（照移動方式走向玩家、接觸攻擊照常）→ 冷卻 attack_cooldown 秒到了就依序換下一招 →
## 預備與出招（MonsterCast，招式說明在那裡）→ 收招 MonsterCast.RECOVER_TIME 秒 → 追擊。
## 招式是怪物資料的 skills（展開後的技能資料，只能用預警招式 MonsterAbilities.CAST_SKILLS）。
## 範圍與投射物的傷害乘上難度的敵人傷害倍率（damage_scale）。不依賴場景樹。

const STATE_CHASE: int = 0
const STATE_WINDUP: int = 1
const STATE_RECOVER: int = 2
## 登場後第一招前的時間 = attack_cooldown × 這個比例。
const FIRST_ATTACK_RATIO: float = 0.6

## 頭目的識別碼與種類。
var uid: int = 0
var type_index: int = -1
var monster_id: String = ""
## 災主（擊殺 = 通關）。
var calamity: bool = false
## 登場時的 HP（血條用）。
var max_hp: float = 0.0
var state: int = STATE_CHASE
## 目前（或下一個）招式的索引。
var attack_index: int = 0
## 累計出了幾招（測試用）。
var attacks_done: int = 0
## 範圍與投射物的傷害倍率（難度）。
var damage_scale: float = 1.0

var _attacks: Array[Dictionary] = []
var _cooldown: float = 0.0
var _timer: float = 0.0
## 出招的執行（同一個物件重複使用，召喚物的紀錄跨招保留）。
var _cast: MonsterCast = MonsterCast.new()


## data：data/monsters/ 的頭目資料；index：它在 EnemyManager 的索引（剛生成）。
func _init(enemies: EnemyManager, index: int, data: Dictionary, is_calamity: bool) -> void:
	uid = enemies.uids[index]
	type_index = enemies.types[index]
	monster_id = str(data.get("id", ""))
	calamity = is_calamity
	max_hp = enemies.hp[index]
	_cooldown = float(data.get("attack_cooldown", 1.0))
	for entry: Variant in data.get("skills", []):
		if entry is Dictionary:
			_attacks.append(entry)
	_timer = _cooldown * FIRST_ATTACK_RATIO


## 目前的索引；已經死亡時回傳 EnemyManager.NONE。
func index_in(enemies: EnemyManager) -> int:
	return enemies.index_of_uid(uid)


## 前進一步（在 EnemyManager.step 之後）。回傳頭目是否還活著。
func step(battle: Battle, delta: float) -> bool:
	var enemies: EnemyManager = battle.enemies
	var index: int = index_in(enemies)
	if index == EnemyManager.NONE:
		return false
	if _attacks.is_empty():
		return true
	_timer -= delta
	match state:
		STATE_CHASE:
			if _timer <= 0.0 and enemies.statuses.can_act(index):
				state = STATE_WINDUP
				_cast.begin(battle, index, current_attack(), damage_scale)
		STATE_WINDUP:
			if _cast.advance(battle, index, delta):
				attacks_done += 1
				attack_index = (attack_index + 1) % _attacks.size()
				state = STATE_RECOVER
				_timer = MonsterCast.RECOVER_TIME
		STATE_RECOVER:
			if _timer <= 0.0:
				state = STATE_CHASE
				_timer = _cooldown
	return true


## 還活著的召喚物數量。
func alive_summons(enemies: EnemyManager) -> int:
	return _cast.alive_summons(enemies)


## 現在的招式資料。
func current_attack() -> Dictionary:
	return _attacks[attack_index] if not _attacks.is_empty() else {}
