# 調參指南

由 `tools/gen_balance_guide.gd` 從 `docs/schema/` 與 `data/` 產生，**不要手改**：
改 schema 的說明（`description`、`x-impact`、`x-unit`、`x-spec`）後重跑，`check.ps1` 會檢查是不是最新。

- 現值與即時試算：瀏覽器開 `tools/balance_workbench.html`（調參工作台）。
- 公式與測試向量：`docs/design/03-formulas.md`；規格：`docs/design/01-spec.md`。
- 改了資料：`check.ps1` 的資料閘門（`tests/gates/test_gate_schema.gd`）照 schema 檢查型別與範圍。

## 1. 數值核心

### 怪物技能庫

data/monsters/abilities.json：怪物的移動方式、技能（含頭目的預警招式）與被動特性的參數與預設值（MonsterAbilities 展開，怪物檔可以覆寫），以及頭目出招與公平性的秒數（balance.boss_ai）。這份 schema 列出所有技能的參數（聯集）：寫錯參數名在載入時就是錯誤（MonsterAbilities），範圍在這裡與 tests/unit/test_data_schema.gd 檢查。

- 資料檔：`data/monsters/abilities.json`；schema：`docs/schema/abilities.schema.json`
- 規格：SX-20、SX-24、SX-40、SX-41

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `abilities` | 陣列 | 技能清單。 |  |  |  |  |
| `abilities[].id` | 字串 | 技能 ID（怪物檔的 move、skills、traits 引用它）。fog、carts 只有頭目與災主能用（SX-41）。 |  |  |  |  |
| `abilities[].name` | 字串 | 中文名稱（sync_strings 同步成翻譯鍵 MOB_ABILITY_<ID>_NAME）。 |  |  |  |  |
| `abilities[].kind` | 選項 | 種類：move 移動方式、skill 技能（預警招式等）、trait 被動特性。 |  | `move`、`skill`、`trait` |  |  |
| `abilities[].params` | 物件 | 參數與預設值（各技能用到哪些見各欄說明；不同技能的同名參數意思可能不同）。 |  |  |  |  |
| `abilities[].params.windup` | 數字 | 預警招式的預備秒數（地上顯示預警範圍、原地不動；頭目 × 階段的 tempo）。charge 是衝撞前的蓄力；burning_remains 是死後的火從預警到燒起來的秒數。 | 秒 | ≥ 0 | 越短越難躲；頭目的招式要過公平性閘門（03-formulas.md 第 27 節）。 |  |
| `abilities[].params.cooldown` | 數字 | 招式自己的冷卻（頭目 × tempo）。 | 秒 | ≥ 0 | 越短出得越頻繁。 |  |
| `abilities[].params.range` | 數字 | 玩家在這個距離內才出這招（頭目選招、一般怪開始預備）。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.damage` | 數字 | 命中玩家的傷害（× 難度的敵人傷害倍率）。pool 是每秒傷害；burning_remains 是每秒傷害。 |  | ≥ 0 |  |  |
| `abilities[].params.radius` | 數字 | 圓的半徑：slam、pounce、blink、rockfall、pool 的範圍；cone 的扇形半徑；summon 召喚位置那一圈的半徑；fog 每個霧區的半徑；carts 追擊礦車的車身半徑（撞到玩家的判定）；burning_remains 死後的火；mud_death_pool 死後的泥坑。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.count` | 整數 | 個數：slam 的圓數（> 1 時每隔 spacing 秒再補一個）、summon 同時存活上限、barrage 每波發數、volley 發數、rockfall／pool 的圓數、fog 的霧區數、carts 一次加開的台數。 |  | ≥ 1 |  |  |
| `abilities[].params.spread` | 數字 | rockfall、pool、fog：玩家腳下一個，其餘排在玩家周圍這個距離上。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.duration` | 數字 | 持續秒數：pool 的毒池、fog 的霧區（再加地圖霧的淡入淡出）、burning_remains 的火、mud_death_pool 的泥坑。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.angle_deg` | 數字 | cone 的扇形總角度；flank 包抄時偏離正面的角度。 | 度 | 0～360 |  |  |
| `abilities[].params.spread_deg` | 數字 | volley 扇形齊射的總角度。 | 度 | 0～360 |  |  |
| `abilities[].params.rotate_deg` | 數字 | barrage 每一波比上一波多轉的角度。 | 度 | -360～360 |  |  |
| `abilities[].params.waves` | 整數 | barrage 的波數。 |  | ≥ 1 |  |  |
| `abilities[].params.wave_interval` | 數字 | barrage 波與波的間隔（× tempo）。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.projectile_speed` | 數字 | shoot、barrage、volley 的投射物速度。 | 公尺／秒 | ≥ 0 |  |  |
| `abilities[].params.projectile_radius` | 數字 | shoot、barrage、volley 的投射物半徑。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.length` | 數字 | line_charge 長條的長度（也是衝到底的距離）。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.width` | 數字 | line_charge 長條的寬度。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.dash_time` | 數字 | charge、line_charge 衝出去的秒數。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.pool_duration` | 數字 | slam、line_charge 結算後留下的毒池或火痕持續幾秒；0 = 不留（SX-41）。 | 秒 | ≥ 0 | 火痕：衝鋒結算後整條預警長條變成持續的池。 |  |
| `abilities[].params.pool_damage` | 數字 | 留下的毒池或火痕的每秒傷害（每 player_statuses.tick 秒扣一下）。 | 每秒 | ≥ 0 |  |  |
| `abilities[].params.target` | 選項 | slam 的圓心：self 以自己為中心、player 打玩家當下的位置。 |  | `self`、`player` |  |  |
| `abilities[].params.spacing` | 數字 | slam 補圓的間隔（count > 1 時）。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.inner_radius` | 數字 | slam 的內半徑；> 0 時是環（內圈安全）。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.leap_time` | 數字 | pounce 落地前幾秒起跳（起跳時鎖定落點）。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.distance` | 數字 | blink 瞬移離開玩家的距離；flank 開始包抄的距離。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.monster` | 字串 | summon 召喚的怪物 ID（技能庫裡是空的，怪物檔指定）。 |  |  |  |  |
| `abilities[].params.keep_distance` | 數字 | shoot：身體表面離玩家在這個距離內就站著射。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.retreat_distance` | 數字 | shoot：身體表面離玩家比這個近就後退。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.hop_time` | 數字 | hop：每次跳的秒數。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.pause` | 數字 | hop：兩次跳之間停的秒數。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.speed_multiplier` | 數字 | 移速倍率：hop 跳的時候、burrow 在地下、charge 衝出去；puddle_haste 在水坑裡、fog_veil 在霧裡追擊的速度（SX-41；只乘追擊，招式的移動不乘）。 |  | ≥ 0 | 水坑提速、霧隱：越大在水坑或霧裡追得越快。 |  |
| `abilities[].params.surface_distance` | 數字 | burrow：離玩家這個距離內鑽出地面。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.surface_time` | 數字 | burrow：鑽出來之後至少在地面待幾秒。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.min_distance` | 數字 | carts：加開的礦車放在離玩家至少這麼遠的軌道格（公平性的可用時間 = min_distance ÷ speed − 反應餘裕）。 | 公尺 | ≥ 0 | 越近越難躲。 |  |
| `abilities[].params.speed` | 數字 | carts：追擊礦車的速度。 | 公尺／秒 | ≥ 0 | 越快越難躲（同上）。 |  |
| `abilities[].params.lifetime` | 數字 | carts：追擊礦車幾秒後消失。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.max_extra` | 整數 | carts：全場追擊礦車最多幾台；滿了頭目不選這招。 |  | ≥ 1 |  |  |
| `abilities[].params.hit_ratio` | 數字 | carts：撞到玩家扣最大 HP 的比例（不扣護甲、不擲迴避，同地圖礦車；記在施放者的招式名下）。 |  | 0～1 |  |  |
| `abilities[].params.hit_cooldown` | 數字 | carts：同一台撞到玩家之後幾秒內不再判定。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.group_size` | 整數 | swarm：一次生成幾隻一群。 |  | ≥ 1 |  |  |
| `abilities[].params.group_spread` | 數字 | swarm：一群散開的半徑。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.cc_resistance` | 數字 | heavy：控制效果的抗性（0～1；擊退免疫另外判定）。 |  | 0～1 |  |  |
| `abilities[].params.hits` | 整數 | hit_count：要打幾下（直擊每次扣 1 格，持續傷害、地圖危險不算；不看 HP）。 |  | ≥ 1 | 金袋侏儒有多難抓：越多越難在 30 秒內打倒。 |  |
| `abilities[].params.interval` | 數字 | hit_count：扣一格後幾秒內的直擊不算。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.reduction` | 數字 | armored：受到玩家傷害的減免比例（受到的傷害 × (1 − reduction)）。 |  | 0～1 |  |  |
| `abilities[].params.reveal_distance` | 數字 | stealth：玩家在這個距離內就現身。 | 公尺 | ≥ 0 |  |  |
| `abilities[].params.max_time` | 數字 | stealth：最多連續隱形幾秒。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.element` | 字串 | burning_remains：火的屬性 ID（combat/elements.json）。 |  |  |  |  |
| `abilities[].params.status` | 字串 | burning_remains：燒到玩家時給的命中狀態 ID（monsters/statuses.json）。 |  |  |  |  |
| `abilities[].params.player_speed_factor` | 數字 | mud_death_pool：玩家站在泥坑裡的移速倍率（和異常狀態、地圖水坑相乘；衝刺與瞬移的距離不乘）。 |  | 0～1 | 越小，踩到泥坑越慢；1 = 不減速。 | SX-50、M-48 |
| `abilities[].params.linger` | 數字 | mud_death_pool：玩家離開泥坑（或泥坑消失）後，減速再維持幾秒。 | 秒 | ≥ 0 |  |  |
| `abilities[].params.max_pools` | 整數 | mud_death_pool：同場最多幾灘（各種怪取最大），滿了蓋掉最舊的。 |  | ≥ 1 | 效能上限：灰泥爬行者大量陣亡時同場的泥坑數。 |  |
| `abilities[].params.counts_as_puddle` | 布林 | mud_death_pool：泥坑算不算水坑（puddle_haste 的怪在裡面提速）。 |  |  |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.boss_ai` | 物件 | 頭目的出招與公平性（03-formulas.md 第 27～29 節）。 |  |  |  |  |
| `balance.boss_ai.close_reach` | 數字 | 貼身範圍：有傷害的範圍結算時，玩家中心離頭目在「身體半徑 + close_reach」以內也算命中。 | 公尺 | ≥ 0 | 越大越不能貼著頭目打。 |  |
| `balance.boss_ai.fairness_reaction` | 數字 | 公平性的反應餘裕：可用時間扣掉這麼多。 | 秒 | ≥ 0 | 越大閘門越嚴。 |  |
| `balance.boss_ai.fairness_min_gap` | 數字 | 連招、補圓、彈幕波、連續技步與步之間的空檔下限。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.fairness_dash_margin` | 數字 | 兩次要衝刺的落下至少隔「衝刺冷卻 + 這個」。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.sequence_tell` | 數字 | 連續技的起手預告（站定、頭上符文閃）。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.phase_transition` | 數字 | 換階段的站定演出（不出招、玩家傷害作廢）。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.kill_time_miniboss_min` | 數字 | 頭目擊殺時間目標的下限（範本角色單挑的中位數；頭目對戰 bot 量）。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.kill_time_miniboss_max` | 數字 | 頭目擊殺時間目標的上限（對戰 bot 的逾時 = 上限 × 3）。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.kill_time_boss_min` | 數字 | 災主擊殺時間目標的下限。 | 秒 | ≥ 0 |  |  |
| `balance.boss_ai.kill_time_boss_max` | 數字 | 災主擊殺時間目標的上限。 | 秒 | ≥ 0 |  |  |

### 裝備詞綴與裝備數值

data/equipment/affixes.json：附加能力的行數與詞條池、舊的詞綴結構、裝備的階級與戰備值（03-formulas.md 第 16 節）。

- 資料檔：`data/equipment/affixes.json`；schema：`docs/schema/affixes.schema.json`
- 規格：S1.9-01～S1.9-04、SX-39

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `lines_by_quality` | 陣列 | 各品質的附加能力行數（依序普通 … 傳說）；第 N 行只在行數 ≥ N 的品質出現（SX-39）。 |  | 5 筆 |  | SX-39 |
| `slot_groups` | 物件 | 非武器部位 → 詞條池（pools 的鍵）。武器依基底的 series 找池；沒列的部位（盾牌）沒有附加能力。 |  |  |  |  |
| `pools` | 物件 | 詞條池：武器系列（melee、ranged、magic）或部位組（armor、accessory）→ 第 1～3 行的池。 |  |  |  |  |
| `legendary_pool` | 陣列 | 第 4 行（傳說）的池，各部位共用（盾牌除外）；不得有增傷類。 |  |  |  |  |
| `legendary_pool[].id` | 字串 | 詞條 ID（顯示文字 GEAR_AFFIX_<ID>；不同池的同一個 ID 必須是同一個數值）。 |  |  |  |  |
| `legendary_pool[].stat` | 字串 | 加成的數值（StatIds）。有 target 時是前綴（damage_vs、damage_vs_element、resist_race、resist_element），生成時接上擲到的目標。 |  |  |  |  |
| `legendary_pool[].stats` | 陣列 | 一條給好幾個數值時用（同值），例如對頭目與災主。 |  |  |  |  |
| `legendary_pool[].target` | 選項 | 要擲目標：element（七屬性平均抽）或 race（八種族平均抽）。 |  | `element`、`race` |  |  |
| `legendary_pool[].min` | 數字 | Tier 1 的最小值。 |  | ≥ 0 |  |  |
| `legendary_pool[].max` | 數字 | Tier 1 的最大值。 |  | ≥ 0 |  |  |
| `legendary_pool[].step` | 數字 | 取值的間隔。 |  | ≥ 0 |  |  |
| `legendary_pool[].classes` | 陣列 | 只出現在這些職業（例如 STR 限劍士、INT 限魔法師）。 |  |  |  |  |
| `legendary_pool[].slots` | 陣列 | 只出現在這些部位（例如持續傷害在防具池只限頭飾）。 |  |  |  |  |
| `legendary_pool[].tier_scaled` | 布林 | 是否隨階級成長（預設是）。 |  |  |  |  |
| `legacy` | 物件 | 舊的詞綴結構與詞綴表：舊裝備的說明文字與顯示查名稱用。 |  |  |  |  |
| `legacy.quality_structure` | 陣列 | 五種品質各有幾個主屬性、攻擊、防禦詞綴，傳說是否有技能詞綴（依序普通 … 傳說）。 |  | 5 筆 |  |  |
| `legacy.quality_structure[].main` | 整數 | 主屬性詞綴數。 |  | ≥ 0 |  |  |
| `legacy.quality_structure[].offense` | 整數 | 攻擊詞綴數。 |  | ≥ 0 |  |  |
| `legacy.quality_structure[].defense` | 整數 | 防禦詞綴數。 |  | ≥ 0 |  |  |
| `legacy.quality_structure[].legendary` | 布林 | 是否有傳說詞綴（指定技能傷害）。 |  |  |  |  |
| `legacy.affixes` | 陣列 | 詞綴表。數值在 Tier 1 的 min～max 以 step 為間隔均勻取值，再乘階級成長。 |  |  |  |  |
| `legacy.affixes[].id` | 字串 | 詞綴 ID。 |  |  |  |  |
| `legacy.affixes[].group` | 選項 | 組別：main、offense、defense、legendary。 |  | `main`、`offense`、`defense`、`legendary` |  |  |
| `legacy.affixes[].stat` | 字串 | 加成的數值（StatIds；skill_damage 是指定技能傷害）。 |  |  |  |  |
| `legacy.affixes[].min` | 數字 | Tier 1 的最小值。 |  | ≥ 0 |  |  |
| `legacy.affixes[].max` | 數字 | Tier 1 的最大值。 |  | ≥ 0 |  |  |
| `legacy.affixes[].step` | 數字 | 取值的間隔。 |  | ≥ 0 |  |  |
| `legacy.affixes[].classes` | 陣列 | 只出現在這些職業。 |  |  |  |  |
| `legacy.affixes[].slots` | 陣列 | 只出現在這些部位。 |  |  |  |  |
| `legacy.affixes[].weapon_classes` | 陣列 | 武器部位只出現在這些武器類別。 |  |  |  |  |
| `legacy.affixes[].tier_scaled` | 布林 | 是否隨階級成長（預設是）。 |  |  |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.gear` | 物件 | 裝備的階級、戰備值、卡片插槽與精煉。 |  |  |  |  |
| `balance.gear.tier_count` | 整數 | 裝備階級數。 |  | ≥ 1 |  |  |
| `balance.gear.base_tier_growth` | 數字 | 基礎數值每升一階的成長（Tier n = Tier 1 × (1 + 成長 × (n − 1))）。 |  | ≥ 0 |  | S1.9-02（規格值 0.1，閘門鎖住） |
| `balance.gear.affix_tier_growth` | 數字 | 詞綴數值每升一階的成長。 |  | ≥ 0 | 調高 → 高階裝備的詞綴更強。 |  |
| `balance.gear.gs_per_tier` | 數字 | 戰備值：每階級。 |  | ≥ 0 |  |  |
| `balance.gear.gs_per_refine` | 數字 | 戰備值：每精煉等級。 |  | ≥ 0 |  |  |
| `balance.gear.quality_gs_coefficients` | 陣列 | 戰備值的品質係數（依序普通 … 傳說）。 |  | 5 筆 |  |  |
| `balance.gear.blocks_shield_gs_multiplier` | 數字 | 佔用盾牌欄的武器的戰備值倍率。 |  | ≥ 0 |  |  |
| `balance.gear.card_slots` | 陣列 | 各品質的卡片插槽數（SX-48：傳說 3）。 |  | 5 筆 |  |  |
| `balance.gear.card_gs_by_rank` | 物件 | 鑲上的卡片加在單件戰備值上的值，依卡片怪物的階級（normal 一般怪、miniboss 頭目、boss 災主）。不加在賣價上。 |  |  | 調高 → 插卡對 GS 的影響變大。 | SX-48 |
| `balance.gear.refine_base_bonus` | 數字 | 每精煉等級的基礎數值加成（比例）。 |  | ≥ 0 |  |  |
| `balance.gear.weapon_power_by_quality` | 陣列 | 武器的 ATK／MATK 依品質乘的倍率（普通 … 傳說）。 |  | 5 筆 | 傳說武器的倍率調高 → 刷高品質武器更值得。 | S1.9-04 |
| `balance.gear.max_refine` | 整數 | 最高精煉等級。 |  | ≥ 0 |  |  |
| `balance.gear.max_same_stat` | 整數 | 附加能力：同一件裝備的同一個數值最多出現幾次（第 4 行的傳說池不能和前三行重複，另外檢查）。 |  | ≥ 1 | 調成 1 → 每一行都是不同的數值；調高 → 容易疊出單一數值很高的裝備。 | SX-39 |

### 外觀（灰盒）

data/engine/appearance.json：玩家角色的灰盒外觀選項（建立角色、主城、遠征），以及怪物的外框（EnemyView）。

