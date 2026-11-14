# 遊戲 UI 與遊玩畫面展示圖：Gemini 提示詞（第一批）

> 狀態：**草案，供使用者試生成**（2026-11-14）。對應 `respones.md` 第 3 點，這是資產工作的第一優先。
> 用途：先看到「成品大概長怎樣」，定案的圖之後當作階段 4～8 做介面與美術時的目標。它們是設計參考，**不是遊戲內的素材**。

## 使用方式

1. 開一個新的 Gemini 對話，選影像生成（建議用最高階的影像模型，長寬比 16:9）。
2. **每一張都先貼「共用風格段」，再貼該畫面的提示詞**（兩段合成一則訊息）。同一個對話連續生成，風格比較一致。
3. 第一張建議先生 `02_battle_marches_horde`。滿意之後，後面每一張都可以加一句：`Match the art style and UI style of the previous image exactly.`
4. 想讓版面更接近我們現有的灰盒畫面時，可以把 `.artifacts/` 裡的截圖一起上傳當「版面草圖」（見各畫面的「可附圖」），並在提示詞最前面加：`Use the attached image only as a layout wireframe; repaint everything in the style described below.`
5. **不要上傳 `_reference/` 裡的參考遊戲截圖**，也不要在提示詞裡寫任何現有遊戲、作品或畫家的名字（專案的原創性界線）。版面結構我已經用文字寫進提示詞了。
6. 畫面上的中文字 AI 可能寫錯，展示圖階段可以接受；重點是版面、配色、質感、氣氛。

## 放置位置與檔名

- 位置：`art_source/mockups/`（我已建立這個目錄，裡面有 `.gdignore`，Godot 不會匯入）。
- 檔名：`<編號>_<畫面名>_v<版次>.png`，例如 `02_battle_marches_horde_v1.png`。同一個畫面重生成就遞增 `v2`、`v3`；你挑中的那張另存一份 `<編號>_<畫面名>_final.png`。
- 放好之後告訴我，我會逐張看圖，整理成「定案的視覺規格」（配色、邊框、字級、版面座標），再回頭和規劃書對齊。

## 共用風格段（每張都貼）

```text
GLOBAL STYLE — screenshot of an original PC action RPG (not based on any existing game).
World: Norse-mythology dark fantasy, fully 3D, realistic proportions and physically based materials
(forged steel, chainmail, linen, weathered wood, wolf fur, rough stone). Cold northern palette
(slate grey, ash, pine green, frost blue) contrasted by warm light from fire and spell effects.
Readability first: clean silhouettes, soft rim light on the hero, the scene is never murky.
Camera for gameplay scenes: fixed high-angle view looking down at about 55 degrees with a narrow
field of view (near-isometric). No horizon and no sky visible. The hero is small, about 1/12 of the
screen height, standing near the center of the screen.
UI style: flat dark iron-grey panels (#1c1f26, 92% opaque) with thin gilded-gold borders (#c9a227),
small Norse knotwork engravings at panel corners, parchment-colored inner pages for text-heavy
windows, tiny ruby-red and sapphire-blue gem accents. Square corners with a slight bevel.
No rounded bubbly shapes, no glossy gradients, no blue-and-white color scheme.
Titles in an elegant serif typeface, body text in a clean sans-serif. All UI text is Traditional
Chinese, written exactly as given in quotes. Item rarity colors: white, green, blue, purple, orange.
Output: 16:9, 1920x1080 or larger, sharp UI, no watermark, no real-world logos.
```

---

## A. 遠征（局內）畫面

### 01_battle_marches_early — 灰燼原野，開場 20 秒

可附圖：`.artifacts/combat_basic/` 的開場截圖。

