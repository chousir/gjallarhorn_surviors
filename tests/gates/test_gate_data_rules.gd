extends GutTest
## 閘門：資料的跨欄位規則（讀現行資料）。檢查邏輯在 data_rules.gd。
## - 寶箱道具（S1.6-02）：每件都有合法的 group；加同一個 stat 的道具必須同組。
## - 寵物蛋（09-pets.md 2.1）：每隻寵物一個來源；每張正式地圖恰好一隻頭目＋該圖的災主，沒有一般怪或菁英。
## - 寵物效果（09-pets.md 第 3 節）：只有輔助類（stat、sweep），stat 是數值 ID 而且不是傷害類。
## - 怪物招式：扇形（cone）不追蹤，每隻怪物的招式表、各階段與技能庫的預設值，track 都是 0 或不寫。
## - 職業的閃避（SX-37）：距離與冷卻 > 0；衝刺的時間 > 0、瞬移的時間 = 0。
## - ID 前綴（02-naming.md）：神祇 god_、寵物 pet_、主城 NPC npc_、寶箱道具 elx_／bls_／dish_。
##   技能、怪物、地圖、被動、卡片的前綴在 test_data_schema 與 test_data_schema_gear。

const DataRules = preload("res://tests/gates/data_rules.gd")
const RUN_ITEMS_PATH: String = "res://data/draft/run_items.json"
const PETS_PATH: String = "res://data/pets.json"
const MONSTERS_DIR: String = "res://data/monsters/"
const SAMPLE_MAPS: Dictionary = {
	"map_a": {"minibosses": ["mini_a1", "mini_a2"], "calamity": "boss_a"},
	"map_b": {"minibosses": ["mini_b1"], "calamity": "boss_b"},
}


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func test_self_check_item_groups() -> void:
	var good: Array = [
		{"id": "a", "stat": "damage_bonus", "group": "damage"},
		{"id": "b", "stat": "damage_bonus", "group": "damage"},
		{"id": "c", "stat": "str", "group": "attribute"},
		{"id": "d", "stat": "agi", "group": "attribute"},
	]
	assert_eq(DataRules.item_group_problems(good), PackedStringArray(), "好樣本通過")
	var missing: Array = [{"id": "a", "stat": "str"}]
	assert_eq(DataRules.item_group_problems(missing).size(), 1, "缺 group 擋下")
	var illegal: Array = [{"id": "a", "stat": "str", "group": "Bad Group"}]
	assert_eq(DataRules.item_group_problems(illegal).size(), 1, "不合法的組名擋下")
	var split: Array = [
		{"id": "a", "stat": "damage_bonus", "group": "damage"},
		{"id": "b", "stat": "damage_bonus", "group": "b"},
	]
	assert_eq(DataRules.item_group_problems(split).size(), 1, "同 stat 不同組擋下")


func test_run_items_groups() -> void:
	var items: Array = _read_json(RUN_ITEMS_PATH).get("items", [])
	assert_gt(items.size(), 0, "讀到道具")
	var problems: PackedStringArray = DataRules.item_group_problems(items)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))


func test_self_check_egg_sources() -> void:
	var good: Array = [
		{"id": "p1", "egg_sources": {"mini_a1": 0.1}},
		{"id": "p2", "egg_sources": {"boss_a": 0.1}},
		{"id": "p3", "egg_sources": {"mini_b1": 0.1}},
		{"id": "p4", "egg_sources": {"boss_b": 0.1}},
	]
	assert_eq(DataRules.egg_source_problems(good, SAMPLE_MAPS), PackedStringArray(), "好樣本通過")
	var two: Array = good.duplicate(true)
	two[0]["egg_sources"]["mini_a2"] = 0.1
	assert_gt(DataRules.egg_source_problems(two, SAMPLE_MAPS).size(), 0, "一隻寵物兩個來源擋下")
	var none: Array = good.duplicate(true)
	none[0]["egg_sources"] = {}
	assert_gt(DataRules.egg_source_problems(none, SAMPLE_MAPS).size(), 0, "沒有來源擋下")
	var mob: Array = good.duplicate(true)
	mob[0]["egg_sources"] = {"mob_x": 0.1}
	assert_gt(DataRules.egg_source_problems(mob, SAMPLE_MAPS).size(), 0, "一般怪來源擋下")
	var same_map: Array = good.duplicate(true)
	same_map[2]["egg_sources"] = {"mini_a2": 0.1}
	assert_gt(DataRules.egg_source_problems(same_map, SAMPLE_MAPS).size(), 0, "一張地圖兩隻頭目擋下")


