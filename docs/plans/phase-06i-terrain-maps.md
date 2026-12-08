# 階段 6I：地形與地圖（緩坡、懸崖、障礙物；兩張地圖重排）

> 2026-11-30 建立。來源：使用者回覆（`docs/archive/response-2026-11-30.md`）「灰燼原野 1～3」「礦坑 2」與「3D 幸存者」一節，以及同日問答（**完整版**：緩坡＋懸崖只擋玩家＋障礙物雙方都擋）。
> 技術評估、現況盤點（含檔案與行號）、方案比較都在 `docs/reports/3d-terrain-evaluation.md`；本規劃書只寫怎麼做與怎麼驗收，引用該報告的節號。
> 排在 6H 之後、WP7.0 之前：地形要在階段 7 的地面美術之前定案。前置是 6E 的邏輯視野（WP6E.1～6E.2）。
> 共 22 個工作包：技術驗證 1、B 高度格與三層通行 6、C 算繪與貼地 7、D 地圖重排與回歸 8。WP6I.9 做完（地形看得到、怪物貼地）後有一個**試玩檢查點**，使用者確認懸崖手感才做 D。
> 標記同 `phase-06d-review-fixes.md`（【使用者】【解讀】【提案】【待決定】）。
> **2026-12-05 修訂（D-25，`phase-06j-roster-lore.md`）**：
> - 地圖顯示名改成灰燼邊疆、尼達維勒深淵（ID 不變），怪物換成 6J 的新名單。
> - 灰燼邊疆改成純開闊、**沒有懸崖**（WP6I.15）。
> - 礦坑加一座高台鍛爐區，**不做低窪熔岩溝**；原 WP6I.17 拆成地形（6I.17）與軌道（6I.18）兩包，之後的編號順延一號（21 → 22 包）。
> - `3d-terrain-evaluation.md` 是當時的報告，不改。

> **2026-12-08 修訂（D-27）**：6I 排在 6H.7 之後，6K.6 插在 6I.18 之後（`00-master-plan.md` 第 5 節）。各工作包的補充：
> - **6I.3**：「玩家走得到」的使用者名單加入下列項目（都在 6O）：
>   - 場地互動物件
>   - 金袋侏儒的逃跑路線
>   - 6 座火盆的取樣
>   - 灰泥死亡泥坑
> - **6I.6**：閘門加兩條：
>   - 新地形放得下 6 座火盆（兩兩 ≥32 公尺）。
>   - 互動物件不在懸崖帶。
> - **6I.15、6I.17**：排障礙物密度時，要留空地給互動物件。
> - **6I.16**：水坑維持 ×0.8。這是 12-05 的決定，`story.md` 寫的 −35% 不採用。
> - **6I.20**：對戰 bot 照 6P.3 的新基準。

## 1. 回覆原文與對應

| 回覆 | 處理 |
| --- | --- |
| 3D 幸存者 2：緩坡、淺谷、低台地；懸崖只擋玩家、怪物可通過；障礙物雙方都擋；單一高度 `y = get_height(x, z)`；不跳躍 | B（WP6I.1～6I.6） |
| 3D 幸存者 3：邏輯留在 XZ、流場只擋 SOLID、玩家擋 SOLID＋CLIFF、O(1) 高度查詢、實體與預警貼坡、點地準確、懸崖與障礙物分得出來、低視角遮擋 | B、C（WP6I.7～6I.13） |
| 3D 幸存者 4：「本案地圖地形請隨之優化」 | D（WP6I.14～6I.18） |
| 灰燼原野 1「障礙物可再增加…樹木、石頭、礦石…分佈合常理，且多變化」 | WP6I.14、6I.15 |
| 灰燼原野 2「水坑在多點，有些應該是要大面積，不規則形狀」 | WP6I.16 |
| 灰燼原野 3「濃霧要大面積不規則形狀」 | WP6I.16 |
| 礦坑 2「礦車軌道多點，縱橫交錯，分佈合常理，且多變化」 | WP6I.18 |
| 2026-12-05：灰燼邊疆不要懸崖，維持開闊緩坡；礦坑「不用低窪熔岩溝，整體地圖還是開闊，但保留交錯軌道與石柱配合」 | WP6I.15、6I.17、6I.18 |

