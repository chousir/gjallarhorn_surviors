# Echo of Gjallarhorn — 3D 資產管線重規劃與融合優化執行書（v2.2 定案）

> **狀態**：**已核准定案（2026-12-02）**，落盤至 `phase07-pilot` 分支 `docs/plans/phase-07-pipeline-replan.md` 並開始執行工作包 **A-0**（不動 `main`、不改 `docs/STATUS.md` 與 `docs/design/06-acceptance.md`）。  
> **現況**（2026-12-16，已併回 `main`）：這是分支時期的執行書。管線骨架、女法師試作與第一章怪物的試作已照它做完，結果在 [phase-07-art-3d.md](phase-07-art-3d.md) 第 1a 節；**之後的工作包、順序與閘門以 `phase-07-art-3d.md` 為準**。文中的「本分支」「`phase07-pilot`」「待合併」是當時的說法；寫成 `art_source/…` 的圖與模型都在 `%EG_ART_SOURCE%` 底下。  
> **依據文件**：[08-asset-pipeline.md](../design/08-asset-pipeline.md)、[05-art-direction.md](../design/05-art-direction.md)、[phase-07-art-3d.md](../plans/phase-07-art-3d.md)、[pilot-character-f.md](../reports/pilot-character-f.md)、[10-agy-props-addendum.md](../design/10-agy-props-addendum.md)、[04-architecture.md](../design/04-architecture.md) 第 5.5 節、[06-acceptance.md](../design/06-acceptance.md) 第 3 節。

---

## 1. 目標、既有 Pipeline 盤點與「擇優融入」對照表

### 1.1 專案基準與重規劃目標

- **目標引擎與規格**：Godot 4.7.2（Forward+、原生 `.glb` / glTF 2.0、OpenGL `+Y` 法線、標準 PBR ORM：`R=AO, G=Roughness, B=Metallic`、`Skeleton3D`、Godot 自動產生 LOD）。
- **美術風格**：寫實北歐冷調（Realistic Nordic Cold）——真實人體與器物比例、舊化材質（鍛鋼、古木、粗紡布料、石材、積雪）、無烘死光影（Delighted PBR）；預設 55° 俯視戰鬥鏡頭（角色約 49～50 px 高，靠剪影／材質對比／動態點光源辨識），同時兼顧創角／角色面板近拍。
- **核心工程目標（已對齊使用者拍板順序）**：
  1. **一份配方、一個指令**：一個角色（頭、身體、髮型、上衣、下衣、鞋子、頭飾）或一件部件皆由單一 JSON 配方檔描述，透過 `python tools/pipeline/run.py <recipe.json>` 跑完正規化、對齊、重拓撲烘焙、綁骨／權重、動作處理、分檔匯出、自動質檢與 Godot 實機截圖報告，支援單步重跑與雜湊快取。
  2. **本輪聚焦 Pipeline A（先做好女法師完整角色）**：暫不做遊戲內動態換裝系統；先在既有 `body_f`、`head_f`、`top_robe_f`、`bottom_robe_f`、`shoes_robe_f`、`hair_f_01` 基礎上，補齊**重新生成的飄逸黑長髮（淺灰可染色基底；放棄過短的舊 `hair_f_03` 馬尾，以高難度長髮飄逸考驗並完善 pipeline）**、**對應魔法帽（Tripo 多視角）**、**消除人偶死魚眼（寫實活眼著色＋微眼動＋自然眨眼）**、**分檔底層驗證**、**完整綁骨與動作集（待機、走路、跑步、右手持杖攻擊［無盾／持盾兩版］、受擊、死亡；技能動作先以攻擊取代）**與 **Tripo 文字生成動作轉 Mixamo 骨架**，做好並通過 A／B／C／D 四層打磨閉環後，再討論下一步（動態換裝、物件量產、場景）。
  3. **三條管線獨立解耦**：角色（Pipeline A）、場景（Pipeline B，**已移出本分支，待 `main` 的 6E／6I 合併後另開分支實作**）、物件／道具（Pipeline C）各自獨立，便於逐條實戰與迭代修補。

### 1.2 既有管線與資產盤點

| 既有分類 | 歸屬三大主題 | 現行工具／素材現況 | 已驗證成果 | 尚未解決的缺口 |
| --- | --- | --- | --- | --- |
| **P1 玩家模組化角色** | **Pipeline A：角色** | `tools/tripo/`（3 支）、`tools/blender/pilot_*.py`（8 支）、`game/player/pilot_avatar.gd`、`character_body.gdshader`、`autotest/pilot_character.gd`；`art_source/tripo_raw/` 已有 `body_f`、`head_f`、`hair_f_01`、`top/bottom/shoes_robe_f`（皆有 v2 多視角 `model.glb`）；`hair_f_03` **僅有裁好的三視圖、尚無 `model.glb`**；`body_head_f/rig_tripo_v1`（Tripo 綁骨模型 `01a22569-f851-7933-b791-6cbd75a3c30b`） | 空心頭髮與空心衣服一次成功；LOD0 合計 37,695 面；逐像素隱藏遮罩 + 頭皮遮罩 + 眼睛 shader；Mixamo 65 骨 + 裙片 3 骨；`stress_600 --map=deeps` 載入約 92.2 FPS（未載入 96.7／96.4 FPS） | 無單一配方與單一指令；整套包成單一 `.glb` 不能分件；動作修正綁死法袍單一套；缺少頭飾與長髮規則（且與 `08` 現行條文衝突）；手持方向已改為右手持杖／左手空手或盾；缺走路／受擊／死亡與持盾攻擊；Tripo 動作未接；缺相對基線門檻；圍裙左緣反折／前襬小三角／`arena` 真實戰鬥施法未驗 |
| **P3／P4／P5 怪物、寵物與頭目** | **Pipeline A：角色擴展（第二階段）** | `art_source/tripo_raw/_test_draugr_free_20261128/`（屍鬼免費單圖測試） | 單圖 GLB 直入 Blender 5.2 驗證成功 | 本輪不展開，留待女法師完成後於 C-1 推進 |
| **P6 場景與光照** | **Pipeline B：場景（移出本分支）** | 灰盒地圖 `map_ashen_marches`、`map_nidavellir_deeps`、`hub_gjallarhold`；`05-art-direction.md` 第 5 節已盤點陰影、AA、色調、反射探針與施法光源池（`LIGHT_POOL=6`） | 灰盒效能與 `RunAmbience` 時段天氣系統已穩定 | 缺乏寫實北歐冷風定調基準與 `WorldEnvironment` A/B；因 `main` 正進行地形與鏡頭大幅改動，**本分支不動場景，待合併後另開分支實作** |
| **P2 物件、武器與建築** | **Pipeline C：物件／道具（本輪僅取法杖與圓盾供女法師實掛）** | `10-agy-props-addendum.md`（遊戲版 v3.0）；`art_source/downloads/gemini_build_assets/` 實查共有 **72 件**既有資產（`01`～`72`，含 `05_mage_crystal_staff`、`12_viking_round_shield`、`16_camp_fire_brazier` 等） | 直接解析 `.glb` 確認：`05_mage_crystal_staff.glb` 實為 **4,890 面 LOD0**（已有 `mat_crystal_emissive`、3 張圖、長 1.648 m 原點在杖長中點）；`12_viking_round_shield.glb` 實為 **4,192 面 LOD0**（1 材質 3 張圖、圓心原點在盾背前 2.9 cm 即 `grip_center`；舊 `asset_manifest.json` 已過時） | 兩件女法師手持道具**已在 3,500～6,000 面預算內、不需降面與重烘**，僅需體檢與握點微調；其餘 70 件整理與 P2 量產留待女法師完成後再議 |

### 1.3 外部參考資料（含影片 `47WjVPZklmU` 補充筆記）「擇優融入」對照表

> [!NOTE]
> 以下對照表已納入使用者提供之影片 `47WjVPZklmU` 補充資料（Tripo Studio MCP 規範、`seehiong/blender-mcp-bridge` 與免費外掛、暗黑寫實 8 步降面綁骨實錄、Godot 場景 4 步循環、NVIDIA MotionBricks、以及 A／B／C／D 四層打磨閉環）。

| 參考環節 | 處置決策 | 具體評估理由與融入方式 |
| --- | --- | --- |
| **五視角設定圖（正／側／左右 45°／背）** | **【擇優吸收（改良版）】** | Tripo MCP `tripo_multiview_to_model` 只接受 `front/left/back/right`（不吃 45°），若 5 視角塞入單張 16:9 圖會令單視角寬度大減 40% 反而降細節。**改良融入**：對稱資產維持「1 張 16:9 三視圖（正／左側／背）」，不對稱頭目／武器改「兩張 2 視角圖（正+背、左+右）」；把 3/4 斜角融入**後製自動四+一視角驗收算圖**。 |
| **微大字型（A/T-Pose）防黏連 + 頭身／服裝／頭髮分件** | **【維持本案原有】** | 本案 `08-asset-pipeline.md` 第 4 節已採 A-Pose 空手 + 分件生成，且已加 `check_pose.py` 預檢肢體角度差（> 5° 告警）。本次補入**頭飾**分件規則。 |
| **Tripo Studio MCP 生成初稿交 Blender Python 自動後製** | **【維持本案原有】** | 與影片 Hollow Warden 實錄核心一致：AI 撰寫確定性 `bpy` 腳本，透過 `blender --background --factory-startup --python` 全自動執行減面、2K OpenGL 法線與 ORM 烘焙、綁骨／權重與匯出。 |
| **`seehiong/blender-mcp-bridge`（98 工具）** | **【本輪不做（不用 MCP 亦可）】** | **Blender 不用 MCP 完全可以，且對本案量產更穩**：背景腳本具備 100% 確定性、每次 factory-startup 無狀態污染、支援 SHA-256 快取與單指令重跑，且不佔 LLM Context／Token。僅在未來需要無參考從零互動塑形或即時調光時，才評估加裝 MCP 輔助探索，並於定稿後固化為腳本。 |
| **影片推薦免費外掛（Spring Bones / ActionPoser / AnimAide / UVgami / Ucupaint / Material Combiner / LightStudio / Camera Shakify）** | **【本輪不做／以既有自動化機制取代】** | `UVgami`（xatlas）本輪不做插槽，先維持內建 Smart UV + `margin=16px`；`Spring Bones` 改採本案已驗證的離線逐格烘焙次級骨（`Skirt*`／`HairBack*`，零執行時物理開銷）；`Material Combiner` 已由 `conform.py` 的 Cycles 烘焙單材質 ORM 取代；其餘為互動 GUI 手工外掛，與無人值守背景腳本定位不同，本輪不引入。 |
| **2048 OpenGL 法線與 PBR 烘焙、單頂點最多 4 骨** | **【維持本案原有並升級為硬閘門】** | 已實作 OpenGL `+Y` 法線 + 單張 ORM（R=AO 下限 0.4、G=Roughness、B=Metallic）與 `Limit Total (4) + Normalize`；本次在 `tools/asset_check/` 直接對匯出 `.glb` 做硬閘門檢查。 |
| **設定原稿置於畫面右上角逐幀對照（ASH 實例）** | **【擇優吸收（融入 §7 驗收拼圖）】** | 極具實戰價值！於自動算圖拼圖腳本中，直接把 `ref_sheet` 縮圖拼在驗收拼圖的右上角，讓 AI 與使用者同畫面核對還原度（目標 ≥ 80%）與不可更動特徵。 |
| **A／B／C／D 四層打磨閉環與量化驗收門檻** | **【擇優吸收（全面融入 §7）】** | 完整吸收影片的 A 層（具體部位缺陷定位）、B 層（對照設定原稿鎖定不可更動特徵）、C 層（身高／面數／原點 Z=0／Apply Transforms／禁 `.001` 與相對 `8acba42` 不退步硬規格）、D 層（每次修改強制輸出正／側／背／線框 4 視角閉環對照）。 |
| **NVIDIA MotionBricks（NVlabs/motionbricks）** | **【排除（v1.0 不採用）】** | 實查為需 TensorRT／Warp 環境之本機即時動作控制／過渡框架，環境維護與整合至 Godot 4.7 成本過高；改採 **Tripo 文字生成動作 + Mixamo 乾淨片段 + 離線逐格單臂軌道**。 |
| **Godot 截圖疊畫（Paint-over）定調 + 場景 4 步循環 + MultiMesh** | **【擇優吸收（保留於 Pipeline B，移出本分支）】** | 融入 §4.2 場景藍圖，待 `main` 的 6E／6I 合併後另開分支實戰。 |
| **100% Blender 開源硬表面管線（`bpy`/GN）** | **【擇優吸收（保留於 Pipeline C，第二階段）】** | 既有 72 件中已有 `16_camp_fire_brazier` 等大量高模，本輪不做程序化火盆；留待第二階段整理 72 件並補齊缺件時啟用。 |
| **自動附加 Godot 碰撞體（`-col`）** | **【因本案架構排除】** | 本作碰撞全由 `ArenaMap` 純邏輯管理，`10-agy-props-addendum.md` 第 8 節明禁 `.glb` 含 `-col`／`_col`／`UCX_`；改檢查外觀貼合 `logic_footprint`。 |
| **二次元著色、Unreal PSK/PSA、Three.js、2D 像素修復** | **【排除】** | 與 Godot 4.7.2 + 寫實北歐冷風基準不符，一律不引入。 |

---

## 2. 統一配方檔格式（JSON Schema 與範例）

### 2.1 配方設計原則

1. **零寫死絕對路徑**：所有路徑使用三個佔位變數，由總控 `tools/pipeline/run.py` 依執行環境自動展開為正規化 Windows 絕對路徑（避開 Git Bash `/c/...` 陷阱）：
   - `${PROJECT}`：當前工作樹根目錄（如 worktree `phase07-pilot`）。
   - `${ART_SOURCE}`：原始檔根目錄，只認 `--art-source` 參數與環境變數 `EG_ART_SOURCE`，沒設就報錯並說明怎麼設（2026-12-16 起；不再偵測主倉庫的 `art_source/`）。
   - `${WORK}`：本配方的中繼與快取輸出目錄，**加一層 worktree 名稱隔離**（預設 `${ART_SOURCE}/_pipeline_work/<worktree_name>/<kind>/<id>/`），避免多 worktree 共用同一個原始檔目錄時互相覆蓋快取。
