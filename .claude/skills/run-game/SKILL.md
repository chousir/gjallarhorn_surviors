---
name: run-game
description: 啟動本專案的 Godot 遊戲、跑 autotest 情境、取回截圖與 log、跑測試與檢查。要「看畫面」「截圖驗證」「跑測試」「確認改動在遊戲裡生效」時使用。
---

# 啟動遊戲、跑情境、取回結果

所有指令都在專案根目錄、以 PowerShell 執行。Godot 位置由 `tools/_godot.ps1` 自動尋找（預設 `D:\godot\Godot_v4.7.2-stable_win64_console.exe`，可用環境變數 `GODOT_BIN` 覆寫）。

## 1. 測試與檢查（headless，不開視窗）

```powershell
.\tools\run_tests.ps1                  # 全部 GUT 測試；0 = 全過，1 = 失敗，2 = 找不到 Godot
.\tools\run_tests.ps1 -Select formulas # 只跑檔名含 formulas 的測試檔
.\tools\check.ps1                      # 匯入 → 啟動 → gdformat --check → gdlint → 測試；0 = 全綠
gdformat <檔案或目錄>                    # 自動排版（check.ps1 只檢查不改檔）
```

- 測試檔有語法／型別錯誤時 GUT 會略過該檔，`run_tests.ps1` 已把這種情況判為失敗；pending、risky、零測試也判失敗。
- 新增 `class_name` 後要先跑一次匯入（`check.ps1` 會做），否則其他腳本找不到該類別。

## 2. 跑情境並截圖（會跳出視窗）

```powershell
.\tools\run_scenario.ps1 <名稱> [--key=value ...]
.\tools\run_scenario.ps1 smoke
.\tools\run_scenario.ps1 selfcheck --mode=hang --autotest-timeout=3
```

- 情境腳本：`autotest/<名稱>.gd`，繼承 `AutoTestScenario`（`autotest/_scenario.gd`），實作 `run()`。底線開頭的檔案不是情境。
- 離開碼：0 = 通過；1 = 斷言失敗、逾時（預設 120 秒）、執行期間任何引擎錯誤或警告；2 = 環境問題。
- 輸出在 `.artifacts/<名稱>/`，每次執行前清空：
  - `<步驟>.png`：截圖，固定 1920×1080（本機螢幕 1600×900，autotest 模式會用 viewport 縮放，不影響截圖尺寸）。加 `--scale=canvas_items` 改用正常遊玩的縮放，視窗與截圖都是 1600×900（看介面在實際遊玩時的大小）
  - `result.json`：通過與否、`failures`、截圖清單、顯示卡、畫面尺寸
  - `run.log`：Godot 完整輸出

## 3. 取回並檢視結果

1. 先看離開碼與 `.artifacts/<名稱>/result.json`。
2. 失敗時讀 `run.log`，搜尋 `ERROR:`、`WARNING:`、`SCRIPT ERROR:`。
3. **每張截圖都要用 Read 打開看**，並在回報中說明看到了什麼。沒看就不能說完成。

## 4. 寫新情境

```gdscript
extends AutoTestScenario


func run() -> void:
	await wait_frames(2)
	await screenshot("01_start")
	check(true, "說明")
```

- API：`wait_frames`／`wait_seconds`（遊戲時間）、`press_action`／`release_action`／`tap_action`、`move_mouse`／`click`（畫布座標 1920×1080）、`screenshot`、`check`／`check_equal`／`fail`、`has_arg`／`get_arg`。範例見 `autotest/smoke.gd`。會等待的方法都要 `await`。
- 情境參數放在 `--` 之後（`run_scenario.ps1` 會處理），用 `get_arg` 讀取。
- 情境檔也要全面靜態型別（`untyped_declaration` 是錯誤等級）。
- 改動 `AutoTest` 或 `AutoTestScenario` 後要重跑 `selfcheck`（含 `--mode=fail`、`--mode=hang`、`--mode=error`）。
- 細節：`docs/design/04-architecture.md` 第 11 節。

## 5. 手動開編輯器或遊戲

```powershell
D:\godot\godot.cmd                                                            # 開編輯器（使用者操作）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path .                       # 直接執行遊戲
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import   # 只做匯入檢查
```

手感與聲音 Claude 無法判斷，列入該階段的使用者試玩清單。
