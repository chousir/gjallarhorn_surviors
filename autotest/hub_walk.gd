extends AutoTestScenario
## hub_walk（S1.4-05、SV-01）：選角「進入」→ 主城 → 點地走到統領 → 互動提示 → Space 開選圖介面 →
## Esc 關閉 → 鍵盤走到行商 → 行商視窗（買賣的細節在 trader_sell）
## → 鐵匠視窗（精煉的細節在 smith_refine）→ 史官視窗（細節在 skald_ui）→ 馴獸師視窗（細節在 pet_ui）
## → 走開提示消失
## → 視窗開著時不能移動 → C 角色面板 →
## 右上的按鈕 → Esc 選項選單 → X 回選角畫面 → 再進入 → 統領「出發」→ 遠征（角色的職業、預設的地圖）。
## 統領的視窗是選圖介面（選圖、難度與結算的細節在 expedition_flow）。
## C 開啟角色面板（配點的細節在 character_panel）。
## 鏡頭（SX-34）：主城也能旋轉與縮放；站在主城的角落轉幾個姿勢（俯角 40／70、拉到最遠），照到的地面
## 都在延伸地面內；yaw 90° 時按上往 −X 走（WASD 相對鏡頭）；設定的上下反轉在選單關閉後套用到鏡頭。
## 存檔放在 user://autotest_save/hub_walk，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/hub_walk"
const SETTLE_FRAMES: int = 3
const NAME: String = "芙蕾雅測試"
const SILVER: int = 1234
const MARKS: int = 56
## 點地或鍵盤走到目的地的時間上限（秒）。
const WALK_TIMEOUT: float = 10.0
## 主城角落要檢查的鏡頭姿勢：[yaw 度, 俯角]（使用者距離拉到最遠）。
const CORNER_POSES: Array[Vector2] = [
	Vector2(0.0, 40.0), Vector2(90.0, 40.0), Vector2(180.0, 70.0), Vector2(270.0, 40.0)
]
const MOVE_SECONDS: float = 0.4

var _hub: Hub


func run() -> void:
	# 統領出發時用選圖介面的地圖，不用情境預設的測試地圖。
	Arena.map_override = ""
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var front: FrontEnd = get_tree().current_scene as FrontEnd
	if not check(front != null, "主場景是 FrontEnd"):
		return
	var profile: Dictionary = {
		"name": NAME,
		"class_id": "mage",
		"gender": "female",
		"appearance": {"hair": 2, "hair_color": "a8331f", "outfit_color": "8a4fc4"},
	}
	var created: Dictionary = SaveManager.repository().create_character(profile)
	check(not created.is_empty(), "建立測試角色")
	SaveManager.account()["silver"] = SILVER
	SaveManager.account()["marks"] = MARKS
	SaveManager.save_account()
	if not await _enter_from_select(front):
		return
	await _spawn()
	await _camera_poses()
	await _talk_to_marshal()
	await _trader_by_keyboard()
	await _modal_blocks_movement()
	await _shortcuts()
	await _switch_character()


## 選角畫面「進入」→ 主城。
func _enter_from_select(front: FrontEnd) -> bool:
	front.show_select()
	await wait_frames(SETTLE_FRAMES)
	await _click(front.select_screen.enter_button)
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	return check(_hub != null, "進入 → 主城")


func _spawn() -> void:
	check_equal(str(Session.character.get("name", "")), NAME, "Session 記住角色")
	check_equal(_hub.hud.name_label.text, NAME, "左上角色名")
	check(_hub.hud.level_label.text.contains(tr("CLASS_MAGE_NAME")), "左上職業")
	check(_hub.hud.level_label.text.contains("Base Lv.1"), "左上 Base 等級")
	check(_hub.hud.currency_label.text.contains(str(SILVER)), "左上碎銀")
	check(_hub.hud.currency_label.text.contains(str(MARKS)), "左上盟約印記")
	check_equal(_hub.hud.plate_label.text, tr("HUB_GJALLARHOLD_NAME"), "上方地名")
	check_equal(_hub.layout.npc_count(), 5, "5 位 NPC")
	check_equal(_hub.nameplates.size(), 5, "5 個名牌")
	check_equal(_hub.reach_index, -1, "出生點不在 NPC 旁")
	check(not _hub.hud.prompt_panel.visible, "出生點沒有互動提示")
	check_equal(_hub.player_avatar.hair_part_count(), 2, "主城的玩家用角色的髮型（女性第 3 種）")
	await wait_seconds(0.3)
	await screenshot("01_hub_spawn")