2. **本輪（A-0）只實作兩種 `kind`**（`prop`、`scene_chunk` 等到第二個同類資產要跑時再加入，不提前過度設計）：
   - `part`：單一模組化角色部件（身體、頭、髮型、上衣、下衣、鞋子、頭飾）——可獨立編譯成獨立 `.glb` 與遮罩。
   - `character`：完整角色組裝定義（引用基底骨架、多組部件配方、動作來源、修正層、離線逐格單臂手持軌道、組合矩陣與 Godot 驗收情境）。
3. **單一事實來源（SSOT）**：所有對齊偏移、減面預算、貼圖解析度、AO 下限、皮膚粗糙度下限、動作修正參數與基準門檻皆寫在配方檔或共用的 `pipelines/p1_player.json` 預設中，腳本內不寫死角色特化數字。

### 2.2 角色配方 JSON Schema 與女法師完整範例

#### 核心 Schema 摘要（`schemas/recipe_character.schema.json`）

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "CharacterRecipe",
  "type": "object",
  "required": ["schema_version", "kind", "id", "pipeline", "gender", "height_m", "skeleton", "parts", "animations", "export", "qa"],
  "properties": {
    "schema_version": { "const": "2.0" },
    "kind": { "const": "character" },
    "id": { "type": "string", "pattern": "^[a-z][a-z0-9_]+$" },
    "pipeline": { "enum": ["p1_player", "p3_humanoid_mob", "p4_beast", "p5_boss"] },
    "gender": { "enum": ["f", "m", "na"] },
    "height_m": { "type": "number", "minimum": 0.3, "maximum": 8.0 },
    "defaults": { "type": "string", "description": "繼承的管線預設檔，如 ${PROJECT}/pipelines/p1_player.json" },
    "skeleton": {
      "type": "object",
      "required": ["rig_id", "source", "bone_prefix", "max_influences", "sockets"],
      "properties": {
        "rig_id": { "type": "string" },
        "source": { "type": "string", "description": "Mixamo With-Skin FBX 或 Tripo Rig GLB" },
        "tripo_anim_proxy_model_id": { "type": ["string", "null"] },
        "bone_prefix": { "type": "string" },
        "keep_scale": { "type": "number", "default": 0.01 },
        "max_influences": { "type": "integer", "maximum": 4, "default": 4 },
        "extra_bones": { "type": "object", "description": "skirt / hair_long 次級骨參數" },
        "sockets": { "type": "array", "items": { "type": "object" } }
      }
    },
    "parts": {
      "type": "object",
      "required": ["body", "head"],
      "properties": {
        "body": { "type": "string" },
        "head": { "type": "string" },
        "hair": { "type": "array", "items": { "type": "string" } },
        "headgear": { "type": "array", "items": { "type": "string" } },
        "top": { "type": "array", "items": { "type": "string" } },
        "bottom": { "type": "array", "items": { "type": "string" } },
        "shoes": { "type": "array", "items": { "type": "string" } }
      }
    },
    "animations": {
      "type": "object",
      "required": ["clips", "hand_layers"],
      "properties": {
        "clips": { "type": "object" },
        "hand_layers": { "type": "object" },
        "pose_fix_defaults": { "type": "object" }
      }
    },
    "export": {
      "type": "object",
      "required": ["mode", "out_dir", "image_format"],
      "properties": {
        "mode": { "enum": ["split", "combined_debug"] },
        "out_dir": { "type": "string" },
        "image_format": { "enum": ["WEBP", "PNG", "AUTO"] },
        "image_quality": { "type": "integer", "default": 90 }
      }
    },
    "qa": {
      "type": "object",
      "required": ["combo_matrix", "thresholds", "godot_scenario"],
      "properties": {
        "combo_matrix": { "type": "array" },
        "thresholds": { "type": "object" },
        "godot_scenario": { "type": "object" }
      }
    }
  }
}
```

#### 完整範例：`recipes/characters/player_f_mage.json`（女法師完熟試作）

```json
{
  "schema_version": "2.0",
  "kind": "character",
  "id": "player_f_mage",
  "pipeline": "p1_player",
  "defaults": "${PROJECT}/pipelines/p1_player.json",
  "gender": "f",
  "height_m": 1.70,
  "skeleton": {
    "rig_id": "rig_f",
    "source": "${ART_SOURCE}/mixamo/rigged/pro_sword_and_shield_pack/body_head_mixamo.fbx",
    "tripo_anim_proxy_model_id": "01a22569-f851-7933-b791-6cbd75a3c30b",
    "tripo_anim_proxy_glb": "${ART_SOURCE}/tripo_raw/body_head_f/rig_tripo_v1/model.glb",
    "bone_prefix": "mixamorig:",
    "keep_scale": 0.01,
    "max_influences": 4,
    "extra_bones": {
      "skirt": {
        "enabled": true,
        "front_segments": 2,
        "back_segments": 1,
        "side_guard": true,
        "far_cm": [2.5, 6.0],
        "height_cm": [10.0, -4.0],
        "smooth_iter": 12
      },
      "hair_long": {
        "enabled": true,
        "bones": ["HairBackUpper", "HairBackLower"],
        "below_neck_offset_cm": 2.0
      }
    },
    "sockets": [
      { "name": "socket_hand_r", "bone": "mixamorig:RightHand", "along": 0.55, "palm_cm": 2.5 },
      { "name": "socket_hand_l", "bone": "mixamorig:LeftHand", "along": 0.55, "palm_cm": 2.5 },
      { "name": "socket_head", "bone": "mixamorig:Head", "offset_cm": [0.0, 0.0, 0.0] }
    ]
  },
  "parts": {
    "body": "${PROJECT}/recipes/parts/body_f.json",
    "head": "${PROJECT}/recipes/parts/head_f.json",
    "hair": [
      "${PROJECT}/recipes/parts/hair_f_01.json",
      "${PROJECT}/recipes/parts/hair_f_long_black.json"
    ],
    "headgear": [
      "${PROJECT}/recipes/parts/headgear_mage_hat_f.json"
    ],
    "top": [
      "${PROJECT}/recipes/parts/top_robe_f.json"
    ],
    "bottom": [
      "${PROJECT}/recipes/parts/bottom_robe_f.json"
    ],
    "shoes": [
      "${PROJECT}/recipes/parts/shoes_robe_f.json"
    ]
  },
  "equipped_props": {
    "weapon_oak_staff": {
      "glb": "${ART_SOURCE}/downloads/gemini_build_assets/05_mage_crystal_staff/05_mage_crystal_staff.glb",
      "socket": "socket_hand_r",
      "origin_offset_m": [0.0, 0.0, 0.18],
      "length_m": 1.648,
      "grip_m": 1.00
    },
    "shield_round_01": {
      "glb": "${ART_SOURCE}/downloads/gemini_build_assets/12_viking_round_shield/12_viking_round_shield.glb",
      "socket": "socket_hand_l",
      "origin_offset_m": [0.0, 0.0, 0.0]
    }
  },
  "animations": {
    "pose_fix_defaults": {
      "head_pitch_deg": -5.0,
      "max_lean_deg": 12.0,
      "arm_out_deg": 4.0,
      "strip_root_xz": true
    },
    "clips": {
      "idle": {
        "source_type": "mixamo_fbx",
        "path": "${ART_SOURCE}/mixamo/packs/single/Idle.fbx",
        "loop": true,
        "pose_fix": { "lean_target_deg": 2.0, "arm_out_deg": 3.0, "head_pitch_deg": -6.0 }
      },
      "walk": {
        "source_type": "mixamo_fbx_or_tripo",
        "path": "${ART_SOURCE}/mixamo/rigged/pro_sword_and_shield_pack/sword and shield walk.fbx",
        "loop": true,
        "pose_fix": { "lean_target_deg": 6.0, "arm_out_deg": 5.0, "head_pitch_deg": -5.0 }
      },
      "run": {
        "source_type": "mixamo_fbx",
        "path": "${ART_SOURCE}/mixamo/rigged/pro_sword_and_shield_pack/sword and shield run.fbx",
        "loop": true,
        "pose_fix": { "lean_target_deg": 11.0, "arm_out_deg": 7.0, "head_pitch_deg": -5.0 }
      },
      "attack_staff_r": {
        "source_type": "tripo_anim_glb",
        "path": "${ART_SOURCE}/tripo_raw/anim_mage_attack_r/v1/model.glb",
        "retarget_from": "tripo_mixamo_proxy",
        "loop": false,
        "pose_fix": { "lean_target_deg": 4.0, "head_pitch_deg": 0.0, "declip": true }
      },
      "hit_react": {
        "source_type": "mixamo_fbx_or_tripo",
        "path": "${ART_SOURCE}/mixamo/rigged/pro_sword_and_shield_pack/sword and shield impact.fbx",
        "loop": false,
        "pose_fix": { "lean_target_deg": 8.0, "head_pitch_deg": -3.0 }
      },
      "death": {
        "source_type": "mixamo_fbx_or_tripo",
        "path": "${ART_SOURCE}/mixamo/rigged/pro_sword_and_shield_pack/sword and shield death.fbx",
        "loop": false,
        "pose_fix": { "strip_root_xz": false }
      }
    },
    "hand_layers": {
      "_coord_note": "以下 pose 向量皆定義於「朝向座標」（heading space：X=角色左、Y=世界向上、Z=角色正前方），於離線階段對每個適用基礎動作逐格以 staff_hold 烘焙成等長單臂軌道（如 idle@hand_r_staff、run@hand_r_staff）",
      "hand_r_staff": {
        "side": "right",
        "mode": "bake_per_clip",
        "clip_poses": {
          "idle": { "upper": [-0.18, -0.97, 0.10], "fore": [-0.08, 0.05, 1.0], "hand": [0.0, 0.14, 1.0], "palm": [1.0, 0.0, 0.0] },
          "walk": { "upper": [-0.20, -0.96, 0.04], "fore": [-0.10, 0.08, 1.0], "hand": [0.0, -0.20, 0.98], "palm": [1.0, -0.05, 0.0] },
          "run":  { "upper": [-0.24, -0.93, -0.05], "fore": [-0.14, 0.10, 1.0], "hand": [0.0, -0.68, 0.73], "palm": [0.99, -0.12, 0.0] }
        },
        "prop_ref": "weapon_oak_staff"
      },
      "hand_l_shield": {
        "side": "left",
        "mode": "bake_per_clip",
        "clip_poses": {
          "idle": { "upper": [0.30, -0.89, 0.25], "fore": [-0.35, 0.12, 0.92], "hand": [-0.40, 0.10, 0.91], "palm": [-0.85, 0.10, -0.52] },
          "walk": { "upper": [0.32, -0.88, 0.25], "fore": [-0.35, 0.12, 0.92], "hand": [-0.40, 0.10, 0.91], "palm": [-0.85, 0.10, -0.52] },
          "run":  { "upper": [0.34, -0.86, 0.28], "fore": [-0.38, 0.15, 0.91], "hand": [-0.42, 0.12, 0.90], "palm": [-0.85, 0.10, -0.52] },
          "attack_staff_r": { "upper": [0.36, -0.85, 0.26], "fore": [-0.38, 0.15, 0.91], "hand": [-0.42, 0.12, 0.90], "palm": [-0.85, 0.10, -0.52] }
        },
        "prop_ref": "shield_round_01"
      }
    }
  },
  "export": {
    "mode": "split",
    "out_dir": "${PROJECT}/assets/models/review/pilot_f",
    "image_format": "WEBP",
    "image_quality": 90
  },
  "qa": {
    "combo_matrix": [
      { "name": "mage_hat_longhair_staff_unarmed", "hair": "hair_f_long_black", "headgear": "headgear_mage_hat_f", "top": "top_robe_f", "bottom": "bottom_robe_f", "shoes": "shoes_robe_f", "hand_r": "weapon_oak_staff", "hand_l": null },
      { "name": "mage_hat_longhair_staff_shield", "hair": "hair_f_long_black", "headgear": "headgear_mage_hat_f", "top": "top_robe_f", "bottom": "bottom_robe_f", "shoes": "shoes_robe_f", "hand_r": "weapon_oak_staff", "hand_l": "shield_round_01" },
      { "name": "mage_nohat_longhair_staff", "hair": "hair_f_long_black", "headgear": null, "top": "top_robe_f", "bottom": "bottom_robe_f", "shoes": "shoes_robe_f", "hand_r": "weapon_oak_staff", "hand_l": null },
      { "name": "mage_braid_full_staff", "hair": "hair_f_01", "headgear": null, "top": "top_robe_f", "bottom": "bottom_robe_f", "shoes": "shoes_robe_f", "hand_r": "weapon_oak_staff", "hand_l": null },
      { "name": "mage_braid_no_top", "hair": "hair_f_01", "headgear": null, "top": null, "bottom": "bottom_robe_f", "shoes": "shoes_robe_f", "hand_r": null, "hand_l": null },
      { "name": "mage_barehead_no_bottom", "hair": null, "headgear": null, "top": "top_robe_f", "bottom": null, "shoes": "shoes_robe_f", "hand_r": null, "hand_l": null }
    ],
    "thresholds": {
      "baseline_commit": "8acba42",
      "no_regression_vs_baseline": true,
      "height_tol_m": 0.05,
      "max_travel_yaw_deg": 30.0,
      "max_staff_hit_frames": 0,
      "max_hair_cap_poke_pct": 0.0
    },
    "godot_scenario": {
      "name": "pilot_character",
      "modes": ["default", "sheet", "play", "combat_live"],
      "time": "noon",
      "weather": "clear"
    }
  }
}
```

### 2.3 部件配方範例（黑長髮、魔法帽、法袍上衣）

#### 範例 1：`recipes/parts/hair_f_long_black.json`（含帽線遮罩與長髮次級骨）

```json
{
  "schema_version": "2.0",
  "kind": "part",
  "id": "hair_f_long_black",
  "slot": "hair",
  "gender": "f",
  "source": {
    "type": "tripo_multiview",
    "ref_sheet": "${ART_SOURCE}/ref3d/player/hair_f_long_black_sheet_v1.png",
    "raw_glb": "${ART_SOURCE}/tripo_raw/hair_f_long_black/v1_multiview/model.glb",
    "front_axis": "+x",
    "tripo_params": {
      "model_version": "v3.1-20260211",
      "texture_quality": "detailed",
      "geometry_quality": "standard",
      "pbr": true,
      "delight": true
    }
  },
  "fit": {
    "method": "hair_scale_sweep",
    "scale_range": [1.0, 1.35],
    "steps": 15,
    "offset_m": 0.003
  },
  "lod0": {
    "tris_budget": [4000, 8000],
    "tris_target": 7000,
    "tex_px": 1024,
    "bake_margin_px": 16,
    "ao_floor": 0.4
  },
  "skin": {
    "mode": "hair_long",
    "rigid_bone": "mixamorig:Head",
    "long_start_below_neck_m": 0.02,
    "secondary_bones": ["HairBackUpper", "HairBackLower"]
  },
  "masks": {
    "scalp_mask": { "enabled": true, "out_m": 0.04, "close_rings": 3, "face_trim_m": 0.035 },
    "cap_line_mask": {
      "enabled": true,
      "hat_line_below_head_top_m": 0.095,
      "forehead_offset_m": 0.085,
      "back_drop_m": 0.125,
      "soft_band_m": 0.012
    }
  },
  "shader": {
    "default_tint": "#1c1b20",
    "dyeable": true
  }
}
```

#### 範例 2：`recipes/parts/headgear_mage_hat_f.json`（頭飾新規則範例）

```json
{
  "schema_version": "2.0",
  "kind": "part",
  "id": "headgear_mage_hat_f",
  "slot": "headgear",
  "gender": "f",
  "source": {
    "type": "tripo_multiview",
    "ref_sheet": "${ART_SOURCE}/ref3d/player/headgear_mage_hat_f_sheet_v1.png",
    "raw_glb": "${ART_SOURCE}/tripo_raw/headgear_mage_hat_f/v1_multiview/model.glb",
    "front_axis": "+x",
    "tripo_params": {
      "model_version": "v3.1-20260211",
      "texture_quality": "detailed",
      "geometry_quality": "standard",
      "pbr": true,
      "delight": true
    }
  },
  "fit": {
    "method": "headgear_crown_fit",
    "head_clearance_m": 0.018,
    "seat_below_head_top_m": 0.085,
    "pitch_deg": -6.0,
    "scale_range": [0.95, 1.25]
  },
  "lod0": {
    "tris_budget": [1500, 4000],
    "tris_target": 3000,
    "tex_px": 1024,
    "bake_margin_px": 16,
    "ao_floor": 0.4
  },
  "skin": {
    "mode": "rigid",
    "rigid_bone": "mixamorig:Head"
  },
  "headgear_rule": {
    "hair_mode": "cap",
    "dye_channel": "cloth_blue"
  }
}
```

#### 範例 3：`recipes/parts/top_robe_f.json`（已生成部件配方化）

```json
{
  "schema_version": "2.0",
  "kind": "part",
  "id": "top_robe_f",
  "slot": "top",
  "gender": "f",
  "source": {
    "type": "tripo_multiview",
    "ref_sheet": "${ART_SOURCE}/ref3d/player/top_robe_f_sheet_v1.jpg",
    "raw_glb": "${ART_SOURCE}/tripo_raw/top_robe_f/v2_multiview/model.glb",
    "front_axis": "+x",
    "pose_check": { "kind": "top", "warn_deg": 5.0 }
  },
  "fit": {
    "method": "garment_icp_cover",
    "layer_offset_m": 0.008,
    "auto_align_sleeves": true
  },
  "lod0": {
    "tris_budget": [5000, 8000],
    "tris_target": 8000,
    "tex_px": 2048,
    "bake_margin_px": 16,
    "ao_floor": 0.4
  },
  "skin": {
    "mode": "hybrid_skin_region",
    "near_skin_m": 0.02,
    "far_skin_m": 0.04,
    "skirt_participate": true
  },
  "masks": {
    "body_hide_mask": { "enabled": true, "out_m": 0.025, "in_m": 0.045, "opening_m": 0.015 },
    "dye_mask": { "enabled": true, "source_hex": "#3f6fa8", "hue_tol_deg": 28.0 }
  }
}
```

### 2.4 物件握點校準配置（A-0 暫不實作獨立 `prop` Schema，待第二階段擴充）

> 依審查簡化原則與實際 `.glb` 解析證據：A-0 只實作 `part` 與 `character` 兩種配方。女法師本輪掛載的兩件既有物件已直接解析 `.glb` 確認皆在 3,500～6,000 面預算內，**不需降面與重烘**，僅於 `equipped_props` 記握點偏移（`origin_offset_m`）並執行靜態體檢：
> - **`05_mage_crystal_staff.glb`**：實測 LOD0 **4,890 面**、材質 `['M_05_mage_crystal_staff_LOD0', 'mat_crystal_emissive']`（3 張圖）、長 `1.648 m`（原點在杖長中點，以 `origin_offset_m: [0, 0, 0.18]` 微調至握點）。
> - **`12_viking_round_shield.glb`**：實測 LOD0 **4,192 面**、單一材質 `['M_12_viking_round_shield_LOD0']`（3 張圖）、圓心原點 `X/Y ±0.43 m`、厚度 `-0.029～+0.109 m`（原點已在盾背前 2.9 cm 即 `grip_center`，免重設原點）。
> - 獨立 `prop` 配方 Schema（含 AGY 降面烘焙與 `bpy` 程序化道具）將於女法師完成、進入第二階段處理第二個同類物件時再正式加入。

---

## 3. Pipeline 步驟圖與單指令快取架構

### 3.1 總控指令介面（`tools/pipeline/run.py`）

以全域 Python 3.12（標準函式庫為主；裁圖／拼圖選擇性用 Pillow）實作單一入口，取代原本手動串 8 份設定檔的流程：

```powershell
# 執行完整角色管線（從配方自動解析所有部件、快取比對、匯出、質檢、Godot 截圖與報告）
python tools/pipeline/run.py recipes/characters/player_f_mage.json

