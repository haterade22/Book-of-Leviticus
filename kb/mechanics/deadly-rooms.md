# Deadly rooms: what the sum of their known blows tells, and what the first swing costs

The sum: for each denizen here, its own usual blow divided by its beat, added up over 10 seconds, as a share of our maximum health.
The blows are our own record of the wades (`denizen-blows.md`); the code is `S._knownDeadly` (`mnemosyne/009`), and its line is 145% in 10 s
(14.5% a second). All numbers here are OURS. **UNCHECKED** marks a count that no second reader made again.

## How often such a room kills

Decision logs of 2026-12-15 to 23, one row for each room for which LEVI's DANGER line printed the sum (112 rooms, all at 100% or more; the first
reader). A death counts in the 25 s after the line, "low" is the lowest health in the 15 s after it, wherever we stood by then.

| Ripple | Sum in 10 s | Rooms | Deaths | Median low | Under 35% |
|---|---|---|---|---|---|
| 1 to 19 | 100 to 145% | 24 | 0 | 83% | 0 |
| 1 to 19 | 145% or more | 8 | 2 | 85% | 2 |
| 20 to 49 | 100 to 145% | 29 | 1 | 76% | 2 |
| 20 to 49 | 145% or more | 9 | 3 | 46% | 4 |
| 50 and more | 100 to 145% | 29 | 0 | 82% | 2 |
| 50 and more | 145% or more | 13 | 0 | 68% | 1 |

Below ripple 50 that is 5 deaths in 17 rooms at 145% or more, and 1 death in 53 rooms at 100 to 145% (the first reader; the second reading below has more rooms). From ripple 50 on (Runewarden and Serpent with a full set of boons)
the same sum killed nobody. Rooms of this kind come at every ripple: 8 of the 17 stood below ripple 20, where the count rule does not work.

**A second reader (2026-12-24) counted the same days again from the files, without the first list:** 134 rooms (a line within 30 s of the last one with a denizen of the same name, or
within 6 s, is the same room). A room gets worse while we stand in it (the honey bees of 2026-12-23 12:37:11: 121%, then 181%), so it counts here with its HIGHEST sum:

| Ripple | Sum in 10 s, highest | Rooms | Deaths |
|---|---|---|---|
| 1 to 19 | 100 to 145% / 145% or more | 31 / 12 | 0 / 2 |
| 20 to 49 | 100 to 145% / 145% or more | 30 / 14 | 0 / 3 |
| 50 and more | 100 to 145% / 145% or more | 31 / 16 | 0 / 0 |

Below ripple 50: **5 deaths in 26 rooms at 145% or more, none in 61 rooms under it.** With the FIRST sum of the room it is 4 in 21 and 1 in 66. So the direction holds, the first reader had
too few rooms on both sides, and about one deadly room in five killed us, not one in three. The five: 2026-12-19 17:37 (ripple 5), 12-21 11:23 (47), 12-23 12:37 (29), 12:45 (30) and 13:43 (19).

**Limits.** The line misses rooms: the 139% room of 2026-12-14 15:25:38 killed us. A better bar may be ONE known round of 40% of our health or more:
6 arrivals below ripple 50 reached it, and 2 were deaths (UNCHECKED). Six cases are too few to change the line.

## The glance knows it before we step in (2026-12-24, the shadow count)

Question (board row q12): can the GLANCE at a door say that the room behind it is deadly? Counted afterwards from the 12 raw wade records of 2026-12-21 to 12-24, so no shadow row had to be shipped.
OURS, one reader, UNCHECKED; the three deaths are among the five below ripple 50 that three readers of the decision logs found. The kinds come from the denizen's name inside its sentence ("An elite Quisalis assassin is here, tending his
wounds.") or from "There are 3 nascent vampires here."; a sentence without a known name counts as a usual denizen. The sum is `ataxiaMobs.expect`, as in `S._knownRate`, without our own factor.

