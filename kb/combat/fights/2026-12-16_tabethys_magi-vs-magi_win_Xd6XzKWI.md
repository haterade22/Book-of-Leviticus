# Tabethys (Magi) vs Aegoth (Magi): a practice kill with her core rotation, ended by healthleech

> Source: `kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt` (Tabethys's own Mudlet log, 5,980 lines after the strip; public paste `Xd6XzKWI` on ada-young.com; filed 2026-12-16). Line numbers below are lines of that filed file. Everything is ANOTHER PLAYER's (Tabethys, a top PvP player; her artefacts are not known), not ours. **The log has no clock.** Seconds come from one source only: the Deathsight times that the next log of the same session prints (`..._Ab~4gsWF.txt:125-134`), so every duration is "from Deathsight, 1 source" (SINGLE).
> Her client prints its own lines: `You: Magma -> Aegoth`, `Earth: Brokenleftarm -> Aegoth`, the bracket rows `[wea 1.00 nau 1.00 bur 1.00]` (her tracker's probability for each affliction of the target), the right-aligned words `creeps`, `plague`, `oscillate` (her vibe embeds), `(|--) (||-)` after the prompt (her four resonance levels), `[Curing]:`, `[System]:`. They are her loggers' output, not game text. A trailing `ILLUSION` on `Aegoth eats a potash crystal.ILLUSION` is her tag; what it means is UNVERIFIED (potash is the herb that gives health and mana back, `Sm5kTj7i.txt`: "You feel your health and mana replenished").

## 1. Who, what, how long, result

- **Logger and winner: Tabethys, a Magi** (WHO row `..._Ab~4gsWF.txt:156`: "Tyndran Tabethys Aristata ... 6 On Magi"; health 6,280, mana about 8,500). **Target: Aegoth, a Magi** (same page, line 151: "Holocaust King Aegoth Aristata, the Dread Hand 6 On Magi"), health 6,913 (target row `(||||||||||||||||||||) 6913 100%`, 2800 and others). A third player, **Sprucebruce, an Apostate** (`..._Ab~4gsWF.txt:152`, "Legendary 'SB' Sprucebruce ... 3 On Apostate"), is on her side.
- **This is a drill, not a fight against a hostile.** Both targets are clanmates: "Aegoth is currently an ally. You must unally first, before enemying." (49, 2474), then "Aegoth is now one of your enemies." (2482). Her health reads 6280h on all 1,549 prompts: nobody hits her. The only returns are eight rebound hits, "A dizzying beam of energy strikes you as your attack rebounds off of Aegoth's shield." (3834, 3850, 4100, 4252, 4424, 4440 and two more). So the log shows her OFFENSE against a player who only cures, and nothing about how a Magi kills her.
- **Three parts.** (A) lines 266-2457: she drills Sprucebruce (target row max 6,013), 56 casts, no kill. (B) 2482-5220: Aegoth, with a pause (she drops the enemy at 3018 and takes it again at 3522). At 5218-5220 Sprucebruce kills him: "Corrupted by the terrible powers of Legendary 'SB' Sprucebruce, Jagganeth of His Legion, Aegoth's soul has split in twain." / "Aegoth has been slain by Sprucebruce." He is back at once: "A starburst tattoo flares and bathes Aegoth in red light." (5222). (C) 5383-5977: she enemies him again (5383) and kills him herself: "You have slain Aegoth." (5977).
- **Length (Deathsight, 1 source, SINGLE).** Mizik's death line is at 2457 and Deathsight dates it 03:42:02 (`..._Ab~4gsWF.txt:125`); Aegoth's soul split is 03:46:46 (:131) and "Leeched of his life, Aegoth has perished before Tyndran Tabethys Aristata, Tyrannical Butcher of Baelgrim's terrible affliction." is 03:47:45 (:134). So part B is about 4 min 40 s (with a pause of about 500 lines, lines 3018-3522), and part C is **59 s from his first death to his second, about 46 s from the enemy line (5383) to the kill (5977)**, at 757 lines per 59 s. UNCHECKED: 46 s is that line rate applied to 594 lines.
- **Result:** win (part C). Experience: 8,176 for the first kill (5221, Sprucebruce's), 18,375 and a further 20,000 "triumph" for the second (5978-5980).

## 2. The kill route (hers; Aegoth does not attack)

Part C, filed lines, one cast per row. Aegoth's tracker bracket after each (her echo):

| Line | Cast | What her echo and the game show |
|---|---|---|
| 5389 | `You: Magma -> Aegoth` | `Earth: Brokenleftarm`; "You direct your will against the temperance elixir which protects Aegoth and it burns away." |
| 5421 | Dehydrate | `Fire: Scalded > Burning`, `Water: Frostbite` |
| 5450 | Dehydrate | `Fire: Blistered`, `Water: Stuttering` |
| 5476 | Fulminate | `Air: Asthma` |
| 5502 | Mudslide | `Earth: Paralysis`, `Water: Anorexia` |
| 5529 | Emanation Water | (no echo) |
| 5560, 5588 | Freeze, Freeze | `Air: Sensitivity` / `Water: Frostbite`, then `Air: Healthleech` / `Water: Stuttering` |
| 5613 | Emanation Air | |
| 5639 | Fulminate | `Air: Asthma`, `Fire: Burning` |
| 5666 | Mudslide | `Earth: Paralysis`, `Water: Anorexia` |
| 5723 | Emanation Water | |
| 5755, 5785 | Freeze, Freeze | sensitivity, frostbite; healthleech, stuttering |
| 5818 | Fulminate | `Fire: Blistered` |
| 5839 | Emanation Air | |
| 5863 | Fulminate | `Air: Asthma` |
| 5893 | Mudslide | paralysis, anorexia |
| 5918 | Emanation Water | |
| 5934, 5960 | Freeze, Freeze | sensitivity, frostbite; healthleech, stuttering |
| 5976-5977 | "A blackened metal tank grows blazingly hot as it is filled with power." / "You have slain Aegoth." | |

- **The opening is exactly the player's own "core rotation"** (`.claude/classes/magi.md`, "Tabethys's core rotation"): MAGMA, DEHYDRATE, DEHYDRATE, FULMINATE, MUDSLIDE, EMANATION WATER, FREEZE, FREEZE. It repeats unchanged in every part-B cycle (2769-2909, 3098-3208 and so on), so the page's list is now a log, not only advice (SINGLE, her own seat).
- **After the first cycle she does not glaciate.** The 25 `CAST FREEZE AT AEGOTH` rows are followed by more fulminate / mudslide / emanation cycles. No `glaciate`, `hypothermia`, `stormhammer` or `conflagrate` row exists anywhere in the file (grep count 0 each). The cycle that kills is the third: asthma re-fulminated, mudslide, emanation water, freeze, freeze.
- **What ends it is a drain.** The last freeze gives "Air: Healthleech -> Aegoth" (5960). The kill line in Deathsight says "Leeched of his life". Her tracker just before it holds, at 0.9 or more, sensitivity, paralysis, asthma, anorexia, slickness, burning, stuttering and frostbite, with healthleech at 0.44-0.48 (5934-5945): a focus lock (paralysis + asthma + anorexia + slickness, `.claude/classes/lock_types.md`) with sensitivity under the leech. What took him from 67% (the last target row, 5855: `4699 67%`) to dead is not printed: UNVERIFIED which damage line was last. "A blackened metal tank grows blazingly hot as it is filled with power." (5976) is in no `kb/` page; UNVERIFIED (it may be a clanmate's artefact).
- **Frozen is never seen.** No "frozen" or "shivering" game line appears in part C; the only freeze-related text is "Perspiration suddenly breaks out on Aegoth's forehead." (5941, also 2677, 2914, 3486), which looks like his cure of it (UNVERIFIED).

## 3. Her offense

- **Volume.** Part C: 21 casts, 28 afflictions echoed (`Fire:`/`Water:`/`Air:`/`Earth:` rows) in about 46 s: about 36 echoed afflictions a minute, one cast every 2.2 s (UNCHECKED: the time is the line rate of section 1). Part B: 83 casts and 95 echoed afflictions. Counts by spell, part B: dehydrate 17, fulminate 21, mudslide 13, magma 8, emanation water 6, emanation air 4, freeze 4, erode 10.
- **Vibrations.** She embeds her own set between casts (right-aligned `creeps`, `plague`, `dissonance`, `disorientation`, `oscillate`: 2626, 2689, 2716 and many more) and her VIBES list shows "Harmony", "Creeps", "Disorientation", "Dissonance", "Plague" under her name (3534-3538). Her aliases queue `TOUCH MERCY|STAND|EMBED OSCILLATE|VIBE DESTABILISE OSCILLATE SPRUCEBRUCE ASTHMA` (437-438): the destabilise prints "The overloaded vibrations reach a devastating frequency, lashing out at Sprucebruce." (453, 994, 1478, 1792: all four name Sprucebruce, in part A, not Aegoth; corrected 2026-12-16) and her tracker takes `[ast 1.00]` at once. The game line names no affliction (classlead 357 asks for one), so **that the overload gave asthma is her tracker's reading, not a game line** (SINGLE). The line after it, "Sprucebruce exhales loudly." (454), may be the asthma (UNVERIFIED). Aegoth's plague and dissonance hums ("A dissonant hum rises from the body of Aegoth." 2991, 4722, 5098 and more) are her vibes working: "Aegoth trembles with fear." (shyness, creeps), "doubles over, vomiting violently" (plague) in the minute before the first death.
- **What she tracked (her reading of his cures).** Her bracket falls when he eats the herb for it: after "Aegoth eats a ferrum flake." (2600) the bracket `[nau 1.00 wea 1.00]` becomes `[wea 1.00]`: ferrum is the herb for nausea, and she removed exactly that entry (2596-2601). After his salve and elixir lines the frostbite entries fall (`[fro 0.67 wea 0.67 nau 0.67]` to `[fro 0.50 wea 0.50 nau 1.00 ...]`, 381-456). Entries his curing does not explain decay in steps (0.91, 0.45, 0.08 in 5941-5958). The temperance strip shows as "it burns away" (2545, 2771, 3098, 3964, 4277).
- **His cures.** Part C: 51 cure lines in 46 s (potash 5, magnesium 6, plumbum 7, aurum 3, ferrum 2; elixir drinks 9; salves on skin 9, head 3, body 2, arms 1; the tree tattoo twice; quicksilver twice; mindseye). He cures every affliction she gives and still loses: the pace of her casts is higher than his single herb, salve and elixir balances can answer (the log does not time his balances: UNVERIFIED).

## 4. Why she won: the decisive 20 s

The last 20 s (lines 5818-5977) are three casts that put the lock back and a double freeze: fulminate (5818), emanation air (5839), fulminate (5863), mudslide (5893), emanation water (5918), freeze (5934), freeze (5960). Before the mudslide his tracker shows asthma, anorexia and slickness already "1.00" and paralysis 0.91 after it. With paralysis and slickness on him he cannot use the tree or his salves, with anorexia no herbs, with asthma no smoking (`kb/afflictions/`): every cure but focus is shut, and fulminated turns focus into paralysis. Then the second freeze lands healthleech on a body that still carries burning and sensitivity, and the leech tick is the kill (SINGLE; Deathsight text).

## 5. Lessons for OUR system

Our water route is this rotation with a glaciate finisher (`src_new/scripts/levi_ataxia/levi/levi_scripts/mage/004_Magi_Offense.lua:1832-1935`, `magi.offense.waterRoutePick`). Each row is graded: SINGLE (this one log) or SOURCE (a game record).

1. **The finisher in her log is the freeze pair plus a leech tick, not glaciate (SINGLE).** `waterRoutePick` stops at "frozen" and then picks glaciate or hypothermia (1850-1872); it casts glaciate only when frozen is above 0.5. No frozen line is printed here, and the kill came with freeze, freeze, with the lock already up. Her log is the first with no glaciate in a kill; the route's own comment still says "No log has a glaciate" (1843). If a target is locked and carries burning and sensitivity, a third and fourth freeze with healthleech may kill without frozen; that is a question to test, not a change. Tag: `004_Magi_Offense.lua:1850`.
2. **She re-fulminates every cycle (SINGLE).** Fulminate recurs 4 times in 21 casts. Our route does it once per bonk while fulminated is down (`004_Magi_Offense.lua:1882-1888`, `st.routeRefulminated`); here each of her three cycles re-casts it, with asthma echoed each time ("Air: Asthma", 5476, 5639, 5863), so asthma may be what she is renewing rather than fulminated. Compare before changing the once-per-bonk rule.
3. **OVERLOAD with OSCILLATE works for her (SINGLE).** Our trigger table for destabilise lists oscillate as giving `{"epilepsy", "stupidity"}` (`src_new/triggers/levi_ataxia/for_levi/leviticus/502_Destabilise.lua:42`) and the route's overload pick uses alarm, reverberation, lullaby or tremors (`SPARE_VIBES`, `004_Magi_Offense.lua:1812`, read by `overloadPick`, 1814). Her four oscillate destabilises target Sprucebruce ("lashing out at Sprucebruce."), and her tracker, not a game line, takes asthma. One log; the game record 2060 stays the source for which vibe is safe.
4. **Erode is separate from magma (SINGLE).** "You cast a spell of erosion at Aegoth." is cast 19 times in parts A and B and 0 times in part C; magma's temperance strip ("burns away") is on the same rows as the opener. The order of the two in her routine is not shown.
5. **No stormhammer, destroy or conflagrate in the whole file (negative search: `kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt`).** Her water route needs none of our fire-route steps. Nothing here supports or contradicts `xx`.

Open: what the final message "blackened metal tank" is; what her `ILLUSION` tag marks; whether Aegoth was frozen at any time.
