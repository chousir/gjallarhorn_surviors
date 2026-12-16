# 標題畫面、選角背景、載入圖與遊戲圖示 參考圖 Prompt 規劃書（WP8.6，5 張）

> 階段 8 WP8.6 用。依據：`docs/plans/phase-08-art-2d-audio.md` WP8.6（標題畫面以 `assets/branding/` 的 Logo 為中心、遊戲圖示）、`ui/main/front_end.gd`（標題 → 選角 → 創角）、`autoload/session.gd`（換場：前台 → 主城 → 遠征 → 主城）、`hub_gjallarhold.md`（世界觀與 B 全城鳥瞰、D-1 盟誓大殿、D-7 號角紀念碑）、`map01_ashen_marches.md`、`map02_nidavellir_deeps.md`（場景、頭目、災主）、`player_samples.md` 全身圖 26～29（劍士、法師造型）。
> 使用者 2026-12-13 確認：**5 張**。回主城的過場**沿用主城 B 全城鳥瞰**（`hub_gjallarhold_aerial_v1.png`），不另外生。結算畫面蓋在變暗的戰場上，不用配圖。以後每多一張地圖，加一張載入圖。
> 使用者要求：**每張都要寫實、震撼，符合本案風格與實際內容**（建築、角色、怪物都照已定的設計，不自己發明）。

> **做法：【2D】**　只生圖、不建模。Gemini 一次一張，16:9（圖示 1:1）。

## 檔案存放位置

原始圖放 `%EG_ART_SOURCE%/concept/screens/<ID>_v1.png`；遊戲用的放 `assets/ui/screens/`（圖示放 `assets/branding/`）。下面的 ID 是【提案】，你同意後在 `02-naming.md` 登記。

| # | 內容 | ID | 比例 | 用在 | 可附圖 |
| --- | --- | --- | --- | --- | --- |
| 1 | 標題主視覺 | `screen_title_keyart` | 16:9 | 標題畫面背景 | 主城 B 鳥瞰、D-7 號角紀念碑三視圖、全身圖 26 男劍士、29 女法師、Logo |
| 2 | 選角、創角背景 | `screen_charselect_hall` | 16:9 | 選角、創角畫面 | 1 定稿、D-1 盟誓大殿三視圖 |
| 3 | 灰燼邊疆 載入圖 | `screen_loading_ashen_marches` | 16:9 | 進第一章前 | 1 定稿、場景 01、05、06 定稿、災主厄斯克三件定稿、全身圖 26 |
| 4 | 尼達維勒深淵 載入圖 | `screen_loading_nidavellir_deeps` | 16:9 | 進第二章前 | 1 定稿、場景 01、02、04 定稿、災主德瓦林執念三件定稿、全身圖 29 |
| 5 | 遊戲圖示（第 2 版） | `app_icon` | 1:1 | 桌面、工作列、視窗標題 | Logo |
| — | 回主城過場 | 沿用 `hub_gjallarhold_aerial_v1.png` | 16:9 | 從遠征回主城、從前台進主城 | （已有，不生） |

> 「可附圖」裡還沒生的就不附，提示詞本身已寫清楚造型。重生的版本把 `v1` 改 `v2`，舊的留著。

## 生成方式

1. **先生 1 標題主視覺**：它定全部過場的光線、色調與寫實程度。生好先給我看，**你確認**後，2～4 都上傳 1 的定稿，貼「參考圖那一句」。
2. 1～4 每張先貼「共用段」，再貼該張的段落。5 圖示不貼共用段，用它自己的段落。
3. 畫面上要留給介面的地方（Logo、按鈕、角色清單、提示文字與載入條）各段都寫了，**那些地方要暗、要平靜、細節少**，介面疊上去才看得清楚。
4. 不要在提示詞裡加任何現有遊戲、作品或畫家的名字。
5. 生好後 Claude 會：
   - 疊上 Logo、按鈕、提示文字截圖給你看。
   - 標題圖加飄灰、餘燼、霧的流動，以及天上號角回音光環的緩慢脈動，讓畫面有動態。
   - 載入圖下方加半透明暗條，放提示文字和載入條（照 `ui_theme_parts.md` 的石刻風格）。
   - 選角圖上擺遊戲裡的 3D 角色。

