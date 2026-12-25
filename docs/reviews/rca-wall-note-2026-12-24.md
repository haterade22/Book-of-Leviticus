# RCA: the wall note of T123 (2026-12-24)

The change: the room's own item list takes back our note of an icewall that is not there (`S._wallNoteCheck`, `mnemosyne/009`). Review: tier 1, one
Opus reviewer with five checklists, on commit fe38288bb, before the push. No player had this code.

| # | Severity | What was wrong | Why it was missed | What prevents it |
|---|---|---|---|---|
| 1 | HIGH | A later trip of a hit and run (in, hit, out) ordered a NEW icewall: 2.97 s of equilibrium more among four denizens, and nothing priced it. The price (`S._wallCostWhy`) is asked only when a cycle starts; until then the false note itself kept the later trips from ordering a wall | I listed every reader of the note and asked "is it still right to leap or to walk?". I did not ask what the note had PREVENTED: `S._escapeCmds` orders a wall when there is no note. The rule "a wrong value can hold up something else" was not on my list | `S.newWall`: a trip raises no new wall, except with Maklak's Promise at the price of those in the room; tests 1c in `test_hit_and_run_crowd_2026_12_14.lua` |
| 2 | MEDIUM | The order in a hit and run's entry is written next door, so its time is before the arrival, and the check took it for a note of an earlier visit | The rule "this visit's order is not judged" was written with the first step out in mind, where the order comes after the arrival | `S._hitRun.inHitAt` in `S._wallNoteCheck`; a test |
| 3 | MEDIUM | Seven guards had no test that fails without them, among them the match of the room | My break-backs covered the guards that I had thought about while I wrote them, not each condition of the line | Six more tests; each condition was taken out once |

## The second review (one Opus reviewer, on the fix and on `levi share`, commit 895c4cb16)