## 2. 前置條件

- 6E 做完（邏輯視野、環繞鏡頭、衝刺／瞬移）；6J、6H 做完（新怪物名單、`boss_duel` 與公平性閘門，6I.20 要重跑）。
- 讀評估報告第 1、2、3 節。
- 6E.5 的【待決定】（瞬移能不能越過障礙物與懸崖）已定；沒回覆就是「不能」。

## 3. 規則（寫進規格 SX-35）

| 通行 | 例子 | 玩家 | 怪物 | 視線、投射物、技能、生怪 |
| --- | --- | --- | --- | --- |
| WALKABLE | 平地、緩坡（坡度 ≤ 0.5） | 可走 | 可走 | 不擋 |
| CLIFF | 台地邊緣的陡坡（由地形推導） | **擋** | 可爬過（速度 ×0.6） | **不擋** |
| SOLID | 岩、樹、礦、柱、牆（地圖檔的障礙物） | 擋 | 擋（流場繞路） | 擋（同現在） |

- 任意 (x, z) 只有一個高度；沒有跳躍、沒有多層地形。
- 所有命中判定維持純 XZ。

## 4. 工作包

### WP6I.0 技術驗證

在不進主程式的小場景驗證（評估報告第 5.2 節第 1～4、8、9 項），結果寫 `docs/dev-notes.md`：

1. MultiMesh 在 `vertex()` 裡的 `MODEL_MATRIX` 是否已含實例變換。
2. `world_vertex_coords` 在 4.7 是否還在；在模型空間加偏移時的縮放處理。
3. `FORMAT_RF` 的 ImageTexture 用 `texelFetch` 在 Forward+ 取浮點。
4. 全域 vec4 uniform 能否在執行期註冊。
5. Decal 的 cull_mask 對 MultiMeshInstance3D 圖層（只為了記錄方案比較）。
6. FogVolume 的 GPU 成本（給階段 7 的霧區選項）。

**驗收**：第 1～3 項的結論決定 WP6I.9 走 GPU 還是 CPU；第 4 項決定 WP6I.11 的做法。

**重凍**：不用。開工前先跑一次 `freeze_baseline` 確認數字不變（規則：先凍、確認、再改）。

### B. 高度格與三層通行

#### WP6I.1 TerrainField

1. 新增 `core/terrain_field.gd`：讀 `data/world/terrain/<id>.json` 的特徵清單（valley、mound、basin、plateau 含 rim 與 ramps），在載入時烘焙成 0.5 公尺的高度格 H（評估報告第 3.1 節的格式與合成順序）。
2. 推導：重心插值的 `height_at`、坡度、CLIFF 場 f、怪物爬升包絡 Hc、全圖最低高度 Hmin、每個流場格的 `climb_scale` 與 `climb_cost`、玩家可到達標記 `is_player_reachable`。
3. 只用多項式運算（smoothstep、線性、sqrt），保證跨平台確定性。
4. 同一個行程內依 id 快取（測試與矩陣會建很多場戰鬥）。
5. 新 schema `docs/schema/terrain.schema.json`（x-data `data/world/terrain/*.json`）；地圖檔加 `"terrain": "<id>"`，沒有就是平地（`test_data_schema` 檢查引用存在）；GameData 載入。
6. `tools/freeze_baseline.gd` 會複製 `data/world/terrain/`（它只複製 .json，確認涵蓋子目錄）。

**驗收**：`test_terrain_field`（插值與網格一致、坡度、f 場、Hc 不低於 H、Hmin、快取、同一份資料兩次烘焙結果逐位元相同）；平地地圖的 `test_bot_run` 與快照完全不變。

#### WP6I.2 懸崖層

