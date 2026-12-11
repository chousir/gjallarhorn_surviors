extends AutoTestScenario
## result_screen：結算畫面的三種結果。
## 1. 陣亡：劍士在一圈怪裡用 3 個技能打幾秒，HP 歸零 → 標題「陣亡」、統計（時間、擊殺、等級）、
##    技能傷害排行（依總傷害排序、比例條）、戰利品欄留空（截圖）；Esc 不再打開暫停選單。
## 2. 放棄遠征：按「以魔法師重新開始」，打幾秒後 Esc → 放棄遠征（跳確認視窗；Esc、取消都不放棄，確定才放棄）→
##    標題「放棄遠征」（截圖）。
## 3. 遠征成功：以劍士重新開始，直接放出災主並打死 → 標題「遠征成功」、「災主 焦土領主・厄斯克 已討伐」（截圖）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261121
const SW_SKILLS: PackedStringArray = ["sw_bash", "sw_flame_burst", "sw_whirlwind"]
const MG_SKILLS: PackedStringArray = ["mg_fire_bolt", "mg_frost_nova"]
const FIGHT_SECONDS: float = 5.0
const SETTLE_FRAMES: int = 3
## 打倒災主最多花幾秒（換階段演出 1.5 秒中打不進去）。
const KILL_SECONDS: float = 6.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	Arena.requested_class_id = "swordsman"
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	if not _attach("swordsman"):
		return
	await _defeat()
	await click(_arena.hud.restart_buttons[1].get_global_rect().get_center())
	await wait_frames(4)
	if not _attach("mage"):
		return
	await _abandon()
	await click(_arena.hud.restart_buttons[0].get_global_rect().get_center())
	await wait_frames(4)
	if not _attach("swordsman"):
		return
	await _cleared()


func _attach(class_id: String) -> bool:
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null and _arena.class_id == class_id, "已載入灰燼原野（%s）" % class_id):
		return false
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.director.spawning_enabled = false
	_battle.enemies.clear()
	_arena.set_ambience("noon", "clear")
	return true


func _fight(skills: PackedStringArray) -> void:
	var panel: DebugPanel = _arena.debug_panel
	panel.set_invincible(true)
	for skill_id: String in skills:
		panel.learn(skill_id)
	panel.spawn("mob_draugr", 14)
	await wait_seconds(FIGHT_SECONDS)


func _defeat() -> void:
	await _fight(SW_SKILLS)
	_arena.debug_panel.set_invincible(false)
	_battle.run.take_hit(_battle.run.max_hp * 10.0)
	await wait_frames(3)
	var hud: BattleHud = _arena.hud
	check(hud.result_panel.visible, "陣亡後顯示結算")
	check_equal(hud.result_title.text, tr("UI_RESULT_TITLE"), "標題「陣亡」")
	var text: String = hud.result_label.text
	check(text.contains("Lv.%d" % _battle.run.level), "統計有本局等級（%s）" % text.replace("\n", "／"))
	check(text.contains(str(_battle.run.kills)), "統計有擊殺數")
	check(text.contains(BattleHud.format_time(_battle.run.elapsed)), "統計有存活時間")
	_check_ranking()
	var panel: ResultPanel = hud.result_panel
	for line: Label in panel.reward_labels:
		check(line.text.contains(tr("UI_RESULT_REWARD_PENDING")), "戰利品欄先留空（%s）" % line.text)
	await screenshot("01_defeat")
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"pause")
	await wait_frames(2)
	check(not hud.pause_menu.visible, "結算後 Esc 不打開暫停選單")


