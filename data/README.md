# 資料檔說明

遊戲的所有數值、清單、機率都在這個目錄。改這裡的 JSON 就能調整遊戲，不用改程式。
載入程式是 `core/data/data_loader.gd`，遊戲裡用 `GameData`（`autoload/game_data.gd`）取用。

## 合併規則（先看這段）

- **同一個目錄的檔會合併**：例如 `monsters/` 底下每個檔的 `mobs` 接成同一張怪物表。檔名只是分類，遊戲不認檔名（技能與地圖例外：一檔一筆，ID 要和檔名一樣）。
- **`balance` 物件**：放「平衡區段」（全域參數）。每個檔都可以有 `balance`，載入時全部合成一份，程式用 `GameData.get_balance_section("區段名")` 讀。**同一個區段名只能出現在一個檔**，重複會報錯。
- **ID 不能重複**：怪物、技能、地圖、神祇、道具……的 `id` 重複會報錯（`push_error`，測試會失敗）。
- **`name`、`desc`**：中文名稱與說明。遊戲執行時讀的是翻譯表 `strings/zh_TW.csv`，所以**改了 `name` 或 `desc` 要跑 `sync_strings`**（見最後一節），測試會檢查兩邊一致。
- **`order`**：職業檔的排列順序（選角畫面由小到大）。
- **數字**：JSON 讀回來一律是浮點數；整數欄位（等級、數量）寫整數即可。
- 以 `_doc` 開頭的鍵是說明文字，程式不讀。

## 目錄與檔案

| 檔案 | 內容 |
| --- | --- |
| `monsters/<地圖>.json` | 怪物：`mobs`（一般怪）、`minibosses`（頭目）、`bosses`（災主）。`test.json` 是測試地圖用的怪 |
| `world/maps/<地圖 ID>.json` | 地圖：`monsters`（出哪些一般怪）、`bosses`（頭目與災主的出場時間）、`waves`（波次表）、`layout`（地形版面） |
| `world/director.json` | 生成：`spawner`、`director`（同場上限、開場緩衝）、`events`（圍城、菁英小隊、防守）、`elites`、`difficulty`（難度滑桿的倍率範圍） |
| `world/expeditions.json` | 遠征的地圖清單（順序、建議等級、解鎖條件、掉落的裝備階級）；`balance.expedition` |
| `world/hub.json` | 主城版面與 NPC |
| `classes/<職業>.json` | 職業：`class`（基礎生命、防禦、初始素質、初始裝備、預設武器、普攻、天賦前可用的技能）與 `passives`（普攻的被動，例如橫掃的扇形角度 `arc_deg`） |
| `classes/player.json` | `balance.player`：移動速度、碰撞半徑、轉身速度（兩職業共用） |
| `skills/<職業>/<技能 ID>.json` | 技能：倍率 `base_multiplier`、冷卻 `base_cooldown`、詠唱 `base_cast`、射程 `range`、數量、詞條池 `affix_pool` 等 |
| `talents/<職業>.json` | 天賦樹：`branches`（分支）、`nodes`（節點：位置、上限、前置、`effects`） |
| `talents/rules.json` | 天賦的共用規則（點數、列解鎖門檻） |
| `stats/attributes.json` | `balance.attributes`（素質點數的花費、每級點數、上限）、`balance.combat_stats`（爆傷基礎、閃避上限、DEX 的攻速、防禦常數） |
| `stats/combat.json` | `balance.combat`、`cooldown_points`（冷卻縮減的點數換算）、`statuses`（持續傷害間隔、擊退） |
| `stats/quality.json` | `balance.quality`：品質機率（普通～傳說的權重與發現率的位移）。**升級卡與裝備掉落共用** |
| `draft/level_up.json` | 升級卡：`tags`（每種技能標籤允許的詞條）、`behaviors`（技能行為的清單）、`affixes`（技能強化詞條的數值範圍）、`balance.draft`（一次幾張卡） |
| `draft/run_items.json` | 寶箱道具（靈藥、祝福、料理）；`balance.run_items`、`chest_price`、`chests` |
| `draft/gods.json` | 神祇（轉化與祝福）；`balance.gods` |
| `draft/privileges.json` | `balance.privileges`：重抽、放逐、專注等特權的次數 |
| `equipment/weapons.json` | 武器基底；`balance.weapon_classes`（武器類別的攻擊間隔等） |
| `equipment/armor.json` | 防具基底（頭、身、盾……） |
| `equipment/affixes.json` | 裝備詞綴：`quality_structure`（各品質幾條詞綴）、`affixes`；`balance.gear`（戰備值、插槽、精煉加成） |
| `cards/<地圖>.json` | 魔物卡片：`cards`（`id` = `card_` + 怪物 ID，`effects` 是加成） |
| `cards/rules.json` | `families`（怪物種族）、`rank_targets`（「對某種怪的傷害」可指定的階級） |
| `economy/loot.json` | `balance.loot`（掉落率、掉落上限）、`silver`、`magnet`、`meat`、`pickups` |
| `economy/trader.json` | `balance.trader`：行商的收購價 |
| `economy/refine.json` | 礦石 `ores`；`balance.refine`（精煉成功率與費用） |
| `progression/levels.json` | `balance.run_level`（本局等級的經驗曲線）、`character_level`（Base／Job 經驗曲線、結算比例） |
| `progression/achievements.json` | 成就 |
| `pets.json` | 寵物、配件、進化、寵物蛋的來源（`rules` 是親密度與花費） |
| `engine/*.json` | 不影響平衡的引擎參數：鏡頭 `camera`、怪群 `crowd`、投射物與傷害數字 `effects`、小地圖與時段天氣 `hud`、存檔與設定 `system`、創角外觀 `appearance` |
| `strings/zh_TW.csv` | 所有顯示文字（翻譯表） |

