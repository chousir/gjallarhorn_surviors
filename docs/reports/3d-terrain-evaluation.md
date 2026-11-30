# 自由視角＋起伏懸崖地形：架構評估與分階段計畫

> 2026-11-30 建立。來源是使用者回覆（`docs/archive/response-2026-11-30.md`，「3D 幸存者遊戲該有的條件」一節，Gemini 提供的建議，要求審慎評估優劣）。
> 使用者同日的決定：**完整版地形**（緩坡＋懸崖只擋玩家＋障礙物雙方都擋）、**俯角 40°～70°**、加**衝刺／瞬移**（不無敵）。
> 實作排在兩份規劃書：鏡頭在 `docs/plans/phase-06e-camera-controls.md`（WP6E.1～6E.4），地形與地圖在 `docs/plans/phase-06i-terrain-maps.md`。
> 本報告只做評估，沒有改任何程式。行號是 2026-11-30 `main`（87756df）的位置。

## 0. 結論摘要

- **做得到，而且不必動戰鬥核心**：判定、技能範圍、流場、空間雜湊都留在 XZ 平面；高度只是「畫在哪裡」與「玩家能不能走過去」。
- **最大的隱藏風險不是地形，而是「生怪綁在鏡頭上」**：生怪環帶與回收直接用鏡頭射到地面的範圍（`arena.gd:481` `battle.step(delta, camera.view_bounds())`）。鏡頭一旋轉、壓低或縮放，怪物生成的位置就跟著變，節奏與平衡都會漂。解法是與鏡頭脫鉤的「邏輯視野」（第 3.0 節）。
- **原提案的 20° 俯角不可行**：本作鏡頭是長焦（FOV 30°），20° 時看得到前方約 119 公尺；可行下限是 40°（第 3.4 節的表）。
- **Decal 不能用**：Godot 4.7 的 Decal 不能掛自訂 shader，本作的預警（扇形、填充進度、閃爍）都是 shader；改用細分網格加貼地頂點 shader（第 3.3 節）。
- **懸崖只擋玩家**有公平性風險（怪物抄近路、玩家被逼到崖邊）。用攀爬減速、窄懸崖帶、坡道間距、繞路比等閘門緩和，並在實驗圖安排試玩檢查點（第 5.1 節）。
- 工作量：鏡頭 4 包（WP6E.1～6E.4）＋地形與地圖 21 包（WP6I.0～6I.20）。

## 1. 現況盤點

### 1.1 寫死高度（y = 常數）的位置

`Vector3(p.x, 常數, p.y)` 共 55 行、17 個檔（`grep -nE "Vector3\(.*\.x,.*\.y\)" game ui core`）：

| 檔案 | 行 |
| --- | --- |
| `game/arena/arena.gd` | 592、601、609、629、694、710、714、724 |
| `game/hub/hub.gd` | 316、401、411、442、471、472、477、485、486、551、564 |
| `game/skills/skill_view.gd` | 110、138、143、155、170、184、185、200 |
| `game/enemies/threat_view.gd` | 64、65、135、136、154、172 |
| `game/arena/ghost_cart_view.gd` | 83、85、86、88 |
| `game/arena/map_dressing.gd` | 56、58、129 |
| `game/enemies/enemy_view.gd` | 58、59（包圍盒）；另外每種怪的中心高度是常數（`_center_heights`、`sync()` 第 89～91 行） |
| `game/combat/projectile_view.gd` | 38、39 |
| `game/pickups/pickup_view.gd` | 38、39 |
| `ui/hud/chest_marker.gd` | 54、73 |
| `game/arena/fog_patch_view.gd` | 54 |
| `game/arena/puddle_view.gd` | 33 |
| `game/camera/follow_camera.gd` | 111（`GROUND_HEIGHT` 0） |
| `game/combat/damage_number_view.gd` | 60 |
| `game/run/loot_view.gd` | 123 |
| `ui/hud/cast_bar_hud.gd` | 69 |
| `ui/hud/foot_hp_bar.gd` | 42 |

情境裡也有：`autotest/horde_200.gd` 366、367、414，`move_basic.gd` 241、249、266，`deeps_layout.gd` 79，`mg_skills.gd` 233。

點地（射線打 y = 0 平面）：`game/arena/arena.gd:583`（`screen_to_ground`，函式在 580）、`game/hub/hub.gd:307`；反投影 `arena.gd:591` `ground_to_screen` 也用 y = 0。

### 1.2 假設固定 55° 俯角的位置

- `game/camera/follow_camera.gd`：`pitch_deg` 16，`_place_at` 用固定偏移 `(0, sin p, cos p) × distance` 再 `look_at`（第 103～111 行），沒有 yaw；`view_extents`（內接矩形，`clamp_focus` 用）、`view_bounds`（四個畫面角射到 y = 0 的包圍盒，生怪用）在 31、53、64、76 行。
- `data/engine/camera.json`：pitch 55、fov 30、distance 40、follow_rate 8、edge_margin 3；沒有 schema。
- 用到鏡頭範圍的：情境 `chest_ui.gd:242`、`combat_basic.gd:189`、`deeps_layout.gd:164`、`horde_200.gd:97、340`、`move_basic.gd:207`、`stress_600.gd:295、322`、`wave_surround.gd:56`；測試 `test_follow_camera.gd`、`test_data_schema.gd` 80～87、169、`test_spawn_director.gd:208`。
- 用 `ground_to_screen` 的情境：`hub_walk`、`hud_full`、`move_basic`。
- `game/run/run_ambience.gd:85` 是太陽的俯角（`sun_pitch_deg`），和鏡頭無關；但鏡頭可以轉之後，光照相對畫面的方向會跟著變（階段 7 的光照 A/B）。

