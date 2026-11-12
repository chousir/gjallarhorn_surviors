# 專案狀態

> 每個工作包結束時更新。新對話從這裡開始讀。

## 目前位置

- **階段**：3 遠征循環（1／7）。階段 1、2 已完成。
- **下一個工作包**：WP3.2 寶箱與局內道具
- **規劃書**：`docs/plans/phase-03-run-loop.md`
- **注意：階段 2、3 是在「待使用者審稿」第 1～3 項尚未審稿的情況下進行的**（2026-11-13 使用者睡前指示：自行持續執行、不必詢問、不必 /clear）。命名、補充技能、【提案】數值一律放在資料檔，使用者審稿後要改時只需改資料與文件。
- 使用者要求：遇到處理不了的難題時，用 Agent 工具指定 `model: "fable"` 求助。（WP1.2 開工前換模型的提醒已完成，WP1.2 以 Fable 5.2 製作。）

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
- WP2.6：`game/run/damage_report.gd`、`game/skills/skill_tooltip.gd`、`ui/hud/skill_bar_hud.gd`、`ui/hud/damage_stats_panel.gd`、`autotest/hud_stats.gd`。`BattleHud.bind(battle)` 建立技能列與統計面板。
- `autotest/stress_600.gd`：效能關卡情境（`--enemies`、`--projectiles`、`--seconds`、`--warmup`、`--vsync=on`），結果寫 `.artifacts/stress_600/perf.json`。每個階段結束重跑並與 `docs/reports/phase-01-perf.md` 比較。
- `tests/integration/test_battle_level_up.gd`：第一個整合測試（約 60 秒，兩職業 × 兩種子打到 Lv.10，另測死亡後停止）。

## 已實測的指令

已寫回 `CLAUDE.md` 的「常用指令」，以那裡為準。

## 給後續工作包的實測筆記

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

可以隨時審，不阻塞階段 0～1；括號內是最晚需要定案的時間點。

1. `docs/design/02-naming.md`：北歐命名對照表（階段 2 開工前，因為技能 ID 會開始使用）。
2. `docs/design/01-spec.md` 中的 `SX-` 提案，特別是：
   - SX-03 每職業 3 個不需天賦的基礎技能（階段 2 前）
   - 補充的 6 個劍士技能與 3 個魔法師技能（階段 2 前）
3. `docs/design/03-formulas.md` 中標【提案】的數值（階段 2 前看第 1～10 節；其餘在各自階段前）。
4. `data/balance.json` 的移動與鏡頭數值（WP1.1 提出，規格書沒有指定；建議在階段 1 試玩時一起調）：玩家移速 5.0 單位／秒、碰撞半徑 0.45、轉身速率 14／秒；鏡頭俯角 55°（美術方向文件）、垂直視角 30°、距離 40、跟隨速率 8／秒、邊界餘裕 3。以 1 單位 ≈ 1 公尺計，1920×1080 畫面（依 `move_basic` 截圖的 5 單位格線目測）近處約寬 32、遠處約寬 47、縱深約 27 單位。玩家膠囊的粗細會跟著碰撞半徑。
5. WP1.2 提出的數值與做法（建議階段 1 試玩時一起看）：
   - 測試怪數值（`data/monsters.json`）：慢而硬 HP 60／移速 1.8／半徑 0.75／接觸傷害 12；標準 20／2.6／0.5／6；快而脆 8／3.8／0.35／3；生成權重 1：4：2。
   - 接觸傷害的節奏：每隻怪各自每 1 秒打一下，玩家沒有受擊無敵時間（規劃書寫「對玩家有冷卻間隔」，這是 Claude 的解讀；寫在 `03-formulas.md` 第 9 節）。
   - 生成器：起始 2 隻／秒、每分鐘 +3、同時上限 200。
   - 試玩時請留意：(1) 快怪被慢怪擋在後面時不會穿過去，只會從側邊滑或排隊；(2) 被牆擋住的怪沿流場走，容易排成一兩列；(3) 怪很多時後到的怪會排在隊尾，不一定繞到玩家另一側。這些是否自然請回報。

