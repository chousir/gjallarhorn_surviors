# Core Monster Pipeline（怪物／頭目／災主 3D 自動化主幹管線規範 v2.1）

> **定位**：本文件為《Echo of Gjallarhorn》**怪物管線（`pipelines/monster/`）**之精簡主幹單一事實來源（SSOT），與同目錄下的條件觸發規則庫 [Monster_Fix_Rules.json](Monster_Fix_Rules.json) 及自動化驗收清單 [Godot_Monster_QA.json](Godot_Monster_QA.json) 共同構成完整三檔閉環。  
> **架構目標**：融合「Tripo 高模建模 ＋ 五大體型動作分流（含 `video2rig` 三階段人機協作交接） ＋ 雙軌輸出（一般怪 MultiMesh + UV2 VAT、頭目／災主獨立 `Skeleton3D` + `AnimationLibrary`） ＋ 複雜災主分部件組裝」，嚴格守住 600 隻同屏 60+ FPS 與邏輯／呈現分離紅線。  
> **v2.1 實戰驗證里程碑（2026-12-06）**：首筆類人形試作 `mob_draugr`（灰燼屍鬼）已 0 積分端到端打通並驗收（`check_monster.py` 10/10、`monster_review` 7/7、RTX 4060 `stress_600` 全 600 隻 VAT＋實時 CSM 陰影＋96 屍體池於廢棄礦坑 3 次中位數 **94.4 FPS / GPU 1.83 ms**、灰燼原野 **92.5 FPS / GPU 1.94 ms**）。  
> **嚴格排除邊界**：僅限 Godot 4（GLB/glTF、`Skeleton3D`、`AnimationLibrary`、MultiMesh + VAT）；不包含技能粒子特效（VFX 獨立）與玩家角色專屬規則（戴帽、頭髮分件）。

---

## 1. 強制輸入規格：`monster_profile` 與資料目錄對應

每隻怪物在進入管線前，必須宣告特徵檔（內嵌於 `recipes/monsters/<monster_id>.json` 頂層 `"profile"`，或獨立為 `monster_profile.json`），並與 `data/monsters/*.json` 之 `radius`、`skills[].windup` 同步。`height_m` 是模型本身的高度；進遊戲後的大小只由資料的 `height` 決定（`08-asset-pipeline.md` 第 7.1 節，閘門 `test_gate_monster_recipes`）：

```json
{
  "profile": {
    "schema_version": "2.0",
    "monster_id": "mob_draugr",
    "map_id": "map_ashen_marches",
    "archetype": "humanoid",
    "poly_budget": { "lod0_max": 3500, "horde_lod": 1200 },
    "is_boss": false,
    "is_multipart_boss": false,
    "shared_rig_id": "rig_mob_humanoid_mixamo",
    "expected_rig_scale": 0.01,
    "render_mode": "multimesh_vat",
    "motion_source": "mixamo",
    "video_mode": "single_480p",
    "height_m": 1.70,
    "logic_radius_m": 0.50,
    "tags": [
      "use_vat",
      "uses_corpse_pool",
      "has_emissive_eyes"
    ]
  }
}
```

### 1.1 資產與素材路徑規約（避免觸發 Godot 匯入與授權閘門）

| 資產類型 | 存放路徑 | 備註 |
| --- | --- | --- |
| 怪物配方檔 | `recipes/monsters/<monster_id>.json` | 含 `profile`、`source`、`conform`、`skeleton`、`animations`、`vat`、`export`（由 `tools/pipeline/recipe.py` 驗證） |
| 怪物參考圖 Prompt | `art_source/prompts/maps/map<章>_<名稱>.md` 的「怪物」部 | 依地圖分檔（如 `map01_ashen_marches.md`）；`art_source/prompts/monsters/` 是舊版第一章，保留備查 |
| 一般小怪參考圖 | `%EG_ART_SOURCE%/ref3d/mob/<monster_id>_sheet_v<N>.png`（或 `.jpg`） | 對稱 1 張 16:9 三視圖（前／左／背） |
| 頭目／災主參考圖 | `%EG_ART_SOURCE%/ref3d/boss/<boss_id>_sheet_v<N>.png` | 不對稱四視角拆兩張：`*_sheet_fb_v<N>`、`*_sheet_lr_v<N>`；分件災主加部件後綴（如 `_body`、`_armor`、`_weapon`） |
| Tripo 原始高模 | `%EG_ART_SOURCE%/tripo_raw/<monster_id>/v<N>/model.glb` | 高模不進版控；同一份 `request.json` 另放 `art_source/tripo_raw/<monster_id>/v<N>/` 進版控 |
| `video2rig` 首幀與影片 | `%EG_ART_SOURCE%/monster_videos/<monster_id>/first_frames/<action>.png`<br>`%EG_ART_SOURCE%/monster_videos/<monster_id>/<action>.mp4` | 不進版控，**禁止放進專案的 `assets/`** |
| Godot 成品輸出 | `assets/models/monsters/<monster_id>/`（首筆驗收期放 `assets/models/review/monsters/<monster_id>/`） | 匯出 `lod0/horde .glb`、無損 Half-Float VAT `.exr` 與 `*_vat.meta.json`，並登記 `assets/LICENSES.csv` |

