# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
>
> **進行中（2026-12-16 暫停）：把 `phase07-tripo` 合併回 main**，在分支 `cc/merge-phase07` 上做，還沒合進 main、還沒推。照使用者的 02 號 prompt。
> - 已提交：合併 `4f538df`、第一章怪物改成 6J 的 ID（repo 與 `D:\game_assets`）`06be514`、正式模型接進戰鬥畫面（預設關閉）`3d8643d`、原始檔只認 `EG_ART_SOURCE` 與新閘門 `211f1dc`、6I 對齊定稿地圖（13 條對不上的規則在 `phase-06i` 第 10 節，待使用者決定）。
> - 還沒做：原始檔路徑與階段 7 文件改成現況、`CLAUDE.md` 文件地圖、整理本檔；`stress_600` 對照與情境截圖；報告 `docs/reports/phase07-merge.md`；合進 main、push、打 archive tag；刪除專案內與 `D:\game_assets` 重複的檔（**一個都還沒刪**）。

## 目前位置

- **完成**：階段 1～6、3A、3B、6A～6G、WP6H.1～6H.4、6J、6L（M-xx 對照表與閘門；轉化神祇 12 位）、6M（報告 `phase-06m-combat.md`）、6N（帳號存檔 v8；報告 `phase-06n-economy.md`）；6O（報告 `phase-06o.md`）、6P（報告 `phase-06-rework.md`）。細節看 git log。階段 6 的追溯表要試玩才能標已驗證（`phase-06-regression.md`）。
- **下一個工作包**：**WP6K.1**（`phase-06k-adversarial-levels.md`）。**使用者 12-15：先停，等使用者 merge 階段 7 的分支、給指示後才開工。**
  - 順序：6K.1～6K.3 → 6H.5 → 6K.4 → 6H.6 → 6K.5 → 6H.7 → 6I → 6K.6、6K.7（`00-master-plan.md` 第 5 節）；里程碑 A 結束時玩法凍結。
- **規格優先序**（D-27）：根目錄企劃（`MODIFY.md` 等 6 份）＞ `docs/design` ＞ `docs/plans` ＞ backlog。
  - `docs/design` 的「2026-12-08 取代／修訂」框寫新規則與負責的 WP，框下的舊公式留到那個 WP 改寫。03 第 31 節列里程碑 A 的新系統。
  - M-xx 的進度在 `06-acceptance.md` 第 6 節；負責的 WP 完成時改狀態。
  - 施工鐵則與 M-xx 對照：`phase-06l` 第 1～3 節。
- **範圍**（12-08）：2 轉只做介面、不能轉職；地圖只到第 2 章；其餘照企劃。
- **12-08 已決定**：頭目時間不動；礦坑 GS 260 只當建議值；6K 核准。
- **動態事件**（M-47）：測試用 `clear_braziers()`、`clear_gnomes()` 關掉；侏儒看 `EnemyManager.hit_count_kills`；事件怪前綴 `evt_`。局外碎銀 `RunState.home_silver`。
- **輕量怪物機制**（SX-41）：頭目對戰用 `MapHazards.set_paused`（新的地圖危險要接上）。
- **場地互動物件**（SX-46）：`battle.interactables`（`MapInteractables.attach`）；新的玩家範圍攻擊用 `MapInteractables.circle`／`line` 接上；引爆的在 `step_triggered`（觸發後的下一步）；傷害來源的名稱用 `DamageReport.name_key`。
- **職業階段**（M-21）：`JobTier`（`job_tier`、`active_slots`）、`TalentTiers`（2 轉樹的欄位與點數池）、`GameData.get_promotion`；2 轉職業的 `available` 是 false。
- **存檔**：帳號 v8（`phase-06l` 第 6 節）、角色 v2（`talents/rules.json` 的 `layouts`：改了哪個職業的天賦節點就把它加 1，讀檔不符就清空天賦並通知）。
- **頭目對戰**（`boss-duel.md`）：
  - **災主 HP 是暫定值**，由 6H.5、6H.6 依新基準重訂（8 隻頭目裡 7 隻殺得太快）。
  - **厄斯克：會閃的 bot 18 場陣亡 13**。`test_boss_duel` 的 `KNOWN_GAPS` 由 6H.5 處理（6O.0～6O.1 加的是閃避冷卻中被打中；6O.3 火盆直升後 4 隻擊殺時間過短）。
