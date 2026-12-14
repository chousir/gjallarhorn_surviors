# 第二章《尼達維勒深淵（`map_nidavellir_deeps`）》地圖、場景、物件與怪物參考圖 Prompt 總表

- **第一部　地圖與場景**：手繪地圖 1 張（已定稿：`map_nidavellir_deeps_map_v1`，搭場景的版面依據）、55° 遊戲畫面參考圖 8 張（美術擺放參考）。
- **第二部　物件**：事件物件、戰術機關、可破壞物、地形與岩壁、熔爐高台、軌道調度場、礦工村、地面。
- **第三部　怪物**：小怪 6（礦工含鶴嘴鋤）、頭目 4（含武器與分件）、災主 1（分 3 件）。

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

> **用途**：1-1 的地圖是搭場景的版面依據；場景 01～08 是 55° 遊戲畫面，給美術看各區怎麼擺、擺多密、大物件在鏡頭邊緣長什麼樣子。
> **畫風基準**：地圖和灰燼邊疆的地圖同一種寫實手繪地圖風，換成陰冷的地底色調；場景圖沿用 `docs/proposals/asset-prompts-mockups.md` 的寫實 3D 遊戲畫面風格，但**不畫 UI**。
> **光照**（`lighting`：`AMBIENCE_UNDERGROUND`）：背景近黑（`050608`），全圖一層冷灰藍的地底霧氣；主要光源是礦燈的琥珀色（`ffb26a`，高 2.2 m、照亮半徑 11 m）和主角身上的暖光（`ffe2b8`，半徑 9 m）；熔岩、噴發口和鍛爐是暗橘的局部光，水晶是冷藍紫的局部光。

### 檔案存放位置對照表

| 圖 | 用途 | 視角 | 存放路徑 |
| --- | --- | --- | --- |
| **1-1. 手繪地圖（已完成）** | 搭場景的版面依據；生場景和物件時上傳 | 正上方俯視 | `art_source/concept/maps/map_nidavellir_deeps_map_v1.png`（您生成的定稿在專案資料夾 `gjallarhorn/map_refs/map_nidavellir_deeps_map_v1.jpeg`） |
| **場景 01～08** | 擺放參考 | 遊戲鏡頭 55° 斜俯視 | `art_source/concept/maps/deeps_scene_<編號>_<區域>_v1.png` |

> `art_source/concept/` 是新資料夾（和主城的 `art_source/concept/hub/` 同一層），請一併補進 `08-asset-pipeline.md` 第 7 節的目錄表。
> 舊的版面示意圖 `map_nidavellir_deeps_layout.png` 是照舊格子版面畫的，已不再使用。

### 方位與座標

- **畫面上方＝北（遊戲座標 −Z）**，右方＝東（+X）；地圖和灰燼邊疆一樣 **180 × 180 m**，原點在正中（高台頂）。
- 座標是我從定稿地圖量的概略值（地圖 1 px 約 0.09 m），搭場景時以地圖為準。

| 區域 | 概略座標（x, z，單位 m） | 有什麼（第二部段落） |
| --- | --- | --- |
| **中央・熔爐高台頂** | x −25～+25、z −25～+25，高出地面約 8 m | 巨型鍛爐 (+11, −11)（E-1），爐口朝西南；符文砧台 (−1, +2)（E-2），工匠殘影站在砧台旁 (+1, −3)（E-5）；鑲金爐渣堆 3 堆：(−14, −11)、(−14, +13)、(+11, +13)（E-3）；零星木箱、木桶（C-1） |
| **高台四座大石階** | 正北 x −6～+6、z −46～−25；正南 x −6～+6、z +25～+46；正西 x −46～−25、z −6～+6；正東 x +25～+46、z −6～+6 | 高台石階（D-3），寬約 12 m、長約 21 m，兩側有石砌護牆；怪物可從四面一起湧上高台 |
| **高台斷崖** | 四座石階之間的四個斜角，從 ±25 m 降到 ±46 m | 斷崖模組（D-2），層狀岩、深陰影；四個斜角都有熔岩從崖頂裂縫往下流（E-4），西南、東南兩角在崖腳積成熔岩池 (−29, +29)、(+29, +29) |
| **四條主幹道** | 從四座石階往北、南、西、東直通到地圖邊緣，寬約 10 m | 土石路面（H-1 地面材質＋H-4 車轍貼花）；路口放礦燈（G-3） |
| **環狀道路** | 繞高台一圈，離中心約 55～60 m；另有幾條彎路連到各區與牆邊 | 同上；車轍較淺 |
| **西北・水晶礦區** | x −90～−5、z −90～−5 | 藍紫水晶叢約 15 處（A-2）、岩漿噴發口約 10 個（B-2）、起伏地形與岩塊（D-4）；西北角沿岩壁有一條凹進去的暗色岩溝，水晶最密；岩壁邊有坑道木框（D-5） |
| **東北・軌道調度場** | x +5～+90、z −90～−5 | 鐵軌（F-1）：一條從北邊進場、往東彎，4～5 條平行軌接到東北、東側岩壁的車擋；轉車台 (+22, −56)（F-3）；裝卸吊車 2 座 (+25, −68)、(+20, −45)（F-4）；一列 5 輛滿載礦車沿高台東北崖邊的彎軌停放 (+22, −43)～(+40, −18)（F-2）；散落木箱、枕木堆、翻倒礦車 |
| **西南・礦工村** | x −90～−5、z +5～+90 | 無頂的侏儒石屋殘牆約 12 間（G-1）、倒塌木棚約 4 座（G-2）、火藥桶群約 8 組（B-1）、碎石與木料 |
| **東南・熔岩窪地** | x +5～+90、z +5～+90 | 不規則熔岩池約 9 處（H-3），大小不一、邊緣有暗色岩塊、冒薄煙；岩壁邊有坑道木框（D-5）；東路旁有木箱與木桶 |
| **外圍岩壁** | 邊緣 5～12 m | 岩壁模組（D-1）、坑道木框（D-5）、坑道口（D-6） |

### 玩法設定（搭場景與生場景圖時照這個）

- **災主不在固定場地**：隨機出現在角色周邊，哪一區都可能。
- **幽靈礦車、落石、岩漿噴發口不傷害怪物**，只對玩家有威脅；場景圖不要畫怪物被它們打飛。
- **火藥桶群爆炸可以一次清掉一大群怪**。
- **東南熔岩池**：踩上去會緩速並受到傷害。
- **四座石階都很寬**，避免怪物只能排成一條；倖存者遊戲的怪量要多，整張圖保留大片空地。

> **和資料不一致的地方**：`map_nidavellir_deeps.json` 現在是 144 × 144 m、中央平地、九宮格鐵軌，和這張定稿完全不同。要照定稿重做：地圖尺寸改 180 × 180 m、`tiles` 重畫、高台需要高度與坡道（現在的格子只有平面碰撞）、熔岩池要做成緩速加傷害的區域、幽靈礦車改走調度場的軌道。改資料時另外跟我說。

---

### 1-1. 手繪地圖（`map_nidavellir_deeps_map_v1.png`，已定稿）（已完成）

> 您已用這段生成定稿（專案資料夾 `gjallarhorn/map_refs/map_nidavellir_deeps_map_v1.jpeg`），提示詞留存備查。生成時附灰燼邊疆地圖 `map_ashen_marches.jpeg` 當畫風與比例參考。

```text
Top-down game map illustration for a dark fantasy survivors game, matching the attached reference map exactly in rendering style, realism, color treatment and object scale.
Use the attached image as the STYLE and SCALE reference: same realistic hand-painted battle-map look, same muted desaturated palette, same gritty texture, same thin dark outlines, same small object sizes relative to the map. Do NOT copy its content (no farmland, no graveyard, no ruined houses, no trees, no water).
Square 1:1 image, highest resolution available. Seen from directly above with a very slight tilt so cliff faces show a little of their walls.
No text, no labels, no symbols, no icons, no patterns, no glowing runes, no grid, no legend, no UI, no watermark, no people, no monsters. Keep the whole map clean and natural.

Scale (very important): the map is a huge 180 x 180 meter area. A person would be only about 1/100 of the map width. Every object must be small and true to that scale: a powder keg or a magma vent is a tiny dot-sized detail, an ore cart is small, a dwarf stone house is only a little larger than the stone houses in the reference. Do not enlarge any object for emphasis.

Mood and color: cold, gloomy and oppressive. A cold grey-blue underground haze over the whole map, damp dark grey basalt floor with coal dust, cracks and gravel, low contrast like the reference. Only small, controlled warm accents: dull orange lava, faint amber pools under sparse mine lamps, faint cold blue-violet crystal glow.

Layout (top of the image is north):
- CENTER, the Forge Plateau: a raised mesa of layered dark rock in the middle, about a quarter of the map's width, its flat top clearly higher than the floor. Sheer jagged cliffs with rock strata and deep shadows ring it. Four wide stone ramps, one in the middle of each side (north, east, south, west). Everywhere else along the cliff edge, thin streams of dull orange lava trickle down the cliff faces into small irregular lava puddles at the cliff base. On top, all small and to scale: an abandoned dwarven forge with a round chimney in the middle, a small rune anvil in front of it, a few small slag heaps, and a faint translucent ghost of a dwarf smith, no bigger than a person, beside the anvil.
- FOUR MAIN ROADS: from each ramp a wide, worn dirt-and-gravel road runs straight out toward the north, east, south and west edges of the map, clearly wider than the road in the reference, like main highways through the mine.
- NORTH and NORTH-EAST, the Rail Yard: plain realistic iron rails on dark wooden sleepers, several parallel tracks with simple switches, a small rail turntable, two small loading cranes and a few small ore carts, some tipped over. Tracks also curve around the base of the plateau and into tunnel mouths in the outer walls. Draw the rails plainly, with no decoration, markings or patterns.
- NORTH-WEST and WEST, the Crystal Fields: gently uneven ground with low ridges, wide open passages between many obstacles: small clusters of blue-violet crystals, scattered rock outcrops and boulders, and about eight small cracked magma vent cones with faint orange cracks spread around.
- SOUTH-WEST and SOUTH, Miners' Hollow: small dwarf stone houses carved into the rock and the outer wall, small collapsed timber sheds and tool huts, scattered timber and rubble, and about ten small groups of black-powder kegs placed around the streets and open spaces.
- EAST and SOUTH-EAST, the Lava Flats: gently uneven ground with many irregular lava pools of different sizes, shaped exactly like the irregular puddle clusters in the reference: blobby uneven outlines, small pools scattered between bigger ones, dark rocks around their edges, thin drifting smoke instead of mist. The lava is dull orange with dark crusted edges, not bright.
- SCATTERED EVERYWHERE, small and to scale: extra magma vents, small powder keg groups, broken ore carts, crates, rock piles and a few mine lamp posts, spaced out so large open fighting areas remain.
- OUTER WALLS: a ring of jagged dark rock cliffs around the whole map with timber shoring and several small dark tunnel mouths, some with rails running in.

Overall: the same realistic, muted, cold look as the reference map, clean, readable and spacious, with many small details instead of a few big ones.
```

---

### 1-2. 場景圖共用風格段（每張都先貼）

> **用法**：Gemini 影像生成選 16:9；**每張先貼這段，再貼該場景的段落**（合成一則訊息）。同一個對話連續生，第二張起加一句 `Match the art style of the previous image exactly.`
> **可附圖**：在最前面加 `Use the attached images only to see which objects belong in this area, where they stand and what they look like; render everything as one realistic 3D game scene, not a map.`，然後附 1-1 定稿地圖和該區用到的物件三視圖定稿（見各場景的「可附圖」）。
> **主角**沿用 `player_samples.md` 的劍士與法師；怪物照第三部的設計。

```text
SCENE STYLE — in-game screenshot of an original PC horde-survival action roguelite (not based on any existing game).
World: Norse-mythology dark fantasy, fully 3D, realistic proportions and physically based materials (forged and riveted iron, brass, soot-black basalt, old timber, coal dust, glassy slag, molten rock, blue-violet crystal).
Camera: fixed high-angle game camera looking down at 55 degrees with a narrow field of view (near-isometric). No horizon, no sky and no cave ceiling visible. The hero is small, about 1/12 of the screen height, standing near the center of the screen.
Lighting: deep underground, cold and gloomy, with a thin cold grey-blue haze over everything; still readable: warm amber pools of light under the mine lamps, a soft warm light carried by the hero lighting the ground around them, dull orange glow from lava and forge, cold blue-violet glow from crystals; everything outside the light falls off into near-black.
Horde-survival look:
- The hero is surrounded by a dense horde of enemies pressing in from every side, far more enemies than in a normal action game.
- Many small glowing experience crystals (mostly blue, some green, a few purple) and small silver coins lie scattered on the ground where enemies have fallen.
- Several of the hero's automatic skills are active at the same time and cast colored light on the ground and on nearby enemies.
- Elite enemies are larger and have a thin glowing gold outline.
Foreground bursting out of the screen: the objects closest to the camera, along the bottom and side edges of the frame, are tall and much larger than everything else; they are cut off by the image border and lean outward past the edge, their tops leaving the screen as if they are bursting out toward the viewer. They frame the scene but never cover the hero or the middle of the screen.
Readability first: clean silhouettes, soft rim light on the hero and enemies, the ground near the hero stays readable, the scene is never murky.
No HUD, no UI, no health bars, no text, no damage numbers, no minimap, no watermark.
Output: 16:9, 1920x1080 or larger.
```

