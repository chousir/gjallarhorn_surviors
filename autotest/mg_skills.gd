extends AutoTestScenario
## mg_skills：魔法師的 11 個技能逐一施放並截圖（玩家無敵、不生成怪）。
## 每個技能單獨裝備（魔力彈以外普攻停用），放一群慢而硬的怪（暈眩、位置固定），等到這個技能發動就截圖，
## 並檢查傷害記在自己的 ID 底下。火牆的目標不暈眩、從牆外走來，檢查被擋住；過程中檢查施法光源有亮起
## （S1.2-06，動態點光源）。
## 第 12 段是火矢的貫穿（強制 100%，繞過 75% 上限只為了截圖穩定）：一直線上的怪都受傷，
## 不在線上的不受傷，光束畫到最後一隻。
## 第 13、14 段是魔力彈 2 發與 4 發（數量卡）：全部鎖定同一隻，沿途留下白點（只存在於情境中）
## 看得出「扇形散開後收攏」；第 15 段是被動「貫穿魔彈」（從除錯面板的欄位設 3 級，那一顆強制 100%）
## 穿過一排怪。
## 第 16 段是火球術的「目標」詞條 +1（SX-29）：必定穿過第一隻、停在第二隻，兩處都爆炸（各自旁邊、
## 不在彈道上的怪受傷），第三隻沒受傷。
## 長詠唱的暴風雪（4.5 秒）、雷霆風暴（5.0 秒）另外在詠唱過半時截一張（施法條與地面預警，M-40）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261117
const SKILLS: PackedStringArray = [
	"mg_basic",
	"mg_fire_bolt",
	"mg_fire_ball",
	"mg_fire_wall",
	"mg_fire_orbit",
	"mg_frost_bolt",
	"mg_frost_nova",
	"mg_blizzard",
	"mg_einherjar_bolts",
	"mg_thunderstorm",
	"mg_chain_lightning",
]
## 目標放在玩家左方較遠處的技能（投射物、遠程範圍）；其餘放在近處。
## （放左方：右方 7～10 單位正好是地圖的長牆，怪被推到牆後，加上視線後連鎖閃電跳不過去。）
const FAR_SKILLS: PackedStringArray = [
	"mg_basic",
	"mg_fire_bolt",
	"mg_fire_ball",
	"mg_frost_bolt",
	"mg_blizzard",
	"mg_einherjar_bolts",
	"mg_thunderstorm",
	"mg_chain_lightning"
]
const NEAR_OFFSETS: Array[Vector2] = [
	Vector2(1.9, 0.0), Vector2(2.6, 1.4), Vector2(2.6, -1.4), Vector2(-1.9, 0.6), Vector2(0.4, 2.2)
]
const FAR_OFFSETS: Array[Vector2] = [
	Vector2(-7.0, 0.0),
	Vector2(-8.2, 1.2),
	Vector2(-8.2, -1.2),
	Vector2(-9.5, 0.0),
	Vector2(-7.6, 2.6),
	Vector2(-10.5, 2.0)
]
const WAIT_LIMIT: float = 8.0
## 詠唱過半時另外截圖的技能（M-40 的長詠唱）。
const LONG_CASTS: PackedStringArray = ["mg_blizzard", "mg_thunderstorm"]
const PAUSE: float = 0.7
const SETTLE_FRAMES: int = 3
const NO_BASIC_COOLDOWN: float = 999.0

var _arena: Arena
var _battle: Battle
var _brute: int = 0
var _grunt: int = 0
var _basic_multiplier: float = 0.0
var _max_lights: int = 0
## 魔力彈的軌跡點（只存在於情境中）。
var _trail_mesh: SphereMesh
var _trail_material: StandardMaterial3D
var _trail_dots: Array[MeshInstance3D] = []