### 1.3 世界座標輸入

- `game/arena/arena.gd:477`、`game/hub/hub.gd:115`：`Input.get_vector` 的結果直接當世界方向（上 = −Z）。鏡頭一轉，WASD 就不再對應畫面方向。
- `project.godot`：右鍵、滾輪沒有綁；空白鍵是 `interact`（只有主城在用）。

### 1.4 生怪與鏡頭的隱性耦合

| 位置 | 怎麼用鏡頭範圍 |
| --- | --- |
| `arena.gd:480～481` | `camera.follow(...)` 之後 `battle.step(delta, camera.view_bounds())` |
| `game/enemies/enemy_spawner.gd:174～175` `_pick` | 在 `view.grow(view_margin 3)` 外一條 6 公尺寬的帶上生怪 |
| `enemy_spawner.gd:218～228` `_recycle` | 怪在 `view.grow(3)` 外超過 4 秒就回收 |
| `game/enemies/event_director.gd:149～159` `_spawn_siege` | `view.grow(margin + depth × ring)` |
| `game/enemies/spawn_director.gd:207～213` `spawn_boss` | `view.grow(boss_margin)` |
| `game/bot/bot_run.gd:10、102` | 無頭模式**不用鏡頭**，用以玩家為中心的 `VIEW_HALF = (24, 14)`；另有 10 個測試檔寫死同樣的值（`test_battle_level_up`、`test_crowd_pressure`、`test_crowd_stuck`、`test_deeps_flow`、`test_deeps_run`、`test_run_director`、`test_run_loot`、`test_bosses`、`test_monster_growth`、`test_spawn_director`） |

遊戲內的鏡頭包圍盒（55°、40 公尺、16:9）是前 16.1、後 11.0、左右 23.45 公尺，和無頭的 (24, 14) 不同，所以**凍結基準與平衡矩陣從來沒有經過鏡頭**；這是解耦能保持位元一致的原因。

### 1.5 障礙物、碰撞與流場的耦合

所有障礙物（`core/arena_map.gd`：軸對齊方塊有 kind、圓柱沒有 kind）對玩家與怪物都是同一種「完全阻擋」。呼叫點：

| 函式 | 呼叫點 |
| --- | --- |
| `build_blocked_cells` | `core/flow_field.gd:112`、`core/grid_path_finder.gd:26`、`core/map_rules.gd:16、77` |
| `resolve_circle` | `game/player/player_motor.gd:48、91`、`game/enemies/enemy_manager.gd:634`、`game/run/chest_field.gd:117` |
| `overlaps_circle` | `core/grid_path_finder.gd:49`、`game/arena/proving_grounds.gd:93`、`game/arena/rockfall.gd:103`、`game/enemies/event_director.gd:175、226`、`game/enemies/monster_cast.gd:301、367`、`game/enemies/spawn_director.gd:288、323`、`game/run/chest_field.gd:115、118、125`、`game/run/gear_drop_field.gd:61` |
| `segment_clear` | `core/grid_path_finder.gd:54、102`、`game/bot/run_bot.gd:273` |
| `line_of_sight` | `game/enemies/enemy_manager.gd:611`、`game/skills/targeting.gd:22、47、55、67` |
| `sight_end` | `game/skills/behaviors/line_behavior.gd:16` |
| `obstacle_within` | `game/skills/targeting.gd:75` |

`line_of_sight`、`segment_clear` 等是對全部障礙物全掃（`*_indexed` 版只在線段長度 ≤ 索引範圍時有效）；障礙物變成 2～3 倍時成本跟著線性成長。

流場（`core/flow_field.gd`）：8 向桶式 Dijkstra；牆邊成本 `_wall_penalty`（`crowd.json` 的 `flow_wall_cost` 12，上限 `MAX_WALL_COST` 第 51 行）；`lengths` 是成本最佳路徑上的幾何長度，生成器用它拒絕繞路太遠的點（`max_path_ratio` 2.0）。

### 1.6 其他會被牽動的

- **地圖危險**：霧（`fog_patches.gd`，圓形；`conceals` 每幀對每隻怪掃所有霧，2 團霧讓怪物顯示從 0.30 升到 0.57 ms）、水坑（`puddles.gd`，圓 `[x,z,r]`）、落石（`rockfall.gd`）、礦車（`ghost_carts.gd` 跑在 `core/rail_network.gd`，4 連通，閘門 `is_single_network`）。
- **障礙物顯示**：`arena.gd` 的 `_build_obstacles` 每個障礙物一個 MeshInstance3D，底部 y = 0。
- **小地圖**：`ui/hud/minimap_hud.gd` 北朝上，`world_to_map`（第 107 行）。
- **資料閘門**：地圖檔與 `camera.json` 沒有 schema，`test_data_schema` 手寫檢查（水坑 8～12 個、半徑 2～4）；`tools/freeze_baseline.gd` 只複製 .json。
- **效能基準**（`docs/reports/phase-06c-perf.md`，機器正常時）：怪物合計 2.2～2.8 ms、怪物顯示 0.25～0.31 ms、GPU 約 2.2 ms、平均 120～148 FPS、最低 50～63 FPS；雜訊很大，同一段程式前後可以差一倍，所以每次都要和改動前的版本交錯跑。

