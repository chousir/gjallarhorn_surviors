# 10 AGY 物件管線：遊戲版增補（v3.1）

> 2026-11-28 建立（D-19，使用者 2026-11-27 決定）。
> - 外部 AGY 工作區（使用者的 Antigravity + Gemini 建模代理，專案外）的 `PIPELINE_PROPS_ARCH.md` 目前是 **v2.1**。
> - **遊戲版 v3.1 = v2.1 + 本增補**；兩者衝突時以本增補為準（2026-12-08 由 v3.0 升版，改了什麼見第 10 節）。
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
| `spec_version` | 固定 `"3.1"`（v3.0 時發出的 spec_packet 照舊有效） | `"3.1"` |
| `asset_id` | `02-naming.md` 的英文 ID | `weapon_broadsword_01` |
| `tier` | `A`（完整寫實）或 `B`（輕量寫實），見 `08-asset-pipeline.md` 2.2 | `"A"` |
| `category` | `weapon`、`shield`、`chest`、`monument`、`building`、`brazier`、`banner`、`cart`、`support`、`furnace`、`drop`、`drop_gear`、`drop_card`、`interactable`、`breakable`、`portal`、`crown`…（後 6 種見第 11 節） | `"weapon"` |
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
| `variants` | 要做的變體（換色、階級、狀態）；可以交給專案做 | `["tier_rare", "tier_epic"]`、`["intact", "spent"]` |
| `deliver_to` | 交件資料夾 | `%EG_ART_SOURCE%/downloads/gemini_build_assets/<序號>_<asset_id>/` |

## 3. 交件內容

每件一個資料夾：`%EG_ART_SOURCE%/downloads/gemini_build_assets/<序號>_<asset_id>/`，和既有的 70 件同一處（`EG_ART_SOURCE` 是使用者電腦的環境變數，現在指 `D:\game_assets`；不要把交件放進專案資料夾）。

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
| 道具、建築、紀念碑、掉落物、互動物件、傳送門 | `bottom_center`：底面中心，貼地 | 正面朝 −Y |
| 火冠 | `bottom_center`：冠底的中心（專案把它放在菁英的頭頂） | 正面朝 −Y |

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
| 2026-12-08 | v3.1：遊戲的武器只剩單手劍、雙手劍、法杖，法杖可以配盾；角色改成固定職業套裝，身體防具不做模型；新增掉落模型（9 種裝備＋1 張卡片）、場地互動物件、可破壞物、傳送門、火冠（第 11 節）；`category` 與原點表跟著加 |

## 11. 2026-12-08 起的物件清單與規則（v3.1）

遊戲的企劃在 2026-12-08 重新定案。和 AGY 有關的只有下面幾項；名稱、尺寸、ID 一律以專案發出的 `spec_packet.json` 為準。

### 11.1 武器、盾、角色外觀

- 武器只做**單手劍、雙手劍、法杖**三類；長矛、符文書已經移除，不再發件。
- 盾牌劍士與魔法師都能拿（法杖可以配盾），盾的造型不必只配劍。
- 角色穿固定的職業服裝，換護甲、下衣、鞋子不改外觀，所以**不做身體防具的模型**。角色身上會換模型的只有武器、盾、頭飾（之後才做）與頭髮。
- 5 套主線裝備的主題用在武器、盾、頭飾的模型與 2D 圖示；里程碑 A 只有第 1 套（灰燼遠征套組）。

### 11.2 掉落模型（`drop_gear`、`drop_card`）

- 裝備 9 種，每種一個共用模型，不分階級與套組：單手劍、雙手劍、法杖、盾、頭飾、上衣、下衣、鞋子、飾品。卡片 1 個模型。
- 躺在地上的姿勢，`bottom_center` 貼地；55° 俯視下 20～40 像素也要分得出是哪一種（剪影優先）。
- **品質光由遊戲的 shader 加**（裝備依品質發白、綠、藍、紫、橘光，卡片固定橘光）：模型本身不要做發光，也不要做成某個品質的配色；BaseColor 用中性的金屬、皮革、布料色。

### 11.3 場地互動物件（`interactable`、`breakable`）

地圖 1～2 的物件（`story.md` 第五章 A2；專案發件時附上中文名與英文提示詞）：

| 地圖 | 戰術機關（`interactable`） | 可破壞物（`breakable`） |
| --- | --- | --- |
| 灰燼邊疆 | 硫磺燃氣裂口（可重生）、廢棄火藥桶（一次性，可連鎖引爆） | 焦黑補給木箱、裂開的戰場軍糧桶 |
| 尼達維勒深淵 | 爆破火藥桶群（一次性，可連鎖引爆）、高壓岩漿噴發口（可重生） | 廢棄小礦石箱、侏儒工具木箱、碎礦袋 |

- 戰術機關要分得出三種狀態，各交一個變體（`variants`）：
  - `intact`：完整、可以觸發。
  - `armed`：被打第一下、0.4 秒後引爆的樣子（裂開、鼓脹、透出火光；可以只是同一個模型加發光的部件，專案用 shader 做閃紅與膨脹）。
  - `spent`：引爆後留下的底座或殘骸（可重生的那種在充能時顯示它，專案在地面加進度環）。
- 可破壞物交 `intact` 一個模型，碎裂由專案用粒子做；碰撞很小（約 0.4 公尺），模型不要比這大太多。
- 半徑（觸發範圍）由遊戲的資料決定，模型只要讓人看得出「這東西會爆」。

### 11.4 傳送門與火冠（`portal`、`crown`）

- **傳送門**：金袋侏儒（一隻背著大金袋、會逃跑的小矮人；角色本身不是 AGY 做）出場與逃走用的發光門。直立的門框或光環，`bottom_center` 貼地；發光部分用 `mat_crystal_emissive`，顏色偏金。
- **火冠**：古代火盆點燃後召喚的強化菁英頭頂上的燃燒王冠標記。小而亮、從 55° 俯視一眼認得出來；火焰部分用 `mat_crystal_emissive`（專案再加粒子）。
