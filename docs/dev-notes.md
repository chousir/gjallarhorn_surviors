# 開發筆記

> 從程式碼看不出來、踩過才知道的事。2026-11-25 從 STATUS 的「實測筆記」整理而來。
> 只在需要時查，不必每次讀。新的坑加在對應的節；過時的直接刪。

## 1. 工具與環境

- **改檔**：含中文、引號或反斜線的批次改檔，把 Python 腳本用 Write 寫到 `$CLAUDE_JOB_DIR/tmp` 再執行，不要用 Bash heredoc（中文加引號會解析失敗，`"\n"` 會被吃掉）。替換前先確認原文恰好出現一次；中途失敗時前面的替換已寫入。Python 加 `-X utf8`（`-I` 會忽略 `PYTHONIOENCODING`）。
- **暫存目錄**會留著以前對話的檔案：log 檔名帶上工作包名稱。寫在那裡的 `.ps1` 沒有 BOM，內容只能用 ASCII。
- **等背景批次結束**：用自己寫進 log 的獨特字樣判斷（例如 `^FINISHED`），不要用 `DONE`（Godot 匯入會印 `[ DONE ]`）。
- **`tools/*.ps1`**：輸出走 Write-Host，要過濾用 `*>&1 | Select-String`；從 Bash 以 `powershell -File` 執行會被執行原則擋下，用 PowerShell 工具。
- **PowerShell 5.1 的 `Get-Content`** 讀 UTF-8 會把中文變亂碼：彙整 `perf.json` 直接讀原檔或只取數字欄位。
- **新增 `class_name`** 之後要先跑一次匯入（`check.ps1` 或 `--import`），否則其他腳本找不到該類別、`run_tests.ps1` 全部編譯失敗。
- **`--script` 腳本寫錯**時 Godot 不會結束，而是每幀印錯誤、log 暴增。先 `--check-only --script res://...` 編譯過（它不載入 autoload，`GameData` 的「Identifier not found」可以忽略）。放在專案外的 `--script` 找不到 autoload。`--script` 工具本身也是在 autoload 註冊前編譯的：它 preload 的腳本若引用 `GameData`（或用到引用它的類別）會編譯失敗，改成執行時 `load()`，`GameData` 用 `root.get_node("GameData")` 傳進去（見 `tools/sync_strings.gd`）。
- **查 Godot API**：`Godot --headless --doctool <暫存目錄>` 輸出所有類別的 XML（只有簽名）。
- **原始檔目錄**：`EG_ART_SOURCE` 是使用者層級的環境變數；設定之前就開著的終端機與程式讀不到，先 `$env:EG_ART_SOURCE='D:\game_assets'`，或重開視窗。
- **Blender 背景批次**：`--background --factory-startup --python <檔案> -- <參數>`，腳本以 `sys.argv[sys.argv.index('--')+1:]` 取參數。
- **Claude 不能改 `.claude/settings.json`**（auto mode 擋下）：把內容寫到暫存目錄，請使用者自己複製。允許清單要重新啟動 Claude Code 才生效。
- **新增非翻譯用的 `.csv`**：Godot 會把任何 `.csv` 當翻譯表匯入，要附 `[remap]` + `importer="keep"` 的 `.import` 檔（照抄 `assets/LICENSES.csv.import`）。
- **gdformat** 會把「呼叫參數裡的單行 lambda」改成多行，Godot 4.7.2 解析不了：按鈕回呼一律寫具名方法。gdformat 在 Windows 寫成 CRLF，git 提交時轉回 LF。
- **gdlint 上限**：一個檔最多 20 個公開方法（測試檔的 `test_` 也算）、一個函式最多 6 個 `return`。`Battle`、`CharacterStats` 已滿：新功能另開類別（靜態函式、參數傳 `Battle`），不要讓別的物件持有 `Battle`（循環參照會 leak）。新的加成數值加在 `StatIds`，用 `CharacterStats.bonus(stat_id)` 讀。
- **禁用名稱閘門也掃 `.js`、`.html`**（調參工作台）：比對是整字、不分大小寫，連 JS 的變數名都算（`drops` 被擋過；`potion_drops` 這種含底線的不算）。命名前先查 `tools/gates/forbidden_names.txt`。
- **看工作台的畫面**：Edge headless 截圖（`"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --headless=new --disable-gpu --user-data-dir=<暫存目錄> --window-size=1400,1300 --virtual-time-budget=3000 --screenshot=<png> "file:///…/tools/balance_workbench.html#curves/def"`）。`--force-prefers-color-scheme` 之類的旗標沒有效果，明暗用網址的 `&theme=light`；`&demo=1` 預先放幾個改動。頁面的 JS 錯誤會顯示在頁首（紅框），截圖看得到。

