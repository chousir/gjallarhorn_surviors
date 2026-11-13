class_name BasicAttack
extends RefCounted
## 普攻（S1.4-06：冷卻完成且射程內有敵人時自動施放）。傷害走正式公式（03-formulas.md 第 3 節，
## 由 DamageCalculator 計算，每個目標各自判定爆擊）；間隔依武器（第 5 節，Battle 每一步更新）。
##
## 兩種（D-09：普攻只打單體，扇形是技能「橫掃」ArcBehavior，貫穿留給天賦與神祇）：
## - melee_single（劍士）：打射程內最優先的一個目標（Targeting：階級高的優先，同階級取最近）。
##   數量詞條每張多打一個不同的目標（最多 +3 張，S1.5-05），依優先順序取前 1 + 數量 個。
## - projectile（魔法師）：朝優先目標發射投射物（魔力彈一次兩發、各瞄不同目標），交給 ProjectileManager。
## 射程內沒有看得到的敵人（D-10：牆後的不算）時不出手，冷卻停在「就緒」，敵人一進射程就立刻出手。
## 攻擊方向（aim）與玩家的移動朝向分開記錄，不影響移動。不依賴場景樹。

const KIND_MELEE_SINGLE: String = "melee_single"
const KIND_PROJECTILE: String = "projectile"
## 目標中心幾乎與玩家重疊時，不更新攻擊方向。
const MIN_DISTANCE: float = 0.0001

## 技能 ID（傷害來源），例如 sw_basic、mg_basic。
var id: String = ""
var kind: String = ""
## 兩次出手的間隔（秒）。use_weapon_interval 為 true 時由 Battle 每一步依 03-formulas.md 第 5 節更新。
var interval: float = 0.0
var use_weapon_interval: bool = false
## 攻擊力來源（atk、matk、hybrid）與技能倍率。
var scaling: String = ""
var multiplier: float = 0.0
## 射程：怪物身體離玩家中心多近才會出手。
var reach: float = 0.0
var projectile_speed: float = 0.0
var projectile_radius: float = 0.0
## 投射物普攻一次發射幾顆、散開的角度（魔力彈）。
var projectile_count: int = 1
var spread: float = 0.0
## 距離下一次能出手的時間（秒）；0 = 就緒。
var cooldown: float = 0.0
## 最近一次出手的方向（單位向量）。
var aim: Vector2 = Vector2(0.0, 1.0)
## 累計出手次數（顯示端用來偵測「這一幀揮了一刀」）。
var attack_count: int = 0
## 近戰最近一次出手打到的目標位置（顯示端畫光束用；投射物普攻不使用）。
var last_targets: PackedVector2Array = []
## 強化卡（WP3.1）：等級（每張 +1）與詞條合計（詞條見資料的 affix_pool）。
var level: int = 1
var affixes: Dictionary[String, float] = {}
## 沒有詞條時的倍率與射程。
var base_multiplier: float = 0.0
var base_reach: float = 0.0
## 射程的外部加成（射程祝福，只給近戰；WP3.2）：和射程詞條相加。
var reach_bonus: float = 0.0


## 由技能資料（data/skills/sw_basic.json 等，behavior = basic_attack）建立。
static func from_skill(skill: Dictionary) -> BasicAttack:
	var params: Variant = skill.get("params", {})
	var config: Dictionary = (params as Dictionary).duplicate() if params is Dictionary else {}
	config["id"] = skill.get("id", "")
	config["kind"] = skill.get("kind", "")
	config["interval"] = skill.get("fixed_interval", 0.0)
	config["scaling"] = skill.get("scaling", "")
	config["multiplier"] = skill.get("base_multiplier", 0.0)
	config["range"] = skill.get("range", 0.0)
	var attack: BasicAttack = BasicAttack.new(config)
	attack.use_weapon_interval = bool(skill.get("use_weapon_interval", false))
	return attack


## config：普攻的設定（id、kind、interval、scaling、multiplier、range、projectile_speed、
## projectile_radius、projectile_count、spread_deg）。正式資料用 from_skill；測試可以直接給字典。
func _init(config: Dictionary) -> void:
	id = str(config.get("id", ""))
	kind = str(config.get("kind", ""))
	interval = float(config.get("interval", 0.0))
	scaling = str(config.get("scaling", ""))
	multiplier = float(config.get("multiplier", 0.0))
	reach = float(config.get("range", 0.0))
	base_multiplier = multiplier
	base_reach = reach
	projectile_speed = float(config.get("projectile_speed", 0.0))
	projectile_radius = float(config.get("projectile_radius", 0.0))
	projectile_count = maxi(1, int(config.get("projectile_count", 1)))
	spread = deg_to_rad(float(config.get("spread_deg", 0.0)))


