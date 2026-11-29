extends AutoTestScenario
## deeps_hazards：廢棄礦坑的地圖危險（SX-22）——靈異礦車與落石。
## 不生怪（只放一隻墮落侏儒礦工（沒有特性的一般怪）在軌道上），玩家站在北邊東西向的軌道上，用固定的擺放讓畫面可重現：
## 1. 礦車：第 0 台放在玩家西邊 8 格、往東開（前方有預警光帶），其他幾台移到南邊遠處；
##    落石：立刻在玩家腳下落一次（紅色預警圈 1.5 秒）。0.9 秒時截圖 01_warning：預警圈、發光的礦車與
##    前方的光帶、軌道（含岔路）都在畫面上。
## 2. 等到礦車撞到玩家：落石先砸中（1.5 秒）、礦車撞上（從 8 格外開過來，2 秒多），各扣最大 HP 的 20%（試煉無敵：
##    傷害照常顯示、HP 補滿）；礦車經過礦工時不扣牠的血（地圖危險不傷怪，mob_hit_ratio 0）。
##    截圖 02_hit：玩家頭上的受傷數字。
## 3. 受傷統計記在「地形・落石」「地形・靈異礦車」名下。
## 機制的細節（岔路、冷卻、頭目免疫、百分比不吃護甲）在 tests/unit/test_map_hazards.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_nidavellir_deeps"
const SEED: int = 20261126
## 北邊東西向的軌道（格子第 17 列）：玩家站第 30 欄，礦車從第 22 欄往東開，礦工在第 26 欄（中間沒有岔路）。
const PLAYER_CELL: Vector2i = Vector2i(30, 17)
const CART_CELL: Vector2i = Vector2i(22, 17)
const MOB_CELL: Vector2i = Vector2i(26, 17)
## 其他礦車移到南邊東西向的軌道（格子第 54 列）。
const FAR_CELLS: Array[Vector2i] = [Vector2i(60, 54), Vector2i(45, 54), Vector2i(30, 54)]
const WARNING_AT: float = 0.9
const HIT_WAIT: float = 4.0
const EPSILON: float = 0.01

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入廢棄礦坑"):
		return
	_battle = _arena.battle
	var hazards: MapHazards = _battle.map_hazards
	if not check(hazards != null and hazards.carts != null and hazards.rockfall != null, "有礦車與落石"):
		return
	check(_arena.cart_view != null, "有礦車的顯示")
	check_equal(_arena.cart_view.bodies.size(), hazards.carts.count(), "每台礦車都有車身")
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.combat_enabled = false
	_battle.test_invincible = true
	_battle.enemies.clear()
	var director: SpawnDirector = _battle.director
	director._backlog = -1.0e9
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	director.events.next_siege_at = INF
	await _stage(hazards)
	await _check_hits(hazards)


func _stage(hazards: MapHazards) -> void:
	var carts: GhostCarts = hazards.carts
	var network: RailNetwork = carts.network
	var player: Vector2 = network.point_of(PLAYER_CELL)
	_battle.motor.position = player
	_arena.camera.snap_to(player)
	carts.place(0, CART_CELL, Vector2i.RIGHT)
	for k: int in range(1, carts.count()):
		carts.place(k, FAR_CELLS[(k - 1) % FAR_CELLS.size()], Vector2i.LEFT)
	var enemies: EnemyManager = _battle.enemies
	var miner: int = enemies.type_index_of("mob_dvergr_miner")
	enemies.type_speed[miner] = 0.0
	enemies.spawn(miner, network.point_of(MOB_CELL))
	var rockfall: Rockfall = hazards.rockfall
	var rocks: int = rockfall.drop(_battle.hazards, _battle.map, player)
	rockfall.next_in = INF
	check(rocks >= 1, "落石：%d 顆（一顆對準玩家）" % rocks)
	await wait_seconds(WARNING_AT)
	var circles: int = 0
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.percent > 0.0 and not hazard.resolved:
			circles += 1
	check(circles >= 1, "預警中的落石圈 %d 個" % circles)
	check(carts.positions[0].x < player.x and carts.headings[0] == Vector2i.RIGHT, "礦車在玩家西邊、往東開")
	print(
		(
			"[deeps_hazards] 礦車 %d 台、軌道 %d 格（岔路 %d）、預警圈 %d 個"
			% [carts.count(), network.size(), network.junction_count(), circles]
		)
	)
	await screenshot("01_warning")


