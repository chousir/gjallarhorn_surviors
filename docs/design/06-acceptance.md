# 06 驗證與交付標準

## 1. 完成定義（每個工作包與每個階段都適用）

全部滿足才可標記為完成：

1. **測試**：`tools/run_tests.ps1` 全數通過（含 `tests/gates` 的規範閘門）。本次新增的規則與公式都有對應測試；`03-formulas.md` 的測試向量全部寫成測試案例。
2. **乾淨啟動**：headless 匯入與啟動沒有錯誤，也沒有腳本警告。
3. **畫面檢查**：本工作包相關的 autotest 情境已執行，Claude 逐張檢視截圖並在回報中說明看到了什麼。
4. **規格追溯**：本檔第 5 節的追溯表中，本次負責的規格 ID 更新為「已實作」並填上測試檔或截圖情境名稱。
5. **交接**：`docs/STATUS.md` 已更新、已 commit。

未執行的驗證要如實寫明「未驗證」，不得以推測代替。

## 2. 驗證手段

| 手段 | 適用對象 | 執行者 |
| --- | --- | --- |
| GUT 單元測試 | 公式、Stat、抽卡、掉落、存檔、資料 schema | Claude |
| GUT 整合測試 | 一局流程的邏輯（不含畫面） | Claude |
| autotest 情境截圖 | UI 版面、畫面呈現、流程 | Claude 檢視截圖 |
| 壓力測試 | 效能門檻 | Claude 執行並記錄數據 |
| bot 模擬 | 平衡、可通關性、長時間穩定性 | Claude 執行並分析統計 |
| 手動試玩 | 手感、樂趣、Claude 無法判斷的體驗 | 使用者，依每階段的試玩清單 |

## 3. 效能門檻

測試環境：本機 RTX 4060 Laptop、1920×1080、視窗化全螢幕。階段 0 需確認遊戲使用獨立顯卡而非內顯。

| 情境 | 門檻 |
| --- | --- |
| 一般：400 隻怪 + 正常技能量 | 平均 ≥ 60 FPS |
| 壓力：600 隻怪 + 200 個投射物 | 最低 ≥ 45 FPS、平均 ≥ 60 FPS |
| 讀取：主城 → 遠征 | ≤ 5 秒 |
| 記憶體：連續 30 分鐘 | 無持續成長 |

階段 1 首次驗證，之後每個階段結束都重跑壓力測試防止退步。

| 日期 | 階段 | 壓力情境結果（`stress_600`，600 隻 + 200 投射物，60 秒） | 報告 |
| --- | --- | --- | --- |
| 2026-11-13 | 1（灰盒） | 垂直同步關：平均 167.4、最低 76.9 FPS（最慢一幀 13.0 ms）；開：平均 136.3、最低 71.5 FPS | `docs/reports/phase-01-perf.md` |
| 2026-11-13 | 2 | 垂直同步關：平均 161.6、最低 70.6 FPS；開：平均 136.9、最低 68.9 FPS | `docs/reports/phase-02-perf.md` |
| 2026-11-14 | 3A | 與 3A 前的 commit 同時段交替量測：平均 FPS −2%～−5%、怪物邏輯 2.0 → 2.3 ms（軟碰撞的代價）；本節門檻仍全部達標，「不得退步」未做到，列在待審稿第 18 項 | `docs/reports/phase-03a-review.md` |
| 2026-11-16 | 3B | 與 WP3B.4 前的 commit 同時段交替量測（預設與 `--skills=on` 各兩次）：平均 FPS 與怪物邏輯互有高低，沒有退步。當天機器偏慢（同一份程式前一天 139～153 FPS、怪物邏輯 2.2～2.3 ms，當天 119～133 FPS、2.45～2.7 ms），「最低 FPS ≥ 45」改動前後各失敗一次；有菁英在場的成本未量 | `docs/reports/phase-03b-review.md` |
| 2026-11-19 | 3（收尾，WP3.7） | 垂直同步關：預設 平均 138.3／138.9、最低 58.4／55.1、1% low 77；`--loot=on` 133.1／60.6；`--map=ashen`（8 種正式怪的行為）121.5／60.1、怪物邏輯 2.94 ms；`--map=ashen --loot=on --skills=on` 113.8／54.4。門檻全部達標；預設模式比階段 2 慢約 15%（各工作包新增功能的成本，逐一量過），是否接受列在待審稿第 29 項 | `docs/reports/phase-03-wp37.md` 第 5 節 |

**階段 7 起的監看指標**（2026-11-28【提案】，D-19）：正式資產會把壓力從 CPU 移到 GPU，所以加量下面這些。數字從 WP7.1 起寫進 `docs/reports/phase-07-perf.md`，`perf.json` 會補欄位。

| 指標 | 情境 | 監看門檻 |
| --- | --- | --- |
| GPU 時間 | `stress_600 --map=deeps`（目前最緊的情境，最低 49～52 FPS） | 平均 ≤ 8 ms、最大 ≤ 14 ms（`04-architecture.md` 第 13 節的渲染預算） |
| 陰影的成本 | 同上，太陽陰影開與關的差 | 記錄，用來決定怪群陰影的做法（WP7.4） |
| VRAM | 同上 | 記錄；持續上升要查 |
| Draw Call、總面數 | 同上 | 記錄；新資產造成明顯增加時要說明原因 |
| 讀取：主城 → 遠征 | 正式資產 | 仍是 ≤ 5 秒（上表） |

## 4. v1.0 交付標準

- [ ] **完整循環**：創角 → 主城 → 選圖與滑桿 → 遠征 → 升級與寶箱 → 擊殺災主 → 結算 → 裝備／精煉／卡片／天賦／寵物 → 提高難度 → 解鎖並通關第二張地圖。
- [ ] **兩職業六流派**：劍士與魔法師各 3 條分支，都能在預設難度通關廢棄礦坑（bot 模擬通過率達標 + 使用者實玩確認）。
- [ ] **規格覆蓋**：追溯表中所有未標 `[v1.1]` 的規格 ID 皆為「已驗證」。
- [ ] **存檔**：跨重啟無遺失；人為損毀主存檔後能從備份還原；角色獨立與帳號共用資料劃分正確。
- [ ] **穩定**：bot 連續遊玩 30 分鐘無錯誤、無記憶體持續成長。
- [ ] **效能**：第 3 節全部門檻達標（使用正式美術資產）。
- [ ] **原創性**：規範閘門 `test_gate_names`（清單 `tools/gates/forbidden_names.txt`）與 `test_gate_files`（`.gdignore`）全綠；`_reference/` 未被打包。
- [ ] **授權**：`assets/` 內所有檔案都在 `LICENSES.csv` 中（閘門 `test_gate_files` 檢查），授權為 CC0 或相容。
- [ ] **無佔位殘留**：沒有灰盒幾何體或預設主題的介面。
- [ ] **交付物**：可獨立執行的 Windows 版本、操作說明、已知問題清單。

## 5. 規格追溯表

狀態：`未開始` → `已實作` → `已驗證`。每完成一個工作包就更新。

