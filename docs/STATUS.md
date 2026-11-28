# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。

## 目前位置

- **階段**：**6B 數值引擎與調參工作台**（`phase-06b-balance-engine.md`，6／12：WP6B.0～6B.5 完成）。階段 6 的工作包都完成（驗收清單只剩「追溯表的規格 ID 都是已驗證」，要使用者試玩 `phase-06-regression.md`）；階段 1～5、3A、3B、6A 也已完成。
- **下一個工作包**：**WP6B.6 數量卡**（規劃書第 7 節 B；卡片數量上限 3／4／4、+投射物永遠普通 +1、整數依品質與傳說 dual、「目標」詞條的必定穿透、每發最多穿 8 隻）。前面留下的接點見規劃書 WP6B.1～6B.5 的「實作紀錄」（`battle.gd` 已到 1000 行上限；整數詞條的 dual 用 `QualityModel.legendary_parts`）；平衡前後數字記在 `docs/reports/phase-06b-balance.md`。
- 曲線與上限：`data/stats/curves.json`（`Curves`、`StatCaps`）；資料 schema 在 `docs/schema/`，閘門 `test_gate_schema` 不准有 schema 沒記載的欄位（新增欄位先補 schema）。
- 階段 7 規劃書已依 D-19 重寫（2026-11-28，`phase-07-art-3d.md`）：WP7.0～7.7 是六軌首筆閘門，WP7.8～7.13 是量產；排在 WP6B.11 之後。第一次花 Tripo 積分在 WP7.5（約 40～60；六個閘門合計約 320～370）。開工前要你：處理第 47 項、把 `10-agy-props-addendum.md` 複製到 AGY 的工作區。
- WP6.5 定案：平衡報告 `docs/reports/phase-06-balance.md`（範本角色、矩陣、`RunBot` 會躲落石與礦車）；`test_bot_run` 用範本角色 `sw_weapon`／`mg_fire` 種子 2，角色檔凍結在 `tests/fixtures/balance_profiles.json`。
- 頭目 `BossController`、`MonsterCast`、`HazardField`、`PlayerStatuses`（元素 `elements.json`）。
- 卡片部位 `slots`（存檔 v2 遷移退回鑲錯的卡；之後改 `slots` 不會自動退）、`AttributeReset`、`TalentConditions`。
- 鐵匠 `SmithInfo`（失敗退卡 `returned_cards`）；施法條 `CastBarHud`（職業資料 `cast_bars`）。
- 礦坑的怪物特性（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）；情境 `deeps_boss`。
- 地圖危險：`MapHazards`（礦車 `GhostCarts`、落石 `Rockfall`、軌道 `RailNetwork`、灰燼風暴 `AshStorm`），地圖檔 `hazards`、`rules`；情境 `deeps_hazards`、`ash_storm`。
- 角色面板：固定 `PANEL_SIZE`；裝備頁 `EquipmentPage`、`SocketStrip`、`EquipCandidates`。情境加 `--scale=canvas_items` 看 1600×900。
- `GodSlot`（神祇一位）、`SkillQuality`。
- 平衡數字 `docs/reports/phase-06a-balance.md`（災主戰 `CalamityPhase`）；試煉場 `ProvingGrounds`（`-- --map=map_proving_grounds`）。
- 資料檔（怪物技能庫、素質算式、新增方式）看 `data/README.md`；改了 `name`／`desc` 要跑 `tools/sync_strings.gd`。
- 測試分兩種資料（WP6A.4）：機制與平衡測試在凍結快照 `tests/fixtures/data_baseline/` 上跑，資料閘門讀現行資料（`docs/dev-notes.md` 第 2 節）。平衡變化看 `docs/reports/balance-latest.md`。
- 使用者要求：遇到處理不了的難題時，用 Agent 工具指定 `model: "fable"` 求助。
- 展示圖 `art_source/mockups/`（不進版控）；UI 材質方向 `05-art-direction.md` 2.1。

## 待使用者審稿

55. **階段 7 規劃書的【提案】**（`phase-07-art-3d.md` 第 5 節；沒有回覆就照做，每一項都可以在對應的閘門推翻）：
   - Tripo 路線改成「H 系列高細節 + 專案重拓撲與烘焙」，P2 只當停損。這是我上網查證後的結論，見 `08-asset-pipeline.md` 8.1。
   - 預算的三項刪減：寵物只用免費模型、頭目由同類改造、非人形頭目的動作用 Blender。不刪的話約 1,920，超過 1,600 的分配線。
   - 面數表、陰影與層級的對策、GPU 監看門檻。

