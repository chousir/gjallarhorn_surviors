class_name BotRun
extends RefCounted
## headless 整局模擬：照 Arena 的設定建立一場戰鬥（三選一、寶箱、烤肉、神祇、普攻被動、
## 有波次表的地圖用生成導演），由 RunBot 操作、以固定 delta 推進，記下等級曲線、頭目與災主的登場、
## 擊殺、各技能傷害、通關或死亡。給整合測試 test_bot_run 與校正工具 tools/bot_sweep.gd 用；
## bot_run 情境由 Arena 推進戰鬥，只用 BotRun 選卡（choose）與記錄（observe）。
## 不依賴場景樹；只持有 Battle（Battle 不會反過來持有它）。

## recent_taken 每秒保留的比例。
const RECENT_DECAY: float = 0.9

var battle: Battle
## 邏輯視野的半寬（以玩家為中心，camera.json 的 logic_view_half；create 設定，advance 用）。
var view_half: Vector2 = Vector2.ZERO
var bot: RunBot = RunBot.new()
var delta: float = 1.0 / 30.0
## 每一級的到達時間（索引 = 等級 − 1）。
var level_times: PackedFloat32Array = [0.0]
## 頭目與災主的登場：[{"time", "kind", "level"}]。
var arrivals: Array[Dictionary] = []
## 災主登場的時間與當時的等級（沒登場為 -1）。
var calamity_at: float = -1.0
var calamity_level: int = -1
## 打開的寶箱數、選過的升級卡數。
var chests_opened: int = 0
var level_cards: int = 0
## 最低的 HP 比例。
var lowest_hp_ratio: float = 1.0
## 承受的原始傷害（迴避與護甲之前）依來源：接觸、敵方投射物、頭目的預警範圍。
var raw_taken: PackedFloat32Array = [0.0, 0.0, 0.0]
## 同上，但每秒衰減成 RECENT_DECAY 倍（看死前十幾秒是被什麼打死的）。
var recent_taken: PackedFloat32Array = [0.0, 0.0, 0.0]

## 上一次記錄時的遊戲時間（戰鬥沒有推進的幀不重複記錄）。
var _last_elapsed: float = -1.0


## 記錄一場已經建好的戰鬥（情境用 Arena 的 battle）。
func _init(target: Battle) -> void:
	battle = target


## 照 Arena 的設定建立一場戰鬥。data：GameData（autoload 節點；以參數傳入，tools/bot_sweep.gd 以
## --script 執行時編譯期看不到 autoload 的名稱）；settings：難度（null = 預設）。
static func create(
	data: Node,
	class_id: String,
	map_id: String,
	seed_value: int,
	settings: DifficultySettings = null,
	start_skill: String = ""
) -> BotRun:
	var map_data: Dictionary = data.call("get_map", map_id)
	var class_data: Dictionary = data.call("get_class_data", class_id)
	var balance: Dictionary = data.get("balance")
	var monsters: Array[Dictionary] = data.call("map_monsters", map_id)
	var skill_table: Dictionary = data.get("skills")
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(map_data.get("layout", {})),
		class_data,
		monsters,
		balance,
		Rng.new(seed_value),
		skill_table
	)
	battle.affix_table = data.get("affixes")
	battle.draft_enabled = true
	battle.loot_enabled = true
	battle.meat_enabled = true
	battle.set_item_table(data.get("run_items"))
	battle.god_table = data.get("gods")
	var potions: Variant = data.get("potions")
	if potions is Dictionary:
		battle.potions.setup(potions)
	if map_data.has("waves"):
		battle.director = SpawnDirector.new(battle, map_data, balance, settings)
	MapHazards.attach(battle, map_data)
	MapInteractables.attach(battle, map_data)
	var passives: Variant = class_data.get("pre_talent_passives", {})
	if passives is Dictionary:
		battle.attack.apply_passives(data.get("passives"), passives)
	# 起手技能：正式遊玩一定會帶一個，校正時由呼叫端指定（空字串 = 不帶）。
	if not start_skill.is_empty():
		battle.learn_skill(skill_table.get(start_skill, {}))
	var result: BotRun = BotRun.new(battle)
	result.view_half = ViewFrame.half_from(balance.get("camera", {}))
	return result


## 推進到 until 秒（遊戲時間）、死亡或通關為止。
func play(until: float) -> void:
	while battle.run.elapsed < until and not battle.is_over():
		advance()


