class_name DamageReport
extends RefCounted
## 傷害統計面板的資料（S1.4-02）：本局各技能的總傷害、DPS、佔比，依總傷害由高到低排列。
## DPS = 總傷害 ÷ 本局已進行的時間【提案：以整局時間計，不是以學會技能後的時間計】。
## 資料來源是 RunState.damage_by_source（每一下傷害都帶技能 ID，含持續傷害）。不依賴場景樹。

const KEY_ID: String = "id"
const KEY_TOTAL: String = "total"
const KEY_DPS: String = "dps"
const KEY_SHARE: String = "share"


## 回傳 [{id, total, dps, share}, …]，依 total 由高到低。elapsed 為 0 時 DPS 為 0。
static func rows(damage_by_source: Dictionary, elapsed: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var sum: float = 0.0
	for source: Variant in damage_by_source:
		sum += float(damage_by_source[source])
	for source: Variant in damage_by_source:
		var amount: float = float(damage_by_source[source])
		(
			result
			. append(
				{
					KEY_ID: str(source),
					KEY_TOTAL: amount,
					KEY_DPS: amount / elapsed if elapsed > 0.0 else 0.0,
					KEY_SHARE: amount / sum if sum > 0.0 else 0.0,
				}
			)
		)
	result.sort_custom(_by_total_desc)
	return result


## 全部技能合計。
static func total(damage_by_source: Dictionary) -> float:
	var sum: float = 0.0
	for source: Variant in damage_by_source:
		sum += float(damage_by_source[source])
	return sum


static func _by_total_desc(a: Dictionary, b: Dictionary) -> bool:
	if float(a[KEY_TOTAL]) == float(b[KEY_TOTAL]):
		return str(a[KEY_ID]) < str(b[KEY_ID])
	return float(a[KEY_TOTAL]) > float(b[KEY_TOTAL])


## 傷害來源的名稱鍵：場地互動物件，或技能。
static func name_key(source_id: String) -> String:
	if MapInteractables.is_prop_id(source_id):
		return MapInteractables.name_key(source_id)
	return "SKILL_%s_NAME" % source_id.to_upper()
