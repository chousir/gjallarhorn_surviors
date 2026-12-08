# 階段 6J：地圖 1～2 怪物換血與世界觀融合

> 2026-12-05 建立（D-25）。來源：使用者新增的 `story.md`（劇情與地圖企劃）、`monster.md`（技能模組與圖鑑），以及同日的整合要求與兩題問答（`docs/archive/response-2026-12-05.md`）。範圍只有現有兩張正式地圖、兩職業、主城 5 位 NPC。
> 插在 WP6H.4 與 WP6H.5 之間，讓 6H.5～6H.7 直接替新頭目設計連續技、重訂 HP、重凍快照，不必先做舊怪再重做。玩法凍結點仍是「6I 結束」。
> 標記同 `phase-06d-review-fixes.md`（【使用者】【解讀】【提案】【待決定】）。

> **2026-12-08（D-27）**：
> - WP6J.5 的號角與火盆由 WP6O.2～6O.3 取代：舊參數與舊測試刪除。
> - 怪物的移速與體型由 WP6O.1 修改（M-45）。
> - 灰泥爬行者加上死亡泥坑（M-48）。

## 前置條件

- WP6H.1～6H.4 做完：公平性閘門、連續技、階段門檻、對戰 bot。
- 讀：
  - `story.md`：地圖 1～2、動態事件。
  - `monster.md`：第一、二節（技能模組、骨架原型）與地圖 1～2 的名單。
  - `01-spec.md`：SX-19、SX-20、SX-22、SX-24、SX-40。
  - `03-formulas.md`：事件那一節（定點防守）。
  - `data/README.md`：怪物技能庫。
  - `docs/reports/boss-duel.md`。

## 1. 使用者的要求與對應

| 要求 | 處理 |
| --- | --- |
| 怪物全面換成 `monster.md` 地圖 1～2 的 22 隻新名單與新 ID | 第 3 節的 ID 表；WP6J.2、6J.3 |
| 換血與輕量機制插在 6H.5 之前；招式與連續技好的就沿用，改 `monster.md` | 本階段的位置；第 3 節的「前身」與招式欄 |
| 礦坑災主改名「赤鐵鍛造主・德瓦林執念」；地圖顯示名改「灰燼邊疆」「尼達維勒深淵」 | WP6J.3、6J.7 |
| 四項怪物輕量機制：火痕、放霧、加開礦車、水坑提速與霧中隱形提速 | WP6J.1 |
| 高風險機制（A04、R04、S01、M04）先用現有招式近似 | 第 3 節的招式欄；`backlog-v1.1.md` |
| 職業、神祇、成就文案；遠征簡介；三位 NPC 的進度台詞 | WP6J.6、6J.7 |
| 號角低鳴（升級定點防守）、536 火山黑日、熔角銘文殘碑 | WP6J.5、6J.6 |
| 密米爾的獻眼賭約：「不用評估，但延到後面再說」 | `backlog-v1.1.md` |
| 地形：灰燼純開闊、沒有懸崖；礦坑加回高台鍛爐區、不做熔岩溝 | `phase-06i-terrain-maps.md` 的 WP6I.15、6I.17 |
| 階段 7 備註新名單與場景物件 | `phase-07-art-3d.md` 的修訂紀錄 |
| 卡片照怪物調整；掉落裝備先預設幾樣（問答：**只改名稱**） | 卡片在 WP6J.2、6J.3；裝備名稱在 WP6J.7 |
| dvergr 的譯名（問答：**統一「侏儒」**） | 新怪叫「狂化侏儒礦工」；`story.md`、`monster.md` 在規劃 commit 已改 |
| 火屬性比例高，6H.7 觀察相剋對六流派的影響，只記錄 | `phase-06h-boss-challenge.md` 的 WP6H.7 |
| 新欄位補 `docs/schema/`，重產 `BALANCE_GUIDE.md`、`wb_data.js`，每包 `check.ps1` 全綠 | 各工作包；第 6 節 |

## 2. 現況（已查證，2026-12-05）

- **怪物**：兩張圖各 8 種一般怪、4 隻頭目、1 隻災主，卡片共 26 張。
  - 頭目 HP 在 WP6H.4 依擊殺時間重訂。
  - 災主 HP 是暫定值。
  - `test_boss_duel` 的 `KNOWN_GAPS` 有 5 項。
- **引擎沒有寫死怪物 ID**。ID 只出現在資料、翻譯表、測試、情境、文件與產生的檔。
- **測試讀兩種資料**：
  - **讀凍結快照的測試**：機制與平衡（`tests/fixtures/data_baseline/`）。在下次重凍以前，快照裡的舊怪都還在。
  - **讀即時資料的測試**：資料閘門、`test_boss_duel`、逐項呼叫 `use_live_data()` 的測試、所有情境。這些在換血當包就要改。
- **衝撞**（`line_charge`，`game/enemies/monster_cast.gd`）只是預警長條加上移動指令，沒有路徑留火。
  - 重擊留池走 `_make_pool`：設 `persist`、`tick`、`tick_damage`。
- **霧**（`game/arena/fog_patches.gd`）：
  - `add_patch(center, size, start, end)` 只是加一筆。
  - 霧的顯示與藏怪都不看 `halted`；`halt()` 只停自動出霧，並讓當時的霧淡出。
  - 只有灰燼有霧。頭目永遠不會被霧藏住。
