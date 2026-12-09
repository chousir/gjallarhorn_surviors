extends AutoTestScenario
## status_showcase：異常狀態的灰盒標示與效果，以及爆擊與 Miss 的傷害數字。
##
## 1. 在玩家下方排一列怪，每兩隻一組，各組施加一種狀態（燃燒、流血、凋零、凍傷、緩速、凍結、暈眩、易傷、
##    擊退、無），地上標狀態名稱。持續傷害的兩隻一隻 9 層（上排）、一隻 1 層（下排），顏色深淺不同
##    （10 層會觸發滿層效果，所以用 9 層）。截圖看顏色；之後檢查效果：持續傷害扣血、凍傷 9 層慢 9%、
##    凍結與暈眩不動、緩速走得比無狀態的慢、擊退被推開、易傷受到的傷害較高。
## 1b. 滿層效果：燃燒疊滿爆燃、凍傷疊滿凍結並放出碎裂波，截圖看旁邊的怪跳出的數字與凍結的顏色。
## 2. 爆擊與 Miss：把爆擊率與迴避率拉到上限，讓怪圍住玩家，截圖看金色的爆擊數字與玩家頭上的 Miss。
## 情境只用來看畫面與確認接線；每種狀態的規則在 tests/unit/test_enemy_statuses.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261114
const STATUSES: PackedStringArray = [
	"burn",
	"bleed",
	"poison",
	"frostbite",
	"slow",
	"freeze",
	"stun",
	"vulnerable",
	"knockback",
	"none"
]
const ROW_LEFT: float = -15.3
const ROW_SPACING: float = 3.4
const ROW_Z: PackedFloat32Array = [5.0, 6.6]
const LABEL_Z: float = 8.6
const DURATION: float = 20.0
const DOT_DAMAGE: float = 12.0
## 上排的層數；單層跳傷除以疊層倍率，每跳和 1 層的一樣（才不會一下就死、索引跟著變）。
const HIGH_STACKS: int = 9
const DOTS: Dictionary[String, int] = {
	"burn": EnemyStatuses.Dot.BURN,
	"bleed": EnemyStatuses.Dot.BLEED,
	"poison": EnemyStatuses.Dot.POISON,
	"frostbite": EnemyStatuses.Dot.FROSTBITE,
}
## 滿層效果那一段：中間一隻疊滿，旁邊兩隻吃爆燃或碎裂波。
const FULL_CENTERS: PackedVector2Array = [Vector2(-5.0, 5.5), Vector2(5.0, 5.5)]
const FULL_NEIGHBORS: PackedVector2Array = [Vector2(-1.2, 0.9), Vector2(1.2, 0.9)]
const SLOW_FACTOR: float = 0.4
const VULNERABLE_AMOUNT: float = 0.5
const KNOCK_DISTANCE: float = 3.0
const SHOT_AFTER: float = 0.6
const CHECK_AFTER: float = 1.6
const EPSILON: float = 0.01
## 凍結、暈眩的怪被路過的怪擠動的容許位移（D-12 軟碰撞；自己走的話 1 秒就超過 2）。
const JOSTLE_LIMIT: float = 0.2
## 爆擊與 Miss 那一段圍住玩家的慢而硬數量。
const RING_BRUTES: int = 4

var _arena: Arena
var _battle: Battle
var _starts: PackedVector2Array = []
var _labels: Array[Label3D] = []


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
	_battle.combat_enabled = false
	_battle.player_damage_enabled = false
	_battle.enemies.clear()
	await _status_row()
	await _full_stacks()
	await _crit_and_miss()


# ---- 1. 各種狀態 ----


