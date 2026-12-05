class_name MapHazards
extends RefCounted
## 地圖危險（SX-22）：地圖檔 hazards 裡的靈異礦車（GhostCarts）、落石（Rockfall）、局部濃霧（FogPatches：
## 只藏住霧裡的怪，不扣血）與水坑（Puddles：只讓玩家變慢，見 speed_multiplier）。Battle 每一步呼叫一次
## step（在敵方投射物與預警範圍之後、玩家這一步的直接命中之前），這裡把結果變成兩種傷害：
## - 玩家：扣目前最大 HP 的比例（hit_ratio），不擲迴避、不扣護甲、不乘減傷與 DEF%，只能靠走位躲
##   （03-formulas.md 第 9.3 節）；由 apply_player_hits 套用：護盾照常吸收、試煉場的無敵照常補滿、
##   算「被打中」（受擊回饋、神祇的受傷效果照常觸發）、記在受傷統計的「地圖危險」名下。
## - 一般怪與菁英：扣牠最大 HP 的比例（mob_hit_ratio；0 = 不扣，連怪物的判定都略過），算玩家的擊殺（給經驗、掉落、擊殺數），但不吸血、
##   不觸發技能與神祇的命中效果、不記在技能的累計傷害（HitLog.TYPE_HAZARD）。頭目與災主不受地圖傷害。
## 頭目的招式 carts 加開的追擊礦車（GhostCarts.add_chaser）也在這裡判定：撞到玩家扣那一台自己的比例、
## 記在施放者的招式名下；撞到怪照地圖礦車的 mob_hit_ratio。
## 暫停（set_paused；頭目對戰用，可以恢復）：地圖自己的危險當作不存在——礦車停住不撞人、不落石、
## 不出霧也不藏怪、水坑不減速（怪的水坑提速也不算）；招式放的霧與追擊礦車照常。暫停中不動亂數，
## 恢復後照原本的序列繼續。
## 水坑與霧也交給 EnemyManager（特性 puddle_haste、fog_veil）。
## 亂數用自己的 Rng（不動戰鬥與生成的亂數序列）。不依賴場景樹。

const KEY_GHOST_CARTS: String = "ghost_carts"
const KEY_ROCKFALL: String = "rockfall"
const KEY_FOG_PATCHES: String = "fog_patches"
const KEY_PUDDLES: String = "puddles"
const KEY_HIT_RATIO: String = "hit_ratio"
const KEY_MOB_HIT_RATIO: String = "mob_hit_ratio"
## 受傷統計（DamageTakenLog）的來源：怪物 ID 欄寫這個，招式是礦車或落石。
const SOURCE_MONSTER: String = "map_hazard"
const ABILITY_CART: String = "ghost_cart"
const ABILITY_ROCKFALL: String = "rockfall"
## 打中怪的那一下在 HitLog 的來源 ID（不記在技能的累計傷害）。
const HIT_SOURCE: String = "map_hazard"

var carts: GhostCarts = null
var rockfall: Rockfall = null
var fog: FogPatches = null
var puddles: Puddles = null
var rng: Rng
## 玩家與怪各被扣多少比例。
var cart_ratio: float = 0.0
var cart_mob_ratio: float = 0.0
var rock_ratio: float = 0.0
var rock_mob_ratio: float = 0.0
## 這一步玩家受到的地圖傷害：每一下的比例與受傷統計的來源 ID。
var step_player_ratios: PackedFloat32Array = []
var step_player_sources: PackedInt32Array = []
## 累計：打中玩家幾下（含追擊礦車）、其中追擊礦車幾下、打中怪幾下（情境與報告用）。
var total_player_hits: int = 0
var total_chaser_hits: int = 0
var total_mob_hits: int = 0
## 暫停中（set_paused）。
var paused: bool = false


## 依地圖檔建立；沒有 hazards（或有礦車卻沒有軌道、一種都沒有）時回傳 null。
static func from_map(
	map: ArenaMap, map_data: Dictionary, seed_value: int, avoid: Vector2 = Vector2.ZERO
) -> MapHazards:
	var config: Dictionary = map_data.get("hazards", {})
	var hazards: MapHazards = MapHazards.new()
	hazards.rng = Rng.new(seed_value)
	var cart_config: Dictionary = config.get(KEY_GHOST_CARTS, {})
	var network: RailNetwork = RailNetwork.from_tiles(map.tiles)
	if not cart_config.is_empty() and network.size() > 0:
		hazards.carts = GhostCarts.new(network, cart_config, hazards.rng)
		hazards.carts.spawn(int(cart_config.get(GhostCarts.KEY_COUNT, 0)), avoid)
		hazards.cart_ratio = _ratio(cart_config, KEY_HIT_RATIO)
		hazards.cart_mob_ratio = _ratio(cart_config, KEY_MOB_HIT_RATIO)
	var rock_config: Dictionary = config.get(KEY_ROCKFALL, {})
	if not rock_config.is_empty():
		hazards.rockfall = Rockfall.new(rock_config, hazards.rng)
		hazards.rock_ratio = _ratio(rock_config, KEY_HIT_RATIO)
		hazards.rock_mob_ratio = _ratio(rock_config, KEY_MOB_HIT_RATIO)
	var fog_config: Dictionary = config.get(KEY_FOG_PATCHES, {})
	if not fog_config.is_empty():
		hazards.fog = FogPatches.new(fog_config, hazards.rng, map.bounds)
	var puddle_config: Dictionary = config.get(KEY_PUDDLES, {})
	if not puddle_config.is_empty():
		hazards.puddles = Puddles.new(puddle_config)
	if (
		hazards.carts == null
		and hazards.rockfall == null
		and hazards.fog == null
		and hazards.puddles == null
	):
		return null
	return hazards


