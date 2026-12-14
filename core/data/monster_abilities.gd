class_name MonsterAbilities
extends RefCounted
## 怪物技能庫（data/monsters/abilities.json）與怪物欄位的展開。純資料，不呼叫 push_error：
## 問題累積在 problems，由 DataLoader 回報（測試直接看清單）。
##
## 怪物的 move、skills、traits 每一項可以寫 id、中文名（name），或 {"id": …, 參數: 值} 覆寫預設值。
## 展開後：move 是一個物件、skills 與 traits 是物件陣列，每個物件 = {"id": …} + 全部參數（預設值
## 合併覆寫）。特性另外寫成其他程式讀的欄位：heavy → knockback_immune、cc_resistance；
## swarm → group_size、group_spread；armored → damage_taken（受到的傷害倍率 = 1 − reduction）；
## stealth → stealth_reveal、stealth_time；burning_remains → death_pool（死後留下的火）；
## mud_death_pool → slow_pool（死後留下的緩速泥坑，MudPools）；
## puddle_haste → puddle_haste（在水坑裡的移速倍率）；fog_veil → fog_veil（在霧裡的移速倍率）。
## 沒有 heavy 的怪 cc_resistance = 0、knockback_immune = false；沒有 armored 的 damage_taken = 1；
## 沒有 puddle_haste、fog_veil 的怪沒有這兩個欄位。
## fog、carts（BOSS_ONLY_SKILLS）只有頭目與災主能用：一般怪不檢查地圖上有沒有霧與軌道。
##
## 預警招式（CAST_SKILLS）另外可以寫技能庫沒有的 CAST_EXTRA_PARAMS（屬性、命中狀態、追蹤、權重、連招），
## range 可以寫成 [最小, 最大]（展開成 min_range 與 range）。招式沒寫 element 就是無屬性、沒寫 status
## 就不給異常狀態（不繼承怪物的屬性；SX-38）。
## 頭目與災主：沒有自己寫 range、cooldown 的招不套技能庫的預設值（那是給一般怪的），
## 展開後沒有這兩個欄位 = 不限距離、沒有自己的冷卻（BossController）。
## phases 的每一段的 skills 照同樣規則展開。
## 連續技（sequences，頭目與災主；寫在怪物上 = 登場時的招式表，寫在 phases 的一段裡 = 那一段）：
## {"id", "weight"（預設 1）, "cooldown"（預設 0）, "range"（[最小, 最大]，沒寫照第一步的招）, "steps"}，
## steps 至少兩步，每步 {"skill": 同一張招式表裡招式的 tag 或 id, "at": SEQUENCE_AT 之一（可省略）,
## "delay": 秒（第一步不寫）}。展開後每步多一個 index（那一招在招式表的位置）；同一張表有兩個同 id
## 的招時要用 tag 指定。at 只能寫在 AT_SKILLS 的招上，end 不能寫在第一步。

