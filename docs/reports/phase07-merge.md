# 合併 phase07-tripo 回 main（2026-12-16）

> 一次性的整合工作，不是工作包。依據：使用者的 02 號 prompt 與當天的指示（原始檔統一放 `D:\game_assets`，合併後刪掉專案裡重複的檔）。
> 分支的交接檔 `docs/handoff/agy/pre-merge.md` 內容已收進本報告，檔案刪除。

## 1. 結果

- `phase07-tripo`（`91a3a73`）已併進 main，`phase07-scene`（`a5325d7`）、`phase07-pilot`（`60ad0d1`）、`docs/phase07-plan`（`89cae99`）都在它的歷史裡。用 `--no-ff` 合併，沒有 rebase、沒有改寫歷史。
- 帶進來 200 個檔：美術管線（`tools/pipeline`、`tools/blender`、`tools/tripo`、`tools/scene`、`tools/asset_check`）、配方（`recipes/`）、規範（`pipelines/`）、提示詞（`art_source/prompts/`）、積分帳、檢視情境。沒有任何圖片、模型、影音進版控。
- **遊戲預設的畫面與規則不變**：怪物、玩家仍是灰盒。正式模型用命令列參數或情境打開。
- 所有原始檔只認 `EG_ART_SOURCE`（`D:\game_assets`）。

| 順序 | commit | 內容 |
| --- | --- | --- |
| 1 | `4f538df` | 合併本身（第 3 節） |
| 2 | `06be514` | 第一章怪物改成遊戲 ID、體型改以資料為準、積分帳補齊 |
| 3 | `10413af` | 灰盒怪物 shader 的狀態染色與外框抽成共用檔（改前改後同一幀逐位元組相同） |
| 4 | `3d8643d` | 正式模型的呈現接到 main 的戰鬥畫面 |
| 5 | `211f1dc` | 原始檔位置、`.gitignore` 白名單、閘門 |
| 6 | `aa020ea` | 6I 對齊定稿地圖、決策改號 |
| 7 | `fce5a00`、`ebcffc1`、`63826ce` | 文件、STATUS、CLAUDE.md、本報告 |
| 8 | `d60dea0` | 把上面這些合進 main（`--no-ff`） |
| 9 | `f9867cb` 與其後 | 刪重複檔的紀錄、原始檔不放專案的閘門、最後的驗證結果 |

## 2. 任務書裡要先提出的問題

| # | 問題 | 怎麼處理 |
| --- | --- | --- |
| 1 | 開工檢查要求工作樹乾淨，但主倉有未追蹤的檔會擋住切分支 | 先搬到暫存目錄，合併後逐一核對 |
| 2 | AGY 的 SC-1 半成品、`docs/handoff/agy/props.md` 都不存在 | 沒有東西要接；規劃書標「SC-1 起等 6I 地形定案」 |
| 3 | 分支的 `visual_scale` 是補償舊資料的身高；main 在 WP6O.1 已改成實際高度，直接合併會重複放大（厄斯克 10.4 公尺、火山灰巨像 9.7 公尺） | 改成 1，大小只看資料的 `height`（第 5 節） |
| 4 | 模型畫面缺 main 後來加的呈現：菁英、頭目、災主的外框，持續傷害的層數，凍傷，霧裡看不到 | 補上（第 6 節） |
| 5 | 「原始檔統一放 D:」有一個例外：Godot 只能讀專案裡的檔 | 檢視用的模型要複製一份到 `assets/models/review/`（約 98 MB，不進版控），這份重複是刻意保留的 |
| 6 | 改 ID 會動到版控之外的 `D:\game_assets` | 先存雜湊清單與原檔快照再改，逐檔驗證（第 4 節） |
| 7 | 舊 ID 沒有登記成廢止，改漏了不會被擋 | 加進 `retired_ids.txt`，掃描範圍加 `recipes/`、`pipelines/` |
| 8 | 本機 `phase07-scene` 比 origin 多 1 個 commit | 標籤打在本機的 `a5325d7` |
| 9 | 兩邊都有 D-20，是不同的決策 | 分支那個（Tripo 訂閱）改成 **D-29** |
| 10 | 11 份怪物配方走 `tools/pipeline/run.py` 一律報 `KeyError: 'rig_id'` | 分支原本就有的問題，這次不修；記在 `phase-07-art-3d.md` 第 1a 節 |
| 11 | 分支的怪物畫面寫在 `enemy_view.gd` 裡，併進來會超過單檔 1000 行 | 拆成 `game/enemies/` 的 5 個檔（`enemy_vat.gd`、`vat_asset.gd`、`vat_corpses.gd`、`blob_shadows.gd`、`monster_models.gd`）與 `game/arena/arena_models.gd` |
| 12 | 分支的屍體效果在選卡暫停時會每幀重複放一次 | 改看戰鬥步數（`EnemyManager.steps`） |
| 13 | 積分帳少記 10 筆（第一章的怪物、長髮、法師帽） | 照 72 份 `request.json` 補齊，餘額 920 |

