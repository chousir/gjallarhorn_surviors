extends "res://tests/fixtures/baseline_test.gd"
## 場地互動物件（M-46、SX-46）的管理器與命中路徑：讀現行資料、灰燼邊疆、固定種子。
## 擺放（兩張地圖 × 種子 1～3）：數量在 spawn_count 內、落點合法、離出生點夠遠、同種子同結果。
## 受擊規則：打 2 下觸發、第一下後預備倒數到了也觸發、同一個來源同一步只算一下、one_shot 消失、
## respawn 充能後回來、暫停時打不到也不倒數。
## 命中路徑：普攻揮砍（有怪時順便打到、沒有怪時改打物件）、投射物（穿過不消耗）、範圍、控制、震擊、
## 爆炸、區域、環繞、火牆、反震、神祇的範圍；怪物的預警範圍（有傷害的才算）與衝刺。
## 測試自己建物件（不吃地圖檔的擺放），生成、事件、頭目都關掉。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261215
const DELTA: float = 1.0 / 60.0
const TELEGRAPH: float = 0.4
const RESPAWN: float = 40.0
const BODY: float = 0.6
const VENT: Dictionary = {
	"id": "ia_t_vent",
	"kind": "hazard_prop",
	"lifecycle": "respawn",
	"respawn_sec": RESPAWN,
	"spawn_count": [1, 1],
	"hit_count": 2,
	"telegraph_sec": TELEGRAPH,
	"radius": 4.0,
	"body_radius": BODY,
	"chain_trigger": false,
	"greybox_color": "ffcc00",
}
const KEG: Dictionary = {
	"id": "ia_t_keg",
	"kind": "hazard_prop",
	"lifecycle": "one_shot",
	"spawn_count": [1, 1],
	"hit_count": 2,
	"telegraph_sec": TELEGRAPH,
	"radius": 4.0,
	"body_radius": BODY,
	"chain_trigger": true,
	"greybox_color": "aa3300",
}
const CRATE: Dictionary = {
	"id": "ia_t_crate",
	"kind": "breakable_loot",
	"lifecycle": "one_shot",
	"spawn_count": [1, 1],
	"hit_count": 1,
	"telegraph_sec": 0.0,
	"radius": 1.0,
	"body_radius": BODY,
	"chain_trigger": false,
	"greybox_color": "886644",
}
const VENT_TYPE: int = 0
const KEG_TYPE: int = 1
const CRATE_TYPE: int = 2

var _battle: Battle
var _props: MapInteractables


func before_each() -> void:
	super()
	use_live_data()


func _make(class_id: String = "swordsman") -> Battle:
	var map_data: Dictionary = GameData.get_map(MAP_ID)
	var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	battle.xp_enabled = false
	_props = MapInteractables.new(
		[VENT, KEG, CRATE], GameData.get_balance_section(MapInteractables.KEY_SECTION)
	)
	_props.hazards = battle.hazards
	battle.interactables = _props
	battle.attack.interactables = _props
	battle.projectiles.interactables = _props
	_battle = battle
	return battle


## 在玩家旁邊 offset 放一個 type 種的物件，回傳索引。
func _put(type: int, offset: Vector2) -> int:
	_props._add(_battle.motor.position + offset, type)
	return _props.count() - 1


func _step(seconds: float) -> void:
	var view: ViewFrame = ViewFrame.around(
		_battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)
	for k: int in maxi(1, roundi(seconds / DELTA)):
		_battle.step(DELTA, view)


func _spawn_enemy(offset: Vector2) -> int:
	var type_index: int = _battle.enemies.type_ids.find("mob_draugr")
	return _battle.enemies.spawn(type_index, _battle.motor.position + offset)


# --- 擺放 ---


