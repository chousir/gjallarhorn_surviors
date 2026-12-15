# 資料檔說明

遊戲的所有數值、清單、機率都在這個目錄。改這裡的 JSON 就能調整遊戲，不用改程式。
載入程式是 `core/data/data_loader.gd`，遊戲裡用 `GameData`（`autoload/game_data.gd`）取用。

## 合併規則（先看這段）

- **同一個目錄的檔會合併**：例如 `monsters/` 底下每個檔的 `mobs` 接成同一張怪物表。檔名只是分類，遊戲不認檔名（技能與地圖例外：一檔一筆，ID 要和檔名一樣）。
- **`balance` 物件**：放「平衡區段」（全域參數）。每個檔都可以有 `balance`，載入時全部合成一份，程式用 `GameData.get_balance_section("區段名")` 讀。**同一個區段名只能出現在一個檔**：載入時後讀的會蓋掉先讀的、不會報錯，由測試 `tests/unit/test_data_unique.gd` 擋（`check.ps1` 會變紅）。
- **ID 不能重複**：怪物、技能、地圖、神祇、道具、藥水、卡片、天賦……的 `id` 在同一類裡重複時，載入不會報錯（後讀的蓋掉先讀的），由資料測試擋（`test_data_unique.gd`、`test_data_schema.gd`；`check.ps1` 會變紅）。
- **`name`、`desc`**：中文名稱與說明。遊戲執行時讀的是翻譯表 `strings/zh_TW.csv`，所以**改了 `name` 或 `desc` 要跑 `sync_strings`**（見最後一節），測試會檢查兩邊一致。
- **`order`**：職業檔的排列順序（選角畫面由小到大）。
- **數字**：JSON 讀回來一律是浮點數；整數欄位（等級、數量）寫整數即可。
- 以 `_doc` 開頭的鍵是說明文字，程式不讀。

## 目錄與檔案

