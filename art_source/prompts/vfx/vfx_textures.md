# 特效貼圖與序列幀 Prompt 規劃書（WP8.4，26 件）

> 依據：`vfx_pipeline_plan.md`（執行規劃書第 2 版，2026-12-13 同意）、repo `data/skills`、`data/monsters`、`data/combat/elements.json`、phase-08 WP8.4。
> 原則：**共用庫優先**。雜訊、遮罩、光點、衝擊環、光柱、拖尾外形由 Claude Code 用程式產生；網格由 Blender 腳本產生。只有程式做不像的形狀和流體，才在這裡生成。
> 26 件涵蓋全部 21 個技能、異常狀態、每隻怪物與頭目的招式、兩隻災主的專屬招式、場景機關、拾取與升級（對照表在第四節）。

---

## 一、怎麼生、存哪裡

| 類型 | 工具 | 規格 | 存放 |
| --- | --- | --- | --- |
| 貼圖（17 張） | Gemini（Nano Banana 3） | 純黑底白色灰階，1:1 或 21:9，最高解析度 | `%EG_ART_SOURCE%/vfx/inbox/<id>.png` |
| 序列幀影片（9 段） | Gemini（Veo） | 黑底、黑白畫面、固定鏡頭 | `%EG_ART_SOURCE%/vfx/video/<id>.mp4` |

- **全部灰階**：顏色由遊戲的 shader 上，所以同一張霜痕可以給玩家用冰青、給怪物用灰紫；同一段火焰可以給玩家用金橙、給怪物用暗紅。
- **不用透明背景**：黑色就是透明，Claude Code 會把亮度轉成透明度，所以一般 Gemini 就能生，不用去 Flow。
- **Veo 浮水印**：在 Gemini 設定 → Media Watermark 關掉可見浮水印再生。
- Veo 影片長度固定（常見 8～10 秒），prompt 裡寫的秒數只是希望特效本身多長；影片比較長沒關係，Claude Code 只剪特效那一段，再依需要加快、抽成 64 格。
- 生好之後 Claude Code 會：檢查尺寸和灰階、縮到 512 或 1024、可拼接的做無縫處理、影片轉 8×8 序列幀。
- 每段 prompt 都是完整的，整段複製貼上就能生。
- 每次生成時，同一批最好附上前一張已通過的圖當風格參考（第一批的 1 號定好後，其他附 1 號）。

---

## 二、清單與生成順序

| # | ID | 名稱 | 類型 | 批次 |
| --- | --- | --- | --- | --- |
| 1 | `vfx_decal_rune_circle` | 符文法陣 | 貼圖 1:1 | 第一批（首件冰霜新星、案例 A 瞬移） |
| 2 | `vfx_decal_frost_spread` | 地面霜痕 | 貼圖 1:1 | 第一批 |
| 3 | `vfx_tile_ice` | 冰面材質 | 貼圖 1:1 無縫 | 第一批 |
| 4 | `vfx_sheet_ice_shards` | 冰晶碎片表 | 4×4 表 | 第一批 |
| 5 | `vfx_fb_frost_burst` | 霜霧爆散 | Veo | 第一批 |
| 6 | `vfx_sheet_embers` | 火星與餘燼表 | 4×4 表 | 第二批（火系） |
| 7 | `vfx_decal_scorch` | 焦痕 | 貼圖 1:1 | 第二批 |
| 8 | `vfx_decal_magma_pool` | 熔渣池 | 貼圖 1:1 | 第二批 |
| 9 | `vfx_fb_fire_burst` | 火焰爆炸 | Veo | 第二批 |
| 10 | `vfx_fb_flame_loop` | 循環火舌 | Veo | 第二批 |
| 11 | `vfx_sheet_lightning` | 電弧表 | 4×4 表 | 第三批（雷、斬擊、血、符文） |
| 12 | `vfx_strip_streak` | 拖尾斬痕帶 | 貼圖 21:9 無縫 | 第三批 |
| 13 | `vfx_sheet_blood` | 血滴表 | 4×4 表 | 第三批 |
| 14 | `vfx_decal_blood` | 地面血跡 | 貼圖 1:1 | 第三批 |
| 15 | `vfx_sheet_runes` | 盧恩符文表 | 4×4 表 | 第三批 |
| 16 | `vfx_decal_cracks` | 地裂 | 貼圖 1:1 | 第四批（大地與怪物） |
| 17 | `vfx_sheet_smoke` | 煙塵團表 | 4×4 表 | 第四批 |
| 18 | `vfx_fb_dust_impact` | 塵土衝擊 | Veo | 第四批 |
| 19 | `vfx_fb_shadow_smoke` | 暗影煙霧 | Veo | 第四批 |
| 20 | `vfx_strip_telegraph_enemy` | 敵方預警紋帶 | 貼圖 21:9 無縫 | 第四批 |
| 21 | `vfx_strip_telegraph_ally` | 己方預警紋帶 | 貼圖 21:9 無縫 | 第四批 |
| 22 | `vfx_fb_ash_wave` | 灰燼浪 | Veo | 第五批（災主專屬） |
| 23 | `vfx_fb_ash_eruption` | 灰燼噴發柱 | Veo | 第五批（災主專屬） |
| 24 | `vfx_fb_molten_splash` | 熔鐵飛濺 | Veo | 第五批（災主專屬） |
| 25 | `vfx_decal_forge_runes` | 侏儒鍛造符文環 | 貼圖 1:1 | 第五批（災主專屬） |
| 26 | `vfx_fb_spark_shower` | 鍛爐火花雨 | Veo | 第五批（災主專屬） |

第一批等首件冰霜新星鎖定後，再生第二批以後；首件過程中若發現 prompt 要改，會先改這份再生後面的。

---

## 三、逐件 Prompt

### 第一批

#### 1. 符文法陣 `vfx_decal_rune_circle`