func test_place_on_both_maps() -> void:
	var config: Dictionary = GameData.get_balance_section(MapInteractables.KEY_SECTION)
	for map_id: String in ["map_ashen_marches", "map_nidavellir_deeps"]:
		var map_data: Dictionary = GameData.get_map(map_id)
		var entries: Array = map_data.get(MapInteractables.KEY_SECTION, [])
		assert_gt(entries.size(), 0, "%s 有場地互動物件" % map_id)
		var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
		for seed_value: int in [1, 2, 3]:
			var props: MapInteractables = MapInteractables.new(entries, config)
			props.place(map, map.spawn, Rng.new(seed_value))
			var again: MapInteractables = MapInteractables.new(entries, config)
			again.place(map, map.spawn, Rng.new(seed_value))
			assert_eq(props.positions, again.positions, "%s 種子 %d：同種子同擺放" % [map_id, seed_value])
			_check_layout(map_id, seed_value, map, entries, props, config)


func _check_layout(
	map_id: String,
	seed_value: int,
	map: ArenaMap,
	entries: Array,
	props: MapInteractables,
	config: Dictionary
) -> void:
	var label: String = "%s 種子 %d" % [map_id, seed_value]
	var reached: PackedByteArray = BrazierLayout.reachable_cells(map, BODY, map.spawn)
	var rails: RailNetwork = RailNetwork.from_tiles(map.tiles)
	var clearance: float = float(config.get("clearance", 1.0))
	var per_type: PackedInt32Array = []
	per_type.resize(entries.size())
	for k: int in props.count():
		per_type[props.types[k]] += 1
		var point: Vector2 = props.positions[k]
		assert_true(BrazierLayout.spot_ok(map, reached, rails, point, clearance), "%s：落點合法" % label)
		assert_gte(
			point.distance_to(map.spawn),
			float(config.get("spawn_distance", 0.0)) - float(config.get("cluster_spread", 0.0)),
			"%s：離出生點夠遠" % label
		)
	for type: int in entries.size():
		var bounds: Array = (entries[type] as Dictionary).get("spawn_count", [0, 0])
		assert_between(
			per_type[type], int(bounds[0]), int(bounds[1]), "%s：種類 %d 的數量" % [label, type]
		)
	print("[interactables] %s：%s" % [label, per_type])


# --- 受擊規則 ---


func test_two_hits_trigger() -> void:
	_make()
	var vent: int = _put(VENT_TYPE, Vector2(30.0, 0.0))
	_props.strike(vent, "a")
	assert_eq(_props.states[vent], MapInteractables.STATE_ARMED, "第一下進入預備")
	assert_eq(_battle.hazards.hazards.size(), 1, "預備時有預告圈")
	_props.strike(vent, "b")
	_step(DELTA)
	assert_eq(_props.step_triggered, PackedInt32Array([vent]), "第二下觸發，下一步引爆")
	assert_eq(_props.states[vent], MapInteractables.STATE_CHARGING, "可重生的進入充能")
	assert_eq(_props.total_triggered, 1)


func test_armed_timeout_triggers() -> void:
	_make()
	var keg: int = _put(KEG_TYPE, Vector2(30.0, 0.0))
	_props.strike(keg, "a")
	_step(TELEGRAPH - 0.1)
	assert_eq(_props.states[keg], MapInteractables.STATE_ARMED, "倒數還沒到")
	_step(0.15)
	assert_eq(_props.states[keg], MapInteractables.STATE_GONE, "倒數到了引爆，單次型消失")
	assert_eq(_props.total_triggered, 1)
	_props.strike(keg, "c")
	assert_eq(_props.total_hits, 1, "消失的打不到")


func test_same_source_once_per_step() -> void:
	_make()
	var keg: int = _put(KEG_TYPE, Vector2(30.0, 0.0))
	_props.strike(keg, "a")
	_props.strike(keg, "a")
	_props.hit_circle(_props.positions[keg], 1.0, "a")
	assert_eq(_props.hits[keg], 1, "同一個來源同一步只算一下")
	_step(DELTA)
	_props.strike(keg, "a")
	assert_eq(_props.states[keg], MapInteractables.STATE_GONE, "下一步同一個來源再算一下")


func test_respawn_cycle() -> void:
	_make()
	var vent: int = _put(VENT_TYPE, Vector2(30.0, 0.0))
	_props.strike(vent, "a")
	_props.strike(vent, "b")
	assert_false(_props.is_live(vent), "充能中打不到")
	_step(RESPAWN - 1.0)
	assert_eq(_props.states[vent], MapInteractables.STATE_CHARGING, "還在充能")
	_step(1.1)
	assert_eq(_props.states[vent], MapInteractables.STATE_IDLE, "充能完回來")
	assert_eq(_props.hits[vent], 0, "受擊數歸零")


