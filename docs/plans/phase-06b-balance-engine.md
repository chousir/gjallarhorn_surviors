# 階段 6B：數值引擎、規則模組與調參工作台

> 2026-11-27 建立。來源是使用者的 `respones.md`（2026-11-27，封存在 `docs/archive/respones-2026-11-27.md`），加上同一天兩輪問答的結果。
> 這個階段插在 WP6.5 與 WP7.0 之間，做完 WP6B.11 再回到 WP7.0。玩法凍結點從「階段 6 結束」延到「階段 6B 結束」（D-18）。
> 這份規劃書寫給「沒看過那次對話」的人照做。每個工作包都列出要動的檔案、會變的既有數字、驗收門檻。
> - 標【使用者】：使用者明確指定的。
> - 標【提案】：我補的細節與數值，彙整在第 3 節（STATUS 待審稿第 54 項），沒有回覆就照做；第 18 項要使用者決定。
>
> 數值一律放資料檔，使用者之後可以直接改，也可以用工作台（WP6B.10）拖曳預覽後匯出。

## 1. 目標

使用者要的是「完全資料驅動的數值引擎、戰鬥規則模組，加上看得到、拉得動、匯得出的調參與維基面板」。

現況已經做到大半：

- 素質換算的算式在 `data/stats/attributes.json`（`FormulaSet` 求值）。
- `core/formulas.gd` 只放公式的形狀，係數由呼叫端從資料傳入。
- 測試在凍結快照 `tests/fixtures/data_baseline/` 上跑，改資料不會讓測試變紅（`docs/dev-notes.md` 第 2 節）。
- respones 的素質換算、急速曲線、承傷順序、8 類技能表、起手技、4 格技能欄、菁英優先、詠唱鎖定都已存在。

缺的是：

| 類 | 工作包 | 內容 |
| --- | --- | --- |
| A 格式 | WP6B.1～6B.2 | 曲線與上限集中成一個檔；技能顯性欄位；數量詞條拆三類；品質、藥水、神祇、怪物等級的欄位。**行為完全不變** |
| B 引擎 | WP6B.3～6B.8 | 承傷取整、DEF 80、迴避 50%、吸血額度、素質有效點數；範圍與射程與移速的曲線、冷卻卡併入急速；品質與發現率新模型；數量卡上限與「目標」；新技能優先與技能標示；雙效神祇、限時藥水、經驗等級差 |
| C 測試 | WP6B.9 | respones 第十節的錨點、邊界、連續性、卡池規則 |
| D 工具 | WP6B.10 | 瀏覽器調參工作台 |
| E 收尾 | WP6B.11 | 調參指南、文件、重定基準、平衡回歸 |

順序照 respones 指定的「設定檔 → 核心引擎 → 自動化單元測試 → 單頁互動模擬與調參面板」。每個工作包仍附自己的單元測試（完成定義），WP6B.9 是第十節的總驗收。

## 2. 使用者已確認的決定【使用者，2026-11-27】

| 項目 | 決定 |
| --- | --- |
| 範圍與時機 | respones 全部做，插在 WP7.0 前（階段 6B） |
| 數量卡上限 | **加回上限**：卡片給的 +投射物最多 3（永遠普通品質 +1）、+目標最多 4、+脈衝最多 4；神祇、天賦給的另計。推翻 WP6A.9 的「不設上限」 |
| 數量分類 | 現行的「數量」詞條依技能歸類：+投射物＝魔力彈、劍氣斬、火球術、英靈彈；+目標＝揮砍、單體技、連鎖閃電（跳數）；+脈衝＝環繞火焰（火球數）。投射物技能另加新的「目標」詞條：每發必定多穿 1 隻，和貫穿機率分開 |
| 冷卻卡 | **併入急速**，同一條 1/(1+x/100)；D-14 的「冷卻縮減點數、最多 25%」作廢。天賦的冷卻點數同樣併入 |
| 整數強化 | 依品質 +1／+1／+1／+2／+3，取代「數量卡的品質另給傷害 +0～10%」 |
| 新技能優先 | 技能欄未滿 4 格時，三張卡先放新技能，不夠才補強化 |
| 素質 50 點遞減 | 做機制（有效點數 = 曲線(配點 + 加成)，`source` 可切 total／allocated），**預設不遞減**，之後用工作台定值 |
| 經驗等級差 | 套在**結算**的 Base／Job 經驗；**每種怪各自設等級** |
| 藥水與神祇 | **都在局內**。3 位雙效神祇是新一類神祇卡：共用「一局只能一位」，一張卡兩個效果同時給，可以累加。3 種藥水是菁英與頭目掉落的限時拾取物：顯示在增益列、不佔道具欄 |
| 傳說強化 | `dual_epic_plus_rare`：一次給「史詩 + 稀有」，第二個給**同一個詞條**（傷害 20% + 15% = 35%；整數 +2 + 1 = +3） |
| 劍舞、法師測試技 | **只當格式範例**（schema 與測試夾具），遊戲裡沒有 |
| 經驗藥水與神祇的「經驗」 | respones 附註：指遊戲內（局內）經驗，不是結算拿到的 |

### 對使用者選擇的解讀

- **「目標」詞條不給魔力彈**：D-09 與 SX-16 定了「普攻的貫穿只來自被動貫穿魔彈」，所以魔力彈只有 +投射物。劍氣斬、火球術、英靈彈都有「目標」。英靈彈追蹤的那一隻被穿過後，直線往後飛（同貫穿魔彈）。
- **第十節「STR 49／50／51／100」的連續性測試**：素質曲線預設不遞減，這項改用**測試專用參數**（門檻 50、上限 150）驗證曲線本身「門檻前常數、門檻後嚴格遞減」；現行資料另驗「線性、沒有遞減」。範圍 69／70／71% 照現行資料測。
- **調參指南的範圍**：
  - 數值核心的區段，每個欄位都寫意義、單位、範圍、調大調小的影響、對應公式：`attributes`、`attribute_formulas`、`combat_stats`、`curves`、`caps`、`quality`、`gear`、`loot`、`draft`、`level_up` 的詞條、`gods`、`run_items`、`potions`、`potion_drops`、`run_level`、`character_level`、`chest_price`、`chests`、`elites`、`silver`、`refine`、`trader`、`privileges`。
  - 引擎與呈現類的區段（`spawner`、`director`、`crowd`、`camera`、`hud`、`effects`、`appearance`、`system`、`hub`…）自動列出欄位與型別，附上既有的 `_doc`。

## 3. 我補的預設【提案】

沒有回覆就照做。數值都在資料檔，之後可以直接改。

| # | 項目 | 預設 | 工作包 |
| --- | --- | --- | --- |
| 1 | 吸血額度 | 令牌桶：容量與每秒回補都是最大 HP × 3%。涵蓋角色吸血（`lifesteal`）、嗜血連斬、芬里爾之血；擊殺回復、自然回復、烤肉、升級回復不算 | 6B.3 |
| 2 | 承傷取整 | `round`（四捨五入，0.5 進位）；最低 1 點照舊 | 6B.3 |
| 3 | 素質曲線 | `attribute` 預設 `linear`（不遞減）；另備好 `soft_cap` 參數（門檻 50、上限 150）給工作台與測試 | 6B.3 |
| 4 | 範圍 | 所有來源（詞條、裝備與道具的 `area_bonus`、天賦的 `burst_area`、神祇）加總後過一次 soft cap（門檻 +70%、上限 +200%） | 6B.4 |
| 5 | 射程與移速 | 雙曲 x/(1+x/2)，上限 +200%；負值（緩速、灰燼風暴）不過曲線，照舊相乘。技能的「速度」詞條（投射物飛行速度）維持線性 | 6B.4 |
| 6 | 來源曲線 | `by_source` 可以讓「卡片給的某個詞條」「道具給的某個數值」各自先過自己的曲線；預設全部空的（不遞減） | 6B.4 |
| 7 | 傳說的 dual | 只套在 `multiplier` 尺度的詞條與整數詞條；貫穿（線性 2%～10%）維持傳說 10%。新技能卡的品質加成（SX-17）不變 | 6B.5 |
| 8 | 武器品質倍率 | 讀取時乘（武器 ATK／MATK × 1／1.05／1.1／1.15／1.2）：既有的非普通武器直接變強，存檔不用遷移；裝備頁、比較表、鐵匠、行商、戰備值都走同一個取值函式 | 6B.5 |
| 9 | 頭目最低品質 | `exclude`：低於最低品質的權重歸 0 再正規化（原本是把機率挪到最低品質）；各階級的最低品質照舊（頭目 1、災主 2）；`clamp` 留在資料可切回 | 6B.5 |
| 10 | 數量卡上限 | 只算卡片給的量；到上限就不再出那張卡；剩下的量不足卡面數值時，卡面顯示夾過的值 | 6B.6 |
| 11 | 「目標」與貫穿 | 每一發穿過的怪（必定的「目標」+ 機率貫穿）合計最多 8 隻；先用必定的，用完才擲機率。火球術每穿一隻都爆炸。火矢、冰矢的直線貫穿、貫穿魔彈也受 8 隻限制 | 6B.6 |
| 12 | 新技能優先 | 技能欄未滿時，三張卡先從「學得到的新技能」抽（不重複），不足 3 張才補強化卡；滿 4 格後只出強化卡（同現在） | 6B.7 |
| 13 | 技能的屬性 | 玩家技能的 `element` 只用來顯示（玩家沒有元素傷害系統）：火系 `fire`、冰系 `frost`、雷系 `lightning`、其餘 `neutral` | 6B.1 |
| 14 | 雙效神祇 | 尼約德（發現率 + 碎銀）、弗雷（經驗 + 碎銀）、芙拉（發現率 + 經驗）；每張卡兩個詞條依品質在區間內取值（發現率、經驗 +10%～20%，碎銀 +10%～30%）；寶箱卡池的權重和一般神祇相同 | 6B.8 |
| 15 | 藥水 | 洞察藥水（發現率）、歷練藥水（經驗）、聚財藥水（碎銀），各 +50%、持續 60 秒；菁英 10%、頭目 50%、災主 100% 掉一瓶（種類平均抽；災主戰期間的菁英不掉，同寶箱）；同種再撿重新計時、不疊加；每瓶有 `diminish` 開關（開時走 `by_source.potion` 的曲線） | 6B.8 |
| 16 | 怪物等級 | 一般怪 = 第一次出現的時段：灰燼原野 0:00／2:00／4:00／7:00 → 3／6／9／12，礦坑同理 18／21／24／27；頭目依登場順序（灰燼 8／10／12／14、礦坑 23／25／27／29）；災主 = 地圖上限（15、30）；菁英 = 原本那種怪；試煉場與測試地圖的怪 = 1 | 6B.2、6B.8 |
| 17 | 經驗等級差的結算 | 擊殺當下就算好打折後的結算經驗，帶在魂晶上（魂晶會合併，撿起時已無法得知是哪隻怪）；撿到才算數（同現在）。結算畫面多一行「等級差：經驗 × n%」 | 6B.8 |
| 18 | 經驗加成與結算【使用者，2026-11-28：不要加到結算】 | 經驗加成（智慧祝福、經驗藥水、雙效神祇）**只加局內經驗，不加結算的 Base／Job 經驗**：現行資料的 `expedition.settlement_uses_xp_gain` 切成 false（鍵缺少時程式走舊行為 true，凍結快照不變）。智慧祝福對結算的 +10～20% 因此消失 | 6B.8 |
| 19 | 常數搬家 | `formulas.gd` 的貫穿上限 75%、烤肉 15%／至少 30、滑桿每項 20%、階級成長 10% 搬進資料；規格值由資料閘門鎖住（比照精煉 +1～+4 = 100%） | 6B.1 |
| 20 | 新詞條的名稱 | 投射物、目標、脈衝；卡面寫「+1 投射物」「+1 目標」「+1 脈衝」，走翻譯表 | 6B.2、6B.6 |