- **礦車**（`game/arena/ghost_carts.gd`）：
  - `place(count(), cell, heading)` 可以加一台，但沒有到期、也沒有移除。
  - `GhostCartView` 只在 `setup` 建車身，後加的車看不到。
  - 只有礦坑有礦車。
- **水坑**：`Puddles.contains(point)`，只讓玩家減速。
- **頭目 AI**（`game/enemies/boss_controller.gd`）：
  - `can_use` 與 `_start_step` 用 `_summons_full` 跳過召喚物已滿的招；連續技裡這種步直接算出完。
  - 不認得的招，`BossFairness.evaluate` 回空字典（召喚有測試釘住）。
- **對戰 bot**（`game/bot/boss_duel.gd:96-99、268`）：單挑時把 `battle.map_hazards` 設成 null，單挑完放回，接著玩到下一隻。
- **定點防守**（`game/enemies/event_director.gd`、`03-formulas.md` 事件一節）：
  - 4:35 起每 150 ± 30 秒，在玩家 9～13 公尺外標半徑 4 的圈。
  - 40 秒內在圈內累計 12 秒就成功，獎勵是寶箱。
  - 離圈只暫停進度。
  - 三種事件之間至少隔 12 秒（`MIN_GAP` 寫死）。
  - `RunBot` 會走進圈（`run_bot.gd:251-255`）。
- **控場**：`EnemyStatuses.apply_knockback`、`apply_stun` 都有；`heavy`（含全部頭目）不吃擊退。
- **材質**：預警與投射物是無光照材質（`threat_view.gd:263`、`projectile_view.gd:29`）。
- **帳號檔第 2 版**：
  - `records` 是整數表，新 key 讀檔時補上、不需要遷移。
  - 裝備實例（含鑲著的卡）都在 `gear_storage`。
  - 資料裡沒有的卡只是被略過，不會刪。
  - 已領的成就會把點數加進 `saga_points`。
  - 結算時陣亡、放棄、通關都會存檔。
- **主城面板**（`ui/hub/*_panel.gd`）都在 `_ready` 用程式建。標題列下面就是放一行台詞的位置。
- **schema**：怪物檔、地圖檔、遠征檔、`hub.json`、技能庫都沒有 schema；`director.json` 有 schema，但 `events` 是空的 `properties`。

## 3. 22 隻新怪【提案】

### 原則

- **沿用 ID**：同種、同定位的舊怪沿用 ID，共 4 隻：`mob_draugr`、`mob_raven`、`mob_dvergr_miner`、`mini_forge_warden`。其餘 18 隻用新 ID。
- **前綴**照 `02-naming.md`。中英文名都比對過 `forbidden_names.txt`、現有 ID、NPC 與神祇名，沒有衝突。
- **灰燼屍鬼沿用 `mob_draugr`**：
  - 參考圖 `mob_draugr_sheet_v1.jpg` 就是灰膚、鏽鎖甲的屍鬼，`tripo_raw` 的試作也接得上。
  - 改成 `mob_ash_draugr` 只會多改一輪測試、卡片與存檔。
- **前身**：每隻新怪接一隻舊怪，同一張地圖；頭目與災主照時段接。前身決定四件事：
  1. 數值起點：HP、等級、XP、接觸傷害、體型、生成權重。
     - 舊頭目的 HP 是照該時段的擊殺時間校的，所以新頭目跟著時段接。
     - 6H.5／6H.6 再用對戰 bot 重訂。
  2. 卡片：新卡沿用前身的卡（部位、效果），所以鑲著的卡效果大致不變。
  3. 寵物蛋的來源。
  4. 存檔遷移的對照表（WP6J.4）。
- **沒有後繼的 4 隻舊一般怪**（荒原野豬、枯木樹精；礦坑蝙蝠、幽影屍鬼）：
  - 生成權重併給同時段的灰燼屍鬼或狂化侏儒礦工，每段總權重不變。
  - 卡片效果拿掉：力量 3、擊殺回復 0.5、敏捷 3＋迴避 2%、移速 4%。
  - 存檔裡的這 4 種卡換成灰燼屍鬼卡或狂化侏儒礦工卡。
- **招式欄**：`monster.md` 的模組換成現有招式。「近似」表示用既有招式代替。實作後的版本寫回 `monster.md`。

### 灰燼邊疆 `map_ashen_marches`

