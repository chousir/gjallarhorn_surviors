class_name BossController
extends RefCounted
## 一隻頭目或災主的出招。頭目本身是 EnemyManager 裡的一筆（rank 是 miniboss／boss），所以技能命中、
## 異常狀態、傷害數字、擊殺都和一般怪一樣；這裡只決定它什麼時候停下來、放哪一招。
##
## 狀態：追擊（照移動方式走向玩家、接觸攻擊照常）→ 冷卻 attack_cooldown 秒到了就挑一招 →
## 預備與出招（MonsterCast，招式說明在那裡）→ 連招的下一段 → 收招 MonsterCast.RECOVER_TIME 秒 → 追擊。
##
## 選招：只從「玩家距離在 [min_range, range] 內、這一招自己的 cooldown 好了、放得了（_blocked：這種
## 召喚物沒滿；fog、carts 照 MonsterCast.available）」的招裡挑；
## 一招都不符合時繼續追玩家，不空放。挑法是平滑加權輪替（每招累加自己的 weight，挑累計最高的，
## 再扣掉這一輪全部的權重；同分取前面的）：出現次數照權重比例、不用亂數，權重相同又都符合時就是依序輪流。
## 沒寫 range、cooldown、weight 的招 = 不限距離、沒有自己的冷卻、權重 1（MonsterAbilities）。
##
## 階段（怪物資料的 phases）：HP 比例低於 hp_below 時換成那一段的招式表，冷卻、預備時間、連招間隔
## 乘上 tempo，並發一則公告（HUD 橫幅；banner 是翻譯鍵，沒寫用通用的）。正在出招時等收招後才換。
## 連招（combo）：同一招連放 repeat 次，每段間隔 interval 秒、重新瞄準；整組算一招。
## 貼身範圍：每招有傷害的範圍結算時，玩家中心在「身體半徑 + close_reach」以內也算命中
## （Battle.boss_close_reach，平衡區段 boss_ai）。
## 範圍與投射物的傷害乘上難度的敵人傷害倍率（damage_scale）。不依賴場景樹。
##
## 連續技（sequences，MonsterAbilities 展開；每張招式表自己的一組）：和單招一起進平滑加權輪替
## （權重 weight、整串的冷卻 cooldown × tempo、距離照 range 或第一步的招、第一步是召喚時召喚物滿了
## 不挑，fog、carts 放不了也不挑）。挑到後先「起手預告」boss_ai.sequence_tell 秒（站定，頭上符文閃光），再依序放每一步：
## 每一步是招式表裡的一招（有 combo 就連完），落下後等收尾的移動停下（BossFairness.settle_time），
## 再站定 delay × tempo 秒（BossFairness.sequence_delay），然後放下一步；放不了的步（召喚物滿了、
## fog、carts 放不了）直接算出完。
## at（施放位置）：self = 頭目當下的位置、end = 上一步的終點（MonsterCast.end_point）、player = 玩家。
## 整串算一招（attacks_done 加 1），出完照常收招。
## 換階段：HP 越過門檻時（追擊或收招中）換招式表與節奏、發公告，然後站定 boss_ai.phase_transition 秒
## （STATE_TRANSITION，外框強烈閃爍、鏡頭震一下由畫面端讀狀態與公告），結束後立刻可以出招。
## 起手預告與換階段的秒數讀 Battle.boss_ai（沒寫時 0 = 沒有這段）。
## 階段門檻：還有下一段時，HP 下限（EnemyManager.hp_floors）= 下一段的門檻，一下打不穿，
## 溢出的作廢；HP 停在門檻上就換段（追擊或收招中，所以出招或連續技中會停在門檻上一陣子）。
## 換階段演出中下限 = 當下的 HP（傷害全部作廢），演出結束改成再下一段的門檻（最後一段沒有下限）。

const STATE_CHASE: int = 0
const STATE_WINDUP: int = 1
const STATE_RECOVER: int = 2
const STATE_COMBO: int = 3
## 連續技：起手預告、步與步之間（等移動停下與 delay）。
const STATE_TELL: int = 4
const STATE_LINK: int = 5
## 換階段的站定演出。
const STATE_TRANSITION: int = 6
## 登場後第一招前的時間 = attack_cooldown × 這個比例。
const FIRST_ATTACK_RATIO: float = 0.6
## 換階段的公告種類（SpawnDirector.announce）。
const ANNOUNCE_PHASE: String = "boss_phase"