## 4. respones 的缺漏與矛盾

| respones | 問題 | 處理 |
| --- | --- | --- |
| 第二節沒有第 1 點 | 50 點收益遞減的公式不見了 | 做機制、預設不遞減（第 2 節） |
| 第二節 AGI「99 AGI 約 −40%」 | 若素質遞減，99 AGI 就到不了 −40% | 預設不遞減，錨點照舊成立 |
| 第九節曲線「6 個子頁」只列 5 個 | | 第 6 個是「素質遞減」 |
| 第三節「攻擊範圍與速度」 | 「速度」可以是移速、攻速、投射物速度 | 只套射程與移動速度 |
| 第四節「+目標：所有技能」與第七節 8 類表 | 8 類表只有投射物有「目標」，數量的意思又不一致 | 照使用者的數量分類（第 2 節）與第 5 節的對照表 |
| 劍舞同時標「光環」與「近戰」 | `range_style` 只能選一個 | 劍舞只當格式範例，`range_style: "aura"`，標籤陣列另外保留「近戰」 |
| 名稱 | 尋寶率、稅銀、Flee、Double Cast、無盡之塔、衝鋒箭、弓手 | 照 `02-naming.md`：發現率 `discovery`、碎銀 `silver`、迴避、二重詠唱、世界樹之根（v1.1）；衝鋒箭、弓手不寫進遊戲 |
| 「對標遊戲維基」 | | 把自己的資料像維基一樣呈現，不搬參考作品的內容 |
| `damageCategory: "both"` | 沒有技能用 | 同時吃物理與魔法加成（`scaling: hybrid`） |
| 寶箱折扣 60% | 遊戲裡沒有折扣來源 | 只登記在上限表；來源記在 backlog |

## 5. 資料格式

原則：

- 每個平衡區段只能在一個檔（`DataLoader`）。
- `data/` 底下的 JSON 都會被當成資料讀，所以 schema 放 `docs/schema/`。
- 上限 `0` = 不設上限；`by_source` 空 = 不遞減。

### 5.1 檔案一覽

```
data/stats/curves.json            【新增】curves（所有曲線）、caps（所有硬上限）
                                   搬入：combat.json 的 cooldown_curve、cooldown_points、damage_taken；
                                         attributes.json 的 combat_stats.def_constant；算式裡的 min(0.75／1.0, …)
data/stats/attributes.json        【加入】算式拿掉上限（改由 caps 夾）
data/stats/quality.json           【加入】discovery_model、upgrade_multipliers、integer_upgrades、legendary_upgrade_mode
data/equipment/weapons.json       【加入】weapon_classes.<id>.attack_type
data/equipment/affixes.json       【加入】gear.weapon_power_by_quality
data/economy/loot.json            【加入】loot.min_quality_mode
data/economy/potions.json         【新增】3 種藥水＋掉落設定
data/draft/level_up.json          【修改】詞條加 scale；count 拆成 projectiles／targets／pulses；tags 表改寫；
                                         draft.new_skill_priority、draft.fortune_god_weight
data/draft/gods.json              【加入】3 位 kind: "fortune"
data/skills/**/*.json             【加入】skill_type、damage_category、range_style、element、target_rule；affix_pool 改新 ID
data/talents/*.json               【修改】skill_affix 的 count 改新 ID
data/monsters/*.json              【加入】每種怪 level
docs/schema/*.schema.json         【新增】JSON Schema（draft-07 子集）：說明、單位、範圍、enum、x-impact、x-spec
docs/BALANCE_GUIDE.md             【新增】由 schema 與資料產生（不含現值；現值看工作台）
tests/fixtures/balance_anchors.json  【新增】第十節錨點，GUT、node、工作台共用
tests/fixtures/skill_examples/    【新增】劍舞、法師混合技（格式範例）
core/curves.gd                    【新增】Curves：linear、soft_cap、hyperbolic、ratio、inverse、saturating、halving、apply(def, x)
core/stats/stat_caps.gd           【新增】StatCaps：讀 caps、夾值
core/stats/heal_budget.gd         【新增】吸血每秒額度
tools/balance_workbench.html      【新增】工作台
tools/workbench/                  【新增】wb_formulas.js（公式鏡像）、wb_golden.js（黃金向量）、wb_data.js（現行資料快照）、test_wb.js（node）
tools/build_workbench.gd          【新增】產生 wb_data.js、wb_golden.js；--check 只檢查 wb_golden.js
tools/gen_balance_guide.gd        【新增】產生 BALANCE_GUIDE.md；--check
```

### 5.2 曲線與上限（`data/stats/curves.json`）

下面是 respones 的**目標值**。WP6B.1 先填舊值（第 7 節 WP6B.1 的表），後面的工作包再在現行資料切換。

```json
{
	"_doc": "收益遞減曲線與硬上限。種類與參數見 docs/BALANCE_GUIDE.md；工作台可拖曳預覽。",
	"balance": {
		"curves": {
			"attribute": {"type": "linear", "threshold": 50, "cap": 150, "source": "total"},
			"cooldown": {"type": "inverse", "base": 100, "card_points": "haste_pool", "separate_cap": 0.25, "separate_half": 20},
			"def": {"type": "ratio", "constant": 80},
			"area": {"type": "soft_cap", "threshold": 0.7, "cap": 2.0},
			"attack_range": {"type": "hyperbolic", "cap": 2.0},
			"move_speed": {"type": "hyperbolic", "cap": 2.0},
			"exp_level": {"type": "halving", "base": 0.5, "floor": 0.01, "enabled": true},
			"by_source": {"card": {}, "run_item": {}, "talent": {}, "potion": {}}
		},
		"caps": {
			"damage_reduction": 0.6, "min_damage_taken": 1, "damage_rounding": "round",
			"evasion": 0.5, "crit_rate": 1.0, "double_cast_rate": 1.0,
			"lifesteal_per_second": 0.03, "chest_discount": 0.6,
			"pierce_chance": 0.75, "pierce_targets": 8,
			"card_projectiles": 3, "card_targets": 4, "card_pulses": 4
		}
	}
}
```

曲線種類（`core/curves.gd`，全部單調、輸入 NaN 或負值有明確處理、soft_cap 在門檻處斜率連續）：

| `type` | 公式 | 參數 | 用在 |
| --- | --- | --- | --- |
| `linear` | y = x | — | 預設、不遞減 |
| `soft_cap` | x ≤ T：y = x；x > T：y = T + (C−T)(x−T)/((C−T)+(x−T)) | `threshold` T、`cap` C | 範圍、素質、來源曲線 |
| `hyperbolic` | y = x/(1 + x/C)，C = 上限 | `cap` | 射程、移速 |
| `ratio` | y = x/(x + K) | `constant` K | DEF% |
| `inverse` | 剩餘比例 = 1/(1 + x/B) | `base` B | 冷卻 |
| `saturating` | y = C·x/(x + H) | `cap` C、`half` H | 舊的冷卻點數（`card_points: "separate"`） |
| `halving` | y = max(F, B^max(0, x)) | `base` B、`floor` F | 經驗等級差（x = Base 等級 − 怪物等級） |

`by_source` 的寫法：`{"card": {"damage": {"type": "soft_cap", "threshold": 1.0, "cap": 3.0}}}` 表示「卡片給某技能的傷害詞條加總後先過這條曲線」。

### 5.3 品質（`data/stats/quality.json` 的 `quality` 區段）

```json
"quality": {
	"quality_base": [54.4, 24.7, 12.9, 6.5, 1.5],
	"discovery_model": "exponential",
	"quality_shift_per_10pct": 5.0, "quality_shift_split": [2.0, 1.5, 1.0, 0.5],
	"upgrade_multipliers": [1.0, 1.25, 1.5, 2.0, 3.0],
	"integer_upgrades": [1, 1, 1, 2, 3],
	"legendary_upgrade_mode": "dual_epic_plus_rare"
}
```

- `discovery_model`：`exponential`（respones：e = d/(1+d)，W_i = W_base_i × (1+e)^i 再正規化）或 `shift`（現行的移轉模型，`quality_shift_*` 兩欄只給它用）。
- `legendary_upgrade_mode`：`dual_epic_plus_rare`（傳說 = 史詩值 + 稀有值）、`multiplier_3x`（傳說 = 基礎 × `upgrade_multipliers[4]`）、`none`（照詞條自己的尺度）。
- 升級卡、寶箱卡、裝備三處共用。

### 5.4 升級卡詞條與類型表（`data/draft/level_up.json`，目標值）

