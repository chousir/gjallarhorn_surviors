class_name PetKeeper
extends RefCounted
## 寵物（S1.10-07、SX-12、docs/design/09-pets.md）：孵化、餵食、配件、進化、遠征後的親密度、
## 效果的數值。不依賴場景樹；帳號檔、角色檔由呼叫端傳入，存檔也由呼叫端負責。
##
## - 寵物屬於帳號（帳號檔 pets：每隻 {id, intimacy, accessory, equipped, evolved}）；每個角色選一隻出戰
##   （角色檔 pet）。讀帳號檔的 pets 一律經過 entries（JSON 讀回來的數字是浮點數，這裡整理型別）。
## - 取得：怪物掉寵物蛋（PetEggs），結算時孵化（hatch_drops）；已經有的不再掉。
## - 親密度只升不降（Formulas.pet_intimacy_after）；階段 Formulas.pet_stage。
## - 配件：到 accessory_stage 才能買；買了可以穿上、卸下。進化：到 evolve_stage 而且穿著配件，不可逆。

const KEY_PETS: String = "pets"
const KEY_MARKS: String = "marks"
## 角色檔：出戰的寵物 ID。
const KEY_ACTIVE: String = "pet"

const KEY_ID: String = "id"
const KEY_INTIMACY: String = "intimacy"
const KEY_ACCESSORY: String = "accessory"
const KEY_EQUIPPED: String = "equipped"
const KEY_EVOLVED: String = "evolved"

## 寵物蛋（GearDropField 的掉落物）：{kind: KIND_EGG, pet: 寵物 ID}。
const KIND_EGG: String = "pet_egg"
const KEY_PET: String = "pet"

## 效果種類（pets.json 的 effect.kind／accessory_effect.kind）。
const EFFECT_STAT: String = "stat"
const EFFECT_BITE: String = "bite"
const EFFECT_BITE_STATUS: String = "bite_status"
const EFFECT_SWEEP: String = "sweep"
const EFFECT_THUNDER: String = "thunder"

## 數值修正的來源：SOURCE_PREFIX + 寵物 ID。
const SOURCE_PREFIX: String = "pet:"

## 操作的檢查結果；不是 OK 時，翻譯表的說明是 UI_PET_DENY_<大寫>。
const OK: String = ""
const DENY_UNKNOWN: String = "unknown"
const DENY_NOT_OWNED: String = "not_owned"
const DENY_MAX: String = "max"
const DENY_MARKS: String = "marks"
const DENY_STAGE: String = "stage"
const DENY_HAS_ACCESSORY: String = "has_accessory"
const DENY_NO_ACCESSORY: String = "no_accessory"
const DENY_EVOLVED: String = "evolved"

## 階段（0～3）。
const STAGE_COUNT: int = 4

## pets.json 的 rules。
var rules: Dictionary = {}
## pets.json 的 pets（順序就是介面的順序）。
var definitions: Array[Dictionary] = []
## 各階段的起點。
var thresholds: PackedInt32Array = []
var _index_of: Dictionary[String, int] = {}


func _init(data: Dictionary = {}) -> void:
	var found: Variant = data.get("rules", {})
	rules = found if found is Dictionary else {}
	for value: Variant in rules.get("stage_thresholds", []):
		thresholds.append(int(value))
	for value: Variant in data.get(KEY_PETS, []):
		if value is Dictionary:
			_index_of[str((value as Dictionary).get(KEY_ID, ""))] = definitions.size()
			definitions.append(value)


static func from_game_data() -> PetKeeper:
	return PetKeeper.new(GameData.pets)


func ids() -> PackedStringArray:
	var result: PackedStringArray = []
	for definition: Dictionary in definitions:
		result.append(str(definition.get(KEY_ID, "")))
	return result


func definition(id: String) -> Dictionary:
	var index: int = int(_index_of.get(id, -1))
	return definitions[index] if index >= 0 else {}


func rule(key: String) -> float:
	return float(rules.get(key, 0.0))


# ---- 帳號檔 ----


## 帳號檔的寵物清單（整理型別後寫回；回傳的就是帳號檔裡的陣列，可以直接改）。
static func entries(account: Dictionary) -> Array:
	var list: Array = []
	var raw: Variant = account.get(KEY_PETS, [])
	if raw is Array:
		for value: Variant in raw:
			if value is Dictionary and not str((value as Dictionary).get(KEY_ID, "")).is_empty():
				list.append(_normalized(value))
	account[KEY_PETS] = list
	return list


## 某隻寵物在帳號檔的那一筆（沒有時空字典）。
static func entry(account: Dictionary, id: String) -> Dictionary:
	for value: Dictionary in entries(account):
		if str(value[KEY_ID]) == id:
			return value
	return {}


static func owns(account: Dictionary, id: String) -> bool:
	return not entry(account, id).is_empty()