## 3. 衝突逐檔怎麼解

兩邊都改過的 16 個檔，git 判定衝突的 11 個。

| 檔案 | 衝突 | 解法 |
| --- | --- | --- |
| `game/enemies/enemy_view.gd` | 有 | 整檔用 main；分支的 800 多行模型畫面拆到新檔，用 `vat` 一個欄位接回來。沒開模型時走 main 原本的程式 |
| `game/enemies/enemy_manager.gd` | 有 | 用 main，再加「這一步被打倒的怪」（位置、種類、速度）與步數計數 |
| `game/arena/arena.gd` | 有 | 用 main，模型參數與頭目模型抽到 `arena_models.gd`；分支的 `storm_view`（main 已刪的舊沙塵）不帶回來 |
| `game/enemies/boss_controller.gd` | 有 | 用 main，補 `windup_duration()`、`aim_direction()` 給頭目模型對時間與方向 |
| `game/enemies/monster_cast.gd` | 無 | 自動合併後改成：用 main，補同兩個函式；分支另外加的 `windup_elapsed` 和 main 重複，不要 |
| `autotest/stress_600.gd` | 有 | 用 main，再加 `--mob-vat`、`--mob-shadow` 與屍體數 |
| `docs/STATUS.md` | 有 | 用 main，之後重寫 |
| `docs/design/01-spec.md` | 有 | 用 main 的 D-16～D-28，分支的 D-20 改成新列 D-29 |
| `docs/design/05-art-direction.md` | 有 4 段 | 名單、體型、面數用 main；Tripo 單價、分件做法、實測數字用分支 |
| `docs/design/08-asset-pipeline.md` | 有 4 段 | 管線範圍與名單用 main（D-28、M-45）；加工步驟、MCP 規則用分支，檔頭加現況 |
| `docs/plans/phase-07-art-3d.md` | 有 12 段 | 工作包照 main 的新名單與固定職業套裝；分支已做完的生成與試作寫成現況（第 1a 節） |
| `docs/plans/phase-06b-balance-engine.md` | 有 | main 的 6C 條目加分支的 Tripo 條目 |
| `CLAUDE.md`、`docs/backlog-v1.1.md`、`docs/design/06-acceptance.md`、`docs/plans/00-master-plan.md` | 無 | 自動合併後逐段看過，再改決策編號與路徑 |

## 4. 第一章怪物的 ID 對照

9 隻全部一對一，**沒有對不上的，也沒有一對多**。核對了四個來源：參考圖與模型外型、`monster.md` 的定位、提示詞總表、清點報告的對照表。

