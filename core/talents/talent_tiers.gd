class_name TalentTiers
extends RefCounted
## 1 轉與 2 轉兩棵天賦樹的差別（M-44；classes.md 第 1.2 節）：配點存在角色檔的哪個欄位、點數池多大。
## 2 轉的樹有 base_tree（1 轉的樹）；加點規則兩棵相同（TalentTree）。不依賴場景樹。


## base 的職業的 2 轉天賦樹；promotion：那個職業的 2 轉資料（GameData.get_promotion）。
static func second_tree(data: Dictionary, promotion: Dictionary, base: TalentTree) -> TalentTree:
	var tree: TalentTree = TalentTree.from_data(data, str(promotion.get("id", "")))
	tree.base_tree = base
	return tree


static func storage_key(tree: TalentTree) -> String:
	return TalentTree.KEY_TALENTS if tree.base_tree == null else TalentTree.KEY_TALENTS_T2


## 這棵樹在角色檔已確定的配點。
static func stored(tree: TalentTree, character: Dictionary) -> Dictionary:
	return TalentTree.read_allocation(character, storage_key(tree))


## 這個角色在這棵樹的點數池：1 轉 = Job 等級（上限 max_points）；2 轉在 locked 時是 0。
static func points(tree: TalentTree, character: Dictionary) -> int:
	if locked(tree, character):
		return 0
	return tree.available_points(int(character.get(TalentTree.KEY_JOB_LEVEL, 0)))


## 2 轉的樹還不能投點：角色沒轉職，或 1 轉沒投滿。
static func locked(tree: TalentTree, character: Dictionary) -> bool:
	if tree.base_tree == null:
		return false
	return JobTier.of(character) < JobTier.SECOND or not is_full(tree.base_tree, character)


## 角色已確定的配點投滿 max_points 了沒有。
static func is_full(tree: TalentTree, character: Dictionary) -> bool:
	return tree.total(stored(tree, character)) >= tree.max_points
