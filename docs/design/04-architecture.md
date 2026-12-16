# 04 技術架構

> **2026-12-08（D-27，WP6L.2）**：根目錄企劃優先於本檔。被 M-xx 改掉的架構在該段加「2026-12-08 取代／修訂」，寫新做法摘要與負責的 WP；程式在負責的 WP 完成前仍是舊結構，完整的實作說明由那個 WP 寫。新系統一律做成 helper，不放進 `battle.gd`（`phase-06l-doc-sync-cleanup.md` 第 2 節）。

## 1. 技術選型

| 項目 | 選擇 |
| --- | --- |
| 引擎 | Godot 4.7.2 stable（`D:\godot\Godot_v4.7.2-stable_win64_console.exe`） |
| 語言 | GDScript，全面靜態型別 |
| 渲染 | Forward+（需要多個即時動態光源） |
| 基準解析度 | 1920×1080，stretch mode `canvas_items`，aspect `expand` |
| 目標平台 | Windows 桌面，單機 |
| 測試 | GUT |
| 資料格式 | JSON（`data/`），存檔亦為 JSON |

Godot 4.7 的 API 細節一律以官方文件為準，不憑記憶；遇到不確定的類別或方法先查文件再寫。

## 2. 目錄結構

```
project.godot
CLAUDE.md
autoload/        6 個全域單例的腳本（見第 4 節）
core/            純邏輯，不依賴場景樹：公式、Stat、亂數、抽卡、掉落、存檔資料模型
game/            一局遠征的執行期：RunState、導演、怪物、技能、投射物、掉落物、鏡頭
meta/            局外：主城、NPC、背包、精煉、天賦、成就、寵物
ui/              所有介面場景與主題
data/            JSON 資料表
assets/          模型、貼圖、音效、字型、圖示（含 LICENSES.csv）
tests/           GUT 測試（unit/ 與 integration/）
autotest/        腳本化情境（截圖、壓力測試、bot）
tools/           PowerShell、Python 與 Blender 腳本；資產管線在 pipeline/、asset_check/、tripo/、blender/、scene/
pipelines/       各類資產的管線規範與 QA 檔（`08-asset-pipeline.md`）
recipes/         每個資產的配方（管線讀）
art_source/      美術的文字紀錄：提示詞、積分帳、生成請求（含 .gdignore）；原始檔在 %EG_ART_SOURCE%
docs/            規劃書與設計文件
_reference/      只留 .gdignore；參考作品的截圖與影片在 %EG_ART_SOURCE%/_reference
.artifacts/      截圖與報告輸出（不進版控，含 .gdignore）
```

## 3. 核心原則

1. **邏輯與呈現分離**：戰鬥發生在 XZ 平面，邏輯全部用 `Vector2` 運算；3D 節點只讀取邏輯狀態來顯示。換美術不改邏輯。
2. **資料驅動**：任何數值、清單、機率都在 `data/*.json`。程式裡不得出現平衡數字。
3. **公式集中**：所有公式是 `core/formulas.gd` 的純函式，逐一對應 `03-formulas.md` 的章節並有測試；素質換算成角色數值的算式例外，寫在 `data/stats/attributes.json`，由 `FormulaSet` 計算。
4. **可重現**：機率判定都走 `core/rng.gd`，可指定種子。
5. **可觀測**：每筆傷害都帶來源技能 ID，供 DPS 面板與 tooltip 使用。

## 4. Autoload（全域單例）

| 名稱 | 職責 |
| --- | --- |
| `GameData` | 啟動時載入 `data/*.json`，提供依 ID 查詢；驗證不在這裡，在資料閘門（`tests/gates/test_gate_schema.gd` 照 `docs/schema/`）與資料測試（`test_data_schema*.gd`、`test_data_unique.gd`） |
| `SaveManager` | 讀寫帳號與角色存檔、遷移、備份 |
| `EventBus` | 跨系統訊號（擊殺、升級、拾取、成就進度） |
| `Session` | 目前登入的角色、目前場景流程（標題 → 主城 → 遠征 → 結算） |
| `AudioManager` | 音效池與音樂 |
| `AutoTest` | 解析 `--autotest=` 參數並執行情境 |

一局遠征的狀態 `RunState` 不是 autoload，而是遠征場景的子節點，場景結束即釋放，確保局內資料自然重置（S1.1-02）。

## 5. 怪群架構

目標：同時 600 隻怪 + 200 個投射物維持 60 FPS。

- **EnemyManager**：一般怪以「結構陣列」儲存（位置、速度、HP、類型、狀態旗標各一個 Packed 陣列），不為每隻怪建立節點。
- **空間雜湊格**：固定格寬，每幀重建；用於怪物互相推擠、技能命中查詢、接觸傷害。
- **尋路**：以玩家所在格為起點的流場（Dijkstra 距離圖），每秒更新數次；怪物沿流場方向前進，因此室內地圖的牆壁與戶外的樹石都能繞行。飛行怪直接朝玩家前進。
- **渲染**：每種怪一個 `MultiMeshInstance3D`，動畫用頂點動畫貼圖在 shader 內播放，每個實例以 custom data 傳入動畫時間與受擊閃白。灰盒階段用膠囊體走同一條路徑。階段 7 的細節（層級切換、陰影、屍體池、頭目的顯示節點）在 5.5。
- **菁英**（WP3B.4 修訂）：菁英是「強化版一般怪」，行為和一般怪相同，所以**留在 EnemyManager 裡**：`EliteRoster.extend` 替每種一般怪加一個菁英版的種類（ID 加 `_elite`、階級 `elite`、體型／HP／傷害乘上 `平衡區段` 的 `elites` 倍率），每幀迴圈、空間雜湊格、MultiMesh 都沿用，只多一道黃色外框的材質。範圍查詢用的 `max_radius` 在第一隻菁英生成時才調高；流場與障礙物索引照一般怪的最大半徑，菁英對障礙物的碰撞半徑夾在這個值以內。原本這裡寫的是「菁英用完整節點」，改掉的理由：菁英一場會出現十幾隻以上（D-13：寶箱的來源），又沒有自己的行為，不值得另一套系統。
- **頭目、災主**（WP3.5 修訂）：也留在 EnemyManager 裡（階級 `miniboss`／`boss`、行為 `boss`），招式由每隻一個的 `BossController` 下指令（見 5.4）。原本這裡寫「完整節點與骨架動畫」；邏輯放進怪群管理器後，技能的範圍查詢、異常狀態、傷害數字不必另外接一套，階段 7 若需要骨架動畫只另做顯示節點。
- **ProjectileManager、PickupManager、DamageNumberManager**：同樣以陣列 + 物件池實作。

效能退路：若剖析顯示 GDScript 迴圈超出預算，只把該迴圈以 C# 或 GDExtension 改寫，介面不變。

### 5.1 實作現況（WP1.2）

檔案：`core/spatial_hash.gd`、`core/flow_field.gd`、`core/rng.gd`、`game/enemies/enemy_manager.gd`、`enemy_spawner.gd`、`enemy_view.gd`、`enemy_greybox.gdshader`。前四個與 `EnemyManager`、`EnemySpawner` 都是 `RefCounted`，不依賴場景樹；`Arena._process` 依序呼叫 `spawner.step` → `enemies.step` → `enemy_view.sync`。

- **結構陣列**：`positions`、`velocities`、`hp`、`types`、`radii`、`flash_timers`、`attack_timers`，長度固定為 `enemies.capacity`，前 `count` 個有效。狀態旗標陣列等階段 2 有狀態（暈眩、緩速等）時再加。死掉的怪在下一次 `step` 才移除（把最後一隻搬到空位），所以**兩次 `step` 之間索引穩定**，移除之後索引會變；需要跨幀記住某隻怪時（階段 2 的詠唱鎖定）要另外加識別碼。
- **`EnemyManager.step` 的順序**：推進流場 → 處理互相靠近的每一對怪（讓路、推擠）→ 逐隻移動、推出玩家與障礙物、接觸傷害、決定下一步的方向 → 移除死亡的怪 → 重建空間雜湊格。空間雜湊格在 `step` 結束時與位置一致，供下一幀的推擠與外部查詢（`query_circle`）使用。
- **空間雜湊格（`SpatialHash`）**：地圖有邊界，所以是涵蓋整張地圖的密集格陣列，每格一條鏈結串列（`cell_head`／`next_item`）；重建只走一遍所有項目，不配置記憶體。格陣列外圍多一圈空格，取鄰格不必檢查邊界。格寬 `enemies.hash_cell_size` 必須大於「兩隻最大的怪的半徑和 + 讓路距離」（`test_data_schema` 會檢查），成對處理才能只看相鄰格。
- **流場（`FlowField`）**：
  - 格子沿用地圖的可行走格，以「最大的怪物半徑 + `flow_margin`」外擴，所有體型共用一份。
  - 八方向整數 Dijkstra（直走 10、斜走 14、不切角），依成本分桶，不用堆積；只算到離玩家 `flow_radius` 的路徑距離，範圍外的怪直接朝玩家走。
  - **直視判定**：每格另外標記能否直線看到玩家所在格。看得到的怪直接朝玩家走，只有被擋住的才沿流場的八個方向走——否則空地上的怪會排成八方向的星芒狀。判定偏保守，並以 `ArenaMap.segment_clear` 為基準測試。
  - 障礙物外擴範圍內的格子不展開，但會指向相鄰的可行走格，讓貼著牆的小型怪走得出來。
  - **牆邊成本**（WP3A.4）：緊鄰外擴範圍的可行走格多付 `enemies.flow_wall_cost`（12；直走一格 = 10），最短路離牆一格，繞過牆端的怪群從單列變成兩三列（長牆過牆 90% 從 44.5 秒縮短到 31.5 秒，6 個種子平均 49.2 → 30.3 秒）。分桶數 64，牆邊成本夾在 `FlowField.MAX_WALL_COST` 以內。
  - **路徑長度**（WP3A.4）：`lengths`（不含牆邊成本）與 `codes` 一起交換，`distance_at(點)` 回傳到目標格的路徑距離、沒算到時回傳負值；外擴範圍內緊鄰可行走格的格子也有長度。`target_point()` 是使用中結果的目標格中心。
  - **分幀**：每幀展開 `flow_cells_per_frame` 格，算完才與使用中的結果交換；兩次計算開始之間至少隔 `flow_interval` 秒；玩家離目前目標格的中心不到一格就不重算（站著不動時成本為零；WP3A.4 起加了這個遲滯：只看「換格」時，玩家在兩格交界來回晃，目標格每次重算都換邊，兩邊最短路不同的地方怪會原地掉頭打轉）。實測每展開一格約 2 µs。
