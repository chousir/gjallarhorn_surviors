# 專案狀態

> 每個工作包結束時更新。新對話從這裡開始讀。

## 目前位置

- **階段**：3 局內循環完整化（4／7 完成）。階段 1、2、WP3.1、插入的階段 3A（5 個工作包）、WP3.2～WP3.4 已完成。**2026-11-14 插入階段 3B（4 個工作包，3／4 完成：WP3B.1～WP3B.3）**，做完才接 WP3.5。
- **下一個工作包**：WP3B.4 菁英掉寶箱、多個寶箱（`docs/plans/phase-03b-review-fixes.md`；做完要做階段 3B 的收尾：全部情境與 `stress_600` 重跑）。然後 WP3.5。
- **規劃書**：`docs/plans/phase-03-run-loop.md`（已加上「3A 修訂」，見 `phase-03a-review-fixes.md` 第 4 節）。階段 3A 的總結在 `docs/reports/phase-03a-review.md`
- 待審稿第 1～22 項都已回覆（第 11～22 項於 2026-11-14，見「使用者回饋紀錄」）；要改的部分寫成階段 3B，WP3B.1～WP3B.3 已實作。
- 使用者要求：遇到處理不了的難題時，用 Agent 工具指定 `model: "fable"` 求助。
- **2026-11-14 複查**（使用者的 `respones.md`）：今日凌晨的 WP3A.4～WP3.4 已逐一檢視並修正（見「已完成」最後一列）。
- **3D 資產管線精簡與模組化部件（2026-11-15，只改文件）**：使用者提供的通用版 `AI_3D_Modeling_Pipeline_Plan.md`（放在專案根目錄、未進版控、沒有改動）精簡成 `docs/design/08-asset-pipeline.md`。玩家只做男、女兩個基底，上衣、下衣是可混搭的部件、沒有職業裝（D-17）；怪物一體成形，動物類先找免費的現成模型；NPC 用玩家部件組裝。參考圖規則改為「一張圖一個部件、三個視角，用參考圖串接」。提示詞在 `asset-prompts-pilot.md` 的 A 節（第一批 16 張，先只生兩張身體圖）。美術的實作仍在階段 7。
- **3D 部件改為「只畫部件本身」與避免穿模的規則（2026-11-15，使用者的 `respones.md`，只改文件）**：髮型與服裝的參考圖不再畫頭與身體（頭髮 = 戴在看不見的頭上的髮片、服裝 = 看不見的假人身上的空衣服），上傳的頭／身體圖只當合身的依據；先以女角測試。`08-asset-pipeline.md` 4.1、4.2 改寫，新增 4.4「避免穿模」（每個部件的範圍、互相遮蓋的直接隱藏、固定的內外層次、組合檢查腳本）；`asset-prompts-pilot.md` 的 A3、A4 改寫，新增 A0（你已生成的十張圖的檢視結果）。**「只畫部件」的圖送 Tripo 生不生得出可用的模型還沒驗證**，WP7.0 先各送一件。待你決定的事在「未決事項」第一項與待審稿第 25 項。
- **參考圖四個問題的回覆（2026-11-15 晚，使用者的 `respones.md`，只改文件）**：浮水印由使用者處理；兜帽、短披肩、高跟的設計保留，第一批先由我在 Blender 裁掉（`08-asset-pipeline.md` 4.4）；服裝圖以使用者的版本為準、不重生，美術方向文件不改；`art_source/ref3d/`、`icons_raw/`、`audio/` 加進 `.gitignore`。
- **裝備欄與基底身體的修訂（2026-11-15，使用者，只改文件）**：裝備的「披肩」欄改為「下衣」欄（SX-09；護甲欄的外觀 = 上衣部件、下衣欄 = 下衣部件）；基底身體只穿內衣褲（之後的服裝可以露肚子、無袖），所以服裝部件改成「穿在基底身體外面的衣服的殼」、被蓋住的身體區域隱藏（`08-asset-pipeline.md` 4.2）。`asset-prompts-pilot.md` 的 A1（身體）與 A4 的服裝共用段已改寫。**如果已經用舊的 A1 提示詞生過身體圖，請用新的重生。**
- **資產管線已定案（2026-11-14）**：使用者回覆了 8 個決定事項，`CLAUDE.md` 的授權條文、`00-master-plan.md`、`05-art-direction.md`、`phase-07`、`phase-08` 都已修改。重點：授權放寬；Tripo 預算 20 美元（2000 積分，使用者在階段 7 開工前買 API 積分）；髮型每個性別 4 個、只有玩家角色生成光頭；美術仍在階段 6 之後；Sonniss 等使用者通知才下載；展示圖 `art_source/mockups/` 不進版控（已加進 `.gitignore`），可以打開來參考版面，UI 的寫實材質方向在 `05-art-direction.md` 第 2.1 節。

## 已完成