| 舊美術 ID | 遊戲 ID | 外型核對 |
| --- | --- | --- |
| `mob_charred_walker` | `mob_charwood_walker` 焦木行者 | 對得上，模型偏瘦 |
| `mob_charred_hound` | `mob_cinder_hound` 焦骨獵犬 | 對得上 |
| `mob_ember_hurler` | `mob_ember_thrower` 餘燼投擲者 | 對得上 |
| `mob_scorched_raven` | `mob_raven` 焦翅渡鴉 | 對得上 |
| `mob_ash_crawler` | `mob_mud_crawler` 灰泥爬行者 | 定位相同，外型落差大：模型是沒有腳的泥怪，`monster.md` 寫八足爬蟲 |
| `mini_pyre_raider` | `mini_pyre_ravager` 焚村戰鬼 | 對得上；空手，缺巨戰斧與肩刺 |
| `mini_ashmist_stalker` | `mini_fog_stalker` 灰霧獵殺者 | 對得上；缺雙彎刀 |
| `mini_cinder_priest` | `mini_ember_priest` 餘燼縱火祭司 | 對得上；高帽而不是鹿角骨冠，缺長杖 |
| `boss_scorch_lord_askr`（含 `_crown`、`_weapon`） | `boss_esk` 焦土領主・厄斯克 | 對得上 |
| `mob_draugr`、`mini_ash_colossus` | 相同 | 對得上 |

外型落差你在 2026-12-12 已決定沿用、不重做，所以沒有再列進待審稿。

