extends AutoTestScenario
## hud_full：完整的戰鬥 HUD（SV-02～04、S1.4-10）、烤肉、暫停選單。
## 灰燼原野、劍士（無敵），黃昏・起霧；學 3 個技能、拿神祇提爾與兩件道具、碎銀 96、護盾 20、HP 70%；
## 周圍一圈一般怪、一隻菁英，遠處一隻頭目與兩個寶箱。
## 1. 吃一塊烤肉：HP 回復 = max(30, 15%) × (1 + 0.02 VIT)（S1.7-12）。
## 2. 檢查 HUD 每一區的文字與位置（左上頭像框、上方中央、右上小地圖、下方道具列在技能列上面、腳下 HP 條）；截圖。
## 3. 小地圖 ＋ 放大到底、－ 縮小到底（按鈕跟著變成不可按），各截一張。
## 4. Esc 暫停：計時停止、選項頁、再按 Esc 繼續（截圖暫停選單）。
## 5. 夜晚・晴朗再截一張（確認最暗的時段仍看得清楚）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261120
const SKILLS: PackedStringArray = ["sw_bash", "sw_flame_burst", "sw_endure"]
const GOD_ID: String = "god_tyr"
const ITEMS: PackedStringArray = ["elx_crit", "elx_damage"]
const SILVER: float = 96.0
const SETTLE_FRAMES: int = 3

var _arena: Arena
var _battle: Battle
var _hud: BattleHud


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = true
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_battle = _arena.battle
	_hud = _arena.hud
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.director.spawning_enabled = false
	_battle.enemies.clear()
	_battle.god_table = GameData.gods
	_arena.set_ambience("dusk", "mist")
	_arena.debug_panel.set_invincible(true)
	await _eat_meat()
	_setup_scene()
	await wait_seconds(2.0)
	await _check_layout()
	await _minimap_zoom()
	await _pause_menu()
	_arena.set_ambience("night", "clear")
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hud.ambience_label.text, "夜晚・晴朗", "時段天氣換成夜晚・晴朗")
	await screenshot("05_night")


func _eat_meat() -> void:
	_battle.combat_enabled = false
	var run: RunState = _battle.run
	run.take_hit(run.max_hp * 0.6)
	var before: float = run.hp
	var heal: float = Formulas.meat_heal(
		run.max_hp, _battle.stats.heal_multiplier(), _battle.meat.heal_ratio, _battle.meat.heal_min
	)
	_battle.meat.pickups.drop(_battle.motor.position + Vector2(0.3, 0.0), 1.0)
	await wait_frames(3)
	check_equal(_battle.meat.total_eaten, 1, "吃到烤肉")
	check(
		run.hp - before >= heal - 0.01 and run.hp - before <= heal + 1.0,
		"烤肉回復 %.1f（公式 %.1f，另含自然回復）" % [run.hp - before, heal]
	)
	_battle.combat_enabled = true


func _setup_scene() -> void:
	var panel: DebugPanel = _arena.debug_panel
	for skill_id: String in SKILLS:
		panel.learn(skill_id)
	_battle.add_god(GOD_ID)
	for item_id: String in ITEMS:
		var data: Dictionary = GameData.run_items[item_id]
		_battle.add_item(item_id, float(data["max"]), 2)
	_battle.silver = SILVER
	var run: RunState = _battle.run
	run.hp = run.max_hp * 0.7
	run.shield = 20.0
	panel.spawn("mob_draugr", 10)
	var player: Vector2 = _battle.motor.position
	var grunt: int = _battle.enemies.type_ids.find("mob_cinder_hound")
	_battle.enemies.spawn(_battle.enemies.type_elite[grunt], player + Vector2(-9.0, 4.0))
	_battle.director.place_boss(_battle, "mini_pyre_ravager", player + Vector2(26.0, -14.0))
	_battle.chests.clear()
	_battle.chests.drop_at(player + Vector2(6.0, 5.0), _battle.map)
	_battle.chests.drop_at(player + Vector2(-30.0, -18.0), _battle.map)
	_battle.meat.pickups.drop(player + Vector2(-4.0, 3.0), 1.0)


