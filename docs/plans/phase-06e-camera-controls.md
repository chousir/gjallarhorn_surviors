# 階段 6E：鏡頭與操作（自由環繞鏡頭、衝刺／瞬移）

> 2026-11-30 建立。來源：使用者回覆（`docs/archive/response-2026-11-30.md`）「其他 7、8」與「3D 幸存者」一節的鏡頭部分，以及同日問答（俯角 40°～70°；加衝刺、不無敵、魔法師是瞬移）。
> 技術評估在 `docs/reports/3d-terrain-evaluation.md`（第 1.2～1.4、3.0、3.4、3.5 節）；本規劃書只寫怎麼做與怎麼驗收。
> 排在 6D 之後、6F 之前：之後所有平衡都在新操作下調；鏡頭的「邏輯視野」是 6I 地形的前提。
> 標記同 `phase-06d-review-fixes.md`（【使用者】【解讀】【提案】【待決定】）。

## 1. 回覆原文與對應

| 回覆 | 處理 |
| --- | --- |
| 「滑鼠滾輪要可選配滾輪縮放距離」 | WP6E.3（縮放）、6E.4（設定開關） |
| 「滑鼠右鍵拖曳可自由調整水平旋轉（Yaw）與仰角高低（Pitch，設定合理上下限例如 20°~70°）」 | WP6E.3；問答定 **40°～70°**（20° 不可行，評估報告第 3.4 節） |
| 3D 幸存者 1：維持 55° 預設、防穿地 | WP6E.3（預設）；防穿地在 6I.11（平地不會穿地） |
| 3D 幸存者 3：WASD 相對鏡頭、滑鼠點地要準 | WP6E.4；地形上的點地在 6I.8 |
| 問答：頭目要像黑帝斯 → 加衝刺，不無敵，魔法師是瞬移 | WP6E.5～6E.7 |
| 2026-12-03 審稿回覆：「瞬移跟閃避都有無敵時間，當然還是會被定住」「瞬移貼牆會發動，但在原地，所以會進冷卻」 | WP6E.8（推翻 D-22 的「沒有無敵」與 WP6E.5 的貼牆【提案】） |

## 2. 前置條件

- 6D 做完。
- 讀評估報告第 1.4 節（生怪與鏡頭的耦合）與第 3.0 節（邏輯視野採用 R 方案）。

## 3. 工作包

### WP6E.1 鏡頭數學與邏輯視野

**新增**：

1. `core/camera_math.gd`（純函式，`core/` 不依賴場景樹）：
   - `footprint(pitch_deg, distance, vfov_deg, aspect, dip) -> PackedVector2Array`：鏡頭四個畫面角射到「參考面下方 dip 公尺」的平面，以焦點為原點、鏡頭朝向為 −Z 的局部座標。
   - `max_distance(pitch_deg, vfov_deg, aspect, half, margin, dip) -> float`：地面範圍剛好塞進 `half + margin` 的最大距離。
2. `core/view_frame.gd`：`pivot`、`yaw`、`rect`（局部的邏輯視野）；`to_world`、`to_local`、`contains`、`grown(margin)`、`aabb()`。換算 `world = pivot + (local − pivot).rotated(−yaw)`；**yaw == 0.0 時直接回傳原值**（保證位元一致）。
3. `data/engine/camera.json` 加 `logic_view_half`（24, 14）並搬入生怪用的邊距說明；新增 `docs/schema/camera.schema.json`，記上全部現有欄位（pitch、fov、distance、follow_rate、edge_margin……）與新欄位。重產 `BALANCE_GUIDE.md`。
4. `game/bot/bot_run.gd` 的 `VIEW_HALF` 與 10 個測試檔（`test_battle_level_up`、`test_crowd_pressure`、`test_crowd_stuck`、`test_deeps_flow`、`test_deeps_run`、`test_run_director`、`test_run_loot`、`test_bosses`、`test_monster_growth`、`test_spawn_director`）改讀同一個來源（值不變）。

**技術驗證**（小場景，不進主程式；結果寫 `docs/dev-notes.md`）：`Camera3D.keep_aspect` 的預設；`InputEventMouseMotion.screen_relative`；右鍵拖曳時 `MOUSE_MODE_CAPTURED`、放開後 `warp_mouse` 還原游標在 Windows 的行為。

**驗收**：`test_camera_math`（55°、40 公尺、16:9 的地面範圍是前 16.1、後 11.0、半寬 23.5；距離上限表第 3.4 節的數字）；`test_view_frame`（yaw 0 恆等、來回換算誤差 < 1e-5）；`test_bot_run` 與凍結快照**完全不變**。

**實作紀錄**（2026-12-02）：
- `ViewFrame.around(center, half, yaw)` 建出的矩形和原本的 `Rect2(pos − half, half × 2)` 同一個算式；yaw 0 時 `to_world`、`to_local`、`aabb` 直接回傳原值。`battle.step` 仍收 `Rect2`（呼叫端傳 `aabb()`），改收 `ViewFrame` 是 WP6E.2。
- 半寬只經 `ViewFrame.half_from(camera 區段)` 讀。`BotRun` 存在 `view_half`，**只有 `create` 會設**；用 `BotRun.new(battle)` 的情境不呼叫 `advance`，若要呼叫得先設 `view_half`。
- `test_camera_math` 在凍結快照上跑（第 3.4 節的表以快照的半寬與 `spawner.view_margin` 為前提）。`max_distance` 不含 45 公尺的使用者上限（那是 WP6E.3 的 `camera.json` 欄位）。
- 來回誤差 < 1e-5 只對生怪範圍內的點成立：Vector2 是 32 位元浮點，離 pivot 兩百公尺時誤差到 2.4e-5。
- 查證（`dev-notes.md` 第 4 節）：`keep_aspect` 預設固定高度；旋轉靈敏度用 `screen_relative`（`relative` 會乘上 `canvas_items` 縮放）；捕捉後 `warp_mouse` 還原差 1.2 像素以內。

