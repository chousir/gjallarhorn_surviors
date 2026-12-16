# Core Scene Pipeline（3D 遊戲場景建立主幹管線規範 v1.0）

> **狀態**：`v1.0_draft`（2026-12-09 依 `docs/plans/phase-07-scene-pipeline.md` 建立；首張試驗地圖「灰燼邊疆」跑通全部 6 道審查閘門後升級為 `active`）。
> **定位**：與同目錄 [scene_design.schema.json](scene_design.schema.json) 及 [Scene_QA.json](Scene_QA.json) 共同構成完整場景閉環（對應 `08-asset-pipeline.md` **P6** 與 `phase-07-pipeline-replan.md` **Pipeline B**），並直接串接 [Core_Prop_Pipeline.md](../prop/Core_Prop_Pipeline.md)（**P2 / Pipeline C**）。

---

## 1. 核心原則：單一真相與一致傳遞

整張地圖的**唯一資料源**為 `recipes/scenes/<map_id>.json`（符合 [scene_design.schema.json](scene_design.schema.json)）：

| 一致性維度 | 落實方式 |
| --- | --- |
| **設計 ↔ 灰盒** | Blender 腳本直接讀設計 JSON 生成地形網格、障礙物方塊／圓柱、水坑與固定機位，不手擺偏離座標。 |
| **灰盒 ↔ 參考圖** | 參考圖以灰盒固定機位畫面當底圖疊畫（img2img），再以通過的「風格錨點圖」鎖定跨區材質與光影。 |
| **參考圖 ↔ 物件** | 物件設定圖以通過的區域參考圖作為輸入生成；每份物件配方記錄對應參考圖與提示詞檔。 |
| **物件 ↔ 邏輯碰撞** | 物件配方的 `logic_footprint` 與尺寸區間直接來自設計 JSON 的 `obstacle_kinds`；障礙物走物件管線必帶 `aligns_logic_footprint` 標籤且**嚴禁 `-col` 碰撞體**。 |
| **成品 ↔ 參考圖** | Godot 獨立預覽場景讀同一份設計 JSON 擺放 GLB（裝飾走 `MultiMeshInstance3D` 關投影），用同一組機位輸出「灰盒｜參考圖｜成品」三欄對照。 |

---

## 2. 端對端流程（S0～S7 ＋ G1～G6 審查閘門）

```mermaid
flowchart TD
    S0["S0 素材摘要：story.md、6I 規則、既有怪物與機制"] --> S1["S1 地圖設計：設計 JSON + 散佈展開 + 自動檢查 + 俯視標註圖"]
    S1 --> G1{"G1 使用者審配置"}
    G1 -- 退回 --> S1
    G1 -- 通過 --> S2["S2 灰盒 3D：Blender 依設計 JSON 建地形與分類方塊，固定機位算繪"]
    S2 --> S3["S3 參考圖：風格定調選 1 錨點 → 各區以灰盒疊畫"]
    S3 --> G2{"G2 使用者審風格與各區參考圖"}
    G2 -- 退回 --> S3
    G2 -- 通過 --> S4["S4 物件設定圖（多變體並排）+ 地表材質樣本 + scene_bible"]
    S4 --> G3{"G3 使用者審物件設定圖"}
    G3 -- 退回 --> S4
    G3 -- 通過 --> S5a["S5a 物件清單與來源分流（既有庫 / Blender / Tripo / CC0）+ 預算"]
    S5a --> G4{"G4 使用者審清單與積分／下載"}
    G4 -- 退回 --> S5a
    G4 -- 通過 --> S5b["S5b 物件生產：逐類走 pipelines/prop/（8 站 + 邏輯外框對齊）"]
    S5b --> G5{"G5 使用者審每批物件"}
    G5 -- 退回 --> S5b
    G5 -- 通過 --> S6["S6 組裝：獨立 Godot 預覽場景、光照、同機位三欄對照與粗量"]
    S6 --> G6{"G6 使用者審組裝結果"}
    G6 -- 退回 --> S6
    G6 -- 通過 --> S7["S7 交接：與 main 6I 對照表 + 正式地圖資料轉換規格"]
```