## 排行依總傷害由高到低，列數 = 造成傷害的技能數（最多 6），比例條 = 佔比。
func _check_ranking() -> void:
	var panel: ResultPanel = _arena.hud.result_panel
	var rows: Array[Dictionary] = DamageReport.rows(
		_battle.run.damage_by_source, _battle.run.elapsed
	)
	check(rows.size() >= 3, "至少 3 個來源造成傷害（%d）" % rows.size())
	var shown: int = 0
	for k: int in ResultPanel.MAX_RANK_ROWS:
		if not panel.rank_labels[k].visible:
			continue
		shown += 1
		var name: String = tr("SKILL_%s_NAME" % str(rows[k][DamageReport.KEY_ID]).to_upper())
		check(
			panel.rank_labels[k].text.contains(name),
			"第 %d 名是 %s（%s）" % [k + 1, name, panel.rank_labels[k].text]
		)
		check(
			absf(panel.rank_bars[k].value - float(rows[k][DamageReport.KEY_SHARE])) < 0.001,
			"第 %d 名的比例條 = 佔比" % (k + 1)
		)
	check_equal(shown, mini(rows.size(), ResultPanel.MAX_RANK_ROWS), "排行列數")


func _abandon() -> void:
	await _fight(MG_SKILLS)
	var hud: BattleHud = _arena.hud
	var menu: PauseMenu = hud.pause_menu
	await tap_action(&"pause")
	await wait_frames(2)
	check(menu.visible, "Esc 打開暫停選單")
	await click(menu.abandon_button.get_global_rect().get_center())
	await wait_frames(2)
	var dialog: ConfirmDialog = menu.confirm_dialog
	check(menu.visible and dialog.visible, "按放棄：跳出確認視窗")
	check_equal(dialog.title_label.text, tr("UI_PAUSE_ABANDON_TITLE"), "標題「放棄遠征？」")
	check(not _battle.run.abandoned, "還沒放棄")
	await screenshot("02_abandon_confirm")
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"pause")
	await wait_frames(2)
	check(menu.visible and not dialog.visible, "Esc 只關確認視窗")
	await click(menu.abandon_button.get_global_rect().get_center())
	await wait_frames(2)
	await click(dialog.cancel_button.get_global_rect().get_center())
	await wait_frames(2)
	check(menu.visible and not dialog.visible and not _battle.run.abandoned, "取消：不放棄")
	await click(menu.abandon_button.get_global_rect().get_center())
	await wait_frames(2)
	await click(dialog.confirm_button.get_global_rect().get_center())
	await wait_frames(3)
	check(_battle.run.abandoned and _battle.is_over(), "確定：放棄遠征")
	check(hud.result_panel.visible, "顯示結算")
	check_equal(hud.result_title.text, tr("UI_RESULT_ABANDONED"), "標題「放棄遠征」")
	_check_ranking()
	await screenshot("03_abandoned")
	await wait_frames(SETTLE_FRAMES)


func _cleared() -> void:
	# 拾取時間另由 victory_lap 情境驗證，這裡打倒就結算。
	_arena.victory_seconds = 0.0
	_battle.combat_enabled = false
	_arena.debug_panel.set_invincible(true)
	var boss: BossController = _battle.director.place_boss(
		_battle, "boss_esk", _battle.motor.position + Vector2(8.0, 0.0)
	)
	if not check(boss != null and boss.calamity, "災主登場"):
		return
	await wait_frames(5)
	# 階段門檻：一下打不穿下一段，換階段演出中也打不進去，所以每幀打到倒下為止。
	var deadline: float = _battle.run.elapsed + KILL_SECONDS
	while boss.index_in(_battle.enemies) != EnemyManager.NONE and _battle.run.elapsed < deadline:
		_battle.enemies.damage(boss.index_in(_battle.enemies), 1.0e9)
		await wait_frames(1)
	await wait_frames(3)
	var hud: BattleHud = _arena.hud
	check(_battle.run.cleared, "擊殺災主 = 通關")
	check_equal(hud.result_title.text, tr("UI_RESULT_CLEARED"), "標題「遠征成功」")
	check(
		hud.result_label.text.contains(tr("MONSTER_BOSS_ESK_NAME")),
		"統計寫出討伐的災主（%s）" % hud.result_label.text.replace("\n", "／")
	)
	await screenshot("04_cleared")
