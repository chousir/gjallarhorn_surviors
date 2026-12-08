# 本案差異與後續修改清單（`MODIFY.md`）

> **用途**：集中記錄最新企劃文件（`classes.md`、`equipment_cards_items.md`、`monster.md`、`story.md`）與**本案現行程式碼／資料檔**之間的所有差異，供後續實作修改時逐項對照與勾選。
> **原則**：目前僅同步企劃文件，尚未改動本案既有的 `data/`、`core/`、`game/`、`ui/` 與 `docs/`。

---

## 一、裝備與武器權限差異

| 編號 | 項目 | 本案現行狀態 | 最新企劃目標 | 後續需修改的檔案與影響 |
| :--- | :--- | :--- | :--- | :--- |
| **M-01** | **移除長矛武器系（`spear`）** | `weapons.json` 含 `eq_war_spear` 與 `weapon_classes.spear`；劍士武器樹含 `tal_sw_long_haft`、`tal_sw_spear_thrust`、`tal_sw_thrust_study`；技能含 `sw_spear_thrust.json` | 完整移除長矛武器、長矛貫刺技能與相關天賦節點，劍士武器縮減為**單手劍、雙手劍** | • `data/equipment/weapons.json`（移除 `eq_war_spear` 與 `spear`）<br>• 刪除 `data/skills/swordsman/sw_spear_thrust.json`<br>• `data/classes/swordsman.json`（移除 `sw_spear_thrust`）<br>• `data/talents/swordsman.json`（移除 3 個長矛節點共 7 點，需補齊其他武器節點讓分支總點數維持約 50 點並通過 `test_talent_data`）<br>• `docs/design/02-naming.md`、`07-talents.md`、`strings/zh_TW.csv` |
| **M-02** | **移除符文書武器系（`rune_book`）** | `weapons.json` 含 `eq_rune_book` 與 `weapon_classes.rune_book`；魔法師奧術樹含 `tal_mg_rune_way`（符文書之道） | 完整移除符文書，魔法師武器統一為**法杖（`staff`）** | • `data/equipment/weapons.json`（移除 `eq_rune_book` 與 `rune_book`）<br>• `data/talents/mage.json`（移除 `tal_mg_rune_way` 3 點，改為通用奧術節點或法杖強化以維持總點數與開列門檻）<br>• `data/equipment/affixes.json`（舊詞綴 `legacy` 裡的 `rune_book` 參考）<br>• `tests/` 中測符文書武器限制未生效的案例（原 `test_talent_mage`） |
| **M-03** | **魔法師法杖開放可持盾** | `eq_oak_staff` 設 `"blocks_shield": true`；`eq_kite_shield` 限定 `"class": "swordsman"`；`mage.json` 為 `default_shield: false` | 法杖改為**可持盾**（1 轉魔法師與 2 轉世界樹大賢者皆可裝備盾牌） | • `data/equipment/weapons.json`（移除法杖的 `blocks_shield`）<br>• `data/equipment/armor.json`（盾牌基底 `class` 改為 `""` 雙職通用，或替法師另增輕盾／魔盾基底）<br>• `docs/design/01-spec.md`、`07-talents.md` 規則 R5 備註更新 |
| **M-04** | **10 張主線地圖 ➔ 5 套裝備擴充** | 目前 `weapons.json`、`armor.json` 僅有 1 套通用基底，靠 Tier 1～10 數值倍率縮放 | 每 2 張主線地圖配置 1 套獨立命名與主題的裝備（共 **5 套**：上衣／下衣／鞋子／武器＋頭／盾）；依 **M-27** 視覺主題套用於 **2D 裝備圖示** 與 **武器／盾牌／頭飾模型**（不更動角色身體服裝），詳見 `equipment_cards_items.md` | • `data/equipment/weapons.json`、`armor.json`（擴充 5 套基底與對應 `tier_min`/`tier_max` 或掉落池對照）<br>• `game/run/gear_drop_field.gd`／裝備生成器（依掉落 Tier 挑選對應套組基底）<br>• 生成 5 套裝備 2D 圖示與武器／盾牌／頭飾（後續）3D 模型 |

---

## 二、戰鬥機制與普攻差異

| 編號 | 項目 | 本案現行狀態 | 最新企劃目標 | 後續需修改的檔案與影響 |
| :--- | :--- | :--- | :--- | :--- |
| **M-05** | **普攻可觸發二重詠唱（`B01`／`B02`）** | `03-formulas.md` 第 9.2 節與 `BasicAttack` 僅主動技能觸發二重詠唱，普攻揮砍與魔力彈不擲 `double_cast_rate` | **`B01`（近戰揮砍）** 與 **`B02`（追蹤魔力彈）** 皆可觸發二重詠唱：**免費再發動一次攻擊**（第二次不重複觸發） | • `game/combat/basic_attack.gd`（攻擊發動時擲 `stats.double_cast_rate()`，命中計數與統計併入普攻並記錄 `double_cast_count`）<br>• `game/skills/skill_tooltip.gd`（普攻 tooltip 顯示二重詠唱率）<br>• `docs/design/03-formulas.md` 第 9.2 節與單元測試、平衡報告重跑 |

---

## 三、1 轉技能與天賦調整差異

| 編號 | 項目 | 本案現行狀態 | 最新企劃目標 | 後續需修改的檔案與影響 |
| :--- | :--- | :--- | :--- | :--- |
| **M-06** | **移除 1 轉多餘金框（保留 1 轉每職 3 金）** | 劍士狂怒含 `tal_sw_blade_dance`（迴旋刃舞）；魔法師奧術含 `tal_mg_arcane_torrent`（秘法洪流），使 1 轉雙職各有 4 金框 | **完整移除 `tal_sw_blade_dance`（迴旋刃舞）與 `tal_mg_arcane_torrent`（秘法洪流）**，全作 1 轉＆2 轉統一為**每分支 1 金框（每職 3 金）**，並同步調整節點使全部 12 分支容量皆精準 50 點（見 **M-44**） | • `data/talents/swordsman.json`、`mage.json`（移除該兩金框）<br>• `game/combat/` 移除對應 keystone 分支與相關單元測試 |
| **M-07** | **挑釁傷害調降** | `data/skills/swordsman/sw_provoke.json` 的 `base_multiplier: 1.2` | `base_multiplier` 降至 **`0.5`**（搭配海姆達爾反傷成長） | • `data/skills/swordsman/sw_provoke.json`<br>• 守護流派平衡報告重驗 |

---

## 四、1 轉轉化神祇重構差異（15 位 ➔ 12 位，每分支 2 位且強化精煉成長）

> **核心變更**：1 轉轉化神祇統一整理為 **每分支 2 位（劍士 6 位＋魔法師 6 位＝12 位）**，所有神祇皆具備精煉 Lv.1～10 的持續成長性（原本固定不隨精煉增加次數或純一次性效果的均改為可遞增成長）。
> **ID 校正備註**：使用者修改清單中盾牌猛擊誤寫為 `god_surtr 維達`，因 `god_surtr` 已分配給嗜血連斬（蘇爾特），此處已於 `classes.md` 校正為 **`god_vidar`（維達）**，避免重複 ID 觸發 `test_data_unique` 報錯。

### 4.1 移除與移轉項目