## 2. 改動幅度與風險

| 子系統 | 幅度 | 風險 | 重點 |
| --- | --- | --- | --- |
| 鏡頭（`FollowCamera` 擴充成環繞鏡頭） | 中 | 中 | yaw、pitch、縮放、新的焦點夾限、參考高度、遮擋挖洞 |
| 輸入重映射 | 低 | 低 | 兩處 `input.rotated(-yaw)`，要有方向符號測試 |
| 生怪與鏡頭解耦 | 中 | 高（影響平衡） | yaw = 0 走快速路徑，保證無頭結果位元一致 |
| 地形核心（新） | 高 | 中 | 烘焙、插值、推導、跨平台確定性 |
| `ArenaMap` 懸崖層 | 中 | 中 | 參數預設不含懸崖，怪物路徑完全不變 |
| 用玩家遮罩的地方（10 處以上） | 中 | 中 | 漏一處就會出現「寶箱掉在懸崖帶上」這類錯誤；`RunBot` 漏了平衡數字會偏 |
| 流場與怪物攀爬 | 低 | 中 | 只多一次陣列讀取和一項成本；但 `lengths` 會因為改走坡道而變長 |
| 視線、線段查詢加速 | 低～中 | 低 | 結果和全掃完全相同 |
| 實體貼地（55 行） | 中 | 中 | 機械但範圍廣，統一走 `GroundHeight` |
| 怪群在 GPU 取高度 | 中 | 中 | 依賴待查證的 API，先做技術驗證 |
| 地面效果貼地 | 中 | 中 | 細分網格加共用頂點 shader |
| 水坑與霧的形狀 | 中 | 低～中 | 舊的圓形格式繼續接受 |
| 兩張地圖重排 | 中 | 高 | 閘門、平衡、重凍基準 |

**完全不動**：SpatialHash 與怪物分離；傷害與技能公式、技能射程（全部 XZ）；投射物邏輯與 Rng 序列；存檔格式；視線的語意（只看 SOLID）；FlowField 的演算法本身；BotRun 的流程（只改探測用的遮罩）；平地地圖的凍結快照；所有命中判定。

**只要擴充雙通行遮罩**：

| 遮罩 | 使用者 |
| --- | --- |
| 玩家：SOLID + CLIFF | `PlayerMotor`（移動、出生點）；`GridPathFinder`（`build_blocked_cells`、`overlaps_circle`、`find_path`／`_string_pull` 的 `segment_clear`）；`RunBot._best_direction` 的探測（`run_bot.gd:273`）；`ChestField.landing_point`（115～125）；`GearDropField.drop`（61）；`EventDirector._start_defense`（226，改用玩家可達性）；`ProvingGrounds`（93，試煉場有地形時才需要）；衝刺與瞬移；`test_data_schema` 的出生點與水坑檢查；`stress_600` 的路線 |
| 怪物：只有 SOLID | `FlowField`；`EnemyManager` 撞牆；`EnemySpawner`；`EventDirector._spawn_siege`（175）；`SpawnDirector`（288、323）；`MonsterCast` 的召喚與閃離（301、367）；`Rockfall`（103）；投射物；`line_of_sight`、`targeting` |

規則（寫進規格）：**CLIFF 永遠不擋視線、投射物、技能、生怪**；只擋玩家的移動，以及要給玩家撿或站的落點。

## 3. 技術選型

### 3.0 邏輯視野：跟著 yaw 旋轉的矩形（採用）

| | R：跟著 yaw 旋轉的矩形（採用） | S：不轉、蓋住所有 yaw 的大正方形 |
| --- | --- | --- |
| 形狀 | 以鏡頭焦點為中心、半寬 (24, 14) | 半邊 ≥ 鏡頭地面範圍外接半徑（28.5 公尺）＋邊距 |
| 無頭與基準 | yaw = 0 時和現在的 `BotRun` 位元一致，**鏡頭階段不用重凍** | 前方生怪距離 17 → 31.5 公尺，全部重凍 |
| 平衡 | 不變 | 怪多走約 5 秒才到，節奏變慢 |
| 鏡頭的影響 | 生怪帶跟著轉；剛生的怪一定在畫面外，轉鏡頭只會讓已存在的怪入鏡 | 完全無關 |

