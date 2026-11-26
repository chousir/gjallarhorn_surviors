class_name TalentConditions
extends RefCounted
## 天賦節點加 1 點的各項條件（天賦頁逐項列出 ✓／✗；TalentTree.can_raise 只回第一個沒過的）。
## 不依賴場景樹。每項是 {kind, ok, ...}，依序：
## - COND_POINTS：剩餘點數 remaining（> 0 才過）。
## - COND_ROW：列門檻，need（門檻）、have（這條分支在前面的列已投入）。
## - COND_PREREQ：有前置時才列，node（前置 ID）、level、max（前置要點滿）。
## - COND_MAXED：level、max（未滿級才過）。
## 全部都過 ⇔ can_raise 是 OK（節點不在這棵樹裡時回傳空陣列）。

const KEY_KIND: String = "kind"
const KEY_OK: String = "ok"
const COND_POINTS: String = "points"
const COND_ROW: String = "row"
const COND_PREREQ: String = "prereq"
const COND_MAXED: String = "maxed"


static func of(
	tree: TalentTree, allocation: Dictionary, node_id: String, job_level: int
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not tree.nodes.has(node_id):
		return result
	var node: Dictionary = tree.nodes[node_id]
	var remaining: int = tree.available_points(job_level) - tree.total(allocation)
	result.append({KEY_KIND: COND_POINTS, KEY_OK: remaining > 0, "remaining": remaining})
	var branch: String = str(node.get("branch", ""))
	var row: int = int(node.get("row", 1))
	var need: int = tree.row_threshold(row)
	var have: int = points_before(tree, allocation, branch, row)
	result.append({KEY_KIND: COND_ROW, KEY_OK: have >= need, "need": need, "have": have})
	var requires: String = str(node.get("requires", ""))
	if not requires.is_empty():
		(
			result
			. append(
				{
					KEY_KIND: COND_PREREQ,
					KEY_OK: tree.is_maxed(allocation, requires),
					"node": requires,
					"level": tree.level_of(allocation, requires),
					"max": tree.max_of(requires),
				}
			)
		)
	(
		result
		. append(
			{
				KEY_KIND: COND_MAXED,
				KEY_OK: not tree.is_maxed(allocation, node_id),
				"level": tree.level_of(allocation, node_id),
				"max": tree.max_of(node_id),
			}
		)
	)
	return result


## 這條分支在第 row 列之前投入的點數。
static func points_before(
	tree: TalentTree, allocation: Dictionary, branch: String, row: int
) -> int:
	var sum: int = 0
	for node_id: String in tree.branch_nodes(branch):
		if int(tree.nodes[node_id].get("row", 0)) < row:
			sum += tree.level_of(allocation, node_id)
	return sum