**改了哪裡**：
- 專案：9 份配方、`assets/LICENSES.csv`、提示詞、`request.json` 的資料夾。
- `D:\game_assets`：21 個資料夾、270 個檔（155 個只換路徑；GLB 只改裡面的名稱欄位，幾何與動作的位元組不動），逐檔比對過雜湊。對照表、改前改後的雜湊清單、改動前的原檔在 `D:\game_assets\_manifests\2026-12-16_phase07_merge\`。

**刻意沒改**：
- `request.json` 與積分帳裡的 `idempotency_key`：那是 Tripo 那邊的識別碼，改了就查不回原本的任務。
- `_pipeline_work/phase07_pilot/` 的舊中繼檔：重跑管線會在新位置重做。

**資料夾名稱和遊戲 ID 不同的**（`tripo_raw/`）：

| 資料夾 | 是什麼 |
| --- | --- |
| `_test_draugr_free_20261128` | `mob_draugr` 的原始模型（免費積分、單張圖生成） |
| `mini_cartmaster_body` | `mini_cartmaster` 的車長；礦車用 Blender 做 |
| `boss_dvalinn_shade_body`、`_crown_pauldrons` | `boss_dvalinn_shade` 的身體、冠盔與肩甲；戰錘用 Blender 做 |
| `npc_beastmaster_wolf` | 主城馴獸師旁邊的狼，不是寵物 `pet_wolf` |
| `body_head_f`、`_assembly_f` | 女法師試作的合併身體與組裝過程 |
| `pet_*` | 進化形態共用同一個模型，換貼圖與大小 |

## 5. 體型

進遊戲後的大小只看 `data/monsters` 的 `height`（算式與例外在 `08-asset-pipeline.md` 第 7.1 節）。閘門 `test_gate_monster_recipes` 檢查每一份配方，誤差要在 2% 以內。

| 怪物 | 模型本身（公尺） | 遊戲內（公尺） |
| --- | --- | --- |
| 焦土領主・厄斯克 | 2.6 | 5.2（王冠頂端 5.85） |
| 火山灰巨像 | 2.8 | 5.2 |
| 焚村戰鬼 | 2.2 | 3.8 |
| 餘燼縱火祭司 | 2.6 | 3.5 |
| 灰霧獵殺者 | 2.6 | 3.4 |
| 焦木行者 | 1.8 | 3.0 |
| 灰燼屍鬼、餘燼投擲者 | 1.7 | 1.75 |
| 焦骨獵犬 | 1.1 | 1.2 |
| 焦翅渡鴉 | 0.85 | 懸空高度 1.3 |
| 灰泥爬行者 | 0.9 | 0.7 |

## 6. 正式模型接到 main 的畫面

- 打開方式：`--mob_vat`（一般怪、菁英、頭目）、`--boss_model`（只有頭目）、`--pilot_model`（玩家），或檢視情境。
- 補上 main 後來的呈現：階級外框與預備時變白變粗、持續傷害的層數濃淡、凍傷、霧裡不畫、體型照資料。狀態顏色和灰盒共用同一份 shader。
- 外框改了畫法：照灰盒那樣把模型放大，破布與護甲會在身體前面出現碎片；現在外框沿視線往後退，只露在輪廓外圍。
- 還沒補的缺口（攻擊動作只在近戰打到時播、角色模型沒有受擊閃紅等）列在 `phase-07-art-3d.md` 第 1a 節。

## 7. 原始檔位置與閘門

- `tools/pipeline/recipe.py` 只認 `--art-source` 與 `EG_ART_SOURCE`；沒設就說明怎麼設並以離開碼 2 結束。偵測主倉庫與 worktree 的備援已刪除。
- `.gitignore`：`art_source/` 改成白名單，只放行提示詞、積分帳、`request.json` 與清單類的文字檔。
- `gdformat`、`gdlint` 不掃 `.claude/` 與 `art_source/`。
- 新增或加嚴的閘門：怪物配方（ID、體型、碰撞半徑、頭目每招有動作）、禁用名稱多掃提示詞與配方、廢止 ID 多掃配方與規範、`__pycache__` 不算專案檔。
- 修一個合併前就有的閘門缺陷：全新的 checkout 還沒有 `.artifacts/`（跑過情境才會產生），閘門卻要求裡面有 `.gdignore`。現在目錄不存在就不算違規。
- 複製檢視模型的指令、兩邊的目錄表在 `08-asset-pipeline.md` 第 7 節。

## 8. 6I 和定稿地圖的差異

位置已改照定稿地圖（`phase-06i-terrain-maps.md` 的 WP6I.14～6I.18）。**13 條規則對不上，規則和地圖都沒有動**，選項與建議在該檔第 10 節：

| 地圖 | 對不上的 |
| --- | --- |
| 灰燼邊疆 | A1 外圍岩脊與可走範圍；A2 霧的位置；A3 麥田柵欄擋不擋路；A4 火盆隨機取樣或候選點（兩張圖都有） |
| 尼達維勒深淵 | N1 高台 8 公尺；N2 斷崖約 40 公尺；N3 熔岩池會傷人；N4 軌道只在東北；N5 沒有礦柱；N6 噴發口定點、不傷怪；N7 火藥桶只在西南；N8 水晶可打破；N9 頭目登場點 |

## 9. 驗證結果

### 9.1 自動檢查

| 項目 | 結果 |
| --- | --- |
| `check.ps1`，合併前的 main（`99aa695`） | 全綠：171 個測試檔、1,540 項全過 |
| `check.ps1`，合併分支（`fce5a00`） | 全綠：174 個測試檔、1,552 項全過；匯入與啟動 0 錯誤、0 警告 |
| `check.ps1`，刪掉重複檔之後的 main（`f9867cb`） | 全綠：174 個測試檔、1,554 項全過；匯入與啟動 0 錯誤、0 警告。之後只改一個閘門與文件，閘門 23 個檔、116 項重跑全過 |
| 全新的 checkout（沒有檢視模型、沒有快取） | 匯入第二次起 0 錯誤；閘門與模型的測試全過；打開模型參數時怪照灰盒畫，只警告找不到角色模型 |
| 管線工具的 Python 測試 | 管線 8 項、收件體檢 5 項、場景工具 6 項，全過 |
| 第一章 11 份怪物配方的靜態檢查（`check_monster.py`） | 全過，各 10 項 |
| 角色與部件的 10 份配方乾跑（`run.py --dry-run`） | 素材都在 `D:\game_assets` 找得到；只有 `player_f_mage` 缺一個攻擊動作，分支原本就還沒生成（參考約 20 積分） |
| 沒設 `EG_ART_SOURCE` | 報錯並說明怎麼設，離開碼 2 |
| 版控內容 | 整個合併沒有二進位檔 |

### 9.2 效能（`stress_600`，600 隻怪）

2026-12-16 和合併前的 main（`99aa695`）交錯跑；接電源，當時沒有 Blender、AGY 或其他 Godot。

| 地圖 | 版本 | 平均 FPS | 最低 FPS | 1% low |
| --- | --- | --- | --- | --- |
| 灰燼邊疆 | 合併前，2 次 | 105.6、103.4 | 55.2、46.3 | 65.9、64.6 |
| 灰燼邊疆 | 合併後，3 次 | 106.1、107.4、105.9 | 49.5、48.8、55.1 | 66.1、63.3、66.0 |
| 尼達維勒深淵 | 合併前，2 次 | 111.8、112.2 | 50.5、61.3 | 69.5、71.6 |
| 尼達維勒深淵 | 合併後，2 次 | 110.9、107.1 | 59.5、56.7 | 70.1、67.3 |
| 灰燼邊疆 | 合併後，怪全部換成正式模型，1 次 | 91.2 | 49.5 | 58.7 |
| 尼達維勒深淵 | 同上（第二章沒有模型，借用灰燼屍鬼） | 98.3 | 52.4 | 65.0 |

**沒有退步**：差距在這台機器的雜訊（約 10%）內，最低 FPS 都高於門檻 45。怪物顯示的耗時灰盒 0.41～0.44 毫秒，換成模型 1.5～1.7 毫秒。

### 9.3 情境與截圖

| 情境 | 檢查 | 截圖看到什麼 |
| --- | --- | --- |
| `smoke` | 2 項通過 | 主選單的 Logo、標題與三個按鈕 |
| `monster_review`，一般怪 6 隻 | 各 7 項通過、9 張 | 待機、跑步、攻擊、倒地都正常，屍體貼地；異常狀態染色分得出來；菁英較大、金框只包輪廓。200 隻怪群在戰鬥鏡頭下看得清楚，預備中的菁英外框變白。渡鴉懸空、影子在地上 |
| `boss_review`，頭目 4 隻與厄斯克 | 各 18～19 項通過、7 張 | 體型明顯大於玩家；頭目鮮紅框、災主深紅框，預備時變白變粗；地面預警和出招同一刻；打倒後屍體留在原地、沒有外框 |
| `pilot_character` | 12 項通過、42 張 | 藍袍女法師：尖帽、黑長髮、法杖、圓盾；手有握住法杖與盾，看過的圖沒有破圖 |
| `boss_fight`，灰盒 | 79 項通過、13 張 | 和合併前一樣：膠囊、外框、預警、結算「遠征成功」 |
| `boss_fight`，模型全開（`--mob_vat --boss_model --pilot_model`） | 79 項通過、13 張 | 5 隻頭目依序換成模型；灰霧獵殺者的霧、縱火祭司的火圈、厄斯克的扇形都對得上 |
| `monster_scale`，灰盒與模型各一次 | 各 64 項通過、3 張 | 模型的高矮順序和灰盒一致：焦木行者高過玩家，灰泥爬行者貼地，厄斯克最大；沒有模型的怪照灰盒畫 |
| 直接開啟戰鬥場景，4 組模型參數 | 沒有錯誤、沒有警告 | 沒有截圖 |

### 9.4 未驗證

- 正式模型好不好看、打起來順不順：要你玩過才算。
- 沒有用管線從頭重做任何一個資產（沒有重跑 Blender，也沒有呼叫 Tripo、沒有花積分）。
- 第二章的怪、寵物、主城 NPC 只有原始模型，還沒有加工，所以沒有在遊戲裡看過。

## 10. 刪除專案裡重複的原始檔

合併推上 main 之後執行。逐檔算 SHA-256，`D:\game_assets` 有相同內容才刪，刪之前再核對一次兩邊的雜湊。共刪 **4,124 個檔、16.19 GB**，沒有略過的。

| 位置 | 檔數 | 大小 |
| --- | --- | --- |
| 主倉庫 `art_source/` | 3,173 | 15.09 GB |
| 三個 `phase7-needed-prompt-and-ref*` 資料夾（含 174 個 Godot 匯入設定） | 380 | 407 MB |
| worktree `phase07-scene` 的 `art_source/` | 163 | 362 MB |
| 主倉庫 `_reference/` | 41 | 232 MB |
| worktree `phase07-pilot` 的 `assets/models/` | 307 | 98 MB |
| 切分支前搬開的檔 | 59 | 0.1 MB |
| `tripo.png.import`（來源圖早就不在） | 1 | 1 KB |

- **D: 原本沒有的 25 個，先複製過去再刪**：一張灰色短高馬尾的三視圖（收成 `ref3d\player\hair_f_03_sheet_v2.jpeg`）、23 份舊版提示詞與任務書、一份舊積分帳（後兩類在下面那個資料夾的 `inbox\`）。
- **核對**：改動前 D: 的 3,724 個檔，內容現在全部還在 D:。專案側改動前的檔，內容都在 D: 或版控裡，只有 Godot 的匯入設定沒留。
- **清單**：`D:\game_assets\_manifests\2026-12-16_phase07_merge\deleted_from_project.tsv`，每個檔的雜湊、原位置、保留的那一份在哪。
- **`_manifests` 不要刪**：改名過的檔裡有 115 個（28 MB）動過內容，改名前的原始位元組只剩那裡的 `pre_rename\`。
- **刻意保留的重複**：`assets/models/review/`（307 檔、98 MB），遊戲要讀。
- **沒有動**：各 worktree 的 `.godot/`、`.artifacts/`（合計約 470 MB），跟著 worktree 一起刪就好。`phase07-pilot` 的檢視模型刪掉後，那個 worktree 跑不了檢視情境，main 可以。
- **新閘門**：`art_source/`、`_reference/` 出現 `.gitignore` 白名單以外的檔，`check.ps1` 就失敗。放假的模型和圖片試過，會擋。

## 11. 合併時動到、但不在版控裡的東西

| 位置 | 做了什麼 |
| --- | --- |
| `D:\game_assets` | 改名 21 個資料夾、270 個檔（第 4 節） |
| 主倉庫裡會擋住切分支的 59 個未追蹤檔 | 搬開後和重複檔一起核對、刪除（第 10 節） |
| `assets/models/review/` | 從 `D:\game_assets\review` 複製一份，98 MB，不進版控 |
| `.git/info/exclude` | 拿掉階段 7 試作的忽略規則，改由 `.gitignore` 管 |
| `art_source/mockups/.gitkeep` | 不再進版控（目錄已經不用） |

## 12. 要你決定的

1. 第 8 節的 13 條（6I 開工前）。
2. 分支 `phase07-scene`、`phase07-tripo` 與 4 個 worktree 要不要刪。標籤 `archive/phase07-scene`、`archive/phase07-tripo` 已經打好。
3. 髮型已生成男女各 8 款，規格 D-06 是各 4 種。
4. `mob_draugr` 用的是 Tripo 免費積分生的單圖模型；免費版的授權條件沒有查證。要不要用訂閱的積分重抽（約 30）。
5. Tripo 剩 920 積分，沒用完的不能留到下個月（依 2026-11-28 訂閱推算，12-28 前後失效）。
6. `D:\game_assets`（22 GB）現在是原始檔唯一的一份，要不要備份。
