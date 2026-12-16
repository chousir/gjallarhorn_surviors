# 全地圖共用：事件機制物件、事件怪與掉落物 參考圖 Prompt 總表

> 編號用 EV（事件）、L／D／P（戰場掉落）、R（局外資源），和各地圖檔的 A～F 段分開。
> 每張主線圖（之後的分支圖也一樣）都會出現的東西集中在這裡，只做一次；各地圖檔只放該圖專屬的物件（戰術機關、可破壞物、場景物件與怪物）。
> 依據：`story.md` 第五章 A「五大動態事件」與事件排程表、`monster.md` 第四節事件怪（`evt_`）、`docs/plans/phase-06o-events-interactables.md`、`equipment_cards_items.md` 第 3.2、3.3 節（拾取物、掉落 3D 表現、礦石、寵物蛋、劇情道具）、`data/economy/loot.json`、`refine.json`、`pets.json`、`10-agy-props-addendum.md` 第 5、6、11 節、`docs/reports/downloads-inspection.md`（下載庫 70 件）。
> 2026-12-13 由 `loot_weapons_set1.md` 改名改寫：事件物件從 `map01_ashen_marches.md` 第二部 A 段搬過來；第 1 套武器搬到 `player_samples.md` 第六章。

> **【最終版做法分類，2026-12-12】** 每段標題後面的【】標籤就是做法，以標籤為準。下面的存放位置表若和標籤不同，照標籤：只有【Blender＋參考圖】、【Tripo】、【2D】要生圖，其餘不用生。
> - 【素材庫】用下載庫（70 件）或 CC0，不生圖，只改貼圖、比例或降面。
> - 【改樣本】拿已經有的模型（下載庫或本專案先做好的那件）在 Blender 改，不生圖；段內英文是給 AGY 的改法。
> - 【Blender】簡單或模組化的硬物，AGY 照段內英文文字直接建，不生圖。
> - 【Blender＋參考圖】要定造型的硬物（建築、地標、事件物件、武器、機械），生一張三視圖給 AGY。
> - 【Tripo】角色、NPC、怪物、寵物、玩家部件，生三視圖送 Tripo。
> - 【2D】地圖、場景、全身組裝、貼花與貼圖，只生圖不建模。
> - 標「備案」的 prompt 平常不用生，前一個做法做不好時才用。全部檔案的總表在 `00_資產製作分類總表.md`。

## 檔案存放位置對照表