- **讓路與推擠**（怪群不疊成一團的關鍵；WP3A.3 起為軟碰撞，D-12）：
  - 每隻怪有一個「核心」，兩隻的核心距離 = 半徑和 × `enemies.core_ratio`（0.75）。
  - 讓路（只在核心距離 + `yield_margin` 內）：前面那隻怪上一步的速度比自己慢時，去掉自己朝它前進的速度分量，只留側向的，所以後排會沿著前排滑到空位。同時被兩隻擋住、往哪邊滑都會撞上另一隻時就停下。貼到玩家的怪速度為零，於是一圈一圈往外停下來。
  - 推擠：核心重疊時沿連線推開核心重疊量的 `separation_stiffness`（1.0）；核心以外、身體以內的重疊依深度慢慢推開，速度最多 `soft_separation_rate`（0.5 單位／秒，重疊到核心邊緣時），不超過重疊量。兩者都依重量（半徑平方）分攤。所以空地上的怪會散開，包圍圈裡被後排擠壓時身體重疊到核心為止（200 隻混合怪包圍時身體最深重疊約 29%，任兩隻中心距離 ≥ 核心距離的 0.95 倍）。
  - 只靠推擠而沒有讓路時，200 隻怪會被後排擠壓到重疊 90% 以上（WP1.2 實測）；WP1.2～3A.2 的硬碰撞（讓路在整個身體）最深約 5%，但貼身那一圈站得下的怪太少，被包圍反而安全（`docs/reports/phase-03a-crowd.md`）。
  - 成對處理的範圍是「身體半徑和」與「核心距離 + 讓路距離」的較大者；空間雜湊格的格寬 `hash_cell_size`（1.6）要大於兩隻最大的怪的這個距離（`test_data_schema` 檢查）。成對迴圈只用區域變數（Packed 陣列寫入時複製一次，結束時放回成員）。
- **障礙物碰撞**：`ArenaMap.build_obstacle_index` 記下每格附近有哪些障礙物，`resolve_circle_indexed` 只檢查那幾個；空曠處的怪完全不必呼叫。
- **接觸傷害**（WP3A.3 起看攻擊距離，D-12）：移動仍然走到貼著玩家（距離 ≤ 兩者半徑和 + `contact_range`）才停。攻擊看距離：身體表面到玩家身體表面不超過該種怪的 `attack_range`（`data/monsters/`，沒寫時用 `enemies.default_attack_range` 1.0）、攻擊間隔到了（`attack_interval`，沒寫時用 `enemies.contact_interval`）、沒被凍結或暈眩、看得到玩家，就打一下，所以第二排也打得到。視線用 `ArenaMap.line_of_sight`，只在怪所在的格子靠近障礙物、或距離超過「最大半徑 + 一格」時才檢查。`EnemyManager.step_hits` 是這一步每一下的原始傷害清單（`step_hit_types` 是同索引的怪物種類），由玩家端（WP1.3 起）套用承傷公式。量測與驗收在 `tests/integration/test_crowd_pressure.gd`。
- **顯示（`EnemyView`）**：每種怪一個 `MultiMeshInstance3D`，實例數固定為容量、以 `visible_instance_count` 控制畫出幾個。每幀把位置與閃白寫進各種類的 `PackedFloat32Array` 再整塊指定給 `MultiMesh.buffer`。Godot 4.7.2 實測的格式：每個實例 16 個 float，前 12 個是 3×4 變換矩陣（逐列排列，位移在第 3、7、11 個），後 4 個是 custom data；`custom.x` = 閃白程度。`custom_aabb` 設為整張地圖，引擎不必每幀重算包圍盒。headless 下 `buffer` 讀回來是空的，但設定不會出錯。
- **生成器（`EnemySpawner`，階段 1 用）**：在「畫面照到的地面範圍（`FollowCamera.view_bounds`）往外 `view_margin`」之後、寬 `band_width` 的矩形環帶上生成；生成率 = `base_rate + rate_growth_per_minute × 分鐘`，場上達 `max_alive` 就停。`spawn_batch` 不看生成率與上限，供情境直接指定數量。階段 3 由生成導演與波次表取代。
  - **生成點要走得到**（WP3A.4）：`is_reachable` = 流場算得到這一點，而且路徑距離 ≤ 直線距離 × `max_path_ratio`；流場還沒有結果時不檢查。
  - **回收**（WP3A.4）：`EnemySpawner.step` 每一步依 `count × delta ÷ recycle_check_interval` 輪流檢查一部分怪（游標循環），條件見 `03-formulas.md` 第 19 節，以 `EnemyManager.relocate` 搬走（保留 HP 與識別碼，清掉速度、異常狀態）。每隻怪的回收紀錄（`offscreen_since`、`best_path`、`progress_at`）放在 `EnemyManager`，移除時跟著搬。`enabled = false` 時不生成也不回收；沒寫回收欄位時不回收。成本在 `Battle` 的「生成」計時裡（200 隻時平均每步 0.066 ms），不佔怪物邏輯。
- **實測耗時**（`horde_200`，本機，站著不動為主）：200 隻平均 0.65 ms；600 隻平均 1.9 ms、最大 4.3 ms（成對處理約佔三分之二）。正式的效能關卡在 WP1.4。

### 5.2 實作現況（WP1.3）

- **`Battle`（`game/arena/battle.gd`，RefCounted）**：一場戰鬥的全部邏輯，擁有 `motor`、`run`、`enemies`、`spawner`、`projectiles`、`pickups`、`damage_numbers`、`attack`、`hits`。`Arena._process` 依序呼叫 `battle.move_player` → 鏡頭跟隨 → `battle.step(delta, 畫面範圍)` → 各顯示的 `sync`。`step` 內的順序：生成 → 怪物移動與接觸傷害 → 玩家承受接觸傷害（死亡就停）→ 普攻 → 投射物 → 結算這一步的每一下傷害（傷害數字、累計傷害、擊殺、掉魂晶）→ 魂晶 → 經驗與升級 → 計時。死亡後 `step` 不再推進任何東西。因為不依賴場景樹，`tests/integration/test_battle_level_up.gd` 能以固定 delta 與種子跑完整的一局。
- **`RunState`（`game/run/run_state.gd`）**：本局等級、經驗、HP、計時、擊殺、各技能 ID 的累計傷害。第 4 節原本寫「RunState 是遠征場景的子節點」；目前是 `Battle` 擁有的 RefCounted，場景重新載入時一起釋放，效果相同（局內資料自然重置）。階段 3 若需要節點再包一層。
- **`HitLog`**：攻擊端以 `strike` 扣怪物 HP 並**在當下**記下位置與種類（怪物死後下一步就被移除、索引會變），`Battle` 統一結算。同一步內後面的攻擊看得到前面打死的怪已經死了。
- **`BasicAttack`**：冷卻中才倒數；射程內沒有看得到的敵人（D-10）時停在就緒，不累積出手次數。攻擊方向 `aim` 與移動朝向分開。近戰（WP3A.1 起 `melee_single`，D-09）：依 `Targeting.best_targets` 打前 1 + 數量詞條個不同目標，每個目標各自判定爆擊；打到的位置記在 `last_targets`，`Battle` 據此放一道朝目標的光束特效。投射物（魔力彈，WP3B.2）：1 + 數量詞條發全部鎖定同一個目標，`shot_angle` 算每發偏離中線的角度、`shot_delay` 算先直飛多久，追蹤交給 `ProjectileManager`。普攻的被動（WP3B.2）：`set_passive(資料, 等級)`／`apply_passives`（資料在 `GameData.passives`）；橫掃的扇形判定是 `ArcShape.targets`（`game/skills/arc_shape.gd`，只做幾何），波及的命中以 `HitLog.mark_splash` 標記，`SkillCaster.apply_gods` 略過它們；貫穿魔彈加在 `pierce_chance()`。
- **`ProjectileManager`**：以「這一步的起點到終點」的線段找沿途第一隻怪（`EnemyManager.query_segment`），長幀不會穿透；障礙物用 `ArenaMap.segment_clear`，只在終點格附近有障礙物或邊界時才呼叫（沿用 `EnemyManager` 建立的障礙物索引）。階段 1 命中即消失。容量滿了放棄新的發射。追蹤（`set_last_homing(識別碼, 轉向速率, 直飛秒數, 係數)`）：直飛時間過了才轉向；係數 > 0 時每秒最多轉 max(轉向速率, 係數 × 速度 ÷ 離目標的距離)（魔力彈，WP3B.2），係數 0 是固定速率（英靈彈）；目標死亡、或貫穿過目標之後不再轉向。
- **`PickupManager`**：進入磁吸半徑就一直飛向玩家並加速，這一步飛得到就直接拾取（不會飛過頭）。容量滿了把新經驗併入既有的魂晶（輪流），經驗不遺失。
- **`DamageNumberManager` + `DamageNumberView`**：固定數量的格位輪流使用（滿了覆蓋最舊的），顯示端是同樣數量的 `Label3D`，格位被重新使用時才改文字。
- **顯示**：`ProjectileView`（一個 MultiMesh）、`PickupView`（每個顏色階級一個 MultiMesh）、扇形（一個 `MeshInstance3D`，WP3B.2 起由「有橫掃被動的揮砍」觸發，`BasicAttack.cleave_count`：半徑 1 的網格以 `scale` 放大到當時的範圍）、`BattleHud`（程式建立的 CanvasLayer：經驗條、等級、計時、擊殺、HP、結算面板與兩個重新開始按鈕）。
- **職業選擇**：`Arena.requested_class_id`（重新開始與情境用，用過即清空）→ 命令列 `-- --class=<ID>` → `Arena.class_id`（預設 `swordsman`）。重新開始 = 設定 `requested_class_id` 後 `reload_current_scene`。
- **情境開關**：`battle.combat_enabled`（玩家是否攻擊）、`battle.player_damage_enabled`（玩家是否受傷）、`arena.autopilot`（設定 `KiteBot` 後取代鍵盤輸入）。

### 5.3 實作現況（WP2.2：傷害管線與異常狀態）

