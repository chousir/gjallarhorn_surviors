# 主城《號角堡・盟誓廣場（`hub_gjallarhold`）》參考圖 Prompt

> **視覺基準（對齊 `story.md`、`data/world/hub.json`、`phase-07-art-3d.md` WP7.12）**：
> - **世界觀**：號角吹響後世界卡在「永恆黃昏」，太陽黯淡、灰燼不落。號角堡是倖存者最後的據點，也是遠征的出發地。
> - **造型**：背靠高聳山壁的**半圓城**，五層半圓台地由山腳往峽灣層層下降；最上層緊貼山壁的就是盟誓廣場（遊戲裡可走的範圍）。
> - **材質與光**：淺灰白花崗岩、深色木構屋頂與龍頭山牆。光是「黃昏」但**整體陰冷**：灰燼霧、藍灰冷陰影、太陽只剩地平線一點暗琥珀，**暖光只來自火盆與大殿門口**。
> - **震撼感**：鳥瞰圖靠「山壁高到壓迫、往城的方向微微前傾」；廣場圖靠「大殿立面直接鑿進山壁，高出畫面頂端」。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。刻意不做白塔、不做劈開城區的岩脊。

---

> **【最終版做法分類，2026-12-12】** 每段標題後面的【】標籤就是做法，以標籤為準。下面的存放位置表若和標籤不同，照標籤：只有【Blender＋參考圖】、【Tripo】、【2D】要生圖，其餘不用生。
> - 【素材庫】用下載庫（70 件）或 CC0，不生圖，只改貼圖、比例或降面。
> - 【改樣本】拿已經有的模型（下載庫或本專案先做好的那件）在 Blender 改，不生圖；段內英文是給 AGY 的改法。
> - 【Blender】簡單或模組化的硬物，AGY 照段內英文文字直接建，不生圖。
> - 【Blender＋參考圖】要定造型的硬物（建築、地標、事件物件、武器、機械），生一張三視圖給 AGY。
> - 【Tripo】角色、NPC、怪物、寵物、玩家部件，生三視圖送 Tripo。
> - 【2D】地圖、場景、全身組裝、貼花與貼圖，只生圖不建模。
> - 標「備案」的 prompt 平常不用生，前一個做法做不好時才用。全部檔案的總表在 `00_資產製作分類總表.md`。

## 檔案存放位置對照表

| 圖 | 用途 | 視角 | 存放路徑 |
| --- | --- | --- | --- |
| **A. 廣場俯視** | 搭場景的版面依據（WP7.12） | 遊戲鏡頭 55° 斜俯視，正對山壁 | `%EG_ART_SOURCE%/concept/hub/hub_gjallarhold_plaza_v1.png` |
| **B. 全城鳥瞰** | 過場背景、遠景 | 高空遠處的電影鏡頭 | `%EG_ART_SOURCE%/concept/hub/hub_gjallarhold_aerial_v1.png` |

> `%EG_ART_SOURCE%/concept/` 放 2D 概念圖，和給 3D 三視圖用的 `ref3d/` 分開；目錄表在 `08-asset-pipeline.md` 第 7 節。

## 兩張怎麼對上

- **先生 A，再生 B**：生 B 時上傳 A 定稿圖，提示詞已寫明最上層要照 A 的擺法。
- **方位約定**：畫面上方＝山壁（遊戲座標 −Z），畫面下方＝廣場前緣與往下的大階梯（+Z），左右跟遊戲相同。
- **版面對照 `hub.json`**（廣場約 44 m 寬、30 m 深）：

| 東西 | `hub.json` 位置 | A 圖裡的位置 |
| --- | --- | --- |
| 號角紀念碑 | (0, −5)，半徑 2.4 | 正中略偏上 |
| 火盆 ×4 | (±3.4, −2)、(±3.4, −8) | 紀念碑四角 |
| 雕像 ×2 | (±6.5, −11)，高 3.6 | 紀念碑後方左右 |
| 大殿 | (0, −16.5)，12 × 3 | 上方正中，鑿進山壁 |
| 側殿 ×2 | (±13.5, −14.5)，9 × 5 | 上方左右 |
| 長屋 ×2 | (±19.5, −4)，5 × 8 | 左右兩邊，畫面中段 |
| 前緣火盆 ×2 | (±14, 8) | 下方女兒牆左右 |
| 出生點／大階梯 | (0, 4.5) 往前 | 下方正中 |
| 統領（戰情桌） | (2.4, −0.6) | 紀念碑前方偏右 |
| 行商（貨車） | (9, 4) | 右下 |
| 鐵匠（鐵砧與爐） | (14.5, −4) | 右側長屋前 |
| 史官（書台） | (−9, 4) | 左下 |
| 馴獸師（獸欄） | (−14.5, −4) | 左側長屋前 |

