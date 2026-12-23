# Tabethys (Magi) vs Sohl (Serpent): LOSS, anorexia shut the herbs, then the scytherus bomb

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-serpent_loss_94Frpqxo.txt` (Tabethys's own log, 1,031 lines, no clock; filed 2026-12-17). Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me). Lengths are lines and prompts, seconds UNVERIFIED.
> Her client lines: `You: Magma -> Sohl`; `[Curing]:`; the target row `(|||---) 3011 47%` (his health and share); prompt `6280h, 8562m ckdb-`; icons (the food icon is anorexia, the moon icon is darkshade: names are mine, from the game lines).

## 1. Who, how long, result

- **Her class: Magi** (casts Magma, Dehydrate, Fulminate, Bombard, Mudslide, Emanation; staff Scintilla). **Sohl: Serpent (INFERRED, strong).** Doublestab (270), a krait, "fixes his gaze ... hisses a sharp command" plus bite (705, 847, 879, 928, 961, 993), and the camus lines of the bomb (965-998). The WHO row is not in this file (negative search, this file only).
- **Setting.** Open road, no arena text. He had killed Tharonus in the room before (205-208), then she targeted him (243).
- **Length.** 243 (target) to 1013 (slain): 214 prompts (UNCHECKED). Her last cast is 719; the other 93 prompts (UNCHECKED) hold no attack of hers (no `You:` row after 719: scope, this file).
- **Result.** "You stiffen and drop dead as the venom proves too much for your system." (1012), "You have been slain by Sohl." (1013). Her max health reads 6280. His max reads 6382 at 100 percent (331, 969); his lowest row is 3011 (47 percent, 447).

## 2. His kill route, in order

1. **Doublestab rounds (270, 316, 359, 415, 463, 532, 582, 612, 655, 789, 913; 11 lines, UNCHECKED).** Paralysis each time ("prickly stinging", then magnesium cures it), darkshade at 271 ("face suddenly reddens"), asthma (416, 791), weariness (317, 464), slickness (658). The krait strips her skin coating (280, 489, 665). She ate magnesium for paralysis 9 times (9 "no longer paralysed" lines); each cure cost a herb balance.
2. **ANOREXIA at 708** ("The idea of eating or drinking is repulsive"), from the hypnosis bite at 705-707 (with vertigo, 706). The anorexia icon is on every prompt from 709 to death (checked with a line scan), so no herb, mineral or ginseng could be eaten for the last 305 lines. Cure per the game record: apply epidermal to the body, or focus mind (`kb/afflictions/database.md:29`). The file has no `epidermal` line (negative search, this file); her FOCUS MIND (711, 775, 833, 893) went to vertigo, shyness and the mental rows.
3. **Pressure ticks while the herbs were shut.** Sunlight -292 (magical) at 767 and 908 (darkshade, `kb/combat/pariah.md:184`); vomiting -671 (unblockable) at 808; efreeti burn -140 (618, 743, 871); fire -176 (875). Her health: 6280 to 5708 (768), 5162 (810), 4868 (911), 4728 (949, the last true reading).
4. **The bomb set-up.** Hypnosis bites give confusion (882), addiction ("terrible hunger", 915; `database.md:24`), disloyalty (850), haemophilia ("subtle change deep within", 931; `kb/afflictions/database.md:104`), then the scytherus bite "light headed and dizzy" (964; database.md:176). Her own curing says "Scenario ekanelia triggered" at 853.
5. **The kill (961-1013).** Bite 1: scytherus then two "scream out in agony as a vicious venom" lines (camus, 965-966). Bite 2 (993): scytherus again and two more (997-998). "You swoon as you suffer a toxic relapse" (1009) and one more (1010), then death (1012). Five camus lines in 50 lines. The prompt reads full health from 967 on (6280); the real health at the kill is UNVERIFIED (the same jump ends the other three Tabethys logs of today). `.claude/classes/serpent.md` (section 2b) holds the other players' cost: 994 and 1362 per camus line (ANOTHER PLAYER, SINGLE each), so five lines is more than her 4728.

## 3. What she did right, the decisive mistake, the opening

- **Right.** First 240 lines: she held him to 47 percent (447) and 54 percent (721) with Dehydrate, Fulminate, Bombard, Mudslide and stripped his temperance (294); she cured paralysis every time, raised rebounding (476) and tree-touched asthma.
- **Decisive mistake.** Anorexia stayed 305 lines with no epidermal. Darkshade, haemophilia and scytherus are all ginseng or ferrum cures (`database.md:67,104,176`); with the eating shut they sat until the camus. `serpent.md` 2b says "one ginseng breaks the bomb"; she could not eat one.
- **The opening she left.** (a) Apply epidermal at 708-720 (she had cekdb balance and equilibrium on 55 prompts, UNCHECKED, with no attack sent). (b) After 719 she sent a flee macro (`f STAND|STAND|NW|P MIRROR HERE`, 12 lines from 818) and never left the room: vertigo (706, 764, 880, 925, "cannot leave the ground") holds the walker; focus mind cures vertigo, but that cost the focus that anorexia also needed. (c) She never raised the pressure on him after 719: he sat at 54 percent (721) and was back to 99 percent by 901.

## 4. Lessons

- **AVOID.** Leaving ANOREXIA uncured while ginseng afflictions are stacked. Anorexia first (epidermal), then the bomb herbs; the lock row of `serpent.md` 2b ("two or more, or anorexia: the lock") assumes the herbs can be eaten.
- **AVOID.** A flee macro that cannot fire (vertigo): 12 sends and no room change. Check `vertigo` before a walk.
- **BEAT (for our DEFENCE vs a Serpent).** Count the herb channel as the thing the Serpent attacks first: anorexia plus darkshade plus haemophilia is a kill with no lock needed. `Algedonic.serpentBomb` should treat anorexia held as "bomb in N bites" (follow-up for the PM, not checked in code here).
- **COPY.** Magnesium on every paralysis (9 cures) kept her free of the paralysis lock through 11 doublestabs.

## Open (UNVERIFIED by this log)

- Seconds of each step; Sohl's real health ceiling (one 100 percent row).
- Her health at the camus lines (prompt reads 6280 at the end).
- Whether "grit your teeth, resolving to battle on" (961) is the hypnosis suggestion line or a Magi defence line; `kb/raw/logs/2026-11-01_claes_runewarden-vs-serpent_loss_azbErKcK.txt:3873` shows the same line before a scytherus bite.
