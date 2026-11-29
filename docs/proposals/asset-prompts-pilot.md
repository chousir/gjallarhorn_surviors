# 提示詞：3D 參考圖、技能圖示表、配樂

> 狀態：**A3、A4 於 2026-11-15 再改為「只畫部件本身」**（使用者的 `respones.md`：頭髮與服裝分開生成、不含頭與身體；先以女角測試），並新增 A0（已生成的圖的檢視）。**A 節於 2026-11-15 依模組化部件的決定重寫**（只做男、女兩個基底，上衣、下衣是可混搭的部件；怪物一體成形或下載現成模型）。規則在 `docs/design/08-asset-pipeline.md`。B、C 兩節是 2026-11-14 的草案，沒有改。
> 優先順序低於 `asset-prompts-mockups.md`（展示圖）。**建議展示圖的前四張定案後再生這一批**，這樣畫風可以對齊。

共同規則：不要在提示詞裡加任何現有遊戲、作品或畫家的名字；不要上傳 `_reference/` 的圖。

---

## A. 3D 參考圖（給 Tripo 生成模型用）

規則與理由在 `docs/design/08-asset-pipeline.md` 第 4 節。重點：

- **一張圖只放一個部件的三個視角**（正面、左側面、背面）。不要把頭、頭髮、身體放進同一張圖。
- **頭髮與服裝只畫部件本身**：頭髮是戴在看不見的頭上的髮片，服裝是穿在看不見的假人身上的空衣服；上傳的頭／身體圖只當合身的依據，圖上不畫頭、脖子、身體（半透明的也不要）。
- **先做女性**：`body_f`、`head_f`、一個髮型、一套服裝先走完 Tripo 與 Blender（P1 的首筆閘門 WP7.6；2026-11-28 前寫的是 WP7.0），確認做法可行，再生其餘的髮型、服裝與男性的圖。
- **每個部件有自己的範圍**（避免穿模，管線文件第 4.4 節）：頭髮不低於脖子根部；上衣不高過脖子中段、不要兜帽與披風；鞋子平底。
- **照順序生成，前一步定稿才做下一步**，因為後面的圖要上傳前面的圖當參考：
  1. A1 身體圖（只穿內衣褲）→ **先給我看**，定稿。（女性的 `body_f` 已看過、可用，見 A0。）
  2. A2 頭的特寫（上傳該性別的身體圖）。
  3. A3 髮型（上傳該性別的頭的圖當合身依據）、A4 服裝（上傳該性別的身體圖當合身依據）。女性先各生一張當樣品，其餘等 WP7.6 的結果。
- 生出來的圖請檢查：三個視角是同一個設計、沒有多出來的東西、沒有文字。不合就重生，不用修圖。
- **送 Tripo 前我會再跑兩個檢查**（2026-11-28 試作後加的）：`tools/tripo/split_sheet.py` 裁成三個視角，`tools/tripo/check_pose.py` 比較服裝和身體的手臂（袖子）、腿（褲管）角度。差超過 5° 就先給你看疊圖，建議重生那張圖；你也可以選擇不重生，組裝時由腳本把袖子轉過去（試作的法袍上衣就是這樣，效果可以，但布料會被稍微扭到）。
- 放置位置：`art_source/ref3d/<類別>/<檔名>`，檔名寫在每一段的標題下面。重生的版本把 `v1` 改成 `v2`，舊的留著。
- 圖生好就可以放進去，不佔我的工作包；Tripo 與 Blender 的部分排在階段 7。

### A0. 已生成的圖的檢視（2026-11-15）

> **2026-11-28 註**：本節的檔名是 2026-11-15 的舊名稱。`art_source/ref3d/` 目前的 12 張（含鞋子獨立的參考圖、`prob/` 已改成 `prop/`）列在 `08-asset-pipeline.md` 第 7 節，WP7.0 開頭重新檢視。鞋子已是獨立部件。2026-11-28 起服裝改成每個部件一張圖（A4 改版），舊的服裝圖不用。

你放在 `art_source/ref3d/` 的十張我都打開看過了。結論先講：**身體可以當樣品的基底；髮型 `hair_f_03` 與服裝要照下面的問題重生一版之後，各送一件到 Tripo 驗證「只畫部件」生不生得出可用的模型**。

