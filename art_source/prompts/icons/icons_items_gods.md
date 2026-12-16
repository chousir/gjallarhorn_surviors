# 全部圖示表 參考圖 Prompt 規劃書（技能、異常、道具、神祇、特權、配件、裝備 5 套、天賦（含 2 轉）、成就、小地圖）

> 階段 8 WP8.1、WP8.2 用。**全專案的 2D 圖示都在這份**（原 `icons_skills.md` 的兩張技能表已搬進來當 S-1、S-2，舊檔不用了）。風格一律以 S-1（`skill_sw_sheet_01_v1.png`）定稿為準。
> 依據：`data/skills/swordsman/*.json`、`data/skills/mage/*.json`（21 個技能，長矛貫刺已刪）、`data/classes/swordsman.json`、`mage.json`（被動 `passive_cleave`、衝刺與瞬移閃避）、`autotest/status_showcase.gd`（8 種異常）、`data/combat/elements.json`（屬性色）、`docs/design/05-art-direction.md` 第 2.1、7 節、`data/draft/run_items.json`（靈藥 10、祝福 10、料理 6）、`data/economy/potions.json`、`data/economy/loot.json`、`refine.json`（4 階礦石）、`data/draft/gods.json`（21 位）、`data/draft/privileges.json`（5 種特權）、`data/pets.json`（配件 4 件）、`data/equipment/weapons.json`、`armor.json`（第 1 套 14 件）、`equipment_cards_items.md` 第 1.3 節（5 套 × 14 件）、`data/talents/swordsman.json`、`mage.json`（1 轉 6 條分支）、`data/progression/achievements.json`（13 項）、`data/monsters/statuses.json` 與 `zh_TW.csv`（玩家異常）、`ui/hud/minimap_hud.gd`、`shared_events_loot.md`（掉落物與拾取物的 3D 樣子）、`player_samples.md`（劍士鋼盔、古木法杖、鳶盾）、`docs/plans/phase-08-art-2d-audio.md` WP8.1、WP8.2；2 轉另依 `classes.md` 第 4.1.3～4.2.4 節（2 轉 18 技能、12 神祇、6 條天賦分支共 108 節點）與 `MODIFY.md` M-21～M-23、M-44、M-49、M-50。
> 使用者 2026-12-13 確認：技能兩張 4×4、空格放異常、閃避也做圖示；**異常狀態圖示是「玩家被怪物上的異常」**（顯示在玩家頭像下的增益列，怪物身上的異常不用圖示）；技能表併進這份、舊檔不用；道具與神祇圖示放同一份；裝備 5 套與其他所有圖示也放進來；神祇用圓章半身像；玩家中毒另畫綠色圖示。2026-12-14 要寫 2 轉圖示（S-3、S-4、T-7～T-12）。
> **總數：28 張 4×4 圖示表、431 個圖示**（技能、閃避、被動與異常 50（含 2 轉技能 18）、道具 48、神祇與特權配件 42（含 2 轉神祇 12）、裝備 70、天賦 190（含 2 轉 96）、成就與異常 16、小圖示 15）；空格照填「空白暗色格」，切圖時跳過。
> **和 3D 模型一致**：掉在地上的東西（碎銀、碎銀袋、魂晶、烤肉、磁鐵、限時藥水、礦石、寵物蛋、盧恩殘頁、魔物卡片）圖示照 `shared_events_loot.md` 的模型樣子畫；第 1 套的闊劍、巨劍、古木法杖、鳶盾、鐵盔照已做的模型畫，玩家在背包看到的和地上撿到的是同一個東西。

> **做法：【2D】**　只生圖、不建模。用 Gemini 生整張 4×4，`tools/icons/` 切格、置中、縮到 128 × 128。

## 檔案存放位置

| 表 | 內容 | 原始圖（`%EG_ART_SOURCE%/icons_raw/`） | 切好後 |
| --- | --- | --- | --- |
| S-1 | 劍士 10 技能＋被動橫掃＋衝刺＋4 異常（定風格） | `skill_sw_sheet_01_v1.png` | `assets/icons/skills/<ID>.png`（異常 assets/icons/status/） |
| S-2 | 法師 11 技能＋瞬移＋4 異常 | `skill_mg_sheet_01_v1.png` | `assets/icons/skills/<ID>.png`（異常 assets/icons/status/） |
| S-3 | 2 轉：盧恩劍士 9 技能＋大賢者 7 技能 | `skill_2nd_sheet_01_v1.png` | `assets/icons/skills/<ID>.png` |
| S-4 | 2 轉：大賢者 2 技能＋2 轉神祇 12 | `skill_2nd_sheet_02_v1.png` | `assets/icons/skills/<ID>.png`（神祇 assets/icons/gods/） |
| I-1 | 靈藥 10＋料理 6 | `item_sheet_01_v1.png` | `assets/icons/items/<ID>.png` |
| I-2 | 祝福 10＋限時藥水 3＋戰場拾取 3 | `item_sheet_02_v1.png` | `assets/icons/items/<ID>.png` |
| I-3 | 貨幣、精煉礦石、寵物蛋與收藏 | `item_sheet_03_v1.png` | `assets/icons/items/<ID>.png` |
| G-1 | 轉化神祇 12＋財富神祇 3 | `god_sheet_01_v1.png` | `assets/icons/gods/<ID>.png` |
| G-2 | 祝福神祇 6＋抽選特權 5＋寵物配件 4 | `god_sheet_02_v1.png` | `assets/icons/gods/<ID>.png`（特權 assets/icons/ui/、配件 assets/icons/pets/） |
| E-1 | 第 1 套　灰燼遠征套組（T1～T2） | `gear_sheet_01_v1.png` | `assets/icons/gear/<ID>.png` |
| E-2 | 第 2 套　霜鍛冥鐵套組（T3～T4） | `gear_sheet_02_v1.png` | `assets/icons/gear/<ID>.png` |
| E-3 | 第 3 套　巨岩盧恩套組（T5～T6） | `gear_sheet_03_v1.png` | `assets/icons/gear/<ID>.png` |
| E-4 | 第 4 套　星淵虹鋼套組（T7～T8） | `gear_sheet_04_v1.png` | `assets/icons/gear/<ID>.png` |
| E-5 | 第 5 套　黃昏終誓套組（T9～T10） | `gear_sheet_05_v1.png` | `assets/icons/gear/<ID>.png` |
| T-1 | 劍士・武器分支（16） | `talent_sw_sheet_01_v1.png` | `assets/icons/talents/<ID>.png` |
| T-2 | 劍士・狂怒分支（15） | `talent_sw_sheet_02_v1.png` | `assets/icons/talents/<ID>.png` |
| T-3 | 劍士・守護分支（15） | `talent_sw_sheet_03_v1.png` | `assets/icons/talents/<ID>.png` |
| T-4 | 法師・火系分支（16） | `talent_mg_sheet_01_v1.png` | `assets/icons/talents/<ID>.png` |
| T-5 | 法師・冰系分支（16） | `talent_mg_sheet_02_v1.png` | `assets/icons/talents/<ID>.png` |
| T-6 | 法師・奧術分支（15）＋霜徑 | `talent_mg_sheet_03_v1.png` | `assets/icons/talents/<ID>.png` |
| T-7 | 2 轉盧恩劍士・盧恩銘刃（16） | `talent_rb_sheet_01_v1.png` | `assets/icons/talents/<ID>.png` |
| T-8 | 2 轉盧恩劍士・極速劍影（16） | `talent_rb_sheet_02_v1.png` | `assets/icons/talents/<ID>.png` |
| T-9 | 2 轉盧恩劍士・聖誓重裝（16） | `talent_rb_sheet_03_v1.png` | `assets/icons/talents/<ID>.png` |
| T-10 | 2 轉大賢者・災厄元素（16） | `talent_am_sheet_01_v1.png` | `assets/icons/talents/<ID>.png` |
| T-11 | 2 轉大賢者・冥界咒術（16） | `talent_am_sheet_02_v1.png` | `assets/icons/talents/<ID>.png` |
| T-12 | 2 轉大賢者・星界秘術（16） | `talent_am_sheet_03_v1.png` | `assets/icons/talents/<ID>.png` |
| M-1 | 成就 13＋缺的玩家異常狀態 3 | `misc_sheet_01_v1.png` | `assets/icons/achievements/<ID>.png`（異常 assets/icons/status/） |
| M-2 | 小地圖標記 9＋天賦武器角標 4＋職業徽 2 | `misc_sheet_02_v1.png` | `assets/icons/ui/<ID>.png` |

> 重生的版本把 `v1` 改 `v2`，舊的留著。

## 生成方式

1. **先生 S-1（劍士技能表）**：貼「共用段」＋「S-1 的提示詞」，不附圖。生好先給我看，**你確認風格**後，這張就是之後每一張的風格參考。
   S-2（法師技能表）：上傳 S-1 定稿，貼「參考圖那一句」＋「共用段」＋「S-2 的提示詞」。
2. **道具表 1（I-1）當道具類樣品**（WP8.1 要一張道具樣品表）：上傳 S-1，貼「參考圖那一句」＋「共用段」＋「I-1 的提示詞」。生好先給我看，**你確認風格**後才量產其他表。
3. 其他表：上傳 S-1，再加該類別第一張定稿（道具 I-1、神祇 G-1、裝備 E-1、天賦 T-1）當第二張參考；每張表上面會寫要附哪幾張。貼法同上。
4. 建議順序：S-1 → S-2 → I-1 → I-2、I-3 → G-1 → G-2 → E-1 → T-1 → 其餘天賦 → S-3 → S-4 → T-7～T-12 → E-2～E-5 → M-1 → M-2。里程碑 A 只用到第 1 套裝備，E-2～E-5 可以晚點生。2 轉在 DEMO 只做天賦介面，S-3、T-7～T-12 要生；S-4 的 2 轉神祇 DEMO 用不到，但第 1、2 格技能要用。
5. 只有 1～3 格不好：先整張重生一次；還是不好，把那幾格的描述換進一張新表重生（其他格照抄），只取那幾格。
6. 不要在提示詞裡加任何現有遊戲、作品或畫家的名字。

## 圖案與配色規則

| 類別 | 共通樣子（同類一眼看出是同一類） | 用色 |
| --- | --- | --- |
| 靈藥（elx_） | 細長軟木塞玻璃瓶、瓶頸綁皮繩，液體裡浮一個符號 | 每瓶液體一個顏色，不重複 |
| 料理（dish_） | 木盤、木碗、木板上的北歐料理，暖色爐火光 | 食物本色 |
| 祝福（bls_） | 皮繩吊的圓形石符，上面刻一個發光符號 | 符號發光色照效果 |
| 限時藥水（pot_） | 三種共用同一個瓶子（深色蠟封、麻繩、小皮牌），只換液體色 | 藍綠／白金／銀 |
| 貨幣、礦石、蛋、殘頁、卡片 | 照 3D 模型的樣子，單一物件置中 | 礦石 4 階照 R-1b；蛋 4 款照 R-2b；魂晶藍 → 綠 → 紅（照程式） |
| 轉化神祇（12） | 圓章裡的半身像（圓章是圖案，不是外框），**金色**邊；芬里爾之血、尤彌爾之息畫象徵物 | 主色照該神對應技能的屬性 |
| 財富神祇（3） | 同上，**綠金**邊 | 暖金 |
| 祝福神祇（6） | 同上，**銀色**邊 | 冷銀 |
| 抽選特權（priv_） | 簡單青銅符號，跟卡片有關 | 青銅 |
| 寵物配件（acc_） | 單一小物件 | 配件本色 |
| 裝備（eq_） | 一件裝備單獨、三分之四角度；武器斜放；**不畫品質光**（品質由介面框顯示） | 每套一個底色：灰燼暖褐、霜藍、岩石赭金、紫虹、黑金餘燼 |
| 天賦（tal_） | 一個符號；「鑽研」節點＝技能圖案外圍一圈細盧恩光環；核心節點更華麗、金光 | 每分支一個底色：武器鋼金、狂怒血紅、守護青銅、火橘、冰藍、奧術淡金白；2 轉：盧恩銘刃青綠盧恩光、極速劍影冷銀藍、聖誓重裝白金聖光、災厄元素土黃赭、冥界咒術暗紫、星界秘術夜藍星金 |
| 成就（ach_） | 圓形青銅盾心浮雕一個場景 | 低階青銅、中階銀、最高階金 |
| 玩家異常狀態（S-1、S-2 各 4 個，M-1 3 個） | 只畫一個符號（顯示約 32 像素） | 照 `statuses.json` 顏色 |
| 小地圖、天賦角標、職業徽（M-2） | **扁平、高對比、幾乎沒紋理**，20 像素也看得懂 | 照各自說明 |

### 技能表 S-1～S-4 的配色（照 `elements.json`）

| 屬性 | 主色 | 用在 |
| --- | --- | --- |
| 無屬性（物理） | 鋼灰配暖金（`d8d8d0` 加金） | 劍士多數技能、橫掃、衝刺 |
| 無屬性（魔法） | 淡金白靈光 | 魔力彈、英靈彈、瞬移 |
| 火 | 橘紅 `ff7a2a` | 烈焰爆斬、火系 4 個、燃燒 |
| 水（冰） | 冰藍 `7fd0ff` | 冰系 3 個、凍傷、凍結、緩速 |
| 風（雷） | 淡青白 `b8f0d8` | 連鎖閃電、雷霆風暴、2 轉銘文裂空斬 |
| 地 | 土黃赭 `c8a050` | 2 轉地脈裂震、約頓裂地崩岩、重力塌縮場 |
| 聖 | 白金聖光 `fff0a0` | 2 轉迴旋聖盾、聖裁十字陣、女武神壁壘、彩虹橋星落、浮空星刃陣 |
| 流血 | 暗紅 | 狂擊、嗜血連斬的血、流血 |
| 暗（凋零） | 紫 `a060ff` | 暗影凋零、2 轉噬魂幽槍、冥河疫病印、赫爾暗影渦流 |

> 異常狀態圖示是玩家被怪物上的異常，在增益列上很小（約 32 像素），所以圖案比技能更簡單、只用一個符號；層數由介面疊數字，不畫在圖上。

> 天賦節點的框（一般／綠／金）、裝備卡片的品質框都由 WP8.3 介面主題做，圖示本身不畫框。

---

## 共用段（每張都貼）

```text
A sheet of 16 square game icons arranged in a strict 4 by 4 grid on a flat, very dark charcoal background (#111111). Every icon is the same size, perfectly aligned in rows and columns, with a clear empty gap between icons and an empty margin around the whole sheet. No text, no numbers, no letters, no borders or frames around the icons, no rounded corners.
Each icon is a square tile with its own dark, muted, softly lit background filling the tile.
Style: painterly but realistic dark-fantasy art with a Norse setting; real materials (forged steel, leather, stone, ice, fire, storm light), not cartoon, not flat vector. Each icon has one bold central motif that reads clearly at 64 pixels, a strong silhouette, dramatic rim light, and a single dominant accent color. Consistent lighting direction (top-left) and consistent level of detail across all 16. No characters' full faces unless described, no logos.
Original designs, not based on any existing game or artwork.
Square 1:1 image, highest resolution available.
The 16 icons, in reading order from top-left (row 1 is icons 1-4, row 2 is icons 5-8, and so on):
```

