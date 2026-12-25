# Why we die below ripple 50 (2026-12-23)

The maintainer, after the death at ripple 19: "There is no way we should be dying below wade 50 with all of our artefacts, etc. Fix that as a priority."
All numbers are OURS: the wade rows, the decision logs and the raw records of this laptop. One character, so its artefacts and boons are in every number.

## The hard rooms

LEVI prints a sum when we enter: what the denizens here deal in 10 s, in % of our full health (`ataxiaMobs.danger`). 122 such lines, 2026-12-15 to -23:

| Sum in 10 s | Rooms | A death within 30 s |
|---|---|---|
| 100 to 150% | 87 | 2 |
| 150% and more | 35 | 7 rows, 6 deaths |

Rows of one fight taken together, 32 rooms had 150% or more. **6 deaths. In 6 of the 32 a rule of ours said that we must not leave (they follow, Prey, "we already left one room"): 4 of the 6 deaths, and the other two went
to 9% and 45% health.** In the 26 others: 2 deaths.

## The rule that was wrong

"The swarm followed the retreat -- another retreat will not shake them" (v4.7.370, from one death; then 45 s with no way out). Eight raw records, 2026-12-21 to -23, 915 exits under fire:

| Damage in the 4 s before | Next 4 s: stayed | Left | Left, followed in the last 45 s | Left, and they came along this time |
|---|---|---|---|---|
| 4,500 to 7,000 | 2,741 (n 184) | 1,586 (n 116) | 2,156 (n 23) | 4,484 (n 16) |
| 7,000 to 10,000 | 4,233 (n 40) | 1,414 (n 78) | 2,237 (n 20) | 4,210 (n 14) |
| 10,000 and more | 7,601 (n 13) | 1,568 (n 120) | 1,635 (n 27) | 6,459 (n 20) |

After an exit that was followed, the next exit was followed in 18% (n 171), in hard rooms 20% (n 70). Leaving never cost clearly more than staying from 7,000 up, and usually a half or less.
**Built:** `S._roomDeadly` (`mnemosyne/009`): 13% of our full health a second by the blows taken here, or 15% by the known blows (the 150% of the table above).
The two rules that it lifts stood in 3 of the 4 deaths; the 4th was Prey, which it does not lift.

## Theories that the records refuted

- **"Step out before the first swing."** Of the hard rooms, 2 of 10 were deaths when the way out was decided within 1 s, 4 of 22 when later or never. No difference that this number of rooms can show: not built.
- **"Keep walking, then the followers cannot hit us."** They hit as they arrive: the first blow a median of 0.33 s after a follower comes in, about 1,770 damage a second in our first half second.
- **"Run several rooms at once."** n 80, and only 4% followed: too few to say. Not built.

## What the numbers do not say

- The exits were not drawn by lot: LEVI or the player chose them. A room that let us leave can be an easier room at the same damage. The control group (stayed) has the same limit.
- 6 deaths are few. Live check 868 reads the next wades: hard rooms, exits, followed again, deaths.
- **Prey** stays as it was: every denizen tracks us there, and the death at ripple 30 (12:45) is not solved by this rule.
- Leaving does not kill them. A room of 200% still needs a way to win: one at a time, or the burst on the first one.
- The stand rule in shadow (`S._standShadow`) agrees: 59 rooms with a margin over 0, no death; 47 at 0 or under, 3 deaths; one round of 60% of our health or more, 3 deaths in 6.
- An exit into an unexplored room is not told apart from one into a cleared room. Dying fast, LEVI takes either.

## What the first version got wrong (review of c1a475142, one Opus reviewer; all three proved by running the code)

| Finding | Why we missed it | Now |
|---|---|---|
| HIGH: `levi share` let the start of a game line out, player names included | the fix of the first review dropped the capital-letter filter for "two words", and its test used clean names; the recorder writes `~` and 60 characters of the raw line when it knows no source | `D.source` refuses `~` and anything that is not a denizen's name in small letters; the test uses the recorder's shape, and the whole output of our real records was read field by field |
| HIGH: with Roll Hide the escape went back to the denizens that had not followed | "deadly" is asked before "shed", and two guards looked for "shed" by name | `S._deadlyDoorNo` at both guards |
| HIGH: the panic tumble looped between two deadly rooms (the bug of v4.7.482) | the U-turn rule was never asked there; the one-retreat latch, now lifted, was the only guard | the same function refuses the room we just fled |
| MEDIUM: the known blows were measured by another yardstick than the evidence | one line for two numbers: blows taken, and blows if each one hits | 15% for the second, the 150% in 10 s of the table |

