# 玩家角色樣品：女法師（已完成）、劍士男女、男法師、男性基底、髮型與全身組裝參考 參考圖 Prompt 總表

> **世界觀與視覺基準（對齊 `05-art-direction.md`、`01-spec.md` D-28、`02-naming.md`）**：
> - **定位**：玩家是北歐盟軍的最後戰士；劍士要「奇幻帥氣北歐風」，男法師與已完成的女法師同一套語言（使用者 2026-12-11）。
> - **風格與色調**：奇幻寫實北歐（Realistic dark-fantasy Norse setting）；鍛鋼、鎖甲、狼毛、皮革、亞麻與暗金刺繡；55° 俯視鏡頭下靠肩甲、毛領與法師帽剪影分辨職業。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。
> - **通用三視圖規則**：玩家部件左右對稱，一律 1 張 16:9 三視圖（`FRONT / LEFT SIDE / BACK`）；頭髮與服裝只畫部件本身（空心、沒有頭和身體）。
> - **染色**：可染色布料一律中藍 `#3f6fa8`，可染色頭髮一律中性淺灰 `#b8b8b8`（`Core_Character_Pipeline.md` Stage 1；D-28 創角只選服裝顏色、髮型、髮色）。
> - **部件邊界**（`08-asset-pipeline.md` 4.4）：上衣到腰帶、領口不高過脖子中段；下衣腰帶到腳踝；鞋子只到腳踝、平底；頭飾在帽線與耳朵以上、不做護頸。
> - **已完成**：女性的身體、頭、辮冠、黑長髮與女法師全套（法袍上下衣、鞋子、法師帽），列在「〇、已完成」一章，標（已完成），不用再生。武器、盾、法杖先用下載庫（單手劍 `56`～`65`、雙手劍 `66`～`70`、圓盾 `12`、法杖 `05`）；第 1 套的鳶盾、古木法杖見第六章。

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

所有參考圖都放 `%EG_ART_SOURCE%/ref3d/player/<ID>_sheet_v1.png`。

| 類別 | 名稱 | ID | 上傳的合身依據 | 預算（面／貼圖） |
| --- | --- | --- | --- | --- |
| 已完成 | 女性基底與女法師全套 8 件 | 見「〇、已完成」 | — | — |
| 基底 1 | 男性基底身體 | `body_m` | 不用上傳 | 6k～9k／2K |
| 基底 2 | 男性頭部特寫 | `head_m` | `body_m` 定稿圖 | 4k～6k／2K |
| 劍士 1 | 劍士上衣（男） | `top_plate_m` | `body_m` | 5k～8k／2K |
| 劍士 2 | 劍士下衣（男） | `bottom_plate_m` | `body_m` | 4k～6k／2K |
| 劍士 3 | 劍士鞋子（男女共用） | `shoes_plate` | `body_m` | 1.5k～3k／1K |
| 劍士 4 | 劍士鋼盔（男女共用） | `headgear_plate_helm` | `head_m` | 1.5k～4k／1K |
| 劍士 5 | 劍士上衣（女） | `top_plate_f` | `body_f_sheet_v2` | 5k～8k／2K |
| 劍士 6 | 劍士下衣（女） | `bottom_plate_f` | `body_f_sheet_v2` | 4k～6k／2K |
| 法師 1 | 法袍上衣（男） | `top_robe_m` | `body_m`＋（可選）`top_robe_f` | 5k～8k／2K |
| 法師 2 | 法袍下衣（男） | `bottom_robe_m` | `body_m`＋（可選）`bottom_robe_f` | 4k～6k／2K |
| 髮型 | 男 8 款 | `hair_m_01`～`hair_m_08` | `head_m` | 4k～8k／1K |
| 髮型 | 女 7 款 | `hair_f_02`～`hair_f_08` | `head_f` | 4k～8k／1K |
| 武器 | 古木法杖、鳶盾（第六章，路徑在 weapon 資料夾） | `weapon_oak_staff_01`、`shield_kite_01` | 不用上傳 | 3.5k～6k／1～2K |
| 全身 | 劍士男女、法師男女（含武器）4 張 | `full_plate_m／_f`、`full_robe_m／_f` | 身體＋頭＋該職業部件定稿 | 不建模，只給 AGY 組裝對照 |

> **鞋子和頭飾男女共用**：同一職業的鞋子與帽子男女長一樣，只生一次、做一個模型。劍士鞋子與鋼盔照男性身體與頭生（尺寸較大），女角直接共用；法師直接用已完成的 `shoes_robe_f`、`headgear_mage_hat_f`，不另生男版。

---

## 生成與使用方式

- **每段 ```text 直接整段貼上**（已含通用段落）。nano banana 3：寬 16:9、最高解析度、一次一張；不合就重生，不要局部修圖。
- **順序**：`body_m` → `head_m` → 男性部件與髮型；女性部件直接用已定稿的 `body_f_sheet_v2`、`head_f`。
- **上傳**：合身依據一律放第一張；男法師可另附女法師同部位的定稿圖當第二張（風格參考），讓男女法袍看起來是同一套。
- **姿勢預檢**：服裝圖送 Tripo 前一律先跑 `tools/tripo/check_pose.py`，與身體差超過 5° 先給你看疊圖。
- **版本**：重生的把 `v1` 改成 `v2`，舊的留著。不能有浮水印。
- **長髮**：標「長」的髮型過肩，配方要加 `has_long_hair`（垂到胸前的再加 `has_chest_strands`），走離線次級骨（`08-asset-pipeline.md` 4.4 的 2026-12-06 修訂）。
- **待補的命名**：`02-naming.md` 的髮型列、鞋子與頭飾 ID（`shoes_plate`、`headgear_plate_helm`；男女共用不加 `_m／_f`；法師的 `shoes_robe_f`、`headgear_mage_hat_f` 是現有檔名，要不要改成共用名稱由你決定）、`hair_m_05`～`08`、`hair_f_05`～`08`）請在本機補上。

---

## 〇、已完成：女性基底與女法師全套（8 件＋持物 2 件）（已完成）

> **（已完成）** 這一章的東西都已經在專案做好（2026-11-28～12-06），列出來讓規劃書完整，**不用再生**。模型與組裝配方：`recipes/parts/`、`recipes/characters/player_f_mage.json`（女法師全套：長髮＋法師帽＋法杖＋圓盾，已試作通過）。
> 提示詞取自專案 `docs/proposals/asset-prompts-pilot.md`（2026-11-15、11-28 版）。黑長髮與法師帽的提示詞專案裡沒有記錄，只有參考圖。
> 男性與劍士部件照同一套規則；本檔後面各段的 prompt 已經把共用段併進去。

| 編號 | 名稱 | ID | 參考圖（`%EG_ART_SOURCE%/ref3d/player/`） | 模型 | 預算 |
| --- | --- | --- | --- | --- | --- |
| 〇-1 | 女性基底身體 | `body_f` | `body_f_sheet_v2.jpg` | Tripo 多視圖 v2，Mixamo 綁骨 | 8k 面 |
| 〇-2 | 女性頭部特寫 | `head_f` | `head_f_sheet_v1.jpg` | Tripo 多視圖 v2 | 5k 面 |
| 〇-3 | 辮冠髮型 | `hair_f_01` | `hair_f_01_sheet_v2.jpg` | Tripo 多視圖 v2 | 7k 面 |
| 〇-4 | 過肩黑長髮 | `hair_f_long_black` | `hair_f_long_black_sheet_v1.jpg` | Tripo 多視圖 v1，長髮次級骨 | 7k 面 |
| 〇-5 | 法袍上衣（女） | `top_robe_f` | `top_robe_f_sheet_v1.jpg` | Tripo 多視圖 v2 | 5k～8k 面 |
| 〇-6 | 法袍下衣（女） | `bottom_robe_f` | `bottom_robe_f_sheet_v1.jpg` | Tripo 多視圖 v2，裙片骨 | 4k～6k 面 |
| 〇-7 | 法師鞋子（男女共用） | `shoes_robe_f` | `shoes_robe_f_sheet_v1.jpg` | Tripo 多視圖 v2 | 3k 面 |
| 〇-8 | 法師帽（男女共用） | `headgear_mage_hat_f` | `headgear_mage_hat_f_sheet_v1.jpg` | Tripo 多視圖 v1 | 3k 面 |
| 〇-9 | 法杖 | `weapon_oak_staff` | 不用生 | 下載庫 05 水晶法杖 | — |
| 〇-10 | 圓盾 | `shield_round_01` | 不用生 | 下載庫 12 維京圓盾 | — |

### 〇-0. 共用段（每張都貼在最前面）（已完成）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (a profile facing the left edge of the image), BACK view.
All three are the same subject with the same design, at the same scale, on the same ground line,
evenly spaced, not overlapping, each one fully inside the frame with empty margin around it.
Orthographic look: no perspective distortion, camera at mid-height, no tilt.
The design is left-right symmetric.
Plain flat light-grey background (#d9d9d9). No floor, no cast shadows, no props, no text, no labels,
no arrows, no frame.
Flat, even, shadowless studio lighting. No rim light, no depth of field, no motion blur.
Realistic dark-fantasy style in a Norse setting, physically based materials, matte surfaces with clearly
readable detail and color. Original design, not based on any existing game or artwork.
Wide 16:9 image, highest resolution available.
```

