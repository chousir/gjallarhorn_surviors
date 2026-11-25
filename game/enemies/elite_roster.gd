class_name EliteRoster
extends RefCounted
## 菁英 = 強化版一般怪（02-naming.md；D-13）。
## 不替每隻怪多記一個旗標，而是把怪物清單擴充成「原本的種類 + 每種一般怪的菁英版」：
## 菁英版是另一個種類（ID = 原 ID + ELITE_SUFFIX、rank = elite），體型、HP、傷害、經驗乘上倍率，其餘照抄。
## 好處：EnemyManager 的每幀迴圈完全不用改，索敵的階級優先、回收的「菁英以上不回收」、
## EnemyView「每種怪一個 MultiMesh」都直接適用。
## 原本的種類排在前面、索引不變；菁英版接在後面，spawn_weight 是 0（一般的生成不會抽到，
## 由 EnemySpawner 的菁英計時生成）。

const ELITE_SUFFIX: String = "_elite"
## 菁英版資料多出來的欄位：是哪一種一般怪的菁英版。
const KEY_BASE: String = "elite_of"
const RANK_NORMAL: String = "normal"
const RANK_ELITE: String = "elite"


## monsters：data/monsters/ 的清單；config：平衡區段 elites（scale、hp_multiplier、
## damage_multiplier、xp_multiplier）。config 是空的（或 scale 不是正數）時原樣回傳。
static func extend(monsters: Array[Dictionary], config: Dictionary) -> Array[Dictionary]:
	var scale: float = float(config.get("scale", 0.0))
	if scale <= 0.0:
		return monsters
	var hp_multiplier: float = float(config.get("hp_multiplier", 1.0))
	var damage_multiplier: float = float(config.get("damage_multiplier", 1.0))
	var xp_multiplier: float = float(config.get("xp_multiplier", 1.0))
	var roster: Array[Dictionary] = monsters.duplicate()
	for monster: Dictionary in monsters:
		if is_elite(monster) or str(monster.get("rank", RANK_NORMAL)) != RANK_NORMAL:
			continue
		var elite: Dictionary = monster.duplicate(true)
		elite["id"] = str(monster.get("id", "")) + ELITE_SUFFIX
		elite[KEY_BASE] = str(monster.get("id", ""))
		elite["rank"] = RANK_ELITE
		elite["radius"] = float(monster.get("radius", 0.0)) * scale
		elite["height"] = float(monster.get("height", 0.0)) * scale
		elite["max_hp"] = float(monster.get("max_hp", 0.0)) * hp_multiplier
		elite["contact_damage"] = float(monster.get("contact_damage", 0.0)) * damage_multiplier
		elite["xp"] = float(monster.get("xp", 0.0)) * xp_multiplier
		elite["spawn_weight"] = 0.0
		roster.append(elite)
	return roster


## 這筆資料是不是某種一般怪的菁英版。
static func is_elite(monster: Dictionary) -> bool:
	return monster.has(KEY_BASE)