## 主城的鏡頭：可以操作；四個角落各轉幾個姿勢，照到的地面都在延伸地面內；yaw 90° 時按上往 −X 走。
## 做完回到出生點、鏡頭重設。
func _camera_poses() -> void:
	var camera: FollowCamera = _hub.camera
	var start: Vector2 = _hub.motor.position
	await wait_frames(2)
	check(camera.controls_enabled, "主城（沒有視窗時）可以操作鏡頭")
	var bounds: Rect2 = _hub.layout.map.bounds
	var ground: Rect2 = bounds.grow(Hub.GROUND_PADDING)
	var corners: Array[Vector2] = [
		bounds.position,
		Vector2(bounds.end.x, bounds.position.y),
		bounds.end,
		Vector2(bounds.position.x, bounds.end.y)
	]
	var worst: float = INF
	for corner: Vector2 in corners:
		camera.snap_to(corner)
		for pose: Vector2 in CORNER_POSES:
			camera.set_pose(deg_to_rad(pose.x), pose.y, camera.distance_range().y)
			var view: Rect2 = camera.view_bounds()
			worst = minf(worst, _inset(ground, view))
			check(
				ground.encloses(view),
				(
					"主城角落 %s、yaw %.0f°、%.0f°、%.1f 公尺：照到的地面 %s 在延伸地面 %s 內"
					% [corner, pose.x, camera.pitch_deg, camera.distance, view, ground]
				)
			)
	print("[hub_walk] 鏡頭照到的地面離延伸地面邊緣最近 %.1f 公尺" % worst)
	camera.set_pose(deg_to_rad(90.0), 40.0, camera.distance_range().y)
	_hub.motor.position = bounds.end - Vector2.ONE
	camera.snap_to(_hub.motor.position)
	await wait_frames(2)
	await screenshot("01b_hub_corner_yaw90")
	_hub.motor.position = start
	camera.snap_to(start)
	await wait_frames(2)
	await press_action(&"move_up")
	await wait_seconds(MOVE_SECONDS)
	await release_action(&"move_up")
	await wait_frames(2)
	var moved: Vector2 = _hub.motor.position - start
	check(
		moved.x < -0.5 and absf(moved.y) < absf(moved.x) * 0.05, "yaw 90° 時按上往 −X 走（移動 %s）" % moved
	)
	_hub.motor.position = start
	camera.reset_view()
	camera.snap_to(start)
	await wait_frames(2)


## view 的每一邊離 outer 對應邊的距離取最小（負數 = 超出）。
static func _inset(outer: Rect2, view: Rect2) -> float:
	return minf(
		minf(view.position.x - outer.position.x, outer.end.x - view.end.x),
		minf(view.position.y - outer.position.y, outer.end.y - view.end.y)
	)


## 點地走到統領前方 → 提示 → Space 開選圖介面（放開空白鍵後仍開著）→ Esc 關閉。
func _talk_to_marshal() -> void:
	var marshal: int = _hub.layout.npc_index("npc_marshal")
	var target: Vector2 = _hub.layout.npc_front(marshal, 1.4)
	await click(_hub.ground_to_screen(target))
	await wait_frames(2)
	check(_hub.motor.has_destination(), "點地 → 開始走")
	await _wait_until_stopped()
	check_equal(_hub.reach_index, marshal, "走到統領旁邊")
	check(_hub.hud.prompt_panel.visible, "互動提示出現")
	check(_hub.hud.prompt_label.text.contains(tr("NPC_MARSHAL_NAME")), "提示寫統領的名字")
	check(_hub.hud.prompt_label.text.contains(tr("UI_HUB_KEY_SPACE")), "提示寫空白鍵")
	check_equal(_hub.nameplates[marshal].modulate, Hub.NAMEPLATE_ACTIVE_COLOR, "統領的名牌變金色")
	await screenshot("02_prompt_marshal")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var panel: ExpeditionPanel = _hub.hud.expedition
	check(panel.visible, "Space → 開啟統領的選圖介面")
	check(not _hub.hud.dialog.visible, "不是一般的功能視窗")
	check_equal(panel.catalog.map_id(panel.selected), "map_ashen_marches", "預設選灰燼原野")
	check(not panel.depart_button.disabled, "可以出發")
	check(not _hub.hud.prompt_panel.visible, "視窗開著時提示隱藏")
	await screenshot("03_marshal_expedition")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉選圖介面")
	check(not _hub.hud.menu.visible, "Esc 只關視窗、沒有打開選項選單")
	check(_hub.hud.prompt_panel.visible, "關閉後提示回來")


