# 怪物卡片插畫 Prompt 規劃書（第 1、2 張圖，共 22 張）

> 2026-12-13 建立。依據：`equipment_cards_items.md` 2.1／2.3（每隻怪一張卡 `card_<怪物遊戲 ID>`）、`05-art-direction` 原訂卡片插畫 512×512（使用者 2026-12-13 改成照卡片直式 3:4）、`data/monsters/ashen_marches.json`／`nidavellir_deeps.json`（屬性、種族）。
> 風格照怪物個性配（使用者 2026-12-13）：兇猛的走寫實、好笑的走 Q 版、陰森的走驚悚，另外加一種北歐木刻版畫給樹、石、甲殼這類「像刻出來」的怪。災主一律寫實史詩。

## 一、做法總覽

- **工具**：【2D】Gemini，一張卡生一張圖（不做拼圖表）。
- **尺寸**：照卡片樣式生直式 **3:4**（使用者 2026-12-13），最高解析度，縮到 **768×1024** 放進遊戲。
  - 目前遊戲的卡片佔位是 320×450（約 5:7），3:4 滿版放進去只會裁掉兩側一點。現在插圖區只有上半部 230 高；改成滿版插圖、文字疊在下方，請在 UI 主題（WP8.3）一起調。
- **畫面不放字、不畫卡框**：卡框、屬性寶石、名稱、效果文字由遊戲 UI 疊上。怪物的頭和重點放在**上方三分之二**，最下面四分之一留給文字，四邊可能被框蓋住。
- **第一章**：11 隻都已經有模型，**卡圖要跟遊戲裡的模型長一樣**，所以每張都附那隻怪已做好的三視圖。其中 7 隻是照舊稿做的（焦木行者、灰泥爬行者、焚村戰鬼、灰霧獵殺者、火山灰巨像、餘燼縱火祭司、厄斯克），prompt 寫的是**舊稿造型**，不是 `map01_ashen_marches.md` 的新版。
- **第二章**：還沒有模型，prompt 照 `map02_nidavellir_deeps.md` 的設計寫。建議**等該隻三視圖生好再生卡圖**並一起附上，卡圖才會和模型一致。
- **屬性色**：每張的背景帶一點該屬性的顏色（火 `ff7a2a`、地 `c8a050`、風 `b8f0d8`、無 `d8d8d0`），和卡面寶石呼應。
- **存放（建議）**：原圖 `%EG_ART_SOURCE%/cards_raw/card_<怪物遊戲 ID>_v1.png` → 縮圖後 `assets/cards/card_<怪物遊戲 ID>.png`（768×1024）。正式路徑請一併登記到 `02-naming.md`。

## 二、四種風格

| 風格 | 適合 | 每張 prompt 裡的風格句 |
| --- | --- | --- |
| 寫實 | 兇猛、強悍、頭目感強的怪；災主固定用 | 見下方各卡 `STYLE:` 那行 |
| Q 版搞笑 | 笨拙、搞笑、會自爆或偷東西的怪 | 見下方各卡 `STYLE:` 那行 |
| 驚悚 | 不死、潛伏、看不清臉的怪 | 見下方各卡 `STYLE:` 那行 |
| 北歐木刻版畫 | 樹精、石像、甲殼、鐵塊這類「刻出來」質感的怪 | 見下方各卡 `STYLE:` 那行 |

> 驚悚風一律**不畫血與傷口**，只靠光影和氣氛嚇人。木刻風如果您不喜歡，那 4 張把 `STYLE:` 那行換成寫實的即可。

## 三、22 張卡片總表

