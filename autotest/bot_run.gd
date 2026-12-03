extends AutoTestScenario
## bot_run：RunBot 在灰燼原野加速玩完整局（正式遊玩的設定：三選一、寶箱、烤肉、神祇），
## 輸出等級曲線、擊殺數、通關與否、各技能傷害到 <輸出目錄>/bot_run.json，並在幾個時間點截圖。
## 角色：練過的角色（灰燼原野的進度範本，審稿第 48 項），由 tools/balance_profile.gd 照
## tools/balance_profiles.json 建好後套用（和平衡矩陣同一條路）；流派預設是起手技能等於職業預設的那一個。
## 參數：--class=swordsman|mage、--profile=<流派，預設劍士 sw_weapon、魔法師 mg_fire>、
## --speed=<時間倍率，預設 3>、--count=<敵人數量滑桿 0～1，預設 0>、--until=<最多玩到幾秒，預設 780>、--seed=<種子>。
## 一局 12～13 分鐘遊戲時間，3 倍速要 4～5 分鐘，要加 --autotest-timeout=480。
## 通過條件：活著進入災主戰（整局 bot 的完成條件）、開過寶箱、最後顯示結算。
## 視窗模式每幀時間不同，結果不可逐幀重現；可重現的版本是 headless 的 test_bot_run。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const BUILDER_PATH: String = "res://tools/balance_profile.gd"
const DEFAULT_PROFILES: Dictionary[String, String] = {"swordsman": "sw_weapon", "mage": "mg_fire"}
const MAP_ID: String = "map_ashen_marches"
const DEFAULT_SEED: int = 20261118
## 截圖前恢復 1 倍速，截完等這麼多幀再加速（截圖的長幀 × 倍率會讓怪一步走很遠）。
const SETTLE_FRAMES: int = 5
## 依遊戲時間截的圖：秒數 → 名稱。
const TIMED_SHOTS: Dictionary[float, String] = {
	60.0: "01_one_minute",
	360.0: "06_six_minutes",
}
## 頭目、圍攻潮、災主出現後幾秒截圖。
const AFTER_ARRIVAL: float = 4.0
const AFTER_SIEGE: float = 2.0
## 災主登場時的等級至少要這麼多（明顯偏離「約 Lv.30」時提醒；校正目標見 03-formulas.md 第 11 節）。
const MIN_CALAMITY_LEVEL: int = 20

var _arena: Arena
var _battle: Battle
var _tracker: BotRun
var _speed: float = 3.0
var _shots_done: Dictionary[String, bool] = {}
## 等著截的圖：名稱 → 遊戲時間。
var _pending_shots: Dictionary[String, float] = {}
var _preferred: PackedStringArray = []
var _bot_dodge: Dictionary = {}


func run() -> void:
	var class_id: String = get_arg("class", "swordsman")
	_speed = float(get_arg("speed", "3"))
	var until: float = float(get_arg("until", "780"))
	Arena.map_override = MAP_ID
	Arena.requested_class_id = class_id
	Arena.level_up_draft = true
	Arena.run_loot = true
	Arena.run_meat = true
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_battle = _arena.battle
	_arena.rng.seed = int(get_arg("seed", str(DEFAULT_SEED)))
	_battle.reseed_combat()
	if not _apply_profile(get_arg("profile", DEFAULT_PROFILES.get(class_id, ""))):
		return
	_arena.set_ambience("noon", "clear")
	var count: float = float(get_arg("count", "0"))
	if count > 0.0:
		var settings: DifficultySettings = DifficultySettings.new(
			GameData.get_balance_section("difficulty")
		)
		settings.set_position(DifficultySettings.ENEMY_COUNT, count)
		_battle.director = SpawnDirector.new(
			_battle, GameData.get_map(MAP_ID), GameData.balance, settings
		)
	_tracker = BotRun.new(_battle)
	_tracker.bot.preferred_skills = _preferred
	_tracker.bot.configure_dodge(_bot_dodge)
	_arena.autopilot = _tracker.bot
	print("[bot_run] 職業 %s、倍速 %.1f、敵人數量滑桿 %.2f" % [class_id, _speed, count])
	Engine.time_scale = _speed
	await _play(until)
	Engine.time_scale = 1.0
	await _finish()