| 檔案 | 內容 |
| --- | --- |
| `monsters/<地圖>.json` | 怪物：`mobs`（一般怪）、`minibosses`（頭目）、`bosses`（災主）。`level` 是怪物等級（結算的經驗等級差用，`curves.exp_level`：`enabled` 開關、Base 等級每高怪物一級 × `base`，最低 `floor`）。`test.json` 是測試地圖用的怪 |
| `monsters/events.json` | 事件怪（ID 前綴 `evt_`）：每張地圖的種類表都有、`spawn_weight` 0，由事件生成（金袋侏儒 `evt_greed_gnome`，參數在 `world/director.json` 的 `events.gnome`）。階級寫 `elite`、不必有技能、沒有自己的卡片；`contact_damage`、`xp` 為 0。特性 `unstoppable`（免疫擊退、凍結、暈眩）、`hit_count`（命中次數制：`hits` 下打倒、`interval` 秒受擊間隔，只算直擊） |
| `monsters/abilities.json` | 怪物技能庫：移動方式、技能、特性與它們的預設參數（見下方「怪物技能」） |
| `monsters/statuses.json` | 命中狀態表（招式的 `status` → 預警顏色與給玩家的異常狀態）與玩家異常狀態的參數（見下方「怪物技能」） |
| `combat/elements.json` | 七屬性（ID 與顏色）、八種族（SX-38）；怪物的 `race`、`element`，技能與招式的 `element` 都要是這裡的 ID |
| `world/maps/<地圖 ID>.json` | 地圖：`monsters`（出哪些一般怪）、`bosses`（頭目與災主的出場時間）、`waves`（波次表）、`layout`（地形版面）、`rules`（地圖規則的路徑倍率門檻 `max_detour_p95`、`max_detour`，沒寫用 2.0／3.0）、`hazards`（地圖危險，見下方「地圖危險」）、`interactables`（場地互動物件，見下一列） |
| `world/maps/<地圖 ID>.json` 的 `interactables` | 場地互動物件，一項一種（ID 前綴 `ia_`）：`name` 名稱、`kind`（`hazard_prop` 戰術機關／`breakable_loot` 資源物）、`lifecycle`（`one_shot` 觸發後消失／`respawn` 充能 `respawn_sec` 秒後回來，35～45）、`spawn_count` 開局幾個 `[最少, 最多]`、`cluster` 幾個一群（可省略）、`hit_count` 打幾下觸發（機關 2、資源物 1）、`telegraph_sec` 第一下後的預警秒數、`radius` 效果半徑、`body_radius` 身體半徑（打得到的大小）、`chain_trigger` 會不會連鎖、`duration` 持續秒數（可省略）、`enemy_effect` 對怪（`max_hp_ratio`、頭目 `boss_max_hp_ratio`、`element`、`ignore_armor`、`burn_stacks`、`knockback`；持續區 `burn_max_hp_ratio`、`boss_burn_max_hp_ratio`、`vulnerable`）、`player_effect` 對玩家（`max_hp_ratio`、`status`、`status_time`；持續區 `tick_max_hp_ratio`、`slow` = 緩速的比例）、`greybox_color` 灰盒顏色。由閘門 `test_gate_interactables` 檢查 |
| `world/interactables.json` | 場地互動物件的共用規則（平衡區段 `interactables`）：擺放的間距與放寬、離出生點、群的大小、普攻揮砍打物件的扇形半角、連鎖延遲 `chain_delay`、持續區每跳秒數 `zone_tick`、資源物的掉落與補充 `loot`（局內碎銀倍數、局外碎銀袋、補給、每幾秒補到幾個） |
| `world/maps/map_proving_grounds.json` | 試煉場：`proving`（面板的預設生成距離 `spawn_distance`、數量上限 `max_spawn`、素質與等級上限、測試無敵預設 `test_invincible`）；不寫 `monsters` = 全部怪物 |
| `world/director.json` | 生成：`spawner`、`director`（同場上限、開場緩衝、災主戰 `calamity`）、`events`（圍城、菁英小隊、號角低鳴 `defense`、火山黑日的古代火盆 `brazier`）、`elites`（菁英的體型、HP、傷害、經驗倍率）、`difficulty`（難度滑桿的倍率範圍）。見下方「出怪與災主戰」 |
| `world/expeditions.json` | 遠征的地圖清單（順序、建議等級、解鎖條件、掉落的裝備階級）；`proving_grounds`（清單最後一項的試煉場）；`balance.expedition`（`settlement_uses_xp_gain`：經驗加成要不要算進結算的 Base／Job 經驗，false = 只加局內經驗；鍵缺少時 true） |
| `world/hub.json` | 主城版面與 NPC；NPC 的進度台詞 `npcs[].lines`（每句 `{when, text}`，text 是翻譯鍵；條件 `cleared`：地圖 ID、`record_min`：`{key, count}`；取最後一個符合的，照劇情進度排；欄位在 `docs/schema/hub.schema.json`） |
| `classes/<職業>.json` | 職業：`class`（基礎生命、防禦、初始素質、初始裝備、預設武器、普攻、天賦前可用的技能、頭上要不要顯示施法條 `cast_bars`）與 `passives`（普攻的被動，例如橫掃的扇形角度 `arc_deg`） |
| `classes/rune_blade.json`、`classes/archmage.json` | 2 轉職業（`job_tier` 2）：`parent_class`、`available`（false = 不能轉職，天賦樹只供預覽；改成 true 時閘門要求天賦效果與技能資料齊全）、`active_slots`、`promotion_bonuses`、`innate_skills`。讀進 `GameData.promotions`，不在選角清單 |
| `classes/player.json` | `balance.player`：移動速度、碰撞半徑、轉身速度（兩職業共用） |
| `skills/<職業>/<技能 ID>.json` | 技能：倍率 `base_multiplier`、冷卻 `base_cooldown`、詠唱 `base_cast`、射程 `range`、數量、詞條池 `affix_pool`、新技能卡的品質加成加在哪裡 `quality_stat`（`damage` 倍率、`duration` 持續時間與命中時的異常狀態時間、`strength` 增益的數值）等 |
| `talents/<職業>.json` | 天賦樹：`branches`（分支）、`nodes`（節點：位置、上限、前置、`effects`） |
| `talents/rune_blade.json`、`talents/archmage.json` | 2 轉的天賦樹（照 `talent_tree_preview.html` 的 `DATA.t2` 匯入；`desc` 直接寫每級的數值，`effects` 是空的） |
| `talents/rules.json` | 天賦的共用規則（點數、列解鎖門檻） |
| `stats/attributes.json` | 素質的算式（見「算式」）：`balance.attributes`（加點消耗、每級點數、上限、創角點數、重置素質一次收的碎銀 `reset_silver`）、`balance.attribute_formulas`（ATK、急速、爆擊、最大 HP、普攻間隔、詠唱……）；`balance.combat_stats`（爆傷基礎）。爆擊、二重詠唱、迴避的上限不寫在算式裡（`stats/curves.json` 的 `caps`） |
| `stats/curves.json` | 收益遞減曲線與硬上限（SX-25）：`balance.curves`（素質、冷卻〔急速基準 100、冷卻縮減點數的 `separate_cap`／`separate_half`〕、DEF%〔常數〕、範圍、射程、移速、經驗等級差、來源曲線 `by_source`）、`balance.caps`（減傷上限 60%、最低傷害 1、承傷取整、迴避／爆擊／二重詠唱上限、貫穿上限 75%、吸血額度、數量卡上限……；0 = 不設上限）。曲線種類見 `core/curves.gd`，每個欄位的說明在 `docs/schema/curves.schema.json` |
| `stats/combat.json` | `balance.combat`（揮砍顯示時間）、`statuses`（持續傷害間隔、擊退） |
| `stats/quality.json` | `balance.quality`：品質機率（普通～傳說的權重；發現率模型 `discovery_model`：`shift` 用 `quality_shift_*`、`exponential`）、強化倍率 `upgrade_multipliers`、數量卡的整數 `integer_upgrades`、傳說卡的算法 `legendary_upgrade_mode`。**升級卡、寶箱與裝備掉落共用** |
| `draft/level_up.json` | 升級卡：`tags`（每種技能標籤允許的詞條）、`behaviors`（技能行為的清單）、`affixes`（技能強化詞條；`scale` 決定數值怎麼依品質取：`linear` 用 `min`～`max`、`multiplier` 用 `base` × `quality.upgrade_multipliers`、`integer` 用 `quality.integer_upgrades`；`max_stacks` 是同一個技能最多幾張，0 = 不設上限；`quality_damage` 是各品質另給的技能傷害（可選，現行資料沒有詞條用）；`cap` 指向 `curves.json` 的 `caps` 鍵，是卡片給一個技能的量的上限（只算升級卡）；`fixed_quality` 讓這個詞條的卡固定是某個品質（+投射物永遠普通 +1）。數量拆成 `projectiles` 投射物、`targets` 目標、`pulses` 脈衝三個詞條；投射物技能的 `targets` 是每發必定穿透，不加發數）、`balance.draft`（一次幾張卡；`new_skill_quality_bonus` 是新技能卡普通～傳說的品質加成；`new_skill_priority` 技能欄未滿時新技能優先） |
| `draft/run_items.json` | 寶箱道具（靈藥、祝福、料理；`group` 是同性質道具的組別，持有同組一件後其他件不再出現，加同一個 `stat` 的道具必須同組）；`balance.run_items`（`slots` 是道具欄格數）、`chest_price`、`chests` |
| `draft/gods.json` | 神祇：轉化神祇（沒寫 `kind`）、一般神祇（`kind: "blessing"`）、雙效神祇（`kind: "fortune"`，兩個詞條同時給）；`balance.gods`（`chest_weight_total` 三類神祇卡在寶箱合計的權重、`max_per_chest` 每箱最多幾張神祇卡、`max_refine`） |
| `draft/privileges.json` | `balance.privileges`：重抽、放逐、專注等特權的次數 |
| `equipment/weapons.json` | 武器基底；`balance.weapon_classes`（武器類別的攻擊間隔等） |
| `equipment/armor.json` | 防具基底（頭、身、盾……） |
| `equipment/affixes.json` | 裝備附加能力（SX-39）：`lines_by_quality`（各品質幾行）、`slot_groups`（部位 → 池；盾牌不列 = 沒有附加能力）、`pools`（武器系列或部位組的第 1～3 行池）、`legendary_pool`（第 4 行，不可有增傷類）；舊裝備用的 `legacy`（舊的詞綴結構與詞綴）；`balance.gear`（戰備值、插槽、精煉加成、武器 ATK／MATK 的品質倍率 `weapon_power_by_quality`） |
| `cards/<地圖>.json` | 魔物卡片：`cards`（`id` = `card_` + 怪物 ID，`slots` 是可以鑲的部位，`effects` 是加成） |
| `cards/rules.json` | `rank_targets`（「對某種怪的傷害」除了種族之外還可指定的階級；種族在 `combat/elements.json`） |
| `economy/potions.json` | 限時藥水 `potions`（加成的數值、量、秒數、`diminish`）；`balance.potion_drops`（菁英、頭目、災主掉一瓶的機率；`capacity` 每種同時留在地上的瓶數；磁吸、拾取半徑與飛行速度） |
| `economy/loot.json` | `balance.loot`（裝備與卡片的掉落率，依階級；沒有上限；`min_quality_mode` 是最低品質的套法 `clamp`／`exclude`）、`silver`、`magnet`、`meat`、`pickups` |
| `economy/trader.json` | `balance.trader`：行商的收購價 |
| `economy/refine.json` | 礦石 `ores`；`balance.refine`（精煉成功率與費用） |
| `progression/levels.json` | `balance.run_level`（本局等級的經驗曲線、每級的傷害與最大 HP 加成、升級回復比例）、`character_level`（Base／Job 經驗曲線、結算比例） |
| `progression/achievements.json` | 成就 |
| `pets.json` | 寵物、配件、進化、寵物蛋的來源（`rules` 是親密度與花費） |
| `engine/*.json` | 不影響平衡的引擎參數：鏡頭 `camera`、怪群 `crowd`、投射物與傷害數字 `effects`、小地圖與時段天氣 `hud`、存檔與設定 `system`、創角外觀與怪物外框 `appearance`（有 schema） |
| `strings/zh_TW.csv` | 所有顯示文字（翻譯表） |

