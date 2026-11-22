extends Node
## GameData：啟動時載入 data/*.json，提供依 ID 查詢（見 docs/design/04-architecture.md 第 4、9 節）。
## 欄位驗證放在 tests/unit/test_data_schema.gd；這裡只負責讀檔與查詢，讀不到時以 push_error 回報。

const BALANCE_PATH: String = "res://data/balance.json"
const MONSTERS_PATH: String = "res://data/monsters.json"
const CLASSES_PATH: String = "res://data/classes.json"
const MAPS_DIR: String = "res://data/maps/"
const SKILLS_DIR: String = "res://data/skills/"
const SKILL_TAGS_PATH: String = "res://data/skill_tags.json"
const AFFIXES_PATH: String = "res://data/affixes.json"
const RUN_ITEMS_PATH: String = "res://data/run_items.json"
const GODS_PATH: String = "res://data/gods.json"
const PASSIVES_PATH: String = "res://data/passives.json"
const APPEARANCE_PATH: String = "res://data/appearance.json"
const HUB_PATH: String = "res://data/hub.json"
const EXPEDITIONS_PATH: String = "res://data/expeditions.json"
const EQUIPMENT_BASES_PATH: String = "res://data/equipment_bases.json"
const EQUIPMENT_AFFIXES_PATH: String = "res://data/equipment_affixes.json"
const CARDS_PATH: String = "res://data/cards.json"
const ORES_PATH: String = "res://data/ores.json"
const TALENTS_PATH: String = "res://data/talents.json"
const ACHIEVEMENTS_PATH: String = "res://data/achievements.json"
const PETS_PATH: String = "res://data/pets.json"
const JSON_EXTENSION: String = "json"

## data/balance.json 的內容（各區段見該檔）。
var balance: Dictionary = {}
## data/monsters.json 的怪物清單（依檔案中的順序）。
var monsters: Array[Dictionary] = []
## data/classes.json 的職業清單（依檔案中的順序）。
var classes: Array[Dictionary] = []
## 技能 ID → data/skills/<ID>.json 的內容。
var skills: Dictionary[String, Dictionary] = {}
## data/skill_tags.json：標籤 → 可抽的詞條（S1.5-04），以及行為基底清單。
var skill_tags: Dictionary = {}
## 詞條 ID → data/affixes.json 的設定（min、max、max_stacks）。
var affixes: Dictionary = {}
## 局內道具（靈藥、祝福、料理；WP3.2）：ID → data/run_items.json 的設定。順序與檔案相同。
var run_items: Dictionary[String, Dictionary] = {}
## 神祇（WP3.3）：ID → data/gods.json 的設定。
var gods: Dictionary[String, Dictionary] = {}
## 普攻的被動（WP3B.2：橫掃、貫穿魔彈）：ID → data/passives.json 的設定。順序與檔案相同。
var passives: Dictionary[String, Dictionary] = {}
## 地圖 ID → data/maps/<ID>.json 的內容。
var maps: Dictionary[String, Dictionary] = {}
## data/appearance.json：創角的性別、髮型（灰盒幾何體）、髮色、服裝色（WP4.2）。
var appearance: Dictionary = {}
## data/hub.json：主城（號角堡・盟誓廣場）的版面、NPC 站位與外觀、互動半徑（WP4.3）。
var hub: Dictionary = {}
## data/expeditions.json：統領的地圖清單（順序、等級區間、災主、解鎖條件、掉落階級；WP4.4）。
var expeditions: Dictionary = {}
## data/equipment_bases.json：永久裝備的基底（WP5.1；用 GearCatalog 查詢）。
var equipment_bases: Dictionary = {}
## data/equipment_affixes.json：永久裝備的詞綴池與品質的詞綴結構（WP5.1；用 GearCatalog 查詢）。
var equipment_affixes: Dictionary = {}
## data/cards.json：魔物卡片的效果、怪物種族與可指定的階級（WP5.4；用 CardCatalog 查詢）。
var cards: Dictionary = {}
## data/ores.json：精煉礦石的價格與適用的精煉等級（WP5.5 行商販售、WP5.6 精煉消耗；用 Trader 查詢）。
var ores: Dictionary = {}
## 天賦樹（WP5.7，docs/design/07-talents.md）：data/talents.json 的全部內容（rules、branches、nodes）。
var talents: Dictionary = {}
## 成就（WP6.1，S1.10-06）：data/achievements.json 的清單（依檔案順序；用 Achievements 查詢）。
var achievements: Array[Dictionary] = []
## 寵物（WP6.2，docs/design/09-pets.md）：data/pets.json 的全部內容（rules、pets；用 PetKeeper 查詢）。
var pets: Dictionary = {}


func _ready() -> void:
	reload()


