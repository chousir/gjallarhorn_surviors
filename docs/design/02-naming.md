# 02 命名對照表（北歐神話原創設定）

> 狀態：**已審稿**（2026-11-13 使用者回覆 OK）。之後若有修改，直接改本檔，程式與資料一律以本檔的「英文 ID」為準，顯示名稱走翻譯表，所以改名不需要改程式。

## 世界觀一句話

諸神黃昏將至。守望者海姆達爾吹響加拉爾號角，號聲迴盪九界；殘存的人類、侏儒與精靈在彩虹橋下的要塞「號角堡」結成最後同盟，一次次遠征被災厄侵蝕的土地。

- 遊戲名稱：**Echo of Gjallarhorn: The Last Alliance**（加拉爾號角的迴響：最後同盟）
- 玩家身分：同盟的遠征者
- 每一局遠征 = 一次號角迴響；死亡或通關都會回到號角堡

## 禁用名稱

清單在 `tools/gates/forbidden_names.txt`（一行一個，由 `tests/gates/test_gate_names.gd` 檢查）。`%EG_ART_SOURCE%/_reference/` 的參考資料不受此限，但永不進入遊戲。

## 系統用語

| 規格書原用語 | 本作名稱 | 英文 ID | 說明 |
| --- | --- | --- | --- |
| 普隆德拉廣場（基地） | 號角堡・盟誓廣場 | `hub_gjallarhold` | 主城 |
| Zeny | 碎銀 | `silver` | 局內開寶箱、局外買賣與精煉 |
| 卡普拉點數 | 盟約印記 | `marks` | 販賣裝備卡片取得，用於寵物 |
| 事蹟點數 | 傳頌點數 | `saga_points` | 成就取得，用於升級抽選特權 |
| 首領（MVP） | 災主 | `boss` | 每張地圖 1 隻 |
| Mini | 頭目 | `miniboss` | 每張地圖 4 隻，定時登場 |
| 菁英（Elite） | 菁英 | `elite` | 強化版一般怪 |
| 遠征 | 遠征 | `expedition` | 一局 |
| 裝備評分 GS | 戰備值 | `gear_score` | 介面仍可簡寫 GS |
| 肉（Meat） | 烤肉 | `meat` | 回復道具 |
| 經驗寶石 | 魂晶 | `soul_shard` | 局內經驗掉落物 |
| 無盡之塔（v1.1） | 世界樹之根 | `yggdrasil_roots` | 終局模式 |
| 尋寶率（Magic Find） | 發現率 | `discovery` | 提高高品質的機率（SX-27） |
| Flee | 迴避 | `evasion` | 上限 50%（SX-25） |
| Double Cast | 二重詠唱 | `double_cast` | |
| +投射物／+目標／+脈衝 | 投射物、目標、脈衝 | `projectiles`、`targets`、`pulses` | 升級卡的整數詞條（WP6B.2，S1.5-04） |

## NPC

| 規格書原用語 | 本作名稱 | 英文 ID | v1.0 |
| --- | --- | --- | --- |
| 遠征隊長 | 女武神統領・希格倫 | `npc_marshal` | ✔ |
| 礦石商人 | 侏儒行商・布洛克 | `npc_trader` | ✔ |
| 鐵匠 | 符文鐵匠・辛德里 | `npc_smith` | ✔ |
| 事蹟紀錄者 | 吟遊史官・布拉吉 | `npc_skald` | ✔ |
| 寵物飼育員 | 馴獸師・艾拉 | `npc_beastmaster` | ✔ |
| 造型師 | 織髮匠・希芙 | `npc_stylist` | v1.1 |
| 圖書館員 | 智者・密米爾 | `npc_sage` | v1.1 |
| 塔之守護者 | 命運女神・烏爾德 | `npc_norn` | v1.1 |

## 遠征地圖

| 規格書原用語 | 本作名稱 | 英文 ID | 類型 | 版本 |
| --- | --- | --- | --- | --- |
| 普隆德拉原野 | 灰燼邊疆（米德加爾特；WP6J.7 前叫灰燼原野） | `map_ashen_marches` | 戶外，樹木岩石障礙 | v1.0 |
| 下水道 | 尼達維勒深淵（WP6J.7 前叫廢棄礦坑） | `map_nidavellir_deeps` | 室內，牆壁與通道 | v1.0 |
| 斐楊洞穴 | 鐵森林・狼窟 | `map_ironwood_den` | 半室內 | v1.1 |
| 吉芬塔地下 | 約頓海姆・霜塔地窖 | `map_utgard_undercroft` | 室內 | v1.1 |
| （補充，練習用） | 試煉場 | `map_proving_grounds` | 灰盒，自選怪物與頭目練習（不在遠征清單） | v1.0 |