### WP6E.2 生怪跟著邏輯視野旋轉

**改動**：

1. `Battle.set_view_frame(frame: ViewFrame)`（預設 yaw 0、pivot 玩家）；`battle.step` 改收 `ViewFrame`，不再收鏡頭的 `Rect2`。
2. 在局部座標算完再轉回世界：
   - `EnemySpawner._pick`（環帶）、`_recycle`（畫面外 4 秒回收）、`pick_position`。
   - `EventDirector._spawn_siege`（`_on_rect`、`_outward`）。
   - `SpawnDirector.spawn_boss`。
3. `game/arena/arena.gd:480～481`：pivot 與 yaw 用**平滑後的鏡頭焦點與 yaw**，不用玩家原始位置（無頭模式沒有鏡頭，pivot 就是玩家，和現在一樣）。
4. 寬螢幕：邏輯半寬取 max(24, 實際地面範圍半寬 − 3)；平衡與測試一律 16:9。

**驗收**：`test_spawn_rotation`：yaw 90° 與 37° 時，生成點都在旋轉後的視野＋邊距之外，回收也用旋轉後的矩形；yaw 0 的結果與改動前逐位元相同。

**實作紀錄**（2026-12-02）：
- `battle.step(delta, view: ViewFrame)` 直接收視野，**沒有另做 `set_view_frame`**（沒有其他地方要讀目前的視野）。生成器、事件、頭目的公開函式（`pick_position`、`spawn_batch`、`spawn_elite`、`spawn_boss`、`spawn_from`、`trigger_siege`）都改收 `ViewFrame`；固定矩形用 `ViewFrame.from_rect(rect)`（yaw 0）。
- 在局部座標算完、通過前才 `to_world`，亂數的呼叫順序不變；障礙物、地圖範圍、走得到的檢查都用世界座標。回收照舊用含四邊的 `_inside`（`ViewFrame.contains` 不含右、下兩邊），點先 `to_local`。
- 遊戲內是 `Arena.view_frame()`：pivot = `camera.focus`（平滑、夾限後），yaw 0（鏡頭還沒有 yaw，WP6E.3 接上）；寬螢幕半寬 `CameraMath.logic_half`（16:9 就是 24）。
- 4 個情境（`chest_ui`、`combat_basic`、`horde_200`、`stress_600`）的 `spawn_batch`／`pick_position`／`spawn_elite` 暫時包 `ViewFrame.from_rect(camera.view_bounds())`，行為不變；`wave_surround`、`deeps_layout` 只有用 `view_bounds()` 的入鏡檢查，沒有改。改用 `Arena.view_frame()` 是 WP6E.3 的「連帶」。
- 遊戲內的生怪帶變了（不在凍結基準內）：前方 19.1 → 17 公尺、後方 14 → 17 公尺、左右不變（評估報告第 3.0 節）。前方餘裕 0.9 公尺（畫面上緣 16.1），比菁英幼巨魔、菁英鏽蝕魔像的半徑 0.98 小：生在環帶內緣時，身體在畫面上緣最多露出幾公分。後方餘裕 6 公尺，身高不成問題。`wave_surround` 的「生成當下畫面內 0 隻」只看中心點。
- 驗證：`balance_report` 前後除了產生時間完全相同；`test_bot_run` 與全部測試不變。反向檢查：拿掉 `to_world`／`to_local` 時 `test_spawn_rotation` 會失敗。

### WP6E.3 環繞鏡頭

**改動**（`game/camera/follow_camera.gd` 擴充，類別名不變）：

1. **yaw**：360° 自由；右鍵拖曳水平移動，`screen_relative.x × 0.25°/px`（靈敏度可調）。
2. **俯角**【使用者】40°～70°，預設 55°；右鍵拖曳垂直移動。
3. **縮放**【使用者】滾輪；使用者距離 24～45 公尺（預設 40），**實際距離 = min(使用者距離, 依俯角的上限)**，上限由 `CameraMath.max_distance` 算（55° 時 42.2、40° 時 27.8、60°～70° 時 45）。俯角抬回去時距離回到使用者設的值。
4. **重設**：中鍵或 Home → yaw 0、55°、40 公尺。【提案】Q／E 鍵盤旋轉（目前沒被佔用）。
5. **焦點 = 玩家**，只夾在地圖範圍內；拿掉 `clamp_focus` 那套不對稱夾限（鏡頭一轉就不成立）。
6. **地圖外**：外圍地面（`arena.gd` 的 `GROUND_PADDING`）30 → 40 公尺；界外用 `ground_grid.gdshader` 的 `outside_color`、`edge_color` 壓暗，再加一層邊霧。
7. `view_frame()` 回傳邏輯視野，`arena.gd:481` 的 `battle.step` 改用它；`view_bounds()` 只留給畫面用途（情境的入鏡檢查）。
8. 新動作（`project.godot`）：`camera_orbit`（右鍵）、`camera_zoom_in`／`camera_zoom_out`（滾輪）、`camera_reset`（中鍵、Home）。
9. 參數（俯角上下限、距離範圍、靈敏度）全部在 `camera.json`。

**連帶**：6 個情境改用邏輯視野（`horde_200`、`stress_600`、`wave_surround`、`chest_ui`、`deeps_layout`、`combat_basic`）；重寫 `test_follow_camera`。

**驗收**：
- `test_camera_math` 逐格檢查：俯角 40～70（每 1°）× 距離 24～上限 × yaw（每 15°），地面範圍都在邏輯視野 + 3 公尺內。
- `test_follow_camera`：拖曳改 yaw 與俯角、夾在範圍內、縮放夾在上限、重設。