# 只跑單一步驟或從指定步驟續跑（例如只重調動作修正層、不重烘 LOD0）
python tools/pipeline/run.py recipes/characters/player_f_mage.json --only anim_build,export_split,qa_godot
python tools/pipeline/run.py recipes/characters/player_f_mage.json --from skin

# 單獨建置一件新部件（不重跑整個角色）
python tools/pipeline/run.py recipes/parts/headgear_mage_hat_f.json

# 不執行、僅印出各步驟快取命中狀態、所需 Tripo 積分估算與即將執行的指令
python tools/pipeline/run.py recipes/characters/player_f_mage.json --dry-run
```

> 註：`--batch` 與 `LOCKED` 的 `script_hashes` 批次鎖定將於第二個同類資產量產時再補入，本輪 A-0 不先做。

### 3.2 端對端 Pipeline 步驟圖

```mermaid
flowchart TD
    S0["Stage 0: 配方解析與雜湊規劃 (run.py)"] --> S1["Stage 1: 參考圖裁切與姿勢預檢 (split_sheet + check_pose)"]
    S1 --> G1{"姿勢差 <= 5度?"}
    G1 -- "否 (告警)" --> U1["輸出疊圖給使用者確認或重生"]
    G1 -- "是" --> S2["Stage 2: 取得原始高模 (Tripo MCP / AGY GLB / bpy腳本 / CC0)"]
    U1 -- "允許腳本轉袖" --> S2
    S2 --> S3["Stage 3: 原料素模+貼圖檢視 (review_render)"]
    S3 --> S4["Stage 4: 正規化、對齊與軸心歸位 (normalize + fit_part)"]
    S4 --> S5["Stage 5: 重拓撲、展UV、Cycles烘焙ORM/AO、產生遮罩 (conform + masks + eyes)"]
    S5 --> S6["Stage 6: 骨架綁定、混合權重轉移與次級骨權重 (skin + skirt/hair_bones)"]
    S6 --> S7["Stage 7: 動作重定向、修正層、離線逐格單臂軌道與次級骨烘焙 (retarget + pose_fix)"]
    S7 --> S8["Stage 8: 分檔匯出 GLB + 遮罩 PNG + Meta JSON (export_split)"]
    S8 --> S9["Stage 9: A/B/C/D 靜態硬閘門 + 跨服裝×動作組合矩陣 (asset_check + matrix_check)"]
    S9 --> G2{"自動指標全部達標?"}
    G2 -- "否 (Fail)" --> FIX["輸出紅燈摘要與問題格截圖 -> 調整配方重跑"]
    G2 -- "是" --> S10["Stage 10: Godot 無頭匯入 + autotest 實機截圖與 3 次中位數效能基準"]
    S10 --> S11["Stage 11: 產出五合一驗收包與 review.md (右上角原稿對照，交使用者試玩)"]
    S11 --> G3{"使用者通過驗收?"}
    G3 -- "是" --> LOCK["結案定版 (第二階段量產再啟用 LOCKED 與 script_hashes)"]
    G3 -- "否" --> FIX