## 怪物

### 灰燼邊疆（v1.0）

| 類別 | 本作名稱 | 英文 ID | 行為定位 |
| --- | --- | --- | --- |
| 一般 | 灰燼屍鬼 | `mob_draugr` | 成群、低血量的近戰（WP6J.2 起；ID 沿用舊的屍鬼遊卒） |
| 一般 | 焦骨獵犬 | `mob_cinder_hound` | 快速包抄 |
| 一般 | 餘燼投擲者 | `mob_ember_thrower` | 遠程，保持距離射擊，偶爾丟一團燃燒池 |
| 一般 | 焦木行者 | `mob_charwood_walker` | 高血量、慢速、扇形重擊 |
| 一般 | 灰泥爬行者 | `mob_mud_crawler` | 在灰泥水坑裡加速 |
| 一般 | 焦翅渡鴉 | `mob_raven` | 高速、低血量、無視地形，近距離短撲（ID 沿用舊的食腐渡鴉） |
| 頭目 2:30 | 焚村戰鬼 | `mini_pyre_ravager` | 衝鋒留火痕、扇形與直線斬 |
| 頭目 5:00 | 灰霧獵殺者 | `mini_fog_stalker` | 放霧、霧中半透明加速、扇形與直線斬 |
| 頭目 7:30 | 火山灰巨像 | `mini_ash_colossus` | 多團火渣池、衝鋒、跳躍踩踏 |
| 頭目 10:00 | 餘燼縱火祭司 | `mini_ember_priest` | 落火紅圈、火球齊射、中心爆破 |
| 災主 12:00 | 焦土領主・厄斯克 | `boss_esk` | 扇形灰浪、濃霧、衝鋒、召喚焦骨獵犬 |

### 尼達維勒深淵（v1.0）

| 類別 | 本作名稱 | 英文 ID | 行為定位 |
| --- | --- | --- | --- |
| 一般 | 狂化侏儒礦工 | `mob_dvergr_miner` | 數量最多的近戰，鶴嘴鋤扇形（WP6J.3 起；ID 沿用舊的墮落侏儒礦工） |
| 一般 | 熔渣甲蟲 | `mob_slag_beetle` | 堅甲、慢速，近距離翻滾衝撞 |
| 一般 | 火藥桶傀儡 | `mob_keg_puppet` | 貼身衝刺，死亡留下燃燒地面 |
| 一般 | 鐵鏈抓捕手 | `mob_chain_catcher` | 遠程，保持距離射擊，偶爾甩出緩速鎖鏈 |
| 一般 | 熔岩噴吐蟲 | `mob_magma_spitter` | 鑽地接近，鑽出來吐一團熔岩池 |
| 一般 | 廢鐵盾衛 | `mob_scrap_guard` | 堅甲、高血量、慢速 |
| 頭目 2:30 | 熔爐監工 | `mini_forge_warden` | 熔岩池封位、衝鋒、扇形、局部落石 |
| 頭目 5:00 | 瘋狂爆破師 | `mini_mad_sapper` | 定時火藥桶、炸藥陣、中心爆破、召喚火藥桶傀儡 |
| 頭目 7:30 | 熔岩鑽探機甲 | `mini_magma_drill` | 衝鋒留熔岩溝、跳躍踩踏、旋掃、落石 |
| 頭目 10:00 | 失控礦車長 | `mini_cartmaster` | 加開礦車、衝鋒、煤渣彈、扇形 |
| 災主 14:00 | 赤鐵鍛造主・德瓦林執念 | `boss_dvalinn_shade` | 雙錘震波、雙向礦車、落石雨、跳躍踩踏、召喚熔渣甲蟲 |

### 事件怪（每張地圖都有，前綴 `evt_`）

| 類別 | 本作名稱 | 英文 ID | 行為定位 |
| --- | --- | --- | --- |
| 事件 | 逃竄金袋侏儒 | `evt_greed_gnome` | 不攻擊、逃竄與嘲諷，5 下打倒，30 秒內開傳送門逃走（M-47.3） |

