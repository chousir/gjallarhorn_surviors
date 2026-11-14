extends AutoTestScenario
## chest_ui（WP3.2）：寶箱與局內道具（S1.6-01～04、SV-09～10、SV-14）。
## 1. 寶箱在畫面外：畫面邊緣有指向它的黃色箭頭（截圖）。
## 2. 寶箱在畫面內、地上有碎銀與磁鐵：箭頭消失（截圖）。
## 3. 碎銀不足時走進寶箱：提示「碎銀不足：需要 30」，不扣錢、不開箱（截圖）。
## 4. 碎銀足夠：寶箱介面（標題、花費 30、道具 0／5、三張「新！」卡），計時停止（截圖）；按 1 選第一張。
## 5. 道具欄滿 5 格再開箱：三張都是「+1」的升級卡（截圖）；滑鼠點第一張，該道具升到 Lv.2。
## 6. 撿到磁鐵：橫幅「磁鐵！魂晶與碎銀全數歸來」（截圖），遠處的魂晶與碎銀全部飛回來。
## 7. 不靠手動放置：在玩家旁邊生怪讓普攻打死，地上畫出碎銀並撿到；寶箱依計時自己出現在地上。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261120
const FILL_ITEMS: PackedStringArray = ["elx_crit", "bls_area", "dish_str", "elx_hp", "bls_wisdom"]
const SETTLE_FRAMES: int = 3

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = true
	Arena.run_loot = true
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_battle.chests.timer = 1e9
	# 這個情境只驗證道具：揮砍一開始就有神祇維達可抽，關掉神祇讓三張卡固定是道具（神祇卡在 gods_showcase）。
	_battle.god_table = {}
	_arena.debug_panel.set_invincible(true)
	check(_battle.loot_enabled, "正式遊玩開啟寶箱與碎銀")
	check_equal(_battle.inventory.count(), 0, "一開始沒有道具")
	await _marker()
	await _field()
	await _denied()
	await _open()
	await _full()
	await _magnet()
	await _real_drops()


func _player() -> Vector2:
	return _battle.motor.position


func _marker() -> void:
	var marker: ChestMarker = _arena.hud.chest_marker
	_battle.chests.place(_player() + Vector2(32.0, 6.0))
	await wait_frames(4)
	check(marker.showing, "寶箱在畫面外：顯示方向標記")
	var size: Vector2 = marker.get_rect().size
	check(marker.tip.x > size.x * 0.8, "標記在畫面右緣（x = %.0f／%.0f）" % [marker.tip.x, size.x])
	await screenshot("01_marker")
	_battle.chests.place(_player() + Vector2(-20.0, -30.0))
	await wait_frames(4)
	check(marker.showing and marker.tip.y < size.y * 0.2, "寶箱在左上方：標記在上緣（y = %.0f）" % marker.tip.y)


func _field() -> void:
	var marker: ChestMarker = _arena.hud.chest_marker
	_battle.chests.place(_player() + Vector2(3.5, 3.5))
	for k: int in 6:
		var angle: float = TAU * k / 6.0
		_battle.silver_pickups.drop(_player() + Vector2.from_angle(angle) * 6.5, 1.0)
	_battle.magnets.drop(_player() + Vector2(-6.0, 3.0), 1.0)
	await wait_frames(4)
	check(not marker.showing, "寶箱在畫面內：不顯示標記")
	check(_arena.loot_view.chest.visible, "寶箱畫在地上")
	check_equal(_arena.loot_view.silver_view.visible_count(0), 6, "畫出 6 顆碎銀")
	check_equal(_arena.loot_view.magnet_view.visible_count(0), 1, "畫出 1 個磁鐵")
	check(_arena.hud.silver_label.visible, "左上角顯示碎銀")
	check(
		_arena.hud.item_bar.count_label.text.contains("0"),
		"左上角道具列（%s）" % _arena.hud.item_bar.count_label.text
	)
	await screenshot("02_field")


func _denied() -> void:
	_battle.silver = 5.0
	_battle.chests.place(_player() + Vector2(0.6, 0.0))
	await wait_frames(3)
	var toast: Label = _arena.hud.toast_label
	check(toast.visible, "碎銀不足的提示")
	check(toast.text.contains("30"), "提示寫需要 30（%s）" % toast.text)
	check_equal(_battle.silver, 5.0, "沒有扣錢")
	check(not _battle.awaiting_draft(), "沒有開箱")
	check(_battle.chests.active, "寶箱還在")
	await screenshot("03_denied")


func _open() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	_battle.silver = 40.0
	_battle.chests.place(_player() + Vector2(0.6, 0.0))
	await wait_frames(3)
	check(panel.visible, "碎銀足夠：出現寶箱介面")
	check_equal(panel.title.text, tr("UI_CHEST_TITLE"), "標題「寶箱」")
	check(panel.bonus_label.text.contains("30"), "花費 30（%s）" % panel.bonus_label.text)
	check(panel.item_bar.visible and not panel.skill_bar.visible, "顯示道具列，不顯示技能欄")
	check(
		panel.item_bar.count_label.text == tr("UI_CHEST_SLOTS") % [0, 5],
		"道具 0／5（%s）" % panel.item_bar.count_label.text
	)
	check_equal(panel.cards.size(), 3, "三張卡")
	for texts: Dictionary in panel.card_texts:
		check_equal(str(texts["badge"]), tr("UI_CARD_NEW"), "新道具卡寫「新！」（%s）" % texts["name"])
		check(not str(texts["quality"]).is_empty(), "標示品質：%s" % texts["quality"])
		print("[chest_ui] %s｜%s｜%s" % [texts["name"], texts["body"], texts["quality"]])
	check_equal(_battle.silver, 10.0, "扣了 30")
	var elapsed: float = _battle.run.elapsed
	await wait_frames(10)
	check_equal(_battle.run.elapsed, elapsed, "選卡期間計時停止")
	await screenshot("04_chest")
	await wait_frames(SETTLE_FRAMES)
	var first: String = _battle.chest_cards[0].item_id
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(_battle.inventory.has_item(first), "按 1 取得 %s" % first)
	check(not panel.visible, "介面關閉")
	check(
		_arena.hud.item_bar.slots[0].text.contains(ItemText.name_of(first)),
		"左上角道具列第一格（%s）" % _arena.hud.item_bar.slots[0].text
	)
	check_equal(_battle.chests.price(), 57, "下一個寶箱 57")


