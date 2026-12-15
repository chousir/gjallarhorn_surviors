# 第一章《灰燼邊疆（`map_ashen_marches`）》地圖、場景、物件與怪物參考圖 Prompt 總表

- **第一部　地圖與場景**：手繪地圖 1 張（搭場景的版面依據）、55° 遊戲畫面參考圖 8 張（只畫環境，看各區物件怎麼擺）。
- **第二部　物件**：戰術機關、可破壞物、廢墟、村落、墓地、枯木石頭與地面貼花。
- **第三部　怪物**：小怪 6、頭目 4（含 3 把武器）、災主 1（分 3 件）；提示詞取自專案，7 隻照 `monster.md` 改過。**11 隻的模型都已完成**（標（已完成）），頭目的 3 把另掛武器還沒做。

---

> **【最終版做法分類，2026-12-12】** 每段標題後面的【】標籤就是做法，以標籤為準。下面的存放位置表若和標籤不同，照標籤：只有【Blender＋參考圖】、【Tripo】、【2D】要生圖，其餘不用生。
> - 【素材庫】用下載庫（70 件）或 CC0，不生圖，只改貼圖、比例或降面。
> - 【改樣本】拿已經有的模型（下載庫或本專案先做好的那件）在 Blender 改，不生圖；段內英文是給 AGY 的改法。
> - 【Blender】簡單或模組化的硬物，AGY 照段內英文文字直接建，不生圖。
> - 【Blender＋參考圖】要定造型的硬物（建築、地標、事件物件、武器、機械），生一張三視圖給 AGY。
> - 【Tripo】角色、NPC、怪物、寵物、玩家部件，生三視圖送 Tripo。
> - 【2D】地圖、場景、全身組裝、貼花與貼圖，只生圖不建模。
> - 標「備案」的 prompt 平常不用生，前一個做法做不好時才用。全部檔案的總表在 `00_資產製作分類總表.md`。

## 第一部　地圖與場景 【2D：只生圖，不建模】

> **用途**：1-1 的地圖是搭場景的版面依據；場景 01～08 是 55° 遊戲畫面，不畫角色和怪物，只給美術看各區物件照地圖怎麼擺、擺多密、大物件在鏡頭邊緣長什麼樣子。
> **畫風基準**：地圖沿用現有的 `map_ashen_marches.jpeg`（手繪桌遊地圖風）；場景圖沿用 `docs/proposals/asset-prompts-mockups.md` 的寫實 3D 遊戲畫面風格，但**不畫 UI**，方便看擺放。

### 檔案存放位置對照表

| 圖 | 用途 | 視角 | 存放路徑 |
| --- | --- | --- | --- |
| **1-1. 手繪地圖（已完成）** | 搭場景的版面依據 | 正上方 90° 俯視 | `art_source/concept/maps/map_ashen_marches_map_v1.png`（現有的 `map_ashen_marches.jpeg` 就是 v1，重生才存 v2） |
| **場景 01～08** | 擺放參考 | 遊戲鏡頭 55° 斜俯視 | `art_source/concept/maps/ashen_scene_<編號>_<區域>_v1.png` |

> `art_source/concept/` 是新資料夾（和主城的 `art_source/concept/hub/` 同一層），請一併補進 `08-asset-pipeline.md` 第 7 節的目錄表。

### 方位與座標

- **畫面上方＝北（遊戲座標 −Z）**，右方＝東（+X）；地圖 180 × 180 m，原點在正中，出生點 (0, 0)。
- 1024 px 的地圖圖上，1 px ≈ 0.18 m；下表座標是從圖上量的概略值，搭場景時以實際擺放為準。

| 區域 | 圖上位置 | 概略座標（x, z，單位 m） | 擺什麼（第二部段落） |
| --- | --- | --- | --- |
| **外圍岩脊** | 四邊外緣一圈 | 邊緣往內約 10 m | 邊緣岩塊（F-0f）、針葉與闊葉枯樹（F-0a、F-0b）、倒木（F-0d） |
| **廢村與石井** | 左上 | x −79～−23、z −69～−4；石井約 (−55, −33) | 農舍殘牆 7 棟左右圍著石井（D-1、E-1）、尖木樁柵（D-2）、焦木樑堆（D-2） |
| **麥田** | 正上方 | x −37～+37、z −83～−32 | 枯麥（E-2，地面材質加草卡）、田邊木柵欄圍西、南、東三面（E-2） |
| **十字路口** | 正中略偏左上 | 路標約 (−7, −9) | 殘破路標（E-2）；三條車轍在此交會：往東北角、往西邊廢村、往西南大墓碑 |
| **兩棵枯松** | 正中略偏右 | 約 (+5, +1)、(+12, −2) | 針葉枯樹 ×2（F-0a），就在出生點旁 |
| **東側溪床與枯林** | 右半邊 | x +33～+86、z −80～+37 | 乾溪床由東北彎到東南，沿途小水窪（F-1）；針葉枯樹與枯白樺（F-0a、F-0c）、樹樁 |
| **墓地土丘** | 左下 | 丘 1：x −78～−36、z +5～+38；丘 2：x −43～−14、z +33～+72 | 兩座低土丘（地形起伏）、小墓碑 15～20 塊（E-3）、巨石（F-0e） |
| **大墓碑** | 左下角 | 約 (−62, +61) | 大墓碑（E-4），西南車轍的終點 |
| **灰泥池區** | 正下方偏右 | x −9～+65、z +22～+75 | 大小灰泥池約 10 個（F-1）、巨石（F-0e）、灰霧最常出現的地方 |

> **資料要跟著改**：`map_ashen_marches.json` 的 `layout.obstacles`（90 個）是隨機散布的圓柱和方塊、`hazards.puddles.circles`（12 個）散在全圖，和這張地圖對不上。照圖搭場景時，障礙物要改成照上表的實際擺放（枯木→圓柱、殘牆與墓碑與巨石→方塊），泥窪改成集中在灰泥池區和溪床。這步改的是遊戲資料，要做的話另外跟我說。

---

### 1-1. 手繪地圖（`map_ashen_marches_map_v1.png`）（已完成）

> **（已完成）** 現有的 `map_ashen_marches.jpeg` 就是定稿 v1。下面的 prompt 只在要重畫時用。

> 用途：現有的地圖圖要重生或出更高解析度時用；提示詞照現有圖寫，各區位置和上表一致。
> **附原圖重生時**，在提示詞最前面加一句：`Use the attached map image as the exact LAYOUT reference: keep every area, path and object in the same place, and repaint it more cleanly at higher detail.`

```text
Top-down game map illustration in a hand-painted fantasy battle-map style.
Square 1:1 image, highest resolution available. Orthographic 90-degree view from directly above, no perspective.
No text, no labels, no grid, no compass, no legend, no UI, no watermark, no people, no animals, no monsters.

Style: hand-painted digital gouache-and-ink look; thin dark brown-black ink outlines around every object; soft painterly brush texture inside shapes; muted, desaturated earthy grey palette; soft short shadows falling toward the lower right; subtle paper grain; clean shapes that read at a glance like a tabletop battle map.

Setting: a burnt northern borderland after a volcanic winter. The whole ground is pale ash-grey dusty earth with darker mottled patches, faint cracks and drifts of ash. Cold, washed-out daylight, no warm colors anywhere.

Layout (top of the image is north):
- Border: a continuous ring of dark rocky ridges along all four edges, with bare dead trees, broken stumps and fallen logs on and between the rocks; the corners are the darkest and densest.
- Upper left: an abandoned village of about seven ruined stone farmhouses, each drawn as a square outline of low broken fieldstone walls with a missing corner or a gap for a door, scattered charred beams inside, and short rows of sharpened burnt stakes beside them. In the middle of the houses, a round stone well with dark water inside and a broken wooden frame. Worn dirt paths run between the houses.
- Top center: a large dry wheat field of pale straw-colored, flattened and broken wheat, split into an upper wide plot and a lower plot, fenced on its left, bottom and right sides by a crooked split-rail wooden fence with a few broken sections.
- Cart tracks: double wheel ruts of pale packed dirt. One track comes in from the upper right corner and runs down to the left; one comes out of the village from the left; they meet a little above and left of the image center at a crossroads marked by a small leaning wooden signpost. From the crossroads one track continues down to the lower left corner.
- Center, just right of the crossroads: two tall bare dead pine trees standing alone in the open ash field.
- Right side: a dead forest of bare dark pines and pale dead birches covering the right third of the map. A dry winding stream bed of darker grey sand and pebbles curves from the upper right down through the forest to the lower right, with small dark blue-grey pools of water along it.
- Lower left: two low rounded grave mounds drawn with soft contour lines, scattered with about twenty small weathered gravestones and a few grey boulders around their edges.
- Lower left corner, at the end of the cart track: one large ornate gravestone with an arched carved top, standing on a stone base, much bigger than the others.
- Bottom center to lower right: a cluster of about ten large and small dark blue-grey pools of ash water, with wet dark mud rims, grey boulders between them, and thin white-grey wisps of fog drifting low across the pools.

Mood: cold, gloomy and desolate; muted ash-grey, charcoal and pale straw tones, blue-grey water. Keep every object clearly outlined and easy to read.
```

---

### 1-2. 場景圖共用風格段（每張都先貼）

> **用法**：Gemini 影像生成選 16:9；**每張先貼這段，再貼該場景的段落**（合成一則訊息）。同一個對話連續生，第二張起加一句 `Match the art style of the previous image exactly.`
> **只畫環境**：不畫主角、怪物、動物、經驗水晶、技能特效，只看各區的物件怎麼擺、比例多大。
> **物件位置**：每張都寫了鏡頭中心座標，畫面範圍約 38 m 寬、26 m 深（上方＝北）；物件位置照「方位與座標」表和 1-1 地圖量的。
> **可附圖**：在最前面加 `Use the attached map crop as the exact LAYOUT reference for this view: keep every object in the same place relative to the others, as seen from the game camera. Use the other attached images only to see what the objects look like. Render one realistic 3D scene, not a painted map.`，然後附 1-1 地圖**裁出該區**（裁切範圍見各場景）和該區用到的物件三視圖定稿。

