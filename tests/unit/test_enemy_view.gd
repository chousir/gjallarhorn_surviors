extends "res://tests/fixtures/baseline_test.gd"
## EnemyView 的外框：依階級掛外框材質（appearance.json 的 enemy_outline），
## 出招預備中的頭目與菁英在 custom.y 多一個 FLAG_WINDUP；頭目預備時身體縮放脈動（其他實例維持 1）、
## 換階段演出時多一個 FLAG_TRANSITION；連續技的起手預告在頭頂顯示符文（BossTellView）。

const MAP_ID: String = "map_ashen_marches"
const BODY: String = "mini_pyre_ravager"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const BOUNDS: Rect2 = Rect2(-60.0, -60.0, 120.0, 120.0)

var _battle: Battle
var _view: EnemyView


func before_each() -> void:
	super()
	use_live_data()
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)
	_battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	_battle.combat_enabled = false
	_battle.director = SpawnDirector.new(_battle, GameData.get_map(MAP_ID), GameData.balance)
	_battle.director.events.next_siege_at = INF
	_battle.director.next_elite_at = INF
	_battle.director._boss_spawned.fill(true)
	_battle.director._backlog = -1.0e9
	_battle.test_invincible = true
	_view = autofree(EnemyView.new())
	_view.setup(_battle.enemies, _battle.roster, BOUNDS)
	_view.director = _battle.director


func _type_of_rank(rank: int) -> int:
	return _battle.enemies.type_rank.find(rank)


func test_outline_follows_rank() -> void:
	var config: Dictionary = GameData.appearance[EnemyView.OUTLINE_KEY]
	var ranks: Dictionary = config["ranks"]
	assert_null(_view.outline_material(_type_of_rank(EnemyManager.RANK_NORMAL)), "一般怪沒有外框")
	var expected: Dictionary = {
		EnemyManager.RANK_ELITE: "elite",
		EnemyManager.RANK_MINIBOSS: "miniboss",
		EnemyManager.RANK_BOSS: "boss",
	}
	for rank: int in expected:
		var type: int = _type_of_rank(rank)
		assert_gt(type, -1, "名單裡有 %s" % expected[rank])
		var outline: ShaderMaterial = _view.outline_material(type)
		assert_not_null(outline, "%s 有外框" % expected[rank])
		if outline == null:
			continue
		var entry: Dictionary = ranks[expected[rank]]
		assert_eq(
			outline.get_shader_parameter(&"outline_color"),
			Color(str(entry["color"])),
			"%s 的顏色" % expected[rank]
		)
		assert_almost_eq(
			float(outline.get_shader_parameter(&"width")),
			float(entry["width"]),
			0.0001,
			"%s 的寬度" % expected[rank]
		)
		assert_almost_eq(
			float(outline.get_shader_parameter(&"windup_mix")),
			float(config["windup_mix"]),
			0.0001,
			"%s 預備時的混色" % expected[rank]
		)
	var boss: ShaderMaterial = _view.outline_material(_type_of_rank(EnemyManager.RANK_BOSS))
	var miniboss: ShaderMaterial = _view.outline_material(_type_of_rank(EnemyManager.RANK_MINIBOSS))
	assert_gt(float(boss.get_shader_parameter(&"pulse_period")), 0.0, "災主會脈動")
	assert_lt(float(boss.get_shader_parameter(&"pulse_min")), 1.0, "災主脈動時變暗")
	assert_eq(float(miniboss.get_shader_parameter(&"pulse_period")), 0.0, "頭目不脈動")
	assert_gt(
		float(boss.get_shader_parameter(&"width")),
		float(miniboss.get_shader_parameter(&"width")),
		"災主的外框比頭目粗"
	)


func test_rank_without_config_has_no_outline() -> void:
	var view: EnemyView = autofree(EnemyView.new())
	view.setup(_battle.enemies, _battle.roster, BOUNDS, {"ranks": {}})
	assert_null(view.outline_material(_type_of_rank(EnemyManager.RANK_ELITE)), "沒設定的階級沒有外框")


func test_windup_flag_does_not_overlap_statuses() -> void:
	var all_flags: int = (
		EnemyStatuses.FLAG_BURN
		| EnemyStatuses.FLAG_BLEED
		| EnemyStatuses.FLAG_POISON
		| EnemyStatuses.FLAG_SLOW
		| EnemyStatuses.FLAG_FREEZE
		| EnemyStatuses.FLAG_STUN
		| EnemyStatuses.FLAG_VULNERABLE
		| EnemyStatuses.FLAG_KNOCKBACK
		| EnemyStatuses.FLAG_ANCHORED
	)
	assert_eq(EnemyView.FLAG_WINDUP & all_flags, 0, "預備的位元不和異常狀態重疊")
	assert_gt(EnemyView.FLAG_WINDUP, all_flags, "在所有異常狀態的位元之上")


