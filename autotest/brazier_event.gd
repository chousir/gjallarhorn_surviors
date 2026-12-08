extends AutoTestScenario
## brazier_event：536 火山黑日的古代火盆（SX-42）。跳到火盆出現的時間（圍攻潮、菁英小隊、號角、時間表上的頭目
## 關掉）：火盆放在移動方向前方 18～28 公尺，畫面外時邊緣有橘紅箭頭、小地圖有標記；22 公尺內天色漸暗、
## 玩家身上亮起燈 → 走進點燃圈累計 2 秒點燃 → 恢復光照、旁邊生一隻 HP ×1.5 的菁英。玩家無敵、照常攻擊。
## --map=deeps：尼達維勒深淵（室內：漸暗幅度另計，沿用原本的玩家光源）。
## 截圖：火盆出現、漸暗中、點燃後菁英出現、光照恢復。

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
	director.elapsed = events.next_brazier_at - 0.1
	_battle.run.elapsed = director.elapsed
	if not await _wait_until(func() -> bool: return events.brazier_points.size() > 0, "火盆出現"):
		return
	var point: Vector2 = events.brazier_points[0]
	var distance: float = point.distance_to(_battle.motor.position)
	print("[brazier_event] 火盆在 %.1f 公尺外" % distance)
	check(distance >= 18.0 - 0.5 and distance <= 28.0 + 0.5, "18～28 公尺（%.1f）" % distance)
	check(_arena.hud.event_hud.banner_text == tr("UI_EVENT_BRAZIER_APPEAR"), "橫幅：火盆出現")
	await wait_frames(6)
	var minimap: MinimapHud = _arena.hud.minimap
	minimap.collect_markers()
	check(minimap.brazier_points.size() == 1, "小地圖有火盆標記")
	var marker: ChestMarker = _arena.hud.chest_marker
	print("[brazier_event] 邊緣箭頭 %d 個" % marker.brazier_tips.size())
	await screenshot("01_brazier_appears")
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
	await wait_seconds(0.6)
	await screenshot("03_lit_elite")
	await wait_seconds(1.5)
	check(_arena.darkness < 0.05, "點燃後恢復光照（%.2f）" % _arena.darkness)
	check(absf(sun.light_energy - bright) < 0.01, "太陽亮度回到原本")
	await screenshot("04_restored")


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
