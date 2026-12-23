# Root causes: the look into the lava, 122e002a, 2026-12-21

For the next refresh of the checklists. One review read 122e002a (the look into the lava, `mnemosyne/008_Explorer.lua`) before the
push. All five faults were corrected on the same branch before the push and reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The early crossing stranded us away from the mob: the mob walked out of the lava to a room that is not beside it, the crossing went because no room BESIDE the lava was left, and the way back was asked 6 s after the splash, while the gate answered "we stand in lava" with "never". The door was refused for the ripple and the run stood paused | The test had the one mob room of the log (a pocket that only the lava reaches). The same rule was asked with a room it does not hold for. The gate mixed a lava room under our feet (never) with a burn that ends in 6 s (a wait) | `_lavaBehindTick` crosses only when no lava-free reachable room is left in the queue; the gate says "never" only for `roomIsLava(MAP.current)`. Tests: "out to a room NOT beside it", "the gate: the burn ... is a wait" |
| 2 | MEDIUM | `ended` and `stepped` survived a crossing or a fight: on the far side the patrol step returned nil at once and we paused 30 s with the mob one room away | A flag that says "this look is running" had one clearer, the next patrol step; two other paths ended the look and left it | Cleared in `_lavaLookFought` and when a crossing is sent. Test: "a fight and a crossing clear `ended` and `stepped`" |
| 3 | MEDIUM | The cap of the patrol loops ended the hunt in the tick after the last look began: a watch that had just begun was cut off and still used one of the six | The cap was moved between two loops in the same commit and its other effect, the look at the end of the loop, was not walked through | The cap waits while `ended` is set (cleared by the next patrol step, so it cannot repeat). Test: "the last look of a re-patrol is not cut off". The test "at most six waits a ripple" counted "Not stepping in" echoes and accepted cut-off waits; it now also counts the `after 45 s` lines. It did not reproduce the fault: in that world the loop ends in a room not beside the lava, so the last look is a walk |
| 4 | MEDIUM | The watch ignored the crowd rule (5 or more) and the greater-elemental rule (two) of v4.7.786: with seven denizens in the lava we waited 45 s beside the door | The rules lived in a different branch of `M._glanceResolve` that the look returns before | `_lavaLooked` asks both (`M._crowdDoor()`, `M._greatersInText`), says why and patrols. Tests: seven centipedes, two greater fire elementals |
| 5 | LOW | An object's sentence that the scenery list does not know counts as a denizen and costs up to six waits of 45 s | A sentence not known as scenery counts on purpose (one too many is careful) | The same words and the same count after a whole wait are not waited for again this ripple (`k.stale`). Test: "the same words and the same count after a whole wait" |

## What the author can do before the review

- **A rule asked in one place and written for one case:** fault 1 used "beside the lava" because the one log had the mob in a room that is. Ask
  what the rule says about the room that is not.
- **A flag with two ends has two places that clear it, and every path that ends the thing it names is a third** (fault 2; `.claude/AGENTS.md`,
  "Three separate facts").
- **A new rule beside a gate:** grep the other branches that already hold the same rule (fault 4: `CROWD_DOOR`) before writing the second copy.
- **A test that counts echoes counts what was said, not what was done** (fault 3's test).