| 編號 | 神祇 ID／名稱 | 本案現行綁定 | 最新企劃目標 | 修改說明 |
| :--- | :--- | :--- | :--- | :--- |
| **M-08** | `god_magni` 馬格尼 | 劍士・霸體 `sw_endure` | **移除** | 從 `data/draft/gods.json`、`sw_endure.json`（`god: ""`）、`02-naming.md`、翻譯表移除 |
| **M-09** | `god_muspel` 穆斯貝爾之子 | 魔法師・火牆 `mg_fire_wall` | **移除** | 從 `data/draft/gods.json`、`mg_fire_wall.json`（`god: ""`）移除 |
| **M-10** | `god_freyja` 芙蕾雅 | 魔法師・連鎖閃電 `mg_chain_lightning` | **移除** | 從 `data/draft/gods.json`、`mg_chain_lightning.json`（`god: ""`）移除 |
| **M-11** | `god_surtr` 蘇爾特 | 原綁定 烈焰爆斬 `sw_flame_burst`（留 3s 燃燒地面） | **從烈焰爆斬移除 ➔ 移轉至 嗜血連斬 `sw_blood_flurry`**（連斬次數 `+2`／傷害 `+20%`，隨精煉成長） | `sw_flame_burst.json` 改 `god: ""`；`sw_blood_flurry.json` 改 `god: "god_surtr"`；`SingleTargetBehavior` 需支援神祇對 `params.hits` 的加成與倍率成長 |
| **M-12** | `god_vidar` 維達 | 原綁定 揮砍 `sw_basic`（每 4 擊震擊 2.5m） | **從揮砍移除 ➔ 移轉至 盾牌猛擊 `sw_shield_slam`**（震擊半徑擴至 **`4.0m`** 起、每層傷害 **`+25%`**／範圍 `+10%`） | `sw_basic.json` 改 `god: ""`；`sw_shield_slam.json` 改 `god: "god_vidar"`（搭配 M-51 盾牌猛擊基礎已帶 `2.5m` 震擊） |

### 4.2 保留神祇的數值與成長公式改動

| 編號 | 神祇（技能） | 本案現行數值（`gods.json`） | 最新企劃目標（強化成長性） | 程式／資料調整重點 |
| :--- | :--- | :--- | :--- | :--- |
| **M-13** | `god_tyr` 提爾（狂擊） | `crit_bonus: [0.25, 0.025]`<br>`crit_damage_bonus: [0.5, 0.05]` | 起點改為 **爆率 `+10%`／爆傷 `+30%`**，隨精煉持續遞增 | 調整 `gods.json` 的基礎與精煉步階（如 `[0.10, 0.05]`、`[0.30, 0.10]`，待平衡定值） |
| **M-14** | `god_fenrir_blood` 芬里爾之血（旋風斬） | `area_scale: [1.5, 0.05]`、`lifesteal: [0.015, 0.0015]` | **半血時範圍 `+25%` 起持續成長且吸血成長** | 下修起點（由 50% 調為 25%）並讓 `area_scale` 與 `lifesteal` 精煉成長更有感 |
| **M-15** | `god_heimdall` 海姆達爾（挑釁） | `damage_ratio: [1.5, 0.15]`（起點 150% ATK） | **受擊反傷每層 `+30% ATK`**（`[0.30, 0.30]` 線性成長，Lv.10 達 300% ATK） | 下修起點、大幅拉高每層精煉增幅，讓重複抽取顯著有感 |
| **M-16** | `god_baldr` 巴德爾（火球術） | `damage_ratio: [0.6, 0.06]`（僅二次爆炸比例微增） | **0.5s 後二次爆炸 `+20%`／本體傷害 `+20%`**（每層雙重成長） | `god_baldr` 同時掛 `multiplier_value` 強化火球本體傷害，並讓二次爆炸倍率每層 `+20%` |
| **M-17** | `god_loki` 洛基（環繞火焰） | `count_scale: [2.0, 0]`、`radius_scale: [0.6, 0.04]`（變小） | 取消縮小懲罰，改為 **數量 `+2`／範圍 `+10%`／傷害 `+10%`**（每層成長） | 改用 `param_add: count`（或精煉加球）＋ `area` 與 `damage` 雙向正向成長 |
| **M-18** | `god_ymir` 尤彌爾之息（冰霜新星） | `pulses: [2.0, 0.0]`（固定 2 次不成長）、`damage_ratio: [0.6, 0.06]` | **每層再脈動 `+1` 次／傷害 `+20%`** | 將 `pulses` 步階由 `0.0` 改為 `1.0`（或每層 +1，上限設合理封頂如 10 次）＋每層傷害 `+20%` |
| **M-19** | `god_skadi` 絲卡蒂（暴風雪） | `effect: "shatter"`（擊殺緩速／凍結敵人碎裂 2.5m） | 改為純成長型 **每層範圍 `+10%`／傷害 `+15%`**（拉高冰系清場） | 簡化為 `effect: "params"`（套用範圍 +10%/層與倍率 +15%/層），移除專屬碎裂邏輯 |
| **M-20** | `god_thor` 索爾（雷霆風暴） | `effect: "chain"`（落雷連鎖 2 個敵人） | 改為純成長型 **每層範圍 `+10%`／傷害 `+10%`** | 同上，簡化為每層範圍與傷害遞增成長 |

*(註：`god_ullr` 烏勒爾、`god_odin` 奧丁維持現行設計與精煉成長。)*

---

## 五、2 轉職業系統新增差異（本案尚未實作）

| 編號 | 模組 | 內容摘要 | 預計影響範圍 |
| :--- | :--- | :--- | :--- |
| **M-21** | **轉職與存檔結構** | Base Lv.50 且 Job Lv.50 觸發 2 轉（劍士 ➔ 盧恩劍士 `rune_blade`；魔法師 ➔ 世界樹大賢者 `archmage`）；保留 1 轉 50 點、另開 50 點 2 轉天賦樹；主動技能欄 **4 ➔ 5 格**；起手技能可選 2 轉技能 | `meta/save_schema.gd`（存檔版本遷移）、`data/classes/`、`data/talents/`、`ui/character/`、`ui/hud/`、`game/run/battle_draft.gd` |
| **M-22** | **2 轉面板與固定職業套裝** | 轉職永久更新 `base_hp`（劍士 300／法師 150）、`base_armor`（10.0／4.0）、永久素質加成（劍士 STR+10/INT+10/AGI+5/VIT+10；法師 INT+15/DEX+15/LUK+5）；角色切換 2 轉固定職業套裝（`set_runeblade`、`set_archmage`，保留創角染色，詳見 M-27） | `core/stats/character_stats.gd`、`data/classes/*.json`、`game/character/`、P1 美術管線 |
| **M-23** | **2 轉新技能與引擎掛點** | 新增 18 招 2 轉技能＋6 個金框＋12 位 2 轉神祇（每流派 2 位）；新增 `B12`（`blink_strike` 瞬移背刺連擊，含不越崖防呆）；正式於 `AreaBehavior`/`ZoneBehavior` 實作 `params.pulses`；補齊自動詠唱、攻速破上限、盾 DEF 轉傷、受擊範圍反傷、傷害轉護盾等掛點 | `game/skills/behaviors/`、`game/combat/talent_runtime.gd`、`data/skills/`、`data/draft/gods.json` |

---

## 六、地圖建議等級、精煉與裝備套組差異

