# 配樂 Prompt 規劃書（WP8.5，8 首）

> 階段 8 WP8.5 用。依據：`docs/plans/phase-08-art-2d-audio.md` WP8.5（Gemini 生成 8 首：標題、主城、兩張地圖、頭目戰、災主戰、凱旋、陣亡；Claude 給提示詞）、`docs/design/05-art-direction.md` 第 8 節（純演奏、結尾不淡出；原始檔 `art_source/audio/bgm_raw/`；Claude 用 ffmpeg 轉 OGG、統一響度、做循環接點，接點由使用者聽）與第 9 節（先做 1 首樣品）、`docs/design/03-formulas.md`（頭目 2:30／5:00／7:30／10:00 登場，災主在地圖指定時間登場）、`story.md`（永恆黃昏、加拉爾號角）、`map01_ashen_marches.md`、`map02_nidavellir_deeps.md`。
> 舊草稿：`docs/proposals/asset-prompts-pilot.md` C 節。這份取代它：地圖名改成灰燼邊疆、尼達維勒深淵；礦坑曲改成侏儒熔爐；加上共用號角動機；頭目戰、災主戰改名。
> 使用者 2026-12-13 確認：**8 首**；先生灰燼邊疆當樣品；標題、災主戰、凱旋共用同一句號角動機；全部純演奏、不放人聲；循環曲 2～3 分鐘。
> 使用者 2026-12-13 補充：喜歡「惆悵感、戰鬥越來越刺激、偶爾混人聲很壯麗」的配樂。**樣品改生兩版比較**：A 版純民謠（照本檔原本規則）、B 版惆悵加人聲（見第 3B 節）。選定後再照選的方向改其餘 7 首；選 B 的話，`05-art-direction.md` 第 8 節的「純演奏」要改成「可以有無歌詞人聲」，地圖曲可能改成前半局、後半局各一首（共 10 首）。

> **做法：【音樂】**　Gemini 的音樂生成（Lyria 3 Pro），一次一首。

## 檔案存放位置

原始檔放 `art_source/audio/bgm_raw/<ID>_v1.mp3`；遊戲用的放 `assets/audio/bgm/<ID>.ogg`（Claude Code 轉）。下面的 ID 是【提案】，你同意後在 `02-naming.md` 登記。

| # | 曲目 | ID | 長度 | 循環 | 什麼時候播 | 舊草稿的 ID |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 標題 | `bgm_title` | 2～3 分 | 循環 | 標題、選角、創角 | `bgm_title` |
| 2 | 主城 | `bgm_hub` | 2～3 分 | 循環 | 加拉爾堡（主城） | `bgm_hub` |
| 3 | 灰燼邊疆（樣品） | `bgm_ashen_marches` | 2～3 分 | 循環 | 第一章戰鬥 | `bgm_ashen_marches` |
| 4 | 尼達維勒深淵 | `bgm_nidavellir_deeps` | 2～3 分 | 循環 | 第二章戰鬥 | `bgm_deeps` |
| 5 | 頭目戰 | `bgm_boss` | 1.5～2 分 | 循環 | 頭目登場到被擊倒（兩章共用） | `bgm_miniboss` |
| 6 | 災主戰 | `bgm_calamity` | 2～3 分 | 循環 | 災主登場到被擊倒（兩章共用） | `bgm_boss` |
| 7 | 凱旋 | `bgm_victory` | 10～15 秒 | 不循環 | 通關結算 | `bgm_victory` |
| 8 | 陣亡 | `bgm_defeat` | 10～15 秒 | 不循環 | 陣亡結算 | `bgm_defeat` |

> 一局約 12 分鐘：地圖曲大約循環 4～5 次，中間 4 次切到頭目戰，最後切到災主戰。所以地圖曲要耐聽，不能有太搶耳的段落。
> 載入畫面不另外配樂：前一首淡出，下一首在進場後淡入。
> 重生的版本把 `v1` 改 `v2`，舊的留著。

