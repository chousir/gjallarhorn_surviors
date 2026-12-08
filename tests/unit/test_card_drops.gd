extends GutTest
## 卡片掉落的發現率加成（03-formulas.md 第 15 節）：公式的測試向量、GearDrops 的卡片機率與上限、
## roll_kill 把角色的發現率帶進去、Arena 建的表帶上 caps.card_discovery。讀現行資料。

const SEED: int = 52
const ASHEN_TIERS: Vector2i = Vector2i(1, 2)

var _generator: GearGenerator


func before_all() -> void:
	_generator = GearGenerator.new(GearCatalog.from_game_data())


func _config() -> Dictionary:
	return GameData.get_balance_section("loot").merged(GameData.get_balance_section("quality"))


## 卡片機率 = 階級機率 × (1 + 戰利品加成) × (1 + min(發現率, 上限))；上限 0 = 不設上限、負的發現率當 0。
func test_card_drop_chance_vectors() -> void:
	var vectors: Array[Array] = [
		[0.005, 0.0, 0.0, 1.0, 0.005],
		[0.005, 1.0, 0.0, 1.0, 0.01],
		[0.005, 0.0, 0.5, 1.0, 0.0075],
		[0.005, 0.0, 3.0, 1.0, 0.01],
		[0.005, 1.0, 3.0, 1.0, 0.02],
		[0.0001, 0.6, 0.3, 1.0, 0.000208],
		[0.005, 0.0, 3.0, 0.0, 0.02],
		[0.005, 0.0, -1.0, 1.0, 0.005],
	]
	for vector: Array in vectors:
		assert_almost_eq(
			Formulas.card_drop_chance(vector[0], vector[1], vector[2], vector[3]),
			float(vector[4]),
			1e-9,
			"卡片機率 %s" % [vector]
		)


## 卡片機率另乘 (1 + min(角色的發現率, 上限))；超過上限只算到上限。
func test_discovery_raises_card_chance_up_to_cap() -> void:
	var config: Dictionary = _config()
	config["card_chance"] = {"miniboss": 0.005}
	var table: GearDrops = GearDrops.new(
		config, _generator, "swordsman", ASHEN_TIERS, 1.0, Rng.new(SEED)
	)
	table.card_discovery_cap = 1.0
	assert_almost_eq(table.card_chance("miniboss"), 0.01, 1e-9, "發現率 0：只乘戰利品加成")
	assert_almost_eq(table.card_chance("miniboss", 0.5), 0.015, 1e-9, "發現率 +50%")
	assert_almost_eq(table.card_chance("miniboss", 5.0), 0.02, 1e-9, "超過上限只算到 +100%")


func test_arena_table_uses_cap_from_data() -> void:
	var arena_table: GearDrops = Arena.make_gear_drops(
		"map_ashen_marches", "swordsman", 0.0, Rng.new(SEED)
	)
	assert_almost_eq(
		arena_table.card_discovery_cap,
		float(GameData.get_balance_section("caps").get("card_discovery", -1.0)),
		1e-9,
		"Arena 的表帶上 caps.card_discovery"
	)


## roll_kill 用角色的發現率：發現率 +100%（上限 1）時卡片約加倍。
func test_roll_kill_uses_discovery() -> void:
	var config: Dictionary = _config()
	config["card_chance"] = {"normal": 0.2}
	config["gear_chance"] = {}
	var plain: GearDrops = GearDrops.new(
		config, _generator, "swordsman", ASHEN_TIERS, 0.0, Rng.new(SEED)
	)
	var boosted: GearDrops = GearDrops.new(
		config, _generator, "swordsman", ASHEN_TIERS, 0.0, Rng.new(SEED)
	)
	boosted.card_discovery_cap = 1.0
	var kills: int = 4000
	for k: int in kills:
		plain.roll_kill("normal", "mob_cinder_hound", 0.0)
		boosted.roll_kill("normal", "mob_cinder_hound", 1.0)
	assert_between(float(plain.cards_dropped), kills * 0.2 * 0.9, kills * 0.2 * 1.1, "發現率 0")
	assert_between(
		float(boosted.cards_dropped), kills * 0.4 * 0.9, kills * 0.4 * 1.1, "發現率 +100%：加倍"
	)