func run() -> void:
	Arena.requested_class_id = "mage"
	# 這個情境不測升級三選一：升級不停下來選卡。
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_arena.debug_panel.set_invincible(true)
	_brute = _battle.enemies.type_index_of("mob_test_brute")
	_grunt = _battle.enemies.type_index_of("mob_test_grunt")
	_basic_multiplier = _battle.attack.multiplier
	for index: int in SKILLS.size():
		await _showcase(index + 1, SKILLS[index])
	await _pierce_showcase(SKILLS.size() + 1)
	await _fan_showcase(SKILLS.size() + 2, 2)
	await _fan_showcase(SKILLS.size() + 3, 4)
	await _passive_pierce_showcase(SKILLS.size() + 4)
	await _fire_ball_targets_showcase(SKILLS.size() + 5)
	check(_max_lights > 0, "施法時有動態光源亮起（同時最多 %d 盞）" % _max_lights)


func _showcase(number: int, skill_id: String) -> void:
	_reset_for(skill_id)
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	var before: float = float(_battle.run.damage_by_source.get(skill_id, 0.0))
	_spawn_targets(skill_id)
	if LONG_CASTS.has(skill_id):
		await _shoot_mid_cast(number, skill_id)
	check(await _wait_for_cast(skill_id), "%s：施放" % skill_id)
	if skill_id == "mg_fire_wall":
		await _wall_blocks()
	else:
		await wait_frames(2)
	await screenshot("%02d_%s" % [number, skill_id])
	await wait_frames(SETTLE_FRAMES)
	var waited: float = 0.0
	while waited < 2.0 and float(_battle.run.damage_by_source.get(skill_id, 0.0)) <= before:
		await wait_frames(1)
		waited += get_process_delta_time()
		_track_lights()
	var dealt: float = float(_battle.run.damage_by_source.get(skill_id, 0.0)) - before
	check(dealt > 0.0, "%s：造成傷害（共 %.0f）" % [skill_id, dealt])


func _reset_for(skill_id: String) -> void:
	for skill: SkillInstance in _battle.skills.skills.duplicate():
		_battle.skills.remove_skill(_battle, skill.id)
	_battle.enemies.clear()
	_battle.zones.clear()
	_battle.walls.clear()
	_battle.orbits.clear()
	_battle.projectiles.clear()
	_battle.attack.multiplier = _basic_multiplier if skill_id == "mg_basic" else 0.0
	_battle.attack.cooldown = 0.0 if skill_id == "mg_basic" else NO_BASIC_COOLDOWN
	if skill_id != "mg_basic":
		check(_arena.debug_panel.learn(skill_id), "%s：學會" % skill_id)


func _spawn_targets(skill_id: String) -> void:
	var enemies: EnemyManager = _battle.enemies
	var center: Vector2 = _battle.motor.position
	if skill_id == "mg_fire_wall":
		# 一排一般怪從左方走來（右方有地圖的長牆擋路），火牆會立在牠們與玩家之間。
		# 詠唱 2.8 秒（M-40）期間先定住，免得牆立起來之前就走過去。
		for k: int in 5:
			var walker: int = enemies.spawn(_grunt, center + Vector2(-9.0, -2.0 + k))
			enemies.statuses.apply_stun(walker, _grunt, 3.0)
		return
	var offsets: Array[Vector2] = FAR_OFFSETS if FAR_SKILLS.has(skill_id) else NEAR_OFFSETS
	for offset: Vector2 in offsets:
		var index: int = enemies.spawn(_brute, center + offset)
		enemies.statuses.apply_stun(index, _brute, 30.0)


func _wait_for_cast(skill_id: String) -> bool:
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		_track_lights()
		if skill_id == "mg_basic":
			if _battle.projectiles.count > 0:
				return true
		else:
			var skill: SkillInstance = _battle.skills.get_skill(skill_id)
			if skill != null and skill.cast_count > 0:
				return true
		await wait_frames(1)
		waited += get_process_delta_time()
	return false


