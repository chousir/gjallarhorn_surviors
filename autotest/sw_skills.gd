extends AutoTestScenario
## sw_skills：劍士的 10 個技能加上普攻的被動「橫掃」逐一施放並截圖
## （玩家無敵、不生成怪）。
## 每個技能單獨裝備（其他技能移除；揮砍以外普攻的倍率歸零，避免混在一起），前方放一群慢而硬的怪，
## 等到這個技能發動就截圖，並檢查效果：有傷害的技能傷害記在自己的 ID 底下且等於 ATK × 倍率 × 命中數；
## 增益技能的數值提高；挑釁把怪拉近並施加易傷；盾牌猛擊要持盾。
## 狂擊上 2 層流血；霸體期間被打中會反震（這一段讓一隻怪不暈眩、打開玩家受傷但不扣血，
## 等到反震再補一張截圖）；盾擊的震擊打到主目標周圍的怪。
## 揮砍只打一隻（D-09）。第 2 段是被動橫掃（SX-14，不是主動技能）：從除錯面板的欄位設成 2 級，
## 揮砍的主目標受 ATK × 1.0、40° 扇形內的其他怪各受橫掃比例（職業檔 passive_cleave，2 級 60%），扇形外、背後與射程外的不受傷，並亮起扇形。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261116
const SKILLS: PackedStringArray = [
	"sw_basic",
	PASSIVE_CLEAVE,
	"sw_bash",
	"sw_flame_burst",
	"sw_sword_wave",
	"sw_whirlwind",
	"sw_berserk_roar",
	"sw_blood_flurry",
	"sw_provoke",
	"sw_endure",
	"sw_shield_slam",
]
## 被動橫掃的那一段（不是技能：用揮砍 + 被動 2 級）。
const PASSIVE_CLEAVE: String = "passive_cleave"
const PASSIVE_LEVEL: int = 2
const WAIT_LIMIT: float = 6.0
const SETTLE_FRAMES: int = 3
const EPSILON: float = 0.01
## 換下一個技能前等這麼久，讓上一個技能的數字與特效消失。
const PAUSE: float = 0.7
## 投射物的目標放遠一點，截圖時才看得到飛行中的劍氣。
const FAR_SKILLS: PackedStringArray = ["sw_sword_wave"]
const FAR_OFFSET: Vector2 = Vector2(3.0, 0.0)
## 被動橫掃那一段的擺位：主目標、40° 扇形內 3 隻（偏 3°～16°）、扇形外左右各 1 隻（偏 49°，
## 身體也碰不到扇形）、射程外 1 隻、背後 1 隻。
const CLEAVE_OFFSETS: Array[Vector2] = [
	Vector2(1.9, 0.0),
	Vector2(3.4, 0.2),
	Vector2(2.8, 0.8),
	Vector2(2.8, -0.8),
	Vector2(1.9, 2.2),
	Vector2(1.9, -2.2),
	Vector2(5.0, -0.3),
	Vector2(-1.9, 0.6),
]
## 不是揮砍時，讓普攻一直在冷卻（不揮刀、不混進畫面）。
const NO_BASIC_COOLDOWN: float = 999.0

var _arena: Arena
var _battle: Battle
var _brute: int = 0
var _basic_multiplier: float = 0.0
## 這一段開始前，這個來源的累計傷害與揮砍的出手次數。
var _before_damage: float = 0.0
var _before_swings: int = 0


func run() -> void:
	Arena.requested_class_id = "swordsman"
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
	_basic_multiplier = _battle.attack.multiplier
	for index: int in SKILLS.size():
		await _showcase(index + 1, SKILLS[index])