## 鍵盤走到行商（先往下、再往右）→ Space → 行商視窗 → 點關閉；鐵匠前 Space → 鐵匠視窗 → 點關閉；
## 史官前 Space → 史官視窗 → 點關閉；馴獸師前 Space → 寵物視窗 → 點關閉 → 走開後提示消失。
func _trader_by_keyboard() -> void:
	var trader: int = _hub.layout.npc_index("npc_trader")
	var goal: Vector2 = _hub.layout.npc_positions[trader]
	await _walk_axis(&"move_down", goal.y, false)
	await _walk_axis(&"move_right", goal.x - 1.6, true)
	check_equal(_hub.reach_index, trader, "鍵盤走到行商旁邊")
	check(_hub.hud.prompt_label.text.contains(tr("NPC_TRADER_NAME")), "提示換成行商")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var shop: TraderPanel = _hub.hud.trader
	check(shop.visible and not _hub.hud.dialog.visible, "行商 → 買賣視窗（WP5.5）")
	await _click(shop.close_button)
	check(not shop.visible, "點關閉 → 行商視窗關閉")
	var smith: int = _hub.layout.npc_index("npc_smith")
	_hub.motor.position = _hub.layout.npc_front(smith, 1.4)
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hub.reach_index, smith, "站到鐵匠前面")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var forge: SmithPanel = _hub.hud.smith
	check(forge.visible and not _hub.hud.dialog.visible, "鐵匠 → 精煉視窗（WP5.6）")
	await _click(forge.close_button)
	check(not forge.visible, "點關閉 → 鐵匠視窗關閉")
	var skald: int = _hub.layout.npc_index("npc_skald")
	_hub.motor.position = _hub.layout.npc_front(skald, 1.4)
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hub.reach_index, skald, "站到史官前面")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var archive: SkaldPanel = _hub.hud.skald
	check(archive.visible and not _hub.hud.dialog.visible, "史官 → 成就與特權視窗（WP6.1）")
	await _click(archive.close_button)
	check(not archive.visible, "點關閉 → 史官視窗關閉")
	var beastmaster: int = _hub.layout.npc_index("npc_beastmaster")
	_hub.motor.position = _hub.layout.npc_front(beastmaster, 1.4)
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hub.reach_index, beastmaster, "站到馴獸師前面")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var kennel: BeastmasterPanel = _hub.hud.beastmaster
	check(kennel.visible and not _hub.hud.dialog.visible, "馴獸師 → 寵物視窗（WP6.2）")
	await screenshot("04_beastmaster")
	await _click(kennel.close_button)
	check(not kennel.visible, "點關閉 → 馴獸師視窗關閉")
	await _hold(&"move_down", 1.2)
	check_equal(_hub.reach_index, -1, "走開後沒有可以交談的 NPC")
	check(not _hub.hud.prompt_panel.visible, "走開後提示消失")
	check_equal(_hub.nameplates[beastmaster].modulate, Hub.NAMEPLATE_COLOR, "馴獸師的名牌變回白色")


## 視窗開著時按方向鍵不會移動。
func _modal_blocks_movement() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	check(panel.visible, "C → 角色面板")
	var before: Vector2 = _hub.motor.position
	await _hold(&"move_up", 0.4)
	check(_hub.motor.position.distance_to(before) < 0.001, "視窗開著時不能移動")
	check(panel.title_label.text.contains(NAME), "角色面板的標題有角色名")
	check_equal(panel.current_tab, CharacterPanel.TAB_STATUS, "預設在狀態頁")
	await screenshot("05_character_panel")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉角色面板")