## 長詠唱：等到詠唱過半截圖（施法條半滿、地面的金色預警）。
func _shoot_mid_cast(number: int, skill_id: String) -> void:
	var skill: SkillInstance = _battle.skills.get_skill(skill_id)
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		_track_lights()
		if skill != null and skill.casting and skill.cast_remaining <= skill.cast_total * 0.5:
			break
		await wait_frames(1)
		waited += get_process_delta_time()
	check(skill != null and skill.casting, "%s：詠唱中" % skill_id)
	var base: float = float(GameData.get_skill(skill_id).get("base_cast", 0.0))
	check(
		skill != null and base >= 4.5 and skill.cast_total > 3.0,
		"%s：長詠唱（基礎 %.1f 秒，這個角色 %.1f 秒）" % [skill_id, base, skill.cast_total]
	)
	await screenshot("%02d_%s_casting" % [number, skill_id])


## 火牆立起後讓怪走過來撞牆，確認沒有一隻穿過去（牆在玩家左方 4 單位）。
func _wall_blocks() -> void:
	var walls: WallManager = _battle.walls
	check(walls.count() > 0, "火牆立起")
	var wall_x: float = (walls.starts[0].x + walls.ends[0].x) * 0.5
	var crossed: int = 0
	var waited: float = 0.0
	while waited < 2.5:
		await wait_frames(1)
		waited += get_process_delta_time()
		for index: int in _battle.enemies.count:
			if _battle.enemies.positions[index].x > wall_x + 1.0:
				crossed += 1
	check_equal(crossed, 0, "火牆擋住一般怪（穿過的幀次）")
	check(walls.total_pushes > 0, "火牆把怪推回去（%d 次）" % walls.total_pushes)


func _track_lights() -> void:
	var view: SkillView = _arena.get_node("%SkillView") as SkillView
	_max_lights = maxi(_max_lights, view.visible_counts()["lights"])


## 火矢貫穿：玩家左方一直線四隻、線外一隻，強制貫穿 100%。
func _pierce_showcase(number: int) -> void:
	_reset_for("mg_fire_bolt")
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	var bolt: SkillInstance = _battle.skills.get_skill("mg_fire_bolt")
	(bolt.behavior as SingleTargetBehavior).forced_pierce = 1.0
	var center: Vector2 = _battle.motor.position
	var line: Array[int] = []
	for x: float in [-4.0, -6.0, -8.0, -10.0]:
		var index: int = _battle.enemies.spawn(_brute, center + Vector2(x, 0.0))
		_battle.enemies.statuses.apply_stun(index, _brute, 30.0)
		line.append(index)
	var off_line: int = _battle.enemies.spawn(_brute, center + Vector2(-6.0, 2.5))
	_battle.enemies.statuses.apply_stun(off_line, _brute, 30.0)
	var full_hp: float = _battle.enemies.hp[off_line]
	check(await _wait_for_cast("mg_fire_bolt"), "火矢貫穿：施放")
	await wait_frames(2)
	await screenshot("%02d_mg_fire_bolt_pierce" % number)
	await wait_frames(SETTLE_FRAMES)
	var hurt: int = 0
	for index: int in line:
		if _battle.enemies.hp[index] < full_hp:
			hurt += 1
	check_equal(hurt, line.size(), "火矢貫穿：一直線上的怪都受傷")
	check_equal(_battle.enemies.hp[off_line], full_hp, "火矢貫穿：線外的沒受傷")


# ---- 魔力彈的散射與追蹤、被動貫穿 ----


## 在每顆投射物目前的位置留一個白點。
func _drop_trails() -> void:
	if _trail_mesh == null:
		_trail_mesh = SphereMesh.new()
		_trail_mesh.radius = 0.07
		_trail_mesh.height = 0.14
		_trail_material = StandardMaterial3D.new()
		_trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_trail_material.albedo_color = Color(0.97, 0.97, 0.97)
	for k: int in _battle.projectiles.count:
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.mesh = _trail_mesh
		dot.material_override = _trail_material
		var point: Vector2 = _battle.projectiles.positions[k]
		dot.position = Vector3(point.x, 0.5, point.y)
		_arena.add_child(dot)
		_trail_dots.append(dot)


func _clear_trails() -> void:
	for dot: MeshInstance3D in _trail_dots:
		dot.queue_free()
	_trail_dots.clear()


