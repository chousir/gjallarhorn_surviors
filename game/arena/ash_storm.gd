class_name AshStorm
extends RefCounted
## 灰燼風暴（SX-22；地圖檔 hazards.ash_storm）：每隔一段時間颳起一陣，持續 duration 秒。
## - 時間：第一次在 first_time，之後每 interval 秒（從上一次開始算）。開始前 warning_time 秒發公告
##   （HUD 橫幅）。頭目或災主登場的前後 quiet_around_boss 秒內不發動，順延到登場後（沿用
##   EventDirector.postponed）。災主登場後不再發動，正在颳的也停下來。
## - 效果：玩家移速 × move_multiplier（怪物不變、不扣血）；畫面的霧變濃、光變暗（AshStormView 疊在
##   時段天氣上，開始與結束各用 fade 秒漸變）。
## 時間用生成導演的時鐘（director.elapsed）；沒有生成導演的地圖用本局時間、不順延。不用亂數。
## 不依賴場景樹。

const KEY_FIRST_TIME: String = "first_time"
const KEY_INTERVAL: String = "interval"
const KEY_DURATION: String = "duration"
const KEY_WARNING_TIME: String = "warning_time"
const KEY_MOVE_MULTIPLIER: String = "move_multiplier"
const KEY_FADE: String = "fade"
## 公告的種類（HUD 依此選橫幅文字）。
const ANNOUNCE_WARNING: String = "ash_storm_warning"

var first_time: float = INF
var interval: float = INF
var duration: float = 0.0
var warning_time: float = 0.0
var move_multiplier: float = 1.0
var fade: float = 0.0
## 下一次的開始時間；是否已經預告、正在颳、這一陣什麼時候開始與結束；是否已停用（災主登場）。
var next_at: float = INF
var warned: bool = false
var active: bool = false
var started_at: float = -INF
var ends_at: float = -INF
var halted: bool = false
## 每一陣的開始時間（測試與報告用）。
var start_times: PackedFloat32Array = []


func _init(config: Dictionary) -> void:
	first_time = float(config.get(KEY_FIRST_TIME, INF))
	interval = maxf(0.0, float(config.get(KEY_INTERVAL, INF)))
	duration = maxf(0.0, float(config.get(KEY_DURATION, 0.0)))
	warning_time = maxf(0.0, float(config.get(KEY_WARNING_TIME, 0.0)))
	move_multiplier = clampf(float(config.get(KEY_MOVE_MULTIPLIER, 1.0)), 0.0, 1.0)
	fade = maxf(0.0, float(config.get(KEY_FADE, 0.0)))
	next_at = first_time


## 前進一步：預告、開始、結束。
func step(battle: Battle) -> void:
	var director: SpawnDirector = battle.director
	var now: float = director.elapsed if director != null else battle.run.elapsed
	if halted:
		return
	if director != null and _calamity_arrived(director):
		halt()
		return
	if active and now >= ends_at:
		active = false
	if not active and not warned and now >= next_at - warning_time:
		var moved: float = director.events.postponed(next_at) if director != null else next_at
		if moved > next_at:
			next_at = moved
			return
		warned = true
		if director != null:
			director.announce(ANNOUNCE_WARNING, ANNOUNCE_WARNING)
	if warned and now >= next_at:
		start(now)


## 現在就開始一陣（情境與測試也用它）。下一陣從現在算 interval 秒。
func start(now: float) -> void:
	warned = false
	active = true
	started_at = now
	ends_at = now + duration
	next_at = now + interval
	start_times.append(now)


## 停掉（正在颳的也結束），之後不再發動。
func halt() -> void:
	halted = true
	active = false
	warned = false
	next_at = INF


## 玩家移速的倍率（颳風暴時 move_multiplier，否則 1）。
func speed_multiplier() -> float:
	return move_multiplier if active else 1.0


## 畫面效果的強度 0～1：開始後 fade 秒內漸強、結束前 fade 秒內漸弱。
func intensity(now: float) -> float:
	if not active:
		return 0.0
	if fade <= 0.0:
		return 1.0
	return clampf(minf(now - started_at, ends_at - now) / fade, 0.0, 1.0)


static func _calamity_arrived(director: SpawnDirector) -> bool:
	for boss: BossController in director.bosses:
		if boss.calamity:
			return true
	return false
