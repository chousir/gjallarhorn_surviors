class_name GearText
extends RefCounted
## 永久裝備的顯示文字（裝備頁、背包、比較共用）：名稱與品質色、詳細資料的每一行、比較列的文字。
## 文字走翻譯表；品質色沿用 LootText。

## 比較列的箭頭與顏色。
const UP_COLOR: Color = Color(0.45, 0.85, 0.45)
const DOWN_COLOR: Color = Color(0.95, 0.4, 0.35)
const SAME_COLOR: Color = Color(0.65, 0.66, 0.7)
const STARTER_COLOR: Color = Color(0.75, 0.75, 0.8)
## 以百分比顯示的數值 ID（值是比例）。技能傷害（skill_damage:<技能>）也是百分比。
## 對某種怪、某屬性的傷害（damage_vs:、damage_vs_element:）與種族、屬性抗性（resist_race:、
## resist_element:）也是百分比。
const PERCENT_STATS: Array[String] = [
	"crit_bonus",
	"area_bonus",
	"pierce_bonus",
	"move_speed_bonus",
	"evasion_bonus",
	"hp_pct",
	"dot_bonus",
	"discovery",
	"atk_pct",
	"matk_pct",
	"crit_damage_bonus",
	"melee_range_bonus",
	"silver_gain",
	"xp_gain",
	"pickup_radius",
]
## 以百分比顯示的前綴（值是比例）。
const PERCENT_PREFIXES: Array[String] = [
	StatIds.SKILL_DAMAGE_PREFIX,
	StatIds.DAMAGE_VS_PREFIX,
	StatIds.DAMAGE_VS_ELEMENT_PREFIX,
	StatIds.RESIST_RACE_PREFIX,
	StatIds.RESIST_ELEMENT_PREFIX,
	StatIds.BASIC_ON_HIT_PREFIX,
]
## 顯示到小數一位的數值 ID。
const DECIMAL_STATS: Array[String] = ["armor", "kill_heal", "regen_bonus"]
## 附加能力的詞條文字裡，擲到的目標代入的位置（data/strings 的 GEAR_AFFIX_*）。
const ELEMENT_SLOT: String = "{element}"
const RACE_SLOT: String = "{race}"
## 附加能力的第 4 行（傳說池）用傳說的品質色。
const LEGENDARY_LINE: int = 4
## 比較時忽略的極小差距。
const EPSILON: float = 0.0001


static func name_of(item: Dictionary) -> String:
	return GearItem.display_name(item)


static func color_of(item: Dictionary) -> Color:
	return LootText.quality_color(GearItem.quality(item))


## 「Tier 2　稀有　單手劍」（武器帶武器類別、其他帶部位）。
static func summary(item: Dictionary, catalog: GearCatalog) -> String:
	var base: Dictionary = catalog.base(GearItem.base_id(item))
	var kind: String = (
		TranslationServer.translate("GEAR_WEAPON_" + str(base.get("weapon_class", "")).to_upper())
		if base.has("weapon_class")
		else slot_name(str(base.get("slot", "")))
	)
	return (
		TranslationServer.translate("UI_GEAR_SUMMARY")
		% [
			GearItem.tier(item),
			TranslationServer.translate(GearItem.QUALITY_TEXT_IDS[GearItem.quality(item)]),
			kind
		]
	)


static func slot_name(slot_type: String) -> String:
	return TranslationServer.translate("GEAR_SLOT_" + slot_type.to_upper())


## 裝備欄的名稱（飾品兩欄是「飾品 1」「飾品 2」）。
static func equip_slot_name(equip_slot: String) -> String:
	return TranslationServer.translate("UI_GEAR_EQUIP_SLOT_" + equip_slot.to_upper())


## 戰備值（12.5 這種有小數的顯示一位）。
static func gear_score_text(value: float) -> String:
	return TranslationServer.translate("UI_GEAR_SCORE") % number(value)


## 詳細資料：基礎數值、詞綴、傳說詞綴（單件戰備值與卡片插槽由 GearDetailBox 另外放一行）。
static func detail_lines(item: Dictionary, catalog: GearCatalog) -> PackedStringArray:
	var lines: PackedStringArray = []
	for row: Dictionary in detail_rows(item, catalog):
		lines.append(str(row["text"]))
	return lines


## 詳細資料的每一行：{text, legendary}。附加能力（SX-39）的裝備每一條前面加行號，第 4 行
## legendary = true（用傳說的品質色）；舊裝備照舊：詞綴不加行號，最後是傳說的指定技能傷害。
static func detail_rows(item: Dictionary, catalog: GearCatalog) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var base_stat: String = str(catalog.base(GearItem.base_id(item)).get("stat", ""))
	if not base_stat.is_empty():
		var base_text: String = (
			TranslationServer.translate("GEAR_STAT_" + base_stat.to_upper())
			% roundi(GearItem.base_value(item, catalog))
		)
		rows.append({"text": base_text, "legendary": false})
	var lined: bool = GearItem.has_lines(item)
	var affixes: Array[Dictionary] = GearItem.affixes(item)
	for k: int in affixes.size():
		var text: String = affix_line(affixes[k])
		if lined:
			text = TranslationServer.translate("UI_GEAR_AFFIX_LINE") % [k + 1, text]
		rows.append({"text": text, "legendary": lined and k + 1 == LEGENDARY_LINE})
	var bonus: Dictionary = GearItem.legendary(item)
	if not bonus.is_empty():
		var skill: String = TranslationServer.translate(
			GearItem.skill_name_key(str(bonus.get(GearItem.KEY_SKILL, "")))
		)
		var skill_text: String = (
			TranslationServer.translate("GEAR_AFFIX_SKILL_DAMAGE")
			% [skill, float(bonus.get("value", 0.0)) * 100.0]
		)
		rows.append({"text": skill_text, "legendary": false})
	return rows