- **高度**：`hub.json` 的建築高 4～6 m 只是碰撞；外觀可以更高。大殿與側殿在畫面上方，做多高都不會擋到玩家；左右長屋請維持矮壯，免得擋住鐵匠與馴獸師。

---

## A. 廣場俯視（`hub_gjallarhold_plaza_v1.png`） 【2D】

```text
Environment concept art for a 3D action game hub area, shown exactly as the in-game camera sees it: a fixed high-angle view looking down at 55 degrees from horizontal, camera centered and facing straight toward the cliff, no roll, no sideways tilt, mild perspective. The layout is left-right symmetric.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
No characters, no people, no animals, no text, no labels, no UI, no watermark.

Scene: The Oath Plaza of Gjallarhold, the topmost terrace of a half-ring fortress city built against a colossal mountain cliff, the last refuge of survivors at the end of the world, under an eternal twilight.

Layout, as seen in the image (top of image = the cliff, bottom of image = the open front edge of the terrace):
- A wide flat terrace about 44 meters across and 30 meters deep, paved with large worn pale grey-white granite slabs with dark joints, and a faint ring of carved runes around the center.
- Slightly above the middle of the image: the Horn Monument, a round stepped granite plinth about 5 meters across carrying a colossal ancient curved war-horn of dark weathered bronze, about 6 meters tall, cracked along its length, its bell mouth turned toward the sky.
- Four iron braziers on short stone pedestals in a square around the monument, two in front and two behind it, burning with low warm orange flames.
- Behind the monument, on the left and right: two 4-meter granite statues of hooded Norse warriors leaning on long-hafted axes, facing the plaza.
- Top center, at the foot of the cliff: the Great Oath Hall, its towering facade carved directly into the dark cliff rock: a massive gabled entrance with huge dark timber doors glowing warm at the gap, stacked steep roofs of dark wooden shingles with carved dragon-head gable ends, heavy granite buttresses. The facade rises far above the plaza and out of the top of the frame.
- Top left and top right: two tall flanking halls, also built against the cliff, in the same style, slightly lower than the great hall.
- Far left and far right edges, around the middle of the image: one long, low, solid longhouse on each side with steep dark roofs, running along the sides of the plaza.
- Bottom edge: a low granite parapet wall with a wide grand stairway opening at bottom center that descends out of the frame; one more iron brazier on the parapet line at the left and one at the right.
- Beyond the parapet, in the bottom corners: glimpses of the lower city tiers far below, rooftops and walls sinking into cold mist.
- Small station props, with no people: just in front of and to the right of the monument, a heavy war table with a carved map and a spear rack; lower right, a covered trader's cart with crates; in front of the right longhouse, a smithy corner with a stone forge glowing orange and a black iron anvil; lower left, a wooden lectern with a large book and a lyre; in front of the left longhouse, a beast-keeper's corner with a hide shelter, wooden feed troughs and a low fence.

Mood and light: cold and gloomy overall, imposing and silent. Thick grey ash haze in the air, cold blue-grey shadows, the sky a dim slate grey with only a weak dull amber glow low on the horizon. The only warm light comes from the braziers, the forge and the hall doors. Light ash dust on roofs and ledges, frost on stone edges. Strong readable shapes: pale paving against dark roofs and the black cliff.
```

---

## B. 全城鳥瞰（`hub_gjallarhold_aerial_v1.png`） 【2D】

> 生成時上傳 A 定稿圖。這張是過場背景，不用照遊戲視角。

```text
Cinematic environment concept art, a wide establishing shot for a cutscene background.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
No characters, no text, no labels, no UI, no watermark.

The attached image shows the topmost terrace of this city from the game camera. Keep its buildings, their positions and their orientation exactly the same, seen here from far away and much smaller.

Scene: Gjallarhold, the last fortress city of the survivors, seen from high in the air far in front of it, looking toward the mountain under an eternal twilight.

Composition:
- A colossal sheer cliff of black granite fills the upper part of the image, rising more than a kilometer straight up and leaning slightly forward over the city, so it feels like it could fall at any moment. It is scarred with deep vertical cracks, frozen waterfalls hanging in long pale columns, and enormous weathered rune carvings half eaten by erosion. Its top disappears into heavy dark storm clouds and drifting ash.
- At the foot of the cliff, a half-ring city of five terraced tiers steps down from the cliff toward a frozen fjord at the bottom of the image, like a giant stone amphitheater. Each tier is held by a thick pale grey-white granite ring wall with square gate towers; the gates are staggered so one zigzag road climbs through all five tiers.
- The tiers are packed with steep dark wooden roofs with carved dragon-head gable ends, stone longhouses and narrow stairways, with only a few small warm window lights.
- The topmost tier, pressed against the cliff, is the Oath Plaza exactly as in the attached image: the wide pale paved terrace, the giant bronze war-horn monument at its center ringed by four braziers, two statues behind it, the Great Oath Hall carved into the cliff at the back with two flanking halls, a longhouse on each side, and the grand stairway at the front edge descending to the tier below.
- The great hall's carved facade is the largest building in the city, yet it looks tiny against the cliff above it.
- At the bottom, the frozen fjord with cracked grey ice and a stone harbor wall; dark pine slopes at the left and right edges of the image.

Mood and light: dread and overwhelming scale, cold and gloomy. Ash haze thickening with distance, cold blue-grey shadows across the whole city, the sun only a dim smudge of dull amber behind the ash near the horizon. The only warm points are the braziers on the Oath Plaza and scattered window lights, so the top tier reads as the heart of the city. Light ash and frost on every roof and wall.
```