```json
"affixes": [
	{"id": "damage", "base": 0.1, "scale": "multiplier"},
	{"id": "cooldown", "base": 6.0, "scale": "multiplier"},
	{"id": "range", "base": 0.1, "scale": "multiplier"},
	{"id": "area", "base": 0.1, "scale": "multiplier"},
	{"id": "duration", "base": 0.15, "scale": "multiplier"},
	{"id": "speed", "base": 0.1, "scale": "multiplier"},
	{"id": "pierce", "min": 0.02, "max": 0.1, "scale": "linear"},
	{"id": "projectiles", "scale": "integer", "cap": "card_projectiles", "fixed_quality": 0},
	{"id": "targets", "scale": "integer", "cap": "card_targets"},
	{"id": "pulses", "scale": "integer", "cap": "card_pulses"}
],
"tags": {
	"single": ["damage", "cooldown", "targets", "projectiles", "range", "pierce"],
	"multi": ["damage", "cooldown", "targets", "projectiles"],
	"projectile": ["damage", "cooldown", "projectiles", "targets", "pierce", "speed", "area"],
	"area": ["damage", "cooldown", "area", "pulses"],
	"control": ["cooldown", "area"],
	"zone": ["damage", "cooldown", "pulses", "area", "duration"],
	"orbit": ["damage", "cooldown", "pulses", "area", "duration", "speed"],
	"buff": ["cooldown", "duration"]
}
```

- `scale`：`multiplier`（基礎 × `upgrade_multipliers[品質]`）、`linear`（`min`～`max` 依品質線性，現行做法）、`integer`（`integer_upgrades[品質]`）。
- `fixed_quality`：這個詞條的卡永遠是該品質（+投射物永遠普通 +1）。
- `cap`：指向 `caps` 的鍵，只算卡片給的量。
- `tags` 是各類型的合法詞條；每個技能實際的卡池是它的 `affix_pool`（必須是合法詞條的子集，資料閘門檢查）。

現行「數量」詞條的歸類（`single` 多一個 `projectiles` 是因為魔力彈的標籤是 single；`area`、`zone` 的 `pulses` 目前沒有技能用）：

| 技能 | 標籤 | count → | WP6B.6 另加 |
| --- | --- | --- | --- |
| `sw_basic` 揮砍、`sw_bash` 狂擊、`sw_blood_flurry` 嗜血連斬、`sw_shield_slam` 盾牌猛擊、`mg_fire_bolt` 火矢、`mg_frost_bolt` 冰矢 | single | `targets` | |
| `mg_basic` 魔力彈 | single | `projectiles` | |
| `mg_chain_lightning` 連鎖閃電 | multi | `targets`（跳數） | |
| `mg_einherjar_bolts` 英靈彈 | multi | `projectiles` | `targets` |
| `sw_sword_wave` 劍氣斬、`mg_fire_ball` 火球術 | projectile | `projectiles` | `targets` |
| `mg_fire_orbit` 環繞火焰 | orbit | `pulses` | |

天賦的 `skill_affix`：`swordsman.json` 的劍氣斬、`mage.json` 的火球術與英靈彈 → `projectiles`；`mage.json` 的連鎖閃電 → `targets`。`RunBot` 的 `count` 權重（40）拆給三個新 ID。

### 5.5 技能的顯性欄位

```json
"skill_type": "area",
"damage_category": "physical",
"range_style": "aura",
"element": "fire",
"target_rule": "all_in_area"
```

| 欄位 | 值 | 規則 |
| --- | --- | --- |
| `skill_type` | 8 類（同 `tags` 的 ID） | 必須等於 `tags[0]` |
| `damage_category` | `physical`、`magical`、`both`、`none` | 和 `scaling` 一致（atk → physical、matk → magical、hybrid → both）；不造成傷害的增益與控制是 `none`。資料閘門檢查 |
| `range_style` | `melee`、`ranged`、`aura` | 自身周圍的是 aura |
| `element` | `neutral`、`fire`、`frost`、`lightning`、`poison`、`earth`、`wind`、`shadow` | 只用來顯示（【提案】第 13 項） |
| `target_rule` | `single`、`multi`、`all_in_area`、`line`、`chain`、`projectile_path`、`self` | ID，顯示文字走翻譯表 |

介面顯示「物理／吃 ATK」「魔法／吃 MATK」「物理＋魔法／吃 ATK＋MATK」，加上類型、屬性、目標規則。

格式範例（`tests/fixtures/skill_examples/`，不進遊戲）：

- 劍舞 `ex_sword_dance`：`skill_type: "area"`、`damage_category: "physical"`、`range_style: "aura"`、`element: "neutral"`、`target_rule: "all_in_area"`；`params.pulses` 三段向外擴展，倍率 `[1.0, 0.8, 0.8]`。
- 法師混合技 `ex_spell_blade`：`scaling: "hybrid"`、`damage_category: "both"`。

### 5.6 雙效神祇與藥水

```json
{"id": "god_njord", "name": "尼約德", "kind": "fortune",
 "affixes": [{"stat": "discovery", "min": 0.1, "max": 0.2}, {"stat": "silver_gain", "min": 0.1, "max": 0.3}]}
```

```json
{
	"_doc": "局內的限時藥水。菁英與頭目掉落，撿到立刻生效、顯示在增益列、不佔道具欄。",
	"potions": [
		{"id": "pot_discovery", "name": "洞察藥水", "stat": "discovery", "value": 0.5, "duration": 60.0, "diminish": false},
		{"id": "pot_xp", "name": "歷練藥水", "stat": "xp_gain", "value": 0.5, "duration": 60.0, "diminish": false},
		{"id": "pot_silver", "name": "聚財藥水", "stat": "silver_gain", "value": 0.5, "duration": 60.0, "diminish": false}
	],
	"balance": {"potion_drops": {"chance": {"elite": 0.1, "miniboss": 0.5, "boss": 1.0}, "magnet_radius": 2.5, "collect_radius": 1.0}}
}
```

## 6. 共同規則

**快照規則（最重要）**

- `tools/freeze_baseline.gd` 會把現行 `data/` 整包複製成凍結快照。所以**改既有資料格式的工作只在 WP6B.1、6B.2 做**，而且一律用**舊語意**填值：行為完全不變，重凍後整合測試的數字一模一樣。
- WP6B.3 起只在現行資料切換數值與開關、加新的程式路徑，不再重凍。快照留在舊設定，原有的機制與平衡測試照常通過。
- 之後需要新的鍵（例如 `expedition.settlement_uses_xp_gain`），程式在鍵缺少時走舊行為。
- WP6B.11 一次重定基準，更新整合測試的期望值。

**開工與改動**

- 開工先跑 `.\tools\run_tests.ps1`，記下測試數與整合測試的數字。
- 一次只改一種行為。新機制用明確參數與錨點測；切換現行資料後跑 `balance_report`，把影響記進該工作包的 commit 與 `docs/reports/phase-06b-balance.md` 的草稿。
- 整合測試因為規則改變而翻盤時，不要為了通過而調玩家或怪物的數值。

**資料與工具**

- 數值放資料檔，顯示文字走翻譯表；改了 `name`／`desc` 跑 `tools/sync_strings.gd`。
- 新工具一律寫成 GDScript，用 `--headless --script res://tools/<名稱>.gd` 執行；不要新增 `.ps1`。工作台的 node 測試是例外（`node tools/workbench/test_wb.js`，node 已在 PATH）。
- 新的加成數值加在 `StatIds`。

**程式結構**

- `Battle`、`CharacterStats` 已到 gdlint 的公開方法上限，要加功能就另開類別（靜態函式、`Battle` 當參數傳入），不要放寬上限。
- 任何物件都不可以持有 `Battle`。

**收尾**

- 每個工作包照 `phase-handoff` 收尾。
- 把該工作包改到的規格條目（第 8 節）改成新規則，`03-formulas.md` 對應的章節一起改。

## 7. 工作包

### A. 格式（行為不變）

#### WP6B.1 曲線、上限、素質、技能欄位

**新模組**

- `core/curves.gd`（`class_name Curves`）：第 5.2 節的七種曲線，`apply(definition: Dictionary, x: float) -> float`。防呆：NaN 回傳 0；負值依種類處理（`linear` 照算、`soft_cap`／`hyperbolic` 對負值不壓縮、`ratio` 夾到 0）；極大值不溢位。
- `core/stats/stat_caps.gd`（`class_name StatCaps`）：讀 `caps` 區段，`clamp_value(id, x)`；值 0 表示不設上限。

**資料搬家（數值照舊）**

| 原位置 | 新位置 | 值 |
| --- | --- | --- |
| `combat.json` `cooldown_curve.haste_base` | `curves.cooldown.base` | 100 |
| `combat.json` `cooldown_points.cap`、`half_points` | `curves.cooldown.separate_cap`、`separate_half` | 0.25、20 |
| — | `curves.cooldown.card_points` | `"separate"` |
| `attributes.json` `combat_stats.def_constant` | `curves.def.constant` | 100 |
| `combat.json` `damage_taken.reduction_cap`、`min_damage` | `caps.damage_reduction`、`caps.min_damage_taken` | 0.6、1 |
| 算式 `crit_rate`、`double_cast_rate` 的 `min(1.0, …)` | `caps.crit_rate`、`caps.double_cast_rate` | 1.0 |
| 算式 `evasion_rate` 的 `min(0.75, …)` | `caps.evasion` | 0.75 |
| `formulas.gd` `PIERCE_CHANCE_CAP` | `caps.pierce_chance` | 0.75 |
| `formulas.gd` `MEAT_HEAL_RATIO`、`MEAT_HEAL_MIN` | 烤肉所在的既有區段 | 0.15、30 |
| `formulas.gd` `LOOT_BONUS_PER_SLIDER` | 難度滑桿所在的既有區段 | 0.2 |
| `formulas.gd` `TIER_GROWTH` | `gear` 區段 | 0.1 |

新的鍵先填舊語意：`damage_rounding: "none"`；`area`、`attack_range`、`move_speed`、`attribute` 都是 `linear`；`exp_level.enabled: false`；`lifesteal_per_second`、`pierce_targets`、`card_projectiles`、`card_targets`、`card_pulses` 都是 0。`chest_discount` 直接填 0.6（遊戲裡沒有折扣來源，不影響結果；來源記在 backlog）。

規格值由資料閘門鎖住（照精煉 +1～+4 = 100% 的做法）：貫穿上限 75%（S1.5-07）、烤肉 15% 至少 30（S1.7-12）、滑桿每項 20%（S1.8-03）、階級成長 10%（S1.9-02）、減傷上限 60%（S1.7-10）。