### 1.2 已驗證標準執行鏈（一般類人形小怪 4 指令閉環）

```powershell
# 1. 正規化 + 雙層減面（LOD0 3,000 面 & Horde 1,200 面共用單圖集）+ Cycles GPU PBR/AO 烘焙
D:\blender\blender.exe --background --factory-startup --python tools\blender\monster_conform.py -- recipes\monsters\<id>.json
# 2. Mixamo 65 骨自動適配 + 解剖防跨肢權重清理 + 4 動作重定向 + 站立與死亡貼地校正
D:\blender\blender.exe --background --factory-startup --python tools\blender\monster_rig_anim.py -- recipes\monsters\<id>.json
# 3. 離線烘焙 UV2 Half-Float EXR VAT + 靜態 GLB 匯出 + 鎖定 .import
D:\blender\blender.exe --background --factory-startup --python tools\blender\bake_vat.py -- recipes\monsters\<id>.json
# 4. Godot 匯入 → 確定性靜態 QA → 實機 9 鏡視覺與怪群驗收 → 600 隻壓力基準
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
python -B tools\asset_check\check_monster.py recipes\monsters\<id>.json
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . -- --autotest=monster_review --monster=<id>
D:\godot\Godot_v4.7.2-stable_win64_console.exe --path . -- --autotest=stress_600 --map=deeps --mob-vat=all --mob-shadow=csm
```

---

## 2. 建模、減面烘焙與雙軌面數紅線

1. **Tripo 建模規範（借鏡角色管線實測參數）**：
   - **視角數**：左右對稱怪物採 **1 張 16:9 三視圖（前／左／背）** 保留單視角最大解析度；不對稱頭目／災主採兩張 2 視角圖湊齊 **四視圖（前／左／右／背）**，由 `tools/tripo/split_sheet.py` 裁切補白邊。
   - **Tripo Studio MCP 參數**（扣點前必列出估算積分經使用者確認，附固定 `idempotency_key` 並記帳 `art_source/tripo_ledger.csv`）：
     - 一般小怪（~30 積分）：HD `v3.1-20260211`、`texture_quality: standard`（2K）、`pbr: true`、`delight: true`，**一體成形生成**（含甲冑與毛髮體塊，不分件）。
     - 頭目／災主（~55 積分／件）：HD `v3.1-20260211`、`texture_quality: detailed`（4K）、`geometry_quality: detailed`、`pbr: true`、`delight: true`。
   - **複雜災主分部件組裝（`is_multipart_boss: true`）**：若災主造型繁複（如多重甲冑、巨兵、角冠、漂浮環），改採角色管線的分件模式——主軀體與大型部件分開生成，再於 Blender 以 ICP 對齊並轉移至同一骨架（詳見 `RULE_CALAMITY_BOSS_MULTIPART_ASSEMBLY`）。
2. **減面、UV 與 Cycles ORM 烘焙（`tools/blender/monster_conform.py` 已驗證）**：
   - 固定流程：`remove_doubles(1e-5)` → 清理真非流形邊（`>2` 面共用）與退化面 → **分段保形減面至 `LOD0 = 3,000` 面** → Blender Smart UV（`angle=66°`, `island_margin=0.004`, `pack_margin=0.008`）→ Cycles GPU 烘焙 `1024²` 單圖集 `BaseColor`、`Normal`（OpenGL `+Y`，B 均值 `> 0.70`）與 `ORM`（`R=AO >= 0.40`）＋ `_inpaint_black_bake_holes(0.015)` → **由已展好 UV 的 LOD0 保 UV 減面產出 `Horde = 1,200` 面並共用同一張 `1024²` 圖集（VRAM 減半）**。
3. **面數與材質預算紅線（守住 600 隻同屏 60+ FPS）**：

