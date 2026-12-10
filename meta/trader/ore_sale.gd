class_name OreSale
extends RefCounted
## 行商賣礦石的規則（M-25、M-29）：賣不賣、每天限購幾個、當天買過幾個。
## 礦石的資料是 data/economy/refine.json 的 ores 的一筆（Trader.ore 回傳的字典）。
## 每天（本機日期，YYYY-MM-DD）買過的記在帳號檔 daily_purchase_date、daily_purchases；到了隔天重新計算。

## 每日限購的紀錄：哪一天、那天買了幾個（礦石 ID → 個數）。
const KEY_DAILY_DATE: String = "daily_purchase_date"
const KEY_DAILY_PURCHASES: String = "daily_purchases"


## 行商賣不賣（for_sale 沒寫 = 賣）。
static func is_for_sale(entry: Dictionary) -> bool:
	return not entry.is_empty() and bool(entry.get("for_sale", true))


## 每天限購幾個；0 = 不限。
static func daily_limit(entry: Dictionary) -> int:
	return maxi(0, int(entry.get("daily_limit", 0)))


## 今天（本機日期，YYYY-MM-DD）。
static func today() -> String:
	return Time.get_date_string_from_system()


## day 這天已經買了幾個（帳號檔記的不是這天時是 0）。
static func bought_on(account: Dictionary, ore_id: String, day: String) -> int:
	if str(account.get(KEY_DAILY_DATE, "")) != day:
		return 0
	var bought: Variant = account.get(KEY_DAILY_PURCHASES)
	return maxi(0, int((bought as Dictionary).get(ore_id, 0))) if bought is Dictionary else 0


## day 這天還能買幾個；不限購時是 -1。
static func remaining_on(account: Dictionary, entry: Dictionary, day: String) -> int:
	var limit: int = daily_limit(entry)
	if limit <= 0:
		return -1
	return maxi(0, limit - bought_on(account, str(entry.get("id", "")), day))


## 記下 day 這天買了 count 個（不限購的不記；帳號檔記的是別天時先清掉）。
static func record(account: Dictionary, entry: Dictionary, count: int, day: String) -> void:
	if daily_limit(entry) <= 0:
		return
	var ore_id: String = str(entry.get("id", ""))
	var before: int = bought_on(account, ore_id, day)
	if (
		str(account.get(KEY_DAILY_DATE, "")) != day
		or not account.get(KEY_DAILY_PURCHASES) is Dictionary
	):
		account[KEY_DAILY_DATE] = day
		account[KEY_DAILY_PURCHASES] = {}
	(account[KEY_DAILY_PURCHASES] as Dictionary)[ore_id] = before + count
