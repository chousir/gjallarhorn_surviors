extends "res://tests/fixtures/baseline_test.gd"
## 可破壞資源物（M-46 breakable_loot、SX-46）：讀現行資料，固定種子。
## 打 1 下就碎、不傷角色；必掉局內碎銀（菁英一份的 2～4 倍）、15% 掉局外碎銀袋（20～40 × 階級，撿到加進
## RunState.home_silver）、3% 掉烤肉或磁鐵；每 240 秒在邏輯視野外補到 12 個；打倒災主後的拾取時間也撿得到；
## bot 順路走過去；遠處的物件不做命中檢查。

const MAPS: PackedStringArray = ["map_ashen_marches", "map_nidavellir_deeps"]
const SEED: int = 20261215
const DELTA: float = 1.0 / 60.0

var _battle: Battle
var _props: MapInteractables


func before_each() -> void:
	super()
	use_live_data()


func _make(map_id: String, class_id: String = "swordsman") -> void:
	var map_data: Dictionary = GameData.get_map(map_id)
	_battle = Battle.new(
		ArenaMap.from_layout(map_data.get("layout", {})),
		GameData.get_class_data(class_id),
		GameData.map_monsters(map_id),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	_battle.spawner.enabled = false
	_battle.xp_enabled = false
	_battle.combat_enabled = false
	_battle.loot_enabled = true
	_battle.gear_drops = Arena.make_gear_drops(map_id, class_id, 0.0, _battle.gear_rng)
	MapInteractables.attach(_battle, map_data)
	_props = _battle.interactables


func _view() -> ViewFrame:
	return ViewFrame.around(
		_battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)


func _step(seconds: float = DELTA) -> void:
	for k: int in maxi(1, roundi(seconds / DELTA)):
		_battle.step(DELTA, _view())


func _loot_type() -> int:
	return _props.type_loot.find(1)


## 玩家旁邊 offset 放一個資源物。
func _put(offset: Vector2) -> int:
	_props._add(_battle.motor.position + offset, _loot_type())
	return _props.count() - 1


func test_one_hit_breaks_and_harmless() -> void:
	for map_id: String in MAPS:
		_make(map_id)
		_props.clear()
		var crate: int = _put(Vector2(1.0, 0.0))
		_props.strike(crate, "a")
		assert_eq(_props.states[crate], MapInteractables.STATE_GONE, "%s：1 下就碎" % map_id)
		_step()
		assert_eq(_battle.run.hp, _battle.run.max_hp, "不傷角色")
		assert_eq(_props.loot.broken, 1)
		assert_eq(_props.effects.total_player_hits, 0)


func test_drop_rates() -> void:
	_make(MAPS[1])
	_props.clear()
	var elite: float = _battle.chests.overflow_silver
	var tier: int = _battle.gear_drops.top_tier()
	assert_eq(tier, 2, "礦坑的最高階級")
	var bags: int = 0
	var supplies: int = 0
	const ROUNDS: int = 2000
	for k: int in ROUNDS:
		var before: float = _props.loot.silver_dropped
		var bag_before: int = _props.loot.bag_silver_dropped
		var crate: int = _put(Vector2(5.0, 0.0))
		_props.loot.smash(_battle, _props, crate)
		var silver: float = _props.loot.silver_dropped - before
		if silver < elite * 2.0 - 0.01 or silver > elite * 4.0 + 0.01:
			fail_test("局內碎銀 %.1f 不在菁英的 2～4 倍" % silver)
			return
		var bag: int = _props.loot.bag_silver_dropped - bag_before
		if bag > 0:
			bags += 1
			if bag < 20 * tier or bag > 40 * tier:
				fail_test("碎銀袋 %d 不在 20～40 × 階級" % bag)
				return
	supplies = _props.loot.supplies
	assert_between(float(bags) / ROUNDS, 0.12, 0.18, "15%% 掉碎銀袋（%d）" % bags)
	assert_between(float(supplies) / ROUNDS, 0.018, 0.042, "3%% 掉補給（%d）" % supplies)


func test_bag_goes_home() -> void:
	_make(MAPS[0])
	_props.clear()
	_props.loot.bags.drop(_battle.motor.position + Vector2(2.0, 0.0), 35.0)
	_props.loot.bags.drop(_battle.motor.position + Vector2(20.0, 0.0), 25.0)
	_step(1.0)
	assert_eq(_battle.run.home_silver, 35, "撿到的加進帶回主城的碎銀")
	assert_eq(_battle.silver, 0.0, "不算局內碎銀")
	_battle.magnets.drop(_battle.motor.position, 1.0)
	_step(2.0)
	assert_eq(_battle.run.home_silver, 60, "磁鐵也吸碎銀袋")
	_props.loot.bags.drop(_battle.motor.position + Vector2(1.0, 0.0), 10.0)
	_battle.victory.seconds = 5.0
	_battle.victory.begin(_battle)
	_step(1.0)
	assert_eq(_battle.run.home_silver, 70, "打倒災主後的拾取時間也撿得到")


func test_refill_outside_view() -> void:
	for map_id: String in MAPS:
		_make(map_id)
		var start: int = _props.live_loot()
		assert_between(start, 15, 20, "%s 開局 15～20 個" % map_id)
		_props.loot.refill_left = DELTA
		_step()
		assert_eq(_props.live_loot(), start, "還夠多就不補")
		for k: int in _props.count():
			if _props.type_loot[_props.types[k]] != 0:
				_props.states[k] = MapInteractables.STATE_GONE
		var before: int = _props.count()
		_props.loot.refill_left = DELTA
		_step()
		assert_eq(_props.live_loot(), 12, "%s 補到 12 個" % map_id)
		assert_almost_eq(_props.loot.refill_left, 240.0, 0.1, "240 秒後再補")
		for k: int in range(before, _props.count()):
			assert_false(_view().contains(_props.positions[k]), "補在邏輯視野外")


func test_point_blank_projectile() -> void:
	_make(MAPS[0], "mage")
	_props.clear()
	var crate: int = _put(Vector2(0.1, 0.0))
	_battle.projectiles.fire(
		_battle.motor.position, Vector2.RIGHT, 10.0, 0.2, 5.0, 20.0, "test_bolt"
	)
	_step(0.1)
	assert_eq(_props.states[crate], MapInteractables.STATE_GONE, "站在箱子上射出的也打得碎")


func test_far_props_not_checked() -> void:
	_make(MAPS[0])
	_props.clear()
	var near: int = _put(Vector2(5.0, 0.0))
	var far: int = _put(Vector2(MapInteractables.ACTIVE_RANGE + 10.0, 0.0))
	_step()
	assert_true(_props._near.has(near))
	assert_false(_props._near.has(far), "遠處的不檢查命中")


## 查格子的結果和逐個比對一致（隨機的投射物線段）。
func test_projectile_grid_matches_scan() -> void:
	_make(MAPS[1])
	_battle.motor.position = _props.positions[0]
	_step()
	var rng: Rng = Rng.new(7)
	var touched: int = 0
	for n: int in 3000:
		var anchor: Vector2 = _props.positions[rng.randi_range(0, _props.count() - 1)]
		var from: Vector2 = anchor + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 3.0
		var to: Vector2 = from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 1.0)
		var expected: int = 0
		for k: int in _props.count():
			var reach: float = 0.3 + _props.body_radius(k)
			var inside: bool = _props.positions[k].distance_to(from) <= reach
			if inside and _props.type_loot[_props.types[k]] == 0:
				continue
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(
				_props.positions[k], from, to
			)
			if near.distance_to(_props.positions[k]) <= reach:
				expected += 1
		_props._struck.clear()
		_props.states.fill(MapInteractables.STATE_IDLE)
		_props.hits.fill(0)
		var before: int = _props.total_hits
		_props.hit_entering(from, to, 0.3, "probe")
		if _props.total_hits - before != expected:
			fail_test("線段 %s→%s：%d，應該 %d" % [from, to, _props.total_hits - before, expected])
			return
		touched += expected
	assert_gt(touched, 100, "有打到的樣本（%d）" % touched)


func test_bot_takes_crates() -> void:
	_make(MAPS[0])
	_props.clear()
	var position: Vector2 = _battle.motor.position
	assert_eq(BotProps.crate_point(_battle, position), Vector2.INF)
	var crate: int = _put(Vector2(5.0, 0.0))
	assert_eq(BotProps.crate_point(_battle, position), _props.positions[crate], "順路的箱子")
	_props.loot.bags.drop(position + Vector2(0.0, 5.0 - 1.0), 30.0)
	assert_eq(BotProps.crate_point(_battle, position), position + Vector2(0.0, 4.0), "比較近的碎銀袋")