## 職業與技能

職業名稱沿用通用詞：**劍士** `swordsman`、**魔法師** `mage`。

技能顯示名稱（左欄為規格書用語，供對照；本作用右欄）：

| 職業 | 規格書用語 | 本作名稱 | 英文 ID |
| --- | --- | --- | --- |
| 劍士 | 普通攻擊 | 揮砍 | `sw_basic` |
| 劍士 | 狂擊 Bash | 狂擊 | `sw_bash` |
| 劍士 | 怒爆 Magnum Break | 烈焰爆斬 | `sw_flame_burst` |
| 劍士 | 劍氣投射 | 劍氣斬 | `sw_sword_wave` |
| 劍士 | （補充） | 長矛貫刺（**已廢止**，M-01，WP6L.3 刪除） | `sw_spear_thrust` |
| 劍士 | （補充） | 旋風斬 | `sw_whirlwind` |
| 劍士 | （補充） | 狂戰怒吼 | `sw_berserk_roar` |
| 劍士 | （補充） | 嗜血連斬 | `sw_blood_flurry` |
| 劍士 | 挑釁 Provoke | 挑釁 | `sw_provoke` |
| 劍士 | 霸體 Endure | 霸體 | `sw_endure` |
| 劍士 | （補充） | 盾牌猛擊 | `sw_shield_slam` |
| 劍士 | （補充，被動） | 橫掃 | `passive_cleave`（WP3B.2 之前是主動技能 `sw_cleave`，已移除；資料在 `data/classes/ 的 passives`） |
| 魔法師 | （補充，被動） | 貫穿魔彈 | `passive_pierce` |
| 魔法師 | 普通攻擊 | 魔力彈 | `mg_basic` |
| 魔法師 | 火箭術 Fire Bolt | 火矢 | `mg_fire_bolt` |
| 魔法師 | 火球投射 | 火球術 | `mg_fire_ball` |
| 魔法師 | 火牆 Fire Wall | 火牆 | `mg_fire_wall` |
| 魔法師 | 環繞火焰 | 環繞火焰 | `mg_fire_orbit` |
| 魔法師 | 冰箭術 Cold Bolt | 冰矢 | `mg_frost_bolt` |
| 魔法師 | 冰凍術 | 冰霜新星 | `mg_frost_nova` |
| 魔法師 | 暴風雪 | 暴風雪 | `mg_blizzard` |
| 魔法師 | 聖靈召喚／靈魂連擊 Soul Strike | 英靈彈 | `mg_einherjar_bolts` |
| 魔法師 | 雷電風暴 Thunderstorm | 雷霆風暴 | `mg_thunderstorm` |
| 魔法師 | 連鎖閃電 | 連鎖閃電 | `mg_chain_lightning` |

天賦分支（`data/talents/`，ID 用職業前綴）：

| 職業 | 分支名稱 | 英文 ID |
| --- | --- | --- |
| 劍士 | 武器 | `sw_weapon` |
| 劍士 | 狂怒 | `sw_fury` |
| 劍士 | 守護 | `sw_guard` |
| 魔法師 | 火系 | `mg_fire` |
| 魔法師 | 冰系 | `mg_frost` |
| 魔法師 | 奧術 | `mg_arcane` |
| 盧恩劍士（2 轉） | 盧恩銘刃 | `rb_rune` |
| 盧恩劍士（2 轉） | 極速劍影 | `rb_blade` |
| 盧恩劍士（2 轉） | 聖誓重裝 | `rb_aegis` |
| 世界樹大賢者（2 轉） | 災厄元素 | `am_cataclysm` |
| 世界樹大賢者（2 轉） | 冥界咒術 | `am_helheim` |
| 世界樹大賢者（2 轉） | 星界秘術 | `am_astral` |

2 轉基礎技能（職業檔的 `innate_skills`，只有名稱與說明；前綴 `rb_`、`am_`，名稱照 `classes.md` §4.1.3、§4.2.3）：`rb_rune_slash` 銘文裂空斬、`rb_sword_dance` 劍舞千影、`rb_holy_shield` 迴旋聖盾、`am_earth_spike` 約頓裂地崩岩、`am_soul_lance` 噬魂幽槍、`am_bifrost_starfall` 彩虹橋星落。2 轉天賦節點（`tal_rb_`、`tal_am_`）的名稱在 `data/talents/rune_blade.json`、`archmage.json`，照 `talent_tree_preview.html`。