| # | 卡片 ID | 怪物 | 階級 | 屬性 | 種族 | 風格 | 參考圖 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `card_mob_draugr` | 灰燼屍鬼 | 一般 | 無 | 惡魔 | 驚悚 | 附三視圖 |
| 2 | `card_mob_cinder_hound` | 焦骨獵犬 | 一般 | 火 | 惡魔 | 寫實 | 附三視圖 |
| 3 | `card_mob_ember_thrower` | 餘燼投擲者 | 一般 | 火 | 人類 | Q 版搞笑 | 附三視圖 |
| 4 | `card_mob_charwood_walker` | 焦木行者 | 一般 | 地 | 植物 | 北歐木刻版畫 | 附三視圖 |
| 5 | `card_mob_mud_crawler` | 灰泥爬行者 | 一般 | 地 | 動物 | Q 版搞笑 | 附三視圖 |
| 6 | `card_mob_raven` | 焦翅渡鴉 | 一般 | 風 | 動物 | Q 版搞笑 | 附三視圖 |
| 7 | `card_mini_pyre_ravager` | 焚村戰鬼 | 頭目 | 火 | 惡魔 | 寫實 | 附三視圖 |
| 8 | `card_mini_fog_stalker` | 灰霧獵殺者 | 頭目 | 風 | 惡魔 | 驚悚 | 附三視圖 |
| 9 | `card_mini_ash_colossus` | 火山灰巨像 | 頭目 | 火 | 無形 | 北歐木刻版畫 | 附三視圖 |
| 10 | `card_mini_ember_priest` | 餘燼縱火祭司 | 頭目 | 火 | 人類 | 寫實 | 附三視圖 |
| 11 | `card_boss_esk` | 焦土領主・厄斯克 | 災主 | 火 | 惡魔 | 寫實 | 附三視圖 |
| 12 | `card_mob_dvergr_miner` | 狂化侏儒礦工 | 一般 | 地 | 人類 | 寫實 | 有圖就附 |
| 13 | `card_mob_slag_beetle` | 熔渣甲蟲 | 一般 | 火 | 昆蟲 | 北歐木刻版畫 | 有圖就附 |
| 14 | `card_mob_keg_puppet` | 火藥桶傀儡 | 一般 | 火 | 無形 | Q 版搞笑 | 有圖就附 |
| 15 | `card_mob_chain_catcher` | 鐵鏈抓捕手 | 一般 | 無 | 人類 | 驚悚 | 有圖就附 |
| 16 | `card_mob_magma_spitter` | 熔岩噴吐蟲 | 一般 | 火 | 龍 | 寫實 | 有圖就附 |
| 17 | `card_mob_scrap_guard` | 廢鐵盾衛 | 一般 | 地 | 無形 | 北歐木刻版畫 | 有圖就附 |
| 18 | `card_mini_forge_warden` | 熔爐監工 | 頭目 | 火 | 人類 | 驚悚 | 有圖就附 |
| 19 | `card_mini_mad_sapper` | 瘋狂爆破師 | 頭目 | 火 | 人類 | Q 版搞笑 | 有圖就附 |
| 20 | `card_mini_magma_drill` | 熔岩鑽探機甲 | 頭目 | 火 | 無形 | 寫實 | 有圖就附 |
| 21 | `card_mini_cartmaster` | 失控礦車長 | 頭目 | 地 | 人類 | Q 版搞笑 | 有圖就附 |
| 22 | `card_boss_dvalinn_shade` | 赤鐵鍛造主・德瓦林執念 | 災主 | 火 | 無形 | 寫實 | 有圖就附 |

統計：寫實 8 張、Q 版搞笑 6 張、驚悚 4 張、北歐木刻版畫 4 張。

## 四、第一章：灰燼邊境（11 張）

### 1. 灰燼屍鬼（`card_mob_draugr`）｜一般｜驚悚 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_draugr_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/mob/mob_draugr_sheet_v1.jpg`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Dark horror illustration. Low-key lighting from below or behind, deep shadows that hide most of the body, unsettling details, desaturated cold palette with one glowing accent, eerie fog. Scary but NO gore, NO blood, NO wounds shown.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle ash grey (#d8d8d0) glow and color accents in the background.

