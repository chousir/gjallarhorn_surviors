extends SceneTree
## 由 docs/schema/ 與 data/ 產生調參指南 docs/BALANCE_GUIDE.md（不要手改，改 schema 再重產）：
## 1. 數值核心：每個 schema 的每個欄位，寫意義、型別、單位、範圍、調大調小的影響、對應的規格或公式
##    （description、x-unit、minimum／maximum／enum、x-impact、x-spec）。不寫現值，現值看調參工作台。
## 2. 其他區段：資料檔的 balance 區段裡沒有 schema 逐欄記載的（引擎與呈現類），加上幾個不在 balance
##    裡的引擎資料檔，自動列出欄位與型別，附上資料裡的 _doc。
## 3. 資料檔一覽：每個資料檔的最上層鍵與管它的 schema。
## 用法：
##   Godot --headless --path . --script res://tools/gen_balance_guide.gd
##   Godot --headless --path . --script res://tools/gen_balance_guide.gd -- --check=1
##     只檢查 docs/BALANCE_GUIDE.md 是不是最新（不一致時 push_error、離開碼 1；check.ps1 會跑）。

const SCHEMA_DIR: String = "res://docs/schema"
const SCHEMA_SUFFIX: String = ".schema.json"
const DATA_DIR: String = "res://data"
const OUTPUT: String = "res://docs/BALANCE_GUIDE.md"
const SKIP_DIRS: PackedStringArray = ["strings"]
## 不在 balance 區段、但屬於引擎與呈現類的資料檔：整個檔列出欄位。
const ENGINE_FILES: PackedStringArray = ["data/engine/appearance.json", "data/world/hub.json"]
const DOC_KEY: String = "_doc"
const MAX_DEPTH: int = 5
const TYPE_NAMES: Dictionary = {
	"object": "物件",
	"array": "陣列",
	"number": "數字",
	"integer": "整數",
	"string": "字串",
	"boolean": "布林",
}

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var check: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--check=1":
			check = true
	var text: String = build()
	if check:
		var current: String = FileAccess.get_file_as_string(OUTPUT)
		if current != text:
			push_error(
				"[gen_balance_guide] docs/BALANCE_GUIDE.md 不是最新：重跑 tools/gen_balance_guide.gd"
			)
			quit(1)
			return true
		print("[gen_balance_guide] FINISHED 調參指南是最新的")
		quit(0)
		return true
	var file: FileAccess = FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		push_error("[gen_balance_guide] 寫不進 %s" % OUTPUT)
		quit(1)
		return true
	file.store_string(text)
	file.close()
	print("[gen_balance_guide] FINISHED 寫入 %s（%d 字）" % [OUTPUT, text.length()])
	quit(0)
	return true


func build() -> String:
	var schemas: Array[Dictionary] = _schemas()
	var lines: PackedStringArray = []
	lines.append("# 調參指南")
	lines.append("")
	lines.append("由 `tools/gen_balance_guide.gd` 從 `docs/schema/` 與 `data/` 產生，**不要手改**：")
	lines.append(
		"改 schema 的說明（`description`、`x-impact`、`x-unit`、`x-spec`）後重跑，`check.ps1` 會檢查是不是最新。"
	)
	lines.append("")
	lines.append("- 現值與即時試算：瀏覽器開 `tools/balance_workbench.html`（調參工作台）。")
	lines.append("- 公式與測試向量：`docs/design/03-formulas.md`；規格：`docs/design/01-spec.md`。")
	lines.append("- 改了資料：`check.ps1` 的資料閘門（`tests/gates/test_gate_schema.gd`）照 schema 檢查型別與範圍。")
	lines.append("")
	lines.append("## 1. 數值核心")
	lines.append("")
	for schema: Dictionary in schemas:
		_append_schema(lines, schema)
	lines.append("## 2. 其他區段（引擎與呈現）")
	lines.append("")
	lines.append("沒有 schema 逐欄記載的區段：只列欄位與型別（陣列的元素合併列出），說明是資料裡的 `_doc`。")
	lines.append("")
	_append_engine_sections(lines, schemas)
	lines.append("## 3. 資料檔一覽")
	lines.append("")
	lines.append("| 資料檔 | 最上層 | balance 區段 | schema |")
	lines.append("| --- | --- | --- | --- |")
	for path: String in _data_files():
		var data: Variant = _load_json("res://" + path)
		if not data is Dictionary:
			continue
		var balance: Variant = (data as Dictionary).get("balance", {})
		var sections: PackedStringArray = []
		if balance is Dictionary:
			for key: String in balance:
				sections.append(key)
		var top: PackedStringArray = []
		for key: String in data:
			if key != "balance":
				top.append(key)
		lines.append(
			(
				"| `%s` | %s | %s | %s |"
				% [
					path,
					_join_code(top),
					_join_code(sections),
					(
						_schema_for(path, schemas).get_file()
						if _schema_for(path, schemas) != ""
						else "—"
					)
				]
			)
		)
	lines.append("")
	return "\n".join(lines)