**武器決定 ATK 公式**

- `weapons.json` 的 `weapon_classes.<id>.attack_type`：單手劍、雙手劍、長矛 `melee`；法杖、符文書 `ranged`。
- `CharacterStats` 依「裝備的武器類別」選 `atk_melee` 或 `atk_ranged`；沒有武器時用職業的 `attack_type`。兩職業的武器都和職業一致，所以數字不變。

**技能顯性欄位（只有資料）**

22 個技能加上第 5.5 節的五個欄位；資料閘門檢查 `skill_type == tags[0]`、`damage_category` 和 `scaling` 一致、enum 合法。

**Schema 與閘門**

- `docs/schema/`：先寫數值核心的檔案（`curves`、`attributes`、`combat`、`quality`、`level_up`、技能、`gods`、`run_items`、`loot`、`affixes`、`weapons`）。每個欄位有 `description`（意義、單位）、`minimum`／`maximum`、`enum`，自訂的 `x-impact`（調大調小的影響）、`x-spec`（規格 ID）。
- `tests/gates/test_gate_schema.gd`：簡易驗證器（type、enum、範圍、required、`additionalProperties: false`、items）；有 schema 的檔案逐一驗證，不得有未記載的欄位。附自我測試（壞樣本擋下、好樣本通過）。
- `test_gate_names`、`test_gate_files` 的文字副檔名加 `.html`、`.js`（工作台）。

**實作紀錄（WP6B.1 完成，後續工作包要知道的）**

- 曲線的 `area`、`attack_range`、`move_speed` 已經填好目標參數（`threshold`／`cap`），切換時只改 `type`。
- 程式讀曲線與上限的地方：`CharacterStats`（`haste_base`、`cooldown_points_*`、`_def_curve`、`caps`、`damage_reduction_cap`、`min_damage_taken`）；貫穿上限由 `Battle` 同步到 `SkillInstance.pierce_cap`、`BasicAttack.pierce_cap`、`DraftContext.pierce_cap`。
- 規格值的新位置：`meat.heal_ratio`／`heal_min`、`difficulty.loot_bonus_per_slider`、`gear.base_tier_growth`（和詞綴的 `affix_tier_growth` 分開）；`test_gate_formulas.test_spec_values_are_locked` 鎖住。
- Schema 在 `docs/schema/`（11 個），驗證器 `tests/gates/schema_checks.gd`：每個欄位要有 `description`，資料檔不得有 schema 沒記載的欄位。**WP6B.2 起新增任何欄位都要先補 schema**。`params`、`by_source` 不限欄位。
- 技能的 `damage_category` 規則：`base_multiplier` 0 的是 `none`，其餘由 `scaling` 決定（挑釁、冰霜新星有傷害，所以不是 none）。

**重凍與完成條件**

- 跑 `freeze_baseline.gd` 重凍。整合測試（`test_bot_run`、`test_crowd_pressure`、`test_run_loot` 等）數字一模一樣，平衡報告和開工時相同。
- `Curves` 的單元測試：第十節第 1 項中屬於曲線的錨點（範圍、射程、DEF、冷卻、經驗）、門檻處斜率連續、單調、NaN 與負值。
- `check.ps1` 全綠。

#### WP6B.2 卡池與經濟的格式

**實作紀錄（WP6B.2 完成，後續工作包要知道的）**

- 詞條數值：`DraftPool.affix_value` 依 `scale` 分三條（`linear`、`multiplier`、`integer`）；`legendary_upgrade_mode` 與 `fixed_quality` 還沒有程式讀（WP6B.5、6B.6）。`quality` 區段已經併進 `Battle._draft_config`，所以 `context.config` 讀得到 `upgrade_multipliers`、`integer_upgrades`。
- 數量：`SkillInstance.COUNT_AFFIXES`（`AFFIX_PROJECTILES`、`AFFIX_TARGETS`、`AFFIX_PULSES`）；`SkillInstance.count()`（SkillInstance 已經 20 個公開函式，所以寫在 count 裡）、`BasicAttack.count_bonus()` 把三個加總（舊行為）。WP6B.6 的「目標 = 必定穿透」要把 `targets` 從這兩處拿出來另外處理。技能參數的基礎數量仍叫 `params.count`（`PARAM_COUNT`）。`count_quality_damage` 改名 `affix_quality_damage`。
- 雙效神祇：`RunBlessings.is_fortune`／`is_transform`；`Battle.draft_context` 把它們放進 `DraftContext.fortune_gods`、權重 `fortune_weight`，`DraftPool` 目前不讀（WP6B.8 加卡片與效果）。`test_gods.test_fortune_gods_are_recognized_but_never_drawn` 抽寶箱 2000 次確認不出現。
- 藥水：`GameData.potions`（`DataLoader.potions`），翻譯鍵 `POTION_<ID>_NAME`；還沒有掉落與效果。
- 怪物 `level`：灰燼原野一般怪 3～9（依出現的時段每段 +3）、頭目 8／10／12／14、災主 15；礦坑一般怪 18～27、頭目 23／25／27／29、災主 30；測試怪 1。只有資料，沒有程式讀。
- Schema：`level_up`（`scale`、`base`、`cap`、`fixed_quality`、新的詞條 ID、`draft` 的兩個新欄位）、`quality`、`loot`、`affixes`、`gods`（`kind: fortune`）、新的 `potions.schema.json`；閘門 `test_gate_schema.test_affix_scale_fields` 檢查 `linear` 有 `min`／`max`、`multiplier` 有 `base`。

全部用舊語意填值，做完重凍，整合測試數字一模一樣。

| 改動 | 舊語意的填法 |
| --- | --- |
| `level_up.json` 每個詞條加 `scale` | 全部 `"linear"`，保留現行 `min`／`max` |
| `count` 拆成 `projectiles`／`targets`／`pulses`（技能 `affix_pool`、天賦、`tags` 表、`RunBot`，對照表在第 5.4 節） | 三個新 ID 都是 `min 1`、`max 1`，各帶現行的 `quality_damage [0, 0.025, 0.05, 0.075, 0.1]`；不設 `fixed_quality`；`caps` 的三個上限是 0；投射物技能的卡池先不加 `targets` |
| `quality.json` 加 `discovery_model`、`upgrade_multipliers`、`integer_upgrades`、`legendary_upgrade_mode` | `"shift"`、`[1,1,1,1,1]`、`[1,1,1,1,1]`、`"none"`；`quality_base` 照舊 `[50,28,15,6,1]` |
| `loot.json` 加 `min_quality_mode` | `"clamp"` |
| `affixes.json` 的 `gear` 加 `weapon_power_by_quality` | `[1,1,1,1,1]` |
| `level_up.json` 的 `draft` 加 `new_skill_priority`、`fortune_god_weight` | `false`、0 |
| 新檔 `data/economy/potions.json`（`DataLoader` 認得 `potions` 集合） | 掉率全 0 |
| `gods.json` 加三位 `kind: "fortune"`（載入器與卡池認得這一類） | 權重 0（`fortune_god_weight`），卡池不會出 |
| 怪物加 `level`（第 3 節第 16 項） | 經驗等級差關著（`exp_level.enabled: false`），不影響結果 |

- 程式裡寫死 `count` 的地方（`SkillInstance.count()`、`count_quality_damage`、卡池、天賦、tooltip、`RunBot`）改成依詞條的 `scale` 處理；`quality_damage` 改成任何詞條都可以帶。
- 新詞條的名稱進翻譯表（「投射物」「目標」「脈衝」）；神祇與藥水的 `name`、`desc` 跑 `sync_strings`。
- Schema 補上這些欄位。

**完成條件**：重凍後整合測試數字一模一樣；`test_draft_pool` 的抽樣分布不變；三位雙效神祇在卡池出現的次數是 0；`check.ps1` 全綠。

### B. 引擎（快照維持舊行為，現行資料切換）

#### WP6B.3 防禦與素質

- **承傷**：`Formulas.damage_taken` 依 `caps.damage_rounding`（`none`／`round`）取整，最低 `min_damage_taken`。新增 `Formulas.average_damage_taken(hit_damage, evasion)` = 每下傷害 × (1 − 迴避)，給工作台與角色面板用。
- **迴避**：`StatCaps` 夾 `caps.evasion`；爆擊、二重詠唱同理。
- **吸血額度**：`HealBudget`（`core/stats/heal_budget.gd`）令牌桶，容量與每秒回補 = 最大 HP × `lifesteal_per_second`；值 0 表示不限。三個吸血點（`battle.gd` 的角色吸血、`single_target_behavior.gd` 的嗜血連斬、`god_low_hp_frenzy.gd` 的芬里爾之血）改成先向額度申請。額度物件放在 `RunState` 或另開類別（`Battle` 已滿）。
- **素質有效點數**：`StatBlock` 提供「配點」（`SourceKind.ATTRIBUTE`）與「加成」（其他來源）兩個值；有效點數 = `curves.attribute` 依 `source` 套在 total（配點 + 加成）或只套在配點（再加回加成）。`FormulaSet` 的素質變數改用有效點數。曲線不是 `linear` 時，角色面板的素質旁顯示「有效 n」。
- **現行資料切換**：`curves.def.constant` 100 → 80、`caps.evasion` 0.75 → 0.5、`damage_rounding` → `"round"`、`lifesteal_per_second` → 0.03。
- **測試**：承傷錨點（Hit 80、Armor 4、DR 10%、DEF 20 → 55；迴避 5% → 平均 52.25）；`round` 與 `none` 兩種模式；吸血額度（一秒內上限、跨秒回補、0 = 不限）；有效點數在 total／allocated 兩種來源、linear 與 soft_cap 兩種曲線。
- **畫面**：情境 `character_panel` 加參數把素質曲線換成 soft_cap，截圖確認「有效 n」；預設資料再截一張確認沒有多出文字。

**實作紀錄（WP6B.3 完成，後續工作包要知道的）**

