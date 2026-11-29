# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。

## 目前位置

- **階段**：階段 6、6A、6B（12／12）、6C（4／4）的工作包都完成；階段 1～5、3A、3B 也已完成。階段 6 的驗收清單只剩「追溯表的規格 ID 都是已驗證」（要使用者試玩，`phase-06-regression.md`）。
- **下一個工作包**：**WP7.0**（`phase-07-art-3d.md`）。**還沒開工**：使用者交代做到階段 6 結束為止；開工前先回覆下面「待使用者決定」的兩題。
- 調參指南 `docs/BALANCE_GUIDE.md` 由 `tools/gen_balance_guide.gd` 從 `docs/schema/` 產生（不要手改）；`check.ps1` 會檢查是否最新。WP6B.11 重定基準後**凍結快照也是新規則**；測舊行為的測試要明確帶舊參數（規劃書 WP6B.11 的實作紀錄）。
- 調參工作台（WP6B.10）：瀏覽器直接開 `tools/balance_workbench.html`。資料改了要重跑 `tools/build_workbench.gd`（產生 `tools/workbench/wb_data.js`）；改了公式程式（`Curves`、承傷、冷卻、`QualityModel`、`EffectiveAttributes`、`FormulaSet`、`CharacterStats`）要同步改 `tools/workbench/wb_formulas.js`，`check.ps1` 的黃金向量與 node 測試會擋（規劃書 WP6B.10 的實作紀錄）。
- 曲線與上限：`data/stats/curves.json`（`Curves`、`StatCaps`）；資料 schema 在 `docs/schema/`，閘門 `test_gate_schema` 不准有 schema 沒記載的欄位（新增欄位先補 schema）。
- 階段 7（`phase-07-art-3d.md`，D-19）：WP7.0～7.7 是六軌首筆閘門，WP7.8～7.13 是量產。Tripo 積分 3,000（不做三項刪減）。開工前要你把 `10-agy-props-addendum.md` 複製到 AGY 的工作區。
- WP6.5 定案：平衡報告 `docs/reports/phase-06-balance.md`（範本角色、矩陣、`RunBot` 會躲落石與礦車）；`test_bot_run` 用範本角色 `sw_weapon`／`mg_fire` 種子 2，角色檔凍結在 `tests/fixtures/balance_profiles.json`。
- 頭目 `BossController`、`MonsterCast`、`HazardField`、`PlayerStatuses`（元素 `elements.json`）。
- 卡片部位 `slots`（存檔 v2 遷移退回鑲錯的卡；之後改 `slots` 不會自動退）、`AttributeReset`、`TalentConditions`。
- 鐵匠 `SmithInfo`（失敗退卡 `returned_cards`）；施法條 `CastBarHud`（職業資料 `cast_bars`）。
- 礦坑的怪物特性（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）；情境 `deeps_boss`。
- 地圖危險：`MapHazards`（礦車 `GhostCarts`、落石 `Rockfall`、軌道 `RailNetwork`、局部濃霧 `FogPatches`、水坑 `Puddles`），地圖檔 `hazards`、`rules`；情境 `deeps_hazards`、`ash_storm`（內容是濃霧）、`ash_puddles`。灰燼風暴在 WP6C.2 拿掉。
- 角色面板：固定 `PANEL_SIZE`；裝備頁 `EquipmentPage`、`SocketStrip`、`EquipCandidates`。情境加 `--scale=canvas_items` 看 1600×900。
- `GodSlot`（神祇一位）、`SkillQuality`。
- 平衡數字 `docs/reports/phase-06a-balance.md`（災主戰 `CalamityPhase`）；試煉場 `ProvingGrounds`（`-- --map=map_proving_grounds`）。
- 資料檔（怪物技能庫、素質算式、新增方式）看 `data/README.md`；改了 `name`／`desc` 要跑 `tools/sync_strings.gd`。
- 測試分兩種資料（WP6A.4）：機制與平衡測試在凍結快照 `tests/fixtures/data_baseline/` 上跑（2026-11-29 重凍），資料閘門讀現行資料（`docs/dev-notes.md` 第 2 節）。平衡變化看 `docs/reports/balance-latest.md`、`balance-matrix.md`。
- 使用者要求：遇到處理不了的難題時，用 Agent 工具指定 `model: "fable"` 求助。
- 展示圖 `art_source/mockups/`（不進版控）；UI 材質方向 `05-art-direction.md` 2.1。

