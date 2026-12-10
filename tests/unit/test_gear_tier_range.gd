extends GutTest
## 裝備基底的階級範圍（M-04 的第 1 套 T1～T2）與只有一個階級的地圖（M-24）：掉落只抽範圍和地圖
## gear_tiers 重疊的基底；每張遠征地圖的每個職業、每個部位都有基底可掉；單一階級不擲階級。

const SEED: int = 52


## 強制必掉的掉落設定（平衡區段 loot + quality，機率全部 1）。
func _forced_config() -> Dictionary:
	var config: Dictionary = GameData.get_balance_section("loot").merged(
		GameData.get_balance_section("quality")
	)
	var always: Dictionary = {}
	for rank: String in ["normal", "elite", "miniboss", "boss"]:
		always[rank] = 1.0
	config["gear_chance"] = always
	config["card_chance"] = always.duplicate()
	return config


## 基底的階級範圍（M-04 的套組）：只掉範圍和地圖重疊的基底；每張地圖的每個部位、每個職業都有基底可掉。
func test_bases_follow_tier_range() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	assert_eq(catalog.tier_range("eq_broadsword"), Vector2i(1, 2), "第 1 套 T1～T2")
	catalog.bases["eq_greatsword"] = catalog.base("eq_greatsword").duplicate()
	catalog.bases["eq_greatsword"]["tiers"] = [3, 4]
	var generator: GearGenerator = GearGenerator.new(catalog)
	var drop_list: GearDrops = GearDrops.new(
		_forced_config(), generator, "swordsman", Vector2i(1, 1), 0.0, Rng.new(SEED)
	)
	for k: int in 300:
		assert_ne(
			GearItem.base_id(drop_list.roll_item(0, false)), "eq_greatsword", "T3～T4 的基底不在 T1 掉"
		)
	var maps: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var live: GearCatalog = GearCatalog.from_game_data()
	for i: int in maps.count():
		var tiers: Vector2i = maps.gear_tiers(i)
		for class_id: String in ["swordsman", "mage"]:
			for slot_type: String in GearSlots.SLOT_TYPES:
				var bases: PackedStringArray = live.bases_for(slot_type, class_id)
				if bases.is_empty():
					continue
				var covered: bool = false
				for base_id: String in bases:
					var own: Vector2i = live.tier_range(base_id)
					covered = covered or (own.x <= tiers.y and tiers.x <= own.y)
				assert_true(covered, "%s 的 %s：%s 有基底可掉" % [maps.map_id(i), class_id, slot_type])
