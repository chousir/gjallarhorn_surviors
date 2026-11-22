class_name PrivilegeShop
extends RefCounted
## 抽選特權的局外升級（WP6.1；S1.6-08、S1.10-06、03-formulas.md 第 18 節）：在吟遊史官用傳頌點數升級。
## 等級 = 每局次數；存在帳號檔 privilege_levels（特權 ID → 等級，沒有列出的用 balance.json 的 initial）。
## 不依賴場景樹；config 是 balance.json 的 privileges 區段（每種 {max, initial, cost_base, cost_step}）。

const KEY_LEVELS: String = "privilege_levels"
const KEY_SAGA: String = "saga_points"

## 升級的檢查結果；不是 OK 時，翻譯表的說明是 UI_SKALD_DENY_<大寫>。
const OK: String = ""
const DENY_UNKNOWN: String = "unknown"
const DENY_MAX: String = "max"
const DENY_POINTS: String = "points"


static func initial_level(config: Dictionary, id: String) -> int:
	return int((config.get(id, {}) as Dictionary).get("initial", 0))


static func max_level(config: Dictionary, id: String) -> int:
	return int((config.get(id, {}) as Dictionary).get("max", 0))


## 帳號的等級（夾在 0～上限）。
static func level(account: Dictionary, config: Dictionary, id: String) -> int:
	var levels: Variant = account.get(KEY_LEVELS, {})
	var value: int = initial_level(config, id)
	if levels is Dictionary and (levels as Dictionary).has(id):
		value = int(levels[id])
	return clampi(value, 0, max_level(config, id))


## 升下一級的傳頌點數（已到上限時 0）。
static func upgrade_cost(account: Dictionary, config: Dictionary, id: String) -> int:
	var current: int = level(account, config, id)
	if current >= max_level(config, id):
		return 0
	var entry: Dictionary = config.get(id, {})
	return Formulas.privilege_upgrade_cost(
		current - initial_level(config, id),
		int(entry.get("cost_base", 0)),
		float(entry.get("cost_step", 0.0))
	)


static func check_upgrade(account: Dictionary, config: Dictionary, id: String) -> String:
	if not config.has(id) or not DraftPrivileges.IDS.has(id):
		return DENY_UNKNOWN
	if level(account, config, id) >= max_level(config, id):
		return DENY_MAX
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
	var total: int = 0
	for id: String in DraftPrivileges.IDS:
		var entry: Dictionary = config.get(id, {})
		for bought: int in maxi(0, max_level(config, id) - initial_level(config, id)):
			total += Formulas.privilege_upgrade_cost(
				bought, int(entry.get("cost_base", 0)), float(entry.get("cost_step", 0.0))
			)
	return total


## 遠征開局：把帳號的等級套進這一局（本局次數同時重設）。
static func apply(privileges: DraftPrivileges, account: Dictionary, config: Dictionary) -> void:
	for id: String in DraftPrivileges.IDS:
		privileges.set_level(id, level(account, config, id))
