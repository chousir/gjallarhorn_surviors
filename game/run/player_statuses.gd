class_name PlayerStatuses
extends RefCounted
## 玩家身上的異常狀態：怪物招式命中時給（招式的 status → data/monsters/statuses.json 的 hit_statuses；Battle 套用）。
## - 緩速 slow：移速 × (1 − strength)，duration 秒。
## - 持續傷害 dot（kind：燃燒 burn、中毒 poison、侵蝕 corrosion）：總量 = 那一下實際受到的傷害 × ratio，
##   duration 秒內每 tick 秒扣一次（第一次在命中後 tick 秒）；不擲迴避、不再扣護甲。
## - 定身 root：不能移動、可以攻擊，最多 root_max 秒。
## 同一種（緩速、定身、每一種持續傷害各算一種）再次命中時重新計時並換成新的數值，不疊加。
## tick ≤ 0（平衡區段 player_statuses 沒有）時不給任何狀態。不依賴場景樹。

const SLOW: String = "slow"
const ROOT: String = "root"
const DOT: String = "dot"
## 狀態的欄位。
const KEY_REMAINING: String = "remaining"
const KEY_STRENGTH: String = "strength"
const KEY_PER_TICK: String = "per_tick"
const KEY_NEXT_TICK: String = "next_tick"
const KEY_TICKS_LEFT: String = "ticks_left"
const KEY_SOURCE: String = "source"

## 持續傷害的間隔、定身的上限（秒）。
var tick: float = 0.0
var root_max: float = 0.0
## 狀態鍵（slow、root 或持續傷害的 kind）→ 欄位。依取得順序。
var active: Dictionary[String, Dictionary] = {}
## 這一步持續傷害扣的每一下與來源 ID（每次 step 開頭清空）。
var step_ticks: PackedFloat32Array = []
var step_tick_sources: PackedInt32Array = []


## config：平衡區段 player_statuses（tick、root_max）。
func _init(config: Dictionary) -> void:
	tick = float(config.get("tick", 0.0))
	root_max = float(config.get("root_max", 0.0))


## 命中時給狀態。spec：元素的 status；damage：那一下實際受到的傷害；source：來源 ID。
func apply(spec: Dictionary, damage: float, source: int) -> void:
	var duration: float = float(spec.get("duration", 0.0))
	if tick <= 0.0 or duration <= 0.0:
		return
	var id: String = str(spec.get("id", ""))
	var entry: Dictionary = {KEY_REMAINING: duration, KEY_SOURCE: source}
	match id:
		SLOW:
			entry[KEY_STRENGTH] = clampf(float(spec.get("strength", 0.0)), 0.0, 1.0)
			active[SLOW] = entry
		ROOT:
			entry[KEY_REMAINING] = minf(duration, root_max)
			active[ROOT] = entry
		DOT:
			var ticks: int = maxi(1, roundi(duration / tick))
			entry[KEY_PER_TICK] = damage * float(spec.get("ratio", 0.0)) / ticks
			entry[KEY_TICKS_LEFT] = ticks
			entry[KEY_NEXT_TICK] = tick
			active[str(spec.get("kind", DOT))] = entry


## 前進一步：倒數、持續傷害到時間就記一下（step_ticks），到期的移除。
func step(delta: float) -> void:
	step_ticks.clear()
	step_tick_sources.clear()
	for key: String in active.keys():
		var entry: Dictionary = active[key]
		entry[KEY_REMAINING] = float(entry[KEY_REMAINING]) - delta
		if entry.has(KEY_PER_TICK):
			entry[KEY_NEXT_TICK] = float(entry[KEY_NEXT_TICK]) - delta
			while float(entry[KEY_NEXT_TICK]) <= 0.0 and int(entry[KEY_TICKS_LEFT]) > 0:
				step_ticks.append(float(entry[KEY_PER_TICK]))
				step_tick_sources.append(int(entry[KEY_SOURCE]))
				entry[KEY_TICKS_LEFT] = int(entry[KEY_TICKS_LEFT]) - 1
				entry[KEY_NEXT_TICK] = float(entry[KEY_NEXT_TICK]) + tick
			# 持續傷害扣完最後一下才結束（不看剩餘秒數，避免浮點誤差少扣一下）。
			if int(entry[KEY_TICKS_LEFT]) <= 0:
				active.erase(key)
			continue
		if float(entry[KEY_REMAINING]) <= 0.0:
			active.erase(key)


## 定身中（不能移動，也不能閃避）。
func is_rooted() -> bool:
	return active.has(ROOT)


## 移速倍數：定身 0、緩速 1 − strength、沒有時 1。
func speed_multiplier() -> float:
	if active.has(ROOT):
		return 0.0
	if active.has(SLOW):
		return 1.0 - float(active[SLOW][KEY_STRENGTH])
	return 1.0


func remaining(key: String) -> float:
	return float(active[key][KEY_REMAINING]) if active.has(key) else 0.0


func clear() -> void:
	active.clear()
	step_ticks.clear()
	step_tick_sources.clear()
