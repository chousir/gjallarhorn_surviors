class_name ItemText
extends RefCounted
## 寶箱道具的顯示文字：名稱、類別、效果行。文字一律走翻譯表。
## 效果行依資料的 display：
## - percent：「傷害 +20%」；percent_reduction：「受到傷害 −5%」；
## - flat：「詠唱速度 +15」「STR +5」「最大 HP +30」；
## - periodic_heal：「每 5 秒回復最大 HP 5%」（間隔來自 平衡區段 run_items）。


static func name_of(item_id: String) -> String:
	return _tr(name_key(item_id))


static func name_key(item_id: String) -> String:
	return "ITEM_%s_NAME" % item_id.to_upper()


static func category_of(data: Dictionary) -> String:
	return _tr("ITEM_CATEGORY_%s" % str(data.get("category", "")).to_upper())


## 一件道具數值 value 的效果行。
static func effect_line(data: Dictionary, value: float) -> String:
	var stat: String = str(data.get("stat", ""))
	var label: String = _tr("ITEM_STAT_%s" % stat.to_upper())
	match str(data.get("display", "")):
		"percent":
			return "%s +%s%%" % [label, number(value * 100.0)]
		"percent_reduction":
			return "%s −%s%%" % [label, number(value * 100.0)]
		"periodic_heal":
			var interval: float = float(
				GameData.get_balance_section("run_items").get("periodic_heal_interval", 0.0)
			)
			return label % [number(interval), number(value * 100.0)]
	return "%s +%s" % [label, number(value)]


## 數值的寫法（不含名稱）：percent「+30%」，其他「+3」（雙效神祇卡的合計）。
static func amount_text(data: Dictionary, value: float) -> String:
	if str(data.get("display", "")) == "percent":
		return "+%s%%" % number(value * 100.0)
	return "+%s" % number(value)


## 傳說品質的額外效果（豐收祝福的發現率）；沒有時回傳空字串。
static func extra_line(data: Dictionary, quality: int) -> String:
	var extra: Variant = data.get("legendary_extra")
	if quality < RunInventory.LEGENDARY_QUALITY or not extra is Dictionary:
		return ""
	var spec: Dictionary = extra
	var stat: String = str(spec.get("stat", ""))
	return (
		"%s +%s%%"
		% [_tr("ITEM_STAT_%s" % stat.to_upper()), number(float(spec.get("value", 0.0)) * 100.0)]
	)


## 數字的寫法：最多兩位小數，去掉多餘的 0（10、12.5、8.25、0.1）。
static func number(value: float) -> String:
	var text: String = "%.2f" % value
	text = text.rstrip("0")
	return text.trim_suffix(".")


## 道具欄一格的短文字：「名稱 Lv.n」。
static func slot_text(inventory: RunInventory, item_id: String) -> String:
	return "%s\nLv.%d" % [name_of(item_id), inventory.level_of(item_id)]


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
