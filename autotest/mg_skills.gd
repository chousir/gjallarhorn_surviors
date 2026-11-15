extends AutoTestScenario
## mg_skills（WP2.5）：魔法師的 11 個技能逐一施放並截圖（玩家無敵、不生成怪）。
## 每個技能單獨裝備（魔力彈以外普攻停用），放一群慢而硬的怪（暈眩、位置固定），等到這個技能發動就截圖，
## 並檢查傷害記在自己的 ID 底下。火牆的目標不暈眩、從牆外走來，檢查被擋住；過程中檢查施法光源有亮起
## （S1.2-06，動態點光源）。
## WP3B.1：最後一段是火矢的貫穿（強制 100%，繞過 75% 上限只為了截圖穩定）：一直線上的怪都受傷，
## 不在線上的不受傷，光束畫到最後一隻。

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
## （WP3A.2 起改放左方：右方 7～10 單位正好是地圖的長牆，怪被推到牆後，加上視線後連鎖閃電跳不過去。）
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
const WAIT_LIMIT: float = 6.0
const PAUSE: float = 0.7
const SETTLE_FRAMES: int = 3
const NO_BASIC_COOLDOWN: float = 999.0

var _arena: Arena
var _battle: Battle
var _brute: int = 0
var _grunt: int = 0
var _basic_multiplier: float = 0.0
var _max_lights: int = 0


func run() -> void:
	Arena.requested_class_id = "mage"
	# 這個情境不測升級三選一：升級不停下來選卡（WP3.1）。
	Arena.level_up_draft = false
	Arena.run_loot = false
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
	check(_max_lights > 0, "施法時有動態光源亮起（同時最多 %d 盞）" % _max_lights)


func _showcase(number: int, skill_id: String) -> void:
	_reset_for(skill_id)
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	var before: float = float(_battle.run.damage_by_source.get(skill_id, 0.0))
	_spawn_targets(skill_id)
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
		for k: int in 5:
			enemies.spawn(_grunt, center + Vector2(-9.0, -2.0 + k))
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


## 火矢貫穿（WP3B.1）：玩家左方一直線四隻、線外一隻，強制貫穿 100%。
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