- 資料檔：`data/engine/appearance.json`；schema：`docs/schema/appearance.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `genders` | 陣列 | 性別與各自的髮型。 |  | 1～∞ 筆 |  |  |
| `genders[].id` | 字串 | 性別 ID（存檔與翻譯表用）。 |  |  |  |  |
| `genders[].hair_styles` | 陣列 | 髮型清單（建立角色時依序切換）。 |  | 1～∞ 筆 |  |  |
| `genders[].hair_styles[].id` | 字串 | 髮型 ID。 |  |  |  |  |
| `genders[].hair_styles[].parts` | 陣列 | 組成髮型的幾何體（GreyboxAvatar.build_part），座標以頭部中心為原點。 |  | 1～∞ 筆 |  |  |
| `genders[].hair_styles[].parts[].mesh` | 選項 | 幾何體種類；其他值畫成球。 |  | `sphere`、`hemisphere`、`box`、`cylinder`、`cone`、`capsule`、`torus` |  |  |
| `genders[].hair_styles[].parts[].size` | 陣列 | 尺寸：球與半球 [半徑]；方塊 [x, y, z]；圓柱與圓錐 [半徑, 高]；膠囊 [半徑, 高]；環 [內半徑, 外半徑]。 | 公尺 | 1～3 筆 |  |  |
| `genders[].hair_styles[].parts[].offset` | 陣列 | 位置偏移（公尺）。 |  | 0～3 筆 |  |  |
| `genders[].hair_styles[].parts[].rotation` | 陣列 | 旋轉（度，XYZ）。 |  | 0～3 筆 |  |  |
| `hair_colors` | 陣列 | 可選的髮色。 |  | 1～∞ 筆 |  |  |
| `outfit_colors` | 陣列 | 可選的服裝顏色。 |  | 1～∞ 筆 |  |  |
| `skin_color` | 字串 | 膚色（固定）。 |  |  |  |  |
| `default_hair_color` | 整數 | 建立角色時預設的髮色（hair_colors 的索引）。 |  | ≥ 0 |  |  |
| `default_outfit_color` | 整數 | 建立角色時預設的服裝顏色（outfit_colors 的索引）。 |  | ≥ 0 |  |  |
| `damage_number_affinity` | 物件 | 屬性相剋的傷害數字（SX-38，03-formulas.md 第 26 節）：打到弱點與被剋的顏色與大小（倍數；一般數字是 1）。爆擊優先：爆擊的一下照爆擊的樣子。 |  |  |  | SX-38 |
| `damage_number_affinity.weak_color` | 字串 | 打到弱點（相剋 > 1）。 |  |  |  |  |
| `damage_number_affinity.weak_scale` | 數字 | 打到弱點的大小倍數。 |  | ≥ 0.1 |  |  |
| `damage_number_affinity.resisted_color` | 字串 | 被剋（相剋 < 1）。 |  |  |  |  |
| `damage_number_affinity.resisted_scale` | 數字 | 被剋的大小倍數。 |  | ≥ 0.1 |  |  |
| `damage_number_voided` | 物件 | 被頭目的階段門檻或換階段演出整下擋掉的傷害數字（SX-40，03-formulas.md 第 29 節）：照原數值顯示，顏色與大小（倍數）。比被剋的灰更暗，兩者分得開。 |  |  |  | SX-40 |
| `damage_number_voided.color` | 字串 | 數字顏色。 |  |  |  |  |
| `damage_number_voided.scale` | 數字 | 大小倍數（一般數字是 1）。 |  | ≥ 0.1 |  |  |
| `enemy_outline` | 物件 | 怪物的外框（第二道材質，只畫在輪廓外圍）。沒列出的階級沒有外框。 |  |  |  |  |
| `enemy_outline.ranks` | 物件 | 依階級（EnemyManager.RANK_IDS）的外框。 |  |  |  |  |
| `enemy_outline.ranks.elite` | 物件 | 菁英。 |  |  |  |  |
| `enemy_outline.ranks.elite.color` | 字串 | 外框顏色。 |  |  |  |  |
| `enemy_outline.ranks.elite.width` | 數字 | 外框寬度（模型沿法線往外推的距離，公尺）。 | 公尺 | 0～1 | 調高 → 外框更粗、更好認，但怪擠在一起時外框會互相蓋住。 |  |
| `enemy_outline.ranks.elite.pulse_min` | 數字 | 脈動時亮度的下限（0～1，上限是 1）；缺少時是 1 = 不變暗。 |  | 0～1 |  |  |
| `enemy_outline.ranks.elite.pulse_period` | 數字 | 脈動週期（秒）；缺少或 0 = 不脈動。 | 秒 | ≥ 0 |  |  |
| `enemy_outline.ranks.miniboss` | 物件 | 頭目。 |  |  |  |  |
| `enemy_outline.ranks.miniboss.color` | 字串 | 外框顏色。 |  |  |  |  |
| `enemy_outline.ranks.miniboss.width` | 數字 | 外框寬度（模型沿法線往外推的距離，公尺）。 | 公尺 | 0～1 | 調高 → 外框更粗、更好認，但怪擠在一起時外框會互相蓋住。 |  |
| `enemy_outline.ranks.miniboss.pulse_min` | 數字 | 脈動時亮度的下限（0～1，上限是 1）；缺少時是 1 = 不變暗。 |  | 0～1 |  |  |
| `enemy_outline.ranks.miniboss.pulse_period` | 數字 | 脈動週期（秒）；缺少或 0 = 不脈動。 | 秒 | ≥ 0 |  |  |
| `enemy_outline.ranks.boss` | 物件 | 災主。 |  |  |  |  |
| `enemy_outline.ranks.boss.color` | 字串 | 外框顏色。 |  |  |  |  |
| `enemy_outline.ranks.boss.width` | 數字 | 外框寬度（模型沿法線往外推的距離，公尺）。 | 公尺 | 0～1 | 調高 → 外框更粗、更好認，但怪擠在一起時外框會互相蓋住。 |  |
| `enemy_outline.ranks.boss.pulse_min` | 數字 | 脈動時亮度的下限（0～1，上限是 1）；缺少時是 1 = 不變暗。 |  | 0～1 |  |  |
| `enemy_outline.ranks.boss.pulse_period` | 數字 | 脈動週期（秒）；缺少或 0 = 不脈動。 | 秒 | ≥ 0 |  |  |
| `enemy_outline.windup_color` | 字串 | 出招預備時外框往這個顏色混。 |  |  |  |  |
| `enemy_outline.windup_mix` | 數字 | 出招預備時往 windup_color 混的比例（0 = 不變、1 = 完全變成 windup_color）。 |  | 0～1 | 調高 → 出招前的外框變化更明顯。 |  |
| `enemy_outline.windup_width_scale` | 數字 | 出招預備時外框寬度的倍數。 |  | ≥ 1 | 調高 → 出招前外框更粗。 |  |
| `enemy_outline.windup_scale` | 數字 | 頭目與災主出招預備時身體縮放脈動的上限（從 1 開始，在 1～這個值之間來回；SX-20 預讀）。 |  | 1～1.5 | 調高 → 預備時身體脹得更明顯；太大會蓋住預警範圍的邊。 | SX-20 |
| `enemy_outline.windup_pulse_period` | 數字 | 預備時身體縮放脈動的週期；0 = 不脈動。 | 秒 | ≥ 0 | 調低 → 脈動更急促。 |  |
| `enemy_outline.transition_color` | 字串 | 頭目換階段站定演出時外框閃爍到的顏色（SX-20）。 |  |  |  |  |
| `enemy_outline.transition_flash_period` | 數字 | 換階段演出時外框閃爍的週期；0 = 不閃。 | 秒 | ≥ 0 | 調低 → 閃得更快、更顯眼。 |  |
| `enemy_outline.transition_width_scale` | 數字 | 換階段演出時外框寬度的倍數。 |  | ≥ 1 | 調高 → 換階段時外框更粗。 |  |
| `boss_tell` | 物件 | 頭目連續技的起手預告（SX-20 預讀）：起手預告期間頭頂的符文閃光（灰盒是一片面向鏡頭的方形）。 |  |  |  | SX-20 |
| `boss_tell.color` | 字串 | 符文的顏色。 |  |  |  |  |
| `boss_tell.size` | 數字 | 符文的邊長。 | 公尺 | 0.1～5 | 調高 → 起手預告更顯眼。 |  |
| `boss_tell.height` | 數字 | 符文離頭頂的高度。 | 公尺 | 0～5 |  |  |
| `boss_tell.flashes` | 整數 | 起手預告期間閃幾下（亮度從 0 到 1 再回 0 算一下）。 |  | 1～6 |  |  |
| `mud_pool` | 物件 | 死後泥坑（特性 mud_death_pool）的灰盒：貼地的深色圓盤，最後 fade_time 秒淡出。 |  |  |  | SX-50 |
| `mud_pool.color` | 字串 | 泥坑的顏色。 |  |  |  |  |
| `mud_pool.alpha` | 數字 | 泥坑的不透明度。 |  | 0～1 |  |  |
| `mud_pool.fade_time` | 數字 | 消失前淡出的秒數。 | 秒 | 0～5 |  |  |

### 素質與衍生數值

data/stats/attributes.json：加點規則與素質換算的算式（FormulaSet 求值，寫法見 data/README.md「算式」）。算式本身由 test_gate_formulas 檢查能解析、只用認得的輸入。

- 資料檔：`data/stats/attributes.json`；schema：`docs/schema/attributes.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.attributes` | 物件 | 加點規則（03-formulas.md 第 1 節）。 |  |  |  |  |
| `balance.attributes.initial_value` | 整數 | 每項素質的初始值。 |  | ≥ 1 |  |  |
| `balance.attributes.max_value` | 整數 | 每項素質的上限。 |  | ≥ 1 |  |  |
| `balance.attributes.creation_points` | 整數 | 創角時可分配的素質點。 |  | ≥ 0 |  |  |
| `balance.attributes.point_cost` | 字串 | 算式：素質從 value 升到 value + 1 要花的素質點（輸入 value）。 |  |  |  |  |
| `balance.attributes.points_per_level` | 字串 | 算式：Base 升到 level 時得到的素質點（輸入 level）。 |  |  |  |  |
| `balance.attributes.reset_silver` | 數字 | 重置素質一次收的碎銀（固定，不論返還幾點）。 |  | ≥ 0 |  |  |
| `balance.attribute_formulas` | 物件 | 素質換算成角色數值的算式（03-formulas.md 第 2～8、10 節）。每條都可用六項素質 strength、agility、vitality、intelligence、dexterity、luck。上限不寫在這裡（curves.json 的 caps）。 |  |  |  |  |
| `balance.attribute_formulas.atk_melee` | 字串 | 近戰武器的 ATK（另有輸入 equipment_atk）。 |  |  |  | S1.7-01 |
| `balance.attribute_formulas.atk_ranged` | 字串 | 遠程武器的 ATK（另有輸入 equipment_atk）。 |  |  |  | S1.7-05 |
| `balance.attribute_formulas.matk` | 字串 | MATK（另有輸入 equipment_matk）。 |  |  |  |  |
| `balance.attribute_formulas.haste` | 字串 | 急速點數（另有輸入 bonus：其他來源的急速）。 |  |  |  |  |
| `balance.attribute_formulas.crit_rate` | 字串 | 爆擊率（比例；另有輸入 bonus），上限 caps.crit_rate。 |  |  |  |  |
| `balance.attribute_formulas.double_cast_rate` | 字串 | 二重詠唱機率（比例；另有輸入 bonus），上限 caps.double_cast_rate。 |  |  |  |  |
| `balance.attribute_formulas.evasion_rate` | 字串 | 迴避率（比例；另有輸入 bonus），上限 caps.evasion。 |  |  |  |  |
| `balance.attribute_formulas.max_hp` | 字串 | 最大 HP（另有輸入 class_base、class_growth、base_level、flat_bonus、hp_pct_bonus）。 |  |  |  |  |
| `balance.attribute_formulas.regen` | 字串 | 每秒自然回復（另有輸入 bonus）。 |  |  |  |  |
| `balance.attribute_formulas.heal_multiplier` | 字串 | 治療量倍率（烤肉等）。 |  |  |  |  |
| `balance.attribute_formulas.attack_interval` | 字串 | 普攻間隔（秒；另有輸入 weapon_interval、haste）。 |  |  |  |  |
| `balance.attribute_formulas.cast_time_single` | 字串 | 單體技能的詠唱時間（秒；另有輸入 base_cast、cast_speed）。 |  |  |  |  |
| `balance.attribute_formulas.cast_time_area` | 字串 | 範圍技能的詠唱時間（秒；另有輸入 base_cast、cast_speed）。 |  |  |  |  |
| `balance.combat_stats` | 物件 | 戰鬥數值的常數。 |  |  |  |  |
| `balance.combat_stats.crit_damage_base` | 數字 | 爆擊傷害倍率的基礎值（1.5 = 150%）。 |  | ≥ 1 | 調高 → 爆擊流更強。 |  |
| `balance.combat_stats.crit_overflow_ratio` | 數字 | 溢位爆傷（M-51.1）：這一下的總爆擊率（面板＋技能加成＋必爆的 1.0）超過 100% 的部分，每 1 換成這麼多的爆擊傷害倍率（1.5 = 每 +1% 爆擊率換 +1.5% 爆傷）。沒寫 = 0（不轉換）。 |  | ≥ 0 | 調高 → 必爆（破陣、碎冰）與爆擊率堆過 100% 的構築更強。 |  |

### 鏡頭與邏輯視野

data/engine/camera.json：戰鬥與主城的環繞鏡頭（主城可用 world/hub.json 的 camera 覆寫），以及生怪用的邏輯視野。右鍵拖曳轉 yaw 與俯角、滾輪縮放、中鍵或 Home 重設、Q／E 旋轉。俯角與距離的範圍是允許的鏡頭姿勢；距離另有依俯角的上限（CameraMath.max_distance：16:9 平地上，鏡頭照到的地面要在邏輯視野外推 spawner.view_margin 之內；docs/reports/3d-terrain-evaluation.md 第 3.4 節的距離上限表）。

- 資料檔：`data/engine/camera.json`；schema：`docs/schema/camera.schema.json`
- 規格：D-20

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.camera` | 物件 | 鏡頭參數與邏輯視野。 |  |  |  |  |
| `balance.camera.pitch_deg` | 數字 | 預設俯角（0 = 水平、90 = 正上方；重設回到這裡），要在 pitch_min_deg～pitch_max_deg 內。 | 度 | 40～70 | 調低 → 看得更遠、更有臨場感，但能拉遠的距離變小；調高 → 接近正上方俯視。 |  |
| `balance.camera.pitch_min_deg` | 數字 | 玩家能壓到的最低俯角。低於 40° 時距離上限小於 24 公尺，不可行（評估報告第 3.4 節的表）。 | 度 | 40～70 | 調低 → 可以看得更平、更遠，但那時能拉遠的距離很小。 |  |
| `balance.camera.pitch_max_deg` | 數字 | 玩家能抬到的最高俯角。 | 度 | 40～70 | 調高 → 可以更接近正上方俯視。 |  |
| `balance.camera.fov_deg` | 數字 | 垂直視角（Camera3D 預設 keep_aspect 固定高度，水平視角由長寬比推得）。 | 度 | 1～60 | 調大 → 畫面照到的地面變大，距離上限變小、透視變形變明顯。 |  |
| `balance.camera.distance` | 數字 | 預設的鏡頭到焦點距離（重設回到這裡），要在 distance_min～distance_max 內；實際距離 = min(使用者距離, 依俯角的上限)。 | 公尺 | 24～45 | 調大 → 畫面照到更多地面、角色變小；超過該俯角的上限時以上限為準（55° 是 42.2 公尺）。 |  |
| `balance.camera.distance_min` | 數字 | 滾輪能拉近到的距離。 | 公尺 | 24～45 | 調小 → 可以拉得更近、角色更大，但看得到的範圍很小。 |  |
| `balance.camera.distance_max` | 數字 | 滾輪能拉遠到的距離（依俯角的上限另外再限制）。45 公尺時 70° 的畫面遠端離鏡頭約 50 公尺，在陰影距離內。 | 公尺 | 24～45 | 調大 → 高俯角時可以看得更廣，但畫面遠端可能超出陰影距離。 |  |
| `balance.camera.orbit_sensitivity` | 數字 | 右鍵拖曳的靈敏度（yaw 與俯角共用），以螢幕像素計，不受介面縮放影響。 | 度／像素 | ≥ 0.01 | 調大 → 拖一點點就轉很多。 |  |
| `balance.camera.zoom_step` | 數字 | 滾輪一格改變的使用者距離。 | 公尺 | ≥ 0.01 | 調大 → 縮放比較快、比較跳。 |  |
| `balance.camera.rotate_speed` | 數字 | 按住 Q／E 時鏡頭水平旋轉的速度。 | 度／秒 | ≥ 0.01 | 調大 → 鍵盤旋轉比較快。 |  |
| `balance.camera.follow_rate` | 數字 | 跟隨速率：每幀靠近 1 − e^(−速率 × 幀時間) 的比例，與幀率無關。 | 每秒 | ≥ 0.1 | 調大 → 鏡頭跟得更緊；調小 → 更平滑但玩家會偏離畫面中心。 |  |
| `balance.camera.logic_view_half` | 陣列 | 邏輯視野的 [半寬, 半高]（以鏡頭焦點為中心、跟著 yaw 旋轉的矩形；無頭模式以玩家為中心）。生怪、回收、事件與頭目的「畫面外」都以它為準。唯一的來源：程式與測試都由 ViewFrame.half_from 讀。 | 公尺 | 2 筆 | 調大 → 怪生得更遠、走更久才到，節奏變慢（凍結基準與平衡矩陣都用它）；調小 → 剛生的怪可能入鏡。 |  |
| `balance.camera.shake_strength` | 數字 | 頭目換階段時鏡頭震動的幅度（SX-20；只移動鏡頭本身，不動焦點與邏輯視野）。沒寫或 0 = 不震。 | 公尺 | 0～2 | 調大 → 換階段更有衝擊感，但太大會看不清預警。 | SX-20 |
| `balance.camera.shake_time` | 數字 | 鏡頭震動的長度（幅度線性減到 0）。 | 秒 | 0～2 |  |  |

### 職業

data/classes/ 的 1 轉職業檔（劍士、魔法師；2 轉職業見 promotions.schema.json）：職業本身的基礎數值、初始配置、灰盒外觀、閃避（衝刺／瞬移），以及普攻的被動。同資料夾的 player.json 是玩家共用的平衡區段，不歸這個 schema。閃避的跨欄位規則（距離、冷卻 > 0；衝刺的時間 > 0、瞬移的時間 = 0）在 tests/gates/data_rules.gd。

- 資料檔：`data/classes/swordsman.json`、`data/classes/mage.json`；schema：`docs/schema/classes.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `order` | 整數 | 選角畫面的順序（小的在前）。 |  | ≥ 0 |  |  |
| `class` | 物件 | 職業資料。 |  |  |  |  |
| `class.id` | 字串 | 職業 ID。 |  |  |  |  |
| `class.name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `class.desc` | 字串 | 選角畫面的說明（同步到翻譯表）。 |  |  |  |  |
| `class.job_tier` | 選項 | 職業階段：1 轉職業固定是 1。 |  | `1` |  |  |
| `class.active_slots` | 整數 | 主動技能欄的格數（普攻另計；S1.5-03）。 | 格 | ≥ 1 | 調大 → 一局能帶更多技能，強化卡會分散到更多技能。 |  |
| `class.innate_skills` | 陣列 | 初始已習得的基礎技能（不耗天賦點），一條天賦分支一個；天賦頁頂端顯示用。 |  | 3 筆 |  |  |
| `class.innate_skills[].branch` | 字串 | 天賦分支 ID。 |  |  |  |  |
| `class.innate_skills[].id` | 字串 | 技能 ID（is_basic_skill）。 |  |  |  |  |
| `class.attack_type` | 選項 | 沒有武器時的近戰／遠程（有武器時依武器類別，weapons.json 的 weapon_classes）。 |  | `melee`、`ranged` |  |  |
| `class.default_weapon` | 字串 | 沒有裝備武器時的武器類別（weapons.json 的 weapon_classes 的鍵）。 |  |  |  |  |
| `class.base_hp` | 數字 | 最大 HP 算式（attributes.json 的 max_hp）的職業基礎值。 | HP | ≥ 1 | 調高 → 前期更耐打；後期 VIT 與等級的比重較大，影響漸小。 | 03-formulas.md 第 8 節 |
| `class.hp_per_base_level` | 數字 | 每一級 Base 等級加的最大 HP。 | HP | ≥ 0 | 調高 → 等級越高越耐打。 |  |
| `class.base_armor` | 數字 | 職業本身的 DEF（加在裝備之前）。 | DEF | ≥ 0 | 調高 → 承受的傷害變少（DEF 的減傷曲線見 combat.json）。 |  |
| `class.default_attributes` | 物件 | 新角色的六項素質。 |  |  |  |  |
| `class.default_attributes.str` | 整數 | 力量。 |  | ≥ 1 |  |  |
| `class.default_attributes.agi` | 整數 | 敏捷。 |  | ≥ 1 |  |  |
| `class.default_attributes.vit` | 整數 | 體力。 |  | ≥ 1 |  |  |
| `class.default_attributes.int` | 整數 | 智力。 |  | ≥ 1 |  |  |
| `class.default_attributes.dex` | 整數 | 靈巧。 |  | ≥ 1 |  |  |
| `class.default_attributes.luk` | 整數 | 幸運。 |  | ≥ 1 |  |  |
| `class.starter_gear` | 陣列 | 新角色的初始裝備（Tier 1、普通、數值固定）。 |  |  |  |  |
| `class.starter_gear[].base` | 字串 | 裝備底材 ID（eq_）。 |  |  |  |  |
| `class.starter_gear[].value` | 數字 | 主數值（武器是 ATK 或 MATK，防具是 DEF 等）。 |  | ≥ 0 |  |  |
| `class.pre_talent_unlocked_skills` | 陣列 | 還沒點天賦就能在升級卡抽到的技能 ID。 |  |  |  |  |
| `class.greybox_body_color` | 字串 | 灰盒角色身體的顏色（十六進位 RGB）。 |  |  |  |  |
| `class.greybox_weapon_color` | 字串 | 灰盒武器的顏色（十六進位 RGB）。 |  |  |  |  |
| `class.greybox_weapon_size` | 陣列 | 灰盒武器方塊的大小（公尺，x、y、z）。 |  | 3 筆 |  |  |
| `class.pre_talent_passives` | 物件 | 沒有登入角色（直接開遠征場景、情境）時暫用的普攻被動（被動 ID → 等級；有角色時由天賦給）。 |  |  |  |  |
| `class.basic_attack` | 字串 | 普攻的技能 ID。 |  |  |  |  |
| `class.cast_bars` | 布林 | 是否顯示施法條（SX-21）。 |  |  |  |  |
| `class.default_start_skill` | 字串 | 新角色的起始技能 ID。 |  |  |  |  |
| `class.default_shield` | 布林 | 沒有裝備時是否當作有盾（測試資料用；除錯面板可切換）。 |  |  |  |  |
| `class.cast_light` | 布林 | 普攻時在玩家位置產生動態光源（S1.2-06，礦坑的暗處用）。 |  |  |  |  |
| `class.cast_light_color` | 字串 | 普攻光源的顏色（十六進位 RGB；沒寫是白色）。 |  |  |  |  |
| `class.dodge` | 物件 | 閃避（SX-37，D-22）：空白鍵或左 Shift。劍士衝刺、魔法師瞬移，按下後 invulnerable 秒內無敵（只擋傷害，定身、緩速照樣生效）；冷卻不吃急速。方向照移動輸入，沒有輸入時照面向，點地移動中照目前的移動方向。定身中不能用。 |  |  |  | 03-formulas.md 第 25 節 |
| `class.dodge.kind` | 選項 | dash = 衝刺（在 duration 秒內移動，碰到障礙物貼邊滑）；blink = 瞬移（瞬間到落點，路徑被障礙物或地圖邊界擋住就停在擋住之前；臉貼著牆時留在原地，照樣進冷卻與無敵）。 |  | `dash`、`blink` |  |  |
| `class.dodge.distance` | 數字 | 位移距離（固定，不受移速、緩速、水坑影響）。 | 公尺 | ≥ 0 | 調大 → 一次逃得更遠；太大會讓預警形同虛設。 |  |
| `class.dodge.duration` | 數字 | 衝刺花的時間（瞬移是 0）。 | 秒 | ≥ 0 | 調大 → 衝刺變慢、比較看得清楚，但比較容易在途中被打到。 |  |
| `class.dodge.cooldown` | 數字 | 冷卻（不吃急速；選卡與暫停時不倒數）。 | 秒 | ≥ 0 | 調小 → 更常閃避，預警與包圍的威脅變小。 |  |
| `class.dodge.invulnerable` | 數字 | 無敵時間，從按下的那一刻起算：接觸、投射物、預警、地圖危險、持續傷害都不扣 HP、不算被打中；定身、緩速照樣上身（那一下不給持續傷害）。0 = 沒有無敵；要比 cooldown 短（dodge_problems 檢查）。 | 秒 | ≥ 0 | 調大 → 閃避更能穿過攻擊；太大會讓預警與包圍形同虛設。 |  |
| `passives` | 陣列 | 普攻的被動（天賦點出來後生效）。 |  |  |  |  |
| `passives[].id` | 字串 | 被動 ID（passive_）。 |  |  |  |  |
| `passives[].class` | 字串 | 所屬職業 ID。 |  |  |  |  |
| `passives[].branch` | 字串 | 所屬天賦分支 ID。 |  |  |  |  |
| `passives[].skill` | 字串 | 作用的普攻技能 ID。 |  |  |  |  |
| `passives[].effect` | 選項 | 效果種類：cleave = 橫掃旁邊的敵人；pierce = 普攻穿透。 |  | `cleave`、`pierce` |  |  |
| `passives[].max_level` | 整數 | 最高等級。 |  | ≥ 1 |  |  |
| `passives[].values` | 陣列 | 各等級的數值（cleave 是橫掃的傷害比例，pierce 是加上的穿透機率）。 |  |  |  |  |
| `passives[].arc_deg` | 數字 | 橫掃的扇形角度（cleave 用）。 | 度 | 0～360 |  |  |

