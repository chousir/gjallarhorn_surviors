extends RefCounted
## 測試用：自訂的職業測試資料不經過裝備資料表，武器數值寫在 "test_weapon"（數值 ID → 值），
## 由這裡加成裝備修正。遊戲資料的職業改用 data/classes/ 的 starter_gear（Battle 建立時自動穿上）。

const KEY: String = "test_weapon"
const SOURCE: String = "test_weapon"


static func equip(stats: CharacterStats, class_data: Dictionary) -> void:
	var weapon: Variant = class_data.get(KEY, {})
	if not weapon is Dictionary:
		return
	for key: Variant in weapon as Dictionary:
		stats.block.add_modifier(
			Modifier.flat(
				StringName(str(key)),
				float((weapon as Dictionary)[key]),
				SOURCE,
				Modifier.SourceKind.EQUIPMENT
			)
		)


## 裝備目錄，但卡片不限部位（拿掉每張卡的 slots）：只測鑲嵌的帳目、生效與退卡，不管部位的測試用。
## 部位限制本身由 test_cards 的 test_card_slots_from_data 與 _slotted_catalog 驗證。
static func unslotted_catalog() -> GearCatalog:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var data: Dictionary = GameData.cards.duplicate(true)
	for entry: Variant in data.get("cards", []):
		if entry is Dictionary:
			(entry as Dictionary).erase("slots")
	data[CardCatalog.KEY_RACES] = GameData.balance.get(CardCatalog.KEY_RACES, [])
	data[CardCatalog.KEY_CARD_RANKS] = catalog.cards.card_ranks
	catalog.cards = CardCatalog.new(data)
	return catalog