### 地圖危險（`hazards`）

依種類分區塊，沒寫的種類就沒有；新增種類時 `tests/unit/test_data_schema.gd` 的 `HAZARD_KEYS` 要加一列。比例都是 0～1。

- `ghost_carts`（靈異礦車，要有軌道 `=`）：`count` 台數、`speed` 每秒幾單位、`radius` 車身半徑、`hit_ratio` 撞到玩家扣最大 HP 的比例、`mob_hit_ratio` 撞到一般怪與菁英扣牠最大 HP 的比例（0 = 不傷怪、也不判定怪；現行兩種都是 0）、`hit_cooldown` 同一台撞到後幾秒不再判定、`warn_length` 前方預警光帶長度、`color` 發光顏色。
- `rockfall`（落石）：`interval` 間隔秒數 `[最短, 最長]`、`count` 每次幾顆 `[最少, 最多]`、`radius` 圈半徑、`windup` 預警秒數、`scatter` 其他石頭離玩家最遠多遠、`hit_ratio`、`mob_hit_ratio`。
- `fog_patches`（局部濃霧，只有顯示：霧裡的一般怪與菁英看不見，判定照舊；不扣血、不減速）：`first_time` 第一次的時間、`interval` 每批間隔 `[最短, 最長]`（從上一批出現算）、`count` 每批幾個 `[最少, 最多]`、`radius` 半徑 `[最小, 最大]`、`distance` 中心離玩家多遠 `[最近, 最遠]`、`duration` 持續秒數 `[最短, 最長]`、`fade` 淡入淡出秒數（淡到一半才藏怪）、`reveal_radius` 離玩家這麼近的怪一律看得見、`color` 霧色、`opacity` 每一層霧的不透明度（共三層）。頭目與災主登場前後順延（`world/director.json` 的 `events.quiet_around_boss`），災主登場後不再出現。頭目、災主、地面預警、掉落物都看得見。
- `puddles`（水坑，不扣血、不擋路）：`move_multiplier` 玩家站在上面的移速倍率（怪物不受影響）、`color` 灰盒顏色、`circles` 每個水坑 `[x, z, 半徑]`（資料閘門：8～12 個、半徑 2～4、離出生點 10 公尺以上、不壓在障礙物上）。
- 打中玩家不吃迴避、護甲與減傷（護盾照常吸收）；頭目與災主不受地圖傷害。公式在 `docs/design/03-formulas.md` 第 9.3 節。

### 只影響測試地圖的欄位