| 段 | 名稱 | ID【提案】 | 做法 | 預算（面／貼圖） | 參考圖放置路徑 |
| --- | --- | --- | --- | --- | --- |
| EV-1 | 古代石火盆（熄滅／點燃） | `prop_ancient_brazier` | Blender＋參考圖；點燃版改樣本 | 3k～6k／1K | `%EG_ART_SOURCE%/ref3d/prop/prop_ancient_brazier_sheet_v1.png` |
| EV-2 | 火冠（火盆強化菁英頭上） | `prop_fire_crown` | Blender＋參考圖 | 0.5k～1.5k／512 | `%EG_ART_SOURCE%/ref3d/prop/prop_fire_crown_sheet_v1.png` |
| EV-3 | 插地號角（號角低鳴） | `prop_horn_beacon` | 改樣本：下載庫 11（備案圖） | 3k～6k／1K | `%EG_ART_SOURCE%/ref3d/prop/prop_horn_beacon_sheet_v1.png`（備案才生） |
| EV-4 | 智慧泉碑（獻眼賭約，延後） | `prop_mimir_stele` | Blender＋參考圖 | 3k～6k／1K | `%EG_ART_SOURCE%/ref3d/prop/prop_mimir_stele_sheet_v1.png` |
| EV-5 | 金袋侏儒傳送門 | `prop_gnome_portal` | Blender＋參考圖 | 3k～6k／1K | `%EG_ART_SOURCE%/ref3d/prop/prop_gnome_portal_sheet_v1.png` |
| EV-6 | 逃竄金袋侏儒 | `evt_greed_gnome` | Tripo | 2.5k～3.5k／1K（VAT） | `%EG_ART_SOURCE%/ref3d/mob/evt_greed_gnome_sheet_v1.png` |
| EV-7 | 前世殘影（第 3 圖起） | `evt_past_echo` | 不生圖：玩家模型＋猩紅 Shader | — | — |
| EV-8 | 神罰代行者（第 4 圖起） | `evt_divine_enforcer` | Tripo；元素配色改樣本 | 25k～40k／2K | `%EG_ART_SOURCE%/ref3d/boss/evt_divine_enforcer_sheet_v1.png` |
| L-0 | 寶箱、魂晶、碎銀 | `soul_shard`、`silver` | 素材庫：下載庫 02、40、26 | — | 不用生圖 |
| D-1 | 掉落模型：單手劍、雙手劍、法杖、頭飾、盾、飾品 | `drop_gear_*` | 改樣本 | 0.8k～1.5k／512 | 不用生圖 |
| D-2 | 掉落模型：上衣、下衣、鞋子 | `drop_gear_armor`、`_bottom`、`_boots` | Blender＋參考圖 | 0.8k～1.5k／512 | `%EG_ART_SOURCE%/ref3d/prop/drop_gear_armor_sheet_v1.png` |
| D-3 | 掉落模型：魔物卡片（卡面刻盧恩符號） | `drop_card` | Blender | 0.8k～1.5k／512 | 不用生圖 |
| P-1 | 烤肉、局外碎銀袋 | `pickup_meat`、`pickup_silver_bag` | Blender＋參考圖 | 0.5k～1.2k／512 | `%EG_ART_SOURCE%/ref3d/prop/pickup_sheet_v1.png` |
| P-2 | 磁鐵 | `pickup_magnet` | Blender | 0.5k～1.2k／512 | 不用生圖 |
| P-3 | 限時藥水（3 種共用） | `pickup_potion` | 素材庫：下載庫 06 | 0.5k～1.2k／512 | 不用生圖 |
| R-1 | 精煉礦石（4 階共用一個模型） | `drop_ore` | Blender；4 階配色改樣本 | 0.5k～1.2k／512 | 不用生圖 |
| R-2 | 寵物蛋（全作 11 隻共用一個模型） | `drop_pet_egg` | Blender；每隻蛋殼花紋改樣本 | 0.5k～1.2k／512 | 不用生圖 |
| R-3 | 盧恩殘頁（每張主線圖首通） | `drop_rune_page` | Blender | 0.5k～1.2k／512 | 不用生圖 |

> 要生的圖：**EV-1、EV-2、EV-4、EV-5、EV-6、EV-8、D-2、P-1 共 8 張**（EV-4 可延後，EV-8 到第 4 圖才用）；EV-3 只有下載庫號角改不好才生備案圖。
> 不在這裡的：地面光圈、點火圈、預警圈、充能環、品質光柱、卡片橘光、傳送門光面、事件小地圖圖示，都由引擎（Shader、粒子）或階段 8 的 2D 圖示做。

## 共用規則

| 項目 | 規則 |
| --- | --- |
| 事件物件（EV-1～EV-5） | 原點 `bottom_center`、正面朝 −Y；每張主線圖共用，不分地圖換材質。只做完整狀態，其他狀態由 AGY 用同一個模型改。火焰、煙、光圈一律引擎做 |
| 事件怪（EV-6～EV-8） | 照怪物管線：A-Pose 空手，一體成形；EV-6 走一般怪 VAT，EV-8 走頭目骨架 |
| 掉落模型（D） | 躺在地上，原點 `bottom_center` 貼地；**55° 俯視下 20～40 像素要分得出是哪一種**（剪影優先，造型簡化、比例略誇大）。**不發光、不做品質配色**：品質光（白、綠、藍、紫、橘；卡片固定橘）由遊戲 shader 加，BaseColor 只用中性的鐵、皮革、布、木色。9 種裝備各一個共用模型，不分階級與套組。預算 800～1,500 面、512 ORM |
| 拾取物（P） | 原點 `bottom_center`；MultiMesh 大量出現。預算 500～1,200 面、512 ORM |
| 特殊材質 | 法杖水晶用 `mat_crystal_emissive`；藥水的玻璃與液體用 `mat_glass_liquid`。BaseColor 不畫光影 |
| 火焰、光柱、粒子 | 一律引擎做，參考圖不畫 |

