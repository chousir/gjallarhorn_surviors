# 介面材質零件 參考圖 Prompt 規劃書（WP8.3，12 張）

> 階段 8 WP8.3 用。依據：`docs/design/05-art-direction.md` 第 2 節（品質色、北歐結繩紋）與第 2.1 節（寫實材質、左上光源），以及第 6 節（UI 只生材質與零件，不生整張視窗；要去背的用純綠背景）、`docs/plans/phase-08-art-2d-audio.md` WP8.3、`ui/common/front_theme.gd`（現在的灰盒主題）、`ui/hud/level_up_panel.gd`（5 種品質、專注、重抽）、`data/talents/*.json`（節點框 `normal`／`skill`／`core`）、`cards_map01_02.md`（卡片插圖直式 3:4）。
> 使用者 2026-12-13 確認：**介面由 Claude 用程式做，Gemini 只生 12 張材質零件**，在 Godot 用九宮格組裝。
> 使用者 2026-12-13 定稿介面風格：**石刻面板＋黑鐵鎏金卡片**（展示圖第 3 版，見「風格定稿」）。這份的材質、零件與提示詞都照這個風格改過。

> **做法：【2D】**　只生圖、不建模。Gemini 一次一張；底紋要能無縫平鋪，零件放純綠底給 Claude 去背、切件、設九宮格邊距。

## 風格定稿（2026-12-13）

定稿展示圖：`ui_refs/ui_mockup_levelup_v3.jpg`（升級三選一，第 3 版）。建議也放一份到專案的 `%EG_ART_SOURCE%/mockups/levelup_v3.jpg`，和之前的展示圖放一起。這張只當版面與材質的參考，不進遊戲。

| 元件 | 定稿樣式 |
| --- | --- |
| 大面板（暫停時才出現的視窗） | 深色霧面玄武岩石板；**只有外緣**有缺角和磨損，內面平整、沒有橫過中間的裂痕（九宮格拉伸才不會變形）；外圍一圈細的暗青銅倒角邊，把面板從背景框出來 |
| 角飾 | **北歐動物交纏紋、帶獸頭**，暗舊青銅；不要凱爾特三角結 |
| 符文條 | 只在面板上、下各一段短的，刻在石頭裡，槽裡填暗舊金，低對比；**不發光** |
| 標題 | 鎏金浮雕字，有厚度與暗面（遊戲裡由程式 shader 做） |
| 卡片（三選一、寶箱） | 黑鐵卡框，收斂的暗舊金邊，結繩紋只在四角，兩側素面；**沒有類型頁籤**（升級選的都是技能） |
| 品質 | 卡框頂端中間一顆大的**切面寶石**，金爪鑲座；寶石的光把**卡框內緣**染成品質色（光由程式做）；金色要壓成暗舊金，傳說的橘寶石才分得開 |
| 卡片內容 | 上半插圖（技能施展的畫面）；下半舊羊皮紙，深褐墨字：名稱、副標、標籤、兩三行說明 |
| 技能等級 | 卡片底部中間壓在框上的小銅牌：寫**目前等級**「Lv 2」；沒選過的寫紅字「NEW」。沒有進度條、沒有封蠟 |
| 專注 | 卡片左上角小銅牌「×3」 |
| 按鈕 | 一般：石面、黑鐵邊（每張卡下的「重抽 (3)」「專注 (2)」）；重要：石面、暗舊金邊（「全部重抽 (2)」）；按下時下沉、高光變暗。**沒有略過** |
| 背景 | 暫停時戰場壓得很暗、加重暗角，讓面板跳出來 |
| 禁止 | 除了稀有的藍寶石，任何地方都**不要藍光**（藍是稀有的品質色）；不要到處都是金色；不要扁平深色塊加細金線；不要藍白圓角卡片 |
| 主次 | 石面板安靜，三張卡片是畫面上最亮、細節最多的東西 |

> 和 `05-art-direction.md` 2.1 的差別：2.1 寫面板是「鍛鐵板」，定稿改成「玄武岩石板」，鐵改用在卡框與小按鈕邊。2.1 要跟著改【提案】（repo 是唯讀，這裡只記下來）。