> 參考圖那一句（S-1 以外每張都加在共用段最前面）：

```text
Use the attached icon sheet ONLY as the style reference: match its painting style, lighting, level of detail, background darkness and grid layout exactly. Do not copy its motifs.
```

> 貼法：〔參考圖那一句〕＋〔共用段〕＋〔該表的提示詞〕。該表提示詞第一段是這一類的共通規則，後面是 16 格。

## 表 S-1　技能表 1（定全部風格）：劍士 10 技能＋被動橫掃＋衝刺＋4 異常（`skill_sw_sheet_01_v1.png`）

> 附圖：**不附圖**（這張定這份所有圖示表的風格）。切好後放 `assets/icons/skills/`；異常狀態放 `assets/icons/status/`。不用貼「參考圖那一句」。

| 格 | ID | 名稱 | 屬性 | 圖案 |
| --- | --- | --- | --- | --- |
| 1 | `sw_basic` | 揮砍（普攻） | 物理 | 闊劍揮出一道短銀弧 |
| 2 | `sw_bash` | 狂擊 | 物理＋流血 | 重劍往下劈，撞擊爆光帶血花 |
| 3 | `sw_flame_burst` | 烈焰爆斬 | 火 | 劍插地，一圈火焰往外炸開 |
| 4 | `sw_sword_wave` | 劍氣斬 | 物理 | 三道銀白新月劍氣扇形飛出 |
| 5 | `sw_whirlwind` | 旋風斬 | 物理 | 俯看一圈旋轉的劍刃颳成鋼色旋風 |
| 6 | `sw_berserk_roar` | 狂戰怒吼 | 物理 | 大鬍子戰士張口怒吼，身後紅橘怒氣 |
| 7 | `sw_blood_flurry` | 嗜血連斬 | 物理＋流血 | 三道交錯紅色斬痕，血滴往回流 |
| 8 | `sw_provoke` | 挑釁 | 物理 | 鐵手套勾指挑釁，金色衝擊波往內收 |
| 9 | `sw_endure` | 霸體 | 物理 | 弓身持守的戰士，金色岩石般護罩彈開碎片 |
| 10 | `sw_shield_slam` | 盾牌猛擊 | 物理 | 圓盾往前猛砸，金色鋸齒震波 |
| 11 | `passive_cleave` | 橫掃（普攻被動） | 物理 | 一道寬平的半圓劍弧 |
| 12 | `dodge_dash` | 衝刺（閃避） | 物理 | 戰士剪影往前衝刺，速度線與揚塵 |
| 13 | `status_bleed` | 流血 | 暗紅 | 一道深傷口滴三滴血 |
| 14 | `status_stun` | 暈眩 | 金 | 裂開的頭盔，上方繞一圈金色火花 |
| 15 | `status_vulnerable` | 易傷 | 紅 | 胸甲碎裂，裂縫透紅光 |
| 16 | `status_slow` | 緩速 | 灰藍 | 沉重鐵球鐐銬拖在地上 |

```text
1. a single broadsword mid-slash leaving a short, clean silver arc; steel grey with a warm gold glint on the edge.
2. a heavy sword chopping straight down, a bright white-gold impact burst at the point of the blow and a spray of dark red blood droplets.
3. a sword plunged point-down into cracked ground, a ring of orange-red fire exploding outward from the blade.
4. three pale silver crescent blades of force flying forward in a fan, each leaving a thin streak; steel white with a faint warm edge.
5. a ring of spinning sword blades seen from above, blurred into a whirlwind of steel with gold motion streaks.
6. the head of a bearded Norse warrior roaring with his mouth wide open, a fierce red-orange aura of rage flaring behind him.
7. three fast crossing slash marks in deep red, with droplets of blood being drawn back along the slashes toward the viewer.
8. a steel gauntlet beckoning with two fingers, surrounded by a golden shockwave ring contracting inward.
9. a braced armored warrior in a low stance, wrapped in a dome of golden, stone-like aura; small dark shards bounce off it.
10. a round wooden shield with an iron boss slamming forward, a jagged golden shock ring bursting from its face.
11. a single wide, flat half-circle arc of a sword sweep, bright silver with a gold edge, cutting across the whole tile.
12. a dark warrior silhouette dashing forward low to the ground, long motion streaks behind and a burst of kicked-up dust.
13. one simple symbol: a deep cut with three dark red blood droplets falling from it.
14. one simple symbol: a dented, cracked iron helmet with a small ring of golden sparks circling above it.
15. one simple symbol: a steel breastplate split by a jagged crack, red light glowing through the crack.
16. one simple symbol: a heavy iron ball and chain shackle, cold grey-blue, dragging on the ground.
```

---

## 表 S-2　技能表 2：法師 11 技能＋瞬移＋4 異常（`skill_mg_sheet_01_v1.png`）

> 附圖：附 S-1 定稿。切好後放 `assets/icons/skills/`；異常狀態放 `assets/icons/status/`。

| 格 | ID | 名稱 | 屬性 | 圖案 |
| --- | --- | --- | --- | --- |
| 1 | `mg_basic` | 魔力彈（普攻） | 魔法無屬性 | 淡金白光球拖著彎曲尾巴追擊 |
| 2 | `mg_fire_bolt` | 火矢 | 火 | 三支火焰箭斜斜落下 |
| 3 | `mg_fire_ball` | 火球術 | 火 | 一顆咆哮的大火球，核心亮白 |
| 4 | `mg_fire_wall` | 火牆 | 火 | 地上豎起一道直的高火牆 |
| 5 | `mg_fire_orbit` | 環繞火焰 | 火 | 三顆小火球繞著中央符文轉 |
| 6 | `mg_frost_bolt` | 冰矢 | 冰 | 三支尖冰錐斜落，拖霜氣 |
| 7 | `mg_frost_nova` | 冰霜新星 | 冰 | 冰晶從中心一圈炸開，地面結霜 |
| 8 | `mg_blizzard` | 暴風雪 | 冰 | 旋轉的風雪雲灑下狂風暴雪 |
| 9 | `mg_einherjar_bolts` | 英靈彈 | 魔法無屬性 | 數支淡金白靈魂長矛，尾端像羽翼 |
| 10 | `mg_chain_lightning` | 連鎖閃電 | 雷 | 鋸齒閃電在三點間連跳 |
| 11 | `mg_thunderstorm` | 雷霆風暴 | 雷 | 暗雲落下多道雷擊打地 |
| 12 | `dodge_blink` | 瞬移（閃避） | 魔法無屬性 | 法師剪影一邊化成光點、另一邊現身 |
| 13 | `status_burn` | 燃燒 | 火 | 焦炭上一朵火焰 |
| 14 | `status_frostbite` | 凍傷 | 冰 | 結霜蔓延的冰晶雪花 |
| 15 | `status_freeze` | 凍結 | 冰 | 透明冰塊裡困著暗影 |
| 16 | `status_poison` | 暗影凋零（程式 ID 是 poison） | 紫 | 枯黑葉子化成紫色暗影煙 |

```text
1. a glowing orb of pale gold-white arcane light streaking forward, its trail curving as if homing in on a target.
2. three arrows made of fire falling diagonally from the top-left, bright orange-red with ember trails.
3. one large roaring fireball flying forward, a white-hot core inside churning orange-red flame.
4. a straight wall of tall orange-red flames rising from cracked ground, seen at a slight angle.
5. three small fireballs circling around a softly glowing gold rune in the center, linked by a faint ring of flame.
6. three sharp ice shards falling diagonally from the top-left, ice blue with trails of frost mist.
7. a burst of jagged ice crystals exploding outward in a ring from a single bright point, the ground around it frozen white-blue.
8. a dark swirling storm cloud pouring heavy, driving snow and hail at a slant, icy blue and white.
9. several pale gold-white spectral spears flying upward in a spread, each with a faint trail shaped like a feathered wing.
10. a jagged pale mint-white lightning bolt jumping between three bright points in a zigzag chain.
11. a dark storm cloud with several pale mint-white lightning bolts striking the ground at once, small flashes where they hit.
12. a robed mage silhouette dissolving into pale gold-white sparks on the left and reappearing in a flash on the right.
13. one simple symbol: a single orange-red flame rising from a glowing charred ember.
14. one simple symbol: an ice-blue frost crystal with white frost creeping outward from it.
15. one simple symbol: a solid block of clear pale-blue ice with a dark shape trapped inside.
16. one simple symbol: a withered black leaf crumbling into curling violet shadow smoke.
```

---

## 表 S-3　技能表 3（2 轉）：盧恩劍士 9 技能＋大賢者 7 技能（`skill_2nd_sheet_01_v1.png`）

> 附圖：附 S-1 與 S-2 定稿（畫法、光線一樣，但 2 轉技能畫得更大器、更亮）。切好後放 `assets/icons/skills/`。
> 依據：`classes.md` 第 4.1.3、4.2.3 節（技能 ID、屬性、特效演出）。2 轉技能的天賦節點（綠框「學會…」）和天賦樹頂端的初始技能都直接用這裡的圖示。

| 格 | ID | 名稱 | 屬性 | 圖案 |
| --- | --- | --- | --- | --- |
| 1 | `rb_rune_slash` | 銘文裂空斬 | 風 | 三道寬幅青色盧恩月牙劍氣往前飛 |
| 2 | `rb_earth_quaker` | 地脈裂震 | 地 | 符文劍插地，三圈金色地裂衝擊波 |
| 3 | `rb_wyrm_breath` | 焚世龍息斬 | 火 | 劍刃前噴出龍形火焰橫掃 |
| 4 | `rb_sword_dance` | 劍舞千影 | 物理 | 銀藍殘影劍氣繞成一圈風暴 |
| 5 | `rb_phantom_blitz` | 瞬影背刺斬 | 物理 | 目標剪影背後五道交叉閃切、暗銀影爆 |
| 6 | `rb_einherjar_haste` | 英靈疾刃 | 物理（增益） | 舉劍背後展開金色英靈雙翼、狂風斬氣 |
| 7 | `rb_holy_shield` | 迴旋聖盾（持盾） | 聖 | 旋轉飛出的聖光鳶盾、金色軌跡 |
| 8 | `rb_sacred_cross` | 聖裁十字陣 | 聖 | 天降直貫天際的金色聖光十字 |
| 9 | `rb_valkyrie_bulwark` | 女武神壁壘 | 聖 | 女武神光翼合成護盾穹頂 |
| 10 | `am_earth_spike` | 約頓裂地崩岩 | 地 | 裂開的大地噴出巨大岩晶尖刺 |
| 11 | `am_meteor_storm` | 焚天隕石雨 | 火 | 數顆巨型火隕從天墜落 |
| 12 | `am_gravity_well` | 重力塌縮場 | 地 | 星淵黑洞把碎岩往中心吸 |
| 13 | `am_soul_lance` | 噬魂幽槍 | 暗 | 三支紫色冥界光槍拖著靈魂尾跡 |
| 14 | `am_plague_sigil` | 冥河疫病印 | 暗 | 紫黑盧恩死印在幾點之間連鎖 |
| 15 | `am_hel_vortex` | 赫爾暗影渦流 | 暗 | 紫黑漩渦捲著怨魂與紫雷 |
| 16 | `am_bifrost_starfall` | 彩虹橋星落 | 聖 | 天降七彩極光柱、星塵衝擊環 |

```text
These are advanced SECOND-TIER skills: same painting style, lighting and level of detail as the reference sheets, but grander in scale and more radiant, with fine Norse rune engraving on weapons and shields. Each skill uses the single accent color stated.
1. three wide crescent blades of pale mint-cyan (#b8f0d8) wind energy flying forward in a spread, each etched with glowing teal Norse runes.
2. a rune-engraved sword plunged into cracked ground, three rings of earth-ochre (#c8a050) shockwave and golden cracks bursting outward, rock chips flying.
3. a rune sword sweeping sideways, a huge torrent of orange-red fire shaped like a roaring dragon's head pouring from its edge.
4. a swirling ring of dozens of silver-blue ghostly afterimage blades crossing in a whirlwind; steel and cold silver, no other strong color.
5. a dark silhouette of a target with five bright silver slash lines crossing behind it and a burst of dark silver shadow at the center.
6. a raised sword with a pair of radiant golden spirit wings unfolding behind it, sharp wind streaks rushing past.
7. a kite shield made of holy white-gold light (#fff0a0) spinning through the air, leaving a curved golden trail.
8. a towering cross of white-gold holy light (#fff0a0) driving down from the sky into the ground, light rays spreading.
9. a pair of luminous white-gold winged shapes curving together into a protective dome of holy light.
10. huge jagged spikes of rock crystal erupting from split ground, earth-ochre (#c8a050) with dust and stone fragments.
11. several giant flaming meteors falling diagonally from the top-left, orange-red with long burning tails.
12. a dark star-filled black hole with an earth-ochre (#c8a050) rim, rocks and debris spiraling into its core.
13. three long violet (#a060ff) spectral spears flying forward in parallel, ghostly soul trails behind them.
14. a large purple-black rune sigil glowing above, linked to smaller copies of itself by violet (#a060ff) chains of mist.
15. a huge violet (#a060ff) vortex swirling inward, pale ghostly faces and small purple lightning inside it.
16. a vast pillar of rainbow aurora light descending from the sky with a white-gold (#fff0a0) core, a ring of stardust bursting where it lands.
```

---

## 表 S-4　技能表 4（2 轉）：大賢者 2 技能＋2 轉轉化神祇 12（`skill_2nd_sheet_02_v1.png`）

