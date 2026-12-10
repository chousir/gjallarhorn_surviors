extends GutTest
## 地上掉落物的造型（M-33）：每個裝備基底對應 9 種造型之一，9 種都用得到；卡片、寵物蛋各一種；
## 卡片一律發橘光（傳說色），裝備依品質。

var _catalog: GearCatalog = GearCatalog.from_game_data()


func _gear(base_id: String, quality: int = 0) -> Dictionary:
	return {
		GearDrops.KEY_KIND: GearDrops.KIND_GEAR,
		GearDrops.KEY_ITEM: {GearItem.KEY_BASE: base_id, GearItem.KEY_QUALITY: quality},
	}


func test_every_base_has_a_gear_shape() -> void:
	var used: Dictionary[String, bool] = {}
	for slot: String in GearSlots.SLOT_TYPES:
		for base_id: String in _catalog.bases_for(slot):
			var shape: String = LootShapes.shape_of(_gear(base_id), _catalog)
			assert_true(shape in LootShapes.GEAR_SHAPES, "%s 的造型 %s" % [base_id, shape])
			used[shape] = true
	for shape: String in LootShapes.GEAR_SHAPES:
		assert_true(used.has(shape), "造型 %s 有裝備用到" % shape)
	assert_eq(LootShapes.shape_of(_gear("eq_broadsword"), _catalog), LootShapes.SWORD, "單手劍")
	assert_eq(LootShapes.shape_of(_gear("eq_greatsword"), _catalog), LootShapes.GREATSWORD, "雙手劍")
	assert_eq(LootShapes.shape_of(_gear("eq_oak_staff"), _catalog), LootShapes.STAFF, "法杖")


func test_card_and_egg_shapes_and_glow() -> void:
	var card: Dictionary = {
		GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: "card_mob_raven"
	}
	var egg: Dictionary = {GearDrops.KEY_KIND: PetKeeper.KIND_EGG, PetKeeper.KEY_PET: "pet_raven"}
	assert_eq(LootShapes.shape_of(card, _catalog), LootShapes.CARD, "卡片")
	assert_eq(LootShapes.shape_of(egg, _catalog), LootShapes.EGG, "寵物蛋")
	var orange: Color = LootText.quality_color(GearItem.QUALITY_LEGENDARY)
	assert_eq(LootText.glow_color(card), orange, "卡片發橘光")
	for quality: int in 5:
		assert_eq(
			LootText.glow_color(_gear("eq_amulet", quality)),
			LootText.quality_color(quality),
			"品質 %d 的發光色" % quality
		)


func test_every_shape_builds() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	for shape: String in LootShapes.PARTS:
		var node: Node3D = LootShapes.build(shape, material)
		assert_gt(node.get_child_count(), 0, "%s 有零件" % shape)
		for part: Node in node.get_children():
			assert_eq((part as MeshInstance3D).material_override, material, "%s 共用材質" % shape)
		node.free()