## 正式地圖（遠征清單、不含試煉場）的頭目與災主取自地圖檔的 bosses（map_monsters 在地圖沒有
## monsters 鍵時回傳全部怪物，不能拿來判斷）。
func test_pet_egg_sources() -> void:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var maps: Dictionary = {}
	for index: int in catalog.count():
		var map_id: String = catalog.map_id(index)
		if map_id == catalog.proving_id:
			continue
		var info: Dictionary = {"minibosses": [], "calamity": ""}
		for boss: Dictionary in MapCatalog.bosses(GameData.get_map(map_id)):
			if bool(boss["calamity"]):
				info["calamity"] = boss["id"]
			else:
				info["minibosses"].append(boss["id"])
		maps[map_id] = info
	assert_true(maps.has("map_ashen_marches") and maps.has("map_nidavellir_deeps"), "兩張正式地圖")
	var pets: Array = _read_json(PETS_PATH).get("pets", [])
	assert_gt(pets.size(), 0, "讀到寵物")
	var problems: PackedStringArray = DataRules.egg_source_problems(pets, maps)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))


func test_self_check_pet_effects() -> void:
	var known: PackedStringArray = ["vit", "crit_bonus", "crit_damage_bonus", "damage_bonus"]
	var good: Array = [
		{
			"id": "p1",
			"effect": {"kind": "stat", "stat": "crit_bonus"},
			"accessory_effect": {"kind": "stat", "stat": "crit_damage_bonus"},
		},
		{
			"id": "p2",
			"effect": {"kind": "stat", "stat": "vit"},
			"accessory_effect": {"kind": "sweep"},
		},
	]
	assert_eq(DataRules.pet_effect_problems(good, known), PackedStringArray(), "好樣本通過")
	var bite: Array = good.duplicate(true)
	bite[0]["effect"] = {"kind": "bite"}
	assert_eq(DataRules.pet_effect_problems(bite, known).size(), 1, "撲咬擋下")
	var thunder: Array = good.duplicate(true)
	thunder[1]["accessory_effect"] = {"kind": "thunder"}
	assert_eq(DataRules.pet_effect_problems(thunder, known).size(), 1, "配件的雷擊擋下")
	for stat: String in ["damage_bonus", "skill_damage:sw_bash", "damage_vs:beast"]:
		var damage: Array = good.duplicate(true)
		damage[1]["effect"]["stat"] = stat
		known.append(stat)
		assert_gt(DataRules.pet_effect_problems(damage, known).size(), 0, "%s 擋下" % stat)
	var unknown: Array = good.duplicate(true)
	unknown[0]["accessory_effect"]["stat"] = "no_such_stat"
	assert_eq(DataRules.pet_effect_problems(unknown, known).size(), 1, "不存在的數值擋下")


func test_pet_effects() -> void:
	var known: PackedStringArray = []
	var constants: Dictionary = StatIds.new().get_script().get_script_constant_map()
	for value: Variant in constants.values():
		if value is StringName:
			known.append(String(value))
	var pets: Array = _read_json(PETS_PATH).get("pets", [])
	assert_gt(pets.size(), 0, "讀到寵物")
	var problems: PackedStringArray = DataRules.pet_effect_problems(pets, known)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))


func test_self_check_cone_track() -> void:
	var good: Array = [
		{
			"id": "boss_a",
			"skills": [{"id": "cone"}, {"id": "line_charge", "track": 0.3}],
			"phases": [{"skills": [{"id": "cone", "track": 0.0}, {"id": "pounce", "track": 0.2}]}],
		},
		{"id": "mob_a", "skills": [{"id": "cone", "track": 0}]},
	]
	var library: Array = [{"id": "cone", "params": {"windup": 0.8}}]
	assert_eq(DataRules.cone_track_problems(good, library), PackedStringArray(), "好樣本通過")
	var base: Array = good.duplicate(true)
	base[0]["skills"][0]["track"] = 0.4
	assert_eq(DataRules.cone_track_problems(base, library).size(), 1, "招式表的扇形追蹤擋下")
	var phase: Array = good.duplicate(true)
	phase[0]["phases"][0]["skills"][0]["track"] = 0.3
	assert_eq(DataRules.cone_track_problems(phase, library).size(), 1, "第二階段的扇形追蹤擋下")
	var tracked_library: Array = [{"id": "cone", "params": {"track": 0.2}}]
	assert_eq(DataRules.cone_track_problems(good, tracked_library).size(), 1, "技能庫的預設追蹤擋下")


