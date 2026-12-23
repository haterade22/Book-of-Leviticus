# Root causes: RESTORE for broken limbs and the cure watch, v4.7.787, 2026-12-21

For the next refresh of the checklists. Two Opus reviews read the branch before the push, the second one only the fixes. All faults were corrected before the push and
reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | RESTORE for broken limbs went at any health and any damage rate. It holds the equilibrium for up to 7.14 s, and each way out needs it | The other rule for the same command weighs the damage. The new rule had its own `due` and did not copy that question | `limbsAfford` (`mnemosyne/024`): seconds by the number of limbs, the damage rate, the escape line. Test: "the price" |
| 2 | MEDIUM | "DYING FAST" held RESTORE also when the disengage had just found no way out: no escape, no attack, no cure | The escape's claim on the equilibrium was read as "an escape is coming" | `dyingToo`, when `noWayOut` says so |
| 3 | MEDIUM | A vial that ran empty within 3 s of another, or while an answer was awaited, was never counted. The last vial can be that one. **The test asserted the fault** | The gap was written as a refusal, not as a delay | One later ask (`W.onEmptied`). The test now wants it |
| 4 | MEDIUM | Two rules share RESTORE. A forgotten stamp of one took the other's answer, and an old stamp held the walk | Until this release each command had one rule | The newest stamp under 8 s owns the answer, and it answers both rules |
| 5 | HIGH, in the fix of 1 | "No way out" was read from a stamp that only the danger level writes, at 25% health or later. Between the escape line and there RESTORE was refused; then a floor of 10% refused it too. The probe of the reviewer: three broken limbs, never from 52% to 0% | The fix's test set the stamp by hand and never asked who writes it | `noWayOut` asks the swarm itself, as the last stand does; no floor. Test: 60, 40, 20 and 5% |
| 6 | MEDIUM, in the fix of the wield | Three wields were spent while RESTORE held the equilibrium, then 30 s of rest: no sword for 30 s, in the order of the incident | The test had no balance state | No try off balance or equilibrium |
| 7 | MEDIUM, in the fix of the wield | The refusal line also comes in a fight with a player, where a finisher wields its own weapon | The trigger was written for the wade only | Only with the basher on and a denizen as target |

Six LOW faults: a DIAGNOSE set the limb clocks back; the watch hid foreign rows; a second answer was added to the first; a red box for a cure that we never
carried; RESTORE for a class that attacks without arms; an answer that never came wiped the last count.

## A fault of the same incident that the first version did not see

The log shows 105 rows "You are not wielding your runeblade." from 11:54:21. The first analysis filed them under "both arms are broken". The cause was our
own `unwield left;unwield right` two minutes earlier (`genrunning/003`). It was found when the refusals were counted by their text.

## What the author can do before the review

- **A second rule for a command that has one: read the first rule's `due` line by line** and say for each question why the new rule does or does not ask it.
- **A stamp has a writer: read who writes it, and when,** before a new rule trusts it. A test that sets a stamp by hand proves nothing about that.
- **A gap for a question is a delay, not a refusal,** when the event that asks does not come again.
- **Count refusals by their text before you name one cause for all of them.** `.claude/AGENTS.md`, "Three separate facts".