```text
SCENE STYLE — environment reference screenshot of an original PC horde-survival action roguelite (not based on any existing game), showing an empty game level before any characters are placed.
World: Norse-mythology dark fantasy, fully 3D, realistic proportions and physically based materials (weathered and charred wood, rough fieldstone, wet mud, dry wheat, volcanic ash, dead trees).
Camera: fixed high-angle game camera looking down at 55 degrees with a narrow field of view (near-isometric). No horizon and no sky visible. The top of the image is north. The view covers an area of ground about 38 meters wide and 26 meters deep; an adult person would be about 1/12 of the screen height, so every object keeps its true real-world size.
The level is completely empty: no people, no hero, no monsters, no animals, no birds, no corpses, no glowing crystals or coins, no spell or skill effects, no fire, no warning circles.
Foreground bursting out of the screen: the objects closest to the camera, along the bottom and side edges of the frame, are tall and much larger than everything else; they are cut off by the image border and lean outward past the edge, their tops leaving the screen as if they are bursting out toward the viewer. They frame the scene but never cover the middle of the screen.
Readability first: clean shapes, the ground and every object clearly readable, the scene is never murky.
No HUD, no UI, no text, no labels, no minimap, no watermark.
Output: 16:9, 1920x1080 or larger.
```

### 場景 01　廢村與石井（`ashen_scene_01_village_v1.png`）

> 鏡頭中心：石井 (−53, −32)；範圍 x −72～−34、z −45～−19。地圖裁切：左上區，以石井為中心。
> 可附圖：1-1 地圖裁切、D-1 殘牆模組、D-2 尖木樁柵、E-1 石井。

```text
Location: the abandoned village in the north-west of the Ashen Marches, overcast cold noon, fine ash flakes falling, pale grey light with cold blue-grey shadows.
Object placement in this view (top of the image is north):
- Center: a round stone well about 4 meters across with dark water inside and a broken wooden frame lying across it, a few loose stones and dry grass around its base.
- Right of center, slightly above: a ruined fieldstone farmhouse about 8 meters across, drawn as two broken L-shaped wall pieces with an open corner, charred beams fallen inside; a short row of sharpened burnt stakes stands just below its lower right corner.
- Left edge, slightly above center: a short L-shaped fragment of low fieldstone wall, with a row of burnt stakes along its lower left side.
- Upper left corner: the lower walls of another square farmhouse ruin, partly cut off by the top and left edges.
- Top edge, center: the bottom wall of a third ruin and a row of stakes, cut off by the top edge.
- Lower left: a farmhouse ruin of broken wall pieces with a doorway gap, a charred beam lying across it.
- Paths: a worn pale dirt path comes in from the upper left corner and runs down to the well; a second path leaves the well toward the upper right; a double cart-wheel track starts at the well and runs out of the lower right corner toward the crossroads.
- Loose stones, scattered charred planks and patches of dark ash on the pale grey ground between the ruins.
Foreground (cut off by the frame): along the bottom edge, the top of a tall broken farmhouse wall with a charred beam sticking out, very close to the camera, rising past the bottom edge; at the right edge, the row of burnt sharpened stakes leaning outward, their tops leaving the screen.
Mood: grim, silent and abandoned, cold grey stone and ash.
```

### 場景 02　麥田圍籬（`ashen_scene_02_wheatfield_v1.png`）

> 鏡頭中心：麥田南緣的柵欄缺口 (0, −42)；範圍 x −19～+19、z −55～−29。地圖裁切：正上方，麥田下半塊和它南邊的空地。
> 可附圖：1-1 地圖裁切、E-2 路標柵欄枯麥、F-0e 巨石。

```text
Location: the southern edge of the dry wheat field in the north of the Ashen Marches, overcast afternoon, wind bending the wheat, ash drifting across.
Object placement in this view (top of the image is north):
- Upper half: a large plot of pale, dry, broken wheat about waist high, with flattened patches and a few burnt black patches, filling the whole width of the frame.
- Across the middle: the field's southern fence, a crooked split-rail wooden fence forming a very shallow V. Its left half runs from the left edge slightly down to the center; its right half runs from the center slightly up toward the right edge. In the exact center there is an open gap about 7 meters wide with no fence, where the wheat meets the bare ground.
- Left edge: the fence turns at a corner post and runs up and out of the top left of the frame along the field's west side.
- Lower half: open bare pale ash-grey ground, trampled, with a faint lighter trail leading down from the fence gap.
- Lower right: a double cart-wheel track of pale packed dirt crossing the lower right corner, heading up and out of the right edge; beside it, a grey boulder about 1.5 meters across and a dead branch lying on the ground.
- A few broken rails lying in the dust below the fence.
Foreground (cut off by the frame): at the lower right corner, the grey boulder very close to the camera, much larger, cut off by the bottom and right edges; at the left edge, the fence's corner post and rails leaning outward, their tops leaving the screen.
Mood: dry, windy and empty; pale straw and ash grey.
```

### 場景 03　十字路口與出生點（`ashen_scene_03_crossroads_v1.png`）

> 鏡頭中心：路標 (−7, −9)；範圍 x −26～+12、z −22～+4。地圖裁切：正中，路標和兩棵枯松。這張也是出生點，最常看到的畫面。
> 可附圖：1-1 地圖裁切、E-2 殘破路標、F-0a 針葉枯樹。

```text
Location: the crossroads in the middle of the Ashen Marches, cold grey morning, light ash falling.
Object placement in this view (top of the image is north):
- Center: a small leaning wooden signpost about 2 meters tall with two broken arrow boards.
- Three double cart-wheel tracks of pale packed dirt meet at the signpost: one comes in from the left edge, upper half (from the village to the west); one leaves toward the upper right corner (to the dead forest in the north-east); one leaves toward the bottom edge, left of center (to the graveyard in the south-west). The tracks curve gently, not straight.
- Right edge, slightly below center: two tall bare dead pine trees, about 12 meters tall, standing alone about 6 meters apart, their long shadows falling across the ground.
- Everything else is open pale ash-grey earth with darker mottled patches, faint cracks, a few low stones and dry grass tufts.
Foreground (cut off by the frame): at the right edge, the trunk of the nearer dead pine very close to the camera, much thicker, leaning out past the right edge with its top out of the screen.
Mood: open, quiet and exposed; cold grey light.
```

### 場景 04　東側溪床枯林（`ashen_scene_04_streamwood_v1.png`）

> 鏡頭中心：(+60, 0)；範圍 x +41～+79、z −13～+13。地圖裁切：右側中段，溪床和枯林。
> 可附圖：1-1 地圖裁切、F-0a／F-0c 枯樹、F-0d 倒木、F-1 泥窪貼花。

```text
Location: the dead forest along the dry stream bed in the east of the Ashen Marches, gloomy late afternoon, cold mist between the trees.
Object placement in this view (top of the image is north):
- Two shallow branches of a dry stream bed of dark grey sand and pebbles run from the top edge to the bottom edge, about 15 meters apart, curving gently; they come closer together toward the bottom.
- Small dark blue-grey pools of water lie in the stream beds: one in each branch in the upper half, and one more in the left branch near the bottom.
- Between the two branches and on both banks, small groups of bare dark dead pines and pale dead birches with broken branches, a stump and a few loose stones; the ground between the trees is open.
- Right edge: a low rocky gully of dark broken stone running from top to bottom, with two fallen dead trees lying across it.
- Lower left: a small group of three dead pines and one pale birch on a slight rise.
Foreground (cut off by the frame): at the lower left, the dead pines and the pale birch very close to the camera, leaning outward with their tops out of the screen; along the right edge, the rocky gully and a fallen trunk, cut off by the edge.
Mood: cold and closed-in, bone-white birch against dark pines, blue-grey water.
```

### 場景 05　墓地土丘與大墓碑（`ashen_scene_05_barrows_v1.png`）

> 鏡頭中心：(−48, +48)；範圍 x −67～−29、z +35～+61。地圖裁切：左下區，兩座土丘之間和大墓碑。
> 可附圖：1-1 地圖裁切、E-3 小墓碑、E-4 大墓碑、F-0e 巨石。

```text
Location: the grave mounds in the south-west of the Ashen Marches, dim dusk, a dull amber glow low in the ash-filled air.
Object placement in this view (top of the image is north):
- Upper left corner: the lower slope of a low rounded mound of bare dead earth, with two small weathered gravestones on it, cut off by the top and left edges.
- Right half: a second long low mound running from the top of the frame down to the lower right, covered with about ten small weathered gravestones, some tilted, and a big grey boulder on its left slope.
- A double cart-wheel track of pale packed dirt runs diagonally from the upper right corner down to the lower left, passing between the two mounds.
- On the open ground left of the track, two single small gravestones and a few loose stones.
- Lower left, at the end of the cart track: one large ornate gravestone about 2.5 meters tall with an arched carved top, standing on a two-step stone base, much bigger than all the others.
- Lower right: a pile of three grey boulders at the foot of the second mound.
Foreground (cut off by the frame): at the lower left, the large ornate gravestone very close to the camera, leaning out past the bottom and left edges with its top out of the screen; at the lower right, the boulder pile cut off by the frame.
Mood: eerie, silent and solemn, grey stone and dead earth.
```

### 場景 06　灰泥池與灰霧（`ashen_scene_06_ashpools_v1.png`）

> 鏡頭中心：(+40, +55)；範圍 x +21～+59、z +42～+68。地圖裁切：正下方偏右，灰泥池群。
> 可附圖：1-1 地圖裁切、F-1 泥窪貼花、F-0e 巨石。

