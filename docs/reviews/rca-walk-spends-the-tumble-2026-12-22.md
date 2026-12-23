# Root cause: a walk spent the Roll Hide tumble, in the first cut of v4.7.814, 2026-12-22

The change was the branch `walk-out`: with Roll Hide a pull walks out, so that the denizens follow, and only an escape
tumbles. One reviewer (Opus) read it before the push and confirmed the fault with a probe on the real files. It reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The landing of a pull spends the one retreat (`S._noteLanding`), and a crowd that followed stamps `S.pursuedAt`. While the step out was always the tumble, we stood alone after it, so neither mattered. After a walk they follow as planned, and then `S.panicTumbleReady` ("we already left one room") and `S._retreatBlock` ("the swarm follows every retreat") both refused with the boon in hand. In the probe, three that hit for 1500 kept us there at 52%, 36% and 30% | The author changed what the step out IS and listed the readers of the step out, not the readers of its landing. The new tests ended at the landing: none followed a walk into a losing fight. Before the change "we left" and "we shed them" were one fact, and the latch stood for both | `S._tumbleUnused` (`mnemosyne/009`): a pull's landing without a tumble leaves one tumble for that room. Tests in `test_hit_and_run_2026_12_01.lua`: "at the panic floor the tumble is still ours, once", "the ladder's escape goes too, and it is a tumble", and the five cases in which it is not ours. Each part of the fix was taken out once, and a test failed |

| 2 | HIGH | `S._escaping` stayed set after an escape that healed in its funnel room, and the first fix of fault 1 read it ("an escape's landing gives no tumble"). So the next pull lost its tumble again | The author read where the flag is set and assumed that each end of an escape clears it. The funnel's end did not | `S._enterFunnel`, `S._beginPull` and `S._hitRunGoIn` clear it. Test: "an escape that healed in its funnel room does not take the tumble from the next pull" |
| 3 | HIGH | A landed retreat that is not judged yet (1.5 to 4 s) is not overwritten, so the tumble of a panic in that time had no record of its own. `S._retreatInFlight` said no, the recovery ended on the company, and the next attack could delete the queued tumble | The tests let more than 4 s pass between the landing and the panic | `S._spendExemption` drops the judged record. Test: "a panic soon after the landing keeps its hold until the tumble goes" |
| 4 | HIGH | When only some of them followed and the room had one door, the tumble went back in to the rest | The test had all of them follow, so the room behind the door was empty | `S._doorToTheRest` with `S._trackLeft`. Test: "only some followed: no tumble back to the rest; a cleared room next door is a way out". The count is kept with the walk: `S.peakFollowers` is cleared by the reset that `S.disengage` makes before it asks for the door, which the author's own test found |
| 5 | HIGH | After the first icewall of a room the step out and the ladder's escape leapt over it, and with Roll Hide a leap sheds nobody. New with the icewall beside the boon | `S.moveVerb` and `S._escapeCmds` ask for the standing wall first; the author kept that order from the time when the boon raised no wall | Both ask first whether we must shed them. With Maklak's Promise the wall holds them and is leapt. Test: "indoors a pull walls the door and leaps it; ..." |
| 6 | HIGH | The count of those left behind was a number: a denizen that our own hit killed counted as left (the tumble was refused with nobody there), and a roamer next door counted as a follower (a tumble into the rest) | One number stood for a set | The ids, from the live list of the room while the pull is in it (the first version added ids and took out only a kill of our own target; the fourth review found that a denizen killed by an area attack then stayed "left there"). Test: "who stayed is known by id: a kill by our hit is not left there, and a roamer next door never was" |

Faults 2 to 6 were in the fixes, and the second, third and fourth review of the same day found them. A fix of a HIGH in this file gets its own review.

The first review also found that the ladder's escape leapt with Roll Hide held (only Prey made it a tumble), that a hit and run from one or two
hitters that follow never got its heal, and that the way back in was chosen before the tumble's balance was back. All are corrected in the release.

## For the checklists

`state.md` found it. A question that would have found it earlier: **when an action changes its kind, which latches were set by the old
kind, and what did they stand for?** A test of a new way out must go on until the fight after it is won or left.
