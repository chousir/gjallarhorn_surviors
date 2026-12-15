class_name TalentTree
extends RefCounted
## 一個職業的天賦樹與加點規則（S1.3-01～08、SX-04；docs/design/07-talents.md 第 1 節）。不依賴場景樹。
##
## 「配點」是一個字典：節點 ID → 等級（角色檔的 talents，0 級不記）。規則：
## - 可用點數 = min(Job 等級, max_points)（每升 1 級 Job 得 1 點，上限 50）。
## - 第 n 列：這條分支在第 1～(n − 1) 列已投入 ≥ points_per_row × (n − 1) 點才能有點數
##   （和加點的順序無關，所以「拿回暫存的點」也用同一條檢查）。
## - 前置（requires）：前置節點要點滿（R1）。
## - 節點等級 ≤ 上限；只能點自己職業的節點。
## 加點與拿回都先做在暫存的配點上（UI 持有 saved 與 pending 兩份），確定後寫回角色檔（commit）；
## 確定後不能單點退回，只能全部重置（R3，一次收 reset_silver 碎銀，不論投入幾點）。
##
## 2 轉的樹（M-44）規則相同，配點的欄位與點數池不同，見 TalentTiers。1 轉重置時 2 轉一起清空（2 轉的前提沒了）。

const OK: String = ""
const DENY_UNKNOWN: String = "UI_TALENT_DENY_UNKNOWN"
const DENY_CLASS: String = "UI_TALENT_DENY_CLASS"
const DENY_MAXED: String = "UI_TALENT_DENY_MAXED"
const DENY_NO_POINTS: String = "UI_TALENT_DENY_NO_POINTS"
const DENY_ROW: String = "UI_TALENT_DENY_ROW"
const DENY_PREREQ: String = "UI_TALENT_DENY_PREREQ"
## 拿回：這一點已經確定（不是暫存的）、或拿回後其他的點會不合法。
const DENY_SAVED: String = "UI_TALENT_DENY_SAVED"
const DENY_BREAKS: String = "UI_TALENT_DENY_BREAKS"
## 重置：沒有點數、碎銀不夠。
const DENY_EMPTY: String = "UI_TALENT_DENY_EMPTY"
const DENY_SILVER: String = "UI_TALENT_DENY_SILVER"

const FRAME_NORMAL: String = "normal"
const FRAME_SKILL: String = "skill"
const FRAME_CORE: String = "core"
const KEY_TALENTS: String = "talents"
const KEY_TALENTS_T2: String = "talents_t2"
const KEY_JOB_LEVEL: String = "job_level"
const KEY_SILVER: String = "silver"

var class_id: String = ""
## 2 轉的樹才有：前一階段的樹（判斷 1 轉投滿沒有）。
var base_tree: TalentTree = null
## 這個職業的節點：ID → 節點資料（data/talents/ 的 nodes 一筆）。順序同檔案。
var nodes: Dictionary[String, Dictionary] = {}
## 這個職業的分支 ID（順序 = 介面由左到右）。
var branches: PackedStringArray = []
var max_points: int = 0
var points_per_row: int = 0
var rows: int = 0
var columns: int = 0
var reset_silver: int = 0
## 殘血的門檻（HP ÷ 最大 HP 低於這個比例；TalentLoadout 的條件 low_hp）。
var low_hp_threshold: float = 0.0

## 所有職業的節點 ID → 職業（判斷「別的職業的節點」用）。
var _all_classes: Dictionary[String, String] = {}


## 各職業目前的天賦配置版本（data/talents/rules.json 的 layouts：職業 ID → 版本）。刪改節點、
## 改分支點數時調高該職業的版本，舊角色讀檔時天賦會重置並退回點數（SaveRepository）。
static func layouts_of(data: Dictionary) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	var rules: Variant = data.get("rules")
	if rules is Dictionary and (rules as Dictionary).get("layouts") is Dictionary:
		var layouts: Dictionary = (rules as Dictionary)["layouts"]
		for class_id: Variant in layouts:
			result[str(class_id)] = int(layouts[class_id])
	return result


## data：data/talents/ 的全部內容。
static func from_data(data: Dictionary, for_class: String) -> TalentTree:
	var tree: TalentTree = TalentTree.new()
	tree.class_id = for_class
	var rules: Dictionary = data.get("rules", {}) if data.get("rules") is Dictionary else {}
	tree.max_points = int(rules.get("max_points", 0))
	tree.points_per_row = int(rules.get("points_per_row", 0))
	tree.rows = int(rules.get("rows", 0))
	tree.columns = int(rules.get("columns", 0))
	tree.reset_silver = int(rules.get("reset_silver", 0))
	tree.low_hp_threshold = float(rules.get("low_hp_threshold", 0.0))
	for entry: Variant in data.get("branches", []):
		if entry is Dictionary and str((entry as Dictionary).get("class", "")) == for_class:
			tree.branches.append(str((entry as Dictionary).get("id", "")))
	for entry: Variant in data.get("nodes", []):
		if not entry is Dictionary:
			continue
		var node: Dictionary = entry
		var node_id: String = str(node.get("id", ""))
		tree._all_classes[node_id] = str(node.get("class", ""))
		if str(node.get("class", "")) == for_class:
			tree.nodes[node_id] = node
	return tree


