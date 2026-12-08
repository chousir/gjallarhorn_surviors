# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
> worktree branch phase07-pilot 在階段 7試作 3D 模型(由agy執行)，所以有些東西 main 不用管，後續該 worktree 會合併回去 main，main 做到階段 6 結束就停。

## 目前位置

- **階段**：1～6、3A、3B、6A～6G、WP6H.1～6H.4、6J 完成（階段 6 的追溯表要試玩才能標已驗證，`phase-06-regression.md`）。
- **下一個工作包**：**WP6H.5**（`phase-06h-boss-challenge.md`）。順序 6H（剩 3）→ 6I（22）→ WP7.0；玩法凍結點仍是 6I 結束。
- 裝備與神祇名稱以 `equipment_cards_items.md` 為準（12-08 使用者）。
- 熔角銘文（SX-43）：有角色才 `arm_inscription`（bot 不放）；NPC 台詞 `HubLines`。
- 動態事件（SX-42，`03-formulas.md` 第 19 節）：`EventDirector` 的號角（等待／進行）與火盆；`events` 新欄位沒寫照舊行為（快照的測試靠這個）。
- 輕量怪物機制（SX-41，`03-formulas.md` 第 30 節）：`fog`、`carts` 只給頭目；頭目對戰用 `MapHazards.set_paused`（新的地圖危險要接上）。
- 換血：帳號檔第 3 版 `SaveMigrator.ROSTER_6J`；舊 ID 只留在對照表、`legacy_roster` 夾具、報告、規劃書。
- 一般怪可略過 `behave`（`type_sleepy`）：新技能種類要看 `dev-notes.md` 第 5 節。
- 頭目對戰（`boss-duel.md`，6J.4 重跑）：HP 照前身接，**災主 HP 暫定**，6H.5／6H.6 重量。**厄斯克會閃 18 場陣亡 13**（比德瓦林難），見 `phase-06j-roster.md` 收尾。
- 頭目連續技（SX-40）：`sequences`（`data/README.md`）；現行頭目還沒有連續技。
- 階段門檻：`EnemyManager.hp_floors`（只由 `BossController` 設），扣怪物 HP 一律走 `EnemyManager.damage`；被擋的量 `HitLog.voided`。
- 屬性與種族（SX-38）：相剋 `TypeMultipliers`（新的傷害路徑要給 `HitLog.strike` 屬性）；抗性 `PlayerResists`。
- 鏡頭：`ViewFrame`（半寬只經 `ViewFrame.half_from`，有閘門）；生怪收 `Arena.view_frame()`。
- 閃避（SX-37）：`DodgeRules`、`PlayerMotor.try_dodge`；無敵 `is_invulnerable()`，承傷只有 `Battle._take_hits`、`_take_status_ticks`、`MapHazards.apply_player_hits`（新的扣血路徑要接上）。bot 門檻 `bot_dodge`。
- 掉落：卡片另乘發現率（上限 `caps.card_discovery`）；「？？？」看 `PetKeeper.source_known`。
- 寵物只做輔助（閘門 `pet_effect_problems`）。
- 曲線與上限 `data/stats/curves.json`；新增資料欄位先補 `docs/schema/`（閘門 `test_gate_schema`）。
- 階段 7（`phase-07-art-3d.md`，D-19）：Tripo 積分 3,000（不做三項刪減）。開工前要你把 `10-agy-props-addendum.md` 複製到 AGY 的工作區。
- 怪物特性（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）。
- 地圖危險：`MapHazards`（礦車、落石、軌道、濃霧、水坑），地圖檔 `hazards`、`rules`。
- 測試分兩種資料：凍結快照 `tests/fixtures/data_baseline/`（2026-12-08 重凍）與現行資料（資料閘門、`test_boss_duel`；`dev-notes.md` 第 2 節）。

## 待使用者審稿

