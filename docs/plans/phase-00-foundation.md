# 階段 0：專案奠基

## 目標

建立可重複驗證的開發環境：版控、Godot 專案骨架、測試、檢查工具、截圖驗證機制、MCP 與專案 Skill。本階段結束時還沒有任何玩法，但之後每個階段都能「寫完 → 自動測試 → 看截圖」。

## 前置條件

- 已讀 `CLAUDE.md`、`docs/STATUS.md`、`docs/design/04-architecture.md`。
- 本機已確認：Godot 4.7.2（`D:\godot`）、Blender 5.2.2（`D:\blender`）、Python 3.12、Node、uv／uvx、ffmpeg、git。

## 工作包

### WP0.1 版控與專案骨架

- `git init`，建立 `.gitignore`（`.godot/`、`.artifacts/`、`*.tmp`、匯出產物）。
- 搬移既有檔案：
  - `ro_survivors_concept/` → `_reference/ro_survivors_concept/`
  - `rough_plan.md` → `docs/archive/rough_plan.md`
  - `遊戲登入畫面.jpg` → `assets/branding/logo_source.jpg`
- 在 `_reference/` 與 `.artifacts/` 放 `.gdignore`，避免 Godot 匯入 211MB 的影片。`_reference/` 是否進版控由使用者決定，預設不進（寫入 `.gitignore`）。
- 建立 `project.godot`：專案名稱、Forward+、1920×1080、stretch `canvas_items`／`expand`、輸入對應（見架構文件第 12 節）。
- 建立目錄骨架與 6 個 autoload 的空殼（`GameData`、`SaveManager`、`EventBus`、`Session`、`AudioManager`、`AutoTest`）。
- 建立一個最小主場景（顯示專案名稱文字）。
- 完成條件：`godot --headless --import` 無錯誤；`godot --headless --quit` 正常結束；首次 commit。

### WP0.2 測試與檢查工具

- 查 GUT 官方文件，安裝與 Godot 4.7 相容的版本到 `addons/gut/`。
- 寫一個必過的範例測試與一個 `core/formulas.gd` 的雛形函式（冷卻倍率）及其測試向量，證明測試鏈可用。
- 以 pip 安裝 gdtoolkit；確認 `gdlint`、`gdformat` 能處理本專案語法，不相容的規則在設定檔關閉並註明原因。
- 撰寫 `tools/run_tests.ps1`（回傳離開碼）與 `tools/check.ps1`（匯入檢查 + lint + 測試）。
- 完成條件：`tools/check.ps1` 全綠；故意寫壞一個測試時腳本回傳非零。

### WP0.3 截圖與情境機制

- 實作 `AutoTest` autoload：解析 `--autotest=<名稱>` 與附加參數，載入 `autotest/<名稱>.gd` 並執行。
- 情境腳本 API：等待幀數或秒數、模擬輸入、截圖存到 `.artifacts/<名稱>/`、斷言、結束並回傳離開碼。
- 撰寫 `tools/run_scenario.ps1 <名稱>`。
- 範例情境 `smoke`：開啟主場景、截一張圖、結束。
- 在啟動時把實際使用的顯示卡名稱寫入 log；若是內顯，查出並記錄切換到 NVIDIA 的做法。
- 完成條件：執行 `smoke` 後 Claude 能用 Read 看到截圖內容正確。

### WP0.4 MCP、Skill 與權限

- 查證並在專案層級 `.mcp.json` 註冊 godot-mcp 與 blender-mcp（先確認使用者本機既有安裝位置；沒有則依官方說明安裝）。確認可列出工具；任何一個掛不上就記錄原因並跳過，不阻塞。
- 建立專案 Skill（`.claude/skills/`）：
  - `run-game`：如何啟動遊戲、跑情境、取回截圖與 log。
  - `add-skill`：新增一個主動技能的完整檢查表（資料、行為腳本、測試、圖示佔位、文字）。
  - `phase-handoff`：工作包收尾流程（驗證、追溯表、STATUS、commit、提醒 `/clear`）。
- 在 `.claude/settings.json` 加入常用指令的允許清單（Godot、測試腳本、Blender 背景模式、git 唯讀指令）。
- 把所有已實測的指令寫回 `CLAUDE.md` 的「常用指令」區，刪掉「待查證」字樣。
- 完成條件：新對話只讀 `CLAUDE.md` 就能跑測試與截圖。

## 階段驗收清單

- [x] `git log` 有至少 4 個 commit，對應 4 個工作包
- [x] `tools/check.ps1` 全綠
- [x] `tools/run_scenario.ps1 smoke` 產生截圖且 Claude 已檢視
- [x] 遊戲使用獨立顯卡（log 可證）
- [x] `_reference/` 不出現在 Godot 檔案系統面板（以 `.godot/` 檔案快取搜尋確認；編輯器面板本身未以截圖驗證）
- [x] `CLAUDE.md` 的指令全部實測過
- [x] MCP 狀態（可用或不可用及原因）記錄於 STATUS

## 使用者試玩清單

本階段無玩法。請確認：雙擊 `D:\godot\godot.cmd` 開啟專案能正常進入編輯器。

## 注意事項

- Godot 4.7、GUT、MCP 套件的指令與版本都先查官方文件再動手。
- 下載的外掛放在各自的 `addons/` 子目錄，並在 `assets/LICENSES.csv` 登記。

## 收尾

每個工作包結束：更新 `docs/STATUS.md` → commit → 提醒使用者 `/clear`。
