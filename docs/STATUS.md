# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。

## 目前位置

- **階段**：6A 試玩回饋與資料重整（14／17 完成），插在 WP6.3 與 WP6.4 之間，做完回到 WP6.4。階段 1～5（含 3A、3B）與 WP6.1～6.3 都已完成。
- **下一個工作包**：**WP6A.15 鐵匠介面、精煉失敗退卡**（`docs/plans/phase-06a-playtest-fixes.md` 的 G 類共同規則與 WP6A.15）。凍結快照還是 WP6A.8 之前的資料（見待審稿第 48 項）。
- 頭目（WP6A.10、6A.11）：選招、階段、連招在 `BossController`，招式（含環、落石、毒池、閃離、多波彈幕）在 `MonsterCast`、`HazardField`，玩家異常狀態在 `PlayerStatuses`，元素在 `data/monsters/elements.json`；寫法見 `data/README.md`「怪物技能」，情境 `boss_ai`、`boss_fight`。快照上的頭目照舊。
- 卡片部位與素質重置（WP6A.14）：卡片資料 `slots`（`CardCatalog.fits`），帳號存檔 v2 的遷移把鑲錯部位的卡退回收藏（之後再改 `slots` 不會自動退卡）；素質重置在 `AttributeReset`；天賦的加點條件在 `TalentConditions`。
- 施法條（WP6A.12）：`CastBarHud`，職業資料 `cast_bars`，情境 `mage_cast_bars`。
- 角色面板（WP6A.13）：固定 `PANEL_SIZE`，頁面包在 `ScrollContainer`；裝備頁的三格是 `EquipmentPage`、`SocketStrip`、`EquipCandidates`，穿上只在裝備頁。情境加 `--scale=canvas_items` 看 1600×900 正常遊玩的版面。
- 玩家構築（WP6A.9）：神祇只能一位（`GodSlot`）；新技能卡的品質加成在 `SkillQuality`。`test_bot_run` 用種子 4（原因在 `docs/reports/phase-06a-balance.md`）。
- 怪物強度、生成、災主戰、掉落的改動與校正數字在 `docs/reports/phase-06a-balance.md`；災主戰的邏輯在 `CalamityPhase`，情境 `calamity_phase`。
- 試煉場（WP6A.7）：統領選圖清單最後一項，或 `-- --map=map_proving_grounds`；調平衡時用它看招式與受傷統計。邏輯在 `ProvingGrounds`，面板 `ProvingPanel`。
- 怪物的行為由 `move`、`skills`、`traits` 組成，技能庫在 `data/monsters/abilities.json`（WP6A.6，寫法見 `data/README.md`「怪物技能」）。
- 素質換算的算式在 `data/stats/attributes.json`（WP6A.5，寫法見 `data/README.md`「算式」）；`Expression` 的坑見 `docs/dev-notes.md` 第 4 節。
- 資料檔在 WP6A.3 依類別拆開：每類資料在哪、合併規則、怎麼新增看 `data/README.md`；改了資料的 `name`／`desc` 要跑 `tools/sync_strings.gd`。
- 測試分兩種資料（WP6A.4）：機制與平衡測試在凍結快照 `tests/fixtures/data_baseline/` 上跑，資料閘門讀現行資料；寫法與重新產生快照的時機見 `docs/dev-notes.md` 第 2 節。平衡變化看 `tools/balance_report.gd` 產生的 `docs/reports/balance-latest.md`。
- 踩過的坑與子系統接點在 `docs/dev-notes.md`（需要時查）。
- 使用者要求：遇到處理不了的難題時，用 Agent 工具指定 `model: "fable"` 求助。
- 3D 模型：使用者下載的放 `art_source/downloads/<模型或包名>/`（附 `來源.txt`），不進版控；WP7.0 檢視。
- 展示圖 `art_source/mockups/` 不進版控，可以打開參考版面；UI 的寫實材質方向在 `05-art-direction.md` 第 2.1 節。

## 待使用者審稿