| Fact | Number |
|---|---|
| Glances with a denizen behind the door | 1,489 of 2,505; 1,461 of them entered within 8 s |
| The number of denizens was the same at the arrival | 1,444 of 1,461 |
| The sum of the glance and the sum of the room's list are within 5 points | 1,403 of 1,461; more than 30 points apart in 14 |
| Rooms of three or more, every denizen named | by the name in the sentence 76 of 119; with a table of 91 sentences 107 |
| Doors at 145% or more, ripples 1 to 49 | 9 entered, **3 deaths** (12-23 12:37, 12:45, 13:43), each entered 0.3 to 0.4 s after the glance at full health. 7 of the 9 had another unwalked room known, the three deaths too |
| The same without the table of sentences | 10 entered, the same 3 deaths: names alone are enough |
| Doors at 100 to 145%, ripples 1 to 49 | 26 entered, 1 death (12-21 11:23, seven denizens; no other room was known) |
| Doors under 100%, ripples 1 to 49 | 1,083 entered, 2 deaths in 25 s |
| Doors at 145% or more from ripple 50 on | 11 entered, no death, one under 35% |

- **As a forecast the glance is good:** below ripple 50 a door at 145% killed in 3 of 9 entries, the others in 3 of 1,109.
- **What it does not say:** whether waiting helps. Nobody waited, so only two rooms of three or more were looked at again after 30 s without an entry between. The crowd rule (five or
  more, 45 s, `CROWD_DOOR`) rests on "they roam", and that is not measured either.
- All three deaths are older than v4.7.848, which makes such a room a hit and run from the first swing on.
- **Built in v4.7.857: such a door waits like a crowd's** (below ripple 50; `mnem explore deadlydoor`, on by default; `.claude/projects/mnemosyne/07-explorer.md`, "A deadly room behind the
  door"). The rule reads names only, with no table of sentences, and a denizen without a name counts as the usual one. The same 12 records through the SHIPPED functions give slightly other numbers than the table above:
  8 entered doors below ripple 50 (not 9), the same 3 deaths within 17 s, 5 of the 8 with another room known (not 7 of 9); from ripple 50 on 12 doors and no death in there; the sums within 15 points
  at 1,358 of 1,461 doors. One reader.
- **No wait for health, mana, the health sip or the tree before the last such door:** at the six doors that we named in full all four were full or ready each time. The bloodshield was up at 47 of 53 doors
  with a denizen behind them on v4.7.847, and it fills by kills, not by time. OURS, one reader.
- **After a death the same question is asked at the doors that we walked before (v4.7.860, below ripple 50).** OURS, 13 raw records of 2026-12-21 to 24, one reader, UNCHECKED: after the
  five deaths below ripple 50 it would have been 50 looks of 0.42 s (28 more left out: we had left that room less than 10 s before). Eight showed denizens of theirs, two of them a deadly
  room: three giant honey bees at 244%, 25 s after the death (2026-12-23 12:37:52; they killed us 18 s later), and two at 163% after the next one. Both times it was the only door.
- **At the only door LEVI does not wait.** A room does not empty while we stand beside it (`denizen-chase.md`, "Do they leave while we are away?").
- **Next:** the rows `deadly door`, `step <dir>` and `deadly room` of the decision log give the first look, the last one and the health lost: they say whether waiting helps (live check 933).

## What happens in the first second

Raw wade records of 2026-12-21 to 23 (Runewarden and Serpent, 11 records), read with the decision logs on the same clock.

| Fact | Number |
|---|---|
| The order of an arrival | The list of denizens, `Room.Info`, our vitals, the prompt. The first attack goes out with that prompt, 7 ms after `Room.Info` (median of 2,139 arrivals, UNCHECKED) |
| The first blow after an arrival | 0.17 to 0.4 s (median, by class and number of denizens; UNCHECKED). A step with balance takes 0.15 to 0.18 s after it is sent. **No command avoids the opening blows** |
| A pull decided by the explorer's tick (0.5 s after the arrival) | In 112 of 113 the attack was already sent, in 99 the balance was gone. Swings before we were out: one in 33 visits, two in 49, three in 25. Median stay 3.3 s, 22% of our health lost (two readers) |
| The count rule, decided at the arrival | Median stay 1.5 s, 16% lost (239 visits; one reader, UNCHECKED) |
| The way back in, with the attack sent before its step | 67 of 67 after a pull, 115 of 119 after a hit and run (UNCHECKED). The state still said "going back in" until the tick |
| Our vitals do not always come first | Of the 72 rooms that the count rule took on 2026-12-21 to 23, it decided before the first attack in 46 and later in 26 (13 of them in the next 0.8 s) |

So the wait that LEVI could avoid was never the first blow. It was the SECOND swing in front of the step out.

## What v4.7.848 does with it