| 檔案 | 看到的 | 能不能用 |
| --- | --- | --- |
| `player/body_f_sheet_v1.jpg` | 正、左側、背三個視角是同一個人；A 字站姿、雙腿分開、平腳赤腳、光頭；深灰裹胸與三角褲；膚色均勻 | **可以**。只有一點：這張是 1168 × 784，其他圖是 2752 × 1536，每個視角只有約 390 像素寬。它是所有部件的基準，建議用同一組設定輸出最高解析度的版本；沒有的話這張先當樣品用 |
| `player/head_f_sheet_v1.png` | 三個視角一致，光頭、耳朵完整、脖子到根部 | 內容可以。**右上角有「DeeVid AI」浮水印**（見表後說明） |
| `player/hair_f_01_sheet_v1.jpg` | 只有頭髮（辮子盤成一圈、後頸有髮髻），淺灰、成塊；**畫了半透明的脖子**；正面從臉的開口看得到頭髮內側；側面耳前有一根細尖的髮絲 | 要重生：半透明的脖子會被當成模型的一部分。後頸的髮髻位置偏低，會和衣領重疊 |
| `player/hair_f_03_sheet_v1.png` | 只有頭髮（高馬尾），淺灰、成塊、沒有頭與脖子，很乾淨 | 最適合當第一個送 Tripo 的樣品。兩個問題：馬尾垂到脖子根部以下（背面看約到肩胛上緣），會穿過衣領與肩甲，建議縮短到後頸；右上角有浮水印 |
| `player/set_plate_f_sheet_v1.jpg`、`_v3.jpg` | 空的衣服、三個視角一致、腰帶清楚。內容是連帽短披肩 + 馬甲 + 短裙與長後襬 + 過膝高跟靴的皮革冒險者裝，**不是板甲**；v1 是紅白棕，v3 把布料換成藍色、上臂沒有袖子、前臂護腕懸空 | 當「只畫空衣服」的樣品可以（用 v3）。和規則不合的地方：**兜帽與短披肩**（放下來的兜帽堆在後頸，會和馬尾、髮髻互相穿過）、**高跟靴**（基底是平腳）、腰帶上的腰包與書。風格偏華麗的奇幻冒險風，和美術方向寫的「寫實黑暗奇幻、北歐」不太一樣，要不要這個方向由你決定；決定用的話檔名改成別的名稱（例如 `set_ranger_f`），板甲另外生 |
| `player/set_robe_f_sheet_v1.jpg` | 連帽的落地長斗篷，寬袖，手臂和身體連成一片，沒有腰帶 | **不能用**：沒有腰帶切不成上下衣；整圈落地的下襬包住兩條腿，跑步時會被撕開；手臂沒有和身體分開，綁不了骨 |
| `player/set_robe_f_sheet_v3.jpg` | 紅色連帽短披肩 + 無袖馬甲 + 前後片的開衩長裙 + 過膝高跟靴；腰封清楚、雙腿分開 | 版型可以切（腰封當腰帶、裙子是前後片）。問題同上：兜帽與短披肩、高跟靴；另外整套是紅色，靴子也是紅的，染色遮罩會把靴子一起染（要能染色就把布料改成規定的藍色） |
| `mob/mob_draugr_sheet_v1.png` | 屍鬼三個視角一致、A 字站姿、空手，設計符合描述 | 內容可以，但**浮水印蓋在背面視角的頭上**，那個視角不能用，要重生一張沒有浮水印的。頭髮是細碎的髮絲，生成模型時可能變成一團，建議改成「幾束黏在一起的髮塊」 |
| `prob/prop_horn_monument_sheet_v1.jpg` | 青銅號角橫放在石座上；三個視角不是同一個物件轉過來的（第一、三張左右相反）；號角不是直立的 | 當設計參考可以。送 Tripo 的話只用第一個視角。資料夾名稱打成 `prob`，應該是 `prop` |

