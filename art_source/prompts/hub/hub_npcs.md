# 主城《號角堡盟誓廣場》NPC 與 NPC 物件參考圖 Prompt 總表

> **世界觀與視覺基準（對齊 `story.md`、`05-art-direction.md`、`data/world/hub.json`）**：
> - **場景背景**：號角堡盟誓廣場，遠征前的最後據點；石砌廣場、號角紀念碑、火盆，黃昏暖光（`phase-07-art-3d.md` WP7.12）。
> - **風格與色調**：奇幻寫實北歐（Realistic dark-fantasy Norse setting）；真實厚重材質（鍛鋼、鎖甲、羊毛、皮革、橡木、青銅）。每位 NPC 的髮色與服裝主色照 `hub.json`，在 55° 俯視鏡頭下靠主色與剪影分辨。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。
> - **通用三視圖規則**：對稱的人物與物件採 1 張 16:9 三視圖（`FRONT / LEFT SIDE / BACK`）；不對稱的（馴獸師、貨車）採兩張 2 視角圖湊齊 4 視角（`Core_Character_Pipeline.md` Stage 1）。
> - **NPC 一體成形**（2026-12-11 使用者同意，取代「用玩家部件組裝」）：A 字站姿、空手，上 Mixamo；手持物件與場景物件另外生成，在 Blender 掛到手部骨骼或擺進場景。
> - **物件來源**（2026-12-12 使用者改定）：照 `Core_Prop_Pipeline.md` 1.1「下載庫 → Blender 程序建模 → Tripo」的順序。下載庫有的就用下載庫改（長矛、秤、鐵砧、鐵鎚、里拉琴），簡單木作和工具由 AGY 照文字建，只有盔翼和貨車生圖；人物和狼才走 Tripo。下載庫那件放進場景後真的不合，再請 Claude 補回該件的 prompt。
> - **身高**（Tripo 會把每個模型縮成一樣大，真正的比例在 Blender 調整）：統領約 1.85 m；史官、馴獸師約 1.75 m；兩位侏儒約 1.35 m，肩寬和人類男性差不多。

---

> **【最終版做法分類，2026-12-12】** 每段標題後面的【】標籤就是做法，以標籤為準。下面的存放位置表若和標籤不同，照標籤：只有【Blender＋參考圖】、【Tripo】、【2D】要生圖，其餘不用生。
> - 【素材庫】用下載庫（70 件）或 CC0，不生圖，只改貼圖、比例或降面。
> - 【改樣本】拿已經有的模型（下載庫或本專案先做好的那件）在 Blender 改，不生圖；段內英文是給 AGY 的改法。
> - 【Blender】簡單或模組化的硬物，AGY 照段內英文文字直接建，不生圖。
> - 【Blender＋參考圖】要定造型的硬物（建築、地標、事件物件、武器、機械），生一張三視圖給 AGY。
> - 【Tripo】角色、NPC、怪物、寵物、玩家部件，生三視圖送 Tripo。
> - 【2D】地圖、場景、全身組裝、貼花與貼圖，只生圖不建模。
> - 標「備案」的 prompt 平常不用生，前一個做法做不好時才用。全部檔案的總表在 `00_資產製作分類總表.md`。

## 檔案存放位置對照表（您生成完參考圖請放對應路徑）