## 一個詞綴的文字（GEAR_AFFIX_<ID> 的格式；百分比類 × 100；擲到的屬性或種族代入 {element}、{race}）。
static func affix_line(affix: Dictionary) -> String:
	var stat: String = str(affix.get(GearItem.KEY_STAT, ""))
	var value: float = float(affix.get("value", 0.0))
	if is_percent(stat):
		value *= 100.0
	var format: String = TranslationServer.translate(
		GearItem.affix_text_key(str(affix.get(GearItem.KEY_ID, "")))
	)
	var target: String = stat.get_slice(":", 1) if stat.contains(":") else ""
	format = format.replace(ELEMENT_SLOT, TranslationServer.translate(element_name_key(target)))
	format = format.replace(RACE_SLOT, TranslationServer.translate(target_name_key(target)))
	if format.contains("%d"):
		return format % roundi(value)
	return format % value


## 比較列的數值名稱。
static func stat_name(stat: String) -> String:
	if stat == GearBag.STAT_GEAR_SCORE:
		return TranslationServer.translate("UI_GEAR_SCORE_NAME")
	if stat.begins_with(StatIds.SKILL_DAMAGE_PREFIX):
		var skill: String = stat.substr(StatIds.SKILL_DAMAGE_PREFIX.length())
		return (
			TranslationServer.translate("UI_GEAR_STATNAME_SKILL_DAMAGE")
			% TranslationServer.translate(GearItem.skill_name_key(skill))
		)
	if stat.begins_with(StatIds.DAMAGE_VS_PREFIX):
		var target: String = stat.substr(StatIds.DAMAGE_VS_PREFIX.length())
		return (
			TranslationServer.translate("UI_GEAR_STATNAME_DAMAGE_VS")
			% TranslationServer.translate(target_name_key(target))
		)
	if stat.begins_with(StatIds.DAMAGE_VS_ELEMENT_PREFIX):
		var element: String = stat.substr(StatIds.DAMAGE_VS_ELEMENT_PREFIX.length())
		return (
			TranslationServer.translate("UI_GEAR_STATNAME_DAMAGE_VS")
			% TranslationServer.translate(element_name_key(element))
		)
	if stat.begins_with(StatIds.RESIST_RACE_PREFIX):
		var race: String = stat.substr(StatIds.RESIST_RACE_PREFIX.length())
		return (
			TranslationServer.translate("UI_GEAR_STATNAME_RESIST")
			% TranslationServer.translate(target_name_key(race))
		)
	if stat.begins_with(StatIds.RESIST_ELEMENT_PREFIX):
		var element: String = stat.substr(StatIds.RESIST_ELEMENT_PREFIX.length())
		return (
			TranslationServer.translate("UI_GEAR_STATNAME_RESIST")
			% TranslationServer.translate(element_name_key(element))
		)
	if stat.begins_with(StatIds.BASIC_ON_HIT_PREFIX):
		var status: String = stat.substr(StatIds.BASIC_ON_HIT_PREFIX.length())
		return (
			TranslationServer.translate("UI_GEAR_STATNAME_BASIC_ON_HIT")
			% TranslationServer.translate("STATUS_" + status.to_upper())
		)
	return TranslationServer.translate("UI_GEAR_STATNAME_" + stat.to_upper())


## 屬性的名稱鍵（ELEMENT_）。
static func element_name_key(element: String) -> String:
	return "ELEMENT_" + element.to_upper()


## 「對某種怪的傷害」目標的名稱鍵：種族是 RACE_，階級是 CARD_TARGET_。
static func target_name_key(target: String) -> String:
	var races: Variant = GameData.balance.get(CardCatalog.KEY_RACES, [])
	if races is Array and (races as Array).has(target):
		return "RACE_" + target.to_upper()
	return "CARD_TARGET_" + target.to_upper()


## 比較列的一個值（百分比類 × 100 加 %；護甲一位小數；其他整數，戰備值有小數時一位）。
static func stat_value(stat: String, value: float) -> String:
	if is_percent(stat):
		return "%.1f%%" % (value * 100.0)
	if DECIMAL_STATS.has(stat):
		return "%.1f" % value
	return number(value)


## 以百分比顯示的數值（PERCENT_STATS，或開頭是 PERCENT_PREFIXES 之一）。
static func is_percent(stat: String) -> bool:
	if PERCENT_STATS.has(stat):
		return true
	for prefix: String in PERCENT_PREFIXES:
		if stat.begins_with(prefix):
			return true
	return false


## 比較列的差距：「▲5」「▼2.5%」「＝」。
static func delta_text(stat: String, before: float, after: float) -> String:
	var delta: float = after - before
	if absf(delta) < EPSILON:
		return TranslationServer.translate("UI_GEAR_SAME")
	return ("▲" if delta > 0.0 else "▼") + stat_value(stat, absf(delta))


static func delta_color(before: float, after: float) -> Color:
	var delta: float = after - before
	if absf(delta) < EPSILON:
		return SAME_COLOR
	return UP_COLOR if delta > 0.0 else DOWN_COLOR


## 整數就不帶小數，否則一位小數。
static func number(value: float) -> String:
	if absf(value - roundf(value)) < EPSILON:
		return "%d" % roundi(value)
	return "%.1f" % value
