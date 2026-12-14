class_name BossDuel
extends RefCounted
## 頭目對戰（SX-40）：範本角色照正常的一局玩到每隻頭目的登場時間（等級、技能、道具、神祇
## 都是那時候真的有的），然後單挑那一隻：
## 1. 一局的導演不生頭目（_boss_spawned 全部標成已生）；時間到時進入對戰。
## 2. 對戰：停止一般生成、菁英與事件，一般怪與前一隻頭目直接消失（不算擊殺、不掉落），清掉預警與
##    敵方投射物，地圖危險（礦車、落石、霧、水坑）暫停（MapHazards.set_paused：當作不存在，頭目的
##    招式放的霧與追擊礦車照常），場地互動物件暫停（打不到、不觸發）；玩家補滿 HP；頭目放在玩家旁 DUEL_DISTANCE 公尺
##    （SpawnDirector.place_boss：不吃隨時間成長的倍率、災主也不開災主戰的生怪）。召喚照常。
## 3. 打到頭目死亡、玩家死亡或逾時（擊殺時間目標上限 × TIMEOUT_FACTOR）；一局被放棄（選卡失敗）也停。
## 4. 收尾：剩下的頭目與召喚物、招式放的霧與追擊礦車消失，恢復生成與地圖危險、導演的時間退回對戰前
##    （對戰不吃掉波次表），死亡的話補滿 HP 繼續（之後的頭目照樣量，紀錄裡標出來）。
## 承受的原始傷害分四類：頭目身體接觸、召喚物接觸、敵方投射物、預警範圍（raw_taken）；追擊礦車撞到
## 幾下另外記（cart_hits；扣最大 HP 的比例，算在 hp_lost 裡）。
## 對戰以外的時間 bot 照 RunBot 玩（DuelBot.Mode.OFF），死亡同樣補滿 HP 繼續並記次數。
##
## 預警的紀錄（只算有傷害的範圍：damage > 0；地圖危險暫停，所以都是頭目與召喚物的）：
## - 出現：結算了幾個。威脅：預備期間（含結算那一刻）身體碰過範圍或站進貼身範圍的。
## - 命中：結算那一刻照 HazardField 的判定（touches／guards）打中玩家的；不管迴避與無敵（保守）。
## - 命中依種類記（形狀、只因貼身範圍打中的 guard；那一刻閃避不能用的加「/cd」）。
## - 毒池每一跳另外算。每一步「命中 + 每一跳」要等於 HazardField.total_hits 的增量（自我檢查）。
## 不依賴場景樹；不用 autoload（地圖資料與 boss_ai 由呼叫端給）。

const DUEL_DISTANCE: float = 10.0
## 逾時 = 擊殺時間目標的上限 × 這個倍數。
const TIMEOUT_FACTOR: float = 3.0
## 找放頭目的位置：試的方向數、離地圖邊緣至少多遠。
const PLACE_DIRECTIONS: int = 16
const PLACE_EDGE_MARGIN: float = 4.0
const KEY_KILL_MINIBOSS_MAX: String = "kill_time_miniboss_max"
const KEY_KILL_BOSS_MAX: String = "kill_time_boss_max"
const SHAPE_NAMES: Dictionary[int, String] = {
	HazardField.SHAPE_CIRCLE: "circle",
	HazardField.SHAPE_RING: "ring",
	HazardField.SHAPE_CONE: "cone",
	HazardField.SHAPE_LINE: "line",
}

var run: BotRun
var bot: DuelBot
## 對戰中的頭目要不要閃（DuelBot.Mode.DODGE／STAND）。
var duel_mode: int = DuelBot.Mode.DODGE
## 平衡區段 boss_ai（逾時用）。
var boss_ai: Dictionary = {}
## 對戰以外死亡（補滿 HP 繼續）的次數。
var revives: int = 0
## 每一場對戰的紀錄（依登場順序）。
var results: Array[Dictionary] = []


func _init(target: BotRun, mode: int, ai: Dictionary) -> void:
	run = target
	duel_mode = mode
	boss_ai = ai
	bot = DuelBot.new()
	bot.preferred_skills = run.bot.preferred_skills
	bot.dodge = run.bot.dodge
	run.bot = bot


## 依地圖的 bosses（[{id, time, calamity}]）照順序打；only 不是空的時只打這些 ID（之前的照樣玩過去）。
## stop_after：打完這一隻就停（空 = 全部）。
func play(bosses: Array, only: PackedStringArray = [], stop_after: String = "") -> void:
	var director: SpawnDirector = run.battle.director
	director._boss_spawned.fill(true)
	var schedule: Array[Dictionary] = []
	for entry: Variant in bosses:
		if entry is Dictionary:
			schedule.append(entry)
	schedule.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"])
	)
	for entry: Dictionary in schedule:
		var id: String = str(entry.get("id", ""))
		_play_until(float(entry.get("time", 0.0)))
		if only.is_empty() or only.has(id):
			results.append(duel(id, bool(entry.get("calamity", false))))
		if id == stop_after:
			return


