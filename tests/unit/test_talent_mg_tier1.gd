extends "res://tests/fixtures/baseline_test.gd"
## 魔法師 1 轉天賦的新節點與改動（classes.md §4.2、M-44）：火矢／冰矢普攻（使用者 2026-12-09：
## 普攻 ID 不變，改屬性、每一下命中上 1 層燃燒／凍傷，重套天賦時還原）、法杖詠律（限法杖）、火徑、
## 燎原的陣亡爆燃半徑 +1.5 公尺與 3 隻。魔法師用正式的職業資料與初始裝備（橡木杖），天賦直接給配點。

const MAGE: String = "mage"
const EPSILON: float = 0.0001
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const BRUTE: String = "mob_test_brute"

var _tree: TalentTree
var _battle: Battle


func before_each() -> void:
	super()
	_tree = TalentTree.from_game_data(MAGE)
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(MAGE),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	_battle.spawner.enabled = false


func _apply(allocation: Dictionary, weapon: String = "") -> TalentLoadout:
	var loadout: TalentLoadout = TalentLoadout.build(
		_tree,
		allocation,
		_battle.stats.weapon_class if weapon.is_empty() else weapon,
		_battle.stats.has_shield
	)
	_battle.apply_talents(loadout, GameData.passives, _tree.low_hp_threshold)
	return loadout


func _dummy(position: Vector2) -> int:
	var index: int = _battle.enemies.spawn(_battle.enemies.type_index_of(BRUTE), position)
	_battle.enemies.hp[index] = 1.0e9
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


func _stacks(index: int, kind: int) -> int:
	return _battle.enemies.statuses.dot_stacks[index * EnemyStatuses.DOT_KINDS + kind]


## 普攻打 enemy 一下（魔法直擊、普攻的屬性），再結算普攻上狀態。
func _basic_hit(enemy: int, amount: float) -> void:
	_battle.hits.clear()
	_battle.hits.strike(
		_battle.enemies,
		enemy,
		amount,
		_battle.attack.id,
		false,
		HitLog.TYPE_MAGIC,
		_battle.attack.element
	)
	_battle.dot_effects.apply_basic_cards(_battle, 0, _battle.hits.size())


## 火矢普攻：普攻（mg_basic）改成火屬性，每一下命中上 1 層燃燒，單層跳傷 = 未爆擊傷害 × 表的倍率，
## 記在普攻名下；重套沒有這個節點的天賦時還原成無屬性、不再上燃燒。
func test_fire_basic() -> void:
	assert_eq(_battle.attack.element, ElementIds.NEUTRAL, "魔力彈原本無屬性")
	var loadout: TalentLoadout = _apply({"tal_mg_fire_basic": 1})
	assert_eq(loadout.basic_element, "fire")
	assert_eq(_battle.attack.id, "mg_basic", "普攻 ID 不變")
	assert_eq(_battle.attack.element, ElementIds.index_of("fire"))
	assert_almost_eq(_battle.stats.bonus(&"basic_on_hit:burn"), 1.0, EPSILON)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	_basic_hit(enemy, 100.0)
	assert_eq(_stacks(enemy, EnemyStatuses.Dot.BURN), 1, "1 層燃燒")
	var slot: int = enemy * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
	assert_almost_eq(
		statuses.dot_damage[slot], 100.0 * statuses.dot_ratio(EnemyStatuses.Dot.BURN), EPSILON
	)
	assert_eq(statuses.dot_source[slot], "mg_basic", "記在普攻名下")
	assert_eq(statuses.dot_element[slot], ElementIds.index_of("fire"), "燃燒是火屬性")
	_basic_hit(enemy, 100.0)
	assert_eq(_stacks(enemy, EnemyStatuses.Dot.BURN), 2, "每一下都上")
	_apply({})
	assert_eq(_battle.attack.element, ElementIds.NEUTRAL, "重套天賦：還原")
	assert_eq(_battle.stats.bonus(&"basic_on_hit:burn"), 0.0)
	var other: int = _dummy(Vector2(-3.0, 0.0))
	_basic_hit(other, 100.0)
	assert_eq(_stacks(other, EnemyStatuses.Dot.BURN), 0, "沒有節點不上燃燒")


## 冰矢普攻：水屬性、每一下上 1 層凍傷；凍傷 5 層起碎冰、裂冰就算數（6M.5a）。
func test_frost_basic() -> void:
	_apply({"tal_mg_frost_basic": 1})
	assert_eq(_battle.attack.element, ElementIds.index_of("water"))
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	for k: int in 5:
		_basic_hit(enemy, 100.0)
	assert_eq(_stacks(enemy, EnemyStatuses.Dot.FROSTBITE), 5, "5 下 5 層")
	assert_eq(_stacks(enemy, EnemyStatuses.Dot.BURN), 0, "不上燃燒")
	assert_true(HitLog.counts_as_frozen(_battle.enemies.statuses, enemy), "凍傷 5 層")