## 2. 測試

- **快照或現行資料**：用數值驗證機制、平衡的測試 `extends "res://tests/fixtures/baseline_test.gd"`，在凍結快照 `tests/fixtures/data_baseline/` 上跑（使用者改 `data/` 不會變紅）；同檔裡要檢查現行資料完整性的測試（每一筆有翻譯、引用存在……）開頭呼叫 `use_live_data()`。資料閘門（`test_data_schema*`、`test_talent_data`、`tests/gates`）讀現行資料，只檢查範圍與引用，不寫死現行數值。新測試寫了現行數值的期望值，就放快照（例外：`test_balance_anchors` 的現行資料那一半是 respones 的規格鎖，故意讀現行資料）。找出寫死數值的測試：一次改一批 `data/` 數值跑全部測試，看哪些變紅（跑完 `git checkout data/`）。
- **把 `Battle` 的私有函式搬到輔助類別時**，先 `grep` 測試有沒有直接呼叫（WP6B.8 搬 `_drop_loot` 時 `test_monster_growth` 直接呼叫它，只在完整測試時才炸）。變數名也會撞禁用名稱清單（例如英文的複數掉落），閘門會擋。
- **讀現行資料、又寫死數值的舊測試**（`extends GutTest`）：切換現行資料前先查這幾個——`test_draft_pool`（品質分布、數量上限）、`test_gear_drops`（發現率對品質）、`test_gear_bag.test_compare_rows`、`test_gear_item.test_modifiers_sum_base_and_affixes`（武器 ATK）。改法是期望值由模型或倍率算（`QualityModel.weights`、`GearItem.quality_power`），或改用明確參數，不要把新數值寫死進去。另外三個寫死規則的：`test_level_up_draft` 的 `BEHAVIOR_READS` 與 `_signature`（每個卡池詞條都要改變行為讀到的值：行為多讀一個新值就要加鍵，例如 `sure_pierces`）、`test_data_schema.test_quality_bonus_tables`（只檢查有寫的 `quality_damage`）、`test_draft_pool.test_sampling_respects_all_rules`（品質分布排除 `fixed_quality` 的詞條）。
- **改資料的鍵名**（格式變了）而不想重定基準時：快照裡同一個檔只手改那一個鍵（例如 WP6C.1 的 `reset_silver`），不要跑 `freeze_baseline.gd`——它會把 `data/` 其他還沒重定的變化一起帶進快照。程式不留舊鍵的相容讀法。
- **重新產生快照**（`tools/freeze_baseline.gd`）：只在改資料格式或刻意重定基準時。先產生、確認整合測試的數字不變，再做平衡改動。重定基準後會有一批測試變紅：測**規則本身**的（新舊行為都該對）改成在測試裡明確帶參數（複製 `GameData.balance` 改一個鍵，或直接改 `DraftContext.config`），不要依賴快照剛好是哪一版；測**數值**的改期望值並把前後數字記進報告（2026-11-29 重凍時的 30 項在 `phase-06b-balance.md`；2026-12-03 重凍只有 `test_bot_run` 的輸出改變，在 `phase-06e-balance.md`；2026-12-08 換血後重凍的期望值變動在 `phase-06j-roster.md` 收尾一節）。2026-12-09（WP6L.3）重凍時，除了刪長矛、符文書與天賦節點的那幾個檔，順帶帶進已經漂移的 `progression/achievements.json`、`world/hub.json`、兩張地圖（只改顯示名）；**`world/director.json` 刻意留舊版**：帶進號角與火盆（6J、6O）後，`test_bot_run` 的魔法師災主登場時 Lv.34 → 37，超出 26～36，這是事件資料的變化而不是武器清理，留給 6P 的新基準總回歸一起重定（要比對時把快照的 director 換成 `data/world/director.json` 再跑 `-Select bot_run`）。用 Python 的 `str.replace` 改測試檔時，先確認要換的片段不是空字串（空字串會插在每個字元之間，檔案暴增）。
- 測試檔也要全面靜態型別（`untyped_declaration` 是錯誤）。測試檔有語法錯誤時 GUT 只印警告並略過；`run_tests.ps1` 已把它判為失敗。
- `.gutconfig.json` 把 `push_error` 當失敗：預期的錯誤用 `assert_push_error("關鍵字")` 承接；讀 JSON 用 `JSON.new().parse()`（`JSON.parse_string` 失敗會印錯誤）。
- GUT 斷言訊息用了 `%` 格式化時，百分比寫成 `%%`。`assert_eq` 比字典時 1 和 1.0 不相等；`assert_almost_eq` 比 Vector2 時誤差也給 Vector2。
- 用 Python 以「到下一個 `func`」切函式時，前面的 `##` 註解會讓範圍跑到更後面的函式：改檔後確認測試數沒有減少。
- **headless 找怪**：`query_circle`／`query_segment` 之前要 `battle.enemies.grid.rebuild(positions, count)`（空間網格每步才重建）。
- **測試裡打死頭目**：經過 `BossController` 的頭目（`spawn_boss`、`ProvingGrounds.spawn`、`tests/fixtures/boss_test.gd`）有階段門檻（`EnemyManager.hp_floors`），一下 1e9 打不死、HP 停在門檻上；要每一步重擊到倒下、玩家設 `test_invincible`（`test_spawn_director._slay`）。直接 `enemies.spawn` 的頭目沒有門檻。直接寫 `hp[index]` 不經過門檻（情境換階段用這個）。重擊用 1e6 以下：`HitLog` 的陣列是 32 位元，1e9 的作廢量差幾十。
- **怪物索引**：死掉的怪下一次 `step` 才移除，移除後索引會變，不要跨幀保存索引；回收也會搬走怪。
- **驗證測試真的抓得到問題**：暫時在被測函式開頭加 `if OS.has_environment("XXX_PROBE_OFF"): return …`，設環境變數跑測試、確認新測試失敗，再移除探針。
- **參數掃描**：暫時新增 `tests/integration/test_zz_probe.gd`，固定種子跑、印指標，跑完刪掉。單一種子對參數很敏感，一律用多個種子比較。
- **平衡矩陣**（`tools/balance_matrix.gd`）：bot 的角色由 `tools/balance_profile.gd` 用正式的 API 建（`SaveSchema`、`AttributeAllocation`、`GearGenerator` + `GearLoadout.equip`、`TalentTree.raise`），再走 `Arena.apply_character`，所以天賦、裝備、存檔規則改了會直接反映；`--check=1` 與 `test_balance_profiles` 檢查角色建得出來（改天賦節點 ID 或武器限制後先跑這個）。`RunBot.preferred_skills` 空的時候選卡行為不變（整合測試與 `balance_report.gd` 的 bot 不設）。
- **改戰鬥數值尺度**：先讓同一場戰鬥數值完全不變（傷害與 HP 同比例），確認整合測試一模一樣，再一次加一種新行為。整合測試翻盤時先掃種子，分清是數值還是 bot 的問題。
- 技能資料的 `is_basic_skill` 每個檔都有：判斷普攻用 `bool(data.get("is_basic_skill", false))`，不要用 `has()`。

