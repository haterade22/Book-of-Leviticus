# Serpent vs Veera (Psion), three spars in the arena: three losses (bleed-out lock, flurry, flurry)

> Sources: `kb/raw/logs/ours/2026-12-17_195720_Veera.log` (F1), `..._200723_Veera.log` (F2), `..._201055_Veera.log` (F3):
> our recorder, v4.7.737 in all three headers (the v4.7.738 curare-first hotfix was committed at 20:03:49, between F1 and F2,
> and was not imported: the live profile still read `ataxiaVersion = 4.7.737` after F3). OURS, one opponent (SINGLE). The
> maintainer, 2026-12-17 ~19:40 Central: "I just fought Veera 3 times"; "She was Psion". Times are seconds after the first row
> of that log; `:N` is a line of that log. Read as a test of the whole system (the maintainer: "treat it like we are testing
> our full system").

## The three results

| Fight | Length | Result | The kill |
|---|---|---|---|
| F1, 19:57:20 (she attacked first) | 293.0 s to the death | LOSS | a bleed-out under a full lock: one EXSANGUINATE and COMBUSTION at 277.51 gave anorexia, bloodfire and paralysis onto impatience and haemophilia; "You fall to the ground as the last drops of life-giving blood drain out of your body." 15.5 s later |
| F2, 20:07:23 (our attack) | 87.4 s | LOSS | FLURRY at unweaving spirit 4 at 67.65 s took 5968 (Healthy to Dying) [checked: r-20261217203810-e2286f33]; bleeding under haemophilia kept us at Maimed or Dying; a second COMBUSTION at 85.18, then EXSANGUINATE (145) killed |
| F3, 20:10:55 (our attack) | 66.7 s | LOSS | two FLURRYs at unweaving spirit 4: 5968 at 62.22 s, 5688 at 66.66 s (killing) [checked: r-20261217203810-e2286f33] |

All three: "You have been defeated and are thrown out of the Arena." The recorder's result rows say `# result L | ... | oppclass Psion`.

## Why each was lost

**F1.** For 277 s neither side locked the other: she never held more than one of our three lock pieces before 277.51, and we held
her in no lock at all (the scorecard's learner: mean pieces on her 0.24, softlock 0 s). Then at 277.51 (20:01:57.70) one hit
closed it: "The blood that flows from your wounds spontaneously bursts aflame" (COMBUSTION, record 2724: "impossible to apply
salves ... cured once all bleeding is clotted away") with EXSANGUINATE's anorexia (record 2703: "if they're already bleeding
significantly"), and paralysis on the same blade. What stood: anorexia shut every eat (magnesium for paralysis, ferrum for
haemophilia), bloodfire the epidermal salve for anorexia, haemophilia the clot that cures bloodfire, paralysis the tree,
impatience (272.27) the focus, weariness (held) our SHRUGGING (`kb/afflictions/class-cures.md`, Serpent). Asthma came back at
281.64. The bleeding rose 330, 410, 450, 615 a tick (276.53 to 287.49). **The moment it was lost:** the tree went at 275.50 on
dizziness ("[Curing]: TOUCH TREE"), 2.0 s before the lock, and it came back at 289.4 under paralysis; and haemophilia had been
held 124 s of the fight (42%), so the bleeding that EXSANGUINATE and COMBUSTION need was always there.

**F2.** Asthma from 47.64 shut the pipe; unweaving spirit came at 49.85 and rose (2 at 53.81, 3 at 57.80); the tree at 59.39
took asthma and a level, asthma came straight back (59.43), and the spirit was 4 at 65.79. The FLURRY at 67.65 was "a
devastating flurry of 4 strikes". After it we never came back above Maimed: haemophilia stood (65% of the fight) and the
bleeding ticks were 805 and 1155. **Lost at** 59.43-65.79: asthma held while the spirit rose, with paralysis taking the eats.

**F3.** Asthma from 32.67 to 66.52: 33.85 s with one aurum eat inside it, and that eat took weariness [checked:
r-20261217203811-67684f4b]. The kelp buffer stood beside it: weariness (PUNCTURE, from 24.78) and clumsiness (SEVER, from
40.86), so even an aurum eat took asthma one time in three (one eat takes a random affliction of its herb,
`kb/CONFLICTS.md` #107). Our eats went to magnesium (paralysis on nearly every weave), plumbum and ferrum (the unweaving mind
and body prioaffs). The spirit came at 45.02 and rose each 4.0 s (gaps 3.997, 4.001, 4.027, 4.041 s
[checked: r-20261217203811-92b4cb55]) to 4 at 61.01; FLURRY at 62.22; 5 at 65.05; the tree at 66.52 took asthma and one level
(5 to 4), and the second FLURRY came 0.14 s later. From 22.47 (`cq all`) to the end we sent no attack: `stand`, `touch shield`
and `evade` only. **Lost at** 48.98 (spirit 2 with asthma), the first moment a rule could have put asthma first; no rule did
(`Algedonic.AntiPsion` gave that order only while we were NOT paralysed, and we were paralysed 59% of the fight).

## Her offense (what each weave gave us; OURS, the GMCP rows of the same packet)

She attacked every 2.08 to 2.10 s (median gap between weave lines, all three fights), and almost every weave carried paralysis
("Your body locks up as lightning explodes from the blade as it hacks into you.": the DISRUPTION preparation). We were
paralysed 38.19%, 61.27% and 58.61% of F1, F2 and F3 [checked: r-20261217203812-00cf11cc].

| Her line (the weave) | What it gave us |
|---|---|
| "... severs the muscles in it with a precise blow of her translucent sword" (SEVER) | clumsiness, arm damage |
| "A sharp pain across your throat and a sudden lack of breath ..." (DEATHBLOW) | asthma |
| "... darts out her blade and drives the tip into you just beneath your right shoulder" (PUNCTURE) | weariness |
| "... lashes ... your thoughts scatter like leaves on the wind" | unweaving mind (1) |
| "... lashes ... your muscles grow weak, lethargy overcoming you" | unweaving body (1) |
| "... lashes ... the very fabric of your being violently rebels against your mortal flesh" | unweaving spirit (1), prone |
| "Stars explode in front of your eyes as Veera smashes a translucent mace into the side of your head" | impatience, damaged head, stupidity, prone |
| "Pain explodes through your skull as Veera brings a translucent mace around in a savage backhanded blow" | dizziness, stupidity |
| "With a brutal thrust of a translucent sword, Veera sinks her weapon into your guts" (EXSANGUINATE) | nausea; anorexia when we bled |
| "Veera brings a translucent battleaxe down in a powerful overhanded blow upon you" (OVERHAND) | prone |
| "Golden chains of light coalesce in the hands of Veera ..." (LIGHTBIND) | lightbind (held 75%, 62%, 55% of the fights) |
| "In a blur of motion Veera rushes at you, her blade rending your flesh in a devastating flurry of 4 strikes." (FLURRY) | 5968, 5968, 5688 health; the strikes were 4 at spirit 4 each time |

The unweavings rose by themselves one level each 4.0 s (above). The line that raises a level is none: only the GMCP row
`unweavingspirit (N)` shows it. Her cures: F1 aurum 57, pipe 27, magnesium 25, tree 14, argentum 7, quicksilver 6, ruby vial
6, focus 5, cuprum 2; F2 pipe 9, aurum 7, tree 2, argentum 2, sip 2, magnesium 1, quicksilver 1; F3 pipe 6, magnesium 3, aurum 2,
sip 2, tree 1, quicksilver 1, argentum 1. Her clocks (the opponent model, OURS, three logs): eat 1.652 s busy median, tree
14.04 s minimum gap, smoke 9.83 s median, focus 18.2-26.9 s, sip 30-55 s; paralysis lived 0.134 s median on her (21 eats).
She never used EXPUNGE.

## The scorecards

PASS / FAIL / NOT EXERCISED. "Fixed" names a change in this branch (veera-spar), not released.

### F1 (295.6 s, she attacked first)

| Component | Expected | Actual | Grade |
|---|---|---|---|
| Class detection | Psion by the first hit | header `attacked by Psion`; live NDB `Psion` | PASS |
| Curing set | `classDetect.setFor("Psion")`: `normal` (no `psion` set on `validCuringsets`) | `currentCuringset = normal` (live), switched 19:50:25, before F1; no `curingset` row in any log | PASS |
| Curing sync | none within 60 s of a hit | no sync batch in the log (every `curing priority` row is a swap or a prioaff) | PASS |
| Paralysis cure | eaten at once | median 0.99 s held; 93 paralyses | PASS (her tempo, not our cure, held us 38%) |
| Asthma | cured before the pipe matters | median 7.73 s, max 18.57 s; 13 `prioaff asthma` sends; that rule gave way to paralysis | FAIL (fixed: AntiPsion FLURRY) |
| Haemophilia | cured while we bleed | held 42% of the fight, max 33.56 s; the bloodfire lock needs it | FAIL (fixed 2026-12-18: haemophilia first against a Psion) |
| Tree | kept for the lock | spent on dizziness at 275.50, 2.0 s before the lock; back at 289.4 under paralysis | FAIL (tested 2026-12-18: not the lever; paralysis came on the lock's blade) |
| Anti-Psion prioaffs | unweaving mind/body at 2+, DECONSTRUCT pair | 10 mind, 5 body prioaffs; no two at 3 all fight | PASS |
| Kill alarms vs Psion | a box before DECONSTRUCT, FLURRY, EXCISE, the bloodfire lock | none exists for FLURRY or the bloodfire lock (no Psion entry in `003_Kill_Alarms.lua`) | FAIL (FLURRY fixed; bloodfire open) |
| Offense: rounds | a round each balance | 45 DSTABs landed of 76 sent; 325 refusal lines (paralysed, prone, off balance) | PASS (delivery) |
| Venom pairs | across cure herbs, curare first | curare in every pair to 19:58:27 (20 `curare xentio`); from 19:59:03 kelp-first: 37 `xentio kalmia`, 8 `kalmia vernalius` (both venoms kelp) | FAIL (fixed in v4.7.738: `curareByModel` off; residue open, rank 5) |
| Opener | first attack quickly | IMPULSE confusion curare at 0.64 s, first DSTAB 2.54 s | PASS |
| Hypnosis | trance, suggest, snap | 43 HYPNOTISE sends: 9 trances, 8 "too alert", 7 "already attempting"; 7 SNAPs, 11 suggestions fired (hypochondria 7) | PASS (spam, known) |
| IMPULSE confusion against EXPUNGE | confusion up | 6 impulses, `+tar confusion` 8, "Veera looks about bemusedly." 4 | NOT EXERCISED (she never expunged) |
| Opponent model | class, clocks, order | live: Psion, conf 0.74, 17 votes, eat 1.70 s; offline parity 30 of 30 logs | PASS |
| Adaptive rule | curare stays while paralysis buys tempo | kelp-first fired from 19:59:03 (the model said she cures paralysis first, so curare went last) | FAIL (fixed in v4.7.738) |
| Blocked hits | each block stamped | `!tar miss` 1; 3 bites into her quicksilver read as `+tar fangbarrier` (a replacing line: nothing to take back) | PASS |
| Target tracker | her cures match | no cure line while its blocker was believed on (offline model) | PASS |
| Defences | shield, rebounding, parry | 4 of her weaves "rebounds off your magical shield"; our shield cleaved 1; 21 malachite smokes (rebounding on prone); 15 parry changes | PASS |
| Press/defend/leave | (advisor not built, `docs/plans/pvp-disengage.md`) | 11 leaves, 11 followed (0.27-8.18 s) | NOT EXERCISED |
| Fight log | rows, result row, Keep line | 10608 rows; `# result L ... oppclass Psion`; no `# kept` row; the kinds line did not name `!tar`, `L`, `C`, `R` | PASS (kinds line fixed) |

### F2 (91.1 s, our attack)

| Component | Expected | Actual | Grade |
|---|---|---|---|
| Class detection, set, sync | as F1 | header `our attack`; set `normal`; no sync | PASS |
| Asthma under unweaving spirit | eaten before level 4 | held from 47.64; only the tree (59.39, 73.39) took it; spirit 4 at 65.79 | FAIL (fixed) |
| Kill alarm FLURRY | box and shield at spirit 3 with asthma | none | FAIL (fixed) |
| Haemophilia | cured while we bleed | held 65%; bleeding 805 and 1155 a tick after the flurry | FAIL (fixed 2026-12-18) |
| Offense | a round each balance | 4 DSTABs landed of 10 sent; 218 refusal lines; paralysed 61% | PASS (delivery); the paralysis is hers |
| Opener | first attack quickly | PINSHOT (2.8 s of balance) then `dstab xentio kalmia` refused (paralysed); first prick 4.73 s | FAIL (cost, open rank 6) |
| Venom pairs | across herbs | 6 `xentio kalmia`, 2 `kalmia vernalius`, 2 `curare kalmia` | FAIL (v4.7.737; fixed in 738) |
| Opponent model offline | class known | the class came only from the header, which said "our attack": class unknown | FAIL (fixed: the result row) |
| Leaves | | 6, 6 followed (1.15-1.83 s) | NOT EXERCISED |
| Fight log | | 3414 rows; result L, oppclass Psion | PASS |

### F3 (70.0 s, our attack)

| Component | Expected | Actual | Grade |
|---|---|---|---|
| Class detection, set, sync | as F1 | set `normal`; no sync | PASS |
| Asthma under unweaving spirit | eaten before level 4 | 33.85 s, one aurum eat (took weariness) | FAIL (fixed) |
| Kill alarm FLURRY | box and shield | none; two flurries | FAIL (fixed) |
| Unweaving mind/body | prioaff at 2 | 5 mind, 4 body prioaffs; body reached 3 once (44.80), cured at 47.21 | PASS |
| Offense | a round each balance | 2 DSTABs landed of 8 sent; nothing sent after 22.47 | PASS (delivery); the maintainer defended from 22.47 |
| Venom pairs | across herbs | 8 `curare xentio` | PASS |
| Opener | | PINSHOT, first prick 2.89 s | FAIL (cost, open rank 6) |
| Opponent model offline | class known | unknown (header "our attack") | FAIL (fixed) |
| Leaves | | 5, 5 followed (0.88-1.87 s); 52 presses | NOT EXERCISED |
| Fight log | | 2895 rows; result L, oppclass Psion | PASS |

## Across the three fights

- **What changed:** F1 was long (295 s) because she had not built bleeding and spirit together; in F2 and F3 she went to the
  spirit under asthma at once and won in 87 and 67 s. Our side changed from kelp-first pairs (F1 from 19:59:03, F2) to
  curare-first (F3), and from attacking to defending in F3 at 22.47.
- **Leaving never paid:** 211 presses of `evade`, `tumble` or `fly`, 22 leaves, and she arrived after every one of the 22
  (min 0.27 s, median 1.603 s, max 8.18 s) [checked: r-20261217203813-e6b77785]. Lightbind held 55-75% of each fight. Against
  this Psion the state is DEFEND (`docs/plans/pvp-disengage.md`, section 3, Psion row).

| COPY / BEAT / AVOID | What | Evidence |
|---|---|---|
| COPY | Paralysis on every attack: it took our tree (paralysis blocks it) and most of our rounds (325, 218, 159 refusal lines) | her DISRUPTION rider; our curare on every DSTAB is the same tool (v4.7.738) |
| COPY | A buffer of the same herb beside the gate: weariness and clumsiness beside asthma, so each aurum eat took asthma one time in three | F3, 32.67-66.52; the maintainer's filler rule (`kb/mechanics/foundations.md`, "Risk and reward") |
| COPY | A slow kill that rises by itself (the spirit, 4.0 s a level) under a gate (asthma), and a burst to finish (FLURRY) | F2, F3 |
| BEAT | She cures paralysis in 0.134 s median, but her weaves are "Useable paralysed: No" (records 2703, 2704): each paralysis still moves her next weave | the opponent model, F1-F3 |
| BEAT | Her FLURRY and EXSANGUINATE are "blocked by shield/prismatic" (records 2704, 2703): a shield at spirit 3 costs her a CLEAVE | F1: 4 weaves stopped by our shield |
| AVOID | Leaving a lightbinding Psion: 22 of 22 followed | above |
| AVOID | Asthma held while the spirit rises; a defence that gives way to paralysis against a class that paralyses on every weave | F2, F3 |
| AVOID | Haemophilia and bleeding left up: EXSANGUINATE's anorexia and COMBUSTION's bloodfire need the bleeding | F1 277.51, F2 65.44 and 85.18 |
| AVOID | The tree spent on a non-lock affliction while haemophilia and bleeding are up | F1 275.50 |

## Our handling of a Psion (the maintainer: "another excellent viewpoint of Psion and how we handle it")

**(a) Defence.** She built all three routes at once: the unweavings (mind and body cured at level 1-3 every time: DECONSTRUCT
never came near two at 3), the bloodfire lock (F1, won), and FLURRY under asthma (F2, F3, won). Our anti-Psion rules
(`Algedonic.AntiPsion`, `unweavingFirst`) covered DECONSTRUCT only. FLURRY was believed "not a route" for OUR offense
(`.claude/classes/psion.md`, "Kill routes (all)": no certain kill), and nothing defended it: the one asthma rule gave way to
paralysis. Fixed (below). The bloodfire lock: haemophilia first since 2026-12-18 (Open, rank 2). EXCISE never came near: our mana stayed High or Full.

**(b) Offense against a Psion.** EXPUNGE was never used, so confusion's block was not tested: IMPULSE confusion went 6 times in
F1, 1 in F2, 0 in F3 (the Serpent class venom for a Psion was removed in v4.7.734, since no venom gives confusion). Our DSTABs
landed 45, 4 and 2 times: paralysis on her lived 0.134 s, clumsiness 1.756 s (eat) and she ate aurum 57 times in F1. We never
held her in a soft lock. What works against her tempo is paralysis and clumsiness (`.claude/classes/psion.md`, "Hindering
Psions": about 30% weave misses with clumsiness) and our shield; the kelp-first rounds of F1 dropped the paralysis.

**(c)** The dossier: `.claude/classes/psion.md`, "## Dossier".

## Fixes made (branch veera-spar, not released)

1. `Algedonic.AntiPsion` (`algedonic_defense_1.0/001_Anti_Priorities.lua`): from unweaving spirit 2 with asthma (and no
   anorexia) the asthma goes first and does not give way to paralysis; from spirit 3 with asthma a box ("FLURRY: UNWEAVING
   SPIRIT N AND ASTHMA") and `Algedonic.killShield()` (a shield blocks FLURRY; not while paralysed). DECONSTRUCT's pair
   (`unweavingFirst`) still goes first. After review 740: the box says "SHIELD, DO NOT ATTACK" or the reason there is no shield;
   one shield a spirit level, none while prone or in a group fight; the order ends when we stop facing the Psion and gives
   way to paralysis below spirit 2. Tests: `src_new/tests/test_kill_alarms.lua`, the six FLURRY tests (each broken back).
   MODEL, not run on a fight: in F3 the order would have come at 48.98, with three kelp afflictions up, so at most three aurum
   eats (about 5 s at our eat clock) before the pipe opened.
2. `tools/opponent_model.py` `detect_class`: the recorder's `# result ... | oppclass <class>` row is the third class source
   (after the header's `attacked by` and the class-cure lines). F2 and F3 had no class offline before. Test:
   `test_the_result_row_names_his_class_when_nothing_better_does` (broken back).
3. The fight log's second header line names every row kind (`!tar`, `L/S`, `C`, `R`). Test: `test_fight_log.lua` (broken back).

## Open, ranked by what it cost these fights

1. (fixed above) FLURRY under asthma: two of three deaths.
2. **The bloodfire lock**: DONE 2026-12-18 (branch fight-defence, not released). Against a Psion, held haemophilia takes the
   prioaff slot, yielding to paralysis, behind the DECONSTRUCT pair and the FLURRY asthma order (`Algedonic.AntiPsion`,
   `psionHaemophilia`); the server clots at once after the cure. A Veera-like model (MODEL, UNCHECKED): her bloodfire route
   100% -> 0% of 400 fights. The clot line (30 against 100) changed nothing: not built. The threshold: below (OURS, this
   page's facts). `.claude/projects/curing/README.md`, "A Psion's bloodfire lock". Live check 643. F1's death; F2's end.
3. **The tree on approach**: TESTED 2026-12-18, NOT BUILT. Her lock came with paralysis on the same blade (277.51), which shuts
   the tree, so a kept tree could not have been used; the model: tree held 96% against 100% with `CURING TREE ON`, and 0%
   either way once haemophilia goes first. The curing README, "The tree tattoo".
4. **Rounds lost to paralysis**: DONE 2026-12-18 (branch fight-defence). A Serpent press while GMCP says we are paralysed sends
   nothing and is remembered; the paralysis cure sends that round at once (`serpent.paraHold`, `serpent.onParalysisCured`;
   `.claude/classes/serpent.md`, "PARALYSED"). Live check 645.
5. **The second venom of a pair** (`pickVenom(v1)`, `serpent/002`): when the tracker believes paralysis is held, both venoms
   come from the kelp list (xentio, kalmia, vernalius). The maintainer's rule (relayed 2026-12-17: pair across cure herbs,
   each piece must buy something, paralysis first) is not written in the repository, and the two halves can disagree (a
   piece of another herb that buys nothing). A decision for the maintainer.
6. **PINSHOT first** against a Psion: 2.8 s of balance before the first DSTAB (first prick 4.73 s in F2, 2.89 s in F3); she
   never left the room.
7. **The shield swap** (`gotDef`, `parshield`): every shield up sets paralysis and slickness to 25 for 1.4 s (28 rows); she
   cleaves the shield, and paralysis came 0.13 s after the shield in F3 (34.46 to 34.59). MEASURED and REMOVED 2026-12-18: in all
   our fight logs the shield stood 1.67 s at the median (41 shields that ended, OURS); 13 herbs went to another affliction while we were
   paralysed inside the 1.4 s, and a paralysis took 1.83 s to cure (n=21) against 0.77 s without the swap (n=392). A tumble keeps it.
8. **Command noise**: `curing priority defence endure reset` after every ENDURE (116 rows; FIXED 2026-12-18, one for each set,
   `.claude/projects/defense/README.md`, "One reset for each defence"), `endure`/`endure stop` on every
   paralysis (known, `kb/mechanics/balance-and-queueing.md`), the five refused commands each round (`order adder kill`,
   `g body`, `g gold`, `stand`, `wield shield dirk`; also in the Antoninus spar).

## Facts this page is the home of (OURS)

- The unweaving tick: one level each 4.0 s on us (3.997 to 4.041 s, five gaps, F3) [checked: r-20261217203811-92b4cb55]. It
  answers `docs/live-checks.md` 401 from the victim's seat (the row asks for our unweave on a target).
- FLURRY: "a devastating flurry of 4 strikes" at unweaving spirit 4, three times: 5968, 5968, 5688 health (Healthy to Dying)
  [checked: r-20261217203810-e2286f33]. Our maximum health is not in the logs.
- Her weave lines and what each gave (the table above).
- A Psion followed 22 of 22 leaves while lightbind stood (above).
- EXSANGUINATE's anorexia and the bleeding (F1, F2): four EXSANGUINATEs gave nausea and paralysis and no anorexia while the
  server clotted at 100 (19:58:02, 19:58:14, 19:58:31, 19:59:42: no haemophilia); each one with haemophilia held gave anorexia
  (20:00:24, 20:01:02, 20:01:47, 20:01:57 in F1; 20:08:29 in F2), the bleed ticks before two of them 180 (F1 20:01:45.705)
  and 185 (F2 20:08:27.576). So "bleeding significantly" (record 2703) is at or below about 180 (SINGLE).
- DEATHBLOW gave asthma and haemophilia together, with no paralysis (F1 :733, :9245): the LACERATION preparation in place
  of DISRUPTION on that weave. Haemophilia came back 1.2 s after a cure in F2 (20:08:24.053 -> 25.230).