---

## 一、動態事件物件（每張主線圖共用）

> `story.md` 五大動態事件：號角低鳴、古代火盆、智慧泉碑、前世殘影、逃竄金袋侏儒；第 4 圖起加神罰代行者。

### EV-1. 古代石火盆（`prop_ancient_brazier`） 【Blender＋參考圖】

> 下載庫 16 可當火盆造型參考。536 火山黑日事件；每局 6 座、點火圈半徑 3.5 m。只生熄滅版三視圖，點燃版由模型改。火焰用粒子，模型只做炭火發光。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered granite and black iron PBR materials, matte surfaces, original design.

Subject: Ancient Stone Brazier, a great old ritual fire bowl standing alone in a burnt wasteland, cold and unlit.
Design details:
- About 1.8 meters across at the bowl rim and 1.5 meters tall, solid and heavy, readable from far away.
- A wide, shallow round bowl carved from one block of pale grey granite, its outer face carved with a band of worn angular runes and a ring of crude sun symbols.
- Three thick, short black iron straps clamp around the bowl and run down into a low octagonal granite pedestal with two worn steps.
- The bowl is filled with cold grey ash and a few blackened, unburnt logs; a thin crust of pale ash covers the rim.
- Cracks and chipped edges, dark soot streaks running down the outside.
- No snow, no people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

**EV-1b. 點燃版【改樣本：EV-1】**：不生圖。AGY 用 EV-1 的模型改：灰換成炭火（發光部件用 `mat_crystal_emissive`），符文帶加淡橘發光。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Lit version:
- The ash in the bowl is replaced by a deep bed of glowing orange-red coals and burning logs, the glow lighting the inside of the bowl rim.
- The carved runes on the outer band glow faintly warm orange.
- No visible flames, no smoke, no sparks (flames are added later in the engine).
```

### EV-2. 火冠（`prop_fire_crown`） 【Blender＋參考圖】

> 火盆強化菁英頭頂的燃燒王冠標記；55° 俯視下要一眼認得出來。這張多一個正上方的視角。火焰做成實心的發光造型，粒子之後加。

```text
Reference sheet for 3D modeling. One single small object shown exactly four times in a row, from left to right:
FRONT view, SIDE view, BACK view, and TOP view (looking straight down). Same scale, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, black iron and glowing ember materials, matte surfaces, original design.

