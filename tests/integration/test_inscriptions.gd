extends "res://tests/fixtures/baseline_test.gd"
## 熔角銘文殘碑（SX-43；03-formulas.md 第 19 節「事件」）：讀現行資料（快照裡沒有 inscription），
## 尼達維勒深淵、固定種子；圍攻潮、菁英小隊、號角、火盆、計時菁英、頭目都關掉，玩家直接搬位置
## （不攻擊、不受傷）。
## 只在名單上的地圖、帳號未滿才放；落點在前方扇形、不在軌道上；累計讀完；不動世界亂數；
## 紀錄有上限、結算（含陣亡）不會蓋掉。

const MAP_ID: String = "map_nidavellir_deeps"
const SEED: int = 20261208
const DELTA: float = 1.0 / 30.0
const RECORDED: int = 1

var _config: Dictionary
var _events: Dictionary


func before_each() -> void:
	super()
	use_live_data()
	_events = GameData.get_balance_section("events")
	_config = _events.get("inscription", {})


func _make(armed: bool) -> Battle:
	var map_data: Dictionary = GameData.get_map(MAP_ID)
	var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.loot_enabled = true
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	MapHazards.attach(battle, map_data)
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	var events: EventDirector = battle.director.events
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_defense_at = INF
	events.next_brazier_at = INF
	if armed:
		events.arm_inscription(RECORDED, SEED + 1)
	return battle


func _view(battle: Battle) -> ViewFrame:
	return ViewFrame.around(
		battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)