- 承傷：`Formulas.damage_taken` 多一個 `rounding` 參數（預設 `none`），`CharacterStats.damage_rounding` 讀 `caps`；先取整再套最低 1。持續傷害、地圖危險不取整。`Formulas.average_damage_taken` 還沒有介面用（工作台 WP6B.10 用）。
- 吸血：`HealBudget`（`core/stats/heal_budget.gd`）放在 `RunState.lifesteal_budget`，`Battle` 建立後依 `caps.lifesteal_per_second` 設定；三個吸血點改呼叫 `RunState.heal_lifesteal`，`RunState.advance` 回補。扣實際回復量。
- 素質：`EffectiveAttributes`（靜態，`CharacterStats` 已經 20 個公開函式）；`CharacterStats.attribute_curve`，`_evaluate` 讀有效點數，`attribute()` 仍是總值。`linear` 時直接回傳總值（凍結快照的數字一位不差）。角色面板 `effect_labels` 前面加「有效 n」（`UI_ATTR_EFFECTIVE`）；曲線換成 soft_cap 時 VIT、DEX、LUK 的說明會折成兩行（只影響非預設資料）。
- 情境：`character_panel --attr-curve=soft_cap`（`--threshold`、`--cap`，預設 10／30）。
- 平衡前後數字：`docs/reports/phase-06b-balance.md`。

#### WP6B.4 技能尺度與冷卻

- **範圍**：`SkillInstance.area_multiplier()` = 1 + `curves.area`(詞條 + `area_bonus` + `burst_area` + 神祇)；普攻的範圍（`battle.gd` 的普攻段）同一條。所有來源先加總、只過一次曲線。
- **射程與移速**：技能射程 = 基礎 × (1 + `curves.attack_range`(射程加成))；移速 = 基礎 × (1 + `curves.move_speed`(移速加成))。負值不過曲線；緩速與灰燼風暴照舊另外相乘。
- **冷卻併入急速**：`card_points: "haste_pool"` 時，技能冷卻 = 基礎 / (1 + (急速 + 這個技能的冷卻點數)/100)。普攻的冷卻點數加進普攻間隔的急速；天賦的冷卻點數（`skill_affix` 的 `cooldown`）同樣併入。`"separate"` 走舊的 25% 曲線。
- **來源曲線**：卡片、道具、天賦、藥水給的數值，若 `by_source` 有定義，先在來源內加總過曲線再和其他來源相加。預設空的，不影響。
- **tooltip**：冷卻寫出急速合計與卡片點數；範圍寫出「加成 +x%（曲線後 +y%）」。
- **現行資料切換**：`area` → soft_cap（0.7、2.0）、`attack_range` 與 `move_speed` → hyperbolic（2.0）、`card_points` → `"haste_pool"`。
- **測試**：錨點（範圍 +133% → +112.4%、射程 +133% → +79.9%、99 AGI → 剩 60.1%、急速 100 → 50%、300 → 25%）；範圍 69／70／71% 的邊際增量；冷卻卡 6 點與 99 AGI 合算；普攻間隔；負的移速加成不被壓縮。
- **畫面**：情境 `sw_skills` 或 `skills_showcase` 看 tooltip 的冷卻與範圍文字。

**實作紀錄（WP6B.4 完成，後續工作包要知道的）**

- `ScaleCurves`（`core/stats/scale_curves.gd`）：`CharacterStats.scales` 一份，`SkillInstance.scales`、`BasicAttack.scales` 持有同一個參考（`Battle._sync_skill_bonuses`、建立普攻時同步；沒有同步的實例是 linear）。曲線在建立時解析成數字（環繞火焰每幀問半徑）。
- 冷卻：`SkillInstance.cooldown(stats)` 讀 `stats.scales`（卡片預覽的實例沒經過 Battle 也對）；`Formulas.pooled_cooldown`。普攻：`CharacterStats.attack_interval(武器間隔, extra_haste)`，快取的鍵含兩個輸入（冷卻卡在普攻的詞條裡、不改 `block.version`）。
- 「普攻的範圍」解讀成射程：普攻沒有範圍詞條，橫掃的扇形半徑就是射程，走 `attack_range` 曲線（射程詞條 + `melee_range_bonus` 加總後過一次）。神祇對技能參數的倍率（`param_scale`）不算範圍加成，照舊另外乘。
- `by_source`：`card`（升級卡給技能與普攻的詞條，`SkillInstance.affix`、`BasicAttack.affix_total`）、`talent`（天賦詞條；數值修正 FLAT）、`run_item`（道具的數值修正 FLAT）。數值修正只在範圍加成、近戰射程加成、移速加成三處走 `ScaleCurves.stat_bonus`（`CharacterStats.bonus` 沒改，避免熱路徑多算）。**`potion` 還沒接**：WP6B.8 的藥水修正要給來源種類（BUFF + 來源 ID 前綴）並在 `ScaleCurves.STAT_SOURCE_KINDS` 或另一條路徑接上。數量詞條（整數）沒有過來源曲線。
- tooltip：`UI_TOOLTIP_HASTE_POOL`（「急速 2.7 + 冷卻點數 30 = 32.7」，只在 haste_pool）、`UI_TOOLTIP_RANGE`／`_CURVED`、`UI_TOOLTIP_AREA`／`_CURVED`（曲線沒有壓縮時只寫一個數）。普攻的 tooltip 也有急速合計與射程那兩行。
- `battle.gd` 剛好 1000 行（gdlint 上限），之後要加東西得先搬出去。
- 情境 `hud_stats` 改成兩種模式都能檢查（狂擊 30 點冷卻 + 射程 +133%）。
- 測試：`tests/unit/test_skill_scales.gd`（明確參數，快照複製一份只換 `curves`）。

#### WP6B.5 品質與發現率

- **發現率**：`Formulas.quality_weights` 依 `discovery_model` 分兩條；`exponential`：d = 發現率，e = d/(1+d)，W_i = W_base_i × (1+e)^i 正規化。升級卡、寶箱卡、裝備掉落（發現率 = 滑桿戰利品加成 + 發現率，同現在）三處共用。
- **強化倍率**：`scale: "multiplier"` 的詞條值 = `base` × `upgrade_multipliers[品質]`；傳說依 `legendary_upgrade_mode`：dual = `base` × (`m[3]` + `m[2]`)（同一個詞條）。卡面顯示合計值，tooltip 的強化來源列出「史詩 + 稀有」。
- **武器品質倍率**：武器的 ATK／MATK × `weapon_power_by_quality[品質]`，在 `GearItem`（或 `gear/` 下的單一取值函式）讀取時乘；裝備頁、比較表、鐵匠、行商、戰備值全部改走這個函式。
- **頭目排除普通**：`min_quality_mode: "exclude"` 時，低於該階級最低品質的權重歸 0 再正規化。
- **現行資料切換**：`quality_base` → `[54.4, 24.7, 12.9, 6.5, 1.5]`、`discovery_model` → `"exponential"`、`upgrade_multipliers` → `[1, 1.25, 1.5, 2, 3]`、`legendary_upgrade_mode` → `"dual_epic_plus_rare"`；傷害、冷卻、射程、範圍、持續時間、速度六個詞條改成 `base` + `multiplier`（基礎值 = 現行的 `min`）；`weapon_power_by_quality` → `[1, 1.05, 1.1, 1.15, 1.2]`；`min_quality_mode` → `"exclude"`。
- **會變的數字**：傷害卡 10／12.5／15／20／35%（原本 10／15／20／25／30%）；冷卻卡 6／7.5／9／12／21 點；持續時間 15／18.75／22.5／30／52.5%。
- **測試**：發現率 +100% → 36.26／24.70／19.35／14.62／5.06%；0% 時等於基礎權重；dual 的合計值；頭目 1000 次 0 普通（兩種模式）；武器倍率在每個顯示路徑一致（同一件武器在裝備頁與實際 ATK 相同）。
- **畫面**：情境 `levelup_ui`（傳說卡的數字）、`equip_compare`（武器 ATK）、`smith_refine`。

**實作紀錄（WP6B.5 完成，後續工作包要知道的）**

- `QualityModel`（`core/stats/quality_model.gd`）是品質的唯一入口：`weights`（依 `discovery_model`）、`roll`（含最低品質；`excludes_below_min`、`without_below`）、`upgrade_factor`、`legendary_parts`。`DraftPool.roll_quality`、`GearDrops.roll_quality(discovery, min_quality)` 都走它；`Formulas.quality_weights_exponential` 正規化回基礎權重的總和（百分點）。clamp 模式和舊程式同一個擲法（凍結快照的數字一位不差）；exclude 排除後沒有權重時退回 clamp。
- 傳說 dual 只接了 `multiplier` 尺度（`QualityModel.upgrade_factor`）。**整數詞條的 dual 留給 WP6B.6**：`DraftPool.affix_value` 的 `SCALE_INTEGER` 分支改用 `QualityModel.legendary_parts` 的同一組索引（史詩 3 + 稀有 2）即可。`quality_damage` 沒動（WP6B.6 拿掉）。
- 六個詞條（傷害、冷卻、射程、範圍、持續時間、速度）改成 `base` + `multiplier`，`min`／`max` 拿掉；貫穿與三個數量詞條仍是 `linear`。
- 卡面：傳說 dual 的強化卡，品質行寫「傳說・史詩 +20% + 稀有 +15%」（`UI_CARD_QUALITY_DUAL`、`LevelUpPanel.affix_amount`），效果行寫合計。技能 tooltip 的「強化來源」是各詞條的加總（沒有逐張紀錄），所以不拆。
- 武器品質倍率：`GearItem.base_value` 乘 `GearItem.quality_power`（武器才乘；含精煉）。角色數值（`stat_values` → `modifiers`）、裝備頁與比較表（`GearText.detail_lines`）、鐵匠的預覽都經過 `base_value`。戰備值的公式不讀 ATK（階級 × 品質係數 + 精煉），行商的售價走戰備值，都不受影響，沒有改。
- 武器乘倍率後會有小數：比較表寫 48.3（42 × 1.15），詳細資料四捨五入寫 48（`equip_compare/03`）。精煉本來就會產生小數，所以沒有改成整數。
- 測試：`tests/unit/test_quality_rules.gd`（明確參數 + 最後一項讀現行資料）；情境 `levelup_ui` 多一步 `02b_legendary`（指定三張傳說強化卡）。

#### WP6B.6 數量卡

