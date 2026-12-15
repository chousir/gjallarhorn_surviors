extends AutoTestScenario
## stress_600（效能關卡，06-acceptance.md 第 3 節）：600 隻怪 + 200 個投射物 + 傷害數字，
## 持續 60 秒，輸出平均 FPS、最低 FPS（最慢的一幀）、1% low，以及各管理器與顯示同步的耗時。
##
## 負載如何維持：
## - 怪物：每幀用 spawn_batch 補到 --enemies 隻（預設 600）。生成在畫面外的環帶，再湧向玩家。
## - 投射物：魔法師自己的普攻之外，情境每幀從玩家身上朝四周補發到 --projectiles 顆（預設 200）；
##   投射物打中就消失，所以會不斷產生命中、傷害數字、擊殺與魂晶。
## - 玩家沿著邊長 20 單位左右的正方形來回走（不受傷），流場持續重算，不是站著不動的最佳情況。
## 量測：
## - 先熱身 --warmup 秒（預設 3）再開始計時；截圖都在量測區間之外，不污染數據。
## - 垂直同步預設關閉（--vsync=on 可開），量的是實際的每幀成本而不是螢幕更新率。
## - 「最低 FPS」= 1 ÷ 量測區間內最慢的一幀；另外報告 1% low（最慢 1% 幀的平均）。
## - --statuses=on：每幀另外對 STATUS_PER_FRAME 隻隨機的怪施加燃燒與緩速（偶爾凍結、易傷），
##   燃燒只疊到滿層的前一層（量的是狀態本身的成本；疊滿爆燃一幀打死一片、連帶補怪，不是一般負載）；
##   量測異常狀態的成本。預設關閉，讓預設負載與 docs/reports/phase-01-perf.md 可比。
## - --skills=on：魔法師另外裝上 4 個常施放的技能（火矢、冰霜新星、連鎖閃電、英靈彈），量測技能與
##   施法光源（S1.2-06 的動態點光源）的成本。預設關閉。
## - --homing=on：補發的每顆投射物都追蹤一隻隨機的怪（魔力彈的追蹤設定：先直飛、越近轉得越快），
##   量測追蹤彈每幀轉向的成本上限。預設關閉。
## - --map=ashen：改用灰燼原野與它的正式一般怪（成群、包抄、飛行、遠程、水坑提速等行為），
##   補怪時各種平均抽；生成導演的生成、菁英、頭目、事件都停掉。預設是灰盒測試地圖與三種測試怪。
##   --map=deeps：同上，改用廢棄礦坑與它的一般怪（室內地圖）。大部分格子都「附近有牆」，
##   視線與碰撞的捷徑幾乎都失效，量的是室內地圖的成本。
##   礦坑裡畫面外走得到的生成點有限，一口氣死很多隻時補不回 600，所以這個模式的
##   負載檢查改看平均（≥ 目標的 95%），最少與平均都寫進 perf.json。
## - --fog=on：搭配 --map=ashen，一開始就在玩家繞行的正方形上放兩個不會結束的局部濃霧（FOG_PATCHES；
##   量霧的繪製與逐隻判定藏不藏的成本；預設照時間表，這個情境的 60 秒內不會出現）。
## - --puddles=off：搭配 --map=ashen，拿掉灰燼原野的水坑（邏輯與灰盒都拿掉），對照水坑自己的成本。
## - --hazards=off：關掉地圖危險（廢棄礦坑的礦車與落石；預設照地圖檔開著），對照地圖危險自己的成本。
## - --loot=on：開啟碎銀、磁鐵與烤肉的掉落（正式遊玩的設定；寶箱由菁英掉落，這裡沒有菁英），
##   量測拾取物多一倍的成本。預設關閉。
## - --talents=on：套用一組魔法師天賦（STRESS_TALENTS：依目標狀態增傷 M5 三種、碎冰、燎原、
##   貫穿魔彈），量測每一下命中多看目標狀態、燃燒擴散的成本；搭配 --statuses=on 才有狀態可看。
##   預設關閉。
## - --mob-skills=on：每種一般怪都帶上 MOB_SKILLS（衝撞、重擊、遠程射擊；原本就有的不重複），
##   量測技能分派、預警範圍與敵方投射物的成本。重擊改成打玩家的位置、在射程內就放，
##   預警範圍才會多到碰到上限（balance 的 enemies.cast_limit）。預設關閉。
## - --extra-count=N：搭配 --skills=on，每個技能與普攻各多 N 發投射物（夾到卡片的上限
##   caps.card_projectiles，0 = 不夾：正式遊玩最多拿得到的量）；
##   perf.json 多記同時存在的投射物最多幾顆、池子滿而丟掉幾顆。搭配 --projectiles=0 量技能自己的投射物。
## - --mob-vat=on｜all｜mob_<ID>：怪改用正式模型（EnemyVat；檢視模型要先複製進 assets/models/review）。
##   on = 有模型的種類才用，all = 沒有模型的借用 mob_draugr，寫 ID = 借用那一隻。預設關閉（灰盒）。
##   --mob-shadow=csm｜blob｜off：模型的陰影（太陽的即時陰影、貼地圓影、沒有；預設 csm）。
## - --yaw=度、--pitch=度：載入後把鏡頭轉到這個姿勢（距離維持預設，受依俯角的上限限制）。
##   邏輯視野跟著轉，正方形路線的方向鍵也相對鏡頭，所以繞行方向跟著轉。預設 yaw 0、預設俯角。
## 結果寫進 <輸出目錄>/perf.json，供 docs/reports/phase-01-perf.md 引用。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const ASHEN_MAP: String = "map_ashen_marches"
const DEEPS_MAP: String = "map_nidavellir_deeps"
const SEED: int = 20261113
const GATE_MIN_FPS: float = 45.0
const GATE_AVG_FPS: float = 60.0
const PROJECTILE_SPEED: float = 16.0
const PROJECTILE_RADIUS: float = 0.25
## 傷害隨戰鬥的數值尺度（基礎攻擊 74、怪物 HP ×3.7）同比放大，負載和最早的效能報告可比。
const PROJECTILE_DAMAGE: float = 14.8
const PROJECTILE_RANGE: float = 18.0
const PROJECTILE_SOURCE: String = "stress"
## 補發投射物時，相鄰兩顆的角度差（黃金角，方向分布均勻）。
const GOLDEN_ANGLE: float = 2.39996323
## 正方形路線：每一邊走幾秒、依序按哪個方向鍵。
const SIDE_SECONDS: float = 4.0
const ROUTE: Array[StringName] = [&"move_right", &"move_down", &"move_left", &"move_up"]
const LOW_PERCENT: float = 0.01
## perf.json 列出最慢的幾幀。
const WORST_FRAMES: int = 5
## --fog=on 的霧區：相對出生點的中心與半徑（玩家繞的正方形從出生點往右下，兩個霧區蓋住大半）。
const FOG_PATCHES: Array[Vector3] = [Vector3(5.0, 10.0, 9.0), Vector3(15.0, 10.0, 9.0)]
const STATUS_PER_FRAME: int = 15
const STATUS_DURATION: float = 3.0
## --homing=on 時補發的投射物用的追蹤設定（同 data/skills/mage/mg_basic.json）。
const HOMING_TURN_RATE: float = PI / 3.0
const HOMING_DELAY: float = 0.2
const HOMING_GAIN: float = 1.5
## --talents=on 的配點（不檢查加點規則，直接套用）。
const STRESS_TALENTS: Dictionary = {
	"tal_mg_chill": 4,
	"tal_mg_crack_ice": 3,
	"tal_mg_molten_core": 3,
	"tal_mg_shatter": 1,
	"tal_mg_wildfire": 1,
	"tal_mg_pierce": 3,
}
## --mob-skills=on 時每種一般怪加上的技能（data/monsters/abilities.json，可帶參數覆寫）。
const MOB_SKILLS: Array = ["charge", {"id": "slam", "target": "player", "range": 8.0}, "shoot"]
const STRESS_SKILLS: PackedStringArray = [
	"mg_fire_bolt", "mg_frost_nova", "mg_chain_lightning", "mg_einherjar_bolts"
]