## 兩個節點都有（50 點內點不到，但 build 不檢查加點規則）時，依資料順序後面的冰矢普攻生效。
func test_both_basic_nodes_pick_one() -> void:
	var loadout: TalentLoadout = _apply({"tal_mg_fire_basic": 1, "tal_mg_frost_basic": 1})
	assert_eq(loadout.basic_element, "water")
	assert_eq(_battle.attack.element, ElementIds.index_of("water"))
	assert_eq(
		_tree.row_threshold(6) + 1 + _tree.row_threshold(6) + 1 > _tree.max_points,
		true,
		"火、冰第 6 列各要 26 點，合計超過 50"
	)


## 法杖詠律（限法杖）：詠唱速度 +5、急速 +2 每級；不是法杖時不生效。火徑：移動速度 +3% 每級。
func test_staff_chant_and_fire_path() -> void:
	var cast: float = _battle.stats.bonus(StatIds.CAST_SPEED)
	var haste: float = _battle.stats.haste()
	var speed: float = _battle.stats.bonus(StatIds.MOVE_SPEED_BONUS)
	var with_staff: TalentLoadout = _apply({"tal_mg_staff_chant": 3, "tal_mg_fire_path": 2})
	assert_eq(Array(with_staff.inactive), [])
	assert_almost_eq(_battle.stats.bonus(StatIds.CAST_SPEED), cast + 15.0, EPSILON)
	assert_almost_eq(_battle.stats.haste(), haste + 6.0, EPSILON)
	assert_almost_eq(_battle.stats.bonus(StatIds.MOVE_SPEED_BONUS), speed + 0.06, EPSILON)
	var other: TalentLoadout = _apply({"tal_mg_staff_chant": 3}, "one_hand_sword")
	assert_eq(Array(other.inactive), ["tal_mg_staff_chant"])
	assert_almost_eq(_battle.stats.bonus(StatIds.CAST_SPEED), cast, EPSILON, "不生效")


## 燎原（classes.md §4.2）：燒死的怪陣亡爆燃的半徑 2.5 → 4.0 公尺（只有陣亡的爆燃），
## 燃燒傳給 2.5 公尺內最近的 3 隻。
func test_wildfire_death_burst_radius() -> void:
	for with_keystone: bool in [false, true]:
		before_each()
		_apply({"tal_mg_wildfire": 1} if with_keystone else {})
		var statuses: EnemyStatuses = _battle.enemies.statuses
		var dead: int = _dummy(Vector2(0.0, 5.0))
		var outer: int = _dummy(Vector2(3.5, 5.0))
		statuses.apply_dot(dead, EnemyStatuses.Dot.BURN, 12.0, 3.0, "mg_fire_bolt", 3, 4)
		_battle.enemies.hp[dead] = 1.0
		_battle.hits.clear()
		_battle.hits.strike(_battle.enemies, dead, 100.0, "test", false, HitLog.TYPE_MAGIC)
		var hp_before: float = _battle.enemies.hp[outer]
		_battle.dot_effects.after_hits(_battle)
		if with_keystone:
			assert_lt(_battle.enemies.hp[outer], hp_before, "燎原：3.5 公尺的怪吃到爆燃")
		else:
			assert_eq(_battle.enemies.hp[outer], hp_before, "沒有燎原：2.5 公尺外吃不到")


func test_wildfire_three_targets() -> void:
	_apply({"tal_mg_wildfire": 1})
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var dead: int = _dummy(Vector2(0.0, 5.0))
	var near: Array[int] = [
		_dummy(Vector2(0.8, 5.0)), _dummy(Vector2(-1.5, 5.0)), _dummy(Vector2(0.0, 7.3))
	]
	var fourth: int = _dummy(Vector2(-2.4, 5.0))
	statuses.apply_dot(dead, EnemyStatuses.Dot.BURN, 12.0, 3.0, "mg_fire_bolt", 3, 4)
	_battle.enemies.hp[dead] = 1.0
	_battle.hits.clear()
	_battle.hits.strike(_battle.enemies, dead, 100.0, "test", false, HitLog.TYPE_MAGIC)
	_battle.talent_runtime.after_hits(_battle, 0, _battle.hits.size())
	assert_eq(_battle.talent_runtime.wildfire_spreads, 3)
	for index: int in near:
		assert_eq(_stacks(index, EnemyStatuses.Dot.BURN), 4, "層數也傳過去")
	assert_eq(_stacks(fourth, EnemyStatuses.Dot.BURN), 0, "第 4 近的不燒")


## 說明文字：火矢普攻的機率顯示成百分比，屬性那一筆不佔「%s」。
func test_basic_node_text() -> void:
	var node: Dictionary = _tree.nodes["tal_mg_fire_basic"]
	assert_eq(Array(TalentText.values(node, 1, GameData.passives)), ["100%"])