**浮水印**：`head_f`、`hair_f_03`、`mob_draugr` 三張有「DeeVid AI」的浮水印。兩件事請你確認：(1) 浮水印不能留在送去生成模型的圖上（會變成模型表面的一部分），請用沒有浮水印的來源重新輸出（Gemini，或該服務沒有浮水印的方案），我不會自己把它修掉；(2) 這個服務的使用條款是否允許把輸出用在自己的作品上。確認後我把來源登記到 `assets/LICENSES.csv`。

**使用者的回覆（2026-11-15，`respones.md`）**：(1) 浮水印由使用者處理；(2) 兜帽、短披肩、高跟的設計保留，第一批先由我裁掉（做法在 `08-asset-pipeline.md` 4.4 第一點）；(3) 圖是使用者用自己修改過的提示詞生的，**以使用者的版本為準、不重生**，`05-art-direction.md` 的美術方向也不改——玩家服裝比文件寫的華麗是使用者接受的；本檔 A1～A4 的提示詞只是起點，不必照抄；(4) `art_source/ref3d/`、`icons_raw/`、`audio/` 已加進 `.gitignore`。所以下面的「下一步建議」裡，服裝不必重生，只剩 `hair_f_03`（馬尾長度由你決定要不要縮短）與有浮水印的三張。

**下一步建議（回覆前寫的，服裝的部分已被上面取代）**：重生 `hair_f_03`（馬尾縮短、沒有浮水印）與一套女性服裝（去掉兜帽與短披肩、平底靴、布料用藍色）→ 連同 `body_f`、`head_f` 一共四張 → WP7.0 各送一次 Tripo（約 120 積分）→ 看模型再決定其餘的圖。

### 共用段（每張都貼在最前面）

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

### A1. 基底身體（2 張，不用上傳參考圖）

基底只穿內衣褲（2026-11-15 使用者）：之後的服裝可能露肚子或無袖，露出來的皮膚都用這副身體。內衣褲是深灰色、小而貼身，不用服裝的藍色。

**body_m**　檔名：`art_source/ref3d/player/body_m_sheet_v1.png`

```text
Subject: the base body for a customizable game character, a neutral anatomy reference like an artist's
figure mannequin; clothing is added later as separate pieces. An adult man, athletic build, realistic
proportions (about 7.5 heads tall), standing in an A-pose: feet shoulder-width apart, legs straight and
clearly separated, arms straight and held away from the body at about 45 degrees, palms facing the
thighs, fingers relaxed and slightly apart, neutral face looking straight ahead, mouth closed.
Completely bald, clean-shaven, no hat (hair is added later as a separate piece).
He wears only plain, modest underwear: simple close-fitting briefs with full coverage, in matte
dark-grey cloth (#4a4a4a), with no pattern and no logo. Nothing else: bare chest, bare arms, bare legs,
barefoot with both feet flat on the ground.
One even, natural skin tone over the whole body. No tattoos, no scars, no body hair, no jewelry.
No shirt, no trousers, no shoes, no belt, no cloak, no armor, no weapon, no bag.
No blue anywhere in the image.
```

**body_f**　檔名：`art_source/ref3d/player/body_f_sheet_v1.png`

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

### A2. 頭的特寫（2 張，上傳該性別定稿的身體圖）

全身圖裡的頭太小，另外生一張大的；之後的髮型也以這張為底。

**head_m**　檔名：`art_source/ref3d/player/head_m_sheet_v1.png`
**head_f**　檔名：`art_source/ref3d/player/head_f_sheet_v1.png`（提示詞相同，上傳女性的身體圖）

```text
Use the attached image as the character reference: this is the same person, with the same face, the same
skin tone and the same bald head.
Subject: a close-up of only this person's head and neck, ending at the base of the neck, with no
shoulders and no clothing visible. The head fills most of the height of the frame.
Bald, no beard, neutral expression, mouth closed, eyes open and looking straight ahead, ears visible.
```

### A3. 髮型（8 張，只畫頭髮；上傳該性別定稿的頭的圖當合身依據）

每張都先貼共用段，再貼下面的「髮型共用段」，最後貼一行髮型描述。

髮型共用段（2026-11-15 改為只畫頭髮；上傳的頭的圖只當合身的依據）：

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