以下欄位目前只在沒有波次表的地圖（`map_test_arena`，情境測試用）作用；正式地圖的出怪由 `world/maps/` 的 `waves` 與 `world/director.json` 的 `director` 決定：

- `world/director.json` 的 `spawner.max_alive`、`spawner.base_rate`、`spawner.rate_growth_per_minute`；
- `elites.first_time`、`elites.interval`、`elites.interval_jitter`；
- 怪物的 `spawn_weight`。

## 常見的修改

**某隻怪的血量**：`monsters/<地圖>.json` 找到那隻怪的 `id`（或 `name`），改 `max_hp`。同一筆還有移動速度 `move_speed`、接觸傷害 `contact_damage`、經驗 `xp`。移動方式、技能、特性在 `move`、`skills`、`traits`（見「怪物技能」）。

**某張卡加 STR**：`cards/<地圖>.json` 找到 `card_<怪物 ID>`，改 `effects` 裡 `{"stat": "str", "value": 3}` 的 `value`；要多加一項就在 `effects` 多放一筆。`stat` 可用的值是 `core/stats/stat_ids.gd` 的數值 ID（`str`、`agi`、`vit`、`int`、`dex`、`luk`、`hp_pct`、`armor`、`damage_vs:<種族>`……）。

**某張卡能鑲的部位**：同一筆的 `slots`，可以寫多個，例如 `["head", "accessory"]`。部位 ID：`weapon` 武器、`head` 頭部、`armor` 護甲、`shield` 盾牌、`bottom` 下衣、`boots` 鞋子、`accessory` 飾品（兩個飾品欄都算）。每張卡都要寫，至少一個（資料閘門會檢查）。改了之後，已經鑲在別的部位的卡不會自動退下。

**重置的花費**：素質是 `stats/attributes.json` 的 `balance.attributes.reset_silver`，天賦是 `talents/rules.json` 的 `rules.reset_silver`（都是一次收幾碎銀，不論返還幾點）。

**某個素質的加成**（例如 1 點 STR 加多少 ATK）：`stats/attributes.json` 的 `attribute_formulas`，例如 `atk_melee` 的 `3 * strength`。寫法見下一節「算式」。素質點數的花費與上限在同一個檔的 `balance.attributes`。

## 出怪與災主戰

正式地圖的出怪由地圖檔的 `waves` 決定（`world/maps/<地圖 ID>.json`）：

| 欄位 | 寫法 | 意思 |
| --- | --- | --- |
| `rate` | `[[秒, 隻／秒], …]` | 生成率的折線（兩點之間線性內插）；開場 30 秒再乘 `director.grace_rate_multiplier` |
| `hp_scale`、`damage_scale` | `[[秒, 倍率], …]` | 一般怪與菁英的 HP、傷害隨時間的倍率，生成當下定下；頭目、災主不吃 |
| `first_elite`、`elite_jitter` | 秒 | 第一批菁英的時間、間隔的隨機加減 |
| `segments` | 清單 | 依 `start`（秒）分段：`weights`（各種怪的生成權重）、`siege_weights`（圍攻潮的權重）、`elite_interval`（菁英間隔）、`elite_count`（一批幾隻菁英，沒寫 = 1） |

`world/director.json`：

- `director.base_max_alive` × `normal_share`：平時同時最多幾隻（再乘難度的敵人數量）；事件生的怪不受這個限制。
- `director.calamity`：災主戰。`max_alive`（災主登場後同時最多幾隻，超過時不生、少於上限才補；登場時不清場；寫 0 = 關掉這段規則）、`elite_share`（之後新生成的怪是菁英的機率）。
- `events.defense`（號角低鳴）與 `events.brazier`（古代火盆）：每個欄位的意義與單位見 `docs/BALANCE_GUIDE.md`（`director.schema.json`）；算式在 `03-formulas.md` 第 19 節「事件」。`events.min_gap` 是圍攻潮、菁英小隊之間（以及菁英小隊和號角之間）的最短間隔；`events.global_gap` 是號角、金袋侏儒之間的最短間隔（開局排時間軸時套用）；號角的時間在 `defense.windows`，離頭目登場 `boss_clearance` 秒內會被切掉或平移（閘門 `test_gate_event_schedule` 檢查兩張圖都排得進去）。拿掉 `brazier` 整段就沒有火盆；火盆開局全放 `count` 座（閘門 `test_gate_brazier_layout` 檢查兩張圖都放得下），`reward_ore` 要是 `economy/refine.json` 的礦。
- `elites`：菁英的 `scale`（體型）、`hp_multiplier`、`damage_multiplier`、`xp_multiplier`，都是對原本那種一般怪的倍率。

怪物的傷害（`contact_damage`、招式的 `damage`）寫的就是實際基準，再乘 `damage_scale` 與難度。

## 算式

`stats/attributes.json` 的算式是文字，載入時用 Godot 的 `Expression` 解析（`core/stats/formula_set.gd`）。寫法像一般的數學式：

- 運算子：`+ - * /`、括號。乘除先於加減。
- 函式：`min(a, b)`、`max(a, b)`、`floor(x)`、`clamp(x, 最小, 最大)`、`pow(x, y)`、`sqrt(x)`、`abs(x)`……（Godot 的全域函式都能用）。**參數不能省略**，例如 `round(x)` 要寫完整。
- 不能用 `if`（`a if 條件 else b` 會被錯誤地算成 `a`），也不要用比較運算子（`>` 算出來是真假值，不是數字）。上限、下限用 `min`、`max`、`clamp`。
- 輸入一律是小數，所以 `value / 10` 不會變成整數除法；要捨去成整數就寫 `floor(...)`。