## 正常玩到導演的時間到 time（死亡就補滿 HP 繼續）。
func _play_until(time: float) -> void:
	var battle: Battle = run.battle
	bot.mode = DuelBot.Mode.OFF
	while battle.director.elapsed < time and not battle.run.abandoned:
		if not battle.run.is_alive():
			revives += 1
			battle.run.hp = battle.run.max_hp
		run.advance()


## 單挑一隻頭目，回傳紀錄。
func duel(monster_id: String, is_calamity: bool) -> Dictionary:
	var battle: Battle = run.battle
	var director: SpawnDirector = battle.director
	var saved_elapsed: float = director.elapsed
	_clear_field(battle)
	director.spawning_enabled = false
	if battle.map_hazards != null:
		battle.map_hazards.set_paused(battle, true)
	if battle.interactables != null:
		battle.interactables.set_paused(true)
	battle.run.hp = battle.run.max_hp
	var boss: BossController = director.place_boss(battle, monster_id, _place_point(battle))
	var record: Dictionary = {
		"boss": monster_id,
		"calamity": is_calamity,
		"mode": "stand" if duel_mode == DuelBot.Mode.STAND else "dodge",
		"level": battle.run.level,
		"player_max_hp": roundi(battle.run.max_hp),
		"skills": run.summary()["skills"],
		"god": run.summary()["god"],
	}
	if boss == null:
		record["problem"] = "no_place"
		_restore(battle, saved_elapsed)
		return record
	record["boss_hp"] = roundi(boss.max_hp)
	bot.mode = duel_mode
	bot.target_uid = boss.uid
	var limit: float = (
		float(boss_ai.get(KEY_KILL_BOSS_MAX if is_calamity else KEY_KILL_MINIBOSS_MAX, 60.0))
		* TIMEOUT_FACTOR
	)
	var meter: Dictionary = _measure(boss, limit)
	record.merge(meter)
	_clear_field(battle)
	_restore(battle, saved_elapsed)
	return record


## 預警的計數（一場對戰）。
class Tally:
	extends RefCounted
	## 範圍 → 是否威脅過（只記有傷害的）。
	var threatened: Dictionary = {}
	var telegraphs: int = 0
	var threats: int = 0
	var hits: int = 0
	var tick_hits: int = 0
	## 這一步算到的命中（含每一跳），自我檢查用。
	var step_hits: int = 0
	## 打中的預警依種類計數（形狀；只因貼身範圍打中的另記 guard；那一刻閃避還在冷卻的加 「/cd」）。
	var hit_kinds: Dictionary = {}
	## 打中的那一刻閃避能不能用（BossDuel 每一步設定）。
	var dodge_ready: bool = true

	## 一個範圍在這一步的變化：was_resolved、ticks_before 是這一步之前的狀態；point 是玩家的位置。
	func count(
		hazard: HazardField.Hazard,
		was_resolved: bool,
		ticks_before: int,
		point: Vector2,
		radius: float
	) -> void:
		var inside: bool = hazard.touches(point, radius) or hazard.guards(point)
		if hazard.damage > 0.0 and not was_resolved and inside:
			threatened[hazard] = true
		if hazard.damage > 0.0 and not was_resolved and hazard.resolved:
			telegraphs += 1
			if threatened.has(hazard):
				threats += 1
			if inside:
				hits += 1
				step_hits += 1
				var kind: String = SHAPE_NAMES.get(hazard.shape, "?")
				if not hazard.touches(point, radius):
					kind = "guard"
				if not dodge_ready:
					kind += "/cd"
				hit_kinds[kind] = int(hit_kinds.get(kind, 0)) + 1
		if hazard.tick > 0.0 and hazard.tick_damage > 0.0 and hazard.ticks_done > ticks_before:
			if hazard.touches(point, radius):
				tick_hits += hazard.ticks_done - ticks_before
				step_hits += hazard.ticks_done - ticks_before