**The re-check found two of these fixes still open.** They worked only in a test that set the state by hand: the panic never sets `S._fled`, and the
record of who stayed was written only with Roll Hide. Now `S._noteRetreat` writes `ataxiaTemp.mnemLeftRooms` for every retreat and pull,
`S._stayedIn` reads it, and the room of the last panic (`mnemPanicFrom`) refuses too. The new tests go in through `S.onVitals`.

## The two deaths at ripple 25: a boss who follows (2026-12-23, 14:12:02 and 14:14:28)

Source: our raw record `2026-12-23_125429_Serpent.log` and the decision log of the same wade. Chief Inspector Wavel, ripple 25, Serpent, 11,305 maximum
health in both fights (the 7,576 after 14:14:28 is our health outside the tower).

| Measured | First fight | Second fight |
|---|---|---|
| Length | 28 s | 21 s |
| Health we lost | 29,597 | 23,090 |
| Damage we did | 25,961 in 13 hits over 500 | 13,770 in 8 |
| His health (by GMCP, and by our counted hits at about 56,000 in all) | 100% to about 54% | 79% to about 54% |

- **His attack:** one each 2.04 s (median of 15), 1,142 to 4,120. The arcane glyph is the big one, 2,365 to 4,120 fire or cold, with no line before it.
- **The leaps did not end the fight.** Three leaps, and he was there 1.0, 0.6 and 0.4 s later. From 14:11:34 to 14:11:50 we did 21,842 damage, 1,357 a second. In the
  12 s after, with one leap, one shield tattoo (3.4 s of equilibrium), four bloodshields and a card, 4,119: 343 a second.
- **The bloodshield does not stop the glyph:** 3,414, 4,120 and 3,649 with it up. One cane blow fell on it, and one tick of an affix ate one.
- **The pause gave him his health back:** about 54% to 79% in 125 s, 0.2% a second.
- **An estimate, not a proof:** at 1,357 a second for all of the 28 s the first fight would have taken about 68% of him, so we would still have died once. After 20 s in place of
  125 he would have had about 36%, 15 s of our attack, and we lived 21 s in the second fight.
- **He would have come again.** Nine raw records, we leave with one denizen there and no tumble: a boss came along in 4 of 32 first exits, and in 11 of 11 once he had done it
  (Ironbeard 7, the Wyrm Lord 2, Wavel 2). **Corrected on 2026-12-24:** this count mixed bosses whose CONSIDER says "It will track foes who flee." with the others, and counted exits where the boss
  pushed us. Apart: 9 of 10 of our own exits followed with the line, 0 of 78 within 1.5 s without it (`kb/mechanics/denizen-chase.md`, "The bosses: the line decides").
- **Refuted on the way:** that a leap late in his beat makes him miss an attack (10 cases of one follower, 3 lost one, no pattern).
- **Boons:** none that we held stops fire or cold damage of this size. He "cannot be dealt a critical strike", so our critical boons and paragons did nothing in this fight.
- **Open:** the Serpent's EVADE says that it loses "anyone who may be following you" (AB, 2.00 s of balance). We have no record of it against a denizen. If it holds, it is the real way to rest from a boss who follows.

| Cause | Now |
|---|---|
| A retreat from a boss who follows | `S._loneFollower` refuses it after he was seen to follow once, unless a boon sheds him |
| Then we had no rest at all: the open sky was one step (second fight) and two steps (first fight) away, and nothing looked for it; a drag 88 s before by a constable or a detective, both dead by then, had forbidden flying for the whole ripple | v4.7.854: from 55% health a walk to the open sky and a rest in the air; a drag counts where one of those kinds stands (07-explorer.md, "A boss who follows"). OPEN: whether Wavel drags. In a model of this fight the rest wins 98 of 100 if he cannot, 1 of 100 if he can |
| Shields that he goes through | `ataxiaBasher_bloodshieldUseless`: none after two that let the damage through |
| 120 s of pause against a boss alone | `PAUSE_BOSS`, 20 s; our defences were up 14 s after the rebirth |

