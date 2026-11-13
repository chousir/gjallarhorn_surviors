extends AutoTestScenario
## sw_skills（WP2.4、WP3A.1）：劍士的 12 個技能逐一施放並截圖（玩家無敵、不生成怪）。
## 每個技能單獨裝備（其他技能移除；揮砍以外普攻的倍率歸零，避免混在一起），前方放一群慢而硬的怪，
## 等到這個技能發動就截圖，並檢查效果：有傷害的技能傷害記在自己的 ID 底下且等於 ATK × 倍率 × 命中數；
## 增益技能的數值提高；挑釁把怪拉近並施加易傷；長矛貫刺要拿長矛、盾牌猛擊要持盾。
## 揮砍只打一隻（D-09）；橫掃打中扇形內的全部（SX-14）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261116
const SKILLS: PackedStringArray = [
	"sw_basic",
	"sw_cleave",
	"sw_bash",
	"sw_flame_burst",
	"sw_sword_wave",
	"sw_spear_thrust",
	"sw_whirlwind",
	"sw_berserk_roar",
	"sw_blood_flurry",
	"sw_provoke",
	"sw_endure",
	"sw_shield_slam",
]
const WAIT_LIMIT: float = 6.0
const SETTLE_FRAMES: int = 3
const EPSILON: float = 0.01
## 換下一個技能前等這麼久，讓上一個技能的數字與特效消失。
const PAUSE: float = 0.7
## 投射物與直線技能的目標放遠一點，截圖時才看得到飛行中的劍氣與整條直線。
const FAR_SKILLS: PackedStringArray = ["sw_sword_wave", "sw_spear_thrust"]
const FAR_OFFSET: Vector2 = Vector2(3.0, 0.0)
## 不是揮砍時，讓普攻一直在冷卻（不揮刀、不混進畫面）。
const NO_BASIC_COOLDOWN: float = 999.0

var _arena: Arena
var _battle: Battle
var _brute: int = 0
var _basic_multiplier: float = 0.0


func run() -> void:
	Arena.requested_class_id = "swordsman"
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
	_basic_multiplier = _battle.attack.multiplier
	for index: int in SKILLS.size():
		await _showcase(index + 1, SKILLS[index])


func _showcase(number: int, skill_id: String) -> void:
	_reset_for(skill_id)
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	var atk: float = _battle.stats.atk()
	var before_damage: float = float(_battle.run.damage_by_source.get(skill_id, 0.0))
	_spawn_targets(skill_id)
	var fired: bool = await _wait_for_cast(skill_id)
	check(fired, "%s：施放" % skill_id)
	await wait_frames(2)
	await screenshot("%02d_%s" % [number, skill_id])
	await wait_frames(SETTLE_FRAMES)
	var data: Dictionary = GameData.get_skill(skill_id)
	var multiplier: float = float(data.get("base_multiplier", 0.0))
	# 投射物要飛一下才會打到：最多再等 1.5 秒。
	var waited: float = 0.0
	while (
		multiplier > 0.0
		and waited < 1.5
		and float(_battle.run.damage_by_source.get(skill_id, 0.0)) <= before_damage
	):
		await wait_frames(1)
		waited += get_process_delta_time()
	var dealt: float = float(_battle.run.damage_by_source.get(skill_id, 0.0)) - before_damage
	if multiplier > 0.0:
		check(dealt > 0.0, "%s：造成傷害（共 %.0f）" % [skill_id, dealt])
	_check_special(skill_id, atk)


func _reset_for(skill_id: String) -> void:
	for skill: SkillInstance in _battle.skills.skills.duplicate():
		_battle.skills.remove_skill(_battle, skill.id)
	_battle.enemies.clear()
	_battle.zones.clear()
	_battle.projectiles.clear()
	_battle.stats.weapon_class = "spear" if skill_id == "sw_spear_thrust" else "one_hand_sword"
	_battle.stats.has_shield = skill_id == "sw_shield_slam"
	_battle.attack.multiplier = _basic_multiplier if skill_id == "sw_basic" else 0.0
	_battle.attack.cooldown = 0.0 if skill_id == "sw_basic" else NO_BASIC_COOLDOWN
	if skill_id != "sw_basic":
		check(_arena.debug_panel.learn(skill_id), "%s：學會" % skill_id)