```text
Gameplay screenshot, first seconds of a run. Location: a cold open heathland at overcast noon —
dry grass, patches of grey ash and mud, a few scattered pines and mossy boulders, a broken stone wall.
Hero: a male swordsman in steel plate over chainmail with a blue cloak, broadsword and round shield,
mid-swing at a single wild boar. Only five boars on screen, spread out, walking toward him.
A few small glowing blue crystal shards lie on the ground. A small white damage number "74" above the boar.
A thin green health bar under the hero's feet.
HUD: top-left a framed hero portrait with name "艾瑞克・劍士", a red HP bar "148 / 148", a blue
experience bar and a round level badge "Lv 1". Top-center a timer "00:20"; under it three small plaques:
a skull icon with "3", a silver-coin icon with "2", a chest icon with "30"; under them small text "正午・陰".
Top-right a square minimap with gold frame showing terrain outline and a hero arrow, title
"灰燼原野 (112, 87)", with small "+", "−" and a bar-chart button.
Bottom-center a skill bar of five square slots: the first holds a sword icon with "Lv.1", the other four are empty.
Directly above it a row of five smaller empty item slots.
```

### 02_battle_marches_horde — 灰燼原野，6 分多鐘的怪群（建議第一張生這張）

可附圖：`.artifacts/stress_600/` 或 `.artifacts/combat_basic/` 的混戰截圖。

```text
The Swordsman hero stands near the center of the screen, surrounded and closed in on from all directions by a dense, tide-like horde of approximately 20 enemies: undead ghoul warriors wielding rusted battleaxes, ash wolves, giant toads, low-flying ravens, swarms of small twig-like treants, and a larger elite troll glowing with a faint golden outline. Active skill effect: A ring of fire erupts around the hero, illuminating nearby enemies in fiery orange-red and casting dynamic light and shadows across the ground and foes. Floating across the screen are numerous white damage numbers, a few larger golden critical hit numbers, and a small red damage-taken number above the hero's head. Dozens of small blue and green crystal shards and small silver coins are scattered on the ground.
Along the right edge sits a glowing small golden treasure chest, with a small chest icon on the minimap indicating its location. HUD Interface: In the top-left corner is the character portrait frame labeled "艾瑞克・劍士", a health bar reading "212 / 260", an experience bar, and a level badge reading "Lv 17", with a row of three small buff status icons underneath.
At the top center is a timer reading "06:42", beneath which sits a stat nameplate featuring a skull icon "1,284", a silver coin icon "96", and a treasure chest icon "117", with smaller text below reading "黃昏・起霧". In the top-right corner is a gold-framed minimap labeled "灰燼原野 (98, 143)".
At the bottom center are five skill slots completely filled with distinct icons (Sword Slash, Flame Burst, Sword Wave, Whirlwind Slash, War Cry). Two of them are darkened in a cooldown state, displaying cooldown numbers "3" and "11" respectively, and each skill slot features a small "Lv" level indicator (randomly assigned between 1 and 5). Above the skill bar are five small item slots, three of which contain items (a red potion, a rune talisman, and a bowl of stew), with small "Lv" level indicators (randomly assigned between 1 and 5) attached.
```

### 03_battle_marches_boss — 灰燼原野，災主戰

```text
Gameplay screenshot, boss fight at night under cold moonlight with drifting snow.
The swordsman hero faces a colossal frost-maned dire wolf, about six times the hero's size, pale blue
frost mist pouring from its jaws. On the ground in front of the wolf a large translucent red cone marks
the area its frost breath is about to hit; a smaller red circle marks where it will pounce.
The hero's own incoming skill is marked by a golden circle. A dozen smaller grey wolves circle around.
Across the top of the screen, under the timer, a wide boss health bar with gilded end caps, 60% full,
labelled "霜鬃・巨狼之裔". A dramatic banner across the upper middle reads "災主降臨".
The rest of the HUD as usual: top-left hero portrait frame with HP "301 / 388" and "Lv 31",
top-center timer "12:07" with kill, silver and chest plaques, top-right minimap with a red boss marker,
bottom-center five filled skill slots and five item slots (four filled, one with an orange legendary border).
```

### 04_battle_deeps_mage — 廢棄礦坑，魔法師

