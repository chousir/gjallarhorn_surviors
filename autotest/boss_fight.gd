extends AutoTestScenario
## boss_fight：灰燼原野的 4 隻頭目與災主，兩個階段各自的每一招都要放過一次。
## 頭目放在劍士旁邊；還沒放過的招需要距離時，把玩家搬到那一招的距離範圍中間（只在頭目追擊時搬；
## 召喚不限距離，不必搬）。每個階段截一張：第一段在毒池落地後持續時、閃離或第一個有傷害範圍的招
## 預警過半時，第二段在連招的第二段（沒有連招時用第二段新加的招：環形重擊的預警過半、多波彈幕的
## 第二波射出後）。
## 第一段放完後清掉召喚物、把 HP 壓到一半以下，等它換階段。
## 第一隻與災主登場後、還沒出招前多截一張（看平常的外框）；每張預備中的截圖都檢查外框有「預備」的旗標。
## 最後把災主打死：戰鬥結束、結算顯示「遠征成功」（截圖）。
## 玩家無敵、不攻擊（只看頭目）；一般生成全部停止；遊戲速度 ×2（等冷卻）。
## --from=<n>：從第 n 隻（1 起算）開始，前面的跳過（只看後面幾隻時用）。
## 其他地圖的頭目情境（deeps_boss）繼承這個檔，覆寫 _map_id 與 _before_bosses。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261117
const BOSS_OFFSET: Vector2 = Vector2(7.0, -1.0)
## 預警進度到這裡才截圖（看得到外框與正在填滿的內圈）。
const SHOT_PROGRESS: float = 0.55
## 每個階段最多等幾秒（實際時間）。
const PHASE_LIMIT: float = 60.0
const TIME_SCALE: float = 2.0
## 沒寫最大距離的招，把玩家放在這個距離。
const DEFAULT_DISTANCE: float = 6.0
const PHASE_HP: float = 0.45
## 沒有傷害範圍的招（截第一段時跳過）、第一段優先截的招。
const NO_AREA_SKILLS: PackedStringArray = ["summon", "barrage", "volley", "fog", "carts"]
const FEATURED_SKILLS: PackedStringArray = ["pool", "blink"]
## 毒池落地後再等這麼久才截（閃完、變回元素的顏色）。
const POOL_SHOT_DELAY: float = 0.6
## 搬玩家時依序試的方向（從目前的方向轉幾度；被地圖邊界夾住時換方向）。
const PLACE_TURNS_DEG: PackedFloat32Array = [0.0, 90.0, -90.0, 180.0]

var _arena: Arena
var _battle: Battle
var _view: EnemyView


func run() -> void:
	Arena.map_override = _map_id()
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入 %s" % _map_id()):
		return
	_battle = _arena.battle
	_view = _arena.get_node("%Enemies") as EnemyView
	if not check(_battle.director != null, "有生成導演"):
		return
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.director.spawning_enabled = false
	_battle.combat_enabled = false
	_battle.enemies.clear()
	_arena.debug_panel.set_invincible(true)
	await _before_bosses()
	Engine.time_scale = TIME_SCALE
	var step: int = 1
	var first: int = maxi(1, get_arg("from", "1").to_int())
	for entry: Variant in GameData.get_map(_map_id())["bosses"]:
		if step >= first:
			await _show_boss(str((entry as Dictionary)["id"]), step)
		step += 1
	Engine.time_scale = 1.0
	await _clear_with_calamity()


## 這個情境的地圖（繼承的情境覆寫）。
func _map_id() -> String:
	return MAP_ID


## 頭目登場之前要看的東西（繼承的情境覆寫；這裡沒有）。
func _before_bosses() -> void:
	await wait_frames(1)