### 〇-1. 女性基底身體（`body_f`） 【Tripo】（已完成）

> 定稿用 `body_f_sheet_v2.jpg`。不用上傳參考圖。

```text
Subject: the base body for a customizable game character, a neutral anatomy reference like an artist's
figure mannequin; clothing is added later as separate pieces. An adult woman, athletic build, realistic
proportions (about 7.5 heads tall), standing in an A-pose: feet shoulder-width apart, legs straight and
clearly separated, arms straight and held away from the body at about 45 degrees, palms facing the
thighs, fingers relaxed and slightly apart, neutral face looking straight ahead, mouth closed.
Completely bald, no hat (hair is added later as a separate piece).
She wears only plain, modest underwear: a simple close-fitting strapless breast band and simple
close-fitting briefs with full coverage, both in matte dark-grey cloth (#4a4a4a), with no pattern, no
lace and no logo. Nothing else: bare shoulders, bare arms, bare midriff, bare legs, barefoot with both
feet flat on the ground.
One even, natural skin tone over the whole body. No tattoos, no scars, no body hair, no jewelry.
No shirt, no trousers, no shoes, no belt, no cloak, no armor, no weapon, no bag.
No blue anywhere in the image.
```

### 〇-2. 女性頭部特寫（`head_f`） 【Tripo】（已完成）

> 上傳 `body_f` 定稿圖（男性 `head_m` 用同一段，見第 2 段）。

```text
Use the attached image as the character reference: this is the same person, with the same face, the same
skin tone and the same bald head.
Subject: a close-up of only this person's head and neck, ending at the base of the neck, with no
shoulders and no clothing visible. The head fills most of the height of the frame.
Bald, no beard, neutral expression, mouth closed, eyes open and looking straight ahead, ears visible.
```

### 〇-3. 辮冠髮型（`hair_f_01`） 【Tripo】（已完成）

> 共用段 → 髮型共用段 → 最後一行髮型描述。上傳 `head_f` 定稿圖。定稿用 `hair_f_01_sheet_v2.jpg`（v1 畫了半透明脖子，重生過）。

髮型共用段：

```text
Use the attached image only as the fit reference: the hair must fit this exact head (the same head size,
the same hairline and the same ear position), and it is drawn in the same three views, at the same
framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent
head or neck. Where the head would be there is only the plain background; the opening for the face is
empty, and through it only the inside of the hair piece is visible.
Hair rules: the hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte,
with no highlights of any other color (it will be tinted later). The hair is made of solid, clumped,
sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or
at the crown.
The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck,
nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past
the ears (so that collars, shoulder armor and headgear never pass through it).
No hat, no helmet, no metal ornaments, no beard.
Hairstyle:
```

髮型描述（接在最後）：

```text
a thick braid wrapped around the head like a crown, the rest of the hair pinned up high on the back of the head, leaving the nape clear.
```

### 〇-4. 過肩黑長髮（`hair_f_long_black`） 【Tripo】（已完成）

> 專案沒有記錄提示詞，只有參考圖 `hair_f_long_black_sheet_v1.jpg`。女法師用這款；已加長髮次級骨，和法師帽一起戴的帽線遮罩也做好了（2026-12-04～12-06）。

### 〇-5～〇-7. 法袍上衣、下衣、鞋子（`top_robe_f`、`bottom_robe_f`、`shoes_robe_f`） 【Tripo】（已完成）

> 每張的組成：共用段 → 部件共用段 → 該部件的規則 → 該部件的描述。上傳 `body_f_sheet_v2` 當合身依據。生好先用 `check_pose.py` 量袖子和腿的角度，差超過 5° 要重生。

部件共用段：

```text
Use the first attached image only as the fit reference: the garment must fit this exact body in this
exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the
attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the
attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide
apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product
shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck,
no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are
empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags,
  no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and
  fur keep their natural colors.
Style: fantasy-realistic, elegant and lively rather than stiff, plain or purely historical: layered
cloth panels, fine filigree embroidery, delicate lace or fur trims, ornate metal clasps and buckles,
visible stitching, leather straps and lacing, subtle wear. Realistic materials and proportions; no
cartoon or anime look.
```

**〇-5. 上衣**（`top_robe_f`）（已完成）　部件規則：

```text
This is the UPPER piece only. It covers the body from the middle of the neck down to the natural waist,
and the arms down to the wrists. A wide belt sits at the natural waist and is the bottom edge of this
piece; nothing hangs below the belt. The collar ends at the middle of the neck or lower; nothing rises
behind the head or the nape. No trousers, no skirt, no leg armor, no boots.
```

描述：

```text
Piece: an elegant corset-shaped bodice in mid-blue linen with a cream inner front panel closed by small
brass buttons, dark leather lacing down both sides, and a low standing collar fastened at the throat with
a small ornate gold clasp. Long fitted sleeves that widen slightly into embroidered cuffs at the wrists.
Dark-gold filigree embroidery along the seams, the collar and the cuffs; thin cream lace edging at the
neckline. A wide brown leather belt with an ornate brass buckle at the natural waist.
```

**〇-6. 下衣**（`bottom_robe_f`）（已完成）　部件規則：

```text
This is the LOWER piece only. It covers the body from the natural waist down to the ankle bones.
Its top edge is a slim, flat, plain waistband at the natural waist, with no belt, no buckle and nothing
above it (the belt belongs to the upper piece and will cover this waistband). The hem ends at the ankle
bones; nothing covers the feet. The two legs stay clearly separated; no full skirt that wraps both legs
together. No shirt, no armor above the waist, no boots or shoes.
```

描述：

