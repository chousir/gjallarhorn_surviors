class_name EnemyStatuses
extends RefCounted
## 一般怪的異常狀態（結構陣列，與 EnemyManager 同索引、同容量）。EnemyManager 在生成時重設、
## 移除時搬移；移動時讀取速度倍率、能否行動與擊退位移。
##
## 狀態與規則（03-formulas.md 第 3 節的持續傷害為【規格】，其餘規則為【提案】，見該檔「異常狀態」）：
## - 持續傷害（燃燒、流血、毒）：每 dot_tick_interval 秒跳一次，每跳傷害在施加當下決定。
##   重複施加：持續時間取較長者，每跳傷害取較高者（最強的那一個生效，不疊加）。
##   每一跳經由 HitLog.strike 結算（由 Battle 在怪物移動之後呼叫 tick），所以會觸發閃白、
##   傷害數字、擊殺與掉落，並記在施加它的技能 ID 底下。持續傷害不吸血、不爆擊。
## - 緩速：移動速度 × factor；重複施加取最慢的倍率、較長的時間。
## - 凍結、暈眩：不能移動、不能造成接觸傷害；時間取較長者。顯示顏色不同（技能與神祇會區分兩者）。
## - 擊退：以 distance ÷ knockback_duration 的速度被推開，直到推完 distance 為止；每一步的位移不超過
##   max_knock_step（小於一格，障礙物索引與流場的格子都不會越界）。記的是「剩下的距離」，所以長幀時
##   不會少推（只是多花幾步）。被擊退時照樣受障礙物與地圖邊界阻擋。
## - 易傷：受到的傷害 × (1 + 易傷%)；重複施加取較高者、較長的時間。
## - 控制抗性：怪物資料的 cc_resistance（0～1）縮短緩速、凍結、暈眩的時間；1 = 免疫。
##   knockback_immune 為 true 的怪不會被擊退（頭目、災主用）。
## - 木樁（試煉場的靜止木樁）：不移動、不攻擊、不放招、不被擊退，直到被移除；其他狀態照常。
## 不依賴場景樹。

## 持續傷害的種類（索引）。
enum Dot { BURN, BLEED, POISON }
const DOT_KINDS: int = 3
## 狀態旗標（顯示用；EnemyView 寫進 custom data，shader 依旗標上色）。
const FLAG_BURN: int = 1
const FLAG_BLEED: int = 2
const FLAG_POISON: int = 4
const FLAG_SLOW: int = 8
const FLAG_FREEZE: int = 16
const FLAG_STUN: int = 32
const FLAG_VULNERABLE: int = 64
const FLAG_KNOCKBACK: int = 128
## 木樁（shader 不上色；只是讓 EnemyManager 走「有狀態」的分支）。
const FLAG_ANCHORED: int = 256
const DOT_FLAGS: PackedInt32Array = [FLAG_BURN, FLAG_BLEED, FLAG_POISON]
## 狀態 ID（資料檔與情境用；02-naming.md 沒有規定，英文通用詞）。
const DOT_IDS: PackedStringArray = ["burn", "bleed", "poison"]

var capacity: int = 0
## 持續傷害：索引 = 怪物索引 × DOT_KINDS + 種類。
var dot_remaining: PackedFloat32Array = []
var dot_damage: PackedFloat32Array = []
var dot_tick: PackedFloat32Array = []
var dot_source: PackedStringArray = []
## 持續傷害的屬性索引（施加它的技能的，ElementIds）。
var dot_element: PackedInt32Array = []
var slow_remaining: PackedFloat32Array = []
var slow_factor: PackedFloat32Array = []
var freeze_remaining: PackedFloat32Array = []
var stun_remaining: PackedFloat32Array = []
var vulnerable_remaining: PackedFloat32Array = []
var vulnerable_amount: PackedFloat32Array = []
## 擊退還要推多遠，以及方向（單位向量）與速度（單位／秒）。
var knock_remaining: PackedFloat32Array = []
var knock_direction: PackedVector2Array = []
var knock_speed: PackedFloat32Array = []
## 1 = 木樁。
var anchored: PackedByteArray = []
## 目前有哪些狀態（FLAG_* 的組合）。
var flags: PackedInt32Array = []
## 累計的持續傷害跳數。
var total_dot_ticks: int = 0

var _tick_interval: float = 0.0
var _knock_duration: float = 0.0
var _max_knock_step: float = 0.0
## 種類索引 → 控制抗性、是否免疫擊退。
var _type_resistance: PackedFloat32Array = []
var _type_knock_immune: PackedByteArray = []


