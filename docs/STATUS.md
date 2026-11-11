# 專案狀態

> 每個工作包結束時更新。新對話從這裡開始讀。

## 目前位置

- **階段**：0 專案奠基（進行中，1／4）
- **下一個工作包**：WP0.2 測試與檢查工具
- **規劃書**：`docs/plans/phase-00-foundation.md`

## 已完成

| 日期 | 項目 | 備註 |
| --- | --- | --- |
| 2026-11-11 | 階段 P：規劃書組與 `CLAUDE.md` | 只有文件，尚無程式碼、git、Godot 專案 |
| 2026-11-11 | WP0.1 版控與專案骨架 | git、`project.godot`、目錄骨架、6 個 autoload 空殼、最小主場景；headless 匯入與啟動皆無錯誤 |

## 目前的檔案配置

依 `04-architecture.md` 第 2 節。WP0.1 的實際落點：

- `autoload/*.gd`：6 個 autoload 空殼（架構文件原本沒列這個目錄，已補上）。
- `ui/main/main.tscn`：最小主場景，文字走翻譯鍵 `UI_APP_TITLE`、`UI_APP_SUBTITLE`。
- `data/strings/zh_TW.csv`：翻譯表，Godot 匯入後產生 `zh_TW.zh_TW.translation`（不進版控，匯入時重建）；`locale/fallback` 設為 `zh_TW`。
- `project.godot`：`untyped_declaration` 設為錯誤，漏寫型別的腳本無法載入。
- 空目錄以 `.gitkeep` 佔位；放進第一個真正的檔案時刪掉。

## 給後續工作包的實測筆記

- **WP0.2**：Godot 會把任何 `.csv` 當翻譯表匯入。建立 `assets/LICENSES.csv` 時，要把它的匯入方式設為 keep（不匯入），否則會產生垃圾 `.translation`。
- **WP0.3**：本機螢幕放不下 1920×1080 的視窗，實測視窗被縮成 1604×881，截圖也是這個尺寸。要固定尺寸的截圖需另外處理（例如全螢幕或從 SubViewport 取圖），先查文件再決定。
- **WP0.3**：以 `--script` 執行的腳本不會載入主場景，但 autoload 與翻譯都正常。
- **WP0.3**：模擬輸入的 `device` 規則見 `04-architecture.md` 第 12 節。
- **WP0.3**：視窗模式啟動的 log 已顯示 `Using Device #0: NVIDIA GeForce RTX 4060 Laptop GPU`，目前不需要切換顯卡；WP0.3 只要把這行寫進 log 檢查即可。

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