## 套用流派的角色、起手技能（情境沒有登入角色，場景本身不帶起手技能）。
func _apply_profile(profile_id: String) -> bool:
	var builder: GDScript = load(BUILDER_PATH)
	var config: Dictionary = builder.load_config()
	var built: Dictionary = builder.build(config, profile_id, MAP_ID)
	var problems: PackedStringArray = built["problems"]
	if not check(problems.is_empty(), "建角色 %s %s" % [profile_id, problems]):
		return false
	if not check(
		Arena.apply_character(_battle, built["character"], built["account"]),
		"套用 %s（Base %d）" % [profile_id, _battle.base_level]
	):
		return false
	var entry: Dictionary = builder.profile(config, profile_id)
	_battle.learn_skill(GameData.get_skill(str(entry.get("start_skill", ""))))
	_preferred = PackedStringArray(entry.get("preferred", []))
	_bot_dodge = builder.bot_dodge(config)
	print("[bot_run] 流派 %s、最大 HP %.0f" % [profile_id, _battle.run.max_hp])
	return true


func _play(until: float) -> void:
	var run_state: RunState = _battle.run
	for at: float in TIMED_SHOTS:
		_queue(TIMED_SHOTS[at], at)
	while not _battle.is_over() and run_state.elapsed < until:
		if _battle.awaiting_draft():
			await _handle_draft()
			continue
		await wait_frames(1)
		_tracker.observe(get_process_delta_time())
		_note_events()
		for shot: String in _pending_shots.keys():
			if run_state.elapsed >= _pending_shots[shot]:
				_pending_shots.erase(shot)
				await _shot(shot)


## 升級或寶箱：第一次各截一張，再由 bot 選卡（經過介面的 choose，和玩家按 1／2／3 一樣）。
func _handle_draft() -> void:
	await wait_frames(1)
	var chest: bool = _battle.draft_mode() == Battle.DRAFT_CHEST
	var name: String = "03_first_chest" if chest else "02_first_level_up"
	if not _shots_done.has(name):
		_shots_done[name] = true
		check(_arena.hud.level_up.visible, "%s：選卡介面已顯示" % name)
		await _shot(name)
	var index: int = _tracker.choose()
	if not check(index >= 0, "bot 選得出卡"):
		_battle.run.abandoned = true
		return
	_arena.hud.level_up.choose(index)


## 頭目、圍攻潮、災主出現時排一張截圖。
func _note_events() -> void:
	var director: SpawnDirector = _battle.director
	if director == null:
		return
	var now: float = _battle.run.elapsed
	for announcement: Dictionary in director.announcements:
		var kind: String = str(announcement.get("kind", ""))
		if kind == SpawnDirector.ANNOUNCE_BOSS and not _shots_done.has("04_first_boss"):
			_queue("04_first_boss", now + AFTER_ARRIVAL)
		elif kind == EventDirector.KIND_SIEGE and not _shots_done.has("05_first_siege"):
			_queue("05_first_siege", now + AFTER_SIEGE)
		elif kind == SpawnDirector.ANNOUNCE_CALAMITY:
			_queue("07_calamity", now + AFTER_ARRIVAL)


## 排一張截圖（每個名稱只截一次）。
func _queue(shot: String, at: float) -> void:
	if not _shots_done.has(shot) and not _pending_shots.has(shot):
		_pending_shots[shot] = at


func _shot(step: String) -> void:
	_shots_done[step] = true
	Engine.time_scale = 1.0
	await screenshot(step)
	await wait_frames(SETTLE_FRAMES)
	Engine.time_scale = _speed


func _finish() -> void:
	var run_state: RunState = _battle.run
	var summary: Dictionary = _tracker.summary()
	summary["curve"] = _tracker.level_times
	summary["arrivals"] = _tracker.arrivals
	summary["picks"] = _tracker.bot.picks
	summary["speed"] = _speed
	print("[bot_run] 結果：%s" % JSON.stringify(summary))
	var file: FileAccess = FileAccess.open(output_dir.path_join("bot_run.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(summary, "\t"))
		file.close()
	check(_tracker.calamity_at > 0.0, "進入災主戰（災主在 %.0f 秒登場）" % _tracker.calamity_at)
	check(
		_tracker.calamity_level >= MIN_CALAMITY_LEVEL,
		"災主登場時 Lv.%d（≥ %d）" % [_tracker.calamity_level, MIN_CALAMITY_LEVEL]
	)
	check(_tracker.chests_opened > 0, "開過寶箱（%d 個）" % _tracker.chests_opened)
	if not _battle.is_over():
		# 時間到還沒打完：放棄遠征，看結算畫面。
		print("[bot_run] %.0f 秒還沒打完，放棄遠征" % run_state.elapsed)
		_arena.abandon()
	await wait_frames(10)
	check(_arena.hud.result_panel.visible, "顯示結算")
	await screenshot("08_result")