| 階級／時段 | 名稱 | ID | 屬性／種族 | 前身 | 招式 |
| --- | --- | --- | --- | --- | --- |
| 一般 | 灰燼屍鬼 | `mob_draugr`（沿用） | 無／惡魔 | 屍鬼遊卒（＋樹精的權重） | 接觸；`swarm` 成群 |
| 一般 | 焦骨獵犬 | `mob_cinder_hound` | 火／惡魔 | 灰燼狼 | 接觸；移動 `flank` |
| 一般 | 餘燼投擲者 | `mob_ember_thrower` | 火／人形 | 屍鬼弓手 | `shoot`（保持距離）＋一般怪版 `pool`（1 團燃燒池、冷卻長） |
| 一般 | 焦木行者 | `mob_charwood_walker` | 地／植物 | 沼地巨魔幼體 | `heavy`＋一般怪版 `cone`（慢） |
| 一般 | 灰泥爬行者 | `mob_mud_crawler` | 地／動物 | 腐沼蟾蜍 | 新特性 `puddle_haste`；接觸附帶緩速 → 近似：只有接觸 |
| 一般 | 焦翅渡鴉 | `mob_raven`（沿用） | 風／動物 | 食腐渡鴉 | 移動 `flying`＋一般怪版短距 `pounce` |
| 頭目 2:30 | 焚村戰鬼 | `mini_pyre_ravager` | 火／惡魔 | 巨牙野豬王 | 衝撞留火痕（`line_charge` 的新參數）、`cone`；直線斬 → 近似：窄 `cone` |
| 頭目 5:00 | 灰霧獵殺者 | `mini_fog_stalker` | 風／惡魔 | 屍鬼百夫長 | 新招 `fog`、新特性 `fog_veil`、`cone`、窄 `cone` |
| 頭目 7:30 | 火山灰巨像 | `mini_ash_colossus` | 火／無形 | 雙頭沼巨魔 | `pool`（多團）、`line_charge`、`pounce` |
| 頭目 10:00 | 餘燼縱火祭司 | `mini_ember_priest` | 火／人形 | 渡鴉女巫 | 預判落點 → 近似：玩家周圍 `rockfall`；`volley`；`slam`（自身） |
| 災主 12:00 | 焦土領主・厄斯克 | `boss_esk` | 火／惡魔 | 霜鬃・巨狼之裔 | 寬 `cone`（120～150°，不追蹤）、`fog`、`line_charge`、`cone`、`summon` 焦骨獵犬 |

### 尼達維勒深淵 `map_nidavellir_deeps`

| 階級／時段 | 名稱 | ID | 屬性／種族 | 前身 | 招式 |
| --- | --- | --- | --- | --- | --- |
| 一般 | 狂化侏儒礦工 | `mob_dvergr_miner`（沿用） | 地／人形 | 墮落侏儒礦工（＋蝙蝠、幽影屍鬼的權重） | 一般怪版 `cone`（鶴嘴鋤） |
| 一般 | 熔渣甲蟲 | `mob_slag_beetle` | 火／**昆蟲**【提案】 | 岩甲蟲 | `armored`＋`charge`（翻滾） |
| 一般 | 火藥桶傀儡 | `mob_keg_puppet` | 火／無形 | 熔渣元素 | `charge`（貼身）＋`burning_remains`（範圍放大） |
| 一般 | 鐵鏈抓捕手 | `mob_chain_catcher` | 無／人形 | 侏儒弩手 | `shoot`（保持距離）＋`volley` 1 發附 `chill`；強拉 → 近似：緩速 |
| 一般 | 熔岩噴吐蟲 | `mob_magma_spitter` | 火／龍族 | 礦脈蠕蟲 | 移動 `burrow`＋一般怪版 `pool`（1 團） |
| 一般 | 廢鐵盾衛 | `mob_scrap_guard` | 地／無形 | 鐵鏽魔像 | 方向盾 → 近似：`armored`＋`heavy` |
| 頭目 2:30 | 熔爐監工 | `mini_forge_warden`（沿用） | 火／人形 | 熔爐監工 | 保留熔岩池、留池重擊；鎖鏈強拉 → 近似：`line_charge`；`cone`；`rockfall` |
| 頭目 5:00 | 瘋狂爆破師 | `mini_mad_sapper` | 火／人形 | 巨型岩蟲 | 反彈火藥桶 → 近似：預備較長的 `rockfall`（定時火藥桶）；`pool`；`slam`（自身）；第二階段 `summon` 火藥桶傀儡 |
| 頭目 7:30 | 熔岩鑽探機甲 | `mini_magma_drill` | 火／無形 | 符文魔像 | 衝撞留熔岩溝（火痕）、`pounce`、`rockfall`；邊移邊轉 → 近似：`slam`（自身）連招；正面裝甲不做 |
| 頭目 10:00 | 失控礦車長 | `mini_cartmaster` | 地／人形 | 墮落鍛造師 | 新招 `carts`、`line_charge`、`volley`，補近身 `cone`（招式表必須有近身招） |
| 災主 14:00 | 赤鐵鍛造主・德瓦林執念 | `boss_dvalinn_shade` | 火／無形 | 法夫尼爾之影 | 寬 `cone`、`carts`（雙向 2 台）、大範圍 `rockfall`、`pounce`、`slam`（自身）、`summon` 熔渣甲蟲 |

### 附帶決定

- **卡片**：22 張（4 張沿用、18 張新卡），新卡沿用前身的卡。
  - 閘門 `test_stat_targets` 要求資料裡有 `damage_vs:animal`。這一項由焚村戰鬼接手（前身巨牙野豬王的卡）。
  - 瘋狂爆破師接到前身的「對昆蟲增傷」，對象是熔渣甲蟲。
- **寵物蛋**：照時段換來源，機率 0.1 不變，符合「每張圖 1 隻頭目＋災主」的閘門。

  | 寵物 | 新來源 | 舊來源 |
  | --- | --- | --- |
  | 幼渡鴉 | 餘燼縱火祭司 | 渡鴉女巫 |
  | 幼狼 | 厄斯克 | 霜鬃 |
  | 小山羊 | 失控礦車長 | 墮落鍛造師 |
  | 松鼠信使 | 德瓦林執念 | 法夫尼爾之影 |

- **成就**：
  - 10 個 `ach_slay_<新 ID>` 取代舊的 10 個。名稱是新的，點數不變（頭目 1、災主 3）。
  - `ach_cards_13` 的 ID 不變，目標 26 → 24（6J.2）→ 22（6J.3）。
