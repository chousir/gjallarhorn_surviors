extends GutTest
## 打倒災主之後的拾取時間（SX-53）：災主死亡的那一步結束時清場（怪、頭目控制器、預警、敵方投射物），
## 地圖危險暫停，倒數 seconds 秒才通關；這段時間不生怪、不扣血、計時不走、地上的掉落物還在而且撿得到。
## seconds = 0（預設）時打倒就通關；放棄遠征 = 提早結束，照通關算。

const MAP_ID: String = "map_ashen_marches"
const VIEW: Rect2 = Rect2(-10.0, -10.0, 20.0, 20.0)
const STEP: float = 0.05
const LAP: float = 10.0
const FAR: Vector2 = Vector2(25.0, 0.0)


func _battle() -> Battle:
	var map_data: Dictionary = GameData.get_map(MAP_ID)
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(map_data.get("layout", {})),
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(7),
		GameData.skills
	)
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	MapHazards.attach(battle, map_data)
	battle.loot_enabled = true
	battle.draft_enabled = false
	return battle


## 放一隻 1 HP 的災主在玩家旁邊，另外放幾隻一般怪在遠處，跑到災主死亡（拾取時間開始或直接通關）。
func _kill_calamity(battle: Battle) -> void:
	var offset: Vector2 = Vector2(
		float(battle.roster[battle.enemies.type_index_of("boss_esk")]["radius"]) + 0.8, 0.0
	)
	var boss: BossController = battle.director.place_boss(
		battle, "boss_esk", battle.motor.position + offset
	)
	battle.enemies.hp[boss.index_in(battle.enemies)] = 1.0
	var mob: int = battle.enemies.type_index_of(str(battle.roster[0]["id"]))
	for k: int in 5:
		battle.enemies.spawn(mob, battle.motor.position + FAR + Vector2(0.0, k))
	battle.hazards.add_circle(battle.motor.position, 3.0, 5.0, 50.0)
	for k: int in 400:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		if battle.victory.active or battle.run.cleared:
			return


func test_without_seconds_the_calamity_clears_at_once() -> void:
	var battle: Battle = _battle()
	_kill_calamity(battle)
	assert_true(battle.run.cleared, "seconds = 0：打倒就通關")
	assert_false(battle.victory.active, "沒有拾取時間")


func test_lap_clears_the_field_and_waits_before_clearing() -> void:
	var battle: Battle = _battle()
	battle.victory.seconds = LAP
	_kill_calamity(battle)
	assert_true(battle.victory.active, "打倒災主 → 拾取時間開始")
	assert_false(battle.run.cleared, "還沒通關")
	assert_false(battle.is_over(), "還沒出結算")
	assert_eq(battle.enemies.count, 0, "場上的怪全部消失")
	assert_true(battle.director.bosses.is_empty(), "頭目控制器清掉")
	assert_true(battle.hazards.hazards.is_empty(), "預警範圍清掉")
	assert_eq(battle.hostile.count, 0, "敵方投射物清掉")
	assert_true(battle.map_hazards.paused, "地圖危險暫停")
	var kills: int = battle.run.kills
	var elapsed: float = battle.run.elapsed
	var hp: float = battle.run.hp
	battle.drop_field.drop(
		battle.motor.position + Vector2(6.0, 0.0),
		{"kind": "card", "card": "x"},
		battle.map,
		Rng.new(1)
	)
	var dropped: int = battle.drop_field.count()
	for k: int in roundi((LAP - 1.0) / STEP):
		battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_false(battle.run.cleared, "9 秒時還沒通關")
	assert_eq(battle.enemies.count, 0, "拾取時間不生怪")
	assert_eq(battle.run.kills, kills, "清場不算擊殺")
	assert_almost_eq(battle.run.elapsed, elapsed, 0.001, "遊戲計時不走")
	assert_gte(battle.run.hp, hp, "不扣血（撿魂晶升級會回血）")
	assert_eq(battle.drop_field.count(), dropped, "地上的掉落物還在（沒走過去就不會撿）")
	assert_almost_eq(battle.victory.remaining, 1.0, STEP + 0.001, "倒數剩 1 秒")
	battle.motor.position = battle.drop_field.positions[dropped - 1]
	for k: int in roundi(1.5 / STEP):
		battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_true(battle.run.cleared, "時間到 → 通關")
	assert_false(battle.victory.active, "拾取時間結束")
	assert_eq(battle.drop_field.count(), dropped - 1, "拾取時間內走過去撿得到")


func test_finishing_early_still_counts_as_a_clear() -> void:
	var battle: Battle = _battle()
	battle.victory.seconds = LAP
	_kill_calamity(battle)
	assert_true(battle.victory.active, "拾取時間開始")
	battle.victory.finish(battle)
	assert_true(battle.run.cleared, "提早結束（放棄遠征）照通關算")
	assert_false(battle.run.abandoned, "不是放棄")
	assert_true(battle.is_over(), "出結算")


## 災主死亡被偵測到的那一步：同一步裡到期的範圍、貼身的怪都不扣血（拾取時間與直接通關都一樣）。
func test_the_step_the_calamity_dies_deals_no_damage() -> void:
	for seconds: float in [0.0, LAP]:
		var battle: Battle = _battle()
		battle.victory.seconds = seconds
		var offset: Vector2 = Vector2(
			float(battle.roster[battle.enemies.type_index_of("boss_esk")]["radius"]) + 0.8, 0.0
		)
		var boss: BossController = battle.director.place_boss(
			battle, "boss_esk", battle.motor.position + offset
		)
		var mob: int = battle.enemies.type_index_of(str(battle.roster[0]["id"]))
		battle.enemies.spawn(mob, battle.motor.position)
		# 階段門檻會擋下一擊打死，先拿掉。
		battle.enemies.hp_floors.clear()
		assert_true(battle.enemies.damage(boss.index_in(battle.enemies), 1.0e9), "災主這一下死亡")
		battle.hazards.add_circle(battle.motor.position, 3.0, STEP * 0.5, 50.0)
		var hp: float = battle.run.hp
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		assert_true(
			battle.victory.active or battle.run.cleared, "seconds %.0f：這一步偵測到災主死亡" % seconds
		)
		assert_almost_eq(battle.run.hp, hp, 0.001, "seconds %.0f：同一步的範圍與接觸不扣血" % seconds)
