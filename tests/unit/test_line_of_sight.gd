extends GutTest
## 視線（D-10）：瞬發的技能與普攻打不到牆後的怪；區域技能例外。
## 地圖只有一道牆：x 1.6～2.0、z −4～4（中心 (1.8, 0)、0.4 × 8）。玩家預設站在 (0, 0) 的牆左側。
## 職業數值自訂（ATK／MATK 40、素質全 0：沒有爆擊），怪物用 data/monsters/，都暈眩不動。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const WALL_MAP: Dictionary = {
	"bounds": {"min": [-30.0, -30.0], "max": [30.0, 30.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [{"shape": "box", "center": [1.8, 0.0], "size": [0.4, 8.0], "height": 2.0}],
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-30.0, -30.0], "max": [30.0, 30.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const ATTRIBUTES: Dictionary = {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
const SWORDSMAN: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"default_weapon": "one_hand_sword",
	"default_shield": false,
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": ATTRIBUTES,
	"test_weapon": {"equipment_atk": 40.0},
	"basic_attack": "sw_basic",
}
const MAGE: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"default_weapon": "staff",
	"default_shield": false,
	"base_hp": 60.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": ATTRIBUTES,
	"test_weapon": {"equipment_matk": 40.0},
	"basic_attack": "mg_basic",
}
## 牆後、緊貼牆的位置（慢而硬半徑 0.75：身體從 x 2.05 起，離玩家中心 2.05，在揮砍射程 2.8 內）。
const BEHIND_WALL: Vector2 = Vector2(2.8, 0.0)
## 只檢查這些「瞬發、從玩家出手」的命中（投射物本來就會被牆擋；持續傷害不看）。
const INSTANT_FROM_PLAYER: PackedStringArray = ["sw_basic", "sw_bash", "sw_flame_burst", LINE_SKILL]
## 直線（line）行為的測試用技能：資料裡已經沒有用直線的技能（長矛貫刺 M-01 刪了），行為留給 2 轉。
const LINE_SKILL: String = "test_line"

var _battle: Battle
var _brute: int = 0


func _make(class_data: Dictionary, layout: Dictionary = WALL_MAP) -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(layout),
		class_data,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(8),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, class_data)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_brute = _battle.enemies.type_index_of("mob_test_brute")


func _silence_basic() -> void:
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = 999.0


func _learn(skill_id: String) -> SkillInstance:
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
	assert_not_null(skill, "學會 %s" % skill_id)
	return skill


## 學會測試用的直線技能（寬 1.2、射程 6、冷卻 4 秒的物理直刺）。
func _learn_line() -> SkillInstance:
	var data: Dictionary = GameData.get_skill("sw_bash").duplicate(true)
	(
		data
		. merge(
			{
				"id": LINE_SKILL,
				"behavior": "line",
				"target_rule": "line",
				"base_multiplier": 2.6,
				"base_cooldown": 4.0,
				"range": 6.0,
				"params": {"width": 1.2},
				"on_hit": [],
			},
			true
		)
	)
	var skill: SkillInstance = _battle.learn_skill(data)
	assert_not_null(skill, "學會直線技能")
	return skill


## 生成一隻暈眩很久的慢而硬（不會走動），回傳索引。
func _dummy(at: Vector2, type: int = -1) -> int:
	if type < 0:
		type = _brute
	var index: int = _battle.enemies.spawn(type, at)
	_battle.enemies.statuses.apply_stun(index, type, 999.0)
	# 小隻的怪血少，一下就死（索引會被移除）：血量一律拉到慢而硬的，檢查才讀得到同一隻。
	_battle.enemies.hp[index] = _battle.enemies.type_max_hp[_brute]
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


## 目前還在顯示的光束終點。
func _line_ends() -> PackedVector2Array:
	var effects: SkillEffects = _battle.effects
	var result: PackedVector2Array = []
	for slot: int in SkillEffects.CAPACITY:
		if effects.kinds[slot] == SkillEffects.KIND_LINE and effects.is_active(slot):
			result.append(effects.ends[slot])
	return result


func _untouched(index: int) -> bool:
	return is_equal_approx(_battle.enemies.hp[index], _battle.enemies.type_max_hp[_brute])


# ---- 幾何 ----