| 日期 | 項目 | 備註 |
| --- | --- | --- |
| 2026-11-11 | 階段 P：規劃書組與 `CLAUDE.md` | 只有文件，尚無程式碼、git、Godot 專案 |
| 2026-11-11 | WP0.1 版控與專案骨架 | git、`project.godot`、目錄骨架、6 個 autoload 空殼、最小主場景；headless 匯入與啟動皆無錯誤 |
| 2026-11-11 | WP0.2 測試與檢查工具 | GUT 9.7.1、gdtoolkit 4.5.0、`core/formulas.gd` 雛形（冷卻倍率）與 4 個測試、`tools/run_tests.ps1`、`tools/check.ps1`；`check.ps1` 全綠，故意寫壞測試時回傳 1 |
| 2026-11-11 | WP0.3 截圖與情境機制 | `AutoTest` autoload、情境基底 `AutoTestScenario`、`tools/run_scenario.ps1`、情境 `smoke` 與 `selfcheck`、9 個單元測試；執行期間的引擎錯誤／警告一律判失敗；`smoke` 截圖已檢視（1920×1080，標題與中文副標正確）；log 顯示使用 RTX 4060（discrete） |
| 2026-11-12 | WP0.4 MCP、Skill 與權限 | 專案 Skill `run-game`、`add-skill`、`phase-handoff`（Claude Code 已辨識）；`CLAUDE.md` 常用指令改為實測版本；Blender 背景模式 `--python <檔案> -- <參數>` 實測可用；godot-mcp、blender-mcp 依使用者決定暫不啟用；`.claude/settings.json` 允許清單由使用者手動放入（Claude 不能自改權限）；`check.ps1` 全綠（13 測試）、`smoke` 截圖已檢視 |
| 2026-11-12 | WP1.1 地圖、玩家、鏡頭 | 灰盒測試地圖 `map_test_arena`（200×200、60 個方塊／圓柱）；`ArenaMap`（碰撞、沿牆滑動、線段檢查、可行走格）、`GridPathFinder`（AStarGrid2D + 拉直）、`PlayerMotor`（鍵盤八方向正規化、點地繞障、鍵盤取消點地、卡住放棄）、`FollowCamera`（55° 俯角、30° 視角、平滑跟隨、邊界夾限）；`GameData` 開始載入 `balance.json` 與 `data/maps/`；新增 6 個測試檔，共 52 測試全過、`check.ps1` 全綠；情境 `move_basic` 47 項檢查通過，8 張截圖已檢視（四段都看得到足跡繞過牆或圓柱、角落截圖中玩家完整在畫面內且看得到橘色邊界線） |
| 2026-11-12 | WP1.2 EnemyManager | `Rng`、`SpatialHash`、`FlowField`（分幀 Dijkstra + 直視判定）、`ArenaMap` 障礙物索引、`EnemyManager`（結構陣列、讓路 + 推擠、接觸傷害、延後移除）、`EnemySpawner`（畫面外環帶、生成率隨時間上升）、`EnemyView`（每種怪一個 MultiMesh、custom data 閃白）、3 種測試怪；新增 5 個測試檔，共 109 測試全過、`check.ps1` 全綠；情境 `horde_200` 32 項檢查通過，8 張截圖已檢視（生成時畫面上沒有怪；怪群分兩路繞過長牆，足跡顯示從牆右側繞過下端；圍住玩家且不疊在一起；受擊的怪變全白；內圈打死後空出一圈；追逐時繞過圓柱；自動生成的怪從畫面外走進來）；`move_basic`（已停用生成，截圖無怪）與 `smoke` 重跑通過。早期效能訊號（不是關卡）：200 隻邏輯平均 0.65 ms；`--count=600` 平均 1.9 ms、最大 4.3 ms、平均 105 FPS、最慢一幀 15.5 ms |
| 2026-11-13 | WP1.3 普攻、傷害、掉落、升級 | `Battle`（一場戰鬥的全部邏輯，RefCounted）、`RunState`（本局等級／經驗／HP／擊殺／各技能累計傷害）、`BasicAttack`（劍士扇形揮砍 `sw_basic`、魔法師投射物 `mg_basic`，自動朝最近的敵人）、`HitLog`、`ProjectileManager`（線段判定、長幀不穿透）、`PickupManager`（魂晶磁吸、藍綠紅三階、滿了合併）、`DamageNumberManager`（物件池）與各自的 MultiMesh／Label3D 顯示、`BattleHud`（經驗條、等級、計時、擊殺、HP、結算面板 + 兩職業重新開始按鈕）、`KiteBot`；`data/classes.json`、`monsters.json` 加 `xp`、`balance.json` 加 5 個區段；`Formulas` 加本局等級倍率、HP 倍率、升級回復、經驗曲線。新增 7 個測試檔，共 155 測試全過、`check.ps1` 全綠；整合測試以固定種子跑完整迴圈，兩職業各兩個種子都打到 Lv.10（劍士 179／206 秒、魔法師 201／189 秒，都沒死）。情境 `combat_basic` 41 項檢查通過，9 張截圖已檢視（以下是 2 倍速、已 commit 版本的那一次：揮砍扇形朝上 + 四個傷害數字 20 + 四顆藍色魂晶、擊殺 4；藍綠紅三顆魂晶放在玩家左方；拾取後 Lv.3、HP 101／101；劍士混戰 Lv.6、0:44、擊殺 60、HP 82／103，扇形朝右；劍士 Lv.10、3:34、擊殺 226，傷害數字 25；結算面板「陣亡／存活時間 03:40／本局等級 Lv.10／擊殺數 226」與兩個按鈕，焦點在劍士；點「以魔法師重新開始」後 Lv.1、擊殺 0，紫色膠囊 + 棕色法杖，淡紫投射物剛飛出；魔法師混戰 Lv.5、0:43、HP 56／62；魔法師 Lv.10、3:22、擊殺 306，左方留著幾顆沒撿的魂晶。另外 4 倍速那次魔法師 bot 在 Lv.9 死亡，因此改為 2 倍速）。`smoke`、`move_basic`、`horde_200` 重跑通過（後兩者已關閉戰鬥）。`--class=mage` 實測生效 |
| 2026-11-13 | WP1.4 效能關卡（階段 1 完成） | 情境 `stress_600`（600 隻怪 + 200 投射物 + 傷害數字，60 秒，玩家沿正方形移動、不受傷；每幀補滿數量，量測區間內每一步開始時都是 600／200）；`Battle.timings`、`Arena.view_timings` 分段計時。垂直同步關：平均 167.4、最低 76.9 FPS（最慢一幀 13.0 ms）、1% low 90.4；開：平均 136.3、最低 71.5 FPS。怪物邏輯平均 1.85 ms、投射物 0.90 ms、其他約 0.73 ms、算繪 GPU 2.1 ms，全部在預算內，**未做任何最佳化**。報告 `docs/reports/phase-01-perf.md`。兩張截圖已檢視（滿畫面的淡紫投射物、怪群、受擊閃白、成串的傷害數字 4、數百顆藍綠魂晶；HUD 正常）。`check.ps1` 全綠（155 測試）；`smoke`、`move_basic`、`horde_200`、`combat_basic` 重跑通過 |
| 2026-11-13 | WP2.1 Stat 系統與公式 | `core/stats/`（`Modifier`、`StatBlock`、`StatIds`）；`Formulas` 擴充為 03-formulas.md 第 1～16 節的全部純函式（素質消耗與取得、ATK／MATK、技能傷害、實際冷卻、普攻間隔、詠唱、爆擊／二重詠唱／迴避、最大 HP、DEF%、承傷、自然回復、治療量、烤肉、貫穿、品質、寶箱價格、戰利品加成與掉落上限、裝備階級），【規格】寫成常數、【提案】係數從參數傳入；`balance.json` 新增 `attributes`、`combat_stats`、`weapon_classes`、`chest_price`、`loot`；`classes.json` 的 `max_hp` 改為 `base_hp`／`hp_per_base_level`／`base_armor`，並加 `attack_type`、`default_weapon`。03-formulas.md 的全部測試向量（第 1、3、4、6、9、14、15 節）都已寫成測試。新增 `test_formulas_stats`、`test_stat_block`，共 182 測試全過、`check.ps1` 全綠。本工作包沒有畫面變更，未跑情境；開局 HP 改由第 8 節公式計算（Base Lv.1、VIT 1），劍士 107、魔法師 64（原為 100／60），整合測試兩職業仍都打到 Lv.10 |
| 2026-11-13 | WP2.2 傷害管線與異常狀態 | `CharacterStats`（素質 → ATK／MATK／爆擊／迴避／護甲／回復／吸血）、`DamageCalculator`（第 3 節，含爆擊）、獨立的戰鬥亂數 `combat_rng`；普攻改為「ATK 或 MATK × 倍率」（預設角色兩職業的單擊都是 74，測試怪 HP 同比 ×3.7，先驗證四條整合測試的時間與擊殺數完全不變，再逐一加上護甲、迴避、回復與吸血、爆擊）；玩家承傷（迴避 → 護甲 → 減傷 → DEF%、Miss 數字）；`EnemyStatuses`（燃燒、流血、毒、緩速、凍結、暈眩、擊退、易傷，控制抗性與擊退免疫；持續傷害經 `HitLog` 結算）；shader 依狀態上色；傷害數字分一般／爆擊／持續傷害／Miss。新增 `test_enemy_statuses`、`test_damage_pipeline`，共 202 測試全過、`check.ps1` 全綠。情境 `status_showcase` 16 項通過，3 張截圖已檢視（九組怪各自的顏色與地上的狀態名稱、持續傷害的橘色數字 12、擊退那組被推到列外；1.6 秒後燃燒橘、流血紅、毒綠、緩速淡藍、凍結冰藍、暈眩黃、易傷紫；金色放大的爆擊數字 114 與玩家頭上的 Miss）。`stress_600`：預設負載平均 170.4、最低 70.0 FPS（與階段 1 相同水準）；`--statuses=on`（最多 573 隻同時有狀態、6.7 萬次持續傷害）平均 151.2、最低 85.3 FPS，怪物邏輯 2.57 ms。`smoke`、`move_basic`、`combat_basic` 重跑通過；`horde_200` 第一次有一項失敗、重跑兩次通過（見「已知問題」） |
| 2026-11-13 | WP2.3 技能框架 | `data/skills/`（8 個範例技能，每個行為基底一個：狂擊／英靈彈／劍氣斬／烈焰爆斬／冰霜新星／暴風雪／環繞火焰／霸體）、`data/skill_tags.json`（S1.5-04）、`SkillInstance`、`SkillCaster`（冷卻 → 索敵 → 詠唱鎖定 → 發動 → 二重詠唱，最多 4 格）、8 個行為基底、`ZoneManager`、`OrbitManager`、`Targeting`（階級優先）、怪物唯一識別碼、`SkillView`（金色預警、光束、圓、區域、環繞球）、除錯面板（F1，僅開發版）、統一的技能佔位圖示。先以空技能欄確認四條整合測試完全不變。新增 `test_skill_framework`（17 項，含每個行為基底、索敵優先、鎖定、預警、二重詠唱、增益到期回到原樣）與技能資料驗證，共 221 測試全過、`check.ps1` 全綠。情境 `skills_showcase` 43 項通過，5 張截圖已檢視（除錯面板版面；烈焰爆斬的金色預警 + 狂擊的黃色光束 163 + 劍氣斬 104；英靈彈四道光束各 81 + 暴風雪的預警 + 三顆火球；暴風雪的冰藍區域 + 環繞火焰）。`stress_600` 平均 168.4、最低 63.0 FPS（未退步）；`smoke`、`move_basic`、`horde_200`、`status_showcase`、`combat_basic` 重跑通過 |
| 2026-11-13 | WP2.4 劍士技能 | 劍士 11 個技能都有資料與測試：揮砍（`data/skills/sw_basic.json`，普攻間隔改依第 5 節由武器類別計算）、狂擊、烈焰爆斬、劍氣斬、長矛貫刺（新行為 `LineBehavior`，限長矛）、旋風斬（跟著玩家的區域）、狂戰怒吼（增益）、嗜血連斬（連斬三下 + 技能吸血）、挑釁（拉近 + 易傷）、霸體、盾牌猛擊（限持盾，暈眩 + 擊退）；武器類別與持盾（`CharacterStats`，除錯面板可切換）；11 個技能的名稱與說明翻譯。新增 `test_sw_skills`（8 項）並補回被誤刪的技能資料驗證（見實測筆記），共 229 測試全過、`check.ps1` 全綠。情境 `sw_skills` 37 項通過，11 張截圖已檢視（每張只有該技能：揮砍扇形打中 4 隻各 74；狂擊光束 163；烈焰爆斬橘色圓 118 × 5；劍氣斬的淡紫劍氣飛行中；長矛貫刺白色直線貫穿兩隻各 192；旋風斬灰色圓 37 × 5；狂戰怒吼紅色閃光；嗜血連斬紅色光束 67；挑釁半徑 6 的紫色大圓；霸體金色閃光；盾牌猛擊灰色光束 133）。揮砍變慢後整合測試的劍士打到 Lv.10 改為 266／216 秒（魔法師不變）。`move_basic` 的速度量測在截圖後的長幀上不穩，已改為截圖後先等 3 幀（重跑 3 次通過）。`stress_600` 平均 163.7、最低 65.5 FPS；其他情境重跑通過 |
| 2026-11-13 | WP2.5 魔法師技能 | 魔法師 11 個技能都有資料與測試：魔力彈（法杖 1.2 秒間隔、一次兩發各瞄不同目標）、火矢、火球術（命中爆炸，目標被打死也爆）、火牆（新 `WallManager`：燃燒並把非災主怪物推回去，災主可穿過）、環繞火焰、冰矢、冰霜新星、暴風雪、英靈彈（改為 4 發追蹤彈）、雷霆風暴、連鎖閃電（新 `ChainBehavior`：5 跳、每跳 × 0.85）；施法時的動態點光源（S1.2-06）。新增 `test_mg_skills`（12 項），共 241 測試全過、`check.ps1` 全綠。情境 `mg_skills` 37 項通過，11 張截圖已檢視（每張只有該技能，且地面有施法光源的暖色或冷色光暈：魔力彈；火矢橘色光束 56；火球飛行中；火牆擋住左方走來的一排怪、燃燒數字 11；環繞火焰三顆火球 52；冰矢淡藍光束 52；冰霜新星冰藍圓 44；暴風雪區域 33；英靈彈發射；雷霆風暴黃色區域 41；連鎖閃電 96 → 82 → 70 → 59 → 50）。整合測試魔法師打到 Lv.10 為 198／200 秒（第一次讓兩發打同一隻時有一個種子在 Lv.5 死亡，改為各瞄不同目標後恢復）。`stress_600` 預設平均 163.9、最低 68.2 FPS；`--skills=on`（4 個魔法師技能、同時最多 3 盞光源）平均 163.7、最低 69.0 FPS，GPU 2.16 → 2.18 ms。`skills_showcase` 的冰霜新星因為外圈的怪在走近前就被打死而沒施放，已在情境中補放幾隻近身的怪（重跑 2 次通過）；其他情境重跑通過 |
| 2026-11-13 | WP2.6 傷害統計與 tooltip（階段 2 完成） | `DamageReport`（各技能總傷害、DPS、佔比）、`SkillTooltip`（SV-05 的八項，依目前數值即時計算）、`SkillBarHud`（普攻 + 4 格、冷卻變暗與秒數、等級、滑鼠停留的 tooltip）、`DamageStatsPanel`（K 鍵與右上角按鈕開關，每 0.25 秒更新）。新增 `test_damage_report`（4 項，含「實際打兩下狂擊 = 手算的 176」），共 245 測試全過、`check.ps1` 全綠。情境 `hud_stats` 13 項通過，2 張截圖已檢視（右上的傷害統計：烈焰爆斬／劍氣斬／揮砍／狂擊各自的總傷害、DPS、佔比與合計；技能列五格與冷卻秒數；狂擊的 tooltip：每擊 177、總傷害、冷卻 2.92 秒、數量、爆擊 0.3%、二重詠唱 0.4%、強化與天賦來源「無」）。階段結束重跑 `stress_600`：平均 161.6、最低 70.6 FPS（垂直同步開 136.9／68.9），未退步，報告 `docs/reports/phase-02-perf.md`。所有情境（`smoke`、`move_basic`、`horde_200`、`status_showcase`、`skills_showcase`、`sw_skills`、`mg_skills`、`combat_basic`、`hud_stats`）重跑通過 |
| 2026-11-13 | WP3.1 升級三選一 | `core/draft/`（`DraftCard`、`DraftContext`、`DraftPool`）、`data/affixes.json`、`Formulas.quality_weights`（第 13 節）、`balance.json` 的 `draft`；`Battle` 的選卡排隊（`draft_enabled`、`pending_levels`、`current_draft`、`choose_card`、`apply_card`，等待選卡時戰鬥完全停止）與獨立的 `draft_rng`；詞條效果補齊：普攻的傷害與射程詞條、投射物的範圍詞條（判定半徑）、貫穿（每穿過一隻怪重新擲骰、記住最近 4 隻避免重複命中）；刪掉行為不會用到的詞條（烈焰爆斬、旋風斬、暴風雪、雷霆風暴、火牆、長矛貫刺的數量，劍氣斬與火球術的目標）；`LevelUpPanel` 介面。新增 `test_draft_pool`（7 項，含固定種子一萬次抽樣：SX-03 過濾、不重複、數量上限、魔法師普攻不出數量卡、滿欄只出強化卡、品質分布）與 `test_level_up_draft`（10 項，含「每個卡池會出的（技能, 詞條）都會改變行為讀到的值」、貫穿、排隊、0 張候選、升級與死亡同一步），整合測試新增兩職業開啟三選一（每次選第一張）的局：劍士 104.9 秒、魔法師 68.2 秒到 Lv.10；關閉三選一的四局數字與之前完全相同（266.0／215.6／198.0／200.3 秒）。共 264 測試全過、`check.ps1` 全綠。情境 `levelup_ui` 30 項通過，2 張截圖已檢視（一次升兩級：三張藍框「新！」技能卡：狂戰怒吼／增益、劍氣斬／投射物、嗜血連斬／單體，標題「升級！」、「Lv 2：傷害 +3%・最大 HP +0.5%」、「技能 0／4」；滿欄後：三張強化卡，劍氣斬「冷卻 −5%」普通白框、挑釁「範圍 +10%」普通、霸體「冷卻 −7.5%」優良綠框帶光暈，「技能 4／4」）。其他情境重跑通過（`combat_basic` 的魔法師段除外，見「已知問題」：舊 commit 也同樣失敗）；`stress_600` 平均 156.7、最低 66.2 FPS，並新增「量測期間局內計時有推進」的檢查 |
| 2026-11-13 | 審稿回覆整理與參考對照檢視（Fable 5.2） | 只改文件，沒有改程式與資料。使用者回覆待審稿第 1～10 項；對照 `_reference/` 的影片與截圖檢視階段 1～3.1，寫成 `docs/plans/phase-03a-review-fixes.md`（19 項對照結果、5 個工作包、對 WP3.2／3.3／3.5／3.6／3.7 與階段 5 的修訂）。確認參考影片的難度是敵人數量 300%、事件 200%（難度畫面放大後讀到），四張劍士截圖推定為預設難度，因此修正 `03-formulas.md` 第 11 節的升級速度目標。headless 量測「站著不動被包圍時每秒挨打幾下」：混合怪 10／50／200 隻是 3.5／4.9／3.9 下，怪變多不會更痛（數字與做法在規劃書 1.3）。`01-spec.md` 新增 D-09～D-12、SX-14、SV-14，追溯表同步新增。`run_tests.ps1` 重跑確認 264 測試全過（基準）。未驗證：規劃書中各門檻（同時攻擊的怪數 8／14／16 等）是依半徑估算的，沒有實作過 |
| 2026-11-13 | WP3A.1 普攻改單體、新增橫掃、暫用生成率 | 揮砍 `sw_basic` 改為 `melee_single`（D-09）：只打射程內最優先的一個目標，卡池加「數量」（每張多打一個不同目標，最多 3 張），灰盒特效改為朝目標的短光束；新技能橫掃 `sw_cleave`（SX-14【提案】，新行為 `ArcBehavior`＝原本揮砍的扇形判定；ATK ×1.3、冷卻 2.5 秒、半徑 2.8、150°、詞條 傷害／冷卻／範圍），放進劍士的 `pre_talent_unlocked_skills`，Arena 的扇形改由橫掃觸發；暫用生成率 0.5 + 0.9／分鐘（原 2.0 + 3.0）。`KiteBot`：近戰判斷改用 `is_melee()`，近戰的威脅門檻隨 HP 比例從 1.2 降到 0.55（見實測筆記）。整合測試只有普攻的四局改為打到 Lv.8（`BASIC_ONLY_TARGET_LEVEL`）。**整合測試六局**：第一次 commit（`faf98b2`，舊生成率、舊 bot）劍士 204.9／189.8、魔法師 120.4／116.1 秒到 Lv.8，三選一劍士 185.1、魔法師 68.2 秒到 Lv.10；最終（新生成率、新 bot）劍士 171.2／166.5、魔法師 120.0／113.7 秒到 Lv.8，三選一劍士 140.9、魔法師 142.6 秒到 Lv.10；兩職業約 58～61 秒到 Lv.5（參考預設難度約 1:10）。新增 6 個測試，共 270 測試全過、`check.ps1` 全綠。情境 `sw_skills` 44 項通過，12 張截圖已檢視（揮砍：只有一隻怪變白、一個 74、一道短光束；橫掃：前方淡黃扇形、扇形內四隻各 96 = 74 × 1.3，背後與遠處的沒受傷；其餘 10 個技能畫面與 WP2.4 相同）。`combat_basic`：第 1 次魔法師段 Lv.7／98 秒死亡（被逼到長牆邊，同「已知問題」），第 2 次 42 項全過（劍士 168 秒、魔法師 103 秒到 Lv.8）；截圖已檢視（揮砍一道短光束打一隻、一個 74；0:43 魔法師身邊只剩零星的怪）。情境修正：`horde_200` 的「自動生成」檢查原本寫死「5 秒內至少 5 隻」，改為依目前生成率估算、觀察 10 秒（10 秒 5 隻通過）；`status_showcase` 的「有 Miss」偶發失敗（3 次中 2 次）：10 隻慢而硬圍成對稱的一圈時互相卡住、碰不到玩家，揮砍改單體後圈不會縮小，改為只放 4 隻（重跑 3 次全過，截圖看到 Miss 與金色 111）。其餘 `smoke`、`move_basic`、`skills_showcase`、`mg_skills`、`hud_stats`、`levelup_ui` 通過；`stress_600` 平均 160.5、最低 69.3 FPS（階段 2：161.6／70.6，WP3.1：156.7／66.2，在量測誤差內） |
| 2026-11-13 | WP3A.2 視線檢查 | D-10：`ArenaMap.line_of_sight`（線段穿過障礙物就看不到）、`sight_end`、`obstacle_within`；`Targeting` 經 `EnemyManager.map` 自動帶視線（範圍內沒有障礙物時完全不檢查；`best_target` 只在候選更優先時才檢查、`best_targets` 排序後取夠就停），新增 `can_see`／`visible_only`。單體技在發動時鎖定的目標已看不到就改打當下最優先的；連鎖每一跳從上一個目標看得到；長矛貫刺截在第一個障礙物，並只打看得到的（直線寬度會碰到薄牆後貼牆的怪，測試抓到）；烈焰爆斬、冰霜新星、挑釁、橫掃、火球爆炸從中心看不到的不受影響；區域、環繞、火牆不檢查。發現 `segment_clear(a, b, 0)` 偵測不到方塊，所以視線另外寫（見實測筆記）。新增 `test_line_of_sight`（11 項），以探針暫時關掉視線時 11 項全部失敗、移除後全過；共 281 測試全過、`check.ps1` 全綠。**整合測試六局**：劍士 172.3／204.1、魔法師 113.5／116.0 秒到 Lv.8（WP3A.1：171.2／166.5、120.0／113.7；劍士種子 1 慢了 38 秒，牆後的怪不再被打到），三選一劍士 138.3、魔法師 145.8 秒到 Lv.10，都沒死。情境 `skills_showcase` 新增第 4 段，51 項通過，截圖 `06_line_of_sight` 已檢視（魔法師在長牆左側，三道橘色光束打向牆前三隻閃白的怪、各 62；牆後較近的三隻黃色暈眩怪沒受傷）。`mg_skills` 的遠處目標原本放在玩家右方 7～10.5，正好落在長牆上與牆後，連鎖閃電只剩 1 跳（情境仍判通過），改放左方後恢復 5 跳 96 → 82 → 70 → 59 → 50（截圖已檢視，另看了火球與暴風雪）。`sw_skills`、`smoke`、`move_basic`、`horde_200`、`status_showcase`、`hud_stats`、`levelup_ui` 重跑通過；`combat_basic` 第一次就 42 項通過（劍士 147 秒、魔法師 105 秒到 Lv.8，都沒死；混戰截圖已檢視：劍士在長牆旁 0:44、Lv.4、擊殺 25）。`stress_600 --skills=on`：本工作包 148.2／64.2、重跑 140.7／67.6 FPS；同一時段 **HEAD（改動前）** 144.5／62.8，三者都低於規劃書門檻（階段 2 的 95% = 155.5／65.6）；技能段每幀 0.049～0.052 ms（HEAD 0.048 ms），判斷是當天機器偏慢，不是視線造成的退步（見實測筆記） |
| 2026-11-13 | WP3A.3 怪群軟碰撞與攻擊距離 | **第 0 步**：新增 `test_crowd_pressure`（站著被包圍時每秒挨打幾下、死亡時間、5 隻標準怪、長牆通過），改動前的基準寫進 `docs/reports/phase-03a-crowd.md`：同時攻擊的怪（混合 10／50／200 隻）2.9／5.0／2.9、外緣 9.3、劍士 10.7 秒／魔法師 3.8 秒死亡、5 隻標準怪 16.7%／秒、長牆 60 秒只有 40 隻過牆（規劃書的「九成進入 5 單位」改動前達不到，改用過牆數量，見待審稿第 16 項）。**實作**（D-12）：核心（半徑 × `core_ratio`）之間硬碰撞與讓路，核心以外的身體重疊依深度以 `soft_separation_rate` 慢慢推開；攻擊看 `attack_range`（身體表面到玩家身體表面）與每種怪的 `attack_interval`，附近有障礙物時攻擊前檢查視線；先以「沒寫新欄位 = 舊行為」的預設值確認六局整合測試完全不變，再一次開一種行為。參數【提案】`core_ratio` 0.75、`soft_separation_rate` 0.5、`separation_stiffness` 1.0、`default_attack_range` 1.0、`hash_cell_size` 1.6，測試怪傷害 1／2／7、間隔 1.5／1.5／2.0（掃描結果在報告 2.3）。**驗收全部達標**：同時攻擊 10.0／21.2／21.4（門檻 8／14／16）、外緣 6.8（≤ 7.5）、核心距離 0.95 倍（≥ 0.9）、劍士 8.0 秒／魔法師 2.3 秒死亡、5 隻標準怪 2.8%／秒、長牆 30／60 秒過牆 77／97 隻（過牆 90% 44.5 秒）。新增 `test_crowd_pressure`（4 項）、`test_crowd_collision`（6 項，含凍結、暈眩在攻擊距離內不出手；以探針關掉新規則時 4 項失敗、只關視線時薄牆那項失敗），`test_enemy_manager` 的「重疊不超過 25%」改為「中心距離 ≥ 核心距離 0.9 倍」；共 291 測試全過、`check.ps1` 全綠。**整合測試六局**：劍士 206.5／186.7、魔法師 113.3／128.3 秒到 Lv.8（WP3A.2：172.3／204.1、113.5／116.0），三選一劍士 137.3、魔法師 143.9 秒到 Lv.10，都沒死。`horde_200` 32 項通過（重疊檢查改為核心距離），截圖已檢視：`04_surrounded` 快而脆的擠在最內圈、標準怪在外、慢而硬的落在最外圍，身體互相重疊但沒有兩隻疊在一起；`03` 空地上的怪彼此分開，長牆下端仍排成一列（WP3A.4）；從牆右側出發的 7 隻全部繞過來。`status_showcase` 的「凍結、暈眩完全不動」失敗（被路過的怪擠動 0.078），改為檢查速度為零、位移 < 0.2（重跑 2 次通過）。`combat_basic` 第一次就 42 項通過（劍士 168 秒、魔法師 106 秒到 Lv.8；0:44 的截圖已檢視）；`smoke`、`move_basic`、`skills_showcase`、`sw_skills`、`mg_skills`、`hud_stats`、`levelup_ui` 通過。`stress_600` 同時段前後對照（worktree 跑改動前的 commit）：平均 143.9 → 139.7、最低 50.5 → 56.0 FPS，成對處理 0.98 → 1.28 ms，怪物邏輯 2.41～2.48 ms（門檻 2.5，餘裕很小）；絕對門檻今天連改動前都達不到（同 WP3A.2） |
| 2026-11-14 | WP3A.4 繞牆不卡：牆邊成本、生成點、回收 | **探針**：長牆過牆慢的原因是牆下端轉角的漏斗加上玩家側的怪群（上端的縫太窄，沒有怪走），沒過牆的都在轉角。**實作**：`FlowField` 保留路徑長度（`lengths`、`distance_at`、`target_point`，不含牆邊成本，貼牆的外擴格也有長度）、牆邊成本 `flow_wall_cost`（分桶 16 → 64）、重算遲滯（玩家離目標格中心超過一格才重算）；`EnemySpawner` 的生成點要走得到（`is_reachable`，`max_path_ratio`）與分批回收（`EnemyManager.relocate`，回收紀錄放在 `EnemyManager` 跟著移除搬）；`core/map_rules.gd` 地圖規範；`map_test_arena` 標 `rules_exempt`。先以「沒寫新欄位 = 舊行為」確認六局整合測試與長牆數字完全不變，再逐一開啟。參數【提案】：牆邊成本 12（6 個種子的掃描）、`max_path_ratio` 2.0、回收 4 秒／45／3 秒／每步 4 隻／每 0.25 秒檢查。**驗收**：長牆過牆 90% 44.5 → **31.5 秒**（門檻 33.4；6 個種子平均 49.2 → 30.3）；卡住比例平均 0.0%（門檻 5%；另 4 個種子 0.1～1.2%）；場上滿時離玩家超過 45 的怪最多 78% → **0.5%**（門檻 10%）。中途發現 KiteBot 卡在長牆上端的窄縫時，流場目標格每次重算換邊、怪原地打轉（卡住比例 7.2%），加了遲滯後消失（推論：bot 的路線也變了，不能單獨歸因；遲滯本身另有測試）。新增 `test_enemy_recycle`（8 項）、`test_map_rules`（5 項）、`test_crowd_stuck`（2 項，整合）、`test_flow_field` 4 項、`test_enemy_spawner` 2 項、`test_crowd_pressure` 加過牆 90% 門檻；以探針關掉「走得到」時抽樣測試失敗（1377 個不合格點）、關掉回收時 5 項失敗。共 312 測試全過、`check.ps1` 全綠。**整合測試六局**：劍士 187.9／183.8、魔法師 120.0／110.8 秒到 Lv.8（WP3A.3：206.5／186.7、113.3／128.3），三選一劍士 141.0、魔法師 150.6 秒到 Lv.10，都沒死（只開牆邊成本、還沒開回收時劍士種子 1 曾在 Lv.7 死亡）。**事後修正**（第二個 commit）：「停住」判定的參考點在怪進畫面時重設，被甩在後面、正在走回來的怪出畫面 4 秒就被搬走；改為路徑變長時參考點跟著上移，新增 3 項回收測試（被甩在後面走回來的那項第一版失敗）、`test_flow_field` 牆邊成本 12 的三項變體與遲滯測試，長牆門檻改用 3 個種子平均（30.1 秒）。修正後卡住 0.0%／最大 1.6%、回收 206 次、場上滿時太遠的怪 0.0%；**開回收後劍士只用普攻 8 個種子有 2 個在 Lv.7 死亡**（不開回收 8／8 活著；開三選一 8／8 都到 Lv.10），所以只用普攻的回歸基準改為劍士 Lv.6、魔法師 Lv.8（報告 3.7）。319 測試全過、`check.ps1` 全綠、`combat_basic` 42 項通過（劍士 62 秒到 Lv.6、魔法師 102 秒到 Lv.8，戰鬥截圖已檢視）。`horde_200` 31 項通過（移除不穩定的繞牆檢查），截圖已檢視：`03` 牆下端是兩三隻寬、離牆一格的帶子（原本貼牆單列），`04` 完全包圍；實際畫面範圍 46.9 × 27.1、抽不到生成點 0 次。`combat_basic` 第一次就 42 項通過（劍士 162 秒、魔法師 102 秒到 Lv.8；`04` 截圖已檢視）；其餘 8 個情境通過。`stress_600` 與改動前的 commit 交替跑兩次：146.5／55.0 → 143.7／66.7、146.5／69.6 → 150.7／63.0 FPS，怪物邏輯 2.39 → 2.56、2.41 → 2.31 ms（方向相反，量測浮動）。報告 `phase-03a-crowd.md` 第 3 節 |
| 2026-11-14 | WP3A.5 參考對照的小修與階段收尾（階段 3A 完成） | **受傷數字**：`DamageNumberManager.KIND_PLAYER_HIT`（紅色、玩家頭上），0.25 秒內的傷害加到同一個數字（`add_player_hit`、`balance.damage_numbers.player_hit_merge`），顯示實際扣掉的 HP。**冷卻縮減點數【提案】**：`affixes.json` 的 `cooldown` 改為 6～12 點（依品質 6／7.5／9／10.5／12），`Formulas.actual_cooldown(基礎, 急速, 點數)` = 基礎 × 100 ÷ (100 + 急速 + 點數)；兩個普攻的卡池加上冷卻，點數加進普攻急速；卡片「冷卻縮減 +7.5」、tooltip「冷卻 3.96 秒（−21%）」。**升級畫面**：「技能 n／4」換成 `SkillBarHud` 圖示列（普攻也顯示等級，主畫面的技能列同樣）、滑鼠停留的 tooltip 改為不透明底色並可顯示在格子下方；新技能卡寫「類型・詠唱・冷卻」。新增 `test_cooldown_text`（3 項）、受傷數字 4 項、普攻點數與品質 2 項等，共 329 測試全過、`check.ps1` 全綠；整合測試三選一劍士 142.0、魔法師 145.5 秒到 Lv.10。**截圖已檢視**：`combat_basic/04b_player_hit` 玩家頭上紅色「1」、HP 122／123（第一版截到的是前一段留下的數字，補了「HP 已經減少」的檢查後才發現，已改為先清掉數字）；`levelup_ui` 三張（圖示列、tooltip「冷卻 5.84 秒（−3%）」、「冷卻縮減 +7.5」、新技能卡「單體・冷卻 4.9 秒」、新增的指定卡組步驟中烈焰爆斬「範圍・詠唱 0.6 秒・冷卻 4.9 秒」）；`hud_stats/02_tooltip`。**階段收尾**：11 個情境全部重跑通過；`stress_600` 三種負載與 3A 前的 `e53c12f` 同時段交替各兩次：平均 FPS −2%～−5%、怪物邏輯 2.0 → 2.3 ms（成對處理 0.96 → 1.23，WP3A.3 軟碰撞的代價），`--statuses=on` 2.65 → 2.87 ms；報告 `docs/reports/phase-03a-review.md` |
| 2026-11-14 | WP3.2 寶箱與局內道具 | **道具**：`data/run_items.json` 十種靈藥、十種祝福、六種料理（射程祝福只給劍士）；`RunInventory` 5 格，抽到已持有的為升級（數值相加，不佔新格）。新數值 `discovery`、`dot_bonus`、`area_bonus`、`xp_gain`、`silver_gain`、`melee_range_bonus`、`periodic_heal`（`CharacterStats.bonus`），各自接到讀它的地方：範圍和範圍詞條相加（`SkillInstance.area_multiplier`，半徑／投射物／環繞／火牆都用）、持續傷害、近戰普攻射程、拾取時乘的經驗與碎銀、每 5 秒回復、發現率接到升級與寶箱的卡池（原本沒接）。**寶箱**：`ChestField`（同時一個、8 秒出現、12 秒再出現、離玩家 12～24 單位且流場走得到、走進才觸發）、價格 30／57／86／117；碎銀不足提示且不扣錢、沒卡可抽不扣錢；開箱時戰鬥停止，和升級同一步時先升級。**碎銀與磁鐵**：每擊殺 1 碎銀（黃色拾取物、會被磁吸）、0.3% 磁鐵（撿到時當下場上的魂晶與碎銀都飛回來、橫幅）。`Battle.loot_enabled` 預設關（獨立的 `loot_rng`），關閉時六局整合測試與之前完全相同（95.2／87.3、114.3／111.9、142.0／145.5）。**介面**：左上角碎銀與道具列、畫面邊緣的寶箱方向箭頭、寶箱介面共用 `LevelUpPanel`。新增 `test_run_items`（15 項，含 26 件道具的文字，26 件道具以傳說品質逐一檢查讀它的地方有變，另有精確數值）、`test_chest_flow`（16 項；寶箱位置「走得到」以探針關掉時會失敗）、`test_run_loot`（整合：第一個寶箱 46～51 秒買得起）；共 361 測試全過；`test_data_schema` 檢查新的 balance 區段、`check.ps1` 全綠。**情境 `chest_ui`** 62 項通過（最後一段在玩家旁邊生怪、普攻打死後碎銀真的掉落與撿到，寶箱依計時自己出現），6 張截圖已檢視：`01` 寶箱在右邊畫面外，右緣有黃色箭頭；`02` 地上 6 顆黃色碎銀、1 個紫色磁鐵、木箱金蓋的寶箱，箭頭消失；`03` 「碎銀不足：需要 30」、碎銀 5；`04` 寶箱介面「選擇一件道具・−30 碎銀」「道具 0／5」、三張「新！」卡（護甲靈藥 受到傷害 −3% 稀有、射程祝福、智慧祝福）；`05` 滿 5 格後三張「+1」卡「Lv.1 → Lv.2」「（合計 最大 HP +30）」；`06` 磁鐵橫幅、碎銀與魂晶正飛回來。其餘 11 個情境重跑通過；`combat_basic` 的「受傷數字出現時 HP 已減少」一度失敗（HP 接近上限時 1 點傷害被自然回復補回），改為累計等待期間的 `step_hits_taken`。`stress_600`（戰利品關閉）150.5／64.4 FPS、1% low 80.3，與 3A 收尾相當。小地圖標記延到 WP3.6 |
| 2026-11-14 | WP3.3 神祇 | **13 位神祇**（劍士：提爾、蘇爾特、維達、烏勒爾、海姆達爾、芬里爾之血；魔法師：洛基、巴德爾、絲卡蒂、尤彌爾之息、奧丁、索爾、芙蕾雅），資料在 `data/gods.json`（數值 = 基礎 + 每層 × 精煉），效果與數值見 `03-formulas.md` 第 14.2 節。**做法**：`GodModifier`（`game/skills/gods/`，基底 + 9 個子類別）掛在 `SkillInstance.god`：參數倍率／加值、技能倍率、這個技能的爆擊加成（`DamageCalculator.roll` 新增兩個可選參數）、`on_cast`（含二重詠唱）、`on_hit`（只看這一步的直接命中，所以神祇造成的傷害不會連鎖觸發）、`on_player_hit`、`step`（延遲效果只記位置）；神祇的傷害記在原技能名下。**卡池**：`DraftCard.Kind.GOD`、`DraftPool.god_candidates`（和道具同一池，權重 2；只出本職業、已擁有技能含普攻；拿到後只出同一位的精煉；精煉上限 10；不佔道具欄）；`DraftContext.god_swap` 留給 WP3.4。介面：寶箱的神祇卡（「神祇」「新！／精煉」「轉化：技能」、填好數值的說明、傳說）、tooltip 的「神祇：名稱　精煉 n」。**先接線、後加神祇**：神祇表是空的時六局整合測試與之前完全相同（95.2／87.3、114.3／111.9、142.0／145.5），`chest_ui` 關掉神祇表（揮砍一開始就有維達可抽）。新增 `test_gods`（19 項：資料雙向對應、每職業 ≥ 6、15 位神祇的說明在精煉 0 與上限都填好數值、每位已實作神祇精煉 0 與較高精煉的精確數值 + 實際戰鬥的接線、tooltip 的爆擊率含提爾、反傷不延長挑釁）與 `test_god_pool`（4 項：卡池的規則與 2000 次寶箱抽樣），共 384 測試全過、`check.ps1` 全綠。**情境 `gods_showcase`** 66 項通過，15 張截圖已檢視：`01` 寶箱兩張橘框「神祇」卡（維達、提爾）「轉化：揮砍／狂擊」、說明數值已填、傳說；`02` 拿提爾後只剩一張「精煉 0 → 1」卡（+27.5%／+55%）；提爾（精煉 10）金色放大的爆擊 407（= 74 × 2.2 × (1.5 + 1.0)，第一版截到的 163 是一般傷害，改為等到狂擊真的爆擊才截圖）；蘇爾特 橘色燃燒地面、每跳 30；維達 淡藍震擊、周圍各 74；烏勒爾 五道劍氣扇形散開；海姆達爾 六隻走近的怪各吃 139 反傷（74 × 1.5 × 1.25）；芬里爾之血 HP 55／120 時旋風斬大到打到外圈；洛基 六顆小火球；巴德爾 黃色第二次爆炸 71；絲卡蒂 數個淡藍碎裂、擊殺 9；尤彌爾之息 半徑 4 的脈動 28；奧丁 七發英靈彈；索爾 連鎖線 43／22；芙蕾雅 連鎖閃電擊殺、HP 34 → 40。**過程中修正**：手動呼叫神祇的測試要先重建空間格（新生成的怪查不到）；延遲效果的計時存在 float32，0.6 − 0.6 剩一點點正數（加容許誤差）；芬里爾之血持有 `Battle` 造成循環參照、情境結束時 leak（改為只記 `RunState`）；絲卡蒂的「凍結」原本漏判（`speed_factor` 不含凍結）；卡片說明三行時「傳說」被擠出卡外（說明縮短為兩行）；烏勒爾散開角度 × 2 時五道劍氣疊成一團（改 × 3）。**審查後修正**：海姆達爾的反傷記在挑釁名下、又在 `apply_on_hit` 之前，會再觸發挑釁的易傷與拉近，讓易傷一直延長（改為命中效果只從這一步普攻之後的命中開始；以探針改回時新測試失敗）；技能 tooltip 的爆擊率加上提爾的加成。其餘 11 個情境重跑通過（`chest_ui` 62 項、`combat_basic` 44 項）；`combat_basic` 一度失敗「受傷數字出現前確實被打到（0 下）」：清掉數字後畫面下一幀才同步，前一段留下的紅色數字讓等待迴圈馬上結束，已改為先等一幀（重跑通過，`04b_player_hit` 截圖已檢視：玩家頭上紅色 1、HP 122／123）。`stress_600` 預設 148.9／70.2 FPS、1% low 81.9（WP3.2：150.5／64.4／80.3）；`--skills=on` 144.3／52.4 FPS、1% low 78.6，技能段每幀 0.052 ms（WP3A.2：0.049～0.052），神祇改到的熱點（`param()`、`roll()`）沒有變慢；神祇本身沒有量（`stress_600` 沒有開神祇的模式） |
| 2026-11-14 | WP3.4 抽選特權（局內） | 五種特權：重抽全部、重抽卡片、放逐、專注、變換神祇（S1.6-08、SV-08），升級三選一與寶箱都能用。等級（= 每局次數）在 `balance.json` 的 `privileges`（上限 5／10／4／2／1，初始 1／2／1／0／0），除錯面板（F1）可以改。**做法**：狀態在 `DraftPrivileges`（`core/draft/`），操作是 `DraftActions`（`game/arena/`）的靜態函式（`Battle` 公開方法已到上限）；`DraftPool` 的道具與神祇也看放逐與專注，`draw`／`draw_items` 加 `exclude`，新增換一張卡的 `replacement_pool`／`replacement`。規則見 `03-formulas.md` 第 18.1 節：沒有次數或操作不會改變任何東西時不能用（不扣次數、不用亂數）；重抽卡片「同技能換詞條、新技能換新技能、寶箱換其他道具或神祇」；放逐的卡換成卡池的其他卡，沒得換就拿掉，最後一張不能放逐；變換神祇有次數時才出其他神祇、選了才扣。**先接線、後加操作**：只把放逐、專注、變換神祇接進 `draft_context()` 時，六局整合測試與之前完全相同。新增 `test_draft_privileges`（12 項：等級與次數、沒有次數時卡與亂數都不變、重抽全部（升級與寶箱，一個技能一張、卡池不夠時補舊卡、沒得換時不允許）、重抽卡片（同種、同技能、其他卡不變、沒得換時不允許）、放逐（換卡、同技能兩張一起換、拿掉、最後一張不允許）、**放逐後抽樣一萬次**（未學技能、已學技能、普攻、新道具、已持有道具、目前的神祇都沒出現，沒放逐的照常出現）、**專注的頻率**（只抽一張時 = 3w ÷ (W + 2w)，升級與寶箱各一萬次、誤差 2%）、變換神祇的完整流程），共 396 測試全過、`check.ps1` 全綠。**情境 `privileges_ui`** 78 項通過，5 張截圖已檢視：`00` 按 F1 的除錯面板多了「抽選特權等級」五個欄位（在欄位輸入專注 2、變換神祇 9 → 夾在 1），面板在畫面內；`01` 每張卡下方「重抽 3／專注 2／放逐 2」、下方「重抽全部 1」，版面沒有疊到技能列；`02` 點專注後介面沒關、第一張「1 ×3」、「專注 1」、那張的專注變灰；`03` 重抽第二張、放逐第三張、重抽全部之後三張都是新的卡（橫掃、旋風斬、揮砍射程 +20% 標 ×3），「重抽全部 0」變灰；`04` 寶箱裡維達的卡（情境先確認卡池真的會出維達，再把第二張指定成維達，不是抽到的）標「變換」，品質那一行是紅字「取代提爾：精煉 2 歸零」，點它之後換成維達、精煉 0。**審查後補強**：情境改為按 F1 透過除錯面板的欄位設定等級（原本直接呼叫函式，沒驗證到欄位）；「重新開始」會重建場景，等級回到初始值、欄位同步（試玩說明已註明）。**過程中修正**：變換卡的說明多一行（神祇名稱含稱號、換成兩行）時把「傳說」擠到按鈕上，改為只寫名字、放在品質那一行。其餘 12 個情境重跑通過（`levelup_ui` 50 項、`chest_ui` 62 項、`gods_showcase` 66 項、`combat_basic` 44 項等）；面板截圖重新檢視了這三張：`levelup_ui/02_upgrades` 滿欄只有強化卡、「專注 0」灰；`chest_ui/05_full` 三張「+1」卡與按鈕列；`gods_showcase/02_chest_refine` 只有一張精煉卡時「重抽」「放逐」「重抽全部」都是灰的（沒得換、最後一張）。`stress_600` 未重跑：特權只在選卡時計算，戰鬥中每幀的程式沒有改（階段收尾時一起重跑） |
| 2026-11-14 | 凌晨工作包複查（WP3A.4、WP3A.5、WP3.2、WP3.3、WP3.4；使用者要求） | **做法**：對照規格與規劃書的完成條件逐項檢查、讀新增的主要程式（`Battle`、`DraftPool`、`DraftActions`、`DraftPrivileges`、`RunInventory`、`ChestField`、神祇）、搜尋寫死的顯示文字與沒走 `Rng` 的亂數（都沒有）、重跑 `check.ps1` 與全部 13 個情境加 `stress_600`、重看截圖。**結論**：五個工作包的完成條件都有達到，數值與規格相符（26 件道具的範圍、特權上限、寶箱價格）。找到並修正的問題：(1) **神祇只做了 13／15 位**（最低交付達標、目標沒達到，而且沒有排進任何後續工作包）→ 補上馬格尼（霸體 → 護盾，新機制 `RunState.shield`）與穆斯貝爾之子（環形火牆，8 段 `WallManager.add_segment`），設計見待審稿第 22 項；(2) **升級與寶箱面板的標題和上方計時疊在一起**（WP3.1 起每張面板截圖都有，之前沒注意到）→ 面板顯示時藏起計時；(3) **磁鐵橫幅的字句和參考作品的一模一樣** → 改寫；(4) 追溯表沒跟上：S1.4-04 數字鍵選卡、回復祝福、道具列的狀態補上，效能表補上階段 2 與 3A 兩列；(5) 道具列與碎銀的位置和 SV-02／SV-04 不同（暫放左上角）→ 寫進 WP3.6。**沒有改的**：效能比 3A 前慢 2～5%（待審稿第 18 項，等使用者決定）；`--loot=on` 與神祇的效能量測仍未做（階段收尾）。**驗證**：新增 `test_gods_defense`（4 項：護盾的精確數值與上限、有無神祇的對照戰鬥扣血比較、火圈八段的幾何與每一下傷害、有無神祇時怪能不能走到玩家身邊）、`test_god_pool` 加「不認得的效果不進卡池」；共 400 測試全過、`check.ps1` 全綠（中途 gdlint 因 `test_gods.gd` 超過 20 個公開方法失敗一次，拆檔後通過）。13 個情境全部通過（`gods_showcase` 74 項、`chest_ui` 62、`privileges_ui` 78、`levelup_ui` 50、`combat_basic` 44；`gods_showcase` 第一次失敗：馬格尼那段用的怪每下只扣 1 HP，護盾到不了我設的 1.0 門檻，改用打得較重的怪並把條件改為「有護盾」）。**截圖已檢視**：`gods_showcase/08_sw_magni` 六隻怪圍著劍士、頭上紅色 4、腳下霸體的金色閃光、「HP 116 / 120（護盾 1）」；`11_mg_muspel` 橘色八邊形火圈圍住魔法師，八隻走過來的怪全部停在圈外、各 37 與燃燒 11；`levelup_ui/01` 標題「升級！」上方不再有計時；`chest_ui/06` 橫幅「磁鐵！魂晶與碎銀全數歸來」；另外重看了 `chest_ui/04`、`privileges_ui/04`、`gods_showcase/01`。**效能**：`stress_600 --skills=on` 與改動前的 commit 交替各兩次，改動後 155.7／140.8、改動前 152.8／137.2 FPS（最低 60.3／63.9 對 49.5／52.0），沒有退步；第二輪兩邊都慢約 10%，是機器狀態。批次中有一次量到最低 37.5 FPS（單一長幀，當時同時在跑其他指令），重跑兩次為 57.1／52.2 |
| 2026-11-14 | 第 11～22 項審稿回覆與資產決定的整理（Fable 5.2，只改文件） | 使用者在 `respones.md` 回覆待審稿第 11～22 項與資產管線的 8 個決定事項。**沒有改程式與資料，沒有跑測試。** 新增 `docs/plans/phase-03b-review-fixes.md`（4 個工作包，寫明要動的檔案、會變的數字、驗收）；`01-spec.md` 新增 D-13～D-16、SX-15、SX-16，修訂 D-06、D-08、D-09、SX-14、S1.6-01、S1.6-08；`03-formulas.md` 第 4、12、14.1、14.2、18.1 節加上「3B：已定案、待實作」的段落（程式現況的描述保留，實作時再換掉）；`02-naming.md` 加 6 位一般神祇與兩個被動；追溯表加 6 列；`phase-03`、`phase-05`、`phase-07`、`phase-08`、`00-master-plan.md`、`05-art-direction.md`、`CLAUDE.md`、`backlog-v1.1.md`、`.gitignore` 同步。看了展示圖 `02_battle_marches_horde.jpg`、`05_levelup.jpg`（深色石板底、細金結繩紋邊框、寫實手繪圖示；版面和規格 SV-02～04 一致），據此寫了 UI 材質方向 |
| 2026-11-14 | WP3B.1 冷卻縮減上限、重抽規則、單體貫穿（Opus 5.5） | **冷卻縮減點數**（D-14）：`Formulas.cooldown_reduction_ratio` = 0.25 × 點數 ÷ (點數 + 20)，`actual_cooldown(基礎, 急速, 點數, 上限, 半值)` = 基礎 × 100 ÷ (100 + 急速) × (1 − 縮減比例)；上限與半值在 `balance.json` 的 `cooldown_points`，由 `CharacterStats.cooldown_points_cap／_half` 帶給技能；普攻間隔改為武器間隔 × (1 − 縮減比例) 再算急速。**重抽強化卡**（S1.6-08 補充）：`DraftPool.replacement_pool` 的強化卡分支改為同技能全部可抽詞條（含原本那個、只排除畫面上的其他卡），所以強化卡只要有次數就能重抽。**單體貫穿**（S1.5-04 補充）：火矢、冰矢卡池加 `pierce`（`skill_tags.json` 的 single 標籤也加），`SingleTargetBehavior` 打完目標後擲貫穿，沿玩家 → 目標方向找後方最近、看得到、還沒打過的一隻（寬 `params.pierce_width` 0.5、到射程 × `pierce_reach_factor` 1.5），同樣三發；tooltip 有貫穿時多一行「貫穿機率 n%」。測試用的 `forced_pierce` 可繞過 75% 上限。**測試**：`test_formulas_stats` 換成五組新向量 + 「0～10000 點單調、邊際遞減、永遠 > 75%」（第一版以不同步長比較邊際效益而誤判失敗，改成每點平均）；`test_draft_privileges` 新增重抽 2000 次（原詞條比例 0.255，期望 0.250，4 種詞條；只有一種詞條也能重抽並扣次數）；`test_mg_skills` 新增貫穿兩項（貫穿 0 只打主目標；強制 100% 時直線上三隻各三發、線外與牆後不受傷、貫穿到的也燃燒；上限 75% 與 tooltip）；`test_cooldown_text`、`test_damage_report`、`test_skill_framework`、`test_level_up_draft` 的期望值改成新公式。共 404 測試全過、`check.ps1` 全綠。**整合測試六局**：只用普攻 劍士 95.2／87.3、魔法師 114.3／111.9 秒（完全不變）；三選一 劍士 142.0 → 142.1、魔法師 145.5 → 146.0 秒到 Lv.10。**情境**：`mg_skills` 41 項（新增第 12 張 `12_mg_fire_bolt_pierce`：玩家左方一直線四隻都閃白、各 56，橘色光束畫到最遠那隻，線外黃色暈眩那隻沒受傷）；`hud_stats` 15 項（狂擊先給 30 點冷卻縮減再截 tooltip：「冷卻 2.48 秒（−17%）」=3 × 急速 0.97 × 0.85、「強化來源：冷卻縮減 +30」，舊算法會是 2.25 秒）；`levelup_ui` 50 項、`privileges_ui` 78 項通過，截圖 `levelup_ui/02_upgrades`、`privileges_ui/03_after_privileges` 已檢視（卡片「冷卻縮減 +7.5」、按鈕列不變）。另外記錄使用者對確認事項 1、2 的回覆（魔力彈基礎 1 發、可抽數量卡最多 3 張；S1.5-06 取消，實作在 WP3B.2）。`stress_600` 未跑：冷卻只在施放時計算一次，貫穿只在火矢／冰矢有貫穿時才多查詢，每幀的熱點沒有改（階段 3B 收尾時一起重跑） |
| 2026-11-15 | 3D 資產管線精簡、玩家模組化部件、提示詞改寫（Fable 5.2，只改文件） | 使用者要求：精簡 ChatGPT 產生的通用管線；玩家只做男、女，上衣、下衣是可混搭的部件、沒有職業裝，只標示職業能不能裝；評估「所有部件放同一張圖再裁」；怪物一體成形或下載現成模型。**沒有改程式與資料，沒有跑測試。** 新增 `docs/design/08-asset-pipeline.md`（原則 5 條、分類與路徑、六站流程、參考圖規格、部件切法、免費模型的採用條件、檢查點、目錄與命名、七項尚未驗證的假設與退路、從通用版刪掉的內容）。**同一張圖的結論**：不建議；裁圖沒問題，但每個視角像素太少、Tripo 會各自縮放所以「同比例」帶不進 3D、一格壞掉要整張重來、小圖多容易出錯；改用一張圖一個部件三個視角，並把定稿的身體圖當參考圖上傳來維持一致。**部件做法**【提案】：一張整套服裝的圖 → 一次 Tripo 生成 → 依骨架關節切成上衣與下衣，接縫用腰帶遮；頭髮從「同一顆頭加頭髮」的模型取出殼；手永遠用基底的手；每個性別只上 Mixamo 一次。`asset-prompts-pilot.md` 的 A 節重寫（身體 2、頭 2、髮型 8、服裝 4、怪物樣品 2、設計參考 2）；`05-art-direction.md` 第 4、5、9 節與積分預算重估（1600 + 預備 400 = 約 2000，沒有餘裕）；`phase-07-art-3d.md` 的 WP7.0～7.3、7.5；`01-spec.md` D-17；`02-naming.md` 玩家外觀部件；追溯表 D-17；`CLAUDE.md` 文件地圖；`asset-pipeline-discussion.md` 第 7 節 |
| 2026-11-15 | WP3B.2 魔力彈、普攻的被動、橫掃退場（Fable 5.2） | **魔力彈**（D-09 修訂）：基礎 1 發、MATK × 1.6【提案】，卡池加數量（每張 +1、最多 3 張，S1.5-06 取消）；全部鎖定同一個目標，以「玩家 → 目標」為中線每發間隔 24° 對稱散開（總張角上限 90°），發射後追蹤，目標先死的不再轉向。**追蹤的做法和規劃書不同**：規劃書提案固定每秒 240°，實測兩發在 1 單位內就併攏（最遠相隔 0.13，看不出扇形）、4 發打 2～3 單位外的小怪只命中 2 發（外側兩發繞著目標轉）；改為「偏離中線的先直飛距離的 40%，再以 max(每秒 60°, 1.5 × 速度 ÷ 離目標的距離) 轉向」（`ProjectileManager.homing_delays`／`homing_gains`；係數 > 1 就不會繞圈，推導在 `03-formulas.md` 9.2）。**普攻的被動**（SX-14、SX-16）：`data/passives.json`（橫掃 50／75／100%、貫穿魔彈 +20／35／50%，各 3 級）、`BasicAttack.set_passive`／`apply_passives`、`classes.json` 的 `pre_talent_passives`（預設空）、除錯面板「普攻被動等級」欄位、tooltip 多一行；橫掃波及的命中標成 `HitLog.splash`，不觸發神祇（維達只算主目標）；貫穿過追蹤的目標後直線飛。**主動技能橫掃移除**：刪 `sw_cleave.json`、`arc_behavior.gd`，扇形判定搬到 `ArcShape`，`Arena` 的扇形改由有被動的揮砍觸發。**做法**：先接被動（預設關）確認六局數字完全不變，再移除橫掃，最後改魔力彈。**測試**：新增 `test_magic_missile`（10 項）、`test_basic_passives`（10 項）、`test_data_schema.test_passives`、`test_draft_pool.test_magic_bolt_count_cards_cap_at_three`，改寫 `test_sw_skills`、`test_mg_skills`、`test_line_of_sight` 的對應項目；三個探針（固定 240°／貫穿後繼續追蹤／波及也算維達）各自讓對應的新測試失敗後移除。共 424 測試全過、`check.ps1` 全綠。**整合測試六局**：劍士只用普攻 95.2／87.3 秒到 Lv.6（不變），三選一 142.1 → 142.6 秒到 Lv.10（橫掃退出卡池）；魔法師三選一 146.0 → 139.0 秒到 Lv.10；**魔法師只用普攻原本 114.3／111.9 秒到 Lv.8，現在在 Lv.6／Lv.7 死亡**——8 個種子掃描：全部活著到 Lv.6（93～120 秒）、6 個到 Lv.7、2 個到 Lv.8，命中率約 98%，是 1 發清怪速度（約原本的一半）的數值問題，不是追蹤或 bot 的問題；照規則把回歸基準降到 Lv.6（119.5／94.4 秒），沒有動玩家或怪物數值（見待審稿第 23 項）。**情境**：`sw_skills` 58 項，截圖 `02_passive_cleave` 已檢視（扇形亮起，主目標 74、扇形內三隻各 56，背後與射程外兩隻沒受傷；被動從除錯面板的欄位設成 2 級）；`mg_skills` 61 項，新增三張已檢視：`13_mg_basic_fan2`（兩道白點軌跡 V 字散開、約四成路程後彎回、收在同一隻上，旁邊那隻沒受傷）、`14_mg_basic_fan4`（四道軌跡 ±12°、±36° 都收在同一隻）、`15_mg_basic_passive_pierce`（一道直線穿過一排四隻飛到射程盡頭，線外那隻沒受傷）；`privileges_ui/00_debug_panel`（多了「普攻被動等級」一列，面板底部在技能列上方）、`03_after_privileges`（卡池已沒有橫掃）已檢視；`combat_basic` 44 項（劍士 62 秒、魔法師 71 秒到 Lv.6；`07_mage_fight` 已檢視）；其餘 9 個情境重跑通過。**效能**（`stress_600`，和改動前的 commit 同時段交替）：預設負載改動前 142.2／61.8、154.6／59.4 FPS（平均／最低），改動後 146.1／61.9、146.2／60.4；投射物那一段每幀 1.054、1.025 → 1.041、1.050 ms（平均 +0.6%，門檻 +10%），怪物邏輯 2.29、2.19 → 2.25、2.24 ms。`--skills=on` 改動前 146.4／55.8、改動後 149.3／56.1 FPS，投射物 1.029 → 1.021 ms。新增的 `--homing=on`（補發的 200 顆全部追蹤，遠超過實際遊玩的最多 4 發，當成本上限）137.9／54.2 FPS、投射物 1.315 ms（比不追蹤多約 26%，0.27 ms）。沒有退步 |
| 2026-11-15 | 裝備欄與基底身體的修訂（Fable 5.2，只改文件） | 使用者：「披肩改成下衣，因為 3D 模型有分上下衣」「基底身體男生跟女生只需要穿內衣三角褲，後續服裝可能會有露肚子或吊嘎」。**沒有改程式與資料，沒有跑測試。** `01-spec.md` SX-09、S1.10-02、D-17；`02-naming.md`（部件表、裝備基底名的例子）；`08-asset-pipeline.md` 4.2 重寫（基底 = 全身皮膚 + 內衣褲；服裝只留衣服的殼、穿在基底外面；被蓋住的身體區域隱藏；袖長限制取消；亞麻衣褲不再是基底的一部分；新增兩項待驗證的假設）；`05-art-direction.md`、`phase-05`、`phase-07`；`asset-prompts-pilot.md` A1 兩段身體提示詞改寫（男：三角褲；女：裹胸與三角褲；深灰、赤腳）、A4 服裝共用段（拿掉「袖子到手腕」）；`asset-prompts-mockups.md` 的欄位文字（已生成的展示圖不會變）。細節是我補的，列在待審稿第 24 項 |
| 2026-11-15 | WP3B.3 一般神祇（Fable 5.2） | **6 位一般神祇**（D-15、SX-15）：摩迪 STR／物理傷害（劍士）、赫爾莫德 AGI／急速、伊登 VIT／最大 HP%、密米爾 INT／魔法傷害（魔法師）、布拉基 DEX／詠唱速度、諾倫 LUK／爆擊率；資料在 `gods.json`（`kind: "blessing"`），規則在 `03-formulas.md` 新的第 14.3 節。**做法**：`RunBlessings`（`core/items/`，每位神祇是 StatBlock 的一個來源）、`DraftCard.Kind.GOD_BLESSING` 與 `DraftPool.blessing_candidates`（併進寶箱卡池，每位權重 1、平均分給兩個詞條，同一組同一位只出一張 = `DraftCard.conflicts_with`）、`CharacterStats.damage_bonus(scaling)`（物理／魔法傷害只加在對應的技能上，`DamageCalculator` 與 tooltip 都走它）、重抽卡片換同一位神祇的詞條（含原本那個）、放逐與專注以神祇為對象；介面 `LevelUpPanel.describe_blessing`（「神祇」「新！／+1」「司掌 STR」、詞條與合計、品質）與 `BlessingBarHud`（左上角道具列下面的圖示列 + 滑鼠停留的 tooltip）。**先接線、後加資料**：沒有一般神祇資料時 424 測試全過，六局與 `test_run_loot` 的數字完全不變（95.2／87.3、119.5／94.4、142.6／139.0；第一個寶箱 49.5／46.2／51.2／50.3 秒）；加資料後這些數字仍然不變（headless 測試預設沒有神祇表）。**測試**：新增 `test_god_blessings`（14 項：資料、12 個詞條 × 最低／最高品質的精確數值與「其他 11 項不變」、衍生數值照公式（STR +5 = ATK +15 等）、物理／魔法只影響對應 `scaling` 且和傷害靈藥相加、重複拿相加且不重複疊加修飾器、職業過濾與權重、只抽一張一萬次（每位 1／33 ± 1%、兩個詞條各半、品質會擲）、道具欄滿與有轉化神祇時照樣出現、同一組同一位只出一張（2000 組）、選卡生效、重抽卡片 2000 次（都是同一位、原詞條 0.5 ± 0.05）、重抽全部／專注／放逐、卡片與 HUD 文字）；`test_gods` 三項資料檢查改為只看轉化神祇、`test_data_schema` 加 `gods` 區段。**三個探針**（忽略 `scaling`／關掉同神祇重抽／關掉同一位只出一張）各自讓對應的測試失敗後移除。共 438 測試全過、`check.ps1` 全綠。**情境**：新增 `blessings_ui` 52 項通過，5 張截圖已檢視：`01` 寶箱三張卡——摩迪藍框「神祇・新！・司掌 STR・STR +3・稀有」、伊登橘框「最大 HP +15%・傳說」、爆擊靈藥綠框；`02` 選了摩迪後左上角道具列（仍是 0／5）下面出現「神祇　摩迪 ×1」，滑鼠停留的 tooltip「摩迪（勇武）／STR +3」；`03` 再開寶箱，摩迪的卡寫「+1」「STR +2（合計 STR +5）」；`04` 點「重抽」後仍是摩迪、詞條換成「物理傷害 +10%」、三張卡的重抽次數 2 → 1；`05` 兩格圖示「摩迪 ×2」「伊登 ×1」、伊登的 tooltip「最大 HP +15%」、HP 120 → 136。`gods_showcase` 第一次失敗 8 項（寶箱那段假設卡池只有轉化神祇），改為那一段只留轉化神祇後 74 項通過；其餘 13 個情境重跑通過（`privileges_ui` 78、`chest_ui` 62、`levelup_ui` 50、`hud_stats` 15、`sw_skills` 58、`mg_skills` 61、`combat_basic` 44：劍士 62 秒、魔法師 73 秒到 Lv.6 等）。**效能**（`stress_600 --skills=on`，和改動前的 commit 同時段交替各兩次）：改動前 146.6／56.1、139.1／57.5 FPS（平均／最低），改動後 152.6／59.8、137.6／46.6；技能那一段每幀 0.053、0.058 → 0.051、0.059 ms，普攻 0.029、0.033 → 0.027、0.032 ms，怪物邏輯 2.23、2.31 → 2.17、2.33 ms。第二輪兩邊都慢約 5～10%（機器狀態）；改動後第二輪的最低 46.6 是單一長幀（1% low 72.1，改動前同輪 77.8）。`damage_bonus(scaling)` 多的兩次查表量不出差別，沒有退步。階段 3B 的完整效能收尾在 WP3B.4 |
| 2026-11-15 | 3D 部件「只畫部件本身」與避免穿模（Fable 5.2，只改文件） | 使用者的 `respones.md`：(1) 髮型不該含頭、服裝不該含身體，各部件分開生成，由我在 Blender 組裝與精修；先以女角測試；(2) 頭髮與頭飾、其他裝備之間要避免穿模。**沒有改程式與資料，沒有跑測試。**打開檢視了 `art_source/ref3d/` 的十張圖（結果在 `asset-prompts-pilot.md` A0）：身體可用（解析度偏低）；髮型與服裝已經是「只畫部件」的畫法，圖本身乾淨；問題是兩套服裝都有兜帽與短披肩、高跟靴，`set_robe_f` v1 是落地斗篷不能切，`hair_f_01` 畫了半透明的脖子，三張圖有「DeeVid AI」浮水印（屍鬼那張蓋在背面的頭上）。`08-asset-pipeline.md`：4.1 改為只畫部件（寫明原本連頭、連身體一起畫的兩個理由：對位、空心物件生成 3D 的結果未驗證，以及退路）、4.2 的做法、新增 4.4 避免穿模、第 6 節加「部件組合」檢查點、第 8 節的假設換成新做法的；`asset-prompts-pilot.md` A0 新增、A3／A4 的共用段改寫、髮型與服裝的描述配合範圍規則調整；`05-art-direction.md`、`phase-07-art-3d.md`（WP7.0 樣品改為女性）同步。**未驗證**：整條管線仍然沒有實際跑過，4.4 的規則都是提案 |

