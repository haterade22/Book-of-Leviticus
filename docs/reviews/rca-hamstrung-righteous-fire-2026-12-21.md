# Root causes: the refused backflip and the save that was not one, deaths of 2026-12-19, written 2026-12-21

For the next refresh of the checklists. Bard and Runewarden wades of 2026-12-19. The findings come from an analysis of the logs since 2026-12-03 that a second reader
re-derived from the death files and the decision logs. The builder of the fixes did not read those files again: every count of 2026-12-19 below is theirs.
Sources: `<profile>/wades/deaths/2026-12-19_173754.txt` and `2026-12-19_173839.txt`, `<profile>/decisions/2026-12-19_161153_Bard.log` (OURS, outside git).

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | Hamstrung, the Bard's escape sent `backflip s` 13 times in 53 s (17:35:55.983 to 17:36:49.026). The game refused each one with "You can not do that with your legs in their current state.", 52 times in three episodes. No attack went out meanwhile, health 90% to 16%. Lives were lost at 17:37:54 and 17:38:39 | No trigger read the line. `S.moveVerb` asked for broken legs, ice, walls and the saddle, never for `hamstrung`. The move watch said "not started" and the ladder said "acting again" with the same verb. The kb quoted ABADMIN, "Requires legs: 0" | Trigger `mnemosyne/160`, `S._hamstrung`, `S.onHamstrungRefusal` (`mnemosyne/009`). Test: `test_escape_timing_2026_12_14.lua`, section 6. Live checks 790, 791 |
| 2 | HIGH | Two real saves of Wrath and Righteousness were handled as deaths: 12:49:49.360 and 16:46:14.179 (Runewarden). The basher and the explorer went off with denizens in the room, and a life was lost each time, the first one 10 s later | `S.deathHold` held a slain line only when OUR hour said the boon was ready. The hour was wrong both times: a jump of 54% to 100% at 12:49:46.129 counted as a save, and recklessness (3 ms later) had made the 100%; at 16:46 the last stamp was 30 minutes old. A test asserted the rule ("no hold ... inside its hour"), and the docs called the slain line at a save NOT KNOWN although one had been recorded on 2026-12-07 | Every slain line is held while the boon is held; inside the hour, or in a room entered as the line came, only the fire line is a save; a jump counts after 0.5 s and never while our health is hidden (`mnemosyne/009`, trigger 115). Test: `test_swarm_tactics.lua`, "Wrath and Righteousness". Live checks 792, 793 |
| 3 | HIGH | Found by the review before the push, never live: after a refused jump that nothing could replace (our wall on the door, or a way back in), the first version of fix 1 left the swarm in `pulling` or `reenter` with nothing armed. The sweep stood still for good | The refusal called `M._disarmMove()`, whose timer was the only caller of `S.onMoveFailed`. The tests stubbed `_disarmMove` and looked only at `_moveWatch.lost`, never at a later tick | `S._moveCannotGo` ends the tactic at every place that gives a watched move up. Test, with the real 008: `test_refused_jump_tactic_2026_12_21.lua` |
| 4 | HIGH | Second review, never live: with one exit and our own wall on it, fix 3 closed `S._backDir`, but `S._panicDir` gave the same door back as its fallback. At 14% health `stand/leap s` went out every 2 s into the refusal, and `S._escapeRouteReady` said "a route", so the last stand never started | Fix 3 added a new reason for "no way back" (`backWallShut`) and did not ask each reader of the older two (`backLeftAliveRoom`, `backNoDoor`) | `wallShut` is read by both. Same test file, "dying behind our own wall" |
| 5 | HIGH | Second review: `S._leftAliveSwapDoor` did not know the new reason, so an escape at low health (not dying fast) said "no route out" with a cleared room next door. The player's ESCAPE order ended for the same reason (MEDIUM) | As 4 | The door is given; the order waits within its 10 s. Same test file |
| 6 | MEDIUM | Second review: three more waits with no end. Bound for more than 12 s; a tumble that failed a third time with the explorer's timer spent; and, found by listing every wait, the watch expired with the timer down. Mounted with both legs out and our wall on the door sent a mountjump on every prompt | Fix 3 ended the tactic at each place that gives a move up. A place nobody listed stays open | One rule asks what still carries the move: `S._endUncarried`. The table of carriers is in `07-explorer.md`. Same test file |
| 7 | HIGH | Third review, never live: fix 6 ended an escape while its last re-sent tumble still waited in the server's queue (webbed at the hand back). It landed in `idle`, and the sweep walked back into the swarm at 16% health | The list of carriers came from our own timers and flags. A command that waits on the server has none | The queue is a carrier: `S._tumbleWaits`. Its end sends `clearqueue free`. Same test file, "webbed at the hand back" |
| 8 | MEDIUM | Third review: the "twice on two hurt legs" rule of fix 6 also counted a web's refusal, so a tumble (which needs no legs) was given up | `S.onMoveRefusedBound` serves two triggers, and the rule asked our leg state, not the line | It asks for the leg trigger's reason. Same test file, "tangled twice" |

**How sure is the cost?** "Two lives" is an upper bound. Before the second death all backflips of the last 5 s were refused, so that link is direct. Before the
first, one backflip had worked, and the three guards followed it. The sure cost is about 53 s and 16 s in which we neither fought nor left.

**What the tumble does not solve.** Both escapes that went out in that ripple were followed by all three guards. CONSIDER had said so about a minute before the first
retreat ("It will block those who attempt to flee.", "It will track foes who flee."), and no code of ours reads those lines. Not built here.

**Both directions of finding 2.** Held for ever, or judged by "we are alive", a real death would now be missed: after a rebirth we are alive too. So the
hold inside the hour ends in a death unless the game's own line says otherwise. The price is 1.5 s at a real death.

## What the author can do before the review

- **A move that is "not started" has a line that says why.** The watch counted lost moves for a month, and nobody asked which text came after the send. Before a
  re-send rule is changed, read the game's reply to the lost move in the raw record.
- **A new reason beside old ones goes to every reader of the old ones.** Grep the names of the old flags and answer for each reader, in writing.
- **For a state that waits, ask for what still carries it, not for each way to lose it.** The list of carriers is short; the list of losses never ends. A command that waits in the server's queue is a carrier too.
- **A verb that failed twice for the same reason fails a third time.** The fix is the reason, not a rotation of verbs: a rotation would have spent more refusals.
- **ABADMIN's "Requires legs: 0" is no proof.** A captured refusal wins (`kb/CONFLICTS.md` #120).
- **A cooldown that we compute never gates how a game line is read.** It may gate what we send. Ask of each guard: when this clock is wrong,
  which line do we then misread, and what does that cost?
- **"NOT KNOWN" in a doc is a search to repeat.** The answer was in our own logs twelve days before the deaths.
- **A test named for a rule is not evidence for the rule.** "No hold inside its hour" was our guess, and the test held it in place.
