# Alchemist

## Metadata
- **Type**: Base Class
- **Combat Style**: Affliction | Damage | Bleed
- **Difficulty**: Hard
- **Lock Affliction**: Stupidity (disrupts their ether-based cures)

## Skills
```
Alchemy: Humour manipulation and transmutation
Physiology: Knowledge of the body for afflictions
Formulation: Default alchemical field abilities
  -OR-
Sublimation: Alternative field using Hashan's Wellspring
```

## Specializations
```yaml
Formulation:
  description: "Default alchemical field"
  style: "Traditional ether manipulation"
  unlock: "Default for all alchemists"

Sublimation:
  description: "Hashan Wellspring variant"
  style: "Wellspring-powered abilities"
  unlock: "Alternative specialization"
  halophilic: "Since 2026-10-23 (Sublimation 37): reagent cost x3; clears vines in one toss with no Druid in the area, two with one. We have no halophilic code"
```

## Core Combat Mechanics
```yaml
humours:
  sanguine:
    temper_effect: "Faster paralysis wrack"
    inundate_effect: "Massive bleeding"
    max_tempers: 8

  choleric:
    temper_effect: "At 3 tempers, chance to block focus and tree"
    inundate_effect: "Direct damage (scales with tempers)"
    max_tempers: 8

  melancholic:
    temper_effect: "Lowers the efficacy of irid moss and potash, and 'increasingly suppresses natural mana regeneration' (AFFLICTION SHOW, re-captured 2026-10-23). The announcement gives the steps: mana regen level 2 at 2 stacks, level 1 at 4, none at 6 (Physiology 229)"
    inundate_effect: "Mana damage"
    max_tempers: 8

  phlegmatic:
    temper_effect: "Setup for affliction delivery"
    inundate_effect: "Afflictions based on temper count"
    # ABADMIN 40: "more afflictions are delivered simultaneously at 2, 4, 6, and 8 tempers" (the step of each is read from
    # the Sublimation sentence: live check 422). Until wave B3 this said lethargy from 1 temper.
    affliction_tiers:
      2-3: [lethargy]
      4-5: [lethargy, anorexia]
      6-7: [lethargy, anorexia, slickness]
      8: [lethargy, anorexia, slickness, weariness]
    sublimation: "lethargy at 2, anorexia at 6, slickness at 8 (ABADMIN 40); no weariness"

basic_combo: "TEMPER <humour> or INUNDATE <humour> + WRACK <affliction> or TRUEWRACK <aff1> <aff2>"

educe_abilities:
  iron: "Extra damage (use with choleric inundate)"
  tin: "Damage defense"
  salt: "Heal extra affliction (10s cooldown)"
  copper: "Break shield (copper + wrack to break and attack)"
```

## Kill routes (all) (wave B3, 2026-12-17)

The maintainer's rules (`docs/plans/all-classes-adaptive.md`): R1 solo AND group, in a group truelock first, damage second;
R7 every route to a guaranteed kill, the closest each moment; R8 the universal routes from the engine's table. The round
is `class_things/007_Alchemist_Lock.lua` (`alchemistLock`, pure) driven by `class_things/006_Alchemist_Group.lua`
(`alchemistGroup.dispatch`), on `sr` (group: the roster) and, since wave B3, on `zz` (solo: no allies to the engine).