## Logo 的處理（不用生圖）

`assets/branding/logo_source.jpg`：金色鑲寶石的號角配白色翅膀，下面是黑色的「ECHO OF GJALLARHORN」與「THE LAST ALLIANCE」，**白底**。放到暗色背景上時，Claude 會把白底去掉，標題字改成淺金色並加暗色陰影，號角與翅膀保持原色。所以 1 的上方中央要留一塊夠暗、夠平靜的天空。

## 光線與色調規則（1～4 都照這個）

| 項目 | 規則 |
| --- | --- |
| 世界觀 | 號角吹響後世界卡在「永恆黃昏」：太陽只剩地平線一點暗琥珀，灰燼飄在空中不落下 |
| 主色 | 藍灰冷陰影、灰燼霧；暖光只來自火（火盆、熔爐、熔岩、餘燼）和號角的金色 |
| 震撼感 | 用尺度：巨大的山壁、遼闊的荒原或洞窟、遠處巨大的災主剪影，角色小 |
| 寫實 | 電影級寫實 CG，有大氣透視、體積光、真實材質；不要卡通、插畫筆觸或油畫感 |
| 角色 | 只用已定的造型：男劍士（鋼胸甲、灰狼毛領、中藍色布料、鳶形盾、單手劍、開面鋼盔）、女法師（中藍色長法袍、寬簷法師帽、木杖頂端淡藍水晶）；從背後或側後方看，不畫正臉特寫 |
| 留白 | 介面要疊的地方暗、平靜、細節少 |
| 禁止 | 圖上不要任何文字、字母、Logo、介面、浮水印 |

---

## 共用段（1～4 貼）

```text
Cinematic key art for an original dark-fantasy Norse action game (not based on any existing game, film or artist). Photorealistic high-end CG, realistic materials and proportions, atmospheric perspective, volumetric light and drifting ash, deep rich shadows; not cartoon, not painterly, not an illustration.
World: after a great war-horn was sounded, the world is trapped in an eternal twilight: the sun is only a dim smudge of dull amber near the horizon behind layers of ash, fine ash hangs in the air without falling, shadows are cold blue-grey, and the only warm light comes from fire, embers, molten metal and gold.
Mood: awe and overwhelming scale, grim but heroic.
The parts of the image named as space for the interface must stay dark, calm and low in detail.
No text, no letters, no logos, no UI, no watermark, no signature.
Wide 16:9 image, highest resolution available.
```

> 參考圖那一句（1 定稿後，2～4 都加在共用段最前面；上傳 1 的定稿，再上傳該段「可附圖」裡已有的）：

```text
Use the first attached image ONLY as the reference for lighting, color palette, atmosphere and level of realism; match it exactly. Use the other attached images only to see what the buildings, characters and creatures look like, and keep their designs exactly. Do not copy the first image's composition.
```

---

## 1. 標題主視覺（`screen_title_keyart`）

> 構圖：從號角堡最上層的盟誓廣場前緣往外看，腳下是五層半圓城一路降到結冰的峽灣，遠方是被灰燼吞沒的世界。天上有號角回音留下的巨大金色光環（標題「Echo」的意思）。
> 介面位置：**上方中央**放 Logo（天空要暗、平靜）；**中央偏下**放「開始、設定、離開」三顆按鈕（那一帶是遠景的灰霧，要平靜）。號角放左下前景，兩位主角放右下，都不能壓到中間。
> 可附圖：主城 B 鳥瞰定稿、D-7 號角紀念碑三視圖、全身圖 26（男劍士）、29（女法師）。Logo 可以附，只用來看號角的金色。