**實作紀錄**（2026-12-02）：
- `FollowCamera`：`yaw`（弧度，`fposmod` 包在 [0, 2π)，重設時剛好是 0.0，邏輯視野走 yaw 0 的快速路徑）、`pitch_deg`、`user_distance`（滾輪）與實際 `distance` = min(使用者距離, `distance_limit()`)。上限一律以 16:9 算（`REFERENCE_ASPECT`）：畫面上下緣照到哪裡和長寬比無關，寬螢幕多照到的左右由 `CameraMath.logic_half` 加寬邏輯視野。`configure` 多收生怪邊距（`spawner.view_margin`）。公開的 `orbit`、`zoom`、`reset_view`、`set_pose`（情境與測試用）；不平滑 yaw，`Arena.view_frame()` 直接用 `camera.yaw`、實際距離與俯角。
- 輸入：按下（右鍵、滾輪、中鍵、Home）走 `_unhandled_input`，讓行商、天賦頁的右鍵與捲動面板先拿；拖曳中的移動與**放開走 `_input`**，選卡、寶箱在拖曳途中跳出來也收得到放開，不會卡在捕捉狀態；失去焦點、離開場景樹也會放開。拖曳用 `screen_relative`。往右拖畫面往右轉（yaw 變小）、往下拖俯角變大；Q／E 每秒 90°（【提案】，`rotate_speed`）。滾輪一格 2 公尺（`zoom_step`）。
- 只有遠征開放操作（`controls_enabled`，暫停選單開著或結算後關閉）；**主城維持 yaw 0、不能操作**（WASD 還沒相對鏡頭，WP6E.4）。但主城也拿掉了依畫面夾限：鏡頭現在跟著玩家走，不再固定在中間；延伸地面 20 → 40 公尺。
- `edge_margin` 刪除（資料、schema、`test_data_schema`）；新欄位 `pitch_min_deg`、`pitch_max_deg`、`distance_min`、`distance_max`、`orbit_sensitivity`、`zoom_step`、`rotate_speed`。
- 界外：`ground_grid.gdshader` 離邊界 16 公尺（`outside_fade`）內從壓暗的地面淡成場景背景色（`fog_color`，Arena 在換天色時、Hub 在建地面時設定）；淡出部分用自發光、不吃光照，才會和背景同色。
- 逐格檢查放在新檔 `test_camera_math_grid`（不是 `test_camera_math`：那個檔在凍結快照上跑，快照的 `camera.json` 沒有俯角與距離範圍）。用真的 `FollowCamera`（1600×900）把四角射到地面，再用和 `Arena.view_frame` 相同的 `ViewFrame` 換回局部座標比對：俯角 40～70（每 1°）× 使用者距離 24～45（每 1 公尺）× yaw（每 15°）× 不在原點的焦點，共 16,368 種姿勢，都在邏輯視野 + 3 公尺內（寬容 1e-3）。同時驗證距離上限與 yaw 的轉向（換算方向錯了就會失敗）。
- `test_data_schema` 的「怪的頭從畫面下緣露出」原本用 高度 ÷ tan(俯角)，40° 時會誤判失敗；改成實際幾何：每個允許的俯角、拉到最遠時，畫面下緣到生怪帶的距離 ≥ 高度 ÷ tan(俯角 + 半視角) + 半徑。
- 情境：`combat_basic`、`horde_200`、`stress_600`（兩處）、`chest_ui` 的生怪改用 `Arena.view_frame()`。`wave_surround`、`deeps_layout`、`chest_ui`、`horde_200` 的入鏡檢查是畫面用途，**仍用 `view_bounds()`**。`move_basic` 第 4 段改成：角落的焦點仍是玩家、4 個姿勢（yaw 0／45／90／225，俯角 40～70，最遠距離）玩家都在畫面中央、照到的地面都在延伸地面內、邏輯視野的 yaw 等於鏡頭的 yaw，各一張截圖。
- 已知：距離拉到上限時畫面上緣剛好貼著生怪帶內緣（0 餘裕；預設 55°、40 公尺時是 0.9 公尺）。生怪帶不含怪的半徑，所以剛生的怪身體最多露出一個半徑（0.5～0.98 公尺）、只在畫面上緣；照本規劃書不改邏輯視野，WP6E.4 的 `camera_orbit` 用中心＋半徑計數並列入試玩。
- 新按鍵的 keycode 在匯入後用 `InputMap.action_get_events` 印出確認過（右鍵、滾輪上下、中鍵、Home、Q、E）。

### WP6E.4 相對移動、小地圖、主城、設定

**改動**：

1. **WASD 相對鏡頭**【使用者】：`arena.gd:477`、`hub.gd:115` 改成 `Input.get_vector(...).rotated(-yaw)`。點地移動不變（射線本來就從鏡頭出發）。`RunBot` 用世界座標，不重映射。
2. **小地圖**【提案】：維持北朝上，畫出鏡頭地面範圍（旋轉後的梯形）與北方標記；`world_to_map` 不變（`test_hud_logic` 不受影響）。跟著鏡頭轉列 backlog。
3. **主城**：同一套鏡頭；`hub.json` 加鏡頭限制（主城範圍比畫面窄，外圍靠延伸地面撐）。
4. **設定**【使用者「可選配」】：
   - 滾輪縮放開關（預設開）、旋轉靈敏度、上下反轉。
   - 存在使用者設定檔（`user://settings.cfg`，沒有就新增最小版），不進角色或帳號存檔。
   - 設定畫面若還沒有，做最小版（暫停選單的一頁）。
   - 操作提示走翻譯表，跑 `tools/sync_strings.gd`。
5. `autotest/stress_600.gd` 加 `--yaw=`、`--pitch=`；新情境 `camera_orbit`：4 個 yaw × 俯角 40／55／70 × 最近／最遠距離，每隻怪在生成那一幀投影到畫面的計數必須是 0；WASD 方向和畫面一致；附截圖。入鏡計數要用「中心＋半徑」（菁英半徑到 0.98 公尺，大於 55°、40 公尺時前方的 0.9 公尺餘裕，見 WP6E.2 實作紀錄），不能只看中心點；超出的話列入試玩，不改邏輯視野。

