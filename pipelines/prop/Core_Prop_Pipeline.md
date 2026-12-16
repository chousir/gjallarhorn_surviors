# Core Prop Pipeline（物件／武器／道具／建築資產主幹管線規範 v1.0）

> **狀態**：`v1.0_draft`（依 `05-art-direction.md` §5、`08-asset-pipeline.md` §2.2、`10-agy-props-addendum.md` 及使用者「簡單由 Blender、複雜由 Tripo、優先盤點既有 72 件」原則建立；實測細節將於物件批次整理與首批新建道具實戰後升級為 `active`）。  
> **定位**：與同目錄 [Prop_Fix_Rules.json](Prop_Fix_Rules.json) 及 [Godot_Prop_QA.json](Godot_Prop_QA.json) 共同構成完整閉環（對應原 **P2**）。

---

## 1. 強制輸入規格：`prop_profile` 與三層來源分流

每件物件在進入管線前，必須於配方（`recipes/props/<prop_id>.json`）宣告 `profile` 區塊，決定來源路線、原點規則與面數預算：

```json
{
  "profile": {
    "schema_version": "1.0",
    "prop_id": "weapon_oak_staff",
    "category": "weapon",
    "tier": "A_hero_closeup",
    "source_mode": "existing_library",
    "origin_rule": "grip_center",
    "dimensions_m": [0.16, 0.12, 1.65],
    "logic_footprint": null,
    "tags": [
      "is_held_weapon",
      "has_emissive_crystal"
    ]
  }
}
```

### 1.1 三層來源決策矩陣（簡單 Blender、複雜 Tripo、既有庫優先）

| 優先序 | `source_mode` | 適用物件類型 | 積分花費 | 判定準則 |
| --- | --- | --- | --- | --- |
| **1** | `existing_library` | `%EG_ART_SOURCE%/downloads/gemini_build_assets/` 既有 **72 件**交件中評為「用／調整／擴充」者（如 `05_mage_crystal_staff`、`12_viking_round_shield`、`16_camp_fire_brazier`） | **0** | 直接量測 `.glb` 本身（不信舊 manifest），合格免重做 |
| **2** | `blender_procedural` | **簡單／硬表面／規則幾何物件**：魂晶、碎銀、木箱、支架、礦車軌道、立柱、火把、簡單劍盾與木桿武器、基礎木石圍欄、礦石變體換色 | **0** | 可用確定性 `bpy`／Geometry Nodes 腳本與 CC0 PBR 材質（Poly Haven / ambientCG）穩定建構並一鍵出變體 |
| **3** | `tripo_multiview` | **複雜有機／繁複雕花造型**：號角紀念碑、北歐石雕像、華麗頭目寶箱、精雕符文聖物、扭曲枯樹殘垣、具複雜曲面裝飾的傳奇武器 | **Tripo 積分（送前必確認）** | 具精細有機曲面或繁複浮雕，純 `bpy` 撰寫成本高於生成成本 |

### 1.2 特徵標籤註冊表（Tag Registry）

| 標籤 (`tag`) | 語意條件 | 啟用規則 |
| --- | --- | --- |
| `is_held_weapon` / `is_held_shield` | 掛載於玩家或怪物手部掛點（`socket_hand_r` / `socket_hand_l`） | `RULE_PROP_ORIGIN_AND_AXIS_NORMALIZE`（`grip_center`）＋ `RULE_PROP_SOCKET_GRIP_OFFSET_CALIBRATE` |
| `has_emissive_crystal` | 含自發光水晶／符文核心 | 保留固定第二材質 `mat_crystal_emissive`（舊 `__SKIP_BAKE__` 自動對應） |
| `has_glass_liquid` | 含玻璃瓶或液體 | 保留固定第二材質 `mat_glass_liquid` |
| `aligns_logic_footprint` | 地圖障礙物或可互動建築（箱體／圓柱碰撞由 `ArenaMap` 純邏輯管理） | `RULE_PROP_LOGIC_FOOTPRINT_FIT`（嚴禁帶 `-col` 碰撞體） |
| `use_multimesh` | 掉落物（魂晶／烤肉／碎銀）或大量重複裝飾 | `RULE_PROP_MULTIMESH_DROP_LOD_AND_NO_SHADOW`（`~300` 面＋關閉投影） |
| `has_tier_variants` | 同模型跨品質／礦種換色變體 | 透過貼圖色偏或 Shader 參數輸出，不重生成幾何 |

---

## 2. 主幹標準流程（8 站確定性管線）