### 場景 01　軌道調度場（`deeps_scene_01_railyard_v1.png`）

> 可附圖：1-1 地圖、F-1 鐵軌、F-2 礦車與幽靈礦車、F-3 轉車台、F-4 裝卸吊車、第三部 10 失控礦車長。幽靈礦車資料：時速 6.5 m/s、顏色 `7fe0ff`、進場前軌道亮紅光；**只撞玩家，不傷怪物**。

```text
Location: the rail yard in the north-east of the Nidavellir Deeps, a vast abandoned dwarven lava mine.
Area layout: several parallel mine-cart rail tracks of plain iron rails on dark wooden sleepers cross the screen diagonally, joined by simple switches. On the left, a round rail turntable of iron-banded timber set into the floor; behind it, a tall timber-and-iron loading crane with a hanging hook. A line of small rusted ore carts heaped with ore stands on a curving side track, one tipped over with spilled ore. Crates, stacked sleepers, gravel and coal dust between the tracks. Two mine lamps on iron posts cast warm amber pools; the rest falls into cold grey-blue gloom. One track ahead of the hero is glowing red as a warning.
Hero: a male swordsman in steel plate over chainmail with a blue cloak, broadsword and round shield, leaping off the glowing track.
Hazards: three ghostly mine carts racing along that track, rusted broken carts glowing pale cyan from inside and along every seam, cyan light trailing behind them. They pass straight through the enemy horde without harming it; the danger is only to the hero.
Enemies: the Runaway Cartmaster mini-boss (a cackling stocky dwarf in a conductor's cap riding a truck-sized armored iron ore cart heaped with glowing coal) charging along a parallel track, with a gold outline. About 120 Berserk Dvergr Miners (short, extremely stocky dwarf miners with huge braided beards, dented helmets with glowing red lamps, swinging heavy pickaxes) streaming across the tracks from every side, their red helmet lamps forming streams of red dots in the dark.
Active skills: a ring of spinning sword blades around the hero and a wide sword wave lighting up the front rank.
Foreground (cut off by the frame): along the right edge, the loading crane's timber tower and jib very close to the camera, leaning out past the edge with its top out of the screen; at the lower left, a tipped-over ore cart cut off by the frame.
Mood: cold, dark and crowded; amber lamp pools, cold cyan ghost light, red helmet lamps and golden skill light.
```

### 場景 02　熔爐高台頂（`deeps_scene_02_forge_v1.png`）

> 可附圖：1-1 地圖、E-1 巨型鍛爐、E-2 符文砧台、E-3 爐渣堆、E-5 工匠殘影、第三部 7 熔爐監工。

```text
Location: the flat top of the Forge Plateau in the center of the Nidavellir Deeps, about 8 meters above the mine floor.
Area layout: at the upper right of the screen, an abandoned dwarven forge building of dark stone and riveted iron plates with a pyramid-shaped iron-clad roof, a thick round chimney and low side annexes; its arched furnace mouth glows dull orange-red deep inside. In front of it, on packed dark ground, a dwarven rune anvil on a stone block, its gold runes faintly lit, and beside it the faint, semi-transparent ghost of an old dwarf smith with a long white braided beard, glowing pale cyan, looking at the furnace. Two heaps of black glassy slag glinting with gold flecks. At the edges of the plateau the ground breaks off into dark cliff edges, with thin streams of orange lava trickling over the edge; at the bottom of the screen, the top of a wide stone staircase with low stone side walls leads down.
Hero: a male mage in a deep-blue hooded robe with fur trim, holding a wooden staff topped with a glowing crystal.
Enemies: the Forge Warden mini-boss (a 4-meter brutal overseer with a welding iron mask, a riveted iron apron, a red-hot forging greathammer in one hand and a great chain hook-claw in the other) stepping out of the furnace glow with a gold outline; a red circle on the ground marks his hammer slam. About 100 Berserk Dvergr Miners pouring up the staircase onto the plateau, and three Scrap Shield Guards (3-meter welded scrap automatons with huge riveted tower shields) forming a moving wall.
Active skills: a curved wall of fire, three orbiting fireballs, and chain lightning jumping between miners.
Foreground (cut off by the frame): the forge's thick round chimney rises past the top edge of the image and out of the screen; at the lower left, a jagged cliff-edge rock with a lava crack very close to the camera, cut off by the frame.
Mood: heavy and oppressive; soot black and rusted iron lit by the furnace's dull orange-red, cold haze around the plateau, the ghost's pale glow as a quiet accent.
```

### 場景 03　高台石階與熔岩瀑（`deeps_scene_03_stairs_v1.png`）

> 可附圖：1-1 地圖、D-2 高台斷崖模組、D-3 高台石階、E-4 熔岩瀑與崖腳熔岩池、第三部 6 廢鐵盾衛。

```text
Location: the foot of the south staircase of the Forge Plateau in the Nidavellir Deeps.
Area layout: a very wide stone staircase, about 12 meters wide, with low stone side walls, climbs from the mine floor in the lower part of the screen up to the plateau top at the upper edge. On both sides of the staircase rise sheer cliffs of layered dark rock with deep shadows; on the right cliff, a stream of orange lava pours down the rock face and spreads into an irregular glowing lava pool with dark crusted edges at the cliff base, thin smoke rising. A wide worn dirt road leads away from the bottom of the stairs. One mine lamp at the foot of the stairs.
Hero: a female swordsman in steel plate over chainmail with a blue cloak, broadsword and round shield, standing halfway up the staircase, holding the high ground.
Enemies: about 150 enemies filling the whole width of the staircase and the road below: Berserk Dvergr Miners, Slag Beetles (giant armored cave beetles with white-hot glowing seams) and two Scrap Shield Guards with huge riveted tower shields pushing up the steps. One elite miner with a gold outline.
Active skills: a whirlwind of sword slashes and a golden war-cry shockwave rolling down the stairs.
Foreground (cut off by the frame): at the lower right, the lava-streaked cliff corner very close to the camera, leaning out past the right and bottom edges; at the lower left, the end of the staircase's stone side wall cut off by the frame.
Mood: a desperate last stand on the steps; cold grey rock and haze, the lava's dull orange glow, golden skill light.
```

### 場景 04　水晶礦區（`deeps_scene_04_crystal_v1.png`）

> 可附圖：1-1 地圖、A-2 發光深淵礦脈（水晶叢）、D-4 岩塊、第三部 9 熔岩鑽探機甲。

```text
Location: the crystal fields in the north-west of the Nidavellir Deeps.
Area layout: gently rolling, uneven dark rock ground with low ridges and wide open passages between obstacles. Many clusters of thick six-sided crystals glowing cold blue-violet grow out of rock lumps and from the ground; the nearest one is already cracked by the hero's attacks, with crystal chips and a few red-iron ore nuggets on the ground. Scattered dark rock outcrops and boulders. In the background, the outer cliff wall with a dark sunken rock trench full of glowing crystals and an old timber shoring frame.
Hero: a male swordsman in steel plate over chainmail with a blue cloak, broadsword and round shield, striking the crystal cluster.
Enemies: the Magma Drill Mech mini-boss (a giant 4.5-meter dwarven steam-powered tracked drilling machine with a red-hot spiral drill bit) bursting out through a rock ridge in a spray of rock chunks, with a gold outline; a long red rectangle on the ground marks its charge path. About 100 Slag Beetles and Berserk Dvergr Miners swarm through the passages.
Active skills: sword waves cutting through the beetles and a ring of spinning blades.
Foreground (cut off by the frame): at the lower left, a big glowing blue-violet crystal cluster on a rock very close to the camera, cut off by the bottom and left edges; at the right edge, a tall jagged rock ridge leaning out of the screen.
Mood: cold and eerie; dark rock in cold haze, blue-violet crystal glow as the main light, the drill's orange heat as the contrast.
```

### 場景 05　岩漿噴發口群（`deeps_scene_05_vents_v1.png`）

> 可附圖：1-1 地圖、B-2 高壓岩漿噴發口、A-2 水晶叢、第三部 5 熔岩噴吐蟲。噴發口**只傷玩家，不傷怪物**。

```text
Location: a cluster of magma vents in the western crystal fields of the Nidavellir Deeps.
Area layout: uneven dark rock ground with several low cracked basalt cones, each with a broken riveted iron collar around its crater. The nearest vent is erupting: a column of molten rock bursting up and a glowing red circle around it on the ground; two others glow orange in their cracks, about to blow. A few blue-violet crystal clusters and boulders between them, a wide dirt road along one side.
Hero: a male mage in a deep-blue hooded robe with fur trim, holding a wooden staff topped with a glowing crystal, stepping back out of the red circle.
Enemies: about 100 Magma Spitters (wingless fire-lizards with huge glowing orange throat sacs) and Slag Beetles walking straight through the erupting vents unharmed, closing in from every side. One elite Magma Spitter with a gold outline.
Active skills: an icy blizzard area with a golden edge on the ground, and white-blue chain lightning.
Foreground (cut off by the frame): along the bottom edge, a big cracked vent cone very close to the camera, glowing in its cracks, cut off at both ends; at the upper right, a tall crystal-studded rock leaning out past the top and right edges.
Mood: scorching inside the cold; dull orange eruptions and blue-violet crystals in grey haze, the blizzard's cold blue as the contrast.
```

### 場景 06　礦工村（`deeps_scene_06_village_v1.png`）

> 可附圖：1-1 地圖、G-1 侏儒石屋殘牆、G-2 倒塌木棚、B-1 爆破火藥桶群、第三部 8 瘋狂爆破師、4 鐵鏈抓捕手、3 火藥桶傀儡。

```text
Location: Miners' Hollow, the ruined dwarf village in the south-west of the Nidavellir Deeps.
Area layout: roofless ruins of small square dwarf stone houses, only their thick stone walls standing, with broken timber and rubble inside; a collapsed timber work shed; narrow dirt streets between them opening into small yards. Several groups of dark oak black-powder kegs stand in the streets; the nearest group is exploding in a big orange fireball that throws a whole crowd of enemies into the air. A mine lamp on a post at a street corner.
Hero: a female swordsman in steel plate over chainmail with a blue cloak, broadsword and round shield, just out of the blast.
Enemies: the Mad Sapper mini-boss (a 3-meter hunchbacked dwarf demolition maniac with mismatched glowing goggles and a back-rack of six powder kegs) on a ruined wall throwing lit kegs, with a gold outline; small red circles mark where the kegs will land. Chain Catchers (sly stocky dwarf slavers with an iron chain-wheel gauntlet) throwing hooked chains from behind the walls, Powder-Keg Puppets running with burning fuses, and about 100 Berserk Dvergr Miners filling the streets.
Active skills: a golden shield-bash shockwave ring and sword waves.
Foreground (cut off by the frame): at the lower right, a tall broken stone house wall very close to the camera, leaning out past the edges with its top out of the screen; at the lower left, a stack of powder kegs and a broken cart cut off by the frame.
Mood: chaotic and explosive; cold grey stone and haze, warm lamp light, the orange blast as the brightest point.
```

### 場景 07　熔岩窪地與熔角銘文殘碑（`deeps_scene_07_lavaflats_v1.png`）

> 可附圖：1-1 地圖、H-3 熔岩池、A-1 熔角銘文殘碑、D-4 岩塊、第三部 2 熔渣甲蟲、5 熔岩噴吐蟲。熔岩池踩上去緩速並受傷；殘碑每局隨機刷在一處，這張放在熔岩池之間的岩地上。

```text
Location: the lava flats in the south-east of the Nidavellir Deeps.
Area layout: gently uneven dark rock ground broken by many irregular pools of dull orange lava of different sizes, with blobby uneven outlines and dark crusted edges, dark rocks around them and thin smoke drifting over them; wide rock paths wind between the pools. On a rock island between two pools stands a broken slab of dark basalt about 1.6 meters tall, the fragment of a dwarven memorial carved with a long curved golden horn being lowered into a furnace and lines of angular runes; its gold-inlaid carving glows warm gold. An old timber shoring frame against the cliff in the background.
Hero: a male swordsman in steel plate over chainmail with a blue cloak, broadsword and round shield, wading out of the edge of a lava pool toward the stele, heat shimmer around his boots.
Enemies: about 120 Slag Beetles and Magma Spitters crossing the lava pools and the paths from every side. One elite Slag Beetle with a gold outline.
Active skills: a ring of fire around the hero and a sword wave.
Foreground (cut off by the frame): along the bottom edge, the crusted rim of a big lava pool very close to the camera, glowing, cut off at both ends; at the upper left, a tall dark rock leaning out past the top and left edges.
Mood: hot and dangerous under a cold haze; dull orange lava, black rock, the stele's warm gold glow as the focal point.
```

### 場景 08　災主戰：赤鐵鍛造主・德瓦林執念（`deeps_scene_08_boss_v1.png`）

> 可附圖：1-1 地圖、第三部 11 德瓦林執念三個部件定稿。**災主隨機出現在角色周邊**，這張示範在西側主幹道與礦工村交界處出現。