**驗收**：
- `test_camera_input`：yaw 90° 時按「上」，玩家往 −X（畫面上方）走；yaw 0 與現在相同。
- `camera_orbit` 情境通過並看截圖。
- `stress_600` 預設、`--map=ashen`、`--yaw=45` 各 ×2，和 6E 之前的版本交錯跑，沒有退步。
- 參考項（不當門檻）：bot 用 yaw 90° 跑幾個種子，結果在雜訊內。

```powershell
.\tools\run_tests.ps1 -Select camera
.\tools\run_tests.ps1 -Select view_frame
.\tools\run_tests.ps1 -Select spawn
.\tools\run_scenario.ps1 camera_orbit
.\tools\run_scenario.ps1 stress_600 --yaw=45
```

**重凍**：不用（yaw 0 位元一致）。

**實作紀錄**（2026-12-02）：
- WASD 相對鏡頭：`CameraMath.relative_move(input, yaw)`（yaw 剛好 0.0 時原樣回傳）與 `FollowCamera.relative_move`。`Arena` 只轉鍵盤那一支（`autopilot` 本來就是世界座標，不轉）；`Hub` 同樣。用 `Input.action_press` 走路線的情境在 yaw 0 時不變；`stress_600 --yaw=45` 時正方形路線跟著鏡頭轉。
- 小地圖：維持北朝上，`world_to_map` 不變。`MinimapHud.set_camera`（`BattleHud.bind_camera` 時設定）之後，每次收集標記時把鏡頭的 `ground_corners()` 依左上、右上、右下、左下存成 `view_points`（`ground_corners` 的順序是左上、右上、左下、右下，直接畫會交叉），畫成白色外框；上緣中央畫小三角與「北」（`UI_MINIMAP_NORTH`）。沒有鏡頭時（無頭、`test_hud_logic`）不畫。礦坑的亮底上白框的對比較低（試玩）。
- 主城：同一套 `FollowCamera`，沒有視窗時 `controls_enabled`。**`hub.json` 沒有加新的鏡頭限制**：依俯角的距離上限已經讓照到的地面落在焦點的邏輯視野外推邊距之內，主城的延伸地面有 40 公尺；`hub_walk` 在主城四角 × 4 個姿勢（yaw 0／90／180／270、俯角 40 或 70、拉到最遠）量到離延伸地面邊緣最近 16.2 公尺。`hub.json` 原有的 `distance` 34 照舊。主城建築 6 公尺高，低俯角、鏡頭轉到北側時可能擋住玩家（試玩）。
- 設定：**和規劃書不同，沒有另開 `user://settings.cfg`**。設定選單（SX-13）早就有了，音量與視窗設定存在帳號檔的 `settings`（預設值是 `system.json` 的 `save.default_settings`，讀檔時 `SaveSchema._conform` 補上缺的鍵，不用遷移、不改既有欄位）；鏡頭的三項放在同一處，免得一個設定選單寫兩個檔。新鍵：`camera_wheel_zoom`（預設開）、`camera_sensitivity`（倍率，預設 1.0；滑桿範圍 `settings.camera_sensitivity_min`～`max` 為 0.5～2.0、間距 0.1）、`camera_invert_pitch`（預設關）。`FollowCamera.apply_settings` 在進場時、暫停選單與主城選項的設定選單關閉時套用。拖曳靈敏度 = `camera.json` 的 `orbit_sensitivity` × 倍率；滾輪縮放關掉時不吃掉滾輪事件。設定頁多一節「鏡頭」，按鍵說明加上鏡頭操作；1600×900（`canvas_items`）放得下（欄距 14 → 10、邊距 36 → 28，`create_character --scale=canvas_items` 截圖）。
- `stress_600` 的 `--yaw=`、`--pitch=`：載入後 `set_pose`（距離維持預設），`perf.json` 記下 yaw、俯角與實際距離。
- 情境 `camera_orbit`（`--map=deeps` 改用礦坑）：`spawn_batch` 在正式地圖要靠生成導演給的種類權重，導演關掉時一隻都生不出來，所以改成每種一般怪與菁英各用 `pick_position` 生 10 隻（同一個環帶、同一個邏輯視野）。計數有兩種：中心點；身體 = 腳下與頭頂各一圈 16 點（半徑、身高取自 `battle.roster`）。結果：24 個姿勢的中心點入鏡都是 0；最近距離（24 公尺）連身體也都是 0；最遠距離時每個姿勢 160 隻裡身體入鏡 0～10 隻（灰燼原野共 33 隻、礦坑 30 隻），最多露出 19.2 像素（畫面高 1080），只出現在 40° 與 55° 拉到上限時（畫面邊緣貼著生怪帶內緣）；70° 時 45 公尺還沒到上限，0。照本規劃書不改邏輯視野，列入試玩。結果寫 `orbit.json`。
- 效能（`stress_600`，和 6E 之前的 `efd0ade` 交錯各跑兩次；平均 FPS／最低 FPS）：預設地圖 6E 前 141.2／55.1、141.4／62.0，現在 139.5／50.7、142.1／59.5；`--map=ashen` 6E 前 114.6／51.1、119.1／35.3，現在 112.5／41.7、119.2／45.4（兩邊都有一次最低 FPS 低於 45 的門檻，是已知的雜訊）；`--yaw=45`（預設地圖）135.4／52.5、137.4／50.6。戰鬥邏輯各段耗時（`battle_avg_ms`）前後相同，沒有退步。
- 參考項「bot 用 yaw 90° 跑幾個種子」**未驗證**：無頭的 `BotRun` 視野固定 yaw 0，要另外接 yaw 參數；不是門檻。

### WP6E.5 衝刺／瞬移的核心

**規則**【使用者】加衝刺、不無敵；魔法師是瞬移。數值【提案】：

