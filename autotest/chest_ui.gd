extends AutoTestScenario
## chest_ui：寶箱與局內道具（S1.6-01～04、SV-09～10、SV-14、D-13）。
## 1. 四個寶箱都在畫面外：畫面邊緣有三個黃色箭頭，指向最近的三個（截圖）。
## 2. 三個寶箱在畫面內、地上有碎銀與磁鐵：箭頭消失（截圖）。
## 3. 碎銀不足時走進寶箱：提示「碎銀不足：需要 30」，不扣錢、不開箱（截圖）。
## 4. 碎銀足夠：寶箱介面（標題、花費 30、道具 0／n、三張「新！」卡），計時停止（截圖）；按 1 選第一張。
## 5. 道具欄滿格再開箱：三張都是「+1」的升級卡（截圖）；滑鼠點第一張，該道具升到 Lv.2。
## 6. 撿到磁鐵：橫幅「磁鐵！魂晶與碎銀全數歸來」（截圖），遠處的魂晶與碎銀全部飛回來。
## 7. 不靠手動放置：在玩家旁邊生怪讓普攻打死，地上畫出碎銀並撿到。
## 8. 菁英：由生成器生在畫面外，走進畫面（比旁邊同種的一般怪大、有黃色外框；截圖）；普攻打死後
##    寶箱掉在牠死的地方（截圖）；有錢之後走上去就打開。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261120
const FILL_ITEMS: PackedStringArray = ["elx_crit", "bls_area", "dish_str", "elx_hp", "bls_wisdom"]
const SETTLE_FRAMES: int = 3
## 畫面外的四個寶箱（相對玩家）：右、上、下各一個，最遠的那個在更右邊（不該有箭頭）。
const OFFSCREEN_CHESTS: Array[Vector2] = [
	Vector2(32.0, 6.0), Vector2(-8.0, -30.0), Vector2(6.0, 34.0), Vector2(70.0, -10.0)
]
const FIELD_CHESTS: Array[Vector2] = [Vector2(3.5, 3.5), Vector2(-6.0, -3.0), Vector2(-0.5, -6.0)]
## 菁英走到離玩家多近時截圖、最多等多久（遊戲時間）。
const ELITE_SHOT_DISTANCE: float = 6.0
const ELITE_WALK_LIMIT: float = 40.0
const ELITE_KILL_LIMIT: float = 60.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = true
	Arena.run_loot = true
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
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
	await _elite()


func _player() -> Vector2:
	return _battle.motor.position


func _marker() -> void:
	var marker: ChestMarker = _arena.hud.chest_marker
	for offset: Vector2 in OFFSCREEN_CHESTS:
		_battle.chests.place(_player() + offset)
	await wait_frames(4)
	check_equal(_battle.chests.count(), 4, "場上四個寶箱")
	check(marker.showing, "寶箱在畫面外：顯示方向標記")
	check_equal(marker.tips.size(), ChestMarker.MAX_MARKERS, "四個都在畫面外，只畫最近的三個箭頭")
	var size: Vector2 = marker.get_rect().size
	var right: int = 0
	var top: int = 0
	var bottom: int = 0
	for tip: Vector2 in marker.tips:
		right += 1 if tip.x > size.x * 0.8 else 0
		top += 1 if tip.y < size.y * 0.2 else 0
		bottom += 1 if tip.y > size.y * 0.8 else 0
	check_equal([right, top, bottom], [1, 1, 1], "右緣、上緣、下緣各一個箭頭（%s）" % marker.tips)
	check(
		marker.tip.y < size.y * 0.2 or marker.tip.y > size.y * 0.8,
		"最近的寶箱排第一個（上或下，y = %.0f）" % marker.tip.y
	)
	await screenshot("01_markers")
	_battle.chests.clear()
	await wait_frames(3)
	check(not marker.showing, "寶箱都拿掉後沒有箭頭")


