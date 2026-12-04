# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
> worktree branch phase07-pilot 在試作 3D 模型，所以有些東西 main 不用管

## 目前位置

- **階段**：1～6、3A、3B、6A～6G 完成（階段 6 只剩追溯表要試玩才能標已驗證，`phase-06-regression.md`；回歸 `phase-06d/06e/06f/06g-balance.md`）；6D～6I 是 2026-11-30 審稿回覆追加的工作包。
- **下一個工作包**：**WP6H.2** 連續技與預讀（`phase-06h-boss-challenge.md`）。頭目招式要過閘門 `test_gate_boss_fairness`。順序 6H（剩 6）→ 6I（21）→ WP7.0；玩法凍結點延到 6I 結束（D-18 修訂）。
- 屬性與種族（SX-38）：`combat/elements.json`；狀態 `monsters/statuses.json`（招式寫 `status`）；相剋 `TypeMultipliers`（新的傷害路徑要給 `HitLog.strike` 技能的 `element`）；抗性 `PlayerResists`（承傷每下帶攻擊方種類與屬性）。
- 3D 地形與鏡頭的評估 `docs/reports/3d-terrain-evaluation.md`。
- 鏡頭：`CameraMath`、`ViewFrame`（yaw 0 回傳原值）；邏輯視野半寬只經 `ViewFrame.half_from` 讀 `logic_view_half`（閘門 `test_gate_single_source`）。生怪全收 `ViewFrame`，遊戲內來自 `Arena.view_frame()`（跟著鏡頭的 yaw）。`FollowCamera` 遠征與主城都能操作，WASD 相對鏡頭；鏡頭設定在帳號檔的 `settings`。
- 閃避（SX-37）：職業檔 `dodge`、`DodgeRules`、`PlayerMotor.try_dodge`、`Battle.move_player` 的 `dodge`（拒絕數 `dodge_denials`）；`Arena` 讀事件（別改查 `Input`）。無敵 `PlayerMotor.is_invulnerable()`，承傷只有 `Battle._take_hits`、`_take_status_ticks`、`MapHazards.apply_player_hits` 三處（新的扣血路徑要接上）。bot 的閃避門檻在 `tools/balance_profiles.json` 的 `bot_dodge`（不閃避的對照見 `dev-notes.md`）。
- 調參指南 `docs/BALANCE_GUIDE.md` 由 `tools/gen_balance_guide.gd` 從 `docs/schema/` 產生（不要手改）。凍結快照是 WP6B.11 之後的新規則；測舊行為要明確帶舊參數。
- 調參工作台 `tools/balance_workbench.html`：資料改了重跑 `tools/build_workbench.gd`；改了公式程式要同步改 `tools/workbench/wb_formulas.js`（`check.ps1` 會擋）。
- 掉落（WP6D.3）：卡片另乘發現率（上限 `caps.card_discovery`）；「？？？」看 `PetKeeper.source_known`。
- 寵物只做輔助（WP6D.4，閘門 `pet_effect_problems`）；角色面板狀態頁含出戰寵物。
- 怪物外框：`appearance.json` 的 `enemy_outline`；預備旗標 `EnemyView.FLAG_WINDUP`。
- 不可逆操作的確認用 `ConfirmDialog`（`ui/common/`，WP6D.5），不用「再按一次」（翻譯表由閘門擋）。
- 閘門盤點 `docs/reports/gate-inventory.md`：註解不得有階段編號與預測寫法。
- 寶箱卡池（WP6D.1）：道具的 `group`（同組互斥）、神祇卡合計權重 `gods.chest_weight_total` 與每箱上限 `max_per_chest`；資料的跨欄位閘門放 `tests/gates/data_rules.gd`。
- 曲線與上限：`data/stats/curves.json`（`Curves`、`StatCaps`）；資料 schema 在 `docs/schema/`，閘門 `test_gate_schema` 不准有 schema 沒記載的欄位（新增欄位先補 schema）。
- 階段 7（`phase-07-art-3d.md`，D-19）：WP7.0～7.7 是六軌首筆閘門，WP7.8～7.13 是量產。Tripo 積分 3,000（不做三項刪減）。開工前要你把 `10-agy-props-addendum.md` 複製到 AGY 的工作區。
- `test_bot_run` 用範本角色 `sw_weapon`／`mg_fire` 種子 2（`tests/fixtures/balance_profiles.json`，含 `bot_dodge`）。
- 卡片部位 `slots`（存檔 v2 遷移退回鑲錯的卡；之後改 `slots` 不會自動退）、`AttributeReset`、`TalentConditions`。
- 礦坑的怪物特性（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）；情境 `deeps_boss`。
- 地圖危險：`MapHazards`（礦車 `GhostCarts`、落石 `Rockfall`、軌道 `RailNetwork`、局部濃霧 `FogPatches`、水坑 `Puddles`），地圖檔 `hazards`、`rules`；情境 `deeps_hazards`、`ash_storm`（內容是濃霧）、`ash_puddles`。
- 平衡數字 `docs/reports/phase-06a-balance.md`（災主戰 `CalamityPhase`）；試煉場 `ProvingGrounds`（`-- --map=map_proving_grounds`）。
- 資料檔（怪物技能庫、素質算式、新增方式）看 `data/README.md`；改了 `name`／`desc` 要跑 `tools/sync_strings.gd`。
- 測試分兩種資料（WP6A.4）：機制與平衡測試在凍結快照 `tests/fixtures/data_baseline/` 上跑（2026-12-04 重凍），資料閘門讀現行資料（`docs/dev-notes.md` 第 2 節）。平衡變化看 `docs/reports/balance-latest.md`、`balance-matrix.md`。
- 難題用 Agent 指定 `model: "fable"`。

