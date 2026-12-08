class_name Achievements
extends RefCounted
## 成就（S1.10-06、03-formulas.md 第 18.2 節）：帳號共用的里程碑。不依賴場景樹；帳號檔由呼叫端
## 傳入、存檔也由呼叫端負責。
##
## - 進度從帳號檔算（不另外存進度）：通關看 cleared_maps；其他看 records（只增不減的累積紀錄）。
##   卡片種類記「收集過」而不是目前持有（賣掉、鑲嵌不會讓進度倒退）；Job 等級記各角色最高的。
## - 達成後不自動發點數：到吟遊史官「領取」，每個成就一次（帳號檔 achievements[ID] = 1），
##   傳頌點數加進 saga_points。
## - 紀錄的寫入點：遠征結算（擊殺、首殺、Job 等級、拿到的卡片；Session.settle_expedition）、
##   精煉成功（Hub）、讀完熔角銘文殘碑（Arena，當下存檔）。舊存檔沒有紀錄：sync 從角色檔與卡片收藏補回 Job 等級與卡片種類。
## - 「剛達成」的通知：事件前後各取一次 reached_ids，差集就是新達成的（newly_reached）。

const KEY_RECORDS: String = "records"
const KEY_CLAIMED: String = "achievements"
const KEY_SAGA: String = "saga_points"
const KEY_CLEARED: String = "cleared_maps"

const RECORD_KILLS: String = "kills"
const RECORD_REFINES: String = "refines"
const RECORD_JOB_LEVEL: String = "job_level"
## 讀過的熔角銘文殘碑（SX-43；上限在 events.inscription.record_cap）。
const RECORD_INSCRIPTIONS: String = "horn_inscriptions"
## 合法的紀錄 key（另有 SLAIN_PREFIX、CARD_PREFIX 開頭的）；NPC 台詞的條件只能用這些。
const RECORD_KEYS: PackedStringArray = [
	RECORD_KILLS, RECORD_REFINES, RECORD_JOB_LEVEL, RECORD_INSCRIPTIONS
]
const SLAIN_PREFIX: String = "slain:"
const CARD_PREFIX: String = "card:"

const KIND_CLEAR_MAP: String = "clear_map"
const KIND_SLAY: String = "slay"
const KIND_JOB_LEVEL: String = "job_level"
const KIND_KILLS: String = "kills"
const KIND_REFINES: String = "refines"
const KIND_CARD_KINDS: String = "card_kinds"
const KINDS: PackedStringArray = [
	KIND_CLEAR_MAP, KIND_SLAY, KIND_JOB_LEVEL, KIND_KILLS, KIND_REFINES, KIND_CARD_KINDS
]

## 狀態：還沒達成、可以領取、已領取。
const STATE_LOCKED: int = 0
const STATE_CLAIMABLE: int = 1
const STATE_CLAIMED: int = 2

## data/progression/achievements.json 的清單（順序就是介面的順序）。
var entries: Array[Dictionary] = []
var _index_of: Dictionary[String, int] = {}


func _init(list: Array[Dictionary] = []) -> void:
	entries = list
	for i: int in entries.size():
		_index_of[str(entries[i].get("id", ""))] = i


static func from_game_data() -> Achievements:
	return Achievements.new(GameData.achievements)


func size() -> int:
	return entries.size()


func find(id: String) -> int:
	return int(_index_of.get(id, -1))


func id_of(index: int) -> String:
	return str(entries[index].get("id", ""))


func kind_of(index: int) -> String:
	return str(entries[index].get("kind", ""))


func target_of(index: int) -> String:
	return str(entries[index].get("target", ""))


func goal_of(index: int) -> int:
	return maxi(1, int(entries[index].get("goal", 1)))


func points_of(index: int) -> int:
	return maxi(0, int(entries[index].get("points", 0)))


# ---- 累積紀錄 ----


## 帳號檔的 records（沒有時建立空字典放回帳號檔）。
static func records(account: Dictionary) -> Dictionary:
	var value: Variant = account.get(KEY_RECORDS)
	if not value is Dictionary:
		value = {}
		account[KEY_RECORDS] = value
	return value


static func record_of(account: Dictionary, key: String) -> int:
	return int(records(account).get(key, 0))


static func add_record(account: Dictionary, key: String, amount: int) -> void:
	if amount > 0:
		records(account)[key] = record_of(account, key) + amount


static func max_record(account: Dictionary, key: String, value: int) -> void:
	if value > record_of(account, key):
		records(account)[key] = value


## 一局的結算：擊殺數、這一局擊敗的頭目與災主（RunState.slain）、角色結算後的 Job 等級、拿到的卡片 ID。
static func record_expedition(
	account: Dictionary, kills: int, slain: PackedStringArray, job_level: int, card_ids: Array
) -> void:
	add_record(account, RECORD_KILLS, kills)
	for monster_id: String in slain:
		add_record(account, SLAIN_PREFIX + monster_id, 1)
	max_record(account, RECORD_JOB_LEVEL, job_level)
	record_cards(account, card_ids)


## 收集過的卡片種類（只增不減）。
static func record_cards(account: Dictionary, card_ids: Array) -> void:
	for card_id: Variant in card_ids:
		var id: String = str(card_id)
		if not id.is_empty():
			max_record(account, CARD_PREFIX + id, 1)


