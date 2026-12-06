# Core Character Pipeline（角色資產主幹管線規範 v3.0）

> **定位**：本文件為《Echo of Gjallarhorn》**角色管線（`pipelines/character/`）**的精簡主幹單一事實來源（SSOT），與同目錄下的條件觸發規則庫 [Character_Fix_Rules.json](Character_Fix_Rules.json) 及自動化驗收清單 [Godot_Character_QA.json](Godot_Character_QA.json) 共同構成完整閉環。  
> **三管線模組架構**：全案資產規劃為三條獨立模組化管線（皆採同一「主幹 MD ＋ 修復規則 JSON ＋ 自動 QA JSON」三檔結構）：
> - `pipelines/character/` — **角色管線**（玩家模組化角色與 NPC；本文件，已完成女性法師完熟驗證）
> - `pipelines/monster/` — **怪物管線**（人形怪、非人形怪、寵物、頭目；待實戰定案）
> - `pipelines/prop/` — **物件管線**（簡單硬表面由 Blender 自建、複雜造型由 Tripo 生成；待實戰定案）
> - *(場景光照 P6 維持獨立管線，待 `main` 6E/6I 合併後另建。)*
>
> **預算與數值預設**：專案面數、貼圖、PBR 與效能基線集中於 [p1_player.json](../p1_player.json)；特定瑕疵修復嚴禁散寫於本文，一律路由至 [Character_Fix_Rules.json](Character_Fix_Rules.json)。

---

## 1. 強制輸入規格：`character_profile`

任何角色在進入管線前，**必須宣告特徵標籤檔（Profile）**，作為 [Character_Fix_Rules.json](Character_Fix_Rules.json) 與 [Godot_Character_QA.json](Godot_Character_QA.json) 的條件開關，避免將單一角色的修復邏輯過度擬合到不相關的角色上。

### 1.1 推薦掛載方式（內嵌於角色配方）

直接寫於 `recipes/characters/<character_id>.json` 頂層 `"profile"` 區塊（與既有 `run.py` 單一配方單指令無縫整合）；若跨專案獨立執行，亦可存為同結構之 `character_profile.json`：

```json
{
  "profile": {
    "schema_version": "1.0",
    "character_id": "player_f_mage",
    "archetype": "humanoid_modular",
    "gender": "f",
    "height_m": 1.70,
    "hair_physics_mode": "baked_secondary_bones",
    "headgear_fit_mode": "hat_shrink_blendshape",
    "tags": [
      "has_baked_head",
      "has_realistic_face",
      "has_hair",
      "has_long_hair",
      "has_chest_strands",
      "has_dark_hair",
      "has_headgear",
      "has_modular_garments",
      "has_skirt_panels",
      "has_held_props"
    ]
  }
}
```

### 1.2 特徵標籤註冊表（Tag Registry）

| 標籤 (`tag`) | 語意條件 | 啟用的主要規則群組 |
| --- | --- | --- |
| `has_baked_head` | 頭／臉經 Cycles 高模烘焙至低模貼圖 | `RULE_BAKE_BLACK_HOLE_INPAINT` |
| `has_realistic_face` | 需近拍臉部與活眼著色／微眼動／眨眼 | `RULE_REALISTIC_EYES_SHADER` |
| `has_hair` | 角色穿戴獨立髮型網格 | `RULE_SCALP_RECESS_AND_SAFE_MASK` |
| `has_long_hair` | 髮長過頸／過肩（含耳周與背後垂落段） | `RULE_HAIR_FACE_EAR_DECLIP`、`RULE_LONG_HAIR_DAMPED_BACK_BAKE` |
| `has_chest_strands` | 長髮具垂落於鎖骨／胸前之雙側髮束或辮子 | `RULE_CHEST_STRANDS_WEIGHT_AND_TRAIL` |
| `has_dark_hair` | 髮型預設染色或貼圖偏深色（sRGB 亮度 `< 0.25`） | `RULE_DARK_HAIR_SATIN_SHADING` |
| `has_headgear` | 角色需同時相容帽子／頭盔（`cap` 模式頭飾） | `RULE_HAIR_HAT_SHRINK_BLENDSHAPE` |
| `has_modular_garments` | 上衣／下衣／鞋子分件穿脫並共用身體隱藏遮罩 | `RULE_GARMENT_LIMB_REPOSE`、`RULE_GARMENT_HYBRID_SKIN_WEIGHT`、`RULE_ANIM_ARM_DECLIP_UNION` |
| `has_skirt_panels` | 下衣具過膝長袍／圍裙等長下襬（褲類不可加此標籤） | `RULE_SKIRT_SECONDARY_BONES` |
| `has_held_props` | 角色具右手／左手武器或盾牌單臂手持軌道 | 離線逐格朝向座標單臂軌道（`hand_r_*` / `hand_l_*`） |
| `has_cape` | `[v1.1_reserved]` 披風／斗篷（v1.0 禁止） | `RULE_CAPE_RESERVED_V1_1`（目前停用） |