| ID | 檔名（`art_source/ref3d/player/`） | 接在最後的髮型描述 |
| --- | --- | --- |
| `hair_m_01` | `hair_m_01_sheet_v1.png` | `short cropped hair, slightly longer and tousled on top, tidy at the sides and back.` |
| `hair_m_02` | `hair_m_02_sheet_v1.png` | `shaved sides and back with a thick strip of longer hair on top, swept straight back.` |
| `hair_m_03` | `hair_m_03_sheet_v1.png` | `jaw-length hair swept back from the forehead, tucked behind the ears, ending at the nape.` |
| `hair_m_04` | `hair_m_04_sheet_v1.png` | `hair pulled back tightly into a short top-knot at the crown, tied with a leather cord.` |
| `hair_f_01` | `hair_f_01_sheet_v1.png` | `a thick braid wrapped around the head like a crown, the rest of the hair pinned up high on the back of the head, leaving the nape clear.` |
| `hair_f_02` | `hair_f_02_sheet_v1.png` | `a chin-length bob with a centre parting, tucked behind the ears.` |
| `hair_f_03` | `hair_f_03_sheet_v1.png` | `hair pulled back into a short, thick high ponytail tied with a leather cord; the tail is short and ends at the nape, above the base of the neck.` |
| `hair_f_04` | `hair_f_04_sheet_v1.png` | `two short thick braids starting at the temples and joined at the back of the head, the rest of the hair gathered at the nape.` |

髮型的款式是我提的【提案】，想換成別的直接改那一行就好；限制只有「不遮眉眼、不低於脖子根部、兩側不超過耳朵外一個手掌寬、不要細碎的髮絲」（太長會穿過衣領與肩甲，髮絲生不成模型）。先生女性的四張（`hair_f_*`），其中 `hair_f_03` 先送 Tripo。

### A4. 服裝（2026-11-28 改版：每個部件一張圖；上傳該性別定稿的身體圖當合身依據）

使用者 2026-11-28 決定：上衣、下衣、鞋子**各畫一張、各自送 Tripo**；原本「一張整套服裝圖切成三件」的做法和 11-16 生的服裝圖（紅、藍法袍、板甲、靴子）都不用了。

- 先做女性的兩套：板甲（劍士可穿）與法袍（魔法師可穿），共 6 張。P1 首筆閘門（WP7.6）只送其中一套，通過後再送另一套與男性版。
- 每張的組成：**共用段**（前面那段）→ **部件共用段**（下面）→ **該部件的規則**（上衣、下衣或鞋子三選一）→ **該部件的描述**。
- 每張都上傳 `body_f` 的身體圖當合身依據（男性版上傳 `body_m`），建議放在第一張（再附風格參考圖時，提示詞用「first attached image」指身體圖）。
- **姿勢要和身體圖一模一樣**（2026-11-28 試作的教訓）：法袍上衣的袖子和垂直線夾 22°，身體的手臂是 33°，差了 11°，組裝時要把袖子轉過去。**那次生成時已經附了 `body_f_sheet_v2`**（使用者 2026-11-29 確認），姿勢還是跑掉：附身體圖不保證姿勢一樣。下面的部件共用段已加上手臂與腿的角度要求，但效果未驗證；**生好之後一律先用 `check_pose.py` 量，這是送 Tripo 前的必要關卡**，差超過 5° 先給你看疊圖再決定。
- 檔名：`art_source/ref3d/player/<部件 ID>_sheet_v1.png`，部件 ID 寫在每段描述的標題。
- 生好請檢查：三個視角是同一件、圖上只有這一個部件、沒有身體或半透明的人形、沒有文字。不合就重生。
- 這兩套都是長袖、全包的；之後要做無袖、露肚子的，把描述寫成那樣就好（露出的皮膚由基底身體顯示）。

**部件共用段**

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

（可選）再上傳一張你喜歡的舊服裝圖當風格參考時，在部件共用段後面多貼這一句：

```text
The second attached image is only a style and detail reference (ornament, embroidery, trims, color
mood). Do not copy its capelet, its shoulder cape, its heels or any part that belongs to a different
garment piece.
```

**部件規則：上衣**（三選一，貼在部件共用段後面）

