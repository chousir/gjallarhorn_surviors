extends GutTest
## 資料檔的唯一性（讀現行資料的原始 JSON）：GameData 載入時後讀的會蓋掉先讀的，不會報錯，所以在這裡擋。
## - 平衡區段（每個檔的 balance 底下的鍵）只能出現在一個檔。
## - 各類資料的 id 在同一類裡不重複（同一類可以分散在幾個檔）。

const DATA_DIR: String = "res://data"
const SKIP_DIRS: PackedStringArray = ["strings"]
const SKILLS_DIR: String = "res://data/skills"
## 類別 → [檔名萬用字元, 檔裡的陣列鍵…]。檔名相對 data/。
const ID_GROUPS: Dictionary = {
	"怪物": ["monsters/*.json", "mobs", "minibosses", "bosses"],
	"神祇": ["draft/gods.json", "gods"],
	"寶箱道具": ["draft/run_items.json", "items"],
	"升級卡詞條": ["draft/level_up.json", "affixes"],
	"藥水": ["economy/potions.json", "potions"],
	"礦石": ["economy/refine.json", "ores"],
	"被動": ["classes/*.json", "passives"],
	"魔物卡片": ["cards/*.json", "cards"],
	"寵物": ["pets.json", "pets"],
	"成就": ["progression/achievements.json", "achievements"],
	"天賦節點": ["talents/*.json", "nodes"],
}


func test_balance_sections_are_unique() -> void:
	var owners: Dictionary = {}
	for path: String in _data_files(DATA_DIR):
		var balance: Variant = GameData.load_json_dictionary(path).get("balance", {})
		if not balance is Dictionary:
			continue
		for section: String in balance:
			assert_false(
				owners.has(section),
				"平衡區段 %s 同時在 %s 與 %s" % [section, owners.get(section, ""), path]
			)
			owners[section] = path
	assert_gt(owners.size(), 20, "讀到 %d 個平衡區段" % owners.size())


func test_ids_are_unique_per_group() -> void:
	var files: PackedStringArray = _data_files(DATA_DIR)
	for group: String in ID_GROUPS:
		var spec: Array = ID_GROUPS[group]
		var pattern: String = DATA_DIR.path_join(str(spec[0]))
		var seen: Dictionary = {}
		for path: String in files:
			if not path.match(pattern):
				continue
			var data: Dictionary = GameData.load_json_dictionary(path)
			for key: Variant in spec.slice(1):
				for entry: Variant in data.get(str(key), []):
					if not entry is Dictionary or not (entry as Dictionary).has("id"):
						continue
					var id: String = str(entry["id"])
					assert_false(
						seen.has(id), "%s ID 重複：%s（%s 與 %s）" % [group, id, seen.get(id, ""), path]
					)
					seen[id] = path
		assert_gt(seen.size(), 0, "%s：讀到 %d 個 ID" % [group, seen.size()])


func test_skill_ids_are_unique() -> void:
	var seen: Dictionary = {}
	for path: String in _data_files(SKILLS_DIR):
		var id: String = str(GameData.load_json_dictionary(path).get("id", ""))
		assert_false(id.is_empty(), "%s 有 id" % path)
		assert_false(seen.has(id), "技能 ID 重複：%s（%s 與 %s）" % [id, seen.get(id, ""), path])
		seen[id] = path
	assert_gt(seen.size(), 10, "讀到 %d 個技能" % seen.size())


func _data_files(directory: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in DirAccess.get_files_at(directory):
		if file.get_extension() == "json":
			result.append(directory.path_join(file))
	for child: String in DirAccess.get_directories_at(directory):
		if not SKIP_DIRS.has(child):
			result.append_array(_data_files(directory.path_join(child)))
	return result
