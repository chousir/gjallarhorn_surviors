class_name CalamityPhase
extends RefCounted
## 災主戰（SX-19；03-formulas.md 第 19 節）。參數在平衡區段 director.calamity；max_alive 是 0
## （或沒有這個區段）時整段規則關閉，災主登場後照平時生成。
##
## - 災主登場時，場上只留離玩家最近的 max_alive 隻（還活著的頭目算在內、優先保留），其餘直接消失，
##   不算擊殺、不給經驗與掉落。
## - 之後同時最多 max_alive 隻；災主自己和它的召喚物不算。新生成的有 elite_share 的機率是菁英
##   （戰利品開啟時；取代菁英計時；成群的怪這段期間一次只生一隻）。圍攻潮、菁英小隊、定點防守停止。
## - 這段期間菁英死亡不掉寶箱，改掉一筆碎銀（Battle._drop_loot）。
## 不持有 Battle，也不依賴場景樹。

## 是否已進入災主戰。
var active: bool = false
var max_alive: int = 0
var elite_share: float = 0.0
## 登場時消失的怪物數。
var culled: int = 0

var _calamity: BossController


## config：平衡區段 director.calamity（max_alive、elite_share）。
func _init(config: Dictionary) -> void:
	max_alive = int(config.get("max_alive", 0))
	elite_share = clampf(float(config.get("elite_share", 0.0)), 0.0, 1.0)


func enabled() -> bool:
	return max_alive > 0


## 災主登場：清場只留最近的 max_alive 隻（頭目優先），之後由 room() 控制生成。
func begin(enemies: EnemyManager, player_position: Vector2, calamity: BossController) -> void:
	active = true
	_calamity = calamity
	var bosses: Array[Vector2] = []
	var others: Array[Vector2] = []
	var calamity_index: int = calamity.index_in(enemies)
	for index: int in enemies.count:
		if index == calamity_index or not enemies.is_alive(index):
			continue
		# x = 到玩家的距離平方，y = 索引（同距離時依索引排序，結果可重現）。
		var entry: Vector2 = Vector2(
			enemies.positions[index].distance_squared_to(player_position), index
		)
		if enemies.type_rank[enemies.types[index]] >= EnemyManager.RANK_MINIBOSS:
			bosses.append(entry)
		else:
			others.append(entry)
	bosses.sort()
	others.sort()
	bosses.append_array(others)
	for k: int in range(max_alive, bosses.size()):
		enemies.despawn(int(bosses[k].y))
		culled += 1


## 還能再生幾隻（災主和它的召喚物不算在上限內）。
func room(enemies: EnemyManager) -> int:
	var counted: int = 0
	for index: int in enemies.count:
		if (
			enemies.is_alive(index)
			and enemies.type_rank[enemies.types[index]] < EnemyManager.RANK_BOSS
		):
			counted += 1
	if _calamity != null:
		counted -= _calamity.alive_summons(enemies)
	return max_alive - counted