- The pull, the hit and run and the end of a way back in are decided on the arrival's first prompt, and again by the first round itself, before it is built
  (`S._arrivalPull`, `S._landBackIn`, `S.firstLook`). The first swing carries the step out.
- A room at 145% or more by our own record is a hit and run at every ripple, not only from ripple 20 and three denizens on.
  Two exceptions: with the ripple's boss in the room the boss rules decide, and one or two that our health covers for the rounds of the fight are fought where we stand (`S._standsIn`).
- Out of such a room we WALK when we do not hold Acrobat, also with Roll Hide: the tumble stays 4 s in the room, 58% of our health at 14.5% a second (`S._outTumbles`).
- Death Stare is the pull's one hit when it is ready (`ataxiaBasher_pullHitRider`): the first swing kills one of them, and the step out follows it.

**The death that shows it** (2026-12-23 13:43:23, ripple 19, a Serpent with 11,390 health; replay scenario `2026-12-23_134328`): two massive swamp pythons and a fungal toad,
about 201% in 10 s by today's table. The opening blows took 4,585 within 70 ms. The bite had gone out alone, with 2.8 s of balance, and the leap waited behind it; dead after 4.4 s.
With v4.7.848 the first attack of that arrival carries the step out. That is not a proof that we would have lived: a log cannot say when the balance
would have come back.

## What a visit costs, and what one more swing costs

OURS, a Serpent and a Runewarden, every ripple of those days (up to 76). Decision logs of 2026-12-21 to 24 on this computer, the raw records of the same days for the blows. One reader, UNCHECKED.

