<!-- 本檔由 tools/sync_agents_md.gd 從 CLAUDE.md 產生，給 AGY 等其他代理讀。 -->
<!-- 要改規則請改 CLAUDE.md 再重產，不要手改（閘門 test_gate_agents_md 會擋）。 -->

# Echo of Gjallarhorn: The Last Alliance

單機自用的倖存者類（Survivors-like）遊戲，含完整局外養成。全 3D 奇幻寫實、北歐神話原創世界觀。Godot 4.7.2 + GDScript。

與使用者一律以**繁體中文**溝通；文件與註解用繁體中文，程式識別字與檔名用英文。

## 每次對話的開工流程

1. 讀 `docs/STATUS.md`，確認目前階段、工作包、下一步、未決事項。
2. 讀當前階段的規劃書 `docs/plans/phase-NN-*.md`，以及它「前置條件」列出的設計文件與根目錄企劃章節。
3. **只做當前這一個工作包**，不順手做下一個。
4. 依 `docs/design/06-acceptance.md` 第 1 節的完成定義驗證。
5. 更新追溯表（`06-acceptance.md` 第 5 節）與 `docs/STATUS.md`，commit。
6. 向使用者回報結果，並**提醒使用者輸入 `/clear`** 再繼續下一個工作包。

使用者說「繼續」時，就是從第 1 步開始。

## 文件地圖