- **階段門檻**：`EnemyManager.hp_floors`，只由 `BossController` 設定；扣怪物 HP 一律走 `EnemyManager.damage`，被擋下的量記在 `HitLog.voided`。
- **屬性與種族**（SX-38）：
  - 相剋用 `TypeMultipliers`；新的傷害路徑要給 `HitLog.strike` 屬性（M-26）。
  - 抗性用 `PlayerResists`。
- **閃避**（SX-37）：`DodgeRules`、`PlayerMotor.try_dodge`、`is_invulnerable()`；承傷只有 `Battle._take_hits`、`_take_status_ticks`、`MapHazards.apply_player_hits`（新的扣血路徑要接上）；bot 門檻 `bot_dodge`。
- **鏡頭** `ViewFrame`。**曲線與上限**：`data/stats/curves.json`；新增資料欄位先補 `docs/schema/`（閘門 `test_gate_schema`）。
- **階段 7**（`phase-07-art-3d.md`）：Tripo 積分 3,000；`10-agy-props-addendum.md` 已改成 v3.1（12-08）：**請再複製一次到 AGY 的工作區**。
- **死亡效果**：`DeathFire`（餘燼的火、`mud` 泥坑）；清場要呼叫 `DeathFire.clear_ground`。
- **地圖危險**：`MapHazards`（礦車、落石、軌道、濃霧、水坑）不傷怪；地圖檔的 `hazards`、`rules`。
- **測試資料**：凍結快照 `tests/fixtures/data_baseline/`（`dev-notes.md` 第 2 節）。
- **`battle.gd` 已 999／1000 行**：新系統一律做成 helper。
- **持續傷害**：`combat.json` 的 `statuses`；滿層與陣亡效果在 `DotEffects`。
- 一般怪的 `type_sleepy`、新技能種類、換算項、碎冰、爆擊的接點在 `dev-notes.md` 第 5 節。

## 待使用者審稿

