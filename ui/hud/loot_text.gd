class_name LootText
extends RefCounted
## 永久裝備與卡片掉落物（GearDrops 的掉落物字典）的顯示文字與顏色：撿起時的提示、結算的清單。

const CARD_COLOR: Color = Color(0.95, 0.85, 0.6)
## 寵物蛋。
const EGG_COLOR: Color = Color(0.55, 0.95, 0.85)
## 礦石。
const ORE_COLOR: Color = Color(0.95, 0.55, 0.45)


## 名稱：裝備 =「T階級 名稱」，卡片 =「〇〇卡片」。
static func name_of(drop: Dictionary) -> String:
	if is_egg(drop):
		return egg_name(str(drop.get(PetKeeper.KEY_PET, "")))
	if str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_CARD:
		return card_name(str(drop.get(GearDrops.KEY_CARD, "")))
	if is_ore(drop):
		return ore_name(str(drop.get(GearDrops.KEY_ORE, "")))
	var item: Dictionary = drop.get(GearDrops.KEY_ITEM, {})
	return (
		TranslationServer.translate("UI_LOOT_GEAR_NAME")
		% [GearItem.tier(item), GearItem.display_name(item)]
	)


## 卡片名稱（用怪物名組出來）。
static func card_name(card: String) -> String:
	var monster_key: String = EventHud.monster_name_key(GearDrops.card_monster(card))
	return (
		TranslationServer.translate("UI_LOOT_CARD_NAME") % TranslationServer.translate(monster_key)
	)


static func is_ore(drop: Dictionary) -> bool:
	return str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_ORE


## 礦石名稱（翻譯表的 <ID>_NAME）。
static func ore_name(ore_id: String) -> String:
	return TranslationServer.translate("%s_NAME" % ore_id.to_upper())


static func is_egg(drop: Dictionary) -> bool:
	return str(drop.get(GearDrops.KEY_KIND, "")) == PetKeeper.KIND_EGG


## 寵物蛋的名稱：「〇〇之蛋」。
static func egg_name(pet_id: String) -> String:
	return (
		TranslationServer.translate("UI_LOOT_EGG_NAME")
		% TranslationServer.translate(PetKeeper.id_name_key(pet_id))
	)


## 顏色：裝備依品質，卡片、寵物蛋固定。
static func color_of(drop: Dictionary) -> Color:
	if is_egg(drop):
		return EGG_COLOR
	if is_ore(drop):
		return ORE_COLOR
	if str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_CARD:
		return CARD_COLOR
	return quality_color(GearItem.quality(drop.get(GearDrops.KEY_ITEM, {})))


## 地上造型的發光色（M-33）：裝備依品質，卡片一律橘光（傳說色），寵物蛋固定。
static func glow_color(drop: Dictionary) -> Color:
	if str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_CARD:
		return quality_color(GearItem.QUALITY_LEGENDARY)
	return color_of(drop)


static func quality_color(quality: int) -> Color:
	var colors: Array[Color] = LevelUpPanel.QUALITY_COLORS
	return colors[clampi(quality, 0, colors.size() - 1)]


## 撿起時的提示。
static func pickup_text(drop: Dictionary) -> String:
	return TranslationServer.translate("UI_LOOT_PICKED") % name_of(drop)


## 結算清單的每一列 [{text, color}]：裝備依品質、階級由高到低，卡片合併張數排在後面。
static func summary_rows(drop_list: Array[Dictionary]) -> Array[Dictionary]:
	var gear: Array[Dictionary] = []
	var card_counts: Dictionary[String, int] = {}
	var card_order: Array[String] = []
	var eggs: Array[Dictionary] = []
	for drop: Dictionary in drop_list:
		if str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_GEAR:
			gear.append(drop)
			continue
		if is_egg(drop) or is_ore(drop):
			eggs.append(drop)
			continue
		var card: String = str(drop.get(GearDrops.KEY_CARD, ""))
		if not card_counts.has(card):
			card_order.append(card)
		card_counts[card] = card_counts.get(card, 0) + 1
	gear.sort_custom(_better_first)
	var rows: Array[Dictionary] = []
	for drop: Dictionary in eggs:
		rows.append({"text": name_of(drop), "color": color_of(drop)})
	for drop: Dictionary in gear:
		rows.append({"text": name_of(drop), "color": color_of(drop)})
	for card: String in card_order:
		(
			rows
			. append(
				{
					"text":
					(
						TranslationServer.translate("UI_LOOT_CARD_COUNT")
						% [card_name(card), card_counts[card]]
					),
					"color": CARD_COLOR,
				}
			)
		)
	return rows


static func _better_first(a: Dictionary, b: Dictionary) -> bool:
	var item_a: Dictionary = a.get(GearDrops.KEY_ITEM, {})
	var item_b: Dictionary = b.get(GearDrops.KEY_ITEM, {})
	if GearItem.quality(item_a) != GearItem.quality(item_b):
		return GearItem.quality(item_a) > GearItem.quality(item_b)
	return GearItem.tier(item_a) > GearItem.tier(item_b)