```text
Gameplay screenshot inside an abandoned dwarven mine: dark rock walls, timber supports, rusted mine-cart
rails, a glowing forge in the corner as the main warm light source, pools of shadow.
Hero: a female mage in a deep-blue hooded robe with fur trim, holding a wooden staff topped with a
glowing crystal that lights the floor around her.
She is fighting about 80 enemies: corrupted dwarf miners with pickaxes, armored rock beetles,
swarms of cave bats, a lumbering rust golem. Active spells: a curved wall of fire blocking a tunnel,
a chain of white-blue lightning jumping between five enemies, three small fireballs orbiting the hero,
an icy blizzard area with a golden warning circle at its edge. Each spell casts colored light on walls and enemies.
Floating damage numbers, blue crystal shards on the ground.
HUD: top-left portrait frame "希爾達・魔法師", HP "96 / 131", experience bar, "Lv 22".
Top-center timer "08:15" with plaques skull "903", silver coin "41", chest "150"; small text "地底・悶熱".
Top-right minimap of narrow tunnels titled "廢棄礦坑 (54, 61)".
Bottom-center five skill slots (magic bolt, fire wall, chain lightning, orbiting flames, blizzard)
and five item slots above.
```

### 05_levelup — 升級三選一

可附圖：`.artifacts/privileges_ui/01_levelup_buttons.png`（版面草圖）。

```text
Level-up choice screen overlaid on the paused, darkened heathland battle (60% black dim).
Top-center a large serif title "升級！", under it a line "Lv 8：傷害 +3%・最大 HP +0.5%".
Under that a row of five small square skill icons with level numbers (the hero's current skills).
Center: three tall cards side by side, each a dark iron panel with a gilded frame and knotwork corners,
numbered "1", "2", "3" in the top-left corner.
Card 1 (white border, common): tag "強化", skill icon, name "狂擊", line "Lv.2 → Lv.3", effect "傷害 +10%", rarity text "普通".
Card 2 (blue glowing border, rare): tag "強化", icon, name "烈焰爆斬", "Lv.1 → Lv.2", effect "範圍 +20%", rarity text "稀有", and a small gold mark "×3" next to the number.
Card 3 (pale-gold border): tag "技能", a red label "新！", icon, name "旋風斬", line "範圍・冷卻 6 秒", description "持續旋轉攻擊周圍的敵人。".
Under each card a row of three small buttons: "重抽 2", "專注 1", "放逐 1".
Under the cards a wider button "重抽全部 1" and a hint line "選一張卡片（1–3）".
At the bottom the normal skill bar and HP bar remain visible but dimmed.
```

### 06_chest — 寶箱（道具與神祇）

可附圖：`.artifacts/privileges_ui/04_chest_swap.png`。

```text
Treasure-chest choice screen overlaid on the paused, darkened battle. In the background, slightly
visible, an opened iron-bound wooden chest spilling golden light.
Top-center serif title "寶箱", under it "選擇一件道具・−57 碎銀", then a row of five item slots
labelled "道具 2 / 5" with two filled.
Three tall gilded cards:
Card 1 (green border): tag "靈藥", a red label "新！", potion icon, name "爆擊靈藥", effect "爆擊率 +2%", rarity "優良".
Card 2 (orange glowing border, legendary, the most ornate, with faint runes): tag "神祇", label "新！",
an emblem of a one-handed war god, name "提爾（處刑之神）", line "轉化：狂擊",
description "狂擊爆擊率 +25%、爆擊傷害 +50%。", rarity "傳說".
Card 3 (purple border): tag "料理", label "+1", bowl-of-stew icon, name "熊肉燉鍋", line "Lv.1 → Lv.2",
effect "STR +4（合計 STR +7）", rarity "史詩".
Under each card three small buttons "重抽 2", "專注 1", "放逐 1"; below, "重抽全部 0" greyed out and "選一張卡片（1–3）".
```

### 07_pause — 暫停選單

