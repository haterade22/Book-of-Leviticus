# Root cause: the Magi kite stood for a second cast, 2026-12-24

The readiness check of a Magi before the maintainer plays one in the tower again (board q43). The class last waded on 2026-12-03 to 12-07 (4 wades, versions 4.7.584 to 4.7.618, 12 deaths, all below ripple 50: OURS).
Four readers (kite and escapes, the round, setup and data, rescues), each with a second reader who tried to refute by running the real code. Fifteen faults confirmed, one refuted. No raw record holds a Magi, so none of
these is laid to one of the 12 deaths; each was shown by a probe through the real functions. Fixed in v4.7.860.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | CRITICAL | A kite that starts while a pull's step out is queued resets the swarm, and the reset deletes that step. Its note stayed for 8 s and held every round: nobody moved and nobody hit, under the escape line. Then the hammer went again | The two were tested apart: the pull with other classes, the kite from an idle swarm | `K.start` forgets the note after its reset; test |
| 2 | HIGH | A start on the health line did not ask whether this visit's cast was out. It waited 4.69 s for that equilibrium, cast again and waited 4.69 s more | The one-cast rule of 2026-12-04 was built for a hot room only (`if hot`) | The same question for both; with equilibrium up the cast still goes first |
| 3 | HIGH | In the cast phase nothing asked for dying fast. At 10% health (2,000, the panic floor is 3,000) a stormhammer still went, into a room that `K.healthPermits` would not let us enter | While the kite runs `S.onVitals` returns after it, and the danger level answers `attack`: each guard of the ordinary path was switched off, and one of them (the lethal hit) was put back. A comment said that the kite "never runs while dying fast" | `mustLeave` at the start and in the cast phase; test |
| 4 | HIGH | The kite stepped back into the rest of the pack: after a pull that two of five followed, the reset made the swarm room read as cleared | Its door was chosen by one question ("is it cleared?"), and the reset throws away the answer | `S._stayedLately` and the kite's own note of its fight room; test |
| 5 | MEDIUM, HIGH with Dead Breath | The belch and Death Stare went before the kite's cast, and their lines did not step us out: 8.09 s in a room that is rated deadly for two casts | The riders were checked against the ladder's escapes (`ataxia_escapeOwnsEq`), which answers "nobody" while a kite runs | Their landing lines are cast lines; the soulstorm waits |
| 6 | MEDIUM | A kept stormhammer was lost when the first of its three targets died, and with the others dead it went at one denizen | The re-aim (v4.7.849) knows texts with one denizen | Counted again at each way in |
| 7 | MEDIUM | The pull hit staffcast into a shield that we knew was up | The kite's hit had the answer, the pull's copy had not | The same answer; alone, the erode |
| 8 | MEDIUM | The kite stepped out from a boss alone who comes along | The rule of v4.7.854 was put into the ladder only | Asked in `K.wanted` too |
| 9 | LOW | The class cure of a lock pair, the wand of reflection, the Hot Springs heal in three of the four waits next door, casts with too little mana | One line each | One test each |
| 10 | LOW (data) | No row for a Magi in the MOB DAMAGE table and in `tools/minmax_db.py`: his attacks cost equilibrium, and only `Balance used` closed one. Hellfumes counted as no attack in the wade log. The four Evocation boons had no class row in the advice | Written while other classes were played | `D.onUsed`, `EQ_COST`, `costBeforeHit`, `class-synergy.json`, the categories of eight Magi boons in the seed; tests |

**Refuted:** "the battlerage is lost in rebuilds" (it needs the bash alias, which is off for this class).

## What the review of the fixes found

Two readers and two refuters on the finished branch, before its release. Nothing of this table went out.