## 重新讀取所有資料檔。
func reload() -> void:
	balance = load_json_dictionary(BALANCE_PATH)
	monsters = load_json_list(MONSTERS_PATH, "monsters")
	classes = load_json_list(CLASSES_PATH, "classes")
	skills.clear()
	for path: String in list_json_files(SKILLS_DIR):
		var skill: Dictionary = load_json_dictionary(path)
		var skill_id: String = str(skill.get("id", ""))
		if skill_id.is_empty():
			push_error("[GameData] 技能檔缺少 id：%s" % path)
			continue
		skills[skill_id] = skill
	skill_tags = load_json_dictionary(SKILL_TAGS_PATH)
	affixes.clear()
	for entry: Dictionary in load_json_list(AFFIXES_PATH, "affixes"):
		affixes[str(entry.get("id", ""))] = entry
	run_items.clear()
	for entry: Dictionary in load_json_list(RUN_ITEMS_PATH, "items"):
		run_items[str(entry.get("id", ""))] = entry
	gods.clear()
	for entry: Dictionary in load_json_list(GODS_PATH, "gods"):
		gods[str(entry.get("id", ""))] = entry
	passives.clear()
	for entry: Dictionary in load_json_list(PASSIVES_PATH, "passives"):
		passives[str(entry.get("id", ""))] = entry
	appearance = load_json_dictionary(APPEARANCE_PATH)
	hub = load_json_dictionary(HUB_PATH)
	expeditions = load_json_dictionary(EXPEDITIONS_PATH)
	equipment_bases = load_json_dictionary(EQUIPMENT_BASES_PATH)
	equipment_affixes = load_json_dictionary(EQUIPMENT_AFFIXES_PATH)
	cards = load_json_dictionary(CARDS_PATH)
	ores = load_json_dictionary(ORES_PATH)
	talents = load_json_dictionary(TALENTS_PATH)
	achievements = load_json_list(ACHIEVEMENTS_PATH, "achievements")
	pets = load_json_dictionary(PETS_PATH)
	maps.clear()
	for path: String in list_json_files(MAPS_DIR):
		var data: Dictionary = load_json_dictionary(path)
		var map_id: String = str(data.get("id", ""))
		if map_id.is_empty():
			push_error("[GameData] 地圖檔缺少 id：%s" % path)
			continue
		maps[map_id] = data


## 取得 balance.json 的一個區段（例如 "player"）；沒有時回報錯誤並回傳空字典。
func get_balance_section(section: String) -> Dictionary:
	if not balance.has(section) or not balance[section] is Dictionary:
		push_error("[GameData] balance.json 缺少區段：%s" % section)
		return {}
	return balance[section]


## 取得怪物資料；沒有時回報錯誤並回傳空字典。
func get_monster(monster_id: String) -> Dictionary:
	for monster: Dictionary in monsters:
		if str(monster.get("id", "")) == monster_id:
			return monster
	push_error("[GameData] 找不到怪物：%s" % monster_id)
	return {}


## 一張地圖會出現的怪物（WP3.5）：地圖的 monsters（一般怪）+ bosses 裡各頭目與災主的 ID，
## 依 monsters.json 的順序。這就是 Battle 的怪物種類表（再加上菁英版），所以種類索引只看這張地圖。
## 地圖沒有 monsters 欄位時回傳全部怪物。
func map_monsters(map_id: String) -> Array[Dictionary]:
	var map_data: Dictionary = get_map(map_id)
	if not map_data.has("monsters"):
		return monsters
	var wanted: Dictionary[String, bool] = {}
	for monster_id: Variant in map_data.get("monsters", []):
		wanted[str(monster_id)] = true
	for entry: Variant in map_data.get("bosses", []):
		if entry is Dictionary:
			wanted[str((entry as Dictionary).get("id", ""))] = true
	var result: Array[Dictionary] = []
	for monster: Dictionary in monsters:
		if wanted.has(str(monster.get("id", ""))):
			result.append(monster)
	return result


## 取得職業資料；沒有時回報錯誤並回傳空字典。
func get_class_data(class_id: String) -> Dictionary:
	for entry: Dictionary in classes:
		if str(entry.get("id", "")) == class_id:
			return entry
	push_error("[GameData] 找不到職業：%s" % class_id)
	return {}


## 取得技能資料；沒有時回報錯誤並回傳空字典。
func get_skill(skill_id: String) -> Dictionary:
	if not skills.has(skill_id):
		push_error("[GameData] 找不到技能：%s" % skill_id)
		return {}
	return skills[skill_id]


## 取得地圖資料；沒有時回報錯誤並回傳空字典。
func get_map(map_id: String) -> Dictionary:
	if not maps.has(map_id):
		push_error("[GameData] 找不到地圖：%s" % map_id)
		return {}
	return maps[map_id]


## 讀取 JSON 檔，頂層必須是物件。失敗時回報錯誤並回傳空字典。
static func load_json_dictionary(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("[GameData] 讀不到資料檔：%s（%s）" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var json: JSON = JSON.new()
	var error: Error = json.parse(text)
	if error != OK:
		push_error(
			(
				"[GameData] JSON 格式錯誤：%s 第 %d 行：%s"
				% [path, json.get_error_line(), json.get_error_message()]
			)
		)
		return {}
	if not json.data is Dictionary:
		push_error("[GameData] 資料檔頂層必須是物件：%s" % path)
		return {}
	return json.data


## 讀取 JSON 檔中頂層 key 底下的物件陣列；不是陣列時回報錯誤並回傳空陣列。
static func load_json_list(path: String, key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var list: Variant = load_json_dictionary(path).get(key, [])
	if not list is Array:
		push_error("[GameData] %s 的 %s 必須是陣列" % [path, key])
		return result
	for entry: Variant in list as Array:
		if entry is Dictionary:
			result.append(entry)
	return result


## 列出目錄下所有 .json 檔（依檔名排序，回傳完整路徑）。
static func list_json_files(dir_path: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == JSON_EXTENSION:
			result.append(dir_path.path_join(file_name))
	result.sort()
	return result