const KIND_MOVE: String = "move"
const KIND_SKILL: String = "skill"
const KIND_TRAIT: String = "trait"
const DEFAULT_MOVE: String = "chase"
## 一般怪最多幾個技能（EnemyAbilities 每隻怪的技能格數；頭目不佔技能格，不限）。
const MAX_SKILLS: int = 4
## 預警招式（MonsterCast 執行）。頭目由 BossController 輪流放招，只能用這些。
const CAST_SKILLS: PackedStringArray = [
	"slam",
	"cone",
	"line_charge",
	"pounce",
	"summon",
	"barrage",
	"volley",
	"rockfall",
	"pool",
	"blink",
	"fog",
	"carts"
]
## 只有頭目與災主能用的預警招式（要看地圖有沒有霧、軌道，BossController 放不了就不選）。
const BOSS_ONLY_SKILLS: PackedStringArray = ["fog", "carts"]
const TRAIT_HEAVY: String = "heavy"
const TRAIT_SWARM: String = "swarm"
const TRAIT_ARMORED: String = "armored"
const TRAIT_STEALTH: String = "stealth"
const TRAIT_BURNING: String = "burning_remains"
const TRAIT_MUD_POOL: String = "mud_death_pool"
const TRAIT_PUDDLE_HASTE: String = "puddle_haste"
const TRAIT_FOG_VEIL: String = "fog_veil"
## 不受控：免疫擊退、凍結、暈眩（緩速照吃）。計次：命中次數制（EnemyManager 檔頭）。
const TRAIT_UNSTOPPABLE: String = "unstoppable"
const TRAIT_HIT_COUNT: String = "hit_count"
const KEY_HARD_CC_IMMUNE: String = "hard_cc_immune"
const KEY_HIT_COUNT: String = "hit_count"
const KEY_HIT_INTERVAL: String = "hit_interval"
## 事件怪（EventDirector 依規則生成，M-47.3）的 ID 前綴：不必有技能（由事件下移動指令）。
const EVENT_PREFIX: String = "evt_"
## 展開後的欄位：受到的傷害倍率、隱形的現身距離與最長秒數、死後留下的火與泥坑、
## 在水坑裡與在霧裡的移速倍率。
const KEY_DAMAGE_TAKEN: String = "damage_taken"
const KEY_STEALTH_REVEAL: String = "stealth_reveal"
const KEY_STEALTH_TIME: String = "stealth_time"
const KEY_DEATH_POOL: String = "death_pool"
const KEY_SLOW_POOL: String = "slow_pool"
const KEY_PUDDLE_HASTE: String = "puddle_haste"
const KEY_FOG_VEIL: String = "fog_veil"
const SUMMON: String = "summon"
const SLAM: String = "slam"
const SLAM_TARGETS: PackedStringArray = ["self", "player"]
## 預警招式可以寫、技能庫裡沒有的參數與型別。
const CAST_EXTRA_PARAMS: Dictionary = {
	"tag": TYPE_STRING,
	"element": TYPE_STRING,
	"status": TYPE_STRING,
	"track": TYPE_FLOAT,
	"weight": TYPE_FLOAT,
	"combo": TYPE_DICTIONARY
}
const RANGE: String = "range"
const MIN_RANGE: String = "min_range"
## 頭目沒寫時不套技能庫預設值的參數。
const BOSS_OWN_PARAMS: PackedStringArray = ["range", "cooldown"]
const RANKS_BIG: PackedStringArray = ["miniboss", "boss"]
const SEQUENCES: String = "sequences"
## 連續技一步的施放位置：self 頭目當下的位置、end 上一步的終點、player 玩家（BossController）。
const AT_SELF: String = "self"
const AT_END: String = "end"
const AT_PLAYER: String = "player"
const SEQUENCE_AT: PackedStringArray = ["self", "end", "player"]
## 可以寫 at 的招（有一個能放在別處的圓心）。
const AT_SKILLS: PackedStringArray = ["slam", "pounce", "rockfall", "pool"]
const SEQUENCE_KEYS: PackedStringArray = ["id", "weight", "cooldown", "range", "steps"]
const STEP_KEYS: PackedStringArray = ["skill", "at", "delay"]
## 一個連續技至少幾步。
const MIN_STEPS: int = 2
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
	var big: bool = RANKS_BIG.has(str(monster.get("rank", "normal")))
	result["skills"] = _entries(monster.get("skills", []), KIND_SKILL, where, big)
	result["traits"] = _entries(monster.get("traits", []), KIND_TRAIT, where)
	_apply_traits(result)
	_check_skills(result, result["skills"], monster_ids, where)
	if monster.has(SEQUENCES):
		result[SEQUENCES] = _sequences(monster[SEQUENCES], result["skills"], where, big)
	if monster.has("phases"):
		result["phases"] = _phases(monster, monster_ids, where, big)
	return result


## 在已展開的怪物上再加技能（壓力測試用），回傳複本。
func add_skills(monster: Dictionary, skills: Array, monster_ids: Dictionary) -> Dictionary:
	var where: String = str(monster.get("id", ""))
	var result: Dictionary = monster.duplicate(true)
	var list: Array = result.get("skills", [])
	list.append_array(_entries(skills, KIND_SKILL, where))
	result["skills"] = list
	_check_skills(result, list, monster_ids, where)
	return result


## 頭目的階段：[{"hp_below": 0～1, "skills": [...], "tempo": > 0, "banner": 翻譯鍵（可省略）}]，
## 依 hp_below 由大到小排好。
func _phases(
	monster: Dictionary, monster_ids: Dictionary, where: String, big: bool
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw: Variant = monster["phases"]
	if not big or not raw is Array:
		problems.append("%s: phases must be a list on a boss" % where)
		return result
	for value: Variant in raw:
		var phase: Dictionary = (value as Dictionary).duplicate(true) if value is Dictionary else {}
		var below: float = float(phase.get("hp_below", 0.0))
		if below <= 0.0 or below >= 1.0:
			problems.append("%s: phase hp_below must be between 0 and 1" % where)
		if float(phase.get("tempo", 1.0)) <= 0.0:
			problems.append("%s: phase tempo must be positive" % where)
		phase["skills"] = _entries(phase.get("skills", []), KIND_SKILL, where, big)
		_check_skills(monster, phase["skills"], monster_ids, where)
		if phase.has(SEQUENCES):
			phase[SEQUENCES] = _sequences(phase[SEQUENCES], phase["skills"], where, big)
		result.append(phase)
	result.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return a["hp_below"] > b["hp_below"]
	)
	return result