### 只影響測試地圖的欄位

以下欄位目前只在沒有波次表的地圖（`map_test_arena`，情境測試用）作用；正式地圖的出怪由 `world/maps/` 的 `waves` 與 `world/director.json` 的 `director` 決定：

- `world/director.json` 的 `spawner.max_alive`、`spawner.base_rate`、`spawner.rate_growth_per_minute`；
- `elites.first_time`、`elites.interval`、`elites.interval_jitter`；
- 怪物的 `spawn_weight`。

## 常見的修改

**某隻怪的血量**：`monsters/<地圖>.json` 找到那隻怪的 `id`（或 `name`），改 `max_hp`。同一筆還有移動速度 `move_speed`、接觸傷害 `contact_damage`、經驗 `xp`。頭目與災主的招式在 `attacks`。

**某張卡加 STR**：`cards/<地圖>.json` 找到 `card_<怪物 ID>`，改 `effects` 裡 `{"stat": "str", "value": 3}` 的 `value`；要多加一項就在 `effects` 多放一筆。`stat` 可用的值是 `core/stats/stat_ids.gd` 的數值 ID（`str`、`agi`、`vit`、`int`、`dex`、`luk`、`hp_pct`、`armor`、`damage_vs:<種族>`……）。

**某個素質的加成**（例如 1 點 STR 加多少 ATK）：目前寫在 `core/formulas.gd` 開頭的常數（`MELEE_ATK_PER_STR` 等，規格書定的值，對照 `docs/design/03-formulas.md`）。WP6A.5 會把素質公式搬進 `stats/attributes.json`。素質點數的花費與上限在 `stats/attributes.json` 的 `balance.attributes`。

## 怎麼新增

**一隻怪**

1. 在 `monsters/<地圖>.json` 對應的組（`mobs`／`minibosses`／`bosses`）加一筆。`id` 前綴：一般怪 `mob_`、頭目 `mini_`、災主 `boss_`。欄位照同組的其他怪抄，`family` 要在 `cards/rules.json` 的 `families` 裡。
2. 讓它出場：一般怪加進 `world/maps/<地圖>.json` 的 `monsters` 與 `waves`；頭目與災主加進 `bosses`（含出場時間）。
3. 每隻怪（`mob_test_*` 除外）都要一張卡：在 `cards/<地圖>.json` 加 `card_<怪物 ID>`。

**一張卡**：在 `cards/<地圖>.json` 的 `cards` 加 `{"id": "card_<怪物 ID>", "effects": [{"stat": "…", "value": …}]}`。卡片的名稱跟著怪物的名稱。

**一件裝備（基底）**：在 `equipment/weapons.json` 或 `armor.json` 的 `bases` 加一筆，`id` 前綴 `eq_`。`slot` 是部位，`class` 空字串 = 兩職業都能用，`min`／`max` 是 Tier 1 的數值範圍（更高 Tier 依 `balance.gear` 成長）。武器另外要 `weapon_class`（`balance.weapon_classes` 的鍵）。

**一個技能**：照 `.claude/skills/add-skill` 的檢查表。資料放 `skills/<職業>/<技能 ID>.json`（前綴 劍士 `sw_`、魔法師 `mg_`），行為要有程式實作；只改數值不必動程式。

## 改完之後

```powershell
# 1. 改了任何 name 或 desc：同步到翻譯表（只改有變的那幾行）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/sync_strings.gd
#    只檢查不改檔：在最後加 -- --check

# 2. 全部檢查（格式、資料結構、測試、規範閘門）
.\tools\check.ps1
```

`tests/unit/test_data_schema.gd` 等資料閘門檢查的是**現行資料**：必要欄位、ID 唯一、交叉引用（例如怪物的種族、地圖列的怪物都要存在）、數值範圍合理（例如職業的預設素質要買得起、精煉成功率越高級越低）。只改數值通常不會讓測試變紅；變紅代表資料缺東西、引用錯了，或數值彼此矛盾。

用數值驗證機制與平衡的測試在**凍結的快照** `tests/fixtures/data_baseline/` 上跑，不受你改數值影響。想知道改動對平衡的影響，跑平衡報告：

```powershell
# 兩職業、預設難度、固定種子跑 bot，寫到 docs/reports/balance-latest.md
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_report.gd
```

快照只在刻意重定基準時用 `tools/freeze_baseline.gd` 重新產生（改了資料格式，或決定新的數值就是新的基準）。