```text
Location: the ash-mud pools in the south of the Ashen Marches, cold dusk, low grey fog drifting across the ground.
Object placement in this view (top of the image is north):
- Center, slightly above: a big grey boulder about 2 meters across sitting on open mud ground, with two small stones beside it.
- Upper left corner: the edge of a large irregular pool of dark blue-grey ash water, cut off by the frame.
- Upper right of center: a medium irregular pool, and to its right, near the right edge, another medium pool with a few stones on its rim.
- Lower right: a medium irregular pool.
- Bottom edge, left of center: a large irregular pool, cut off by the bottom edge.
- A few small round puddles and scattered stones between the pools; every pool has a thin skin of floating pale ash and a wet dark mud rim.
- Thin white-grey wisps of fog drift low across the pools from left to right.
Foreground (cut off by the frame): along the bottom edge, the wet dark mud rim of the large pool very close to the camera, with a big wet boulder on it, cut off by the frame; at the right edge, a leaning dead tree trunk leaving the screen.
Mood: cold, wet and uneasy, blue-grey water and grey fog.
```

### 場景 07　古代火盆（`ashen_scene_07_brazier_v1.png`）

> 鏡頭中心：(−25, −18)，廢村和十字路口之間的空地；範圍 x −44～−6、z −31～−5。火盆每局刷 6 座，位置不固定，這張只示範其中一處，畫的是還沒點燃的樣子。
> 可附圖：1-1 地圖裁切、古代石火盆（未點燃版，`shared_events_loot.md` EV-1）。

```text
Location: the open ash field between the village and the crossroads in the Ashen Marches, dark gloomy day with the sun reduced to a dim disc hidden by ash.
Object placement in this view (top of the image is north):
- Center: an ancient stone brazier, a great round granite fire bowl about 1.8 meters across on an octagonal stepped pedestal with carved runes, cold and unlit, with old grey ash in the bowl.
- Upper left corner: the lower walls of a ruined fieldstone farmhouse and a short row of burnt sharpened stakes, cut off by the top and left edges.
- Top edge, right of center: the south-west corner of the wheat field fence, a corner post with split rails, and the edge of the pale dry wheat beyond it, cut off by the top edge.
- A double cart-wheel track of pale packed dirt comes in from the upper left and curves down past the brazier toward the lower right.
- Lower right corner: the small leaning wooden signpost of the crossroads, where the track leaves the frame.
- Low broken stones, a charred stump and dry grass tufts scattered on the open ash-grey ground.
Foreground (cut off by the frame): at the lower left, a charred stump and a fallen fence rail very close to the camera, much larger, cut off by the bottom and left edges.
Mood: quiet and expectant; cold grey world with the cold stone brazier at the center.
```

### 場景 08　東北林道入口（`ashen_scene_08_forestpath_v1.png`）

> 鏡頭中心：(+38, −48)；範圍 x +19～+57、z −61～−35。地圖裁切：右上區，麥田東緣和車轍進枯林的地方。
> 災主隨機出現在角色周邊，沒有固定場地，所以這張不畫災主戰，改畫地圖上還沒有場景圖的東北林道入口。
> 可附圖：1-1 地圖裁切、E-2 路標柵欄枯麥、F-0a 針葉枯樹、F-0e 巨石。

```text
Location: where the cart track enters the dead forest in the north-east of the Ashen Marches, overcast cold afternoon, thin mist among the trees.
Object placement in this view (top of the image is north):
- Left edge, upper half: the east side of the dry wheat field, pale broken wheat behind a crooked split-rail fence running from the top edge down to a corner post at the left edge; a short section of the field's south fence runs from that corner out of the left edge.
- A double cart-wheel track of pale packed dirt comes in from the lower left corner and curves up to the right, ending where it enters the forest at the upper right.
- Top half, center to right: a dense stand of bare dark dead pines, about 10 to 14 meters tall, some leaning, with fallen branches on the ground; one lone dead pine stands just right of the fence.
- Lower right: an old tree stump and a grey boulder on open ash-grey ground.
- Scattered dead branches and dry grass tufts along the track.
Foreground (cut off by the frame): at the lower right corner, the grey boulder very close to the camera, cut off by the bottom and right edges; at the left edge, the fence corner post leaning outward, its top leaving the screen.
Mood: cold, quiet and gloomy; pale straw and ash grey against dark trunks.
```

---

## 第二部　物件

> 依據：`story.md` 第四章地圖 1 的場景物件清單與第五章 A、A2、`10-agy-props-addendum.md` 第 11 節、`05-art-direction.md` 第 4 節、`data/world/maps/map_ashen_marches.json`（以 main 為準），畫風對照 `map_ashen_marches.jpeg`。

### 做法總覽

| 類別 | 做法 | 參照 |
| --- | --- | --- |
| **事件物件、戰術機關、可破壞物、廢墟、村落、墓地** | **AGY** 在 Blender 建高細節源檔 → 專案腳本降面、烘焙 ORM（`10-agy-props-addendum.md`） | 本檔三視圖、`spec_packet.json`（尺寸、`bottom_center`、正面朝 −Y、`variants`） |
| **枯木、倒木、樹樁、巨石、岩塊** | 先找 **Poly Haven、ambientCG 的 CC0**（`05-art-direction.md` 第 4 節規定的來源）；找不到合用的，才用本檔的參考圖交 AGY | 本檔三視圖（也當挑選 CC0 的外觀標準） |
| **火山灰泥窪** | 地面貼花（Decal）＋水面 Shader，不做模型；位置照 `hazards.puddles.circles` | 本檔 F-1 俯視貼圖 |
| **灰霧、麥田地面、焦土丘、溪床** | 霧用 Shader；麥田與溪床用地面材質（ambientCG）加草卡；土丘用地形起伏 | 地圖圖 |
| **火焰、煙、火星、氣體** | 一律引擎做（粒子、Shader），模型只做炭火或裂縫的發光部件（`mat_crystal_emissive`） | — |

- **生成時都上傳 `map_ashen_marches.jpeg` 當氛圍與配色參考**，提示詞已寫明物件本身要寫實、不畫地圖。
- **有多種狀態的物件**（古代火盆、戰術機關）：只生（或只做）完整狀態，其他狀態由 AGY 用同一個模型改，不另生對照圖。
- **事件物件**（古代石火盆等）和掉落物每張主線圖共用，提示詞在 `shared_events_loot.md`，本檔不重複。

### 碰撞對照（`layout.obstacles`）

| 障礙物 | 數量級 | 擺什麼 |
| --- | --- | --- |
| 圓柱，半徑 0.7～1.5 m、高 4～7 m | 多數 | 枯木（碰撞是樹幹加根部，樹冠不擋） |
| 方塊，約 1.5～3.2 × 1.3～2.5 m、高 1.1～2.2 m | 少數 | 殘牆塊、碎石堆、大墓碑、巨石 |

### 物件對照表

| 段 | 名稱 | ID【提案】 | `category` | 預算（面／貼圖） | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| B-1 | 硫磺燃氣裂口（三態） | `prop_sulfur_vent` | `interactable` | 3k～6k／1K | `art_source/ref3d/prop/prop_sulfur_vent_sheet_v1.png`、`_states_v1.png` |
| B-2 | 廢棄火藥桶（三態） | `prop_powder_keg` | `interactable` | 3k～6k／1K | `art_source/ref3d/prop/prop_powder_keg_sheet_v1.png`、`_states_v1.png` |
| C-1 | 焦黑補給木箱、裂開的軍糧桶 | `prop_charred_crate`、`prop_ration_barrel` | `breakable` | 各 1k～2k／512 | `art_source/ref3d/prop/prop_ashen_breakables_sheet_v1.png` |
| D-1 | 農舍殘牆模組（直段、轉角、斷口、碎石堆） | `kit_farm_ruin_*` | `support` | 每件 1k～3k／1K 或 Tile | `art_source/ref3d/prop/kit_farm_ruin_sheet_v1.png` |
| D-2 | 燒焦尖木樁柵、焦木樑堆 | `prop_burnt_palisade`、`prop_charred_beams` | `support` | 每件 1k～3k／1K | `art_source/ref3d/prop/prop_burnt_palisade_sheet_v1.png` |
| E-1 | 石井 | `prop_stone_well` | `support` | 3k～6k／1K | `art_source/ref3d/prop/prop_stone_well_sheet_v1.png` |
| E-2 | 殘破路標、田邊木柵欄、枯麥叢 | `prop_broken_signpost`、`prop_field_fence`、`prop_dead_wheat` | `support` | 每件 0.5k～2k／512 | `art_source/ref3d/prop/prop_ashen_village_sheet_v1.png` |
| E-3 | 小墓碑 ×3 款 | `prop_gravestone_a～c` | `support` | 每款 0.5k～1.5k／512 | `art_source/ref3d/prop/prop_gravestone_sheet_v1.png` |
| E-4 | 大墓碑、符文立石 | `prop_grave_monument`、`prop_rune_stone` | `support` | 各 2k～4k／1K | `art_source/ref3d/prop/prop_grave_monument_sheet_v1.png` |
| F-0 | 枯木（針葉、闊葉、白樺） | `env_dead_pine`、`env_dead_oak`、`env_dead_birch` | CC0 優先 | 各 3k～6k／1K | `art_source/ref3d/env/env_dead_<種類>_sheet_v1.png` |
| F-0 | 倒木、樹樁 | `env_fallen_log`、`env_tree_stump` | CC0 優先 | 各 1k～2k／512 | `art_source/ref3d/env/env_log_stump_sheet_v1.png` |
| F-0 | 巨石 ×3 款、邊緣岩塊 | `env_boulder_a～c`、`env_edge_rock` | CC0 優先 | 各 1k～3k／1K | `art_source/ref3d/env/env_boulder_sheet_v1.png`、`env_edge_rock_sheet_v1.png` |
| F-1 | 火山灰泥窪貼花 | `decal_ash_puddle` | 貼圖 | 2K | `art_source/ref3d/env/decal_ash_puddle_v1.png` |
| 下載庫 | 火藥桶、木箱可先拿木桶 20、木箱 10 改焦黑貼圖 | — | — | — | — |