| 對象 | `render_mode` | LOD0 面數上限 (`poly_budget`) | 怪群切換層 | 單圖集貼圖 | 材質上限 |
| --- | --- | --- | --- | --- | --- |
| **一般小怪（菁英共用）** | `multimesh_vat` | **`2,500～3,500` 三角面** | **`~1,200` 面（共用圖集）** | `1024²` ORM | `1`（發光眼以線性色相遮罩內建於主 shader，0 額外材質） |
| **頭目（4／圖）** | `skeleton_node` | **`25,000～40,000` 三角面** | Godot 自動 LOD | `2048²` ORM | `1`（特殊材質 `≤ 2`） |
| **災主（1／圖，可分件）** | `skeleton_node` | **`30,000～45,000` 三角面** | Godot 自動 LOD | `2048²` ORM | `1～2`（分件合烘或白名單特例） |

---

## 3. 五大體型動作分流路由（Archetype Routing）

```mermaid
flowchart TD
    A0["怪物 LOD0 模型 + monster_profile"] --> A1{"archetype?"}
    A1 -- "humanoid" --> R1["monster_rig_anim.py: Mixamo 65骨自動適配 (0.01)<br/>+ retarget_anim.py 世界空間重定向 (已驗證)"]
    A1 -- "floating_slime" --> R2["禁複雜骨架 (0～3 核心骨)<br/>Vertex Shader 蠕動/擠壓拉伸/前撲"]
    A1 -- "quadruped_arachnid" --> R3["預設: Tripo Rig (20點) + 免費預設動作 + 關鍵影格 JSON<br/>進階: video2rig 三階段交接 / 多足程序化 IK"]
    A1 -- "winged" --> R4["Tripo bird Rig + 免費飛行動畫 + 關鍵影格 JSON<br/>(豁免地面 Ground Snap)"]
    A1 -- "boss" --> R5["獨立骨架 (Mixamo / Tripo / video2rig / 災主分件共用骨)<br/>必含攻擊前搖人工確認點＋事件軌對齊紅圈"]
    R1 --> OUT{"render_mode?"}
    R2 --> OUT
    R3 --> OUT
    R4 --> OUT
    R5 --> OUT
    OUT -- "multimesh_vat (一般怪)" --> V1["bake_vat.py: UV2 Half-Float EXR VAT + 1,200面怪群層<br/>→ EnemyVat MultiMesh (零三角函式/屍體池/零SpringBone)"]
    OUT -- "skeleton_node (頭目/災主)" --> V2["匯出 Skeleton3D + AnimationLibrary + Method Call 軌<br/>→ BossView (同步 BossController 紅圈預警)"]
```

### 3.1 各體型規則細節

- **`humanoid`（類人形：灰燼屍鬼、餘燼投擲者、焦木行者等，已實戰打通）**：
  - 由 `tools/blender/monster_rig_anim.py` 自動讀取 `body_head_mixamo.fbx` 範本（保留 `keep_scale: 0.01`），依網格解剖中心線對稱貼合 65 根骨頭並以 `retarget_anim.py` 世界空間重定向本機 Mixamo 動作（**0 積分、免手動上傳 Mixamo**）；動作選片須避開「空手卻舉杖」的法師動作（如 `pro_magic_pack` 持杖走跑），並對站立／移動／攻擊自動補齊腳底貼地（第 10 百分位 `min_z → 0`）。
- **`floating_slime`（漂浮／軟體／泥怪：灰泥爬行者等）**：
  - **禁止綁複雜骨架（限制 `0～3` 根核心骨）**，改以 Godot Vertex Shader（VAT／MultiMesh 相容）或 `AnimationPlayer`／Tween 實作蠕動、浮動、擠壓拉伸與前傾撲擊。
- **`quadruped_arachnid`（四足／多足異形：焦骨獵犬等）與 `boss` 困難動作**：
  - **預設主路線（免裝大型本機模型）**：使用共用骨架 `shared_rig_id` 或 Tripo `tripo_rig_model`（20 積分）＋免費預設移動動作＋關鍵影格 JSON／Tripo 文字生成動作（20 積分）；多足蜘蛛／蟲類另保留 Godot 程序化 IK 步態分支。
  - **進階選項：`video2rig` 三階段人機協作交接（`motion_source: "video2rig"`）**：
    - **【交接階段 A｜代理準備與暫停】**：載入原型骨架並生成 `creature.json` → 渲染首幀圖至 `%EG_ART_SOURCE%/monster_videos/<monster_id>/first_frames/<action>.png`（預設 `single_480p`）→ 產出含 `static locked tripod camera, no camera movement, solid neutral background, maintain exact character anatomy and textures` 的英文 I2V Prompt → 回報路徑與 Prompt 後立即暫停等待。
    - **【交接階段 B｜人工生片】**：使用者生成影片存入 `%EG_ART_SOURCE%/monster_videos/<monster_id>/<action>.mp4` 後通知繼續。
    - **【交接階段 C｜代理自動接手完成】**：檢核影片穩定度 → 本機執行 `video2rig`（首次須先經使用者同意安裝）→ 去頭尾僵直幀、F-Curve 降噪、循環接縫平滑、權重清理並烘焙 VAT 或匯出 `AnimationLibrary`。
