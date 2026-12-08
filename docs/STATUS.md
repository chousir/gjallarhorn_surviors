# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
> worktree branch phase07-pilot 在階段 7試作 3D 模型(由agy執行)，所以有些東西 main 不用管，後續該 worktree 會合併回去 main，main 做到階段 6 結束就停。

## 目前位置

- **完成**：階段 1～6、3A、3B、6A～6G、WP6H.1～6H.4、6J。2026-12-08 規劃（D-26～D-28）。階段 6 的追溯表要試玩才能標已驗證（`phase-06-regression.md`）。
- **下一個工作包**：**WP6L.1**（`phase-06l-doc-sync-cleanup.md`）。
  - 順序：6L（4）→ 6M（7）→ 6N（5）→ 6O（7）→ 6P（3）→ 6K.1～6K.3 → 6H.5 → 6K.4 → 6H.6 → 6K.5 → 6H.7 → 6I → 6K.6、6K.7（`00-master-plan.md` 第 5 節）。
  - 玩法凍結點：里程碑 A 結束。
- **規格優先序**（D-27）：根目錄企劃（`MODIFY.md` 等 6 份）＞ `docs/design` ＞ `docs/plans` ＞ backlog。
  - 6L.1、6L.2 同步之前，設計文件和根目錄企劃衝突的段落，以根目錄為準。
  - 6L～6P 共用的施工鐵則與 M-xx 對照表：`phase-06l` 第 1～3 節。
- **範圍**（使用者 12-08）：
  - 2 轉只做介面，不能轉職。
  - 地圖只做到第 2 章。
  - 其餘照企劃改。
- **12-08 已決定**：
  - 頭目時間不動，事件自動平移。
  - 礦坑 GS 260 只當建議值。
  - 長矛、符文書刪除並退款；T3～T4、+7 以上不追溯。
  - 6K 核准。
- **熔角銘文**（SX-43）：有角色才 `arm_inscription`（bot 不放）；NPC 台詞 `HubLines`。
- **動態事件**：現在仍是 6J.5 的舊版。
  - `EventDirector` 的號角與火盆，`events` 缺欄位就照舊行為。
  - 6O.2、6O.3 會整個改寫，並刪掉舊參數。
- **輕量怪物機制**（SX-41）：`fog`、`carts` 只給頭目；頭目對戰用 `MapHazards.set_paused`（新的地圖危險要接上）。
- **存檔**：帳號 v3（`SaveMigrator.ROSTER_6J`）、角色 v1。6L.3 起的升版計畫在 `phase-06l` 第 6 節。
- **一般怪**：可略過 `behave`（`type_sleepy`）；新技能種類要看 `dev-notes.md` 第 5 節。
- **頭目對戰**（`boss-duel.md`，6J.4 重跑）：
  - HP 照前身接；**災主 HP 是暫定值**，6P.3 的新基準之後由 6H.5、6H.6 重量。
  - **厄斯克：會閃的 bot 18 場陣亡 13**。
- **頭目連續技**（SX-40）：`sequences`（`data/README.md`）；現行頭目還沒有連續技。
- **階段門檻**：`EnemyManager.hp_floors`，只由 `BossController` 設定；扣怪物 HP 一律走 `EnemyManager.damage`，被擋下的量記在 `HitLog.voided`。
- **屬性與種族**（SX-38）：
  - 相剋用 `TypeMultipliers`；新的傷害路徑要給 `HitLog.strike` 屬性（M-26）。
  - 抗性用 `PlayerResists`。
- **鏡頭**：`ViewFrame`（半寬只經 `ViewFrame.half_from`，有閘門）；生怪讀 `Arena.view_frame()`。
- **閃避**（SX-37）：
  - `DodgeRules`、`PlayerMotor.try_dodge`；無敵看 `is_invulnerable()`。
  - 承傷只有 `Battle._take_hits`、`_take_status_ticks`、`MapHazards.apply_player_hits` 三處；新的扣血路徑要接上。
  - bot 門檻 `bot_dodge`。
- **掉落**：卡片另乘發現率（上限 `caps.card_discovery`）；「？？？」看 `PetKeeper.source_known`。
- **寵物**：只做輔助（閘門 `pet_effect_problems`）。
- **曲線與上限**：`data/stats/curves.json`；新增資料欄位先補 `docs/schema/`（閘門 `test_gate_schema`）。
- **階段 7**（`phase-07-art-3d.md`，D-19）：
  - Tripo 積分 3,000。
  - 開工前要你把 `10-agy-props-addendum.md` 複製到 AGY 的工作區；6L.2 改版後要再複製一次。
