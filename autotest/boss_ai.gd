extends AutoTestScenario
## boss_ai：頭目的狀態色預警、換階段的橫幅、玩家異常狀態的 HUD。
## 借用災主霜鬃的身體當一般頭目，招式換成測試用的：第一段水屬性、冰寒狀態的扇形（命中 → 緩速），
## HP 降到一半後第二段火屬性、燃燒狀態的自身重擊（命中 → 燃燒）。各截一張預警與一張命中後的增益列。
## 玩家測試無敵（照常挨打、HP 不掉）、迴避壓到 0、不攻擊；一般生成全部停止。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const BODY: String = "boss_frostmane"
const SEED: int = 20261126
const BOSS_OFFSET: Vector2 = Vector2(2.5, 0.0)
const SHOT_PROGRESS: float = 0.55
const WAIT_LIMIT: float = 15.0
const PHASE_HP: float = 0.4
const TEST_SKILLS: Dictionary = {
	"id": BODY,
	"rank": "miniboss",
	"skills":
	[{"id": "cone", "element": "water", "status": "chill", "radius": 5.0, "angle_deg": 90.0}],
	"phases":
	[
		{
			"hp_below": 0.5,
			"tempo": 0.85,
			"skills":
			[{"id": "slam", "target": "self", "radius": 4.0, "element": "fire", "status": "burn"}],
		}
	],
}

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
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.director.spawning_enabled = false
	_battle.combat_enabled = false
	_battle.enemies.clear()
	_battle.test_invincible = true
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -10.0, "boss_ai"))
	if not check(not _battle.status_table.is_empty(), "有命中狀態表"):
		return
	var boss: BossController = _place_boss()
	if not check(boss != null, "頭目登場"):
		return
	await _wait_hazard("chill")
	await screenshot("01_frost_cone")
	await _wait_attacks(boss, 1)
	await wait_frames(2)
	check(_battle.player_statuses.active.has(PlayerStatuses.SLOW), "冰元素命中：緩速")
	check(_debuff_shown("PLAYER_STATUS_SLOW"), "增益列顯示「緩速」")
	await screenshot("02_slow_on_hud")
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.hp[index] = boss.max_hp * PHASE_HP
	var waited: float = 0.0
	while boss.phase < 1 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check_equal(boss.phase, 1, "HP 40%：進入第二段")
	var phase_text: String = tr("UI_BOSS_PHASE") % tr(EventHud.monster_name_key(BODY))
	check_equal(_arena.hud.event_hud.banner_text, phase_text, "換階段的橫幅")
	await _wait_hazard("burn")
	await screenshot("03_phase_fire_slam")
	await _wait_attacks(boss, 2)
	await wait_frames(40)
	check(_battle.player_statuses.active.has("burn"), "火元素命中：燃燒")
	check(_debuff_shown("PLAYER_STATUS_BURN"), "增益列顯示「燃燒」")
	await screenshot("04_burn_on_hud")


## 用測試的招式表放一隻頭目在玩家右邊（災主的身體、一般頭目的身分，打不死也不通關）。
func _place_boss() -> BossController:
	var type_index: int = _battle.enemies.type_index_of(BODY)
	var resolver: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var resolved: Dictionary = resolver.resolve(TEST_SKILLS.duplicate(true), {})
	if not check(resolver.problems.is_empty(), "測試招式沒有問題：%s" % [resolver.problems]):
		return null
	var data: Dictionary = (_battle.roster[type_index] as Dictionary).duplicate(true)
	data["rank"] = "miniboss"
	data["skills"] = resolved["skills"]
	data["phases"] = resolved["phases"]
	_battle.roster[type_index] = data
	return _battle.director.place_boss(_battle, BODY, _battle.motor.position + BOSS_OFFSET)


## 等到帶這個命中狀態的預警、進度過半。
func _wait_hazard(status: String) -> void:
	var waited: float = 0.0
	var found: bool = false
	while waited < WAIT_LIMIT and not found:
		for hazard: HazardField.Hazard in _battle.hazards.hazards:
			if hazard.status == status and hazard.progress() >= SHOT_PROGRESS:
				found = not hazard.resolved
		await wait_frames(1)
		waited += get_process_delta_time()
	check(found, "%s 狀態的預警" % status)


func _wait_attacks(boss: BossController, count: int) -> void:
	var waited: float = 0.0
	while boss.attacks_done < count and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(boss.attacks_done >= count, "放完第 %d 招" % count)


func _debuff_shown(key: String) -> bool:
	for entry: Dictionary in BuffBarHud.entries(_battle):
		if bool(entry.get(BuffBarHud.KEY_DEBUFF, false)) and entry[BuffBarHud.KEY_NAME] == tr(key):
			return true
	return false
