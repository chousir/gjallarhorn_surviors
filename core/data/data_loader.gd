class_name DataLoader
extends RefCounted
## 讀取資料目錄（預設 res://data）並組成 GameData 的各個欄位。目錄結構與欄位說明在 data/README.md。
##
## 規則：
## - 任何檔案頂層的 balance 物件，每個鍵是一個平衡區段（GameData.get_balance_section 讀）。
## - 同一類拆成好幾個檔的（怪物、卡片、裝備、天賦），各檔的清單接起來，其他鍵合併。
## - 區段名、合併的鍵、清單裡的 ID 重複時以 push_error 回報（測試會失敗），不會安靜地覆蓋。
## 讀不到或格式錯誤時以 push_error 回報，該部分是空的。

const DEFAULT_ROOT: String = "res://data"
const JSON_EXTENSION: String = "json"
const BALANCE_KEY: String = "balance"
## 不讀的子目錄：翻譯表。
const SKIP_DIRS: PackedStringArray = ["strings"]
const MONSTERS_DIR: String = "monsters"
## 怪物檔的分組，依這個順序接起來（一般怪、頭目、災主）。
const MONSTER_GROUPS: PackedStringArray = ["mobs", "minibosses", "bosses"]
## 怪物技能庫（不是怪物清單；怪物的 move、skills、traits 依它展開，見 MonsterAbilities）。
const ABILITIES_PATH: String = "monsters/abilities.json"
const ABILITIES_KEY: String = "abilities"
const CLASSES_DIR: String = "classes"
const SKILLS_DIR: String = "skills"
const EQUIPMENT_DIR: String = "equipment"
const CARDS_DIR: String = "cards"
const TALENTS_DIR: String = "talents"
const MAPS_DIR: String = "world/maps"
const LEVEL_UP_PATH: String = "draft/level_up.json"
const RUN_ITEMS_PATH: String = "draft/run_items.json"
const GODS_PATH: String = "draft/gods.json"
const POTIONS_PATH: String = "economy/potions.json"
const ACHIEVEMENTS_PATH: String = "progression/achievements.json"
const REFINE_PATH: String = "economy/refine.json"
const EXPEDITIONS_PATH: String = "world/expeditions.json"
const HUB_PATH: String = "world/hub.json"
const APPEARANCE_PATH: String = "engine/appearance.json"
const PETS_PATH: String = "pets.json"

var root: String = DEFAULT_ROOT
var balance: Dictionary = {}
var monsters: Array[Dictionary] = []
## abilities.json 的技能庫清單。
var monster_abilities: Array[Dictionary] = []
var classes: Array[Dictionary] = []
## 2 轉職業（job_tier 2）：不放進 classes，選角與遠征才看不到。
var promotions: Array[Dictionary] = []
var passives: Dictionary[String, Dictionary] = {}
var skills: Dictionary[String, Dictionary] = {}
var skill_tags: Dictionary = {}
var affixes: Dictionary = {}
var run_items: Dictionary[String, Dictionary] = {}
var gods: Dictionary[String, Dictionary] = {}
## 限時藥水（economy/potions.json 的 potions）。
var potions: Dictionary[String, Dictionary] = {}
var maps: Dictionary[String, Dictionary] = {}
var appearance: Dictionary = {}
var hub: Dictionary = {}
var expeditions: Dictionary = {}
var equipment_bases: Dictionary = {}
var equipment_affixes: Dictionary = {}
var cards: Dictionary = {}
var ores: Dictionary = {}
var talents: Dictionary = {}
var achievements: Array[Dictionary] = []
var pets: Dictionary = {}

## 路徑 → 檔案內容（每個檔只讀一次）。
var _files: Dictionary[String, Dictionary] = {}


static func load_root(root_path: String = DEFAULT_ROOT) -> DataLoader:
	var loader: DataLoader = DataLoader.new()
	loader.root = root_path
	loader._load_all()
	return loader


func _load_all() -> void:
	for path: String in list_json_files(root, SKIP_DIRS):
		_files[path] = load_json_dictionary(path)
	_load_balance()
	_load_monsters()
	_load_classes()
	_load_skills_and_maps()
	_load_draft()
	var equipment: Dictionary = _merge_dir(EQUIPMENT_DIR, PackedStringArray(["bases"]))
	equipment_bases = {"bases": equipment.get("bases", [])}
	equipment.erase("bases")
	equipment_affixes = equipment
	cards = _merge_dir(CARDS_DIR, PackedStringArray(["cards"]))
	var tree: Dictionary = _merge_dir(TALENTS_DIR, PackedStringArray(["branches", "nodes"]))
	talents = {
		"rules": tree.get("rules", {}),
		"branches": tree.get("branches", []),
		"nodes": tree.get("nodes", []),
	}
	achievements = _list_of(_file(ACHIEVEMENTS_PATH), "achievements", ACHIEVEMENTS_PATH)
	ores = {"ores": _without_balance(_file(REFINE_PATH)).get("ores", [])}
	expeditions = _without_balance(_file(EXPEDITIONS_PATH))
	hub = _entity(HUB_PATH)
	appearance = _entity(APPEARANCE_PATH)
	pets = _entity(PETS_PATH)