| 編號 | 項目 | 本案現行狀態 | 最新企劃目標 | 後續需修改的檔案與影響 |
| :--- | :--- | :--- | :--- | :--- |
| **M-24** | **地圖建議等級與 Tier 對應** | `data/world/expeditions.json`：地圖 1 灰燼邊疆 `Lv.1～15`（Tier 1～2）、地圖 2 尼達維勒深淵 `Lv.15～30`（Tier 3～4） | 全 10 張主線地圖每圖跨 10 級（`Lv.1～10`、`11～20` … `91～99`），**Lv.50（主線 5 結束 ➔ 主線 6／分支 B）為 2 轉分水嶺**；每張主線圖對應 1 個 Tier（地圖 1 = Tier 1，地圖 2 = Tier 2，以此類推） | • `data/world/expeditions.json`（改 `level_range`、`gear_tiers`、`unlock_gs`）<br>• `data/monsters/*.json`（同步調整怪物 `level` 以對齊經驗等級差 `curves.exp_level`） |
| **M-25** | **精煉上限與礦石階段制** | `data/economy/refine.json` 目前為 3 種礦石（沼鐵／星隕／符文鋼）且開局即可精煉至 `+10` | `story.md` 與 `equipment_cards_items.md` 規劃為 4 階段礦石（粗鍛灰燼／深淵赤鐵／雷紋巨人／星淵神骸），初期上限 `+6`、通關分支 A 解鎖 `+10`（目前記在 `backlog-v1.1.md`） | • `data/economy/refine.json`、`meta/` 據點解鎖旗標、`ui/hub/smith_panel.gd` |
| **M-26** | **怪物種族與屬性命名微調備忘** | 本案 `data/combat/elements.json` 採 7 屬性（`holy` 稱「聖」）＋ 8 種族（含 `insect` 昆蟲型） | `monster.md` 企劃稿寫為「光」屬性，種族已補齊為 8 種族（含昆蟲）；擴充地圖 3～10 卡片與怪物時須將「光」對映 `holy`、亡靈對映 `demon`、蟲類對映 `insect` | • `data/combat/elements.json` 與地圖 3～10 怪物／卡片資料表對齊 |

---

## 七、裝備外觀、精煉、插槽、GS 與戰場掉落差異（2026-12-07 新增）

