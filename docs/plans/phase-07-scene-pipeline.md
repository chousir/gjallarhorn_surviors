# 階段 7：3D 場景建立管線規劃書（P6 / Pipeline B）

> 2026-12-08 建立。2026-12-16 隨 `phase07-tripo` 併回 `main`。
> **現況**：只有 SC-0（管線骨架）做完。**SC-1 起都還沒開始，也沒有半成品；等階段 6I 的地形與兩張地圖定案後再做。** 進度記在 `docs/STATUS.md`，細節記在本檔第 7 節。
> **地圖的依據**：使用者 2026-12-14 的定稿地圖（第 4 節）。
> 參考來源：`story.md`、`docs/plans/phase-06i-terrain-maps.md`、`docs/reports/3d-terrain-evaluation.md`、`%EG_ART_SOURCE%/downloads/gemini_build_assets/`。

---

## 1. 目標與現況背景

1. `08-asset-pipeline.md` 的 **P6** 原本只有一列概述，`pipelines/` 下也沒有場景管線；SC-0 補上了規範、設計 JSON 的 schema 與工具。
2. 階段 6I 的地形系統（高度格、`data/world/terrain/*.json`、障礙物 `kind`、不規則水坑）還沒有實作，所以場景管線做到**地圖設計、灰盒、參考圖、物件生產（整合 `pipelines/prop/`）與獨立的 Godot 預覽場景**；轉成正式的地圖資料在 6I 完成之後。
3. 核心原則：**單一真相（設計 JSON）＋ 6 道人工審查閘門（G1～G6）**。地圖設計、3D 灰盒、參考圖底圖、物件邏輯外框與預覽組裝全由同一份設計 JSON 驅動；每張參考圖與每批物件都須經使用者檢視核准後才推進下一步。

---

## 2. 已拍板決策（2026-12-08）

| 編號 | 決策內容 |
| --- | --- |
| **PS-1** | 首張試驗地圖為**灰燼邊疆（`map_ashen_marches`）**：純開闊緩坡、無懸崖，且 `phase07-pilot` 已完成該圖 11 隻怪物模型。 |
| **PS-2** | 場景參考圖與物件設定圖由**內建生圖代理**生成，以灰盒截圖為底圖疊畫，保持物件位置與地貌和設計圖一致；每批產出須經使用者審核。 |
| **PS-3** | 古代石火盆（536 火山黑日）於設計圖標示 **10～12 個候選點**（每個場景區皆有），每局自候選點挑 6 座。**待使用者決定**（2026-12-16）：WP6O.3 已做成每局隨機取樣，定稿地圖也沒有標候選點，見 `phase-06i-terrain-maps.md` 第 10 節 A4。 |
| **PS-4** | 場景管線只做**設計資料、灰盒、參考圖、物件、獨立 Godot 場景預覽**；轉成正式地圖資料等 6I 完成後執行。 |
| **PS-5** | `story.md` 第五章 A2 場地互動物件（燃氣裂口、火藥桶、可破壞木箱）**本輪不納入**，僅做既有之機制、危害與障礙物。（2026-12-16：這些物件的玩法已在 WP6O.5～6O.7 做好，設計 JSON 要留空位給它們） |
| **PS-6** | 依 `story.md` 遠征簡介補入的「**埋灰麥田**」「**舊車轍路**」「**外圍帶**」**保留**，於設計說明中標註為企劃清單外的氛圍補充。 |
| **PS-7** | **已定案**（使用者 2026-12-14）：6I 的地圖重排與場景管線都以定稿地圖為準，不各做一份設計。對不上的規則列在 `phase-06i-terrain-maps.md` 第 10 節。 |
| **PS-8** | SC-0 與 SC-1 分開執行；一次對話僅執行一個工作包。 |
| **PS-9** | 場景工作原本在獨立的 worktree `phase07-scene` 進行，和角色、怪物平行；2026-12-16 已併回 `main`，之後照一般工作包的流程做。 |

---

## 3. 技術選型（上網查證與專案架構對齊）

