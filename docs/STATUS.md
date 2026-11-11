# 專案狀態

> 每個工作包結束時更新。新對話從這裡開始讀。

## 目前位置

- **階段**：0 專案奠基（進行中，3／4）
- **下一個工作包**：WP0.4 MCP、Skill 與權限
- **規劃書**：`docs/plans/phase-00-foundation.md`

## 已完成

| 日期 | 項目 | 備註 |
| --- | --- | --- |
| 2026-11-11 | 階段 P：規劃書組與 `CLAUDE.md` | 只有文件，尚無程式碼、git、Godot 專案 |
| 2026-11-11 | WP0.1 版控與專案骨架 | git、`project.godot`、目錄骨架、6 個 autoload 空殼、最小主場景；headless 匯入與啟動皆無錯誤 |
| 2026-11-11 | WP0.2 測試與檢查工具 | GUT 9.7.1、gdtoolkit 4.5.0、`core/formulas.gd` 雛形（冷卻倍率）與 4 個測試、`tools/run_tests.ps1`、`tools/check.ps1`；`check.ps1` 全綠，故意寫壞測試時回傳 1 |
| 2026-11-11 | WP0.3 截圖與情境機制 | `AutoTest` autoload、情境基底 `AutoTestScenario`、`tools/run_scenario.ps1`、情境 `smoke` 與 `selfcheck`、9 個單元測試；執行期間的引擎錯誤／警告一律判失敗；`smoke` 截圖已檢視（1920×1080，標題與中文副標正確）；log 顯示使用 RTX 4060（discrete） |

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

## 已實測的指令

（WP0.4 會把這一節寫回 `CLAUDE.md` 的「常用指令」。）

```powershell
.\tools\run_tests.ps1                 # 全部測試；0 = 全過，1 = 失敗，2 = 找不到 Godot
.\tools\run_tests.ps1 -Select formulas # 只跑檔名含 formulas 的測試檔
.\tools\check.ps1                     # 匯入 → 啟動 → gdformat --check → gdlint → 測試；0 = 全綠
gdformat <檔案或目錄>                   # 自動排版（check.ps1 只檢查不改檔）
.\tools\run_scenario.ps1 smoke        # 跑情境（會跳出視窗）；0 = 通過，1 = 失敗，2 = 環境問題
.\tools\run_scenario.ps1 selfcheck    # 情境機制自我檢查；改 AutoTest／AutoTestScenario 後要跑
.\tools\run_scenario.ps1 selfcheck --mode=hang --autotest-timeout=3   # 額外參數直接接在後面
```

環境變數 `GODOT_BIN` 可覆寫 Godot 執行檔位置。gdtoolkit 以 `pip install gdtoolkit==4.5.0` 裝在全域 Python。

## 給後續工作包的實測筆記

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

## 待使用者審稿

可以隨時審，不阻塞階段 0～1；括號內是最晚需要定案的時間點。

1. `docs/design/02-naming.md`：北歐命名對照表（階段 2 開工前，因為技能 ID 會開始使用）。
2. `docs/design/01-spec.md` 中的 `SX-` 提案，特別是：
   - SX-03 每職業 3 個不需天賦的基礎技能（階段 2 前）
   - 補充的 6 個劍士技能與 3 個魔法師技能（階段 2 前）
3. `docs/design/03-formulas.md` 中標【提案】的數值（階段 2 前看第 1～10 節；其餘在各自階段前）。

## 未決事項

- `_reference/` 目前**不納入** git（依規劃書預設，已寫入 `.gitignore`）。使用者若要納入，刪掉 `.gitignore` 的那一行即可；注意其中有 211MB 的影片。
- godot-mcp 與 blender-mcp 目前未在 Claude Code 註冊；使用者提到本機已有，WP0.4 時請使用者指出安裝位置或同意重新安裝。

## 已知問題

無。

## 使用者回饋紀錄

（每次試玩後的回饋摘要記在這裡，並註明處理狀態。）