## 生成方式

1. **先生 3 灰燼邊疆當樣品**：它定全部配樂的樂器、音色和混音。聽過覺得對，再生其他 7 首。不對就告訴我哪裡不對（太吵、太悲、太像電影預告、樂器不對），我改共用段再重生。
2. 每首先貼「共用段」，再貼該首的段落。1、6、7 還要貼「號角動機段」（貼在共用段後面）。
3. 長度：要用 **Lyria 3 Pro** 才能生到 3 分鐘（Google 說明這是付費方案的功能）。如果你的方案只能生 30 秒，先別生，告訴我，我改做法。
4. 一首可以多生幾次，挑最好的一版。**挑的時候注意**：開頭有沒有直接進主節奏、結尾有沒有收在同一個節奏上（沒有淡出、沒有放慢、沒有大結尾），這兩點決定能不能接成循環。
5. 不要在提示詞裡加任何現有遊戲、電影、作曲家或樂團的名字。
6. 生好後 Claude Code 會：
   - 轉成 OGG、統一響度（循環曲比短曲小一點，戰鬥曲不能蓋過音效）。
   - 找循環接點，用短交叉淡化接起來；**接點順不順要你聽**。
   - 7、8 兩首不循環，只修頭尾的空白。

## 音樂風格規則（8 首都照這個）

| 項目 | 規則 |
| --- | --- |
| 世界觀 | 號角吹響後世界卡在「永恆黃昏」，灰燼不落、太陽黯淡。音樂冷、沉、壯闊，暖色只在火與金（號角） |
| 樂器 | 北歐黑暗民謠：框鼓、戰鼓、弓弦里拉琴、鍵琴（nyckelharpa）、手搖弦琴（hurdy-gurdy）、低音長號角（lur）、木笛、低音弦樂 |
| 人聲 | 全部純演奏：不要歌詞、不要人聲、不要合唱、不要喉音唱 |
| 調性 | 戰鬥曲小調；主城與凱旋可以大調或明亮的調式 |
| 混音 | 遊戲背景音樂：中低頻飽滿但不吵，留空間給技能和打擊音效；不要電影預告式的爆炸感 |
| 循環 | 開頭直接進主節奏（沒有長前奏、沒有淡入），整首樂器和能量一致，結尾收在同一個節奏上（沒有淡出、沒有放慢、沒有大結尾） |
| 禁止 | 電子合成器、電吉他、現代流行或搖滾鼓組、人聲 |

## 號角動機（1、6、7 共用）

一句 4 個音的號角呼喊：**主音長音 → 往上跳五度、拉長 → 再上一個音 → 落回五度**。在 D 小調裡是 D、A、B♭、A；凱旋改成大調就是 D、A、B、A。AI 每次生出來不一定是同一組音，**生好後請你聽三首是不是同一句**；差太多就重生，或告訴我改寫法。

---

## 共用段（8 首都貼）

```text
Original instrumental background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: dark Nordic folk with a cinematic edge, played on acoustic and traditional instruments: frame drums and war drums, bowed lyre, nyckelharpa, hurdy-gurdy, long low wooden horns, wooden flute, and low strings. Realistic, warm, natural recorded sound with a sense of large space.
The world is trapped in an eternal twilight after a great war-horn was sounded: cold, ashen, vast and grim, with a stubborn heroic warmth.
Strictly instrumental: no vocals, no lyrics, no choir, no chanting, no throat singing, no spoken words.
No electronic synths, no electric guitars, no modern pop or rock drum kit.
Mixed as game background music: full low and mid range but not harsh, leaving room for sound effects on top; not movie-trailer bombast.
```

## 號角動機段（1、6、7 貼在共用段後面）

```text
Signature motif: a four-note horn call played by a long low wooden horn: the root note held long, then a leap up a perfect fifth held long, then one step higher, then falling back to the fifth. In D minor this is D, A, B-flat, A. State this motif clearly and recognizably.
```