```text
Scene: the view from the front edge of the Oath Plaza, the topmost terrace of Gjallarhold, the last fortress city of the survivors, looking outward and down over the world at eternal twilight.
Composition:
- Lower left foreground, large and partly cut off by the left and bottom edges: the colossal ancient bronze war-horn monument of the plaza, a great curved horn of dark weathered bronze with a green patina and four broad riveted bands, a deep jagged crack along its side, resting on carved granite cradles on a stepped round granite plinth, its wide bell mouth curving upward. A brazier beside it burns with warm orange fire, its light catching the bronze.
- Lower right, on the pale grey-white granite paving at the plaza's edge: two heroes seen from behind and slightly to the side, standing side by side and looking out over the world, small against the view (about one fifth of the image height). On the left a Norse swordsman in a forged-steel cuirass with a grey wolf-fur collar ruff, layered steel scale pauldrons, mid-blue cloth panels, an open-face riveted steel helmet, a kite shield of smoke-darkened leather with an iron rim on his left arm and a one-handed sword lowered in his right hand. On the right a Norse woman mage in a long heavy mid-blue wool robe with dark-gold knotwork embroidery, a wide-brimmed mid-blue mage hat, and a tall gnarled wooden staff topped with a pale-blue crystal held upright. Warm brazier light rims their outlines.
- Below the plaza edge, falling away from the viewer: the rest of the half-ring city in five terraced tiers of pale grey-white granite walls and square gate towers, packed with steep dark wooden roofs with carved dragon-head gables and a few small warm window lights, frost and ash on every roof, a zigzag road climbing through staggered gates, down to a frozen fjord of cracked grey ice and a stone harbor wall, with dark pine slopes on both sides.
- Beyond the fjord, filling the middle distance: an endless ash-covered world of grey hills, dead forests and broken ridges fading into thick ash haze, with a few far fires glowing faintly.
- Sky, filling the upper half: a vast, heavy sky of layered ash clouds; the sun is a dim smudge of dull amber low on the horizon. Across the clouds, a colossal faint golden ring of light spreads slowly outward from far away, like the echo of the horn still travelling around the world, with a second fainter ring behind it.
Space for the interface: the upper center of the sky stays dark, calm and low in detail for the game logo; the band just below the middle of the image, over the far hazy distance, stays calm for three menu buttons. Keep the horn and the heroes out of the center.
Mood: the last stand of the living at the edge of the end of the world; vast, silent and heroic.
```

## 2. 選角、創角背景（`screen_charselect_hall`）

> 構圖：盟誓大殿裡面。中央有一座低矮的圓形石台，**台上是空的**，遊戲裡會把 3D 角色擺上去（鏡頭約在胸口高度、微微往上看）。
> 介面位置：**左側三分之一**放角色清單、**右側三分之一**放角色資訊與按鈕（創角時是外觀選項），兩側要暗、平靜；下方中央放「進入」按鈕。
> 可附圖：1 定稿、D-1 盟誓大殿三視圖（只看材質和雕刻風格）。

```text
Scene: inside the Great Oath Hall of Gjallarhold, a vast Norse feasting and oath hall carved partly into a mountain cliff, seen at eye level from the middle of the hall looking toward its far end.
Composition:
- Center, in the lower middle of the image: an empty low round dais of pale grey-white granite, about four meters across, with a ring of carved runes around its edge and two shallow steps. Nothing stands on it. A soft warm light falls on it from above, and the floor around it is clearly readable, ready for a character to stand there.
- Behind the dais, running down the middle of the hall: a long sunken hearth trench with a low fire of glowing embers and small flames, its smoke rising toward a smoke opening high in the roof, where a thin shaft of cold blue-grey twilight comes down through the drifting smoke and ash.
- Both sides: two rows of massive carved timber pillars on granite bases, their surfaces covered in interlaced Norse animal carvings, receding toward the far end; between them, walls of dark vertical timber planks hung with rows of round wooden shields with iron bosses and long dark-red and dark-blue woven banners, all old and worn.
- Above: a towering roof of dark timber beams and rafters with carved dragon heads at the beam ends, disappearing into smoky darkness.
- Far end: a raised high seat of carved dark wood before a wall of rough cliff rock, with two iron braziers burning on either side, and above it a large old bronze horn mounted on the rock.
- The floor: worn granite flagstones, with a few furs and a scattering of ash near the hearth.
Space for the interface: the left third and the right third of the image stay dark, calm and low in detail, with the pillars and shields falling into shadow there; the bottom center below the dais stays calm.
Mood: solemn and sacred, a place where heroes swear their oath before marching out; warm fire against cold twilight.
No people anywhere in the hall.
```

## 3. 灰燼邊疆 載入圖（`screen_loading_ashen_marches`）