```text
Piece: a layered skirt worn over fitted dark-grey trousers. At the front, a cream apron panel with
dark-gold floral embroidery and a lace hem, reaching the knees. At the back and at each side, a separate
longer mid-blue panel with a pointed, dagger-cut hem reaching mid-calf, bordered with dark-gold
embroidery. The panels are separate from each other and open between them, so the legs stay clearly
separated. The trouser hems end at the ankle bones.
```

**〇-7. 鞋子**（`shoes_robe_f`，男女共用）（已完成）　部件規則：

```text
This is the SHOES piece only: one pair, left and right, standing exactly where the feet of the reference
body stand and the same distance apart. They cover the feet up to just above the ankle bones and no
higher. Flat soles with no raised heel; the feet stand flat on the ground exactly like the reference
body. No trousers, no legs, no socks; the boot openings are empty.
```

描述：

```text
Piece: flat-soled dark brown leather ankle boots with a folded mid-blue cuff, small brass buckles and
fine gold filigree trim on the toe.
```

### 〇-8. 法師帽（`headgear_mage_hat_f`，男女共用） 【Tripo】（已完成）

> 專案沒有記錄提示詞，只有參考圖 `headgear_mage_hat_f_sheet_v1.jpg`。戴帽時頭髮用帽線縮小遮罩，不穿模（2026-12-04）。

### 〇-9、〇-10. 法杖、圓盾 【素材庫】（已完成）

> 不生圖。法杖用下載庫 05 水晶法杖（`weapon_oak_staff`，掛右手，長 1.65 m），圓盾用下載庫 12 維京圓盾（`shield_round_01`，掛左手）。握杖與持盾姿勢已調好（2026-12-03）。

---

## 一、男性基底（2 張）

