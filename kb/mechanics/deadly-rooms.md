# Deadly rooms: what the sum of their known blows tells, and what the first swing costs

The sum: for each denizen here, its own usual blow divided by its beat, added up over 10 seconds, as a share of our maximum health.
The blows are our own record of the wades (`denizen-blows.md`); the code is `S._knownDeadly` (`mnemosyne/009`), and its line is 145% in 10 s
(14.5% a second). All numbers here are OURS. **UNCHECKED** marks a count that no second reader made again.

## How often such a room kills

Decision logs of 2026-12-15 to 23, one row for each room for which LEVI's DANGER line printed the sum (112 rooms, all at 100% or more; one reader,
UNCHECKED). A death counts in the 25 s after the line, "low" is the lowest health in the 15 s after it, wherever we stood by then.

| Ripple | Sum in 10 s | Rooms | Deaths | Median low | Under 35% |
|---|---|---|---|---|---|
| 1 to 19 | 100 to 145% | 24 | 0 | 83% | 0 |
| 1 to 19 | 145% or more | 8 | 2 | 85% | 2 |
| 20 to 49 | 100 to 145% | 29 | 1 | 76% | 2 |
| 20 to 49 | 145% or more | 9 | 3 | 46% | 4 |
| 50 and more | 100 to 145% | 29 | 0 | 82% | 2 |
| 50 and more | 145% or more | 13 | 0 | 68% | 1 |

Below ripple 50 that is **5 deaths in 17 rooms at 145% or more, and 1 death in 53 rooms at 100 to 145%.** From ripple 50 on (Runewarden and Serpent with a full set of boons)
the same sum killed nobody. Rooms of this kind come at every ripple: 8 of the 17 stood below ripple 20, where the count rule does not work.

**Limits.** The line misses rooms: the 139% room of 2026-12-14 15:25:38 killed us. A better bar may be ONE known round of 40% of our health or more:
6 arrivals below ripple 50 reached it, and 2 were deaths (UNCHECKED). Six cases are too few to change the line.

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

## Looked at and not built

| Idea | Why not |
|---|---|
| **Step out at once, with no hit** | Three readers, mixed. For it: in rooms of 145% and more below ripple 50 the estimate saves a median 36% of our health (19 rooms). Against it: the opening blows come again on the way back (34 of 49 returns were hit within 0.35 s), a trip with no hit wins no trip back and uses up one of three, and when the crowd follows (6 of 16 exits from such rooms) we stand next door with nobody hurt: 2026-12-23 15:32:34, three robed dwarves, 105% of our health lost in the next 10 s. Refused once before at v4.7.833 (`docs/reviews/rca-deaths-below-50-2026-12-23.md`) |
| **Leave the room for last because the glance names who stands there** | Only this avoids the opening blows. The glance of 13:43:23.377 said "There are 2 massive swamp pythons here." 0.1 s before the step was sent. But a single denizen is described without its name, so the sum is often too low, and the room must be entered in the end. A record in the shadow first (`docs/plans/wade-adaptive-waits.md`) |
| **Price a denizen that can hold us (impale, web, rope, stun) in the hit and run** | It buys next to nothing: we go in with nearly full health, and little of the health lost goes while we are held. Measured on 14 h: [denizen-behaviours.md](denizen-behaviours.md), "A denizen that holds us in the room" |
| **Hold the first attack for up to 0.5 s and then decide** | Right only where even the shortest swing costs a round that we cannot live through: about 6 arrivals in 11 records. Too rare to test |

**Other causes, not solved by this page:** the deaths of 2026-12-23 beside Wavel (a boss that follows every exit), and Prey, under which no exit helps (this page said Prey on the Weak, another affix, which we never met).
