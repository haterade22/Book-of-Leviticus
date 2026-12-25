# Root cause: four ways in which the first cut of the rest in the air could cost the way out, before v4.7.854, 2026-12-24

The change is `mnemosyne/034_Sky_Rest.lua` and its hooks in 009: against a boss who follows on foot, LEVI walks to an open sky and rests there. Three readers (Opus: state, commands, triggers with saved data) read the first cut beside 47 tests, 49 break-backs that were all caught, and `tools/escape_matrix.py` with no state changed.
They found 4 HIGH faults, each proved with a probe on the real scripts or a row of the raw records. A fourth reader (Opus) read the repairs, a fifth (Sonnet) the tests. None of the faults reached a player. No outside model read it: Codex had no valid login on this computer, and the others are not installed.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | Outdoors the panic tumble stood back for a flight that could not start (escapes off, the explorer off, bound by the last tactic). Nothing was sent at 12% health | The indoor branch asked its whole list of reasons, the outdoor branch had two of them. The tests of "off" stood indoors | One list for both, `closed()`. Test: "outdoors with him, and the hover cannot start", five cases |
| 2 | HIGH | Dragged out of a kite (not a hover) we sent no `ql`, and the empty list of the sky counted as "nobody stands here": a second FLY beside the one who drags | `S._roomListProven` was made for walks, where each room brings its own list. A drag changes the place and brings none | A list counts only when it is younger than the drag (`listSince`), and `ql` goes after every drag |
| 3 | HIGH | Rubble: the climb takes 2.1 s, and the new re-send at 0.35 s starts it again each time | The list of slow walks was made from the rows behind a run in 12 raw records. None of those has rubble; an older log in `kb/raw/logs/ours/` and trigger 104 have it | `S.onSlowWalk(4)` from `M.onClamber`, and three quick re-sends at the most (`MOVE_DEAD_TRIES`), so that a wording we do not know costs about 1 s |
| 4 | HIGH | Aeon: each command takes about a second and the next one replaces it, so a re-send at 0.35 s keeps every step from arriving | The count called a step dead when no room came. Three runs under aeon look the same, and their next row says why; the count did not read that row | "You move sluggishly into action." ends the quick re-send. Test with the row |

The MEDIUM and LOW ones, all repaired with a test: the held landing let go after 3 s although the FLY still held the balance; the sweep could take a step in that time; the run line of the step before was taken for the new one's; the marks of an old step survived a re-send without a watch of its own (the panic, the Magi kite); a refused slow walk counted as under way;
the step of a reset tactic turned a later way out into a walk; a wall was answered twice; a flight seen once was believed for every class; `sky off` kept the new rule for drags; a room under water counted as open sky; a learned dragger could be neither seen nor forgotten.
One finding was refuted on the records: a tumble that starts late does not get a second one (190 of 191 tumbles began within 4 ms of their run line, OURS).

**What the read of the repairs found** (3 MEDIUM, 3 LOW, all repaired): the tumble stood back for a walk that no clock let anybody send, up to 2 s; a walk given up at 50% health left us with our attack held for 4 to 5.5 s, for at that health nobody else wants to leave; a hit and run started in the air, and its hit waited on the landing's own hold;
the mark of a held landing outlived its timer. The last two had one cause: a mark of our own said who owns the attack hold, beside the hold's timer that already says it. Now the timer is the only word on it.
The same reader looked at those repairs once more: two of them had left a second door open (2 MEDIUM, 1 LOW, repaired with 5 tests and 8 break-backs, after the reader had tried each correction on 2,048 states). The given-up walk was found only by the prompt, but the basher's alarm asks first and had already taken the mark away;
the tumble counted on a disengage that the basher asks for only from its own line of health (25%) or on an alarm; and a tumble that begins after the walk was given up would have been cancelled.
The change of `basher/018` in the same version (a reading above the maximum is real) had its own reader (Opus): no CRITICAL or HIGH, 2 MEDIUM, 2 LOW. A sip had been raised from 12% to 16.5% of the maximum after a count of 662; the reader showed 11 to 13% with a lacerated throat, and that it hides more in a burst. It went back to 12%.
The read of the tests took 21 conditions out together and all 63 tests passed: 77 break-backs had been written for the rules, none for the guards. 14 tests and 28 break-backs were added.

## Why each checklist missed this

- The author's tests played the two deaths and the ladder around them. Faults 1 and 2 need the same rule in the OTHER place (outdoors, a kite). A rule with two branches needs each "no" tested in both.
- `tools/escape_matrix.py` passed because its world has no boss who follows with a flight known: "no state changed" said that the old ways are untouched, and nothing about the new one.
- Faults 3 and 4 come from a number. "0.3 s after the run it is dead, 46 of 46" was true for its rows, and the question that was not asked is: **what else makes a step late, and does the game say so?** The answer stood in `kb/mechanics/denizen-behaviours.md` (aeon) and in trigger 104 (rubble).

## For the checklists

- Beside each rule, break back each guard in front of it: a guard that no test needs is either untested or not needed.
- A repair that reads a mark: list every other reader that can take that mark away first, in the order in which the handlers run.
- A new mark that says who owns something: look first for the timer, id or stamp that says it already.
- Before a wait is made shorter, list every line of the game that announces a slow answer: grep `kb/` and the triggers for it, not only the records that gave the number.
