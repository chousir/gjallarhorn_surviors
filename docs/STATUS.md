# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
> worktree branch phase07-pilot 在階段 7試作 3D 模型(由agy執行)，所以有些東西 main 不用管，後續該 worktree 會合併回去 main，main 做到階段 6 結束就停。

## 目前位置

- **完成**：階段 1～6、3A、3B、6A～6G、WP6H.1～6H.4、6J、6L（M-xx 對照表與閘門；轉化神祇 12 位）、6M（報告 `phase-06m-combat.md`）、6N（帳號存檔 v8；報告 `phase-06n-economy.md`）；WP6O.0～6O.3（`VictoryLap`、`MudPools`、號角 `EventSchedule` 與 `BattleDraft.grant_free`、火盆 `BrazierLayout` 與 `RunState.grant_instant_levels`、礦石掉落 `GearDrops.KIND_ORE`）。細節看 git log。階段 6 的追溯表要試玩才能標已驗證（`phase-06-regression.md`）。
- **下一個工作包**：**WP6O.4**（`phase-06o-events-interactables.md`）。使用者 12-15：做到 6P 結束不停。
  - 順序：6O（8，含 6O.0）→ 6P（3）→ 6K.1～6K.3 → 6H.5 → 6K.4 → 6H.6 → 6K.5 → 6H.7 → 6I → 6K.6、6K.7（`00-master-plan.md` 第 5 節）。
  - 玩法凍結點：里程碑 A 結束。
- **規格優先序**（D-27）：根目錄企劃（`MODIFY.md` 等 6 份）＞ `docs/design` ＞ `docs/plans` ＞ backlog。
  - `docs/design` 的「2026-12-08 取代／修訂」框寫新規則與負責的 WP，框下的舊公式留到那個 WP 改寫。03 第 31 節列里程碑 A 的新系統。
  - M-xx 的進度在 `06-acceptance.md` 第 6 節；負責的 WP 完成時改狀態。
  - 施工鐵則與 M-xx 對照：`phase-06l` 第 1～3 節。
- **範圍**（使用者 12-08）：2 轉只做介面、不能轉職；地圖只做到第 2 章；其餘照企劃改。
- **12-08 已決定**：頭目時間不動；礦坑 GS 260 只當建議值；6K 核准。
- **動態事件**：號角已是 M-47 新版（開局時間軸、`events.global_gap` 給 6O.4 的侏儒共用：把侏儒時間加進 `EventSchedule.plan` 的 `taken`）；火盆開局全放（`EventDirector.clear_braziers()` 在第一步前呼叫就不放，情境與測試用）。互斥的火盆菁英用 `EventDirector.brazier_elite_uid`；倒下的判定是 HP 歸零時還在陣列裡（事件在 `EnemyManager.step` 之前跑）。
- **輕量怪物機制**（SX-41）：頭目對戰用 `MapHazards.set_paused`（新的地圖危險要接上）。
- **存檔**：帳號 v8（各步驟見 `phase-06l` 第 6 節的表）、角色 v2（`talent_layout`；目前版本在 `talents/rules.json` 的 `layouts`（劍士 3、法師 3），讀檔時不符就清空天賦並通知；改了哪個職業的天賦節點就把那個職業加 1）。沒穿武器的由 `GearLoadout.prepare` 補穿。
- **一般怪**：可略過 `behave`（`type_sleepy`）；新技能種類見 dev-notes 第 5 節。
- **頭目對戰**（`boss-duel.md`，6J.4 重跑）：
  - HP 照前身接；**災主 HP 是暫定值**，6P.3 的新基準之後由 6H.5、6H.6 重量。
  - **厄斯克：會閃的 bot 18 場陣亡 13**。6N.4 範本降到 10／10 後 `test_boss_duel` 武器流派打不倒（`KNOWN_GAPS` 由 6H.5 處理；6O.0～6O.1 加的都是閃避冷卻中被打中；6O.3 火盆直升後 4 隻擊殺時間過短、厄斯克打得倒了）。
- **階段門檻**：`EnemyManager.hp_floors`，只由 `BossController` 設定；扣怪物 HP 一律走 `EnemyManager.damage`，被擋下的量記在 `HitLog.voided`。
- **屬性與種族**（SX-38）：
  - 相剋用 `TypeMultipliers`；新的傷害路徑要給 `HitLog.strike` 屬性（M-26）。
  - 抗性用 `PlayerResists`。
