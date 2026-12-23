# Root cause: the end of a hit and run kept the one retreat spent, in the first cut of v4.7.829, 2026-12-23

The change was the branch `wade-confirm`: a hit and run whose last hit emptied the room goes on with the sweep instead of healing and going back in to
nobody. One reviewer (Opus) read it before the push and confirmed the fault with a probe on the real files. It reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The landing next door spends the one retreat (`S._noteLanding`), and the way back in gave it back (`S._restoreRetreat` in `S._beginReenter`). The new way out returned to the sweep before that line. In the probe we walked into a room with four denizens 3 s later: they were called "the swarm followed the retreat", no hit and run began, and at 31% health no escape started | The author checked what `S.reset` clears and not what the skipped lines below did. The tests looked at the state, the return value and the commands, not at the latch | `S._hitRunDone` ends the tactic and runs the same tick as an idle one (`S.onTick`): its rules heal to 85% and cured, or give the retreat back. Test: "and the retreat is ours again: ..." |
| 2 | LOW | After one heal the sweep went on at 64% or recovered to 85%, by chance of a second tick; and an empty room was still priced as dangerous (12 s of waiting) | The heal's bar was the cycle's own, for a room with denizens | The same change: the cycle's bars are not asked for an empty room. Test: "the same at 53%: it heals next door to 85% first ..." |

## For the checklists

`state.md` found it. The question: **when a new branch leaves a function early, what do the lines below it do that every other way out relies on?** Here one line,
`S._restoreRetreat()`, stood 50 lines further down.