func _path(relative: String) -> String:
	return root.path_join(relative)


func _file(relative: String) -> Dictionary:
	var path: String = _path(relative)
	if not _files.has(path):
		push_error("[DataLoader] 找不到資料檔：%s" % path)
		return {}
	return _files[path]


## 檔案整個就是一筆資料（地圖、技能、主城、外觀、寵物），不能放 balance。
func _entity(relative: String) -> Dictionary:
	var data: Dictionary = _file(relative)
	if data.has(BALANCE_KEY):
		push_error("[DataLoader] %s 是單一資料，不能有 balance" % _path(relative))
	return data


func _files_in(relative_dir: String, recursive: bool = false) -> PackedStringArray:
	var prefix: String = _path(relative_dir) + "/"
	var result: PackedStringArray = []
	for path: String in _files:
		if not path.begins_with(prefix):
			continue
		if recursive or not path.trim_prefix(prefix).contains("/"):
			result.append(path)
	result.sort()
	return result


func _load_balance() -> void:
	var owners: Dictionary[String, String] = {}
	for path: String in _files:
		var sections: Variant = _files[path].get(BALANCE_KEY, {})
		if not sections is Dictionary:
			push_error("[DataLoader] %s 的 balance 必須是物件" % path)
			continue
		for section: Variant in sections as Dictionary:
			var key: String = str(section)
			if owners.has(key):
				push_error("[DataLoader] 平衡區段重複：%s（%s、%s）" % [key, owners[key], path])
				continue
			owners[key] = path
			balance[key] = (sections as Dictionary)[section]


func _load_monsters() -> void:
	var raw: Array[Dictionary] = []
	for path: String in _files_in(MONSTERS_DIR):
		if path == _path(ABILITIES_PATH):
			continue
		var data: Dictionary = _without_balance(_files[path])
		for key: Variant in data:
			if not MONSTER_GROUPS.has(str(key)):
				push_error("[DataLoader] %s 有不認得的分組：%s" % [path, key])
		for group: String in MONSTER_GROUPS:
			raw.append_array(_list_of(data, group, path, false))
	_check_unique_ids(raw, MONSTERS_DIR)
	if _files.has(_path(ABILITIES_PATH)):
		monster_abilities = _list_of(_file(ABILITIES_PATH), ABILITIES_KEY, ABILITIES_PATH)
	var abilities: MonsterAbilities = MonsterAbilities.new(monster_abilities)
	var ids: Dictionary = {}
	for monster: Dictionary in raw:
		ids[str(monster.get("id", ""))] = true
	for monster: Dictionary in raw:
		monsters.append(abilities.resolve(monster, ids))
	for problem: String in abilities.problems:
		push_error("[DataLoader] 怪物技能：%s" % problem)


## 職業檔：order（選角的順序）、class（職業資料）、passives（普攻的被動）。
## 沒有 class 的檔只放 balance（例如 player.json）。job_tier 2 的職業放進 promotions。
func _load_classes() -> void:
	var entries: Array[Dictionary] = []
	for path: String in _files_in(CLASSES_DIR):
		var data: Dictionary = _files[path]
		if not data.has("class"):
			continue
		entries.append(data)
	entries.sort_custom(_by_order)
	for data: Dictionary in entries:
		if data["class"] is Dictionary:
			var entry: Dictionary = data["class"]
			var list: Array[Dictionary] = promotions if JobTier.of(entry) > 1 else classes
			list.append(entry)
		for passive: Dictionary in _list_of(data, "passives", CLASSES_DIR, false):
			var passive_id: String = str(passive.get("id", ""))
			if passives.has(passive_id):
				push_error("[DataLoader] 被動 ID 重複：%s" % passive_id)
			passives[passive_id] = passive
	_check_unique_ids(classes + promotions, CLASSES_DIR)


static func _by_order(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("order", 0)) < int(b.get("order", 0))


func _load_skills_and_maps() -> void:
	for path: String in _files_in(SKILLS_DIR, true):
		_add_entity(skills, path, "skills")
	for path: String in _files_in(MAPS_DIR):
		_add_entity(maps, path, "maps")