| 業界／Godot 4 主流做法 | 採用 | 理由 |
| --- | --- | --- |
| 2D 俯視配置圖 → 3D 灰盒 → 確認玩法空間再做美術 | **採用**（S1、S2） | 倖存者類強調溜怪空間與探索節奏，先鎖幾何配置避免「好看但卡怪」。 |
| 灰盒截圖上做 AI 疊畫（img2img）定調，再依疊畫拆解資產與材質 | **採用**（S3） | 底圖源自灰盒，透視、比例與物件相對位置和可玩幾何一致。 |
| 風格錨點圖跨張輸入 ＋ 單類物件設定圖（多變體並排） | **採用**（S3、S4） | 維持跨視角材質與色調一致，並提供物件建模的直接造型依據。 |
| Terrain3D（GDExtension clipmap 地形） | **不採用** | `main` 6I 已定高度由邏輯端 `TerrainField` 從 JSON 烘焙；Terrain3D 會形成第二份高度真相且無法 headless 跑邏輯（評估報告 §3.1）。 |
| ProtonScatter（執行期節點散佈） | **不採用** | 6I.14 已定離線固定種子散佈、結果寫回資料；本管線用 `tools/scene/expand_scatter.py` 實作同等規則。 |
| Blender Geometry Nodes 做枯木／岩石變體、glTF 匯出 | **採用**（S5） | 沿用 `pipelines/prop/` 的 `blender_procedural`，0 積分且可重做。 |
| 大量小裝飾用 `MultiMeshInstance3D` 並關閉投影 | **採用**（S6） | 對齊 `05-art-direction.md` §5 效能預算。 |
| glTF `-col` 自動匯入碰撞 | **禁止** | 碰撞由 `ArenaMap` 邏輯統一管理，物件管線亦禁止 `-col`。 |

---

## 4. 灰燼邊疆的設計依據（S1 出發點）

- **定稿地圖**（使用者 2026-12-14）：圖在 `%EG_ART_SOURCE%/concept/maps/`（`map_ashen_marches_map_v1.jpeg` 與 8 張 55° 場景圖），分區、物件座標與尺寸在 `art_source/prompts/maps/map01_ashen_marches.md`。原本的分區草案（Z0～Z5 與外圍帶）作廢。
- **規則**：範圍、坡度、障礙物間距、水坑的數量與大小照 `phase-06i-terrain-maps.md` 的 WP6I.15、6I.16；和定稿地圖對不上的在該檔第 10 節，使用者決定之前不要寫進設計 JSON。
- **固定條件**：出生點 `(0, 0)`；55° 戰鬥鏡頭的邏輯視野 48 × 28 公尺；玩家移速 5 公尺／秒。

---

## 5. 工作包總表與審查閘門

SC-1～SC-8 的前置條件是階段 6I 完成（`TerrainField`、地圖資料格式、兩張圖的灰盒）。完整 8 站作業規範見 [Core_Scene_Pipeline.md](../../pipelines/scene/Core_Scene_Pipeline.md)，檢查點見 [Scene_QA.json](../../pipelines/scene/Scene_QA.json)。

| 工作包 | 內容 | 主要產出 | 審查閘門 | 狀態 |
| --- | --- | --- | --- | --- |
| **SC-0** | 管線骨架：文件、設計 JSON schema、工具鏈、單元測試、最小樣本、專案 skill | `pipelines/scene/*`、`tools/scene/*`、`recipes/scenes/_sample_min.json`、`.claude/skills/scene-pipeline/SKILL.md` | — | 已完成 |
| **SC-1** | 灰燼邊疆地圖設計 v1：照定稿地圖寫設計 JSON、散佈、自動檢查、俯視標註圖與設計說明 | `recipes/scenes/map_ashen_marches.json`、`.notes.md`、`topdown.png`、`validation.md` | **G1 配置審查** | 等 6I 定案 |
| **SC-2** | 灰盒 3D 與機位：Blender 依設計 JSON 建地形與分類著色方塊，固定機位算繪 | `tools/blender/scene_greybox.py`、俯視＋55° 各區×2 yaw＋低角度灰盒圖 | 隨 SC-3 併看 | 等 6I 定案 |
| **SC-3** | 風格定調與各區參考圖：灰燼邊疆的 8 張場景圖已在 2026-12-14 由使用者生成並歸檔，這裡核對和灰盒的位置是否一致，只補缺的 | `art_source/prompts/maps/map01_ashen_marches.md`、`%EG_ART_SOURCE%/concept/maps/ashen_scene_*` | **G2 參考圖審查** | 等 6I 定案 |
| **SC-4** | 物件設定圖與地表材質樣本：每類物件多變體設定圖、`scene_bible` | 6～8 張物件設定圖、地表樣本、`scene_bible.md` | **G3 設定圖審查** | 等 6I 定案 |
| **SC-5** | 物件清單與來源分流：既有 72 件盤點／Blender／Tripo／CC0，含積分與下載清單 | `recipes/props/*.json` 草稿、分流與預算清單 | **G4 清單與積分確認** | 等 6I 定案 |
| **SC-6.x** | 物件生產（每類一包）：走 `pipelines/prop/` 8 站，確認外框對齊邏輯尺寸 | `assets/` GLB、每批五合一／55° 驗收圖 | **G5 每批物件審查** | 等 6I 定案 |
| **SC-7** | 獨立預覽場景組裝、光照基準、同機位三欄對照（灰盒｜參考圖｜成品）與效能粗量 | `game/scene_preview/scene_preview.tscn`、對照圖、粗量報告 | **G6 組裝審查** | 等 6I 定案 |
| **SC-8** | 交接：和 6I 灰盒地圖資料的差異表；轉正式地圖資料之轉換規格 | `docs/reports/scene-handoff-ashen.md` | — | 等 6I 定案 |

