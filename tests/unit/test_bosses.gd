extends GutTest
## 頭目與災主：預警範圍的幾何與結算、每一招的效果、頭目推開小怪。
## 頭目直接放在玩家旁邊，玩家不攻擊（只有需要時才打）。讀現行資料：現行頭目沒有的招（打在玩家位置的
## 重擊、環狀彈幕）寫在測試裡，借現行頭目的身體放。

const MAP_ID: String = "map_ashen_marches"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)

var _map_data: Dictionary


func before_all() -> void:
	_map_data = GameData.get_map(MAP_ID)


func _open_battle(obstacles: Array = []) -> Battle:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": obstacles,
			}
		)
	)
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, _map_data, GameData.balance)
	battle.director.events.next_siege_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	return battle


## 在 at 放一隻頭目並交給控制器（不經過登場計時）。
func _place_boss(battle: Battle, monster_id: String, at: Vector2) -> BossController:
	var enemies: EnemyManager = battle.enemies
	var index: int = enemies.spawn(enemies.type_index_of(monster_id), at)
	var boss: BossController = BossController.new(
		enemies, index, GameData.get_monster(monster_id), monster_id.begins_with("boss_")
	)
	battle.director.bosses.append(boss)
	return boss


## 在 at 放一隻頭目，招式表換成 raw（MonsterAbilities 的寫法，在這裡展開）接著 live（現行資料裡
## 已展開的招式），沒有第二階段。
func _place_boss_with(
	battle: Battle, monster_id: String, at: Vector2, raw: Array, live: Array = []
) -> BossController:
	var data: Dictionary = GameData.get_monster(monster_id).duplicate(true)
	var skills: Array = []
	if not raw.is_empty():
		var abilities: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
		var resolved: Dictionary = abilities.resolve(
			{"id": monster_id, "rank": data["rank"], "skills": raw}, {}
		)
		assert_eq(abilities.problems, PackedStringArray(), "測試招式沒有問題")
		skills.append_array(resolved["skills"])
	skills.append_array(live)
	data["skills"] = skills
	data["phases"] = []
	data.erase(MonsterAbilities.SEQUENCES)
	var enemies: EnemyManager = battle.enemies
	var index: int = enemies.spawn(enemies.type_index_of(monster_id), at)
	var boss: BossController = BossController.new(
		enemies, index, data, monster_id.begins_with("boss_")
	)
	battle.director.bosses.append(boss)
	return boss


## 現行資料裡這隻怪的第一個 skill_id 招（已展開）。
func _live_skill(monster_id: String, skill_id: String) -> Dictionary:
	for skill: Variant in GameData.get_monster(monster_id)["skills"]:
		if str((skill as Dictionary)["id"]) == skill_id:
			return (skill as Dictionary).duplicate(true)
	return {}


## 跑到這個頭目出完第 attack_count 招（或 seconds 秒）。
func _until_attacks(
	battle: Battle, boss: BossController, attack_count: int, seconds: float
) -> void:
	for k: int in roundi(seconds / DELTA):
		if boss.attacks_done >= attack_count:
			return
		battle.step(DELTA, ViewFrame.from_rect(VIEW))


func test_hazard_shapes() -> void:
	var field: HazardField = HazardField.new()
	var circle: HazardField.Hazard = field.add_circle(Vector2.ZERO, 3.0, 1.0, 10.0)
	assert_true(circle.touches(Vector2(3.3, 0.0), 0.45), "圓：身體擦到邊緣也算")
	assert_false(circle.touches(Vector2(3.6, 0.0), 0.45), "圓：外面")
	var cone: HazardField.Hazard = field.add_cone(
		Vector2.ZERO, Vector2.RIGHT, 5.0, deg_to_rad(90.0), 1.0, 10.0
	)
	assert_true(cone.touches(Vector2(3.0, 2.5), 0.45), "扇形：45° 內")
	assert_false(cone.touches(Vector2(2.0, 4.0), 0.45), "扇形：角度外")
	assert_false(cone.touches(Vector2(-2.0, 0.0), 0.45), "扇形：背後")
	assert_false(cone.touches(Vector2(6.0, 0.0), 0.45), "扇形：半徑外")
	var line: HazardField.Hazard = field.add_line(Vector2.ZERO, Vector2.UP, 10.0, 2.0, 1.0, 10.0)
	assert_true(line.touches(Vector2(1.2, -9.0), 0.45), "長條：寬度內")
	assert_false(line.touches(Vector2(1.6, -5.0), 0.45), "長條：寬度外")
	assert_false(line.touches(Vector2(0.0, -11.0), 0.45), "長條：太遠")
	assert_false(line.touches(Vector2(0.0, 1.0), 0.45), "長條：起點後方")