**加點**（`balance.attributes`）：

| 算式 | 輸入名 | 算出 |
| --- | --- | --- |
| `point_cost` | `value`（素質目前的值） | 升到 value + 1 的消耗（無條件捨去成整數） |
| `points_per_level` | `level`（Base 升到的等級） | 這一級得到的素質點 |

同一區段還有 `initial_value`（初始值）、`max_value`（分配上限）、`creation_points`（創角點數）。

**角色數值**（`balance.attribute_formulas`）：每條都能用六項素質 `strength`、`agility`、`vitality`、`intelligence`、`dexterity`、`luck`（不能寫 `str`、`int`，它們是 Godot 的函式名），另外各有自己的輸入：

| 算式 | 另外的輸入 | 算出 |
| --- | --- | --- |
| `atk_melee`、`atk_ranged` | `equipment_atk`（裝備 ATK） | 近戰／遠程職業的 ATK |
| `matk` | `equipment_matk` | MATK |
| `haste` | `bonus`（裝備、祝福等的急速） | 急速 |
| `crit_rate`、`double_cast_rate`、`evasion_rate` | `bonus`（其他來源的機率） | 爆擊率、二重詠唱率、迴避率（0.1 = 10%） |
| `max_hp` | `class_base`、`class_growth`（職業）、`base_level`、`flat_bonus`（固定 HP）、`hp_pct_bonus`（HP%） | 最大 HP（本局等級的加成另外乘，在 `progression/levels.json` 的 `run_level`） |
| `regen` | `bonus` | 每秒回復 |
| `heal_multiplier` | — | 治療量倍率（1 = 不加成） |
| `attack_interval` | `weapon_interval`（武器間隔）、`haste`（急速） | 普攻間隔（秒） |
| `cast_time_single`、`cast_time_area` | `base_cast`（技能的基礎詠唱）、`cast_speed`（詠唱速度） | 單體／範圍技能的詠唱時間（秒） |

例：讓 1 點 STR 加 4 ATK，把 `atk_melee` 改成 `"equipment_atk + 4 * strength"`；讓 LUK 也加一點 ATK，寫 `"equipment_atk + 3 * strength + 0.5 * luck"`。

寫錯時 `check.ps1` 的閘門 `tests/gates/test_gate_formulas.gd` 會指出是哪一條、什麼問題（解析失敗、用了不認得的名稱、算出不是有限的數字、數值不合理）。

留在程式裡的公式（每一下都要算的傷害與承傷、冷卻曲線、本局等級）只把係數放在資料檔：`stats/curves.json` 的 `curves`、`caps`，`progression/levels.json` 的 `run_level`。規格值（烤肉 15%／至少 30 在 `meat`、滑桿每項 20% 在 `difficulty.loot_bonus_per_slider`、裝備階級成長 10% 在 `gear.base_tier_growth`、貫穿上限 75% 與減傷上限 60% 在 `caps`）由閘門 `test_gate_formulas` 鎖住。

**Schema**：數值核心的資料檔在 `docs/schema/*.schema.json` 有 JSON Schema（每個欄位的意義、單位、範圍、調大調小的影響 `x-impact`、規格 ID `x-spec`）。閘門 `tests/gates/test_gate_schema.gd` 逐檔驗證，**不得有 schema 沒記載的欄位**：新增欄位時先在 schema 補上說明。

**調參指南** `docs/BALANCE_GUIDE.md`：由 `tools/gen_balance_guide.gd` 從 schema 與資料產生（不要手改），列出數值核心每個欄位的意義、範圍、影響與規格，以及引擎類區段的欄位與型別。改了 schema 的說明、或資料多了／少了欄位，要重跑（`check.ps1` 的「調參指南」會擋）：

```powershell
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/gen_balance_guide.gd
```

**調參工作台** `tools/balance_workbench.html`（瀏覽器直接開）：曲線子頁（拖滑桿看曲線與錨點）、承傷計算機、素質模擬器、總覽、匯出。改完按「下載」逐檔存，或在 Edge／Chrome 按「寫回 data 資料夾」直接覆蓋；匯出只改已經存在的值，不新增、不刪除鍵。頁面讀的是 `tools/workbench/wb_data.js`（資料與 schema 的快照）：`data/` 或 schema 改了要重產，或在頁面按「讀取 data 資料夾」讀最新的檔：

```powershell
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/build_workbench.gd
```

## 怪物技能

怪物的 `move`（移動方式，一個）、`skills`（技能，最多 4 個）、`traits`（特性）都從 `monsters/abilities.json` 的技能庫挑。每一項可以寫 `id`、中文名，或帶參數覆寫預設值：

```json
{"id": "mob_draugr", "name": "屍鬼遊卒", "skills": ["衝撞"]}
{"id": "mob_cinder_hound", "name": "焦骨獵犬", "skills": [{"id": "charge", "cooldown": 3.0}]}
```

沒寫 `move` 就是追擊；沒寫 `skills`、`traits` 就是沒有。技能名、參數名寫錯，或召喚的怪不存在，載入時就報錯（`check.ps1` 會變紅）。