func _append_schema(lines: PackedStringArray, entry: Dictionary) -> void:
	var schema: Dictionary = entry["schema"]
	lines.append("### %s" % str(schema.get("title", entry["path"].get_file())))
	lines.append("")
	lines.append(_cell(str(schema.get("description", ""))))
	lines.append("")
	var data_paths: PackedStringArray = []
	for pattern: Variant in schema.get("x-data", []):
		data_paths.append("`%s`" % str(pattern))
	lines.append("- 資料檔：%s；schema：`%s`" % ["、".join(data_paths), entry["path"]])
	if schema.has("x-spec"):
		lines.append("- 規格：%s" % _cell(str(schema["x-spec"])))
	lines.append("")
	lines.append("| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |")
	lines.append("| --- | --- | --- | --- | --- | --- | --- |")
	_walk(schema, "", schema, lines, 0)
	lines.append("")


func _walk(
	schema: Dictionary, path: String, root: Dictionary, lines: PackedStringArray, depth: int
) -> void:
	if depth > MAX_DEPTH * 2:
		return
	var properties: Variant = schema.get("properties", {})
	if properties is Dictionary:
		for key: String in properties:
			var child: Dictionary = _resolve(properties[key], root)
			var child_path: String = key if path.is_empty() else "%s.%s" % [path, key]
			lines.append(_schema_row(child_path, child))
			_descend(child, child_path, root, lines, depth + 1)


func _descend(
	schema: Dictionary, path: String, root: Dictionary, lines: PackedStringArray, depth: int
) -> void:
	_walk(schema, path, root, lines, depth)
	var items: Variant = schema.get("items")
	if items is Dictionary:
		var resolved: Dictionary = _resolve(items, root)
		_walk(resolved, path + "[]", root, lines, depth)
	var extra: Variant = schema.get("additionalProperties")
	if extra is Dictionary:
		var resolved_extra: Dictionary = _resolve(extra, root)
		_walk(resolved_extra, path + ".<鍵>", root, lines, depth)


func _schema_row(path: String, schema: Dictionary) -> String:
	return (
		"| `%s` | %s | %s | %s | %s | %s | %s |"
		% [
			path,
			_type_text(schema),
			_cell(str(schema.get("description", ""))),
			_cell(str(schema.get("x-unit", ""))),
			_range_text(schema),
			_cell(str(schema.get("x-impact", ""))),
			_cell(str(schema.get("x-spec", ""))),
		]
	)


func _type_text(schema: Dictionary) -> String:
	if schema.has("enum"):
		return "選項"
	var kind: Variant = schema.get("type", "")
	if kind is Array:
		var names: PackedStringArray = []
		for each: Variant in kind:
			names.append(str(TYPE_NAMES.get(str(each), str(each))))
		return "／".join(names)
	return str(TYPE_NAMES.get(str(kind), str(kind)))


func _range_text(schema: Dictionary) -> String:
	var parts: PackedStringArray = []
	if schema.has("enum"):
		var options: PackedStringArray = []
		for option: Variant in schema["enum"]:
			options.append("`%s`" % _number_text(option))
		parts.append("、".join(options))
	var low: bool = schema.has("minimum")
	var high: bool = schema.has("maximum")
	if low and high:
		parts.append("%s～%s" % [_number_text(schema["minimum"]), _number_text(schema["maximum"])])
	elif low:
		parts.append("≥ %s" % _number_text(schema["minimum"]))
	elif high:
		parts.append("≤ %s" % _number_text(schema["maximum"]))
	if schema.has("minItems") or schema.has("maxItems"):
		var least: String = _number_text(schema.get("minItems", 0))
		var most: String = _number_text(schema.get("maxItems", "∞"))
		parts.append(("%s 筆" % least) if least == most else ("%s～%s 筆" % [least, most]))
	return "；".join(parts)


func _append_engine_sections(lines: PackedStringArray, schemas: Array[Dictionary]) -> void:
	for path: String in _data_files():
		var data: Variant = _load_json("res://" + path)
		if not data is Dictionary:
			continue
		var schema_path: String = _schema_for(path, schemas)
		var balance_schema: Dictionary = {}
		var root: Dictionary = {}
		if schema_path != "":
			root = _schema_by_path(schema_path, schemas)
			var properties: Dictionary = root.get("properties", {})
			balance_schema = _resolve(properties.get("balance", {}), root).get("properties", {})
		var balance: Variant = (data as Dictionary).get("balance", {})
		if balance is Dictionary:
			for section: String in balance:
				var detailed: Dictionary = _resolve(balance_schema.get(section, {}), root)
				if _documents_fields(detailed):
					continue
				_append_section(lines, "`%s` → `balance.%s`" % [path, section], balance[section])
		if ENGINE_FILES.has(path):
			_append_section(lines, "`%s`" % path, data)