## 3. 情境（autotest）

- 繼承 `AutoTestScenario`、實作 `run()`，會等待的方法都要 `await`。座標用畫布座標（1920×1080）。情境參數放在 `--` 之後。中途腳本錯誤會讓 `run()` 結束並記為失敗。
- 本機螢幕 1600×900，autotest 用無邊框視窗 + `viewport` 縮放，截圖固定 1920×1080；正常遊玩是 `canvas_items` + 1600×900，所以「正常遊玩下的版面」都只能靠試玩驗證。
- 情境不是逐幀可重現的（每幀時間不同）；要完全可重現就寫 headless 測試（固定 delta）。截圖會造成一幀 100 ms 左右的長幀：與時間有關的檢查要在截圖後等幾幀；`Engine.time_scale` 調高時截圖前先恢復 1 倍。
- 模擬輸入會等一幀：量每幀時間的迴圈改用 `Input.action_press`／`action_release`；同時按多個方向鍵照 `move_basic._send_together` 在同一幀送出。
- **開關**（static，重新載入場景後仍保留）：`Arena.level_up_draft`、`run_loot`、`run_meat`、`default_start_skill`、`map_override`（情境基底設成測試地圖）。會打怪的情境要自己決定，否則升級停在選卡、寶箱暫停戰鬥。headless 測試對應的是 `battle.draft_enabled`（要給 `affix_table`）、`loot_enabled`、`meat_enabled`、`set_item_table(GameData.run_items)`、`god_table`（空 = 不出神祇；`GameData.gods` 含 6 位一般神祇，用 `RunBlessings.is_blessing` 過濾）。
- **存檔**：情境用存檔一律 `SaveStore.remove_tree` 後 `SaveManager.open("user://autotest_save/<情境名>")`，不碰正式的 `user://save`；有登入角色時遠征一結束就會寫存檔。`FrontEnd._ready` 會開存檔。
- **快速結束一局**：`battle.run.take_hit(hp + 1000)`、`battle.run.cleared = true`、`arena.abandon()`；先關 `director.spawning_enabled` 與 `level_up_draft`（見 `expedition_flow`）。
- **放東西**：裝備與卡片 `GearDrops.deposit(帳號檔, [...])`（見 `equip_compare._setup_save`、`card_socket._setup_save`）；地上 `battle.drop_field.drop(...)`；強制必掉照 `loot_drops._elite_kill`；寶箱 `chests.clear()` 再 `place()`；菁英 `battle.spawner.spawn_elite(...)`；烤肉 `battle.meat.pickups.drop(位置, 1.0)`；寵物掉蛋照 `pet_follow`；鐵匠固定成敗照 `smith_refine._seed_for`。
- 要測「空白鍵和介面確認（`ui_accept`）會不會衝突」時，按鍵事件的 `keycode` 與 `physical_keycode` 都要設（`tap_action` 複製的登記事件只有 physical，對不到 `ui_accept` 用 keycode 登記的空白鍵）；`Input.parse_input_event` 的事件下一幀開頭才送出，按下後至少等一幀再檢查（`dodge_input._key`）。
- **主城**：站到 NPC 前 `_hub.motor.position = _hub.layout.npc_front(索引, 1.4)` 再 `tap_action(&"interact")`。
- 暫停是 `Arena` 不推進戰鬥（不是 `get_tree().paused`），`wait_seconds` 照樣會等。時段與天氣每局隨機，要固定就 `arena.set_ambience("noon", "clear")`。
- **執行中切換材質的 `transparency`、`shading_mode` 會卡**：`StandardMaterial3D` 的某種 shader 沒有材質在用時會被釋放，下次切過去要當場重新編譯（25 ms 以上，每次都會，不只第一次）。改成備一份常駐的材質、換 `material_override`，並在載入時掛到一個藏起來的節點（`InteractableView._charge_material`）。`stress_600` 的 `worst_frames` 裡「幀長 30 ms、邏輯只有 6 ms」就是這種，不要當成雜訊。
- 全新的 checkout 或 worktree：第一次匯入會報 4 行 `zh_TW.zh_TW.translation` 的錯誤（這個檔匯入時才產生），再匯入一次就沒有。先跑一次 `--import` 再跑 `check.ps1`，不然匯入檢查會失敗。
- 效能比較：同一時段交替跑改動前後（另一個 worktree 或 `git stash`），不要只拿舊報告比；垂直同步要關；HUD 加每幀邏輯時用 `stress_600` 前後對照。
- 跑過 `tools/sync_strings.gd` 之後，情境要先 `--import`（或 `check.ps1`）才讀得到新的翻譯鍵；否則 `tr()` 回傳鍵本身。
- 要給測試怪加特性（`fog_veil` 這類在 `EnemyManager`、`EnemyView` 建立時讀的）：載入場景**之前**改 `GameData.monsters` 裡那一筆（見 `boss_mechanics._add_fog_veil`）；載入後才改 `battle.roster` 只換得到招式表。