## 一張招式表的連續技：檢查欄位，每步加上招式在 skills 的位置（index）；有問題的連續技不收。
func _sequences(raw: Variant, skills: Array, where: String, big: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not big or not raw is Array:
		problems.append("%s: sequences must be a list on a boss" % where)
		return result
	var seen: Dictionary[String, bool] = {}
	for value: Variant in raw:
		var entry: Dictionary = (value as Dictionary).duplicate(true) if value is Dictionary else {}
		var name: String = "%s sequence %s" % [where, entry.get("id", "?")]
		var count: int = problems.size()
		var sequence_id: String = str(entry.get("id", ""))
		if sequence_id.is_empty() or seen.has(sequence_id):
			problems.append("%s: sequence id is required and unique" % name)
		seen[sequence_id] = true
		for key: Variant in entry:
			if not SEQUENCE_KEYS.has(str(key)):
				problems.append("%s: unknown field %s" % [name, key])
		if float(entry.get("weight", 1.0)) <= 0.0 or float(entry.get("cooldown", 0.0)) < 0.0:
			problems.append("%s: weight must be positive, cooldown not negative" % name)
		var steps: Array = entry.get("steps", []) if entry.get("steps", []) is Array else []
		if steps.size() < MIN_STEPS:
			problems.append("%s: needs at least %d steps" % [name, MIN_STEPS])
		for k: int in steps.size():
			_resolve_step(steps[k], k, skills, name)
		if problems.size() > count:
			continue
		var first: Dictionary = skills[int(steps[0]["index"])]
		if entry.has(RANGE):
			var band: Array = entry[RANGE] if entry[RANGE] is Array else []
			if band.size() != 2 or float(band[0]) < 0.0 or float(band[1]) < float(band[0]):
				problems.append("%s: range must be [min, max]" % name)
				continue
			entry[MIN_RANGE] = float(band[0])
			entry[RANGE] = float(band[1])
		else:
			entry[MIN_RANGE] = float(first.get(MIN_RANGE, 0.0))
			if first.has(RANGE):
				entry[RANGE] = float(first[RANGE])
		result.append(entry)
	return result


## 連續技的一步：找招式（tag 優先，再找 id；id 重複時要用 tag）、檢查 at 與 delay，寫入 index。
func _resolve_step(value: Variant, k: int, skills: Array, name: String) -> void:
	if not value is Dictionary:
		problems.append("%s: step %d must be an object" % [name, k])
		return
	var step: Dictionary = value
	for key: Variant in step:
		if not STEP_KEYS.has(str(key)):
			problems.append("%s: step %d unknown field %s" % [name, k, key])
	var wanted: String = str(step.get("skill", ""))
	var by_tag: PackedInt32Array = []
	var by_id: PackedInt32Array = []
	for i: int in skills.size():
		var skill: Dictionary = skills[i]
		if str(skill.get("tag", "")) == wanted:
			by_tag.append(i)
		if str(skill.get("id", "")) == wanted:
			by_id.append(i)
	var found: PackedInt32Array = by_tag if not by_tag.is_empty() else by_id
	if found.size() != 1:
		problems.append(
			(
				"%s: step %d skill %s %s"
				% [
					name,
					k,
					wanted,
					"not in this table" if found.is_empty() else "is ambiguous (use tag)"
				]
			)
		)
		return
	step["index"] = found[0]
	var kind: String = str((skills[found[0]] as Dictionary).get("id", ""))
	var at: String = str(step.get("at", ""))
	if step.has("at") and not SEQUENCE_AT.has(at):
		problems.append("%s: step %d at must be one of %s" % [name, k, ", ".join(SEQUENCE_AT)])
	elif step.has("at") and not AT_SKILLS.has(kind):
		problems.append("%s: step %d at only works on %s" % [name, k, ", ".join(AT_SKILLS)])
	elif k == 0 and at == AT_END:
		problems.append("%s: the first step has no previous end" % name)
	var delay: Variant = step.get("delay", 0.0)
	if not (delay is float or delay is int) or float(delay) < 0.0:
		problems.append("%s: step %d delay must be a number >= 0" % [name, k])
	elif k == 0 and float(delay) > 0.0:
		problems.append("%s: the first step has no delay" % name)


## big：頭目（BOSS_OWN_PARAMS 沒寫就不套預設值）。
func _entries(raw: Variant, kind: String, where: String, big: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not raw is Array:
		problems.append("%s: %s must be a list" % [where, kind])
		return result
	for value: Variant in raw:
		var entry: Dictionary = _entry(value, kind, where)
		if entry.is_empty():
			continue
		if CAST_SKILLS.has(str(entry["id"])):
			var written: Dictionary = value if value is Dictionary else {}
			if big:
				for param: String in BOSS_OWN_PARAMS:
					if not written.has(param):
						entry.erase(param)
						if param == RANGE:
							entry.erase(MIN_RANGE)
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
		var cast: bool = CAST_SKILLS.has(str(result["id"]))
		if cast and CAST_EXTRA_PARAMS.has(param):
			if typeof(overrides[param]) != int(CAST_EXTRA_PARAMS[param]):
				problems.append("%s: %s.%s has the wrong type" % [where, result["id"], param])
			else:
				result[param] = overrides[param]
			continue
		if cast and str(param) == RANGE and overrides[param] is Array:
			var band: Array = overrides[param]
			if band.size() != 2 or float(band[0]) < 0.0 or float(band[1]) < float(band[0]):
				problems.append("%s: %s.range must be [min, max]" % [where, result["id"]])
			else:
				result[MIN_RANGE] = float(band[0])
				result[RANGE] = float(band[1])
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
	monster[KEY_HARD_CC_IMMUNE] = false
	monster[KEY_DAMAGE_TAKEN] = 1.0
	for entry: Dictionary in monster["traits"]:
		match str(entry["id"]):
			TRAIT_HEAVY:
				monster["cc_resistance"] = float(entry.get("cc_resistance", 0.0))
				monster["knockback_immune"] = true
			TRAIT_SWARM:
				monster["group_size"] = int(entry.get("group_size", 1))
				monster["group_spread"] = float(entry.get("group_spread", 0.0))
			TRAIT_ARMORED:
				monster[KEY_DAMAGE_TAKEN] = (
					1.0 - clampf(float(entry.get("reduction", 0.0)), 0.0, 1.0)
				)
			TRAIT_STEALTH:
				monster[KEY_STEALTH_REVEAL] = maxf(0.0, float(entry.get("reveal_distance", 0.0)))
				monster[KEY_STEALTH_TIME] = maxf(0.0, float(entry.get("max_time", 0.0)))
			TRAIT_BURNING:
				var pool: Dictionary = entry.duplicate()
				pool.erase("id")
				monster[KEY_DEATH_POOL] = pool
			TRAIT_MUD_POOL:
				var mud: Dictionary = entry.duplicate()
				mud.erase("id")
				monster[KEY_SLOW_POOL] = mud
			TRAIT_PUDDLE_HASTE:
				monster[KEY_PUDDLE_HASTE] = maxf(0.0, float(entry.get("speed_multiplier", 1.0)))
			TRAIT_FOG_VEIL:
				monster[KEY_FOG_VEIL] = maxf(0.0, float(entry.get("speed_multiplier", 1.0)))
			TRAIT_UNSTOPPABLE:
				monster["knockback_immune"] = true
				monster[KEY_HARD_CC_IMMUNE] = true
			TRAIT_HIT_COUNT:
				monster[KEY_HIT_COUNT] = maxi(1, int(entry.get("hits", 1)))
				monster[KEY_HIT_INTERVAL] = maxf(0.0, float(entry.get("interval", 0.0)))


func _check_skills(
	monster: Dictionary, skills: Array, monster_ids: Dictionary, where: String
) -> void:
	var boss: bool = str(monster.get("rank", "normal")) != "normal"
	if not boss and skills.size() > MAX_SKILLS:
		problems.append("%s: at most %d skills" % [where, MAX_SKILLS])
	if boss and skills.is_empty() and not where.begins_with(EVENT_PREFIX):
		problems.append("%s: a boss needs at least one skill" % where)
	for entry: Dictionary in skills:
		var skill_id: String = str(entry["id"])
		if boss and not CAST_SKILLS.has(skill_id):
			problems.append("%s: a boss can only use %s" % [where, ", ".join(CAST_SKILLS)])
		if not boss and BOSS_ONLY_SKILLS.has(skill_id):
			problems.append("%s: %s is for bosses only" % [where, skill_id])
		if skill_id == SUMMON and not monster_ids.has(str(entry.get("monster", ""))):
			problems.append("%s: summon target not found: %s" % [where, entry.get("monster", "")])
		if skill_id == SLAM and not SLAM_TARGETS.has(str(entry.get("target", ""))):
			problems.append("%s: slam target must be self or player" % where)
		if float(entry.get("inner_radius", 0.0)) >= float(entry.get("radius", 1.0)):
			problems.append("%s: %s inner_radius must be below radius" % [where, skill_id])
		if float(entry.get("weight", 1.0)) <= 0.0 or float(entry.get("track", 0.0)) < 0.0:
			problems.append(
				"%s: %s weight must be positive, track not negative" % [where, skill_id]
			)
		var combo: Dictionary = entry.get("combo", {})
		if int(combo.get("repeat", 1)) < 1 or float(combo.get("interval", 0.0)) < 0.0:
			problems.append("%s: %s combo needs repeat >= 1, interval >= 0" % [where, skill_id])