| 類 | id（中文名） | 做什麼 | 參數 |
| --- | --- | --- | --- |
| 移動 | `chase`（追擊） | 沿路徑追玩家 | — |
| | `flying`（飛行） | 無視地形直線飛 | — |
| | `flank`（包抄） | 離玩家遠時從側面繞，`distance` 以內直接衝 | `distance`、`angle_deg`（偏多少度） |
| | `hop`（跳躍） | 以 `speed_multiplier` 倍速走 `hop_time` 秒、停 `pause` 秒 | `hop_time`、`pause`、`speed_multiplier` |
| | `burrow`（鑽地） | 離玩家超過 `surface_distance` 時鑽進地下、以 `speed_multiplier` 倍速前進（打不到、不攻擊）；到 `surface_distance` 以內鑽出來，至少待 `surface_time` 秒 | `surface_distance`、`speed_multiplier`、`surface_time` |
| | `flee`（逃竄） | 遠離玩家（事件怪用；金袋侏儒平常由事件下移動指令） | — |
| 技能 | `charge`（衝撞） | 玩家在 `range` 內時停 `windup` 秒，朝玩家衝 `dash_time` 秒 | `range`、`windup`、`dash_time`、`speed_multiplier`、`cooldown` |
| | `shoot`（遠程射擊） | 攻擊改成射箭（傷害 = `contact_damage`，間隔 = `attack_interval`）；太近就後退 | `range`（射程）、`keep_distance`、`retreat_distance`、`projectile_speed`、`projectile_radius` |
| | `slam`（重擊） | 地上的圓形預警，`windup` 秒後結算。`target`：`self`（自己腳下）或 `player`（玩家的位置）；`count` > 1 時每隔 `spacing` 秒在玩家位置補一個。`inner_radius` > 0 是環（內圈安全）；`pool_duration` > 0 時每個圓結算後留下毒池（每秒 `pool_damage`） | `windup`、`radius`、`damage`、`target`、`count`、`spacing`、`inner_radius`、`pool_duration`、`pool_damage`、`range`、`cooldown` |
| | `cone`（扇形） | 朝玩家的扇形預警 | `windup`、`radius`、`angle_deg`、`damage`、`range`、`cooldown` |
| | `line_charge`（衝鋒） | 朝玩家的長條預警，結束時沿長條衝到底；`pool_duration` > 0 時整條長條結算後留下火痕（每秒 `pool_damage`，和重擊留池一樣；撞牆提早停下時仍是整條） | `windup`、`length`、`width`、`damage`、`dash_time`、`pool_duration`、`pool_damage`、`range`、`cooldown` |
| | `pounce`（撲擊） | 玩家位置的圓形預警，落地前 `leap_time` 秒跳過去 | `windup`、`radius`、`damage`、`leap_time`、`range`、`cooldown` |
| | `summon`（召喚） | 在身邊預告 `count` 個位置，時間到在那裡生成 `monster`（同時存活最多 `count` 隻） | `windup`、`monster`、`count`、`radius`、`range`、`cooldown` |
| | `barrage`（環狀彈幕） | 蓄力後向四周射出 `count` 發；`waves` > 1 時每隔 `wave_interval` 秒再一波，每波轉 `rotate_deg` 度 | `windup`、`count`、`damage`、`projectile_speed`、`projectile_radius`、`waves`、`wave_interval`、`rotate_deg`、`range`、`cooldown` |
| | `volley`（扇形齊射） | 朝玩家扇形射出 `count` 發（張角 `spread_deg`） | `windup`、`count`、`spread_deg`、`damage`、`projectile_speed`、`projectile_radius`、`range`、`cooldown` |
| | `rockfall`（落石） | 玩家腳下一個圓，其餘 `count` − 1 個平均排在玩家周圍 `spread` 的距離上 | `windup`、`radius`、`damage`、`count`、`spread`、`range`、`cooldown` |
| | `pool`（毒池） | 同樣的排法放 `count` 個毒池，結算後持續 `duration` 秒、每秒 `damage`（間隔照玩家異常狀態的 `tick`） | `windup`、`radius`、`damage`、`count`、`spread`、`duration`、`range`、`cooldown` |
| | `blink`（閃離） | 自己腳下的圓形預警，結算時瞬移到離玩家更遠 `distance` 的地方（被擋住就換方向） | `windup`、`radius`、`damage`、`distance`、`range`、`cooldown` |
| | `fog`（放霧，只有頭目） | 同落石的排法在玩家周圍標 `count` 個無傷害記號（紫色，霧區大小 `radius`），結算時放局部濃霧 `duration` 秒（藏住霧裡的一般怪；地圖的霧停了也照放）。地圖沒有霧（`hazards.fog_patches`）時頭目不選 | `windup`、`count`、`radius`、`spread`、`duration`、`range`、`cooldown` |
| | `carts`（加開礦車，只有頭目） | 腳下蓄力圈，結算時在離玩家至少 `min_distance` 的軌道格加開 `count` 台追玩家的礦車（2 台從兩側來），速度 `speed`、車身 `radius`，撞到玩家扣最大 HP 的 `hit_ratio`（同一台 `hit_cooldown` 秒內不再撞，記在這隻頭目的招式名下），`lifetime` 秒後消失；全場最多 `max_extra` 台。地圖沒有軌道、加開的滿了、找不到夠遠的軌道格時頭目不選 | `windup`、`count`、`min_distance`、`speed`、`radius`、`lifetime`、`max_extra`、`hit_ratio`、`hit_cooldown`、`range`、`cooldown` |
| 特性 | `swarm`（成群） | 一次生 `group_size` 隻，散在 `group_spread` 半徑內 | `group_size`、`group_spread` |
| | `heavy`（沉重） | 不被擊退，控制（緩速、凍結、暈眩）的時間縮短 `cc_resistance` | `cc_resistance`（0～1） |
| | `armored`（堅甲） | 受到玩家的傷害 × (1 − `reduction`) | `reduction`（0～1） |
| | `stealth`（隱形） | 生成後隱形（打不到、不攻擊），離玩家 `reveal_distance` 以內或過了 `max_time` 秒現身，之後不再隱形 | `reveal_distance`、`max_time` |
| | `burning_remains`（餘燼） | 被打死時在原地預警 `windup` 秒，之後留下半徑 `radius` 的火 `duration` 秒，玩家在裡面每秒 `damage`（乘這隻怪的傷害倍率），命中給 `element` 的狀態 | `radius`、`windup`、`duration`、`damage`、`element` |
| | `puddle_haste`（水坑提速） | 站在水坑裡（地圖的 `hazards.puddles`，或算水坑的死後泥坑）時追擊的速度 × `speed_multiplier`（招式的移動不乘） | `speed_multiplier` |
| | `mud_death_pool`（泥坑亡語） | 被打死時在原地留下半徑 `radius` 的泥坑 `duration` 秒：玩家在裡面移速 × `player_speed_factor`（離開後 `linger` 秒才恢復，不影響衝刺與瞬移的距離）；`counts_as_puddle` 時算水坑；同場最多 `max_pools` 灘，滿了蓋掉最舊的 | `radius`、`duration`、`player_speed_factor`、`linger`、`max_pools`、`counts_as_puddle` |
| | `fog_veil`（霧隱） | 在霧裡（地圖的霧或頭目放的霧，濃度過半的範圍）時追擊的速度 × `speed_multiplier`，模型半透明；照樣打得到、照樣放招 | `speed_multiplier` |
| | `unstoppable`（不受控） | 免疫擊退、凍結、暈眩（緩速照吃） | — |
| | `hit_count`（計次） | 命中次數制：直擊每次扣 1 格、`hits` 下打倒，扣一格後 `interval` 秒內的直擊不算；持續傷害與地圖危險不算，HP 跟著格數等比例 | `hits`、`interval` |