## 推進一步：有卡要選就由 bot 選，否則 bot 移動 + 戰鬥一步。
func advance() -> void:
	if battle.awaiting_draft():
		var index: int = choose()
		if index < 0 or not battle.choose_card(index):
			push_error("[BotRun] 選卡失敗（%d）" % index)
			battle.run.abandoned = true
		return
	var direction: Vector2 = bot.decide(battle, delta)
	battle.move_player(direction, delta, bot.wants_dodge)
	battle.step(delta, ViewFrame.around(battle.motor.position, view_half))
	observe(delta)


## 由 bot 決定要選哪一張（還沒套用；呼叫端用 Battle.choose_card 或介面的 choose 選）並計數。
func choose() -> int:
	var mode: int = battle.draft_mode()
	var index: int = bot.pick_card(battle)
	if index >= 0:
		if mode == Battle.DRAFT_CHEST:
			chests_opened += 1
		else:
			level_cards += 1
	return index


## 戰鬥推進一步之後記錄（step_delta：這一步的時間）。
func observe(step_delta: float) -> void:
	if battle.run.elapsed == _last_elapsed:
		return
	_last_elapsed = battle.run.elapsed
	if battle.player_damage_enabled:
		var taken: PackedFloat32Array = [
			_sum(battle.enemies.step_hits),
			_sum(battle.hostile.step_hits),
			_sum(battle.hazards.step_hits)
		]
		var keep: float = pow(RECENT_DECAY, step_delta)
		for k: int in taken.size():
			raw_taken[k] += taken[k]
			recent_taken[k] = recent_taken[k] * keep + taken[k]
	var run: RunState = battle.run
	while level_times.size() < run.level:
		level_times.append(run.elapsed)
	lowest_hp_ratio = minf(lowest_hp_ratio, run.hp / maxf(run.max_hp, 1.0))
	_read_announcements()


func _read_announcements() -> void:
	var director: SpawnDirector = battle.director
	if director == null:
		return
	# announcements 每一步由導演重填；只看這一步新增的頭目與災主。
	for announcement: Dictionary in director.announcements:
		var kind: String = str(announcement.get("kind", ""))
		if kind != SpawnDirector.ANNOUNCE_BOSS and kind != SpawnDirector.ANNOUNCE_CALAMITY:
			continue
		arrivals.append({"time": battle.run.elapsed, "kind": kind, "level": battle.run.level})
		if kind == SpawnDirector.ANNOUNCE_CALAMITY and calamity_at < 0.0:
			calamity_at = battle.run.elapsed
			calamity_level = battle.run.level


static func _sum(values: PackedFloat32Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total


## 玩家身邊 radius 內的怪：種類 ID → 數量（看死前被什麼圍住）。
func _near_types(radius: float) -> Dictionary:
	var result: Dictionary = {}
	for index: int in battle.enemies.query_circle(battle.motor.position, radius):
		var id: String = battle.enemies.type_ids[battle.enemies.types[index]]
		result[id] = int(result.get(id, 0)) + 1
	return result


## 到達某個等級的時間（沒到達為 -1）。
func time_of_level(level: int) -> float:
	return level_times[level - 1] if level >= 1 and level <= level_times.size() else -1.0


## 這一局的摘要（報告與測試用）。
func summary() -> Dictionary:
	var run: RunState = battle.run
	var skills: PackedStringArray = []
	for skill: SkillInstance in battle.skills.skills:
		skills.append("%s Lv.%d" % [skill.id, skill.level])
	return {
		"class": battle.class_id,
		"elapsed": snappedf(run.elapsed, 0.1),
		"alive": run.is_alive(),
		"cleared": run.cleared,
		"level": run.level,
		"kills": run.kills,
		"calamity_at": snappedf(calamity_at, 0.1),
		"calamity_level": calamity_level,
		"lv5": snappedf(time_of_level(5), 0.1),
		"lv10": snappedf(time_of_level(10), 0.1),
		"lv20": snappedf(time_of_level(20), 0.1),
		"lv30": snappedf(time_of_level(30), 0.1),
		"chests": chests_opened,
		"silver_earned": roundi(battle.silver_earned),
		"meat_eaten": battle.meat.total_eaten,
		"dodges": battle.motor.dodge_count,
		"dodges_hazard": bot.dodge.hazard_dodges,
		"dodges_crowd": bot.dodge.crowd_dodges,
		"lowest_hp": snappedf(lowest_hp_ratio, 0.01),
		"raw_taken": [roundi(raw_taken[0]), roundi(raw_taken[1]), roundi(raw_taken[2])],
		"recent_taken": [roundi(recent_taken[0]), roundi(recent_taken[1]), roundi(recent_taken[2])],
		"near_at_end": _near_types(4.0),
		"max_hp": roundi(run.max_hp),
		"god": battle.god.id if battle.god != null else "",
		"skills": skills,
		"damage": battle.run.damage_by_source,
	}