### What the first version of these rules got wrong (review of a90b7605d)

| Finding | Why we missed it | Now |
|---|---|---|
| HIGH: any denizen that had stood in a room we left counted as a follower, so it refused a first retreat, also before a lethal hit | the record says who was there, not who came; the evidence was one boss | only the ripple's boss, only after he was seen beside us at a landing; the count above was made for it |
| HIGH, found while we fixed that: the function stood above the flags it reads, so the player's own ESCAPE was refused too | a Lua local that is declared later in the file is a nil global there; no test pressed ESCAPE, and the review read it as exempt | moved below them, and a test presses ESCAPE |
| MEDIUM: an affix's tick that ended a shield counted as his attack, and the count never ended | the hit list gives every hit to the only denizen | only a hit behind his own attack line; each ripple starts again |
| MEDIUM (re-check): a boss who came 3.09 s after our landing counted as proof, and he did not come again (Terias) | our count said "came along" and not how soon; all 11 repeat followers came within 1.04 s | 1.5 s after the landing at most, and never with a dementia room key |
| MEDIUM (re-check): the shield count did not end with the ripple, because only a new shield cleared it and none was raised | our test raised a shield in the new ripple before it asked | the question compares the ripple itself |
| LOW: the game can empty the room list before the slain line (5 of 13 deaths) | the test stubbed the list | an empty list asks when the boss last stood alone with us, 5 s at most |

A full CI run on the first version also failed one older test, which held the old rule: it now tests both sides (`swarm.leaveRate` 0 and default).

## Census: every death below ripple 50 without a replay, against the code of 4.7.858 (2026-12-24)

38 deaths of 2026-12-03 to 12-23, read by seven readers and one second reader (task T147). Those since 2026-12-11 were played again on the code of 4.7.858 (`tools/death_replay.py`), the older
ones were read against the code with the numbers of the logs. A replay shows our orders, never what the game would have answered. All figures are OURS and UNCHECKED by a third reader.

**Result: 12 deaths solved, 23 solved in part, 3 open (12-07 16:48, 12-11 09:51 and 10:17). No death needs a new idea; the same few refusals come back.** Solved: Magi 12-03 (three), 12-04 at ripples 45 and 29 (four), 12-07 at
ripples 40 and 41 (two); Serpent 12-10 17:36:56 and 12-11 14:40; Bard 12-17. "In part" means that today's code acts earlier or with an order that works, and that the fight after it is not proved.

| # | Cause that is left | Deaths | Smallest change | Cost, counted in the decision logs of December below ripple 50 |
|---|---|---|---|---|
| 1 | Two rules keep us in the room when we are nearly dead: "we already left one room" and "the swarm follows every retreat". They give way only at 52% of our health in 4 s or a known sum of 145% in 10 s | 12-07 16:48, 12-11 09:51, 12-19 17:37, 12-21 11:23, 12-23 12:37 | at 45% health or less with two or more here neither refuses; a lethal hit lifts both: **built, next section** | 19 fights had such a refusal, 13 ended in a death within 30 s (counted again below: 16 and 10); so 6 survived rooms get one more retreat. At 55%: 32 fights, 14 deaths |
| 2 | With the explorer off no way out on foot goes | 12-04 13:15, 12-09 15:15, 12-11 10:17, 12-11 14:36 | the same escape under the gate of the shed, at 45% or less | 27 fights, 8 deaths; at 50% or less 8 fights, 3 deaths. LEVI would move a player who walks by hand: **the maintainer decides** |
| 3 | Under the affix Blazing the rest in the air is refused in every room, because its fire prints the line of one burning room | 12-19 17:37, 17:38, perhaps 12-11 10:16 | skip that refusal under the affix | in the air the smoke takes 4.2% of full health, on the ground the fire takes 6.2% (one reading each). Blazing: 61 of 767 ripples, 11 of 47 deaths |
| 4 | A held deadly door is taken when it is the last one, and a door that was walked before is never looked at | 12-04 12:59, 12-23 12:37, 12:38, 12:45 | (a) look at a walked door after a death; (b) wait beside the last one under Prey or on the last life | (a) 0.4 s for each such door, only in 29 of 767 ripples; (b) NOT PROVED that a room gets milder: not before live check 933 |
| 5 | The way out takes too long: a tumble of about 4 s without Acrobat, or a wall of 2.97 s, in a room that takes 12 to 26% a second | 12-04 12:59, 12-07 16:44, 17:05, 12-19 12:49, 12-11 14:36 | a plain step where the tumble is longer than our life; the cost of a wall from the denizen record | not counted |
| 6 | After a tumble that shed them, the residents of the next room count as followers | 12-11 14:35 | only ids that stood in the room we left: **built, next section** | 2 of 79 such picks |
| 7 | A boon that locks us can be claimed by hand with no question (Meathead) | 12-10 15:49, 17:36 | ask once: **built in v4.7.859** (`M.claimHeld`) | 0 of 10 later offers would have asked |
| 8 | A stand behind a shield at 35% or less with the balance away | 12-07 14:07 | not with two or more here | 1 of 43 stands, that death |

