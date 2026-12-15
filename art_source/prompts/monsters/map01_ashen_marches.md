新版（含地圖、場景、物件、怪物）在 art_source/prompts/maps/map01_ashen_marches.md

# 第一章《灰燼邊疆（`map_ashen_marches`）》怪物參考圖 Prompt 總表

> **世界觀與視覺基準（對齊 `story.md` 與 `05-art-direction.md`）**：
> - **事件背景**：公元 536 年無夏之年原型＋神火焚界儀式；太陽熄滅三載，漫天火山灰與黑霧掩埋北境農舍與麥田。
> - **風格與色調**：奇幻寫實北歐冷調（Realistic dark-fantasy Norse setting）；真實厚重材質（鍛鐵、鏽蝕鎖甲、燒焦古木、燻黑獸骨、火山灰泥、乾涸灰皮膚），以**冷灰炭黑基底搭配暗橘餘燼或幽藍冷眼**建立 55° 俯視鏡頭（50 px/m）下的高辨識剪影。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。
> - **通用三視圖規則**：對稱怪物採 1 張 16:9 三視圖（`FRONT / LEFT SIDE / BACK`）；不對稱頭目採兩張 2 視角圖；複雜災主採**分部件生成再組裝**（借鏡角色管線）。

---

## 檔案存放位置對照表（您生成完參考圖請放對應路徑）

| 類別 | 怪物名稱（`story.md`） | 建議英文 ID | 體型分流 (`archetype`) | 預算（面／貼圖） | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| 小怪 1 | **灰燼屍鬼** | `mob_draugr` | `humanoid`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_draugr_sheet_v1.jpg` *(已有現成圖)* |
| 小怪 2 | **焦骨獵犬** | `mob_charred_hound` | `quadruped_arachnid`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_charred_hound_sheet_v1.png` |
| 小怪 3 | **餘燼投擲者** | `mob_ember_hurler` | `humanoid`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_ember_hurler_sheet_v1.png` |
| 小怪 4 | **焦木行者** | `mob_charred_walker` | `humanoid`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_charred_walker_sheet_v1.png` |
| 小怪 5 | **灰泥爬行者** | `mob_ash_crawler` | `floating_slime`（0～3 骨／Shader） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_ash_crawler_sheet_v1.png` |
| 小怪 6 | **焦翅渡鴉** | `mob_scorched_raven` | `winged`（VAT） | 2.5k～3.5k／1K | `art_source/ref3d/mob/mob_scorched_raven_sheet_v1.png` |
| 頭目 1 | **焚村戰鬼** | `mini_pyre_raider` | `boss`（`humanoid` 骨架） | 25k～40k／2K | `art_source/ref3d/boss/mini_pyre_raider_sheet_v1.png` |
| 頭目 2 | **灰霧獵殺者** | `mini_ashmist_stalker` | `boss`（迅捷掠食者骨架） | 25k～40k／2K | `art_source/ref3d/boss/mini_ashmist_stalker_sheet_v1.png` |
| 頭目 3 | **火山灰巨像** | `mini_ash_colossus` | `boss`（巨像剛體骨架） | 25k～40k／2K | `art_source/ref3d/boss/mini_ash_colossus_sheet_v1.png` |
| 頭目 4 | **餘燼縱火祭司** | `mini_cinder_priest` | `boss`（`humanoid` 骨架） | 25k～40k／2K | `art_source/ref3d/boss/mini_cinder_priest_sheet_v1.png` |
| 災主 1 | **焦土領主・厄斯克** | `boss_scorch_lord_askr` | `boss` + `is_multipart_boss`（**分件組裝**） | 30k～45k／2K | `art_source/ref3d/boss/boss_scorch_lord_askr_<part>_sheet_v1.png` |

---

## 一、小怪（6 隻｜一般怪 MultiMesh + VAT，一體成形生成）

### 1. 灰燼屍鬼（`mob_draugr`）— 現已有 `mob_draugr_sheet_v1.jpg`

> 已有合格三視圖 [mob_draugr_sheet_v1.jpg](../../ref3d/mob/mob_draugr_sheet_v1.jpg)；僅在需要重新繪製更強火山灰燼燒灼感時才使用以下升級版 Prompt。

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

### 2. 焦骨獵犬（`mob_charred_hound`）— 四足 `quadruped_arachnid`

> 存至：`art_source/ref3d/mob/mob_charred_hound_sheet_v1.png`（四足清楚分開立姿，方便 Tripo `quadruped` 綁骨與 `video2rig` 首幀）。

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

### 3. 餘燼投擲者（`mob_ember_hurler`）— 人形遠程 `humanoid`

> 存至：`art_source/ref3d/mob/mob_ember_hurler_sheet_v1.png`（A-Pose 空手，投擲火石由投射物系統產生）。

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

### 4. 焦木行者（`mob_charred_walker`）— 樹人人形 `humanoid`

> 存至：`art_source/ref3d/mob/mob_charred_walker_sheet_v1.png`（A-Pose 空手，厚實樹幹枝塊避免細枝斷裂）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.

Subject: Charred Timber Walker, a burned Nordic birch-and-pine woodland spirit animated amid a volcanic ash forest. Clean bipedal A-pose with clearly separated arms, hands, and sturdy root-legs planted flat on the ground.
Design details:
- Humanoid torso formed from twisted blackened charcoal bark split by deep cracks revealing warm dull-orange smoldering ember fissures inside the chest and shoulder knots.
- Thick sculpted stubby broken branch horns sprouting symmetrically from the crown and shoulders (thick solid wood volumes, NO thin brittle twigs or loose leaves).
- Pale ash-dusted silver-grey charred wood highlights on upper ridges so the silhouette reads sharply from a 55-degree overhead camera.
- Sturdy gnarled bark forearms ending in clawed wooden hands; thick split-bark legs.
- No floating leaves, no smoke or fire VFX.
```