- **`winged`（飛禽／空中怪：焦翅渡鴉等）**：
  - 採 Tripo `bird` 拓撲（20 積分）＋免費飛行動作，豁免地面貼地鎖定（Ground Snap），僅對 `Death` 墜地末幀檢查貼地。

---

## 4. 動作精簡、UV2 VAT 實測規範與效能鐵律

1. **一般小怪強制 4 動作（嚴禁製作 `Hit` 受擊動畫）**：
   - 僅產出：**`Idle`**、**`Move`**、**`Attack`**、**`Death`**（由 `recipe.py` 與 `check_monster.py` 強制檢查）。
   - **受擊反饋統一由 Godot 通用機制執行**：Shader 閃白（`EnemyView` `custom.x`）＋ 邏輯擊退（`EnemyStatuses`），絕不為小怪烘焙獨立受擊影格。
2. **雙軌輸出與 UV2 VAT 關鍵實測規範（`bake_vat.py` ＋ `enemy_vat.gdshader`）**：
   - **必用 UV2 定址**：實測 glTF 匯出沿 UV 接縫拆分頂點（`mob_draugr` LOD0 `1,445 → 4,007` 點、Horde `545 → 1,966` 點），證明 `VERTEX_ID` 必炸；以 `UV2.x = (vi + 0.5) / tex_w` 搭配 `texelFetch` 雙列手動 `mix()` 可 100% 消除跨頂點與跨片段滲色。
   - **必用 16-bit Half-Float OpenEXR（`Raw` 色彩管理儲存）**：Godot 匯入 16-bit PNG 會降階成 8-bit，唯有 EXR 無損鎖定（`compress/mode=0`、`mipmaps/generate=false`、`detect_3d/compress_to=0`）能保留完整正負浮點位移（`FORMAT_RGBAH`）。
   - **必關 `meshes/create_shadow_meshes=false`**：讓實時 CSM 陰影通道直接執行 VAT 頂點位移，避免地面陰影停在靜止姿。
   - **頭目／災主（`skeleton_node`）**：於所有 `Attack` 動作軸建立統一 Godot **Method Call Track** 三事件：**`on_attack_windup`**、**`on_hitbox_enable`**、**`on_hitbox_disable`**，與 `data/monsters/*.json` 的 `windup` 秒數對齊（誤差 `<= 50 ms`；僅驅動視覺／音效，傷害判定維持於 `core/`）。
3. **群聚效能鐵律（RTX 4060 實測最佳實踐）**：
   - 群聚小怪**全面禁用 `SpringBoneSimulator3D`**。
   - **`EnemyVat` 熱迴圈零三角函式**：以 2D 單位向量 `(dir_x, dir_z)` 與一階牛頓反平方根平滑轉向（每幀省下 2,400 次 `atan2/cos/sin`），攻擊動畫改由 `EnemyManager.step_hit_indices` `O(hits)` 觸發，死亡動畫由 `EnemyManager.step_deaths`（只記被打倒的，回收與清場不算）驅動無 `discard` 下沉屍體池（`VatCorpses`，容量 96）。
   - **陰影策略實測結論**：RTX 4060 Forward+ 上 **策略 A（`tuned_csm` ＋ `1,200` 面 Horde LOD，切換門檻 `120` 隻）** 以僅 **`1.83 ms` GPU** 達成 600 隻全動態陰影且 CPU 比 `blob` 更低（94.4 vs 86.4 FPS）；低階 GPU（`GPU > 6.5 ms`）則自動退回 **策略 B（`blob` 貼地圓影，GPU 僅 `1.35 ms`）**。
   - 任何一般怪正式進遊戲前，必須通過 **`stress_600 --map=deeps`** 與所屬地圖 3 次中位數效能基準（平均 FPS `>= 60`、GPU `<= 8 ms`）。

---

## 5. 修復規則與自動化回歸閉環

任何檢查點出現斷言失敗或視覺異常，一律比對 `archetype` 與 `tags` 調用 [Monster_Fix_Rules.json](Monster_Fix_Rules.json)，並依 [Godot_Monster_QA.json](Godot_Monster_QA.json) 執行修改前快照、最多 3 次重試與**退步立即回滾**。
