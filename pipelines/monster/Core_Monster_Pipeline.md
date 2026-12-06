# Core Monster Pipeline（怪物／寵物／頭目資產主幹管線規範 v1.0）

> **狀態**：`v1.0_draft`（依 `04-architecture.md` §5.5、`05-art-direction.md` §4～§5、`08-asset-pipeline.md` §2 & §5 建置之模組化初版；實測數值將於第一隻地圖怪物 `mob_draugr` 與非人形 `mob_boar` 實戰後升級為 `active`）。  
> **定位**：與同目錄 [Monster_Fix_Rules.json](Monster_Fix_Rules.json) 及 [Godot_Monster_QA.json](Godot_Monster_QA.json) 共同構成完整閉環；涵蓋原 **P3（人形一般怪）**、**P4（非人形一般怪與寵物）** 與 **P5（頭目與災主）**，由 `monster_profile.tags` 自動分流渲染路徑（MultiMesh + VAT vs 獨立 `Skeleton3D`）。

---

## 1. 強制輸入規格：`monster_profile`

每隻怪物在進入管線前，必須於配方（`recipes/monsters/<monster_id>.json`）頂層宣告 `profile` 區塊，對齊 `data/monsters/*.json` 中的實體 `id`、`height` 與 `radius`：

```json
{
  "profile": {
    "schema_version": "1.0",
    "monster_id": "mob_draugr",
    "map_id": "map_ashen_marches",
    "rank": "normal",
    "body_plan": "humanoid",
    "height_m": 1.70,
    "logic_radius_m": 0.50,
    "render_mode": "multimesh_vat",
    "rig_source": "mixamo",
    "tags": [
      "is_humanoid",
      "use_vat",
      "has_emissive_eyes",
      "uses_corpse_pool"
    ]
  }
}
```

### 1.1 特徵標籤註冊表（Tag Registry）

| 標籤 (`tag`) | 語意條件 | 分流與啟用規則 |
| --- | --- | --- |
| `is_humanoid` | 雙足人形怪／頭目（屍鬼、墮落侏儒、巨魔、渡鴉女巫等） | Mixamo 綁骨優先（0 積分），備援 Tripo `spec: mixamo` |
| `is_quadruped` / `is_winged` / `is_serpentine` / `is_multi_limbed` | 非人形生物（野豬、狼、渡鴉、蝙蝠、蠕蟲、甲蟲等） | Tripo 對應拓撲綁骨（20 積分）＋預設移動動作＋關鍵影格 JSON |
| `use_vat` | 一般怪（最多同屏 600 隻，菁英共用模型） | 產出 LOD0（2.5k～3.5k）＋怪群層（~1.2k），以 UV2 烘焙 VAT 進 `EnemyView` MultiMesh |
| `use_skeleton_node` | 頭目、災主、寵物（獨立節點播放，不走 VAT） | 保留完整 `Skeleton3D` 與 `AnimationPlayer`，頭目由 `BossView` 同步 |
| `is_boss` | 頭目或災主（`rank: miniboss / boss`） | 25k～45k LOD0、2K 單圖集、招式前搖與打擊幀對齊 `data/monsters/*.json` `windup` |
| `is_pet` | 寵物（進化形態以同模型改縮放、配色、配件） | 獨立節點、待機／跟隨／觸發動作 |
| `asymmetric_silhouette` | 左右不對稱設計（如單手巨錘頭目、殘破武器） | 參考圖改為兩張 2 視角圖（正＋背、左＋右）送 Tripo 4 視角 |
| `has_emissive_eyes` | 55° 戰鬥鏡頭靠發光眼／核心點提昇辨識度 | 保留或附加 `mat_crystal_emissive` / 發光遮罩（上限 2 材質） |
| `has_weapon_socket` | 人形怪或頭目額外掛載武器物件 | 綁定 `socket_hand_r` / `socket_hand_l`（來源走 `pipelines/prop/`） |
| `has_stealth_or_burrow` | 具備隱形或鑽地行為（如幽影屍鬼、蠕蟲） | 支援 `EnemyView` `custom.z` 隱形與沉地偏移 |
| `uses_corpse_pool` | 擊殺時由屍體 MultiMesh 池播完死亡動畫再回收 | VAT 必含獨立 `death` 片段（非循環） |

---

## 2. 主幹標準流程（10 站確定性管線）