| 規格 ID | 內容摘要 | 階段 | 驗證方式 | 狀態 |
| --- | --- | --- | --- | --- |
| S1.1-01～02 | 本局從 Lv.1 開始、局內內容重置 | 3 | 整合測試 | 已實作：S1.1-01 的「Lv.1 開局、重新開始時局內狀態重置」已在階段 1 實作（`test_run_state`；情境 `combat_basic` 重新開始後檢查等級、擊殺、計時、魂晶歸零）；重新開始是重新載入場景（`Arena.restart`），技能、詞條、寶箱道具隨新的 `Battle` 重置 |
| S1.1-03 | 結算保留永久進度 | 4、5 | 整合測試 | 部分實作（WP4.4：Base／Job 經驗，死亡、放棄、通關都結算並存檔，通關記在帳號檔——`test_expedition` 的 `test_session_settlement_saves`、情境 `expedition_flow` 的 `05`、`07`；WP5.2：撿到的裝備與卡片在死亡、放棄、通關時寫進帳號檔，`test_gear_drops` 的 `test_deposit_*`、情境 `loot_drops` 的 `03`（通關，地上剩下的自動撿起）、`04`（陣亡只存撿到的）；盟約印記、成就在階段 5、6） |
| S1.1-04～05、SX-01 | 角色獨立與帳號共用存檔 | 4 | 單元測試 | 已實作（WP4.1 存檔層：`test_save_repository` 的欄位劃分、兩角色獨立與碎銀共用、上限 10、刪除與順序；`test_save_store` 原子寫入與備份還原；`test_save_migrator` 遷移）；選角畫面 WP4.2：情境 `create_character`（10 格、建立、刪除的二次確認、重新讀檔後角色還在、進入時記住上次的角色），存檔的提示顯示在主場景上方；已分配素質點 WP4.5：`test_character_sheet` 的配點寫回、存檔讀回、確定後不能退回，情境 `character_panel` 從存檔重新讀出 |
| S1.2-01、D-06 | 創角外觀與 8 髮型（男女各 4） | 4（灰盒）、7（模型） | 截圖 | 灰盒已實作（WP4.2：名稱、性別、髮型以幾何體組合表示、髮色 8、服裝色 8，資料在 `data/engine/appearance.json`；`test_character_creation`、情境 `create_character` 的 `04`～`06` 截圖）；模型在階段 7（P1 首筆閘門 WP7.6、量產 WP7.9，D-19） |
| S1.2-02～03 | 48 點與遞增消耗顯示 | 4 | 單元測試 + 截圖 | 已實作（WP4.2：`AttributeAllocation`，`test_attribute_allocation` 含 03-formulas 第 1 節的測試向量；加點按鈕顯示「消耗 n 點」、點數不足時停用、可退回、重置、套用推薦配點，情境 `create_character` 的 `04`、`05` 截圖）；角色面板的配點 WP4.5：`CharacterSheet.allocation_of`（下限 = 已存檔的值、點數 = Base 升級的素質點），`test_character_sheet`、情境 `character_panel` 的 `02`～`04`（「消耗 n 點」、待定的 +n、確定後存檔） |
| S1.2-04～05 | 兩職業特性 | 2 | 單元測試 | 已實作（職業數值 WP2.1；劍士 11 個技能 WP2.4：`test_sw_skills`、`sw_skills`；魔法師 11 個技能 WP2.5：`test_mg_skills`、`mg_skills`，含火牆阻擋非災主怪物）；霸體的免疫擊退與硬直要等玩家有這些機制 |
| S1.2-06 | 金屬反光、動態光源 | 7、8 | 截圖 | 部分實作：魔法師施法的動態點光源已在灰盒階段實作（WP2.5，`test_mg_skills`、情境 `mg_skills` 截圖可見地面被照亮；`stress_600 --skills=on` 實測同時 3 盞、GPU 時間 2.16 → 2.18 ms）；金屬反光與正式特效在階段 7、8。WP6.3：廢棄礦坑是室內固定光照（太陽 0.12、環境光 0.32），礦燈 28 盞與玩家身上的光源；情境 `deeps_layout` 用魔法師，魔力彈普攻在礦坑點起施法光源（計數 1 盞，截圖 `05_cast_light`：命中點在玩家旁邊，與玩家光源疊在一起，單看截圖分不太出來；暗處凸顯的效果列入試玩）。2026-11-28：金屬反光要有反射來源（目前背景是純色），天空或反射探針排在 WP7.2 的光照基準 A/B（D-19） |
| SX-02 | 等級上限與素質點 | 4 | 單元測試 | 已實作（WP4.4：Base 1～99、Job 0～50 的經驗曲線與上限、Base 升級的素質點，`test_expedition`；素質點的分配 WP4.5：角色面板，`test_character_sheet`、情境 `character_panel`） |
| S1.3-01～08 | 天賦樹規則與四種節點 | 5 | 單元測試 + 截圖 | 已實作（WP5.7：規則引擎 `TalentTree`，拒絕表逐條在 `test_talent_tree`；四種節點的效果在 `test_talent_battle`；介面在情境 `talent_swordsman`，截圖 01～05。WP5.8：魔法師的武器限制（法杖、符文書）在 `test_talent_mage.test_weapon_restriction`、情境 `talent_mage/02` 的紅字「未生效」。WP6A.14：加點條件逐項 ✓／✗（剩餘點數、列門檻、前置、未滿級）在 `TalentConditions`，`test_talent_tree.test_raise_conditions_match_can_raise` 逐節點、逐狀態比對全部條件都過 ⇔ `can_raise` 是 OK；點數不夠（橘色等級字）與還沒解鎖（變暗）分開顯示、剩餘 0 點時紅字在 `test_talent_page_states_and_hints`；情境 `talent_swordsman/02b`（1920×1080 與 1600×900 都看過）） |
| S1.3-09～10、SX-05 | 兩職業各三分支內容 | 5 | 資料測試 + 截圖 | 已實作（劍士 WP5.7、魔法師 WP5.8：`data/talents/` 兩職業各三分支 53 個節點，`test_talent_data` 依職業檢查位置、前置、列容量（劍士 50／49／49、魔法師 48／49／49）、綠框、翻譯；魔法師的效果與新機制 M5、K5～K8 在 `test_talent_mage` 13 項；情境 `talent_swordsman`、`talent_mage`） |
| SX-03 | 基礎技能 | 2、5 | 單元測試 | 已實作：有角色時卡池只出基礎技能與綠框學會的技能（劍士 WP5.7，`test_talent_battle.test_empty_talents_lock_green_skills`、`test_character_applies_talents`；魔法師 WP5.8，`test_talent_battle.test_mage_uses_talents`）。抽樣：兩職業五組配點各抽一萬次，未學會的技能一次都沒出現、可學的都出現過（`test_start_skill.test_draft_never_offers_unlearned_skills`）。情境 `talent_swordsman`、`talent_mage` 出發後的檢查。沒有角色的遠征照舊用 `pre_talent_unlocked_skills` |
| 6.1 第 3 項（07-talents.md 第 9 節） | 出發前選起手技能 | 5 | 單元測試 + 截圖 | 已實作（WP5.8：`StartSkill`（可選清單、預設與記憶）、角色檔 `start_skill`（不需遷移）、選圖介面的起手技能列、`Arena.resolve_start_skill`；`test_start_skill` 8 項；情境 `talent_mage/03`、`04`。`test_bot_run` 改帶職業預設的起手技能，Lv.5 劍士 68.8 秒、魔法師 75.0 秒，災主登場 Lv.29，仍在範圍內） |
| SX-04 | 天賦重置 | 5 | 單元測試 | 已實作（WP5.7：全部重置、每點 5 碎銀，`test_talent_tree.test_reset_costs_silver`；情境 `talent_swordsman` 的 `04`，按兩次確認） |
| S1.4-01 | 三種移動方式 | 1 | 截圖 + 手動 | 已實作（`test_player_motor`、`test_grid_path_finder`、`test_arena_map`、`test_input_map`；情境 `move_basic`；手動試玩待使用者） |
| S1.4-02 | 傷害統計面板 | 2 | 單元測試 + 截圖 | 已實作（WP2.6：`test_damage_report`、情境 `hud_stats`；K 鍵與右上角按鈕開關；小地圖旁的按鈕位置等小地圖在階段 3 做出來再移） |
| S1.4-03～04 | Esc、數字鍵選卡 | 3 | 截圖 | 已實作：S1.4-04 滑鼠點擊與數字鍵 1／2／3（含數字鍵盤）選卡，升級（WP3.1，情境 `levelup_ui`）與寶箱（WP3.2，情境 `chest_ui`、`gods_showcase`）；S1.4-03 的 Esc 暫停（WP3.6，情境 `hud_full` 的暫停選單） |
| S1.4-05、SV-01 | NPC 互動與主城快捷鍵 | 4 | 截圖 | 已實作（WP4.3：`HubLayout`、`Hub`、`HubHud`；`test_hub` 的互動範圍（最近的一位、邊界、一樣近取前面的）、5 位 NPC 從出生點走得到且走到後可交談、NPC 擋路；情境 `hub_walk` 點地與鍵盤走到 NPC、提示「與 〇〇 交談 [空白鍵]」與金色名牌、Space 開視窗、視窗開著時不能移動、C 角色面板（佔位，WP4.5）、X 回選角畫面、Esc 選項選單，右上三個按鈕可點；灰盒，外觀在 WP7.5） |
| S1.4-06～09 | 自動施放、詠唱鎖定、預警、索敵優先 | 2 | 單元測試 + 截圖 | 已實作（WP2.3：`test_skill_framework` 的施放流程、鎖定、預警、索敵優先；`test_basic_attack`；情境 `skills_showcase` 的金色預警截圖）。WP3A.2：S1.4-06 改為「射程內有看得到的敵人」（D-10），`test_line_of_sight` |
| S1.4-10 | 小地圖 | 3 | 截圖 | 已驗證（WP3.6：`MinimapHud`；`test_hud_logic` 座標換算、座標文字、縮放上下限、寶箱／菁英／頭目標記；情境 `hud_full` 地圖名與座標、＋／－ 放大縮小到底、DPS 按鈕，截圖三張）。WP6.3：室內地圖（格子版面）改成「通道亮、岩壁暗」，縮到最小看得到整張礦坑的牆體輪廓（情境 `deeps_layout` 的 `02_minimap`） |
| S1.4-11、D-03 | 30 秒緩和期 | 3 | 整合測試 | 已驗證（WP3.5：`test_spawn_director` 的緩和期生成率 ×0.2 與移速 ×0.6、整合測試 `test_run_director`：灰燼原野前 30 秒只生 8 隻、移速倍率 0.6、之後恢復；WP3.7 把波次表前 30 秒的基礎生成率提高到 2.5，×0.2 照舊，實測 14 隻） |
| SV-02～05 | HUD 與技能 tooltip | 2、3 | 截圖 | 已驗證（灰盒；外觀在階段 8）：SV-05 拆解 tooltip（WP2.6，`hud_stats`）；WP3.6 完整版——SV-02 上方的計時、擊殺、碎銀、下一個寶箱價格、時段與天氣（`RunAmbience`，`test_hud_logic`）；SV-03 左上頭像、角色名與職業、HP（含護盾）、本局經驗條與等級、增益圖示（`BuffBarHud`，含剩餘秒數、精煉層數、護盾量）；SV-04 下方技能列（名稱與等級移到格子下面）與正上方的道具列；情境 `hud_full` 逐區檢查文字與位置並截圖 |
| S1.5-01 | 本局升級加成（+3% 傷害、+0.5% 最大 HP、回復 30%） | 1 | 單元測試 | 已實作（`test_formulas`、`test_run_state`、整合測試 `test_battle_level_up`；情境 `combat_basic`） |
| S1.5-02 | 本局等級加成與其他加成相乘 | 2 | 單元測試 | 已實作（`Formulas.skill_damage`；`test_formulas` 的 Lv.30 → 1.87、`test_formulas_stats` 的「全部相乘」案例；接上實際傷害管線在 WP2.2） |
| S1.5-03～04、SX-06 | 技能欄與標籤詞條池 | 3 | 單元測試 | 已實作（WP3.1：`test_draft_pool`、`test_level_up_draft`；技能欄上限 4、滿欄只出強化卡；每個卡池會出的（技能, 詞條）組合都檢查過確實改變技能的運作；情境 `levelup_ui`）。WP3A.1：揮砍的卡池補上單體標籤的「數量」（最多 3 張，普攻的詞條也逐一檢查會改變普攻讀到的值）；兩個普攻的「冷卻」在 WP3A.5 與點數制一起加。WP3A.5：冷卻詞條改為冷卻縮減點數（6／7.5／9／10.5／12，和急速相加），兩個普攻的卡池加上冷卻、點數加進普攻急速（`test_level_up_draft` 的點數與品質、`test_skill_framework`、`test_formulas_stats` 的測試向量、`test_cooldown_text`） |
| S1.5-05～07 | 投射物與貫穿上限 | 3 | 單元測試（大量抽樣） | 已實作（WP3.1：數量卡最多 +3、魔力彈的數量卡最多 3 張（S1.5-06 於 2026-11-14 取消；WP3B.2：`test_draft_pool` 的 `test_magic_bolt_count_cards_cap_at_three` 與一萬次抽樣）、貫穿卡 2～10% 合計上限 75%，`test_draft_pool` 一萬次抽樣；貫穿每穿過一隻怪重新擲骰、重疊的怪只打一次，`test_level_up_draft`） |
| SV-06～07 | 升級畫面與品質外框 | 3 | 截圖 | 已實作（WP3.1：情境 `levelup_ui`，標題、本級加成、技能欄 n／4、三張卡、新技能「新！」、強化卡的技能名與等級變化與詞條、品質外框顏色與光暈；滑鼠與 1／2／3、數字鍵盤選擇）。WP3A.5：「技能 n／4」換成技能欄圖示列（`SkillBarHud`，普攻也顯示等級）與滑鼠停留的 tooltip，新技能卡寫詠唱與冷卻（情境 `levelup_ui` 的兩張截圖、`test_cooldown_text`） |
| S1.6-01～02、SV-09～10 | 寶箱、5 格、價格遞增、重複升級 | 3 | 單元測試 + 截圖 | 已驗證（WP3.2：`test_chest_flow`、`test_run_items`、情境 `chest_ui`；WP3B.4 改為菁英掉落、可同時多個，見 D-13；小地圖標記待 WP3.6） |
| S1.6-03～04 | 靈藥、祝福、料理 | 3 | 資料測試 | 已驗證（WP3.2：`test_run_items` 的資料、範圍與 26 件效果測試） |
| S1.6-05～07、SX-07 | 神祇 | 3 | 單元測試 | 已驗證（WP3.3：`test_gods`、`test_gods_defense` 每位神祇的行為與精煉、`test_god_pool` 卡池規則與抽樣；情境 `gods_showcase` 15 位各一張截圖與寶箱的神祇卡、精煉卡；15 位全部已實作，馬格尼與穆斯貝爾之子於 2026-11-14 的複查補上，見 03-formulas 第 14.2 節） |
| S1.6-08、SV-08 | 五種抽選特權 | 3（局內）、6（局外升級） | 單元測試 + 截圖 | 局內已驗證（WP3.4：`test_draft_privileges` 每種特權、放逐後抽樣一萬次、專注的頻率；情境 `privileges_ui` 按鈕、剩餘次數、×3、變換神祇卡）；局外升級已實作（WP6.1：`PrivilegeShop` 用傳頌點數升級、存在帳號檔，有角色的遠征開局套用；`test_achievements.test_privilege_upgrade`、`test_apply_to_battle`；情境 `skald_ui` 的 `04` 與出發後的次數） |
| S1.7-01～08 | 素質、ATK／MATK、急速 | 2 | 單元測試 | 已實作（`core/stats/`，WP6A.5 起算式在 `data/stats/attributes.json`；`test_formulas`、`test_formulas_stats`、`test_stat_block`，WP2.1）；接上角色與技能在 WP2.2～2.3 |
| S1.7-09～10 | 承傷公式 | 2 | 單元測試 | 已實作（公式 WP2.1；承傷流程與 Miss 為 WP2.2：`test_damage_pipeline`、情境 `status_showcase`）。WP3A.5：玩家受傷時頭上跳紅色數字，0.25 秒內合併（`test_damage_number_manager`、`test_damage_pipeline`、情境 `combat_basic` 的 `04b_player_hit`）。WP6B.3：迴避上限 50%、承傷四捨五入、DEF 常數 80、計入迴避的平均承傷（`test_defense_rules`） |
| S1.7-11～14 | 四種回復與保底 | 2、3 | 單元測試 | 已實作：S1.7-11 自然回復（WP2.2，`test_damage_pipeline`）；S1.7-12 烤肉回復量的公式（WP2.1）；S1.7-14 升級回復 30%（WP1.3）；回復祝福（每 5 秒回復最大 HP 的比例）已在 WP3.2 實作（`test_run_items`）；S1.7-12 掉肉（一般 1.5%、菁英 1、災主 2）與 S1.7-13 45 秒保底在 WP3.6（`test_meat_supply`；情境 `hud_full` 吃烤肉的回復量）。四項都已實作 |
| S1.8-01、SX-08 | GS 解鎖地圖 | 4、5 | 單元測試 | 已實作（WP4.4：`MapCatalog` 的 GS 門檻 + 前置通關 + 地圖本體存在，`test_expedition` 的 `test_unlock_rules`；情境 `expedition_flow` 的 `02`、`08` 顯示鎖定原因與逐項打勾）；GS 的來源（裝備）在階段 5：WP5.1 已有單件與全身戰備值（`GearItem.gear_score`／`total_gear_score`，`test_gear_item`）；WP5.3 接到選圖介面（`Hub.gear_score()` = 穿著的全身 GS，有小數時捨去；新角色是初始裝備的 40；情境 `equip_compare` 的 `09`、`expedition_flow` 的 40／150） |
| S1.8-02～03 | 難度滑桿與戰利品加成 | 4 | 單元測試 | 已實作（WP3.5：`DifficultySettings`、`test_spawn_director`、`test_run_director`；WP4.4 滑桿 UI：每一項的倍率與戰利品加成、合計即時顯示，`test_expedition` 的 `test_slider_loot_bonus`、`test_difficulty_round_trip`，情境 `expedition_flow` 的 `03` 與「出發後怪物倍率 = 滑桿」的檢查）；戰利品加成影響的裝備掉落上限在階段 5 |
| S1.8-04～05 | 裝備與卡片掉落（無上限，戰利品加成乘在機率上） | 5、6A | 單元測試 + 模擬 | 已實作（WP5.2：`GearDrops`；情境 `loot_drops`）。WP6A.8 取消上限（S1.8-04 修訂）：`test_gear_drops` 強制必掉時每隻都掉、每隻災主掉 1 件、加成 0／0.5／1 時掉落數 ≈ 機率 × (1 + 加成) × 擊殺數、超過 1 時必掉；校正後的機率以活到災主戰的擊殺組成擲 1000 局平均 2.70 件、0.77 張（`docs/reports/phase-06a-balance.md`） |
| SV-11 | 選圖介面 | 4 | 截圖 | 已實作（WP4.4：情境 `expedition_flow` 的 `01`、`02`、`08`——地圖清單的等級區間、災主、已通關／可挑戰／未解鎖與原因，右側頭目時間、怪物一覽、掉落預覽、解鎖條件） |
| SV-12 | 頭目與災主時間 | 3 | 整合測試 | 已驗證（WP3.5：整合測試 `test_run_director` 頭目在 2:30／5:00／7:30／10:00、災主在 12:00 登場（誤差一步）；`test_bosses` 每隻每一招、預警的幾何與結算、躲開不受傷；`test_spawn_director` 擊殺災主 = 通關、擊殺頭目不通關；情境 `boss_fight` 五隻的預警、血條、登場橫幅與「遠征成功」結算截圖） |
| S1.9-01～04、SX-09～10 | 裝備階級、品質、部位 | 5 | 單元測試 | 已實作（WP5.1：`core/gear/`、`data/equipment/ 的 bases`、`data/equipment/affixes.json`；`test_gear`（五種品質的詞綴結構抽樣、階級成長向量、貫穿與職業的限定、同種子重現）、`test_gear_item`（戰備值向量、數值修正、初始裝備、名稱、8 個裝備欄）、`test_data_schema_gear`。S1.9-03 的教學另列）。WP5.3：穿戴（`GearLoadout`：雙手武器與盾牌、飾品兩欄、武器欄只能換、職業限定、別的角色穿著中、初始裝備的發放與刪角色時移除）、數值接上 `CharacterStats`（武器類別與持盾跟著裝備、移除暫用武器）、詞綴的讀取端（移動速度、貫穿、指定技能傷害）；`test_gear_loadout`、`test_gear_bag`。WP6A.2：SX-09 的外觀對應改為鞋子欄 = 獨立的鞋子部件（`08-asset-pipeline.md` 4.2，只改文件；外觀在階段 7 實作） |
| S1.9-03 | 階級教學提示 | 9 | 截圖 | 部分實作（WP5.3：裝備詳細資料的「Tier n　品質　類別」那一行，滑鼠停留顯示「看階級比看名稱重要」，情境 `equip_compare` 的 `08`；正式教學在階段 9） |
| S1.9-05 | 卡片生效條件 | 5 | 單元測試 | 已實作（WP5.4：`CardSockets`、`GearLoadout.apply` 只對穿著的裝備套卡片；`test_cards` 14 項——未穿著不生效、穿著 STR +3 → ATK +9、同欄換成別件後不生效、換回來又生效、穿著中卸下卡片立刻不生效、重套不累加、鑲嵌與卸除的張數、拒絕條件（沒有的卡、收藏用完、插槽超出、初始裝備沒有插槽、已有卡）、遠征套用、對某種怪的傷害 ×1.25（種族 + 階級）、持續傷害只乘一次、擊殺回復；`test_data_schema_gear.test_cards_data` 每種怪（不含測試怪）都有卡、效果的數值都有讀取端；情境 `card_socket`（42 項檢查、5 張截圖，出發後遠征的 STR／LUK 與對野獸 ×1.15）。WP6A.14：每張卡只能鑲進資料 `slots` 列的部位（`CardCatalog.fits`、拒絕 `wrong_slot`），帳號存檔 v1 → v2 把鑲錯部位的卡退回收藏（`CardSockets.return_misplaced`）；`test_cards` 增加部位、鑲錯拒絕、鑲在哪、退回 4 項，`test_save_migrator` 2 項（含用現行資料跑真的遷移），`test_data_schema_gear.test_cards_data` 要求每張卡 `slots` 非空、合法、不重複；卡片頁改成只看（部位分頁與張數、可插部位、收藏／鑲嵌中、鑲在哪）；情境 `card_socket` 56 項、7 張截圖（頭部分頁、鐵盔只列頭部卡、護符沒卡可鑲的說明、卡片詳細的「鑲在」、遷移後的存檔版本），1600×900 看過） |
| S1.9-06、SX-11 | 精煉與碎裝 | 5 | 單元測試 + 截圖 | 已實作（WP5.5：礦石向行商用碎銀購買，`data/economy/refine.json 的 ores`、`Trader.ore_for_refine`——`test_trader` 的 `test_buy_ore`、`test_ore_for_refine`；WP5.6：`Smith`（`meta/smith/`）、`平衡區段` 的 `refine`——`test_smith` 13 項：`+1～+4` 透過真正的 `refine` 一萬次全成功、+5 一萬次成功率 0.57～0.63、失敗時裝備與卡片從存檔移除（存檔來回一次，收藏不變、費用照扣）、碎掉穿著中的武器改穿初始武器、不能精煉時帳號檔與亂數都不動；`test_data_schema_gear.test_refine_data` 檢查 +1～+4 為 100%；情境 `smith_refine` 的 `03` 二次確認列出裝備、卡片、穿著中的武器，`04` 失敗後裝備與卡片消失、存檔已寫。WP6A.15：失敗時卡片退回收藏（`Smith.refine` 的 `returned_cards`），`test_smith.test_failure_removes_item_and_returns_cards` 存檔來回一次後收藏是原本 + 退回的；`Smith.safe_level` 從成功率表算安全等級（`test_smith.test_safe_level_from_rates` 四組成功率表）；鐵匠右邊改成「精煉需求」（需要／持有、成功率大字、+1～+10 每一級的成功率）、「精煉後數值」、+5 起的風險警告三塊（`SmithInfo`）；情境 `smith_refine` 84 項、5 張截圖，`03a` 風險警告列出會退回的卡片、按鈕都在畫面內，`03` 確認視窗說明卡片退回，`04` 卡片在收藏裡、存檔已寫；1920×1080 與 1600×900 都看過） |
| S1.10-01 | 統領（選圖出發） | 4 | 截圖 | 已實作（WP4.4：情境 `hub_walk` 的 `03`、`08`，`expedition_flow` 從主城出發到結算回城） |
| S1.10-02～04 | 行商買賣 | 5 | 單元測試 + 截圖 | 已實作（WP5.5：販賣頁 8 類 + 全部、點擊標記、卡片每點一下多一張、穿著中（含別的角色）與初始裝備鎖定、預計取得的碎銀與盟約印記、確認後成交、一鍵標記低於某品質——`test_trader`、`test_data_schema_gear` 的 `test_trader_data`、情境 `trader_sell`） |
| S1.10-05 | 鐵匠介面 | 5 | 截圖 | 已實作（WP5.6：`SmithPanel`——武器、防具、全部三個分頁，初始裝備不列，沒有選取時精煉停用，顯示目前與目標等級、成功率、礦石與碎銀（持有）、成功後的戰備值與基礎數值，成功／失敗的灰盒演出；情境 `smith_refine` 的 `01`～`04`、`hub_walk`） |
| S1.10-06 | 史官與成就 | 6 | 單元測試 + 截圖 | 已實作（WP6.1：`data/progression/achievements.json` 21 個成就、`Achievements`（`meta/skald/`：帳號的累積紀錄 `records`、進度、領取、舊存檔補登）、`SkaldPanel` 強化與成就兩個分頁、成就達成的通知 `AchievementToast`；`test_achievements` 11 項；情境 `skald_ui` 01～06） |
| S1.10-07、SX-12 | 寵物 | 6 | 單元測試 + 截圖 | 已實作（WP6.2：`data/pets.json` 4 隻、各 1 件配件與 1 種進化；`PetKeeper`（`meta/beastmaster/`：孵化、餵食、配件、進化、遠征後的親密度、效果）；取得是怪物掉寵物蛋（`PetEggs`，使用者審稿決定），結算孵化；馴獸師 `BeastmasterPanel`；遠征中 `PetCompanion` 跟隨、撲咬、雷擊、飛一圈，`PetView` 灰盒；數值類效果加進角色（`Arena.apply_pet`）；`test_pets` 15 項；情境 `pet_ui` 01～05、`pet_follow` 01～04） |
| SV-13 | 角色面板分頁與裝備比較 | 4、5 | 截圖 | 部分實作（WP4.5：`CharacterPanel`，主城 C 開啟；六個分頁，狀態頁 = Base／Job 等級與經驗、六項素質配點、16 項衍生數值（`CharacterSheet.derived`）與「目前 → 配點後」，其他分頁是佔位；`test_character_sheet`、情境 `character_panel`、`hub_walk` 的 `05`；遠征用角色的真實素質與 Base 等級（`Arena.apply_character`），配點後普攻 tooltip 的每擊傷害 118 → 142（`character_panel` 的 `01`、`06`））。WP5.3：裝備頁（8 個裝備欄、角色預覽、全身戰備值、主要數值、詳細資料、卸下與更換）、背包頁（部位篩選、階級／品質／戰備值排序、新取得標記、職業不符與別人穿著中的標示、與目前穿著的比較：升綠降紅與箭頭，雙手武器連盾牌一起比）、狀態頁的衍生數值含裝備；`test_gear_bag`（面板的穿脫流程）、情境 `equip_compare`（72 項檢查、9 張截圖；`06` 是最長的比較表，面板在畫面內）。WP5.4：卡片頁（收藏一覽：張數、鑲嵌中、效果；可鑲嵌的裝備：穿著中的在前、每個插槽一個按鈕，鑲嵌與免費卸除），裝備詳細資料多一行「卡片：…」，比較表算進裝備上的卡片；情境 `card_socket` 的 `01`～`05`。職業分頁在 WP5.7。WP6.2：寵物頁（`PetsPage`：擁有的寵物、點一下出戰、效果；情境 `pet_ui` 的 `05`、`character_panel` 的 `05`）。WP6A.13：面板固定 `PANEL_SIZE`（1840 × 1000），裝備、寵物、狀態、天賦頁包在 `ScrollContainer`；裝備頁改成部位分在預覽兩側 + 三格（已裝備與卡片插槽 `SocketStrip`、比較、此欄位可替換 `EquipCandidates`／`GearBag.candidates`），拿掉「更換 → 背包」與背包的「穿上」；飾品規則改成空欄優先、兩欄都有時換點選的那欄（`GearLoadout.target_slot`）。`test_equipment_page` 4 項（候選的篩選、飾品的比較對象與放哪一欄、裝備頁鑲卡與卸卡、兩職業六個分頁與八個部位的面板大小相同）、`test_gear_loadout` 的飾品規則、`test_gear_bag` 的面板流程；情境 `equip_compare` 94 項（點部位 → 候選 → 比較 → 裝備、鑲卡、長比較表時滾輪捲得動）、`character_panel` 54 項（六個分頁的面板位置與大小相同），兩個情境都用 `--scale=canvas_items` 跑過並看了 1600×900 的截圖（狀態、背包、裝備頁）；卡片、寵物、天賦頁的 1600×900 未看 |
| SX-13 | 設定選單 | 4、9 | 截圖 | 基本版已實作（WP4.2：主音量／音樂／音效、視窗模式、解析度、按鍵說明；存在帳號檔的 settings、啟動時套用；標題畫面與暫停選單共用。情境 `create_character` 的 `02`、`hud_full` 的 `04b`）；聲音實際的大小要等階段 8 有音效才能聽 |
| D-04 | 兩張地圖 | 3、6 | bot 模擬 | 部分實作：第一張地圖灰燼原野（`map_ashen_marches`：版面、8 種一般怪、4 頭目 + 災主、波次表；通過 `test_map_rules`，WP3.5）；第二張廢棄礦坑（`map_nidavellir_deeps`）WP6.3 完成版面：格子描述的通道、房間、死路、礦車軌道，通過 `test_map_rules`（相連的方塊算同一個障礙物）、流場在窄通道的卡住比例與轉角（`test_deeps_flow`）、情境 `deeps_layout`；WP6.4 補上 8 種一般怪、4 頭目 + 災主法夫尼爾之影、波次表，拿掉 `work_in_progress`（解鎖：戰備值 150 + 通關灰燼原野，`test_expedition`）；整合測試 `test_deeps_run` 頭目在 2:30／5:00／7:30／10:00、災主在 14:00 登場（最多晚 0.067 秒，室內放不下時下一步再試）、8 種都生過、鑽地與隱形都發生過、頭目不在岩壁裡；情境 `deeps_boss` 每隻每一招與兩階段的截圖、打死災主的「遠征成功」。bot 模擬（WP3.7）：`RunBot` 兩職業各 6 個種子 12 局中 11 局活著進入災主戰、8 局通關，Lv.5 70～79 秒、災主登場時多為 Lv.29～30（`test_bot_run`、`tools/bot_sweep.gd`、情境 `bot_run`；`docs/reports/phase-03-wp37.md`）。WP6.5 平衡矩陣：練過的角色（灰燼 Base 15／Job 15、礦坑 Base 25／Job 35）六流派 × 兩地圖 × 3 種滑桿 × 3 種子（`tools/balance_matrix.gd`、角色合法性 `test_balance_profiles`、`docs/reports/phase-06-balance.md`）；調整後預設難度六流派都打倒兩張地圖的災主（礦坑 5 局 2～4／5），高滑桿只有狂怒；`RunBot` 會躲落石與礦車（礦坑每局被砸 16～28 次 → 0～3.4 次，灰燼原野同種子逐項相同）。`test_bot_run` 改用範本角色（`sw_weapon`、`mg_fire`，種子 2）要求打倒災主，凍結快照重新產生；情境 `bot_run` 範本劍士打倒災主（截圖 07、08 看過，魔法師的視窗情境未跑） |
| D-09、SX-14 | 普攻單體、橫掃改為技能 | 3A | 單元測試 + 截圖 | 已實作（WP3A.1：揮砍 `melee_single` 只打一個目標、菁英優先、數量卡多打不同目標，`test_basic_attack`；橫掃 `sw_cleave` 的扇形判定與範圍詞條，`test_sw_skills`；情境 `sw_skills` 的揮砍一個數字、橫掃扇形內四隻各 96 的截圖，`combat_basic` 的單體檢查） |
| D-10 | 視線：瞬發技能與普攻打不到障礙物後的敵人 | 3A | 單元測試 + 截圖 | 已實作（WP3A.2：`ArenaMap.line_of_sight`／`sight_end`／`obstacle_within`、`Targeting` 的視線條件與 `visible_only`；`test_line_of_sight` 11 項：幾何、牆後只有一隻時普攻與技能都停在就緒、牆前遠的一般怪優先於牆後的菁英、多目標只打看得到的兩個、連鎖不跳過牆、長矛截在牆面、烈焰爆斬貼牆與空地對照、橫掃與火球爆炸、暴風雪例外、繞過牆端的每一下命中都看得到；情境 `skills_showcase` 的 `06_line_of_sight` 截圖） |
| D-11 | 怪物波（圍攻潮） | 3 | 整合測試 + 截圖 | 已驗證（WP3.5：整合測試 `test_run_director` 第一波 2:00、間隔 90 ± 15 秒、頭目前後 20 秒順延、預告 2 秒、7 波都在 1 秒內生滿（≥ 80%）、四個象限各 ≥ 15%、單獨發動時沒有一隻在畫面內、數量隨滑桿放大；情境 `wave_surround` 的預告（橫幅、邊緣閃紅）與包圍截圖；音效在階段 8） |
| D-12 | 怪群軟碰撞、攻擊距離、回收 | 3A | 整合測試（量測）+ 截圖 | 軟碰撞與攻擊距離已實作（WP3A.3：`test_crowd_pressure` 4 項——同時攻擊的怪 10／50／200 隻 = 10.0／21.2／21.4、外緣半徑 6.8、核心距離 0.95 倍、死亡時間劍士 8.0／魔法師 2.3 秒、5 隻標準怪 2.8%／秒、長牆 30／60 秒過牆 77／97 隻；`test_crowd_collision` 6 項；`horde_200` 的 `04_surrounded` 截圖；報告 `phase-03a-crowd.md`）。回收、生成位置、牆邊成本已實作（WP3A.4：`test_enemy_recycle` 11 項——走不到／太遠／停住（追不上逃跑的玩家）的畫面外怪被搬到合格位置、畫面內與正常前進的不搬、被甩在後面正在走回來的不搬、菁英不搬、停用時不搬、每步上限、移除時紀錄跟著搬；`test_enemy_spawner` 一萬次抽樣全部走得到；`test_flow_field` 的距離圖與牆邊成本；`test_crowd_pressure` 長牆過牆 90% 3 個種子平均 30.1 秒（WP3A.3 為 44.5）；`test_crowd_stuck`：卡住比例平均 0.0%、場上滿時離玩家超過 45 的怪最多 0.0%（改動前 78%）；`test_map_rules`；`horde_200` 的 `03` 截圖） |
| SV-14 | 磁鐵拾取物 | 3 | 單元測試 + 截圖 | 已驗證（WP3.2：`test_chest_flow`、情境 `chest_ui` 的 06_magnet） |
| D-13、S1.6-01（修訂） | 寶箱由菁英掉落、可同時多個 | 3B | 單元測試 + 截圖 | 已驗證（WP3B.4：`test_elite_chests`、`test_run_loot`、情境 `chest_ui`；菁英的出現是暫用計時，事件連動與正式倍率在 WP3.5，小地圖標記在 WP3.6）；WP3.5：菁英改由生成導演依波次表計時（`test_spawn_director`、`test_run_director`：750 秒照表 17 隻，在 14～21 的範圍內）；事件「菁英小隊」一次 3～5 隻、「定點防守」成功掉寶箱（`test_run_director`）；事件滑桿縮短間隔。小地圖標記仍在 WP3.6 |
| D-14 | 冷卻縮減點數上限 25%（2026-11-27 作廢：冷卻卡併入急速） | 3B、6B | 單元測試（測試向量） | 作廢已實作（WP6B.4：現行資料 `card_points: haste_pool`，`test_skill_scales` 技能、天賦、普攻間隔、卡片預覽、tooltip；凍結快照仍是舊規則）。舊規則已實作（WP3B.1：`test_formulas_stats` 五組測試向量與「0～10000 點單調、邊際遞減、永遠 > 75%」；普攻間隔 `test_level_up_draft`；tooltip `test_cooldown_text`、`test_damage_report`） |
| D-15、SX-15 | 一般神祇 6 位 | 3B | 單元測試 + 抽樣 + 截圖 | 已實作（WP3B.3：`test_god_blessings` 14 項——資料（6 位、各兩個詞條、數值範圍）、12 個詞條 × 最低與最高品質的精確數值、衍生數值照公式改變、物理／魔法傷害只影響對應 `scaling`、重複拿相加、職業過濾與權重、只抽一張一萬次的比例（每位 1／33 ± 1%、兩個詞條各半）、不佔道具欄且和轉化神祇並存、同一組同一位只出一張、選卡生效、重抽卡片 2000 次、重抽全部／專注／放逐、卡片與 HUD 文字；三個探針各自讓對應的測試失敗；情境 `blessings_ui` 52 項與 5 張截圖）。HUD 圖示列的正式位置在 WP3.6 |
| D-09（修訂）、SX-14（修訂）、SX-16 | 魔力彈同目標扇形追蹤；橫掃與貫穿魔彈為普攻被動 | 3B、5 | 單元測試 + 截圖 | 機制已實作（WP3B.2：`test_magic_missile` 10 項——基礎 1 發、兩發 ±12° 鎖定同一隻、間隔與 90° 上限、先直飛再轉向、各種距離 4 發全中、橫移目標全中、目標死後不轉向；`test_basic_passives` 10 項——預設關閉、橫掃 0～3 級的精確傷害、背後與射程外不受傷、數量卡不重複、維達只算主目標、貫穿魔彈 0～3 級與上限 75%、必定貫穿時穿過一排；牆後不受波及在 `test_line_of_sight`；資料檢查 `test_data_schema.test_passives`；情境 `sw_skills/02_passive_cleave`、`mg_skills/13～15` 的截圖）。主動技能橫掃已移除。橫掃的天賦節點已實作（WP5.7：狂怒第 2 列、3 級；迴旋刃舞變整圈，`test_talent_battle.test_cleave_and_blade_dance`）；貫穿魔彈的節點已實作（WP5.8：奧術第 2 列、3 級，前置魔力共鳴；秘法洪流讓貫穿後的傷害累加，`test_talent_mage.test_pierce_passive`、`test_arcane_torrent`） |
| S1.6-08（補充）、S1.5-04（補充） | 重抽可得相同詞條；火矢、冰矢可抽貫穿 | 3B | 抽樣測試 + 截圖 | 強化卡與貫穿已實作（WP3B.1：`test_draft_privileges` 重抽 2000 次、`test_mg_skills` 貫穿直線／牆後／不在線上；截圖 `mg_skills`）；一般神祇卡的重抽已實作（WP3B.3：`test_god_blessings` 重抽 2000 次都是同一位、原詞條約一半；截圖 `blessings_ui/04_after_reroll`） |
| 03-formulas 第 11 節 | 本局經驗曲線校正（預設約 1:10 Lv.5、災主時約 Lv.30；×3 約 1:10 Lv.10） | 3 | bot 模擬 | 預設難度已驗證（WP3.7：`test_bot_run` 兩職業 Lv.5 在 50～100 秒、災主登場時 Lv.26～34，實測 70.8／73.5 秒、Lv.29）；×3 未達標（Lv.10 約 98～131 秒，待審稿第 29 項） |
| D-06（修訂）、D-08（修訂）、D-16 | 髮型各 4 種；資產來源與授權、預算 | 7、8 | 文件 + 授權表 | 文件已改（2026-11-14；2026-11-28 D-08 補修訂、Tripo 預算重算【提案】，`05-art-direction.md` 第 4 節）；實作在階段 7、8 |
| D-17 | 玩家外觀模組化（男女基底 + 可混搭的上衣、下衣）；怪物一體成形或現成模型 | 7 | 截圖（`character_gallery`） | 文件已改（2026-11-15：`08-asset-pipeline.md`、提示詞；同日補充基底只穿內衣褲、披肩欄改下衣欄；再補充髮型與服裝的參考圖只畫部件本身、先做女性、避免穿模的規則 `08-asset-pipeline.md` 4.4）；實作在階段 7，做法在 WP7.6（P1 首筆閘門）驗證。2026-11-28：鞋子獨立的三件切法統一到 `05`、`02`（D-19） |
| D-19 | 3D 資產六條管線、首筆閘門與 `LOCKED`、面數與層級／陰影／光源預算、AGY 協作、Tripo 路線與預算 | 7 | 文件 + 每一類首筆的五合一驗收包 + 效能（第 3 節監看指標） | 文件已改（2026-11-28：`phase-07-art-3d.md`、`05-art-direction.md`、`08-asset-pipeline.md`、`10-agy-props-addendum.md`、`04-architecture.md` 5.5）；實作在 WP7.0～7.13；路線、預算、面數表是【提案】 |
| （規範）原創性界線、顯示文字走翻譯表、檔案規範 | 禁用名稱、翻譯鍵與寫死的中文、BOM、`.gdignore`、授權登記、snake_case 檔名 | 6A | 閘門測試 | 已實作（WP6A.1：`tests/gates/` 的 `test_gate_names`、`test_gate_strings`、`test_gate_files`，各有自我測試；手動放入含禁用名稱的檔案時 `check.ps1` 回傳 1） |
| （規範）註解與交接檔 | 程式註解不寫估算、量測數字、工作包編號；STATUS ≤ 12 KB | 6A | 閘門測試 | 已實作（WP6A.2：`test_gate_comments`（字串裡的 # 不算，單獨的「約」不禁）、`test_gate_status`，各有自我測試；清理前後去掉註解的程式逐字相同） |
| （規範）資料檔與名稱 | 資料依類別分檔、合併規則、名稱以資料檔為準；README 說明每類資料在哪裡改 | 6A | 單元測試 + 閘門測試 + 傾印比對 | 已實作（WP6A.3：`core/data/data_loader.gd`（同目錄合併、平衡區段與 ID 重複報錯，`test_data_loader`）、`GameData.load_from`、`tools/sync_strings.gd` 與 `test_gate_strings` 的名稱一致檢查、根目錄與 `data/` 的 README；搬移前後 `GameData` 全部欄位傾印比對相同。順手修正：品質機率合成 `balance.quality`、被動的分支名改成天賦的 ID、刪掉沒有定義的 `targets` 標籤詞條） |
| （規範）測試與資料脫鉤 | 使用者改資料數值時測試不變紅；平衡的變化看報告 | 6A | 擾動實驗 + 單元／整合測試 | 已實作（WP6A.4：凍結快照 `tests/fixtures/data_baseline/`（`tools/freeze_baseline.gd`）與基底 `tests/fixtures/baseline_test.gd`，整合測試 7 檔與用現行數值驗證機制的單元測試 32 檔在快照上跑，檢查現行資料完整性的測試呼叫 `use_live_data()`；資料閘門的寫死數值改成範圍。驗證：一次改約 80 個資料數值（含道具欄 6、野豬 HP ×2）全部 818 個測試通過、整合測試數字不變；把本局升級所需經驗減半，`test_bot_run` 失敗。平衡報告 `tools/balance_report.gd` → `docs/reports/balance-latest.md`） |
| （規範）素質算式在資料檔 | 素質換算的算式寫在資料檔，改了就生效；寫錯有閘門 | 6A | 單元測試 + 閘門 + 截圖 | 已實作（WP6A.5：`data/stats/attributes.json` 的 `point_cost`、`points_per_level` 與 13 條角色數值算式，`core/stats/formula_set.gd` 解析一次並快取，`CharacterStats` 依 `StatBlock.version` 快取算出的值；承傷、冷卻曲線、本局等級的係數搬到 `cooldown_curve`、`damage_taken`、`run_level`。閘門 `tests/gates/test_gate_formulas.gd`（能解析、只用已知輸入名、有限的數字、範圍合理，並自我檢查六種寫錯的算式）。驗證：改寫前後 1044 個衍生數值逐位元相同、整合測試數字不變；`character_panel` 截圖逐像素相同、`levelup_ui` 的卡片與 tooltip 區域相同（背景光照不同）；魔法師的 STR 每點 ATK 從 1 改成 4，狀態頁 ATK 22 → 25） |
| （規範）怪物技能模組化 | 在怪物的技能欄寫上技能就生效；一般怪也能用頭目的招；寫錯是載入錯誤 | 6A | 單元測試 + 逐位元探針 + 情境 + 壓力測試 | 已實作（WP6A.6：技能庫 `data/monsters/abilities.json`（移動 4、技能 9、特性 2），`core/data/monster_abilities.gd` 載入時展開 id／中文名／參數覆寫並回報錯誤，`game/enemies/enemy_abilities.gd`（每種怪的移動方式與最多 4 格技能、每隻怪的階段與冷卻），`game/enemies/monster_cast.gd`（頭目與一般怪共用的預警招式），`BossController` 讀 `skills`；同時預備的一般怪招式上限 `enemies.cast_limit`。測試 `test_mob_skills`、`test_data_loader`、`test_data_schema`。驗證：改動前後探針 3325 行逐位元相同、整合測試輸出相同、`boss_fight` 36 項全過；`stress_600` 預設 4 次全過，`--mob-skills=on` 最終版 4 次 2 過 2 不過（最低 54.4／45.8／43.2／28.4），見 `docs/reports/phase-06a-data.md`） |
| SX-18 | 試煉場 | 6A | 單元測試 + 情境 + 截圖 | 已實作（WP6A.7：`test_proving_grounds` 15 項——地圖標記與全部怪物含菁英、關掉選卡／掉落／烤肉／魂晶／自動生成與回收、沒有緩和期減速、受傷紀錄（來源、單次最大、每秒、重設）、測試無敵下被頭目與怪群圍毆一分鐘不結束且 HP 從不歸零、關掉就會死、災主被打倒不通關、打怪不給經驗不掉落、木樁不走不打不放招、清除全部、單一技能與普攻開關、任選神祇與換掉、等級、統領清單最後一項（不影響預設選擇、不能調難度）、有角色時結算不改角色檔與帳號檔（成就只在 `Session.settle_expedition` 判定，試煉場不呼叫）、有角色時換成魔法師（用職業的初始裝備，攻擊力不是 0）、陣亡後結算畫面有返回號角堡；情境 `proving_grounds` 29 項與 3 張截圖）。1600×900 正常遊玩的版面、實際操作的手感未驗證 |
| SX-19、D-13 修訂 | 怪物傷害隨時間成長、菁英一批多隻與經驗 ×8、災主戰（清場、同時 30 隻、多為菁英、事件停止、菁英改掉碎銀） | 6A | 單元測試 + 情境 + 平衡報告 | 已實作（WP6A.8：`EnemyManager.damage_scales`（接觸、射箭、一般怪招式）、`SpawnDirector`（`damage_scale`、`elite_count`）、`EliteRoster`（`xp_multiplier`）、`CalamityPhase`；`test_monster_growth` 7 項、情境 `calamity_phase` 8 項與 2 張截圖。平衡：新角色的 bot 撐不到災主、Base Lv.15 的 bot 劍士 3／3、魔法師 1／3 打倒災主，凍結快照未重定（STATUS 待審稿第 48 項）） |
| SX-20 | 頭目依距離選招、兩階段、連招、追蹤、貼身一律命中；元素與玩家異常狀態（緩速、持續傷害、定身） | 6A | 單元測試 + 資料閘門 + 情境 + 截圖 | 已實作（WP6A.10 框架：`BossController`（距離與自己的冷卻、平滑加權輪替、召喚物滿了不召喚、階段與橫幅、連招）、`MonsterCast`（`track`、貼身範圍、彈幕與齊射的貼身補一下）、`PlayerStatuses`、`elements.json`、增益列的紅框狀態與元素色預警；`test_boss_ai` 11 項（距離、預設順序與時間、權重與冷卻、召喚、階段、三連衝撞重新瞄準、追蹤鎖定、六種招貼身剛好一下、狀態計時與刷新、元素命中與 HUD、投射物的元素與關掉受傷時照樣倒數）、資料閘門 `test_boss_skill_tables_cover_close_range`、情境 `boss_ai` 14 項與 4 張截圖。WP6A.11 五隻頭目：`MonsterCast` 的環形重擊、落石、毒池、重擊留毒池、閃離、多波彈幕，`HazardField` 的環與持續範圍，召喚上限依種類；`test_boss_moves` 8 項；情境 `boss_fight` 61 項、每隻兩段各一張截圖（元素色、連招、環、毒池）。連招、追蹤、貼身與新招式在實際遊玩的手感未驗證） |
| SX-21 | 魔法師頭上的施法條：正在詠唱的技能一個一條、照技能欄順序、瞬發與二重詠唱的第二次不顯示；職業資料 `cast_bars` | 6A | 單元測試 + 情境 + 截圖 + 效能 | 已實作（WP6A.12：`SkillCaster.cast_progress`、`CastBarHud`（2D 控制項、鏡頭投影定位）、職業資料 `cast_bars`；`test_cast_bars` 5 項（進度從 0 到放出、瞬發不顯示、順序、排列、職業開關）、資料閘門檢查 `cast_bars`；情境 `mage_cast_bars` 32 項與 2 張截圖（同時 4 條、放完消失、劍士沒有）；`stress_600 --skills=on` 前後各兩次沒有退步（`docs/reports/phase-06a-data.md`）。正常遊玩 1600×900 的大小與可讀性未驗證） |
| SX-22 | 地圖危險：礦坑的死路與軌道網、靈異礦車與落石（扣玩家最大 HP 20%、一般怪與菁英 30%、頭目免疫）；灰燼原野的灰燼風暴 | 6A | 單元測試 + 情境 + 截圖 + 效能 | 礦坑已實作（WP6A.16：`RailNetwork`、`GhostCarts`、`Rockfall`、`MapHazards`、`GhostCartView`、`Formulas.max_hp_percent_damage`；`test_map_hazards` 11 項（出口與岔路、不離軌與不回頭、命中與 1 秒冷卻、百分比不吃迴避與護甲、護盾與無敵、頭目與災主免疫、擊殺算玩家、落石的間隔與預警與躲避、礦坑的軌道網、公式向量）、`test_map_rules` 每張地圖的門檻、資料閘門檢查 `rules` 與 `hazards`、`test_deeps_flow` 改讀現行版面；情境 `deeps_hazards` 19 項與 2 張截圖（1600×900 看過）、`deeps_layout` 重跑。**`stress_600 --map=deeps` 最低 FPS 41～42 沒過門檻 45**：地圖危險開關前後相同，是新版面怪群較密（`docs/reports/phase-06a-data.md`），列入待審稿。灰燼風暴已實作（WP6A.17：`AshStorm`、`AshStormView`；`test_ash_storm` 5 項（3:00、5:20、7:50、10:20 開始與前 3 秒預告、每次 20 秒、災主登場後停用、正在颳時災主登場就停、只有玩家變慢且不扣血、漸變）、資料閘門檢查 `ash_storm`；情境 `ash_storm` 18 項與 4 張截圖（風暴前、預告橫幅、風暴中的怪與紅色預警圈、結束後回到原本的天氣），1600×900 看過；`stress_600 --map=ashen --storm=on` 與不開風暴相同）） |
| SX-24 | 廢棄礦坑的怪物與新特性：堅甲、鑽地、隱形、餘燼 | 6 | 單元測試 + 整合測試 + 情境 + 截圖 | 已實作（WP6.4：`test_deeps_abilities` 6 項（特性展開、堅甲扣一半、鑽地的地下 2 倍速與鑽出距離與停留時間、隱形的現身距離與最長時間、地下與隱形中不攻擊、餘燼的火與受傷統計）、`test_deeps_run`；情境 `deeps_boss/00_mobs`（8 種一般怪、餘燼的火、地下的土堆、隱形的輪廓；岩甲蟲 20 點只扣 10、蠕蟲與屍鬼打不到），1600×900 看過；數值【提案】，平衡在 WP6.5） |
| SX-23 | 素質重置：六項素質回到初始值、返還花掉的素質點，花費 = 返還的素質點 × `reset_silver_per_point`（2）碎銀；碎銀不夠、都在初始值、還有沒確定的配點時不能按並寫出原因 | 6A | 單元測試 + 情境 + 截圖 | 已實作（WP6A.14：`AttributeReset`、`AttributeResetDialog`；`test_attribute_reset` 5 項（返還與花費的測試向量、扣碎銀與加回點數、拒絕時不改、返還的點數配得回原本的素質、原因有翻譯）、`test_character_sheet.test_panel_attribute_reset`、資料閘門檢查 `reset_silver_per_point`；情境 `character_panel/07～09`（碎銀不夠的紅字、確認視窗的返還與花費、重置後全部回到 1），1600×900 看過） |
| S1.1-02、S1.6-02、SV-04、S1.5-05～06、D-09、SX-07、SX-14、SX-15、SX-17 修訂 | 玩家構築：橫掃 40°、道具欄 4 格、數量卡不設上限（品質另給傷害）、吸血只算實際打掉的血、一局只能一位神祇、新技能卡有品質 | 6A | 單元測試 + 情境 + 截圖 + 平衡報告 | 已實作（WP6A.9：`test_player_build` 10 項——數量卡一萬次抽樣沒有上限、+20 張魔力彈仍在 90° 內、數量卡品質傷害、新技能卡擲品質、傷害／持續時間／增益三種品質加成、`quality_stat` 的預設、卡片與 tooltip 文字、嗜血連斬吸血不含溢出；`test_damage_pipeline.test_lifesteal_ignores_overkill`；`test_god_pool.test_one_god_across_kinds` 與 `test_god_blessings` 改寫（轉化與一般神祇共用一個位置、變換神祇時整個拿掉）；`test_line_of_sight` 的橫掃改成 40° 並加空地對照；資料閘門檢查 `quality_stat` 與品質表。情境 `levelup_ui`、`chest_ui`、`blessings_ui`（變換成另一位一般神祇）、`sw_skills`（40° 扇形內 3 隻受傷，扇形外、射程外、背後 4 隻不受傷）、`gods_showcase`、`privileges_ui`、`hud_full`、`proving_grounds` 通過；看過的截圖：`levelup_ui` 01、02（新技能卡的品質加成寫在品質那一行）、`chest_ui` 05（道具 4／4）、`blessings_ui` 03、05、`privileges_ui` 04、`gods_showcase` 01、`sw_skills` 02（`hud_full`、`proving_grounds` 的截圖未看）；數量卡帶品質傷害的卡面只有單元測試；`stress_600 --skills=on --extra-count=10` 投射物最多 225／256、沒有丟棄。平衡見 `docs/reports/phase-06a-balance.md`） |
| D-18 | 階段 6B 插在 WP7.0 前、玩法凍結點延到 6B 結束 | 6B | 文件 | 已實作（WP6B.0：`phase-06b-balance-engine.md`、`00-master-plan.md` 第 5 節） |
| SX-25 | 收益遞減曲線與硬上限表（`curves.json`）：範圍 soft cap、射程與移速雙曲、DEF 80、迴避 50%、吸血每秒 3%、卡片數量上限、貫穿 8 隻 | 6B | 單元測試（錨點）+ 資料閘門 + 截圖 | 部分：WP6B.1 已實作 `data/stats/curves.json`（舊語意）、`Curves`、`StatCaps`、規格值閘門（`test_curves`、`test_gate_formulas`、`test_gate_schema`）；WP6B.3 已切換 DEF 常數 80、迴避上限 50%、承傷四捨五入、吸血每秒 3%（`HealBudget`；`test_defense_rules`、`test_damage_pipeline`）；WP6B.4 已切換範圍 soft cap(0.7, 2.0)、射程與移速 hyperbolic(2.0)、冷卻卡併入急速，來源曲線 `by_source`（card、talent、run_item）可用（`ScaleCurves`；`test_skill_scales` 錨點、69／70／71% 邊際、負值不壓縮；截圖 `hud_stats/02_tooltip`（急速合計、射程曲線前後），`sw_skills`、`mg_skills`、`skills_showcase` 抽看範圍技能的畫面）；數量與貫穿上限在 6B.6 |
| SX-26 | 素質有效點數（配點與加成分開、收益遞減機制，預設不遞減） | 6B | 單元測試 + 截圖 | 已實作（WP6B.3）：`EffectiveAttributes`，算式讀有效點數，現行資料 `linear`（`test_defense_rules`）；角色面板「有效 n」（情境 `character_panel --attr-curve=soft_cap` 的 `09_effective_soft_cap`；預設資料沒有多出文字） |
| SX-27 | 品質權重、指數發現率、強化倍率與傳說 dual、武器品質倍率、頭目排除低品質 | 6B | 單元測試（錨點、大量抽樣）+ 截圖 | 已實作（WP6B.5）：`QualityModel`（升級卡、寶箱卡、裝備共用）、`Formulas.quality_weights_exponential`、`GearItem.quality_power`；`test_quality_rules` 13 項（+100% 錨點 36.26／24.70／19.35／14.62／5.06%、0／負值／NaN、shift 不變、卡池抽樣、頭目 1000 次 0 普通（exclude、clamp）、exclude 與 clamp 的分布差、退回 clamp、裝備掉落、倍率與 dual 的數值、三種傳說模式、武器倍率在角色數值與裝備頁文字一致、現行資料）；情境 `levelup_ui/02b_legendary`（三張傳說強化卡：效果行是合計 +35%／+21，品質行下一行寫「史詩 +20% + 稀有 +15%」）、`02_upgrades`（優良範圍 +12.5%）、`equip_compare/03`（史詩雙手巨劍 ATK 48，比較 35 → 48.3）、`smith_refine/02`（防具，不受影響）；數量卡的整數 dual 在 WP6B.6 |
| SX-28 | 技能的顯性欄位與「物理／吃 ATK」標示 | 6B | 資料閘門 + 截圖 | 部分：22 個技能的五個欄位與跨欄位閘門已實作（WP6B.1，`test_gate_schema`）；介面標示在 WP6B.7 |
| SX-29 | 投射物技能的「目標」詞條（必定穿透） | 6B | 單元測試 + 截圖 | 已實作（WP6B.6）：`SkillInstance.count` 對 `behavior: projectile` 不算目標、`ProjectileBehavior.sure_pierces`、`ProjectileManager` 的必定穿透與 `pierce_limit`；`test_count_cards`（劍氣斬目標不加發數、tooltip「必定穿透 n 隻」、火球每穿一隻都爆炸、英靈彈穿過追蹤目標後直飛）；情境 `mg_skills/16_mg_fire_ball_targets`（看過截圖：穿過第一隻、兩處爆炸、第三隻沒受傷）。手感列入試玩 |
| SX-30～31 | 雙效神祇；限時藥水 | 6B | 單元測試 + 截圖 | 部分：資料格式（三位 `kind: "fortune"` 神祇、`economy/potions.json`、schema）與載入已完成（WP6B.2，`test_gods.test_fortune_gods_are_recognized_but_never_drawn` 寶箱 2000 次不出現）；效果、掉落 WP6B.8 |
| SX-32 | 怪物等級與結算的經驗等級差 | 6B | 單元測試 + 整合測試 + 截圖 | 部分：怪物 `level` 已填（WP6B.2，資料而已）；經驗等級差 WP6B.8 |
| SX-33 | 調參工作台與調參指南 | 6B | node 一致性測試 + 瀏覽器截圖 + 手動 | 未開始（WP6B.10、6B.11） |
| D-09、D-14、S1.5-04～07、SX-06、S1.7-01、S1.7-05、S1.7-09～10、S1.9-04 的 2026-11-27 修訂 | 數量卡上限與分類、冷卻卡併入急速、新技能優先、近戰／遠程依武器、迴避 50% 與承傷取整、武器品質倍率 | 6B | 單元測試 + 截圖 | 部分：S1.7-01、S1.7-05（近戰／遠程依武器類別 `weapon_classes.attack_type`）已實作（WP6B.1，`test_gate_schema`、整合測試數字不變）；S1.5-04 的詞條表（數量拆成 `projectiles`／`targets`／`pulses`，技能 `affix_pool`、天賦、`tags`、`RunBot`）已實作（WP6B.2，舊語意：三個加總、整合測試數字與平衡報告不變，`test_draft_pool`、`test_player_build`、`test_level_up_draft`）；S1.7-09～10（迴避上限 50%、承傷四捨五入、DEF 常數 80）已實作（WP6B.3，`test_defense_rules`、`test_damage_pipeline`）；D-14 作廢（冷卻卡併入急速）已實作（WP6B.4，`test_skill_scales`）；S1.9-04（武器品質倍率）已實作（WP6B.5，`test_quality_rules`、`test_gear_bag.test_compare_rows`、情境 `equip_compare`）；D-09、S1.5-04～07 的數量卡上限 3／4／4、+投射物永遠普通 +1、整數依品質（傳說 dual）、每發最多穿 8 隻已實作（WP6B.6，`test_count_cards` 13 項：抽樣不超過上限、夾值、dual、必定穿透、8 隻上限（投射物與火矢直線）、英靈彈穿過後直飛；情境 `levelup_ui/02c_count_cards`、`mg_skills/16_mg_fire_ball_targets` 看過截圖）；SX-06 在 WP6B.7 |
| S1.10-08～10 | 織髮匠、智者、世界樹之根 | v1.1 | — | 延後 |
