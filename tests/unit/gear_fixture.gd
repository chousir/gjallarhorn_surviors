extends RefCounted
## 測試用（WP5.3）：自訂的職業測試資料不經過裝備資料表，武器數值寫在 "test_weapon"（數值 ID → 值），
## 由這裡加成裝備修正。遊戲資料的職業改用 classes.json 的 starter_gear（Battle 建立時自動穿上）。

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
