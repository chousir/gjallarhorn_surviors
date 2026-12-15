class_name JobTier
extends RefCounted
## 職業階段（M-21；classes.md 第 1.2 節）：1 = 1 轉、2 = 2 轉。職業檔與角色檔都用 job_tier 記，沒寫是 1 轉。
## 2 轉職業的資料（GameData.get_promotion）有 available：false 時不能轉職，它的天賦樹只供預覽。

const KEY: String = "job_tier"
const KEY_AVAILABLE: String = "available"
const KEY_ACTIVE_SLOTS: String = "active_slots"
const FIRST: int = 1
const SECOND: int = 2
## 職業資料沒寫 active_slots 時的主動技能欄格數（測試用的職業）。
const DEFAULT_ACTIVE_SLOTS: int = 4


## 職業檔或角色檔的階段。
static func of(data: Dictionary) -> int:
	return maxi(FIRST, int(data.get(KEY, FIRST)))


## 主動技能欄的格數（普攻另計）：2 轉的角色用 promotion（2 轉職業），其他用 class_data。
static func active_slots(
	class_data: Dictionary, promotion: Dictionary = {}, tier: int = FIRST
) -> int:
	var source: Dictionary = class_data
	if tier >= SECOND and not promotion.is_empty():
		source = promotion
	return int(source.get(KEY_ACTIVE_SLOTS, DEFAULT_ACTIVE_SLOTS))
