extends SceneTree
## 把 GameData 載入後的全部內容輸出成一個 JSON 檔（鍵依載入順序，不排序）。
## 用途：資料檔搬移、改格式前後各輸出一次，比對內容完全相同。
## 用法：Godot --headless --path . --script res://tools/dump_game_data.gd -- <輸出路徑> [--strip-names]
## --strip-names：拿掉每一筆資料的 name、desc 欄位（只給翻譯表同步用，遊戲讀翻譯表）。

const FIELDS: PackedStringArray = [
	"balance",
	"monsters",
	"monster_abilities",
	"classes",
	"skills",
	"skill_tags",
	"affixes",
	"run_items",
	"gods",
	"potions",
	"passives",
	"maps",
	"appearance",
	"hub",
	"expeditions",
	"equipment_bases",
	"equipment_affixes",
	"cards",
	"ores",
	"talents",
	"achievements",
	"pets",
]

const STRIPPED_KEYS: PackedStringArray = ["name", "desc"]

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("[dump_game_data] 缺少輸出路徑")
		quit(2)
		return true
	var data: Node = root.get_node("GameData")
	var result: Dictionary = {}
	for field: String in FIELDS:
		result[field] = data.get(field)
	if args.has("--strip-names"):
		result = _strip(result, STRIPPED_KEYS)
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t", false))
	file.close()
	print("[dump_game_data] FINISHED %s" % args[0])
	quit(0)
	return true


func _strip(value: Variant, keys: PackedStringArray) -> Variant:
	if value is Dictionary:
		var copy: Dictionary = {}
		for k: Variant in value:
			if not keys.has(str(k)):
				copy[k] = _strip(value[k], keys)
		return copy
	if value is Array:
		var list: Array = []
		for item: Variant in value:
			list.append(_strip(item, keys))
		return list
	return value