- 新增 `core/view_frame.gd`（pivot、yaw、rect；`to_world`、`to_local`、`contains`），換算 `world = pivot + (local − pivot).rotated(−yaw)`，yaw = 0 直接回傳原值。
- 遊戲內 pivot 與 yaw 用平滑後的鏡頭焦點與 yaw；無頭模式 pivot 就是玩家。
- 和現在的遊戲內比：前方生怪帶 19.1 → 17 公尺、後方 14 → 17 公尺（不在凍結基準內，但手感會稍變）。
- **餘裕很小**：55°、40 公尺時生怪帶內緣在前方 17 公尺、畫面上緣在 16.1 公尺，只差 0.9 公尺。前方地面比焦點低 0.75 公尺以上，剛生的怪就會被看到，所以**參考高度是必要的**（第 3.4 節）。
- 寬螢幕：邏輯半寬取 max(24, 實際範圍半寬 − 3)，只有超寬螢幕的生怪帶往外移；平衡與測試一律 16:9（`Camera3D.keep_aspect` 的預設待查證）。

### 3.1 地形資料：特徵清單，載入時烘焙成格（採用）

| 方案 | 優點 | 缺點 | 結論 |
| --- | --- | --- | --- |
| 高度圖影像（PNG16／EXR） | 形狀自由、工具多 | 不是 JSON：凍結快照、schema 閘門都管不到，diff 看不懂 | 不採用 |
| JSON 高度格 | 和 `TileLayout` 一致 | 200 公尺見方、0.5 公尺一格就是 16 萬個數字，自然形狀難手寫 | 只留作特例覆寫 |
| **JSON 特徵清單，載入時烘焙** | 檔案小、好審、有 schema、形狀自然、確定、會被凍結 | 要寫烘焙器；載入多一點時間（有快取） | **採用** |
| Terrain3D 等外掛 | 功能完整 | GDExtension，核心不能無頭跑，又和 XZ 邏輯重複 | 不採用 |

- 地形放 `data/world/terrain/<id>.json`（新 schema `terrain.schema.json`）；地圖檔加 `"terrain": "<id>"`，沒有就是平地——`map_test_arena`、試煉場、主城、凍結快照都完全不變。
- 範例：

```json
{
  "id": "terrain_ashen_marches",
  "cell": 0.5,
  "walk_slope_max": 0.5,
  "cliff_slope": 1.0,
  "cliff_step": 0.35,
  "creep_slope": 3.0,
  "features": [
    {"type": "valley", "path": [[-70, 10], [-35, 22], [0, 16], [40, 30], [75, 24]],
     "width": 9.0, "depth": 1.0, "shoulder": 6.0},
    {"type": "mound", "center": [34, 18], "radii": [16.0, 11.0], "angle": 30, "height": 1.2},
    {"type": "basin", "center": [-8, 40], "radii": [14.0, 9.0], "angle": 25, "depth": 0.6},
    {"type": "plateau",
     "outline": [[-52, -38], [-30, -44], [-18, -30], [-24, -14], [-46, -16]],
     "height": 1.8, "rim": 0.6,
     "ramps": [{"from": [-30, -44], "to": [-31, -56], "width": 6.0}]}
  ]
}
```

- `rim` 是台地邊緣的水平寬度：1.8 ÷ 0.6 = 3.0 > `cliff_slope`，所以會烘成懸崖；`ramps` 切出約 0.15 的緩坡。
- 合成順序固定：下挖與堆高 → 台地和現有高度取 max → 坡道覆寫 → 水坑形狀壓出 0.1～0.2 公尺淺窪（水坑自然落在低處）。
- 烘焙只用多項式運算（smoothstep、線性、sqrt），不用 sin、exp、pow，靠這點保證跨平台確定性。邏輯只讀烘出來的高度格 H。

**推導（單一真相是 H）**：

1. **插值**：每格用固定對角線切成兩個三角形做重心插值；`height_at`、地形網格、shader 用同一公式。不用雙線性：雙線性和三角網格在同一格內最多差 |h00 + h11 − h10 − h01| ÷ 4，懸崖格可達數十公分，腳會浮起或陷進地裡。
2. **CLIFF**：連續場 f = min(坡度 − cliff_slope, k·(局部落差 − cliff_step))，f > 0 為懸崖。加落差門檻，小土坎與坡道兩側的收尾不會被判成懸崖。
3. **玩家的懸崖邊界**：對 f 做帶線性內插的 marching squares，得到封閉折線，再用 Douglas–Peucker（容差 0.2 公尺）簡化成 `cliff_segments`；點查詢用格中心點樣的遮罩（O(1)）；去掉面積小於 1 m² 的小圈。不用方塊：0.5 公尺方塊的階梯讓玩家沿斜向懸崖滑動時每 0.7 公尺左右晃 0.2 公尺。
4. **怪物爬升高度 Hc**：H 的斜率上限包絡 `Hc(p) = max_q (H(q) − k·|p − q|)`（k = creep_slope），兩遍 chamfer 傳播，O(N)。
5. **Hmin**：全圖最低高度，鏡頭參考高度用。
6. **流場格**：依懸崖比例算 `climb_scale`、`climb_cost`。
7. **玩家連通標記**：`is_player_reachable(p)`，O(1)。

同一個行程內依 id 快取烘焙結果（測試與矩陣會建很多場戰鬥）。

### 3.2 怪物越過懸崖：Hc 包絡（採用）