- **鏡頭**：`ViewFrame`；生怪讀 `Arena.view_frame()`。
- **閃避**（SX-37）：`DodgeRules`、`PlayerMotor.try_dodge`、`is_invulnerable()`；承傷只有 `Battle._take_hits`、`_take_status_ticks`、`MapHazards.apply_player_hits`（新的扣血路徑要接上）；bot 門檻 `bot_dodge`。
- **曲線與上限**：`data/stats/curves.json`；新增資料欄位先補 `docs/schema/`（閘門 `test_gate_schema`）。
- **階段 7**（`phase-07-art-3d.md`，D-19）：Tripo 積分 3,000；`10-agy-props-addendum.md` 已改成 v3.1（12-08）：**請再複製一次到 AGY 的工作區**。
- **死亡效果**：`DeathFire`（餘燼的火、`mud` 泥坑）；清場要呼叫 `DeathFire.clear_ground`。
- **地圖危險**：`MapHazards`（礦車、落石、軌道、濃霧、水坑）不傷怪；地圖檔的 `hazards`、`rules`。
- **測試資料**：凍結快照 `tests/fixtures/data_baseline/`（12-09 重凍；`world/director.json` 刻意留舊版）與現行資料，見 `dev-notes.md` 第 2 節。
- **`battle.gd` 已 990／1000 行**：新系統一律做成 helper。
- **持續傷害**：`combat.json` 的 `statuses`；滿層與陣亡效果在 `DotEffects`。
- 換算項、碎冰、爆擊的接點在 `dev-notes.md` 第 5 節。

## 待使用者審稿

- **WP6M.7 要決定**：`stress_600 --statuses=on` 改成燃燒不疊滿後最低 FPS 仍是 41.4／35.1／42.2（門檻 45）：跳傷 60 秒燒死 4.2 萬隻（預設約 3100），補怪跟著多。選項：(a) 情境只上 1 層燃燒；(b) 情境的燃燒傷害改成燒不死；(c) 接受這個模式的門檻不適用。另外預設負載的灰燼最低 FPS 6 次中 1 次 44.7（基準 51.8～56.4），平均沒退步，細節在報告第 3 節。
- WP6N.1 的【提案】：上限放寬看通關 `map_gallehus_vault`（分支 A 的 ID）；礦石說明文字；限購照本機日期換日。
- WP6N.5 的【提案】：成就 13 項 27 點（規劃寫 10 項，照細項做）、里程碑 A 升不滿階段一（27 < 29）；首殺成就拿掉（首殺紀錄照記）；階段二條件 `map_jotunheim_crags`；遷移時已領清單照新表重建、傳頌點數重算（不保留舊點數）。
- WP6N.4 的【提案】：怪物等級（灰燼一般怪 6～8、頭目 8／9／9／10、災主 10；礦坑 16～18、18／19／19／20、災主 20；03 第 21 節）；範本角色 Base／Job 10（T1 綠 +4）、20（T2 藍 +4）；守護流派起手改堅忍（Job 10 點不到盾擊）。
- WP6N.2 的【提案】：已有的橘裝遷移時補成 3 個空槽；賣價不算插卡；卡片 GS 依怪物階級（一般／頭目／災主）。
- WP6M.6 的【提案】（03 第 14.2 節「每層怎麼讀」與表格）：Lv.1 = 精煉 0、每精煉一層加一次（上限仍 10）；各神祇每層的增量見 03 第 14.2 節。
- WP6M.5b 的【提案】（`07-talents.md` 第 7.7 節）：火矢／冰矢普攻仍是魔力彈、只換屬性並每下上 1 層燃燒／凍傷；熱浪、寒意上限 5 → 4。
- WP6M.4a、6M.4b 的【提案】：盾擊震擊、堅城、霸體反震（03 第 3.2 節）；熾刃共鳴、嗜血撕裂、狂戰怒吼（`07-talents.md` 第 3.6 節）。
- WP6O.0 的【提案】：拾取時間中升級不排三選一、不開寶箱、計時停住；放棄照通關算；怪被回收也取消預警。
- WP6O.2 的【提案】：號角開始後離圈、進度退回 0 就沉寂（算失敗；規格沒寫，舊的 40 秒時限已刪）；震波擊退 4 公尺（規格只寫 6 公尺震波）；被擋住時每秒再試、離下一支不到 35 秒就放棄；保底只把一張卡升到稀有；事件滑桿不再影響號角。快照 `world/director.json` 只手改號角段（新格式），其他照舊留給 6P。
- WP6O.3 的【提案】：火盆菁英 HP ×2.2 用「當時的菁英 HP」；獎勵裝備／T2 礦各半、地圖 1 也掉 T2 礦（深淵赤鐵礦）；間距放不下時每次放寬 2 公尺；邊緣箭頭每座都畫（不限 3 個）；快照 `world/director.json` 沒有火盆段（照舊不放）。
- WP6O.1 的【提案】：移速上限 `curves.enemy_speed` soft_cap(6.5, 8.0)；泥坑與水坑減速相乘；灰盒寬 = 碰撞半徑；擊退每步上限 0.5 → 0.4。礦車長速度 `monster.md` 4.8、資料 2.6，要改嗎？
- 12-03 已定：6D～6I 與階段 7 其餘的【提案】照預設做。