```text
This is the UPPER piece only. It covers the body from the middle of the neck down to the natural waist,
and the arms down to the wrists. A wide belt sits at the natural waist and is the bottom edge of this
piece; nothing hangs below the belt. The collar ends at the middle of the neck or lower; nothing rises
behind the head or the nape. No trousers, no skirt, no leg armor, no boots.
```

**部件規則：下衣**

```text
This is the LOWER piece only. It covers the body from the natural waist down to the ankle bones.
Its top edge is a slim, flat, plain waistband at the natural waist, with no belt, no buckle and nothing
above it (the belt belongs to the upper piece and will cover this waistband). The hem ends at the ankle
bones; nothing covers the feet. The two legs stay clearly separated; no full skirt that wraps both legs
together. No shirt, no armor above the waist, no boots or shoes.
```

**部件規則：鞋子**

```text
This is the SHOES piece only: one pair, left and right, standing exactly where the feet of the reference
body stand and the same distance apart. They cover the feet up to just above the ankle bones and no
higher. Flat soles with no raised heel; the feet stand flat on the ground exactly like the reference
body. No trousers, no legs, no socks; the boot openings are empty.
```

**板甲套裝的描述**（每段貼在對應的部件規則後面）

`top_plate_f` — 上衣：

```text
Piece: an elegant fitted steel cuirass shaped to the reference body, with fine engraved knotwork scrolls
inlaid with gold along its edges; layered steel pauldrons with curled, engraved rims; a mid-blue quilted
arming jacket showing at the collar and at the upper arms under the pauldrons; long fitted mail sleeves
that reach the wrists; leather bracers set with small steel plates and buckled straps. A wide dark
leather belt with an ornate brass buckle and decorative studs at the natural waist.
```

`bottom_plate_f` — 下衣：

```text
Piece: fitted dark-grey trousers. From the waistband hang four overlapping tassets (front, back and both
sides): engraved steel plates riveted onto mid-blue cloth panels with embroidered gold edges, reaching
mid-thigh and split between each other so the legs move freely. Engraved steel knee guards with small
fan-shaped side wings; slim steel greaves over the shins, held with leather straps. The trouser hems end
at the ankle bones.
```

`shoes_plate_f` — 鞋子：

```text
Piece: flat-soled dark leather ankle boots with articulated steel plates over the top of each foot, an
engraved steel toe cap, and small brass-buckled straps around the ankle.
```

**法袍套裝的描述**

`top_robe_f` — 上衣：

```text
Piece: an elegant corset-shaped bodice in mid-blue linen with a cream inner front panel closed by small
brass buttons, dark leather lacing down both sides, and a low standing collar fastened at the throat with
a small ornate gold clasp. Long fitted sleeves that widen slightly into embroidered cuffs at the wrists.
Dark-gold filigree embroidery along the seams, the collar and the cuffs; thin cream lace edging at the
neckline. A wide brown leather belt with an ornate brass buckle at the natural waist.
```

`bottom_robe_f` — 下衣：

```text
Piece: a layered skirt worn over fitted dark-grey trousers. At the front, a cream apron panel with
dark-gold floral embroidery and a lace hem, reaching the knees. At the back and at each side, a separate
longer mid-blue panel with a pointed, dagger-cut hem reaching mid-calf, bordered with dark-gold
embroidery. The panels are separate from each other and open between them, so the legs stay clearly
separated. The trouser hems end at the ankle bones.
```

`shoes_robe_f` — 鞋子：

```text
Piece: flat-soled dark brown leather ankle boots with a folded mid-blue cuff, small brass buckles and
fine gold filigree trim on the toe.
```

法袍下衣做成分開的幾片（前片到膝蓋、後面與兩側到小腿中段），不是整圈的長裙：整圈的長裙綁在兩條腿上跑步時會被撕開（管線文件 4.2）。風格參考使用者 11-16 的紅、藍法袍（束腰、金色花紋刺繡、蕾絲邊、尖角下襬），但拿掉短披肩與高跟（2026-11-28）。鞋子都只到腳踝：高筒靴會蓋到下衣的範圍，兩件一起穿時會互相穿過（管線文件 4.4）。

### A5. 怪物（一體成形，不分部件，不用上傳參考圖）