> ID 都是【提案】，定案後請登記到 `02-naming.md`。`env_` 是新前綴（場景環境物），和 `prop_` 分開方便換 CC0 來源。

---

### A. 事件物件（已搬到共用檔）

> 古代石火盆、火冠、插地號角、智慧泉碑、金袋侏儒傳送門，以及金袋侏儒、神罰代行者這些事件怪，每張主線圖都一樣，提示詞都在 `shared_events_loot.md` 第一、二章，這裡不重複。

### B. 戰術機關（三種狀態：`intact`、`armed`、`spent`）

#### B-1. 硫磺燃氣裂口（`prop_sulfur_vent`） 【Blender＋參考圖】

> 可重生（40 秒）、觸發半徑 4 m。只生完整版三視圖，另外兩態由模型改。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, cracked volcanic rock, yellow sulfur crust and ash PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.

Subject: Sulfur Gas Vent, a low cracked mound in the scorched ground where volcanic gas builds up.
Design details:
- A rough, low mound about 3 meters across and 0.8 meters tall, made of broken dark volcanic rock plates pushed up from the ground.
- A jagged crack runs across its top, crusted with bright yellow and pale green sulfur deposits and white mineral rims.
- Smaller sulfur-stained cracks spread out from the center; a few loose black rocks lie around the base.
- It must clearly read as dangerous and about to burst, even when calm.
- No snow, no people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

**B-1b. 三態【改樣本：B-1】**：不生圖。AGY 用 B-1 完整版的模型改出 `armed`、`spent` 兩態：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

- INTACT: the base model as it is.
- ARMED (about to explode): the mound is bulging and split wider, bright orange-yellow light glowing from inside every crack, the sulfur crust cracking off in plates.
- SPENT (after the explosion): the top is blown open into a shallow blackened crater with scorched rims, broken rock plates scattered around, only a faint dull red glow deep inside.
- No flames, no smoke, no gas clouds (effects are added later in the engine).
```

#### B-2. 廢棄火藥桶（`prop_powder_keg`） 【改樣本：下載庫 20】

> **做法**：不生圖。用下載庫 20 木桶降面，照下面英文改成火藥桶（三道黑鐵箍、紅色警告符文、引信、腰繩、底下破木棧板）。第二章的爆破火藥桶群（map02 B-1）再從這個改。

> 一次性、觸發半徑 3.8 m，可連鎖引爆。碰撞約 0.6 m，模型不要太大。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, dark oak, black iron and tarred rope PBR materials, matte surfaces, original design.

Subject: Abandoned Powder Keg, an old war keg of black powder left behind in a burnt field.
Design details:
- A squat, heavy oak barrel about 0.9 meters tall and 0.75 meters across, with three thick black iron hoops.
- A large crude warning rune painted in faded red on its side, and a short tarred fuse sticking out of a wooden plug on top.
- Charred patches on the staves, one hoop slightly loose, a coil of rope tied around its middle.
- It stands on a small broken wooden pallet; a little spilled black powder lies on the pallet.
- No snow, no people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

**B-2b. 三態【改樣本：B-2】**：不生圖。AGY 用 B-2 完整版的模型改出 `armed`、`spent` 兩態：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

- INTACT: the base model as it is.
- ARMED (about to explode): the staves bulge outward and split between the hoops, bright orange-red light shining out through every gap, the fuse end glowing.
- SPENT (after the explosion): only the scorched broken pallet remains, with a ring of shattered blackened staves and twisted iron hoops lying around it on the ground.
- No flames, no smoke, no sparks (effects are added later in the engine).
```

---

### C. 可破壞物（一擊即碎，碰撞約 0.4 m）

#### C-1. 焦黑補給木箱、裂開的軍糧桶 【素材庫：下載庫 10、20】

> **做法**：不生圖，碎裂由粒子做，只交完整模型。
> - **焦黑補給木箱** `prop_charred_crate` ← 下載庫 10 補給木箱：降到 1k～2k 面、縮到約 0.7 m，一角燒黑裂開、側面加褪色補給記號，裂縫卡幾枚銀幣。
> - **裂開的軍糧桶** `prop_ration_barrel` ← 下載庫 20 木桶：縮到約 0.75 m、兩道鐵箍，一片桶板裂開露出乾穀和硬麵包，蓋子用繩綁。

---

### D. 農舍廢墟

#### D-1. 農舍殘牆模組（`kit_farm_ruin_*`） 【Blender＋參考圖】

> 這組也是第二章侏儒石屋殘牆（map02 G-1）的樣本，第二章只換石材和門口造型，不另生圖。

> 對應方塊障礙物；Blender 拼成圖上半塌的房屋輪廓。石材可改用 ambientCG 可平鋪材質。

```text
Reference sheet for 3D modeling. Four separate modular pieces of a ruined stone farmhouse side by side on the same sheet, from left to right: a straight wall segment, an outer corner piece, a broken wall end, and a rubble pile. Each object shown three times (FRONT, SIDE, BACK), upright, same scale for all views, same ground line, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.

Objects:
- Straight wall segment: 4 meters long, 0.6 meters thick, dry-stacked rough pale grey fieldstones with dark mortar gaps; the top edge is broken and uneven, from 0.8 meters up to 2 meters high.
- Outer corner piece: two short wall arms meeting at a right angle, each 2 meters long, the corner standing higher (about 2.2 meters) with a charred wooden lintel stub sticking out.
- Broken wall end: a wall end crumbling down in steps, loose stones fallen at its foot.
- Rubble pile: a low heap of fallen fieldstones and a few charred beam ends, about 2.5 × 2 meters and 1.5 meters tall.
- Soot stains above wall gaps, ash dust settled in the cracks; no moss, no snow.
```

#### D-2. 燒焦尖木樁柵、焦木樑堆 【素材庫：下載庫 44＋Blender】

> **做法**：不生圖。
> - **燒焦尖木樁柵** `prop_burnt_palisade` ← 下載庫 44 灰燼柵欄：換焦黑貼圖，幾根樁折短、兩根往外斜。
> - **焦木樑堆** `prop_charred_beams`：Blender 直接建，給 AGY 下面這段。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces.
Charred Beams Pile: three or four thick squared roof beams, burnt black and cracked into charcoal patterns, fallen across each other in a heap about 3 meters long and 0.8 meters tall. Chunky solid shapes; no fire, no smoke.
```

---

### E. 村落擺設與墓地

#### E-1. 石井（`prop_stone_well`） 【素材庫：下載庫 49】

> **做法**：不生圖。用下載庫 49 營地石井，降面後換成灰燼邊疆的淡灰風化石材、井口邊積灰，木頭部分換焦黑；碰撞照地圖的井。

#### E-2. 殘破路標、田邊木柵欄、枯麥叢 【素材庫：下載庫 29＋Blender】

> **做法**：不生圖。**殘破路標** ← 下載庫 29 木路標：斜一點、只留一塊箭頭板、另一塊折斷，底下加小石堆。**田邊木柵欄**、**枯麥叢**由 AGY 照下面英文直接建。

> 路標放在交叉路口；柵欄段可重複接成麥田圍籬；枯麥叢做成實心草叢，地面的大片麥田用材質加草卡。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Field Fence Segment: a 2.5-meter rough split-rail fence section with two upright posts and two horizontal rails, weathered grey wood, one rail cracked and sagging; about 1.1 meters tall, ends cut so segments can be joined.
- Dead Wheat Clump: a dense clump of dry, pale straw-colored wheat about 1 meter across and 0.9 meters tall, stalks bent and broken, a few drooping heads; sculpted as solid thick bundles, NO thin single stalks.
```

#### E-3. 小墓碑 ×3 款 【素材庫：下載庫 37＋改樣本】

> **做法**：不生圖。
> - **A 款** ← 下載庫 37 灰燼墓碑：降到 0.5k～1.5k 面、淡灰石、刻紋積灰。
> - **B 款** ← A 款改：頂部斜斷、一道裂縫穿過符文。
> - **C 款** ← A 款改：拉窄、頂部改尖、往一側傾斜、下半埋進小土堆。

#### E-4. 大墓碑、符文立石 【Blender＋參考圖（大墓碑）／素材庫 08（符文立石）】

> 大墓碑對應方塊障礙物（圖左下的那座），只生大墓碑。**符文立石** `prop_rune_stone` 用下載庫 08 灰燼符文石，降面即可，不生圖。

```text
Reference sheet for 3D modeling. One single object, a large grave monument, shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.

Subject:
- Large Grave Monument: a tall headstone about 2 meters high on a broad two-step stone base about 2.6 × 1.8 meters; its top is an arch with a carved round knot emblem, a deep recessed panel below carved with long lines of worn runes; one base corner cracked and sunk.
- Weathered pale grey stone, dark rain streaks, ash dust in the carvings; no moss, no snow.
```

---

### F. 枯木、石頭與地面（CC0 優先） 【素材庫：CC0 優先】

#### F-0. 先找 CC0 的搜尋詞

| 物件 | Poly Haven／ambientCG 搜尋詞 | 選用標準 |
| --- | --- | --- |
| 枯木 | `dead tree`、`dead pine`、`burnt tree`、`birch` | 無葉、枝幹粗，3k～6k 面內；顏色可在 Godot 調暗、加焦黑 |
| 倒木、樹樁 | `log`、`tree stump`、`fallen tree` | 能貼地擺、不浮空 |
| 巨石、岩塊 | `rock`、`boulder`、`cliff rock` | 灰色系、稜角分明 |