**核心差異原則**：不同於玩家模組化切件，怪物一律**一體成形生成（連同甲冑、毛髮、外皮不分件）**，避免怪群 MultiMesh 多材質與換裝開銷；細碎毛髮改為成束實心體塊。

```mermaid
flowchart TD
    M0["0. Profile 與 data/monsters 尺寸校對"] --> M1["1. 參考圖裁切與檢核 (prep_ref)"]
    M1 --> M2["2. Tripo MCP 高模生成與下載 (acquire)"]
    M2 --> M3["3. 原料五視角與原稿對照 (review_raw)"]
    M3 --> M4["4. 公制正規化對齊 height/radius (normalize)"]
    M4 --> M5["5. 保形減面、單圖集 UV 與 Cycles ORM 烘焙 (conform_bake)"]
    M5 --> M6["6. 骨架綁定與權重淨化 (rig_skin)"]
    M6 --> M7["7. 基礎動作整理／重定向／頭目預警對齊 (anim_build)"]
    M7 --> M8{"render_mode?"}
    M8 -- "multimesh_vat (一般怪)" --> M8A["8A. 烘焙 UV2 VAT 貼圖＋怪群低模層 (bake_vat)"]
    M8 -- "skeleton_node (頭目/寵物)" --> M8B["8B. 匯出 Skeleton3D GLB (export_skel)"]
    M8A --> M9["9. 靜態與幾何硬閘門 (qa_static)"]
    M8B --> M9
    M9 --> M10["10. Godot 55度實機＋怪群 stress_600 效能驗收 (qa_godot)"]
    M9 -. "斷言失敗" .-> FIX["依 Profile 觸發 Monster_Fix_Rules.json (上限 3 次，退步回滾)"]
    M10 -. "視覺/效能異常" .-> FIX
    FIX -. "重跑階段與回歸" .-> M9
```

### Stage 1–3：參考圖與 Tripo 高模生成（`prep_ref` → `acquire` → `review_raw`）

1. **參考圖規格**：
   - 對稱怪物採 **1 張 16:9 三視圖（正面、左側面、背面）**；不對稱頭目採 **兩張 2 視角圖（正＋背、左＋右）**。
   - 人形怪畫 **A 字站姿、空手**（方便 Mixamo 自動綁骨）；四足／飛禽／蠕蟲採**四肢或雙翼清楚分開的自然中立姿**，嚴禁肢體黏連。
   - 平光無影、`#d9d9d9` 灰底，無浮水印與文字。
2. **Tripo Studio MCP 參數（扣點前必確認並記帳 `art_source/tripo_ledger.csv`）**：
   - **一般怪／寵物（約 30 積分）**：`tripo_multiview_to_model`、HD `v3.1-20260211`、`texture_quality: standard`（2K）、`pbr: true`、`delight: true`。
   - **頭目／災主（約 55 積分）**：HD `v3.1-20260211`、`texture_quality: detailed`（4K）、`geometry_quality: detailed`、`pbr: true`、`delight: true`。
   - *(註：若 `art_source/tripo_raw/` 已有候選測試模型如 `_test_draugr_free_20261128`，先經 `review_raw` 檢查背面品質，可用則免重生省積分。)*

### Stage 4–5：正規化、預算減面與單圖集 PBR 烘焙（`normalize` → `conform_bake`）

1. **公制對齊**：轉正面朝 `-Y`、腳底原點 `Z = 0`、Apply Transforms；高度與底盤直徑對齊 `data/monsters/*.json` 對應條目之 `height` 與 `radius`（視覺包圍盒不得嚴重偏離邏輯碰撞半徑）。
2. **面數與貼圖預算（對齊 `05-art-direction.md` §5）**：

| 對象 | LOD0 三角面 | 執行時怪群層 | 貼圖（單圖集 ORM） | 材質上限 |
| --- | --- | --- | --- | --- |
| **一般怪（含菁英共用）** | `2,500～3,500` | `~1,200`（`EnemyView` 依在場數切換） | `1024²` | `1`（發光眼／核心特例 `≤ 2`） |
| **寵物** | `3,000～5,000` | 自動 LOD | `1024²` | `1`（特例 `≤ 2`） |
| **頭目／災主** | `25,000～45,000` | 自動 LOD | `2048²` | `1`（特例 `≤ 2`） |

