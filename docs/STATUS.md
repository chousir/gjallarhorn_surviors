# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。

## 目前位置

- **階段**：6（成就、寵物、第二張地圖）。階段 1～5（含 3A、3B）、WP6.1～6.4、階段 6A（試玩回饋）都已完成。
- **下一個工作包**：**WP6.5 的數值調整**（`phase-06-achievements-pets-map2.md`）。平衡矩陣與第一輪報告已完成（`tools/balance_matrix.gd`、`docs/reports/phase-06-balance.md`）；**卡在第 48、52 項**。凍結快照還是 WP6A.8 之前的、階段結束的 `stress_600` 還沒跑，都在調整之後。
- 頭目 `BossController`、`MonsterCast`、`HazardField`、`PlayerStatuses`（元素 `elements.json`）。
- 卡片部位 `slots`（存檔 v2 遷移退回鑲錯的卡；之後改 `slots` 不會自動退）、`AttributeReset`、`TalentConditions`。
- 鐵匠 `SmithInfo`（失敗退卡 `returned_cards`）；施法條 `CastBarHud`（職業資料 `cast_bars`）。
- 礦坑的怪物特性（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）；情境 `deeps_boss`。
- 地圖危險：`MapHazards`（礦車 `GhostCarts`、落石 `Rockfall`、軌道 `RailNetwork`、灰燼風暴 `AshStorm`），地圖檔 `hazards`、`rules`；情境 `deeps_hazards`、`ash_storm`。
- 角色面板：固定 `PANEL_SIZE`；裝備頁 `EquipmentPage`、`SocketStrip`、`EquipCandidates`。情境加 `--scale=canvas_items` 看 1600×900。
- `GodSlot`（神祇一位）、`SkillQuality`；`test_bot_run` 用種子 4（`phase-06a-balance.md`）。
- 平衡數字 `docs/reports/phase-06a-balance.md`（災主戰 `CalamityPhase`）；試煉場 `ProvingGrounds`（`-- --map=map_proving_grounds`）。
- 資料檔（怪物技能庫、素質算式、新增方式）看 `data/README.md`；改了 `name`／`desc` 要跑 `tools/sync_strings.gd`。
- 測試分兩種資料（WP6A.4）：機制與平衡測試在凍結快照 `tests/fixtures/data_baseline/` 上跑，資料閘門讀現行資料（`docs/dev-notes.md` 第 2 節）。平衡變化看 `docs/reports/balance-latest.md`。
- 使用者要求：遇到處理不了的難題時，用 Agent 工具指定 `model: "fable"` 求助。
- 展示圖 `art_source/mockups/`（不進版控）；UI 材質方向 `05-art-direction.md` 2.1。

## 待使用者審稿