## 屬性與種族（SX-38，WP6F.1）

資料在 `data/combat/elements.json`；名稱鍵 `ELEMENT_`、`RACE_` 加大寫 ID。

| 屬性 | 英文 ID | 種族 | 英文 ID |
| --- | --- | --- | --- |
| 無 | `neutral` | 無型 | `formless` |
| 水 | `water` | 動物型 | `animal` |
| 地 | `earth` | 植物型 | `plant` |
| 火 | `fire` | 昆蟲型 | `insect` |
| 風 | `wind` | 邪惡型 | `demon` |
| 聖 | `holy` | 人類型 | `human` |
| 暗 | `dark` | 神聖型 | `divine` |
| | | 龍族 | `dragon` |

## 一般神祇（WP3B.3，D-15【名稱為提案】）

對應六項素質，不轉化技能。名稱取自北歐神話。

| 神祇 | 英文 ID | 素質 |
| --- | --- | --- |
| 摩迪（勇武） | `god_modi` | STR |
| 赫爾莫德（迅捷信使） | `god_hermod` | AGI |
| 伊登（青春女神） | `god_idunn` | VIT |
| 密米爾（智慧之泉） | `god_mimir` | INT |
| 布拉基（詩歌之神） | `god_bragi` | DEX |
| 諾倫（命運三女神） | `god_norns` | LUK |

NPC「命運女神・烏爾德」（`npc_norn`，v1.1）是諾倫三女神之一，兩者不衝突。

## 雙效神祇（WP6B.8，SX-30【名稱為提案】）

一張卡同時給兩項局內收益，不轉化技能。名稱取自北歐神話中和財富、豐收、寶藏有關的神。

| 神祇 | 英文 ID | 效果 |
| --- | --- | --- |
| 尼約德（海與財富之神） | `god_njord` | 發現率 + 碎銀 |
| 弗雷（豐收之神） | `god_freyr` | 經驗 + 碎銀 |
| 芙拉（掌管寶匣的女神） | `god_fulla` | 發現率 + 經驗 |

弗雷（Freyr）和連鎖閃電的芙蕾雅（Freyja）是兄妹，兩者不同人。（芙蕾雅已於 2026-12-08 廢止，M-10）

## 寶箱道具（WP3.2）

ID 前綴：靈藥 `elx_`、祝福 `bls_`、料理 `dish_`。靈藥與祝福沿用規格書的功能性名稱（「傷害靈藥」等，不是專有名稱）；料理是原創的北地家常菜。

| 類別 | ID | 名稱 | 效果 |
| --- | --- | --- | --- |
| 料理 | `dish_str` | 熊肉燉鍋 | STR |
| 料理 | `dish_agi` | 烤鹿肉串 | AGI |
| 料理 | `dish_vit` | 燕麥濃粥 | VIT |
| 料理 | `dish_int` | 蜂蜜黑麥麵包 | INT |
| 料理 | `dish_dex` | 煙燻鮭魚 | DEX |
| 料理 | `dish_luk` | 越橘果醬餅 | LUK |

靈藥：`elx_crit` 爆擊靈藥、`elx_damage` 傷害靈藥、`elx_hp` 生命靈藥、`elx_crit_damage` 爆擊傷害靈藥、`elx_discovery` 驚喜靈藥、`elx_dot` 持續傷害靈藥、`elx_evasion` 迴避靈藥、`elx_cast` 詠唱靈藥、`elx_area` 範圍靈藥、`elx_armor` 護甲靈藥。

祝福：`bls_damage` 傷害祝福、`bls_regen` 回復祝福、`bls_haste` 冷卻祝福、`bls_lifesteal` 吸血祝福、`bls_double_cast` 二重詠唱祝福、`bls_harvest` 豐收祝福、`bls_cast` 詠唱祝福、`bls_area` 範圍祝福、`bls_range` 射程祝福、`bls_wisdom` 智慧祝福。

戰場拾取物：碎銀 `silver`、磁鐵 `magnet`；寶箱 `chest`。

