extends AutoTestScenario
## interactables：場地互動物件的管理器與命中路徑（SX-46、M-46）。圍攻潮、菁英小隊、號角、火盆、金袋侏儒、
## 時間表上的頭目、一般生成都關掉；玩家無敵。開局放好的物件（數量在地圖檔 spawn_count 內）→ 玩家走到最近的
## 可重生機關旁：灰盒柱子 → 打一下進入預備（閃紅、脹大、地上的警示圈）→ 倒數到了觸發、進入充能（半透明底座
## 與充能環）→ 單次型的旁邊站著、射程內沒有怪：普攻改打它，兩下觸發後消失 → 暫停（頭目對戰）時物件藏起來。
## --map=deeps：尼達維勒深淵。
## 截圖：物件、預備、充能、普攻打物件、暫停。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAPS: Dictionary[String, String] = {
	"ashen": "map_ashen_marches",
	"deeps": "map_nidavellir_deeps",
}
const WAIT_LIMIT: float = 10.0
const STAND_OFF: float = 1.6

var _arena: Arena
var _battle: Battle
var _props: MapInteractables


func run() -> void:
	var map_id: String = MAPS.get(get_arg("map", "ashen"), MAPS["ashen"])
	Arena.map_override = map_id
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入地圖"):
		return
	_battle = _arena.battle
	_arena.debug_panel.set_invincible(true)
	var director: SpawnDirector = _battle.director
	var events: EventDirector = director.events
	director._boss_spawned.fill(true)
	director.spawning_enabled = false
	director.next_elite_at = INF
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_defense_at = INF
	events.clear_braziers()
	events.clear_gnomes()
	for index: int in _battle.enemies.count:
		_battle.enemies.despawn(index)
	_props = _battle.interactables
	if not check(_props != null, "有場地互動物件"):
		return
	_check_counts(map_id)
	check(_arena.interactable_view != null, "有灰盒外觀")
	var vent: int = _nearest(MapInteractables.LIFE_RESPAWN)
	var keg: int = _nearest(MapInteractables.LIFE_ONE_SHOT)
	if not check(vent >= 0 and keg >= 0, "兩種都有"):
		return
	_battle.combat_enabled = false
	_stand_near(vent)
	await wait_seconds(0.5)
	await screenshot("01_props")
	_props.strike(vent, "scenario_a")
	check_equal(_props.states[vent], MapInteractables.STATE_ARMED, "打一下進入預備")
	await wait_seconds(0.15)
	await screenshot("02_armed")
	if not await _wait_until(
		func() -> bool: return _props.states[vent] == MapInteractables.STATE_CHARGING, "倒數到了觸發、充能"
	):
		return
	check_equal(_props.total_triggered, 1, "觸發一次")
	await wait_seconds(1.0)
	await screenshot("03_charging")
	# 普攻：射程內沒有怪時改打物件（兩下觸發，單次型消失）。
	_stand_near(keg)
	_battle.combat_enabled = true
	if not await _wait_until(
		func() -> bool: return _props.states[keg] == MapInteractables.STATE_ARMED, "普攻打到單次型"
	):
		return
	await screenshot("04_basic_hits")
	if not await _wait_until(
		func() -> bool: return _props.states[keg] == MapInteractables.STATE_GONE, "第二下觸發、消失"
	):
		return
	check(_battle.attack.attack_count >= 1, "普攻出手（%d 次）" % _battle.attack.attack_count)
	_battle.combat_enabled = false
	_props.set_paused(true)
	await wait_seconds(0.3)
	var shown: int = 0
	for child: Node in _arena.interactable_view.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			shown += 1
	check_equal(shown, 0, "暫停時物件藏起來")
	await screenshot("05_paused")
	_props.set_paused(false)


func _check_counts(map_id: String) -> void:
	var entries: Array = GameData.get_map(map_id).get(MapInteractables.KEY_SECTION, [])
	var per_type: PackedInt32Array = []
	per_type.resize(entries.size())
	for k: int in _props.count():
		per_type[_props.types[k]] += 1
	for type: int in entries.size():
		var bounds: Array = (entries[type] as Dictionary).get("spawn_count", [0, 0])
		check(
			per_type[type] >= int(bounds[0]) and per_type[type] <= int(bounds[1]),
			"%s 的數量 %d 在 %s 內" % [_props.type_ids[type], per_type[type], bounds]
		)


func _nearest(lifecycle: String) -> int:
	var best: int = -1
	var best_distance: float = INF
	for k: int in _props.count():
		if str(_props.spec(k).get("lifecycle", "")) != lifecycle or not _props.is_live(k):
			continue
		var distance: float = _props.positions[k].distance_to(_battle.motor.position)
		if distance < best_distance:
			best = k
			best_distance = distance
	return best


## 站到物件旁 STAND_OFF 公尺（從物件往出生點的方向），鏡頭跟過去。
func _stand_near(k: int) -> void:
	var point: Vector2 = _props.positions[k]
	var away: Vector2 = (_battle.map.spawn - point).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	_battle.motor.position = point + away * (_props.body_radius(k) + STAND_OFF)
	_arena.camera.snap_to(_battle.motor.position)


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