45. **階段 6A 的【提案】**（`phase-06a-playtest-fixes.md` 第 3 節；沒有回覆就照做，數值都在資料檔）：生成率與 HP／傷害的成長表、災主戰 30 隻、菁英一次 1／2／3 隻、掉落機率、吸血削弱幅度、技能品質 +0～20%、素質重置每點 2 碎銀（「點」是返還的素質點，不是素質值：STR 12 + AGI 3 返還 27 點 → 54 碎銀）、卡片可插的部位、鐵匠右邊拿掉裝備詳細（詞綴與卡片只在左邊格子的滑鼠提示，WP6A.15）、礦坑落石與礦車（速度、預警光帶長度、扣玩家 20%／怪 30%、落石 12～18 秒）、灰燼風暴（3:00 起每 120 秒、20 秒、移速 −20%、霧與光的濃淡）、試煉場入口、五隻頭目的招式表與元素（WP6A.11；霜鬃撲擊 90 → 82，強度檢查見規劃書）。
51. **廢棄礦坑的【提案】（WP6.4，沒有回覆就照做）**：`data/monsters/nidavellir_deeps.json` 的數值與招式（頭目 4500～20000、災主 75000）、波次表、卡片 13 張、成就名稱、新種族「構造體」「龍族」、新特性（堅甲、鑽地、隱形、餘燼，01-spec SX-24）。鍛造師第 2 段的重擊從 2 處改成連 3 下（情境截圖要連招）；「強化小怪」沒做（backlog）。寵物蛋礦坑要不要掉請決定。
46. **`assets/branding/logo_source.jpg` 的來源**：從你的「遊戲登入畫面.jpg」搬來的 Logo，授權表暫記「使用者自有（製作方式與授權待確認）」。請告訴我怎麼做的（Gemini 生成、自己畫……），我改正確的來源與授權。
47. **3D 參考圖**（詳細在 `docs/proposals/asset-prompts-pilot.md` 的 A0）：
   1. 浮水印：`head_f`、`hair_f_03`、`mob_draugr` 三張換好、確認條款後告訴我，我登記授權。
   2. `hair_f_03` 的馬尾要不要縮短由你決定；`set_robe_f_sheet_v3` 整套紅色（靴子也是），染色遮罩會一起染靴子（鞋子改成獨立部件後，靴子可以另外生成）。
   3. `body_f` 有更高解析度的版本更好（現在 1168 × 784）。
   4. `set_robe_f_sheet_v1`（落地斗篷）不要用；`set_plate_f` 的內容不是板甲，要用的話改檔名。資料夾 `art_source/ref3d/prob/` 應該是 `prop/`。
   5. 圖示表與配樂還沒檢視。「只畫部件」的圖送 Tripo 要到 WP7.0 才驗證（想提早可買約 120 積分）。
   6. 根目錄的 `AI_3D_Modeling_Pipeline_Plan.md` 已併入 `08-asset-pipeline.md`，原稿留不留你決定。

48. **新角色撐不到災主**（WP6A.8，`docs/reports/phase-06a-balance.md`）：怪物傷害 ×2 之後，新角色 bot（Base Lv.1、初始裝備、沒有天賦）12 局全在 3～10 分陣亡，多在 5:00 屍鬼百夫長前後；只改傷害也一樣。Base Lv.15、約 60 點素質的 bot 劍士 3／3、魔法師 1／3 打倒災主。加灰燼風暴後仍全陣亡（`balance-latest.md`）。請決定：
   1. 新角色第一次去灰燼原野大概 5 分鐘陣亡，是不是你要的難度？只調我提案的部分（時間成長表、生成率）救不回來：拆解 C（生成、成長、上限全用舊的，只留傷害 ×2）新角色 8 局仍有 6 局陣亡。可以選：接受這個難度（新角色先練等、改用練過的角色當基準）；前期或灰燼原野的傷害倍率低一點（等於部分收回 ×2）；或你指定別的做法。
   2. 整合測試與平衡報告的 bot 要不要改用「Base Lv.15 的角色」當基準？決定後我重新產生凍結快照、更新整合測試的門檻（現在快照仍是 WP6A.8 之前的資料，整合測試照舊通過）。
   3. 魔法師在 Lv.15 也只有 1／3 活下來（最大 HP 137）；要不要在 WP6A.9 一起看魔法師的生存。
49. **頭目 AI 的解讀與數值（WP6A.10，沒有回覆就照做）**：「依權重挑」做成不用亂數的平滑加權輪替；要真的隨機請說。元素的狀態（`elements.json`）：火燃燒 30%／3 秒、冰緩速 40%／2.5 秒、毒中毒 40%／4 秒、土定身 0.4 秒、暗侵蝕 30%／3 秒、風緩速 30%／2 秒；貼身距離 1.2；持續傷害不算「被打中」（不觸發受擊類神祇）。WP6A.11：霜鬃第二段讓災主戰變難，要不要放寬（Lv.15 bot 的 A/B 見 `phase-06a-balance.md`）。

