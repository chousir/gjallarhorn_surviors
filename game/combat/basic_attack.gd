class_name BasicAttack
extends RefCounted
## 普攻（S1.4-06：冷卻完成且射程內有敵人時自動施放）。傷害走正式公式（03-formulas.md 第 3 節，
## 由 DamageCalculator 計算，每個目標各自判定爆擊）；間隔依武器（第 5 節，Battle 每一步更新）。
##
## 兩種（D-09：普攻只打單體；扇形與貫穿是普攻的被動，見下面）：
## - melee_single（劍士）：打射程內最優先的一個目標（Targeting：階級高的優先，同階級取最近）。
##   數量詞條每張多打一個不同的目標（不設上限，S1.5-05），依優先順序取前 1 + 數量 個。
## - projectile（魔法師）：朝最優先的一個目標發射投射物，交給 ProjectileManager。魔力彈（D-09 修訂）：
##   基礎 1 發，數量詞條每張 +1 發（不設上限）；全部鎖定同一個目標，以「玩家 → 目標」為中線、
##   每發間隔 spread 對稱散開（總張角超過 max_spread 時等比縮小），追蹤那個目標。
##   偏離中線的那幾發先直飛「到目標距離 × straight_fraction」（看得出扇形）才開始轉向；
##   轉向速率 = max(turn_rate, homing_gain × 速度 ÷ 目前離目標的距離)：越接近轉得越快，
##   所以目標再近也不會繞著牠打轉（ProjectileManager.homing_gains）。
##   目標先死的那幾發不再轉向，直線飛完射程。
## 普攻的被動（SX-14、SX-16；資料在 data/classes/ 的 passives，預設都沒有）：
## - 橫掃（cleave）：揮砍出手時，朝第一個目標的扇形（半徑 = 射程）內看得到的其他怪各受
##   「普攻傷害 × 比例」，各自判定爆擊；這一刀已經打過的怪不重複。這些命中標成「波及」
##   （HitLog.splash），不觸發神祇的命中掛點（維達只算主目標）。
## - 貫穿魔彈（pierce）：魔力彈的貫穿機率加成（和其他來源相加，上限 75%，第 12 節）。
## 射程內沒有看得到的敵人（D-10：牆後的不算）時不出手，冷卻停在「就緒」，敵人一進射程就立刻出手。
## 攻擊方向（aim）與玩家的移動朝向分開記錄，不影響移動。不依賴場景樹。

const KIND_MELEE_SINGLE: String = "melee_single"
const KIND_PROJECTILE: String = "projectile"
## 被動的效果種類（data/classes/ 的 passives 的 effect）。
const PASSIVE_CLEAVE: String = "cleave"
const PASSIVE_PIERCE: String = "pierce"
## 目標中心幾乎與玩家重疊時，不更新攻擊方向。
const MIN_DISTANCE: float = 0.0001