用途：魔法師所有技能施放時腳下的法陣（依元素上色）、英靈彈、升級（金色）。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: a circular Norse magic circle seen exactly from above, made to lie on the ground under a casting mage.
Two thin concentric outer rings with a band of evenly spaced runes from the Elder Futhark alphabet between them; inside, a third ring of interlaced knotwork lines; in the center, a simple eight-pointed star made of straight thin lines.
The strokes look carved and softly glowing, clean and thin, brightest along the rune band. Mostly empty black space between the line work.
Perfectly centered and perfectly round, filling about 85% of the square.
Square 1:1 image, highest resolution available.
```

#### 2. 地面霜痕 `vfx_decal_frost_spread`

用途：冰霜新星、暴風雪地面、冰矢命中、凍傷滿層凍結、寒霜碎裂波、瞬移落點。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: frost spreading across the ground, seen exactly from above.
Feathery hoarfrost crystals and fern-like branching ice grow outward from the center in every direction: dense and bright near the center, thinning out into separate, delicate frost fingers toward the outside.
The outer outline is irregular and organic, not a perfect circle. Fine crystalline detail throughout.
Centered, filling about 90% of the square.
Square 1:1 image, highest resolution available.
```

#### 3. 冰面材質 `vfx_tile_ice`

用途：冰刺、冰晶碎塊、冰矢本體的表面。Prompt（填滿整張、不留黑邊）：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: white, grey and black tones only. No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Original design, not based on any existing game, film or artwork.
This texture fills the entire square edge to edge, with no black margin and no fading edges.
Subject: the inside of clear glacier ice seen straight on: fine internal cracks and fracture planes at different angles, tiny trapped air bubbles, and faint layered streaks.
Even density over the whole image with no center of focus, so it can tile seamlessly when repeated in both directions.
Square 1:1 image, highest resolution available.
```

#### 4. 冰晶碎片表 `vfx_sheet_ice_shards`

用途：冰霜新星碎片、冰矢命中、凍結碎裂、暴風雪冰晶、瞬移冰塵。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: 16 different small, sharp ice fragments seen straight on: long thin splinters, broken triangular chips, small six-sided crystal plates, and a few tiny crystals with star-shaped glints.
Bright, crisp edges with slightly see-through inner faces.
Layout: a 4 by 4 grid of 16 separate variations. Each one is centered in its own equal square cell with generous black space around it. No grid lines; nothing crosses from one cell into another; all 16 are about the same size within their cells.
Square 1:1 image, highest resolution available.
```

#### 5. 霜霧爆散 `vfx_fb_frost_burst`（Veo）

用途：冰霜新星命中、瞬移起點和落點、凍傷滿層碎裂。Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a burst of freezing frost mist.
It starts on pure black. A dense puff of cold white vapor mixed with tiny glittering ice crystals bursts outward from the center in all directions, billows and rolls outward for a moment, then slows down, thins into wisps and drifts apart, fading completely back to pure black by the end.
Seen from slightly above.
Duration about 2 seconds.
```

### 第二批：火系

#### 6. 火星與餘燼表 `vfx_sheet_embers`

用途：所有火系技能、燃燒狀態、怪物火焰招式、火盆、菁英和頭目溶解時飄的餘燼。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: 16 variations of fire particles seen straight on: small bright sparks with short motion streaks, round glowing embers, curled burning ash flakes with glowing edges, and tiny licks of flame.
Layout: a 4 by 4 grid of 16 separate variations. Each one is centered in its own equal square cell with generous black space around it. No grid lines; nothing crosses from one cell into another; all 16 are about the same size within their cells.
Square 1:1 image, highest resolution available.
```

#### 7. 焦痕 `vfx_decal_scorch`

用途：火球術爆炸、烈焰爆斬、雷霆風暴落雷點、燃燒滿層爆燃。遊戲裡會把地面壓暗，裂縫透出餘燼光。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: a scorch mark left on the ground by an explosion, seen exactly from above.
A burned center with a cracked, charred crust; soot streaks splashing outward from the center; a ragged, irregular outer edge with a few separate specks of soot around it.
White shows where the burn is strongest; it fades to black at the outside.
Centered, filling about 85% of the square.
Square 1:1 image, highest resolution available.
```

#### 8. 熔渣池 `vfx_decal_magma_pool`

用途：怪物的火焰池（餘燼投擲者、熔岩噴吐蟲、火山灰巨像、熔爐監工、瘋狂爆破師）、衝鋒留下的火痕、火牆地面。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: a round pool of cooling molten slag seen exactly from above.
A crust broken into irregular plates, separated by thin glowing cracks; the cracks are brightest toward the center. The outline is ragged and roughly circular.
In this image the glowing cracks are white and the crust plates are dark grey.
Centered, filling about 85% of the square.
Square 1:1 image, highest resolution available.
```

#### 9. 火焰爆炸 `vfx_fb_fire_burst`（Veo）

用途：火球術命中、烈焰爆斬、火矢命中、燃燒滿層爆燃、火藥桶傀儡和爆破師的爆炸。Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a compact fire explosion.
It starts on pure black. A bright fireball bursts out from the center, rolling flames expand quickly, then turn into dark rising smoke with a few glowing embers, and everything fades completely back to pure black by the end.
Seen from slightly above.
Duration about 1.5 seconds.
```

#### 10. 循環火舌 `vfx_fb_flame_loop`（Veo）

用途：火牆每一段、環繞火焰、火盆、怪物身上的火。Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a single tall tongue of fire burning steadily in place, rising from a small source at the bottom center of the frame, flickering and licking upward.
It burns at the same size and strength from the first frame to the last, with no beginning and no ending, so it can loop seamlessly.
Seen from the side.
Duration about 3 seconds.
```

### 第三批：雷、斬擊、血、符文

#### 11. 電弧表 `vfx_sheet_lightning`

用途：連鎖閃電、雷霆風暴、暈眩時的小電火花。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: 16 different electric arcs and lightning bolts seen straight on: jagged forked bolts with thin side branches, short crackling arcs, and a few small looping static sparks.
Bright white cores with a soft glow around them. In each cell the bolt runs roughly from the top edge to the bottom edge of its cell.
Layout: a 4 by 4 grid of 16 separate variations. Each one is centered in its own equal square cell with generous black space around it. No grid lines; nothing crosses from one cell into another; all 16 are about the same size within their cells.
Square 1:1 image, highest resolution available.
```

#### 12. 拖尾斬痕帶 `vfx_strip_streak`

用途：揮砍、嗜血連斬、旋風斬、劍氣斬的刀光，魔力彈和英靈彈的拖尾，挑釁的牽引線，衝刺殘影的拖尾。遊戲裡貼在弧形網格上。Prompt（這張是寬幅）：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
The band runs off the left and right edges of the image; above and below it, keep clear black space.
Original design, not based on any existing game, film or artwork.
Subject: a horizontal band of motion streaks, like the trail left by a very fast sword slash or a speeding spirit bolt.
Many fine parallel fibers and thin wisps flow from left to right, uneven in brightness, brightest along the middle line and fading softly to black above and below.
The band fills the middle third of the image height; the top and bottom thirds are black.
It must tile seamlessly from left to right: no start and no end, and the left and right edges match.
Wide 21:9 image, highest resolution available.
```

