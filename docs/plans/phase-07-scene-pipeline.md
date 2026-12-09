# 階段 7：3D 場景建立管線規劃書（P6 / Pipeline B）

> 2026-12-08 建立。工作分支：`phase07-scene`（worktree `.claude/worktrees/phase07-scene`，從 `phase07-pilot` 的 `60ad0d1` 開出）。
> **隔離原則**：不動 `main` 分支任何檔案，也不改 `phase07-scene` 的 `docs/STATUS.md`（避免日後合併與 `main` 衝突）；場景管線進度一律記錄在本檔第 7 節「實作紀錄」。
> 只讀參考來源（位於 `main` 工作目錄）：`story.md`、`docs/plans/phase-06i-terrain-maps.md`、`docs/reports/3d-terrain-evaluation.md`、`art_source/downloads/gemini_build_assets/`。

---

## 1. 目標與現況背景

1. 原 `08-asset-pipeline.md` 的 **P6** 只有一列概述，`pipelines/` 下缺少 `scene/` 管線，且 `phase-07-pipeline-replan.md` §4.2 原把場景藍圖移出 `phase07-pilot`。
2. `main` 的地形系統（階段 6I：高度格、`data/world/terrain/*.json`、障礙物 `kind`、不規則水坑）尚未實作；因此本分支只做到**地圖設計、灰盒、參考圖、物件生產（整合 `pipelines/prop/`）與獨立的 Godot 預覽場景**，轉為正式遊戲地圖資料留待 6I 合併後處理。
3. 核心原則：**單一真相（設計 JSON）＋ 6 道人工審查閘門（G1～G6）**。地圖設計、3D 灰盒、參考圖底圖、物件邏輯外框與預覽組裝全由同一份設計 JSON 驅動；每張參考圖與每批物件都須經使用者檢視核准後才推進下一步。

---

## 2. 已拍板決策（2026-12-08）

| 編號 | 決策內容 |
| --- | --- |
| **PS-1** | 首張試驗地圖為**灰燼邊疆（`map_ashen_marches`）**：純開闊緩坡、無懸崖，且 `phase07-pilot` 已完成該圖 11 隻怪物模型。 |
| **PS-2** | 場景參考圖與物件設定圖由**內建生圖代理**生成，以灰盒截圖為底圖疊畫，保持物件位置與地貌和設計圖一致；每批產出須經使用者審核。 |
| **PS-3** | 古代石火盆（536 火山黑日）於設計圖標示 **10～12 個候選點**（每個場景區皆有），每局自候選點挑 6 座；相關程式改動於合併回 `main` 後再實作。 |
| **PS-4** | 本分支僅做**設計資料、灰盒、參考圖、物件、獨立 Godot 場景預覽**；轉成正式地圖資料待 `main` 完成 6I 合併後執行。 |
| **PS-5** | `story.md` 第五章 A2 場地互動物件（燃氣裂口、火藥桶、可破壞木箱）**本輪不納入**，僅做既有之機制、危害與障礙物。 |
| **PS-6** | 依 `story.md` 遠征簡介補入的「**埋灰麥田**」「**舊車轍路**」「**外圍帶**」**保留**，於設計說明中標註為企劃清單外的氛圍補充。 |
| **PS-7** | 與 `main` 6I（WP6I.15／6I.16 灰燼邊疆重排）的重疊處：**先於本分支產出設計，由使用者檢視後再決定採用哪一份**；SC-8 產出兩者對照表。 |
| **PS-8** | SC-0 與 SC-1 分開執行；一次對話僅執行一個工作包。 |
| **PS-9** | 開設獨立 worktree `phase07-scene`，讓場景工作可與角色／怪物平行進行，且不拖慢 `phase07-pilot` 合併回 `main` 的時程。 |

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

## 4. 灰燼邊疆設計方向（S1 出發點）

- **既有條件**：地圖範圍 180 × 180 m（−90～90）、出生點 `(0, 0)`；55° 戰鬥邏輯視野 `48 × 28 m`；玩家移速 `5 m/s`。
- **地形**：純開闊焦土緩坡（無懸崖，坡度 `≤ 0.5`），含一條貫穿淺谷（深約 1 m）、2～3 座焦土丘、2～3 個窪地。
- **障礙與危害**：`SOLID` 障礙物 180～240 個（焦黑枯木群、半塌農舍石牆、燒焦木柵、零星碎石、殘破路標）；灰泥水坑 14～20 個（含 3～5 個 60～200 m² 不規則大坑置於窪地）；火山灰霧僅標示常發區提示。
- **分區草案**：
  - `Z0` 出生十字路口（中央）：殘破路標、舊車轍路、半徑 ≥ 20 m 淨空。
  - `Z1` 埋灰麥田（北）：最開闊溜怪區、斷續低矮木柵（PS-6 保留）。
  - `Z2` 半塌農舍聚落（西北）：4～6 棟殘牆（L 形、缺口 ≥ 5 m）、燒焦木柵。
  - `Z3` 焦木林帶（東，沿淺谷兩側）：枯木成團（團內重疊或間距 ≥ 3 m）。
  - `Z4` 灰泥窪地（南）：窪地、大灰泥水坑、少量岩石，霧常發區。
  - `Z5` 焦土丘陵（西南）：焦土丘、岩石露頭、古墓碑或符文石。
  - **外圍帶**（邊界外）：較密枯木林與灰燼沙丘輪廓（純外觀，PS-6 保留）。