1. 新增 `core/cliff_tracer.gd`：對 f 場做帶線性內插的 marching squares，得到封閉折線，再用 Douglas–Peucker（0.2 公尺）簡化成 `cliff_segments`；去掉面積 < 1 m² 的小圈。
2. `core/arena_map.gd`：`set_cliffs(segments, mask)`、`is_cliff(p)`；`resolve_circle`、`overlaps_circle`、`segment_clear`、`build_blocked_cells` 加參數 `include_cliffs := false`（**預設不含懸崖，怪物的結果完全不變**）；懸崖線段建索引。

**驗收**：`test_cliff_layer`：玩家（`include_cliffs = true`）穿不過懸崖；沿 45° 懸崖滑動時切向速度 ≥ 輸入切向分量的 90%、法向晃動 < 0.05 公尺；預設參數的結果和加懸崖前完全相同。

#### WP6I.3 玩家遮罩的使用者

改評估報告第 2 節「玩家：SOLID + CLIFF」那一列的每一處：

1. `game/player/player_motor.gd`：移動與出生點。
2. `core/grid_path_finder.gd`：它用到的 `ArenaMap.build_blocked_cells`、`overlaps_circle`，以及 `find_path`／`_string_pull` 裡的 `segment_clear`（點地移動繞懸崖走坡道）。
3. `game/bot/run_bot.gd:273` 的探測（漏了 bot 會磨在懸崖邊，平衡數字會偏）。
4. `game/run/chest_field.gd` 的 `landing_point`、`game/run/gear_drop_field.gd` 的 `drop`（掉落物不能落在懸崖帶）。
5. `game/enemies/event_director.gd` 的 `_start_defense`（改用 `is_player_reachable`），以及 6J 加的事件物件落點：號角低鳴、火盆、熔角銘文殘碑（WP6J.5、6J.6）。
6. `game/arena/proving_grounds.gd`（試煉場有地形時才需要）。
7. **衝刺**：貼懸崖滑；**瞬移**：落點要可站、玩家可到達；能不能越過懸崖照 6E.5 的決定。
8. `test_data_schema` 的出生點與水坑檢查；`stress_600` 的走位路線。

**驗收**：`test_player_mask`（每個使用者各一個案例：寶箱不落在懸崖帶、點地繞坡道、瞬移不落在懸崖上……）。

#### WP6I.4 怪物攀爬

1. `core/flow_field.gd` 的 `_build_wall_penalty` 加上地形的攀爬成本（約 7），總和夾在 `MAX_WALL_COST` 內。
2. `game/enemies/enemy_manager.gd` 的 `_advance_all`：在既有的 `cell` 讀 `climb_scale`（懸崖格 0.6），乘在期望速度上；飛行怪不讀。
3. 頭目套同一規則。
4. 參數放 `data/engine/crowd.json`（補 schema）。
5. 記錄生成成功率（`lengths` 會因為改走坡道而變長，`max_path_ratio` 會拒絕更多生成點；評估報告第 3.2 節）。

**驗收**：`test_monster_climb`：怪物越過懸崖追到玩家；在懸崖上速度 ×0.6；只有繞坡道比較省時才繞。

#### WP6I.5 視線與線段查詢加速

`line_of_sight`、`sight_end`、`obstacle_within`、`segment_clear` 改成沿障礙物索引格走（保守的 supercover，剛好穿過格角時兩邊都走；每次查詢用 stamp 陣列去重；`sight_end` 取所有候選的最小 t）；沒有索引時退回全掃。**結果和全掃完全相同**。障礙物變成 2～3 倍時不會變慢（`segment_clear` 也是 bot 探測與拉線在用，矩陣的時間也會受益）。

**驗收**：`test_los_traversal`：隨機 1 萬條線段和全掃結果完全相同，`sight_end` 的 t 也相同；`stress_600 --map=ashen` 看得到加速。

#### WP6I.6 地形實驗圖、閘門、預覽工具