func test_paused() -> void:
	_make()
	var keg: int = _put(KEG_TYPE, Vector2(30.0, 0.0))
	_props.strike(keg, "a")
	_props.set_paused(true)
	_step(1.0)
	assert_eq(_props.states[keg], MapInteractables.STATE_ARMED, "暫停時不倒數")
	_props.strike(keg, "b")
	assert_eq(_props.hits[keg], 1, "暫停時打不到")
	_props.set_paused(false)
	_step(TELEGRAPH + 0.05)
	assert_eq(_props.states[keg], MapInteractables.STATE_GONE, "恢復後照原本的倒數")


# --- 玩家的命中路徑 ---


func test_basic_swing_with_enemy() -> void:
	_make()
	_battle.attack.cooldown = 0.0
	_spawn_enemy(Vector2(1.2, 0.0))
	var beside: int = _put(CRATE_TYPE, Vector2(1.2, 0.8))
	var behind: int = _put(CRATE_TYPE, Vector2(-1.5, 0.0))
	_step(DELTA)
	assert_gt(_battle.attack.attack_count, 0, "對怪出手")
	assert_eq(_props.states[beside], MapInteractables.STATE_GONE, "揮砍的扇形打到旁邊的物件")
	assert_eq(_props.states[behind], MapInteractables.STATE_IDLE, "背後的打不到")
	assert_eq(_battle.enemies.count, 1, "物件不在怪物管理裡")


func test_basic_falls_back_to_prop() -> void:
	for class_id: String in ["swordsman", "mage"]:
		_make(class_id)
		_battle.attack.cooldown = 0.0
		var crate: int = _put(CRATE_TYPE, Vector2(0.0, minf(_battle.attack.reach, 3.0)))
		var far: int = _put(CRATE_TYPE, Vector2(_battle.attack.reach + 5.0, 0.0))
		var keg: int = _put(KEG_TYPE, Vector2(0.0, -minf(_battle.attack.reach, 3.0)))
		_step(0.6)
		assert_eq(_props.hits[keg], 0, "%s：機關不會被自己找去打" % class_id)
		assert_eq(_props.states[crate], MapInteractables.STATE_GONE, "%s：沒有怪時改打物件" % class_id)
		assert_eq(_props.states[far], MapInteractables.STATE_IDLE, "%s：射程外的不打" % class_id)


func test_projectile_passes_through() -> void:
	_make()
	var crate: int = _put(CRATE_TYPE, Vector2(3.0, 0.0))
	var enemy: int = _spawn_enemy(Vector2(6.0, 0.0))
	var hp: float = _battle.enemies.hp[enemy]
	var origin: Vector2 = _battle.motor.position + Vector2(0.5, 0.0)
	_battle.projectiles.fire(origin, Vector2.RIGHT, 10.0, 0.2, 5.0, 20.0, "test_bolt")
	_battle.attack.cooldown = INF
	_step(0.4)
	assert_eq(_props.states[crate], MapInteractables.STATE_GONE, "投射物打到物件")
	_step(0.4)
	assert_lt(_battle.enemies.hp[enemy], hp, "沒被物件擋下，打到後面的怪")


func _fire(skill_id: String, target: int, at: Vector2) -> SkillInstance:
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
	skill.behavior.fire(_battle, skill, target, at)
	return skill


func test_area_control_shock_explode() -> void:
	for case: Array in [
		["swordsman", "sw_flame_burst", false],
		["mage", "mg_frost_nova", false],
		["swordsman", "sw_shield_slam", true],
		["mage", "mg_fire_ball", true],
	]:
		_make(str(case[0]))
		_battle.attack.cooldown = INF
		var crate: int = _put(CRATE_TYPE, Vector2(1.5, 1.0))
		var skill_id: String = str(case[1])
		if bool(case[2]):
			var enemy: int = _spawn_enemy(Vector2(1.5, 0.0))
			var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
			if skill.behavior is ProjectileBehavior:
				_battle.skills._explode(
					_battle, skill, _battle.enemies.positions[enemy], enemy, 10.0, 10.0
				)
			else:
				skill.behavior.fire(_battle, skill, enemy, _battle.enemies.positions[enemy])
		else:
			_fire(skill_id, EnemyManager.NONE, _battle.motor.position)
		assert_eq(_props.states[crate], MapInteractables.STATE_GONE, "%s 打到物件" % skill_id)