## 技能 ID（傷害來源），例如 sw_basic、mg_basic。
var id: String = ""
var kind: String = ""
## 普攻技能的屬性索引（ElementIds；from_skill 讀技能的 element，沒寫是無屬性）。天賦的火矢／冰矢普攻
## 換掉它（set_talent_element），base_element 是技能資料原本的屬性，重套天賦時還原。
var element: int = ElementIds.NEUTRAL
var base_element: int = ElementIds.NEUTRAL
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
## 投射物普攻：基礎發射幾顆、相鄰兩發的夾角與總張角上限（弧度）。
var projectile_count: int = 1
var spread: float = 0.0
var max_spread: float = 0.0
## 追蹤（魔力彈）：是否追蹤、轉向速率的下限（弧度／秒）、隨距離加快的係數、先直飛的比例（見檔頭）。
var homing: bool = false
var turn_rate: float = 0.0
var homing_gain: float = 0.0
var straight_fraction: float = 0.0
## 同一輪的多發打到同一隻怪時，第 2 發起的倍率（魔力彈 0.65，M-51.3；1 = 不衰減）。
var same_target_falloff: float = 1.0
## 距離下一次能出手的時間（秒）；0 = 就緒。
var cooldown: float = 0.0
## 最近一次出手的方向（單位向量）。
var aim: Vector2 = Vector2(0.0, 1.0)
## 累計出手次數（顯示端用來偵測「這一幀揮了一刀」）。
var attack_count: int = 0
## 二重詠唱（M-05）觸發的免費攻擊次數（不算進 attack_count）。
var double_cast_count: int = 0
## 近戰最近一次出手打到的目標位置（顯示端畫光束用；投射物普攻不使用）。
var last_targets: PackedVector2Array = []
## 強化卡：等級（每張 +1）與詞條合計（詞條見資料的 affix_pool）。
var level: int = 1
var affixes: Dictionary[String, float] = {}
## 沒有詞條時的倍率與射程。
var base_multiplier: float = 0.0
var base_reach: float = 0.0
## 射程的外部加成（射程祝福，只給近戰）：和射程詞條相加後過 curves.attack_range。
var reach_bonus: float = 0.0
## 射程曲線與詞條的來源曲線（CharacterStats.scales；Battle 建立普攻時同步）。預設全部 linear。
var scales: ScaleCurves = ScaleCurves.new()
## 普攻的被動：被動 ID → 等級（0 級不記）。
var passive_levels: Dictionary[String, int] = {}
## 橫掃：扇形內其他怪受到的傷害比例（0 = 沒有這個被動）與扇形的半角（弧度）。
var cleave_ratio: float = 0.0
var cleave_half_arc: float = 0.0
## 橫掃累計揮出幾次（顯示端據此畫扇形）、最近一次波及幾隻。
var cleave_count: int = 0
var last_cleave_hits: int = 0
## 貫穿魔彈：貫穿機率加成。
var pierce_bonus: float = 0.0
## 永久裝備的貫穿機率加成（Battle.refresh_stats 同步）。只有投射物普攻（魔力彈）用得到。
var gear_pierce: float = 0.0
## 貫穿機率的上限（平衡區段 caps.pierce_chance；Battle.refresh_stats 同步）。1 = 沒有上限。
var pierce_cap: float = 1.0
## 天賦：給普攻的詞條（迅斬的冷卻縮減點數；不算張數，Battle.basic_attack_interval 相加）
## 與普攻的傷害加成（沉刃，數值 skill_damage:<普攻 ID>；和傷害詞條相加）。由 Battle 設定。
var talent_affixes: Dictionary = {}
var skill_damage_bonus: float = 0.0
## 數量卡的品質另外給的傷害合計（add_quality_damage），和傷害詞條相加。
var quality_damage: float = 0.0
## 金框堅城（K4，M-51.2）：近戰普攻每個主目標多算的換算項傷害（固定護甲 × basic_armor_bonus；
## 第 3.2 節，吃爆擊與傷害加成）。橫掃的波及不加。TalentRuntime.step 每一步設定；沒有堅城時 0。
var armor_power: float = 0.0
## 場地互動物件（MapInteractables.attach 接上；沒有時 null）：揮砍的扇形打得到物件；射程內沒有怪時
## 改打射程內最近的資源物（自動索敵不選物件；機關不會被自己找去打，只會被順帶打到）。
var interactables: MapInteractables = null


## 由技能資料（data/skills/swordsman/sw_basic.json 等，behavior = basic_attack）建立。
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
	attack.element = ElementIds.of_skill(skill)
	attack.base_element = attack.element
	return attack


## config：普攻的設定（id、kind、interval、scaling、multiplier、range、projectile_speed、
## projectile_radius、projectile_count、spread_deg、max_spread_deg、homing、turn_rate_deg、
## homing_gain、straight_fraction、same_target_falloff）。正式資料用 from_skill；測試可以直接給字典。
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
	max_spread = deg_to_rad(float(config.get("max_spread_deg", 0.0)))
	homing = bool(config.get("homing", false))
	turn_rate = deg_to_rad(float(config.get("turn_rate_deg", 0.0)))
	homing_gain = float(config.get("homing_gain", 0.0))
	straight_fraction = clampf(float(config.get("straight_fraction", 0.0)), 0.0, 1.0)
	same_target_falloff = float(config.get("same_target_falloff", 1.0))