---

## C. 廣場手繪地圖（`hub_gjallarhold_map_v1.png`） 【2D】

> 把 A 圖（55° 廣場）轉成手繪桌遊地圖風格（參考 `map_ashen_marches` 的地圖圖）。生成時**同時上傳兩張**：第 1 張是 A 圖（內容與擺位），第 2 張是灰燼地圖（只取畫風）。
> 正方形 1:1：廣場 44 × 30 m 放中間，上方多出的一條畫山壁腳與大殿屋頂，下方畫女兒牆與大階梯。正上方往下看，所以大殿只看得到屋頂、看不到立面。
> 存至：`%EG_ART_SOURCE%/concept/hub/hub_gjallarhold_map_v1.png`

```text
Top-down game map illustration in a hand-painted fantasy battle-map style.
Use the two attached images as follows:
- Image 1 is the CONTENT and LAYOUT reference: the same plaza, buildings, props and their exact positions and orientation. It is drawn at a 55-degree angle; redraw everything as seen from DIRECTLY ABOVE (orthographic 90-degree top-down view, no perspective, no visible walls or facades, buildings shown as their roofs).
- Image 2 is the STYLE reference only: copy its painting style, line work, texture and muted color treatment. Do NOT copy any of its content (no farmland, no graveyard, no ponds, no forest road, no ruined houses).
Square 1:1 image, highest resolution available. No text, no labels, no grid, no compass, no legend, no UI, no watermark, no people, no animals.

Style (from image 2): hand-painted digital gouache-and-ink look; thin dark brown-black ink outlines around every object; soft painterly brush texture inside shapes; muted, desaturated earthy grey palette; soft short shadows falling toward the lower right; subtle paper grain; clean shapes that read at a glance like a tabletop battle map.

Layout (top of image = the cliff, bottom of image = the open front edge):
- Top band, about the top fifth: the foot of the dark grey rock cliff seen from above as cracked rock ledges with snow lying in the cracks. The Great Oath Hall at top center, seen as its stacked steep dark wooden shingle roofs with carved ridge beams and dragon-head gable tips, set into the rock. Two flanking halls at top left and top right, also seen as roofs, joined to the great hall by roofed walkways. Short stone stairs lead down from each hall onto the plaza.
- The plaza: a wide pavement of large irregular pale grey granite slabs with dark joints, some cracked or broken, thin snow drifts along the edges and in the joints, and a large ring of carved runes around the center.
- Slightly above the middle: the Horn Monument seen from above, a round stepped plinth drawn as concentric stone rings, with the giant curved dark-bronze war-horn resting on it in the same orientation as in image 1, its cracks and metal bands visible.
- Four iron braziers in a square around the monument, drawn as round bowls with small glowing orange coals and a soft warm glow on the slabs around them.
- Behind the monument on the left and right: the two warrior statues seen from above as hooded heads, broad shoulders and axe heads on square stone bases.
- Left and right edges, around the middle: one long low longhouse on each side, seen as long steep dark roofs with a ridge beam and dragon-head ends.
- In front of the left longhouse: the beast-keeper's corner, a wooden-fenced pen with scattered straw, a hide lean-to tent and two feed troughs.
- In front of the right longhouse: the smithy, a stone forge with a square chimney top and glowing coals, an anvil on a tree stump, a quench barrel, a tool rack and a few barrels.
- Just in front of the monument and to the right: the war table with an unrolled map, next to a spear rack with two round shields.
- Lower right: the covered trader's wagon seen from above as a pale canvas top with two wheels, surrounded by sacks, crates and barrels.
- Lower left: the skald's wooden lectern with an open book, a lyre leaning beside it and a small stool.
- Bottom edge: the crenellated granite parapet wall seen from above as a thick band with square merlons, a wide stairway opening at bottom center whose steps descend out of the frame, and one brazier on the parapet at the left and one at the right.
- Outside the parapet, in the bottom corners and below the side walls: a sheer drop into pale fog, with a few small rooftops of the lower city tier showing through the mist.

Extra detail (this map covers a small area, so add more fine detail than usual): worn footpaths across the slabs from the stairway to the monument and to each station; scattered snow patches and frozen puddles; firewood piles, coiled rope, hay bundles, small sacks and crates near the buildings; dark ash streaks around the braziers; frost along the parapet tops; iron studs on the hall doors visible under the roof edges; a few loose broken slabs.

Mood: cold and gloomy, muted blue-grey and stone-grey tones. The only warm colors are the small orange glows of the braziers, the forge and the hall doors. Keep every object clearly outlined and easy to read.
```

