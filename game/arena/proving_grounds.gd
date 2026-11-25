class_name ProvingGrounds
extends RefCounted
## 試煉場（SX-18）：拿來看怪物、頭目招式與自己的構築的地圖。地圖檔標 "proving_grounds": true。
## - 沒有波次、事件、菁英計時、寶箱、裝備與卡片、烤肉、寵物蛋、魂晶；結算不加經驗、不存檔、不算成就
##   （Arena 不呼叫 Session.settle_expedition）。怪不回收。
## - 怪物：資料裡的全部怪物（地圖檔不寫 monsters = 全部）與菁英版。頭目與災主經生成導演的 place_boss
##   生成，才會有招式；試煉場的災主被打倒也不會通關。
## - 測試無敵預設開（Battle.test_invincible），受傷照常顯示與統計。
## 設定（生成距離等）在地圖檔的 "proving"。全部是靜態函式，battle 只當參數傳進來。

const FLAG: String = "proving_grounds"
const CONFIG_KEY: String = "proving"
## 生成時沿著圓找空位：每次轉這個角度（弧度），最多試 PLACE_TRIES 次。
const PLACE_STEP: float = 0.35
const PLACE_TRIES: int = 18


static func is_proving(map_data: Dictionary) -> bool:
	return bool(map_data.get(FLAG, false))


## 地圖檔的試煉場設定（spawn_distance、max_spawn、max_attribute 等）。
static func config_of(map_data: Dictionary) -> Dictionary:
	var config: Variant = map_data.get(CONFIG_KEY, {})
	return config if config is Dictionary else {}


## 把一場戰鬥設成試煉場：關掉一切掉落、經驗、選卡與自動生成，建立只用來放頭目的生成導演。
## 要在 Arena 套用角色、建立掉落之後呼叫（這裡會把它們關掉）。
static func setup(battle: Battle, map_data: Dictionary, balance: Dictionary) -> void:
	battle.draft_enabled = false
	battle.loot_enabled = false
	battle.meat_enabled = false
	battle.gear_drops = null
	battle.pet_eggs = null
	battle.xp_enabled = false
	battle.test_invincible = bool(config_of(map_data).get("test_invincible", true))
	# 沒有緩和期（緩和期的怪物移速 ×0.6 會讓招式與走位看起來不對）。
	var tuned: Dictionary = balance.duplicate()
	var director_config: Variant = balance.get("director", {})
	tuned["director"] = (
		(director_config as Dictionary).merged({"grace_time": 0.0}, true)
		if director_config is Dictionary
		else {}
	)
	battle.director = SpawnDirector.new(battle, map_data, tuned)
	battle.director.spawning_enabled = false
	# 停用 EnemySpawner：不定時生成，也不把畫面外、走不近的怪搬走（木樁要留在原地）。
	battle.spawner.auto_spawn = false
	battle.spawner.enabled = false


## 在玩家周圍半徑 distance 的圓上平均放 amount 隻 monster_id（被障礙物擋住的位置沿圓找空位）。
## 頭目與災主經 place_boss（有招式；不會通關）。anchored = 靜止木樁。回傳放了幾隻。
static func spawn(
	battle: Battle, monster_id: String, amount: int, distance: float, anchored: bool
) -> int:
	var enemies: EnemyManager = battle.enemies
	var type_index: int = enemies.type_index_of(monster_id)
	if type_index < 0 or amount <= 0:
		return 0
	var radius: float = enemies.type_radius[type_index]
	var boss: bool = enemies.type_rank[type_index] >= EnemyManager.RANK_MINIBOSS
	var spawned: int = 0
	for k: int in amount:
		var at: Vector2 = free_spot(battle, TAU * float(k) / float(amount), distance, radius)
		if not at.is_finite():
			continue
		var index: int = EnemyManager.NONE
		if boss:
			var controller: BossController = battle.director.place_boss(battle, monster_id, at)
			if controller == null:
				continue
			controller.calamity = false
			index = controller.index_in(enemies)
		else:
			index = enemies.spawn(type_index, at)
		if index == EnemyManager.NONE:
			continue
		if anchored:
			enemies.statuses.anchor(index)
		spawned += 1
	return spawned


## 玩家周圍 distance、角度 angle 附近沒有被擋住的位置（夾在地圖內）；找不到時回傳 Vector2.INF。
static func free_spot(battle: Battle, angle: float, distance: float, radius: float) -> Vector2:
	for attempt: int in PLACE_TRIES:
		var turn: float = PLACE_STEP * ceilf(attempt * 0.5) * (1.0 if attempt % 2 == 0 else -1.0)
		var at: Vector2 = battle.map.clamp_to_bounds(
			battle.motor.position + Vector2.from_angle(angle + turn) * distance, radius
		)
		if not battle.map.overlaps_circle(at, radius):
			return at
	return Vector2.INF


## 清掉場上所有的怪、頭目、預警範圍與敵方投射物。
static func clear(battle: Battle) -> void:
	battle.enemies.clear()
	battle.director.bosses.clear()
	battle.hazards.clear()
	battle.hostile.clear()


## 技能列只放 skill_id 一個（空字串 = 不放），等級 level。回傳是否學會。
static func set_single_skill(battle: Battle, skill_id: String, level: int) -> bool:
	var owned: PackedStringArray = []
	for skill: SkillInstance in battle.skills.skills:
		owned.append(skill.id)
	for owned_id: String in owned:
		battle.skills.remove_skill(battle, owned_id)
	if skill_id.is_empty():
		return false
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill(skill_id))
	if skill == null:
		return false
	skill.level = maxi(1, level)
	return true


## 換成只有 god_id 這一位神祇（空字串 = 沒有）。轉化神祇：精煉 refine 層。一般神祇：每一層把每個
## 詞條以最大值加一次（refine 0 當作 1 層）。回傳是否成功。
static func set_god(battle: Battle, god_id: String, refine: int) -> bool:
	_remove_gods(battle)
	if god_id.is_empty():
		return false
	var data: Dictionary = battle.god_table.get(god_id, {})
	if RunBlessings.is_blessing(data):
		for layer: int in maxi(1, refine):
			for affix: Dictionary in RunBlessings.affixes_of(data):
				battle.blessings.add(data, str(affix["stat"]), float(affix.get("max", 0.0)))
		battle.blessings.apply_to(battle.stats.block, god_id)
		battle.refresh_stats()
		return true
	if not battle.add_god(god_id):
		return false
	battle.god.refine = clampi(refine, 0, max_refine())
	battle.god.on_attach(battle)
	return true


static func max_refine() -> int:
	return int(GameData.get_balance_section("gods").get("max_refine", 0))


## Base 等級（職業的最大 HP 成長）與本局等級（傷害與最大 HP 倍率）；設定後 HP 補滿。
static func set_levels(battle: Battle, base_level: int, run_level: int) -> void:
	battle.base_level = maxi(1, base_level)
	battle.run.level = maxi(1, run_level)
	battle.refresh_stats()
	battle.run.hp = battle.run.max_hp


static func _remove_gods(battle: Battle) -> void:
	if battle.god != null:
		var skill: SkillInstance = battle.skills.get_skill(battle.god.skill_id)
		if skill != null:
			skill.god = null
		battle.run.shield = 0.0
		battle.god = null
	for god_id: String in battle.blessings.order:
		battle.stats.block.remove_by_source(RunBlessings.SOURCE_PREFIX + god_id)
	battle.blessings = RunBlessings.new()
	battle.refresh_stats()
