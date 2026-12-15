class_name SkillCaster
extends RefCounted
## 本局持有的主動技能（S1.5-03：最多 max_slots 格，普攻另計）與施放流程（04-architecture.md 第 7 節）：
## 冷卻 → 索敵 → 詠唱與鎖定 → 發動 → 二重詠唱 → 冷卻。
##
## - 自動施放（S1.4-06）：冷卻完成且行為找得到目標（射程內看得到的敵人，D-10）才出手；
##   找不到就停在就緒，不累積次數。
## - 詠唱（S1.4-07）：詠唱時間 > 0 時，開始詠唱的那一刻鎖定目標（唯一識別碼 + 位置）；詠唱期間目標還活著
##   就跟著更新位置，死了就停在最後的位置。詠唱完才發動。範圍類行為在詠唱期間顯示金色預警（S1.4-08）。
## - 二重詠唱（第 7 節）：發動後擲一次，成功就立刻免費再發動一次（第二次不會再觸發）。
## - 冷卻在發動時開始；這一步內冷卻結束時超過的時間會算進下一次（與幀率無關）。
## - 命中時的異常狀態：apply_on_hit 依技能資料的 on_hit，對這一步所有帶該技能 ID 的直接命中
##   （含投射物、區域、環繞）統一套用。
## 由 Battle 在怪物移動之後呼叫，所以索引在這一步內穩定。不依賴場景樹。

const STATUS_BURN: String = "burn"
const STATUS_BLEED: String = "bleed"
const STATUS_POISON: String = "poison"
const STATUS_FROSTBITE: String = "frostbite"
## 持續傷害的狀態 ID → EnemyStatuses.Dot。
const DOT_STATUSES: Dictionary[String, int] = {
	STATUS_BURN: EnemyStatuses.Dot.BURN,
	STATUS_BLEED: EnemyStatuses.Dot.BLEED,
	STATUS_POISON: EnemyStatuses.Dot.POISON,
	STATUS_FROSTBITE: EnemyStatuses.Dot.FROSTBITE,
}
## 拉近時在玩家身邊留的空隙。
const PULL_GAP: float = 0.2

var skills: Array[SkillInstance] = []
## 主動技能欄的格數（職業資料的 active_slots：1 轉 4 格、2 轉 5 格）。
var max_slots: int = JobTier.DEFAULT_ACTIVE_SLOTS

var _by_id: Dictionary[String, SkillInstance] = {}


## 學會一個技能；已滿或已經有了就回傳 null。
func add_skill(data: Dictionary) -> SkillInstance:
	var skill_id: String = str(data.get("id", ""))
	if skills.size() >= max_slots or _by_id.has(skill_id) or skill_id.is_empty():
		return null
	var behavior: SkillBehavior = create_behavior(str(data.get("behavior", "")))
	if behavior == null:
		push_error("[SkillCaster] 技能 %s 的行為不存在：%s" % [skill_id, data.get("behavior")])
		return null
	var skill: SkillInstance = SkillInstance.new(data, behavior)
	skills.append(skill)
	_by_id[skill_id] = skill
	return skill


func remove_skill(battle: Battle, skill_id: String) -> void:
	if not _by_id.has(skill_id):
		return
	var skill: SkillInstance = _by_id[skill_id]
	# 移除前先結束持續中的效果（增益的數值修正、區域、環繞）。
	if skill.effect_remaining > 0.0:
		skill.effect_remaining = 0.0
		skill.behavior.step(battle, skill, 0.0)
	battle.stats.block.remove_by_source(BuffBehavior.SOURCE_PREFIX + skill_id)
	battle.refresh_stats()
	battle.zones.remove_skill(skill_id)
	battle.walls.remove_skill(skill_id)
	battle.orbits.remove_skill(skill_id)
	skills.erase(skill)
	_by_id.erase(skill_id)


func get_skill(skill_id: String) -> SkillInstance:
	return _by_id.get(skill_id)


func has_skill(skill_id: String) -> bool:
	return _by_id.has(skill_id)