---

## D. 主城物件（建築、地標、火源、擺設）

### 做法總覽

| 類別 | 做法 | 參照 |
| --- | --- | --- |
| **建築**（大殿、側殿、連廊、長屋、牆角小屋） | **AGY** 在 Blender 建高細節源檔 → 專案腳本降面、烘焙 ORM（`05-art-direction.md` 第 4 節、`10-agy-props-addendum.md`）。**不走 Tripo**（直線和屋瓦會糊）。 | 每棟：**三視圖＋屋頂俯視圖**（本段提示詞）、`spec_packet.json`（尺寸、底面對齊 `hub.json` 碰撞框、`bottom_center`、正面朝 −Y）、A 圖（55° 廣場）與 C 圖（地圖） |
| **地標、火源、擺設** | 紀念碑、雕像生圖給 AGY；火源、擺設用下載庫改或 AGY 照文字直接建（見各段標籤） | 本段三視圖或文字 |
| **城牆、垛口、大階梯、殿前台階、廣場鋪面** | Blender 程序化模組；花崗岩用 ambientCG CC0 可平鋪材質 | D-6 模組文字、A 圖 |
| **山壁** | Poly Haven 岩石＋大片地形網格 | A、B 圖 |
| **下層城區** | 2～3 款低面數小屋重複擺在霧裡，或直接用 B 圖當背景片 | D-6 小屋文字 |
| **雪** | 不畫進模型，用引擎的雪 Shader（屋頂朝上的面加白） | — |

- **成對的共用一個模型、鏡像擺放**：側殿 ×2、長屋 ×2、雕像 ×2、牆角小屋 ×2。
- **生成時都上傳 A 圖（55° 廣場定稿）當畫風參考**，提示詞已寫明不畫廣場。
- **屋頂俯視圖**：每棟建築的三視圖定稿後，再用 D-0 的通用提示詞補一張正上方的屋頂圖（上傳該棟三視圖）。

### 物件對照表