### 戰鬥常數

data/stats/combat.json：揮砍顯示與異常狀態的共用常數。

- 資料檔：`data/stats/combat.json`；schema：`docs/schema/combat.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.combat` | 物件 | 戰鬥的呈現常數。 |  |  |  |  |
| `balance.combat.swing_show_time` | 數字 | 揮砍特效顯示的秒數。 |  | ≥ 0 |  |  |
| `balance.statuses` | 物件 | 異常狀態的共用常數（03-formulas.md 第 19 節）。 |  |  |  |  |
| `balance.statuses.dot_tick_interval` | 數字 | 持續傷害每跳的基礎間隔（秒；急速 0 時）。 |  | ≥ 0.01 |  |  |
| `balance.statuses.dot_haste_factor` | 數字 | 跳傷間隔吃急速的係數（M-37）：間隔 = 基礎 ÷ (1 + 係數 × 急速 ÷ 100)。沒寫 = 0（不吃急速）。 |  | ≥ 0 | 調高 → 急速讓持續傷害跳得更快。 |  |
| `balance.statuses.dot_tick_min` | 數字 | 跳傷間隔的下限（秒）。沒寫 = 0。 |  | ≥ 0 |  |  |
| `balance.statuses.dot_max_stacks` | 整數 | 每一系持續傷害最多疊幾層（M-37）。沒寫 = 1（不疊層）。 |  | ≥ 1 | 調高 → 疊層流的上限更高。 |  |
| `balance.statuses.dot_stack_bonus` | 數字 | 每多 1 層，跳傷 + 這個比例（0.2 = 10 層 2.8 倍）。沒寫 = 0。 |  | ≥ 0 | 調高 → 疊滿層的跳傷更高。 |  |
| `balance.statuses.frostbite_slow_per_stack` | 數字 | 凍傷每層的緩速比例（0.01 = 每層慢 1%），和冰系的緩速分開相乘。沒寫 = 0。 |  | 0～0.1 |  |  |
| `balance.statuses.dots` | 物件 | 4 系持續傷害的狀態倍率（× 最高的未爆擊直擊傷害）與持續時間；技能 on_hit 的 multiplier、duration 加在這上面。沒寫的系 = 0（技能自己給）。 |  |  |  |  |
| `balance.statuses.dots.burn` | 物件 | 燃燒。 |  |  |  |  |
| `balance.statuses.dots.burn.ratio` | 數字 | 燃燒的狀態倍率（單層每跳 × 基準傷害）。 |  | ≥ 0 | 調高 → 燃燒的跳傷更高。 |  |
| `balance.statuses.dots.burn.duration` | 數字 | 燃燒的持續時間（秒）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.burn.burst_ratio` | 數字 | 燃燒爆燃：陣亡或疊滿時，剩餘總傷（每跳 × 剩餘時間 ÷ 跳傷間隔）的這個比例打到半徑內的怪。 |  | ≥ 0 | 調高 → 爆燃更痛。 |  |
| `balance.statuses.dots.burn.burst_radius` | 數字 | 燃燒爆燃的半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.burn.full_stacks_removed` | 整數 | 疊滿爆燃後扣掉的層數（整數）。 |  | ≥ 0 | 調高 → 要再疊更多層才會再爆。 |  |
| `balance.statuses.dots.bleed` | 物件 | 流血。 |  |  |  |  |
| `balance.statuses.dots.bleed.ratio` | 數字 | 流血的狀態倍率（單層每跳 × 基準傷害）。 |  | ≥ 0 | 調高 → 流血的跳傷更高。 |  |
| `balance.statuses.dots.bleed.duration` | 數字 | 流血的持續時間（秒）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.bleed.boss_or_moving_bonus` | 數字 | 流血對頭目、災主或正在移動的怪，每跳的加成（比例）。 |  | ≥ 0 | 調高 → 流血打頭目與移動中的怪更痛。 |  |
| `balance.statuses.dots.bleed.burst_ratio` | 數字 | 流血陣亡血爆：剩餘總傷的這個比例濺到半徑內。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.bleed.burst_radius` | 數字 | 血爆的半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.bleed.burst_stacks` | 整數 | 血爆附加給半徑內每隻怪的流血層數（整數）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.poison` | 物件 | 凋零。 |  |  |  |  |
| `balance.statuses.dots.poison.ratio` | 數字 | 凋零的狀態倍率（單層每跳 × 基準傷害）。 |  | ≥ 0 | 調高 → 凋零的跳傷更高。 |  |
| `balance.statuses.dots.poison.duration` | 數字 | 凋零的持續時間（秒）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.poison.enemy_damage_per_stack` | 數字 | 凋零每層讓怪造成的傷害降低的比例。 |  | ≥ 0 | 調高 → 凋零的怪打人更不痛。 |  |
| `balance.statuses.dots.poison.boss_damage_factor` | 數字 | 頭目、災主的降傷 × 這個倍率。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.poison.spread_radius` | 數字 | 凋零陣亡傳染的半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.poison.spread_targets` | 整數 | 凋零陣亡時傳給最近的幾隻（整數）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.frostbite` | 物件 | 凍傷。 |  |  |  |  |
| `balance.statuses.dots.frostbite.ratio` | 數字 | 凍傷的狀態倍率（單層每跳 × 基準傷害）。 |  | ≥ 0 | 調高 → 凍傷的跳傷更高。 |  |
| `balance.statuses.dots.frostbite.duration` | 數字 | 凍傷的持續時間（秒）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.frostbite.frozen_stacks` | 整數 | 凍傷達這個層數起，天賦碎冰、裂冰視同凍結（M-44 第 3 點④；不會真的凍住）。沒寫 = 0（只看真的凍結）。 |  | ≥ 0 | 調低 → 碎冰必爆、裂冰加傷更早成立（對免疫凍結的頭目也有效）。 |  |
| `balance.statuses.dots.frostbite.full_freeze` | 數字 | 凍傷疊滿時凍結的秒數（吃控制抗性；免疫的不凍）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.frostbite.burst_radius` | 數字 | 凍傷疊滿的寒霜碎裂波半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.statuses.dots.frostbite.burst_matk` | 數字 | 寒霜碎裂波的 MATK 倍率（會爆擊、吃溢位爆傷與碎冰）。 |  | ≥ 0 | 調高 → 碎裂波更痛。 |  |
| `balance.statuses.knockback_duration` | 數字 | 擊退的位移時間（秒）。 |  | ≥ 0 |  |  |
| `balance.statuses.max_knock_step_ratio` | 數字 | 擊退每一步最多移動擊退距離的比例（避免穿牆）。 |  | 0～1 |  |  |

### 收益遞減曲線與硬上限

data/stats/curves.json：所有收益遞減曲線（curves）與硬上限（caps）。曲線的計算在 core/curves.gd，上限在 core/stats/stat_caps.gd。

- 資料檔：`data/stats/curves.json`；schema：`docs/schema/curves.schema.json`
- 規格：SX-25

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.curves` | 物件 | 收益遞減曲線。每條是 {type, 參數…}；所有來源加總後過一次曲線。 |  |  |  |  |
| `balance.curves.attribute` | 物件 | 素質的有效點數：有效 = 曲線(點數)。linear = 不遞減。 |  |  | 改成 soft_cap 時，超過門檻的素質點收益變小；門檻越低、上限越低，堆單一素質越不划算。 | SX-26 |
| `balance.curves.attribute.type` | 選項 | 種類（同 curve）。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.attribute.threshold` | 數字 | soft_cap 開始遞減的素質點數。 |  | ≥ 0 |  |  |
| `balance.curves.attribute.cap` | 數字 | soft_cap 趨近的有效點數上限。 |  | ≥ 0 |  |  |
| `balance.curves.attribute.source` | 選項 | 曲線套在哪裡：total = 配點 + 加成一起過曲線；allocated = 只有配點過曲線，再加回加成。 |  | `total`、`allocated` |  |  |
| `balance.curves.cooldown` | 物件 | 冷卻：剩餘比例 = 1 / (1 + 急速 / base)；冷卻卡的點數依 card_points 併入急速或走舊的縮減曲線。 |  |  |  | S1.7-08、D-14 |
| `balance.curves.cooldown.type` | 選項 | 種類，固定 inverse。 |  | `inverse` |  |  |
| `balance.curves.cooldown.base` | 數字 | 急速的基準 B：剩餘冷卻 = 1 / (1 + 急速 / B)。 |  | ≥ 1 | 調大 → 同樣的急速縮得更少。 |  |
| `balance.curves.cooldown.card_points` | 選項 | 冷卻卡的點數：haste_pool = 加進這個技能的急速；separate = 舊的獨立縮減曲線（separate_cap、separate_half）。 |  | `haste_pool`、`separate` |  |  |
| `balance.curves.cooldown.separate_cap` | 數字 | separate 模式：冷卻縮減點數最多縮減的比例。 |  | 0～1 |  |  |
| `balance.curves.cooldown.separate_half` | 數字 | separate 模式：縮減到上限一半所需的點數。 |  | ≥ 0 |  |  |
| `balance.curves.def` | 物件 | 裝備 DEF% = DEF / (DEF + constant)。 |  |  | constant 調小 → 同樣的 DEF 減傷更多（DEF 堆疊更強）；調大 → DEF 更不值錢。 | S1.7-10 |
| `balance.curves.def.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.def.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.def.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.def.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.def.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.def.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.def.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.def.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.def.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.area` | 物件 | 範圍加成（詞條、裝備與道具的 area_bonus、天賦、神祇加總）過的曲線。 |  |  | soft_cap 的 threshold 是開始遞減的加成（0.7 = +70%），cap 是最多能到的加成（2.0 = +200%）。 |  |
| `balance.curves.area.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.area.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.area.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.area.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.area.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.area.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.area.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.area.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.area.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range` | 物件 | 射程加成過的曲線（負值不過曲線）。 |  |  | hyperbolic 的 cap 是射程加成的極限（2.0 = +200%）。 |  |
| `balance.curves.attack_range.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.attack_range.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.attack_range.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.attack_range.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed` | 物件 | 移動速度加成過的曲線（緩速等負值不過曲線，另外相乘）。 |  |  | hyperbolic 的 cap 是移速加成的極限（2.0 = +200%）。 |  |
| `balance.curves.move_speed.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.move_speed.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.move_speed.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.move_speed.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed` | 物件 | 怪物移速（m/s，乘完難度滑桿的敵人速度倍率之後）過的曲線；沒有這個鍵 = 不限。 |  |  | soft_cap 的 threshold 以下不變（預設 6.5：地圖 1～2 最快的超速怪 5.6、金袋侏儒 6.5 都不受影響），超過的部分遞減、趨近 cap（m/s）。調低 cap，滑桿全開時超速怪比較追得上。 | SX-50、M-45 |
| `balance.curves.enemy_speed.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.enemy_speed.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.enemy_speed.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.enemy_speed.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.exp_level` | 物件 | 經驗等級差：結算經驗 × max(floor, base^(Base 等級 − 怪物等級))。enabled = false 時不打折。 |  |  | base 越小，打比自己低等的怪結算經驗掉得越快；floor 是最少保留的比例。 | SX-32 |
| `balance.curves.exp_level.type` | 選項 | 種類：grace_linear（寬容線性，M-36）；halving 是舊的逐級減半。 |  | `grace_linear`、`halving` |  |  |
| `balance.curves.exp_level.grace` | 數字 | Base 比怪物高幾級以內不打折。 |  | ≥ 0 | 調大 → 高等角色回低等地圖也拿得到完整的結算經驗。 |  |
| `balance.curves.exp_level.step` | 數字 | 超過不打折的範圍後，每多高 1 級減少的比例（0.2 = −20%）。 |  | 0～1 |  |  |
| `balance.curves.exp_level.base` | 數字 | halving：每高一級的倍率（0.5 = 每高一級減半）。 |  | 0～1 |  |  |
| `balance.curves.exp_level.floor` | 數字 | 最少保留的比例。 |  | 0～1 |  |  |
| `balance.curves.exp_level.enabled` | 布林 | 是否套用經驗等級差。 |  |  |  |  |
| `balance.curves.by_source` | 物件 | 來源曲線：某個來源（卡片、道具、天賦、藥水）給的某個數值先在來源內加總、過自己的曲線，再和其他來源相加。空 = 不遞減。 |  |  |  |  |
| `balance.curves.by_source.card` | 物件 | 升級卡給技能的詞條（詞條 ID → 曲線）。 |  |  |  |  |
| `balance.curves.by_source.card.<鍵>.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.by_source.card.<鍵>.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.card.<鍵>.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.card.<鍵>.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.card.<鍵>.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.card.<鍵>.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.card.<鍵>.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.by_source.card.<鍵>.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.card.<鍵>.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item` | 物件 | 局內道具給的數值（StatIds → 曲線）。 |  |  |  |  |
| `balance.curves.by_source.run_item.<鍵>.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.by_source.run_item.<鍵>.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item.<鍵>.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item.<鍵>.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item.<鍵>.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item.<鍵>.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item.<鍵>.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.by_source.run_item.<鍵>.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.run_item.<鍵>.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent` | 物件 | 天賦給的數值（StatIds → 曲線）。 |  |  |  |  |
| `balance.curves.by_source.talent.<鍵>.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.by_source.talent.<鍵>.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent.<鍵>.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent.<鍵>.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent.<鍵>.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent.<鍵>.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent.<鍵>.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.by_source.talent.<鍵>.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.talent.<鍵>.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion` | 物件 | 藥水給的數值（藥水的 diminish 開著時才套用）。 |  |  |  |  |
| `balance.curves.by_source.potion.<鍵>.type` | 選項 | 種類：linear（y = x）、soft_cap、hyperbolic、ratio、inverse、saturating、halving、grace_linear。 |  | `linear`、`soft_cap`、`hyperbolic`、`ratio`、`inverse`、`saturating`、`halving`、`grace_linear` |  |  |
| `balance.curves.by_source.potion.<鍵>.threshold` | 數字 | soft_cap 開始遞減的門檻（和輸入同單位）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion.<鍵>.cap` | 數字 | soft_cap／hyperbolic／saturating 趨近的上限（和輸出同單位）。0 = 不設上限。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion.<鍵>.constant` | 數字 | ratio 的常數 K：y = x / (x + K)。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion.<鍵>.base` | 數字 | inverse 的基準 B（1 / (1 + x / B)）或 halving 的底數。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion.<鍵>.half` | 數字 | saturating 到上限一半所需的輸入。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion.<鍵>.floor` | 數字 | halving、grace_linear 的下限。 |  | 0～1 |  |  |
| `balance.curves.by_source.potion.<鍵>.grace` | 數字 | grace_linear 不打折的範圍（輸入 ≤ 這個值時 y = 1）。 |  | ≥ 0 |  |  |
| `balance.curves.by_source.potion.<鍵>.step` | 數字 | grace_linear 超過範圍後，輸入每多 1 減少的比例。 |  | ≥ 0 |  |  |
| `balance.caps` | 物件 | 硬上限。數字 0 = 不設上限。 |  |  |  |  |
| `balance.caps.damage_reduction` | 數字 | 百分比減傷的上限（比例）。 |  | 0～1 |  | S1.7-10（規格值 0.6，閘門鎖住） |
| `balance.caps.min_damage_taken` | 數字 | 每一下承傷的最低值（點數；這是下限）。 |  | ≥ 0 |  |  |
| `balance.caps.damage_rounding` | 選項 | 承傷的取整：none = 不取整，round = 四捨五入。 |  | `none`、`round` |  | S1.7-10 |
| `balance.caps.evasion` | 數字 | 迴避率上限（比例）。 |  | 0～1 | 調低 → AGI／LUK 堆迴避的上限變低，坦度更依賴護甲與 HP。 | S1.7-09 |
| `balance.caps.crit_rate` | 數字 | 爆擊率上限（比例）。 |  | 0～1 |  |  |
| `balance.caps.double_cast_rate` | 數字 | 二重詠唱機率上限（比例）。 |  | 0～1 |  |  |
| `balance.caps.lifesteal_per_second` | 數字 | 吸血每秒額度：最大 HP 的比例（令牌桶的容量與每秒回補）。0 = 不限。 |  | 0～1 | 調低 → 吸血流在怪多時回得少，更需要其他回復。 |  |
| `balance.caps.chest_discount` | 數字 | 寶箱價格折扣的上限（比例）。遊戲裡目前沒有折扣來源，只登記。 |  | 0～1 |  |  |
| `balance.caps.pierce_chance` | 數字 | 貫穿機率上限（比例）。 |  | 0～1 |  | S1.5-07（規格值 0.75，閘門鎖住） |
| `balance.caps.pierce_targets` | 整數 | 每一發最多穿過幾隻（必定的「目標」加機率貫穿合計）。0 = 不限。 |  | ≥ 0 |  | S1.5-07 |
| `balance.caps.card_projectiles` | 整數 | 卡片給一個技能的 +投射物 最多幾個（神祇、天賦另計）。0 = 不限。 |  | ≥ 0 |  | D-09 |
| `balance.caps.card_targets` | 整數 | 卡片給一個技能的 +目標 最多幾個。0 = 不限。 |  | ≥ 0 |  |  |
| `balance.caps.card_pulses` | 整數 | 卡片給一個技能的 +脈衝 最多幾個。0 = 不限。 |  | ≥ 0 |  |  |
| `balance.caps.card_discovery` | 數字 | 卡片掉落：角色的發現率最多算到這麼多（卡片機率 × (1 + min(發現率, 上限))；1.0 = 最多兩倍）。0 = 不設上限。 |  | ≥ 0 | 調低 → 堆發現率對卡片的幫助變小（例如 0.5 → 最多 1.5 倍）；不影響裝備品質。 | S1.8-04 |
| `balance.caps.resist_race` | 數字 | 種族抗性的上限（比例；對某種族的怪的承傷 × (1 − 抗性)，在扣固定護甲之前；03-formulas.md 第 9 節）。和百分比減傷的上限分開算。0 = 不設上限。 |  | 0～1 | 調高 → 專門堆某種族抗性的打法對那種怪更硬（例如 0.5 → 那種怪的傷害最多減半，再扣護甲與減傷）。 | SX-38 |
| `balance.caps.resist_element` | 數字 | 屬性抗性的上限（比例；某屬性的攻擊的承傷 × (1 − 抗性)，和種族抗性相乘）。0 = 不設上限。 |  | 0～1 | 調高 → 堆某屬性抗性對那種屬性的頭目招式更有效；兩種抗性都到上限時剩 25%。 | SX-38 |