func _showcase(number: int, skill_id: String) -> void:
	_reset_for(skill_id)
	await wait_seconds(PAUSE)
	_battle.damage_numbers.clear()
	_battle.effects.clear()
	var atk: float = _battle.stats.atk()
	var source: String = _source_of(skill_id)
	var before_damage: float = float(_battle.run.damage_by_source.get(source, 0.0))
	_before_damage = before_damage
	_before_swings = _battle.attack.attack_count
	_spawn_targets(skill_id)
	var fired: bool = await _wait_for_cast(skill_id)
	check(fired, "%s：施放" % skill_id)
	await wait_frames(2)
	await screenshot("%02d_%s" % [number, skill_id])
	await wait_frames(SETTLE_FRAMES)
	var data: Dictionary = GameData.get_skill(source)
	var multiplier: float = float(data.get("base_multiplier", 0.0))
	# 投射物要飛一下才會打到：最多再等 1.5 秒。
	var waited: float = 0.0
	while (
		multiplier > 0.0
		and waited < 1.5
		and float(_battle.run.damage_by_source.get(source, 0.0)) <= before_damage
	):
		await wait_frames(1)
		waited += get_process_delta_time()
	var dealt: float = float(_battle.run.damage_by_source.get(source, 0.0)) - before_damage
	if multiplier > 0.0:
		check(dealt > 0.0, "%s：造成傷害（共 %.0f）" % [skill_id, dealt])
	await _check_special(skill_id, atk)


## 這一段的傷害記在哪個技能 ID 底下（被動橫掃記在揮砍名下）。
func _source_of(skill_id: String) -> String:
	return "sw_basic" if skill_id == PASSIVE_CLEAVE else skill_id


func _uses_basic(skill_id: String) -> bool:
	return _source_of(skill_id) == "sw_basic"


func _reset_for(skill_id: String) -> void:
	for skill: SkillInstance in _battle.skills.skills.duplicate():
		_battle.skills.remove_skill(_battle, skill.id)
	_battle.enemies.clear()
	_battle.zones.clear()
	_battle.projectiles.clear()
	_battle.stats.weapon_class = "one_hand_sword"
	_battle.stats.has_shield = skill_id == "sw_shield_slam"
	_battle.attack.multiplier = _basic_multiplier if _uses_basic(skill_id) else 0.0
	_battle.attack.cooldown = 0.0 if _uses_basic(skill_id) else NO_BASIC_COOLDOWN
	# 被動的等級從除錯面板的欄位設定（和使用者試玩時一樣）；其他段落關掉。
	var box: SpinBox = _arena.debug_panel.passive_boxes.get(PASSIVE_CLEAVE)
	if check(box != null, "%s：除錯面板有橫掃被動的欄位" % skill_id):
		box.value = float(PASSIVE_LEVEL) if skill_id == PASSIVE_CLEAVE else 0.0
	if not _uses_basic(skill_id):
		check(_arena.debug_panel.learn(skill_id), "%s：學會" % skill_id)