6. WP1.3 提出的數值（建議階段 1 試玩時一起看）：
   - 普攻（`data/classes.json`）：劍士 `sw_basic` 傷害 20、間隔 0.8 秒、射程 2.8、扇形 150°；魔法師 `mg_basic` 傷害 20、間隔 0.6 秒、射程 14、投射物速度 18、半徑 0.25。都是固定值 × 本局等級倍率，階段 2 換成正式公式（單手劍基礎間隔 1.0、法杖 1.2 秒）。
   - 職業最大 HP：劍士 100、魔法師 60（`03-formulas.md` 第 8 節的職業基礎值；Base 等級成長與 VIT 在階段 2）。
   - 怪物掉落經驗（`monsters.json` 的 `xp`）：慢而硬 5、標準 2、快而脆 1。魂晶顏色門檻：1 以上藍、4 以上綠、15 以上紅。
   - 魂晶（`balance.json` 的 `pickups`）：磁吸半徑 4、拾取半徑 0.6、起始飛行速度 6、加速度 30。
   - 傷害數字：同時最多 96 個、顯示 0.6 秒、上升 1.6 單位／秒。揮砍扇形顯示 0.18 秒。
   - 升級速度：只有普攻時 bot 約 3～3.5 分鐘打到 Lv.10，遠慢於 `03-formulas.md` 第 11 節「1:10 達 Lv.10」的目標；這個目標要等有技能與選卡（階段 2、3）再校正，現在先不調經驗曲線。

7. WP2.2 提出的數值與規則（建議階段 2 試玩時一起看）：
   - 階段 4 之前的暫用角色（`classes.json`）：劍士 STR 13／AGI 4／VIT 7／INT 1／DEX 3／LUK 1，魔法師 STR 1／AGI 4／VIT 3／INT 13／DEX 7／LUK 1（都剛好 48 點）；暫用武器 ATK／MATK 35（Tier 1 的 25～45 之間）。兩職業普攻倍率 1.0，單擊 74。
   - 測試怪 HP 同比放大 ×3.7：慢而硬 222、標準 74、快而脆 29.6（`monsters.json`；階段 3 換正式怪物）。
   - 異常狀態的規則與 ID（`03-formulas.md` 第 9.1 節）：每 0.5 秒跳一次、重複施加取最強與最長、擊退 0.2 秒推完且每步最多半格、持續傷害不爆擊不吸血但吃易傷、控制抗性縮短時間。狀態的灰盒顏色見 `04-architecture.md` 第 5.3 節。

8. WP2.3 提出的技能規則與數值（`03-formulas.md` 第 9.2 節、`data/skills/*.json`）：索敵取階級最高者、詞條的套用方式、詠唱目標死亡時的處理、二重詠唱對環繞與增益不生效、以自己為中心的技能也要射程內有敵人。8 個範例技能的倍率、冷卻、詠唱、範圍都是暫定值（WP2.4／2.5 會再調）。霸體目前以「護甲 +6、減傷 +15%」代表，免疫擊退與硬直要等玩家有這些機制。
   - 試玩時請留意：英靈彈等多目標技能的光束不檢查視線，會打到牆後的怪（WP2.3 截圖可見）。規格沒有規定，是否要加視線檢查請決定。

9. WP2.4 的劍士技能數值（`data/skills/sw_*.json`，皆為暫定）：狂擊 ×2.2／3 秒、烈焰爆斬 ×1.6／5 秒／詠唱 0.6、劍氣斬 ×1.4 × 3 道／2.5 秒、長矛貫刺 ×2.6／4 秒、旋風斬 ×0.5 每 0.25 秒 × 1.5 秒／6 秒、狂戰怒吼 傷害 +25% 急速 +20 × 6 秒／16 秒、嗜血連斬 ×0.9 × 3 下 吸血 30%／5 秒、挑釁 拉近 2.5 易傷 25%／10 秒、霸體 護甲 +6 減傷 +15% × 6 秒／14 秒、盾牌猛擊 ×1.8 暈眩 1.5 秒／6 秒。揮砍的間隔改依武器（單手劍約 0.97 秒、雙手劍約 1.21 秒）。