### 定稿展示圖的 prompt（第 3 版）

> 之後做其他畫面的展示圖，都照這段的材質寫法，並附上 `ui_mockup_levelup_v3.jpg`。

```text
Wide landscape game UI mockup screenshot, 16:9 aspect ratio, 1920x1080, not square. A dark Norse fantasy action survival game, paused: the ash-covered battlefield behind is darkened heavily with a strong vignette, so the UI panel clearly separates from the background.

Center: a large panel carved from dark matte basalt slate, edged all around with a thin bevelled dark bronze rim. Wear and chips only along the outer edges; the inner surface is smooth with no cracks crossing it. One short strip of carved runes at the top and one at the bottom, dim old-gold paint in the grooves, low contrast. Corner ornaments are Norse animal interlace with beast heads in dark aged bronze.

Layout inside the panel, top to bottom:
1. Title "LEVEL UP!" in gilded embossed letters with depth and a dark side; under it one small line of light text showing the level bonus.
2. One centered row of 6 small round skill sockets carved into the stone with recessed icons, kept small and quiet. No second row.
3. Three vertical cards side by side, 3:4 proportion, standing out from the panel with a soft drop shadow. No tab or label on top of the cards. Each card frame is blackened iron with restrained aged old-gold edging, knotwork only at the four corners, plain sides. One large faceted gem in a gold claw setting at the top center shows quality: left emerald green, middle amethyst purple, right bright orange-amber; the gem's colored light clearly tints the inner rim of its own card frame. The upper half is an illustration of a spell being cast. The lower half is an aged parchment inset with dark brown ink: skill name in bold, a small subtitle line, a row of small tag labels, and two or three lines of description. At the bottom center of each card, overlapping the frame edge, a small embossed bronze plate shows the skill's level: left card reads "Lv 2", middle card reads "NEW" in red letters, right card reads "Lv 4". No progress bars. The left card has a small bronze plate reading "x3" in its top left corner. No wax seal.
4. Under each card, two small stone buttons with iron rims side by side: "Reroll (3)" and "Focus (2)".
5. Below the cards, centered, one wider stone button with an old-gold rim: "Reroll All (2)", shown pressed down slightly with a dimmer highlight.
6. A small line of footer text at the very bottom.

Light from the top left, tactile realistic materials. Clear hierarchy: the dark stone panel is calm, the three cards are the brightest and most detailed things on screen. Not flat panels, not rounded blue-white cards. No logo, no watermark.
```

> 定稿圖上的英文字只是示意；遊戲裡的字都走翻譯表（`zh_TW.csv`），由程式疊上。

## 分工

| 誰做 | 內容 |
| --- | --- |
| Gemini（這份 12 張） | 會用到「真實材質」的東西：玄武岩石、黑鐵、暗舊金與青銅、羊皮紙、寶石、銅牌、符文條 |
| Claude（程式） | 版面配置、字型與字級、捲軸、分頁、進度條裡的液體與反光（shader）、冷卻暗影、寶石發光與卡框內緣的品質色光、鎏金浮雕標題字（shader）、按鈕按下往下沉、卡片 3:4 版面與文字位置、半透明 HUD 底板、暫停時背景壓暗 |

> 在這 12 張生好之前，Claude 先用程式畫的框和顏色把介面做完，生好後換上材質就好，不用等圖。

## 檔案存放位置

原始圖放 `%EG_ART_SOURCE%/ui_raw/<ID>_v1.png`；切好的零件放 `assets/ui/<ID>*.png`（一張圖切出多個零件的，名稱在各段寫）。下面的 ID 是【提案】，你同意後在 `02-naming.md` 登記。

