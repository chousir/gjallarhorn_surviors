# 階段 6L：企劃同步與資料清倉

> 2026-12-08 建立（D-27）。來源：`docs/archive/response-2026-12-08.md`，內容是使用者的重規劃要求、範圍補充、問答與核准。
> 依據根目錄 6 份企劃：`MODIFY.md`（M-01～M-51）、`classes.md`、`equipment_cards_items.md`、`monster.md`、`story.md`、`talent_tree_preview.html`。
> 位置：WP6H.4 之後。順序是 **6L → 6M → 6N → 6O → 6P → 6K.1～6K.3 → 6H.5 …**（`00-master-plan.md` 第 5 節）。
> 本檔第 1～3 節是 6L～6P 共用的規則與對照表，其他規劃書會引用這裡。
> 標記同 `phase-06d-review-fixes.md`（【使用者】【解讀】【提案】【待決定】）。

## 前置條件

- 讀：
  - `MODIFY.md` 全文。
  - 本檔第 1～3 節。
  - `docs/STATUS.md`。
- 6L.3、6L.4 另外要讀：
  - `docs/dev-notes.md` 第 2 節（凍結快照）。
  - `core/save/save_migrator.gd`，照 `ROSTER_6J` 的寫法做。

## 1. 規格優先序與範圍（D-27）

### 優先序

1. 根目錄企劃
2. `docs/design`
3. `docs/plans`
4. `docs/backlog-v1.1.md`

衝突時以前面的為準。舊條文要明寫「廢止／取代」，不能留兩套規則。

### 範圍

**里程碑 A**（v1.0）：

- 地圖 1～2 與試煉場。
- 1 轉兩職業完整：M-01～M-20、M-28、M-37～M-40、M-51，以及 M-44 的 1 轉部分。
- 裝備經濟：M-25 只做到 +6、M-29～M-33、M-39，M-43 只做手續費。
- 成長：M-24、M-36 的地圖 1～2 部分；M-42 的機制。
- 地圖與事件：M-45～M-48。
- 2 轉只做介面（M-21、M-22 的資料，M-44 的介面），不能轉職。

**里程碑 B**：其餘全部，路線圖在 `00-master-plan.md` 第 5 節。

### 使用者 12-08 的決定

1. 頭目時間不動，事件照 M-47 自動平移。
2. 礦坑 GS 260 只當建議值。
3. 長矛、符文書刪除並退款。
4. 6K 核准。

核准時沒提到的四項照預設處理：

- `story.md`、`AGENTS.md` 是使用者的檔案，不動。
- 頭目體型只改外觀。
- 2 轉介面做完整預覽，但不能點。

## 2. 施工鐵則（6L～6P 共用）

1. **一個 WP 只換一種語意。** 同一個 WP 內要做完：
   - 改程式、改資料、改對應的文件段落。
   - 快照測試受影響時：重凍快照、更新期望值。
   - 刪掉相容分支。被 M-xx 取代的語意，一律不留「缺欄位照舊行為」。
2. **被取代的文件段落分兩步改。**
   - 6L.1、6L.2 先把舊條文刪掉，換成「新規則摘要＋權威出處＋負責 WP」，並註明「程式在該 WP 完成前仍是舊行為」。
   - 負責的 WP 再寫完整公式與測試向量。
3. **新系統不放進 `battle.gd`**（已經 987／1000 行）。比照 `battle_loot.gd`、`battle_draft.gd`，做成 helper。
4. **每個存檔遷移步驟都要：**
   - 能處理只有 `{"version": n}` 的檔。
   - 寫入 `SaveRepository.notices`（遊戲內看得到的通知）。
   - 有 legacy 夾具測試。
5. **工具同步。**
   - 改了資料：跑 `sync_strings`（它不會刪列，孤兒列要手動刪）、`gen_balance_guide`、`build_workbench`。
   - 改了公式：改 workbench 的 JS 與黃金向量，再跑 `node` 測試。
6. **bot 先學會新事件，再量數字。** 量頭目 HP、跑平衡矩陣之前，bot 要先會處理新事件。
7. **屬性對照照 M-26。**
   - `monster.md` 的「光」對 `holy`，亡靈與屍骸對 `demon`，蟲類對 `insect`。
   - 新的傷害路徑一律把屬性帶進 `HitLog.strike`，包括 DoT、碎裂波、反震、場地機關。