| 編號 | 項目 | 本案現行狀態 | 最新企劃目標 | 後續需修改的檔案與影響 |
| :--- | :--- | :--- | :--- | :--- |
| **M-27** | **取消身體防具 3D 換裝（推翻 D-17）** | `00-master-plan.md` D-17 與 `08-asset-pipeline.md` 規劃上衣／下衣／鞋子等防具連動角色 3D 換裝 | 所有身體裝備皆**不更動角色服裝外觀**；角色維持對應職業專屬套裝（創角僅改服裝顏色），3D 外觀僅**武器、盾牌、頭飾（後續施作換模）、頭髮**變動。5 套主線裝備主題改用於 **2D 裝備圖示**（與武器／盾牌／頭飾模型） | • `docs/plans/00-master-plan.md`（修訂 D-17）<br>• `docs/design/08-asset-pipeline.md`（P1/P2 管線移除多套身體防具換模，改列武器／盾牌／頭飾與 2D 圖示管線）<br>• `game/character/` 角色外觀掛載邏輯 |
| **M-28** | **雙手劍攻速調整（`1.25s ➔ 1.00s`）** | `data/equipment/weapons.json` 中 `eq_greatsword`（`two_hand_sword`）的 `attack_interval: 1.25` | 雙手劍基礎攻擊間隔改為 **`1.00s`**（仍維持 `blocks_shield: true` 不可持盾） | • `data/equipment/weapons.json`<br>• 平衡報告與測試基準重驗（雙手劍 DPS 提升 25%） |
| **M-29** | **精煉 `+1～+6` 100% ＋ 深淵赤鐵礦每日限購** | `data/economy/refine.json` 中 `+5` 成功率 85%、`+6` 成功率 70%；星隕礦 200 碎銀無每日上限 | **`+1 ～ +6` 成功率一律 100%**；**`+7` 起失敗裝備毀損**，已鑲嵌卡片安全退回收藏。**深淵赤鐵礦（T2，`+5～+6`）**改由行商**每天限購 1 個、售價 350 碎銀**（另可打怪／礦脈取得） | • `data/economy/refine.json`（調成功率與礦石價）<br>• `meta/save_schema.gd`（新增依本機日期計算之行商每日購買紀錄與遷移）<br>• `ui/hub/trader_panel.gd`、`ui/hub/smith_panel.gd` |
| **M-30** | **橘色傳說裝卡片插槽改為 3 槽** | `data/equipment/affixes.json` 設定 `card_slots: [0, 1, 1, 2, 2]`（紫 2 槽、橘 2 槽） | 改為 **`[0, 1, 1, 2, 3]`**（白 0／綠 1／藍 1／紫 2／**橘 3 槽**） | • `data/equipment/affixes.json`<br>• `core/equipment/` 裝備生成與卡片鑲嵌上限<br>• `ui/` 裝備卡片槽 UI 支援顯示 3 格＋更新相關單元測試 |
| **M-31** | **鑲嵌卡片納入戰備值（GS）** | `core/formulas.gd` 與裝備 GS 計算僅依 `(Tier × 10 + Refine × 2) × QualityCoeff`，不含卡片 | 已鑲嵌卡片依來源怪物階級額外增加戰備值：**普通怪卡 `+5 GS`／頭目卡 `+15 GS`／災主卡 `+30 GS`** | • `core/formulas.gd`、`core/equipment/` 戰備值計算<br>• `docs/design/03-formulas.md`、調參工作台 `tools/workbench/` 與單元測試 |
| **M-32** | **災主不掉落限時藥水與回復道具** | `data/economy/potions.json` 設定 `boss` 掉 1～2 瓶藥水；`data/economy/loot.json` 設定 `boss` 有機率掉肉塊 | **災主（`boss`）完全不掉落限時藥水與回復道具**（僅一般怪／菁英／頭目掉落） | • `data/economy/potions.json`（`boss` 設為不掉）<br>• `data/economy/loot.json`（`boss` 肉塊機率設 `0`）<br>• `tests/` 更新對應掉落測試 |
| **M-33** | **戰場掉落物改為專屬 3D 模型＋品質發光** | 目前戰場裝備與卡片掉落物使用簡易基礎幾何／光柱呈現 | **掉落裝備**依品類顯示對應通用 3D 模型（單手劍、雙手劍、法杖、盾牌、頭飾、上衣、下衣、鞋子、飾品各 1 款，同類共用）並**依品質發光（白／綠／藍／紫／橘）**；**掉落卡片**共用單一 3D 卡片模型並**統一發橘光** | • `game/run/gear_drop_field.gd`（依裝備品類分池或換網格＋套品質發光材質；卡片固定模型＋橘光）<br>• `assets/` 新增 9 款掉落裝備通用 3D 模型＋1 款卡片 3D 模型 |
| **M-34** | **全 13 圖建議 GS 門檻與 129 張怪物／卡片擴充** | `data/world/expeditions.json` 僅 2 圖（`unlock_gs: 0 / 60`）；`data/monsters/` 與 `data/cards/` 僅 22 隻／22 張 | 依 `+6` 全藍裝（未插卡）基準 `120T + 144` 設定全 13 圖建議 GS（主線 1～10：`0 / 260 / 380 / 500 / 620 / 740 / 860 / 980 / 1,100 / 1,220`；分支 A/B/C：`440 / 740 / 1,100`）；擴充地圖 3～10 ＋ 分支 A～C 共 107 隻怪物與 107 張卡片（全作 129 組 1 對 1 對應） | • `data/world/expeditions.json`（更新 `unlock_gs`、`gear_tiers`、`level_range`）<br>• `data/monsters/`、`data/cards/` 依 `monster.md` 與 `equipment_cards_items.md` 建檔<br>• `docs/design/02-naming.md`、`data/strings/zh_TW.csv` |
| **M-35** | **主線 5 通關後之 2 轉銜接流程（已定案）** | 本案尚未實作 2 轉轉職觸發流程 | 通關主線 5 取得**【亞薩蘭遷徙殘卷】**（不鎖進主線 6，高手可越級）➔ 交付鐵匠（不消耗）獲得達 `Base Lv.50／Job Lv.50` 即可入卷之指引 ➔ 達標後隨時使用殘卷進入「殘卷靈魂世界」（複用 `map_proving_grounds`＋前世殘影），由前世靈魂揭露秘辛並訓練，擊敗 **2 轉前世殘影** 即完成 2 轉（戰敗免費重試、連敗 2 次提供削弱開關防卡關）➔ 返城後觸發吟遊詩人失神冷場伏筆台詞 | • `meta/` 新增【亞薩蘭遷徙殘卷】道具與 2 轉試煉／連敗次數旗標<br>• `game/hub/` 鐵匠指引與詩人轉職後伏筆對話<br>• 複用 `map_proving_grounds` 建立殘卷靈魂世界與 2 轉殘影 AI |
| **M-36** | **經驗值結算倍率、等級差懲罰與 2 轉 Job 曲線校準（已定案）** | 無地圖結算經驗倍率（10 圖 `Lv.1→99` 需約 827 場）；`curves.exp_level` 為 `halving(0.5, floor=0.01)` 無寬容帶；`reward_job_ratio: 1.0`（Base 50 時 Job 僅 47）；尚未定義 2 轉 Job 曲線 | 1. **局內 `mob.xp` 維持不變**（不影響局內 12 分鐘 Lv.30 節奏），改由各圖獨立設定**局外結算倍率 `settlement_xp_multiplier`**：主線 1～10 為 **`1.0× / 1.6× / 2.8× / 4.5× / 7.0× / 10.0× / 13.0× / 16.0× / 20.0× / 24.0×`**（分支 A/B/C 暫定 `3.5× / 8.5× / 22.0×`）<br>2. **等級差懲罰改為寬容線性衰減**：高出怪物 **`+4` 級以內 100% 不打折**，超出後每多 1 級 **`-20%`（保底 `10%`）**；同圖小怪等級集中在該圖後半段（`下限 +5 / +8 / +10`）<br>3. **`reward_job_ratio` 調為 `1.15`**，使 1 轉 `Job Lv.50` 與 `Base Lv.50` 同步達標<br>4. **2 轉 Job `0→50` 經驗曲線採 1 轉之 `2×`**（總計 `480,400` 經驗；於 Base 50 轉職後約在主線 8 前段／Base Lv.73～75 滿等） | • `data/world/expeditions.json`（每圖新增 `settlement_xp_multiplier`）<br>• `data/stats/curves.json`、`core/curves.gd`（新增或切換 `exp_level` 寬容線性曲線）<br>• `data/progression/levels.json`（`reward_job_ratio: 1.15`、新增 `job2_xp_multiplier: 2.0`）<br>• `data/monsters/*.json`（收斂同圖怪物 `level` 分佈）<br>• `game/arena/arena.gd`、`core/formulas.gd`（結算時乘地圖倍率）與對應單元測試 |
| **M-37** | **持續傷害（DoT）4 系疊層重做＋4 張普攻上狀態卡（已定案）** | `EnemyStatuses` 僅 3 系（燃燒／流血／毒）、不疊加、固定 `0.5s/跳`；火球爆炸不上燃燒；劍士僅 2 招帶 DoT 且 0 流血天賦；`affixes.json` 無 `dot_bonus`；無普攻上狀態卡 | 1. **新增第 4 系「凍傷 `frostbite`」**：`0.10×` 跳傷＋每層緩速 `1%`（1～10%），疊滿 10 層凍結 `0.8s` 並爆 `2.5m` 寒霜碎裂波<br>2. **4 系統一可疊 10 層**：每多 1 層跳傷 `+20%`（10 層 `2.8×`）；基準取最高**未爆擊**直擊傷；跳傷間隔吃急速 **`0.5s ÷ (1 + 0.5×急速/100)`（下限 `0.20s`）**；燃燒滿層／陣亡 `60%` 爆燃、流血對王／移動 `+25%`＋陣亡血爆、凋零每層降敵傷 `-1.5%`＋陣亡傳染 2 怪<br>3. **全職掛點補齊**：劍士狂擊(+2 流血)／劍氣斬(+1 流血)＋狂怒新天賦 **嗜血撕裂 `tal_sw_bleed_edge`**（避開既有 `tal_sw_rend` 裂創）；火球爆炸上燃燒；冰矢／新星／暴風雪上凍傷；2 轉雙職多招上狀態<br>4. **4 張頭目卡改為「普攻 30% 上狀態」**：`card_mini_forge_warden`（原護甲 `dot_bonus +15%` ➔ **飾品｜普攻 30% 燃燒＋持續傷 +12%**）、`card_mini_frost_witch`（武器｜凍傷）、`card_mini_garm_pup`（武器｜流血）、`card_mini_venom_queen_bee`（飾品｜凋零）<br>5. **裝備詞綴池新增 `dot_bonus`**（武器 `+8~20%`、頭飾／飾品 `+6~15%`） | • `game/enemies/enemy_statuses.gd`（擴充 `FROSTBITE` 第 4 槽、`dot_stacks` 陣列、急速跳速與陣亡／滿層爆散邏輯）<br>• `game/skills/skill_caster.gd`（改傳未爆擊基準傷、火球爆炸補上燃燒）<br>• `game/combat/basic_attack.gd`（讀取卡片 `basic_on_hit` 30% 上狀態）<br>• `data/skills/`、`data/talents/swordsman.json`、`data/cards/nidavellir_deeps.json`、`data/equipment/affixes.json` |
| **M-38** | **一般素質神祇改為同時給予「1＋2 雙重效果」** | `data/draft/gods.json` 中 6 位一般神祇（摩迪／赫爾莫德／伊登／密米爾／布拉基／諾倫）抽到時僅從詞條 1 與詞條 2 中**二選一**給予 | 取消二選一拆卡，改為**每張卡同時給予「素質 ＋ 戰鬥數值」兩項效果**（如 `god_modi` 同時給 `STR +1～+5` **＋** `物理傷害 +10%～+20%`，隨品質白➔橘線性成長，運作方式同雙效神祇 `fortune`） | • `data/draft/gods.json`（將 6 位一般神祇改走雙詞條同時生效邏輯，移除單詞條重抽分支）<br>• `game/run/run_blessings.gd`、`game/run/battle_draft.gd`、`ui/` 神祇卡片文案與單元測試 |
| **M-39** | **盟約印記改為「藍裝以上才給」與新倍率** | `data/economy/trader.json` 賣裝備印記倍率為白 0／綠 `1×T`／藍 `2×T`／紫 `4×T`／橘 `8×T` | 賣白裝與綠裝皆為 **`0` 印記**；改為**藍 `4×Tier`／紫 `8×Tier`／橘 `12×Tier`**（卡片回收印記維持 2／6／15） | • `data/economy/trader.json`（`marks_per_tier: [0, 0, 4, 8, 12]`）<br>• `docs/design/03-formulas.md` §16.2 與 `test_trader.gd` |
| **M-40** | **大幅拉高基礎詠唱時間（凸顯後期高 DEX 成長爽感；2 轉大賢者顯著高於 1 轉）** | 1 轉法師詠唱僅 `0.4s～1.2s`（火球 0.5s、火／冰矢 0.6s、暴風雪 1.0s、雷霆 1.2s）；劍士烈焰爆斬 `0.6s` | 考量大賢者素質 DEX 最高（配點 99 ＋ 2 轉 +15 ＋ 天賦 +15 ＋ 裝／卡輕鬆達 130～150＋轉職詠唱折減），全面拉開 1 轉與 2 轉格局：<br>• **1 轉法師**：單體 `1.6s～2.0s`（連鎖 1.6／火冰矢 1.8／火球 2.0）、中範圍 `2.4s～2.8s`（新星 2.4／火牆 2.8）、大範圍 **`4.5s～5.0s`**（暴風雪 4.5s／雷霆 5.0s）<br>• **2 轉大賢者**：單體 **`2.4s～2.8s`**（幽槍 2.4／星刃 2.6／疫病印 2.8）、大範圍 **`5.5s～8.0s`**（崩岩 5.5／星落 6.0／冥渦 6.5／黑洞 7.0／隕石雨 8.0s，全部明顯高於 1 轉！）<br>• **劍士系蓄力大招**：`2.0s～3.2s`（烈焰爆斬 2.0／地脈裂震 2.6／焚世龍息 3.0／聖裁十字 3.2s） | • `data/skills/mage/*.json`、`data/skills/swordsman/sw_flame_burst.json` 與 2 轉技能檔（更新 `cast_time` 與 `cast_kind: single/area`）<br>• 平衡報告與前中後期 DEX 詠唱曲線重驗 |
| **M-41** | **主線 3～9 新增 7 隻純輔助寵物（共 11 隻）** | `data/pets.json` 僅 4 隻（全集中在主線 1～2） | 主線 3～9 每圖新增 1 隻純輔助寵物（冰原雪鴞、冥燈幽狐、岩甲幼熊、聖林幼鹿、泉眼靈貓、虹翼幼鷹、英靈幼龍），各由對應災主 `10%` 掉蛋，涵蓋詠唱／二詠／迴避／移速／護甲減傷／回血治療／範圍＆持續傷／急速＆全抗／全素質＆對王 | • `data/pets.json`、`meta/` 寵物收集、馴獸師 UI 與 P4/P5 寵物 3D 資產清單 |
| **M-42** | **傳頌點數（成就）與抽選特權改為兩階段發放** | `data/progression/achievements.json` 僅針對地圖 1～2 配 62 點；5 項特權開局即無階段限制直點到滿（60 點） | 拆為 **階段一（主線 1～5：重抽全 3／重抽卡 6／放逐 3／專注 2／換神 1，升滿 29 點；一階成就共 35 點）** 與 **階段二（通關主線 5 解鎖：重抽全 5／重抽卡 10／放逐 5／專注 3／換神 2，再需 47 點；二階成就共 56 點，全作累計 91 點 ≥ 滿級 76 點）** | • `data/progression/achievements.json`、`data/draft/privileges.json`（新增 `phase1_max` 與解鎖旗標 `cleared_map_5`）<br>• `meta/privileges/`、`ui/hub/skald_panel.gd` 與 `test_achievements.gd` |
| **M-43** | **中後期「碎銀」回收出口（高階精煉費 ＋ 裝備盲盒）** | `data/economy/refine.json` 手續費 `+1～+10` 僅 `10～300` 銀；行商無裝備盲盒 | 精煉手續費改為 **`20/30/40/50/120/180/600/1000/1800/3000`** 銀（T3 合成 T4 另收 `500` 銀）；通關主線 5／7／9 後行商依序解鎖 **巨岩盧恩神秘盒（800 銀，T5～6）／星淵虹鋼神秘盒（1,600 銀，T7～8）／黃昏終誓神秘盒（3,000 銀，T9～10）**，排除白裝並附每 10 抽保底紫裝以上 | • `data/economy/refine.json`、`data/economy/trader.json`（新增 `mystery_boxes` 欄位）<br>• `meta/trader/`、`meta/save_schema.gd`（盲盒 10 抽保底計數器）與 `ui/hub/trader_panel.gd` |
| **M-44** | **全 12 條天賦分支校準精準 50 點、顯示初始技、1 轉滿 50 解鎖 2 轉 ＋ 7 項流派可行性重做 ＋ `am_auto_cast` 常駐被動化** | 1 轉分支點數因移除長矛／符文書與金框而參差；UI 未列出初始免費技能；尚無 1 轉滿 50 點鎖 2 轉邏輯；冰系碎冰對頭目無效、低血狂怒有秒殺風險、聖誓缺乏自療與護甲轉盾公式；`am_auto_cast` 原為主動 buff 技 | 1. **全 12 分支容量皆精準 50 點**：1 轉劍士（狂熱 0/2、威懾 0/3、武器補 3 節點、狂怒補嗜血撕裂）；1 轉法師（火系 20P 新增「火徑」0/2 移速 +3%/級；冰系「霜徑」移 20P、凜冬 0/3；奧術「疊詠」0/5）；2 轉盧恩劍士（雙重刻紋 0/4、影襲連切 0/3、聖盾連彈 0/3、反擊聖印 0/3）；2 轉大賢者（黑洞延展 0/3、死印爆裂 0/3、極致腐蝕 0/3、星界瞬步 0/3）<br>2. **天賦 UI 規格**：1 轉與 2 轉各分支頂端顯示初始免費技能（`✓ 已習得`）；須點滿 1 轉 `50/50` 方可投點 2 轉<br>3. **7 項流派重做**：① `不朽聖軀` 每 2s／放聖技自產 `固定護甲×8` 護盾（上限 35% MaxHP），持盾聖傷 +40% 免擊退，破盾炸 5m 聖波（護甲×15）並回 8% HP；② `神聖獻祭` 扣 5%（優先扣盾）換 +35%/+70% 傷且每命中 1 敵回 1% HP（上限 10%）；③ `魔劍轉化` 同步將裝備 ATK 的 20/40/60% 鏡像賦予 MATK；④ `碎冰／裂冰` 改為凍結或凍傷 ≥ 5 層即生效；⑤ `元素災變` 加入火＋地熔岩爆震（4m, 1.4×）；⑥ `血怒／背水／飲血` 於狂戰怒吼／英靈疾刃期間視同至少損失 50% HP；⑦ **`am_auto_cast` 改為常駐被動技能（詳見下方 M-49 開發規格）** | • `data/talents/swordsman.json`、`mage.json` 與 2 轉天賦檔<br>• `game/combat/talent_runtime.gd`、`ui/hub/talent_panel.gd`（新增初始技展示與 1 轉滿 50 解鎖檢核）<br>• `tests/test_talent_data.gd` 納入全分支 50 點檢核 |
| **M-45** | **怪物震撼體型縮放與超速（`> 5.0 m/s`）生態調整** | 地圖 1～2 怪物最高移速僅 `4.2 m/s`（慢於玩家 `5.0 m/s`）；模型體型高度保守（災主僅 3.2～3.4m） | 1. **體型大比例拉開**：頭目放大至 `3.2m～5.8m`、災主放大至 **`4.8m～9.5m`**（場外毒龍 `32m+`），確保 55° 俯視角中後期巨型頭目／災主具壓迫感<br>2. **超速突襲／甩尾怪突破玩家移速**：地圖 1～2 的 `mob_cinder_hound`(5.4)、`mob_raven`(5.6)、`mob_keg_puppet`(5.2) 與後續地圖共 23 隻特化快攻怪移速設為 **`5.2～6.2 m/s`**，迫使玩家善用衝刺／瞬移與控場 | • `data/monsters/ashen_marches.json`、`nidavellir_deeps.json`（調高快攻怪移速與調整碰撞／縮放）<br>• P3 怪物 3D 資產管線與動作動畫表對齊 `monster.md` |