1. 實驗圖 `map_terrain_lab`（`data/world/maps/` 與 `data/world/terrain/`）：一座台地（懸崖＋兩條坡道）、一條山谷、兩座土丘、一個窪地水坑、幾組障礙物。
2. 新閘門 `tests/unit/test_terrain_rules.gd`（第 6 節的地形閘門）；`core/map_rules.gd` 加玩家遮罩版（連通、繞路比、窄縫）。
3. `tools/terrain_preview.gd`（無頭）：高度色階、懸崖、坡度違規、障礙物、水坑、霧模板、軌道、出生點畫成俯視 PNG，輸出 `.artifacts/terrain/<map>.png`。
4. 實驗圖用 BotRun 跑 N 局：卡住時間（實際速度 < 意圖速度 20% 持續超過 3 秒）的次數必須是 0；超標就多開一包「bot 用玩家遮罩的粗流場」。
5. `stress_600` 實驗圖 ×2，當新基準（這時還沒畫地形，只量邏輯成本）。

**試玩檢查點**：實驗圖在這一包只有灰盒（地面還是平的畫法，懸崖用除錯疊圖顯示）；**C 的 WP6I.7～6I.9 做完後**，請使用者在實驗圖試玩懸崖手感（`arena.tscn -- --map=map_terrain_lab`），確認「懸崖只擋玩家」可以接受再做 D。不能接受就改成「懸崖也擋怪」或拿掉懸崖（資料格式不用改）。

**驗收**：閘門全過（含懸崖帶寬 ≤ 1.5 公尺）；預覽圖；bot 卡住次數 0。

```powershell
.\tools\run_tests.ps1 -Select terrain
.\tools\run_tests.ps1 -Select cliff
.\tools\run_tests.ps1 -Select player_mask
.\tools\run_tests.ps1 -Select monster_climb
.\tools\run_tests.ps1 -Select los_traversal
.\tools\run_tests.ps1 -Select map_rules
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/terrain_preview.gd -- --map=map_terrain_lab
```

**重凍**：既有地圖不重凍；快照只多實驗圖的檔案（先凍，確認只多了新檔）。

### C. 算繪與貼地

#### WP6I.7 地形算繪與參考高度

1. `game/arena/terrain_view.gd`：32 × 32 公尺分塊的 ArrayMesh，三角形切法和 `TerrainField` 同一條對角線。
2. `terrain.gdshader` 取代 `ground_grid.gdshader`（評估報告第 3.6 節）：懸崖遮罩→條紋岩壁、頂緣亮邊、底部暗線；水坑遮罩；界外壓暗與邊霧。H、Hc 用 R32F 貼圖，懸崖與水坑用 R8。
3. 障礙物：底部 = 範圍內最低的 H − 0.2，高度往上補。
4. **鏡頭參考高度**（必要，評估報告第 3.4 節）：焦點 Y = 全圖最低高度 Hmin。
5. 小地圖：懸崖畫細線，高度淡淡暈染（可選）。

#### WP6I.8 GroundHeight 與點地

1. `game/arena/ground_height.gd`：統一的「地面高度 + 偏移」查詢；取代評估報告第 1.1 節的 55 行常數高度（17 個檔）與情境裡的幾處。
2. 點地：`screen_to_ground` 改光線步進＋二分（第 3.5 節）；`ground_to_screen` 加 H。沒有地形時走平面快速路徑，結果和現在完全相同。主城走平地快速路徑。

**驗收**：`test_ground_height`、`test_ground_pick`（4 個 yaw × 3 個俯角，各點 10 個已知點，誤差 < 0.3 公尺）。

#### WP6I.9 怪群與實體貼地