8. **main 在玩法凍結前不做階段 7 美術。** 美術需求只寫進規劃書；`phase07-pilot` 分支不動。

## 3. M-01～M-51 對照（6L.1 用它建 06 的對照表）

| M | 範圍 | WP | 主要接點（已查證） |
| --- | --- | --- | --- |
| 01 長矛 | A | 6L.3；點數 6M.4 補回 | `weapons.json:26-37,67`、`sw_spear_thrust.json`、天賦 3 節點、`classes/swordsman.json:22` |
| 02 符文書 | A | 6L.3；點數 6M.5 補回 | `weapons.json:50-61,69`、`mage.json:834`、`affixes.json:142` |
| 03 法杖持盾 | A | 6L.3 | `weapons.json:48`、`armor.json:43`；擋盾武器的 GS ×2 會跟著消失 |
| 04 五套裝備 | A 第 1 套；B 其餘 | 6N.4／B | 基底沒有套組欄位 |
| 05 普攻二詠 | A | 6M.1 | 只有 `SkillCaster._release` 會擲二重詠唱 |
| 06 兩個金框 | A | 6L.4 | `battle.gd:924-930`、`talent_runtime:22`、`pierce_ramp` |
| 07 挑釁 | A | 6M.4 | `sw_provoke.json` |
| 08～10 三位神祇 | A | 6L.4 | `gods.json`；`GodShield`、`GodRingWall`、`GodKillHeal` |
| 11 蘇爾特 | A | 6M.6 | `gods.json:13-27` |
| 12 維達 | A | 6M.6 | `gods.json:28-37`、`draft_pool.gd:513-519` |
| 13～20 神祇數值 | A | 6M.6 | `gods.json`；`god_shatter`、`god_chain` |
| 21 轉職與存檔 | A 欄位與介面；B 轉職 | 6P.1／B | `skill_caster.gd` 的 `MAX_SLOTS = 4` |
| 22 2 轉面板 | A 資料；B 套用 | 6P.1／B | — |
| 23 2 轉技能 | B | — | `params.pulses` 沒有任何行為會讀 |
| 24 等級與 Tier | A | 6N.4 | `expeditions.json` |
| 25 精煉階段 | A 到 +6；B 其餘 | 6N.1 | `refine.json`、`affixes.json` 的 `max_refine` |
| 26 屬性對照 | A | 6L.1、6M.3、6O.6 | `elements.json` |
| 27 固定職業套裝 | A 只改文件 | 6L.2 | main 沒有換裝；pilot 分支的 `pilot_avatar` 有 |
| 28 雙手劍 1.00 | A | 6L.3 | `weapons.json` |
| 29 精煉 100%、T2 限購 | A | 6N.1 | 行商沒有存任何狀態 |
| 30 橘裝 3 槽 | A | 6N.2 | `affixes.json:159` |
| 31 插卡 GS | A；精煉項也乘品質 | 6N.2 | `formulas.gd:288` |
| 32 災主不掉藥水與烤肉 | A | 6N.3 | `potions.json:10`、`loot.json:39` |
| 33 掉落外觀 | A 灰盒 | 6N.3 | `loot_view.gd` |
| 34 建議 GS、107 隻怪 | A 礦坑建議值；B 其餘 | 6N.2／B | 現在是硬門檻 150 |
| 35 2 轉流程 | B | — | 試煉場沒有勝負流程 |
| 36 結算經驗 | A；2 轉 Job 曲線在 B | 6N.4 | `curves.json:12`、`levels.json` |
| 37 4 系 DoT | A；另 3 張卡在 B | 6M.2、6M.3 | `enemy_statuses.gd`（3 槽、不疊層） |
| 38 一般神祇雙效 | A | 6M.6 | `draft_pool.gd:190-208` |
| 39 印記 | A | 6N.3 | `trader.json` |
| 40 詠唱時間 | A 1 轉；B 2 轉 | 6M.4、6M.5 | 法師技能檔 |
| 41 7 隻寵物 | B | — | — |
| 42 兩階段特權 | A 機制；B 其餘成就 | 6N.5 | `privileges.json`、`achievements.json` |
| 43 碎銀出口 | A 手續費；B 盲盒 | 6N.1／B | `refine.json` |
| 44 50 點與介面 | A 1 轉＋介面；B 2 轉重做 | 6L.3、6L.4、6M.4、6M.5、6P.1、6P.2 | `test_talent_data` 沒有總點數閘門 |
| 45 體型與超速 | A | 6O.1 | 最快 4.2 m/s；只有 `radius`、`height` |
| 46 場地互動物件 | A | 6O.5～6O.7 | 全部新寫 |
| 47 事件重做 | A | 6O.2～6O.4 | `game/enemies/event_director.gd`（6J.5 的舊版） |
| 48 灰泥亡語 | A | 6O.1 | 現在只有 `burning_remains` |
| 49 自動詠唱 | B；A 只預留普攻二詠的標記 | 6M.1／B | — |
| 50 2 轉平衡 | B | — | — |
| 51 溢位爆傷與 1 轉重調 | A | 6M.1、6M.4、6M.5 | 爆擊率在 `damage_calculator` 封頂 1.0 |