func _show_boss(monster_id: String, step: int) -> void:
	_battle.enemies.clear()
	_battle.hazards.clear()
	_battle.hostile.clear()
	_battle.director.bosses.clear()
	var boss: BossController = _battle.director.place_boss(
		_battle, monster_id, _battle.motor.position + BOSS_OFFSET
	)
	if not check(boss != null, "%s 登場" % monster_id):
		return
	var data: Dictionary = GameData.get_monster(monster_id)
	var event_hud: EventHud = _arena.hud.event_hud
	await wait_frames(2)
	check(event_hud.boss_bar.visible, "%s：頭目血條" % monster_id)
	check_equal(event_hud.boss_name.text, tr(EventHud.monster_name_key(monster_id)), "血條上的名稱")
	check(
		event_hud.banner_text.contains(tr(EventHud.monster_name_key(monster_id))),
		"%s：登場橫幅" % monster_id
	)
	var type: int = _battle.enemies.type_index_of(monster_id)
	check(_view.outline_material(type) != null, "%s：有外框" % monster_id)
	if step == 1 or boss.calamity:
		check_equal(boss.state, BossController.STATE_CHASE, "%s：還沒出招" % monster_id)
		check_equal(_view.instance_flags(type, 0) & EnemyView.FLAG_WINDUP, 0, "平常的外框")
		Engine.time_scale = 0.0
		await screenshot("%02d0_%s_outline" % [step, monster_id])
		Engine.time_scale = TIME_SCALE
	await _cover_phase(boss, data["skills"], 0, "%02da_%s" % [step, monster_id])
	var phases: Array = data.get("phases", [])
	if not check(not phases.is_empty(), "%s：有第二階段" % monster_id):
		return
	_clear_summons(boss)
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.hp[index] = boss.max_hp * PHASE_HP
	var waited: float = 0.0
	while boss.phase < 1 and waited < PHASE_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time() / Engine.time_scale
	check_equal(boss.phase, 1, "%s：HP 一半以下換第二階段" % monster_id)
	check(
		event_hud.banner_text.contains(tr(EventHud.monster_name_key(monster_id))),
		"%s：換階段的橫幅" % monster_id
	)
	await _cover_phase(
		boss, (phases[0] as Dictionary)["skills"], 1, "%02db_%s_phase2" % [step, monster_id]
	)


## 清掉頭目以外的怪（第一段的召喚物還活著時，第二段的同種召喚不會放）。
func _clear_summons(boss: BossController) -> void:
	var enemies: EnemyManager = _battle.enemies
	var others: PackedInt32Array = []
	for k: int in enemies.count:
		if enemies.uids[k] != boss.uid:
			others.append(enemies.uids[k])
	for uid: int in others:
		var index: int = enemies.index_of_uid(uid)
		if index != EnemyManager.NONE:
			enemies.despawn(index)


## 等這張招式表的每一招都放過，並在指定的那一招截圖。
func _cover_phase(boss: BossController, skills: Array, phase: int, shot: String) -> void:
	var seen: Dictionary[int, bool] = {}
	var target: int = _shot_target(boss.monster_id, skills, phase)
	var shot_taken: bool = false
	var last_state: int = boss.state
	var casts_at_start: int = 0
	var fired_at_start: int = 0
	var waited: float = 0.0
	while waited < PHASE_LIMIT and (seen.size() < skills.size() or not shot_taken):
		if boss.state == BossController.STATE_CHASE:
			_place_player(boss, skills, seen, target, shot_taken)
		await wait_frames(1)
		waited += get_process_delta_time() / Engine.time_scale
		if boss.index_in(_battle.enemies) == EnemyManager.NONE:
			break
		if boss.state == BossController.STATE_WINDUP and last_state != BossController.STATE_WINDUP:
			if last_state != BossController.STATE_COMBO:
				casts_at_start = boss.casts_done
				fired_at_start = _battle.hostile.total_fired
			seen[boss.attack_index] = true
		last_state = boss.state
		if (
			not shot_taken
			and boss.attack_index == target
			and _ready_to_shoot(boss, skills[target], casts_at_start, fired_at_start)
		):
			Engine.time_scale = 0.0
			if boss.state == BossController.STATE_WINDUP:
				check(
					(_view.instance_flags(boss.type_index, 0) & EnemyView.FLAG_WINDUP) != 0,
					"%s：預備中的外框" % boss.monster_id
				)
			await screenshot(shot)
			Engine.time_scale = TIME_SCALE
			shot_taken = true
	var where: String = "%s 第 %d 段" % [boss.monster_id, phase + 1]
	check_equal(seen.size(), skills.size(), "%s：每一招都放過（%s）" % [where, seen.keys()])
	check(shot_taken, "%s：截圖" % where)
	print(
		(
			"[boss_fight] %s：放過 %s、範圍結算 %d、打中玩家 %d、投射物 %d"
			% [
				where,
				seen.keys(),
				_battle.hazards.total_resolved,
				_battle.hazards.total_hits,
				_battle.hostile.total_fired,
			]
		)
	)


