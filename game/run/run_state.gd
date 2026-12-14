class_name RunState
extends RefCounted
## 一局遠征的局內狀態：本局等級與經驗、玩家 HP、存活時間、擊殺數、
## 各來源的累計傷害。不依賴場景樹；場景結束時跟著 Battle 一起釋放，局內資料自然重置（S1.1-01）。
##
## 規則（S1.5-01）：
## - 本局從 Lv.1、經驗 0 開始。
## - 每升 1 級：總傷害 +3%、最大 HP +0.5%（都由 Lv.1 的基礎值重算，不複利）、立即回復升級後最大 HP 的 30%。
## - 一次拿到很多經驗時可以連升好幾級，多出來的經驗留到下一級。
## 承傷：迴避、護甲、減傷（03-formulas.md 第 9 節）由 Battle 先算好，這裡只扣傳進來的量。

## 本局等級。
var level: int = 1
## 目前這一級已累積的經驗。
var xp: float = 0.0
## 本局取得的經驗總和（含加成）。
var total_xp: float = 0.0
## 遠征結算用的經驗（03-formulas.md 第 21 節）：settlement_xp 是經驗等級差打折後的（Base／Job 經驗由它換算），
## settlement_full_xp 是同樣規則但不打折的（結算畫面的「等級差：經驗 × n%」= 兩者的比）。
## 經驗加成是否算進這兩個由 Battle 決定（expedition.settlement_uses_xp_gain）；沒有另外指定時等於局內經驗。
var settlement_xp: float = 0.0
var settlement_full_xp: float = 0.0
## 升到下一級所需的經驗。
var xp_to_next: float = 0.0
## Lv.1 的最大 HP（職業基礎值）。
var base_max_hp: float = 0.0
var max_hp: float = 0.0
var hp: float = 0.0
## 護盾（03-formulas.md 第 14.2 節）：先於 HP 吸收傷害。沒有來源時永遠是 0。
var shield: float = 0.0
## 已進行的時間（秒）；死亡後停止。
var elapsed: float = 0.0
var kills: int = 0
## 這一局要帶回主城的碎銀（局外，金袋侏儒等；結算時加進帳號的 silver，M-47.3）。
var home_silver: int = 0
## 這一局擊敗的頭目與災主 ID（依擊殺順序，可重複；成就的首殺）。
var slain: PackedStringArray = []
## 擊殺災主 = 通關（SV-12）；之後戰鬥停止、顯示結算。
var cleared: bool = false
## 從暫停選單放棄遠征；之後戰鬥停止、顯示結算。
var abandoned: bool = false
## 技能 ID → 本局累計造成的傷害（04-architecture.md 第 3 節「每筆傷害都帶來源技能 ID」）。
var damage_by_source: Dictionary[String, float] = {}
## 吸血的每秒額度（平衡區段 caps.lifesteal_per_second，由 Battle 建立後設定；預設不限）。
var lifesteal_budget: HealBudget = HealBudget.new()

var _xp_base: float = 0.0
var _xp_linear: float = 0.0
var _xp_quadratic: float = 0.0
## 每升 1 級的傷害與最大 HP 加成、升級回復比例（平衡區段 run_level）。
var _damage_per_level: float = 0.0
var _hp_per_level: float = 0.0
var _heal_ratio: float = 0.0


## class_max_hp：職業的基礎最大 HP；run_level：平衡區段 的 "run_level" 區段。
func _init(class_max_hp: float, run_level: Dictionary) -> void:
	_xp_base = float(run_level.get("xp_base", 0.0))
	_xp_linear = float(run_level.get("xp_linear", 0.0))
	_xp_quadratic = float(run_level.get("xp_quadratic", 0.0))
	_damage_per_level = float(run_level.get("damage_per_level", 0.0))
	_hp_per_level = float(run_level.get("hp_per_level", 0.0))
	_heal_ratio = float(run_level.get("heal_ratio", 0.0))
	base_max_hp = class_max_hp
	max_hp = class_max_hp
	hp = class_max_hp
	xp_to_next = _xp_needed(level)


func is_alive() -> bool:
	return hp > 0.0


## 本局等級帶來的傷害倍率（S1.5-01）。
func damage_multiplier() -> float:
	return damage_multiplier_at(level)