### 生成導演與菁英

data/world/director.json：生成、波次事件、菁英、難度滑桿。菁英（elites）是數值核心，逐欄記載；其他區段是引擎類，欄位與說明見調參指南的「其他區段」。

- 資料檔：`data/world/director.json`；schema：`docs/schema/director.schema.json`
- 規格：D-13、第 19 節

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.spawner` | 物件 | 怪物生成（位置、場上上限、回收）。引擎類。 |  |  |  |  |
| `balance.director` | 物件 | 生成導演（波次的節奏）。引擎類。 |  |  |  |  |
| `balance.director.calamity` | 物件 | 災主戰。 |  |  |  |  |
| `balance.director.calamity.victory_pickup_time` | 數字 | 打倒災主之後的拾取時間（秒；SX-53）：場上的怪全部消失、地圖危險暫停，時間到才出結算畫面。只有玩家操作的遠征用，bot 與頭目對戰不等。0 或沒寫 = 打倒就結算。 |  | ≥ 0 | 調高 → 有更多時間撿地上的掉落物（時間到時通關照樣全部自動撿起）。 |  |
| `balance.events` | 物件 | 波次事件：圍攻潮、菁英小隊、號角低鳴（defense）、火山黑日的古代火盆（brazier）、熔角銘文殘碑（inscription）。圍攻潮與菁英小隊是引擎類；號角與火盆逐欄記載（SX-42），殘碑也是（SX-43）。 |  |  |  |  |
| `balance.events.quiet_around_boss` | 數字 | 頭目或災主登場的前後幾秒內不發動圍攻潮與事件（順延）。 | 秒 | ≥ 0 |  |  |
| `balance.events.min_gap` | 數字 | 圍攻潮、菁英小隊之間，以及菁英小隊和號角之間至少隔幾秒（沒寫 = 12）。 | 秒 | ≥ 0 | 調高 → 事件更分散、總數變少。 |  |
| `balance.events.global_gap` | 數字 | 號角低鳴、金袋侏儒（里程碑 B 再加前世殘影）的出現彼此至少隔幾秒（story.md 的全域冷卻；開局排時間軸時套用）。 | 秒 | ≥ 0 | 調高 → 限時事件更分散，時間窗窄時可能排不進去。 |  |
| `balance.events.siege` | 物件 | 圍攻潮（D-11）。引擎類。 |  |  |  |  |
| `balance.events.elite_squad` | 物件 | 菁英小隊。引擎類。 |  |  |  |  |
| `balance.events.defense` | 物件 | 號角低鳴（升級的定點防守，ID 沿用 defense；SX-42、M-47）。沒有 windows = 不出號角。 |  |  |  |  |
| `balance.events.defense.windows` | 陣列 | 每局號角的時間窗 [[開始, 結束], …]（秒，由早到晚；一個窗一支）。離頭目登場不到 boss_clearance 秒的部分切掉，整個窗都不安全就平移到最近的安全時段；災主之後的不排（EventSchedule）。 | 秒 |  | 窗變寬 → 號角時間更隨機；加一個窗 → 每局多一支號角。 |  |
| `balance.events.defense.boss_clearance` | 數字 | 號角離任何頭目（含災主）登場至少幾秒（剛好等於算安全）。 | 秒 | ≥ 0 | 調高 → 號角離頭目戰更遠，時間窗被切得更多（閘門檢查兩張圖的窗不會被切光）。 |  |
| `balance.events.defense.radius` | 數字 | 號角圈的半徑。 | 公尺 | ≥ 0 | 調大 → 更好站住，也更容易被怪擠在圈裡。 |  |
| `balance.events.defense.distance_min` | 數字 | 號角離玩家的最近距離（玩家周圍 360°）。 | 公尺 | ≥ 0 |  |  |
| `balance.events.defense.distance_max` | 數字 | 號角離玩家的最遠距離。 | 公尺 | ≥ 0 |  |  |
| `balance.events.defense.clearance` | 數字 | 號角落點離地圖邊緣、障礙物、礦車軌道至少多遠。 | 公尺 | ≥ 0 |  |  |
| `balance.events.defense.start_time` | 數字 | 在圈內累計幾秒才開始（自願接戰；開始前不多生怪）。 | 秒 | ≥ 0 |  |  |
| `balance.events.defense.sink_time` | 數字 | 插下後幾秒沒開始就沉沒（不算失敗、沒有懲罰，也不留到下一次）。 | 秒 | ≥ 0 |  |  |
| `balance.events.defense.hold_time` | 數字 | 開始後要在圈內累計待滿幾秒。 | 秒 | ≥ 0 | 調高 → 更難守成。 |  |
| `balance.events.defense.spawn_rate` | 數字 | 進行中每秒在畫面外多生幾隻（× 敵人數量倍率）。 | 隻／秒 | ≥ 0 | 調高 → 守號角時怪更多。 |  |
| `balance.events.defense.leave_grace` | 數字 | 進行中離圈幾秒內進度凍結；超過後進度退回 0 就沉寂（算失敗）。 | 秒 | ≥ 0 | 調高 → 閃招離圈更寬容。 |  |
| `balance.events.defense.decay_per_second` | 數字 | 超過緩衝後每秒倒退的進度（× hold_time）。 | 比例 | 0～1 | 調高 → 離圈的代價更大。 |  |
| `balance.events.defense.shockwave_radius` | 數字 | 守成時以號角為中心的震波半徑；0 = 沒有震波。 | 公尺 | ≥ 0 |  |  |
| `balance.events.defense.shockwave_knockback` | 數字 | 震波的擊退距離（一般怪與菁英；重型照樣不吃擊退）。 | 公尺 | ≥ 0 |  |  |
| `balance.events.defense.shockwave_stun` | 數字 | 震波的暈眩秒數（照怪的控制抗性縮短；頭目以上不受影響）。 | 秒 | ≥ 0 |  |  |
| `balance.events.defense.reward_min_quality` | 整數 | 守成給的免費三選一至少一張這個品質以上（品質序號：0 普通、1 優良、2 稀有、3 史詩、4 傳說）。 |  | 0～4 | 調高 → 號角的獎勵更好。 |  |
| `balance.events.brazier` | 物件 | 536 火山黑日的古代火盆（SX-42、M-47.2）。開局全圖放 count 座（BrazierLayout）。沒有這一段 = 不放火盆。 |  |  |  |  |
| `balance.events.brazier.count` | 整數 | 開局在全圖放幾座（不會熄滅）。 | 座 | ≥ 0 | 調高 → 跑圖變強的機會更多。 |  |
| `balance.events.brazier.min_spacing` | 數字 | 火盆兩兩之間至少多遠。 | 公尺 | ≥ 0 | 調高 → 分得更散，要跑更遠。 |  |
| `balance.events.brazier.spacing_floor` | 數字 | 放不下時間距最低放寬到多少（閘門檢查兩張圖都放得下 count 座）。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.spacing_step` | 數字 | 一座試 placement_attempts 次都放不下時，間距每次放寬多少。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.spawn_distance` | 數字 | 離玩家出生點至少多遠。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.placement_attempts` | 整數 | 每座（每個間距）最多取樣幾次。 | 次 | ≥ 1 |  |  |
| `balance.events.brazier.clearance` | 數字 | 落點要離地圖邊緣、障礙物、礦車軌道多遠（也要從出生點走得到）。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.light_radius` | 數字 | 點燃圈的半徑。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.light_time` | 數字 | 在點燃圈內累計幾秒點燃（進出不歸零）。 | 秒 | ≥ 0 |  |  |
| `balance.events.brazier.dim_radius` | 數字 | 玩家離未點燃的火盆多近時天色變暗。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.dim_strength` | 數字 | 戶外地圖變暗的幅度（太陽與環境光 × 1 − 這個值）。 | 比例 | 0～1 | 調高 → 更暗。 |  |
| `balance.events.brazier.dim_strength_indoor` | 數字 | 室內地圖（礦坑）變暗的幅度。 | 比例 | 0～1 |  |  |
| `balance.events.brazier.dim_fade` | 數字 | 變暗與恢復要幾秒。 | 秒 | ≥ 0 |  |  |
| `balance.events.brazier.lamp_range` | 數字 | 變暗時玩家身上的燈的範圍（戶外地圖；礦坑用原本的玩家光源）。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.lamp_energy` | 數字 | 玩家身上的燈的亮度（完全變暗時）。 | 倍 | ≥ 0 |  |  |
| `balance.events.brazier.elite_distance_min` | 數字 | 點燃後菁英離火盆的最近距離。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.elite_distance_max` | 數字 | 點燃後菁英離火盆的最遠距離。 | 公尺 | ≥ 0 |  |  |
| `balance.events.brazier.elite_hp_multiplier` | 數字 | 點燃後菁英的 HP 再乘的倍率。 | 倍 | ≥ 0 | 調高 → 火盆菁英更難打。 |  |
| `balance.events.brazier.reward_gear_share` | 數字 | 火盆菁英倒下時掉永久裝備（而不是礦石）的機率；沒有裝備掉落時一律掉礦。 | 比例 | 0～1 |  |  |
| `balance.events.brazier.reward_min_quality` | 整數 | 掉裝備時的最低品質（品質序號：2 = 稀有）。 |  | 0～4 |  |  |
| `balance.events.brazier.reward_ore` | 字串 | 掉礦時的礦石 ID（data/economy/refine.json 的 ores）。 |  |  |  |  |
| `balance.events.brazier.instant_levels` | 整數 | 打倒火盆菁英直升幾級（每級照樣回血、總傷成長、開三選一）。 | 級 | ≥ 0 | 調高 → 火盆更值得跑。 |  |
| `balance.events.gnome` | 物件 | 逃竄金袋侏儒（SX-47、M-47.3）：GreedGnomes。每局 windows 各一隻，命中次數制（怪物的 hit_count 特性）、不攻擊、逃竄與嘲諷，在場 life 秒內打倒給局內與局外碎銀、裝備與機率掉卡。沒有這一段 = 不出現。 |  |  |  | SX-47 |
| `balance.events.gnome.monster` | 字串 | 侏儒的怪物 ID（data/monsters/events.json；這張圖的種類表沒有時不出現）。 |  |  |  |  |
| `balance.events.gnome.windows` | 陣列 | 每局各一隻的時間窗 [[開始, 結束], …]（秒），在窗裡均勻取一點再照規則往後推（EventSchedule.plan_pushed）。 | 秒 |  |  |  |
| `balance.events.gnome.boss_push` | 數字 | 在場上的 life 秒碰到頭目登場就往後延多少。 | 秒 | ≥ 0 |  |  |
| `balance.events.gnome.calamity_cutoff` | 數字 | 災主登場前多少秒起不再排。 | 秒 | ≥ 0 |  |  |
| `balance.events.gnome.life` | 數字 | 在場上多久（滿了跳進傳送門消失，沒有懲罰；打倒要在這之內）。 | 秒 | ≥ 0 | 調高 → 更好抓。 |  |
| `balance.events.gnome.portal_at` | 數字 | 在場多久時開傳送門並衝過去。 | 秒 | ≥ 0 |  |  |
| `balance.events.gnome.portal_distance` | 數字 | 傳送門開在遠離玩家的方向多遠。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.spawn_distance_min` | 數字 | 從玩家周圍（360°）多遠的傳送門跳出來：最近。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.spawn_distance_max` | 數字 | 同上：最遠。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.clearance` | 數字 | 落點與傳送門離障礙物、地圖邊至少多遠。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.retry_time` | 數字 | 落點找不到時每秒再試，最多試多久就放棄這一隻。 | 秒 | ≥ 0 |  |  |
| `balance.events.gnome.min_slowed_speed` | 數字 | 緩速最多把牠壓到多慢（免疫凍結、暈眩、擊退）。 | m/s | ≥ 0 | 調低 → 緩速流派更好抓。 |  |
| `balance.events.gnome.flee_spread_deg` | 數字 | 逃竄時在遠離玩家方向的左右多大的扇形內挑方向（全角）。 | 度 | 0～360 |  |  |
| `balance.events.gnome.flee_directions` | 整數 | 扇形內取幾個方向評分。 | 個 | ≥ 1 |  |  |
| `balance.events.gnome.flee_lookahead` | 數字 | 每個方向往前看多遠（那裡要走得過）。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.density_radius` | 數字 | 評分時數那一點附近多大範圍內的怪。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.density_weight` | 數字 | 每多一隻怪加多少分（cos(偏離角) 之外；越大越往怪堆裡鑽）。 | 分 | ≥ 0 | 調高 → 更常躲進怪堆。 |  |
| `balance.events.gnome.taunt_distance` | 數字 | 離玩家至少多遠才會停下來嘲諷。 | 公尺 | ≥ 0 |  |  |
| `balance.events.gnome.taunt_cooldown` | 數字 | 嘲諷的冷卻（生成後也要等這麼久）。 | 秒 | ≥ 0 |  |  |
| `balance.events.gnome.taunt_time` | 數字 | 每次嘲諷停多久。 | 秒 | ≥ 0 | 調高 → 更好追上。 |  |
| `balance.events.gnome.trail_interval` | 數字 | 跑的時候每隔多久在腳下灑一次局內碎銀（嘲諷時不灑）。 | 秒 | ≥ 0 |  |  |
| `balance.events.gnome.trail_silver` | 數字 | 每次沿路灑的局內碎銀。 | 碎銀 | ≥ 0 |  |  |
| `balance.events.gnome.hit_silver` | 數字 | 每被扣一格噴出的局內碎銀。 | 碎銀 | ≥ 0 |  |  |
| `balance.events.gnome.reward_run_silver` | 數字 | 打倒時噴出的局內碎銀合計（8 隻菁英的量：寶箱滿了的換算 15 × 8）。 | 碎銀 | ≥ 0 |  |  |
| `balance.events.gnome.reward_silver_pieces` | 整數 | 上面那些分成幾份噴出來。 | 份 | ≥ 1 |  |  |
| `balance.events.gnome.reward_home_silver_per_tier` | 整數 | 打倒時帶回主城的碎銀（局外）＝ 這個 × 地圖的最高裝備階級；結算時加進帳號。 | 碎銀 | ≥ 0 | 調高 → 局外碎銀來得更快。 |  |
| `balance.events.gnome.reward_gear_min` | 整數 | 打倒時掉幾件永久裝備：最少（地圖的最高階）。 | 件 | ≥ 0 |  |  |
| `balance.events.gnome.reward_gear_max` | 整數 | 同上：最多。 | 件 | ≥ 0 |  |  |
| `balance.events.gnome.reward_quality_base` | 陣列 | 侏儒掉的裝備的五種品質權重（普通、優良、稀有、史詩、傳說；照樣吃發現率，至少稀有）。 | 百分點 | 5 筆 |  |  |
| `balance.events.gnome.reward_card_chance` | 數字 | 打倒時掉一張這張地圖魔物卡的機率。 | 機率 | 0～1 |  |  |
| `balance.events.gnome.reward_card_ranks` | 物件 | 掉卡時各階級的權重（normal 一般怪、miniboss 頭目、boss 災主；同階級的怪均勻）。 |  |  |  |  |
| `balance.events.gnome.burst_radius` | 數字 | 噴碎銀的範圍半徑。 | 公尺 | ≥ 0 |  |  |
| `balance.events.inscription` | 物件 | 熔角銘文殘碑（SX-43）：有登入角色、地圖在 maps、帳號讀過的塊數未滿 record_cap 時，每局放一塊；讀完寫進帳號紀錄 horn_inscriptions 並立刻存檔。不給戰鬥獎勵、不受戰利品開關與事件間隔影響。沒有這一段 = 不放殘碑。 |  |  |  | SX-43 |
| `balance.events.inscription.maps` | 陣列 | 會放殘碑的地圖 ID。 |  |  |  |  |
| `balance.events.inscription.record_cap` | 整數 | 帳號最多記幾塊（讀滿後不再放；NPC 台詞的條件也看這個數）。 | 塊 | ≥ 1 |  |  |
| `balance.events.inscription.first_time` | 數字 | 殘碑出現的時間（找不到空地時每秒再試）。 | 秒 | ≥ 0 | 調低 → 開局不久就看得到；調高 → 撐過前段才拿得到。 |  |
| `balance.events.inscription.fan_deg` | 數字 | 落點在玩家移動方向前方多寬的扇形（同火盆）。 | 度 | 0～360 |  |  |
| `balance.events.inscription.distance_min` | 數字 | 落點離玩家的最近距離。 | 公尺 | ≥ 0 |  |  |
| `balance.events.inscription.distance_max` | 數字 | 落點離玩家的最遠距離。 | 公尺 | ≥ 0 |  |  |
| `balance.events.inscription.clearance` | 數字 | 落點離障礙物、地圖邊緣、礦車軌道至少多遠。 | 公尺 | ≥ 0 |  |  |
| `balance.events.inscription.radius` | 數字 | 解讀圈的半徑：玩家在圈內才累計。 | 公尺 | ≥ 0 |  |  |
| `balance.events.inscription.read_time` | 數字 | 在圈內累計幾秒讀完（進出不歸零）。 | 秒 | ≥ 0 | 調高 → 要在怪群裡停留更久。 |  |
| `balance.elites` | 物件 | 菁英：每種一般怪的強化版，死亡時掉寶箱（D-13、14.1 節）。 |  |  |  |  |
| `balance.elites.scale` | 數字 | 體型倍率（外觀與碰撞半徑；碰撞不超過一般怪的最大半徑）。 |  | ≥ 0 |  |  |
| `balance.elites.hp_multiplier` | 數字 | HP 倍率（× 原本那種怪）。 |  | ≥ 0 | 調高 → 菁英更難打，寶箱來得更慢。 |  |
| `balance.elites.damage_multiplier` | 數字 | 傷害倍率。 |  | ≥ 0 | 調高 → 菁英更危險。 |  |
| `balance.elites.xp_multiplier` | 數字 | 經驗倍率（魂晶的局內與結算經驗都乘）。 |  | ≥ 0 | 調高 → 打菁英升級更快。 |  |
| `balance.elites.first_time` | 數字 | 沒有波次表時第一隻的時間（秒）；有波次表時用波次的 first_elite。 | 秒 | ≥ 0 |  |  |
| `balance.elites.interval` | 數字 | 沒有波次表時的間隔（秒）。 | 秒 | ≥ 0 |  |  |
| `balance.elites.interval_jitter` | 數字 | 間隔的隨機浮動（± 秒）。 | 秒 | ≥ 0 |  |  |
| `balance.difficulty` | 物件 | 難度滑桿（第 15 節）。 |  |  |  |  |

### 屬性與種族

data/combat/elements.json：七屬性與八種族（SX-38）。怪物、怪物招式、玩家技能的 element 與怪物的 race 都要是這裡的 ID；名稱走翻譯表（ELEMENT_、RACE_ 加大寫 ID）。

- 資料檔：`data/combat/elements.json`；schema：`docs/schema/elements.schema.json`
- 規格：SX-38

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.elements` | 物件 | 屬性 ID → 設定。沒寫屬性的技能與招式是無屬性（neutral）。 |  |  |  |  |
| `balance.elements.neutral` | 物件 | 無屬性（名稱鍵 ELEMENT_NEUTRAL）。 |  |  |  |  |
| `balance.elements.neutral.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.elements.water` | 物件 | 水屬性（名稱鍵 ELEMENT_WATER）。 |  |  |  |  |
| `balance.elements.water.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.elements.earth` | 物件 | 地屬性（名稱鍵 ELEMENT_EARTH）。 |  |  |  |  |
| `balance.elements.earth.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.elements.fire` | 物件 | 火屬性（名稱鍵 ELEMENT_FIRE）。 |  |  |  |  |
| `balance.elements.fire.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.elements.wind` | 物件 | 風屬性（名稱鍵 ELEMENT_WIND）。 |  |  |  |  |
| `balance.elements.wind.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.elements.holy` | 物件 | 聖屬性（名稱鍵 ELEMENT_HOLY）。 |  |  |  |  |
| `balance.elements.holy.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.elements.dark` | 物件 | 暗屬性（名稱鍵 ELEMENT_DARK）。 |  |  |  |  |
| `balance.elements.dark.color` | 字串 | 顏色（16 進位 RGB）：預警範圍沒有命中狀態時的色調、介面上的屬性色。 |  |  |  |  |
| `balance.element_chart` | 物件 | 相剋表（03-formulas.md 第 26 節）：攻擊方的屬性 → 防守方的屬性 → 傷害倍率。只用在玩家打怪（玩家沒有屬性）。7 × 7 都要寫。 |  |  |  | SX-38 |
| `balance.element_chart.neutral` | 物件 | neutral屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.neutral.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.neutral.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.neutral.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.neutral.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.neutral.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.neutral.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.neutral.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water` | 物件 | water屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.water.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.water.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth` | 物件 | earth屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.earth.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.earth.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire` | 物件 | fire屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.fire.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.fire.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind` | 物件 | wind屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.wind.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.wind.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy` | 物件 | holy屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.holy.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.holy.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark` | 物件 | dark屬性的攻擊。 |  |  |  |  |
| `balance.element_chart.dark.neutral` | 選項 | 打neutral屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark.water` | 選項 | 打water屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark.earth` | 選項 | 打earth屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark.fire` | 選項 | 打fire屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark.wind` | 選項 | 打wind屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark.holy` | 選項 | 打holy屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.element_chart.dark.dark` | 選項 | 打dark屬性的倍率（1.5 剋、0.5 被剋、1 無關）。 |  | `0.5`、`1`、`1.5` |  |  |
| `balance.races` | 陣列 | 種族 ID（怪物的 race；魔物卡片「對某種族的傷害」的目標）。 |  | 8 筆 |  |  |