> 附圖：附 S-1 與 G-1 定稿（第 1、2 格照技能表，第 3～14 格照神祇圓章）。切好後技能放 `assets/icons/skills/`、神祇放 `assets/icons/gods/`。
> 依據：`classes.md` 第 4.1.3、4.2.3 節（每流派 2 位神祇）、`MODIFY.md` M-23、M-50。2 轉神祇只在轉職後的局內出現，**DEMO 用不到**；第 1、2 格 DEMO 天賦介面要用，所以這張還是要生。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `am_auto_cast` | 秘法自動詠唱（常駐被動） | 多層旋轉金色魔法陣，射出火、冰、淡金三色小矢 |
| 2 | `am_astral_blades` | 浮空星刃陣 | 七把黃金星界光劍扇形懸浮 |
| 3 | `god_kari` | 卡里（暴風巨人）→ 銘文裂空斬 | 狂風鬚髮的風暴巨人；淡青 |
| 4 | `god_jord` | 嬌德（大地女神）→ 地脈裂震 | 頭戴岩石與青苔的大地女神；土黃 |
| 5 | `god_vali` | 瓦利（復仇之神）→ 劍舞千影 | 年輕凶狠的復仇神、雙刃；鋼銀 |
| 6 | `god_hodr` | 霍德爾（盲眼戰神）→ 瞬影背刺斬 | 雙眼蒙布的戰神、短刃；暗銀 |
| 7 | `god_forseti` | 佛賽提（正義之神）→ 迴旋聖盾 | 金斧與天秤的正義之神；白金 |
| 8 | `god_sol` | 蘇爾（太陽女神）→ 聖裁十字陣 | 背後日輪的太陽女神；白金暖光 |
| 9 | `god_bergelmir` | 貝爾格米爾（巨岩始祖）→ 約頓裂地崩岩 | 岩石皮膚的古巨人；土黃 |
| 10 | `god_logi` | 洛吉（原初野火）→ 焚天隕石雨 | 全身是火的野火化身；橘紅 |
| 11 | `god_hel` | 赫爾（冥界女王）→ 噬魂幽槍 | 半邊蒼白半邊枯骨的冥界女王；紫 |
| 12 | `god_jormungandr` | 耶夢加得（塵世巨蛇）→ 冥河疫病印 | （象徵）咬住自己尾巴的巨蛇環；紫 |
| 13 | `god_mani` | 瑪尼（月之神）→ 彩虹橋星落 | 背後銀月的月之神；銀白與虹彩 |
| 14 | `god_frigg` | 弗麗嘉（織命天后）→ 浮空星刃陣 | 手持紡錘、金線的天后；星金 |
| 15 | — | （空格） | — |
| 16 | — | （空格） | — |

```text
Cells 1-2 are advanced skill icons drawn like the first reference sheet, grander and more radiant. Cells 3-14 are god icons drawn like the second reference sheet: each is a round carved medallion (the medallion is the motif inside the tile, not a frame around the tile) holding a half-length portrait of the god, facing the viewer or three-quarter, with a GOLD medallion rim and an accent in the stated element color. Non-human entries show a symbol instead of a portrait.
1. several layered rings of a golden magic circle spinning behind each other, three small bolts shooting out of it: one orange-red fire, one ice-blue (#7fd0ff), one pale gold-white.
2. seven long golden swords made of starlight floating in a fan formation, points aimed forward, faint white-gold (#fff0a0) glow and tiny stars.
3. a storm giant with wild hair and beard blown by wind, gusts swirling around him; pale mint-cyan (#b8f0d8) accent.
4. an earth goddess crowned with stones and moss, calm and strong; earth-ochre (#c8a050) accent.
5. a young fierce avenger god with a twin blade held ready, a hard stare; steel and cold silver accent.
6. a war god with his eyes covered by a wrapped cloth, holding a short blade, calm and deadly; dark silver accent.
7. the god of justice holding a golden axe, a small balance scale behind him; white-gold (#fff0a0) accent.
8. the sun goddess with a blazing sun wheel behind her head; warm white-gold (#fff0a0) accent.
9. an ancient giant whose skin is cracked rock, mossy beard like stone; earth-ochre (#c8a050) accent.
10. a living wildfire in the shape of a man, his whole body made of flame; orange-red accent.
11. the queen of the underworld, one half of her face pale and beautiful, the other half withered bone; violet (#a060ff) accent.
12. SYMBOL, no portrait: a giant serpent coiled in a ring biting its own tail, venom mist rising; violet (#a060ff) accent.
13. the moon god with a large silver moon behind him, faint rainbow light at its edge; silver-white accent.
14. the queen of the gods spinning golden thread on a spindle, small stars in the thread; star-gold accent.
15. an empty plain dark tile.
16. an empty plain dark tile.
```

---

## 表 I-1　道具表 1（定風格樣本）：靈藥 10＋料理 6（`item_sheet_01_v1.png`）

> 附圖：附 S-1 定稿（`skill_sw_sheet_01_v1.png`）。切好後放 `assets/icons/items/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `elx_crit` | 爆擊靈藥 | 細長瓶、淡金液體、一顆尖銳四芒星 |
| 2 | `elx_damage` | 傷害靈藥 | 火橘液體、兩把交叉小劍 |
| 3 | `elx_hp` | 生命靈藥 | 深紅液體、繩結愛心 |
| 4 | `elx_crit_damage` | 爆擊傷害靈藥 | 多角厚瓶、白金液體、星星炸成碎片 |
| 5 | `elx_discovery` | 驚喜靈藥 | 藍綠液體、一把小鑰匙 |
| 6 | `elx_dot` | 持續傷害靈藥 | 病綠液體、三滴往下滴 |
| 7 | `elx_evasion` | 迴避靈藥 | 淡風綠旋轉液體、一根羽毛 |
| 8 | `elx_cast` | 詠唱靈藥 | 深藍液體、旋轉盧恩圓環 |
| 9 | `elx_area` | 範圍靈藥 | 青色液體、往外擴的同心圈 |
| 10 | `elx_armor` | 護甲靈藥 | 鋼灰金屬液體、小圓盾 |
| 11 | `dish_str` | 熊肉燉鍋 | 鐵鍋熊肉塊燉菜冒煙 |
| 12 | `dish_agi` | 烤鹿肉串 | 木籤烤鹿肉、焦邊 |
| 13 | `dish_vit` | 燕麥濃粥 | 木碗濃粥、一塊奶油 |
| 14 | `dish_int` | 蜂蜜黑麥麵包 | 黑麥麵包淋蜂蜜、蜂蜜棒 |
| 15 | `dish_dex` | 煙燻鮭魚 | 木板上的煙燻鮭魚片 |
| 16 | `dish_luk` | 越橘果醬餅 | 小圓餅抹紅色越橘果醬 |

```text
Elixir icons (cells 1-10): each is a tall narrow corked glass vial with a leather cord at the neck, filled with glowing liquid of the stated color, with one simple glowing symbol floating inside the liquid. Dish icons (cells 11-16): hearty Norse food on rustic wooden plates, bowls or boards, warm hearth-light, steam where hot.
1. pale gold liquid, a single sharp four-pointed star glint inside; the thinnest, tallest vial of all.
2. fiery orange liquid with two tiny crossed swords inside.
3. deep crimson liquid with a small heart shape tied from a knot of light.
4. a heavy faceted bottle (not a thin vial) of white-gold liquid with a star bursting into sharp shards inside.
5. turquoise liquid with a small glowing old key inside.
6. sickly green liquid with three glowing droplets dripping down inside.
7. pale wind-green swirling liquid with a drifting feather inside.
8. deep blue liquid with a small spinning ring of runes inside.
9. cyan liquid with concentric rings spreading outward inside.
10. metallic steel-grey liquid with a tiny round shield emblem inside.
11. a small black iron pot of thick bear-meat stew with big chunks of meat, steaming.
12. two skewers of grilled venison on wooden sticks, charred edges.
13. a wooden bowl of thick oat porridge with a melting pat of butter and a wooden spoon.
14. a dark rye loaf drizzled with golden honey, a wooden honey dipper beside it.
15. a fillet of smoked salmon on a cedar plank with a sprig of dill.
16. a small round flat cake topped with bright red lingonberry jam.
```

---

## 表 I-2　道具表 2：祝福 10＋限時藥水 3＋戰場拾取 3（`item_sheet_02_v1.png`）

> 附圖：附 S-1 與道具表 1 定稿。切好後放 `assets/icons/items/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `bls_damage` | 傷害祝福 | 石符刻交叉雙劍、橘光 |
| 2 | `bls_regen` | 回復祝福 | 石符刻新芽、綠光 |
| 3 | `bls_haste` | 冷卻祝福 | 石符刻沙漏、藍光 |
| 4 | `bls_lifesteal` | 吸血祝福 | 石符刻獠牙與血滴、紅光 |
| 5 | `bls_double_cast` | 二重詠唱祝福 | 石符刻兩個重疊盧恩圈、亮藍 |
| 6 | `bls_harvest` | 豐收祝福 | 石符刻麥束與碎銀、金光 |
| 7 | `bls_cast` | 詠唱祝福 | 石符刻單一旋轉盧恩圈、深藍 |
| 8 | `bls_area` | 範圍祝福 | 石符刻同心圈、青光 |
| 9 | `bls_range` | 射程祝福（劍士） | 石符刻長長延伸的劍、銀光 |
| 10 | `bls_wisdom` | 智慧祝福 | 石符刻貓頭鷹羽毛與小石板、淡金 |
| 11 | `pot_discovery` | 洞察藥水 | 同一款深色蠟封圓瓶（麻繩小皮牌）、藍綠液體、睜開的眼 |
| 12 | `pot_xp` | 歷練藥水 | 同款瓶、白金液體、往上的星點 |
| 13 | `pot_silver` | 聚財藥水 | 同款瓶、銀色液體、舊銀幣旋轉 |
| 14 | `magnet` | 磁鐵 | 黑鐵馬蹄形磁石、兩端拋光鋼帽、彎處兩道繩結紋，吸著舊銀幣與藍色魂晶 |
| 15 | `meat` | 烤肉 | 粗骨烤腿肉、焦脆深褐外皮、骨頭露出、冒熱氣 |
| 16 | `chest` | 寶箱 | 鐵條木箱、蓋子半開、金光 |

```text
Blessing icons (cells 1-10): each is a round carved rune-stone amulet hanging from a leather cord, with one carved symbol glowing in the stated color. Timed potion icons (cells 11-13): all three use the SAME round glass potion bottle with a cork under a dark wax seal, tied with twine and a small leather tag (the in-game pickup bottle); only the liquid color and the small symbol inside change. Cells 14-16 are battlefield pickups.
1. carved crossed swords glowing fiery orange.
2. a carved sprouting leaf glowing soft healing green.
3. a carved hourglass glowing cool blue, sand running fast.
4. a carved fang with a drop of blood, glowing dark red.
5. two overlapping carved rune circles glowing bright blue.
6. a carved sheaf of wheat with small silver coins, glowing gold.
7. a single carved spinning rune circle glowing deep blue.
8. carved concentric rings glowing cyan.
9. a carved sword with a long glowing trail extending far beyond its tip, glowing silver.
10. a carved owl feather over a small rune tablet, glowing pale gold.
11. turquoise liquid with a glowing open eye symbol inside.
12. white-gold liquid with small stars rising upward inside.
13. liquid silver with small old silver coins swirling inside.
14. a thick horseshoe-shaped lodestone of dark iron, its two arms ending in polished steel caps, two raised bands of knot pattern on the curve, with faint blue-white pull lines drawing in old silver coins and small blue soul gems.
15. a big roasted leg of meat on a thick bone, crisp dark-brown skin with charred edges, the bone end sticking out clearly, a little steam.
16. an iron-banded wooden treasure chest with the lid half open and warm gold light spilling out.
```

---

## 表 I-3　道具表 3：貨幣、精煉礦石、寵物蛋與收藏（`item_sheet_03_v1.png`）

> 附圖：附 S-1 與道具表 1 定稿。切好後放 `assets/icons/items/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `silver` | 碎銀 | 三枚疊在一起的舊銀幣（偏灰、帶黑垢） |
| 2 | `silver_pouch` | 碎銀袋（局外） | 鼓起的皮錢袋、袋口繩綁住、前面散三枚舊銀幣 |
| 3 | `soul_shard_t1` | 魂晶（小） | 一顆小藍色切面寶石、淡淡盧恩刻痕 |
| 4 | `soul_shard_t2` | 魂晶（中） | 較大的綠色切面寶石、盧恩較亮 |
| 5 | `soul_shard_t3` | 魂晶（大） | 最大的紅色切面寶石、盧恩發金光 |
| 6 | `marks` | 盟約印記 | 青銅代幣壓著誓約繩結紋、穿皮繩 |
| 7 | `ore_bog_iron` | 粗鍛灰燼礦（T1） | 灰燼色岩塊裂開、暗鏽褐鐵礦脈 |
| 8 | `ore_star_iron` | 深淵赤鐵礦（T2） | 近黑岩塊、深紅鐵礦脈帶金屬光 |
| 9 | `ore_thunder_giant` | 雷紋巨人礦（T3） | 淡灰花崗岩、閃電分叉狀藍白礦脈 |
| 10 | `ore_void_relic` | 星淵神骸礦（T4） | 紫黑岩塊、深紫晶礦脈與淡色星點 |
| 11 | `egg_pet_raven` | 寵物蛋：幼渡鴉 | 草窩裡的深石板灰蛋、細碎風暴藍斑點 |
| 12 | `egg_pet_wolf` | 寵物蛋：幼狼 | 草窩裡的淡灰蛋、像狼毛的深灰條紋 |
| 13 | `egg_pet_goat` | 寵物蛋：小山羊 | 草窩裡的奶油色蛋、像羊角的褐色螺旋紋 |
| 14 | `egg_pet_squirrel` | 寵物蛋：松鼠信使 | 草窩裡的暖紅褐蛋、小橡實形斑點 |
| 15 | `rune_page` | 盧恩殘頁 | 燒焦邊的厚皮紙、半捲在骨雕短軸上、一排排深色盧恩 |
| 16 | `card` | 魔物卡片 | 暗銅框厚卡、四角繩結紋、上緣小凸片；淡羊皮紙色面板中央刻 ᛉ 盧恩並鑲暗銅、下方空白名牌 |

```text
Currency and material icons: each is one clear object, centered.
1. a small stack of three old worn silver coins, greyish silver with dark grime in the stamped knot pattern.
2. a fat bulging leather coin pouch tied shut at the neck with a cord, three old grey-black silver coins spilled in front of it.
3. one small faceted blue crystal gem with a faint carved rune and a soft inner glow.
4. a larger faceted green crystal gem with a brighter carved rune and inner glow.
5. the largest faceted red crystal gem with a glowing gold rune inside, clearly the most precious of the three.
6. a bronze token stamped with a Norse oath knot, threaded on a short leather strap.
7. a chunky lump of ash-grey rock split open on one side, showing thick angular veins of dull rust-brown iron.
8. a chunky lump of near-black rock split open, showing thick angular veins of deep red iron with a dark crimson metallic sheen.
9. a chunky lump of pale grey granite split open, showing pale blue-white veins branching like lightning.
10. a chunky lump of dark violet-black rock split open, showing veins of deep violet crystal with tiny pale star specks.
11. a dark slate-grey egg with fine storm-blue speckles, standing in a small nest ring of dry twigs and straw.
12. a pale grey egg with darker grey streaks like wolf fur, standing in a small nest ring of dry twigs and straw.
13. a cream egg with brown spiral bands like a goat horn, standing in a small nest ring of dry twigs and straw.
14. a warm russet-brown egg with small acorn-shaped spots, standing in a small nest ring of dry twigs and straw.
15. a thick torn leaf of old vellum with burnt ragged edges, half rolled around a short carved bone rod, the open part showing rows of dark carved runes.
16. one thick monster card like a small plaque, face up: a raised frame of dark aged bronze with knot ornaments in the corners and a small tab on the top edge; a pale worn parchment-colored panel with one large Algiz rune (an upright fork shape) carved deep and inlaid with dark bronze; a blank name strip below. No text.
```

---

## 表 G-1　神祇表 1：轉化神祇 12＋財富神祇 3（`god_sheet_01_v1.png`）

> 附圖：附 S-1 定稿。切好後放 `assets/icons/gods/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `god_tyr` | 提爾（處刑之神）→ 狂擊 | 缺右手的嚴肅戰神、鐵盔、持劍；血紅 |
| 2 | `god_surtr` | 蘇爾特（焚世者）→ 嗜血連斬 | 火焰巨人、燃燒王冠、火劍；橘紅 |
| 3 | `god_vidar` | 維達（沉默復仇者）→ 盾牌猛擊 | 嘴蒙布巾的沉默神、厚盾；鋼金 |
| 4 | `god_ullr` | 烏勒爾（獵神）→ 劍氣斬 | 毛皮兜帽的獵神、長弓；銀白 |
| 5 | `god_heimdall` | 海姆達爾（守望者）→ 挑釁 | 金牙守望者、吹號角；金 |
| 6 | `god_fenrir_blood` | 芬里爾之血 → 旋風斬 | （象徵）巨狼張口、斷鍊、血滴 |
| 7 | `god_loki` | 洛基（詭計之神）→ 環繞火焰 | 狡笑的神、火焰般頭髮；橘 |
| 8 | `god_baldr` | 巴德爾（光明）→ 火球術 | 俊美發光的年輕神、光環、手托火球；淡金 |
| 9 | `god_skadi` | 絲卡蒂（凜冬女神）→ 暴風雪 | 冬之女神、雪白毛皮、獵弓、飄雪；冰藍 |
| 10 | `god_ymir` | 尤彌爾之息 → 冰霜新星 | （象徵）巨大冰裂石口吐出寒氣圈 |
| 11 | `god_odin` | 奧丁（眾神之父）→ 英靈彈 | 獨眼老神、寬邊帽、肩上渡鴉；淡金白 |
| 12 | `god_thor` | 索爾（雷神）→ 雷霆風暴 | 紅鬍雷神、舉錘、閃電；淡青 |
| 13 | `god_njord` | 尼約德（海與財富之神） | 海藻般鬍鬚的海神、船首與金幣 |
| 14 | `god_freyr` | 弗雷（豐收之神） | 麥穗冠的豐收神、金色野豬 |
| 15 | `god_fulla` | 芙拉（掌管寶匣的女神） | 金髮帶的女神、捧小寶匣 |
| 16 | — | （空格） | — |

