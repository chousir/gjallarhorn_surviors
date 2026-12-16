# Echo of Gjallarhorn: The Last Alliance

北歐神話奇幻寫實風格的 3D 倖存者類（Survivors-like）單機遊戲，含完整的局外養成。Godot 4.7.2 + GDScript。

## 開遊戲、跑測試

指令都寫在 [`CLAUDE.md`](CLAUDE.md) 的「常用指令」。最常用的：

```powershell
# 從標題畫面開始
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path .
# 直接進戰鬥（劍士、灰燼邊疆）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/arena/arena.tscn
# 全部檢查（格式、測試、規範閘門）
.\tools\check.ps1
```

開發進度看 [`docs/STATUS.md`](docs/STATUS.md)，規格與設計在 `docs/design/`。

## 想改數值：去哪個檔

所有數值都在 `data/`，**詳細說明在 [`data/README.md`](data/README.md)**（每個檔的欄位、怎麼新增怪物／卡片／裝備／技能、改完要跑什麼）。數值核心的每個欄位（意義、範圍、調大調小的影響、對應公式）在 [`docs/BALANCE_GUIDE.md`](docs/BALANCE_GUIDE.md)；要邊看曲線邊調，用瀏覽器開調參工作台 `tools/balance_workbench.html`。

| 想改的東西 | 檔案 |
| --- | --- |
| 怪物（血量、速度、傷害、經驗、頭目招式） | `data/monsters/<地圖>.json` |
| 地圖出哪些怪、波次、頭目出場時間、地形 | `data/world/maps/<地圖>.json` |
| 出怪節奏、事件、菁英、難度滑桿 | `data/world/director.json` |
| 職業（基礎生命、初始素質、初始裝備、普攻被動） | `data/classes/<職業>.json` |
| 技能（倍率、冷卻、射程、數量） | `data/skills/<職業>/<技能>.json` |
| 天賦樹 | `data/talents/<職業>.json` |
| 素質（點數的花費與上限、ATK／MATK 等衍生數值的算式） | `data/stats/attributes.json` |
| 收益遞減曲線與上限（冷卻、DEF、範圍、射程、移速、經驗等級差、迴避與減傷上限） | `data/stats/curves.json` |
| 限時藥水 | `data/economy/potions.json` |
| 升級卡、技能強化詞條 | `data/draft/level_up.json` |
| 寶箱道具、神祇、抽選特權 | `data/draft/` |
| 品質機率（升級卡與裝備掉落共用） | `data/stats/quality.json` |
| 裝備基底與詞綴 | `data/equipment/` |
| 魔物卡片 | `data/cards/<地圖>.json` |
| 掉落率、碎銀、烤肉、磁鐵 | `data/economy/loot.json` |
| 行商、礦石、精煉 | `data/economy/trader.json`、`refine.json` |
| 等級經驗曲線、成就 | `data/progression/` |
| 寵物 | `data/pets.json` |
| 顯示文字 | `data/strings/zh_TW.csv`（資料的 `name`、`desc` 用 `tools/sync_strings.gd` 同步過去） |

三個例子：

- **某隻怪的血量**：`data/monsters/ashen_marches.json`，找到那隻怪（例如 `"name": "灰燼屍鬼"`），改 `max_hp`。
- **某張卡加 STR**：`data/cards/ashen_marches.json`，找到 `card_<怪物 ID>`，改 `effects` 裡 `"stat": "str"` 那筆的 `value`。
- **某個素質的加成**（1 點 STR 加多少 ATK 這類）：`data/stats/attributes.json` 的 `attribute_formulas`（算式字串，寫法見 `data/README.md`「算式」）。

## 3D 模型與其他素材

- 下載或生成的圖、模型、影音原始檔一律放環境變數 `EG_ART_SOURCE` 指的目錄（現在是 `D:\game_assets`），不放進專案；專案的 `art_source/` 只留提示詞與積分帳。目錄與流程見 `docs/design/08-asset-pipeline.md` 第 7 節。
- 外部素材都要登記在 `assets/LICENSES.csv`。

## 目錄

| 目錄 | 內容 |
| --- | --- |
| `core/` | 純邏輯（不依賴場景樹，可以 headless 測試）：公式、數值、存檔、天賦、裝備 |
| `game/` | 戰鬥場景、怪群、技能、主城 |
| `ui/` | 介面 |
| `meta/` | 局外養成（行商、鐵匠、史官、寵物） |
| `autoload/` | 全域單例（`GameData` 等） |
| `data/` | 所有數值與顯示文字 |
| `tests/` | 單元、整合測試與規範閘門 |
| `autotest/` | 會開視窗的情境測試（截圖驗證用） |
| `tools/` | 腳本（測試、檢查、情境、Blender 批次、`sync_strings`） |
| `docs/` | 規格、規劃、狀態、報告 |
