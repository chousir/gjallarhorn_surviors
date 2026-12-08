extends "res://autotest/boss_fight.gd"
## deeps_boss：尼達維勒深淵的怪物（SX-24）與 4 隻頭目、災主德瓦林執念。
## 1. 一般怪：6 種各放一隻在玩家周圍（熔岩噴吐蟲放遠一點，一開始在地下），打死一隻火藥桶傀儡讓它
##    留下火；0.8 秒後截圖 00_mobs：近處的 5 種、地上的火、土堆（地下的噴吐蟲）。
##    檢查：噴吐蟲在地下、打不到；熔渣甲蟲與廢鐵盾衛受到的傷害打折。
## 2. 頭目與災主：照 boss_fight（每一招都放過、兩個階段各截一張，最後打死災主看結算）。
## 參數同 boss_fight（--from=<n>）。

const DEEPS_ID: String = "map_nidavellir_deeps"
const NEAR_DISTANCE: float = 4.5
const FAR_DISTANCE: float = 11.0
const FAR_MOBS: PackedStringArray = ["mob_magma_spitter"]
const MOB_SHOT_WAIT: float = 0.8
const ANGLE_STEPS: int = 24


func _map_id() -> String:
	return DEEPS_ID


func _before_bosses() -> void:
	var enemies: EnemyManager = _battle.enemies
	var player: Vector2 = _battle.motor.position
	_arena.camera.snap_to(player)
	var placed: Dictionary[String, int] = {}
	var angle: float = 0.0
	for monster_id: Variant in GameData.get_map(DEEPS_ID)["monsters"]:
		var id: String = str(monster_id)
		var distance: float = FAR_DISTANCE if FAR_MOBS.has(id) else NEAR_DISTANCE
		var type_index: int = enemies.type_index_of(id)
		var spot: Vector2 = _free_spot(player, distance, angle, enemies.type_radius[type_index])
		angle += TAU / 6.0
		var index: int = enemies.spawn(type_index, spot)
		if check(index != EnemyManager.NONE, "%s 放好了" % id):
			placed[id] = enemies.uids[index]
	# 近處的怪定住（只看外觀）；遠處的照常走過來。
	for id: String in placed:
		if not FAR_MOBS.has(id):
			enemies.type_speed[enemies.type_index_of(id)] = 0.0
	await wait_frames(3)
	for armored_id: String in ["mob_slag_beetle", "mob_scrap_guard"]:
		var armored: int = enemies.index_of_uid(placed.get(armored_id, 0))
		var before: float = enemies.hp[armored]
		_battle.hits.strike(enemies, armored, 20.0, "sw_basic")
		check(absf((before - enemies.hp[armored]) - 10.0) < 0.01, "%s：20 點只扣 10" % armored_id)
	var keg: int = enemies.index_of_uid(placed.get("mob_keg_puppet", 0))
	_battle.hits.strike(enemies, keg, 1.0e6, "sw_basic")
	_battle._resolve_hits()
	check_equal(_battle.death_fire.total_dropped, 1, "火藥桶傀儡死後留下火")
	await wait_seconds(MOB_SHOT_WAIT)
	var abilities: EnemyAbilities = enemies.abilities
	var spitter: int = enemies.index_of_uid(placed.get("mob_magma_spitter", 0))
	check(spitter >= 0 and abilities.hidden[spitter] == 1, "熔岩噴吐蟲在地下")
	if spitter >= 0:
		check(not enemies.query_circle(enemies.positions[spitter], 0.5).has(spitter), "熔岩噴吐蟲打不到")
	Engine.time_scale = 0.0
	await screenshot("00_mobs")
	Engine.time_scale = 1.0
	enemies.clear()
	_battle.hazards.clear()


## 離 center distance 遠、沒有岩壁、看得到玩家的位置（從 angle 開始轉著找）。
func _free_spot(center: Vector2, distance: float, angle: float, radius: float) -> Vector2:
	for k: int in ANGLE_STEPS:
		var spot: Vector2 = center + Vector2.RIGHT.rotated(angle + TAU * k / ANGLE_STEPS) * distance
		if (
			not _battle.map.overlaps_circle(spot, radius)
			and _battle.map.line_of_sight(center, spot)
		):
			return spot
	return center + Vector2.RIGHT.rotated(angle) * distance
