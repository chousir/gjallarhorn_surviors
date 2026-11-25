class_name MonsterAbilities
extends RefCounted
## 怪物技能庫（data/monsters/abilities.json）與怪物欄位的展開。純資料，不呼叫 push_error：
## 問題累積在 problems，由 DataLoader 回報（測試直接看清單）。
##
## 怪物的 move、skills、traits 每一項可以寫 id、中文名（name），或 {"id": …, 參數: 值} 覆寫預設值。
## 展開後：move 是一個物件、skills 與 traits 是物件陣列，每個物件 = {"id": …} + 全部參數（預設值
## 合併覆寫）。特性另外寫成其他程式讀的欄位：heavy → knockback_immune、cc_resistance；
## swarm → group_size、group_spread。沒有 heavy 的怪 cc_resistance = 0、knockback_immune = false。

const KIND_MOVE: String = "move"
const KIND_SKILL: String = "skill"
const KIND_TRAIT: String = "trait"
const DEFAULT_MOVE: String = "chase"
## 一隻怪最多幾個技能（EnemyAbilities 每隻怪的技能格數）。
const MAX_SKILLS: int = 4
## 預警招式（MonsterCast 執行）。頭目由 BossController 輪流放招，只能用這些。
const CAST_SKILLS: PackedStringArray = [
	"slam", "cone", "line_charge", "pounce", "summon", "barrage", "volley"
]
const TRAIT_HEAVY: String = "heavy"
const TRAIT_SWARM: String = "swarm"
const SUMMON: String = "summon"
const SLAM: String = "slam"
const SLAM_TARGETS: PackedStringArray = ["self", "player"]
## 改版前的欄位：寫在怪物上代表資料沒跟著改（現在寫在 move、skills、traits）。
const LEGACY_KEYS: PackedStringArray = [
	"behavior",
	"attacks",
	"charge_range",
	"charge_windup",
	"charge_time",
	"charge_speed_multiplier",
	"charge_cooldown",
	"hop_time",
	"hop_pause",
	"hop_speed_multiplier",
	"keep_distance",
	"retreat_distance",
	"projectile_speed",
	"projectile_radius",
	"flank_distance",
	"flank_angle_deg",
	"group_size",
	"group_spread",
	"cc_resistance",
	"knockback_immune",
]

## 累積的問題（每筆一行，開頭是怪物或技能的 ID）。
var problems: PackedStringArray = []
## id 與中文名 → 技能庫的一項。
var _by_key: Dictionary[String, Dictionary] = {}


## entries：abilities.json 的 abilities 清單。
func _init(entries: Array) -> void:
	for value: Variant in entries:
		var entry: Dictionary = value if value is Dictionary else {}
		var ability_id: String = str(entry.get("id", ""))
		if not [KIND_MOVE, KIND_SKILL, KIND_TRAIT].has(str(entry.get("kind", ""))):
			problems.append("%s: kind must be move, skill or trait" % ability_id)
		if not entry.get("params", {}) is Dictionary:
			problems.append("%s: params must be an object" % ability_id)
			continue
		for key: String in [ability_id, str(entry.get("name", ""))]:
			if key.is_empty():
				problems.append("%s: id and name are required" % ability_id)
			elif _by_key.has(key):
				problems.append("%s: duplicate id or name" % key)
			else:
				_by_key[key] = entry


## 依 id 或中文名查技能庫；找不到時回傳空物件。
func find(key: String) -> Dictionary:
	return _by_key.get(key, {})


## 展開一隻怪（回傳複本，原本的不動）。monster_ids：所有怪物 ID（召喚目標要在裡面）。
func resolve(monster: Dictionary, monster_ids: Dictionary) -> Dictionary:
	var where: String = str(monster.get("id", ""))
	var result: Dictionary = monster.duplicate(true)
	for key: String in LEGACY_KEYS:
		if monster.has(key):
			problems.append("%s: old field %s (use move, skills, traits)" % [where, key])
	# 沒寫 move 就是追擊（不必查技能庫）。
	result["move"] = (
		_entry(monster["move"], KIND_MOVE, where) if monster.has("move") else {"id": DEFAULT_MOVE}
	)
	result["skills"] = _entries(monster.get("skills", []), KIND_SKILL, where)
	result["traits"] = _entries(monster.get("traits", []), KIND_TRAIT, where)
	_apply_traits(result)
	_check_skills(result, monster_ids, where)
	return result


