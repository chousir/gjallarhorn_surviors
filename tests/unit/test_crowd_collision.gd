extends GutTest
## game/enemies/enemy_manager.gd 的軟碰撞與攻擊距離（WP3A.3，D-12）：攻擊距離與間隔依怪物種類、
## 第二排也打得到、隔著薄牆不能攻擊、身體重疊慢慢散開、核心硬碰撞。
## 用這裡自訂的怪物與參數，不受 data/ 調整影響；怪群整體的量測在 tests/integration/test_crowd_pressure.gd。

const BRUTE: int = 0
const GRUNT: int = 1
const RUNNER: int = 2
## 不會移動的怪（只受推擠影響）。
const STILL: int = 3
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_brute",
		"max_hp": 60.0,
		"move_speed": 2.0,
		"radius": 0.75,
		"contact_damage": 12.0,
		"attack_interval": 2.0,
	},
	{
		"id": "mob_test_grunt",
		"max_hp": 20.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0
	},
	{
		"id": "mob_test_runner",
		"max_hp": 8.0,
		"move_speed": 4.0,
		"radius": 0.35,
		"contact_damage": 3.0,
		"attack_range": 0.3,
	},
	{
		"id": "mob_test_still",
		"max_hp": 20.0,
		"move_speed": 0.0,
		"radius": 0.5,
		"contact_damage": 1.0
	},
]
## 與 WP3A.3 之前相同的參數（沒有 core_ratio 等欄位）。
const LEGACY_CONFIG: Dictionary = {
	"capacity": 50,
	"hash_cell_size": 2.0,
	"separation_stiffness": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 60.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const CROWD_CONFIG: Dictionary = {
	"core_ratio": 0.75,
	"soft_separation_rate": 0.5,
	"separation_stiffness": 1.0,
	"default_attack_range": 1.0,
}
const PLAYER_RADIUS: float = 0.45
const EPSILON: float = 0.001
const FAR_PLAYER: Vector2 = Vector2(-15.0, 0.0)


func _make_open_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)


func _make_crowd_manager(map: ArenaMap) -> EnemyManager:
	var config: Dictionary = LEGACY_CONFIG.duplicate()
	config.merge(CROWD_CONFIG, true)
	return EnemyManager.new(map, MONSTERS, config)


func test_attack_range_and_interval_are_read_per_type() -> void:
	var manager: EnemyManager = _make_crowd_manager(_make_open_map())
	assert_almost_eq(manager.type_attack_interval[BRUTE], 2.0, EPSILON, "有寫 attack_interval 的用自己的")
	assert_almost_eq(manager.type_attack_interval[GRUNT], 1.0, EPSILON, "沒寫的用 contact_interval")
	assert_almost_eq(manager.type_attack_range[RUNNER], 0.3, EPSILON, "有寫 attack_range 的用自己的")
	assert_almost_eq(manager.type_attack_range[GRUNT], 1.0, EPSILON, "沒寫的用 default_attack_range")
	var legacy: EnemyManager = EnemyManager.new(_make_open_map(), MONSTERS, LEGACY_CONFIG)
	assert_almost_eq(
		legacy.type_attack_range[GRUNT], 0.1, EPSILON, "沒有 default_attack_range 時 = contact_range"
	)


## 第二排也打得到：身體表面離玩家 0.8（< 攻擊距離 1.0）的怪不必貼到就能攻擊；
## 超出攻擊距離的不攻擊；有寫 attack_range 的怪照自己的距離。
func test_monster_attacks_within_attack_range_without_touching() -> void:
	var manager: EnemyManager = _make_crowd_manager(_make_open_map())
	manager.spawn(STILL, Vector2(0.5 + PLAYER_RADIUS + 0.8, 0.0))
	manager.spawn(STILL, Vector2(0.0, 0.5 + PLAYER_RADIUS + 1.2))
	manager.spawn(RUNNER, Vector2(-(0.35 + PLAYER_RADIUS + 0.5), 0.0))
	manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.step_hits, PackedFloat32Array([1.0]), "只有攻擊距離內的那一隻打到")
	assert_eq(manager.step_hit_types, PackedInt32Array([STILL]), "記下是哪一種怪打的")
	assert_gt(manager.positions[0].x, 0.5 + PLAYER_RADIUS + 0.5, "沒有貼到玩家")


