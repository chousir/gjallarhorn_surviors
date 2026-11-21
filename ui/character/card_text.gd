class_name CardText
extends RefCounted
## 魔物卡片的顯示文字（WP5.4；卡片頁、裝備詳細資料共用）：名稱沿用 LootText（「怪物名 + 卡片」），
## 效果一行一個數值（「STR +3」「對野獸傷害 +15%」「擊殺回復 HP +0.5」），數值名稱沿用 GearText。


static func name_of(card_id: String) -> String:
	return LootText.card_name(card_id)


## 一個效果的文字：數值名稱 + 「+n」（百分比類 × 100 加 %）。
static func effect_line(stat: String, value: float) -> String:
	var shown: String = (
		GearText.number(value * 100.0) + "%"
		if (
			GearText.PERCENT_STATS.has(stat)
			or stat.begins_with(StatIds.SKILL_DAMAGE_PREFIX)
			or stat.begins_with(StatIds.DAMAGE_VS_PREFIX)
		)
		else GearText.number(value)
	)
	return "%s +%s" % [GearText.stat_name(stat), shown]


## 一張卡的全部效果（依 cards.json 的順序）。
static func effect_lines(card_id: String, catalog: CardCatalog) -> PackedStringArray:
	var lines: PackedStringArray = []
	for effect: Dictionary in catalog.effects(card_id):
		lines.append(
			effect_line(
				str(effect.get(CardCatalog.KEY_STAT, "")),
				float(effect.get(CardCatalog.KEY_VALUE, 0.0))
			)
		)
	return lines


## 效果寫成一行（「LUK +2、發現率 +5%」）。
static func effect_summary(card_id: String, catalog: CardCatalog) -> String:
	return "、".join(effect_lines(card_id, catalog))