func test_map_line_of_sight_and_sight_end() -> void:
	var map: ArenaMap = ArenaMap.from_layout(WALL_MAP)
	map.add_circle(Vector2(-6.0, 0.0), 1.0)
	assert_false(map.line_of_sight(Vector2(0.0, 0.0), Vector2(4.0, 0.0)), "穿過牆")
	assert_false(map.line_of_sight(Vector2(0.0, 3.9), Vector2(4.0, 3.9)), "穿過牆的一端")
	assert_true(map.line_of_sight(Vector2(0.0, -5.0), Vector2(4.0, -5.0)), "從牆端外面繞過")
	assert_true(map.line_of_sight(Vector2(0.0, 4.0), Vector2(4.0, 4.0)), "剛好擦過牆面不算擋住")
	assert_true(map.line_of_sight(Vector2(0.0, 0.0), Vector2(1.5, 0.0)), "停在牆前")
	assert_false(map.line_of_sight(Vector2(-4.0, 0.0), Vector2(-8.0, 0.5)), "穿過圓柱")
	assert_true(map.line_of_sight(Vector2(-4.0, 1.5), Vector2(-8.0, 1.5)), "從圓柱旁邊過")
	assert_false(
		map.segment_clear(Vector2(0.0, 0.0), Vector2(4.0, 0.0), 0.1), "對照：segment_clear 也說擋住"
	)
	var end: Vector2 = map.sight_end(Vector2(0.0, 0.0), Vector2(6.0, 0.0))
	assert_almost_eq(end.x, 1.6, 0.01, "視線停在牆面")
	assert_eq(map.sight_end(Vector2(0.0, -5.0), Vector2(6.0, -5.0)), Vector2(6.0, -5.0), "沒擋住時到終點")
	var circle_end: Vector2 = map.sight_end(Vector2(-4.0, 0.0), Vector2(-9.0, 0.0))
	assert_almost_eq(circle_end.x, -5.0, 0.01, "視線停在圓柱表面")
	assert_true(map.obstacle_within(Vector2(0.0, 0.0), 1.7), "1.7 內碰到牆")
	assert_false(map.obstacle_within(Vector2(0.0, 0.0), 1.5), "1.5 內沒有障礙物")


# ---- 索敵 ----


func test_only_target_behind_wall_holds_fire() -> void:
	_make(SWORDSMAN)
	var bash: SkillInstance = _learn("sw_bash")
	var hidden: int = _dummy(BEHIND_WALL)
	_run(1.0)
	assert_eq(_battle.attack.attack_count, 0, "揮砍不出手")
	assert_eq(_battle.attack.cooldown, 0.0, "揮砍停在就緒")
	assert_eq(bash.cast_count, 0, "狂擊不出手")
	assert_eq(bash.cooldown_remaining, 0.0, "狂擊停在就緒")
	assert_true(_untouched(hidden), "牆後的怪沒受傷")
	# 走到牆的另一側：一看得到就立刻出手。
	_battle.motor.position = Vector2(4.6, 0.0)
	_run(DELTA)
	assert_eq(_battle.attack.attack_count, 1, "看得到就立刻揮砍")
	assert_eq(bash.cast_count, 1, "看得到就立刻狂擊")
	assert_false(_untouched(hidden), "受傷了")


func test_mage_holds_fire_when_target_is_behind_wall() -> void:
	_make(MAGE)
	var bolt: SkillInstance = _learn("mg_fire_bolt")
	var hidden: int = _dummy(Vector2(6.0, 0.0))
	_run(1.0)
	assert_eq(_battle.attack.attack_count, 0, "魔力彈不出手")
	assert_eq(_battle.projectiles.count, 0, "沒有投射物")
	assert_eq(bolt.cast_count, 0, "火矢不出手")
	assert_false(bolt.casting, "也沒有開始詠唱")
	assert_true(_untouched(hidden), "牆後的怪沒受傷")


func test_visible_normal_beats_elite_behind_wall() -> void:
	var monsters: Array[Dictionary] = [
		{"id": "mob_a", "max_hp": 10.0, "move_speed": 1.0, "radius": 0.5, "contact_damage": 1.0},
		{
			"id": "mob_b",
			"max_hp": 10.0,
			"move_speed": 1.0,
			"radius": 0.5,
			"contact_damage": 1.0,
			"rank": "elite"
		},
	]
	var config: Dictionary = GameData.get_balance_section("enemies")
	var enemies: EnemyManager = EnemyManager.new(ArenaMap.from_layout(WALL_MAP), monsters, config)
	var elite: int = enemies.spawn(1, Vector2(2.6, 0.0))
	var far_normal: int = enemies.spawn(0, Vector2(-7.0, 0.0))
	enemies.grid.rebuild(enemies.positions, enemies.count)
	assert_eq(Targeting.best_target(enemies, Vector2.ZERO, 10.0), far_normal, "打牆前遠的一般怪")
	assert_eq(
		Targeting.best_targets(enemies, Vector2.ZERO, 10.0, 2),
		PackedInt32Array([far_normal]),
		"多目標也不含牆後的菁英"
	)
	assert_eq(Targeting.best_target(enemies, Vector2(4.0, 0.0), 10.0), elite, "從牆的另一側看：菁英優先")
	# 同一個規則經過技能：火矢打牆前的那隻。
	_make(MAGE)
	_silence_basic()
	_learn("mg_fire_bolt")
	var near_hidden: int = _dummy(BEHIND_WALL)
	var far_visible: int = _dummy(Vector2(-6.0, 0.0))
	_run(1.0)
	assert_true(_untouched(near_hidden), "牆後近的沒受傷")
	assert_false(_untouched(far_visible), "牆前遠的被打")