| 類別 | 名稱 | 建議英文 ID | 分流 | 預算（面／貼圖） | 下載庫候選 | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- | --- |
| NPC 1 | **女武神統領・希格倫** | `npc_marshal` | `humanoid`（一體成形） | 20k～30k／2K | — | `%EG_ART_SOURCE%/ref3d/npc/npc_marshal_sheet_v1.png` |
| 物件 1-1 | 統領的盔翼 | `prop_marshal_helm_wings` | 掛頭部骨骼 | 3k～6k／1K | — | `%EG_ART_SOURCE%/ref3d/prop/prop_marshal_helm_wings_sheet_v1.png` |
| 物件 1-2 | 統領的長矛 | `prop_marshal_spear` | `is_held_weapon`（右手） | 3k～6k／1K | `33_norse_war_spear` | `%EG_ART_SOURCE%/ref3d/prop/prop_marshal_spear_sheet_v1.png` |
| 物件 1-3 | 統領的戰情桌 | `prop_marshal_war_table` | 場景擺設 | 3k～6k／1K | `43_camp_round_table`（圓桌） | `%EG_ART_SOURCE%/ref3d/prop/prop_marshal_war_table_sheet_v1.png` |
| NPC 2 | **侏儒行商・布洛克** | `npc_trader` | `humanoid`（一體成形） | 20k～30k／2K | — | `%EG_ART_SOURCE%/ref3d/npc/npc_trader_sheet_v1.png` |
| 物件 2-1 | 行商的貨車 | `prop_trader_cart` | 場景擺設（不對稱，兩張） | 3k～6k／1K | `55_merchant_market_stall`（攤位） | `%EG_ART_SOURCE%/ref3d/prop/prop_trader_cart_sheet_a_v1.png`、`_sheet_b_v1.png` |
| 物件 2-2 | 行商的秤（可選） | `prop_trader_scale` | 場景擺設 | 3k～6k／1K | `35_merchant_balance_scale` | `%EG_ART_SOURCE%/ref3d/prop/prop_trader_scale_sheet_v1.png` |
| NPC 3 | **符文鐵匠・辛德里** | `npc_smith` | `humanoid`（一體成形） | 20k～30k／2K | — | `%EG_ART_SOURCE%/ref3d/npc/npc_smith_sheet_v1.png` |
| 物件 3-1 | 鐵匠的鐵砧 | `prop_smith_anvil` | 場景擺設 | 3k～6k／1K | `03_blacksmith_anvil` | `%EG_ART_SOURCE%/ref3d/prop/prop_smith_anvil_sheet_v1.png` |
| 物件 3-2 | 鐵匠的鐵槌 | `prop_smith_hammer` | `is_held_weapon`（右手） | 3k～6k／1K | `22_blacksmith_hammer` | `%EG_ART_SOURCE%/ref3d/prop/prop_smith_hammer_sheet_v1.png` |
| 物件 3-3 | 火鉗與燒紅的劍胚 | `prop_smith_tongs` | 左手；簡單硬物，可改走 Blender | 3k～6k／1K | — | `%EG_ART_SOURCE%/ref3d/prop/prop_smith_tongs_sheet_v1.png` |
| NPC 4 | **吟遊史官・布拉吉** | `npc_skald` | `humanoid`（一體成形） | 20k～30k／2K | — | `%EG_ART_SOURCE%/ref3d/npc/npc_skald_sheet_v1.png` |
| 物件 4-1 | 史官的里拉琴 | `prop_skald_lyre` | 背在背上或手持 | 3k～6k／1K | `18_skald_lyre_harp` | `%EG_ART_SOURCE%/ref3d/prop/prop_skald_lyre_sheet_v1.png` |
| 物件 4-2 | 史官的書台與史冊 | `prop_skald_lectern` | 場景擺設 | 3k～6k／1K | — | `%EG_ART_SOURCE%/ref3d/prop/prop_skald_lectern_sheet_v1.png` |
| 物件 4-3 | 斷弦的里拉琴（可選，不在 v1.0） | `prop_skald_lyre_broken` | 場景擺設（`story.md`【斷弦豎琴】） | 3k～6k／1K | — | `%EG_ART_SOURCE%/ref3d/prop/prop_skald_lyre_broken_sheet_v1.png` |
| NPC 5 | **馴獸師・艾拉** | `npc_beastmaster` | `humanoid`（一體成形，不對稱，兩張） | 20k～30k／2K | — | `%EG_ART_SOURCE%/ref3d/npc/npc_beastmaster_sheet_a_v1.png`、`_sheet_b_v1.png` |
| 夥伴 5-1 | 馴獸師的狼 | `npc_beastmaster_wolf` | 四足；先找免費模型（`08-asset-pipeline.md` 5.2） | 2.5k～3.5k／1K | — | `%EG_ART_SOURCE%/ref3d/npc/npc_beastmaster_wolf_sheet_v1.png` |