## 右上的快捷按鈕與 Esc 選項選單。
func _shortcuts() -> void:
	await _click(_hub.hud.character_button)
	check(_hub.hud.character_panel.visible, "右上「角色」按鈕 → 角色面板")
	await _click(_hub.hud.character_panel.close_button)
	check(not _hub.hud.character_panel.visible, "點關閉 → 角色面板關閉")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	var menu: HubMenu = _hub.hud.menu
	check(menu.visible, "Esc → 選項選單")
	await screenshot("06_options_menu")
	await _click(menu.settings_button)
	check(menu.settings_panel.visible, "選項 → 設定")
	menu.settings_panel.set_camera_flag(FollowCamera.SETTING_INVERT_PITCH, true)
	await screenshot("06b_settings_camera")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not menu.settings_panel.visible, "Esc 先關設定")
	var camera: FollowCamera = _hub.camera
	var pitch: float = camera.pitch_deg
	camera.orbit(Vector2(0.0, -4.0))
	check(camera.pitch_deg > pitch, "設定關閉後套用上下反轉：往上拖俯角變大")
	menu.settings_panel.set_camera_flag(FollowCamera.SETTING_INVERT_PITCH, false)
	camera.apply_settings(SaveManager.account()["settings"])
	camera.reset_view()
	check(menu.visible, "設定關閉後回到選項選單")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not menu.visible, "再按 Esc 關閉選項選單")
	await _click(_hub.hud.options_button)
	check(menu.visible, "右上「選項」按鈕 → 選項選單")
	await _click(menu.resume_button)
	check(not menu.visible, "繼續 → 關閉")


## X → 選角畫面（選中剛才的角色）→ 進入 → 統領「出發」→ 遠征。
func _switch_character() -> void:
	await tap_action(&"switch_character")
	await wait_frames(10)
	var front: FrontEnd = get_tree().current_scene as FrontEnd
	if not check(front != null, "X → 回到主場景"):
		return
	check(front.select_screen.visible, "直接顯示選角畫面")
	check(not Session.has_character(), "切換角色時登出")
	check_equal(str(front.select_screen.selected_character().get("name", "")), NAME, "選中剛才的角色")
	await wait_seconds(0.3)
	await screenshot("07_switch_to_select")
	if not await _enter_from_select(front):
		return
	var marshal: int = _hub.layout.npc_index("npc_marshal")
	_hub.motor.position = _hub.layout.npc_front(marshal, 1.4)
	await wait_frames(SETTLE_FRAMES)
	check(_hub.talk(), "統領在範圍內可以交談")
	await wait_frames(SETTLE_FRAMES)
	check(_hub.hud.expedition.visible, "統領 → 選圖介面")
	await _click(_hub.hud.expedition.depart_button)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	check_equal(arena.battle.class_id, "mage", "以角色的職業出發")
	check_equal(arena.map_id, "map_ashen_marches", "選圖介面的地圖")
	check_equal(Arena.requested_map_id, "", "指定的地圖用過就清掉")
	await wait_seconds(0.5)
	await screenshot("08_arena_from_hub")


## 按住方向鍵直到這個軸到達 goal（positive = 往正方向）或超時。
func _walk_axis(action: StringName, goal: float, along_x: bool) -> void:
	var direction: float = 1.0 if action in [&"move_down", &"move_right"] else -1.0
	var deadline: int = Time.get_ticks_msec() + int(WALK_TIMEOUT * 1000.0)
	await press_action(action)
	while Time.get_ticks_msec() < deadline:
		var value: float = _hub.motor.position.x if along_x else _hub.motor.position.y
		if (goal - value) * direction <= 0.0:
			break
		await wait_frames(1)
	await release_action(action)
	await wait_frames(SETTLE_FRAMES)


func _hold(action: StringName, seconds: float) -> void:
	await press_action(action)
	await wait_seconds(seconds)
	await release_action(action)
	await wait_frames(SETTLE_FRAMES)


func _wait_until_stopped() -> void:
	var deadline: int = Time.get_ticks_msec() + int(WALK_TIMEOUT * 1000.0)
	while _hub.motor.has_destination() and Time.get_ticks_msec() < deadline:
		await wait_frames(1)
	await wait_frames(SETTLE_FRAMES)


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