| Fact | Number |
|---|---|
| The opening blows | 2,676 entries into a room with denizens: the first half second takes as much health as about 2.5 s of the fight after it |
| 1.1 s more in the room (a garrote's balance) | 605 stays: 2.3% of our health beside one, 5.1% beside two, 8% beside three or more (means); 34% at the worst |
| A whole visit of one hit | 6.9%, 13.4% and 12.4% (one, two, three or more); 62% at the worst |
| A tumble out, with Acrobat | 8.2 to 8.3 s of balance, so one garrote in 10.3 s. 224 such trips, 146 of them came out with 90% health or more |
| The way in with the hit in the same line | 122 visits: 1.7 s in the room, lowest health 6.3%, 7.3% and 7.8% under the start; 35% at the worst |
| The way in with nothing queued | 60 visits: 5.0 to 5.9 s, 13.6%, 13.4% and 24.3%; 63% at the worst, and 3 came out under 50% |
| How often the hit was missing | 253 of 760 ways in: in 102 the basher had turned to another target, in 74 the last target was not in the room, in 45 the room was "no longer hard", in 23 there was no hit |
| A Serpent's hits on denizens of ripple 50 and more | Garrote 8.7% of the target's health in 1.1 s (7.6% a second), bite 11.1% in 2.8 s (4.0% a second). On an elite Quisalis assassin 6.5% (51 hits) and 10% (75 hits) |

**The death that shows it** (2026-12-24 14:58:43, ripple 55, a Serpent with 30,765 health, v4.7.847): two kinds of assassin and a halfling, one round of the three about 20,000. Three cycles took 1%, 2% and 2% off an assassin with about 131,000 health.
The check for progress compared him with the target of the room before, so it saw none; two of the three ways in went without the hit. "3 hit-and-run cycles made no progress -- back in to fight that room in place", and that held for the rest of the ripple: the next 8 ways in were 8 panics, and the last one was the death.
**Its last five seconds** (the raw record): a lancer impaled us for 4.6 s, recklessness hid our health from 14:58:38.1 (every reading 100%, our estimate 71% and falling), and the tumble went at 14:58:40.6. Next door poison relapses went on; the sip balance was back at 14:58:41.1 and the potash balance at 14:58:40.8, and neither was used:
the server reads the same false 100%. Dead at 14:58:43.4, 2.8 s after the landing. So the budget brought us there, the lancer held us, and the hidden health finished it. v4.7.849 changes the first; the hidden health is its own task (ledger T105).
Three spent pulls or cycles were said 163 times from 2026-12-04 to 24, and 6 deaths came within 4 minutes of one.

**What v4.7.849 does with it:** more swings before a tumble while our health pays for them, the hit goes in at whoever is in there, and a spent budget no longer sends us to stand where three rounds would put us under the escape line (after four of them the sweep takes every other room first)
(`.claude/projects/mnemosyne/07-explorer.md`, "One more swing, the aimed way in, the spent budget and the corrupted priest").

## The deaths of season 3 on the code of v4.7.849

Each death was replayed with the real tower code of v4.7.849 (commit 6b815d429) on its own log (`src_new/tests/replay/README.md`). All numbers are OURS: the raw wade records of 2026-12-21 to 24, for 2026-12-19 the death texts.
The live columns of the twelve deaths since 2026-12-21 were counted a second time by a blind reader, from the raw records alone; the column v4.7.849 and the rows of 2026-12-19 have one reader. That column was read with a harness that skipped the sweep's own waits (mana, bleeding, fractures) before a step that the log took; the review took the skip out, and the committed scenarios give the same result without it. A replay shows what the code ORDERS on the evidence of the log. **It cannot show what the game would have done after a different order**, so no row says that we would have lived.
"5.6 s, 71%" = the order went out 5.6 s before the death line, at 71% health. "Follows" = not a death of its own: the same denizens, after the rebirth.
**The released v4.7.849 (commit 1020dc5e1) gives the same table.** The twelve deaths since 2026-12-21 were replayed on both commits: all 6,476 orders and decision rows are equal. What came after
6b815d429 (the follower rule beside a corrupted priest, the mana floor for a kept hit) is not reached in them. The deaths of 2026-12-19 were not run again: they have no priest and no boss that follows.

| Death | What killed us | Live: first way out | v4.7.849 | Verdict | The next cause |
|---|---|---|---|---|---|
| 12-24 14:58:43, r55, Serpent, elite Quisalis assassin | 5,102 and 11,712 in 1.6 s, impaled for 4.6 s, then poison next door with our health hidden | 5.6 s, 71% | 10.0 s, 96%, with the first attack | LEAVES EARLIER by 4.4 s, if its budget is fresh (live had spent it) | Hidden health: no sip and no potash of ours in the last 2.5 s (T105, OPEN property) |
| 12-24 15:22:32, r60, Serpent, corrupted priest | His blow under half mana: two FOCUSes took 11% each, mana 72% to 44% in 3.3 s; health about 87% | none | 1.7 s, 62%, mana 56% (fly) | ORDERS ONE, too late: the last bite held our balance until after the death | A 2.8 s bite beside a priest (OPEN property) |
| 12-24 15:27:57, r60, Serpent, corrupted priest | The same: two FOCUSes, mana 48%, health 84% | none | 4.1 s, 60%, mana 52% (tumble n) | LEAVES EARLIER: live had its balance back 2.2 s before the death | The same bite |
| 12-23 14:12:02, r25, Serpent, Wavel | One blow each 2 s, up to 4,120 of 11,305, for 28 s | 24.5 s, 64% | 24.5 s, 64% | SAME | He follows each step |
| 12-23 14:14:28, r25, follows | The same boss, 21 s | 16.7 s, 54% | none: "leaving costs our attacks and not his"; a shield at 25% | STAYS AND FIGHTS, by its rule | The same |
| 12-23 13:43:28, r19, Serpent, fungal toad | 4,585 of 11,390 in 70 ms, dead after 4.4 s | 4.3 s, behind a bite of 2.8 s | 4.4 s, with the first attack | LEAVES EARLIER by one swing | The opening blows |
| 12-23 12:37:27, r29, Runewarden, giant honey bee | Three bees, about 830 a second each | 13.3 s, 100% | 16.3 s, 100% | LEAVES EARLIER by 3.0 s | They come along in 0.4 s, also into the air, and it orders a FLY next |
| 12-23 12:38:11, r29, follows | Two bees | 18.2 s, 100%; the next one 4.1 s, 19% | 18.2 s, 100%; the next one 14.5 s, 76% | SAME, then 10.4 s EARLIER | The same |
| 12-23 12:45:28, r30, Runewarden, wizened imp mage | 7,450 of 13,803 on arrival, four denizens | none (Prey) | none (Prey) | SAME | Prey: no step out helps |
| 12-21 11:23:42, r47, Runewarden, pit demon | Seven denizens, then nine | 16.2 s, 98% | 17.3 s, 100%, with the first attack | LEAVES EARLIER by 1.1 s, and before we were entangled for 3 s | Nine came along in 0.15 s |
| 12-19 12:49:49, r42, Bard, dutiful maid | Six denizens, both legs broken, prone | 9.7 s, 100% | 10.7 s, 100% | LEAVES EARLIER by 0.9 s, by the same wall and leap | The wall takes the equilibrium that the leap needs, and then shuts the tumble |
| 12-19 12:49:59, r42, follows | The same room, 10 s later | 13.4 s (tumble nw) | - | UNFAITHFUL: the tumble is already under way in the log | - |
| 12-19 17:37:54, r5, Bard, Delosian guard | Three guards, then five, in a burning room | - | - | UNFAITHFUL from 17:36:46: it flies where live went on foot | Hamstrung, the backflip was refused, and our rule for a burning room kept the hover down (changed 2026-12-24) |
| 12-19 17:38:39, r5, follows | The same guards | 4.9 s, 76% (backflip w) | 4.9 s, 76% (fly) | SAME moment, another way | The same |
| 12-22 09:28:01, r55, Runewarden, Arcadian archer | A tentacle pulled us out of the air at 54%, then 27 s with assassins and archers | after the fall 17.0 s, 16% | after the fall 27.7 s, 54% | LEAVES EARLIER by 10.8 s | They come into the room where we heal |
| 12-22 16:42:39, r76, Runewarden, armoured Stormshaper | Impaled 1.3 s after the arrival, 8,617 in one blow | 5.2 s, 31% (homebound) | 9.0 s, 100%, in the entry | EARLIER by 3.8 s, but the impale comes first | The impale: three of our last five visits had one |
| 12-19 16:46:14, r53, Bard, elite Quisalis assassin | Two assassins, garrotes, paralysis | 9.2 s, 58% (fly) | 9.2 s, 58% (fly) | SAME | Paralysis holds the FLY |
| 12-19 16:46:56, r53, follows; 12-19 16:57:03, r53 | Elementals and assassins, poison | - | - | UNFAITHFUL: the explorer was off, no tower row to compare with | - |

**Right after 09:28:01 and 16:42:39** Righteous Fire saved us; the last deaths came at 09:28:18 and 16:42:51 in the same fights.
**12-19 12:49:49 and 16:46:14 were saves too** (corrected 2026-12-24): the game's fire line of Wrath and Righteousness came 0.48 s and 0.28 s after the slain line (CONFIRMED, our raw
records). The deaths of those two fights are 12:49:59 and 16:46:56. The rows stay, because the blow and the first way out are what they are; `wades.db` no longer counts the two
as deaths (`tools/wade_db.py`, `without_saves`). So four rows of this table are saves.
**Mana (15:22 and 15:27).** v4.7.849 also sends `curing manathreshold 65`. The FOCUSes of 15:22:31.3, 15:27:53.5 and 15:27:55.2 began under that line. If the game keeps to it, our mana stays over half and that blow does not kill: live check 914, UNCHECKED.