Subject: Fire Crown, a floating burning crown that marks an empowered elite enemy.
Design details:
- A thick ring crown of blackened iron about 0.6 meters across and 0.35 meters tall, with seven tall jagged spikes rising from it like flames.
- Each spike is shaped as a solid, stylized flame tongue, its core glowing bright orange-yellow and its edges cooling to dull red and black iron.
- A ring of small glowing coals set into the band between the spikes.
- Bold, chunky silhouette that reads clearly from above; no thin parts, no loose particles, no smoke.
```

### EV-3. 插地號角（`prop_horn_beacon`） 【改樣本：下載庫 11，備案圖】

> **做法**：先用下載庫 11 號角放大到約 2.4 m，在 Blender 改成骨角質＋三道暗銅環（環上符文做發光部件），尖端插進新做的扁石堆底座。放大後太粗糙或不像，才生下面這張（備案）。

> 號角低鳴事件；光圈半徑 7.5 m、小地圖金色號角圖示。斜插進地裡的號角，號口朝上；金色發光只放在符文環。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, dark bronze, horn and weathered stone PBR materials, matte surfaces, original design.

Subject: Horn Beacon, an ancient curved war-horn driven point-first into the ground like a marker, its wide bell mouth rising toward the sky.
Design details:
- About 2.4 meters tall, the horn curving upward in one clean arc; the narrow end buried in a small heap of piled flat stones (a low cairn about 1.2 meters across).
- The horn is made of pale aged bone-horn with three broad dark bronze bands, each band engraved with a ring of angular runes that will glow gold.
- A short strip of torn dark leather and a small iron ring hang from the middle band.
- Weathered, scratched surface, a fine crack near the bell mouth.
- In the FRONT view the bell mouth leans to the right.
- No snow, no people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

### EV-4. 智慧泉碑（`prop_mimir_stele`） 【Blender＋參考圖】

> **延後**：`docs/backlog-v1.1.md` 記著使用者「延到後面再說」，事件還沒排進階段 6O；圖可以先生，也可以等事件定案。

> 密米爾的獻眼賭約；互動圈半徑 2.2 m、小地圖紫色獨眼石碑。紫色發光只放在眼睛與泉口水面。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered dark granite and wet stone PBR materials, matte surfaces, original design.

Subject: Mimir's Stele, a tall dark standing stone marked with a single carved eye, rising over a small dried-up spring basin.
Design details:
- A tall slab of dark grey granite about 2.8 meters high, 1.2 meters wide and 0.5 meters thick, slightly tapered with a rounded top.
- In its upper part, one large carved open eye inside a ring of angular runes; the eye socket is deep and hollow (it will glow violet).
- Long carved lines run down from the eye like tears, ending in a low round stone basin at the foot of the stele, about 1.4 meters across, holding a thin film of dark still water (it will glow violet faintly).
- Worn edges, pale lichen-like ash crust in the carvings, a few offering stones stacked on the basin rim.
- No snow, no people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

### EV-5. 金袋侏儒傳送門（`prop_gnome_portal`） 【Blender＋參考圖】

> 下載庫 17 遠征拱門是 3.2 m 的方拱，和這個雙手托著的小圓環不同，所以要生圖。

> 金袋侏儒出場與逃走的門；侏儒身高約 1 m，門不要太大。門框實體，中間的光面用 `mat_crystal_emissive`、偏金色。

```text
Reference sheet for 3D modeling. One single object shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, dark bronze, gold and weathered stone PBR materials, matte surfaces, original design.

Subject: Gnome Portal, a small upright ring gate of dwarven make standing on the ground, used by a fleeing treasure gnome.
Design details:
- A round ring frame about 2.2 meters tall and 2 meters wide, made of thick dark bronze segments riveted together, with gold inlaid rune plates set into the ring at even spacing.
- The ring stands in a low stone base shaped like two clasping hands, about 0.4 meters tall.
- A few gold coins and a small spilled coin sack lie on the base.
- The inside of the ring is a flat, smooth disc surface (it will be a glowing gold portal effect), slightly recessed.
- No snow, no people, no smoke, no fire particles, no sparks (effects are added later in the engine).
```

---

## 二、事件怪（`evt_` 前綴，跨地圖生成，不設專屬卡片）

### EV-6. 逃竄金袋侏儒（`evt_greed_gnome`） 【Tripo】

> `monster.md` 第四節：高 1.3 m、矮胖狡猾；戴塞滿金幣的破尖帽，背後扛一顆比身體大兩倍、快撐破的布金袋（金光由引擎做）。骨架 `SK_HUM_L`，`08-asset-pipeline.md` P3 一般怪：一體成形、VAT。動作要逃跑、回頭拍屁股嘲諷、跳進傳送門（EV-5）。金袋要和手腳分開，綁在脊椎上當剛體。
> 2026-12-14（第 5 批前依第 1～4 批 Tripo 實測微調）：明定尖帽尾端**往後彎**維持左右對稱、巨型金袋高背於上背且與外展 A-Pose 雙臂及分開雙腿保留清晰空隙（避免 Tripo 將金袋與手肘／大腿黏連、方便 `SK_HUM_L` 綁骨與拍屁股嘲諷動作）。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no ground shadow, no pedestal, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Subject: Greed Gnome, a sly, stout little treasure gnome about 1.3 meters tall who flees from the hero carrying an oversized bulging sack of gold. Clean 45-degree A-pose with both arms extended clearly outward away from the torso and sack, empty open hands with separated fingers, short stout legs standing wide apart with clear gap between thighs, flat heavy boots planted firmly on the ground.
Design details:
- Short, stout and round-bellied dwarven proportions; oversized crooked nose, small mischievous narrowed eyes, a wide sly grin, and a thick braided grey-brown beard tucked neatly under his belt (beard stays flush on chest, not hanging below waist).
- A battered, tall pointed felt hat whose bent tip droops straight backward (keeping strict left-right symmetry in front and back views); gleaming tarnished gold coins are stuffed visibly around the leather hatband.
- A heavily patched brown wool tunic, a thick worn leather belt with a chunky brass buckle and small coin pouches at the hips, baggy dark wool trousers tucked into thick-soled iron-toed leather boots.
- Strapped high onto his upper back, a giant bulging burlap-and-leather treasure sack much wider and taller than his torso, bound tightly with thick crossed hemp ropes over both shoulders and cinched with a rope neck at the top; the overstuffed cloth is patched, stretched tight, and splitting along an upper seam with several thick gold coins poking out.
- Crucial geometry separation for 3D rigging: the giant sack sits high behind his upper back and bulges far backward in the SIDE view, leaving clear empty background gaps between the sack and both extended arms/elbows, and leaving his buttocks and wide-set legs completely visible below the sack in the BACK view.
- Bold, unmistakable silhouette readable from high 55-degree isometric camera: the tall pointed hat and the massive bulging sack behind his back.
- No weapon, no shield, no lantern, no floating coins, no glow, no light rays, no sparkles, no particles.
```

