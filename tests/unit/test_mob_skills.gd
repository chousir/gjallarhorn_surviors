extends GutTest
## 怪物技能模組化：一般怪加上技能就會用（衝撞、重擊），預警招式同時放的上限。
## 技能資料寫錯時載入失敗的測試在 test_data_loader.gd。

const MAP_ID: String = "map_ashen_marches"
const DELTA: float = 1.0 / 60.0
const PLAYER_RADIUS: float = 0.45
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)


func _open_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)


## 灰燼原野的怪物清單，monster_id 那一種另外加上 skills。
func _roster(monster_id: String, skills: Array) -> Array[Dictionary]:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var ids: Dictionary = {}
	for monster: Dictionary in GameData.monsters:
		ids[str(monster["id"])] = true
	var result: Array[Dictionary] = []
	for monster: Dictionary in GameData.map_monsters(MAP_ID):
		var patched: bool = str(monster["id"]) == monster_id
		result.append(library.add_skills(monster, skills, ids) if patched else monster)
	assert_eq(library.problems, PackedStringArray(), "技能都找得到")
	return result


func _manager(monsters: Array[Dictionary]) -> EnemyManager:
	return EnemyManager.new(
		_open_map(),
		monsters,
		GameData.get_balance_section("enemies"),
		GameData.get_balance_section("statuses")
	)


## 只有怪物在動的戰鬥（玩家不攻擊、沒有定時生成）。
func _battle(monsters: Array[Dictionary]) -> Battle:
	var battle: Battle = Battle.new(
		_open_map(),
		GameData.get_class_data("swordsman"),
		monsters,
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.spawner.enabled = false
	return battle


## 跑 seconds 秒：有沒有進入衝撞預備、最快的一步（單位／秒）。
func _charge_trace(manager: EnemyManager, index: int, seconds: float) -> Dictionary:
	var windup: bool = false
	var fastest: float = 0.0
	for k: int in roundi(seconds / DELTA):
		var before: Vector2 = manager.positions[index]
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
		windup = windup or manager.abilities.phases[index] == EnemyAbilities.PHASE_WINDUP
		fastest = maxf(fastest, manager.positions[index].distance_to(before) / DELTA)
	return {"windup": windup, "fastest": fastest}


func test_draugr_with_charge_charges() -> void:
	var plain: EnemyManager = _manager(GameData.map_monsters(MAP_ID))
	var draugr: int = plain.type_index_of("mob_draugr")
	var walk: float = plain.type_speed[draugr]
	var before: Dictionary = _charge_trace(plain, plain.spawn(draugr, Vector2(6.0, 0.0)), 2.0)
	assert_false(before["windup"], "原本的屍鬼遊卒不衝撞")
	var manager: EnemyManager = _manager(_roster("mob_draugr", ["charge"]))
	var trace: Dictionary = _charge_trace(manager, manager.spawn(draugr, Vector2(6.0, 0.0)), 2.0)
	gut.p("走路 %.2f、最快 %.2f" % [walk, trace["fastest"]])
	assert_true(trace["windup"], "加上衝撞：靠近時停下預備")
	assert_gt(float(trace["fastest"]), walk * 2.0, "預備後衝刺")


func test_chinese_name_and_override() -> void:
	var manager: EnemyManager = _manager(_roster("mob_draugr", [{"id": "衝撞", "range": 3.0}]))
	var draugr: int = manager.type_index_of("mob_draugr")
	assert_eq(manager.abilities.type_skills[draugr * EnemyAbilities.MAX_SKILLS], 0, "中文名也找得到")
	assert_almost_eq(manager.abilities.skill_param(draugr, 0, 0), 3.0, 1e-6, "參數覆寫預設值")
	var trace: Dictionary = _charge_trace(manager, manager.spawn(draugr, Vector2(6.0, 0.0)), 0.5)
	assert_false(trace["windup"], "射程 3 時 6 單位外不衝撞")


func test_normal_mob_slam_warns_then_hits() -> void:
	var battle: Battle = _battle(_roster("mob_draugr", ["slam"]))
	var enemies: EnemyManager = battle.enemies
	var index: int = enemies.spawn(enemies.type_index_of("mob_draugr"), Vector2(1.5, 0.0))
	var uid: int = enemies.uids[index]
	var warned: bool = false
	var stood_still: bool = false
	for k: int in roundi(3.0 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		for hazard: HazardField.Hazard in battle.hazards.hazards:
			if hazard.damage > 0.0 and not hazard.resolved:
				warned = true
				var now: int = enemies.index_of_uid(uid)
				stood_still = (
					stood_still or enemies.abilities.phases[now] == EnemyAbilities.PHASE_COMMAND
				)
		if battle.hazards.total_hits > 0:
			break
	assert_true(warned, "先有預警範圍")
	assert_true(stood_still, "預備時原地停住")
	assert_gt(battle.hazards.total_hits, 0, "結算時打中站著不動的玩家")


func test_plain_mob_never_casts() -> void:
	var battle: Battle = _battle(GameData.map_monsters(MAP_ID))
	var enemies: EnemyManager = battle.enemies
	enemies.spawn(enemies.type_index_of("mob_draugr"), Vector2(1.5, 0.0))
	for k: int in roundi(3.0 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(battle.hazards.total_resolved, 0, "沒有技能就沒有預警範圍")


func test_cast_limit() -> void:
	var battle: Battle = _battle(_roster("mob_draugr", ["slam"]))
	var enemies: EnemyManager = battle.enemies
	enemies.abilities.cast_limit = 1
	var draugr: int = enemies.type_index_of("mob_draugr")
	for k: int in 3:
		enemies.spawn(draugr, Vector2(1.5, 0.0).rotated(TAU * k / 3.0))
	var most: int = 0
	for k: int in roundi(2.0 / DELTA):
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		var warning: int = 0
		for hazard: HazardField.Hazard in battle.hazards.hazards:
			warning += 1 if not hazard.resolved else 0
		most = maxi(most, warning)
	assert_eq(most, 1, "同時預備中的招式不超過上限")