## 只留魔力彈、先不出手；回傳玩家位置。
func _prepare_basic() -> Vector2:
	_reset_for("mg_basic")
	_battle.attack.cooldown = NO_BASIC_COOLDOWN
	_clear_trails()
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	return _battle.motor.position


func _stunned_brute(at: Vector2) -> int:
	var index: int = _battle.enemies.spawn(_brute, at)
	_battle.enemies.statuses.apply_stun(index, _brute, 30.0)
	return index


## 出手，沿途留下軌跡點，直到所有魔力彈都消失。回傳 [最多同時幾顆, 最外側兩顆最遠相隔多少]。
func _fire_and_trace() -> Array:
	_battle.attack.cooldown = 0.0
	var most: int = 0
	var widest: float = 0.0
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
		var projectiles: ProjectileManager = _battle.projectiles
		if projectiles.count > most:
			most = projectiles.count
			# 一出手就停止再出手（只看這一輪）。
			_battle.attack.cooldown = NO_BASIC_COOLDOWN
		for a: int in projectiles.count:
			for b: int in range(a + 1, projectiles.count):
				widest = maxf(
					widest, projectiles.positions[a].distance_to(projectiles.positions[b])
				)
		_drop_trails()
		_track_lights()
		if most > 0 and projectiles.count == 0:
			break
	return [most, widest]


## 魔力彈 shots 發（數量卡 shots − 1 張）：全部鎖定玩家左方 11 單位的那一隻，旁邊的不受傷。
func _fan_showcase(number: int, shots: int) -> void:
	var center: Vector2 = await _prepare_basic()
	var attack: BasicAttack = _battle.attack
	while attack.count() < shots:
		attack.add_affix(SkillInstance.AFFIX_PROJECTILES, 1.0)
	var target: int = _stunned_brute(center + Vector2(-11.0, 0.0))
	var aside: int = _stunned_brute(center + Vector2(-11.5, 4.5))
	# 4 發共 4 × MATK × 1.6，超過慢而硬的 HP：加高目標的 HP，不讓牠中途死掉。
	var full_hp: float = _battle.enemies.hp[aside]
	var target_hp: float = 100000.0
	_battle.enemies.hp[target] = target_hp
	var before: float = float(_battle.run.damage_by_source.get("mg_basic", 0.0))
	var traced: Array = await _fire_and_trace()
	await wait_frames(2)
	await screenshot("%02d_mg_basic_fan%d" % [number, shots])
	await wait_frames(SETTLE_FRAMES)
	check_equal(traced[0], shots, "魔力彈 %d 發：一次發射的數量" % shots)
	# 同一輪打同一隻：第 2 發起 × same_target_falloff（M-51.3）。
	var per_shot: float = _battle.stats.matk() * attack.multiplier
	var expected: float = per_shot * (1.0 + attack.same_target_falloff * float(shots - 1))
	var dealt: float = float(_battle.run.damage_by_source.get("mg_basic", 0.0)) - before
	check(absf(dealt - expected) < 0.01, "魔力彈 %d 發：全部打中（共 %.0f）" % [shots, dealt])
	check(
		absf(target_hp - _battle.enemies.hp[target] - expected) < 0.01, "魔力彈 %d 發：都打在同一隻上" % shots
	)
	check_equal(_battle.enemies.hp[aside], full_hp, "魔力彈 %d 發：旁邊的沒受傷" % shots)
	check(float(traced[1]) > 1.5, "魔力彈 %d 發：飛行途中最遠相隔 %.1f（看得出散開）" % [shots, traced[1]])