func test_attack_interval_per_type() -> void:
	var manager: EnemyManager = _make_crowd_manager(_make_open_map())
	manager.spawn(BRUTE, Vector2(0.75 + PLAYER_RADIUS + 0.05, 0.0))
	var hits_per_step: Array[int] = []
	for index: int in 9:
		manager.step(0.25, Vector2.ZERO, PLAYER_RADIUS)
		hits_per_step.append(manager.step_hits.size())
	assert_eq(hits_per_step, [1, 0, 0, 0, 0, 0, 0, 0, 1] as Array[int], "每 2 秒一下")


## 隔著薄牆（攻擊距離內、但線段穿過牆）不能攻擊。
func test_no_attack_through_thin_wall() -> void:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles":
				[{"shape": "box", "center": [0.75, 0.0], "size": [0.3, 6.0], "height": 3.0}],
			}
		)
	)
	var manager: EnemyManager = _make_crowd_manager(map)
	manager.spawn(STILL, Vector2(1.8, 0.0))
	manager.spawn(STILL, Vector2(0.0, 0.5 + PLAYER_RADIUS + 0.8))
	for index: int in 3:
		manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.total_hits, 1, "牆後的不攻擊，牆這一側的照樣攻擊")
	assert_eq(manager.step_hit_types.size(), 0, "攻擊間隔內不再打")


## 沒有壓力時：只有身體重疊（核心沒有重疊）的兩隻慢慢分開，直到不重疊為止；
## 核心重疊的兩隻在一步內推回核心距離。
func test_soft_overlap_spreads_slowly_and_core_is_hard() -> void:
	var manager: EnemyManager = _make_crowd_manager(_make_open_map())
	manager.spawn(STILL, Vector2(10.0, 0.0))
	manager.spawn(STILL, Vector2(10.9, 0.0))
	manager.spawn(STILL, Vector2(10.0, 8.0))
	manager.spawn(STILL, Vector2(10.4, 8.0))
	# 第一步結束時才進入空間雜湊格，第二步開始推擠。
	manager.step(0.01, FAR_PLAYER, PLAYER_RADIUS)
	manager.step(0.1, FAR_PLAYER, PLAYER_RADIUS)
	var soft_gap: float = manager.positions[0].distance_to(manager.positions[1])
	var core_gap: float = manager.positions[2].distance_to(manager.positions[3])
	# 0.1 秒、重疊 0.1（核心以外的深度 0.1 ÷ 0.25）：推開 0.5 × 0.1 × 0.4 = 0.02。
	assert_almost_eq(soft_gap, 0.92, EPSILON, "身體重疊只推開一點點（%.3f）" % soft_gap)
	assert_gte(core_gap, 0.75 - EPSILON, "核心重疊一步推回核心距離（%.3f）" % core_gap)
	for index: int in 300:
		manager.step(0.02, FAR_PLAYER, PLAYER_RADIUS)
	soft_gap = manager.positions[0].distance_to(manager.positions[1])
	core_gap = manager.positions[2].distance_to(manager.positions[3])
	assert_gt(soft_gap, 0.99, "6 秒後幾乎不重疊（%.3f）" % soft_gap)
	assert_gt(core_gap, 0.99, "核心推開後也繼續散開（%.3f）" % core_gap)


## 凍結、暈眩的怪在攻擊距離內（沒貼到）也不攻擊；解除後照常攻擊。
func test_frozen_and_stunned_do_not_attack_within_range() -> void:
	var manager: EnemyManager = _make_crowd_manager(_make_open_map())
	manager.spawn(STILL, Vector2(0.5 + PLAYER_RADIUS + 0.8, 0.0))
	manager.spawn(STILL, Vector2(0.0, 0.5 + PLAYER_RADIUS + 0.8))
	manager.statuses.apply_freeze(0, STILL, 1.0)
	manager.statuses.apply_stun(1, STILL, 1.0)
	for index: int in 5:
		manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
		manager.statuses.tick(0.1, manager, HitLog.new())
	assert_eq(manager.total_hits, 0, "控制期間不攻擊")
	for index: int in 10:
		manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
		manager.statuses.tick(0.1, manager, HitLog.new())
	assert_eq(manager.total_hits, 2, "解除後兩隻都在攻擊距離內出手")