---

## 八、場地互動、動態事件改版、彩蛋怪與進階機制詳細開發規格（`M-46 ～ M-50`｜可直接照寫實作）

> 以下項目皆尚未於現行程式實作，特列出**資料格式、生命週期、碰撞規則、事件排程與防呆細節**，供後續實作工作包直接開工。

### M-46｜場地互動物件系統（戰術互動機關 `hazard_prop` ＆ 可破壞資源物 `breakable_loot`）
* **現況**：地圖僅有靜態 `SOLID` 障礙、`CLIFF` 懸崖與區域危害貼花（水坑／濃霧／礦車軌），尚無玩家可主動擊破／引爆的場地互動物件。
* **新增架構與資料檔**：
  * 新增獨立輕量管理器 `game/arena/map_interactables.gd`（MultiMesh 或物件池管理，**絕不放入 `EnemyManager`**，以確保玩家自動索敵不會把單體技能浪費在木箱或炸桶上）。
  * 於各張地圖 JSON（`data/world/maps/map_*.json`）新增 `interactables` 陣列，欄位含：`id`、`kind`（`"hazard_prop"` / `"breakable_loot"`）、`lifecycle`（`"one_shot"` / `"respawn"`）、`respawn_sec`（35～45s）、`spawn_count`、`hit_count`（機關固定 `2` 下、資源箱 `1` 下）、`telegraph_sec`（`0.4s`）、`radius`、`chain_trigger`（布林，火藥桶／火油罐設 `true`，延遲 `0.25s` 連鎖引爆鄰近同類）、`enemy_effect`、`player_effect`。
