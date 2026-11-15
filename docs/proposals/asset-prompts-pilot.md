# 提示詞：3D 參考圖、技能圖示表、配樂

> 狀態：**A 節於 2026-11-15 依模組化部件的決定重寫**（只做男、女兩個基底，上衣、下衣是可混搭的部件；怪物一體成形或下載現成模型）。規則在 `docs/design/08-asset-pipeline.md`。B、C 兩節是 2026-11-14 的草案，沒有改。
> 優先順序低於 `asset-prompts-mockups.md`（展示圖）。**建議展示圖的前四張定案後再生這一批**，這樣畫風可以對齊。

共同規則：不要在提示詞裡加任何現有遊戲、作品或畫家的名字；不要上傳 `_reference/` 的圖。

---

## A. 3D 參考圖（給 Tripo 生成模型用）

規則與理由在 `docs/design/08-asset-pipeline.md` 第 4 節。重點：

- **一張圖只放一個部件的三個視角**（正面、左側面、背面）。不要把頭、頭髮、身體放進同一張圖。
- **照順序生成，前一步定稿才做下一步**，因為後面的圖要上傳前面的圖當參考：
  1. A1 兩張身體圖（只穿內衣褲）→ **先給我看**，定稿。
  2. A2 兩張頭的特寫（上傳該性別的身體圖）。
  3. A3 八張髮型（上傳該性別的頭的圖）、A4 四張服裝（上傳該性別的身體圖）。
- 生出來的圖請檢查：三個視角是同一個設計、沒有多出來的東西、沒有文字。不合就重生，不用修圖。
- 放置位置：`art_source/ref3d/<類別>/<檔名>`，檔名寫在每一段的標題下面。重生的版本把 `v1` 改成 `v2`，舊的留著。
- 圖生好就可以放進去，不佔我的工作包；Tripo 與 Blender 的部分排在階段 7。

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

### A3. 髮型（8 張，上傳該性別定稿的頭的圖）

每張都先貼共用段，再貼下面的「髮型共用段」，最後貼一行髮型描述。

髮型共用段：

```text
Use the attached image as the base: the same head, the same three views, the same framing and the same
scale. Change only one thing: add the hairstyle described below. The face, skin and neck stay identical.
Hair rules: the hair is one neutral light ash-grey color (#b8b8b8) with visible strand detail, matte,
with no highlights of any other color (it will be tinted later). The hair is made of solid, clumped,
sculpted-looking volumes: no loose flyaway strands, no thin wisps, no transparency.
The hair does not cover the eyes and does not reach below the base of the neck.
No hat, no helmet, no metal ornaments, no beard.
Hairstyle:
```

| ID | 檔名（`art_source/ref3d/player/`） | 接在最後的髮型描述 |
| --- | --- | --- |
| `hair_m_01` | `hair_m_01_sheet_v1.png` | `short cropped hair, slightly longer and tousled on top, tidy at the sides and back.` |
| `hair_m_02` | `hair_m_02_sheet_v1.png` | `shaved sides and back with a thick strip of longer hair on top, swept straight back.` |
| `hair_m_03` | `hair_m_03_sheet_v1.png` | `jaw-length hair swept back from the forehead, tucked behind the ears, ending at the nape.` |
| `hair_m_04` | `hair_m_04_sheet_v1.png` | `hair pulled back tightly into a short top-knot at the crown, tied with a leather cord.` |
| `hair_f_01` | `hair_f_01_sheet_v1.png` | `a thick braid wrapped around the head like a crown, the rest of the hair pinned up.` |
| `hair_f_02` | `hair_f_02_sheet_v1.png` | `a chin-length bob with a centre parting, tucked behind the ears.` |
| `hair_f_03` | `hair_f_03_sheet_v1.png` | `hair pulled back into a short, thick high ponytail tied with a leather cord, ending at the nape.` |
| `hair_f_04` | `hair_f_04_sheet_v1.png` | `two short thick braids starting at the temples and joined at the back of the head, the rest of the hair gathered at the nape.` |