## 目前的檔案配置

依 `04-architecture.md` 第 2 節。WP0.1 的實際落點：

- `autoload/*.gd`：6 個 autoload 空殼（架構文件原本沒列這個目錄，已補上）。
- `ui/main/main.tscn`：最小主場景，文字走翻譯鍵 `UI_APP_TITLE`、`UI_APP_SUBTITLE`。
- `data/strings/zh_TW.csv`：翻譯表，Godot 匯入後產生 `zh_TW.zh_TW.translation`（不進版控，匯入時重建）；`locale/fallback` 設為 `zh_TW`。
- `project.godot`：`untyped_declaration` 設為錯誤，漏寫型別的腳本無法載入。
- 空目錄以 `.gitkeep` 佔位；放進第一個真正的檔案時刪掉。
- `addons/gut/`：GUT 9.7.1（官方 `godot_4_7` 分支的釋出版），原樣放入、未修改、未啟用編輯器外掛（命令列執行不需要啟用）。
- `.gutconfig.json`：GUT 設定，測試目錄為 `tests/unit` 與 `tests/integration`，檔名前綴 `test_`。
- `gdlintrc`、`gdformatrc`：行寬 100，排除 `addons/`、`.godot/`、`_reference/`、`.artifacts/`；沒有關閉任何規則。
- `tools/_godot.ps1`：共用函式（找 Godot、執行並擷取輸出），由其他腳本 dot-source。
- `assets/LICENSES.csv`：授權登記表，匯入方式為 keep（`LICENSES.csv.import`）。
- `autoload/auto_test.gd`：解析 `-- --autotest=<名稱>`、設定視窗、載入並執行情境、寫 `result.json`、決定離開碼。沒有該參數時不做任何事。
- `autotest/_scenario.gd`：情境基底類別 `AutoTestScenario`（`@abstract`），情境 API 都在這裡；檔名底線開頭的不是情境。
- `autotest/smoke.gd`：開主場景、截一張圖。`autotest/selfcheck.gd`：情境機制的自我檢查。
- `tools/run_scenario.ps1`：執行情境並彙整結果；輸出在 `.artifacts/<名稱>/`（截圖、`result.json`、`run.log`）。

