class_name DamageTakenLog
extends RefCounted
## 玩家受到的傷害，依「哪隻怪的哪一招」分開記（傷害統計面板的「受到的傷害」頁；試煉場用）。
## - 來源是整數 ID（敵方投射物與預警範圍每一發都帶著，所以不用字串）；ID → (怪物 ID, 招式 ID)。
##   接觸攻擊的招式 ID 是 ABILITY_CONTACT，遠程怪的箭是 ABILITY_SHOOT，預警招式是技能 ID（slam 等）。
## - 記的是扣完迴避、護甲與減傷之後、護盾吸收與「HP 不夠扣」之前的量（測試無敵下單次最大才準）。
## - 每秒傷害 = 總傷害 ÷ 從上次重設到現在的時間（本局時間）。
## 不依賴場景樹。

const ABILITY_CONTACT: String = "contact"
const ABILITY_SHOOT: String = "shoot"
## 不知道來源的一下（例如測試直接塞進來的傷害）。
const NONE: int = -1
const KEY_MONSTER: String = "monster"
const KEY_ABILITY: String = "ability"
const KEY_TOTAL: String = "total"
const KEY_MAX: String = "max"
const KEY_HITS: String = "hits"
const KEY_DPS: String = "dps"

## 來源 ID → 怪物 ID、招式 ID。
var monster_ids: PackedStringArray = []
var ability_ids: PackedStringArray = []
## 來源 ID → 總傷害、單次最大、次數（重設時清零，來源表保留）。
var totals: PackedFloat32Array = []
var maxima: PackedFloat32Array = []
var hit_counts: PackedInt32Array = []
## 上次重設時的本局時間。
var reset_at: float = 0.0

var _ids: Dictionary[String, int] = {}
## 種類索引 → 接觸攻擊、射擊的來源 ID。
var _contact: PackedInt32Array = []
var _shot: PackedInt32Array = []


## type_ids：EnemyManager 的種類 ID（索引 = 種類索引）。
func _init(type_ids: PackedStringArray = PackedStringArray()) -> void:
	for type_id: String in type_ids:
		_contact.append(source_id(type_id, ABILITY_CONTACT))
		_shot.append(source_id(type_id, ABILITY_SHOOT))


## (怪物, 招式) 的來源 ID；第一次出現時登記。
func source_id(monster_id: String, ability_id: String) -> int:
	var key: String = monster_id + "/" + ability_id
	var found: int = _ids.get(key, NONE)
	if found != NONE:
		return found
	found = monster_ids.size()
	_ids[key] = found
	monster_ids.append(monster_id)
	ability_ids.append(ability_id)
	totals.append(0.0)
	maxima.append(0.0)
	hit_counts.append(0)
	return found


func contact_source(type_index: int) -> int:
	return _contact[type_index] if type_index >= 0 and type_index < _contact.size() else NONE


func shot_source(type_index: int) -> int:
	return _shot[type_index] if type_index >= 0 and type_index < _shot.size() else NONE


## 記一下傷害。來源不明（NONE）時不記。
func record(source: int, amount: float) -> void:
	if source < 0 or source >= totals.size() or amount <= 0.0:
		return
	totals[source] += amount
	maxima[source] = maxf(maxima[source], amount)
	hit_counts[source] += 1


## 清掉累計，從 now（本局時間）重新算。
func reset(now: float) -> void:
	totals.fill(0.0)
	maxima.fill(0.0)
	hit_counts.fill(0)
	reset_at = now


func total() -> float:
	var sum: float = 0.0
	for amount: float in totals:
		sum += amount
	return sum


## 有傷害的來源：[{monster, ability, total, max, hits, dps}, …]，依總傷害由高到低。
func rows(now: float) -> Array[Dictionary]:
	var span: float = now - reset_at
	var result: Array[Dictionary] = []
	for source: int in totals.size():
		if hit_counts[source] <= 0:
			continue
		var row: Dictionary = {
			KEY_MONSTER: monster_ids[source],
			KEY_ABILITY: ability_ids[source],
			KEY_TOTAL: totals[source],
			KEY_MAX: maxima[source],
			KEY_HITS: hit_counts[source],
			KEY_DPS: totals[source] / span if span > 0.0 else 0.0,
		}
		result.append(row)
	result.sort_custom(_by_total_desc)
	return result


static func _by_total_desc(a: Dictionary, b: Dictionary) -> bool:
	if float(a[KEY_TOTAL]) == float(b[KEY_TOTAL]):
		return str(a[KEY_MONSTER]) + str(a[KEY_ABILITY]) < str(b[KEY_MONSTER]) + str(b[KEY_ABILITY])
	return float(a[KEY_TOTAL]) > float(b[KEY_TOTAL])


## 接觸傷害的來源 ID（EnemyManager.step_hit_types → 同索引的來源 ID）。
func contact_sources(type_indices: PackedInt32Array) -> PackedInt32Array:
	var result: PackedInt32Array = []
	if type_indices.is_empty():
		return result
	result.resize(type_indices.size())
	for k: int in type_indices.size():
		result[k] = contact_source(type_indices[k])
	return result