---

## 2. 主幹標準流程（11 站確定性管線）

所有角色與部件一律由單一入口 `python -B tools/pipeline/run.py <recipe.json>` 驅動（支援 `--dry-run`、`--only`、`--from`、`--force` 及遞迴腳本＋Blender 版本雜湊快取，`${WORK}` 依 worktree 名稱隔離）。嚴禁在無配方紀錄下於 GUI 手動修模型。

```mermaid
flowchart TD
    S0["0. Profile 與配方解析 (run.py)"] --> S1["1. 參考圖裁切與姿勢預檢 (prep_ref)"]
    S1 --> S2["2. Tripo MCP 高模生成與下載 (acquire)"]
    S2 --> S3["3. 原料素模＋貼圖五視角審查 (review_raw)"]
    S3 --> S4["4. 正規化對齊與部件貼合 (normalize_fit)"]
    S4 --> S5["5. 分段減面、Smart UV 與 Cycles PBR 烘焙 (conform_bake)"]
    S5 --> S6["6. 逐像素遮罩與眼睛參數產生 (masks_eyes)"]
    S6 --> S7["7. Mixamo 共用骨架綁定與權重淨化 (skin)"]
    S7 --> S8["8. 基礎動作整理、體態修正與離線次級骨烘焙 (anim_build)"]
    S8 --> S9["9. 分檔匯出 GLB、Shape Key 與無損遮罩 (export_split)"]
    S9 --> S10["10. 靜態與幾何硬閘門檢查 (qa_static_matrix)"]
    S10 --> S11["11. Godot 匯入與多視角實機 QA (qa_godot)"]
    S10 -. "斷言失敗 / 退步" .-> FIX["依 Profile 查表觸發 Character_Fix_Rules.json"]
    S11 -. "視覺異常 / 斷言失敗" .-> FIX
    FIX -. "重跑階段與全套回歸 (上限 3 次，退步即回滾)" .-> S10
```

### Stage 1–3：參考圖與 Tripo 高模取得（`prep_ref` → `acquire` → `review_raw`）

1. **參考圖規格（對稱 3 視圖原則）**：
   - 玩家部件為左右對稱設計，一律採 **1 張 16:9 三視圖（正面、左側面、背面）**，由 `tools/tripo/split_sheet.py` 裁切為三張同比例正方形 PNG（不送右視角，避免單視角像素縮水；僅不對稱造型拆兩張 2 視角圖湊齊 4 視角）。
   - A 字站姿、空手、平光無影、`#d9d9d9` 灰底；頭髮與服裝**只畫部件本身（空心無頭身）**；可染色布料統一 `#3f6fa8`，可染色頭髮統一中性淺灰 `#b8b8b8`。
   - **姿勢預檢（0 積分必跑）**：所有服裝參考圖送 Tripo 前必跑 `tools/tripo/check_pose.py`；與基底身體角度差超過 `5°` 須輸出疊圖確認或觸發 `RULE_GARMENT_LIMB_REPOSE`。
2. **Tripo Studio MCP 生成**：
   - 送出前必列出「資產 ID、參數、估算積分」經使用者確認，並附固定 `idempotency_key`（`<id>-<step>-v<n>`）與記錄 `art_source/tripo_ledger.csv`（簽名網址不落地）。
   - 實測定案參數：`tripo_multiview_to_model`、HD `v3.1-20260211`、`texture_quality: detailed`（4K）、`pbr: true`、`delight: true`；身體／頭／上衣／下衣加 `geometry_quality: detailed`，髮型／頭飾／鞋子用 `standard`；輸出正面固定朝 `+X`。
   - 以 `tools/tripo/fetch_model.py` 下載並以 `tools/blender/review_render.py` 輸出四＋一視角素模／貼圖拼圖（右上角自動嵌入原始 `ref_sheet` 縮圖供 B 層還原度核對，目標 `≥ 80%`）。

### Stage 4–6：對齊、保形減面烘焙與遮罩（`normalize_fit` → `conform_bake` → `masks_eyes`）

1. **公制正規化與對齊（`normalize.py` + `fit_part.py`）**：
   - 統一轉為正面朝 `-Y`、腳底原點 `Z = 0`、身高對齊配方 `height_m`（預設 `1.70 m`）、套用所有物件變換（Apply Transforms）。
   - 頭採截尾 ICP 並依脖子半徑最接近高度切接；服裝採相似 ICP 加覆蓋項與層次外推；雙鞋拆開獨立貼地；髮型採固定縮放掃描（頭寬 `1.0～1.35×`）；頭飾採 `headgear_crown_fit`（以光頭＋`1.8 cm` 標準髮腔對齊）。
   - 所有相對座標計算一律以 `height_m`、`head_top_z`、`neck_z`、`head_span` 或 `hat_z_min` 縮放，**禁止寫死單一角色的絕對座標**。