- `data/balance.json`：`player`（移速、半徑、轉身速率）、`camera`（俯角、視角、距離、跟隨速率、邊界餘裕）、`navigation`（可行走格邊距、卡住判定）。
- `data/maps/map_test_arena.json`：灰盒測試地圖；版面格式見 `04-architecture.md` 第 9 節。前四個障礙物是 `move_basic` 用的，**不要移動**；右下角（x、z > 72）刻意留空供鏡頭夾限測試。其餘 56 個由一次性腳本以固定種子產生後直接手動維護（腳本未保留）。
- `core/arena_map.gd`、`core/grid_path_finder.gd`：地圖邏輯與點地尋路（純邏輯，可 headless 測試）。
- `game/player/player_motor.gd`：玩家移動邏輯（RefCounted，不是節點）。
- `game/camera/follow_camera.gd`：戰鬥鏡頭（`Camera3D`）。
- `game/arena/arena.tscn` + `arena.gd`：灰盒戰鬥場景，依地圖資料建出地面（`ground_grid.gdshader`：格線、橘色邊界線、地圖外較暗）與障礙物節點（障礙物數量少，用一般節點）。玩家沒有物理節點，碰撞全在 `ArenaMap`。
- `autotest/move_basic.gd`：WP1.1 的情境；會在場景裡加定點標記與足跡，只存在於情境中。
- `.claude/skills/`：專案 Skill（`run-game`、`add-skill`、`phase-handoff`）。
- `.claude/settings.json`：常用指令允許清單（PowerShell 與 Bash 兩種規則：三個 `tools/*.ps1`、Godot headless 與 `--path .`、Blender `--background`、gdformat／gdlint、唯讀 git；`git branch` 只允許無參數、`-a`、`--show-current`）。要修改時請使用者自己改。
- `data/monsters.json`：3 種測試怪 `mob_test_brute`／`mob_test_grunt`／`mob_test_runner`（暫用 ID，階段 3 換成 `02-naming.md` 的正式怪物）。`balance.json` 新增 `enemies`、`spawner` 區段。
- `core/rng.gd`、`core/spatial_hash.gd`、`core/flow_field.gd`；`game/enemies/`（`enemy_manager.gd`、`enemy_spawner.gd`、`enemy_view.gd`、`enemy_greybox.gdshader`）。做法與實測數據見 `04-architecture.md` 第 5.1 節。
- `Arena` 多了 `rng`、`enemies`、`spawner`；直接開啟 arena 場景會自動生怪。情境不要怪時：`_arena.spawner.enabled = false` 再 `_arena.enemies.clear()`。
- `autotest/horde_200.gd`：WP1.2 的情境，`--count=<數量>` 可改數量（超過 250 時略過兩項與數量有關的檢查）。
- WP1.3：`game/arena/battle.gd`、`game/run/run_state.gd`、`game/combat/`（`basic_attack`、`hit_log`、`projectile_manager`、`projectile_view`、`damage_number_manager`、`damage_number_view`）、`game/pickups/`（`pickup_manager`、`pickup_view`）、`game/bot/kite_bot.gd`、`ui/hud/battle_hud.gd`（介面在程式中建立，沒有 .tscn）。做法見 `04-architecture.md` 第 5.2 節。
- `Arena` 現在由 `battle` 驅動；`arena.motor`／`enemies`／`spawner` 是 `battle` 底下的同一個物件。情境不要戰鬥時：`_arena.battle.combat_enabled = false`、`_arena.battle.player_damage_enabled = false`（`move_basic`、`horde_200` 已這樣做）。`_arena.autopilot = KiteBot.new()` 讓 bot 取代鍵盤。
- `autotest/combat_basic.gd`：WP1.3 的情境，約 3.5 分鐘，要加 `--autotest-timeout=420`。
- WP2.1：`core/stats/`（`modifier.gd`、`stat_block.gd`、`stat_ids.gd`）。`Formulas` 不讀檔：【提案】係數一律由呼叫端從 `GameData` 取出後當參數傳入（同 `run_level_xp_to_next` 的做法）。`Battle.starting_max_hp` 是目前唯一接上第 8 節的地方（Base 等級與素質在階段 4 接上角色存檔）。
- WP2.2：`core/stats/character_stats.gd`、`game/combat/damage_calculator.gd`、`game/enemies/enemy_statuses.gd`、`autotest/status_showcase.gd`。做法見 `04-architecture.md` 第 5.3 節、規則見 `03-formulas.md` 第 9.1 節。`classes.json` 的普攻已沒有 `damage`，改為 `scaling` + `multiplier`；普攻的 `interval` 仍是固定值（第 5 節的普攻間隔公式留給 WP2.3／2.4 的施放流程）。
- WP2.3：`game/skills/`（`skill_instance.gd`、`skill_caster.gd`、`targeting.gd`、`zone_manager.gd`、`orbit_manager.gd`、`skill_effects.gd`、`skill_view.gd`、`behaviors/` 下 9 個檔）、`ui/debug/debug_panel.gd`、`autotest/skills_showcase.gd`、`assets/icons/skill_placeholder.png`。做法見 `04-architecture.md` 第 7 節。普攻仍是 `BasicAttack`（WP2.4 把揮砍、魔力彈接進技能框架時再決定是否合併）。技能資料的 `god` 只檢查前綴，交叉引用要等階段 3 的 `gods.json`。
- WP2.4：`game/skills/behaviors/line_behavior.gd`、`autotest/sw_skills.gd`、`tests/unit/test_sw_skills.gd`。普攻的資料在 `data/skills/sw_basic.json`、`mg_basic.json`（`behavior` = `basic_attack`）；`Battle.new` 多了第 6 個參數（技能表，Arena 與整合測試傳 `GameData.skills`；單元測試可以直接給普攻設定字典）。
- WP2.5：`game/skills/behaviors/chain_behavior.gd`、`fire_wall_behavior.gd`、`game/skills/wall_manager.gd`、`autotest/mg_skills.gd`、`tests/unit/test_mg_skills.gd`。`stress_600` 多了 `--skills=on`。`ProjectileManager.fire` 的參數已到 gdlint 上限（10 個），追蹤彈改用 `set_last_homing` 另外設定；之後要加投射物屬性時照這個做法。
- WP3.1：`core/draft/`、`data/affixes.json`、`ui/hud/level_up_panel.gd`、`autotest/levelup_ui.gd`、`tests/unit/test_draft_pool.gd`、`tests/unit/test_level_up_draft.gd`。
- WP3A.1：`game/skills/behaviors/arc_behavior.gd`、`data/skills/sw_cleave.json`。`BasicAttack` 的近戰種類改名 `melee_single`（`KIND_MELEE_ARC`、`targets_in_arc`、`half_arc` 已移除，扇形判定在 `ArcBehavior.targets_in_arc`）。
- WP3A.2：`ArenaMap.line_of_sight`／`sight_end`／`obstacle_within`、`Targeting.can_see`／`visible_only`／`needs_sight`、`tests/unit/test_line_of_sight.gd`；`skills_showcase` 多了第 4 段（視線）與截圖 `06_line_of_sight`。
- WP3A.3：`EnemyManager` 的 `type_attack_interval`、`type_attack_range`、`step_hit_types`；`balance.json` 的 `enemies` 多了 `core_ratio`、`soft_separation_rate`、`default_attack_range`（沒寫時的預設值 = WP3A.3 之前的行為，單元測試自訂的設定檔不必補）；`monsters.json` 可選 `attack_range`、`attack_interval`。`tests/integration/test_crowd_pressure.gd`（怪群量測與驗收，約 25 秒）、`tests/unit/test_crowd_collision.gd`、`docs/reports/phase-03a-crowd.md`。
- WP3.2：`core/items/run_inventory.gd`、`data/run_items.json`、`game/run/chest_field.gd`、`game/run/loot_view.gd`、`ui/hud/item_text.gd`、`ui/hud/item_bar_hud.gd`、`ui/hud/chest_marker.gd`、`autotest/chest_ui.gd`、`tests/unit/test_run_items.gd`、`tests/unit/test_chest_flow.gd`、`tests/integration/test_run_loot.gd`。`balance.json` 多了 `chests`、`run_items`、`silver`、`magnet`。
- WP3.4：`core/draft/draft_privileges.gd`、`game/arena/draft_actions.gd`、`autotest/privileges_ui.gd`、`tests/unit/test_draft_privileges.gd`。`balance.json` 多了 `privileges`。`Rng` 多了唯讀的 `state`（測試確認沒用到亂數）。
- WP3B.1：`balance.json` 的 `cooldown_points`、`CharacterStats.cooldown_points_cap`／`cooldown_points_half`；`SingleTargetBehavior.forced_pierce`（測試與情境用）；技能資料可選 `params.pierce_width`、`pierce_reach_factor`；翻譯鍵 `UI_TOOLTIP_PIERCE`。
- WP3B.2：`data/passives.json`（`GameData.passives`）、`game/skills/arc_shape.gd`（`ArcShape.targets`，取代已刪除的 `ArcBehavior`）、`classes.json` 的 `pre_talent_passives`、`BasicAttack` 的 `set_passive`／`apply_passives`／`shot_angle`／`shot_delay`／`pierce_chance`、`HitLog.splash`／`mark_splash`、`ProjectileManager.homing_delays`／`homing_gains`、`DebugPanel.set_passive_level`／`passive_boxes`、`tests/unit/test_magic_missile.gd`、`tests/unit/test_basic_passives.gd`；翻譯鍵 `PASSIVE_*_NAME／_DESC`、`UI_TOOLTIP_CLEAVE`、`UI_DEBUG_PASSIVES`。`mg_basic.json` 的追蹤欄位：`homing`、`straight_fraction`、`turn_rate_deg`、`homing_gain`、`max_spread_deg`。`stress_600` 多了 `--homing=on`。
- WP3B.3：`core/items/run_blessings.gd`（`Battle.blessings`）、`ui/hud/blessing_bar_hud.gd`（`BattleHud.blessing_bar`）、`autotest/blessings_ui.gd`、`tests/unit/test_god_blessings.gd`；`gods.json` 多了 6 筆 `kind: "blessing"`（欄位 `attribute`、`classes`、`affixes`）、`balance.json` 的 `gods.blessing_weight`；`StatIds.PHYSICAL_DAMAGE_BONUS`／`MAGICAL_DAMAGE_BONUS`；翻譯鍵 `UI_GOD_DOMAIN`、`UI_BLESSING_BAR`、`ITEM_STAT_PHYSICAL_DAMAGE_BONUS`／`MAGICAL_DAMAGE_BONUS`／`HP_PCT`、六位的 `GOD_GOD_*_NAME`。
- WP3.3：`data/gods.json`、`game/skills/gods/`（`god_modifier.gd` + 9 個效果子類別）、`autotest/gods_showcase.gd`、`tests/unit/test_gods.gd`。`balance.json` 多了 `gods`（`card_weight`、`max_refine`）。
- 2026-11-14 複查：`game/skills/gods/god_shield.gd`（馬格尼）、`god_ring_wall.gd`（穆斯貝爾之子）、`tests/unit/test_gods_defense.gd`；`WallManager.add_segment`、`GodModifier.on_player_damaged`、`RunState.shield`／`absorb`；翻譯鍵 `UI_HUD_HP_SHIELD`。`gods_showcase` 的截圖重新編號為 03～17（08 馬格尼、11 穆斯貝爾之子）。`docs/proposals/`（資產管線討論稿與提示詞）、`art_source/`（有 `.gdignore`，Godot 不匯入；放展示圖、參考圖等來源素材）。
- WP3A.4：`core/map_rules.gd`（`MapRules`）、`FlowField.lengths`／`distance_at`／`target_point`／`flow_wall_cost`、`EnemySpawner.is_reachable`／回收（`recycled_total`、`pick_failures`）、`EnemyManager.relocate` 與回收紀錄陣列；`balance.json` 的 `spawner` 多了 `max_path_ratio` 與 5 個 `recycle_*`（沒寫時不檢查、不回收）。`tests/unit/test_enemy_recycle.gd`、`tests/unit/test_map_rules.gd`、`tests/integration/test_crowd_stuck.gd`（約 1 分鐘）。新增正式地圖時不要標 `rules_exempt`。
- WP2.6：`game/run/damage_report.gd`、`game/skills/skill_tooltip.gd`、`ui/hud/skill_bar_hud.gd`、`ui/hud/damage_stats_panel.gd`、`autotest/hud_stats.gd`。`BattleHud.bind(battle)` 建立技能列與統計面板。
- `autotest/stress_600.gd`：效能關卡情境（`--enemies`、`--projectiles`、`--seconds`、`--warmup`、`--vsync=on`），結果寫 `.artifacts/stress_600/perf.json`。每個階段結束重跑並與 `docs/reports/phase-01-perf.md` 比較。
- `tests/integration/test_battle_level_up.gd`：第一個整合測試（約 60 秒，兩職業 × 兩種子打到 Lv.10，另測死亡後停止）。