---

## 3. 各站輸入、輸出、工具與可重跑條件

| 站別 | 負責 | 輸入 | 執行工具／做法 | 主要產出 | 可單獨重跑條件 | 閘門 |
| --- | --- | --- | --- | --- | --- | --- |
| **S0 素材摘要** | AI | `story.md`（main 只讀）、`phase-06i-terrain-maps.md`、現有怪物與事件清單 | 盤點本圖地貌、危害、障礙物、探索機制與限制 | 寫入該圖 `.notes.md` 摘要章節 | 企劃更新時重跑 | — |
| **S1 地圖設計** | AI | S0 摘要、`scene_design.schema.json` | 編輯 `recipes/scenes/<map_id>.json` → `tools/scene/expand_scatter.py` → `tools/scene/validate_design.py` → `tools/scene/render_topdown.py` | 設計 JSON、`.notes.md`、`.artifacts/scene/<map_id>/validation.{json,md}`、`topdown.png` | 改任何規則、分區、種子或手擺點即可重跑；固定種子可逐位元重現 | **G1** |
| **S2 灰盒 3D** | AI | 通過 G1 的設計 JSON | `tools/blender/scene_greybox.py`（無頭 Eevee，SC-2 建立） | 地形灰盒 `.glb`、固定機位灰盒圖（俯視 1＋55° 各區×2 yaw＋低角度 2～3） | 調整機位或微調設計後可重跑 | 隨 S3 併審 |
| **S3 參考圖** | AI 生成／使用者審 | 灰盒圖、風格提示詞 | 內建生圖代理：先出 2 張風格定調（選 1 作錨點），再帶「錨點＋灰盒底圖」生成各區疊畫 | `art_source/prompts/maps/`（進版控）、`%EG_ART_SOURCE%/concept/maps/`（不進版控） | 單區退回時只重跑該區（帶同一張錨點圖） | **G2** |
| **S4 物件設定圖** | AI 生成／使用者審 | 通過 G2 的區域參考圖、設計 JSON `obstacle_kinds` | 帶對應區域參考圖生「單類多變體並排」設定圖＋地表材質樣本；編寫 `scene_bible.md` | 物件設定圖 6～8 張、地表材質樣本、`scene_bible.md` | 單類物件設定不符時只重出該類 | **G3** |
| **S5a 來源分流** | AI／使用者核准 | 設定圖、`scene_bible.md`、既有 72 件庫 | 盤點既有庫、分流至 `existing_library`／`blender_procedural`／`tripo_multiview`／`cc0`，估算 Tripo 積分與下載大小 | `recipes/props/*.json` 草稿、來源與預算總表 | 更改單件來源路線即可更新 | **G4** |
| **S5b 物件生產** | AI | 通過 G4 的物件配方與設定圖 | 逐類走 [Core_Prop_Pipeline.md](../prop/Core_Prop_Pipeline.md) 8 站（`normalize`→`conform_bake`→`export`→`qa_static`→`qa_godot`） | `assets/` GLB、每類 55°＋近拍＋邏輯外框驗收圖、`assets/LICENSES.csv` 登記 | 單件或單類物件失敗只重跑該物件 | **G5**（每批） |
| **S6 場景組裝** | AI | 通過 G5 的 GLB、CC0 地表材質、設計 JSON | 獨立預覽場景 `game/scene_preview/scene_preview.tscn` 依設計 JSON 載入地形與實例化物件；同機位截圖拼三欄對照 | 預覽場景、三欄對照圖（灰盒｜參考圖｜成品）、同屏面數／繪製呼叫粗量 | 調光照或替換單一物件可重跑截圖 | **G6** |
| **S7 交接規格** | AI | 通過 G6 的設計 JSON、物件清單、`main` 6I 規劃 | 產出與 `main` 6I.15／6I.16 的對照表及合併轉換規格 | `docs/reports/scene-handoff-<map_short>.md` | `main` 6I 格式調整時更新 | — |

---

## 4. 與物件管線（`pipelines/prop/`）的整合介面

設計 JSON 的 `obstacle_kinds.<kind>` 與物件配方 `recipes/props/<prop_id>.json` 透過下列欄位對接：

