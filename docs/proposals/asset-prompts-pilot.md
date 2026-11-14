# 試作用提示詞：3D 參考圖、技能圖示表、配樂

> 狀態：**草案**（2026-11-14）。對應 `respones.md` 第 1、7、8 點。
> 這一批只有試作需要的量，用來確認做法；完整清單等 `asset-pipeline-discussion.md` 第 4 節的決定事項回覆、試作通過後再給。
> 優先順序低於 `asset-prompts-mockups.md`（展示圖）。**建議展示圖的前四張定案後再生這一批**，這樣畫風可以對齊。

共同規則：不要在提示詞裡加任何現有遊戲、作品或畫家的名字；不要上傳 `_reference/` 的圖。

---

## A. 3D 參考圖（給 Tripo 生成模型用）

放置位置：`art_source/ref3d/<類別>/<資料 ID>_sheet_v<版次>.png`。一張圖裡有四個視角，我會裁開。

### 共用段（每張都貼在前面）

```text
Character/object reference sheet for 3D modeling. One single subject shown four times in a row on the
same ground line at the same scale: FRONT view, LEFT SIDE view, BACK view, RIGHT SIDE view.
Orthographic, no perspective distortion, full body in frame with margin around each view, the four
views evenly spaced and not overlapping.
Plain flat light-grey background (#d9d9d9), no floor texture, no props, no text, no labels, no frame.
Even soft studio lighting from the front, no strong shadows, no rim light, no depth of field, no motion blur.
Realistic dark-fantasy style with a Norse setting, physically based materials, clearly readable surface
detail and color. Original design, not based on any existing game or artwork.
Wide 16:9 image, high resolution.
```

### player_swordsman_m — 劍士（男）

檔名：`art_source/ref3d/player/player_swordsman_m_sheet_v1.png`

```text
Subject: an adult male warrior, athletic build, realistic proportions (about 7.5 heads tall), standing in
an A-pose: feet shoulder-width apart, arms held straight and away from the body at 45 degrees, fingers
relaxed and slightly spread, neutral face looking straight ahead.
He is completely bald with no beard and no helmet (hair is added later as a separate piece).
Armor: forged steel breastplate and pauldrons over a chainmail shirt, a plain linen tunic visible at the
waist and upper arms in a single solid mid-blue color, leather belt with an iron buckle, leather bracers,
wool trousers, steel-capped leather boots. No cloak, no cape, no weapon, no shield, empty hands.
Nothing hangs loose or covers the silhouette of arms and legs.
```

### mob_boar — 荒原野豬

檔名：`art_source/ref3d/mob/mob_boar_sheet_v1.png`

```text
Subject: a wild heathland boar, stocky and low to the ground, about waist-high to a human.
Coarse dark-brown bristly fur with an ash-grey ridge of longer bristles along the spine, a scarred snout,
two short yellowed tusks, small angry eyes, cloven hooves, a short tail.
Neutral standing pose on all four legs, legs straight and clearly separated from each other, head level,
mouth closed. Simple, chunky, readable shapes suitable for a small low-polygon game enemy.
```

### weapon_broadsword — 闊劍（武器另外生成，之後才能換裝）

檔名：`art_source/ref3d/weapon/weapon_broadsword_sheet_v1.png`

```text
Subject: a one-handed Norse broadsword standing vertically, point down. Straight double-edged forged
steel blade with a shallow fuller, a short straight iron crossguard engraved with a simple knot pattern,
a grip wrapped in dark leather, a lobed pommel. Slightly worn, no glow, no magic effects, no scabbard.
Show it as FRONT view, SIDE (edge-on) view, BACK view, and a TOP view of the pommel.
```

### prop_horn_monument — 號角紀念碑（主城中央）

檔名：`art_source/ref3d/prop/prop_horn_monument_sheet_v1.png`

```text
Subject: a stone monument for a town plaza: a great curved war horn of weathered bronze with gilded
bands, about three times the height of a person, mounted upright on a square carved granite pedestal.
The pedestal has Norse knotwork reliefs on all four faces and two shallow steps at its base.
Weathered, slightly mossy at the base, no people, no banners, no fire.
```

---

## B. 技能圖示表（一張 16 格，我來裁）

放置位置：`art_source/icons_raw/skill_sw_sheet_01_v1.png`。切好後我放到 `assets/icons/skills/<技能 ID>.png`。