var _arena: Arena
var _battle: Battle
var _enemy_target: int = 0
var _projectile_target: int = 0
var _shot_index: int = 0
var _frame_times: PackedFloat64Array = []
## 每幀的邏輯耗時（微秒；和 _frame_times 對齊），找最慢的幀是邏輯還是繪製。
var _frame_logic: PackedInt64Array = []
var _battle_sums: PackedFloat64Array = []
var _battle_max: PackedInt32Array = []
var _enemy_sums: PackedFloat64Array = []
var _enemy_max: PackedInt32Array = []
var _view_sums: PackedFloat64Array = []
var _view_max: PackedInt32Array = []
var _logic_max: int = 0
## 情境自己補怪與補投射物的耗時（微秒；不是遊戲的成本，分開報告）。
var _top_up_total: int = 0
var _top_up_max: int = 0
var _render_cpu_sum: float = 0.0
var _render_gpu_sum: float = 0.0
var _render_gpu_max: float = 0.0
var _min_enemies: int = 1 << 30
## 取樣到的怪物數總和（算平均用）。
var _enemy_samples: int = 0
var _min_projectiles: int = 1 << 30
var _max_numbers: int = 0
var _statuses_on: bool = false
var _status_rng: Rng = Rng.new(SEED)
var _max_statused: int = 0
var _skills_on: bool = false
var _homing_on: bool = false
var _max_lights: int = 0
var _ashen: bool = false
## --map=ashen／deeps 時的正式地圖 ID。
var _formal_map: String = ASHEN_MAP
var _loot_on: bool = false
var _talents_on: bool = false
## --map=ashen／deeps 時補怪用的種類（那張地圖檔 monsters 的一般怪）。
var _ashen_types: PackedInt32Array = []
var _max_silver: int = 0
var _mob_skills_on: bool = false
var _hazards_on: bool = true
var _max_hazards: int = 0
var _extra_count: int = 0
var _max_projectiles: int = 0
var _mob_vat: String = "off"
var _max_corpses: int = 0


