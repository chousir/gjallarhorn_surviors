class_name GearItem
extends RefCounted
## 永久裝備實例（存在帳號檔的 gear_storage）：欄位、戰備值、數值修正、名稱。不依賴場景樹。
##
## 實例是一個字典（存檔格式，欄位意義不可再改，見 04-architecture.md 第 10 節）：
## - uid：帳號內唯一的整數（帳號檔的 next_gear_uid 發號；生成器不發號，由加入倉庫的人填）。
## - base：基底 ID；tier：階級 1～10；quality：品質序號 0～4（普通、優良、稀有、史詩、傳說）。
## - value：擲出的基礎數值（已含階級成長、未含精煉；數值種類看基底的 stat）。
## - refine：精煉等級 0～10。
## - affixes：[{id, stat, value}]，依行的順序（附加能力 SX-39：第 1～4 行；舊裝備是主要素質在前，再來是
##   攻擊類、防禦類）；value 已含階級成長。一條給好幾個數值時另有 stats（全部的數值 ID，stat 是第一個）。
##   擲到目標的詞條，stat 是完整的鍵（例如 damage_vs_element:fire）。
## - lines：附加能力（SX-39）生成的裝備是 true，說明逐行顯示行號；舊裝備沒有這個鍵。
## - legendary：舊的傳說詞綴 {skill, value}（技能傷害 +value）；新裝備與不是傳說時是空字典。
## - cards：卡片插槽，長度 = 品質的插槽數，空插槽是空字串。
## - starter：初始裝備（不可精煉、不可販賣）。
## - new：還沒在背包看過（「新取得」標記）。
## - owner：初始裝備的角色 ID（發放時填；只有那個角色看得到、刪角色時一起刪）；其他裝備沒有這個鍵。
## 擲出的數值都存在實例裡，之後調整資料表不會改到玩家已經有的裝備。

const KEY_UID: String = "uid"
const KEY_BASE: String = "base"
const KEY_TIER: String = "tier"
const KEY_QUALITY: String = "quality"
const KEY_VALUE: String = "value"
const KEY_REFINE: String = "refine"
const KEY_AFFIXES: String = "affixes"
const KEY_LEGENDARY: String = "legendary"
const KEY_CARDS: String = "cards"
const KEY_STARTER: String = "starter"
const KEY_NEW: String = "new"
const KEY_OWNER: String = "owner"
const KEY_LINES: String = "lines"
## affixes 每一筆與 legendary 的鍵。
const KEY_ID: String = "id"
const KEY_STAT: String = "stat"
const KEY_STATS: String = "stats"
const KEY_SKILL: String = "skill"

const QUALITY_COMMON: int = 0
const QUALITY_UNCOMMON: int = 1
const QUALITY_RARE: int = 2
const QUALITY_EPIC: int = 3
const QUALITY_LEGENDARY: int = 4
## 品質的顯示文字 ID（翻譯表），依品質序號。
const QUALITY_TEXT_IDS: PackedStringArray = [
	"QUALITY_COMMON", "QUALITY_UNCOMMON", "QUALITY_RARE", "QUALITY_EPIC", "QUALITY_LEGENDARY"
]
## 數值修正的來源 ID 前綴（StatBlock 的 source_id = 前綴 + uid）。
const SOURCE_PREFIX: String = "gear:"


## 組出一件裝備實例（uid 為 0，加入倉庫時再發號）。
static func make(
	base_id: String,
	tier: int,
	quality: int,
	value: float,
	affixes: Array[Dictionary],
	legendary: Dictionary,
	card_slots: int,
	starter: bool
) -> Dictionary:
	var cards: Array[String] = []
	for i: int in maxi(0, card_slots):
		cards.append("")
	return {
		KEY_UID: 0,
		KEY_BASE: base_id,
		KEY_TIER: tier,
		KEY_QUALITY: quality,
		KEY_VALUE: value,
		KEY_REFINE: 0,
		KEY_AFFIXES: affixes,
		KEY_LEGENDARY: legendary,
		KEY_CARDS: cards,
		KEY_STARTER: starter,
		KEY_NEW: not starter,
	}