### EV-7. 前世殘影（`evt_past_echo`） 【不用生圖：玩家模型＋猩紅 Shader】

> 第 3 圖取得【凍港航海日誌】後才出現。外觀是「歷代劍士或法師的剪影」，用玩家現有的職業模型與裝備，套高對比猩紅能量邊框與殘影軌跡 Shader（`monster.md` 第四節），不另做模型、不生圖。

### EV-8. 神罰代行者（`evt_divine_enforcer`） 【Tripo】（後期：第 4 圖起）

> `monster.md` 第四節：高 3.6 m，無面的純金／元素光甲神族肅清衛士，背後展開神紋光環；套用最後一位被拒神明的元素色。只做**一個模型**，各神明的元素配色由 AGY 換貼圖與發光色（改樣本），不另生圖。骨架 `SK_HUM_H`，頭目級預算；武器依神明招式模組另掛，等神明招式定案再做。

```text
Reference sheet for 3D modeling. One single subject shown exactly three times in a row, from left to right:
FRONT view, SIDE view (facing left edge), BACK view. Same scale, same ground line, evenly spaced, orthographic look.
Left-right symmetric. Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, intricate weathered PBR materials, matte surfaces, original design.

Subject: Divine Enforcer, a towering 3.6-meter faceless warden of the gods sent down to punish an oath-breaker. Clean A-pose, empty hands with separated fingers, feet flat on the ground.
Design details:
- Tall, broad-shouldered, heroic proportions, clad head to toe in smooth plate armor of pale burnished gold with crisp engraved Norse knotwork bands.
- The helmet has no face: a smooth, featureless gold mask with one thin horizontal slit and no visible eyes.
- A long white-and-gold tabard hangs in separate front and back panels from the belt to the knees, so the legs stay clearly separated.
- A large flat ring halo mounted upright behind the shoulders, about 1.6 meters across, engraved with a ring of runes; the halo is a separate solid part that does not touch the head.
- Armor trims, rune grooves and the halo carvings are plain gold here; they will be recolored per element and made to glow later.
- No weapon, no wings, no cape, no particles, no light rays.
```

**EV-8b. 元素配色【改樣本：EV-8】**：不生圖。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.