func run() -> void:
	_enemy_target = get_arg("enemies", "600").to_int()
	_projectile_target = get_arg("projectiles", "200").to_int()
	var duration: float = get_arg("seconds", "60").to_float()
	var warmup: float = get_arg("warmup", "3").to_float()
	var vsync: bool = get_arg("vsync", "off") == "on"
	_statuses_on = get_arg("statuses", "off") == "on"
	_skills_on = get_arg("skills", "off") == "on"
	_extra_count = get_arg("extra-count", "0").to_int()
	_homing_on = get_arg("homing", "off") == "on"
	var map_arg: String = get_arg("map", "test")
	_ashen = map_arg == "ashen" or map_arg == "deeps"
	_formal_map = DEEPS_MAP if map_arg == "deeps" else ASHEN_MAP
	_loot_on = get_arg("loot", "off") == "on"
	_talents_on = get_arg("talents", "off") == "on"
	_mob_skills_on = get_arg("mob-skills", "off") == "on"
	_hazards_on = get_arg("hazards", "on") == "on"
	var fog_on: bool = get_arg("fog", "off") == "on"
	var puddles_on: bool = get_arg("puddles", "on") == "on"
	_mob_vat = get_arg("mob-vat", "off")
	EnemyVat.enabled = _mob_vat != "off"
	EnemyVat.fallback_id = {"on": "", "off": "", "all": "mob_draugr"}.get(_mob_vat, _mob_vat)
	EnemyVat.shadow_mode = get_arg("mob-shadow", EnemyVat.SHADOW_CSM)
	if _mob_skills_on:
		_give_mob_skills()
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	Arena.requested_class_id = "mage"
	# 這個情境不測升級三選一：升級不停下來選卡。
	Arena.level_up_draft = false
	Arena.run_loot = _loot_on
	Arena.run_meat = _loot_on
	Arena.map_override = _formal_map if _ashen else Arena.TEST_MAP_ID
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	var camera: FollowCamera = _arena.camera
	camera.set_pose(
		deg_to_rad(get_arg("yaw", "0").to_float()),
		get_arg("pitch", str(camera.pitch_deg)).to_float(),
		camera.user_distance
	)
	_arena.rng.seed = SEED
	_arena.battle.reseed_combat()
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	if fog_on and _battle.map_hazards != null and _battle.map_hazards.fog != null:
		var fog: FogPatches = _battle.map_hazards.fog
		var now: float = _battle.director.elapsed if _battle.director != null else 0.0
		for patch: Vector3 in FOG_PATCHES:
			var center: Vector2 = _battle.motor.position + Vector2(patch.x, patch.y)
			fog.add_patch(center, patch.z, now - fog.fade, INF)
	if not puddles_on and _battle.map_hazards != null:
		_battle.map_hazards.puddles = null
		_battle.enemies.puddles = null
		if _arena.puddle_view != null:
			_arena.puddle_view.visible = false
	if not _hazards_on:
		_battle.map_hazards = null
		_battle.enemies.puddles = null
		_battle.enemies.fog = null
		if _arena.cart_view != null:
			_arena.cart_view.visible = false
	if _battle.director != null:
		_battle.director.spawning_enabled = false
	if _ashen:
		for monster: Dictionary in GameData.map_monsters(_formal_map):
			var type_index: int = _battle.enemies.type_ids.find(str(monster.get("id", "")))
			if (
				type_index >= 0
				and _battle.enemies.type_rank[type_index] == EnemyManager.RANK_NORMAL
			):
				_ashen_types.append(type_index)
		var expected: int = (GameData.get_map(_formal_map).get("monsters", []) as Array).size()
		check(
			expected > 0 and _ashen_types.size() == expected,
			"%s 的一般怪都載入了（%d／%d）" % [_formal_map, _ashen_types.size(), expected]
		)
	if _talents_on:
		var tree: TalentTree = TalentTree.from_game_data("mage")
		_battle.apply_talents(
			TalentLoadout.build(
				tree, STRESS_TALENTS, _battle.stats.weapon_class, _battle.stats.has_shield
			),
			GameData.passives,
			tree.low_hp_threshold
		)
		check(_battle.hits.bonus_vs_chilled > 0.0, "天賦：依目標狀態增傷")
	if _skills_on:
		var cap_key: String = str(
			GameData.affixes.get(SkillInstance.AFFIX_PROJECTILES, {}).get("cap", "")
		)
		var cap: int = int(_battle.stats.caps.limit(cap_key))
		if cap > 0:
			_extra_count = mini(_extra_count, cap)
		for skill_id: String in STRESS_SKILLS:
			var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
			if skill != null and _extra_count > 0:
				skill.add_affix(SkillInstance.AFFIX_PROJECTILES, float(_extra_count))
		if _extra_count > 0:
			_battle.attack.add_affix(SkillInstance.AFFIX_PROJECTILES, float(_extra_count))
	var viewport_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	_reset_stats()
	# 熱身：先把怪補滿、讓怪群湧進畫面。
	var route_step: int = 0
	var side_elapsed: float = 0.0
	Input.action_press(ROUTE[0])
	var elapsed: float = 0.0
	while elapsed < warmup:
		await wait_frames(1)
		elapsed += get_process_delta_time()
		_top_up()
	await screenshot("01_load_start")
	await wait_frames(3)
	# 量測區間。
	var battle_start: float = _battle.run.elapsed
	elapsed = 0.0
	var last: int = Time.get_ticks_usec()
	while elapsed < duration:
		await wait_frames(1)
		var now: int = Time.get_ticks_usec()
		var frame: float = (now - last) / 1000000.0
		last = now
		elapsed += frame
		side_elapsed += frame
		if side_elapsed >= SIDE_SECONDS:
			# 直接改輸入狀態，不等幀，每一幀的量測都是單獨的一幀。
			side_elapsed = 0.0
			Input.action_release(ROUTE[route_step])
			route_step = (route_step + 1) % ROUTE.size()
			Input.action_press(ROUTE[route_step])
		# 先補滿再取樣：取樣到的數量就是下一步開始時的負載。
		var top_up_start: int = Time.get_ticks_usec()
		_top_up()
		var top_up_cost: int = Time.get_ticks_usec() - top_up_start
		_top_up_total += top_up_cost
		_top_up_max = maxi(_top_up_max, top_up_cost)
		_sample(frame, viewport_rid)
	Input.action_release(ROUTE[route_step])
	await screenshot("02_load_end")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	# 戰鬥真的一直在推進（例如沒有停在選卡畫面）：局內計時走了接近量測的時間。
	var advanced: float = _battle.run.elapsed - battle_start
	check(advanced >= duration * 0.9, "量測期間戰鬥持續推進（局內計時走了 %.1f 秒）" % advanced)
	_report(duration, vsync)