## 4. Godot 的坑

- `set_anchors_preset` 要在進場景樹之前呼叫；進樹後用 `set_anchors_and_offsets_preset`。
- 頁面放在一般 `Control` 裡設全螢幕錨點時，內容高過容器不會撐大，下一列會疊上去並吃掉點擊。會換頁的區域用 `VBoxContainer`。
- 子節點順序就是繪製順序：要蓋在上面的 tooltip 最後加。
- `ProgressBar` 預設 `step` 0.01：精確比例要設 `step = 0`。
- 深色背景上預設主題的按鈕看不見：局外畫面掛 `FrontTheme.build()`。不是翻譯 ID 的文字設 `auto_translate_mode = DISABLED`。
- `Label3D` 開了 `no_depth_test`，蓋在上面的面板要不透明。
- 會換場景的輸入：先 `set_input_as_handled()` 再換；換完 `get_viewport()` 是空的。
- `Camera3D` 進樹前不能 `look_at`，改設 `transform`。`Environment` 是場景的子資源，改了會留到下次載入。
- Packed 陣列傳進函式會被複製：在輔助函式裡改元素不會改到成員。
- `const X: Array[PackedStringArray] = [["a", "b"], …]` 這種巢狀字面值常數，迴圈讀出來的內容不對而且沒有錯誤（`SkillLabels` 的標示整行變空）；改用 `Dictionary[String, String]` 就正常（原因沒查）。
- `Rect2.has_point` 不含右緣與下緣。MultiMesh 的 `buffer` 在 headless 下讀回來是空的。
- JSON 讀回的數字都是浮點數（存檔用 `SaveSchema` 的預設值型別與 `INT_MAP_FIELDS` 轉回）。
- 透視鏡頭照到的地面是梯形，鏡頭一轉就不是軸對齊的：焦點只夾在地圖範圍內（不依畫面範圍夾限），地圖外靠延伸地面（`Arena.GROUND_PADDING`）撐；`FollowCamera.view_bounds()` 是外接矩形，只給情境的入鏡檢查用。
- `warp_mouse` 在 `SubViewport` 裡會發出「not a child of a SubViewportContainer」警告（GUT 判失敗）：測拖曳放開的測試把鏡頭放在根視窗。
- 鏡頭與滑鼠的查證（2026-12-02，Godot 4.7.2、Windows 11；小探針不進版控）：
  - `Camera3D.keep_aspect` 預設 `KEEP_HEIGHT`：`fov` 是垂直視角，寬螢幕多看到的是左右。`test_camera_math.test_footprint_matches_camera3d` 用 1600×900 的 `SubViewport` 逐角比對 `CameraMath.footprint`，誤差 < 0.05 公尺。
  - `InputEventMouseMotion.screen_relative` 存在。`canvas_items` 縮放下（視窗 1604×881、內容 1920×1080）注入 (100, 40) 的移動，`_input` 收到的 `relative` 是 (122.6, 49.0)（乘上縮放）、`screen_relative` 維持 (100, 40)：旋轉靈敏度用 `screen_relative`，才不會隨視窗大小變。
  - `Input.mouse_mode = MOUSE_MODE_CAPTURED` 後模式立刻生效、游標移到視窗中央；改回 `VISIBLE` 再 `Window.warp_mouse(原位置)`，讀回的位置差 1.2 像素以內（內容座標，縮放的取整）。只用程式注入驗證，**實際用滑鼠右鍵拖曳的手感未驗證**（WP6E.3 的試玩項）。
  - `--script` 啟動時 `_initialize` 裡 `root.get_window()` 是 null，直接用 `root`（它就是 `Window`）；要求 1600×900 的視窗，系統給的是 1604×881。