| 類別 | 名稱 | ID | 預算（面／貼圖） | 來源 | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| 建築 | 盟誓大殿 | `bld_oath_hall` | 15k～30k／2K | 新圖 D-1 | `%EG_ART_SOURCE%/ref3d/prop/bld_oath_hall_sheet_v1.png`、`_top_v1.png` |
| 建築 | 側殿（左右共用） | `bld_flank_hall` | 15k～30k／2K | 新圖 D-2 | `%EG_ART_SOURCE%/ref3d/prop/bld_flank_hall_sheet_v1.png`、`_top_v1.png` |
| 建築 | 連廊（可重複的段） | `bld_colonnade` | 3k～6k／1K | Blender（D-3 文字） | `%EG_ART_SOURCE%/ref3d/prop/bld_colonnade_sheet_v1.png` |
| 建築 | 長屋（左右共用） | `bld_longhouse` | 15k～30k／2K | 新圖 D-4 | `%EG_ART_SOURCE%/ref3d/prop/bld_longhouse_sheet_v1.png`、`_top_v1.png` |
| 建築 | 牆角小屋（左右共用） | `bld_wall_hut` | 3k～6k／1K | 新圖 D-5 | `%EG_ART_SOURCE%/ref3d/prop/bld_wall_hut_sheet_v1.png` |
| 模組 | 城牆、垛口、轉角塔、大階梯 | `kit_hub_wall_*` | 每件 0.5k～3k／Tile | 程序化，參考 D-6 | `%EG_ART_SOURCE%/ref3d/prop/kit_hub_wall_sheet_v1.png` |
| 背景 | 下層城區小屋 ×3 款 | `bld_lower_house_a～c` | 每款 1k～2k／1K | Blender（D-6 文字） | `%EG_ART_SOURCE%/ref3d/prop/bld_lower_house_sheet_v1.png` |
| 地標 | 號角紀念碑（含階梯底座） | `prop_horn_monument` | 15k～30k／2K | 新圖 D-7（下載庫 11 號角太小，只當造型參考） | `%EG_ART_SOURCE%/ref3d/prop/prop_horn_monument_sheet_v1.png` |
| 地標 | 戰士雕像（左右共用） | `prop_hub_statue` | 3k～6k／1K | 新圖 D-8 | `%EG_ART_SOURCE%/ref3d/prop/prop_hub_statue_sheet_v1.png` |
| 火源 | 石座火盆（紀念碑四角） | `prop_hub_brazier_pedestal` | 3k～6k／1K | Blender（D-9 文字） | `%EG_ART_SOURCE%/ref3d/prop/prop_hub_fire_sheet_v1.png` |
| 火源 | 三腳火盆（女兒牆） | `prop_hub_brazier_tripod` | 3k～6k／1K | 下載庫 16 | 同上一張 |
| 火源 | 壁掛火把（大殿門口） | `prop_hub_wall_torch` | 3k～6k／1K | 下載庫 28 | 同上一張 |
| 馴獸師 | 圍欄段與轉角柱 | `prop_fence_segment` | 3k～6k／1K | Blender（D-10 文字） | `%EG_ART_SOURCE%/ref3d/prop/prop_beast_corner_sheet_v1.png` |
| 馴獸師 | 獸皮棚 | `prop_hide_leanto` | 3k～6k／1K | Blender（或下載庫 51 改） | 同上一張 |
| 馴獸師 | 飼料槽、乾草堆 | `prop_feed_trough`、`prop_hay_pile` | 3k～6k／1K | Blender（D-10 文字） | 同上一張 |
| 鐵匠 | 工具架、淬火桶、鐵砧樹樁 | `prop_smith_tool_rack`、`prop_quench_tub`、`prop_anvil_stump` | 3k～6k／1K | 下載庫 41、20 改＋Blender | `%EG_ART_SOURCE%/ref3d/prop/prop_smith_corner_sheet_v1.png` |
| 雜物 | 柴堆、繩圈、麻袋 | `prop_firewood_pile`、`prop_rope_coil`、`prop_sack` | 每件 0.5k～1.5k／512 | Blender（D-12 文字） | `%EG_ART_SOURCE%/ref3d/prop/prop_hub_clutter_sheet_v1.png` |
| 地面 | 符文圓環貼花 | `decal_rune_ring` | 2K 貼圖 | 新圖 D-13 | `%EG_ART_SOURCE%/ref3d/prop/decal_rune_ring_v1.png` |
| 已有 | 戰情桌、行商貨車、秤、鐵砧、鐵槌、火鉗、里拉琴、書台、狼 | 見 `hub_npcs.md` | — | `hub_npcs.md` | — |
| 下載庫 | 木箱 10、木桶 20、武器架 41、圓盾 12、長矛 33、石造熔爐 52、金屬錠 21、板凳 36 | — | 降面後套用 | 直接用 | — |

> 新 ID 請一併登記到 `02-naming.md`。

### D-0. 屋頂俯視圖（通用，每棟建築各生一張） 【2D 補充圖：每棟建築一張】

> 上傳該棟建築的三視圖定稿；存成 `<ID>_top_v1.png`。
```text
Reference image for 3D modeling. The same building as in the attached three-view sheet, shown exactly once from DIRECTLY ABOVE: orthographic 90-degree top-down view, no perspective, the front of the building facing the BOTTOM edge of the image.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Draw exactly the same building with the same roof shapes, ridge beams, gable ends, chimneys and roof materials as in the attached image, so the roof layout can be modeled precisely.
- Show every roof plane, ridge, valley and overhang clearly.
- No snow, no people, no surrounding ground.
```

### D-1. 盟誓大殿（`bld_oath_hall`） 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/bld_oath_hall_sheet_v1.png`。正面是廣場上看到的那面；背面是貼著山壁的平整岩面（模型背後埋進山壁，不用細做）。碰撞框只有門廊前緣 12 × 3 m，外觀可以大很多。
```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite, dark timber and wooden shingle PBR materials, matte surfaces, original design.

Use the attached 55-degree plaza image ONLY as the style and material reference (same pale grey-white granite, dark weathered timber, dark wooden shingles, carved dragon-head gable ends). Do NOT draw the plaza or any other building.

Subject: The Great Oath Hall, the largest building of a Norse fortress city, built against and partly carved into a sheer rock cliff. About 18 meters wide, 14 meters deep and 16 meters to the top roof ridge, with a square stone tower rising behind the roofs to about 26 meters.
Design details:
- Front: a deep pillared porch of thick carved timber posts on granite bases, a massive arched double door of dark timber with iron studs and ring handles, a broad granite stair of seven steps leading up to it across the full width of the porch.
- Roofs: three stacked steep gabled roofs of dark wooden shingles, each smaller and higher than the one below, with thick crossed ridge beams and carved dragon-head gable ends; a lower shingle skirt roof around the porch.
- Walls: dark vertical timber planks with carved knotwork bands over a tall pale grey-white granite plinth; narrow arched windows.
- Behind the roofs: a square granite tower with narrow slit windows and a simple flat parapet top, its back merging into rough rock.
- Two iron wall-torch brackets on the porch pillars, empty (no flames).
- Back view: the back of the hall and tower ends in a flat, rough-cut rock mass where it meets the cliff.
- No snow, no frost piles, no people, no smoke, no fire particles (snow and fire are added later in the engine).
```