| | 劍士：衝刺 | 魔法師：瞬移 |
| --- | --- | --- |
| 位移 | 0.15 秒內移動 4 公尺 | 瞬間移動 4 公尺 |
| 障礙物 | 照 `resolve_circle` 貼邊滑 | 【待決定】預設**不能越過**：路徑被擋就停在擋住之前 |
| 冷卻 | 4 秒，不吃急速 | 4 秒，不吃急速 |
| 無敵 | 沒有（接觸傷害、預警照常命中） | 沒有 |

1. 職業資料（`data/classes/swordsman.json`、`mage.json`）加 `dodge`：`{kind: "dash" | "blink", distance, duration, cooldown}`（先補 schema）。
2. **按鍵**：新動作 `dodge`，遠征中是空白鍵，左 Shift 也可以（`interact` 只有主城在用）。
3. **方向**：照移動輸入（已相對鏡頭）；沒有輸入時照面向；點地移動中照目前的移動方向。
4. **限制**：定身中不能用；不打斷詠唱（和移動相同，`skill_caster.gd`）；冷卻中按了沒反應（HUD 閃一下）。
5. **瞬移落點**：必須在地圖內、不在障礙物裡；【待決定】的另兩案是「可越過障礙物但不能越過懸崖」「兩者都能越過」。6I 加地形後，落點還要是玩家可到達、不在懸崖帶。
6. 邏輯放在 `game/player/player_motor.gd`（衝刺狀態、剩餘時間、冷卻），純計算的部分放 `core/`（落點搜尋），可無頭測試。
7. `03-formulas.md` 新一節（衝刺距離、時間、冷卻、落點規則）。

**驗收**：
- `test_player_dodge`：距離、時間、冷卻；碰障礙物貼邊滑；瞬移被擋停在擋住之前；定身不能用；不影響詠唱。
- 在選卡、寶箱、暫停等介面按空白鍵，只觸發介面確認（Godot 預設 `ui_accept`），**不會同時衝刺**。

**實作紀錄**（2026-12-03）：
- 數值照【提案】、瞬移照預設**不能越過**障礙物（【待決定】沒有回覆）。職業檔原本沒有 schema，新增 `classes.schema.json` 記載職業檔的全部欄位（`player.json` 形狀不同，不歸它）；schema 驗證器不支援 `exclusiveMinimum`，「> 0」與「衝刺時間 > 0、瞬移時間 = 0」放在 `data_rules.gd` 的 `dodge_problems`。
- `PlayerMotor`：`configure_dodge`、`try_dodge`（回傳 `DodgeResult`）、`is_dashing`、`dodge_cooldown_left`、`dodge_count`。衝刺每一步用掉 min(delta, 剩下的時間)，所以任何幀率都剛好 4 公尺；每一小段不超過玩家半徑（一步 0.9 公尺時 `resolve_circle` 會穿過薄牆，測試有反向檢查）。距離不乘移速與緩速。冷卻在 `step` 開頭倒數，選卡、暫停不動。
- 瞬移落點 `DodgeRules.blink_landing`：線段越短越不會碰到東西，所以沿路徑二分搜尋 `segment_clear` 到 1 公分；地圖邊界也一樣擋。落點離原地不到 1 公分（臉貼著牆）時**不發動、不進冷卻**（規劃書沒寫，【提案】）。
- 規劃書沒寫的兩點（【提案】）：衝刺途中被定身就中止；點地移動中閃避，結束後重新規劃到原本的目的地（不走回越過的轉折點），用方向鍵閃避則取消點地移動（同方向鍵移動）。
- 閃避併進 `Battle.move_player(input, delta, dodge)`（在移動之前發動；另開公開函式會超過 gdlint 的 20 個上限，而且擋的條件和移動相同），回傳 `DodgeResult`。結束、選卡中、職業沒有 `dodge`（凍結快照的職業檔沒有，所以 bot 與快照上的測試完全不變）→ `UNAVAILABLE`；定身 → `ROOTED`（`PlayerStatuses.is_rooted`）。冷卻中、定身、被擋時 `dodge_denials` 加一；**HUD 的「閃一下」沒有做**：冷卻格在 WP6E.6 才有，到時讀這個計數。
- 按鍵：動作 `dodge` = 空白鍵 + 左 Shift（`location` 左；右 Shift 不觸發，情境實測）。`Arena._unhandled_input` 讀事件設旗標、同一幀的 `_process` 傳給 `move_player`，用完就清（暫停時丟掉，不會留到之後）。不用 `Input.is_action_just_pressed`：介面按鈕用空白鍵確認時事件被介面吃掉，`Input` 的狀態照樣會變。升級與寶箱的卡片按鈕本來就沒有焦點（`FOCUS_NONE`，用 1～3 選），所以空白鍵在那裡什麼都不做；暫停選單的「繼續」有焦點，空白鍵按下它、不衝刺。主城沒有接 `dodge`，空白鍵仍是 `interact`。
- 情境 `dodge_input`（41 項，5 張截圖）：送的按鍵事件 keycode 與 physical_keycode 都有值（只有 physical 的話對不到 `ui_accept` 的空白鍵，測不到衝突）。按住 Shift 時 W 的事件帶 `shift_pressed`，仍對得到 `move_up`。

### WP6E.6 衝刺的介面與 bot

1. HUD：技能列旁一格衝刺冷卻（圖示佔位照 `05-art-direction.md` 的灰盒規則）。
2. 灰盒特效：劍士殘影；魔法師兩端閃光。音效佔位。
3. 字串走翻譯表（技能名、說明、設定頁的按鍵提示）。
4. `game/bot/run_bot.gd` 的使用規則【提案】：
   - 預警：會蓋到自己、而且以步行逃不出（剩餘時間不夠）時，朝最近的安全方向衝刺。
   - 被包圍：半徑 3 公尺內敵人數超過門檻、而且有一個方向的探測是空的時，朝那邊衝刺。
   - 門檻放 `tools/balance_profiles.json` 或 bot 設定，不寫死在程式。