- `ArenaMap.segment_clear(a, b, 0)` 不能當視線用（偵測不到方塊）：視線一律 `ArenaMap.line_of_sight`，索敵一律走 `Targeting`。
- `Expression`（資料檔的算式，`FormulaSet`）：輸入名不能和全域函式同名（`str`、`int` 解析失敗）；`a if c else b` 能解析但算錯（回傳 a）；未知的名稱要到 `execute` 才失敗；兩個整數相除是整數除法（輸入一律轉成浮點數）；`sqrt(-1)`、`1 / 0` 不報錯而是 nan、inf；`execute` 要傳 `show_error = false`，否則引擎錯誤會讓 GUT 判失敗。數字的解析和 GDScript 常數一致（改寫前後 1044 個數值逐位元相同）。
- gdlint 的 `max-public-methods` 是 20：`Battle` 已經 20 個，要加功能用欄位、參數或另開類別（例如 `ProvingGrounds` 的靜態函式；閃避是 `move_player` 的 `dodge` 參數）。
- 會和介面共用的按鍵（空白鍵）要在 `_unhandled_input` 讀事件，不要在 `_process` 查 `Input.is_action_just_pressed`：有焦點的按鈕吃掉事件後，`Input` 的按下狀態照樣會變。動作事件的 `location`（左／右 Shift）在比對時有效；按住 Shift 時其他鍵的事件帶 `shift_pressed`，仍對得到沒設修飾鍵的動作（情境 `dodge_input` 實測）。
- Windows PowerShell 5.1 的 `Get-Content -Raw`／`Set-Content` 用 ANSI 讀寫，會把 UTF-8 的中文原始碼弄壞（改出 parse error）：改檔用 Edit 或 Python，不要用 PowerShell 字串取代。
- 改了翻譯表（含 `sync_strings` 新增的鍵）要再跑一次 `--import`，否則遊戲裡顯示原始鍵。
- 有 class_name 的新腳本要先跑一次 `--import` 才會註冊；沒註冊時 `run_tests.ps1 -Select` 只會看到「找不到型別」。
- 自動換行（`autowrap_mode`）的 `Label` 放在 `PanelContainer` 裡、沒有最小寬度時，會一個字一行、面板被撐成細長條（文字看不到）：給 `Label` 設 `custom_minimum_size.x`（`DodgeSlotHud` 的說明框）。

## 5. 子系統的接點