```text
God icons: each is a round carved medallion (the medallion is the motif inside the tile, not a frame around the tile) holding a half-length portrait of the god, painted in the same realistic style, facing the viewer or three-quarter. Medallion rim color shows the kind: cells 1-12 transformation gods have a GOLD rim with an accent in the stated element color; cells 13-15 fortune gods have a GREEN-GOLD rim. Non-human entries show a symbol instead of a portrait.
1. the stern one-handed war god, his right arm ending at the wrist, iron helmet, holding a sword in his left hand; blood-red accent.
2. a fire giant with a crown of flames and a burning sword; orange-red accent.
3. the silent avenger god, his mouth covered by a wrapped cloth, a heavy shield on his arm; steel and gold accent.
4. the hunter god in a fur hood holding a longbow; silver-white accent.
5. the watchman god with gleaming gold teeth, raising a great curved horn; bright gold accent.
6. SYMBOL, no portrait: the open jaws of a giant wolf with a broken chain and droplets of blood; dark red accent.
7. the sly trickster god with a crooked grin and hair like flickering flames; fire-orange accent.
8. the radiant young god of light with a soft halo, holding a fireball in one hand; pale gold and fire-orange accent.
9. the winter goddess in white furs with a hunting bow, snow swirling around her; ice-blue accent.
10. SYMBOL, no portrait: a ring of frozen breath swirling out of a huge ice-cracked stone mouth; ice-blue accent.
11. the one-eyed old father of gods in a wide-brimmed hat, a raven on his shoulder; pale gold-white magic accent.
12. the red-bearded thunder god raising his short-handled hammer, lightning around him; pale cyan lightning accent.
13. the sea and wealth god with a beard like sea-foam, a ship's prow and a few gold coins behind him.
14. the harvest god with a crown of wheat ears, a golden boar beside him.
15. a goddess with a golden band in her hair, holding a small ornate casket.
16. an empty plain dark tile.
```

---

## 表 G-2　神祇表 2：祝福神祇 6＋抽選特權 5＋寵物配件 4（`god_sheet_02_v1.png`）

> 附圖：附 S-1 與神祇表 1 定稿。切好後放 `assets/icons/gods/（特權 assets/icons/ui/、配件 assets/icons/pets/）`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `god_modi` | 摩迪（勇武，STR） | 年輕壯碩戰士、怒目 |
| 2 | `god_hermod` | 赫爾莫德（迅捷信使，AGI） | 翼盔信使、八足馬剪影 |
| 3 | `god_idunn` | 伊登（青春女神，VIT） | 手捧金蘋果的女神 |
| 4 | `god_mimir` | 密米爾（智慧之泉，INT） | 閉眼的智者頭像浮在發光泉水上 |
| 5 | `god_bragi` | 布拉基（詩歌之神，DEX） | 長鬍詩人、豎琴 |
| 6 | `god_norns` | 諾倫（命運三女神，LUK） | 三位蒙紗女子在樹下紡線 |
| 7 | `priv_reroll_all` | 特權：全部重抽 | 三張卡被兩個循環箭頭包住 |
| 8 | `priv_reroll_card` | 特權：單張重抽 | 一張卡加一個循環箭頭 |
| 9 | `priv_banish` | 特權：放逐 | 一張卡被劃一個叉、邊緣燒焦 |
| 10 | `priv_focus` | 特權：聚焦 | 一張卡被瞄準圈框住 |
| 11 | `priv_swap_god` | 特權：換神 | 兩枚神祇圓章互換、交錯箭頭 |
| 12 | `acc_rune_anklet` | 配件：符文腳環（渡鴉） | 刻盧恩的小金屬腳環 |
| 13 | `acc_bone_collar` | 配件：獸骨項圈（狼） | 獸骨串成的皮項圈 |
| 14 | `acc_thunder_saddlebag` | 配件：雷紋鞍袋（山羊） | 繡閃電紋的小鞍袋 |
| 15 | `acc_acorn_pack` | 配件：橡實背包（松鼠） | 塞滿橡實的小背包 |
| 16 | — | （空格） | — |

```text
God icons (cells 1-6): round carved medallion with a half-length portrait like the reference, SILVER rim for blessing gods (the medallion is the motif, not a frame). Draft privilege icons (cells 7-11): simple bronze symbols about choosing cards. Pet accessory icons (cells 12-15): one small item each.
1. a young powerful warrior god with fierce eyes and huge arms.
2. the swift messenger god in a winged helmet, the silhouette of an eight-legged horse behind him.
3. the goddess of youth holding a glowing golden apple.
4. the calm head of a wise old bearded man rising from a glowing well, eyes closed.
5. the poet god with a long beard and a small harp.
6. three veiled women spinning one glowing thread beneath a great tree.
7. three cards surrounded by two circular arrows.
8. one card with a single circular arrow.
9. one card struck through by a cross, its edges burning away.
10. one card inside a focusing target ring.
11. two god medallions swapping places with crossing arrows.
12. a small metal bird anklet engraved with runes.
13. a leather collar strung with carved bone pieces.
14. a small saddlebag embroidered with lightning patterns.
15. a tiny backpack stuffed with acorns.
16. an empty plain dark tile.
```

---

## 表 E-1　裝備表：第 1 套　灰燼遠征套組（T1～T2）（`gear_sheet_01_v1.png`）

> 附圖：附 S-1 定稿；有武器、盾的模型或全身圖時一起附上（只看武器與盾）。切好後放 `assets/icons/gear/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `eq_broadsword` | 鍛鋼闊劍（單手） | 北歐闊劍、分瓣劍首、焦煙皮革握把 |
| 2 | `eq_greatsword` | 雙手巨劍 | 長握把雙手巨劍、直十字護手 |
| 3 | `eq_oak_staff` | 古木法杖 | 彎曲古橡木、三道黃銅環、四叉木爪抓淡藍水晶 |
| 4 | `eq_chain_mail` | 鎖甲 | 鎖子甲短衫、皮革滾邊 |
| 5 | `eq_rune_robe` | 符文法袍 | 亞麻法袍、領口繡盧恩 |
| 6 | `eq_chain_greaves` | 鎖甲護腿 | 鎖子甲護腿、皮綁帶 |
| 7 | `eq_wool_trousers` | 羊毛長褲 | 粗羊毛長褲、綁腿 |
| 8 | `eq_iron_boots` | 鐵靴 | 鐵片鉚接的戰靴 |
| 9 | `eq_leather_boots` | 皮靴 | 繫帶軟皮靴 |
| 10 | `eq_iron_helm` | 鐵盔 | 四片鉚接圓頂開面盔、銅邊繩結紋帶、低脊、無角（同劍士鋼盔模型） |
| 11 | `eq_linen_hood` | 亞麻兜帽 | 亞麻兜帽、邊緣磨損 |
| 12 | `eq_kite_shield` | 鳶盾 | 皮面鳶形盾、鐵邊、小盾帽、交叉鐵條 |
| 13 | `eq_amulet` | 護符 | 皮繩掛的骨雕護符 |
| 14 | `eq_arm_ring` | 臂環 | 北歐扭紋銀臂環 |
| 15 | — | （空格） | — |
| 16 | — | （空格） | — |

```text
Equipment icons for one gear set. Set theme: rough-forged iron, smoke-darkened leather, undyed linen and old oak; worn, practical frontier gear. Each icon shows ONE item alone, at a three-quarter angle, centered and filling the tile, with a faint warm ember-brown tint in the tile background. Do NOT show item quality colors or glows (the game adds quality frames). Weapons diagonal from bottom-left to top-right.
1. a Norse one-handed broadsword with a lobed pommel, short crossguard and smoke-darkened leather grip (same design as the in-game model).
2. a long two-handed greatsword with a straight crossguard and a long leather-wrapped grip.
3. a gnarled dark oak staff with three brass rings, its head split into four root-like prongs holding one pale-blue crystal (same design as the in-game model).
4. a riveted chainmail shirt with leather trim.
5. a long undyed linen robe with a band of embroidered runes at the collar.
6. a pair of chainmail leg guards with leather straps.
7. a pair of rough wool trousers with wrapped leg bindings.
8. a pair of riveted iron-plated boots.
9. a pair of soft laced leather boots.
10. an open-face Norse helmet: a rounded dome of four riveted segments joined by bronze-edged bands with knotwork, a low crest ridge front to back and an engraved brow band; no cheek or nose guard, no horns, no wings (same design as the in-game swordsman helmet).
11. a simple undyed linen hood with worn edges.
12. a kite shield covered in smoke-darkened leather with an iron rim, a small domed boss and two crossing iron straps (same design as the in-game model).
13. a carved bone amulet on a leather cord.
14. a twisted Norse silver arm ring.
15. an empty plain dark tile.
16. an empty plain dark tile.
```

---

## 表 E-2　裝備表：第 2 套　霜鍛冥鐵套組（T3～T4）（`gear_sheet_02_v1.png`）

> 附圖：附 S-1 與裝備表 1 定稿。切好後放 `assets/icons/gear/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `eq_frost_sword` | 寒鋼長劍（單手） | 霜白鋼長劍、青銅護手 |
| 2 | `eq_frost_greatsword` | 霜鐵大劍 | 寬刃霜鐵大劍、刃上冰紋 |
| 3 | `eq_frost_staff` | 冰晶古木杖 | 結霜古木杖、頂端冰晶 |
| 4 | `eq_fjord_scale` | 凍港鱗甲 | 寒鋼魚鱗甲、毛皮領 |
| 5 | `eq_frost_robe` | 霜紋長袍 | 深藍長袍、霜花紋 |
| 6 | `eq_frost_greaves` | 寒鐵護腿 | 寒鐵脛甲、青銅扣 |
| 7 | `eq_frost_trousers` | 寒織長褲 | 厚織長褲、霜紋滾邊 |
| 8 | `eq_frost_boots` | 霜皮戰靴 | 霜皮戰靴、鐵趾 |
| 9 | `eq_fur_boots` | 覆毛軟靴 | 厚毛皮軟靴 |
| 10 | `eq_frost_helm` | 霜鐵戰盔 | 霜鐵開面盔、青銅眉帶 |
| 11 | `eq_mist_hood` | 冥霧兜帽 | 深灰兜帽、邊緣飄冷霧 |
| 12 | `eq_frost_shield` | 冰紋塔盾 | 高塔盾、冰紋浮雕 |
| 13 | `eq_gjoll_ring` | 冥河銀環 | 刻河紋的銀戒 |
| 14 | `eq_rime_charm` | 冰骨護符 | 冰晶包骨的護符 |
| 15 | — | （空格） | — |
| 16 | — | （空格） | — |

```text
Equipment icons for one gear set. Set theme: cold frost-steel with scale patterns, dark river-bronze trim, ice-crystal oak and fur edging. Each icon shows ONE item alone, at a three-quarter angle, centered and filling the tile, with a faint cold frost-blue tint in the tile background. Do NOT show item quality colors or glows (the game adds quality frames). Weapons diagonal from bottom-left to top-right.
1. a long one-handed sword of pale frost-steel with a dark bronze crossguard and frost on the blade.
2. a broad two-handed frost-iron greatsword with ice patterns along the blade.
3. a frosted old wooden staff crowned with a cluster of clear ice crystals.
4. a scale-mail coat of frost-steel scales with a fur collar.
5. a long deep-blue robe embroidered with frost patterns and fur trim.
6. frost-iron leg guards with dark bronze buckles.
7. thick woven trousers with frost-pattern hems.
8. frost-hide war boots with iron toe caps.
9. soft boots wrapped in thick white fur.
10. an open-face frost-iron helmet with a dark bronze brow band.
11. a dark grey hood with cold mist curling from its edge.
12. a tall tower shield with raised ice patterns.
13. a silver ring engraved with flowing river lines.
14. an amulet of bone encased in clear rime ice.
15. an empty plain dark tile.
16. an empty plain dark tile.
```

---

## 表 E-3　裝備表：第 3 套　巨岩盧恩套組（T5～T6）（`gear_sheet_03_v1.png`）

