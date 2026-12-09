class_name TalentRuntime
extends RefCounted
## 天賦在戰鬥中要隨狀態變化的部分（07-talents.md 第 4 節的 M2 與金框 K1、K2、K4）：
## - 條件式修正（M2）：HP 低於門檻（背水、飲血）、霸體生效中（堅壁）時才加上。
## - 血怒（K2）：HP 每少最大 HP 的 step，傷害與急速各加一份（最多 max_steps 份）。
## - 堅城（K4）：傷害 + 固定護甲 × damage_per_armor（含霸體的暫時護甲）；近戰普攻的主目標另加
##   固定護甲 × basic_armor_bonus 的換算項傷害（BasicAttack.armor_power，M-51.2）。
## - 破陣（K1）：每施放 every 次主動技能，下一次（含它的二重詠唱）必定爆擊、範圍 + area_bonus。
## 魔法師（07-talents.md 7.6）：
## - 燎原（K5）：燃燒中的怪死亡時，燃燒跳到半徑 radius 內最近的 targets 隻看得到的怪（after_hits）。
## - 奧能過載（K7）：每施放一次主動技能，其他主動技能的剩餘冷卻各減 cooldown_refund 秒（after_release）。
## - 碎冰（K6）不需要每步處理：由 Battle.apply_talents／refresh_stats 設到 HitLog。
## 每一步由 Battle.step 呼叫 step()：狀態（條件、血怒的份數、護甲）沒變時什麼都不做，變了才整批換掉
## 來源 talent_live 的修正。這些修正都不影響最大 HP，所以不必重算 HP。不依賴場景樹。

const SOURCE: String = "talent_live"
const KEYSTONE_BREAK: String = "break_formation"
const KEYSTONE_RAGE: String = "blood_rage"
const KEYSTONE_CITADEL: String = "citadel"
const KEYSTONE_WILDFIRE: String = "wildfire"
const KEYSTONE_SHATTER: String = "shatter"
const KEYSTONE_OVERLOAD: String = "overload"
## 份數計算的容許誤差（HP 剛好 90% 時算 1 份）。
const EPSILON: float = 0.000001

var loadout: TalentLoadout
var low_hp_threshold: float = 0.0
## 破陣：上一次強化之後施放了幾次。
var casts_since_burst: int = 0
## 燎原：累計把火焰傳給了幾隻怪；奧能過載：累計觸發幾次（測試與情境用）。
var wildfire_spreads: int = 0
var overload_triggers: int = 0
## 目前生效的狀態簽名（沒變時不重建修正）。
var _signature: String = ""


func _init(talents: TalentLoadout, threshold: float) -> void:
	loadout = talents
	low_hp_threshold = threshold


## 依目前的 HP、增益與護甲更新條件式修正。
func step(battle: Battle) -> void:
	var ratio: float = battle.run.hp / maxf(battle.run.max_hp, EPSILON)
	var buffs: PackedStringArray = active_buffs(battle)
	var active: PackedStringArray = []
	for k: int in loadout.conditional.size():
		var condition: String = str(loadout.conditional[k]["condition"])
		if TalentLoadout.condition_met(condition, ratio, low_hp_threshold, buffs):
			active.append(str(k))
	var rage_steps: int = 0
	if loadout.has_keystone(KEYSTONE_RAGE):
		rage_steps = rage_steps_for(loadout.keystone(KEYSTONE_RAGE), ratio)
	var armor: float = 0.0
	if loadout.has_keystone(KEYSTONE_CITADEL):
		armor = battle.stats.armor()
		battle.attack.armor_power = (
			armor * float(loadout.keystone(KEYSTONE_CITADEL).get("basic_armor_bonus", 0.0))
		)
	var signature: String = "%s|%d|%.3f" % [",".join(active), rage_steps, armor]
	if signature == _signature:
		return
	_signature = signature
	var block: StatBlock = battle.stats.block
	block.remove_by_source(SOURCE)
	for key: String in active:
		var source: Modifier = loadout.conditional[int(key)]["modifier"]
		block.add_modifier(
			Modifier.new(source.stat_id, source.kind, source.value, SOURCE, source.source_kind)
		)
	if rage_steps > 0:
		var rage: Dictionary = loadout.keystone(KEYSTONE_RAGE)
		block.add_modifier(
			Modifier.flat(
				StatIds.DAMAGE_BONUS,
				float(rage.get("damage_per_step", 0.0)) * rage_steps,
				SOURCE,
				Modifier.SourceKind.TALENT
			)
		)
		block.add_modifier(
			Modifier.flat(
				StatIds.HASTE,
				float(rage.get("haste_per_step", 0.0)) * rage_steps,
				SOURCE,
				Modifier.SourceKind.TALENT
			)
		)
	if armor > 0.0:
		block.add_modifier(
			Modifier.flat(
				StatIds.DAMAGE_BONUS,
				armor * float(loadout.keystone(KEYSTONE_CITADEL).get("damage_per_armor", 0.0)),
				SOURCE,
				Modifier.SourceKind.TALENT
			)
		)


