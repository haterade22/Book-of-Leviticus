# Root cause: a flight from inside the hover, in the first build of v4.7.830, 2026-12-23

The change made a fly-kite that stands on the ground take off at once when our health drops. One reviewer read it before the push. It reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The new branch sat inside `S._convertToHover` and cleared the queue before it sent `stand;fly`. A last stand's queued shield went with it | The author fixed the one death on record (2026-12-10 13:25:12) at the place where the missing FLY was seen. The four callers had returned before the ladder's questions, because a kite in the air needs none of them | The branch is gone. `kiteUp` (`mnemosyne/009`) lets only a kite that the game shows in the air convert in place; the other takes `S._beginEscape`, which asks them all |
| 2 | HIGH | The same branch did not ask whether we were webbed or bound, so a FLY that cannot run held every attack | The test world had no web and no `fly off` | Test in `test_swarm_tactics.lua`: "a kite on the ground takes the normal ladder: webbed it waits, with fly off it leaves on foot" |

Found beside it, on the same day, in the live game: the sweep stood before a lava room for five minutes. The door was reserved for a flow that had ended (`M._lavaGlancedOpen`), and no refusal
was said, because the function that skipped the door returns no reason. Test: `test_lava_crossing_2026_12_14.lua`, 7c2.

## For the checklists

- **When a state gets a second way in, ask which questions the first way answered for it.** "In the air" answered web, fire and shield; "a kite" does not.
- **A reservation needs an end.** Who gives the door back when the flow that owns it is interrupted?