static func from_game_data(for_class: String) -> TalentTree:
	return from_data(GameData.talents, for_class)


## 角色檔的 1 轉配點（節點 ID → 等級；去掉 0 級與不是數字的）。
static func talents_of(character: Dictionary) -> Dictionary:
	return read_allocation(character, KEY_TALENTS)


## 角色檔 key_name 欄位的配點（1 轉 talents、2 轉 talents_t2）。
static func read_allocation(character: Dictionary, key_name: String) -> Dictionary:
	var saved: Variant = character.get(key_name, {})
	var result: Dictionary = {}
	if saved is Dictionary:
		for key: Variant in saved:
			var value: Variant = (saved as Dictionary)[key]
			if (value is int or value is float) and int(value) > 0:
				result[str(key)] = int(value)
	return result


## 可用的天賦點數（每升 1 級 Job 得 1 點，上限 max_points）。
func available_points(job_level: int) -> int:
	return clampi(job_level, 0, max_points)


func level_of(allocation: Dictionary, node_id: String) -> int:
	return int(allocation.get(node_id, 0))


func max_of(node_id: String) -> int:
	return int(nodes.get(node_id, {}).get("max", 0))


func is_maxed(allocation: Dictionary, node_id: String) -> bool:
	return level_of(allocation, node_id) >= max_of(node_id)


## 已投入的總點數。
func total(allocation: Dictionary) -> int:
	var sum: int = 0
	for node_id: Variant in allocation:
		if nodes.has(str(node_id)):
			sum += int(allocation[node_id])
	return sum


## 這條分支已投入的點數。
func branch_points(allocation: Dictionary, branch: String) -> int:
	return _points_in(allocation, branch, rows + 1)


## 第 row 列的開列門檻（這條分支在前面的列要投入的點數）。
func row_threshold(row: int) -> int:
	return points_per_row * (row - 1)


## 這條分支的第 row 列是否已開啟（前面的列已投入 ≥ 門檻）。
func row_open(allocation: Dictionary, branch: String, row: int) -> bool:
	return _points_in(allocation, branch, row) >= row_threshold(row)


## 加 1 點的檢查：回傳 OK 或 DENY_*。job_level 決定可用點數。
func can_raise(allocation: Dictionary, node_id: String, job_level: int) -> String:
	if not nodes.has(node_id):
		return DENY_CLASS if _all_classes.has(node_id) else DENY_UNKNOWN
	if is_maxed(allocation, node_id):
		return DENY_MAXED
	if total(allocation) >= available_points(job_level):
		return DENY_NO_POINTS
	var node: Dictionary = nodes[node_id]
	if not row_open(allocation, str(node.get("branch", "")), int(node.get("row", 1))):
		return DENY_ROW
	var requires: String = str(node.get("requires", ""))
	if not requires.is_empty() and not is_maxed(allocation, requires):
		return DENY_PREREQ
	return OK


## 加 1 點（直接改 allocation）；回傳 OK 或拒絕的原因（被拒絕時不改）。
func raise(allocation: Dictionary, node_id: String, job_level: int) -> String:
	var reason: String = can_raise(allocation, node_id, job_level)
	if reason == OK:
		allocation[node_id] = level_of(allocation, node_id) + 1
	return reason


## 拿回 1 點暫存的點：只能拿回比 saved（已確定的配點）多的部分，而且拿回後整份配點仍要合法（R2）。
func can_lower(allocation: Dictionary, saved: Dictionary, node_id: String) -> String:
	if not nodes.has(node_id):
		return DENY_CLASS if _all_classes.has(node_id) else DENY_UNKNOWN
	if level_of(allocation, node_id) <= level_of(saved, node_id):
		return DENY_SAVED
	var after: Dictionary = allocation.duplicate()
	_set_level(after, node_id, level_of(allocation, node_id) - 1)
	if validate(after, max_points) != OK:
		return DENY_BREAKS
	return OK


func lower(allocation: Dictionary, saved: Dictionary, node_id: String) -> String:
	var reason: String = can_lower(allocation, saved, node_id)
	if reason == OK:
		_set_level(allocation, node_id, level_of(allocation, node_id) - 1)
	return reason