## 已實測的指令

已寫回 `CLAUDE.md` 的「常用指令」，以那裡為準。

## 給後續工作包的實測筆記

- **一般神祇（WP3B.3）**：`GameData.gods` 現在有 21 筆（15 位轉化 + 6 位一般，`RunBlessings.is_blessing(data)` 區分）。`battle.god_table = GameData.gods` 的測試與情境，寶箱會多出一般神祇卡：只想看轉化神祇時自己過濾（`gods_showcase._transform_gods`、`test_gods._transform_gods`）；要逐一檢查「每位神祇」的迴圈也要先過濾（一般神祇沒有 `skill`、`effect`、說明文字）。新的加在傷害上的數值，照 `CharacterStats.damage_bonus(scaling)` 的做法加在既有方法的參數上（`CharacterStats` 的公開方法已滿）。寶箱的卡要換成指定的卡來截圖時：`battle.chest_cards = [...]` 之後 `panel.visible = false; panel.sync()`（`blessings_ui._open_chest_with`）。
- **新增 `class_name` 之後直接跑 `run_tests.ps1` 會全部編譯失敗**（WP3B.3 又踩到一次）：先跑一次 `--import`（或 `check.ps1`）。
- **`stress_600` 的 `perf.json` 用 PowerShell 5.1 的 `Get-Content` 轉存時中文鍵會變亂碼**：要彙整數字就直接讀原檔（UTF-8），或只擷取數字欄位；Bash 的 heredoc 也會把中文弄亂（WP3B.3 再踩到兩次），含中文的腳本一律用 Write 工具寫成檔案。
- **寶箱與碎銀的開關（WP3.2）**：`Battle.loot_enabled` 預設關；`Arena` 依 `Arena.run_loot`（static，預設 true）開啟。會打怪的情境都設 false（和 `level_up_draft` 同一行附近），包括 `stress_600`：寶箱會暫停戰鬥，碎銀會讓拾取物多一倍。新的情境要自己決定。headless 測試要 `battle.set_item_table(GameData.run_items)`，否則道具表是空的（開箱會因為沒有卡而不扣錢）。
- **普攻的被動（WP3B.2）**：headless 測試建立的 `Battle` 沒有被動（只有 `Arena` 會套用 `pre_talent_passives`）；要測就 `battle.attack.set_passive(GameData.passives["passive_cleave"], 等級)`。情境用除錯面板：`debug_panel.passive_boxes[id].value = 等級`（只列出目前職業普攻的被動）。新增「波及」類的命中（不該觸發神祇的）時，`strike` 之後呼叫 `hits.mark_splash()`。
- **追蹤彈（WP3B.2）**：`projectiles.set_last_homing(識別碼, 轉向速率, 直飛秒數, 係數)`。係數 0 = 固定速率（英靈彈）；係數 > 0 時速率隨距離加快，要大於 1 + 目標速度 ÷ 彈速才保證收得攏。直飛期間不檢查目標是否還活著，`homing_uids` 要等直飛結束的那一步才歸零（寫測試時踩到）。貫穿過追蹤的目標後 `homing_uids` 歸零。魔力彈的飛行路徑比直線長（4 發的外側約 1.15 倍），`projectiles.lifetime_slack` 是 1.15：再加寬張角或直飛比例時，射程邊緣的目標會打不到，要一起調。
- **暫存目錄 `$CLAUDE_JOB_DIR/tmp` 會留著以前對話的檔案**（同名的 log 會讀到舊內容）：log 檔名帶上工作包名稱。寫在那裡的 `.ps1` 沒有 BOM，內容只能用 ASCII（中文樣式用 `\uXXXX`）。
- **新的「加成」數值**：一律加在 `StatIds`，用 `CharacterStats.bonus(stat_id)` 讀（`CharacterStats` 的公開方法已到 gdlint 上限 20 個）。加了之後，`test_run_items` 的「每件道具都改變讀它的地方」會檢查有沒有人讀。
- **測試檔也受 gdlint 的「一個檔最多 20 個公開方法」限制**（`test_` 函式都算）：`test_gods.gd` 已經 19 個，新的神祇測試寫在 `test_gods_defense.gd`。
- **批次改檔用 Python 腳本檔**：把腳本用 Write 工具寫到暫存目錄再執行，不要用 Bash heredoc（中文加引號會讓 heredoc 解析失敗，指令根本沒跑）。替換前先 `assert 原文出現次數 == 1`；腳本中途失敗時前面的替換已經寫入，重跑前要先看哪些已套用。
- **等背景批次結束時**，用自己寫進 log 的獨特字樣判斷（例如 `^FINISHED`），不要用 `DONE`：Godot 匯入時會印 `[ DONE ] loading_editor_layout`。
- **`stress_600` 的單次數字會被同時執行的其他指令與機器溫度影響**：複查時一次量到最低 37.5 FPS（單一長幀），重跑兩次是 57.1／52.2。要比較前後，照 WP3A.5 的做法在另一個 worktree 放改動前的 commit，兩邊交替各跑兩次。
- **護盾（複查）**：`RunState.shield`／`absorb()`；`Battle._take_contact_hits` 在護甲與減傷之後先扣護盾。之後若有別的來源給護盾（天賦、寵物），要決定和馬格尼「霸體結束時歸零」的規則怎麼並存（目前 `GodShield.step` 會在霸體不生效時把護盾清成 0）。
- **神祇（WP3.3）**：`Battle.god_table` 空 = 不出神祇（headless 測試預設空；要測神祇時指定 `GameData.gods`）。會開寶箱、又不測神祇的情境要自己清空（`chest_ui` 是這樣做）。神祇**不可以持有 `Battle`**（循環參照會 leak，情境結束時才看得到 `ObjectDB instances were leaked`）。手動呼叫神祇掛點的測試，先 `enemies.grid.rebuild(...)` 再查範圍（空間格只在 `EnemyManager.step` 裡重建）。延遲效果的計時比較要用 `GodModifier.TIME_EPSILON`。
- **`Battle` 的公開方法已到 gdlint 上限 20 個**：新增功能時另開類別（WP3.4 的 `DraftActions` 是靜態函式、參數傳 `Battle`；不可以讓別的物件持有 `Battle`，會循環參照 leak）。
- **抽選特權（WP3.4）**：會開寶箱或升級、又要固定卡片內容的情境，特權按鈕不影響（初始等級的按鈕會顯示，但不按就不用到亂數）。要改等級用 `debug_panel.set_privilege_level`（本局次數同時重設）。測試裡 `Battle.privileges.set_level` 同樣效果。卡片面板的特權按鈕在卡片按鈕外面（`LevelUpPanel.privilege_buttons`、`reroll_all_button`），情境可以直接點。
- **WP3.5 的接點**：菁英與災主出現後，奧丁的追擊靠既有的階級優先索敵；寶箱與升級的流程不必改。