找不到合用的再用下面的參考圖交 AGY；這幾張也可當挑選時的外觀標準。

#### F-0a. 針葉枯樹（`env_dead_pine`） 【CC0，找不到才用備案圖】

> 存至：`art_source/ref3d/env/env_dead_pine_sheet_v1.png`。

```text
Reference sheet for 3D modeling. One single tree shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, charred wood and bark PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.
Subject: Dead Pine, a tall dead conifer killed by fire, standing in a burnt wasteland.
Design details:
- About 7 meters tall, a straight dark trunk about 0.5 meters thick at the base with a flared base and a few thick exposed roots.
- Short, broken, downward-drooping dead branches in uneven tiers, all needles gone, the top snapped off at an angle.
- Bark charred black on the lower half and scorched dark grey-brown above.
- Chunky branches only, NO thin twigs; no leaves, no needles.
- No snow, no smoke, no fire.
```

#### F-0b. 闊葉枯樹（`env_dead_oak`） 【CC0，找不到才用備案圖】

> 存至：`art_source/ref3d/env/env_dead_oak_sheet_v1.png`。

```text
Reference sheet for 3D modeling. One single tree shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, charred wood and bark PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.
Subject: Dead Broadleaf Tree, a gnarled dead tree with twisted reaching branches, killed by ash and fire.
Design details:
- About 6 meters tall, a thick twisted trunk about 0.7 meters across at the base with wide spreading roots.
- Four or five thick crooked main branches twisting upward and outward, ending in broken stubs.
- Dark grey-black bark with deep cracks, one side burnt hollow.
- Chunky branches only, NO thin twigs; no leaves.
- No snow, no smoke, no fire.
```

#### F-0c. 枯白樺（`env_dead_birch`） 【CC0，找不到才用備案圖】

> 存至：`art_source/ref3d/env/env_dead_birch_sheet_v1.png`。

```text
Reference sheet for 3D modeling. One single tree shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, charred wood and bark PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.
Subject: Dead Birch, a slender dead birch tree with pale bark among the burnt trees.
Design details:
- About 6 meters tall, a slim trunk about 0.3 meters thick, slightly curved.
- Pale white-grey bark with black horizontal marks, peeling in places, scorched black near the ground.
- A few thick short upward branches, the top broken off.
- Chunky branches only, NO thin twigs; no leaves.
- No snow, no smoke, no fire.
```

#### F-0d. 倒木、樹樁 【素材庫：CC0＋下載庫 27，備案圖】

> **樹樁**先用下載庫 27 焦黑樹樁；**倒木**找 CC0。都不合用才生下面這張。

> 存至：`art_source/ref3d/env/env_log_stump_sheet_v1.png`。

```text
Reference sheet for 3D modeling. Two separate objects side by side on the same sheet: on the left a fallen log, on the right a tree stump. Each object shown three times (FRONT, SIDE, BACK), upright, same scale for all views, same ground line, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.

Objects:
- Fallen Log: a dead tree trunk about 4 meters long and 0.5 meters thick lying on the ground, a broken root ball at one end and a snapped jagged end at the other, two short broken branch stubs, bark charred and peeling.
- Tree Stump: a thick stump about 0.8 meters across and 0.6 meters tall, cut rough and partly burnt, roots gripping the ground.
- Chunky shapes, no thin twigs; no snow.
```

#### F-0e. 巨石 ×3 款 【CC0，找不到才用備案圖】

> 存至：`art_source/ref3d/env/env_boulder_sheet_v1.png`。

```text
Reference sheet for 3D modeling. Three separate boulders side by side on the same sheet. Each object shown three times (FRONT, SIDE, BACK), upright, same scale for all views, same ground line, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.

Objects:
- Boulder A: a large rounded grey boulder about 2.2 meters long and 1.4 meters tall.
- Boulder B: a flat-topped angular slab boulder about 2 × 1.6 meters and 1 meter tall, cracked through.
- Boulder C: a small cluster of three rough rocks, the biggest about 1 meter tall.
- Dark grey granite with pale ash dust settled on the top faces; no moss, no snow.
```

#### F-0f. 邊緣岩塊 【CC0，找不到才用備案圖】

> 存至：`art_source/ref3d/env/env_edge_rock_sheet_v1.png`。沿地圖邊界排成圖上的岩脊，可重複接續。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, dark layered rock PBR materials, matte surfaces, original design.

Use the attached hand-painted map image ONLY as the mood and color reference (ash-grey dusty ground, charred black wood, pale weathered grey stone, dry pale wheat, cold washed-out light). Keep the object fully realistic, not painted. Do NOT draw the map.

Subject: Edge Rock Ridge Segment, a section of low rocky ridge that borders the wasteland.
Design details:
- About 8 meters long, 3 meters deep and 2.5 meters tall, made of dark grey layered rock plates tilted at an angle, broken into steps along the top.
- Both short ends are cut so segments can be joined into a long ridge.
- Loose fallen rocks at the foot, pale ash dust settled on the upward faces; no moss, no snow, no plants.
```

#### F-1. 火山灰泥窪貼花（`decal_ash_puddle`） 【2D 貼圖】

> 存至：`art_source/ref3d/env/decal_ash_puddle_v1.png`。正方形俯視貼圖，做成地面 Decal；水面反光與霧由 Shader 做。顏色接近資料裡的 `2b3540`。

```text
Top-down texture for a game ground decal. Square 1:1 image, highest resolution available. Orthographic 90-degree view from directly above, no perspective, flat even lighting, no shadows, no text, no watermark.