- 重擊到加開礦車是**預警招式**（`fog`、`carts` 只有頭目與災主能用，一般怪寫了載入時報錯）：一般怪在冷卻好了、玩家在 `range` 內、沒被控制時放，預備期間原地不動。傷害乘上難度的敵人傷害倍率（菁英的傷害倍率只乘接觸傷害，不乘招式）。
- 全場同時預備中的一般怪招式最多 `engine/crowd.json` 的 `enemies.cast_limit` 個；超過時那一招這次不放，冷卻照算。
- **頭目與災主**只能用預警招式，至少要一招（不限 4 招）。每隔 `attack_cooldown` 秒挑一招（詳細算法見 `docs/design/03-formulas.md` 第 19 節）：
  - 頭目自己沒寫 `range`、`cooldown` 的招，不套技能庫給一般怪的預設：不限距離、沒有自己的冷卻。
  - `"range": [0.0, 6.0]`：玩家距離在 0～6 才放；只寫一個數字等於 `[0, 那個數]`。一招都不符合時頭目繼續追，不空放。
  - `weight`（預設 1）：出現次數的比例；權重相同又都能放時依序輪流。
  - `track`：預警的最後幾秒才鎖定方向（之前跟著玩家轉）。扇形（`cone`）不能寫（或寫 0），閘門會擋。
  - `combo: {"repeat": 3, "interval": 0.35}`：連放 3 段，每段重新瞄準。
  - `element`：這一招的屬性（`combat/elements.json`；沒寫就是無屬性，不繼承怪物的屬性）。`status`：命中玩家時給的異常狀態（`monsters/statuses.json` 的 `hit_statuses`；沒寫就不給）。預警用狀態的顏色，沒有狀態時用屬性的顏色。
  - `phases: [{"hp_below": 0.5, "skills": [...], "tempo": 0.85, "banner": "翻譯鍵"}]`：HP 低於一半換成這張招式表（整張換掉：要保留的第一段的招也要寫進去），冷卻與預警 × 0.85；`banner` 沒寫用通用的橫幅。
  - 召喚的上限依召喚的怪物種類分開算（第一段的屍鬼還活著時，第二段照樣能召喚弓手）。
  - **連續技** `sequences`（寫在頭目上 = 登場時的招式表用，寫在 `phases` 的一段裡 = 那一段用；所以不寫 `phase`）：
    ```json
    "sequences": [
      {"id": "charge_slam", "weight": 2.0, "cooldown": 8.0, "range": [4.0, 14.0],
       "steps": [{"skill": "line_charge"}, {"skill": "slam", "at": "end", "delay": 0.3}]}
    ]
    ```
    - `steps` 至少兩步；`skill` 是**同一張招式表**裡的招（寫 `id`；表裡有兩個同 `id` 的招時，在那招加 `"tag": "名字"`，步寫 tag）。步會照那一招的參數放（有 `combo` 就連完）；那一招本身也照常單獨出現在輪替裡。
    - `at`：施放位置，只能寫在 `slam`、`pounce`、`rockfall`、`pool`——`self` 頭目當下的位置、`end` 上一步的終點（第一步不能寫）、`player` 玩家。
    - `delay`：上一步落下（衝撞是衝完）後站定幾秒才放下一步，乘上階段的節奏；第一步不寫。
    - `weight`、`cooldown`（整串一起算）、`range`（沒寫照第一步的招）同單招。第一步是召喚、召喚物還滿著時不挑；中間的召喚步召喚物滿了就跳過。
    - 挑到後先「起手預告」`boss_ai.sequence_tell` 秒（頭上符文閃光），整串算一招。公式與時間軸在 `docs/design/03-formulas.md` 第 28 節；步間的空檔與衝刺間隔由閘門 `test_gate_boss_fairness` 檢查（第 27 節）。
  - 資料閘門：每張招式表（含每一段）都要有一招從距離 0 開始、範圍蓋到「身體半徑 + `boss_ai.close_reach`」。玩家貼在頭目身邊時，每招有傷害的範圍一律命中。