---

## 1. 標題（`bgm_title`）

> 標題、選角、創角都放這首。從號角開始，讓玩家第一耳就聽到「加拉爾號角」。

```text
Track: the main title theme, played on the title screen and character select.
About 70 BPM, in D minor, slow and solemn.
Structure: it opens directly with the signature horn call, distant and echoing across a vast cold landscape over a low string drone; then a sparse, beautiful bowed lyre melody enters, joined by soft frame drum and a quiet nyckelharpa counter-melody; in the middle the horn call returns, fuller, with low strings swelling; then it settles back to the lyre melody and drone.
Mood: vast, cold, lonely, but with a quiet hope, like the last light before a long journey.
Loopable: the energy and instruments stay consistent; no fade-in, no fade-out, no big final ending; the end returns to the low drone and lyre so it can loop back to the horn call.
Length about 2 to 3 minutes.
```

## 2. 主城（`bgm_hub`）

> 加拉爾堡：黑色花崗岩山壁前的五層半環城、火盆、鐵匠鋪、盟誓廣場。玩家在這裡整裝、精煉、聽劇情，要能聽很久不累。

```text
Track: the music of a fortress town carved into a black cliff, the last safe place in an ashen world; the player spends long stretches here preparing.
About 85 BPM, in a warm Dorian mode, calm and steady.
Plucked lyre and nyckelharpa carry a gentle, singable folk melody; soft hand drum and a light frame drum keep an easy walking pulse; a wooden flute answers the melody; quiet hurdy-gurdy drone underneath; occasional distant soft horn note far in the background.
Mood: warm hearth fires, people at work, safe and resilient, a little weary but not sad. Gentle enough to listen to for a long time without fatigue; no sudden loud moments.
Loopable: consistent energy and instruments from start to end; no intro, no fade-in, no fade-out, no final ending; end on the same pulse it began with.
Length about 2 to 3 minutes.
```

## 3. 灰燼邊疆（`bgm_ashen_marches`）【樣品，最先生】

> 第一章：焦土荒原、燒毀的麥田、古墳、灰燼池，遠方是焦土領主厄斯克。一局要循環 4～5 次，要有記憶點但不刺耳。

```text
Track: the battle music for the first region, a cold heath of burned wheat fields, barrows and ash pools under a dead sun, where endless undead hordes attack.
About 110 BPM, in D minor, driving and steady.
Deep frame drums and war drums keep a steady marching pulse from the very first beat; a bowed lyre and low bowed strings carry a simple, memorable minor-key melody; long low horns answer the melody now and then; a hurdy-gurdy drone adds grit; in the second half a hammered, plucked string line adds movement and lifts the energy a little, then it returns to the main melody.
Mood: tense and determined, grim but not sad; a lone warrior pushing on through ash. Memorable but not tiring, because it repeats many times in one battle.
Loopable: start immediately at full groove with no intro and no fade-in; keep the same energy and instruments throughout; end on the same drum pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 2 to 3 minutes.
```

## 3B. 灰燼邊疆 B 版：惆悵加人聲（`bgm_ashen_marches_b`）【樣品比較用】

> 和 3（A 版）一起生，你聽過選方向。B 版**不貼共用段**，改貼下面的「B 版共用段」，再貼 3B 段落。
> 差別：A 版節奏穩定、純演奏、北歐民謠；B 版由靜到強、旋律惆悵、高潮有無歌詞的女聲吟唱和男聲合唱，樂器加大提琴和管弦，鼓比較重。
> 人聲只用「啊、喔」這類沒有歌詞的吟唱：一局會循環 4～5 次，有歌詞很快就膩，也會蓋過技能音效。

### B 版共用段

