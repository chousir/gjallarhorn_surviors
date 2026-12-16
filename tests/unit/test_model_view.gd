extends "res://tests/fixtures/baseline_test.gd"
## 正式模型的接點（ArenaModels、EnemyVat、BossView、MonsterModels）：預設關閉時畫面照灰盒；
## 打開但找不到模型檔時也照灰盒；體型照資料的 height；頭目招式的預備秒數與瞄準方向。
## 模型檔不進版控，所以這裡不依賴它們（有模型的畫面由 monster_review、boss_review 情境檢查）。

const MAP_ID: String = "map_ashen_marches"
const BODY: String = "mini_pyre_ravager"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const BOUNDS: Rect2 = Rect2(-60.0, -60.0, 120.0, 120.0)
## 不存在的怪物 ID：名單裡的怪都改成這個字首，就算這台電腦有檢視模型也找不到。
const NO_MODEL_PREFIX: String = "test_no_model_"

var _battle: Battle


func before_each() -> void:
	super()
	use_live_data()
	_switch(false)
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
	_battle.test_invincible = true
	_battle.director = SpawnDirector.new(_battle, GameData.get_map(MAP_ID), GameData.balance)
	_battle.director.spawning_enabled = false


func after_each() -> void:
	_switch(false)


func _switch(on: bool) -> void:
	EnemyVat.enabled = on
	EnemyVat.fallback_id = ""
	BossView.enabled = on
	BossView.fallback_id = ""


func _make_view(roster: Array[Dictionary]) -> EnemyView:
	var view: EnemyView = autofree(EnemyView.new())
	view.setup(_battle.enemies, roster, BOUNDS)
	view.director = _battle.director
	return view


func test_switches_are_off_by_default() -> void:
	ArenaModels.apply_args()
	assert_false(EnemyVat.enabled, "沒有參數時一般怪照灰盒")
	assert_false(BossView.enabled, "沒有參數時頭目照灰盒")


func test_disabled_view_is_the_greybox() -> void:
	var view: EnemyView = _make_view(_battle.roster)
	assert_null(view.vat, "關閉時不建立模型的部分")
	for type_index: int in _battle.roster.size():
		assert_true(view.draws_type(type_index), "每種怪都由灰盒畫")
		assert_eq(BossView.asset_id_of(_battle.roster[type_index]), "", "關閉時不找頭目模型")


func test_missing_models_fall_back_to_the_greybox() -> void:
	var roster: Array[Dictionary] = []
	for monster: Dictionary in _battle.roster:
		var copy: Dictionary = monster.duplicate(true)
		copy["id"] = NO_MODEL_PREFIX + str(monster.get("id", ""))
		if copy.has(EliteRoster.KEY_BASE):
			copy[EliteRoster.KEY_BASE] = NO_MODEL_PREFIX + str(copy[EliteRoster.KEY_BASE])
		roster.append(copy)
	var greybox: EnemyView = _make_view(roster)
	_switch(true)
	var view: EnemyView = _make_view(roster)
	assert_not_null(view.vat, "打開時建立模型的部分")
	for type_index: int in roster.size():
		_battle.enemies.spawn(type_index, Vector2(6.0 + type_index * 2.0, 4.0))
	for k: int in 5:
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		greybox.sync()
		view.sync(DELTA, _battle.motor.position)
	for type_index: int in roster.size():
		assert_false(view.vat.has_model(type_index), "找不到模型")
		assert_true(view.draws_type(type_index), "照灰盒畫")
		assert_eq(view.visible_count(type_index), greybox.visible_count(type_index), "畫出的數量一樣")
		assert_eq(view._buffers[type_index], greybox._buffers[type_index], "實例資料和灰盒完全一樣")
	assert_eq(view.vat.corpse_count(), 0, "沒有屍體")


func test_scale_uses_reference_height() -> void:
	assert_almost_eq(MonsterModels.scale_for({"height_m": 2.0}, 3.0), 1.5, 0.0001, "分母是模型身高")
	assert_almost_eq(
		MonsterModels.scale_for({"height_m": 0.85, "scale_ref_height_m": 1.2}, 1.3),
		1.3 / 1.2,
		0.0001,
		"說明檔另外寫了基準高度時用它（飛行的怪）"
	)
	assert_almost_eq(
		MonsterModels.scale_for({"height_m": 2.0, "visual_scale": 1.5}, 2.0), 1.5, 0.0001, "再乘額外倍率"
	)


func test_boss_reports_windup_and_aim() -> void:
	var boss: BossController = _battle.director.place_boss(_battle, BODY, Vector2(5.0, 0.0))
	assert_eq(boss.windup_duration(), 0.0, "追擊時沒有預備")
	for k: int in roundi(10.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == BossController.STATE_WINDUP:
			break
	assert_eq(boss.state, BossController.STATE_WINDUP, "開始預備")
	assert_gt(boss.windup_duration(), 0.0, "預備秒數")
	assert_between(boss.windup_elapsed(), 0.0, boss.windup_duration(), "已經預備的時間在範圍內")
	var to_player: Vector2 = (
		(_battle.motor.position - _battle.enemies.positions[boss.index_in(_battle.enemies)])
		. normalized()
	)
	assert_almost_eq(boss.aim_direction().length(), 1.0, 0.001, "瞄準方向是單位向量")
	assert_gt(boss.aim_direction().dot(to_player), 0.9, "瞄準玩家")