2026-11-28 起非人形一般怪也用 Tripo 生成（使用者：免費的動物太普通，要有本案的特色、不是現實長相）。下面兩張是樣品；屍鬼已經生好。野豬的提示詞是舊版的寫實動物，WP7.4 前我改寫成有特色的設計，連同其餘 8 隻一起給你。

**mob_draugr — 屍鬼遊卒（人形，之後上 Mixamo）**
檔名：`art_source/ref3d/mob/mob_draugr_sheet_v1.png`

```text
Subject: an undead Norse warrior, a single complete figure. A gaunt, mummified body with grey-blue
leathery skin stretched over bone, sunken glowing pale-blue eyes, a few strands of matted white hair,
a torn jaw. He wears the rotted remains of a mail shirt over a ragged tunic, a cracked leather belt,
tattered trousers and worn boots; a rusted iron plate on each shoulder.
Standing in an A-pose: feet shoulder-width apart, legs clearly separated, arms straight and held away
from the body at about 45 degrees, empty hands with fingers slightly apart, head upright.
No weapon, no shield, no cloak, nothing hanging loose that hides the arms or legs.
Simple, chunky, readable shapes suitable for a small low-polygon game enemy.
```

**mob_boar — 荒原野豬（備案：找不到合用的免費模型才生）**
檔名：`art_source/ref3d/mob/mob_boar_sheet_v1.png`

```text
Subject: a wild heathland boar, a single complete animal, stocky and low to the ground, about waist-high
to a human. Coarse dark-brown bristly fur with an ash-grey ridge of longer bristles along the spine,
a scarred snout, two short yellowed tusks, small angry eyes, cloven hooves, a short tail.
Neutral standing pose on all four legs, legs straight and clearly separated from each other, head level,
mouth closed. Simple, chunky, readable shapes suitable for a small low-polygon game enemy.
```

### A6. 不走 Tripo 的設計參考圖（可選）

武器和硬表面物件由我用 Blender 腳本做，這兩張只是讓我照著做的設計圖，沒有也可以。這兩張不適用三視角的共用段，直接用下面的整段。

**weapon_broadsword — 闊劍**　檔名：`art_source/ref3d/prop/weapon_broadsword_sheet_v1.png`

```text
Design reference sheet of one object on a plain flat light-grey background (#d9d9d9), flat even lighting,
no shadows, no text, no labels: a one-handed Norse broadsword standing vertically, point down, shown three
times in a row at the same scale: FRONT view, SIDE (edge-on) view, and a TOP view of the pommel.
Straight double-edged forged steel blade with a shallow fuller, a short straight iron crossguard engraved
with a simple knot pattern, a grip wrapped in dark leather, a lobed pommel. Slightly worn, no glow, no
magic effects, no scabbard. Realistic dark-fantasy style, original design. Wide 16:9 image.
```

**prop_horn_monument — 號角紀念碑（主城中央；這一個之後會送 Tripo，前面貼 A 的共用段，但把 `The design is left-right symmetric.` 那一行刪掉）**
檔名：`art_source/ref3d/prop/prop_horn_monument_sheet_v1.png`

```text
Subject: a stone monument for a town plaza: a great curved war horn of weathered bronze with gilded
bands, about three times the height of a person, mounted upright on a square carved granite pedestal.
The pedestal has Norse knotwork reliefs on all four faces and two shallow steps at its base.
Weathered, slightly mossy at the base, no people, no banners, no fire.
```

---

## B. 技能圖示表（一張 16 格，我來裁）

放置位置：`art_source/icons_raw/skill_sw_sheet_01_v1.png`。切好後我放到 `assets/icons/skills/<技能 ID>.png`。