```text
Original background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: melancholic, emotional dark-fantasy orchestral music with Nordic folk colors: solo cello, nyckelharpa, bowed lyre, warm strings, soft piano only as a sparse accent, frame drums and big war drums, low brass and long low horns.
The world is trapped in an eternal twilight after a great war-horn was sounded: beautiful and sad, like the memory of a lost world, but the music keeps rising with courage.
Voices: only wordless vocals, sung on open vowels like "ah" and "oh": a solo female voice, ethereal and aching, and a deep male choir for the biggest moments. No lyrics, no real words, no spoken words, no rap.
No electronic synths, no EDM, no dubstep, no pop vocals.
Mixed as game background music: rich and wide, but leaving room for sound effects on top.
```

### 3B 段落

```text
Track: the battle music for the first region, a cold heath of burned wheat fields, barrows and ash pools under a dead sun, where endless undead hordes attack. It must make a long battle feel more and more intense.
About 110 BPM, in D minor.
Structure, building steadily:
Part 1: it starts directly on a steady frame-drum pulse with a slow, melancholic melody on solo cello, answered by nyckelharpa; sad and beautiful, already moving.
Part 2: the strings take the melody, the drums get denser and the war drums join; tension rises.
Part 3: the climax: full strings and low horns play the melody big and wide, the war drums pound, and a solo female voice soars over everything singing wordless vowels, with a deep wordless male choir underneath; grand, heartbreaking and heroic.
Part 4: the voices drop out and it returns to a driving drum-and-cello groove at the same tempo as the beginning, ready to loop back to Part 1.
Mood: melancholy and longing that turns into fierce, desperate courage.
Loopable: no long intro, no fade-in, no fade-out, no slowing down and no final ending; it ends on the same pulse it began with.
Length about 2.5 to 3 minutes.
```

## 4. 尼達維勒深淵（`bgm_nidavellir_deeps`）

> 第二章：侏儒的地底熔爐。礦車軌道、水晶、熔岩噴口、鍛造平台，災主是赤鐵鍛造主・德瓦林執念（熔金身軀、鍛造戰鎚）。比第一章更重、更悶、更有金屬感。

```text
Track: the battle music for the second region, a vast underground dwarven forge city deep beneath the world: mine-cart rails, glowing crystals, lava vents and huge anvils, haunted by the obsessed ghost of a master smith.
About 120 BPM, in E minor, heavy and relentless.
Percussion built from metal: rhythmic hammer strikes on anvils and chains layered with deep war drums, like a giant forge working in time; low bowed strings pulse underneath; a hurdy-gurdy and low horns carry a dark, heavy minor melody; a deep rumbling drone like a furnace breathing; big echoing cave reverb.
Mood: claustrophobic, hot, heavy and mechanical, darker and more oppressive than the surface, but still driving forward.
Loopable: start immediately at full groove with no intro and no fade-in; keep the same energy and instruments throughout; end on the same hammer-and-drum pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 2 to 3 minutes.
```

## 5. 頭目戰（`bgm_boss`）

> 每局 4 次頭目（2:30／5:00／7:30／10:00），兩章共用。比地圖曲急、比災主戰小，要聽得出「現在有大傢伙」。

```text
Track: the music for a powerful boss monster appearing in the middle of a battle; it plays until the boss falls, and is used in both underground and surface regions.
About 130 BPM, in C minor, urgent and aggressive.
Pounding war drums with fast frame-drum rolls from the very first beat; aggressive short stabs from low horns; a fast, driving bowed-string ostinato; a hurdy-gurdy adds a snarling edge; a short, sharp minor melody on bowed lyre and strings that repeats.
Mood: danger, adrenaline, a big threat has arrived; clearly more intense than normal battle music, but smaller in scale than a final battle.
Loopable: start immediately at full intensity with no intro and no fade-in; keep the same energy throughout; end on the same driving pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 1.5 to 2 minutes.
```

## 6. 災主戰（`bgm_calamity`）