## 截圖的那一招：第一段優先用毒池、閃離（毒池在落地後持續時截），其次第一個有傷害範圍的招；
## 第二段是有連招的那一招，沒有連招就是第二段新加、不是召喚的第一招。
static func _shot_target(monster_id: String, skills: Array, phase: int) -> int:
	var first_table: Array = GameData.get_monster(monster_id)["skills"]
	for k: int in skills.size():
		if phase == 0 and FEATURED_SKILLS.has(str((skills[k] as Dictionary)["id"])):
			return k
	for k: int in skills.size():
		var skill: Dictionary = skills[k]
		var kind: String = str(skill["id"])
		if phase == 0 and not NO_AREA_SKILLS.has(kind):
			return k
		if phase > 0 and skill.has("combo"):
			return k
	for k: int in skills.size():
		var skill: Dictionary = skills[k]
		if not first_table.has(skill) and not NO_AREA_SKILLS.has(str(skill["id"])):
			return k
	return 0


func _ready_to_shoot(
	boss: BossController, attack: Dictionary, casts_at_start: int, fired_at_start: int
) -> bool:
	if str(attack["id"]) == "pool":
		return _battle.hazards.hazards.any(_pool_settled)
	if boss.state != BossController.STATE_WINDUP:
		return false
	if attack.has("combo") and boss.casts_done <= casts_at_start:
		return false
	if int(attack.get("waves", 1)) > 1:
		return _battle.hostile.total_fired - fired_at_start >= int(attack["count"]) * 2
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.damage > 0.0 and not hazard.resolved and hazard.progress() >= SHOT_PROGRESS:
			return true
	return false


## 毒池落地、閃完以後還在持續。
static func _pool_settled(hazard: HazardField.Hazard) -> bool:
	return hazard.persisting() and hazard.elapsed >= hazard.windup + POOL_SHOT_DELAY


## 把玩家放到下一個要看的招的距離範圍中間（方向照目前頭目到玩家的方向）。
func _place_player(
	boss: BossController, skills: Array, seen: Dictionary[int, bool], target: int, shot_taken: bool
) -> void:
	var wanted: int = -1
	for k: int in skills.size():
		if not seen.has(k) and str((skills[k] as Dictionary)["id"]) != MonsterAbilities.SUMMON:
			wanted = k
			break
	if wanted < 0:
		if shot_taken:
			return
		wanted = target
	var skill: Dictionary = skills[wanted]
	var low: float = float(skill.get(MonsterAbilities.MIN_RANGE, 0.0))
	var high: float = float(skill.get(MonsterAbilities.RANGE, DEFAULT_DISTANCE))
	var boss_at: Vector2 = _battle.enemies.positions[boss.index_in(_battle.enemies)]
	var direction: Vector2 = (_battle.motor.position - boss_at).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.LEFT
	var distance: float = (low + high) * 0.5
	var slack: float = (high - low) * 0.25
	if absf(boss_at.distance_to(_battle.motor.position) - distance) <= slack:
		return
	for turn: float in PLACE_TURNS_DEG:
		var spot: Vector2 = _battle.map.resolve_circle(
			_battle.map.clamp_to_bounds(
				boss_at + direction.rotated(deg_to_rad(turn)) * distance, _battle.motor.radius
			),
			_battle.motor.radius
		)
		if absf(boss_at.distance_to(spot) - distance) <= slack:
			_battle.motor.position = spot
			return


func _clear_with_calamity() -> void:
	var boss: BossController = (
		_battle.director.bosses[0] if not _battle.director.bosses.is_empty() else null
	)
	if not check(boss != null and boss.calamity, "場上是災主"):
		return
	var index: int = boss.index_in(_battle.enemies)
	# 拾取時間另由 victory_lap 情境驗證，這裡打倒就結算。
	_arena.victory_seconds = 0.0
	_battle.enemies.damage(index, 1.0e9)
	await wait_frames(3)
	check(_battle.run.cleared, "擊殺災主 = 通關")
	check(_arena.hud.result_panel.visible, "顯示結算")
	check_equal(_arena.hud.result_title.text, tr("UI_RESULT_CLEARED"), "標題「遠征成功」")
	await screenshot("06_cleared")