```text
A sheet of 16 square game skill icons arranged in a strict 4 by 4 grid on a flat, very dark charcoal
background (#111111). Every icon is the same size, perfectly aligned in rows and columns, with a clear
empty gap between icons and an empty margin around the whole sheet. No text, no numbers, no letters,
no borders or frames around the icons, no rounded corners.
Style: painterly, realistic dark-fantasy with a Norse setting; each icon has one bold central motif that
reads clearly at small size, strong silhouette, dramatic rim light, a dark muted background inside the
icon, and a single dominant accent color. Steel greys with warm orange and gold accents for physical
skills. Consistent lighting direction (top-left) and consistent level of detail across all 16.
Original designs, not based on any existing game.
The 16 icons, in reading order from top-left:
1. a single broadsword mid-slash with a short silver arc
2. a heavy downward sword strike with an impact burst
3. a sword plunged into the ground with a ring of fire exploding outward
4. a pale blue crescent blade of energy flying forward
5. a spear thrust in a straight piercing line
6. a spinning whirl of steel blades around a warrior silhouette
7. a roaring warrior's head with a red aura
8. three fast red slash marks dripping blood
9. a pointing gauntlet with a taunting purple shockwave
10. a braced armored warrior with a golden stone-like aura
11. a round shield slamming forward with a shock ring
12. a wide horizontal sword sweep cutting a half-circle
13. a wolf's head howling, in steel and frost blue
14. a rune stone glowing gold
15. a clenched gauntlet fist
16. a cracked round shield
```

格子對應的技能 ID（我裁切時用）：1 `sw_basic`、2 `sw_bash`、3 `sw_flame_burst`、4 `sw_sword_wave`、5 `sw_spear_thrust`、6 `sw_whirlwind`、7 `sw_berserk_roar`、8 `sw_blood_flurry`、9 `sw_provoke`、10 `sw_endure`、11 `sw_shield_slam`、12 橫掃（WP3B.2 起是普攻的被動 `passive_cleave`，圖示照用）；13～16 是備用（天賦或增益圖示）。

---

## C. 配樂（Gemini 的音樂生成）

放置位置：`art_source/audio/bgm_raw/bgm_<名稱>_v<版次>.mp3`。試作先生第一首。

### bgm_ashen_marches — 灰燼原野（戰鬥場景，循環播放）

```text
Instrumental only, no vocals, no choir words. A driving Nordic dark-folk battle track for an action game
level set on a cold, ash-covered heath. About 110 BPM, in D minor. Deep frame drums and war drums keep a
steady, marching pulse; a bowed lyre and a low bowed string drone carry a simple, memorable minor-key melody;
occasional low horn calls answer the melody; a hammered dulcimer adds movement in the second half.
Tense and determined, not sad, not epic-trailer bombast. Keep the energy and instrumentation consistent
from start to finish so the track can loop seamlessly: no long intro, no fade-in, no fade-out, no final
big ending, end on the same pulse it began with. Length about 2 to 3 minutes.
```

### 其餘曲目（試作通過後再生；提示詞先列出，方向不對請告訴我）

| 檔名 | 場合 | 提示詞重點（都加上 `Instrumental only, no vocals`、`no fade-out, loopable`） |
| --- | --- | --- |
| `bgm_title` | 標題畫面 | Slow, solemn Nordic theme, about 70 BPM: a lone distant war horn call over a low string drone, then a sparse lyre melody joined by soft frame drum. Vast, cold, hopeful |
| `bgm_hub` | 主城 | Warm, calm Nordic folk for a fortress town at dusk, about 85 BPM: plucked lyre and nyckelharpa melody, soft hand drum, wooden flute, hearth-like and safe |
| `bgm_deeps` | 廢棄礦坑 | Dark underground battle track, about 120 BPM in E minor: metallic anvil hits and chains as percussion, low throat-like drone (instrumental), pulsing low strings, echoing cave reverb, claustrophobic and relentless |
| `bgm_miniboss` | 頭目登場 | Short intense loop, about 130 BPM: pounding war drums, aggressive low brass stabs, fast bowed strings ostinato |
| `bgm_boss` | 災主戰 | The climactic battle, about 140 BPM in D minor: massive war drums, low horns, fast string ostinato, a heroic lyre-and-horn melody that recalls the heath theme, wordless and fierce |
| `bgm_victory` | 凱旋結算（10～15 秒，不循環） | A short triumphant Nordic fanfare: horns and drums, resolving to a bright major chord, then a gentle lyre tail |
| `bgm_defeat` | 陣亡結算（10～15 秒，不循環） | A short mournful phrase: a single low horn and a slow bowed string line fading into silence |