1. 新增 `terrain_height.gdshaderinc`：剛體實例只在原點（`MODEL_MATRIX[3].xz`）取一次 Hc、整體平移（不逐頂點取，否則坡上的身體會被剪切）；偏移換到模型空間或用 `world_vertex_coords`（依 WP6I.0）。
2. `enemy_greybox.gdshaderinc`、隱形版、菁英與頭目外框（6D.6）的 `vertex()` 都套同一段；陰影 pass 共用。
3. `enemy_view.gd` 的 `custom_aabb` Y 改成 [Hmin, Hmax + 最高的怪]。
4. 魂晶、投射物、敵方投射物、掉落物、寵物：CPU 寫緩衝區時順便寫 Y（Hc）。
5. WP6I.0 失敗的話，怪物也走 CPU（預算 ≤ +0.3 ms）。

**驗收**：情境 log 的自動貼地檢查：玩家、抽樣 50 隻怪、魂晶的 |Y − (H 或 Hc) − 偏移| < 0.05 公尺。

#### WP6I.10 預警與技能地面效果貼地

1. 新增 `ground_conform.gdshaderinc`（逐頂點 3 次 `texelFetch` 做重心插值）。
2. 圓盤、扇形、長條、環改成細分網格（約 200～600 頂點）；ShaderMaterial 複製現有的無光照透明外觀與填充（`threat_view.gd`、`skill_view.gd`）。
3. 霧的三層、軌道、礦車、衝刺殘影也貼地（`fog_patch_view.gd`、`map_dressing.gd`、`ghost_cart_view.gd`）。
4. 陡面加深度偏移避免 z-fighting；預警加粗外框、設最低填充透明度（40° 時遠處預警壓扁約 22%）。

#### WP6I.11 遮擋挖洞與鏡頭保險

1. `occluder_fade.gdshaderinc` 套在地形與障礙物材質：比玩家近、又在玩家螢幕位置半徑約畫面高 10% 內的片段用 4 × 4 抖動挖掉（沿用怪物隱形的抖動圖案）。
2. 【提案】玩家剪影（next_pass 關深度測試）。
3. 鏡頭臂保險：沿鏡頭臂 8 個樣本，H + 1 公尺高過鏡頭臂就暫時抬高俯角；測試確認出貨地圖從不觸發。
4. 【提案】參考高度升級成視窗內最小值（可選；全圖約 200 公尺見方時差別不大）。

#### WP6I.12 頭目貼地與情境

1. 頭目在 CPU 上平滑 Y（數量少，可以做時間平滑）。
2. 頭目施放點偏好可走區（避免預警大半落在懸崖立面上）。
3. 新情境：`terrain_climb`（怪物爬崖序列）、`terrain_telegraphs`（坡上的頭目預警）、`terrain_walk`（玩家沿懸崖滑、走坡道、點地）、`terrain_camera`（4 yaw × 3 俯角；站在樹後、懸崖下）。
4. 在實驗圖重跑 `camera_orbit`，生怪入鏡計數 = 0。

#### WP6I.13 效能

`stress_600` 實驗圖、預設、`--map=ashen` 各 ×2，和 6I 之前的版本交錯跑；記 GPU ms；寫 `docs/reports/phase-06i-perf.md` 上半。怪物顯示的增加：走 GPU ≤ +0.05 ms、走 CPU ≤ +0.3 ms。

**C 的重凍**：不用（只動算繪）。

### D. 地圖重排與回歸

#### WP6I.14 障礙物種類與散佈工具

1. 圓柱障礙物加 `kind`，比照方塊已有的 `box_kinds` 與地圖檔的 `greybox_colors`：`add_circle(center, radius, height, kind)`、`circle_kinds`、`from_layout`、`arena.gd` 的 `_build_obstacles` 依 kind 上色與造型、小地圖顏色。
2. `tools/scatter_obstacles.gd`（離線）：泊松取點、雜訊控制密度、樹叢、尺寸分布、kind 比例；樹叢內間距只有「重疊成一團」或「≥ 3 公尺」；避開懸崖、坡道、水坑、出生點、軌道走廊；固定種子；結果寫回地圖檔（執行期不做隨機）。

#### WP6I.15 灰燼邊疆：地形與障礙物