func _full() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	for item_id: String in FILL_ITEMS:
		if not _battle.inventory.is_full() and not _battle.inventory.has_item(item_id):
			var data: Dictionary = GameData.run_items[item_id]
			_battle.add_item(item_id, float(data["min"]), 0)
	check_equal(_battle.inventory.count(), 5, "道具欄滿 5 格")
	_battle.silver = 100.0
	_battle.chests.place(_player() + Vector2(0.6, 0.0))
	await wait_frames(3)
	check(panel.visible, "再開一個寶箱")
	check(panel.bonus_label.text.contains("57"), "花費 57（%s）" % panel.bonus_label.text)
	for k: int in panel.card_texts.size():
		var texts: Dictionary = panel.card_texts[k]
		check(_battle.chest_cards[k].upgrade, "滿格只出升級（%s）" % texts["name"])
		check_equal(str(texts["badge"]), tr("UI_CARD_UPGRADE_BADGE"), "升級卡寫「+1」")
		check(str(texts["subtitle"]).contains("→"), "寫等級變化（%s）" % texts["subtitle"])
	await screenshot("05_full")
	await wait_frames(SETTLE_FRAMES)
	var chosen: String = _battle.chest_cards[0].item_id
	await click(panel.cards[0].get_global_rect().get_center())
	await wait_frames(3)
	check_equal(_battle.inventory.level_of(chosen), 2, "滑鼠點第一張：%s 升到 Lv.2" % chosen)
	check_equal(_battle.inventory.count(), 5, "仍是 5 格")


func _magnet() -> void:
	_battle.chests.timer = 1e9
	# 等前面的「碎銀不足」提示消失，截圖只有磁鐵橫幅。
	for k: int in 600:
		if not _arena.hud.toast_label.visible:
			break
		await wait_frames(1)
	check(not _arena.hud.toast_label.visible, "碎銀不足的提示會消失")
	for k: int in 8:
		var angle: float = TAU * k / 8.0
		_battle.pickups.drop(_player() + Vector2.from_angle(angle) * 18.0, 1.0)
		_battle.silver_pickups.drop(_player() + Vector2.from_angle(angle + 0.3) * 14.0, 1.0)
	var silver: float = _battle.silver
	_battle.magnets.drop(_player() + Vector2(0.2, 0.0), 1.0)
	await wait_frames(3)
	check(_arena.hud.banner_label.visible, "磁鐵橫幅")
	check_equal(_arena.hud.banner_label.text, tr("UI_MAGNET_BANNER"), "橫幅文字")
	await wait_frames(4)
	await screenshot("06_magnet")
	await wait_frames(120)
	check_equal(_battle.pickups.count, 0, "魂晶全部飛回來")
	check_equal(_battle.silver_pickups.count, 0, "碎銀全部飛回來")
	check(_battle.silver >= silver + 8.0, "撿到 8 碎銀（%.0f → %.0f）" % [silver, _battle.silver])


func _real_drops() -> void:
	_battle.draft_enabled = false
	var silver: float = _battle.silver
	var dropped: int = _battle.silver_pickups.total_dropped
	for k: int in 4:
		var angle: float = TAU * k / 4.0
		_battle.enemies.spawn(0, _player() + Vector2.from_angle(angle) * 1.6)
	var drawn: int = 0
	var kills: int = _battle.run.kills
	var start: float = _battle.run.elapsed
	# 用遊戲時間計時（揮砍是單體、約 0.8 秒一下，四隻要好幾秒）。
	while _battle.run.elapsed - start < 30.0:
		await wait_frames(1)
		drawn = maxi(drawn, _arena.loot_view.silver_view.visible_count(0))
		if _battle.run.kills >= kills + 4 and _battle.silver_pickups.count == 0:
			break
	check(_battle.run.kills >= kills + 4, "普攻打死 4 隻（%d）" % (_battle.run.kills - kills))
	check(_battle.silver_pickups.total_dropped >= dropped + 4, "打死 4 隻掉了 4 顆碎銀")
	check(drawn > 0, "掉落的碎銀有畫出來（最多 %d 顆）" % drawn)
	check(_battle.silver >= silver + 4.0, "撿到碎銀（%.0f → %.0f）" % [silver, _battle.silver])
	_battle.chests.timer = 0.3
	for k: int in 120:
		await wait_frames(1)
		if _battle.chests.active:
			break
	check(_battle.chests.active, "寶箱依計時自己出現")
	await wait_frames(2)
	check(_arena.loot_view.chest.visible, "寶箱畫在地上")
	var distance: float = _battle.chests.position.distance_to(_player())
	var config: Dictionary = GameData.get_balance_section("chests")
	check(
		(
			distance >= float(config["min_distance"]) - 0.5
			and distance <= float(config["max_distance"]) + 0.5
		),
		"出現在離玩家 %.1f 單位處" % distance
	)