---

## 生成與使用方式

- **每段 ```text 直接整段貼上**（已含通用段落）。nano banana 3：寬 16:9、最高解析度、一次一張；不合就重生，不要局部修圖。
- **生成順序**：每位先生人物，定稿後再生他的物件（只有盔翼、貨車要生）；物件要上傳人物定稿圖當比例參考（提示詞裡已寫明不畫人物）。
- **兩張 2 視角圖**：先生 `_sheet_a`（正面＋左側面），生 `_sheet_b`（背面＋右側面）時上傳 `_sheet_a` 當設計依據。
- **版本**：重生的把 `v1` 改成 `v2`，舊的留著。不能有浮水印。
- **待改的既定規則**（請在本機改，NPC 改成一體成形）：`08-asset-pipeline.md` 5.3、`05-art-direction.md` 第 4 節 NPC 列與面數表（新增 NPC 20k～30k／2K）、`phase-07-art-3d.md` WP7.9（NPC 一體成形；鐵匠用打鐵動作）、`02-naming.md`（新增上表的 ID）。

---

## 一、女武神統領・希格倫（`npc_marshal`）

> **身分**：遠征的發令者，玩家在她這裡選圖、出發。**特色**：高大、帶盔、單側長辮；骨白羊毛罩袍配鍛鋼與鎖甲；站在戰情桌後、拄著長矛。
> **顏色**（`hub.json`）：髮色淡麥金 `#e3d3b0`；服裝骨白 `#c9c2b0`。**主城動作**：待機（之後可加「手撐桌面」的變化）。