## schema 有逐欄記載（properties，或對照表的 additionalProperties 是一個 schema）。
func _documents_fields(schema: Dictionary) -> bool:
	return (
		not (schema.get("properties", {}) as Dictionary).is_empty()
		or schema.get("additionalProperties") is Dictionary
	)


func _append_section(lines: PackedStringArray, title: String, value: Variant) -> void:
	lines.append("### %s" % title)
	lines.append("")
	if value is Dictionary and (value as Dictionary).has(DOC_KEY):
		lines.append(_cell(str(value[DOC_KEY])))
		lines.append("")
	lines.append("| 欄位 | 型別 |")
	lines.append("| --- | --- |")
	var rows: PackedStringArray = []
	_list_fields(value, "", rows, 0)
	if rows.is_empty():
		rows.append("| （整個值） | %s |" % _value_type(value))
	lines.append_array(rows)
	lines.append("")


func _list_fields(value: Variant, path: String, rows: PackedStringArray, depth: int) -> void:
	if depth >= MAX_DEPTH:
		return
	if value is Dictionary:
		for key: String in value:
			if key == DOC_KEY:
				continue
			var child_path: String = key if path.is_empty() else "%s.%s" % [path, key]
			rows.append("| `%s` | %s |" % [child_path, _value_type(value[key])])
			_list_fields(value[key], child_path, rows, depth + 1)
	elif value is Array:
		var merged: Dictionary = {}
		for element: Variant in value:
			if element is Dictionary:
				for key: String in element:
					if not merged.has(key):
						merged[key] = element[key]
		if not merged.is_empty():
			_list_fields(merged, path + "[]", rows, depth + 1)


func _value_type(value: Variant) -> String:
	if value is Dictionary:
		return "物件"
	if value is Array:
		var kinds: PackedStringArray = []
		for element: Variant in value:
			var kind: String = _value_type(element)
			if not kinds.has(kind):
				kinds.append(kind)
		return "陣列" if kinds.is_empty() else "陣列（%s）" % "／".join(kinds)
	if value is bool:
		return "布林"
	if value is float or value is int:
		return "數字"
	if value is String:
		return "字串"
	return "空值"


func _schemas() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var names: PackedStringArray = DirAccess.get_files_at(SCHEMA_DIR)
	names.sort()
	for name: String in names:
		if not name.ends_with(SCHEMA_SUFFIX):
			continue
		var path: String = SCHEMA_DIR.path_join(name)
		var schema: Variant = _load_json(path)
		if schema is Dictionary:
			result.append({"path": path.trim_prefix("res://"), "schema": schema})
	return result


func _schema_by_path(path: String, schemas: Array[Dictionary]) -> Dictionary:
	for entry: Dictionary in schemas:
		if entry["path"] == path:
			return entry["schema"]
	return {}


## 管這個資料檔的 schema 路徑（x-data 可用 * 萬用字元）；沒有時空字串。
func _schema_for(data_path: String, schemas: Array[Dictionary]) -> String:
	for entry: Dictionary in schemas:
		for pattern: Variant in (entry["schema"] as Dictionary).get("x-data", []):
			if data_path.match(str(pattern)):
				return entry["path"]
	return ""


func _resolve(schema: Variant, root: Dictionary) -> Dictionary:
	if not schema is Dictionary:
		return {}
	var node: Dictionary = schema
	if not node.has("$ref"):
		return node
	var target: String = str(node["$ref"]).trim_prefix("#/definitions/")
	var merged: Dictionary = (root.get("definitions", {}) as Dictionary).get(target, {}).duplicate()
	for key: String in node:
		if key != "$ref":
			merged[key] = node[key]
	return merged


func _data_files() -> PackedStringArray:
	var result: PackedStringArray = []
	_collect(DATA_DIR, result)
	result.sort()
	return result


func _collect(directory: String, result: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(directory):
		if file.get_extension() == "json":
			result.append(directory.path_join(file).trim_prefix("res://"))
	for child: String in DirAccess.get_directories_at(directory):
		if not SKIP_DIRS.has(child):
			_collect(directory.path_join(child), result)


func _load_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _join_code(keys: PackedStringArray) -> String:
	if keys.is_empty():
		return "—"
	var wrapped: PackedStringArray = []
	for key: String in keys:
		wrapped.append("`%s`" % key)
	return "、".join(wrapped)


## 表格儲存格：去掉換行、跳脫直線。
func _cell(text: String) -> String:
	return text.replace("\r", "").replace("\n", " ").replace("|", "\\|")


func _number_text(value: Variant) -> String:
	if value is float and is_equal_approx(value, roundf(value)) and absf(value) < 1.0e15:
		return str(int(value))
	return str(value)
