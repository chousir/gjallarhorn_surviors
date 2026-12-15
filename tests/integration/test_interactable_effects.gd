extends "res://tests/fixtures/baseline_test.gd"
## 戰術機關的引爆效果（M-46、SX-46）：讀現行的地圖檔（灰燼的硫磺裂口、火藥桶；礦坑的爆破火藥桶、
## 岩漿噴發口），固定種子，自己放物件。
## 對怪：最大 HP 比例（頭目用自己的比例）、火屬性相剋、5 層燃燒、擊退、堅甲與無視堅甲、持續區的易傷與燃燒；
## 頭目的階段門檻照樣擋。對玩家：最大 HP 比例、燃燒 2 秒、緩速、無敵跳過、護盾吸收。
## 連鎖 0.25 秒、暫停時清掉持續區與預告、傷害統計、bot 避開與引怪。

const ASHEN: String = "map_ashen_marches"
const DEEPS: String = "map_nidavellir_deeps"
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
	MapInteractables.attach(_battle, map_data)
	_props = _battle.interactables
	_props.clear()


func _put(id: String, offset: Vector2) -> int:
	_props._add(_battle.motor.position + offset, _props.type_ids.find(id))
	return _props.count() - 1


func _entry(id: String, key: String) -> Dictionary:
	return _props.type_specs[_props.type_ids.find(id)][key]


func _step(seconds: float = DELTA) -> void:
	var view: ViewFrame = ViewFrame.around(
		_battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)
	for k: int in maxi(1, roundi(seconds / DELTA)):
		_battle.step(DELTA, view)


## 打兩下再走一步：引爆。
func _blow(k: int) -> void:
	_props.strike(k, "a")
	_props.strike(k, "b")
	_step()


func _spawn(id: String, offset: Vector2) -> int:
	var index: int = _battle.enemies.spawn(
		_battle.enemies.type_ids.find(id), _battle.motor.position + offset
	)
	assert_gte(index, 0, "生得出 %s" % id)
	_battle.enemies.statuses.anchor(index)
	return index


## 怪的最大 HP × 比例 × 火屬性相剋（× 堅甲）。
func _expected(index: int, ratio: float, armor: bool) -> float:
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.types[index]
	var amount: float = MapHazards.mob_damage(enemies, index, ratio)
	amount *= _battle.hits.type_multipliers[
		ElementIds.index_of("fire") * _battle.hits.type_count + type
	]
	return amount * (enemies.type_damage_taken[type] if armor else 1.0)


# --- 對怪 ---


func test_burst_hits_mobs() -> void:
	_make(ASHEN)
	for id: String in ["ia_sulfur_vent", "ia_powder_keg"]:
		var at: Vector2 = Vector2(20.0, 0.0)
		var prop: int = _put(id, at)
		var near: int = _spawn("mob_draugr", at + Vector2(2.0, 0.0))
		var far: int = _spawn("mob_draugr", at + Vector2(7.0, 0.0))
		var enemies: EnemyManager = _battle.enemies
		enemies.hp[near] = enemies.type_max_hp[enemies.types[near]] * 10.0
		var before: float = enemies.hp[near]
		var far_before: float = enemies.hp[far]
		var expected: float = _expected(near, 0.15, true)
		_blow(prop)
		assert_almost_eq(before - enemies.hp[near], expected, 0.5, "%s：15%% 最大 HP 火傷" % id)
		assert_eq(enemies.hp[far], far_before, "%s：半徑外的沒事" % id)
		var slot: int = near * EnemyStatuses.DOT_KINDS + EnemyStatuses.DOT_IDS.find("burn")
		assert_eq(enemies.statuses.dot_stacks[slot], 5, "%s：5 層燃燒" % id)
		assert_gt(_battle.run.damage_by_source.get(id, 0.0), 0.0, "%s：算進傷害統計" % id)
		for index: int in enemies.count:
			enemies.despawn(index)
		_step()


func test_burst_knocks_back() -> void:
	_make(ASHEN)
	var at: Vector2 = Vector2(20.0, 0.0)
	var prop: int = _put("ia_sulfur_vent", at)
	var index: int = _battle.enemies.spawn(
		_battle.enemies.type_ids.find("mob_draugr"), _battle.motor.position + at + Vector2(1.0, 0.0)
	)
	_battle.enemies.hp[index] = 1.0e6
	_props.strike(prop, "a")
	_props.strike(prop, "b")
	var start: Vector2 = _battle.enemies.positions[index]
	_step(0.3)
	assert_gt(_battle.enemies.positions[index].x - start.x, 2.5, "往外推開（3.5 公尺，同時往回走）")


