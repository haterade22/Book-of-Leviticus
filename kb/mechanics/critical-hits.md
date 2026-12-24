---
topic: mechanics
confidence: mixed (tagged per claim)
sources:
  - kb/raw/help/13.8_adventurer-vs-denizen-combat.txt
  - kb/raw/help/19.10.2_offensive-artefacts.txt
  - kb/raw/abadmin/emulation_guidedstrike_2727.txt
  - kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt
  - kb/raw/logs/ours/2026-12-01_091132_Aegoth.log
  - kb/raw/logs/ours/2026-10-28_073547_Tabethys.log
code:
  - src_new/triggers/levi_ataxia/for_levi/leviticus/334_Crits.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/020_Wade_Log.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/014_Boon_Advisor.lua
  - tools/wade_stats.py
last_verified: 2026-12-23
---

# Critical hits against denizens

A critical hit multiplies the damage of one attack. Against denizens it is most of our damage: in the session below a crit averaged
about 13x. So a boon that adds crit chance or crit damage is worth what our own crit rate and tiers make it, and those we now measure
(the wade log, `out`: `.claude/projects/mnemosyne/10-wade-log.md`, "Our hits").

## The tiers

**BASE, CONFIRMED (HELP 13.8, captured 2026-12-04 with `help critical`).** "Higher experience levels provide the benefit of critical
hits, which will come more often as you rise farther."

| Line word | Multiplier | Source |
|---|---|---|
| CRITICAL | 2x | HELP 13.8 |
| CRUSHING CRITICAL | 4x | HELP 13.8 |
| OBLITERATING CRITICAL | 8x | HELP 13.8 |
| ANNIHILATINGLY POWERFUL CRITICAL | 16x | HELP 13.8 |
| WORLD-SHATTERING CRITICAL | 32x | HELP 13.8 |
| PLANE-RAZING CRITICAL | 64x | HELP 13.8 of 2026-12-15: only from a paragon, as a psion or in the Mnemosyne |
| CREATION-RENDING CRITICAL (the HELP writes CREATIION-RENDING) | 128x | the same; our own line is captured (OURS, 2026-12-21, "The line" below) |

**The two upper tiers (CONFIRMED).** The HELP 13.8 of 2026-12-15 adds: "there are two levels of critical hits that are only available from a
paragon, as a psion or in the Mnemosyne", "PLANE-RAZING : 64x damage" and "CREATIION-RENDING : 128x damage"; the copy of 2026-12-04
stopped at 32x. Three more texts name the sixth:
- The Mnemosyne boon Borrowed Power: "Your critical hits can now reach plane-razing level without requiring paragons or the Psion
  class. This does not stack with those effects, however." (`mnemosyne/010_Boon_Seed.lua:74`)
- Psion Guidedstrike: "you will be able to potentially deal up to plane-razing critical strikes" (`kb/raw/abadmin/emulation_guidedstrike_2727.txt`).
- The paragon: our armour holds "a crucious paragon ... critical level gambling" (`kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt`,
  09:45:44).

The seventh comes from the boon Worldreaver: "Your plane-razing critical hits will now rend creation, dealing 128 x damage"
(`010_Boon_Seed.lua:396`). **It replaces the sixth (OURS, MEASURED):** in the five recorded wades with it, 2026-12-08 to 2026-12-14, no 64x crit
came after the ripple of the claim, against 305 before it.

**The 128x crits counted as 2x until v4.7.682.** Our readers knew no word of that tier, and any other word was 2x, so Worldreaver looked like
a loss. In those five wades "2x" is 0.47 of the 4x count after the claim and 0.27 before it. One reader now, `R.critTier` (`mnemosyne/020_Wade_Log.lua`,
also for trigger 334): the word "rending" is 128, which fits both spellings; 2x is only "scored a CRITICAL"; a word that it does not know
is `?`, in the crit rate and in no mean. The older rows cannot be taken apart: `wade_stats.offence` shows the "2x" of a Worldreaver ripple of
such a client (its rows have no `tv`) as "tier not known", 307 crits on 2026-12-15.

## Denizens that resist critical hits

- **BASE, CONFIRMED (announcement):** in the Mnemosyne, denizens "become resistant to critical hits at ripples 150+" (Changes 409, 2026-08-10).
- What "resistant" does is written once, for the guards of the elemental planes (Changes 190, 2024-02-20): "hits will be reduced by one level of crit, with lowest level crits
  becoming standard hits." **INFERRED** that the tower means the same. Then Inevitable End, which holds our critical hits to the lowest level, leaves none from ripple 150.
- `AUDIT CRITRATE` shows the parts of our critical hit rate, `AUDIT CRITICAL` the bonus to the damage (Changes 425, 2026-09-15). Not captured.

## The line

"You have scored a CRUSHING CRITICAL hit!" (trigger `334_Crits.lua`: "You have scored" with the word CRITICAL or RENDING). It comes BEFORE the damage rows
of its attack. 334 deletes the line while the basher runs (not in manual mode), so our own logs have none of our crit lines: kb/raw has
only other players' ("Saibel has scored a CRUSHING CRITICAL hit!", `kb/raw/logs/ours/2026-12-01_091132_Aegoth.log:6166`; "Tabethys has
scored an ANNIHILATINGLY POWERFUL CRITICAL hit!", `2026-10-28_073547_Tabethys.log:743`). 020 reads the tier by one word:
crushing, obliterating, annihilating, shattering, plane, rending. **CAPTURED by the wade log (OURS):** "You have scored a WORLD-SHATTERING CRITICAL
hit!!!" (three marks) and "You have scored a PLANE-RAZING CRITICAL hit!". With Worldreaver: "You have scored a CREATION-RENDING
CRITICAL hit!" (one mark; first at 2026-12-21 10:01:46.959, the raw wade record 2026-12-21_094634_Runewarden.log:24143; 361 lines on 2026-12-21 to 23).
Since 2026-12-04 the wade log keeps the first line of each tier in a session as the game wrote it
(`out.lines` of the rip row, column `lines` of the table `offence`).

