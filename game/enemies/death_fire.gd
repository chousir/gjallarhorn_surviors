class_name DeathFire
extends RefCounted
## 死後留火（特性 burning_remains，展開成怪物的 death_pool）：有這個特性的怪被打死時，在死亡位置
## 預警 windup 秒，之後留下半徑 radius 的火 duration 秒，玩家站在裡面每秒扣 damage（乘這隻怪的
## 傷害倍率與難度；間隔照玩家異常狀態的 tick），命中時給 element 的異常狀態。
## 受傷統計記在「那種怪・餘燼」名下。菁英版照原本的怪。
## 死後的泥坑（特性 mud_death_pool）也從這裡留下（mud，MudPools；Battle 的擊殺結算只呼叫 drop 一次）。
## 不依賴場景樹。

const ABILITY_ID: String = "burning_remains"

## 種類索引 → death_pool（沒有的是空物件）、受傷統計的來源。
var pools: Array[Dictionary] = []
var sources: PackedInt32Array = []
## 留下過幾團火（測試與情境用）。
var total_dropped: int = 0
## 死後的泥坑（沒有任何一種怪有 mud_death_pool 時 null）。
var mud: MudPools = null


## roster：Battle 的種類表（含菁英版）。沒有任何一種怪有餘燼或泥坑時回傳 null。
## enemies：有泥坑時交給它（puddle_haste 的怪在泥坑裡提速、泥坑的倒數）。
static func from_roster(
	roster: Array[Dictionary], log: DamageTakenLog, enemies: EnemyManager = null
) -> DeathFire:
	var fire: DeathFire = DeathFire.new()
	var any: bool = false
	for monster: Dictionary in roster:
		var pool: Dictionary = monster.get(MonsterAbilities.KEY_DEATH_POOL, {})
		fire.pools.append(pool)
		var source_monster: String = str(monster.get(EliteRoster.KEY_BASE, monster.get("id", "")))
		fire.sources.append(
			(
				log.source_id(source_monster, ABILITY_ID)
				if not pool.is_empty()
				else DamageTakenLog.NONE
			)
		)
		any = any or not pool.is_empty()
	fire.mud = MudPools.from_roster(roster)
	if fire.mud != null and enemies != null:
		enemies.mud_pools = fire.mud
	return fire if any or fire.mud != null else null


## 種類 type_index 的怪死在 position：有餘燼就留下火（damage_scale：這隻怪的傷害倍率 × 難度），
## 有泥坑就留下泥坑。
func drop(battle: Battle, type_index: int, position: Vector2, damage_scale: float) -> void:
	if mud != null:
		mud.drop(type_index, position)
	var pool: Dictionary = pools[type_index]
	if pool.is_empty():
		return
	var tick: float = battle.player_statuses.tick
	var duration: float = float(pool.get("duration", 0.0))
	if tick <= 0.0 or duration <= 0.0:
		return
	var hazard: HazardField.Hazard = battle.hazards.add_circle(
		position, float(pool.get("radius", 1.0)), float(pool.get("windup", 0.0)), 0.0
	)
	hazard.persist = duration
	hazard.tick = tick
	hazard.tick_damage = float(pool.get("damage", 0.0)) * damage_scale * tick
	hazard.source = sources[type_index]
	hazard.element = str(pool.get("element", ""))
	hazard.status = str(pool.get("status", ""))
	hazard.attacker = type_index
	total_dropped += 1


## 站在這個點的玩家移速倍率（泥坑；沒有泥坑時 1）。
func player_speed(point: Vector2) -> float:
	return mud.player_multiplier(point) if mud != null else 1.0


## 拿掉泥坑（清場、頭目對戰、試煉場；火是預警範圍，由 HazardField.clear 拿掉）。
static func clear_ground(battle: Battle) -> void:
	if battle.death_fire != null and battle.death_fire.mud != null:
		battle.death_fire.mud.clear()