- **存檔**：新欄位加在 `SaveSchema.ACCOUNT_FIELDS`／`CHARACTER_FIELDS`（只新增不必升版）；改意義或結構要升版並在 `SaveMigrator.for_kind` 加步驟。給玩家的提示走 `SaveRepository.notices`。現在帳號 v8（`phase-06l` 第 6 節）、角色 v2；改了哪個職業的天賦節點就把 `talents/rules.json` 的 `layouts` 加 1，讀檔不符就清空天賦並通知。
- **戰鬥數值的三條路**都要穿裝備：角色面板 `CharacterSheet.stats_of(...)`；有角色的遠征 `Arena.apply_character(battle, 角色, 帳號檔)`（素質、裝備、天賦、補滿 HP）；沒有角色時 `Battle._init` 穿 `data/classes/` 的 `starter_gear`。測試用自訂職業資料時寫 `"test_weapon"` 並呼叫 `GearFixture.equip(stats, 職業資料)`，否則攻擊力是 0。改了 `stats.block` 要呼叫 `refresh_stats`。
- **裝備**：`GearCatalog.from_game_data()` → `GearGenerator`；生成器不發 uid，存進倉庫要用 `next_gear_uid`（`GearDrops.deposit` 會做）。穿戴 `GearLoadout`、背包 `GearBag`；「穿著中」要看所有角色（`Session.worn_by_others()`）。精煉的「+n」不在 `GearItem.display_name` 裡，各介面自己加。
- **卡片**：`account.cards` = 沒鑲的張數，鑲著的用 `CardSockets.socketed_count`。衍生傷害（持續傷害、爆炸、脈衝）要從 `HitLog.base_amounts` 算，否則「對某種怪的傷害」倍率乘兩次。
- **天賦**：`TalentTree.from_game_data` → `TalentLoadout.build` → `Battle.apply_talents`。條件式的來源是 `TalentRuntime.SOURCE`，只在條件簽章變了才重建。燎原在 `Battle.step` 的神祇之後、`effects.step` 之前（換順序會失效）。新增目標狀態種類要同時改 `StatIds.TARGET_STATUSES`、`HitLog` 的 `bonus_vs_*` 與 `Battle._refresh_type_multipliers`。說明文字用 `TalentText.fill`（不用 `%`，說明裡有「50%」）。
- **成就**：新成就加 `data/progression/achievements.json` 與翻譯；累積紀錄寫在帳號檔 `records`，只增不減。`Achievements.records()` 會在帳號檔建立空的 `records`；介面只讀時用 `account.get("records", {})`（例如 `PetKeeper.source_known`）。
- **地圖的怪物**：`GameData.map_monsters(地圖)` 在地圖檔沒有 `monsters` 鍵時回傳**全部**怪物；要判斷「這張圖的頭目／災主」用 `MapCatalog.bosses(GameData.get_map(地圖))`（`calamity` 旗標）。
- **寵物**：帳號檔 `pets` 一律經過 `PetKeeper` 讀寫；寵物蛋與出戰寵物只在有登入角色的遠征。
- **主城**：版面在 `data/world/hub.json`，不放 `data/world/maps/`（那裡每張圖都要過 `test_map_rules`）；移動 NPC 或障礙物後跑 `test_hub`。
- **菁英**：`Battle.roster` = 怪物清單 + 菁英版，索引 = `EnemyManager` 的種類索引；`GameData.monsters` 只有一般怪。`EnemyManager.max_radius` 會在戰鬥中變大，不要存成別的物件的成員。
- **資料檔**：載入在 `core/data/data_loader.gd`，規則寫在 `data/README.md`。新增一類資料要在 `DataLoader` 加欄位、`GameData.load_from` 複製、`tools/dump_game_data.gd` 的 `FIELDS` 加名稱；有 `name` 的話在 `tools/data_strings.gd` 加鍵的對應。改資料結構前後用 `dump_game_data.gd` 傾印比對，證明數字沒變。
- **寶箱落點**只檢查「半徑 0.8 放得下」，連通靠 `MapRules`（沒有封閉區域）。
- **追蹤彈**：`set_last_homing` 的係數 > 0 時要大於 1 + 目標速度 ÷ 彈速才收得攏；加寬張角或直飛比例時一起調 `lifetime_slack`。
- **護盾**：`RunState.shield` 目前沒有來源（馬格尼已刪）；換神祇、拿掉神祇都不清掉護盾。加護盾來源時要決定什麼時候消失、多個來源怎麼並存。
- **軟碰撞**：核心距離對參數與處理順序很敏感，調參數後重跑 `test_crowd_pressure` 看餘裕；`EnemyManager` 的下一個最佳化點是成對迴圈。
- **階段門檻**：`EnemyManager.hp_floors`，只由 `BossController` 設定；扣怪物 HP 一律走 `EnemyManager.damage`，被擋下的量記在 `HitLog.voided`。
- **屬性與種族**（SX-38）：相剋用 `TypeMultipliers`，新的傷害路徑要給 `HitLog.strike` 屬性（M-26）；抗性用 `PlayerResists`。
- **閃避**（SX-37）：`DodgeRules`、`PlayerMotor.try_dodge`、`is_invulnerable()`；承傷只有 `Battle._take_hits`、`_take_status_ticks`、`MapHazards.apply_player_hits`（新的扣血路徑要接上）；bot 門檻 `bot_dodge`。
- **鏡頭與曲線**：畫面範圍一律問 `ViewFrame`。素質的曲線與上限在 `data/stats/curves.json`；新增資料欄位先補 `docs/schema/`（閘門 `test_gate_schema`）。
- **動態事件**（M-47）：測試用 `clear_braziers()`、`clear_gnomes()` 關掉；侏儒看 `EnemyManager.hit_count_kills`；事件怪前綴 `evt_`。局外碎銀 `RunState.home_silver`。
- **場地互動物件**（SX-46）：`battle.interactables`（`MapInteractables.attach`）；新的玩家範圍攻擊用 `MapInteractables.circle`／`line` 接上；引爆的在 `step_triggered`（觸發後的下一步）；傷害來源的名稱用 `DamageReport.name_key`。
- **職業階段**（M-21）：`JobTier`（`job_tier`、`active_slots`）、`TalentTiers`（2 轉樹的欄位與點數池）、`GameData.get_promotion`；2 轉職業的 `available` 是 false。
- **地圖危險**：`MapHazards`（礦車、落石、軌道、濃霧、水坑）不傷怪；設定在地圖檔的 `hazards`、`rules`。
- **正式模型的呈現**（階段 7 的試作，預設關）：`ArenaModels` 讀命令列參數（`--mob_vat`、`--boss_model`、`--pilot_model`、`--mob_shadow`、`--spawn_boss`）；情境在載入場景前直接寫靜態開關，結束要還原。模型從 `assets/models/review/` 讀（`MonsterModels`）。
  - 關閉時 `EnemyView` 不建立 `EnemyVat`，成本和灰盒相同。
  - 屍體看 `EnemyManager.step_deaths`（只記被打倒的；回收、清場不算），而且要看 `EnemyManager.steps` 有沒有前進：選卡、暫停時戰鬥不前進，只看陣列會每幀重複放屍體。
  - 狀態顏色在 `enemy_status.gdshaderinc`，灰盒、怪群模型、頭目共用；外框在 `model_outline.gdshaderinc`（沿視線後退；照灰盒那樣放大模型會出現碎片）。會隱形的種類照灰盒畫。