## 頭目的識別碼與種類。
var uid: int = 0
var type_index: int = -1
var monster_id: String = ""
## 災主（擊殺 = 通關）。
var calamity: bool = false
## 登場時的 HP（血條用）。
var max_hp: float = 0.0
var state: int = STATE_CHASE
## 目前（或上一個）招式在招式表裡的索引。
var attack_index: int = 0
## 累計出了幾招（連招算一招）、幾段（連招每段都算）。
var attacks_done: int = 0
var casts_done: int = 0
## 範圍與投射物的傷害倍率（難度）。
var damage_scale: float = 1.0
## 已經進入的階段數（0 = 登場時的招式表）、目前的節奏倍數。
var phase: int = 0
var tempo: float = 1.0
## 正在放的連續技（目前招式表的 sequences 索引；-1 = 沒有）與第幾步。
var sequence_index: int = -1
var step_index: int = 0
## 累計放完幾串連續技。
var sequences_done: int = 0

var _attacks: Array[Dictionary] = []
var _sequences: Array[Dictionary] = []
var _phases: Array[Dictionary] = []
var _cooldown: float = 0.0
var _timer: float = 0.0
## 每招（後面接著每個連續技）剩下的冷卻、平滑加權輪替的累計值。
var _skill_cooldowns: PackedFloat32Array = []
var _credits: PackedFloat32Array = []
## 連招還剩幾段。
var _combo_left: int = 0
## 出招的執行（同一個物件重複使用，召喚物的紀錄跨招保留）。
var _cast: MonsterCast = MonsterCast.new()
## 連續技步與步之間：還在等收尾的移動停下；上一步的終點。
var _settling: bool = false
var _end_point: Vector2 = Vector2.ZERO
## 這一段狀態（起手預告、換階段）的總長，畫面端算進度用。
var _state_length: float = 0.0


## data：data/monsters/ 的頭目資料（已展開）；index：它在 EnemyManager 的索引（剛生成）。
func _init(enemies: EnemyManager, index: int, data: Dictionary, is_calamity: bool) -> void:
	uid = enemies.uids[index]
	type_index = enemies.types[index]
	monster_id = str(data.get("id", ""))
	calamity = is_calamity
	max_hp = enemies.hp[index]
	_cooldown = float(data.get("attack_cooldown", 1.0))
	for entry: Variant in data.get("phases", []):
		if entry is Dictionary:
			_phases.append(entry)
	_use_skills(data.get("skills", []), data.get(MonsterAbilities.SEQUENCES, []))
	_timer = _cooldown * FIRST_ATTACK_RATIO
	_guard_threshold(enemies)


## 目前的索引；已經死亡時回傳 EnemyManager.NONE。
func index_in(enemies: EnemyManager) -> int:
	return enemies.index_of_uid(uid)


## 前進一步（在 EnemyManager.step 之後）。回傳頭目是否還活著。
func step(battle: Battle, delta: float) -> bool:
	var enemies: EnemyManager = battle.enemies
	var index: int = index_in(enemies)
	if index == EnemyManager.NONE:
		return false
	if state == STATE_CHASE or state == STATE_RECOVER:
		_check_phase(battle, enemies, index)
	if _attacks.is_empty():
		return true
	for k: int in _skill_cooldowns.size():
		_skill_cooldowns[k] -= delta
	_timer -= delta
	match state:
		STATE_CHASE:
			if _timer <= 0.0 and enemies.statuses.can_act(index):
				var pick: int = _pick(battle, enemies, index)
				if pick >= _attacks.size():
					_start_sequence(battle, index, pick)
				elif pick >= 0:
					attack_index = pick
					_skill_cooldowns[pick] = float(current_attack().get("cooldown", 0.0)) * tempo
					_start_attack(battle, index)
		STATE_WINDUP:
			if _cast.advance(battle, index, delta):
				casts_done += 1
				if _combo_left > 0:
					state = STATE_COMBO
					_timer = float(current_attack().get("combo", {}).get("interval", 0.0)) * tempo
				else:
					_finish_attack(battle, index)
		STATE_COMBO:
			if _timer <= 0.0 and enemies.statuses.can_act(index):
				_combo_left -= 1
				_begin(battle, index)
		STATE_TELL:
			if _timer <= 0.0 and enemies.statuses.can_act(index):
				_start_step(battle, index)
		STATE_LINK:
			if _settling and _timer <= 0.0:
				_settle(battle, index)
			if not _settling and _timer <= 0.0 and enemies.statuses.can_act(index):
				step_index += 1
				_start_step(battle, index)
		STATE_RECOVER:
			if _timer <= 0.0:
				state = STATE_CHASE
				_timer = _cooldown * tempo
		STATE_TRANSITION:
			if _timer <= 0.0:
				state = STATE_CHASE
				_timer = 0.0
				_guard_threshold(enemies)
	return true


## 起手預告或換階段演出的進度（0～1）；不在這兩個狀態時 0。
func state_progress() -> float:
	if (state != STATE_TELL and state != STATE_TRANSITION) or _state_length <= 0.0:
		return 0.0
	return clampf(1.0 - _timer / _state_length, 0.0, 1.0)


