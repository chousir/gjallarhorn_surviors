extends AutoTestScenario
## horn_event：灰燼邊疆的號角低鳴（SX-42、M-47）。跳到開局排好的第一支號角（圍攻潮、菁英小隊、計時菁英、火盆、金袋侏儒、時間表上的
## 頭目關掉），號角插在玩家周圍 18～26 公尺：等待中（圈在脈動、沒有開始；小地圖的金色號角、畫面外時邊緣的金色箭頭）
## → 玩家走進圈裡站滿 start_time 秒開始 → 守滿 hold_time 秒，震波擊退、暈眩圈附近的怪，給一次免費三選一
## （至少一張稀有以上；不掉寶箱）。玩家無敵、照常攻擊；升級三選一只在快守成時打開（免得一路停在升級）。
## 截圖：等待中、守號角中、守成的震波、免費三選一。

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
	director.next_elite_at = INF
	events.clear_braziers()
	events.clear_gnomes()
	director.elapsed = events.next_defense_at - 0.1
	_battle.run.elapsed = director.elapsed
	if not await _wait_until(func() -> bool: return events.defense_active, "號角出現"):
		return
	check(not events.defense_started, "還沒開始（等玩家走進圈）")
	var away: float = _battle.motor.position.distance_to(events.defense_center)
	check(away >= 17.9 and away <= 26.1, "號角在玩家 18～26 公尺外（%.1f）" % away)
	print(
		(
			"[horn_event] 號角時間 %s，邊緣箭頭 %d 個"
			% [events.horn_times, _arena.hud.chest_marker.horn_tips.size()]
		)
	)
	check(_arena.hud.event_hud.banner_text == tr("UI_EVENT_DEFENSE_APPEAR"), "橫幅：號角出現")
	await wait_seconds(1.5)
	check(not events.defense_started, "站在圈外不會開始")
	check(not _arena.hud.minimap.horn_points.is_empty(), "小地圖有號角")
	await screenshot("01_horn_waiting")
	_battle.motor.position = events.defense_center
	if not await _wait_until(func() -> bool: return events.defense_started, "走進圈裡開始"):
		return
	await wait_seconds(5.0)
	check(events.defense_held > 3.0, "守住的秒數在累計（%.1f）" % events.defense_held)
	await screenshot("02_horn_holding")
	var chests_before: int = _battle.chests.count()
	if not await _wait_until(
		func() -> bool: return events.defense_held >= events.defense_hold_time - 0.5, "快守成"
	):
		return
	# 先清掉排隊中的升級、停止吸經驗：打開三選一時若有升級的選卡會先開、遊戲暫停，守不滿。
	_battle.xp_enabled = false
	_battle.pending_levels = 0
	_battle.draft_enabled = true
	if not await _wait_until(func() -> bool: return events.defenses_won > 0, "守滿"):
		return
	check(events.shockwaves == 1, "放出震波")
	check(_battle.chests.count() == chests_before, "不掉寶箱")
	check(_arena.hud.event_hud.banner_text == tr("UI_EVENT_DEFENSE_SUCCESS"), "橫幅：成功")
	var stunned: int = 0
	for index: int in _battle.enemies.count:
		if _battle.enemies.statuses.stun_remaining[index] > 0.0:
			stunned += 1
	print("[horn_event] 震波後暈眩中的怪 %d 隻" % stunned)
	check(_battle.bonus_drafts.size() == 1, "排了一次免費三選一")
	# 同一段時間剛好升級時先選掉升級的卡。
	while _battle.pending_levels > 0:
		_battle.current_draft()
		_battle.choose_card(0)
		await wait_frames(2)
	await wait_frames(3)
	var panel: LevelUpPanel = _arena.hud.level_up
	check(panel.visible and BattleDraft.is_free(_battle), "免費三選一的畫面")
	check(panel.title.text == tr("UI_HORN_DRAFT_TITLE"), "標題：號角的獎勵")
	var rare: bool = false
	for card: DraftCard in _battle.current_draft():
		rare = rare or card.quality >= QualityModel.QUALITY_RARE
	check(rare, "至少一張稀有以上")
	await screenshot("03_horn_free_draft")
	_battle.choose_card(0)
	await wait_frames(3)
	check(not _battle.awaiting_draft(), "選完繼續")
	await screenshot("04_after_shockwave")


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