| # | 類別 | 內容 | ID | 比例 | 背景 |
| --- | --- | --- | --- | --- | --- |
| 1 | 底紋 | 玄武岩石板 | `ui_tex_stone` | 1:1 | 滿版、無縫 |
| 2 | 底紋 | 舊羊皮紙 | `ui_tex_parchment` | 1:1 | 滿版、無縫 |
| 3 | 底紋 | 黑鐵板 | `ui_tex_iron` | 1:1 | 滿版、無縫 |
| 4 | 零件 | 面板外框（九宮格，獸頭角飾） | `ui_frame_panel` | 1:1 | 純綠 |
| 5 | 零件 | 按鈕（一般、重要，各有按下） | `ui_button` | 16:9 | 純綠 |
| 6 | 零件 | 技能格、道具格、閃避格凹槽 | `ui_socket` | 16:9 | 純綠 |
| 7 | 零件 | 卡框（直式 3:4，空寶石爪座） | `ui_card_frame` | 3:4 | 純綠 |
| 8 | 零件 | 品質寶石 5 顆（切面） | `ui_gems_quality` | 16:9 | 純綠 |
| 9 | 零件 | 天賦節點框 3 種 | `ui_talent_frames` | 16:9 | 純綠 |
| 10 | 零件 | 銅牌與符文條 | `ui_plates_runes` | 16:9 | 純綠 |
| 11 | 零件 | 頭像環與 HP、經驗條槽 | `ui_portrait_bars` | 16:9 | 純綠 |
| 12 | 零件 | 小地圖框、方鈕、分隔線與角飾 | `ui_minimap_ornaments` | 16:9 | 純綠 |

> 2026-12-13 風格定稿後的變更：1 鍛鐵板改玄武岩石板（`ui_tex_stone`）；3 鞣皮改黑鐵板（`ui_tex_iron`，風格裡不再用皮）；10 封蠟拿掉，改成「銅牌與符文條」（`ui_plates_runes`，原 `ui_seals_plates`）；其他各段照定稿改材質。
> 重生的版本把 `v1` 改 `v2`，舊的留著。

## 生成方式

1. **先生 1 玄武岩石板和 4 面板外框**，兩張都附上定稿展示圖 `ui_mockup_levelup_v3.jpg`。這兩張定介面的石頭與金屬色調。生好先給我看，**你確認**後，其他 10 張都上傳這兩張和定稿展示圖當參考，貼「參考圖那一句」。
2. 底紋貼「底紋共用段」＋該段提示詞；零件貼「零件共用段」＋該段提示詞。
3. 建議和 `icons_items_gods.md` 的 S-1 技能表定稿放在一起看，金屬色和光源要一致。
4. 只有一兩個零件不好：整張重生；同一張裡其他零件好就留著，只取需要的那幾個。
5. 不要在提示詞裡加任何現有遊戲、作品或畫家的名字。
6. 生好後 Claude 會：底紋檢查接縫並做成平鋪貼圖；零件去綠、切件、設九宮格邊距，並在主城、HUD、升級三選一、寶箱、角色面板各截一張圖給你看。

## 材質與顏色規則

| 項目 | 規則 |
| --- | --- |
| 整體 | 霧面玄武岩石板當面板、黑鐵當卡框與按鈕邊、暗舊金與暗青銅當鑲邊、舊羊皮紙當內頁；北歐動物交纏紋（獸頭）；寫實、有厚度、有磨損，不要平面卡通或向量感 |
| 金色 | 暗舊金，收斂使用；不要整片亮金 |
| 光源 | 一律左上，和圖示一致 |
| 發光 | 零件本身都不發光；寶石光、品質色光由程式做。任何零件都不要藍光 |
| 品質寶石 | 普通白水晶、優良綠、稀有藍、史詩紫、傳說亮橘琥珀（照 `level_up_panel.gd` 的 5 色） |
| 天賦節點框 | 一般 `normal` 黑鐵框、技能 `skill` 綠青銅框、核心 `core` 暗舊金框 |
| 文字 | 零件圖上**完全不要文字**；所有字都由遊戲疊上 |

---

## 底紋共用段（1～3 貼）

```text
A seamless, tileable game UI texture. The pattern must wrap perfectly on all four sides with no visible seam, no vignette, no darker or lighter corners, and no single large feature that would repeat obviously when tiled. Even, soft lighting from the top-left, no cast shadows. Realistic dark-fantasy Norse material with real surface detail, not cartoon, not flat vector. No text, no letters, no logos, no borders, no frame, no objects lying on it. Square 1:1 image, highest resolution available.
```

## 零件共用段（4～12 貼）