### 神祇

data/draft/gods.json：轉化神祇（effect，轉化一個技能）、一般神祇（kind = blessing，一張卡同時給素質與戰鬥數值，M-38）與雙效神祇（kind = fortune，發現率／經驗／碎銀擇二）；三類在寶箱卡池共用 balance.gods.chest_weight_total。一局只能有一位（SX-07）。

- 資料檔：`data/draft/gods.json`；schema：`docs/schema/gods.schema.json`
- 規格：S1.6-05～S1.6-07、SX-07

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `gods` | 陣列 | 神祇清單。 |  |  |  |  |
| `gods[].id` | 字串 | 神祇 ID（god_）。 |  |  |  |  |
| `gods[].name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `gods[].desc` | 字串 | 說明（%s 依序填 text 的數值；同步到翻譯表）。 |  |  |  |  |
| `gods[].kind` | 選項 | 種類：blessing = 一般神祇（一張卡同時給素質與戰鬥數值，M-38）；fortune = 雙效神祇（一張卡同時給經濟／成長兩項，SX-30）；兩者都是一張卡給全部詞條。沒有 = 轉化神祇。 |  | `blessing`、`fortune` |  |  |
| `gods[].skill` | 字串 | 轉化神祇：轉化的技能 ID。 |  |  |  |  |
| `gods[].class` | 選項 | 轉化神祇：職業。 |  | `swordsman`、`mage` |  |  |
| `gods[].classes` | 陣列 | 一般神祇：出現在哪些職業。 |  |  |  |  |
| `gods[].effect` | 選項 | 轉化神祇的效果種類（game/gods/ 的腳本）。 |  | `crit`、`params`、`reflect`、`low_hp_frenzy`、`second_blast`、`pulse` |  |  |
| `gods[].values` | 物件 | 效果的數值：名稱 → [基礎值, 每精煉 +n]。 |  |  | 基礎值決定拿到時的強度，第二個數字決定精煉（重複拿到）的成長。 |  |
| `gods[].text` | 陣列 | 說明文字依序要填的數值：[values 的名稱, 格式]；格式 percent、number、int。 |  |  |  |  |
| `gods[].caps` | 物件 | values 的上限：名稱 → 上限（精煉再多也不超過；尤彌爾的脈動次數）。 |  |  |  |  |
| `gods[].param_add` | 物件 | effect = params：技能參數 → 加上哪個 values。 |  |  |  |  |
| `gods[].param_scale` | 物件 | effect = params：技能參數 → 乘上哪個 values。 |  |  |  |  |
| `gods[].multiplier_value` | 字串 | 技能倍率乘上哪個 values（params 與巴德爾）。 |  |  |  |  |
| `gods[].attribute` | 選項 | 一般神祇：對應的素質（卡面與分類用）。 |  | `str`、`agi`、`vit`、`int`、`dex`、`luk` |  |  |
| `gods[].affixes` | 陣列 | 一般神祇與雙效神祇的詞條：依品質在 min～max 取值，一張卡同時給全部詞條（同一個品質）。 |  |  |  |  |
| `gods[].affixes[].stat` | 字串 | 加成的數值（StatIds）。 |  |  |  |  |
| `gods[].affixes[].min` | 數字 | 普通品質的值。 |  |  |  |  |
| `gods[].affixes[].max` | 數字 | 傳說品質的值。 |  |  |  |  |
| `gods[].affixes[].display` | 選項 | 卡面顯示：flat（數字）或 percent（百分比）。 |  | `flat`、`percent` |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.gods` | 物件 | 神祇卡的出現與精煉。 |  |  |  |  |
| `balance.gods.max_refine` | 整數 | 神祇最多精煉幾次。 |  | ≥ 0 |  |  |
| `balance.gods.chest_weight_total` | 數字 | 寶箱卡池裡所有神祇卡（轉化、一般、雙效）合計的權重，和道具的 item_weight 直接相比（不乘 item_weight）。先平均分給這一刻可出的神祇，再平均分給該神祇的詞條；專注的神祇再 ×3。 |  | ≥ 0 | 調高 → 寶箱更常出神祇卡；1 = 和一件道具相同。 | SX-07 |
| `balance.gods.max_per_chest` | 整數 | 同一個寶箱的卡最多幾張是神祇卡（抽滿後只從道具抽）。 |  | ≥ 0 |  | SX-07 |

### 主城

data/world/hub.json：號角堡・盟誓廣場的版面、NPC 站位與外觀、互動半徑、NPC 的進度台詞（SX-43）。引擎與呈現類；版面的格式同遠征地圖（04-architecture.md 第 9 節），只記最上層。

- 資料檔：`data/world/hub.json`；schema：`docs/schema/hub.schema.json`
- 規格：S1.4-05

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `id` | 字串 | 主城 ID（hub_ 前綴）。 |  |  |  |  |
| `interact_radius` | 數字 | 玩家離 NPC 多近可以交談。 | 公尺 | ≥ 0 |  |  |
| `npc_radius` | 數字 | NPC 身體的半徑（擋住玩家）。 | 公尺 | ≥ 0 |  |  |
| `camera` | 物件 | 主城鏡頭：覆寫 camera 平衡區段的同名欄位（其他欄位同 data/engine/camera.json）。 |  |  |  |  |
| `camera.distance` | 數字 | 鏡頭距離。 | 公尺 | ≥ 0 |  |  |
| `ground` | 物件 | 地面的灰盒顏色與格線。 |  |  |  |  |
| `ground.base_color` | 字串 | 地面底色（十六進位色碼）。 |  |  |  |  |
| `ground.line_color` | 字串 | 格線顏色（十六進位色碼）。 |  |  |  |  |
| `ground.grid_step` | 數字 | 格線間距。 | 公尺 | ≥ 0 |  |  |
| `layout` | 物件 | 版面：邊界、格子大小、出生點、障礙物（格式同遠征地圖）。 |  |  |  |  |
| `npcs` | 陣列 | NPC 清單（順序就是資料順序；一樣近時取前面的）。 |  |  |  |  |
| `npcs[].id` | 字串 | NPC ID（npc_ 前綴）；名稱與說明的翻譯鍵是 NPC_<ID>_NAME／_DESC。 |  |  |  |  |
| `npcs[].service` | 選項 | 交談後打開的功能；沒寫 = 即將開放。 |  | `expedition`、`trader`、`smith`、`skald`、`beastmaster`、`coming_soon` |  |  |
| `npcs[].position` | 陣列 | 站位（XZ）。 |  | 2 筆 |  |  |
| `npcs[].facing` | 陣列 | 面向（XZ；沒寫 = 面向鏡頭）。 |  | 2 筆 |  |  |
| `npcs[].gender` | 字串 | 外觀的性別 ID（appearance.json）。 |  |  |  |  |
| `npcs[].appearance` | 物件 | 外觀。 |  |  |  |  |
| `npcs[].appearance.hair` | 整數 | 髮型索引。 |  | ≥ 0 |  |  |
| `npcs[].appearance.hair_color` | 字串 | 髮色（十六進位色碼）。 |  |  |  |  |
| `npcs[].appearance.outfit_color` | 字串 | 服裝顏色（十六進位色碼）。 |  |  |  |  |
| `npcs[].lines` | 陣列 | 進度台詞（SX-43）：功能視窗標題列下面一行。取最後一個符合條件的，所以照劇情進度排。 |  |  |  |  |
| `npcs[].lines[].when` | 物件 | 條件（寫了幾個就要全部符合；沒寫 = 永遠符合，給序章用）。 |  |  |  |  |
| `npcs[].lines[].when.cleared` | 字串 | 帳號通關過這張地圖（地圖 ID）。 |  |  |  |  |
| `npcs[].lines[].when.record_min` | 物件 | 帳號紀錄至少到這個數。 |  |  |  |  |
| `npcs[].lines[].when.record_min.key` | 字串 | 紀錄 key（Achievements.RECORD_KEYS，或 slain:／card: 開頭）。 |  |  |  |  |
| `npcs[].lines[].when.record_min.count` | 整數 | 至少多少。 |  | ≥ 1 |  |  |
| `npcs[].lines[].text` | 字串 | 台詞的翻譯鍵（zh_TW.csv）。 |  |  |  |  |

### 場地互動物件的共用規則

data/world/interactables.json：場地互動物件（M-46、SX-46；MapInteractables）的擺放與受擊規則。各地圖有哪些物件、受擊與效果寫在地圖檔的 interactables（由閘門 test_gate_interactables 檢查）。

- 資料檔：`data/world/interactables.json`；schema：`docs/schema/interactables.schema.json`
- 規格：SX-46

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `_doc` | 字串 | 檔案說明。 |  |  |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.interactables` | 物件 | 擺放與受擊規則。 |  |  |  |  |
| `balance.interactables.min_spacing` | 數字 | 群與群（單獨的物件算一群）之間最近的距離。放不下時每次少 spacing_step，最低到 spacing_floor。 | 公尺 | 0～60 | 調高 → 分得更開、全圖更平均；太高時大圖以外放不滿。 |  |
| `balance.interactables.spacing_floor` | 數字 | min_spacing 放寬的下限。 | 公尺 | 0～60 | 調低 → 小地圖也放得滿，但可能擠在一起。 |  |
| `balance.interactables.spacing_step` | 數字 | 放不下時 min_spacing 每次放寬多少（0 = 不放寬）。 | 公尺 | 0～20 | 影響很小；只改放不下時的退讓速度。 |  |
| `balance.interactables.spawn_distance` | 數字 | 離玩家出生點至少多遠（開局不會一出生就站在炸桶旁）。 | 公尺 | 0～60 | 調高 → 開局附近沒有機關。 |  |
| `balance.interactables.placement_attempts` | 數字 | 每一群的中心最多試幾個隨機點才放寬間距。 | 次 | 1～500 | 調高 → 間距比較容易維持，開局多花一點時間。 |  |
| `balance.interactables.clearance` | 數字 | 落點離邊界、障礙物、礦車軌道至少多遠。 | 公尺 | 0～5 | 調高 → 物件離牆更遠，但窄的地方放不下。 |  |
| `balance.interactables.cluster_spread` | 數字 | 成群的物件（地圖檔 cluster）離群中心最遠多遠。 | 公尺 | 0～10 | 調高 → 一群散得更開，連鎖引爆比較難一次炸完。 |  |
| `balance.interactables.cluster_gap` | 數字 | 同一群裡兩個物件至少隔多遠（也是離中心最近的距離）。 | 公尺 | 0～10 | 調高 → 群內更分散。 |  |
| `balance.interactables.cluster_attempts` | 數字 | 每個群內成員最多試幾次落點（試不到就少放一個）。 | 次 | 1～100 | 調高 → 一群比較容易放滿。 |  |
| `balance.interactables.melee_half_arc_deg` | 數字 | 近戰普攻的揮砍打物件時的扇形半角（有橫掃被動時取較大的）。 | 度 | 0～180 | 調高 → 揮刀時旁邊的物件也打得到。 |  |
| `balance.interactables.chain_delay` | 數字 | 會連鎖的物件引爆時，效果半徑內同一種的物件隔幾秒引爆（M-46：0.25）。 | 秒 | 0.05～2 | 調高 → 連鎖看得出一個接一個；調低 → 幾乎同時炸。 |  |
| `balance.interactables.zone_tick` | 數字 | 有持續時間的機關（岩漿噴發口）引爆後，持續區每幾秒對區內的怪與玩家跳一次。 | 秒 | 0.1～2 | 調低 → 跳得更頻繁（每跳的量照資料，總傷害變高）。 |  |
| `balance.interactables.loot` | 物件 | 可破壞資源物（M-46）打碎時的掉落與補充（InteractableLoot）。 |  |  |  |  |
| `balance.interactables.loot.silver_elites` | 陣列 | 打碎必掉的局內碎銀是菁英一份（chests.overflow_silver）的幾倍 [最少, 最多]。 | 倍 | 2 筆 | 調高 → 打箱子更快湊到寶箱。 |  |
| `balance.interactables.loot.silver_pieces` | 數字 | 那份局內碎銀分成幾份噴出來。 | 份 | 1～20 | 只影響看起來多不多，總量不變。 |  |
| `balance.interactables.loot.burst_radius` | 數字 | 掉落物噴開的半徑。 | 公尺 | 0～5 | 調高 → 散得更開、比較難一次撿完。 |  |
| `balance.interactables.loot.bag_chance` | 數字 | 另掉一袋局外碎銀的機率。 | 機率 | 0～1 | 調高 → 每局帶回主城的碎銀變多。 |  |
| `balance.interactables.loot.bag_silver_per_tier` | 陣列 | 一袋的局外碎銀 = 這個範圍內的隨機值 × 地圖最高裝備階級。 | 碎銀 | 2 筆 | 調高 → 一袋更多。 |  |
| `balance.interactables.loot.supply_chance` | 數字 | 另掉一塊烤肉或一個磁鐵的機率。 | 機率 | 0～1 | 調高 → 補給變多。 |  |
| `balance.interactables.loot.supply_meat_share` | 數字 | 掉補給時是烤肉（不是磁鐵）的比例。 | 機率 | 0～1 | 調高 → 烤肉多、磁鐵少。 |  |
| `balance.interactables.loot.refill_interval` | 數字 | 每隔多久檢查並補充一次資源物（0 = 不補）。 | 秒 | 0～3600 | 調低 → 補得更勤。 |  |
| `balance.interactables.loot.refill_count` | 數字 | 補充時把完好的資源物補到幾個。 | 個 | 0～100 | 調高 → 中後期箱子更多。 |  |
| `balance.interactables.loot.view_margin` | 數字 | 補的落點要在玩家的邏輯視野外幾公尺。 | 公尺 | 0～30 | 調高 → 補在更遠的地方。 |  |
| `balance.interactables.loot.bag` | 物件 | 地上的局外碎銀袋怎麼被吸起來（同 loot.json 的碎銀）。 |  |  |  |  |
| `balance.interactables.loot.bag.capacity` | 數字 | 場上同時最多幾袋（滿了併進既有的）。 | 袋 | 1～200 | 一般不會滿。 |  |
| `balance.interactables.loot.bag.magnet_radius` | 數字 | 離玩家多近開始飛過來。 | 公尺 | 0～30 | 調高 → 不用繞路撿。 |  |
| `balance.interactables.loot.bag.collect_radius` | 數字 | 離玩家多近算撿到。 | 公尺 | 0.1～5 | 調高 → 比較早撿到。 |  |
| `balance.interactables.loot.bag.attract_speed` | 數字 | 開始飛的速度。 | 公尺/秒 | 0～50 | 調高 → 一開始就飛得快。 |  |
| `balance.interactables.loot.bag.attract_acceleration` | 數字 | 飛過來的加速度。 | 公尺/秒² | 0～200 | 調高 → 越飛越快。 |  |

### 升級卡

data/draft/level_up.json：技能類型的合法詞條（tags）、技能行為的清單、升級卡的詞條數值、卡池設定。

- 資料檔：`data/draft/level_up.json`；schema：`docs/schema/level_up.schema.json`
- 規格：S1.5-04

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `tags` | 物件 | 8 類技能 → 合法的詞條。技能的 affix_pool 必須是它 tags[0] 的子集。 |  |  |  |  |
| `tags.single` | 陣列 | 單體。 |  |  |  |  |
| `tags.multi` | 陣列 | 多目標。 |  |  |  |  |
| `tags.projectile` | 陣列 | 投射物。 |  |  |  |  |
| `tags.area` | 陣列 | 範圍。 |  |  |  |  |
| `tags.control` | 陣列 | 控制。 |  |  |  |  |
| `tags.zone` | 陣列 | 區域（持續）。 |  |  |  |  |
| `tags.orbit` | 陣列 | 環繞。 |  |  |  |  |
| `tags.buff` | 陣列 | 增益。 |  |  |  |  |
| `behaviors` | 陣列 | 技能行為腳本的 ID（game/skills/behaviors/）。 |  |  |  |  |
| `affixes` | 陣列 | 升級卡的詞條。 |  |  |  |  |
| `affixes[].id` | 選項 | 詞條 ID。數量拆成 projectiles（投射物）、targets（目標）、pulses（脈衝）。 |  | `damage`、`cooldown`、`projectiles`、`targets`、`pulses`、`range`、`area`、`duration`、`speed`、`pierce` |  |  |
| `affixes[].scale` | 選項 | 數值怎麼依品質取：linear = min～max 依品質線性；multiplier = base × quality.upgrade_multipliers[品質]；integer = quality.integer_upgrades[品質]。 |  | `linear`、`multiplier`、`integer` | linear 改成 multiplier 後，高品質的卡相對普通卡的倍數由 upgrade_multipliers 決定。 | SX-27 |
| `affixes[].min` | 數字 | scale = linear：普通品質的數值（比例或點數，依詞條）。 |  | ≥ 0 |  |  |
| `affixes[].max` | 數字 | scale = linear：傳說品質的數值；中間依品質線性取值。 |  | ≥ 0 |  |  |
| `affixes[].base` | 數字 | scale = multiplier：普通品質的數值，再乘品質倍率。 |  | ≥ 0 |  |  |
| `affixes[].cap` | 選項 | 卡片給的量的上限，指向 curves.json caps 的鍵（只算升級卡給的）。 |  | `card_projectiles`、`card_targets`、`card_pulses` |  |  |
| `affixes[].fixed_quality` | 整數 | 這個詞條的卡固定是這個品質序號（0 = 普通）。 |  | 0～4 |  |  |
| `affixes[].max_stacks` | 整數 | 同一技能最多拿幾張（0 = 不限）。 |  | ≥ 0 |  |  |
| `affixes[].quality_damage` | 陣列 | 這張卡的品質另給的技能傷害（依品質，比例；任何詞條都可以帶，目前是數量卡）。 |  | 5 筆 |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.draft` | 物件 | 升級卡池。 |  |  |  |  |
| `balance.draft.cards` | 整數 | 每次升級出幾張卡。 |  | ≥ 1 |  |  |
| `balance.draft.new_skill_quality_bonus` | 陣列 | 新技能卡依品質給的加成（比例，SX-17）。 |  | 5 筆 |  | SX-17 |
| `balance.draft.new_skill_priority` | 布林 | true：技能欄未滿時三張卡先從學得到的新技能抽，不足才補強化卡。 |  |  | 開啟後前期較快湊滿 4 個技能，強化卡出得較晚。 |  |

### 等級與經驗

data/progression/levels.json：本局等級（局內經驗曲線、每級的加成）與角色的 Base／Job 等級（遠征結算）。公式在 03-formulas.md 第 11、21 節。