限時藥水（WP6B.8，SX-31【名稱為提案】；菁英與頭目掉落，不是寶箱道具）：`pot_discovery` 洞察藥水（發現率）、`pot_xp` 歷練藥水（經驗）、`pot_silver` 聚財藥水（碎銀）。

精煉礦石（M-25，WP6N.1；四階礦）：T1 粗鍛灰燼礦 `ore_bog_iron`（+1～+4，沿用 WP5.5 沼鐵礦的 ID）、T2 深淵赤鐵礦 `ore_star_iron`（+5～+6，沿用星隕鐵的 ID）、T3 雷紋巨人礦 `ore_thunder_giant`（+7～+8）、T4 星淵神骸礦 `ore_void_relic`（+9～+10）；T3、T4 的 ID 是【提案】。WP5.5 的符文鋼錠 `ore_rune_steel` 廢止（見下方「已廢止的 ID」）。

精煉上限放寬的條件（WP6N.1）：通關分支 A 加勒胡斯失落金庫，地圖 ID `map_gallehus_vault`【提案】（里程碑 B 才有這張圖；資料 `refine.unlock_max_refine_map`）。

抽選特權階段二的條件（WP6N.5，M-42）：通關主線 5 約頓巨石階，地圖 ID `map_jotunheim_crags`（`story.md` 第 234 行；里程碑 B 才有這張圖；資料 `privileges.stage_two_requires`）。

## 神祇（局內傳說道具）

每位神祇對應一個主動技能並改變其運作方式。詳細效果在階段 3 設計，這裡先定名稱與對應。

| 神祇 | 英文 ID | 對應技能 | 轉化方向 |
| --- | --- | --- | --- |
| 提爾（處刑之神） | `god_tyr` | 狂擊 | 高額爆擊率與爆擊傷害 |
| 蘇爾特（焚世者） | `god_surtr` | 嗜血連斬（2026-12-08 起，M-11；舊：烈焰爆斬） | 連斬次數 +2、每層傷害 +20%（WP6M.6） |
| 維達（沉默復仇者） | `god_vidar` | 盾牌猛擊（2026-12-08 起，M-12；舊：揮砍） | 震擊 4.0 公尺起，每層範圍 +10%、傷害 +25%（WP6M.6） |
| 烏勒爾（獵神） | `god_ullr` | 劍氣斬 | 劍氣分裂 |
| 海姆達爾（守望者） | `god_heimdall` | 挑釁 | 被挑釁的敵人受到反傷 |
| 馬格尼（剛力） | `god_magni` | 霸體 | 霸體期間傷害轉為護盾（**已廢止**，M-08，WP6L.4 刪除） |
| 芬里爾之血 | `god_fenrir_blood` | 旋風斬 | 低血量時範圍與吸血提升 |
| 洛基（詭計之神） | `god_loki` | 環繞火焰 | 火球數量翻倍但各自較小 |
| 穆斯貝爾之子 | `god_muspel` | 火牆 | 火牆改為環形圍繞自身（**已廢止**，M-09，WP6L.4 刪除） |
| 巴德爾（光明） | `god_baldr` | 火球術 | 爆炸後再次引爆 |
| 絲卡蒂（凜冬女神） | `god_skadi` | 暴風雪 | 凍結的敵人碎裂造成範圍傷害 |
| 尤彌爾之息 | `god_ymir` | 冰霜新星 | 新星改為持續脈動 |
| 奧丁（眾神之父） | `god_odin` | 英靈彈 | 彈數大增並自動追擊菁英與災主 |
| 索爾（雷神） | `god_thor` | 雷霆風暴 | 每道落雷連鎖至周圍敵人 |
| 芙蕾雅（女武神之主） | `god_freyja` | 連鎖閃電 | 連鎖擊殺時回復生命（**已廢止**，M-10，WP6L.4 刪除） |

未列出的技能在階段 3 補齊，最低交付為每職業 6 位。

WP3.3：上表 15 位全部已實作（效果與數值在 `03-formulas.md` 第 14.2 節；馬格尼、穆斯貝爾之子於 2026-11-14 的複查補上）。魔力彈 `mg_basic`、火矢、冰矢、橫掃、長矛貫刺、狂戰怒吼、嗜血連斬、盾牌猛擊目前沒有神祇【提案】：魔力彈的貫穿依 D-09 留給天賦，橫掃維持沒有神祇。 **2026-12-08（D-27）**：1 轉轉化神祇改成每條分支 2 位、共 12 位，對照表以 `equipment_cards_items.md` §4.2 為準。