- **WP6M.7 要決定**：`stress_600 --statuses=on` 改成燃燒不疊滿後最低 FPS 仍是 41.4／35.1／42.2（門檻 45）：跳傷燒死太多、補怪跟著多。選項：(a) 情境只上 1 層燃燒；(b) 情境的燃燒傷害改成燒不死；(c) 接受這個模式的門檻不適用。預設負載的灰燼最低 FPS 6 次中 1 次 44.7，細節在報告第 3 節。
- WP6N.1 的【提案】：上限放寬看通關 `map_gallehus_vault`（分支 A 的 ID）；礦石說明文字；限購照本機日期換日。
- WP6N.5 的【提案】：成就 13 項 27 點（規劃寫 10 項，照細項做）、里程碑 A 升不滿階段一（27 < 29）；首殺成就拿掉（首殺紀錄照記）；階段二條件 `map_jotunheim_crags`；遷移時已領清單照新表重建、傳頌點數重算（不保留舊點數）。
- WP6N.4 的【提案】：怪物等級（灰燼一般怪 6～8、頭目 8／9／9／10、災主 10；礦坑 16～18、18／19／19／20、災主 20；03 第 21 節）；範本角色 Base／Job 10（T1 綠 +4）、20（T2 藍 +4）；守護流派起手改堅忍（Job 10 點不到盾擊）。
- WP6N.2 的【提案】：已有的橘裝遷移時補成 3 個空槽；賣價不算插卡；卡片 GS 依怪物階級（一般／頭目／災主）。
- WP6M.6 的【提案】（03 第 14.2 節「每層怎麼讀」與表格）：Lv.1 = 精煉 0、每精煉一層加一次（上限仍 10）；各神祇每層的增量見 03 第 14.2 節。
- WP6M.5b 的【提案】（`07-talents.md` 第 7.7 節）：火矢／冰矢普攻仍是魔力彈、只換屬性並每下上 1 層燃燒／凍傷；熱浪、寒意上限 5 → 4。
- WP6M.4a、6M.4b 的【提案】：盾擊震擊、堅城、霸體反震（03 第 3.2 節）；熾刃共鳴、嗜血撕裂、狂戰怒吼（`07-talents.md` 第 3.6 節）。
- WP6O.0 的【提案】：拾取時間中升級不排三選一、不開寶箱、計時停住；放棄照通關算；怪被回收也取消預警。
- WP6O.2 的【提案】：號角開始後進度退回 0 就沉寂（算失敗）；震波擊退 4 公尺；被擋住時每秒再試、離下一支不到 35 秒就放棄；保底只升一張到稀有；事件滑桿不影響號角。
- WP6O.5 的【提案】：普攻射程內沒有怪時改打資源物（不找機關）；揮砍打物件的半角 60°；火藥桶 2～3 個一群；身體半徑機關 0.8、火藥桶 0.5；持續傷害、天賦爆發、海姆達爾反傷、礦車與落石不打物件；擺放間距 7（最低 4）、離出生點 10。
- WP6P.1 的【提案】：1 轉重置時 2 轉一起清空；轉職後 Job 等級怎麼算留給里程碑 B。兩職業的天賦配置版本照規劃 +1，**舊角色讀檔時 1 轉天賦會重置、點數全退並通知**。
- WP6O.7 的【提案】：各種箱子的個數；局內碎銀分 5 份；3% 補給烤肉、磁鐵各半；碎銀袋用地圖最高階級；補在視野外 2 公尺；bot 8 公尺內順路打。
- WP6O.6 的【提案】：燃燒單層照這一下的 18%（5 層跳完約再 29% 最大 HP，頭目 5.8%）；岩漿區每 0.5 秒玩家 1%、怪 1%／層（頭目 0.2%）；機關傷害吃火相剋與堅甲、不吃易傷與爆擊，算進傷害統計；bot 在 10 公尺內、半徑裡有 6 隻怪時引怪去炸。
- WP6O.4 的【提案】：持續傷害與地圖危險不算一下；侏儒階級 elite；局內碎銀 120（15 × 8）；沿路 3、每下 5；逃竄 7 方向、密度權重 0.15；bot 25 公尺內追；接觸傷害 0 的怪不出手；打倒算菁英擊殺。
- WP6O.3 的【提案】：火盆菁英 HP ×2.2 用當時的菁英 HP；獎勵裝備／T2 礦各半（地圖 1 也掉 T2 礦）；間距每次放寬 2；邊緣箭頭每座都畫。
- WP6O.1 的【提案】：移速上限 `curves.enemy_speed` soft_cap(6.5, 8.0)；泥坑與水坑減速相乘；灰盒寬 = 碰撞半徑；擊退每步上限 0.5 → 0.4。礦車長速度 `monster.md` 4.8、資料 2.6，要改嗎？
- 12-03 已定：6D～6I 與階段 7 其餘的【提案】照預設做。

## 未決事項

**平衡的觀察項**（`phase-06-rework.md`）：
- 矩陣：預設難度灰燼 17／18、礦坑 14／18；滑桿 0.5／1.0 合計 17／72。守護流派在滿難度 5／6，其餘流派 1／30。
- 厄斯克會閃的 bot 18 場陣亡 13；金袋侏儒在灰燼 52 隻只打倒 2 隻。
- 火盆直升讓 Lv.10 提早約 1 分鐘，通關率沒差。
- 未練的魔法師 3 局都在 3:00～3:40 陣亡。
- 擊殺時間目標改以 6K 的 R 級為準。

**情境**：12-15 全跑過。之後只重跑改到的。

**效能量測的雜訊**：最低 FPS 每種模式至少跑兩次；前後對照要同一天交錯跑（`perf.json` 的 `worst_frames` 記最慢 5 幀）。

**介面細節**：
- 工作台：滑桿手感、讀檔、寫回未驗證。
- 捲動沒截圖：成就清單、行商與鐵匠的格子。
- 寶箱、火盆在正下方時，邊緣箭頭疊在技能列上。
- 選角畫面的存檔通知多行時（`legacy_rework` 截圖 01 現在 5 行），通知列蓋到前兩個角色列。

**效能**：灰燼的最低 FPS 餘裕很小（3 次 54.2／44.6／46.2）；神祇、菁英、戰利品開啟時的成本沒量；起霧在其他顯示卡的成本；深淵偶爾一次流場重建 19.6 ms（`phase-06l-cleanup.md`）。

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