3. **減面與烘焙規範**：先 `remove_doubles` 防 UV 縫裂開 → 分段保形減面（不採體素重建）→ Smart UV（`margin = 16 px`）→ Cycles GPU 烘焙 `BaseColor`（Emission 直烤）、`Normal`（OpenGL `+Y`，B 均值 `> 0.70`）、`ORM`（`AO >= 0.40`）；若出現漏烤純黑洞，觸發 `RULE_MOB_BAKE_DARK_HOLE_AND_AO_FLOOR`。

### Stage 6–7：綁骨與通用動作（`rig_skin` → `anim_build`）

1. **綁骨路線**：
   - `is_humanoid`：優先 **Mixamo**（0 積分、直接下載乾淨動作，保留 `keep_scale: 0.01`）；失敗備援 **Tripo `rig`（`topology: biped`, `spec: mixamo`, 20 積分）** 或 Blender 標準骨架自動權重。
   - 非人形：優先 **Tripo `rig`**（`quadruped` / `bird` / `hexapod` / `octopod` / `serpentine`，20 積分；匯入後必經 `RULE_MOB_TRIPO_RIG_NORMALIZE_CLEANUP` 刪除 `Icosphere` 並還原實際高度）；備援 Blender 程序化骨架。
   - **權重硬標準**：全部頂點強制 `Limit Total (<= 4)` → `Clean (< 0.01)` → `Normalize All (sum == 1.0 ± 0.005)`、`unweighted == 0`。
2. **動作集鎖定（不產出多餘動作）**：
   - **一般怪（`use_vat`）**：僅需 **`move`**（走／跑／跳／飛，循環無縫、去水平根位移）、**`attack`**（近戰揮擊或遠程發射）、**`death`**（倒地停於末格，供屍體池播放）。**受擊閃白與異常狀態色由 Shader 處理，不另做受擊動作**。
   - **頭目／災主（`use_skeleton_node`）**：`idle`、`move`、各招式 `attack_<skill_id>`（前搖與打擊幀須依 `RULE_BOSS_TELEGRAPH_FRAME_SYNC` 對齊 `data/monsters/*.json` 的 `windup` 秒數）、`death`。

### Stage 8–10：VAT / 骨架匯出與實機驗收（`bake_vat` / `export_skel` → `qa_static` → `qa_godot`）

- **VAT 路徑（一般怪）**：`tools/blender/bake_vat.py` 將 `move`／`attack`／`death` 烘焙為無損頂點動畫貼圖（以 **UV2** 定址頂點，嚴禁依賴 `VERTEX_ID`），匯出時關閉 `meshes/create_shadow_meshes` 避免靜止影問題，並接入 `EnemyView` MultiMesh（每幀寫入平滑朝向、`custom.x` 閃白、`custom.y` 異常、`custom.z` 隱形、`custom.w` 片段與起始時間）＋ 屍體 MultiMesh 池。
- **骨架路徑（頭目／寵物）**：匯出標準 `.glb`（`meshes/generate_lods=true`、`skins/use_named_skins=true`），頭目掛載至 `BossView` 與 `EnemyManager` ID 同步。
- **驗收閘門**：全數依 [Godot_Monster_QA.json](Godot_Monster_QA.json) 執行，並強制以 **`stress_600 --map=deeps`**（與所屬地圖 `--map=ashen`）跑 3 次中位數確保 600 隻正式模型效能不退步。

---

## 3. v1.0 待首筆實戰驗證清單（將於 `mob_draugr` 與 `mob_boar` 實測定案）

1. Godot 自動產生的 LOD1 是否與 LOD0 共用頂點（決定 VAT 能否單張共用，或需 `conform.py` 另出 `~1,200` 面網格各自烘焙 VAT）。
2. VAT 網格關閉 `meshes/create_shadow_meshes` 後，即時陰影是否正確跟隨頂點動畫。
3. 600 隻正式怪群下三種陰影方案（調好分割的太陽投影 vs 腳下圓形影子 MultiMesh vs 低模影子代理）的 GPU ms 實測勝出方案。
4. `EnemyView` 每幀寫入朝向與 VAT 時間打包進 `custom.w`（16 float）或擴展 `use_colors`（20 float）的 CPU 成本比較。
5. 一般怪單圖 vs 三視圖生成背面品質，以及 `conform.py` 保形減面 vs `tripo_remesh_model` 的 55° 戰鬥鏡頭觀感對照。