- **`CharacterStats`（`core/stats/character_stats.gd`）**：`StatBlock` + 依資料檔的算式（`FormulaSet`）換算的衍生數值（ATK、MATK、基礎攻擊力、急速、爆擊、二重詠唱、迴避、最大 HP、普攻間隔、詠唱時間、自然回復、治療倍率）與護甲、減傷、DEF%。衍生數值依 `StatBlock.version`（修正每變動一次加 1）快取，素質或裝備沒變時不重算；普攻間隔每一幀都會問，同一個輸入只算一次。建立時放入素質（階段 4 之前用 `data/classes/` 的 `default_attributes`）、職業基礎護甲、暫用武器（`starter_weapon`，來源 `starter_weapon`，階段 5 移除）。
- **`DamageCalculator`**：玩家對怪物的單次傷害（第 3 節，含爆擊判定）；目標易傷在 `HitLog.strike` 乘上。
- **兩個亂數來源**：`Battle.rng`（生成等世界事件）與 `Battle.combat_rng`（爆擊、迴避等判定，種子 = `rng.seed` + 7919）。分開的理由：判定次數改變時不會打亂生成序列。情境改了 `rng.seed` 後要呼叫 `battle.reseed_combat()`。
- **DamageEvent**：規劃書寫的「`DamageEvent`（來源技能 ID、基礎值、是否爆擊、傷害類型、目標）」以 `HitLog` 的一列表示（`positions`、`amounts`、`sources`、`crits`、`damage_types`、`types`、`killed`），不為每一下配置物件。傷害類型：`TYPE_PHYSICAL`、`TYPE_MAGIC`、`TYPE_DOT`。
- **玩家承傷**：`Battle._take_hits`（WP3.5 起也處理敵方投射物與預警範圍；迴避 → 護甲 → 減傷上限 60% → DEF%，最低 1）。自然回復每步 `run.heal(regen × delta)`；吸血在 `_resolve_hits` 以直接命中的總傷害計算。
- **`EnemyStatuses`（`game/enemies/enemy_statuses.gd`）**：與 `EnemyManager` 同索引的結構陣列（持續傷害 3 種 × 剩餘時間／每跳傷害／下一跳／來源，緩速、凍結、暈眩、易傷、擊退，旗標）。`EnemyManager.spawn` 重設、`_flush_removals` 搬移；`_advance_all` 只在旗標不為 0 時讀速度倍率、能否行動、擊退位移。倒數與持續傷害由 `Battle` 在 `enemies.step` 之後呼叫 `statuses.tick(delta, enemies, hits)`，持續傷害的每一跳都經過 `HitLog.strike`，所以會觸發閃白、傷害數字、擊殺、掉魂晶，並記在施加它的技能底下。規則見 `03-formulas.md` 第 9.1 節。 **2026-12-08 取代（M-37，WP6M.2、6M.3）**：持續傷害改成 4 種（加凍傷 `frostbite`）、各自 1～10 層（每種多一個層數陣列），跳傷間隔吃急速；滿層與陣亡的爆散效果做成 helper。規則在 `03-formulas.md` 第 9.1 節的框。
- **顯示**：`EnemyView` 把旗標寫進 custom data 的第二個分量，`enemy_greybox.gdshader` 依優先順序上色（凍結冰藍 > 暈眩黃（閃爍）> 燃燒橘 > 毒綠 > 流血暗紅 > 緩速淡藍 > 易傷紫）。傷害數字分四種：一般、爆擊（金色、放大 1.4 倍）、持續傷害（橘色、縮小）、Miss（淡藍文字，翻譯鍵 `UI_COMBAT_MISS`）。

### 5.4 實作現況（WP3.5：生成導演、行為、頭目、事件）

- **怪物名單依地圖**：`GameData.map_monsters(地圖 ID)` 回傳地圖 `monsters` 列的一般怪加上 `bosses` 的頭目（依 `data/monsters/` 的順序；沒寫 `monsters` 的地圖拿全部）。`Battle` 以它建 `EnemyManager` 的種類，所以 `map_test_arena` 仍只有三種測試怪、回歸數字不變。`Arena.map_id` 預設 `map_ashen_marches`，`--map=<ID>` 或 `Arena.map_override` 可換；情境基底 `AutoTestScenario` 預設換成 `map_test_arena`（舊情境不受影響），新情境要用灰燼原野時自己設定。
- **移動方式與技能**（`EnemyAbilities`，`game/enemies/enemy_abilities.gd`，WP6A.6 起）：與 `EnemyManager` 同索引的結構陣列（像 `EnemyStatuses`）。資料是怪物的 `move`、`skills`、`traits`，載入時由 `MonsterAbilities`（`core/data/monster_abilities.gd`）依 `data/monsters/abilities.json` 展開（id 或中文名、參數覆寫；寫錯是載入錯誤），特性寫成 `cc_resistance`、`knockback_immune`、`group_size` 等欄位給原本的讀者。每種怪：移動方式（`MOVE_*`）、最多 4 格技能（`SKILL_CHARGE`／`SKILL_SHOOT`／`SKILL_CAST`）與參數、熱迴圈旗標 `type_active`、`type_shot_slot`、`type_wall`；每隻怪：`phases`、`phase_timers`、`phase_velocities`、每格技能的冷卻、待放的預警招式（`spawn`／`relocate` 重設、`_flush_removals` 搬移）。`_advance_all` 先算出追擊速度，`type_active` 的才呼叫 `abilities.behave` 修正——追擊又沒有技能的怪熱迴圈只多查表。會射擊的怪攻擊不進 `step_hits`，改進 `step_shots`（位置）／`step_shot_types`，由 `Battle` 用 `HostileProjectiles` 發射。一般怪的預警招式在 `behave` 裡記下，`Battle._step_hostile` 在頭目之後呼叫 `abilities.step_casts(battle, delta)`，用 `MonsterCast` 放（同時預備中的最多 `enemies.cast_limit` 個）。`command(索引, 速度, 秒數)` 讓 `type_active` 的怪照指定速度走一段時間（預警招式的預備、衝鋒、撲擊）。`speed_scale`（緩和期 ×0.6）與 `hp_scale`（波次表的 HP 成長）是整體倍率；`scale_types` 套難度倍率。
- **頭目與災主留在 `EnemyManager`**（取代第 5 節原本的「完整節點與骨架動畫」）：階級 `miniboss`／`boss`（碰撞用 `WALL_BIG`），所以技能的範圍查詢、受擊、異常狀態、傷害數字、HP 全部沿用；頭目不被回收、對牆用 `resolve_circle`（半徑夾在 `boss_wall_radius`），`_push_from_big` 把身邊的小怪推到核心外。招式由 `BossController`（`game/enemies/boss_controller.gd`，每隻一個，存識別碼不存索引）驅動：追擊 → 預備（在 `HazardField` 畫預警、用 `command` 停住）→ 結算 → 硬直，輪流使用 `data/monsters/` 的 `skills`；預備與出招由 `MonsterCast`（`game/enemies/monster_cast.gd`）執行，一般怪的預警招式也用它。外觀到了階段 7 若需要骨架動畫，再為頭目另做顯示節點，邏輯不動。
- **`HazardField`**（`game/enemies/hazard_field.gd`）：預警範圍（圓、扇形、長條），預備時間到才對玩家結算一次（`step_hits`），結算後留 0.25 秒再移除。**`HostileProjectiles`**（`game/combat/hostile_projectiles.gd`）：敵方投射物的結構陣列，對玩家做圓形判定，被障礙物（`line_of_sight`）擋住、飛出地圖就消失。`Battle._take_hits` 統一處理怪物接觸、敵方投射物、預警範圍三種來源的傷害（迴避 → 護甲 → 減傷 → DEF%）。
- **`SpawnDirector`**（`game/enemies/spawn_director.gd`）與 **`EventDirector`**（`event_director.gd`）：規則見 `03-formulas.md` 第 19 節。地圖有 `waves` 時 `Arena` 建立 `SpawnDirector` 掛在 `battle.director`，它把 `spawner.auto_spawn` 關掉（`EnemySpawner` 仍做位置、「走得到」的檢查與回收）。`Battle.step` 有導演時呼叫 `director.step`，之後 `_step_hostile`（發射遠程怪的箭 → `director.step_bosses` → `enemies.abilities.step_casts` → 敵方投射物 → 預警範圍）。`EventDirector` 以 weakref 指回導演避免循環參照。公告（頭目登場、圍攻潮預告等）寫進 `director.history`，`EventHud` 依自己讀到的位置往後讀。`spawning_enabled = false` 停掉所有生成（情境用）；`place_boss` 直接放一隻頭目（情境與測試用）。
- **2026-12-08 取代與新增（M-45～M-48；`03-formulas.md` 第 19、30、31 節的框）**：
  - `EventDirector`（`game/enemies/event_director.gd`）的號角與火盆由 WP6O.2、6O.3 改寫成事件排程 v2：固定時段、離頭目生成 40 秒就平移、開局 6 座火盆；`events` 缺欄位照舊行為的相容分支刪除。
  - 金袋侏儒（WP6O.4）：留在 `EnemyManager` 裡，新增「命中次數」模式（不看 HP、5 下就死、0.25 秒受擊間隔）與逃竄 AI 的移動類型；資料在新檔 `data/monsters/events.json`。
  - 場地互動物件（WP6O.5～6O.7）：新的管理器 `game/arena/map_interactables.gd`，自己管物件池，**不進** `EnemyManager`、不被自動索敵；玩家的每條命中路徑都要對它做 XZ 圓形檢查。
  - 灰泥亡語泥坑（WP6O.1）：新的死亡效果類型寫在 `abilities.json`，由 helper 處理（同場最多 24 灘），玩家的移速倍率和水坑一起算。
  - 局外碎銀（WP6O.4）：戰鬥中累計，結算時由 `Session.settle_expedition` 加進帳號的 `silver`。
- **`DifficultySettings`**（`core/difficulty.gd`）：五個滑桿的位置與倍率、戰利品加成；`SpawnDirector` 建立時套用（`scale_types`、生成率、事件）。滑桿 UI 在階段 4。
- **顯示**：`ThreatView`（`game/enemies/threat_view.gd`，Node3D）畫敵方投射物（一個 MultiMesh）、預警範圍（每個範圍一個外框 + 隨進度放大的內圈，物件池）、定點防守的烽火圈。`EventHud`（`ui/hud/event_hud.gd`）：橫幅、圍攻潮預告時畫面邊緣閃紅（shader）、頭目名稱與 HP 條（災主優先）、定點防守的進度。
- **通關**：`RunState.cleared`；擊殺災主時由 `SpawnDirector.step_bosses` 設定，`Battle.is_over` 視為結束，結算標題換成「遠征成功」。

### 5.5 階段 7 的顯示（2026-11-28 規劃，D-19）

標【需實測】的項目在 WP7.4、WP7.7 驗證；邏輯（5.1～5.4）都不動。

- **一般怪的 VAT**：`EnemyView` 換成正式網格後，動畫用頂點動畫貼圖（VAT）在 shader 內播放。用 UV2 定址頂點，不用 `VERTEX_ID`（匯入時頂點可能被重排）。
  - 實例資料：custom data 目前 x = 閃白、y = 異常狀態旗標、z = 隱形、w 空著。動畫片段與開始時間打包進 w；不夠時開 `use_colors`（每個實例 16 → 20 個 float），在 WP7.4 量 CPU 成本。
  - 朝向：變換矩陣目前只寫位移。正式模型要每幀寫朝向（依速度方向，轉向要平滑），要量成本。
  - 屍體池：怪死掉當幀就從 `EnemyManager` 移除（索引會變），所以死亡動作由另一個 MultiMesh 的屍體池播放。池裡記位置、朝向、種類、開始時間，播完回收。
- **怪群的層級**：MultiMesh 的 LOD 是整個節點一起選，依包圍盒最靠近鏡頭的點（Godot 官方文件）。`custom_aabb` 是整張地圖，所以自動 LOD 永遠是 LOD0。對策：
  - 每種怪準備兩個網格：LOD0（菁英用）與怪群層級（約 1,200 面）。`EnemyView` 依該種類的在場數量切換 `MultiMesh.mesh`，門檻寫在資料裡。
  - 怪群層級的來源：匯入後處理腳本取出 Godot 自動產生的 LOD1 索引，另存成網格【需實測：API】。如果層級只換索引、頂點相同，VAT 可以共用【需實測】。做不到時由 `conform.py` 直接輸出兩個網格，各自烘焙 VAT。
  - VAT 網格要關掉匯入選項 `meshes/create_shadow_meshes`：影子網格可能沒有 UV2，陰影會停在靜止姿勢【需實測】。