#### 13. 血滴表 `vfx_sheet_blood`

用途：流血狀態、狂擊、嗜血連斬、劍氣斬、流血滿層血爆。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: 16 variations of blood droplets and spray seen straight on: single round droplets, stretched teardrop droplets in motion, small sprays of fine droplets, and short curved streaks of flying droplets.
Clean liquid shapes only: no gore, no wounds, no body parts.
Layout: a 4 by 4 grid of 16 separate variations. Each one is centered in its own equal square cell with generous black space around it. No grid lines; nothing crosses from one cell into another; all 16 are about the same size within their cells.
Square 1:1 image, highest resolution available.
```

#### 14. 地面血跡 `vfx_decal_blood`

用途：流血滿層血爆、嗜血連斬最後一擊。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: a splash of blood spattered on the ground, seen exactly from above.
One central splat with droplet trails radiating out from it and small scattered droplets around it; an irregular, natural outline.
No gore, no wounds, no body parts.
Centered, filling about 70% of the square.
Square 1:1 image, highest resolution available.
```

#### 15. 盧恩符文表 `vfx_sheet_runes`

用途：英靈彈、霸體護體、狂戰怒吼、升級光柱、號角事件、熔角銘文殘碑。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: 16 different single runes from the Elder Futhark alphabet, one rune per cell, upright.
Each rune is drawn as a carved, softly glowing stroke with slightly uneven, chiselled edges, like light shining out of a rune cut into stone.
Layout: a 4 by 4 grid of 16 separate variations. Each one is centered in its own equal square cell with generous black space around it. No grid lines; nothing crosses from one cell into another; all 16 are about the same size within their cells.
Square 1:1 image, highest resolution available.
```

### 第四批：大地與怪物

#### 16. 地裂 `vfx_decal_cracks`

用途：盾牌猛擊、狂擊、怪物重擊和衝撞落地、頭目的捶地波和灰燼浪、落石、號角震波、定身（root）。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: cracks in the ground radiating from an impact point, seen exactly from above.
Several main jagged fissures run outward from the center and branch into finer cracks; a small crushed crater sits at the center.
White marks where the cracks are deepest. Irregular and natural.
Centered, filling about 90% of the square.
Square 1:1 image, highest resolution available.
```

#### 17. 煙塵團表 `vfx_sheet_smoke`

用途：近戰命中揚塵、旋風斬、衝刺揚塵、怪物衝撞、小怪死亡的灰燼、疾風（gust）、中毒的毒霧（上綠色）。Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: 16 variations of smoke and dust seen straight on: round billowing puffs, flat wide dust clouds, thin curling wisps, and small swirling clumps.
Soft, volumetric look with gentle internal shading.
Layout: a 4 by 4 grid of 16 separate variations. Each one is centered in its own equal square cell with generous black space around it. No grid lines; nothing crosses from one cell into another; all 16 are about the same size within their cells.
Square 1:1 image, highest resolution available.
```

#### 18. 塵土衝擊 `vfx_fb_dust_impact`（Veo）

用途：盾牌猛擊、焦木行者等怪物重擊、小怪死亡灰燼爆散、頭目捶地、落石落地、號角震波。Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a heavy blow strikes the ground and throws up dust and ash.
It starts on pure black. A ring of thick dust and grit bursts outward, low and wide, from the center; a short column of ash rises a little; then it slowly settles and thins out, fading completely back to pure black by the end.
Seen from slightly above.
Duration about 2 seconds.
```

#### 19. 暗影煙霧 `vfx_fb_shadow_smoke`（Veo）

用途：暗影凋零的爆散和傳染、腐蝕（corrosion）、頭目召喚小怪的門。遊戲裡會把它壓成深色。Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a burst of cursed smoke.
It starts on pure black. Smoke bursts from the center and twists outward in slow, curling tendrils, like living shadow, then thins and dissolves completely back to pure black by the end.
Film the smoke as pale grey so it reads clearly against the black background.
Seen from slightly above.
Duration about 2 seconds.
```

#### 20. 敵方預警紋帶 `vfx_strip_telegraph_enemy`

用途：所有怪物、頭目、災主的地面預警外框（紅橘色）。遊戲裡沿圓形、扇形、長方形的邊緣貼。Prompt（寬幅）：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
The band runs off the left and right edges of the image; above and below it, keep clear black space.
Original design, not based on any existing game, film or artwork.
Subject: a horizontal border band for an enemy attack warning drawn on the ground.
A row of sharp, jagged saw-tooth notches and short slash marks, like an aggressive carved edge, repeating evenly along the band; a solid bright line runs along the bottom edge of the band.
Simple, bold shapes that stay readable when small.
The band fills the middle third of the image height; the top and bottom thirds are black.
It must tile seamlessly from left to right: no start and no end, and the left and right edges match.
Wide 21:9 image, highest resolution available.
```

#### 21. 己方預警紋帶 `vfx_strip_telegraph_ally`

用途：玩家長詠唱技能（暴風雪、雷霆風暴、火牆）的地面預警外框（金色）。Prompt（寬幅）：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
The band runs off the left and right edges of the image; above and below it, keep clear black space.
Original design, not based on any existing game, film or artwork.
Subject: a horizontal border band for a friendly spell area drawn on the ground.
A band of Norse interlaced knotwork: two strands weaving over and under each other, calm and elegant, repeating evenly along the band; a thin bright line runs along the bottom edge of the band.
Simple, bold shapes that stay readable when small.
The band fills the middle third of the image height; the top and bottom thirds are black.
It must tile seamlessly from left to right: no start and no end, and the left and right edges match.
Wide 21:9 image, highest resolution available.
```

---

### 第五批：災主專屬

一般怪和頭目都用共用件依元素上色；這批只給兩隻災主（厄斯克、德瓦林執念）的招牌招式和登場、死亡。

#### 22. 灰燼浪 `vfx_fb_ash_wave`（Veo）

用途：厄斯克的招牌招式「灰燼浪」（130° 扇形 9 公尺）。遊戲裡沿扇形往外推。 Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a low, wide wall of thick ash and smoke full of glowing embers rolls forward from left to right across the frame like a breaking wave, churning and tumbling as it moves. It is about one third of the frame tall.
It starts on pure black, enters from the left edge, sweeps across, then breaks apart into drifting ash near the right side and fades completely back to pure black by the end.
Seen from the side and slightly above.
Duration about 2 seconds.
```

