class_name CalamityPhase
extends RefCounted
## 災主戰（SX-19；03-formulas.md 第 19 節）。參數在平衡區段 director.calamity；max_alive 是 0
## （或沒有這個區段）時整段規則關閉，災主登場後照平時生成。
##
## - 災主登場時不清場，場上原本的怪全部留著。
## - 同時最多 max_alive 隻（超過時不生，少於上限才補）；災主自己和它的召喚物不算。
##   新生成的有 elite_share 的機率是菁英（戰利品開啟時；取代菁英計時；成群的怪這段期間一次只生一隻）。圍攻潮、菁英小隊、號角低鳴停止，未點燃的火盆熄滅。
## - 這段期間菁英死亡不掉寶箱，改掉一筆碎銀（BattleLoot.drop）。
## 不持有 Battle，也不依賴場景樹。

## 是否已進入災主戰。
var active: bool = false
var max_alive: int = 0
var elite_share: float = 0.0

var _calamity: BossController


## config：平衡區段 director.calamity（max_alive、elite_share）。
func _init(config: Dictionary) -> void:
	max_alive = int(config.get("max_alive", 0))
	elite_share = clampf(float(config.get("elite_share", 0.0)), 0.0, 1.0)


func enabled() -> bool:
	return max_alive > 0


## 災主登場：場上原本的怪全部留著，之後由 room() 控制生成（超過上限時不生，直到少於上限）。
func begin(calamity: BossController) -> void:
	active = true
	_calamity = calamity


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