MODIFY 的「現況」欄有幾處和程式不符，以程式為準：

- **M-47**：EventDirector 已經有 6J.5 的舊版，所以這次是改寫。
- **M-34**：礦坑門檻實際是 150。
- **M-29**：+5／+6 成功率實際是 60%／50%。
- **M-31**：GS 現行算式是 10×T×品質＋2×精煉；新算式是精煉項也乘品質。

## 4. 工作包

### WP6L.1 設計文件同步 I（規格、命名、驗收、天賦、寵物）

**01-spec**

- 決策表：
  - 寫入 D-26（6K 核准）、D-27（企劃重編）、D-28（固定職業套裝）。
  - D-17 標「廢止（D-28 取代）」。
  - D-04 改寫：v1.0 是里程碑 A。
- 被取代的 S／SX 條文：改成「新規則摘要＋出處＋負責 WP」。
- 要改寫的既有 SX：
  - SX-08：前圖通關＋建議 GS，不鎖。
  - SX-10、11、15、20、22、32、42。
  - SX-22 要寫清楚界線：「地圖危險不傷怪」只適用 MapHazards，場地互動機關是敵我雙效。
- 新規格從 SX-44 起：
  - DoT 疊層。
  - 溢位爆傷與普攻二詠。
  - 場地互動物件。
  - 金袋侏儒。
  - 2 轉介面。
  - 掉落外觀。
  - 怪物體型與亡語。

**02-naming**

- 新增「已廢止 ID」表。
- 新增 ID：
  - 4 階礦。沿用 ID 的只改顯示名；新 ID 寫進表內。
  - 地圖 1～2 的互動物件。
  - `evt_greed_gnome`。
  - 凍傷。
  - 盧恩劍士、世界樹大賢者，以及 2 轉的 6 條分支名。
- 「玩家外觀部件（D-17）」那節改成固定職業套裝。

**06-acceptance**

- §4 改成里程碑 A 的交付標準。
- §5 中受影響的列改成「修訂中（M-xx → WP）」。
- 新增「M-01～M-51 對照表」：以本檔第 3 節為準，狀態分「未開始／已實作／已驗證／延後 B」。

**07-talents**

- R4、R5、R8 改寫：長矛、符文書已刪；法杖也能持盾；改了天賦配置就要重置並通知。
- 節點表改成指向 `classes.md` 第 4 節與 `talent_tree_preview.html` 的 DATA。

**09-pets**：A 有 4 隻；B 再加 7 隻，見 `equipment_cards_items.md` §3.3C。

**新閘門**：`MODIFY.md` 的每個 M-xx，在 06 的對照表裡都要有一列且有狀態。可以放在 `doc_checks.gd` 旁邊。

**驗收**

- `test_gate_docs`、`test_gate_data_rules` 與新閘門全過。
- 用舊規則關鍵字搜 `docs/design`（01、02、06、07、09），只出現在已廢止表或修訂紀錄裡。

### WP6L.2 設計文件同步 II（公式、架構、美術、後段規劃書）

- **03-formulas、04-architecture**：舊條文刪掉，改成新規則摘要＋出處＋負責 WP。數值與測試向量由負責實作的 WP 寫。
- **05、08、`10-agy-props-addendum.md`**：
  - D-17 的段落改成固定職業套裝（M-27）：創角只能染色，3D 外觀只換武器、盾、頭飾（後續）、頭髮。
  - 掉落物：9 種裝備模型＋1 個卡片模型，依品質發光（M-33）。
  - 體型照 M-45。
  - 新物件：地圖 1～2 的機關與可破壞物、金袋侏儒、傳送門、火盆菁英的火冠。