## 讀完一塊熔角銘文殘碑：加一，最多 cap；回傳加完的塊數。
static func record_inscription(account: Dictionary, cap: int) -> int:
	max_record(account, RECORD_INSCRIPTIONS, mini(record_of(account, RECORD_INSCRIPTIONS) + 1, cap))
	return record_of(account, RECORD_INSCRIPTIONS)


## key 是不是合法的紀錄 key。
static func is_record_key(key: String) -> bool:
	return (
		RECORD_KEYS.has(key)
		or (key.begins_with(SLAIN_PREFIX) and key.length() > SLAIN_PREFIX.length())
		or (key.begins_with(CARD_PREFIX) and key.length() > CARD_PREFIX.length())
	)


## 精煉成功一次。
static func record_refine(account: Dictionary) -> void:
	add_record(account, RECORD_REFINES, 1)


## 舊存檔的補登（進入主城、打開史官時呼叫，可以重複呼叫）：各角色的最高 Job 等級、目前持有與鑲嵌中的卡片。
static func sync(account: Dictionary, characters: Array) -> void:
	for character: Variant in characters:
		if character is Dictionary:
			max_record(
				account, RECORD_JOB_LEVEL, int((character as Dictionary).get("job_level", 0))
			)
	var owned: Array = []
	var collection: Variant = account.get(CardSockets.KEY_COLLECTION, {})
	if collection is Dictionary:
		for card_id: Variant in collection:
			if int(collection[card_id]) > 0:
				owned.append(card_id)
	for entry: Variant in GearLoadout.storage(account):
		if entry is Dictionary:
			for socketed: String in CardSockets.slots(entry):
				owned.append(socketed)
	record_cards(account, owned)


# ---- 進度與領取 ----


## 目前的進度（0～goal）。
func progress(account: Dictionary, index: int) -> int:
	var value: int = 0
	var target: String = target_of(index)
	match kind_of(index):
		KIND_CLEAR_MAP:
			var cleared: Variant = account.get(KEY_CLEARED, [])
			value = 1 if cleared is Array and (cleared as Array).has(target) else 0
		KIND_SLAY:
			value = record_of(account, SLAIN_PREFIX + target)
		KIND_JOB_LEVEL:
			value = record_of(account, RECORD_JOB_LEVEL)
		KIND_KILLS:
			value = record_of(account, RECORD_KILLS)
		KIND_REFINES:
			value = record_of(account, RECORD_REFINES)
		KIND_CARD_KINDS:
			for key: Variant in records(account):
				if str(key).begins_with(CARD_PREFIX) and int(records(account)[key]) > 0:
					value += 1
	return clampi(value, 0, goal_of(index))


func is_claimed(account: Dictionary, index: int) -> bool:
	var claimed: Variant = account.get(KEY_CLAIMED, {})
	return claimed is Dictionary and int((claimed as Dictionary).get(id_of(index), 0)) > 0


func state_of(account: Dictionary, index: int) -> int:
	if is_claimed(account, index):
		return STATE_CLAIMED
	return STATE_CLAIMABLE if progress(account, index) >= goal_of(index) else STATE_LOCKED


## 已達成的成就 ID（含已領取），依清單順序。
func reached_ids(account: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for i: int in entries.size():
		if state_of(account, i) != STATE_LOCKED:
			result.append(id_of(i))
	return result


## 可以領取的成就 ID。
func claimable_ids(account: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for i: int in entries.size():
		if state_of(account, i) == STATE_CLAIMABLE:
			result.append(id_of(i))
	return result


## 領取：發傳頌點數並記為已領取，回傳得到的點數（不能領取時 0、不改帳號檔）。
func claim(account: Dictionary, id: String) -> int:
	var index: int = find(id)
	if index < 0 or state_of(account, index) != STATE_CLAIMABLE:
		return 0
	var claimed: Variant = account.get(KEY_CLAIMED, {})
	if not claimed is Dictionary:
		claimed = {}
	(claimed as Dictionary)[id] = 1
	account[KEY_CLAIMED] = claimed
	var points: int = points_of(index)
	account[KEY_SAGA] = int(account.get(KEY_SAGA, 0)) + points
	return points


## 全部領取，回傳得到的點數合計。
func claim_all(account: Dictionary) -> int:
	var total: int = 0
	for id: String in claimable_ids(account):
		total += claim(account, id)
	return total


## 所有成就的點數合計（介面顯示「已得 n／全部 m」）。
func total_points() -> int:
	var total: int = 0
	for i: int in entries.size():
		total += points_of(i)
	return total


## 事件前後的 reached_ids 的差集：剛達成的成就 ID（通知用）。
static func newly_reached(before: PackedStringArray, after: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	for id: String in after:
		if not before.has(id):
			result.append(id)
	return result


## 翻譯：成就名稱 ACH_<ID 大寫，去掉 ach_>_NAME；說明依種類 UI_ACH_KIND_<種類>（%s 目標名或 %d 數量）。
static func name_key(id: String) -> String:
	return "ACH_%s_NAME" % id.trim_prefix("ach_").to_upper()


static func kind_key(kind: String) -> String:
	return "UI_ACH_KIND_%s" % kind.to_upper()