Not taken: one more swing before the leap at a nearly dead bee (by its own numbers it does not fire), and `swarm.leaveRate` 11 for 13 (42 more rooms for 1 death). Not understood: the
petrify of 12-09 13:56 (one case) and a tumble that was lost with no line (12-11 14:40).

## Two rules that kept us in the room at low health (2026-12-24, ledger T83)

"We already left one room -- what is in this one we kill" (v4.7.482) and "the swarm follows every retreat" (v4.7.370) gave way only in a deadly room. Fights that were slower, or whose blows had no name yet,
stayed under that line, and we stood at a third of our health and were not let out.

**The count** (OURS, the decision logs of December 2026, below ripple 50, only refusals by one of these two rules, no ripple with Prey, two or more denizens here, our own pets taken out
(`foes=` of the row, else `den=` less the falcon of a Runewarden), rows of one fight taken together):

| Health at the refusal | Fights | A death within 30 s | Survived |
|---|---|---|---|
| 35% and less | 13 | 8 | 5 |
| 40% and less | 15 | 10 | 5 |
| **45% and less** | **16** | **10** | **6** |
| 50% and less | 22 | 10 | 12 |
| 55% and less | 24 | 10 | 14 |
| 45% and less, one denizen or none | 23 | 5 | 18 |

So 45%, and two or more. The census of the same day had 19 fights with 13 deaths at 45%: three of those deaths (12-07 09:50, 12-14 15:37, 12-15 10:06) are rows that say "leaving ALTHOUGH we already left
one room", so LEVI did leave. Not counted here: 37 fights whose ripple is not in `wades.db`, 4 of them at 45% or less with two or more. **Not shown: that the extra way out saves the life.**

