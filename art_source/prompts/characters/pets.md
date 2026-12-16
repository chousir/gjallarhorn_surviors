# 寵物參考圖 Prompt 總表（4 隻＋進化配色）

> **視覺基準（對齊 `09-pets.md`、`data/pets.json`、`05-art-direction.md`）**：
> - **定位**：跟在玩家身後的小幫手，只做輔助、不打怪。牠們是幼獸，可以頭大一點、眼睛亮一點顯得可愛，但材質仍是**寫實北歐**，不要卡通化。
> - **進化（D-29）**：同一個模型，只換大小（`evolved_scale` 1.4）與配色。所以每隻只做**一個模型**；進化配色不生圖，AGY 照文字換貼圖。
> - **配件**（2026-12-12 使用者決定）：**不做模型、不生參考圖**。配件當成持有的物品，持有就生效（加強寵物），寵物身上不顯示；只在階段 8 做 2D 圖示。
> - **取得**：小山羊蛋來自失控礦車長、松鼠蛋來自德瓦林執念（礦坑）；幼渡鴉來自灰燼的縱火祭司、幼狼來自厄斯克（灰燼）。
> - **一律走 Tripo**（使用者 2026-12-13）：4 隻本體都生三視圖送 Tripo，不找免費模型。
> - **原創性紅線**：嚴禁指名任何現有遊戲、影視作品或畫家。

---

> **【最終版做法分類，2026-12-12】** 每段標題後面的【】標籤就是做法，以標籤為準。下面的存放位置表若和標籤不同，照標籤：只有【Blender＋參考圖】、【Tripo】、【2D】要生圖，其餘不用生。
> - 【素材庫】用下載庫（70 件）或 CC0，不生圖，只改貼圖、比例或降面。
> - 【改樣本】拿已經有的模型（下載庫或本專案先做好的那件）在 Blender 改，不生圖；段內英文是給 AGY 的改法。
> - 【Blender】簡單或模組化的硬物，AGY 照段內英文文字直接建，不生圖。
> - 【Blender＋參考圖】要定造型的硬物（建築、地標、事件物件、武器、機械），生一張三視圖給 AGY。
> - 【Tripo】角色、NPC、怪物、寵物、玩家部件，生三視圖送 Tripo。
> - 【2D】地圖、場景、全身組裝、貼花與貼圖，只生圖不建模。
> - 標「備案」的 prompt 平常不用生，前一個做法做不好時才用。全部檔案的總表在 `00_資產製作分類總表.md`。

## 檔案存放位置對照表（您生成完參考圖請放對應路徑）

| 寵物 | ID | 體型分流 | 預算（面／貼圖） | 本體參考圖 | 進化配色參考圖 |
| --- | --- | --- | --- | --- | --- |
| **幼渡鴉** → 風暴渡鴉 | `pet_raven` | `winged` | 3k～6k／1K（暫定） | `%EG_ART_SOURCE%/ref3d/pet/pet_raven_sheet_v1.png` | `pet_storm_raven_color_v1.png` |
| **幼狼** → 霜牙狼 | `pet_wolf` | 四足 | 3k～6k／1K（暫定） | `%EG_ART_SOURCE%/ref3d/pet/pet_wolf_sheet_v1.png` | `pet_frost_fang_color_v1.png` |
| **小山羊** → 雷蹄山羊 | `pet_goat` | 四足 | 3k～6k／1K（暫定） | `%EG_ART_SOURCE%/ref3d/pet/pet_goat_sheet_v1.png` | `pet_thunder_hoof_color_v1.png` |
| **松鼠信使** → 世界樹信使 | `pet_squirrel` | 四足（小型） | 3k～6k／1K（暫定） | `%EG_ART_SOURCE%/ref3d/pet/pet_squirrel_sheet_v1.png` | `pet_world_tree_courier_color_v1.png` |