| 設計 JSON 欄位 | 物件配方對應欄位 | 規則 |
| --- | --- | --- |
| `obstacle_kinds.<kind>.prop_id` | `profile.prop_id` | 一對一或一對多變體（`<prop_id>_v01`…）。 |
| `shape: "cylinder", radius: [r0, r1], height: [h0, h1]` | `profile.logic_footprint: {"shape": "cylinder", "radius_m": ..., "height_m": ...}` | 障礙物主體輪廓須包覆或貼齊邏輯圓柱（誤差受 `QA_PROP_LOGIC_FOOTPRINT_OVERLAY` 檢核），上方樹冠可外擴但樹幹基座須對準。 |
| `shape: "box", size_min, size_max, height` | `profile.logic_footprint: {"shape": "box", "size_m": [L, W], "height_m": H}` | 殘牆／木柵模組長度與厚度須對齊邏輯方塊，確保玩家與怪物貼邊不穿模也不憑空卡空氣。 |
| 屬於 `obstacles`（`SOLID`）者 | `profile.tags` 必含 `"aligns_logic_footprint"` | **嚴禁任何 `-col`／`_col`／`UCX_` 碰撞節點**；原點固定 `bottom_center`（底面中心 `Z = 0`）。 |
| 屬於 `decor`（`collide: false`）者 | `profile.tags` 必含 `"use_multimesh"` | 走 `MultiMeshInstance3D` 實例化並關閉投影（`cast_shadow = Off`）。 |

---

## 5. 生圖與原創性硬規範

1. **禁止指名任何現有遊戲、影視作品、IP 或畫家**（對齊 `CLAUDE.md`／`AGENTS.md` 原創性界線與 `tools/gates/forbidden_names.txt`）。
2. 所有寫實北歐風格參考圖須標示「55° 俯視可讀性（可走地表與障礙物高對比）」、「無文字、無 UI、無浮水印」。
3. 提示詞檔存於 `art_source/prompts/maps/map<章>_<名稱>.md`（進版控）；生成的場景參考圖存於 `%EG_ART_SOURCE%/concept/maps/`，物件設定圖存於 `%EG_ART_SOURCE%/ref3d/prop/`、`env/`（不進版控）。
4. **先審再下一步**：G1～G6 任一閘門未獲使用者明確同意前，不得自動進入下一站；任何 Tripo 扣點與外部 CC0 下載須先在 G4 列出明細與檔案大小供確認。

---

## 6. 地形與散佈規範（對齊 `main` 6I）

- **座標系**：設計 JSON 採遊戲 XZ 平面（公尺）；俯視圖上方為 **`-Z`（北）**，與小地圖及鏡頭 `yaw = 0` 一致。
- **地形烘焙**：`tools/scene/terrain_preview.py` 實作 `valley`、`mound`、`basin`、`plateau` 的多項式近似烘焙（`smoothstep`、線性、`sqrt`），**僅供預覽與自動檢查**；正式遊戲邏輯一律以 `main` 6I 的 `TerrainField` 為準。
- **開闊與防卡規則**（`tools/scene/validate_design.py` 檢查）：
  - 可走區至少 **60%** 離最近障礙物 **≥ 4 m**。
  - 障礙物之間淨縫僅允許 **0 m**（同一團內重疊／相接，容差 `0.05 m`）或 **≥ 3 m**，杜絕卡怪窄縫。
  - 可走區（扣玩家半徑 `0.5 m`）僅有一個主連通區且含出生點；繞路比最大值 **≤ 1.8**。
  - 任一 `68 × 68 m` 視窗起伏 **≤ 3 m**、全圖起伏 **≤ 4 m**；無懸崖地圖全圖坡度 **≤ 0.5**。
  - 探索激勵：火盆候選點每區至少 1 個、兩兩 **≥ 32 m**、離出生點 **≥ 22 m**、周圍 **10 m** 淨空；並統計任一可走位置到最近地標／候選點的最遠距離（目標 `≤ 45 m`）與動態事件安全空地比例（半徑 `7.5 m`）。
