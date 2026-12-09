# 專案狀態

> 唯一的交接檔，每個工作包結束時更新。只寫還沒解決的事；已回覆、已修正的刪掉（完成紀錄看 git log）。
> 大小上限 12 KB，由閘門 `test_gate_status` 檢查。
> worktree branch phase07-pilot 在階段 7試作 3D 模型(由agy執行)，所以有些東西 main 不用管，後續該 worktree 會合併回去 main，main 做到階段 6 結束就停。

## 目前位置

- **完成**：階段 1～6、3A、3B、6A～6G、WP6H.1～6H.4、6J；2026-12-08 規劃（D-26～D-28）、WP6L.1（設計文件 01、02、06、07、09 同步，M-xx 對照表與閘門 `test_gate_modify_trace`）、WP6L.2（03、04、05、08、10 與 phase-07～09 同步；10 升到 v3.1）、WP6L.3（刪長矛與符文書、法杖可持盾、雙手劍 1.00；閘門 `test_gate_retired_ids`、CSV 孤兒鍵、`build_workbench --check` 比對 `wb_data.js`；帳號存檔 v4、角色存檔 v2）、WP6L.4（刪金框迴旋刃舞、秘法洪流與 `pierce_ramp`；刪馬格尼、穆斯貝爾之子、芙蕾雅，轉化神祇 12 位；天賦配置版本 2）。**階段 6L 完成**。WP6M.1（溢位爆傷、普攻二重詠唱、魔力彈同目標 65%；M-05 已實作、M-51 第 1、3 點）、WP6M.2（4 系持續傷害：凍傷、10 層、跳速吃急速、未爆擊基準；M-37 部分）、WP6M.3（滿層與陣亡效果、普攻上狀態卡、`dot_bonus` 詞條、傷害帶屬性的閘門；帳號存檔 v5）、WP6M.4a（劍士 1 轉技能：挑釁 0.5、狂擊／劍氣斬上流血、烈焰爆斬詠唱 2.0 秒 2 層燃燒、盾擊與霸體反震與堅城普攻的護甲／盾 DEF 換算）。階段 6 的追溯表要試玩才能標已驗證（`phase-06-regression.md`）。
- **下一個工作包**：**WP6M.4b**（劍士 1 轉天賦；`phase-06m-combat-core.md`，2026-12-09 把 6M.4 拆成 a、b）。
  - 順序：6M（7）→ 6N（5）→ 6O（8，含 6O.0）→ 6P（3）→ 6K.1～6K.3 → 6H.5 → 6K.4 → 6H.6 → 6K.5 → 6H.7 → 6I → 6K.6、6K.7（`00-master-plan.md` 第 5 節）。
  - 玩法凍結點：里程碑 A 結束。
- **規格優先序**（D-27）：根目錄企劃（`MODIFY.md` 等 6 份）＞ `docs/design` ＞ `docs/plans` ＞ backlog。
  - `docs/design` 全部已標「2026-12-08 取代／修訂」：框裡寫新規則與負責的 WP，框下的舊公式留到那個 WP 改寫（程式在那之前仍是舊行為）。03 的第 31 節列里程碑 A 的新系統。
  - M-xx 的進度在 `06-acceptance.md` 第 6 節；負責的 WP 完成時改狀態。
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
- **存檔**：帳號 v5（v4→v5：熔爐監工卡改到飾品，鑲錯的退回；`ROSTER_6J`、`RETIRED_GEAR_6L`：長矛與符文書刪除、照凍結價目退款、卡片退回）、角色 v2（`talent_layout`；目前版本在 `talents/rules.json` 的 `layouts`（兩職業都是 2），讀檔時不符就清空天賦並通知；改了哪個職業的天賦節點就把那個職業加 1）。沒穿武器的角色在進主城、遠征時由 `GearLoadout.prepare` 補穿初始武器。升版計畫在 `phase-06l` 第 6 節。
- **一般怪**：可略過 `behave`（`type_sleepy`）；新技能種類要看 `dev-notes.md` 第 5 節。
- **頭目對戰**（`boss-duel.md`，6J.4 重跑）：
  - HP 照前身接；**災主 HP 是暫定值**，6P.3 的新基準之後由 6H.5、6H.6 重量。
  - **厄斯克：會閃的 bot 18 場陣亡 13**。6M.4a 之後 `test_boss_duel`（種子 2）武器流派打得倒，但 10 次預警中 3 次，`KNOWN_GAPS` 改成 `boss_esk/avoid`（6H.5）。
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
  - `10-agy-props-addendum.md` 已改成 v3.1（2026-12-08）：**請再複製一次到 AGY 的工作區**。
