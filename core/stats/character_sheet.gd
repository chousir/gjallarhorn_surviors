class_name CharacterSheet
extends RefCounted
## 角色檔 → 戰鬥數值（S1.1-04、SV-13 狀態頁）。不依賴場景樹。
##
## - 角色檔的 attributes（已分配的六項素質）與 base_level 換成 CharacterStats（角色面板與遠征共用）。
## - 角色面板的配點：從角色檔建 AttributeAllocation（下限 = 已存檔的值、點數 = unspent_points），
##   確定後寫回角色檔（commit）。
## - 狀態頁的衍生數值總覽（derived）：每一列是 {id, value}，顯示文字走翻譯表
##   （UI_STAT_<ID> 是名稱、UI_STAT_<ID>_VALUE 是數值的格式）。

const KEY_ATTRIBUTES: String = "attributes"
const KEY_UNSPENT: String = "unspent_points"
const KEY_BASE_LEVEL: String = "base_level"
const KEY_CLASS_ID: String = "class_id"
## derived 每一列的鍵。
const KEY_ID: String = "id"
const KEY_VALUE: String = "value"
## 衍生數值總覽的列（順序就是顯示順序）。
const DERIVED_IDS: Array[String] = [
	"max_hp",
	"atk",
	"matk",
	"haste",
	"cooldown",
	"attack_interval",
	"cast_single",
	"cast_area",
	"crit_rate",
	"crit_damage",
	"double_cast",
	"evasion",
	"armor",
	"def",
	"regen",
	"heal",
]


## 角色檔的已分配素質（StatIds.ATTRIBUTES 的字串 → 值）；缺的項目用 config.initial_value。
## config：平衡區段 attributes 區段。
static func attributes_of(character: Dictionary, config: Dictionary) -> Dictionary:
	var saved: Variant = character.get(KEY_ATTRIBUTES, {})
	var source: Dictionary = saved if saved is Dictionary else {}
	var initial: int = int(config.get("initial_value", 1))
	var result: Dictionary = {}
	for stat_id: StringName in StatIds.ATTRIBUTES:
		result[String(stat_id)] = int(source.get(String(stat_id), initial))
	return result


## 角色檔的戰鬥數值（職業資料 + 已分配素質 + 穿著的永久裝備）。balance：平衡區段 的全部內容；
## account：帳號檔（倉庫）；catalog 為 null 時不套裝備（武器類別與持盾用職業的預設值）。
static func stats_of(
	character: Dictionary,
	class_data: Dictionary,
	balance: Dictionary,
	account: Dictionary = {},
	catalog: GearCatalog = null
) -> CharacterStats:
	var stats: CharacterStats = CharacterStats.new(
		class_data, attributes_of(character, _section(balance, "attributes")), balance
	)
	if catalog != null:
		GearLoadout.apply(stats, GearLoadout.worn_items(account, character), catalog, class_data)
	return stats


## 把六項素質換成 values（取代原本的素質修正）。values 的鍵可以是 String 或 StringName。
## 呼叫端改完要自己重算受影響的數值（例如 Battle.refresh_stats）。
static func set_attributes(block: StatBlock, values: Dictionary) -> void:
	block.remove_by_source(CharacterStats.ATTRIBUTE_SOURCE)
	for stat_id: StringName in StatIds.ATTRIBUTES:
		var value: Variant = values.get(String(stat_id), values.get(stat_id, 0.0))
		block.add_modifier(
			Modifier.flat(
				stat_id,
				float(value),
				CharacterStats.ATTRIBUTE_SOURCE,
				Modifier.SourceKind.ATTRIBUTE
			)
		)


## 角色面板的配點：下限 = 已存檔的值，可分配的點數 = unspent_points。
static func allocation_of(character: Dictionary, config: Dictionary) -> AttributeAllocation:
	return AttributeAllocation.new(
		attributes_of(character, config), maxi(0, int(character.get(KEY_UNSPENT, 0))), config
	)


## 把配點的結果寫回角色檔（直接改 character；存檔由呼叫端負責）。
static func commit(character: Dictionary, allocation: AttributeAllocation) -> void:
	character[KEY_ATTRIBUTES] = allocation.to_dictionary()
	character[KEY_UNSPENT] = allocation.remaining


## 狀態頁的衍生數值（本局等級 1、含穿著的永久裝備；不含局內的道具、神祇與卡片）。
## 回傳 DERIVED_IDS 順序的 [{id, value}]；百分比類是比例（0.1 = 10%）。
static func derived(
	stats: CharacterStats, base_level: int, balance: Dictionary
) -> Array[Dictionary]:
	var weapons: Dictionary = _section(balance, "weapon_classes")
	var weapon: Variant = weapons.get(stats.weapon_class, {})
	var weapon_interval: float = float(
		(weapon as Dictionary).get("attack_interval", 1.0) if weapon is Dictionary else 1.0
	)
	var haste: float = stats.haste()
	var values: Dictionary[String, float] = {
		"max_hp": stats.max_hp(base_level, 1),
		"atk": stats.atk(),
		"matk": stats.matk(),
		"haste": haste,
		"cooldown": 1.0 - Formulas.cooldown_multiplier(haste, stats.haste_base),
		"attack_interval": stats.attack_interval(weapon_interval),
		"cast_single": 1.0 - stats.cast_time(1.0, false),
		"cast_area": 1.0 - stats.cast_time(1.0, true),
		"crit_rate": stats.crit_rate(),
		"crit_damage": stats.crit_damage(),
		"double_cast": stats.double_cast_rate(),
		"evasion": stats.evasion_rate(),
		"armor": stats.armor(),
		"def": stats.def_percent(),
		"regen": stats.regen(),
		"heal": stats.heal_multiplier() - 1.0,
	}
	var rows: Array[Dictionary] = []
	for id: String in DERIVED_IDS:
		rows.append({KEY_ID: id, KEY_VALUE: values[id]})
	return rows


## 狀態頁的「種族與屬性」：對種族、對階級、對屬性的傷害加成與種族、屬性抗性，只列非零的。
## 回傳 [{id: 數值 ID, value: 比例}]，依「對種族 → 對階級 → 對屬性 → 種族抗性 → 屬性抗性」排；
## 抗性是夾過上限（caps.resist_race、caps.resist_element）之後的值。ranks：可當目標的階級 ID。
static func affinity_rows(
	stats: CharacterStats, races: PackedStringArray, ranks: PackedStringArray
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for target: String in races + ranks:
		_append_nonzero(rows, StatIds.damage_vs(target), stats.bonus(StatIds.damage_vs(target)))
	for element: String in ElementIds.IDS:
		var id: StringName = StatIds.damage_vs_element(element)
		_append_nonzero(rows, id, stats.bonus(id))
	for race: String in races:
		var id: StringName = StatIds.resist_race(race)
		_append_nonzero(rows, id, stats.caps.clamp_value(StatCaps.RESIST_RACE, stats.bonus(id)))
	for element: String in ElementIds.IDS:
		var id: StringName = StatIds.resist_element(element)
		_append_nonzero(rows, id, stats.caps.clamp_value(StatCaps.RESIST_ELEMENT, stats.bonus(id)))
	return rows


static func _append_nonzero(rows: Array[Dictionary], id: StringName, value: float) -> void:
	if absf(value) > 1e-6:
		rows.append({KEY_ID: str(id), KEY_VALUE: value})


static func _section(balance: Dictionary, key: String) -> Dictionary:
	var section: Variant = balance.get(key, {})
	return section if section is Dictionary else {}