static func owned_ids(account: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for value: Dictionary in entries(account):
		result.append(str(value[KEY_ID]))
	return result


## 角色出戰的寵物（沒選、或帳號沒有這隻時空字串）。
static func active_of(character: Dictionary, account: Dictionary) -> String:
	var id: String = str(character.get(KEY_ACTIVE, ""))
	return id if not id.is_empty() and owns(account, id) else ""


## 選出戰的寵物（空字串 = 不帶）。
static func set_active(character: Dictionary, id: String) -> void:
	character[KEY_ACTIVE] = id


static func _normalized(value: Dictionary) -> Dictionary:
	value[KEY_ID] = str(value.get(KEY_ID, ""))
	value[KEY_INTIMACY] = maxi(0, int(value.get(KEY_INTIMACY, 0)))
	value[KEY_ACCESSORY] = bool(value.get(KEY_ACCESSORY, false))
	value[KEY_EQUIPPED] = bool(value.get(KEY_EQUIPPED, false)) and bool(value[KEY_ACCESSORY])
	value[KEY_EVOLVED] = bool(value.get(KEY_EVOLVED, false))
	return value


# ---- 規則 ----


## 孵化：帳號多一隻（親密度 0）。不認識或已經有時 false。
func hatch(account: Dictionary, id: String) -> bool:
	if definition(id).is_empty() or owns(account, id):
		return false
	(
		entries(account)
		. append(
			{
				KEY_ID: id,
				KEY_INTIMACY: 0,
				KEY_ACCESSORY: false,
				KEY_EQUIPPED: false,
				KEY_EVOLVED: false,
			}
		)
	)
	return true


## 結算：一局撿到的掉落物裡的寵物蛋全部孵化，回傳孵出來的寵物 ID。
func hatch_drops(account: Dictionary, drop_list: Array[Dictionary]) -> PackedStringArray:
	var hatched: PackedStringArray = []
	for drop: Dictionary in drop_list:
		if str(drop.get(GearDrops.KEY_KIND, "")) != KIND_EGG:
			continue
		var id: String = str(drop.get(KEY_PET, ""))
		if hatch(account, id):
			hatched.append(id)
	return hatched


func stage_of(pet: Dictionary) -> int:
	return Formulas.pet_stage(int(pet.get(KEY_INTIMACY, 0)), thresholds)


## 下一個階段的起點（已是最後一個階段時回傳上限）。
func next_threshold(pet: Dictionary) -> int:
	var stage: int = stage_of(pet)
	if stage + 1 < thresholds.size():
		return thresholds[stage + 1]
	return int(rule("max_intimacy"))


func check_feed(account: Dictionary, id: String) -> String:
	var pet: Dictionary = entry(account, id)
	if pet.is_empty():
		return DENY_NOT_OWNED
	if int(pet[KEY_INTIMACY]) >= int(rule("max_intimacy")):
		return DENY_MAX
	if int(account.get(KEY_MARKS, 0)) < int(rule("feed_cost")):
		return DENY_MARKS
	return OK


## 餵食：扣盟約印記、加親密度。回傳 OK 或 DENY_*（失敗時不改帳號檔）。
func feed(account: Dictionary, id: String) -> String:
	var reason: String = check_feed(account, id)
	if reason != OK:
		return reason
	account[KEY_MARKS] = int(account.get(KEY_MARKS, 0)) - int(rule("feed_cost"))
	_gain(entry(account, id), int(rule("feed_intimacy")))
	return OK


func check_accessory(account: Dictionary, id: String) -> String:
	var pet: Dictionary = entry(account, id)
	if pet.is_empty():
		return DENY_NOT_OWNED
	if bool(pet[KEY_ACCESSORY]):
		return DENY_HAS_ACCESSORY
	if stage_of(pet) < int(rule("accessory_stage")):
		return DENY_STAGE
	if int(account.get(KEY_MARKS, 0)) < int(rule("accessory_cost")):
		return DENY_MARKS
	return OK


## 買配件（買了直接穿上）。
func buy_accessory(account: Dictionary, id: String) -> String:
	var reason: String = check_accessory(account, id)
	if reason != OK:
		return reason
	account[KEY_MARKS] = int(account.get(KEY_MARKS, 0)) - int(rule("accessory_cost"))
	var pet: Dictionary = entry(account, id)
	pet[KEY_ACCESSORY] = true
	pet[KEY_EQUIPPED] = true
	return OK


## 穿上或卸下配件（沒有配件時 DENY_NO_ACCESSORY）。
static func set_equipped(account: Dictionary, id: String, on: bool) -> String:
	var pet: Dictionary = entry(account, id)
	if pet.is_empty():
		return DENY_NOT_OWNED
	if not bool(pet[KEY_ACCESSORY]):
		return DENY_NO_ACCESSORY
	pet[KEY_EQUIPPED] = on
	return OK


func check_evolve(account: Dictionary, id: String) -> String:
	var pet: Dictionary = entry(account, id)
	if pet.is_empty():
		return DENY_NOT_OWNED
	if bool(pet[KEY_EVOLVED]):
		return DENY_EVOLVED
	if stage_of(pet) < int(rule("evolve_stage")):
		return DENY_STAGE
	if not bool(pet[KEY_EQUIPPED]):
		return DENY_NO_ACCESSORY
	if int(account.get(KEY_MARKS, 0)) < int(rule("evolve_cost")):
		return DENY_MARKS
	return OK


## 進化（不可逆）。
func evolve(account: Dictionary, id: String) -> String:
	var reason: String = check_evolve(account, id)
	if reason != OK:
		return reason
	account[KEY_MARKS] = int(account.get(KEY_MARKS, 0)) - int(rule("evolve_cost"))
	entry(account, id)[KEY_EVOLVED] = true
	return OK


## 遠征結算：出戰的寵物加親密度（通關 clear_intimacy，其他 run_intimacy）。回傳實際加了多少
## （沒有出戰寵物、或已經滿了時 0）。
func grant_expedition(account: Dictionary, id: String, cleared: bool) -> int:
	var pet: Dictionary = entry(account, id)
	if pet.is_empty():
		return 0
	return _gain(pet, int(rule("clear_intimacy" if cleared else "run_intimacy")))


func _gain(pet: Dictionary, amount: int) -> int:
	var before: int = int(pet[KEY_INTIMACY])
	pet[KEY_INTIMACY] = Formulas.pet_intimacy_after(before, amount, int(rule("max_intimacy")))
	return int(pet[KEY_INTIMACY]) - before


# ---- 效果 ----


static func accessory_active(pet: Dictionary) -> bool:
	return bool(pet.get(KEY_ACCESSORY, false)) and bool(pet.get(KEY_EQUIPPED, false))


## 基本效果在這個階段（含進化倍率）的數值。
func effect_value(pet: Dictionary) -> float:
	var effect: Dictionary = definition(str(pet.get(KEY_ID, ""))).get("effect", {})
	var values: PackedFloat32Array = []
	for value: Variant in effect.get("values", []):
		values.append(float(value))
	return Formulas.pet_effect_value(
		values, stage_of(pet), bool(pet.get(KEY_EVOLVED, false)), rule("evolved_multiplier")
	)


## 配件效果的某個參數（進化後用 evolved_<鍵>，沒有時用原本的）。
static func accessory_param(definition_data: Dictionary, pet: Dictionary, key: String) -> float:
	var effect: Dictionary = definition_data.get("accessory_effect", {})
	if bool(pet.get(KEY_EVOLVED, false)) and effect.has("evolved_" + key):
		return float(effect["evolved_" + key])
	return float(effect.get(key, 0.0))


## 數值類效果（基本效果與配件效果中 kind = stat 的）的修正，來源 pet:<ID>。這些數值都是「各來源相加」的比例
## （hp_pct、pickup_radius、silver_gain、discovery），所以用 FLAT。
func stat_modifiers(pet: Dictionary) -> Array[Modifier]:
	var result: Array[Modifier] = []
	var id: String = str(pet.get(KEY_ID, ""))
	var data: Dictionary = definition(id)
	var source: String = SOURCE_PREFIX + id
	var effect: Dictionary = data.get("effect", {})
	if str(effect.get("kind", "")) == EFFECT_STAT:
		result.append(
			Modifier.flat(
				StringName(str(effect.get("stat", ""))),
				effect_value(pet),
				source,
				Modifier.SourceKind.PET
			)
		)
	var accessory: Dictionary = data.get("accessory_effect", {})
	if accessory_active(pet) and str(accessory.get("kind", "")) == EFFECT_STAT:
		result.append(
			Modifier.flat(
				StringName(str(accessory.get("stat", ""))),
				accessory_param(data, pet, "value"),
				source,
				Modifier.SourceKind.PET
			)
		)
	return result


# ---- 顯示 ----


## 名稱的翻譯 ID（進化後用進化形態）：PET_<去掉 pet_ 的大寫>_NAME。
func name_key(pet_id: String, evolved: bool = false) -> String:
	if evolved:
		return id_name_key(str(definition(pet_id).get("evolved_id", pet_id)))
	return id_name_key(pet_id)


static func id_name_key(id: String) -> String:
	return "PET_%s_NAME" % id.trim_prefix("pet_").to_upper()


## 配件名稱的翻譯 ID：ACC_<去掉 acc_ 的大寫>_NAME。
func accessory_key(pet_id: String) -> String:
	var id: String = str(definition(pet_id).get("accessory_id", ""))
	return "ACC_%s_NAME" % id.trim_prefix("acc_").to_upper()


## 寵物蛋的來源（怪物 ID → 機率）。
func egg_sources(pet_id: String) -> Dictionary:
	var sources: Variant = definition(pet_id).get("egg_sources", {})
	return sources if sources is Dictionary else {}


## 帳號打倒過這隻來源怪（成就的 records 有 slain:<怪物 ID>，遠征結算時寫入）。只讀，不在帳號檔
## 建立 records。
static func source_known(account: Dictionary, monster_id: String) -> bool:
	var records: Variant = account.get(Achievements.KEY_RECORDS, {})
	if not records is Dictionary:
		return false
	return int((records as Dictionary).get(Achievements.SLAIN_PREFIX + monster_id, 0)) > 0
