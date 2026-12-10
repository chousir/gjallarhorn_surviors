extends AutoTestScenario
## loot_showcase（M-33）：地上掉落物的灰盒造型。裝備 9 類（單手劍、雙手劍、法杖、盾、頭飾、上衣、下衣、鞋子、
## 飾品）× 5 種品質各一件，分三批排在玩家前後兩排（地上最多 24 件）：
## 1. 普通（後排）與優良（前排）→ 截圖。
## 2. 稀有與史詩 → 截圖。
## 3. 傳說（後排）、卡片與寵物蛋（前排）→ 截圖。卡片一律發橘光。
## 每批檢查每件的造型與發光色。戰鬥用灰燼邊疆，生成與承傷關掉。

const ASHEN: String = "map_ashen_marches"
const SAVE_ROOT: String = "user://autotest_save/loot_showcase"
## 兩排離玩家的距離（磁吸半徑 2.5 之外）與每件的間距。
const ROW_OFFSETS: PackedFloat32Array = [-4.0, 4.0]
const COLUMN_GAP: float = 1.9
const SETTLE_SECONDS: float = 0.5
## 每批的品質：第 1 批普通與優良、第 2 批稀有與史詩、第 3 批傳說。
const BATCH_FIRST_QUALITY: PackedInt32Array = [0, 2, 4]
const BATCH_QUALITY_COUNT: PackedInt32Array = [2, 2, 1]
const CARD_MONSTER: String = "mob_raven"
const EGG_PET: String = "pet_raven"
const EPSILON: float = 0.001

var _arena: Arena
var _catalog: GearCatalog = GearCatalog.from_game_data()
var _generator: GearGenerator = GearGenerator.new(_catalog)
var _rng: Rng = Rng.new(3303)


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var profile: Dictionary = {
		"name": "掉落造型",
		"class_id": "swordsman",
		"gender": "male",
		"appearance": {"hair": 0, "hair_color": "3b2a20", "outfit_color": "5a4a3a"},
	}
	var created: Dictionary = SaveManager.repository().create_character(profile)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	Session.select_character(created)
	Session.start_expedition(ASHEN, {})
	await wait_frames(10)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "出發 → 遠征場景"):
		return
	_arena.battle.director.spawning_enabled = false
	_arena.battle.player_damage_enabled = false
	_arena.set_ambience("noon", "clear")
	for batch: int in BATCH_FIRST_QUALITY.size():
		await _show_batch(batch)


func _show_batch(batch: int) -> void:
	var field: GearDropField = _arena.battle.drop_field
	field.clear()
	var expected: Array[Dictionary] = []
	var qualities: PackedInt32Array = []
	for k: int in BATCH_QUALITY_COUNT[batch]:
		qualities.append(BATCH_FIRST_QUALITY[batch] + k)
	for row: int in qualities.size():
		for column: int in LootShapes.GEAR_SHAPES.size():
			var drop: Dictionary = _gear(LootShapes.GEAR_SHAPES[column], qualities[row])
			_place(drop, column, LootShapes.GEAR_SHAPES.size(), row)
			expected.append({"shape": LootShapes.GEAR_SHAPES[column], "drop": drop})
	if qualities.size() == 1:
		var card: Dictionary = {
			GearDrops.KEY_KIND: GearDrops.KIND_CARD,
			GearDrops.KEY_CARD: GearDrops.card_id(CARD_MONSTER),
		}
		var egg: Dictionary = {GearDrops.KEY_KIND: PetKeeper.KIND_EGG, PetKeeper.KEY_PET: EGG_PET}
		_place(card, 0, 2, 1)
		_place(egg, 1, 2, 1)
		expected.append({"shape": LootShapes.CARD, "drop": card})
		expected.append({"shape": LootShapes.EGG, "drop": egg})
	await wait_seconds(SETTLE_SECONDS)
	var view: LootView = _arena.loot_view
	check_equal(field.count(), expected.size(), "第 %d 批：地上 %d 件" % [batch + 1, expected.size()])
	check_equal(view.visible_drops(), expected.size(), "第 %d 批：全部畫出" % [batch + 1])
	for i: int in expected.size():
		check_equal(
			view.drop_shape(i), str(expected[i]["shape"]), "第 %d 批第 %d 件的造型" % [batch + 1, i + 1]
		)
	_check_glow(batch, expected)
	await screenshot("%02d_qualities_%s" % [batch + 1, "_".join(Array(qualities))])


## 每件造型的材質顏色：裝備 = 品質色，卡片 = 傳說的橘色。
func _check_glow(batch: int, expected: Array[Dictionary]) -> void:
	var view: LootView = _arena.loot_view
	for i: int in expected.size():
		var drop: Dictionary = expected[i]["drop"]
		var material: StandardMaterial3D = view.drop_nodes[i].get_meta(LootView.META_MATERIAL)
		var want: Color = LootText.glow_color(drop)
		check(material.emission.is_equal_approx(want), "第 %d 批第 %d 件發光色" % [batch + 1, i + 1])
		if str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_CARD:
			check(want.is_equal_approx(LootText.quality_color(GearItem.QUALITY_LEGENDARY)), "卡片發橘光")


## 造型 shape 的一件裝備（基底取那一類的第一個）。
func _gear(shape: String, quality: int) -> Dictionary:
	var base_id: String = ""
	for slot: String in GearSlots.SLOT_TYPES:
		for candidate: String in _catalog.bases_for(slot):
			var probe: Dictionary = {
				GearDrops.KEY_KIND: GearDrops.KIND_GEAR,
				GearDrops.KEY_ITEM: {GearItem.KEY_BASE: candidate},
			}
			if base_id.is_empty() and LootShapes.shape_of(probe, _catalog) == shape:
				base_id = candidate
	check(not base_id.is_empty(), "造型 %s 有基底" % shape)
	return {
		GearDrops.KEY_KIND: GearDrops.KIND_GEAR,
		GearDrops.KEY_ITEM: _generator.generate(base_id, 1, quality, "", _rng),
	}


## 放在第 row 排、第 column 格（一排 count 格，以玩家為中心左右排開）。
func _place(drop: Dictionary, column: int, count: int, row: int) -> void:
	var battle: Battle = _arena.battle
	var at: Vector2 = (
		battle.motor.position
		+ Vector2((float(column) - float(count - 1) * 0.5) * COLUMN_GAP, ROW_OFFSETS[row])
	)
	battle.drop_field.drop(at, drop, null, _rng)
	battle.drop_field.positions[battle.drop_field.count() - 1] = at