* **碰撞與受擊判定**：
  * 玩家所有普攻揮砍扇形、投射物（命中不銷毀穿透類彈道）、範圍爆發與持續區域在 XZ 平面對存活中的 `MapInteractable` 執行圓形距離檢測；單一技能同一幀對同一物件最多計 `1` 次受擊（防止高頻多跳瞬間一幀引爆）。
  * `hazard_prop` 受第 1 擊進入 `ARMED` 狀態：網格閃紅膨脹＋地面畫出半徑 `radius` 的警示紅黃圈（`0.4s` 倒數）；第 2 擊或 `0.4s` 倒數結束立即引爆，**同時結算對怪與對玩家效果**（詳見 `story.md` §五 A2 全 13 圖對照表；對玩家傷害走現行承傷與防秒殺／閃避無敵幀判定）。`respawn` 型引爆後改為半透明充能底座＋地面環形進度條，經 `respawn_sec` 後重啟。
  * `breakable_loot` 受 1 擊即碎裂並播放碎裂粒子：**100% 噴出局內碎銀**（值＝當前分鐘普通菁英碎銀 × `2～4`）、**`15%` 獨立掉落 1 袋局外碎銀**（值＝`20×Tier ～ 40×Tier`，撿起直加 `run_meta_silver` 帶回主城）、**`3%` 掉烤肉或磁鐵**。開局在 `WALKABLE` 安全區散佈 `15～20` 個，每 `240s`（4 分鐘）在玩家邏輯視野外補齊至 `12` 個。

### M-47｜動態事件排程重做（號角低鳴 3 階段、536 古代火盆開局 6 座＋直升 2 等、逃竄金袋侏儒 3 隻）
* **現況**：目前戰場僅有時間波次、頭目與災主，尚未實作 `EventDirector`（`game/run/event_director.gd`）。
* **1. 號角低鳴（`evt_horn_siege`）開發規格**：
  * 每局固定排程 **3 次**：階段一 `90s～135s`（`01:30～02:15`）、階段二 `285s～330s`（`04:45～05:30`）、階段三 `480s～525s`（`08:00～08:45`）。
  * 排程器檢查：若目標時間點距離任一頭目生成 `< 40s`，則自動平移至安全窗；災主戰期間直接跳過。
  * 生成位置：**以玩家當下位置為圓心，360° 隨機取距 `18～26m` 的 `WALKABLE` 點**（排除 `SOLID`/`CLIFF`/礦車軌），於小地圖顯示金色號角圖示與畫面邊緣箭頭；若 `60s` 未踏入 `7.5m` 圈則自動沉沒。
  * 走入光圈 `1.0s` 開戰 ➔ 圍攻 `10s`（離圈 `1.5s` 寬容緩衝，之後 `-15%/s`）➔ 撐滿瞬間爆出 `6.0m` 清場擊退＋1.2s 暈眩，並觸發 1 次免費三選一（至少 1 張藍以上詞條）。
* **2. 536 火山黑日・古代火盆（`evt_ancient_brazier`）開發規格**：
  * **開局即全圖生成 `6 座`**：進入戰鬥場景初始化階段，使用最小間距取樣在 `WALKABLE` 區擺放 `6 座` 火盆，強制滿足**任意兩座間距 `≥ 32m`** 且**距玩家出生點 `≥ 22m`**（若地形狹小取樣逾 50 次則逐步放寬至 `24m` 保底）。
  * **小地圖與畫面標記**：6 座火盆開局起全程於小地圖與視野邊緣顯示**綠色古代火盆圖示**（不限時熄滅）；點燃並打完強化菁英後移除該座圖示。
  * **觸發與獎勵**：距火盆 `≤ 22m` 啟動局部暗化（保留角色周身 `7m` 可視光圈）；於 `3.5m` 圈累計駐留 `2.0s` 點燃 ➔ 驅散黑霧並於 `8～10m` 生成 1 隻**火盆強化菁英**（HP＝當下普通菁英 `2.2×`，頭頂火冠標記，存活期間鎖定其餘 5 座火盆不可開）。
  * **擊殺必給獎勵**：① 必掉 1 件藍以上永久裝備或該階段精煉礦；② 呼叫 `run_progression.grant_instant_levels(2)` 讓玩家**立即直升 `+2` 局內等級**（依序彈出 2 次升級三選一，同步觸發 2 次升級回血與每級 +3% 總傷）。
* **3. 逃竄金袋侏儒（`evt_greed_gnome`）開發規格**：
  * **每局固定 3 階段共刷 `3 隻`**：第 1 隻 `150s～210s`（`02:30～03:30`）、第 2 隻 `360s～420s`（`06:00～07:00`）、第 3 隻 `555s～615s`（`09:15～10:15`）；若遇頭目生成窗則自動延後 `20s`，災主戰前 `45s` 起停止生成。
  * **數值、打擊次數制與控制免疫**：移速 **`6.5 m/s`**、攻擊力 **`0`**；**不計 HP 改採固定打擊次數制（`hit_count: 5`）**——任何玩家普攻／技能／投射物命中不論傷害多高皆扣 `1` 格，**命中滿 `5` 下即爆死**（血條顯示為 5 格發光金盾格）；設有 **`0.25s` 受擊無敵間隔**（防止單幀多段技直接秒爆，且每次受擊觸發驚跳動畫額外噴 1 串局內碎銀）；新增旗標 `immune_knockback: true`、`immune_hard_cc: true`（暈眩／凍結無效）、`min_slowed_speed: 4.0`（緩速下限 `4.0 m/s`）。
  * **AI 狀態機**：
    * `FLEE`：計算遠離玩家之向量，並於前方 `120°` 內向「鄰近怪物密度最高之可行走格」加權偏移（導引玩家切進怪堆追殺），遇 `SOLID`/`CLIFF` 自動切線滑行；每 `1.2s` 於腳下丟出 1 串局內碎銀。
    * `TAUNT`：當 `dist(gnome, player) >= 8.0m` 且冷卻滿 `4.5s`，原地急煞面朝玩家播放 `0.8s` 拍屁股嘲諷動作與音效（不移動，供玩家開衝刺／瞬移拉近爆發）。
    * `PORTAL_ESCAPE`：存活計時達 `25.0s` 時於前方 `10m` 展開發光傳送門並直衝向門；達 `30.0s` 跳入傳送門播放大笑音效後移除（無懲罰）。
  * **擊殺香檳噴獎**：`30.0s` 內歸零時向四周隨機拋物線噴出：① 局內大量碎銀（等同 8 隻菁英）＋ **局外碎銀 `120 × Tier`**（直接進結算）；② **`2～3` 件當前地圖 Tier 永久裝備**，強制限定品質池 **`藍 60% / 紫 30% / 橘 10%`**（完全排除白／綠，吃發現率指數偏移）；③ **獨立擲 `3%` 機率**掉落 1 張當前地圖隨機魔物卡（池權重：一般怪卡 85%／頭目卡 14%／災主卡 1%）。