```text
Location: the wide main road on the west side of the Nidavellir Deeps, where it meets the ruined dwarf village: a broad worn dirt-and-gravel road with cart ruts, roofless stone house ruins and a few powder kegs at its edges, a mine lamp on a post.
Boss: Dvalinn's Shade, a towering 5.5-meter colossus of a legendary dwarf master smith, dwarf proportions scaled up to giant size, its body made of flowing molten gold glowing through heavy dark red-iron armor, a molten-gold master's crown helm and huge pauldrons, raising a 2.6-meter master forging war hammer inlaid with glowing gold rune circles. He has just appeared out of a burst of molten gold close to the hero, standing in the upper middle of the screen; the raised hammer and his crown rise past the top edge of the image, leaving the screen.
On the ground, a large red translucent circle marks where the hammer will slam, and a ring of smaller red circles marks falling molten gold. The hero's incoming skill is marked by a golden circle.
Hero: a male mage in a deep-blue hooded robe with fur trim and a glowing crystal staff, small in the lower middle of the screen.
Enemies: about 40 Berserk Dvergr Miners and Slag Beetles at the edges of the road.
Active skills: three orbiting fireballs, chain lightning and a blizzard area.
Foreground (cut off by the frame): at the lower left and lower right corners, broken stone house walls very close to the camera, leaning outward past the edges with their tops out of the screen.
Mood: grand and overwhelming; molten gold and red iron in the cold dark, the hero's blue robe and blue spells as the cool contrast.
```

---

## 第二部　物件

> 依據：定稿地圖 `map_nidavellir_deeps_map_v1`、`story.md` 第四章地圖 2 的場景物件清單與第五章 A、A2、`phase-07-art-3d.md` WP7.12、`10-agy-props-addendum.md` 第 11 節、`05-art-direction.md` 第 4 節。

### 做法總覽

| 類別 | 做法 | 參照 |
| --- | --- | --- |
| **事件物件、戰術機關、可破壞物、熔爐高台、軌道調度場、礦工村** | **AGY** 在 Blender 建高細節源檔 → 專案腳本降面、烘焙 ORM（`10-agy-props-addendum.md`） | 本檔三視圖、`spec_packet.json`（尺寸、`bottom_center`、正面朝 −Y、`variants`） |
| **外圍岩壁、高台斷崖、高台石階、坑道木框、坑道口** | AGY；岩石表面可改用 ambientCG 可平鋪材質 | 本檔三視圖 |
| **岩塊、小岩塊、地面、道路** | 先找 **Poly Haven、ambientCG 的 CC0**（`05-art-direction.md` 第 4 節）；找不到合用的，才用本檔的參考圖交 AGY | 本檔 H-1 搜尋詞、D-4 三視圖 |
| **熔岩、水晶、銘文的發光** | 模型只做發光部件，用 `mat_crystal_emissive`；熔岩流動與熔岩池表面用 Shader | — |
| **火焰、煙、火星、落石、幽靈礦車的拖尾** | 一律引擎做（粒子、Shader） | — |

- **生成時都上傳第一部 1-1 的定稿地圖當氛圍與配色參考**，提示詞已寫明物件本身要寫實、不畫地圖。
- **有多種狀態的物件**（銘文殘碑、水晶叢、戰術機關、礦車）：只準備完整狀態，其他狀態由 AGY 用同一個模型改（或用 Shader），不另生對照圖。
- **共用事件物件與掉落物**：古代石火盆、插地號角、智慧泉碑、金袋侏儒傳送門、火冠、事件怪與所有掉落物，每張主線圖共用，提示詞在 `shared_events_loot.md`，這裡不重複。
- **侏儒做工**：矮胖厚重、粗鉚釘、黃銅點綴、方折的盧恩紋帶；不要做成任何現有作品裡的侏儒風格。
- **比例**：地圖 180 × 180 m，物件照真實尺寸做，不要為了顯眼放大；定稿地圖上的鍛爐、礦車、石屋大小就是基準。
- **舊版拿掉的物件**：巨型支撐礦柱、垂吊鐵鍊、木鷹架、熔岩流槽（定稿地圖上沒有）。

### 碰撞與機制

| 物件／區域 | 碰撞 | 機制 |
| --- | --- | --- |
| 外圍岩壁、高台斷崖 | 擋路 | 高台高出地面約 8 m，只能從四座石階上下 |
| 高台石階 | 可走（坡道） | 寬約 12 m，怪物可並排湧上 |
| 熔岩池、崖腳熔岩池 | 不擋路 | 玩家踩上去緩速並受傷 |
| 岩漿噴發口 | 錐體擋路 | 噴發範圍只傷玩家，不傷怪物 |
| 幽靈礦車、落石 | — | 只傷玩家，不傷怪物 |
| 火藥桶群 | 擋路 | 爆炸可一次清掉一大群怪，可連鎖引爆 |
| 石屋殘牆、倒塌木棚、礦車、吊車、鍛爐 | 擋路 | — |
| 鐵軌、轉車台、道路、礦燈 | 不擋路 | — |

### 物件對照表

| 段 | 名稱 | ID【提案】 | `category` | 預算（面／貼圖） | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| A-1 | 熔角銘文殘碑（發光／已拾取） | `prop_horn_inscription_stele` | `interactable` | 3k～6k／1K | `art_source/ref3d/prop/prop_horn_inscription_stele_sheet_v1.png`、`_states_v1.png` |
| A-2 | 發光深淵礦脈・水晶叢（三態） | `prop_abyss_ore_vein` | `breakable` | 2k～4k／1K | `art_source/ref3d/prop/prop_abyss_ore_vein_sheet_v1.png`、`_states_v1.png` |
| B-1 | 爆破火藥桶群（三態） | `prop_blast_keg_cluster` | `interactable` | 3k～6k／1K | `art_source/ref3d/prop/prop_blast_keg_cluster_sheet_v1.png`、`_states_v1.png` |
| B-2 | 高壓岩漿噴發口（三態） | `prop_magma_vent` | `interactable` | 3k～6k／1K | `art_source/ref3d/prop/prop_magma_vent_sheet_v1.png`、`_states_v1.png` |
| C-1 | 小礦石箱、侏儒工具木箱、碎礦袋 | `prop_ore_crate`、`prop_tool_crate`、`prop_ore_sack` | `breakable` | 各 1k～2k／512 | `art_source/ref3d/prop/prop_deeps_breakables_sheet_v1.png` |
| D-1 | 外圍岩壁模組（直段、外角、內角、高崖段） | `kit_mine_cliff_*` | `support` | 每件 2k～4k／1K 或 Tile | `art_source/ref3d/prop/kit_mine_cliff_sheet_v1.png` |
| D-2 | 高台斷崖模組（直段、外角、熔岩裂縫段） | `kit_plateau_cliff_*` | `support` | 每件 3k～6k／1K 或 Tile | `art_source/ref3d/prop/kit_plateau_cliff_sheet_v1.png` |
| D-3 | 高台石階 | `prop_plateau_stairs` | `support`（可走坡道） | 4k～8k／2K | `art_source/ref3d/prop/prop_plateau_stairs_sheet_v1.png` |
| D-4 | 大岩塊、小岩塊 | `env_mine_rock_large`、`env_mine_rock_small` | CC0 優先 | 各 1k～3k／1K | `art_source/ref3d/env/env_mine_rock_sheet_v1.png` |
| D-5 | 坑道木框 | `prop_timber_shoring_frame` | `support` | 0.5k～1.5k／512 | `art_source/ref3d/prop/prop_timber_shoring_frame_sheet_v1.png` |
| D-6 | 坑道口 | `prop_tunnel_mouth` | `support` | 3k～6k／1K | `art_source/ref3d/prop/prop_tunnel_mouth_sheet_v1.png` |
| E-1 | 廢棄鍛爐 | `bld_giant_forge` | `support` | 8k～15k／2K | `art_source/ref3d/prop/bld_giant_forge_sheet_v1.png` |
| E-2 | 侏儒符文砧台 | `prop_rune_anvil` | `support` | 2k～4k／1K | `art_source/ref3d/prop/prop_rune_anvil_sheet_v1.png` |
| E-3 | 鑲金殘片爐渣堆（大、小） | `prop_slag_heap_a`、`_b` | `support` | 各 1k～2k／1K | `art_source/ref3d/prop/prop_slag_heap_sheet_v1.png` |
| E-4 | 熔岩瀑與崖腳熔岩池 | `kit_lavafall_*` | 裝飾＋熔岩池區域 | 每件 1k～3k／1K | `art_source/ref3d/prop/kit_lavafall_sheet_v1.png` |
| E-5 | 老侏儒工匠殘影（NPC） | `npc_old_smith_shade` | `humanoid`（一體成形） | 10k～20k／2K | `art_source/ref3d/npc/npc_old_smith_shade_sheet_v1.png` |
| F-1 | 鐵軌模組（直段、彎道、轉轍器、交叉、車擋） | `kit_rail_*` | 裝飾 | 每件 0.5k～1.5k／512 | `art_source/ref3d/prop/kit_rail_sheet_v1.png` |
| F-2 | 礦車（停放／幽靈版） | `prop_ore_cart`、`prop_ghost_cart` | `support`、危害 | 各 1.5k～3k／1K | `art_source/ref3d/prop/prop_ore_cart_sheet_v1.png`、`prop_ghost_cart_v1.png` |
| F-3 | 鐵軌轉車台 | `prop_rail_turntable` | 裝飾 | 1.5k～3k／1K | `art_source/ref3d/prop/prop_rail_turntable_sheet_v1.png` |
| F-4 | 裝卸吊車 | `prop_loading_crane` | `support` | 3k～6k／1K | `art_source/ref3d/prop/prop_loading_crane_sheet_v1.png` |
| G-1 | 侏儒石屋殘牆模組（直牆、轉角、門口段） | `kit_dwarf_ruin_*` | `support` | 每件 1k～3k／1K | `art_source/ref3d/prop/kit_dwarf_ruin_sheet_v1.png` |
| G-2 | 倒塌木棚 | `prop_collapsed_shed` | `support` | 2k～4k／1K | `art_source/ref3d/prop/prop_collapsed_shed_sheet_v1.png` |
| G-3 | 礦燈 | `prop_mine_lamp` | 裝飾（光源） | 0.5k～1.5k／512 | `art_source/ref3d/prop/prop_mine_lamp_sheet_v1.png` |
| H-2 | 熔渣發光裂紋貼花 | `decal_slag_glow` | 貼圖 | 2K | `art_source/ref3d/env/decal_slag_glow_v1.png` |
| H-3 | 熔岩池俯視貼圖 | `tex_lava_pool` | 貼圖（熔岩池 Shader 用） | 2K | `art_source/ref3d/env/tex_lava_pool_v1.png` |
| H-4 | 車轍土石路貼花 | `decal_rutted_road` | 貼圖 | 2K | `art_source/ref3d/env/decal_rutted_road_v1.png` |

> 新增物件（高台斷崖、石階、坑道木框、熔岩瀑、轉車台、吊車、石屋殘牆、倒塌木棚、熔岩池、道路貼花）的預算是我照同類物件估的，有規範時以 `10-agy-props-addendum.md` 為準。

---

### A. 事件物件

#### A-1. 熔角銘文殘碑（`prop_horn_inscription_stele`） 【Blender＋參考圖】

> 每局隨機刷在一處（多在岩地或熔岩池之間），累計 3 塊交給鐵匠解鎖分支 A。碑上刻的是「黃金長角被投入熔爐」。先生發光版三視圖，定稿後上傳它再生「已拾取」對照。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, dark basalt, gold inlay and black iron PBR materials, matte surfaces, original design.

Use the attached map image ONLY as the mood and color reference (dark basalt rock, soot-black stone, rusted iron, old timber, cold grey-blue haze, warm amber lamp light, dull orange lava glow). Keep the object fully realistic. Do NOT draw the map.

Subject: Horn Inscription Stele, a broken fragment of an ancient dwarven memorial slab standing alone in a dark lava mine.
Design details:
- A thick upright slab of dark polished basalt about 1.6 meters tall, 1.0 meter wide and 0.4 meters thick, its top broken off in a jagged diagonal line, set into a heavy square base of rough stone with iron corner brackets.
- The front face carries one carved picture panel: a long, gently curved horn being lowered on chains into the open mouth of a great furnace, carved in shallow relief with the horn and the furnace flames inlaid in gold.
- Below the picture, three lines of angular dwarven runes inlaid in gold, the inlay glowing warm gold from inside (made as a separate glowing part).
- The back and sides are rough and chipped, with soot stains and a few hammer marks, as if someone tried to smash it.
- Chunky solid shapes, readable from a high top-down camera.
- No people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

**A-1b. 發光、已拾取【改樣本：A-1】**：不生圖。AGY 用 A-1 的模型改：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

- ACTIVE: exactly as in the base model, the gold runes and the carved horn glowing warm gold.
- COLLECTED: the three lines of gold runes have been pried out, leaving a dark empty rectangular recess with chisel marks; the carved picture is still there but the gold no longer glows, dull and dark.
- No sparks, no smoke, no particles.
```

#### A-2. 發光深淵礦脈・水晶叢（`prop_abyss_ore_vein`） 【素材庫：下載庫 01】

> **做法**：不生圖。用下載庫 01 礦石水晶叢（71,946 面）大幅降到 3k～6k 面，水晶換成冷藍紫色、做成 `mat_crystal_emissive` 發光部件，底座岩石換成礦坑的暗色岩。定稿地圖上是西北礦區的藍紫水晶叢（約 15 處），可擊破、掉落基礎精煉礦石。

**A-2b. 三態【改樣本：A-2】**：不生圖。AGY 用 A-2 的模型改：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, original design.

- INTACT: the base model as it is.
- CRACKED (being mined): deep cracks split the rock base, three crystals broken off, the remaining crystals glowing brighter.
- BROKEN (mined out): only a low pile of shattered dark rock remains, with a few small dim blue-violet crystal stubs and no red-iron nuggets.
- No sparks, no dust, no particles.
```