5. 情境 `dodge_basic`：兩個職業各衝刺／瞬移一次（含撞牆、被擋），截圖。

**驗收**：情境截圖；`test_bot_run` 會因為 bot 會衝刺而改變（期望值在 6E.7 更新）。

**實作紀錄**（2026-12-03）：
- HUD：`DodgeSlotHud`（`ui/hud/`）是**獨立的元件**，放在技能列右邊 30 像素（不塞進 `SkillBarHud`：升級畫面共用它，幾個情境照索引讀格子）。佔位圖加淡青色調、由下往上變暗 + 剩餘秒數，格子下面寫「衝刺／瞬移」與「空白鍵」；`Battle.dodge_denials` 變多時閃紅 0.25 秒（冷卻中、定身、瞬移被擋）；滑鼠停留的說明（時間、距離、冷卻取自職業資料，按鍵）右緣對齊格子往左展開。職業沒有 `dodge` 時整格不顯示。
- 特效：`DodgeView`（`game/player/`），`Arena` 在 `motor.dodge_count` 變多的那一幀呼叫 `trigger`（起點是新的 `PlayerMotor.dodge_origin`）。衝刺：起點一個、衝刺中每 0.03 秒一個身體形狀的半透明殘影（池 12 個），各自 0.4 秒淡出；瞬移：起點與落點各一道光柱，0.4 秒放大淡出。都不投影。
- 音效佔位：整個遊戲還沒有音效，`AudioManager` 是空殼；加了 `cue(ID)`（只記次數，情境檢查呼叫點），衝刺 `dodge_dash`、瞬移 `dodge_blink`。WP8.5 的音效清單加上這兩項。
- 字串：`UI_DODGE_*`（名稱、說明、按鍵）；設定頁的按鍵說明加一行「閃避：空白鍵／左 Shift（劍士衝刺、魔法師瞬移）」，1600×900（`create_character --scale=canvas_items`）與 1920×1080（`hud_full`）都放得下。
- bot：規則在 `BotDodge`（`game/bot/`），`RunBot.decide` 先照原本的走法算方向，閃避能用時才判斷，要閃避就設 `wants_dodge` 並回傳閃避方向（`KiteBot` 有這個欄位但不設）；`BotRun.advance` 與 `Arena`（`autopilot`）把它傳給 `move_player`。冷卻中、衝刺中、定身、職業沒有閃避時不按（不灌高拒絕數）。
  - 預警：身體在還沒結算的預警範圍或頭目貼身範圍裡，照這一幀要走的方向每 0.5 公尺往前看，走完剩下的時間 + `hazard_slack` 秒之前先被擋住或還在範圍裡 → 朝最接近「離開方向」的安全方向閃避。
  - 被包圍：3 公尺內（量到身體）超過 5 隻，而且有方向的落點與路徑中點 1.5 公尺內沒有怪 → 朝最接近原本要走的方向的那個閃避。
  - 安全的方向：16 個方向，落點照瞬移規則找（衝刺也用它判斷），至少 0.75 × 閃避距離，落點不在預警範圍、貼身範圍、礦車光帶裡。
  - 門檻在 `tools/balance_profiles.json` 的 `bot_dodge`（`balance_profile.create_run`、`balance_report_run`、`bot_sweep`（`--dodge=0` 關掉）、`bot_run` 情境都會設；沒設就不閃避，程式裡沒有預設值）。摘要多了 `dodges`、`dodges_hazard`、`dodges_crowd`。
- **`test_bot_run` 這個工作包完全沒變**（規劃書寫「會改變」不成立）：它在凍結快照上跑，快照的職業沒有 `dodge`、快照的 `balance_profiles.json` 也沒有 `bot_dodge`。用 HEAD 的 worktree 對照跑，兩局輸出除了新的三個鍵逐字相同。會改變是 WP6E.7 重凍之後。
- 參考（不是門檻，未練角色、現行資料、灰燼原野、種子 1～6，`bot_sweep`）：閃避／不閃避的平均存活，劍士 280／299 秒（每局 11～36 次，幾乎都是被包圍）、魔法師 272／200 秒（12～18 次）；預警閃避只有 0～1 次（未練角色多半活不到第二隻頭目）。劍士沒有變好，正式的比較是 WP6E.7 的矩陣。
- 驗證：`test_bot_dodge` 7 項（走不出去就閃、走得出去用走的、落點都不安全不閃、被包圍朝出口、整圈包圍或 5 隻不閃、冷卻與定身不按、沒有閃避或沒有設定時方向與原本相同）；情境 `dodge_basic` 33 項、6 張截圖（空地衝刺 4 公尺與殘影、斜衝撞牆貼邊滑、冷卻中按下閃紅、說明框、瞬移兩道光柱、臉貼牆瞬移不發動不進冷卻且閃紅）；`dodge_input`、`hud_full`、`create_character --scale=canvas_items` 重跑通過；`bot_run` 情境（練過的劍士、現行資料、視窗 3 倍速）通關，閃避 59 次（預警 2、被包圍 57），最低 HP 67%。

### WP6E.7 回歸

1. 衝刺改變 bot 行為 → 重凍快照與更新期望值（照 WP6B.11 的作法：先凍、確認只有預期的差異、再更新 `test_bot_run`）。
2. 平衡矩陣 108 局、`balance_report`。
3. 全部用到鏡頭的情境（6 個改過的＋`move_basic`、`hub_walk`、`hud_full`）。
4. `stress_600` 預設與兩張地圖各 ×2。
5. 報告 `docs/reports/phase-06e-balance.md`：通關率與最低 HP 的變化（衝刺讓存活變高多少）、bot 衝刺次數。

