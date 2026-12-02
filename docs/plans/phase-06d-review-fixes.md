# 階段 6D：第 58 項審稿回覆的修正

> 2026-11-30 建立。來源是使用者的審稿回覆（`docs/archive/response-2026-11-30.md`）與同日三輪問答。
> 這個階段排在 **WP6B.11 之後、WP7.0 之前**，是 6D～6I 的第一段（順序與理由見 `00-master-plan.md`）。九個工作包彼此獨立，都是資料或小範圍程式的修正。
> - 標【使用者】：回覆或問答裡明確指定的。
> - 標【解讀】：回覆的字面有歧義，我採用的讀法；不對請在該工作包開工前說。
> - 標【提案】：我補的細節與數值，沒有回覆就照做，數值都在資料檔。
> - 標【待決定】：有預設值、列在 STATUS 第 58 項，開工前沒回覆就照預設。
>
> 這份規劃書寫給「沒看過那次對話」的人照做。

## 前置條件

- WP6B.11 與階段 6C 做完（已完成）。
- 讀：`03-formulas.md` 第 13 節（品質與發現率）、第 14 節（神祇的卡池權重）、第 15 節（掉落）、第 22 節（寵物）、第 24 節（雙效神祇）；`09-pets.md` P2、2.1、第 3、4 節；`01-spec.md` 的 SX-04、SX-07、SX-15、SX-30；`06-acceptance.md` 第 1 節（完成定義）。
- 開工前看 STATUS 第 58 項有沒有回覆（6D 的寵物蛋對應、寵物效果、裝備掉率、卡片的發現率上限、怒吼 30 秒、註解規範的範圍）。

## 1. 回覆原文與對應

| 回覆 | 處理 |
| --- | --- |
| 規範 1「可以做成程式閘門的規則，請做成程式閘門」 | CLAUDE.md（建立本規劃的 commit）、WP6D.8；6D～6I 每份規劃書都有「本階段的新閘門」一節 |
| 規範 2「註解不用太多，也不要預測性質的註解」 | CLAUDE.md（同上）、WP6D.8 |
| 戰鬥 1「同性質道具只會出現一種，例如增加屬性的，選擇 STR 後，就只會出現 STR 這個道具」 | WP6D.1（問答：是新規則） |
| 戰鬥 2「幾乎每個寶箱都有神祇…5 種（1 神祇＋4 道具）應該要平均獲得」 | WP6D.1 |
| 戰鬥 3「打災主時小怪不用全部清場，只是不生成而已」 | WP6D.2 |
| 戰鬥 4「掉寶率有點高…2 顆蛋、2 紫裝、1 藍裝、3 白裝、3 卡片」 | WP6D.3 |
| 灰燼原野 4、礦坑 1、其他 2「選 1 隻頭目掉 1 顆蛋，災主掉 1 顆，掉落率再低」「其他設計的蛋先留著寫問號」 | WP6D.3 |
| 其他 4「卡片掉落率好高，請調降，卡片都在 0.01%，發現率可以讓其增加」 | WP6D.3 |
| 其他 5「幼狼根本沒傷害，寵物先都以輔助為主」 | WP6D.4 |
| 天賦 1「狂怒戰吼 CD 太短，再加長」 | WP6D.5 |
| 其他 1「重置天賦或素質時，按一下請跳出確定或取消的選項」 | WP6D.5 |
| 其他 3「頭目跟災主要不要發紅光，比較好分辨出來」 | WP6D.6 |
| 礦坑 3「災主扇形追蹤的躲不過，請不要追蹤，2 階段放得太快，應該要連續但不用多，衝刺也可以連續」 | WP6D.7（急修）；頭目全面重做在 6H |
| 其他 6「頭目都被我秒殺」、怪物 4「參考黑帝斯…連續技…預讀動作…AI BOT 走位測試」 | 6H |
| 其他 7、8（滾輪縮放、右鍵拖曳旋轉） | 6E |
| 天賦 2、怪物 1～3（屬性與種族標籤、相剋 ±50%） | 6F |
| 裝備 1、2（隨機附加能力） | 6G |
| 灰燼原野 1～3、礦坑 2（障礙物、水坑、濃霧、軌道）與「3D 幸存者」一節 | 6I；評估在 `docs/reports/3d-terrain-evaluation.md` |
| STATUS 待審稿「沒回覆到的照舊」 | 55 留著；56 照做；57 三題維持現值（建立本規劃的 commit 更新 STATUS） |

### 1.1 問答決定（2026-11-30）

| 題目 | 決定 |
| --- | --- |
| 同性質道具 | 新規則：同一組持有一件後，同組其他道具不再出現 |
| 寶箱神祇頻率 | 所有神祇類卡合計權重 = 一件道具；每箱最多一張 |
| 災主戰 | 不清場；沿用「同時最多 10 隻，少於 10 隻才補」 |
| 卡片機率 | 一般與菁英 0.01%、頭目 0.5%、災主 1%，發現率再加成。**知情選定**：滿難度通關一局約擊殺 13,200 隻一般怪（WP6B.11 矩陣的通關局），每局仍約 2.7 張，和現在差不多；預設難度約 0.4 張（現在 0.76） |
| 難度放大掉落 | 不改（敵人數量 ×3 照樣放大掉落） |
| 寵物蛋的「問號」 | 還沒取得的寵物，蛋的來源顯示「？？？」，打倒過那隻來源怪後才顯示 |

## 2. 工作包

### WP6D.1 寶箱卡池：同性質道具、神祇頻率

**同性質道具**【使用者】＋分組【提案】：

1. `data/draft/run_items.json` 每件道具加 `group`（先補 `docs/schema/`）：
   - `attribute`：六道料理 `dish_str`～`dish_luk`【使用者的例子】
   - `damage`：`elx_damage`、`bls_damage`（都加 `damage_bonus`）【擴充】
   - `area`：`elx_area`、`bls_area`（`area_bonus`）【擴充】
   - `cast`：`elx_cast`、`bls_cast`（`cast_speed`）【擴充】
   - 其餘 14 件各自一組（組名 = 道具 ID）
