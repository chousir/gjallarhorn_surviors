extends AutoTestScenario
## deeps_inscription（SX-43）：熔角銘文殘碑與主城 NPC 的進度台詞。
## 1. 測試角色（劍士）；帳號已通關兩張地圖、已讀過 2 塊銘文。
## 2. 出發 → 尼達維勒深淵：殘碑打開（開局 2 塊）；跳到出現的時間（圍攻潮、菁英小隊、號角、火盆、時間表上的
##    頭目關掉，玩家無敵）→ 橫幅、小地圖標記、畫面外時的邊緣箭頭 → 截圖。
## 3. 走到殘碑旁（圈外）→ 截圖石碑與解讀圈；走進圈 → 進度填色 → 截圖；累計讀完 → 橫幅「熔角銘文 3／3」與
##    第 3 塊碑文（橫幅下面的小字）→ 截圖。帳號檔（磁碟）已是 3 塊。
## 4. 陣亡結算 → 帳號檔仍是 3 塊（結算沒有蓋掉）。
## 5. 回主城：鐵匠、史官的標題下換成銘文 3／3 的台詞 → 各截圖。
## 6. 再出發 → 尼達維勒深淵：讀滿了，這一局不放殘碑。
## 存檔放在 user://autotest_save/deeps_inscription，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/deeps_inscription"
const DEEPS: String = "map_nidavellir_deeps"
const ASHEN: String = "map_ashen_marches"
const NAME: String = "辛德里之友"
const RECORDED: int = 2
const SETTLE_FRAMES: int = 3
const WAIT_LIMIT: float = 20.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = true
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	if not _setup_save():
		return
	if not await _depart():
		return
	if not await _read_inscription():
		return
	await _die()
	await _hub_lines()
	await _no_more()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": NAME,
				"class_id": "swordsman",
				"gender": "female",
				"appearance": {"hair": 1, "hair_color": "d9b26a", "outfit_color": "6b2f2f"},
				"attributes": (swordsman.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	var account: Dictionary = SaveManager.account()
	account["cleared_maps"] = [ASHEN, DEEPS]
	Achievements.add_record(account, Achievements.RECORD_INSCRIPTIONS, RECORDED)
	Session.select_character(created)
	return check(SaveManager.save_account(), "存帳號檔")


func _saved_inscriptions() -> int:
	var saved: Dictionary = (
		SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save")).load_account()
	)
	return Achievements.record_of(saved, Achievements.RECORD_INSCRIPTIONS)


func _enter(map_id: String) -> bool:
	Session.start_expedition(map_id)
	await wait_frames(10)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null and _arena.map_id == map_id, "出發 → %s" % map_id):
		return false
	_battle = _arena.battle
	return true


func _depart() -> bool:
	if not await _enter(DEEPS):
		return false
	var director: SpawnDirector = _battle.director
	var events: EventDirector = director.events
	check(events.inscription_armed, "未滿 3 塊：這一局放殘碑")
	check_equal(events.inscriptions_before, RECORDED, "開局已有 2 塊")
	_arena.debug_panel.set_invincible(true)
	director._boss_spawned.fill(true)
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_defense_at = INF
	events.next_brazier_at = INF
	director.elapsed = events.next_inscription_at - 0.1
	_battle.run.elapsed = director.elapsed
	if not await _wait_until(func() -> bool: return events.inscription_active, "殘碑出現"):
		return false
	var distance: float = events.inscription_point.distance_to(_battle.motor.position)
	print("[deeps_inscription] 殘碑在 %.1f 公尺外" % distance)
	check(distance >= 18.0 - 0.5 and distance <= 28.0 + 0.5, "18～28 公尺（%.1f）" % distance)
	check_equal(_arena.hud.event_hud.banner_text, tr("UI_EVENT_INSCRIPTION_APPEAR"), "橫幅：殘碑出現")
	await wait_frames(6)
	var minimap: MinimapHud = _arena.hud.minimap
	minimap.collect_markers()
	check_equal(minimap.inscription_points.size(), 1, "小地圖有殘碑標記")
	var marker: ChestMarker = _arena.hud.chest_marker
	print("[deeps_inscription] 邊緣箭頭 %d 個" % marker.inscription_tips.size())
	await screenshot("01_inscription_appears")
	return true