> 進化配色圖放在 `%EG_ART_SOURCE%/ref3d/pet/`。面數表（`05-art-direction.md`）目前沒有寵物這一列，`3k～6k／1K` 是比照戰場道具的暫定值，請確認後補進表裡。
> 顏色取自 `data/pets.json` 的灰盒色（`color`／`evolved_color`）。

## 生成與使用方式

- 每段 ```text 直接整段貼上。只有本體要生圖，送 Tripo；進化配色那段是給 AGY 的換色文字。
- 重生的把 `v1` 改成 `v2`，舊的留著。

---
## 一、幼渡鴉（`pet_raven`）→ 風暴渡鴉（`pet_storm_raven`）

### 本體（`pet_raven`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/pet/pet_raven_sheet_v1.png`（雙翼平展與身體分開，方便鳥類綁骨；體長約 0.45 m、翼展約 0.9 m。）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Raven Fledgling, a young raven companion that follows a Norse warrior, about 0.45 meters long with a 0.9-meter wingspan. Neutral horizontal mid-flight pose with both wings spread wide and straight to the sides, tail fanned flat behind, and feet tucked cleanly beneath the body (clear separation for 3D bird rigging).
Design details:
- Dark slate-grey plumage (#3d4250) with a soft blue-black sheen, slightly fluffy rounded chest of a young bird.
- Slightly large head with bright curious dark eyes ringed in pale grey, short thick dark beak.
- Thick sculpted layered feather plates on the wings and tail (solid feather volumes, NO paper-thin single feathers or wispy barbs).
- Clean dark grey legs and feet with no bands or rings.
- No loose floating feathers, no particles, no stand or perch.
```

### 進化配色：風暴渡鴉（`pet_storm_raven`） 【改樣本：本體換貼圖】

> **做法**：不生圖、不進 Tripo。AGY 用本體模型換貼圖（放大 1.4 倍由遊戲做），顏色照下面英文。

> 不用生圖；上傳本體定稿圖。只是換貼圖用的顏色參考，不進 Tripo。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Storm Raven, the evolved form of Raven Fledgling.
Design details:
- Main plumage changes to deep storm blue (#4a6fa5), darker toward the back and wing tips.
- Pale silver-white lightning-shaped streaks painted along the leading edge of each wing and on the tail tips; the eyes glow faint pale blue.
- Same silhouette as the base model: NO new horns, spikes, wings or body parts, NO particles, NO glow except the eyes and the painted markings.
```

---

## 二、幼狼（`pet_wolf`）→ 霜牙狼（`pet_frost_fang`）

### 本體（`pet_wolf`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/pet/pet_wolf_sheet_v1.png`（四腳分開站好，方便四足綁骨；肩高約 0.45 m。）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Wolf Pup, a young grey wolf companion that follows a Norse warrior, about 0.45 meters tall at the shoulder. Neutral standing four-legged pose with all four legs straight, well-separated, and paws planted flat on the ground (clear gap between front/back and left/right legs for clean 3D rigging).
Design details:
- Ash-grey fur (#8a8f96) with a lighter cream chest and muzzle, sculpted as soft solid clumps (NO wispy fur strands).
- Slightly large head and paws of a young wolf, big upright ears, bright amber eyes, short muzzle.
- Thick fluffy tail held straight back and clear of the hind legs.
- Bare neck with no collar.
- No particles, no ground, no props.
```

### 進化配色：霜牙狼（`pet_frost_fang`） 【改樣本：本體換貼圖】

> **做法**：不生圖、不進 Tripo。AGY 用本體模型換貼圖（放大 1.4 倍由遊戲做），顏色照下面英文。

> 不用生圖；上傳本體定稿圖。只是換貼圖用的顏色參考，不進 Tripo。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Frost Fang Wolf, the evolved form of Wolf Pup.
Design details:
- Fur changes to icy pale blue-white (#bfe3f2), shading to light grey on the legs and back.
- Pale frost-crystal patterns painted along the back, shoulders and tail tip like a light rime of ice; the eyes become pale icy blue.
- Same silhouette as the base model: NO new horns, spikes, wings or body parts, NO particles, NO glow except the eyes and the painted markings.
```

---

## 三、小山羊（`pet_goat`）→ 雷蹄山羊（`pet_thunder_hoof`）

### 本體（`pet_goat`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/pet/pet_goat_sheet_v1.png`（四腳分開站好；肩高約 0.5 m。礦坑頭目「失控礦車長」掉蛋。）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Goat Kid, a young mountain goat companion that follows a Norse warrior, about 0.5 meters tall at the shoulder. Neutral standing four-legged pose with all four legs straight, well-separated, and hooves planted flat on the ground (clear gap between front/back and left/right legs for clean 3D rigging).
Design details:
- Cream-beige coat (#d8cfb8) sculpted as short solid curly clumps, slightly darker on the legs.
- Slightly large head with gentle golden eyes, two short thick curved horn nubs, a tiny solid chin tuft.
- Sturdy short legs with dark grey cloven hooves; short upturned tail.
- Bare back with no saddlebags.
- No particles, no ground, no props.
```

### 進化配色：雷蹄山羊（`pet_thunder_hoof`） 【改樣本：本體換貼圖】

> **做法**：不生圖、不進 Tripo。AGY 用本體模型換貼圖（放大 1.4 倍由遊戲做），顏色照下面英文。

> 不用生圖；上傳本體定稿圖。只是換貼圖用的顏色參考，不進 Tripo。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Thunder Hoof Goat, the evolved form of Goat Kid.
Design details:
- Coat changes to bright thunder gold (#f2d14a) on the back and head, fading to pale cream on the belly.
- The hooves and horn nubs become polished dark bronze, with thin painted pale-blue lightning lines running down each leg to the hooves.
- Same silhouette as the base model: NO new horns, spikes, wings or body parts, NO particles, NO glow except the eyes and the painted markings.
```

---

## 四、松鼠信使（`pet_squirrel`）→ 世界樹信使（`pet_world_tree_courier`）

### 本體（`pet_squirrel`） 【Tripo】

> 存至：`%EG_ART_SOURCE%/ref3d/pet/pet_squirrel_sheet_v1.png`（四腳著地站好；身長約 0.4 m（不含尾巴），比真松鼠大，俯視才看得見。尾巴要整塊實心。德瓦林執念掉蛋。）

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: Squirrel Messenger, a red squirrel companion that runs messages for a Norse warrior, about 0.4 meters long without the tail. Neutral standing four-legged pose with all four legs straight, well-separated, and paws planted flat on the ground (clear gap between the legs for clean 3D rigging).
Design details:
- Rich sienna-red fur (#a0522d) with a cream belly, sculpted as soft solid clumps (NO wispy fur strands).
- Slightly large head with big shiny dark eyes and short tufted ears (solid tufts).
- A huge bushy tail sculpted as one thick solid curved mass, curling up and back above the body without touching the back.
- Bare back with no backpack.
- No particles, no ground, no props.
```

### 進化配色：世界樹信使（`pet_world_tree_courier`） 【改樣本：本體換貼圖】

> **做法**：不生圖、不進 Tripo。AGY 用本體模型換貼圖（放大 1.4 倍由遊戲做），顏色照下面英文。

> 不用生圖；上傳本體定稿圖。只是換貼圖用的顏色參考，不進 Tripo。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Left-right symmetric.
Realistic dark-fantasy Norse style, physically based materials, matte surfaces, original design.
Keep the colors named below exactly; do not add other strong colors.

Subject: World Tree Courier, the evolved form of Squirrel Messenger.
Design details:
- Fur changes to deep red-brown on the head and body, with a fresh leaf-green (#6fbf73) tail and ear tufts.
- Pale gold leaf-vein patterns painted along the tail and down the spine, like the veins of a world-tree leaf.
- Same silhouette as the base model: NO new horns, spikes, wings or body parts, NO particles, NO glow except the eyes and the painted markings.
```