- `monsters/abilities.json` 的平衡區段 `boss_ai.close_reach`：貼身一律命中的距離（加在身體半徑上）。`fairness_reaction`、`fairness_min_gap`、`fairness_dash_margin`：頭目招式公平性的反應餘裕、連招空檔下限、衝刺間隔餘裕（秒；`core/boss_fairness.gd`、閘門 `test_gate_boss_fairness`，改了頭目招式要讓閘門過）。`sequence_tell`：連續技的起手預告秒數；`phase_transition`：換階段站定演出的秒數（演出中傷害作廢）。`kill_time_miniboss_min／max`、`kill_time_boss_min／max`：頭目與災主的擊殺時間目標（秒；對戰 bot `tools/boss_duel.gd` 量的中位數要落在裡面，報告 `docs/reports/boss-duel.md` 有建議 HP，`03-formulas.md` 第 29 節）。階段門檻（一下打不穿下一段的 `hp_below`）是固定規則，沒有參數；被擋掉的傷害數字樣式在 `engine/appearance.json` 的 `damage_number_voided`。預讀的畫面（身體脈動、換階段外框、符文）在 `engine/appearance.json` 的 `enemy_outline`、`boss_tell`，鏡頭震動在 `engine/camera.json`。
- `monsters/statuses.json`：只有平衡區段——`hit_statuses`（狀態 ID → 預警顏色 `color` 與給玩家的 `effect`）、`player_statuses`（持續傷害的間隔 `tick`、定身上限 `root_max`）。新增一種持續傷害時也要在 `strings/zh_TW.csv` 加狀態名 `PLAYER_STATUS_<kind>`。
- 每隻怪都要寫 `race`（種族）與 `element`（怪物本身的屬性）。
- 想改某種技能的預設值（所有用它、又沒覆寫的怪都會變），改 `monsters/abilities.json`；只改一隻怪就在那隻怪的 `skills` 裡覆寫。

## 怎麼新增

**一隻怪**

1. 在 `monsters/<地圖>.json` 對應的組（`mobs`／`minibosses`／`bosses`）加一筆。`id` 前綴：一般怪 `mob_`、頭目 `mini_`、災主 `boss_`。欄位照同組的其他怪抄，`race` 與 `element` 要在 `combat/elements.json` 裡，ID 要列進 `docs/design/02-naming.md`（閘門會擋）。行為用 `move`、`skills`、`traits` 組（見「怪物技能」）。
2. 讓它出場：一般怪加進 `world/maps/<地圖>.json` 的 `monsters` 與 `waves`；頭目與災主加進 `bosses`（含出場時間）。
3. 每隻怪（`mob_test_*` 除外）都要一張卡：在 `cards/<地圖>.json` 加 `card_<怪物 ID>`。

**一張卡**：在 `cards/<地圖>.json` 的 `cards` 加 `{"id": "card_<怪物 ID>", "slots": ["weapon"], "effects": [{"stat": "…", "value": …}]}`。卡片的名稱跟著怪物的名稱。

**一件裝備（基底）**：在 `equipment/weapons.json` 或 `armor.json` 的 `bases` 加一筆，`id` 前綴 `eq_`。`slot` 是部位，`class` 空字串 = 兩職業都能用，`min`／`max` 是 Tier 1 的數值範圍（更高 Tier 依 `balance.gear` 成長）。武器另外要 `weapon_class`（`balance.weapon_classes` 的鍵）與 `series`（附加能力的池：`melee`、`ranged`、`magic`；`magic` 一定是 MATK 武器）。

**一條附加能力**：加進 `equipment/affixes.json` 對應的池（`pools.<系列或部位組>[行號 - 1]`，或 `legendary_pool`）：`{"id", "stat", "min", "max", "step"}`；一條給兩個數值用 `stats`，要擲屬性或種族目標時 `stat` 寫前綴（`damage_vs`、`damage_vs_element`、`resist_race`、`resist_element`）並加 `target`（`element`／`race`）。新的 `id` 要在 `strings/zh_TW.csv` 加 `GEAR_AFFIX_<ID>`；同一個 `id` 在各池必須是同一個數值（閘門會擋）。

**一個技能**：照 `.claude/skills/add-skill` 的檢查表。資料放 `skills/<職業>/<技能 ID>.json`（前綴 劍士 `sw_`、魔法師 `mg_`），行為要有程式實作；只改數值不必動程式。

## 改完之後

```powershell
# 1. 改了任何 name 或 desc：同步到翻譯表（只改有變的那幾行）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/sync_strings.gd
#    只檢查不改檔：在最後加 -- --check

# 2. 全部檢查（格式、資料結構、測試、規範閘門）
.\tools\check.ps1
```

`tests/unit/test_data_schema.gd` 等資料閘門檢查的是**現行資料**：必要欄位、ID 唯一、交叉引用（例如怪物的種族、地圖列的怪物都要存在）、數值範圍合理（例如職業的預設素質要買得起、精煉成功率越高級越低）。只改數值通常不會讓測試變紅；變紅代表資料缺東西、引用錯了，或數值彼此矛盾。

用數值驗證機制與平衡的測試在**凍結的快照** `tests/fixtures/data_baseline/` 上跑，不受你改數值影響。想知道改動對平衡的影響，跑平衡報告：

```powershell
# 兩職業、預設難度、固定種子跑 bot，寫到 docs/reports/balance-latest.md
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_report.gd
```

快照只在刻意重定基準時用 `tools/freeze_baseline.gd` 重新產生（改了資料格式，或決定新的數值就是新的基準）。