```text
Pause menu over the frozen, darkened battle. A single narrow vertical iron panel with gilded frame in
the center, serif title "暫停", three stacked buttons "繼續遠征", "選項", "放棄遠征" (the last one with a
dark red tint). To the left of the panel a parchment sheet titled "本局技能" listing five skills with
icons, levels and their upgrades; to the right a parchment sheet titled "本局道具" listing three items.
Bottom hint "Esc 繼續".
```

### 08_result — 結算畫面（通關）

```text
Run result screen. Background: the heathland at dawn, enemies gone, the hero kneeling with sword planted.
A wide central iron panel with gilded frame and a large serif title "遠征凱旋" with small laurel and rune ornaments.
Left column, statistics on parchment: "存活時間 12:48", "擊殺數 2,417", "本局等級 Lv.32", "災主 霜鬃・巨狼之裔 已討伐".
Middle column titled "技能傷害排行": five rows, each with a skill icon, name, a horizontal bar, total damage and percentage
(e.g. "烈焰爆斬 412,880 31%").
Right column titled "戰利品": "Base 經驗 +1,840", "Job 經驗 +920", "碎銀 +356", then a grid of six equipment icons
with rarity-colored borders and two monster cards.
Bottom buttons: "返回號角堡" (primary, gold) and "再次遠征".
```

### 09_hud_tooltip — 技能 tooltip 與傷害統計

可附圖：`.artifacts/hud_stats/02_tooltip.png`。

```text
Gameplay screenshot of the heathland battle (moderate enemy count) focused on two UI panels.
A tooltip panel floats above the second skill slot of the bottom skill bar: dark iron with gold border,
title "狂擊　Lv.4", tag line "單體", then rows: "每擊傷害 177", "總傷害 354", "冷卻 2.92 秒（−21%）",
"數量 2 目標", "爆擊率 12.3%", "二重詠唱 3.4%", "強化：傷害 +20%、數量 +1", "神祇：提爾　精煉 2".
On the right side under the minimap, a narrow panel titled "傷害統計" with five rows: skill icon, name,
total damage, DPS and a percentage bar, plus a total row at the bottom.
The rest of the HUD as in the other battle screenshots.
```

---

## B. 主城與局外介面

### 10_title — 標題畫面

可附圖：`assets/branding/logo_source.jpg`（我們自己的 Logo；加一句 `Place the attached logo at the top center, unchanged.`）。

```text
Title screen. A wide cinematic painting-like 3D scene: a lone watchman on a cliff fortress blowing a great
curved horn at twilight, a faint rainbow bridge arcing into storm clouds, torches and banners on stone walls,
snow drifting. Leave the top-center third free for the game logo.
Lower-center a vertical list of four menu entries in serif type with thin gold underlines:
"開始遠征", "選擇角色", "設定", "離開". Bottom-right small text "v1.0". Bottom-left a tiny rune ornament.
```

### 11_character_select — 選擇角色

```text
Character selection screen. Background: interior of a timber mead hall lit by a long hearth.
Three realistic 3D characters stand on a low stone dais in the center: a male swordsman in plate and
chainmail, a female mage in a blue robe with staff, and one empty silhouette slot with a "+" mark.
The selected swordsman is lit by a warm spotlight. Under each character a small iron nameplate:
"艾瑞克　劍士　Base Lv 23", "希爾達　魔法師　Base Lv 11", "建立新角色".
Right side: a parchment panel summarising the selected character: "戰備值 412", "Job Lv 18",
"最遠遠征：廢棄礦坑", and six small attribute values. Bottom buttons: "進入號角堡" (gold), "刪除角色", "返回".
```

### 12_character_create — 建立角色