## monsters：data/monsters/ 的清單（順序同 EnemyManager）；config：平衡區段 的 "statuses" 區段；
## cell_size：地圖格寬（擊退每一步的位移上限 = max_knock_step_ratio × cell_size）。
func _init(size: int, monsters: Array[Dictionary], config: Dictionary, cell_size: float) -> void:
	capacity = size
	_tick_interval = float(config.get("dot_tick_interval", 0.0))
	_knock_duration = float(config.get("knockback_duration", 0.0))
	_max_knock_step = float(config.get("max_knock_step_ratio", 0.0)) * cell_size
	for monster: Dictionary in monsters:
		_type_resistance.append(clampf(float(monster.get("cc_resistance", 0.0)), 0.0, 1.0))
		_type_knock_immune.append(1 if bool(monster.get("knockback_immune", false)) else 0)
	dot_remaining.resize(capacity * DOT_KINDS)
	dot_damage.resize(capacity * DOT_KINDS)
	dot_tick.resize(capacity * DOT_KINDS)
	dot_source.resize(capacity * DOT_KINDS)
	dot_element.resize(capacity * DOT_KINDS)
	slow_remaining.resize(capacity)
	slow_factor.resize(capacity)
	freeze_remaining.resize(capacity)
	stun_remaining.resize(capacity)
	vulnerable_remaining.resize(capacity)
	vulnerable_amount.resize(capacity)
	knock_remaining.resize(capacity)
	knock_direction.resize(capacity)
	knock_speed.resize(capacity)
	anchored.resize(capacity)
	flags.resize(capacity)


## 清掉一個格位的所有狀態（生成時呼叫）。
func reset(index: int) -> void:
	for kind: int in DOT_KINDS:
		var slot: int = index * DOT_KINDS + kind
		dot_remaining[slot] = 0.0
		dot_damage[slot] = 0.0
		dot_tick[slot] = 0.0
	slow_remaining[index] = 0.0
	slow_factor[index] = 1.0
	freeze_remaining[index] = 0.0
	stun_remaining[index] = 0.0
	vulnerable_remaining[index] = 0.0
	vulnerable_amount[index] = 0.0
	knock_remaining[index] = 0.0
	knock_direction[index] = Vector2.ZERO
	knock_speed[index] = 0.0
	anchored[index] = 0
	flags[index] = 0


## 把 from 的狀態搬到 to（移除怪物、把最後一隻搬進空位時呼叫）。
func move(from: int, to: int) -> void:
	for kind: int in DOT_KINDS:
		var source: int = from * DOT_KINDS + kind
		var target: int = to * DOT_KINDS + kind
		dot_remaining[target] = dot_remaining[source]
		dot_damage[target] = dot_damage[source]
		dot_tick[target] = dot_tick[source]
		dot_source[target] = dot_source[source]
		dot_element[target] = dot_element[source]
	slow_remaining[to] = slow_remaining[from]
	slow_factor[to] = slow_factor[from]
	freeze_remaining[to] = freeze_remaining[from]
	stun_remaining[to] = stun_remaining[from]
	vulnerable_remaining[to] = vulnerable_remaining[from]
	vulnerable_amount[to] = vulnerable_amount[from]
	knock_remaining[to] = knock_remaining[from]
	knock_direction[to] = knock_direction[from]
	knock_speed[to] = knock_speed[from]
	anchored[to] = anchored[from]
	flags[to] = flags[from]


# ---- 施加 ----


## 持續傷害：每跳 tick_damage，持續 duration 秒，記在 source_id 底下；element：屬性索引（ElementIds）。
func apply_dot(
	index: int,
	kind: int,
	tick_damage: float,
	duration: float,
	source_id: String,
	element: int = ElementIds.NEUTRAL
) -> void:
	if _tick_interval <= 0.0 or duration <= 0.0:
		return
	var slot: int = index * DOT_KINDS + kind
	if dot_remaining[slot] <= 0.0:
		dot_tick[slot] = _tick_interval
		dot_damage[slot] = tick_damage
		dot_source[slot] = source_id
		dot_element[slot] = element
	elif tick_damage > dot_damage[slot]:
		dot_damage[slot] = tick_damage
		dot_source[slot] = source_id
		dot_element[slot] = element
	dot_remaining[slot] = maxf(dot_remaining[slot], duration)
	flags[index] |= DOT_FLAGS[kind]


## 緩速：移動速度 × factor（0～1）。
func apply_slow(index: int, type_index: int, factor: float, duration: float) -> void:
	var time: float = _resisted(type_index, duration)
	if time <= 0.0:
		return
	slow_factor[index] = (
		minf(slow_factor[index], factor)
		if slow_remaining[index] > 0.0
		else clampf(factor, 0.0, 1.0)
	)
	slow_remaining[index] = maxf(slow_remaining[index], time)
	flags[index] |= FLAG_SLOW


func apply_freeze(index: int, type_index: int, duration: float) -> void:
	var time: float = _resisted(type_index, duration)
	if time > 0.0:
		freeze_remaining[index] = maxf(freeze_remaining[index], time)
		flags[index] |= FLAG_FREEZE