- 資料檔：`data/progression/levels.json`；schema：`docs/schema/levels.schema.json`
- 規格：S1.1-03、SX-02

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.run_level` | 物件 | 本局等級：升到下一級所需經驗 = xp_base + xp_linear × L + xp_quadratic × L²（L = 目前本局等級）。 |  |  |  | 第 11 節 |
| `balance.run_level.xp_base` | 數字 | 常數項。 |  | ≥ 0 | 調高 → 前幾級變慢。 |  |
| `balance.run_level.xp_linear` | 數字 | 一次項係數。 |  | ≥ 0 | 調高 → 每一級都慢一點。 |  |
| `balance.run_level.xp_quadratic` | 數字 | 平方項係數（第 11 節的校正：災主登場時約 Lv.30）。 |  | ≥ 0 | 調高 → 後期升級明顯變慢，災主戰時的等級下降。 |  |
| `balance.run_level.damage_per_level` | 數字 | 每一本局等級給的傷害加成（比例，0.03 = +3%）。 |  | ≥ 0 | 調高 → 等級越高打越痛，後期更輕鬆。 |  |
| `balance.run_level.hp_per_level` | 數字 | 每一本局等級給的最大 HP 加成（比例）。 |  | ≥ 0 | 調高 → 後期更耐打。 |  |
| `balance.run_level.heal_ratio` | 數字 | 升級時回復最大 HP 的比例。 |  | 0～1 | 調高 → 升級回血更多，續戰力上升。 |  |
| `balance.character_level` | 物件 | 角色的 Base／Job 等級與遠征結算（第 21 節）。 |  |  |  | SX-02、第 21 節 |
| `balance.character_level.base_max_level` | 整數 | Base 等級上限。 |  | ≥ 1 |  |  |
| `balance.character_level.job_max_level` | 整數 | Job 等級上限。 |  | ≥ 0 |  |  |
| `balance.character_level.base_xp` | 物件 | Base 升到下一級所需經驗 = round(base + linear × L + quadratic × L²)，L = 目前等級。 |  |  |  |  |
| `balance.character_level.base_xp.base` | 數字 | 常數項。 |  | ≥ 0 | 調高 → 低等級升級變慢。 |  |
| `balance.character_level.base_xp.linear` | 數字 | 一次項係數。 |  | ≥ 0 | 調高 → 每一級都慢一點，中段最明顯。 |  |
| `balance.character_level.base_xp.quadratic` | 數字 | 平方項係數。 |  | ≥ 0 | 調高 → 高等級越來越難升。 |  |
| `balance.character_level.job_xp` | 物件 | Job 升到下一級所需經驗 = round(base + linear × L + quadratic × L²)，L = 目前等級。 |  |  |  |  |
| `balance.character_level.job_xp.base` | 數字 | 常數項。 |  | ≥ 0 | 調高 → 低等級升級變慢。 |  |
| `balance.character_level.job_xp.linear` | 數字 | 一次項係數。 |  | ≥ 0 | 調高 → 每一級都慢一點，中段最明顯。 |  |
| `balance.character_level.job_xp.quadratic` | 數字 | 平方項係數。 |  | ≥ 0 | 調高 → 高等級越來越難升。 |  |
| `balance.character_level.reward_base_ratio` | 數字 | 結算 Base 經驗 = floor(結算經驗 × 這個比例 × 通關倍率)。 |  | ≥ 0 | 調高 → 每局帶回的 Base 經驗變多，角色成長變快。 |  |
| `balance.character_level.reward_job_ratio` | 數字 | 結算 Job 經驗 = floor(結算 Base 經驗 × 這個比例)。 |  | ≥ 0 | 調高 → Job 等級（天賦點）來得更快。 |  |
| `balance.character_level.clear_bonus` | 數字 | 通關時結算經驗多給的比例（0.25 = ×1.25）。 |  | ≥ 0 | 調高 → 通關與陣亡的收益差距變大。 |  |

### 局內掉落

data/economy/loot.json：永久裝備與卡片的掉落機率、地上的拾取物（碎銀、磁鐵、烤肉、魂晶）。

- 資料檔：`data/economy/loot.json`；schema：`docs/schema/loot.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.loot` | 物件 | 永久裝備與卡片的掉落（S1.8-04）。機率依階級：normal、elite、miniboss、boss。 |  |  |  |  |
| `balance.loot.gear_chance` | 物件 | 掉裝備的機率（每隻）。 |  |  | 調高 → 一局拿到的裝備變多，局外成長變快。 |  |
| `balance.loot.gear_chance.normal` | 數字 | 一般怪。 |  | 0～1 |  |  |
| `balance.loot.gear_chance.elite` | 數字 | 菁英。 |  | 0～1 |  |  |
| `balance.loot.gear_chance.miniboss` | 數字 | 頭目。 |  | 0～1 |  |  |
| `balance.loot.gear_chance.boss` | 數字 | 災主。 |  | 0～1 |  |  |
| `balance.loot.gear_min_quality` | 物件 | 掉落裝備的最低品質（序號 0 普通 … 4 傳說）。 |  |  |  |  |
| `balance.loot.gear_min_quality.normal` | 整數 | 一般怪。 |  | 0～4 |  |  |
| `balance.loot.gear_min_quality.elite` | 整數 | 菁英。 |  | 0～4 |  |  |
| `balance.loot.gear_min_quality.miniboss` | 整數 | 頭目。 |  | 0～4 |  |  |
| `balance.loot.gear_min_quality.boss` | 整數 | 災主。 |  | 0～4 |  |  |
| `balance.loot.min_quality_mode` | 選項 | 最低品質怎麼套：clamp = 擲出來低於最低品質就拉到最低品質；exclude = 低於最低品質的權重歸 0 再正規化。 |  | `clamp`、`exclude` | exclude 時頭目的高品質機率比 clamp 高。 | SX-27 |
| `balance.loot.card_chance` | 物件 | 掉魔物卡片的機率（每隻）。 |  |  |  |  |
| `balance.loot.card_chance.normal` | 數字 | 一般怪。 |  | 0～1 |  |  |
| `balance.loot.card_chance.elite` | 數字 | 菁英。 |  | 0～1 |  |  |
| `balance.loot.card_chance.miniboss` | 數字 | 頭目。 |  | 0～1 |  |  |
| `balance.loot.card_chance.boss` | 數字 | 災主。 |  | 0～1 |  |  |
| `balance.loot.top_tier_chance` | 數字 | 裝備是地圖最高階級的機率（其餘是低一階）。 |  | 0～1 |  |  |
| `balance.loot.field_capacity` | 整數 | 地上最多同時幾件裝備與卡片。 |  | ≥ 1 |  |  |
| `balance.loot.drop_scatter` | 數字 | 掉落位置的散開半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.loot.magnet_radius` | 數字 | 開始被吸過來的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.loot.collect_radius` | 數字 | 撿到的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.loot.attract_speed` | 數字 | 被吸過來的初速（公尺／秒）。 |  | ≥ 0 |  |  |
| `balance.loot.attract_acceleration` | 數字 | 被吸過來的加速度（公尺／秒²）。 |  | ≥ 0 |  |  |
| `balance.silver` | 物件 | 碎銀（局內貨幣）。 |  |  |  |  |
| `balance.silver.drop_chance` | 數字 | 每隻怪掉落的機率。 |  | 0～1 |  |  |
| `balance.silver.value` | 數字 | 每個的價值。 |  | ≥ 0 |  |  |
| `balance.silver.capacity` | 整數 | 地上最多幾個（滿了併入既有的）。 |  | ≥ 1 |  |  |
| `balance.silver.magnet_radius` | 數字 | 開始被吸過來的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.silver.collect_radius` | 數字 | 撿到的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.silver.attract_speed` | 數字 | 被吸過來的初速（公尺／秒）。 |  | ≥ 0 |  |  |
| `balance.silver.attract_acceleration` | 數字 | 被吸過來的加速度（公尺／秒²）。 |  | ≥ 0 |  |  |
| `balance.silver.banner_duration` | 數字 | 撿到時橫幅顯示的秒數。 |  | ≥ 0 |  |  |
| `balance.silver.shard_tiers` | 陣列 | 魂晶合併的價值門檻（越大顯示越大顆）。 |  |  |  |  |
| `balance.magnet` | 物件 | 磁鐵（撿到後吸走全場的魂晶）。 |  |  |  |  |
| `balance.magnet.drop_chance` | 數字 | 每隻怪掉落的機率。 |  | 0～1 |  |  |
| `balance.magnet.value` | 數字 | 每個的價值。 |  | ≥ 0 |  |  |
| `balance.magnet.capacity` | 整數 | 地上最多幾個（滿了併入既有的）。 |  | ≥ 1 |  |  |
| `balance.magnet.magnet_radius` | 數字 | 開始被吸過來的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.magnet.collect_radius` | 數字 | 撿到的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.magnet.attract_speed` | 數字 | 被吸過來的初速（公尺／秒）。 |  | ≥ 0 |  |  |
| `balance.magnet.attract_acceleration` | 數字 | 被吸過來的加速度（公尺／秒²）。 |  | ≥ 0 |  |  |
| `balance.magnet.banner_duration` | 數字 | 撿到時橫幅顯示的秒數。 |  | ≥ 0 |  |  |
| `balance.magnet.shard_tiers` | 陣列 | 魂晶合併的價值門檻（越大顯示越大顆）。 |  |  |  |  |
| `balance.meat` | 物件 | 烤肉（S1.7-12～13）。 |  |  |  |  |
| `balance.meat.heal_ratio` | 數字 | 每塊回復最大 HP 的比例。 |  | 0～1 |  | S1.7-12（規格值 0.15，閘門鎖住） |
| `balance.meat.heal_min` | 數字 | 每塊最少回復的 HP。 |  | ≥ 0 |  | S1.7-12（規格值 30，閘門鎖住） |
| `balance.meat.drop_chance` | 數字 | 一般怪掉烤肉的機率。 |  | 0～1 |  | S1.7-12 |
| `balance.meat.pity_time` | 數字 | 保底：距離上一次掉落滿幾秒時，下一次擊殺必掉。 |  | ≥ 0 |  |  |
| `balance.meat.rank_drops` | 物件 | 菁英以上固定掉幾塊（階級 → 塊數）。 |  |  |  |  |
| `balance.meat.rank_drops.elite` | 整數 | 菁英。 |  | ≥ 0 |  |  |
| `balance.meat.rank_drops.miniboss` | 整數 | 頭目。 |  | ≥ 0 |  |  |
| `balance.meat.rank_drops.boss` | 整數 | 災主。 |  | ≥ 0 |  |  |
| `balance.meat.drop_spread` | 數字 | 多塊時散開的半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.meat.capacity` | 整數 | 地上最多幾塊（滿了併入既有的）。 |  | ≥ 1 |  |  |
| `balance.meat.magnet_radius` | 數字 | 開始被吸過來的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.meat.collect_radius` | 數字 | 撿到的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.meat.attract_speed` | 數字 | 被吸過來的初速（公尺／秒）。 |  | ≥ 0 |  |  |
| `balance.meat.attract_acceleration` | 數字 | 被吸過來的加速度（公尺／秒²）。 |  | ≥ 0 |  |  |
| `balance.pickups` | 物件 | 魂晶（經驗）。 |  |  |  |  |
| `balance.pickups.drop_chance` | 數字 | 每隻怪掉落的機率。 |  | 0～1 |  |  |
| `balance.pickups.value` | 數字 | 每個的價值。 |  | ≥ 0 |  |  |
| `balance.pickups.capacity` | 整數 | 地上最多幾個（滿了併入既有的）。 |  | ≥ 1 |  |  |
| `balance.pickups.magnet_radius` | 數字 | 開始被吸過來的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.pickups.collect_radius` | 數字 | 撿到的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.pickups.attract_speed` | 數字 | 被吸過來的初速（公尺／秒）。 |  | ≥ 0 |  |  |
| `balance.pickups.attract_acceleration` | 數字 | 被吸過來的加速度（公尺／秒²）。 |  | ≥ 0 |  |  |
| `balance.pickups.banner_duration` | 數字 | 撿到時橫幅顯示的秒數。 |  | ≥ 0 |  |  |
| `balance.pickups.shard_tiers` | 陣列 | 魂晶合併的價值門檻（越大顯示越大顆）。 |  |  |  |  |

### 寵物

data/pets.json：親密度與花費的規則、四隻寵物的效果、配件、寵物蛋的來源與灰盒外觀（docs/design/09-pets.md、03-formulas.md 第 22 節）。蛋來源的跨欄位規則（怪物存在、每張地圖一隻頭目＋災主、每隻寵物一個來源）在 tests/gates/data_rules.gd。

- 資料檔：`data/pets.json`；schema：`docs/schema/pets.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `rules` | 物件 | 親密度、花費、遠征後的親密度、進化倍率與跟隨。 |  |  |  |  |
| `rules.stage_thresholds` | 陣列 | 生疏、熟悉、親密、摯愛四個階段的親密度門檻（遞增）。 |  | 4 筆 |  |  |
| `rules.max_intimacy` | 整數 | 親密度上限。 |  | ≥ 1 |  |  |
| `rules.accessory_stage` | 整數 | 可以買配件的最低階段（序號 0～3）。 |  | 0～3 |  |  |
| `rules.evolve_stage` | 整數 | 可以進化的最低階段（序號 0～3）。 |  | 0～3 |  |  |
| `rules.feed_cost` | 整數 | 餵食一次的盟約印記。 |  | ≥ 0 |  |  |
| `rules.feed_intimacy` | 整數 | 餵食一次加的親密度。 |  | ≥ 0 |  |  |
| `rules.accessory_cost` | 整數 | 配件的盟約印記。 |  | ≥ 0 |  |  |
| `rules.evolve_cost` | 整數 | 進化的盟約印記。 |  | ≥ 0 |  |  |
| `rules.run_intimacy` | 整數 | 出戰的寵物每局加的親密度。 |  | ≥ 0 |  |  |
| `rules.clear_intimacy` | 整數 | 通關時出戰的寵物加的親密度（取代 run_intimacy）。 |  | ≥ 0 |  |  |
| `rules.evolved_multiplier` | 數字 | 進化後基本效果的倍率。 |  | ≥ 0 |  |  |
| `rules.follow_distance` | 數字 | 跟在玩家後面的距離（公尺）。 |  | ≥ 0 |  |  |
| `rules.follow_speed` | 數字 | 跟隨的速度（公尺／秒）。 |  | ≥ 0 |  |  |
| `rules.evolved_scale` | 數字 | 進化後灰盒外觀的縮放。 |  | ≥ 0 |  |  |
| `pets` | 陣列 | 寵物清單（順序 = 馴獸師與寵物頁的順序）。 |  |  |  |  |
| `pets[].id` | 字串 | 寵物 ID（pet_）。 |  |  |  |  |
| `pets[].name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `pets[].evolved_id` | 字串 | 進化形態的 ID（名稱的翻譯鍵用它）。 |  |  |  |  |
| `pets[].accessory_id` | 字串 | 配件 ID（acc_）。 |  |  |  |  |
| `pets[].color` | 字串 | 灰盒顏色（十六進位 RGB）。 |  |  |  |  |
| `pets[].evolved_color` | 字串 | 進化後的灰盒顏色（十六進位 RGB）。 |  |  |  |  |
| `pets[].shape` | 選項 | 灰盒形狀。 |  | `sphere`、`box`、`capsule`、`cylinder` |  |  |
| `pets[].egg_sources` | 物件 | 寵物蛋的來源：怪物 ID → 每次擊殺掉蛋的機率。已經有的寵物不掉、同一局同一種最多一顆；不吃戰利品加成與發現率。 |  |  | 調高 → 取得那隻寵物需要的局數變少（打倒來源怪的局數約 1 ÷ 機率）。 |  |
| `pets[].effect` | 物件 | 基本效果（依親密度階段）。 |  |  |  |  |
| `pets[].effect.kind` | 選項 | 效果種類：stat 數值加成、sweep 定時吸取。寵物只做輔助（WP6D.4），stat 不能是傷害類，由 tests/gates/data_rules.gd 檢查。 |  | `stat`、`sweep` |  |  |
| `pets[].effect.stat` | 字串 | stat：加成的數值（StatIds）。 |  |  |  |  |
| `pets[].effect.values` | 陣列 | 四個親密度階段的值（比例或倍率）。 |  | 4 筆 |  |  |
| `pets[].effect.value` | 數字 | 配件的固定值（比例；素質是點數）。 |  | ≥ 0 |  |  |
| `pets[].effect.evolved_value` | 數字 | 進化後的配件固定值。 |  | ≥ 0 |  |  |
| `pets[].effect.interval` | 數字 | 觸發間隔（秒）。 |  | ≥ 0 |  |  |
| `pets[].effect.evolved_interval` | 數字 | 進化後的觸發間隔（秒）。 |  | ≥ 0 |  |  |
| `pets[].accessory_effect` | 物件 | 配件的效果（穿著時才有；進化後改用 evolved_ 開頭的參數）。 |  |  |  |  |
| `pets[].accessory_effect.kind` | 選項 | 效果種類：stat 數值加成、sweep 定時吸取。寵物只做輔助（WP6D.4），stat 不能是傷害類，由 tests/gates/data_rules.gd 檢查。 |  | `stat`、`sweep` |  |  |
| `pets[].accessory_effect.stat` | 字串 | stat：加成的數值（StatIds）。 |  |  |  |  |
| `pets[].accessory_effect.values` | 陣列 | 四個親密度階段的值（比例或倍率）。 |  | 4 筆 |  |  |
| `pets[].accessory_effect.value` | 數字 | 配件的固定值（比例；素質是點數）。 |  | ≥ 0 |  |  |
| `pets[].accessory_effect.evolved_value` | 數字 | 進化後的配件固定值。 |  | ≥ 0 |  |  |
| `pets[].accessory_effect.interval` | 數字 | 觸發間隔（秒）。 |  | ≥ 0 |  |  |
| `pets[].accessory_effect.evolved_interval` | 數字 | 進化後的觸發間隔（秒）。 |  | ≥ 0 |  |  |

### 限時藥水

data/economy/potions.json：菁英與頭目掉落的限時藥水。撿到立刻生效、顯示在增益列、不佔道具欄；同種再撿重新計時、不疊加。

- 資料檔：`data/economy/potions.json`；schema：`docs/schema/potions.schema.json`
- 規格：SX-31

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `potions` | 陣列 | 藥水種類。掉落時平均抽一種。 |  |  |  |  |
| `potions[].id` | 字串 | 藥水 ID（pot_）。 |  |  |  |  |
| `potions[].name` | 字串 | 顯示名稱（同步到翻譯表 POTION_<ID>_NAME）。 |  |  |  |  |
| `potions[].stat` | 選項 | 加成的數值（StatIds）。 |  | `discovery`、`xp_gain`、`silver_gain` |  |  |
| `potions[].value` | 數字 | 加成量（比例，0.5 = +50%）。 |  | ≥ 0 | 調高 → 撿到藥水的那段時間收益更高。 |  |
| `potions[].duration` | 數字 | 持續秒數；同種再撿從頭計時。 |  | ≥ 0 |  |  |
| `potions[].diminish` | 布林 | true：數值先過 curves.json 的 by_source.potion 再和其他來源相加。 |  |  |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.potion_drops` | 物件 | 藥水的掉落與拾取。 |  |  |  |  |
| `balance.potion_drops.chance` | 物件 | 每隻死亡時掉一瓶的機率（依階級；一般怪不掉）。 |  |  | 調高 → 藥水更常見，局內收益更高。 |  |
| `balance.potion_drops.chance.elite` | 數字 | 菁英。 |  | 0～1 |  |  |
| `balance.potion_drops.chance.miniboss` | 數字 | 頭目。 |  | 0～1 |  |  |
| `balance.potion_drops.chance.boss` | 數字 | 災主。 |  | 0～1 |  |  |
| `balance.potion_drops.capacity` | 整數 | 每種藥水同時留在地上的上限（瓶）；滿了併入既有的一瓶（撿到仍只算一次生效）。缺少時是 0 = 不掉。 |  | ≥ 0 |  |  |
| `balance.potion_drops.magnet_radius` | 數字 | 開始被吸過來的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.potion_drops.collect_radius` | 數字 | 撿到的距離（公尺）。 |  | ≥ 0 |  |  |
| `balance.potion_drops.attract_speed` | 數字 | 被吸住後的初速（公尺／秒）。 |  | ≥ 0 |  |  |
| `balance.potion_drops.attract_acceleration` | 數字 | 被吸住後的加速度（公尺／秒²）。 |  | ≥ 0 |  |  |

### 抽選特權

data/draft/privileges.json：重抽、放逐、專注、變換神祇的上限（兩階段）、初始等級與升級花費（第 18 節；M-42）。

- 資料檔：`data/draft/privileges.json`；schema：`docs/schema/privileges.schema.json`
- 規格：第 18 節

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.privileges` | 物件 | 五種特權與階段二的解鎖條件。 |  |  |  |  |
| `balance.privileges.stage_two_requires` | 字串 | 階段二的解鎖條件：帳號通關這張地圖（cleared_maps）之後，特權才能升過 stage_one_max（M-42：主線 5）。空字串 = 一開始就解鎖。 |  |  | 換成較早的地圖 → 階段二提早開放。 |  |
| `balance.privileges.reroll_all` | 物件 | 重抽全部：每局次數 = 等級；階段一升到 stage_one_max、階段二升到 max；升一級的傳頌點數 = cost_base + floor(cost_step × 已升級數)。 |  |  |  |  |
| `balance.privileges.reroll_all.max` | 整數 | 等級上限（階段二）。 |  | ≥ 0 |  |  |
| `balance.privileges.reroll_all.stage_one_max` | 整數 | 階段一的等級上限（通關 stage_two_requires 之前）。 |  | ≥ 0 | 調高 → 前期能升更多次。 |  |
| `balance.privileges.reroll_all.initial` | 整數 | 初始等級（不花點數）。 |  | ≥ 0 | 調高 → 開局就有更多次數。 |  |
| `balance.privileges.reroll_all.cost_base` | 整數 | 第一次升級的點數。 |  | ≥ 0 |  |  |
| `balance.privileges.reroll_all.cost_step` | 數字 | 每多升一級多花的點數（取 floor）。 |  | ≥ 0 | 調高 → 後面幾級更貴。 |  |
| `balance.privileges.reroll_card` | 物件 | 重抽卡片：每局次數 = 等級；階段一升到 stage_one_max、階段二升到 max；升一級的傳頌點數 = cost_base + floor(cost_step × 已升級數)。 |  |  |  |  |
| `balance.privileges.reroll_card.max` | 整數 | 等級上限（階段二）。 |  | ≥ 0 |  |  |
| `balance.privileges.reroll_card.stage_one_max` | 整數 | 階段一的等級上限（通關 stage_two_requires 之前）。 |  | ≥ 0 | 調高 → 前期能升更多次。 |  |
| `balance.privileges.reroll_card.initial` | 整數 | 初始等級（不花點數）。 |  | ≥ 0 | 調高 → 開局就有更多次數。 |  |
| `balance.privileges.reroll_card.cost_base` | 整數 | 第一次升級的點數。 |  | ≥ 0 |  |  |
| `balance.privileges.reroll_card.cost_step` | 數字 | 每多升一級多花的點數（取 floor）。 |  | ≥ 0 | 調高 → 後面幾級更貴。 |  |
| `balance.privileges.banish` | 物件 | 放逐：每局次數 = 等級；階段一升到 stage_one_max、階段二升到 max；升一級的傳頌點數 = cost_base + floor(cost_step × 已升級數)。 |  |  |  |  |
| `balance.privileges.banish.max` | 整數 | 等級上限（階段二）。 |  | ≥ 0 |  |  |
| `balance.privileges.banish.stage_one_max` | 整數 | 階段一的等級上限（通關 stage_two_requires 之前）。 |  | ≥ 0 | 調高 → 前期能升更多次。 |  |
| `balance.privileges.banish.initial` | 整數 | 初始等級（不花點數）。 |  | ≥ 0 | 調高 → 開局就有更多次數。 |  |
| `balance.privileges.banish.cost_base` | 整數 | 第一次升級的點數。 |  | ≥ 0 |  |  |
| `balance.privileges.banish.cost_step` | 數字 | 每多升一級多花的點數（取 floor）。 |  | ≥ 0 | 調高 → 後面幾級更貴。 |  |
| `balance.privileges.focus` | 物件 | 專注：每局次數 = 等級；階段一升到 stage_one_max、階段二升到 max；升一級的傳頌點數 = cost_base + floor(cost_step × 已升級數)。 |  |  |  |  |
| `balance.privileges.focus.max` | 整數 | 等級上限（階段二）。 |  | ≥ 0 |  |  |
| `balance.privileges.focus.stage_one_max` | 整數 | 階段一的等級上限（通關 stage_two_requires 之前）。 |  | ≥ 0 | 調高 → 前期能升更多次。 |  |
| `balance.privileges.focus.initial` | 整數 | 初始等級（不花點數）。 |  | ≥ 0 | 調高 → 開局就有更多次數。 |  |
| `balance.privileges.focus.cost_base` | 整數 | 第一次升級的點數。 |  | ≥ 0 |  |  |
| `balance.privileges.focus.cost_step` | 數字 | 每多升一級多花的點數（取 floor）。 |  | ≥ 0 | 調高 → 後面幾級更貴。 |  |
| `balance.privileges.swap_god` | 物件 | 變換神祇：每局次數 = 等級；階段一升到 stage_one_max、階段二升到 max；升一級的傳頌點數 = cost_base + floor(cost_step × 已升級數)。 |  |  |  |  |
| `balance.privileges.swap_god.max` | 整數 | 等級上限（階段二）。 |  | ≥ 0 |  |  |
| `balance.privileges.swap_god.stage_one_max` | 整數 | 階段一的等級上限（通關 stage_two_requires 之前）。 |  | ≥ 0 | 調高 → 前期能升更多次。 |  |
| `balance.privileges.swap_god.initial` | 整數 | 初始等級（不花點數）。 |  | ≥ 0 | 調高 → 開局就有更多次數。 |  |
| `balance.privileges.swap_god.cost_base` | 整數 | 第一次升級的點數。 |  | ≥ 0 |  |  |
| `balance.privileges.swap_god.cost_step` | 數字 | 每多升一級多花的點數（取 floor）。 |  | ≥ 0 | 調高 → 後面幾級更貴。 |  |