#### 23. 灰燼噴發柱 `vfx_fb_ash_eruption`（Veo）

用途：厄斯克登場（災主降臨）、二階段轉換、召喚焦骨獵犬（縮小）、死亡。 Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a tall column of ash, smoke and glowing embers erupts straight up from a single point at the bottom center, like a small volcanic plume. It billows upward and spreads out at the top, while glowing embers fall back down around it.
It starts on pure black, then the column thins, drifts apart and fades completely back to pure black by the end.
Seen from the side.
Duration about 3 seconds.
```

#### 24. 熔鐵飛濺 `vfx_fb_molten_splash`（Veo）

用途：德瓦林執念的「鍛錘波」、捶地、飛撲落地。 Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a heavy hammer blow lands at the center and throws a crown-shaped splash of molten metal outward and upward: thick glowing droplets and ropes of liquid metal fly out in a ring, arc through the air and fall back down, leaving small cooling specks that dim and disappear.
It starts on pure black and fades completely back to pure black by the end.
Seen from slightly above.
Duration about 1.5 seconds.
```

#### 25. 侏儒鍛造符文環 `vfx_decal_forge_runes`

用途：德瓦林執念的「鍛錘波」和捶地留在地上的印記；粗、方，和法師細緻的法陣分得開。 Prompt：

```text
A single game visual-effects texture for a realistic dark-fantasy Norse action game that is seen from a high top-down camera.
Grayscale only: pure white and grey shapes on a perfectly flat, pure black background (#000000). No color at all, because color is added later in the game engine. Brightness means strength: black is empty, white is the strongest part.
Flat and straight-on: no perspective, no 3D lighting, no cast shadows, no ground surface, no scenery, no frame or border, no text, no watermark, no signature.
Realistic natural detail (like real ice, fire, smoke, stone and blood), not cartoon, not cel-shaded, not vector clip-art, not a logo.
Edges fade softly into black, and nothing touches the image border: keep a clear black margin all around.
Original design, not based on any existing game, film or artwork.
Subject: a ring of dwarven forge runes stamped into the ground, seen exactly from above.
A thick outer ring made of heavy, blocky, angular rune marks, like letters punched into metal with a hammer; inside it, a six-sided seal made of straight heavy lines, with a single hammer-strike mark in the center.
The strokes look like glowing hot metal cut into stone: broad, angular and heavy, clearly different from thin, delicate spell circles.
Perfectly centered, filling about 85% of the square.
Square 1:1 image, highest resolution available.
```

#### 26. 鍛爐火花雨 `vfx_fb_spark_shower`（Veo）

用途：德瓦林執念登場（災主降臨）、二階段轉換、召喚熔渣甲蟲、死亡；熔岩鑽探機甲的鑽頭火花也用。 Prompt：

```text
A short visual-effect element clip for a video game: one isolated effect filmed on a pure solid black background.
Black-and-white (monochrome) footage only, no color.
Locked-off static camera: no camera movement, no zoom, no cuts. The whole effect stays inside the frame and centered.
No ground, no floor, no objects, no people, no creatures, no text, no logo, no watermark.
Realistic physical look, high contrast, sharp focus.
Original footage, not based on any existing game or film.
The effect: a dense shower of bright forge sparks bursts upward from a single point at the bottom center, like hot metal struck hard on an anvil. The sparks fly up as thin bright streaks, arc over and rain back down, flickering out one by one.
It starts on pure black and ends completely back on pure black.
Seen from the side.
Duration about 2.5 seconds.
```

---

## 四、覆蓋對照（每個特效用哪幾件）

「程式」指 Claude Code 用 shader、粒子、程式網格做，不需要生成。

### 魔法師

| 技能 | 施放 | 飛行或持續 | 命中 |
| --- | --- | --- | --- |
| 魔力彈 `mg_basic` | — | 程式光球＋12 | 程式光點 |
| 英靈彈 `mg_einherjar_bolts` | 1（金白） | 15＋12 | 程式光點 |
| 火矢 `mg_fire_bolt` | 1 | 12＋6 | 9（小）＋7 |
| 火球術 `mg_fire_ball` | 1 | 程式火球＋6 | 9＋7 |
| 環繞火焰 `mg_fire_orbit` | 1 | 10＋6 | 6 |
| 火牆 `mg_fire_wall` | 1＋21 | 10＋8 | 6 |
| 冰矢 `mg_frost_bolt` | 1 | 冰錐網格＋3 | 4＋2（小） |
| 冰霜新星 `mg_frost_nova` | 1 | — | 冰刺網格＋3＋4＋2＋5 |
| 暴風雪 `mg_blizzard` | 1＋21 | 程式落雪＋4＋2 | — |
| 連鎖閃電 `mg_chain_lightning` | 1 | 11 | 11（小）＋程式閃光 |
| 雷霆風暴 `mg_thunderstorm` | 1＋21 | 11 | 7（小） |

### 劍士

| 技能 | 施放 | 飛行或持續 | 命中 |
| --- | --- | --- | --- |
| 揮砍 `sw_basic` | — | 弧形網格＋12 | 17（小） |
| 狂擊 `sw_bash` | — | 弧形網格＋12 | 13＋16（小） |
| 嗜血連斬 `sw_blood_flurry` | — | 弧形網格＋12（三下） | 13＋14 |
| 劍氣斬 `sw_sword_wave` | — | 弧形網格＋12 | 13 |
| 旋風斬 `sw_whirlwind` | — | 環形網格＋12＋17 | 17（小） |
| 盾牌猛擊 `sw_shield_slam` | — | — | 16＋18＋程式衝擊環 |
| 烈焰爆斬 `sw_flame_burst` | 程式蓄力光 | — | 9＋7＋6 |
| 狂戰怒吼 `sw_berserk_roar` | 程式衝擊環＋15 | 程式紅色氣場 | — |
| 霸體 `sw_endure` | 15 | 程式護體殼＋15 | 程式反震環 |
| 挑釁 `sw_provoke` | 程式衝擊環 | 12（牽引線） | — |