func test_hazard_resolves_once_after_windup() -> void:
	var field: HazardField = HazardField.new()
	field.add_circle(Vector2.ZERO, 2.0, 0.5, 12.0)
	field.add_circle(Vector2(10.0, 0.0), 2.0, 0.5, 12.0)
	var hits: PackedFloat32Array = []
	for k: int in 60:
		field.step(DELTA, Vector2.ZERO, 0.45)
		hits.append_array(field.step_hits)
		if k == 20:
			assert_almost_eq(field.hazards[0].progress(), 21.0 * DELTA / 0.5, 1e-4, "預警進度")
	assert_eq(hits, PackedFloat32Array([12.0]), "只有腳下那一個打中、只打一次")
	assert_eq(field.hazards.size(), 0, "結算後閃一下就移除")


func test_ravager_charges_along_the_telegraph() -> void:
	var battle: Battle = _open_battle()
	var boss: BossController = _place_boss(battle, "mini_pyre_ravager", Vector2(10.0, 0.0))
	var start_hp: float = battle.run.hp
	var line_seen: bool = false
	var start: Vector2 = Vector2.ZERO
	for k: int in roundi(4.0 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		for hazard: HazardField.Hazard in battle.hazards.hazards:
			if hazard.shape == HazardField.SHAPE_LINE and not line_seen:
				line_seen = true
				start = battle.enemies.positions[boss.index_in(battle.enemies)]
		if boss.attacks_done >= 1:
			break
	assert_true(line_seen, "衝撞前地上有長條預警")
	assert_lt(battle.run.hp, start_hp, "站在長條上被撞到")
	# 衝刺：之後 0.5 秒沿長條衝出去。
	for k: int in roundi(0.6 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	var end: Vector2 = battle.enemies.positions[boss.index_in(battle.enemies)]
	gut.p("焚村戰鬼從 %s 衝到 %s" % [start, end])
	# 衝到玩家身上就被身體擋住（怪物不能走進玩家），所以停在玩家旁邊。
	assert_gt(start.distance_to(end), 5.0, "沿長條衝了一大段")
	assert_lt(end.length(), 2.0, "衝到玩家身邊")


func test_dodging_the_slam() -> void:
	var battle: Battle = _open_battle()
	var slam: Dictionary = {
		"id": "slam",
		"range": [0.0, 10.0],
		"target": "player",
		"windup": 1.1,
		"radius": 3.2,
		"damage": 60.0,
		"count": 2.0,
		"spacing": 0.6,
		"cooldown": 4.0,
	}
	var boss: BossController = _place_boss_with(
		battle, "mini_ash_colossus", Vector2(6.0, 0.0), [slam]
	)
	var start_hp: float = battle.run.hp
	# 在玩家位置的兩個圓：預警一出現就走開。
	var moved: bool = false
	var view_half: Vector2 = ViewFrame.half_from(GameData.get_balance_section("camera"))
	for k: int in roundi(6.0 / DELTA):
		if not battle.hazards.hazards.is_empty() and not moved:
			moved = true
		battle.move_player(Vector2.LEFT if moved else Vector2.ZERO, DELTA)
		battle.step(DELTA, ViewFrame.around(battle.motor.position, view_half))
		if boss.attacks_done >= 1:
			break
	var contact: float = battle.enemies.total_contact_damage
	gut.p("躲開重擊：HP %.0f → %.0f（接觸 %.0f）" % [start_hp, battle.run.hp, contact])
	assert_true(moved, "有預警")
	assert_eq(battle.hazards.total_hits, 0, "走開就不會被範圍打到")


func test_esk_summons_hounds() -> void:
	var battle: Battle = _open_battle()
	var skill: Dictionary = _live_skill("boss_esk", "summon")
	assert_eq(str(skill.get("monster", "")), "mob_cinder_hound", "厄斯克召喚焦骨獵犬")
	var boss: BossController = _place_boss_with(battle, "boss_esk", Vector2(8.0, 0.0), [], [skill])
	var hound: int = battle.enemies.type_index_of("mob_cinder_hound")
	_until_attacks(battle, boss, 1, 5.0)
	var summoned: int = 0
	for index: int in battle.enemies.count:
		if battle.enemies.types[index] == hound:
			summoned += 1
	assert_eq(summoned, int(skill["count"]), "召喚 %d 隻焦骨獵犬" % int(skill["count"]))


func test_barrage_and_volley() -> void:
	var battle: Battle = _open_battle()
	var barrage: Dictionary = {
		"id": "barrage",
		"range": [0.0, 14.0],
		"windup": 0.8,
		"count": 16.0,
		"damage": 20.0,
		"projectile_speed": 7.0,
		"projectile_radius": 0.35,
		"cooldown": 6.0,
	}
	var volley: Dictionary = _live_skill("mini_ember_priest", "volley")
	var boss: BossController = _place_boss_with(
		battle, "mini_ember_priest", Vector2(8.0, 0.0), [barrage], [volley]
	)
	var skills: Array = [barrage, volley]
	var ring: int = int((skills[0] as Dictionary)["count"])
	var fan: int = int((skills[1] as Dictionary)["count"])
	_until_attacks(battle, boss, 1, 5.0)
	assert_eq(battle.hostile.total_fired, ring, "第一招：四周 %d 發" % ring)
	# 齊射有最小距離：每步把玩家放回齊射的距離內，直到第二招放出。
	var keep: float = float((skills[1] as Dictionary)["min_range"]) + 3.0
	for k: int in roundi(5.0 / DELTA):
		if boss.attacks_done >= 2:
			break
		var at: Vector2 = battle.enemies.positions[boss.index_in(battle.enemies)]
		battle.motor.position = at + Vector2(-keep, 0.0)
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(battle.hostile.total_fired, ring + fan, "第二招：朝玩家 %d 發" % fan)
	_until_attacks(battle, boss, 3, 2.0)
	assert_gt(battle.hostile.total_hits, 0, "朝玩家的扇形打得到")


func test_colossus_pounces_onto_the_player() -> void:
	var battle: Battle = _open_battle()
	var pounce: Dictionary = _live_skill("mini_ash_colossus", "pounce")
	var boss: BossController = _place_boss_with(
		battle, "mini_ash_colossus", Vector2(12.0, 0.0), [], [pounce]
	)
	_until_attacks(battle, boss, 1, 5.0)
	var at: Vector2 = battle.enemies.positions[boss.index_in(battle.enemies)]
	gut.p("撲擊後的位置 %s" % at)
	assert_lt(at.length(), 3.5, "落在玩家身邊")
	assert_gt(battle.hazards.total_hits, 0, "落地時打中玩家")


func test_boss_pushes_small_monsters_out() -> void:
	var battle: Battle = _open_battle()
	_place_boss(battle, "mini_ash_colossus", Vector2(15.0, 0.0))
	var enemies: EnemyManager = battle.enemies
	var draugr: int = enemies.type_index_of("mob_draugr")
	for k: int in 6:
		enemies.spawn(draugr, Vector2(15.0, 0.0) + Vector2.RIGHT.rotated(k) * 0.3)
	for k: int in 3:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	var boss_at: Vector2 = enemies.positions[0]
	for index: int in range(1, enemies.count):
		var reach: float = (enemies.radii[0] + enemies.radii[index]) * 0.75
		assert_gte(enemies.positions[index].distance_to(boss_at), reach - 0.05, "小怪被推到頭目的核心外")


## 衝撞與撲擊不會把玩家撞進牆：玩家縮在牆角、一直往牆裡走並衝刺，頭目從正面衝撞或撲上來。
## 只有 PlayerMotor 會移動玩家（每一段都經過 ArenaMap.resolve_circle）；怪是被推離玩家，不會推玩家。
func test_charges_never_push_the_player_into_walls() -> void:
	var walls: Array = [
		{"shape": "box", "center": [-1.75, 0.0], "size": [2.5, 30.0]},
		{"shape": "box", "center": [0.0, -1.75], "size": [30.0, 2.5]},
	]
	for monster_id: String in ["mini_pyre_ravager", "mini_ash_colossus"]:
		var battle: Battle = _open_battle(walls)
		battle.test_invincible = true
		var map: ArenaMap = battle.map
		var boss: BossController = _place_boss(battle, monster_id, Vector2(9.0, 0.6))
		var into_corner: Vector2 = Vector2(-1.0, -1.0).normalized()
		var worst_player: float = 0.0
		var worst_boss: float = 0.0
		var closest: float = INF
		for k: int in roundi(10.0 / DELTA):
			battle.move_player(into_corner, DELTA, k % 30 == 0)
			battle.step(DELTA, ViewFrame.from_rect(VIEW))
			var player: Vector2 = battle.motor.position
			worst_player = maxf(
				worst_player, map.resolve_circle(player, battle.motor.radius).distance_to(player)
			)
			var index: int = boss.index_in(battle.enemies)
			var body: Vector2 = battle.enemies.positions[index]
			var wall_radius: float = minf(
				battle.enemies.radii[index], battle.enemies.boss_wall_radius
			)
			worst_boss = maxf(worst_boss, map.resolve_circle(body, wall_radius).distance_to(body))
			closest = minf(closest, body.distance_to(player))
		gut.p("%s：出了 %d 招，最近 %.2f 公尺" % [monster_id, boss.attacks_done, closest])
		assert_gt(boss.attacks_done, 1, "%s 出了好幾招" % monster_id)
		assert_lt(closest, 3.0, "%s 衝到玩家身邊" % monster_id)
		assert_almost_eq(worst_player, 0.0, 0.001, "%s：玩家從來沒有在牆裡" % monster_id)
		assert_almost_eq(worst_boss, 0.0, 0.001, "%s：頭目的碰撞圓沒有在牆裡" % monster_id)


func test_every_boss_attack_runs() -> void:
	for entry: Variant in _map_data["bosses"]:
		var monster_id: String = str((entry as Dictionary)["id"])
		var battle: Battle = _open_battle()
		# 只看招式有沒有放出來；玩家不受傷（傷害夠高時玩家會先倒下，戰鬥就停了）。
		battle.player_damage_enabled = false
		var boss: BossController = _place_boss(battle, monster_id, Vector2(8.0, 0.0))
		var attacks: int = (GameData.get_monster(monster_id)["skills"] as Array).size()
		_until_attacks(battle, boss, attacks, 20.0)
		assert_eq(boss.attacks_done, attacks, "%s 每一招都放得出來" % monster_id)