---

### B. 戰術機關（三種狀態：`intact`、`armed`、`spent`）

#### B-1. 爆破火藥桶群（`prop_blast_keg_cluster`） 【改樣本：第一章火藥桶】

> **做法**：不生圖。用第一章 B-2 火藥桶（下載庫 20 改的那個）複製 4～5 桶堆成一堆、大小略有差，換成侏儒做工的鐵箍與鉚釘，照下面英文補細節。

> 一次性、觸發半徑 4.0 m，可連鎖引爆（`story.md`）；**爆炸可一次清掉一大群怪**。定稿地圖上是礦工村街道和空地上的火藥桶堆（約 8 組，另有零星散在全圖）。和灰燼邊疆的單桶火藥桶做出區別：侏儒做工、四五桶一堆。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, dark oak, black iron, brass and tarred rope PBR materials, matte surfaces, original design.

Subject: Dwarven Blasting Keg Cluster, a small stack of mining powder kegs left in a ruined mine village street.
Design details:
- Five squat dark oak kegs, each about 0.8 meters tall with thick black iron hoops and brass end caps: three standing upright in a tight group, two lying on their sides in front, the whole group about 2 meters across.
- Each keg is painted with a big crude red warning rune; a braided brass-wired fuse cord links the kegs to one short iron fuse box set on the ground in front.
- A heavy chain wrapped around the standing kegs; coal dust and soot on everything, a little spilled black powder on the ground.
- Chunky solid shapes; no loose dangling ropes.
- No people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

**B-1b. 三態【改樣本：B-1】**：不生圖。AGY 用 B-1 的模型改：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

- INTACT: the base model as it is.
- ARMED (about to explode): the fuse box glowing bright orange, the fuse cords glowing, the kegs bulging and their staves splitting between the hoops with orange-red light shining out of every gap.
- SPENT (after the explosion): a shallow scorched crater in the ground with shattered blackened staves, twisted iron hoops and a bent brass cap scattered around it.
- No flames, no smoke, no sparks (effects are added later in the engine).
```

#### B-2. 高壓岩漿噴發口（`prop_magma_vent`） 【改樣本：第一章硫磺裂口】

> **做法**：不生圖。用第一章 B-1 硫磺燃氣裂口的土丘改：岩石換成玄武岩與冷卻熔岩殼、裂縫改暗紅發光部件，再在 Blender 加黑鐵套環、斷壓力管和黃銅錶。

> 可重生（35 秒）、半徑 3.5 m、持續 4 秒，踏入灼燒並緩速（`story.md`）；**只傷玩家，不傷怪物**。定稿地圖上主要在西北礦區（約 10 個），另有零星散在全圖。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, cracked basalt, cooled lava crust and riveted black iron PBR materials, matte surfaces, original design.

Subject: High-Pressure Magma Vent, a natural magma vent in the mine floor that dwarves once tried to cap.
Design details:
- A low, wide cone of cracked dark basalt and cooled lava crust, about 2.6 meters across and 0.9 meters tall, with a crater opening about 0.8 meters wide at the top, plugged with dark crust.
- Around the crater, a heavy riveted black iron collar ring made of thick plates, bolted into the rock, now bent and split on one side.
- A short broken iron pressure pipe and a cracked brass gauge stick out of the collar.
- Thin dull red glowing cracks run down the cone from the crater (made as a separate glowing part).
- It must clearly read as dangerous even when calm.
- No people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

**B-2b. 三態【改樣本：B-2】**：不生圖。AGY 用 B-2 的模型改：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

- INTACT: the base model as it is.
- ARMED (about to erupt): the crust plug bulging and cracked open, bright orange-yellow molten rock showing in every crack, the iron collar plates lifted and glowing red at the edges.
- SPENT (just after erupting): the crater is wide open and filled with a pool of cooling dark red lava with a black crust forming on top, splashes of hardened black lava around the cone.
- No flames, no smoke, no lava spray (effects are added later in the engine).
```

---

### C. 可破壞物（一擊即碎，碰撞約 0.4 m）

#### C-1. 小礦石箱、侏儒工具木箱、碎礦袋 【素材庫：下載庫 10＋改樣本】

> **做法**：不生圖。**小礦石箱**、**侏儒工具木箱**都從下載庫 10 補給木箱改（降面、縮小、換侏儒做工的鐵角）；**碎礦袋**從主城 D-12 的麻袋改。照下面英文補細節。

> 碎裂由粒子做，只交完整模型。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Small Ore Crate: an open-topped wooden crate about 0.7 meters on each side, thick planks with iron corner plates, heaped with dark ore lumps and a few rust-red nuggets; one plank cracked.
- Dwarven Tool Chest: a low, heavy wooden chest about 0.8 meters long and 0.5 meters tall with a domed lid, iron bands, a brass lock and a carved angular rune on the front; the handles of a hammer and tongs stick out under the lid.
- Broken Ore Sack: a fat, lumpy canvas sack about 0.6 meters tall, tied at the top with cord, coal-dusted and patched, a few ore chips spilled at its base.
- All three clearly look easy to smash; chunky shapes, no thin parts.
- No people, no smoke, no particles.
```

---

### D. 地形與岩壁

#### D-1. 外圍岩壁模組（`kit_mine_cliff_*`） 【Blender】

> **做法**：不生圖。AGY 在 Blender 做模組（程序化岩面＋ambientCG 的 CC0 岩石材質），照下面英文。

> 拼成地圖外圍一圈岩壁；西北角那段做成凹進去的暗色岩溝，裡面擺水晶叢（A-2）。中央高台的斷崖另用 D-2。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- Straight wall segment: 8 meters long, 3 meters deep and 4 meters tall, a face of jagged dark grey-black layered basalt with pick marks, two thick old timber shoring beams set upright against it and a horizontal beam across their tops, held with black iron brackets.
- Outer corner piece: two short wall arms meeting at a right angle, each 4 meters long, same rock and one timber post at the corner.
- Inner corner piece: a concave corner where two walls meet, with rubble piled at the foot.
- Tall cliff segment: 8 meters long and 7 meters tall, a steeper rock face with a few heavy iron rings and chain anchors bolted into it.
- Both short ends of every piece are cut so pieces can be joined; loose rocks and coal dust at the feet; no plants, no moss, no water.
```

#### D-2. 高台斷崖模組（`kit_plateau_cliff_*`） 【改樣本：D-1】

> **做法**：不生圖。用 D-1 岩壁模組加高、改層狀岩面，照下面英文。

> 中央熔爐高台四個斜角的斷崖（`phase-07-art-3d.md` 寫的「高台鍛爐區的懸崖模組」）：高約 8 m，層狀岩、深陰影，從高台邊緣往外降到地面。熔岩裂縫段的發光裂縫接 E-4 的熔岩瀑。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, layered dark basalt and cooled lava crust PBR materials, matte surfaces, original design.

Objects:
- Straight cliff segment: 10 meters long, 8 meters tall and about 6 meters deep, a sheer face of jagged dark grey-black basalt in thick horizontal layers, the layers stepping back slightly toward the top, broken blocks and ledges, with a flat top edge that will join the plateau floor; a pile of fallen rock at the foot.
- Outer corner piece: two cliff arms meeting at a rounded outer corner, each 6 meters long, same height and rock, with a big split block leaning out at the corner.
- Lava-crack cliff segment: the same as the straight segment, but a branching crack runs from the top edge down the face, its inside glowing dull orange (made as a separate glowing part), the rock around it scorched darker, a ledge of cooled black lava crust at the foot.
- Both short ends of every piece are cut so pieces can be joined; coal dust on the ledges; no plants, no moss, no water, no timber.
```

#### D-3. 高台石階（`prop_plateau_stairs`） 【Blender】

> **做法**：不生圖，階梯是規則形狀，AGY 照下面英文建，石材用 CC0。

> 4 座，分別在高台正北、正南、正西、正東；寬約 12 m、長約 21 m、爬升約 8 m。做得很寬，讓怪物能並排湧上高台。碰撞做成坡道，外觀是階梯。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Left-right symmetric.
Realistic dark-fantasy Norse style, dark dressed stone, worn stone steps and black iron PBR materials, matte surfaces, original design.

Subject: Forge Plateau Staircase, a very wide dwarven stone staircase climbing from the mine floor up to a high rock plateau.
Design details:
- A straight, very wide staircase about 12 meters wide, 21 meters long and rising 8 meters, built of big dark dressed stone blocks; the steps are low and deep, worn smooth in the middle and chipped at the edges.
- Along both sides, a low solid stone side wall about 0.8 meters tall and 1 meter thick, capped with flat stone slabs, with a squat square stone post at the bottom and the top of each wall.
- Under the staircase, the sides are a solid stepped stone base merging into rough rock, with a few iron tie bars and big rivets.
- Coal dust, gravel and small rubble on the steps; a few cracked blocks.
- Chunky solid shapes, readable from a high top-down camera.
- No people, no particles.
```

#### D-4. 大岩塊、小岩塊（`env_mine_rock_large`、`env_mine_rock_small`） 【CC0，找不到才用備案圖】

> 先用 H-1 的搜尋詞找 CC0；找不到才用這張交 AGY。散在全圖，西北礦區的起伏地形和東南熔岩池邊最多。

```text
Reference sheet for 3D modeling. Two separate objects side by side on the same sheet: on the left a large rock outcrop, on the right a small rock pile. Each object shown three times (FRONT, SIDE, BACK), upright, same scale for all views, same ground line, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, dark layered basalt PBR materials, matte surfaces, original design.

Use the attached map image ONLY as the mood and color reference (dark basalt rock, soot-black stone, rusted iron, old timber, cold grey-blue haze, warm amber lamp light, dull orange lava glow). Keep the object fully realistic. Do NOT draw the map.

Objects:
- Large Rock Outcrop: a low jagged outcrop of dark grey-black layered basalt, about 8 meters long, 6 meters wide and 2.5 meters tall, broken into tilted slabs with sharp edges, pick marks on one face, a broken pickaxe handle wedged in a crack.
- Small Rock Pile: a heap of broken basalt chunks about 2 meters across and 1 meter tall.
- Coal dust settled on the upward faces; no moss, no plants, no water.
```

#### D-5. 坑道木框（`prop_timber_shoring_frame`） 【Blender】

> **做法**：不生圖，AGY 照下面英文建。D-6 坑道口和 G-2 倒塌木棚都用這個木框當零件。

> 定稿地圖上沿外圍岩壁有很多單獨的木框（西北、東北、東南都有），有的立在鐵軌盡頭當車擋。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Left-right symmetric.
Realistic dark-fantasy Norse style, old dark timber and black iron PBR materials, matte surfaces, original design.

Subject: Mine Timber Shoring Frame, a single heavy timber frame standing against a rock wall.
Design details:
- Two thick squared timber posts about 3.5 meters tall and 3 meters apart, a massive horizontal lintel beam across their tops, and two short angled corner braces.
- Black iron plates with big rivets at every joint, an old iron spike driven into each post.
- The bottoms of the posts set into small heaps of rubble; one post slightly cracked.
- Soot and coal dust; thick solid beams, no ropes.
- No people, no particles.
```

#### D-6. 坑道口（`prop_tunnel_mouth`） 【改樣本：D-5＋D-1】

> **做法**：不生圖。用 D-5 木框放大成坑道口，嵌進 D-1 岩壁模組，照下面英文補細節。

> 放在東北、東側岩壁鐵軌進出的地方和北邊鐵軌出口；幽靈礦車從這裡出入。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, dark basalt, old timber and black iron PBR materials, matte surfaces, original design.

Subject: Mine Rail Tunnel Mouth, the entrance of a rail tunnel cut into a dark rock cliff.
Design details:
- A block of jagged dark basalt cliff about 8 meters wide, 5 meters tall and 3 meters deep, with a square tunnel opening about 4 meters wide and 3.5 meters tall in the middle.
- The opening is framed by a heavy timber portal: two thick upright posts, a massive lintel beam and angled corner braces, all bound with black iron plates and big rivets.
- A carved stone keystone above the lintel with a worn angular dwarven rune, and an old iron lamp bracket on one post (empty).
- A rail track runs out of the tunnel along the ground; the inside of the tunnel is pitch black after one meter.
- No people, no carts, no particles.
```

---

### E. 熔爐高台

#### E-1. 廢棄鍛爐（`bld_giant_forge`） 【Blender＋參考圖】

> 下載庫 52 石造熔爐只有約 1 m，和這座 13 m 的鍛爐差太多，所以要生圖。

> 高台頂偏東北 (+11, −11)，爐口朝西南、對著砧台。定稿地圖上約 13 × 13 m（含兩側附屋），照這個比例做，不要放大。爐口的暗紅光是「熔爐光源」（引擎補燈）。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, dark dressed stone, riveted black iron, brass and heat-stained metal PBR materials, matte surfaces, original design.