- **陰影**：怪群 MultiMesh 目前會投影。WP7.4 比較三種：
  1. 調整後的太陽陰影分割，照常投影
  2. 關掉投影，改用腳下的圓形影子（另一個 MultiMesh）
  3. 只投影用的低模代理（`SHADOW_CASTING_SETTING_SHADOWS_ONLY`）

  掉落物、投射物、傷害數字、地圖裝飾維持不投影。
- **掉落物**：`PickupView` 每個階級一個 MultiMesh。換成正式網格時固定用約 300 面的層級（同樣是明確指定）。 **2026-12-08 修訂（M-33，WP6N.3）**：戰場上的永久裝備依 9 個品類（單手劍、雙手劍、法杖、盾、頭飾、上衣、下衣、鞋子、飾品）各用一個共用造型、依品質發光；卡片統一一個造型、發橘光。WP6N.3 先做灰盒，正式模型在階段 7。
- **頭目與災主（`BossView`）**： **2026-12-08 修訂（M-45，WP6O.1）**：高度照 `monster.md`（頭目 3.2～5.8 公尺、災主 4.8～9.5 公尺），只改外觀（縮放、血條位置、外框），碰撞半徑不動；要放大碰撞在 6H.5 用對戰 bot 量過再決定。
  - 邏輯留在 `EnemyManager`（5.4 不變）；顯示改成每隻一個有骨架的場景（25,000～45,000 面，不走 VAT）。
  - `BossView` 依識別碼同步位置與朝向；`EnemyView` 對頭目種類不畫。
  - `BossController`／`MonsterCast` 的「預備」「出招」「硬直」轉成動作狀態，前搖的長度對齊預警的預備秒數。
  - 閃白與異常狀態的顏色用同一套 shader 參數。
- **玩家**（**2026-12-08 取代（D-28、M-27）**：原本「依裝備組裝部件」作廢）：每個職業一套固定服裝（`classes.md` §1.4 的 `set_plate`、`set_robe`，部件共用骨架），換護甲、下衣、鞋子不改服裝模型，創角的染色是材質參數；隨裝備換模型的只有武器、盾、頭飾（之後施作）與頭髮。自動 LOD 對它有效：近拍畫 LOD0，戰鬥鏡頭自動降層。
- **效能監看**：`perf.json` 補 `Performance` 的 VRAM、Draw Call、總面數（`06-acceptance.md` 第 3 節）。

## 6. Stat 系統

```
StatBlock
  ├─ get(stat_id) -> float           依修正值計算最終值
  ├─ add_modifier(Modifier)
  └─ remove_by_source(source_id)

Modifier { stat_id, kind: FLAT | ADD_PCT | MULT, value, source_id, source_kind }
source_kind: BASE | ATTRIBUTE | EQUIPMENT | CARD | TALENT | RUN_LEVEL | RUN_ITEM | GOD | BUFF | PET
```

最終值 = `(Σ FLAT) × (1 + Σ ADD_PCT) × Π MULT`。因為每個修正值都帶來源，tooltip 能列出「強化」「天賦」各貢獻多少（SV-05）。

實作（WP2.1）：`core/stats/modifier.gd`（`Modifier`，`Kind`／`SourceKind` 列舉與 `flat`／`add_pct`／`mult` 建構函式）、`stat_block.gd`（`StatBlock`）、`stat_ids.gd`（`StatIds`，所有數值 ID 的常數）。`get` 是 `Object` 內建方法不能覆寫，所以取值叫 `value_of(stat_id)`；另有 `total_of`、`modifiers_of`、`contribution_by_source_kind`（tooltip 用）。最終值依數值 ID 快取，增刪修正時只清該數值。素質換算成 ATK／MATK 等衍生數值不在 `StatBlock` 裡，由 `CharacterStats` 依 `data/stats/attributes.json` 的算式（`FormulaSet`）計算，依 `StatBlock.version` 快取。

## 7. 技能框架

- `data/skills/<職業>/*.json` 定義：ID、職業、標籤、基礎倍率、基礎冷卻、基礎詠唱、射程、數量、可用詞條、是否基礎技能、對應神祇。
- `game/skills/skill_instance.gd`：本局持有的技能實例，保存等級、已取得詞條、冷卻計時、累計傷害。
- `game/skills/behaviors/`：每個標籤一個行為基底（單體、多目標、投射物、範圍、控制、區域、環繞、增益），個別技能繼承並覆寫。
- 施放流程：冷卻完成 → 索敵（菁英／頭目／災主優先）→ 有詠唱則鎖定目標並顯示預警 → 發動 → 判定二重詠唱 → 進入冷卻。
- 神祇以「技能修飾器」實作：掛到技能實例上，覆寫特定掛點（發動前、命中時、擊殺時）。

實作現況（WP2.3）：