- **熔渣甲蟲用昆蟲**：`monster.md` 的種族表沒有昆蟲，但使用者要保留 `insect`、不動詞條池。全圖鑑沒有昆蟲的話，「對昆蟲」的詞條與卡片就沒有對象。
- **【解讀】灰霧獵殺者的「霧中隱形」做成半透明**：照樣打得到；預警、外框、血條照常。真的打不到，擊殺時間與公平性閘門會失準。
- **礦坑不再有隱形怪**：`stealth` 特性留在技能庫，測試照用。
- **屬性與種族分布**：
  - 火屬性：灰燼 6／11、礦坑 7／11（6H.7 記錄）。
  - 灰燼的種族：惡魔 5、人形 2、動物 2、植物 1、無形 1。
  - 礦坑的種族：人形 5、無形 4、昆蟲 1、龍族 1。
  - 神聖仍是 0。

## 4. 工作包

每包照完成定義收尾：測試、`check.ps1`、情境截圖（用 Read 看過）、追溯表、STATUS、commit、提醒 `/clear`。

### WP6J.1 輕量怪物機制（只動程式與技能庫，正式怪不換）

1. **火痕**（使用者訊息裡叫 `trail_pool`）
   - `line_charge` 加選填的 `pool_duration`、`pool_damage`，預設 0。預設值寫進 `abilities.json`，否則 `MonsterAbilities._entry` 會擋。
   - 大於 0 時，預警長條結算後留成持續的池，走 `MonsterCast._make_pool`，和重擊留池同一條路。
   - 已知限制：撞牆提早停下時，池仍是整條預警長條。
2. **新招 `fog`**（加進 `MonsterAbilities.CAST_SKILLS`）
   - 預備時在玩家周圍標 `count` 個無傷害記號。
   - 出招時呼叫 `FogPatches.add_patch(center, size, now, now + duration)`。
   - 補一個測試，釘住「`halted` 之後頭目放的霧照常生效」。
3. **新招 `carts`**
   - 在離玩家至少 `min_distance` 的軌道格加開 `count` 台臨時礦車；2 台時方向相反，就是「雙向」。
   - 岔路選離玩家近的方向，`lifetime` 秒後消失，全場最多 `max_extra` 台。
   - `GhostCarts` 補到期與移除。
   - `GhostCartView` 跟著台數增減。
   - 撞到玩家記在施放者的招式（受傷統計）。
4. **放不了就不選**
   - 沒有霧的地圖不放 `fog`，沒有軌道的地圖不放 `carts`。試煉場有全部的怪。
   - 比照「召喚物滿了」：`BossController.can_use` 不選；連續技裡這一步直接算出完（`_start_step`）。
5. **兩個被動特性**
   - 在 `EnemyManager._advance_all` 乘在期望速度上。
   - `MapHazards.attach` 把水坑與霧交給 EnemyManager，只查有特性的種類。
   - `puddle_haste`：在水坑裡（`Puddles.contains`）移速 × `speed_multiplier`。
   - `fog_veil`：在霧裡移速 × `speed_multiplier`，模型半透明（沿用隱形的 shader）。
     - 用霧區的中心、半徑、濃度判斷，不用 `conceals`：它會扣掉玩家身邊的看清圈。
     - 不設 `hidden`：照樣打得到、照樣放招。
6. **對戰 bot 改用可以恢復的暫停**
   - `MapHazards` 加一個可以恢復的暫停旗標，取代設成 null。不能用 `halt()`：它是單向的，會讓這局後面的自動出霧都停掉。
   - 暫停時，地圖自己的東西要和現在設成 null 一樣：
     - 不自動出霧、不落石。
     - 地圖原有的礦車不動也不撞人。只停下的話，在軌道旁對打仍會被撞。
     - 水坑不減速。
   - 頭目加開的霧與礦車照常運作。
   - 驗收：現行頭目的對戰結果不變（`test_boss_duel` 對過時的 `KNOWN_GAPS` 會失敗）。
7. **公平性**
   - `fog` 沒有傷害，比照召喚（`evaluate` 回空字典）。
   - `carts` 加評估，照樣分「走得掉／要衝刺／不公平」：
     - 可用時間 = `min_distance` ÷ 車速。
     - 逃離距離 = 車半徑 ＋ 玩家半徑（側移離開軌道）。
   - 火痕不另外評：它就是剛逃出的預警長條，持續的池和現有的留池重擊一樣不評。
8. **霧蓋住預警**：頭目放的霧罩在玩家身上。截圖確認霧裡的地面預警看得清楚；不清楚就提高預警的繪製順序。
9. **文件與閘門**
   - `data/README.md` 的技能表加 4 項。
   - 新增 `docs/schema/abilities.schema.json`：每種技能的參數、單位、範圍、說明，含 `boss_ai`。登記到 `test_gate_schema`，重產 `BALANCE_GUIDE.md`。
     - 先確認 `gen_balance_guide` 與 `test_gate_schema` 吃得下最上層的 `abilities` 陣列。不行就寫只描述參數的說明性 schema，不做逐種技能的嚴格驗證。
   - `test_data_schema` 檢查新參數的範圍。
   - 招式名稱 `MOB_ABILITY_*_NAME`（`sync_strings.gd`）；重產 `wb_data.js`。
