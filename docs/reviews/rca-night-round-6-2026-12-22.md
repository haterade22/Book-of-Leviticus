# Root causes: the fixes of the live checks, v4.7.808, 2026-12-22

For the next refresh of the checklists. The branch fixed 11 live checks that our logs showed as failed. One review (three readers with their own area, each finding
checked by a second reader) read it before the push. It confirmed 7 findings; all were corrected before the push and reached no player. A second review (two readers, each with a second reader) read the fixes: faults 8 to 14. A third, short one read those fixes: 15 and 16. All corrected.
Fault 1 was older than the branch: the branch only made it act on more screens.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The boon advisor planned two picks for the screen after ripple 1. The game gives one, so the first of a pair could be claimed with no second pick to follow | The evidence was a count by ripple in `wades.db`, where the start screen and the screen after ripple 1 share the number 1 | `M.offerPicks`: fifth ripples only. Test "the screen after ripple 1". The schema comment of `tools/wade_db.py` says to count by `screen` |
| 2 | MEDIUM | The crossing of a lava room was protected only when the vitals came before the splash's text. In the other order the splash had spent the plan, and we turned back as before | The test had the order of the one log | `M.onLava` leaves the step for `S.lavaStepOwns`. Tests with the splash first, 100% to 69% and 95% to 64% |
| 3 | MEDIUM | One cheap tumble under Acrobat set the price of the next, which can cost twice as much | The price was taken as constant within one boon state; 18 tumbles of one day show 5.3 to 6.6 s, and 7.8 s on another day | The dearest of the last 3, and 7.8 s until there are 2 |
| 4 | MEDIUM | BISECT that asked again and was refused stayed off with no new sketch: a rune that is really missing never came back | The fix was written for a rune that was there | One more sketch after a refusal, with a growing pause. Two tests |
| 5 | MEDIUM | EXECUTE's own round had commands after it (the exit block, the adder's order), which end the channel that the branch protects | The hold was built for the NEXT round; nobody listed what else we send | `isExecute` in `buildRound`: EXECUTE goes last. Test in both orders with every rider on |
| 6 | LOW | The evade and the automatic PURGE still went into the channel, one of them in silence | The same | The evade says that the kill is given up; the PURGE waits (`serpent.purgeNow`) |
| 7 | LOW | After a pause the wade opens on a screen, and its ripple was not known | The tests start a wade at ripple 1 | `onRipple` sets the beaten ripple. Test at 46 |
| 8 | HIGH | With our equilibrium down the round of fault 5 still ended the channel: a held key adds the queued PURGE again behind the held raw pieces, so it ran last. Older than the branch, but the new comment said "last in both orders" | "Last in what we send" was taken for "last in what the game runs". The order of held and queued commands stood in the comment 40 lines higher | EXECUTE is the queued piece then, PURGE stays out. Test with `eq = "0"` |
| 9 | MEDIUM | A ride home that did nothing stayed alive on the balance of our own tumble, and the room next door was read as "home, healed" at 28% health | The fix extended a wait on "balance is down" and did not ask whose balance | `S._queueMove` ends the return that it deletes. Test: refused ride, tumble, landing next door |
| 10 | MEDIUM | The EXECUTE round lost the stand when we kneel | A new branch copied the visible condition (`prone`) and not the one that the old path asked (`ataxia_idleNeeded`) | The branch asks both. Test with `mustStand` |
| 11 | MEDIUM | "Off is never for good" held for one state of four: with the boon gone, BISECT stayed off for the session, also against players | Only the state of the incident was written down | One start time for each belief (`h.at`). Test: before the sketch, and before its answer |
| 12 | LOW | The second of grace after the balance counted from the last prompt without it | A prompt each 0.5 s in the test | Counted from the first prompt with it. Test with a gap of 1.3 s |
| 13 | LOW | The evade threw away the PURGE that waited | A new field on a record, and one place that deletes the record | The evade sends it |
| 14 | LOW | The echo promised a try each 60 s; the pause doubles | The text was not read again after the change | The text |
| 15 | MEDIUM | Fault 9 stayed open on the second path: the explorer's `M._queueMove` writes the same alias, and its move timeout sent a step over a ride that should win | "Fix every consumer": the fix stood in one of two functions with one name | `S.rideReplaced`, asked by both; the ride disarms the step in flight |
| 16 | LOW | Three small ones in the fixes of 8, 11 and 13: the shield filter did not see the new form of the round, a refused question took a sketch try, and the PURGE stood behind the evade while slowed | Each fix changed the first or the last command of a line, and something read that place | One test each |

## What the author can do before the review

- **Two events of one packet have two orders.** Fault 2: write the test for each. A log shows only the order it had.
- **A hold protects a thing from everything that we send.** Fault 5 and 6: list the senders (the round itself, the riders of the round, triggers, the evade), not only the next round.
- **"Off, and asks again" has two answers.** Fault 4: the fix for a wrong belief must also work when the belief is right.
- **A comment that says "never" or "in both" is a list of states.** Faults 8 and 11: write the states down, and one test for each.
- **Review the fixes too.** Three of the four worst findings of the second review were in the fixes of the first, or left open by them.
- **A number in `kb/` is a claim until you know its key** (`.claude/AGENTS.md`, "A count by a number that two things share").