## 行為基底 ID → 行為物件。
static func create_behavior(behavior_id: String) -> SkillBehavior:
	match behavior_id:
		"single":
			return SingleTargetBehavior.new()
		"multi":
			return MultiTargetBehavior.new()
		"projectile":
			return ProjectileBehavior.new()
		"area":
			return AreaBehavior.new()
		"control":
			return ControlBehavior.new()
		"zone":
			return ZoneBehavior.new()
		"orbit":
			return OrbitBehavior.new()
		"line":
			return LineBehavior.new()
		"chain":
			return ChainBehavior.new()
		"fire_wall":
			return FireWallBehavior.new()
		"buff":
			return BuffBehavior.new()
	return null


# ---- 每一步 ----


func step(battle: Battle, delta: float) -> void:
	for skill: SkillInstance in skills:
		skill.behavior.step(battle, skill, delta)
		if skill.casting:
			_continue_cast(battle, skill, delta)
			continue
		if not skill.requirements_met(battle.stats):
			continue
		if skill.cooldown_remaining > 0.0:
			skill.cooldown_remaining -= delta
			if skill.cooldown_remaining > 0.0:
				continue
		var target: int = skill.behavior.find_target(battle, skill)
		if target == EnemyManager.NONE:
			skill.cooldown_remaining = 0.0
			continue
		skill.locked_uid = battle.enemies.uids[target]
		skill.locked_position = battle.enemies.positions[target]
		var cast_time: float = skill.cast_time(battle.stats)
		if cast_time > 0.0:
			skill.casting = true
			skill.cast_total = cast_time
			skill.cast_remaining = cast_time
		else:
			_release(battle, skill)
	battle.zones.step(battle, delta)
	battle.orbits.step(battle, delta)
	battle.walls.step(battle, delta)


func _continue_cast(battle: Battle, skill: SkillInstance, delta: float) -> void:
	var target: int = battle.enemies.index_of_uid(skill.locked_uid)
	if target != EnemyManager.NONE:
		skill.locked_position = battle.enemies.positions[target]
	skill.cast_remaining -= delta
	if skill.cast_remaining <= 0.0:
		skill.casting = false
		_release(battle, skill)


## 發動（含二重詠唱）並進入冷卻。
func _release(battle: Battle, skill: SkillInstance) -> void:
	var target: int = battle.enemies.index_of_uid(skill.locked_uid)
	# 天賦的金框（破陣）：決定這一次（含二重詠唱）是否強化，發動完清除。
	if battle.talent_runtime != null:
		battle.talent_runtime.before_release(skill)
	skill.behavior.fire(battle, skill, target, skill.locked_position)
	if skill.god != null:
		skill.god.on_cast(battle, skill)
	skill.cast_count += 1
	battle.on_cast(skill)
	if (
		skill.behavior.allows_double_cast()
		and battle.combat_rng.chance(battle.stats.double_cast_rate())
	):
		skill.double_cast_count += 1
		skill.behavior.fire(
			battle, skill, battle.enemies.index_of_uid(skill.locked_uid), skill.locked_position
		)
		# 二重詠唱的第二次也算一次發動（神祇的 on_cast 再觸發一次）。
		if skill.god != null:
			skill.god.on_cast(battle, skill)
	skill.forced_crit = false
	skill.burst_area = 0.0
	skill.cooldown_remaining += skill.cooldown(battle.stats)
	# 天賦金框奧能過載：其他技能的剩餘冷卻減少。
	if battle.talent_runtime != null:
		battle.talent_runtime.after_release(battle, skill)


## 第 slot 格技能的詠唱進度（0～1）；沒有在詠唱回傳 -1。詠唱時間為 0 的技能與二重詠唱的第二次
## 都是立刻發動，不會進入詠唱。
func cast_progress(slot: int) -> float:
	if slot < 0 or slot >= skills.size():
		return -1.0
	var skill: SkillInstance = skills[slot]
	if not skill.casting or skill.cast_total <= 0.0:
		return -1.0
	return clampf(1.0 - skill.cast_remaining / skill.cast_total, 0.0, 1.0)


## 詠唱中、範圍類技能的預警：回傳 [[圓心, 半徑, 已詠唱的比例], …]。
func warnings(battle: Battle) -> Array[Array]:
	var result: Array[Array] = []
	for skill: SkillInstance in skills:
		if not skill.casting:
			continue
		var radius: float = skill.behavior.warning_radius(skill)
		if radius <= 0.0:
			continue
		var progress: float = 1.0 - skill.cast_remaining / maxf(skill.cast_total, 0.0001)
		result.append([skill.behavior.warning_center(battle, skill), radius, progress])
	return result