10. **測試**：新機制的測試都讀即時資料。
    - 快照的技能庫在 6J.4 重凍之前沒有這些新招與參數，所以不能放進讀快照的 `test_fog_patches`、`test_map_hazards`、`test_mob_behaviors`。
    - 放在逐項呼叫 `use_live_data()` 的測試（照 `test_boss_moves`），或新檔 `test_monster_mechanics.gd`。
    - 涵蓋：
      - 火痕、放霧、加開礦車、放不了時跳過。
      - 霧在 `halted` 之後照常藏怪。
      - 臨時礦車的到期、上限、追玩家。
      - 對戰暫停與恢復。
      - 兩個被動特性。
      - `test_boss_fairness`：`carts` 的向量；`fog` 不評。
11. **情境與規格**
    - 新情境 `boss_mechanics`（測試招式表套在測試怪上），截四張：火痕、霧中半透明、霧中預警、加開礦車。
    - 規格 **SX-41**。

### WP6J.2 灰燼邊疆換血

1. **資料**
   - `data/monsters/ashen_marches.json` 換成第 3 節的 11 隻：單招加兩個階段，連續技留給 6H.5。每一招先過公平性閘門。
   - `map_ashen_marches.json`：`monsters`；`waves` 的權重照前身分配；`bosses` 的 ID 換新、時間不變。
   - `expeditions.json` 的 `calamity` 改成 `boss_esk`。
   - 卡片 11 張；寵物蛋（幼渡鴉、幼狼）；成就 5 個；`ach_cards_13` 的目標改成 24。
2. **文字**
   - 跑 `sync_strings.gd` 補新字串。
   - **舊怪、舊成就的字串留到 6J.4 才刪**：讀快照的測試在重凍前仍用舊 ID，有些會顯示舊名稱。
     - 字串閘門只檢查「資料 → 翻譯表」這個方向，所以留著不會讓閘門失敗。施工時再確認一次。
   - `02-naming.md` 的灰燼怪物表。
   - `monster.md` 地圖 1 改成實作版：加 ID 欄，近似的招式標「近似」。
   - SX-20。
3. **測試**
   - 讀即時資料的測試與情境改 ID（第 6 節）。
   - `test_boss_duel`：
     - 代表組合換成新頭目。
     - `STAND_STOP_AFTER` 改成灰霧獵殺者。
     - `KNOWN_GAPS` 依實測重列；列著的必須仍然不過。
   - **讀凍結快照的測試不動**，`tests/fixtures/boss_test.gd` 的 `BODY` 也不動，都留到 6J.4。
4. **驗證**
   - 情境截圖：新怪的灰盒、頭目各招。
   - `balance_report` 和換血前對照。Lv.1 存活與灰燼通關變化太大時，調新怪的 HP 與權重。
   - `stress_600 --map=ashen` ×2：投擲者的池、爬行者查水坑。
   - 報告 `docs/reports/phase-06j-roster.md` 上半。
5. **過渡期**
   - 6J.4 之前，存檔裡的舊灰燼卡不生效，但不會不見。
   - 這段期間若領了新頭目的首殺成就，會比遷移後多拿一次點數。

### WP6J.3 尼達維勒深淵換血

1. 同 6J.2 的第 1～4 項，對象換成礦坑的 11 隻：
   - 災主 `boss_dvalinn_shade`。
   - 寵物蛋：小山羊、松鼠信使。
   - `ach_cards_13` 的目標改成 22。
2. **SX-24 改寫**：
   - 鑽地 → 熔岩噴吐蟲。
   - 堅甲 → 熔渣甲蟲、廢鐵盾衛。
   - 餘燼 → 火藥桶傀儡。
   - 礦坑不再有隱形。
3. **測試與情境**
   - `test_deeps_run`：災主 840 秒照舊；拿掉「有怪隱形過」，改查堅甲或餘燼。
   - `deeps_boss`、`deeps_hazards`、`deeps_pet_egg`。
   - `expedition_flow`：怪物圖示 8 → 6。
   - `stress_600`：一般怪 8 → 6。
4. **驗證**：`stress_600 --map=deeps` ×2；報告下半。

### WP6J.4 換血收尾：存檔遷移、重凍快照、對戰基準

1. **帳號檔第 3 版**（`SaveMigrator.add_step`），照第 3 節的前身對照（22 個舊 ID → 新 ID，有多對一）：
   - 卡片收藏改 ID，張數相加。
   - 鑲在裝備上的卡改 ID；換完用 `CardSockets.return_misplaced` 把鑲錯部位的退回收藏。
   - `records` 的 `card:`、`slain:` 改新 ID，重複的合併。不合併的話，「卡片種類」成就會連舊卡一起算。
   - 已領的 `ach_slay_*` 改新 ID，不會重領點數。
   - 遷移測試用舊存檔夾具，驗：卡片、鑲嵌、退卡、紀錄、成就。
2. **重凍快照**（`tools/freeze_baseline.gd`），讀快照的測試裡的舊 ID 全部換新：
   - `test_mob_behaviors`、`test_monster_growth`、`test_spawn_director`、`test_map_hazards`
   - `test_fog_patches`、`test_boss_ai`、`test_boss_sequences`、`test_boss_thresholds`、`boss_test.gd`
   - `test_cards`、`test_smith`、`test_trader`、`test_pets`、`test_exp_level`、`test_bot_run`

   `test_bot_run` 期望值的變動記在報告。6H.7 會再重凍一次，那次只差 HP 與連續技。