- **資料**：`data/skills/<職業>/<id>.json`（`GameData.skills`）：`id`、`class`、`tags`、`behavior`（行為基底）、`scaling`、`base_multiplier`、`base_cooldown`、`base_cast`、`cast_threshold`（`single`／`area`，決定 DEX 100 或 150 瞬發）、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`（行為需要的數量、半徑、持續時間、速度……）、`on_hit`（命中時的異常狀態：`status`、`multiplier`／`factor`／`amount`／`distance`、`duration`、可選的 `chance`）。`data/draft/level_up.json 的 tags`：S1.5-04 的「標籤 → 可抽詞條」表與行為基底清單，資料測試據此檢查 `affix_pool`。
- **`SkillInstance`**（`game/skills/skill_instance.gd`）：等級、詞條合計、冷卻、詠唱與鎖定（怪物的唯一識別碼 `EnemyManager.uids` + 最後已知位置）、持續效果的剩餘時間；有效數值（倍率、冷卻、詠唱、射程、數量、範圍、持續時間、速度）都在這裡依詞條算出，行為不必知道詞條。
- **`SkillCaster`**（`Battle.skills`）：最多 4 格（S1.5-03）；施放流程如上；二重詠唱用 `combat_rng`；`apply_on_hit` 在投射物結算之後，對這一步所有帶技能 ID 的直接命中統一套用資料的 `on_hit`。`Battle.step` 的順序：普攻 → 技能（含區域、環繞）→ 投射物 → 技能命中的異常狀態 → 結算。
- **行為基底**（`game/skills/behaviors/`）：`SkillBehavior`（`find_target`、`warning_radius`／`warning_center`、`fire`、`allows_double_cast`、`step`、共用的 `strike`）與八個子類別：`SingleTargetBehavior`、`MultiTargetBehavior`、`ProjectileBehavior`、`AreaBehavior`、`ControlBehavior`（繼承範圍）、`ZoneBehavior`（交給 `ZoneManager`）、`OrbitBehavior`（交給 `OrbitManager`）、`BuffBehavior`（以來源 `skill:<id>` 的 `Modifier` 加到 `CharacterStats`，到期移除並 `Battle.refresh_stats()`）。
- **索敵**（`game/skills/targeting.gd`）：普攻與技能共用；怪物資料的 `rank`（`normal`／`elite`／`miniboss`／`boss`，預設 `normal`）高的優先，同階級取最近（S1.4-09）。
- **視線**（WP3A.2，D-10，規則見 `03-formulas.md` 第 9.2 節）：`ArenaMap.line_of_sight(a, b)`（線段穿過障礙物就看不到，不看地圖邊界）、`sight_end`（第一個擋住的位置，長矛貫刺截斷用）、`obstacle_within(圓心, 半徑)`。`Targeting` 透過 `EnemyManager.map` 取得地圖，所以呼叫端不必改：先用 `needs_sight`（索敵範圍 + 最大怪物半徑內有沒有障礙物）決定要不要檢查，空地上完全不做視線檢查；`best_target` 只在候選「比目前最好的更優先」時才檢查，`best_targets` 排序後由前往後檢查、取夠就停。範圍類行為用 `visible_only(中心, 半徑, 命中清單)` 過濾。**不要用 `segment_clear(a, b, 0)` 當視線**：半徑 0 時「穿過方塊」的距離 0 不小於 −`CONTACT_EPSILON`，偵測不到方塊（半徑 > 0 的移動檢查不受影響）。也不要用流場的直視旗標（分幀更新，玩家剛繞過牆角時會過時）。`stress_600 --skills=on`（玩家一開場就沿著長牆走）的技能段每幀 0.05 ms，與加上視線前相同。
- **顯示**：`SkillView`（金色詠唱預警、光束與圓的一次性特效 `SkillEffects`、區域圓盤、環繞球，皆為固定數量的節點）。
- **WP2.4 的擴充**（**2026-12-08**：長矛貫刺移除（M-01，WP6L.3））：`LineBehavior`（直線貫穿，長矛貫刺）；`SingleTargetBehavior` 的 `params.hits`（連打）與 `params.lifesteal`（技能自己的吸血）；`ZoneManager` 的 `params.follow_player`（跟著玩家的區域，旋風斬）；`on_hit` 的 `pull`（拉向玩家，挑釁）；技能的武器限制 `requires_weapon`（武器類別清單）與 `requires_shield`，不符合時技能留在欄位上但不施放。
- **WP2.5 的擴充**：`ChainBehavior`（連鎖，跳數 = 數量、每跳傷害 × `falloff`）；`FireWallBehavior` + `WallManager`（`Battle.walls`：線段狀的牆，碰到的怪若沒在燃燒就立刻挨一下，另外每 `tick_interval` 跳一次；碰到牆的怪被沿法線推回牠所在的那一側，免疫擊退的怪照樣穿過）；`on_hit` 的 `explode`（以命中點為圓心對其他怪造成「命中傷害 × multiplier」，命中目標被打死也照樣爆炸；爆炸造成的命中不再觸發 on_hit）；追蹤投射物（`ProjectileManager.set_last_homing`，以唯一識別碼追目標，索引有快取）；魔力彈一次兩發、每發瞄準不同的優先目標；魔法師施法時的動態點光源（`data/classes/` 的 `cast_light`，`SkillEffects.add_light` → `SkillView` 的 `OmniLight3D` 池，最多 6 盞、0.4 秒淡出，不投影）。
- **WP3A.1 的擴充（WP3B.2 已移除）**：主動技能橫掃與它的行為 `ArcBehavior`（`behavior` = `arc`）在 WP3B.2 退場，扇形判定搬到 `ArcShape.targets`，由普攻的被動使用（見第 5.2 節 `BasicAttack`）。
- **普攻**也放在 `data/skills/`（`sw_basic`、`mg_basic`，`behavior` = `basic_attack`，不佔技能欄；`kind` 為 `melee_single` 或 `projectile`）；`data/classes/` 的 `basic_attack` 是技能 ID。`use_weapon_interval` 為 true 時（揮砍），間隔每一步依第 5 節由目前武器類別計算（`Battle.basic_attack_interval`）。武器類別與持盾在 `CharacterStats.weapon_class`／`has_shield`（階段 5 前用 `data/classes/` 的 `default_weapon`／`default_shield`，除錯面板可切換）。
- **傷害統計與 tooltip**（WP2.6）：`DamageReport`（`game/run/`，由 `RunState.damage_by_source` 算出總傷害、DPS、佔比）、`SkillTooltip`（`game/skills/`，每擊傷害、總傷害、冷卻、數量、爆擊、二重詠唱、強化來源、天賦來源，全部依目前數值即時計算）；介面 `SkillBarHud`、`DamageStatsPanel`（`ui/hud/`，由 `BattleHud.bind(battle)` 建立）。tooltip 是 HUD 自己畫的面板，不用引擎的浮動提示，情境截圖才看得到。
- **除錯面板**（`ui/debug/debug_panel.gd`，`OS.is_debug_build()` 時由 `Arena` 建立，F1 開關）：學會／移除技能、設定等級、調整素質、在玩家周圍生成指定的怪、無敵、時間倍率（離開場景時恢復 1）。情境直接呼叫它的公開方法。

## 8. 抽卡系統

`core/draft/` 負責升級與寶箱的三選一：

1. 依目前狀態建立候選池（可學的新技能、已有技能的可用詞條、道具清單並套用職業過濾與上限）。
2. 移除被放逐的項目；被專注的項目權重 ×3。
3. 以發現率決定每張卡的品質。
4. 抽出 3 張不重複的卡。
5. 處理重抽全部、重抽單張。

此模組為純邏輯，以固定種子做大量抽樣測試，驗證上限與過濾規則（S1.5-05～07、S1.6-06）。

**WP3.1 的實作（升級三選一）**：

- `DraftCard`（新技能卡／強化卡、品質、數值、權重）、`DraftContext`（建立卡池需要的狀態快照，測試可直接填）、`DraftPool`（`candidates`、`draw`、`roll_quality`、`affix_value`）。
- 新技能卡：本職業技能中「基礎技能或已解鎖」、還沒學會、目前武器能施放（`requires_weapon`、`requires_shield`）、沒被放逐的；技能欄滿 4 格後不出。強化卡：已學會的技能與普攻，各自 `affix_pool` 裡的詞條；數量最多 +3、貫穿合計 75% 後不出。 **2026-12-08 修訂（M-21，WP6P.1）**：技能欄格數改讀職業資料（1 轉 4、2 轉 5；`SkillCaster.MAX_SLOTS` 寫死的 4 拿掉），里程碑 A 不能轉職所以仍是 4 格。
- 權重【提案】：每個新技能 1；每個已有技能（含普攻）的強化卡合計 1，平均分給它可抽的詞條；專注 ×3。抽法【提案】：不放回、同一組同一個技能只出一張，不同技能不夠時才用同技能的其他詞條補，再不夠就少於三張（0 張時跳過這次升級）。
- `Battle`：`draft_enabled`（預設關；`Arena.level_up_draft` 決定正式遊玩開啟，情境自己關）、`pending_levels`（連續升多級依序處理，等待選卡時整個 `step` 停止、計時也停）、`current_draft()`、`choose_card()`、`apply_card()`、`draft_context()`；抽卡用獨立的 `draft_rng`（種子 + 15331），與世界、戰鬥亂數分開。
- 詞條的效果都在 `SkillInstance` 的有效值裡（行為不必知道詞條），另外：投射物的判定半徑吃範圍詞條；`BasicAttack.add_affix`（傷害、射程；WP3A.1 起揮砍的數量 = 多打幾個目標）；`ProjectileManager` 的貫穿（每顆記住最近穿過的 4 隻怪，`EnemyManager.query_segment` 略過它們；只有貫穿機率 > 0 才擲骰，所以既有的局不會多用亂數）。
- 介面：`LevelUpPanel`（`ui/hud/`，由 `BattleHud.bind` 建立，每幀 `sync()`）。

**WP3.2 的實作（寶箱三選一）**：

- `DraftCard.Kind.ITEM`（`item_id`、`upgrade`）；`DraftPool.item_candidates`／`draw_items`（職業過濾、滿 5 格只出已持有的、品質含發現率）；`DraftContext` 加 `class_id`、`items`、`owned_items`、`item_slots_full`。`Battle.draft_context()` 起填入發現率（`CharacterStats.bonus(StatIds.DISCOVERY)`）。
- `RunInventory`（`core/items/`）：5 格、等級、數值合計；每件道具是 `StatBlock` 裡的一個來源 `run_item:<ID>`（FLAT），升級時整個換掉。
- 新數值（`StatIds`）：`discovery`、`dot_bonus`、`area_bonus`、`xp_gain`、`silver_gain`、`melee_range_bonus`、`periodic_heal`，都用 `CharacterStats.bonus(stat_id)` 讀。消費端：`SkillInstance.area_multiplier()`（範圍；`Battle.refresh_item_effects` 把加成發給每個技能，之後學的技能在 `learn_skill` 拿到）、`BasicAttack.set_reach_bonus`、`SkillCaster.apply_statuses`（持續傷害）、`Battle` 的拾取（經驗、碎銀）與 `_step_periodic_heal`。
- `ChestField`（`game/run/`）：場上的寶箱陣列（WP3B.4 起由菁英掉落、最多 `chests.max_on_field` 個）、落點（`landing_point`：放不下時推出障礙物或找周圍放得下的點）、走進偵測（`step`、`touching_index`）、價格。`Battle._drop_loot` 在菁英死亡時呼叫 `drop_at`，滿了改掉碎銀。菁英的計時在 `EnemySpawner`（`setup_elites`／`spawn_elite`，暫用，WP3.5 搬進生成導演）。
- 永久裝備與卡片的掉落（WP5.2）：`GearDrops`（`core/gear/`，純邏輯：每隻怪死亡時依階級擲裝備與卡片、每局上限與災主另計、品質／階級／基底、`deposit` 寫進帳號檔）由 `Arena.make_gear_drops` 依地圖（`data/world/expeditions.json` 的 `gear_tiers`；測試地圖沒有 = 不掉）與難度建立，掛在 `Battle.gear_drops`（null = 不掉）；`GearDropField`（`game/run/`）是地上的掉落物與這一局的收穫（`collected`）；亂數 `Battle.gear_rng`（種子 + 40961），不動 `loot_rng`。結算：`Arena.settle` → `Session.settle_expedition(…, drops)`。顯示：`LootView` 的光柱、`MinimapHud.drop_points`、`BattleHud` 的「取得：…」提示、`ResultPanel.fill_loot`；文字與顏色在 `LootText`。
- `Battle`：`loot_enabled`（預設關；`Arena.run_loot` 決定正式遊玩開啟，**會打怪的情境都關掉**，包括 `stress_600`）、`loot_rng`（種子 + 27011；只在開啟時使用，所以關閉時其他亂數序列完全不變）、`silver_pickups` 與 `magnets`（各一個 `PickupManager`）、`chest_cards`、`try_open_chest`、`add_item`、`draft_mode`（升級優先）。
- 顯示：`LootView`（碎銀、磁鐵沿用 `PickupView` 的 MultiMesh，寶箱是一般節點）；`BattleHud` 的碎銀、道具列 `ItemBarHud`、碎銀不足提示、磁鐵橫幅、`ChestMarker`（畫面邊緣的方向箭頭，最近的 3 個畫面外寶箱各一個）；寶箱介面共用 `LevelUpPanel`（標題、花費、道具列取代技能欄、道具卡）。道具文字在 `ItemText`。

**WP3.4 的實作（抽選特權）**：

- `DraftPrivileges`（`core/draft/`）：每種特權的 `levels`、`max_levels`、本局 `remaining`，放逐與專注的對象 ID（技能、道具、神祇共用一個清單，前綴不同）。`Battle.privileges` 由 `平衡區段` 的 `privileges` 建立；`draft_context()` 把 `banished`、`focused` 複製進去，`god_swap` = 變換神祇還有次數。
- `DraftActions`（`game/arena/`）：全部是靜態函式（`reroll_all`、`reroll_card`、`banish`、`focus` 與對應的 `can_*`），參數是 `Battle`、不持有它；直接換掉 `Battle.draft_cards` 或 `chest_cards`。`Battle` 的公開方法已到 gdlint 上限，所以操作不放在 `Battle`。
- `DraftPool`：`draw`／`draw_items` 多了 `exclude`；`chest_candidates`（道具 + 神祇）、`finish`（擲品質與數值）、`replacement_pool`／`replacement`（換一張卡）、`without`。道具與神祇也看 `banished`、`focused`。
- 變換神祇在 `Battle.apply_card`：換成其他神祇時扣一次。
- 介面：`LevelUpPanel` 每張卡外面包一層（卡片按鈕 + 特權按鈕列），按鈕不在卡片按鈕裡面，按了不會選到卡；用了特權後 `_show()` 重建。除錯面板多一組等級欄位（`set_privilege_level`）。

**WP3.3 的實作（神祇）**：

- `GodModifier`（`game/skills/gods/`）：一位神祇 = 一個物件，`create(data)` 依 `effect` 建立子類別（`params`、`crit` 用基底；其他各一個子類別），還沒實作的回傳 null（卡池略過）。數值 `value(key)` = 基礎 + 每層增加 × `refine`。
- 掛點：`SkillInstance.god` 有值時，`param()` 乘 `param_scale`、加 `param_add`，`multiplier()` 乘 `multiplier_scale`，`crit_bonus()`／`crit_damage_bonus()` 傳給 `DamageCalculator.roll`；`SkillCaster._release` 在每次發動（含二重詠唱的第二次）呼叫 `on_cast`；`Battle.step` 在 `apply_on_hit` 之後呼叫 `SkillCaster.apply_gods(direct)`（只看這一步的直接命中，不含爆炸與持續傷害）再呼叫 `god.step`（延遲效果）；`enemies.step` 之後對每一下怪物出手呼叫 `on_player_hit`。所以神祇自己造成的傷害不會再觸發 on_hit。
- 掛點 `on_player_damaged(battle, 扣掉的 HP)`（`Battle._take_contact_hits`、`MapHazards`）：玩家實際被扣 HP 的每一下；目前沒有神祇用到（WP6L.4 刪了馬格尼、穆斯貝爾之子、芙蕾雅與 `GodShield`、`GodRingWall`、`GodKillHeal`，M-08～M-10）。通用護盾管線（`RunState.shield`、`absorb`、HUD）保留給 2 轉，換神祇不清掉護盾（`test_run_shield`）。`WallManager.add_segment` 直接指定兩端。其餘神祇的改動在 WP6M.6（`03-formulas.md` 第 14.2 節的框）。
- 延遲效果只記位置與時間，不記怪物索引；神祇**不可以持有 `Battle`**（Battle 持有神祇，互相持有的 RefCounted 不會被釋放，WP3.3 實測 leak），需要時記更小的物件（例：芬里爾之血只記 `RunState`）。
- `Battle.god`（本局唯一的神祇）、`god_table`（空 = 不出神祇；`Arena` 指定 `GameData.gods`）、`add_god`（同一位 = 精煉；不同位 = 換神祇，舊技能的 `god` 拿掉、精煉歸零）。`learn_skill` 會把神祇掛回同 ID 的技能（技能被移除再學回來時）。
- 卡池：`DraftCard.Kind.GOD`（`item_id` = 神祇 ID、`upgrade` = 精煉）、`DraftPool.god_candidates`（和道具一起在 `draw_items` 抽）、`DraftContext` 的 `gods`、`active_god`、`god_refine`、`god_max_refine`、`god_swap`（WP6D.1 起神祇卡權重改成 `god_chest_total`、`god_max_per_chest`，`DraftPool.god_share`）（WP3.4 的變換神祇特權）。
- 文字：`GodModifier.description()`（`GOD_<ID>_DESC` 依資料的 `text` 填數值）、`LevelUpPanel.describe_god`、`SkillTooltip.god_lines`。

**WP3B.3 的實作（一般神祇）**： **2026-12-08 取代（M-38，WP6M.6）**：一張卡同時給兩個詞條（同雙效神祇 `add_fortune` 的做法），`affix_id` 的單詞條卡與「兩個詞條重抽一個」拿掉（`03-formulas.md` 第 14.3 節的框）。

- 資料和轉化神祇同在 `data/draft/gods.json`，以 `kind: "blessing"` 區分（`RunBlessings.is_blessing`）；`GodModifier.create` 對它回傳 null，所以不會進轉化神祇的卡池、也不能 `add_god`。
- `RunBlessings`（`core/items/`，`Battle.blessings`）：取得順序、每位的張數、每個詞條的合計。每位神祇是 `StatBlock` 裡的一個來源 `god_blessing:<ID>`（每個拿過的詞條一筆 FLAT），再拿到時整個換掉。不需要道具表：`add(神祇資料, 詞條, 數值)` 由 `Battle.apply_card` 從 `god_table` 取資料。
- 卡池：`DraftCard.Kind.GOD_BLESSING`（`item_id` = 神祇、`affix_id` = 詞條的數值 ID、`upgrade` = 拿過）、`DraftPool.blessing_candidates`（併進 `chest_candidates`）、`DraftContext` 的 `blessings`、`owned_blessings`（權重見 WP6D.1 的 `god_chest_total`）。「同一組同一位只出一張」由 `DraftCard.conflicts_with`（同一張卡，或同一位一般神祇）負責，`DraftPool.without` 與 `draw_items` 都用它。
- 物理／魔法傷害：`StatIds.PHYSICAL_DAMAGE_BONUS`／`MAGICAL_DAMAGE_BONUS`，`CharacterStats.damage_bonus(scaling)` 依技能的 `scaling` 加上對應的那一項（`DamageCalculator.roll` 與 `SkillTooltip.per_hit` 都傳 `scaling`；不傳時只有通用的傷害加成）。
- 介面：`LevelUpPanel.describe_blessing`、`BlessingBarHud`（`ui/hud/`，左上角道具列下面；自己畫的 tooltip）。效果行重用 `ItemText.effect_line`（詞條資料和道具一樣有 `stat`、`display`）。

## 9. 資料表一覽

每個資料檔管什麼、欄位、合併規則（同目錄的檔合併、`balance` 物件合成平衡區段、ID 與區段名不可重複）都寫在 [`data/README.md`](../../data/README.md)；給使用者的總覽在根目錄 `README.md`。載入程式是 `core/data/data_loader.gd`（`DataLoader`），`GameData.load_from(根目錄)` 可以改讀別的資料目錄。

名稱以資料檔的 `name`、`desc` 為準，`tools/sync_strings.gd` 同步到 `data/strings/zh_TW.csv`（對應規則在 `tools/data_strings.gd`，`test_gate_strings` 檢查兩邊一致）。

每份資料在 `tests/unit/test_data_schema.gd` 驗證必要欄位、交叉引用存在；ID 與平衡區段的唯一性在 `test_data_unique.gd`；數值核心的型別與範圍在 schema 閘門（`docs/schema/`、`tests/gates/test_gate_schema.gd`）。

地圖版面（WP1.1 起）：`layout` 是邏輯與顯示共用的唯一來源，座標為 XZ 平面的 `[x, z]`（1 單位 ≈ 1 公尺；畫面右方 = +X、畫面下方 = +Z）。

```json
"layout": {
  "bounds": {"min": [-100.0, -100.0], "max": [100.0, 100.0]},
  "cell_size": 1.0,
  "spawn": [0.0, 0.0],
  "obstacles": [
    {"shape": "box", "center": [7.0, 0.0], "size": [1.5, 12.0], "height": 3.0},
    {"shape": "cylinder", "center": [14.0, -6.0], "radius": 2.5, "height": 4.0}
  ]
}
```

- 障礙物只有軸對齊方塊與圓柱；`height` 只影響顯示。
- **地圖規範**（WP3A.4，`core/map_rules.gd`、`tests/unit/test_map_rules.gd`）：沒有標 `"rules_exempt": true` 的地圖必須（1）沒有與主要區域不連通的可行走格；（2）隨機 500 組相距 10～40 單位的可行走點，路徑 ÷ 直線的第 95 百分位 ≤ 2.0、最大 ≤ 3.0（WP6A.16 起地圖檔可以用 `rules` 的 `max_detour_p95`、`max_detour` 自己設，礦坑 2.6／4.0）；（3）任兩個障礙物的縫隙不是 0 就是 ≥ 3.0（最大怪物直徑的兩倍；WP6.3 起相接的方塊與圓柱先併成同一個障礙物再比較）。`map_test_arena` 豁免（長牆與窄縫是測試用的）。
- **室內地圖與格子版面**（WP6.3，`core/tile_layout.gd`、`map_nidavellir_deeps`）：`layout.tiles` 用字元格子描述牆體 —— `origin`（第 0 列第 0 欄的最小角）、`size`（格寬）、`rows`（第 0 列在最北 −Z）、`solid`（擋路的字元 → `{kind, height}`，相鄰同字元貪婪合併成矩形）、`decor`（不擋路的字元 → 種類，例如 `rail`、`lamp`）。`ArenaMap.from_layout` 把合併後的方塊加在 `obstacles` 之後；`box_kinds` 給顯示選顏色（地圖檔的 `greybox_colors`），`map.tiles` 留給 `MapDressing`（軌道、礦燈）。`tiles` 的範圍要等於 `bounds`（`test_tile_layout`）。其他地圖層級的欄位：`layout.spawn_attempts`（生成點最少抽幾次，室內牆多時提高；0 = 照 `平衡區段`）、`lighting`（固定光照：太陽、環境光、背景、霧、礦燈與玩家光源，取代每局隨機的時段天氣；`label` 是上方標示的翻譯 ID）、`work_in_progress`（`true` = 地圖本體還沒完成，`MapCatalog.built_maps` 濾掉、主城不能出發，直接開場景與情境可以用）。
- **地圖危險**（WP6A.16，SX-22）：地圖檔的 `hazards` 依種類分區塊，`MapHazards.attach(battle, 地圖檔)` 建立（沒有時 `battle.map_hazards` 是 null）；亂數用自己的種子差 `Battle.HAZARD_SEED_OFFSET`，不動其他亂數序列。新的種類（例如局部濃霧 `fog_patches`、水坑 `puddles`）加一個區塊與一個類別，資料閘門的 `HAZARD_KEYS` 加一列。
  - `core/rail_network.gd`（`RailNetwork`）：軌道格（`decor` 的 `rail`）上下左右相連的網；`exits`、`onward`（不回頭、死路才回頭）。`MapDressing` 照每格的出口畫半格鐵軌與枕木（直線、轉角、岔路都接得上）。
  - `GhostCarts`（`ghost_carts`）：平行陣列，一格一格走；撞玩家與撞怪各有冷卻（撞怪的冷卻依怪物 uid）。`GhostCartView` 畫發光車身、光源與前方預警光帶。
  - `Rockfall`（`rockfall`）：在 `HazardField` 加圓（`Hazard.percent` 標成百分比傷害，`ThreatView` 畫成紅色），結算後由這裡判定玩家與圈裡的怪。
  - 每一步的順序：`HazardField` 推進 → `MapHazards.step`（打中的怪用 `HitLog.strike_flat` 記成 `TYPE_HAZARD`，在玩家的直接命中之前，所以不觸發 on_hit）→ 玩家受傷時 `apply_player_hits`。`_resolve_hits` 對 `TYPE_HAZARD` 不記技能傷害、不吸血，擊殺與掉落照常。
  - 怪物的最大 HP = 種類最大 HP × `EnemyManager.hp_scales[index]`（生成當下的 HP 倍率）。
  - 廢棄礦坑的怪物特性（WP6.4）：`EnemyAbilities.hidden`（鑽地 `MOVE_BURROW`、隱形 `type_stealth_*`）讓 `EnemyManager.query_circle`／`query_segment` 略過那隻怪、也不攻擊；`EnemyView` 讓鑽地的往下沉、隱形的用 `enemy_stealth.gdshader`（和 `enemy_greybox.gdshader` 共用 `enemy_greybox.gdshaderinc`，只有隱形版有 `discard`）。堅甲是 `EnemyManager.type_damage_taken`（`HitLog.strike` 乘上）。餘燼是 `DeathFire`（`Battle._resolve_hits` 在擊殺時呼叫，放 `HazardField` 的持續範圍）。
  - `FogPatches`（`fog_patches`，WP6C.2，取代 WP6A.17 的 `AshStorm`）：用生成導演的時鐘，順延借 `EventDirector.postponed`；亂數用 `MapHazards.rng`。`step` 最後 `refresh` 算出「正在藏怪的霧區」（淡到 `HIDE_STRENGTH` 以上）與玩家位置，`conceals(位置)` 只查這份清單。`EnemyView.fog` 有值且 `hiding()` 時才逐隻查（沒有霧時熱迴圈不多花），藏住的實例直接不寫進緩衝區；只藏等級低於 `RANK_MINIBOSS` 的種類。`MinimapHud` 同樣不標霧裡的菁英。`FogPatchView` 每個霧區三層水平圓片（`fog_patch.gdshader`，不寫深度、`render_priority` −10 先畫，地面預警畫在霧上），玩家身邊 `reveal_radius` 以內挖空。
  - `Puddles`（`puddles`，WP6C.2）：固定的圓，`Battle.move_player` 把 `MapHazards.speed_multiplier(玩家位置)` 乘進玩家的移速；不進 `ArenaMap`，不擋路、不影響流場。`PuddleView` 每個水坑一片貼地圓盤。
- **障礙物索引的查詢**（WP6.3）：`ArenaMap.build_obstacle_index(reach)` 之後，`resolve_circle_indexed`、`overlaps_circle_indexed`、`segment_clear_indexed` 只看所在格附近的障礙物；半徑（加線段長度）超過 reach 時退回逐一檢查，結果與逐一檢查完全相同。投射物撞牆與生成點檢查用索引版；視線（`line_of_sight`）的線段很長，仍是逐一檢查。
- 可行走格不存檔，由 `ArenaMap.build_blocked_cells(單位半徑)` 依障礙物外擴算出，所以不同體型的單位可以各自建一份。`cell_size` 不得假設為 1。
- `core/arena_map.gd`（`ArenaMap`）：解析、圓形碰撞（沿法線推出 → 沿牆滑動、不卡角）、線段檢查。`core/grid_path_finder.gd`（`GridPathFinder`）：點地移動的格狀尋路（`AStarGrid2D`，禁止斜切障礙物角）+ 拉直；直線走得到就不走格子。

範例（技能）：

```json
{
  "id": "sw_bash",
  "class": "swordsman",
  "tags": ["single"],
  "scaling": "atk",
  "base_multiplier": 2.2,
  "base_cooldown": 3.0,
  "base_cast": 0.0,
  "range": 3.0,
  "is_basic_skill": true,
  "affix_pool": ["damage", "cooldown", "count", "range"],
  "god": "god_tyr"
}
```

## 10. 存檔

```
user://save/
  account.json        共用進度
  account.json.bak
  characters/<uuid>.json
  characters/<uuid>.json.bak