### 2 轉職業

data/classes/ 的 2 轉職業檔（盧恩劍士、世界樹大賢者；M-21、M-22）。武器、閃避、每級 HP 沿用 1 轉職業，這裡只放轉職後不同的部分。available 是 false 時不能選也不能轉職，天賦樹只供預覽；改成 true 時，閘門 tests/gates/data_rules.gd 的 promotion_problems 要求每個天賦節點有效果、每個技能有資料。

- 資料檔：`data/classes/rune_blade.json`、`data/classes/archmage.json`；schema：`docs/schema/promotions.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `order` | 整數 | 職業的順序（小的在前）。 |  | ≥ 0 |  |  |
| `class` | 物件 | 職業資料。 |  |  |  |  |
| `class.id` | 字串 | 職業 ID。 |  |  |  |  |
| `class.name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `class.desc` | 字串 | 說明（同步到翻譯表）。 |  |  |  |  |
| `class.job_tier` | 選項 | 職業階段：2 轉職業固定是 2。 |  | `2` |  |  |
| `class.parent_class` | 字串 | 哪個 1 轉職業轉職而來（職業 ID）。 |  |  |  |  |
| `class.available` | 布林 | 能不能轉職。 |  |  |  |  |
| `class.active_slots` | 整數 | 主動技能欄的格數（普攻另計；S1.5-03）。 | 格 | ≥ 1 | 調大 → 一局能帶更多技能，強化卡會分散到更多技能。 |  |
| `class.promotion_bonuses` | 物件 | 轉職的面板與永久素質加成（classes.md 第 2.2 節）。 |  |  |  |  |
| `class.promotion_bonuses.base_hp` | 數字 | 轉職後的職業基礎 HP（取代 1 轉的 base_hp）。 | HP | ≥ 1 | 調高 → 轉職後更耐打。 |  |
| `class.promotion_bonuses.base_armor` | 數字 | 轉職後的職業基礎 DEF（取代 1 轉的 base_armor）。 | DEF | ≥ 0 | 調高 → 轉職後承受的傷害變少。 |  |
| `class.promotion_bonuses.attributes` | 物件 | 永久加上的六項素質（加在角色的配點上）。 | 點 |  |  |  |
| `class.promotion_bonuses.attributes.str` | 整數 | 力量。 |  | ≥ 0 |  |  |
| `class.promotion_bonuses.attributes.agi` | 整數 | 敏捷。 |  | ≥ 0 |  |  |
| `class.promotion_bonuses.attributes.vit` | 整數 | 體力。 |  | ≥ 0 |  |  |
| `class.promotion_bonuses.attributes.int` | 整數 | 智力。 |  | ≥ 0 |  |  |
| `class.promotion_bonuses.attributes.dex` | 整數 | 靈巧。 |  | ≥ 0 |  |  |
| `class.promotion_bonuses.attributes.luk` | 整數 | 幸運。 |  | ≥ 0 |  |  |
| `class.innate_skills` | 陣列 | 轉職就學會的 2 轉基礎技能（不耗天賦點），一條天賦分支一個；天賦頁頂端顯示用。 |  | 3 筆 |  |  |
| `class.innate_skills[].branch` | 字串 | 天賦分支 ID。 |  |  |  |  |
| `class.innate_skills[].id` | 字串 | 技能 ID。 |  |  |  |  |
| `class.innate_skills[].name` | 字串 | 技能名稱（技能資料檔做出來之前，同步到翻譯表用這裡的）。 |  |  |  |  |
| `class.innate_skills[].desc` | 字串 | 技能說明（同上）。 |  |  |  |  |

### 品質

data/stats/quality.json：五種品質（普通、優良、稀有、史詩、傳說）的機率與發現率的影響。升級卡、寶箱卡、裝備共用。

