extends AutoTestScenario
## horn_event：灰燼邊疆的號角低鳴（SX-42）。跳到號角出現的時間（圍攻潮、菁英小隊、火盆、時間表上的頭目關掉），
## 號角插在玩家附近：等待中（圈在脈動、沒有開始）→ 玩家走進圈裡站滿 start_time 秒開始 → 守滿 hold_time 秒，
## 震波擊退、暈眩圈附近的怪，號角處掉寶箱。玩家無敵、照常攻擊。
## 截圖：等待中、守號角中、守成的震波。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const WAIT_LIMIT: float = 30.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = true
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼邊疆"):
		return
	_battle = _arena.battle
	_arena.debug_panel.set_invincible(true)
	_arena.set_ambience("noon", "clear")
	var director: SpawnDirector = _battle.director
	var events: EventDirector = director.events
	director._boss_spawned.fill(true)
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_brazier_at = INF
	director.elapsed = events.next_defense_at - 0.1
	_battle.run.elapsed = director.elapsed
	if not await _wait_until(func() -> bool: return events.defense_active, "號角出現"):
		return
	check(not events.defense_started, "還沒開始（等玩家走進圈）")
	check(_arena.hud.event_hud.banner_text == tr("UI_EVENT_DEFENSE_APPEAR"), "橫幅：號角出現")
	await wait_seconds(1.5)
	check(not events.defense_started, "站在圈外不會開始")
	await screenshot("01_horn_waiting")
	_battle.motor.position = events.defense_center
	if not await _wait_until(func() -> bool: return events.defense_started, "走進圈裡開始"):
		return
	await wait_seconds(5.0)
	check(events.defense_held > 3.0, "守住的秒數在累計（%.1f）" % events.defense_held)
	await screenshot("02_horn_holding")
	var overflow_before: int = _battle.chests.overflow_total
	if not await _wait_until(func() -> bool: return events.defenses_won > 0, "守滿"):
		return
	await wait_seconds(0.15)
	check(events.shockwaves == 1, "放出震波")
	# 場上寶箱滿了改掉碎銀（overflow）；落點會避開障礙物，所以只看號角附近。
	var at_horn: bool = _battle.chests.overflow_total > overflow_before
	for chest: Vector2 in _battle.chests.positions:
		at_horn = at_horn or chest.distance_to(events.defense_center) < 3.0
	check(at_horn, "號角處掉一個寶箱（%d 個寶箱在場上）" % _battle.chests.count())
	check(_arena.hud.event_hud.banner_text == tr("UI_EVENT_DEFENSE_SUCCESS"), "橫幅：成功")
	var stunned: int = 0
	for index: int in _battle.enemies.count:
		if _battle.enemies.statuses.stun_remaining[index] > 0.0:
			stunned += 1
	print("[horn_event] 震波後暈眩中的怪 %d 隻" % stunned)
	await screenshot("03_horn_shockwave")


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