【使用者】障礙物增加，樹木、石頭、礦石…分布合常理、多變化。2026-12-05 改：灰燼邊疆**沒有懸崖**，整張是開闊緩坡（`story.md` 的灰燼邊疆）。【提案】：

1. 地形 `terrain_ashen_marches`：
   - 純開闊緩坡：一條貫穿的淺谷（深約 1 公尺）、2～3 座土丘、2～3 個窪地。
   - 窪地放不規則的大灰泥水坑（6I.16）。
   - **不做台地與懸崖**。新閘門：這張圖的懸崖面積 = 0。
2. 障礙物約 90 → **180～240** 個，分三區：
   - 焦黑枯木群：沿谷地兩側成帶狀。
   - 農舍廢墟：半塌石牆、燒焦木柵，用方塊（SOLID）。
   - 開闊焦土：零星碎石與殘破路標，大片空地留給溜怪。
   - 原提案的「岩質高地」「礦脈露頭」取消，礦石（kind `ore`）改放礦坑（6I.17）。
3. 新閘門：可走區中，至少 60% 的位置離最近障礙物 ≥ 4 公尺（維持「開闊、少障礙」的倖存者節奏）。
4. 頭目出生點周圍沒有懸崖的半徑 ≥ 最大預警半徑 + 衝刺距離（6I.20 的閘門；這張圖沒有懸崖，自動滿足）。

#### WP6I.16 灰燼邊疆：水坑與霧

【使用者】水坑多一點、有大面積不規則形狀；濃霧大面積不規則。2026-12-05：改名為灰泥水坑與火山灰霧（`story.md`），形狀與數量照下面的提案：

1. 資料格式（舊的圓形格式繼續接受，凍結快照不受影響）：

   ```json
   "puddles": {
     "shapes": [
       {"blob": [[12, -30, 4.5], [17, -27, 3.0], [9, -25, 2.5]]},
       {"polygon": [[-40, 22], [-31, 18], [-24, 24], [-29, 33], [-41, 31]]}
     ]
   }
   ```

2. 水坑【提案】12 個圓 → **14～20 個**，其中 3～5 個是 60～200 m² 的不規則大坑，放在窪地；其餘小坑沿谷地分布。移速 ×0.8 不變（不採用 `story.md` 的 −35%，2026-12-05）。
   - `Puddles.contains` 的介面不變：判定點陣化之後，灰泥爬行者的 `puddle_haste`（WP6J.1）照用。
3. 霧【提案】改用不規則模板（`templates`：一組形狀，用地圖危險的亂數旋轉與縮放），等效半徑 6～9 → **9～15 公尺**；出現頻率、持續時間不變。
   - 頭目放的霧（`fog` 招，WP6J.1）仍走 `add_patch`：圓形，或用同一組模板。灰霧獵殺者的 `fog_veil` 跟著新的判定走。
4. 判定點陣化成 O(1)（評估報告第 3.8 節）：霧變大，成本反而下降。
5. 算繪：水坑由地形 shader 讀遮罩畫；霧用輪廓網格疊三層、貼地。
6. 改寫 `test_data_schema` 的 `_check_puddles`、`_check_fog`；情境 `ash_puddles`、`ash_storm`；`stress_600 --fog=on` 用新格式。
7. 修訂 SX-22。

#### WP6I.17 尼達維勒深淵：地形與障礙物

2026-12-05 新增（從原 6I.17 拆出）。【使用者】「不用低窪熔岩溝，整體地圖還是開闊，但保留交錯軌道與石柱配合」。【提案】：

1. 地形 `terrain_nidavellir_deeps`：
   - 整體開闊、平緩。
   - **一座高台鍛爐區**：台地高 1.5～1.8 公尺，四周是岩壁斷層懸崖（CLIFF），至少 2 條坡道；台上放廢棄巨型鍛爐（SOLID）。
   - **不做低窪熔岩溝**；熔岩流槽只在階段 7 當裝飾。