Subject: A shallow puddle of volcanic ash mud in a burnt wasteland.
Design details:
- An irregular rounded puddle filling most of the image, dark blue-grey ash water in the middle with a thin floating skin of pale grey ash.
- Around the water, a wide ring of wet dark grey mud with cracked edges, footprints of animal paws, and a few small half-sunk stones.
- The outer edge fades smoothly into dry pale ash-grey dusty ground, so the decal blends into the terrain.
- No objects, no plants, no reflections of sky.
```

---

## 第三部　怪物 【Tripo（武器件走 Blender＋參考圖）】

> **來源**：專案的 `art_source/prompts/monsters/map01_ashen_marches.md`（`phase07-scene` 分支，2026-12-06），提示詞原文照搬，另外改了兩處：ID 與檔名換成 main 的 `data/world/maps/map_ashen_marches.json`、`monster.md` 用的 ID（原檔還是 12-05 換名單前的 ID），對照表加上 `monster.md` 的骨架欄。

> **2026-12-11 照 main 的 `monster.md` 改過的（標題有註明）**：
>
> | 怪物 | 原本專案提示詞 | 改成（`monster.md`） |
> | --- | --- | --- |
> | 焦木行者 | 人形樹精，沒寫身高 | `SK_GIANT`，高 3.0 m、極寬壯，肩背燒焦枯枝像巨型火炬架 |
> | 灰泥爬行者 | 無腳的蛞蝓狀泥怪 | `SK_CRAWL`，扁平油亮的八足泥棲大爬蟲，高 0.7 m、長 1.5 m，腹部鼓脹 |
> | 焚村戰鬼 | 高 2.4 m，空手 | 高 3.8 m，肩插炭紅骨刺；補 3.5 m 燃焰巨戰斧（7-1） |
> | 灰霧獵殺者 | 麋鹿頭骨面具、黑曜石爪 | 高 3.4 m，破灰斗篷、慘白骨面具；補 2 m 鋸齒彎刀（8-1） |
> | 火山灰巨像 | 高 3.0 m 的玄武岩符文哨兵 | 高 5.2 m，黑曜岩與流動熔灰，胸口裂開熔爐核心 |
> | 餘燼縱火祭司 | 青銅半面具、高兜帽，站在地上 | 高 3.5 m、懸浮，燃燒的鹿角骨冠、焦紅長袍；補枯骨長杖（10-1） |
> | 焦土領主・厄斯克 | 高 3.2 m，角冠頭盔，2.2 m 巨劍 | 高 5.2 m，熔鐵王冠、裂焰黑甲，6.0 m 焦黑熔岩大劍 |
>
> 灰燼屍鬼、焦骨獵犬、餘燼投擲者、焦翅渡鴉和 `monster.md` 大致相符，維持專案原文。

> **（已完成）第一章 11 隻怪的模型都已經做好**（`phase07-scene` 分支，2026-12-06～12-08；專案裡用的是美術 ID，遊戲用 main 的 ID）：
>
> | 怪物 | 遊戲 ID（本檔） | 專案模型 ID | 完成 | 和本檔 prompt 的關係 |
> | --- | --- | --- | --- | --- |
> | 灰燼屍鬼 | `mob_draugr` | `mob_draugr` | 12-06 | 相同 |
> | 焦骨獵犬 | `mob_cinder_hound` | `mob_charred_hound` | 12-07 | 相同 |
> | 餘燼投擲者 | `mob_ember_thrower` | `mob_ember_hurler` | 12-07 | 相同 |
> | 焦木行者 | `mob_charwood_walker` | `mob_charred_walker` | 12-07 | 照舊稿做，本檔是新版 |
> | 灰泥爬行者 | `mob_mud_crawler` | `mob_ash_crawler` | 12-07 | 照舊稿做（無腳泥怪），本檔是八足新版 |
> | 焦翅渡鴉 | `mob_raven` | `mob_scorched_raven` | 12-07 | 相同 |
> | 焚村戰鬼 | `mini_pyre_ravager` | `mini_pyre_raider` | 12-07 | 照舊稿做（空手），本檔是新版 |
> | 灰霧獵殺者 | `mini_fog_stalker` | `mini_ashmist_stalker` | 12-08 | 照舊稿做，本檔是新版 |
> | 火山灰巨像 | `mini_ash_colossus` | `mini_ash_colossus` | 12-08 | 高度已同新版 5.2 m |
> | 餘燼縱火祭司 | `mini_ember_priest` | `mini_cinder_priest` | 12-08 | 照舊稿做，本檔是新版 |
> | 焦土領主・厄斯克 | `boss_esk` | `boss_scorch_lord_askr` | 12-08 | 高度已同新版 5.2 m，三件（含巨劍）都做了 |
>
> 頭目的另掛武器 7-1 巨斧、8-1 彎刀、10-1 長杖**還沒做**（專案的頭目配方裡沒有武器件）。標「本檔是新版」的，**使用者 2026-12-12 決定沿用已做的模型，不重做**；本檔的新版 prompt 留著備查。

> **世界觀與視覺基準（對齊 `story.md` 與 `05-art-direction.md`）**：
> - **事件背景**：公元 536 年無夏之年原型＋神火焚界儀式；太陽熄滅三載，漫天火山灰與黑霧掩埋北境農舍與麥田。
> - **風格與色調**：奇幻寫實北歐冷調（Realistic dark-fantasy Norse setting）；真實厚重材質（鍛鐵、鏽蝕鎖甲、燒焦古木、燻黑獸骨、火山灰泥、乾涸灰皮膚），以**冷灰炭黑基底搭配暗橘餘燼或幽藍冷眼**建立 55° 俯視鏡頭（50 px/m）下的高辨識剪影。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。
> - **通用三視圖規則**：對稱怪物採 1 張 16:9 三視圖（`FRONT / LEFT SIDE / BACK`）；不對稱頭目採兩張 2 視角圖；複雜災主採**分部件生成再組裝**（借鏡角色管線）。

---

### 怪物檔案存放位置對照表

| 類別 | 怪物名稱（`story.md`） | ID（main） | 體型分流 | 骨架（`monster.md`） | 預算（面／貼圖） | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- | --- |
| 小怪 1（已完成） | **灰燼屍鬼** | `mob_draugr` | `humanoid`（VAT） | `SK_HUM_L` | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_draugr_sheet_v1.jpg` *(已有現成圖)* |
| 小怪 2（已完成） | **焦骨獵犬** | `mob_cinder_hound` | `quadruped_arachnid`（VAT） | `SK_QUAD` | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_cinder_hound_sheet_v1.png` |
| 小怪 3（已完成） | **餘燼投擲者** | `mob_ember_thrower` | `humanoid`（VAT） | `SK_HUM_C` | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_ember_thrower_sheet_v1.png` |
| 小怪 4（已完成） | **焦木行者** | `mob_charwood_walker` | `humanoid`（VAT，巨型） | `SK_GIANT` | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_charwood_walker_sheet_v1.png` |
| 小怪 5（已完成） | **灰泥爬行者** | `mob_mud_crawler` | `quadruped_arachnid`（VAT，八足） | `SK_CRAWL` | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_mud_crawler_sheet_v1.png` |
| 小怪 6（已完成） | **焦翅渡鴉** | `mob_raven` | `winged`（VAT） | `SK_FLY` | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_raven_sheet_v1.png` |
| 頭目 1（已完成） | **焚村戰鬼** | `mini_pyre_ravager` | `boss`（`humanoid` 骨架） | `SK_HUM_H` | 25k～40k／2K | `art_source/ref3d/boss/mini_pyre_ravager_sheet_v1.png`、`_axe_sheet_v1.png` |
| 頭目 2（已完成） | **灰霧獵殺者** | `mini_fog_stalker` | `boss`（迅捷掠食者骨架） | `SK_HUM_L` | 25k～40k／2K | `art_source/ref3d/boss/mini_fog_stalker_sheet_v1.png`、`_blade_sheet_v1.png` |
| 頭目 3（已完成） | **火山灰巨像** | `mini_ash_colossus` | `boss`（巨像剛體骨架） | `SK_GIANT` | 25k～40k／2K | `art_source/ref3d/boss/mini_ash_colossus_sheet_v1.png` |
| 頭目 4（已完成） | **餘燼縱火祭司** | `mini_ember_priest` | `boss`（`humanoid` 骨架） | `SK_HUM_C` | 25k～40k／2K | `art_source/ref3d/boss/mini_ember_priest_sheet_v1.png`、`_staff_sheet_v1.png` |
| 災主 1（已完成） | **焦土領主・厄斯克** | `boss_esk` | `boss` + `is_multipart_boss`（**分件組裝**） | `SK_GIANT` | 30k～45k／2K | `art_source/ref3d/boss/boss_esk_<part>_sheet_v1.png` |

---

### 一、小怪（6 隻｜一般怪 MultiMesh + VAT，一體成形生成）

#### 1. 灰燼屍鬼（`mob_draugr`）— 現已有 `mob_draugr_sheet_v1.jpg` 【Tripo】（已完成）

> **（已完成）** 模型 `mob_draugr`（試作怪，2026-12-06 完成，VAT 管線 v2.1）。參考圖 `mob_draugr_sheet_v1.jpg`。下面的 prompt 只在要重畫時用。

> 已有合格三視圖 `art_source/ref3d/mob/mob_draugr_sheet_v1.jpg`；僅在需要重新繪製更強火山灰燼燒灼感時才使用以下升級版 Prompt。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Ashen Draugr, an undead ancient Nordic foot soldier revived amid volcanic ash winter. Monolithic one-piece character mesh in a clean A-pose, empty hands with fingers separated, feet shoulder-width apart and flat on the ground.
Design details:
- Lean desiccated ash-grey skin dusted with pale volcanic soot, sunken cheeks, cracked jaw, faint cold pale-blue glowing eyes (high contrast from 55-degree top-down camera).
- Solid sculpted clumps of sparse greyish hair (NO thin wispy flyaway strands).
- Weathered rusted iron pauldrons with hammered rivets, tattered dark-brown Norse wool tunic layered with corroded iron chainmail patches, thick worn leather belt, charcoal-grey trousers, leather-wrapped Nordic boots.
- Subtle pale ash powder settled across shoulders and upper back for strong silhouette separation against dark volcanic ground.
- No handheld weapons, no cape, no dangling thin chains.
```

---

#### 2. 焦骨獵犬（`mob_cinder_hound`）— 四足 `quadruped_arachnid` 【Tripo】（已完成）

> **（已完成）** 模型 `mob_charred_hound`（2026-12-07 完成，四足自動綁骨）。專案裡用美術 ID `mob_charred_hound`，遊戲 ID 是 `mob_cinder_hound`。

> 存至：`art_source/ref3d/mob/mob_cinder_hound_sheet_v1.png`（四足清楚分開立姿，方便 Tripo `quadruped` 綁骨與 `video2rig` 首幀）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.

Subject: Charred Bone Hound, a feral scorched wolf-hound corrupted by volcanic embers in a sunless Nordic wasteland. Neutral standing four-legged pose with all four legs straight, well-separated, and paws planted flat on the ground (clear gap between front/back and left/right legs for clean 3D rigging).
Design details:
- Gaunt muscular wolf-like build with blackened singed hide stretched over exposed weathered pale-ash ribs, spine ridges, and skull-like snout plates.
- Solid sculpted scorched mane clumps along the neck and shoulders (NO wispy fur strands).
- Faint dull-orange glowing ember cracks visible inside the ribcage seam and eyes for crisp 55-degree top-down readability.
- Thick curved dark-iron collar shard fused around the neck, rugged claws, tapered bony tail held straight back and clear of the hind legs.
- No fire particles, no smoke trails, no floating fragments.
```

---

#### 3. 餘燼投擲者（`mob_ember_thrower`）— 人形遠程 `humanoid` 【Tripo】（已完成）

> **（已完成）** 模型 `mob_ember_hurler`（2026-12-07 完成）。專案美術 ID `mob_ember_hurler`，遊戲 ID `mob_ember_thrower`。

> 存至：`art_source/ref3d/mob/mob_ember_thrower_sheet_v1.png`（A-Pose 空手，投擲火石由投射物系統產生）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Ember Hurler, a scorched Nordic skirmisher cursed by divine-fire ash. Monolithic one-piece humanoid in clean A-pose, empty hands with separated fingers, flat boots on ground.
Design details:
- Wiry hunched-shoulder silhouette wearing a heat-cracked dark leather cowl-hood fused cleanly over the head (NO floating cloth tails), leaving a soot-darkened face with two glowing ember-orange eyes.
- Heavy scorched rawhide apron and heat-blistered forearm bracers wrapped in charred hemp cordage.
- A solid sculpted wicker-and-iron back basket strapped tightly to the upper back filled with glowing orange-red volcanic cinder stones (distinctive top-down silhouette contrasting against melee draugr).
- Dark ash-stained Nordic trousers and rugged iron-toed boots.
- No loose floating ribbons, no handheld weapon, no fire particles.
```

---

#### 4. 焦木行者（`mob_charwood_walker`）— 巨型人形 `SK_GIANT`（2026-12-11 照 `monster.md` 改） 【Tripo】（已完成）

> **（已完成）** 模型 `mob_charred_walker`（2026-12-07 完成，人形 VAT，放大 1.95 倍）。這隻是照專案 12-06 的舊提示詞做的；這段是 12-11 照 `monster.md` 改的新版，要照新版重做才生。

> 存至：`art_source/ref3d/mob/mob_charwood_walker_sheet_v1.png`。高 3.0 m、極寬壯；A-Pose 空手，拳頭要大（舉拳砸地的招式）。枝幹全部做粗，避免細枝。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, charred wood and glowing ember PBR materials, matte surfaces, original design.

