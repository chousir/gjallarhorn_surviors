extends AutoTestScenario
## greed_gnome：逃竄金袋侏儒（SX-47、M-47.3）。圍攻潮、菁英小隊、號角、火盆、時間表上的頭目關掉；
## 玩家無敵、不攻擊（由情境直接打）。跳到第一隻的時間 → 在 16～20 公尺外的傳送門跳出來、公告、小地圖金袋、
## 金色格子血條 → 逃竄、沿路灑碎銀 → 打兩下（格子變暗）→ 第 25 秒開傳送門 → 再打三下打倒：局外碎銀
## 120 × Tier、2～3 件裝備、公告。第二段把時間撥到 30 秒，牠跳進門逃走（沒有獎勵）。
## --map=deeps：尼達維勒深淵。
## 截圖：現身、逃竄、打兩下、開門、打倒、逃走前一刻。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAPS: Dictionary[String, String] = {
	"ashen": "map_ashen_marches",
	"deeps": "map_nidavellir_deeps",
}
const WAIT_LIMIT: float = 20.0
## 兩下之間等的秒數（比受擊間隔長）。
const HIT_WAIT: float = 0.35

var _arena: Arena
var _battle: Battle
var _gnomes: GreedGnomes


func run() -> void:
	Arena.map_override = MAPS.get(get_arg("map", "ashen"), MAPS["ashen"])
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = true
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入地圖"):
		return
	_battle = _arena.battle
	_arena.debug_panel.set_invincible(true)
	_battle.combat_enabled = false
	var director: SpawnDirector = _battle.director
	var events: EventDirector = director.events
	director._boss_spawned.fill(true)
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_defense_at = INF
	events.clear_braziers()
	_gnomes = events.gnomes
	if not check(_gnomes.times.size() == 3, "排了三隻（%s）" % _gnomes.times):
		return
	director.elapsed = _gnomes.next_at - 0.1
	if not await _wait_until(func() -> bool: return _gnomes.active(), "侏儒出現"):
		return
	var index: int = _index()
	var distance: float = _battle.enemies.positions[index].distance_to(_battle.motor.position)
	check(distance > 15.0 and distance < 21.0, "在 16～20 公尺外出現（%.1f）" % distance)
	check(_kinds(director).has(GreedGnomes.KIND_APPEAR), "公告：侏儒現身")
	await wait_frames(4)
	var minimap: MinimapHud = _arena.hud.minimap
	minimap.collect_markers()
	check_equal(minimap.gnome_points.size(), 1, "小地圖有金袋")
	var marker: ChestMarker = _arena.hud.chest_marker
	print("[greed_gnome] 邊緣箭頭 %d 個" % marker.gnome_tips.size())
	var bar: GnomeBar = _arena.hud.event_hud.gnome_bar
	check(bar.visible and bar.segments == 5 and bar.filled == 5, "金色血條 5 格")
	check(_arena.gnome_portal_view.visible, "跳出來的傳送門")
	await screenshot("01_appear")
	# 走近到 5 公尺，看牠逃竄、沿路灑碎銀。
	var silver_before: int = _battle.silver_pickups.total_dropped
	var at: Vector2 = _battle.enemies.positions[_index()]
	_battle.motor.position = at + (_battle.motor.position - at).normalized() * 5.0
	var before: float = 5.0
	await wait_seconds(1.5)
	index = _index()
	var after: float = _battle.enemies.positions[index].distance_to(_battle.motor.position)
	check(after > before + 3.0, "逃竄（%.1f → %.1f 公尺）" % [before, after])
	check(_battle.silver_pickups.total_dropped > silver_before, "沿路灑碎銀")
	_follow()
	await wait_frames(2)
	await screenshot("02_fleeing")
	for k: int in 2:
		_battle.enemies.damage(_index(), 9999.0)
		await wait_seconds(HIT_WAIT)
	check_equal(bar.filled, 3, "打兩下剩 3 格")
	_follow()
	await wait_frames(2)
	await screenshot("03_two_hits")
	_gnomes.born_at = director.elapsed - float(_gnomes.config()["portal_at"]) - 0.05
	await wait_seconds(0.6)
	check_equal(_gnomes.phase, GreedGnomes.PHASE_PORTAL, "第 25 秒開傳送門")
	check(_arena.gnome_portal_view.visible, "傳送門看得到")
	_follow()
	await wait_frames(2)
	await screenshot("04_portal")
	var home_before: int = _battle.run.home_silver
	var on_field: int = _battle.drop_field.count()
	for k: int in 3:
		_battle.enemies.damage(_index(), 9999.0)
		await wait_seconds(HIT_WAIT)
	check(not _gnomes.active(), "五下打倒")
	check_equal(_gnomes.killed, 1, "算打倒")
	var home: int = (
		int(_gnomes.config()["reward_home_silver_per_tier"]) * _battle.gear_drops.top_tier()
	)
	check_equal(_battle.run.home_silver - home_before, home, "局外碎銀 120 × Tier")
	var gear: int = _battle.drop_field.count() - on_field
	check(gear >= 2 and gear <= 3, "掉 2～3 件（%d）" % gear)
	check(_kinds(director).has(GreedGnomes.KIND_KILLED), "公告：抓住侏儒")
	check(not bar.visible, "血條收起")
	await wait_frames(4)
	await screenshot("05_killed")
	# 第二隻：撥到 30 秒，牠跳進門逃走。
	director.elapsed = _gnomes.next_at - 0.1
	if not await _wait_until(func() -> bool: return _gnomes.active(), "第二隻出現"):
		return
	_gnomes.born_at = director.elapsed - float(_gnomes.config()["life"]) + 0.6
	_follow()
	await wait_frames(4)
	await screenshot("06_before_escape")
	var silver_home: int = _battle.run.home_silver
	if not await _wait_until(func() -> bool: return not _gnomes.active(), "第二隻消失"):
		return
	check_equal(_gnomes.escaped, 1, "算逃走")
	check_equal(_battle.run.home_silver, silver_home, "逃走沒有獎勵")
	check(_kinds(director).has(GreedGnomes.KIND_ESCAPED), "公告：侏儒逃走")


## 玩家搬到侏儒旁邊（截圖時入鏡）。
func _follow() -> void:
	var index: int = _index()
	if index != EnemyManager.NONE:
		_battle.motor.position = _battle.map.clamp_to_bounds(
			_battle.enemies.positions[index] + Vector2(-4.0, 3.0), 1.0
		)
		_arena.camera.snap_to(_battle.enemies.positions[index])


func _index() -> int:
	return _battle.enemies.index_of_uid(_gnomes.uid)


static func _kinds(director: SpawnDirector) -> PackedStringArray:
	var kinds: PackedStringArray = []
	for entry: Dictionary in director.history:
		kinds.append(str(entry["kind"]))
	return kinds


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