2. `core/draft/draft_pool.gd` 的 `item_candidates`：持有某組的任一件後，同組其他道具不再當「新道具」出現；已持有那件的升級卡照出。
3. 道具欄滿 4 格後只剩已持有道具的規則不變（`run_items.slots`）。

**神祇頻率**【使用者】：

1. 拿掉三個舊權重：`data/draft/gods.json` 的 `balance.gods.card_weight`（2.0，轉化神祇）、`blessing_weight`（1.0，一般神祇），以及 `data/draft/level_up.json` 的 `fortune_god_weight`（1.0，雙效神祇）；`game/arena/battle.gd` 752～757 行把它們讀進 `DraftContext`。換成（放在 `balance.gods`）：
   - `chest_weight_total` 1.0：一張寶箱卡抽到「神祇類」的總權重，等於一件道具的權重。先平均分給這一刻可出的神祇（轉化、一般、雙效；選定前是所有合規的神祇，選定後只有自己那位的精煉或升級），再平均分給該神祇的詞條版本。
   - `max_per_chest` 1：同一個寶箱的三張卡最多一張神祇類；抽到第二張時重抽（重抽只在道具池裡）。
2. SX-07（每局一位神祇）、`max_refine` 10 不變。
3. 預期（固定種子一萬次模擬，寫進測試）：選定神祇前約 11% 的寶箱有神祇卡（26 件道具對上神祇合計 1.0）；選定後、道具欄滿 4 格時 60%（5 種選 3 張，每種被看到的機率相同）。現在：選定前約 64～77%（26 件道具對上轉化神祇每位 2.0、一般神祇 5、雙效神祇 3；轉化神祇要學會對應的技能才出現，依學會 1～4 個而變），選定轉化神祇且道具欄滿後 80%（4 件道具對上精煉卡 2.0）。

**本包的新閘門**：
- 每件道具都有 `group`，而且是合法字串。
- 兩件道具加同一個數值（`stat`）就必須同組（擋住日後新增道具忘了分組）。

**改的檔**：`run_items.json`、`gods.json`、`level_up.json`、對應 schema、`draft_pool.gd`、`draft_context.gd`、`battle.gd`；`03-formulas.md` 第 14 節（神祇的卡池權重）與第 24 節（雙效神祇）；規格 SX-07、SX-15、SX-30 修訂；`tools/workbench/` 若有讀這些鍵要同步、重產 `wb_data.js`；重產 `BALANCE_GUIDE.md`。

**凍結快照**：`tests/fixtures/data_baseline/` 是舊鍵名；照 WP6C.1 的作法只手改這幾個鍵（舊權重換成新鍵、值照新規則），不重產整份快照。測舊行為的測試明確帶舊參數。

**驗收**：
- `test_draft_pool`：組別過濾、升級卡照出、每箱最多一張神祇卡、權重分配（選定前與選定後）。
- 頻率測試：固定種子一萬次，兩種情境的比例在目標 ±3%。
- 情境 `chest_ui` 截圖：寶箱三選一。

```powershell
.\tools\run_tests.ps1 -Select draft
.\tools\run_scenario.ps1 chest_ui
.\tools\check.ps1
```

**實作紀錄**（2026-12-02）：
- 新鍵在 `gods.json` 的 `balance.gods`：`chest_weight_total` 1.0、`max_per_chest` 1。`chest_weight_total` 直接和道具權重相比（不乘 `item_weight`）；專注的神祇在分到的權重上再 ×3（所以專注時神祇合計會超過 1）；合計 0 時神祇卡不進卡池。`DraftContext` 的 `god_weight`、`blessing_weight`、`fortune_weight` 換成 `god_chest_total`、`god_max_per_chest`；`DraftPool.god_share` 數這一刻可出的神祇（三類合計），三個 `*_candidates` 都用它，所以單獨呼叫也是新權重。
- 每箱上限管三條路：`draw_items`（抽滿後卡池拿掉神祇卡，分布等同「重抽只在道具池」）、`replacement_pool` 的寶箱分支（畫面上其他卡已有神祇卡時只換道具；同一位一般神祇的重抽不受影響）、`DraftActions.reroll_all` 的補位（新抽的已有神祇卡時不用原本的神祇卡補）。
- 組別沒寫時自成一組（`DraftPool.item_group`）。凍結快照的 `run_items.json` 也加了 `group`、`gods.json` 與 `level_up.json` 換成新鍵（照 WP6C.1 只手改這幾個鍵）；快照上的 bot 與平衡測試照樣全過，沒有改預期值。
- 頻率實測（`test_draft_pool.test_chest_god_frequency`，固定種子一萬次）：選定前 11.1%（劍士 26 件道具，期望 3／27）、轉化神祇滿欄 60.6%、一般神祇滿欄 59.7%（期望 60%）。
- 閘門 `tests/gates/test_gate_data_rules.gd`（檢查邏輯 `data_rules.gd`，6D 之後的資料跨欄位規則也放這裡）：每件道具有合法的 `group`、加同一個 `stat` 的道具必須同組。`run_items.schema.json` 的 `group` 是必要欄位（樣式 `^[a-z][a-z0-9_]*$`）。
- 同組規則寫成 S1.6-02 的修訂（SX-34～39 已被 6E～6G 預留）。
- 改到的測試：`test_god_blessings`（總權重 36 → 27、每位 1／9、滿欄時有神祇卡的比例改成 60% ± 3%、道具卡的重抽在畫面已有神祇卡時只換道具、新增重抽全部的補位）、`test_fortune_gods`（權重 0 的測試改成合計 0 不出任何神祇卡）。
- 情境：`gods_showcase` 原本要一個寶箱同時出提爾與維達兩張，改成先用卡池確認兩位都在、再放逐維達讓寶箱出提爾那一張；`fortune_potions` 自然抽卡的次數 60 → 200（雙效神祇在每箱只剩幾個百分點）。`blessings_ui` 與 `fortune_potions` 的寶箱截圖是情境手動指定三張神祇卡來展示卡面，不是抽出來的。

### WP6D.2 災主戰不清場

**改動**【使用者】：