Use the attached map image ONLY as the mood and color reference (dark basalt rock, soot-black stone, rusted iron, old timber, cold grey-blue haze, warm amber lamp light, dull orange lava glow). Keep the object fully realistic. Do NOT draw the map.

Subject: Abandoned Dwarven Forge, a heavy square furnace house that once melted down treasures, now half dead.
Design details:
- A square main furnace block about 9 meters on each side and 5 meters tall, built of big dark dressed stone blocks and wrapped in riveted black iron plates and corner bands.
- A pyramid-shaped roof of overlapping iron plates rising about 3 meters, and from its top a thick round iron-banded stone chimney about 2.5 meters across, rising another 3 meters, blackened with soot.
- On the front, an arched furnace mouth about 2.5 meters wide and 2.5 meters tall, with a heavy iron door hanging open; deep inside, a bed of dull red-orange embers (made as a separate glowing part). A low stone apron in front of it with a small stone pouring trough.
- Two low square side annexes of the same stone and iron, about 3 meters on each side and 2.5 meters tall, attached at two corners, one with a small stack of coal sacks against it.
- Heat stains, soot streaks, cracked stones, a few loose iron plates.
- No people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

#### E-2. 侏儒符文砧台（`prop_rune_anvil`） 【素材庫：下載庫 03＋改樣本】

> **做法**：不生圖。用下載庫 03 鐵砧放大、刻符文（符文槽做發光部件），底座在 Blender 做，照下面英文。和主城鐵匠的鐵砧（hub_npcs 3-1）同一個來源。

> 高台頂正中 (−1, +2)，在鍛爐爐口前；工匠殘影（E-5）站在旁邊。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, forged dark iron, gold inlay and dark stone PBR materials, matte surfaces, original design.

Subject: Dwarven Rune Anvil, a great master's anvil left beside an abandoned forge.
Design details:
- A huge dark forged-iron anvil about 2 meters long and 0.7 meters wide, with a thick horn and a square heel, its working face worn smooth and pitted.
- The sides of the anvil inlaid with a band of angular gold runes, the inlay glowing very faintly warm gold (made as a separate glowing part).
- It sits on a squat block of dark stone carved with stepped edges, about 0.8 meters tall, with iron corner clamps.
- A heavy smithing hammer and a pair of long tongs leaning against the stone block, a cold iron ingot on the face.
- Chunky solid shapes; no people, no sparks, no particles.
```

#### E-3. 鑲金殘片爐渣堆（`prop_slag_heap_a`、`_b`） 【Blender】

> **做法**：不生圖，兩堆都是土堆形狀，AGY 照下面英文雕。

> 高台頂 3 堆：(−14, −11)、(−14, +13)、(+11, +13)。爐渣裡的金色碎片就是被熔掉的金角，留給玩家自己聯想，不要做成看得出號角形狀。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, glassy black slag and gold PBR materials, original design.

Objects:
- Large Slag Heap: a heap of lumpy black and dark-brown glassy furnace slag about 3 meters across and 1.4 meters tall, with bubbly, glassy, cracked surfaces.
- Small Slag Heap: a smaller heap about 1.5 meters across and 0.7 meters tall.
- In both, small twisted flecks and fragments of bright gold caught in the slag, glinting, a few of them curved like pieces of a melted vessel.
- One or two cracks in the large heap still glowing faint dull orange deep inside (made as a separate glowing part).
- Chunky solid lumps; no people, no smoke, no particles.
```

#### E-4. 熔岩瀑與崖腳熔岩池（`kit_lavafall_*`） 【Blender】

> **做法**：不生圖，熔岩流動用 Shader，模型只是崖面上的流道和池緣，AGY 照下面英文建。

> 高台四個斜角的斷崖上都有熔岩從崖頂裂縫往下流；西南、東南兩角在崖腳積成熔岩池 (−29, +29)、(+29, +29)。熔岩瀑只當裝飾，崖腳熔岩池和東南熔岩池一樣：玩家踩上去緩速並受傷。熔岩流動用 Shader，池面可用 H-3 貼圖。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, dark basalt, cooled lava crust and molten rock PBR materials, matte rock, original design.

Objects:
- Cliff-top lava crack: a flat slab of dark rock about 6 meters long and 3 meters wide, split by a branching crack filled with dull orange molten rock that spills over the front edge (the molten rock made as a separate glowing part).
- Lavafall strip: a narrow ribbon of molten rock about 1.5 meters wide and 8 meters tall, running down over a rough rock surface in two or three branches, dull orange with darker crusted edges.
- Lava pool: an irregular, blobby pool about 7 meters across and 0.3 meters deep, filled with dull orange molten rock with a swirl where the lavafall lands, ringed by a raised rim of black cooled crust and a few dark rocks.
- The molten surfaces are smooth flat glowing shapes; no bright yellow-white, keep it dull orange.
- No flames, no smoke, no sparks (effects are added later in the engine).
```

#### E-5. 老侏儒工匠殘影（`npc_old_smith_shade`） 【改樣本：主城鐵匠 npc_smith，Tripo 備案】

> **做法**：不生圖、不送 Tripo。用主城鐵匠辛德里（`npc_smith`，Tripo 做好的那個）改：更老更駝、光頭留一圈短髮、白鬍子編成三條粗辮垂到膝、換焦皮圍裙，照下面英文。半透明和淡青金光用 Shader。他只站著觸發語音，改出來的模型夠用；改不好才另生三視圖送 Tripo（備案）。

> 站在高台頂的符文砧台旁 (+1, −3)，靠近觸發語音（`story.md`）。殘影的半透明、淡青金光用 Shader 做。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Old Smith's Shade, the lingering memory of an old dwarf craftsman who was forced to destroy a sacred golden horn. Monolithic one-piece character mesh in a clean A-pose, empty hands with separated thick fingers, feet flat on the ground. About 1.3 meters tall, broad and stooped with age.
Design details:
- A very old dwarf with a deeply lined face, heavy brows sculpted as solid clumps, sad tired eyes and a bald head with a short fringe of hair.
- A long white beard reaching the knees, sculpted as three thick solid braids bound with plain iron rings (NO wispy strands).
- A heavy scorched leather smith's apron over a simple wool tunic with rolled sleeves, thick leather gloves tucked into a wide belt with a few small tool loops, heavy boots.
- A burn scar across both forearms; a small worn brass pendant shaped like a curved horn hanging flat on his chest.
- Muted brown, grey and soot colors (the ghostly glow is added later with a shader).
- No smoke, no particles, no handheld tools.
```

---

### F. 軌道調度場

#### F-1. 鐵軌模組（`kit_rail_*`） 【Blender】

> **做法**：不生圖，鐵軌是規則模組，AGY 程序化建，照下面英文。

> 東北調度場：一條從北邊進場往東彎，4～5 條平行軌接到東北、東側岩壁的車擋；轉轍器把平行軌分出去；一條彎軌沿高台東北崖邊停一列礦車。鐵軌不擋路，做低一點，避免角色腳穿進枕木。**只畫素的鐵軌，不加花紋或標記**。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, rusted iron and dark creosoted timber PBR materials, matte surfaces, original design.

Objects:
- Straight track piece: 4 meters long, two plain rusted iron rails about 1 meter apart on five heavy dark timber sleepers, fixed with square iron clamps and spikes; very low, about 0.2 meters tall in total, the sleepers half sunk in gravel.
- Curved track piece: the same track bent through a gentle 30-degree curve, about 6 meters along the curve.
- Switch piece: about 6 meters long, one track splitting into two at a narrow angle, with movable iron switch blades and a small iron lever on a stone block beside it.
- Crossing piece: two tracks crossing at a shallow angle, with a riveted iron plate where they cross.
- Buffer stop: a short end piece with a heavy timber and iron bumper frame about 1 meter tall.
- Plain rails with no decoration, markings or patterns; ends cut so pieces can be joined; coal dust and ore chips between the sleepers.
```

#### F-2. 礦車（`prop_ore_cart`） 【素材庫：下載庫 45】

> **做法**：不生圖。用下載庫 45 尼達維勒礦車，降面、碰撞高 0.8 m；另做一台翻倒的擺放版（同一個模型轉 90°、加散落礦石）。停放的礦車擺在調度場（一列 5 輛沿高台東北崖邊，另有幾輛翻倒），全圖也零星散著幾輛。

**F-2b. 幽靈礦車【改樣本：F-2】**：不生圖。同一個模型換貼圖再加 Shader（5 輛、半徑 0.9 m、6.5 m/s，只撞玩家、不傷怪物）：

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, original design.

- NORMAL: exactly as in the base model.
- GHOST: the same cart, much older and wrecked: iron plates rusted through with holes, a bent hopper rim, a missing coupler; the hopper is empty and its inside, every seam, rivet hole and crack glows pale cyan (color #7fe0ff); two round cyan lights glow on the front like eyes. The metal itself stays solid and realistic (the transparency and trail are added later with a shader).
- No smoke, no particles, no motion trail.
```

#### F-3. 鐵軌轉車台（`prop_rail_turntable`） 【Blender】

> **做法**：不生圖，轉車台是圓盤加軌道，AGY 照下面英文建，鐵軌用 F-1 的零件。

> 調度場西側 (+22, −56)，嵌在地面、和鐵軌同高；不擋路。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Left-right symmetric.
Realistic dark-fantasy Norse style, dark timber, rusted iron and dark stone PBR materials, matte surfaces, original design.

Subject: Mine Rail Turntable, a round platform set into the mine floor to turn ore carts onto other tracks.
Design details:
- A round pit about 7 meters across lined with a ring of dark dressed stone blocks, flush with the floor.
- Inside it, a round turning deck of thick dark timber planks bound with iron straps, with one straight rail track running across its middle.
- Along the pit's inner edge, a circular iron rail the deck rolls on; at the rim, three short track stubs pointing outward where other tracks join.
- A heavy iron push bar sticking out from one side of the deck.
- Coal dust and gravel on the deck; very low, no more than 0.3 meters above the floor.
- No people, no particles.
```

#### F-4. 裝卸吊車（`prop_loading_crane`） 【Blender＋參考圖】

> 調度場 2 座：(+25, −68)、(+20, −45)，站在鐵軌旁吊礦石上礦車。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, old dark timber, black iron, rope and rusted chain PBR materials, matte surfaces, original design.

Use the attached map image ONLY as the mood and color reference (dark basalt rock, soot-black stone, rusted iron, old timber, cold grey-blue haze, warm amber lamp light, dull orange lava glow). Keep the object fully realistic. Do NOT draw the map.

Subject: Dwarven Loading Crane, a timber-and-iron jib crane beside a mine rail track.
Design details:
- A heavy square timber base frame about 3 by 3 meters and 1 meter tall, weighted with stacked stone blocks and bolted with iron plates.
- On it, a turning iron collar carrying a slanted timber jib about 6 meters long, held up by a thick iron tie chain to a short A-frame post at the back.
- A big iron winch drum with a crank wheel on the base, a heavy chain running over a pulley at the jib's tip down to a large iron hook with an empty ore basket hanging from it.
- Rust, soot and coal dust; thick solid beams and chain links, no thin wires.
- No people, no particles.
```

---

### G. 礦工村與照明

#### G-1. 侏儒石屋殘牆模組（`kit_dwarf_ruin_*`） 【改樣本：第一章農舍殘牆】

> **做法**：不生圖。用第一章 D-1 農舍殘牆模組改：牆加厚、換成侏儒方石材、門口改方楣，照下面英文。

> 西南礦工村約 12 間，都是沒有屋頂、只剩厚石牆的方形小屋（約 6 × 6 m），牆內有斷木和碎石；有的背靠外圍岩壁。可用直牆、轉角、門口段拼出不同缺口。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, dark dressed stone, old timber and black iron PBR materials, matte surfaces, original design.

Objects:
- Straight wall segment: 4 meters long, 0.8 meters thick and about 1.6 meters tall, built of big squared dark stone blocks, its top broken and uneven, a few blocks fallen at its foot.
- Corner piece: two wall arms meeting at a right angle, each 2 meters long, the corner capped by one heavy squared block carved with a worn angular dwarven rune band.
- Doorway segment: 4 meters long with a 1.5-meter gap in the middle framed by two thick stone jambs; a broken timber lintel lies across the gap on the ground.
- Inside faces show soot stains; loose rubble, a broken plank and a bent iron hinge around the bases.
- Ends cut so pieces can be joined; no roof, no plants, no moss.
```

#### G-2. 倒塌木棚（`prop_collapsed_shed`） 【改樣本：D-5】

> **做法**：不生圖。用 D-5 坑道木框的柱樑零件拼成塌掉的木棚，照下面英文。

> 礦工村約 4 座，夾在石屋之間；整座塌成一堆木架和木板。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, old dark timber, rope and rusted iron PBR materials, matte surfaces, original design.

Subject: Collapsed Mine Work Shed, a small timber work shed that has fallen in.
Design details:
- A rectangular footprint about 5 meters long and 4 meters wide; four thick corner posts, two still standing at about 2.5 meters, two snapped and leaning.
- The plank roof has slid down to one side into a tilted heap of broken planks and beams, a few planks still nailed to a crossbeam.
- Under the planks, a broken workbench, a cracked keg and a coil of rope.
- Rusty iron brackets and big nails; soot and coal dust.
- Thick solid planks and beams; no thin splinters.
- No people, no particles.
```