- 資料檔：`data/stats/quality.json`；schema：`docs/schema/quality.schema.json`

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.quality` | 物件 | 品質權重（03-formulas.md 第 13 節）。 |  |  |  |  |
| `balance.quality.quality_base` | 陣列 | 發現率 0 時五種品質的權重（百分點，依序普通 … 傳說）。 |  | 5 筆 | 高品質的權重調高 → 升級卡、寶箱、裝備整體變強。 |  |
| `balance.quality.quality_shift_per_10pct` | 數字 | 發現率每 10% 從普通移走幾個百分點。 |  | ≥ 0 | 調高 → 發現率對品質的影響更大。 |  |
| `balance.quality.quality_shift_split` | 陣列 | discovery_model = shift：移走的百分點分給優良、稀有、史詩、傳說的比例。 |  | 4 筆 |  |  |
| `balance.quality.discovery_model` | 選項 | 發現率怎麼改變品質權重：shift = 從普通移走百分點（quality_shift_*）；exponential = e = d/(1+d)，第 i 級權重 × (1+e)^i 再正規化。 |  | `shift`、`exponential` | exponential 時發現率對傳說的影響最大、對優良最小。 | SX-27 |
| `balance.quality.upgrade_multipliers` | 陣列 | scale = multiplier 的詞條依品質乘的倍率（普通 … 傳說）。 |  | 5 筆 | 高品質的倍率調高 → 好卡更好，發現率更值錢。 | SX-27 |
| `balance.quality.integer_upgrades` | 陣列 | scale = integer 的詞條（數量卡）依品質給的整數（普通 … 傳說）。 |  | 5 筆 |  | S1.5-05 |
| `balance.quality.legendary_upgrade_mode` | 選項 | 傳說卡的數值：none = 照詞條自己的尺度；dual_epic_plus_rare = 史詩值 + 稀有值；multiplier_3x = 基礎 × upgrade_multipliers[4]。 |  | `none`、`dual_epic_plus_rare`、`multiplier_3x` |  | SX-27 |

### 精煉

data/economy/refine.json：鐵匠的精煉（第 17 節）與礦石（16.2 節）。

- 資料檔：`data/economy/refine.json`；schema：`docs/schema/refine.schema.json`
- 規格：SX-11

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `ores` | 陣列 | 礦石：精煉到哪一級用哪一種；行商販售的在購買頁用碎銀買。 |  |  |  |  |
| `ores[].id` | 字串 | 礦石 ID（ore_）。 |  |  |  |  |
| `ores[].name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `ores[].desc` | 字串 | 說明（同步到翻譯表）。 |  |  |  |  |
| `ores[].price` | 整數 | 價格（碎銀）。 |  | ≥ 0 | 調高 → 精煉的實際花費變高。 |  |
| `ores[].for_sale` | 布林 | 行商賣不賣（預設賣）。不賣的只能從地圖取得，購買頁不列出。 |  |  |  |  |
| `ores[].daily_limit` | 整數 | 行商每天限購幾個（本機日期；沒寫 = 不限）。 |  | ≥ 1 | 調高 → 高一階的精煉更快達成。 |  |
| `ores[].refine_min` | 整數 | 用在 +refine_min～+refine_max。 |  | 1～10 |  |  |
| `ores[].refine_max` | 整數 | 同上。 |  | 1～10 |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.refine` | 物件 | 精煉的成功率與費用；索引 = 目標等級 − 1（+1～+10）。 |  |  |  | 第 17 節 |
| `balance.refine.success_rates` | 陣列 | 成功率；+1～+6 必須是 1.0（規格）。失敗時裝備碎掉、卡片退回。 |  | 10 筆 | 調低 → 高精煉更稀有、更花錢。 |  |
| `balance.refine.ores_by_level` | 陣列 | 每次嘗試消耗的礦石個數（不論成敗）。 |  | 10 筆 |  |  |
| `balance.refine.silver_by_level` | 陣列 | 每次嘗試的碎銀（不論成敗）。 |  | 10 筆 | 調高 → 精煉更花錢，碎銀更值錢。 |  |
| `balance.refine.base_max_refine` | 整數 | 一開始能精煉到的上限；通關 unlock_max_refine_map 之後是 gear.max_refine。 |  | 1～10 | 調高 → 高精煉提早開放。 |  |
| `balance.refine.unlock_max_refine_map` | 字串 | 通關這張地圖（帳號 cleared_maps）之後，精煉上限放寬到 gear.max_refine。 |  |  |  |  |

### 寶箱道具

data/draft/run_items.json：寶箱的靈藥、祝福、料理（局內道具），以及道具欄、寶箱價格與寶箱的設定。

- 資料檔：`data/draft/run_items.json`；schema：`docs/schema/run_items.schema.json`
- 規格：S1.6-01～S1.6-04

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `items` | 陣列 | 道具清單。數值依品質在 min～max 線性取值。 |  |  |  |  |
| `items[].id` | 字串 | 道具 ID（elx_ 靈藥、bls_ 祝福、dish_ 料理）。 |  |  |  |  |
| `items[].name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `items[].category` | 選項 | 種類：elixir（靈藥）、blessing（祝福）、dish（料理）。 |  | `elixir`、`blessing`、`dish` |  |  |
| `items[].group` | 字串 | 同性質道具的組別：持有同組的任一件後，同組其他道具不再出現（已持有那件的升級照出）。加同一個 stat 的道具必須同組（閘門）；自成一組時寫道具 ID。 |  |  | 把道具併成一組 → 寶箱裡選了其中一件，其他件就不再出現。 |  |
| `items[].stat` | 字串 | 加成的數值（StatIds）。 |  |  |  |  |
| `items[].min` | 數字 | 普通品質的值。 |  |  | 調高 → 低品質的道具也有感。 |  |
| `items[].max` | 數字 | 傳說品質的值。 |  |  | 調高 → 高品質道具更強。 |  |
| `items[].display` | 選項 | 卡面顯示：flat、percent、percent_reduction（減少 n%）、periodic_heal（每 n 秒回復）。 |  | `flat`、`percent`、`percent_reduction`、`periodic_heal` |  |  |
| `items[].classes` | 陣列 | 只出現在這些職業（沒有 = 都會出）。 |  |  |  |  |
| `items[].legendary_extra` | 物件 | 傳說品質另給的一項加成。 |  |  |  |  |
| `items[].legendary_extra.stat` | 字串 | 加成的數值（StatIds）。 |  |  |  |  |
| `items[].legendary_extra.value` | 數字 | 加成的值。 |  |  |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.run_items` | 物件 | 道具欄。 |  |  |  |  |
| `balance.run_items.slots` | 整數 | 每局最多攜帶幾件道具。 |  | ≥ 1 |  | S1.6-02 |
| `balance.run_items.item_weight` | 數字 | 寶箱卡池裡道具卡的權重。 |  | ≥ 0 |  |  |
| `balance.run_items.periodic_heal_interval` | 數字 | 回復祝福每幾秒回復一次。 |  | ≥ 0.1 |  |  |
| `balance.chest_price` | 物件 | 第 n 個寶箱的價格 = base + linear × n + quadratic × n²（n 從 0 起算，03-formulas.md 第 14 節）。 |  |  | 調高 → 一局開得起的寶箱變少，道具與神祇來得慢。 |  |
| `balance.chest_price.base` | 數字 | 第一個寶箱的價格（碎銀）。 |  | ≥ 0 |  |  |
| `balance.chest_price.linear` | 數字 | 每多開一個的線性漲幅。 |  | ≥ 0 |  |  |
| `balance.chest_price.quadratic` | 數字 | 每多開一個的平方漲幅。 |  | ≥ 0 |  |  |
| `balance.chests` | 物件 | 地上的寶箱。 |  |  |  |  |
| `balance.chests.radius` | 數字 | 寶箱的碰撞半徑（公尺）。 |  | ≥ 0 |  |  |
| `balance.chests.open_radius` | 數字 | 多近可以開（公尺）。 |  | ≥ 0 |  |  |
| `balance.chests.cards` | 整數 | 開寶箱出幾張卡。 |  | ≥ 1 |  |  |
| `balance.chests.max_on_field` | 整數 | 地上最多同時幾個寶箱。 |  | ≥ 1 |  |  |
| `balance.chests.overflow_silver` | 數字 | 超過上限時改給的碎銀。 |  | ≥ 0 |  |  |

### 主動技能與普攻

data/skills/<職業>/<技能>.json：一個檔一個技能（含普攻，behavior = basic_attack）。新增技能照 .claude/skills/add-skill 的檢查表。skill_type 必須等於 tags[0]、damage_category 和 scaling 一致（test_gate_schema 檢查）。格式範例（劍舞、法師混合技，不進遊戲）在 tests/fixtures/skill_examples/，同一個閘門驗證。

- 資料檔：`data/skills/*/*.json`；schema：`docs/schema/skill.schema.json`
- 規格：S1.5-04、S1.7-07、SX-28

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `id` | 字串 | 技能 ID（劍士 sw_、魔法師 mg_）。 |  |  |  |  |
| `name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `desc` | 字串 | 說明（同步到翻譯表）。 |  |  |  |  |
| `class` | 選項 | 職業 ID。 |  | `swordsman`、`mage` |  |  |
| `tags` | 陣列 | 技能標籤；第一個是類型，決定合法的升級詞條（level_up.json 的 tags）。 |  | 1～∞ 筆 |  |  |
| `behavior` | 選項 | 行為腳本 ID（level_up.json 的 behaviors；普攻是 basic_attack）。 |  | `basic_attack`、`single`、`multi`、`projectile`、`area`、`control`、`zone`、`orbit`、`buff`、`line`、`chain`、`fire_wall` |  |  |
| `scaling` | 選項 | 吃哪個攻擊力：atk、matk，hybrid = 兩者相加（S1.7-07）。 |  | `atk`、`matk`、`hybrid` |  |  |
| `base_multiplier` | 數字 | 技能倍率（× 攻擊力）。0 = 不造成傷害（增益）。 |  | ≥ 0 | 直接決定這個技能的傷害。 |  |
| `power_terms` | 物件 | 換算項（03-formulas.md 第 3.2 節，M-51.2）：數值 ID → 係數，加在「攻擊力 × 倍率」上，和它吃同一份技能加成。armor = 固定護甲、shield_def = 盾牌的 DEF。盾擊是 shield_def 3.0、armor 25.0。霸體反震的換算項寫在 params.thorns.power_terms。 |  |  | 堆護甲、換高 DEF 盾牌時這個技能的傷害漲多少。 |  |
| `power_terms.armor` | 數字 | 固定護甲的係數。 |  | ≥ 0 |  |  |
| `power_terms.shield_def` | 數字 | 盾牌 DEF 的係數。 |  | ≥ 0 |  |  |
| `quality_stat` | 選項 | 新技能卡的品質加成加在哪裡：damage（倍率）、duration（持續時間）、strength（增益數值）。 |  | `damage`、`duration`、`strength` |  |  |
| `base_cooldown` | 數字 | 基礎冷卻（秒；普攻沒有，用武器間隔或 fixed_interval）。 |  | ≥ 0 |  |  |
| `base_cast` | 數字 | 基礎詠唱時間（秒；0 = 瞬發）。 |  | ≥ 0 |  |  |
| `cast_threshold` | 選項 | DEX 免詠唱門檻用哪一條：single（100 DEX）或 area（150 DEX）。 |  | `single`、`area` |  |  |
| `range` | 數字 | 索敵與施放距離（公尺）。 |  | ≥ 0 |  |  |
| `is_basic_skill` | 布林 | 是否是普攻。 |  |  |  |  |
| `affix_pool` | 陣列 | 這個技能的升級卡會出的詞條（必須是 tags[0] 的合法詞條的子集）。 |  |  |  |  |
| `god` | 字串 | 可以轉化這個技能的神祇 ID（空字串 = 沒有）。 |  |  |  |  |
| `icon` | 字串 | 圖示路徑。 |  |  |  |  |
| `greybox_color` | 字串 | 灰盒特效的顏色（十六進位 RGB）。 |  |  |  |  |
| `params` | 物件 | 行為腳本的參數（依 behavior 而不同，見各行為腳本）。增益技能的 assumed_hp_lost：生效期間天賦的殘血條件（背水、飲血）與血怒當作至少已損失這個比例的 HP（狂戰怒吼 0.5，M-44 第 3 點⑥）。 |  |  |  |  |
| `on_hit` | 陣列 | 命中時附加的效果。 |  |  |  |  |
| `on_hit[].status` | 選項 | 效果種類。 |  | `bleed`、`burn`、`explode`、`freeze`、`frostbite`、`knockback`、`poison`、`pull`、`slow`、`stun`、`vulnerable` |  |  |
| `on_hit[].amount` | 數字 | 數值（依種類：易傷比例等）。 |  |  |  |  |
| `on_hit[].chance` | 數字 | 觸發機率（比例）。 |  | 0～1 |  |  |
| `on_hit[].distance` | 數字 | 擊退或拉近的距離（公尺）。 |  | ≥ 0 |  |  |
| `on_hit[].duration` | 數字 | 持續時間（秒）。持續傷害（burn、bleed、poison、frostbite）是加在 combat.json statuses.dots 的時間上。 |  | ≥ 0 |  |  |
| `on_hit[].factor` | 數字 | 緩速等的比例。 |  | 0～1 |  |  |
| `on_hit[].multiplier` | 數字 | 爆炸的倍率（× 這一下的傷害）；持續傷害是加在 combat.json statuses.dots 的狀態倍率上（× 這一下的未爆擊傷害）。 |  | ≥ 0 |  |  |
| `on_hit[].stacks` | 整數 | 持續傷害一次上幾層（沒寫 = 1）。 |  | ≥ 1 |  |  |
| `on_hit[].radius` | 數字 | 爆炸等的半徑（公尺）。 |  | ≥ 0 |  |  |
| `on_hit[].scale` | 數字 | 持續傷害的跳傷再 × (1 + scale)（天賦斷刃深創、熾刃共鳴加的；技能資料本身不寫）。 |  | ≥ 0 |  |  |
| `kind` | 選項 | 普攻的種類：melee_single（近戰單體）或 projectile（投射物）。 |  | `melee_single`、`projectile` |  |  |
| `fixed_interval` | 數字 | 普攻沒有武器時的間隔（秒）。 |  | ≥ 0 |  |  |
| `use_weapon_interval` | 布林 | 普攻間隔是否用武器類別的 attack_interval。 |  |  |  |  |
| `requires_shield` | 布林 | 要持盾才能施放。 |  |  |  |  |
| `requires_weapon` | 陣列 | 限定的武器類別（weapon_classes 的 ID）。 |  |  |  |  |
| `skill_type` | 選項 | 類型（= tags[0]），介面顯示用。 |  | `single`、`multi`、`projectile`、`area`、`control`、`zone`、`orbit`、`buff` |  | SX-28 |
| `damage_category` | 選項 | 傷害種類：physical（物理／吃 ATK）、magical（魔法／吃 MATK）、both（兩者）、none（不造成傷害）。 |  | `physical`、`magical`、`both`、`none` |  | SX-28 |
| `range_style` | 選項 | 施放距離的種類：melee（近戰）、ranged（遠程）、aura（自身周圍）。 |  | `melee`、`ranged`、`aura` |  | SX-28 |
| `element` | 選項 | 屬性（data/combat/elements.json 的七屬性；名稱鍵 ELEMENT_ 加大寫）。 |  | `neutral`、`water`、`earth`、`fire`、`wind`、`holy`、`dark` |  | SX-38 |
| `target_rule` | 選項 | 目標規則：single、multi、all_in_area、line、chain、projectile_path、self。 |  | `single`、`multi`、`all_in_area`、`line`、`chain`、`projectile_path`、`self` |  | SX-28 |

### 命中狀態

data/monsters/statuses.json：怪物招式命中玩家時給的異常狀態（招式與餘燼的 status 欄位指向這裡的 ID；03-formulas.md 第 9.1 節）與玩家異常狀態的共用參數。屬性不決定狀態（SX-38）。

- 資料檔：`data/monsters/statuses.json`；schema：`docs/schema/statuses.schema.json`
- 規格：SX-38

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.hit_statuses` | 物件 | 狀態 ID → 設定。 |  |  |  |  |
| `balance.hit_statuses.<鍵>.color` | 字串 | 帶這個狀態的招式的預警顏色（16 進位 RGB）。 |  |  |  |  |
| `balance.hit_statuses.<鍵>.effect` | 物件 | 給玩家的狀態（PlayerStatuses.apply 的參數）。 |  |  |  |  |
| `balance.hit_statuses.<鍵>.effect.id` | 選項 | 狀態種類：slow 緩速、root 定身、dot 持續傷害。 |  | `slow`、`root`、`dot` |  |  |
| `balance.hit_statuses.<鍵>.effect.kind` | 選項 | dot 的種類（顯示名稱 PLAYER_STATUS_ 加大寫）：burn 燃燒、poison 中毒、corrosion 侵蝕。 |  | `burn`、`poison`、`corrosion` |  |  |
| `balance.hit_statuses.<鍵>.effect.strength` | 數字 | slow 的緩速比例（0～1；移動速度 × (1 − strength)）。 |  | 0～1 |  |  |
| `balance.hit_statuses.<鍵>.effect.ratio` | 數字 | dot 的總傷害 = 那一下實際受到的傷害 × ratio，在 duration 內平均扣完。 |  | ≥ 0 |  |  |
| `balance.hit_statuses.<鍵>.effect.duration` | 數字 | 持續秒數（定身另受 player_statuses.root_max 限制）。 | 秒 | ≥ 0 |  |  |
| `balance.player_statuses` | 物件 | 玩家異常狀態的共用參數。 |  |  |  |  |
| `balance.player_statuses.tick` | 數字 | 持續傷害與毒池每下的間隔。 | 秒 | ≥ 0 |  |  |
| `balance.player_statuses.root_max` | 數字 | 定身最多幾秒（不論狀態寫多久）。 | 秒 | ≥ 0 |  |  |

### 侏儒行商

data/economy/trader.json：販賣裝備與卡片的價格（16.2 節）。帳號的碎銀只有賣東西這一個來源。

- 資料檔：`data/economy/trader.json`；schema：`docs/schema/trader.schema.json`
- 規格：S1.10-04

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.trader` | 物件 | 售價。 |  |  |  |  |
| `balance.trader.silver_per_gear_score` | 數字 | 裝備的碎銀售價 = round(這個數 × 單件戰備值)。 |  | ≥ 0 | 調高 → 賣裝備賺更多碎銀，精煉與重置更容易負擔。 |  |
| `balance.trader.marks_per_tier_by_quality` | 陣列 | 裝備的盟約印記 = 品質的每階印記 × 階級；依品質（普通～傳說）。 |  | 5 筆 |  |  |
| `balance.trader.card_prices` | 物件 | 卡片售價，依怪物的階級。 |  |  |  |  |
| `balance.trader.card_prices.normal` | 物件 | 一般怪卡片的售價（每張）。 |  |  |  |  |
| `balance.trader.card_prices.normal.silver` | 整數 | 碎銀。 |  | ≥ 0 |  |  |
| `balance.trader.card_prices.normal.marks` | 整數 | 盟約印記。 |  | ≥ 0 |  |  |
| `balance.trader.card_prices.miniboss` | 物件 | 頭目卡片的售價（每張）。 |  |  |  |  |
| `balance.trader.card_prices.miniboss.silver` | 整數 | 碎銀。 |  | ≥ 0 |  |  |
| `balance.trader.card_prices.miniboss.marks` | 整數 | 盟約印記。 |  | ≥ 0 |  |  |
| `balance.trader.card_prices.boss` | 物件 | 災主卡片的售價（每張）。 |  |  |  |  |
| `balance.trader.card_prices.boss.silver` | 整數 | 碎銀。 |  | ≥ 0 |  |  |
| `balance.trader.card_prices.boss.marks` | 整數 | 盟約印記。 |  | ≥ 0 |  |  |
| `balance.trader.bulk_count` | 整數 | 買礦石的「一次多個」是幾個。 |  | ≥ 1 |  |  |

### 武器

data/equipment/weapons.json：武器基底與武器類別（普攻間隔、近戰或遠程）。

- 資料檔：`data/equipment/weapons.json`；schema：`docs/schema/weapons.schema.json`
- 規格：S1.9-01、S1.7-01、S1.7-05

| 欄位 | 型別 | 說明 | 單位 | 範圍 | 調整的影響 | 規格／公式 |
| --- | --- | --- | --- | --- | --- | --- |
| `bases` | 陣列 | 武器基底。基礎數值在 Tier 1 的 min～max 取整數，再乘階級成長。 |  |  |  |  |
| `bases[].id` | 字串 | 基底 ID（eq_）。 |  |  |  |  |
| `bases[].name` | 字串 | 顯示名稱（同步到翻譯表）。 |  |  |  |  |
| `bases[].slot` | 選項 | 部位，固定 weapon。 |  | `weapon` |  |  |
| `bases[].tiers` | 陣列 | 這個基底會掉的階級範圍 [最低, 最高]（M-04：第 1 套 T1～T2）；沒有寫 = 每個階級都會掉。掉落只挑範圍和地圖 gear_tiers 重疊的基底。 |  | 2 筆 |  |  |
| `bases[].class` | 選項 | 職業。 |  | `swordsman`、`mage` |  |  |
| `bases[].weapon_class` | 字串 | 武器類別（balance.weapon_classes 的 ID）。 |  |  |  |  |
| `bases[].series` | 選項 | 附加能力的系列（只決定詞條池，和 attack_type 無關）：melee 近距離、ranged 遠距離、magic 魔法（SX-39）。 |  | `melee`、`ranged`、`magic` |  |  |
| `bases[].stat` | 選項 | 基礎數值：equipment_atk 或 equipment_matk。 |  | `equipment_atk`、`equipment_matk` |  |  |
| `bases[].min` | 整數 | Tier 1 的最小值。 |  | ≥ 0 |  |  |
| `bases[].max` | 整數 | Tier 1 的最大值。 |  | ≥ 0 |  |  |
| `bases[].blocks_shield` | 布林 | 是否佔用盾牌欄（雙手武器；M-03 起法杖可以持盾）。 |  |  |  |  |
| `balance` | 物件 | 平衡區段。 |  |  |  |  |
| `balance.weapon_classes` | 物件 | 武器類別 ID → 設定。 |  |  |  |  |
| `balance.weapon_classes.<鍵>.attack_interval` | 數字 | 普攻的基礎間隔（秒）。 |  | ≥ 0.05 | 調小 → 這類武器的普攻更快。 |  |
| `balance.weapon_classes.<鍵>.attack_type` | 選項 | 近戰（melee：ATK 用 atk_melee）或遠程（ranged：ATK 用 atk_ranged）。 |  | `melee`、`ranged` |  | S1.7-01、S1.7-05 |

## 2. 其他區段（引擎與呈現）

沒有 schema 逐欄記載的區段：只列欄位與型別（陣列的元素合併列出），說明是資料裡的 `_doc`。

### `data/classes/player.json` → `balance.player`

| 欄位 | 型別 |
| --- | --- |
| `move_speed` | 數字 |
| `radius` | 數字 |
| `turn_rate` | 數字 |

### `data/combat/elements.json` → `balance.races`

| 欄位 | 型別 |
| --- | --- |
| （整個值） | 陣列（字串） |

### `data/engine/crowd.json` → `balance.navigation`

| 欄位 | 型別 |
| --- | --- |
| `grid_margin` | 數字 |
| `stuck_time` | 數字 |
| `stuck_progress_ratio` | 數字 |

### `data/engine/crowd.json` → `balance.enemies`

| 欄位 | 型別 |
| --- | --- |
| `capacity` | 數字 |
| `hash_cell_size` | 數字 |
| `separation_stiffness` | 數字 |
| `core_ratio` | 數字 |
| `soft_separation_rate` | 數字 |
| `yield_margin` | 數字 |
| `contact_range` | 數字 |
| `default_attack_range` | 數字 |
| `contact_interval` | 數字 |
| `hit_flash_time` | 數字 |
| `flow_radius` | 數字 |
| `flow_interval` | 數字 |
| `flow_cells_per_frame` | 數字 |
| `flow_margin` | 數字 |
| `flow_wall_cost` | 數字 |
| `boss_wall_radius` | 數字 |
| `cast_limit` | 數字 |

### `data/engine/effects.json` → `balance.projectiles`

| 欄位 | 型別 |
| --- | --- |
| `capacity` | 數字 |
| `lifetime_slack` | 數字 |
| `hostile_capacity` | 數字 |

### `data/engine/effects.json` → `balance.damage_numbers`

| 欄位 | 型別 |
| --- | --- |
| `capacity` | 數字 |
| `lifetime` | 數字 |
| `rise_speed` | 數字 |
| `start_height` | 數字 |
| `player_hit_merge` | 數字 |

### `data/engine/hud.json` → `balance.minimap`

| 欄位 | 型別 |
| --- | --- |
| `spans` | 陣列（數字） |
| `default_zoom` | 數字 |
| `refresh_interval` | 數字 |

### `data/engine/hud.json` → `balance.ambience`

| 欄位 | 型別 |
| --- | --- |
| `times` | 陣列（物件） |
| `times[].id` | 字串 |
| `times[].sun_color` | 字串 |
| `times[].sun_energy` | 數字 |
| `times[].sun_pitch_deg` | 數字 |
| `times[].ambient_color` | 字串 |
| `times[].ambient_energy` | 數字 |
| `times[].background` | 字串 |
| `weathers` | 陣列（物件） |
| `weathers[].id` | 字串 |
| `weathers[].sun_scale` | 數字 |
| `weathers[].ambient_scale` | 數字 |
| `weathers[].fog_density` | 數字 |
| `weathers[].fog_color` | 字串 |

### `data/engine/system.json` → `balance.save`

| 欄位 | 型別 |
| --- | --- |
| `max_characters` | 數字 |
| `default_settings` | 物件 |
| `default_settings.master_volume` | 數字 |
| `default_settings.music_volume` | 數字 |
| `default_settings.sfx_volume` | 數字 |
| `default_settings.window_mode` | 字串 |
| `default_settings.resolution` | 字串 |
| `default_settings.camera_wheel_zoom` | 布林 |
| `default_settings.camera_sensitivity` | 數字 |
| `default_settings.camera_invert_pitch` | 布林 |
| `name_max_length` | 數字 |

### `data/engine/system.json` → `balance.settings`

| 欄位 | 型別 |
| --- | --- |
| `window_modes` | 陣列（字串） |
| `resolutions` | 陣列（字串） |
| `camera_sensitivity_min` | 數字 |
| `camera_sensitivity_max` | 數字 |
| `camera_sensitivity_step` | 數字 |

### `data/world/director.json` → `balance.spawner`

| 欄位 | 型別 |
| --- | --- |
| `max_alive` | 數字 |
| `base_rate` | 數字 |
| `rate_growth_per_minute` | 數字 |
| `view_margin` | 數字 |
| `band_width` | 數字 |
| `placement_attempts` | 數字 |
| `max_path_ratio` | 數字 |
| `recycle_offscreen_time` | 數字 |
| `recycle_distance` | 數字 |
| `recycle_stall_time` | 數字 |
| `recycle_per_step` | 數字 |
| `recycle_check_interval` | 數字 |

### `data/world/director.json` → `balance.difficulty`

| 欄位 | 型別 |
| --- | --- |
| `loot_bonus_per_slider` | 數字 |
| `enemy_count` | 陣列（數字） |
| `enemy_damage` | 陣列（數字） |
| `enemy_hp` | 陣列（數字） |
| `enemy_speed` | 陣列（數字） |
| `events` | 陣列（數字） |

### `data/world/expeditions.json` → `balance.expedition`

| 欄位 | 型別 |
| --- | --- |
| `slider_step` | 數字 |
| `settlement_uses_xp_gain` | 布林 |

### `data/world/hub.json`

主城（號角堡・盟誓廣場）：版面、NPC 站位與外觀、互動半徑、NPC 的進度台詞（SX-43）。

| 欄位 | 型別 |
| --- | --- |
| `id` | 字串 |
| `interact_radius` | 數字 |
| `npc_radius` | 數字 |
| `camera` | 物件 |
| `camera.distance` | 數字 |
| `ground` | 物件 |
| `ground.base_color` | 字串 |
| `ground.line_color` | 字串 |
| `ground.grid_step` | 數字 |
| `layout` | 物件 |
| `layout.bounds` | 物件 |
| `layout.bounds.min` | 陣列（數字） |
| `layout.bounds.max` | 陣列（數字） |
| `layout.cell_size` | 數字 |
| `layout.spawn` | 陣列（數字） |
| `layout.obstacles` | 陣列（物件） |
| `layout.obstacles[].shape` | 字串 |
| `layout.obstacles[].center` | 陣列（數字） |
| `layout.obstacles[].radius` | 數字 |
| `layout.obstacles[].height` | 數字 |
| `layout.obstacles[].kind` | 字串 |
| `layout.obstacles[].size` | 陣列（數字） |
| `npcs` | 陣列（物件） |
| `npcs[].id` | 字串 |
| `npcs[].service` | 字串 |
| `npcs[].position` | 陣列（數字） |
| `npcs[].facing` | 陣列（數字） |
| `npcs[].gender` | 字串 |
| `npcs[].appearance` | 物件 |
| `npcs[].appearance.hair` | 數字 |
| `npcs[].appearance.hair_color` | 字串 |
| `npcs[].appearance.outfit_color` | 字串 |
| `npcs[].lines` | 陣列（物件） |
| `npcs[].lines[].text` | 字串 |
| `npcs[].lines[].when` | 物件 |

## 3. 資料檔一覽

| 資料檔 | 最上層 | balance 區段 | schema |
| --- | --- | --- | --- |
| `data/cards/ashen_marches.json` | `cards` | — | — |
| `data/cards/nidavellir_deeps.json` | `cards` | — | — |
| `data/cards/rules.json` | `rank_targets` | — | — |
| `data/classes/archmage.json` | `order`、`class` | — | promotions.schema.json |
| `data/classes/mage.json` | `order`、`class`、`passives` | — | classes.schema.json |
| `data/classes/player.json` | — | `player` | — |
| `data/classes/rune_blade.json` | `order`、`class` | — | promotions.schema.json |
| `data/classes/swordsman.json` | `order`、`class`、`passives` | — | classes.schema.json |
| `data/combat/elements.json` | — | `elements`、`element_chart`、`races` | elements.schema.json |
| `data/draft/gods.json` | `gods` | `gods` | gods.schema.json |
| `data/draft/level_up.json` | `tags`、`behaviors`、`affixes` | `draft` | level_up.schema.json |
| `data/draft/privileges.json` | — | `privileges` | privileges.schema.json |
| `data/draft/run_items.json` | `items` | `run_items`、`chest_price`、`chests` | run_items.schema.json |
| `data/economy/loot.json` | — | `loot`、`silver`、`magnet`、`meat`、`pickups` | loot.schema.json |
| `data/economy/potions.json` | `_doc`、`potions` | `potion_drops` | potions.schema.json |
| `data/economy/refine.json` | `ores` | `refine` | refine.schema.json |
| `data/economy/trader.json` | — | `trader` | trader.schema.json |
| `data/engine/appearance.json` | `genders`、`hair_colors`、`outfit_colors`、`damage_number_affinity`、`damage_number_voided`、`enemy_outline`、`boss_tell`、`mud_pool`、`skin_color`、`default_hair_color`、`default_outfit_color` | — | appearance.schema.json |
| `data/engine/camera.json` | `_doc` | `camera` | camera.schema.json |
| `data/engine/crowd.json` | — | `navigation`、`enemies` | — |
| `data/engine/effects.json` | — | `projectiles`、`damage_numbers` | — |
| `data/engine/hud.json` | — | `minimap`、`ambience` | — |
| `data/engine/system.json` | — | `save`、`settings` | — |
| `data/equipment/affixes.json` | `lines_by_quality`、`slot_groups`、`pools`、`legendary_pool`、`legacy` | `gear` | affixes.schema.json |
| `data/equipment/armor.json` | `bases` | — | — |
| `data/equipment/weapons.json` | `bases` | `weapon_classes` | weapons.schema.json |
| `data/monsters/abilities.json` | `abilities` | `boss_ai` | abilities.schema.json |
| `data/monsters/ashen_marches.json` | `mobs`、`minibosses`、`bosses` | — | — |
| `data/monsters/events.json` | `mobs` | — | — |
| `data/monsters/nidavellir_deeps.json` | `mobs`、`minibosses`、`bosses` | — | — |
| `data/monsters/statuses.json` | — | `hit_statuses`、`player_statuses` | statuses.schema.json |
| `data/monsters/test.json` | `mobs` | — | — |
| `data/pets.json` | `_doc`、`rules`、`pets` | — | pets.schema.json |
| `data/progression/achievements.json` | `_doc`、`achievements` | — | — |
| `data/progression/levels.json` | — | `run_level`、`character_level` | levels.schema.json |
| `data/skills/mage/mg_basic.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`kind`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`use_weapon_interval`、`fixed_interval`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params` | — | skill.schema.json |
| `data/skills/mage/mg_blizzard.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_chain_lightning.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_einherjar_bolts.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_fire_ball.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_fire_bolt.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_fire_orbit.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_fire_wall.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_frost_bolt.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_frost_nova.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/mage/mg_thunderstorm.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_bash.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_basic.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`kind`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`use_weapon_interval`、`fixed_interval`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params` | — | skill.schema.json |
| `data/skills/swordsman/sw_berserk_roar.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_blood_flurry.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_endure.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_flame_burst.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_provoke.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_shield_slam.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`power_terms`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`requires_shield`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_sword_wave.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/skills/swordsman/sw_whirlwind.json` | `id`、`name`、`desc`、`class`、`tags`、`behavior`、`scaling`、`skill_type`、`damage_category`、`range_style`、`element`、`target_rule`、`base_multiplier`、`quality_stat`、`base_cooldown`、`base_cast`、`cast_threshold`、`range`、`is_basic_skill`、`affix_pool`、`god`、`icon`、`greybox_color`、`params`、`on_hit` | — | skill.schema.json |
| `data/stats/attributes.json` | `_doc` | `attributes`、`attribute_formulas`、`combat_stats` | attributes.schema.json |
| `data/stats/combat.json` | — | `combat`、`statuses` | combat.schema.json |
| `data/stats/curves.json` | `_doc` | `curves`、`caps` | curves.schema.json |
| `data/stats/quality.json` | — | `quality` | quality.schema.json |
| `data/talents/archmage.json` | `branches`、`nodes` | — | — |
| `data/talents/mage.json` | `branches`、`nodes` | — | — |
| `data/talents/rules.json` | `rules` | — | — |
| `data/talents/rune_blade.json` | `branches`、`nodes` | — | — |
| `data/talents/swordsman.json` | `branches`、`nodes` | — | — |
| `data/world/director.json` | — | `spawner`、`director`、`events`、`elites`、`difficulty` | director.schema.json |
| `data/world/expeditions.json` | `maps`、`proving_grounds` | `expedition` | — |
| `data/world/hub.json` | `_doc`、`id`、`interact_radius`、`npc_radius`、`camera`、`ground`、`layout`、`npcs` | — | hub.schema.json |
| `data/world/interactables.json` | `_doc` | `interactables` | interactables.schema.json |
| `data/world/maps/map_ashen_marches.json` | `id`、`name`、`monsters`、`interactables`、`hazards`、`bosses`、`waves`、`layout` | — | — |
| `data/world/maps/map_nidavellir_deeps.json` | `id`、`name`、`rules`、`interactables`、`hazards`、`monsters`、`bosses`、`waves`、`lighting`、`greybox_colors`、`layout` | — | — |
| `data/world/maps/map_proving_grounds.json` | `id`、`name`、`proving_grounds`、`proving`、`lighting`、`layout` | — | — |
| `data/world/maps/map_test_arena.json` | `id`、`name`、`rules_exempt`、`monsters`、`layout` | — | — |