- **上限**：卡池記錄每個技能「卡片給的」投射物、目標、脈衝；到 `caps.card_*` 就不再出那張卡；剩下的量不足卡面數值時，卡面顯示夾過的值。
- **+投射物永遠普通 +1**：`fixed_quality: 0` 的詞條擲到任何品質都改成普通，卡面顯示白色。
- **整數依品質**：`integer_upgrades[品質]`，傳說 dual = `[3] + [2]` = +3（`multiplier_3x` 時 = `[4]`）；拿掉三個新詞條的 `quality_damage`。
- **「目標」詞條**：投射物每一發必定多穿 `targets` 隻（不擲骰），用完才擲貫穿機率；每一發穿過的總數最多 `caps.pierce_targets`（8）。英靈彈追蹤的那隻被穿過後直線往後飛。火球術每穿一隻都爆炸。火矢、冰矢的直線貫穿與貫穿魔彈也受 8 隻限制。
- **現行資料切換**：三個上限 3／4／4、`pierce_targets` 8、`integer_upgrades` → `[1,1,1,2,3]`、`projectiles` 加 `fixed_quality: 0`；劍氣斬、火球術、英靈彈的 `affix_pool` 加 `targets`。
- **會變的數字**：魔力彈、劍氣斬、火球術、英靈彈的卡片投射物最多 +3；靠堆數量的流派變弱。
- **測試**：大量抽樣（+投射物卡永遠普通 +1、卡片給的不超過 3；目標、脈衝不超過 4）；目標的必定穿透；8 隻上限；英靈彈穿過後的方向。
- **畫面**：情境 `mg_skills`（火球術多穿）、`stress_600 --extra-count=10`（投射物上限後的畫面）。

**實作紀錄（WP6B.6 完成，後續工作包要知道的）**

- `battle.gd` 的強化卡套用搬到 `BattleDraft`（`game/arena/battle_draft.gd`，靜態）：`apply_affix`、`fill_counts`（卡池快照的 `card_counts` 與 `caps`）。`battle.gd` 現在 987 行。
- 卡池：`DraftContext.card_counts`（技能 → 數量詞條 → 卡片給的合計，來自 `affixes`，天賦在 `talent_affixes` 不算）、`DraftContext.caps`；`DraftPool.count_room`（詞條的 `cap` 指向 `caps` 的鍵；沒有上限回傳 −1）。`finish` 先照擲品質再套 `fixed_quality`（亂數用量不變），值夾到剩下的量。
- 整數：`QualityModel.integer_upgrade`／`integer_parts`；`DraftPool.legendary_parts` 對 `integer` 也回傳組成。卡面在「組成合計 ≠ 卡面數值」（被夾過）時只寫品質。
- 「目標」：`SkillInstance.count()` 對 `behavior: projectile`（劍氣斬、火球術、英靈彈）不加 `targets`；`ProjectileBehavior.sure_pierces(skill)`；`ProjectileManager.set_last_pierce(chance, ramp, sure)`、`sure_pierces`、`pierce_limit`（Battle 依 `caps.pierce_targets` 設定，魔力彈也受限）。穿過第 8 隻後打到的那隻停下（最多打到 9 隻）；火矢、冰矢的直線貫穿在 `SingleTargetBehavior._pierce` 讀 `battle.stats.caps`。
- `quality_damage` 的程式路徑保留（凍結快照的數量詞條還帶著），現行資料拿掉了；WP6B.11 重定基準後可以刪程式。
- `stress_600 --extra-count=N` 夾到 `caps.card_projectiles`（正式遊玩最多拿得到的量）。
- 情境：`levelup_ui` 多一步 `02c_count_cards`、`mg_skills` 多一段 `16_mg_fire_ball_targets`。測試：`tests/unit/test_count_cards.gd`。

#### WP6B.7 卡池順序與技能標示

- **新技能優先**：`new_skill_priority: true` 時，技能欄未滿 4 格，三張卡先從學得到的新技能抽（不重複），不足 3 張才補強化卡。起手技、專注、放逐、重抽照舊。
- **技能標示**：升級卡與 tooltip 顯示「物理／吃 ATK」等（第 5.5 節）、類型、屬性、目標規則。
- **格式範例**：`tests/fixtures/skill_examples/` 的劍舞與法師混合技，`test_gate_schema` 驗證它們合法。
- **卡池規則測試**：8 類技能各抽 2000 次不出非法詞條。
- **現行資料切換**：`new_skill_priority` → `true`。
- **畫面**：情境 `levelup_ui` 看卡面標示，`sw_skills`／`mg_skills` 看 tooltip；新技能優先用單元測試。

**實作紀錄（WP6B.7 完成，後續工作包要知道的）**

- 新技能優先：`DraftPool.draw` 開頭多一段（`NEW_SKILL_PRIORITY`，鍵缺少或 false 時完全不經過，亂數用量和舊規則相同，凍結快照不變）。重抽全部走 `draw(exclude)`，同樣優先；重抽單張、放逐的補位（`replacement_pool`）照舊，所以**放逐新技能卡時補上的可能是強化卡**（即使還有其他新技能可學）。
- 技能標示：`SkillLabels`（`game/skills/skill_labels.gd`）組「類型・物理／吃 ATK・近戰・無屬性・單一目標」，翻譯鍵 `SKILL_CATEGORY_`／`SKILL_RANGE_`／`SKILL_ELEMENT_`／`SKILL_TARGET_`（schema 的每個 enum 值都有，`test_skill_labels` 檢查）。一行太長會在詞中間斷開，所以卡片與 tooltip 都分兩行：
  - 升級卡（`SkillLabels.card_text`，`card_texts[k]["traits"]`）：副標下面「物理／吃 ATK・光環」「火屬性・範圍內全部」，不含類型；強化卡的副標改成「類型・Lv.n → Lv.n+1」。
  - 卡片圖示從名稱上面（96）移到名稱左邊（52）讓出高度；道具、神祇卡共用這個版面。順帶解決了「說明三行時品質行超出卡框」（`levelup_ui/01b_cast_card`）。
  - tooltip（`SkillLabels.tooltip_lines`）：名稱下兩行「單體・物理／吃 ATK・近戰」「無屬性・單一目標」，普攻也有。
- tooltip 的截圖證據是 `levelup_ui/02_upgrades`（滑鼠停在技能列），`sw_skills`／`mg_skills` 沒有截 tooltip，沒有另加。
- 格式範例：`tests/fixtures/skill_examples/ex_sword_dance.json`、`ex_spell_blade.json`；`test_gate_schema.test_skill_examples_are_valid` 用技能的 schema 與跨欄位規則驗證。第 4 節說劍舞的標籤陣列「另外保留近戰」，但 `tags` 只能放 8 類類型（schema 的 enum），所以**沒有寫近戰**；`range_style: "aura"` 照第 4 節。劍舞的 `params.pulses` 只是格式示意，沒有行為腳本讀它。
- 卡池規則：`test_draft_priority`（新技能優先 7 項 + 8 類技能各抽 2000 次不出 `tags[skill_type]` 以外的詞條，每類都要真的抽到強化卡）。卡池本身不過濾詞條，合法性靠資料（`test_data_schema` 的 `_check_affix_pool`）。

#### WP6B.8 雙效神祇、藥水、經驗等級差

- **雙效神祇**：`kind: "fortune"`；每張卡是「神祇 + 兩個詞條 + 品質」，兩個詞條同時給；可以重複取得並累加；和轉化神祇、一般神祇共用 SX-07 的「只能一位」與「變換神祇」特權。寶箱卡池權重 `fortune_god_weight`（切成和一般神祇相同）。
- **藥水**：菁英、頭目、災主死亡時依 `potion_drops.chance` 掉一瓶（種類平均抽；災主戰期間的菁英不掉）；拾取物交給 `PickupManager`（磁鐵吸得到）；撿到立刻生效，`Modifier` 的來源是 BUFF，顯示在增益列（圖示、剩餘秒數）；同種再撿重新計時、不疊加；`diminish: true` 時數值先過 `by_source.potion`。
- **經驗等級差**：
  - 擊殺時算 `Curves.apply(exp_level, Base 等級 − 怪物等級)`，把「打折後的結算經驗」和局內經驗一起帶在魂晶上；魂晶合併時兩者分別相加。
  - 撿到時：局內經驗照舊 × (1 + 經驗加成)；結算經驗另外累計，`expedition.settlement_uses_xp_gain`（鍵缺少時 true = 舊行為；第 3 節第 18 項使用者決定現行資料用 false）決定要不要乘經驗加成。
  - 結算：Base／Job 照 `03-formulas.md` 第 21 節，用累計的結算經驗；結算畫面多一行「等級差：經驗 × n%」（n = 結算經驗 ÷ 未打折的經驗）。
- **現行資料切換**：`fortune_god_weight` → 1、藥水掉率 → 第 3 節第 15 項、`exp_level.enabled` → true；`settlement_uses_xp_gain` → false（第 3 節第 18 項，使用者 2026-11-28：經驗加成不加到結算）。
- **測試**：兩個詞條同時生效與累加；只能一位；藥水的掉落、計時、重新計時、`diminish`；經驗等級差錨點（+3 級 → 12.5%、+20 級 → 1%、怪物等級較高 → 100%）；魂晶合併後的結算經驗。
- **畫面**：情境 `gods_showcase`（神祇卡）、`blessings_ui` 或 `hud_full`（增益列的藥水）、`result_screen`（結算那一行）。
- **校正**：Base 1／8／15／25 的角色各跑 bot 一局，記錄結算經驗；數字留到 WP6B.11 校正。

**實作紀錄（WP6B.8 完成，後續工作包要知道的）**