Subject: Ash Draugr: a gaunt undead Norse warrior with ash-grey cracked skin, cold glowing blue eyes, rusted iron pauldrons and tattered burial cloth.
Scene: Rising slowly out of grey ash and burnt grave mounds at night, one hand reaching toward the viewer, blue eyes the only bright light.
```

### 2. 焦骨獵犬（`card_mob_cinder_hound`）｜一般｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_cinder_hound_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/mob/mob_cinder_hound_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Cinder Hound: a lean hellhound with blackened hide, exposed charred ribs, glowing ember cracks along its body and a broken iron collar.
Scene: Lunging forward mid-snarl across scorched ground, ember sparks trailing from its cracks.
```

### 3. 餘燼投擲者（`card_mob_ember_thrower`）｜一般｜Q 版搞笑 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_ember_thrower_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/mob/mob_ember_thrower_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Cute chibi cartoon, funny and lovable. Oversized head about half the body height, stubby limbs, big expressive eyes, exaggerated comic expression and pose, bold clean outlines, soft cel shading, bright but still slightly smoky palette. Humorous, never gory.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Ember Thrower: a hooded cultist in a ragged cowl carrying a glowing basket of cinders, drawn as a chibi.
Scene: Winding up to throw a glowing cinder but juggling it clumsily, cheeks puffed, eyes watering, tiny smoke puffs rising from its singed fingertips.
```

### 4. 焦木行者（`card_mob_charwood_walker`）｜一般｜北歐木刻版畫 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_charwood_walker_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/mob/mob_charwood_walker_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Old Norse woodcut / linocut print. Bold black carved lines, visible carved wood grain texture, flat colors limited to black, parchment cream and ONE accent color (the element color below). Knotwork patterns may appear in the background only.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle earthy ochre (#c8a050) glow and color accents in the background.

Subject: Charwood Walker (in-game model, older design): a humanoid tree spirit with charcoal-black bark skin, glowing ember cracks and broken branch horns on its head.
Scene: Striding through a burnt forest of bare black trunks, carved in heavy woodcut lines.
```

### 5. 灰泥爬行者（`card_mob_mud_crawler`）｜一般｜Q 版搞笑 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_mud_crawler_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/mob/mob_mud_crawler_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Cute chibi cartoon, funny and lovable. Oversized head about half the body height, stubby limbs, big expressive eyes, exaggerated comic expression and pose, bold clean outlines, soft cel shading, bright but still slightly smoky palette. Humorous, never gory.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle earthy ochre (#c8a050) glow and color accents in the background.

Subject: Mud Crawler (in-game model, older design): a legless slug-like blob of grey ash mud with a glowing magma core inside its body, drawn as a chibi.
Scene: A grumpy little mud blob sliding along, pouting, leaving a long slimy trail, its magma core glowing like a blushing belly.
```

### 6. 焦翅渡鴉（`card_mob_raven`）｜一般｜Q 版搞笑 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_raven_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/mob/mob_raven_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Cute chibi cartoon, funny and lovable. Oversized head about half the body height, stubby limbs, big expressive eyes, exaggerated comic expression and pose, bold clean outlines, soft cel shading, bright but still slightly smoky palette. Humorous, never gory.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle pale wind green (#b8f0d8) glow and color accents in the background.

Subject: Scorched Raven: a raven with soot-black feathers and glowing ember wing tips, drawn as a chibi.
Scene: Flapping away with a shiny silver coin in its beak, smug squinting eyes, a few smoking feathers drifting off.
```