- **怪物特性**（SX-24）：`EnemyAbilities.hidden`（鑽地、隱形）、`type_damage_taken`（堅甲）、`DeathFire`（餘燼）。
- **地圖危險**：`MapHazards`（礦車、落石、軌道、濃霧、水坑）不傷怪；地圖檔的 `hazards`、`rules`。
- **測試資料分兩種**：凍結快照 `tests/fixtures/data_baseline/`（2026-12-09 重凍；`world/director.json` 刻意留舊版，見 `dev-notes.md` 第 2 節），以及現行資料（`dev-notes.md` 第 2 節）。
- **`battle.gd` 已 979／1000 行**：新系統一律做成 helper。
- **持續傷害**（WP6M.2、6M.3）：參數在 `combat.json` 的 `statuses`；技能 `on_hit` 的 `multiplier`、`duration` 是加在表上的量；滿層與陣亡效果在 `DotEffects`。帳號存檔多了 v4→v5，原本規劃的 6N.1、6N.5 順延成 v5→v6、v6→v7。`test_bot_run` 災主登場劍士 Lv.32、魔法師 Lv.34。效能量測在 `phase-06m` 第 7 節。
- **換算項**（WP6M.4a，03 第 3.2 節）：技能的 `power_terms`（`armor`、`shield_def`）× `SkillInstance.skill_scale`，經 `DamageCalculator.roll` 的 `flat_power`；盾 DEF 是 `CharacterStats.shield_def`（`GearLoadout.apply`）。霸體反震在 `BuffBehavior`（`params.thorns`），盾擊震擊在 `SingleTargetBehavior`（`params.shock_radius`，6M.6 的維達改它）；波及（`HitLog.splash`）不套用 on_hit。
- **爆擊**（WP6M.1）：一律走 `DamageCalculator.roll`；碎冰在 `HitLog.strike` 換倍率，前提是魔法師技能沒有自己的爆擊加成（`dev-notes.md` 第 5 節）。普攻二重詠唱每次出手都擲，所以有 DEX／LUK 的角色戰鬥亂數序列和 6L 不同。

## 待使用者審稿

- WP6M.4a 的【提案】（03 第 3.2 節）：盾擊震擊圍繞主目標 2.5 公尺、打同樣的傷害、不暈眩不擊退；堅城的 18×護甲只加在揮砍主目標、不吃普攻自己的倍率與詞條；霸體反震的「被打中」含地圖危險、不含持續傷害。
- 2026-12-09 已回覆（`docs/archive/response-2026-12-09.md`）：6M.2、6M.3 的持續傷害【提案】、階段 7 的【提案】都同意；`--statuses=on` 照建議改情境（WP6M.7）；災主勝利後清場與 10 秒拾取、怪物死亡後攻擊作廢排成 **WP6O.0**；火矢普攻、冰矢普攻（第 6 列、1 點）併進 **WP6M.5**。
- 2026-12-03 使用者已定：6D～6I 與階段 7 其餘的【提案】、【待決定】照預設做（不用再問）。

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
- 6M.1：普攻二重詠唱、魔力彈同目標衰減的手感；溢位爆傷 tooltip 那一行。
- 6M.2：凍傷的霜白和受擊閃白分不分得出來；疊層後的燃燒、流血跳傷數字。
- 6M.4a：盾擊震擊、霸體反震（被打中才放）、烈焰爆斬 2 秒詠唱的手感與辨識度。
- 6M.3：層數的深淺在明亮的時段（清晨晴朗）分不太出來（跳傷的閃白蓋過去）；爆燃、碎裂波的手感與數字會不會太吵。
- 完整一局：首殺、精煉成功通知、12 分鐘結算、實際掉落；從主城進礦坑。
- 6J：屍鬼成群、礦工 60 HP、新頭目預警、餘燼與熔岩池、德瓦林執念。
- 6L.3～6L.4：讀舊存檔的退款與天賦重置通知；魔法師拿法杖配盾；雙手劍間隔 1.00 的手感；霸體、火牆、連鎖閃電沒有神祇後的寶箱神祇卡。
- 濃霧與水坑；礦坑的溜怪與礦車。壓力測試曾出現單幀 638 ms 與 41 ms（原因未驗證）。

**介面細節**：
- 工作台：滑桿手感、讀檔、寫回未驗證。
- 捲動沒截圖：成就清單、行商與鐵匠的格子。
- 寶箱、火盆在正下方時，邊緣箭頭會疊在技能列上。
- 選角畫面的存檔通知有 3 行時，通知列蓋到第一個角色列（`legacy_rework` 截圖 01）。

**效能**：神祇、菁英、戰利品開啟時的成本沒有專門量；起霧在其他顯示卡上的成本；深淵偶爾一次流場重建 19.6 ms（平常 0.55 ms，`phase-06l-cleanup.md`）。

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