## 待使用者審稿

56. **階段 6C 的【解讀】與【提案】**（`phase-06c-review-fixes.md`；沒有回覆就照做，可以在各工作包開工前改）：
   - 「技能一樣重置」讀成天賦重置；「場地加上水坑」讀成灰燼原野。
   - 礦坑「不要礦道…礦道可多一點」讀成：不要窄道、改成開闊大廳加柱子，**多的是礦車軌道**（WP6C.4 已照做：四道短岩脊分區、36 個岩柱與岩塊、四條貫穿的軌道、礦車 5 台、落石散開到 8；俯視圖 `.artifacts/deeps_layout/06_overview.png`）。
   - 霧區取代原本全畫面變暗的灰燼風暴（WP6C.2 已照做）；霧區內只藏一般怪與菁英，頭目、預警、掉落物看得見；離玩家 3 公尺內的怪**不論玩家在不在霧裡**都看得見（規劃書原寫「玩家在霧裡時」）；水坑 12 個；礦坑沒有加水坑。
   - 礦坑四隻頭目各掉一隻寵物的蛋（對照灰燼原野的出現時間；WP6C.3 已照做，5:00 的巨型岩蟲不掉），見 `09-pets.md` 2.1。

55. **階段 7 規劃書的【提案】**（`phase-07-art-3d.md` 第 5 節；預算已回覆：3,000 點、不刪減）：Tripo 路線「H 系列高細節 + 專案重拓撲與烘焙」（`08-asset-pipeline.md` 8.1）；新的分配 1,920 + 預備 1,080；面數表、陰影與層級的對策、GPU 監看門檻。

57. **待使用者決定的兩題**（數字在 `phase-06b-balance.md` 最後一節，沒有替你決定）：
   - Base 15 在灰燼原野通關的結算經驗只剩舊值的 2%（矩陣：每局 Base 經驗 3592 → 66）：維持（逼玩家換到礦坑）、把 `curves.exp_level.base` 0.5 改成 0.7 或 0.8（差 6 級時 11.8%／26.2%），或加「寬限幾級」的新欄位。
   - 霜鬃第二段與災主戰 10 隻：預設難度灰燼原野 17／18 打倒災主（災主戰 13～87 秒），高滑桿都死在災主登場前；bot 看不出太難，要試玩判斷。
   - 另外可以考慮：吸血每秒 3% 讓狂怒流明顯變弱（高滑桿 10／12 → 3／12），要不要調高。

## 未決事項

**平衡的觀察項**（WP6B.11 的矩陣，等試玩回饋）：預設難度灰燼原野 17／18、礦坑 18／18 通關；高滑桿守護 6／12 領先、冰 1／12 最少；狂怒受吸血額度影響變弱；挑釁佔守護傷害 42～47%。

**情境**：45 個（不含 `stress_600`）2026-11-29 重定基準後全跑通過（`phase-06b-balance.md`）。之後各工作包只重跑改到的（清單見各 commit 訊息與追溯表）。

**災主戰的清場是瞬間消失**，沒有淡出演出；列入試玩。

**只有情境（1920×1080、`viewport` 縮放）驗證過，正常遊玩（`canvas_items` 縮放、1600×900）沒看過的版面**：HUD（含施法條）、結算清單、選圖與難度（含試煉場那一項）、試煉場的左側面板、主城、角色面板的寵物頁、行商、史官、馴獸師、礦坑。點地準確度與鏡頭夾限同理。列入試玩。