```text
Game UI parts for a dark-fantasy Norse game, drawn as real physical objects: dark matte basalt stone, blackened iron, restrained muted old gold and dark aged bronze with bevelled edges and highlights, and Norse animal interlace ornaments with beast heads (not Celtic triangle knots). Realistic materials with thickness, wear and small scratches, not cartoon, not flat vector. Nothing glows, and there is no blue anywhere. Lighting from the top-left, consistent on every part. Every part is shown straight on (flat front view, no perspective, no tilt), fully inside the image, with clear empty space between parts. Background: one flat, solid chroma-key green (#00b140) everywhere around and inside the parts, with no shadows, gradients or reflections on the green, and no green on the parts themselves. Any hollow opening inside a frame is also filled with the same flat green. No text, no letters, no numbers, no logos. Highest resolution available.
```

> 參考圖那一句（1、4 定稿後，其他每張都加在共用段最前面；上傳 1 玄武岩石板、4 面板外框和定稿展示圖）：

```text
Use the attached images ONLY as the material and color reference: match their stone, metal colors, wear, lighting and level of detail exactly. Do not copy their shapes or layout.
```

---

## 1. 玄武岩石板（`ui_tex_stone`）

> 用在：升級三選一、寶箱、暫停、結算、角色面板、主城視窗的面板底。

```text
Texture: dark matte basalt slate, charcoal grey with a very slight warm tint. Fine even grain and faint natural tool marks, very subtle tonal variation spread evenly, a few tiny pits. No cracks, no chips, no edges, no runes (those are separate parts). Keep the contrast low so text, cards and icons on top stay readable.
```

## 2. 舊羊皮紙（`ui_tex_parchment`）

> 用在：卡片下半、說明、清單、tooltip 內頁。文字是深褐墨色，所以紙要偏淺。

```text
Texture: old parchment, warm pale beige with soft uneven tone, faint fibers, light creases and a few very faint stains spread evenly. Medium-light value so dark brown ink text on top reads clearly. No burnt edges, no torn edges, no writing, no drawings (edges are made separately).
```

## 3. 黑鐵板（`ui_tex_iron`）

> 用在：HUD 的技能列底板、小地圖底、確認對話框、下拉選單。HUD 常駐的地方由程式調成半透明。

```text
Texture: blackened, oil-quenched iron plate with a deep satin sheen, near-black with a faint warm brown undertone. Very subtle hammer marks and fine scratches spread evenly, slight dull patina in the low spots. No rivets, no seams, no edges, no gold. Keep the contrast low so text and icons on top stay readable.
```

---

## 4. 面板外框（`ui_frame_panel`）

> 九宮格：四角、四邊、中央分開切；中央是綠色挖空，遊戲裡填 1 玄武岩石板。外緣的缺角在框上，所以石板中間可以平鋪。切好：`ui_frame_panel.png`。

```text
One large rectangular panel frame, square overall, centered. The frame is a band of dark basalt stone about one twelfth of the image wide, with small chips and wear only along its outer edge, wrapped on the outside by a thin bevelled dark aged bronze rim with a soft highlight along its top-left edges. Each of the four corners has a dark aged bronze ornament of Norse animal interlace ending in a snarling beast head, slightly larger than the band. The four straight sides are plain and identical along their length (so they can be stretched). The inside of the frame is completely hollow and filled with flat green.
```

## 5. 按鈕（`ui_button`）

> 兩種按鈕各兩個狀態，一共 4 顆。九宮格：左右兩端留邊，中段可拉長。切好：`ui_button_normal.png`、`ui_button_normal_pressed.png`、`ui_button_primary.png`、`ui_button_primary_pressed.png`。「滑過」由程式調亮。
> 一般（黑鐵邊）用在每張卡下的「重抽」「專注」、暫停選單；重要（暗舊金邊）用在「全部重抽」「確定」「再次遠征」。