54. **階段 6B 的【提案】與解讀**（`phase-06b-balance-engine.md`；沒有回覆就照做，數值都在資料檔）：第 2 節「對使用者選擇的解讀」（「目標」詞條不給魔力彈、素質連續性測試用測試參數、調參指南的範圍）；第 3 節 20 項預設（吸血令牌桶、取整、範圍與射程曲線、武器品質倍率讀取時乘、頭目排除低品質後正規化、雙效神祇與藥水的名稱與數值、怪物等級）。第 18 項已決定（2026-11-28）：經驗加成不加到結算經驗，WP6B.8 實作。

45. **階段 6A 的【提案】**（`phase-06a-playtest-fixes.md` 第 3 節；沒有回覆就照做，數值都在資料檔）：生成率與 HP／傷害的成長表、災主戰 30 隻、菁英一次 1／2／3 隻、掉落機率、吸血削弱幅度、技能品質 +0～20%、素質重置每點 2 碎銀（「點」是返還的素質點，不是素質值：STR 12 + AGI 3 返還 27 點 → 54 碎銀）、卡片可插的部位、鐵匠右邊拿掉裝備詳細（詞綴與卡片只在左邊格子的滑鼠提示，WP6A.15）、礦坑落石與礦車（速度、預警光帶長度、扣玩家 20%／怪 30%、落石 12～18 秒）、灰燼風暴（3:00 起每 120 秒、20 秒、移速 −20%、霧與光的濃淡）、試煉場入口、五隻頭目的招式表與元素（WP6A.11；霜鬃撲擊 90 → 82，強度檢查見規劃書）。
51. **廢棄礦坑的【提案】（WP6.4，沒有回覆就照做）**：`data/monsters/nidavellir_deeps.json` 的數值與招式（頭目 4500～20000、災主 75000）、波次表、卡片 13 張、成就名稱、新種族「構造體」「龍族」、新特性（堅甲、鑽地、隱形、餘燼，01-spec SX-24）。鍛造師第 2 段的重擊從 2 處改成連 3 下（情境截圖要連招）；「強化小怪」沒做（backlog）。寵物蛋礦坑要不要掉請決定。
47. **3D 參考圖**：ref3d 現有的 12 張列在 `08-asset-pipeline.md` 第 7 節，WP7.0 開頭重新檢視；舊的細節在 `asset-prompts-pilot.md` A0。待處理：
   1. `head_f`、`hair_f_03`、`mob_draugr` 的浮水印與條款。
   2. `hair_f_03` 的馬尾長度由你決定。
   3. `body_f` 有更高解析度的版本更好。
   4. `set_plate_f` 的內容不是板甲，要用的話改名。
   5. 圖示表與配樂還沒檢視。
   6. 根目錄的 `AI_3D_Modeling_Pipeline_Plan.md` 原稿留不留。

49. **頭目 AI 的解讀與數值（WP6A.10，沒有回覆就照做）**：「依權重挑」做成不用亂數的平滑加權輪替；要真的隨機請說。元素的狀態（`elements.json`）：火燃燒 30%／3 秒、冰緩速 40%／2.5 秒、毒中毒 40%／4 秒、土定身 0.4 秒、暗侵蝕 30%／3 秒、風緩速 30%／2 秒；貼身距離 1.2；持續傷害不算「被打中」（不觸發受擊類神祇）。WP6A.11：霜鬃第二段讓災主戰變難，要不要放寬（Lv.15 bot 的 A/B 見 `phase-06a-balance.md`）。

50. **礦坑的效能門檻**：換成礦坑自己的怪後 `stress_600 --map=deeps` 兩次都過（最低 52.4／49.0，`phase-06-deeps.md` 第 7 節），我認為不必再處理，請確認。


## 未決事項

**平衡的觀察項**（WP6.5，等試玩回饋）：冰流派在礦坑最弱（2／5）；狂怒在高滑桿遙遙領先（礦坑滑桿 1 只有它通關）；挑釁加了傷害後佔守護 37～51%。

**情境**：43 個 2026-11-27 全跑通過（`phase-06-regression.md`）。之後各工作包重跑通過的見 git log（WP6.5 的 12 個；WP6B.3～6B.5 改到的 `character_panel`、`status_showcase`、`equip_compare`、`boss_ai`、`hud_stats`、`proving_grounds`、`combat_basic`、`sw_skills`、`mg_skills`、`skills_showcase`、`talent_swordsman`、`talent_mage`、`levelup_ui`、`move_basic`、`ash_storm`、`smith_refine`）；其餘沒有重跑。WP6B.11 重定基準後要全跑一次。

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
- `levelup_ui/01b_cast_card.png`：烈焰爆斬的說明有三行時，卡片底部的「普通」超出卡框、壓到重抽列（WP6B.4 收尾時看到，未確認是否原本就有）。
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