- **phase-07、08、09**：修訂工作包，內容照 `00-master-plan.md` 第 5 節「現有規劃書的修訂」。
- **驗收**：在 `docs/design` 搜舊規則關鍵字，只出現在已廢止表或修訂紀錄裡。
- **收尾要提醒使用者**：把新的 `10-agy-props-addendum.md` 複製到 AGY 工作區。

### WP6L.3 武器清理、三道新閘門、存檔 v4

**資料**

- M-01：刪 `eq_war_spear`、`weapon_classes.spear`、`sw_spear_thrust.json`，以及劍士職業檔 `pre_talent_unlocked_skills` 裡的那一項。
- 劍士天賦：刪 `tal_sw_long_haft`、`tal_sw_spear_thrust`、`tal_sw_thrust_study`。武器分支暫時剩 43 點，6M.4 補回。
- M-02：刪 `eq_rune_book`、`weapon_classes.rune_book`、`tal_mg_rune_way`，以及 `affixes.json:142` 裡的 `rune_book`。奧術分支暫時剩 46 點。
- M-03：
  - 法杖拿掉 `blocks_shield`。
  - 鳶盾改成兩職業都能穿：`armor.json` 的 `class` 與 `weapons.schema` 都要配合。
  - 字串「換成單手劍才能裝」改成不限職業的說法。
  - 連帶：法杖不再有武器 GS ×2。legacy 夾具的法杖 104 → 52，法師新手 40 → 30。
- M-28：雙手劍間隔 1.25 → 1.00。

**新閘門**

- 已廢止 ID：清單在 `tools/gates/retired_ids.txt`。
  - 掃描：data、core、game、ui、meta、autoload、autotest、tests、tools。
  - 豁免：遷移表、`tests/fixtures/legacy_*`、`docs/archive`、`docs/reports`、根目錄企劃、02 的已廢止表、規劃書。
- CSV 孤兒鍵：`sync_strings` 不會刪列，`test_gate_strings` 也抓不到沒人用的鍵。
- `build_workbench --check=1` 也要比對 `wb_data.js`，目前只比對黃金向量。改完把 CLAUDE.md 那句改回來。

**帳號存檔 v4**（12-08 決定：刪除＋退款）

- 長矛、符文書刪除，鑲在上面的卡片退回收藏。
- 遷移器自帶凍結表：記錄兩個已刪基底的參數（含 `blocks_shield`），比照 `ROSTER_6J`。這時 `weapons.json` 已經沒有這兩個基底，所以不能讀現行資料。
- 依物品存的階級、品質、精煉算出賣價，補碎銀與印記。
- 正在裝備的，換回該職業的起始武器（沿用精煉毀裝時的做法）。
- 通知用寫死的名稱。

**角色存檔 v2**

- 新增 `talent_layout`（天賦配置版本）。版本不符就清空天賦、退回點數，不收碎銀，並跳通知。
- 這一包本身就刪了 4 個節點。沒有這一步的話，`sanitize` 會整份清空，只發 `push_warning`，玩家看不到。

**測試、工具、夾具**

- 要刪或改的測試：
  - [L]：draft_pool、gear_lines、line_of_sight、start_skill、talent_data（`WEAPONS`）、gear_item、gear_drops、legacy_gear_compat、data_schema_gear。
  - [S]：sw_skills、talent_battle、gear_loadout、formulas_stats、talent_mage、mg_skills、gear。
  - 情境：`sw_skills`、`talent_mage`（內含 `tr()` 鍵）。
- 工具：`balance_profiles` 與它在夾具裡的副本，把長矛、符文書換掉；重產 `BALANCE_GUIDE`（它還列著 `sw_spear_thrust.json`）與 workbench。
- 新夾具 `tests/fixtures/legacy_rework/`：帳號 v3（長矛、符文書、舊礦、特權等級、已領成就）＋角色 v1（天賦含已刪節點）。

**驗收**

- 閘門全過。
- 夾具的遷移測試釘住退還的碎銀、印記、卡片數。
- 重凍快照：會一併帶進已經漂移的 7 個檔，記進 `dev-notes` 第 2 節。
- 情境：`sw_skills`、`talent_mage`、裝備頁（法師持盾）。

### WP6L.4 金框與神祇清理

**金框**（M-06）