3. **刪舊字串**：刪掉翻譯表裡舊怪、舊成就的字串。讀舊名稱的測試一起改（例如 `test_gear_drops` 的「荒原野豬卡片 ×2」）。
4. **對戰基準**：完整 `boss_duel`（兩張圖、約 15 分鐘），`docs/reports/boss-duel.md` 當 6H.5／6H.6 的起點。
5. **檢查**：除了遷移對照表、歷史報告與規劃書，repo 裡不再出現舊 ID。

### WP6J.5 動態事件：號角低鳴、536 火山黑日

**號角低鳴**（升級定點防守；事件 ID 與字串鍵沿用 `defense`，只換顯示文字與外觀）：

1. 落點照現行 `_start_defense`：界內、避開障礙物、走得到。
2. 【提案，story.md】開始條件
   - 走進圈裡累計 1 秒才開始，變成自願接戰；開始前不多生怪。
   - 沒人理就在 `idle_time` 後消失，沒有懲罰。
3. 進行中
   - 開始後站滿 10 秒（現行 12 秒）。
   - 離圈 1.5 秒內進度凍結，之後每秒倒退 15%（現行只是暫停）。
4. 完成
   - 以號角為中心放 6 公尺震波：一般怪與菁英擊退（`apply_knockback`）並暈眩（`apply_stun`），頭目照現行免疫。
   - 獎勵照現行寶箱。

**536 火山黑日（古代火盆）**【數值提案，照 story.md】：

5. **生成**
   - 每 2.5 分鐘在玩家移動方向前方 120° 扇形、18～28 公尺的可走空地放一座。
   - 每局最多 4 座；45 秒沒點燃就熄滅。
   - 小地圖標記，畫面邊緣有箭頭（沿用寶箱的）。
6. **漸暗**
   - 玩家在未點燃的火盆 22 公尺內時，`RunAmbience` 的太陽與環境光漸弱。
   - 玩家身上掛一盞 7 公尺的燈；礦坑沿用 `lighting.player_light`。
   - 預警與投射物不會變暗；外框照常。
7. **點燃**
   - 在 3.5 公尺圈內累計站 2 秒，進出不歸零。
   - 點燃後恢復光照，並在 8～10 公尺外生一隻菁英（`SpawnDirector.spawn_elite`），HP 再 ×1.5【提案】。菁英本來就掉寶箱。
8. **地圖**：兩張都開【提案】（story.md：全地圖可觸發）；礦坑的漸暗幅度另外調。

**互斥**（`EventDirector`）：

9. **間隔**
   - `MIN_GAP` 12 秒改成資料 `events.min_gap`，【提案】45 秒（story.md 的全域冷卻）。
   - 平衡報告若顯示事件數掉太多，就保留 12 秒，只讓號角與火盆彼此隔 45 秒。
10. **並存規則**
    - 號角進行中、頭目或災主戰中，不生新的高張力事件。
    - 未點燃的火盆屬低張力，可以並存。
    - 災主登場照現行 `halt()` 停止，未點燃的火盆淡出。

**共通**：

11. **資料與文件**
    - `director.json`：`events.defense` 加新參數，新增 `events.brazier`。
    - `director.schema.json` 補說明，重產 `BALANCE_GUIDE.md`。
    - 新公告種類加進 `event_hud.gd` 的 `TEXT_KEYS`。
    - `03-formulas.md` 事件一節改寫。
12. **Bot**：`RunBot` 延伸到號角的開始條件與火盆，否則平衡矩陣與 `boss_duel` 量不到事件的收益。
13. **測試與驗證**
    - `test_event_director`：
      - 號角：開始、緩衝與倒退、震波的擊退與暈眩、頭目不受影響。
      - 火盆：落點、累計點燃、熄滅、上限、互斥、災主後停止、菁英 HP。
    - 情境 `horn_event`、`brazier_event`：截漸暗中、點燃後、菁英出現。
    - `stress_600 --map=ashen` ×2；`balance_report` 對照。
    - 規格 **SX-42**。

### WP6J.6 熔角銘文殘碑與主城 NPC 進度台詞

1. **殘碑**（只在尼達維勒深淵）
   - 帳號紀錄未滿 3 塊時，每局刷 1 塊；落點同火盆，並避開軌道。
   - 在圈內累計 2.5 秒，就寫入 `account.records["horn_inscriptions"]`（上限 3）。
   - 顯示一行提示：不彈窗、不給戰鬥獎勵。
   - 設定在 `director.json` 的 `events.inscription`。
2. **立刻存檔**
   - Arena 收到公告時呼叫 `Achievements.add_record`，再呼叫 `SaveManager.save_account()`。陣亡、放棄、直接關遊戲都不會丟。
   - 確認局末結算用的是同一份帳號（不是開局時的副本），不會把紀錄蓋掉。
   - 沒有登入角色時（情境、bot）不寫。
   - `records` 是「讀檔時補上、不需要遷移」的整數表，**不升存檔版本**。
3. **台詞的資料與顯示**
   - 寫在 `data/world/hub.json` 的 `npcs[].lines`：每句 `{when, text}`。
     - 條件是 `cleared`（地圖 ID）或 `record_min`（紀錄 key 與數量）。
     - 取最後一個符合的。
   - `skald_panel.gd`、`smith_panel.gd`、`trader_panel.gd` 的標題列下面各加一行，字串走翻譯表。
   - 新增 `docs/schema/hub.schema.json`，至少涵蓋 `npcs[].lines`。
