# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
> worktree branch phase07-pilot 在試作 3D 模型，所以有些東西 main 不用管

## 目前位置

- **階段**：階段 6、6A、6B（12／12）、6C（4／4）的工作包都完成；階段 1～5、3A、3B 也已完成。階段 6 的驗收清單只剩「追溯表的規格 ID 都是已驗證」（要使用者試玩，`phase-06-regression.md`）。2026-11-30 依使用者的審稿回覆追加階段 6D～6I（55 個工作包）；6D 已完成（9／9，回歸 `phase-06d-balance.md`）；6E 2／7。
- **下一個工作包**：**WP6E.3**（`phase-06e-camera-controls.md`）。順序 6E（剩 5）→ 6F（5）→ 6G（6）→ 6H（7）→ 6I（21）→ WP7.0；玩法凍結點延到 6I 結束（D-18 修訂）。
- 3D 地形與自由鏡頭的評估 `docs/reports/3d-terrain-evaluation.md`（6E、6I 引用它的節號）；回覆原文 `docs/archive/response-2026-11-30.md`。
- 鏡頭：`CameraMath`、`ViewFrame`（yaw 0 回傳原值）；邏輯視野半寬只經 `ViewFrame.half_from` 讀 `logic_view_half`（閘門 `test_gate_single_source`）。生怪全收 `ViewFrame`，遊戲內來自 `Arena.view_frame()`。
- 調參指南 `docs/BALANCE_GUIDE.md` 由 `tools/gen_balance_guide.gd` 從 `docs/schema/` 產生（不要手改）；`check.ps1` 會檢查是否最新。WP6B.11 重定基準後**凍結快照也是新規則**；測舊行為的測試要明確帶舊參數（規劃書 WP6B.11 的實作紀錄）。
- 調參工作台（WP6B.10）：瀏覽器直接開 `tools/balance_workbench.html`。資料改了要重跑 `tools/build_workbench.gd`（產生 `tools/workbench/wb_data.js`）；改了公式程式（`Curves`、承傷、冷卻、`QualityModel`、`EffectiveAttributes`、`FormulaSet`、`CharacterStats`）要同步改 `tools/workbench/wb_formulas.js`，`check.ps1` 的黃金向量與 node 測試會擋（規劃書 WP6B.10 的實作紀錄）。
- 掉落（WP6D.3）：卡片另乘發現率（上限 `caps.card_discovery`）；「？？？」看 `PetKeeper.source_known`。
- 寵物只做輔助（WP6D.4，閘門 `pet_effect_problems`）；角色面板狀態頁含出戰寵物。
- 怪物外框：`appearance.json` 的 `enemy_outline`；預備旗標 `EnemyView.FLAG_WINDUP`。
- 不可逆操作的確認用 `ConfirmDialog`（`ui/common/`，WP6D.5），不用「再按一次」（翻譯表由閘門擋）。
- 閘門盤點 `docs/reports/gate-inventory.md`：註解不得有階段編號與預測寫法。
- 寶箱卡池（WP6D.1）：道具的 `group`（同組互斥）、神祇卡合計權重 `gods.chest_weight_total` 與每箱上限 `max_per_chest`；資料的跨欄位閘門放 `tests/gates/data_rules.gd`。
- 曲線與上限：`data/stats/curves.json`（`Curves`、`StatCaps`）；資料 schema 在 `docs/schema/`，閘門 `test_gate_schema` 不准有 schema 沒記載的欄位（新增欄位先補 schema）。
- 階段 7（`phase-07-art-3d.md`，D-19）：WP7.0～7.7 是六軌首筆閘門，WP7.8～7.13 是量產。Tripo 積分 3,000（不做三項刪減）。開工前要你把 `10-agy-props-addendum.md` 複製到 AGY 的工作區。
- `test_bot_run` 用範本角色 `sw_weapon`／`mg_fire` 種子 2（`tests/fixtures/balance_profiles.json`）。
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
- 難題用 Agent 工具指定 `model: "fable"` 求助（使用者要求）。

