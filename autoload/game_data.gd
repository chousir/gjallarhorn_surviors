extends Node
## GameData：啟動時載入 data/ 的資料檔（DataLoader；結構見 data/README.md），提供依 ID 查詢。
## 欄位驗證放在 tests/unit/test_data_schema.gd；這裡只負責讀檔與查詢，讀不到時以 push_error 回報。

## 測試檢查檔名與 ID 一致時用的目錄。
const SKILLS_DIR: String = "res://data/skills"
const MAPS_DIR: String = "res://data/world/maps"
## 事件怪（EventDirector 依規則生成、每張地圖都有）的 ID 前綴（M-47.3）。
const EVENT_MONSTER_PREFIX: String = MonsterAbilities.EVENT_PREFIX

## 目前讀的資料目錄（load_from 的 root）。
var data_root: String = ""
## 平衡區段：各資料檔頂層 balance 物件的合併（區段名 → 內容）。
var balance: Dictionary = {}
## data/monsters/ 的怪物清單（依檔名，每檔依一般怪、頭目、災主）。
var monsters: Array[Dictionary] = []
## data/monsters/abilities.json 的怪物技能庫（MonsterAbilities 用；怪物清單已經展開過）。
var monster_abilities: Array[Dictionary] = []
## data/classes/ 的職業清單（依各檔的 order）。
var classes: Array[Dictionary] = []
## data/classes/ 的 2 轉職業（job_tier 2；用 get_promotion 依 1 轉職業查詢）。
var promotions: Array[Dictionary] = []
## 技能 ID → data/skills/<職業>/<ID>.json 的內容。
var skills: Dictionary[String, Dictionary] = {}
## data/draft/level_up.json 的 tags（標籤 → 可抽的詞條，S1.5-04）與 behaviors（行為基底清單）。
var skill_tags: Dictionary = {}
## 詞條 ID → data/draft/level_up.json 的 affixes（min、max、max_stacks）。
var affixes: Dictionary = {}
## 局內道具（靈藥、祝福、料理）：ID → data/draft/run_items.json 的 items。順序與檔案相同。
var run_items: Dictionary[String, Dictionary] = {}
## 神祇：ID → data/draft/gods.json 的 gods。
var gods: Dictionary[String, Dictionary] = {}
## 限時藥水：ID → data/economy/potions.json 的 potions。
var potions: Dictionary[String, Dictionary] = {}
## 普攻的被動（橫掃、貫穿魔彈）：ID → data/classes/<職業>.json 的 passives。
var passives: Dictionary[String, Dictionary] = {}
## 地圖 ID → data/world/maps/<ID>.json 的內容。
var maps: Dictionary[String, Dictionary] = {}
## data/engine/appearance.json：創角的性別、髮型（灰盒幾何體）、髮色、服裝色。
var appearance: Dictionary = {}
## data/world/hub.json：主城（號角堡・盟誓廣場）的版面、NPC 站位與外觀、互動半徑。
var hub: Dictionary = {}
## data/world/expeditions.json：統領的地圖清單（順序、等級區間、災主、解鎖條件、掉落階級）。
var expeditions: Dictionary = {}
## data/equipment/ 的 bases：永久裝備的基底（用 GearCatalog 查詢）。
var equipment_bases: Dictionary = {}
## data/equipment/affixes.json：永久裝備的詞綴池與品質的詞綴結構（用 GearCatalog 查詢）。
var equipment_affixes: Dictionary = {}
## data/cards/：魔物卡片的效果、怪物種族與可指定的階級（用 CardCatalog 查詢）。
var cards: Dictionary = {}
## data/economy/refine.json 的 ores：精煉礦石的價格與適用的精煉等級（行商販售、精煉消耗；用 Trader 查詢）。
var ores: Dictionary = {}
## 天賦樹（docs/design/07-talents.md）：data/talents/ 合併的 rules、branches、nodes。
var talents: Dictionary = {}
## 成就（S1.10-06）：data/progression/achievements.json 的清單（依檔案順序；用 Achievements 查詢）。
var achievements: Array[Dictionary] = []
## 寵物（docs/design/09-pets.md）：data/pets.json 的全部內容（rules、pets；用 PetKeeper 查詢）。
var pets: Dictionary = {}


func _ready() -> void:
	reload()


## 重新讀取所有資料檔。
func reload() -> void:
	load_from(DataLoader.DEFAULT_ROOT)


## 從 root 目錄讀取所有資料檔（預設 res://data；凍結快照用別的目錄）。
func load_from(root: String) -> void:
	var loader: DataLoader = DataLoader.load_root(root)
	data_root = root
	balance = loader.balance
	monsters = loader.monsters
	monster_abilities = loader.monster_abilities
	classes = loader.classes
	promotions = loader.promotions
	skills = loader.skills
	skill_tags = loader.skill_tags
	affixes = loader.affixes
	run_items = loader.run_items
	gods = loader.gods
	potions = loader.potions
	passives = loader.passives
	maps = loader.maps
	appearance = loader.appearance
	hub = loader.hub
	expeditions = loader.expeditions
	equipment_bases = loader.equipment_bases
	equipment_affixes = loader.equipment_affixes
	cards = loader.cards
	ores = loader.ores
	talents = loader.talents
	achievements = loader.achievements
	pets = loader.pets


## 取得一個平衡區段（例如 "player"）；沒有時回報錯誤並回傳空字典。
func get_balance_section(section: String) -> Dictionary:
	if not balance.has(section) or not balance[section] is Dictionary:
		push_error("[GameData] 缺少平衡區段：%s" % section)
		return {}
	return balance[section]


## 取得怪物資料；沒有時回報錯誤並回傳空字典。
func get_monster(monster_id: String) -> Dictionary:
	for monster: Dictionary in monsters:
		if str(monster.get("id", "")) == monster_id:
			return monster
	push_error("[GameData] 找不到怪物：%s" % monster_id)
	return {}


## 一張地圖會出現的怪物：地圖的 monsters（一般怪）+ bosses 裡各頭目與災主的 ID，
## 再加上事件怪（evt_），依 GameData.monsters 的順序。這就是 Battle 的怪物種類表（再加上菁英版），
## 所以種類索引只看這張地圖。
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
		var id: String = str(monster.get("id", ""))
		if wanted.has(id) or id.begins_with(EVENT_MONSTER_PREFIX):
			result.append(monster)
	return result


## 取得職業資料；沒有時回報錯誤並回傳空字典。
func get_class_data(class_id: String) -> Dictionary:
	for entry: Dictionary in classes:
		if str(entry.get("id", "")) == class_id:
			return entry
	push_error("[GameData] 找不到職業：%s" % class_id)
	return {}


## 1 轉職業 class_id 的 2 轉職業；沒有時回傳空字典（快照與測試資料可以沒有）。
func get_promotion(class_id: String) -> Dictionary:
	for entry: Dictionary in promotions:
		if str(entry.get("parent_class", "")) == class_id:
			return entry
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


## 讀取 JSON 檔，頂層必須是物件（見 DataLoader.load_json_dictionary）。
static func load_json_dictionary(path: String) -> Dictionary:
	return DataLoader.load_json_dictionary(path)


## 列出目錄下（含子目錄）所有 .json 檔，依路徑排序。
static func list_json_files(dir_path: String) -> PackedStringArray:
	return DataLoader.list_json_files(dir_path)