```

- 每個檔案含 `version` 欄位；讀取時依序套用遷移函式。
- 版本紀錄：帳號檔第 2 版（WP6A.14）把鑲在不允許部位的卡退回收藏；第 3 版（WP6J.4）照階段 6J 換血的前身對照（`SaveMigrator.ROSTER_6J`，22 個舊怪物 ID，有多對一）改卡片收藏、鑲嵌中的卡（改完再退回鑲錯部位的）、`records` 的 `card:`／`slain:`（卡片種類取較大值、首殺次數相加）與已領的 `ach_slay_*`（點數不退）；角色檔還是第 1 版。
- **2026-12-08 的升版計畫**（6L～6P）：帳號 v3→v4（WP6L.3，長矛、符文書刪除並退款）、v4→v5（WP6M.3，卡片部位改了：熔爐監工卡從護甲改到飾品，鑲錯的退回收藏，同 v1→v2 的 `CardSockets.return_misplaced`）、v5→v6（WP6N.1，舊礦換算）、v6→v7（WP6N.5，特權歸零重算）；角色 v1→v2（WP6L.3，新增天賦配置版本 `talent_layout`，版本不符就清空並退點）。每一步都要能處理只有 `{"version": n}` 的檔、寫 `SaveRepository.notices`、有 legacy 夾具。總表在 `phase-06l-doc-sync-cleanup.md` 第 6 節；完整說明由各 WP 寫進本節。
- 寫入流程：寫到 `.tmp` → 驗證可解析 → 舊檔改名 `.bak` → `.tmp` 改名為正式檔。
- 讀取失敗時自動嘗試 `.bak`，並提示玩家。
- 存檔時機：結算完成、主城內任何永久變更（裝備、精煉、天賦、買賣、寵物）之後。

`account.json`：碎銀、盟約印記、傳頌點數、特權等級、裝備倉庫、卡片、寵物、成就（已領取）與累積紀錄（`records`，WP6.1）、已通關地圖、設定。

- **卡片收藏 `cards`**（WP5.2 起，WP5.4 確定意義）：卡片 ID → **沒有鑲在裝備上的**張數。鑲嵌時從這裡扣一張、寫進裝備實例 `cards` 的那一格；卸除時加回來。WP5.4 之前沒有任何卡被鑲嵌過，所以舊檔案的值就是這個意義，沒有提高版本。張數為 0 時刪掉那個鍵。資料裡沒有的卡（之後刪掉的怪）保留在檔案裡，但卡片頁不列、鑲著也沒有效果、仍可卸下。
`characters/<uuid>.json`：名稱、職業、性別、外觀、Base／Job 等級與經驗、素質、天賦、已穿戴裝備的實例 ID。

**裝備實例**（WP5.1，`core/gear/gear_item.gd` 的 `GearItem`；帳號檔 `gear_storage` 的每一筆，欄位意義不可再改）：

```json
{"uid": 12, "base": "eq_broadsword", "tier": 2, "quality": 3, "value": 33, "refine": 0,
 "affixes": [{"id": "str", "stat": "str", "value": 4}, {"id": "luk", "stat": "luk", "value": 2},
             {"id": "crit", "stat": "crit_bonus", "value": 0.033}, {"id": "hp", "stat": "hp_flat", "value": 18}],
 "legendary": {}, "cards": ["", ""], "starter": false, "new": true}