> 每章最後的災主（焦土領主・厄斯克、赤鐵鍛造主・德瓦林執念），兩章共用。全遊戲最激烈，帶回標題的號角動機。

```text
Track: the climactic battle against a giant calamity lord, a towering titan of fire and iron that rules the region; the hardest and most important fight; used for every region's final boss.
About 140 BPM, in D minor, massive and fierce.
Huge war drums and deep frame drums drive from the first beat; fast, relentless bowed-string ostinato; low strings and hurdy-gurdy grind underneath; long low horns blast the signature horn call as the heroic core of the track, answered by a soaring bowed lyre and nyckelharpa melody; in the middle a section where the horn call is repeated higher and stronger, like the horn being sounded again in defiance.
Mood: overwhelming scale and desperate courage; the hero facing a titan; fierce, epic and heroic, the peak of the whole game, but still clean enough to hear the sound effects.
Loopable: start immediately at full intensity with no intro and no fade-in; keep the same energy throughout; end on the same driving pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 2 to 3 minutes.
```

## 7. 凱旋（`bgm_victory`）

> 通關結算時播一次，不循環。號角動機改大調。

```text
Track: a short victory fanfare after defeating the calamity lord, played once on the results screen; not a loop.
About 90 BPM, in D major, bright and proud.
It begins at once with the signature horn call, now in a major key (D, A, B, A), played boldly on long low horns over strong war drum hits; the strings and drums build to a bright, resolved major chord; then a short, gentle bowed lyre tail rings out over a soft drone.
Mood: triumph, relief and pride, with a warm glow, like a flame surviving in the ash.
It has a real, clear ending (this one is allowed to end). No intro, no fade-in.
Length about 10 to 15 seconds.
```

## 8. 陣亡（`bgm_defeat`）

> 陣亡結算時播一次，不循環。

```text
Track: a short mournful sting when the hero falls in battle, played once on the results screen; not a loop.
About 60 BPM, in D minor, slow and heavy.
It begins at once with a single long low horn note, joined by a slow, sad bowed string line descending step by step, with one soft low drum hit; it ends on a dark, unresolved low chord that rings out and dies away into silence.
Mood: loss and exhaustion, the ash settling, but quiet rather than dramatic; it should make the player want to try again, not feel crushed.
It has a clear ending and may die away naturally. No intro, no fade-in.
Length about 10 to 15 seconds.
```

---

## 不在這份

- **反轉後的主城曲**（`story.md`：據點陷入血紅黃昏，換成低沉單音豎琴）：第 8 章之後才發生，現在只做到第 2 章，先不做。
- **第 3 章以後的地圖曲**：每多一張地圖再加一首，照 3、4 的寫法。
- **音效**：用 Sonniss GDC Bundle（`05-art-direction.md` 第 8 節），由 Claude Code 挑候選做試聽頁，你選；不寫 prompt。
- **事件或劇情的專屬短曲**（例如號角低鳴事件、密米爾之泉的記憶投影）：目前不做，用音效處理；之後需要再加。

## 檢查清單（生好後）

- [ ] 3（A 版）和 3B（B 版）比較：選哪個方向；樂器、音色、混音對不對；聽一局（約 12 分鐘）會不會膩；B 版人聲會不會蓋過音效。選定才生其他 7 首。
- [ ] 每首都沒有人聲、歌詞、合唱，沒有電子合成器和電吉他。
- [ ] 1～6 開頭直接進主節奏，結尾沒有淡出、沒有放慢、沒有大結尾（能接成循環）。
- [ ] 1、6、7 聽得出同一句號角動機。
- [ ] 5 頭目戰比地圖曲急，6 災主戰又比頭目戰大。
- [ ] 7、8 長度 10～15 秒，有清楚的結尾。
- [ ] 沒有任何現有遊戲、電影、作曲家的名字或明顯的旋律借用。
- [ ] Claude Code 做好循環接點後，你聽接點順不順。
