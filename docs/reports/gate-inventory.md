# 可機器檢查的規則盤點（WP6D.8）

> 2026-12-02。來源：`CLAUDE.md`、`docs/design/01～10`、`data/README.md`。
> 作法：每份文件找規範性的寫法（必須、不得、一律、不可、只能、都要、一定要、禁止、不准）讀前後文，再對照 `tests/gates/` 與 `tests/unit/` 現有的檢查。沒有逐行通讀 470 KB 的文件，所以沒用這些字眼寫的規則可能漏掉。
> 「單元測試」那幾列也是 `check.ps1` 會跑的，只是放在 `tests/unit/`；不搬到 `tests/gates/`，避免重複。

## 1. 本包新增

| 規則 | 出處 | 檢查方法 | 位置 |
| --- | --- | --- | --- |
| 註解不寫預測性的寫法（之後再接、將來、日後、TODO、FIXME、v1.1）與專案階段的編號（「階段 N」，和工作包編號同理會過時） | `CLAUDE.md` 程式慣例；2026-11-30 回覆規範 2 | `BANNED_PATTERN` 擴充；GDScript 全部註解 | `comment_checks.gd`、`test_gate_comments` |
| 同上，套用到工具腳本（`.ps1`、`.py` 的 `#`，`.js` 的 `//`；只看整行註解，產生出來的 `wb_data.js`、`wb_golden.js` 不查） | 同上 | 同一個樣式 | `test_gate_comments.test_tool_script_comments_have_no_banned_words` |
| ID 前綴：神祇 `god_`、寵物 `pet_`、主城 NPC `npc_`、寶箱道具 `elx_`／`bls_`／`dish_` | `CLAUDE.md` 程式慣例、`02-naming.md` | 讀 `GameData` 的 ID 逐一比對 | `data_rules.id_prefix_problems`、`test_gate_data_rules.test_id_prefixes` |
| 規格書的每個規格 ID（S、SX、SV）都在追溯表 | `01-spec.md` 開頭 | 抓粗體的規格 ID，追溯表的「～」範圍展開後比對 | `doc_checks.gd`、`test_gate_docs` |
| 不可逆操作一律用確認視窗，不用「再按一次」 | WP6D.5 | 翻譯表不得有「再按／點一次／一下」（後面接「取消」的是取消選取，不算） | `test_gate_strings.test_no_press_again_confirmation` |

最後一列是代理檢查：只擋得住寫進翻譯表的「再按一次」，擋不住不寫提示文字的兩段按鈕。

## 2. 已有的檢查

| 規則 | 出處 | 位置 |
| --- | --- | --- |
| 禁用名稱（內容與檔名） | `CLAUDE.md` 原創性界線 | `test_gate_names` |
| 顯示文字走翻譯表、翻譯鍵存在、沒有重複鍵、資料的 name／desc 與翻譯表一致 | `CLAUDE.md` 架構規則 | `test_gate_strings` |
| BOM、參考目錄的 `.gdignore`、程式不引用參考與原稿目錄、`assets/` 登記授權、檔名 snake_case | `CLAUDE.md` 原創性界線、程式慣例 | `test_gate_files` |
| `art_source/`、`_reference/` 只放 `.gitignore` 放行的文字紀錄（原始檔放 `EG_ART_SOURCE`，2026-12-16） | `CLAUDE.md` 本機環境、`08-asset-pipeline.md` 第 7 節 | `test_gate_files` |
| 交接檔大小 | `STATUS.md` | `test_gate_status` |
| 資料符合 schema、schema 欄位都有說明、數值核心的檔一定有 schema、技能的跨欄位規則 | `data/README.md` Schema | `test_gate_schema` |
| 算式可解析、規格值鎖住、曲線與上限表合法 | `03-formulas.md`、`data/README.md` 算式 | `test_gate_formulas` |
| 道具組別、寵物蛋來源、寵物只做輔助、扇形不追蹤 | 6D 規劃書 | `test_gate_data_rules` |
| 邏輯視野的半寬只有一個來源（程式與測試不得寫死 `Vector2(24, 14)`、`Vector2(48, 28)`） | 6E 規劃書第 5 節（WP6E.1） | `test_gate_single_source` |
| `camera.json` 有 schema（俯角 40～70、距離 24～45） | 6E 規劃書第 5 節（WP6E.1） | `test_gate_schema`（`CORE_FILES` 加上 `camera.json`） |
| ID 前綴：技能 `sw_`／`mg_`、怪物 `mob_`／`mini_`／`boss_`、地圖 `map_`、被動 `passive_`、卡片 `card_` | `02-naming.md` | 單元測試 `test_data_schema`、`test_data_schema_gear` |
| 平衡區段名只能在一個檔、各類 ID 不重複 | `data/README.md` | 單元測試 `test_data_unique` |
| 每隻怪（`mob_test_*` 除外）有一張卡、卡的部位合法 | `data/README.md` | 單元測試 `test_data_schema_gear` |
| 技能的圖示檔存在、ID 與檔名一致、前綴對應職業 | `add-skill` 檢查表 | 單元測試 `test_data_schema.test_skills` |
| 地圖 ID 與檔名一致、版面合法 | `04-architecture.md` 第 9 節 | 單元測試 `test_data_schema` |
| 正式地圖沒有不連通的可行走格、不讓怪群長距離繞路 | `04-architecture.md` 地圖規範 | 單元測試 `test_map_rules` |
| 頭目與災主的每張招式表有一招蓋到貼身範圍 | `data/README.md` 頭目 | 單元測試 `test_data_schema.test_boss_skill_tables_cover_close_range` |
| 精煉 +1～+4 成功率是 1.0 | `03-formulas.md` 第 17 節 | 單元測試 `test_data_schema_gear` |
| 天賦分支的列上限總和（第 j + 1 列要 ≥ 5j） | `07-talents.md` | 單元測試 `test_talent_data.test_branch_capacity` |
| 按鍵用實體鍵位 | `04-architecture.md` | 單元測試 `test_input_map` |
| 調參指南是最新的、工作台的黃金向量一致 | `CLAUDE.md` 常用指令 | `check.ps1`（`gen_balance_guide --check`、`build_workbench --check`、`node test_wb.js`） |

