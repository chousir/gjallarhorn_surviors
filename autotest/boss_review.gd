extends AutoTestScenario
## boss_review（頭目／災主獨立骨架與紅圈預警同步驗收情境）：
## 在灰燼原野固定晴朗正午光照下，驗證 BossView 載入 Skeleton3D + AnimationPlayer、
## 隱藏灰盒膠囊、為所有攻擊片段注入 on_attack_windup／on_hitbox_enable／on_hitbox_disable
## Method Call Track、驗證死亡末幀貼地，並於實時 BossController 戰鬥中捕捉紅圈預警與出招同步截圖。
## 體型照 data/monsters 的 height。參數：--boss=<頭目 ID>、--boss-id=<借用哪一隻的模型>、--time=、--weather=。
## 檢視模型不進版控，要先複製進 assets/models/review（docs/design/08-asset-pipeline.md 第 7 節）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const DEFAULT_BOSS_ID: String = "mini_pyre_ravager"
const DEFAULT_TIME: String = "noon"
const DEFAULT_WEATHER: String = "clear"
const WAIT_LIMIT_SEC: float = 12.0
## 死亡片段播完後多久拍照（秒；屍體停留 BossView.DEATH_HOLD_SEC 之後才沉下去）。
const DEATH_SHOT_DELAY: float = 0.6
## 每個攻擊片段要有的事件（BossView 寫入）。
const EVENTS: PackedStringArray = ["on_attack_windup", "on_hitbox_enable", "on_hitbox_disable"]

var _arena: Arena
var _boss_view: BossView
var _enemy_view: EnemyView
var _close_camera: Camera3D


func run() -> void:
	var boss_id: String = get_arg("boss", DEFAULT_BOSS_ID)
	var asset_id: String = get_arg("boss-id", boss_id)
	var found: bool = not MonsterModels.dir_of(asset_id, MonsterModels.BOSS_META).is_empty()
	if not check(found, "找得到頭目骨架資產：%s" % asset_id):
		return
	BossView.enabled = true
	BossView.fallback_id = asset_id
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "mage"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_boss_view = _arena.models.boss_view
	_enemy_view = _arena.get_node("%Enemies") as EnemyView
	_arena.spawner.enabled = false
	if _arena.battle.director != null:
		_arena.battle.director.spawning_enabled = false
	_arena.battle.combat_enabled = false
	# 關掉戰鬥之前的那幾幀，普攻可能已經朝附近的資源物射出一發。
	_arena.battle.projectiles.clear()
	_arena.battle.test_invincible = true
	_arena.enemies.clear()
	_arena.set_ambience(get_arg("time", DEFAULT_TIME), get_arg("weather", DEFAULT_WEATHER))

	var type_idx: int = _arena.enemies.type_index_of(boss_id)
	if not check(type_idx >= 0, "地圖名單含頭目 %s" % boss_id):
		return

	var anchor: Vector2 = _arena.motor.position + Vector2(3.8, -1.5)
	var ctrl: BossController = _arena.battle.director.place_boss(_arena.battle, boss_id, anchor)
	if not check(ctrl != null, "成功召喚頭目 %s" % boss_id):
		return
	await wait_frames(2)

	var actor: BossView.BossActor = _boss_view.actor_of(ctrl.uid)
	if not check(actor != null, "BossView 已建立獨立節點"):
		return
	check(not actor.find_children("*", "Skeleton3D", true, false).is_empty(), "頭目含 Skeleton3D 骨架")
	check(actor.anim != null, "頭目含 AnimationPlayer")
	check(not _enemy_view.draws_type(type_idx), "EnemyView 已隱藏頭目灰盒膠囊")
	check(
		actor.find_children("*", "SpringBoneSimulator3D", true, false).is_empty(),
		"頭目節點不含任何 SpringBoneSimulator3D"
	)

	var method_ok: bool = _verify_attack_method_tracks(actor)
	check(method_ok, "所有攻擊片段皆含三事件 Method Call Track")

	# 1. 靜態特寫擺拍：待機／移動／主攻擊峰值／死亡貼地
	_arena.set_process(false)
	_close_camera = Camera3D.new()
	_close_camera.fov = 34.0
	_arena.add_child(_close_camera)
	_close_camera.current = true

	var h: float = maxf(float(actor.meta.get("height_m", 2.4)) * actor.scale.y, 1.5)
	var mid_y: float = h * 0.50
	var cam_y: float = h * 0.72
	var dist_c: float = maxf(4.6, h * 2.15)
	var main_atk: String = _first_attack_clip(actor)
	var atk_meta: Dictionary = (actor.meta.get("clips", {}) as Dictionary).get(main_atk, {})
	var peak_ratio: float = float(atk_meta.get("attack_peak_ratio", 0.45))

	await _capture_pose(
		ctrl.uid, "01_idle_oblique", "idle", 0.30, anchor, 42.0, dist_c, cam_y, mid_y
	)
	await _capture_pose(
		ctrl.uid, "02_move_mid", "move", 0.25, anchor, 70.0, dist_c, cam_y * 0.92, mid_y
	)
	await _capture_pose(
		ctrl.uid, "03_attack_peak", main_atk, peak_ratio, anchor, 40.0, dist_c * 1.08, cam_y, mid_y
	)
	await _capture_pose(
		ctrl.uid,
		"04_death_ground",
		"death",
		0.999,
		anchor + Vector2(0.0, -0.5 * actor.scale.y),
		82.0,
		dist_c * 1.12,
		maxf(0.95, h * 0.34),
		maxf(0.28, h * 0.12)
	)

	# 2. 恢復實戰：切回 55° 戰鬥鏡頭驗證紅圈預警同步與三事件實時觸發
	_close_camera.current = false
	_close_camera.queue_free()
	_arena.camera.current = true
	if PilotAvatar.available():
		_arena.models.build_pilot_avatar()
	actor.manual_pose = false
	actor.event_log.clear()
	_arena.set_process(true)

	var saw_telegraph: bool = false
	var waited: float = 0.0
	while waited < WAIT_LIMIT_SEC and not saw_telegraph:
		for hz: HazardField.Hazard in _arena.battle.hazards.hazards:
			if not hz.resolved and hz.progress() >= 0.50:
				saw_telegraph = true
				break
		await wait_frames(1)
		waited += get_process_delta_time()
	check(saw_telegraph, "實戰頭目施放帶紅圈預警招式")
	await screenshot("05_live_telegraph_windup")

	waited = 0.0
	while waited < WAIT_LIMIT_SEC and ctrl.casts_done < 1:
		await wait_frames(1)
		waited += get_process_delta_time()
	await wait_frames(3)
	await screenshot("06_live_impact_events")

	var fired_methods: Dictionary[String, bool] = {}
	for rec: Dictionary in actor.event_log:
		fired_methods[str(rec.get("method", ""))] = true
	check(fired_methods.has("on_attack_windup"), "實戰觸發 on_attack_windup 事件")
	check(fired_methods.has("on_hitbox_enable"), "實戰觸發 on_hitbox_enable 事件")

	# 3. 打倒：原地播死亡片段，屍體沒有外框
	_arena.enemies.hp_floors.clear()
	var killed: bool = _arena.enemies.damage(_arena.enemies.index_of_uid(ctrl.uid), INF)
	check(killed, "打倒頭目")
	await wait_seconds(actor.anim.get_animation("death").length + DEATH_SHOT_DELAY)
	check(_boss_view.actor_of(ctrl.uid) == null, "打倒後不再是活著的頭目")
	if check(is_instance_valid(actor), "屍體還留在場上"):
		check(actor.clip == "death", "屍體播的是死亡片段")
		for material: ShaderMaterial in actor.materials:
			check(material.next_pass == null, "屍體沒有外框")
	await screenshot("07_live_death")