**實作紀錄**（2026-12-03）：
- 重凍 7 個檔（職業的 `dodge`、`bot_dodge`、鏡頭與設定，以及 WP6D.3 當時沒進快照的掉落與寵物蛋機率）。重凍前後都是 1177 項全過，只有 `test_bot_run` 的輸出變了；斷言是範圍，兩職業都還在範圍內，**期望值不用改**（前後數字在報告）。兩個測試裡「快照的職業沒有 dodge」的說法改掉。
- `tools/balance_matrix_run.gd` 的紀錄多了 `dodges`、`dodges_hazard`、`dodges_crowd`，預設難度的表多一欄。為了量閃避的效果，另用 `--config=` 指向拿掉 `bot_dodge` 的設定檔跑一份不閃避的矩陣：和 6D 的矩陣逐字相同（6E 的鏡頭與生怪在 bot 的局裡沒有影響），閃避的矩陣跑兩次也逐字相同。
- 結果：通關 55 → 57 局，魔法師 24 → 30、劍士 31 → 27（幾乎都是被包圍閃避）；預設難度 36 → 35（礦坑狂怒種子 3）。未練角色的 `balance_report` 同方向（劍士 10:48 → 7:19、魔法師 5:59 → 至少 8:57）。沒有調 bot 或數值；「近戰 bot 少閃避」記在 backlog。
- 情境 13 次都通過（規劃書的 9 個 + `camera_orbit` 兩張地圖、`dodge_input`、`dodge_basic`、`bot_run --class=mage`）。
- `stress_600` 三輪 × 三張地圖 × 現在與 6E 前（18 次）：怪物邏輯與 GPU 相同；HUD 與玩家每幀多約 0.04 ms（閃避格與小地圖梯形）。第二輪兩邊都受機器負載干擾、有 3 次低於最低 FPS 門檻（6E 前 1、現在 2），第三輪六次都過。

### WP6E.8 閃避的無敵時間與貼牆瞬移

**規則**【使用者，2026-12-03】：

1. **衝刺與瞬移都有無敵時間**。無敵只擋傷害：接觸、敵方投射物、預警與頭目招式、地圖危險（礦車、落石）、持續傷害，都不扣 HP、不算「被打中」（不觸發受擊回饋與神祇的受傷效果）。**定身、緩速等控制照樣生效**（「當然還是會被定住」）：定身中仍不能閃避，衝刺途中被定身仍中止（WP6E.5 的規則不變）；無敵時間不因定身縮短。
2. **瞬移貼牆會發動**：落點離原地不到 1 公分時，留在原地、照樣進冷卻、照樣有無敵時間、照樣播特效與音效；不算拒絕（`dodge_denials` 不加、HUD 不閃紅）。

**數值**（放職業檔 `dodge`，先補 schema 與 `DataRules.dodge_problems`）：新欄位 `invulnerable`（秒）。預設兩個職業都是 **0.25 秒**，從按下的那一刻起算（衝刺本身 0.15 秒，多 0.1 秒餘裕；瞬移瞬間到位後 0.25 秒）。這是我補的預設，試玩後直接改資料檔。

**改動**：

1. `PlayerMotor`：`invulnerable_left`（在 `step` 開頭倒數，同冷卻）、`is_invulnerable()`；`blink_landing` 落點太近時改為發動（原地）。
2. 承傷的入口（`Battle` 的接觸、投射物、預警、地圖危險、持續傷害；和 `test_invincible` 擋在同一層，但**不顯示傷害數字、不記受傷統計**）。先 grep 所有扣 HP 的路徑，逐一接上，測試逐一驗。海姆達爾挑釁的反傷照 `03-formulas.md`「含玩家無敵時」照常觸發。
3. HUD：無敵中的身體提示（灰盒：半透明或外框閃一下）；瞬移貼牆時在原地播一道光柱。
4. bot（`BotDodge`）規則不改（落點仍要至少 0.75 × 距離）；預警閃避的判斷要不要把無敵算進去，留到 6H 的對戰 bot。
5. 文件：`01-spec.md` 的 D-22、SX-37；`03-formulas.md` 第 25 節（無敵、貼牆、測試向量）；6H 的公平性閘門已註明（見 `phase-06h-boss-challenge.md`）。

**驗收**：
- `test_player_dodge`：無敵 0.25 秒（三種幀率；0.249 秒仍無敵、0.25 秒後不是）；貼牆瞬移原地發動、進冷卻、不算拒絕；定身中仍不能用、衝刺途中定身仍中止、無敵照算完。
- 承傷：每一種傷害來源在無敵中不扣 HP（各一個測試）；定身、緩速在無敵中照樣上身。
- 情境 `dodge_basic` 改「臉貼牆瞬移」那一步（原地光柱、進冷卻、不閃紅）並截圖；`dodge_input` 重跑。
- 重凍快照（職業檔多一個欄位）、`test_bot_run`、平衡矩陣（只跑閃避的那份，和 WP6E.7 比）、`stress_600` 預設 ×2；結果寫進 `phase-06e-balance.md` 新一節。