## 3. 指派到之後的工作包

| 規則 | 出處 | 檢查方法 | 成本 | 指派 |
| --- | --- | --- | --- | --- |
| 資料 ID 都列在 `02-naming.md`（現在缺：天賦分支 `sw_weapon`、`sw_guard`、`sw_fury`、`mg_arcane`，試煉場 `map_proving_grounds`；卡片 ID 由怪物 ID 組成、測試用的 `*_test_*` 排除） | `02-naming.md` 開頭（程式與資料以本檔的英文 ID 為準） | 收集資料檔的 `id`，比對命名表的內容 | 中：要先補命名表 | WP6F.1（新增種族與屬性 ID，同時要改命名表） |
| 提示詞不得指名現有遊戲、作品或畫家：`art_source/prompts/` 也要掃禁用名稱 | `CLAUDE.md`、`05-art-direction.md`、`10-agy-props-addendum.md` | `test_gate_names` 的 `CONTENT_DIRS` 加上這個目錄（目前不存在） | 低 | WP7.0（第一份提示詞進版控時） |
| 玩家部件 ID 的前綴（`body_`、`head_`、`hair_`、`top_`、`bottom_`、`shoes_`）與 `_m`／`_f` 結尾 | `08-asset-pipeline.md` | 掃 `assets/models/` 的玩家部件檔名 | 低 | 階段 7 玩家部件的首筆閘門 |
| AGY 物件的特殊材質名稱（`mat_crystal_emissive`、`mat_glass_liquid`） | `10-agy-props-addendum.md` | 收件體檢讀 `.glb` 的材質名 | 中 | 階段 7 物件管線的收件體檢 |
| 6E～6I 規劃書「本階段的新閘門」各表 | 各規劃書 | 見各表 | — | 各表列的工作包 |

## 4. 不做成閘門

| 規則 | 理由 |
| --- | --- |
| 程式裡不得寫死平衡數字 | 程式裡的數字常數多半是幾何、索引、介面版面，分不出哪些是平衡數字；靠審查與 schema（數值都要有欄位）。 |
| 存檔不可改既有欄位的意義 | 意義無法機器判斷；遷移有 `test_save_migrator`。 |
| `03-formulas.md` 的每個測試向量都要成為 GUT 測試 | 測試向量沒有編號，無法對應；要做得先替每個向量編號。 |
| 決策 D-xx 也要在追溯表 | 追溯表收的是規格條目；D-02、D-05、D-07 不在表上，其餘決策多半併在相關規格那一列。`01-spec.md` 開頭寫的是「每個 ID」；決策不納入閘門（2026-12-03 使用者清掉待審稿時照預設）。 |
| 註解不要太多 | 無法機器檢查；只套用到新寫與改到的程式。 |
| 新想法寫進 backlog、標【提案】要審稿、截圖要打開看 | 流程規範。 |
| 每個階段結束 `stress_600` 不退步 | 量測雜訊大（STATUS「效能量測的雜訊」），由回歸工作包人工比較。 |
| 可讀性（玩家、菁英、預警區一眼可辨）、貼圖不烘光影 | 視覺判斷；首筆閘門看截圖。 |
