class_name PrivilegeShop
extends RefCounted
## 抽選特權的局外升級（S1.6-08、S1.10-06、03-formulas.md 第 18 節）：在吟遊史官用傳頌點數升級。
## 等級 = 每局次數；存在帳號檔 privilege_levels（特權 ID → 等級，沒有列出的用 平衡區段 initial）。
## 不依賴場景樹；config 是 平衡區段 privileges 區段（每種 {max, stage_one_max, initial, cost_base, cost_step}，
## 另有 stage_two_requires）。
## 兩階段（M-42）：通關 stage_two_requires 這張地圖之前只能升到 stage_one_max；之後才能升到 max。

const KEY_LEVELS: String = "privilege_levels"
const KEY_SAGA: String = "saga_points"
const KEY_CLEARED: String = "cleared_maps"
const KEY_STAGE_TWO: String = "stage_two_requires"

## 升級的檢查結果；不是 OK 時，翻譯表的說明是 UI_SKALD_DENY_<大寫>。
const OK: String = ""
const DENY_UNKNOWN: String = "unknown"
const DENY_MAX: String = "max"
const DENY_POINTS: String = "points"
const DENY_STAGE: String = "stage"


static func initial_level(config: Dictionary, id: String) -> int:
	return int((config.get(id, {}) as Dictionary).get("initial", 0))


static func max_level(config: Dictionary, id: String) -> int:
	return int((config.get(id, {}) as Dictionary).get("max", 0))


## 階段一的上限（沒有寫 = max）。
static func stage_one_max(config: Dictionary, id: String) -> int:
	var entry: Dictionary = config.get(id, {})
	return mini(int(entry.get("stage_one_max", entry.get("max", 0))), max_level(config, id))


## 階段二開了沒：帳號通關了 stage_two_requires（空字串 = 一開始就開）。
static func stage_two_open(account: Dictionary, config: Dictionary) -> bool:
	var required: String = str(config.get(KEY_STAGE_TWO, ""))
	if required.is_empty():
		return true
	var cleared: Variant = account.get(KEY_CLEARED, [])
	return cleared is Array and (cleared as Array).has(required)


## 這個帳號目前能升到的等級（階段一的上限，或階段二開了之後的 max）。
static func unlocked_max(account: Dictionary, config: Dictionary, id: String) -> int:
	if stage_two_open(account, config):
		return max_level(config, id)
	return stage_one_max(config, id)


## 帳號的等級（夾在 0～上限）。
static func level(account: Dictionary, config: Dictionary, id: String) -> int:
	var levels: Variant = account.get(KEY_LEVELS, {})
	var value: int = initial_level(config, id)
	if levels is Dictionary and (levels as Dictionary).has(id):
		value = int(levels[id])
	return clampi(value, 0, max_level(config, id))


## 升下一級的傳頌點數（已到目前能升的上限時 0）。
static func upgrade_cost(account: Dictionary, config: Dictionary, id: String) -> int:
	var current: int = level(account, config, id)
	if current >= unlocked_max(account, config, id):
		return 0
	return _cost_at(config, id, current)


## 從 current 升到 current + 1 的點數（不看階段）。
static func _cost_at(config: Dictionary, id: String, current: int) -> int:
	var entry: Dictionary = config.get(id, {})
	return Formulas.privilege_upgrade_cost(
		current - initial_level(config, id),
		int(entry.get("cost_base", 0)),
		float(entry.get("cost_step", 0.0))
	)


static func check_upgrade(account: Dictionary, config: Dictionary, id: String) -> String:
	if not config.has(id) or not DraftPrivileges.IDS.has(id):
		return DENY_UNKNOWN
	var current: int = level(account, config, id)
	if current >= max_level(config, id):
		return DENY_MAX
	if current >= unlocked_max(account, config, id):
		return DENY_STAGE
	if int(account.get(KEY_SAGA, 0)) < upgrade_cost(account, config, id):
		return DENY_POINTS
	return OK


## 升一級：扣傳頌點數、寫等級。回傳 OK 或 DENY_*（失敗時不改帳號檔）。
static func upgrade(account: Dictionary, config: Dictionary, id: String) -> String:
	var reason: String = check_upgrade(account, config, id)
	if reason != OK:
		return reason
	var cost: int = upgrade_cost(account, config, id)
	var levels: Variant = account.get(KEY_LEVELS, {})
	if not levels is Dictionary:
		levels = {}
	(levels as Dictionary)[id] = level(account, config, id) + 1
	account[KEY_LEVELS] = levels
	account[KEY_SAGA] = int(account.get(KEY_SAGA, 0)) - cost
	return OK


## 從初始升到上限總共要幾點（全部特權）。
static func total_cost(config: Dictionary) -> int:
	return stage_cost(config, 1) + stage_cost(config, 2)


## 一個階段升滿要幾點（全部特權）：stage 1 是初始 → stage_one_max，stage 2 是 stage_one_max → max。
static func stage_cost(config: Dictionary, stage: int) -> int:
	var total: int = 0
	for id: String in DraftPrivileges.IDS:
		var start: int = initial_level(config, id)
		var stop: int = stage_one_max(config, id)
		if stage == 2:
			start = maxi(start, stop)
			stop = max_level(config, id)
		for current: int in range(start, stop):
			total += _cost_at(config, id, current)
	return total


## 遠征開局：把帳號的等級套進這一局（本局次數同時重設）。
static func apply(privileges: DraftPrivileges, account: Dictionary, config: Dictionary) -> void:
	for id: String in DraftPrivileges.IDS:
		privileges.set_level(id, level(account, config, id))