1. `game/enemies/calamity_phase.gd` 的 `begin()`：刪掉「只留最近 10 隻、其餘瞬間消失」，連同 `culled` 計數與它的 log、測試斷言。
2. `room()` 不變：災主與它的召喚不算，同時最多 `data/world/director.json` 的 `calamity.max_alive`（10）隻，少於 10 隻才補，補的 70% 是菁英。登場時場上還有很多怪，就自然不生。
3. 【提案】災主戰期間：畫面外的一般怪照舊回收（搬到玩家附近，維持壓力）；圍攻潮、菁英小隊、定點防守照舊停止；菁英掉碎銀不掉寶箱的規則不變。
4. STATUS 未決事項「災主戰的清場是瞬間消失」刪除。

**驗收**：`test_bosses`（災主戰的部分：登場前後隻數不減、少於 10 隻才補）；情境 `calamity_phase` 截圖（登場那一刻原本的怪還在）。災主戰變難，WP6D.9 的矩陣會看到。

**實作紀錄**（2026-12-02）：
- `CalamityPhase.begin(calamity)` 只標記進入災主戰、記下災主（給 `room()` 扣召喚物）；拿掉清場、`culled` 與它的參數。`room()`、`SpawnDirector._spawn_normal`（`room <= 0` 不生）沒改，所以超過上限時自然不補。回收（`EnemySpawner`）本來就不看災主戰，照舊。
- 測試放在原本測災主戰的 `test_monster_growth`（不是 `test_bosses`）：`test_calamity_keeps_existing_and_refills_below_cap` 取代舊的清場測試——12 隻一般怪 + 頭目在災主登場後全部留著、超過上限 5 秒內不補、打倒 10 隻後補到上限且不超過。少於上限用 `room()` 判斷（災主 5 秒內會召喚，召喚物不算在上限內）。
- 情境 `calamity_phase` 改成 9 項：登場前後隻數（實測 180 → 180，該幀擊殺 0）、原本的怪超過上限、超過上限的 3 秒內沒有補怪（留 3 隻餘裕給同一幀先打倒再補的情況）、清掉一般怪（186 隻）後 10 秒內一直不超過 10 隻、補回菁英 9／一般 1。

### WP6D.3 掉落重整：裝備、卡片、寵物蛋

**為什麼使用者那局掉這麼多**（寫進報告）：滿難度的敵人數量 ×3，通關一局約擊殺 13,200 隻一般怪、73～87 隻菁英（WP6B.11 矩陣滑桿 1.0 的通關局；預設難度約 3,800 隻），再乘戰利品加成 +100%（每個滑桿 +20%）。用現行機率算，滿難度通關每局約 6.4 件裝備、2.6 張卡片。寵物蛋現在每隻寵物在兩張圖各有一隻頭目級來源（25%）和一種一般怪來源（0.05%），一張圖合計四個頭目級、四種一般怪來源；滿難度一局擊殺上萬隻，掉 1～2 顆很常見。這和使用者看到的一致。

**卡片**【使用者】：

1. `data/economy/loot.json` 的 `card_chance`：一般 0.00005 → 0.0001、菁英 0.003 → 0.0001、頭目 0.05 → 0.005、災主 0.2 → 0.01。一般怪其實是**調高一倍**（照使用者「都在 0.01%」；第 1.1 節的知情選定），總量靠菁英、頭目、災主大幅調降。
2. **發現率提高卡片機率**【使用者】（新公式，`core/gear/gear_drops.gd`）：

   `卡片機率 = 階級機率 × (1 + 戰利品加成) × (1 + min(發現率, caps.card_discovery))`

   這裡的發現率是角色的發現率（裝備、寵物、局內道具），不含滑桿的戰利品加成（前一個括號已經乘過）。【提案】上限 `card_discovery` 1.0（最多兩倍），放在 `data/stats/curves.json` 的 `caps`。發現率原本只影響品質（`03-formulas.md` 第 13 節），這是新增的第二個作用；`03-formulas.md` 第 15 節補公式與測試向量，工作台同步。
3. 每局期望（預設／滿難度通關，發現率 0）：約 0.42／2.7 張；發現率到上限時加倍，滿難度通關約 5.4 張（比使用者那局的 3 張多）。要壓低就調低 `card_discovery`，例如 0.5 → 約 4 張。

**裝備**【提案】（使用者說「掉寶率有點高」，沒給數字）：

1. `gear_chance`：一般 0.0001 → 0.00005、菁英 0.01 → 0.005、頭目 0.15 → 0.10、災主 1.0 不變。
2. 每局期望：預設約 1.9 件（現在 2.5）、滿難度通關約 3.9 件（現在 6.4）。
3. `03-formulas.md` 第 15 節的校正目標（預設難度通關 2.5～3 件、0.6～0.9 張）改成新的期望值，並寫明這次調降的理由。

**寵物蛋**【使用者】每張地圖只有一隻頭目＋災主掉、機率再低：

1. `data/pets.json` 的 `egg_sources` 改成每張地圖兩個來源，【提案】對應（四隻寵物剛好各一個）：

   | 寵物 | 現在的來源（頭目級 25%；一般怪 0.05%） | 改成 | 地圖 | 理由 |
   | --- | --- | --- | --- | --- |
   | 幼渡鴉 | 渡鴉女巫、墮落鍛造師；食腐渡鴉、礦坑蝙蝠 | 渡鴉女巫（10:00） | 灰燼原野 | 女巫帶渡鴉 |
   | 幼狼 | 霜鬃、法夫尼爾之影；灰燼狼、幽影屍鬼 | 霜鬃・巨狼之裔（災主） | 灰燼原野 | 狼 |
   | 小山羊 | 巨牙野豬王、熔爐監工；荒原野豬、岩甲蟲 | 墮落鍛造師（10:00） | 廢棄礦坑 | 矮人鍛造與雷神的山羊 |
   | 松鼠信使 | 雙頭沼巨魔、符文魔像；枯木樹精、礦脈蠕蟲 | 法夫尼爾之影（災主） | 廢棄礦坑 | 世界樹的松鼠為巨龍傳話 |