### 6 道人工審查閘門（未核准不往下做）

- **G1（配置）**：俯視標註圖、自動檢查報告、設計說明（分區合理性、開闊度、探索點分布、是否調整補入項目）。
- **G2（參考圖）**：先審 2 張風格定調選 1 張作風格錨點；再審全部區域疊畫圖，確認地貌與物件位置貼合灰盒。
- **G3（物件設定圖）**：各類物件設定圖（多變體並排）、地表材質樣本、`scene_bible` 尺寸與配色表。
- **G4（清單與花費）**：確認每類物件來源（既有庫／Blender／Tripo／CC0）、Tripo 積分估算、CC0 下載用途與大小。
- **G5（每批物件）**：每類物件做完後看 55° 俯視＋近拍＋邏輯外框疊圖，通過才進入下一批或組裝。
- **G6（組裝成品）**：看灰盒／參考圖／Godot 成品三欄對照圖、光照與可讀性、面數與繪製呼叫粗量（註：`stress_600` 要等轉成正式地圖資料後才驗證）。

---

## 6. 驗收與範圍提醒

- SC-0 不生圖、不呼叫 Tripo、不下載外部檔案。
- 場景設計 schema 存於 `pipelines/scene/scene_design.schema.json`，**不放入 `docs/schema/`**（該目錄專供遊戲資料檔使用，受 `test_gate_schema` 與 `gen_balance_guide.gd` 管理）。
- 預覽用的 Python 高度烘焙（`tools/scene/terrain_preview.py`）為 6I `TerrainField` 的近似實作；6I 完成後一律以 `TerrainField` 為準重算地形網格與貼地高度。

---

## 7. 實作紀錄

### SC-0（2026-12-09）

- 開設 worktree `.claude/worktrees/phase07-scene`（分支 `phase07-scene`，起點 `60ad0d1`）。
- 建立管線文件與 schema：`docs/plans/phase-07-scene-pipeline.md`、`pipelines/scene/Core_Scene_Pipeline.md`、`pipelines/scene/Scene_QA.json`、`pipelines/scene/scene_design.schema.json`、`.claude/skills/scene-pipeline/SKILL.md`；更新 `docs/plans/phase-07-pipeline-replan.md` §4.2 與 `docs/design/08-asset-pipeline.md` §2。
- 建立場景工具組 `tools/scene/`：`scene_geom.py`、`terrain_preview.py`、`expand_scatter.py`、`validate_design.py`、`render_topdown.py`、`test_scene_tools.py`，以及最小樣本 `recipes/scenes/_sample_min.json`。
- 驗證結果（2026-12-09）：
  - `python tools/scene/test_scene_tools.py`：6/6 通過。
  - `python tools/pipeline/test_pipeline.py`：8/8 通過。
  - 最小樣本 `recipes/scenes/_sample_min.json` 端到端：`expand_scatter`（18 個障礙物）→ `validate_design`（通過 20、失敗 0、注意 1）→ `render_topdown`（1280×904）→ `terrain_preview`（-1.05～1.20 m、最大坡度 0.379），離開碼全為 0；目檢俯視圖發現微軟正黑體缺 `−`/`≥`/`≤` 字元與右側圖例過長切邊，已修正並重畫驗證。
  - 違規樣本實測（窄縫 1.5 m、火盆候選點間距 < 32 m）：`validate_design.py` 正確攔截（失敗 2 項、離開碼 1）。
  - 專案檢查：`gdformat --check .`（372 files unchanged）、`gdlint .`（0 problems）、Godot `--quit`（0 errors）、完整 GUT 測試 104 支腳本／964 測試／69,443 斷言全數通過（含 `tests/gates/` 47/47；新 worktree 已補建 `_reference/.gdignore` 與 `.artifacts/.gdignore`）。
  - 未驗證：`tools/check.ps1` 直接執行受限於系統 PowerShell 腳本執行原則，改以逐項執行同等的 Godot／gdformat／gdlint／GUT 步驟驗證。

### 併回 main（2026-12-16）

- 隨 `phase07-tripo` 合併，沒有 SC-1 以後的產出（`docs/reports/phase07-merge.md`）。
- 提示詞與場景參考圖的位置對齊 2026-12-14 的歸檔：提示詞 `art_source/prompts/maps/`，場景圖 `%EG_ART_SOURCE%/concept/maps/`，物件三視圖 `%EG_ART_SOURCE%/ref3d/prop/`、`env/`。
- 改過的檔：本檔、`Core_Scene_Pipeline.md`、`Scene_QA.json`、專案 skill；工具沒有改。