---

## 5. 工作包總表與審查閘門

完整 8 站作業規範見 [Core_Scene_Pipeline.md](../../pipelines/scene/Core_Scene_Pipeline.md)，檢查點見 [Scene_QA.json](../../pipelines/scene/Scene_QA.json)。

| 工作包 | 內容 | 主要產出 | 審查閘門 | 狀態 |
| --- | --- | --- | --- | --- |
| **SC-0** | 管線骨架：文件、設計 JSON schema、工具鏈、單元測試、最小樣本、專案 skill | `pipelines/scene/*`、`tools/scene/*`、`recipes/scenes/_sample_min.json`、`.claude/skills/scene-pipeline/SKILL.md` | — | 已完成 |
| **SC-1** | 灰燼邊疆地圖設計 v1：寫設計 JSON、散佈、自動檢查、俯視標註圖與設計說明 | `recipes/scenes/map_ashen_marches.json`、`.notes.md`、`topdown.png`、`validation.md` | **G1 配置審查** | 待做 |
| **SC-2** | 灰盒 3D 與機位：Blender 依設計 JSON 建地形與分類著色方塊，固定機位算繪 | `tools/blender/scene_greybox.py`、俯視＋55° 各區×2 yaw＋低角度灰盒圖 | 隨 SC-3 併看 | 待做 |
| **SC-3** | 風格定調與各區參考圖：2 張風格定調（選 1 作錨點）→ 各區疊畫 6～8 張 | `art_source/prompts/scenes/map01_ashen_marches.md`、`art_source/ref3d/scenes/map_ashen_marches/` | **G2 參考圖審查** | 待做 |
| **SC-4** | 物件設定圖與地表材質樣本：每類物件多變體設定圖、`scene_bible` | 6～8 張物件設定圖、地表樣本、`scene_bible.md` | **G3 設定圖審查** | 待做 |
| **SC-5** | 物件清單與來源分流：既有 72 件盤點／Blender／Tripo／CC0，含積分與下載清單 | `recipes/props/*.json` 草稿、分流與預算清單 | **G4 清單與積分確認** | 待做 |
| **SC-6.x** | 物件生產（每類一包）：走 `pipelines/prop/` 8 站，確認外框對齊邏輯尺寸 | `assets/` GLB、每批五合一／55° 驗收圖 | **G5 每批物件審查** | 待做 |
| **SC-7** | 獨立預覽場景組裝、光照基準、同機位三欄對照（灰盒｜參考圖｜成品）與效能粗量 | `game/scene_preview/scene_preview.tscn`、對照圖、粗量報告 | **G6 組裝審查** | 待做 |
| **SC-8** | 交接與對照：本分支設計 vs. `main` 6I.15／6I.16 對照表；轉正式地圖資料之轉換規格 | `docs/reports/scene-handoff-ashen.md` | — | 待做 |

### 6 道人工審查閘門（未核准不往下做）

- **G1（配置）**：俯視標註圖、自動檢查報告、設計說明（分區合理性、開闊度、探索點分布、是否調整補入項目）。
- **G2（參考圖）**：先審 2 張風格定調選 1 張作風格錨點；再審全部區域疊畫圖，確認地貌與物件位置貼合灰盒。
- **G3（物件設定圖）**：各類物件設定圖（多變體並排）、地表材質樣本、`scene_bible` 尺寸與配色表。
- **G4（清單與花費）**：確認每類物件來源（既有庫／Blender／Tripo／CC0）、Tripo 積分估算、CC0 下載用途與大小。
- **G5（每批物件）**：每類物件做完後看 55° 俯視＋近拍＋邏輯外框疊圖，通過才進入下一批或組裝。
- **G6（組裝成品）**：看灰盒／參考圖／Godot 成品三欄對照圖、光照與可讀性、面數與繪製呼叫粗量（註：`stress_600` 須待合併進正式地圖後才驗證）。

---

## 6. 驗收與範圍提醒

- SC-0 不生圖、不呼叫 Tripo、不下載外部檔案。
- 場景設計 schema 存於 `pipelines/scene/scene_design.schema.json`，**不放入 `docs/schema/`**（該目錄專供遊戲資料檔使用，受 `test_gate_schema` 與 `gen_balance_guide.gd` 管理）。
- 預覽用的 Python 高度烘焙（`tools/scene/terrain_preview.py`）為 6I `TerrainField` 的近似實作；合併回 `main` 後一律以 `TerrainField` 為準重算地形網格與貼地高度。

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
