class_name EnemyStatuses
extends RefCounted
## 一般怪的異常狀態（結構陣列，與 EnemyManager 同索引、同容量）。EnemyManager 在生成時重設、
## 移除時搬移；移動時讀取速度倍率、能否行動與擊退位移。
##
## 狀態與規則（03-formulas.md 第 3 節的持續傷害為【規格】，其餘規則為【提案】，見該檔「異常狀態」）：
## - 持續傷害（03-formulas.md 第 9.1 節，M-37）：燃燒、流血、凋零（poison）、凍傷四系，各自計層，
##   最多 dot_max_stacks 層。每跳 = 單層跳傷 × (1 + dot_stack_bonus × (層數 − 1))；單層跳傷在施加時決定
##   （呼叫端算好：未爆擊直擊傷害 × 狀態倍率 × (1 + 持續傷害加成)）。重複施加：層數相加（到上限為止）、
##   持續時間取較長者、單層跳傷取較高者（連同來源與屬性）；到期時層數歸零。
##   跳傷間隔 = Formulas.dot_tick_interval（吃玩家的急速，Battle 每一步用 set_haste 設定）。
##   每一跳經由 HitLog.strike 結算（由 Battle 在怪物移動之後呼叫 tick），所以會觸發閃白、
##   傷害數字、擊殺與掉落，並記在施加它的技能 ID 底下。持續傷害不吸血、不爆擊。
## - 凍傷另外每層緩速 frostbite_slow_per_stack，和緩速分開相乘；不吃控制抗性，也不算「緩速中」
##   （is_chilled：天賦 M5 的寒意、神祇絲卡蒂只看緩速）。凍傷 ≥ frozen_stacks 層時，碎冰、裂冰視同凍結
##   （HitLog.counts_as_frozen，M-44 第 3 點④；真的凍結的控制效果不變）。
## - 流血對頭目、災主或正在移動的怪，每跳 × (1 + boss_or_moving_bonus)。
## - 燃燒、凍傷疊滿時記在 dot_full（DotEffects 在這一步的命中之後結算爆燃、碎裂波）；陣亡效果與凋零的降傷
##   也在 DotEffects。
## - 緩速：移動速度 × factor；重複施加取最慢的倍率、較長的時間。
## - 凍結、暈眩：不能移動、不能造成接觸傷害；時間取較長者。顯示顏色不同（技能與神祇會區分兩者）。
## - 擊退：以 distance ÷ knockback_duration 的速度被推開，直到推完 distance 為止；每一步的位移不超過
##   max_knock_step（小於一格，障礙物索引與流場的格子都不會越界）。記的是「剩下的距離」，所以長幀時
##   不會少推（只是多花幾步）。被擊退時照樣受障礙物與地圖邊界阻擋。
## - 易傷：受到的傷害 × (1 + 易傷%)；重複施加取較高者、較長的時間。
## - 控制抗性：怪物資料的 cc_resistance（0～1）縮短緩速、凍結、暈眩的時間；1 = 免疫。
##   knockback_immune 為 true 的怪不會被擊退（頭目、災主用）；hard_cc_immune 為 true 的怪（特性 unstoppable）
##   不會被凍結、暈眩（緩速照吃，金袋侏儒用）。
## - 木樁（試煉場的靜止木樁）：不移動、不攻擊、不放招、不被擊退，直到被移除；其他狀態照常。
## 不依賴場景樹。

## 持續傷害的種類（索引）。
enum Dot { BURN, BLEED, POISON, FROSTBITE }
const DOT_KINDS: int = 4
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
## 512、1024 是 EnemyView 的出招預備與換階段。
const FLAG_FROSTBITE: int = 2048
const DOT_FLAGS: PackedInt32Array = [FLAG_BURN, FLAG_BLEED, FLAG_POISON, FLAG_FROSTBITE]
## 狀態 ID（資料檔與情境用；02-naming.md 沒有規定，英文通用詞）。
const DOT_IDS: PackedStringArray = ["burn", "bleed", "poison", "frostbite"]