## 寵物（v1.0）

| 寵物 | 英文 ID | 親密後解鎖配件 | 進化形態 |
| --- | --- | --- | --- |
| 幼渡鴉 | `pet_raven` | 符文腳環 | 風暴渡鴉 |
| 幼狼 | `pet_wolf` | 獸骨項圈 | 霜牙狼 |
| 小山羊 | `pet_goat` | 雷紋鞍袋 | 雷蹄山羊 |
| 松鼠信使 | `pet_squirrel` | 橡實背包 | 世界樹信使 |

WP6.2 補的 ID（`data/pets.json`）：進化形態 `pet_storm_raven`、`pet_frost_fang`、`pet_thunder_hoof`、`pet_world_tree_courier`；配件 `acc_rune_anklet`、`acc_bone_collar`、`acc_thunder_saddlebag`、`acc_acorn_pack`。翻譯 `PET_<去掉 pet_ 的大寫>_NAME`、`ACC_<去掉 acc_ 的大寫>_NAME`。

## 玩家外觀部件（D-28 固定職業套裝；2026-12-08 取代 D-17）

**2026-12-08（D-28、M-27）**：上衣、下衣、鞋子不再隨裝備換，三件只是職業固定套裝的組成，創角只能染色；3D 外觀只隨裝備換武器、盾、頭飾（之後施作）與頭髮。2 轉套裝 `set_runeblade_m／_f`、`set_archmage_m／_f` 在里程碑 B。下表的「裝備的護甲欄」等說明作廢。

模型與參考圖的 ID；性別以 `_m`、`_f` 結尾。做法在 `08-asset-pipeline.md` 第 4 節。服裝與髮型的名稱是【提案】。

| 部件 | ID | 說明 |
| --- | --- | --- |
| 基底身體 | `body_m`、`body_f` | 光頭、赤腳、只穿內衣褲（男：三角褲；女：裹胸與三角褲）；沒穿裝備時的樣子 |
| 頭 | `head_m`、`head_f` | 每個性別一張臉 |
| 髮型 | `hair_m_01`～`04`、`hair_f_01`～`04` | 男：短髮、後梳、及頸、髮髻；女：辮冠、鮑伯、高馬尾、雙辮 |
| 上衣（裝備的護甲欄） | `top_plate_m／_f`、`top_robe_m／_f` | 板甲（劍士）、符文法袍（魔法師）；到腰帶 |
| 下衣（裝備的下衣欄） | `bottom_plate_m／_f`、`bottom_robe_m／_f` | 同上；腰帶以下到腳踝（2026-11-24 起不含鞋） |
| 鞋子（裝備的鞋子欄） | `shoes_plate_m／_f`、`shoes_robe_m／_f` | 腳踝以下；沒穿時是基底身體的赤腳（2026-11-24） |
| 整套服裝的參考圖 | `set_plate`、`set_robe` | 一張圖切成上衣、下衣、鞋子三件（2026-11-28 起改成每個部件一張圖，這個名稱只用在舊圖）；參考圖的實際檔名見 `docs/reports/art-ref-inventory.md` |

**已生成的部件**（2026-12-14，原始模型在 `%EG_ART_SOURCE%/tripo_raw/`）：上表全部，另外有髮型 `hair_m_05`～`08`、`hair_f_05`～`08`，女法師試作用的長髮 `hair_f_long_black`，板甲頭盔 `headgear_plate_helm` 與法師帽 `headgear_mage_hat_f`。鞋子和頭飾男女共用、不另做男版：板甲用 `shoes_plate`、`headgear_plate_helm`，法袍用現有的 `shoes_robe_f`、`headgear_mage_hat_f`（`art_source/prompts/characters/player_samples.md`）。髮型規格是男女各 4 種（D-06），8 種裡用哪幾種待使用者決定。

ID 的格式照 `08-asset-pipeline.md` 4.2（`top_<名稱>_m／_f`、`bottom_<名稱>_m／_f`、`shoes_<名稱>_m／_f`；2026-11-28 對齊，原本這裡沒有性別結尾、也沒有鞋子）。

## 裝備命名規則