### 1. 統領本人（`npc_marshal`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/npc/npc_marshal_sheet_v1.png`（盔翼是薄片，一起生容易糊或斷，拆成 1-1；人物圖的頭盔不畫翅膀）。
> 單側辮子讓設計不完全對稱，但只差辮子，仍用三視圖，右側面我鏡射後修回辮子。辮子生不好就改成雙辮或盤在後腦，告訴我一聲。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric except where described. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Sigrun, Valkyrie Marshal, a tall strong woman in her thirties with a calm, stern face, commander of the last alliance's expeditions. Monolithic one-piece character mesh in a clean A-pose: feet shoulder-width apart, legs clearly separated, arms straight and held away from the body at about 45 degrees, empty hands with fingers slightly apart, head upright, neutral face.
Design details:
- Open-face helmet of polished steel with cheek guards and a raised central ridge; the two flat mounting plates on the sides of the helmet are empty (NO wings).
- Pale wheat-blond hair (#e3d3b0) coming out under the helmet as one thick sculpted braid that falls forward over her right shoulder to the chest (solid clumped volume, NO thin flyaway strands).
- Knee-length surcoat of undyed bone-white wool (#c9c2b0) over a shirt of fine steel mail, split at front and back so the legs move freely.
- Fitted steel breastplate with a simple engraved knot border, steel pauldrons, leather bracers over the mail sleeves, wide leather belt with a round bronze buckle.
- Dark trousers and steel-plated knee-high boots with flat soles.
- Bone-white surcoat and polished steel read as a bright, commanding silhouette from a 55-degree top-down camera.
- No cloak, no weapon, no shield, nothing hanging loose that hides the arms or the gap between the legs.
```

### 1-1. 統領的盔翼（`prop_marshal_helm_wings`） 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/prop_marshal_helm_wings_sheet_v1.png`；生成時上傳 `npc_marshal_sheet_v1.png` 當比例參考。只畫左翼，右翼在 Blender 鏡射。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image ONLY as the exact scale reference. Do NOT draw the character, her helmet, head, or any body part—draw ONLY the single helmet wing.

Subject: the LEFT wing of a pair of small stylised helmet wings made of hammered silver steel, not real feathers. The right wing is its mirror image and is not drawn.
Design details:
- One solid curved plate shaped as five broad overlapping feather forms with a raised rim, sweeping up and back; about as tall as the wearer's head.
- A flat mounting tab at the base that sits against the side plate of the helmet.
- Thick enough to read as solid metal; NO thin separate feathers, NO glow.
```

### 1-2. 統領的長矛（`prop_marshal_spear`） 【素材庫：下載庫 33】

> **做法**：不生圖。用下載庫 33 北地戰矛，長度調到約 2.1 m（比 1.85 m 的統領高一點），握手處加兩道鍍金青銅環、矛尾加短鐵刺，降面到武器預算。原點 `grip_center`，掛 `socket_hand_r`。

### 1-3. 統領的戰情桌（`prop_marshal_war_table`） 【Blender】

> **做法**：不生圖。長方桌加支架是簡單木作，AGY 照下面英文建；桌面的獸皮地圖直接用主城 C 圖（手繪地圖）當貼圖。下載庫 43 是圓桌，不合用。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Left-right symmetric.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Expedition War Table, a heavy rectangular planning table about 2 meters long, 1.2 meters wide and as high as the marshal's hips.
Design details:
- Thick dark oak top on two carved trestle legs joined by a stretcher bar, iron corner brackets.
- A large map painted on stretched hide covering the top, showing only coastlines, mountains and rivers with NO writing.
- A handful of small carved wooden markers and two bronze figure pieces standing on the map; a closed iron-bound document case and an unlit iron candle holder at one end.
- Everything on the table is solid, fixed in place and clearly separated; NO loose papers, NO flames.
- The pale hide map reads clearly against the dark oak from a 55-degree top-down camera.
```

---

## 二、侏儒行商・布洛克（`npc_trader`）

> **身分**：什麼都收、什麼都賣的侏儒商人（「只要你活著回來」）。**特色**：矮壯、紅鬍子編成粗辮、一身口袋；身邊一台堆滿貨的手拉車。
> **顏色**（`hub.json`）：髮色鏽紅 `#a8331f`；服裝芥末赭黃 `#b08a3c`。**主城動作**：待機（站在貨車旁）。

### 2. 行商本人（`npc_trader`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/npc/npc_trader_sheet_v1.png`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Brokk, Dwarf Trader, a stout dwarf merchant about three quarters of a human's height but with the shoulder width of a grown man, a barrel chest, short strong legs and large hands (adult dwarf proportions, NOT a child). Monolithic one-piece character mesh in a clean A-pose: feet shoulder-width apart, legs clearly separated, arms straight and held away from the body at about 45 degrees, empty hands with fingers slightly apart, head upright, neutral face.
Design details:
- Shrewd, friendly middle-aged face with a big nose.
- Rust-red hair (#a8331f) tied back in a low thick braid; a long rust-red beard split into two thick sculpted braids ending at the belt with small bronze rings (solid clumped volumes, NO thin strands).
- Knee-length coat of mustard-ochre wool (#b08a3c) with a fur-trimmed collar (solid sculpted fur), worn leather elbow patches, and many small leather pouches sewn flat to the front.
- Wide leather belt with a large bronze buckle and a ring of keys tied flat against the hip.
- Brown trousers and heavy flat-soled leather boots.
- No backpack, no weapon, nothing hanging loose that hides the arms or the gap between the legs.
```

### 2-1. 行商的貨車（`prop_trader_cart`）— 不對稱，兩張 2 視角圖 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/prop_trader_cart_sheet_a_v1.png`（正面＋左側面）與 `_sheet_b_v1.png`（背面＋右側面）。生 A 時上傳行商人物圖當比例參考；生 B 時再加上傳 A。下載庫的 `55_merchant_market_stall` 是攤位，可當替代方案。

**A 張（正面＋左側面）**

```text
Reference sheet for 3D modeling. One single object shown exactly two times side by side, from left to right:
FRONT view, SIDE view (facing left edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image ONLY as the exact scale reference. Do NOT draw the merchant or any person.

Subject: Dwarf Trader's Hand Cart, a parked two-wheeled hand cart; the front view looks along the two long pulling shafts that rest on the ground.
Design details:
- Bed about as high as the dwarf's chest, low plank sides, iron-banded spoked wheels as tall as his shoulders.
- Piled high but tidily with goods that are solid, fixed in place and clearly separated: open crates of raw ore chunks (dull grey iron, copper-green, a few dark red stones), tied sacks, rolled furs, a bundle of old swords and a dented round shield, a small iron-bound chest.
- A wooden post at the back-left corner holds a hanging unlit iron lantern and a small painted wooden sign with a coin symbol and NO letters.
- Nothing overhangs past the wheels; NO loose ropes, NO flames.
```

**B 張（背面＋右側面）**

```text
Reference sheet for 3D modeling. One single object shown exactly two times side by side, from left to right:
BACK view, SIDE view (facing right edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

The attached image of the cart is the design reference: draw exactly the same cart, with the same goods in the same places, seen from the back and from the right side. Use the attached merchant image ONLY as the scale reference and do NOT draw any person.

Subject: Dwarf Trader's Hand Cart, the same parked two-wheeled hand cart.
Design details:
- Same plank bed, iron-banded spoked wheels, crates of ore, sacks, furs, sword bundle, round shield and iron-bound chest as in the attached image.
- The lantern post with its unlit iron lantern and the wordless coin sign stands at the same corner as in the attached image.
- Nothing overhangs past the wheels; NO loose ropes, NO flames.
```

### 2-2. 行商的秤（`prop_trader_scale`，可選） 【素材庫：下載庫 35】

> **做法**：不生圖。用下載庫 35 商人天秤，降面、換成侏儒做工的暗銅色調，放在貨車上。

---

## 三、符文鐵匠・辛德里（`npc_smith`）

> **身分**：精煉裝備的侏儒鐵匠；劇情上是揭開號角真相的人。**特色**：矮壯、短髮、粗辮黑鬍、皮圍裙、捲袖露出粗壯前臂；在刻著符文的鐵砧上打鐵。
> **顏色**（`hub.json`）：髮色近黑深褐 `#2b2420`；服裝暗牛血紅 `#7a2a2a`。
> **主城動作**：**打鐵**——右手鐵槌、左手火鉗夾著燒紅的劍胚，對著鐵砧敲。Mixamo 有沒有合用的動作在 WP7.9 實測；沒有就用動作關鍵影格 JSON。
> **發光**：鐵砧符文與劍胚在遊戲裡用發光材質；參考圖只畫成亮橘色，不畫光暈。

### 3. 鐵匠本人（`npc_smith`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/npc/npc_smith_sheet_v1.png`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Sindri, Rune Smith, a stout dwarf blacksmith about three quarters of a human's height but with the shoulder width of a grown man, a powerful barrel chest, very thick muscular forearms, short strong legs and large scarred hands (adult dwarf proportions, NOT a child). Monolithic one-piece character mesh in a clean A-pose: feet shoulder-width apart, legs clearly separated, arms straight and held away from the body at about 45 degrees, empty hands with fingers slightly apart, head upright, neutral face.
Design details:
- Weathered, serious face with heavy brows.
- Short-cropped near-black dark brown hair (#2b2420); a long near-black beard woven into one thick sculpted braid tucked under the top edge of the apron (solid clumped volume, NO thin strands).
- Work shirt of dark oxblood-red wool (#7a2a2a) with the sleeves rolled up above the elbows, bare forearms.
- Heavy brown leather blacksmith's apron from chest to knees, scorched and stained, held by a neck strap and a waist belt; thick leather wrist guards.
- Dark trousers and heavy flat-soled leather boots with iron toe caps.
- No gloves, no tools, no hammer, nothing hanging loose that hides the arms or the gap between the legs.
```

### 3-1. 鐵匠的鐵砧（`prop_smith_anvil`） 【素材庫：下載庫 03＋改樣本】

> **做法**：不生圖。用下載庫 03 鐵砧，前後兩面刻深符文（槽內填暖橘色，平塗不發光暈），底下在 Blender 加兩道鐵箍的粗樹樁；照下面英文。第二章的符文砧台（map02 E-2）也是同一個來源。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Rune Anvil, a large blacksmith's anvil on a thick round tree-stump base bound with two iron bands; the working face is at the height of the dwarf smith's waist.
Design details:
- Heavy dark forged-iron anvil with a long tapered horn on one end and a square heel on the other, a hardy hole and a round punch hole in the heel, a polished, slightly hammer-worn working face.
- Runes cut deep into the front and back faces of the anvil body, the grooves filled with a bright warm orange color as if heated from inside (flat color only, NO glow halo).
- A few hammer marks and scale flakes on the stump.
- NO fire, NO sparks, NO tools.
```

### 3-2. 鐵匠的鐵槌（`prop_smith_hammer`） 【素材庫：下載庫 22】

> **做法**：不生圖。用下載庫 22 鐵匠鎚，握把加皮革纏繞、鎚頭兩側壓一個小符文，尺寸配侏儒的大手。原點 `grip_center`，掛 `socket_hand_r`。

### 3-3. 火鉗與燒紅的劍胚（`prop_smith_tongs`） 【Blender】

> **做法**：不生圖。火鉗是簡單硬物，照 `Core_Prop_Pipeline.md` 走 Blender 程序建模，劍胚可拿下載庫單手劍的刀身改粗胚。掛 `socket_hand_l`。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Model orientation: upright (jaws and blade straight UP, handle ends straight DOWN).
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Smith's Tongs holding a half-forged sword blank; the closed tongs are as long as the dwarf's arm.
Design details:
- Dark forged-iron tongs with a thick rivet at the pivot and two straight handles.
- The jaws grip the tang of a straight double-edged sword blank, still rough from the hammer.
- The blank glows bright orange-yellow at the tip, fading to dull red and then dark grey toward the jaws (flat color only, NO glow halo).
- Thick solid geometry; NO sparks, NO smoke.
```

---

## 四、吟遊史官・布拉吉（`npc_skald`）

> **身分**：北歐吟遊詩人（skald），把玩家的事蹟寫進史詩，管成就與抽選特權。**特色**：年長、灰髮後梳、修整過的灰鬍；板岩藍長衫配刺繡下襬、短披肩以大圓扣固定；背著里拉琴；站在放著史冊的書台旁。
> **顏色**（`hub.json`）：髮色灰 `#9aa0a6`；服裝板岩藍 `#3b4a6b`。**劇情**：外觀保持中性，反派伏筆交給台詞與光影。**主城動作**：待機（之後可加「撥琴」的變化）。

### 4. 史官本人（`npc_skald`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/npc/npc_skald_sheet_v1.png`（胸前有琴的背帶，琴本身另外生成）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Bragi, Skald Chronicler, an older Norse court poet and storyteller, a man in his late fifties, lean and upright, with a warm, eloquent face and bright eyes. Monolithic one-piece character mesh in a clean A-pose: feet shoulder-width apart, legs clearly separated, arms straight and held away from the body at about 45 degrees, empty hands with fingers slightly apart, head upright, neutral face.
Design details:
- Ash-grey hair (#9aa0a6) swept back from the forehead to the nape; a neatly trimmed grey beard with one small braid at the chin (solid clumped volumes, NO thin strands).
- Long tunic of slate-blue wool (#3b4a6b) reaching just above the knees, split at the sides so the legs move freely; hem and cuffs embroidered with a pale silver knotwork band.
- Short shoulder mantle of darker blue wool ending above the elbows, fastened at the chest with a large round silver brooch.
- Tooled leather belt with a small ink horn and a quill case hanging flat against the hip.
- Grey wool trousers wrapped with leg bindings below the knee; soft flat-soled leather boots.
- A wide leather strap crosses his chest for a musical instrument, but the instrument itself is NOT drawn.
- No hat, no cloak, no instrument, nothing hanging loose that hides the arms or the gap between the legs.
```

### 4-1. 史官的里拉琴（`prop_skald_lyre`） 【素材庫：下載庫 18】

> **做法**：不生圖。用下載庫 18 吟遊里拉琴，長度調到史官手肘到指尖那麼長，降面、木頭換成舊北地木色。

### 4-2. 史官的書台與史冊（`prop_skald_lectern`） 【Blender】

> **做法**：不生圖。書台是斜面木架加一本厚書，AGY 照下面英文建。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Chronicle Lectern, a standing wooden lectern for reading aloud, the slanted top at the height of the skald's chest.
Design details:
- Dark carved oak on a single thick post with three feet, knotwork carved on the post.
- A very large open chronicle book on top: thick pages filled with lines of handwriting too small to read and a few small painted illustrations, a red ribbon bookmark; leather cover with bronze corners and a bronze clasp.
- A quill in a small bronze ink pot and a short unlit candle in an iron holder, fixed to the side of the lectern.
- NO readable text anywhere, NO flames, NO loose pages.
```

### 4-3. 斷弦的里拉琴（`prop_skald_lyre_broken`，可選，不在 v1.0） 【改樣本：4-1 里拉琴】

> **做法**：不生圖。用 4-1（下載庫 18）的琴改成斷弦、裂開的樣子，照下面英文。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Model orientation: upright.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Base model: the skald lyre (library 18). Make the same lyre, now damaged and abandoned.

Subject: Broken Skald's Lyre.
Design details:
- Four of the six strings are snapped and curl short (thick, solid) from the tailpiece and the pegs; two strings remain.
- One arm has a long deep crack; the carrying strap is torn off.
- Same dark maple, knotwork and bronze fittings as the base lyre, darker and dustier.
- NO blood, NO text, NO glow.
```

---

## 五、馴獸師・艾拉（`npc_beastmaster`）

> **身分**：照顧寵物（餵食、配件、進化）。**特色**：野地出身的女性；一張完整的狼皮披肩**只蓋左肩**（不對稱，所以兩張 2 視角圖）；身邊站著一隻大灰狼。
> **顏色**（`hub.json`）：髮色栗褐 `#8c5a2b`；服裝森林綠 `#3f6b3a`。
> **經典動物**：成年北地灰狼，是馴獸師自己的狼，不是寵物的幼狼或霜牙狼（灰褐、比霜牙狼大、沒有冰霜特徵）。**主城動作**：待機；狼用自己的坐下、待機動作。

### 5. 馴獸師本人（`npc_beastmaster`）— 不對稱，兩張 2 視角圖 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/npc/npc_beastmaster_sheet_a_v1.png`（正面＋左側面）與 `_sheet_b_v1.png`（背面＋右側面）；生 B 時上傳 A。

**A 張（正面＋左側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
FRONT view, SIDE view (facing left edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Eira, Beast Tamer, a wilderness woman in her late twenties, lithe and weathered by outdoor life, with a calm, watchful face and a thin pale scar across one cheek. Monolithic one-piece character mesh in a clean A-pose: feet shoulder-width apart, legs clearly separated, arms straight and held away from the body at about 45 degrees, empty hands with fingers slightly apart, head upright, neutral face.
Design details:
- Chestnut-brown hair (#8c5a2b) cut to the jaw at the sides, with one thick sculpted braid at the back reaching the base of the neck, held by a carved bone bead (NO thin strands).
- Fitted forest-green wool tunic (#3f6b3a) to mid-thigh with laced leather side panels.
- Over her LEFT shoulder only: a short pelt of grey wolf fur, thick solid clumped fur, fastened by a leather strap across the chest to the right hip, ending above the left elbow; her right shoulder has no fur.
- Wide leather belt with a flat pouch and a bone whistle on a cord tied flat to it; thick fingerless leather gloves; a small necklace of animal teeth.
- Brown leather leggings; soft flat-soled fur-lined boots wrapped with leather laces to the knee.
- No cloak, no weapon, no animal, nothing hanging loose that hides the arms or the gap between the legs.
```

**B 張（背面＋右側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
BACK view, SIDE view (facing right edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

The attached image is the design reference: draw exactly the same woman with the same outfit, colors and proportions, seen from the back and from the right side, in the same A-pose.

Subject: Eira, Beast Tamer, the same character as in the attached image.
Design details:
- Chestnut-brown hair (#8c5a2b) with the thick back braid and carved bone bead clearly visible in the BACK view.
- Forest-green wool tunic (#3f6b3a) with laced leather side panels.
- The grey wolf pelt covers only her LEFT shoulder: in the BACK view it is on the left side of the image (her left side, seen from behind); in the RIGHT SIDE view her right shoulder has no fur, and only the chest strap is visible.
- Same belt, pouch, bone whistle, fingerless gloves, leggings and laced fur-lined boots.
- No cloak, no weapon, no animal, nothing hanging loose that hides the arms or the gap between the legs.
```

### 5-1. 馴獸師的狼（`npc_beastmaster_wolf`）— 四足 【免費模型優先，Tripo 備案】

> 先照 `08-asset-pipeline.md` 5.2 找免費現成模型，找不到才用這張。存至：`%EG_ART_SOURCE%/ref3d/npc/npc_beastmaster_wolf_sheet_v1.png`；上傳馴獸師 A 張當比例參考。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.

Use the attached image ONLY as the exact scale reference. Do NOT draw the tamer or any person.

Subject: Tamer's Grey Wolf, a large northern grey wolf, calm and alert, its back at the height of the tamer's hip (larger than an ordinary wolf). Neutral standing four-legged pose with all four legs straight, well-separated, and paws planted flat on the ground (clear gap between front/back and left/right legs for clean 3D rigging).
Design details:
- Thick grey-brown coat with a lighter cream chest and muzzle and a darker saddle along the back, drawn as large solid clumped tufts (NO wispy fur strands).
- Amber eyes, ears up, mouth closed, head level; bushy tail held low and clear of the hind legs.
- A simple braided leather collar with one carved bone bead.
- NO frost, NO glow, NO armor.
```

---

## 備案：頭部特寫（只在一體成形的臉糊掉時才用） 【Tripo 備案】

一體成形的人物在主城鏡頭下通常夠用；角色面板或對話要近拍、臉又生得不清楚時，才另生一張頭部特寫，由我在 Blender 換頭。**先不用生**，WP7.9 看過 Tripo 的結果再決定。上傳那位 NPC 的人物定稿圖。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

The attached image is the design reference: this is the same character, with exactly the same face, hair, beard and colors.
Subject: a close-up of ONLY this character's head and neck, from the top of the head (including the helmet if the character wears one) down to the base of the neck, ending in a clean horizontal cut; no shoulders, no clothing below the collar. Head upright, neutral face, eyes open looking straight ahead.
```

---

## 生成後的檢查清單（不合就重生）

1. 每個視角是同一個設計、同一條地平線、同比例，沒有多出來的人、手或道具。
2. 人物是 A 字站姿、空手、手指分開、兩腿之間有空隙；手臂沒有被衣服或毛皮遮住。
3. 頭髮與鬍子是大塊髮束或粗辮，沒有細碎髮絲。
4. 髮色與服裝主色和 `hub.json` 一致，沒有多出來的鮮豔顏色。
5. 沒有文字、標籤、浮水印；書頁、地圖與招牌上沒有讀得出來的字。
6. 發光的部分（鐵砧符文、劍胚）只是亮橘色，沒有光暈與火花。
7. 侏儒是成年侏儒比例：矮、肩寬和人類男性差不多、手腳粗大，不是小孩的比例。
8. 兩張 2 視角圖（馴獸師、貨車）的 A、B 是同一個設計，不對稱的部位在正確的一側。