2. 機率【提案】0.25 → 0.10；一般怪來源全部刪除。蛋不吃戰利品加成與發現率（現在就不吃，`game/run/pet_eggs.gd`）。
3. 已擁有不再掉、同一局同種最多一顆的規則不變（`09-pets.md` P2）。
4. **「？？？」**【使用者】：馴獸師與角色面板寵物頁，對還沒取得的寵物，蛋的來源寫「？？？」；打倒過那隻來源怪一次後才顯示名稱與地圖。
   - 「打倒過」沿用成就已有的紀錄：帳號檔 `records` 的 `slain:<怪物 ID>`（`meta/skald/achievements.gd` 的 `record_expedition`，遠征結算時依 `RunState.slain` 寫入）。不加新欄位、存檔版本不動。
   - 紀錄在**結算**時才寫入，所以這一局打倒來源怪，回主城後才顯示（寫進說明文字）。

**報告工具**：`tools/balance_report.gd` 的掉落模擬加「滿難度」一列（擊殺數用矩陣滑桿 1.0 通關局的平均）與寵物蛋，報告直接寫每局期望。

**本包的新閘門**：
- 每張正式地圖（`map_ashen_marches`、`map_nidavellir_deeps`）的蛋來源恰好兩個：一隻頭目＋該圖災主，沒有一般怪或菁英。
- 每隻寵物恰好一個來源。
- 新增 `pets.schema.json`（蛋來源的怪物 ID 必須存在、機率在 0～1）；`loot.schema.json` 已有，確認 `card_chance`、`gear_chance` 有 0～1 的範圍限制，沒有就補。

**改的檔**：`loot.json`、`pets.json`、`curves.json`、schema、`gear_drops.gd`、`pet_eggs.gd`、`ui/hub/beastmaster_panel.gd`、角色面板寵物頁、字串；`09-pets.md` 2.1 重寫、第 4.1、4.2 節加「？？？」；`03-formulas.md` 第 15、22 節；工作台。

**驗收**：`test_gear_drops`（卡片的發現率加成與上限）、`test_pets`（蛋的新來源、一般怪不掉；沒有 `slain:` 紀錄時顯示「？？？」）；情境 `deeps_pet_egg` 改成法夫尼爾之影的來源（機率換成 1）；馴獸師畫面截圖（「？？？」與打倒後顯示）。

**實作紀錄**（2026-12-02）：
- 機率照規劃（`loot.json`）；`loot.schema.json` 的 `rank_chances` 本來就有 0～1，不用補。卡片公式是 `Formulas.card_drop_chance(階級機率, 戰利品加成, 發現率, 上限)`（第 15 節，8 個測試向量）；`GearDrops.card_chance(rank, discovery = 0)`、`roll_kill` 把角色的發現率傳進去；上限放在 `GearDrops.card_discovery_cap`（建構式不變，`Arena.make_gear_drops` 從 `StatCaps.CARD_DISCOVERY` 設），0 = 不設上限，同其他 caps。凍結快照的 `curves.json` 也加了 `card_discovery` 1.0（新鍵照新規則）；快照的掉落機率不動（值的改變不進快照）。
- 寵物蛋：`pets.json` 每隻一個來源、0.1；新 schema `pets.schema.json` 照**現在的**效果欄位寫（撲咬、雷擊在 WP6D.4 才拿掉）。跨欄位規則 `DataRules.egg_source_problems`：每隻寵物一個來源、來源必須是某張正式地圖的頭目或災主（同時擋掉不存在的 ID 與一般怪、菁英）、每張地圖恰好一隻頭目＋災主；正式地圖與頭目取自 `MapCatalog.bosses`（`GameData.map_monsters` 在地圖沒有 `monsters` 鍵時回傳全部怪物，不能用）。
- 「？？？」：`PetKeeper.source_known(account, 怪物 ID)` 只讀 `records`（不像 `Achievements.records()` 會建立空字典）；`PetText.source_text(keeper, 寵物, account)` 把沒打倒過的來源換成 `UI_PET_EGG_SOURCE_UNKNOWN`、不寫地圖，再加一行 `UI_PET_EGG_SOURCE_HINT`（結算後回主城才顯示）。角色面板寵物頁只列擁有的寵物、不寫來源，所以只有馴獸師要改（`09-pets.md` 4.2 寫明）。
- 報告：`tools/balance_report_run.gd` 的掉落模擬多兩列「預設（矩陣）」3,800／70／4／1 與「滿難度」13,200／80／4／1（戰利品 +100%），加寵物蛋表。未練角色的 bot 六局都沒活到最後（改動前也是），所以「預設」那列沒有樣本，固定組成那列才是比較用的。實測（1000 局）：預設 1.97 件、0.40 張；滿難度 3.86 件、2.78 張。
- 工作台：`wb_formulas.js` 的 `cardDropChance`、黃金向量 `card_drop` 135 組（node 測試與頁面的一致性燈號都比對）；「發現率」頁加卡片掉落表與 `caps.card_discovery` 欄位（Edge headless 截圖看過）。
- 情境：`deeps_pet_egg` 先用現行資料打死熔爐監工（不掉），再把礦坑來源換成 100% 打死法夫尼爾之影（直接放進怪物陣列、沒有頭目控制，所以不會通關）→ 松鼠信使之蛋（17 項）；`pet_ui` 03 是「？？？」、加 `slain:mini_raven_witch` 後 03b 寫渡鴉女巫（灰燼原野）（45 項）；`loot_drops` 照舊通過。
- 變數名 `drops` 撞到禁用名稱閘門，改叫 `table`。

### WP6D.4 寵物改成輔助

**改動**【使用者】寵物先都以輔助為主（「增加素質點或爆擊率這類型也可以」）＋數值【提案】：

| 寵物 | 原本 | 改成 |
| --- | --- | --- |
| 幼狼 基本效果 | 每 2 秒撲咬，ATK × 30～60% | **爆擊率 +2／3／4／5%**（進化 × 1.5） |
| 幼狼 配件「獸骨項圈」 | 撲咬附帶緩速（進化：凍結） | **爆擊傷害 +5%（進化後 +10%）** |
| 小山羊 配件「雷紋鞍袋」 | 每 8 秒雷擊 MATK × 40% | **VIT +3（進化後 +5）** |
| 幼渡鴉、松鼠信使、小山羊基本效果 | — | 不變 |