裝備名稱 = 〔詞綴前後綴〕+〔基底名〕，例如「力量之・鍛鋼闊劍」。基底名用通用中世紀與北歐用語（闊劍、雙手巨劍、戰矛、鳶盾、古木法杖、符文書、鎖甲、鎖甲護腿、羊毛長褲、鐵靴、護符、臂環），不沿用任何原作裝備名。 **2026-12-08**：戰矛、符文書已廢止；5 套主線裝備的基底名見 `equipment_cards_items.md` §1.3（里程碑 A 只有第 1 套）。

WP5.1 的實作【名稱為提案】（`data/equipment/ 的 bases`，顯示文字 `GEAR_<基底 ID>`）：

| 部位 | 劍士 | 魔法師 | 兩職業 |
| --- | --- | --- | --- |
| 武器 | 鍛鋼闊劍 `eq_broadsword`（單手劍）、雙手巨劍 `eq_greatsword`、戰矛 `eq_war_spear`（**已廢止**，M-01） | 古木法杖 `eq_oak_staff`、符文書 `eq_rune_book`（**已廢止**，M-02） | |
| 頭部 | 鐵盔 `eq_iron_helm` | 亞麻兜帽 `eq_linen_hood` | |
| 護甲（上衣） | 鎖甲 `eq_chain_mail` | 符文法袍 `eq_rune_robe` | |
| 盾牌 | | | 鳶盾 `eq_kite_shield`（2026-12-08 起兩職業都能穿，M-03） |
| 下衣 | 鎖甲護腿 `eq_chain_greaves` | 羊毛長褲 `eq_wool_trousers` | |
| 鞋子 | 鐵靴 `eq_iron_boots` | | 皮靴 `eq_leather_boots` |
| 飾品 | | | 護符 `eq_amulet`、臂環 `eq_arm_ring` |

魔物卡片（WP5.2）：每種怪物一張，ID = `card_` + 怪物 ID（例如 `card_mob_draugr`），菁英掉原本那種一般怪的卡；顯示名稱是「怪物名 + 卡片」（灰燼屍鬼卡片）。**WP5.4 定案【提案】**：沿用這個格式、不另取名（怪物名都是原創，卡片名跟著怪物走最好認）；效果在 `data/cards/`（`03-formulas.md` 第 16.1 節）。

怪物種族（`data/monsters/` 的 `race`，卡片「對某種怪的傷害」的目標）：見上方「屬性與種族」（WP6F.1 取代 WP5.4 的 `family`）；翻譯表 `RACE_<大寫 ID>`。階級目標：菁英 `elite`、頭目 `miniboss`、災主 `boss`，翻譯表 `CARD_TARGET_<大寫 ID>`。

名稱的組法：普通 = 基底名；優良到史詩 = 第一項主要素質的前綴 +「・」+ 基底名（力量之、迅捷之、堅韌之、智慧之、靈巧之、幸運之）；附加能力（SX-39，WP6G.1）改成第一行詞條的前綴：主要素質同上，ATK 鋒銳之、ATK% 破軍之、MATK 秘法之、MATK% 奧術之、HP 強健之、HP% 生命之【提案】（`GEAR_PREFIX_<詞條 ID>`）；傳說 = 「〈技能名〉之・基底名」，例如「狂擊之・鍛鋼闊劍」。

## 已廢止 ID（2026-12-08，D-27）

資料與程式在負責的 WP 刪除；刪除後由閘門 `test_gate_retired_ids`（WP6L.3；清單 `tools/gates/retired_ids.txt`，刪了就加進清單）擋住殘留。豁免：存檔遷移的對照表、`tests/fixtures/legacy_*`。