| 檔案 | 用途 |
| --- | --- |
| `docs/STATUS.md` | 唯一的交接檔 |
| `AGENTS.md` | 給 AGY 等其他代理讀的同一份規則，由 `tools/sync_agents_md.gd` 從本檔產生；不要手改，改了本檔就重產（閘門 `test_gate_agents_md`） |
| `docs/plans/00-master-plan.md` | 總規劃、階段總覽、已定案決策 |
| `docs/plans/phase-00` … `phase-09` | 各階段的工作包與驗收清單 |
| `docs/plans/phase-03a-review-fixes.md` | 階段 3A：審稿回饋與參考對照修正（插在 WP3.1 與 WP3.2 之間） |
| `docs/plans/phase-03b-review-fixes.md` | 階段 3B：第 11～22 項審稿回覆的修正（插在 WP3.4 與 WP3.5 之間） |
| `docs/plans/phase-06a-playtest-fixes.md` | 階段 6A：試玩回饋與資料重整（插在 WP6.3 與 WP6.4 之間） |
| `docs/plans/phase-06b-balance-engine.md` | 階段 6B：數值引擎、收益遞減曲線與上限、調參工作台（插在 WP6.5 與 WP7.0 之間；來源 `docs/archive/respones-2026-11-27.md`） |
| `docs/plans/phase-06c-review-fixes.md` | 階段 6C：第 45、51 項審稿回覆的玩法修正（插在 WP6B.10 與 WP6B.11 之間；來源 `docs/archive/response-2026-11-28.md`） |
| `docs/plans/phase-06d-review-fixes.md` | 階段 6D：2026-11-30 審稿回覆的修正（寶箱、掉落與寵物蛋、寵物、重置確認、頭目紅框、規範閘門）；6D～6I 插在 WP6B.11 與 WP7.0 之間，來源 `docs/archive/response-2026-11-30.md` |
| `docs/plans/phase-06e-camera-controls.md` | 階段 6E：自由環繞鏡頭與邏輯視野、衝刺／瞬移 |
| `docs/plans/phase-06f-elements-races.md` | 階段 6F：七屬性、八種族、相剋與抗性 |
| `docs/plans/phase-06g-gear-affixes.md` | 階段 6G：裝備附加能力（依品質 0～4 行） |
| `docs/plans/phase-06h-boss-challenge.md` | 階段 6H：頭目挑戰（公平性閘門、連續技與預讀、防秒殺、對戰 bot） |
| `docs/plans/phase-06i-terrain-maps.md` | 階段 6I：地形（緩坡、懸崖、障礙物）與兩張地圖重排 |
| `docs/plans/phase-06j-roster-lore.md` | 階段 6J：地圖 1～2 的怪物換血（22 隻新名單、存檔遷移）、輕量怪物機制、號角低鳴與火山黑日、熔角銘文與 NPC 進度台詞、顯示名與文案；插在 WP6H.4 與 WP6H.5 之間，來源 `docs/archive/response-2026-12-05.md`（D-25） |
| `docs/plans/phase-06k-adversarial-levels.md` | 階段 6K（2026-12-08 核准）：測試角色三階級（低於建議／建議／超配）、拚命 bot、對抗記分板、關卡對 bot 的攻防回合；排在 6P.3 之後，與 6H.5～6H.7、6I 交錯（D-26） |
| `docs/plans/phase-06l-doc-sync-cleanup.md` | 階段 6L：企劃同步與資料清倉。**第 1～3 節是 6L～6P 共用的規格優先序、施工鐵則、M-01～M-51 對照表**；來源 `docs/archive/response-2026-12-08.md`（D-27） |
| `docs/plans/phase-06m-combat-core.md` | 階段 6M：溢位爆傷、普攻二詠、4 系 10 層 DoT、兩職業 1 轉重做、1 轉神祇 |
| `docs/plans/phase-06n-gear-economy.md` | 階段 6N：精煉階段制、卡槽與 GS、掉落與印記、等級與結算經驗、兩階段特權 |
| `docs/plans/phase-06o-events-interactables.md` | 階段 6O：怪物體型與超速、事件排程 v2（號角、6 座火盆、金袋侏儒）、場地互動物件 |
| `docs/plans/phase-06p-job2-ui-baseline.md` | 階段 6P：2 轉介面（只顯示、不能轉）、新基準總回歸 |
| **根目錄企劃（唯一規格，D-27）** | `MODIFY.md`（與現行程式的差異 M-01～M-51）、`classes.md`（職業、技能、天賦、公式）、`equipment_cards_items.md`（裝備、卡片、道具、神祇、寵物、特權）、`monster.md`（怪物模組與圖鑑）、`story.md`（劇情、地圖、事件、場地互動）、`talent_tree_preview.html`（12 條天賦分支的 `DATA`）。**優先序：根目錄企劃 > `docs/design` > `docs/plans` > backlog**。里程碑 A 只做地圖 1～2 與 2 轉介面，其餘是里程碑 B（`00-master-plan.md` 第 5 節） |
| `docs/design/01-spec.md` | 規格書（唯一規格依據，含規格 ID） |
| `docs/design/02-naming.md` | 命名對照表（禁用名稱清單在 `tools/gates/forbidden_names.txt`） |
| `docs/design/03-formulas.md` | 公式、數值、測試向量 |
| `docs/design/04-architecture.md` | 技術架構、資料 schema、存檔 |
| `docs/design/05-art-direction.md` | 美術方向與資產管線 |
| `docs/design/06-acceptance.md` | 完成定義、交付標準、規格追溯表 |
| `docs/design/07-talents.md` | 天賦樹：規則、各分支節點表、要新寫的機制 |
| `docs/design/08-asset-pipeline.md` | 3D 資產管線：六條分類管線（P1～P6）、首筆閘門與 `LOCKED`、參考圖規格、玩家模組化部件、AGY 協作與收件體檢、免費模型的採用條件 |
| `docs/design/09-pets.md` | 寵物：規則、親密度與花費、四隻的效果、介面（WP6.2） |
| `docs/plans/phase-07-art-3d.md` | 階段 7 的工作包；第 1a 節是美術試作的現況（2026-12-16 併回 main） |
| `docs/plans/phase-07-pipeline-replan.md`、`phase-07-scene-pipeline.md` | 美術管線的執行書（分支時期，格式與設計理由）；場景管線 SC-0～SC-8（SC-1 起等 6I 地形定案） |
| `pipelines/`、`recipes/` | 各類資產的管線規範與 QA 檔；每個資產的配方（`tools/pipeline/`、`tools/blender/`、`tools/scene/` 讀） |
| `art_source/prompts/` | 給使用者生成參考圖的提示詞；`00_資產製作分類總表.md` 是全案的做法總表。`art_source/` 只放文字紀錄（另有 `tripo_ledger.csv` 積分帳、`request.json`），原始檔在 `EG_ART_SOURCE` |
| `docs/reports/phase07-merge.md`、`pilot-character-f.md`、`art-ref-inventory.md` | 合併 `phase07-tripo` 的報告（衝突解法、怪物 ID 對照）；女法師試作紀錄；參考圖的歸檔清單 |
| `docs/design/10-agy-props-addendum.md` | AGY 物件管線的遊戲版增補（v3.1 = 外部 v2.1 + 本檔；2026-12-08 由 v3.0 升版）：spec_packet、交件規範；由使用者複製到 AGY 工作區 |
| `docs/dev-notes.md` | 開發筆記：踩過的坑、子系統的接點（需要時查） |
| `README.md`、`data/README.md` | 給使用者的總覽；每個資料檔管什麼、合併規則、怎麼新增怪物／卡片／裝備／技能 |
| `docs/BALANCE_GUIDE.md` | 調參指南（由 `docs/schema/` 產生，不要手改）：每個平衡欄位的說明、單位、範圍、調整的影響 |
| `docs/backlog-v1.1.md` | 延後項目；新想法一律記在這裡 |
| `docs/reports/` | 各階段的效能、平衡、檢查報告 |
| `docs/reports/3d-terrain-evaluation.md` | 自由鏡頭與起伏地形的評估：現況盤點（檔案與行號）、風險、技術選型、分段計畫（6E、6I 引用它的節號） |