**The next causes, counted (15 deaths with a verdict):**

1. **They come along (5):** Wavel twice, the bees twice, the pit demons. All below ripple 50. An earlier step does not end these fights.
2. **Something holds us before the step goes (5):** an impale twice (14:58, 16:42), paralysis, the burning room at 17:38, and our own icewall with both legs broken.
3. **A corrupted priest and a bite of 2.8 s (2).**
4. **One each:** Prey, the opening blows, and company in the room where we heal. Hidden health is the second cause at 14:58.

### The same deaths on the code of v4.7.855

Replayed again on 2026-12-24 for the eleven deaths since 2026-12-21 that a raw record holds: v4.7.849, .853, .854 and .855, the same harness for all four. OURS; one reader. Orders only, as above.

| Death | What changed since v4.7.849 |
|---|---|
| 12-21 11:23, 12-23 12:45, 12-23 13:43 | Nothing: the same orders on all four |
| 12-22 09:28:18, r55 | v4.7.849 ordered the tumble n at 09:28:15.7, 2.6 s before the death. **v4.7.853 and .854 refused it**: "the way out goes back to 1 that did not follow". That one was an assassin who had walked after us and had gone from our room again. Where he stood then is not recorded; at 09:30:15 he was the only one in the room that the tumble goes to. One there is better than the three beside us: v4.7.855 orders it again (09:28:15.6). For a door of our own choice he still counts |
| 12-22 16:42, r76 | A DIAGNOSE earlier (.853); a step that the game ate goes again 0.75 s earlier (.854) |
| 12-23 12:37 and 12:38, r29 | .849 ordered a FLY that never took; .853 leaves by a door |
| 12-23 14:12, r25, Wavel | .854 walks to a room with an open sky from 14:11:40.9, at 85%, 21 s before the death |
| 12-23 14:14, r25, Wavel | .854 orders the one step to the open sky at 14:14:12.0, at 53%, 16.7 s before the death |
| 12-24 14:58, r55 | .854 tumbles 4.4 s before the death |
| 12-24 15:22 and 15:27, r60, priests | .853 garrotes in place of the 2.8 s bite |