> 附圖：附 S-1 與裝備表 1 定稿。切好後放 `assets/icons/gear/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `eq_crag_sword` | 巨岩符文劍（單手） | 刃上刻盧恩、石紋護手 |
| 2 | `eq_crag_greatsword` | 裂地巨劍 | 厚重如石板的巨劍、裂紋 |
| 3 | `eq_blight_staff` | 世界樹枯枝杖 | 彎曲枯枝杖、金色盧恩 |
| 4 | `eq_rune_plate` | 盧恩重板甲 | 厚板甲、胸口刻大盧恩 |
| 5 | `eq_vana_robe` | 聖林織金袍 | 綠底金線刺繡長袍 |
| 6 | `eq_crag_greaves` | 石紋脛甲 | 石紋脛甲 |
| 7 | `eq_vana_trousers` | 藤紋長褲 | 藤蔓紋長褲 |
| 8 | `eq_crag_boots` | 重鋼踏靴 | 厚底重鋼靴 |
| 9 | `eq_vana_boots` | 林行皮靴 | 葉紋皮靴 |
| 10 | `eq_jotun_helm` | 巨人角盔 | 粗大彎角的厚盔 |
| 11 | `eq_stele_circlet` | 古碑頭冠 | 石碑片組成的頭冠 |
| 12 | `eq_crag_shield` | 石碑重盾 | 像一塊刻字石碑的重盾 |
| 13 | `eq_jotun_seal` | 巨人符印 | 石雕巨人印章 |
| 14 | `eq_vana_bough` | 華納金枝 | 一截金色小樹枝飾品 |
| 15 | — | （空格） | — |
| 16 | — | （空格） | — |

```text
Equipment icons for one gear set. Set theme: giant-carved stone patterns on forged steel, withered-gold rune embroidery, ancient tree-branch staves. Each icon shows ONE item alone, at a three-quarter angle, centered and filling the tile, with a faint stone-ochre and old-gold tint in the tile background. Do NOT show item quality colors or glows (the game adds quality frames). Weapons diagonal from bottom-left to top-right.
1. a one-handed sword with runes cut into the blade and a stone-textured crossguard.
2. a massive slab-like two-handed greatsword with crack patterns like split rock.
3. a twisted withered branch staff wrapped in faded gold runes.
4. a heavy plate cuirass with one large rune carved on the chest.
5. a long green robe embroidered with withered-gold leaf patterns.
6. stone-textured steel shin guards.
7. trousers embroidered with vine patterns.
8. heavy thick-soled steel boots.
9. soft leather boots with leaf patterns.
10. a thick helmet with two heavy curved horns.
11. a circlet made of small carved stone tablets.
12. a heavy shield shaped like a carved rune stele.
13. a heavy stone seal carved with a giant's face.
14. a small golden branch charm with tiny leaves.
15. an empty plain dark tile.
16. an empty plain dark tile.
```

---

## 表 E-4　裝備表：第 4 套　星淵虹鋼套組（T7～T8）（`gear_sheet_04_v1.png`）

> 附圖：附 S-1 與裝備表 1 定稿。切好後放 `assets/icons/gear/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `eq_bifrost_sword` | 虹晶符文劍（單手） | 刃中鑲虹色稜晶 |
| 2 | `eq_bifrost_greatsword` | 星淵斬神巨劍 | 黑刃星點、虹光邊 |
| 3 | `eq_prism_staff` | 虹橋稜鏡法杖 | 杖頭大稜鏡散出虹光 |
| 4 | `eq_bifrost_plate` | 虹鋼聖甲 | 鎏金板甲、虹晶嵌件 |
| 5 | `eq_astral_robe` | 星界秘法袍 | 深夜藍長袍、星點刺繡 |
| 6 | `eq_bifrost_greaves` | 光紋戰褲 | 光紋戰褲 |
| 7 | `eq_astral_trousers` | 曜金長褲 | 黑底金線長褲 |
| 8 | `eq_bifrost_boots` | 星鐵長靴 | 星鐵長靴 |
| 9 | `eq_astral_boots` | 星紋軟靴 | 星紋軟靴 |
| 10 | `eq_warden_helm` | 守望者鋼盔 | 鎏金高冠盔 |
| 11 | `eq_seer_crown` | 預言者額冠 | 額冠中央一顆眼形寶石 |
| 12 | `eq_prism_shield` | 稜鏡光盾 | 稜鏡盾面 |
| 13 | `eq_mimir_sigil` | 密米爾泉印 | 泉水紋的鎏金印章 |
| 14 | `eq_void_pendant` | 星淵晶墜 | 黑色星點水晶墜 |
| 15 | — | （空格） | — |
| 16 | — | （空格） | — |

```text
Equipment icons for one gear set. Set theme: gilded wisdom-well metal with rainbow-bridge prism crystal inlays and high-contrast star patterns. Each icon shows ONE item alone, at a three-quarter angle, centered and filling the tile, with a faint violet and prismatic tint in the tile background. Do NOT show item quality colors or glows (the game adds quality frames). Weapons diagonal from bottom-left to top-right.
1. a one-handed sword with a line of rainbow prism crystals set along the blade.
2. a two-handed greatsword with a dark star-speckled blade and a rainbow-lit edge.
3. a staff topped with a large prism that splits light into rainbow rays.
4. a gilded plate cuirass with prism crystal inlays.
5. a midnight-blue robe embroidered with stars and constellations.
6. armored leg guards traced with glowing light lines.
7. black trousers with bright gold thread patterns.
8. tall boots of star-iron with prism studs.
9. soft boots with star patterns.
10. a gilded high-crested watchman's helmet.
11. a thin circlet with an eye-shaped gem at the center.
12. a shield with a faceted prism face catching rainbow light.
13. a gilded seal engraved with a well and flowing water.
14. a pendant of black crystal full of tiny stars.
15. an empty plain dark tile.
16. an empty plain dark tile.
```

---

## 表 E-5　裝備表：第 5 套　黃昏終誓套組（T9～T10）（`gear_sheet_05_v1.png`）

> 附圖：附 S-1 與裝備表 1 定稿。切好後放 `assets/icons/gear/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `eq_twilight_sword` | 諸神黃昏劍（單手） | 黑金劍、刃上餘燼 |
| 2 | `eq_twilight_greatsword` | 弒神大劍 | 巨大黑刃、龍鱗護手 |
| 3 | `eq_idavollr_staff` | 伊達沃爾樹心杖 | 樹心木杖、頂端金色火焰核心 |
| 4 | `eq_oath_plate` | 終誓黑金板甲 | 黑金龍鱗板甲 |
| 5 | `eq_core_robe` | 焚界大賢者袍 | 黑紅長袍、金色焰紋 |
| 6 | `eq_oath_greaves` | 噬龍護腿 | 龍牙裝飾護腿 |
| 7 | `eq_core_trousers` | 神紋長褲 | 神紋刺繡長褲 |
| 8 | `eq_oath_boots` | 終末戰靴 | 黑金尖趾戰靴 |
| 9 | `eq_core_boots` | 樹心儀靴 | 樹紋儀式靴 |
| 10 | `eq_einherjar_helm` | 英靈戰冠 | 黑金翼冠盔 |
| 11 | `eq_fate_crown` | 織命賢者冠 | 金線編織的頭冠 |
| 12 | `eq_oath_shield` | 不朽誓約大盾 | 黑金大盾、誓約繩結 |
| 13 | `eq_fang_charm` | 斷環龍牙墜 | 斷鍊串龍牙 |
| 14 | `eq_horn_emblem` | 號角殘片徽 | 破碎號角殘片做的徽章 |
| 15 | — | （空格） | — |
| 16 | — | （空格） | — |

```text
Equipment icons for one gear set. Set theme: black dragon-scale steel and world-tree core gilding with burning gold, epic end-game quality. Each icon shows ONE item alone, at a three-quarter angle, centered and filling the tile, with a faint black-gold and ember-crimson tint in the tile background. Do NOT show item quality colors or glows (the game adds quality frames). Weapons diagonal from bottom-left to top-right.
1. a one-handed sword of black steel and gold with embers along the blade.
2. a huge two-handed black blade with a dragon-scale crossguard.
3. a staff of world-tree heartwood with a burning golden core at its head.
4. a black-gold dragon-scale plate cuirass.
5. a long black and crimson robe with burning gold flame patterns.
6. leg guards decorated with dragon teeth.
7. trousers embroidered with glowing divine runes.
8. black-gold war boots with pointed steel toes.
9. ceremonial boots with world-tree patterns.
10. a black-gold crowned helmet with small swept wings.
11. a crown woven from golden threads of fate.
12. a large black-gold shield with a carved oath knot.
13. a dragon fang hanging from a broken chain link.
14. a badge made from a broken fragment of a great horn.
15. an empty plain dark tile.
16. an empty plain dark tile.
```

---

## 表 T-1　天賦表 1：劍士・武器分支（16）（`talent_sw_sheet_01_v1.png`）

> 附圖：附 S-1 定稿（技能動作要和技能表同一個樣子）。切好後放 `assets/icons/talents/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_sw_edge` | 鋒刃淬鍊 | 劍刃在磨刀石上、火花 |
| 2 | `tal_sw_bash_study` | 狂擊鑽研 | 狂擊動作＋盧恩圈 |
| 3 | `tal_sw_light_blade` | 輕刃之道（單手劍） | 細長單手劍、輕快流光與羽毛 |
| 4 | `tal_sw_bone_shaker` | 震骨 | 重擊震裂骨頭、金色暈眩星 |
| 5 | `tal_sw_wave_split` | 劍氣分流 | 劍氣斬＋盧恩圈 |
| 6 | `tal_sw_great_blade` | 巨劍之道（雙手劍） | 插地的雙手巨劍、刃尖亮光 |
| 7 | `tal_sw_wide_arc` | 斬界 | 劍弧擴成大圓、往外的波紋 |
| 8 | `tal_sw_burst_study` | 爆焰鑽研 | 烈焰爆斬＋盧恩圈 |
| 9 | `tal_sw_thousand_edges` | 千刃 | 一大扇多道銀色劍氣 |
| 10 | `tal_sw_ember_spread` | 餘燼擴散 | 火圈往外擴、餘燼四散 |
| 11 | `tal_sw_battle_tempo` | 戰技節奏 | 劍與快速流沙的沙漏交叉 |
| 12 | `tal_sw_steel_resonance` | 兵刃共鳴 | 兩把劍相碰、金色震波 |
| 13 | `tal_sw_blade_bleed` | 斷刃深創 | 鋸齒斷刃、暗紅血滴 |
| 14 | `tal_sw_heavy_impact` | 斬血重勢 | 重劍砍向紅色血滴標記 |
| 15 | `tal_sw_flame_edge` | 熾刃共鳴 | 燒紅劍刃、火焰沿刃流動 |
| 16 | `tal_sw_break_formation` | 破陣（金框） | 劍劈碎一排盾牆、金色爆擊星 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint steel-grey and warm gold tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent. Weapon-only talents are drawn like the others (the game adds a small corner badge).
1. a sword blade being honed on a whetstone, bright sparks flying.
2. MASTERY: a heavy sword chopping down with a white-gold impact burst, inside the rune ring.
3. a slim one-handed sword with a light swift streak and a small feather.
4. a heavy blow cracking a bone, a small ring of golden stun stars.
5. MASTERY: a silver crescent blade of force flying forward, inside the rune ring.
6. a massive two-handed greatsword planted in the ground, a sharp glint at its edge.
7. one sword arc widening into a huge circle with ripples spreading outward.
8. MASTERY: a sword plunged into the ground with a ring of fire bursting out, inside the rune ring; orange.
9. a wide fan of many small silver crescent blades.
10. a ring of fire widening outward, embers scattering; orange.
11. a sword crossed with an hourglass whose sand pours fast.
12. two blades touching edge to edge, golden resonance waves pulsing out.
13. a broken jagged blade with droplets of dark red blood.
14. a heavy blade striking down on a glowing red blood-drop mark.
15. a sword blade glowing red-hot, flames running along its edge; orange.
16. CORE: a sword smashing through a wall of shields with a radiant gold critical star burst.
```

---

## 表 T-2　天賦表 2：劍士・狂怒分支（15）（`talent_sw_sheet_02_v1.png`）

> 附圖：附 S-1 與天賦表 1 定稿（技能動作要和技能表同一個樣子）。切好後放 `assets/icons/talents/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_sw_hawk_eye` | 鷹眼 | 鷹眼、銳利金光 |
| 2 | `tal_sw_swift_cut` | 迅斬 | 短促斬擊、速度線、小沙漏 |
| 3 | `tal_sw_rend` | 裂創 | 爪狀撕裂痕、亮爆擊火花 |
| 4 | `tal_sw_roar_echo` | 戰吼回響 | 怒吼口型往外一圈圈紅色聲波 |
| 5 | `tal_sw_heavy_edge` | 沉刃 | 劍刃掛重鐵塊往下揮 |
| 6 | `tal_sw_blood_harvest` | 嗜殺 | 彎刃收集紅色生命光點 |
| 7 | `tal_sw_whirl_study` | 旋風鑽研 | 旋風斬＋盧恩圈 |
| 8 | `tal_sw_back_to_wall` | 背水 | 背靠石牆的戰士、紅色氣場 |
| 9 | `tal_sw_flurry_study` | 連斬鑽研 | 嗜血連斬＋盧恩圈 |
| 10 | `tal_sw_gale` | 颶風 | 變大的鋼刃龍捲風 |
| 11 | `tal_sw_drink_blood` | 飲血 | 溢出暗紅液體的北歐角杯 |
| 12 | `tal_sw_fleet_step` | 疾風步 | 揚塵皮靴、風紋 |
| 13 | `tal_sw_frenzy` | 狂熱 | 紅眼狂戰士面具、爆擊火花 |
| 14 | `tal_sw_bleed_edge` | 嗜血撕裂 | 鋸齒刃撕開、疊加的血滴標記 |
| 15 | `tal_sw_blood_rage` | 血怒（金框） | 被金焰包住的燃燒紅心 |
| 16 | — | （空格） | — |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint blood-red and rage-orange tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 14) is more ornate, with a radiant GOLD accent. Weapon-only talents are drawn like the others (the game adds a small corner badge).
1. the eye of a hawk with a sharp gold glint.
2. a quick short slash with speed lines and a tiny hourglass.
3. claw-like rending tears with a bright critical spark.
4. red sound rings echoing outward from a roaring mouth.
5. a sword weighted with a heavy iron block, swinging down.
6. a curved blade gathering small red life orbs.
7. MASTERY: a ring of spinning sword blades seen from above, inside the rune ring.
8. a lone warrior with his back to a stone wall, a red aura flaring.
9. MASTERY: three crossing red slashes, inside the rune ring.
10. a huge tornado of wind and steel, wider than the tile.
11. a Norse drinking horn overflowing with dark red liquid.
12. a leather boot kicking up dust with wind streaks.
13. a wild red-eyed berserker mask with critical sparks.
14. a serrated blade tearing, small stacked blood-drop marks.
15. CORE: a blazing red heart wrapped in golden flames.
16. an empty plain dark tile.
```

---

## 表 T-3　天賦表 3：劍士・守護分支（15）（`talent_sw_sheet_03_v1.png`）

> 附圖：附 S-1 與天賦表 1 定稿（技能動作要和技能表同一個樣子）。切好後放 `assets/icons/talents/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_sw_sturdy` | 強健體魄 | 厚實胸甲、紅色生命盧恩 |
| 2 | `tal_sw_provoke_call` | 挑釁號令 | 勾指鐵手套、敵盾上的紅色裂痕 |
| 3 | `tal_sw_iron_skin` | 鐵膚 | 前臂覆滿鉚接鐵片 |
| 4 | `tal_sw_mending` | 復原 | 纏繃帶的手、綠色回復光 |
| 5 | `tal_sw_unmoving` | 不動如山 | 像山一樣的戰士剪影、金色罩 |
| 6 | `tal_sw_shield_wall` | 盾牆（持盾） | 一排重疊的圓盾 |
| 7 | `tal_sw_giant_blood` | 巨人之血 | 巨人拳頭、發光紅色血管 |
| 8 | `tal_sw_daunt` | 威懾 | 角盔往外放大圈金色威壓 |
| 9 | `tal_sw_gathered_wrath` | 聚怒 | 紅色怒氣被吸進握緊的鐵拳 |
| 10 | `tal_sw_slam_study` | 盾擊鑽研（持盾） | 盾牌猛擊＋盧恩圈 |
| 11 | `tal_sw_fortitude` | 堅忍 | 凹痕鐵盔、斷箭散落 |
| 12 | `tal_sw_bulwark` | 盾衛（持盾） | 加厚鐵邊與撐條的鳶盾 |
| 13 | `tal_sw_unbroken` | 不屈 | 裂開但仍直立插地的劍、金光 |
| 14 | `tal_sw_stone_wall` | 堅壁 | 花崗岩塊組成的金色護罩 |
| 15 | `tal_sw_citadel` | 堅城（金框） | 甲片疊成的堡壘塔 |
| 16 | — | （空格） | — |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint bronze and stone-gold tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 15) is more ornate, with a radiant GOLD accent. Weapon-only talents are drawn like the others (the game adds a small corner badge).
1. a broad armored chest with a glowing red vitality rune.
2. a beckoning steel gauntlet beside an enemy shield marked with a red crack.
3. a forearm covered in riveted iron plates like skin.
4. a bandaged hand with a soft green healing glow rising.
5. a mountain peak shaped like an armored warrior, wrapped in a golden dome.
6. a row of overlapping round shields forming a wall.
7. a giant's massive fist with glowing red veins.
8. a fierce helmet radiating a wide golden intimidation ring.
9. red swirling fury being drawn into a clenched gauntlet.
10. MASTERY: a round shield slamming forward with a golden shock ring, inside the rune ring.
11. a dented iron helmet with broken arrows lying around it.
12. a kite shield reinforced with a thick iron rim and bracing.
13. a cracked sword still standing upright in the ground, lit by gold light.
14. a golden dome aura built of granite blocks.
15. CORE: a fortress tower built from stacked armor plates, radiant gold.
16. an empty plain dark tile.
```