| ID | 原本 | 依據 | 刪除的 WP |
| --- | --- | --- | --- |
| `spear`、`eq_war_spear`、`sw_spear_thrust`、`tal_sw_long_haft`、`tal_sw_spear_thrust`、`tal_sw_thrust_study` | 長矛武器類別、戰矛、長矛貫刺與三個天賦節點 | M-01 | 6L.3 |
| `rune_book`、`eq_rune_book`、`tal_mg_rune_way` | 符文書武器類別、符文書、符文書之道 | M-02 | 6L.3 |
| `tal_sw_blade_dance`、`tal_mg_arcane_torrent` | 金框迴旋刃舞、秘法洪流 | M-06 | 6L.4 |
| `god_magni`、`god_muspel`、`god_freyja` | 馬格尼、穆斯貝爾之子、芙蕾雅 | M-08～M-10 | 6L.4 |
| `burning_ground`、`nth_hit_shock`（神祇效果）、`GodBurningGround`、`GodNthHitShock`、`GodShatter`、`GodChain` | 蘇爾特的燃燒地面、維達的第 4 下震擊、絲卡蒂的碎裂、索爾的連鎖 | M-11、M-12、M-19、M-20 | 6M.6 |
| `ore_rune_steel` | 符文鋼錠 | M-25 | 6N.1 |
| `unlock_gs`（地圖欄位） | 地圖的 GS 硬門檻 | M-34，使用者 12-08 | 6N.2 |
| `mob_charred_walker`、`mob_charred_hound`、`mob_ember_hurler`、`mob_scorched_raven`、`mob_ash_crawler`、`mini_pyre_raider`、`mini_ashmist_stalker`、`mini_cinder_priest`、`boss_scorch_lord_askr`（含 `_crown`、`_weapon`） | 階段 7 試作時的第一章美術 ID；改成 `data/monsters` 的 ID，對照表在 `docs/reports/phase07-merge.md` | 使用者 2026-12-16 | 合併 `phase07-tripo` |

## 2026-12-08 新增的 ID（D-27）

名稱照根目錄企劃；標【提案】的 ID 在負責的 WP 定案。

| 類別 | ID | 名稱 | WP |
| --- | --- | --- | --- |
| 異常狀態 | `frostbite` | 凍傷 | 6M.2 |
| 1 轉天賦 | `tal_sw_blade_bleed`、`tal_sw_heavy_impact`、`tal_sw_flame_edge`、`tal_sw_bleed_edge` | 斷刃深創、斬血重勢、熾刃共鳴、嗜血撕裂 | 6M.4 |
| 1 轉天賦 | `tal_mg_fire_path`、`tal_mg_staff_chant` | 火徑、法杖詠律 | 6M.5 |
| 精煉礦 | `ore_thunder_giant`、`ore_void_relic`【提案】 | 雷紋巨人礦、星淵神骸礦 | 6N.1 |
| 地圖（分支 A）【提案】 | `map_gallehus_vault` | 加勒胡斯失落金庫（精煉上限放寬的條件；地圖本身在里程碑 B） | 6N.1 |
| 地圖（主線 5） | `map_jotunheim_crags` | 約頓巨石階（抽選特權階段二的條件；地圖本身在里程碑 B） | 6N.5 |
| 事件怪 | `evt_greed_gnome` | 逃竄金袋侏儒（前綴 `evt_`，6O.4 加進閘門） | 6O.4 |
| 場地互動（灰燼邊疆）【提案】 | `ia_sulfur_vent`、`ia_powder_keg`、`ia_supply_crate`、`ia_ration_barrel` | 硫磺燃氣裂口、廢棄火藥桶、焦黑補給木箱、裂開的戰場軍糧桶（機關兩種 6O.5 進地圖檔；前綴 `ia_` 由資料檢查擋） | 6O.5～6O.7 |
| 場地互動（尼達維勒深淵）【提案】 | `ia_blast_kegs`、`ia_magma_vent`、`ia_ore_crate`、`ia_tool_crate`、`ia_ore_sack` | 爆破火藥桶群、高壓岩漿噴發口、廢棄小礦石箱、侏儒工具木箱、碎礦袋（機關兩種 6O.5 進地圖檔） | 6O.5～6O.7 |
| 2 轉職業 | `rune_blade`、`archmage` | 盧恩劍士、世界樹大賢者（里程碑 A 只有資料與介面） | 6P.1 |
| 2 轉天賦分支 | `rb_rune`、`rb_blade`、`rb_aegis`、`am_cataclysm`、`am_helheim`、`am_astral` | 盧恩銘刃、極速劍影、聖誓重裝、災厄元素、冥界咒術、星界秘術（前綴 `rb_`、`am_` 由資料閘門檢查） | 6P.1 |
| 2 轉技能、2 轉神祇 | 見 `classes.md` §4.1.3、§4.2.3 | 里程碑 B | — |

屬性與種族的對照（M-26）：`monster.md` 的「光」＝ `holy`（聖），亡靈、屍骸、骨骸、幽魂＝`demon`（邪惡型），甲蟲、幼蟲＝`insect`（昆蟲型）。