## Our crits (OURS)

**MEASURED, our Magi, the session of 2026-12-04, `bashStats.criticals` since login** (read live by the coordinating session):

| Tier | 2x | 4x | 8x | 16x | 32x | plane | all |
|---|---|---|---|---|---|---|---|
| Crits | 40 | 185 | 148 | 84 | 44 | 34 | 535 |

At 64x for plane-razing the mean multiplier is (2x40 + 4x185 + 8x148 + 16x84 + 32x44 + 64x34) / 535 = 6932 / 535 = 13.0x. The lowest
tier is the rarest: at our level most crits are 4x or 8x.

Our crit chance includes the Stygian pendant, +6% (`docs/my-artefacts.md`; the artefact text: "increases your chance of critical hits
by 6%", `kb/raw/help/19.10.2_offensive-artefacts.txt`). The rate of our attacks (crit attacks / attacks) and the tiers per class and
depth are in the wade report ("Our hits"), from the wades recorded since 2026-12-04.

**MEASURED, our Runewarden with the Lupus shrine, 7 raw records, 2026-12-21 to 12-23** (9,437 crits; `Damage dealt` rows with the crit line before them):

| Tier | 2x | 4x | 8x | 16x | 32x | 64x | 128x |
|---|---|---|---|---|---|---|---|
| Crits | 1251 | 3113 | 2275 | 1481 | 732 | 264 | 321 |

- **Each crit line belongs to the ONE damage row after it**, not to the whole attack: a slice and a smash crit apart.
- **The multiplier is exact.** The median slice is 768 plain, and 735 at 2x and 720 at 4x after the division; the shield smash 509, 507 and 517.
- **From 32x a row is cut at the denizen's last health**, so it comes out low after the division.
- **121,394,319 shown, 50,863,162 base:** crits were 58% of the damage, and a DPS with crits is 2.39 times the base. That base still held the Maya figurine's carry (next row).
- **The figurine's carry is no base damage (found 2026-12-23, v4.7.832).** The blow after `The coalescence of power suffusing you empowers your blow.` holds the overkill of a critical and has no crit
  line. It was 33 to 57% of the "base" in 7 raw records (Runewarden and Serpent). Now it counts as the mean of our plain hits. With the Serpent wade of 2026-12-23: 130,944,989 shown, about 32.0 million base.
  **So each base DPS that we recorded before v4.7.832 reads 1.5 to 2.4 times too high**, for both classes alike; compare it only with others of that time.
- **The cut is not only from 32x (OURS, the raw records of 2026-12-21 to 23, 2026-12-23).** A CLAW row divided by its multiplier: x1 median 4,014 (n 1,162), x8 3,509 (n 209), x16 3,076 (n 121), x32 2,310 (n 75), x128 494 (n 46). BITE and DEVOUR do the same. So a divided critical reads low. To compare attacks, count each critical row as the mean of the plain rows of its source (`tools/minmax_db.py`, `dmg_plain`); a ripple's "base dealt" still divides.
- So every DPS figure of LEVI is base damage (`bashStats_baseHit`, basher/003).

## The open question: does "+3% critical strike chance" add 3 points?

**Season 3 (classleads 179 (2026-12-19), BASE):** the game fixed boons of critical hit chance and damage that "did not apply their bonuses consistently", and rebalanced several ("all of them should now be more effective than before"). Samples recorded before 2026-12-19 do not describe the new behaviour: compare only ripples from Season 3 on. Numbers named in the post: the Ogre combo (It All Ogre Now) 66% crit damage (was 100%), the Druid combo 10% (was 25%), the Sentinel combo 1% crit chance (was 2%), Hawk Eyes at most 3 stacks.

**UNKNOWN.** The game's texts say "3% increased critical strike chance" (Lady Luck's Legacy), "Gain 5% critical strike chance" (Single
Minded Focus; Season 3: 4%, and Lady Luck's Legacy keeps 3% without an echo, classleads 179 (2026-12-19), BASE), "increases your chance of critical hits by 6%" (the pendant). Each can mean +3 points (30% -> 33%) or x1.03 (30% ->
30.9%). The boon screen ASSUMES points, and says so on its row ("if it adds 3 points"; `014_Boon_Advisor.lua`, `M.offenceGain`).

**How our data settles it.** `wade_stats.crit_check` compares, per class, the crit rate of recorded ripples with no crit-chance boon
held against the ripples with one, and prints what each reading predicts for the second side (`add`: p0 + c/100; `mul`: p0 x (1 +
c/100), c the mean points held). The wade report shows it once each side has 30 ripples ("Does +N% crit chance add N points?"). A boon
whose crit chance has a condition (Razor Clarity: "while benefitting from the emulation clarity defence") keeps its ripples out of both
sides. Deeper ripples hold more boons, so the two sides also differ in depth: a first look, not a proof.

**A second check.** The measured ratio of a crit attack's damage to a plain attack's (`ratio` in `wade_stats.offence`, the report only)
should be near the mean multiplier M. Two things bend it: one attack can hit several denizens (a cleave), and a crit attack is counted
as crit when ANY of its hits was one.
