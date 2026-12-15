class_name DraftContext
extends RefCounted
## 建立升級卡池需要的狀態快照（由 Battle 建立；測試可以直接填）。不依賴場景樹。

## 本職業所有主動技能的資料（不含普攻）。
var class_skills: Array[Dictionary] = []
## 普攻的技能資料（強化卡也會出現普攻）。
var basic_skill: Dictionary = {}
## 已經學會的技能 ID（不含普攻）。
var owned: PackedStringArray = []
## 技能 ID（含普攻）→ {詞條 ID: 已取得的張數}。
var affix_stacks: Dictionary = {}
## 技能 ID（含普攻）→ 目前的貫穿機率合計（第 12 節的上限 75% 用）。
var pierce_totals: Dictionary = {}
## 貫穿機率的上限（平衡區段 caps.pierce_chance）：到了就不再出貫穿詞條。1 = 沒有上限。
var pierce_cap: float = 1.0
## 技能 ID（含普攻）→ {數量詞條 ID: 卡片給的合計}（S1.5-05 的上限只算升級卡給的，天賦另計）。
var card_counts: Dictionary = {}
## 硬上限表（平衡區段 caps）：詞條的 cap 欄位指向這裡的鍵（card_projectiles 等）。預設不設上限。
var caps: StatCaps = StatCaps.new()
## 技能欄已用幾格、上限幾格（S1.5-03）。
var slots_used: int = 0
var max_slots: int = JobTier.DEFAULT_ACTIVE_SLOTS
## 不需天賦就能進卡池的技能以外，已解鎖的技能 ID（SX-03：天賦的綠框；沒有天賦資料的職業由職業資料給）。
var unlocked: PackedStringArray = []
## 目前的武器類別與是否持盾（不能施放的技能不出新技能卡）。
var weapon_class: String = ""
var has_shield: bool = false
## 放逐的對象 ID（技能、道具、神祇）：技能不出新技能卡也不出強化卡，道具與神祇不出現。
var banished: PackedStringArray = []
## 專注的對象 ID（技能、道具、神祇；權重 ×3）。
var focused: PackedStringArray = []
## 發現率（0.1 = 10%）。
var discovery: float = 0.0
## 寶箱：職業 ID、全部道具的資料（data/draft/run_items.json 的順序）、已持有的道具、道具欄是否已滿。
var class_id: String = ""
var items: Array[Dictionary] = []
var owned_items: PackedStringArray = []
var item_slots_full: bool = false
## 每件道具的權重（balance 的 run_items.item_weight；重抽寶箱卡時用）。
var item_weight: float = 1.0
## 神祇：已實作的神祇資料、目前的神祇與精煉層數、精煉上限、
## 是否允許換成其他神祇（變換神祇特權；SX-07）。
var gods: Array[Dictionary] = []
var active_god: String = ""
var god_refine: int = 0
var god_max_refine: int = 0
var god_swap: bool = false
## 一般神祇（SX-15）：資料（data/draft/gods.json 裡 kind = blessing 的）、已經拿過的神祇。
var blessings: Array[Dictionary] = []
var owned_blessings: PackedStringArray = []
## 雙效神祇（kind = fortune，SX-30）；拿過的雙效神祇也在 owned_blessings。
var fortune_gods: Array[Dictionary] = []
## 寶箱卡池裡三類神祇卡合計的權重（balance.gods.chest_weight_total），和道具權重直接相比；
## 同一個寶箱最多幾張神祇卡（balance.gods.max_per_chest）。
var god_chest_total: float = 1.0
var god_max_per_chest: int = 1
## data/draft/level_up.json 的 affixes：詞條 ID → {min, max, max_stacks}。
var affix_table: Dictionary = {}
## 平衡區段 draft 區段。
var config: Dictionary = {}