10. WP2.5 的魔法師技能數值（`data/skills/mg_*.json`，皆為暫定）：魔力彈 ×1.0 × 2 發；火矢 ×0.75 × 3 發／3 秒／詠唱 0.6；火球術 ×1.6、爆炸 ×0.6 半徑 2.5／3.5 秒／詠唱 0.5；火牆 長 6 厚 0.9 距離 4、×0.5 每 0.5 秒 × 6 秒、推回 1.2／10 秒／詠唱 0.8；環繞火焰 3 顆 ×0.7 每 0.4 秒 × 6 秒／10 秒；冰矢 ×0.7 × 3 發、緩速 40%、15% 凍結 1.2 秒／3 秒；冰霜新星 ×0.6、凍結 1.8 秒／8 秒；暴風雪 ×0.45 每 0.5 秒 × 4 秒、緩速 50%／9 秒；英靈彈 4 發追蹤 ×1.1／2.8 秒；雷霆風暴 ×0.55 每 0.4 秒 × 2.4 秒、15% 暈眩／9 秒；連鎖閃電 ×1.3、5 跳 × 0.85／3.5 秒。施法光源 0.4 秒、最多 6 盞。

11. WP3.1 的升級三選一規則與數值（`03-formulas.md` 第 13 節、`data/affixes.json`、`balance.json` 的 `draft`）：
   - 卡片權重：每個新技能 1、每個已有技能的強化卡合計 1（平均分給可抽的詞條）；同一組同一個技能只出一張；新技能卡沒有品質（參考影片的新技能卡也沒有品質外框）。
   - 詞條數值：傷害 +10～30%、冷卻 −5～15%、數量 +1（最多 3 張）、射程／範圍 +10～30%、持續時間 +15～40%、速度 +10～30%、貫穿 2～10%。
   - 發現率把普通降到 0 之後不再有效果。
   - 天賦還沒做之前，卡池的「已解鎖技能」暫用 `classes.json` 的 `pre_talent_unlocked_skills`（劍士 7 個、魔法師 7 個，等於除了基礎技能以外大部分都可以抽到）；目前武器不能施放的技能（長矛貫刺需長矛、盾牌猛擊需持盾）不出新技能卡。
   - 有些詞條拿掉了，因為技能的運作用不到：烈焰爆斬、旋風斬、暴風雪、雷霆風暴、火牆、長矛貫刺的「數量」，劍氣斬與火球術的「目標」；劍氣斬改為可以抽「貫穿」。投射物的「範圍」詞條放大投射物本身的判定半徑（火球術另外放大爆炸半徑）。

## 未決事項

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

- **`horde_200` 的「從長牆右側出發的怪至少三分之一已繞到牆的左側」偶爾失敗**：WP2.2 時第一次跑是 1／7（失敗），緊接著重跑兩次都是 5／7（通過）。WP2.2 沒有改到怪物在沒有狀態時的移動，判斷是視窗模式每幀時間不同造成的模擬差異（情境本來就不是逐幀可重現）。若再出現，考慮把這項改成較寬的門檻，或改用 headless 測試驗證繞牆。
- **`combat_basic` 的魔法師段常在 Lv.5～6 死亡**（WP3.1 時連續 3 次失敗：Lv.5／48 秒、Lv.5／39 秒，以及**回到 WP2.6 的 commit `4094ec1` 重跑**也是 Lv.6／64 秒），所以不是 WP3.1 造成的；劍士段每次都通過。截圖看到魔法師被逼到方塊障礙物旁邊、被怪群包住。原因：這個情境是視窗模式 2 倍速、即時跑 KiteBot，每幀時間不同，結果不可重現（WP2.6 那次通過，209 秒到 Lv.10）。headless 整合測試（固定 delta）的魔法師兩個種子都穩定通過。WP3.7 會重寫 bot（朝怪少的方向走、撿魂晶），屆時一起處理；在那之前這一項失敗不代表退步。

## 使用者回饋紀錄

（每次試玩後的回饋摘要記在這裡，並註明處理狀態。）