### D-2. 側殿（`bld_flank_hall`）— 左右共用 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/bld_flank_hall_sheet_v1.png`。碰撞框 9 × 5 m；畫右邊那棟，左邊鏡像。
```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite, dark timber and wooden shingle PBR materials, matte surfaces, original design.

Use the attached 55-degree plaza image ONLY as the style and material reference (same pale grey-white granite, dark weathered timber, dark wooden shingles, carved dragon-head gable ends). Do NOT draw the plaza or any other building.

Subject: Flank Hall, a tall three-storey Norse stave-style hall that stands beside the Great Oath Hall. About 10 meters wide, 7 meters deep and 14 meters to the top ridge.
Design details:
- Three stacked storeys, each with its own steep dark wooden shingle roof skirt, getting narrower toward the top; a small belfry-like top roof with crossed ridge beams and carved dragon-head gable ends.
- Dark vertical timber plank walls with carved knotwork bands, small arched windows on every storey, a heavy timber door at ground level under a small gabled porch.
- A tall pale grey-white granite plinth around the base, with five granite steps up to the door.
- A covered walkway opening on one side at first-floor height, where the colonnade joins.
- No snow, no frost piles, no people, no smoke, no fire particles (snow and fire are added later in the engine).
```

### D-3. 連廊（`bld_colonnade`）— 可重複的一段 【Blender】

> **做法**：不生圖。連廊是柱子加屋頂的重複段，AGY 照下面英文建，材質跟側殿一致。

> 不用生圖。做成 4 m 長的一段，兩端可接續；連接大殿與側殿。
```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Left-right symmetric.
Realistic dark-fantasy Norse style, dark timber and wooden shingle PBR materials, matte surfaces, original design.

Subject: Covered Colonnade Segment, one repeatable 4-meter-long section of a roofed walkway between Norse halls, about 3 meters wide and 5 meters tall.
Design details:
- Two pairs of thick carved timber posts on square granite bases, joined by heavy beams with simple knotwork carving and a low wooden railing between them.
- A steep dark wooden shingle roof running along the length, with both ends cut flat so segments can be joined end to end.
- Plank floor raised one step above the ground.
- No snow, no frost piles, no people, no smoke, no fire particles (snow and fire are added later in the engine).
```

### D-4. 長屋（`bld_longhouse`）— 左右共用 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/bld_longhouse_sheet_v1.png`。碰撞框 5 × 8 m（長邊沿廣場側邊）；**要矮壯**，免得擋住前面的鐵匠與馴獸師。鐵匠那棟在旁邊放下載庫的石造熔爐 52，不另做。
```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite, dark timber and wooden shingle PBR materials, matte surfaces, original design.

Use the attached 55-degree plaza image ONLY as the style and material reference (same pale grey-white granite, dark weathered timber, dark wooden shingles, carved dragon-head gable ends). Do NOT draw the plaza or any other building.

Subject: Norse Longhouse, a long, low, solid hall. About 6 meters wide, 9 meters long and 6 meters to the ridge. In the FRONT view the gable end faces the viewer.
Design details:
- A low heavy granite base wall about 1 meter high all around, with dark vertical timber plank walls above it and exposed crossed timber framing.
- One long steep roof of dark wooden shingles reaching low over the walls, a thick ridge beam ending in carved crossed dragon-head gable boards at both ends.
- A wide timber door under a small porch roof on the long side facing the plaza, two small shuttered windows on each long side.
- No snow, no frost piles, no people, no smoke, no fire particles (snow and fire are added later in the engine).
```

