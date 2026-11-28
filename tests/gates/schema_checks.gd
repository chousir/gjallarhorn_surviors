extends RefCounted
## 簡易 JSON Schema 驗證器（draft-07 的子集；test_gate_schema 用）。不依賴場景樹。
##
## 支援的關鍵字：type（字串或陣列；integer 是沒有小數的數字）、enum、minimum、maximum、required、
## properties、additionalProperties（false、true 或一個 schema）、items、minItems、maxItems、
## $ref（只認 "#/definitions/<名稱>"）。其他鍵（description、x-impact、x-spec、x-unit、x-data）是說明，不驗證。
## 任何物件都可以有 _doc 字串（資料檔的說明），不必寫進 schema。

const DOC_KEY: String = "_doc"
const REF_PREFIX: String = "#/definitions/"
## 說明類的鍵：每個 properties 底下的欄位都要有 description。
const DESCRIPTION_KEY: String = "description"


## value 是否符合 schema；回傳問題清單（「路徑：原因」）。root 是 $ref 查 definitions 用的整份 schema。
static func validate(
	value: Variant, schema: Dictionary, root: Dictionary, path: String = "$"
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var resolved: Dictionary = _resolve(schema, root)
	if resolved.is_empty() and schema.has("$ref"):
		problems.append("%s：找不到 %s" % [path, schema["$ref"]])
		return problems
	if resolved.has("type") and not _type_matches(value, resolved["type"]):
		problems.append("%s：型別應為 %s，實際是 %s" % [path, resolved["type"], _type_name(value)])
		return problems
	if resolved.has("enum") and not _in_enum(value, resolved["enum"]):
		problems.append("%s：%s 不在 %s 之中" % [path, JSON.stringify(value), resolved["enum"]])
	if value is float or value is int:
		problems.append_array(_check_range(float(value), resolved, path))
	if value is Dictionary:
		problems.append_array(_check_object(value, resolved, root, path))
	if value is Array:
		problems.append_array(_check_array(value, resolved, root, path))
	return problems


## schema 本身的寫法：每個 properties 底下的欄位都有 description，$ref 都找得到。
static func undocumented(
	schema: Dictionary, root: Dictionary, path: String = "#"
) -> PackedStringArray:
	var problems: PackedStringArray = []
	if schema.has("$ref") and _resolve(schema, root).is_empty():
		problems.append("%s：找不到 %s" % [path, schema["$ref"]])
	var properties: Variant = schema.get("properties", {})
	if properties is Dictionary:
		for key: Variant in properties:
			var child: Variant = (properties as Dictionary)[key]
			var child_path: String = "%s.%s" % [path, key]
			if not child is Dictionary:
				problems.append("%s：不是物件" % child_path)
				continue
			if not (child as Dictionary).has(DESCRIPTION_KEY):
				problems.append("%s：缺少 description" % child_path)
			problems.append_array(undocumented(child, root, child_path))
	for key: String in ["items", "additionalProperties"]:
		if schema.get(key) is Dictionary:
			problems.append_array(undocumented(schema[key], root, "%s.%s" % [path, key]))
	var definitions: Variant = schema.get("definitions", {})
	if definitions is Dictionary:
		for key: Variant in definitions:
			if (definitions as Dictionary)[key] is Dictionary:
				problems.append_array(
					undocumented((definitions as Dictionary)[key], root, "#/definitions/%s" % key)
				)
	return problems


static func _resolve(schema: Dictionary, root: Dictionary) -> Dictionary:
	if not schema.has("$ref"):
		return schema
	var ref: String = str(schema["$ref"])
	if not ref.begins_with(REF_PREFIX):
		return {}
	var definitions: Variant = root.get("definitions", {})
	if not definitions is Dictionary:
		return {}
	var target: Variant = (definitions as Dictionary).get(ref.trim_prefix(REF_PREFIX))
	return target if target is Dictionary else {}


static func _check_range(number: float, schema: Dictionary, path: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	if schema.has("minimum") and number < float(schema["minimum"]):
		problems.append("%s：%s 小於下限 %s" % [path, number, schema["minimum"]])
	if schema.has("maximum") and number > float(schema["maximum"]):
		problems.append("%s：%s 大於上限 %s" % [path, number, schema["maximum"]])
	return problems


static func _check_object(
	object: Dictionary, schema: Dictionary, root: Dictionary, path: String
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var properties: Dictionary = schema.get("properties", {})
	for key: Variant in schema.get("required", []):
		if not object.has(key):
			problems.append("%s：缺少必要欄位 %s" % [path, key])
	var extra: Variant = schema.get("additionalProperties", true)
	for key: Variant in object:
		var name: String = str(key)
		var child_path: String = "%s.%s" % [path, name]
		if properties.has(name):
			problems.append_array(validate(object[key], properties[name], root, child_path))
		elif name == DOC_KEY:
			if not object[key] is String:
				problems.append("%s：_doc 要是字串" % child_path)
		elif extra is bool and not extra:
			problems.append("%s：未記載的欄位" % child_path)
		elif extra is Dictionary:
			problems.append_array(validate(object[key], extra, root, child_path))
	return problems


static func _check_array(
	array: Array, schema: Dictionary, root: Dictionary, path: String
) -> PackedStringArray:
	var problems: PackedStringArray = []
	if schema.has("minItems") and array.size() < int(schema["minItems"]):
		problems.append("%s：至少 %s 個元素，實際 %d" % [path, schema["minItems"], array.size()])
	if schema.has("maxItems") and array.size() > int(schema["maxItems"]):
		problems.append("%s：最多 %s 個元素，實際 %d" % [path, schema["maxItems"], array.size()])
	if schema.get("items") is Dictionary:
		for index: int in array.size():
			problems.append_array(
				validate(array[index], schema["items"], root, "%s[%d]" % [path, index])
			)
	return problems


static func _type_matches(value: Variant, expected: Variant) -> bool:
	if expected is Array:
		for one: Variant in expected:
			if _type_matches(value, one):
				return true
		return false
	match str(expected):
		"object":
			return value is Dictionary
		"array":
			return value is Array
		"string":
			return value is String
		"boolean":
			return value is bool
		"number":
			return value is float or value is int
		"integer":
			return (value is float or value is int) and float(value) == floorf(float(value))
		"null":
			return value == null
	return false


static func _type_name(value: Variant) -> String:
	if value is Dictionary:
		return "object"
	if value is Array:
		return "array"
	if value is String:
		return "string"
	if value is bool:
		return "boolean"
	if value is float or value is int:
		return "number"
	return "null" if value == null else type_string(typeof(value))


## enum 比對：數字用數值比（JSON 讀回的整數是浮點數），其他用相等。
static func _in_enum(value: Variant, options: Variant) -> bool:
	if not options is Array:
		return false
	for option: Variant in options:
		if (value is float or value is int) and (option is float or option is int):
			if float(value) == float(option):
				return true
		elif typeof(value) == typeof(option) and value == option:
			return true
	return false