- **技能資料的 `is_basic_skill` 每個檔都有（多半是 false）**：判斷普攻要用 `bool(data.get("is_basic_skill", false))`，不要用 `has()`（WP3A.5 寫測試時踩到，所有技能都被當成普攻跳過）。
- **回收（WP3A.4）**：
  - 情境裡怪物以索引追蹤時，回收會把怪搬走；需要自動生成又不想回收的情境，把 `balance.json` 覆寫掉 `recycle_offscreen_time`（或直接關 `spawner.enabled`，關了也不回收）。
  - 流場的路徑距離（`distance_at`）是八方向格子路徑，開闊地上比直線多最多約 8%；牆邊成本不算進去。
  - 流場改為「玩家離目標格中心超過一格才重算」：測試若要強迫重算，用 `rebuild_now`。
  - 單一種子的長牆通過時間對參數非常敏感（牆邊成本 4～15 之間 31.5～36.6 秒、不單調），調參數一律用多個種子比較。
- **軟碰撞（WP3A.3）**：
  - 核心之間仍是硬碰撞，但被凍結、暈眩的怪會被路過的怪擠動一點（`status_showcase` 量到 0.08）。要驗證「自己不動」看 `velocities[索引] == Vector2.ZERO`，不要要求位移完全為零。
  - 核心距離的守住程度對參數與**處理順序**很敏感：`core_ratio` 0.65 時，只是把雜湊格從 1.75 改成 1.6，50 隻的核心倍數就從 0.96 掉到 0.86。調參數後重跑 `test_crowd_pressure`，看「最近中心距離 ÷ 核心距離」的餘裕。
  - 被壓縮的怪群每隻的鄰居變多，`stress_600` 的成對處理從約 1.0 變成 1.26 ms，怪物邏輯 2.41 ms（門檻 2.5）。之後再加怪物邏輯時餘裕很小，`EnemyManager` 的下一個最佳化點就是成對迴圈（或依架構文件的退路改用 C#／GDExtension）。
  - 怪剛進入攻擊距離時立刻打第一下（生成時 `attack_timers` = 0），所以「站著不動被包圍」的死亡時間主要由第一輪決定。調怪物傷害時要看魔法師（HP 64、護甲 0）第一輪的總和。
  - 參數掃描用的方法：暫時新增 `tests/integration/test_zz_probe.gd`，以 `config.merge(覆寫值)` 建 `EnemyManager`、固定種子跑 30 秒、印出指標，跑完刪掉。
- **視線（WP3A.2）**：`ArenaMap.segment_clear(a, b, 0)` **不能**當視線用——半徑 0 時「穿過方塊」的距離 0 不小於 −`CONTACT_EPSILON`，偵測不到方塊（圓柱正常）。視線一律用 `ArenaMap.line_of_sight`。WP3A.3 的「攻擊前多做一次視線檢查」也用它。新增範圍類行為時，命中清單要經過 `Targeting.visible_only`；新增索敵一律走 `Targeting`（自動帶視線）。
- **驗證測試真的抓得到問題**（WP3A.2 的做法）：暫時在被測函式開頭加 `if OS.has_environment("XXX_PROBE_OFF"): return …` 關掉新規則，以 `$env:XXX_PROBE_OFF='1'` 跑測試，確認新測試全部失敗，再移除探針。
- **效能量測會隨機器狀態浮動**：2026-11-13 WP3A.2 時，**改動前的 HEAD** 跑 `stress_600 --skills=on` 只有平均 144.5、最低 62.8 FPS（階段 2 報告是 163.7／69.0）。比較前後時，同一個時段用 `git stash` 跑一次 HEAD 當對照，不要只拿舊報告的數字比；同時看 `battle_avg_ms` 各段（與機器狀態較無關）。