### 閃避

| 動作 | 特效 |
| --- | --- |
| 劍士衝刺 | 殘影外殼網格＋12＋17 |
| 法師瞬移 | 殘影（侵蝕）＋4＋5＋2 |

### 異常狀態

怪物身上的持續顏色都走敵人 shader（不用生成）；下面是額外的粒子和爆散。

| 狀態 | 持續 | 滿層或死亡爆散 |
| --- | --- | --- |
| 燃燒 | 6 | 9＋7（爆燃） |
| 流血 | 13 | 13＋14（血爆） |
| 暗影凋零 | 程式暗色邊光 | 19（凋零傳染） |
| 凍傷 | 4 | 2＋4＋5（凍結與寒霜碎裂波） |
| 凍結、緩速、易傷 | shader 染色 | — |
| 暈眩 | 11（小火花） | — |
| 中毒、腐蝕 | 17（綠）、19（紫） | — |
| 定身、疾風 | 16（小）、17 | — |

### 怪物（逐隻，依 repo `data/monsters` 2026-12-11 版）

每隻怪共通：地面預警 20（頭目、災主才有預警）、受擊 17（小）。一般怪死亡：屍體池下沉＋17＋18（灰燼）；頭目、災主死亡：程式雜訊溶解＋6。顏色照怪物元素。

**第一章 灰燼邊疆：一般怪**

| 怪物 | 招式 | 特效 |
| --- | --- | --- |
| 灰燼屍鬼 | 只有接觸攻擊（成群） | 共通即可 |
| 焦骨獵犬 | 只有接觸攻擊（包抄） | 身上火星 6 |
| 餘燼投擲者 | 射擊、火池（燃燒） | 程式火球＋6；20＋8＋6 |
| 焦木行者 | 大地扇形重擊 | 20＋18＋16 |
| 灰泥爬行者 | 踩水坑加速 | 17（泥色水花） |
| 焦翅渡鴉 | 飛撲（風） | 20（小）＋17（薄荷色） |

**第二章 尼達維勒深淵：一般怪**

| 怪物 | 招式 | 特效 |
| --- | --- | --- |
| 狂化侏儒礦工 | 大地扇形 | 20＋18＋16（小） |
| 熔渣甲蟲 | 衝撞（重甲） | 17；被打時火花 6 |
| 火藥桶傀儡 | 衝撞，死亡爆炸留火 | 死亡 9＋8 |
| 鐵鏈抓捕手 | 射擊、齊射（冰寒） | 鐵鏈用模型；命中 4（冰青） |
| 熔岩噴吐蟲 | 鑽地、火池（燃燒） | 鑽地 17＋18（小）；20＋8＋6 |
| 廢鐵盾衛 | 只有接觸攻擊（重甲） | 被打時火花 6 |

**頭目（8 隻）**：二階段轉換共用 18＋程式衝擊環。

| 頭目 | 招式 | 特效 |
| --- | --- | --- |
| 焚村戰鬼 | 衝鋒、扇形、窄扇劈砍（火、燃燒） | 衝鋒 20＋9＋8（火痕）；扇形 20＋9（小）＋7；劈砍 20＋12（火色）＋7 |
| 灰霧獵殺者 | 濃霧、扇形、窄扇劈砍（風、疾風） | 濃霧沿用霧 shader；扇形 20＋17＋12（薄荷色）；劈砍 20＋12 |
| 火山灰巨像 | 火池、衝鋒、飛撲（火） | 20＋8＋6；20＋8；20＋18＋16 |
| 餘燼縱火祭司 | 火焰落石、齊射、自身捶地（火） | 落石 20＋程式火球＋12＋9＋7；齊射 程式火球＋6；捶地 20＋9＋7 |
| 熔爐監工 | 火池、衝鋒、扇形；二階段加落石（定身）、指定捶地 | 同上各類；落石 20＋16＋18；捶地 20＋9＋7 |
| 瘋狂爆破師 | 丟火藥桶、火池、自身捶地；二階段召喚火藥桶傀儡 | 火藥桶用模型＋9＋7；召喚 18（小） |
| 熔岩鑽探機甲 | 衝鋒、捶地、飛撲；二階段加落石（定身） | 同上各類；鑽頭火花 26（小） |
| 失控礦車長 | 礦車、衝鋒、扇形（大地、定身）、齊射（火） | 礦車沿用靈異礦車＋12；衝鋒、扇形 20＋18＋16；齊射 程式火球＋6 |

**災主（2 隻，專屬）**

| 災主 | 招式 | 特效 |
| --- | --- | --- |
| 焦土領主・厄斯克 | 灰燼浪（招牌）、濃霧、衝鋒、扇形、召喚焦骨獵犬 | 灰燼浪 20＋22＋7；濃霧沿用霧 shader；衝鋒 20＋9＋8；扇形 20＋9＋7；召喚 23（小）；登場、二階段 23＋16；死亡 溶解＋23＋6 |
| 赤鐵鍛造主・德瓦林執念 | 鍛錘波（招牌）、捶地、落石（定身）、召喚熔渣甲蟲；二階段加礦車、飛撲 | 鍛錘波 20＋24＋25；捶地 20＋24＋25＋16；落石 20＋16＋18；召喚 26＋8；礦車沿用＋12；飛撲 20＋24（小）＋16；登場、二階段 26＋19；死亡 溶解＋26＋19 |

### 場景機關與回饋

| 項目 | 特效 |
| --- | --- |
| 號角事件 | 15＋程式震波環＋16 |
| 古代火盆 | 10＋6 |
| 熔角銘文殘碑 | 15 |
| 靈異礦車 | 程式發光材質＋12 |
| 濃霧 | 沿用 `fog_patch.gdshader` |
| 拾取（魂晶、碎銀、烤肉） | 程式光點、拖尾 |
| 升級 | 1（金）＋15＋程式光柱 |
| 受擊閃白、爆擊數字 | shader、字型（不用生成） |

---

## 五、音效對照（每個特效配哪些聲音）

