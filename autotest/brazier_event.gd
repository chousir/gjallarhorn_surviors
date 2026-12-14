extends AutoTestScenario
## brazier_event：536 火山黑日的古代火盆（SX-42、M-47.2）。圍攻潮、菁英小隊、號角、時間表上的頭目關掉：
## 開局全圖放 6 座，小地圖與畫面邊緣是綠色標記；22 公尺內天色漸暗、玩家身上亮起燈 → 走進點燃圈累計 2 秒
## 點燃 → 恢復光照、旁邊生一隻頭上有火冠的菁英（HP ×2.2），其他火盆鎖住（標記轉暗）→ 打倒牠：必掉一樣、
## 直升 2 級、那座的標記移除。玩家無敵、照常攻擊。
## --map=deeps：尼達維勒深淵（室內：漸暗幅度另計，沿用原本的玩家光源）。
## 截圖：開局的火盆與標記、漸暗中、點燃後的火冠菁英、打倒菁英後。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAPS: Dictionary[String, String] = {
	"ashen": "map_ashen_marches",
	"deeps": "map_nidavellir_deeps",
}
const WAIT_LIMIT: float = 20.0

var _arena: Arena
var _battle: Battle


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
	if _arena.dressing == null or _arena.dressing.player_light == null:
		_arena.set_ambience("noon", "clear")
	var director: SpawnDirector = _battle.director
	var events: EventDirector = director.events
	director._boss_spawned.fill(true)
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_defense_at = INF
	var sun: DirectionalLight3D = _arena.get_node("Sun")
	var bright: float = sun.light_energy
	var count: int = int(events.brazier_config().get("count", 0))
	if not await _wait_until(func() -> bool: return events.brazier_points.size() > 0, "火盆放好"):
		return
	check_equal(events.brazier_points.size(), count, "開局放滿")
	print("[brazier_event] 最近的間距 %.1f 公尺" % BrazierLayout.min_gap(events.brazier_points))
	check(_kinds(director).has(EventDirector.KIND_BRAZIER_APPEAR), "公告：火盆散落各地")
	var point: Vector2 = _nearest(events.brazier_points, _battle.motor.position)
	var k: int = events.brazier_points.find(point)
	await wait_frames(6)
	var minimap: MinimapHud = _arena.hud.minimap
	minimap.collect_markers()
	check_equal(minimap.brazier_points.size(), count, "小地圖有每一座的標記")
	check(not minimap.brazier_dim.has(1), "還沒鎖住：都是亮綠")
	var marker: ChestMarker = _arena.hud.chest_marker
	check(marker.brazier_tips.size() > 0, "畫面邊緣有綠色箭頭（%d 個）" % marker.brazier_tips.size())
	await screenshot("01_braziers_at_start")
	# 走到火盆 15 公尺處（22 公尺內）等它暗下來。
	_battle.motor.position = point + (_battle.motor.position - point).normalized() * 15.0
	await wait_seconds(2.5)
	check(_arena.darkness > 0.95, "22 公尺內天色變暗（%.2f）" % _arena.darkness)
	check(sun.light_energy < bright * 0.6, "太陽變暗（%.2f → %.2f）" % [bright, sun.light_energy])
	await screenshot("02_darkened")
	var elites: int = director.elites_spawned
	_battle.motor.position = point + Vector2(1.5, 0.0)
	if not await _wait_until(func() -> bool: return events.braziers_lit > 0, "站 2 秒點燃"):
		return
	check(director.elites_spawned == elites + 1, "點燃後生一隻菁英")
	check(events.brazier_elites == 1, "火盆的菁英")
	check(events.braziers_locked(), "菁英活著時其他火盆鎖住")
	# 截圖與檢查期間不打牠（最後由情境直接打倒）。
	_battle.combat_enabled = false
	await wait_seconds(0.6)
	var enemy_view: EnemyView = _arena.get_node("%Enemies") as EnemyView
	check(enemy_view != null and enemy_view.crown_index != EnemyManager.NONE, "菁英頭上有火冠")
	var elite: int = _battle.enemies.index_of_uid(events.brazier_elite_uid)
	if elite != EnemyManager.NONE:
		_battle.motor.position = _battle.enemies.positions[elite] + Vector2(-4.0, 3.0)
	await wait_seconds(0.3)
	minimap.collect_markers()
	check(not minimap.brazier_dim.has(0), "鎖住後標記都轉暗")
	await screenshot("03_lit_elite_crown")
	await wait_seconds(1.5)
	check(_arena.darkness < 0.05, "點燃後恢復光照（%.2f）" % _arena.darkness)
	check(absf(sun.light_energy - bright) < 0.01, "太陽亮度回到原本")
	var level: int = _battle.run.level
	var on_field: int = _battle.drop_field.count()
	elite = _battle.enemies.index_of_uid(events.brazier_elite_uid)
	if not check(elite != EnemyManager.NONE, "火盆菁英還在"):
		return
	_battle.enemies.hp[elite] = 0.0
	if not await _wait_until(func() -> bool: return events.braziers_cleared > 0, "打倒火盆菁英"):
		return
	var levels: int = int(events.brazier_config().get("instant_levels", 0))
	check_equal(_battle.run.level, level + levels, "直升 2 級")
	check_equal(_battle.drop_field.count(), on_field + 1, "必掉一樣")
	check(not events.brazier_marked(k), "那座的標記移除")
	await wait_seconds(0.5)
	minimap.collect_markers()
	check_equal(minimap.brazier_points.size(), count - 1, "小地圖少一座")
	check(not minimap.brazier_dim.has(1), "解鎖：其他的回到亮綠")
	await screenshot("04_elite_cleared")


static func _kinds(director: SpawnDirector) -> PackedStringArray:
	var kinds: PackedStringArray = []
	for entry: Dictionary in director.history:
		kinds.append(str(entry["kind"]))
	return kinds


static func _nearest(points: PackedVector2Array, at: Vector2) -> Vector2:
	var best: Vector2 = points[0]
	for point: Vector2 in points:
		if point.distance_squared_to(at) < best.distance_squared_to(at):
			best = point
	return best


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