4. **台詞順序**
   1. 序章。
   2. 通關灰燼邊疆：行商在灰燼裡撿到一模一樣款式的破舊裝備。
   3. 通關尼達維勒深淵：鐵匠提到黃金長角的線索，史官敷衍。
   4. 銘文 3／3：
      - 史官說是「侏儒仿造的贗品」。
      - 鐵匠震驚：是真品工藝，號角原本有一對。

   台詞文字在工作包內寫好，給使用者審。
5. **測試**
   - `test_hub_lines`：條件挑選。
   - `test_inscriptions`：只在礦坑、未滿才刷、累計、上限、陣亡保留。
   - 資料檢查：`lines` 的地圖 ID 存在、紀錄 key 合法。
6. **情境與規格**
   - `skald_ui` 加台詞；新增 `deeps_inscription`；鐵匠、行商的面板各截一張。
   - 規格 **SX-43**。

### WP6J.7 遠征簡介、地圖顯示名、文案與裝備名稱

1. **顯示名**
   - 灰燼原野 → 灰燼邊疆、廢棄礦坑 → 尼達維勒深淵：只改字串，ID 不變。
   - 遠征面板的詳細標題現在是「地區・地圖名」（`expedition_panel.gd:381`），礦坑會變成「尼達維勒・尼達維勒深淵」。
     - 【提案】只顯示地圖名，並刪掉地區字串。
   - 描述現況的地方一起改：`02-naming.md`、D-04、`CLAUDE.md` 指令註解、`README.md`、`run-game` skill。
   - 歷史報告與規劃書不改。
2. **遠征簡介**：`story.md` 的兩段，放在遠征面板的詳細區（`MAP_<ID>_BRIEF`）。
3. **文案潤色**
   - 範圍：兩職業的 `desc`、神祇文案、成就名稱。
   - 方向：對齊「永恆黃昏、盧恩殘頁（第 1～2 頁）」的氛圍。
   - 數值、效果、ID 都不改；跑 `sync_strings.gd`。
4. **裝備名稱**（使用者：只改名稱）
   - 挑 4～6 件基底改名，名單施工時給使用者審。
   - 基底是兩張圖共用的。
   - 舊裝備相容的夾具 `tests/fixtures/legacy_gear/legacy_save.json` 逐字比對名稱，只改它的名稱欄位。
5. **情境**：
   - 遠征面板（含 1600×900 `canvas_items`）
   - `skald_ui`
   - 選角頁的職業說明
   - `equip_compare`

**施工結果（2026-12-08）**：
- 顯示名照改；詳細標題只顯示地圖名，`MAP_*_REGION` 與 `UI_EXPEDITION_DETAIL_TITLE` 刪除。遠征簡介 `MAP_<ID>_BRIEF`（`ExpeditionPanel.map_brief_key`），逐字照 `story.md`，試煉場不顯示。
- 職業 `desc` 前面加一句世界觀，原本的玩法說明保留。成就改 10 個名稱（`礦坑的回聲` → `深淵的回聲` 等），點數、目標不變。
- **【使用者】裝備名稱不改**：問答時使用者說之後以 `equipment_cards_items.md` 為準（第 1 套沿用現行名稱），夾具也不用動。
- **神祇名稱不改**：`equipment_cards_items.md` 逐一列了神祇與稱號（現行名稱），以它為準；神祇的效果文字本來就是數值說明。

## 5. 規格修訂

- **新規格**（實作時寫入 `01-spec.md` 與追溯表）：
  - **SX-41** 怪物輕量機制（WP6J.1）。
  - **SX-42** 動態事件：號角低鳴、火山黑日（WP6J.5）。
  - **SX-43** 熔角銘文與 NPC 進度台詞（WP6J.6）。
- **修訂**：
  - SX-20：頭目名單。
  - SX-22：灰燼的危險名稱。
  - SX-24：礦坑的怪物特性。
  - D-04：地圖顯示名。
  - `03-formulas.md` 事件一節。
  - `02-naming.md` 的怪物表與地圖表。
- **D-25** 已在規劃 commit 寫入。

## 6. 受影響檔案與閘門

