extends "res://tests/fixtures/baseline_test.gd"
## 普攻的被動（D-09 修訂、SX-14、SX-16）：橫掃（揮砍波及前方扇形內的其他怪）與
## 貫穿魔彈（魔力彈的貫穿機率）。預設都關閉；資料在 data/classes/ 的 passives。
## 職業數值自訂（ATK／MATK 40、素質全 0，沒有爆擊），怪物用 data/monsters/。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const POWER: float = 40.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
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
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
## 橫掃的測試站位（玩家在原點、主目標在右方；慢而硬半徑 0.75，玩家半徑 0.45）。
## 站位照 150 度的扇形設計，幾何測試用 _wide_cleave()（資料的張角 40 度另外驗證）。
const CLEAVE_POINTS: Array[Vector2] = [
	Vector2(1.6, 0.0),  # 0：主目標（最近）
	Vector2(1.5, 2.0),  # 1：右下 53 度左右，在扇形內
	Vector2(0.3, -2.4),  # 2：右上 83 度左右，身體的一部分進入扇形（半角 75 + 身體 18 度左右）
	Vector2(-3.0, 0.5),  # 3：正後方，不在扇形內
	Vector2(-1.2, 2.3),  # 4：左下 118 度左右，不在扇形內
	Vector2(3.7, 0.0),  # 5：射程外（身體邊緣 2.95 > 2.8）
]

var _battle: Battle
var _brute: int = 0


func _make(class_data: Dictionary) -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		class_data,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(4),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, class_data)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_brute = _battle.enemies.type_index_of("mob_test_brute")


## 生成一隻暈眩很久的慢而硬（不會走動），回傳索引。
func _dummy(at: Vector2) -> int:
	var index: int = _battle.enemies.spawn(_brute, at)
	_battle.enemies.statuses.apply_stun(index, _brute, 999.0)
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


func _lost(index: int) -> float:
	return _battle.enemies.type_max_hp[_brute] - _battle.enemies.hp[index]


func _passive(id: String) -> Dictionary:
	return GameData.passives[id]


## 橫掃的資料，但扇形 150 度（CLEAVE_POINTS 的站位用）。
func _wide_cleave() -> Dictionary:
	var data: Dictionary = _passive("passive_cleave").duplicate()
	data["arc_deg"] = 150.0
	return data


# ---- 預設與設定 ----


func test_passives_are_off_by_default() -> void:
	for class_id: String in ["swordsman", "mage"]:
		var class_data: Dictionary = GameData.get_class_data(class_id)
		assert_eq(class_data.get("pre_talent_passives"), {}, "%s 的暫用被動是空的" % class_id)
		_make(class_data)
		_battle.attack.apply_passives(GameData.passives, class_data.get("pre_talent_passives", {}))
		assert_eq(_battle.attack.passive_levels.size(), 0, "%s 沒有被動" % class_id)
		assert_eq(_battle.attack.cleave_ratio, 0.0, "%s 沒有橫掃" % class_id)
		assert_eq(_battle.attack.pierce_chance(), 0.0, "%s 沒有貫穿" % class_id)


func test_set_passive_levels_and_wrong_class() -> void:
	_make(SWORDSMAN)
	var attack: BasicAttack = _battle.attack
	attack.set_passive(_passive("passive_pierce"), 3)
	assert_eq(attack.pierce_bonus, 0.0, "貫穿魔彈不是揮砍的被動：沒有效果")
	assert_eq(attack.passive_levels.size(), 0, "也不記等級")
	var ratios: PackedFloat32Array = [0.4, 0.6, 0.8]
	for level: int in [1, 2, 3]:
		attack.set_passive(_passive("passive_cleave"), level)
		assert_almost_eq(attack.cleave_ratio, ratios[level - 1], EPSILON, "橫掃 %d 級的比例" % level)
		assert_eq(attack.passive_levels["passive_cleave"], level, "記下等級")
	assert_almost_eq(attack.cleave_half_arc, deg_to_rad(20.0), EPSILON, "扇形 40 度")
	attack.set_passive(_passive("passive_cleave"), 9)
	assert_eq(attack.passive_levels["passive_cleave"], 3, "超過上限以 3 級計")
	attack.set_passive(_passive("passive_cleave"), 0)
	assert_eq(attack.cleave_ratio, 0.0, "0 級 = 關閉")
	assert_false(attack.passive_levels.has("passive_cleave"), "不再記等級")
	# 一次套用一組（data/classes/ 的 pre_talent_passives 的格式）。
	attack.apply_passives(GameData.passives, {"passive_cleave": 2, "passive_pierce": 1})
	assert_almost_eq(attack.cleave_ratio, 0.6, EPSILON, "套用一組：橫掃 2 級")
	assert_eq(attack.pierce_bonus, 0.0, "別的職業的被動略過")