func is_melee() -> bool:
	return kind == KIND_MELEE_SINGLE


## 近戰一次打幾個目標：1 + 數量詞條。
func target_count() -> int:
	return 1 + int(affixes.get(SkillInstance.AFFIX_COUNT, 0.0))


## 一次出手的數量（tooltip 用）：近戰是目標數，投射物是發射數。
func count() -> int:
	return target_count() if is_melee() else projectile_count


## 取得一張強化詞條（damage、range 相加後乘上 (1 + 合計)；count 直接加，與 SkillInstance 相同）。
func add_affix(affix: String, amount: float) -> void:
	affixes[affix] = affixes.get(affix, 0.0) + amount
	level += 1
	_recompute()


## 設定射程的外部加成（Battle 在道具改變時呼叫）。
func set_reach_bonus(bonus: float) -> void:
	reach_bonus = bonus
	_recompute()


func _recompute() -> void:
	multiplier = base_multiplier * (1.0 + affixes.get(SkillInstance.AFFIX_DAMAGE, 0.0))
	reach = base_reach * (1.0 + affixes.get(SkillInstance.AFFIX_RANGE, 0.0) + reach_bonus)


## 前進一步；冷卻完成且射程內有敵人就出手。回傳這一步是否出手。
## calculator：計算每一下傷害（含本局等級、爆擊）。
func step(
	delta: float,
	player_position: Vector2,
	player_radius: float,
	calculator: DamageCalculator,
	enemies: EnemyManager,
	projectiles: ProjectileManager,
	hit_log: HitLog
) -> bool:
	# 冷卻中才倒數；在這一步內冷卻結束時，超過的時間會算進下一次的間隔（不受幀率影響）。
	# 就緒時停在 0：從閒置到出手不會「預支」時間。
	if cooldown > 0.0:
		cooldown -= delta
		if cooldown > 0.0:
			return false
	var target: int = nearest_target(player_position, enemies)
	if target == EnemyManager.NONE:
		# 沒有目標時停在就緒，不累積欠下的出手次數。
		cooldown = 0.0
		return false
	var offset: Vector2 = enemies.positions[target] - player_position
	if offset.length() > MIN_DISTANCE:
		aim = offset.normalized()
	cooldown += interval
	attack_count += 1
	if kind == KIND_MELEE_SINGLE:
		# 依優先順序取前 1 + 數量 個不同的目標（第一個就是上面的 target）。
		last_targets.clear()
		for index: int in Targeting.best_targets(enemies, player_position, reach, target_count()):
			last_targets.append(enemies.positions[index])
			var hit: float = calculator.roll(scaling, multiplier)
			hit_log.strike(enemies, index, hit, id, calculator.last_crit, calculator.last_type)
	elif kind == KIND_PROJECTILE:
		# 多發時每一發瞄準依優先順序的不同目標（目標不夠時輪流），避免全部打在同一隻造成浪費；
		# 同一個目標的多發在 spread 內散開。
		var targets: PackedInt32Array = Targeting.best_targets(
			enemies, player_position, reach, projectile_count
		)
		for k: int in projectile_count:
			var turn: float = 0.0
			if projectile_count > targets.size() and projectile_count > 1:
				turn = lerpf(-spread * 0.5, spread * 0.5, float(k) / float(projectile_count - 1))
			var toward: Vector2 = enemies.positions[targets[k % targets.size()]] - player_position
			var direction: Vector2 = toward.normalized() if toward.length_squared() > 0.0 else aim
			var amount: float = calculator.roll(scaling, multiplier)
			projectiles.fire(
				player_position + direction * player_radius,
				direction.rotated(turn),
				projectile_speed,
				projectile_radius,
				amount,
				reach,
				id,
				calculator.last_crit,
				calculator.last_type
			)
	return true


## 射程內（以怪物身體計）最優先的目標（Targeting：階級高的優先，同階級取最近）；沒有時回傳 NONE。
func nearest_target(player_position: Vector2, enemies: EnemyManager) -> int:
	return Targeting.best_target(enemies, player_position, reach)