func is_melee() -> bool:
	return kind == KIND_MELEE_SINGLE


## 近戰一次打幾個目標：1 + 數量詞條。
func target_count() -> int:
	return 1 + count_bonus()


## 一次出手的數量：近戰是目標數，投射物是發射數（基礎 + 數量詞條）。
func count() -> int:
	if is_melee():
		return target_count()
	return projectile_count + count_bonus()


## 數量詞條的合計（揮砍是 targets、魔力彈是 projectiles；SkillInstance.COUNT_AFFIXES）。
func count_bonus() -> int:
	var total: float = 0.0
	for affix_id: String in SkillInstance.COUNT_AFFIXES:
		total += affixes.get(affix_id, 0.0)
	return int(total)


## 第 k 發（0 起算，共 amount 發）偏離中線的角度（弧度）：相鄰兩發間隔 spread、對稱展開；
## 總張角超過 max_spread（> 0 時才限制）就等比縮小。
func shot_angle(k: int, amount: int) -> float:
	if amount <= 1:
		return 0.0
	var gap: float = spread
	if max_spread > 0.0 and gap * float(amount - 1) > max_spread:
		gap = max_spread / float(amount - 1)
	return (float(k) - float(amount - 1) * 0.5) * gap


## 偏離中線 angle 的那一發開始轉向前先直飛多久（秒）；distance：發射點到目標中心的距離。
## 沿中線的那一發不必等。
func shot_delay(angle: float, distance: float) -> float:
	if is_zero_approx(angle) or projectile_speed <= 0.0:
		return 0.0
	return straight_fraction * distance / projectile_speed


## 取得一張強化詞條（damage、range 相加後乘上 (1 + 合計)；count 直接加，與 SkillInstance 相同）。
func add_affix(affix: String, amount: float) -> void:
	affixes[affix] = affixes.get(affix, 0.0) + amount
	level += 1
	_recompute()


## 強化卡的品質另外給的傷害（詞條的 quality_damage）；不算張數、不加等級（等級由 add_affix 加）。
func add_quality_damage(amount: float) -> void:
	quality_damage += amount
	_recompute()


## 設定普攻的傷害加成（天賦沉刃；Battle.refresh_stats 呼叫）。
## 天賦改的普攻屬性（TalentLoadout.basic_element，屬性 ID；空字串 = 還原成技能資料的屬性）。
func set_talent_element(element_id: String) -> void:
	element = base_element if element_id.is_empty() else ElementIds.index_of(element_id)


func set_damage_bonus(bonus: float) -> void:
	skill_damage_bonus = bonus
	_recompute()


## 詞條合計（強化卡 + 天賦；各自先過 curves.by_source 的 card、talent 曲線）。
func affix_total(affix: String) -> float:
	return (
		_card_affix(affix)
		+ scales.source_affix(
			ScaleCurves.SOURCE_TALENT, affix, float(talent_affixes.get(affix, 0.0))
		)
	)


## 設定射程的外部加成（Battle 在道具改變時呼叫）。
func set_reach_bonus(bonus: float) -> void:
	reach_bonus = bonus
	_recompute()


## 設定一個被動的等級（data：data/classes/ 的 passives 的一筆；0 = 關閉）。不是這個普攻的被動時不做事。
## 等級超過 max_level 時以 max_level 計。
func set_passive(data: Dictionary, level: int) -> void:
	if str(data.get("skill", "")) != id:
		return
	var values: Array = data.get("values", [])
	var capped: int = clampi(level, 0, mini(int(data.get("max_level", 0)), values.size()))
	var value: float = float(values[capped - 1]) if capped > 0 else 0.0
	var passive_id: String = str(data.get("id", ""))
	if capped > 0:
		passive_levels[passive_id] = capped
	else:
		passive_levels.erase(passive_id)
	match str(data.get("effect", "")):
		PASSIVE_CLEAVE:
			cleave_ratio = value
			cleave_half_arc = deg_to_rad(float(data.get("arc_deg", 0.0))) * 0.5
		PASSIVE_PIERCE:
			pierce_bonus = value


