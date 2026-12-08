class_name HubLines
extends RefCounted
## 主城 NPC 的進度台詞（SX-43）：data/world/hub.json 的 npcs[].lines，每句 {when, text}，text 是翻譯鍵。
## when 的條件（同一句寫了幾個就要全部符合；沒寫 when 的永遠符合，給序章用）：
## - cleared：帳號通關過這張地圖（cleared_maps）。
## - record_min：{key, count}，帳號紀錄（Achievements.records）的 key ≥ count。
## 取最後一個符合的，所以資料照劇情進度排。不依賴場景樹。

const KEY_ID: String = "id"
const KEY_LINES: String = "lines"
const KEY_WHEN: String = "when"
const KEY_TEXT: String = "text"
const WHEN_CLEARED: String = "cleared"
const WHEN_RECORD_MIN: String = "record_min"
const KEY_RECORD: String = "key"
const KEY_COUNT: String = "count"
const CONDITIONS: PackedStringArray = [WHEN_CLEARED, WHEN_RECORD_MIN]


## 最後一個符合的台詞的翻譯鍵；都不符合（或沒有台詞）時空字串。
static func pick(lines: Array, account: Dictionary) -> String:
	var chosen: String = ""
	for line: Variant in lines:
		if not line is Dictionary:
			continue
		var when: Variant = (line as Dictionary).get(KEY_WHEN, {})
		if when is Dictionary and matches(when, account):
			chosen = str((line as Dictionary).get(KEY_TEXT, ""))
	return chosen


## 條件是否全部符合；不認得的條件算不符合。
static func matches(when: Dictionary, account: Dictionary) -> bool:
	for condition: Variant in when:
		match str(condition):
			WHEN_CLEARED:
				var cleared: Variant = account.get(Achievements.KEY_CLEARED, [])
				if not (cleared is Array and (cleared as Array).has(str(when[condition]))):
					return false
			WHEN_RECORD_MIN:
				var need: Variant = when[condition]
				if not need is Dictionary:
					return false
				var key: String = str((need as Dictionary).get(KEY_RECORD, ""))
				if (
					Achievements.record_of(account, key)
					< int((need as Dictionary).get(KEY_COUNT, 1))
				):
					return false
			_:
				return false
	return true


## hub 資料裡這位 NPC 的台詞清單（沒有時空陣列）。
static func lines_of(hub: Dictionary, npc_id: String) -> Array:
	for npc: Variant in hub.get("npcs", []):
		if npc is Dictionary and str((npc as Dictionary).get(KEY_ID, "")) == npc_id:
			var lines: Variant = (npc as Dictionary).get(KEY_LINES, [])
			return lines if lines is Array else []
	return []


## 這位 NPC 現在該說的台詞的翻譯鍵。
static func line_for(hub: Dictionary, npc_id: String, account: Dictionary) -> String:
	return pick(lines_of(hub, npc_id), account)