2. 障礙物：
   - 巨型支撐礦柱：沿軌道兩側成列，和軌道搭配（6I.18 一起調）。
   - 木質鷹架、礦渣堆。
   - 發光礦脈（kind `ore`，只當障礙物，不掉礦石）。
3. 閘門：6I.6 的地形閘門全部適用；可走區 60% 離障礙物 ≥ 4 公尺的閘門也套到這張圖。
4. 頭目出生點不能靠近高台的懸崖（6I.20 的閘門，這裡先遵守）。

#### WP6I.18 尼達維勒深淵：軌道

【使用者】軌道多一點、縱橫交錯、合理且有變化（原 6I.17 的內容）：

1. 軌道 4 條貫穿 → **7～9 條**：至少 4 個交叉、2 個環、2～3 條側線或盡頭線（`core/rail_network.gd` 維持 4 連通；轉角弧形只做外觀；`is_single_network` 閘門保留）。
2. 軌道不進懸崖帶、不上高台。
3. 礦車數量：讓「離軌道 1.5 公尺內的可走面積比例」維持在現值 ±10%（軌道變多，礦車暴露會變多）。
4. 加開礦車（`carts` 招，WP6J.1）在新軌道上重驗：最小距離、雙向、到期。
5. ~~採礦梯田~~：**使用者 2026-12-03：先不做**（`docs/backlog-v1.1.md`；高台鍛爐區已在 6I.17）。
6. 情境 `deeps_layout`、`deeps_hazards`；俯視預覽圖。

#### WP6I.19 效能

`stress_600` 的 ashen、deeps、`--fog=on`、預設各 ×2，和 6I 之前的 commit 交錯跑；寫 `phase-06i-perf.md` 下半。門檻：機器正常的跑次最低 FPS ≥ 45、平均 ≥ 60，怪物合計 ms 在改動前的雜訊範圍內。

#### WP6I.20 頭目在新地圖的回歸

1. 在新地形上重跑 `tools/boss_duel.gd`（6H.4）與公平性閘門（6H.1）。
2. 新閘門：每張地圖的頭目出生點，周圍沒有懸崖的半徑 ≥ 最大預警半徑 + 衝刺距離（礦坑看高台鍛爐區）。
3. 懸崖邊的情況用 bot 抽樣（把對戰放在懸崖、樹叢旁各 N 次）：會閃的 bot 仍避開 ≥ 85%。
4. 不達標就改地圖（坡道、懸崖位置、障礙物密度），必要時改預警。

#### WP6I.21 總回歸

1. 先凍、確認平地數字不變；換圖後重凍快照；更新 `test_bot_run` 的期望值。
2. 平衡矩陣 108 局、`balance_report`；重產 `BALANCE_GUIDE.md`；工作台若讀地圖資料就重跑 `build_workbench`。
3. 全部情境（含新情境）。
4. 報告 `docs/reports/phase-06i-balance.md`：預設難度兩張圖的通關數和 6H 對照，差異要有解釋（障礙物變多、繞路、生成點拒絕率、礦車暴露）。
5. 給使用者的試玩清單（第 8 節）。

```powershell
.\tools\run_scenario.ps1 stress_600 --map=ashen
.\tools\run_scenario.ps1 stress_600 --map=deeps
.\tools\run_scenario.ps1 stress_600 --map=ashen --fog=on
.\tools\run_scenario.ps1 deeps_layout
.\tools\run_scenario.ps1 ash_puddles
.\tools\run_tests.ps1
.\tools\check.ps1
```

## 5. 規格修訂

- 新決策 **D-21**（`01-spec.md` 決策表，建立本規劃的 commit 已寫）。
- 新規格（實作時寫入）：**SX-35** 三層通行與地形；**SX-36** 地圖重排（灰燼邊疆的地形、障礙物分區、水坑與霧的形狀；尼達維勒深淵的高台鍛爐區、礦柱與軌道）。
- **SX-22**（地圖危險）：水坑與霧的數量、形狀。
- **SX-24**（礦坑）：軌道。
- `04-architecture.md`：地形資料、`TerrainField`、雙通行遮罩、`GroundHeight`。
- `05-art-direction.md`：懸崖與障礙物的視覺語言、遮擋挖洞。
- `phase-07-art-3d.md`：地表材質、懸崖模組、三平面投影、各 yaw 角度的光照（建立本規劃的 commit 已加前置條件）。