| 方案 | 效果 | 成本 | 結論 |
| --- | --- | --- | --- |
| 直接用 H | 1.8 公尺的懸崖在 0.5 公尺內跳上去，像瞬移 | 0 | 不採用 |
| **Hc 包絡（k = 3，約 72°）** | 在懸崖前約 0.6 公尺內沿陡坡爬上去，不會陷進地形；懸空寬度 ≤ 高度 ÷ k，被怪物半徑蓋住 | 烘焙時算一次；每個實例取一次樣 | **採用**（一般怪、菁英、投射物、掉落物） |
| 每隻怪各自做時間平滑 | 最自然 | 每隻要存狀態、CPU 每幀更新，GPU 做不到 | 只給頭目（數量少） |
| 階段 7 的攀爬動畫 | 最好看 | VAT 要知道「正在爬」 | shader 從 Hc 梯度判斷 |

- **減速**：怪在懸崖格 ×0.6（`_desired[i] *= climb_scale[cell]`，`cell` 是 `_advance_all` 本來就算好的）；飛行怪不受影響。
- **流場成本**：`_wall_penalty[cell] += climb_cost`，約 10 × (1 ÷ 0.6 − 1) ≈ 7；加上牆邊 12 是 19，仍小於上限 49。只有繞坡道比較省時，怪才會繞。
- **連鎖影響**：`lengths` 走成本最佳路徑（`_lengths[neighbor] = _lengths[cell] + _costs[k]`），怪改走坡道時會變長，`max_path_ratio` 會拒絕更多生成點、回收的「路徑沒縮短」判定也會變。平地不受影響；地形圖要記錄生成成功率當平衡輸入。

### 3.3 AoE 與預警貼地：細分網格＋共用頂點 shader（採用）

| 方案 | 優點 | 缺點 |
| --- | --- | --- |
| Decal | 自動貼合任何表面 | Godot 4.7 不能掛自訂 shader：扇形角度、填充進度、閃爍要準備大量貼圖或疊好幾層；會投到怪物與玩家身上（要靠 cull_mask，對 MultiMesh 圖層的行為待查證）；在懸崖立面上被拉長 |
| **細分網格＋共用頂點 shader** | 填充、閃爍、扇形全部保留；和邏輯同一個高度函式；成本低 | 圓盤、扇形、長條、環改成細分網格（約 200～600 頂點）；陡面要深度偏移 |
| 地形疊加貼圖（俯視 RT） | 完全貼合、不會 z-fighting | 多一個 render pass；解析度與延遲；透明疊加複雜 |

- 動態的預警與技能地面效果：`ground_conform.gdshaderinc`，由 `MODEL_MATRIX * VERTEX` 算世界 XZ，每個頂點 3 次 `texelFetch` 取 H 做重心插值，Y = H + 偏移；用縮放表現的填充照樣能用。
- 靜態的（水坑、懸崖色調、焦痕）：地形 shader 讀資料貼圖。
- Decal 留到階段 8 的特效打磨再考慮。

### 3.4 鏡頭

**操作**：yaw 360° 自由；右鍵拖曳（`screen_relative` 待查證）；俯角 **40°～70°**；中鍵或 Home 重設成 yaw 0、55°、40 公尺；滾輪縮放可在設定關掉；拖曳時捕捉滑鼠、放開還原游標（Windows 行為待查證）。

**縮放**：使用者距離 24～45 公尺；實際距離 = min(使用者距離, 依俯角的上限)；俯角抬回去時距離回到使用者設的值。上限的條件：16:9 平地上，鏡頭地面範圍 ⊆ 邏輯視野 (24, 14) + 3 公尺（卡住的永遠是前方邊緣）。

| 俯角 | 地面範圍（40 公尺時）前／後／半寬 | 距離上限 | 可用縮放 |
| --- | --- | --- | --- |
| 70° | 12.6／10.4／21.1 | 51.2 → 45（陰影上限） | 24～45 |
| 60° | 14.6／10.7／22.5 | 46.4 → 45 | 24～45 |
| 55°（現值） | 16.1／11.0／23.5 | 42.2 | 24～42.2 |
| 50° | 18.0／11.4／24.6 | 37.7 | 24～37.7 |
| 45° | 20.7／12.0／26.0 | 32.8 | 24～32.8 |
| 40° | 24.5／12.6／28.0 | 27.8 | 24～27.8 |
| 35° | 30.3／13.5／30.9 | 22.5 | 不可行（< 24） |
| 30° | 40.0／14.6／35.6 | 17.0 | 不可行 |
| 20° | 118.8／18.0／72.2 | 5.7 | 不可行 |

上限 45 公尺的理由：70°、45 公尺時畫面遠端離鏡頭約 50 公尺，落在 WP7.2 的陰影距離選項（52～55 公尺）內，要等 WP7.2 實測確認。

**參考高度（焦點 Y）**：前方地面比參考面低 δ，畫面遠端就多露出 δ ÷ tan(俯角 − 15°)（55° 時 1.19δ）。2 公尺落差下 55° 的距離上限會從 42.2 降到 36.3，比預設 40 還小——**預設鏡頭在地形圖上本身就會露出剛生的怪**。保證條件：參考高度隨時 ≤ 關鍵區域內最低的地面。
- 基本版（WP6I.7 就上）：參考高度 = 全圖最低高度 Hmin。代價只有玩家站在台地上時畫面偏上（1.8 公尺約 5% 畫面高）。
- 升級版（可選）：視窗內最小值，視窗半徑約 40 公尺＋最高移速 × 平滑時間；地圖約 200 公尺見方時和全圖最小值差不多，所以先做基本版。

