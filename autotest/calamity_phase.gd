extends AutoTestScenario
## calamity_phase：灰燼原野跳到 11:30，讓場上先堆滿怪，等災主在 12:00 照時間表登場：
## 只留最近的上限隻數（頭目優先）、其餘消失；之後同時上限、多為菁英、事件停止（SX-19）。
## 截圖：災主登場的那一刻；打倒 20 隻後再過 10 秒（補回來的多為菁英）。玩家無敵、照常攻擊。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const START_TIME: float = 690.0
const WAIT_LIMIT: float = 60.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_battle = _arena.battle
	var director: SpawnDirector = _battle.director
	if not check(director != null and director.calamity.enabled(), "有生成導演、災主戰規則開啟"):
		return
	_arena.debug_panel.set_invincible(true)
	director.elapsed = START_TIME
	_battle.run.elapsed = START_TIME
	for k: int in director.boss_times().size() - 1:
		director._boss_spawned[k] = true
	var waited: float = 0.0
	while not director.calamity.active and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	if not check(director.calamity.active, "災主登場 = 進入災主戰"):
		return
	var limit: int = director.calamity.max_alive
	check(director.calamity.culled > 0, "登場時清掉 %d 隻" % director.calamity.culled)
	await wait_frames(2)
	check(_counted() <= limit, "清場後不超過 %d 隻（%d）" % [limit, _counted()])
	check(not director.events.warning_active and not director.events.defense_active, "事件停止")
	await screenshot("01_calamity_arrives")
	var killed: int = 0
	for index: int in _battle.enemies.count:
		var rank: int = _battle.enemies.type_rank[_battle.enemies.types[index]]
		if killed < 20 and rank < EnemyManager.RANK_MINIBOSS and _battle.enemies.is_alive(index):
			_battle.enemies.damage(index, 1.0e9)
			killed += 1
	var elites_before: int = director.elites_spawned
	var spawned_before: int = director.spawned_total
	var over: bool = false
	waited = 0.0
	while waited < 10.0:
		await wait_frames(1)
		waited += get_process_delta_time()
		over = over or _counted() > limit
	check(not over, "10 秒內一直不超過 %d 隻" % limit)
	var elites: int = director.elites_spawned - elites_before
	var normals: int = director.spawned_total - spawned_before
	print("[calamity_phase] 清掉 %d、之後生成 菁英 %d、一般 %d" % [director.calamity.culled, elites, normals])
	check(elites > normals, "新生成的多為菁英")
	await screenshot("02_after_10s")


## 算在上限內的怪：災主與它的召喚物以外。
func _counted() -> int:
	return _battle.director.calamity.max_alive - _battle.director.calamity.room(_battle.enemies)