- **怪物特性**（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）。
- **地圖危險**：`MapHazards`（礦車、落石、軌道、濃霧、水坑）不傷怪；地圖檔的 `hazards`、`rules`。
- **測試資料分兩種**：凍結快照 `tests/fixtures/data_baseline/`（2026-12-08 重凍，已有 7 個檔和現行資料漂移），以及現行資料（`dev-notes.md` 第 2 節）。
- **`battle.gd` 已 987／1000 行**：新系統一律做成 helper。

## 待使用者審稿

- **`story.md` 兩行舊文字**（灰燼邊疆「灰泥坑 −35%」、礦坑「溢流熔岩溝」）：和你 12-05 的決定衝突，遊戲照 12-05 做（水坑 ×0.8、不做熔岩溝）。檔案是你的，請你修，或授權我加註。
- **`AGENTS.md`**：CLAUDE.md 的舊副本，沒進 git。若有別的代理讀它，就成了第二份規則；請你刪除，或授權我重產。
- 2026-12-03 使用者已定：6D～6I 與階段 7 其餘的【提案】、【待決定】照預設做（不用再問）。
- **WP6J.2【提案】**（`phase-06j-roster.md`）：
  - 灰燼屍鬼成群、HP 30、經驗 1.3，權重照隻數換算。
  - 偏離規劃書：灰霧獵殺者扇形 ×2、祭司齊射 ×3 被閘門擋下；巨像撲擊改單發。
- **WP6J.3【提案】**：
  - 礦工併入蝙蝠與屍鬼，HP 60、經驗 1.6；盾衛 HP 240 × 堅甲。
  - 偏離規劃書：鑽探機甲旋掃 ×2 改單發。
- **WP6J.6 台詞與碑文**：`NPC_*_LINE_*`、`UI_EVENT_INSCRIPTION_*`。【提案】殘碑 1:00 出現、圈半徑 3、累計 2.5 秒。
- **WP6J.7 文案**：職業說明第一句、10 個成就名稱。成就會在 6N.5 依新成就表重排。
- **WP6E.8【提案】**：閃避無敵中被元素招式打到時，定身、緩速照樣上身，持續傷害不上身。

## 未決事項

**平衡的觀察項**：6P.3 之後重量。
- 頭目 HP 約 10 倍後，未練角色 6 局有 5 局在 2:57～8:08 陣亡。
- 6J.4 矩陣：預設難度各 16／18；滑桿 0.5／1.0 的通關數 14／72。
- 擊殺時間目標改以 6K 的 R 級為準。

**情境**：只重跑改到的（全跑基準 2026-11-29）。

**效能量測的雜訊**：`stress_600` 看各段耗時；最低 FPS 每種模式至少跑兩次，每次都記；前後對照要同一天跑（機器狀態可能差 10%）。

**試玩項目（只看過截圖或單元測試）**：
- 頭目預讀：脈動、起手預告、換階段閃爍；作廢數字。
- 屬性的黃字、灰字；卡片翻面。
- 閃避：4 公尺、4 秒、0.25 秒的手感；空白鍵、左 Shift。
- 鏡頭：拖曳、滾輪、Q／E；礦坑小地圖；點地準度。
- 1600×900（`canvas_items`）的版面：HUD、結算、選圖、主城各面板。
- 6C、6D 試玩清單：災主戰、重置、掉率與蛋、寵物效果、外框。
- 完整一局：首殺、精煉成功通知、12 分鐘結算、實際掉落；從主城進礦坑。
- 6J：屍鬼成群、礦工 60 HP、新頭目預警、餘燼與熔岩池、德瓦林執念。
- 濃霧與水坑；礦坑的溜怪與礦車。壓力測試曾出現單幀 638 ms 與 41 ms（原因未驗證）。

**介面細節**：
- 工作台：滑桿手感、讀檔、寫回未驗證。
- 捲動沒截圖：成就清單、行商與鐵匠的格子。
- 寶箱、火盆在正下方時，邊緣箭頭會疊在技能列上。

**效能**：神祇、菁英、戰利品開啟時的成本沒有專門量；起霧在其他顯示卡上的成本。

**環境**：
- `_reference/` 不進 git（211MB）。
- godot-mcp、blender-mcp 不啟用。
- `check.ps1` 的 gdformat 也會掃 `.claude/worktrees/`。
- main 領先 origin 130 個 commit 以上，都沒有 push。

## 已知問題

- **`combat_basic` 的魔法師段偶爾在 Lv.5～6 陣亡**：KiteBot 走位問題，不可重現。
- **英靈彈在很近的目標旁可能繞圈**（未驗證）：`ProjectileManager` 已有隨距離加快轉向的係數。
- **`stress_600` 從 HUD 完整版起慢了一點**：仍遠高於 60 FPS。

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