Element recolor versions (one per god element; keep the gold plate as the base, change only trims, rune grooves, halo carvings and the tabard):
- Fire: trims and runes glowing ember orange-red, tabard deep crimson.
- Water / frost: trims and runes glowing ice blue, tabard pale frost blue.
- Wind / lightning: trims and runes glowing pale electric cyan-white, tabard storm grey.
- Earth: trims and runes glowing warm amber, tabard dark moss green.
- Holy: trims and runes glowing bright white-gold, tabard pure white.
- Shadow: trims and runes glowing deep violet, tabard near-black.
Use only the elements the god list actually needs; skip the rest.
```

---

## 三、戰場掉落與拾取物（每張圖都會掉）

### L-0. 沿用下載庫的件 【素材庫】

> 不用生圖，給 AGY 或專案的備註。

- **寶箱 ← 02 `loot_treasure_chest`**：1.09×0.66×0.70 m，19,320 面，降到 3,000～6,000。
- **魂晶 ← 40 `xp_rune_gem`**：188 面、沒有貼圖；專案套 `mat_crystal_emissive`。
- **碎銀 ← 26 `loot_gold_coin`**：BaseColor 改成舊銀色（偏灰、帶黑垢）；地上一次是一枚，數量由 MultiMesh 處理。

### 掉落模型（D）

> 9 種裝備的掉落模型**不分階級與套組**，只要一眼看得出是哪一種。已經有模型的 6 種（三種武器、頭飾、盾、飾品）由 AGY 從現有模型簡化，只有上衣、下衣、鞋子要生一張圖。
> 簡化原則（D-1 和 D-2 都適用）：剪影優先、粗厚、比例略誇大，躺平貼地；不發光、不做品質色，BaseColor 只用中性的鐵、皮革、布、木色。

### 掉落模型共用段（D-2 生圖時先貼）

```text
Reference sheet for 3D modeling of game loot drop models. Three separate objects side by side in three columns, evenly spaced, the same scale.
Each object is shown exactly twice in its column: TOP row = TOP view looking straight down at the object lying flat on the ground; BOTTOM row = FRONT view at ground level of the same object lying flat.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

These are simplified, chunky, slightly oversized pickup models seen from high above in an action game. Each object must be instantly recognizable by its silhouette even when very small: bold simple shapes, thick parts, no thin fiddly details.
Neutral materials only: dark iron, steel grey, brown leather, undyed linen, grey-brown wood. No glow, no light effects, no colored gems, no blue, green, purple, gold or orange coloring (quality glow is added later in the engine).
Every object lies naturally on the ground, resting flat and stable.
```

### D-1. 由現有模型簡化的 6 件 【改樣本】

> **做法**：不生圖。AGY 拿下面的模型在 Blender 簡化成掉落版（降到 800～1,500 面、512 ORM、加粗邊緣、比例略放大），換成中性材質，躺平貼地、原點 `bottom_center`。

| 掉落模型 | 樣本 | 改法 |
| --- | --- | --- |
| `drop_gear_one_hand_sword` 單手劍 | 下載庫 04 闊劍（`player_samples.md` W-1） | 約 0.9 m，護手和劍首加粗，劍身中線溝保留 |
| `drop_gear_two_hand_sword` 雙手劍 | 下載庫 66 巨劍（`player_samples.md` W-2） | 約 1.4 m，要明顯比單手劍長、寬 |
| `drop_gear_staff` 法杖 | 古木法杖（`player_samples.md` W-3） | 約 1.5 m，水晶換成不發光的灰石頭，叉狀杖頭加粗 |
| `drop_gear_head` 頭飾 | 下載庫 14 北地鐵盔 | 側躺，讓圓頂和開口都看得到 |
| `drop_gear_shield` 盾 | 鳶盾（`player_samples.md` W-4） | 正面朝上平放，上圓下尖的輪廓要明顯 |
| `drop_gear_accessory` 飾品 | 下載庫 24 銅項鍊（可加 23 戒指當臂環） | 放大到約 0.3 m，鍊子加粗，平放 |

三把武器擺同一個斜角，長短差別一眼看得出來。

### D-2. 防具類：上衣、下衣、鞋子 【Blender＋參考圖】

```text
The three objects, from left to right:
1. Upper armor (about 0.75 meters wide): a sleeveless mail shirt over a quilted linen tunic, laid flat on the ground like a folded garment with the shoulders spread wide, a leather belt across the waist; the T-shaped silhouette must be obvious.
2. Lower armor (about 0.9 meters long): a pair of quilted linen trousers with iron knee plates, laid flat with the two legs clearly separated in an upside-down V shape, a leather waistband at the top.
3. Boots (a pair, about 0.35 meters long each): two chunky leather boots with thick soles and iron toe caps, one standing upright and one lying on its side next to it, so the boot shape reads clearly.
```

### D-3. 魔物卡片（`drop_card`） 【Blender】

> **做法**：不生圖。卡片是帶框的厚板，AGY 照下面英文建。

> 全作所有魔物卡片共用這一個模型，遊戲固定加橘光。**卡面直接刻一個盧恩符號，不留空白、不貼各怪的插畫**（使用者 2026-12-13：統一卡片掉落物的樣子）；每張卡的插畫只用在介面上。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.

Subject: a monster card dropped on the battlefield, a thick, sturdy card made like a small carved plaque, oversized so it reads from high above.
Design details:
- About 0.35 meters wide and 0.5 meters tall, about 2 centimeters thick, lying flat face up.
- A portrait rectangle with slightly rounded corners. A raised frame of dark aged bronze runs around the edge, with an interlaced Norse knot ornament in each of the four corners.
- A small raised tab sticks up from the middle of the top edge, like a label tab, with an empty round socket set into it (the socket is empty, no gem).
- Inside the frame, a large flat recessed panel of pale, worn parchment-colored material. In the middle of the panel, one large Norse rune is carved deep into the surface and inlaid with dark aged bronze, filling about two-thirds of the panel height, bold and simple so it reads from high above; use the rune Algiz, a vertical stroke with two strokes branching up and out like an upright fork.
- Below the panel, a narrow plain name plate strip with no text.
- The back is plain dark bronze with one large knot emblem in the center.
- No glow, no colored gems, no text, no letters, no pictures on the card face other than the one carved rune.
```