## 整份配點是否合法（讀檔時、確定前）：每個節點都存在、屬於這個職業、不超過上限、前置已滿、
## 列已開啟，總數不超過可用點數。回傳 OK 或第一個找到的 DENY_*。
func validate(allocation: Dictionary, job_level: int) -> String:
	for key: Variant in allocation:
		var node_id: String = str(key)
		var level: int = int(allocation[key])
		if level <= 0:
			continue
		if not nodes.has(node_id):
			return DENY_CLASS if _all_classes.has(node_id) else DENY_UNKNOWN
		if level > max_of(node_id):
			return DENY_MAXED
		var node: Dictionary = nodes[node_id]
		var requires: String = str(node.get("requires", ""))
		if not requires.is_empty() and not is_maxed(allocation, requires):
			return DENY_PREREQ
		if not row_open(allocation, str(node.get("branch", "")), int(node.get("row", 1))):
			return DENY_ROW
	if total(allocation) > available_points(job_level):
		return DENY_NO_POINTS
	return OK


## 讀檔時的整理（07-talents.md 第 1 節）：角色檔的配點不合法（存檔被改過、Job 等級變少、資料改了）時
## 整個天賦重置、點數全部退回（不扣碎銀），回傳是否有重置。
func sanitize(character: Dictionary) -> bool:
	var allocation: Dictionary = TalentTiers.stored(self, character)
	var reason: String = validate(allocation, TalentTiers.points(self, character))
	if reason == OK:
		character[TalentTiers.storage_key(self)] = allocation
		return false
	push_warning("[TalentTree] 角色 %s 的天賦不合法（%s），全部重置" % [character.get("id", ""), reason])
	_clear(character)
	return true


## 確定：把暫存的配點寫回角色檔（直接改 character；存檔由呼叫端負責）。不合法時不改、回傳原因。
func commit(character: Dictionary, allocation: Dictionary) -> String:
	var reason: String = validate(allocation, TalentTiers.points(self, character))
	if reason == OK:
		character[TalentTiers.storage_key(self)] = _cleaned(allocation)
	return reason


## 全部重置的費用（R3）：固定 reset_silver 碎銀（allocation 保留給呼叫端的一致寫法；沒有點數時由
## can_reset 擋下）。
func reset_cost(_allocation: Dictionary) -> int:
	return maxi(0, reset_silver)


func can_reset(character: Dictionary, account: Dictionary) -> String:
	var allocation: Dictionary = TalentTiers.stored(self, character)
	if total(allocation) <= 0:
		return DENY_EMPTY
	if int(account.get(KEY_SILVER, 0)) < reset_cost(allocation):
		return DENY_SILVER
	return OK


## 全部重置：扣帳號的碎銀、清空角色的天賦（直接改兩份檔案；存檔由呼叫端負責）。
func reset(character: Dictionary, account: Dictionary) -> String:
	var reason: String = can_reset(character, account)
	if reason == OK:
		account[KEY_SILVER] = (
			int(account.get(KEY_SILVER, 0)) - reset_cost(TalentTiers.stored(self, character))
		)
		_clear(character)
	return reason


## 清空這棵樹的配點；1 轉清空時 2 轉一起清空。
func _clear(character: Dictionary) -> void:
	character[TalentTiers.storage_key(self)] = {}
	if base_tree == null and character.has(KEY_TALENTS_T2):
		character[KEY_TALENTS_T2] = {}


## 某一列、某一欄的節點 ID（沒有時空字串；介面排版用）。
func node_at(branch: String, row: int, column: int) -> String:
	for node_id: String in nodes:
		var node: Dictionary = nodes[node_id]
		if (
			str(node.get("branch", "")) == branch
			and int(node.get("row", 0)) == row
			and int(node.get("col", 0)) == column
		):
			return node_id
	return ""


## 這條分支的節點 ID（依資料順序）。
func branch_nodes(branch: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for node_id: String in nodes:
		if str(nodes[node_id].get("branch", "")) == branch:
			result.append(node_id)
	return result


## 這條分支在第 1～(before_row − 1) 列的點數。
func _points_in(allocation: Dictionary, branch: String, before_row: int) -> int:
	var sum: int = 0
	for key: Variant in allocation:
		var node: Dictionary = nodes.get(str(key), {})
		if str(node.get("branch", "")) == branch and int(node.get("row", 0)) < before_row:
			sum += int(allocation[key])
	return sum


static func _set_level(allocation: Dictionary, node_id: String, level: int) -> void:
	if level <= 0:
		allocation.erase(node_id)
	else:
		allocation[node_id] = level


static func _cleaned(allocation: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in allocation:
		if int(allocation[key]) > 0:
			result[str(key)] = int(allocation[key])
	return result