## 把怪物與投射物補到目標數量。
## 在載入戰鬥前改 GameData 的怪物清單（情境結束就關掉遊戲，不影響別的）。
func _give_mob_skills() -> void:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var ids: Dictionary = {}
	for monster: Dictionary in GameData.monsters:
		ids[str(monster.get("id", ""))] = true
	var patched: Array[Dictionary] = []
	for monster: Dictionary in GameData.monsters:
		if str(monster.get("rank", "normal")) != "normal":
			patched.append(monster)
			continue
		var owned: Array[String] = []
		for entry: Dictionary in monster.get("skills", []):
			owned.append(str(entry.get("id", "")))
		var extra: Array = []
		for skill: Variant in MOB_SKILLS:
			var skill_id: String = str(skill.get("id", "")) if skill is Dictionary else str(skill)
			if not owned.has(skill_id):
				extra.append(skill)
		patched.append(library.add_skills(monster, extra, ids))
	GameData.monsters = patched
	check(library.problems.is_empty(), "怪物技能都找得到：%s" % "; ".join(library.problems))


func _top_up() -> void:
	var missing: int = _enemy_target - _battle.enemies.count
	if missing > 0 and _ashen:
		_spawn_ashen(missing)
	elif missing > 0:
		_battle.spawner.spawn_batch(missing, _arena.view_frame())
	_max_silver = maxi(_max_silver, _battle.silver_pickups.count)
	if _statuses_on:
		_apply_statuses()
	var origin: Vector2 = _battle.motor.position
	while _battle.projectiles.count < _projectile_target:
		_shot_index += 1
		var direction: Vector2 = Vector2.from_angle(_shot_index * GOLDEN_ANGLE)
		if not _battle.projectiles.fire(
			origin,
			direction,
			PROJECTILE_SPEED,
			PROJECTILE_RADIUS,
			PROJECTILE_DAMAGE,
			PROJECTILE_RANGE,
			PROJECTILE_SOURCE
		):
			break
		if _homing_on and _battle.enemies.count > 0:
			var index: int = _status_rng.randi_range(0, _battle.enemies.count - 1)
			_battle.projectiles.set_last_homing(
				_battle.enemies.uids[index], HOMING_TURN_RATE, HOMING_DELAY, HOMING_GAIN
			)


