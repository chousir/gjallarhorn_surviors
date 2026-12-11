class_name VictoryLap
extends RefCounted
## 打倒災主之後的拾取時間（SX-53）：災主死亡的那一步在玩家承傷之前清場——場上的怪全部消失（不算擊殺、
## 不掉東西、不觸發陣亡效果）、頭目控制器、預警範圍、敵方投射物、招式留下的霧與追擊礦車清掉、
## 地圖危險暫停——然後給玩家 seconds 秒撿東西；時間到才算通關（run.cleared），結算畫面才出來。
## 這段時間 Battle.step 只走 step：拾取（魂晶、碎銀、磁鐵、藥水、掉落物）、特效與傷害數字倒數；
## 不生怪、不排事件、玩家不受傷（不結算任何傷害，身上的持續傷害也不跳）。升級照樣升，但不排三選一；
## 不開寶箱（三選一會讓倒數停住）。
## seconds 是 0 時（預設；bot、頭目對戰、測試）災主死亡就直接通關，和以前一樣。

## 拾取時間（秒）；Arena 由 director.calamity.victory_pickup_time 設定，0 = 不等。
var seconds: float = 0.0
## 災主死了、等 Battle.step 走完頭目與怪物招式之後開始。
var requested: bool = false
## 拾取時間進行中。
var active: bool = false
## 剩下的秒數。
var remaining: float = 0.0


## 災主死亡（SpawnDirector.step_bosses）：等頭目與怪物招式這一段走完，由 Battle.step 呼叫 begin，
## 不在走訪頭目控制器的途中改怪物陣列。
func request() -> void:
	requested = true


## Battle.step 在承傷之前呼叫：清場並開始倒數；seconds ≤ 0 時直接通關。
func begin(battle: Battle) -> void:
	requested = false
	if seconds <= 0.0:
		battle.run.cleared = true
		return
	clear_field(battle)
	active = true
	remaining = seconds


## 拾取時間的一步（取代 Battle.step 的戰鬥部分）。
func step(battle: Battle, delta: float) -> void:
	battle.pickups.step(delta, battle.motor.position)
	battle.step_levels_gained = BattleLoot.collect_xp(battle)
	if battle.loot_enabled:
		BattleLoot.step(battle, delta, false)
	battle.effects.step(delta)
	battle.damage_numbers.step(delta)
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		finish(battle)


## 結束拾取時間 = 通關（時間到，或玩家在這段時間選了放棄遠征：已經打倒災主，照通關算）。
func finish(battle: Battle) -> void:
	active = false
	remaining = 0.0
	battle.run.cleared = true


## 清場：怪物、頭目控制器、預警範圍、敵方投射物、死後的泥坑、招式留下的霧與追擊礦車；地圖危險暫停。
static func clear_field(battle: Battle) -> void:
	battle.enemies.clear()
	if battle.director != null:
		battle.director.bosses.clear()
	battle.hazards.clear()
	battle.hostile.clear()
	DeathFire.clear_ground(battle)
	if battle.map_hazards != null:
		battle.map_hazards.clear_monster_effects()
		battle.map_hazards.set_paused(battle, true)