- **階段 6K 規劃（D-26，`phase-06k-adversarial-levels.md`）**：測試角色三級、拚命 bot、對抗記分板、關卡攻防。核准前不做；第 12 節 5 個【待決定】。
- **`MODIFY.md`**（你 12-07～08 的企劃差異 M-01～，含 `classes.md`、`equipment_cards_items.md`）：還沒排進任何規劃；要納入哪些、排在哪裡請你決定（照範圍控制，先不實作）。
- 2026-12-03 使用者已定：6D～6I 與階段 7 其餘的【提案】、【待決定】照預設做（不用再問）。6J 的【提案】隨規劃核准照預設做；裝備改名的名單在 WP6J.7 給你審。
- WP6J.2【提案】（`phase-06j-roster.md`）：灰燼屍鬼成群、HP 30、經驗 1.3，權重照隻數換算（規劃書寫「總權重不變」會讓怪群總血量約 2.5 倍）。偏離規劃書：灰霧獵殺者的扇形 ×2、祭司的齊射 ×3 公平性閘門擋下沒做；巨像第二階段撲擊 ×3 改單發；獵殺者、祭司沒有召喚、衝鋒、閃離。
- WP6J.3【提案】：礦工併入蝙蝠與屍鬼，HP 60、經驗 1.6，權重照隻數換算（開局約硬 1.5 倍）；盾衛 HP 240 × 堅甲。偏離：鑽探機甲旋掃 ×2 被閘門擋下改單發。
- WP6J.5【提案】（`phase-06j-roster.md`）：45 秒間隔只套號角與火盆（圍攻潮等仍 12 秒）；火盆 1:15 起每 150 秒、最多 4；號角沒人理 40 秒沉寂、開始後 40 秒沒守滿算失敗；震波擊退 4、暈眩 1 秒；漸暗戶外 ×0.25、礦坑 ×0.5。
- **WP6J.6 台詞與碑文**（`zh_TW.csv` 的 `NPC_*_LINE_*`、`UI_EVENT_INSCRIPTION_*`；截圖在 `deeps_inscription` 等情境）。【提案】殘碑 1:00 出現、無時限、災主戰中也能讀；圈半徑 3、累計 2.5 秒；碑文停 6 秒。驚嘆號與交付不做（backlog）。
- **WP6J.7 文案**：職業說明第一句、10 個成就名稱（規劃書 WP6J.7 施工結果）。
- WP6E.8【提案】：閃避無敵中被元素招式打到：定身、緩速照樣上身，**持續傷害不上身**（總量照實際受到的傷害算，無敵時 0）；迴避照擲（`03-formulas.md` 第 25 節）。

## 未決事項

**平衡的觀察項**（等試玩回饋）：**頭目 HP 約 10 倍後（WP6H.4），未練角色（Lv.1）6J.2 換血後 6 局有 5 局在 2:57～8:08 死亡**，多半死在 2:30 的頭目之後（`balance-latest.md`）；擊殺時間目標是對練過的範本角色定的，第一局打不倒第一隻頭目，要不要給新角色另一條曲線請你看。**WP6J.4 矩陣（6H.3、6H.4、換血加在一起）**：預設難度各 16／18（守護劍士打不倒災主），**滑桿 0.5／1.0 通關 42 → 14／72**（`phase-06j-roster.md` 收尾）。

**事件（WP6J.5）**：未練角色打不倒頭目，`avoid_bosses` 讓號角幾乎不出現；未練劍士 3 局全滅（前 1 局活著，種子雜訊大）；`test_boss_duel` 兩項 avoid 進 `KNOWN_GAPS`，6H.5 重跑對戰。

**情境**：只重跑改到的（全跑基準 2026-11-29）。

**效能量測的雜訊**：`stress_600` 看各段耗時（`battle_avg_ms`），最低 FPS 每種模式至少跑兩次、每次都記（`phase-06a-data.md`）；前後對照要同一天跑（機器狀態差 10%）。

**頭目預讀（試玩）**：身體脈動、起手預告的方形、換階段閃爍與鏡頭震動的辨識度（只看過截圖）。階段門檻：深灰的作廢數字（同一位置的會疊在一起）好不好認；出招中停在門檻上會不會覺得卡。

**屬性（試玩）**：弱點黃字、被剋灰字的辨識度；卡片頁的翻面卡（`CardFace`）。

**閃避（試玩）**：4 公尺／冷卻 4 秒／無敵 0.25 秒的手感；無敵中身體泛淡藍光好不好認；空白鍵、左 Shift 只有情境送過事件；殘影與光柱的辨識度（情境是放慢截圖）。

**鏡頭（試玩）**：拖曳、滾輪、Q／E、WASD 相對鏡頭、設定三項沒用真的滑鼠鍵盤試過；拉到上限時剛生的怪身體露出最多 19 像素（`camera_orbit`）；礦坑小地圖的梯形對比、主城低俯角時建築擋人、yaw 任意時點地的準度。

**只在情境（1920×1080）看過、正常遊玩（1600×900、`canvas_items`，情境加 `--scale=canvas_items`）沒看過的版面**：HUD（含施法條）、結算清單、選圖與難度（含試煉場）、試煉場左側面板、主城、寵物頁、行商、史官、馴獸師、礦坑；點地準確度同理。列入試玩。