func test_cone_track() -> void:
	var monsters: Array = []
	var abilities: Array = []
	for file: String in DirAccess.get_files_at(MONSTERS_DIR):
		if not file.ends_with(".json"):
			continue
		var data: Dictionary = _read_json(MONSTERS_DIR + file)
		abilities.append_array(data.get("abilities", []))
		for key: String in data:
			if key != "abilities" and data[key] is Array:
				monsters.append_array(data[key])
	assert_gt(monsters.size(), 0, "讀到怪物")
	assert_gt(abilities.size(), 0, "讀到技能庫")
	var problems: PackedStringArray = DataRules.cone_track_problems(monsters, abilities)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))


func test_self_check_id_prefixes() -> void:
	var prefixes: PackedStringArray = ["elx_", "bls_"]
	var good: PackedStringArray = ["elx_damage", "bls_area"]
	assert_eq(DataRules.id_prefix_problems(good, prefixes, "道具"), PackedStringArray(), "好樣本通過")
	var bad: PackedStringArray = ["elx_damage", "potion_area", "bls"]
	assert_eq(DataRules.id_prefix_problems(bad, prefixes, "道具").size(), 2, "前綴不對擋下")


func test_id_prefixes() -> void:
	var npc_ids: PackedStringArray = []
	for entry: Variant in GameData.hub.get("npcs", []):
		npc_ids.append(str((entry as Dictionary).get("id", "")) if entry is Dictionary else "?")
	var pet_ids: PackedStringArray = []
	for entry: Variant in GameData.pets.get("pets", []):
		pet_ids.append(str((entry as Dictionary).get("id", "")) if entry is Dictionary else "?")
	var groups: Array = [
		["神祇", PackedStringArray(GameData.gods.keys()), PackedStringArray(["god_"])],
		["寵物", pet_ids, PackedStringArray(["pet_"])],
		["主城 NPC", npc_ids, PackedStringArray(["npc_"])],
		[
			"寶箱道具",
			PackedStringArray(GameData.run_items.keys()),
			PackedStringArray(["elx_", "bls_", "dish_"])
		],
	]
	var problems: PackedStringArray = []
	for group: Array in groups:
		assert_gt((group[1] as PackedStringArray).size(), 0, "讀到%s" % group[0])
		problems.append_array(DataRules.id_prefix_problems(group[1], group[2], group[0]))
	assert_eq(problems, PackedStringArray(), "\n".join(problems))


func test_self_check_dodge() -> void:
	var dash: Dictionary = {
		"kind": "dash", "distance": 4.0, "duration": 0.15, "cooldown": 4.0, "invulnerable": 0.25
	}
	var blink: Dictionary = {
		"kind": "blink", "distance": 4.0, "duration": 0.0, "cooldown": 4.0, "invulnerable": 0.25
	}
	var good: Array = [{"id": "a", "dodge": dash}, {"id": "b", "dodge": blink}]
	assert_eq(DataRules.dodge_problems(good), PackedStringArray(), "好樣本通過")
	assert_eq(DataRules.dodge_problems([{"id": "a"}]).size(), 1, "沒有 dodge 擋下")
	var zero: Dictionary = dash.duplicate()
	zero["distance"] = 0.0
	zero["cooldown"] = 0.0
	zero["invulnerable"] = 0.0
	assert_eq(
		DataRules.dodge_problems([{"id": "a", "dodge": zero}]).size(), 3, "距離與冷卻 0 擋下（無敵不比冷卻短）"
	)
	var instant_dash: Dictionary = dash.duplicate()
	instant_dash["duration"] = 0.0
	assert_eq(DataRules.dodge_problems([{"id": "a", "dodge": instant_dash}]).size(), 1, "衝刺時間 0 擋下")
	var slow_blink: Dictionary = blink.duplicate()
	slow_blink["duration"] = 0.2
	assert_eq(DataRules.dodge_problems([{"id": "b", "dodge": slow_blink}]).size(), 1, "瞬移有時間擋下")
	var endless: Dictionary = dash.duplicate()
	endless["invulnerable"] = 4.0
	assert_eq(DataRules.dodge_problems([{"id": "a", "dodge": endless}]).size(), 1, "無敵和冷卻一樣長擋下")
	var none: Dictionary = blink.duplicate()
	none["invulnerable"] = 0.0
	assert_eq(DataRules.dodge_problems([{"id": "b", "dodge": none}]), PackedStringArray(), "沒有無敵可以")


func test_class_dodge() -> void:
	assert_gt(GameData.classes.size(), 0, "讀到職業")
	var problems: PackedStringArray = DataRules.dodge_problems(GameData.classes)
	assert_eq(problems, PackedStringArray(), "\n".join(problems))