### 1. 男性基底身體（`body_m`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/body_m_sheet_v1.png`（沿用 `asset-prompts-pilot.md` A1，只穿深灰內褲；不用上傳參考圖）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: the base body for a customizable game character, a neutral anatomy reference like an artist's figure mannequin; clothing is added later as separate pieces. An adult Norse man in his late twenties, athletic warrior build with broad shoulders, realistic proportions (about 7.5 heads tall, about 1.80 meters), standing in an A-pose: feet shoulder-width apart, legs straight and clearly separated, arms straight and held away from the body at about 45 degrees, palms facing the thighs, fingers relaxed and slightly apart, neutral face looking straight ahead, mouth closed.
Design details:
- Completely bald, clean-shaven, no hat (hair is added later as a separate piece).
- Only plain, modest underwear: simple close-fitting briefs with full coverage in matte dark-grey cloth (#4a4a4a), no pattern, no logo.
- Bare chest, bare arms, bare legs, barefoot with both feet flat on the ground.
- One even, natural skin tone over the whole body. No tattoos, no scars, no body hair, no jewelry.
- No shirt, no trousers, no shoes, no belt, no cloak, no armor, no weapon, no bag. No blue anywhere in the image.
```

### 2. 男性頭部特寫（`head_m`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/head_m_sheet_v1.png`；上傳 `body_m` 定稿圖。之後的髮型、鋼盔、法師帽都以這張為合身依據。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image as the character reference: this is the same man, with the same skin tone and the same bald head.
Subject: a close-up of ONLY this man's head and neck, ending at the base of the neck in a clean horizontal cut, with no shoulders and no clothing visible. The head fills most of the height of the frame.
Design details:
- A handsome young Norse warrior's face: strong jaw and cheekbones, straight nose, steady confident eyes, calm expression.
- Bald, clean-shaven with no beard and no stubble, neutral expression, mouth closed, eyes open looking straight ahead, ears fully visible.
- No scars, no tattoos, no makeup, no jewelry.
```

---

## 二、劍士套裝（男女同一套設計，6 件；女下衣先用男版改）

> **設計**：英雄感的北歐鍛鋼甲——胸甲刻凸起的結紋帶、三層鱗片肩甲配一圈厚狼毛領、鎖甲袖、刻紋護腕；下衣是鱗甲裙片＋護膝脛甲；鋼片皮靴。可染色的布料（內襯棉甲、裙片底布）是中藍 `#3f6fa8`。
> 取代 `asset-prompts-pilot.md` A4 原本偏優雅鑲金的 `top／bottom／shoes_plate_f` 描述。女版胸甲照身體曲線、寫實實用，不誇張。
> 上衣、下衣男女各一張；**鞋子和鋼盔男女共用，只生一次**。
> 毛領只到脖子根部附近，不高過脖子中段，也不往後頸堆高（馬尾、髮髻在那裡）。

### 3. 劍士上衣（男）（`top_plate_m`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/top_plate_m_sheet_v1.png`；上傳 `body_m` 定稿圖。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.

This is the UPPER piece only. It covers the body from the middle of the neck down to the natural waist, and the arms down to the wrists. A wide belt sits at the natural waist and is the bottom edge of this piece; nothing hangs below the belt. The collar ends at the middle of the neck or lower; nothing rises behind the head or the nape. No trousers, no skirt, no leg armor, no boots.

Piece: a heroic Norse warrior's upper armor. A fitted forged-steel cuirass shaped to the reference body, with a raised band of engraved interlaced knotwork across the chest and down the center line, and a small round bronze boss at the sternum. Layered steel pauldrons made of three overlapping rows of scale plates edged with riveted dark leather, kept close to the shoulders. A thick, solid ring of grey wolf fur sits low around the base of the neck like a collar ruff (sculpted clumped fur, no loose hairs), staying below the middle of the neck and not rising behind the nape. A mid-blue quilted gambeson shows at the collar edge and at the upper arms under the pauldrons. Long fitted riveted mail sleeves reach the wrists; dark leather bracers set with small engraved steel plates and buckled straps. A wide dark leather belt at the natural waist with a round iron buckle engraved with knotwork.
```

### 4. 劍士下衣（男）（`bottom_plate_m`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/bottom_plate_m_sheet_v1.png`；上傳 `body_m` 定稿圖。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.

This is the LOWER piece only. It covers the body from the natural waist down to the ankle bones. Its top edge is a slim, flat, plain waistband at the natural waist, with no belt, no buckle and nothing above it (the belt belongs to the upper piece and will cover this waistband). The hem ends at the ankle bones; nothing covers the feet. The two legs stay clearly separated; no full skirt that wraps both legs together. No shirt, no armor above the waist, no boots or shoes.

Piece: fitted dark-grey wool trousers. From the waistband hang four separate overlapping tassets (front, back and both sides): rows of riveted steel scale plates on mid-blue cloth panels with knotwork-embroidered edges, reaching mid-thigh and split between each other so the legs move freely. Engraved steel knee cops; steel greaves over the shins held with dark leather straps. The trouser hems end at the ankle bones.
```

### 5. 劍士鞋子（男女共用）（`shoes_plate`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/shoes_plate_sheet_v1.png`；上傳 `body_m` 定稿圖。女角穿同一雙，綁到 `body_f` 時在 Blender 縮放合腳即可。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.

This is the SHOES piece only: one pair, left and right, standing exactly where the feet of the reference body stand and the same distance apart. They cover the feet up to just above the ankle bones and no higher. Flat soles with no raised heel; the feet stand flat on the ground exactly like the reference body. No trousers, no legs, no socks; the boot openings are empty.

Piece: one unisex design worn by both men and women: flat-soled dark leather ankle boots with articulated steel plates over the top of each foot, engraved steel toe caps, leather straps with small iron buckles around the ankle, and a thin band of solid grey fur at the boot cuff.
```

### 6. 劍士鋼盔（男女共用）（`headgear_plate_helm`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/headgear_plate_helm_sheet_v1.png`；上傳 `head_m`。女角戴同一頂（頭盔照男性頭圍生，女頭戴得下）。頭飾規則：帽線與耳朵以上、不做護頸；戴上時頭髮走 `hat_shrink`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the head-size fit reference: the helmet must fit comfortably over this exact head with slight room for hair underneath, drawn in the same three views and scale.
Subject: ONLY the helmet itself, floating upright at its natural wearing position on an invisible head. Do not draw any head, face, hair, neck, skin, stand or mannequin, and no faint or semi-transparent silhouette. The underside opening is hollow and empty.
Design details:
- One unisex design worn by both men and women.
- An open-face Norse steel helmet: a rounded dome built from four riveted steel segments joined by bronze-edged bands engraved with knotwork, and a low raised crest ridge from front to back.
- A sturdy engraved brow band that sits just above the eyebrows and above the ears all the way around, so the whole face and both ears stay visible.
- NO cheek guards, NO nose guard, NO neck guard or mail curtain, NO horns, NO wings, NO plume.
- Thick solid metal suitable for clean 3D reconstruction; readable dome-and-crest silhouette from a 55-degree top-down camera.
```

### 7. 劍士上衣（女）（`top_plate_f`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/top_plate_f_sheet_v1.png`；上傳 `body_f_sheet_v2`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.

This is the UPPER piece only. It covers the body from the middle of the neck down to the natural waist, and the arms down to the wrists. A wide belt sits at the natural waist and is the bottom edge of this piece; nothing hangs below the belt. The collar ends at the middle of the neck or lower; nothing rises behind the head or the nape. No trousers, no skirt, no leg armor, no boots.

Piece: a heroic Norse warrior's upper armor. A fitted forged-steel cuirass shaped to the reference body, realistic and functional, following the natural shape without exaggeration, with a raised band of engraved interlaced knotwork across the chest and down the center line, and a small round bronze boss at the sternum. Layered steel pauldrons made of three overlapping rows of scale plates edged with riveted dark leather, kept close to the shoulders. A thick, solid ring of grey wolf fur sits low around the base of the neck like a collar ruff (sculpted clumped fur, no loose hairs), staying below the middle of the neck and not rising behind the nape. A mid-blue quilted gambeson shows at the collar edge and at the upper arms under the pauldrons. Long fitted riveted mail sleeves reach the wrists; dark leather bracers set with small engraved steel plates and buckled straps. A wide dark leather belt at the natural waist with a round iron buckle engraved with knotwork.
```

### 8. 劍士下衣（女）（`bottom_plate_f`） 【改樣本：bottom_plate_m，Tripo 備案】

> **做法**：先在 Blender 把男版 `bottom_plate_m` 的模型套到 `body_f` 上改合身（腰臀、腿長、膝甲位置），同一套設計本來就男女一樣。改出來穿幫或變形太大，才生下面這張送 Tripo（備案）。

> 存至：`%EG_ART_SOURCE%/ref3d/player/bottom_plate_f_sheet_v1.png`；上傳 `body_f_sheet_v2`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.

This is the LOWER piece only. It covers the body from the natural waist down to the ankle bones. Its top edge is a slim, flat, plain waistband at the natural waist, with no belt, no buckle and nothing above it (the belt belongs to the upper piece and will cover this waistband). The hem ends at the ankle bones; nothing covers the feet. The two legs stay clearly separated; no full skirt that wraps both legs together. No shirt, no armor above the waist, no boots or shoes.

Piece: fitted dark-grey wool trousers cut for a woman's legs. From the waistband hang four separate overlapping tassets (front, back and both sides): rows of riveted steel scale plates on mid-blue cloth panels with knotwork-embroidered edges, reaching mid-thigh and split between each other so the legs move freely. Engraved steel knee cops; steel greaves over the shins held with dark leather straps. The trouser hems end at the ankle bones.
```

---

## 三、男法師（照女法袍版型，共 2 張）

> **設計**（2026-12-12 定案，男版法師長袍）：和女法師同配色——中藍厚羊毛、米白前片配黃銅扣、兩側皮繩、立領金扣、外擴刺繡袖口、棕皮帶、棕靴藍反摺。下衣是到腳踝的長袍下擺：前襟從腰合到膝蓋、膝下才小開衩，兩側開衩到大腿中段，米白內襯、暗金刺繡滾邊、平直下襬；裡面深灰長褲。
> **綁骨注意**：長袍下擺會包住雙腿，不符合 `08-asset-pipeline.md` 4.4「下衣雙腿分開」的規則，跑動時要加裙擺次級骨或布料模擬，否則會穿模或被撕開。
> **鞋子和魔法帽男女共用**：直接用已完成的 `shoes_robe_f`、`headgear_mage_hat_f`，不另生男版。
> 可另附女法師同部位的定稿圖當第二張參考（提示詞已寫好第二張的用法，沒附也能生）。

### 9. 法袍上衣（男）（`top_robe_m`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/top_robe_m_sheet_v1.png`；上傳 `body_m`（第一張），可選 `top_robe_f` 定稿圖（第二張）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- Nothing loose or flowing that hides the outline of the arms or legs.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.
If a second image is attached, use it ONLY as a style reference (cloth, embroidery, trims, color mood) from the matching women's mage outfit; keep this piece cut for a man and do not copy any lace.

This is the UPPER piece only. It covers the body from the middle of the neck down to the natural waist, and the arms down to the wrists. A wide belt sits at the natural waist and is the bottom edge of this piece; nothing hangs below the belt. The collar ends at the middle of the neck or lower; nothing rises behind the head or the nape. No trousers, no skirt, no leg armor, no boots.

Piece: the upper part of a men's long mage robe, in the same design language as the matching women's mage jacket, tailored and structured (NOT soft pyjama-like cloth). Heavy mid-blue wool fitted to a broad-shouldered male torso (not a corset shape), with clean shoulder seams and visible stitching. A cream inner front panel down the chest, closed by a row of small brass buttons and edged on both sides with dark-gold knotwork embroidery bands. Dark brown leather lacing down both sides of the torso. A low standing collar fastened at the throat with a small ornate gold clasp. Long sleeves flaring slightly into wide cuffs with dark-gold filigree embroidery. A wide brown leather belt with an ornate brass buckle at the natural waist. No lace, no fur, no leather vest.
```

### 10. 法袍下衣（男）（`bottom_robe_m`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/bottom_robe_m_sheet_v1.png`；上傳 `body_m`（第一張），可選 `bottom_robe_f` 定稿圖（第二張）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the first attached image only as the fit reference: the garment must fit this exact body in this exact A-pose, and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Copy the pose exactly: the sleeves hang away from the body at exactly the same angle as the arms in the attached image (the same distance between wrist and hip), and the trouser legs stand exactly as wide apart as the legs. Do not bring the sleeves closer to the body and do not straighten the legs.
Subject: ONLY ONE garment piece, shown empty on an invisible mannequin (a "ghost mannequin" product shot). It keeps exactly the shape it has when worn on that body, but no body is drawn: no head, no neck, no hands, no feet, no skin anywhere, and no faint, ghosted or semi-transparent body. The openings are empty; through them only the inside of the garment or the plain background is visible.
Draw nothing except this one piece: no other clothing and no parts that belong to other pieces.
General rules:
- No cloak, no cape, no capelet, no shoulder cape, no hood, no helmet, no weapon, no shield, no bags, no pouches, nothing hanging from the belt.
- The robe skirt is the only long cloth; nothing else loose or flowing.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur keep their natural colors.
Style: heroic fantasy-realistic Norse, handsome and lively rather than stiff, plain or purely historical: layered panels, engraved knotwork, visible stitching, leather straps and lacing, riveted metal, subtle wear. Realistic materials and proportions; no cartoon or anime look.
If a second image is attached, it is the matching women's mage lower garment: match its colors and embroidery, but do NOT copy its front apron, its pointed panels or any lace.

This is the LOWER piece only. It covers the body from the natural waist down to the ankle bones. Its top edge is a slim, flat, plain waistband at the natural waist, with no belt, no buckle and nothing above it (the belt belongs to the upper piece and will cover this waistband). Nothing covers the feet. No shirt, no armor above the waist, no boots or shoes.

Piece: the lower part of a men's long mage robe worn over trousers, in the same colors and embroidery as the matching women's mage outfit, but with NO apron and NO lace. From a plain flat waistband, one long robe skirt of heavy mid-blue wool hangs to just above the ankle bones, with real weight and clean folds. Its front edges overlap and stay closed from the waist down to the knees; only below the knees does the front open in a short, modest split showing a narrow strip of trousers. Short side slits rise only to mid-thigh. The inside is lined with cream cloth that shows slightly at the front split and the side slits. All edges (front split, slits and hem) are bordered with dark-gold knotwork-and-scrollwork embroidery; the hem is straight and even, not pointed. Under the robe: fitted dark-grey wool trousers (#4a4a4a, not blue), seen only below the knees, ending at the ankle bones.
```

---

## 四、髮型（男 8 款、女 7 款）

> 只畫頭髮（像戴在隱形頭上的假髮），可染色淺灰 `#b8b8b8`。男款上傳 `head_m`、女款上傳 `head_f` 當合身依據。
> 短髮款不低於脖子根部；標「長」的過肩，提示詞已改成長髮規則（取景往下延伸、背後髮束離背微彎、胸前髮束自然下垂不前翹）。
> 款式是提案，想換直接改最後的 `Hairstyle:` 那一行。

| ID | 款式 | 長度 |
| --- | --- | --- |
| `hair_m_01` | 短碎髮，頂部略亂 | 短 |
| `hair_m_02` | 兩側極短，頂部長髮往後梳 | 短 |
| `hair_m_03` | 及下巴的後梳髮，塞在耳後 | 短 |
| `hair_m_04` | 頭頂髮髻，皮繩綁 | 短 |
| `hair_m_05` | 兩側極短，頭頂一條粗辮從額頭到後頸 | 短 |
| `hair_m_06` | 及肩散髮，兩側太陽穴各一條小辮 | 長 |
| `hair_m_07` | 上半部紮成髮髻，其餘披到肩 | 長 |
| `hair_m_08` | 低馬尾垂到上背 | 長 |
| `hair_f_02` | 及下巴鮑伯，中分，塞在耳後 | 短 |
| `hair_f_03` | 短高馬尾，尾端到後頸 | 短 |
| `hair_f_04` | 太陽穴兩條粗辮在後腦會合，其餘收在後頸 | 短 |
| `hair_f_05` | 精靈短髮，頂部略亂 | 短 |
| `hair_f_06` | 及肩微捲，兩側太陽穴小辮 | 長 |
| `hair_f_07` | 單條粗辮垂到背中 | 長 |
| `hair_f_08` | 兩條低辮從耳後垂到胸前 | 長 |

### 11. `hair_m_01`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_01_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: short cropped hair, slightly longer and tousled on top in a few thick sculpted tufts, tidy at the sides and back.
```

### 12. `hair_m_02`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_02_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: very short close-cropped sides and back with a thick strip of longer hair on top, swept straight back from the forehead to the crown.
```

### 13. `hair_m_03`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_03_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: jaw-length hair swept back from the forehead, tucked behind the ears, ending at the nape above the base of the neck.
```

### 14. `hair_m_04`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_04_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: hair pulled back tightly into a short top-knot at the crown, tied with a leather cord; tidy sides and back.
```

### 15. `hair_m_05`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_05_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: very short close-cropped sides with one thick tight braid running along the top of the head from the forehead hairline over the crown down to the nape, ending above the base of the neck with a small bone bead.
```

### 16. `hair_m_06`（長） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_06_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.
Expand the vertical framing downward enough to show the full length of the hair, while keeping the head scale identical across all three views.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- Nothing covers the eyebrows or the eyes; the tops of the shoulders stay clear so the arms and sleeves move freely.
- Long hair below the nape falls down the BACK with a gentle outward curve away from the upper back (to clear a collar), split into a few cohesive thick locks with tapered ends. Any front locks or braids hang straight down in front of the shoulders onto the chest, never jutting forward.
- No hat, no helmet, no metal ornaments, no beard (small leather cords, bone or bronze beads on braid ends are allowed).

Hairstyle: shoulder-length loose hair with a centre parting, falling in a few thick locks to the tops of the shoulders at the back and sides, with one small tight braid at each temple ending in a bone bead.
```

### 17. `hair_m_07`（長） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_07_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.
Expand the vertical framing downward enough to show the full length of the hair, while keeping the head scale identical across all three views.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- Nothing covers the eyebrows or the eyes; the tops of the shoulders stay clear so the arms and sleeves move freely.
- Long hair below the nape falls down the BACK with a gentle outward curve away from the upper back (to clear a collar), split into a few cohesive thick locks with tapered ends. Any front locks or braids hang straight down in front of the shoulders onto the chest, never jutting forward.
- No hat, no helmet, no metal ornaments, no beard (small leather cords, bone or bronze beads on braid ends are allowed).

Hairstyle: a warrior's half-up style: the top and front of the hair pulled back into a small knot at the back of the crown tied with a leather cord, the rest hanging in thick locks down the back to just below the shoulders.
```

### 18. `hair_m_08`（長） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_m_08_sheet_v1.png`；上傳 `head_m`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.
Expand the vertical framing downward enough to show the full length of the hair, while keeping the head scale identical across all three views.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- Nothing covers the eyebrows or the eyes; the tops of the shoulders stay clear so the arms and sleeves move freely.
- Long hair below the nape falls down the BACK with a gentle outward curve away from the upper back (to clear a collar), split into a few cohesive thick locks with tapered ends. Any front locks or braids hang straight down in front of the shoulders onto the chest, never jutting forward.
- No hat, no helmet, no metal ornaments, no beard (small leather cords, bone or bronze beads on braid ends are allowed).

Hairstyle: hair swept back and tied at the nape into one low thick ponytail with leather cord wraps, hanging straight down the back to the upper back.
```

### 19. `hair_f_02`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_02_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: a chin-length bob with a centre parting, tucked behind the ears.
```

### 20. `hair_f_03`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_03_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: hair pulled back into a short, thick high ponytail tied with a leather cord; the tail is short and ends at the nape, above the base of the neck.
```

### 21. `hair_f_04`（短） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_04_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: two short thick braids starting at the temples and joined at the back of the head, the rest of the hair gathered into a small low bun at the nape.
```

### 22. `hair_f_05`（短） 【改樣本：hair_m_01，Tripo 備案】

> **做法**：和 `hair_m_01`（短碎髮、頂部略亂）是同一款，先把男版模型套到 `head_f` 改合（縮小、髮際線往前、後頸收短）。不像精靈短髮才生下面這張（備案）。

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_05_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- The hair stays close to the skull and inside these limits: nothing hangs below the base of the neck, nothing covers the eyebrows or the eyes, and nothing spreads sideways further than a hand's width past the ears (so that collars, shoulder armor and headgear never pass through it).
- No hat, no helmet, no metal ornaments, no beard.

Hairstyle: a short pixie cut, slightly longer and softly tousled on top with a short fringe falling evenly across the forehead and stopping above the eyebrows, short at the sides and nape.
```

### 23. `hair_f_06`（長） 【改樣本：hair_m_06，Tripo 備案】

> **做法**：和 `hair_m_06`（及肩散髮、太陽穴小辮）是同一款，先把男版模型套到 `head_f` 改合，髮絲加一點捲。不像才生下面這張（備案）。

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_06_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.
Expand the vertical framing downward enough to show the full length of the hair, while keeping the head scale identical across all three views.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- Nothing covers the eyebrows or the eyes; the tops of the shoulders stay clear so the arms and sleeves move freely.
- Long hair below the nape falls down the BACK with a gentle outward curve away from the upper back (to clear a collar), split into a few cohesive thick locks with tapered ends. Any front locks or braids hang straight down in front of the shoulders onto the chest, never jutting forward.
- No hat, no helmet, no metal ornaments, no beard (small leather cords, bone or bronze beads on braid ends are allowed).

Hairstyle: shoulder-length softly wavy hair with a centre parting, falling in a few thick wavy locks to the tops of the shoulders, with one small tight braid at each temple tied back toward the crown.
```

### 24. `hair_f_07`（長） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_07_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.
Expand the vertical framing downward enough to show the full length of the hair, while keeping the head scale identical across all three views.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- Nothing covers the eyebrows or the eyes; the tops of the shoulders stay clear so the arms and sleeves move freely.
- Long hair below the nape falls down the BACK with a gentle outward curve away from the upper back (to clear a collar), split into a few cohesive thick locks with tapered ends. Any front locks or braids hang straight down in front of the shoulders onto the chest, never jutting forward.
- No hat, no helmet, no metal ornaments, no beard (small leather cords, bone or bronze beads on braid ends are allowed).

Hairstyle: hair drawn smoothly back from the face into one single thick braid starting at the crown and hanging straight down the back to mid-back, ending with a leather wrap.
```

### 25. `hair_f_08`（長） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/player/hair_f_08_sheet_v1.png`；上傳 `head_f`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image only as the fit reference: the hair must fit this exact head (the same head size, the same hairline and the same ear position), and it is drawn in the same three views, at the same framing and the same scale as the attached image.
Subject: ONLY the hair, as a separate wearable hair piece, like a wig sitting on an invisible head.
Do not draw the head: no face, no ears, no neck, no skin, and no faint, ghosted or semi-transparent head or neck. Where the head would be there is only the plain background; the opening for the face is empty, and through it only the inside of the hair piece is visible.
Expand the vertical framing downward enough to show the full length of the hair, while keeping the head scale identical across all three views.

Hair rules:
- The hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte, with no highlights of any other color (it will be tinted later).
- The hair is made of solid, clumped, sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
- The hair covers the whole top and back of the skull: no bare scalp, no visible skin along the parting or at the crown. Where a style has very short sides, they are a thin close-cropped layer of hair that still covers the skin.
- Keep the hair close to the skull at the forehead, temples and sides so a helmet or hat can sit over it.
- Nothing covers the eyebrows or the eyes; the tops of the shoulders stay clear so the arms and sleeves move freely.
- Long hair below the nape falls down the BACK with a gentle outward curve away from the upper back (to clear a collar), split into a few cohesive thick locks with tapered ends. Any front locks or braids hang straight down in front of the shoulders onto the chest, never jutting forward.
- No hat, no helmet, no metal ornaments, no beard (small leather cords, bone or bronze beads on braid ends are allowed).

Hairstyle: a centre parting with two thick low braids starting behind the ears and hanging forward over the front of the shoulders down onto the chest, ending at mid-chest with leather wraps.
```

---

## 五、全身組裝參考（含武器，共 4 張） 【2D：只生圖，給 AGY 組裝對照】

> **用途**：給 AGY 組裝完成後對照「穿起來應該長這樣」，不拿去建模。部件、髮型、武器各自照前面的段落和下載庫做；這 4 張只看整體比例、配色、層次和武器拿法。
> **存放**：`%EG_ART_SOURCE%/ref3d/player/full_<職業>_<性別>_sheet_v1.png`。
> **上傳**（有就附，順序照寫的放）：該性別的身體與頭（`body_m`＋`head_m`，或 `body_f_sheet_v2`＋`head_f`），再附該職業已定稿的部件圖（上衣、下衣、鞋子、頭飾）。附了部件圖，生出來會最接近實際組裝的樣子。
> **武器**：照第 1 套描述：單手劍（下載庫 `04` 闊劍的樣子）、鳶盾與古木法杖（本檔第六章 W-3、W-4）；換了模型就改這裡的武器那句。

### 26. 劍士全身（男）（`full_plate_m`）

```text
Full-body character preview sheet. One single character shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Soft even studio lighting, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design. Heroic fantasy-realistic, handsome and lively; realistic materials and proportions; no cartoon or anime look.

If images are attached: the first ones show this man's body and face, the others show the pieces of his outfit. Keep the same face, body shape and proportions, and use exactly the attached garment, boot and helmet designs, now all worn together.

Subject: a Norse man swordsman in his late twenties, athletic warrior build with broad shoulders, realistic proportions (about 1.80 meters), calm determined face, fully equipped. Standing in a relaxed A-pose: feet shoulder-width apart, arms held slightly away from the body, head upright.
Hair: short dark-brown hair visible below the helmet at the sides and back (solid clumped volume, no thin flyaway strands); short neatly trimmed beard.
Outfit (all pieces worn together, fitting naturally):
- Helmet: an open-face Norse steel helmet, rounded dome of four riveted steel segments joined by bronze-edged bands engraved with knotwork, a low raised crest ridge from front to back, and an engraved brow band just above the eyebrows and ears. The whole face and both ears stay visible. No cheek guards, no nose guard, no neck guard, no horns, no wings, no plume.
- Upper armor: a fitted forged-steel cuirass shaped to a broad male chest, with a raised band of engraved interlaced knotwork across the chest and down the center line and a small round bronze boss at the sternum. Layered steel pauldrons of three overlapping rows of scale plates edged with riveted dark leather. A thick ring of grey wolf fur low around the base of the neck like a collar ruff, not rising behind the nape. A mid-blue quilted gambeson shows at the collar and the upper arms. Long fitted riveted mail sleeves to the wrists; dark leather bracers with small engraved steel plates. A wide dark leather belt at the waist with a round iron buckle engraved with knotwork.
- Lower armor: fitted dark-grey wool trousers. From the waist hang four separate overlapping tassets (front, back and both sides) of riveted steel scale plates on mid-blue cloth panels with knotwork-embroidered edges, reaching mid-thigh and split so the legs move freely. Engraved steel knee cops; steel greaves over the shins held with dark leather straps.
- Boots: flat-soled dark leather ankle boots with articulated steel plates over the top of each foot, engraved steel toe caps, leather straps with small iron buckles around the ankle, and a thin band of grey fur at the cuff.
Equipment: a one-handed Norse sword held in his right hand, blade pointing down along his leg, with a plain steel blade, a short straight crossguard and a leather-wrapped grip; a kite shield about 95 cm tall (rounded top, pointed bottom) of wooden planks covered with smoke-darkened leather, a riveted iron rim, a small domed iron boss and two crossing iron straps, no painted emblem, strapped to his left forearm, facing outward.
All dyeable cloth is one solid mid-blue color (#3f6fa8); no other blue anywhere. Metal, leather, wood and fur keep their natural colors.
No cloak, no cape, no hood, no bags or pouches.
```

### 27. 劍士全身（女）（`full_plate_f`）

```text
Full-body character preview sheet. One single character shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Soft even studio lighting, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design. Heroic fantasy-realistic, handsome and lively; realistic materials and proportions; no cartoon or anime look.

If images are attached: the first ones show this woman's body and face, the others show the pieces of her outfit. Keep the same face, body shape and proportions, and use exactly the attached garment, boot and helmet designs, now all worn together.

Subject: a Norse woman swordsman in her mid-twenties, fit and athletic, realistic proportions (about 1.70 meters), calm determined face, fully equipped. Standing in a relaxed A-pose: feet shoulder-width apart, arms held slightly away from the body, head upright.
Hair: long straight black hair falling down her back below the shoulder blades, coming out from under the helmet (solid clumped volume, no thin flyaway strands).
Outfit (all pieces worn together, fitting naturally):
- Helmet: an open-face Norse steel helmet, rounded dome of four riveted steel segments joined by bronze-edged bands engraved with knotwork, a low raised crest ridge from front to back, and an engraved brow band just above the eyebrows and ears. The whole face and both ears stay visible. No cheek guards, no nose guard, no neck guard, no horns, no wings, no plume.
- Upper armor: a fitted forged-steel cuirass, realistic and functional, following her natural shape without exaggeration, with a raised band of engraved interlaced knotwork across the chest and down the center line and a small round bronze boss at the sternum. Layered steel pauldrons of three overlapping rows of scale plates edged with riveted dark leather. A thick ring of grey wolf fur low around the base of the neck like a collar ruff, not rising behind the nape. A mid-blue quilted gambeson shows at the collar and the upper arms. Long fitted riveted mail sleeves to the wrists; dark leather bracers with small engraved steel plates. A wide dark leather belt at the waist with a round iron buckle engraved with knotwork.
- Lower armor: fitted dark-grey wool trousers. From the waist hang four separate overlapping tassets (front, back and both sides) of riveted steel scale plates on mid-blue cloth panels with knotwork-embroidered edges, reaching mid-thigh and split so the legs move freely. Engraved steel knee cops; steel greaves over the shins held with dark leather straps.
- Boots: flat-soled dark leather ankle boots with articulated steel plates over the top of each foot, engraved steel toe caps, leather straps with small iron buckles around the ankle, and a thin band of grey fur at the cuff.
Equipment: a one-handed Norse sword held in her right hand, blade pointing down along her leg, with a plain steel blade, a short straight crossguard and a leather-wrapped grip; a kite shield about 95 cm tall (rounded top, pointed bottom) of wooden planks covered with smoke-darkened leather, a riveted iron rim, a small domed iron boss and two crossing iron straps, no painted emblem, strapped to her left forearm, facing outward.
All dyeable cloth is one solid mid-blue color (#3f6fa8); no other blue anywhere. Metal, leather, wood and fur keep their natural colors.
No cloak, no cape, no hood, no bags or pouches.
```

### 28. 法師全身（男）（`full_robe_m`）

```text
Full-body character preview sheet. One single character shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Soft even studio lighting, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design. Heroic fantasy-realistic, handsome and lively; realistic materials and proportions; no cartoon or anime look.

If images are attached: the first ones show this man's body and face, the others show the pieces of his outfit. Keep the same face, body shape and proportions, and use exactly the attached garment, boot and hat designs, now all worn together.

Subject: a Norse man mage in his late twenties, athletic with broad shoulders, realistic proportions (about 1.80 meters), calm intelligent face, fully equipped. Standing in a relaxed A-pose: feet shoulder-width apart, arms held slightly away from the body, head upright.
Hair: short dark-brown hair visible below the hat brim at the sides and back (solid clumped volume, no thin flyaway strands); short neatly trimmed beard.
Outfit: one long, dignified mage robe of heavy mid-blue wool from the collar down to the ankles, tailored and structured, with real weight and clean folds, NOT soft pyjama-like cloth and NOT a skirt.
- Hat: a mid-blue mage hat with a moderately wide structured brim, slightly upturned at the rim so the face stays visible; a conical pointed crown with a subtle backward bend near the tip; a dark brown leather band with an ornate brass Norse knotwork buckle at the front; fine dark-gold filigree embroidery along the brim edge and crown seams.
- Robe, upper part: fitted to a broad-shouldered male torso (not a corset shape), with clean shoulder seams. A cream inner front panel down the chest, closed by a row of small brass buttons and edged on both sides with dark-gold knotwork embroidery bands. Dark brown leather lacing down both sides of the torso. A low standing collar fastened at the throat with a small ornate gold clasp. Long sleeves flaring slightly into wide cuffs with dark-gold filigree embroidery. A wide brown leather belt with an ornate brass buckle at the waist.
- Robe, lower part: below the belt the same robe continues as one long robe skirt reaching just above the ankles. The front edges overlap and stay closed from the belt down to the knees; only below the knees does the front open in a short, modest split, showing a narrow strip of trousers. Short side slits rise only to mid-thigh so the legs can move. The inside of the robe is lined with cream cloth that shows slightly at the front split and the side slits. All robe edges (front split, slits and hem) are bordered with dark-gold knotwork-and-scrollwork embroidery. The hem is straight and even, not pointed.
- Trousers: fitted dark-grey wool (#4a4a4a, not blue), seen only below the knees, tucked into the boots.
- Boots: flat-soled dark brown leather ankle boots with a folded mid-blue cuff, small brass buckles and fine gold filigree trim on the toe. NOT steel-plated boots.
Equipment: a tall wooden staff about as tall as his shoulder, held upright in his right hand with its foot resting on the ground beside his right boot; a dark gnarled wooden shaft bound with brass rings, topped with a pale-blue crystal held in carved wooden prongs (the crystal is a bright solid color, no glow halo, no particles).
All dyeable cloth is one solid mid-blue color (#3f6fa8); no other blue anywhere. Leather, cream lining, wood, metal and gold trim keep their natural colors. No lace.
No cloak, no cape, no hood, no bags or pouches.
```

### 29. 法師全身（女）（`full_robe_f`）

```text
Full-body character preview sheet. One single character shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Soft even studio lighting, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design. Elegant fantasy-realistic, graceful and lively; realistic materials and proportions; no cartoon or anime look.

If images are attached: the first ones show this woman's body and face, the others show the pieces of her outfit. Keep the same face, body shape and proportions, and use exactly the attached garment, boot and hat designs, now all worn together.

Subject: a Norse woman mage in her mid-twenties, slender and graceful, realistic proportions (about 1.70 meters), calm intelligent face, fully equipped. Standing in a relaxed A-pose: feet shoulder-width apart, arms held slightly away from the body, head upright.
Hair: long straight black hair falling down her back below the shoulder blades, coming out from under the hat (solid clumped volume, no thin flyaway strands).
Outfit (all pieces worn together, fitting naturally):
- Hat: a mid-blue mage hat with a moderately wide structured brim, slightly upturned at the rim so the face stays visible; a conical pointed crown with a subtle backward bend near the tip; a dark brown leather band with an ornate brass Norse knotwork buckle at the front; fine dark-gold filigree embroidery along the brim edge and crown seams.
- Upper piece: a fitted mid-blue linen bodice shaped like a soft corset, realistic and modest, with a cream inner front panel closed by small brass buttons, dark leather lacing down both sides, and a low standing collar trimmed with fine cream lace and fastened with a small gold clasp. Long fitted sleeves widening slightly into cuffs with dark-gold embroidery. Dark-gold filigree embroidery along the seams. A wide brown leather belt with an ornate brass buckle at the waist.
- Lower piece: fitted dark-grey trousers with a plain dark-grey waistband. At the front, a cream apron panel with dark-gold floral embroidery near the bottom and a scalloped cream lace hem, reaching just above the knees. At each side and at the back, separate longer mid-blue panels with pointed, dagger-cut hems reaching mid-calf, bordered with dark-gold scrollwork embroidery. The panels are open between them, so the legs stay clearly visible.
- Boots: flat-soled dark brown leather ankle boots with a folded mid-blue cuff, small brass buckles and fine gold filigree trim on the toe.
Equipment: a tall wooden staff about as tall as her shoulder, held upright in her right hand with its foot resting on the ground beside her right boot; a dark gnarled wooden shaft bound with brass rings, topped with a pale-blue crystal held in carved wooden prongs (the crystal is a bright solid color, no glow halo, no particles).
All dyeable cloth is one solid mid-blue color (#3f6fa8); no other blue anywhere. Leather, metal, wood, lace and gold trim keep their natural colors.
No cloak, no cape, no hood, no bags or pouches.
```

---

## 六、第 1 套武器（灰燼遠征套組：單手劍、雙手劍、法杖、盾）

> 2026-12-13 從原本的掉落物檔搬過來。單手劍、雙手劍沿用下載庫；古木法杖、鳶盾各生 1 張。參考圖放 `%EG_ART_SOURCE%/ref3d/weapon/<ID>_sheet_v1.png`（不放 player 資料夾）。
> 規則：原點 `grip_center`（握把中心）；刀刃或杖頭朝 +Z；盾面朝 −Y。長度以 1.75 m 的角色為準。預算 3,500～6,000 面、1～2K ORM。

| 段 | 名稱 | 裝備 ID【提案】 | 模型 ID | 做法 | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| W-1 | 鍛鋼闊劍（單手） | `eq_broadsword` | `weapon_broadsword_01` | 素材庫：下載庫 04 | 不用生圖 |
| W-2 | 雙手巨劍 | `eq_greatsword` | `weapon_greatsword_01` | 素材庫：下載庫 66 | 不用生圖 |
| W-3 | 古木法杖 | `eq_oak_staff` | `weapon_oak_staff_01` | Blender＋參考圖 | `%EG_ART_SOURCE%/ref3d/weapon/weapon_oak_staff_sheet_v1.png` |
| W-4 | 鳶盾 | `eq_kite_shield` | `shield_kite_01` | Blender＋參考圖 | `%EG_ART_SOURCE%/ref3d/weapon/shield_kite_sheet_v1.png` |

### W-1、W-2. 沿用下載庫 【素材庫】

- **W-1 鍛鋼闊劍 ← 04 `viking_broadsword`**：0.21×0.05×0.96 m，23,596 面，要降到 3,500～6,000。貼圖換成第 1 套的粗鍛鐵、焦煙皮革握把色調；T2 由專案換色。
- **W-2 雙手巨劍 ← 66 `norse_claymore_greatsword`**：0.30×0.04×1.43 m，3,746 面，可直接用；握把同樣改焦煙皮革色調。

> 這四件的掉落簡化版（`drop_gear_*`）在 `shared_events_loot.md` D-1。

### W-3. 古木法杖（`weapon_oak_staff_01`） 【Blender＋參考圖】

> 和 `player_samples.md` 全身圖 28、29 的法杖同一個設計。若全身圖已生好，可以上傳當造型參考（只看法杖）。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. The object stands upright, top pointing up. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

If an image is attached: it shows a character holding this staff. Use ONLY the staff as the design reference; do not draw the character.

Subject: Old Oak Staff, the first mage staff of a frontier expedition, a hand-made weapon of a wandering rune mage.
Design details:
- About 1.65 meters tall, a single shaft of old dark oak, slightly gnarled and twisting, with natural knots and worn bark-free grain, darkened by soot and smoke.
- Three bands of rough-forged brass rings along the shaft: one below the head, one at the middle, one near the foot; small hammered dents on the metal.
- A grip zone a little above the middle, wrapped in smoke-darkened leather strips over undyed linen cloth, tied with a thin cord.
- The head splits into four carved wooden prongs, like old roots, curling up and holding one pale-blue crystal about 12 centimeters long, a rough natural hexagonal point.
- The crystal is a bright solid pale blue; no glow halo, no light rays, no particles.
- A short iron ferrule cap at the foot of the staff.
- Clear silhouette: the forked head with the crystal must read clearly from far away.
- No runes glowing, no feathers, no skulls, no hanging charms.
```

### W-4. 鳶盾（`shield_kite_01`） 【Blender＋參考圖】

> 劍士和法師都能拿。全身圖 26、27 已改成這面盾。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view (the outer face of the shield), SIDE view (facing left edge), BACK view (the inner side with the grip). The shield stands upright, pointed end down. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Kite Shield of a frontier expedition, a sturdy, practical shield made by a field smith.
Design details:
- About 0.95 meters tall and 0.55 meters wide, a classic kite shape: rounded top, tapering to a point at the bottom, gently curved across its width.
- Front: vertical wooden planks covered with thick smoke-darkened leather, stretched tight and nailed at the edges; the leather is scuffed, scorched at the lower tip and cut by old sword marks.
- A rough-forged iron rim runs all the way around the edge, held with large round rivets.
- A small domed iron boss at the upper center, and two crossing iron straps from the boss to the rim, hammered and slightly uneven.
- No painted emblem, no colored paint, no gold.
- Back: bare wooden planks with two horizontal wooden battens, a leather forearm strap and a hand grip wrapped in undyed linen cloth, and a long leather carrying strap with an iron buckle.
- Material colors only: dark leather, raw dark iron, grey-brown wood, undyed linen.
```

---

## 生成後的檢查清單（不合就重生）

1. 三個視角是同一件、同一條地平線、同比例；圖上只有這一個部件。
2. 沒有身體、頭、臉、脖子或半透明人形；開口是空的。
3. 可染色布料是一致的中藍 `#3f6fa8`，頭髮是一致的淺灰 `#b8b8b8`，沒有別的藍色或雜色高光。
4. 服裝的袖子與褲管角度和身體圖一樣（跑 `check_pose.py`，差超過 5° 先給你看疊圖）。
5. 上衣到腰帶、領口與毛領不高過脖子中段；下衣到腳踝；鞋子只到腳踝、平底。
6. 鋼盔與魔法帽在耳朵以上、看得到整張臉，沒有護頰、鼻護、護頸。
7. 頭髮是大塊髮束，沒有細碎髮絲、沒有露頭皮；短髮不低於脖子根部，長髮的胸前髮束自然下垂。
8. 沒有文字、標籤、浮水印。
9. 武器、盾：三個角度比例一致；法杖頭的叉狀木爪和水晶遠看清楚；鳶盾是上圓下尖、沒有彩繪。