> 構圖：從高處的路邊往下看整片灰燼邊疆，男劍士在左下前景背對鏡頭，遠方灰霧裡是災主焦土領主・厄斯克的巨大身影。
> 介面位置：**下方五分之一**放提示文字和載入條，要暗、平靜。
> 可附圖：1 定稿、場景 01 廢村、05 墓地、06 灰泥池定稿、災主厄斯克三件定稿、全身圖 26。

```text
Scene: the Ashen Marches, a burned frontier of farmland and villages swallowed by ash, seen from a low rise at its edge, looking out across it under the eternal twilight.
Composition:
- Lower left foreground, on a worn dirt road at the top of the rise: a Norse swordsman seen from behind, small (about one sixth of the image height): a forged-steel cuirass with a grey wolf-fur collar ruff, layered steel scale pauldrons, mid-blue cloth panels, an open-face riveted steel helmet, a kite shield of smoke-darkened leather with an iron rim on his left arm, a one-handed sword lowered in his right hand. Beside the road, a row of burnt sharpened wooden stakes and a broken fieldstone wall frame the edge of the image.
- Middle ground, spreading out below: an abandoned village of roofless fieldstone farmhouses with charred fallen beams and a round stone well; dead wheat fields burned to grey stubble, cut by broken wooden fences and cart tracks meeting at a crossroads; patches of grey ash mud pools with low grey fog creeping over them; a dry stream bed lined with dead leafless trees; a low hill of grassy barrow mounds crowned by a tall weathered rune tombstone.
- Far distance, half hidden in thick ash haze on a ridge at the upper right: the colossal silhouette of Esk, Lord of the Scorched Earth, a 5.2-meter demon warlord about three times the height of a man, wearing a crown of molten iron and cracked black armor with fire glowing through the cracks, dragging a huge 6-meter charred lava greatsword whose tip scrapes the ground and throws a trail of orange sparks. He is small in the image because he is far away, but clearly enormous, the brightest warm point in the scene apart from scattered embers.
- Sky: low, heavy ash clouds; the dim amber smudge of the sun near the horizon; fine ash and a few glowing embers drifting in the air.
Space for the interface: the bottom fifth of the image stays dark, calm and low in detail (shadowed ground at the foot of the rise).
Mood: a silent, dead land and a distant overwhelming threat; cold grey ash and stone, with the demon lord's fire as the only strong warm accent.
```

## 4. 尼達維勒深淵 載入圖（`screen_loading_nidavellir_deeps`）

> 構圖：從洞窟高處的岩架往下看整個地底礦城，女法師在右下前景，遠方熔爐高台後面是災主赤鐵鍛造主・德瓦林執念的巨大熔金身影。
> 介面位置：**下方五分之一**放提示文字和載入條，要暗、平靜。
> 可附圖：1 定稿、場景 01 軌道調度場、02 熔爐高台、04 水晶礦區定稿、災主德瓦林執念三件定稿、全身圖 29。

```text
Scene: the Nidavellir Deeps, a vast abandoned dwarven mining city deep underground, seen from a high rock ledge at the edge of a colossal cavern.
Composition:
- Lower right foreground, on the rock ledge: a Norse woman mage seen from behind and slightly to the side, small (about one sixth of the image height), in a long heavy mid-blue wool robe with dark-gold knotwork embroidery and a wide-brimmed mid-blue mage hat, holding upright a tall gnarled wooden staff bound with brass rings and topped with a pale-blue crystal that gives off a soft light around her. A rusted iron mine lamp on a timber post at the ledge edge throws a small warm amber pool.
- Middle ground, spreading out below: the cavern floor with a rail yard of iron tracks, switch points and abandoned mine carts; a ruined village of low stone dwarf houses; clusters of large blue-violet crystals glowing coldly in the rock; fields of lava vents and cracks glowing dull orange; timber mine-shaft frames and old wooden cranes.
- Center distance: the Forge Plateau rising from the cavern floor, topped by a great abandoned dwarven forge of dark stone and riveted iron plates with a pyramid-shaped iron-clad roof and a thick round chimney, its furnace mouth glowing dull orange-red; thin falls of molten lava pour down the plateau's sides beside a wide stone staircase.
- Behind the plateau, looming out of the haze: the colossal figure of Dvalinn's Shade, a 5.5-meter giant shaped like a legendary dwarf master smith, its body of flowing molten gold glowing through heavy dark red-iron armor, wearing a molten-gold crown helm and huge pauldrons, holding a great forging war hammer inlaid with glowing gold rune circles. He is far away and partly veiled by haze, but unmistakably enormous, his golden glow lighting the smoke around him.
- Above: the cavern ceiling lost in darkness, with long hanging rock formations and a few chains and broken iron walkways dangling over the void; a thin cold grey-blue haze over everything.
Space for the interface: the bottom fifth of the image stays dark, calm and low in detail (the shadowed face of the ledge).
Mood: a lost underground kingdom, heavy and oppressive; soot black and rusted iron, dull orange lava, cold blue-violet crystal light, and the shade's molten gold as the strongest accent.
```