## 6. 本階段的新閘門

| 閘門 | 工作包 |
| --- | --- |
| terrain schema；地圖檔的地形引用存在 | 6I.1 |
| 坡度兩極化：坡度在 (0.5, 1.0) 的格子只在漸變區，面積 ≤ 可走面積的 0.5% | 6I.6 |
| 起伏預算：任何 68 × 68 公尺視窗 ≤ 3 公尺，全圖 ≤ 4 公尺 | 6I.6 |
| 玩家可走區只有一個連通區，出生點在裡面；怪物連通（只看 SOLID） | 6I.6 |
| 玩家繞路比 ≤ 1.8 | 6I.6 |
| 窄縫 0 或 ≥ 3 公尺（玩家遮罩下也一樣）；坡道寬 ≥ 5 公尺 | 6I.6 |
| 懸崖帶寬 ≤ 1.5 公尺；連續懸崖每 30 公尺內有坡道 | 6I.6 |
| 水坑、霧模板、軌道、出生點不在懸崖上；出生點坡度 ≤ 0.2、軌道坡度 ≤ 0.3 | 6I.6 |
| 鏡頭地面範圍在所有姿勢下 ⊆ 邏輯視野＋邊距（地形圖上含參考高度）；鏡頭臂保險不觸發 | 6I.7、6I.11 |
| 可走區至少 60% 離最近障礙物 ≥ 4 公尺 | 6I.15、6I.17 |
| 灰燼邊疆的懸崖面積 = 0 | 6I.15 |
| 礦坑軌道：單一網路、至少 4 個交叉與 2 個環；不進懸崖帶與高台 | 6I.18 |
| 頭目出生點周圍無懸崖半徑 ≥ 最大預警半徑＋衝刺距離 | 6I.20 |

## 7. 階段驗收清單

- [ ] 技術驗證（WP6I.0）
- [ ] TerrainField、懸崖層、玩家遮罩、怪物攀爬、視線加速、實驗圖與閘門（WP6I.1～6I.6）
- [ ] 地形算繪、GroundHeight、貼地、預警貼地、遮擋、頭目、效能（WP6I.7～6I.13）
- [ ] 試玩檢查點（WP6I.9 之後、D 之前）：使用者在實驗圖確認懸崖手感
- [ ] 障礙物種類與散佈、灰燼邊疆地形與障礙物、水坑與霧（WP6I.14～6I.16）
- [ ] 尼達維勒深淵的地形（高台鍛爐區）與障礙物、軌道（WP6I.17、6I.18）
- [ ] 效能（WP6I.19）、頭目在新地圖的回歸（WP6I.20）
- [ ] 總回歸；追溯表、`check.ps1` 全綠（WP6I.21）

## 8. 使用者試玩清單

1. 實驗圖：懸崖只擋玩家的感覺、坡道夠不夠、怪物爬崖的樣子（檢查點）。
2. 灰燼邊疆：障礙物的分布與密度、還能不能順暢溜怪；大水坑與大霧的位置與頻率。
3. 尼達維勒深淵：高台鍛爐區的坡道與懸崖；軌道交錯與礦柱的搭配、礦車的威脅。
4. 各角度的可讀性：40° 時樹與懸崖會不會擋住；遮擋挖洞的效果。
5. 點地移動在起伏地形上準不準。

## 9. 收尾

每個工作包：驗證 → 更新追溯表與 STATUS → commit → 提醒 `/clear`。WP6I.21 做完，STATUS 的下一個工作包改成 WP7.0；玩法凍結點到這裡（D-18 修訂）。
