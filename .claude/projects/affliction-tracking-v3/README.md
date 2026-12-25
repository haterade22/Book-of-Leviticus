# Affliction Tracking V3 - Branching State Tracker

## Overview

The V3 affliction tracking system is a probability-based branching state tracker that handles uncertainty by maintaining multiple possible world states. When an ambiguous cure happens (e.g., kelp curing one of 3 possible afflictions), V3 branches into 3 separate states, each representing one possibility.

## Implementation Status: ACTIVE

| Component | Status | Description |
|-----------|--------|-------------|
| Core Branching | ✅ | Multiple state tracking with probabilities |
| Herb Cures | ✅ | All 7 herbs with branching support |
| Smoke Cures | ✅ | Smoke cure table with branching |
| Salve Cures | ✅ | All 5 salve types (body/skin/head/torso/limbs) with branching |
| Affliction Application | ✅ | `applyAffV3()` for adding afflictions |
| Affliction Collapse | ✅ | `collapseAffPresentV3()` / `collapseAffAbsentV3()` |
| Probability Queries | ✅ | `getAffProbabilityV3()`, `getAllAffProbabilitiesV3()` |
| Limb Counter Integration | ✅ | Display with probability-based coloring |
| Trigger Integration | ✅ | All herb + salve triggers integrated |

## Key Concepts

### Branching States
Instead of binary true/false, V3 maintains a list of possible states:

```lua
afflictionStatesV3 = {
    {affs = {paralysis=true, asthma=true}, prob = 0.5},
    {affs = {paralysis=true, slickness=true}, prob = 0.5}
}
```

### Probability Calculation
Each affliction's probability is the sum of probabilities across all branches where it exists:
- `paralysis`: 0.5 + 0.5 = 1.0 (100% certain)
- `asthma`: 0.5 (50% likely)
- `slickness`: 0.5 (50% likely)

### State Collapse
When we get verification (e.g., target smokes = asthma absent), we collapse states:
- Remove all branches where asthma exists
- Renormalize remaining branch probabilities

## Toggle

```lua
affConfigV3.enabled = true   -- Enable V3
affConfigV3.enabled = false  -- Disable V3
```

## Documentation

- [01-architecture.md](01-architecture.md) - System design and data structures
- [02-api-reference.md](02-api-reference.md) - Function reference
- [03-trigger-integration.md](03-trigger-integration.md) - How triggers integrate with V3
- [04-display-integration.md](04-display-integration.md) - Limb Counter window integration
- [00-reference-from-claude-md.md](00-reference-from-claude-md.md) - The V3 section of `CLAUDE.md` until 2026-11-13, moved verbatim. Not yet reconciled with the files above: where they disagree, check the code

## Integrated Combat Classes

| Class | File | Helper Function | Status |
|-------|------|-----------------|--------|
| **Infernal DWC** | `dwc/001_Infernal_DWC_Vivisect.lua` | `infernalDWC.hasAff()` | V3 ready |
| **Blademaster Ice** | `blademaster/005_CC_BM_Ice.lua` | `blademaster.hasAff()` | V3 ready (2026-01-29) |

Each class uses the same routing pattern: V3 (probability, 30% threshold) → V2 (certainty) → V1 (boolean tAffs).
Shield/rebounding checks use dual-check pattern for safety (hasAff + raw tAffs fallback).

## Deployed Files

```
src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/
├── 007_Branching_State_Tracker.lua  # Core V3 system
├── 008_V3_Integration.lua           # Integration with existing systems
└── 009_Test_Scenario.lua            # Test scenarios
```

## Integrated Triggers

### Herb Triggers (Living + Undead)
All herb triggers now call `onHerbCureV3(herbname)`:

| Herb | Function Call |
|------|---------------|
| Bloodroot | `onHerbCureV3("bloodroot")` |
| Kelp | `onHerbCureV3("kelp")` |
| Goldenseal | `onHerbCureV3("goldenseal")` |
| Ginseng | `onHerbCureV3("ginseng")` |
| Ash | `onHerbCureV3("ash")` |
| Bellwort | `onHerbCureV3("bellwort")` |
| Lobelia | `onHerbCureV3("lobelia")` |