# ---- 命中時的異常狀態 ----


## 對這一步所有屬於技能的直接命中套用 on_hit（持續傷害本身不再觸發）。
## 只處理呼叫當下已有的命中：爆炸等 on_hit 造成的新命中不會再觸發 on_hit（不會連鎖爆炸）。
## 這一下打死目標時，只處理 explode（火球打死目標照樣爆炸），其他狀態沒有意義。
## 波及（HitLog.splash：盾擊的震擊）不套用。
func apply_on_hit(battle: Battle, first: int = 0) -> void:
	var hits: HitLog = battle.hits
	var total: int = hits.size()
	for k: int in range(first, total):
		if hits.damage_types[k] == HitLog.TYPE_DOT or hits.splash[k] != 0:
			continue
		var skill: SkillInstance = _by_id.get(hits.sources[k])
		if skill == null or skill.on_hit().is_empty():
			continue
		if hits.killed[k] != 0:
			_explode(
				battle,
				skill,
				hits.positions[k],
				hits.indices[k],
				hits.base_amounts[k],
				hits.plain_amounts[k]
			)
		else:
			apply_statuses(
				battle, skill, hits.indices[k], hits.base_amounts[k], hits.plain_amounts[k]
			)


## 神祇的命中掛點：對 hits 的 [first, end)（這一步的直接命中：不含之前的持續傷害與反傷、
## 不含 on_hit 的爆炸、也不含神祇自己造成的傷害）中屬於神祇技能的每一下呼叫 on_hit。持續傷害不算；
## 普攻被動橫掃波及的命中（HitLog.splash）也不算（維達只算主目標）。
func apply_gods(battle: Battle, first: int, end: int) -> void:
	var god: GodModifier = battle.god
	if god == null:
		return
	var hits: HitLog = battle.hits
	for k: int in range(first, mini(end, hits.size())):
		if hits.sources[k] != god.skill_id or hits.damage_types[k] == HitLog.TYPE_DOT:
			continue
		if hits.splash[k] == 0:
			god.on_hit(battle, k)


## 依技能資料的 on_hit 對怪物 index 套用異常狀態。hit_amount：這一下的傷害（爆炸依此計算）；
## plain_amount：這一下未爆擊的傷害（持續傷害的基準，M-37；負的 = 用 hit_amount）。
## 每一筆可以有 chance（機率，走戰鬥亂數）；沒寫就是必定。
func apply_statuses(
	battle: Battle, skill: SkillInstance, index: int, hit_amount: float, plain_amount: float = -1.0
) -> void:
	var enemies: EnemyManager = battle.enemies
	if not enemies.is_alive(index):
		return
	var statuses: EnemyStatuses = enemies.statuses
	var type_index: int = enemies.types[index]
	# 持續傷害加成（持續傷害靈藥）：每跳的傷害 × (1 + 加成)。
	var base: float = plain_amount if plain_amount >= 0.0 else hit_amount
	var dot_hit: float = base * (1.0 + battle.stats.bonus(StatIds.DOT_BONUS))
	var duration_scale: float = SkillQuality.status_duration_scale(skill)
	for entry: Variant in skill.on_hit():
		if not entry is Dictionary:
			continue
		var spec: Dictionary = entry
		if spec.has("chance") and not battle.combat_rng.chance(float(spec["chance"])):
			continue
		var status: String = str(spec.get("status", ""))
		if DOT_STATUSES.has(status):
			_apply_dot(statuses, index, DOT_STATUSES[status], dot_hit, spec, skill, duration_scale)
			continue
		var duration: float = float(spec.get("duration", 0.0)) * duration_scale
		match status:
			"slow":
				statuses.apply_slow(index, type_index, float(spec.get("factor", 1.0)), duration)
			"freeze":
				statuses.apply_freeze(index, type_index, duration)
			"stun":
				statuses.apply_stun(index, type_index, duration)
			"vulnerable":
				statuses.apply_vulnerable(index, float(spec.get("amount", 0.0)), duration)
			"knockback":
				var away: Vector2 = enemies.positions[index] - battle.motor.position
				statuses.apply_knockback(index, type_index, away, float(spec.get("distance", 0.0)))
			"explode":
				_explode(battle, skill, enemies.positions[index], index, hit_amount, base)
			"pull":
				# 拉向玩家，最多拉到貼著玩家為止（挑釁的「吸引怪群」）。
				var toward: Vector2 = battle.motor.position - enemies.positions[index]
				var room: float = (
					toward.length() - enemies.radii[index] - battle.motor.radius - PULL_GAP
				)
				statuses.apply_knockback(
					index, type_index, toward, minf(float(spec.get("distance", 0.0)), room)
				)