| # | Severity | The fault in the fix | Why the tests passed | Now |
|---|---|---|---|---|
| a | HIGH | Fix 4 refused the room with "some stayed" also when the ladder had spent its one retreat, and the landing that writes "some stayed" is the one that spends it. Two here, one there: nobody moved us, and the kite cast from 34% to 7% health | The test for "no other door" stood in a room with a live ladder | With the retreat spent and fewer there than here it is the last choice, once the swarm is out of its funnel; test, one of them through a real pull |
| b | MEDIUM | Fix 6 counted from `hr.seen`, which has our own ashbeast in it: the stormhammer's third target, or the surge's second | The fixture filled `seen` and `names` by hand, with the ashbeast in `names`; the real note leaves it out there | It counts from `names`, and the test fills the room through `S._hitRunNoteRoom` |
| c | MEDIUM | The erode of fix 7 stayed the kept hit. With no bare swing in the last 120 s it went in at each way, at a denizen with no shield | Every test had a last swing | With no shield up it is the staffcast (`noManaFor`) |
| d | LOW | Fix 3 took us out again when we came back in just above the panic floor: one blow, and no cast | The test had 20,000 maximum health, where the floor is 15% | We wait next door for one blow above the floor; tests at 8,900 and 7,400 |
| e | LOW | The hold of the lock pair stood also under peace, which kept the cast itself back | No test had such an affliction | One helper for both cures |
| f | LOW | After the wand's step out, its wait for 70% health held the cast of the next visit | The test looked at the step only, and at 9% health, where the kite has left before the wand is asked | The wait ends with the step; the test runs the whole attack at 23% |
| g | MEDIUM | For the advice, extra points for Hot Springs as a heal were pushed down again by any boon with resistance in the same offer. The cause was one level lower: the seed had no category for it, and our recorded library has it (Defence) | The test had two boons in the offer | The points are gone, the category is in the seed; the test offers a third boon |

## What the second read found

One reader and one refuter for each half of the corrections above. Again nothing of it went out. The pattern of both rounds: a correction for one state (few here, 20,000 health, a kite that runs) was written as if it held in each.

