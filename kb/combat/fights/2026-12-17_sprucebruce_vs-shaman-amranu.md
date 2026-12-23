---
title: Sprucebruce (Infernal) vs Amranu (Shaman), lost to TZANTZA after a truelock with the tree down
sources:
  - kb/raw/logs/2026-12-17_sprucebruce_infernal-vs-shaman_loss_LiMU2Pzb.txt   # the export "SB vs Amranu", filed by tools/kb_log_import.py
  - kb/raw/abadmin/spiritlore_syvis_1942.txt                                  # RELAPSE
  - kb/raw/logs/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.txt          # the relapse line from another seat
code:
  - src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/can(x)/003_Lock_breakers.lua
  - tools/sim/shaman/shaman_sim.py   # --victim-tree
---

# Sprucebruce (Infernal) vs Amranu (Shaman): lost to TZANTZA after a truelock with the tree down

The maintainer filed the export on 2026-12-17 as "SB vs Amranu", with a top player's advice to the logger (via the
maintainer, 2026-12-17; paraphrased in section 4, the text stays out of git). Row numbers below are rows of
`kb/raw/logs/2026-12-17_sprucebruce_infernal-vs-shaman_loss_LiMU2Pzb.txt` (1,334 rows).

## 1. Who and what the log can show

- **The logger is Sprucebruce, an Infernal: ANOTHER PLAYER** (not our character). His name is on the doll: "a vodun doll
  roughly resembling Sprucebruce" (226), "a Vodun doll of Sprucebruce" (827). Infernal: `hellforge invest torment`
  (6-7), dual blunt (a Braincrusher flail, 389; Matsuhama's morningstar, 675), a daemonic hyena (49). His curing system
  prints `[Legacy]: Curing against Shaman (Amranu).` (229) and `Dropped/Restored Paralysis Prio` (390, 446): a
  server-side-curing (SSC) system with priority swaps.
- **Amranu is a Shaman.** The doll (226, 827), the curse line "Amranu points an imperious finger at you." (17 rows),
  the jinx "Amranu gestures imperiously at you." with two afflictions each (8 rows), SOULREND "You feel a horrifying
  ripping sensation as Amranu makes a hooking motion in your direction." (7 rows; our trigger
  `shaman/002_Soulrend_failsafe.lua`:36), and the kill TZANTZA (1327-1332).
- **No time.** `kb_log_import` counts 0 stamps. Every "when" below is a row order. The only clocks are the logger's own
  tree timers: "You may utilise the tree tattoo again. Tree (13.983)" (697), (14.039) (991), (14.095) (1260), ANOTHER
  PLAYER, in line with the tree's 13.95 s (`kb/mechanics/foundations.md`, Clocks).

## 2. The death, step by step

| Rows | What happened | What stood on the logger |
|---|---|---|
| 228-235 | First curse: paralysis. Then "The lips of Amranu turn up in a sinister smile as he gestures deliberately in your direction." (235) | paralysis |
| 276-277 | **Tree 1** took clumsiness. His eat was spent at 273 (ferrum for haemophilia) | clumsiness |
| 320 | "Horror overcomes you as you realise that the curse of paralysis has manifested upon you once again." | paralysis (relapse) |
| 505-509 | Jinx paralysis + weariness | paralysis, weariness |
| 661-662 | Curse asthma | asthma, weariness |
| 702-704 | **Tree 2** took weariness. His eat was spent at 671 (magnesium); aurum took the asthma later (746-747) | weariness, asthma |
| 827, 870-876 | The doll whispered; "As all four of your limbs break" and prone | four broken limbs, prone |
| 930, 1008 | Restoration 1 on the legs; "Your left leg feels stronger and healthier." | damaged legs |
| 991 | Tree ready again (14.039) | paralysis (970), cured by magnesium at 992-993 |
| 998-1004 | Curse weariness, then the sinister-smile line again (1004) | weariness |
| 1011-1012 | Mending on the legs: left leg mends | |
| **1014-1016** | **Tree 3 took weariness** ("Your limbs strengthen and you feel stronger."). Paralysis was off since 993 | weariness; rib and wrist fractures (his own tag at 850: "Wrist Fractures: 2", "Rib Fractures: 5"); damaged right leg (NoRandomCure) |
| **1021** | **Restoration 2 on the legs.** The salve came back only at 1088 ("You may apply another salve to yourself. Legs (4.031)"), after the cure at 1086 | |
| 1029-1033 | Jinx impatience + anorexia | impatience, anorexia |
| 1047-1049 | "the curse of weariness has manifested upon you once again" | + weariness |
| 1051 | Amranu touches his own tree | |
| 1060-1069 | Curse asthma, then slickness ("You feel a sharp pain in your torso, followed by a warm sensation in your veins." 1066; fangbarrier lost 1068); "The doll of you (made by Amranu) no longer exists." (1070) | + asthma, slickness |
| **1078-1080** | **Curse paralysis: the truelock.** His DIAGNOSE (1091-1102): crippled right leg, impatient, anorexic, wearied, asthma, oily, paralysed, bleeding, prone | impatience, anorexia, slickness, asthma, paralysis, weariness |
| 1129-1130 | A weapon passive cleansed voyria ("A surge of power runs from your weapon into your arm, driving out weakness.") | |
| 1144-1281 | stupidity (1144), dizziness + epilepsy (1164-1166), sensitivity + dementia (1229-1231), addiction (1280); bleeding 379 (1157) and 579 (1272) | six TZANTZA afflictions |
| 1260 | Tree ready (14.095), but paralysis stands: no touch | |
| 1327-1334 | "uttering one final word: \"Tzantza.\"" ... "You have been slain by Amranu." | |

