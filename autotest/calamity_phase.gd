extends AutoTestScenario
## calamity_phase：灰燼原野跳到 11:30，讓場上先堆滿怪，等災主在 12:00 照時間表登場：
## 原本的怪全部留著（不清場）、超過上限時不補；清掉一般怪後同時上限、多為菁英、事件停止（SX-19）。
## 截圖：災主登場的那一刻；清掉一般怪後再過 10 秒（補回來的多為菁英）。玩家無敵、照常攻擊。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const START_TIME: float = 690.0
const WAIT_LIMIT: float = 60.0
## 超過上限時觀察有沒有補怪的秒數。
const OVER_WATCH: float = 3.0
const OVER_MARGIN: int = 3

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
	var before: int = 0
	var kills_before: int = 0
	while not director.calamity.active and waited < WAIT_LIMIT:
		before = _alive_non_boss()
		kills_before = _battle.run.kills
		await wait_frames(1)
		waited += get_process_delta_time()
	if not check(director.calamity.active, "災主登場 = 進入災主戰"):
		return
	var limit: int = director.calamity.max_alive
	var after: int = _alive_non_boss()
	var kills_between: int = _battle.run.kills - kills_before
	print("[calamity_phase] 登場前 %d 隻、登場後 %d 隻（這一幀擊殺 %d）" % [before, after, kills_between])
	check(after + kills_between >= before, "不清場：登場前 %d 隻、登場後 %d 隻" % [before, after])
	check(_counted() > limit, "原本的怪超過上限 %d（%d）" % [limit, _counted()])
	check(not director.events.warning_active and not director.events.defense_active, "事件停止")
	await screenshot("01_calamity_arrives")
	var over_spawn: bool = false
	waited = 0.0
	# 多留幾隻的餘裕：同一幀裡玩家先打倒幾隻、降到上限以下再補是合法的。
	while waited < OVER_WATCH and not over_spawn and _counted() > limit + OVER_MARGIN:
		var made: int = director.spawned_total + director.elites_spawned
		await wait_frames(1)
		waited += get_process_delta_time()
		over_spawn = director.spawned_total + director.elites_spawned != made
	check(not over_spawn, "超過上限的 %.1f 秒內沒有補怪" % waited)
	var killed: int = 0
	for index: int in _battle.enemies.count:
		var rank: int = _battle.enemies.type_rank[_battle.enemies.types[index]]
		if rank < EnemyManager.RANK_MINIBOSS and _battle.enemies.is_alive(index):
			_battle.enemies.damage(index, 1.0e9)
			killed += 1
	print("[calamity_phase] 清掉一般怪 %d 隻" % killed)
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
	print("[calamity_phase] 之後生成 菁英 %d、一般 %d" % [elites, normals])
	# 每隻各自擲 elite_share，樣本只有上限那幾隻；要求過半會常因抽樣誤判，所以門檻取四成。
	var made_total: int = elites + normals
	check(
		made_total > 0 and elites * 10 >= made_total * 4,
		"新生成的多為菁英（菁英 %d／%d，門檻 40%%）" % [elites, made_total]
	)
	await screenshot("02_after_10s")


## 災主以外還活著的怪（含頭目與災主的召喚物）。
## 活著的一般怪與菁英。金袋侏儒不算：災主登場時牠照規則直接離場。
func _alive_non_boss() -> int:
	var alive: int = 0
	for index: int in _battle.enemies.count:
		if (
			_battle.enemies.is_alive(index)
			and _battle.enemies.type_rank[_battle.enemies.types[index]] < EnemyManager.RANK_BOSS
			and _battle.enemies.uids[index] != _battle.director.events.gnomes.uid
		):
			alive += 1
	return alive


## 算在上限內的怪：災主與它的召喚物以外。
func _counted() -> int:
	return _battle.director.calamity.max_alive - _battle.director.calamity.room(_battle.enemies)