## 未決事項

**平衡的觀察項**：6P.3 之後重量。
- 頭目 HP 約 10 倍後，未練角色 6 局 5 局在 2:57～8:08 陣亡。
- 6J.4 矩陣：預設難度各 16／18；滑桿 0.5／1.0 的通關數 14／72。
- 擊殺時間目標改以 6K 的 R 級為準。

**情境**：只重跑改到的（全跑 11-29）。

**效能量測的雜訊**：最低 FPS 每種模式至少跑兩次；前後對照要同一天交錯跑（`perf.json` 的 `worst_frames` 記最慢 5 幀）。

**試玩項目（只看過截圖或單元測試）**：
- 頭目預讀：脈動、起手預告、換階段閃爍；作廢數字。
- 屬性的黃字、灰字；卡片翻面。
- 閃避：4 公尺、4 秒、0.25 秒的手感；空白鍵、左 Shift。
- 鏡頭：拖曳、滾輪、Q／E；礦坑小地圖；點地準度。
- 1600×900：HUD、結算、選圖、主城各面板。
- 6C、6D 試玩清單：災主戰、重置、掉率與蛋、寵物效果、外框。
- 6M.1：二重詠唱、魔力彈衰減的手感；溢位爆傷 tooltip。
- 6M.2：凍傷的霜白和受擊閃白分不分得出來；疊層後的燃燒、流血跳傷數字。
- 6M.4a：盾擊震擊、霸體反震（被打中才放）、烈焰爆斬 2 秒詠唱的手感與辨識度。
- 6M.4b：舊劍士存檔的天賦重置通知；狂戰怒吼時滿血也吃背水／血怒；嗜血撕裂疊層速度。
- 6M.5a：低 DEX 時暴風雪、雷霆的長詠唱節奏；新星 2.4 秒詠唱能否保命。
- 6M.6～6M.7：維達震擊、蘇爾特 5 連斬、神祇卡兩行；火法太脆？盾擊太強？
- 6O.0：10 秒拾取夠不夠；怪死後預警不打人。
- 6O.3：6 座火盆跑圖的節奏、+12 級會不會太快；6 個綠色邊緣箭頭吵不吵；火冠辨識度。
- 6O.2：號角三次的節奏（第二支 5:40～6:25 會不會和頭目 2 擠）；免費三選一保底稀有夠不夠；18～26 公尺遠不遠。
- 6O.1：超速怪的壓力；泥坑 ×0.65 的手感；5 公尺級頭目剛生成時頭頂會不會先入鏡。
- 6M.5b：讀舊法師存檔的天賦重置通知；碎冰箭頭繞過霜徑看不看得懂；火矢／冰矢普攻疊層速度（紫球分不出來）；燎原爆燃。
- 6M.3：清晨晴朗的層數深淺；爆燃、碎裂波吵不吵。
- 完整一局：首殺、精煉成功通知、12 分鐘結算、實際掉落；從主城進礦坑。
- 6J：屍鬼成群、礦工 60 HP、新頭目預警、餘燼與熔岩池、德瓦林執念。
- 6L.3～6L.4：舊存檔退款與天賦重置通知；法杖配盾；雙手劍間隔 1.00。
- 濃霧、水坑；礦坑溜怪與礦車。

**介面細節**：
- 工作台：滑桿手感、讀檔、寫回未驗證。
- 捲動沒截圖：成就清單、行商與鐵匠的格子。
- 寶箱、火盆在正下方時，邊緣箭頭疊在技能列上。
- 選角畫面的存檔通知多行時（`legacy_rework` 截圖 01 現在 5 行），通知列蓋到前兩個角色列。

**效能**：神祇、菁英、戰利品開啟時的成本沒量；起霧在其他顯示卡的成本；深淵偶爾一次流場重建 19.6 ms（`phase-06l-cleanup.md`）。

**環境**：
- `_reference/` 不進 git（211MB）。
- godot-mcp、blender-mcp 不啟用。
- `check.ps1` 的 gdformat 也會掃 `.claude/worktrees/`。
- main 領先 origin 130 個 commit 以上，都沒有 push。

## 已知問題

- **`combat_basic` 的魔法師段偶爾在 Lv.5～6 陣亡**：KiteBot 走位問題，不可重現。
- **英靈彈在很近的目標旁可能繞圈**（未驗證）：`ProjectileManager` 已有隨距離加快轉向的係數。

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