## 原創性界線（不可違反）

- 本作參考同類型遊戲的玩法架構，但是原創作品：**不得使用** Ragnarok Online／RO Survivors 的專有名稱、角色、怪物、地圖、圖像、音樂、UI 外觀。禁用名稱清單在 `tools/gates/forbidden_names.txt`，由 `tests/gates` 檢查。
- 參考作品的截圖與影片（`%EG_ART_SOURCE%\_reference`）只用來理解玩法與版面結構，內容不得複製進遊戲。
- 外部資產只用可用於自己作品、免版稅的授權（CC0、Mixamo、Sonniss 這類）與使用者帳號生成的 AI 資產（Gemini、Tripo），登記在 `assets/LICENSES.csv`；原始素材不公開散布。若日後公開發布，AI 生成內容的權利要先另外確認。
- AI 生成影像的提示詞不得指名任何現有遊戲、作品或畫家。
- 機器檢查得了的規範（禁用名稱、翻譯鍵與寫死的中文、BOM、`.gdignore`、授權登記、檔名）都是 `tests/gates` 的閘門，`check.ps1` 會跑。

## 本機環境（已實測）

| 工具 | 位置 |
| --- | --- |
| Godot 4.7.2 stable | `D:\godot\Godot_v4.7.2-stable_win64_console.exe`（`D:\godot\godot.cmd` 為其包裝） |
| Blender 5.2.2 LTS | `D:\blender\blender.exe` |
| Python 3.12、pip、uv／uvx | 已在 PATH |
| Node、.NET、ffmpeg、git | 已在 PATH |
| 原始檔目錄 | 環境變數 `EG_ART_SOURCE` = `D:\game_assets`（圖、模型、影音的原始檔只放這裡，不進專案；目錄見 `08-asset-pipeline.md` 第 7 節） |

硬體：RTX 4060 Laptop、Ryzen 5 7535HS、31GB RAM。作業系統 Windows 11，主要 shell 為 PowerShell。

## 常用指令

以下全部在專案根目錄以 PowerShell 實測過（2026-11-12）。詳細用法與情境寫法見 `.claude/skills/run-game`。