### M-48｜怪物亡語調整：`mob_mud_crawler`（灰泥爬行者）死亡爆泥坑
* **現況**：`data/monsters/ashen_marches.json` 中 `mob_mud_crawler` 僅具接觸傷害與 `puddle_haste`（踩進地圖既有水坑加速），陣亡無亡語。
* **實作規格**：
  * 於 `data/monsters/ashen_marches.json` 為 `mob_mud_crawler` 加入 `on_death: {"type": "slow_pool", "radius": 2.0, "duration": 3.0, "player_speed_factor": 0.65, "counts_as_puddle": true}`。
  * `EnemyManager` 在該怪死亡時於其 XZ 座標生成 1 灘黑泥貼花＋冒泡粒子（`r = 2.0m`, `3.0s`，同場設安全池上限如 `24` 灘，超出複用最舊的以保效能）。
  * `player.gd` 移動計算檢核是否位於任一泥坑內，若在內則乘上 **`×0.65`** 緩速（離開後 `0.3s` 消除；不影響衝刺／瞬移位移距離）；同時標記 `counts_as_puddle: true` 使周圍其他灰泥爬行者踩入亦能觸發 `puddle_haste`。

### M-49｜2 轉大賢者星界秘術 `am_auto_cast` 改為常駐被動技能（開發實作規格）
* **現況**：舊企劃將 `am_auto_cast` 設計為主動 `buff` 技能（CD 18s、持續 8s、佔主動技能欄），現正式改版為**常駐被動引擎**。
* **資料與觸發邏輯**：
  * 天賦 `tal_am_auto_cast`（R2 C2，綠框 1 點）由 `type: "skill"` 改為 **`type: "passive", "passive": "passive_auto_cast"`**；**不加入本局升級三選一技能池、不佔用玩家 5 格主動技能欄、無冷卻時間**。
  * **視覺表現**：玩家進場時若已點出 `tal_am_auto_cast`，於角色背後／腳下常駐掛載旋轉金色多重星界魔法陣特效（`GPUParticles3D` / 旋轉貼圖環）；觸發主動技聯動時播放 `0.4s` 魔法陣加速爆亮＋星環擴散波。
  * **Hook 1（100% 同步基礎矢｜僅限主體普攻）**：於 `game/combat/basic_attack.gd` 每次發射**主體 `mg_basic`**（**二重詠唱產生的額外普攻不二次觸發**，避免 100% 二詠造成雙倍乘法膨脹）後，若角色擁有 `passive_auto_cast`，**`100%` 觸發**自 `[mg_fire_bolt, mg_frost_bolt, mg_einherjar_bolts]` 中輪替（或等權隨機）施放 1 次基礎矢：
    * **發數同步規則**：讀取玩家當下 `mg_basic` 的實際發射發數 `basic_count`（`1 + C03 投射物卡片數`），將本次自動施放的基礎矢發數／擊數**強制覆寫為 `basic_count`**（例：普攻為 4 發魔力彈 ➔ 自動射出 **4 發** 火矢／冰矢／英靈彈；發射方向鎖定普攻同目標，**免詠唱、不進 CD、不須該技在主動欄**）。
    * **傷害繼承規則**：若玩家本局恰好已學並升級該基礎矢，則繼承其傷害詞條與品質加成；若未學則採該技能 Lv.1 基礎倍率（均受 `tal_am_autocast_rate` 的自動基礎矢傷害 `+10%/級` 與角色面板 MATK／元素／爆擊／持續傷加成）。
  * **Hook 2（3% 免費觸發本局主動技能｜僅限主體普攻）**：每次**主體 `mg_basic`** 發動（每次施放判 1 次、二重詠唱不重複判），擲 `rng` 判定 **`3% + tal_am_autocast_rate × 1.5%`**（滿級 `7.5%`）：
    * 成功時，從玩家**當局主動欄（1～5 格）已選定的非純被動主動技能**中隨機抽選 1 招，以該技能當前完整等級與神祇效果**免詠唱（0s）、不消耗／不重置其原本冷卻**，朝普攻目標／落點免費施放 1 次！
    * **防無限迴圈鐵則**：由 `passive_auto_cast` 觸發出的所有基礎矢與主動技能皆標記 `is_auto_cast: true`，絕不再度觸發 `passive_auto_cast`；金框 `tal_am_eternal_orbit` 僅於二重詠唱或 Hook 2 主動技聯動成功時觸發（並設 `1.5s` 內置冷卻），賦予下一次主動技免詠唱且必爆。

### M-50｜2 轉終局平衡重調與大賢者招牌大招倍數／範圍大強化（開發實作規格）
* **背景**：經全 99 終局極致機體 DPS 量化稽核，原 2 轉六流派單體落差達 `8.4×`（星界過高、聖誓單王崩盤、大賢者大招群傷輸近戰），以下 4 塊調整已定案同步至 `classes.md` 與 `equipment_cards_items.md`：
* **1. 聖誓重裝單體救援＋護甲轉傷升級**：
  * `rb_holy_shield`（`ChainBehavior` 擴充 `solo_bounce: true, solo_bounce_ratio: 0.6, solo_bounce_max: 6`）：搜尋下一跳目標時，若 `chain_range (7.0m)` 內無其他可跳敵人，盾牌飛回玩家身上再折返撞擊原目標（每次折返傷害為基礎 `60%` 並同樣觸發 `2.2m` 聖光漣漪），**單次施放最多折返 `6` 次**（即首次 `100%`＋折返 6 次 × `60%` ＝ `4.6×`，穩打單王又不搶走刺客輸出王座）。
  * `tal_rb_immortal_aegis`（不朽聖軀）：每 `1` 點固定護甲使聖屬性技能傷害額外 `+1.2%`；破盾 `5.0m` 聖光震波傷害公式改為 `1.5 × ATK + 35 × 固定護甲`（走標準聖屬性傷害管線，吃爆擊與聖傷倍率）。
  * `rb_valkyrie_bulwark`（女武神壁壘）：受擊反傷波公式改為 `1.6 × ATK + 12.0 × 固定護甲`（吃聖傷與爆擊）。
