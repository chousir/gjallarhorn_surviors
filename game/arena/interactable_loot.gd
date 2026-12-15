class_name InteractableLoot
extends RefCounted
## 可破壞資源物（M-46 breakable_loot、SX-46；03-formulas.md 第 31 節）的掉落與補充。MapInteractables 擁有，
## 參數在平衡區段 interactables 的 loot，用物件管理器自己的亂數。
## - 打碎時（battle.loot_enabled）：必掉局內碎銀 = 一隻菁英的量（寶箱滿時菁英改掉的 overflow_silver）×
##   silver_elites 內的隨機倍數，分 silver_pieces 份噴在 burst_radius 內；bag_chance 機率掉一袋局外碎銀
##   （bag_silver_per_tier 內的隨機值 × 地圖最高裝備階級，撿起來加到 RunState.home_silver）；supply_chance
##   機率掉一塊烤肉或一個磁鐵（supply_meat_share 是烤肉的比例）。
## - 補充：每 refill_interval 秒一次，完好的資源物不到 refill_count 個時補到這個數，落點照開局的規則，另外要在
##   玩家的邏輯視野外 view_margin 公尺；種類均勻。

const KEY_SECTION: String = "loot"
## 打碎時閃一下的圈。
const SMASH_COLOR: Color = Color(0.85, 0.7, 0.45)

## 地上的局外碎銀袋（values = 碎銀數）。
var bags: PickupManager
## 距下一次補充的秒數。
var refill_left: float = 0.0
## 累計：打碎、掉出的局內碎銀、掉出與撿到的局外碎銀、掉的烤肉與磁鐵、補充的個數。
var broken: int = 0
var silver_dropped: float = 0.0
var bag_silver_dropped: int = 0
var bag_silver_collected: int = 0
var supplies: int = 0
var refilled: int = 0

var _config: Dictionary = {}


## config：平衡區段 interactables 的 loot（空的 = 打碎沒有東西、不補充）。
func _init(config: Dictionary) -> void:
	_config = config
	var bag: Variant = config.get("bag", {})
	bags = PickupManager.new(bag if bag is Dictionary else {})
	refill_left = float(config.get("refill_interval", 0.0))


## 資源物 k 碎了。
func smash(battle: Battle, props: MapInteractables, k: int) -> void:
	broken += 1
	var at: Vector2 = props.positions[k]
	battle.effects.add_ring(at, props.effect_radius(k), SMASH_COLOR)
	if not battle.loot_enabled:
		return
	var rng: Rng = props.rng
	var total: float = battle.chests.overflow_silver * _roll(rng, "silver_elites")
	var pieces: int = maxi(1, int(_config.get("silver_pieces", 1)))
	if total > 0.0:
		silver_dropped += total
		for n: int in pieces:
			battle.silver_pickups.drop(_around(battle, at, rng), total / float(pieces))
	if battle.gear_drops != null and rng.chance(float(_config.get("bag_chance", 0.0))):
		var bag: int = roundi(_roll(rng, "bag_silver_per_tier")) * battle.gear_drops.top_tier()
		bags.drop(_around(battle, at, rng), float(bag))
		bag_silver_dropped += bag
	if rng.chance(float(_config.get("supply_chance", 0.0))):
		supplies += 1
		if rng.chance(float(_config.get("supply_meat_share", 0.0))):
			battle.meat.pickups.drop(_around(battle, at, rng), 1.0)
		else:
			battle.magnets.drop(_around(battle, at, rng), 1.0)


## 碎銀袋的磁吸與拾取（BattleLoot.step 呼叫；打倒災主後的拾取時間也撿得到）。
func collect(battle: Battle, delta: float) -> void:
	bags.step(delta, battle.motor.position)
	if bags.collected_xp > 0.0:
		var gained: int = roundi(bags.collected_xp)
		battle.run.home_silver += gained
		bag_silver_collected += gained


## 補充倒數（view：玩家這一步的邏輯視野）。
func step(props: MapInteractables, view: ViewFrame, delta: float) -> void:
	var interval: float = float(_config.get("refill_interval", 0.0))
	if interval <= 0.0:
		return
	refill_left -= delta
	if refill_left > 0.0:
		return
	refill_left += interval
	var missing: int = int(_config.get("refill_count", 0)) - props.live_loot()
	if missing > 0:
		var hidden: ViewFrame = view.grown(float(_config.get("view_margin", 0.0)))
		refilled += props.add_loot(
			missing, func(point: Vector2) -> bool: return not hidden.contains(point)
		)


func _roll(rng: Rng, key: String) -> float:
	var bounds: Variant = _config.get(key, [0.0, 0.0])
	if not bounds is Array or (bounds as Array).size() != 2:
		return 0.0
	return rng.randf_range(float(bounds[0]), float(bounds[1]))


func _around(battle: Battle, at: Vector2, rng: Rng) -> Vector2:
	var reach: float = float(_config.get("burst_radius", 0.0))
	var offset: Vector2 = Vector2.from_angle(rng.randf() * TAU) * rng.randf() * reach
	return battle.map.clamp_to_bounds(at + offset, 0.2)