```powershell
# 測試（headless）：0 = 全過，1 = 失敗，2 = 找不到 Godot
.\tools\run_tests.ps1
.\tools\run_tests.ps1 -Select formulas    # 只跑檔名含 formulas 的測試檔

# 匯入 → 啟動 → gdformat --check → gdlint → 測試（含規範閘門 tests/gates）：0 = 全綠
.\tools\check.ps1
gdformat <檔案或目錄>                        # 自動排版（check.ps1 只檢查不改檔）

# 情境（會跳出視窗）：輸出截圖、result.json、run.log 到 .artifacts/<名稱>/
# 0 = 通過，1 = 失敗（含執行期間任何引擎錯誤／警告），2 = 環境問題
.\tools\run_scenario.ps1 smoke
.\tools\run_scenario.ps1 selfcheck --mode=hang --autotest-timeout=3   # 情境參數直接接在後面
.\tools\run_scenario.ps1 horde_200 --count=600                        # 怪群情境；log 會印出怪物邏輯各段耗時
.\tools\run_scenario.ps1 combat_basic --autotest-timeout=420          # 兩職業戰鬥迴圈（約 3.5 分鐘，需放寬逾時）
.\tools\run_scenario.ps1 stress_600 --map=deeps                       # 600 隻怪壓力測試（預設測試地圖；--map=ashen 灰燼邊疆、--map=deeps 尼達維勒深淵）
.\tools\run_scenario.ps1 stress_600 --map=ashen --fog=on              # 灰燼邊疆＋兩個不會結束的濃霧（量霧的成本）；--puddles=off 拿掉水坑
.\tools\run_scenario.ps1 stress_600 --yaw=45 --pitch=40                # 鏡頭轉到指定姿勢再量（邏輯視野與走路路線跟著轉）
.\tools\run_scenario.ps1 camera_orbit                                  # 各種鏡頭姿勢下剛生的怪不入鏡、WASD 相對鏡頭、小地圖的鏡頭範圍；--map=deeps 用礦坑
.\tools\run_scenario.ps1 dodge_input                                   # 閃避鍵（空白鍵、左 Shift）：衝刺／瞬移、冷卻，選卡、寶箱、暫停時不衝刺
.\tools\run_scenario.ps1 dodge_basic                                   # 閃避的特效（殘影、光柱）與 HUD 冷卻格（閃紅、說明），撞牆貼邊滑、瞬移被擋
.\tools\run_scenario.ps1 horn_event                                    # 號角低鳴：等待中的光圈、走進圈開始、守住的進度、守成震波與寶箱
.\tools\run_scenario.ps1 brazier_event                                 # 古代火盆：前方落點、小地圖與邊緣標記、漸暗與玩家燈、點燃後的菁英；--map=deeps 用礦坑
.\tools\run_scenario.ps1 greed_gnome                                    # 金袋侏儒：現身、逃竄灑碎銀、5 格金色血條、第 25 秒傳送門、打倒的局外碎銀與裝備、逃走；--map=deeps 用礦坑
.\tools\run_scenario.ps1 interactables                                  # 場地互動物件：開局擺放、打一下預備（警示圈）、觸發與充能、沒有怪時普攻改打物件、頭目對戰暫停；--map=deeps 用礦坑
.\tools\run_scenario.ps1 deeps_inscription                             # 熔角銘文殘碑：出現、解讀、讀完當下存檔、陣亡後仍在；主城鐵匠與史官的台詞；讀滿 3 塊不再出現

# 正式模型的檢視（階段 7 的試作）。模型不進版控，第一次先複製進專案：Copy-Item "$env:EG_ART_SOURCE\review\*" assets\models\review -Recurse -Force
.\tools\run_scenario.ps1 monster_review --monster=mob_cinder_hound     # 一般怪：動作、死亡貼地、異常狀態顏色、200 隻怪群
.\tools\run_scenario.ps1 boss_review --boss=boss_esk                   # 頭目與災主：每一招的預備動作和地面預警同步、倒下
.\tools\run_scenario.ps1 pilot_character                              # 女法師試作：動作、持物、部件組合
.\tools\run_scenario.ps1 stress_600 --map=ashen --mob-vat=all          # 怪群改用正式模型的效能（沒有模型的種類照灰盒）

.\tools\run_scenario.ps1 talent_tiers                                  # 天賦頁的 1 轉／2 轉分頁、初始已習得技能、2 轉鎖住的樣子；加 --scale=canvas_items 看 1600×900
.\tools\run_scenario.ps1 job2_ui_preview                               # 把測試存檔強制成 2 轉：2 轉分頁可以加點、5 格技能欄（遊戲裡不能轉職）

# 只做匯入檢查
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import

# 直接開啟灰盒戰鬥場景（跳過標題畫面；給使用者試玩用）。預設劍士、灰燼邊疆；
# 加 -- --class=mage 為魔法師，-- --map=map_test_arena 為舊的灰盒測試地圖（情境預設用這張）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn -- --class=mage
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn -- --map=map_nidavellir_deeps   # 尼達維勒深淵
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn -- --class=mage --mob_vat --boss_model --pilot_model   # 用正式模型玩（同樣要先複製檢視模型）

# 直接開啟灰盒主城（號角堡・盟誓廣場；跳過標題與選角，沒有登入角色時用預設劍士外觀）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/hub/hub.tscn

# 平衡報告（現行資料上跑 bot，寫到 docs/reports/balance-latest.md）；重新產生測試用的凍結資料快照（只在改資料格式或重定基準時）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_report.gd
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/freeze_baseline.gd
# 平衡矩陣（六流派 × 兩地圖 × 滑桿 0／0.5／1 × 種子 1～3；角色範本在 tools/balance_profiles.json）：
# 分 5 個程序平行跑（108 局共約 20 分鐘），結果寫 .artifacts/balance_matrix/，再合併成 docs/reports/balance-matrix.md
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_matrix.gd -- --shard=0/5   # 0/5～4/5 各開一個
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_matrix.gd -- --merge=1
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_matrix.gd -- --check=1   # 只檢查角色建得出來
# 頭目對戰（WP6H.4）：範本角色照正常的一局玩到每隻頭目登場再單挑（會閃的跑六流派、不閃的跑 sw_weapon／mg_fire；兩張地圖 × 種子 1～3）。
# 分 5 個程序平行跑（約 15 分鐘），結果寫 .artifacts/boss_duel/，再合併成 docs/reports/boss-duel.md（含建議 HP）；--boss=<ID> 只量一隻
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/boss_duel.gd -- --shard=0/5   # 0/5～4/5 各開一個
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/boss_duel.gd -- --merge=1
# 調參工作台：瀏覽器直接開 tools\balance_workbench.html。資料改了重產 wb_data.js；改了公式程式重產黃金向量並跑 node 測試（check.ps1 的 `--check=1` 比對黃金向量與 wb_data.js，並跑 node 測試）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/build_workbench.gd
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/build_workbench.gd -- --check=1
node tools/workbench/test_wb.js
# 調參指南：由 docs/schema/ 與資料產生 docs/BALANCE_GUIDE.md（改了 schema 或資料檔清單要重產；--check=1 只檢查，check.ps1 會跑）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/gen_balance_guide.gd
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/gen_balance_guide.gd -- --check=1
# 資料的 name／desc 同步到翻譯表
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/sync_strings.gd
# 改了 CLAUDE.md 就重產 AGENTS.md（給 AGY 讀；-- --check=1 只檢查，check.ps1 的閘門也會擋）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/sync_agents_md.gd

# 資產管線的自我測試（不需要 Godot／Blender）；單一資產照配方重跑（會開 Blender；怪物配方還不能走 run.py）
python -B tools\pipeline\test_pipeline.py
python -B tools\asset_check\test_asset_check.py
python -B tools\scene\test_scene_tools.py
python -B tools\pipeline\run.py recipes\characters\player_f_mage.json --dry-run

# Blender 背景批次（-- 之後的參數由腳本以 sys.argv 讀取）
D:\blender\blender.exe --background --factory-startup --python tools\blender\<腳本>.py -- <參數>
```