## 血怒的份數：HP 每少最大 HP 的 step 算一份，最多 max_steps 份。
static func rage_steps_for(rage: Dictionary, hp_ratio: float) -> int:
	var size: float = float(rage.get("step", 0.0))
	if size <= 0.0:
		return 0
	var missing: float = clampf(1.0 - hp_ratio, 0.0, 1.0)
	return mini(int(rage.get("max_steps", 0)), floori(missing / size + EPSILON))


## 生效中的增益技能 ID（條件 buff:<技能>）。
static func active_buffs(battle: Battle) -> PackedStringArray:
	var result: PackedStringArray = []
	for skill: SkillInstance in battle.skills.skills:
		if skill.behavior is BuffBehavior and BuffBehavior.is_active(skill):
			result.append(skill.id)
	return result


## 主動技能發動前（SkillCaster._release）：破陣的計數；到了就讓這一次強化。
func before_release(skill: SkillInstance) -> void:
	if not loadout.has_keystone(KEYSTONE_BREAK):
		return
	var rule: Dictionary = loadout.keystone(KEYSTONE_BREAK)
	if casts_since_burst >= int(rule.get("every", 0)):
		casts_since_burst = 0
		skill.forced_crit = true
		skill.burst_area = float(rule.get("area_bonus", 0.0))
	else:
		casts_since_burst += 1


## 主動技能發動完、進入冷卻之後（SkillCaster._release）：奧能過載把其他技能的剩餘冷卻減少。
## 二重詠唱的第二次在同一次 _release 裡，不另外觸發。
func after_release(battle: Battle, skill: SkillInstance) -> void:
	if not loadout.has_keystone(KEYSTONE_OVERLOAD):
		return
	var refund: float = float(loadout.keystone(KEYSTONE_OVERLOAD).get("cooldown_refund", 0.0))
	if refund <= 0.0:
		return
	overload_triggers += 1
	for other: SkillInstance in battle.skills.skills:
		if other != skill and other.cooldown_remaining > 0.0:
			other.cooldown_remaining = maxf(0.0, other.cooldown_remaining - refund)


## 這一步的命中都記下之後、結算之前（Battle.step）：燎原。死掉的怪這一步內還沒被移除，
## 所以牠的燃燒（單層跳傷、層數、剩餘時間、來源）還讀得到。傳出去的是單層跳傷與層數，照 apply_dot 的規則疊上去；
## 牠們之後被燒死時會再傳（下一步的命中）。
func after_hits(battle: Battle) -> void:
	if not loadout.has_keystone(KEYSTONE_WILDFIRE):
		return
	var rule: Dictionary = loadout.keystone(KEYSTONE_WILDFIRE)
	var radius: float = float(rule.get("radius", 0.0))
	var targets: int = int(rule.get("targets", 0))
	if radius <= 0.0 or targets <= 0:
		return
	var hits: HitLog = battle.hits
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	for k: int in hits.size():
		if hits.killed[k] == 0:
			continue
		var dead: int = hits.indices[k]
		var slot: int = dead * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
		var remaining: float = statuses.dot_remaining[slot]
		if remaining <= 0.0:
			continue
		var center: Vector2 = hits.positions[k]
		var near: PackedInt32Array = Targeting.visible_only(
			enemies, center, radius, enemies.query_circle(center, radius)
		)
		for index: int in nearest(enemies, center, near, dead, targets):
			statuses.apply_dot(
				index,
				EnemyStatuses.Dot.BURN,
				statuses.dot_damage[slot],
				remaining,
				statuses.dot_source[slot],
				statuses.dot_element[slot],
				statuses.dot_stacks[slot]
			)
			wildfire_spreads += 1


## candidates 中離 center 最近、還活著、不是 exclude 的最多 limit 隻（由近到遠）。
static func nearest(
	enemies: EnemyManager, center: Vector2, candidates: PackedInt32Array, exclude: int, limit: int
) -> PackedInt32Array:
	var picked: PackedInt32Array = []
	var distances: PackedFloat32Array = []
	for index: int in candidates:
		if index == exclude or not enemies.is_alive(index):
			continue
		var distance: float = center.distance_squared_to(enemies.positions[index])
		var at: int = distances.bsearch(distance)
		distances.insert(at, distance)
		picked.insert(at, index)
		if picked.size() > limit:
			picked.resize(limit)
			distances.resize(limit)
	return picked