```

- `uid` 由帳號檔的 `next_gear_uid` 發號（生成器產生的是 0，加入倉庫時才發號）；角色檔的 `equipped` 是「裝備欄 → uid」，裝備欄的鍵是 `GearSlots.EQUIP_SLOTS`（`weapon`、`head`、`armor`、`shield`、`bottom`、`boots`、`accessory_1`、`accessory_2`）。
- `value` 是擲出的基礎數值（已含階級成長、未含精煉），`affixes` 的 `value` 已含階級成長；數值都存在實例裡，改資料表不影響已有的裝備。`legendary` 是 `{skill, value}` 或空字典（新裝備一律空字典，SX-39）。附加能力（SX-39，WP6G.2 起）的每一筆也是 `{id, stat, value}`：擲到目標的 `stat` 是完整的鍵（`damage_vs_element:fire`）；一條給好幾個數值時另有 `stats`（全部的數值 ID，`stat` 是第一個），讀的時候有 `stats` 就用 `stats`（`GearItem.affix_stats`）。附加能力生成的裝備另有 `"lines": true`（說明逐行加行號、第 4 行傳說色；`GearItem.has_lines`），舊裝備沒有這個鍵、說明照舊。都只是選用欄位，存檔版本不變；舊裝備讀回後數值與說明不變（夾具 `tests/fixtures/legacy_gear/`，由附加能力之前的程式生成）。`cards` 的長度 = 品質的插槽數，空插槽是空字串。
- `starter`：初始裝備（不可精煉、不可販賣）；`new`：背包的「新取得」標記（掉落時 true，在背包或裝備頁的「此欄位可替換」選取、或穿上時清掉）；`owner`（只有初始裝備有）：發給哪個角色（WP5.3：只有那個角色看得到，`SaveRepository.delete_character` 一起刪）。
- 角色檔的 `starter_gear_granted`（WP5.3 新增，預設 false）：發過初始裝備了。WP5.3 之前建立的角色讀進來是 false，`Session.select_character`（以及 `Hub`、`Arena.apply_character` 的保險）會補發並存檔；不用「`equipped` 是空的」判斷，玩家卸光時不會再發。這是新增欄位、預設值就是舊檔案的正確意義，所以沒有提高版本。
- 數值修正：`GearItem.modifiers` 產生 FLAT 修正，來源 ID `gear:<uid>`、來源種類 `EQUIPMENT`；傳說詞綴的數值 ID 是 `StatIds.skill_damage(技能)`（`skill_damage:<技能 ID>`）。**WP5.3 起由 `GearLoadout.apply(stats, 穿著的裝備, catalog, 職業)` 套進 `CharacterStats`**：先以前綴 `gear:` 移除舊的（`StatBlock.remove_by_source_prefix`），再加上新的，同時決定 `weapon_class`（武器基底的 `weapon_class`；沒有武器時是職業的 `default_weapon`）與 `has_shield`。`data/classes/` 的暫用武器 `starter_weapon` 已刪除。

**實作現況（WP5.3）**：
- 核心：`GearLoadout`（穿著的裝備、穿戴與卸下的規則、初始裝備的發放與移除、套進 `CharacterStats`、全身 GS）、`GearBag`（背包清單、篩選、排序、新取得、比較、別的角色穿著中的 uid）。帳號檔與角色檔都由呼叫端傳入，存檔也由呼叫端負責。
- 數值的三條路：(1) 角色面板的狀態頁與裝備頁：`CharacterSheet.stats_of(角色, 職業, balance, 帳號檔, catalog)`；(2) 有角色的遠征：`Arena.apply_character(battle, 角色, 帳號檔)`；(3) 沒有角色的遠征與 headless 測試：`Battle._init` 穿 `data/classes/` 的 `starter_gear`（沒有這個欄位的測試資料不穿，自訂的武器數值寫在 `test_weapon`，由 `tests/unit/gear_fixture.gd` 加上）。
- 詞綴的讀取端：`Battle.refresh_stats` 同步移動速度（`PlayerMotor.base_move_speed`）、普攻的 `gear_pierce`、每個技能的 `pierce_bonus` 與 `gear_damage_bonus`（學會技能時也同步）。
- 介面：`CharacterPanel` 的裝備頁 `EquipmentPage`（下方三格：已裝備與卡片插槽 `SocketStrip`、比較、候選清單 `EquipCandidates`；穿上只在這裡）、背包頁 `BagPage`（只看與比較），共用 `GearDetailBox`（詳細資料 + 比較表）與 `GearText`（顯示文字）。面板直接改帳號檔與角色檔，發 `gear_changed`，`Hub` 存兩個檔（直接開主城場景時是只在記憶體的帳號）。別的角色穿著中的 uid 由 `Session.worn_by_others()`（讀全部角色檔）提供。主城的戰備值 `Hub.gear_score()` 給選圖介面。

**精煉礦石 `ores`**（WP5.5 新增，預設 `{}`）：礦石 ID → 個數（`SaveSchema.INT_MAP_FIELDS`）。新增欄位、預設值就是舊檔案的正確意義，所以沒有提高版本。 **2026-12-08**：舊的三種礦在帳號 v5→v6 換成四階礦，行商每日限購的紀錄是新欄位（M-25、M-29，WP6N.1）。

**實作現況（WP5.5）**：
- 核心：`meta/trader/`（局外 NPC 的功能放這裡，第 2 節）——`Trader`（販賣頁的清單與分類、鎖定原因、售價、`totals`／`sell`、礦石的購買與 `ore_for_refine`）與 `TraderSelection`（標記）。帳號檔與角色檔由呼叫端傳入；`sell` 改帳號檔的倉庫、卡片收藏、碎銀與盟約印記。
- 介面：`ui/hub/trader_panel.gd`（`TraderPanel`，`HubHud.trader`）。`data/world/hub.json` 的行商 `service` 是 `trader`（`HubLayout.SERVICE_TRADER`），`Hub.talk` 開 `Hub.open_trader`；成交或購買發 `changed` → `Hub._on_trade` 存帳號檔、更新左上的碎銀。左上的碎銀改讀 `Hub.gear_account`（有角色時就是 `SaveManager.account()`）。

**實作現況（WP5.6）**：
- 核心：`meta/smith/`——`Smith`（分頁與清單、鎖定原因、成功率與費用、成功後的預覽、`check_refine`／`refine`）。費用與成功率在 `平衡區段` 的 `refine`，礦石種類用 `Trader.ore_for_refine`。`refine` 先扣礦石與碎銀再擲 `Rng`；失敗時把那件從 `gear_storage` 刪掉，上面的卡片先用 `CardSockets.remove` 退回收藏（WP6A.15；之前是一起消失），穿著中的欄位清空、武器改穿初始武器。不能精煉時不改任何東西、也不擲亂數。帳號檔沒有新欄位。
- 介面：`ui/hub/smith_panel.gd`（`SmithPanel`，`HubHud.smith`）；右邊的精煉需求、精煉後數值、風險警告在 `ui/hub/smith_info.gd`（`SmithInfo`，WP6A.15）。`data/world/hub.json` 的鐵匠 `service` 是 `smith`（`HubLayout.SERVICE_SMITH`），`Hub.talk` 開 `Hub.open_smith`；精煉後發 `changed` → `Hub._on_refine` 存帳號檔與角色檔、更新左上的碎銀。面板的 `rng` 可以換成固定種子（情境用）。
- `Trader.ore_count` 改成只讀（以前會在帳號檔建立空的 `ores`，檢查時會改到帳號檔）。

**實作現況（WP5.4）**：
- 核心：`CardCatalog`（`data/cards/`）、`CardSockets`（收藏、鑲嵌中的張數、鑲嵌與卸除的規則、修正值、卡片頁可鑲嵌的裝備）。`GearCatalog.cards` 由 `from_game_data` 填，`GearLoadout.apply` 先移除 `card:` 前綴的修正，再對穿著的每一件加上 `CardSockets.modifiers`（`catalog.cards` 是 null 時不套，直接建立的測試資料就是這樣）。`GearBag.compare` 把裝備上的卡片算進那件裝備。
- 戰鬥的讀取端：素質與一般數值照舊從 `CharacterStats` 讀；`Battle.refresh_stats` 依每種怪的種族與階級算出「對某種怪的傷害」倍率放進 `HitLog.type_multipliers`（全部是 1.0 時清空，`strike` 不多乘）；擊殺回復在 `Battle._resolve_hits`。
- 介面：`CharacterPanel` 的卡片頁 `CardsPage`（收藏一覽、可鑲嵌的裝備與插槽按鈕）與 `CardText`（顯示文字）；`GearDetailBox` 多一行「卡片：…」。鑲嵌與卸除直接改帳號檔，發 `cards_changed` → 面板的 `gear_changed` → `Hub` 存檔。

**實作現況（WP4.1）**：`core/save/` 四個類別——`SaveSchema`（欄位表與預設值，見程式內的 `ACCOUNT_FIELDS`／`CHARACTER_FIELDS`；帳號檔另有選角順序 `character_order` 與 `last_character_id`）、`SaveMigrator`（遷移鏈）、`SaveStore`（檔案讀寫）、`SaveRepository`（帳號 + 角色）。`SaveManager` 是薄包裝，第一次用到時才讀檔。讀取時的補充規則：有可用的 `.tmp`（寫到一半當掉）時先把那次寫入做完；主檔不能用時改名為 `.corrupt` 保留，再從 `.bak` 複製回來；遷移過的檔案立刻寫回（舊版留在 `.bak`）；帳號檔版本比遊戲新時不寫入。

**實作現況（WP4.2）**：主場景 `ui/main/main.tscn` 是 `FrontEnd`，標題（`TitleScreen`）、選角（`CharacterSelect`）、創角（`CharacterCreate`）、設定（`SettingsPanel`）都是它的子節點，一次顯示一個；資料的讀寫都在 `FrontEnd`，畫面只發訊號。存檔的提示顯示在畫面上方的紅條。設定存在帳號檔的 `settings`，由 `GameSettings` 套用（音量 → `default_bus_layout.tres` 的 Master／Music／SFX 匯流排；視窗模式與解析度在情境與 headless 時不套用）。情境執行中（`AutoTest.active`）沒有自己 `open()` 時，`SaveManager` 用 `user://autotest_save/<情境名>`，不碰正式存檔。「進入」角色 = `Session.select_character` + `Session.start_expedition`（主城在 WP4.3 加入後改成進主城）。