- 環境變數 `GODOT_BIN` 可覆寫 Godot 執行檔位置；gdtoolkit 4.5.0 裝在全域 Python。
- MCP：godot-mcp 與 blender-mcp 目前**未啟用**（原因見 `docs/STATUS.md`）；Godot 與 Blender 一律透過上列指令操作。
- Tripo Studio MCP（`tripo`）裝在使用者層級、已登入（2026-11-28，D-29），階段 7 生成 3D 用；用法看 `08-asset-pipeline.md` 8.2 與 skill `tripo-studio-mcp`。會花積分的呼叫一律先列呼叫清單與參考積分給使用者確認，這些工具不加進允許清單。

## 專案 Skill

- `run-game`：啟動遊戲、跑情境、取回截圖與 log。
- `add-skill`：新增主動技能的檢查表。
- `phase-handoff`：工作包收尾流程。
- `scene-pipeline`：3D 場景管線的操作手冊（SC-1 起等 6I 地形定案）。

## 架構規則

- **邏輯與呈現分離**：戰鬥邏輯在 XZ 平面以 `Vector2` 運算；`core/` 不依賴場景樹，可 headless 測試。
- **資料驅動**：所有數值、清單、機率放在 `data/*.json`。程式裡不得寫死平衡數字。
- **公式集中**：公式都是 `core/formulas.gd` 的純函式，逐一對應 `03-formulas.md` 並有測試；素質換算的算式在 `data/stats/attributes.json`（`FormulaSet`）。
- **怪群不用節點**：一般怪、投射物、掉落物、傷害數字都由管理器以陣列與物件池處理，MultiMesh 渲染。
- **可重現**：機率判定都走 `core/rng.gd`，測試使用固定種子。
- **顯示文字走翻譯表**：`data/strings/zh_TW.csv`；程式只用 ID（由閘門檢查）。
- **存檔格式靠遷移演進**：有版本欄位，不可直接改既有欄位的意義。