func _field() -> void:
	var marker: ChestMarker = _arena.hud.chest_marker
	for offset: Vector2 in FIELD_CHESTS:
		_battle.chests.place(_player() + offset)
	for k: int in 6:
		var angle: float = TAU * k / 6.0
		_battle.silver_pickups.drop(_player() + Vector2.from_angle(angle) * 6.5, 1.0)
	_battle.magnets.drop(_player() + Vector2(-6.0, 3.0), 1.0)
	await wait_frames(4)
	check(not marker.showing, "寶箱在畫面內：不顯示標記")
	check_equal(_arena.loot_view.visible_chests(), 3, "三個寶箱都畫在地上")
	check_equal(_arena.loot_view.silver_view.visible_count(0), 6, "畫出 6 顆碎銀")
	check_equal(_arena.loot_view.magnet_view.visible_count(0), 1, "畫出 1 個磁鐵")
	check(_arena.hud.silver_label.visible, "上方顯示碎銀")
	check(
		_arena.hud.item_bar.count_label.text.contains("0"),
		"下方道具列（%s）" % _arena.hud.item_bar.count_label.text
	)
	await screenshot("02_field")
	_battle.chests.clear()


func _denied() -> void:
	_battle.silver = 5.0
	_battle.chests.place(_player() + Vector2(0.6, 0.0))
	await wait_frames(3)
	var toast: Label = _arena.hud.toast_label
	check(toast.visible, "碎銀不足的提示")
	check(toast.text.contains("30"), "提示寫需要 30（%s）" % toast.text)
	check_equal(_battle.silver, 5.0, "沒有扣錢")
	check(not _battle.awaiting_draft(), "沒有開箱")
	check_equal(_battle.chests.count(), 1, "寶箱還在")
	await screenshot("03_denied")
	_battle.chests.clear()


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
		panel.item_bar.count_label.text == tr("UI_CHEST_SLOTS") % [0, _battle.inventory.max_slots],
		"道具 0／n（%s）" % panel.item_bar.count_label.text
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
		"下方道具列第一格（%s）" % _arena.hud.item_bar.slots[0].text
	)
	check_equal(_battle.chests.price(), 57, "下一個寶箱 57")


func _full() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	for item_id: String in FILL_ITEMS:
		if not _battle.inventory.is_full() and not _battle.inventory.has_item(item_id):
			var data: Dictionary = GameData.run_items[item_id]
			_battle.add_item(item_id, float(data["min"]), 0)
	check_equal(_battle.inventory.count(), _battle.inventory.max_slots, "道具欄滿格")
	_battle.silver = 100.0
	_battle.chests.clear()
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
	check_equal(_battle.inventory.count(), _battle.inventory.max_slots, "仍是滿格")


func _magnet() -> void:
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
	var grunt: int = _battle.enemies.type_index_of("mob_test_grunt")
	for k: int in 4:
		var angle: float = TAU * k / 4.0
		_battle.enemies.spawn(grunt, _player() + Vector2.from_angle(angle) * 1.6)
	var drawn: int = 0
	var kills: int = _battle.run.kills
	var start: float = _battle.run.elapsed
	# 用遊戲時間計時（揮砍是單體，四隻要好幾秒）。
	while _battle.run.elapsed - start < 30.0:
		await wait_frames(1)
		drawn = maxi(drawn, _arena.loot_view.silver_view.visible_count(0))
		if _battle.run.kills >= kills + 4 and _battle.silver_pickups.count == 0:
			break
	check(_battle.run.kills >= kills + 4, "普攻打死 4 隻（%d）" % (_battle.run.kills - kills))
	check(_battle.silver_pickups.total_dropped >= dropped + 4, "打死 4 隻掉了 4 顆碎銀")
	check(drawn > 0, "掉落的碎銀有畫出來（最多 %d 顆）" % drawn)
	check(_battle.silver >= silver + 4.0, "撿到碎銀（%.0f → %.0f）" % [silver, _battle.silver])