func _check_hits(hazards: MapHazards) -> void:
	var enemies: EnemyManager = _battle.enemies
	var log: DamageTakenLog = _battle.damage_taken
	var cart_source: int = log.source_id(MapHazards.SOURCE_MONSTER, MapHazards.ABILITY_CART)
	var rock_source: int = log.source_id(MapHazards.SOURCE_MONSTER, MapHazards.ABILITY_ROCKFALL)
	var waited: float = 0.0
	while waited < HIT_WAIT and log.hit_counts[cart_source] == 0:
		await wait_frames(1)
		waited += get_process_delta_time()
	var max_hp: float = _battle.run.max_hp
	print(
		(
			"[deeps_hazards] %.2f 秒：落石 %d 下（單次 %.1f）、礦車 %d 下（單次 %.1f）、最大 HP %.1f、打中怪 %d 下"
			% [
				WARNING_AT + waited,
				log.hit_counts[rock_source],
				log.maxima[rock_source],
				log.hit_counts[cart_source],
				log.maxima[cart_source],
				max_hp,
				hazards.total_mob_hits
			]
		)
	)
	check(log.hit_counts[rock_source] >= 1, "落石砸中玩家")
	check(log.hit_counts[cart_source] >= 1, "礦車撞到玩家")
	check(absf(log.maxima[rock_source] - max_hp * 0.2) < EPSILON, "落石扣最大 HP 的 20%")
	check(absf(log.maxima[cart_source] - max_hp * 0.2) < EPSILON, "礦車扣最大 HP 的 20%")
	check_equal(hazards.total_mob_hits, 0, "礦車與落石不打怪")
	if enemies.count > 0:
		var type: int = enemies.types[0]
		var expected: float = enemies.type_max_hp[type] * enemies.hp_scales[0]
		print(
			(
				"[deeps_hazards] 礦工：HP %.2f、種類最大 HP %.2f、hp_scale %.3f"
				% [enemies.hp[0], enemies.type_max_hp[type], enemies.hp_scale]
			)
		)
		check(absf(enemies.hp[0] - expected) < EPSILON, "礦工的 HP 是滿的（%.1f）" % enemies.hp[0])
	var numbers: DamageNumberManager = _battle.damage_numbers
	var shown: bool = false
	for slot: int in numbers.kinds.size():
		if numbers.is_active(slot) and numbers.kinds[slot] == DamageNumberManager.KIND_PLAYER_HIT:
			shown = true
	check(shown, "玩家頭上有受傷數字")
	check(is_equal_approx(_battle.run.hp, max_hp), "試煉無敵：HP 補滿")
	await wait_frames(2)
	await screenshot("02_hit")
	var lines: PackedStringArray = []
	for row: Dictionary in log.rows(_battle.run.elapsed):
		lines.append(
			DamageStatsPanel.source_label(
				str(row[DamageTakenLog.KEY_MONSTER]), str(row[DamageTakenLog.KEY_ABILITY])
			)
		)
	print("[deeps_hazards] 受傷統計：%s" % ", ".join(lines))
	check(tr("MONSTER_MAP_HAZARD_NAME") != "MONSTER_MAP_HAZARD_NAME", "地圖危險有顯示名稱")
	check(tr("MOB_ABILITY_GHOST_CART_NAME") != "MOB_ABILITY_GHOST_CART_NAME", "礦車有顯示名稱")
	for ability: String in [MapHazards.ABILITY_CART, MapHazards.ABILITY_ROCKFALL]:
		var label: String = DamageStatsPanel.source_label(MapHazards.SOURCE_MONSTER, ability)
		check(lines.has(label), "受傷統計有 %s" % label)