> 2026-12-14 加。特效和音效走同一個事件：`data/vfx/<id>.json` 的 `sfx` 欄寫施放、持續、命中各用哪個音效 ID，VfxDirector 播特效時一起呼叫 `AudioManager.cue`，時間自然對齊。
> 音效照 `05-art-direction.md` 第 8 節和 WP8.5：從 Sonniss GDC Bundle 挑，每個 ID 挑 3 個候選做試聽頁，你選；不寫 prompt。下面的「找什麼聲音」和「搜尋字」是給 Claude Code 挑候選用的。
> ID 是提案（repo 現在只有 `dodge_dash`、`dodge_blink` 兩個，照它的寫法不加前綴），你同意後登記到 `02-naming.md`。`vfx_pipeline_plan.md` 規格範例的音效 ID 已照這裡改。
> 只列和特效一起播的聲音。介面點擊、選卡、開寶箱、精煉、成就這些 WP8.5 另外列，不在這張。

### 5.1 混音規則（Claude Code 照做）

- **優先順序**：災主 ＞ 頭目 ＞ 玩家技能 ＞ 怪物招式 ＞ 小怪受擊與死亡。滿了先砍低的。
- **同時播放上限**：同一個 ID 同時最多 4 個（小怪受擊、死亡最多 3 個，0.1 秒內只算一次）；全部音效同時最多 24 個。
- **每次播放**：音高隨機 ±5%、音量隨機 ±2 dB，有 2 個以上變化版時輪流用，避免機關槍感。
- **3D 音效**：技能和怪物招式用 `AudioStreamPlayer3D`（鏡頭 40 公尺，衰減照畫面寬度調）；預警、災主登場、升級用 2D 不衰減。
- **循環音**：持續型（火牆、暴風雪、雷暴、火池）淡入 0.15 秒、淡出 0.3 秒；同類循環同時最多 2 個。
- **預警音**：只有頭目、災主有，小怪沒有（和預警帶一致）。

### 5.2 音效庫（共 61 個 ID）

**玩家：法師**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `cast_arcane` | 短促的魔力釋放，清亮帶一點空靈尾音 | 3 | magic cast, arcane release, spell short |
| `cast_spirit` | 英靈彈：空靈的呼嘯加一點遙遠合唱感 | 2 | ethereal whoosh, spirit release, ghostly choir short |
| `cast_fire` | 點火加呼嘯，乾脆 | 3 | fire ignite whoosh, fireball cast |
| `cast_frost` | 冰晶凝結的清脆咔嚓聲 | 3 | ice crackle, frost cast, ice form |
| `cast_lightning` | 電流蓄能的劈啪聲 | 3 | electric charge, zap buildup, static |
| `cast_channel` | 範圍法術詠唱時的盧恩低鳴（可循環，放手就停） | 1 | magic hum loop, rune drone, spell channel |
| `proj_fireball` | 火球飛行的低沉轟鳴（短） | 2 | fireball flyby, fire roar whoosh |
| `hit_magic` | 小光點命中，輕 | 3 | magic impact small, sparkle hit |
| `hit_fire` | 小型火焰爆開 | 3 | fire impact small, flame burst |
| `hit_explosion_fire` | 火球、爆燃的大爆炸，低頻足 | 3 | fire explosion, fireball impact |
| `hit_ice` | 冰錐命中碎裂 | 3 | ice shatter small, ice impact |
| `hit_frost_nova` | 一圈冰刺炸開，大而脆 | 2 | ice explosion, glass shatter big, frost blast |
| `hit_zap` | 閃電跳躍的劈啪（短） | 3 | electric zap, arc jump |
| `hit_thunder` | 雷擊落地，炸裂加低頻 | 3 | thunder strike, lightning impact |
| `loop_fire` | 穩定燃燒的火焰（循環） | 1 | fire loop, flames burning |
| `loop_blizzard` | 狂風暴雪（循環） | 1 | blizzard loop, snow storm wind |
| `loop_storm` | 雷雲低鳴加遠雷（循環） | 1 | thunderstorm loop, rumble |

**玩家：劍士**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `swing_1h` | 單手劍揮空，輕快 | 4 | sword swing light, blade whoosh |
| `swing_2h` | 雙手巨劍揮空，重而慢 | 3 | heavy sword swing, greatsword whoosh |
| `hit_slash` | 劍砍到肉和皮甲 | 4 | sword hit flesh, slash impact |
| `hit_heavy` | 重擊命中，悶而重（狂擊、盾擊） | 3 | heavy impact, bash hit, blunt hit |
| `hit_blood` | 濕的割裂聲（嗜血連斬、流血爆） | 3 | blood splatter, gore slice |
| `wave_blade` | 劍氣飛出的銳利呼嘯 | 2 | energy slash whoosh, sword wave |
| `spin_whirl` | 旋風斬連續迴旋（可循環） | 1 | spinning blade loop, whirlwind swing |
| `shield_bash` | 盾牌砸地的金屬重擊加震動 | 2 | shield bash, metal slam ground |
| `charge_flame` | 烈焰爆斬蓄力的火焰聚集 | 1 | fire charge up, flame gather |
| `roar_berserk` | 戰吼加一聲戰鼓（男女各一版） | 2 | war cry, battle shout, war drum hit |
| `buff_endure` | 霸體：鎧甲鏗鏘加低頻護盾嗡聲 | 1 | armor clank, shield buff hum |
| `taunt_provoke` | 挑釁：短號角或喝斥，帶衝擊 | 2 | taunt shout, short horn blast |

**閃避（repo 已有呼叫點）**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `dodge_dash` | 劍士衝刺：腳步加布料加風聲 | 2 | dash whoosh, quick step |
| `dodge_blink` | 法師瞬移：吸入再彈出的魔法聲 | 2 | teleport, blink, magic warp |

**異常狀態（只在爆散和玩家被上時響；持續跳傷不出聲，太吵）**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `status_freeze` | 凍結成冰塊的結凍聲 | 2 | freeze, ice encase |
| `status_wither` | 凋零傳染的低沉嘶聲 | 2 | dark magic hiss, curse spread |
| `player_debuff` | 玩家被上異常的短提示（一個共用，低調） | 2 | debuff, negative status short |