# ---- 橫掃 ----


## 1／2／3 級：主目標受一次 ATK × 1.0，扇形內的其他怪各受 ATK × 40%／60%／80%；
## 背後的、射程外的不受傷。0 級時只打主目標。
func test_cleave_splashes_others_in_the_arc() -> void:
	var ratios: PackedFloat32Array = [0.0, 0.4, 0.6, 0.8]
	for level: int in 4:
		_make(SWORDSMAN)
		_battle.attack.set_passive(_wide_cleave(), level)
		for point: Vector2 in CLEAVE_POINTS:
			_dummy(point)
		_run(DELTA)
		var label: String = "橫掃 %d 級" % level
		assert_eq(_battle.attack.attack_count, 1, "%s：出手一次" % label)
		assert_almost_eq(_lost(0), POWER, EPSILON, "%s：主目標只受一次 ATK × 1.0" % label)
		for index: int in [1, 2]:
			assert_almost_eq(
				_lost(index), POWER * ratios[level], EPSILON, "%s：扇形內的 %d" % [label, index]
			)
		for index: int in [3, 4, 5]:
			assert_eq(_lost(index), 0.0, "%s：背後或射程外的 %d 不受傷" % [label, index])
		var hits: HitLog = _battle.hits
		assert_eq(hits.size(), 1 if level == 0 else 3, "%s：命中數" % label)
		for k: int in hits.size():
			assert_eq(hits.sources[k], "sw_basic", "%s：都記在揮砍名下" % label)
			assert_eq(hits.splash[k], 0 if hits.indices[k] == 0 else 1, "%s：只有其他怪標成波及" % label)
		assert_eq(_battle.attack.cleave_count, 0 if level == 0 else 1, "%s：扇形顯示次數" % label)
		assert_eq(_battle.attack.last_cleave_hits, 0 if level == 0 else 2, "%s：波及數" % label)
		assert_almost_eq(_battle.attack.aim, Vector2.RIGHT, Vector2(EPSILON, EPSILON), "朝主目標")


## 貼在玩家身上的怪不論方向都會被波及（揮刀的人身邊沒有死角，同原本的扇形判定）。
func test_cleave_hits_enemy_touching_the_player_from_behind() -> void:
	_make(SWORDSMAN)
	_battle.attack.set_passive(_wide_cleave(), 1)
	# 主目標在前方、中心距離 1.0（最近）；背後那隻中心距離 1.15，在貼身的範圍（0.75 + 0.45 = 1.2）內。
	var target: int = _dummy(Vector2(1.0, 0.0))
	var touching: int = _dummy(Vector2(-1.15, 0.0))
	_run(DELTA)
	assert_almost_eq(_lost(target), POWER, EPSILON, "較近的是主目標")
	assert_almost_eq(_lost(touching), POWER * 0.4, EPSILON, "貼身的怪在背後也被波及")


## 有數量卡時：額外的目標照舊各受一次完整傷害；扇形只跟著第一個目標，已經打過的怪不重複。
func test_cleave_with_count_affix_never_hits_twice() -> void:
	_make(SWORDSMAN)
	_battle.attack.set_passive(_wide_cleave(), 2)
	_battle.attack.add_affix(SkillInstance.AFFIX_TARGETS, 1.0)
	# 中心距離：1.6、2.42、2.5、3.04。前兩近的是數量卡的兩個目標；第三隻在扇形內；第四隻在背後。
	var first: int = _dummy(Vector2(1.6, 0.0))
	var second: int = _dummy(Vector2(0.3, -2.4))
	var third: int = _dummy(Vector2(1.5, 2.0))
	var behind: int = _dummy(Vector2(-3.0, 0.5))
	_run(DELTA)
	assert_eq(_battle.hits.size(), 3, "兩個主目標 + 扇形內的另一隻")
	assert_almost_eq(_lost(first), POWER, EPSILON, "第一個目標：一次完整傷害")
	assert_almost_eq(_lost(second), POWER, EPSILON, "數量卡的第二個目標：一次完整傷害，不再被波及")
	assert_almost_eq(_lost(third), POWER * 0.6, EPSILON, "扇形內的第三隻：60%")
	assert_eq(_lost(behind), 0.0, "背後的不受傷")