func _check_layout() -> void:
	var run: RunState = _battle.run
	check_equal(_hud.time_label.text, BattleHud.format_time(run.elapsed), "計時")
	check_equal(_hud.kills_label.text, tr("UI_HUD_KILLS") % run.kills, "擊殺")
	check_equal(_hud.silver_label.text, tr("UI_HUD_SILVER") % floori(_battle.silver), "碎銀")
	check_equal(_hud.price_label.text, tr("UI_HUD_CHEST_PRICE") % _battle.chests.price(), "寶箱價格")
	check_equal(_hud.ambience_label.text, "黃昏・起霧", "時段與天氣")
	check(
		_hud.map_label.text.begins_with(tr("MAP_MAP_ASHEN_MARCHES_NAME") + " ("),
		"地圖名與座標（%s）" % _hud.map_label.text
	)
	check_equal(_hud.level_label.text, "Lv.%d" % run.level, "頭像框的等級")
	check(
		_hud.player_frame.name_label.text.contains(tr("CLASS_SWORDSMAN_NAME")),
		"角色名與職業（%s）" % _hud.player_frame.name_label.text
	)
	check(_hud.hp_label.text.contains("護盾"), "HP 文字含護盾（%s）" % _hud.hp_label.text)
	check(_hud.player_frame.shield_bar.visible, "HP 條上有護盾")
	var buffs: Array[Dictionary] = _hud.player_frame.buff_bar.shown
	var names: PackedStringArray = []
	for entry: Dictionary in buffs:
		names.append(str(entry[BuffBarHud.KEY_NAME]))
	check(names.has(BlessingBarHud.short_name(GOD_ID)), "增益列有神祇（%s）" % ", ".join(names))
	check(names.has(tr("UI_BUFF_SHIELD")), "增益列有護盾")
	check_equal(
		_hud.item_bar.count_label.text,
		tr("UI_CHEST_SLOTS") % [2, _battle.inventory.max_slots],
		"道具 2／格數"
	)
	var minimap: MinimapHud = _hud.minimap
	check_equal(minimap.chest_points.size(), 2, "小地圖標出兩個寶箱")
	check_equal(minimap.boss_points.size(), 1, "小地圖標出頭目")
	check(minimap.elite_points.size() >= 1, "小地圖標出菁英")
	_check_rects()
	await screenshot("01_hud")
	await wait_frames(SETTLE_FRAMES)


## 各區不重疊、道具列在技能列正上方、腳下 HP 條在玩家下面。
func _check_rects() -> void:
	var item: Rect2 = _hud.item_bar.get_global_rect()
	var skills: Rect2 = _hud.skill_bar.get_global_rect()
	check(item.end.y <= skills.position.y, "道具列在技能列上面")
	check(absf(item.get_center().x - 960.0) < 2.0, "道具列置中")
	check(skills.end.y <= 1080.0, "技能列在畫面內（下緣 %.0f）" % skills.end.y)
	var top: Rect2 = _hud.top_center.get_global_rect()
	var corner: Rect2 = _hud.minimap.get_global_rect()
	var frame: Rect2 = Rect2(_hud.player_frame.position, _hud.player_frame.custom_minimum_size)
	check(not top.intersects(corner), "上方中央和小地圖不重疊")
	check(not top.intersects(frame), "上方中央和頭像框不重疊")
	var boss_bar: Rect2 = _hud.event_hud.boss_bar.get_global_rect()
	check(boss_bar.position.y > top.end.y, "頭目血條在上方中央的下面")
	var player: Vector2 = _arena.ground_to_screen(_battle.motor.position)
	var foot: Rect2 = _hud.foot_hp.bar_rect
	check(
		foot.position.y > player.y and absf(foot.get_center().x - player.x) < 1.0, "腳下 HP 條在玩家正下方"
	)


func _minimap_zoom() -> void:
	var minimap: MinimapHud = _hud.minimap
	var start: int = minimap.zoom_index
	while not _hud.zoom_in_button.disabled:
		await click(_hud.zoom_in_button.get_global_rect().get_center())
		await wait_frames(2)
	check_equal(minimap.zoom_index, 0, "＋ 放大到底")
	check(minimap.zoom_index < start, "按 ＋ 會放大")
	await screenshot("02_minimap_zoom_in")
	await wait_frames(SETTLE_FRAMES)
	while not _hud.zoom_out_button.disabled:
		await click(_hud.zoom_out_button.get_global_rect().get_center())
		await wait_frames(2)
	check_equal(minimap.zoom_index, minimap.spans.size() - 1, "－ 縮小到底")
	await screenshot("03_minimap_zoom_out")
	await wait_frames(SETTLE_FRAMES)
	minimap.zoom_index = start
	minimap.zoom_changed.emit()


func _pause_menu() -> void:
	var menu: PauseMenu = _hud.pause_menu
	await tap_action(&"pause")
	await wait_frames(2)
	check(menu.visible, "Esc 打開暫停選單")
	var elapsed: float = _battle.run.elapsed
	var hp: float = _battle.run.hp
	await wait_seconds(0.5)
	check_equal(_battle.run.elapsed, elapsed, "暫停時計時不動")
	check_equal(_battle.run.hp, hp, "暫停時戰鬥不推進")
	await screenshot("04_pause")
	await wait_frames(SETTLE_FRAMES)
	await click(menu.options_button.get_global_rect().get_center())
	await wait_frames(2)
	check(menu.settings_panel.is_visible_in_tree(), "選項打開設定選單")
	await screenshot("04b_settings")
	await wait_frames(SETTLE_FRAMES)
	await click(menu.settings_panel.back_button.get_global_rect().get_center())
	await wait_frames(2)
	check(menu.resume_button.is_visible_in_tree(), "返回主選單")
	await tap_action(&"pause")
	await wait_frames(2)
	check(not menu.visible, "再按 Esc 繼續")
	await wait_seconds(0.3)
	check(_battle.run.elapsed > elapsed, "繼續後計時前進")
