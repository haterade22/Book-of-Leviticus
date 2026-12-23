# Root cause: an early group round wiped its own STAND and PARRY, in the first cut of v4.7.826, 2026-12-22

The change was the branch `group-fight-sns`: a press of the Runewarden group key in the last 0.4 s before the balance queues the round
(`dwc_runie/007`, `aheadLeft`). One reviewer (Opus) read it before the push. It reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The prefix of `combatQueue` (`stand;`, `parry <limb>;`, a pickup) goes out raw before the round. Off balance the game HOLDS it, and the round's first line, `queue addclearfull`, wipes every held command. So a prone Runewarden would stay down, and the parry would not move. Read from the code and the queue rules; not seen in a fight. That the game refuses COMBINATION to a prone attacker is inferred | The prefix was always sent with the balance up, and then the game runs it at once. The author moved the time of the press and checked the raw commands AFTER the round (ENGAGE, ASSESS), not the ones before it. The tests replace `combatQueue` with an empty prefix | A round with a prefix is not queued ahead: it goes with the balance. Test in `test_own_attack_result.lua`: "a STAND or a PARRY in front of the round" |
| 2 | MEDIUM | The same clear wiped what he typed himself while off balance (TOUCH SHIELD, TUMBLE) | As above. With the balance up, nothing waits, so the clear had nothing to wipe | `ataxia_queueHoldsOther` (`ataxia/003`), from the game's "was added" line on: a command typed less than about 0.2 s before the press is not known yet and is still wiped. Tests: "a command of his that waits for the balance", and "what a round with `queue addclearfull` would wipe" in `test_round_send.lua` |
| 3 | MEDIUM | A lock that completes after the round was queued: FITNESS is held BEHIND the round (one list, in the order of addition) and waits one more balance | The author checked the lock at the press only | `rwGroup_yieldAhead`, called by `ataxia_breakLock` before the cure |
| 4 | HIGH | In the first fix of row 3: the record of the waiting round has no end when another clear wiped the round. After `pvpleave` (its move waits in the same `free` queue) a lock breaker would have cleared the move, past the leave filter | The author listed what ENDS the round (run line, new round, target change), not who else wipes the queue | The clear goes only while the round can still wait (`inFlight`), not while `ataxia_leaving()`, and through `send`, so the leave filter sees it. Test: "an old record, or the leave key". The second review of the same day found it |

Each part of the fix was taken out once, and a test failed.

## For the checklists

When a command moves from "with the balance" to "before the balance": list EVERY send of that press, before and after the attack, and ask
for each one: does the game hold it now, and does the round's own clear wipe it? A test of a round must use a prefix that is not empty.