Bloodroot (`herbs/005_Bloodroot_TEST.lua`) calls `onHerbCureV3` itself. Since v4.7.479 it skips its V1 erase chain while V3 is on, because that chain took a second affliction per eat. It reports a cure that V3 made certain through `ataxia_tarAffFaded`. See [03-trigger-integration.md](03-trigger-integration.md) ("Bloodroot").

Kelp (`herbs/003`), ginseng (`herbs/007`, `008`) and goldenseal (`herbs/002`) run `onHerbCureV3` through `ataxia_randomCureV3`, so a following line that names the cure can replace the random cure. See [03-trigger-integration.md](03-trigger-integration.md) ("Known-cure lines").

### Smoke Trigger
`390_Smoked.lua` calls `onSmokeCureV3()` (through `ataxia_randomCureV3`) which:
1. Proves asthma is absent (can't smoke with asthma)
2. Branches on which smoke-curable affliction was removed

### Salve Triggers
The salve triggers call `onSalveCureV3(salveType)`, which:
1. Proves slickness is absent (can't apply salve while slick)
2. Closes a pending guess from an earlier eat or smoke (`killNegativeConfirmV3`)
3. Branches on which salve-curable affliction was removed

**A salve inside a restoration is a bluff** (since 2026-12-02). `target_salveBluff()` (`limb_management/007`) is true
when our target applies again while a restoration that we believe in still runs (3.7 s; x1.5 when scalded). Then
`onSalveCureV3` leaves 90% of each branch as it is (`salveBluffShareV3`) and starts no salve clock, and the limb timers,
`tBals.salve` and the limb counter (`lb.salve`) stay with the first application. When the second row shows that the first
was a mending, `target_salveBluff()` ends the three timers of that first row: `ataxiaTemp.checkBreak` (limbs),
`ataxiaTemp.headRestore` (trigger 392) and the limb counter's `t.cure`. All of them, and the salve balance, take x1.5 for a
scalded target (`target_salveSlow()`). The measurement and the exception for a mending are in `kb/afflictions/cure-channels.md`, "A salve inside a restoration". Tests: `test_salve_bluff.lua`.

| File | Salve Type | V3 Call |
|------|------------|---------|
| `391_Applied_Body_Skin.lua` | body/skin | `onSalveCureV3("body")` or `("skin")` |
| `392_Applied_Head.lua` | head | `onSalveCureV3("head")` |
| `393_Applied_Torso.lua` | torso | no cure call: it proves slickness only, and its restoration is delayed. It starts none when 391 just charged the row as epidermal or mending (`salveShortV3`) |
| `395_Applied_Limbs.lua` | limbs | `onSalveCureV3("limbs")` |
| `396_Salves.lua` | generic | `onTargetApplySalveV3()` (slickness only; a no-op when 391-395 charged this line, and on a bluff) |

### Afflictions whose cure line is hidden
Since 2026-10-23 the cure lines of 25 afflictions show only to the class that gives them. V3 needs no line for the ones that an
eat, a smoke, a focus or the tree cures: the action is charged as any other. The rest end on a clock (`ataxia_TARGET_AFF_SECONDS`,
`ataxia/017`) or on a salve (bloodfire). `tarAffed` and its siblings start the clock themselves; `erAff` and `resetStatesV3` stop it. **A new affliction in the tracker needs one of these ways out.**
The table, and the replay that rejected a clock on each: `kb/afflictions/class-cures.md`. Tests: `test_hidden_cures_2026_12_15.lua`.

### A blocked attack (since 2026-12-18)
The maintainer, 2026-12-17: "That needs a whole system fix to not count shield or rebounding or barrier hits or
reflections or parried." A blocked attack is neither landed nor cured: it is BLOCKED. The game says so on the line right
after the hit line (rebounding, a reflection, a parry, a dodge) or in place of the hit line (the shield beam, "You are
prevented", a miss, a ward): `kb/mechanics/foundations.md`, "A blocked attack". The code is in
`017_Affliction_Management.lua`, "A BLOCKED ATTACK IS ITS OWN STATE".

- **The give record.** `tarAffed` and its siblings (`addAffList`, `tarSingleAff`, `tarDoubleAff`, `tarTripleAff`,
  `tarBonusAff`, `tarZealHit`) keep what one game line gave, keyed by the count of game lines AND the line's text. The
  count is `ataxiaTemp.gameLine`, advanced once per game line by the FIRST trigger of the package
  (`game_line_counter/001_Game_Line_Counter.lua`, the first folder of `_groups.yaml`; the gate checks it). Neither
  `getLineNumber()` (the cursor, which 503, 517-525 and 550 move up a line before they give) nor
  `getLastLineNumber("main")` (it grows with each "\n" we echo during the pass) stays put for a whole trigger pass. The
  record holds V3's branches before the give, a fingerprint of V3's belief after it, and each affliction's old belief,
  timer, clock deadline, `affLastConfirmedV3` and landing stamp (`ataxiaTemp.gaveAt[name][aff]`). Two gives on one line
  share one record (a DSTAB's two venoms, an exploit's weariness and paranoia).
- **The next-line link is the only take-back.** A give on a ONE-line hit trigger arms ONE `tempLineTrigger` on the next
  line. A block line there that FOLLOWS an attack line (rebounding, a reflection, a parry, a dodge) takes the give back,
  with no `"target cured aff"` event. A line that REPLACES an attack line (`inplace` rows: a miss, the shield beam, "You
  are prevented", "makes that impossible", a ward) is the NEXT attack's: it is stamped and takes nothing back (a two-blade
  round whose blade 2 misses keeps blade 1). A block line later than the next line, or more than `ataxia_BLOCK_LINK` (1 s)
  after the give, belongs to another attack.
- **How exactly.** V3's branches are restored exactly when V3's belief is still what the give left (a fingerprint of the
  branches and their weights, the simple afflictions, the burning level and the defences: a call that changes nothing,
  as 443's erase of a nausea he does not have on every parry, changes nothing; a defence given from the block line before
  any stamp is given again after the restore).
  Otherwise only an affliction that no branch held is removed, and one that was held in part stays as it is now (a cure on
  the block line, 443's erase of nausea on the parry line, is kept). A clock that ran before the give gets its remainder
  back. A new target in between: only the landing stamp is undone. The lock globals are computed again.
- **Multiline triggers** give on their OUTCOME line (the line after the hit line) after they read it, so the line after
  that can be the next attack's. They call `ataxia_outcomeLine(who)` first: this line's gives arm no link, and a block on
  this line is stamped (the Psion weaves 517-525 then give nothing; a line that replaces an attack line is the next
  attack's, so it returns nil and the weave stands). A multiline trigger whose LAST pattern is its hit line
  (composition/009, misc/006) gives on the hit line and keeps the link: it carries the marker comment `-- blocked-hits:
  gives on its hit line`. The gate requires one of the two of every live multiline trigger that gives. A give that no hit line of ours carries arms no link either: a guess (`ataxiaOpponent.tarAffedGuess`), a
  party call (`paAff`), a timer or the prompt (`ataxia_tarAffedNoLink`: herbs/011, kicks/006, 318), his defences read
  from a block line (rebounding, shield, curseward).
- **The stamp.** `ataxia_attackBlocked(who, kind, how)` keeps the last 20 blocks per name (and 20 names) in
  `ataxiaTemp.blocks` (one line, one stamp) and raises `"tar blocked"` (who, kind, the afflictions taken back, the give
  record's id) ONCE per block line. A trigger of the block line that stamps before the link fires does the link's work
  (the give of the line before, never one of its own line), so 274 and the link make one event and one `!tar` row. A
  give with no link clears `ataxiaTemp.giveRec`, so its `"tar afflicted"` names no earlier record. The lines that name us stamp from their own trigger
  (rebounding 274 and double_slash/007, the shield beam 275 and 167, "You are prevented" 167, "makes that impossible"
  misc_alerts/002; 167 and 275 also give the shield, and only to OUR target, since v4.7.747), a miss (serpent/011 and double_slash/007, a ward 402); a parry, a dodge and a reflection only through
  the link or an outcome line, because an ally's attack prints the same words.
- **METABOLISE takes one affliction back** (v4.7.800, `kb/defences/metabolise.md`): "Gritting his teeth, X drives off the
  attempt to afflict him with paralysis." (trigger 832) names no attacker and can name the FIRST venom of a two-venom hit, so the link does not
  read it. `ataxia_drivenOff(who, aff)` looks in `ataxiaTemp.recentGives` (the last 6 records) for our newest give of that affliction, at most
  0.05 s and 4 game lines old and made on a line of ours, and only when the line before (`ataxiaTemp.prevLine`, kept by the game line counter)
  is ours too. It removes that affliction alone, takes its word out of the party call that still waits (`ataxia_partyAffsDrop`) and
  raises `"tar blocked"` with the kind `metabolise`; his EPITOMISE that avoided a whole attack of ours stamps the kind `epitomise` (trigger 833). One he had before our hit stays; only our landing stamp and clock go back.
- **The questions.** `ataxia_blockedSince(who, since)`; `ataxia_attackOutcome(who, aff, sentAt)` = `"landed"`,
  `"blocked"` or `"none"`; `ataxia_landed(...)`. No shipped counter asks them yet; they are for the next counter that would
  count an ABSENT affliction as cured, wasted or stalled (the ov-serpent waste count first): "none" is no cure.
- **Who listens.** The group lock engine (`G.onBlocked`), the opponent model (`O.onBlocked`), the fight log (`!tar <kind>
  <afflictions>` rows, our target's only; read by `tools/opponent_model.py`, `tools/opponent_live.py`,
  `tools/pvp_scorecard.py`). The census of every give, stamp and counter, with its verdict: `tools/blocked_hits_census.py`
  (CI step `blocked-hits`). Tests: `test_blocked_hits_2026_12_18.lua`. The review of this design and its fix round:
  `docs/reviews/rca-blocked-hits-2026-12-17.md`.
- **Limits.** A DSTAB gives both venoms on the second prick's line (its outcome line, no link), so a reflection on the
  line after it is not read as a block of prick 2: both venoms stay given (that line can be the next attack's). A give whose V3 change was mixed
  with another change keeps a belief that was held in part as it is now. A landing that closed one of the opponent model's
  ambiguous groups leaves it closed. With two rounds in flight, the engine's take-back picks the newest round, not the
  one the block line answers. That a block line follows (or replaces) the attack line in a round of TWO attacks is
  not captured yet: `docs/live-checks.md` rows 564 and 566; the lines of a dodge on its own, a warded curse and a prismatic
  barrier: 561-563.

### Party affliction calls
A party member's call adds each called word through `paAff`
(`ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`), which turns a venom into its affliction
(curare -> paralysis) and adds it with `tarAffed`. A call counts only when its target is ours
(`isTargeted`). Tests: `test_target_cure_lines.lua`, "H2: party calls reach V3". Since 2026-12-17 the three
triggers also tell the group lock engine WHO called what (`ataxiaGroupLock.observe`): `.claude/projects/group-lock/README.md`.

| File | Formats read (the text inside the quotes) |
|------|-------------------------------------------|
| `426_Party_Afflictions.lua` | `T hit with X.`, `T has X.`, `T has been hit with X.`, `Rended T's ... with X.`, `T wracked: X.`, `Afflicted T: X.`, the colon list `T: X.` / `T: X Y.` / `T: X Y Z.` / `T: W X Y Z.` (filtered, below), and the bracket list `T - [X] [Y] ... - 42%HP.` (any number of brackets; the health part is optional; Titonus's format, `kb/raw/live/party-calls-bracket_2026-11-19.txt`) |
| `428_Double_Party_Affs.lua` | `T wracked: X Y.`, `T truewracked: X Y.`, `T hit with X and Y.` |
| `436_PARTY_AFFS_DIFFERENT.lua` | ` X on T.` |

**The colon list is filtered.** `paAff` adds any word it gets, and `T: words.` is also the shape
of ordinary party chat ("Mizik: run."). So 426 gives a colon-list word to `paAff` only when
`ataxia_isCalledAff(word)` (`ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`) is true: the word
is a venom of `paAff`'s table, a key of `ataxia_defaultCuringPrios()`, or an entry of
`curingTable`, `curingTableV3`, `smokeCureTableV3` or `salveCureTableV3`. Each word is checked
alone: a dropped word gets an `ataxiaEcho` that names it, and the call's other words still count.
"fulminated" is an affliction (goldenseal cures it), so `Mizik: stupidity fulminated healthleech.`
adds all three. An affliction that is in none of those tables is dropped from a colon call: add
it to its cure table, or the default priorities, to have it read. The other formats are not
filtered.

**A call comes after the hit it names (since 2026-12-24).** He can have cured it in that time, and the call then gave it again, for
certain. `ataxia_lateCallV3` (`ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`) weighs a call with the cures of the last
`ataxia_CALL_LATE` (0.48 s). Where the hit stood is measured on the calls whose own hit line a trigger read too
(`tools/tracker_truth.py --calls`, OURS, 158 calls):

| His cure before the call | 0-0.05 s | 0.05-0.10 | 0.10-0.20 | 0.20-0.25 | 0.25-0.40 | 0.40-1.20 |
|---|---|---|---|---|---|---|
| The hit stood in front of the cure | 17 of 17 | 19 of 22 | 7 of 11 | 5 of 11 | 6 of 20 | 3 of 77 |

- So the share of "in front" falls in a straight line from 1 to 0 at 0.48 s, and the branches after the call are both pictures: the
  hit in front, where the cure takes its one affliction again, and the hit behind. A paralysis called 0.10 s after his bloodroot
  stands at 21%, 0.24 s after it at 50%. Squared error on 108 calls: 56.0 for "always a new hit" (v4.7.854), 14.9 for the line;
  with each fight left out of the choice once 16.9, and 25.0 for the best fixed limit.
- Every eat, smoke, tree and focus of that time counts, and what it proves absent rules a place out. A line that names what the eat took
  ("Lucidity returns to the eyes of X.") leaves only that for it. Calls less than 0.03 s apart are one hit and share one place. The four
  cure functions keep the branches (`ataxia_noteCureV3`), `applyAffV3` notes what landed since, `resetStatesV3` forgets them.
- Salves, class cures (FITNESS) and passives are not in it. OURS, of 1,981 calls 19 came under 0.48 s after a salve that could take the
  word or proves it absent, none after a FITNESS or a passive; one of the 249 weighed calls was among them.
- One hit called by two allies counts as two hits, so its share rises. The same word again after 0.03 to 0.48 s is about as often the
  same hit as a new one (OURS, two counts by hand script: 14 and 11 of 44, 12 and 9 of 37; the rest have no hit line to tell by).
- The call gives as before when something else changed the branches in between, when `tarAffed` does more than add (a counted horror, a
  sensitivity on a deaf target, frozen, burning), and over `CALL_WORK` (64 branches, x2 for each called hit; never over 40 in our logs).

Tests: `test_target_picture_2026_12_24.lua`.

**A called strip takes the defence off.** `T: deafness stripped.` (our 462) and `T: stripped deafness.`
(our 636), also inside a longer colon call, erase deafness (or blindness) with `erAff` and add nothing
for those two words. Until then the call set the deafness.

## How often the picture is wrong
`tools/tracker_truth.py` runs our fight logs (`kb/raw/logs/ours`) through every real trigger and compares each line that proves
something with the belief just before it. FALSE: he smoked, applied, treed, focused, ate or used FITNESS while we believed in the
affliction that blocks it (30% or more). MISSED: he spent an eat or a focus while we believed in nothing that it takes (under 30%
for all of them together); an eat can be a habit, so that is an upper limit. "Alone" = nobody else hit him in the 20 s before.
OURS, 71 logs, 2026-12-24; "before" is v4.7.854. The logs hold no chat: a `+tar` row on a prompt is taken for a party call.

| | All proofs | Before | Now | Alone, before | Alone, now |
|---|---|---|---|---|---|
| **FALSE** | 3,020 (alone 1,163) | 115 | 105 | 48 | 48 |
| a guess: one cure that could have taken one of several | | 62 | 61 | 42 | 42 |
| a call of the group | | 42 | 33 | 3 | 3 |
| a hit line, a timer or our offense | | 11 | 11 | 3 | 3 |
| **MISSED** | 1,654 (alone 773) | 203 | 166 | 79 | 53 |
| a target taken under 10 s ago | | 125 | 111 | 42 | 38 |
| no visible cause | | 78 | 55 | 37 | 15 |
| **FALSE, `--own`** | 3,020 | 109 | 99 | 46 | 46 |
| **MISSED, `--own`** | 1,654 | 218 | 171 | 92 | 56 |

**Since then (2026-12-24, the same 71 logs, OURS):** an ally's Shikudo strikes on our target count for every class
(`kb/combat/shikudo.md`, "What our triggers record"): MISSED 166 -> 160, `--own` 171 -> 164; FALSE as it was (105 and 99).

**What the table cannot show.** (1) Where a trigger of today misses a hit, the replay takes the `+tar` row that LEVI of that day wrote,
so a lost trigger can score the same. `--own` leaves those rows out: the gain in MISSED is larger there (47, not 37), in FALSE it is
the same (10). (2) FALSE is counted for each affliction, MISSED only when we believed in none of what the cure takes. A change that takes beliefs away can lower FALSE and hide
its cost, so the rule for late calls was judged by the order of hit and cure (`--calls`) and not by this table.

By affliction, FALSE now: asthma 51 of 396 smokes, impatience 15 of 191 focuses, slickness 15 of 360 applies, paralysis 12 of 207
trees, anorexia 9 of 1,853 eats, weariness 3 of 13 FITNESS.

What was fixed:
- **Our strikes behind a `;` chain** land after the prompt that shut their recorders (`ataxia_ourWindow`, `misc_scripts/001`), and
  an ally's EXPLOIT and TORTURE never counted outside our own window: MISSED 101 -> 72 on 25 Monk, knight and Alchemist fights.
- **A late party call** ("A call comes after the hit it names", above): FALSE after a call 42 -> 33.
- **Serpent suggestions** are read from the game's line (`serpent.hypnosis.onFired`): MISSED 4 -> 2 on 5 fights.
- Lines that name somebody else: an ally's blow that our target parries is no parry of ours, and a quake that throws another person
  down is no prone target.

What was measured and not built:
- **A new target.** Our group hit him before we took him, and those lines were for a person who was not our target. All lines that
  named him in the 6 s before the switch, run through the triggers again, bring back 14 of the 112 MISSED on the 14 fights with the
  most of them. The rest leave no line that names the affliction. In 4 logs of other players with chat, 15 affliction words were
  called on the new target in the 60 lines before 83 switches. DIAGNOSE is the answer when it matters.
- **A guess is no fault.** 51 false asthmas are mostly one kelp over several kelp afflictions: 0.3 to 0.7 is what we can know.
- **DSTAB's venoms** are recorded right: 183 of 183 strikes that a line of the game could check.

## Cure Tables

### Herb Cure Tables
`getCurableAffs` reads the global `curingTable` first (`curing/002_Wide_Groups.lua`, pinned to the game's WHATCURES) and only then `curingTableV3` (`007:139-147`). Today only that table's `bloodroot` row is read. An old `herbCureTableV3` is gone. The order inside a row does not matter: one eat takes one held affliction of the herb at random, and V3 splits evenly (`kb/CONFLICTS.md` #107; fratricide's cure-last rule, `herbCureLastV3`, is gone with the 4/2/1 weights).

### Smoke Cure Table
One table for both pipes, because the smoke line does not name the herb (`007:168`). A smoke splits evenly over the pipes that hold a candidate, then evenly inside the pipe (`smokeWeightsV3`, `smokePipeOfV3`; UNVERIFIED: no measured row yet).
```lua
smokeCureTableV3 = {"aeon", "deadening", "hellsight", "tension", "disloyalty", "manaleech",
                    "slickness", "unweavingspirit", "dazed", "earworm"}
```

### Salve Cure Tables (by body part, `007:186-191`)
The line names the spot and not the salve, so each list is every affliction a salve at that spot cures, sorted by our curing priority. The order is a weight (4/2/1, `computeSalveWeightsV3`): unlike an eat, a salve took the same affliction every time in our own records (OURS, `tools/cure_random_measure.py`), UNVERIFIED for V3's salve draws: the rows are limb mending (V3's limb list is empty; the limb triggers own it) and epidermal to the head beside blindness and deafness (left out of V3's head list), so no V3 multi-candidate salve draw was measured. Torso has no list. Slickness and bloodfire are proofs and are not listed.
```lua
salveCureTableV3 = {
    body = {"heartseed", "anorexia", "itching", "internalbleeding", "burning",
            "mildtrauma", "serioustrauma", "selarnia"},
    skin = {"frostbite", "frozen", "shivering", "nocaloric"},
    head = {"calcifiedskull", "dazzled", "concussion", "tonguetied", "stuttering",
            "laceratedthroat", "slashedthroat"},
    limbs = {},
}
```

### Tree, focus and passive pools (`008`)
`treeCurableAffsV3` (`:278-308`), `focusCurableAffsV3` (`:319-324`) and `passiveCurableAffsV3` (`:452-470`: voyria, then the tree pool, 77 entries). `tools/kb_affliction_db.py` parses the passive pool from the file's text, so it stays a literal.

## Quick Reference

```lua
-- Apply affliction to target
applyAffV3("paralysis")

-- Check probability of affliction
local prob = getAffProbabilityV3("asthma")  -- Returns 0.0 to 1.0

-- Get all affliction probabilities
local allProbs = getAllAffProbabilitiesV3()

-- Collapse when we KNOW aff is present
collapseAffPresentV3("clumsiness")

-- Collapse when we KNOW aff is absent
collapseAffAbsentV3("asthma")

-- An action that could not happen with it. Call this BEFORE any erase
proveAffAbsentV3("slickness", "salve")   -- the second argument is optional, the action's cure clock

-- Is it in every branch? Never compare a probability with >= 1.0: a sum can be a few ulps under 1
isAffCertainV3("paralysis")

-- Handle herb cure (called by triggers)
onHerbCureV3("kelp")

-- Handle smoke cure (called by trigger)
onSmokeCureV3()

-- Handle salve cure (called by salve triggers)
onSalveCureV3("body")   -- body, skin, head, torso, or limbs

-- Reset all states (new target; the "changed target" event does this, 007:1553-1557)
resetStatesV3()

-- Debug: view current states
showBranchesV3()
showAffProbsV3()
```

## Verification Commands

```lua
-- Check if V3 is enabled
lua affConfigV3.enabled

-- View all branch states
lua showBranchesV3()

-- View affliction probabilities
lua showAffProbsV3()
lua getAllAffProbabilitiesV3()

-- Check specific affliction probability
lua getAffProbabilityV3("asthma")

-- View number of branches
lua #afflictionStatesV3
```