```text
Four wide rectangular buttons in a 2 by 2 grid, all the same size, each about four times as wide as tall. Each button face is a slightly raised slab of dark matte basalt stone with a plain flat middle (no text) that can be stretched.
Top row: secondary buttons with a bevelled blackened iron rim. Left: normal state, raised, with a soft highlight on the top-left rim. Right: pressed state, the same button pushed in by a few pixels, the rim highlight dimmer, a soft inner shadow along the top edge.
Bottom row: primary buttons, the same shape but with a bevelled muted old-gold rim and a tiny knot ornament at the left and right ends. Left: normal. Right: pressed, the same way.
```

## 6. 技能格、道具格、閃避格凹槽（`ui_socket`）

> 圖示嵌在凹槽裡（內陰影）；冷卻暗影由程式畫。切好：`ui_socket_skill.png`、`ui_socket_item.png`、`ui_socket_dodge.png`、`ui_socket_small.png`。

```text
Four sockets in a row, each carved into a small block of dark basalt stone, viewed straight on:
1. Skill socket: a square hole with a thin dark aged bronze rim around the opening and a deep inner shadow along the top and left inner walls.
2. Item socket: the same size, with a thin blackened iron rim instead of bronze, inner shadow the same way.
3. Dodge socket: the same as the skill socket but round.
4. Small round socket: about half the size, with a thin dark bronze rim, for the small skill row above the level-up cards.
The bottom of each hole is filled with flat green (the icon will sit there).
```

## 7. 卡框（`ui_card_frame`）

> 升級三選一、寶箱、魔物卡片共用這個框；**品質不換框，只換頂端的寶石**（8），卡框內緣的品質色光由程式加。沒有類型頁籤。卡片上半插圖、下半羊皮紙（2），文字由程式疊上。切好：`ui_card_frame.png`（九宮格四角保留結繩紋）。

```text
One tall portrait card frame, aspect ratio 3:4, centered and filling most of the image. The frame is blackened iron with a thin restrained muted old-gold edging along its inner and outer edges, about one twentieth of the card width. Each of the four corners has a small Norse interlace knot ornament in old gold; the four straight sides are plain between the corners so they can be stretched. At the top center, set onto the frame, an ornate old-gold claw setting with short curling arms to the left and right, holding nothing: the setting is empty and its center is flat green. No tab, no label. The inside of the frame is completely hollow and filled with flat green.
```

## 8. 品質寶石 5 顆（`ui_gems_quality`）

> 放進卡框頂端的爪座；發光由程式加。切好：`ui_gem_common.png`、`ui_gem_uncommon.png`、`ui_gem_rare.png`、`ui_gem_epic.png`、`ui_gem_legendary.png`。

```text
Five faceted cut gems in a row, all the same size and the same cut (a pointed oval brilliant cut), evenly spaced, no settings:
1. clear white crystal, 2. emerald green, 3. sapphire blue, 4. amethyst purple, 5. bright orange amber.
Each gem has crisp facets, a bright specular highlight at the top-left and visible inner depth; no glow halo around them (glow is added in game). The five colors are clearly different from each other, and the orange is clearly more orange than gold.
```

## 9. 天賦節點框 3 種（`ui_talent_frames`）

> 天賦樹的節點外框；圖示放中間挖空處。對應資料 `frame`：`normal`、`skill`、`core`。切好：`ui_talent_frame_normal.png`、`_skill.png`、`_core.png`。

```text
Three round talent-node frames in a row, the same inner opening size, the inside of each ring hollow and filled with flat green:
1. Normal: a plain blackened iron ring with four small rivets.
2. Skill: a thicker ring of green-patinated bronze with a band of small carved runes.
3. Core: the most ornate, a muted old-gold ring with carved Norse animal interlace and four small pointed rays at top, bottom, left and right, clearly the most important.
```

## 10. 銅牌與符文條（`ui_plates_runes`）

> 技能等級牌（Lv／NEW）、專注 ×3、HUD 上方銘牌（擊殺、碎銀、寶箱價格），以及面板上下的符文條。字與數字由程式疊上；符文條上的符文是刻的裝飾，不是字。切好：`ui_plate_level.png`、`ui_plate_tag.png`、`ui_plate_wide.png`、`ui_rune_strip.png`。