## 灰燼原野的一般怪各種平均抽，生在畫面外的環帶（同 spawn_batch）。
func _spawn_ashen(amount: int) -> void:
	var view: ViewFrame = _arena.view_frame()
	for k: int in amount:
		var type_index: int = _ashen_types[_status_rng.randi_range(0, _ashen_types.size() - 1)]
		var point: Vector2 = _battle.spawner.pick_position(
			view, _battle.enemies.type_radius[type_index]
		)
		if not point.is_finite():
			continue
		if _battle.enemies.spawn(type_index, point) == EnemyManager.NONE:
			return


func _apply_statuses() -> void:
	var enemies: EnemyManager = _battle.enemies
	if enemies.count == 0:
		return
	var statuses: EnemyStatuses = enemies.statuses
	for k: int in STATUS_PER_FRAME:
		var index: int = _status_rng.randi_range(0, enemies.count - 1)
		var type_index: int = enemies.types[index]
		var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
		if statuses.dot_stacks[slot] < statuses.max_stacks - 1:
			statuses.apply_dot(
				index, EnemyStatuses.Dot.BURN, PROJECTILE_DAMAGE, STATUS_DURATION, PROJECTILE_SOURCE
			)
		statuses.apply_slow(index, type_index, 0.5, STATUS_DURATION)
		if k % 5 == 0:
			statuses.apply_freeze(index, type_index, 1.0)
			statuses.apply_vulnerable(index, 0.2, STATUS_DURATION)


## 最慢的 count 幀：[量測開始後第幾秒, 幀長 ms, 其中邏輯 ms]，由慢到快。
func _worst_frames(count: int) -> Array:
	var order: Array[int] = []
	for k: int in _frame_times.size():
		order.append(k)
	order.sort_custom(func(a: int, b: int) -> bool: return _frame_times[a] > _frame_times[b])
	var result: Array = []
	for k: int in order.slice(0, count):
		var at: float = 0.0
		for n: int in k:
			at += _frame_times[n]
		result.append([snappedf(at, 0.01), _frame_times[k] * 1000.0, _frame_logic[k] / 1000.0])
	return result


func _reset_stats() -> void:
	_battle_sums.resize(Battle.TIMING_COUNT)
	_battle_max.resize(Battle.TIMING_COUNT)
	_enemy_sums.resize(EnemyManager.TIMING_COUNT)
	_enemy_max.resize(EnemyManager.TIMING_COUNT)
	_view_sums.resize(Arena.VIEW_TIMING_COUNT)
	_view_max.resize(Arena.VIEW_TIMING_COUNT)


