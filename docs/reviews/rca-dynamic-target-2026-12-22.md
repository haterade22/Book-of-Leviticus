# Root cause: a leader's call for our own target was not respected, in the first cut of v4.7.816, 2026-12-22

The change was the branch `dynamic-target`: the basher may change its target in a fight, but never one that the player typed or a leader called. One
reviewer (Opus) read it before the push and confirmed the faults with a probe on the real files. It reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | `P.better` compared `tonumber(target)` with the id that we had picked. A typed `t 101` or a leader's "Target: 101" for the denizen that we already hold stores the string "101", so it still counted as ours and could be changed | The test for "never the player's target" typed ANOTHER denizen. The promise is about who chose, the code compared what was chosen | `P.ours` (`basher/023`): a number that we noted. Test: "never the player's or a leader's target ...", with `target = "101"` |
| 2 | MEDIUM | A splash kill of another denizen deleted the health of the living target, so a nearly dead one could be left | The slain line has no id; the code read it as the target's death, as the older hit counter does | The row stays; it runs out after 60 s. Test: "a splash kill of another one ..." |
| 3 | MEDIUM | The first way to change a target while the old one lives ran code that only ever ran at a death: it paused a walk (also a flee's), and the old one's `shielded` flag came along | The refactor moved the shared lines into one function and did not ask of each line whether it holds for a living target | `takeTarget(..., lives)`. Tests: "a change in a fight stops no walk ...", "not in a flee, a pull or an escape" |

## For the checklists

**When an event gets a second cause (a target changed only at a death, and now also in a fight), read each line that runs at it and each flag
that is alive across it, and ask whether it holds for the new cause.** And a rule about who decided is tested with the case in which two deciders choose the same thing.
