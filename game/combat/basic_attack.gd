class_name BasicAttack
extends RefCounted
## 普攻（S1.4-06：冷卻完成且射程內有敵人時自動施放）。傷害走正式公式（03-formulas.md 第 3 節，
## 由 DamageCalculator 計算，每個目標各自判定爆擊）；間隔暫時是 classes.json 的固定值，
## 第 5 節的普攻間隔公式在 WP2.3／2.4 接上。
##
## 兩種：
## - melee_arc（劍士）：朝最近的敵人揮一刀，打中前方扇形範圍內的所有怪物。
##   怪物的身體只要有一部分進入扇形就算打中；貼在玩家身上的怪不論方向都打得到。
## - projectile（魔法師）：朝最近的敵人發射一顆投射物，交給 ProjectileManager。
## 射程內沒有敵人時不出手，冷卻停在「就緒」，敵人一進射程就立刻出手。
## 攻擊方向（aim）與玩家的移動朝向分開記錄，不影響移動。不依賴場景樹。

const KIND_MELEE_ARC: String = "melee_arc"
const KIND_PROJECTILE: String = "projectile"
## 怪物中心幾乎與玩家重疊時，視為在扇形內。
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
## 射程：怪物身體離玩家中心多近才會出手（近戰同時是揮砍的半徑）。
var reach: float = 0.0
## 近戰扇形的半角（弧度）。
var half_arc: float = 0.0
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
## 強化卡（WP3.1）：等級（每張 +1）與詞條合計；普攻只會出現傷害與射程（資料的 affix_pool）。
var level: int = 1
var affixes: Dictionary[String, float] = {}
## 沒有詞條時的倍率與射程。
var base_multiplier: float = 0.0
var base_reach: float = 0.0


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


## config：普攻的設定（id、kind、interval、scaling、multiplier、range、arc_deg、projectile_speed、
## projectile_radius）。正式資料用 from_skill；測試可以直接給字典。
func _init(config: Dictionary) -> void:
	id = str(config.get("id", ""))
	kind = str(config.get("kind", ""))
	interval = float(config.get("interval", 0.0))
	scaling = str(config.get("scaling", ""))
	multiplier = float(config.get("multiplier", 0.0))
	reach = float(config.get("range", 0.0))
	base_multiplier = multiplier
	base_reach = reach
	half_arc = deg_to_rad(float(config.get("arc_deg", 0.0))) * 0.5
	projectile_speed = float(config.get("projectile_speed", 0.0))
	projectile_radius = float(config.get("projectile_radius", 0.0))
	projectile_count = maxi(1, int(config.get("projectile_count", 1)))
	spread = deg_to_rad(float(config.get("spread_deg", 0.0)))


## 取得一張強化詞條（damage、range 相加後乘上 (1 + 合計)，與 SkillInstance 相同）。
func add_affix(affix: String, amount: float) -> void:
	affixes[affix] = affixes.get(affix, 0.0) + amount
	level += 1
	multiplier = base_multiplier * (1.0 + affixes.get(SkillInstance.AFFIX_DAMAGE, 0.0))
	reach = base_reach * (1.0 + affixes.get(SkillInstance.AFFIX_RANGE, 0.0))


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
	if kind == KIND_MELEE_ARC:
		for index: int in targets_in_arc(player_position, player_radius, enemies):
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


## 以目前的 aim 揮砍時會打中的所有怪物索引。
func targets_in_arc(
	player_position: Vector2, player_radius: float, enemies: EnemyManager
) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for index: int in enemies.query_circle(player_position, reach):
		var offset: Vector2 = enemies.positions[index] - player_position
		var distance: float = offset.length()
		var radius: float = enemies.radii[index]
		if distance <= radius + player_radius or distance < MIN_DISTANCE:
			result.append(index)
			continue
		# 身體的一部分進入扇形：中心偏離 aim 的角度 ≤ 半角 + 身體所張的半角。
		var spread: float = asin(minf(1.0, radius / distance))
		if absf(aim.angle_to(offset)) <= half_arc + spread:
			result.append(index)
	return result