**Facts the routes stand on** (ABADMIN records in `kb/raw/abadmin/`; SOURCE unless said):
- WRACK (28): one affliction from one humour's pool (choleric nausea, sensitivity, slickness; melancholic stupidity,
  anorexia, impatience; phlegmatic clumsiness, weariness, asthma; sanguine haemophilia, recklessness, paralysis), 2.00 s of
  balance; an UNTEMPERED humour costs "a balance penalty" (size unknown: live check 425; classlead #272).
- TRUEWRACK (38): "Wrack two humours simultaneously", 2.80 s; paralysis only after two sanguine tempers. **Our round
  takes the two afflictions from two humours** (the record's words, our wrack line "wracking his melancholic and
  phlegmatic humours" (trigger 445, Elmer's log), and every pair of the guide's routes below). CONFLICT: trigger 445 also
  has the pattern "... as you wrack \w+ \w+ humour twice", so a one-humour TRUEWRACK may be allowed; then our rule only
  delays a piece (impatience and anorexia go in two rounds). Live check 421. The `sr` before wave B3 sent same-humour
  pairs (`sensitivity slickness`).
- INUNDATE (40): drains one humour on HUMOUR balance (1.70 s), not balance, so it rides beside the wrack. Phlegmatic:
  lethargy 2, anorexia 4, slickness 6, weariness 8 tempers (Sublimation: lethargy 2, anorexia 6, slickness 8).
- REAVE (43): instant death if at least ONE humour is tempered (the wiki says two; the record wins; the record asks
  nothing else), about 10 s with one tempered humour, 2 s less for each more, at least 4 s; 12.00 s of humour balance;
  "you can perform no other actions". OUR condition is stricter: we send it only on OUR truelock (the engine's level,
  with the target's class blocker), so against a class whose blocker we cannot give (confusion, voyria: no wrack gives
  either) there is no REAVE: the lock never reads "truelock" (the review, L4). It goes only after our humour balance line
  ("You may manipulate another's humours once more.", trigger 451) came since our last temper or inundate (13 s
  backstop); while it waits, the round sends no humour action.
- AURIFY (23): health AND mana at or below 60%.

| # | Route | Kill condition | Pieces and counters | Status |
|---|---|---|---|---|
| 1 | **Truelock, then REAVE** | truelock (impatience, paralysis, asthma, slickness, anorexia, and the target's class blocker), anorexia held (no ginger), a humour tempered | TRUEWRACK pairs from the engine (impatience first), sanguine to 2 for paralysis, INUNDATE phlegmatic at 8 (anorexia, slickness, weariness at once) | BUILT, `sr` and `zz` (wave B3). REAVE's lines and interruptions: live check 423. On us (OURS, 2026-12-17, Arcturus): the line "A sudden nausea and lightheadedness takes hold of your body ..." to the death line took 3.58 s with all four humours tempered (the record's 4 s minimum) |
| 2 | **AURIFY** | health and mana both at or below 60% (a reading at most 8 s old) | EVALUATE (mana), ASSESS or a party call (health) | BUILT (006, since 2026-12-08), before every other route. The fork "push the half that is above 60%" (melancholic inundate for mana) is NOT built: no number exists for an inundate's health or mana loss |
| 3 | Bleed out (sanguine inundate; CORRUPT swaps the bleed to mana) | the bleed outruns clotting and mana | sanguine to 8, INUNDATE sanguine; HOMUNCULUS CORRUPT (41) | NOT BUILT: no number for the bleed; CORRUPT needs the homunculus (below) |
| 4 | Choleric damage | health to 0 | choleric to 3, INUNDATE choleric (health loss grows with the tempers; halved for Sublimation, 2780) | the damage round of 006, used when the engine says damage (no piece left, or the truelock unreachable) |
| 5 | Universal: darkshade (about 60 s outdoors by day, 22 s with a lightwall, on a ginseng stack, `kb/afflictions/locks.md`) | darkshade held outdoors | buffer pieces we give: haemophilia and nausea (WRACK), lethargy (INUNDATE phlegmatic); the key: none | NOT OFFERED: no Alchemist record gives darkshade, and no class throws a handaxe yet (live check 297, `spec.handaxe` false). The spec lists the two wrack buffers (`universal`) |
| 6 | Universal: voyria | the sip held | none | NOT OFFERED: no Alchemist record gives voyria; a handaxe gap (R4), and the engine never picks it until a sip blocker is known |
| 7 | HOMUNCULUS SHRIEK in the lock (the guide's routes) | focus knocked at the inundate | 12 s homunculus balance, 500 mana (39) | NOT BUILT: we do not track that our homunculus is in the room, and DISLOYALTY turns it on us (#257) |

The R4 gap: every truelock piece and weariness is a WRACK (record 28), so the Alchemist needs no weapon venom for a lock.
`kb/classes/venom-gaps.md` has no Alchemist row: `tools/kb_venom_gaps.py` maps class script folders, and Alchemist's code is
in `class_things/` (shared with Depthswalker). Open.

**The choice each press (R7).** Each route's kill condition is checked in order: AURIFY when its reading allows (met now),
REAVE when the truelock holds (met now), else the truelock (the engine's picks; its progress is the missing pieces), else
the damage round. No numeric "kill factor" compares the lock with choleric damage: no number exists for an inundate's
damage (the INUNDATE line is not captured), so the damage route is taken only when the lock cannot progress.

**The simulation** (MODEL, UNCHECKED; `C:/Python314/python -B tools/sim/group/group_sim.py --seeds 100 --ours Alchemist
--group solo --group aff1 --group aff2 --group mixed2 --group dmg2 --group mixed4 --group dmg4 --policy fixed --policy
engine --policy group`). The seat runs the SHIPPED `alchemistLock.round` (`tools/sim/group/group.lua`, "THE ALCHEMIST SEAT")
on its own humour counts; FIXED is the `sr` before wave B3. Model limits: tempers never fall (no ginger, no faster fade out
of the room, #62), REAVE is not modelled (every seat kills `truelock_kill` 6 s after the lock), a same-humour pair lands
whole (an upper bound for FIXED), no wrack penalty. Truelock share and median s:

| Group | FIXED (before B3) | ENGINE (B3) |
|---|---|---|
| solo (no ally) | 0% | 58% 54.2 s |
| aff1 (Serpent) | 80% 10.7 s | 80% 7.0 s |
| aff2 (Apostate, Shaman) | 80% 5.1 s | 80% 3.9 s |
| mixed2 (Infernal, Psion) | 0% | 80% 7.0 s |
| dmg2 (Blademaster, Monk) | 79% 7.4 s | 80% 5.7 s |
| mixed4 | 80% 6.5 s | 80% 3.5 s |
| dmg4 | 80% 3.4 s | 80% 3.2 s |

(80% is the ceiling: the priest's voyria blocker is given by no seat.) GROUP equals ENGINE in every cell. The fork INUNDATE
phlegmatic (`alchemistLock.config.phlegmaticAt`, `--alch-phlegm N`): solo 0% at 99 (never), 16% at 2 or 4, 26% at 6,
58% at 8; every group cell the same at each value. So 8 ships.

**Tests** (`src_new/tests/test_alchemist_wave_b3.lua`, 26; each rule reverted once and seen to fail): the lock round, the
sanguine gate, the two-humour pair (lock and damage round), phlegmatic at 8, Sublimation's steps, copper and the wrack
only into a shield, no engine, REAVE alone and its bounded hold, REAVE waits for the humour balance line (no humour action
meanwhile), a refused REAVE and the target's death end the hold, REAVE by alias with one hold line, no REAVE without a
tempered humour or into a shield, REAVE's seconds, one alias and its run-line charge, a held key charges nothing, the
alias length fallback, an INUNDATE inside the alias, the slowed round (and an INUNDATE or TRUEWRACK it did not run is not
read), a refused INUNDATE charges none of its pieces, the queue limit, trigger 447's field, `zz`, CLASS_GIVES.

**An Alchemist ally and CLASS_GIVES** (the review, L1; MODEL, UNCHECKED; `C:/Python314/python -B tools/sim/group/group_sim.py
--seeds 100 --ours Magi --ours Bard --group alch1 --policy engine --policy group`, with and without `--class-row
Alchemist=paralysis,asthma,slickness,anorexia`). Since wave B3 the row names impatience and weariness, so with an
Alchemist ally the engine of another class finds a giver for impatience and stays on the lock (`G.UNREACHABLE_DAMAGE`
no longer switches it to damage). GROUP policy (the live path), truelock share and median s | kill share and median s:

| Ours, one Alchemist ally | Old row (no impatience) | New row |
|---|---|---|
| Magi | 0% | 100% 22.6 s | 57% 25.9 s | 100% 56.9 s |
| Bard | 0% | 100% 22.8 s | 80% 8.4 s | 100% 18.5 s |

The kill times are set by the MODEL numbers `truelock_kill` and `damage_hit`. The ally model lands the row's pieces in its
order, two each 2.80 s, with no sanguine gate: a real Alchemist ally gives impatience only when his round wracks it (ours
does since wave B3; the old `sr` never did). The PM rules on the row.

**The game's queue limit** (common brief rule 2; HELP 4.6.1: ten queued commands across all queues). Alias delivery: one
entry a round. Raw delivery (or a round too long for an alias): the prefix's raw commands (combatQueue: g body, g gold,
stand, parry, a chase step: at most five, counted as if the game's auto-queue held each) plus the parts (EVALUATE, the
humour action, the wrack: three; a shield round copper and the wrack: two; AURIFY or REAVE: one). Above 7 the rider
EVALUATE goes (`alchemistGroup.MAX_ENTRIES`), so the worst case is 5 + 2 = 7. EVALUATE is the first part, before the
spenders.

## Coming classleads (2026-12-17; rows in `kb/classleads/round-2026-12.md`)

| # | What changes | Our planned change (do not build before it is live) |
|---|---|---|
| 467 | INUNDATE can name two humours, up to 8 stacks between them (Formulation) | Capture the two-humour line, then offer `inundate <t> choleric melancholic` in the AURIFY fork (route 2) when health and mana are both above 60%; the lock round's phlegmatic inundate stays one humour |
| 272 | WRACK may lose its untempered-humour penalty; a wrack with no affliction named is looked at | Read the new AB WRACK. If the penalty goes, the lock round's humour action needs no temper for a wrack's speed: phlegmatic stays for its inundate, sanguine for paralysis. The basher's 2.00 s (basher/002) changes only if the text says so |
| 497 | (Submitted, a player) TEMPER into a shield knocks balance before the copper | BUILT now, the report's own workaround (the PM's ruling): copper and the wrack, no TEMPER into a shield (live check 424). If the game makes TEMPER fail without the balance loss, or 424 shows copper-then-temper works, the humour action can come back |
| 466 | (maybe) change humours from one type to another | Watch: a conversion would let the lock round turn choleric or melancholic tempers into phlegmatic for the inundate |
| 398, 415, 70, 86, 188, 230, 371 | formulation phial, POTENTIATE, Sublimation hunting, a vitrification formulation, PHLOGISTICATION rework, homunculus attack mode | No code of ours sends these (the rows' verdicts) |
| 62 (rejected), 257 (by design) | tempers fade twice as fast out of the room; disloyalty turns the homunculus | Route 1's tempers assume we stay in the room; our curing already smokes disloyalty off first (`Algedonic.loyalFirst`) |

## Kill Routes (the guide's, before wave B3; read with the facts above)

### Primary Kill: Truelock via Phlegmatic Humour
```yaml
type: affliction
summary: Temper phlegmatic humour to deliver multiple lock afflictions on inundate

method_4_tempers:
  description: "Fastest lock, vulnerable to fitness and tree"
  steps:
    1: "Temper sanguine once (keep at least 1 temper)"
    2: "Temper phlegmatic while wracking paralysis"
    3: "At 4 tempers: INUNDATE PHLEGMATIC + HOMUNCULUS SHRIEK + TRUEWRACK SLICKNESS ASTHMA"
    4: "Followup: TRUEWRACK WEARINESS IMPATIENCE"
    5: "Followup: WRACK PARALYSIS"
  notes: |
    Inundate delivers anorexia + lethargy.
    Homunculus shriek temporarily prevents focus.
    25% chance tree cures lethargy (lock can still work).
    Vulnerable to fitness before impatience applied.

method_6_tempers:
  description: "More secure, stops fitness"
  steps:
    1: "Temper sanguine once"
    2: "Temper phlegmatic to 6 while wracking paralysis"
    3: "INUNDATE PHLEGMATIC + HOMUNCULUS SHRIEK + TRUEWRACK WEARINESS ASTHMA"
    4: "Followup: TRUEWRACK RECKLESSNESS IMPATIENCE (for dragon) or WRACK IMPATIENCE"
    5: "Followup: WRACK PARALYSIS"
  alternative: |
    If sanguine also at 3 tempers:
    INUNDATE PHLEGMATIC + SHRIEK + TRUEWRACK PARALYSIS ASTHMA
    Then TRUEWRACK WEARINESS IMPATIENCE

method_8_tempers:
  description: "Most secure lock"
  steps:
    1: "Temper sanguine to 3"
    2: "Temper phlegmatic to 8 while wracking paralysis"
    3: "INUNDATE PHLEGMATIC + HOMUNCULUS SHRIEK + TRUEWRACK RECKLESSNESS ASTHMA"
    4: "Followup: WRACK IMPATIENCE"
    5: "Followup: WRACK PARALYSIS"
  notes: |
    Inundate gives weariness at 8 tempers.
    With 3 sanguine tempers, can truewrack paralysis + asthma together.
    If target shields, EDUCE COPPER + WRACK IMPATIENCE to complete lock.
```

### Alternative Kill: Truelock via Sanguine Truewrack
```yaml
type: affliction
summary: Use 3 sanguine tempers for paralysis truewrack combos

steps:
  1: "Temper sanguine to 3 with paralysis wrack"
  2: "TRUEWRACK PARALYSIS ASTHMA"
  3: "(Target eats magnesium, then aurum)"
  4: "TRUEWRACK PARALYSIS ASTHMA"
  5: "(Target eats magnesium)"
  6: "HOMUNCULUS SHRIEK + TRUEWRACK SLICKNESS ANOREXIA"
  7: "TRUEWRACK IMPATIENCE WEARINESS"
  8: "WRACK PARALYSIS"

vulnerabilities:
  - "Tree tattoo"
  - "Fitness after slickness/anorexia before impatience/weariness"
```

### Alternative Kill: Bleeding Out (Sanguine Inundate)
```yaml
type: damage
summary: Temper and inundate sanguine repeatedly for massive bleeding

steps:
  1: "Temper sanguine while wracking paralysis"
  2: "At 8 tempers, INUNDATE SANGUINE"
  3: "Temper sanguine again to 8"
  4: "INUNDATE SANGUINE again"
  5: "Repeat until target dies from bleeding"

notes: |
  Many targets die to first 8-temper inundate.
  Clotting drains willpower significantly.
  Can inundate at fewer tempers to deplete willpower over time.

homunculus_corruption:
  description: "Advanced bleed strategy"
  effect: "Target bleeds mana and clots with health"
  strategy: |
    Corrupt target's humours early.
    Inundate sanguine - they may clot all health and die.
    Or they won't clot to save health, mana bleed builds up.
    When corruption fades, massive health bleed kills them.
```

### Alternative Kill: Damage Out (Choleric Inundate)
```yaml
type: damage
summary: Temper choleric for direct damage on inundate

steps:
  1: "Temper sanguine once"
  2: "Temper choleric while wracking paralysis"
  3: "Apply sensitivity via truewrack"
  4: "INUNDATE CHOLERIC + EDUCE IRON for maximum damage"
  5: "Repeat until target dies"

notes: "Choleric damage scales with number of tempers"
```

### Alternative Kill: Aurify
```yaml
type: execute
summary: Kill target when health AND mana below 60%

methods:
  sanguine_bleed:
    description: "Bleed health, clotting drains mana"
    steps:
      1: "Inundate sanguine for bleeding"
      2: "Target clots (loses mana)"
      3: "AURIFY when both below 60%"

  choleric_melancholic:
    description: "Damage health and mana directly"
    steps:
      1: "Temper both choleric and melancholic"
      2: "Inundate choleric (health damage)"
      3: "Inundate melancholic (mana damage)"
      4: "AURIFY when both below 60%"

  sanguine_choleric:
    description: "Bleed then damage"
    steps:
      1: "Temper sanguine and choleric"
      2: "Inundate sanguine (bleeding)"
      3: "Inundate choleric (damage)"
      4: "AURIFY (clotting drained mana)"
```

## Group round (`sr`, 2026-12-08) and solo round (`zz`, wave B3)

`class_things/006_Alchemist_Group.lua`, `alchemistGroup.dispatch(mode)`, called by the group key `sr`
(`aliases/.../154_Group_(All_Classes).lua`, mode "group") and since wave B3 by `zz` (`152_First_Attack_(All_Classes).lua`,
mode "solo": the engine gets an empty roster, so its pick is the solo order). The lock round is
`class_things/007_Alchemist_Lock.lua`. Tests: `src_new/tests/test_alchemist_group.lua` (the damage round, raw delivery),
`src_new/tests/test_alchemist_wave_b3.lua` (the lock round, REAVE, one alias, the charge).

**Wave B3 (2026-12-17): truelock first.** Until then this was a damage round only ("Why a damage round", below). The
maintainer's R1 (2026-12-17) puts the truelock first in a group, so the round now asks the group truelock engine
(`ataxia/012`, `.claude/projects/group-lock/README.md`) for the pieces: `alchemistLock.spec` lists every affliction a wrack
gives (the five pieces, and weariness, stupidity, recklessness, haemophilia as class blockers), paralysis with a `needs`
of two sanguine tempers; `alchemistLock.round` takes the first pick and the first later pick of ANOTHER humour for the
TRUEWRACK, and a humour action (INUNDATE phlegmatic at 8 when it gives a missing piece, whose pieces then leave the wrack
through `view.exclude`; else sanguine to 2 while paralysis is missing; else phlegmatic, sanguine, melancholic, choleric up
to 8). REAVE goes alone when the truelock holds and our humour balance is back (route 1 above); later presses hold, said
once a hold, for at most 3 s when it did not run, or its channel and 1 s when its run line came; a refusal (trigger 450)
or the target's death (401) ends the hold at once. The damage round below runs when the engine says damage (no piece
left, or no giver known for a missing piece with allies present: `G.UNREACHABLE_DAMAGE`) or is not loaded.
- **One queue entry (build rule 2).** Alchemist is in `ROUND_DEFAULT_ALIAS` (`ataxia/003`): the round goes as one line
  `queue addclearfull free <combatQueue's prefix>;<parts>`, and the round shim makes it one server alias (`lvfree`). Raw
  delivery (`aconfig rounds raw`, the basher on) or a round longer than an alias takes (`ataxia_roundMaxText`): the old
  layout, one queue entry a part. A slowed round sends the wrack (`ROUND_SLOW_SKIP` skips `evaluate` and `temper`).
- **The charge (build rule 1).** The pieces are charged on the game's RUN line of the round (`alchemistGroup.groupRan`,
  from `clean-up/001`; the alias name read as its text), never on the press; a round replaced before it ran charges none.
- **Copper and the wrack only into a shield** (the PM's ruling on the review, M3: classlead #497's own workaround, until
  live check 424 proves an order). No humour action goes into a shield. Before that ruling the copper went first and the
  humour action after it. The report (#497): a TEMPER into a shield knocks our balance before the copper. This holds for
  the damage round too.
- **Two humours.** The damage round's TRUEWRACK also takes its second affliction from another humour (it sent
  `sensitivity slickness`, both choleric).
- **queue_Scan reads the chain.** The run line of the alias is read as its text, so the INUNDATE can be any command of it
  (`misc_scripts/001`; it was matched only at the start of the line).

**Why a damage round (2026-12-08, now the fallback).** Our recorded group deaths were burst damage, and no lock kill is in our group logs
(`kb/mechanics/foundations.md`, "Limits"). Tempers also fade twice as fast when the Alchemist leaves the room
(`kb/classleads/class-notes.md`, Alchemist, #62), so a slow temper ramp does not suit a group target.

**What one press sends.** It holds, with a decision-log reason, unless the class is Alchemist, a target is set and
in the room, balance and equilibrium are both 1, the rebound hold is not holding, and no REAVE of ours runs. Then `combatQueue()` runs
BEFORE the decision: on Deliverance it calls the party off, sends `cq all` and `nt`, and the round holds (no round at
the old target). With raw delivery its raw commands (`stand`, the body and gold, parry, a chase step) go as their own send, then one
`free` queue in this order: the first entry with `queue addclearfull free`, each next one with `queue add free`, each
its own send (Mudlet splits `;`). So every queue line starts with `queue`, which the prone-shield filter
(`ataxia/003`) and the shield stamp reset (`misc_scripts/031`) read. With alias delivery (the default since wave B3) it is one line.

| Case | The queue, in order |
|---|---|
| Health AND mana of this target at or below 60% (a reading younger than 8 s), no shield, and no AURIFY sent on this reading yet | `aurify <t>` alone |
| Truelocked, anorexia held, a humour tempered, no shield (wave B3) | `reave <t>` alone |
| A lock round (wave B3) | [`evaluate <t>`], the lock's humour action, the engine's wrack; shielded: `educe copper <t>`, the engine's wrack (no evaluate, no humour action) |
| The engine says damage, and the target is shielded | `educe copper <t>`, the wrack |
| The engine says damage | [`evaluate <t>`], humour action, the wrack |

- **Humour action (the damage round):** `inundate <t> choleric` at 3 or more choleric tempers; else `temper <t> sanguine` while sanguine
  is under 2; else `temper <t> choleric`. Sanguine first, because TRUEWRACK can give paralysis only after two
  sanguine tempers (ABADMIN 38). Choleric inundate is health loss that grows with the tempers (ABADMIN 40); a
  Sublimation Alchemist does half (Residual, ABADMIN 2780). Config: `alchemistGroup.config.inundateHumour`,
  `inundateAt`, `sanguineMin`. The config table lasts one session: it is not saved, and a start of Mudlet puts the
  defaults back.
- **The wrack (the damage round):** `truewrack <t> a b`, the first of `wrackOrder` (paralysis, asthma, sensitivity, slickness,
  anorexia, clumsiness) that the target lacks (`haveAff`, which also holds what the party calls), and the next one of
  another humour (wave B3). Paralysis only at 2 sanguine tempers. One: `wrack <t> a`. None lacking: the first two again.
- **EVALUATE** (health and mana for AURIFY) goes first when no reading of this target is younger than 6 s and none
  was sent in the last 6 s; never in a shield round. The health may also come from our ASSESS or a party call
  (`ataxiaTemp.lastAssess*`); the mana comes only from EVALUATE.
- **Order and resources (all BASE; ours = BASE x `ataxia_eqFactor`).** TEMPER and INUNDATE: 1.70 s of humour
  balance, they spend neither balance nor equilibrium (ABADMIN 24, 40), so the next entry fires at once. EDUCE
  COPPER: 2.30 s of equilibrium (ABADMIN 7). TRUEWRACK: 2.80 s of balance (ABADMIN 38); WRACK 2.00 s (ABADMIN 28).
  AURIFY: 4.00 s of equilibrium (ABADMIN 23). In a shield round the truewrack entry waits in the `free` queue for
  equilibrium to come back after the copper (about 1.96 s of ours). Humour balance is back before balance, so the
  humour action never waits.

**The humour tracker.** `tAffs.<humour>` from the game's lines, the target's only: `ataxiaTemp.alchGroup.who` names
whose they are (a target switch reads 0 until its first temper), and a TEMPER, INUNDATE or "all at normal levels" of
another person changes nothing:

| Line | Trigger | Effect | Source |
|---|---|---|---|
| `You redirect Bob's internal fluids, tempering his sanguine humour.` | 454 | +1, and the name | Elmer's log (another player), 41 times |
| `You send ripples throughout Bob's body, wracking his melancholic and phlegmatic humours.` | 445 | the two queued afflictions | Elmer's log |
| `Bob has not had their sanguine fluid levels sufficiently elevated to permit for wracking of that affliction.` | 448 | sanguine 0 | Elmer's log |
| `Bob eats a ginger root.` / `an antimony flake.` | herbs/014 | the highest humour -1 | Elmer's log (antimony) |
| `Looking over Bob, you see that:`, `His health is at N out of M.`, `His mana is at N out of M.`, `His humours are all at normal levels.` | 449 (new) | the reading; normal = every humour 0 | Elmer's log (his client adds a percent to the health and mana lines) |
| `You inundate Bob's choleric humour...` | 447 | the humour 0 (after the phlegmatic afflictions) | **UNVERIFIED** (no capture). The queue's run line `Running queued free command: INUNDATE ...` (queue_Scan) marks it PENDING: the round reads that humour as 0, but `tAffs` keeps the count for 447. With no 447 line and no refusal, the count is cleared once 1 s has passed (a lazy settle: at the next press, count read or ginger of the target), and the decision log calls it a GUESS. 447 and 448 act only on our target's name |
| `You are unable to manipulate another's humours at this time.` | 450 (new) | a pending INUNDATE keeps its count | Elmer's log :270, after a TEMPER; for an INUNDATE **UNVERIFIED** |

Not modelled: the fading of tempers (no attacker-side line captured; the victim sees "Your choleric humour drains
back to normal levels."). A stale count costs one humour action (a refused inundate) or one refused truewrack (448
resets sanguine). Until 2026-12-08 triggers 449-453 ("Get Humour Levels") read EVALUATE under a parent that was
switched off, so they never ran; they are deleted.

Elmer's log (`kb/raw/logs/2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt`) also shows: "You may
manipulate another's humours once more." (humour balance back), "You are unable to manipulate another's humours at
this time." (refused off humour balance), and EVALUATE on its own recovery: "You have not recovered enough to study
the physiological composition of your subjects." / "You may study the physiological composition of your subjects
once again.", with no "Equilibrium used" row, although ABADMIN 30 says 1.00 s of equilibrium. Captured behaviour
outranks AB, but it is another player's seat: a live check.

**Not in the round** (by choice): HOMUNCULUS SHRIEK and CORRUPT (12 s homunculus balance; disloyalty takes the
homunculus), the formulation or sublimation burst, the bleed route. (REAVE and the PHLEGMATIC inundate are in the lock
round since wave B3.)

## Offensive Abilities
```yaml
# Core Alchemy
temper:
  skill: Alchemy
  balance: humour  # 1.70 s of humour balance, BASE (ABADMIN 24); spends neither balance nor equilibrium
  effect: "Add temper to a humour (max 8)"
  syntax: "TEMPER <humour>"
  notes: "Can combo with wrack"

inundate:
  skill: Alchemy
  balance: humour  # 1.70 s of humour balance, BASE (ABADMIN 40)
  effect: "Trigger tempered humour effect"
  syntax: "INUNDATE <humour>"
  notes: "Can combo with wrack/truewrack"

wrack:
  skill: Alchemy
  balance: bal
  effect: "Apply single affliction"
  syntax: "WRACK <affliction>"
  notes: "Faster if target's sanguine humour tempered"

truewrack:
  skill: Alchemy
  balance: bal
  effect: "Apply TWO afflictions at once"
  syntax: "TRUEWRACK <affliction1> <affliction2>"
  notes: "Key to fast locking"

# Educe (between temper and wrack)
educe_iron:
  skill: Alchemy
  balance: eq
  effect: "Add extra damage"
  syntax: "EDUCE IRON"
  notes: "Use with choleric inundate or group damage"

educe_copper:
  skill: Alchemy
  balance: eq
  effect: "Strip shield defense"
  syntax: "EDUCE COPPER"
  notes: "Always EDUCE COPPER + WRACK to break and attack"

educe_salt:
  skill: Alchemy
  balance: eq
  effect: "Cure an extra affliction"
  syntax: "EDUCE SALT"
  cost: "200 mana, 3.00s of equilibrium (wiki; no separate cooldown -- the old '10s' was wrong)"
  blocked_by: stupidity

educe_tin:
  skill: Alchemy
  balance: eq
  effect: "Damage reduction"
  syntax: "EDUCE TIN"

# Homunculus
homunculus_shriek:
  skill: Alchemy
  balance: free
  effect: "Temporarily prevents focus"
  syntax: "HOMUNCULUS SHRIEK <target>"
  notes: "Critical for securing locks"

homunculus_corruption:
  skill: Alchemy
  balance: eq
  effect: "Target bleeds mana, clots with health"
  syntax: "HOMUNCULUS CORRUPT <target>"
  notes: "Advanced bleed strategy"

# Execute
aurify:
  skill: Alchemy
  balance: eq
  effect: "Instant kill when target HP and MP both below 60%"
  syntax: "AURIFY <target>"
```

## Defensive Abilities
```yaml
educe_tin:
  skill: Alchemy
  effect: "Damage reduction"
  syntax: "EDUCE TIN"

educe_salt:
  skill: Alchemy
  effect: "Cure extra affliction"
  syntax: "EDUCE SALT"
  cost: "200 mana, 3.00s of equilibrium (wiki; no separate cooldown -- the old '10s' was wrong)"
  blocked_by: stupidity

robes:
  skill: Alchemy (ABADMIN 3)
  effect: "Up to four symbols, each blocks one damage type"
  syntax: "ROBES SUMMON / ROBES IMBUE WITH <up to four symbols>"
  cost: equilibrium
  symbols: "lead blunt, iron cutting, salt magic, tin psychic, copper electric, sulphur asphyxiation, silver cold, gold fire, mercury poison"
  note: "IMBUE WITH wipes the old symbols; a symbol appears at most once"
```

### Robes automation (v4.7.422, `class_things/004_Alchemist_Robes.lua`)

Robes are not a DEF line, so SSC cannot keep them. Like METABOLISE, the system sends them itself:

- **Defup** (`checkSSCErrors`, the Alchemist branch) and **login** (17 s timer) call `ataxia_robesSummon`.
  It sends `queue add eq robes summon` once per session, then `queue add eq robes imbue with <four>`
  when that set is not already on.
- **Which four** (`aconfig robes auto`, the default): the damage types that cost us the most, from
  `bashStats.incomingByType` (the "Health lost: N (physical blunt)." line). The ranking is used after
  5 typed hits; until then, and to fill empty places, the set is **lead iron gold mercury**. "raw" and
  "unblockable" have no symbol and are skipped. A fresh Mnemosyne run resets `bashStats`, so in the
  tower the ranking is this run's.
- **In the tower** (`ataxiaBasher.inMnemosyne`) every typed hit calls `ataxia_robesCheck`. When the
  top four change, it re-imbues, at most once per 120 s, because each imbue costs one equilibrium.
  Outside the tower it never re-imbues by itself.
- `aconfig robes` shows the mode, the next set and the set last imbued. `aconfig robes lead iron gold
  mercury` fixes a set, `auto` restores the ranking, `off` stops it, `now` imbues now, `summon`
  summons a new set and imbues it.
- Unconfirmed: the game's lines for summon and imbue are not captured yet, so the "set on now" value
  is what we sent, not what the game confirmed.

## Passive Cures
```yaml
# Alchemist has active cures through educe salt
# Blocked by stupidity for some effects
```

## Limb Strategy
```yaml
enabled: false
notes: "Alchemist is humour/affliction-based, not limb-based"
```

## Bashing (PvE)
```yaml
attack_command: "EDUCE IRON <target>"   # ataxiaBasher_alchemistBashing, basher/002_Class_Bashing.lua
lead_in: "WIELD SHIELD"                 # every attack (v4.7.422); educe needs no weapon
shielded_target: "EDUCE COPPER <target>, or the battlerage raze at 17+ rage"
stat: int                               # basher/007_Mob_Damage_DB.lua
wrack: "WRACK <target> <affliction>, 2.00s of BALANCE, 60 mana; vs a denizen it must name an affliction"
```

### Mnemosyne boons (v4.7.424, `ataxiaBasher_alchemistBashing`)

Latched by `M.BOON_FLAGS` (`mnemosyne/004_Parsers.lua`); a boon we do not hold changes nothing.

| Boon | Text | What the rotation does |
|---|---|---|
| Pavonian (`mnemPavonian`) | Wrack does unblockable damage, +25% | `wrack <target> <aff>` rides beside the educe: wrack is balance, educe is equilibrium. Not free: each needs the other's resource up, so the wrack waits out the educe's equilibrium (v4.7.553, `kb/mechanics/balance-and-queueing.md`, "An equilibrium rider is not free"). Not into a shield. Aff from `ataxiaBasher.alchemistWrackAff`, default paralysis (the type does not matter, the damage is unblockable). |
| Purifying Salt (`mnemPurifyingSalt`) | Salt deals magic damage to all denizens in the room | `educe salt` replaces `educe iron` at `ataxiaBasher.alchemistSaltAt` (default 2) or more denizens: 3.00s against 4.00s of equilibrium, and the whole room. Never while stupid (stupidity blocks salt). |
| Rust (`mnemRust`) | Educe iron deals fire damage and afflicts sensitivity | No change: iron stays the attack. |

Not yet confirmed live: the size of wrack's balance penalty against an untempered (denizen) humour.
If it pushes balance past educe iron's 4.00s, the round waits on balance.

### Extispicy on rat kills (v4.7.422, `class_things/005_Alchemist_Extispicy.lua`)

`DISSECT <rat corpse>` (ABADMIN 8, 4.00 s of balance, 100 mana) raises the critical strike chance.
Rats live in the cities. GMCP shows the defence as `extispicy`.

- The kill line "You have slain <x>, retrieving the corpse." puts the corpse in the pack, so no GET.
- After a rat kill (`340_Slain` calls `ataxia_extispicyOnKill`), when the defence is down and mana is
  100 or more, the system sends `ii corpse`, takes the first row whose name holds the word "rat", and
  sends `queue addclear bal dissect <id>`.
- `ataxiaTemp.dissectHold` stops the basher (`ataxiaBasher_tryAttack` and `ataxiaBasher_attack`) from
  the probe until the queued dissect runs. Each attack sends `queue addclearfull`, and a cleared room
  moves on at once; either would lose the dissect. `queue_Scan` releases the hold on the
  "Running queued ... command: DISSECT" line; timers release it after 3 s with no rat corpse, or 8 s
  after the dissect is queued.
- "rat" is matched as a word: "a young rat" and "an old black rat" count, "a ratman" does not.
- `aconfig extispicy on|off`. Rats still have to be in the city's target list (`addmob`, or the
  automatic add on a kill).
- The homunculus ("a diminutive homunculus resembling <name>") is an own-denizen keyword (v4.7.422):
  the basher never targets it, never learns it, and the swarm count skips it.

## Fighting Against This Class
```yaml
priority_cures:
  - paralysis: "They wrack this constantly, high priority"
  - asthma: "Restore smoking ability"
  - slickness: "Restore salve application"
  - anorexia: "Restore eating ability"
  - lethargy: "From phlegmatic inundate"
  - weariness: "From 8-temper phlegmatic"
  - tempers: "Cure with ginger before inundate"

dangerous_abilities:
  - phlegmatic_inundate: "Delivers multiple lock afflictions at once"
  - sanguine_inundate: "Massive bleeding"
  - choleric_inundate: "High direct damage"
  - truewrack: "Two afflictions per attack"
  - aurify: "Instant kill at 60% HP/MP"
  - homunculus_shriek: "Blocks focus temporarily"

avoid:
  - "Letting humours build to 8 tempers"
  - "Ignoring paralysis (they spam it)"
  - "Being below 60% HP and MP at same time"
  - "Not eating ginger to cure tempers"

when_we_are_the_alchemist: |
  DISLOYALTY takes our homunculus away, by design (the developers, classlead #257; a player: "basically a death warrant"). Valerian
  cures it and asthma blocks the pipe. Since v4.7.563 our curing smokes it right after aeon and slickness, and eats kelp first when asthma holds it
  (`Algedonic.loyalFirst`, algedonic_defense_1.0/001). Not yet seen in a fight. The same rule runs for the Apostate.

recommended_strategy: |
  EAT GINGER regularly to cure humour tempers.
  Track temper counts on each humour.
  Prioritize curing paralysis - they wrack it constantly.
  Tree/fitness early before they get impatience/weariness.
  Keep HP and MP above 60% to avoid aurify.
  If bleeding heavily, clot but watch mana drain.
  Shield if overwhelmed, but expect EDUCE COPPER.
  Apply stupidity to disrupt their curing.
```

## Implementation Notes
```
Triggers to watch for:
- "tempers your * humour" - temper count increasing
- "inundates your * humour" - major effect incoming
- "wracks you with" - affliction applied
- "truewracks you with" - TWO afflictions applied
- "Your * humour has * tempers" - track temper count
- "bleeds profusely" - sanguine bleed
- "homunculus shrieks" - focus blocked
- Aurify messages

GMCP considerations:
- Track gmcp.Char.Afflictions for afflictions
- Temper counts need message parsing
- Bleeding amount tracking important

Edge cases:
- Stupidity may block some of their abilities
- Four humours tracked separately (sanguine, choleric, melancholic, phlegmatic)
- Ginger (antimony) takes 1 to 3 tempers off ONE humour per eat, the most-tempered humour first ("Your X humour drains
  some." / "drains back to normal levels."; OURS, 12 eats, `kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md`).
  It was written "cures ALL tempers on that humour" until 2026-12-17
- Choleric at 3 tempers blocks tree/focus attempts randomly
- Truewrack is their fastest affliction method
- Homunculus shriek temporarily blocks focus (not an affliction)
- Aurify requires BOTH HP and MP below 60%
- Corruption makes bleed/clot swap health/mana
- Shield can be broken with EDUCE COPPER + WRACK

Humour Temper Effects by Count:
- Sanguine: Enables faster paralysis wrack
- Choleric: At 3, random focus/tree blocking
- Phlegmatic: Determines afflictions on inundate
  - 2-3: lethargy (none at 1: ABADMIN 40)
  - 4-5: lethargy, anorexia
  - 6-7: lethargy, anorexia, slickness
  - 8: lethargy, anorexia, slickness, weariness
```

## Timings and our artefacts (v4.7.494)

Every equilibrium cost in this file is a BASE cost (AB or wiki) unless a line says whose. Ours is that
base x0.85 (the Aldar Diadem, worn at all times); the factors and our readings are in
`kb/mechanics/balance-and-queueing.md`, "Our speed factors", and the code reads them through
`ataxia_eqFactor` (`misc_scripts/033_Artefacts.lua`). Server-queued rounds already wait for the real
equilibrium, so only a comment, a doc or a timer that sizes a wait needs the factor.

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`). First written from one fight against us (Arcturus, 2026-12-17) and the records.

### Strengths
- Every truelock piece and weariness is a WRACK from one of his four humours, so he needs no weapon venom for a lock (source: .claude/classes/alchemist.md:71; kb/raw/abadmin/physiology_wrack_28.txt)
- Paralysis from a sanguine wrack nearly every round: 34 paralysis gains on us in 160 s, against our 1.6 s eat (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md; kb/raw/logs/ours/2026-12-17_194826_Arcturus.log)
- INUNDATE phlegmatic at 8 tempers gives lethargy, anorexia, slickness and weariness at once; with asthma held that is the soft lock in one action (source: kb/raw/abadmin/physiology_inundate_40.txt; kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)
- The homunculus SHRIEK rode both inundates and blocked our focus 2.32 s and 2.47 s, the window for his impatience wrack (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md; kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:5753)
- REAVE kills from a truelock with no health damage: 3.58 s with four humours tempered, at full health (source: kb/raw/abadmin/physiology_reave_43.txt; kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:5985)
- EDUCE COPPER breaks a shield and wracks in one round, six times in one fight (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)
- A mounted chaser: followed four of seven evades within 0.05-1.86 s (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)
- Cured our curare with magnesium a median 0.19 s after it landed (12 landings), so our Serpent lock peaked at 3 of 5 (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)

### Weaknesses
- Every humour route needs tempers, and one ginger or antimony eat takes 1 to 3 of them off the most-tempered humour (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md; kb/afflictions/catalog.md)
- A shielded round was EDUCE COPPER and one wrack with no TEMPER (6 of 6), half his afflictions and none of his tempers (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)
- REAVE cannot be used while he is paralysed, and an untempered target gives him no REAVE (source: kb/raw/abadmin/physiology_reave_43.txt)
- The first inundate failed: focus came back 0.19 s after the SHRIEK and cured the anorexia before his impatience landed (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md; kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:4205)
- Twice he did not follow an evade into a second room for 7.1 s and 12.6 s (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)

### Delays it
- Antimony from the first temper: when no other order stands, the most tempered humour takes the prioaff slot, yielding to paralysis (Algedonic.alchemistTempers, 2026-12-18); in the model his phlegmatic route went from 25% to 6% of 600 fights, a choleric-first route from 69% to 65%, and the inundates from 3.7 to 1.2 a fight (MODEL, UNCHECKED) (source: src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua; .claude/projects/curing/README.md; kb/raw/abadmin/physiology_inundate_40.txt)
- Curing impatience before an inundate at phlegmatic 7-8 leaves the SHRIEK window without its last piece (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)
- Paralysis first while asthma's aurum is a draw with weariness held: the eat over paralysis lost the fight (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md; kb/CONFLICTS.md)
- A shield costs him the TEMPER of that round, at 3.40 s of our equilibrium (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)
- Leaving two rooms and not walking back (source: kb/combat/fights/2026-12-17_penwize_serpent-vs-alchemist-arcturus_loss.md)

### Known
- REAVE: one tempered humour is enough; about 10 s with one, 2 s less for each more, at least 4 s; not usable paralysed (conf: BASE | source: kb/raw/abadmin/physiology_reave_43.txt)
- INUNDATE phlegmatic: more afflictions at 2, 4, 6 and 8 tempers (conf: BASE | source: kb/raw/abadmin/physiology_inundate_40.txt)
- On us, REAVE's line to death took 3.58 s with four humours tempered (conf: OURS | source: kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:5985)

### Believed
- Moving out of his room interrupts a REAVE on us (conf: UNVERIFIED | ask: spar:REAVE on us while not paralysed, then leave | source: kb/raw/abadmin/physiology_reave_43.txt)

- Antimony only at phlegmatic 6 and over asthma is worse than none in the model: 74% against 25% (his phlegmatic route), 45% against 0% (an inundate at 6), because asthma and impatience stay up while the slot holds the tempers (conf: MODEL | ask: log:a fight against an Alchemist with the temper order | source: .claude/projects/curing/README.md)

### Unknown
- Whether `CURING PRIOAFF TEMPEREDPHLEGMATIC` is accepted, and whether the order ends at a partial antimony cure or at the last temper (conf: NONE | ask: game:CURING PRIOAFF TEMPEREDPHLEGMATIC with a temper held | source: docs/live-checks.md)
- Whether UNFURL of the crumpled map works while paralysed (conf: NONE | ask: game:UNFURL MAP while paralysed in a spar | source: kb/items/cards.md)