func _status_row() -> void:
	var enemies: EnemyManager = _battle.enemies
	var grunt: int = enemies.type_index_of("mob_test_grunt")
	for group: int in STATUSES.size():
		var x: float = ROW_LEFT + ROW_SPACING * group
		for z: float in ROW_Z:
			enemies.spawn(grunt, Vector2(x, z))
		_add_label(tr("STATUS_%s" % STATUSES[group].to_upper()), Vector3(x, 0.05, LABEL_Z))
	_add_label("×%d" % HIGH_STACKS, Vector3(ROW_LEFT - 1.6, 0.05, ROW_Z[0]))
	_add_label("×1", Vector3(ROW_LEFT - 1.6, 0.05, ROW_Z[1]))
	# 先走一步讓牠們進入空間雜湊格、決定方向，再施加狀態。
	await wait_frames(2)
	var statuses: EnemyStatuses = enemies.statuses
	for index: int in enemies.count:
		_starts.append(enemies.positions[index])
		_apply(statuses, int(index / 2.0), index, grunt)
	await wait_seconds(SHOT_AFTER)
	# 擊退在 0.2 秒內完成，之後怪又會走回來，所以在這裡檢查。
	var knock: int = STATUSES.find("knockback") * 2
	var pushed: float = enemies.positions[knock].y - _starts[knock].y
	check(pushed > KNOCK_DISTANCE * 0.5, "擊退：被往下推開（%.2f）" % pushed)
	await screenshot("01_statuses")
	await wait_frames(3)
	await wait_seconds(CHECK_AFTER - SHOT_AFTER)
	_check_effects(grunt)
	await screenshot("02_status_effects")
	await wait_frames(3)


func _apply(statuses: EnemyStatuses, group: int, index: int, grunt: int) -> void:
	if DOTS.has(STATUSES[group]):
		var stacks: int = HIGH_STACKS if index % 2 == 0 else 1
		statuses.apply_dot(
			index,
			DOTS[STATUSES[group]],
			DOT_DAMAGE / Formulas.dot_stack_multiplier(stacks, 0.2),
			DURATION,
			"showcase",
			ElementIds.NEUTRAL,
			stacks
		)
		return
	match STATUSES[group]:
		"slow":
			statuses.apply_slow(index, grunt, SLOW_FACTOR, DURATION)
		"freeze":
			statuses.apply_freeze(index, grunt, DURATION)
		"stun":
			statuses.apply_stun(index, grunt, DURATION)
		"vulnerable":
			statuses.apply_vulnerable(index, VULNERABLE_AMOUNT, DURATION)
		"knockback":
			statuses.apply_knockback(index, grunt, Vector2(0.0, 1.0), KNOCK_DISTANCE)


func _check_effects(grunt: int) -> void:
	var enemies: EnemyManager = _battle.enemies
	var max_hp: float = enemies.type_max_hp[grunt]
	var moved: PackedFloat32Array = []
	for index: int in enemies.count:
		moved.append(enemies.positions[index].distance_to(_starts[index]))
	for group: int in 4:
		var index: int = group * 2
		check(
			enemies.hp[index] < max_hp,
			"%s：持續傷害扣血（%.0f／%.0f）" % [STATUSES[group], enemies.hp[index], max_hp]
		)
	var none: int = STATUSES.find("none") * 2
	var slow: int = STATUSES.find("slow") * 2
	check(moved[none] > 1.0, "無狀態的怪有在走（%.2f）" % moved[none])
	check(moved[slow] < moved[none] * 0.7, "緩速的走得比較慢（%.2f vs %.2f）" % [moved[slow], moved[none]])
	# 凍結、暈眩：自己不會走（速度為零）。軟碰撞（D-12）下路過的怪會把牠擠動一點點，所以位移只要求很小。
	for status: String in ["freeze", "stun"]:
		var index: int = STATUSES.find(status) * 2
		check(
			enemies.velocities[index] == Vector2.ZERO and moved[index] < JOSTLE_LIMIT,
			"%s：自己不動（速度 %s、位移 %.3f）" % [status, enemies.velocities[index], moved[index]]
		)
	var frost: int = STATUSES.find("frostbite") * 2
	check(
		absf(enemies.statuses.speed_factor(frost) - (1.0 - 0.01 * HIGH_STACKS)) < EPSILON,
		"凍傷 %d 層：速度 × %.2f" % [HIGH_STACKS, enemies.statuses.speed_factor(frost)]
	)
	var vulnerable: int = STATUSES.find("vulnerable") * 2
	var hits: HitLog = HitLog.new()
	hits.strike(enemies, vulnerable, 10.0, "showcase")
	check(
		absf(hits.amounts[0] - 10.0 * (1.0 + VULNERABLE_AMOUNT)) < EPSILON,
		"易傷：10 → %.1f" % hits.amounts[0]
	)
	var shader_flags: int = 0
	for index: int in enemies.count:
		shader_flags |= enemies.statuses.flags[index]
	check((shader_flags & EnemyStatuses.FLAG_FREEZE) != 0, "凍結旗標仍在（顯示用）")
	check(
		_battle.damage_numbers.total_spawned > 0,
		"持續傷害跳出數字（%d 個）" % _battle.damage_numbers.total_spawned
	)