## 某個本局等級的傷害倍率與最大 HP 倍率（升級面板顯示這一級的加成）。
func damage_multiplier_at(at_level: int) -> float:
	return Formulas.run_level_damage_multiplier(at_level, _damage_per_level)


func hp_multiplier_at(at_level: int) -> float:
	return Formulas.run_level_hp_multiplier(at_level, _hp_per_level)


## 取得經驗，回傳這次升了幾級。死亡後不再取得經驗（結算經驗也不再累計）。
## settlement、settlement_full：這次的結算經驗（打折後、未打折）；負值 = 等於 amount。
func add_xp(amount: float, settlement: float = -1.0, settlement_full: float = -1.0) -> int:
	if not is_alive() or amount <= 0.0:
		return 0
	xp += amount
	total_xp += amount
	settlement_xp += amount if settlement < 0.0 else settlement
	settlement_full_xp += amount if settlement_full < 0.0 else settlement_full
	var gained: int = 0
	while xp >= xp_to_next:
		xp -= xp_to_next
		_level_up()
		gained += 1
	return gained


## 直接升 count 級（火盆菁英的獎勵，M-47.2）：每級照樣回血、總傷與最大 HP 成長，經驗不動。
## 死亡後不升。回傳升了幾級。
func grant_instant_levels(count: int) -> int:
	if not is_alive() or count <= 0:
		return 0
	for k: int in count:
		_level_up()
	return count


## 經驗等級差的倍率：結算經驗 ÷ 未打折的結算經驗（沒有經驗時是 1）。
func settlement_ratio() -> float:
	return settlement_xp / settlement_full_xp if settlement_full_xp > 0.0 else 1.0


## 受到一下傷害（減免由呼叫端處理），回傳實際扣掉的 HP。HP 歸零即死亡。
func take_hit(raw_damage: float) -> float:
	if not is_alive() or raw_damage <= 0.0:
		return 0.0
	var dealt: float = minf(raw_damage, hp)
	hp -= dealt
	return dealt


## 地圖危險的傷害量：目前最大 HP 的 ratio（03-formulas.md 第 9.3 節；扣血照 absorb 與 take_hit）。
func max_hp_percent(ratio: float) -> float:
	return Formulas.max_hp_percent_damage(max_hp, ratio)


## 護盾先吸收一部分傷害，回傳剩下要扣 HP 的量（沒有護盾時原樣回傳）。
func absorb(damage: float) -> float:
	if shield <= 0.0 or damage <= 0.0:
		return damage
	var absorbed: float = minf(shield, damage)
	shield -= absorbed
	return damage - absorbed


## 角色數值改變（素質、裝備、增益）後更新 Lv.1 的最大 HP；目前 HP 不變（超過新上限時夾住）。
func refresh_max_hp(class_max_hp: float) -> void:
	base_max_hp = class_max_hp
	max_hp = base_max_hp * hp_multiplier_at(level)
	hp = minf(hp, max_hp)


## 回復 HP（不超過最大 HP），回傳實際回復量。死亡後不再回復。
func heal(amount: float) -> float:
	if not is_alive() or amount <= 0.0:
		return 0.0
	var healed: float = minf(amount, max_hp - hp)
	hp += healed
	return healed


## 吸血的回復：先向每秒額度（lifesteal_budget）申請，回傳實際回復量。
## 角色吸血、嗜血連斬、芬里爾之血走這裡；其他回復用 heal。
func heal_lifesteal(amount: float) -> float:
	var healed: float = heal(lifesteal_budget.allowance(amount, max_hp))
	lifesteal_budget.spend(healed)
	return healed


## 記錄一筆對怪物造成的傷害。
func record_damage(source_id: String, amount: float) -> void:
	damage_by_source[source_id] = damage_by_source.get(source_id, 0.0) + amount


## 推進存活時間；死亡後不再增加。
## 吸血額度依目前最大 HP 回補。
func advance(delta: float) -> void:
	if is_alive():
		elapsed += delta
		lifesteal_budget.refill(delta, max_hp)


func _level_up() -> void:
	level += 1
	max_hp = base_max_hp * hp_multiplier_at(level)
	hp = minf(max_hp, hp + Formulas.run_level_heal(max_hp, _heal_ratio))
	xp_to_next = _xp_needed(level)


func _xp_needed(at_level: int) -> float:
	return Formulas.run_level_xp_to_next(at_level, _xp_base, _xp_linear, _xp_quadratic)