## 程式慣例

- GDScript 全面靜態型別（變數、參數、回傳值）。
- 檔名與節點名 `snake_case`，類別 `PascalCase`，常數 `UPPER_SNAKE_CASE`。
- 資料 ID 依 `02-naming.md` 的英文 ID，前綴表示類別（`sw_`、`mg_`、`mob_`、`mini_`、`boss_`、`evt_`、`god_`、`pet_`、`npc_`、`map_`）。
- 新增主動技能照 `.claude/skills/add-skill` 的檢查表。
- Godot 4.7 的 API 不確定時先查官方文件，不憑記憶。
- 能用程式檢查的規則一律做成 `tests/gates` 的閘門（`check.ps1` 會跑）；文件新增這類規則時，同一個工作包就補閘門。
- 註解只寫必要的（為什麼這樣做、不明顯的限制），不寫預測性的註解（之後要改什麼、將來會怎樣）；禁用字樣在 `tests/gates/comment_checks.gd`。

## 驗證規則

- 沒跑過測試、沒看過截圖，就不能說完成。
- 截圖要實際用 Read 打開看，並在回報中說明看到了什麼。
- 沒做的驗證要明寫「未驗證」。
- 聲音品質與手感 Claude 無法判斷，列入該階段的使用者試玩清單。
- 每個階段結束都重跑 `stress_600`，效能不得退步。

## 範圍控制

- v1.0（里程碑 A）的範圍以根目錄企劃與 `01-spec.md` 為準，衝突時以根目錄企劃為準（D-27）；里程碑 B 的內容與標 `[v1.1]` 的不做。
- 規劃書以外的新想法（不論誰提的）先寫進 `docs/backlog-v1.1.md`，不直接實作，除非使用者明確要求納入當前階段。
- 標【提案】的數值與設計需要使用者審稿；尚未審的項目列在 STATUS 的「待使用者審稿」。
- 需要下載大型檔案或安裝新軟體前，先告知使用者用途與大小。