**怪物共用**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `mob_hit` | 小怪受擊，短悶 | 4 | creature hit, monster impact |
| `mob_hit_armor` | 重甲、機械受擊，金屬火花 | 3 | metal hit, armor clang |
| `mob_death_ash` | 灰燼崩散（屍鬼、獵犬等） | 3 | body collapse dust, ash crumble |
| `mob_death_metal` | 機械、盔甲崩落 | 2 | metal collapse, machine break |
| `telegraph` | 預警出現的低頻提示（頭目、災主） | 2 | warning tone low, danger cue |
| `enemy_shoot` | 怪物丟擲物出手（火球、投擲） | 3 | throw whoosh, projectile launch |
| `enemy_slam` | 大地重擊、捶地 | 3 | ground slam, earth impact |
| `enemy_charge` | 衝鋒起步的踏地加怒吼 | 2 | charge stomp, rush |
| `enemy_pounce` | 飛撲落地（含渡鴉拍翅） | 2 | pounce land, wing flap |
| `enemy_rockfall` | 落石砸地 | 3 | rock fall, boulder impact |
| `enemy_burrow` | 鑽地、從地下冒出 | 2 | burrow dig, dirt eruption |
| `enemy_fog` | 濃霧擴散的低嘯風聲 | 1 | eerie wind, fog whoosh |
| `enemy_splash` | 踩泥水坑的濕水花 | 2 | mud splash, puddle step |
| `enemy_chain` | 鐵鏈甩出與拉扯 | 2 | chain throw, chain rattle |
| `enemy_keg` | 火藥桶引線嘶嘶聲（之後接爆炸） | 1 | fuse burning, hiss |
| `enemy_cart` | 礦車在軌道上滾動（循環） | 1 | mine cart rolling loop, rail |
| `boss_phase` | 頭目二階段：怒吼加衝擊 | 2 | monster roar big, rage impact |

**災主專屬**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `esk_intro` | 厄斯克登場：灰燼噴發、低頻轟鳴、遠方號角 | 1 | volcanic eruption, deep rumble, distant horn |
| `esk_ash_wave` | 灰燼浪：滾動的灰燼浪潮、熱風 | 2 | ash wave, fire wind sweep |
| `dvalinn_intro` | 德瓦林登場：鍛爐風箱、鐵鎚重擊、火花迸發 | 1 | forge bellows, anvil hit heavy, sparks |
| `dvalinn_hammer` | 鍛錘波：鐵鎚砸地加熔鐵飛濺 | 2 | hammer slam, molten metal splash |

**場景與回饋**

| ID | 找什麼聲音 | 變化 | 搜尋字 |
| --- | --- | :---: | --- |
| `horn_call` | 號角低鳴事件：悠長低沉的號角 | 1 | war horn low, viking horn |
| `rune_chime` | 盧恩殘碑、泉碑啟動：石頭共鳴加清亮鐘聲 | 2 | magic chime, stone resonance |
| `pickup_shard` | 撿魂晶：清亮短音 | 3 | crystal pickup, gem collect |
| `pickup_silver` | 撿碎銀：錢幣 | 3 | coin pickup, coins jingle |
| `pickup_meat` | 撿烤肉回血：咬一口加回復音 | 2 | eat bite, heal small |
| `level_up` | 升級：上揚的光柱聲 | 1 | level up, power up rise |

> 災主死亡、頭目死亡、災主召喚用共用 ID 疊出來（見 5.3），不另外挑。

### 5.3 每個特效配的音效

格式：施放 → 持續 → 命中。和第四節同一列對照。

**魔法師**

| 技能 | 施放 | 持續 | 命中 |
| --- | --- | --- | --- |
| 魔力彈 `mg_basic` | `cast_arcane` | — | `hit_magic` |
| 英靈彈 `mg_einherjar_bolts` | `cast_spirit` | — | `hit_magic` |
| 火矢 `mg_fire_bolt` | `cast_fire` | — | `hit_fire` |
| 火球術 `mg_fire_ball` | `cast_fire` | `proj_fireball` | `hit_explosion_fire` |
| 環繞火焰 `mg_fire_orbit` | `cast_fire` | `loop_fire`（小聲） | `hit_fire` |
| 火牆 `mg_fire_wall` | `cast_channel` → `cast_fire` | `loop_fire` | — |
| 冰矢 `mg_frost_bolt` | `cast_frost` | — | `hit_ice` |
| 冰霜新星 `mg_frost_nova` | `cast_frost` | — | `hit_frost_nova` |
| 暴風雪 `mg_blizzard` | `cast_channel` → `cast_frost` | `loop_blizzard` | — |
| 連鎖閃電 `mg_chain_lightning` | `cast_lightning` | — | 每跳 `hit_zap` |
| 雷霆風暴 `mg_thunderstorm` | `cast_channel` → `cast_lightning` | `loop_storm` | 每擊 `hit_thunder` |

**劍士**

| 技能 | 施放 | 持續 | 命中 |
| --- | --- | --- | --- |
| 揮砍 `sw_basic` | `swing_1h` 或 `swing_2h`（看武器） | — | `hit_slash` |
| 狂擊 `sw_bash` | `swing_2h` | — | `hit_heavy` |
| 嗜血連斬 `sw_blood_flurry` | `swing_1h` ×3 | — | `hit_blood` |
| 劍氣斬 `sw_sword_wave` | `swing_1h` | `wave_blade` | `hit_slash` |
| 旋風斬 `sw_whirlwind` | — | `spin_whirl` | `hit_slash` |
| 盾牌猛擊 `sw_shield_slam` | — | — | `shield_bash` |
| 烈焰爆斬 `sw_flame_burst` | `charge_flame` | — | `hit_explosion_fire` |
| 狂戰怒吼 `sw_berserk_roar` | `roar_berserk` | — | — |
| 霸體 `sw_endure` | `buff_endure` | — | 反震 `hit_heavy` |
| 挑釁 `sw_provoke` | `taunt_provoke` | — | — |

**閃避**：劍士衝刺 `dodge_dash`、法師瞬移 `dodge_blink`。

**異常狀態**

| 狀態 | 音效 |
| --- | --- |
| 燃燒爆燃 | `hit_explosion_fire`（小聲） |
| 流血爆 | `hit_blood` |
| 凍傷滿層、凍結 | `status_freeze`；碎裂波 `hit_frost_nova`（小聲） |
| 暗影凋零傳染 | `status_wither` |
| 玩家被上任何異常 | `player_debuff` |