2. **減面、UV 與 Cycles PBR 烘焙（`conform.py`）**：
   - **合併重複頂點先行**：對 Tripo 原始高模先執行 `remove_doubles`，避免減面沿 UV 接縫裂開。
   - **分段保形減面（非強制四邊形重拓撲）**：每次最多減至 `1/10` 並保護臉部／手指頂點（頭 `~5k` 與身 `~8k` 各自減面再 bridge 接頸平滑 `1.5 cm`），控制全角色 LOD0 總三角面於 **`25,000～42,000`**（各部件預算見 [p1_player.json](../p1_player.json)）。**禁止對 Tripo 空心薄殼執行體素重建（Voxel Remesh）**。
   - **UV 與貼圖烘焙**：Blender Smart UV 展開（`margin = 16 px`），以 Cycles GPU（OptiX）由高模烘焙至低模，單部件限 `1` 材質（身體＋頭／上衣／下衣 `2048²`，髮型／頭飾／鞋子 `1024²`）：
     - `BaseColor`（經 Emission 直烤不受光影污染）
     - `Normal`（切線空間 **OpenGL `+Y`**，B 通道均值 `> 0.70`）
     - `ORM`（`R = AO`、`G = Roughness`、`B = Metallic`；AO 獨立以各部件自身高模 `0.2 m` 距離烘焙並設下限 `max(AO, 0.40)`；皮膚粗糙度下限 `0.55`）
   - 若觸發漏烤黑洞條件，依 Profile 執行 [Character_Fix_Rules.json](Character_Fix_Rules.json) 之 `RULE_BAKE_BLACK_HOLE_INPAINT`。
3. **逐像素遮罩與活眼參數（`gen_masks.py` + `gen_eyes.py`）**：
   - **身體 LOD0 UV 鎖定原則**：首件服裝遮罩定案後，`body_head` LOD0 網格與 UV 即鎖定，所有服裝隱藏遮罩與頭皮遮罩共用此 UV 座標。
   - 身體隱藏遮罩（`512²`）：逐 texel 法線投射（外 `2.5 cm`／內 `4.5 cm`、開口保護 `1.5 cm`）。
   - 染色遮罩（`mask_dye`）：依 `#3f6fa8` 色相容差 `±28°` 萃取布料可染區。
   - 頭皮防露遮罩與活眼參數：依 Profile 路由至 `RULE_SCALP_RECESS_AND_SAFE_MASK` 與 `RULE_REALISTIC_EYES_SHADER`。

### Stage 7：共用骨架綁定與權重淨化（`skin`）

1. **基底共用骨架（`skin_transfer.py` + `secondary_bones.py`）**：
   - 每個性別僅上 Mixamo 綁骨一次（65 骨基底、`body_head_mixamo.fbx`），保留 **UV 零變動** 與標準縮放 **`keep_scale: 0.01`**（不可任意轉為 `1.0`，避免破壞 Mixamo 動作 `Hips` 根位移）。
   - 若 Profile 具 `has_skirt_panels` 則於共用模板建立裙片骨（`SkirtFront1/2`、`SkirtBack`）；具 `has_long_hair` 則建立過肩長髮次級骨（`HairBackUpper`、`HairBackLower`，具 `has_chest_strands` 再加 `HairFrontL`、`HairFrontR`，全掛於 `mixamorig:Spine2`）。
   - 建立標準化道具掛點（`socket_hand_r`、`socket_hand_l`、`socket_head`）。
2. **強制權重清理標準（所有可變形網格必過）**：
   - 硬質配件（短／中髮、頭飾、硬甲扣環）100% 剛體綁定單骨（`mixamorig:Head` 等）；服裝與長髮權重依 Profile 調用對應規則卡片。
   - 匯出前對全部蒙皮網格強制執行：**`Limit Total (<= 4)` → `Clean (< 0.01)` → `Normalize All (sum == 1.0 ± 0.005)`**，並斷言未綁權重頂點 `= 0`。

### Stage 8：通用基礎動作與離線次級骨烘焙（`anim_build`）

> **動作範圍硬鎖定**：本管線**只產出通用基礎動作**，**排除技能特效動作**（主動技能由戰鬥端重用攻擊動作＋OneShot 防打斷節流，特效由 VFX 層獨立處理）。