func test_boss_ratio_and_floor() -> void:
	_make(ASHEN)
	var boss_id: String = ""
	for id: String in _battle.enemies.type_ids:
		if (
			_battle.enemies.type_rank[_battle.enemies.type_ids.find(id)]
			>= EnemyManager.RANK_MINIBOSS
		):
			boss_id = id
			break
	var at: Vector2 = Vector2(20.0, 0.0)
	var boss: int = _spawn(boss_id, at + Vector2(1.0, 0.0))
	var before: float = _battle.enemies.hp[boss]
	var expected: float = _expected(boss, 0.03, true)
	_blow(_put("ia_powder_keg", at))
	assert_almost_eq(before - _battle.enemies.hp[boss], expected, 1.0, "%s 只吃 3%%" % boss_id)
	# 階段門檻：HP 下限擋得住。
	var floor_hp: float = _battle.enemies.hp[boss] - 1.0
	_battle.enemies.hp_floors[_battle.enemies.uids[boss]] = floor_hp
	_blow(_put("ia_powder_keg", at))
	assert_almost_eq(_battle.enemies.hp[boss], floor_hp, 0.01, "不會打穿頭目的階段門檻")


func test_blast_ignores_armor() -> void:
	_make(DEEPS)
	var armored: String = ""
	for type: int in _battle.enemies.type_ids.size():
		if (
			_battle.enemies.type_damage_taken[type] < 1.0
			and _battle.enemies.type_rank[type] < EnemyManager.RANK_MINIBOSS
		):
			armored = _battle.enemies.type_ids[type]
			break
	assert_ne(armored, "", "礦坑有堅甲的怪")
	var at: Vector2 = Vector2(0.0, 0.0)
	var index: int = _spawn(armored, at + Vector2(2.0, 0.0))
	_battle.enemies.hp[index] = 1.0e6
	var before: float = _battle.enemies.hp[index]
	_blow(_put("ia_blast_kegs", at))
	assert_almost_eq(
		before - _battle.enemies.hp[index], _expected(index, 0.18, false), 1.0, "無視堅甲、18%"
	)


func test_magma_zone() -> void:
	_make(DEEPS)
	_battle.player_damage_enabled = false
	var prop: int = _put("ia_magma_vent", Vector2.ZERO)
	var index: int = _spawn("mob_dvergr_miner", Vector2(2.0, 0.0))
	_battle.enemies.hp[index] = 1.0e6
	_blow(prop)
	_step(1.0)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	assert_almost_eq(statuses.vulnerable_amount[index], 0.3, 0.001, "易傷 30%")
	var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.DOT_IDS.find("burn")
	assert_gte(statuses.dot_stacks[slot], 2, "持續疊燃燒")
	assert_lt(_battle.enemies.hp[index], 1.0e6, "灼燒扣血")
	assert_eq(_props.effects.zone_centers.size(), 1, "持續區還在")
	_step(3.2)
	assert_eq(_props.effects.zone_centers.size(), 0, "4 秒後消失")
	assert_eq(_props.states[prop], MapInteractables.STATE_CHARGING, "進入充能")


# --- 對玩家 ---


func test_player_burst() -> void:
	for case: Array in [[ASHEN, "ia_sulfur_vent", 0.08], [DEEPS, "ia_blast_kegs", 0.1]]:
		_make(str(case[0]))
		var run: RunState = _battle.run
		var before: float = run.hp
		_blow(_put(str(case[1]), Vector2(1.0, 0.0)))
		assert_almost_eq(
			before - run.hp, run.max_hp * float(case[2]), 0.5, "%s 扣玩家最大 HP 的比例" % case[1]
		)
		assert_eq(_battle.player_statuses.active.has("burn"), case[0] == ASHEN, "灰燼的給燃燒，礦坑的爆破火藥桶不給")
	_make(ASHEN)
	var outside: float = _battle.run.hp
	_blow(_put("ia_sulfur_vent", Vector2(6.0, 0.0)))
	assert_eq(_battle.run.hp, outside, "半徑外不扣")


func test_player_burn_lasts_two_seconds() -> void:
	_make(ASHEN)
	_blow(_put("ia_powder_keg", Vector2(1.0, 0.0)))
	assert_between(_battle.player_statuses.remaining("burn"), 1.9, 2.0, "燃燒 2 秒")
	_step(2.2)
	assert_false(_battle.player_statuses.active.has("burn"), "2 秒後結束")


func test_player_invulnerable_and_shield() -> void:
	_make(ASHEN)
	var run: RunState = _battle.run
	_battle.motor.invulnerable_left = 0.5
	_blow(_put("ia_powder_keg", Vector2(1.0, 0.0)))
	assert_eq(run.hp, run.max_hp, "閃避的無敵時間不扣")
	assert_false(_battle.player_statuses.active.has("burn"), "也不給燃燒")
	_battle.motor.invulnerable_left = 0.0
	run.shield = run.max_hp
	_blow(_put("ia_powder_keg", Vector2(1.0, 0.0)))
	assert_eq(run.hp, run.max_hp, "護盾吸收")
	assert_almost_eq(run.shield, run.max_hp * 0.92, 0.5, "護盾扣 8% 最大 HP")