1. `data/pets.json` 改效果；進化名稱與外觀不變（「霜牙狼」「雷蹄山羊」）。
2. `game/run/pet_companion.gd` 刪掉撲咬、雷擊的程式與傷害來源 `pet_wolf`、`pet_goat`（傷害排行一併清掉）；效果種類只剩 `stat` 與 `sweep`。
3. 跟隨的灰盒演出保留；撲咬、雷擊的演出刪除。

**本包的新閘門**：寵物的每個效果（基本、配件、進化）的種類都在允許清單（`stat`、`sweep`），而且 `stat` 不能是傷害類（`skill_damage:*`、`damage_bonus` 等）——擋住日後又把寵物做成輸出。

**改的檔**：`pets.json`、`pet_companion.gd`、字串；`09-pets.md` 第 3 節與設計意圖那段；`03-formulas.md` 第 22 節。

**驗收**：`test_pets`；情境 `pet_follow` 截圖（幼狼跟隨、角色面板數值多了爆擊率）。

**實作紀錄**（2026-12-02）：
- 資料照規劃：幼狼 `crit_bonus` 0.02～0.05、獸骨項圈 `crit_damage_bonus` 0.05／0.10、雷紋鞍袋 `vit` 3／5（都是 `stat`，開局由 `Arena.apply_pet` 以 FLAT 加進角色）。schema 的 `kind` 只剩 `stat`、`sweep`，撲咬與雷擊的參數欄位刪掉。凍結快照 `pets.json` 只手改這兩隻的效果（舊的蛋來源照舊），因為程式已不支援 `bite`、`thunder`。
- `PetCompanion` 只剩跟隨與飛一圈；`PetKeeper` 的 `EFFECT_BITE`、`EFFECT_BITE_STATUS`、`EFFECT_THUNDER` 刪除；字串 `SKILL_PET_WOLF_NAME`、`SKILL_PET_GOAT_NAME`（傷害排行）、`PET_WOLF_ACCESSORY_EVOLVED` 刪除。`PetText` 的配件說明多一個 `{points}`（素質點數；`{value}` 會 × 100），沒人用的佔位拿掉。
- 閘門 `DataRules.pet_effect_problems`（`test_gate_data_rules.test_pet_effects` 與自測）：種類只能 `stat`、`sweep`；`stat` 必須是 `StatIds` 的常數，而且不是 `damage_bonus`、`physical_damage_bonus`、`magical_damage_bonus`、`dot_bonus`、`equipment_atk`、`equipment_matk`，也不以 `skill_damage:`、`damage_vs:`、`damage_vs_status:` 開頭。爆擊率與爆擊傷害是回覆裡同意的輔助，不擋。
- 「角色面板數值多了爆擊率」：原本 `CharacterSheet.stats_of` 不含寵物（小山羊的 HP +6% 也沒顯示）。只在角色面板狀態頁的衍生數值加上出戰寵物的數值類效果（`CharacterPanel._derived_stats`），`stats_of` 的其他呼叫端不變；說明文字 `UI_CHARPANEL_DERIVED_NOTE` 補「出戰的寵物」。驗收放在 `pet_ui`（已經在角色面板選幼狼出戰）：06 狀態頁出戰前後的爆擊率、爆擊傷害不同；`pet_follow` 改帶幼狼（遠征中爆擊率 +5%、身邊三隻怪 3 秒沒有寵物傷害），蛋改成小山羊之蛋（已有的寵物不掉蛋）。
- 情境前要先匯入（`--import` 或 `check.ps1`）：翻譯表沒重新匯入時馴獸師仍顯示舊句子。`pet_ui` 加了效果全文與「沒有未填的 `{` 佔位」兩項檢查。

### WP6D.5 狂戰怒吼冷卻、重置確認

**狂戰怒吼**【使用者】冷卻再加長：`data/skills/swordsman/sw_berserk_roar.json` 的 `base_cooldown` 16 → **30**【提案】（持續 6 秒不變；基本覆蓋率 37.5% → 20%，天賦「戰吼回響」滿 2 級 26%）。說明文字、`07-talents.md` 的節點說明若寫了秒數一併改。

**重置確認**【使用者】按一下就跳出確定／取消：

1. 素質重置**已經有**確認視窗（`ui/character/attribute_reset_dialog.gd` 的 `AttributeResetDialog`，由 `character_panel.gd` 的 `reset_dialog` 開；字串 `UI_ATTR_RESET_TITLE`、`BODY`、`CANCEL`、`OK`），不用改行為。
2. 天賦重置（`ui/character/talent_page.gd`）現在是「再按一次」的兩段按鈕（`reset_armed`、`UI_TALENT_RESET_CONFIRM`）：改成和素質重置相同的確認視窗。
   - 把 `AttributeResetDialog` 一般化成共用的確認視窗（標題、內文、花費由呼叫端給），兩邊都用；內容寫花費（100 碎銀）與持有碎銀，碎銀不夠時「確定」不能按。
   - 刪掉 `reset_armed` 與 `UI_TALENT_RESET_CONFIRM`。
3. 【擴充】盤點其他不可逆操作有沒有確認：賣裝備、賣卡、拆卡、刪除角色、精煉（+5 起會失敗）、寵物進化（不可逆；現在也是「再按一次」，`beastmaster_panel.gd` 的 `confirming_evolve`）。缺確認的、或用「再按一次」的，都改成同一個確認視窗；結果寫在本包的實作紀錄。

**驗收**：新測試 `test_reset_confirm`（按一下只開視窗、取消不扣碎銀、確定才重置）；情境 `talent_swordsman` 截圖確認視窗；盤點清單。