static func base_id(item: Dictionary) -> String:
	return str(item.get(KEY_BASE, ""))


static func tier(item: Dictionary) -> int:
	return int(item.get(KEY_TIER, 1))


static func quality(item: Dictionary) -> int:
	return int(item.get(KEY_QUALITY, 0))


static func refine(item: Dictionary) -> int:
	return int(item.get(KEY_REFINE, 0))


static func is_starter(item: Dictionary) -> bool:
	return bool(item.get(KEY_STARTER, false))


static func affixes(item: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in item.get(KEY_AFFIXES, []):
		if entry is Dictionary:
			result.append(entry)
	return result


## 一條詞條加的數值 ID：有 stats 時是 stats 的每一個，否則是 stat。
static func affix_stats(affix: Dictionary) -> PackedStringArray:
	var list: Variant = affix.get(KEY_STATS)
	if list is Array and not (list as Array).is_empty():
		return PackedStringArray(list)
	return PackedStringArray([str(affix.get(KEY_STAT, ""))])


## 附加能力（SX-39）生成的裝備（說明逐行顯示行號）；舊裝備是 false。
static func has_lines(item: Dictionary) -> bool:
	return bool(item.get(KEY_LINES, false))


static func legendary(item: Dictionary) -> Dictionary:
	var value: Variant = item.get(KEY_LEGENDARY, {})
	return value if value is Dictionary else {}


## 精煉後的基礎數值（03-formulas.md 第 16、17 節）。武器另外乘品質倍率 gear.weapon_power_by_quality
## （S1.9-04；讀取時乘，存檔的 value 不變）。角色數值、裝備頁、比較表、鐵匠的預覽都走這裡。
static func base_value(item: Dictionary, catalog: GearCatalog) -> float:
	return (
		Formulas.refined_base_value(
			float(item.get(KEY_VALUE, 0.0)),
			refine(item),
			float(catalog.config.get("refine_base_bonus", 0.0))
		)
		* quality_power(item, catalog)
	)


## 武器的品質倍率（gear.weapon_power_by_quality[品質]）；不是武器或沒有這個欄位時是 1。
static func quality_power(item: Dictionary, catalog: GearCatalog) -> float:
	if catalog.slot_of(base_id(item)) != GearSlots.WEAPON:
		return 1.0
	var list: Variant = catalog.config.get("weapon_power_by_quality", [])
	if not list is Array or (list as Array).is_empty():
		return 1.0
	var values: Array = list
	return float(values[clampi(quality(item), 0, values.size() - 1)])


## 單件戰備值（03-formulas.md 第 16 節，SX-48）：裝備本身（Formulas.item_gear_score）+ 鑲上的卡片。
## with_cards = false 時不算卡片（行商的賣價：卡片賣裝備時退回收藏，不算錢）。
static func gear_score(item: Dictionary, catalog: GearCatalog, with_cards: bool = true) -> float:
	var multiplier: float = (
		float(catalog.config.get("blocks_shield_gs_multiplier", 1.0))
		if catalog.blocks_shield(base_id(item))
		else 1.0
	)
	var score: float = Formulas.item_gear_score(
		tier(item),
		catalog.quality_coefficient(quality(item)),
		refine(item),
		float(catalog.config.get("gs_per_tier", 0.0)),
		float(catalog.config.get("gs_per_refine", 0.0)),
		multiplier
	)
	return score + card_gear_score(item, catalog) if with_cards else score


## 鑲上的卡片加的戰備值：每張依怪物的階級（gear.card_gs_by_rank）；不認得的卡 0，不乘欄位倍率。
static func card_gear_score(item: Dictionary, catalog: GearCatalog) -> float:
	if catalog.cards == null:
		return 0.0
	var table: Variant = catalog.config.get("card_gs_by_rank", {})
	if not table is Dictionary:
		return 0.0
	var total: float = 0.0
	for card_id: Variant in item.get(KEY_CARDS, []):
		var rank: String = catalog.cards.rank_of(str(card_id))
		if not rank.is_empty():
			total += float((table as Dictionary).get(rank, 0.0))
	return total


## 全身戰備值 GS = 穿著中各件的單件戰備值相加（S1.8-01）。
static func total_gear_score(items: Array, catalog: GearCatalog) -> float:
	var total: float = 0.0
	for item: Variant in items:
		if item is Dictionary:
			total += gear_score(item, catalog)
	return total


## 數值 ID → 這件裝備提供的值（基礎數值含精煉 + 各詞綴 + 傳說詞綴）。同一個數值的多個來源會相加。
static func stat_values(item: Dictionary, catalog: GearCatalog) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	var base_stat: String = str(catalog.base(base_id(item)).get("stat", ""))
	if not base_stat.is_empty():
		_accumulate(result, StringName(base_stat), base_value(item, catalog))
	for affix: Dictionary in affixes(item):
		for stat: String in affix_stats(affix):
			_accumulate(result, StringName(stat), float(affix.get(KEY_VALUE, 0.0)))
	var bonus: Dictionary = legendary(item)
	if not bonus.is_empty():
		_accumulate(
			result,
			StatIds.skill_damage(str(bonus.get(KEY_SKILL, ""))),
			float(bonus.get(KEY_VALUE, 0.0))
		)
	return result


## 這件裝備的 StatBlock 修正值（全部 FLAT，來源 = SOURCE_PREFIX + uid）。穿戴時加入、卸下時以來源移除。
static func modifiers(item: Dictionary, catalog: GearCatalog) -> Array[Modifier]:
	var source: String = source_id(item)
	var result: Array[Modifier] = []
	var values: Dictionary[StringName, float] = stat_values(item, catalog)
	for stat_id: StringName in values:
		result.append(
			Modifier.flat(stat_id, values[stat_id], source, Modifier.SourceKind.EQUIPMENT)
		)
	return result


static func source_id(item: Dictionary) -> String:
	return SOURCE_PREFIX + str(int(item.get(KEY_UID, 0)))


## 名稱的翻譯表 ID：[前綴（沒有時為空字串）, 基底名]。命名規則（02-naming.md）：
## 傳說 = 「〈技能名〉之・基底名」；其他有詞綴的 = 第一個詞綴的前綴（例如「力量之」）+「・」+ 基底名；
## 沒有詞綴（普通）= 基底名。傳說的前綴 ID 是技能名稱的 ID，要再套 GEAR_PREFIX_SKILL 的格式。
static func name_keys(item: Dictionary) -> PackedStringArray:
	var base_key: String = base_name_key(base_id(item))
	var bonus: Dictionary = legendary(item)
	if not bonus.is_empty():
		return PackedStringArray([skill_name_key(str(bonus.get(KEY_SKILL, ""))), base_key])
	var list: Array[Dictionary] = affixes(item)
	if list.is_empty():
		return PackedStringArray(["", base_key])
	return PackedStringArray([affix_prefix_key(str(list[0].get(KEY_ID, ""))), base_key])


## 顯示名稱（走翻譯表）。
static func display_name(item: Dictionary) -> String:
	var keys: PackedStringArray = name_keys(item)
	var base_name: String = TranslationServer.translate(keys[1])
	if keys[0].is_empty():
		return base_name
	var prefix: String = TranslationServer.translate(keys[0])
	if not legendary(item).is_empty():
		prefix = TranslationServer.translate("GEAR_PREFIX_SKILL") % prefix
	return TranslationServer.translate("GEAR_NAME_FORMAT") % [prefix, base_name]


static func base_name_key(base: String) -> String:
	return "GEAR_" + base.to_upper()


static func affix_prefix_key(affix_id: String) -> String:
	return "GEAR_PREFIX_" + affix_id.to_upper()


static func affix_text_key(affix_id: String) -> String:
	return "GEAR_AFFIX_" + affix_id.to_upper()


static func skill_name_key(skill_id: String) -> String:
	return "SKILL_%s_NAME" % skill_id.to_upper()


static func _accumulate(
	target: Dictionary[StringName, float], stat_id: StringName, value: float
) -> void:
	target[stat_id] = target.get(stat_id, 0.0) + value