```text
Character creation screen. Left third: a realistic 3D preview of a female swordsman on a round stone
pedestal, with rotate arrows under it and a class summary on parchment
("劍士 — 血量與護甲都很高，近戰攻擊強勁。", "HP 130・護甲 1").
Right two-thirds: one tall iron panel with gilded frame titled "建立角色", containing from top to bottom:
a text field "名稱"; "性別" with two toggle buttons "男性" "女性";
"職業" with two large tiles "劍士" (sword emblem, selected) and "魔法師" (staff emblem);
"髮型" with left/right arrows and "3 / 8"; "髮色" a row of eight round color swatches;
"服裝顏色" a row of eight color swatches;
"素質" a two-column grid of six rows STR, AGI, VIT, INT, DEX, LUK, each with "−", a value, "+" and small text
"消耗 2"; on the right "剩餘點數：48".
Bottom-right buttons "隨機", "取消", "建立" (gold).
```

### 13_hub — 主城：號角堡・盟誓廣場

```text
Hub town screenshot, same fixed high-angle camera as gameplay. A stone-paved oath plaza inside a Norse
cliff fortress at warm dusk: in the center a tall monument shaped like a great curved war horn on a
carved pedestal, braziers burning around it, timber-and-stone longhouse facades with dragon-head gables,
hanging banners, light snow on roof edges.
The player's swordsman stands near the monument. Five NPCs stand at their own stations around the plaza,
each with a small floating iron nameplate: a winged-helm valkyrie commander by a war table "女武神統領・希格倫";
a stout dwarf merchant with a loaded cart "侏儒行商・布洛克"; a dwarf smith at a rune-glowing anvil
"符文鐵匠・辛德里"; a bard with a lyre and a large book "吟遊史官・布拉吉"; a beast tamer woman with a
raven on her arm and a wolf pup at her feet "馴獸師・艾拉".
UI: top-center a small plaque "號角堡・盟誓廣場". Top-right three small buttons "角色 C", "切換角色 X", "選項 Esc".
Bottom-center an interaction prompt button "與統領交談　Space". Top-left a compact hero plate with portrait,
"艾瑞克　Base Lv 23" and currencies: silver-coin icon "12,480", seal icon "36".
```

### 14_map_select — 遠征選圖

```text
Expedition map-selection window over the dimmed hub. A large iron window with gilded frame titled "遠征".
Top-left small text "你的戰備值：412".
Left column: a scrollable list of four map entries, each a row with a painted thumbnail, name, boss name
and a level range tag: "灰燼原野　災主：霜鬃　Lv 1–8　已通關" (selected, gold outline),
"廢棄礦坑　災主：法夫尼爾之影　Lv 9–14　可挑戰", then two locked rows with a lock icon "需要戰備值 900".
Right side on parchment: a wide landscape banner painting of the ashen heathland with the title "米德加爾特・灰燼原野";
a section "頭目" with five portrait tiles and times: "巨牙野豬王 2:30", "屍鬼百夫長 5:00", "雙頭沼巨魔 7:30",
"渡鴉女巫 10:00", and a gold-framed "霜鬃 12:00";
a section "怪物" with eight small monster portrait tiles; a section "掉落預覽" with ten equipment and card icons.
Bottom-left button "關閉"; bottom-right buttons "難度調整" and a large gold "出發".
```

### 15_difficulty — 難度滑桿

```text
Difficulty adjustment window, iron panel with gilded frame titled "難度調整", over the dimmed map-selection window.
Five horizontal sliders with gold handles, each row: label, slider, current value:
"敵人數量 ×2.0", "敵人傷害 ×1.25", "敵人血量 ×1.5", "敵人速度 ×1.0", "事件強度／頻率 ×1.5".
To the right of each slider a small bonus tag like "+10% 戰利品".
At the bottom a parchment summary strip: "戰利品加成合計 +55%" and "裝備掉落上限 6 件".
Buttons: "重設", "確定" (gold).
```

### 16_char_equipment — 角色面板：裝備頁與比較

