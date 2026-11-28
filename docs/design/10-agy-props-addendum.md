# 10 AGY 物件管線：遊戲版增補（v3.0）

> 2026-11-28 建立（D-19，使用者 2026-11-27 決定）。
> - 外部 AGY 工作區（使用者的 Antigravity + Gemini 建模代理，專案外）的 `PIPELINE_PROPS_ARCH.md` 目前是 **v2.1**。
> - **遊戲版 v3.0 = v2.1 + 本增補**；兩者衝突時以本增補為準。
> - 本檔由使用者複製到 AGY 的工作區；專案不修改外部的檔案。
> - 管線的整體在 `08-asset-pipeline.md` 第 2.2 節，面數與貼圖預算在 `05-art-direction.md` 第 5 節。

## 1. 分工

| 誰 | 做什麼 |
| --- | --- |
| AGY | 依每件的 `spec_packet.json` 做**高細節源檔**：形狀、比例、材質、貼圖。照 v2.1 的建模與驗收流程（Cycles + AgX 渲染、VLM 自檢）。**不必降面、不必合併材質** |
| 專案（Claude Code） | 寫 `spec_packet.json` → 收件體檢 → 降面到 LOD0 → 烘焙成單一材質 ORM → Godot 匯入與實機驗收（55° 戰鬥鏡頭與近拍） |
| 使用者 | 把 spec_packet 交給 AGY、把交件放到指定資料夾、看實機截圖決定好不好看 |

為什麼這樣分：v2.1 有三點不符合遊戲預算——面數（小道具 3k～18k、英雄武器 15k～75k、建築 20k～120k）、每個部件各自的材質、分開的 Roughness／Metallic 貼圖。改由專案的腳本統一轉換，AGY 不必為了遊戲改它的流程，使用者已經生成的 70 件也能走同一條。

## 2. `spec_packet.json`（每件一份，由專案產生）

| 欄位 | 內容 | 例 |
| --- | --- | --- |
| `spec_version` | 固定 `"3.0"` | `"3.0"` |
| `asset_id` | `02-naming.md` 的英文 ID | `weapon_broadsword_01` |
| `tier` | `A`（完整寫實）或 `B`（輕量寫實），見 `08-asset-pipeline.md` 2.2 | `"A"` |
| `category` | `weapon`、`shield`、`chest`、`monument`、`building`、`brazier`、`banner`、`cart`、`support`、`furnace`、`drop`… | `"weapon"` |
| `brief` | 外觀描述（英文提示詞；**不得指名任何現有遊戲、作品或畫家**） | |
| `reference_images` | 參考圖的檔名（可以沒有） | |
| `dimensions_m` | 公制包圍盒 `[x, y, z]`（Blender 座標、Z 朝上），誤差 ≤ 2% | `[0.12, 0.05, 1.05]` |
| `origin_rule` | `grip_center` 或 `bottom_center`（第 5 節） | `"grip_center"` |
| `logic_footprint` | 遊戲邏輯的碰撞形狀，模型的底面要配合它（邏輯不配合模型） | `{"circle_r": 0.6}` |
| `lod0_tris` | 專案降面後的目標（參考用；AGY 的源檔不受這個限制） | `[3500, 6000]` |
| `texture_px` | 專案烘焙後的貼圖尺寸 | `2048` |
| `special_material` | 允許的特殊材質：`mat_crystal_emissive` 或 `mat_glass_liquid`，最多一種；沒有就是 `null` | `"mat_crystal_emissive"` |
| `emissive` | 發光的顏色與強度（有發光才寫） | `{"color": "#7fd4ff", "strength": 4}` |
| `readability` | 55° 俯視的要求：剪影、發光、顏色對比 | `"blade silhouette reads at 50 px/m"` |
| `variants` | 要做的變體（換色、階級）；可以交給專案做 | `["tier_rare", "tier_epic"]` |
| `deliver_to` | 交件資料夾 | `art_source/downloads/gemini_build_assets/<序號>_<asset_id>/` |

## 3. 交件內容