髮型的款式是我提的【提案】，想換成別的直接改那一行就好；限制只有「不遮眼睛、不超過脖子根部、不要細碎的髮絲」（太長會穿過衣服，髮絲生不成模型）。

### A4. 服裝（4 張，上傳該性別定稿的身體圖）

一張圖是一整套，我會在腰帶的位置切成上衣（裝備的護甲欄）和下衣（裝備的下衣欄）兩個部件，之後可以和別套混搭。這兩套起始服裝都是長袖、全包的；之後要做無袖或露肚子的服裝，把那一套的描述寫成那樣就好（露出的皮膚由基底身體顯示）。每張都先貼共用段，再貼下面的「服裝共用段」，最後貼那一套的描述。

服裝共用段：

```text
Use the attached image as the base: the same person, the same A-pose, the same three views, the same
framing and the same scale. The head stays bald and unchanged and the hands stay bare. Dress this person
in the outfit described below. The underwear from the reference is hidden under the outfit. Any skin the
outfit leaves bare keeps exactly the same skin tone as the reference.
Outfit rules (the outfit will be cut into a separate upper piece and lower piece at the belt):
- There is a clearly visible belt at the natural waist. Everything above the belt is the upper piece and
  everything below it is the lower piece. Nothing from the upper piece hangs below the belt, and nothing
  from the lower piece rises above it.
- No cloak, no cape, no hood, no helmet, no weapon, no shield, no bags, no pouches.
- Nothing loose or flowing that hides the outline of the arms or legs; the legs stay clearly separated.
- All dyeable cloth is one solid mid-blue color (#3f6fa8). No other blue anywhere. Metal, leather and fur
  keep their natural colors.
Outfit:
```

**set_plate（板甲套裝，劍士可穿）**
檔名：`art_source/ref3d/player/set_plate_m_sheet_v1.png`、`set_plate_f_sheet_v1.png`

```text
Upper piece: a forged steel breastplate and backplate with layered steel pauldrons, worn over a riveted
chainmail shirt whose mail sleeves reach the wrists; leather bracers over the forearms; a mid-blue cloth
collar and mid-blue cloth visible at the upper arms under the pauldrons. Slightly worn steel with simple
engraved knotwork along the edges of the breastplate.
Belt: a wide dark leather belt with a square iron buckle.
Lower piece: a short chainmail skirt reaching mid-thigh, split at the front and back, over dark-grey wool
trousers; steel greaves over the shins; steel-capped leather boots.
```

**set_robe（符文法袍套裝，魔法師可穿）**
檔名：`art_source/ref3d/player/set_robe_m_sheet_v1.png`、`set_robe_f_sheet_v1.png`

```text
Upper piece: a fitted robe bodice of heavy mid-blue linen with a high standing collar and long narrow
sleeves that reach the wrists (not wide bell sleeves); dark-gold rune embroidery along the collar, down
the centre of the chest and around the cuffs; a short mantle of dark fur lying flat over the shoulders.
Belt: a wide woven sash in dark gold with a round bronze clasp.
Lower piece: a robe skirt made of a front panel and a back panel in the same mid-blue linen, reaching the
knees and open at both sides, with a band of dark-gold rune embroidery along the hem, worn over fitted
dark-grey trousers; soft dark leather boots reaching below the knee.
```

法袍下襬做成前後兩片、長度到膝蓋，是因為整圈的長裙綁在兩條腿上跑步時會被撕開（見管線文件 4.2）。

### A5. 怪物（一體成形，不分部件，不用上傳參考圖）

動物類（野豬、狼、渡鴉、蟾蜍、蝙蝠、甲蟲）先由我找免費的現成模型，找不到合用的才生圖。下面兩張是樣品：屍鬼一定要生；野豬的圖是備案，**先不用生**。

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