### 拾取物（P）

### P-1. 烤肉、碎銀袋 【Blender＋參考圖】

> 只生烤肉和碎銀袋。**磁鐵**和**藥水**不生圖，見下面 P-2、P-3。

```text
Reference sheet for 3D modeling of game pickup items. Two separate objects side by side in two columns, evenly spaced, each at its own real size.
Each object is shown exactly twice in its column: TOP row = FRONT view; BOTTOM row = TOP view looking straight down.
Plain flat light-grey background (#d9d9d9). Flat shadowless studio lighting, no cast shadows, no text, no labels, no watermark.
Wide 16:9 image, highest resolution available.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces, original design.
These are small pickups that appear in large numbers on the ground in an action game seen from high above: bold simple shapes, thick parts, clear silhouettes, slightly oversized.

The two objects, from left to right:
1. Roasted meat (about 0.3 meters long): a big roasted leg of meat on a thick bone, crisp dark-brown skin with charred edges, the bone end sticking out clearly; lying on its side.
2. Silver pouch (about 0.25 meters tall): a fat leather coin pouch tied shut at the neck with a cord, sitting upright and bulging, with three old silver coins spilled in front of it; worn grey-black silver.
No glow, no sparkles, no steam, no particles.
```

### P-2. 磁鐵（`pickup_magnet`） 【Blender】

> **做法**：不生圖，AGY 照下面英文建。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces. Small pickup seen from high above: bold simple shape, thick parts, slightly oversized, 500 to 1,200 faces.
Magnet (about 0.25 meters across): a thick horseshoe-shaped lodestone of dark iron, its two arms ending in polished steel caps, with two raised bands of simple knot pattern on the curve; lying flat. No glow.
```

### P-3. 限時藥水（`pickup_potion`） 【素材庫：下載庫 06】

> **做法**：不生圖。用下載庫 06 藥水瓶（20,976 面）降到 500～1,200 面、512 ORM；瓶子用 `mat_glass_liquid`，三種限時藥水（洞察、歷練、聚財）共用這一個瓶子，液體顏色由遊戲參數區分。瓶塞加深色蠟封和麻繩小皮牌。

---

## 四、局外資源與劇情掉落（每張圖都會掉，模型共用）

### R-1. 精煉礦石（`drop_ore`） 【Blender】

> 火盆強化菁英、頭目、礦脈都會掉；`refine.json` 4 階：`ore_bog_iron` 粗鍛灰燼礦（T1）、`ore_star_iron` 深淵赤鐵礦（T2）、`ore_thunder_giant` 雷紋巨人礦（T3）、`ore_void_relic` 星淵神骸礦（T4）。做一個模型，4 階只換礦脈顏色（R-1b）。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces. Small pickup seen from high above: bold simple shape, thick parts, slightly oversized, 500 to 1,200 faces.
Refining ore (about 0.3 meters across): a chunky fist-sized lump of rough dark rock split open on one side, showing thick angular veins of metal ore running through it; it sits flat and stable on the ground. Build one base model with the veins as a separate material slot so the four tiers only change the vein color. No glow in the base color.
```