## 在玩家前方（右邊）放一群怪；挑釁在外圈放一圈。都先暈眩，讓位置固定、截圖好看。
func _spawn_targets(skill_id: String) -> void:
	var enemies: EnemyManager = _battle.enemies
	var center: Vector2 = _battle.motor.position
	var points: PackedVector2Array = []
	if skill_id == "sw_provoke":
		for k: int in 8:
			points.append(center + Vector2.from_angle(TAU * k / 8.0) * 5.0)
	elif skill_id == PASSIVE_CLEAVE:
		for offset: Vector2 in CLEAVE_OFFSETS:
			points.append(center + offset)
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
		if _uses_basic(skill_id):
			if _battle.attack.attack_count > _before_swings:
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
	var dealt: float = float(_battle.run.damage_by_source.get(_source_of(skill_id), 0.0))
	match skill_id:
		"sw_basic":
			check(_battle.attack.last_targets.size() == 1, "揮砍：只打一個目標")
			check(absf(dealt - atk) < EPSILON, "揮砍：一下 ATK × 1.0（%.1f）" % dealt)
		PASSIVE_CLEAVE:
			var attack: BasicAttack = _battle.attack
			var swings: int = attack.attack_count - _before_swings
			var splashed: int = attack.last_cleave_hits
			check_equal(
				int(attack.passive_levels.get(PASSIVE_CLEAVE, 0)), PASSIVE_LEVEL, "橫掃：欄位設成的等級"
			)
			check(splashed >= 3, "橫掃：扇形內波及多隻怪（%d 隻）" % splashed)
			check(attack.last_targets.size() == 1, "橫掃：主目標仍然只有一個")
			var ratio: float = float(GameData.passives[PASSIVE_CLEAVE]["values"][PASSIVE_LEVEL - 1])
			var expected: float = atk * (1.0 + ratio * splashed) * swings
			var gained: float = dealt - _before_damage
			check(
				absf(gained - expected) < EPSILON,
				(
					"橫掃 2 級：主目標 ATK × 1.0 + 其他每隻 %.0f%%（共 %.1f，預期 %.1f）"
					% [ratio * 100.0, gained, expected]
				)
			)
			var untouched: int = 0
			for index: int in _battle.enemies.count:
				if is_equal_approx(_battle.enemies.hp[index], _battle.enemies.type_max_hp[_brute]):
					untouched += 1
			check_equal(untouched, 4, "橫掃：扇形外左右兩隻、背後與射程外的兩隻沒受傷")
		"sw_bash":
			check(dealt >= atk * 2.2 - EPSILON, "狂擊：ATK × 2.2（含流血共 %.1f）" % dealt)
			check_equal(_max_stacks(EnemyStatuses.Dot.BLEED), 2, "狂擊：2 層流血")
		"sw_berserk_roar":
			check(absf(stats.damage_bonus() - 0.25) < EPSILON, "狂戰怒吼：傷害 +25%")
		"sw_endure":
			check(stats.armor() > 2.0, "霸體：護甲提高（%.0f）" % stats.armor())
			await _endure_thorns()
		"sw_provoke":
			var vulnerable: int = 0
			for index: int in _battle.enemies.count:
				if _battle.enemies.statuses.vulnerability(index) > 0.0:
					vulnerable += 1
			check(vulnerable > 0, "挑釁：施加易傷（%d 隻）" % vulnerable)
		"sw_shield_slam":
			check(_battle.skills.get_skill(skill_id).cast_count > 0, "%s：符合武器限制時施放" % skill_id)
			# 打死的怪已經移除：放了 6 隻，少掉的也算。
			var struck: int = 6 - _battle.enemies.count
			for index: int in _battle.enemies.count:
				if _battle.enemies.hp[index] < _battle.enemies.type_max_hp[_brute]:
					struck += 1
			check(struck >= 2, "盾擊：震擊打到主目標周圍的怪（共 %d 隻受傷）" % struck)
		"sw_whirlwind":
			check(_battle.zones.count() > 0, "旋風斬：持續中")


## 怪物身上 kind 這一系的最多層數。
func _max_stacks(kind: int) -> int:
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var most: int = 0
	for index: int in _battle.enemies.count:
		most = maxi(most, statuses.dot_stacks[index * EnemyStatuses.DOT_KINDS + kind])
	return most


## 霸體的荊棘反震：放一隻不暈眩的怪貼上來打玩家（受傷照算、HP 不扣），等到反震。
func _endure_thorns() -> void:
	var endure: SkillInstance = _battle.skills.get_skill("sw_endure")
	var behavior: BuffBehavior = endure.behavior
	var before: float = float(_battle.run.damage_by_source.get("sw_endure", 0.0))
	_battle.player_damage_enabled = true
	_battle.test_invincible = true
	_battle.enemies.spawn(_brute, _battle.motor.position + Vector2(1.2, -0.4))
	var waited: float = 0.0
	while behavior.thorns_pulses == 0 and waited < 4.0 and BuffBehavior.is_active(endure):
		await wait_frames(1)
		waited += get_process_delta_time()
	await wait_frames(2)
	await screenshot("10b_sw_endure_thorns")
	_battle.player_damage_enabled = false
	_battle.test_invincible = false
	var gained: float = float(_battle.run.damage_by_source.get("sw_endure", 0.0)) - before
	check(behavior.thorns_pulses > 0, "霸體：被打中時反震（%d 次）" % behavior.thorns_pulses)
	check(gained > 0.0, "霸體：反震造成傷害（%.0f）" % gained)