## 依「被動 ID → 等級」套用一組被動（data/classes/ 的 pre_talent_passives，或天賦給的）。
func apply_passives(table: Dictionary, levels: Dictionary) -> void:
	for passive_id: Variant in levels:
		var data: Variant = table.get(passive_id)
		if data is Dictionary:
			set_passive(data, int(levels[passive_id]))


## 貫穿機率（第 12 節：詞條、被動、永久裝備相加，上限 75%）。
func pierce_chance() -> float:
	return Formulas.pierce_chance(
		_card_affix(SkillInstance.AFFIX_PIERCE) + pierce_bonus + gear_pierce, pierce_cap
	)


## 射程 = 基礎 × (1 + curves.attack_range(射程詞條 + 射程祝福))。
func _recompute() -> void:
	multiplier = (
		base_multiplier
		* (1.0 + _card_affix(SkillInstance.AFFIX_DAMAGE) + quality_damage + skill_damage_bonus)
	)
	reach = (
		base_reach
		* (1.0 + scales.attack_range(_card_affix(SkillInstance.AFFIX_RANGE) + reach_bonus))
	)


## 強化卡給的詞條合計（過 curves.by_source.card 的曲線；預設照原值）。
func _card_affix(affix: String) -> float:
	return scales.source_affix(ScaleCurves.SOURCE_CARD, affix, affixes.get(affix, 0.0))


## 前進一步；冷卻完成且射程內有敵人就出手。回傳這一步是否出手。
## calculator：計算每一下傷害（含本局等級、爆擊）。出手後擲二重詠唱（M-05，用 calculator 的亂數與
## 角色的二重詠唱率），成功就免費再打一次；第二次不再擲。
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
		return _attack_object(player_position, player_radius, calculator, projectiles)
	var offset: Vector2 = enemies.positions[target] - player_position
	if offset.length() > MIN_DISTANCE:
		aim = offset.normalized()
	cooldown += interval
	attack_count += 1
	_attack(target, player_position, player_radius, calculator, enemies, projectiles, hit_log)
	if calculator.rng.chance(calculator.stats.double_cast_rate()):
		double_cast_count += 1
		_attack(target, player_position, player_radius, calculator, enemies, projectiles, hit_log)
	return true