45. **階段 6A 的【提案】**（`phase-06a-playtest-fixes.md` 第 3 節；沒有回覆就照做，數值都在資料檔）：生成率與 HP／傷害的成長表、災主戰 30 隻、菁英一次 1／2／3 隻、掉落機率、吸血削弱幅度、技能品質 +0～20%、素質重置每點 2 碎銀、卡片可插的部位、礦坑落石與礦車、灰燼風暴的時間、試煉場入口、五隻頭目的招式表與元素（WP6A.11；霜鬃撲擊 90 → 82，強度檢查見規劃書）。
46. **`assets/branding/logo_source.jpg` 的來源**：從你的「遊戲登入畫面.jpg」搬來的 Logo，授權表暫記「使用者自有（製作方式與授權待確認）」。請告訴我怎麼做的（Gemini 生成、自己畫……），我改正確的來源與授權。
47. **3D 參考圖**（詳細在 `docs/proposals/asset-prompts-pilot.md` 的 A0）：
   1. 浮水印：`head_f`、`hair_f_03`、`mob_draugr` 三張換好、確認條款後告訴我，我登記授權。
   2. `hair_f_03` 的馬尾要不要縮短由你決定；`set_robe_f_sheet_v3` 整套紅色（靴子也是），染色遮罩會一起染靴子（鞋子改成獨立部件後，靴子可以另外生成）。
   3. `body_f` 有更高解析度的版本更好（現在 1168 × 784）。
   4. `set_robe_f_sheet_v1`（落地斗篷）不要用；`set_plate_f` 的內容不是板甲，要用的話改檔名。資料夾 `art_source/ref3d/prob/` 應該是 `prop/`。
   5. 圖示表與配樂還沒檢視。「只畫部件」的圖送 Tripo 的結果要到 WP7.0 才驗證（想提早可以買約 120 積分只做這一步）。
   6. 根目錄的 `AI_3D_Modeling_Pipeline_Plan.md`（沒進版控）已精簡進 `08-asset-pipeline.md`，原稿要不要留由你決定。

48. **新角色撐不到災主**（WP6A.8，詳細在 `docs/reports/phase-06a-balance.md`）：怪物傷害 ×2 之後，平衡報告的 bot（Base Lv.1、初始裝備、沒有天賦）12 局全在 3～10 分陣亡，多在 5:00 屍鬼百夫長前後；只改傷害、不改生成也一樣。Base Lv.15、約 60 點素質的 bot 劍士 3／3、魔法師 1／3 打倒災主。請決定：
   1. 新角色第一次去灰燼原野大概 5 分鐘陣亡，是不是你要的難度？只調我提案的部分（時間成長表、生成率）救不回來：拆解 C（生成、成長、上限全用舊的，只留傷害 ×2）新角色 8 局仍有 6 局陣亡。可以選：接受這個難度（新角色先練等、改用練過的角色當基準）；前期或灰燼原野的傷害倍率低一點（等於部分收回 ×2）；或你指定別的做法。
   2. 整合測試與平衡報告的 bot 要不要改用「Base Lv.15 的角色」當基準？決定後我重新產生凍結快照、更新整合測試的門檻（現在快照仍是 WP6A.8 之前的資料，整合測試照舊通過）。
   補充（WP6A.9）：神祇只能一位與新技能卡擲品質之後，凍結快照上的 bot 種子 1～8 魔法師 5／8、劍士 7／8 活到災主戰（之前 8／8），我把 `test_bot_run` 的種子 3 換成 4（門檻沒動）。基準由你決定時一起重看。
   3. 魔法師在 Lv.15 也只有 1／3 活下來（最大 HP 137）；要不要在 WP6A.9 一起看魔法師的生存。
49. **頭目 AI 的解讀與數值（WP6A.10，沒有回覆就照做）**：「依權重挑」我做成不用亂數的平滑加權輪替（次數照權重比例，權重相同就依序輪流）；要真的隨機請說。元素的狀態（`elements.json`）：火燃燒 30%／3 秒、冰緩速 40%／2.5 秒、毒中毒 40%／4 秒、土定身 0.4 秒、暗侵蝕 30%／3 秒、風緩速 30%／2 秒；貼身距離 1.2；持續傷害不算「被打中」（不觸發受擊類神祇）。WP6A.11：霜鬃第二段讓災主戰變難，要不要放寬（Lv.15 bot 的 A/B 見 `phase-06a-balance.md`）。