## 待使用者審稿

58. **階段 6D～6I 的【待決定】與主要【提案】**（標記說明在各規劃書開頭；沒有回覆就照預設，可以在各工作包開工前改）：
   - 6D 都照預設做了（數值在資料檔，試玩後可改）；還沒回覆的一題：決策 D-xx 要不要也進追溯表（`gate-inventory.md` 第 4 節）。
   - 6E：衝刺／瞬移 4 公尺、冷卻 4 秒；瞬移**不能**越過障礙物與懸崖。
   - 6F：毒 → 地屬性、巨魔 → 邪惡型；一般怪的屬性與種族表；相剋水 > 火 > 地 > 風 > 水、聖暗互剋。
   - 6G：飾品池（發現率、碎銀、經驗、拾取、移速）；防具的 HP、DEF、回復調低後的數值。
   - 6H：擊殺時間頭目 30～45 秒、災主 90～150 秒。
   - 6I：礦坑的採礦梯田（預設做）。

55. **階段 7 規劃書的【提案】**（`phase-07-art-3d.md` 第 5 節；預算已回覆：3,000 點、不刪減）：Tripo 路線「H 系列高細節 + 專案重拓撲與烘焙」（`08-asset-pipeline.md` 8.1）；新的分配 1,920 + 預備 1,080；面數表、陰影與層級的對策、GPU 監看門檻。

## 未決事項

**平衡的觀察項**（WP6D.9 的矩陣，等試玩回饋）：預設難度兩張圖都 18／18 通關；高滑桿守護 8／12 領先、冰 1／12 最少；挑釁佔守護傷害 47～49%；不清場後災主戰變長（灰燼原野平均 29 → 39 秒）；神祇卡變少後 22／108 局沒拿到神祇（多是早死的高滑桿局）。

**情境**：45 個（不含 `stress_600`）2026-11-29 重定基準後全跑通過（`phase-06b-balance.md`）。之後各工作包只重跑改到的（清單見各 commit 訊息與追溯表）。

**只有情境（1920×1080、`viewport` 縮放）驗證過，正常遊玩（`canvas_items` 縮放、1600×900）沒看過的版面**：HUD（含施法條）、結算清單、選圖與難度（含試煉場那一項）、試煉場的左側面板、主城、角色面板的寵物頁、行商、史官、馴獸師、礦坑。點地準確度與鏡頭夾限同理。列入試玩。

**沒有在完整一局裡看過的**：
- WP6D.1：神祇卡變少（選定前約一成的寶箱有）之後的構築節奏；同組道具互斥會不會太綁手（6D 試玩清單第 1 項）。
- WP6D.2：災主戰不清場（12:00 時場上約 180 隻原本的怪 + 災主）的難度（6D 試玩清單第 2 項）。
- WP6C.1：災主戰 10 隻的難度（列入 6C 試玩清單第 3 項）；重置一次 100 碎銀在實際遊玩的花費感。
- 劍士四個金框與魔法師四個金框的演出（破陣、迴旋刃舞、燎原、碎冰沒有專屬特效）。
- WP6D.3：新掉率的掉落感（期望預設 2.0 件、0.40 張，滿難度 3.9 件、2.8 張）；蛋 10% 的節奏；真的打倒來源怪後「？？？」才顯示、頭目真的掉蛋（情境直接寫紀錄、機率換成 1）。
- 幼渡鴉的拾取範圍、松鼠的碎銀與發現率、幼狼的爆擊（WP6D.4）只有單元測試。
- 狂戰怒吼冷卻 30 秒（WP6D.5）的節奏。
- WP6D.6 外框辨識度、災主脈動（試玩第 4 項）。
- 頭目：連招、貼身、閃離、毒池的手感與難度（情境不閃躲）；WP6D.7 法夫尼爾之影的扇形不追蹤、第二階段連發躲不躲得掉（試玩第 5 項）。
- WP6A.9：橫掃 40° 的手感、數量卡疊很多張的畫面；一般神祇換成轉化神祇只有單元測試。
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