---

### 5. 灰泥爬行者（`mob_ash_crawler`）— 軟體泥怪 `floating_slime`（0～3 骨／Shader 蠕動）

> 存至：`art_source/ref3d/mob/mob_ash_crawler_sheet_v1.png`（無複雜四肢，靠低伏寬體塊＋發光裂縫與 Shader 蠕動表現）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.

Subject: Ash-Mire Crawler, a heavy low-slung volcanic mud and slag creature oozing out of Nordic ash bogs. Compact, solid, ground-hugging slug-like silhouette resting flat on the ground (designed for 0-3 core bones and shader squash-stretch animation, NO spindly legs).
Design details:
- Broad bulbous front torso tapering toward a thick ribbed rear tail ridge, made of viscous dark-grey volcanic mud encrusted with pale ash-crust plates, half-sunken rusted arrowheads, and cracked basalt pebbles.
- Wide toothy jaw ridge embedded at the front with a warm molten-amber glowing magma core visible between overlapping slag plates on its upper back (strong 55-degree overhead silhouette contrast).
- Thick stubby side mud-ridges along its flanks; completely solid watertight mass with NO thin tendrils, NO transparent slime droplets, and NO floating bits.
```

---

### 6. 焦翅渡鴉（`mob_scorched_raven`）— 飛禽 `winged`

> 存至：`art_source/ref3d/mob/mob_scorched_raven_sheet_v1.png`（雙翼平展與身體分離，方便 Tripo `bird` 綁骨與免費飛行動畫）。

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

## 二、頭目（4 隻｜獨立 `BossView` `Skeleton3D`，25k～40k 面、2K 單圖集）

### 7. 焚村戰鬼（`mini_pyre_raider`）— 重裝人形頭目（不對稱武器另掛或一體）

> 存至：`art_source/ref3d/boss/mini_pyre_raider_sheet_v1.png`（A-Pose 空手，重型焚村巨斧建議另走 `pipelines/prop/` 掛 `socket_hand_r` 以利精準對齊揮擊前搖）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Subject: Pyre Raider, a towering 2.4-meter undead Norse berserker chieftain who burned villages during the volcanic twilight. Clean A-pose, empty hands with separated fingers, flat heavy boots on ground.
Design details:
- Massive broad-shouldered physique wearing an ancient cracked iron-and-bronze Norse spangenhelm with broken horn stubs, glowing fierce amber-red eyes peering from the blackened shadow beneath the noseguard.
- Heavy scorched layered iron shoulder guards etched with weathered knotwork, charred wolf-pelt collar (solid sculpted fur mass), battered lamellar chestplate with glowing hot ember scars wedged in the iron seams.
- Thick leather war-belt hung with smoked iron war-trophies (solidly attached, no thin chains), split front lamellar tassets over heavy chainmail skirt panels and iron greaves.
- Pale volcanic ash coating the helm ridge and pauldrons for commanding 55-degree top-down boss readability.
- No handheld axe, no flowing cape, no fire particles.
```