# ---- 1b. 滿層效果 ----


func _full_stacks() -> void:
	var enemies: EnemyManager = _battle.enemies
	enemies.clear()
	for label: Label3D in _labels:
		label.queue_free()
	_labels.clear()
	var grunt: int = enemies.type_index_of("mob_test_grunt")
	var centers: PackedInt32Array = []
	for center: Vector2 in FULL_CENTERS:
		centers.append(enemies.spawn(grunt, center))
		for offset: Vector2 in FULL_NEIGHBORS:
			enemies.spawn(grunt, center + offset)
		enemies.hp.fill(1.0e6)
	_add_label(tr("STATUS_BURN"), Vector3(FULL_CENTERS[0].x, 0.05, LABEL_Z))
	_add_label(tr("STATUS_FROSTBITE"), Vector3(FULL_CENTERS[1].x, 0.05, LABEL_Z))
	await wait_frames(2)
	var statuses: EnemyStatuses = enemies.statuses
	var max_stacks: int = statuses.max_stacks
	statuses.apply_dot(
		centers[0], EnemyStatuses.Dot.BURN, DOT_DAMAGE, DURATION, "showcase", 0, max_stacks
	)
	statuses.apply_dot(
		centers[1], EnemyStatuses.Dot.FROSTBITE, DOT_DAMAGE, DURATION, "showcase", 0, max_stacks
	)
	await wait_frames(3)
	var effects: DotEffects = _battle.dot_effects
	check(effects.bursts >= 1, "燃燒疊滿：爆燃（%d 次）" % effects.bursts)
	check(
		(
			statuses.dot_stacks[centers[0] * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN]
			== max_stacks - 5
		),
		"爆燃後扣 5 層"
	)
	check(effects.shatter_waves == 1, "凍傷疊滿：碎裂波（%d 次）" % effects.shatter_waves)
	check(statuses.freeze_remaining[centers[1]] > 0.0, "凍傷疊滿：凍結")
	# 等受擊閃白退掉，才看得到凍結的顏色（凍結 0.8 秒）。
	await wait_seconds(0.3)
	await screenshot("03_full_stacks")
	await wait_frames(3)


# ---- 2. 爆擊與 Miss ----


func _crit_and_miss() -> void:
	_battle.enemies.clear()
	var stats: CharacterStats = _battle.stats
	stats.block.add_modifier(Modifier.flat(StatIds.CRIT_BONUS, 1.0, "showcase"))
	stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, 1.0, "showcase"))
	check(stats.crit_rate() >= 1.0, "爆擊率 100%")
	var evasion_cap: float = stats.caps.limit(StatCaps.EVASION)
	check(
		absf(stats.evasion_rate() - evasion_cap) < EPSILON,
		"迴避率 %.0f%%（上限，caps.evasion）" % (evasion_cap * 100.0)
	)
	_battle.combat_enabled = true
	_battle.player_damage_enabled = true
	var enemies: EnemyManager = _battle.enemies
	var brute: int = enemies.type_index_of("mob_test_brute")
	var center: Vector2 = _battle.motor.position
	# 只放貼身那一圈站得下的數量：10 隻慢而硬圍成對稱的一圈時會互相卡住，沒有一隻
	# 碰得到玩家（揮砍是單體，要先打死好幾隻圈才會縮小）。
	for k: int in RING_BRUTES:
		enemies.spawn(brute, center + Vector2.from_angle(TAU * k / RING_BRUTES) * 3.0)
	var waited: float = 0.0
	var misses: int = 0
	var crits: int = 0
	while waited < 4.0 and (misses == 0 or crits == 0):
		await wait_frames(1)
		waited += get_process_delta_time()
		misses += _battle.step_misses
		for k: int in _battle.hits.size():
			crits += _battle.hits.crits[k]
	check(misses > 0, "有 Miss（%d 次）" % misses)
	check(crits > 0, "有爆擊（%d 次）" % crits)
	# 等下一次揮砍再截圖，畫面上才看得到金色的爆擊數字。
	var attack: BasicAttack = _battle.attack
	var swings: int = attack.attack_count
	waited = 0.0
	while attack.attack_count == swings and waited < 2.0:
		await wait_frames(1)
		waited += get_process_delta_time()
	await wait_frames(2)
	await screenshot("04_crit_and_miss")


func _add_label(text: String, at: Vector3) -> void:
	var label: Label3D = Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 12
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = at
	_arena.add_child(label)
	_labels.append(label)