每件一個資料夾：`art_source/downloads/gemini_build_assets/<序號>_<asset_id>/`，和既有的 70 件同一處。

| 檔案 | 必要 | 說明 |
| --- | --- | --- |
| `<asset_id>.glb` | 是 | 高細節源檔，含貼圖 |
| `<asset_id>.blend` | 否 | 原始場景；專案優先用 `.glb`，不執行 `.blend` 裡的腳本 |
| `asset_manifest.json` | 是 | 第 7 節的欄位 |
| `preview_front.png`、`preview_55.png` | 是 | Cycles + AgX 渲染、中性灰背景：一張正面 3/4 視角、一張俯角 55° 的遠景（給 VLM 自檢可讀性） |
| `來源.txt` | 是 | 生成工具與日期（授權登記用） |

## 4. 幾何規則

- 單位是公尺，尺寸照 `dimensions_m`；套用所有變換（位置、旋轉、縮放）後再匯出。
- Blender 裡 Z 朝上、正面朝 −Y；glTF 匯出用預設的 +Y 朝上。
- 部件可以分開（物件名稱有意義），不必合併。
- 法線方向正確，沒有翻面。
- 源檔面數不設上限，但超過 30 萬面請先告知（專案的 Blender 背景處理會變慢）。
- 不要有隱藏的物件、殘留的修改器預覽、重疊的重複網格。

## 5. 原點與方向

| 類別 | 原點 | 方向 |
| --- | --- | --- |
| 武器 | `grip_center`：握把中心 | 刀刃或杖頭朝 +Z |
| 盾 | `grip_center`：背面握把的中心 | 盾面朝 −Y |
| 道具、建築、紀念碑、掉落物 | `bottom_center`：底面中心，貼地 | 正面朝 −Y |

武器的長度以 1.75 m 的角色為準（v2.1 的公制標準不變）。

## 6. 材質與貼圖

- 源檔的材質數不限（專案會烘焙成單一材質）。
- 貼圖是 PBR：BaseColor、Roughness、Metallic、Normal（OpenGL，+Y）。
- **BaseColor 裡不能有烘進去的光影**（不畫亮面、陰影、AO），由遊戲的光源照亮。
- **特殊材質一律用固定名稱**：發光水晶 `mat_crystal_emissive`、玻璃與液體 `mat_glass_liquid`。專案烘焙時保留這兩種，改套統一的 Godot shader。
  - v2.1 的 `__SKIP_BAKE__` 後綴（既有的 10 件）由專案對應成這兩個名稱。新件請直接用新名稱。

## 7. `asset_manifest.json` 必要欄位

`asset_id`、`spec_version`、`spec_packet`（交件時讀的那份的完整內容）、`origin_rule`、`bounds_m`、`tris_total`、`parts`（各部件的名稱與材質）、`special_materials`、`textures`（檔名與尺寸）、`render_engine`（`cycles`）、`view_transform`（`AgX`）、`created_at`。

既有的 70 件有兩種格式（3 件舊、67 件新），專案收件時不依賴 manifest 的數字，一律量 `.glb` 本身。

## 8. 禁止

- 碰撞物件（名稱有 `-col`、`_col`、`UCX_` 的）、燈光、攝影機、空物件。
- 浮水印、文字、商標。
- 模仿任何現有遊戲、作品的設計；提示詞不得指名現有遊戲、作品或畫家。

## 9. 專案的收件體檢（給 AGY 參考）

專案的 `tools/asset_check/` 會檢查以下項目，不通過時專案自己修或退件：

- 公制包圍盒誤差 ≤ 2%。
- 原點規則。
- 特殊材質的名稱與數量。
- 貼圖齊全、法線是 OpenGL。
- 沒有第 8 節禁止的物件。
- 降面與烘焙之後的面數、貼圖尺寸，以及 Godot 匯入之後的實機截圖。

## 10. 修訂紀錄

| 日期 | 內容 |
| --- | --- |
| 2026-11-28 | 建立（v3.0 = v2.1 + 本增補） |
