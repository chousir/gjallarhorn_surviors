extends GutTest
## 玩家的種族與屬性抗性（SX-38，03-formulas.md 第 9 節）：在扣固定護甲之前乘、各自夾上限
## （caps.resist_race、caps.resist_element）；接觸傷害用怪物本身的屬性，敵方投射物與預警範圍用招式的
## 屬性，一般怪的射擊是無屬性；攻擊方的種族一律是那隻怪的種族。讀現行資料（抗性上限照現行的）。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const BASE_CLASS: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"base_hp": 1000.0,
	"hp_per_base_level": 0.0,
	"base_armor": 10.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0},
	"basic_attack":
	{
		"id": "sw_basic",
		"kind": "melee_single",
		"interval": 1.0,
		"scaling": "atk",
		"multiplier": 1.0,
		"range": 2.5
	},
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle
var _hound: int = 0
var _crawler: int = 0


func before_each() -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		BASE_CLASS,
		GameData.map_monsters("map_ashen_marches"),
		GameData.balance,
		Rng.new(5)
	)
	GearFixture.equip(_battle.stats, BASE_CLASS)
	# 迴避壓到 0，其餘減傷都沒有：每一下 = 原始 × 抗性 − 護甲 10，四捨五入。
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -1.0, "test"))
	_battle.refresh_stats()
	_hound = _battle.enemies.type_index_of("mob_cinder_hound")
	_crawler = _battle.enemies.type_index_of("mob_mud_crawler")


func _resist(stat: StringName, value: float) -> void:
	_battle.stats.block.add_modifier(Modifier.flat(stat, value, "test"))
	_battle.refresh_stats()


## 一下傷害，回傳扣掉的 HP。
func _hit(raw: float, attacker: int, element: int = -1) -> float:
	var before: float = _battle.run.hp
	var elements: PackedByteArray = PackedByteArray() if element < 0 else PackedByteArray([element])
	_battle._take_hits(
		PackedFloat32Array([raw]), PackedInt32Array(), PackedInt32Array([attacker]), elements
	)
	return before - _battle.run.hp


func test_monster_labels() -> void:
	assert_gt(_hound, -1, "焦骨獵犬")
	assert_eq(str(_battle.roster[_hound]["race"]), "demon", "惡魔")
	assert_eq(str(_battle.roster[_hound]["element"]), "fire", "火屬性")
	assert_eq(str(_battle.roster[_crawler]["race"]), "animal", "灰泥爬行者是動物")
	assert_eq(str(_battle.roster[_crawler]["element"]), "earth", "灰泥爬行者是地屬性")


func test_no_resist_matches_old_formula() -> void:
	assert_almost_eq(_hit(50.0, _hound), 40.0, EPSILON, "50 − 10")
	assert_almost_eq(_hit(50.0, PlayerResists.NO_ATTACKER), 40.0, EPSILON, "沒有攻擊方")


## 種族抗性在扣護甲之前：50 × 0.7 − 10 = 25（若在護甲之後是 40 × 0.7 = 28）。
func test_race_resist_before_armor() -> void:
	_resist(StatIds.resist_race("demon"), 0.3)
	assert_almost_eq(_hit(50.0, _hound), 25.0, EPSILON, "惡魔 ×0.7")
	assert_almost_eq(_hit(50.0, _crawler), 40.0, EPSILON, "動物不減")


## 接觸傷害用怪物本身的屬性：焦骨獵犬是火。
func test_contact_uses_monster_element() -> void:
	_resist(StatIds.resist_element("fire"), 0.4)
	assert_almost_eq(_hit(50.0, _hound), 20.0, EPSILON, "火 ×0.6：30 − 10")
	assert_almost_eq(_hit(50.0, _crawler), 40.0, EPSILON, "灰泥爬行者是地，不減")
	assert_almost_eq(_hit(50.0, _crawler, ElementIds.index_of("fire")), 20.0, EPSILON, "火屬性的招式")


## 兩種抗性相乘、各自夾上限 0.5：100 × 0.5 × 0.5 − 10 = 15。
func test_resists_multiply_and_cap() -> void:
	_resist(StatIds.resist_race("demon"), 0.9)
	_resist(StatIds.resist_element("fire"), 0.8)
	assert_almost_eq(_battle.resists.race_resist(_hound), 0.5, EPSILON, "種族抗性上限")
	assert_almost_eq(
		_battle.resists.element_resist(ElementIds.index_of("fire")), 0.5, EPSILON, "屬性抗性上限"
	)
	assert_almost_eq(_hit(100.0, _hound), 15.0, EPSILON, "100 × 0.25 − 10")


## 一般怪的射擊：無屬性、攻擊方是射手（種族抗性照算、屬性抗性不算）。
func test_shot_is_neutral_with_shooter_race() -> void:
	var archer: int = _battle.enemies.type_index_of("mob_ember_thrower")
	_battle.enemies.step_shots = PackedVector2Array([Vector2(4.0, 0.0)])
	_battle.enemies.step_shot_types = PackedInt32Array([archer])
	_battle.enemies.step_shot_damage = PackedFloat32Array([30.0])
	_battle.hostile.fire_shots(
		_battle.enemies, _battle.motor.position, _battle.motor.radius, _battle.damage_taken
	)
	assert_eq(_battle.hostile.count, 1, "射出一發")
	assert_eq(_battle.hostile.attackers[0], archer, "攻擊方是射手")
	assert_eq(_battle.hostile.elements[0], ElementIds.NEUTRAL, "無屬性")
	_battle.hostile.step(1.0, _battle.motor.position, _battle.motor.radius)
	assert_eq(_battle.hostile.step_hit_attackers, PackedInt32Array([archer]), "打中時帶著攻擊方")
	assert_eq(_battle.hostile.step_hit_elements, PackedByteArray([0]), "與屬性")


## 預警範圍帶著招式的屬性與施放者；DeathFire 的火也一樣。
func test_hazard_carries_attacker_and_element() -> void:
	var hazard: HazardField.Hazard = _battle.hazards.add_circle(Vector2.ZERO, 2.0, 0.1, 30.0)
	hazard.attacker = _hound
	hazard.element = "fire"
	_battle.hazards.step(0.2, Vector2.ZERO, 0.5)
	assert_eq(_battle.hazards.step_hit_attackers, PackedInt32Array([_hound]), "攻擊方")
	assert_eq(
		_battle.hazards.step_hit_elements, PackedByteArray([ElementIds.index_of("fire")]), "屬性"
	)