Subject: Charwood Walker, a 3-meter-tall, extremely broad and heavy giant made from a burning ancient tree trunk, walking through a volcanic ash wasteland. Clean bipedal A-pose with the huge arms clearly separated from the body, massive fists, thick stump-like legs planted flat on the ground.
Design details:
- The torso is one enormous hollowed old tree trunk, wider than it is tall at the shoulders, covered in deep charcoal-black bark split by long glowing dull-red ember cracks, the cracks brightest in the chest.
- A small head sunk low between the shoulders, just a knot of bark with two glowing ember eye-holes.
- From the shoulders and upper back rise a crown of thick burnt dead branches spreading upward like a giant torch rack, each branch thick and broken off short (thick solid wood volumes, NO thin twigs, NO leaves).
- Very long, thick arms of twisted root-wood ending in huge knotted fists; short thick legs of split stump-wood with roots gripping the ground.
- Pale ash dust on the top of the shoulders and branches so the silhouette reads from a 55-degree overhead camera.
- No fire, no smoke, no floating embers.
```

---

#### 5. 灰泥爬行者（`mob_mud_crawler`）— 八足伏地爬行 `SK_CRAWL`（2026-12-11 照 `monster.md` 改） 【Tripo】（已完成）

> **（已完成）** 模型 `mob_ash_crawler`（2026-12-07 完成）。這隻照舊提示詞做成無腳泥怪（`floating_slime`），和這段 12-11 的八足爬蟲新版不同；要照新版重做才生。

> 存至：`art_source/ref3d/mob/mob_mud_crawler_sheet_v1.png`。高 0.7 m、長 1.5 m；八隻腳清楚分開、貼地站，方便綁骨。死亡時腹部炸開是特效，模型做鼓脹的腹部即可。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, wet volcanic mud, glossy chitin and ash PBR materials, matte surfaces, original design.

Subject: Mud Crawler, a flat, glossy, many-legged reptile-like creature that lives in volcanic ash mud. About 0.7 meters tall and 1.5 meters long. Neutral standing pose low to the ground, with all eight short legs spread wide to the sides, clearly separated from each other and from the body, feet planted flat.
Design details:
- A wide, flat, oily body like a cross between a giant salamander and a centipede, with a broad blunt head, small deep-set amber eyes and a wide lipless mouth.
- Its back is a row of overlapping dark shell plates thickly coated with bubbling black volcanic mud, the mud sculpted as solid lumps and blisters (NO thin drips).
- A swollen, heavy, pale grey-brown belly bulging out at the sides, tight and stretched as if full of thick mud slurry, with a few cracks in the skin.
- Eight short, strong, paddle-like legs with wide webbed feet for paddling through puddles; a short thick tail.
- Glossy wet look on the mud and skin, pale dry ash crust on the edges of the back plates.
- No floating droplets, no splashes, no smoke.
```

---

#### 6. 焦翅渡鴉（`mob_raven`）— 飛禽 `winged` 【Tripo】（已完成）

> **（已完成）** 模型 `mob_scorched_raven`（2026-12-07 完成，飛禽 VAT）。專案美術 ID `mob_scorched_raven`，遊戲 ID `mob_raven`。

> 存至：`art_source/ref3d/mob/mob_raven_sheet_v1.png`（雙翼平展與身體分離，方便 Tripo `bird` 綁骨與免費飛行動畫）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.

Subject: Scorched-Wing Raven, a large omen crow mutated by volcanic ash and divine embers. Neutral horizontal mid-flight pose with both wings spread wide and straight to the sides, tail fanned flat behind, and talons tucked cleanly beneath the body (clear separation for 3D bird rigging).
Design details:
- Thick sculpted overlapping layered feather plates (solid geometric feather volumes, NO paper-thin single feathers or wispy barbs).
- Soot-black and dark slate-grey plumage with pale ash-grey dust along the leading wing edges and singed glowing ember-orange tips along the outer primary feathers (crisp top-down silhouette).
- Hooked weathered bone-grey beak, fierce glowing amber-orange eyes, weathered dark-iron leg bands.
- No loose floating feathers, no fire sparks, no stand or perch.
```

---

### 二、頭目（4 隻｜獨立 `BossView` `Skeleton3D`，25k～40k 面、2K 單圖集）

#### 7. 焚村戰鬼（`mini_pyre_ravager`）— 重裝人形頭目 `SK_HUM_H`（2026-12-11 照 `monster.md` 改） 【Tripo】（已完成）

> **（已完成）** 模型 `mini_pyre_raider`（2026-12-07 完成，頭目骨架管線）。照舊提示詞做、空手，沒有另做巨斧；這段是 12-11 新版，要照新版重做才生。7-1 巨斧還沒做。

> 存至：`art_source/ref3d/boss/mini_pyre_ravager_sheet_v1.png`。高 3.8 m、魁梧重裝；A-Pose 空手，3.5 m 燃焰巨戰斧另做（7-1），掛 `socket_hand_r`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Subject: Pyre Ravager, a towering 3.8-meter undead Norse warlord who burned villages during the volcanic twilight, massively broad and heavily armored. Clean A-pose, empty hands with separated fingers, flat heavy boots on ground.
Design details:
- Massive broad-shouldered physique in a full suit of burning scorched-iron Viking war armor; an ancient cracked iron-and-bronze spangenhelm with a heavy noseguard, fierce glowing amber-red eyes in the dark beneath it.
- Thick, curved, charcoal-red bone spikes driven up through both huge layered iron shoulder guards, each spike solid and blunt-tipped, glowing ember red at the base where it pierces the iron.
- Charred wolf-pelt collar (solid sculpted fur mass), battered lamellar chestplate with glowing hot ember cracks in every iron seam.
- Thick leather war-belt hung with smoked iron trophies (solidly attached, no thin chains), split lamellar tassets over heavy chainmail skirt panels, heavy iron greaves.
- Pale volcanic ash on the helm and shoulder guards for strong 55-degree top-down readability.
- No handheld axe, no flowing cape, no fire particles.
```

##### 7-1. 燃焰巨戰斧（`mini_pyre_ravager_axe_sheet_v1.png`） 【Blender＋參考圖】

> 武器是分開的硬物，交 AGY 在 Blender 建（Tripo 做不好直線刃口），再掛到頭目的手部插槽。

> 存至：`art_source/ref3d/boss/mini_pyre_ravager_axe_sheet_v1.png`。全長 3.5 m，原點在握把中央，掛 `socket_hand_r`；火焰用粒子。

```text
Reference sheet for 3D modeling. One single two-handed weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation, same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Axe head pointing straight UP, butt of the haft pointing straight DOWN.

Subject: Pyre Greataxe, a brutal 3.5-meter two-handed Norse war-axe.
Design details:
- A huge crescent-shaped single-bit axe head of heat-cracked dark iron, about 1.1 meters tall along the edge, with glowing molten-orange cracks running through the blade and a heavy back spike.
- Long thick haft of charred black wood bound with iron rings and wrapped in leather at two grip zones (clear straight cylindrical grips for clean hand placement).
- A heavy iron butt-cap and a few riveted bone plates along the upper haft.
- Thick sturdy edges (no razor-thin geometry); no fire, no smoke, no hands holding it.
```

---

#### 8. 灰霧獵殺者（`mini_fog_stalker`）— 修長人形頭目 `SK_HUM_L`（2026-12-11 照 `monster.md` 改） 【Tripo】（已完成）

> **（已完成）** 模型 `mini_ashmist_stalker`（2026-12-08 完成）。照舊提示詞做；這段是 12-11 新版，要照新版重做才生。8-1 彎刀還沒做。

> 存至：`art_source/ref3d/boss/mini_fog_stalker_sheet_v1.png`。高 3.4 m、極度修長；A-Pose 空手，2 m 鋸齒彎刀另做一把（8-1），左右手共用、反握。斗篷做成實心分片，飄動用骨架。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered cloth, bone and leather PBR materials, matte surfaces, original design.

Subject: Fog Stalker, an extremely tall, thin and eerie 3.4-meter hunter that moves inside rolling volcanic ash fog. Clean neutral A-pose with very long thin arms held out at 45 degrees, long fingers clearly separated, long legs planted flat on the ground.
Design details:
- A gaunt, unnaturally elongated body, much taller and thinner than a man, wrapped in a long, tattered, ash-grey hooded cloak that hangs to the shins in several thick separate panels with ragged torn edges (solid sculpted cloth, split front, back and side panels, NO thin floating strands).
- A smooth, deathly pale bone mask covering the whole face under the hood, with two narrow eye slits glowing cold pale cyan and no mouth.
- Under the cloak, dark grey wrapped leather bands over a sinewy body, bone plates strapped to the forearms and shins.
- Strong contrast between the pale mask and dark grey cloak so it reads instantly from 55 degrees above.
- No weapons in hand, no fog effects, no floating wisps.
```

##### 8-1. 鋸齒彎刀（`mini_fog_stalker_blade_sheet_v1.png`） 【Blender＋參考圖】

> 存至：`art_source/ref3d/boss/mini_fog_stalker_blade_sheet_v1.png`。全長 2 m，只做一把，另一手鏡像；原點在握把中央，反握掛 `socket_hand_r`、`socket_hand_l`。

```text
Reference sheet for 3D modeling. One single weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation, same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Blade tip pointing straight UP, pommel pointing straight DOWN.