#### G-3. 礦燈（`prop_mine_lamp`） 【素材庫：下載庫 28＋改樣本】

> **做法**：不生圖。用下載庫 28 尼達維勒壁掛火把（或 31 石燈籠）的燈頭，裝到 Blender 做的立柱上，玻璃做發光部件，照下面英文。

> 約 12 盞，擺在主幹道、環狀道路的路口和調度場；燈高 2.2 m、暖光 `ffb26a`（`lighting`）。玻璃做發光部件。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, black iron, brass and amber glass PBR materials, matte surfaces, original design.

Subject: Dwarven Mine Lamp Post.
Design details:
- A thick square black iron post about 2.4 meters tall, set into a heavy square stone footing with iron corner clamps.
- At the top, a short iron arm holding a caged oil lantern at 2.2 meters: a brass frame with thick amber glass panels behind a heavy iron cage, a brass cap on top, the glass glowing warm amber (made as a separate glowing part).
- A small iron hook and a coiled chain wrapped around the post, soot on the cap.
- Chunky solid shapes; no flames, no particles.
```

---

### H. 地面 【素材庫：CC0＋2D 貼圖】

#### H-1. 先找 CC0 的搜尋詞

| 物件 | Poly Haven／ambientCG 搜尋詞 | 選用標準 |
| --- | --- | --- |
| 礦坑地面 | `rock floor`、`basalt`、`gravel`、`coal`、`asphalt rough` | 暗灰褐、有碎石顆粒，可平鋪；顏色可在 Godot 再壓暗 |
| 岩壁、岩塊表面 | `cliff rock`、`rock wall`、`basalt` | 層狀、稜角分明 |
| 大岩塊、小岩塊 | `rock`、`boulder`、`rock formation` | 灰黑色系、低矮；3k 面內 |
| 主幹道、環狀道路 | `dirt road`、`gravel road`、`muddy ground` | 灰褐土石、有車轍感，可平鋪；比礦坑地面略淺 |

#### H-2. 熔渣發光裂紋貼花（`decal_slag_glow`） 【2D 貼圖】

> 存至：`art_source/ref3d/env/decal_slag_glow_v1.png`。正方形俯視貼圖，鋪在鍛爐爐口前、崖腳熔岩池和噴發口周圍；發光部分另存一張遮罩給 Shader。

```text
Top-down texture for a game ground decal. Square 1:1 image, highest resolution available. Orthographic 90-degree view from directly above, no perspective, flat even lighting, no shadows, no text, no watermark.

Subject: A patch of mine floor scorched by heat, with spilled furnace slag.
Design details:
- An irregular rounded patch filling most of the image: dark cracked basalt floor blackened by heat, with splashes of hardened black glassy slag.
- A network of thin cracks across the patch glowing dull orange-red, brightest in the middle and fading out toward the edges.
- A few tiny gold flecks caught in the slag.
- The outer edge fades smoothly into plain dark grey-brown gravel floor, so the decal blends into the terrain.
- No objects, no tools, no footprints.
```

#### H-3. 熔岩池俯視貼圖（`tex_lava_pool`） 【2D 貼圖】

> 存至：`art_source/ref3d/env/tex_lava_pool_v1.png`。東南熔岩窪地約 9 處、高台崖腳 2 處，形狀都像灰燼邊疆的水坑一樣不規則；池面用這張貼圖加 Shader 流動，發光部分另存一張遮罩。玩家踩上去緩速並受傷。

```text
Top-down texture for a game ground surface. Square 1:1 image, highest resolution available. Orthographic 90-degree view from directly above, no perspective, flat even lighting, no shadows, no text, no watermark.

Subject: An irregular pool of molten rock in a dark mine floor.
Design details:
- One large blobby, uneven pool filling about two thirds of the image, with a few small separate puddles of molten rock around it, all with irregular rounded outlines like rain puddles.
- The molten surface is dull orange with slowly swirling darker red-brown streaks and patches of thin black floating crust; brighter only in a few thin seams, never bright yellow-white.
- Every pool is ringed by a raised rim of black glassy cooled crust and a few dark basalt rocks.
- Outside the pools, plain dark grey-brown basalt floor with gravel, slightly scorched near the edges.
- No objects, no tools, no footprints, no smoke.
```

#### H-4. 車轍土石路貼花（`decal_rutted_road`） 【2D 貼圖】

> 存至：`art_source/ref3d/env/decal_rutted_road_v1.png`。四條主幹道（寬約 10 m）和環狀道路用；直向可平鋪，左右兩側淡出到礦坑地面。

```text
Top-down texture for a game ground decal. Square 1:1 image, highest resolution available. Orthographic 90-degree view from directly above, no perspective, flat even lighting, no shadows, no text, no watermark.

Subject: A straight stretch of a wide, worn underground dirt road.
Design details:
- A straight road running from the top edge to the bottom edge of the image, filling the middle two thirds of its width.
- Packed grey-brown dirt and fine gravel, slightly lighter than the surrounding floor, with two or three pairs of shallow cart-wheel ruts running along it and a few small stones.
- The top and bottom edges match so the texture tiles seamlessly along the road.
- The left and right edges fade smoothly into plain dark grey-brown basalt floor with coal dust.
- No objects, no footprints, no markings.
```

---

## 第三部　怪物 【Tripo（武器、機械、道具件走 Blender）】

> **世界觀與視覺基準（對齊 `story.md`、`monster.md` 主線 2 與 `05-art-direction.md`）**：
> - **事件背景**：地底侏儒的巨型熔岩礦坑與高台鍛爐區；幽靈礦車在軌道上亂竄、洞頂不時落石。傳說真正的加拉爾號角有一對，其中一支被偷運到這裡的熔爐銷毀（【熔角銘文】）。發瘋的侏儒工匠、拼焊的機偶與鍛造宗師的執念守著這座爐。
> - **風格與色調**：奇幻寫實北歐（Realistic dark-fantasy Norse setting）；真實厚重材質（鍛鐵、鉚釘、焦黑皮革、煤灰、玄武岩、黃銅、熔渣）。以**煤黑與鏽紅鐵為底，搭配熔岩橘到白熱黃的發光縫隙與黃銅亮點**，跟第一章的冷灰餘燼區隔，在 55° 俯視鏡頭（50 px/m）下要一眼讀出剪影。
> - **侏儒長相**：矮、寬、手腳粗短，鬍子做成**整塊雕塑的粗辮或厚鬍團**（不要細絲）；不要做成任何現有作品裡的侏儒造型。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。
> - **通用三視圖規則**：對稱怪物採 1 張 16:9 三視圖（`FRONT / LEFT SIDE / BACK`）；左右明顯不同的採**兩張 2 視角圖**（A＝正面＋左側面，B＝背面＋右側面，生 B 時上傳 A）；手持武器與災主大件**分開生成再組裝**（同第一章厄斯克）。

---

### 檔案存放位置對照表（您生成完參考圖請放對應路徑）

| 類別 | 怪物名稱（`monster.md`） | ID | 體型分流 (`archetype`) | 預算（面／貼圖） | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| 小怪 1 | **狂化侏儒礦工** | `mob_dvergr_miner` | `humanoid`（VAT） | 2.5k～3.5k／1K（含鶴嘴鋤） | `art_source/ref3d/mob/mob_dvergr_miner_sheet_v1.png` |
| 小怪 1 配件 | 礦工的重鶴嘴鋤 | `mob_dvergr_miner_pick` | 併進礦工網格後再烘 VAT | 約 400 面（算在上一列） | `art_source/ref3d/mob/mob_dvergr_miner_pick_sheet_v1.png` |
| 小怪 2 | **熔渣甲蟲** | `mob_slag_beetle` | `quadruped_arachnid`（VAT，六足） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_slag_beetle_sheet_v1.png` |
| 小怪 3 | **火藥桶傀儡** | `mob_keg_puppet` | `humanoid`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_keg_puppet_sheet_v1.png` |
| 小怪 4 | **鐵鏈抓捕手** | `mob_chain_catcher` | `humanoid`（VAT，不對稱，兩張） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_chain_catcher_sheet_a_v1.png`、`_sheet_b_v1.png` |
| 小怪 5 | **熔岩噴吐蟲** | `mob_magma_spitter` | `quadruped_arachnid`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_magma_spitter_sheet_v1.png` |
| 小怪 6 | **廢鐵盾衛** | `mob_scrap_guard` | `humanoid`（VAT，不對稱，兩張） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_scrap_guard_sheet_a_v1.png`、`_sheet_b_v1.png` |
| 頭目 1 | **熔爐監工** | `mini_forge_warden` | `boss`（`humanoid` 骨架） | 25k～40k／2K | `art_source/ref3d/boss/mini_forge_warden_sheet_v1.png` |
| 頭目 1 武器 | 燒紅鍛造巨錘、巨鍊鉤爪 | `mini_forge_warden_hammer`、`_hook` | 手持（右／左） | 各 3.5k～6k／1～2K | `art_source/ref3d/boss/mini_forge_warden_hammer_sheet_v1.png`、`_hook_sheet_v1.png` |
| 頭目 2 | **瘋狂爆破師** | `mini_mad_sapper` | `boss`（`humanoid` 骨架，不對稱，兩張） | 25k～40k／2K | `art_source/ref3d/boss/mini_mad_sapper_sheet_a_v1.png`、`_sheet_b_v1.png` |
| 頭目 3 | **熔岩鑽探機甲** | `mini_magma_drill` | `boss`（機械剛體骨架，**分兩件**） | 25k～40k／2K | `art_source/ref3d/boss/mini_magma_drill_chassis_sheet_v1.png`、`_drill_sheet_v1.png` |
| 頭目 4 | **失控礦車長** | `mini_cartmaster` | `boss`（`humanoid` 骨架＋礦車剛體，**分件**） | 25k～40k／2K（合計） | `art_source/ref3d/boss/mini_cartmaster_<part>_sheet_v1.png` |
| 災主 | **赤鐵鍛造主・德瓦林執念** | `boss_dvalinn_shade` | `boss` + `is_multipart_boss`（**分件組裝**） | 30k～45k／2K | `art_source/ref3d/boss/boss_dvalinn_shade_<part>_sheet_v1.png` |

---

### 生成與使用方式

- **每段 ```text 直接整段貼上**（已含通用段落）。nano banana 3：寬 16:9、最高解析度、一次一張；不合就重生，不要局部修圖。
- **兩張 2 視角圖**：先生 `_sheet_a`，生 `_sheet_b` 時上傳 `_sheet_a`。
- **配件與武器**：先生本體並定稿，再生它的武器或配件，生成時上傳本體定稿圖當比例參考（提示詞裡已寫明不畫本體）。
- **一般怪手上的東西**：第一章的小怪都空手；這章礦工的鶴嘴鋤是辨識重點，所以分開生，在 Blender 併進右手再烘 VAT。其他小怪的招牌物件（火藥桶、鉤鍊輪、盾）直接長在身上，一體生成。
- **版本**：重生的把 `v1` 改成 `v2`，舊的留著。
- **新 ID**：`mob_dvergr_miner_pick`、`mini_forge_warden_hammer`／`_hook`、`mini_magma_drill_chassis`／`_drill`、`mini_cartmaster` 的部件、`boss_dvalinn_shade` 的部件，請一併登記到 `02-naming.md`。

---

### 一、小怪（6 隻｜一般怪 MultiMesh + VAT，一體成形生成）

#### 1. 狂化侏儒礦工（`mob_dvergr_miner`）— 人形 `humanoid` 【Tripo】

> 存至：`art_source/ref3d/mob/mob_dvergr_miner_sheet_v1.png`（A-Pose 空手；這章數量最多的怪，紅色頭燈是最遠就能認出的記號）。頭盔「歪掉」留給動畫去做，參考圖保持置中對稱。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Berserk Dvergr Miner, a frenzied underground dwarf miner from a giant lava mine, 1.35 meters tall and extremely stocky. Monolithic one-piece humanoid mesh in a clean A-pose, empty hands with separated thick fingers, short sturdy legs with feet flat on the ground.
Design details:
- Very wide barrel chest, huge forearms, short thick legs; the body is almost as wide as it is tall.
- Enormous soot-dark auburn beard that reaches below the knees, sculpted as two thick solid braids bound with iron rings (NO wispy strands), the braids hanging straight down in front of the legs with a clear gap between them.
- Dented riveted iron mining helmet with a small round oil lamp fixed at the center of the brow, its glass glowing hot red (the clearest readable mark from a 55-degree top-down camera).
- Small fierce glowing red eyes under bushy brows set in solid clumps.
- Scorched leather work vest over a sooty wool shirt with rolled sleeves, a thick leather apron to the knees, wide belt with a solid iron ore pouch, heavy iron-capped boots.
- Coal dust and orange ember specks on shoulders and boots.
- No handheld pickaxe (made separately), no dangling chains, no smoke.
```

#### 1-1. 礦工的重鶴嘴鋤（`mob_dvergr_miner_pick`） 【Blender】

> **做法**：不生圖，鶴嘴鋤是簡單硬物，AGY 照下面英文建（原點 `grip_center`）。