---

### 8. 灰霧獵殺者（`mini_ashmist_stalker`）— 迅捷彎腰掠食者頭目

> 存至：`art_source/ref3d/boss/mini_ashmist_stalker_sheet_v1.png`（雙足略前傾長臂掠食者；適合 Mixamo／Tripo 或 `video2rig` 撲擊動作）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Ashmist Stalker, an elongated eerie predator born inside rolling volcanic ash fog. Clean neutral bipedal A-pose with long gaunt arms extended outward at 45 degrees and long clawed fingers clearly separated, digitigrade legs planted firmly on the ground.
Design details:
- Pale frost-ash mottled skin stretched over pronounced sinew and spine plates, topped by a weathered bleached elk-skull mask strapped with dark tattered leather cords over a gaunt humanoid head; cold pale-cyan glowing eyes inside the skull sockets.
- Layered dark-grey ragged pelts and bone-plate pauldrons bolted across narrow hunched shoulders (solid sculpted volumes, no thin loose straps).
- Elongated forearms reinforced with bone splints ending in thick dark-obsidian talons.
- High contrast between pale skull/shoulders and dark ash-charcoal body for instant readability emerging out of mist at 55 degrees.
- No fog effects, no floating mist wisps.
```

---

### 9. 火山灰巨像（`mini_ash_colossus`）— 重型石熔岩巨像頭目

> 存至：`art_source/ref3d/boss/mini_ash_colossus_sheet_v1.png`（厚重分節玄武岩＋餘燼裂縫，適合剛體骨架與重拳砸地）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, heavy weathered stone and magma PBR materials, matte surfaces, original design.

Subject: Volcanic Ash Colossus, a 3.0-meter ancient Norse basalt sentinel awakened by volcanic tremors. Massive clean bipedal A-pose with huge blocky stone arms well-separated from the torso and pillar-like legs planted flat on the ground.
Design details:
- Body constructed from interlocking weathered dark-basalt monolith slabs carved with eroded Nordic runes, bound together by thick oxidized bronze iron-bands and glowing molten-orange slag veins glowing deep inside the chest and shoulder joints.
- Small sunken runic monolith head nestled between towering sloped ash-crusted stone shoulders, marked with a single glowing horizontal ember visor slit.
- Enormous cracked stone gauntlets with thick chisel-like fingers; heavy volcanic ash accumulation whitening the top horizontal ledges of the shoulders and back.
- Completely solid cohesive geometry (NO floating detached rocks, NO lava drips or smoke particles).
```

---

### 10. 餘燼縱火祭司（`mini_cinder_priest`）— 人形施法頭目