func test_multi_target_hits_only_visible() -> void:
	_make(MAGE)
	_silence_basic()
	var data: Dictionary = GameData.get_skill("mg_fire_bolt").duplicate(true)
	data["id"] = "test_multi"
	data["behavior"] = "multi"
	data["base_cast"] = 0.0
	data["on_hit"] = []
	(data["params"] as Dictionary)["count"] = 4
	var multi: SkillInstance = _battle.learn_skill(data)
	assert_eq(multi.count(), 4, "要 4 個目標")
	var hidden: PackedInt32Array = [_dummy(BEHIND_WALL), _dummy(Vector2(3.0, 2.5))]
	var visible: PackedInt32Array = [_dummy(Vector2(-3.0, 0.0)), _dummy(Vector2(-3.0, 3.0))]
	_run(DELTA * 2.0)
	assert_eq(multi.cast_count, 1, "施放一次")
	for index: int in visible:
		assert_false(_untouched(index), "看得到的 %d 被打" % index)
	for index: int in hidden:
		assert_true(_untouched(index), "牆後的 %d 沒受傷" % index)
	assert_eq(_line_ends().size(), 2, "只有兩道光束")


func test_chain_lightning_does_not_jump_through_wall() -> void:
	_make(MAGE)
	_silence_basic()
	_learn("mg_chain_lightning")
	_battle.motor.position = Vector2(-2.0, 0.0)
	var first: int = _dummy(Vector2(0.6, 0.0))
	var hidden: int = _dummy(BEHIND_WALL)
	var around: int = _dummy(Vector2(0.6, -3.5))
	_run(2.0)
	assert_false(_untouched(first), "第一跳")
	assert_false(_untouched(around), "跳到同一側較遠的那隻")
	assert_true(_untouched(hidden), "不跳到牆的另一側（雖然它最近）")


func test_line_stops_at_wall() -> void:
	_make(SWORDSMAN)
	_silence_basic()
	_learn_line()
	_battle.motor.position = Vector2(-1.5, 0.0)
	var front: int = _dummy(Vector2(0.5, 0.0))
	var hidden: int = _dummy(BEHIND_WALL)
	_run(DELTA * 2.0)
	assert_false(_untouched(front), "牆前的被刺中")
	assert_true(_untouched(hidden), "牆後的沒事（直線截在牆面）")
	var ends: PackedVector2Array = _line_ends()
	assert_eq(ends.size(), 1, "一道光束")
	if ends.size() == 1:
		assert_almost_eq(ends[0].x, 1.6, 0.01, "光束畫到牆面為止")


# ---- 範圍 ----


func _flame_burst_hp(layout: Dictionary) -> PackedFloat32Array:
	_make(SWORDSMAN, layout)
	_silence_basic()
	var burst: SkillInstance = _learn("sw_flame_burst")
	var front: int = _dummy(Vector2(-1.5, 0.0))
	var back: int = _dummy(BEHIND_WALL)
	# 現行資料的詠唱時間（M-40：2.0 秒）之後再等一下；冷卻比這段長，只會放一次。
	_run(burst.cast_time(_battle.stats) + 0.5)
	assert_eq(burst.cast_count, 1, "烈焰爆斬施放一次")
	return PackedFloat32Array([_battle.enemies.hp[front], _battle.enemies.hp[back]])


func test_flame_burst_against_wall_and_in_open() -> void:
	var walled: PackedFloat32Array = _flame_burst_hp(WALL_MAP)
	var max_hp: float = _battle.enemies.type_max_hp[_brute]
	assert_lt(walled[0], max_hp, "牆前的受傷")
	assert_eq(walled[1], max_hp, "牆後的不受傷")
	var open: PackedFloat32Array = _flame_burst_hp(OPEN_MAP)
	assert_eq(open[0], walled[0], "空地：同一位置的傷害與有牆時相同")
	assert_eq(open[1], open[0], "空地：兩隻都打到，傷害一樣")