**實作紀錄**（2026-12-02）：
- 狂戰怒吼 `base_cooldown` 16 → 30；說明文字與 `07-talents.md` 都沒寫秒數，不用改。凍結快照只手改這個鍵（`sw_berserk_roar.json`）；改完全套測試 1091／1092 過（唯一失敗是當時還沒加字串的新檔），平衡測試不受影響。重產 `wb_data.js`。
- `AttributeResetDialog` 一般化成 `ConfirmDialog`（`ui/common/confirm_dialog.gd`）：`open(標題, 內文, 確定按鈕文字, 確定時呼叫的 Callable, 能不能按)`，按確定先關視窗再呼叫；取消字串共用 `UI_CONFIRM_CANCEL`（取代 `UI_ATTR_RESET_CANCEL`）。角色面板只有一個視窗（`reset_dialog`），素質重置與天賦頁（`TalentPage.confirm_dialog`）共用；天賦頁是捲動容器裡的 `VBoxContainer`，自己掛全畫面的子節點會被排版，所以由面板提供。天賦頁沒有指定視窗時（單獨測試這一頁）直接重置。
- 能不能按由呼叫端給（碎銀或印記 ≥ 花費）；「重置」按鈕本身在碎銀不夠時已停用，所以實際上視窗打開時都能按。
- 盤點：

| 操作 | 原本 | 處理 |
| --- | --- | --- |
| 天賦重置 | 再按一次 | 改成確認視窗 |
| 寵物進化 | 再按一次（`confirming_evolve`） | 改成確認視窗（內文：進化後的名稱、花費與持有印記） |
| 放棄遠征（暫停選單） | 再按一次（`PauseMenu.confirming`） | 改成確認視窗（不在規劃的清單裡，同屬「再按一次」）；Esc 只關視窗，重新打開選單時不殘留 |
| 素質重置 | 確認視窗 | 換成共用視窗，行為不變 |
| 賣裝備、賣卡（行商） | 確認視窗（`TraderPanel` 的 `confirm_layer`） | 不改 |
| 精煉 +5 起（鐵匠） | 確認視窗（`SmithPanel` 的 `confirm_layer`） | 不改；+1～+4 不會失敗，直接精煉 |
| 刪除角色 | 確認視窗（`CharacterSelect` 的 `confirm_panel`） | 不改 |
| 拆卡（裝備頁卸下卡片） | 沒有確認 | 不加：卡片回到收藏，可以再鑲，不是不可逆 |

- 刪掉 `reset_armed`、`confirming_evolve`、`PauseMenu.confirming` 與字串 `UI_TALENT_RESET_CONFIRM`、`UI_PET_EVOLVE_CONFIRM`、`UI_PET_EVOLVE_CONFIRM_NOTE`、`UI_PAUSE_ABANDON_CONFIRM`。行商、鐵匠、刪除角色的視窗各自一份，沒有換成共用視窗（行為已符合，換了只是搬程式）。
- 測試：`test_reset_confirm` 5 項；情境 `talent_swordsman`（04 改成確認視窗，加取消與 Esc）、`pet_ui`（新截圖 `04a_evolve_confirm`）、`result_screen`（`02_abandon_confirm`，加取消與 Esc）、`character_panel` 重跑通過，四張確認視窗的截圖都看過；`talent_swordsman`、`pet_ui` 另以 `--scale=canvas_items`（1600×900）跑過，視窗完整置中（放棄遠征、素質重置的視窗沒在 1600×900 看過）。

### WP6D.6 頭目與災主的紅色外框

**改動**【使用者提問「要不要發紅光」】＋做法【提案】：

1. 沿用菁英的外框（`game/enemies/enemy_elite_outline.gdshader`，沿法線放大、只畫背面）：
   - 頭目：紅色外框。
   - 災主：深紅、較粗，慢速脈動（亮度在 0.7～1.0 之間，週期 1.5 秒）。
   - 顏色、寬度、脈動放 `data/engine/appearance.json`（先補 schema）。
2. `game/enemies/enemy_view.gd` 的 `_add_type` 依階級掛外框材質（現在只有菁英掛）。
3. **出招預備時外框變亮**（給 6H 的「預讀」用）：預備狀態用現有的狀態旗標欄位（custom data 的 y，`OFFSET_STATUS`，`EnemyStatuses.FLAG_*` 的位元組合）多加一個位元；外框 shader 讀它變亮。custom data 的 w 繼續留給階段 7 的 VAT。
4. 確認紅色外框和地面預警（紅色系）分得開：預警是地面上的半透明填色，外框是立在身上的實色；顏色若太近，外框改偏洋紅。截圖比較後在實作紀錄寫結論。
5. `05-art-direction.md` 的灰盒色碼表更新（「真模型保留外框層」已寫在 `phase-07-art-3d.md` 的 2026-11-30 修訂紀錄）。

**驗收**：情境 `boss_fight`（或灰燼原野頭目情境）截圖：頭目外框、預備時變亮；`stress_600` 不退步（外框只多幾個實例）。

**實作紀錄（2026-12-02）**：
- shader 改名 `game/enemies/enemy_outline.gdshader`（菁英、頭目、災主共用）；參數在 `appearance.json` 的 `enemy_outline`：`ranks.<階級>` 的 `color`、`width`、`pulse_min`、`pulse_period`，以及共用的 `windup_color`、`windup_mix`、`windup_width_scale`。補了整份 `appearance.schema.json`，調參指南把它從「其他區段」移到第 1 節。
- 預備的位元是 `EnemyView.FLAG_WINDUP`（512），不放進 `EnemyStatuses.flags`（那邊每步重算會清掉），在 `EnemyView.sync` 寫 custom.y 時才合併。頭目與災主看 `BossController.state == STATE_WINDUP`（`EnemyView.director` 由 Arena 設定），菁英看 `abilities.casts[i].active`；只有掛外框的種類才查。預備期間包含重擊的補圓與多波彈幕的後幾波（整個 `STATE_WINDUP`）。
- 顏色結論（截圖比較 `boss_fight`、`deeps_boss`）：預警是地上半透明的紅橘（`ThreatView.AREA_COLOR`）或元素色，外框是身上的實色圈。頭目 `f0143c` 本來就偏洋紅，和紅橘、火焰橘分得開；災主原本試 `a8001e`，站在紅色預警上時太接近，改成 `9c0040`（偏洋紅）。預備時往淡粉白 `fff0f0` 混 55%、寬度 ×1.35，和平常的紅框一眼可分，也不會和紅色預警混。
- 情境 `boss_fight`／`deeps_boss`：第一隻與災主登場後、出招前多截一張 `x0_<id>_outline`；每張預備中的截圖檢查旗標。6H 要看「預讀」時直接用這個旗標。
- `stress_600`（測試地圖沒有菁英與頭目，只多了每隻怪一個「有沒有外框」的判斷）：怪物顯示 0.296／0.297 ms、GPU 2.19／2.21 ms、最低 FPS 60.9／55.1，在 6C 的基準範圍內（`phase-06c-perf.md`）。
- 未驗證：脈動的動態（截圖只有一格；參數在 `test_enemy_view`）、正常遊玩（1600×900、`canvas_items`）的辨識度。