### 7. 焚村戰鬼（`card_mini_pyre_ravager`）｜頭目｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_pyre_ravager_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/boss/mini_pyre_ravager_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Pyre Ravager (in-game model, older design): a 2.4-meter raider demon in a spangenhelm with short horn stubs, a wolf pelt over the shoulders, EMPTY-HANDED with huge clawed fists.
Scene: Roaring in front of a burning Norse village, fists raised, embers swirling around.
```

### 8. 灰霧獵殺者（`card_mini_fog_stalker`）｜頭目｜驚悚 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_fog_stalker_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/boss/mini_fog_stalker_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Dark horror illustration. Low-key lighting from below or behind, deep shadows that hide most of the body, unsettling details, desaturated cold palette with one glowing accent, eerie fog. Scary but NO gore, NO blood, NO wounds shown.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle pale wind green (#b8f0d8) glow and color accents in the background.

Subject: Fog Stalker (in-game model, older design): a tall lean hunter wearing an elk-skull mask with cold cyan eyes, long obsidian talons, no weapon.
Scene: Half emerging from thick grey fog between dead trees, only the elk skull, cyan eyes and talons clearly lit.
```

### 9. 火山灰巨像（`card_mini_ash_colossus`）｜頭目｜北歐木刻版畫 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_ash_colossus_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/boss/mini_ash_colossus_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Old Norse woodcut / linocut print. Bold black carved lines, visible carved wood grain texture, flat colors limited to black, parchment cream and ONE accent color (the element color below). Knotwork patterns may appear in the background only.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Ash Colossus (in-game model): a 5.2-meter sentinel built of basalt slabs carved with runes, a glowing ember visor slit as its face.
Scene: Standing like a monument against a volcanic sky, ash falling, carved in heavy woodcut lines.
```

### 10. 餘燼縱火祭司（`card_mini_ember_priest`）｜頭目｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_ember_priest_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/boss/mini_ember_priest_sheet_v1.png`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Ember Priest (in-game model, older design): a cult priest in a tall hood and crimson vestments, face hidden by a bronze eclipse half-mask, standing on the ground, both hands raised.
Scene: Raising both hands over a ritual fire circle, firelight reflecting on the bronze mask.
```

### 11. 焦土領主・厄斯克（`card_boss_esk`）｜災主｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_boss_esk_v1.png`
> 附圖：`%EG_ART_SOURCE%/ref3d/boss/boss_esk_<part>_sheet_v1.png（三張都附）`

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
Attach the finished three-view reference sheet of this monster. Use it ONLY for the creature's design (silhouette, colors, armor, materials) and keep the design faithful to it; redraw it as a dynamic illustration in the style below. Do NOT copy the three-view layout or the grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Epic low-angle full-body shot, towering over the viewer, full battle-arena background, the most dramatic lighting of all cards.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Esk, Lord of Scorched Earth (in-game model): a 5.2-meter armored demon lord with a horned iron crown, a cracked cuirass with a glowing furnace core in the chest, wielding a huge greatsword.
Scene: Holding the greatsword planted in burning ground, a field of fire and ruined longhouses behind him.
```

## 五、第二章：尼德威爾深淵（11 張）

### 12. 狂化侏儒礦工（`card_mob_dvergr_miner`）｜一般｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_dvergr_miner_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle earthy ochre (#c8a050) glow and color accents in the background.

Subject: Berserk Dwarf Miner: a 1.35-meter dwarf miner with a lamp helmet, a thick braided beard, wild bloodshot glowing eyes, swinging a heavy pickaxe.
Scene: Charging out of a dark mine tunnel, the helmet lamp beam cutting through coal dust.
```