A refusal that names denizens must know where they stand NOW. Measured on 12 raw records (a reconstruction, approximate): 575 moments with an occupied room behind us, 11 of them only because of a denizen
that had stood beside us in another room since.

## Is the pull worth its time against three or four that hit softly?

LEVI pulls every room of three and more (one swing, out, wait, in again), whatever they do to us. That is the maintainer's rule (2026-07-26: "continue
hit and run until the room is cleared or below 3 denizens"; 2026-12-14: hit and run "instead of tanking all 4, unless absolutely neccessary"). Measured on
the 13 raw records of 2026-12-21 to 24, 12.7 hours (OURS, one reader, UNCHECKED). "Rate" is the sum of this page. "Margin" is our health at the arrival,
less 2.5 blows of each of them, less 35%.

| Question | Number |
|---|---|
| A crowd that takes 25 to 50% in 10 s | 7 pulled fights: 36 s and 116% of our health lost (medians), 38% of that time in the room. 3 fought on the spot: 14 s, 38% lost. 6 of the 7 pulled ones are the same dirangi |
| Two denizens, never pulled, rate under 75% and margin over 0 | Ripples 1 to 19: 120 fights, lowest health 62%. Ripples 20 to 49: 109 fights, lowest 45%. No death. From ripple 50 on: 66 fights, 6 under 50%, no death |
| Pulled crowds below ripple 50 on the same side of both lines | 15 of 39. On the spot they would have taken about 239 s less, 0.5% of the recorded time: 50 s in ripples 1 to 19, 189 s in 20 to 49 |
| The line at 100% in ripples 1 to 19 | 7 more fights, 7 s |
| Rooms before a death that those lines call soft | None below ripple 50 (16 deaths in the raw records, 15 replay scenarios). One at ripple 55 (2026-12-24 14:55:19: 73%, margin 37) |

**Not in the game's package.** The rule is built and tested on the branch `easycrowd` (`S._easyCrowd`, a setting in percent). It would make LEVI stand
against three or four, so it needs the maintainer's yes, and half a percent of the time is a small price for the rule that we have. Not measured: whether
three on the spot are as safe as two (few such fights are on record).

## Looked at and not built

| Idea | Why not |
|---|---|
| **Step out at once, with no hit** | Three readers, mixed. For it: in rooms of 145% and more below ripple 50 the estimate saves a median 36% of our health (19 rooms). Against it: the opening blows come again on the way back (34 of 49 returns were hit within 0.35 s), a trip with no hit wins no trip back and uses up one of three, and when the crowd follows (6 of 16 exits from such rooms) we stand next door with nobody hurt: 2026-12-23 15:32:34, three robed dwarves, 105% of our health lost in the next 10 s. Refused once before at v4.7.833 (`docs/reviews/rca-deaths-below-50-2026-12-23.md`) |
| **Leave the room for last because the glance names who stands there** (BUILT in v4.7.857, above) | Only this avoids the opening blows. The glance of 13:43:23.377 said "There are 2 massive swamp pythons here." 0.1 s before the step was sent. But a single denizen is described without its name, so the sum is often too low, and the room must be entered in the end. A record in the shadow first (`docs/plans/wade-adaptive-waits.md`) |
| **Price a denizen that can hold us (impale, web, rope, stun) in the hit and run** | It buys next to nothing: we go in with nearly full health, and little of the health lost goes while we are held. Measured on 14 h: [denizen-behaviours.md](denizen-behaviours.md), "A denizen that holds us in the room" |
| **Hold the first attack for up to 0.5 s and then decide** | Right only where even the shortest swing costs a round that we cannot live through: about 6 arrivals in 11 records. Too rare to test |

**Other causes, not solved by this page:** the deaths of 2026-12-23 beside Wavel (a boss that follows every exit), and Prey, under which no exit helps (this page said Prey on the Weak, another affix, which we never met).