func _add_entity(target: Dictionary[String, Dictionary], path: String, kind: String) -> void:
	var data: Dictionary = _files[path]
	var entity_id: String = str(data.get("id", ""))
	if entity_id.is_empty():
		push_error("[DataLoader] %s 的檔缺少 id：%s" % [kind, path])
	elif target.has(entity_id):
		push_error("[DataLoader] %s ID 重複：%s" % [kind, entity_id])
	elif data.has(BALANCE_KEY):
		push_error("[DataLoader] %s 是單一資料，不能有 balance" % path)
	else:
		target[entity_id] = data


func _load_draft() -> void:
	var level_up: Dictionary = _file(LEVEL_UP_PATH)
	skill_tags = {"tags": level_up.get("tags", {}), "behaviors": level_up.get("behaviors", [])}
	for entry: Dictionary in _list_of(level_up, "affixes", LEVEL_UP_PATH):
		affixes[str(entry.get("id", ""))] = entry
	for entry: Dictionary in _list_of(_file(RUN_ITEMS_PATH), "items", RUN_ITEMS_PATH):
		run_items[str(entry.get("id", ""))] = entry
	for entry: Dictionary in _list_of(_file(GODS_PATH), "gods", GODS_PATH):
		gods[str(entry.get("id", ""))] = entry
	if _files.has(_path(POTIONS_PATH)):
		for entry: Dictionary in _list_of(_file(POTIONS_PATH), "potions", POTIONS_PATH):
			potions[str(entry.get("id", ""))] = entry


## 目錄裡各檔的頂層鍵合併（balance 除外）：list_keys 的清單依檔名順序接起來，其他鍵不能重複。
func _merge_dir(relative_dir: String, list_keys: PackedStringArray) -> Dictionary:
	var result: Dictionary = {}
	for path: String in _files_in(relative_dir):
		var data: Dictionary = _without_balance(_files[path])
		for key: Variant in data:
			var key_name: String = str(key)
			if list_keys.has(key_name):
				var list: Array = result.get(key_name, [])
				list.append_array(_list_of(data, key_name, path))
				result[key_name] = list
			elif result.has(key_name):
				push_error("[DataLoader] %s 的 %s 和同目錄的其他檔重複" % [path, key_name])
			else:
				result[key_name] = data[key]
	for key: String in list_keys:
		var typed: Array[Dictionary] = []
		for entry: Variant in result.get(key, []):
			typed.append(entry)
		_check_unique_ids(typed, "%s:%s" % [relative_dir, key])
	return result


static func _without_balance(data: Dictionary) -> Dictionary:
	var copy: Dictionary = data.duplicate()
	copy.erase(BALANCE_KEY)
	return copy


## data[key] 裡的物件；缺少時（required）或不是陣列時回報錯誤。
static func _list_of(
	data: Dictionary, key: String, path: String, required: bool = true
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not data.has(key):
		if required:
			push_error("[DataLoader] %s 缺少 %s" % [path, key])
		return result
	if not data[key] is Array:
		push_error("[DataLoader] %s 的 %s 必須是陣列" % [path, key])
		return result
	for entry: Variant in data[key] as Array:
		if entry is Dictionary:
			result.append(entry)
	return result


static func _check_unique_ids(entries: Array[Dictionary], where: String) -> void:
	var seen: Dictionary[String, bool] = {}
	for entry: Dictionary in entries:
		var entry_id: String = str(entry.get("id", ""))
		if seen.has(entry_id):
			push_error("[DataLoader] %s 的 ID 重複：%s" % [where, entry_id])
		seen[entry_id] = true


## 讀取 JSON 檔，頂層必須是物件。失敗時回報錯誤並回傳空字典。
static func load_json_dictionary(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("[DataLoader] 讀不到資料檔：%s（%s）" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var json: JSON = JSON.new()
	var error: Error = json.parse(text)
	if error != OK:
		push_error(
			(
				"[DataLoader] JSON 格式錯誤：%s 第 %d 行：%s"
				% [path, json.get_error_line(), json.get_error_message()]
			)
		)
		return {}
	if not json.data is Dictionary:
		push_error("[DataLoader] 資料檔頂層必須是物件：%s" % path)
		return {}
	return json.data


## 列出目錄下（含子目錄）所有 .json 檔，依路徑排序；skip 是不進去的子目錄名稱。
static func list_json_files(dir_path: String, skip: PackedStringArray = []) -> PackedStringArray:
	var result: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == JSON_EXTENSION:
			result.append(dir_path.path_join(file_name))
	for sub: String in DirAccess.get_directories_at(dir_path):
		if not sub.begins_with(".") and not skip.has(sub):
			result.append_array(list_json_files(dir_path.path_join(sub), skip))
	result.sort()
	return result