- **KiteBot 的近戰門檻（WP3A.1）**：揮砍改單體後，照原本的門檻 1.2（headless、只用普攻、8 個種子打到 Lv.8）有 1 局在 Lv.4 死亡；門檻 0.8 與 0.55 不會死但 300 秒內只到 Lv.6～7。改為「門檻隨 HP 比例在 0.55～1.2 之間」後 12 個種子 0 死亡、166～222 秒到 Lv.8。`KiteBot.cautious_when_hurt` 可關掉。
- **升級三選一的開關（WP3.1）**：`Battle.draft_enabled` 預設關；`Arena` 依 `Arena.level_up_draft`（static，重新載入場景後仍保留，預設 true）開啟。會擊殺怪物的情境要在 `change_scene_to_file` 之前自己設定（目前除了 `levelup_ui` 都設 false），否則第一次升級就會停在選卡畫面、戰鬥不再推進。headless 測試要自己 `battle.draft_enabled = true` 並給 `battle.affix_table = GameData.affixes`。
- **寫測試**：`untyped_declaration` 是錯誤等級，測試檔也要全面靜態型別。測試檔有語法或型別錯誤時，GUT 9.7.1 只印警告並略過該檔、離開碼仍是 0；`run_tests.ps1` 已把這種情況判為失敗（也把 pending／risky、沒有任何測試被執行判為失敗）。
- **寫 PowerShell 腳本**：`tools/*.ps1` 必須是 UTF-8 含 BOM（本機是 Windows PowerShell 5.1，沒有 BOM 會把中文當 Big5 讀）。用 Write 工具新建的檔案沒有 BOM，要另外補；Edit 工具會保留既有的 BOM。新增腳本後用 `head -c3 <檔案> | xxd -p` 確認輸出 `efbbbf`。
- **gdtoolkit 相容性**：以探針檔實測 gdlint／gdformat 4.5.0 能解析型別化字典、`for x: T in`、`match … when`、lambda、`...rest` 可變參數、`@abstract`、`%Unique` 節點、`&"StringName"`，沒有需要關閉的規則。gdformat 在 Windows 會把檔案寫成 CRLF，git 依 `.gitattributes` 在提交時轉回 LF，不影響內容。
- **新增 `.csv`**：Godot 會把任何 `.csv` 當翻譯表匯入。非翻譯用途的 `.csv` 要附一個內容為 `[remap]` + `importer="keep"` 的 `.import` 檔（照抄 `assets/LICENSES.csv.import`）。
- **判定乾淨啟動**：輸出中只要有 `ERROR:`、`WARNING:`、`SCRIPT ERROR:` 開頭的行就判失敗（樣式在 `tools/_godot.ps1`）；`check.ps1` 的匯入與啟動兩步、`run_scenario.ps1` 都套用。
- **螢幕與截圖尺寸**：本機螢幕是 1600×900，放不下 1920×1080 的視窗（會被系統縮成 1604×881）。autotest 模式改用無邊框視窗 + `viewport` 縮放模式，截圖固定 1920×1080（做法見 `04-architecture.md` 第 11 節）。正常遊玩不受影響。
- **寫情境**：繼承 `AutoTestScenario`、實作 `run()`，會等待的方法都要 `await`。座標用畫布座標（1920×1080），`click` 會自動換算成視窗座標。輸入事件下一幀才生效，API 已內含等待。`wait_seconds` 算的是遊戲時間，不要拿實際時鐘比對。
- **情境中途發生腳本錯誤**（實測）：`run()` 會在出錯處直接結束，不會等到逾時。`AutoTest` 以 `Logger` 攔截執行期間的所有引擎錯誤與警告並記為失敗（離開碼 1、寫進 `result.json` 的 `failures`），所以不會被當成通過。
- **情境參數**：一律放在 `--` 之後（`run_scenario.ps1` 會處理）；以 `--script` 執行的腳本不會載入主場景，但 autoload 與翻譯都正常。
- **新增全域類別（`class_name`）後**：要先跑一次匯入（`check.ps1` 會做）才會進類別快取，否則其他腳本找不到該類別。
- **gdlint 的 `max-returns`**：單一函式最多 6 個 `return`，連續的前置檢查要拆成小函式。
- **顯示卡**：視窗模式啟動時 Godot 會印 `Using Device #0: … NVIDIA GeForce RTX 4060 Laptop GPU`；`AutoTest` 另外印出類型並寫進 `result.json`（目前為 `discrete`）。目前不需要切換顯卡，所以沒有查切換做法；若日後 `run_scenario.ps1` 提示「不是獨立顯卡」再處理。
- **模擬輸入**的 `device` 規則見 `04-architecture.md` 第 12 節；`AutoTestScenario` 是複製輸入對應表中登記的事件，已符合。
- **Blender 背景批次**（實測 5.2.2）：`D:\blender\blender.exe --background --factory-startup --python <檔案> -- <參數>`，腳本以 `sys.argv[sys.argv.index('--')+1:]` 取參數，離開碼 0。`--factory-startup` 可避免使用者偏好與外掛影響批次結果。
- **Claude 不能改自己的權限設定**：auto mode 會擋下寫入 `.claude/settings.json`（Self-Modification）。要改允許清單時，把內容寫到 scratchpad，請使用者自己複製。
- **直接進入灰盒地圖**：`D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn`（實測：位置參數的場景會取代主場景）。主場景仍是標題畫面，`smoke` 依賴它；正式的進場流程在階段 3／4。
- **查 Godot API**：`Godot --headless --doctool <暫存目錄>` 會輸出所有類別的 XML（只有簽名，沒有說明文字），可用來確認方法與參數名稱。
- **透視鏡頭的夾限**：畫面照到的地面是上寬下窄的梯形。若用梯形的外接矩形夾限，玩家走到地圖下緣角落時會跑出畫面（實測踩到）。`FollowCamera.view_extents()` 回傳的是內接矩形，再外擴 `edge_margin`。
- **`Rect2.has_point` 不含右緣與下緣**：需要四邊對稱時用 `ArenaMap._within` 的寫法。
- **測試中預期的 `push_error`**：用 GUT 的 `assert_push_error("關鍵字")` 承接，否則 GUT 會把它算成意外錯誤。輸出中仍會印出 `ERROR:` 與 `[ExpectedError]`，`run_tests.ps1` 不受影響。
- **可行走格與尋路器的建置成本**：200×200 格、60 個障礙物約 26～36 ms（`move_basic` 的 log），只在進場時做一次。WP1.2 的流場是另一份資料，不要重用這個 AStarGrid2D。
- **Godot 不匯入點開頭的目錄**：`.godot/` 的檔案快取中沒有 `.claude/` 與 `_reference/` 的項目（已搜尋確認）。
- **WP1.3 接怪群**：`enemies.query_circle(圓心, 半徑)` 取得身體碰到圓的活怪索引；`enemies.damage(索引, 傷害)` 回傳是否打死；死掉的怪下一次 `step` 才移除，**移除後索引會變**，不要跨幀保存索引。`enemies.step_hits` 是這一步怪物對玩家的每一下原始傷害。新生成的怪第二次 `step` 才開始移動。
- **截圖存檔會造成一幀約 100 ms 的長幀**：情境中與時間有關的效果（例如 0.15 秒的閃白）要在截圖後先等幾幀再觸發，耗時統計也要略過那幾幀（`horde_200` 的 `SETTLE_FRAMES`）。
- **情境的模擬不是逐幀可重現的**：實際視窗下每幀時間不同，同種子每次跑的數字會略有出入（生成位置相同）。需要完全可重現的驗證放在 headless 測試（固定 delta）。
- **`tools/*.ps1` 的輸出走 Write-Host**：要過濾時用 `*>&1 | Select-String …`。從 Bash 以 `powershell -File` 執行會被執行原則擋下，要用 PowerShell 工具。
- **MultiMesh 的 `buffer` 在 headless 下讀回來是空的**；格式要在視窗模式下驗證。
- **Bash 工具的 heredoc**：內容很長、含大量中文與引號時，Bash 偶爾回報 `unexpected EOF while looking for matching '`（指令根本沒執行）。新檔案一律用 Write 工具寫，不要用 heredoc。
- **GUT 的 `assert_almost_eq` 比較 Vector2 時，容許誤差也要給 Vector2**。
- **`--script` 執行的探針腳本**放在專案外時，編譯期找不到 autoload 名稱（`Identifier not found: GameData`）。要確認啟動參數之類的行為，改用直接開場景 + `--quit-after <幀數>` 看 log（`Arena` 會印 `[Arena] 職業：<ID>`）。
- **情境裡加速時間（`Engine.time_scale`）**：倍率越高每幀的 delta 越大，bot 越容易判斷失誤（4 倍時魔法師 bot 會死，2 倍穩定）；截圖前要先恢復 1 倍（`combat_basic._shot`），否則截圖造成的長幀 × 倍率會讓怪一步走很遠。
- **gdformat 會把「呼叫參數裡的單行 lambda」改成多行，而 Godot 4.7.2 解析不了**（`Unindent doesn't match the previous indentation level`）。按鈕的回呼一律寫成具名方法，不要在呼叫參數裡寫 lambda。
- **檢查單一腳本的語法**：`Godot --headless --path . --check-only --script <res 路徑>`；但它不載入 autoload，用到 `GameData` 的腳本會多報一個「Identifier not found: GameData」，那一行可以忽略。
- **用 Python 以「到下一個 `

func `」切函式時要小心**：函式前面有 `##` 註解時，下一個 `

func ` 會落在更後面的函式，整段（含中間的函式）會被一起換掉。WP2.4 因此誤刪了 `test_skills` 而測試照樣全過，是事後發現補回的。改檔後要確認測試數量沒有減少；批次改多個檔時，每個檔的替換都要確認有成功（WP2.4 也發生過前一個檔失敗、後面的改動沒套用）。
- **Packed 陣列傳進函式會被複製**（GDScript 的 Packed 型別是值語意）：在輔助函式裡改 `timers[index]` 不會改到成員陣列。要改就直接寫在迴圈裡，或讓函式回傳新值。
- **GUT 斷言訊息用了 `%` 格式化時，文字裡的百分比要寫成 `%%`**（例如 `"約 75%% 迴避（%d）"`），否則格式化失敗、被 GUT 算成意外錯誤；沒有用 `%` 格式化的訊息則直接寫 `%`。
- **改動戰鬥數值尺度時**，先讓「同一場戰鬥」在數值上完全不變（傷害與怪物 HP 同比例），確認整合測試的時間與擊殺數一模一樣，再一次加一種新行為（WP2.2 的做法）。
- **bot 的表現對種子很敏感**：同一組參數，有的種子會死。`KiteBot` 的門檻是用 4 個種子掃描後選的（`test_battle_level_up` 跑兩個種子）；改動戰鬥數值後若整合測試翻盤，先掃描種子確認是數值問題還是 bot 的問題。
- **容量**：投射物 256（滿了放棄新的發射）、魂晶 800（滿了合併）、傷害數字 96 個 `Label3D`（滿了覆蓋最舊的）。WP1.4 實測傷害數字只花 0.18 ms，不是熱點。
- **效能量測**：垂直同步預設開啟，本機螢幕約 144 Hz，平均 FPS 會被卡在 140 左右；要看實際成本時關掉（`stress_600` 預設關）。編輯器的 Profiler 無法從命令列取得，改用程式內計時（`Time.get_ticks_usec`）與 `RenderingServer.viewport_get_measured_render_time_cpu/gpu`（要先 `viewport_set_measure_render_time(rid, true)`）。
- **情境的模擬輸入會等一幀**（`press_action` 等）；量測每幀時間的迴圈裡要改用 `Input.action_press`／`action_release`，否則兩幀會被算成一幀。
- **投射物的下一個最佳化點**：`EnemyManager.query_segment` 每次都配置新的 `PackedInt32Array`；技能讓查詢次數成倍增加時，改成重複使用緩衝區。

## 待使用者審稿

第 1～10 項已於 2026-11-13 回覆，紀錄移到「使用者回饋紀錄」。編號沿用原本的，方便對照。

第 11～22 項已於 2026-11-14 回覆（紀錄在「使用者回饋紀錄」；原本的條文可以從 git 歷史 `1c937b7` 的 STATUS 查）。

23. 階段 3B 的【提案】（`docs/plans/phase-03b-review-fixes.md`；使用者指定的是方向，下列細節是我補的，沒有回覆就照做）：
   - **六個確認事項**（規劃書「需要使用者確認的事項」）：第 1、2 項已回覆（魔力彈基礎 1 發、可抽數量卡最多 3 張；見「使用者回饋紀錄」）。其餘照預設：25% 上限只管升級卡的點數、急速另計；可抽貫穿的單體技是火矢與冰矢；「特殊一般怪」就是菁英；一般神祇不佔道具欄、可和轉化神祇並存。
   - 冷卻縮減公式：縮減比例 = 25% × 點數 ÷ (點數 + 20)。6 點 −5.8%（和現在的第一張卡幾乎一樣）、30 點 −15%、120 點 −21.4%。
   - 魔力彈（WP3B.2 已實作）：每發間隔 24°、總張角最多 90°；目標先死時那一發直線飛走、不重新找目標；改成 1 發後倍率 1.0 → 1.6。**轉向不是原本提案的每秒 240°**（那樣看不出扇形、近距離會繞圈），改為「先直飛距離的 40%，再以 max(每秒 60°, 1.5 × 速度 ÷ 離目標的距離) 轉向」，請看 `mg_skills/13`、`14` 的截圖或實際試玩決定散開的幅度（改 `mg_basic.json` 的 `spread_deg`、`straight_fraction` 就能調）。**請留意**：只靠 1 發魔力彈、不拿任何卡時，魔法師撐不過 Lv.8（8 個種子都在 Lv.6～8 被淹沒；改動前兩個種子都活到 Lv.8）。正常遊玩有三選一（測試中選第一張卡 139 秒到 Lv.10、沒死）。如果試玩覺得開局太弱，可以調高倍率 1.6 或提高前期數量卡的出現率，由你決定。
   - 火矢、冰矢的貫穿（WP3B.1 已實作）：往後找的直線寬 0.5、長度到射程 × 1.5；數量卡的每一發各自判定。
   - 被動（WP3B.2 已實作機制）：橫掃（劍士狂怒分支）扇形 150°、半徑 = 揮砍射程，扇形內其他怪受 50%／75%／100% 傷害，貼身的怪不論方向都算，波及不觸發維達；貫穿魔彈（魔法師奧術分支）貫穿 +20%／35%／50%。各 3 級。天賦樹做出來之前預設關閉，除錯面板可開。主動技能「橫掃」`sw_cleave` 已移除。
   - 一般神祇（WP3B.3 已實作）的名稱與數值：摩迪 STR／物理傷害 +10～20%（劍士）、赫爾莫德 AGI／急速 +4～10、伊登 VIT／最大 HP +6～15%、密米爾 INT／魔法傷害 +10～20%（魔法師）、布拉基 DEX／詠唱速度 +6～15、諾倫 LUK／爆擊率 +1～5%；每位權重 1、品質會擲。實作時我補的細節：同一組三張卡裡同一位只出一張；「物理傷害」= 以 ATK 計算的（ATK + MATK 相加的也算物理）、「魔法傷害」= 以 MATK 計算的，和傷害靈藥相加；放逐與專注的對象是整位神祇；卡片類型和轉化神祇一樣寫「神祇」，用副標「司掌 STR」與外框顏色區分；HUD 圖示列暫放在左上角道具列下面。劍士開局的卡池是 26 件道具 + 維達（權重 2）+ 5 位一般神祇，所以每張寶箱卡約 15% 是一般神祇；覺得太常或太少見可以調 `balance.json` 的 `gods.blessing_weight`。
   - 菁英暫用數值：體型 × 1.3、HP × 8、傷害 × 1.5；0:35 第一隻、之後每 40 ± 8 秒；場上最多 6 個寶箱，滿了改掉 15 碎銀。
   - 資產：Tripo 2000 積分的分配表（`05-art-direction.md` 第 4 節，估約 1810）；UI 寫實材質的做法（第 2.1 節：鍛鐵板、羊皮紙內頁、凹槽格、品質用鑲嵌寶石表示、封蠟章）。

24. 3D 資產管線的【提案】（`docs/design/08-asset-pipeline.md`、`asset-prompts-pilot.md` A 節；2026-11-15，同日依你的補充修訂）：
   - **已回覆**：裝備的「披肩」欄改為「下衣」欄（SX-09）；基底身體只穿內衣褲。下面是我依這兩點補的細節，沒有回覆就照做：
     - 「護甲」欄的名稱不改，它的外觀就是上衣部件；要改名成「上衣」請告訴我。
     - 內衣褲的款式：男性只有三角褲（上身赤裸），女性是裹胸加三角褲；深灰色、不染色、不能脫。
     - 服裝部件改成「只留衣服的殼、穿在基底身體外面」，被衣服蓋住的身體區域隱藏；「袖子一律到手腕」的限制取消。這個做法還沒實際跑過，WP7.0 樣品先驗證（`08-asset-pipeline.md` 第 8 節新增兩項假設）。
     - 基底身上原本的亞麻衣褲（預設的上下衣）沒有了：第一批服裝只有板甲、法袍兩套，沒穿裝備時露出內衣褲。要一套素色平民服裝的話另外生（男女各一張圖，60 積分）。
   - 鞋子的外觀先併在下衣裡（下衣 = 腰到腳底），沒穿下衣時赤腳；頭盔的外觀 v1.0 先不做部件。要鞋子也能單獨換外觀的話請告訴我（同一張服裝圖可以多切一段，不多花積分）。
   - 每個性別一張臉（頭不提供選擇）；髮型限制「不遮眼睛、不超過脖子根部」。
   - 八個髮型的款式、兩套起始服裝（板甲、符文法袍）的設計；法袍下襬做成前後兩片到膝蓋、裡面穿長褲（整圈長裙跑步時會被撕開）。
   - 服裝的可染色布料統一畫成藍色 `#3f6fa8`、頭髮畫成淺灰 `#b8b8b8`，之後由 shader 染色。
   - 積分預算重估後剛好 2000、沒有餘裕；降級順序是髮型改 Blender 自建 → 服裝套數減少 → 頭目動作改 Blender。
   - 動物類的怪物與寵物先找免費的現成模型（多半是低面數卡通風，換貼圖後合不合由你看樣品決定）。

25. 3D 部件與避免穿模的【提案】（`08-asset-pipeline.md` 4.1、4.4；2026-11-15，依你的 `respones.md`）：
   - **已照你的決定**：髮型與服裝的參考圖只畫部件本身；先做女性。下面是我補的，沒有回覆就照做：
   - 每個部件的範圍：頭髮不低於脖子根部、兩側不超過耳朵外一個手掌寬；上衣不高過脖子中段、**第一批不要兜帽、披風、短披肩**；**鞋子一律平底**（基底身體是平腳）。你生的兩套服裝都有兜帽與短披肩、高跟靴——如果你想保留這些設計，請告訴我：兜帽與披肩要另外做成一類部件（穿上時隱藏髮型的下緣），高跟則要所有鞋子統一跟高或接受腳掌會被藏起來。
   - 頭髮和頭飾：每個髮型沿「帽線」分成頂部與下緣兩段；頭飾標 `keep`（頭髮完整）、`cap`（隱藏頂部）、`full`（全部隱藏）。v1.0 頭飾還不做外觀，先定規則。
   - 層次由內到外：身體 → 下衣 → 上衣 → 腰帶與硬件 → 頭髮 → 頭飾；被蓋住的身體區域隱藏；上下衣的交界固定在腰帶。
   - 每新增一個髮型或服裝，用腳本把它和既有的全部部件、全部動作組合檢查一次穿模，通過才算完成。
   - **已回覆（2026-11-15 晚）**：兜帽、短披肩、高跟的設計保留，第一批先由我裁掉；服裝圖用你的版本、不重生，美術方向文件不改。我補的做法（沒有回覆就照做）：Tripo 生成整套之後在 Blender 把兜帽與短披肩切下來另存（之後做成獨立的一類部件再裝回去）、鞋跟切平；細節在 `08-asset-pipeline.md` 4.4 第一點。**我對「你先裁掉」的理解是「在 Blender 從模型上切掉」，不是修圖**（短披肩蓋住肩膀與胸口，從圖上裁會留下空洞）；如果你的意思是裁圖，請告訴我。

## 未決事項

- **3D 參考圖（2026-11-15 晚）**：你建好的十張我都看過了，逐張的結果在 `docs/proposals/asset-prompts-pilot.md` 的 A0。需要你做或決定的：
  1. **浮水印**（你已回覆：你會處理）：`head_f`、`hair_f_03`、`mob_draugr` 三張。換好沒有浮水印的版本、確認條款之後告訴我，我登記到 `assets/LICENSES.csv`。
  2. **服裝不必重生**（你已回覆：用你的版本，兜帽與高跟我先裁掉）。`hair_f_03` 的馬尾垂到脖子根部以下，要不要縮短由你決定；不縮短的話，它和衣領、短披肩重疊的地方要等 WP7.0 看模型再處理。`set_robe_f_sheet_v3` 整套是紅色（靴子也是），染色遮罩會把靴子一起染，這一點還在。
  3. `body_f` 可以當基底；有更高解析度的版本更好（現在是 1168 × 784）。
  4. `set_robe_f_sheet_v1`（落地斗篷）不能切成上下衣，請不要用；`set_plate_f` 的內容不是板甲，要用的話改個檔名。
  5. 資料夾 `art_source/ref3d/prob/` 應該是 `prop/`（我沒有動你的檔案）。`art_source/ref3d/`、`icons_raw/`、`audio/` 已加進 `.gitignore`（你已回覆）。圖示表與配樂我還沒有檢視。
  6. 「只畫部件」的圖送 Tripo 的結果要到 WP7.0（階段 7）才驗證；想提早知道的話，可以先買積分讓我只做這一步（約 120 積分：身體、頭、一個髮型、一套服裝）。
- **WP3B.3 的使用者試玩**（約 5 分鐘）：開幾個寶箱，看一般神祇卡的出現頻率、和道具卡比起來想不想拿、卡片看不看得懂（「司掌 STR」「合計」）；左上角的神祇圖示與滑鼠停留的說明是否清楚。
- **WP3B.2 的使用者試玩**（約 10 分鐘）：(1) 魔法師開局：1 發魔力彈的手感、打單體與清雜兵的速度；拿到數量卡後 2～4 發散開再收攏的樣子好不好看。(2) 按 F1，在「普攻被動等級」把橫掃（劍士）或貫穿魔彈（魔法師）調到 1～3，各打一分鐘：強度差別是否明顯、會不會太強；橫掃的扇形看不看得清楚。「重新開始」會重新載入場景，被動等級回到 0，要再設一次。
- **根目錄的 `AI_3D_Modeling_Pipeline_Plan.md`**：是你放的通用版原稿，沒有進版控，我沒有改動它。內容已精簡進 `docs/design/08-asset-pipeline.md`，原稿要不要留由你決定。