```text
Four separate parts, with space between them:
1. A small horizontal embossed dark bronze plate with angled ends, about three times as wide as tall, blank face (for a skill level number).
2. A small bronze tag plate with one angled right end, blank face, about twice as wide as tall.
3. A wide horizontal bronze name plate with angled ends and two rivets, blank face, about five times as wide as tall.
4. A long narrow plaque of dark basalt stone framed by a thin dark bronze rim with pointed ends, with a row of carved Norse runes cut into the stone and filled with dim old-gold paint, low contrast, not glowing, about ten times as wide as tall.
```

## 11. 頭像環與 HP、經驗條槽（`ui_portrait_bars`）

> 左上的圓形頭像框和斜切端的條。條裡的紅色液體、經驗光、護盾細條由程式畫在槽裡。切好：`ui_portrait_ring.png`、`ui_bar_hp.png`、`ui_bar_xp.png`。

```text
Three parts:
1. A round portrait ring of blackened iron with a muted old-gold inner rim and a small Norse animal interlace ornament at the bottom, the inside hollow and filled with flat green.
2. A long horizontal bar housing for a health bar: a blackened iron channel with a clear glass tube inside it (the tube empty), the right end cut at an angle, dark bronze end caps, a thin highlight line along the top of the glass. The inside of the glass tube is flat green.
3. The same style but thinner and longer, for an experience bar, the inside of the glass also flat green.
```

## 12. 小地圖框、方鈕、分隔線與角飾（`ui_minimap_ornaments`）

> 右上小地圖、它旁邊的 ＋／－／統計三顆方鈕，以及面板裡的分隔線和小角飾。鈕上的符號由程式疊上。切好：`ui_minimap_frame.png`、`ui_square_button.png`、`ui_divider.png`、`ui_corner.png`。

```text
Four separate parts:
1. A square minimap frame of blackened iron with a thin dark bronze bevelled rim and a small Norse animal interlace ornament at each corner, the inside hollow and filled with flat green.
2. One small square button: a dark basalt stone face with a blackened iron rim, blank face (no symbol).
3. A long thin horizontal divider: a strip of carved dark bronze Norse interlace, plain and repeating in the middle so it can be stretched, with a small beast head at each end.
4. One small corner ornament of dark bronze Norse animal interlace shaped like an L, ending in a beast head, for decorating smaller panel corners.
```

---

## 不在這份的

- 其他畫面的展示圖：使用者 2026-12-13 決定**不再逐張生**，由 Claude Code 照定稿展示圖 `ui_mockup_levelup_v3.jpg` 與這份的材質規則自己排版。
- 圖示（技能、道具、神祇、裝備、天賦、成就、小地圖標記、天賦武器角標）：在 `icons_items_gods.md`。
- 標題畫面背景、Logo 周圍：之後的標題畫面規劃書。
- 字型：開源繁體中文字型（思源黑體／思源宋體，SIL OFL），由 Claude 下載設定，不用生圖。
- 特效貼圖（WP8.4）：之後另寫。

## 生成後的檢查清單（不合就重生）

- [ ] 零件圖上沒有任何文字、字母、數字或標誌（符文條的刻紋除外）。
- [ ] 底紋 1～3：四邊接得起來（Claude 會拼 2×2 檢查），沒有暗角，也沒有一眼會重複的大特徵；疊上文字還好讀。
- [ ] 零件 4～12：純綠背景乾淨、沒有陰影和反光；零件上沒有綠色；框的中間挖空處也是純綠。
- [ ] 正面平視、沒有透視；光從左上；石頭和金屬色和 1、4、定稿展示圖一致。
- [ ] 沒有藍光、零件不發光；金色是暗舊金，沒有整片亮金。
- [ ] 角飾是帶獸頭的北歐動物交纏紋，不是凱爾特三角結。
- [ ] 框和分隔線的直邊是平直、可以拉長的（裝飾只在四角或兩端）；面板中間沒有裂痕。
- [ ] 卡框是直式 3:4、沒有頁籤，頂端爪座是空的；5 顆寶石一樣大、顏色分得開，橘色和金色分得開。
- [ ] 天賦節點框一看就分得出一般、技能、核心三級。
- [ ] 換上材質後，主城、HUD、升級三選一、寶箱、角色面板各截一張圖給我看，1920×1080 與 2560×1440 都看。