## 正在預備的這一招已經預備了幾秒（STATE_WINDUP 以外 0）。
func windup_elapsed() -> float:
	return _cast.elapsed() if state == STATE_WINDUP else 0.0


## 正在預備的這一招總共要預備幾秒（STATE_WINDUP 以外 0）。
func windup_duration() -> float:
	return _cast.windup_duration() if state == STATE_WINDUP else 0.0


## 目前（或上一個）招式瞄準的方向。
func aim_direction() -> Vector2:
	return _cast.aim_direction()


## 換階段的站定演出中。
func is_transitioning() -> bool:
	return state == STATE_TRANSITION


## 目前招式表的連續技。
func sequences() -> Array[Dictionary]:
	return _sequences


## 還活著的召喚物數量。monster：只算這一種；空字串 = 全部。
func alive_summons(enemies: EnemyManager, monster: String = "") -> int:
	return _cast.alive_summons(enemies, monster)


## 現在的招式資料。
func current_attack() -> Dictionary:
	return _attacks[attack_index] if attack_index < _attacks.size() else {}


## 這一招（k < 招數）或連續技（k − 招數）現在能不能放：距離、自己的冷卻、放得了（_blocked；
## 連續技看第一步的招）。
func can_use(battle: Battle, enemies: EnemyManager, index: int, k: int) -> bool:
	if _skill_cooldowns[k] > 0.0:
		return false
	var attack: Dictionary = _attacks[k] if k < _attacks.size() else _sequences[k - _attacks.size()]
	var distance: float = enemies.positions[index].distance_to(battle.motor.position)
	if distance < float(attack.get(MonsterAbilities.MIN_RANGE, 0.0)):
		return false
	if attack.has(MonsterAbilities.RANGE) and distance > float(attack[MonsterAbilities.RANGE]):
		return false
	if k >= _attacks.size():
		attack = _attacks[int(((attack["steps"] as Array)[0] as Dictionary)["index"])]
	return not _blocked(battle, attack)


## 這一招現在放不了：召喚物滿了，或 fog、carts 在這張地圖、這個時候放不了（MonsterCast.available）。
func _blocked(battle: Battle, attack: Dictionary) -> bool:
	if str(attack.get("id", "")) == MonsterAbilities.SUMMON:
		return (
			alive_summons(battle.enemies, str(attack.get("monster", "")))
			>= int(attack.get("count", 1))
		)
	return not MonsterCast.available(battle, attack)


## 開始放 attack_index 這一招（有 combo 就連完）。anchor、point：施放位置（MonsterCast.ANCHOR_*）。
func _start_attack(
	battle: Battle,
	index: int,
	anchor: int = MonsterCast.ANCHOR_DEFAULT,
	point: Vector2 = Vector2.ZERO
) -> void:
	_combo_left = int(current_attack().get("combo", {}).get("repeat", 1)) - 1
	_begin(battle, index, anchor, point)


func _begin(
	battle: Battle,
	index: int,
	anchor: int = MonsterCast.ANCHOR_DEFAULT,
	point: Vector2 = Vector2.ZERO
) -> void:
	state = STATE_WINDUP
	# 凋零的降傷在起手時決定（這一招放完之前不變）。
	_cast.begin(
		battle,
		index,
		current_attack(),
		damage_scale * DotEffects.enemy_damage_factor(battle.enemies, index),
		tempo,
		battle.boss_close_reach,
		anchor,
		point
	)


## 一招（含連招）出完：連續技還有下一步就進步間，否則整組算一招、收招。
func _finish_attack(battle: Battle, index: int) -> void:
	if sequence_index >= 0 and step_index + 1 < _steps().size():
		state = STATE_LINK
		_settling = true
		_timer = BossFairness.settle_time(current_attack())
		if _timer <= 0.0:
			_settle(battle, index)
		return
	attacks_done += 1
	if sequence_index >= 0:
		sequences_done += 1
		sequence_index = -1
	state = STATE_RECOVER
	_timer = MonsterCast.RECOVER_TIME


## 挑到連續技：設整串的冷卻、起手預告（沒有預告時直接放第一步）。
func _start_sequence(battle: Battle, index: int, pick: int) -> void:
	sequence_index = pick - _attacks.size()
	step_index = 0
	_skill_cooldowns[pick] = float(_sequences[sequence_index].get("cooldown", 0.0)) * tempo
	_end_point = battle.enemies.positions[index]
	if _seconds(battle, "sequence_tell") > 0.0:
		state = STATE_TELL
		_timer = _seconds(battle, "sequence_tell")
		_state_length = _timer
		battle.enemies.command(index, Vector2.ZERO, _timer)
	else:
		_start_step(battle, index)