- **WP3.4 的使用者試玩**：升級或開寶箱時用滑鼠點卡片下方的「重抽」「專注」「放逐」與「重抽全部」，確認按鈕不會誤選到卡、`×3` 看得到、變換神祇卡的紅字看得懂。要測專注與變換神祇需先按 F1 在除錯面板把等級調高（初始是 0）；「重新開始」會重新載入場景，等級回到初始值，要再設一次。

- **WP3.3 的使用者試玩**：開寶箱看到神祇卡時的說明是否看得懂；每位神祇的效果在實戰中看不看得出來（特別是維達的震擊、海姆達爾的反傷、尤彌爾之息的脈動）；神祇卡的出現頻率（權重 2）是否合適。
- **WP3.3 的神祇 15 位全部已實作**（2026-11-14 複查補上馬格尼與穆斯貝爾之子）。試玩時請一併看：馬格尼的護盾（HP 文字後面的「（護盾 n）」）在實戰中有沒有感覺——霸體本身加了護甲與減傷，測試怪每一下只扣 1～2 HP，護盾量很小；穆斯貝爾之子的火圈留在原地、不跟著玩家，會不會太強或太弱。
- **WP3.6 要搬的 HUD 位置**（複查時對照規格發現）：道具列目前在左上角，SV-04 要求在技能列的正上方；碎銀在左上角，SV-02 要求在上方計時的下面並顯示下一個寶箱價格。已寫進 `phase-03-run-loop.md` 的 WP3.6。
- **WP3.3 未驗證**：神祇在大量怪物下的效能（燃燒地面、碎裂、連鎖都是額外的範圍查詢）；`stress_600` 沒有開神祇的模式，階段收尾時與 `--loot=on` 一起決定要不要加。

- **WP3.2 的使用者試玩**（正式遊玩預設開啟寶箱）：
  1. 第一個寶箱大約幾秒買得起；碎銀與寶箱的位置、黃色方向箭頭是否看得清楚。
  2. 寶箱介面（標題、花費、道具列、三張卡）是否好讀；「+1」升級卡的合計寫法是否好懂。
  3. 撿到磁鐵時的橫幅與飛回來的感覺。
- **WP3.2 未驗證**：(1) 正式遊玩（戰利品開啟）時碎銀讓拾取物多一倍的效能成本：`stress_600` 關閉戰利品，階段收尾前要加 `--loot=on` 量一次；(2) 寶箱方向箭頭在正常遊玩的 `canvas_items` 縮放模式下的位置（情境只驗證 `viewport` 模式，理論上同一套換算）。
- **寶箱的小地圖標記**延到 WP3.6（小地圖在 WP3.6 才做）；WP3.2 只做了畫面邊緣的方向箭頭。

- **階段 3A 的使用者試玩**（約 15 分鐘，開啟方式見「試玩方式」，劍士與魔法師各一次）：
  1. 只用普攻打前 1 分鐘：怪的數量、普攻的節奏是否接近參考作品的預設難度。
  2. 學到橫掃前後的差別是否明顯。
  3. 按 F1 用除錯面板一次生 200 隻怪，站著不動：是不是幾秒內就會死；再試著從包圍中走出來，會不會太容易。
  4. 走到長牆的一側，看牆另一側的怪：會不會繞過來、還會不會在牆邊排隊；怪會不會在畫面邊緣突然消失或冒出（回收）。
  5. 站在牆邊放技能：是否還會打到牆後的怪。
  6. 升級畫面：滑鼠停在技能圖示上能不能看到 tooltip，冷卻縮減的寫法是否好懂；被打時頭上的紅色數字是否清楚、會不會太吵。
- `_reference/` 目前**不納入** git（依規劃書預設，已寫入 `.gitignore`）。使用者若要納入，刪掉 `.gitignore` 的那一行即可；注意其中有 211MB 的影片。
- **MCP 狀態（WP0.4，使用者決定暫不啟用）**：
  - blender-mcp：Blender 端已裝官方 Blender Lab「MCP」擴充 v1.0.3（`%APPDATA%\Blender Foundation\Blender\5.2\extensions\user_default\mcp`，localhost:9876 的 TCP 伺服器；背景模式需 `--command blender_mcp` 且要 `--online-mode`）。但 Claude Code 端的客戶端沒有安裝，Claude Desktop 也沒有 Blender 連接器。官方說明頁 blender.org/lab/mcp-server 拒絕自動讀取（403），無法確認官方客戶端的安裝方式。社群版 `uvx blender-mcp`（ahujasid）是另一個專案，協定不一定相容，沒有採用。
  - godot-mcp：本機（使用者目錄、D:\、npm 全域、uv tool）都沒找到，也沒有註冊。
  - 影響：無。Godot 透過 `tools/*.ps1`、Blender 透過 `--background --python` 操作。若日後要啟用，請使用者提供官方說明或安裝位置。
- **正常遊玩模式的點地準確度未驗證**：情境在 `viewport` 縮放模式下驗證過「點擊位置 → 地面座標」的換算（誤差 < 0.1 單位）；正常遊玩是 `canvas_items` 縮放 + 1600×900 螢幕，理論上同一套換算，但沒有實測。鏡頭夾限也用同一套換算（`project_ray_*` + 可見範圍），同樣只在 `viewport` 模式驗證過。列入階段 1 試玩：(1) 點地面上的格線交點，看黃色目的地圈是否落在游標下；(2) 走進地圖四個角落，確認玩家仍完整在畫面內、看得到橘色邊界線。
- **階段 1 試玩請用 commit `c561a90`**（`git checkout c561a90` 後照下一行開啟；試完 `git checkout main`）：之後的工作包會陸續改變普攻的傷害尺度與節奏，最新版不一定等於當初請你評估的手感。
- **試玩方式（WP1.3 起）**：`D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn` 是劍士；最後加上 `-- --class=mage` 是魔法師。死亡後結算面板可選職業重新開始。
- **階段 2 的使用者試玩**（`phase-02-stats-and-skills.md` 的試玩清單）：開 arena 後按 F1 用除錯面板學技能、調素質、切武器與持盾；K 鍵看傷害統計；滑鼠停在下方技能列看 tooltip。尚未試玩。
- 允許清單要重新啟動 Claude Code 才確定生效；若跑 `.\tools\run_tests.ps1` 仍跳出權限確認，請使用者重新啟動。

## 已知問題

- **`horde_200` 的「從長牆右側出發的怪至少三分之一已繞到牆的左側」偶爾失敗**：WP2.2 時第一次跑是 1／7（失敗），緊接著重跑兩次都是 5／7（通過）。WP2.2 沒有改到怪物在沒有狀態時的移動，判斷是視窗模式每幀時間不同造成的模擬差異（情境本來就不是逐幀可重現）。若再出現，考慮把這項改成較寬的門檻，或改用 headless 測試驗證繞牆。 WP3A.3 改為軟碰撞後，這一項是 7／7（全部繞過來）。**WP3A.4 已移除這項檢查**，改由 `test_crowd_pressure` 的長牆通過驗證（headless）。
- **`combat_basic` 的魔法師段常在 Lv.5～6 死亡**（WP3.1 時連續 3 次失敗：Lv.5／48 秒、Lv.5／39 秒，以及**回到 WP2.6 的 commit `4094ec1` 重跑**也是 Lv.6／64 秒），所以不是 WP3.1 造成的；劍士段每次都通過。截圖看到魔法師被逼到方塊障礙物旁邊、被怪群包住。原因：這個情境是視窗模式 2 倍速、即時跑 KiteBot，每幀時間不同，結果不可重現（WP2.6 那次通過，209 秒到 Lv.10）。headless 整合測試（固定 delta）的魔法師兩個種子都穩定通過。WP3.7 會重寫 bot（朝怪少的方向走、撿魂晶），屆時一起處理；在那之前這一項失敗不代表退步。 WP3A.1 時又失敗一次（Lv.7／98 秒，被逼到長牆邊），重跑通過；使用者看過後判定魔法師本身沒問題，是 bot 走位的問題。WP3B.2 起這個情境的魔法師只打到 Lv.6（魔力彈改 1 發），那次重跑第一次就通過（71 秒）。
- **英靈彈在很近的目標旁可能繞圈（推算，未驗證）**：英靈彈是固定轉向速率（每秒 6 弧度、彈速 12，轉彎半徑 2）、散開 70°，照魔力彈遇到的同一個幾何問題推算，外側的幾發打不到中心距離約 2.3 以內的目標。WP3B.2 沒有改英靈彈（範圍外）；`ProjectileManager` 現在支援隨距離加快的係數，要修的話在 `mg_einherjar_bolts.json` 加欄位、`ProjectileBehavior` 傳進去即可。先確認有沒有這個現象再決定。

- **普攻格的冷卻秒數和等級文字重疊**（WP3A.5）：技能列的普攻格現在也顯示「Lv.n」，冷卻中的秒數（置中）和右下角的等級有一點重疊（`combat_basic/04b_player_hit`）。小問題，WP3.6 整理 HUD 時一起調。

## 使用者回饋紀錄

（每次試玩後的回饋摘要記在這裡，並註明處理狀態。）

### 2026-11-15 晚 參考圖四個問題的回覆（`respones.md`）

| 問題 | 回覆 | 處理 |
| --- | --- | --- |
| 浮水印：三張請用沒有浮水印的來源重新輸出，並確認條款 | 「我會處理」 | 等使用者換圖；之後登記 `assets/LICENSES.csv` |
| 兜帽與高跟要不要保留 | 「保留，但你先裁掉」 | 設計保留；第一批在 Blender 把兜帽與短披肩切下來另存、鞋跟切平（`08-asset-pipeline.md` 4.4）。「裁」是切模型還是裁圖，我的理解列在待審稿第 25 項 |
| 美術方向：服裝是華麗的奇幻冒險風，要改方向還是重生 | 「我 prompt 都有經過修改，用我的版本就好，也不用改方向」 | 服裝圖照用、不重生；`05-art-direction.md` 不改；`asset-prompts-pilot.md` A0 註明提示詞以使用者的版本為準 |
| `art_source/ref3d/`、`icons_raw/`、`audio/` 要不要加進 `.gitignore` | 「好 ignore，畢竟是參考」 | 已加 |

### 2026-11-15 3D 部件與穿模（`respones.md`）

| 內容 | 處理 |
| --- | --- |
| 「A3 髮型為何需要包含頭、A4 服裝需要含身體，不是應該各部件區分開來嗎？（模組化替換）只有頭髮跟裝備，你在 Blender 再組裝及精修……每個部件都分開生成，除非在同張圖你可以切割進 Tripo 生成……我會先以女角為主做測試」 | 參考圖改為只畫部件本身（`08-asset-pipeline.md` 4.1、`asset-prompts-pilot.md` A3／A4）；原本的理由（對位、空心物件生成 3D 未驗證）與退路寫在 4.1 與第 8 節；先做女性（WP7.0 樣品改為女性）。「全部放同一張圖再切」的結論不變（4.1 的表） |
| 「頭髮部分要注意當有頭飾裝備時，穿戴怕會穿模，要怎樣避免？其他裝備也是」 | 新增 4.4：部件的範圍、帽線與 `keep`／`cap`／`full`、隱藏被蓋住的身體、固定層次、組合檢查腳本。細節列在待審稿第 25 項 |
| 「參考圖我都創立好了」 | 十張都檢視了，結果在 `asset-prompts-pilot.md` A0，待你處理的事在「未決事項」第一項 |

### 2026-11-15 裝備欄與基底身體（對話中）

| 內容 | 處理 |
| --- | --- |
| 「披肩改成下衣，因為 3D 模型有分上下衣」 | SX-09、S1.10-02 的披肩改為下衣；護甲欄 = 上衣部件、下衣欄 = 下衣部件（D-17）。回答了待審稿第 24 項的第一個問題 |
| 「A1 基底身體男生跟女生只需要穿內衣三角褲，後續服裝可能會有露肚子或吊嘎這種」 | A1 提示詞改寫；`08-asset-pipeline.md` 4.2 改為衣服的殼 + 隱藏被蓋住的身體；袖長限制取消。細節列在待審稿第 24 項 |

### 2026-11-14 階段 3B 確認事項第 1、2 項的回覆（對話中）

| 項 | 回覆 | 處理 |
| --- | --- | --- |
| 確認 1 | 魔力彈基礎 1 發，魔法師普攻出數量卡 | S1.5-06 取消；WP3B.2 改為基礎 1 發、倍率【提案】1.6、卡池加數量（`phase-03b-review-fixes.md` WP3B.2 第 1 點） |
| 確認 2 | 數量 +1 可多張，最多 3 張 | 維持 S1.5-05（每張 +1、最多 3 張），魔力彈最多 4 發 |

確認事項第 3～6 項沒有回覆，照預設（25% 上限只管點數、火矢與冰矢可抽貫穿、特殊一般怪 = 菁英、一般神祇不佔道具欄）。

### 2026-11-14 待審稿第 11～22 項的回覆（原文在使用者的 `respones.md`）

| 項 | 回覆 | 處理 |
| --- | --- | --- |
| 11 | 數量 +1 可多張；魔力彈雖有追蹤，但所有魔力彈只鎖定單一目標，數量增加時全部朝同一隻發射、初始角度扇形分散；冷卻詞條改成「冷卻縮減點數」，最多減 25%，邊際遞減、前期有感、永不超過上限；部分單體技能可有貫穿 | D-14、WP3B.1（冷卻、貫穿）、WP3B.2（魔力彈）。其餘（權重、其他詞條數值、發現率、暫用卡池）視為 OK |
| 12、14 | 魔力彈的貫穿是被動技能讓普攻能貫穿；劍士扇形攻擊是被動技能讓普攻能打範圍怪；兩者都在某分支（普攻流）才學得到；範圍技擋不擋牆由我判斷 | D-09 修訂、SX-14 修訂、SX-16；WP3B.2 做機制並移除主動技能橫掃，天賦節點在階段 5。擋牆維持 WP3A.2 的規則（瞬發範圍技從中心判定、區域／環繞／火牆不擋），定案。第 12 項的其餘確認事項與第 14 項的暫用生成率、回歸基準視為 OK |
| 13、15、16、17、18、22 | OK | 定案：D-12、視線細節與效能的同時段比對方式、軟碰撞參數與測試怪數值（怪的第一下維持沒有前搖，WP3.5 再看）、回收參數、3A 的效能退步 2～5% 接受、受傷數字、馬格尼與穆斯貝爾之子、磁鐵橫幅文字 |
| 19 | 寶箱可多個，由打倒特殊一般怪（周圍亮黃光、大一點、血量與攻擊更高）掉落；特殊一般怪的數量隨事件變多或變少 | D-13：特殊一般怪 = 菁英。WP3B.4（機制）、WP3.5（事件連動）。第 19 項其餘（碎銀、磁鐵、道具規則、料理名稱）視為 OK |
| 20 | 神祇也有普通神，針對素質及對應部分，共 6 位，例：力量神 STR +1～5、傷害 +10～20%，名字用北歐神話 | D-15、SX-15、WP3B.3。13 + 2 位轉化神祇的設計視為 OK |
| 21 | 重抽卡片：一般神祇換同神祇的其他詞條，可能換到一樣的；強化卡換同技能的其他詞條，一樣可能換到一樣的，看機率 | WP3B.1（強化卡）、WP3B.3（一般神祇卡）。其餘特權規則視為 OK |

資產管線的 8 個決定事項的回覆與處理在 `docs/proposals/asset-pipeline-discussion.md` 第 6 節。

### 2026-11-13 待審稿第 1～10 項的回覆（原文在使用者的 `respones.md`）

| 項 | 內容 | 回覆 | 處理 |
| --- | --- | --- | --- |
| 1 | `02-naming.md` 命名對照表 | OK | 已定案，檔頭改為已審稿 |
| 2 | SX-03 基礎技能、補充的 6 + 3 個技能 | OK | 已定案 |
| 3 | `03-formulas.md` 的【提案】數值 | OK | 已定案（第 11 節的升級速度目標另外因參考資料的難度修正） |
| 4 | 移動與鏡頭數值 | OK | 已定案 |
| 5 | WP1.2 的怪物數值、接觸傷害節奏、生成器 | 要改：(1) 新增怪物波，開場幾分鐘後從外圍直接生出一批怪包圍角色；(2) 被牆擋住的怪太多時會整坨卡在那裡，要調整；(3) 怪物是軟碰撞還是硬碰撞、怎樣設計才正確，要避免被包圍時只有內圈能打、傷害不高就能一直站著打不死 | (1) D-11，排進 WP3.5；(2) WP3A.3、WP3A.4；(3) D-12，設計在規劃書 2.1，WP3A.3。量測證實問題存在（規劃書 1.3） |
| 6 | WP1.3 的普攻、HP、經驗、魂晶、傷害數字 | 要改：劍士普攻是單體，扇形太強，改為後面才學會的技能；魔法師同樣，穿透是後面才學會 | D-09、SX-14，WP3A.1。其餘數值視為 OK |
| 7 | WP2.2 的暫用角色、測試怪 HP、異常狀態規則 | OK | 已定案 |
| 8 | WP2.3 的技能規則；多目標光束是否檢查視線 | 加視線檢查，打到牆後的敵人不合理 | D-10，WP3A.2。其餘規則視為 OK |
| 9 | WP2.4 劍士技能數值 | OK | 已定案（揮砍依第 6 項修改） |
| 10 | WP2.5 魔法師技能數值 | OK | 已定案（魔力彈維持一次兩發；與第 6 項的關係列在規劃書第 5 節待確認） |