### D-5. 牆角小屋（`bld_wall_hut`）— 左右共用 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/bld_wall_hut_sheet_v1.png`。蓋在廣場前方女兒牆的兩個角上，一半懸出牆外。
```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite, dark timber and wooden shingle PBR materials, matte surfaces, original design.

Use the attached 55-degree plaza image ONLY as the style and material reference (same pale grey-white granite, dark weathered timber, dark wooden shingles, carved dragon-head gable ends). Do NOT draw the plaza or any other building.

Subject: Wall Corner Watch Hut, a small Norse lookout hut built on the corner of a fortress parapet. About 3.5 meters wide, 3.5 meters deep and 5 meters tall.
Design details:
- Dark timber plank walls on a granite base, one small shuttered window on each side, a low timber door.
- A steep pyramid-like roof of dark wooden shingles with a carved dragon-head tip.
- A small timber balcony with a railing on the outer side, held up by diagonal wooden braces.
- No snow, no frost piles, no people, no smoke, no fire particles (snow and fire are added later in the engine).
```

### D-6. 城牆模組與下層城區小屋 【Blender】

> **做法**：不生圖。城牆模組 Blender 程序化做（花崗岩用 ambientCG CC0）；下層城區小屋只在霧裡遠看，AGY 先做 A 款，B、C 款由 A 改比例和屋頂。兩段英文都直接給 AGY。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Straight wall segment: 4 meters long, 1.2 meters thick, 3 meters tall on the outside, with crenellations (square merlons) on top and a walkway on the inside; large pale grey-white granite blocks with dark joints and a slight outward batter at the base.
- Outer corner tower: a square bastion 4 × 4 meters, slightly taller than the wall, same crenellations.
- Stair segment: a wide granite stairway section 6 meters wide and 4 meters long with low granite side walls and square caps.
- Merlon block: one crenellation block 0.8 meters wide.
- Clean straight edges, weathered and chipped corners; no snow, no moss.
```
```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- House A: a small gabled timber house, 5 × 7 meters, dark shingle roof, granite base.
- House B: a narrow two-storey timber house, 4 × 6 meters, steep roof with a small dragon-head gable.
- House C: a low stone-walled storehouse, 5 × 5 meters, turf-and-shingle roof.
- Simple, chunky shapes with few details (they will be seen only far away through fog); no snow, no people.
```

### D-7. 號角紀念碑（`prop_horn_monument`） 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/prop_horn_monument_sheet_v1.png`。碰撞是半徑 2.4 m 的圓；底座做成三層圓階梯，號角架在兩個石托上，號口朝上偏右（照 A 圖）。
```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite and dark bronze PBR materials, matte surfaces, original design.

Use the attached 55-degree plaza image ONLY as the style and material reference (same pale grey-white granite, dark weathered timber, dark wooden shingles, carved dragon-head gable ends). Do NOT draw the plaza or any other building.

Subject: The Horn Monument, the centerpiece of a Norse fortress plaza: a colossal ancient curved war-horn displayed on a stepped stone plinth.
Design details:
- Plinth: three round stacked granite steps, the bottom one about 5 meters across, each step about 0.35 meters high, edges worn.
- Two thick carved granite cradle supports on top of the plinth, holding the horn horizontally.
- The horn: about 6 meters long, a great curved cone of dark weathered bronze with a green patina, ringed by four broad riveted bronze bands, its wide bell mouth curving upward at one end and its narrow mouthpiece at the other. A deep crack runs along its side, with jagged edges.
- In the FRONT view the bell mouth is on the right side of the image.
- Solid thick geometry; no snow, no fire, no text.
```

### D-8. 戰士雕像（`prop_hub_statue`）— 左右共用 【Blender＋參考圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/prop_hub_statue_sheet_v1.png`。碰撞半徑 0.8 m、高 3.6 m（含底座）。
```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite PBR materials, matte surfaces, original design.

Use the attached 55-degree plaza image ONLY as the style and material reference (same pale grey-white granite, dark weathered timber, dark wooden shingles, carved dragon-head gable ends). Do NOT draw the plaza or any other building.

Subject: Guardian Warrior Statue, a 4-meter granite statue of an old Norse warrior standing watch, on a square base.
Design details:
- A bearded warrior in a simple rounded helmet and a heavy hooded cloak falling to the feet, standing straight and facing forward.
- Both hands resting on the pommel of a long-hafted axe held upright in front of the body, the axe head on the ground between the feet.
- Long beard sculpted as one solid mass, deep folds in the cloak.
- A square stepped granite base about 1.6 meters wide and 0.6 meters tall.
- Weathered surface with chipped edges and dark rain streaks; no snow, no moss.
```

### D-9. 火源三件 【改樣本＋素材庫：下載庫 16、28】