**沒有在完整一局裡看過的**：
- WP6C.1：災主戰 10 隻的難度（列入 6C 試玩清單第 3 項）；重置一次 100 碎銀在實際遊玩的花費感。
- 劍士四個金框與魔法師四個金框的演出（破陣、迴旋刃舞、燎原、碎冰沒有專屬特效）。
- 頭目真的掉寵物蛋（情境把機率換成 1）；幼渡鴉的拾取範圍、松鼠的碎銀與發現率、霜牙狼的凍結只有單元測試。
- 頭目：連招、追蹤、貼身、閃離、毒池在實際遊玩的手感與難度（情境把玩家搬到招式距離內、不閃躲）。
- WP6A.9：橫掃 40° 的手感、數量卡疊很多張的畫面（只在 `stress_600 --extra-count=10` 看過）；變換神祇從一般神祇換成轉化神祇只有單元測試（情境走的是一般換一般）。
- 真正打死頭目後的首殺紀錄、真正精煉成功的通知（情境直接寫資料）。
- 完整 12 分鐘後的結算（情境直接給經驗）；一局實際掉幾件裝備。
- 從主城出發進礦坑完整一局（解鎖：戰備值 150 + 通關灰燼原野）；鑽地、隱形、餘燼的手感；礦坑施法光源在暗處的效果；魔法師在礦坑的視線判定。
- WP6B.6：數量卡到上限的節奏、投射物技能「目標」（必定穿透）的手感；數量卡不再附帶傷害。
- WP6B.8：雙效神祇、藥水只在情境 `fortune_potions` 看過；完整一局的藥水頻率、三色好不好分、結算的「等級差」實際數字。
- 未練角色的 bot 存活：劍士 9:09 → 5:20（WP6B.7～6B.8）→ 9:23（6C 之後）、魔法師約 5 分鐘，原因都未逐局驗證（`phase-06b-balance.md`）；技能欄提早滿的節奏。
- WP6C.2 濃霧：出現頻率、霧的濃淡（每層 0.4）、霧裡突然冒出怪的感覺；水坑會不會太煩、灰盒好不好認。霧裡藏住的怪**仍會洩漏位置**：打中牠的傷害數字、技能特效、牠射出的投射物照常顯示（規劃書只要求藏怪物本體，沒有處理）。
- 礦坑：溜怪難度、礦車與落石的預警與扣 20%；壓力測試出現過一幀 638 ms（原因未驗證）。

**效能量測的雜訊**：`stress_600` 前後跑差很多；看各段耗時（`battle_avg_ms`），最低 FPS 每種模式至少跑兩次、每次都記；`--mob-skills=on` 一半左右的次數低於門檻（`phase-06a-data.md`）。

**介面細節**：
- 調參工作台只在 Edge headless 截圖看過各分頁；拖滑桿的手感、「讀取 data 資料夾」、下載、「寫回 data 資料夾」沒有驗證（列入試玩）。
- 捲動只靠程式結構、沒截圖：成就清單到底、行商／鐵匠格子很多時。
- 天賦頁滑鼠快速移動時說明區是否閃爍；裝備頁選了詳細內容很長的裝備時，卡片插槽要往下捲才看得到；鐵匠確認視窗開著按 Esc 沒有情境走過。
- 主城點 NPC 會走到旁邊停下，沒有直接交談（規格沒要求）。
- 寶箱在正下方時，邊緣箭頭可能疊在技能列上。

**效能**：神祇、菁英、戰利品開啟時的成本沒有專門量（`stress_600` 不開神祇、不開戰利品；`--loot=on` 只開碎銀與烤肉）；起霧在其他顯示卡上的成本；手感與難度。

**環境**：
- `_reference/` 不進 git（211MB 影片）；要納入就刪 `.gitignore` 那一行。
- godot-mcp、blender-mcp 依使用者決定不啟用；都走命令列。

## 已知問題

- **`combat_basic` 的魔法師段偶爾在 Lv.5～6 死亡**：視窗模式即時跑 KiteBot、不可重現；使用者判定是 bot 走位問題。
- **英靈彈在很近的目標旁可能繞圈**（未驗證）：固定轉向速率，照幾何推外側幾發打不到很近的目標。`ProjectileManager` 已支援隨距離加快的係數，要修就在 `mg_einherjar_bolts.json` 加欄位。先確認有沒有這個現象。
- **`stress_600` 從 HUD 完整版起慢了一點**（仍遠高於 60 FPS）；要再壓可以讓頭像框、增益列只在數值改變時更新。

## 試玩方式

```powershell
# 完整流程：標題 → 選角 → 主城（統領旁按空白鍵選圖出發；C 角色面板、X 回選角、Esc 選項）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path .
# 直接開遠征（預設劍士、灰燼原野）；-- --class=mage、-- --map=map_nidavellir_deeps
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn
# 直接開主城
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/hub/hub.tscn
```

正式存檔在 `%APPDATA%\Godot\app_userdata\<專案名>\save`。遠征中 F1 是除錯面板（生怪、被動等級、特權）。