## 被動「貫穿魔彈」：從除錯面板的欄位設 3 級（貫穿 50%），發射的那一顆強制 100%，穿過一排四隻。
func _passive_pierce_showcase(number: int) -> void:
	var center: Vector2 = await _prepare_basic()
	var attack: BasicAttack = _battle.attack
	attack.affixes[SkillInstance.AFFIX_PROJECTILES] = 0.0
	var box: SpinBox = _arena.debug_panel.passive_boxes.get("passive_pierce")
	if not check(box != null, "貫穿魔彈：除錯面板有這個被動的欄位"):
		return
	box.value = 3.0
	check(absf(attack.pierce_chance() - 0.5) < 0.001, "貫穿魔彈 3 級：貫穿機率 50%")
	var row: Array[int] = []
	for x: float in [-4.0, -6.5, -9.0, -11.5]:
		row.append(_stunned_brute(center + Vector2(x, 0.0)))
	var off_line: int = _stunned_brute(center + Vector2(-6.5, 3.0))
	var full_hp: float = _battle.enemies.hp[off_line]
	attack.cooldown = 0.0
	var waited: float = 0.0
	while _battle.projectiles.count == 0 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check_equal(_battle.projectiles.count, 1, "貫穿魔彈：發射一顆")
	check(absf(_battle.projectiles.pierce_chances[0] - 0.5) < 0.001, "貫穿魔彈：那一顆帶著 50% 的貫穿機率")
	# 截圖要穩定：把這一顆改成必定貫穿（繞過 75% 上限）。
	_battle.projectiles.pierce_chances[0] = 1.0
	attack.cooldown = NO_BASIC_COOLDOWN
	while _battle.projectiles.count > 0 and waited < WAIT_LIMIT:
		_drop_trails()
		await wait_frames(1)
		waited += get_process_delta_time()
	await wait_frames(2)
	await screenshot("%02d_mg_basic_passive_pierce" % number)
	await wait_frames(SETTLE_FRAMES)
	var per_shot: float = _battle.stats.matk() * attack.multiplier
	for index: int in row:
		check(
			absf(full_hp - _battle.enemies.hp[index] - per_shot) < 0.01,
			"貫穿魔彈：一排上的第 %d 隻受一次傷害" % index
		)
	check_equal(_battle.enemies.hp[off_line], full_hp, "貫穿魔彈：線外的沒受傷")
	box.value = 0.0
	check_equal(attack.pierce_chance(), 0.0, "貫穿魔彈：欄位設回 0 後不再貫穿")


## 火球術 +1 目標：一直線三隻（間隔 3.5，比爆炸範圍遠）、前兩隻旁邊各一隻（離彈道 1.6）。
func _fire_ball_targets_showcase(number: int) -> void:
	_reset_for("mg_fire_ball")
	_clear_trails()
	var ball: SkillInstance = _battle.skills.get_skill("mg_fire_ball")
	ball.add_affix(SkillInstance.AFFIX_TARGETS, 1.0)
	check_equal(ProjectileBehavior.sure_pierces(ball), 1, "火球術目標 +1：每發必定穿 1 隻")
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	var center: Vector2 = _battle.motor.position
	var line: Array[int] = []
	for x: float in [-3.5, -7.0, -10.5]:
		line.append(_stunned_brute(center + Vector2(x, 0.0)))
	var beside: Array[int] = [
		_stunned_brute(center + Vector2(-3.5, 1.6)), _stunned_brute(center + Vector2(-7.0, 1.6))
	]
	var full_hp: float = _battle.enemies.hp[line[0]]
	check(await _wait_for_cast("mg_fire_ball"), "火球術目標：施放")
	var waited: float = 0.0
	while _battle.enemies.hp[line[1]] >= full_hp and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	await wait_frames(2)
	await screenshot("%02d_mg_fire_ball_targets" % number)
	await wait_frames(SETTLE_FRAMES)
	check(_battle.enemies.hp[line[0]] < full_hp, "火球術目標：第一隻受傷（穿過）")
	check(_battle.enemies.hp[line[1]] < full_hp, "火球術目標：第二隻受傷（停下）")
	check_equal(_battle.enemies.hp[line[2]], full_hp, "火球術目標：第三隻沒受傷")
	for k: int in beside.size():
		check(_battle.enemies.hp[beside[k]] < full_hp, "火球術目標：第 %d 處爆炸波及旁邊" % (k + 1))