| Built (`mnemosyne/009`) | |
|---|---|
| `S._lowCrowd` | below ripple 50, at 45% health or less (`swarm.leaveLow`, a setting with no command; 0 = off) with two or more here, neither rule refuses. Prey, a summoner, a boss who follows, the door to the rest of the swarm and the way back into the room we fled refuse as before |
| Its limit | once in 15 s, from the arrival. In that time we fight, raise the shield or heal where we are, so the same followers cannot walk us from room to room without an attack. The lethal hit shares it where it lifts "the swarm follows every retreat": after a way out by low health one lethal hit still takes us on, after that one neither. Where the game takes no move of ours, the watch gives it up after about 3.5 s, and then the same 15 s. A deadly room has no such pause |
| `S._newlyOut` | when one of these two lets us out: the door to those that did not come along refuses, whatever other rule is named first (arms, recklessness); with no door at all nothing is taken back |
| `S._shieldFirst` | where a last stand can protect us now (at the stand's own line: 35%, or 55% while we hold Echo of Nemuritoaure, or few health points left; nobody here who is known to break or pass a shield, no stand that has just fallen), its shield goes up first, at once, as before. When it is down we leave; before, we fought on. The panic tumble that only this rule allows waits for it too. Never the player's ESCAPE. Nor do we leave from behind a stand's shield that is up; and with `mnem swarm escape off` the whole rule is off |
| `S.ladderFirst` (asked by `basher/001`, `ataxiaBasher_dangerLevel`) | where no shield can protect us, the way out is ordered before our own swing of the same prompt. The basher's round runs first and took the balance, and the way out waited 2.5 s behind it |
| `S._pursuedLift` | one attack as big as our health lifts "the swarm follows every retreat" too, not only "we already left one room". This has no ripple limit: the older half has none either |
| `S._checkPursuit` | after a tumble that shed them, only those count as followers that stood beside us in the room we left |

**The deaths themselves, old code against new** (replays; the first two are in `src_new/tests/replay/scenarios/`):

| Death | Old code | New code | When the balance is back |
|---|---|---|---|
| 12-11 09:51 (ripple 28) | refuses at 09:51:16.276 and stays until the death 8 s later | orders the leap at 16.276, at 5,332 of 16,126 (33%) | 17.594, at 8,915 (55%); the next volley is at 18.389. The leap has 0.8 s |
| 12-07 16:48 (ripple 26) | refuses at 16:48:53.780 | the last stand's shield first, at 3,287 of 10,569 (31%), as he did live | not before the death at 55.839. **This one is not saved,** by a shield or by a leap: our own swing, ordered at 48%, had the balance |
| 12-21 11:23 (ripple 47) | leaves by the deadly room at 11:23:30.720, bound and off balance from then on; refuses at 38.736 | the same; at 38.736 (30%, six here) it orders the leap again | not before the death at 41.467, and entangled from 39.220. **Not saved** |
| 12-19 17:37 (ripple 5) | live the tumble began at 17:36:49.9; the replay refuses at 55.4, 56.7 and 58.8 | the tumble is ordered at 17:36:47.1, at 38%. At 55.4 (40%, three here) the pause refuses; he lived through that moment also live | 55.050, at 40%; the equilibrium at 56.350, at 29% |
| the same fight, one minute later: the death at 17:37:54.4 | refuses at 17:37:47.5 (55%), at 49.508 (36%, five here) and at 51.5 (38%) | orders the way out at 49.508 (this row is read from the raw log: the replay has left the live course by then). A guard here breaks shields, so no shield | 50.953, at 38%: 3.4 s before the death. A Bard's backflip goes at once |
| 12-23 12:37 (ripple 29) | leaves by the deadly room at 12:37:18.6 | the same | nothing changes: 29% at 22.5 with the balance away, 49% at 23.3 with it back |
| 12-11 14:35 (ripple 48) | "the swarm followed the retreat" for three who lived there | that row is gone and the rules let us out at 24% | **Not saved either:** from 14:35:16.3 to the death at 19.279 we were transfixed and blacked out, and no move can run then |

**What it does not do.** A leap needs the balance: from the first refusal to the death there were 2 to 12 s. Of these six deaths the way out has the balance back before the death in two (12-11 09:51, 12-19 17:37). An order that waits for the balance is not taken back when the last denizen dies first (an older gap, the same for every escape).

**The shield or the way out first?** At the stand's line (35% in these fights) the older rules refuse the way out, so the last stand's shield goes up. OURS, the decision logs of December, below ripple 50, two or more here at 15 to 35% health:
16 such stands, a death within 15 s in 10 of them. Eight were ever seen up, and seven of those eight were seen down again after 0.1 to 1.7 s (1.1 s in the middle). So the shield alone does not save us, and it is not useless.
A model of the game round the real code (576 fights of 30 s: two or three here, 27, 33 and 35% health, a loss of 9 to 22% a second, a shield that lasts 1.1 s, 2 s or for good, followers after 0.3, 0.7 or 1 s or never,
the balance up or 1.5 s away; the times of a swing, a touch and a leap are values of the model, UNCHECKED) gave:

| | Deaths | Better than the code before | Worse than the code before |
|---|---|---|---|
| The code before (4.7.859) | 392 | | |
| The way out first | 308 | 369 | 29 |
| **The shield first, and out when it is down (built)** | 310 | 328 | **0** |

And in 1,176 single cases (28 conditions, 7 levels of health, 3 states of the two rules, two and three here) the first shield or way out comes later than before in none, and sooner in 126.
That set missed a fault (the first row of the fifth reader below), because it never crossed Roll Hide with a blow as big as our health and with a swarm that stayed behind the only door. A second set crosses those:
1,792 cases (who stayed, one door or two, how long ago we left, Roll Hide, the blow, both arms out, the stand, the explorer, 7 levels of health from 12 to 44%). First protection: later than before in none, sooner in 154.
First way out: later in none, sooner in 308. On the version before that repair the same set finds 60 and 120 that are later, so it can see the fault.

**What the first versions got wrong** (five readers and two models of the game, 2026-12-24, before it shipped; each has a test in `test_low_and_crowded_2026_12_24.lua`):

| Fault | How it would have shown | Cause |
|---|---|---|
| HIGH: the lethal hit lifted "the swarm follows every retreat" with no pause | two rooms, three followers, a blow as big as our health in each: 19 ways out in 60 s (the old code: 2), and a third of the attacks | the limit was made for one of two new rules |
| The limit was still not counted when the way out went back into the room we fled | the same walk; found by the new test after the first repair | `S._spendExemption` returned for that door before it counted |
| The door to those that did not come along was open when arms or recklessness were named first | back to them at a third of our health | the refusal asked the name of the rule, and only one name is given |
| A last stand's raised shield was left | we stepped out from behind it at 33% | the pause ended while the stand held |
| A 4 s tumble instead of the shield; no shield and no way out at 2,960 of 8,000 health; neither with `mnem swarm escape off` | four seconds beside them, or nothing at all | the last stand waits while a way out is open, and the new rule said "open" where nothing goes at once |
| A leap that the game never takes was ordered without end | no attack for as long as it lasts | the pause started only with an arrival |
| HIGH, in the second version: at 26 to 35% with the balance up our own swing went first and the leap waited 2.5 s behind it, where the code before raised the shield at once | 2.5 s with no shield and no way out at a third of our health | the way out counted as open, so no stand began, and nobody asked whether it goes at once |
| The same in the first 2 s after our first way out had landed | neither the shield nor the way out while they came in behind us | the ladder's own pause of 2 s was not read |
| After a refused leap 10 s with neither attack nor shield | ten seconds of blows | our own clock instead of the watch that already knows when a move is lost |
| The pause needed a second room message after the landing | no pause at all where it did not come | Mudlet raises `gmcp.Room` before `gmcp.Room.Info`; the test raised it after |
| HIGH, fifth reader: with Roll Hide the panic tumble on a lethal hit was refused at the only door, behind which part of the swarm had stayed | we stayed at 18% where the code before tumbled out | the closed door was made for the ladder's way out, and the panic tumble asks the same function. Now only the low health closes it for the panic |
| Fifth reader: with the explorer off the pause never started after a panic tumble | the next way out had no 15 s in front of it | the landing was read only in the part that runs with the explorer on |
| Fifth reader: "we leave when the shield is down, before our next swing" held only because two settings are both 35% | with `panicAt` under `escapeAt`, or with Echo of Nemuritoaure, one swing more in front of the way out | nobody ended the stand before the order was weighed; the panic did it by the way |
| Fifth reader: a second row, "an emergency started 0.0s ago", for the order of the same prompt | a refusal in the log that was none | the order now goes out in the basher's round, and the ladder runs after it on the same prompt |

The lesson: a rule that opens a way out also closes the last stand, which asks `S._retreatBlock`. Test both sides, and test the limit in a model that walks, not with one step.
And before a new rule replaces what an older one did at that moment, compare the two at that moment: what goes out, and how many seconds later.

**The review of the merge with 4.7.860 (2026-12-25).** The branch was reviewed five times on 4.7.859, and the merge had no conflict. Two faults came from how the two sides work together:

| Fault | What it cost | Why it was missed |
|---|---|---|
| HIGH: the low-health way out led into the room where the Magi kite had left the rest of the pack (probe: at 33% from two denizens into five) | a likely death | 4.7.860 keeps who stayed there in the kite's own note (`ataxiaTemp.magiKiteRests`), and `S._deadlyRest` reads `mnemLeftRooms`. The old refusal had hidden that the ladder does not know the note |
| MEDIUM: with Roll Hide a tumble of about 4 s took the place of the `fly` (95 of 25,996 generated states) | about 4 s more beside them; part of the hover repair of 4.7.860 undone | "low" lifts the refusal, and the panic runs before the ladder |

After both repairs the comparison with 4.7.860 in the private copy of the reviewer (25,996 states) had 0 first protections lost and 0 later. The model of a walk had 1,880 deaths against 1,881, so this rule is not proved to save us.