- **換算項**（03 第 3.2 節）：技能的 `power_terms` 經 `DamageCalculator.roll` 的 `flat_power`；盾 DEF 是 `CharacterStats.shield_def`。霸體反震在 `BuffBehavior`（`params.thorns`），盾擊震擊在 `SingleTargetBehavior`（`params.shock_radius`，維達用 `param_add` 加它）；波及（`HitLog.splash`）不套用 on_hit。
- **碎冰、裂冰**：`HitLog.counts_as_frozen`（凍結或凍傷 ≥ 5 層）。
- **死後效果**（WP6O.1）：餘燼與泥坑都經過 `DeathFire.drop`（`Battle` 的擊殺結算只呼叫一次）；泥坑在 `DeathFire.mud`（`MudPools`），倒數在 `EnemyManager.step`。新的清場路徑要呼叫 `DeathFire.clear_ground`（`HazardField.clear` 不會拿掉泥坑）。`puddle_haste` 每幀查泥坑走 4 公尺的格子；改成逐灘比對時 `stress_600` 灰燼的逐隻移動多 0.4 ms。`battle.gd` 已 999／1000 行。
- **爆擊**（WP6M.1）：擲骰一律走 `DamageCalculator.roll`；這一下的爆擊加成（神祇、必爆 1.0）用參數傳進去，溢位爆傷在那裡算。碎冰是例外：投射物發射時就擲完、不知道會打到誰，所以在 `HitLog.strike` 換成必爆的倍率（`set_frozen_crit` 由 `Battle` 在 `refresh_stats` 時算）。這假設魔法師的技能沒有自己的爆擊加成；給魔法師加這類神祇或詞條時，要改成每顆投射物記住自己的未封頂爆擊率。
- **持續傷害的滿層與陣亡**（WP6M.3）：`DotEffects.after_hits` 在燎原之後；疊滿的記號是 `EnemyStatuses.dot_full`（只記有滿層效果的燃燒、凍傷），`EnemyManager` 移除怪時要清（`clear_full`），不然 `full_pending` 會一直大於 0、每步多掃一次。新的「怪打玩家」傷害路徑要乘 `DotEffects.enemy_damage_factor`（凋零）。灰盒的 custom.y 從第 16 位元起是層數，加旗標時不要用到那裡。
- **持續傷害**（WP6M.2）：基準是 `HitLog.plain_amounts`（未爆擊）；新的直擊路徑呼叫 `strike` 時要傳 `calculator.last_crit_multiplier`，投射物用 `set_last_crit_multiplier`。`HitLog` 加新的每筆陣列時，`strike`、`strike_flat`、`clear` 都要補（`test_dot_engine.test_hit_log_arrays_stay_aligned`）。`EnemyStatuses` 已有 19 個公開函式（gdlint 上限 20），唯讀的值用公開變數。旗標 512、1024 是 `EnemyView` 的，凍傷用 2048。
- **魔力彈的一輪**（WP6M.1）：同目標衰減靠 `ProjectileManager.new_volley`／`set_last_volley`；新增每顆投射物的陣列時，`fire`、`_remove` 的搬移、`clear` 三處都要補（`volleys` 是例子）。
- **新增「波及」類命中**（不該觸發神祇的）：`strike` 之後呼叫 `hits.mark_splash()`。
- **受傷統計**：敵方投射物（`HostileProjectiles.fire` 的 `source`）與預警範圍（`Hazard.source`）都帶 `DamageTakenLog` 的來源 ID；新的傷害玩家的方式也要帶，否則不會出現在「受到的傷害」頁。
- **試煉場**：地圖檔標 `proving_grounds`，`ProvingGrounds.setup` 關掉掉落、經驗與自動生成，`Arena.settle` 不結算。靜止木樁是 `EnemyStatuses.anchor`（要在 `spawn` 之後呼叫）。
- **容量**：投射物 256（滿了放棄）、魂晶 800（滿了合併）、傷害數字 96 個（覆蓋最舊的）。
- **bot 的閃避**：門檻在 `tools/balance_profiles.json` 的 `bot_dodge`，經 `RunBot.configure_dodge` 設定（`balance_profile.create_run`、`balance_report_run`、`bot_sweep`、`bot_run` 情境都有設；新的 bot 入口沒設就不閃避）。2026-12-03 重凍後快照的職業有 `dodge`、凍結的 `tests/fixtures/balance_profiles.json` 也有這一節，所以 `test_bot_run` 的 bot 會閃避；要比較閃避與不閃避，平衡矩陣用 `--config=` 指向拿掉 `bot_dodge` 的設定檔（路徑要是 `res://`，放 `.artifacts/` 底下，`--out=` 另給一個資料夾）。`--merge=1` 不管 `--config`／`--out` 都寫到 `docs/reports/balance-matrix.md`：先合併對照的那份、複製出去，最後再合併正式的那份。規則在 `BotDodge`，閃避不能用時 `RunBot.decide` 的結果和沒有這套規則時相同（`test_bot_dodge`）。
- **地圖危險的暫停**（`MapHazards.set_paused`，頭目對戰用）：地圖自己的礦車、落石、霧、水坑當作不存在，招式放的霧（`FogPatches.by_monster`）與追擊礦車照常；暫停中不抽亂數。新的地圖危險要照這個規則接上暫停，`test_boss_duel` 的結果才會不變。追擊礦車排在地圖礦車後面（`GhostCarts.chasers`），不抽 `MapHazards.rng`；招式放的霧和地圖的霧共用 `FogPatches`，用 `counts(k)` 判斷暫停中算不算。`BossDuel._clear_field` 會拿掉招式放的霧與追擊礦車（對戰結束時鐘倒回去）。
- **頭目放不了的招**（`BossController._blocked`）：召喚滿了、`MonsterCast.available` 為假（沒有霧、沒有軌道、追擊礦車滿了、沒有夠遠的格子）；挑招跳過、連續技的那一步算出完。新的「看地圖」的招要加在 `available`。
- **一般怪的技能冷卻**（WP6J.3）：記成 `EnemyAbilities.clock` 的時刻（`skill_ready`），不逐幀倒數。追擊、沒有射擊、不會隱形的種類（`type_sleepy`）在一般階段時，技能都在冷卻（`wake_at`）或玩家在最遠的技能 range 外（`type_reach_sq`），`EnemyManager._advance_all` 不呼叫 `behave`，直接用追擊速度。新增每幀都要做事的技能或移動方式時，要從 `type_sleepy` 排除，否則牠只在技能好了又在範圍內時才會動作。
- **音效**：還沒有音效資產；呼叫點用 `AudioManager.cue(ID)`（只記次數，情境可以檢查），目前有 `dodge_dash`、`dodge_blink`。