Subject: Fog Stalker Sabre, a long 2-meter curved serrated blade.
Design details:
- A long, narrow, gently curved single-edged blade of dull dark-grey iron, about 1.6 meters long, with a row of large hooked saw-teeth along the back edge and a sharp curved tip.
- A short bone-plate guard and a 0.4-meter grip wrapped in grey leather strips (clear straight cylindrical grip), ending in a carved bone pommel.
- Pale ash dust in the teeth and a few dark stains along the edge.
- Thick sturdy edges and teeth (no razor-thin geometry); no hands holding it.
```

---

#### 9. 火山灰巨像（`mini_ash_colossus`）— 巨像頭目 `SK_GIANT`（2026-12-11 照 `monster.md` 改） 【Tripo】（已完成）

> **（已完成）** 模型 `mini_ash_colossus`（2026-12-08 完成，5.2 m，直立長臂巨像綁骨）。高度已和這段新版一致，外觀是否要照新版重做由你決定。

> 存至：`art_source/ref3d/boss/mini_ash_colossus_sheet_v1.png`。高 5.2 m、壓迫感巨岩體；胸口的熔爐核心要大，招式是從胸口掏熔渣。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, obsidian, cooled lava rock and glowing magma PBR materials, matte surfaces, original design.

Subject: Ash Colossus, a 5.2-meter giant golem built from black obsidian and slowly flowing molten ash. Massive bipedal A-pose with huge blocky arms well separated from the torso and pillar-like legs planted flat on the ground.
Design details:
- A body of huge jagged slabs of glossy black obsidian and dull grey cooled lava rock, held together by thick bands of slowly flowing molten ash that glow deep orange in the joints.
- The chest is split wide open down the middle into a huge glowing lava furnace core, the obsidian edges of the opening curling outward like broken rock ribs, the core bright orange-yellow and deep inside the body.
- A small, low, featureless rock head with a single glowing horizontal slit, sunk between enormous sloped shoulders.
- Huge rough stone hands with thick blunt fingers big enough to scoop from the chest; heavy pale grey ash piled on the top of the shoulders and back.
- Completely solid connected geometry (NO floating rocks, NO lava drips, NO smoke).
```

---

#### 10. 餘燼縱火祭司（`mini_ember_priest`）— 懸浮施法頭目 `SK_HUM_C`（2026-12-11 照 `monster.md` 改） 【Tripo】（已完成）

> **（已完成）** 模型 `mini_cinder_priest`（2026-12-08 完成，3.8 m，長袍權重穩定）。照舊提示詞做；這段是 12-11 新版，要照新版重做才生。10-1 長杖還沒做。

> 存至：`art_source/ref3d/boss/mini_ember_priest_sheet_v1.png`。高 3.5 m、懸浮高挑；鹿角骨冠的火焰用粒子，模型只做發光的冠緣。枯骨長杖另做（10-1），掛 `socket_hand_r`。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, charred bone, scorched red cloth and bronze PBR materials, matte surfaces, original design.

Subject: Ember Priest, a tall 3.5-meter fanatic cult priest who leads the burning rites of the ash wasteland, floating a little above the ground. Clean A-pose with the arms held out to the sides, empty hands with long separated fingers; the body hovers with the long robe hanging straight down and the hem ending just above the ground line, bare blackened feet pointing down below it.
Design details:
- A huge crown of branching elk antlers made of blackened bone rising high above the head, the antler tips charred and glowing ember orange (the flames will be added later), bound to the head with a bronze circlet.
- A gaunt, ash-grey face with burning orange eyes and dark soot marks under them.
- A long, heavy, scorched dark-red robe with burnt black ragged edges, split into thick front, back and side panels (solid sculpted cloth), over it a bronze collar and a sash hung with small iron censers.
- Glowing ember-orange rune marks stitched down the front of the robe.
- No staff in hand, no flames, no smoke.
```

##### 10-1. 枯骨長杖（`mini_ember_priest_staff_sheet_v1.png`） 【Blender＋參考圖】

> 存至：`art_source/ref3d/boss/mini_ember_priest_staff_sheet_v1.png`。約 3 m；頂端的旋繞火球是特效，模型只做托住火球的骨籠。

```text
Reference sheet for 3D modeling. One single staff shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation, same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Head of the staff pointing straight UP, foot pointing straight DOWN.

Subject: Withered Bone Staff, a 3-meter ritual staff.
Design details:
- A long shaft made of fused, blackened long bones joined end to end with bronze rings, slightly crooked.
- At the top, an open cage of curved bone ribs and antler tines forming a round cradle about 0.5 meters wide, empty in the middle (a burning fireball will float there), the inner tips glowing ember orange.
- A wrapped grip of dark red cloth strips at hand height (clear straight cylindrical grip), and a heavy bronze foot cap for striking the ground.
- Thick sturdy bones (no thin needles); no fire, no smoke, no hands holding it.
```

---

### 三、第一章災主（1 隻｜複雜災主採「分部件生成再組裝」`is_multipart_boss`）

#### 11. 焦土領主・厄斯克（`boss_esk`）— 災主 `SK_GIANT`（2026-12-11 照 `monster.md` 改） 【Tripo 分件，大劍走 Blender】（已完成）

> **（已完成）** 模型 `boss_scorch_lord_askr`（2026-12-08 完成，5.2 m 分件災主：主軀體＋角冠＋巨劍三件）。高度已和新版一致；王冠、黑甲和 6.0 m 大劍的新設計是否重做由你決定。

> **災主背景**：盤踞於灰燼邊疆盡頭、守護第 1 頁【盧恩殘頁】與【裂紋號角拓片】的焦土惡魔領主。`monster.md`：高 5.2 m（近玩家 3 倍高），頭戴熔鐵王冠、披裂焰黑甲，拖持 6.0 m 焦黑熔岩大劍，劍尖拖地刮出火花。
> **分部件組裝**：3 個部件各自生成三視圖 → Blender 對齊 → 綁到同一骨架：
> 1. **主軀體與裂焰黑甲**（`art_source/ref3d/boss/boss_esk_body_sheet_v1.png`）
> 2. **熔鐵王冠與巨型肩甲**（`art_source/ref3d/boss/boss_esk_crown_pauldrons_sheet_v1.png`，上傳主軀體圖當比例參考）
> 3. **焦黑熔岩大劍**（`art_source/ref3d/boss/boss_esk_weapon_sheet_v1.png`，掛 `socket_hand_r`）

##### 部件 11-A：主軀體與裂焰黑甲（`boss_esk_body_sheet_v1.png`） 【Tripo】（已完成）

> **（已完成）** 已做成 `boss_scorch_lord_askr` 主軀體（舊稿「主軀體與基礎王鎧」）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, high-detail weathered PBR materials, matte surfaces, original design.

Subject: Esk, Lord of the Scorched Earth (base body and core armor, WITHOUT crown, WITHOUT oversized pauldrons and WITHOUT weapon; those are separate pieces). A colossal 5.2-meter demon warlord, about three times the height of a man, in clean A-pose, empty armored hands with separated fingers, heavy armored feet flat on the ground.
Design details:
- A huge, heavy, hunched-forward demonic body with a thick neck and a horned, charred demon head with glowing molten eyes and a jaw of jagged black teeth.
- Full black plate armor split by many jagged cracks that glow molten orange-red from inside, as if fire is bursting through the armor; the largest cracks across the chest and stomach.
- Smooth close-fitting dark iron shoulder bases (ready for the separate pauldrons), heavy gauntlets with spiked knuckles.
- Layered black iron tassets over a charred chainmail skirt, thick armored legs with clawed iron feet, pale volcanic ash dust on the upward surfaces.
- Solid, thick geometry throughout; NO cape, NO fire, NO weapon, NO crown.
```

##### 部件 11-B：熔鐵王冠與巨型肩甲（`boss_esk_crown_pauldrons_sheet_v1.png`） 【Tripo】（已完成）

> **（已完成）** 已做成 `boss_scorch_lord_askr_crown`（舊稿「焦鐵角冠與巨型神火肩甲」）。

> 生成時上傳 `boss_esk_body_sheet_v1.png` 當比例對齊依據。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Use the attached base-body image ONLY as the exact scale and position reference. Do NOT draw the body, head or armor underneath; draw ONLY the separate crown and the paired shoulder pauldrons floating in their exact wearing positions on an invisible giant.

Design details:
- Crown: a heavy crown of half-molten iron that sits around the demon's horns, its tall jagged points sagging and dripping as if melting, the metal glowing orange-red where it is hottest and cooling to black at the edges (drips sculpted as solid short lumps, NO thin strands). Open in the middle for the head.
- Paired pauldrons: enormous layered black iron shoulder plates split by glowing molten cracks, each with three thick blunt jagged ridges rising from the top, pale ash dust along the upper ridges, and a thick iron collar-guard framing the neck.
- Solid, thick sculpted metal suitable for clean 3D reconstruction; NO thin spikes, NO chains, NO flame particles.
```

##### 部件 11-C：焦黑熔岩大劍（`boss_esk_weapon_sheet_v1.png`） 【Blender＋參考圖】（已完成）

> **（已完成）** 已做成災主的巨劍件（`weapon` greatsword，掛右手；舊稿「焦土裂界巨劍」，Tripo 做）。新版 6.0 m 熔岩大劍要另做時，照這段走 Blender＋參考圖。

> 存至：`art_source/ref3d/boss/boss_esk_weapon_sheet_v1.png`。全長 6.0 m（比持有者還高），原點在握把中央，掛 `socket_hand_r`；劍尖拖地的火花用粒子。

```text
Reference sheet for 3D modeling. One single weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation, same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
Blade tip pointing straight UP, pommel pointing straight DOWN.

Subject: Scorched Lava Greatsword, a colossal 6-meter two-handed sword for a giant demon lord.
Design details:
- A huge, wide, heavy straight blade of scorched black stone-like iron about 4.8 meters long, rough and chipped along both edges, its surface cracked into plates with glowing molten-orange lava showing in every crack; the tip blunt, worn and blackened from being dragged on the ground.
- A massive crossguard of black iron shaped like two jagged lava-rock wings, a long leather-and-iron wrapped two-handed grip (clear straight cylindrical grip), and a heavy rough black rock pommel with a glowing crack.
- Thick sturdy edges (no razor-thin geometry); no fire, no smoke, no sparks, no hands holding it.
```