```text
Character panel window, large iron window with gilded frame, title "艾瑞克・劍士".
Top: two thin progress bars "Base Lv 23" and "Job Lv 18" with experience numbers.
Under them a tab row: "裝備" (active, gold underline), "背包", "卡片", "寵物", "狀態", "職業"; at the right a plaque "戰備值 412".
Center: a realistic 3D preview of the swordsman on a pedestal with soft light.
Left of the preview five equipment slot rows: "頭部", "護甲", "披肩", "飾品", "飾品"; right of it five rows:
"武器", "盾牌", "鞋子", "臂環", "護符". Each row shows an icon with a rarity-colored border, the item name
and "GS" value, e.g. "力量之・鍛鋼闊劍 +4　GS 96" with a blue border.
Bottom area in three parchment boxes: "已裝備" with the selected weapon's stats;
"比較" showing a candidate item with green up-arrows and red down-arrows next to changed stats
("ATK 58 → 66 ▲", "爆擊 4% → 2% ▼"); "此欄位可用（3）" listing three other swords with buttons "裝備".
Bottom-center button "返回號角堡".
```

### 17_char_talents — 角色面板：職業（天賦樹）

```text
Character panel window, same frame and tab row, with the tab "職業" active. Small plaque "剩餘天賦點數 3".
Three vertical talent-branch columns on dark parchment, each with a header plaque, an emblem and a point counter:
"武器 14", "狂怒 3", "守護 0", with a one-line description under each header.
Each column is a grid of seven rows marked on the left with required points "0, 5, 10, 15, 20, 25, 30".
Talent nodes are small square icons with a counter like "3/5" at the corner, connected by thin gold arrows
showing prerequisites. Three node frame types: plain iron frame (passive), green glowing frame (unlocks an active skill),
and one large ornate gold frame at the bottom row of each column (ultimate talent). Unlocked rows are bright,
locked rows are desaturated. A few nodes have a tiny weapon icon badge in the corner.
A tooltip is open beside one green node: title "旋風斬　1/1", lines "學會主動技能：旋風斬", "需求：武器分支 5 點".
Bottom-left hint "左鍵：加點・右鍵：移除"; bottom-right button "重置天賦".
```

### 18_char_status — 角色面板：狀態（素質配點）

```text
Character panel window, same frame and tab row, tab "狀態" active.
Left half: six attribute rows STR, AGI, VIT, INT, DEX, LUK, each with an icon, current value, "−" and "+"
buttons and small text "消耗 3"; above them "可用素質點 7".
Right half on parchment: a derived-stats sheet in two columns: "ATK 214", "MATK 37", "最大 HP 388", "護甲 14",
"爆擊率 12.3%", "爆擊傷害 165%", "急速 18", "詠唱速度 6", "迴避 4.1%", "移動速度 6.2", "HP 回復 1.4／秒", "吸血 0.3%".
Hovering "急速" shows a small tooltip "冷卻時間 −15%".
Bottom buttons "重置配點", "確定" (gold).
```

### 19_char_bag_cards — 角色面板：背包與卡片

```text
Character panel window, same frame and tab row, tab "背包" active.
Left two-thirds: a 10 by 6 grid of square inventory cells on dark iron; about 30 cells hold equipment icons
(swords, helms, mail, cloaks, boots, amulets) with rarity-colored borders and small tier numerals "T2", "T3";
a filter row above the grid: "全部", "武器", "頭部", "護甲", "盾牌", "披肩", "鞋子", "飾品", "卡片".
Right third on parchment: details of the selected item: large icon, name "迅捷之・狼皮披肩", "稀有・T3・GS 54",
stat lines "DEF 12", "AGI +4", "急速 +3", and two round card sockets, one filled with a small monster card
"灰燼狼卡片" and one empty. Buttons "裝備", "鑲嵌卡片", "標記出售".
```

### 20_trader — 侏儒行商（買賣）

