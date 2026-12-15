extends RefCounted
## 資料檔的 name、desc 與翻譯表鍵的對應（sync_strings 與 test_gate_strings 共用）。
## 名稱以資料檔為準；遊戲執行時照舊讀翻譯表，所以改了 name 要跑 tools/sync_strings.gd。
## 組鍵盡量呼叫遊戲本身的函式，兩邊才不會各寫一套。
## data 傳 GameData（以 --script 執行的工具在編譯時看不到 autoload 的名稱，所以用參數傳）。

const NAME_FIELD: String = "name"
const DESC_FIELD: String = "desc"


## 每一筆 {key, text, where}：資料裡的 name、desc 應該等於翻譯表 key 的內容。
static func entries(data: Object) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var skills: Dictionary = data.get("skills")
	var gods: Dictionary = data.get("gods")
	var talents: Dictionary = data.get("talents")
	var maps: Dictionary = data.get("maps")
	var run_items: Dictionary = data.get("run_items")
	for monster: Dictionary in data.get("monsters"):
		_add(result, monster, EventHud.monster_name_key(str(monster["id"])), "", "monsters")
	for ability: Dictionary in data.get("monster_abilities"):
		var ability_key: String = DamageStatsPanel.ability_name_key(str(ability["id"]))
		_add(result, ability, ability_key, "", "monsters/abilities")
	for entry: Dictionary in data.get("classes"):
		var class_key: String = CharacterSelect.class_name_key(str(entry["id"]))
		_add(result, entry, class_key, class_key.trim_suffix("_NAME") + "_DESC", "classes")
	for entry: Dictionary in data.get("promotions"):
		var class_key: String = CharacterSelect.class_name_key(str(entry["id"]))
		_add(result, entry, class_key, class_key.trim_suffix("_NAME") + "_DESC", "classes")
		for skill: Dictionary in entry.get("innate_skills", []):
			if skills.has(str(skill["id"])):
				continue
			var innate: String = "SKILL_%s" % str(skill["id"]).to_upper()
			_add(result, skill, innate + "_NAME", innate + "_DESC", "classes")
	for skill_id: String in skills:
		var prefix: String = "SKILL_%s" % skill_id.to_upper()
		_add(result, skills[skill_id], prefix + "_NAME", prefix + "_DESC", "skills")
	for god_id: String in gods:
		var prefix: String = "GOD_%s" % god_id.to_upper()
		_add(result, gods[god_id], prefix + "_NAME", prefix + "_DESC", "draft/gods")
	for branch: Dictionary in talents.get("branches", []):
		var prefix: String = "TALENT_BRANCH_%s" % str(branch["id"]).to_upper()
		_add(result, branch, prefix + "_NAME", prefix + "_DESC", "talents")
	for node: Dictionary in talents.get("nodes", []):
		var prefix: String = str(node["id"]).to_upper()
		_add(result, node, prefix + "_NAME", prefix + "_DESC", "talents")
	for potion_id: String in data.get("potions"):
		var potion_key: String = "POTION_%s_NAME" % potion_id.to_upper()
		_add(
			result,
			(data.get("potions") as Dictionary)[potion_id],
			potion_key,
			"",
			"economy/potions"
		)
	for map_id: String in maps:
		_add(result, maps[map_id], ExpeditionPanel.map_name_key(map_id), "", "world/maps")
		for prop: Dictionary in (maps[map_id] as Dictionary).get("interactables", []):
			_add(result, prop, MapInteractables.name_key(str(prop["id"])), "", "world/maps")
	for item_id: String in run_items:
		_add(result, run_items[item_id], ItemText.name_key(item_id), "", "draft/run_items")
	for pet: Dictionary in (data.get("pets") as Dictionary).get("pets", []):
		_add(result, pet, PetText.prefix(str(pet["id"])) + "_NAME", "", "pets")
	for achievement: Dictionary in data.get("achievements"):
		var key: String = Achievements.name_key(str(achievement["id"]))
		_add(result, achievement, key, "", "progression/achievements")
	for base: Dictionary in (data.get("equipment_bases") as Dictionary).get("bases", []):
		_add(result, base, GearItem.base_name_key(str(base["id"])), "", "equipment")
	for ore: Dictionary in (data.get("ores") as Dictionary).get("ores", []):
		var ore_id: String = str(ore["id"])
		_add(
			result,
			ore,
			TraderPanel.ore_name_key(ore_id),
			TraderPanel.ore_desc_key(ore_id),
			"economy"
		)
	return result


static func _add(
	result: Array[Dictionary], entry: Dictionary, name_key: String, desc_key: String, where: String
) -> void:
	var label: String = "data/%s %s" % [where, str(entry.get("id", "?"))]
	result.append({"key": name_key, "text": str(entry.get(NAME_FIELD, "")), "where": label})
	if not desc_key.is_empty() and entry.has(DESC_FIELD):
		result.append({"key": desc_key, "text": str(entry[DESC_FIELD]), "where": label})