## 神祇維達（每第 4 下命中震擊）只算主目標的命中，扇形波及的不算。
func test_vidar_counts_only_primary_hits() -> void:
	_make(SWORDSMAN)
	_battle.god_table = GameData.gods
	assert_true(_battle.add_god("god_vidar"), "取得維達")
	_battle.attack.set_passive(_wide_cleave(), 3)
	for point: Vector2 in [Vector2(1.6, 0.0), Vector2(1.5, 2.0), Vector2(0.3, -2.4)]:
		var index: int = _dummy(point)
		_battle.enemies.hp[index] = 1.0e9
	var vidar: GodNthHitShock = _battle.god as GodNthHitShock
	var splashes: int = 0
	for k: int in roundi(5.5 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		for h: int in _battle.hits.size():
			splashes += _battle.hits.splash[h]
	var swings: int = _battle.attack.attack_count
	assert_gte(swings, 5, "揮了至少 5 刀（%d）" % swings)
	assert_eq(splashes, swings * 2, "每一刀波及兩隻")
	assert_eq(vidar.hit_count, swings, "維達只算主目標：每刀一下")
	assert_eq(vidar.shocks, floori(swings / 4.0), "每第 4 刀震擊一次")


func test_cleave_tooltip_line() -> void:
	_make(SWORDSMAN)
	assert_false("\n".join(SkillTooltip.basic_lines(_battle)).contains("橫掃"), "沒有被動時不寫")
	_battle.attack.set_passive(_passive("passive_cleave"), 2)
	assert_string_contains(
		"\n".join(SkillTooltip.basic_lines(_battle)), "橫掃：扇形內其他敵人 60%", "tooltip 的橫掃那一行"
	)


# ---- 貫穿魔彈 ----


## 0 級不貫穿；1／2／3 級的貫穿機率 20%／35%／50%（發射出去的那一顆帶著這個機率）。
func test_pierce_passive_levels() -> void:
	var chances: PackedFloat32Array = [0.0, 0.2, 0.35, 0.5]
	for level: int in 4:
		_make(MAGE)
		_battle.attack.set_passive(_passive("passive_pierce"), level)
		assert_almost_eq(
			_battle.attack.pierce_chance(), chances[level], EPSILON, "%d 級的貫穿機率" % level
		)
		_dummy(Vector2(6.0, 0.0))
		_run(DELTA * 2.0)
		assert_eq(_battle.projectiles.count, 1, "發射一顆")
		assert_almost_eq(
			_battle.projectiles.pierce_chances[0], chances[level], EPSILON, "%d 級：魔力彈帶著貫穿機率" % level
		)
	_battle.attack.pierce_bonus = 2.0
	assert_almost_eq(_battle.attack.pierce_chance(), 0.75, EPSILON, "所有來源加總的上限 75%")


## 0 級：打到第一隻就消失。必定貫穿（把那一顆的機率直接改成 100%，繞過 75% 上限）：穿過一排三隻，
## 每隻受一次 MATK × 1.6；貫穿過自己追的目標後不再追蹤（否則會繞回去，打不到後面的）。
func test_pierce_goes_through_a_row() -> void:
	for forced: bool in [false, true]:
		_make(MAGE)
		_battle.attack.set_passive(_passive("passive_pierce"), 3 if forced else 0)
		var row: Array[int] = [
			_dummy(Vector2(4.0, 0.0)), _dummy(Vector2(6.5, 0.0)), _dummy(Vector2(9.0, 0.0))
		]
		var aside: int = _dummy(Vector2(6.5, 4.0))
		_run(DELTA * 2.0)
		assert_eq(_battle.projectiles.count, 1, "發射一顆")
		assert_eq(_battle.projectiles.homing_uids[0], _battle.enemies.uids[row[0]], "追蹤最近的那一隻")
		if forced:
			_battle.projectiles.pierce_chances[0] = 1.0
		# 之後不再出手（只看這一顆）。
		_battle.attack.cooldown = 999.0
		_run(1.0)
		var hit: float = POWER * 1.6
		assert_almost_eq(_lost(row[0]), hit, EPSILON, "第一隻受一次 MATK × 1.6")
		assert_almost_eq(_lost(row[1]), hit if forced else 0.0, EPSILON, "第二隻（貫穿 %s）" % forced)
		assert_almost_eq(_lost(row[2]), hit if forced else 0.0, EPSILON, "第三隻（貫穿 %s）" % forced)
		assert_eq(_lost(aside), 0.0, "不在線上的不受傷")


func test_pierce_tooltip_line() -> void:
	_make(MAGE)
	assert_false("\n".join(SkillTooltip.basic_lines(_battle)).contains("貫穿"), "沒有被動時不寫")
	_battle.attack.set_passive(_passive("passive_pierce"), 2)
	assert_string_contains(
		"\n".join(SkillTooltip.basic_lines(_battle)), "貫穿機率 35%", "tooltip 的貫穿那一行"
	)