- `battle.gd` 的掉落與拾取（碎銀、磁鐵、寶箱、裝備、寵物蛋、烤肉、回復祝福）搬到 `BattleLoot`（`game/arena/battle_loot.gd`，靜態），`battle.gd` 987 → 948 行。私有欄位改成公開：`type_rank_ids`、`type_card_monsters`、`type_levels`、`loot_rates`（碎銀與磁鐵機率、每筆碎銀、回復祝福間隔）、`periodic_heal_timer`。
- 雙效神祇：`DraftCard.Kind.GOD_FORTUNE`（加在 enum 最後）、`card.values`（`Array[float]`，資料 affixes 的順序）；`DraftPool.fortune_candidates`（權重 ≤ 0 時空的，不影響亂數）；`RunBlessings.add_fortune`，記在同一個 `RunBlessings`，所以 `GodSlot`、`BlessingBarHud`、`held_god` 不用改。卡面 `LevelUpPanel.describe_fortune`（`UI_GOD_FORTUNE`；拿過時每行「（合計 +x%）」，`ItemText.amount_text`）。試煉場不列雙效神祇（`proving_panel` 只列一般與轉化神祇）。
- 卡片名稱太長時縮字級（`LevelUpPanel._fit_font`，最小 22）；增益列格子寬 76 → 92（「洞察藥水」四個字放得下）。
- 藥水：`RunPotions`（`game/run/run_potions.gd`）、`Battle.potions`／`potion_rng`（`POTION_SEED_OFFSET` 70001，`reseed_combat` 會重設）；藥水表要呼叫端給（`battle.potions.setup(GameData.potions)`：`Arena`、`BotRun`）。只在 `loot_enabled` 時掉。`diminish` 在撿到時用 `ScaleCurves.source_affix("potion", stat, value)`（藥水不疊加，等於「來源內加總後過曲線」）；**沒有**把 BUFF 加進 `ScaleCurves.STAT_SOURCE_KINDS`（增益技能也用 BUFF）。`potion_drops` 多了 `capacity`、`attract_speed`、`attract_acceleration`（schema 已補；快照沒有 → 容量 0、機率 0）。
- 結算經驗：`PickupManager.extras`／`collected_extra`（`drop` 的第三個參數，負值 = 等於經驗）；`RunState.add_xp(amount, settlement, settlement_full)`、`settlement_xp`、`settlement_full_xp`、`settlement_ratio()`；`BattleLoot.level_factor`（`enabled` 由呼叫端判斷）、`BattleLoot.collect_xp`。`Arena.settle` 改傳 `settlement_xp`，`exp_level` 開啟時摘要多 `ResultPanel.KEY_LEVEL_RATIO`（`UI_RESULT_LEVEL_RATIO`）。`balance_matrix_run` 的報酬改用 `settlement_xp`（紀錄多一欄）。
- `expedition.settlement_uses_xp_gain`（`expeditions.json`）沒有 schema（這個檔不在 schema 閘門裡）。
- 情境：新增 `fortune_potions`；`expedition_flow` 的放棄那局改成給打 25% 的經驗（`07b_result_level_ratio`）；`gods_showcase` 的轉化神祇篩選改用 `is_transform`。
- 測試：`test_fortune_gods`、`test_run_potions`、`test_exp_level`；`test_gods` 的舊項目（權重 0 不出）搬進 `test_fortune_gods`。
- 校正數字（Base 1／8／15／25）在 `docs/reports/phase-06b-balance.md`：Base 15 在灰燼原野只拿到舊值的 2%，WP6B.11 決定要不要放寬。

### C. 測試

#### WP6B.9 驗收測試套件

`tests/fixtures/balance_anchors.json` 收錄 respones 第十節的錨點，GUT 與工作台（node）共用。新增 `tests/unit/test_balance_anchors.gd` 等：

1. **錨點**（誤差 ≤ 0.5%）：範圍 +133% → +112%；射程與移速 +133% → +80%；DEF 67 → 45.6%、DEF 20 → 20.0%；冷卻 100 → 50%、300 → 25%、99 AGI → 約 −40%；經驗 +3 級 → 12.5%、+20 級 → 1%、怪物等級較高 → 100%；發現率 +100% → 36.3／24.7／19.3／14.6～14.7／5.0～5.1%；承傷 55／52.3（±0.1）。
2. **邊界**：每條曲線與承傷輸入 0、負數、999999 不產生 NaN；冷卻 > 0；傷害 ≥ 1；每一項上限都夾得住；頭目掉落 1000 次 0 普通。
3. **連續性**：素質用測試參數（門檻 50、上限 150）測 49／50／51／100 的邊際增量（門檻前常數、門檻後嚴格遞減），現行資料另驗線性；範圍 69／70／71% 用現行資料。
4. **卡池**：8 類技能不出非法詞條；+投射物卡永遠普通 +1、卡片給的不超過 3；3 種藥水與 3 位雙效神祇疊加正確（藥水不疊同種、不同種相加；神祇兩個詞條累加）。

錨點用現行資料與明確參數各測一次（快照是舊設定，不拿快照測錨點）。

**實作紀錄（WP6B.9 完成）**

- `tests/fixtures/balance_anchors.json`：`curve_anchors`（曲線鍵、明確參數、輸入、精確期望值、respones 原文）、`agi_cooldown`、`damage_taken`、`discovery`（精確值 36.26／24.70／19.35／14.62／5.06，respones 的四捨五入值另列）、`boundaries`、`continuity`（範圍多測 0.72，才看得出門檻後「嚴格遞減」）、`coverage`（第十節各項由哪些測試負責）。工作台（WP6B.10）直接讀這個檔。
- `tests/unit/test_balance_anchors.gd`（16 項）：錨點各用明確參數與現行資料算一次；所有現行曲線（含 `by_source`）在 0、−1、±999999、±∞、NaN 都是有限數字；冷卻 0 < 冷卻 ≤ 基礎；承傷 256 種極端組合都 ≥ 1；上限表每個上界與實際路徑（迴避、爆擊、二重詠唱、減傷、貫穿、吸血）；頭目與災主各 1000 次（發現率 0 與極大）沒有普通；素質與範圍的連續性；現行資料的 +投射物卡（發現率極大仍普通 +1，剛好 3 張後不再出現）；3 種藥水 × 3 位雙效神祇的疊加。
- **現行資料那一半是規格鎖**：資料偏離 respones 就變紅（例外於「寫了現行數值的測試放快照」，同 `test_gate_formulas.test_spec_values_are_locked`）。驗證過：DEF 常數改 100、範圍門檻改 0.8、+投射物 `fixed_quality` 改 2，各自變紅。調參工作台匯出新的曲線時，若錨點本來就要變，改 fixture 並和使用者確認。
- 8 類技能的詞條、明確參數的數量上限、同種藥水不疊加，已有的測試涵蓋（見 `coverage`），沒有重寫。

### D. 工具

#### WP6B.10 調參工作台

`tools/balance_workbench.html`，不需後端，直接用瀏覽器開檔案。

- **分頁**：
  1. 互動曲線 6 子頁：冷卻、範圍・射程・移速、DEF、發現率（五階即時機率條）、經驗等級差、素質遞減。每頁有拖曳滑桿、虛線（未經曲線的對照）、即時公式、錨點標記（對錯燈號）。
  2. 承傷計算機：怪物打擊、護甲、減免%、DEF、迴避% 五條滑桿 → 每次命中、計入迴避的平均。
  3. 素質與跨職模擬器：職業、武器類別、六素質（配點 + 加成）→ ATK、MATK、急速與冷卻、迴避、爆擊、二重詠唱、最大 HP（`attributes.json` 的算式字串直接在 JS 求值）。
  4. 總覽（類維基）：上限表、8 類強化軸、五階品質倍率、藥水與神祇、技能清單（類型、物理／魔法、吃 ATK／MATK、屬性、目標規則）、怪物（等級、經驗）。
  5. 調參與匯出：每個面板旁可以改係數並重繪；「匯出」逐檔輸出。
- **載入**：`file://` 不能 `fetch`，所以 `tools/build_workbench.gd` 把現行資料寫成 `tools/workbench/wb_data.js`（用 `<script>` 載入，資料改了要重產）；頁面另有「讀取 data 資料夾」按鈕，用資料夾選取讀最新的 JSON。只用一般的 `<script>`（`file://` 不能載入 ES 模組）；不用外部函式庫。
- **匯出**：逐檔輸出，只替換改過的值，保留 tab 縮排、`_doc`、鍵的順序、單行陣列，不加 BOM；附變更清單；可以直接覆蓋回 `data/`。
- **公式一致性（和資料脫鉤）**：`wb_golden.js` 由 Godot 用**固定參數組**算出（每種曲線與模式 × 幾組參數 × 一排輸入，加上錨點），不取自任何一份資料。`build_workbench.gd --check` 只檢查這個檔是不是最新，`node tools/workbench/test_wb.js` 比對 JS 鏡像；兩者加進 `check.ps1`。改資料不會讓 `check.ps1` 變紅，改公式程式才會。頁面顯示一致性燈號。
- **驗證**：
  - 截圖：用 Windows 內建 Edge 的 headless 模式（`msedge --headless --screenshot`）拍每個分頁，用 Read 看。
  - 匯出：`test_wb.js` 測匯出函式——改一個值後輸出和原檔的差異只有那個值。
  - 拖滑桿的手感列入使用者試玩清單。若要自動化點擊（Playwright 等），先問使用者（要下載瀏覽器核心）。

**實作紀錄（WP6B.10 完成，後續工作包要知道的）**

- 檔案：`tools/balance_workbench.html`（版面與色彩）、`tools/workbench/wb_app.js`（頁面）、`wb_formulas.js`（公式鏡像：`Curves`、承傷、冷卻、`QualityModel`、`EffectiveAttributes`、`FormulaSet` 的 Expression 子集、`CharacterStats` 的角色數值）、`wb_json.js`（匯出的原文修補）、`test_wb.js`（node）；`wb_data.js`、`wb_golden.js` 由 `tools/build_workbench.gd` 產生。
- `wb_data.js`：`data/` 每個 JSON 的原文（不含翻譯表）、`docs/schema/` 原文、翻譯表的鍵值（顯示名稱）。**資料改了要重跑 `build_workbench.gd`**（不檢查是否最新；頁面也能按「讀取 data 資料夾」）。
- `wb_golden.js`：固定參數組（寫在 `build_workbench.gd`，不讀 `data/`）× 輸入，呼叫遊戲的函式算出；逐一走過 `Curves.TYPES`，**新增曲線種類卻沒加參數組會報錯**。錨點 fixture 一起包進來（頁面的錨點燈號讀這裡）。改了公式程式或錨點 fixture，`check.ps1` 的「工作台黃金向量」會紅，重跑 `build_workbench.gd` 再看 node 測試；node 紅就是 JS 鏡像要跟著改。
- Expression 的細節（黃金向量鎖住）：整數字面值相除是整數除法（`7 / 2` = 3）、`min`／`max`／`clamp` 回傳勝出的那個參數（型別跟著它）、`round` 0.5 遠離零、`%` 只能用在整數。品質權重是 `PackedFloat32Array`，JS 用 `Math.fround` 模擬。
- 匯出：只改已經存在的值（不新增鍵、不刪鍵）；曲線種類只能切到「參數都已在資料裡」的種類；數字原本寫成小數的維持小數（`80.0` → `90.0`）、`-0.0` 保留。滑桿範圍受 schema 的 `minimum`／`maximum` 限制，欄位旁顯示 schema 的 `description` 與 `x-impact`。下載逐檔；Edge／Chrome 另有「寫回 data 資料夾」（`showDirectoryPicker`）。
- 網址的 `#` 選分頁（`#curves/cooldown`、`scale`、`def`、`discovery`、`exp`、`attribute`、`#damage`、`#stats`、`#overview`、`#export`），`&demo=1` 預先放 4 個改動（截圖匯出頁用）、`&theme=light|dark` 強制明暗。截圖：`msedge --headless=new --screenshot=... --window-size=1400,1300 --virtual-time-budget=3000 "file:///…/balance_workbench.html#…"`（另給 `--user-data-dir` 免得動到使用者的設定）。
- 閘門：`.js`、`.html` 走 BOM 與禁用名稱閘門；註解閘門只查 `.gd`。