func test_zone_orbit_wall() -> void:
	for case: Array in [
		["swordsman", "sw_whirlwind"],
		["mage", "mg_blizzard"],
		["mage", "mg_fire_orbit"],
		["mage", "mg_fire_wall"]
	]:
		_make(str(case[0]))
		_battle.attack.cooldown = INF
		var skill_id: String = str(case[1])
		var crates: Array[int] = []
		for offset: Vector2 in [
			Vector2(1.5, 0.0),
			Vector2(0.0, 1.5),
			Vector2(-1.5, 0.0),
			Vector2(0.0, -1.5),
			Vector2(4.0, 0.0)
		]:
			crates.append(_put(CRATE_TYPE, offset))
		_fire(skill_id, EnemyManager.NONE, _battle.motor.position + Vector2(4.0, 0.0))
		for skill: SkillInstance in _battle.skills.skills:
			skill.cooldown_remaining = INF
		_step(1.5)
		var broken: int = 0
		for crate: int in crates:
			if _props.states[crate] == MapInteractables.STATE_GONE:
				broken += 1
		assert_gt(broken, 0, "%s 打到物件（%d 個）" % [skill_id, broken])


func test_thorns_and_god_circle() -> void:
	_make()
	var crate: int = _put(CRATE_TYPE, Vector2(1.0, 0.0))
	var endure: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_endure"))
	var spec: Dictionary = endure.param_value("thorns")
	assert_false(spec.is_empty(), "霸體有反震的設定")
	(endure.behavior as BuffBehavior)._thorns(_battle, endure, spec)
	assert_eq(_props.states[crate], MapInteractables.STATE_GONE, "反震打到物件")
	var other: int = _put(CRATE_TYPE, Vector2(-2.0, 0.0))
	GodModifier.strike_circle(
		_battle, _battle.motor.position, 3.0, CharacterStats.SCALING_ATK, 1.0, "god_test", 0
	)
	assert_eq(_props.states[other], MapInteractables.STATE_GONE, "神祇的範圍打到物件")


# --- 怪物的命中路徑 ---


func test_monster_hazard_hits_prop() -> void:
	_make()
	_battle.attack.cooldown = INF
	var keg: int = _put(KEG_TYPE, Vector2(10.0, 0.0))
	var other: int = _put(KEG_TYPE, Vector2(-10.0, 0.0))
	_battle.hazards.add_circle(_props.positions[keg], 1.0, 0.1, 20.0)
	_battle.hazards.add_circle(_props.positions[other], 1.0, 0.1, 0.0)
	_step(0.2)
	assert_eq(_props.hits[keg], 1, "有傷害的預警範圍打到物件")
	assert_eq(_props.states[other], MapInteractables.STATE_IDLE, "只是預告（傷害 0）的不算")


func test_dashing_monster_hits_prop() -> void:
	_make()
	_battle.attack.cooldown = INF
	var keg: int = _put(KEG_TYPE, Vector2(12.0, 0.0))
	var idle: int = _put(KEG_TYPE, Vector2(-12.0, 0.0))
	var dasher: int = _battle.enemies.spawn(
		_battle.enemies.type_ids.find("mob_draugr"), _props.positions[keg]
	)
	var walker: int = _battle.enemies.spawn(
		_battle.enemies.type_ids.find("mob_draugr"), _props.positions[idle]
	)
	_battle.enemies.abilities.phases[dasher] = EnemyAbilities.PHASE_DASH
	_props._monster_hits(_battle)
	assert_eq(_props.hits[keg], 1, "衝刺中的怪撞到物件")
	assert_eq(_props.hits[idle], 0, "一般走過的怪不算")
	assert_gte(walker, 0)