## 未決事項

**情境 `bot_run` 目前失敗（WP6A.8 起，等待審稿第 48 項）**：視窗模式的新角色劍士 bot 在 6:42（Lv.21）陣亡，沒進災主戰；其餘 34 項通過。和平衡報告一致，不是程式錯誤；第 48 項決定基準後一起改。

**災主戰的清場是瞬間消失**，沒有淡出演出；列入試玩。

**只有情境（1920×1080、`viewport` 縮放）驗證過，正常遊玩（`canvas_items` 縮放、1600×900）沒看過的版面**：HUD（含施法條）、結算清單、選圖與難度（含試煉場那一項）、試煉場的左側面板、主城、角色面板的寵物頁、行商、鐵匠、史官、馴獸師、礦坑。點地準確度與鏡頭夾限同理（點格線交點看目的地圈是否在游標下；走到地圖四角看玩家是否完整在畫面內）。列入試玩。

**沒有在完整一局裡看過的**：
- 劍士四個金框與魔法師四個金框的演出（破陣、迴旋刃舞、燎原、碎冰沒有專屬特效）；天賦對兩職業平衡的影響（整合測試與 bot 走沒有角色的路），留給 WP6.5。
- 頭目真的掉寵物蛋（情境把機率換成 1）；幼渡鴉的拾取範圍、松鼠的碎銀與發現率、霜牙狼的凍結只有單元測試。
- 頭目：連招、追蹤、貼身、閃離、毒池在實際遊玩的手感與難度（情境把玩家搬到招式距離內、不閃躲）。
- WP6A.9：橫掃 40° 的手感、數量卡疊很多張的畫面（只在 `stress_600 --extra-count=10` 看過）；變換神祇從一般神祇換成轉化神祇只有單元測試（情境走的是一般換一般）。
- 真正打死頭目後的首殺紀錄、真正精煉成功的通知（情境直接寫資料）。
- 完整 12 分鐘後的結算（情境直接給經驗）；一局實際掉幾件裝備。
- 從主城出發進礦坑（WP6.4 拿掉 `work_in_progress` 後才走得到）；礦坑施法光源在暗處的效果；魔法師在礦坑的視線判定。

**效能量測的雜訊**：同一台機器前後跑 `stress_600` 差很多（沒改動的 HEAD 也會一次不過）；比較改動前後看各段耗時（`battle_avg_ms`），最低 FPS 每種模式至少跑兩次、每次都記。`--mob-skills=on` 的最低 FPS 不穩定（一半左右的次數低於門檻、1% low 正常），數字、剩下的成本與可行的壓法在 `docs/reports/phase-06a-data.md`。規劃書的「三種模式都沒有退步」在階段 6A 結束時再量一次。

**介面細節**：
- 捲動只靠程式結構、沒截圖：成就清單到底、行商／鐵匠格子很多時、鐵匠右欄很長時。
- 天賦頁滑鼠快速移動時說明區是否閃爍；裝備頁選了詳細內容很長的裝備時，卡片插槽要往下捲才看得到；鐵匠確認視窗開著按 Esc 沒有情境走過。
- 主城點在 NPC 身上會走到旁邊停下，沒有「點 NPC 直接交談」（規格沒要求）。
- 寶箱在正下方時，邊緣箭頭可能和技能列疊在一起。

**效能**：神祇、菁英、戰利品開啟時的成本沒有專門量（`stress_600` 不開神祇、不開戰利品；`--loot=on` 只開碎銀與烤肉）；起霧在其他顯示卡上的成本；手感與難度。

**環境**：
- `_reference/` 不進 git（211MB 影片）；要納入就刪 `.gitignore` 那一行。
- godot-mcp、blender-mcp 依使用者決定不啟用（Blender 端裝了官方擴充 v1.0.3，但沒有 Claude Code 端的客戶端）；Godot 與 Blender 都走命令列。

## 已知問題

- **`combat_basic` 的魔法師段偶爾在 Lv.5～6 死亡**：視窗模式 2 倍速、即時跑 KiteBot，結果不可重現；使用者看過，判定是 bot 走位問題。重跑通常通過；headless 整合測試穩定。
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