**防穿地**：俯角 ≥ 40° 時鏡頭至少高 24 × sin 40° ≈ 15.4 公尺，起伏預算 ≤ 3 公尺，不可能穿地。保險：沿鏡頭臂取 8 個樣本，H + 1 公尺高過鏡頭臂就暫時抬高俯角；加一個測試確認出貨地圖上從不觸發。**不用 SpringArm3D**（第 5.1 節）。

**遮擋**：`occluder_fade.gdshaderinc` 套在地形與障礙物材質上；片段比玩家離鏡頭近、又在玩家螢幕位置半徑約畫面高 10% 內時，用 4×4 抖動挖掉（沿用怪物隱形的抖動圖案）。玩家的螢幕位置與深度用全域 vec4 uniform（註冊方式待查證）。估計：40° 時 4 公尺高的樹擋住後方 4.8 公尺、1.8 公尺的懸崖擋 2.1 公尺。

**地圖邊界**：焦點 = 玩家，只夾在地圖範圍內，拿掉 `clamp_focus` 的不對稱夾限（鏡頭一轉就不成立）。外圍地面 30 → 40 公尺（允許範圍內地面範圍外接半徑最大約 30.3 公尺），界外用 `ground_grid.gdshader` 現有的 `outside_color`、`edge_color` 壓暗再加一層邊霧。靠邊時生怪帶有一部分落在界外，生成器本來就會拒絕，和無頭一致。

**輸入重映射**：鏡頭偏移是 (cos p·sin ψ, sin p, cos p·cos ψ)·d，畫面「上」= (0, −1).rotated(−ψ)，所以 `world = input.rotated(-yaw)`。符號測試：yaw 90° 按「上」，玩家往 −X 走。`RunBot` 不重映射。

**小地圖**：維持北朝上，畫出地面範圍旋轉後的梯形與北方標記；`world_to_map` 不變（`test_hud_logic` 不受影響）。跟著鏡頭轉列 backlog。

**主城**：同一套操作，`hub.json` 加鏡頭限制；`hub.gd:115` 重映射；點地走平地快速路徑。

### 3.5 點地

- 先把射線裁進 [Hmin − 0.1, Hmax + 0.1] 的高度區間，在 XZ 上每步 0.5 格找第一個 `ray.y − H(x, z)` 變號的位置，再二分 6 次（誤差 < 1 公分）。
- 40° 時最多約 200 個樣本，只在左鍵按住時每幀算。
- 沒有地形時走平面相交，結果和現在完全相同；`ground_to_screen` 改成反投影 `(p.x, H(p), p.y)`。
- 驗證：4 個 yaw × 3 個俯角，各點 10 個已知點，誤差 < 0.3 公尺。

### 3.6 懸崖與障礙物的視覺語言

| | SOLID（岩、樹、礦、柱、牆） | CLIFF（地形陡坡） | 可走的坡 |
| --- | --- | --- | --- |
| 形體 | 立體物件，有輪廓、接地陰影 | 地形本身的陡面：條紋岩壁材質，頂緣一條亮邊、底部一條暗線 | 和平地同材質，只有明暗差 |
| 來源 | 地圖檔的障礙物 | 懸崖遮罩貼圖直接給地形 shader（**畫面和邏輯同源**） | 坡度 ≤ 0.5 |
| 誰被擋 | 所有人 | 只有玩家 | 沒有 |
| 小地圖 | 實心色塊 | 細線或斜線 | 高度淡淡暈染（可選） |
| 回饋 | — | 玩家貼邊滑；怪物爬的時候變慢 | — |

### 3.7 製作工具與閘門

- `tools/terrain_preview.gd`（無頭）：高度色階、懸崖、坡度違規、障礙物、水坑、霧模板、軌道、出生點畫成俯視 PNG。
- `tools/scatter_obstacles.gd`（離線）：泊松取點、雜訊控制密度、樹叢、尺寸分布、kind 比例；樹叢內間距只有「重疊成一團」或「≥ 3 公尺」（配合窄縫規則）；避開懸崖、坡道、水坑、出生點、軌道；固定種子，結果寫回地圖檔，執行期不做隨機。
- 閘門（`tests/unit/test_terrain_rules.gd` 等）：
  1. terrain、camera 的 schema，地形引用存在。
  2. 坡度兩極化：坡度在 (0.5, 1.0) 之間的格子只能在漸變區，總面積 ≤ 可走面積的 0.5%。
  3. 起伏預算：任何 68 × 68 公尺視窗 max − min ≤ 3 公尺；全圖 ≤ 4 公尺。
  4. 玩家連通：玩家遮罩只有一個連通區，出生點在裡面。
  5. 怪物連通：沿用 `disconnected_cells`（只看 SOLID）。
  6. 玩家繞路比 ≤ 1.8（`MapRules.detour_ratios` 用玩家遮罩）。
  7. 窄縫：0 或 ≥ 3 公尺，玩家遮罩下也一樣；坡道寬 ≥ 5 公尺。
  8. 懸崖帶寬 ≤ 1.5 公尺（小於拾取半徑）；連續懸崖每 30 公尺內要有坡道。
  9. 水坑、霧模板、軌道、出生點都不在懸崖上；出生點坡度 ≤ 0.2、軌道坡度 ≤ 0.3。
  10. 鏡頭：`CameraMath.footprint` 在俯角 × 距離 × yaw 的所有格點上 ⊆ 邏輯視野＋邊距；鏡頭臂保險在出貨地圖上不觸發。