func _verify_attack_method_tracks(actor: BossView.BossActor) -> bool:
	var found_atk: int = 0
	for raw_name: StringName in actor.anim.get_animation_list():
		var cname: String = str(raw_name)
		if cname != "attack" and not cname.begins_with("attack_"):
			continue
		found_atk += 1
		var anim_res: Animation = actor.anim.get_animation(raw_name)
		var methods: Dictionary[String, bool] = {}
		for ti: int in anim_res.get_track_count():
			if anim_res.track_get_type(ti) != Animation.TYPE_METHOD:
				continue
			for ki: int in anim_res.track_get_key_count(ti):
				methods[str(anim_res.method_track_get_name(ti, ki))] = true
		for req: String in EVENTS:
			if not methods.has(req):
				return false
	return found_atk >= 1


func _first_attack_clip(actor: BossView.BossActor) -> String:
	if actor.anim.has_animation("attack"):
		return "attack"
	for raw_name: StringName in actor.anim.get_animation_list():
		if str(raw_name).begins_with("attack_"):
			return str(raw_name)
	return "idle"


func _capture_pose(
	uid: int,
	shot_name: String,
	clip_name: String,
	ratio: float,
	anchor: Vector2,
	yaw_deg: float,
	dist: float,
	cam_y: float,
	look_y: float
) -> void:
	_boss_view.review_pose(uid, clip_name, ratio, 0.0)
	var rad: float = deg_to_rad(yaw_deg)
	var cam_pos: Vector3 = Vector3(anchor.x + sin(rad) * dist, cam_y, anchor.y + cos(rad) * dist)
	_close_camera.look_at_from_position(cam_pos, Vector3(anchor.x, look_y, anchor.y), Vector3.UP)
	await wait_frames(3)
	await screenshot(shot_name)