func test_boss_windup_sets_flag() -> void:
	var boss: BossController = _battle.director.place_boss(_battle, BODY, Vector2(4.0, 0.0))
	assert_not_null(boss, "頭目登場")
	var type: int = _battle.enemies.type_index_of(BODY)
	_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	_view.sync()
	assert_eq(boss.state, BossController.STATE_CHASE, "剛登場在追擊")
	assert_eq(_view.instance_flags(type, 0) & EnemyView.FLAG_WINDUP, 0, "追擊時沒有預備的位元")
	var started: bool = false
	for k: int in roundi(10.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == BossController.STATE_WINDUP:
			started = true
			break
	assert_true(started, "開始預備")
	_view.sync()
	assert_ne(_view.instance_flags(type, 0) & EnemyView.FLAG_WINDUP, 0, "預備時有預備的位元")


func test_elite_cast_sets_flag() -> void:
	var enemies: EnemyManager = _battle.enemies
	var elite: int = _type_of_rank(EnemyManager.RANK_ELITE)
	var normal: int = _type_of_rank(EnemyManager.RANK_NORMAL)
	var elite_index: int = enemies.spawn(elite, Vector2(5.0, 0.0))
	var normal_index: int = enemies.spawn(normal, Vector2(-5.0, 0.0))
	for index: int in [elite_index, normal_index]:
		var cast: MonsterCast = MonsterCast.new()
		cast.active = true
		enemies.abilities.casts[index] = cast
	_view.sync()
	assert_ne(_view.instance_flags(elite, 0) & EnemyView.FLAG_WINDUP, 0, "菁英預備時有預備的位元")
	assert_eq(_view.instance_flags(normal, 0) & EnemyView.FLAG_WINDUP, 0, "一般怪沒有外框，不寫預備的位元")


func test_boss_windup_pulses_and_transition_flag() -> void:
	var config: Dictionary = GameData.appearance[EnemyView.OUTLINE_KEY]
	var top: float = float(config["windup_scale"])
	var period: float = float(config["windup_pulse_period"])
	assert_almost_eq(_view.windup_scale_at(0.0), 1.0, 0.0001, "預備剛開始：1")
	assert_almost_eq(_view.windup_scale_at(period * 0.5), top, 0.0001, "半個週期：最大")
	assert_eq(EnemyView.FLAG_TRANSITION & EnemyView.FLAG_WINDUP, 0, "兩個位元不重疊")
	_battle.boss_ai = {"phase_transition": 1.5}
	var boss: BossController = _battle.director.place_boss(_battle, BODY, Vector2(4.0, 0.0))
	var type: int = _battle.enemies.type_index_of(BODY)
	var largest: float = 1.0
	for k: int in roundi(10.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		_view.sync()
		largest = maxf(largest, _view.instance_scale(type, 0))
		if boss.state != BossController.STATE_WINDUP and largest > 1.0:
			break
	assert_almost_eq(largest, top, 0.01, "預備時身體脹到 windup_scale")
	assert_almost_eq(_view.instance_scale(type, 0), 1.0, 0.0001, "出招後回到 1")
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.hp[index] = boss.max_hp * 0.4
	for k: int in roundi(5.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.is_transitioning():
			break
	assert_true(boss.is_transitioning(), "換階段演出")
	_view.sync()
	assert_ne(_view.instance_flags(type, 0) & EnemyView.FLAG_TRANSITION, 0, "演出時有換階段的位元")
	var outline: ShaderMaterial = _view.outline_material(type)
	assert_gt(float(outline.get_shader_parameter(&"transition_period")), 0.0, "閃爍週期給了 shader")


func test_tell_rune_shows_during_sequence_tell() -> void:
	var tells: BossTellView = autofree(BossTellView.new())
	tells.setup(_battle)
	assert_almost_eq(tells.brightness(0.0), 0.0, 0.0001, "開始時暗")
	assert_almost_eq(tells.brightness(1.0), 0.0, 0.0001, "結束時暗")
	var flashes: int = int(GameData.appearance[BossTellView.CONFIG_KEY]["flashes"])
	assert_almost_eq(tells.brightness(0.5 / flashes), 1.0, 0.0001, "第一下最亮")
	_battle.boss_ai = {"sequence_tell": 0.4}
	# 借焚村戰鬼的身體，加一串（已展開的寫法：步直接寫招式表的位置）。
	var type: int = _battle.enemies.type_index_of(BODY)
	var data: Dictionary = (_battle.roster[type] as Dictionary).duplicate(true)
	data[MonsterAbilities.SEQUENCES] = [
		{"id": "t", "weight": 10.0, "steps": [{"index": 1}, {"index": 2, "delay": 0.3}]}
	]
	_battle.roster[type] = data
	var boss: BossController = _battle.director.place_boss(_battle, BODY, Vector2(4.0, 0.0))
	tells.sync()
	assert_eq(tells.visible_count(), 0, "追擊時沒有符文")
	var shown: bool = false
	for k: int in roundi(20.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		tells.sync()
		if boss.state == BossController.STATE_TELL:
			shown = tells.visible_count() == 1
			break
	assert_true(shown, "起手預告時頭上一個符文")
	for k: int in roundi(1.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	tells.sync()
	assert_eq(tells.visible_count(), 0, "預告結束就收起來")
