class_name CharacterProfile
extends RefCounted
## 創角的規則（S1.2-01～02）：名稱檢查、外觀選項的查詢、組出交給 SaveRepository.create_character 的資料。
## 外觀選項來自 data/engine/appearance.json（GameData.appearance），由呼叫端傳進來，所以可以直接測試。

## 名稱檢查的結果（翻譯表的 ID；空字串 = 可以用）。
const NAME_OK: String = ""
const NAME_EMPTY: String = "UI_CREATE_NAME_EMPTY"
const NAME_TOO_LONG: String = "UI_CREATE_NAME_TOO_LONG"
const NAME_INVALID: String = "UI_CREATE_NAME_INVALID"


## 去掉前後空白後的名稱。
static func clean_name(raw: String) -> String:
	return raw.strip_edges()


## 檢查名稱：去掉前後空白後不可為空、不可超過 max_length 個字、不可有控制字元。
static func validate_name(raw: String, max_length: int) -> String:
	var cleaned: String = clean_name(raw)
	if cleaned.is_empty():
		return NAME_EMPTY
	if cleaned.length() > max_length:
		return NAME_TOO_LONG
	for i: int in cleaned.length():
		if cleaned.unicode_at(i) < 0x20 or cleaned.unicode_at(i) == 0x7f:
			return NAME_INVALID
	return NAME_OK


## 性別 ID 的清單（依資料順序）。
static func gender_ids(appearance: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for entry: Variant in appearance.get("genders", []):
		if entry is Dictionary:
			result.append(str((entry as Dictionary).get("id", "")))
	return result


## 某個性別的髮型清單（每筆有 id 與灰盒的 parts）。
static func hair_styles(appearance: Dictionary, gender: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in appearance.get("genders", []):
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == gender:
			for style: Variant in (entry as Dictionary).get("hair_styles", []):
				if style is Dictionary:
					result.append(style)
	return result


## 髮型的資料；索引超出範圍時用第一個（存檔被改過、或髮型數量改了）。
static func hair_style(appearance: Dictionary, gender: String, index: int) -> Dictionary:
	var styles: Array[Dictionary] = hair_styles(appearance, gender)
	if styles.is_empty():
		return {}
	return styles[index] if index >= 0 and index < styles.size() else styles[0]


## 組出新角色的資料（SaveSchema.new_character 的 profile）。
## 創角沒用完的點數留在 unspent_points（之後在角色面板分配）。
static func build(
	raw_name: String,
	class_id: String,
	gender: String,
	hair: int,
	hair_color: String,
	outfit_color: String,
	allocation: AttributeAllocation
) -> Dictionary:
	return {
		"name": clean_name(raw_name),
		"class_id": class_id,
		"gender": gender,
		"appearance": {"hair": hair, "hair_color": hair_color, "outfit_color": outfit_color},
		"attributes": allocation.to_dictionary(),
		"unspent_points": allocation.remaining,
	}