func apply_stun(index: int, type_index: int, duration: float) -> void:
	var time: float = _resisted(type_index, duration)
	if time > 0.0:
		stun_remaining[index] = maxf(stun_remaining[index], time)
		flags[index] |= FLAG_STUN


## 擊退：朝 direction 推開 distance（以 distance ÷ knockback_duration 的速度）。新的擊退取代舊的。
func apply_knockback(index: int, type_index: int, direction: Vector2, distance: float) -> void:
	if _type_knock_immune[type_index] != 0 or _knock_duration <= 0.0 or distance <= 0.0:
		return
	if anchored[index] != 0:
		return
	if direction.length_squared() <= 0.0:
		return
	knock_direction[index] = direction.normalized()
	knock_speed[index] = distance / _knock_duration
	knock_remaining[index] = distance
	flags[index] |= FLAG_KNOCKBACK


## 易傷：受到的傷害 × (1 + amount)。
func apply_vulnerable(index: int, amount: float, duration: float) -> void:
	vulnerable_amount[index] = (
		maxf(vulnerable_amount[index], amount) if vulnerable_remaining[index] > 0.0 else amount
	)
	vulnerable_remaining[index] = maxf(vulnerable_remaining[index], duration)
	flags[index] |= FLAG_VULNERABLE


# ---- 查詢（EnemyManager 移動時用） ----


## 把剛生成的怪變成木樁（要在 EnemyManager.spawn 之後呼叫：生成時會重設狀態）。
func anchor(index: int) -> void:
	anchored[index] = 1
	flags[index] |= FLAG_ANCHORED


## 能不能移動與攻擊（凍結、暈眩、木樁時不行）。
func can_act(index: int) -> bool:
	return freeze_remaining[index] <= 0.0 and stun_remaining[index] <= 0.0 and anchored[index] == 0


func speed_factor(index: int) -> float:
	return slow_factor[index] if slow_remaining[index] > 0.0 else 1.0


func vulnerability(index: int) -> float:
	return vulnerable_amount[index] if vulnerable_remaining[index] > 0.0 else 0.0


## 取出這一步的擊退位移（不超過 max_knock_step 與剩下的距離），並從剩下的距離扣掉。
## EnemyManager 每一步對每隻怪最多呼叫一次。
func consume_knock(index: int, delta: float) -> Vector2:
	var left: float = knock_remaining[index]
	if left <= 0.0:
		return Vector2.ZERO
	var travel: float = minf(minf(knock_speed[index] * delta, _max_knock_step), left)
	knock_remaining[index] = left - travel
	return knock_direction[index] * travel


# ---- 每一步 ----


## 倒數所有狀態，並把到期的持續傷害跳數經由 hit_log 打在怪物身上。
## 由 Battle 在 EnemyManager.step 之後呼叫（這時索引在這一步內穩定）。
func tick(delta: float, enemies: EnemyManager, hit_log: HitLog) -> void:
	for index: int in enemies.count:
		if flags[index] == 0:
			continue
		var active: int = 0
		for kind: int in DOT_KINDS:
			var slot: int = index * DOT_KINDS + kind
			if dot_remaining[slot] <= 0.0:
				continue
			dot_remaining[slot] -= delta
			dot_tick[slot] -= delta
			while dot_tick[slot] <= 0.0 and enemies.is_alive(index):
				dot_tick[slot] += _tick_interval
				total_dot_ticks += 1
				hit_log.strike(
					enemies,
					index,
					dot_damage[slot],
					dot_source[slot],
					false,
					HitLog.TYPE_DOT,
					dot_element[slot]
				)
			if dot_remaining[slot] > 0.0:
				active |= DOT_FLAGS[kind]
		# Packed 陣列傳進函式會被複製，所以倒數直接寫在這裡。
		slow_remaining[index] = maxf(0.0, slow_remaining[index] - delta)
		if slow_remaining[index] > 0.0:
			active |= FLAG_SLOW
		freeze_remaining[index] = maxf(0.0, freeze_remaining[index] - delta)
		if freeze_remaining[index] > 0.0:
			active |= FLAG_FREEZE
		stun_remaining[index] = maxf(0.0, stun_remaining[index] - delta)
		if stun_remaining[index] > 0.0:
			active |= FLAG_STUN
		vulnerable_remaining[index] = maxf(0.0, vulnerable_remaining[index] - delta)
		if vulnerable_remaining[index] > 0.0:
			active |= FLAG_VULNERABLE
		if knock_remaining[index] > 0.0:
			active |= FLAG_KNOCKBACK
		if anchored[index] != 0:
			active |= FLAG_ANCHORED
		flags[index] = active


func _resisted(type_index: int, duration: float) -> float:
	return duration * (1.0 - _type_resistance[type_index])