func _read_inscription() -> bool:
	var events: EventDirector = _battle.director.events
	var point: Vector2 = events.inscription_point
	var radius: float = float(events.inscription_config().get("radius", 0.0))
	var toward: Vector2 = (_battle.motor.position - point).normalized()
	# 站的位置避開障礙物（情境直接搬位置，不走碰撞）。
	for k: int in 8:
		var probe: Vector2 = toward.rotated(TAU * k / 8.0)
		if not _battle.map.overlaps_circle(point + probe * (radius + 1.5), 1.0):
			toward = probe
			break
	_battle.motor.position = point + toward * (radius + 1.5)
	await wait_seconds(1.0)
	check_equal(events.inscription_progress, 0.0, "圈外不累計")
	await screenshot("02_stele")
	_battle.motor.position = point + toward * (radius * 0.5)
	await wait_seconds(1.2)
	check(events.inscription_progress > 0.5 and events.inscription_active, "圈內累計中")
	await screenshot("03_reading")
	if not await _wait_until(func() -> bool: return events.inscription_read, "累計讀完"):
		return false
	var cap: int = int(events.inscription_config().get("record_cap", 0))
	check_equal(
		_arena.hud.event_hud.banner_text, tr("UI_EVENT_INSCRIPTION_READ") % [3, cap], "橫幅：熔角銘文 3／3"
	)
	check_equal(_arena.hud.event_hud.detail_text, tr("UI_EVENT_INSCRIPTION_TEXT_3"), "橫幅下面：第 3 塊碑文")
	check_equal(
		Achievements.record_of(SaveManager.account(), Achievements.RECORD_INSCRIPTIONS), 3, "帳號：3 塊"
	)
	check_equal(_saved_inscriptions(), 3, "帳號檔（磁碟）：讀完當下就存了")
	await wait_seconds(0.3)
	await screenshot("04_read_banner")
	return true


func _die() -> void:
	_arena.debug_panel.set_invincible(false)
	_battle.run.take_hit(_battle.run.hp + 1000.0)
	await wait_frames(10)
	check(_arena.hud.result_panel.visible, "陣亡 → 結算畫面")
	check_equal(_saved_inscriptions(), 3, "陣亡結算後帳號檔仍是 3 塊")


func _hub_lines() -> void:
	Session.enter_hub()
	await wait_frames(10)
	var hub: Hub = get_tree().current_scene as Hub
	if not check(hub != null, "回到主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	hub.open_smith()
	await wait_frames(SETTLE_FRAMES)
	var smith: SmithPanel = hub.hud.smith
	check(smith.visible and smith.line_label.visible, "鐵匠視窗有台詞")
	check_equal(smith.line_label.text, tr("NPC_SMITH_LINE_INSCRIPTIONS"), "鐵匠：銘文 3／3")
	await wait_seconds(0.2)
	await screenshot("05_smith_line")
	smith.close()
	await wait_frames(SETTLE_FRAMES)
	hub.open_skald()
	await wait_frames(SETTLE_FRAMES)
	var skald: SkaldPanel = hub.hud.skald
	check(skald.visible and skald.line_label.visible, "史官視窗有台詞")
	check_equal(skald.line_label.text, tr("NPC_SKALD_LINE_INSCRIPTIONS"), "史官：銘文 3／3")
	await wait_seconds(0.2)
	await screenshot("06_skald_line")
	skald.close()
	await wait_frames(SETTLE_FRAMES)


func _no_more() -> void:
	if not await _enter(DEEPS):
		return
	check(not _battle.director.events.inscription_armed, "讀滿 3 塊：這一局不放殘碑")


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
