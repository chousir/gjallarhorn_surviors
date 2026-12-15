extends GutTest
## DataLoader：資料目錄的合併規則（data/README.md）。用 user:// 的小型資料目錄，不動 GameData。

const ROOT: String = "user://test_data_loader"
## 每個資料目錄都要有的檔（內容是最小的合法值）。
const REQUIRED: Dictionary[String, String] = {
	"draft/level_up.json": '{"tags": {}, "behaviors": [], "affixes": []}',
	"draft/run_items.json": '{"items": []}',
	"draft/gods.json": '{"gods": []}',
	"progression/achievements.json": '{"achievements": []}',
	"economy/refine.json": '{"ores": []}',
	"world/expeditions.json": '{"maps": []}',
	"world/hub.json": "{}",
	"engine/appearance.json": "{}",
	"pets.json": "{}",
}

## 怪物技能庫（最小）：追擊、衝撞、召喚。
const ABILITIES: String = (
	'{"abilities": ['
	+ '{"id": "chase", "name": "追擊", "kind": "move", "params": {}},'
	+ '{"id": "charge", "name": "衝撞", "kind": "skill", "params": {"range": 7.0, "cooldown": 4.0}},'
	+ '{"id": "summon", "name": "召喚", "kind": "skill", "params": {"monster": "", "count": 3.0}}'
	+ "]}"
)


func before_each() -> void:
	SaveStore.remove_tree(ROOT)
	for path: String in REQUIRED:
		_write(path, REQUIRED[path])


func after_all() -> void:
	SaveStore.remove_tree(ROOT)


func _write(relative: String, text: String) -> void:
	var path: String = ROOT.path_join(relative)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_merges_sections_lists_and_order() -> void:
	_write("stats/a.json", '{"balance": {"alpha": {"x": 1}}}')
	_write("engine/b.json", '{"balance": {"beta": {"y": 2}}}')
	_write(
		"monsters/m1.json",
		'{"bosses": [{"id": "boss_a"}], "mobs": [{"id": "mob_a"}], "minibosses": [{"id": "mini_a"}]}'
	)
	_write("monsters/m2.json", '{"mobs": [{"id": "mob_b"}]}')
	_write("classes/one.json", '{"order": 2, "class": {"id": "c2"}, "passives": [{"id": "p2"}]}')
	_write("classes/two.json", '{"order": 1, "class": {"id": "c1"}, "passives": [{"id": "p1"}]}')
	_write("classes/shared.json", '{"balance": {"player": {"speed": 5}}}')
	_write("skills/k1/s_a.json", '{"id": "s_a"}')
	var loader: DataLoader = DataLoader.load_root(ROOT)
	assert_eq(loader.balance.get("alpha"), {"x": 1.0}, "JSON 的數字讀回來是浮點數")
	assert_eq(loader.balance.get("beta"), {"y": 2.0})
	assert_eq(loader.balance.get("player"), {"speed": 5.0}, "沒有 class 的職業檔只放 balance")
	var ids: Array = loader.monsters.map(func(m: Dictionary) -> String: return m["id"])
	assert_eq(ids, ["mob_a", "mini_a", "boss_a", "mob_b"], "依檔名，每檔一般怪 → 頭目 → 災主")
	var classes: Array = loader.classes.map(func(c: Dictionary) -> String: return c["id"])
	assert_eq(classes, ["c1", "c2"], "職業依 order")
	assert_eq(loader.passives.keys(), ["p1", "p2"], "被動跟著職業的順序")
	assert_true(loader.skills.has("s_a"), "技能讀子目錄")


func test_duplicate_section_is_an_error() -> void:
	_write("stats/a.json", '{"balance": {"alpha": {}}}')
	_write("engine/b.json", '{"balance": {"alpha": {}}}')
	DataLoader.load_root(ROOT)
	assert_push_error("平衡區段重複")


func test_duplicate_monster_id_is_an_error() -> void:
	_write("monsters/m1.json", '{"mobs": [{"id": "mob_a"}]}')
	_write("monsters/m2.json", '{"bosses": [{"id": "mob_a"}]}')
	DataLoader.load_root(ROOT)
	assert_push_error("ID 重複")


func test_duplicate_merged_key_is_an_error() -> void:
	_write("talents/a.json", '{"rules": {}, "nodes": [{"id": "n1"}]}')
	_write("talents/b.json", '{"rules": {}, "nodes": [{"id": "n2"}]}')
	var loader: DataLoader = DataLoader.load_root(ROOT)
	assert_push_error("和同目錄的其他檔重複")
	assert_eq(loader.talents["nodes"].size(), 2, "清單照樣接起來")


func test_entity_files_cannot_hold_balance() -> void:
	_write("world/maps/map_x.json", '{"id": "map_x", "balance": {"gamma": {}}}')
	var loader: DataLoader = DataLoader.load_root(ROOT)
	assert_push_error("不能有 balance")
	assert_false(loader.maps.has("map_x"))


func _monster(fields: String) -> void:
	_write("monsters/abilities.json", ABILITIES)
	_write("monsters/m.json", '{"mobs": [{"id": "mob_a"%s}]}' % fields)


func test_monster_skills_by_id_or_name_with_overrides() -> void:
	_monster(', "skills": ["衝撞", {"id": "charge", "cooldown": 2.0}]')
	var loader: DataLoader = DataLoader.load_root(ROOT)
	var monster: Dictionary = loader.monsters[0]
	var skills: Array = monster["skills"]
	assert_eq(skills.size(), 2)
	assert_eq(str(skills[0]["id"]), "charge", "中文名換成 id")
	assert_eq(float(skills[0]["cooldown"]), 4.0, "沒寫的用預設值")
	assert_eq(float(skills[1]["cooldown"]), 2.0, "覆寫")
	assert_eq(float(skills[1]["range"]), 7.0, "沒覆寫的照預設")
	assert_eq(str(monster["move"]["id"]), "chase", "沒寫 move 是追擊")
	assert_eq(float(monster["cc_resistance"]), 0.0, "沒有沉重")
	assert_false(bool(monster["knockback_immune"]))


func test_misspelled_monster_skill_is_an_error() -> void:
	_monster(', "skills": ["衝装"]')
	DataLoader.load_root(ROOT)
	assert_push_error("unknown ability")


func test_unknown_skill_parameter_is_an_error() -> void:
	_monster(', "skills": [{"id": "charge", "cooldwn": 2.0}]')
	DataLoader.load_root(ROOT)
	assert_push_error("has no parameter")


func test_missing_summon_target_is_an_error() -> void:
	_monster(', "skills": [{"id": "summon", "monster": "mob_missing"}]')
	DataLoader.load_root(ROOT)
	assert_push_error("summon target not found")


func test_old_behavior_field_is_an_error() -> void:
	_monster(', "behavior": "charge"')
	DataLoader.load_root(ROOT)
	assert_push_error("old field")


func test_real_data_loads_like_game_data() -> void:
	var loader: DataLoader = DataLoader.load_root()
	assert_eq(loader.balance.keys().size(), GameData.balance.keys().size())
	assert_eq(loader.monsters, GameData.monsters)
	assert_eq(loader.classes.size(), 2)
	assert_eq(loader.promotions.size(), 2, "2 轉職業另外放，不在選角清單")
	assert_eq(str(loader.classes[0]["id"]), "swordsman", "選角順序：劍士在前")