> 存至：`art_source/ref3d/boss/mini_cinder_priest_sheet_v1.png`（A-Pose 空手，火盆權杖另掛 `socket_hand_r`；下襬分片同女法袍便於裙片骨防穿模）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Subject: Cinder Arson Priest, a fanatic twilight cultist officiating the divine-fire burning ritual of the Ashen Marches. Clean bipedal A-pose, empty hands with separated fingers, flat boots on ground.
Design details:
- Tall sinister silhouette wearing a blackened beaten-bronze ceremonial half-mask embossed with Norse sun-eclipse motifs beneath a structured charcoal-linen tall hood/mitre edged in tarnished gold embroidery.
- Heavy ash-grey and dark-crimson charred ceremonial vestments with bronze shoulder-mantle plates inlaid with glowing ember-orange rune sigils on chest and upper back.
- Structured thick split-panel robe skirt over dark trousers (divided front and back panels to deform cleanly without tearing), scorched leather sash carrying small iron censer cylinders riveted to the belt.
- No handheld staff, no loose dangling chains, no flame particles.
```

---

## 三、第一章災主（1 隻｜複雜災主採「分部件生成再組裝」`is_multipart_boss`）

### 11. 焦土領主・厄斯克（`boss_scorch_lord_askr`）

> **災主背景（對齊 `story.md`）**：盤踞於灰燼邊疆盡頭、守護第 1 頁【盧恩殘頁】與【裂紋號角拓片】的焚界巨王——身披焦黑北歐王鎧與燒融神火裂痕，威嚴而悲劇的末日守關者（身高約 `3.2 m`）。  
> **分部件組裝策略（借鏡角色管線）**：為避免單次 Tripo 糊掉複雜甲冑、角冠與巨兵細節，拆分為 **3 個部件各自生成三視圖 → Blender ICP 對齊 → 綁定至同一骨架**：
> 1. **主軀體與基礎鎧甲**（`art_source/ref3d/boss/boss_scorch_lord_askr_body_sheet_v1.png`）
> 2. **焦鐵角冠頭盔＋肩部神火鐵環甲**（`art_source/ref3d/boss/boss_scorch_lord_askr_crown_pauldrons_sheet_v1.png` — 上傳主軀體圖作為比例參考）
> 3. **焦土斷裂巨劍／焚界巨斧**（`art_source/ref3d/boss/boss_scorch_lord_askr_weapon_sheet_v1.png` — 掛於 `socket_hand_r`）

#### 部件 11-A：主軀體與基礎王鎧（`boss_scorch_lord_askr_body_sheet_v1.png`）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, high-detail weathered PBR materials, matte surfaces, original design.

Subject: Scorch Lord Askr (base body and core armor, WITHOUT helmet crown, WITHOUT oversized pauldrons, and WITHOUT weapon—those will be crafted as separate modular pieces). Towering 3.2-meter armored undead Nordic warlord in clean A-pose, bare charred skull-like head, empty gauntleted hands with separated fingers, heavy armored sabatons flat on the ground.
Design details:
- Regal yet ruined blackened forged-steel plate cuirass covered in intricate Norse knotwork relief, cracked down the sternum to reveal an internal glowing molten-orange divine-fire furnace core.
- Smooth close-fitting dark iron shoulder bases (prepared for separate pauldrons to attach cleanly over them) and close-fitting gauntlets with riveted knuckles.
- Heavy bronze-trimmed war-belt with layered segmented iron tassets over charred chainmail and thick armored greaves dusted with pale volcanic ash.
- Solid, thick geometry throughout; NO cape, NO floating fire, NO weapon, NO helmet.
```

#### 部件 11-B：焦鐵角冠與巨型神火肩甲（`boss_scorch_lord_askr_crown_pauldrons_sheet_v1.png`）

> 生成時請同時上傳 `boss_scorch_lord_askr_body_sheet_v1.png` 作為比例對齊依據。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Use the attached base-body image ONLY as the exact scale and position reference. Do NOT draw the body, face, neck, or armor underneath—draw ONLY the separate helmet-crown and paired heavy shoulder pauldrons floating in their exact wearing positions on an invisible warrior.

Design details:
- Helmet-crown: imposing blackened Norse iron war-helm forged into a jagged scorched iron crown with weathered bronze rune trim and twin thick swept-back charred horn-blades; glowing molten-orange cracks etched along the brow ridge. Hollow underside opening.
- Paired heavy pauldrons: massive layered forged-steel Norse shoulder plates embossed with fire-scarred knotwork, pale ash dust along top ridges, and thick riveted iron collar-guards framing the neck cleanly without clipping the helm.
- Solid, thick sculpted metal suitable for clean 3D reconstruction; NO thin spikes, NO chains, NO flame particles.
```

#### 部件 11-C：災主巨兵「焦土裂界巨劍」（`boss_scorch_lord_askr_weapon_sheet_v1.png`）

> 存至 `art_source/ref3d/boss/boss_scorch_lord_askr_weapon_sheet_v1.png`（匯出為獨立武器道具，原點設於 `grip_center`，掛載於 `socket_hand_r`）。

```text
Reference sheet for 3D modeling. One single weapon shown three times in a row, from left to right:
FRONT flat face view, SIDE thin profile view, BACK flat face view. Upright vertical orientation (blade tip pointing straight UP, pommel pointing straight DOWN), same scale, centered, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: Scorched Cleaver Greatsword, a brutal 2.2-meter ancient Nordic two-handed greatsword forged from heat-cracked dark iron and tarnished bronze.
Design details:
- Wide tapered double-edged iron blade scarred with deep forged fuller channels glowing with dull molten-orange runic fissures (distinctive silhouette readable from 55-degree overhead camera).
- Heavy weathered bronze crossguard styled like bent Norse dragon-ribs, leather-wrapped long straight grip (clear cylindrical handle center for clean hand rigging), and heavy faceted iron-and-bronze pommel.
- Thick sturdy bevels and edges (no razor-thin paper geometry), NO fire particles, NO smoke, NO hands holding it.
```