func _elite() -> void:
	var enemies: EnemyManager = _battle.enemies
	_battle.chests.clear()
	_battle.silver = 0.0
	_battle.combat_enabled = false
	enemies.clear()
	var view: Rect2 = _arena.camera.view_bounds()
	var index: int = _battle.spawner.spawn_elite(_arena.view_frame())
	if not check(index != EnemyManager.NONE, "生成器生出一隻菁英"):
		return
	var type_index: int = enemies.types[index]
	var uid: int = enemies.uids[index]
	var spawn_point: Vector2 = enemies.positions[index]
	var base: int = enemies.type_index_of(str(_battle.roster[type_index][EliteRoster.KEY_BASE]))
	check_equal(enemies.type_rank[type_index], EnemyManager.RANK_ELITE, "牠的階級是菁英")
	check(not view.has_point(spawn_point), "生在畫面外（%s）" % spawn_point)
	print("[chest_ui] 菁英：%s，生在 %s" % [enemies.type_ids[type_index], spawn_point])
	# 旁邊放兩隻同種的一般怪當對照。
	var side: Vector2 = (spawn_point - _player()).normalized().orthogonal()
	enemies.spawn(base, spawn_point + side * 2.5)
	enemies.spawn(base, spawn_point - side * 2.5)
	var start: float = _battle.run.elapsed
	while _battle.run.elapsed - start < ELITE_WALK_LIMIT:
		await wait_frames(1)
		var current: int = enemies.index_of_uid(uid)
		if current == EnemyManager.NONE:
			break
		if enemies.positions[current].distance_to(_player()) <= ELITE_SHOT_DISTANCE:
			break
	var walking: int = enemies.index_of_uid(uid)
	if not check(walking != EnemyManager.NONE, "菁英還活著"):
		return
	check(
		enemies.positions[walking].distance_to(_player()) <= ELITE_SHOT_DISTANCE,
		"菁英自己走進畫面（%.1f 秒）" % (_battle.run.elapsed - start)
	)
	var enemy_view: EnemyView = _arena.get_node("%Enemies") as EnemyView
	check_equal(enemy_view.visible_count(type_index), 1, "畫出一隻菁英")
	check_equal(enemy_view.visible_count(base), 2, "和兩隻同種的一般怪")
	check_equal(_battle.chests.count(), 0, "還沒有寶箱")
	await screenshot("07_elite")
	await wait_frames(SETTLE_FRAMES)
	# 打死牠：寶箱掉在牠死的地方。
	_battle.combat_enabled = true
	var last: Vector2 = enemies.positions[walking]
	start = _battle.run.elapsed
	while _battle.run.elapsed - start < ELITE_KILL_LIMIT:
		var current: int = enemies.index_of_uid(uid)
		if current == EnemyManager.NONE:
			break
		last = enemies.positions[current]
		await wait_frames(1)
	check(
		enemies.index_of_uid(uid) == EnemyManager.NONE,
		"普攻打死菁英（%.1f 秒）" % (_battle.run.elapsed - start)
	)
	check_equal(_battle.chests.count(), 1, "掉了一個寶箱")
	if _battle.chests.count() == 0:
		return
	var chest: Vector2 = _battle.chests.positions[0]
	check(chest.distance_to(last) < 1.0, "寶箱在牠死的地方（相距 %.2f）" % chest.distance_to(last))
	await wait_frames(3)
	check_equal(_arena.loot_view.visible_chests(), 1, "寶箱畫在地上")
	check(not _battle.awaiting_draft(), "沒有錢，不會自己打開")
	await screenshot("08_elite_chest")
	await wait_frames(SETTLE_FRAMES)
	# 有錢之後走上去就打開（價格照已開啟數遞增）。
	var price: int = _battle.chests.price()
	_battle.silver = float(price)
	_battle.motor.position = chest
	await wait_frames(3)
	var panel: LevelUpPanel = _arena.hud.level_up
	check(panel.visible, "走上寶箱：打開")
	check(
		panel.bonus_label.text.contains(str(price)), "花費 %d（%s）" % [price, panel.bonus_label.text]
	)
	check_equal(_battle.chests.count(), 0, "場上的寶箱沒了")
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(not panel.visible, "選完卡繼續")