**The death in short.** The third tree (1014) took weariness while no other lock piece stood. Fifteen rows later the
Shaman jinxed impatience and anorexia (1029), weariness came back by relapse (1047), and asthma, slickness and paralysis
followed (1061-1080). Every key was shut: eat (anorexia), focus (impatience), smoke (asthma), salve (slickness, and before
it restoration 2 held the salve from 1021 to 1088), FITNESS (weariness), tree (on its clock until 1260, then paralysis).
With no key, nothing broke the lock for 255 rows, and TZANTZA killed at six afflictions (record: "At six afflictions,
death is instantaneous", `.claude/classes/shaman.md`, the tzantza row).

**The window a held tree would have had.** Paralysis was off from 993 to 1078 (magnesium at 992; the next paralysis
line is 1079). Two lock pieces stood from 1032, all four from 1067. So a tree kept from 1014 could have gone between
1032 and 1078 (CONFIRMED by the rows above). Each lock piece it took opens a key (kb/afflictions/cure-channels.md):
impatience -> FOCUS takes anorexia; anorexia -> the eat; asthma -> the valerian smoke takes slickness; slickness ->
epidermal takes anorexia; weariness -> FITNESS takes asthma. The fractures in the pool would have wasted it.

## 3. New lines

| Line | Rows | Status | Reading |
|---|---|---|---|
| `The lips of Amranu turn up in a sinister smile as he gestures deliberately in your direction.` | 235, 1004 | NEW | The Syvis RELAPSE (`CURSE <target> <aff> INVOKE RELAPSE <aff>`, `kb/raw/abadmin/spiritlore_syvis_1942.txt`). CORROBORATED: each came in the round of a curse (paralysis 228, weariness 998), and that affliction "manifested upon you once again" after its cure (320, 1047). Mystor's system shows the same event as `Agathon: Invoke Relapse -> You` (`2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.txt`:97, the relapse at :147). No trigger of ours reads it (no match in `src_new`). Live check 483 |
| `Horror overcomes you as you realise that the curse of <aff> has manifested upon you once again.` | 320, 1047 | known (Mystor page, row 260) | The relapse firing, paralysis and weariness |
| `You feel a sharp pain in your torso, followed by a warm sensation in your veins.` then `The protective covering coating your skin sloughs off.` | 1066-1068 | NEW | Slickness landed with it, and the doll ended at 1070. Which ability: UNVERIFIED. `.claude/classes/shaman.md` says slickness comes only by COAGULATION |
| `A surge of power runs from your weapon into your arm, driving out weakness.` | 502, 885, 1129 | NEW | A passive cure on the logger: impatience (503), a broken leg (886), voyria (1130). Its source (an Infernal skill or an artefact) is not named: UNVERIFIED |
| `Amranu's eyes flutter and close as he begins to rock back and forth, chanting ominously under his breath.` | 1327 | NEW | The start of TZANTZA, one row before the kill line |

## 4. The advice, checked against the log

A top player's advice to the logger (via the maintainer, 2026-12-17), paraphrased: he died because he used the tree far
too early, for weariness alone; he should hold it until impatience, anorexia, slickness and asthma stand, then touch it,
and FITNESS if the tree takes weariness, which breaks this lock every time; and instead of the second restoration he
should have applied mending, so that the Shaman spends a jinx on impatience and anorexia, and then applied epidermal.

| Claim | Verdict | Rows |
|---|---|---|
| He died because the tree went too early | **CONFIRMED** for this fight | tree 3 at 1014; the lock 1029-1080; tree down until 1260, then paralysis |
| The tree went on weariness alone | **PARTLY.** Weariness was the only lock piece up, but rib and wrist fractures were in the pool too, and the weariness had been armed for relapse (1004) and came back at 1047 | 999-1016, 1047, 850 |
| Hold the tree until the four pieces stand, then tree | **PARTLY.** In this log the window was there (1032-1078 with no paralysis). As a rule it fails whenever paralysis stands when the lock forms: paralysis shuts the tree, and this Shaman landed paralysis 9 times (the `A prickly stinging` rows). The model (section 5) finds the hold worse on average | 993, 1079 |
| FITNESS if the tree takes weariness gets out of the lock every time | **WRONG as "every time".** FITNESS takes asthma only and is shut by weariness (paralysis does not stop it). The chain needs the tree to take the weariness first, and paralysis shuts the tree; a tree that takes a fracture opens nothing | `kb/afflictions/class-cures.md` (FITNESS row) |
| The second restoration should have been a mending | **PARTLY.** Restoration 2 held the salve from 1021 to 1088, across the anorexia (1032) until slickness shut the salve (1067), so epidermal could not take the anorexia (CONFIRMED). That the Shaman picks his jinx from the salve he sees is not in the log (UNVERIFIED): he jinxed impatience and anorexia at 1029 after the restoration, not after a mending | 1021, 1032, 1067, 1088 |

## 5. Is "hold the tree for the lock" better? (MODEL)

`tools/sim/shaman/shaman_sim.py --victim-tree` (2026-12-17): the REAL Shaman offense (`shaman/028`) against the shared
victim of the Apostate sim, whose tree is server-side curing's `CURING TREE ON` ("now"), or held until 2, 3 or 4 of
asthma, slickness, anorexia and impatience stand (near, near3, all4; all4 is the advice), or for the soft lock
(asthma, anorexia, slickness: `tools/sim/victim.lua`'s hold). 100 seeds x 3 sets x 10 victims. Kill% of the victim,
the mean over the victims (lower is better for the victim). **MODEL, UNCHECKED:**

| Shaman route | now | near | near3 | all4 | softlock |
|---|---|---|---|---|---|
| adaptive | 50 | 49 | 69 | 68 | 68 |
| lock | 12 | 10 | 3 | 2 | 2 |
| tzantza | 46 | 46 | 58 | 58 | 58 |

Command: `C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py --fork adaptive --fork lock --fork tzantza
--victim-tree now --victim-tree near --victim-tree near3 --victim-tree all4 --victim-tree softlock --seeds 100`.

- **Holding for three or four pieces makes the victim die more** against the adaptive and tzantza routes, and sooner
  (Monk: median kill 76 s now, 54 s with all4). The held tree rarely goes at all: when the lock pieces stand,
  paralysis usually stands too, and the tree is shut. The early tree also takes pressure off: the mental afflictions
  TZANTZA counts.
- **Only our `lock` route dies less against a held tree**, because it will not finish while the target's tree is up
  (`shaman/028_Shaman_Offense.lua`:380: "the target's tree is up: they would tree it off"). That is our offense's own
  rule, not the game's.
- **Two pieces (near) is the same as now** within a point or two.
- The forward sim agrees on the soft-lock hold against a Serpent: worse in 44 of 91 comparisons, better in none
  (`kb/sim/forward.md`, "Tree held for a softlock").
- What the model does not hold: Amranu's order (impatience and anorexia first, paralysis last, 1029-1080), a player who
  times the tree by hand, and the relapse line (holding the tree when only a relapse-armed affliction stands changed
  nothing in the model: that board never came up).

**Ruling (2026-12-17): COPY nothing, AVOID the general hold.** The advice is right about this death and wrong as a rule.
Our tree stays as it is: see `.claude/projects/curing/README.md`, "The tree tattoo: when we touch it". What would change
it: our own fights against a Shaman where the tree was spent and the lock formed within its 14 s with paralysis off
(the method is in `kb/curing/server-side-curing.md`, "What `CURING TREE ON` touches the tree for"), or a Shaman model that lands paralysis last.

## 6. Lessons for our package

1. **Our tree is server-side curing's, and it does what the logger's did.** In PvP our package never sends
   `curing tree` (no match in `src_new` outside `mnemosyne/`), so `CURING TREE ON` touches the tree on any one
   affliction while its normal cure is unavailable. The model says that is the better default (section 5). Kept.
2. **FITNESS after the tree takes weariness is already ours.** `ataxia_lockBreak` (`can(x)/003_Lock_breakers.lua`:223)
   runs on every prompt (`010_Prompt_Running.lua`:68) and sends FITNESS once asthma and one more lock piece stand
   (`ataxia_needPreLockCure`, `003`:73) and weariness is gone.
3. **The relapse line is read and recorded (2026-12-18), and changes no cure.** A cure of the armed affliction is lost a few
   seconds later. Why there is no hold: `.claude/projects/curing/README.md`, "The Syvis RELAPSE line" (live check 483).
4. **A 4 s restoration shuts the salve for the epidermal.** Whether our server-side curing should choose mending over a
   second restoration while a Shaman's jinx is charged is open (`kb/CONFLICTS.md` #116).