**實作紀錄**（2026-12-03）：
- 資料：兩個職業的 `dodge.invulnerable` = 0.25（schema 必填、≥ 0）；`DataRules.dodge_problems` 多一條「無敵要比冷卻短」（否則一直按就一直無敵）。
- `PlayerMotor`：`dodge_invulnerable`、`invulnerable_left`（`step` 開頭倒數，剩不到 1e-6 秒算結束）、`is_invulnerable()`；獨立倒數，定身中止衝刺不縮短。貼牆瞬移照樣設冷卻、無敵、面向、`dodge_count`、`dodge_origin`，位置不動（不留下浮點的微小位移）；`DodgeResult.BLOCKED` 刪除（再也不會回傳）。
- 承傷（`Battle._take_hits`）：**迴避照擲**（不然無敵中定身、緩速上身的機率反而比平常高），沒被迴避的那一下在無敵中不扣護盾與 HP、不記、不顯示、不算被打中（受擊閃紅、馬格尼都不觸發），投射物照樣用掉；元素狀態只給定身與緩速。持續傷害**不上身**【提案】：規則是「總量 = 那一下實際受到的傷害 × ratio」，無敵時是 0。`_take_status_ticks` 照樣倒數、無敵中那幾下作廢。`MapHazards.apply_player_hits` 無敵中整段跳過（`total_player_hits` 照記）。閃避的無敵優先於試煉場的測試無敵。海姆達爾的反傷在承傷之前，不受影響。全部扣 HP 的路徑只有這三處（`take_hit` 的呼叫點）；餘燼、頭目招式、災主都經過 `hazards`／`hostile`。
- 介面：無敵中身體泛淡藍光（`Arena.INVULNERABLE_COLOR`，受擊閃紅優先；用發光而不是半透明，不切換材質的透明模式）；貼牆瞬移只有原地一道光柱。冷卻格的說明改成寫出無敵秒數與貼牆的行為。
- bot 不改（`BotDodge` 的落點仍要至少 0.75 × 距離）。
- 驗證：`test_player_dodge` 20 項（新增：貼牆原地發動、Battle 不算拒絕、三種幀率 × 兩種閃避的 0.249／0.25 秒、暫停不倒數、無敵 0 = 沒有無敵、定身中止衝刺後無敵照算）；新檔 `test_dodge_invulnerable` 10 項（接觸、投射物 + 緩速、預警 + 定身 + 定身中不能閃避、那一下不給持續傷害、持續傷害、礦車、落石、護盾與試煉場、馬格尼、海姆達爾，每一種都有不無敵的對照組）；反向檢查：把三處的 `is_invulnerable()` 換成 false，10 項全部失敗。閘門自我檢查多兩個樣本。情境 `dodge_basic` 42 項、6 張截圖（衝刺時身體泛光、0.4 秒後不再發光、臉貼牆瞬移原地一道光柱、進冷卻、不閃紅、不算拒絕）；`dodge_input` 41 項重跑通過；`dodge_basic --scale=canvas_items`（1600×900）也通過，多一行的說明框放得下。改了翻譯表要先 `--import`（第一次跑情境用到舊字串，格式化錯誤）。
- 回歸（`phase-06e-balance.md` 的 WP6E.8 一節）：重凍只差兩個職業檔，1191 項全過，`test_bot_run` 在範圍內（期望值不改）。平衡矩陣（閃避的那份）通關 57 → 59：劍士 27 → 34、魔法師 30 → 25，預設難度 35 → 35；沒有調 bot 或數值。`stress_600` 預設 ×3：平均 127.7／118.7／123.3 FPS，怪物邏輯 2.49～2.65 ms（在 WP6E.7 的範圍內）；第 1 次最低 FPS 44.0（單一幀 22.7 ms，機器上另有 Blender 在跑），第 2、3 次通過。
- `check.ps1`：除了 gdformat 以外全綠；gdformat 唯一的問題在 `.claude/worktrees/phase07-pilot/game/player/pilot_avatar.gd`（另一個工作區正在改的試作檔，不是 main 的檔案，沒有動）。main 的 406 個檔都通過。

## 4. 規格修訂

- **D-01**（固定斜俯視）→ 自由環繞鏡頭；新決策 **D-20**、**D-22**（`01-spec.md` 決策表，建立本規劃的 commit 已寫）。
- 新規格（實作時寫入 `01-spec.md`）：**SX-34** 自由環繞鏡頭（操作、俯角、縮放、設定）；**SX-37** 衝刺／瞬移。
- S1.4-01（點地）：yaw 任意時仍準確。
- **S1.4-10**（小地圖）：視角梯形與北方標記。
- **D-22 修訂**（2026-12-03，使用者）：衝刺與瞬移都有無敵時間（只擋傷害，定身照樣生效）；瞬移貼牆原地發動並進冷卻。WP6E.8 實作時改 SX-37。

## 5. 本階段的新閘門

| 閘門 | 工作包 |
| --- | --- |
| `camera.json` schema（含俯角 40～70、距離 24～45） | 6E.1 |
| 鏡頭在所有允許姿勢下，地面範圍 ⊆ 邏輯視野 + 邊距（`test_camera_math` 的逐格檢查） | 6E.3 |
| 邏輯視野的值只有一個來源（測試檔不得再寫死 `Vector2(24, 14)`） | 6E.1 |
| 職業的 `dodge` schema（kind 合法、距離與冷卻 > 0） | 6E.5 |

## 6. 階段驗收清單

- [x] 邏輯視野與鏡頭脫鉤；yaw 0 位元一致（WP6E.1、6E.2）
- [x] 右鍵旋轉、俯角 40°～70°、滾輪縮放與上限、重設（WP6E.3）
- [x] WASD 相對鏡頭、小地圖、主城、設定（WP6E.4）
- [x] `camera_orbit`：生成那一幀入鏡計數 0（WP6E.4；中心點 0，最遠距離時身體露出最多 19 像素列入試玩）
- [x] 衝刺與瞬移；空白鍵不和介面確認衝突（WP6E.5）
- [x] HUD、特效、bot 會用衝刺（WP6E.6）
- [x] 重凍、矩陣、報告、`stress_600` 不退步；追溯表、`check.ps1` 全綠（WP6E.7；`phase-06e-balance.md`）
- [x] 閃避的無敵時間、瞬移貼牆原地發動（WP6E.8）

## 7. 使用者試玩清單

1. 右鍵旋轉與俯角的手感、靈敏度；滾輪縮放的範圍夠不夠。
2. 壓到 40° 時看得清不清楚、會不會覺得怪物「突然出現」。
3. 衝刺 4 公尺、冷卻 4 秒、無敵 0.25 秒的手感；魔法師瞬移被障礙物擋住的感覺（使用者 2026-12-03 同意不能越過）。
4. 正常遊玩解析度（1600×900、`canvas_items` 縮放）下的設定畫面。

## 8. 收尾

每個工作包：驗證 → 更新追溯表與 STATUS → commit → 提醒 `/clear`。WP6E.8 做完，STATUS 的下一個工作包改成 WP6F.1。