**怪物共通**：受擊 `mob_hit`（重甲 `mob_hit_armor`）；一般怪死亡 `mob_death_ash`（機械類 `mob_death_metal`）；頭目、災主預警出現 `telegraph`；頭目二階段 `boss_phase`；頭目、災主死亡 `boss_phase`＋`mob_death_ash`（災主再疊各自登場音的尾段）。

**第一章 一般怪**

| 怪物 | 音效 |
| --- | --- |
| 灰燼屍鬼、焦骨獵犬 | 只用共通 |
| 餘燼投擲者 | 射擊 `enemy_shoot`→`hit_fire`；火池 `hit_fire`＋`loop_fire`（小聲） |
| 焦木行者 | 扇形重擊 `enemy_slam` |
| 灰泥爬行者 | 踩水坑加速 `enemy_splash` |
| 焦翅渡鴉 | 飛撲 `enemy_pounce` |

**第二章 一般怪**

| 怪物 | 音效 |
| --- | --- |
| 狂化侏儒礦工 | 扇形 `enemy_slam` |
| 熔渣甲蟲 | 衝撞 `enemy_charge`；受擊 `mob_hit_armor` |
| 火藥桶傀儡 | 衝撞 `enemy_charge`；死亡 `enemy_keg`→`hit_explosion_fire` |
| 鐵鏈抓捕手 | 射擊、齊射 `enemy_chain`→`hit_ice` |
| 熔岩噴吐蟲 | 鑽地 `enemy_burrow`；火池 `hit_fire`＋`loop_fire`（小聲） |
| 廢鐵盾衛 | 受擊 `mob_hit_armor`；死亡 `mob_death_metal` |

**頭目**（每招出手前都有 `telegraph`）

| 頭目 | 音效 |
| --- | --- |
| 焚村戰鬼 | 衝鋒 `enemy_charge`；扇形 `enemy_slam`＋`hit_fire`；劈砍 `swing_2h`＋`hit_fire` |
| 灰霧獵殺者 | 濃霧 `enemy_fog`；扇形 `enemy_slam`；劈砍 `swing_2h` |
| 火山灰巨像 | 火池 `hit_fire`＋`loop_fire`；衝鋒 `enemy_charge`；飛撲 `enemy_pounce`＋`enemy_slam` |
| 餘燼縱火祭司 | 火焰落石 `enemy_rockfall`＋`hit_explosion_fire`；齊射 `enemy_shoot`；捶地 `enemy_slam`＋`hit_fire` |
| 熔爐監工 | 同上各類；落石 `enemy_rockfall` |
| 瘋狂爆破師 | 丟火藥桶 `enemy_shoot`＋`enemy_keg`→`hit_explosion_fire`；召喚 `enemy_burrow`（小聲） |
| 熔岩鑽探機甲 | 衝鋒 `enemy_charge`；捶地 `enemy_slam`；鑽頭 `enemy_burrow`＋`mob_hit_armor`；受擊 `mob_hit_armor` |
| 失控礦車長 | 礦車 `enemy_cart`；衝鋒、扇形 `enemy_charge`、`enemy_slam`；齊射 `enemy_shoot` |

**災主**

| 災主 | 音效 |
| --- | --- |
| 焦土領主・厄斯克 | 登場、二階段 `esk_intro`；灰燼浪 `esk_ash_wave`；濃霧 `enemy_fog`；衝鋒 `enemy_charge`＋`hit_fire`；扇形 `enemy_slam`＋`hit_fire`；召喚 `esk_intro` 前段（小聲）；死亡 `boss_phase`＋`esk_intro` 尾段 |
| 赤鐵鍛造主・德瓦林執念 | 登場、二階段 `dvalinn_intro`；鍛錘波、捶地 `dvalinn_hammer`；落石 `enemy_rockfall`；召喚 `dvalinn_intro` 火花段（小聲）；礦車 `enemy_cart`；飛撲 `enemy_pounce`＋`dvalinn_hammer`；死亡 `boss_phase`＋`mob_death_metal`＋`dvalinn_intro` 尾段 |

**場景與回饋**

| 項目 | 音效 |
| --- | --- |
| 號角事件 | `horn_call` |
| 古代火盆 | `loop_fire`（小聲，靠近才聽得到） |
| 熔角銘文殘碑、智慧泉碑 | `rune_chime` |
| 靈異礦車 | `enemy_cart`（音高壓低、加一點殘響） |
| 濃霧 | `enemy_fog` |
| 拾取 | `pickup_shard`、`pickup_silver`、`pickup_meat` |
| 升級 | `level_up` |

---

## 六、不在這份（由程式做）

- 雜訊（Perlin、Cellular、Value）：Godot `NoiseTexture2D` 烘焙。
- 遮罩（徑向、環形、扇形、漸層）、光點、星芒、衝擊環、光柱：腳本產生。
- 網格（刀光弧、衝擊環、冰刺、柱、錐、半球殼、拖尾帶、殘影外殼、碎塊）：Blender 腳本產生。
- 落雪、雨絲、魂晶拖尾：GPU 粒子。

---

## 七、檢查清單

- [ ] 第一批 1～5 號生好，Claude Code 做首件冰霜新星和瞬移
- [ ] 首件鎖定後，生第二批 6～10 號
- [ ] 第三批 11～15 號
- [ ] 第四批 16～21 號
- [ ] 第五批 22～26 號（災主專屬，等兩隻災主模型好了再對照調整）
- [ ] 每張都是純黑底灰階、沒有字和浮水印、四邊留黑（3 號除外）
- [ ] 4×4 表的 16 格沒有互相壓到
- [ ] 21:9 的 3 張紋帶左右接得起來（不行的話 Claude Code 會做無縫處理）
- [ ] Veo 9 段都是黑底、鏡頭不動、開頭和結尾都是全黑（10 號例外：從頭到尾都在燒）
- [ ] 每件在 `assets/vfx/LICENSES.md` 記為「Gemini 生成」
- [ ] 音效：第五節的 ID 你同意後登記；Sonniss 下載後，Claude Code 每個 ID 挑 3 個候選做試聽頁給你選，選定的在 `assets/audio/LICENSES.md` 記來源