---

## 表 T-4　天賦表 4：法師・火系分支（16）（`talent_mg_sheet_01_v1.png`）

> 附圖：附 S-1 與天賦表 1 定稿（技能動作要和技能表同一個樣子）。切好後放 `assets/icons/talents/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_mg_ember_heart` | 焰心 | 掌心上的發光炭心 |
| 2 | `tal_mg_fire_bolt_study` | 火矢鑽研 | 火矢＋盧恩圈 |
| 3 | `tal_mg_staff_way` | 法杖之道（法杖） | 杖頭燃起大火環 |
| 4 | `tal_mg_kindle` | 引燃 | 小火苗點著乾柴 |
| 5 | `tal_mg_blast` | 爆裂 | 火球炸開成大衝擊圈 |
| 6 | `tal_mg_scorch` | 灼燒 | 焦黑地面、殘火一跳一跳 |
| 7 | `tal_mg_fire_ball_study` | 火球鑽研 | 火球＋盧恩圈 |
| 8 | `tal_mg_flame_barrier` | 烈焰屏障 | 又高又長的火牆 |
| 9 | `tal_mg_lingering_fire` | 餘火 | 不熄的餘燼、小沙漏 |
| 10 | `tal_mg_twin_blast` | 連爆 | 兩顆並排飛的火球 |
| 11 | `tal_mg_blazing_ring` | 熾環 | 環繞火球連成更亮的火環 |
| 12 | `tal_mg_fire_path` | 火徑 | 地上一串火焰腳印 |
| 13 | `tal_mg_heat_wave` | 熱浪 | 往外擴散的熱浪扭曲 |
| 14 | `tal_mg_molten_core` | 熔心 | 燃燒目標標記中心的熔核 |
| 15 | `tal_mg_fire_basic` | 火矢普攻 | 手指彈出小火矢 |
| 16 | `tal_mg_wildfire` | 燎原（金框） | 火從一個燃燒目標跳到三個 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint fire-orange (#ff7a2a) tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent. Weapon-only talents are drawn like the others (the game adds a small corner badge).
1. a glowing ember heart floating above an open palm.
2. MASTERY: a bolt of fire flying forward, inside the rune ring.
3. a staff head blazing with a wide halo of fire.
4. a small flame catching on dry kindling, sparks rising.
5. a fireball exploding into a wide shockwave ring.
6. scorched black ground with lingering flames flickering.
7. MASTERY: a large fireball, inside the rune ring.
8. a long tall wall of fire stretching across the tile.
9. dying embers that keep glowing, a small hourglass beside them.
10. two fireballs flying side by side.
11. orbiting fire orbs joined into a brighter blazing ring.
12. a trail of burning footprints on the ground with speed lines.
13. rippling waves of heat spreading outward, the air distorted.
14. a burning target mark with a molten orange core.
15. a mage's hand flicking out a small fire bolt.
16. CORE: fire leaping from one burning shape to three others, ornate gold accents.
```

---

## 表 T-5　天賦表 5：法師・冰系分支（16）（`talent_mg_sheet_02_v1.png`）

> 附圖：附 S-1 與天賦表 1 定稿（技能動作要和技能表同一個樣子）。切好後放 `assets/icons/talents/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_mg_frost_bolt_study` | 冰矢鑽研 | 冰矢＋盧恩圈 |
| 2 | `tal_mg_chill` | 寒意 | 結霜的目標剪影、冷光冰晶 |
| 3 | `tal_mg_frost_mail` | 霜甲 | 結霜的鎖子甲 |
| 4 | `tal_mg_bone_freeze` | 凍骨 | 冰矢命中後凍成冰塊 |
| 5 | `tal_mg_deep_cold` | 極寒 | 冰霜新星圈長出長冰柱 |
| 6 | `tal_mg_ice_ward` | 冰晶護體 | 六角冰晶盾 |
| 7 | `tal_mg_biting_cold` | 刺骨 | 尖冰針刺入、冷霧 |
| 8 | `tal_mg_ice_heart` | 寒冰之心 | 掌心上的冰晶心 |
| 9 | `tal_mg_crack_ice` | 裂冰 | 冰塊裂開透出亮藍光 |
| 10 | `tal_mg_nova_reach` | 新星擴張 | 冰霜新星往外推得更大 |
| 11 | `tal_mg_blizzard_study` | 暴雪鑽研 | 暴風雪雲＋盧恩圈 |
| 12 | `tal_mg_ice_lock` | 冰封 | 冰做的鎖鏈纏繞 |
| 13 | `tal_mg_deep_winter` | 凜冬 | 冬月下的大雪暴 |
| 14 | `tal_mg_bitter_frost` | 凜冽 | 凍住的沙漏 |
| 15 | `tal_mg_frost_basic` | 冰矢普攻 | 手指彈出小冰片 |
| 16 | `tal_mg_shatter` | 碎冰（金框） | 凍結冰塊碎裂、金白爆擊星 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint ice-blue (#7fd0ff) tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent. Weapon-only talents are drawn like the others (the game adds a small corner badge).
1. MASTERY: a sharp ice bolt flying forward, inside the rune ring.
2. a frosted silhouette with a cold blue glint and a sharp ice crystal.
3. a chainmail shirt coated in frost.
4. an ice bolt hitting and freezing into a solid block.
5. a frost nova ring sprouting long icicles.
6. a hexagonal ice-crystal shield.
7. sharp icicle needles piercing, cold mist around them.
8. a crystal heart of ice floating above an open palm.
9. a block of ice cracking with bright blue light inside.
10. a frost nova ring pushing outward, larger than the tile.
11. MASTERY: a swirling blizzard cloud with falling ice, inside the rune ring.
12. a chain made of ice locking around in a loop.
13. a vast snowstorm under a pale winter moon.
14. an hourglass frozen solid, its sand stopped by frost.
15. a mage's hand flicking out a small ice shard.
16. CORE: a frozen block shattering into shards with a bright gold-white critical star.
```

---

## 表 T-6　天賦表 6：法師・奧術分支（15）＋霜徑（`talent_mg_sheet_03_v1.png`）

> 附圖：附 S-1 與天賦表 1 定稿（技能動作要和技能表同一個樣子）。切好後放 `assets/icons/talents/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_mg_focus` | 秘法專注 | 平穩旋轉的發光盧恩圈 |
| 2 | `tal_mg_bolts_study` | 英靈彈鑽研 | 英靈彈＋盧恩圈 |
| 3 | `tal_mg_mana_echo` | 魔力共鳴 | 魔力彈後面跟著回音圈 |
| 4 | `tal_mg_staff_chant` | 法杖詠律（法杖） | 杖頭繞著盧恩音符 |
| 5 | `tal_mg_arc` | 電弧 | 閃電在多個點之間跳 |
| 6 | `tal_mg_host_array` | 英靈列陣 | 一排英靈長矛光彈 |
| 7 | `tal_mg_pierce` | 貫穿魔彈 | 魔彈穿過兩個目標 |
| 8 | `tal_mg_quick_mind` | 迅思 | 快速閃動的盧恩、速度線 |
| 9 | `tal_mg_chain_study` | 連鎖鑽研 | 連鎖閃電＋盧恩圈 |
| 10 | `tal_mg_twin_chant` | 疊詠 | 兩個盧恩圈疊在一起 |
| 11 | `tal_mg_bolt_study` | 秘彈鑽研 | 魔力彈＋盧恩圈 |
| 12 | `tal_mg_storm_study` | 雷暴鑽研 | 雷雲劈閃電＋盧恩圈 |
| 13 | `tal_mg_storm_field` | 雷域 | 黑雲圈下大片雷區 |
| 14 | `tal_mg_arcane_sigil` | 秘紋 | 繁複發光的秘法紋章 |
| 15 | `tal_mg_overload` | 奧能過載（金框） | 過載龜裂的盧恩核心、指針倒轉 |
| 16 | `tal_mg_frost_path` | 霜徑（冰系，放這格） | 雪地上的霜腳印、速度線 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint pale gold-white and pale cyan (#b8f0d8) tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 15) is more ornate, with a radiant GOLD accent. Weapon-only talents are drawn like the others (the game adds a small corner badge).
1. a calm glowing rune circle spinning steadily.
2. MASTERY: ghostly spear-shaped bolts of pale gold light, inside the rune ring.
3. a magic missile followed by echoing duplicate rings.
4. a staff head with rune symbols swirling around it like music.
5. lightning arcing between several points, one extra jump.
6. a row of many ghostly spear bolts lined up.
7. a magic bolt piercing straight through two targets.
8. a spinning rune with quick flashing speed streaks.
9. MASTERY: chain lightning jumping between points, inside the rune ring.
10. two rune circles stacked over each other, the spell doubled.
11. MASTERY: a simple pale gold magic missile, inside the rune ring.
12. MASTERY: a thundercloud striking lightning, inside the rune ring.
13. a wide field of lightning under a ring of dark cloud.
14. an intricate glowing arcane sigil.
15. CORE: a rune core overloading with cracking pale gold energy, small clock hands spinning backward.
16. FROST BRANCH (use an ice-blue tint for this one cell): frosty footprints on snow with speed lines.
```

---

## 2 轉天賦表（T-7～T-12）共通說明

> 依據：`classes.md` 第 4.1.4、4.2.4 節（2 轉 6 條分支，各 18 節點）、`MODIFY.md` M-44、M-49、M-50。**`data/talents/` 還沒有 2 轉資料**，ID 和名稱照 `classes.md`；之後資料檔有改名或換節點，只重生那幾格（生成方式第 5 點）。
> 每分支 18 節點扣掉 2 個綠框技能節點（直接用 S-3、S-4 的技能圖示）＝ 16 格，剛好一張。金框核心一律放第 16 格。
> 附圖：附 S-1、天賦表 1（T-1）、技能表 3（S-3）定稿。S-3 是為了讓「鑽研」節點的技能動作和 2 轉技能圖示同一個樣子。切好後放 `assets/icons/talents/`。
> 每分支一個底色（同類一眼看出是同一條）：盧恩銘刃 青綠盧恩光＋鋼銀、極速劍影 冷銀藍、聖誓重裝 白金聖光＋亮銀、災厄元素 土黃赭＋熔岩橘、冥界咒術 暗紫、星界秘術 夜藍＋星金。和 1 轉 6 條（鋼金、血紅、青銅、火橘、冰藍、淡金白）都分得開。

---

## 表 T-7　天賦表 7（2 轉）：盧恩劍士・盧恩銘刃（16）（`talent_rb_sheet_01_v1.png`）

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_rb_hybrid_core` | 盧恩同調 | 半截鋼刃半截發光符文的劍 |
| 2 | `tal_rb_slash_study` | 裂空鑽研 | 銘文裂空斬＋盧恩圈 |
| 3 | `tal_rb_rune_chant` | 符文蓄能 | 盧恩沿劍身一路亮起蓄能 |
| 4 | `tal_rb_rune_status` | 銘刃附蝕 | 月牙劍氣一邊滴血一邊結霜 |
| 5 | `tal_rb_int_power` | 魔劍轉化 | 劍和它倒影（倒影是盧恩光做的） |
| 6 | `tal_rb_slash_array` | 風刃齊發 | 五道青色月牙劍氣排成扇形 |
| 7 | `tal_rb_quake_study` | 裂震鑽研 | 地脈裂震＋盧恩圈 |
| 8 | `tal_rb_elem_pierce` | 元素穿透 | 盧恩尖刺穿透，帶火、霜、電三縷 |
| 9 | `tal_rb_quake_vul` | 地脈破碎 | 碎裂石板、金色暈眩星 |
| 10 | `tal_rb_wide_rune` | 廣域銘文 | 盧恩圈往外擴、波紋 |
| 11 | `tal_rb_wyrm_study` | 龍炎鑽研 | 焚世龍息斬＋盧恩圈 |
| 12 | `tal_rb_blaze_burst` | 爆燃擴張 | 一團火爆開、火圈往外推 |
| 13 | `tal_rb_double_rune` | 雙重刻紋 | 兩個一樣的盧恩並排刻在鋼上 |
| 14 | `tal_rb_wyrm_cd` | 龍息再燃 | 地上熔岩餘燼重新燃成小龍形火 |
| 15 | `tal_rb_spellblade` | 魔武極致 | 劍與法杖交叉、青金光 |
| 16 | `tal_rb_rune_overload` | 盧恩過載（金框） | 五個盧恩繞成圈，迸出三發追蹤符文彈 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint teal rune-light and steel-silver tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent.
1. a sword whose blade is half bare steel and half made of glowing teal runes.
2. MASTERY: a wide crescent blade of pale mint-cyan wind etched with teal runes, inside the rune ring.
3. teal runes lighting up one by one along a sword blade, energy gathering toward the tip.
4. a crescent blade of force dripping dark red blood on one side and trailing white frost on the other.
5. a sword standing upright with its mirror reflection below it made of glowing teal rune light.
6. a fan of five pale mint-cyan crescent blades flying forward together.
7. MASTERY: a rune sword plunged into cracked ground with earth-ochre shockwave rings, inside the rune ring.
8. a rune-etched spike piercing straight through a plate, small wisps of flame, frost and lightning curling around it.
9. a stone slab shattering into pieces, a ring of small golden stun stars above it.
10. a glowing teal rune circle widening outward, ripples spreading across the ground.
11. MASTERY: a dragon-shaped torrent of fire pouring from a sword edge, orange-red, inside the rune ring.
12. a ball of fire bursting, a ring of flame pushing outward with scattering embers; orange.
13. two identical teal runes carved side by side into steel, the second one a glowing echo of the first.
14. glowing lava embers on dark ground relighting into a small dragon-shaped flame; orange.
15. a sword and a rune staff crossed, radiant teal and gold light where they meet.
16. CORE: five glowing runes arranged in a ring, bursting outward into three curving homing rune bolts, radiant gold and teal.
```

---

## 表 T-8　天賦表 8（2 轉）：盧恩劍士・極速劍影（16）（`talent_rb_sheet_02_v1.png`）

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_rb_keen_edge` | 劍意淬鋒 | 劍刃一條銳利銀光 |
| 2 | `tal_rb_dance_study` | 千影鑽研 | 劍舞千影＋盧恩圈 |
| 3 | `tal_rb_swift_wind` | 疾步劍風 | 踏步的靴子帶風痕與劍氣 |
| 4 | `tal_rb_crit_edge` | 必殺劍心 | 劍尖一顆亮金爆擊星 |
| 5 | `tal_rb_bleed_master` | 深淵割裂 | 很深的一道斬痕、滴暗紅血 |
| 6 | `tal_rb_blitz_study` | 背刺鑽研 | 瞬影背刺斬＋盧恩圈 |
| 7 | `tal_rb_dance_pulse` | 無盡劍環 | 一圈圈劍環、外面多一圈 |
| 8 | `tal_rb_basic_flurry` | 連擊直覺 | 連續三道快速揮砍弧線 |
| 9 | `tal_rb_blood_thirst` | 飲刃狂舞 | 血滴被吸進劍刃 |
| 10 | `tal_rb_blitz_chain` | 影襲連切 | 斬痕在幾個剪影間連跳、末端影爆 |
| 11 | `tal_rb_dance_crit` | 終章必爆 | 劍環最後一圈炸出大爆擊星 |
| 12 | `tal_rb_haste_ext` | 英靈延續 | 金色英靈翼包著沙漏 |
| 13 | `tal_rb_evade_cut` | 影步閃切 | 側閃的殘影留下一道斬 |
| 14 | `tal_rb_phantom_cd` | 虛影步法 | 一串半透明殘影腳印 |
| 15 | `tal_rb_wing_echo` | 劍影共鳴 | 揮劍後面跟一把半透明劍影，金翼 |
| 16 | `tal_rb_mirror_edge` | 殘影追擊（金框） | 爆擊星上一把劍影重演斬擊 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint cold silver-blue tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent.
1. a sword edge with one razor-thin line of bright silver light running along it.
2. MASTERY: a whirling ring of silver-blue ghostly afterimage blades, inside the rune ring.
3. an armored boot stepping forward fast, wind streaks and a thin blade gust behind it.
4. the point of a sword with a bright gold critical star flaring at its tip.
5. one very deep slash mark torn into dark stone, dark red blood dripping from it.
6. MASTERY: five silver slash lines crossing behind a dark target silhouette, inside the rune ring.
7. several concentric rings of small spinning blades, one extra outer ring just forming.
8. three quick silver sword arcs in a row, sharp motion blur.
9. droplets of dark red blood being drawn into a sword blade, the blade glowing faintly red.
10. a chain of silver slash marks jumping between three dark silhouettes, a burst of dark silver shadow at the last one.
11. the final outer ring of a blade storm exploding into a large bright gold critical star.
12. a pair of golden spirit wings wrapped around an hourglass whose sand is still full.
13. a figure's ghostly afterimage sidestepping, leaving one silver slash line where it stood.
14. a trail of translucent silver-blue footprints fading behind a blinking afterimage.
15. a sword swing followed by a translucent ghost sword repeating the same arc, small golden wings behind.
16. CORE: a bright gold critical star with a translucent mirror-image blade replaying the slash right after it, radiant gold and silver.
```

---

## 表 T-9　天賦表 9（2 轉）：盧恩劍士・聖誓重裝（16）（`talent_rb_sheet_03_v1.png`）

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_rb_holy_vow` | 聖誓體魄 | 發聖光的厚胸甲 |
| 2 | `tal_rb_shield_study` | 聖盾鑽研（持盾） | 迴旋聖盾＋盧恩圈 |
| 3 | `tal_rb_divine_might` | 聖光賜福 | 一道聖光照在舉起的劍上 |
| 4 | `tal_rb_def_to_atk` | 重盾轉攻（持盾） | 厚盾邊緣撞出衝擊光 |
| 5 | `tal_rb_all_resist` | 神聖庇護 | 聖光罩擋開火、霜、暗三縷 |
| 6 | `tal_rb_shield_bounce` | 聖盾連彈（持盾） | 盾沿鋸齒路線彈跳、每跳一圈金漣漪 |
| 7 | `tal_rb_cross_study` | 聖裁鑽研 | 聖裁十字陣＋盧恩圈 |
| 8 | `tal_rb_heal_grace` | 聖癒恩典 | 暖金光團、往上飄的治癒光點 |
| 9 | `tal_rb_sacred_sacrifice` | 神聖獻祭 | 一滴血滴進聖十字、金光湧出 |
| 10 | `tal_rb_anti_dark` | 淨化暗影 | 聖光燒散紫色暗影 |
| 11 | `tal_rb_cross_burn` | 淨世聖炎 | 燃著白金火焰的十字 |
| 12 | `tal_rb_bulwark_study` | 壁壘反震 | 光翼穹頂往外推出震波 |
| 13 | `tal_rb_armor_scale` | 聖鎧威壓 | 層層疊厚的金邊甲片 |
| 14 | `tal_rb_bulwark_ext` | 不滅光翼 | 一對長長拖光的女武神翼 |
| 15 | `tal_rb_shield_reflect` | 反擊聖印 | 盾被打中、盾面聖印亮起回血光 |
| 16 | `tal_rb_immortal_aegis` | 不朽聖軀（金框） | 鳶盾外一層聖光護盾碎開、金色震波 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint white-gold holy light (#fff0a0) and polished silver tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent. Shield-only talents are drawn like the others (the game adds a small corner badge).
1. a thick steel breastplate glowing softly with holy white-gold light.
2. MASTERY: a kite shield of holy light spinning through the air with a golden trail, inside the rune ring.
3. a beam of holy light shining down onto a raised sword.
4. the heavy edge of a kite shield striking forward, a burst of white-gold impact light.
5. a dome of holy light deflecting three wisps: one of fire, one of frost, one of violet shadow.
6. a kite shield bouncing along a zigzag path, a small golden ripple ring at each bounce point.
7. MASTERY: a towering cross of white-gold light driving down into the ground, inside the rune ring.
8. a warm bloom of golden light with small glowing motes rising upward.
9. a single drop of red blood falling into a glowing holy cross, golden light pouring out of it.
10. a beam of holy light burning away curling violet shadow smoke.
11. a cross of holy light wrapped in white-gold flames.
12. a dome of luminous wings pushing a ring-shaped shockwave outward.
13. many layered steel armor plates with gold edges, stacked thick and heavy.
14. a pair of long valkyrie wings of white-gold light, trailing light behind them.
15. a kite shield taking a blow, a holy seal on its face lighting up with a soft healing glow.
16. CORE: a heavy kite shield wrapped in a bright shell of holy light that is cracking apart, releasing a radiant golden shockwave ring.
```

---

## 表 T-10　天賦表 10（2 轉）：大賢者・災厄元素（16）（`talent_am_sheet_01_v1.png`）

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_am_primordial` | 原初元素 | 火、冰、岩、風四顆元素球環繞 |
| 2 | `tal_am_spike_study` | 崩岩鑽研 | 約頓裂地崩岩＋盧恩圈 |
| 3 | `tal_am_fast_chant` | 災厄急詠 | 赭土色盧恩圈飛快旋轉 |
| 4 | `tal_am_earth_fire` | 岩漿親和 | 岩石裂開、裡面熔岩發光 |
| 5 | `tal_am_spike_stun` | 地裂震懾 | 岩晶尖刺、灰白暈眩星、裂痕擴散 |
| 6 | `tal_am_meteor_study` | 隕石鑽研 | 焚天隕石雨＋盧恩圈 |
| 7 | `tal_am_cataclysm_area` | 天災擴域 | 巨大撞擊坑的圈往外擴 |
| 8 | `tal_am_dot_mastery` | 焦土餘燼 | 焦黑地面上餘燼和冰晶並存 |
| 9 | `tal_am_meteor_wave` | 星火連墜 | 一排隕石接連落下 |
| 10 | `tal_am_frost_ignite` | 冰火共鳴 | 冰晶和火焰纏在一起 |
| 11 | `tal_am_meteor_cd` | 焚天再臨 | 隕石尾焰繞回天上、爆炸更大 |
| 12 | `tal_am_gravity_study` | 重力鑽研 | 重力塌縮場＋盧恩圈 |
| 13 | `tal_am_armor_crush` | 碎甲引力 | 甲片在黑洞旋渦裡被壓碎 |
| 14 | `tal_am_double_cast` | 災厄雙詠 | 兩個岩符文同時炸出兩團碎岩 |
| 15 | `tal_am_gravity_ext` | 黑洞延展 | 黑洞外圈撐大 |
| 16 | `tal_am_elemental_clash` | 元素災變（金框） | 冰塊與火焰相撞、元素大震波 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint earth-ochre (#c8a050) and molten-orange tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent.
1. four small elemental orbs circling a center: one fire, one ice, one rock, one swirling wind.
2. MASTERY: huge jagged rock crystal spikes erupting from split ground, inside the rune ring.
3. an earth-ochre rune circle spinning very fast, sharp motion streaks around it.
4. a rock cracking open with glowing molten lava visible inside.
5. a rock crystal spike with a ring of pale grey stun stars, cracks spreading through the ground.
6. MASTERY: a giant flaming meteor falling from the top-left, inside the rune ring.
7. a huge impact crater with its rim spreading outward in rings of dust.
8. scorched black ground with glowing fire embers and white frost crystals side by side.
9. a row of several meteors falling one after another in a line.
10. a sharp ice shard and a tongue of flame twisted around each other.
11. a meteor's burning tail looping back up into the sky, a bigger explosion below.
12. MASTERY: a dark star-filled black hole pulling rocks into its core, inside the rune ring.
13. a steel armor plate crumpling and cracking inside a swirling dark gravity vortex.
14. two identical earth runes side by side, each blasting out a burst of rock at the same moment.
15. a dark black hole with its outer ring stretching wider, debris pulled from farther away.
16. CORE: a block of ice and a mass of fire smashing together, a huge ring-shaped elemental shockwave exploding outward, radiant gold.
```

---

## 表 T-11　天賦表 11（2 轉）：大賢者・冥界咒術（16）（`talent_am_sheet_02_v1.png`）

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_am_dark_pact` | 冥界契約 | 骨白卷軸上的紫色盧恩封印 |
| 2 | `tal_am_lance_study` | 幽槍鑽研 | 噬魂幽槍＋盧恩圈 |
| 3 | `tal_am_wither_power` | 凋零加深 | 紫色凋零痕往葉面深處侵蝕 |
| 4 | `tal_am_soul_shield` | 噬魂障壁 | 紫色魂火聚成一面盾 |
| 5 | `tal_am_lance_pierce` | 穿魂貫刺 | 幽槍連穿三個鬼影、越穿越亮 |
| 6 | `tal_am_plague_study` | 疫印鑽研 | 冥河疫病印＋盧恩圈 |
| 7 | `tal_am_curse_vul` | 弱魂詛咒 | 裂開的魂影、身上紫色咒紋 |
| 8 | `tal_am_plague_jump` | 瘟疫蔓延 | 紫色死印帶霧在幾點間跳 |
| 9 | `tal_am_dark_haste` | 亡靈疾詠 | 骨手快速畫出紫色盧恩 |
| 10 | `tal_am_plague_boom` | 死印爆裂 | 死印炸開一團紫爆 |
| 11 | `tal_am_vortex_study` | 渦流鑽研 | 赫爾暗影渦流＋盧恩圈 |
| 12 | `tal_am_drain_life` | 吸魂續命 | 一縷魂流進張開的手掌 |
| 13 | `tal_am_vortex_ext` | 無盡冥渦 | 漩渦吞下小骷髏魂、拉得更長 |
| 14 | `tal_am_wither_amp` | 極致腐蝕 | 五層疊起的紫色凋零痕 |
| 15 | `tal_am_anti_holy` | 噬神咒力 | 金色光環被紫暗裂開吞噬 |
| 16 | `tal_am_soul_harvest` | 萬魂收割（金框） | 鐮刀收割一圈魂火成漩渦 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint deep violet (#a060ff) tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent.
1. a violet rune seal pressed onto an old bone-white scroll.
2. MASTERY: a long violet spectral spear with a ghostly soul trail, inside the rune ring.
3. a violet wither mark eating deeper into a dead black leaf.
4. violet soul flames gathering together into the shape of a shield.
5. a violet spectral spear piercing through three ghostly silhouettes in a row, glowing brighter after each one.
6. MASTERY: a large purple-black death rune sigil glowing in the air, inside the rune ring.
7. a cracked ghostly soul figure covered in glowing violet curse marks.
8. a purple death sigil leaping between several points, leaving trails of violet mist.
9. a skeletal hand quickly tracing violet runes in the air, speed streaks.
10. a purple death sigil bursting apart in a violet explosion.
11. MASTERY: a swirling violet vortex with pale ghostly faces inside, inside the rune ring.
12. a thin stream of pale ghostly soul light flowing into an open palm.
13. a dark violet vortex swallowing tiny skull-shaped wisps, its spiral stretching longer.
14. five violet wither marks stacked on top of each other, corroding the surface beneath.
15. a golden halo cracked and being swallowed by creeping violet darkness.
16. CORE: a dark scythe sweeping in a circle, reaping many small soul flames into a spiral around it, radiant gold and violet.
```

---

## 表 T-12　天賦表 12（2 轉）：大賢者・星界秘術（16）（`talent_am_sheet_03_v1.png`）

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `tal_am_star_focus` | 星界專注 | 平穩盧恩圈正中一顆亮星 |
| 2 | `tal_am_starfall_study` | 星落鑽研 | 彩虹橋星落＋盧恩圈 |
| 3 | `tal_am_holy_light` | 星光淨化 | 一道星光柱、淡金閃光 |
| 4 | `tal_am_double_star` | 雙星詠唱 | 兩顆並排的星 |
| 5 | `tal_am_starfall_area` | 極光擴散 | 極光環往外擴 |
| 6 | `tal_am_autocast_rate` | 狂潮詠陣 | 金色多層魔法陣更快射出三色小矢 |
| 7 | `tal_am_bolt_barrage` | 連射魔彈 | 一串連發的淡金魔力彈 |
| 8 | `tal_am_blink_step` | 星界瞬步 | 星光斗篷殘影在兩點間瞬移 |
| 9 | `tal_am_autocast_ext` | 法陣超載 | 金色魔法陣外圈多長出幾層、過亮 |
| 10 | `tal_am_starfall_pulse` | 星橋連落 | 兩道極光柱接連落下 |
| 11 | `tal_am_blades_study` | 星刃鑽研 | 浮空星刃陣＋盧恩圈 |
| 12 | `tal_am_blades_count` | 萬劍星列 | 九把金色星劍排成長列 |
| 13 | `tal_am_dex_mastery` | 瞬詠秘訣 | 指尖彈出星光盧恩 |
| 14 | `tal_am_crit_star` | 星界爆星 | 一顆星炸開 |
| 15 | `tal_am_hybrid_star` | 星刃魔武 | 金色星劍刃上滴紅血 |
| 16 | `tal_am_eternal_orbit` | 星環永動（金框） | 星星繞核心永不停的環 |

```text
Talent icons for one talent branch. Each icon is one bold symbol with a faint night-blue and star-gold tint in the tile background. A 'mastery' icon shows the named skill's motif inside a thin glowing ring of runes (this ring means 'skill damage up'). The final core talent (cell 16) is more ornate, with a radiant GOLD accent.
1. a calm glowing rune circle with one bright star at its center.
2. MASTERY: a pillar of rainbow aurora light descending with a white-gold core, inside the rune ring.
3. a narrow beam of starlight shining down, pale gold sparkles around it.
4. two bright stars side by side, equally radiant.
5. a ring of rainbow aurora light spreading outward across the ground.
6. a layered golden magic circle spinning fast, three small bolts (fire orange, ice blue, pale gold) shooting out quickly.
7. a rapid stream of pale gold magic missiles flying one after another.
8. a starry cloaked silhouette vanishing in one spot and appearing in another, stardust between them.
9. a golden magic circle with several extra outer rings growing around it, glowing almost too bright.
10. two pillars of aurora light falling one right after the other.
11. MASTERY: a fan of golden starlight swords floating in formation, inside the rune ring.
12. a long row of nine floating golden starlight swords.
13. a hand with fingertips flicking out small glowing star runes.
14. a single star exploding into a sharp burst of light.
15. a golden starlight sword with droplets of dark red blood running off its edge.
16. CORE: an endless orbit of small stars circling a bright core in several rings, radiant gold.
```

---

## 表 M-1　雜項表 1：成就 13＋缺的玩家異常狀態 3（`misc_sheet_01_v1.png`）

> 附圖：附 S-1 定稿。切好後放 `assets/icons/achievements/（異常 assets/icons/status/）`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `ach_clear_ashen_marches` | 灰燼的盡頭 | 焦土上插著一把劍、遠方落日 |
| 2 | `ach_clear_nidavellir_deeps` | 深淵的回聲 | 礦坑深處的鐵砧與熔光 |
| 3 | `ach_job_15` | 立誓的新血 | 握拳宣誓的手、一個盧恩 |
| 4 | `ach_job_30` | 盧恩入骨 | 手臂上浮出發光盧恩 |
| 5 | `ach_job_50` | 寫進史詩之名 | 展開的史詩卷軸與金盧恩 |
| 6 | `ach_kills_1000` | 初試鋒芒 | 一把劍與一顆骷髏 |
| 7 | `ach_kills_10000` | 獵群者 | 一把劍與一排骷髏 |
| 8 | `ach_kills_50000` | 斬開黑潮 | 劍劈開一片黑潮 |
| 9 | `ach_kills_200000` | 收割黃昏 | 黃昏下的大鐮刀與骷髏堆 |
| 10 | `ach_cards_10` | 魔物圖譜 | 攤開的一疊魔物卡 |
| 11 | `ach_refines_10` | 爐火初燃 | 剛點著的小熔爐 |
| 12 | `ach_refines_30` | 千錘百鍊 | 鐵鎚敲在發紅鐵塊上 |
| 13 | `ach_refines_80` | 不熄的鍛爐 | 熊熊燃燒的大熔爐 |
| 14 | `status_root` | 定身（玩家被上） | 地面竄出的根纏住靴子；土金色 c8a050 |
| 15 | `status_corrosion` | 侵蝕（玩家被上） | 被紫黑暗影蝕穿的鐵片；紫 a060ff |
| 16 | `status_poison_player` | 中毒（玩家被上）【提案 ID】 | 冒泡的綠色毒液滴；綠 7ad04a |

```text
Achievement icons (cells 1-13): each is a round carved bronze shield-boss emblem (the emblem is the motif, not a frame) with one scene in relief, bronze for early tiers and gold for the highest tier as stated. Status icons (cells 14-16): ONE simple symbol each, like the status icons on the reference sheet (they show at about 32 pixels).
1. a sword planted in scorched ash ground before a setting sun; bronze.
2. an anvil glowing in the depths of a mine tunnel; bronze.
3. a raised fist swearing an oath with one rune; bronze.
4. glowing runes rising on a forearm; silver-bronze.
5. an open saga scroll with golden runes; gold.
6. a single sword over one skull; bronze.
7. a sword over a row of skulls; bronze.
8. a sword cleaving through a dark wave of shadows; silver.
9. a great scythe before a twilight sky over a pile of skulls; gold.
10. a fanned spread of monster cards with the rune backs; bronze.
11. a small forge just catching fire; bronze.
12. a hammer striking red-hot iron on an anvil; silver.
13. a great roaring forge fire that never dies; gold.
14. STATUS: roots bursting from the ground wrapping around a boot; earthy gold-brown (#c8a050).
15. STATUS: an iron plate being eaten through by creeping dark violet shadow; violet (#a060ff).
16. STATUS: a fat drop of bubbling green venom; poison green (#7ad04a).
```

---

## 表 M-2　雜項表 2：小地圖標記 9＋天賦武器角標 4＋職業徽 2（`misc_sheet_02_v1.png`）

> 附圖：附 S-1 定稿（只取配色，畫法改成扁平簡單）。切好後放 `assets/icons/ui/`。

| 格 | ID | 名稱 | 圖案 |
| --- | --- | --- | --- |
| 1 | `map_chest` | 小地圖：寶箱 | 金色小寶箱剪影 |
| 2 | `map_elite` | 小地圖：菁英 | 橘色尖角頭剪影 |
| 3 | `map_boss` | 小地圖：頭目／災主 | 紅色角冠骷髏 |
| 4 | `map_horn` | 小地圖：號角低鳴 | 號角剪影 |
| 5 | `map_brazier` | 小地圖：古代火盆 | 火盆與火焰剪影 |
| 6 | `map_stele` | 小地圖：智慧泉碑 | 石碑與水滴 |
| 7 | `map_gnome` | 小地圖：金袋侏儒 | 背錢袋的小人剪影 |
| 8 | `map_echo` | 小地圖：前世殘影 | 深紅半透明人形剪影 |
| 9 | `map_enforcer` | 小地圖：神罰代行者 | 帶光環的劍剪影 |
| 10 | `badge_one_hand` | 天賦角標：單手劍 | 單手劍剪影 |
| 11 | `badge_two_hand` | 天賦角標：雙手劍 | 雙手巨劍剪影 |
| 12 | `badge_staff` | 天賦角標：法杖 | 法杖剪影 |
| 13 | `badge_shield` | 天賦角標：持盾 | 鳶盾剪影 |
| 14 | `class_swordsman` | 職業徽：劍士 | 劍與圓盾交叉 |
| 15 | `class_mage` | 職業徽：法師 | 法杖與盧恩圈 |
| 16 | — | （空格） | — |

```text
SMALL SYMBOL sheet, a different and simpler style from the reference: each icon is one flat, high-contrast emblem with a bold clean silhouette and almost no texture, readable at 20 pixels. Still dark background tiles, same grid. Cells 1-9 are minimap markers, cells 10-13 are tiny corner badges for weapon-only talents, cells 14-15 are class emblems.
1. a gold treasure chest silhouette.
2. an orange spiked skull silhouette.
3. a red horned-crown skull silhouette.
4. a curved horn silhouette, warm gold.
5. a brazier with a flame, orange.
6. a standing stone with a water drop, pale gold.
7. a small running figure carrying a money sack, gold.
8. a crimson ghostly human silhouette.
9. a sword with a halo, white-gold.
10. a one-handed sword silhouette, steel.
11. a two-handed greatsword silhouette, steel.
12. a staff silhouette with a crystal head, pale blue.
13. a kite shield silhouette, bronze.
14. a sword crossed over a round shield, steel and gold.
15. a staff with a rune circle behind it, pale blue and gold.
16. an empty plain dark tile.
```

---

## 不在這份的圖示

- **天賦裡的技能節點**（劍士 6 個、法師 7 個）：直接用 S-1、S-2 的技能圖示；`tal_sw_cleave` 用 `passive_cleave`。
- **2 轉天賦裡的技能節點**（綠框 12 個，`tal_rb_earth_quaker` 等「學會…」）和天賦樹頂端的 2 轉初始技能：直接用 S-3、S-4 的技能圖示，`tal_am_auto_cast` 用 `am_auto_cast`。
- **2 轉職業徽**（盧恩劍士、大賢者）：`data/classes/` 還沒有 2 轉職業，DEMO 只做天賦介面、不能轉職，等要做轉職畫面再加進 M-2 的畫法。
- **寵物頭像**：由 3D 模型渲染，不另外畫（`pets.md`）。
- **品質框（寶石）、天賦節點框、按鈕與面板**：WP8.3 介面主題，在 `ui_theme_parts.md`。
- **魔物卡片插畫**：在 `cards_map01_02.md`。
- **第 3～9 張地圖之後才出現的東西**（之後的寵物蛋 7 款、劇情道具如裂紋號角拓片）：等資料定了再加。

## 要登記到 `02-naming.md` 的新 ID（提案）

程式裡還沒有這些圖示 ID，下面是建議名稱，你同意後在 `02-naming.md` 登記：

- 貨幣與掉落：`silver_pouch`、`soul_shard_t1`～`t3`（程式用 `shard_tiers` 分 3 階）、`egg_pet_raven`／`wolf`／`goat`／`squirrel`、`rune_page`、`card`、`magnet`、`meat`、`chest`。
- 特權：`priv_reroll_all`、`priv_reroll_card`、`priv_banish`、`priv_focus`、`priv_swap_god`（資料裡的鍵是去掉 `priv_` 的名字）。
- 異常：`status_root`、`status_corrosion`、`status_poison_player`。
- 小圖示：`map_*` 9 個、`badge_*` 4 個、`class_swordsman`、`class_mage`。

## 檢視結果（2026-12-13，和本案對照）

- **ID 與名稱**：靈藥、祝福、料理、藥水、神祇 21 位、配件 4 件、成就 13 項、天賦 1 轉全部非技能節點（劍士 46、法師 48，扣掉技能節點與橫掃）和資料檔一一對上，名稱一致；核心節點與限定武器的節點都有標。
- **裝備 5 套**：70 個 ID 和名稱與 `equipment_cards_items.md` 第 1.3 節一致；第 1 套 14 件和 `weapons.json`、`armor.json` 一致。
- **和 3D 模型對齊**（已改）：碎銀改成舊銀幣、碎銀袋照 P-1、限時藥水三種共用同一瓶子（P-3）、磁鐵照 P-2、烤肉照 P-1、4 階礦石照 R-1b、4 顆蛋照 R-2b（含草窩）、盧恩殘頁照 R-3、魔物卡片照 D-3（羊皮紙色面板、ᛉ 鑲暗銅）、鐵盔照劍士鋼盔模型。
- **玩家異常**（已改）：程式裡玩家會被上的還有定身 `root`（土金）、侵蝕 `corrosion`（紫）、中毒 `poison`（綠），技能表沒有，補在 M-1。
- **2 轉**（2026-12-14 加）：S-3、S-4 的 18 個技能 ID、名稱、屬性和 12 位神祇照 `classes.md` 第 4.1.3、4.2.3 節；T-7～T-12 每條 18 節點扣綠框 2 個＝16，ID、名稱、金框位置照第 4.1.4、4.2.4 節，和 `MODIFY.md` M-44 的新節點（雙重刻紋、影襲連切、聖盾連彈、反擊聖印、黑洞延展、死印爆裂、極致腐蝕、星界瞬步）都對上；M-49 的秘法自動詠唱畫成常駐金色多層魔法陣，和規格的特效描述一致。`data/talents/` 還沒有 2 轉資料，以後資料改了要再對一次。
- **玩家中毒圖示**：S-2 的 `status_poison` 畫成紫色暗影凋零（怪物身上的暗影凋零），玩家被上時程式顯示綠色「中毒」。使用者 2026-12-13 決定**另畫綠色** `status_poison_player`（M-1 第 16 格），兩個圖示分開用。

## 生成後的檢查清單（不合就重生）

- [ ] 正好 4 × 4 = 16 格，等大、對齊、有間距、四周留邊；背景是很深的純色；空格是空白暗色格。
- [ ] 沒有文字、數字、字母、框、圓角（神祇圓章、成就盾心是圖案本身，不算框）。
- [ ] 和S-1 放在一起看像同一套（M-2 除外，M-2 是扁平小圖示）。
- [ ] 縮到 64 像素還分得出每一格；同類（火系 4 個技能、冰系 3 個、10 瓶靈藥、10 個祝福）彼此不會混淆。
- [ ] 技能顏色照配色規則（物理技能不要出現火色以外的強烈彩色）；異常狀態只有一個符號。
- [ ] 地上會掉的東西和 3D 模型看起來是同一個（銀幣、蛋花紋、礦脈顏色、卡片盧恩）。
- [ ] 裝備沒有品質光暈；同一套 14 件底色一致；第 1 套武器、盾、盔和模型一樣。
- [ ] 天賦「鑽研」節點都有細盧恩光環、核心節點明顯比較華麗；同分支底色一致。
- [ ] 2 轉技能（S-3、S-4）比 1 轉更大器但同一畫法；聖誓重裝（白金）和 1 轉奧術（淡金白）、星界秘術（夜藍星金）放一起分得開。
- [ ] M-2 縮到 20 像素還認得出來。
- [ ] 切好後在技能列、增益列、背包、抽卡、天賦樹、成就頁、小地圖各截一張圖給我看。