### 13. 熔渣甲蟲（`card_mob_slag_beetle`）｜一般｜北歐木刻版畫 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_slag_beetle_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Old Norse woodcut / linocut print. Bold black carved lines, visible carved wood grain texture, flat colors limited to black, parchment cream and ONE accent color (the element color below). Knotwork patterns may appear in the background only.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Slag Beetle: a large six-legged beetle with an iron-plate shell and glowing molten seams between the plates.
Scene: Crawling over a pile of slag in a forge cave, carved in heavy woodcut lines.
```

### 14. 火藥桶傀儡（`card_mob_keg_puppet`）｜一般｜Q 版搞笑 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_keg_puppet_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Cute chibi cartoon, funny and lovable. Oversized head about half the body height, stubby limbs, big expressive eyes, exaggerated comic expression and pose, bold clean outlines, soft cel shading, bright but still slightly smoky palette. Humorous, never gory.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Keg Puppet: a clockwork wooden puppet with a black-powder keg built into its chest and a lit fuse on top, drawn as a chibi.
Scene: Waddling forward in panic while its own fuse sparks on its head, eyes spinning, a big comic sweat drop.
```

### 15. 鐵鏈抓捕手（`card_mob_chain_catcher`）｜一般｜驚悚 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_chain_catcher_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Dark horror illustration. Low-key lighting from below or behind, deep shadows that hide most of the body, unsettling details, desaturated cold palette with one glowing accent, eerie fog. Scary but NO gore, NO blood, NO wounds shown.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle ash grey (#d8d8d0) glow and color accents in the background.

Subject: Chain Catcher: a hunched dwarf slaver with a chain-wheel gauntlet on one arm, heavy hooked chains hanging from it, face hidden in shadow.
Scene: Standing at the end of a dark mine corridor, chains stretching toward the viewer, only the eyes and the hooks catching the light.
```

### 16. 熔岩噴吐蟲（`card_mob_magma_spitter`）｜一般｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_magma_spitter_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Magma Spitter: a squat fire lizard with a glowing swollen throat sac, rocky scales and a wide mouth.
Scene: Rearing up with its throat sac glowing bright, about to spit a ball of magma, lava pools around it.
```