### E. 收尾

#### WP6B.11 文件與平衡回歸

- **調參指南**：`tools/gen_balance_guide.gd` 由 `docs/schema/` 與資料產生 `docs/BALANCE_GUIDE.md`（範圍見第 2 節的解讀）；`--check` 加進 `check.ps1`（schema 改了沒重產就失敗）。
- **文件**：`03-formulas.md` 新增「收益遞減曲線與上限」一節，更新第 4（冷卻）、7（迴避）、9（承傷）、12（貫穿）、13（品質）、14.2～14.3（神祇）、21（結算）節；`data/README.md`（新檔與新欄位、怎麼用工作台）；根目錄 `README.md` 過時的素質常數說明；追溯表。
- **順手修的文件落差**（檢視時發現）：`data/README.md` 說重複的神祇／道具 ID 會報錯（載入器沒檢查，補檢查或改文字）；`04-architecture.md` 說 GameData 會驗證資料（改成指向 schema 閘門）；`formulas.gd` 品質函式註解寫「draft 區段」（實際是 `quality`）；`draft_pool.gd` 關於魔力彈數量的過時註解；`tools/dump_game_data.gd` 漏了 `monster_abilities`。
- **重定基準**：`freeze_baseline.gd` 重凍，更新整合測試的期望值（每個改動列出前後數字）。
- **平衡回歸**：`balance_report`、平衡矩陣（六流派 × 兩地圖 × 三滑桿 × 三種子）、受影響的情境、`stress_600`（預設與 `--map=deeps`，各至少兩次，效能不得退步）。
- **校正**：怪物等級（Base 1／8／15／25 的結算經驗）、藥水掉率與數值、吸血額度對嗜血連斬與狂怒流的影響。
- **報告**：`docs/reports/phase-06b-balance.md`。

**實作紀錄（WP6B.11 完成，後續工作包要知道的）**

- 調參指南：`tools/gen_balance_guide.gd` 產生 `docs/BALANCE_GUIDE.md`，分三部分：有 schema 的平衡欄位（說明、單位、範圍、`x-impact`、規格；**不寫現行值**，現行值看工作台）、沒有 schema 的平衡區段（列欄位與型別）、資料檔索引。`--check=1` 在 `check.ps1`（「調參指南」那一步）：改了 schema 或新增資料檔沒重產就紅。
- schema 新增五個檔（`levels`、`director`、`refine`、`trader`、`privileges`）並加進閘門的 `CORE_FILES`。`director` 只有 `elites` 逐欄記載，其他區段是寬鬆物件（引擎類）。
- 資料唯一性 `tests/unit/test_data_unique.gd`：平衡區段跨檔唯一、各類 ID 同類唯一、技能 ID 唯一（`GameData` 載入時後讀的會蓋掉先讀的，不報錯）。
- 重定基準：快照現在是新規則。測試改法有兩種：**測舊行為的**明確帶舊參數（例如 `_make_battle_with_caps({"lifesteal_per_second": 0.0})`、`test_skill_scales.OLD_CURVES`、特權測試關掉新技能優先）；**測數值的**改成新規則的期望值。30 項的前後數字在 `phase-06b-balance.md`。
- 平衡矩陣的分片檔每次跑先刪掉（以前會接在上一次後面，合併時混進舊紀錄）。
- `quality_damage` 的程式路徑（舊的數量詞條附帶傷害）現在沒有資料用到了，可以刪；沒有刪（範圍外，記在 backlog）。

## 8. 規格修訂一覽

WP6B.0 已在 `01-spec.md` 加上新條目與修訂說明（標「WP6B.x 起生效」）；各工作包完成時把狀態改成已生效，並在追溯表（`06-acceptance.md` 第 5 節）更新。

| 條目 | 修訂 | 工作包 |
| --- | --- | --- |
| D-09、S1.5-05、S1.5-06 | 卡片 +投射物最多 3、永遠普通 +1；+目標、+脈衝最多 4；整數依品質（取代品質另給傷害） | 6B.6 |
| D-14 | 作廢：冷卻卡併入急速 | 6B.4 |
| S1.5-04 | 詞條表：數量拆成投射物、目標、脈衝；投射物技能有「目標」 | 6B.2、6B.6 |
| S1.5-07 | 每一發最多穿過 8 隻 | 6B.6 |
| SX-06 | 技能欄未滿時新技能優先 | 6B.7 |
| S1.7-01、S1.7-05 | 近戰／遠程依武器類別 | 6B.1 |
| S1.7-09、S1.7-10 | 迴避上限 50%；承傷四捨五入 | 6B.3 |
| S1.9-04 | 武器 ATK／MATK 依品質 ×1～1.2 | 6B.5 |
| 新增 D-18 | 階段 6B 插在 WP7.0 前；玩法凍結點延到 6B 結束 | 6B.0 |
| 新增 SX-25 | 收益遞減曲線與硬上限表（範圍、射程、移速、DEF 80、吸血每秒 3%、寶箱折扣 60% 登記） | 6B.1、6B.3、6B.4 |
| 新增 SX-26 | 素質有效點數（收益遞減機制，預設不遞減） | 6B.3 |
| 新增 SX-27 | 品質權重、發現率模型、強化倍率、傳說 dual、頭目排除低品質 | 6B.5 |
| 新增 SX-28 | 技能的顯性欄位與介面標示 | 6B.1、6B.7 |
| 新增 SX-29 | 投射物技能的「目標」詞條 | 6B.6 |
| 新增 SX-30 | 雙效神祇 | 6B.8 |
| 新增 SX-31 | 限時藥水 | 6B.8 |
| 新增 SX-32 | 怪物等級與結算的經驗等級差 | 6B.8 |
| 新增 SX-33 | 調參工作台與調參指南 | 6B.10、6B.11 |

## 9. 對後續工作包的修訂

**階段 7（美術 I）**

- WP7.0 的開工條件不變（第 47 項參考圖已處理），只是順延到 WP6B.11 之後。Tripo 改成 WP7.5 開工才訂閱（2026-11-28，D-29）。
- 2026-11-28 插入階段 6C（`phase-06c-review-fixes.md`，第 45、51 項審稿回覆的玩法修正）：**WP6B.10 做完先做 WP6C.1～6C.4，再做 WP6B.11**，讓重定基準與平衡回歸涵蓋 6C 的改動。
- 新的圖示需求（三種藥水、三位雙效神祇）在階段 8 的圖示清單補上。

**階段 9（交付）**

- 匯出時排除 `tools/`（含工作台）、`tests/`、`docs/schema/`。

## 10. 階段驗收清單

- [x] 所有曲線與上限在 `data/stats/curves.json`；`formulas.gd` 沒有平衡常數（WP6B.1）
- [x] 格式變更後整合測試數字一模一樣（WP6B.1、6B.2）
- [x] 承傷取整、DEF 80、迴避 50%、吸血額度、素質有效點數（WP6B.3）
- [x] 範圍 soft cap、射程與移速雙曲、冷卻卡併入急速（WP6B.4）
- [x] 品質權重、指數發現率、強化倍率與 dual、武器品質倍率、頭目排除普通（WP6B.5）
- [x] 數量卡上限、+投射物永遠普通 +1、整數依品質、「目標」、貫穿 8 隻（WP6B.6）
- [x] 新技能優先、技能標示（WP6B.7）
- [x] 雙效神祇、限時藥水、經驗等級差（WP6B.8）
- [x] respones 第十節全部通過（WP6B.9，`test_balance_anchors` 與 fixture 的 `coverage` 列的測試）
- [x] 工作台：6 個曲線子頁、承傷計算機、素質模擬器、總覽、匯出；公式一致性進 `check.ps1`（WP6B.10）
- [x] `BALANCE_GUIDE.md`、03-formulas、data/README、追溯表；重定基準；平衡回歸與 `stress_600` 沒有退步（WP6B.11；情境 45／45；`stress_600` 六次裡一次差 0.1 FPS 沒過最低門檻，沒有改執行期程式，判定雜訊，`phase-06b-balance.md`）

## 11. 使用者試玩清單

1. **工作台**：拖滑桿、改係數、匯出一個檔覆蓋回 `data/` 再進遊戲看變化；「讀取 data 資料夾」、下載、「寫回 data 資料夾」三個按鈕都沒有自動化驗證過（WP6B.10）。
2. **承傷**：取整後被一般怪打的感覺、迴避上限 50%（WP6B.3）。
3. **構築**：範圍與射程的遞減、冷卻卡併入急速、數量卡的上限、投射物技能的「目標」（WP6B.4、6B.6）。
4. **品質**：新的升級卡數值、傳說卡、裝備的品質分布、武器品質倍率（WP6B.5）。
5. **升級節奏**：新技能優先讓前幾級技能欄滿得更快（WP6B.7）。
6. **經濟**：雙效神祇、藥水的掉率與持續時間、結算畫面的等級差（WP6B.8）。
7. **吸血**：每秒 3% 的額度下，嗜血連斬與狂怒流還撐不撐得住（WP6B.3）。

## 12. 收尾

每個工作包結束時：驗證 → 更新規格（第 8 節）、追溯表與 STATUS → commit → 提醒 `/clear`。

WP6B.11 完成後，STATUS 的下一個工作包改回 WP7.0。