var capacity: int = 0
## 持續傷害：索引 = 怪物索引 × DOT_KINDS + 種類。
var dot_remaining: PackedFloat32Array = []
var dot_damage: PackedFloat32Array = []
var dot_tick: PackedFloat32Array = []
var dot_source: PackedStringArray = []
## 持續傷害的屬性索引（施加它的技能的，ElementIds）。
var dot_element: PackedInt32Array = []
## 每系的層數（0 = 沒有）。
var dot_stacks: PackedInt32Array = []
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
## 目前的跳傷間隔（秒；set_haste 依急速更新）與每系最多幾層（statuses.dot_max_stacks）。唯讀。
var tick_interval: float = 0.0
var max_stacks: int = 1
## 每一系的參數（statuses.dots 的一筆，含滿層與陣亡效果的欄位）。
var dot_specs: Array[Dictionary] = []
## 每個持續傷害格位：疊滿、還沒結算滿層效果（只記有滿層效果的燃燒、凍傷）；full_pending 是筆數。
var dot_full: PackedByteArray = []
var full_pending: int = 0
## 凋零每層的降傷與頭目的倍率（DotEffects.enemy_damage_factor）。
var poison_damage_per_stack: float = 0.0
var poison_boss_factor: float = 1.0
## 凍傷幾層起，碎冰、裂冰視同凍結（statuses.dots.frostbite.frozen_stacks；0 = 只看真的凍結）。
var frostbite_frozen_stacks: int = 0

var _base_interval: float = 0.0
var _haste_factor: float = 0.0
var _tick_min: float = 0.0
var _stack_bonus: float = 0.0
var _frostbite_slow: float = 0.0
## 每系的狀態倍率與持續時間（statuses.dots；沒寫的系是 0）。
var _dot_ratios: PackedFloat32Array = []
var _dot_durations: PackedFloat32Array = []
var _has_full_effect: PackedByteArray = []
var _bleed_bonus: float = 0.0
var _knock_duration: float = 0.0
var _max_knock_step: float = 0.0
## 種類索引 → 控制抗性、是否免疫擊退。
var _type_resistance: PackedFloat32Array = []
var _type_knock_immune: PackedByteArray = []
var _type_hard_cc_immune: PackedByteArray = []


## monsters：data/monsters/ 的清單（順序同 EnemyManager）；config：平衡區段 的 "statuses" 區段；
## cell_size：地圖格寬（擊退每一步的位移上限 = max_knock_step_ratio × cell_size）。
func _init(size: int, monsters: Array[Dictionary], config: Dictionary, cell_size: float) -> void:
	capacity = size
	_base_interval = float(config.get("dot_tick_interval", 0.0))
	tick_interval = _base_interval
	_haste_factor = float(config.get("dot_haste_factor", 0.0))
	_tick_min = float(config.get("dot_tick_min", 0.0))
	max_stacks = maxi(1, int(config.get("dot_max_stacks", 1)))
	_stack_bonus = float(config.get("dot_stack_bonus", 0.0))
	_frostbite_slow = float(config.get("frostbite_slow_per_stack", 0.0))
	var dots: Variant = config.get("dots", {})
	for kind: int in DOT_KINDS:
		var entry: Variant = (
			(dots as Dictionary).get(DOT_IDS[kind], {}) if dots is Dictionary else {}
		)
		var spec: Dictionary = entry if entry is Dictionary else {}
		dot_specs.append(spec)
		_dot_ratios.append(float(spec.get("ratio", 0.0)))
		_dot_durations.append(float(spec.get("duration", 0.0)))
		var full: bool = (
			(kind == Dot.BURN and float(spec.get("burst_ratio", 0.0)) > 0.0)
			or (
				kind == Dot.FROSTBITE
				and (
					float(spec.get("full_freeze", 0.0)) > 0.0
					or float(spec.get("burst_matk", 0.0)) > 0.0
				)
			)
		)
		_has_full_effect.append(1 if full else 0)
	_bleed_bonus = float(dot_specs[Dot.BLEED].get("boss_or_moving_bonus", 0.0))
	poison_damage_per_stack = float(dot_specs[Dot.POISON].get("enemy_damage_per_stack", 0.0))
	poison_boss_factor = float(dot_specs[Dot.POISON].get("boss_damage_factor", 1.0))
	frostbite_frozen_stacks = int(dot_specs[Dot.FROSTBITE].get("frozen_stacks", 0))
	_knock_duration = float(config.get("knockback_duration", 0.0))
	_max_knock_step = float(config.get("max_knock_step_ratio", 0.0)) * cell_size
	for monster: Dictionary in monsters:
		_type_resistance.append(clampf(float(monster.get("cc_resistance", 0.0)), 0.0, 1.0))
		_type_knock_immune.append(1 if bool(monster.get("knockback_immune", false)) else 0)
		var hard_cc: bool = bool(monster.get(MonsterAbilities.KEY_HARD_CC_IMMUNE, false))
		_type_hard_cc_immune.append(1 if hard_cc else 0)
	dot_remaining.resize(capacity * DOT_KINDS)
	dot_damage.resize(capacity * DOT_KINDS)
	dot_tick.resize(capacity * DOT_KINDS)
	dot_source.resize(capacity * DOT_KINDS)
	dot_element.resize(capacity * DOT_KINDS)
	dot_stacks.resize(capacity * DOT_KINDS)
	dot_full.resize(capacity * DOT_KINDS)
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
		dot_stacks[slot] = 0
		clear_full(slot)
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
		dot_stacks[target] = dot_stacks[source]
		dot_full[target] = dot_full[source]
		dot_full[source] = 0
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