| 工作包 | 主要檔案 | 會碰到的閘門與檢查 |
| --- | --- | --- |
| 6J.1 | `core/data/monster_abilities.gd`、`game/enemies/{monster_cast,boss_controller,enemy_manager,enemy_view}.gd`、`game/arena/{ghost_carts,ghost_cart_view,fog_patches,map_hazards}.gd`、`game/bot/boss_duel.gd`、`core/boss_fairness.gd`、`data/monsters/abilities.json`、新 `docs/schema/abilities.schema.json`、`data/README.md` | `test_gate_boss_fairness`（每招公平、即時資料解析無錯）、`test_data_schema`、`test_gate_schema`、`test_gate_strings`、`comment_checks`、`gen_balance_guide --check`、`build_workbench --check` |
| 6J.2、6J.3 | `data/monsters/*.json`、`data/world/maps/map_{ashen_marches,nidavellir_deeps}.json`、`data/world/expeditions.json`、`data/cards/*.json`、`data/pets.json`、`data/progression/achievements.json`、`zh_TW.csv`、`02-naming.md`、`01-spec.md`、`monster.md`、`tools/boss_duel.gd`；讀即時資料的測試（`test_bosses`、`test_boss_moves`、`test_enemy_view`、`test_boss_fairness`、`test_achievements`、`test_hud_logic`、`test_mob_skills`、`test_gear_drops`、`test_proving_grounds`、`test_exp_level`、`test_pets`、`test_run_potions`、`test_player_resists`、`test_boss_duel`、`test_deeps_run`）；情境（`card_socket`、`equip_compare`、`loot_drops`、`smith_refine`、`trader_sell`、`element_numbers`、`hud_full`、`proving_grounds`、`ash_puddles`、`ash_storm`、`result_screen`、`pet_follow`、`pet_ui`、`skald_ui`、`boss_ai`、`expedition_flow`、`deeps_*`、`stress_600`） | `test_gate_data_rules`（`test_ids_listed_in_naming`、`test_pet_egg_sources`、`test_stat_targets`、`test_element_race`、`test_cone_track`）、`test_data_schema_gear`（每隻怪一張卡）、`test_data_schema`（前綴與階級、近身招）、`test_gate_boss_fairness`、`test_gate_strings`、`test_gate_names`、`test_achievements`（卡片目標＝卡片數、礦坑 12 點）、`test_expedition`（災主一致） |
| 6J.4 | `core/save/{save_migrator,save_schema}.gd`、`tests/fixtures/data_baseline/`、約 15 個讀快照的測試、`zh_TW.csv`（刪舊字串）、`test_gear_drops`、`docs/reports/boss-duel.md` | `test_save_migrator`、`test_gate_strings`、完整測試、`check.ps1` |
| 6J.5 | `game/enemies/{event_director,threat_view}.gd`、`ui/hud/{event_hud,minimap_hud}.gd`、`game/run/run_ambience.gd`、`game/arena/arena.gd`、`game/bot/run_bot.gd`、`data/world/director.json`、`docs/schema/director.schema.json`、`03-formulas.md` | `gen_balance_guide --check`、`test_gate_strings`、`stress_600` |
| 6J.6 | `data/world/hub.json`、新 `docs/schema/hub.schema.json`、`ui/hub/{skald,smith,trader}_panel.gd`、`game/enemies/event_director.gd`、`game/arena/arena.gd`、`meta/skald/achievements.gd` | `test_gate_schema`、`test_gate_strings`、`gen_balance_guide --check` |
| 6J.7 | `zh_TW.csv`、`ui/hub/expedition_panel.gd`、`data/classes/*.json`、`data/draft/gods.json`、`data/progression/achievements.json`、`data/equipment/*.json`、`tests/fixtures/legacy_gear/legacy_save.json`、`02-naming.md`、`CLAUDE.md`、`README.md` | `test_gate_strings`（不得寫死中文、名稱一致）、`test_gate_names`、`test_legacy_gear_compat`、`sync_strings --check` |

**schema**：怪物檔、地圖檔、遠征檔本來就沒有 schema，換血也不加新鍵。新欄位都落在有 schema 的檔：

| 新欄位 | schema |
| --- | --- |
| 技能庫 | 新增 `abilities.schema.json` |
| 事件 | `director.schema.json` |
| NPC 台詞 | 新增 `hub.schema.json` |

## 7. 本階段的新閘門

| 閘門 | 工作包 |
| --- | --- |
| `carts` 招的公平性（可用時間與逃離距離）；`fog` 不評 | 6J.1 |
| 新技能參數的範圍（`test_data_schema`）；技能庫 schema | 6J.1 |
| 對戰暫停只停地圖自己的危險（現行頭目的對戰結果不變） | 6J.1 |
| 存檔第 3 版遷移（卡片、鑲嵌、紀錄、成就） | 6J.4 |
| `npcs[].lines` 的條件合法（地圖 ID、紀錄 key）；`hub.schema.json` | 6J.6 |

## 8. 階段驗收清單

- [x] 火痕、放霧、加開礦車、兩個被動特性；對戰暫停（WP6J.1）
- [x] 灰燼邊疆 11 隻、卡片、寵物蛋、成就（WP6J.2）
- [x] 尼達維勒深淵 11 隻、SX-24（WP6J.3）
- [x] 存檔遷移、重凍快照、舊字串清除、對戰基準（WP6J.4）
- [x] 號角低鳴、火山黑日、事件互斥（WP6J.5）
- [x] 熔角銘文、三位 NPC 的進度台詞（WP6J.6）
- [x] 顯示名、遠征簡介、文案、裝備名稱（WP6J.7）

## 9. 使用者試玩清單

1. 新怪的辨識度：
   - 焦骨獵犬包抄、餘燼投擲者的火池、灰泥爬行者在水坑加速。
   - 火藥桶傀儡死後的火、熔渣甲蟲的堅甲。
2. 新頭目招式看不看得懂：火痕、霧中半透明、加開的礦車。
3. 號角低鳴：自願接戰的節奏、倒退的速度、震波的爽快感。
4. 火山黑日：漸暗會不會太暗、點燃後的菁英難度。
5. 主城台詞與遠征簡介的語氣；新的地圖名稱與裝備名稱。

## 10. 收尾

每個工作包：驗證 → 更新追溯表與 STATUS → commit → 提醒 `/clear`。

- WP6J.7 做完，STATUS 的下一個工作包改成 WP6H.5。
- 6J.6、6J.7 不影響平衡，必要時可以挪到 6H.7 之後，由使用者決定。
