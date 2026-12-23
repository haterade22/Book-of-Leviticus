# Root causes: Apostate phase 2, 2026-12-17

For the next refresh of the checklists. The change was the branch `apostfork`:
- every Apostate round is one queue entry;
- the class lock is sent only when it is an evileye;
- new routes: the opener, the sleep finisher, ELIMINATE and the selarnia puncture;
- the learned cure order;
- counters that bound each new route.

The first tier 1 review used five reviewers. The fixes then took four more rounds, each reviewed. Five HIGH faults were confirmed, all fixed before the push. None reached a player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | ELIMINATE and the puncture checked `apostate.state.daeggerhere`, but the triggers (009, 010, 011, 016, 020) write the GLOBAL `daeggerhere`. Nothing outside the tests set the state field, so both routes could never fire live. An older line (:1150) read the same dead field and added `summon daegger` to every prone round | The test setup set the state field by hand, so every test passed on a flag the game never sets | One source, `apostate.daeggerHere()` on the global the triggers write. The test runs trigger 016's real body. `.claude/AGENTS.md`: "a flag read under a different name than its writers is always false" |
| 2 | HIGH | Every new counter (sleep tries, tramples, opener tries, ELIMINATE tries, punctures, Baalzadeen summoned) and the CONTEMPLATE stamp were charged on the key PRESS. The maintainer holds the key (1,202 rounds in 532 s, `003_Queueing_Related.lua`:604), so the bounds were spent by presses whose rounds the next press wiped. The sleep finisher, the opener and the puncture turned themselves off before acting, and CATHARSIS never had a fresh mana reading | The trap sheet's "Stamp on the confirmation line" and "Round history moves when the GAME RUNS the round" were not applied to the new counters. The tests pressed once per round | Each counter is a pending charge committed on the game's run line (`ataxia_roundRan`). Test: three presses inside one balance leave every counter at 0 |
| 3 | HIGH | In raw delivery (`aconfig rounds raw`, or any press while the basher is on) only the attack was queued: the puncture without its envenom, the nightmare summon without its pentagram, and ELIMINATE without the daegger wield | The raw path was a fallback nobody exercised with the new finishers | In raw delivery those routes refuse, saying once "raw round delivery" |
| 4 | HIGH | The lapse backstop (round 2) restarted its clock while the queue was held. Our own round takes balance or equilibrium again within milliseconds of each recovery, so with the key held the clock never ran out: ELIMINATE and the puncture repeated without bound again (a probe: 70 puncture rounds in 30 s, 0 counted) | Each fix round reviewed its own fix only. "Pause while held" looked right until a probe held the key through recoveries | A hard cap from the first send (`sent`, LAPSE_MAX 18 s, MODEL CHOICE), whatever pauses happened. Test: 100 held presses count ELIMINATE exactly twice |
| 5 | HIGH (in design) | The sleep finisher rested on "a hypersomniac stays asleep". Its own source log contradicts that: Claes woke 4 ms after the sleep (`kb/raw/logs/2026-11-01_claes_runewarden-vs-apostate_loss_LcJC-rJ5.txt`:938-940) | The phase 1 study read the outcome (the kill came) and not the line-by-line state (he was paralysed and prone, not asleep) | The finisher ships OFF (`apoconfig sleep on`). The kb line is graded CONFLICT. Live checks 282-285 measure it |

Known limits, kept and documented in `.claude/classes/apostate.md`:
- a run line in flight while a newer round replaces the older one can commit nothing, or the newer round's charges (F7);
- a tombstone race about one round trip long (F5);
- a rider wiped by our own next clear still lapses (F6).

## Why each checklist missed this

The checklists did not miss these. `commands.md` found 1 and 2, `state.md` found 2 and 4, and `triggers.md` found 5. The author missed them, and each fix round created the next fault:
- A counter on a held key needs a test that holds the key. The press-once tests passed every version.
- A fallback path (raw delivery) needs the same tests as the main path.
- A fix of a bound must be probed under the worst input (held key, alerts off, recoveries mid-press), not only under the input that showed the first fault.

For the refresh, a possible check: for each new bound, what is the longest time until it is reached with the key held and queue alerts off? A probe must give a number.