## 跑對戰並量測；回傳量到的欄位。
func _measure(boss: BossController, limit: float) -> Dictionary:
	var battle: Battle = run.battle
	var hazards: HazardField = battle.hazards
	var motor: PlayerMotor = battle.motor
	var started: float = battle.run.elapsed
	var dodges_before: int = motor.dodge_count
	var tally: Tally = Tally.new()
	var mismatches: int = 0
	var raw: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
	var lowest: float = 1.0
	var lost: float = 0.0
	var transition_time: float = 0.0
	var outcome: String = "timeout"
	var chaser_hits_before: int = (
		battle.map_hazards.total_chaser_hits if battle.map_hazards != null else 0
	)
	while true:
		if boss.index_in(battle.enemies) == EnemyManager.NONE:
			outcome = "killed"
			break
		if not battle.run.is_alive():
			outcome = "died"
			break
		if battle.run.elapsed - started >= limit:
			break
		if battle.run.abandoned:
			outcome = "abandoned"
			break
		if battle.awaiting_draft():
			run.advance()
			continue
		var before: Array[Array] = []
		for hazard: HazardField.Hazard in hazards.hazards:
			before.append([hazard, hazard.resolved, hazard.ticks_done])
		var total_before: int = hazards.total_hits
		var hp_before: float = battle.run.hp
		var elapsed_before: float = battle.run.elapsed
		var transitioning: bool = boss.is_transitioning()
		tally.dodge_ready = bot.dodge.can_dodge(battle)
		run.advance()
		if battle.run.elapsed == elapsed_before:
			continue
		if transitioning:
			transition_time += battle.run.elapsed - elapsed_before
		var point: Vector2 = motor.position
		tally.step_hits = 0
		var known: Dictionary = {}
		for entry: Array in before:
			known[entry[0]] = true
			tally.count(entry[0], entry[1], entry[2], point, motor.radius)
		for hazard: HazardField.Hazard in hazards.hazards:
			if not known.has(hazard):
				tally.count(hazard, false, 0, point, motor.radius)
		if tally.step_hits != hazards.total_hits - total_before:
			mismatches += 1
		lowest = minf(lowest, battle.run.hp / maxf(battle.run.max_hp, 1.0))
		lost += maxf(hp_before - battle.run.hp, 0.0)
		var contact: PackedFloat32Array = battle.enemies.step_hits
		for k: int in contact.size():
			raw[0 if battle.enemies.step_hit_types[k] == boss.type_index else 1] += contact[k]
		raw[2] += BotRun._sum(battle.hostile.step_hits)
		raw[3] += BotRun._sum(hazards.step_hits)
	return {
		"outcome": outcome,
		"time": snappedf(battle.run.elapsed - started, 0.1),
		"phase": boss.phase,
		"transition_time": snappedf(transition_time, 0.1),
		"telegraphs": tally.telegraphs,
		"threats": tally.threats,
		"hits": tally.hits,
		"tick_hits": tally.tick_hits,
		"hit_kinds": tally.hit_kinds,
		"mismatches": mismatches,
		"raw_taken": [roundi(raw[0]), roundi(raw[1]), roundi(raw[2]), roundi(raw[3])],
		"hp_lost": snappedf(lost / maxf(battle.run.max_hp, 1.0), 0.01),
		"lowest_hp": snappedf(maxf(lowest, 0.0), 0.01),
		"dodges": motor.dodge_count - dodges_before,
		"cart_hits":
		(
			(battle.map_hazards.total_chaser_hits if battle.map_hazards != null else 0)
			- chaser_hits_before
		),
	}


## 一般怪、頭目、召喚物直接消失（不算擊殺、不掉落），預警、敵方投射物、泥坑、招式放的霧與追擊礦車清掉。
## 火盆一併拿掉（消失的火盆菁英 HP 也是 0，不拿掉會被當成打倒而給獎勵）；之後不再出金袋侏儒。
func _clear_field(battle: Battle) -> void:
	var enemies: EnemyManager = battle.enemies
	battle.director.events.clear_braziers()
	battle.director.events.clear_gnomes()
	for index: int in enemies.count:
		enemies.despawn(index)
	battle.director.bosses.clear()
	battle.hazards.clear()
	battle.hostile.clear()
	DeathFire.clear_ground(battle)
	if battle.map_hazards != null:
		battle.map_hazards.clear_monster_effects()


func _restore(battle: Battle, saved_elapsed: float) -> void:
	bot.mode = DuelBot.Mode.OFF
	bot.target_uid = 0
	battle.director.spawning_enabled = true
	battle.director.elapsed = saved_elapsed
	if battle.map_hazards != null:
		battle.map_hazards.set_paused(battle, false)
	if battle.interactables != null:
		battle.interactables.set_paused(false)
	battle.run.cleared = false
	if not battle.run.is_alive():
		battle.run.hp = battle.run.max_hp


## 頭目的位置：玩家旁 DUEL_DISTANCE 公尺、往地圖中心的方向先試，路上沒有障礙物、離邊緣夠遠的第一個。
func _place_point(battle: Battle) -> Vector2:
	var map: ArenaMap = battle.map
	var origin: Vector2 = battle.motor.position
	var inner: Rect2 = map.bounds.grow(-PLACE_EDGE_MARGIN)
	var toward: Vector2 = inner.get_center() - origin
	var base: float = toward.angle() if toward.length_squared() > 0.01 else 0.0
	for k: int in PLACE_DIRECTIONS:
		# 0、+1、-1、+2、-2… 格，由中心方向往兩側找。
		var turn: int = (k + 1) / 2 * (1 if k % 2 == 1 else -1)
		var angle: float = base + TAU * float(turn) / float(PLACE_DIRECTIONS)
		var point: Vector2 = origin + Vector2.RIGHT.rotated(angle) * DUEL_DISTANCE
		if inner.has_point(point) and map.segment_clear(origin, point, battle.motor.radius):
			return point
	return origin + Vector2.RIGHT.rotated(base) * DUEL_DISTANCE