> 不用生圖（原點設於 `grip_center`，併進礦工右手後再烘 VAT）。上傳礦工定稿圖當比例參考。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Model orientation: upright (pick head at the TOP, handle end pointing straight DOWN).
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Heavy Dwarven Mining Pickaxe, a crude oversized two-handed pick about 1.35 meters long.
Design details:
- Thick dark wrought-iron double pick head: one blunt chisel point and one heavy curved spike, both chipped and stained with dried orange slag.
- Thick straight ash-wood haft with iron bands near the head and a worn leather grip wrap (clear cylindrical grip for hand placement).
- Chunky proportions with thick bevels (no razor-thin edges), NO glow, NO particles.
```

---

#### 2. 熔渣甲蟲（`mob_slag_beetle`）— 六足 `quadruped_arachnid` 【Tripo】

> 存至：`art_source/ref3d/mob/mob_slag_beetle_sheet_v1.png`（六腳分開站穩，方便綁骨；「縮成鐵球翻滾」靠 VAT 收腳動作，滾動段若效果不好可另做一顆實心球換模）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, heavy forged-iron and slag PBR materials, matte surfaces, original design.

Subject: Slag Beetle, a giant armored cave beetle that lives in the slag heaps of a dwarven lava mine, 1.0 meter tall and 1.7 meters long. Neutral standing pose with all six thick legs straight, well-separated and planted flat on the ground (clear gaps between every leg for clean 3D rigging).
Design details:
- Heavy domed shell made of overlapping dark wrought-iron plates with hammered forge-pattern texture and raised rivet-like bumps, rust-red edges.
- The seams between the shell plates glow white-hot to molten orange, like cooling slag (strong readability from a 55-degree top-down camera).
- Short blunt head with two thick curved iron mandibles, small glowing orange eyes.
- Thick armored legs with solid blocky joints and stubby claw tips; underside of dark basalt-grey chitin.
- Completely solid geometry: NO steam, NO smoke, NO thin antennae, NO floating parts.
```

---

#### 3. 火藥桶傀儡（`mob_keg_puppet`）— 人形 `humanoid` 【Tripo】

> 存至：`art_source/ref3d/mob/mob_keg_puppet_sheet_v1.png`。設定是「雙手抱著火藥桶」，但參考圖要 A-Pose，所以把桶用鐵箍**固定在胸腹前**、雙手張開；抱桶的樣子交給動畫。引信做成短而粗的實心繩頭。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered wood, iron and brass PBR materials, matte surfaces, original design.

Subject: Powder-Keg Puppet, a squat clockwork puppet built by mad dwarf engineers from wood and iron, 1.3 meters tall. Monolithic one-piece mesh in a clean A-pose, arms spread at 45 degrees, empty three-fingered iron hands with separated fingers, short legs with flat round iron feet on the ground.
Design details:
- Barrel-shaped wooden torso held by iron hoops, a small round wooden head with a painted crude face, two round glass eye-lenses glowing dull orange, and a brass wind-up key set firmly into the upper back.
- A huge black-powder keg, wider than the puppet's body, locked to the front of its chest and belly by two thick iron brackets; the keg is dark oak with rusty iron hoops and a stenciled crude rune mark.
- A short thick fuse stub on top of the keg with a glowing ember tip (solid, no sparks).
- Jointed wooden limbs with iron ball-joint elbows and knees, scorched wood edges.
- No sparks, no smoke, no loose ropes, no thin parts.
```

---

#### 4. 鐵鏈抓捕手（`mob_chain_catcher`）— 人形 `humanoid`，不對稱兩張 【Tripo】

> 存至：`art_source/ref3d/mob/mob_chain_catcher_sheet_a_v1.png`（正面＋左側面）與 `_sheet_b_v1.png`（背面＋右側面）；生 B 時上傳 A。甩出的鐵鍊由投射物系統畫，模型上只有收好的鍊輪。

**A 張（正面＋左側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
FRONT view, SIDE view (facing left edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Chain Catcher, a sly underground dwarf slaver, 1.4 meters tall and stocky. Monolithic one-piece humanoid mesh in a clean A-pose, left hand empty with separated fingers, feet flat on the ground.
Design details:
- Narrow mean face with a hooked nose, sly grin, small glowing amber eyes, and a short forked black beard sculpted as two solid clumps.
- Scorched black leather work suit with riveted iron shoulder caps, a tight leather hood, thick belt with iron rings.
- His RIGHT arm, from elbow to hand, is fitted into a heavy iron chain-wheel gauntlet: a thick round drum on the forearm wound tightly with heavy chain links, and a large three-pronged iron hook clamped against the front of the drum. In the FRONT view this device is on the left side of the image (his right arm); in the LEFT SIDE view it is mostly hidden behind his body.
- Heavy iron-toed boots, soot and dried slag stains.
- The chain stays fully wound on the drum: NO loose chain, NO dangling links, NO particles.
```