## 在已展開的怪物上再加技能（壓力測試用），回傳複本。
func add_skills(monster: Dictionary, skills: Array, monster_ids: Dictionary) -> Dictionary:
	var where: String = str(monster.get("id", ""))
	var result: Dictionary = monster.duplicate(true)
	var list: Array = result.get("skills", [])
	list.append_array(_entries(skills, KIND_SKILL, where))
	result["skills"] = list
	_check_skills(result, monster_ids, where)
	return result


func _entries(raw: Variant, kind: String, where: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not raw is Array:
		problems.append("%s: %s must be a list" % [where, kind])
		return result
	for value: Variant in raw:
		var entry: Dictionary = _entry(value, kind, where)
		if not entry.is_empty():
			result.append(entry)
	return result


## 一項：id 或中文名，或 {"id": …, 覆寫的參數}。
func _entry(raw: Variant, kind: String, where: String) -> Dictionary:
	var overrides: Dictionary = raw if raw is Dictionary else {}
	var key: String = str(overrides.get("id", "")) if raw is Dictionary else str(raw)
	var ability: Dictionary = find(key)
	if ability.is_empty():
		problems.append("%s: unknown ability %s" % [where, key])
		return {}
	if str(ability.get("kind", "")) != kind:
		problems.append("%s: %s is not a %s" % [where, key, kind])
		return {}
	var params: Dictionary = ability.get("params", {})
	var result: Dictionary = {"id": str(ability.get("id", ""))}
	result.merge(params.duplicate(true))
	for param: Variant in overrides:
		if str(param) == "id":
			continue
		if not params.has(param):
			problems.append("%s: %s has no parameter %s" % [where, result["id"], param])
		elif typeof(overrides[param]) != typeof(params[param]):
			problems.append("%s: %s.%s has the wrong type" % [where, result["id"], param])
		else:
			result[param] = overrides[param]
	return result


## 特性寫成其他程式讀的欄位。
static func _apply_traits(monster: Dictionary) -> void:
	monster["cc_resistance"] = 0.0
	monster["knockback_immune"] = false
	for entry: Dictionary in monster["traits"]:
		match str(entry["id"]):
			TRAIT_HEAVY:
				monster["cc_resistance"] = float(entry.get("cc_resistance", 0.0))
				monster["knockback_immune"] = true
			TRAIT_SWARM:
				monster["group_size"] = int(entry.get("group_size", 1))
				monster["group_spread"] = float(entry.get("group_spread", 0.0))


func _check_skills(monster: Dictionary, monster_ids: Dictionary, where: String) -> void:
	var skills: Array = monster.get("skills", [])
	if skills.size() > MAX_SKILLS:
		problems.append("%s: at most %d skills" % [where, MAX_SKILLS])
	var boss: bool = str(monster.get("rank", "normal")) != "normal"
	if boss and skills.is_empty():
		problems.append("%s: a boss needs at least one skill" % where)
	for entry: Dictionary in skills:
		var skill_id: String = str(entry["id"])
		if boss and not CAST_SKILLS.has(skill_id):
			problems.append("%s: a boss can only use %s" % [where, ", ".join(CAST_SKILLS)])
		if skill_id == SUMMON and not monster_ids.has(str(entry.get("monster", ""))):
			problems.append("%s: summon target not found: %s" % [where, entry.get("monster", "")])
		if skill_id == SLAM and not SLAM_TARGETS.has(str(entry.get("target", ""))):
			problems.append("%s: slam target must be self or player" % where)