### WP6D.7 礦坑災主的急修

**改動**【使用者】扇形不要追蹤；第二階段放太快，要連續但不用多；衝刺也可以連續。數值【提案】：

1. `data/monsters/nidavellir_deeps.json` 的 `boss_fafnir_shade`：
   - 兩階段的扇形 `track` 0.4 → **0**（預警出現時就鎖定方向）。
   - 第二階段 `tempo` 0.85 → **1.0**。
   - 第二階段扇形連發 `combo.repeat` 3 → **2**、`interval` 0.5 → **1.0** 秒。
   - 衝撞 `line_charge` 改成連 **2** 次、間隔 **0.6** 秒（第二階段；每次重新瞄準，預警各自完整顯示）。
2. 【解讀】「不要追蹤」套用到**所有扇形**：霜鬃的扇形 `track` 0.3 也改 0。衝撞的追蹤（巨牙野豬王、巨型岩蟲 0.3）留給 6H 的公平性閘門判斷。
3. 這只是急修；兩隻災主的招式在 6H 全面重做。

**本包的新閘門**：所有怪物的 `cone` 招式（含各階段）`track` 必須是 0 或不寫。

**驗收**：`test_boss_moves`、`test_deeps_abilities`；情境 `deeps_boss` 截圖第二階段的連發。

**實作紀錄**（2026-12-02）：
- 資料照上面的數值改；扇形的 `track` 直接拿掉（不寫 = 0）。衝撞的連發用現有的 `combo`（每段重新瞄準、預警完整），不用新程式；間隔 0.6 秒長於衝刺 0.5 秒，第二段不會在衝刺途中開始。凍結快照的兩個怪物檔照 WP6C.1 只手改這幾個鍵。
- 閘門 `test_gate_data_rules.test_cone_track`（檢查邏輯 `data_rules.cone_track_problems`）：每隻怪物的招式表、各階段與技能庫的預設值，`cone` 的 `track` 都是 0 或不寫；自測 `test_self_check_cone_track`。
- 新增 `test_boss_ai.test_combo_segments_keep_full_windup`：連招每一段的預警都是完整的 windup，兩段相隔 windup + interval。

### WP6D.8 規範落地：閘門與註解

**CLAUDE.md**（建立本規劃的 commit 已寫入「程式慣例」）：
- 能機器檢查的規則一律做成 `tests/gates` 閘門。
- 註解只寫必要的，不寫預測性註解。

**擴充註解閘門**【使用者】不要預測性質的註解：

1. 現有閘門：`tests/gates/test_gate_comments.gd`，禁用字樣在 `tests/gates/comment_checks.gd` 的 `BANNED_PATTERN`（推算、估計、預估、預計、大概、大約、約為、「約＋數字」、實測、`WP\d`）。**擴充這個樣式，不另寫閘門。**
2. 候選字樣：之後會、之後再、以後、將來、先不、暫時、暫用、`階段\s*\d+\s*再`、`TODO`、`FIXME`、`v1\.1`。
3. 加之前**先逐筆分類現有命中**（全專案 grep）。「暫時」「以後」「先不」常是在描述執行期的行為或步驟順序（例如「受擊後暫時無敵」「X 以後」），不是預測。只把確定是預測的寫法放進樣式，必要時用前後文限定（例如 `之後(會|再)改`、`將來(要|會)`）。
4. 現有的預測性註解全部改寫成現況或刪除（閘門掃全專案）。
5. 閘門自測（`test_self_check_blocks_bad_samples`、`passes_good_samples`）加入新的好例子與壞例子，包括上面那類「看起來像但不是預測」的句子。

**盤點可做成閘門的規則**【擴充】：

1. 逐份讀 `CLAUDE.md`、`docs/design/01～10`、`data/README.md`，列出「用文字寫、可以機器檢查、還沒有閘門」的規則，寫成 `docs/reports/gate-inventory.md`（規則、出處、檢查方法、成本、指派到哪個工作包）。
2. 成本低的當場補（例：資料 ID 前綴與 `02-naming.md` 一致、每個技能都有翻譯鍵與圖示佔位、每個地圖檔的必要欄位）。其餘指派到 6E～6I 對應的工作包。
3. 候選（WP6D.5 留下）：不可逆操作不用「再按一次」，一律 `ConfirmDialog`——例如翻譯表與 `ui/` 不得出現「再按一次」（`cards_page.gd` 的「再按一次取消選取」不是確認，要排除）。

**範圍**：
- 「不寫預測性註解」由閘門檢查全專案。
- 「註解不要太多」無法機器檢查。【待決定】預設只套用到新寫和改到的程式，不全面刪減既有註解。

**驗收**：`.\tools\run_tests.ps1 -Select gate`；`gate-inventory.md`；`check.ps1` 全綠。