* **2. 六大 2 轉金框終局價值拉齊與混傷／爆發節制**：
  * `tal_am_soul_harvest`（萬魂收割）：統計場上凋零單位時，若目標為頭目或災主，改以 `該目標暗影凋零層數 × 2` 計入收割層數（單挑災主 10 層凋零即穩吃 20 層：`+30% MATK`／`+30 急速`）。
  * `tal_am_elemental_clash`（元素災變）：震波升級為半徑 `5.0m`、`2.4 × MATK`，立即結算目標剩餘燃燒／凍傷總傷的 `30%`（不清除層數）並施加 `3s` 元素易傷 `+15%`。
  * `tal_rb_mirror_edge`（殘影追擊）：重演斬擊倍率由 `0.45` 調為 `0.30`；`rb_einherjar_haste`（英靈疾刃）基礎 CD 改為 `28.0s` 且設 `ignore_global_haste: true`（冷卻僅吃 `C02` 技能冷卻卡，避免高急速永動覆蓋）。
  * `tal_rb_int_power`（魔劍轉化）：裝備 ATK 鏡像賦予 MATK 由 `20/40/60%` 收斂至 `15/30/45%`；STR/INT 互轉由 `+1.0/級` 調為 `+0.8/級`。
* **3. 2 轉多發／多段神祇設發數封頂（防 Lv.10 平方膨脹）**：
  * `god_kari`（+1道/3層，上限+3，傷+12%/層）、`god_jord`（+1段/3層，上限+3，傷+15%/層）、`god_vali`（+1段/3層，上限+3，傷+12%/層）、`god_hodr`（+1斬/2層，上限+5）、`god_forseti`（+1跳/2層，上限+5）、`god_logi`（+1波/3層，上限+3，傷+18%/層）、`god_hel`（+1發/3層，上限+3，傷+16%/層）、`god_jormungandr`（+1跳/2層，上限+5）、`god_mani`（+1段/3層，上限+3）、`god_frigg`（+1把/2層，上限+5，傷+12%/層）。
* **4. 大賢者招牌大招不降 CD，全面強化基礎傷害與超大基礎範圍**：
  * `am_earth_spike`：`1.80/1.55/1.55×`（4.90×）、半徑 `4.5/6.8/9.0m`（CD 5.5s／詠唱 5.5s）。
  * `am_meteor_storm`：`2.40×/波`（5 波 12.0×）、每波半徑 `6.2m`（CD 9.5s／詠唱 8.0s）。
  * `am_gravity_well`：`1.05×/跳＋內爆 3.5×`（14.0×）、半徑 `8.5m`（CD 10.0s／詠唱 7.0s）。
  * `am_hel_vortex`：`1.05×/跳`（10 跳 10.5×）、半徑 `8.0m`（CD 9.5s／詠唱 6.5s）。
  * `am_bifrost_starfall`：`1.90/1.65/1.65×`（5.20×）、半徑 `5.0/7.2/9.5m`（CD 6.0s／詠唱 6.0s）。

### M-51｜溢位爆傷轉換公式 ＋ 1 轉守護／冰系／奧術平衡重調（開發實作規格）
* **背景**：經全 99 滿 VIT 極致機體稽核，1 轉六流派原本單體落差高達 `11.73×`（奧術過強、守護與冰系落後、必爆與超額爆率在終局歸零溢位），落實以下 4 組改動後 1 轉落差收斂至 `3.58×`（群體 `2.08×`）：
* **1. 全域公式：溢位爆擊率轉換爆擊傷害（`core/formulas.gd`）**：
  * 計算本次直接命中之未封頂爆擊率 `raw_crit = panel_crit + skill_crit_bonus + (1.0 if guaranteed_crit else 0.0)`；
  * 實際觸發爆擊率仍為 `min(1.0, raw_crit)`，但超出 `1.0` 的溢位部分 **`excess = max(0.0, raw_crit - 1.0)`** 自動以 **`1 : 1.5`** 併入本次爆擊倍率：`effective_crit_mult = base_crit_mult + excess * 1.5`。
  * 受益對象：1 轉冰法 `碎冰`（100% 滿爆下必爆直接獲得 `+150%` 爆傷！）、劍士 `提爾` 神祇、`破陣`、`終章必爆`、`星環永動` 與所有堆高爆率之構築，從前期強到終局絕不浪費。
* **2. 1 轉劍士・守護輸出強化（`data/skills/swordsman/`、`data/talents/swordsman.json`）**：
  * `sw_shield_slam`（盾牌猛擊）：基礎 CD 由 `6.0s` 降至 **`4.5s`**；傷害公式由 `1.8 × ATK` 改為 **`2.4 × ATK + 3.0 × shield_def + 25.0 × fixed_armor`**；自帶正面 `2.5m` 重盾震擊波及（裝 `god_vidar` 維達時震擊範圍擴至 `4.0m` 起再每層 `+10%` 範圍／`+25%` 傷害）。
  * `sw_endure`（霸體）：持續期間新增「荊棘反震光環」，玩家每次受擊（含被護盾吸收）向半徑 `3.5m` 爆發物理震波 **`1.2 × ATK + 15.0 × fixed_armor`**（內置冷卻 `0.4s`，吃堅城與爆擊）。
  * `tal_sw_citadel`（堅城金框）：維持每 1 點固定護甲全傷 `+3.5%`，額外增加 `basic_armor_bonus: 18.0`（普攻揮砍命中附加 `18.0 × fixed_armor` 基礎物理傷，吃爆擊與所有傷害倍率）。
* **3. 1 轉法師・奧術單體下調 ＆ `mg_basic` 多發同目標衰減（`game/combat/basic_attack.gd`、`data/skills/mage/`）**：
  * `mg_basic`（魔力彈）：同一輪施放之多發追蹤魔力彈命中**同一敵人**時，第 `1` 發造成 `100%` 傷害，第 `2` 發起每發造成 **`65%`** 傷害（例：4 發對單王合計 `2.95×` 而非 `4.0×`；貫穿至**不同**敵人時仍維持 `100%` 不衰減！）。
  * `mg_einherjar_bolts`（英靈彈）：單發倍率由 `1.10` 調降為 **`0.85`**、基礎 CD 由 `2.8s` 調高為 **`3.4s`**；`god_odin`（奧丁）追加彈數由 `+3` 調為 **`+2`**（每層傷害 `+8%` 不變）。
  * `tal_mg_overload`（奧能過載金框）：新增內置觸發冷卻 **`icd: 0.8s`**（避免高急速＋二詠下無限重置冷卻）。
* **4. 1 轉法師・冰系全面拉高（`data/skills/mage/`、`data/draft/gods.json`、`game/enemies/enemy_statuses.gd`）**：
  * `mg_frost_bolt`（冰矢）：每擊倍率 `0.70 → 0.90`（3 擊共 `2.70×`）。
  * `mg_frost_nova`（冰霜新星）：倍率 `0.60 → 1.40`、基礎半徑 `4.0m → 5.0m`。
  * `mg_blizzard`（暴風雪）：每跳倍率 `0.45 → 0.75`（初始 8 跳 `6.0×`）、基礎半徑 `3.5m → 4.8m`；`god_skadi`（絲卡蒂）每層傷害由 `+10%` 升至 **`+15%`**。
  * `frostbite`（凍傷滿 10 層寒霜碎裂波）：明確賦予基礎倍率 **`1.5 × MATK`**（`r=2.5m`，可觸發碎冰必爆與溢位爆傷）。

---

## 九、後續實作這些修改時的標準驗證指令（防踩坑提醒）

每次落地上述任一項目後，記得依本案規範執行：

```powershell
# 1. 同步中文名稱與說明到翻譯表
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/sync_strings.gd

# 2. 更新調參指南與調參工作台快照（改到 schema 或 data 欄位時必跑）
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/gen_balance_guide.gd
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/build_workbench.gd

# 3. 跑全套格式、schema、規範閘門與單元／整合測試
.\tools\check.ps1

# 4. 若刻意重定平衡基準（例如挑釁改 0.5、普攻開二詠、移除長矛／符文書後），重跑平衡報告並視情況重凍快照
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/balance_report.gd
D:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/freeze_baseline.gd
```