func _sample(frame: float, viewport_rid: RID) -> void:
	_frame_times.append(frame)
	var logic: int = 0
	for stage: int in Battle.TIMING_COUNT:
		var cost: int = _battle.timings[stage]
		_battle_sums[stage] += cost
		_battle_max[stage] = maxi(_battle_max[stage], cost)
		logic += cost
	for stage: int in EnemyManager.TIMING_COUNT:
		var cost: int = _battle.enemies.timings[stage]
		_enemy_sums[stage] += cost
		_enemy_max[stage] = maxi(_enemy_max[stage], cost)
	for stage: int in Arena.VIEW_TIMING_COUNT:
		var cost: int = _arena.view_timings[stage]
		_view_sums[stage] += cost
		_view_max[stage] = maxi(_view_max[stage], cost)
		logic += cost
	_logic_max = maxi(_logic_max, logic)
	_frame_logic.append(logic)
	_render_cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
	var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
	_render_gpu_sum += gpu
	_render_gpu_max = maxf(_render_gpu_max, gpu)
	_min_enemies = mini(_min_enemies, _battle.enemies.count)
	_enemy_samples += _battle.enemies.count
	_min_projectiles = mini(_min_projectiles, _battle.projectiles.count)
	_max_projectiles = maxi(_max_projectiles, _battle.projectiles.count)
	_max_numbers = maxi(_max_numbers, _battle.damage_numbers.active_count())
	var view: SkillView = _arena.get_node("%SkillView") as SkillView
	_max_lights = maxi(_max_lights, view.visible_counts()["lights"])
	_max_hazards = maxi(_max_hazards, _battle.hazards.hazards.size())
	var enemy_view: EnemyView = _arena.get_node("%Enemies") as EnemyView
	if enemy_view.vat != null:
		_max_corpses = maxi(_max_corpses, enemy_view.vat.corpse_count())
	if _statuses_on:
		var statused: int = 0
		for index: int in _battle.enemies.count:
			if _battle.enemies.statuses.flags[index] != 0:
				statused += 1
		_max_statused = maxi(_max_statused, statused)