No HIGH. All eight findings were read at their source, and all are fixed with a test that fails without the fix. How often, in the 12 raw wade records of 2026-12-21 to
12-24 (OURS, UNCHECKED): 4 and 5 never (Maklak's Promise was held once, from ripple 22 on, and no wall was priced out there). 6 in 2 of 34 orders. One of them was with the
boon (2026-12-23 14:10:11.740, ripple 25): stupidity ate the wall and the leap, the re-send leapt alone, the note stayed, and the denizen that "Maklak's Promise sheds"
stood beside us 0.28 s after the landing.

| # | Severity | What was wrong | What prevents it |
|---|---|---|---|
| 4 | MEDIUM, from the fix of 1 | With Maklak's Promise one trip that was too dear set the mode to "pull" for the rest of the cycle, and `S._hitRunGoIn` still counted on the wall: a swarm that follows would have come along on each later trip | Each trip decides the mode anew (`S._hitRunEntry`) |
| 5 | MEDIUM, from the fix of 1 | A pull that began behind a standing wall got no new one with Maklak's Promise when that wall went before our hit | `S._beginPull` asks the boon and the price there too |
| 6 | MEDIUM, older | Our own `cq all` deleted the order of a wall, and the note stayed: an escape under Prey leapt with nothing behind it; a lost entry went in again as two leaps; with a broken leg an escape took an unexplored door | `S._forgetUnraised`, at each place that deletes or replaces the order |
| 7 | LOW, older | Asked from next door, the price read the greaters, the boss and the ice of the wrong room | The three questions take the denizens that we saw in there |
| 8 | LOW | `levi share`: a denizen named after a player vouched for that name in small letters; a boss with "the" lost his hits. Five broken checks of `publish_public.py` passed its tests, which compared a part of each command | `D.denizens`; the tests compare whole command lines |

4 and 5 come from one habit: the fix of 1 was written for the case without the boon, and its exception for the boon got one test, the easy one.

## The third review (one Opus reviewer, on the fix of 4 to 7, commit 57d080c11)

No HIGH. All five were read at their source and are fixed, each with a test that fails without the fix. How often: not counted; no player had this code.

| # | Severity | What was wrong | What prevents it |
|---|---|---|---|
| 9 | MEDIUM, from the fix of 6 | Our vitals come before the text of the same packet, so the queue can have raised the wall when we "delete" its order. The wall's line put the note back, but not the move: a Bard's backflip went at his own wall | The drop is remembered as in `S._dropPullWall`, and `S.onIcewall` sends the move that crosses a wall |
| 10 | MEDIUM, from the fix of 6 | The room's own line `An icewall is here` did not vouch for the wall | `S.wallSeenAt` against the time of the order |
| 11 | MEDIUM, from the fix of 4 | The mode stayed "wall" after its order was lost: the way back in was a leap (1.0 s of balance among them) where a walk goes | `S._leapsIn` asks for a noted wall |
| 12 | LOW, plausible | A whole entry that runs in one tick raises the wall while our map is still next door: the note went to the wrong room | The order knows its room (`S.wallOrder`) |
| 13 | LOW | An entry that cannot be one alias sends nothing, and it left the note and the mode of a wall | `S._unorderWall`, and the mode goes back |

9 was in the code since 2026-12-14 for one path (`S._dropPullWall` and its comment "THE RACE"), and my new path beside it did the same deletion without it. The rule: a
second place that takes back an order needs everything that the first one does.

## The fourth review (one Opus reviewer, on the fix of 9 to 13, commit 1b54db286)

No HIGH. All four are fixed, each with a test that fails without the fix.

| # | Severity | What was wrong | What prevents it |
|---|---|---|---|
| 14 | MEDIUM, from the fix of 6 | "Running queued ... LVMOVE" counted as proof of the wall. Stupidity or a stun eats the `point` behind that line, and a hit in front of it can still hold it | Only the wall's own line ends the order; every deletion, and the way back in, takes the note of an order with no line |
| 15 | MEDIUM, from the fix of 12 | A step in that was refused runs the hit and the `point` next door: the wall there was noted in the swarm's room | The exits line of that room must have come first (`S.onEntryExits`) |
| 16 | LOW | The correction did not ask whether the waiting move takes the walled door | `S.onIcewall` compares the direction |
| 17 | LOW | An entry that failed could take back the note of an older order | It takes back its own order only |
| 18 | MEDIUM, older than T123 (fifth review, after the merge of the last batch) | From the landing until the way back in an order with no line was still a wall: we waited next door 8 s "behind our wall" and not 2 s | `S._enterFunnel` ends the order: the line comes 2.2 s and more before the next room (28 of 28, OURS) |
| 19 | LOW | Two roads into "idle" (`S._moveCannotGo`, a reload) kept the order, and the next pull leapt with nothing behind it | Both end it |
| 20 | LOW | "There is already a wall present" in a third room (the player's own wall) went to our order; and the end of an order took the note of another wall in that room | The room and the direction are compared |
| 21 | LOW | The entry of a hit and run asked only the swarm room's side of the door for a wall | It asks both sides (`S._wallOnDoor`) |

The same review held it possible that a wall rises without its line (a blackout). In the 12 raw records it never did: 28 `Items.Add` of "a large wall of ice", 28 lines within 19 ms.
Open, LOW: a kill line that comes before the `Room.Info` of the step in would place the dead one next door (`S.onSlain`, 42 kill lines within 60 ms before a room change in the 12
records, most of them the end of a ripple; none looked at as such a case).

## The sixth review (three Opus reviewers and three that tried to refute them, on 4.7.854 and the last batch together)

No HIGH. All ten findings were confirmed, three of them the same one (22). All are fixed, each with a test that fails without the fix (15 conditions, each taken out once).

| # | Severity | What was wrong | What prevents it |
|---|---|---|---|
| 22 | MEDIUM, the fix of 18 was half of it | A step out that is sent again (`S._tacticalGo`; since 4.7.854 already after 0.35 s) takes the order before we land. So the landing found no order, and the 8 s stayed | `S._enterFunnel` asks for the wall itself (`S._wallBehindUs`: a note on either side of our door), not whether it took a note just now |
| 23 | MEDIUM, 4.7.854 | A wall that was only ordered shut the door to the open sky: the rest in the air waited for the escape line and did not start at 55% | `S._wallOnlyOrdered` in `034_Sky_Rest.lua` |
| 24 | LOW, from both together | The wall rose after all behind our step to the open sky: the "move that crosses it" was a walk into it | `S._skyVerb` keeps the jump when a wall of ours stands on that door |
| 25 | LOW, from the fix of 20 | "There is already a wall present" is read when the map has us next door already (a refused `point` costs no equilibrium, so the leap runs in the same tick): the wall was noted there, and the true note went at the landing | `S.onWallStands` writes the note of the order's own room |
| 26 | LOW, the fix of 19 was half of it | A load ended the order and left its note, which nothing could take back then | `S._endWallOrder`, at the load and after the save merges back |
| 27 | LOW, from the fix of 21 | A wall noted only on our side: the entry leapt in, and its step out was a plain walk into the same wall | `S._hitRunEntry` makes that step a jump too, for a wall on this door only: a jump waits for the balance of the hit |

22, 26 and 27 are one habit: the fix went to the place that the finding named, and I did not ask what the other half of the same road does (the re-send before the landing, the
note beside the order, the step out behind the step in).

## The seventh review (two Opus reviewers and two that tried to refute them, on the fix of 22 to 27, commit d9ca34d8e)

No HIGH. All three were confirmed and are fixed, each with a test that fails without the fix (10 conditions). How often: not counted.

| # | Severity | What was wrong | What prevents it |
|---|---|---|---|
| 28 | MEDIUM, from the fix of 24 | With Roll Hide the step to the open sky became a tumble (about 4 s beside the boss) when our wall rose after all: the new line returned before the rule that turns that tumble into a leap | The wall only rules out the walk; the rule for the tumble runs after it |
| 29 | MEDIUM, older | The panic tumble of Roll Hide asks for its door before the reset takes the order back: at 15% health the cleared door had an order on it, and the tumble went into an unexplored room | `S._wallStands`: every reader that picks a door asks for a wall that stands, and an order is none |
| 30 | LOW, older | The same in `S._backDir` and `S._clearedDoor`: with a broken leg the disengage said "no route out" | The same reader |

29 and 30 are the finding 23 once more: I had corrected one reader of the note (the way to the sky) and not looked for the others that ask the same question.

## The eighth review (one Opus reviewer and one that tried to refute it, on the fix of 28 to 30, commit e49e34834)

No HIGH, and the refuter held that none blocks a release. All five were confirmed and are fixed, each with a test that fails without the fix (12 conditions). How often: not
counted; 31 and 33 need the `point` to run in the one round trip before our `cq all`.

| # | Severity | What was wrong | What prevents it |
|---|---|---|---|
| 31 | MEDIUM, from the fix of 29 | Roll Hide's panic is a plain STEP from a boss alone, a priest or the basilisk. It now goes at the door with the order on it, and when the wall rose after all nothing corrected it: four walks into our own wall, about 5 s | `S.onIcewall` lets that step's own re-send make it the tumble, which crosses a wall |
| 32 | MEDIUM, from the fix of 30 | The door was chosen by `S._wallStands`, the verb by the raw note: "leap" with a broken leg, where the escape sends the tumble. The transfix alarm counts the 4 s of that tumble, and it stayed silent | `S.moveVerb` asks `S._wallStands` too |
| 33 | LOW, from 24 and 28 | With a broken leg or hamstrung the step to the open sky became a leap over the risen wall, which the game refuses | A hurt leg takes the tumble there |
| 34 | LOW, 4.7.854 | A step to the open sky that slipped on ice went again as the same walk (129 of 176 walks on ice slipped, OURS) | On ice it is the tumble (51 of 51 landed, OURS) |
| 35 | LOW, older | The Magi's kite found no room next door behind a wall that was only ordered | `K.outDir` asks `S._wallStands` |

32 is the pattern again: two questions about one wall (which door, which verb) must read one answer. Now `S._wallStands` is that answer for the door, the verb and the kite; only
`S._escapeCmds`, which writes the order, and the readers that ask what a tactic did (the chase record, the price of a hit and run) read `S.wallRaised`.

## The review of the merge with 4.7.855 and of the Monk branch (two Opus reviewers and two that tried to refute them, commit 407e96d2f)

No HIGH after the refuters (one HIGH became MEDIUM), none blocks a release. How often: not counted.

| # | Severity | What was wrong | What was done |
|---|---|---|---|
| 36 | MEDIUM, from the Monk branch | A Monk whose pull went out without a form kept `adopt rain form` as the hit of the hit and run: up to 11 trips into the room with no blow | `S.decorate` keeps no such hit; a test |
| 37 | MEDIUM, older | A kill in another room gives our target's id, not the dead one's. With the target beside us the living one went off the records, the dead one stayed, and the way out was refused for "1 that did not follow" | NOT BUILT. `S._awayVictim` (the one of that kind whom we left) was built and taken out again before the release (rows 41 to 47). Measured for T142: 168 decision logs hold one refusal for "did not follow", and none of the 31 kills did a captured harm to a way out |
| 38 | LOW, from the Monk branch | The decision log named a combo for the round that only adopts a form | No pick for it; a test |
| 39 | LOW, older, OPEN | A nightmare that takes the place of the last one left in a room is not counted there: the room ranks as cleared | Not changed: as a way out of a crowd one nightmare is the better side, and as a door of our choice it was not measured. The comment at `S.onSpawnFormed` says it |
| 40 | LOW, UNSURE | With no `Form` row at all a Monk cannot be told from Tekura, and LEVI holds | Live check 953 asks for that row after a login |

37 was in front of the three reviews of "LEVI knows who died": they asked for the kill in our own room, where the corpse has a number, and the other room had its own trigger.

## The reader of that last correction (one Opus reviewer, commits 9ffb0d92e and 44c5655c7; each finding read again in our raw records)

No CRITICAL and no HIGH. All are about row 37's fix or beside it.

| # | Severity | What was wrong | What was done |
|---|---|---|---|
| 41 | MEDIUM | A target of another kind next door was still taken for the dead one when two of the dead one's kind, or none, were on record. OURS, 2026-12-22 16:20:58.206: a ghost died, and the living priest went off the records | Not built, with 37 |
| 42 | MEDIUM, NEW with row 37's fix | The short line comes also for one on the ground below us while we fly (OURS, 2026-12-22 09:57:57.737). A namesake in another room went off the records for him | Gone with 37's fix |
| 43 | MEDIUM, older | The hit and run does not hear of such a kill: the next way in is aimed at the dead one (OURS, 2026-12-23 15:17:32 to :35), one trip with no blow | Built for T142: `S._hitRunSlain`. It cost most of all: after 17 of 31 such kills a way in went out with a blow at the dead one, 114 s in 15.2 h of raw records (OURS, counted once by hand) |
| 44 | MEDIUM, older, PLAUSIBLE, OPEN | A kept Shikudo combo belongs to one form, and the next way in can send it in another | To the readiness check of the Monk (T140) |
| 45 | LOW, older | "You have slain the corpse of a disfigured ghost." counted as one more kill | Trigger 144 leaves it out; a test |
| 46 | MEDIUM, NEW with row 37's fix | An escape's mark counts down only for our target's id (`rec.leftId`), which on main every such kill carried. With the right id the count stayed, and an emptied room ranked behind an unexplored one | Gone with 37's fix |
| 47 | LOW, NEW with row 37's fix | A follower who died below us in the air was right by his number, but a nightmare from that kill was placed in the room we had left | Gone with 37's fix |

**The decision.** The fix of 37 was corrected once (branch `awaykill`, 44c5655c7) and read again: 41, 42 and 45 were right, 46 and 47 were new. It changes the answer for 2 of 32 recorded kills
and brought three new faults in two readings, so v4.7.856 goes out with the behaviour of 4.7.855 here, and T142 builds it with the count, the place and the way in together.

How often: our 13 raw records of 2026-12-21 to -24 hold 32 short lines; in 30 of them our target was of the dead one's kind (OURS). Row 37's fix put the namesake
elsewhere before our own target, against those numbers. **The lesson:** count the captured cases before you write the rule, not after the reader asks; and before you correct
a wrong value, find who lives by it (the count of 46 was right only because the id was always our target's).

## The pattern behind 4 to 17

Three of the four fixes brought new faults, all in one place: a belief about the wall, derived from what WE sent or from the queue's own report. The fourth fix takes the game's line as
the only proof, and it is shorter than the third one. The trap sheet has the rule ("The game line is the authority"); I read it for the note, not for the order behind the note.

## What the whole suite found after the four reviews

Two tests of the last stand (`test_swarm_death_2026_11_30.lua`, "no way out: the shield") failed from the fix of 6 on. The code was right and the tests were not: their "no way out"
was a wall that an earlier test of the file had ordered and that nothing had raised, the very note that T123 takes back. Run alone they fail on 4.7.852 too. They now say the shut
door themselves. I had run the 29 test files that a grep for the wall found, after each fix, and called that enough; this file names no wall. After a change of `mnemosyne/009` the
whole suite runs (135 s), not a selection. It happened again after the fifth review: two tests outside my selection failed in the full check, both because they raised a wall without
the game's line.

## Why each checklist missed this

It did not: all three came from the checklists (state 1, 4, 6, 8 and 10; tests-and-tools), before the push. The author's own pass missed them.

**The lesson:** before you remove a false belief, list what it kept from happening, not only who reads it.