> **做法**：不生圖。火焰用特效，模型只做炭火發光。
> - **石座火盆** `prop_hub_brazier_pedestal`（紀念碑四角）：AGY 照下面英文建；鐵盆可拿下載庫 16 的盆身放大。
> - **三腳火盆** `prop_hub_brazier_tripod`（女兒牆）← 下載庫 16 營火盆，降面即可。
> - **壁掛火把** `prop_hub_wall_torch`（大殿門口）← 下載庫 28 壁掛火把，換成主城的黑鐵色調。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered granite and black iron PBR materials, matte surfaces.
Pedestal Brazier: a wide round iron bowl with riveted rim and knotwork bands, about 0.9 meters across, on a short octagonal granite pedestal; total height about 1 meter. Filled with glowing orange coals (separate glowing part), no flames. Chunky solid geometry, no thin wires; no smoke, no sparks.
```

### D-10. 馴獸師角落 【Blender】

> **做法**：不生圖，四件都是簡單木作，AGY 照下面英文建。獸皮棚也可以拿下載庫 51 營帳改成單斜頂。

> 包含（圍欄段 `prop_fence_segment`、獸皮棚 `prop_hide_leanto`、飼料槽 `prop_feed_trough`、乾草堆 `prop_hay_pile`）。
```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Fence segment: a 2-meter rough split-rail wooden fence section with two upright posts and three thick horizontal rails, plus one separate thicker corner post; about 1.1 meters tall.
- Hide lean-to: a 3-meter-wide shelter of three wooden poles and a sloping roof of stitched pale tanned hides tied down with thick cords, open at the front, about 2.2 meters tall.
- Feed trough: a 1.5-meter wooden trough of thick planks on short legs, half full of hay.
- Hay pile: a loose round heap of dry straw about 1.2 meters across, sculpted as solid clumps (NO thin single straws).
- Weathered wood and leather; no snow, no animals.
```

### D-11. 鐵匠角落 【素材庫：下載庫 41、20＋Blender】

> **做法**：不生圖。**工具架** ← 下載庫 41 武器架改：架上改掛火鉗、鐵鎚、鑿子，前面加一張工作台。**淬火桶** ← 下載庫 20 木桶從中間切半、裝深色水。**鐵砧樹樁**由 AGY 照下面英文建。熔爐用下載庫 52、鐵砧用下載庫 03。

> 包含：工具架 `prop_smith_tool_rack`、淬火桶 `prop_quench_tub`、鐵砧樹樁 `prop_anvil_stump`。
```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Workbench with tool rack: a heavy 1.8-meter timber workbench with a raised back rack holding tongs, hammers and chisels hung on iron pegs (tools fixed solidly to the rack), a few iron bars on the bench; about 1.6 meters tall.
- Quench tub: a wide low half-barrel of dark oak with iron hoops, about 0.9 meters across, filled with dark water.
- Anvil stump: a thick round tree stump about 0.8 meters across and 0.6 meters tall with rough bark and an iron band, its flat top cut for an anvil to sit on (no anvil).
- Soot-darkened wood and iron; no fire, no smoke, no sparks.
```

### D-12. 雜物 【Blender】

> **做法**：不生圖，三件都是簡單形狀，AGY 照下面英文建。麻袋也給第二章的碎礦袋（map02 C-1）當樣本。

> 包含（柴堆 `prop_firewood_pile`、繩圈 `prop_rope_coil`、麻袋 `prop_sack`）。散放在建築旁、貨車旁。
```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Firewood pile: split logs stacked in a neat low pile about 1.2 meters long and 0.7 meters tall, bark on the outside, pale split faces.
- Rope coil: a thick hemp rope coiled flat on the ground, about 0.6 meters across, sculpted as solid thick loops.
- Grain sack: a full rough burlap sack about 0.7 meters tall, tied at the top with a thick cord, slightly slumped.
- Chunky solid shapes, no thin loose strands; no snow.
```

### D-13. 符文圓環貼花（`decal_rune_ring`） 【2D 貼圖】

> 存至：`%EG_ART_SOURCE%/ref3d/prop/decal_rune_ring_v1.png`。正方形俯視貼圖，之後在 Blender 或 Godot 做成地面貼花（Decal），中間挖空放紀念碑底座。
```text
Top-down texture for a game ground decal. Square 1:1 image, highest resolution available. Orthographic 90-degree view from directly above, no perspective, flat even lighting, no shadows, no text other than the carved runes, no watermark.

Subject: A large ring of carved Norse runes set into pale grey-white granite paving.
Design details:
- Two concentric carved grooves forming a ring band, with a continuous row of evenly spaced angular runes cut into the stone between them, about 40 runes around the ring.
- The carving is shallow and worn, with dark grime in the grooves and slightly lighter worn stone around them.
- The center of the ring and the area outside it are plain flat granite slabs with dark joints, so the decal blends into the paving.
- Perfectly circular and centered; no snow, no objects.
```
