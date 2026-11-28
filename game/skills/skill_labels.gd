class_name SkillLabels
extends RefCounted
## 技能的顯性欄位（SX-28）組成的標示：「範圍・物理／吃 ATK・光環・火屬性・範圍內全部」。
## 升級卡（新技能卡與強化卡）與技能 tooltip 共用。欄位值是 ID，顯示文字走翻譯表
## （TAG_、SKILL_CATEGORY_、SKILL_RANGE_、SKILL_ELEMENT_、SKILL_TARGET_ 加上大寫的值）；
## 欄位缺少時不列那一項。不依賴場景樹。

const SEPARATOR: String = "・"
## 技能資料的欄位 → 翻譯鍵的前綴（依顯示順序；類型另外處理）。
const FIELD_PREFIXES: Dictionary[String, String] = {
	"damage_category": "SKILL_CATEGORY_",
	"range_style": "SKILL_RANGE_",
	"element": "SKILL_ELEMENT_",
	"target_rule": "SKILL_TARGET_",
}
const TYPE_FIELD: String = "skill_type"
const TYPE_PREFIX: String = "TAG_"
## 升級卡的第一行放幾項（傷害種類、距離種類）。
const CARD_FIRST_LINE: int = 2


## 標示文字（一行）。with_type：開頭加上類型（卡片的副標已經寫了類型時不加）。
static func line(data: Dictionary, with_type: bool = true) -> String:
	return SEPARATOR.join(parts(data, with_type))


## 升級卡用的兩行（不含類型；卡片窄，一行放不下）：「物理／吃 ATK・光環」換行「火屬性・範圍內全部」。
static func card_text(data: Dictionary) -> String:
	var items: PackedStringArray = parts(data, false)
	if items.size() <= CARD_FIRST_LINE:
		return SEPARATOR.join(items)
	return (
		SEPARATOR.join(items.slice(0, CARD_FIRST_LINE))
		+ "\n"
		+ SEPARATOR.join(items.slice(CARD_FIRST_LINE))
	)


## tooltip 用的兩行（含類型）：「單體・物理／吃 ATK・近戰」「無屬性・單一目標」（一行會在詞中間斷開）。
## 沒有任何欄位時回傳空陣列。
static func tooltip_lines(data: Dictionary) -> PackedStringArray:
	var items: PackedStringArray = parts(data, true)
	var split: int = CARD_FIRST_LINE + (1 if data.has(TYPE_FIELD) else 0)
	if items.size() <= split:
		return [SEPARATOR.join(items)] if not items.is_empty() else PackedStringArray()
	return [SEPARATOR.join(items.slice(0, split)), SEPARATOR.join(items.slice(split))]


## 各項的顯示文字（依顯示順序）。
static func parts(data: Dictionary, with_type: bool = true) -> PackedStringArray:
	var result: PackedStringArray = []
	if with_type and data.has(TYPE_FIELD):
		result.append(_tr(TYPE_PREFIX + str(data[TYPE_FIELD]).to_upper()))
	for field: String in FIELD_PREFIXES:
		if data.has(field):
			result.append(_tr(FIELD_PREFIXES[field] + str(data[field]).to_upper()))
	return result


## 某個欄位的某個值的翻譯鍵（測試用：每個 enum 值都要有翻譯）；不是顯性欄位時回傳空字串。
static func key_of(field: String, value: String) -> String:
	if field == TYPE_FIELD:
		return TYPE_PREFIX + value.to_upper()
	return FIELD_PREFIXES[field] + value.to_upper() if FIELD_PREFIXES.has(field) else ""


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