## 依地圖檔的 hazards 給 battle 建立礦車與落石（沒有時維持 null），水坑與霧交給 EnemyManager。
## 在玩家就位之後呼叫（礦車避開玩家出發）。
static func attach(battle: Battle, map_data: Dictionary) -> void:
	var hazards: MapHazards = from_map(
		battle.map, map_data, battle.rng.seed + Battle.HAZARD_SEED_OFFSET, battle.motor.position
	)
	battle.map_hazards = hazards
	battle.enemies.puddles = hazards.puddles if hazards != null else null
	battle.enemies.fog = hazards.fog if hazards != null else null


## 暫停或恢復（見檔頭）。暫停時 EnemyManager 看不到水坑；霧的藏怪立刻照暫停重算。
func set_paused(battle: Battle, on: bool) -> void:
	paused = on
	battle.enemies.puddles = null if on else puddles
	if fog != null:
		fog.refresh(FogPatches.clock(battle), battle.motor.position, on)


## 拿掉招式放的霧與追擊礦車（頭目對戰的前後：對戰的時鐘會倒回去）。
func clear_monster_effects() -> void:
	if carts != null:
		carts.clear_chasers()
	if fog != null:
		fog.clear_monster_patches()


## 地圖危險會不會打到這隻怪：活著、而且不是頭目或災主。
static func affects(enemies: EnemyManager, index: int) -> bool:
	return (
		enemies.is_alive(index)
		and enemies.type_rank[enemies.types[index]] < EnemyManager.RANK_MINIBOSS
	)


## 這隻怪被地圖危險打一下要扣多少（牠自己的最大 HP × 比例；最大 HP 依生成當下的 HP 倍率）。
static func mob_damage(enemies: EnemyManager, index: int, ratio: float) -> float:
	return (
		enemies.type_max_hp[enemies.types[index]]
		* enemies.hp_scales[index]
		* clampf(ratio, 0.0, 1.0)
	)


## 前進一步：礦車與落石移動、判定；打中怪的直接記進 battle.hits，打中玩家的放在 step_player_*。
func step(battle: Battle, delta: float) -> void:
	step_player_ratios.clear()
	step_player_sources.clear()
	var player: Vector2 = battle.motor.position
	var player_radius: float = battle.motor.radius
	if carts != null:
		carts.step(delta, player, player_radius, _mob_targets(battle, cart_mob_ratio), paused)
		var cart_source: int = battle.damage_taken.source_id(SOURCE_MONSTER, ABILITY_CART)
		for cart: int in carts.step_player_carts:
			if carts.chasers[cart] != 0:
				step_player_ratios.append(carts.hit_ratios[cart])
				step_player_sources.append(carts.sources[cart])
				total_chaser_hits += 1
			else:
				step_player_ratios.append(cart_ratio)
				step_player_sources.append(cart_source)
		_hit_mobs(battle, carts.step_mob_hits, cart_mob_ratio)
	if rockfall != null and not paused:
		rockfall.step(
			delta,
			battle.hazards,
			battle.map,
			player,
			player_radius,
			_mob_targets(battle, rock_mob_ratio)
		)
		var rock_source: int = battle.damage_taken.source_id(SOURCE_MONSTER, ABILITY_ROCKFALL)
		for k: int in rockfall.step_player_hits:
			step_player_ratios.append(rock_ratio)
			step_player_sources.append(rock_source)
		_hit_mobs(battle, rockfall.step_mob_hits, rock_mob_ratio)
	total_player_hits += step_player_ratios.size()
	if fog != null:
		fog.step(battle, paused)


## 站在這個點的玩家移速倍率（水坑裡變慢；沒有水坑或暫停時 1）。
func speed_multiplier(player: Vector2) -> float:
	return puddles.speed_multiplier(player) if puddles != null and not paused else 1.0


## 把這一步打中玩家的地圖傷害套用到玩家（Battle 在 player_damage_enabled 時呼叫）。
## 閃避的無敵時間裡不扣血、不記、不算被打中（打中的次數 total_player_hits 照記）。
func apply_player_hits(battle: Battle) -> void:
	if battle.motor.is_invulnerable():
		return
	var run: RunState = battle.run
	for k: int in step_player_ratios.size():
		if battle.is_over():
			return
		var amount: float = run.max_hp_percent(step_player_ratios[k])
		battle.damage_taken.record(step_player_sources[k], amount)
		var dealt: float = run.take_hit(run.absorb(amount))
		if battle.test_invincible:
			run.hp = run.max_hp
		battle.damage_numbers.add_player_hit(battle.motor.position, dealt)
		battle.step_hits_taken += 1
		if battle.god != null and dealt > 0.0:
			battle.god.on_player_damaged(battle, dealt)


## 要判定怪物時給怪物管理器；比例是 0（不扣怪）時給 null，礦車與落石就不查怪（省效能）。
static func _mob_targets(battle: Battle, ratio: float) -> EnemyManager:
	return battle.enemies if ratio > 0.0 else null


func _hit_mobs(battle: Battle, indices: PackedInt32Array, ratio: float) -> void:
	if ratio <= 0.0:
		return
	for index: int in indices:
		if not affects(battle.enemies, index):
			continue
		var amount: float = mob_damage(battle.enemies, index, ratio)
		if battle.hits.strike_flat(battle.enemies, index, amount, HIT_SOURCE):
			total_mob_hits += 1


static func _ratio(config: Dictionary, key: String) -> float:
	return clampf(float(config.get(key, 0.0)), 0.0, 1.0)