```mermaid
flowchart TD
    P0["0. Profile 來源分流與公制規格確認"] --> P1{"source_mode?"}
    P1 -- "existing_library" --> P2A["1A. 直接體檢既有 GLB (不信 manifest)"]
    P1 -- "blender_procedural" --> P2B["1B. Blender bpy/GN 腳本建置＋CC0 PBR (0 積分)"]
    P1 -- "tripo_multiview" --> P2C["1C. 參考圖裁切 → Tripo MCP 生成 (確認扣點)"]
    P2A --> P3["2. 正規化原點、軸向、公制尺寸與清雜物 (normalize)"]
    P2B --> P3
    P2C --> P3
    P3 --> P4{"超過 LOD0 面數或材質上限?"}
    P4 -- "是" --> P5["3. 保形減面、Smart UV 與 Cycles 單材質 ORM 烘焙 (conform_bake)"]
    P4 -- "否 (如既有已達標 LOD0)" --> P6["4. 匯出 GLB 與設定檔 (export_prop)"]
    P5 --> P6
    P6 --> P7["5. 實體 GLB 靜態硬閘門體檢 (qa_static)"]
    P7 --> P8["6. Godot 匯入、55度＋近拍＋手部掛點實機驗收 (qa_godot)"]
    P7 -. "斷言失敗" .-> FIX["依 Profile 觸發 Prop_Fix_Rules.json (上限 3 次，退步回滾)"]
    P8 -. "視覺/握點異常" .-> FIX
    FIX -. "重跑階段與回歸" .-> P7
```

### Stage 1–3：來源取得、原點軸向與公制規格（`acquire` → `normalize`）

1. **原點與方向硬規格（對齊 `10-agy-props-addendum.md` §5）**：
   - **武器**：原點於 `grip_center`（握把中心），刀刃／杖頭朝 **`+Z`**（長度以 1.75 m 角色比例為基準）。
   - **盾牌**：原點於 `grip_center`（背面握把中心），盾面朝 **`-Y`**。
   - **道具、寶箱、火盆、建築、紀念碑、掉落物**：原點於 `bottom_center`（底面中心貼地 `Z = 0`），正面朝 **`-Y`**。
2. **禁止殘留物**：匯出前必移除所有 `-col`／`_col`／`UCX_` 碰撞物件、燈光、攝影機、空物件、`Icosphere` 與 `.001` 雜亂命名，並執行 Apply Transforms（Scale `(1,1,1)`）。

### Stage 4–5：分級面數預算與單材質 ORM 烘焙（`conform_bake`）

| 物件分級 (`tier`) | 範例 | LOD0 三角面預算 | 執行時層級 | 貼圖尺寸 | 材質上限 |
| --- | --- | --- | --- | --- | --- |
| `A_hero_closeup` | 5 種主武器、盾牌 | `3,500～6,000` | Godot 自動 LOD（~1,500） | `1024～2048` ORM | `1`（含特殊材質 `≤ 2`） |
| `B_battlefield_prop` | 寶箱、火盆、旗幟、礦車、熔爐、戰場障礙 | `3,000～6,000` | Godot 自動 LOD（~1,200） | `1024` ORM | `1`（含特殊材質 `≤ 2`） |
| `C_drop_multimesh` | 魂晶、烤肉、碎銀（MultiMesh，關投影） | `500～1,200` | MultiMesh 明確指定 `~300` 面 | `512` ORM | `1`（含發光水晶 `≤ 2`） |
| `D_architecture` | 號角紀念碑、主城建築主體 | `15,000～30,000` | Godot 自動 LOD（~6,000） | `2048` ORM 或 Tile | `1～2` |

- **免重烘快速通道**：若來源 `.glb`（如 `05_mage_crystal_staff.glb` 實測 4,890 面、`12_viking_round_shield.glb` 實測 4,192 面）已落於預算內且貼圖符合 OpenGL `+Y` 與單材質 ORM，**禁止無故降面或重烘**，直接進原點校準與體檢即可。
- **特殊材質保留**：僅允許 `mat_crystal_emissive` 與 `mat_glass_liquid` 兩組固定名稱不併入主 ORM，其餘材質全數透過 Cycles 烘焙為單一 PBR ORM（`R=AO>=0.40`、`G=Roughness`、`B=Metallic`，無烘死光影）。

### Stage 6–8：匯出與 Godot 實機驗收（`export_prop` → `qa_static` → `qa_godot`）

- Godot `.glb` 匯入預設：`meshes/generate_lods=true`（掉落物 MultiMesh 則明確指定 `~300` 面網格並關閉投影）。
- 武器／盾牌必於實機掛載至 `PilotAvatar` 的 `socket_hand_r`／`socket_hand_l`（補償 `keep_scale: 0.01`）拍攝握點特寫；地圖障礙物必檢查視覺外框對齊 `ArenaMap` 邏輯碰撞；全案驗收與退步回滾規則見 [Godot_Prop_QA.json](Godot_Prop_QA.json)。