## 爆炸（火球術）：以命中點為圓心、半徑 radius，對其他的怪各造成「命中傷害 × multiplier」。
## 被炸到還活著的怪另外套用技能 on_hit 裡的持續傷害（M-37 第 3 點：火球爆炸也上燃燒），基準是
## 「直擊未爆擊的傷害（plain_amount）× multiplier」；其他狀態與爆炸本身不再觸發。
func _explode(
	battle: Battle,
	skill: SkillInstance,
	center: Vector2,
	struck: int,
	hit_amount: float,
	plain_amount: float
) -> void:
	for entry: Variant in skill.on_hit():
		if not entry is Dictionary or str((entry as Dictionary).get("status", "")) != "explode":
			continue
		var spec: Dictionary = entry
		var radius: float = float(spec.get("radius", 0.0)) * skill.area_multiplier()
		battle.effects.add_ring(center, radius, SkillBehavior.effect_color(skill))
		MapInteractables.circle(battle, center, radius, skill.id)
		var inside: PackedInt32Array = battle.enemies.query_circle(center, radius)
		# 視線（D-10【提案】）：從爆炸中心看不到的怪不受影響。
		var ratio: float = float(spec.get("multiplier", 0.0))
		for index: int in Targeting.visible_only(battle.enemies, center, radius, inside):
			if index == struck:
				continue
			var landed: bool = battle.hits.strike(
				battle.enemies,
				index,
				hit_amount * ratio,
				skill.id,
				false,
				HitLog.TYPE_MAGIC,
				skill.element
			)
			if landed and battle.enemies.is_alive(index):
				_apply_dots_only(battle, skill, index, plain_amount * ratio)


## 只套用技能 on_hit 裡的持續傷害（爆炸的波及用）；base：這一下未爆擊的傷害。
func _apply_dots_only(battle: Battle, skill: SkillInstance, index: int, base: float) -> void:
	var statuses: EnemyStatuses = battle.enemies.statuses
	var dot_hit: float = base * (1.0 + battle.stats.bonus(StatIds.DOT_BONUS))
	var duration_scale: float = SkillQuality.status_duration_scale(skill)
	for entry: Variant in skill.on_hit():
		if not entry is Dictionary:
			continue
		var spec: Dictionary = entry
		var status: String = str(spec.get("status", ""))
		if not DOT_STATUSES.has(status):
			continue
		if spec.has("chance") and not battle.combat_rng.chance(float(spec["chance"])):
			continue
		_apply_dot(statuses, index, DOT_STATUSES[status], dot_hit, spec, skill, duration_scale)


## 持續傷害（第 9.1 節）：狀態倍率 = (這一系的倍率（statuses.dots）+ on_hit 的 multiplier) × (1 + on_hit 的 scale)
## （scale 是天賦斷刃深創、熾刃共鳴加的）；持續時間 = (這一系的時間 + on_hit 的 duration) × 品質的狀態時間倍率；
## 層數 = on_hit 的 stacks（沒寫 1）。
static func _apply_dot(
	statuses: EnemyStatuses,
	index: int,
	kind: int,
	dot_hit: float,
	spec: Dictionary,
	skill: SkillInstance,
	duration_scale: float
) -> void:
	statuses.apply_dot(
		index,
		kind,
		(
			dot_hit
			* (statuses.dot_ratio(kind) + float(spec.get("multiplier", 0.0)))
			* (1.0 + float(spec.get("scale", 0.0)))
		),
		(statuses.dot_duration(kind) + float(spec.get("duration", 0.0))) * duration_scale,
		skill.id,
		skill.element,
		int(spec.get("stacks", 1))
	)