## 5. 遊戲圖示（`app_icon`）

> 桌面、工作列和視窗標題用。Claude 會縮成 256、128、64、48、32、16 各尺寸，做成 Godot 的 `icon.png` 和 Windows 的 `.ico`。
> 2026-12-13 第 1 版（石刻圓牌加純綠底）使用者覺得簡陋、卡通，改成第 2 版：滿版、寫實的號角特寫，不用圓牌和綠底。
> 可附圖：Logo（只看號角和翅膀的造型與金色）。

```text
A premium square game icon, photorealistic high-end CG, like a cinematic close-up product render. Not cartoon, not flat, not vector, not a badge or a sticker, no medallion, no border.
Subject, filling most of the square and placed slightly diagonal: an ancient sacred Norse war-horn, matching the attached logo's horn. The horn is made of heavy polished gold with real metal weight, deep engraved Norse animal interlace along its curve, thick raised gold bands, and set with small cut rubies and sapphires that catch the light. Its wide bell mouth points toward the upper left. A thin jagged crack runs along its side, glowing faintly from within with molten gold light.
Behind the horn, a pair of large white wings with realistic layered feathers, the tips touched with gold, half open and sweeping upward.
From the bell mouth, a powerful burst of golden light and a visible ring-shaped shockwave of sound ripple outward through drifting ash and embers, as if the horn has just been sounded.
Background: dark stormy ash clouds fading to near black at the edges, filling the whole square, with a soft dark vignette so the gold stands out.
Lighting: dramatic warm key light from the top left, a strong golden rim light along the horn and the wing edges, deep shadows, rich contrast.
Strong, clean silhouette: the horn and wings read clearly even when shrunk to 32 by 32 pixels; no tiny scenery, no thin lines, no clutter around the subject.
No text, no letters, no logo text, no watermark.
Square 1:1 image, highest resolution available.
```

> 生好後 Claude 會在 32×32、16×16 檢查；小尺寸看不清楚時，16 和 32 改用只有號角輪廓的簡化版（從這張裁切、加強對比），大尺寸用原圖。

---

## 不在這份的

- 介面零件與風格：`ui_theme_parts.md`；其他畫面的排版由 Claude Code 照定稿展示圖做。
- 回主城的過場：沿用 `hub_gjallarhold.md` 的 B 全城鳥瞰。
- 第三章以後的載入圖：每張新地圖做好時，照 3、4 的寫法加一張。
- 標題音樂：之後的音樂規劃書。

## 生成後的檢查清單（不合就重生）

- [ ] 圖上沒有任何文字、字母、Logo、介面或浮水印。
- [ ] 寫實電影感，不是插畫或油畫；光線和色調照「光線與色調規則」：冷藍灰陰影、灰燼霧、暖光只來自火與金。
- [ ] 留給介面的地方夠暗、夠平靜：1 上方中央與中央偏下、2 左右兩側與下方中央、3 和 4 的下方五分之一。
- [ ] 建築、角色、災主和已定的設計一致（號角有裂痕、半圓五層城、劍士鳶形盾、法師寬簷帽、厄斯克熔鐵王冠與熔岩大劍、德瓦林執念熔金身體與鍛造戰鎚）。
- [ ] 2 的石台上是空的，整個大殿沒有人。
- [ ] 角色小、從背後看，尺度感夠大；災主在遠處但看得出巨大。
- [ ] 5 寫實不卡通、滿版深色背景；縮到 32×32 還認得出號角和翅膀。
- [ ] 疊上 Logo、按鈕、提示文字後截圖給我看，1920×1080 與 2560×1440 都看。
