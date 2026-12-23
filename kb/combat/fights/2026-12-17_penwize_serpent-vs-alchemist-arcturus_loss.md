# Serpent vs Arcturus (Alchemist): truelocked by two phlegmatic inundates and REAVEd at full health

> Source: `kb/raw/logs/ours/2026-12-17_194826_Arcturus.log` (our recorder, v4.7.737, millisecond rows; 6,307 lines, 6,220 after the chat rows were removed, ADR-003; the `:N` below are lines of the filed copy), and
> our decision log of that session (`<profile>/decisions/2026-12-17_194551_Serpent.log`, outside git: the rows quoted
> here are its D and E rows between 19:48:20 and 19:51:10). OURS, one log (SINGLE). The maintainer, 2026-12-17 evening:
> "I just fought against an alchie check the logs"; "you need to treat it like we are testing our full system". Times
> are seconds after 19:48:26.830 (the first row) unless a clock time is given; `:N` is a line of the fight log. Every
> number here is OURS (counted in this log) unless it says otherwise.

## Scorecard: the system, component by component

| Component | Expected | Actual | Verdict | Rows |
|---|---|---|---|---|
| Version | the build of main | header `version 4.7.737` = main (`fb4953a41`), so he had all of v4.7.734-737. The decision log's header says 4.7.733 at 19:45:51: the package was reimported between 19:45:51 and 19:48:26 | PASS | :1; decisions header |
| Fight log | every row, a result row, the v4.7.737 Keep/Delete/Share offer | 6,303 rows; `# result L \| name Leviticus \| oppclass Alchemist`; `# stopped: we died`; the offer echo "FIGHT LOG -- Arcturus L, 6303 rows" at 19:51:06.873. Our own echoes are not in the fight log (only in the decision log), and no `# kept` row (no click seen) | PASS | :6219-6220; decisions E 19:51:06.873 |
| Class detection | Alchemist, his set, before the fight | known before the log ("SYNC WAIT ... a fight: Alchemist attacks", 19:47:41); set `alchemist` (`You will now cure using the alchemist set.`, :1191); NDB says Alchemist | PASS | decisions D 3; :1172-1191 |
| Curing set kept through the fight | one set while he hits us | 14 switches: `normal` on each of OUR room changes (7), `alchemist` when he arrived (7), each with `curing priority list` and a defence-list reset (about 30 game lines each). `classDetect.onRoomChanged` resets unless `engaged`; `test_waste_audit_2026_12_16.lua`:558 pins this | FAIL (a recorded design; listed) | :790, 1172, 2267, 2379, 2517, 2705, 2798, 2927, 3777, 3871, 4279, 4302, 4678, 4700 |
| Curing sync | not within 60 s of a hit (v4.7.735) | waited during the fight; started 19:52:02.515, 62.5 s after the REAVE line | PASS | decisions D 1-3, 87-88 |
| Paralysis cures | magnesium at once | 34 paralysis gains; cured by the next eat, except the decisive one: at 19:50:46.939 the eat went to an asthma order (see the death) | FAIL, fixed | :5623-5732 |
| Tempers (antimony) | ginger before the inundate (this doc's own advice) | all four tempers sit in tier 3 of the `alchemist` set, below asthma, slickness, impatience (2) and paralysis (1) (:1196). 12 antimony eats, all in lulls (22-28 s, 42-52 s, 70-86 s); none under pressure. Phlegmatic reached 8 twice and held 8 for 8.9 s (131.53-140.42) through five eats (three aurum, two magnesium) | FAIL (fixed 2026-12-18: the tempers take a free prioaff slot) | :1196; the eat table below |
| Tree | before the lock | 9 touches. The last (137.98, :5643) took lethargy in the packet that gave paralysis and asthma; then the tree was down until 19:50:58.765 (:5980), and paralysis blocks it | random pick (NOT A FAULT) | :5643, 5980 |
| Focus | anorexia's other way out | 1 FOCUS MIND (109.74, :4205), 0.19 s after the first SHRIEK ended. The second SHRIEK (140.42) held focus 2.47 s, and impatience landed 0.25 s before it ended | his route worked (NOT A FAULT of ours) | :4150, 4198, 4205, 5753, 5810, 5821 |
| Class cure (SHRUGGING) | break the lock | 4 sends (:561, 4066, 5073, 5739); "[LOCK] Active cure BLOCKED by weariness -- cure it or run." x10. Weariness held from 91.5 s to 140.3 s, with one break (103.9-107.2), because the aurum went to asthma or clumsiness; the 140.42 SHRUGGING got "You are too weary in body to do that." | FAIL (listed) | :5739, 5758; decisions E x10 |
| Priority swaps | the Alchemist rules | `astImp` (impatience 1 with paralysis + asthma) and `AntiAlchemist` fired: 35 `curing priority impatience 1/2` writes and 35 `curing prioaff impatience`; `parshield` 3 times (25 for 1.4 s after a shield; removed 2026-12-18, no cost here: anorexia or no attacker each time) | PASS (noisy) | :930, 2646, 4157 |
| Kill alarms | warn before his kill | PHLEGMATIC alarm 3 times (7 at 19:50:08.881, 7 at 33.709, 8 at 42.741): 5.2 s before inundate 1 and 13.5 s before inundate 2. No action is tied to it (LEAVE is not built). REAVE's trigger (692) matches the line (:5985); its warning is not in any log | PASS (alarm), NOT EXERCISED (action) | decisions E |
| Escape offer (MAP READY) | a leave when locked | "MAP READY -- locked (stage 2) ... lvmap" at 19:50:14.065 and 19:50:47.250, both while paralysed. Whether UNFURL works paralysed is not captured (`kb/items/cards.md`, a crumpled map: "refusal: UNCAPTURED") | UNVERIFIED | decisions E |
| Press / defend / leave | `docs/plans/pvp-disengage.md` | DESIGN ONLY, nothing built | NOT EXERCISED | |
| Offense: key, route, venoms | the lock, curare first | `zz`, route "indoors: the lock"; 24 `pick dstab` rows, every one with curare in the first slot; 34 rounds | PASS | decisions D 28-69 |
| Offense: paralysed rounds | no round while it cannot go | 12 of 34 rounds sent while GMCP said we were paralysed (`rounds raw`): every command refused ("Paralysed as you are ..." x18, "You are paralysed and cannot do that." x80 in all, most from the evade key) | FAIL (fixed 2026-12-18: held, sent at the cure) | :102-110, 151 ... |
| Offense: per-round prefix | once | `order adder kill` ("already hostile" x29), `g body`/`g gold` (x40), `stand` ("not fallen" x20), `wield shield dirk` ("already wielding" x36) | FAIL (known, listed on the Antoninus page) | |
| Opener (bow, PINSHOT) | the first lock piece fast | PINSHOT took 2.8 s of balance; the first DSTAB went out 6.16 s after the first command; about 2 DSTABs lost (ESTIMATE) | FAIL (listed: a default to change) | :4-29, 517, "The opener" below |
| Hypnosis beside the DSTAB | no delay to a balance attack | same packet as the DSTAB; two DSTABs waited 0.16 and 0.17 s on equilibrium spent by it | PASS (small cost) | :505-517, 2108-2124 |
| Clumsiness-immune classes | no xentio to them on any path | every path gated by `ataxia_wantClumsiness` (read and tested); Alchemist is not on the list | PASS | "Clumsiness-immune classes" below |
| Opponent model (v4.7.734) | learn him; adapt when confident | Arcturus: DEFAULT order, confidence 0.40 (4.0 votes, 6 needed), eat 1.65 s (live, after the fight). Not confident, so no adaptive order; his eat clock (1.61-1.63 s) entered the lock-time estimate ("a lock round counts x3") | NOT EXERCISED (below threshold) | decisions D rows |
| Class venom stall rule (v4.7.734) | aconite waits when cured before each round | fired twice ("aconite goes behind the kelp pieces") and came back twice | PASS | decisions E 19:49:00.286, 19:49:50.474 |
| Blocked hits (v4.7.736) | a blocked venom never counts | 4 first-prick misses: `!tar miss`, curare taken back, the second prick's venom kept; 2 pricks into rebounding (`!tar rebounding`); a BITE into his fangbarrier: `+tar fangbarrier`, no venom | PASS | :244, 1139, 1144, 1485, 3275, 3606; :1097-1099, 2919 |
| Target tracker across rooms | keep what a room change cannot change | he raised rebounding in front of us at 19:48:45.203 (:765); while we were in other rooms the out-of-room reset wrote `rebounding = false`; back in his room the round read "skip flay: no shield or rebounding read" (D 28) and its DSTAB hit the rebounding (:1139), which bounced our xentio onto us (:1135) | FAIL, fixed | :765, 1135, 1139; D 26, 28 |
| His class cure watch (salt, phlogistication) | read it | he used none: 12 magnesium, 14 pipe, 14 icicle-vial sips, 10 focus, 6 aurum, 5 argentum, 3 quicksilver, 1 tree | NOT EXERCISED | |
| Hypnosis | no HYPNOTISE during its rest | "too alert" x5 (3.7-7.9 s after a SNAP; accepted 13.4 s after) | FAIL (known, listed) | :1401, 1480, 1536, 3499, 3601 |
| Glass lily | never while it cannot drop | three `drop lily` at 19:50:52.343 while paralysed, three refusals | FAIL, fixed | :5890-5902 |
| ENDURE | once per fight | ENDURE on each paralysis and ENDURE STOP on each cure (34 each); both need balance and equilibrium (ABADMIN 3111), so they sat in the game's queue ahead of the evade and the shield | FAIL (listed) | |
| Defences | the right one vs an Alchemist | the maintainer touched the shield 8 times; EDUCE COPPER broke it 6 times. Each copper round was copper + ONE wrack with no temper (6 of 6), where his other rounds were TEMPER + TRUEWRACK; each touch cost us 3.40 s of equilibrium, and EVADE needs it: 41 "You must regain equilibrium first." after 100 s | mixed (data below) | :4193-4196, 5036-5039 ... |

## The fight in six lines

1. We opened in a one-exit bedroom (Oniar estate, indoors) with DISPEL, PINSHOT and DSTAB curare aconite; he answered
   with a TEMPER and a TRUEWRACK about every 1.5-2.5 s for the whole fight (31 two-humour wracks, 16 one-humour, 41 tempers).
2. Our paralysis landed 12 times; he ate magnesium after each, a median 0.19 s later (12 delays, 0.07-1.54 s). Our lock on him
   peaked at 3 of 5 (asthma, paralysis, slickness, tracker, 43.17 s).
3. The maintainer evaded out seven times. Arcturus, on a phantom donkey, followed four of them 0.05-1.86 s later (:2365,
   3916, 4349, 4751); after the two evades into the dining hall he had not come in 7.1 s and 12.6 s, and the maintainer
   walked back to him both times (:1047-1065, :2782-2879).
4. Phlegmatic tempers reached 8 twice (104.63, 131.53). Each INUNDATE came with the homunculus SHRIEK, which blocked our focus
   for about 2.4 s. The first (107.23) failed: focus came back first and cured the anorexia. The second (140.42) worked.
5. At 137.98 the tree took lethargy, a wrack gave paralysis and asthma, and our curing ordered asthma over paralysis. The one eat
   before the inundate (46.939) was aurum, and it took the weariness. Paralysis stayed; anorexia, slickness and weariness came at
   140.42 and impatience at 142.63: a truelock with paralysis, at full health.
6. REAVE began at 153.17 (19:50:59.999) with all four humours tempered; we died 3.58 s later (19:51:03.576), the record's
   four-second minimum (ABADMIN 43).

## Timeline

| t (s) | Clock | What | Log |
|---|---|---|---|
| 0.00 | 19:48:26.830 | `dispel`, `purge`, bow, PINSHOT foot, `dstab curare aconite`, adder | :4-39 |
| 1.02 | 19:48:27.854 | his first wrack: paralysis; cured 0.05 s later | :44-54 |
| 11.47 | 19:48:38.3 | our first paralysis on him; magnesium 0.21 s later | :445, 456 |
| 18.26-19.87 | 19:48:45.1-46.7 | `cq all`, `l`, `evade w`: out to the foyer, then the dining hall; set to `normal` | :760-794 |
| 29.8-33.1 | 19:48:56.7-59.9 | `queue addclear free e` twice: back into his bedroom | :1047-1065 |
| 33.46 | 19:49:00.286 | IMPULSE confusion + BITE curare: the bite stopped by his fangbarrier | :1093-1099 |
| 35.13 | 19:49:01.960 | DSTAB curare xentio + SNAP into his rebounding (the tracker had forgotten it) | :1117-1145 |
| 35.39 | 19:49:02.220 | "Arcturus moves over to block the west exit." | :1167 |
| 33-57 | | the second burst: 12 rounds; paralysis landed 5 times, eaten each time | |
| 57.90-64.2 | 19:49:24.7-31.0 | `cq all`, evade w twice; he arrives from the east 1.86 s after | :2161-2365 |
| 79.87-100.4 | 19:49:46.7-50:07.2 | the third burst (DISPEL, 10 rounds), then `cq all` | :2885-3756 |
| 101.38 | 19:50:08.213 | evade w; he arrives 0.67 s later; PHLEGMATIC 7 alarm | :3781, 3863 |
| 104.63 | 19:50:11.46 | phlegmatic 8, impatience | :4064-4065 |
| 107.23 | 19:50:14.064 | INUNDATE 1 + SHRIEK: lethargy, anorexia, slickness, weariness; focus blocked until 16.382 | :4140-4150, 4198 |
| 109.74 | 19:50:16.575 | FOCUS cures anorexia; aurum, realgar: the soft lock breaks | :4205-4213 |
| 111.43, 118.27 | 19:50:18.258, 25.104 | evade n (kitchen), evade s (foyer); he arrives 0.05 and 0.07 s later | :4283, 4296, 4682, 4698 |
| 118-140 | | the foyer: TOUCH SHIELD (typed) and EDUCE COPPER + one wrack, six times; phlegmatic 1 to 8 | |
| 131.53 | 19:50:38.364 | phlegmatic 8, paralysis, asthma | :5383-5387 |
| 137.85 | 19:50:44.677 | magnesium cures paralysis | :5622 |
| 137.98 | 19:50:44.813 | TREE takes lethargy; the wrack gives paralysis and asthma; we send `curing prioaff asthma` | :5636-5643, 5642 |
| 139.81 | 19:50:46.939 | our eat balance back | |
| 140.33 | 19:50:47.155 | aurum: "Your limbs strengthen" (weariness), asthma stays | :5729-5732 |
| 140.42 | 19:50:47.247 | INUNDATE 2 + SHRIEK: lethargy, anorexia, slickness, weariness; our SHRUGGING "too weary"; MAP READY echo | :5737-5755 |
| 142.63 | 19:50:49.464 | impatience (melancholic wrack); focus back 0.25 s later, blocked by it: TRUELOCK | :5809-5821 |
| 144.43 | 19:50:51.257 | recklessness ("None may stand in your way!") | :5852 |
| 146.14 | 19:50:52.970 | he throws an Axe of Gaian Fury; three `drop lily` refused | :5914-5915; :5890-5902 |
| 147.98-150.50 | 19:50:54.8-57.3 | stupidity, haemophilia, sensitivity; choleric to 4: all four humours tempered | :5929-5957 |
| 151.19 | 19:50:58.022 | voyria ("You begin feeling slightly flushed."); its source is not in the log (UNVERIFIED) | :5975 |
| 151.94 | 19:50:58.765 | "You may utilise the tree tattoo again." (paralysed: no touch) | |
| 153.17 | 19:50:59.999 | REAVE: "A sudden nausea and lightheadedness takes hold of your body ..." | :5985 |
| 156.75 | 19:51:03.576 | "Blinding pain seizes your body ..." "You have been slain by Arcturus." | :6040-6043 |

## Why we died (the death analysis)

**The kill line.** "Blinding pain seizes your body as Arcturus's assault causes your organs to simultaneously fail." (:6040),
3.58 s after the REAVE line (:5985). REAVE needs one tempered humour and takes about 10 s with one, 2 s less for each more, at
least 4 s (`kb/raw/abadmin/physiology_reave_43.txt`); we held all four, so 3.58 s fits the minimum within our row timing.

**What stood on us** (the death line, :6041): anorexia, asthma, haemophilia, impatience, lethargy, paralysis, recklessness,
sensitivity, slickness, stupidity, voyria, weariness and all four tempers. Health and mana read Full on every prompt: the
homunculus poison (11 bites, 529-561 each) and two bleeds did not matter.

**Every way out, and what shut it** (from 142.63, the truelock):

| Way out | Shut by | Since |
|---|---|---|
| Eat (magnesium for paralysis) | anorexia | 140.42 (INUNDATE 2) |
| Salve (epidermal for anorexia) | slickness | 140.42 |
| Smoke (realgar for slickness) | asthma | 137.98 |
| Focus (anorexia) | the SHRIEK, then impatience | 140.42-142.88, then 142.63 |
| Tree | used on lethargy at 137.98; back at 151.94, and paralysis blocks it | 137.98 |
| SHRUGGING (our class cure) | weariness | 140.42 (and 91.5-140.3 before) |
| EVADE, the map | paralysis | 137.98 |

**The moment it was lost: 137.98-140.42 s (19:50:44.813-47.247).** The tree went on lethargy (a random pick) in the same
packet as the wrack that gave paralysis and asthma. `Algedonic.AntiAlchemist` saw phlegmatic 8, asthma and no impatience
and sent `curing prioaff asthma` without a yield to paralysis (alone against one player the door lets a handler's choice
beat paralysis). Weariness was also held, so the aurum was a draw between asthma and weariness (one eat takes one of the
herb's held afflictions at random, `kb/CONFLICTS.md` #107); it took the weariness. The inundate came 0.09 s later. Had the
eat at 46.939 been magnesium, paralysis would have been gone before the inundate: EVADE (the maintainer was pressing
`evade s` every 0.2 s, equilibrium was back since 19:50:45.142) and the tree at 151.94 would have been open. Whether that
saves the fight is UNVERIFIED: he followed four of seven evades within 0.05-1.86 s, and his next sanguine wrack gives
paralysis again.

**What set it up: phlegmatic 8, held 8.9 s.** Both inundates came at 8 tempers, each with four afflictions at once. In the
eight seconds before the second, his EDUCE COPPER + phlegmatic wrack gave asthma four times (131.53, 133.98, 135.91, 137.98)
and our eats followed it (aurum x3), while the tempers sat in tier 3 of the set. Antimony takes 1 to 3 tempers off one
humour, the highest first (below); two or three antimony eats in that window would have put phlegmatic near 4, where an
inundate gives lethargy and anorexia only (ABADMIN 40).

**His kill route** was the guide's primary one (`.claude/classes/alchemist.md`, "Truelock via Phlegmatic Humour"): sanguine
wracks for paralysis every round, phlegmatic to 8, INUNDATE with the homunculus SHRIEK to cover focus, a melancholic wrack
for impatience, then REAVE after a fourth humour was tempered (choleric 1 to 4 in the last 13 s: 137.98-150.50).

## His attacks and what they gave (OURS)

| Attack | Count | What it gave |
|---|---|---|
| TEMPER (a humour line "... humour is tempered") | 41 | one temper each; sanguine to 3, phlegmatic to 8 twice, choleric to 4, melancholic to 1 |
| TRUEWRACK, two humours | 31 | two afflictions: paralysis (sanguine) in most; impatience (melancholic), asthma or weariness (phlegmatic), clumsiness |
| WRACK, one humour | 16 | one affliction; 6 of them came with EDUCE COPPER into our shield |
| "wracks your X humour twice" | 2 | two from one humour (phlegmatic at 59.89, choleric at 150.50): a one-humour TRUEWRACK exists (CONFLICT in `.claude/classes/alchemist.md`, route 1 facts; live check 421) |
| INUNDATE phlegmatic at 8 | 2 | lethargy, anorexia, slickness, weariness at once ("Your surroundings swim ...") |
| Homunculus SHRIEK | 2 | focus blocked 2.32 and 2.47 s, both with the inundate |
| Homunculus claws, then bite | 7, 6 | homunculusmercury, then 529-561 poison |
| EDUCE COPPER ("myriad russet streams ... shattering your shield") | 6 | our shield gone, with one wrack and no temper in that round |
| Axe of Gaian Fury thrown | 1 | 44 and 33 bleed; nothing else seen |
| REAVE | 1 | death in 3.58 s |

## Our curing (OURS)

Antimony, every eat (the game line names the humour):

| Row | Before | After | Removed |
|---|---|---|---|
| :69 | sanguine 1 | 0 | 1 |
| :905, :2640 | phlegmatic 5 (sanguine 2 or 3) | phlegmatic 4 | 1 |
| :918, :2669 | phlegmatic 4 (sanguine 2 or 3) | phlegmatic 2 | 2 |
| :957 | phlegmatic 2, sanguine 2 | phlegmatic 0 | 2 |
| :973 | sanguine 2 | 0 | 2 |
| :1503, :3205 | sanguine 2 | 1 | 1 |
| :1905 | phlegmatic 2, sanguine 2 | phlegmatic 1 | 1 |
| :2691 | sanguine 3, phlegmatic 2 | sanguine 0 | 3 |
| :2790 | phlegmatic 2 | 0 | 2 |

So one antimony eat takes 1 to 3 tempers from ONE humour (12 eats), the higher humour when two are tempered (5 of 5; a tie
went to phlegmatic, 2 of 2). "Your X humour drains some." for part, "drains back to normal levels." for all.

## The coordinator's question: curare or not?

The maintainer: "we were for some reason hitting with xentio and kalmia instead of paralysis". **Refuted from the rows:**
all 25 DSTABs carried curare (24 in the first slot, one `gecko curare`), all five FLAYs carried curare, and only one of three
IMPULSE bites carried kalmia alone (:1625). Every one of the 24 `pick dstab` decision rows names curare first ("dstab curare
gives paralysis"), nine say "curare comes first", and none cites a kelp-first rule; the opponent model was not confident
(0.40), so `curareByModel` never applied. The xentio, kalmia, vernalius and aconite were the second venom of each DSTAB.
Paralysis did not stay for three other reasons: 10 of 25 DSTABs never left (we were paralysed: refused), 4 first pricks
missed, and every landing was eaten a median 0.19 s later.

## The opener: PINSHOT and hypnosis (the maintainer's question)

"We spend a lot of time in the beginning ... doing pinshot and hypnosising and we fall behind." Measured (OURS):

- **PINSHOT cost the first DSTABs.** The first round (19:48:26.830) swapped to the bow and shot: "Balance used: 2.8s."
  (:29, 19:48:26.970). The DSTAB queued behind it ran at 19:48:29.762 into his paralysis (given 19:48:29.668) and
  was refused; the first DSTAB that went out was at 19:48:32.986, **6.16 s after the first command** (and its curare prick
  missed). A straight DSTAB at 26.97 would have gone before his first paralysis (27.854) and a second at about 28.8 before
  his next (29.668): about **2 DSTABs lost** (ESTIMATE, UNCHECKED: it assumes his wracks at the same times; his do not
  depend on ours). The PINSHOT bought nothing here: he never tried to leave; we did.
- **Hypnosis did not hold the balance.** HYPNOTISE and SUGGEST spend equilibrium and went in the same packet as the DSTAB
  (19:48:32.985/.986; 19:48:38.298/.300, "Equilibrium used: 2.10s." for SUGGEST). But a DSTAB needs equilibrium too: twice
  the next round's DSTAB waited on the game's equilibrium queue, 0.16 s (:505-517) and 0.17 s (:2108-2124). Its yield against
  this opponent: two hypochondria fires (:1343, :3454) and no lock piece (our tracker never held impatience on him); he
  focused 10 times.
- **The weapon swaps** (bow, then `wield shield dirk` / `wield shield whip` each round) cost no balance line of their own;
  `wield shield dirk` failed 36 times as "already wielding" and was refused while paralysed.

**My recommendation:** drop the bow opener in a solo fight unless the opponent model's habits say he leaves
(`serpent.config.useBowOpener`, default true, `serpent/002_Serpent_Offense.lua`:206): it cost about two DSTABs against a class
that paralyses from the first second. Keep hypnosis in the rounds: it rides on equilibrium beside the DSTAB, and its measured
cost was 0.33 s in all; deferring it to "the first lock piece sticks" would not have changed this fight. Built afterwards (the PM's decision, 2026-12-17):
`useBowOpener` is now `runner` / `always` / `never`, default `runner` (`aconfig serpent opener`): the bow opener runs only when
`ataxiaOpponent.leaves(target)` counts a time the target left our room (`serpent.md`, `useBowOpener`). Not verified in a fight yet.
(`serpent attackfirst` is already off in this log's header.)

## Clumsiness-immune classes (the maintainer's second question)

"Not all classes are affected by clumsiness ... we should just go straight to sticking asthma." The list is
`ataxia_wantClumsiness` (`ataxia/ataxia/007_Pariah_things.lua`:106-112: Monk and Tekura, Sylvan, Magi, Blademaster, the four
Elemental Lords; the maintainer's rule of 2026-11-08). Every Serpent path that can send xentio, read in this tree:
`pickVenom` builds the kelp order under `wantClumsiness()` (`serpent/002`:1220-1228); the v4.7.734 kelp-first order
(`serpent/004`:234 `R.venomOrder`) only moves curare and the class venom, never adds a piece; the FLAY venom asks
`wantClumsiness()` (:2485); `CLASS_LOCK_VENOM` has xentio only for Infernal, Paladin, Runewarden and Unnamable (:1132-1135);
`getLockingAffliction` names clumsiness for no class (`_groups.yaml`:322-332); the group lock engine never asks for clumsiness
(no match in `ataxia/ataxia/012_Group_Lock_Engine.lua`). Tests: `test_serpent_spar_fixes.lua`:1060-1140 run the real round
against each immune class (kalmia, then vernalius; no xentio). **No path sends xentio to an immune class; nothing to fix.**
Arcturus is an Alchemist, not on the list, so his five `curare xentio` DSTABs followed the rule (the kelp stack for asthma).

## Lessons

1. **AVOID: ordering asthma over paralysis against an Alchemist while a second kelp affliction is held.** The aurum is a draw,
   and paralysis is the piece that shuts the tree, EVADE and the map. FIXED (below).
2. **COPY his route's weak point: the first inundate failed because focus came back before impatience** (107.23: focus 0.19 s
   after the SHRIEK ended). The lock needs impatience inside the 2.4 s SHRIEK. A goldenseal (plumbum) eaten before an inundate at
   phlegmatic 7-8 keeps that piece off; `AntiAlchemist` already orders impatience first at phlegmatic 6+ when it is held.
3. **BEAT the tempers, not the wracks.** He re-gives asthma every 2 s; a temper takes him one TEMPER (about 2.9 s each from 1
   to 8, 111.48-131.53). Antimony at phlegmatic 6+ over asthma (and over impatience at 8) is the change that removes the
   four-affliction burst. SIMULATED 2026-12-18 and REFUTED in that form: antimony at phlegmatic 6+ over asthma made his
   route worse in the model (25% -> 74% deaths). What was built instead: the tempers take the prioaff slot from the first
   temper whenever no other order stands, yielding to paralysis (25% -> 6%; MODEL, UNCHECKED; the curing README, "Antimony
   against an Alchemist").
4. **COPY, with care: the shield against an Alchemist.** A shielded round cost him the TEMPER and one of two afflictions
   (6 of 6 copper rounds: copper + one wrack). It cost us 3.40 s of equilibrium each, and EVADE waits for equilibrium (41
   refusals). Shield when not leaving; never queue it in front of an evade.
5. **AVOID: walking back in.** Twice an evade two rooms away was not followed for 7.1 s and 12.6 s, and both times the
   maintainer walked back into his room (:1047-1065, :2807-2879). The four evades he did follow came 0.05-1.86 s before his
   arrival. Leave two rooms and keep going while he does not come; the map or a room he
   cannot enter is the sure leave (LEAVE design, `docs/plans/pvp-disengage.md`: an affliction lock "pays before the lock").
6. **AVOID: the old doc claim "Ginger cures ALL tempers on that humour"**: 1 to 3 per eat (corrected in the class doc).

## What our build chose, and whether it was right

- **The lock route indoors** (no darkshade kill indoors): right. Our lock never got past 3 of 5: he cures paralysis in 0.19 s
  (median) and his eat clock (1.61-1.65 s) is under our DSTAB (1.63 s, the decision row's estimate "a lock round counts x3").
- **Curare first**: right, and it was sent; it bought his magnesium each time and nothing else.
- **The asthma order over paralysis** (`AntiAlchemist`): wrong with a kelp stack; fixed.
- **Rounds sent raw while paralysed**: 12 of 34 wasted, all refused. Fixed 2026-12-18: the press is held and the paralysis
  cure sends it (`.claude/classes/serpent.md`, "PARALYSED").
- **The set to `normal` on every evade**: a design pinned by a test; with a chasing Alchemist it flapped 14 times (listed).
- **main now (v4.7.737)** is the same build he ran; v4.7.738 (curare always first) changes nothing in this fight, where curare
  was first in every DSTAB already.

## Code changes from this fight (tests failed first)

- `algedonic_defense_1.0/001_Anti_Priorities.lua` (`AntiAlchemist`): at phlegmatic 6+ the asthma order gives way to
  paralysis while a second kelp affliction is held (`Algedonic.stackOf("kelp") >= 2`), and goes out at the paralysis cure.
  Asthma alone on kelp keeps its order over paralysis, as before. Test: `test_kill_alarms.lua`, "phlegmatic 6+, the asthma
  order waits behind paralysis ...".
- `timers/.../003_TargetOutOfRoom.lua`: the out-of-room reset keeps a rebounding that we saw up. Test:
  `test_target_presence_lines.lua`, "the out-of-room reset keeps a rebounding ...".
- `misc_scripts/024_Glass_Lily.lua`: no hourly drop while paralysed, nothing stamped. Test: `test_glass_lily.lua`, "paralysed: ...".

## Listed, not changed (ranked by what they cost this fight)

1. Tempers in tier 3 of the `alchemist` set; no antimony under pressure (the inundates). DONE 2026-12-18 (branch fight-defence,
   not released): simulated first (an Arcturus-like model, 600 fights a cell, MODEL, UNCHECKED), then `Algedonic.alchemistTempers`:
   the most tempered humour takes a free prioaff slot, yielding to paralysis; no set write. Deaths 25% -> 6% on his phlegmatic
   route, 69% -> 65% on a choleric-first one. The curing README, "Antimony against an Alchemist"; live check 644 (does the game
   accept `curing prioaff temperedphlegmatic`).
2. Weariness (blocks SHRUGGING) never raised while a lock builder hits us (held 91.5-140.3 s with one break; "[LOCK] ... BLOCKED by weariness" x10).
3. Rounds sent raw while paralysed (12 of 34): DONE 2026-12-18 (held, sent at the cure; live check 645). The per-round prefix
   refusals (125 lines): open.
4. The curing set to `normal` on each of our room changes while the attacker chases (14 switches).
5. ENDURE / ENDURE STOP toggled on every paralysis (34 each) through the game's queue, ahead of the evade.
6. The `evade` key while paralysed (58 refusals after 100 s) and its extra presses queued into the next room ("You can't evade
   in that direction." x3, :935-939, :4611-4615).
7. HYPNOTISE during its rest after a SNAP ("too alert" x5).
8. The decision row's pronoun ("her rebounding dropped", D 26) for a male target.

## Open

- Does UNFURL (the crumpled map) work while paralysed? Our MAP READY echo fires at lock stage 2 whatever the paralysis (a live
  check for the PM session).
- The voyria at 151.19: from the axe (thrown 5.05 s before) or from something else; no line names it (UNVERIFIED).
- What interrupts a REAVE on us (record 43 says nothing); we could not act.