## 待使用者審稿

- 2026-12-03 使用者已定：6D～6I 與階段 7 其餘的【提案】、【待決定】照預設做（不用再問）。
- WP6E.8【提案】：閃避無敵中被元素招式打到，定身、緩速照樣上身，**持續傷害（燒、毒、侵蝕）不上身**（總量 = 那一下實際受到的傷害 × 比例，無敵時是 0）；迴避照擲。`03-formulas.md` 第 25 節。

## 未決事項

**平衡的觀察項**（等試玩回饋）：6G 新詞條後通關 62 → 78（防具 HP 讓存活提高；照預設不改，選項在 `phase-06g-balance.md`）；6F 相剋後 59 → 62，火系變強、雷系變弱（地屬性怪多），霜鬃（水）讓火系災主戰慢約 15%；WP6E.8 無敵後 57 → 59；WP6E.7 bot 閃避後未練的劍士存活 10:48 → 7:19（backlog）；高滑桿守護最多、武器最少；挑釁佔守護傷害約 46%；20／108 局沒拿到神祇。

**情境**：48 個（不含 `stress_600`），2026-11-29 重定基準後全跑通過（`phase-06b-balance.md`）；之後只重跑改到的（WP6E.7 重跑了鏡頭與閃避相關的 13 次）。

**屬性（試玩）**：弱點黃字、被剋灰字的辨識度；頭目血條旁的屬性標籤。

**閃避（試玩）**：4 公尺／冷卻 4 秒／無敵 0.25 秒的手感；無敵中身體泛淡藍光好不好認；空白鍵、左 Shift 只有情境送過事件；殘影與光柱的辨識度（情境是放慢截圖）。

**鏡頭（試玩）**：拖曳、滾輪、Q／E、WASD 相對鏡頭、設定三項沒用真的滑鼠鍵盤試過；拉到上限時剛生的怪身體露出最多 19 像素（`camera_orbit`）；礦坑小地圖的梯形對比、主城低俯角時建築擋人、yaw 任意時點地的準度。bot 用 yaw 90° 跑未驗證（參考項）。

**只在情境（1920×1080）看過、正常遊玩（1600×900、`canvas_items`，情境加 `--scale=canvas_items`）沒看過的版面**：HUD（含施法條）、結算清單、選圖與難度（含試煉場）、試煉場左側面板、主城、寵物頁、行商、史官、馴獸師、礦坑；點地準確度同理。列入試玩。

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

**效能量測的雜訊**：`stress_600` 看各段耗時（`battle_avg_ms`），最低 FPS 每種模式至少跑兩次、每次都記（`phase-06a-data.md`）。

**介面細節**：
- 調參工作台只在 Edge headless 截圖看過各分頁；拖滑桿的手感、「讀取 data 資料夾」、下載、「寫回 data 資料夾」沒有驗證（列入試玩）。
- 捲動只靠程式結構、沒截圖：成就清單到底、行商／鐵匠格子很多時。
- 天賦頁滑鼠快速移動時說明區是否閃爍；裝備頁選了詳細內容很長的裝備時，卡片插槽要往下捲才看得到；鐵匠確認視窗開著按 Esc 沒有情境走過。
- 寶箱在正下方時，邊緣箭頭可能疊在技能列上。

**效能**：神祇、菁英、戰利品開啟時的成本沒有專門量（`stress_600` 不開神祇、不開戰利品；`--loot=on` 只開碎銀與烤肉）；起霧在其他顯示卡上的成本；手感與難度。

**環境**：
- `_reference/` 不進 git（211MB 影片）；要納入就刪 `.gitignore` 那一行。
- godot-mcp、blender-mcp 依使用者決定不啟用；都走命令列。
- `check.ps1` 的 gdformat 會掃到 `.claude/worktrees/`：2026-12-04 因 `phase07-pilot` 的 `pilot_avatar.gd`（試作中）沒排版而失敗，main 的檔都通過。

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

正式存檔在 `%APPDATA%\Godot\app_userdata\<專案名>\save`。遠征中 F1 是除錯面板；右鍵拖曳轉鏡頭、滾輪縮放、中鍵／Home 重設、Q／E 旋轉。