func test_cleave_and_fireball_explosion_respect_wall() -> void:
	# 橫掃是揮砍的被動：開到 3 級，扇形內、牆後的怪不受波及。
	# 扇形只有 40°，目標與旁邊那隻用小隻的（不互相重疊），三隻都在扇形內，只有牆後那隻看不到；
	# 同樣擺法在空地上三隻都受傷（牆後那隻不受傷不是因為在射程或扇形外）。
	for layout: Dictionary in [OPEN_MAP, WALL_MAP]:
		var walled: bool = layout == WALL_MAP
		_make(SWORDSMAN, layout)
		_battle.attack.set_passive(GameData.passives["passive_cleave"], 3)
		_battle.motor.position = Vector2(-0.4, 0.0)
		var runner: int = _battle.enemies.type_index_of("mob_test_runner")
		var aim: int = _dummy(Vector2(0.5, 0.25), runner)
		var beside: int = _dummy(Vector2(0.9, -0.35), runner)
		var hidden: int = _dummy(BEHIND_WALL)
		_run(DELTA * 2.0)
		assert_false(_untouched(aim), "揮砍打中目標")
		assert_false(_untouched(beside), "扇形內、看得到的被橫掃波及")
		assert_eq(_untouched(hidden), walled, "在扇形內：有牆時不受傷、空地上受傷（牆：%s）" % walled)
	# 火球的爆炸：從命中點看不到的怪不受影響。
	_make(MAGE)
	_silence_basic()
	_learn("mg_fire_ball")
	_battle.motor.position = Vector2(-5.0, 0.0)
	var struck: int = _dummy(Vector2(0.6, 0.0))
	var near_blast: int = _dummy(Vector2(0.6, 2.0))
	var behind: int = _dummy(BEHIND_WALL)
	_run(2.5)
	assert_false(_untouched(struck), "直接命中")
	assert_false(_untouched(near_blast), "同一側的被爆炸波及")
	assert_true(_untouched(behind), "牆後的沒被爆炸波及")


func test_blizzard_zone_reaches_behind_wall() -> void:
	_make(MAGE)
	_silence_basic()
	_learn("mg_blizzard")
	_battle.motor.position = Vector2(-3.0, 0.0)
	var target: int = _dummy(Vector2(0.6, 0.0))
	var behind: int = _dummy(BEHIND_WALL)
	_run(4.0)
	assert_false(_untouched(target), "目標受傷")
	assert_false(_untouched(behind), "區域蓋到牆後：照樣受傷（區域不檢查視線）")


# ---- 移動中 ----


func test_every_instant_hit_is_visible_while_walking_around_wall() -> void:
	_make(SWORDSMAN)
	for skill_id: String in ["sw_bash", "sw_flame_burst"]:
		_learn(skill_id)
	_learn_line()
	_battle.attack.set_passive(GameData.passives["passive_cleave"], 3)
	for z: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		for x: float in [-1.0, 4.2]:
			var index: int = _dummy(Vector2(x, z))
			_battle.enemies.hp[index] = 1.0e9
	# 從牆左側往上走過牆端，再從牆右側走下來。
	var path: PackedVector2Array = [
		Vector2(0.6, 0.0), Vector2(0.6, -6.5), Vector2(3.0, -6.5), Vector2(3.0, 2.0)
	]
	var speed: float = 3.0
	var hits_left: int = 0
	var hits_right: int = 0
	var violations: int = 0
	for leg: int in path.size() - 1:
		var from: Vector2 = path[leg]
		var to: Vector2 = path[leg + 1]
		var steps: int = ceili(from.distance_to(to) / (speed * DELTA))
		for k: int in steps + 1:
			_battle.motor.position = from.lerp(to, float(k) / float(steps))
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
			var hits: HitLog = _battle.hits
			for h: int in hits.size():
				if hits.damage_types[h] == HitLog.TYPE_DOT:
					continue
				if not INSTANT_FROM_PLAYER.has(hits.sources[h]):
					continue
				if hits.positions[h].x < 1.6:
					hits_left += 1
				else:
					hits_right += 1
				if not _battle.map.line_of_sight(_battle.motor.position, hits.positions[h]):
					violations += 1
	assert_gte(hits_left, 5, "牆左側的怪有被打（%d 下）" % hits_left)
	assert_gte(hits_right, 5, "牆右側的怪有被打（%d 下）" % hits_right)
	assert_eq(violations, 0, "每一下命中時，玩家都看得到被打的怪")
