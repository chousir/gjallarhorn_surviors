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


func test_real_data_loads_like_game_data() -> void:
	var loader: DataLoader = DataLoader.load_root()
	assert_eq(loader.balance.keys().size(), GameData.balance.keys().size())
	assert_eq(loader.monsters, GameData.monsters)
	assert_eq(loader.classes.size(), 2)
	assert_eq(str(loader.classes[0]["id"]), "swordsman", "選角順序：劍士在前")
