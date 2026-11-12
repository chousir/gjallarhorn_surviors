class_name Battle
extends RefCounted
## 一場戰鬥的邏輯（階段 1）：玩家移動、怪物生成與移動、普攻、投射物、傷害數字、魂晶、
## 本局等級、玩家受傷與死亡。全部是 RefCounted，不依賴場景樹，所以可以在 headless 測試裡
## 以固定的 delta 與種子完整重現一局（tests/integration/test_battle_level_up.gd）。
## Arena 只負責輸入、鏡頭與把狀態畫出來。
##
## 每一幀：
## 1. move_player：玩家移動（之後 Arena 讓鏡頭跟上，再用新的畫面範圍生成怪物）。
## 2. step：
##    生成 → 怪物移動與接觸傷害 → 玩家承受這一步的接觸傷害（死亡就停在這裡）
##    → 普攻 → 投射物 → 結算這一步的每一下傷害（傷害數字、累計傷害、擊殺、掉魂晶）
##    → 魂晶磁吸與拾取 → 經驗與升級 → 計時。
## 攻擊與投射物都在怪物移動之後，所以用的是這一步剛重建好的空間雜湊格，索引在這一步內穩定。
## 死亡後 step 不再推進任何東西（畫面停在死亡的那一刻），由 Arena 顯示結算。

## timings 的索引：上一次 step 各段的耗時（微秒）。
const TIMING_SPAWN: int = 0
const TIMING_ENEMIES: int = 1
const TIMING_ATTACK: int = 2
const TIMING_PROJECTILES: int = 3
const TIMING_HITS: int = 4
const TIMING_PICKUPS: int = 5
const TIMING_COUNT: int = 6
## 各段的名稱（報告用，順序同 TIMING_*）。
const TIMING_LABELS: PackedStringArray = [
	"生成", "怪物（EnemyManager）", "普攻", "投射物", "傷害結算與傷害數字", "魂晶與經驗"
]

## 職業 ID（swordsman、mage）。
var class_id: String = ""
var map: ArenaMap
var rng: Rng
var motor: PlayerMotor
var run: RunState
var enemies: EnemyManager
var spawner: EnemySpawner
var projectiles: ProjectileManager
var pickups: PickupManager
var damage_numbers: DamageNumberManager
var attack: BasicAttack
## 這一步玩家造成的每一下傷害。
var hits: HitLog = HitLog.new()
## 玩家是否會自動攻擊（情境不需要戰鬥時關掉）。
var combat_enabled: bool = true
## 怪物的接觸傷害是否會扣玩家的 HP（情境不需要死亡時關掉）。
var player_damage_enabled: bool = true
## 這一步玩家被打了幾下、升了幾級（顯示端用）。
var step_hits_taken: int = 0
var step_levels_gained: int = 0
## 上一次 step 各段的耗時（微秒），索引見 TIMING_*。
var timings: PackedInt32Array = []

## 種類索引 → 掉落的經驗值。
var _type_xp: PackedFloat32Array = []


## class_data：classes.json 的一個職業；monsters：monsters.json 的清單；
## balance：balance.json 的全部內容。
func _init(
	arena_map: ArenaMap,
	class_data: Dictionary,
	monsters: Array[Dictionary],
	balance: Dictionary,
	battle_rng: Rng
) -> void:
	map = arena_map
	rng = battle_rng
	class_id = str(class_data.get("id", ""))
	motor = PlayerMotor.new(map, _section(balance, "player"), _section(balance, "navigation"))
	run = RunState.new(starting_max_hp(class_data, balance), _section(balance, "run_level"))
	enemies = EnemyManager.new(map, monsters, _section(balance, "enemies"))
	spawner = EnemySpawner.new(enemies, map, rng, monsters, _section(balance, "spawner"))
	projectiles = ProjectileManager.new(map, _section(balance, "projectiles"))
	pickups = PickupManager.new(_section(balance, "pickups"))
	damage_numbers = DamageNumberManager.new(_section(balance, "damage_numbers"))
	var attack_config: Variant = class_data.get("basic_attack", {})
	attack = BasicAttack.new(attack_config if attack_config is Dictionary else {})
	for monster: Dictionary in monsters:
		_type_xp.append(float(monster.get("xp", 0.0)))
	timings.resize(TIMING_COUNT)


func is_over() -> bool:
	return not run.is_alive()


## 玩家移動（鍵盤方向 + 點地移動）。死亡後不動。
func move_player(input_direction: Vector2, delta: float) -> void:
	if is_over():
		return
	motor.step(input_direction, delta)


## 推進戰鬥一步。view：畫面照到的地面範圍（生成器用來把怪生在畫面外）。
func step(delta: float, view: Rect2) -> void:
	step_hits_taken = 0
	step_levels_gained = 0
	hits.clear()
	timings.fill(0)
	if is_over() or delta <= 0.0:
		return
	var clock: int = Time.get_ticks_usec()
	spawner.step(delta, view)
	clock = _lap(TIMING_SPAWN, clock)
	enemies.step(delta, motor.position, motor.radius)
	if player_damage_enabled:
		for raw: float in enemies.step_hits:
			run.take_hit(raw)
			step_hits_taken += 1
		if is_over():
			return
	clock = _lap(TIMING_ENEMIES, clock)
	if combat_enabled:
		attack.step(
			delta, motor.position, motor.radius, run.damage_multiplier(), enemies, projectiles, hits
		)
	clock = _lap(TIMING_ATTACK, clock)
	projectiles.step(delta, enemies, hits)
	clock = _lap(TIMING_PROJECTILES, clock)
	damage_numbers.step(delta)
	_resolve_hits()
	clock = _lap(TIMING_HITS, clock)
	pickups.step(delta, motor.position)
	step_levels_gained = run.add_xp(pickups.collected_xp)
	_lap(TIMING_PICKUPS, clock)
	run.advance(delta)


## 記下從 since 到現在的耗時，回傳現在的時間。
func _lap(stage: int, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	timings[stage] = now - since
	return now


## 結算這一步的每一下傷害：傷害數字、累計傷害、擊殺數、在死亡位置掉魂晶。
func _resolve_hits() -> void:
	for k: int in hits.size():
		var position: Vector2 = hits.positions[k]
		var amount: float = hits.amounts[k]
		damage_numbers.spawn(position, amount)
		run.record_damage(hits.sources[k], amount)
		if hits.killed[k] != 0:
			run.kills += 1
			pickups.drop(position, _type_xp[hits.types[k]])


## 本局開始時的最大 HP（本局 Lv.1）：03-formulas.md 第 8 節，Base 等級 1、各素質為初始值、沒有裝備。
## 角色存檔（Base 等級、已分配素質、裝備）在階段 4、5 接上後改由角色資料計算。
static func starting_max_hp(class_data: Dictionary, balance: Dictionary) -> float:
	var initial: float = float(_section(balance, "attributes").get("initial_value", 0.0))
	return Formulas.max_hp(
		float(class_data.get("base_hp", 0.0)),
		float(class_data.get("hp_per_base_level", 0.0)),
		1,
		0.0,
		initial,
		0.0,
		1
	)


static func _section(balance: Dictionary, key: String) -> Dictionary:
	var section: Variant = balance.get(key, {})
	if section is Dictionary:
		return section
	push_error("[Battle] balance.json 缺少區段：%s" % key)
	return {}