**沒有在完整一局裡看過的**：
- 6C、6D 試玩清單（`phase-06c-review-fixes.md`、`phase-06d-review-fixes.md`）：神祇卡變少與同組道具互斥、災主戰不清場與 10 隻、重置 100 碎銀、掉率與蛋 10%（打倒來源怪才顯示、頭目掉蛋）、寵物效果（只有單元測試）、怒吼冷卻 30 秒、外框與災主脈動、頭目連招貼身閃離毒池與扇形；金框技能沒有專屬特效。
- WP6A.9：橫掃 40° 的手感、數量卡疊很多張的畫面；一般神祇換成轉化神祇只有單元測試。
- 真正打死頭目後的首殺紀錄、真正精煉成功的通知（情境直接寫資料）。
- 完整 12 分鐘後的結算（情境直接給經驗）；一局實際掉幾件裝備。
- 從主城出發進礦坑完整一局（解鎖：戰備值 150 + 通關灰燼邊疆）；鑽地、堅甲、餘燼的手感；礦坑施法光源在暗處的效果；魔法師在礦坑的視線判定。
- WP6J.2～6J.3：灰燼屍鬼成群、礦坑礦工 60 HP 的手感；新頭目的預警、火藥桶餘燼與熔岩池在實際遊玩好不好認；德瓦林執念變難（矩陣守護劍士打不倒）。
- WP6B.6：數量卡到上限的節奏、投射物技能「目標」（必定穿透）的手感；數量卡不再附帶傷害。
- WP6B.8：雙效神祇、藥水只在情境 `fortune_potions` 看過；完整一局的藥水頻率、三色好不好分、結算的「等級差」實際數字。
- WP6J.5：號角自願接戰的節奏、倒退速度、震波；火盆的漸暗會不會太暗、點燃後菁英的難度（6J 試玩清單第 3、4 項）。
- WP6C.2 濃霧：出現頻率、霧的濃淡（每層 0.4）、霧裡突然冒出怪的感覺；水坑會不會太煩、灰盒好不好認。霧裡藏住的怪**仍會洩漏位置**：打中牠的傷害數字、技能特效、牠射出的投射物照常顯示。
- 礦坑：溜怪難度、礦車與落石的預警與扣 20%；壓力測試出現過一幀 638 ms（原因未驗證）；6J.3 優化後 4 次有 1 次單幀 41 ms。

**介面細節**：
- 調參工作台只在 Edge headless 截圖看過各分頁；拖滑桿的手感、「讀取 data 資料夾」、下載、「寫回 data 資料夾」沒有驗證（列入試玩）。
- 捲動只靠程式結構、沒截圖：成就清單到底、行商／鐵匠格子很多時。
- 天賦頁滑鼠快速移動時說明區是否閃爍；裝備頁選了詳細內容很長的裝備時，卡片插槽要往下捲才看得到；鐵匠確認視窗開著按 Esc 沒有情境走過。
- 寶箱、火盆在正下方時，邊緣箭頭會疊在技能列上（`brazier_event` 01 看到）。

**效能**：神祇、菁英、戰利品開啟時的成本沒有專門量（`stress_600` 不開神祇、不開戰利品；`--loot=on` 只開碎銀與烤肉）；起霧在其他顯示卡上的成本；手感與難度。

**環境**：
- `_reference/` 不進 git（211MB 影片）；要納入就刪 `.gitignore` 那一行。
- godot-mcp、blender-mcp 依使用者決定不啟用；都走命令列。
- `check.ps1` 的 gdformat 也會掃 `.claude/worktrees/`（worktree 的檔沒排版時會失敗）。

## 已知問題

- **`combat_basic` 的魔法師段偶爾在 Lv.5～6 死亡**：視窗模式即時跑 KiteBot、不可重現；使用者判定是 bot 走位問題。
- **英靈彈在很近的目標旁可能繞圈**（未驗證）：固定轉向速率，照幾何推外側幾發打不到很近的目標。`ProjectileManager` 已支援隨距離加快的係數，要修就在 `mg_einherjar_bolts.json` 加欄位。先確認有沒有這個現象。
- **`stress_600` 從 HUD 完整版起慢了一點**（仍遠高於 60 FPS）；要再壓可以讓頭像框、增益列只在數值改變時更新。

## 試玩方式

```powershell
# 完整流程：標題 → 選角 → 主城（統領旁按空白鍵選圖出發；C 角色面板、X 回選角、Esc 選項）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path .
# 直接開遠征（預設劍士、灰燼邊疆）；-- --class=mage、-- --map=map_nidavellir_deeps
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn
# 直接開主城
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/hub/hub.tscn
```

正式存檔在 `%APPDATA%\Godot\app_userdata\<專案名>\save`。遠征中 F1 是除錯面板；右鍵拖曳轉鏡頭、滾輪縮放、中鍵／Home 重設、Q／E 旋轉。