### 3.8 不規則水坑與霧

```json
"puddles": {
  "shapes": [
    {"blob": [[12, -30, 4.5], [17, -27, 3.0], [9, -25, 2.5]]},
    {"polygon": [[-40, 22], [-31, 18], [-24, 24], [-29, 33], [-41, 31]]}
  ]
}
```

- 舊的圓形格式繼續接受（凍結快照不受影響）；霧改成 `templates`（一組不規則形狀，用地圖危險的亂數做旋轉與縮放）。
- CPU：水坑在載入時、霧在出現時點陣化到 0.5 公尺格；霧用共用計數格（出現加、消失減）。`contains`、`conceals` 都變 O(1)——600 隻怪只要讀 600 次，霧變大成本反而下降。
- 算繪：水坑由地形 shader 讀遮罩畫（變暗、反光、配合淺窪）；霧用輪廓網格（`Geometry2D.triangulate_polygon`，頂點色記離邊距離做柔邊），三層貼地。

### 3.9 礦坑軌道

- 採 4 連通的 `RailNetwork` 擴充：加線、交叉、匯流、環線、側線、盡頭線；轉角弧形只做在外觀，邏輯照舊一格一格走；`is_single_network` 閘門保留。
- 8 連通或真正的曲線邏輯要動 `RailNetwork`、`GhostCarts` 與閘門，列 backlog。
- 軌道變多，礦車的暴露變多：礦車數量要讓「離軌道 1.5 公尺內的可走面積比例」維持在現值 ±10%，並重跑矩陣。

## 4. 分階段計畫

| 階段 | 工作包 | 內容 | 重凍基準 |
| --- | --- | --- | --- |
| A 自由鏡頭與相對移動 | WP6E.1～6E.4 | `CameraMath`、`ViewFrame`、邏輯視野進資料；生怪跟著旋轉；環繞鏡頭；WASD 相對鏡頭、小地圖、主城、設定 | 不用（yaw = 0 位元一致） |
| （操作） | WP6E.5～6E.7 | 衝刺／瞬移與 bot | 要（bot 行為改變） |
| 0 技術驗證 | WP6I.0 | GPU 取高度的四項 API | — |
| B 高度格與三層通行 | WP6I.1～6I.6 | `TerrainField`、懸崖層、玩家遮罩、怪物攀爬、視線加速、實驗圖與閘門 | 不用（平地位元一致，快照只多新檔） |
| C 貼地與算繪 | WP6I.7～6I.13 | 地形算繪與參考高度、`GroundHeight`、怪群貼地、預警貼地、遮擋、頭目 Y 平滑、效能；WP6I.9 之後有**試玩檢查點**（地形看得到、怪物貼地，使用者確認懸崖手感才做 D） | 不用（只動算繪） |
| D 地圖重排與回歸 | WP6I.14～6I.20 | 障礙物 kind 與散佈工具、灰燼原野地形與障礙物、水坑與霧、礦坑軌道與梯田、效能、頭目在新地圖的回歸、總回歸 | 要 |

各階段的驗收標準與指令寫在兩份規劃書的各工作包。共通的：

```powershell
.\tools\run_tests.ps1                                  # 全部
.\tools\run_tests.ps1 -Select camera_math              # 只跑檔名含 camera_math 的
.\tools\check.ps1
.\tools\run_scenario.ps1 camera_orbit
.\tools\run_scenario.ps1 stress_600                    # 每種都 ×2，和改動前的版本交錯跑
.\tools\run_scenario.ps1 stress_600 --map=ashen
.\tools\run_scenario.ps1 stress_600 --map=deeps
.\tools\run_scenario.ps1 stress_600 --map=ashen --fog=on
```

**效能門檻**：機器正常的跑次最低 FPS ≥ 45、平均 ≥ 60，怪物合計 ms 在改動前的雜訊範圍內；怪物顯示的增加，走 GPU ≤ +0.05 ms、走 CPU 退路 ≤ +0.3 ms。

## 5. 對原提案的審視

### 5.1 優劣評析

**對的部分（照做）**：

- 邏輯留在 XZ 平面、不做 Y 判定——和本作「`core/` 不依賴場景樹、可無頭測試」的架構一致。
- 流場只把 SOLID 當阻擋、懸崖讓怪物通過——只多一張玩家遮罩，流場演算法不動。
- 不對每隻怪每幀做 3D 射線——本作本來就沒有物理節點，高度用 O(1) 查表。
- WASD 相對鏡頭、點地要重新檢查、懸崖與障礙物要一眼分得出來、低角度要處理遮擋——都是必要的。

**錯、不可行或要修正的部分**：