**實作現況（WP4.3）**：主城是 `game/hub/hub.tscn`（`Hub`），版面與 NPC 在 `data/world/hub.json`（`GameData.hub`；layout 的格式同遠征地圖，但不放在 `data/world/maps/`，所以不受遠征地圖規範 `MapRules` 檢查）。純邏輯在 `core/hub/hub_layout.gd`（`HubLayout`：地圖 + NPC 碰撞圓、互動範圍、出發地圖），介面在 `ui/hub/`（`HubHud`、`HubDialog`、`HubMenu`）。架構文件第 2 節原本把主城放在 `meta/`；目前主城只有場景與介面，先放在 `game/hub/` 與 `ui/hub/`，各 NPC 的功能（行商、鐵匠……）做出來時再放 `meta/`。場景流程：選角「進入」→ `Session.enter_hub()`；`X` → `Session.return_to_select()`（`FrontEnd` 讀 `Session.consume_front_start()` 直接顯示選角畫面）；選項選單「回到標題畫面」→ `Session.return_to_title()`；統領「出發」→ `Session.start_expedition(地圖)`，地圖經 `Arena.requested_map_id` 傳給遠征場景（讀一次就清掉；WP4.4 的選圖介面沿用）。

**實作現況（WP4.4）**：統領的選圖介面 `ui/hub/expedition_panel.gd`（`ExpeditionPanel`）與難度調整 `ui/hub/difficulty_panel.gd`（`DifficultyPanel`）掛在 `HubHud` 底下；解鎖規則在 `core/expedition/map_catalog.gd`（`MapCatalog`），經驗曲線與連升在 `core/progress/character_progress.gd`（`CharacterProgress`，公式在 `Formulas` 第 21 節）。流程：`ExpeditionPanel.depart_requested(地圖, 滑桿位置)` → `Session.start_expedition`（記進帳號檔的 `last_expedition`，下次預設沿用）→ `Arena.requested_map_id`／`requested_difficulty`（讀一次就清掉）→ `Arena.difficulty` 交給 `SpawnDirector`。戰鬥結束時 `Arena.settle()` → `Session.settle_expedition(本局經驗, 是否通關, 地圖)`：加經驗、通關記進帳號檔的 `cleared_maps`、存角色檔與帳號檔（存檔時機「結算完成」）；結算畫面依有沒有摘要決定按鈕——有登入角色時「返回號角堡」（`Session.enter_hub`）與「再次遠征」（`Session.retry_expedition`，同地圖同難度），直接開遠征場景時仍是「以〇〇重新開始」。`data/world/hub.json` 的統領不再指定地圖（`HubLayout.expedition_map` 已刪）。 **2026-12-08 修訂（M-34，使用者 12-08，WP6N.2）**：`MapCatalog` 的 GS 改成建議值，只檢查前置地圖已通關；選圖介面顯示建議 GS 與差距。

## 11. 自動化驗證機制

- **單元測試**：`tools/run_tests.ps1` 以 headless 執行 GUT。
- **情境截圖**：遊戲以 `--autotest=<情境名>` 啟動時，`AutoTest` 執行 `autotest/<情境名>.gd`，依腳本操作輸入、等待、在指定時間點把畫面存成 `.artifacts/<情境名>/<步驟>.png`，結束後以離開碼回報成功與否。截圖需要實際視窗，不能用 headless。
  - 啟動：`tools/run_scenario.ps1 <情境名> [--key=value …]`，等同 `godot --path . -- --autotest=<情境名> …`。情境參數一律放在 `--` 之後，由 `OS.get_cmdline_user_args()` 讀取，不與引擎參數混用。
  - 情境腳本繼承 `AutoTestScenario`（`autotest/_scenario.gd`）並實作 `run()`；API 有 `wait_frames`／`wait_seconds`、`press_action`／`release_action`／`tap_action`、`move_mouse`／`click`、`screenshot`、`check`／`check_equal`／`fail`、`get_arg`。`run()` 回傳即結束。座標一律用畫布座標。
  - 輸出：`.artifacts/<情境名>/` 下的截圖、`result.json`（通過與否、失敗訊息、截圖清單、顯示卡、畫面尺寸）、`run.log`。每次執行前清空。
  - 離開碼：0 = 通過；1 = 斷言失敗、逾時（預設 120 秒，`--autotest-timeout=<秒>` 可調），或執行期間引擎回報任何錯誤／警告（以 `Logger` 攔截，含腳本錯誤、`push_error`、`push_warning`）；2 = 環境問題。
  - **截圖固定為基準解析度**：autotest 模式下視窗改為無邊框並縮到螢幕放得下的最大等比例尺寸，畫面改用 `viewport` 縮放模式（aspect `keep`）以 1920×1080 算繪後再縮放顯示。因此本機 1600×900 的螢幕也能得到 1920×1080 的截圖，3D 的算繪負載也等同 1920×1080。正常遊玩仍是第 1 節的 `canvas_items`／`expand`。
  - `autotest/selfcheck.gd` 是這套機制的自我檢查（含 `--mode=fail`、`--mode=hang`、`--mode=error`）；改動 `AutoTest` 或 `AutoTestScenario` 後要重跑。
- **bot 模擬**：`--autotest=bot_run` 加上職業、分支、地圖、滑桿、種子等參數，以加速時間跑完整一局，輸出 JSON 統計（存活時間、等級曲線、各技能傷害、掉落）。
- **效能測試**：`--autotest=stress_600` 生成指定數量的怪與投射物，記錄平均與最低 FPS。

## 12. 輸入對應

| 動作 | 按鍵 | 輸入動作 ID（`project.godot`） |
| --- | --- | --- |
| 移動 | WASD、方向鍵、滑鼠左鍵點地 | `move_left`／`move_right`／`move_up`／`move_down`、`move_click` |
| 選卡 | 1／2／3（含數字鍵盤）、滑鼠 | `pick_card_1`～`pick_card_3` |
| 傷害統計 | K | `toggle_damage_stats` |
| 暫停／關閉視窗 | Esc | `pause` |
| NPC 互動 | Space | `interact` |
| 角色面板（主城） | C | `open_character_panel` |
| 切換角色（主城） | X | `switch_character` |
| 除錯面板（僅開發版，WP2.3） | F1 | `toggle_debug_panel` |

按鍵一律以實體鍵位（`physical_keycode`）登記，不受鍵盤配置影響。

Godot 4.7.2 實測：鍵盤事件的 `device` 預設為 16、滑鼠為 32，內建的 `ui_*` 動作也是這組值；事件的 `device` 設成 -1 或 0 會**對不上**動作。程式產生模擬輸入時保留 `InputEventKey.new()`／`InputEventMouseButton.new()` 的預設值，不要改 `device`。

## 13. 效能預算（每幀 16.6 ms）

| 項目 | 預算 |
| --- | --- |
| 怪物邏輯（600 隻） | 4 ms |
| 投射物與技能 | 2 ms |
| 其他邏輯與 UI | 2 ms |
| 渲染 | 8 ms |

階段 1 實測（WP1.4，`stress_600`，灰盒）：怪物 1.85 ms、投射物 0.90 ms、其他邏輯與顯示同步約 0.73 ms、算繪 GPU 2.1 ms（皆為平均）；平均 167 FPS、最慢一幀 13 ms。詳見 `docs/reports/phase-01-perf.md`。

階段 7 起，渲染的 8 ms 以 `stress_600 --map=deeps` 的 GPU 時間監看（`06-acceptance.md` 第 3 節【提案】）。