## 對 target 出手一次（近戰：揮砍與橫掃；投射物：一輪）。
func _attack(
	target: int,
	player_position: Vector2,
	player_radius: float,
	calculator: DamageCalculator,
	enemies: EnemyManager,
	projectiles: ProjectileManager,
	hit_log: HitLog
) -> void:
	if kind == KIND_MELEE_SINGLE:
		# 依優先順序取前 1 + 數量 個不同的目標（第一個就是上面的 target）。
		last_targets.clear()
		var struck: PackedInt32Array = Targeting.best_targets(
			enemies, player_position, reach, target_count()
		)
		for index: int in struck:
			last_targets.append(enemies.positions[index])
			var hit: float = calculator.roll(scaling, multiplier, 0.0, 0.0, armor_power)
			hit_log.strike(
				enemies,
				index,
				hit,
				id,
				calculator.last_crit,
				calculator.last_type,
				element,
				calculator.last_crit_multiplier
			)
		if cleave_ratio > 0.0:
			_cleave(player_position, player_radius, calculator, enemies, hit_log, struck)
		if interactables != null:
			interactables.hit_swing(player_position, player_radius, aim, reach, cleave_half_arc, id)
	elif kind == KIND_PROJECTILE:
		# 全部打同一個目標：以 aim 為中線扇形散開，各自判定爆擊。
		var origin: Vector2 = player_position + aim * player_radius
		var distance: float = enemies.positions[target].distance_to(origin)
		var amount: int = count()
		var pierce: float = pierce_chance()
		# 這一輪的多發打到同一隻怪會衰減（打到別隻不衰減）；第一發成功發射時才開一輪。
		var falloff: bool = amount > 1 and same_target_falloff < 1.0
		var volley: int = 0
		for k: int in amount:
			var angle: float = shot_angle(k, amount)
			var damage: float = calculator.roll(scaling, multiplier)
			var fired: bool = projectiles.fire(
				origin,
				aim.rotated(angle),
				projectile_speed,
				projectile_radius,
				damage,
				reach,
				id,
				calculator.last_crit,
				calculator.last_type,
				element
			)
			if fired and calculator.last_crit:
				projectiles.set_last_crit_multiplier(calculator.last_crit_multiplier)
			if fired and falloff:
				if volley == 0:
					volley = projectiles.new_volley()
				projectiles.set_last_volley(volley, same_target_falloff)
			if fired and pierce > 0.0:
				projectiles.set_last_pierce(pierce)
			if fired and homing:
				projectiles.set_last_homing(
					enemies.uids[target], turn_rate, shot_delay(angle, distance), homing_gain
				)


## 射程內沒有怪：打射程內最近的資源物（近戰揮一刀，投射物朝它射一輪，不追蹤）。回傳是否出手。
func _attack_object(
	player_position: Vector2,
	player_radius: float,
	calculator: DamageCalculator,
	projectiles: ProjectileManager
) -> bool:
	if interactables == null:
		return false
	var prop: int = interactables.nearest(player_position, reach, MapInteractables.KIND_LOOT)
	if prop < 0:
		return false
	var offset: Vector2 = interactables.positions[prop] - player_position
	if offset.length() > MIN_DISTANCE:
		aim = offset.normalized()
	cooldown += interval
	attack_count += 1
	if kind == KIND_MELEE_SINGLE:
		last_targets = [interactables.positions[prop]]
		interactables.strike(prop, id)
		interactables.hit_swing(player_position, player_radius, aim, reach, cleave_half_arc, id)
		return true
	var origin: Vector2 = player_position + aim * player_radius
	var amount: int = count()
	for k: int in amount:
		var damage: float = calculator.roll(scaling, multiplier)
		projectiles.fire(
			origin,
			aim.rotated(shot_angle(k, amount)),
			projectile_speed,
			projectile_radius,
			damage,
			reach,
			id,
			calculator.last_crit,
			calculator.last_type,
			element
		)
	return true


## 橫掃被動：朝 aim 的扇形內看得到、這一刀還沒打過的怪，各受普攻傷害 × cleave_ratio（標成波及）。
func _cleave(
	player_position: Vector2,
	player_radius: float,
	calculator: DamageCalculator,
	enemies: EnemyManager,
	hit_log: HitLog,
	struck: PackedInt32Array
) -> void:
	cleave_count += 1
	last_cleave_hits = 0
	var inside: PackedInt32Array = ArcShape.targets(
		enemies, player_position, player_radius, aim, reach, cleave_half_arc
	)
	for index: int in Targeting.visible_only(enemies, player_position, reach, inside):
		if struck.has(index):
			continue
		var hit: float = calculator.roll(scaling, multiplier * cleave_ratio)
		if hit_log.strike(
			enemies,
			index,
			hit,
			id,
			calculator.last_crit,
			calculator.last_type,
			element,
			calculator.last_crit_multiplier
		):
			hit_log.mark_splash()
			last_cleave_hits += 1


## 射程內（以怪物身體計）最優先的目標（Targeting：階級高的優先，同階級取最近）；沒有時回傳 NONE。
func nearest_target(player_position: Vector2, enemies: EnemyManager) -> int:
	return Targeting.best_target(enemies, player_position, reach)