```text
A sheet of 16 square game skill icons arranged in a strict 4 by 4 grid on a flat, very dark charcoal
background (#111111). Every icon is the same size, perfectly aligned in rows and columns, with a clear
empty gap between icons and an empty margin around the whole sheet. No text, no numbers, no letters,
no borders or frames around the icons, no rounded corners.
Style: painterly, realistic dark-fantasy with a Norse setting; each icon has one bold central motif that
reads clearly at small size, strong silhouette, dramatic rim light, a dark muted background inside the
icon, and a single dominant accent color. Steel greys with warm orange and gold accents for physical
skills. Consistent lighting direction (top-left) and consistent level of detail across all 16.
Original designs, not based on any existing game.
The 16 icons, in reading order from top-left:
1. a single broadsword mid-slash with a short silver arc
2. a heavy downward sword strike with an impact burst
3. a sword plunged into the ground with a ring of fire exploding outward
4. a pale blue crescent blade of energy flying forward
5. a spear thrust in a straight piercing line
6. a spinning whirl of steel blades around a warrior silhouette
7. a roaring warrior's head with a red aura
8. three fast red slash marks dripping blood
9. a pointing gauntlet with a taunting purple shockwave
10. a braced armored warrior with a golden stone-like aura
11. a round shield slamming forward with a shock ring
12. a wide horizontal sword sweep cutting a half-circle
13. a wolf's head howling, in steel and frost blue
14. a rune stone glowing gold
15. a clenched gauntlet fist
16. a cracked round shield
```

格子對應的技能 ID（我裁切時用）：1 `sw_basic`、2 `sw_bash`、3 `sw_flame_burst`、4 `sw_sword_wave`、5 `sw_spear_thrust`、6 `sw_whirlwind`、7 `sw_berserk_roar`、8 `sw_blood_flurry`、9 `sw_provoke`、10 `sw_endure`、11 `sw_shield_slam`、12 `sw_cleave`；13～16 是備用（天賦或增益圖示）。

---

## C. 配樂（Gemini 的音樂生成）

放置位置：`art_source/audio/bgm_raw/bgm_<名稱>_v<版次>.mp3`。試作先生第一首。

### bgm_ashen_marches — 灰燼原野（戰鬥場景，循環播放）

```text
Instrumental only, no vocals, no choir words. A driving Nordic dark-folk battle track for an action game
level set on a cold, ash-covered heath. About 110 BPM, in D minor. Deep frame drums and war drums keep a
steady, marching pulse; a bowed lyre and a low bowed string drone carry a simple, memorable minor-key melody;
occasional low horn calls answer the melody; a hammered dulcimer adds movement in the second half.
Tense and determined, not sad, not epic-trailer bombast. Keep the energy and instrumentation consistent
from start to finish so the track can loop seamlessly: no long intro, no fade-in, no fade-out, no final
big ending, end on the same pulse it began with. Length about 2 to 3 minutes.
```

### 其餘曲目（試作通過後再生；提示詞先列出，方向不對請告訴我）

| 檔名 | 場合 | 提示詞重點（都加上 `Instrumental only, no vocals`、`no fade-out, loopable`） |
| --- | --- | --- |
| `bgm_title` | 標題畫面 | Slow, solemn Nordic theme, about 70 BPM: a lone distant war horn call over a low string drone, then a sparse lyre melody joined by soft frame drum. Vast, cold, hopeful |
| `bgm_hub` | 主城 | Warm, calm Nordic folk for a fortress town at dusk, about 85 BPM: plucked lyre and nyckelharpa melody, soft hand drum, wooden flute, hearth-like and safe |
| `bgm_deeps` | 廢棄礦坑 | Dark underground battle track, about 120 BPM in E minor: metallic anvil hits and chains as percussion, low throat-like drone (instrumental), pulsing low strings, echoing cave reverb, claustrophobic and relentless |
| `bgm_miniboss` | 頭目登場 | Short intense loop, about 130 BPM: pounding war drums, aggressive low brass stabs, fast bowed strings ostinato |
| `bgm_boss` | 災主戰 | The climactic battle, about 140 BPM in D minor: massive war drums, low horns, fast string ostinato, a heroic lyre-and-horn melody that recalls the heath theme, wordless and fierce |
| `bgm_victory` | 凱旋結算（10～15 秒，不循環） | A short triumphant Nordic fanfare: horns and drums, resolving to a bright major chord, then a gentle lyre tail |
| `bgm_defeat` | 陣亡結算（10～15 秒，不循環） | A short mournful phrase: a single low horn and a slow bowed string line fading into silence |
