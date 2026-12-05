extends "res://tests/fixtures/baseline_test.gd"
## 頭目 AI 測試的共用部分：空地圖的戰鬥（不打怪、一般生成與事件停止、玩家無敵）、放一隻用測試招式的
## 頭目（招式經過 MonsterAbilities 展開；身體借用 _body() 那隻頭目，移速設成 0）、跑幾秒、記下出招順序。
## 讀現行資料的子類別覆寫 _body()（快照與現行資料的頭目名單不同）。

const MAP_ID: String = "map_ashen_marches"
const BODY: String = "mini_boar_king"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const EPSILON: float = 0.001
const CLOSE_REACH: float = 1.2
var _battle: Battle


func before_each() -> void:
	super()
	_battle = _open_battle()


func _open_battle() -> Battle:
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
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, GameData.get_map(MAP_ID), GameData.balance)
	battle.director.events.next_siege_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	battle.test_invincible = true
	return battle


## 放一隻頭目：招式（MonsterAbilities 的寫法）與其他欄位（phases 等）。
func _boss(
	skills: Array, at: Vector2 = Vector2(6.0, 0.0), extra: Dictionary = {}
) -> BossController:
	var data: Dictionary = {
		"id": "mini_test_ai", "rank": "miniboss", "attack_cooldown": 1.0, "skills": skills
	}
	data.merge(extra, true)
	var abilities: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var resolved: Dictionary = abilities.resolve(data, {"mob_draugr": true})
	assert_eq(abilities.problems, PackedStringArray(), "資料沒有問題")
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of(_body())
	enemies.type_speed[type] = 0.0
	var index: int = enemies.spawn(type, at)
	var boss: BossController = BossController.new(enemies, index, resolved, false)
	_battle.director.bosses.append(boss)
	return boss


## 借用身體的頭目 ID（要在 MAP_ID 的怪物名單裡）。
func _body() -> String:
	return BODY


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


## 跑到這個頭目出完第 count 招（或 seconds 秒），回傳每一招的索引（依出招順序）。
func _picks(boss: BossController, count: int, seconds: float) -> PackedInt32Array:
	var picks: PackedInt32Array = []
	var last_state: int = boss.state
	for k: int in roundi(seconds / DELTA):
		if boss.attacks_done >= count:
			break
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == BossController.STATE_WINDUP and last_state != BossController.STATE_WINDUP:
			picks.append(boss.attack_index)
		last_state = boss.state
	return picks


func _slam_self(radius: float, extra: Dictionary = {}) -> Dictionary:
	var entry: Dictionary = {"id": "slam", "target": "self", "radius": radius, "damage": 10.0}
	entry.merge(extra, true)
	return entry
