extends AutoTestScenario
## boss_ai：頭目的狀態色預警、換階段的橫幅、玩家異常狀態的 HUD。
## 借用災主霜鬃的身體當一般頭目，招式換成測試用的：第一段水屬性、冰寒狀態的扇形（命中 → 緩速），
## HP 降到一半後第二段火屬性、燃燒狀態的自身重擊（命中 → 燃燒）。各截一張預警與一張命中後的增益列；
## 換階段時截一張站定演出（外框閃爍；演出中打三下，傷害作廢、數字灰色）。
## 最後換一隻只有連續技「衝撞 → 終點重擊」的頭目（SX-20 預讀）：截起手預告（頭上符文）、衝撞的預警、
## 衝到底後在終點的重擊預警三個時刻。衝撞鎖定方向後把玩家往旁邊搬，讓它衝到底。
## 玩家測試無敵（照常挨打、HP 不掉）、迴避壓到 0、不攻擊；一般生成全部停止。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const BODY: String = "boss_frostmane"
const SEED: int = 20261126
const BOSS_OFFSET: Vector2 = Vector2(2.5, 0.0)
const SHOT_PROGRESS: float = 0.55
const WAIT_LIMIT: float = 15.0
const PHASE_HP: float = 0.4
## 換階段演出中打頭目幾下（傷害作廢、數字灰色）。
const VOIDED_HITS: int = 3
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

## 連續技：衝撞（不追蹤）→ 終點的自身重擊。
const SEQUENCE_SKILLS: Dictionary = {
	"id": BODY,
	"rank": "miniboss",
	"skills":
	[
		{
			"id": "line_charge",
			"element": "fire",
			"status": "burn",
			"windup": 1.2,
			"length": 10.0,
			"width": 2.4,
			"dash_time": 0.5,
		},
		{"id": "slam", "target": "self", "radius": 4.0, "windup": 1.2, "element": "fire"},
	],
	"sequences":
	[
		{
			"id": "charge_slam",
			"weight": 10.0,
			"steps": [{"skill": "line_charge"}, {"skill": "slam", "at": "end", "delay": 0.3}],
		}
	],
}
const SEQUENCE_OFFSET: Vector2 = Vector2(8.0, 0.0)
## 起手預告截圖的進度（符文最亮的時候）。
const TELL_SHOT: float = 0.25
## 衝撞鎖定後玩家往旁邊搬的距離。
const SIDESTEP: Vector2 = Vector2(0.0, 6.0)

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
	var boss: BossController = _place_boss(TEST_SKILLS, _battle.motor.position + BOSS_OFFSET)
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
	check(boss.is_transitioning(), "換階段：站定演出")
	var held: float = _battle.enemies.hp[index]
	for k: int in VOIDED_HITS:
		_battle.hits.strike(_battle.enemies, index, 120.0 + 40.0 * k, "sw_basic")
	_battle._resolve_hits()
	check_equal(_battle.enemies.hp[index], held, "演出中的傷害作廢：HP 不變")
	await wait_frames(6)
	var numbers: DamageNumberView = _arena.get_node("%DamageNumbers")
	check_equal(numbers.visible_count_of(DamageNumberManager.KIND_VOIDED), VOIDED_HITS, "作廢的數字是灰色")
	await screenshot("02b_phase_transition")
	var phase_text: String = tr("UI_BOSS_PHASE") % tr(EventHud.monster_name_key(BODY))
	check_equal(_arena.hud.event_hud.banner_text, phase_text, "換階段的橫幅")
	await _wait_hazard("burn")
	await screenshot("03_phase_fire_slam")
	await _wait_attacks(boss, 2)
	await wait_frames(40)
	check(_battle.player_statuses.active.has("burn"), "火元素命中：燃燒")
	check(_debuff_shown("PLAYER_STATUS_BURN"), "增益列顯示「燃燒」")
	await screenshot("04_burn_on_hud")
	await _sequence()


## 連續技的三個時刻：起手預告、衝撞預警、終點的重擊預警。
func _sequence() -> void:
	_battle.enemies.clear()
	_battle.player_statuses.active.clear()
	_battle.hazards.clear()
	var boss: BossController = _place_boss(
		SEQUENCE_SKILLS, _battle.motor.position + SEQUENCE_OFFSET
	)
	if not check(boss != null, "連續技的頭目登場"):
		return
	await _wait_until(func() -> bool: return boss.state == BossController.STATE_TELL)
	check_equal(boss.sequence_index, 0, "挑到連續技")
	await _wait_until(func() -> bool: return boss.state_progress() >= TELL_SHOT)
	check_equal(_arena.tell_view.visible_count(), 1, "頭上的符文")
	await screenshot("05_sequence_tell")
	await _wait_until(func() -> bool: return _main_hazard(HazardField.SHAPE_LINE) != null)
	var start: Vector2 = _battle.enemies.positions[boss.index_in(_battle.enemies)]
	await _wait_until(
		func() -> bool: return _main_hazard(HazardField.SHAPE_LINE).progress() >= SHOT_PROGRESS
	)
	await screenshot("06_sequence_charge")
	_battle.motor.position += SIDESTEP
	await _wait_until(
		func() -> bool:
			return (
				boss.state == BossController.STATE_WINDUP
				and str(boss.current_attack().get("id", "")) == "slam"
			)
	)
	var slam: HazardField.Hazard = _main_hazard(HazardField.SHAPE_CIRCLE)
	if not check(slam != null, "終點的重擊預警"):
		return
	var stop: Vector2 = _battle.enemies.positions[boss.index_in(_battle.enemies)]
	check(slam.origin.distance_to(stop) < 0.01, "重擊在頭目停下的位置")
	check(slam.origin.distance_to(start) > 6.0, "衝到底（%.1f 公尺）" % slam.origin.distance_to(start))
	await _wait_until(func() -> bool: return slam.progress() >= SHOT_PROGRESS)
	await screenshot("07_sequence_end_slam")
	await _wait_until(func() -> bool: return boss.sequences_done >= 1)
	check_equal(boss.attacks_done, 1, "整串算一招")


## 還沒結算、有傷害的這種形狀的預警（最新的那個）。
func _main_hazard(shape: int) -> HazardField.Hazard:
	var found: HazardField.Hazard = null
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.shape == shape and hazard.damage > 0.0 and not hazard.resolved:
			found = hazard
	return found


func _wait_until(done: Callable) -> void:
	var waited: float = 0.0
	while waited < WAIT_LIMIT and not done.call():
		await wait_frames(1)
		waited += get_process_delta_time()
	check(done.call(), "等到條件成立")


## 用測試的招式表放一隻頭目在 at（災主的身體、一般頭目的身分，打不死也不通關）。
func _place_boss(table: Dictionary, at: Vector2) -> BossController:
	var type_index: int = _battle.enemies.type_index_of(BODY)
	var resolver: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var resolved: Dictionary = resolver.resolve(table.duplicate(true), {})
	if not check(resolver.problems.is_empty(), "測試招式沒有問題：%s" % [resolver.problems]):
		return null
	var data: Dictionary = (_battle.roster[type_index] as Dictionary).duplicate(true)
	data["rank"] = "miniboss"
	data["skills"] = resolved["skills"]
	data["phases"] = resolved.get("phases", [])
	data[MonsterAbilities.SEQUENCES] = resolved.get(MonsterAbilities.SEQUENCES, [])
	_battle.roster[type_index] = data
	return _battle.director.place_boss(_battle, BODY, at)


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
