# Tabethys (Magi) vs Mizik (Runewarden): LOSS, a 1,300-prompt fight ended by head route, mana drain, truelock and BISECT

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-runewarden_loss_Uez6tOCQ.txt` (Tabethys's own log, 5,557 lines, no clock; filed 2026-12-17). Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me). Seconds UNVERIFIED.
> Her client lines: `You: Magma -> Mizik`, the target row `(|||---) 3945 47%`, prompt `4636h, 3589m ekdb- [icons]`. Icons (names are mine, from the game lines): asthma, impatience, paralysis, slickness, anorexia, `pro` prone, `rl2 ll2` her leg tracker, a head icon for the head damage. Other fighters were in the room (Titonus dies at 4108).

## 1. Who, how long, result

- **Her class: Magi** (56 `You:` casts: Magma, Dehydrate, Fulminate, Bombard, Shalestorm, Emanation; no Holocaust in this file).
- **Mizik: Runewarden (INFERRED).** Two runeblades (a blackened sword and a verdant blade), rune flashes "mannaz" (5055) and "kena" (5198, 5399), an Orcsplitter battleaxe for the kill, "Lightning follows the path of an Orcsplitter battleaxe" (5485, 5537; the same text is the BISECT fire line, `.claude/classes/runewarden.md:339`). **CONFLICT:** `..._loss_tabethys_unknown_7l0FmiWY.txt:182-311` shows a "Mizik" with Doublestab, hypnosis and a snake (a Serpent). Same player on two classes or two players of one name: UNVERIFIED.
- **Length.** Target 163 (first 622), slain 5540: 1,342 prompts (UNCHECKED). Her lowest true health reading is 2257 (5400); the prompt reads 6280 again from 5454 (an end-of-log jump seen in all her logs today, cause UNVERIFIED).
- **Result.** "You have been slain by Mizik." (5540); the killing text is "Your body gives out before the fulminous fury before the blade can even find your flesh." (5539). His rows: max 8280 at 100 percent (5214), lowest 3945 (47 percent, 4365).

## 2. His kill route, in order

1. **Long middle (602-4960).** Two-sword rounds of -399 or -318 (head, arms, legs; "dealt 7.9% damage to your head", 705, 787, 843), a falcon (-162, 563), rebounding razed (985), mounted charges (656). She kept her health between 3636 (1647) and full all this time, and took him to 47 percent (4365) and 53 percent (4088).
2. **Switch to the battleaxe, leg break, prone (4963-4974).** "swings an Orcsplitter battleaxe at your left leg" (4963), "LEFT LEG DAMAGED", "drives you clean off your feet" (4970), a battlecry (4972). The prone icon is on every prompt from 4974 to death (183 prompts, UNCHECKED); she was thrown off her mount (4971).
3. **Arms and head (5020-5025).** "your left arm shrivels up" (5020), right arm (5024), head damaged (5025). Both arms were re-broken at 5292-5294, 5344 and 5395 after each energy cure (5225-5227, 5320-5322); the next cure is 5503-5505.
4. **Mana drain, KENA impatience.** Mana 8144 (5012) to 6175 (5025) to 3862 (5056, "the mannaz rune flashes", 5055) to 2442 (5136, the gong at 5134). The impatience icon appears at 5254, with her mana at 3589 after a SIP MANA at 5221 (the 40 percent point of an 8562 maximum is 3425; `.claude/classes/runewarden.md:811`, "kena: target <=40% mana -> impatience"); the kena flashes at 5198 and 5399 come with her mana under that point: 2438 (28.5 percent) and 2210 (25.8), each the same in the prompt before and after, so above the 20 percent of AB RUNELORE KENA (`kb/CONFLICTS.md` #119).
5. **Truelock complete at 5276.** Asthma (5056), impatience (5254), slickness and anorexia (5276), paralysis again and again: the five pieces of the Dual Cutting truelock (`.claude/classes/runewarden.md:72`; `kb/afflictions/locks.md`). Anorexia shuts the herbs; impatience shuts focus; the tree and potash were her only cures.
6. **Free hit on the way out.** "Mizik lashes out at you as you turn to flee" -778 (unblockable), 5083, as she tumbled out.
7. **BISECT (5485, 5537).** The first sweep (5485) did not kill; the second (5537) did. The record: BISECT slays an adventurer at 20 percent health or lower when the cutting part lands, needs the hugalaz rune on an edged runeblade, and is blocked by shield or prismatic (`kb/raw/abadmin/runelore_bisect_3107.txt`; `.claude/classes/runewarden.md:73,82`). Her last true health reading was 2257 (5400, about 36 percent of 6280), so the fall below 20 percent happened in the 140 lines between (the lightning part also hurts first, "multi damage ... lightning then cutting"). UNVERIFIED: her health at 5537.

## 3. What she did right, the decisive mistake, the opening

- **Right.** 4,300 lines of an even fight: she answered every limb break (restoration and mending legs, head 5068-5168, energy cure of both arms at 5225, 5320, 5503), took paralysis off with magnesium, summoned an icewall (4725), kept Shalestorm on him and used SIP MANA (5221) and potash.
- **Decisive mistake.** She let the head stay damaged and the mana fall below the 40 percent mark (5254) while prone and with both arms broken, i.e. with no way to stand, no hands to clot ("both of your arms must be whole", 5033) and focus shut. The head stayed damaged from 5025 to 5167 ("Your head feels stronger", 5168).
- **The opening.** (a) Mana: 8144 to 3862 took the 44 lines 5012-5056 and 2442 came at 5136. SIP MANA came at 5221, after the drain and after the kena flash (5198): the drain starts on a broken head, so the head restoration (applied 5068, effective 5168) has to come before the legs. (b) Stand before the axe: she was on a mammoth apparition (4971) that a leg hit throws her from; this is the point at which the lock starts, so the leg after the axe (4963) is the first cure. (c) Shield: BISECT is blocked by a shield (record 3107); UNVERIFIED which of her shields counts (a Magi shield spell, the generic SHIELD, or her artefact "Shield of Absorption", which only absorbs hits: 5196, 5450). (d) Her offence: Conflagrate failed once (4493) and Destroy never came; the 47 percent row (4365) is above the Destroy line. His uruz "rising sun" heals (555, 915) undo her damage.

## 4. Lessons

- **AVOID.** Letting the mana go under 40 percent of maximum against a Runewarden on kena: impatience follows within a hit, and impatience plus anorexia is a lock (UNCHECKED, one fight).
- **AVOID.** Tumbling out of the room with the Runewarden mounted and adjacent: -778 free hit (5083).
- **BEAT (for our DEFENCE vs a Runewarden).** Keep the HEAD cured and mana above 40 percent first: the head route is "a broken head drains mana, kena at 40 percent, then curare and the lock" (`runewarden.md:72`). Prone is the second piece: stand or break the axe's leg hit before it repeats. Bisect needs 20 percent and no shield: raise a shield at the first low reading, not at the sweep.
- **COPY.** She shielded her mana with SIP MANA and SIMULTANEITY at the start (157-167); the 4,300 lines of even trades show the base defence works.

## Open (UNVERIFIED by this log)

- Her real health at 5537; which of her shields BISECT respects; seconds.
- Whether this Mizik is the Serpent of `..._7l0FmiWY.txt`.
- Why "heroic actions can no longer continue unnoticed" (5447) fires (`kb/combat/fights/2026-10-11_mystor_shikudo-vs-depthswalker_loss_EveP2TVe.md:524` notes it follows recklessness).
