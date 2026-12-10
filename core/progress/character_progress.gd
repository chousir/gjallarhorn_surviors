class_name CharacterProgress
extends RefCounted
## 角色的永久等級（S1.1-03、SX-02，03-formulas.md 第 21 節）：遠征結算的 Base／Job 經驗、
## 套用到角色檔（可連升多級、Base 升級給素質點、到上限後經驗不再累積）。不依賴場景樹。
##
## config：平衡區段 character_level；attributes：平衡區段 attributes（每級的素質點）。

## 結算摘要的鍵（Session 與結算畫面共用）。
const KEY_BASE_XP: String = "base_xp"
const KEY_JOB_XP: String = "job_xp"
const KEY_BASE_FROM: String = "base_from"
const KEY_BASE_TO: String = "base_to"
const KEY_JOB_FROM: String = "job_from"
const KEY_JOB_TO: String = "job_to"
const KEY_POINTS: String = "points"


## 這一局結算的經驗：{base_xp, job_xp}。run_xp = 本局撿到的經驗總和（含加成）；
## map_multiplier = 地圖的結算倍率（MapCatalog.settlement_xp_multiplier，M-36）。
static func rewards(
	run_xp: float, cleared: bool, config: Dictionary, map_multiplier: float = 1.0
) -> Dictionary:
	var base_xp: int = Formulas.expedition_base_xp(
		run_xp,
		float(config.get("reward_base_ratio", 0.0)),
		cleared,
		float(config.get("clear_bonus", 0.0)),
		map_multiplier
	)
	return {
		KEY_BASE_XP: base_xp,
		KEY_JOB_XP: Formulas.expedition_job_xp(base_xp, float(config.get("reward_job_ratio", 0.0))),
	}


## Base 等級 level 升到下一級所需經驗。
static func base_xp_to_next(level: int, config: Dictionary) -> int:
	return _to_next(level, config.get("base_xp", {}))


## Job 等級 level 升到下一級所需經驗。
static func job_xp_to_next(level: int, config: Dictionary) -> int:
	return _to_next(level, config.get("job_xp", {}))


## 把經驗加到角色檔（直接改 character），回傳摘要：
## {base_xp, job_xp, base_from, base_to, job_from, job_to, points（這次得到的素質點）}。
## Base 每升一級得「平衡區段 attributes 的算式 points_per_level」點，加到 unspent_points。
## 到等級上限後剩下的經驗歸零（不保留到上限之後）。
static func apply(
	character: Dictionary, base_gain: int, job_gain: int, config: Dictionary, attributes: Dictionary
) -> Dictionary:
	var summary: Dictionary = {
		KEY_BASE_XP: base_gain,
		KEY_JOB_XP: job_gain,
		KEY_BASE_FROM: int(character.get("base_level", 1)),
		KEY_JOB_FROM: int(character.get("job_level", 0)),
	}
	var base: Vector2i = _gain(
		int(character.get("base_level", 1)),
		int(character.get("base_xp", 0)) + maxi(0, base_gain),
		int(config.get("base_max_level", 1)),
		config.get("base_xp", {})
	)
	var points: int = 0
	var formulas: FormulaSet = FormulaSet.for_allocation(attributes)
	for new_level: int in range(int(summary[KEY_BASE_FROM]) + 1, base.x + 1):
		points += floori(formulas.evaluate("points_per_level", [new_level]))
	var job: Vector2i = _gain(
		int(character.get("job_level", 0)),
		int(character.get("job_xp", 0)) + maxi(0, job_gain),
		int(config.get("job_max_level", 0)),
		config.get("job_xp", {})
	)
	character["base_level"] = base.x
	character["base_xp"] = base.y
	character["job_level"] = job.x
	character["job_xp"] = job.y
	character["unspent_points"] = int(character.get("unspent_points", 0)) + points
	summary[KEY_BASE_TO] = base.x
	summary[KEY_JOB_TO] = job.x
	summary[KEY_POINTS] = points
	return summary


## 從 level、累積經驗 xp 開始連升，回傳 (新等級, 剩下的經驗)。
static func _gain(level: int, xp: int, max_level: int, curve: Variant) -> Vector2i:
	var current: int = level
	var remaining: int = xp
	while current < max_level:
		var needed: int = _to_next(current, curve)
		if needed <= 0 or remaining < needed:
			break
		remaining -= needed
		current += 1
	if current >= max_level:
		remaining = 0
	return Vector2i(current, remaining)


static func _to_next(level: int, curve: Variant) -> int:
	var coefficients: Dictionary = curve if curve is Dictionary else {}
	return Formulas.character_xp_to_next(
		level,
		float(coefficients.get("base", 0.0)),
		float(coefficients.get("linear", 0.0)),
		float(coefficients.get("quadratic", 0.0))
	)