func _run(battle: Battle, seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		battle.step(DELTA, _view(battle))


## 跳到殘碑出現的時間。
func _appear(battle: Battle) -> EventDirector:
	var events: EventDirector = battle.director.events
	battle.director.elapsed = float(_config["first_time"]) - DELTA
	_run(battle, DELTA * 3.0)
	assert_true(events.inscription_active, "殘碑出現")
	return events


func _count(battle: Battle, kind: String) -> int:
	var found: int = 0
	for entry: Dictionary in battle.director.history:
		if str(entry["kind"]) == kind:
			found += 1
	return found


func test_only_listed_maps_and_below_cap() -> void:
	var cap: int = int(_config.get("record_cap", 0))
	assert_eq(cap, 3, "上限 3 塊")
	assert_true(EventDirector.wants_inscription(_events, MAP_ID, 0), "礦坑、0 塊")
	assert_true(EventDirector.wants_inscription(_events, MAP_ID, cap - 1), "礦坑、差一塊")
	assert_false(EventDirector.wants_inscription(_events, MAP_ID, cap), "讀滿了不放")
	assert_false(EventDirector.wants_inscription(_events, "map_ashen_marches", 0), "灰燼邊疆不放")
	assert_false(EventDirector.wants_inscription({}, MAP_ID, 0), "資料沒有 inscription 時不放")


func test_not_armed_places_nothing() -> void:
	var battle: Battle = _make(false)
	battle.director.elapsed = float(_config["first_time"]) - DELTA
	_run(battle, 2.0)
	assert_false(battle.director.events.inscription_active, "沒打開就不放")
	assert_eq(_count(battle, EventDirector.KIND_INSCRIPTION_APPEAR), 0, "沒有公告")


func test_arm_without_config_does_nothing() -> void:
	var battle: Battle = _make(false)
	var events: EventDirector = EventDirector.new({}, battle.director)
	events.arm_inscription(0, SEED)
	assert_false(events.inscription_armed, "資料沒有 inscription")


## 落點同火盆：移動方向前方的扇形、距離範圍內、不壓障礙物、走得到、不在軌道上。
func test_spot_ahead_and_off_rails() -> void:
	var half: float = deg_to_rad(float(_config["fan_deg"])) * 0.5
	var low: float = float(_config["distance_min"])
	var high: float = float(_config["distance_max"])
	var clearance: float = float(_config["clearance"])
	for facing: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
		var battle: Battle = _make(true)
		battle.motor.facing = facing
		var events: EventDirector = _appear(battle)
		if not events.inscription_active:
			continue
		var offset: Vector2 = events.inscription_point - battle.motor.position
		assert_between(offset.length(), low - 1e-3, high + 1e-3, "距離")
		assert_lte(absf(facing.angle_to(offset)), half + 1e-3, "在前方扇形內")
		assert_false(battle.map.overlaps_circle(events.inscription_point, clearance), "不壓障礙物")
		assert_true(battle.spawner.is_reachable(events.inscription_point), "走得到")
		assert_false(
			EventDirector._on_rails(battle, events.inscription_point, clearance), "不在礦車軌道上"
		)
		assert_eq(_count(battle, EventDirector.KIND_INSCRIPTION_APPEAR), 1, "公告一次")


## 在圈內累計 read_time 秒（進出不歸零）讀完；公告帶讀完後的塊數；之後不再放。
func test_reads_cumulatively_once() -> void:
	var battle: Battle = _make(true)
	var events: EventDirector = _appear(battle)
	var point: Vector2 = events.inscription_point
	var read_time: float = float(_config["read_time"])
	var inside: Vector2 = point + Vector2(float(_config["radius"]) * 0.5, 0.0)
	battle.motor.position = inside
	_run(battle, read_time * 0.5)
	battle.motor.position = point + Vector2(float(_config["radius"]) + 3.0, 0.0)
	_run(battle, 2.0)
	assert_almost_eq(events.inscription_progress, read_time * 0.5, DELTA * 2.0, "離圈不歸零")
	assert_true(events.inscription_active, "還沒讀完")
	battle.motor.position = inside
	_run(battle, read_time * 0.5 + DELTA * 3.0)
	assert_false(events.inscription_active, "讀完收起")
	assert_true(events.inscription_read, "讀完")
	var read: Array[Dictionary] = []
	for entry: Dictionary in battle.director.history:
		if str(entry["kind"]) == EventDirector.KIND_INSCRIPTION_READ:
			read.append(entry)
	assert_eq(read.size(), 1, "讀完公告一次")
	if not read.is_empty():
		assert_eq(str(read[0]["id"]), str(RECORDED + 1), "公告帶讀完後的塊數")
	battle.director.elapsed += 100.0
	_run(battle, 2.0)
	assert_false(events.inscription_active, "每局只有一塊")
	assert_eq(_count(battle, EventDirector.KIND_INSCRIPTION_APPEAR), 1, "不再出現")


## 災主戰：其他事件停了（halt、SpawnDirector 不再呼叫 step），殘碑還在、照常可讀。
func test_stays_and_reads_in_calamity() -> void:
	var battle: Battle = _make(true)
	var events: EventDirector = _appear(battle)
	events.halt()
	battle.director.calamity.active = true
	_run(battle, 1.0)
	assert_true(events.inscription_active, "災主登場（halt）後殘碑還在")
	battle.motor.position = events.inscription_point
	_run(battle, float(_config["read_time"]) + DELTA * 3.0)
	assert_true(events.inscription_read, "災主戰中照常讀完")


## 殘碑用自己的亂數：打開與沒打開的兩局，世界亂數的序列一樣。
func test_world_rng_untouched() -> void:
	var armed: Battle = _make(true)
	var plain: Battle = _make(false)
	for battle: Battle in [armed, plain]:
		battle.director.elapsed = float(_config["first_time"]) - DELTA
		_run(battle, 1.0)
	assert_true(armed.director.events.inscription_active, "打開的那局放了殘碑")
	assert_eq(armed.rng.randf(), plain.rng.randf(), "世界亂數沒被動到")


## 紀錄：加一、最多 cap；之後的結算（含陣亡：擊殺、首殺、Job、卡片）不會蓋掉。
func test_record_cap_and_settlement_keeps_it() -> void:
	var cap: int = int(_config["record_cap"])
	var account: Dictionary = {}
	for k: int in cap + 2:
		Achievements.record_inscription(account, cap)
	assert_eq(Achievements.record_of(account, Achievements.RECORD_INSCRIPTIONS), cap, "上限")
	Achievements.record_expedition(account, 120, PackedStringArray(), 4, [])
	assert_eq(Achievements.record_of(account, Achievements.RECORD_INSCRIPTIONS), cap, "結算後還在")
	assert_true(Achievements.is_record_key(Achievements.RECORD_INSCRIPTIONS), "合法的紀錄 key")