**實作紀錄**（2026-12-02）：
- `BANNED_PATTERN` 加上：`階段\s*數字`（專案階段編號，和 `WP\d` 同理會過時；全專案的註解沒有用「階段 N」講頭目階段，頭目用「第二階段」）、`之後再(接|做|補|改|換|實作)`、`將來`（「即將來襲」排除）、`日後`、`TODO`、`FIXME`、`v1.1`。「以後」「暫時」「先不」「之後會」「暫用」逐筆看過都是在講執行期的先後或目前的備用值，不禁；這些句子放進自測的好例子。
- 改寫 39 行註解（28 個檔）：預測性的（「階段 7 換成正式資產」「於階段 8 實作」「之後再接」）改成現況或刪掉；過時的歷史（`RunState` 寫「階段 1 直接扣原始傷害」，實際由 `Battle` 先減免）改成現況。只改註解文字。
- 註解閘門也掃工具腳本（`tools/` 的 `.ps1`、`.py` 的 `#`，`.js` 的 `//`；只看整行註解，產生出來的 `wb_data.js`、`wb_golden.js` 不查）；改了 `run_tests.ps1` 一處「實測」。
- 新閘門：ID 前綴（`god_`、`pet_`、`npc_`、`elx_`／`bls_`／`dish_`，`test_gate_data_rules.test_id_prefixes`）、規格 ID 都在追溯表（`test_gate_docs`，邏輯 `doc_checks.gd`）、翻譯表不得有「再按一次」式的確認（`test_gate_strings`；「再點一次取消」是取消選取，排除）。
- 盤點 `docs/reports/gate-inventory.md`：其餘指派到 WP6F.1（資料 ID 都列在命名表）、WP7.0／7.3／7.6（提示詞目錄、AGY 材質名、玩家部件檔名），已寫進各規劃書。
- 「註解不要太多」照【待決定】的預設：只套用到新寫和改到的程式。

### WP6D.9 回歸

1. 平衡矩陣 108 局（五個程序平行，約 20 分）＋合併；`balance_report`。
2. 改到的情境（`chest_ui`、`calamity_phase`、`deeps_pet_egg`、`pet_follow`、`talent_swordsman`、`boss_fight`、`deeps_boss`）。
3. `stress_600` 預設與兩張地圖各 ×2，和 6D 之前的版本交錯跑。
4. 報告 `docs/reports/phase-06d-balance.md`：通關率的變化（災主戰不清場、幼狼不再輸出、怒吼冷卻）、每局掉落期望（預設／滿難度：裝備、卡片、蛋）。
5. 凍結快照：只有上面各包手改的鍵；整份重凍留到 6E.7。

**實作紀錄**（2026-12-02）：結果在 `docs/reports/phase-06d-balance.md`。矩陣預設難度兩張圖 18／18、合計 18／9／2 與 18／6／2（前 17／9／2、18／6／2）；災主戰（不清場）灰燼原野平均 29 → 39 秒。bot 沒有寵物，幼狼的改動量不到。`stress_600` 和 `3307f17` 交錯 12 次，怪物邏輯相同、怪物顯示多約 0.02 ms（外框）。`calamity_phase` 的「多為菁英」改成至少四成（10 隻的抽樣約 15% 誤判，第一次跑 5／5 沒過）。

```powershell
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_matrix.gd -- --shard=0/5   # 0/5～4/5
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_matrix.gd -- --merge=1
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_report.gd
.\tools\run_scenario.ps1 stress_600
.\tools\run_scenario.ps1 stress_600 --map=ashen
.\tools\run_scenario.ps1 stress_600 --map=deeps
```

## 3. 規格修訂

- **SX-07**（每局一位神祇）、**SX-15**（一般神祇）、**SX-30**（雙效神祇）：寶箱神祇卡的權重與每箱上限（WP6D.1）。
- 寶箱道具：同組互斥（WP6D.1）。
- 災主戰（6A 第 3 節第 4 項、6C.1）：登場不清場（WP6D.2）。
- 掉落（`03-formulas.md` 第 15 節）：新機率、發現率加成卡片（WP6D.3）。
- 寵物（`09-pets.md` P2、2.1、第 3、4 節）：來源、「？？？」、輔助化（WP6D.3、6D.4）。
- 天賦重置確認（SX-04）（WP6D.5）。
- 頭目與災主的外框（`05-art-direction.md`）（WP6D.6）。

## 4. 本階段的新閘門

| 閘門 | 工作包 |
| --- | --- |
| 每件局內道具有 `group`；同數值必同組 | 6D.1 |
| 正式地圖的蛋來源恰好「一隻頭目＋該圖災主」；每隻寵物一個來源；`pets.schema.json` | 6D.3 |
| 寵物效果只能是輔助類 | 6D.4 |
| 扇形招式 `track` 必須是 0 | 6D.7 |
| 註解不得有預測性字樣（擴充 `BANNED_PATTERN`） | 6D.8 |
| `gate-inventory.md` 列出的低成本規則 | 6D.8 |

## 5. 階段驗收清單

- [x] 同組道具互斥；神祇卡頻率在目標 ±3%；每箱最多一張（WP6D.1）
- [x] 災主登場不清場（WP6D.2）
- [x] 新掉落機率；發現率加成卡片；蛋的新來源與「？？？」（WP6D.3）
- [x] 寵物只剩輔助效果（WP6D.4）
- [x] 怒吼冷卻 30 秒；天賦重置跳確認視窗；不可逆操作盤點（WP6D.5）
- [x] 頭目紅框、災主深紅脈動、預備時變亮（WP6D.6）
- [x] 扇形不追蹤；法夫尼爾之影第二階段節奏（WP6D.7）
- [x] 註解閘門擴充、`gate-inventory.md`（WP6D.8）
- [x] 矩陣、報告、`stress_600` 不退步；追溯表、`check.ps1` 全綠（WP6D.9）

## 6. 使用者試玩清單

1. 寶箱：神祇卡出現的頻率是不是「平均」了；同組道具互斥會不會太綁手。
2. 災主戰不清場的難度（場上原本的怪 + 災主）。
3. 滿難度打一局：裝備、卡片、蛋的數量（報告會先給期望值）。
4. 頭目紅框好不好認，和預警會不會混在一起。
5. 法夫尼爾之影的扇形與第二階段是不是躲得掉了。
6. 狂戰怒吼冷卻 30 秒的節奏（WP6D.5）。
7. 天賦重置、素質重置、寵物進化、放棄遠征的確認視窗（WP6D.5；放棄遠征的視窗只在 1920×1080 看過）。

## 7. 收尾

每個工作包：驗證 → 更新追溯表與 STATUS → commit → 提醒 `/clear`。WP6D.9 做完，STATUS 的下一個工作包改成 WP6E.1。