```

### 3.3 各站輸入、輸出、可單獨重跑條件與快取設計

每一步驟在 `${WORK}/cache/<step>.stamp.json`（`${WORK}` 含 `<worktree_name>` 隔離）寫入 **完整快取簽章**：
`cache_key = SHA-256(配方該段參數 JSON + 輸入檔案 SHA-256 + 該步驟腳本與其遞迴 import 的所有 tools/blender/*.py SHA-256 + Blender 版本號)`。
這能防止類似「修改 `pilot_pose.py` 或 `pilot_skirt.py` 後，呼叫它們的 `pilot_export.py` 卻誤命中舊快取」的漏跑問題。若簽章相同且預期輸出檔皆存在，自動 `SKIP (cached)`；加上 `--force` 或修改任一參數／模組／輸入檔則只重跑該站與其下游。

| 步驟 ID | 執行器 | 輸入 | 輸出 | 單獨重跑條件 |
| --- | --- | --- | --- | --- |
| `prep_ref` | Python (`split_sheet.py`, `check_pose.py`) | `ref_sheet`、基底 `body/front.png` | `input/{front,left,back}.png`, `pose_check.json`, `overlay.png` | 僅在參考圖變更時跑；不依賴 Blender |
| `acquire` | **人工確認 + Tripo MCP** / 本機來源檢查 | `input/*.png` 或 AGY/`bpy`/CC0 路徑 | `raw/model.glb`, `request.json`, `glb_stats.json` | Tripo 生成**不在 `run.py` 自動扣點**；缺檔時 `run.py` 印出「待生成清單與估價」並暫停，由代理向使用者確認後呼叫 MCP |
| `review_raw` | Blender (`review_render.py`) | `raw/model.glb` | `review_raw/_sheet_{clay,tex}.png` | 獨立可重跑 |
| `normalize_fit` | Blender (`normalize.py` + `fit_part.py`) | `raw/model.glb` + 已鎖定基底 `body_head_ref.blend` | `fit/<part_id>.blend`, `fit_report.json` | 身體 LOD0 定案後，新增任一部件只需對準基底重跑此站（不影響其他部件） |
| `conform_bake` | Blender (`conform.py`) | `fit/<part_id>.blend` | `lod/<part_id>_lod0.blend`, `color/orm/normal/ao.png`, `lod_report.json` | 可用 `--only conform_bake` 調面數與烘焙參數；支援 `ao_only` 子模式只重烘 AO（~40 秒） |
| `masks_eyes` | Blender (`gen_masks.py`, `pilot_eyes.py`) | `lod/body_head_lod0.blend`, `lod/<part_id>_lod0.blend` | `mask_hide_*.png`, `mask_scalp_*.png`, `mask_cap_*.png`, `mask_dye_*.png`, `mask_eyes.png`, `eyes.json` | 獨立於烘焙！調遮罩邊界只需重跑此站（~30～90 秒），免重烘貼圖 |
| `skin` | Blender (`skin_transfer.py`) | `lod/<part_id>_lod0.blend`, `rig_base.fbx` | `skin/<part_id>_skinned.blend`, `skin_report.json` | 單件衣服修改權重或裙片／長髮骨區段時可單獨重跑 |
| `anim_build` | Blender (`retarget_tripo.py`, `pose_fix.py`, `secondary_bones.py`) | `rig_base.fbx`, Mixamo FBX / Tripo Anim GLB, `pose_fix` & `hand_layers` 設定 | `anim/rig_<gender>_anims.blend`, `anim_report.json` | **最常調參站**：調姿勢、握杖角度、盾牌角度、換動作皆只跑此站與下游（~20～40 秒），不動模型與貼圖 |
| `export_split` | Blender (`export_gltf.py`) | `skin/*_skinned.blend`, `anim/rig_*_anims.blend`, 遮罩 PNG | 分檔 `.glb`（骨架動作、基底身體、各部件、各物件）+ `.meta.json` + 遮罩（含 `.import` 預設） | 獨立可重跑 |
| `qa_static_matrix` | Python + Blender (`asset_check.py`, `combo_matrix.py`) | 匯出目錄全部 `.glb` | `qa_static.json`, `combo_matrix.json`, 四+一視角拼圖與壓力格拼圖 | 獨立可重跑；任一硬閘門 Fail 則中止 |
| `qa_godot` | Godot 4.7.2 (`--import` + `run_scenario.ps1`) | `assets/models/review/...` | `.artifacts/<scenario>/*.png`, `perf.json`, `review.md` | 獨立可重跑（需視窗環境）；驗證無引擎錯誤與效能門檻 |

---

## 4. 三條獨立管線的 Step-by-Step 執行藍圖

每條管線各自完整獨立，標註 **`[沿用]`**（既有專案已定型做法）與 **`[新增補強]`**（本次重規劃與擇優吸收項目）。

### 4.1 Pipeline A：3D 角色管線（P1 模組化玩家 — 本輪實戰主線）

> [!IMPORTANT]
> 本節的「長髮次級骨」與「v1.0 頭飾外觀」與現行 [08-asset-pipeline.md](../design/08-asset-pipeline.md) 第 4.2／4.4／4.5 節條文（`:183`、`:202` 規定頭飾 v1.0 不做外觀；`:222`、`:247`、`:292` 規定頭髮與頭飾只綁一根骨頭、不變形）衝突。工作包 **A-0** 將先修訂 `08-asset-pipeline.md` §4.4 並標註【提案】，經使用者審稿後才於 A-3 啟用。

1. **輸入**：
   - `[沿用]` 單一部件 16:9 三視圖參考圖（A-Pose、空手、平光、`#d9d9d9` 灰底、可染色布料 `#3f6fa8`、頭髮淺灰 `#b8b8b8`）。
   - `[新增補強]` 統一 JSON 配方檔（`recipes/parts/*.json` + `recipes/characters/*.json`）；頭飾與過肩長髮專用設計規範。
2. **步驟與工具**：
   - **Step A1 前製防呆**：`[沿用]` `split_sheet.py` 裁成正方形三視角 + `check_pose.py` 量測袖子／褲管與身體角度差（> 5° 產出疊圖暫停確認）。
   - **Step A2 高模生成**：`[沿用]` 經使用者確認積分後，由 Tripo Studio MCP `tripo_multiview_to_model`（HD `v3.1-20260211`、`detailed` 4K、`pbr`、`delight`；身體／頭／上衣／下衣加 `geometry_quality: detailed`，髮型／鞋／頭飾標準幾何）生成，以 `fetch_model.py` 下載並以 `review_render.py` 檢視五視角素模＋貼圖（右上角自動疊合原始參考圖比對）。
   - **Step A3 對齊正規化**：`[沿用]` 轉正面 `-Y`、身高 1.70 m、腳底 `Z=0`、頭截尾 ICP + 脖子半徑匹配、衣服相似 ICP + 覆蓋項 + 轉袖／褲管、雙鞋拆開獨立貼地；`[新增補強]` 新增**頭飾對齊規則**（`headgear_crown_fit`：以「光頭 + 固定 1.8 cm 頭髮包絡」為基準定位，確保同一頂帽子配所有髮型）。
   - **Step A4 重拓撲、展 UV、烘焙與遮罩**：
     - `[沿用]` 先 `remove_doubles` 防 UV 縫裂開 → 分段減面（頭＋身體各自減面再 bridge 接頸）→ Blender Smart UV 展開（本輪不做 UVgami／xatlas 插槽）→ Cycles GPU（OptiX）烘法線（OpenGL `+Y`）、BaseColor、ORM（`margin=16 px`）+ 獨立 AO（距離 0.2 m、取 `max(AO, 0.4)`）→ 逐像素計算身體隱藏遮罩（512²）、頭皮遮罩（含額頭排除）、眼睛遮罩（`pilot_eyes.py`）。
     - `[新增補強]` (a) 減面前對臉部／手指頂點加保護權重，並於裙襬折疊帶限制長瘦三角；(b) 新增**髮型帽線遮罩**（`mask_cap_<hair>.png`，自動依帽線高度平面算出，供頭飾 `cap` 模式在 `character_part.gdshader` 隱藏頭頂髮片，保留帽簷下自然垂落之長髮）；(c) 新增**服裝染色遮罩**（依 `#3f6fa8` 色相區間輸出 `mask_dye_<part>.png`）；(d) **消除人偶死魚眼（Phase 1 寫實活眼升級）**：`gen_eyes.py` 額外量測雙眼虹膜中心與半徑寫入 `eyes.json`，配合 `character_body.gdshader` 視角驅動角膜濕潤高光、深色角膜緣（Limbal Ring）、下半虹膜焦散提亮、球面眼白微陰影與眼角暖灰壓暗、待機微眼動（Micro-Saccade UV 偏移）與非線性自然眨眼（快閉慢張＋偶爾雙眨）；若近拍仍不足再啟動 Phase 2 備案（眼窩開孔獨立雙層眼球網格＋`EyeL`/`EyeR` 骨骼）。
   - **Step A5 綁骨與混合權重**：`[沿用]` Mixamo 65 骨基底（UV 零變動）+ 身體近皮 2 cm 重心內插／遠皮 4 cm 部位混合權重 + 每頂點強制 ≤ 4 骨正規化；`[新增補強]` 依 A-3 實測決定裙片骨調整方案；長髮採 `Head` 剛體（帽線～後頸）+ 過肩長髮段（`HairBackUpper`/`HairBackLower`，平滑過渡至上背避開衣領穿模）。
   - **Step A6 動作管線**：詳見第 6 節（完整女法師動作集：待機／走路／跑步／右手持杖攻擊［無盾與持盾］／受擊／死亡，技能先以攻擊取代；Tripo 文字動作轉 Mixamo 骨架 + 通用姿勢修正層 + 離線逐格單臂手持軌道）。
   - **Step A7 分檔匯出與 Godot 實機驗證**：詳見第 5、7 節（先執行 A-1 分檔最小實驗確認 0.01 縮放行為無誤）。
   - *(P3 人形怪、P4 非人形怪與寵物、P5 頭目與災主本輪不展開，僅列於 §9.3 第二階段 C-1 名單。)*
3. **輸出（Godot `.glb` 規範）**：
   - 分檔輸出：`rig_<gender>.glb`（骨架 + 掛點 + 動作庫與逐格單臂軌道）、`body_head_<gender>.glb`、獨立 `<part_id>.glb` + 遮罩 PNG（自動寫入 `.import`：`compress/mode=0` 無損、`mipmaps/generate=false`、`detect_3d/compress_to=0` 禁止轉 VRAM 壓縮）。
   - **玩家總面數 LOD0（已拍板）**：**25,000～42,000**（身體+頭 10～14k、髮型 4～8k、上衣 5～8k、下衣 4～6k、鞋 1.5～3k、頭飾 1.5～4k）；每部件 1 材質、皮膚粗糙度下限 0.55、AO 下限 0.4。
4. **量化驗收標準（Done Criteria）**：通過第 7 節 A／B／C／D 四層打磨閉環與相對 `8acba42` 不退步門檻 + 使用者確認五合一驗收包與遊戲內試玩。

---

### 4.2 Pipeline B：3D 遊戲場景管線（P6 — **2026-12-08 於獨立分支 `phase07-scene` 啟動，轉正式地圖待 6I 合併**）

> [!NOTE]
> **衝突隔離與分工更新（PS-4／PS-9，2026-12-08）**：原將 Pipeline B 全面移出 `phase07-pilot`；現另開 worktree `phase07-scene`（從 `phase07-pilot` 開出），於該分支先行完成**地圖設計 JSON、3D 灰盒、AI 疊畫參考圖、物件設定圖、物件生產（串接 Pipeline C）與獨立 Godot 預覽場景**。轉成正式遊戲地圖資料與 `stress_600` 回歸仍等 `main` 6I 合併後執行。完整工作包（SC-0～SC-8）見 `docs/plans/phase-07-scene-pipeline.md`，主幹規範見 `pipelines/scene/Core_Scene_Pipeline.md`。

1. **輸入**：`story.md`（main 只讀）、`phase-06i-terrain-maps.md` 規則、CC0 PBR 地表來源與 Pipeline C（`pipelines/prop/`）產出之北歐物件。
2. **核心 8 站閉環與 6 道人工審查閘門（G1～G6）**：
   - **S0～S1 地圖設計與自動檢查（G1）**：建立唯一真相 `recipes/scenes/<map_id>.json`（符合 `pipelines/scene/scene_design.schema.json`），經 `tools/scene/expand_scatter.py`、`validate_design.py`、`render_topdown.py` 確認開闊度、窄縫、連通、起伏與探索點分布。
   - **S2～S3 灰盒 3D 與風格疊畫參考圖（G2）**：Blender 依設計 JSON 建置灰盒與固定機位，先以風格定調鎖定錨點圖，再以灰盒畫面為底圖疊畫各區參考圖。
   - **S4～S5 物件設定圖、分流與生產（G3、G4、G5）**：依通過的區域參考圖出單類多變體設定圖與 `scene_bible`，經既有庫／Blender／Tripo／CC0 分流後，逐類交由 `pipelines/prop/` 生產並嚴格對齊 `logic_footprint`（**嚴禁 `-col`**）。
   - **S6～S7 獨立預覽組裝、對照與交接（G6）**：於獨立預覽場景依設計 JSON 擺放（裝飾走 `MultiMeshInstance3D` 關投影），輸出「灰盒｜參考圖｜成品」三欄對照與粗量，最後產出與 `main` 6I 的交接對照規格。

---

### 4.3 Pipeline C：3D 物件／道具管線（P2 — **本輪僅做女法師法杖與圓盾體檢對齊；量產留待第二階段**）

1. **本輪（A-2）最小範圍（0 積分）**：
   - 直接使用 `art_source/downloads/gemini_build_assets/` 既有 **72 件**中的兩件 LOD0 成品：`05_mage_crystal_staff.glb`（實測 4,890 面、已含 `mat_crystal_emissive`、長 1.648 m）與 `12_viking_round_shield.glb`（實測 4,192 面、單一材質 ORM、原點已在盾背前 2.9 cm 即 `grip_center`）。
   - **不降面、不重烘、不做程序化火盆**（既有素材已有 `16_camp_fire_brazier`），僅執行 `asset_check` 實體 `.glb` 體檢與法杖握點 `origin_offset_m` 微調，直接掛上女法師右手／左手供 Pipeline A 動作驗收。
2. **第二階段（女法師完成後再啟動）完整藍圖**：
   - 支援 `agy_glb`（整理其餘 70 件既有資產 + AGY v3.0 `spec_packet.json` 新發包）、`bpy_script`（100% 開源 `bpy`/GN 硬表面建置與變體換色）、`cc0` 三種零積分來源。
   - 統一經 `normalize.py`（不信外部 manifest，直接量 `.glb`；Apply Transforms；禁 `-col`／`Cube.001`；依 `grip_center`/`bottom_center` 歸零原點）→ `conform.py`（超預算才降面，Cycles 烘焙單材質 ORM + 保留 `mat_crystal_emissive`/`mat_glass_liquid`）→ 四+一視角與 55° 俯視驗收拼圖。
   - *(註：`blender-mcp-bridge` 與 `UVgami` 插槽本輪皆不做。)*

---

## 5. 角色分檔與 Godot 端動態組裝架構

### 5.1 分檔目錄結構（告別單一整套 `.glb`）

徹底拆開「骨架與動作」與「各獨立部件」，讓遊戲可依裝備與創角設定即時自由換裝，且新服裝不必重新匯出骨架或動作：

```text
assets/models/review/pilot_f/                  # 試作期位置（正式版升格至 assets/models/player/）
├─ rig_f.glb                                   # 共用骨架 (Skeleton3D, 70+骨) + 掛點 + 基礎動作庫與單臂姿勢層（不含任何 Mesh）
├─ body_head_f.glb                             # 基底身體+頭 Mesh（綁定於同名 rig_f 骨架，不含動作）
├─ body_head_f_mask_eyes.png                   # 眼睛遮罩（無損、無 mipmap、禁 VRAM 壓縮）
├─ body_head_f_eyes.json                       # 眼皮色、寬高比
├─ parts/
│  ├─ hair_f_01.glb                            # 獨立髮型 Mesh（綁 Head）
│  ├─ hair_f_01_mask_scalp.png                 # 身體 UV 上的頭皮遮罩
│  ├─ hair_f_01_mask_cap.png                   # 髮型 UV 上的帽線遮罩（戴帽時隱藏頂部）
│  ├─ hair_f_long_black.glb (+ scalp / cap masks；過肩段含 HairBackUpper/Lower 權重)
│  ├─ headgear_mage_hat_f.glb                  # 獨立頭飾 Mesh（綁 Head）
│  ├─ headgear_mage_hat_f.meta.json            # {"slot":"headgear","hair_mode":"cap","dyeable":true}
│  ├─ top_robe_f.glb                           # 獨立上衣 Mesh（綁同名骨架）
│  ├─ top_robe_f_mask_hide.png                 # 身體 UV 隱藏遮罩
│  ├─ top_robe_f_mask_dye.png                  # 上衣 UV 染色遮罩
│  ├─ bottom_robe_f.glb (+ hide / dye masks)   # 獨立下衣 Mesh（含裙片骨權重）
│  └─ shoes_robe_f.glb (+ hide / dye masks)    # 獨立鞋子 Mesh
└─ props/
   ├─ weapon_oak_staff.glb                     # 原點 grip_center，掛 socket_hand_r
   └─ shield_round_01.glb                      # 原點 grip_center，掛 socket_hand_l
```

### 5.2 骨架共用與縮放策略

- **共用條件**：`rig_f.glb` 與所有可變形部件 `.glb`（`body_head_f`、`top_*`、`bottom_*`、`shoes_*`、`hair_*`、`headgear_*`）在 Blender 匯出時，皆掛在**同一份標準靜止骨架模板（`rig_f_template.blend`）** 下匯出，確保 `Bone` 名稱與 `Rest Pose` 逐位元一致。
- **骨架縮放（0.01 vs 1.0）定案建議**：
  - 試作已驗證保留 Mixamo `0.01` 縮放可使所有 Mixamo FBX 動作的 `Hips` 位移無縫相容，且 `PilotAvatar._attach_staff` 已證明在 `BoneAttachment3D` 下補償 `1.0 / socket_scale` 即可精準掛載公制道具（誤差 0 mm）。
  - **決定**：維持 `keep_scale: 0.01` 作為 `rig_f` / `rig_m` 的標準骨架縮放（所有動作重定向與道具掛載統一遵守此慣例），避免為轉 1.0 重寫全部 Mixamo 曲線造成根位移偏移風險；並在 `asset_check` 驗證骨架 `HeadTop_End` 靜止高度必為 `1.70 ± 0.05 m`。
- **標準化掛點（BoneAttachment3D）**：
  - `socket_hand_r`（掛於 `mixamorig:RightHand` 掌心，法杖／劍／矛／符文書主手掛點）
  - `socket_hand_l`（掛於 `mixamorig:LeftHand` 掌心，盾牌／副手掛點）
  - `socket_head`（掛於 `mixamorig:Head`，硬質頭冠／頭盔可選掛點）

### 5.3 Godot 4.7.2 端組裝設計（本輪聚焦角色完熟，暫緩遊戲內動態換裝 UI）

> 依使用者拍板決策 1：**本輪先不做完整遊戲內動態換裝系統**，專注於把女法師完整角色（含分檔底層架構、全部件與完整動作集）做好；待女法師通過驗收後，再擴充遊戲內裝備切換介面。

1. **分檔共用 `Skeleton3D`（前提與 A-1 最小驗證實驗）**：
   - 骨頭名稱對應的既有依據：`assets/models/review/pilot_f/pilot_f.glb.import:32` 已為 `skins/use_named_skins=true`。
   - **未驗證風險（A-1 第一步必做最小實驗）**：當骨架維持 Mixamo `0.01` 縮放時，把獨立部件 `.glb` 的 `MeshInstance3D` 移至共用 `Skeleton3D` 底下並設 `mesh_inst.skeleton = mesh_inst.get_path_to(shared_skeleton)`，節點變換與蒙皮比例是否會出現雙重縮放或偏移**尚未實測**。
   - 因此 **A-1 第一步**先只做 `rig_f.glb` + 單件 `top_robe_f.glb` 的最小實驗，拍 `idle` 與 `run` 的同一格並與現行單一 `pilot_f.glb` 截圖逐格比對；驗證變換完全一致後才推進全部分檔（若 `0.01` 縮放導致跨檔異常，退路為將部件 `MeshInstance3D` 置於 `Skeleton3D` 同級並檢查 `skin.bind_pose`，或於匯出前針對分檔模式正規化節點變換）。
2. **雙 Shader 精簡架構（`character_body.gdshader` + 合併版 `character_part.gdshader`）**：
   - **身體（升級 `character_body.gdshader`）**：載入 `hide_top`、`hide_bottom`、`hide_shoes`、`scalp_mask`、`hair_color`、`roughness_min = 0.55`、`ao_strength`，並強化**消除人偶死魚眼模組**：將原本固定於貼圖 UV 的靜態自發光白點升級為**視角驅動角膜高光（隨鏡頭與主光微移）＋ 虹膜深色角膜緣（Limbal Ring）＋ 下半虹膜焦散反光 ＋ 球面眼白與眼角微陰影 ＋ 待機微眼動偏移（`eye_gaze_offset`，由 `pilot_avatar.gd` 驅動極小幅平滑視線移動與快閉慢張／偶爾雙眨）**，避免近拍出現假人凝視感。
   - **所有可穿戴部件（合併為單一 `character_part.gdshader`，取代原本拆開的 hair／garment 兩支 shader）**：統一支援四組參數：
     - `tint`（顏色染色，女法師黑長髮預設設為 `#1c1b20`）+ `dye_mask`（無遮罩時整件套 `tint`，如淺灰頭髮；有藍色區遮罩時只染布料區，如法袍與魔法帽）。
     - `cap_mask`（該髮型自帶的帽線遮罩）與 `hide_crown`（`0.0` 或 `1.0`）：由目前頭飾的 `.meta.json` 欄位 `hair_mode` 驅動——`keep` 為 `0.0`、`cap`（魔法帽）為 `1.0` 捨棄帽線以上像素並保留帽簷下黑長髮、`full` 直接隱藏整個頭髮節點。
     - `ao_strength`（統一 AO 強度控制）。
3. **修正 `arena.gd` 動畫觸發接點（普攻 + 主動技能，本輪技能動作先用攻擊取代）**：
   - 現況 `game/arena/arena.gd:601-605` 僅輪詢 `battle.attack.attack_count`（普攻），且情境 `pilot_character.gd` 把怪物清空導致該接點從未在真實戰鬥驗證。
   - **補強設計（不修改 `game/skills/skill_caster.gd`）**：[skill_instance.gd](../../game/skills/skill_instance.gd#L70-L79) 已有 `casting`（第 70 行）與 `cast_count`（第 79 行）。於 `arena.gd` 比照 `attack_count` 輪詢已學技能的 `cast_count` 總和；**本輪主動技能統一觸發攻擊動作**。
   - **防多技能互相打斷規則**：倖存者類遊戲多個自動技能會同時發動，必須加上播放優先順序與節流——「**攻擊動畫尚在播（OneShot active）時不再重複觸發，且設定最短重觸發間隔（如 `0.45 s`）**」。
   - **合併風險註記**：`main` 分支已經修改過 `arena.gd`（+28／-11 行），將來合併回 `main` 時須針對此區塊人工解衝突。
   - 於 `autotest/pilot_character.gd` 新增 `--combat_live=1` 模式，保留敵人讓女法師自動索敵普攻與施放技能並連拍驗證。

---

## 6. 動作管線（來源、重定向、修正層與單臂手持姿勢層）

### 6.1 動作來源策略（以自然美觀為優先，不強留醜陋 Mixamo 法術包）

- **原則**：使用者已明確表示「Mixamo 法術包很醜、不要駝背，法師右手拿杖施法、左手空手或拿盾；若檢視 Mixamo 太爛就不用沒關係」。
- **三源分工**：
  1. **Tripo 文字生成動作（主力法師動作候選）**：
     - 透過 Tripo Studio MCP 對帳號內**既有已綁骨身體模型 `01a22569-f851-7933-b791-6cbd75a3c30b`** 套用文字生成動作（匯入與綁骨已做過 0 積分，文字生成參考 20 積分／支）。
     - **先送 1 支測試動作（法師右手持杖站姿施法）**，送出前向使用者列出提示詞與 20 積分確認；驗證品質與轉回 Mixamo 骨架的變形自然度後，再決定是否把法師待機、跑步、受擊、死亡、凱旋全數改由 Tripo 生成。
  2. **Mixamo（只留經人工檢視過關的乾淨動作）**：
     - 保留目前已被認可的站姿 `Idle.fbx` 與非駝背之一般跑步／近戰劍盾片段作免費基準；不合用的法術包片段一律淘汰。
  3. **關鍵影格 JSON（`art_source/anim_keys/*.json`）**：
     - 頭目需要精準對齊地面紅圈預警秒數的招式，或特殊短動作（如盾擊前推、受擊後仰、怒吼）由 Blender 腳本依關鍵影格 JSON 產生。

### 6.2 Tripo → Mixamo 逐骨重定向（`tools/blender/retarget_tripo.py`）

將既有 `tools/blender/rig_compare.py`（第 175～190 行）驗證過的世界空間相對旋轉算法正式化、並補強三個試作時還沒處理的細節：

1. **輸入**：`body_head_f/rig_tripo_v1/model.glb`（靜止骨架）+ Tripo 產出的帶動作 GLB + Mixamo 目標骨架 `rig_f`。
2. **高度與縮放還原**：Tripo 輸出高度正規化為 `1.0` 且多一顆無權重 `Icosphere`，腳本自動刪除雜項網格並乘回 `1.701 m`。
3. **逐骨世界空間相對旋轉轉換**：父骨優先，取 Tripo 骨頭當幀世界旋轉相對於 Tripo 靜止姿的差值 $\Delta R = R_{\text{pose}} \cdot R_{\text{rest}}^{-1}$，套用至 Mixamo 同名骨頭的靜止姿 $R_{\text{target}} = \Delta R \cdot R_{\text{mixamo\_rest}}$。
4. **解決 1～8 cm 關節位移差（關鍵補強）**：
   - `Hips` 位置不直接照抄絕對高度，改為依兩副骨架靜止骨盆高度比縮放相對位移，並於每格計算雙腳最低點（`LeftFoot`/`RightFoot`/`LeftToeBase`/`RightToeBase`），套用平滑貼地補償（Ground Locking）防止浮空或腳掌穿地。
   - 支援「**左右鏡射轉換**」（`mirror_x: true`）：若某動作原本是左手施法或左手持武，可透過對稱骨對調 + 旋轉軸鏡射直接轉為右手版本。

### 6.3 解耦「通用修正層」與「離線逐格單臂手持軌道」

解決原本「動作修正綁死單件法袍、且無法依武器／盾牌切換」的缺口，同時**完整保留 `pilot_pose.py:205-219`（`staff_hold`）每格依朝向座標鎖定世界方向的防穿模精度**：

1. **離線通用修正層（`pose_fix.py`，寫進基礎動作庫）**：
   - 所有基礎動作（`idle`、`walk`、`run`、`attack_staff_r`、`hit_react`、`death`）先做**與手持無關的人體體態矯正**：挺直（Spine 三節分攤且保持頭部朝向）、臉部平視仰角（俯視鏡頭不放空）、基礎手臂微外張、消除移動類水平根位移並檢核 `travel_yaw_deg`（> 30° 直接 Fail）。
   - **解穿模（`declip_arms`，`pilot_pose.py:454`）幾何聯集規則**：呼叫 `declip_arms(rig, act, body, garments, sides)` 時，傳入的 `garments` 必為配方 `combo_matrix` 內**所有上衣與下衣的幾何聯集**，確保解穿模對任何服裝（含最厚組合）都有效。
2. **離線逐格烘焙單臂手持軌道（取代原本無效的 1～2 格靜態姿勢片段）**：
   - **為什麼不能用 1～2 格靜態姿勢**：`pilot_pose.py:36-37` 的 `STAFF_POSE` 定義在「**朝向座標**（X 左、Y 世界向上、Z 正前方）」，而 `staff_hold`（`:205-219`）每格依 `heading_dir` 反算區域旋轉，抵銷跑步時的軀幹前傾（13.1°）與左右扭轉（20°）。若改疊靜態區域姿勢，軀幹擺動會立刻把法杖帶歪，令已驗證的杖穿模 `0/11` 與手陷衣服 `1.3%` 失效。
   - **正確做法**：於離線階段對「**每個適用基礎動作 × 每種手持**」逐格呼叫 `staff_hold`（傳入該姿勢於朝向座標之向量），輸出**與基礎動作等長、只含單臂骨鏈鍵值**的專用軌道，命名格式 `<clip>@<layer>`：
     - **右手持杖軌道**（覆寫 `RightShoulder` → `RightHand` + 右手指 15 骨）：`idle@hand_r_staff`、`walk@hand_r_staff`、`run@hand_r_staff`（攻擊時由 `attack_staff_r` 本體演出右手揮杖，不覆寫右手）。
     - **左手持盾軌道**（覆寫 `LeftShoulder` → `LeftHand` + 左手指 15 骨，劍士法師共用）：`idle@hand_l_shield`、`walk@hand_l_shield`、`run@hand_l_shield`、`attack_staff_r@hand_l_shield`（無盾版即不啟用左手層，自然透傳基礎動作）。
   - **Godot `AnimationTree` 同步驅動架構**：左右手持層各自擁有一組與基礎移動完全同構的 `locomotion Blend2`（`idle`/`walk`/`run`）與 `TimeScale`，其混合權重與播放速度由 `drive()` 與基礎層**同步寫入**，確保待機／走路／跑步過渡時手臂與軀幹零相位差、法杖與盾牌全程鎖定世界方向：

```mermaid
flowchart LR
    B_I["idle"] --> B_LOCO["Blend2: base_loco"]
    B_W["walk / run + TimeScale"] --> B_LOCO
    B_LOCO --> ACT_UP["OneShot: attack_upper (Spine1+)"]
    ACT_UP --> ACT_FULL["OneShot: attack_full / hit / death"]
    ACT_FULL --> HL["Blend2: left_shield_layer (骨過濾: LeftArm鏈)"]
    L_I["idle@hand_l_shield"] --> L_LOCO["Blend2: shield_loco (同步drive)"]
    L_R["walk/run@hand_l_shield + TimeScale"] --> L_LOCO
    L_LOCO --> L_ATK["OneShot: attack@hand_l_shield"]
    L_ATK --> HL
    HL --> HR["Blend2: right_staff_layer (骨過濾: RightArm鏈)"]
    R_I["idle@hand_r_staff"] --> R_LOCO["Blend2: staff_loco (同步drive)"]
    R_R["walk/run@hand_r_staff + TimeScale"] --> R_LOCO
    R_LOCO --> HR
    HR --> OUT["Output"]
```

   - 攻擊（或受擊／死亡）觸發時，將右手持杖層 `right_staff_layer` 權重在 0.12 s 內淡出為 0（交給 `attack_staff_r`／`death` 本體演出），結束後淡回 1；持盾模式下左手層同步觸發 `attack@hand_l_shield`（死亡時左手層同步淡出為 0）。

### 6.4 次級布料與長髮骨（共用限制與待驗證假設）

- **裙片骨共用規則（重要邊界條件）**：
  - `tools/blender/pilot_skirt.py:44-45` 的 `GAIN`、`CLEAR_DEG` 為常數，`bake(rig, act)`（`:193`）只讀取骨架的腿部角度。分檔後裙片骨動畫存在 `rig_f.glb` 中，**由所有下衣共用同一套裙片骨曲線**。
  - 因此，不同下衣的長度與垂墜差異**只能透過各件下衣自身的頂點權重分佈表達**；**褲類下衣（無長下襬）一律不得分配任何裙片骨權重**。
- **既有瑕疵修補（待驗證的假設）**：
  - `docs/reports/pilot-character-f.md:257` 僅記錄了「跑步時圍裙左緣反折」與「長袍前襬邊緣偶爾露小三角」兩項現象，尚未量測確切根因。
  - **待驗證假設 1（圍裙左緣反折）**：推測為不對稱跨步時僅靠正前／正後骨拉扯導致側緣內翻，A-3 將先針對問題格（`--at=run:<frame>`）檢查頂點權重與局部法線，再決定是否增設側護骨（`SkirtSideL`/`SkirtSideR`）或調整側向餘弦過渡帶。
  - **待驗證假設 2（長袍前襬小三角）**：推測為減面長瘦三角跨越權重交界帶所致，A-3 先檢查問題區拓撲與權重跳變，再驗證邊長限制與低權重（< 0.02）裁除效果。
- **長黑髮次級骨（`HairBackUpper`、`HairBackLower`，須先於 A-0 提 `08` §4.4 修訂【提案】）**：
  - 掛於 `mixamorig:Spine2`（或 `Neck` 下方），依每格 `Head` 仰角與骨盆前傾角逐格寫入關鍵影格，保持過肩黑長髮自然下垂並留出背部淨空，避免低頭或跑步時穿入法袍背部與立領。

### 6.5 本輪女法師完整動作集清單（依使用者決策 1）

> 本輪專注把女法師完整動作做到自然可用；**主動技能動作一律先用攻擊動作取代**，待女法師完成後再擴充劍士與專屬技能動作。

| 階段 | 動作 ID | 用途 | 建議來源 | 備註 |
| --- | --- | --- | --- | --- |
| **本輪必做（A-4）** | `idle` | 自然挺拔待機 | Mixamo `Idle.fbx`（或視品質改 Tripo） | 離線烘焙 `idle@hand_r_staff`、`idle@hand_l_shield` |
| **本輪必做（A-4）** | `walk` | 自然走路 | Mixamo 乾淨走路（或視品質改 Tripo） | 離線烘焙 `walk@hand_r_staff`、`walk@hand_l_shield` |
| **本輪必做（A-4）** | `run` | 自然跑步（非駝背） | Mixamo `sword and shield run`（或視品質改 Tripo） | 離線烘焙 `run@hand_r_staff`、`run@hand_l_shield` |
| **本輪必做（A-4）** | `attack_staff_r` | **右手拿杖攻擊（無盾版；首支 Tripo 20 積分測試）** | **Tripo 文字生成動作（20 積分測試）** | 站立全身播、移動時 Spine1+ 上半身播；**所有法師技能先共用此動作** |
| **本輪必做（A-4）** | `attack_staff_r@hand_l_shield` | **右手拿杖攻擊（持盾版左手層）** | 離線逐格 `staff_hold`（0 積分） | 與 `attack_staff_r` 同步疊加於 LeftArm 骨鏈，實現拿盾／沒拿盾兩版攻擊 |
| **本輪必做（A-4）** | `hit_react` | 受擊反應 | Mixamo 乾淨受擊 或 Tripo 文字生成 | 短暫 OneShot，不打斷移動 |
| **本輪必做（A-4）** | `death` | 死亡倒地 | Mixamo 乾淨死亡 或 Tripo 文字生成 | 播完停在最後一格，左右手持層同步淡出 |
| **第二階段擴充** | `cast_staff_aoe`、`cast_book_r`、`slash_1h`/`2h`、`thrust_spear`、`shield_slam`、`victory` | 專屬法術與劍士動作 | 女法師完成後再規劃 | 共用 `hand_l_shield` 與同套管線 |

---

## 7. 自動化檢查、A／B／C／D 四層打磨閉環與量化門檻

### 7.1 A／B／C／D 四層資產驗收打磨閉環（融入影片 `47WjVPZklmU` 規範）

每次資產生成、參數微調或腳本修改，一律走完四層閉環；**任一層未過不得標記完成**：

| 層級 | 名稱 | 具體作法與執行規範 |
| --- | --- | --- |
| **A 層** | **具體部位缺陷定位** | 禁止「覺得怪就重跑」；必從量化報表或拼圖精準指出缺陷部位、影格與成因（如「`run` 第 10 格圍裙左緣反折」、「`top_robe_f` 胸前米白內片左側 UV 接縫黑線」），才修改對應配方／腳本。 |
| **B 層** | **設定原稿對照鎖定（≥ 80% 還原）** | 吸收 ASH 實例做法：`review_render.py` 產出檢視拼圖時，**自動將原始參考圖（`ref_sheet`）縮圖拼貼於拼圖右上角**，逐項鎖定不可更動特徵（臉型、法袍腰帶與刺繡位置、帽簷比例、長髮垂墜線），確認還原度 ≥ 80% 且無變形走樣。 |
| **C 層** | **TA 技術數值硬指標 + 不退步門檻** | 由 `tools/asset_check/` 直接解析最終 `.glb` 執行 §7.2 靜態硬閘門（身高、面數、原點 Z=0、Apply Transforms、禁 `.001` 與 `-col`、≤ 4 骨、OpenGL 法線、AO/粗糙度下限）及 §7.3 相對 `8acba42` 不退步與 3 次中位數效能閘門。 |
| **D 層** | **四視角強制驗證閉環** | 每次修改必自動輸出「**正面／左側面／背面／線框（+ 3/4 與右上角原稿）**」與 Godot 55° 戰鬥鏡頭／近拍／動作 8 格拼圖；AI 必須以 Read 工具實際檢視截圖並描述所見，確認全部 Done Criteria 達標才停止。 |

### 7.2 C 層靜態規格與 PBR 硬閘門（`tools/asset_check/`，全自動直接量 `.glb`）

每次匯出後一律直接讀取最終 `.glb` 與貼圖（不信任外部 manifest），分為 **FAIL（硬阻擋，不可進遊戲）** 與 **WARN（警示，需於報告說明）**：

| 檢查項 | 適用範圍 | PASS 門檻 | 違規等級 |
| --- | --- | --- | --- |
| 公制尺寸與身高 | 角色／物件 | 角色 `HeadTop_End` `1.70 ± 0.05 m`；物件包圍盒各軸誤差 `≤ 2%` | FAIL |
| 原點與變換 | 全部 | 角色雙腳中心 `Z=0`；物件依 `grip_center`/`bottom_center` 誤差 `≤ 5 mm`；Mesh Scale = `(1,1,1)`、Apply Transforms 完成（Mixamo 骨架 `0.01` 屬白名單） | FAIL |
| 潔淨命名與殘留物件 | 全部 | 嚴禁 `.001` 雜亂命名（`Cube.001`、`hair.001`）與 `Icosphere`；**嚴禁 `-col`/`_col`/`UCX_` 碰撞體**、無燈光、無攝影機 | FAIL |
| 面數與材質預算 | 全部 | 玩家全身 LOD0 **25,000～42,000**（已拍板）、英雄武器／盾 **3,500～6,000**；玩家每部件 `= 1` 材質、道具 `≤ 1`（含 `mat_crystal_emissive`/`mat_glass_liquid` `≤ 2`） | FAIL |
| 幾何健康度 | 全部 | 0 孤立頂點、0 NaN 座標、翻面比例 `< 0.5%`、非流形邊比率 `< 2%`（薄布開口邊除外） | FAIL / WARN |
| 蒙皮與權重 | 角色 | 嚴格每頂點骨骼影響數 `≤ 4`、權重總和 `1.0 ± 0.005`、未綁權重頂點 `= 0` | FAIL |
| PBR 與貼圖規格 | 全部 | BaseColor／Normal（OpenGL `+Y`，B 通道均值 `> 0.7`）／ORM 齊全；解析度 `≤ 預算`；皮膚 Roughness 中位數 `≥ 0.55`；ORM R 通道（AO）`≥ 0.40`；遮罩 PNG `.import` 為無損、無 mipmap 且 `detect_3d/compress_to=0` | FAIL |
| BaseColor 去光照檢查 | 全部 | 單一材質 BaseColor 陰影純黑像素（V < 0.05）比例 `< 3%`（排除刻意黑色材質白名單） | WARN |
| 原創性與授權閘門 | 全部 | 檔名／材質名／節點名通過 `forbidden_names.txt`；成品目錄已登記於 `assets/LICENSES.csv` | FAIL |

### 7.3 C 層動作、穿模與效能門檻（相對 `8acba42` 不退步基準）

針對配方的 `qa.combo_matrix`（特別是**最厚服裝組合**：黑長髮 + 魔法帽 + 法袍三件 + 右手法杖 + 左手圓盾），**不採倒推死門檻或無基準新指標**，改以 `phase07-pilot` HEAD `8acba42` 之實測數據為基線，要求**不得變差**，並對新動作加設硬安全底線：

#### (1) `8acba42` 動作實測基線（來源：`docs/reports/pilot-character-f.md` 第 14～15 節）

| 片段 | 前傾角 `lean_deg` | 臉仰角 `head_pitch_deg` | 手陷衣服 `arm_in_cloth`（最大格） | 杖穿模 `staff_hits` | 腿穿出裙片 `leg_poke`（平均／最大） | 拉伸 `stretch_over_1_5_max_pct` |
| --- | --- | --- | --- | --- | --- | --- |
| `idle` | `-5.2°` | `-6.0°` | `2.6%` | `0 / 250` | `1.2% / 2.9%` | `7.5%` |
| `run` | `13.1°` | `-5.0°` | `1.3%` | `0 / 11` | `4.4% / 9.4%` | `38.0%` |
| `cast` | `4.9°` | `0.0°` | `1.3%` | `0 / 31` | `1.7% / 2.9%` | `30.3%` |

#### (2) 動作、穿模與效能判定規則

| 檢查項 | 判定規則（相對 `8acba42` 基線 + 安全底線） | FAIL / WARN |
| --- | --- | --- |
| 既有動作回歸（`idle`/`run`/`cast` 對應） | `arm_in_cloth`、`leg_poke`（平均與最大）、`stretch_over_1_5_max_pct`（沿用既有指標，不另造 `edge_strain_p99`）**不得差於 `8acba42` 基線**（容許量測雜訊 `+0.5%`） | 超過容許即 FAIL |
| `travel_yaw_deg`（所有移動類） | 去根位移前水平位移方向與正前方夾角 `≤ 15°`（PASS）、`15°～30°`（WARN）、`> 30°`（FAIL，抓出倒退跑） | FAIL |
| 體態與視線（含新動作 `walk`/`attack`/`hit_react`） | `lean_deg` 維持挺拔（`idle/attack`: `-6°～+8°`、`walk/run`: `0°～14°`）；`head_pitch_deg` 保持平視微低（`-8°～+3°`） | 超出 ±3° WARN、> 5° FAIL |
| `staff_hits` / `shield_hits` | 法杖軸線取樣點或圓盾包圍盒穿進身體／衣服格數 `= 0` | `1～2` 格 WARN、`≥ 3` 格 FAIL |
| `hair_cap_poke` / `hair_in_body_pct` | 戴帽時帽線以上髮片穿出帽體必為 `0%`；過肩黑長髮穿進上衣背部 `≤ 1.5%` | 穿帽 `> 0%` 或穿背 `> 3%` FAIL |
| `skin_poke_verts` | 身體未被遮罩隱藏卻穿出衣服 > 3 mm 之新增頂點數，相較 `8acba42` 不得惡化 | 惡化即 WARN／大幅惡化 FAIL |
| **`stress_600 --map=deeps` 效能（防隨機紅燈）** | **同一台機器、同一個 commit 當場跑基準與待測版各 3 次取中位數**：平均 FPS 須 `≥ 60` 且相較同機當場基準（不載入模型）退步 `< 6%`（現行 `8acba42` 為 `92.2 vs 96.55`，約 `-4.5%`）、GPU 平均 `≤ 8 ms`／最大 `≤ 14 ms`；**最低 FPS（現況單次波動可達 9%：49.8 vs 54.3）改列 WARN，不作隨機紅燈硬閘門** | 平均 FPS / GPU 超標 FAIL；最低 FPS < 45 WARN |

### 7.4 D 層自動截圖拼圖與五合一驗收包

每次跑完自動輸出至 `.artifacts/asset_review/<id>/` 並生成單頁 `review.md`：
1. **靜態四+一視角與原稿對照拼圖**（Blender 自動拼成單張高解析圖）：正面、左側面、背面、線框、正面 3/4 貼圖，並於**右上角自動嵌入原始 `ref_sheet` 縮圖**（B 層原稿還原度核對）。
2. **PBR 通道拆解圖**：BaseColor、Normal、Roughness、Metallic、AO 五格橫排（一眼抓出烤死光影或發油皮膚）。
3. **動作 8 格 × 三面拼圖 + 組合矩陣總覽圖**：Godot `pilot_character` 輸出 55° 戰鬥鏡頭 + 近拍特寫 + 臉部眨眼對照 + 穿脫組合圖 + 無盾／持盾雙版攻擊與 `--play`／`--combat_live` 實戰連拍拼圖。
4. **量化體檢與 3 次中位數效能表**：`qa_static.json` + `combo_matrix.json` + `perf.json`（含平均／最低 FPS、GPU ms、VRAM、Draw Call）。
5. **積分帳明細**：本筆參考／實扣積分與同類剩餘預算重估。

### 7.5 AI（Claude Code / AGY）vs 使用者審核分工

| 審核類型 | 由 AI（Claude Code / AGY）自動判斷 | **必須由使用者看圖／實機拍板** |
| --- | --- | --- |
| 技術與規格 | 面數、貼圖尺寸、OpenGL 法線、AO/粗糙度下限、≤ 4 骨、原點、身高、無 `-col`、遮罩 `.import` 無損、無引擎錯誤與警告、效能門檻 | 預算若需放寬或觸發降級順序時的取捨 |
| 幾何與穿模 | 量化穿模指標篩查、逐張用 Read 開啟拼圖檢查明顯破洞／翻面／手穿衣／杖穿身／帽頂穿髮／圍裙反折 | 細微近拍瑕疵（如極端動作下 2.6 m 近拍才看得到的微摺皺）是否可接受 |
| 外觀與美感 | 僅確認與參考圖一致、無明顯 AI 崩壞（缺指、多肢、浮水印） | **參考圖造型是否滿意、寫實北歐風格與材質氣氛、臉型與眼神表情、染色色感、Paint-over 定調** |
| 動作與手感 | `travel_yaw`、前傾角、仰角、滑步比例、打擊幀對齊 | **動作帥不帥／自然不自然（含 Tripo 首支測試動作與 Mixamo 去留）、眨眼頻率、遊戲內 30 分鐘實際手感** |
| 花費與安裝 | 事前試算參考積分、記錄 `tripo_ledger.csv` | **每一次花 Tripo 積分的送出確認、任何新外部軟體／外掛下載安裝前同意** |

---

## 8. 既有工具重組計畫與 Skill 分層封裝

### 8.1 既有工具處置清單（全部 16 支現有檔案）

| 既有檔案 | 處置 | 目標位置與重組理由 |
| --- | --- | --- |
| `tools/tripo/split_sheet.py` | **沿用（微調）** | 保留於 `tools/tripo/`；已實測穩定支援雙鞋與污點過濾，僅補入 `--views` 4 視角兩張拼合模式與 JSON 結果輸出供總控讀取。 |
| `tools/tripo/check_pose.py` | **沿用** | 保留於 `tools/tripo/`；已是送 Tripo 前不可或缺的 0 積分姿勢預檢關卡。 |
| `tools/tripo/fetch_model.py` | **沿用（擴充）** | 保留於 `tools/tripo/`；補入 `prices.json` 不連網估價與 `tripo_ledger.csv` 自動追加寫入（嚴守簽名網址不落地規則）。 |
| `tools/blender/review_render.py` | **升級擴充** | 擴充四+一視角與線框拼圖、PBR 五通道總覽，以及**右上角自動嵌入原始參考圖（`ref_sheet`）縮圖**（B 層原稿還原對照）。 |
| `tools/blender/pilot_fit_head.py` | **合併** | 核心 `umeyama` 與頭頸對齊函式併入 `tools/blender/fit_part.py`（減少重複程式碼與載入路徑耦合）。 |
| `tools/blender/pilot_assemble.py` | **重組拆分** | 拆為通用 `tools/blender/normalize.py`（軸向、公制尺寸、原點、清雜物）+ `tools/blender/fit_part.py`（角色部件對齊，新增頭飾 `headgear_crown_fit`）。 |
| `tools/blender/pilot_lod.py` | **重組拆分** | 拆為 `tools/blender/conform.py`（減面／保形減面、Blender Smart UV、Cycles 烘焙 ORM+AO 與 `margin=16px`；本輪不做 UVgami／xatlas 插槽）+ `tools/blender/gen_masks.py`（身體隱藏、頭皮、**帽線**、**染色**四種遮罩獨立快取）。 |
| `tools/blender/pilot_eyes.py` | **沿用（參數化）** | 更名／整理為 `tools/blender/gen_eyes.py`，路徑改由配方傳入，支援男女通用。 |
| `tools/blender/pilot_skin.py` | **重組升級** | 整理為 `tools/blender/skin_transfer.py`，支援**單件部件獨立轉移權重**（移除寫死的 `("top","bottom","shoes")`）、長髮次級骨與裙片權重，確保褲類下衣不吃裙片骨權重。 |
| `tools/blender/rig_compare.py` | **升級抽離** | 保留對比檢查功能，將逐骨世界空間轉換邏輯抽成正式模組 `tools/blender/retarget_tripo.py`（新增 Hips 比例縮放、腳底貼地補償、左右鏡射與輸出標準 Action）。 |
| `tools/blender/pilot_pose.py` | **重寫模組化** | 重組為 `tools/blender/pose_fix.py`：拆離「通用體態修正（`declip_arms` 取全部上衣與下衣聯集）」與「**離線逐格單臂手持軌道烘焙器**（依朝向座標逐格以 `staff_hold` 產生 `<clip>@hand_r_staff` 與 `<clip>@hand_l_shield`）」，解除「左手拿杖」寫死邏輯。 |
| `tools/blender/pilot_skirt.py` | **沿用並擴充** | 更名為 `tools/blender/secondary_bones.py`：保留裙片骨逐格烘焙（由 `rig_f.glb` 共用），依 A-3 問題格量測驗證圍裙反折假設，並新增 `HairBackUpper`/`HairBackLower` 長髮次級骨逐格烘焙。 |
| `tools/blender/pilot_export.py` | **重寫為分檔匯出器** | 升級為 `tools/blender/export_gltf.py`：支援 `split` 模式（獨立輸出 `rig_*.glb`、`body_head_*.glb`、各 `<part_id>.glb`、遮罩與 `.meta.json`，自動產出遮罩 `.import` 無損設定）。 |
| `game/player/pilot_avatar.gd` | **擴充升級** | 本輪先不做完整遊戲內動態換裝系統，先於 `pilot_avatar.gd` 實作分檔共用 `Skeleton3D`（經 A-1 最小實驗驗證）、雙手掛點、左右同步單臂 `AnimationTree` 層、以及 `arena.gd` 輪詢 `skill_instance.cast_count`（含防打斷節流，技能暫播攻擊動作）。 |
| `game/player/character_body.gdshader` | **沿用 + 合併 1 支部件 shader** | 身體 shader 沿用；頭髮與服裝／頭飾合併為單一 **`game/player/character_part.gdshader`**（`tint`、`dye_mask`、`cap_mask`、`hide_crown`、`ao_strength`）。 |
| `autotest/pilot_character.gd` | **擴充為通用情境** | 升級支援 `hair_f_01` 戴／脫 × 法袍 3 件（$2^3$ 組合）截圖、黑長髮＋魔法帽與無盾／持盾雙版攻擊拼圖、新增 `--combat_live=1` 驗證真實戰鬥普攻＋主動技能觸發。 |
| *(新增)* `tools/pipeline/run.py`、`tools/asset_check/` | **全新建立（精簡版）** | A-0 只支援 `part` 與 `character` 兩種配方、遞迴 import 雜湊快取、worktree 隔離 `${WORK}`、實體 `.glb` C 層硬閘門、相對 `8acba42` 不退步比對與 `review.md` 產生器。 |

### 8.2 四層 Skill 封裝與分層架構（精簡為 1 個角色 Skill）

將知識、介面、自動化腳本與臨場調優分層，本輪依簡化原則先只封裝 **1 個角色 Skill**，其餘流程 SOP 先直接維護在 [08-asset-pipeline.md](../design/08-asset-pipeline.md) §4.6：

| 層級 | 定位 | 本專案對應內容 | 變更頻率 |
| --- | --- | --- | --- |
| **第 1 層：專案常駐規範** | 不可違反的憲法與全域紅線 | `AGENTS.md`／`CLAUDE.md`、`docs/design/02-naming.md`、`05-art-direction.md`、`08-asset-pipeline.md`（§4.4 修訂【提案】、§4.6 持續更新 SOP）、`10-agy-props-addendum.md`、`tests/gates/` | 低（重大決策才修訂） |
| **第 2 層：MCP 接口層** | 外部工具橋接與付費確認門檻 | `tripo`（Tripo Studio MCP，讀工具允許、扣點工具強制彈窗確認）。*`blender-mcp-bridge` 本輪不安裝，全程採確定性背景腳本。* | 低 |
| **第 3 層：高重複嚴規格 Skill（本輪僅 1 個）** | 封裝角色管線確定性 SOP、腳本與 Schema，供 Claude Code / AGY 零出錯複用 | **`asset-character-pipeline`**（`.claude/skills/asset-character-pipeline/`，含 `SKILL.md` + `references/recipe_schema.json` + `references/qa_baseline_8acba42.json`）：涵蓋參考圖裁切與姿勢預檢、Tripo 估價確認與安全下載、單指令 `run.py`、A/B/C/D 四層閉環驗收與分檔匯出。*（待第二階段進入 P2／P6 時再視重複頻率另拆物件／場景 Skill。）* | 中（每輪實戰迭代依失敗點修補） |
| **第 4 層：臨場美術微調 Prompt** | 依單一資產調整外觀與氛圍的非確定性創意輸入 | `art_source/prompts/` 下逐筆留存的三視圖參考圖 Prompt（本規劃書第 11 節）、Tripo 文字動作 Prompt | 高（每個資產客製） |

---

## 9. 分階段工作包與單管線實戰迭代計畫

### 9.1 單管線實戰迭代閉環（每條管線通用）

```mermaid
flowchart LR
    T1["1. 選定最小北歐寫實標的 + 撰寫配方 JSON"] --> T2["2. 單指令執行 run.py 產出 .glb 與拼圖"]
    T2 --> T3["3. Godot 實機驗證 (55度 + 近拍 + 效能壓測)"]
    T3 --> T4["4. 紀錄失敗點與痛點 (寫入該管線實戰紀錄)"]
    T4 --> T5{"全部門檻通過且使用者滿意?"}
    T5 -- "否" --> T6["回頭修補腳本 / 配方 / Skill SOP (不手動偷修模型)"]
    T6 --> T2
    T5 -- "是" --> T7["pipelines/<類別>.json 鎖定 LOCKED (寫入 script_hashes)"]
```

### 9.2 三條管線的最小寫實北歐測試標的與執行狀態

| 管線 | 狀態 | 最小實戰測試標的 | 選用理由 |
| --- | --- | --- | --- |
| **Pipeline A：角色** | **本輪唯一主線（優先啟動）** | **女法師完熟版**：沿用既有 `body_f`、`head_f`、`top/bottom/shoes_robe_f`、`hair_f_01`，補 **黑長髮（淺灰基底）** + **魔法帽（Tripo 多視角）** + **完整動作集（待機／走路／跑步／右手持杖無盾與持盾兩版攻擊／受擊／死亡，技能先用攻擊取代；首測 1 支 Tripo 動作）** + 實掛既有法杖與圓盾 | 依使用者拍板先做好完整角色（含綁骨與動作），暫緩動態換裝系統；90% 身體與法袍高模已存在，成本最低、複用最高。 |
| **Pipeline C：物件／道具** | **本輪僅做 2 件實掛體檢；量產留第二階段** | 本輪直接取用既有 LOD0 `05_mage_crystal_staff.glb`（4,890 面）與 `12_viking_round_shield.glb`（4,192 面）做體檢與握點對齊（0 積分、免降面重烘；不做程序化火盆，已有 `16_camp_fire_brazier`） | 立刻提供女法師雙手真實道具驗證持杖與持盾動作；其餘 70 件整理與量產待女法師完成後再討論。 |
| **Pipeline B：場景** | **已移出本分支** | **不在 `phase07-pilot` 實作**，待 `main` 之 6E／6I 合併後另開新分支再啟動 | 避免與 `main` 的地形與地圖重排衝突或白做。 |

### 9.3 分階段工作包總表（本輪聚焦 Pipeline A 女法師完熟；完成後再議物件與場景）

> 每完成一個工作包均依規則驗證（腳本自測、檢視截圖並說明所見、跑 `check.ps1` 與效能檢查）並 commit 至 `phase07-pilot` 分支。

| 階段／編號 | 名稱 | 核心交付內容 | 完成條件與驗證方式 | 預估 Tripo 積分 |
| --- | --- | --- | --- | --- |
| **A-0** | 規劃書落盤、規範修訂與管線骨架 | 寫入 `docs/plans/phase-07-pipeline-replan.md`；**修訂 `08-asset-pipeline.md` §4.4（長髮次級骨與頭飾例外，標【提案】待審）**；建立 `pipelines/p1_player.json`（draft）、`tools/pipeline/run.py`（只支援 `part`/`character` 兩種配方、遞迴 import 與 Blender 版本雜湊快取、worktree 隔離 `${WORK}`、`--only`/`--from`/`--dry-run`）、`tools/asset_check/`（實體 `.glb` C 層硬閘門 + `8acba42` 基線對照） | `run.py --dry-run` 與單元自測通過；`asset_check` 對既有 `pilot_f.glb` 正確報出指標；`check.ps1` 全綠 | 0 |
| **A-1** | 分檔最小實驗與角色工具重組（零積分先行） | **Step 1（最小實驗）**：`rig_f.glb` + 單件 `top_robe_f.glb` 在 0.01 縮放下拍 `idle`/`run` 同格，與現行單一 `pilot_f.glb` 逐格比對確認變換無誤；<br>**Step 2**：重組 `normalize.py`、`fit_part.py`、`conform.py`（Smart UV + `margin=16px`）、`gen_masks.py`（補帽線／染色遮罩）、`skin_transfer.py`、`export_gltf.py`（`split` 模式）；以既有免費部件跑通單一配方單指令分檔匯出 | 最小實驗逐格比對無位移縮放偏差；一個指令產出 `rig_f.glb` + 獨立部件 `.glb` + 遮罩；`asset_check` 0 FAIL；**`hair_f_01` 戴／脫加上法袍三件 $2^3$ 種穿脫在 Godot 逐一截圖通過** | 0 |
| **A-2** | 女法師法杖與圓盾體檢及握點對齊（零積分） | 以 `asset_check` 實測 `05_mage_crystal_staff.glb`（4,890 面、已有 `mat_crystal_emissive`）與 `12_viking_round_shield.glb`（4,192 面、已是 `grip_center`），**不降面、不重烘**，僅微調法杖 `origin_offset_m` 並接入 `socket_hand_r`／`socket_hand_l` | 兩件通過 C 層硬閘門與四+一視角拼圖；實掛女法師左右手掌無偏移穿手 | 0 |
| **A-3** | 女法師新部件（飄逸黑長髮＋魔法帽）、活眼升級與瑕疵驗證 | 使用者依第 11 節定案 Prompt 生成**飄逸黑長髮**（方案 A 淺灰，不生舊短馬尾 `hair_f_03`）與魔法帽三視圖 → 預檢 → **確認積分後**送 Tripo 多視角生成 → 走單指令併入角色；實作 `headgear_crown_fit`、合併版 `character_part.gdshader`、`HairBack` 長髮次級骨；**升級 `gen_eyes.py` 與 `character_body.gdshader` 消除人偶死魚眼**（視角高光／Limbal Ring／焦散／微眼動／非線性眨眼）；實測問題格驗證「圍裙左緣反折」與「長袍前襬小三角」假設並修補 | 最厚組合（飄逸黑長髮+魔法帽+法袍+法杖+圓盾）C 層全綠、右上角原稿還原度達標；戴帽穿頂 `0%`、長髮穿背 `≤ 1.5%`；臉部正／斜／半閉／全閉與微眼動特寫消除死魚眼感；問題格截圖確認改善；使用者檢視靜態驗收包 | 參考 80（實扣約 60～80） |
| **A-4** | 女法師完整動作集定案與實戰驗收（本輪收官） | 建置完整動作集：**待機、走路、跑步、右手拿杖攻擊（無盾版＋左手持盾版）、受擊、死亡**（技能動作全以攻擊取代）；實作 `pose_fix.py`（`declip_arms` 吃全服裝聯集 + **離線逐格朝向座標單臂軌道** `<clip>@hand_r_staff`/`<clip>@hand_l_shield`）、`retarget_tripo.py`、Godot 同步 `locomotion Blend2 + TimeScale` 手持層、`arena.gd` 輪詢 `skill_instance.cast_count`（施放中不重觸發＋最短間隔）與 `--combat_live=1`；**確認積分後**先送 1 支 Tripo 右手攻擊測試動作（20 積分），依結果決定其餘動作來源 | 相對 `8acba42` 實測全部不退步；`travel_yaw`/`staff_hits`/`shield_hits` 達標；`--sheet`/`--play`/`--combat_live` 逐格檢視與 A/B/C/D 四層閉環全過；`stress_600 --map=deeps` 3 次中位數平均 FPS 與 GPU 時間達標；封裝角色 Skill `asset-character-pipeline` 並更新 `08` §4.6；使用者試玩拍板 | 首測 20（後續視 Tripo 替換支數每次送前確認） |
| **第二階段（待女法師完成後再議）** | 後續擴展（本輪不動工） | 1. 遊戲內動態換裝系統與創角即時換裝；<br>2. Pipeline C 物件量產（72 件整理 + `prop` 配方 + `--batch` + `script_hashes`）；<br>3. **Pipeline B 場景管線（移出本分支，待 `main` 之 6E／6I 合併後另開分支實作）**；<br>4. **C-1 全案推廣**：男性基底與他服裝（P1 量產）、P3 人形一般怪、P4 非人形一般怪與寵物、P5 頭目與災主（本輪僅列名稱不展開）。 | 屆時依女法師實戰經驗與合併後之 `main` 狀態另開工作包細化 | 依第 10.2 節控管 |

---

## 10. Tripo 積分預算與安全確認規則

> 目前帳號餘額紀錄（2026-11-29 試作後）：**2,850 積分**（Tripo Studio 專業版月額度，當月未使用不結轉；實際扣款前次實測約為參考價之 80%，本表一律以**較保守之參考價**估算）。

### 10.1 女法師完熟階段預算（工作包 A-0 ～ A-4）

| 項目 | 操作工具 | 參考積分 | 備註 |
| --- | --- | --- | --- |
| 管線骨架、分檔最小實驗與重組、法杖／圓盾體檢與握點對齊 | Blender + Godot（免費） | **0** | 零積分先打通所有基礎工具與分檔架構 |
| 女法師「黑長髮」`hair_f_long_black`（多視角 HD v3.1 + 4K + PBR + delight） | `tripo_multiview_to_model` | **40** | 已拍板方案 A（淺灰基底 + 遊戲內預設染深黑 `#1c1b20`） |
| 女法師「魔法帽」`headgear_mage_hat_f`（多視角 HD v3.1 + 4K + PBR + delight） | `tripo_multiview_to_model` | **40** | 已拍板方案 A（Gemini 三視圖 → Tripo 多視角） |
| 動作測試第 1 支：法師右手持杖攻擊（套既有模型 `01a22569-...`） | Tripo 文字生成動作 | **20** | 帳號已有綁骨身體，不重花 20 綁骨費 |
| **女法師完熟核心小計** | | **100** | 約佔剩餘餘額 3.5% |
| *（選配，待首支測試確認後逐批決定）* 視 Mixamo 品質替換其餘動作（如走路、跑步、受擊、死亡，共 2～5 支） | Tripo 文字生成動作 | **40～100** | 先看第 1 支效果再決定，不預先花費 |

### 10.2 全案（P1～P6）預算重估概覽

延續 `05-art-direction.md` 第 4 節之預算框架，並扣除 2026-11-28～29 已完成的女性法袍 6 件 + 1 次綁骨（已花 260，餘 2,850）：

| 類別 | 剩餘待生成項目 | 預估參考積分 |
| --- | --- | --- |
| **P1 玩家完熟與剩餘部件** | 女黑長髮(40) + 女魔法帽(40) + 女性剩餘髮型 `hair_f_03`/`02`/`04`(120，其中 `hair_f_03` 尚未生成，是否本輪生成見 §12 不重複加) + 女板甲 3 件(150) + 男身體/頭(110) + 男 4 髮型(160) + 男板甲與法袍 6 件(300) + 動作文字生成預留(120) | 約 **1,040** |
| **P2 物件／武器／盾／建築** | 既有 **72 件** + AGY v3.0 + 100% `bpy`/GN 程序化 | **0** |
| **P6 場景與光照** | CC0 + GN 變體 + Godot MultiMesh | **0** |
| **P3 人形一般怪** | 7 種 × 30（含 `mob_draugr` 若沿用單圖免費版可省 30） | 約 **210** |
| **P4 非人形一般怪與寵物** | 9 隻怪 × 50（鐵鏽魔像改 P2 省 50）+ 4 隻寵物 × 50 | 約 **600～650** |
| **P5 頭目與災主** | 人形 5 × 55 + 非人形 4 × 75 + 非人形招式 8 × 20（符文魔像改 P2 省 55） | 約 **735** |
| **合計（保守參考價）** | 餘額 2,850 扣除此估計尚餘 **215～265 預備金**（且實扣約 8 折時餘裕更寬鬆） | **2,585～2,635** |

### 10.3 強制安全與記帳閘門

1. **任何會扣分的 Tripo 呼叫**：送出前必列出「資產 ID、MCP 工具名、完整參數、參考積分、目前餘額推估」，經使用者明確回覆「確認」才執行。
2. **固定 `idempotency_key`**：格式 `<id>-<step>-v<n>`，失敗或超時時先查詢、不盲目重送。
3. **記帳**：每次完成後寫入 `art_source/tripo_ledger.csv`，並請使用者核對 Studio 實際剩餘點數補填實扣。
4. **資料安全**：簽名網址（`model_url`）、上傳授權 URL、`object_key` 絕不寫入 log、配方、報告或 git commit。

---

## 11. 附錄：女法師新部件三視圖參考圖 Prompt

> [!TIP]
> 兩組提示詞均嚴格符合 [asset-prompts-pilot.md](../proposals/asset-prompts-pilot.md) 與原創性紅線（不含任何現有遊戲／作品／畫家名稱，16:9 橫排正／左側／背三視圖、`#d9d9d9` 灰底、無陰影平光、空心不畫頭臉）。  
> **操作方式**：到 Gemini 同時上傳既有基準圖 `art_source/ref3d/player/head_f_sheet_v1.jpg`（作合身與頭圍比例依據），貼上對應英文 Prompt 生成，存檔到 `art_source/ref3d/player/` 後給我檢查與跑裁圖預檢。

### 11.1 飄逸黑長髮：`hair_f_long_black_sheet_v1.png`（已拍板：方案 A 淺灰可染色基底；取代過短之 `hair_f_03`）

> 使用者已拍板：**不生過短的舊馬尾 `hair_f_03`**，改為重新生成**具飄逸感與層次髮束的長髮**以充分鍛鍊與完善 pipeline；並採用**方案 A**（生成中性淺灰 `#b8b8b8` 基底，遊戲內女法師預設以 `character_part.gdshader` 染成深黑 `#1c1b20`）。下方 Prompt 已強化「長髮飄逸層次與分束流線」並兼顧 Tripo 實心幾何重建穩定度，可直接複製使用。

**上傳參考圖**：`art_source/ref3d/player/head_f_sheet_v1.jpg`（建議同時加傳 `body_f_sheet_v2.jpg` 作為肩寬與背長比例依據；若只傳一張則以 `head_f_sheet_v1.jpg` 為主）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (a profile facing the left edge of the image), BACK view.
All three are the same subject with the same design, at the same scale, on the same ground line,
evenly spaced, not overlapping, each one fully inside the frame with empty margin around it.
Orthographic look: no perspective distortion, camera at mid-height, no tilt.
The design is left-right symmetric.
Plain flat light-grey background (#d9d9d9). No floor, no cast shadows, no props, no text, no labels,
no arrows, no frame.
Flat, even, shadowless studio lighting. No rim light, no depth of field, no motion blur.
Realistic dark-fantasy style in a Norse setting, physically based materials, matte surfaces with clearly
readable detail and color. Original design, not based on any existing game or artwork.
Wide 16:9 image, highest resolution available.

Use the attached image only as the fit reference: the hair must fit this exact head (the same skull size,
the same hairline, and the same ear position), and it is drawn in the same three views and orientation.
Expand the vertical framing downward enough to show the full length of the flowing long hair down to the
lower-back / upper-waist level, while keeping the head scale identical across all three views.

Subject: ONLY the hair, as a separate wearable hair piece, like a long flowing wig resting on an invisible
head and invisible back.
Do not draw the head, face, ears, neck, shoulders, skin, or clothing, and no faint, ghosted, or
semi-transparent mannequin or silhouette. Where the head and neck would be there is only the plain
light-grey background (#d9d9d9); the opening for the face is completely empty, showing only the interior
back surface of the hair piece.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with richly sculpted strand flow and depth,
  matte finish, and no highlights of any other color (it will be tinted obsidian-black in-engine).
- Flowing yet solid sculpted volumes: shape the long hair into distinct, graceful, gently undulating layered
  locks and tapered ribbons that convey airy movement and elegance—NOT a stiff flat slab. Keep every lock
  thick and solid enough for clean 3D reconstruction: NO hair-thin wispy flyaways, NO alpha transparency.
- The top and crown of the skull are completely solid and closed: NO bare scalp gaps, NO open parting slit.
- Keep the upper crown smooth and close-fitting to the skull (so a mage hat sits cleanly over the crown
  without bulky knots, while the long locks flow freely below the hat brim).
- Leave the eyes and eyebrows clearly unobstructed.
- Flow clearance for rigging and garments: from the nape downward, the long hair cascades gracefully down
  the BACK to lower-back / upper-waist length with a gentle outward S-curve away from the upper back (to
  clear a standing robe collar cleanly), splitting into 3–5 cohesive flowing sculpted layers near the tapered
  ends; two sleek face-framing front locks tuck behind the ear opening and drape softly past the collarbone
  with light tapered motion. Keep shoulder-top areas clear so arms and sleeves move freely.
- No hat, no crown, no hairpins, no metal ornaments.

Hairstyle: long, flowing, wind-kissed Nordic mage hair reaching upper-waist length at the back, with a clean
centre parting, smooth close-fitting crown, graceful cheek-framing side locks draping past the collarbones,
and richly layered, softly billowing sculpted locks cascading down the back with tapered flowing tips.
```

### 11.2 對應魔法帽：`headgear_mage_hat_f_sheet_v1.png`

> **設計對齊既有女法袍**：沿用 `top_robe_f` / `bottom_robe_f` 的視覺語言——可染色的中藍粗紡亞麻布料（`#3f6fa8`，方便與法袍同步換色）、深棕皮革帽帶、復古黃銅北歐結繩紋扣環與暗金色刺繡滾邊，寫實略具重量感與自然布褶（絕非卡通尖錐帽）。

**上傳參考圖**：
- 第 1 張：`art_source/ref3d/player/head_f_sheet_v1.jpg`（合身頭圍依據）
- 第 2 張（可選風格參考）：`art_source/ref3d/player/top_robe_f_sheet_v1.jpg`（對齊布料藍色與暗金刺繡風格）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (a profile facing the left edge of the image), BACK view.
All three are the same subject with the same design, at the same scale, on the same ground line,
evenly spaced, not overlapping, each one fully inside the frame with empty margin around it.
Orthographic look: no perspective distortion, camera at mid-height, no tilt.
The design is left-right symmetric.
Plain flat light-grey background (#d9d9d9). No floor, no cast shadows, no props, no text, no labels,
no arrows, no frame.
Flat, even, shadowless studio lighting. No rim light, no depth of field, no motion blur.
Realistic dark-fantasy style in a Norse setting, physically based materials, matte surfaces with clearly
readable detail and color. Original design, not based on any existing game or artwork.
Wide 16:9 image, highest resolution available.

Use the first attached image only as the head-size fit reference: the inner opening of the hat must fit
comfortably over this head with slight room for hair underneath. If a second image is attached, use it ONLY
as a material and ornament style reference (cloth weave, dark-gold embroidery, weathered leather, antique brass).

Subject: ONLY the hat itself, floating upright at a natural wearing angle on an invisible head.
Do not draw any head, face, hair, neck, skin, stand, or mannequin, and no faint or semi-transparent silhouette.
The underside opening of the hat crown is hollow and empty.

Design rules:
- All dyeable cloth of the hat is one solid mid-blue color (#3f6fa8), matching the cloth of the mage robe.
  No other blue anywhere else on the hat. Leather, metal, and gold trim keep their natural colors.
- Solid, thick, sculpted fabric with realistic stitched seams and subtle natural folds—no paper-thin edges
  that could break during 3D reconstruction.
- Balanced silhouette readable from a 55-degree top-down camera: moderately wide, structured brim (about
  1.8x the head width, not overly huge so it does not clip the shoulders), gently curved and slightly upturned
  at the outer rim so the face remains visible from front and top-down angles.
- Conical pointed crown with a subtle, organic backward bend near the upper tip (natural gravity slouch,
  not overly tall or cartoonishly exaggerated; total hat height about 1.6x head height).
- Details: a fitted dark brown weathered leather band wrapped around the base of the crown, fastened at the
  front-center with an ornate antique brass Norse knotwork buckle clasp; fine dark-gold filigree embroidery
  bordering the outer edge of the brim and tracing the vertical crown seams; subtle fabric wear along the creases.
- No feathers, no floating ribbons, no dangling chains, no glowing magic particles, no gems.
```

### 11.3 生成後人工快速自檢表（送 Tripo 前）

1. **三視角一致性**：正、左側（臉朝左）、背三個視角是同一件，比例與高度對齊同一水平線。
2. **完全無人物殘影**：沒有半透明頭／臉／脖子／假人底座／帽子支架。
3. **無細碎雜物與浮水印**：沒有飄散髮絲、沒有羽毛／飄帶、沒有文字或 AI 浮水印。
4. **顏色乾淨**：帽身布料為一致中藍 `#3f6fa8`；髮型無雜色高光。

---

## 12. 拍板紀錄與剩餘待確認事項

### 12.1 已拍板決策（2026-12-02）

1. **啟動順序**：先不做遊戲內動態換裝；聚焦 **Pipeline A** 把女法師角色（含綁骨與待機／走路／跑步／攻擊［持盾與無盾］／受擊／死亡等完整動作，技能先用攻擊取代）做到完熟，做好後再討論物件量產與場景（且 **Pipeline B 場景已移出本分支，待 `main` 之 6E／6I 合併後另開分支**）。
2. **黑長髮貼圖顏色**：定案 **方案 A**（淺灰 `#b8b8b8` 生成，遊戲內女法師預設染深黑 `#1c1b20`）。
3. **魔法帽來源**：定案 **方案 A**（Gemini 三視圖 → Tripo 多視角，參考 40 積分）。
4. **UV 後端**：本輪不做 UVgami／xatlas 插槽，維持 Blender 內建 Smart UV + `margin=16px`。
5. **`seehiong/blender-mcp-bridge`**：本輪不安裝，全程採確定性背景腳本（`blender --background --factory-startup --python`）。
6. **硬規格**：同意玩家含頭飾 LOD0 預算 **25,000～42,000**；其餘沿用 `05-art-direction.md` 第 5 節。

### 12.2 最終核准紀錄（2026-12-02）

1. **`hair_f_03` vs 飄逸黑長髮**：不生過短的舊馬尾 `hair_f_03`；直接重新生成高難度「**飄逸黑長髮**」三視圖（§11.1）並投入 40 積分以充分鍛鍊與完善長髮次級骨與防穿模管線。
2. **消除人偶死魚眼**：納入 A-3／A-4 必做專項（Phase 1 寫實活眼著色：視角驅動角膜濕潤高光、深色角膜緣 Limbal Ring、下半虹膜焦散反光、球面眼白與眼角微陰影、微眼動與非線性自然眨眼；Phase 2 備案為獨立雙層眼球網格＋眼球骨）。
3. **落盤與動工授權**：已核准，正式落盤至 `phase07-pilot` 的 `docs/plans/phase-07-pipeline-replan.md` 並開始執行 **A-0**。