1. **俯角 20°～70°**：FOV 30° 的長焦下，20° 時畫面上緣只比地平線低 5°，40 公尺距離看到前方 119 公尺；要不露出剛生的怪，距離得 ≤ 5.7 公尺（等於貼在背後），不然邏輯視野要放到上百公尺、怪很久才走到。下限定 40°；更低的角度做成暫停中的拍照模式，列 backlog。
2. **SpringArm3D 防穿模**：專案沒有任何物理節點，SpringArm 沒有碰撞體可撞；要用它得替地形加 HeightMapShape3D。它還會把鏡頭拉近，讓地面範圍忽大忽小、縮放跳動。在 40°～70° 與起伏 ≤ 3 公尺下根本不會穿地；真正的問題是遮擋，用挖洞解決。
3. **AoE 用 Decal**：Godot 4.7 的 Decal 不能掛自訂 shader，本作的預警全部是 shader（填充、閃爍、扇形），所以改用細分網格＋貼地頂點 shader。
4. **「判定加 Y 容差」**：會破壞無頭的 2D 核心、SpatialHash 查詢、全部公式與基準，還會讓台地上的怪打不到。純 XZ 的代價是「1.8 公尺台地邊緣的怪可以打到下面的玩家」，用「起伏 ≤ 3 公尺」「懸崖帶 ≤ 1.5 公尺」兩個閘門讓它看起來合理；預警貼地顯示的正好是 XZ 的垂直投影，和判定一致。
5. **雙線性高度查詢**：和三角形網格在同一格內最多差 |h00 + h11 − h10 − h01| ÷ 4，懸崖格會浮腳或陷地；改用重心插值。

**原提案沒提到、但影響最大的**：

1. **生怪綁在鏡頭上**（第 1.4 節）：不解耦的話，玩家轉鏡頭、壓低就能改變怪從哪裡來、什麼時候到。
2. **參考高度**：地形讓前方地面變低時，剛生的怪會入鏡（第 3.4 節）。
3. **bot 在懸崖邊的尋路**：`RunBot` 是局部探測，沒有全域尋路，可能卡在台地邊，平衡數字會偏；實驗圖要量卡住時間（實際速度 < 意圖 20% 超過 3 秒的次數必須是 0），超標就加「bot 用玩家遮罩的粗流場」。
4. **確定性與凍結基準**：地形必須是 JSON、烘焙只用多項式運算，否則凍結快照與 schema 閘門管不到、跨平台結果可能不同。
5. **懸崖只擋玩家的公平性**：怪可以抄近路，玩家要繞坡道。對策：攀爬減速（爬的時候是靶）、懸崖帶窄、每 30 公尺一個坡道、玩家繞路比 ≤ 1.8、窄縫規則也用玩家遮罩檢查（避免口袋地形）；頭目出生點周圍要有足夠的無懸崖半徑；實驗圖完成後由使用者試玩確認。
6. **預警在低角度被壓扁**：40° 時遠處的預警在畫面上壓扁約 22%（sin 40° ÷ sin 55°），要加粗外框、設最低填充透明度、頭目施放點偏好可走區。
7. **小地圖與主城**：鏡頭能轉之後小地圖要畫視角；主城也要旋轉、重映射與點地。
8. **美術影響（階段 7）**：地表材質（灰燼、泥、草）與懸崖岩壁要三平面投影避免拉伸；懸崖模組沿 `cliff_segments` 擺放（P6 新項目，要估 AGY／Tripo 預算），外觀和線段距離 ≤ 0.3 公尺；光照 A/B 要包含 4 個 yaw 與 40°、70°（太陽方向固定，某些角度會逆光）；陰影距離對照 45 公尺上限；障礙物超過 200 個時每種一個 MultiMesh 並支援挖洞；VAT shader 要帶貼地 include。
9. **霧洩漏怪物位置**：霧裡的怪仍會透過傷害數字與投射物洩漏位置，霧變大後更明顯（已列試玩）。

### 5.2 待查證（WP6E.1、WP6I.0 在小場景驗證，結果寫進 `docs/dev-notes.md`）

| # | 項目 | 用在 |
| --- | --- | --- |
| 1 | MultiMesh 在 `vertex()` 裡的 `MODEL_MATRIX` 是否已含實例變換 | 怪群在 GPU 取高度 |
| 2 | `world_vertex_coords` 在 4.7 是否還在；模型空間加偏移時的縮放 | 同上 |
| 3 | `FORMAT_RF` 的 ImageTexture 用 `texelFetch` 在 Forward+ 取浮點 | 高度貼圖 |
| 4 | 全域 vec4 uniform 能否在執行期註冊 | 遮擋挖洞 |
| 5 | `Camera3D.keep_aspect` 的預設 | 寬螢幕的邏輯視野 |
| 6 | `InputEventMouseMotion.screen_relative` | 右鍵拖曳 |
| 7 | 拖曳時 `MOUSE_MODE_CAPTURED`，放開後 `warp_mouse` 還原 | 拖曳手感 |
| 8 | Decal 的 cull_mask 對 MultiMeshInstance3D 圖層的行為 | 方案比較 |
| 9 | FogVolume 與體積霧在 Forward+ 的 GPU 成本 | 階段 7 的霧區選項 |

第 1～3 項任一不成立，怪群貼地改走 CPU（寫入緩衝區時順便寫 Y，預算 ≤ +0.3 ms）。