50. **礦坑的效能門檻**：換成礦坑自己的怪後 `stress_600 --map=deeps` 兩次都過（最低 52.4／49.0，`phase-06-deeps.md` 第 7 節），我認為不必再處理，請確認。

52. **WP6.5 第一輪平衡矩陣**（`docs/reports/phase-06-balance.md`，數值沒調）：練過的 bot（灰燼 Base 15／Job 15／GS 100、礦坑 Base 25／Job 35／GS 200；範本與配點是【提案】）預設難度打倒災主：狂怒 3／3、3／3，奧術 3／3、2／3，武器 2／3、1／3，守護 2／3、1／3，火、冰 0～1／3。請決定：(1) 範本合不合理；(2) Job 15→35 要約 28 局礦坑（Base 15→25 只要 8 局），Job 曲線要不要放緩、期待幾局；(3) 報告第 3 節的方向（削狂怒、補守護的傷害、補火冰的生存）同意就在第 48 項決定後照做、重跑。

53. **下載的模型 `art_source/downloads/gemini_build_assets/`**（70 個靜態道具，`docs/reports/downloads-inspection.md`）：沒有 `來源.txt`，看起來是 Gemini 產生 Blender 腳本建的。請告訴我來源與授權，我才登記、在 WP7.x 使用。之後下載的放 `art_source/downloads/<名稱>/` 並附 `來源.txt`。

## 未決事項

**情境 `bot_run` 失敗（等待審稿第 48 項）**：新角色劍士 bot 沒進災主戰，和平衡報告一致，不是程式錯誤。其餘 42 個情境 2026-11-27 全跑通過（`phase-06-regression.md`）。

**災主戰的清場是瞬間消失**，沒有淡出演出；列入試玩。

**只有情境（1920×1080、`viewport` 縮放）驗證過，正常遊玩（`canvas_items` 縮放、1600×900）沒看過的版面**：HUD（含施法條）、結算清單、選圖與難度（含試煉場那一項）、試煉場的左側面板、主城、角色面板的寵物頁、行商、史官、馴獸師、礦坑。點地準確度與鏡頭夾限同理。列入試玩。

**沒有在完整一局裡看過的**：
- 劍士四個金框與魔法師四個金框的演出（破陣、迴旋刃舞、燎原、碎冰沒有專屬特效）。
- 頭目真的掉寵物蛋（情境把機率換成 1）；幼渡鴉的拾取範圍、松鼠的碎銀與發現率、霜牙狼的凍結只有單元測試。
- 頭目：連招、追蹤、貼身、閃離、毒池在實際遊玩的手感與難度（情境把玩家搬到招式距離內、不閃躲）。
- WP6A.9：橫掃 40° 的手感、數量卡疊很多張的畫面（只在 `stress_600 --extra-count=10` 看過）；變換神祇從一般神祇換成轉化神祇只有單元測試（情境走的是一般換一般）。
- 真正打死頭目後的首殺紀錄、真正精煉成功的通知（情境直接寫資料）。
- 完整 12 分鐘後的結算（情境直接給經驗）；一局實際掉幾件裝備。
- 從主城出發進礦坑完整一局（解鎖：戰備值 150 + 通關灰燼原野）；鑽地、隱形、餘燼的手感；礦坑施法光源在暗處的效果；魔法師在礦坑的視線判定。
- 灰燼風暴的暗度與移速 −20% 的感覺；遠處的怪在濃霧裡變淡（近處與紅色預警圈看得清楚）。
- 礦坑：溜怪難度、礦車與落石的預警與扣 20%；壓力測試出現過一幀 638 ms（原因未驗證）。

**效能量測的雜訊**：`stress_600` 前後跑差很多；看各段耗時（`battle_avg_ms`），最低 FPS 每種模式至少跑兩次、每次都記；`--mob-skills=on` 一半左右的次數低於門檻（`phase-06a-data.md`）。

**介面細節**：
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