func test_player_in_magma_zone() -> void:
	_make(DEEPS)
	var run: RunState = _battle.run
	_blow(_put("ia_magma_vent", Vector2(1.0, 0.0)))
	_step(DELTA * 2.0)
	assert_almost_eq(_battle.player_statuses.speed_multiplier(), 0.8, 0.001, "緩速 ×0.8")
	_step(1.0)
	assert_between(run.max_hp - run.hp, run.max_hp * 0.02, run.max_hp * 0.04, "每 0.5 秒 1%")
	_battle.motor.position += Vector2(8.0, 0.0)
	_step(1.1)
	assert_eq(_battle.player_statuses.speed_multiplier(), 1.0, "離開後恢復")


# --- 連鎖、暫停 ---


func test_chain() -> void:
	_make(ASHEN)
	var first: int = _put("ia_powder_keg", Vector2(20.0, 0.0))
	var second: int = _put("ia_powder_keg", Vector2(22.0, 0.0))
	var third: int = _put("ia_powder_keg", Vector2(25.0, 0.0))
	var far: int = _put("ia_powder_keg", Vector2(32.0, 0.0))
	var other: int = _put("ia_sulfur_vent", Vector2(20.0, 2.0))
	_blow(first)
	assert_eq(_props.states[second], MapInteractables.STATE_ARMED, "半徑內的同類進入預備")
	assert_eq(_props.states[third], MapInteractables.STATE_IDLE, "第三個不在第一個的半徑內")
	assert_eq(_props.states[other], MapInteractables.STATE_IDLE, "不同類的不連鎖")
	_step(0.2)
	assert_eq(_props.states[second], MapInteractables.STATE_ARMED, "0.25 秒後才炸")
	_step(0.1)
	assert_eq(_props.states[second], MapInteractables.STATE_GONE)
	assert_eq(_props.states[third], MapInteractables.STATE_ARMED, "接著點著第三個")
	_step(0.3)
	assert_eq(_props.states[third], MapInteractables.STATE_GONE)
	assert_eq(_props.states[far], MapInteractables.STATE_IDLE, "太遠的不連鎖")
	assert_eq(_props.total_triggered, 3)


func test_pause_clears_effects() -> void:
	_make(DEEPS)
	var armed: int = _put("ia_blast_kegs", Vector2(1.0, 0.0))
	_blow(_put("ia_magma_vent", Vector2(1.0, 0.0)))
	_props.strike(armed, "x")
	_props.set_paused(true)
	var hp: float = _battle.run.hp
	_step(1.0)
	assert_gte(_battle.run.hp, hp, "暫停時沒有傷害")
	assert_eq(_props.effects.zone_centers.size(), 0, "持續區清掉")
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		assert_false(RunBot.harmful(hazard), "預告與持續區的圖形也拿掉")


# --- bot ---


func test_bot_avoids() -> void:
	for case: Array in [[ASHEN, "ia_powder_keg"], [DEEPS, "ia_magma_vent"]]:
		_make(str(case[0]))
		var prop: int = _put(str(case[1]), Vector2(0.5, 0.0))
		var bot: RunBot = RunBot.new()
		_props.strike(prop, "a")
		assert_true(bot.hazard_at(_battle, _battle.motor.position, _battle.motor.radius), "預備中的算危險")
		var direction: Vector2 = bot.decide(_battle, DELTA)
		assert_lt(direction.x, 0.0, "%s：往外走" % case[1])
	_step(0.6)
	var bot: RunBot = RunBot.new()
	assert_true(bot.hazard_at(_battle, _props.positions[_props.count() - 1], 0.4), "持續區也算危險")


func test_bot_lures() -> void:
	for class_id: String in ["swordsman", "mage"]:
		_make(ASHEN, class_id)
		var keg: int = _put("ia_powder_keg", Vector2(4.0, 0.0))
		var position: Vector2 = _battle.motor.position
		assert_eq(BotProps.lure_point(_battle, position), Vector2.INF, "沒有怪不去")
		for k: int in BotProps.LURE_COUNT:
			_spawn("mob_draugr", Vector2(6.0, -1.5 + 0.6 * k))
		_step()
		var point: Vector2 = BotProps.lure_point(_battle, position)
		assert_ne(point, Vector2.INF, "怪夠多就去")
		assert_lt(point.x, _props.positions[keg].x, "站在機關背對怪群的一側")
		if class_id == "mage":
			assert_gt(
				point.distance_to(_props.positions[keg]),
				float(_props.spec(keg)["radius"]),
				"遠程站在爆炸半徑外"
			)
