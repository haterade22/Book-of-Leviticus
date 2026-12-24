# Review of v4.7.842, stay and fight (2026-12-23)

One Opus reviewer, tier 1 (`mnemosyne/009`). No version with these faults was released.

| # | Severity | Fault | Why we made it | Fix |
|---|---|---|---|---|
| 1 | HIGH | After three cycles hit and run ended in a room, although each cycle got the target lower | The way back in became a plain one, and the refund of the pull budget sat only on the old way in (`S._hitRunArrived`) and behind the crowd test of `S.onTick` | `S._maybeHitRun` asks `S._pullProgress` before each `S._beginPull` |
| 2 | MEDIUM | The plain way in went at 74% health with three afflictions, also into a room left DYING FAST | "Not a hit and run" was read as "the hits are no longer hard", which skips the 85% gate | `S._hitRunStill` asks `S._fitToEscape()` and `outFirst` |
| 3 | MEDIUM | Two greater elementals: it said STAY AND FIGHT, and the pull took them in the same tick | The rule knew the count rule but not `S._crowded` | `S._standsIn` asks for a crowd itself, so both rooms get one answer (the first fix covered only the room we stand in: the re-check) |
| 4 | MEDIUM | The sum did not see the room's own rate, though that rate had started the question | A round was the blows only | the larger of the two |
| 5 | MEDIUM | 2.5 rounds is 5 s; the way out takes 5.1 s (median) and 6.7 s (worst tenth) | The loss was measured over a chosen 5 s, not over the real way out | 3 rounds |
| 6 | MEDIUM | 158 rows were 116 | A conflict copy of the same log was read too | recounted from one log; the plan says which files to leave out |
| 7 | LOW | Six conditions had no test | The break-backs covered the lines that I had thought of | a break for each condition, all caught; the re-check found one more (the rate of the room next door), added |

**Left as it is (LOW, older than this change):** one point of the target's health counts as progress (`S._pullProgress`), so a denizen that heals while we are away can keep the cycle going. It costs time.

**Lesson.** A new way around an old path also goes around what the old path did on the side: list each side effect of the skipped function (here the budget, the snapshot, the gate) before the short way is built.