| # | Severity | The fault in the correction | Now |
|---|---|---|---|
| h | MEDIUM | (a) counted heads only: the one behind the door had given a blow of 7,000 and we had 6,000 | Such a door stays refused (the kite's own old room: r) |
| i | MEDIUM | (a) sent us to one who had stayed; he counted as a follower, the way back from one to two was free, and there the kite ended for 45 s with a pursuit that nobody had made | Only who stood in the room that we left has followed; the way back needs fewer there too (corrected: p, q) |
| k | MEDIUM | (d) waited for the bare floor of 3,000: with 5,000 maximum health and a blow of 2,100 that was 28.5 s at full health for each cast | The lower of the floor and the escape line |
| l | LOW | (d) was next door only: from the air we landed into the same blow | One helper for both |
| m | LOW | A long wait used up the 20 s that a bound prompt gets, and the kite ended | The 20 s run from the end of the waits |
| n | LOW | (e) let the bloodboil go in a web too, where the game refuses it | Under peace only |
| o | LOW | (f) looked at the moment of pointing only: a kite that started during the wait stood in the fight room and never cast. And its `cq all` came behind the point | It leaves then too; off balance the step goes first |

## What the next three reads and the whole suite found

One reader for the corrections h to o (points p to u), one for p to u (points v to y), one for v to y (points z to ab), each point shown by a probe. Nearly all sit in one rule: the door back to the room where the rest of them stand.

| # | Severity | The fault in the correction | Now |
|---|---|---|---|
| p | MEDIUM | (i) refused the kite's own old room with as many there as here. The ladder still had its one retreat, knew nothing of them, leapt through that same door on the next prompt and spent the retreat; the kite was in its cooldown | While the ladder would take that door the kite takes it itself |
| q | MEDIUM | The same with the retreat spent, two here and two there: we stood at 34% health and sent nothing for 6 s. The version before stepped out | As many there as here is allowed; more is not |
| r | MEDIUM | (h) laid a blow of that room on the one who stayed there, also when a follower beside us had given it | For the kite's own old room only a kind that is in there and not here, with a known blow over our health |
| s | MEDIUM | (i) does not count one who comes after the settle time, so two rooms with somebody in each had no end: ten cycles in the probe | Three landings in a row beside somebody end the kite |
| t | LOW | Who stood with us was noted when the step was ordered, up to 4.69 s before it went | The note is refreshed until we leave |
| u | LOW | Older: with health 0 in a blackout the kite's clock stepped back in | It waits, 20 s at most |
| v | HIGH | (p) held at each health. The ladder leaves at or under the escape line only: at 60% the kite stepped from two into four, where the ladder sends nothing | The rule of (p) holds at that line or when we die fast |
| w | MEDIUM | Older: the note of who stayed lay on the kite and ended with it. 10 s later the next kite read the same door as a cleared room | The note is kept for each room, for 120 s of this ripple; a kill takes its id off |
| x | LOW | (u) counted its 20 s from the arrival, so after a long wait it did not hold | From the first look without a reading |
| y | LOW | (t) could take the next room's list, which comes just before that room's `Room.Info` | Not from a list younger than 0.25 s |
| z | MEDIUM | (w) kept the note also when we stood in that room again with no kite: three had walked away, the room was empty, and for the rest of the 120 s it was no way out | The room's own proven list ends the note, on every prompt |
| aa | MEDIUM | The same old note outvoted the count of a later pull out of that room: from two into four | As z |
| ab | LOW | (v) read the health again, and a kite's start decides on the prompt's own reading | The reading is handed on |

**The review of the merged release (2026-12-25) found one more HIGH, in the correction of "no 8 s of standing still".** When the kite starts, it deletes the pull's queued step and, since that correction, the note of that retreat too. But a walk on a hurt
leg or on frozen ground ("You slowly hobble south.") is no queue entry any more: it lands 0.8 to 1.4 s later. Without the note the ladder next door saw a retreat to spend, and at 34% health it ordered the way back into the pack. `K.start` now reads the
move watch before the reset and keeps the note while such a walk is under way (two tests, one for each line). The finder's own first fix, no kite during the walk, was refuted by a run: the prompt then falls through to the ladder, which orders a second
step out. Not proved: that the game ends a hobble after our `cq all`. **Lesson:** "taken back" is true only of what still waits in the queue. Before a note is deleted together with a queued move, ask whether that move has left the queue.

The same review: `S._exitRank` calls every walked room "cleared", also one that the new look through walked doors keeps shut, so the ladder, the panic and the Magi kite can take the door of the bees while another one is free (MEDIUM, as in 4.7.859, which had
no look). **Not repaired in 4.7.860.** Three repairs were built and each reader refuted one: a rank of its own made the ESCAPE button refuse the only door; a preference made the panic pick a door that its caller refuses (nothing went out); the last one still lost
the way out in 351 of 518,032 generated cases against 4.7.859 (one harness, UNCHECKED by a second reader). The doors are as reviewed before; the work is on the branch `lookdoor` (385d277fa). **Lessons:** a new value in a scale that others compare with
`== 1` is a refusal at each of those places. A chooser and the caller that may refuse its choice must ask ONE shared function, or the choice ends in nothing: that comes first, then the preference.

**The full check found what the reader found too:** the guard "no round without a target" ([R] in `bash room` leaves none) stood in `ataxiaBasher_attack`, above the wand, the Maran barrier and the holds that carry a rescue; 33 old tests failed. It sits in
`ataxiaBasher_assembleAttack` now, below them, and only after [R].

**Known, not repaired (LOW):** a slow walk that never lands would hold the kite's cast up to 8 s, as in 4.7.859; of 11 recorded slow lines all 11 landed (`kb/mechanics/walls-and-jumps.md`).

**The whole suite found what 70 chosen test files did not:** a Bard test that came to main in the meantime played our balance line through trigger 825, which no longer closes an attack's round. The test plays trigger curing_bals/014 now, as the client does. Five new Magi
tests leaned on the table that basher/008 makes; their world makes it now.

**The first cut of fix 3 was wrong, and an old test found it.** It asked `S._panicHpHit`. The panic percentage has the same default as the escape line (35%), so the kite would never have cast under it. The code says so itself, above
`S._dyingFastHpFloor`. The first cut of the mana test sat in the shared `ataxia_manaMaySpend` and took a Dragon's blast away; it is a Magi's helper now.

**Lesson.** A module that takes the prompt from another one takes its duties too: `.claude/AGENTS.md`, "Who takes the prompt takes its duties".

**Open:** the one-cast test counts a stormhammer as one round of their attacks, and it is 1.9 to 3.1 (a question for the maintainer: it touches his rule of three). Live checks 976 to 978. The cast lines of gust and flood are not captured.