func _report(duration: float, vsync: bool) -> void:
	var frames: int = _frame_times.size()
	if not check(frames > 0, "有量測到幀"):
		return
	var total: float = 0.0
	var worst: float = 0.0
	for frame: float in _frame_times:
		total += frame
		worst = maxf(worst, frame)
	var sorted: PackedFloat64Array = _frame_times.duplicate()
	sorted.sort()
	var low_count: int = maxi(1, int(frames * LOW_PERCENT))
	var low_sum: float = 0.0
	for k: int in low_count:
		low_sum += sorted[frames - 1 - k]
	var avg_fps: float = frames / total
	var min_fps: float = 1.0 / worst
	var low_fps: float = low_count / low_sum
	var p99_ms: float = sorted[mini(frames - 1, int(frames * 0.99))] * 1000.0
	var result: Dictionary = {
		"enemies_target": _enemy_target,
		"projectiles_target": _projectile_target,
		"seconds": duration,
		"vsync": vsync,
		"statuses": _statuses_on,
		"skills": _skills_on,
		"homing": _homing_on,
		"map": _formal_map if _ashen else "map_test_arena",
		"camera_yaw_deg": rad_to_deg(_arena.camera.yaw),
		"camera_pitch_deg": _arena.camera.pitch_deg,
		"camera_distance": _arena.camera.distance,
		"loot": _loot_on,
		"map_hazards": _battle.map_hazards != null,
		"fog_patches": _arena.fog_view != null and _arena.fog_view.shown_count() > 0,
		"puddles": _battle.map_hazards != null and _battle.map_hazards.puddles != null,
		"talents": _talents_on,
		"mob_skills": _mob_skills_on,
		"mob_vat": _mob_vat,
		"mob_shadow": EnemyVat.shadow_mode,
		"max_corpses": _max_corpses,
		"max_hazards": _max_hazards,
		"hazards_resolved": _battle.hazards.total_resolved,
		"max_silver_pickups": _max_silver,
		"hostile_fired": _battle.hostile.total_fired,
		"max_cast_lights": _max_lights,
		"max_enemies_with_status": _max_statused,
		"dot_ticks": _battle.enemies.statuses.total_dot_ticks,
		"frames": frames,
		"avg_fps": avg_fps,
		"min_fps": min_fps,
		"worst_frame_ms": worst * 1000.0,
		"worst_frames": _worst_frames(WORST_FRAMES),
		"one_percent_low_fps": low_fps,
		"p99_frame_ms": p99_ms,
		"min_enemies": _min_enemies,
		"avg_enemies": float(_enemy_samples) / maxi(1, _frame_times.size()),
		"min_projectiles": _min_projectiles,
		"max_projectiles": _max_projectiles,
		"projectile_capacity": _battle.projectiles.capacity,
		"projectiles_dropped": _battle.projectiles.total_dropped,
		"extra_count": _extra_count,
		"max_damage_numbers": _max_numbers,
		"kills": _battle.run.kills,
		"projectile_hits": _battle.projectiles.total_hits,
		"pickups_alive": _battle.pickups.count,
		"pickups_merged": _battle.pickups.total_merged,
		"flow_builds": _battle.enemies.flow.build_count,
		"logic_max_ms": _logic_max / 1000.0,
		"harness_top_up_avg_ms": _top_up_total / 1000.0 / maxi(1, _frame_times.size()),
		"harness_top_up_max_ms": _top_up_max / 1000.0,
		"harness_pick_failures": _battle.spawner.pick_failures,
		"render_cpu_avg_ms": _render_cpu_sum / frames,
		"render_gpu_avg_ms": _render_gpu_sum / frames,
		"render_gpu_max_ms": _render_gpu_max,
		"battle_avg_ms": _averages(_battle_sums, frames, Battle.TIMING_LABELS),
		"battle_max_ms": _maxima(_battle_max, Battle.TIMING_LABELS),
		"enemy_avg_ms": _averages(_enemy_sums, frames, ["流場", "成對處理", "逐隻移動", "重建雜湊格"]),
		"enemy_max_ms": _maxima(_enemy_max, ["流場", "成對處理", "逐隻移動", "重建雜湊格"]),
		"view_avg_ms": _averages(_view_sums, frames, Arena.VIEW_TIMING_LABELS),
		"view_max_ms": _maxima(_view_max, Arena.VIEW_TIMING_LABELS),
	}
	var file: FileAccess = FileAccess.open(output_dir.path_join("perf.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
	print("[stress_600] %s" % JSON.stringify(result, "  "))
	print(
		(
			"[stress_600] %d 隻怪 + %d 個投射物、%.0f 秒、%d 幀：平均 %.1f FPS、最低 %.1f FPS（最慢 %.1f ms）、1%% low %.1f FPS"
			% [
				_enemy_target,
				_projectile_target,
				duration,
				frames,
				avg_fps,
				min_fps,
				worst * 1000.0,
				low_fps
			]
		)
	)
	check(not _battle.is_over(), "量測期間玩家沒有死亡（戰鬥一直在推進）")
	if _formal_map == DEEPS_MAP and _ashen:
		var average: float = float(_enemy_samples) / maxi(1, _frame_times.size())
		check(
			average >= _enemy_target * 0.95,
			"礦坑：怪物數平均 %.0f 隻 ≥ 目標的 95%%（最少 %d 隻）" % [average, _min_enemies]
		)
	else:
		check(_min_enemies >= _enemy_target - 10, "怪物數一直維持在目標附近（最少 %d 隻）" % _min_enemies)
	check(_min_projectiles >= _projectile_target - 10, "投射物數一直維持在目標附近（最少 %d 顆）" % _min_projectiles)
	check(_max_numbers > 0, "有傷害數字（同時最多 %d 個）" % _max_numbers)
	check(avg_fps >= GATE_AVG_FPS, "關卡：平均 FPS ≥ %.0f（%.1f）" % [GATE_AVG_FPS, avg_fps])
	check(
		min_fps >= GATE_MIN_FPS,
		"關卡：最低 FPS ≥ %.0f（%.1f，最慢的一幀 %.1f ms）" % [GATE_MIN_FPS, min_fps, worst * 1000.0]
	)


static func _averages(
	sums: PackedFloat64Array, frames: int, labels: PackedStringArray
) -> Dictionary:
	var result: Dictionary = {}
	for stage: int in sums.size():
		result[labels[stage]] = snappedf(sums[stage] / frames / 1000.0, 0.001)
	return result


static func _maxima(values: PackedInt32Array, labels: PackedStringArray) -> Dictionary:
	var result: Dictionary = {}
	for stage: int in values.size():
		result[labels[stage]] = snappedf(values[stage] / 1000.0, 0.001)
	return result