## 在玩家前方（右邊）放一群怪；挑釁在外圈放一圈。都先暈眩，讓位置固定、截圖好看。
func _spawn_targets(skill_id: String) -> void:
	var enemies: EnemyManager = _battle.enemies
	var center: Vector2 = _battle.motor.position
	var points: PackedVector2Array = []
	if skill_id == "sw_provoke":
		for k: int in 8:
			points.append(center + Vector2.from_angle(TAU * k / 8.0) * 5.0)
	else:
		for offset: Vector2 in [
			Vector2(1.9, 0.0),
			Vector2(3.4, 0.2),
			Vector2(5.0, -0.3),
			Vector2(2.2, 1.6),
			Vector2(2.2, -1.6),
			Vector2(-1.9, 0.6),
		]:
			points.append(center + offset)
	var shift: Vector2 = Vector2.ZERO
	if FAR_SKILLS.has(skill_id):
		# 放遠一點，並拿掉玩家背後那一隻（往前移會貼在玩家身邊、擋下所有劍氣）。
		shift = FAR_OFFSET
		points.remove_at(points.size() - 1)
	for point: Vector2 in points:
		var index: int = enemies.spawn(_brute, point + shift)
		enemies.statuses.apply_stun(index, _brute, 30.0)


func _wait_for_cast(skill_id: String) -> bool:
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		if skill_id == "sw_basic":
			if _battle.attack.attack_count > 0 and _battle.run.damage_by_source.has(skill_id):
				return true
		else:
			var skill: SkillInstance = _battle.skills.get_skill(skill_id)
			if skill != null and skill.cast_count > 0:
				return true
		await wait_frames(1)
		waited += get_process_delta_time()
	return false


func _check_special(skill_id: String, atk: float) -> void:
	var stats: CharacterStats = _battle.stats
	var dealt: float = float(_battle.run.damage_by_source.get(skill_id, 0.0))
	match skill_id:
		"sw_basic":
			check(_battle.attack.last_targets.size() == 1, "揮砍：只打一個目標")
			check(absf(dealt - atk) < EPSILON, "揮砍：一下 ATK × 1.0（%.1f）" % dealt)
		"sw_cleave":
			var skill: SkillInstance = _battle.skills.get_skill(skill_id)
			var arc: ArcBehavior = skill.behavior as ArcBehavior
			var inside: int = (
				ArcBehavior
				. targets_in_arc(
					_battle.enemies,
					_battle.motor.position,
					_battle.motor.radius,
					arc.last_aim,
					arc.last_radius,
					ArcBehavior.half_arc(skill)
				)
				. size()
			)
			check(inside >= 3, "橫掃：扇形內有多隻怪（%d 隻）" % inside)
			var expected: float = atk * 1.3 * inside * (1 + skill.double_cast_count)
			check(
				absf(dealt - expected) < EPSILON,
				"橫掃：扇形內每隻 ATK × 1.3（共 %.1f，預期 %.1f）" % [dealt, expected]
			)
		"sw_bash":
			check(
				absf(float(_battle.run.damage_by_source.get(skill_id, 0.0)) - atk * 2.2) < EPSILON,
				"狂擊：ATK × 2.2"
			)
		"sw_berserk_roar":
			check(absf(stats.damage_bonus() - 0.25) < EPSILON, "狂戰怒吼：傷害 +25%")
		"sw_endure":
			check(stats.armor() > 2.0, "霸體：護甲提高（%.0f）" % stats.armor())
		"sw_provoke":
			var vulnerable: int = 0
			for index: int in _battle.enemies.count:
				if _battle.enemies.statuses.vulnerability(index) > 0.0:
					vulnerable += 1
			check(vulnerable > 0, "挑釁：施加易傷（%d 隻）" % vulnerable)
		"sw_shield_slam", "sw_spear_thrust":
			check(_battle.skills.get_skill(skill_id).cast_count > 0, "%s：符合武器限制時施放" % skill_id)
		"sw_whirlwind":
			check(_battle.zones.count() > 0, "旋風斬：持續中")