```text
Merchant window over the dimmed hub, iron frame, title "侏儒行商・布洛克", with a small portrait of a
stout dwarf merchant in the header. Two top tabs: "購買", "出售" (active).
Under them eight category tabs: "武器", "頭部", "護甲", "盾牌", "披肩", "鞋子", "飾品", "卡片".
Main area: a grid of the player's items; four of them are marked with a gold check and highlighted,
one equipped item shows a small lock icon and is greyed out.
Right parchment panel "出售清單": four rows with icon, name and price, then totals
"獲得碎銀 1,240" with a silver-coin icon and "獲得盟約印記 6" with a seal icon.
Top-right currency plaques: "碎銀 12,480", "盟約印記 36". Bottom buttons "取消標記", "確認出售" (gold), "離開".
```

### 21_smith — 符文鐵匠（精煉）

```text
Blacksmith refinement window over the dimmed hub, iron frame with ember-orange accents, title "符文鐵匠・辛德里"
with a dwarf smith portrait. Tabs: "武器", "防具", "全部".
Left: a list of refinable equipment rows (icon, name, current refine level like "+4").
Center: a large anvil illustration with the selected sword floating above it, glowing runes circling it,
text "鍛鋼闊劍 +4 → +5".
Right parchment panel: "成功率 80%" in large numerals, "費用 碎銀 2,400", a stat preview "ATK 58 → 63",
and a red warning box "失敗時裝備與其上的卡片將永久消失".
Bottom buttons: "精煉" (gold, glowing), "離開".
```

### 22_beastmaster — 馴獸師（寵物）

```text
Pet keeper window over the dimmed hub, iron frame with forest-green accents, title "馴獸師・艾拉".
Left: four pet tiles in a column: a raven chick "幼渡鴉", a wolf pup "幼狼", a small goat "小山羊",
a squirrel "松鼠信使"; the wolf pup is selected, one tile is locked.
Center: a realistic 3D preview of the wolf pup sitting on a fur rug, wearing a small bone collar;
under it an affection bar "親密度 親密 82 / 100" with heart-shaped rune markers.
Right parchment panel: "遠征效果：自動拾取魂晶", "配件：獸骨項圈（已裝備）", "進化：霜牙狼（需要 親密 100）",
and a small shop list of three pet supplies with prices in seal icons.
Top-right plaque "盟約印記 36". Bottom buttons "餵食", "裝備配件", "進化" (greyed), "離開".
```

### 23_skald — 吟遊史官（成就與抽選特權）

```text
Chronicler window over the dimmed hub, iron frame, title "吟遊史官・布拉吉" with a bard portrait.
Left two-thirds on parchment, titled "事蹟": a scrollable list of achievement rows, each with a round emblem,
a title, a progress bar and a reward: "初次凱旋：通關灰燼原野　已完成　+3", "屠狼者：首殺霜鬃　已完成　+5",
"千人斬：累積狩獵 10,000　7,214 / 10,000　+2", "職業精通：Job Lv 30　18 / 30　+3".
Right third titled "抽選特權", plaque "傳頌點數 9": five rows each with an icon, a name, level pips and a "+" button:
"重抽全部　Lv 2 / 5", "重抽卡片　Lv 4 / 10", "放逐　Lv 1 / 4", "專注　Lv 1 / 2", "變換神祇　Lv 0 / 1".
Bottom button "離開".
```

### 24_settings — 設定

```text
Settings window, iron frame with gilded border, title "設定", three tabs "音量", "畫面", "按鍵".
The "畫面" tab is active: rows "解析度 1920 × 1080" with a dropdown, "視窗模式 無邊框全螢幕" with a dropdown,
"垂直同步" with a toggle, "傷害數字" with a toggle, "畫面震動" with a slider.
A second column previews the "音量" controls: three sliders "主音量", "音樂", "音效".
Bottom buttons "恢復預設", "套用" (gold), "返回".
```

---

## 建議的生成順序

1. `02_battle_marches_horde`（定整體畫風與 HUD）→ 2. `05_levelup`（定卡片與按鈕）→ 3. `13_hub`（定主城）→ 4. `16_char_equipment`（定局外視窗）。
2. 這四張你看過、覺得方向對了，再生其餘 20 張；方向不對就先告訴我要往哪裡調，我改共用風格段。