**B 張（背面＋右側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
BACK view, SIDE view (facing right edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

The attached image is the design reference: draw exactly the same subject with the same parts, colors and proportions, seen from the back and from the right side, in the same pose.

Subject: Chain Catcher, the same character as in the attached image.
Design details:
- Same leather hood, riveted shoulder caps, black leather work suit and belt.
- The heavy iron chain-wheel gauntlet is on his RIGHT arm: in the BACK view it is on the right side of the image (his right side, seen from behind); in the RIGHT SIDE view it faces the viewer, showing the wound chain drum and the clamped three-pronged hook clearly.
- Same boots, soot and slag stains.
- NO loose chain, NO dangling links, NO particles.
```

---

#### 5. 熔岩噴吐蟲（`mob_magma_spitter`）— 四足 `quadruped_arachnid` 【Tripo】

> 存至：`art_source/ref3d/mob/mob_magma_spitter_sheet_v1.png`（無翼地底幼火蜥；鑽地的碎石隆起與熔岩池都是特效，不畫在模型上）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, rocky scale and magma PBR materials, matte surfaces, original design.

Subject: Magma Spitter, a young wingless underground fire-lizard, 1.0 meter tall and 1.8 meters long including the tail. Neutral standing four-legged pose with all four legs straight, well-separated, and clawed feet planted flat on the ground (clear gap between front/back and left/right legs for clean 3D rigging).
Design details:
- Low heavy lizard body covered in rough dark-red rock scales like cooled lava crust, with thin glowing orange cracks between the scales.
- A huge swollen throat sac under the jaw, round like a balloon, its thin stretched skin glowing bright molten orange from inside (the most readable feature from a 55-degree top-down camera).
- Blunt shovel-shaped snout for digging, small glowing yellow eyes, a row of short thick rock spikes along the spine.
- Thick digging claws on the front feet; thick tapered tail held straight back, clear of the hind legs.
- NO wings, NO lava drips, NO smoke, NO floating rocks.
```

---

#### 6. 廢鐵盾衛（`mob_scrap_guard`）— 大型機偶 `humanoid`，不對稱兩張 【Tripo】

> 存至：`art_source/ref3d/mob/mob_scrap_guard_sheet_a_v1.png`（正面＋左側面）與 `_sheet_b_v1.png`（背面＋右側面）；生 B 時上傳 A。盾焊死在左臂上，跟身體一起生成。

**A 張（正面＋左側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
FRONT view, SIDE view (facing left edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, riveted scrap-iron PBR materials, matte surfaces, original design.

Subject: Scrap Shield Guard, a 3.0-meter hulking automaton that mad dwarf engineers welded together from mine scrap, a slow walking iron wall. Monolithic one-piece mesh in a clean A-pose, arms held out from the body, heavy flat feet on the ground.
Design details:
- Massive boxy torso of mismatched riveted iron plates, old mine-cart panels and boiler pieces, with crude glowing orange weld seams.
- Small dome head sunk between huge shoulders, one wide horizontal eye slit glowing furnace orange.
- Its LEFT arm ends in a giant forged-iron tower shield welded on permanently, wider than a door and taller than the guard's torso, covered in rivets, dents and scorch marks. In the FRONT view the shield is on the right side of the image (its left arm), held out to the side so the body stays visible.
- Its RIGHT arm is a thick piston arm ending in a heavy three-fingered iron claw hand.
- Stubby pillar legs with wide iron feet; rust streaks and coal dust.
- NO steam, NO loose pipes or wires, NO chains, NO particles.
```

**B 張（背面＋右側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
BACK view, SIDE view (facing right edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, riveted scrap-iron PBR materials, matte surfaces, original design.

The attached image is the design reference: draw exactly the same subject with the same parts, colors and proportions, seen from the back and from the right side, in the same pose.

Subject: Scrap Shield Guard, the same automaton as in the attached image.
Design details:
- Same mismatched riveted plates and glowing weld seams; a small furnace hatch on the upper back with a glowing grate.
- The giant welded tower shield is on its LEFT arm: in the BACK view it is on the left side of the image (its left side, seen from behind), showing the shield's riveted inner bracing; in the RIGHT SIDE view the shield is hidden behind the body and the thick piston arm with the iron claw hand faces the viewer.
- Same pillar legs, rust streaks and coal dust.
- NO steam, NO loose pipes or wires, NO chains, NO particles.
```

---

### 二、頭目（4 隻｜獨立 `BossView` `Skeleton3D`，25k～40k 面、2K 單圖集）

#### 7. 熔爐監工（`mini_forge_warden`）— 重裝人形頭目 【Tripo】

> 存至：`art_source/ref3d/boss/mini_forge_warden_sheet_v1.png`（A-Pose 空手；巨錘掛 `socket_hand_r`、鉤爪掛 `socket_hand_l`，兩件另生）。面罩「噴火」用特效，模型只做發光的噴口。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, heavy forged-iron and scorched leather PBR materials, matte surfaces, original design.

Subject: Forge Warden, a 4.0-meter brutal overseer of a dwarven lava forge, an oppressive giant with dwarf-like proportions. Clean A-pose, empty hands with separated thick fingers, heavy boots flat on the ground.
Design details:
- Huge rounded shoulders and a thick neck, massive forearms covered in burn scars.
- A heavy welding iron face mask covering the whole face, with a narrow glowing orange eye slit and two short round flame vents on the cheeks glowing white-hot inside.
- Thick braided soot-black beard sculpted as one solid mass coming out under the mask, bound with iron rings.
- A heavy riveted iron apron covering chest to knees over a scorched leather harness, iron shoulder plates, thick leather forearm guards.
- Wide war-belt with solid iron tools fixed flat to it; heavy iron-capped boots.
- Glowing orange cracks in the apron where it was struck by hot metal; coal dust on the shoulders for 55-degree top-down readability.
- No handheld hammer or hook (made separately), no loose chains, no fire or smoke particles.
```

##### 7-1. 燒紅鍛造巨錘（`mini_forge_warden_hammer`） 【Blender＋參考圖】

> 存至：`art_source/ref3d/boss/mini_forge_warden_hammer_sheet_v1.png`（原點 `grip_center`，掛 `socket_hand_r`）。上傳監工定稿圖當比例參考。

```text
Reference sheet for 3D modeling. One single weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation (hammer head at the TOP, handle end pointing straight DOWN), same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image ONLY as the scale reference. Do NOT draw the warden or any hands.

Subject: Red-Hot Forging Greathammer, a two-handed forge hammer about 2.4 meters long, sized for the 4-meter Forge Warden.
Design details:
- Huge rectangular iron hammer head with a flat striking face on one side and a short blunt wedge on the other; the striking face glows red-hot to orange, fading to dark iron toward the middle.
- Thick iron-banded haft with a leather-wrapped grip (clear cylindrical grip) and a heavy round iron pommel.
- Hammered texture, chunky proportions, thick bevels; NO sparks, NO smoke, NO hands.
```

##### 7-2. 巨鍊鉤爪（`mini_forge_warden_hook`） 【Blender＋參考圖】

> 存至：`art_source/ref3d/boss/mini_forge_warden_hook_sheet_v1.png`（原點 `grip_center`，掛 `socket_hand_l`）。甩出去的十公尺鐵鏈由特效畫，模型只有收在把手上的一捆鍊。

```text
Reference sheet for 3D modeling. One single weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation (hook at the TOP, handle end pointing straight DOWN), same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached image ONLY as the scale reference. Do NOT draw the warden or any hands.

Subject: Great Chain Hook-Claw, a one-handed grappling weapon about 1.4 meters long, sized for the 4-meter Forge Warden.
Design details:
- A massive four-pronged iron grappling claw at the top, thick curved prongs with blunt tips.
- Below it a short thick iron handle with a leather grip (clear cylindrical grip), and a heavy coil of thick chain wound tightly around a drum just below the claw.
- Dark iron with rust and soot; chunky solid geometry, NO loose chain links, NO hands, NO particles.
```

---

#### 8. 瘋狂爆破師（`mini_mad_sapper`）— 駝背人形頭目，不對稱兩張 【Tripo】

> 存至：`art_source/ref3d/boss/mini_mad_sapper_sheet_a_v1.png`（正面＋左側面）與 `_sheet_b_v1.png`（背面＋右側面）；生 B 時上傳 A。護目鏡一大一小是招牌，所以用兩張。拋出去的小火藥桶是投射物，可在 Blender 用圓柱做，不另生參考圖。

**A 張（正面＋左側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
FRONT view, SIDE view (facing left edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, scorched leather, wood and brass PBR materials, matte surfaces, original design.

Subject: Mad Sapper, a 3.0-meter hunchbacked dwarf demolition maniac. Clean A-pose with a strongly hunched back, empty hands with separated long fingers, feet flat on the ground.
Design details:
- Wild cracked grin showing gap teeth, singed eyebrows, a short scorched beard sculpted as solid singed clumps.
- Mismatched brass goggles pushed crooked on the nose: one huge round lens over his RIGHT eye and one small lens over his LEFT eye, both glowing faint orange. In the FRONT view the big lens is on the left side of the image.
- A heavy wooden back-rack strapped over the hunch, packed with six small black-powder kegs in two neat rows and coiled thick fuse cords, all fixed firmly to the rack.
- Scorched leather jerkin covered in burn holes, bandolier of solid brass fuse tins across the chest, thick leather gloves, patched trousers, heavy boots.
- Soot smears and orange ember burns on the hands and sleeves.
- No sparks, no smoke, no loose ropes, no thin dangling fuses.
```

**B 張（背面＋右側面）**

```text
Reference sheet for 3D modeling. One single subject shown exactly two times side by side, from left to right:
BACK view, SIDE view (facing right edge). Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, scorched leather, wood and brass PBR materials, matte surfaces, original design.

The attached image is the design reference: draw exactly the same subject with the same parts, colors and proportions, seen from the back and from the right side, in the same pose.

Subject: Mad Sapper, the same character as in the attached image.
Design details:
- The wooden back-rack with six small powder kegs in two rows and coiled fuse cords is fully visible in the BACK view, strapped firmly over the hunch.
- In the RIGHT SIDE view the huge round goggle lens over his right eye faces the viewer.
- Same scorched leather jerkin with burn holes, brass fuse-tin bandolier, gloves, patched trousers and boots.
- No sparks, no smoke, no loose ropes, no thin dangling fuses.
```

---

#### 9. 熔岩鑽探機甲（`mini_magma_drill`）— 履帶機械頭目，分兩件 【Blender＋參考圖（機械，不走 Tripo）】

> 履帶、鑽頭都是硬邊機械，Tripo 做不準；兩張圖交 AGY 在 Blender 建，骨架照 `BossView` 規格綁。

> 機身與鑽頭分開生，鑽頭在遊戲裡要自轉（剛體骨架上一根旋轉骨），履帶用貼圖捲動。生鑽頭時上傳機身定稿圖。
> 1. 機身：`art_source/ref3d/boss/mini_magma_drill_chassis_sheet_v1.png`
> 2. 螺旋鑽頭：`art_source/ref3d/boss/mini_magma_drill_drill_sheet_v1.png`

##### 9-A. 機身（`mini_magma_drill_chassis_sheet_v1.png`） 【Blender＋參考圖】

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, heavy riveted iron, brass and soot PBR materials, matte surfaces, original design.

Subject: Magma Drill Mech, chassis only (WITHOUT the drill bit, which is made separately). A giant dwarven steam-powered tracked drilling machine, 4.5 meters tall and 5.5 meters long, seen with its front facing the viewer in the FRONT view.
Design details:
- Two wide heavy iron caterpillar tracks on the left and right with thick blocky tread plates and large road wheels.
- A tall armored boiler body of riveted dark iron and brass plates between the tracks, with glowing orange furnace grates on the sides.
- At the front, a heavy round iron mounting hub, 2.6 meters across, where the drill bit will attach; the hub face is empty and flat.
- Two tall soot-blackened chimneys at the back, open at the top; a small armored driver's cabin with a narrow glowing slit on top.
- Thick armor skirts over the tracks, scorch marks and dried lava on the lower plates.
- Solid geometry only: NO smoke, NO steam, NO drill bit, NO loose pipes.
```

##### 9-B. 赤紅螺旋鑽頭（`mini_magma_drill_drill_sheet_v1.png`） 【Blender＋參考圖】

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view (looking straight at the drill tip), SIDE view (drill tip pointing to the left edge), BACK view (the flat mounting plate). Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, heavy forged-iron PBR materials, matte surfaces, original design.

Use the attached image ONLY as the scale and position reference: the drill fits the 2.6-meter mounting hub at the front of the machine. Do NOT draw the machine.

Subject: Red-Hot Spiral Drill Bit, a giant conical drill bit 2.6 meters across at the base and about 3 meters long.
Design details:
- Thick spiral iron flutes winding to a blunt point, with heavy carbide teeth riveted along the spiral edges.
- The tip and the front third glow white-hot to bright orange, fading to dark heat-blued iron toward the base.
- A flat round mounting plate at the base with large bolts.
- Thick solid spirals (no thin blades), NO sparks, NO smoke.
```

---

#### 10. 失控礦車長（`mini_cartmaster`）— 侏儒＋巨型礦車，分件 【分件：車走 Blender＋參考圖、人走 Tripo】

> 侏儒（人形骨架）站在礦車車頭，礦車是剛體部件；全高 3.8 m、長 4.5 m。先生礦車，再生侏儒（上傳礦車圖當比例參考），最後生手持物。技能「幽靈礦車」可直接沿用這台礦車加幽靈 Shader。
> 1. 礦車：`art_source/ref3d/boss/mini_cartmaster_cart_sheet_v1.png`
> 2. 侏儒車長：`art_source/ref3d/boss/mini_cartmaster_body_sheet_v1.png`
> 3. 黃銅警鈴（`socket_hand_l`）＋巨鐵鍬（`socket_hand_r`）：`art_source/ref3d/boss/mini_cartmaster_props_sheet_v1.png`

##### 10-A. 改裝重裝鐵礦車（`mini_cartmaster_cart_sheet_v1.png`） 【Blender＋參考圖】

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, heavy riveted iron and soot PBR materials, matte surfaces, original design.

Subject: Armored Runaway Mine Cart, a truck-sized dwarven iron ore cart, 4.5 meters long and about 2.2 meters tall, sitting on rail wheels, seen with its front facing the viewer in the FRONT view.
Design details:
- A deep box-shaped iron hopper reinforced with thick riveted bands, heaped with glowing coal and ore lumps sculpted as one solid mass.
- A flat iron standing platform at the front edge, with a low railing, where the driver stands.
- A heavy iron ram plate on the front, dented and scorched; a small glowing red lamp on each front corner.
- Four large flanged iron rail wheels with thick spokes and a heavy undercarriage.
- NO driver, NO rails under it, NO smoke, NO sparks, NO chains.
```

##### 10-B. 侏儒車長本體（`mini_cartmaster_body_sheet_v1.png`） 【Tripo】

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Use the attached cart image ONLY as the scale reference: the dwarf stands on its front platform, and together with the cart the whole boss is about 3.8 meters tall. Do NOT draw the cart.

Subject: Runaway Cartmaster, a cackling dwarf mine-cart captain, 1.6 meters tall, extremely broad and stocky. Monolithic one-piece character mesh in a clean A-pose, empty hands with separated fingers, boots flat on the ground.
Design details:
- Laughing wide-open mouth, red-veined nose, bushy brows, and a huge forked ginger beard sculpted as two thick solid braids with brass rings.
- A riveted iron conductor's cap with a brass badge and a short brim, round brass goggles resting on the cap.
- A heavy oil-stained leather coat cut short at the hip, iron shoulder plates, a thick belt with a solid brass whistle fixed flat to it.
- Thick leather gloves, coal-dust stained trousers, heavy iron-soled boots.
- No handheld bell or shovel (made separately), no loose chains, no particles.
```

##### 10-C. 黃銅警鈴與巨鐵鍬（`mini_cartmaster_props_sheet_v1.png`） 【Blender】

> **做法**：不生圖，警鈴和鐵鍬是簡單硬物，AGY 照下面英文建。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Objects:
- LEFT, Brass Alarm Bell: a large dented brass hand bell about 0.5 meters tall, bell mouth pointing DOWN, with a thick iron-banded wooden handle on top (clear cylindrical grip) and a solid clapper visible inside the mouth.
- RIGHT, Giant Iron Shovel: a coal shovel about 1.8 meters long, blade at the BOTTOM and handle at the TOP, with a wide thick iron blade full of dents and glowing coal dust, a thick wooden haft with iron bands, and a D-shaped iron grip at the top.
- Chunky proportions with thick bevels; NO sparks, NO smoke, NO hands.
```

---

### 三、第二章災主（1 隻｜複雜災主採「分部件生成再組裝」`is_multipart_boss`）

#### 11. 赤鐵鍛造主・德瓦林執念（`boss_dvalinn_shade`） 【Tripo 分件，戰錘走 Blender】

> **災主背景（對齊 `story.md`）**：坐鎮深淵高台鍛爐、守著熔角秘密的侏儒鍛造宗師殘念，由流動黃金盧恩與赤鐵重鎧構成的熔金巨像（身高約 `5.5 m`），雙手各握一柄比人還高的鍛造戰錘。打倒後首通給第 2 頁【盧恩殘頁】。
> **分部件組裝策略（同第一章厄斯克）**：拆 3 件各自生成 → Blender 對齊 → 綁到同一骨架：
> 1. **主軀體與赤鐵重鎧**（`art_source/ref3d/boss/boss_dvalinn_shade_body_sheet_v1.png`）
> 2. **熔金宗師冠盔＋巨型肩甲**（`art_source/ref3d/boss/boss_dvalinn_shade_crown_pauldrons_sheet_v1.png` — 上傳主軀體圖作為比例參考）
> 3. **鍛造戰錘**（`art_source/ref3d/boss/boss_dvalinn_shade_hammer_sheet_v1.png` — 同一把錘子用兩次，分別掛 `socket_hand_r` 與 `socket_hand_l`，省一張圖與一份面數）

##### 部件 11-A：主軀體與赤鐵重鎧（`boss_dvalinn_shade_body_sheet_v1.png`） 【Tripo】

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, high-detail red-iron and molten-gold PBR materials, matte surfaces, original design.

Subject: Dvalinn's Shade (base body and core armor, WITHOUT crown helm, WITHOUT oversized pauldrons, and WITHOUT weapons, which will be made as separate pieces). A towering 5.5-meter colossus formed from the lingering will of a legendary dwarf master smith: dwarf proportions scaled up to giant size, extremely broad and heavy. Clean A-pose, bare head, empty armored hands with separated thick fingers, massive armored feet flat on the ground.
Design details:
- The body is made of flowing molten gold that glows warm yellow-orange, visible through the gaps of heavy dark red-iron armor; gold Norse rune lines run across the armor like veins of liquid metal.
- Stern old dwarf face of solid cast gold with deep-set white-hot eyes; an enormous beard of molten gold sculpted as three thick solid braids bound with red-iron rings, reaching the belt (NO thin strands, NO drips).
- Thick red-iron breastplate with hammered knotwork relief and a round forge-furnace grate at the center of the chest glowing white-hot.
- Smooth close-fitting red-iron shoulder bases (ready for separate pauldrons) and heavy riveted gauntlets.
- Wide war-belt with a huge cast-gold anvil-shaped buckle; layered red-iron tassets over a heavy chainmail skirt; thick armored greaves.
- Solid, thick geometry throughout; NO cape, NO floating runes, NO lava drips, NO weapons, NO helmet.
```

##### 部件 11-B：熔金宗師冠盔與巨型肩甲（`boss_dvalinn_shade_crown_pauldrons_sheet_v1.png`） 【Tripo】

> 生成時請同時上傳 `boss_dvalinn_shade_body_sheet_v1.png` 作為比例對齊依據。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate red-iron and molten-gold PBR materials, matte surfaces, original design.

Use the attached base-body image ONLY as the exact scale and position reference. Do NOT draw the body, face, beard, neck, or armor underneath. Draw ONLY the separate crown helm and the paired heavy shoulder pauldrons floating in their exact wearing positions on an invisible colossus.

Design details:
- Crown helm: a heavy open-face red-iron master smith's helm shaped like a crown of anvil horns, with a raised gold rune band around the brow and a broad flat crest like a forge chimney cap; white-hot glowing cracks along the rune band. The helm sits above the ears and leaves the face and beard fully open. Hollow underside opening.
- Paired heavy pauldrons: massive layered red-iron shoulder plates shaped like stacked anvil blocks, edged with thick cast-gold trim and engraved with glowing gold rune lines; thick riveted collar guards that frame the neck without touching the helm.
- Solid, thick sculpted metal suitable for clean 3D reconstruction; NO thin spikes, NO chains, NO flame particles.
```

##### 部件 11-C：鍛造戰錘（`boss_dvalinn_shade_hammer_sheet_v1.png`） 【Blender＋參考圖】

> 匯出為獨立武器道具，原點設於 `grip_center`；左右手各掛一把同模型。

```text
Reference sheet for 3D modeling. One single weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation (hammer head at the TOP, handle end pointing straight DOWN), same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Master Forging War Hammer, a 2.6-meter two-handed war hammer, taller than a man, sized for the 5.5-meter Dvalinn's Shade.
Design details:
- A massive octagonal red-iron hammer head with two flat striking faces, each face inlaid with a glowing gold rune circle; heavy cast-gold bands where the head meets the haft.
- Thick red-iron haft wrapped in gold rune bands, a leather-wrapped grip (clear cylindrical grip), and a heavy anvil-shaped gold pommel.
- Molten gold glowing in the engraved lines; thick bevels, chunky solid geometry; NO sparks, NO smoke, NO hands.
```