| 動作類別 | 動作 ID 範例 | 來源策略 | 必做處理 |
| --- | --- | --- | --- |
| 待機 | `idle` | Mixamo 乾淨站姿（或 Tripo 動作） | 循環無縫、挺拔體態、平視仰角 |
| 走路 | `walk` | Mixamo 乾淨走路（或 Tripo 動作） | 去水平根位移、`travel_yaw_deg <= 15°` |
| 跑步 | `run` | Mixamo 乾淨跑步（或 Tripo 動作） | 去水平根位移、`travel_yaw_deg <= 15°` |
| 攻擊 | `attack_*`（如 `attack_staff_r`） | Tripo 文字動作（經 `retarget_anim.py` 轉 Mixamo 骨架＋貼地補償）或 Mixamo | 站立全身／移動上半身 `Spine1+` 疊加 |
| 受擊 | `hit_react` | Mixamo 或 Tripo | 短暫 OneShot，不打斷移動 |
| 死亡 | `death` | Mixamo 或 Tripo | 保留倒地位移（`strip_root_xz: false`），停於末格 |

- **通用體態修正（`pose_fix.py`）**：不手調關鍵影格，每格解析矯正 Spine 前傾、頭部平視仰角與手臂微外張；揮動類動作啟用 `RULE_ANIM_ARM_DECLIP_UNION`。
- **離線逐格單臂手持軌道（`has_held_props`）**：在朝向座標逐格以 `staff_hold` 烘焙等長單臂軌道（`<clip>__hand_r_*`、`<clip>__hand_l_*`），避免軀幹前傾與扭轉帶歪法杖或盾牌。
- **離線次級骨烘焙（`secondary_bones.py`）**：依 Profile 觸發 `RULE_SKIRT_SECONDARY_BONES`、`RULE_LONG_HAIR_DAMPED_BACK_BAKE` 與 `RULE_CHEST_STRANDS_WEIGHT_AND_TRAIL`，零執行時物理開銷。

### Stage 9：分檔匯出與 Godot 匯入規範（`export_split`）

- 以 `tools/blender/export_gltf.py` 分檔輸出至目標目錄（WebP 貼圖品質 `90`，明確開啟 `export_morph=True`、`export_morph_normal=True` 以保留 `hat_shrink` 等 BlendShape）：
  - `rig_<gender>.glb`（共用 `Skeleton3D`、掛點、基礎動作與單臂軌道，無 Mesh）
  - `body_head_<gender>.glb`（基底身體＋頭 Mesh，綁同名骨架）＋ 眼睛遮罩與 `eyes.json`
  - `parts/<part_id>.glb`（獨立部件 Mesh）＋ 遮罩 PNG ＋ `.meta.json`
  - `props/<prop_id>.glb`（道具 Mesh，原點在 `grip_center`）
- **Godot 4.7.2 `.import` 硬規格**：
  - `.glb`：`meshes/generate_lods=true`、`skins/use_named_skins=true`。
  - 所有 `*mask*.png`：`compress/mode=0`（無損）、`mipmaps/generate=false`、`detect_3d/compress_to=0`（禁止轉 VRAM 壓縮造成邊緣偏移）。
- **Godot 端組裝（`game/player/pilot_avatar.gd`）**：
  - 分檔部件共用同一 `Skeleton3D`；雙 Shader 架構（`character_body.gdshader` ＋ 統一 `character_part.gdshader`）；`BoneAttachment3D` 掛載道具時套用 `1.0 / socket_scale` 補償 `keep_scale: 0.01`。

### Stage 10–11：自動化質檢、規則修復與防回歸閉環（`qa_static_matrix` → `qa_godot`）

- 靜態 `.glb` 硬閘門、Blender 幾何／權重／角度斷言與 Godot 實機攝影機截圖清單完整定義於 **[Godot_Character_QA.json](Godot_Character_QA.json)**。
- **強制閉環規則**：
  1. 任一檢查點出現程式斷言失敗或 VLM 視覺異常時，**禁止隨意手修模型或盲目重跑**；必須先比對角色 `profile.tags` 與失敗碼，從 [Character_Fix_Rules.json](Character_Fix_Rules.json) 選取符合條件的規則卡片。
  2. 執行規則前必建立該階段輸出的前置快照（Snapshot），調整參數嚴格限於卡片 `[min, max]` 區間內，單張卡片最多重試 **`3` 次**。
  3. 每次修復完成後，必須重跑該階段及所有上游既有 QA 斷言；**若造成任一原本通過的項目退步，立即回滾至修改前快照並報錯暫停**，交由開發者介入決策。

---

## 3. 權責分工與停損原則

- **AI 自動驗收**：面數、貼圖、OpenGL 法線、AO／粗糙度、權重衛生（`≤ 4` 骨／總和 `1.0`）、連通性與零穿透幾何斷言、額頭 RGB 滲色、動作角度與循環連續性、效能 3 次中位數，以及透過 Read 工具實際檢視每張實拍截圖。
- **使用者拍板**：每次 Tripo 扣點確認、參考圖造型美感、寫實北歐風格與染色色感、動作流暢度與遊戲內實際手感，以及新外部軟體安裝同意。