- 刪 `tal_sw_blade_dance`：連同 `battle.gd:924-927` 的寫死判斷。
- 刪 `tal_mg_arcane_torrent`：連同 `KEYSTONE_TORRENT`、`basic_attack` 與 `projectile_manager` 的 `pierce_ramp` 管線。
- `KEYSTONES` 允許清單跟著改。
- `balance_profiles` 的 `sw_fury`、`mg_arcane` 改用 `blood_rage`、`overload`。

**神祇**（M-08～10）

- 刪 `god_magni`、`god_muspel`、`god_freyja`，以及 `GodShield`、`GodRingWall`（含 `fire_wall_behavior` 的引用）、`GodKillHeal`。
- `sw_endure`、`mg_fire_wall`、`mg_chain_lightning` 的 `god` 改成空字串。
- `gods.schema` 的 effect 列舉刪掉這三種。

**保留的部分**

- 通用護盾管線：`RunState.shield`、`absorb`、HUD。2 轉會用到，補單元測試。
- 天賦配置版本 +1，沿用 6L.3 的重置與通知。

**測試**

- `test_gods`：計數改成劍士 6、法師 6、轉化 12、全部 21。
- 要改的：gods_defense、dodge_invulnerable:270、god_pool、talent_battle、talent_mage、balance_profiles。
- 情境：gods_showcase、privileges_ui、stress_600:79、talent_*。

**驗收**：重凍快照；情境 gods_showcase、天賦頁。

## 5. 本階段的新閘門

| 閘門 | WP |
| --- | --- |
| 每個 M-xx 在 06 的對照表有狀態 | 6L.1 |
| 已廢止 ID | 6L.3 |
| CSV 孤兒鍵 | 6L.3 |
| `build_workbench --check` 比對 `wb_data.js` | 6L.3 |

## 6. 存檔遷移總表（6L～6P）

| 步驟 | WP | 內容 | 通知 |
| --- | --- | --- | --- |
| 帳號 v3→v4 | 6L.3 | 長矛、符文書刪除並退款（見上） | 「已移除，退還 X 碎銀、Y 印記、Z 張卡片」 |
| 角色 v1→v2 | 6L.3 | 新增 `talent_layout`；之後 6L.4、6M.4、6M.5、6P.1 只調高版本號 | 「天賦已重置，點數已退回」 |
| 帳號 v4→v5 | 6M.3 | 熔爐監工卡從護甲改到飾品：鑲錯部位的卡退回收藏（`CardSockets.return_misplaced`） | 無 |
| 帳號 v5→v6 | 6N.1 | 沼鐵 → T1、星隕鐵 → T2、符文鋼錠照原價（250）退碎銀；行商每日紀錄是新欄位 | 「礦石已換算」 |
| 帳號 v6→v7 | 6N.2 | 橘裝的空插槽補到 3 個（凍結常數 `CARD_SLOTS_6N`，只補不減） | 無 |
| 帳號 v7→v8 | 6N.5 | 特權歸零；傳頌點依紀錄照新成就表重算 | 「特權已重置，傳頌點已重算」 |
| 新欄位，不升版 | 6O.4、6P.1 | 局外碎銀寫進 `silver`；`job_tier`、`talents_t2` | — |

不追溯（12-08）：既有的 T3～T4 裝備與 +7～+10 精煉照舊保留。

## 7. 階段驗收清單

- [x] 設計文件 01、02、06、07、09 同步；M-xx 對照表的閘門上線（WP6L.1）
- [x] 03、04、05、08、10 與 phase-07～09 同步（WP6L.2）
- [x] 長矛、符文書、法杖持盾、雙手劍；三道閘門；存檔 v4 與天賦版本（WP6L.3）
- [x] 兩個金框、三位神祇（WP6L.4）
- [x] `stress_600` 兩張圖各跑 2 次；`check.ps1` 全綠（`docs/reports/phase-06l-cleanup.md`；深淵第 1 次有一幀 35 ms，補跑第 3 次）

## 8. 使用者試玩清單

1. 讀舊存檔：長矛、符文書的退款通知、天賦重置的通知看不看得懂。
2. 法師裝盾：裝備頁的顯示與戰備值。
3. 雙手劍 1.00 秒的手感。

## 9. 收尾

每個工作包：驗證 → 追溯表與 STATUS → commit → 提醒 `/clear`。WP6L.4 做完，STATUS 的下一個改成 WP6M.1。