**R-1b. 4 階礦脈配色【改樣本：R-1】**：不生圖。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.

Four tier versions (change only the rock tint and the vein material):
- T1 ore_bog_iron: ash-grey rock with dull rust-brown iron veins.
- T2 ore_star_iron: near-black rock with deep red iron veins and a dark crimson metallic sheen.
- T3 ore_thunder_giant: pale grey granite with pale blue-white veins shaped like branching lightning.
- T4 ore_void_relic: dark violet-black rock with veins of deep violet crystal and tiny pale star specks.
```

### R-2. 寵物蛋（`drop_pet_egg`） 【Blender】

> 每張主線圖的頭目或災主掉（`pets.json`，10%）；全作 11 隻寵物共用一個蛋模型，每隻只換蛋殼花紋（R-2b）。現在要做的是主線 1～2 的 4 隻，其餘 7 隻等寵物定案再加。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces. Small pickup seen from high above: bold simple shape, slightly oversized, 500 to 1,200 faces.
Pet egg (about 0.35 meters tall): one large egg with a thick matte shell, standing upright in a small low nest ring of woven dry twigs and straw about 0.4 meters across. Build the shell with its own material and UV so each pet only changes the shell pattern. No cracks, no glow, no creature visible.
```

**R-2b. 蛋殼花紋【改樣本：R-2】**：不生圖。

```text
AGY variant brief (no reference image). Do NOT model from scratch: start from the existing base model named in the note above, keep its shape, proportions and materials, and change only what is listed below.

Shell pattern versions (change only the shell texture):
- pet_raven: dark slate-grey shell with fine storm-blue speckles.
- pet_wolf: pale grey shell with darker grey streaks like wolf fur.
- pet_goat: cream shell with brown spiral bands like a goat horn.
- pet_squirrel: warm russet-brown shell with small acorn-shaped spots.
```

### R-3. 盧恩殘頁（`drop_rune_page`） 【Blender】

> 主線 1～9 首次通關災主必掉，每張圖一頁（`story.md` 第三章）；全部共用一個模型，第幾頁由介面顯示，掉落光由引擎做。第一章另有【裂紋號角拓片】，只出現一次，等劇情道具一起規劃。

```text
AGY Blender brief (no reference image). Build this directly in Blender from the text below; origin, facing and budget follow 10-agy-props-addendum.md and the table in this file.
Realistic dark-fantasy Norse style, weathered PBR materials, matte surfaces. Small pickup seen from high above: bold simple shape, slightly oversized, 500 to 1,200 faces.
Rune page (about 0.4 meters long): a thick torn leaf of old vellum, its edges burnt and ragged, half rolled around a short carved bone rod and lying flat on the ground; the open part shows rows of dark carved angular runes. Make the vellum thick enough to read as a solid shape from above. No glow, no light rays.
```

---

## 生成後的檢查清單（不合就重生）

- [ ] 背景是 #d9d9d9 純色，沒有文字、標籤、陰影。
- [ ] 事件物件：三個角度是同一件；沒有畫火焰、煙、光圈；火冠的正上方視角看得出王冠。
- [ ] 金袋侏儒：A-Pose 空手、金袋和手腳分開；尖帽和金袋縮小後還認得出來。
- [ ] 神罰代行者：臉是無五官的金面具；光環和頭分開；沒有武器、沒有翅膀。
- [ ] 掉落模型：每件縮到很小（約 30 像素）還分得出是哪一種；沒有發光、沒有品質色（藍、綠、紫、金、橘）。
- [ ] 上衣、下衣、鞋子三件縮小後不會看成同一團。
- [ ] 卡片：卡面中央只有一個刻出來的盧恩符號（俯視看得出來），名牌區沒有字，頂端頁籤的寶石座是空的。
