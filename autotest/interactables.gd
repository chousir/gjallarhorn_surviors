extends AutoTestScenario
## interactables：場地互動物件的管理器與命中路徑（SX-46、M-46）。圍攻潮、菁英小隊、號角、火盆、金袋侏儒、
## 時間表上的頭目、一般生成都關掉；玩家無敵。開局放好的物件（數量在地圖檔 spawn_count 內）→ 玩家走到最近的
## 可重生機關旁：灰盒柱子 → 打一下進入預備（閃紅、脹大、地上的警示圈）→ 倒數到了觸發、進入充能（半透明底座
## 與充能環；礦坑的噴發口留下持續區、玩家緩速）→ 單次型旁邊圍一群怪：對怪的普攻順路打到它，引爆、連鎖，
## 怪與玩家都被炸 → 資源物：普攻一下打碎、掉碎銀，撿局外碎銀袋 → 暫停（頭目對戰）時物件藏起來。
## --map=deeps：尼達維勒深淵。
## 截圖：物件、預備、充能、普攻打到、爆炸、資源物、打碎、暫停。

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
	# 照樣判定受傷（機關也炸玩家），但每一下之後補滿。
	_battle.test_invincible = true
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
	if not _props.effects.zone_centers.is_empty():
		check(_battle.player_statuses.active.has(PlayerStatuses.SLOW), "持續區裡玩家緩速")
	# 引怪去炸：單次型旁邊圍一圈怪，玩家隔著它對怪揮砍，順路打到；同一群的連鎖引爆。
	for index: int in _battle.enemies.count:
		_battle.enemies.despawn(index)
	_stand_near(keg)
	await wait_frames(3)
	_surround(keg)
	var kills: int = _battle.run.kills
	var blasts: int = _props.total_triggered
	var mob_hits: int = _props.effects.total_mob_hits
	_battle.combat_enabled = true
	if not await _wait_until(
		func() -> bool: return _props.states[keg] != MapInteractables.STATE_IDLE, "普攻順路打到單次型"
	):
		return
	await screenshot("04_basic_hits")
	await _wait_until(
		func() -> bool: return _props.states[keg] == MapInteractables.STATE_GONE, "引爆、消失"
	)
	await wait_seconds(0.08)
	await screenshot("05_blast")
	await wait_seconds(1.0)
	check(_props.total_triggered - blasts >= 2, "連鎖（引爆 %d 個）" % (_props.total_triggered - blasts))
	check(_props.effects.total_mob_hits > mob_hits, "炸到怪（%d 下）" % _props.effects.total_mob_hits)
	check(_props.effects.total_player_hits > 0, "站在半徑內的玩家也被炸（測試無敵不扣血）")
	print("[interactables] 擊殺 %d、引爆 %d" % [_battle.run.kills - kills, _props.total_triggered])
	if not await _check_crate():
		return
	_battle.combat_enabled = false
	_props.set_paused(true)
	await wait_seconds(0.3)
	var shown: int = 0
	for child: Node in _arena.interactable_view.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			shown += 1
	check_equal(shown, 0, "暫停時物件藏起來")
	await screenshot("08_paused")
	_props.set_paused(false)


func _check_crate() -> bool:
	# 資源物：射程內沒有怪時普攻自己打，1 下就碎，碎銀噴出來；另外放一袋局外碎銀看樣子。
	for index: int in _battle.enemies.count:
		_battle.enemies.despawn(index)
	_battle.combat_enabled = false
	var crate: int = _nearest_loot()
	if not check(crate >= 0, "有資源物"):
		return false
	_stand_near(crate)
	_props.loot.bags.drop(_battle.motor.position + Vector2(0.0, 4.5), 30.0)
	await wait_seconds(0.3)
	await screenshot("06_crate")
	var silver: float = _props.loot.silver_dropped
	_battle.combat_enabled = true
	if not await _wait_until(
		func() -> bool: return _props.states[crate] == MapInteractables.STATE_GONE, "普攻一下打碎"
	):
		return false
	await wait_seconds(0.1)
	await screenshot("07_smashed")
	check(_props.loot.silver_dropped > silver, "掉局內碎銀 %.0f" % (_props.loot.silver_dropped - silver))
	_battle.motor.position += Vector2(0.0, 3.0)
	await wait_seconds(0.8)
	check(_battle.run.home_silver >= 30, "撿到局外碎銀袋（%d）" % _battle.run.home_silver)
	return true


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
		if _props.type_loot[_props.types[k]] != 0 or not _props.is_live(k):
			continue
		if str(_props.spec(k).get("lifecycle", "")) != lifecycle:
			continue
		if lifecycle == MapInteractables.LIFE_ONE_SHOT and not _has_neighbour(k):
			continue
		var distance: float = _props.positions[k].distance_to(_battle.motor.position)
		if distance < best_distance:
			best = k
			best_distance = distance
	return best


## 效果半徑內有沒有同一種的（看得到連鎖）。
func _has_neighbour(k: int) -> bool:
	for other: int in _props.count():
		if (
			other != k
			and _props.types[other] == _props.types[k]
			and _props.positions[other].distance_to(_props.positions[k]) <= _props.effect_radius(k)
		):
			return true
	return false


## 站到物件旁 STAND_OFF 公尺（從物件往出生點的方向），鏡頭跟過去。
func _stand_near(k: int) -> void:
	var point: Vector2 = _props.positions[k]
	var away: Vector2 = (_battle.map.spawn - point).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	_battle.motor.position = point + away * (_props.body_radius(k) + STAND_OFF)
	_arena.camera.snap_to(_battle.motor.position)


## 在物件 k 背對玩家的一側放一群一般怪（離玩家遠一點，先走過來才進普攻射程）。
func _surround(k: int) -> void:
	var point: Vector2 = _props.positions[k]
	var away: Vector2 = (point - _battle.motor.position).normalized()
	var type_index: int = _battle.enemies.type_ids.find(
		str(GameData.get_map(_battle_map_id())["monsters"][0])
	)
	for n: int in 10:
		var side: Vector2 = away.orthogonal() * (float(n % 5) - 2.0) * 0.8
		_battle.enemies.spawn(type_index, point + away * (1.2 + 0.9 * float(n / 5)) + side)


func _battle_map_id() -> String:
	return Arena.map_override


func _nearest_loot() -> int:
	var best: int = -1
	var best_distance: float = INF
	for k: int in _props.count():
		if _props.type_loot[_props.types[k]] == 0 or not _props.is_live(k):
			continue
		var distance: float = _props.positions[k].distance_to(_battle.motor.position)
		if distance < best_distance:
			best = k
			best_distance = distance
	return best


func _wait_until(condition: Callable, label: String) -> bool:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	return check(condition.call(), label)