### 17. 廢鐵盾衛（`card_mob_scrap_guard`）｜一般｜北歐木刻版畫 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mob_scrap_guard_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Old Norse woodcut / linocut print. Bold black carved lines, visible carved wood grain texture, flat colors limited to black, parchment cream and ONE accent color (the element color below). Knotwork patterns may appear in the background only.
COMPOSITION: Full-body vertical shot, simple atmospheric background.
ELEMENT ACCENT: subtle earthy ochre (#c8a050) glow and color accents in the background.

Subject: Scrap Guard: a 3-meter automaton welded together from scrap iron, holding a huge tower shield.
Scene: Standing guard behind its tower shield in a forge hall, carved in heavy woodcut lines.
```

### 18. 熔爐監工（`card_mini_forge_warden`）｜頭目｜驚悚 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_forge_warden_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Dark horror illustration. Low-key lighting from below or behind, deep shadows that hide most of the body, unsettling details, desaturated cold palette with one glowing accent, eerie fog. Scary but NO gore, NO blood, NO wounds shown.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Forge Warden: a 4-meter brute in a dark welding mask with a narrow glowing slit, holding a red-hot forging hammer in one hand and a chain hook claw in the other.
Scene: Looming out of the forge smoke, the welding slit and the red-hot hammer the only light, sparks falling like rain.
```

### 19. 瘋狂爆破師（`card_mini_mad_sapper`）｜頭目｜Q 版搞笑 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_mad_sapper_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Cute chibi cartoon, funny and lovable. Oversized head about half the body height, stubby limbs, big expressive eyes, exaggerated comic expression and pose, bold clean outlines, soft cel shading, bright but still slightly smoky palette. Humorous, never gory.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Mad Sapper: a 3-meter hunchbacked demolitionist with a rack of powder kegs on his back and mismatched goggles, drawn as a chibi.
Scene: Cackling with a lit keg in each hand, hair singed into a frizzy afro, one goggle cracked, small comic explosions popping behind him.
```

### 20. 熔岩鑽探機甲（`card_mini_magma_drill`）｜頭目｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_magma_drill_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Magma Drill: a tracked dwarven drilling mech with a giant glowing drill bit at the front, riveted iron hull and furnace vents.
Scene: Bursting through a cave wall, rock fragments flying, the drill bit white-hot.
```

### 21. 失控礦車長（`card_mini_cartmaster`）｜頭目｜Q 版搞笑 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_mini_cartmaster_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Cute chibi cartoon, funny and lovable. Oversized head about half the body height, stubby limbs, big expressive eyes, exaggerated comic expression and pose, bold clean outlines, soft cel shading, bright but still slightly smoky palette. Humorous, never gory.
COMPOSITION: Full-body dynamic action pose, a hint of its battle scene behind it, stronger lighting.
ELEMENT ACCENT: subtle earthy ochre (#c8a050) glow and color accents in the background.

Subject: Runaway Cartmaster: a cackling stocky dwarf with a huge forked ginger beard in brass-ringed braids, an iron conductor's cap with goggles, standing on the front platform of a giant armored iron mine cart heaped with glowing coal, ringing a big brass bell, a giant iron shovel on his back, drawn as a chibi.
Scene: Speeding toward the viewer down the rails, beard flying, laughing wildly, a cartoon speed line trail behind the cart.
```

### 22. 赤鐵鍛造主・德瓦林執念（`card_boss_dvalinn_shade`）｜災主｜寫實 【2D】

> 存檔：`%EG_ART_SOURCE%/cards_raw/card_boss_dvalinn_shade_v1.png`
> 附圖：該隻三視圖生好後附上（路徑見 `map02_nidavellir_deeps.md` 怪物表）。

```text
Vertical portrait 3:4 image, highest resolution available (will be downscaled to 768x1024).
One single creature: the illustration for a collectible monster card. Keep the head and key features in the upper two-thirds and away from the edges; the bottom quarter will be covered by card text and the outer edges by the in-game card frame, so keep those areas simple background or lower body only.
NO text, NO letters, NO readable runes, NO card frame, NO border, NO logo, NO watermark, NO UI, NO other characters, NO player heroes.
If this monster's three-view reference sheet already exists, attach it and keep the design faithful to it; use it ONLY for the design, not the layout or grey background.
STYLE: Painterly realistic dark-fantasy Norse illustration, premium collectible card game art. Dramatic cinematic lighting, rich material detail (iron, leather, bone, ember), muted smoky palette with strong glowing accents.
COMPOSITION: Epic low-angle full-body shot, towering over the viewer, full battle-arena background, the most dramatic lighting of all cards.
ELEMENT ACCENT: subtle fire orange (#ff7a2a) glow and color accents in the background.

Subject: Dvalinn's Shade, the Red-Iron Forge Master: a 5.5-meter colossus of a legendary dwarf smith, body of flowing molten gold glowing through heavy dark red-iron armor, gold rune lines like liquid veins, a stern cast-gold face with white-hot eyes, a huge molten gold beard in three thick braids, an anvil-horn crown helm, massive anvil-block pauldrons, a glowing forge grate in the chest, a two-handed forging war hammer in EACH hand.
Scene: Standing on a high forge platform above an abyss of molten metal, hammers raised, sparks and heat shimmer everywhere.
```

## 六、生成順序與檢查清單

1. **先定風格樣本（4 張）**：灰燼屍鬼（驚悚）、焦骨獵犬（寫實）、焦翅渡鴉（Q 版）、焦木行者（木刻）。四種各一張，看完再決定要不要調風格句。
2. 第一章其餘 7 張。
3. 第二章：每隻的三視圖生好後再生卡圖。
4. 每張檢查：
   - [ ] 造型和三視圖（模型）一致，第一章舊稿那 7 隻沒有畫成新版
   - [ ] 畫面沒有字、卡框、浮水印
   - [ ] 3:4 直式；頭和重點在上方三分之二，最下面四分之一沒有重要內容
   - [ ] 縮到 768×1024 疊上卡框和文字後還看得出是哪隻
   - [ ] 驚悚風沒有血和傷口