## 持續傷害：單層每跳 tick_damage、上 stacks 層、持續 duration 秒，記在 source_id 底下；
## element：屬性索引（ElementIds）。
func apply_dot(
	index: int,
	kind: int,
	tick_damage: float,
	duration: float,
	source_id: String,
	element: int = ElementIds.NEUTRAL,
	stacks: int = 1
) -> void:
	if tick_interval <= 0.0 or duration <= 0.0 or stacks <= 0:
		return
	var slot: int = index * DOT_KINDS + kind
	if dot_remaining[slot] <= 0.0:
		dot_tick[slot] = tick_interval
		dot_damage[slot] = tick_damage
		dot_source[slot] = source_id
		dot_element[slot] = element
		dot_stacks[slot] = 0
	elif tick_damage > dot_damage[slot]:
		dot_damage[slot] = tick_damage
		dot_source[slot] = source_id
		dot_element[slot] = element
	dot_stacks[slot] = mini(max_stacks, dot_stacks[slot] + stacks)
	dot_remaining[slot] = maxf(dot_remaining[slot], duration)
	flags[index] |= DOT_FLAGS[kind]
	if dot_stacks[slot] >= max_stacks and _has_full_effect[kind] != 0 and dot_full[slot] == 0:
		dot_full[slot] = 1
		full_pending += 1


## 格位 slot 的滿層效果結算過了（或怪被移除）。
func clear_full(slot: int) -> void:
	if dot_full[slot] != 0:
		dot_full[slot] = 0
		full_pending -= 1


## 玩家的急速改了跳傷間隔（Battle 每一步呼叫；已經在倒數的那一跳不重算）。
func set_haste(haste: float) -> void:
	if _base_interval > 0.0:
		tick_interval = Formulas.dot_tick_interval(_base_interval, haste, _haste_factor, _tick_min)


## 這一系的狀態倍率與持續時間（statuses.dots）。
func dot_ratio(kind: int) -> float:
	return _dot_ratios[kind]


func dot_duration(kind: int) -> float:
	return _dot_durations[kind]


## 第 kind 系這一跳的傷害（含疊層）；沒有時 0。
func dot_tick_damage(index: int, kind: int) -> float:
	var slot: int = index * DOT_KINDS + kind
	if dot_remaining[slot] <= 0.0:
		return 0.0
	return dot_damage[slot] * Formulas.dot_stack_multiplier(dot_stacks[slot], _stack_bonus)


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
	if _type_hard_cc_immune[type_index] != 0:
		return
	var time: float = _resisted(type_index, duration)
	if time > 0.0:
		freeze_remaining[index] = maxf(freeze_remaining[index], time)
		flags[index] |= FLAG_FREEZE


func apply_stun(index: int, type_index: int, duration: float) -> void:
	if _type_hard_cc_immune[type_index] != 0:
		return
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
	var factor: float = slow_factor[index] if slow_remaining[index] > 0.0 else 1.0
	var slot: int = index * DOT_KINDS + Dot.FROSTBITE
	if _frostbite_slow > 0.0 and dot_remaining[slot] > 0.0:
		factor *= maxf(0.0, 1.0 - _frostbite_slow * float(dot_stacks[slot]))
	return factor


## 緩速中（倍率 < 1）；凍傷的緩速不算。
func is_chilled(index: int) -> bool:
	return slow_remaining[index] > 0.0 and slow_factor[index] < 1.0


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
			var amount: float = (
				dot_damage[slot] * Formulas.dot_stack_multiplier(dot_stacks[slot], _stack_bonus)
			)
			if (
				kind == Dot.BLEED
				and _bleed_bonus > 0.0
				and (
					enemies.type_rank[enemies.types[index]] >= EnemyManager.RANK_MINIBOSS
					or enemies.velocities[index] != Vector2.ZERO
				)
			):
				amount *= 1.0 + _bleed_bonus
			while dot_tick[slot] <= 0.0 and enemies.is_alive(index):
				dot_tick[slot] += tick_interval
				total_dot_ticks += 1
				hit_log.strike(
					enemies,
					index,
					amount,
					dot_source[slot],
					false,
					HitLog.TYPE_DOT,
					dot_element[slot]
				)
			if dot_remaining[slot] > 0.0:
				active |= DOT_FLAGS[kind]
			else:
				dot_stacks[slot] = 0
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