## 放連續技的第 step_index 步；放不了的步（_blocked）直接算出完。
func _start_step(battle: Battle, index: int) -> void:
	var step: Dictionary = _steps()[step_index]
	attack_index = int(step["index"])
	if _blocked(battle, current_attack()):
		_finish_attack(battle, index)
		return
	var anchor: int = MonsterCast.ANCHOR_DEFAULT
	var point: Vector2 = Vector2.ZERO
	match str(step.get("at", "")):
		MonsterAbilities.AT_SELF:
			anchor = MonsterCast.ANCHOR_POINT
			point = battle.enemies.positions[index]
		MonsterAbilities.AT_END:
			anchor = MonsterCast.ANCHOR_POINT
			point = _end_point
		MonsterAbilities.AT_PLAYER:
			anchor = MonsterCast.ANCHOR_PLAYER
	_start_attack(battle, index, anchor, point)


## 上一步的移動停下：記下終點，站定 delay 秒。
func _settle(battle: Battle, index: int) -> void:
	_settling = false
	_end_point = _cast.end_point(battle.enemies, index)
	# 收尾多走的那一點時間算進 delay（逐幀累計才不會每一步多一幀）。
	_timer = minf(_timer, 0.0) + BossFairness.sequence_delay(_steps()[step_index + 1], tempo)
	if _timer > 0.0:
		battle.enemies.command(index, Vector2.ZERO, _timer)


## 平衡區段 boss_ai 的秒數（沒寫時 0）。
static func _seconds(battle: Battle, key: String) -> float:
	return maxf(0.0, float(battle.boss_ai.get(key, 0.0)))


func _steps() -> Array:
	return _sequences[sequence_index].get("steps", []) if sequence_index >= 0 else []


## 平滑加權輪替；沒有能放的招時回傳 -1（累計值不變）。
func _pick(battle: Battle, enemies: EnemyManager, index: int) -> int:
	var total: float = 0.0
	var best: int = -1
	for k: int in _credits.size():
		if not can_use(battle, enemies, index, k):
			continue
		var entry: Dictionary = (
			_attacks[k] if k < _attacks.size() else _sequences[k - _attacks.size()]
		)
		var weight: float = float(entry.get("weight", 1.0))
		_credits[k] += weight
		total += weight
		if best < 0 or _credits[k] > _credits[best]:
			best = k
	if best >= 0:
		_credits[best] -= total
	return best


func _use_skills(skills: Array, sequences_data: Array) -> void:
	_attacks.clear()
	for entry: Variant in skills:
		if entry is Dictionary:
			_attacks.append(entry)
	_sequences.clear()
	for entry: Variant in sequences_data:
		if entry is Dictionary:
			_sequences.append(entry)
	_skill_cooldowns = PackedFloat32Array()
	_skill_cooldowns.resize(_attacks.size() + _sequences.size())
	_credits = PackedFloat32Array()
	_credits.resize(_attacks.size() + _sequences.size())
	attack_index = 0
	sequence_index = -1


## 下一段的門檻 HP（max_hp × hp_below）；沒有下一段時 0。HP 下限與換段判定共用這個值。
func threshold_hp() -> float:
	if phase >= _phases.size():
		return 0.0
	return max_hp * float(_phases[phase].get("hp_below", 0.0))


## HP 下限設成下一段的門檻（沒有下一段時拿掉）。
func _guard_threshold(enemies: EnemyManager) -> void:
	var floor_hp: float = threshold_hp()
	if floor_hp > 0.0:
		enemies.hp_floors[uid] = floor_hp
	else:
		enemies.hp_floors.erase(uid)


## HP 到了下一段的門檻（含被下限擋在門檻上）時換招式表與節奏，並發公告。
func _check_phase(battle: Battle, enemies: EnemyManager, index: int) -> void:
	if phase >= _phases.size() or max_hp <= 0.0:
		return
	var next: Dictionary = _phases[phase]
	if enemies.hp[index] > threshold_hp() * (1.0 + EnemyManager.FLOOR_TOLERANCE):
		return
	phase += 1
	tempo = float(next.get("tempo", 1.0))
	_use_skills(next.get("skills", []), next.get(MonsterAbilities.SEQUENCES, []))
	if battle.director != null:
		battle.director.announce(ANNOUNCE_PHASE, monster_id, str(next.get("banner", "")))
	if _seconds(battle, "phase_transition") > 0.0:
		state = STATE_TRANSITION
		_timer = _seconds(battle, "phase_transition")
		_state_length = _timer
		enemies.command(index, Vector2.ZERO, _timer)
		enemies.hp_floors[uid] = enemies.hp[index]
	else:
		_guard_threshold(enemies)
