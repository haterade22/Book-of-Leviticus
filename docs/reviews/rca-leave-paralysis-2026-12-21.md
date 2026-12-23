# Root cause: the curing code ordered asthma while our own advice said LEAVE, 2026-12-21

**Found by** the improvement search of 2026-12-21 over our fight logs (finding curing-1; a second reader confirmed it against the log and the
code and corrected its numbers). A death of ours is behind it: 2026-12-18 13:40:34, Serpent against Proficy (Infernal, sword and shield).
Severity HIGH.

**What.** While two lock afflictions are up, the prompt heartbeat (`ataxia_preLockEscalate`) orders asthma through the one `curing prioaff`
slot, also over paralysis. The rows (`kb/raw/logs/ours/2026-12-18_133723_Proficy.log`, OURS):

| Time | Row |
|---|---|
| 13:40:26.100 | slickness and paralysis from one hit; asthma and sensitivity were on us already |
| 26.104 | our heartbeat: `curing prioaff asthma` |
| 26.337 | our advice (the decision log of that session): LEAVE, health 31%, the move EVADE AFTER PARALYSIS |
| 27.459 to 28.816 | "You are paralysed and cannot do that.", seven times (one EVADE D, six EVADE U) |
| 27.616 | the herb balance is back |
| 27.717 | our heartbeat again: `curing prioaff asthma` |
| 27.772 | the aurum takes sensitivity, not asthma (one eat of a herb is a draw: `kb/CONFLICTS.md` #107) |
| 32.295 | paralysis is cured |
| 34.038 | "You have been slain by Proficy." |

Two systems of ours disagreed: one said "go", the other spent the only cure that lets us go on something else. That another order would have
saved the life is NOT proven: a free strike and two more blows were possible.

**Why it was not seen.** (1) The choice is deliberate in a duel (`review-740-fights-2026-12-17.md`, B-5), so a reader of the code saw a decision
and not a fault. It was made before the advice existed (v4.7.720 and later), and nobody asked it again when "we must leave" became a
fact that the code knows. (2) The tests of the slot ask which affliction it holds, never whether the advised move could run.
(3) The first form of the fix was wrong too: to pass only `yields` to the door does nothing, because the older asthma order in the
slot is marked "does not yield" and `ataxia_paralysisFirst` then sends nothing. The replay test found it.

**Fix.** Only while we must leave (`ataxia_mustLeave`: the state LEAVE, or a `pvpleave` that waits):
- the moment the state becomes LEAVE, `ataxia_leaveParalysisFirst` takes the slot back for paralysis when our own asthma or slickness order
  holds it (since the review of v4.7.800 also with anorexia up: the server eats in the moment it is cured). The heartbeat alone would come too late: 27.717 is after the herb balance;
- in the one door (`ataxia_prioAff`, `ataxia_paralysisFirst`) every asthma and slickness order of ours gives way, and the order for paralysis
  goes out;
- a press of `pvpleave` takes the slot back in the same way (`055` `L.press`).
Not touched: a Psion's asthma from unweaving spirit 2 (only a smoke stops her FLURRY), what a class handler picks over paralysis (a Bard's
impatience, a Sentinel's weariness), an order that the player typed, and every duel without a LEAVE. The rule "yield with two or more kelp
afflictions" is the maintainer's choice and is not built.

**What the independent review found in the first form (2026-12-21).** The rule sat in the heartbeat's own two choices, not in the door. So
(a) the Occultist's and the Apostate's handlers put asthma back on the next affliction, and the Occultist's pick for the heartbeat too
(`asthma paralysis asthma asthma asthma` in the test); an Alchemist's handler undid the "yields" mark of the slot; (b) `pvpleave` with one lock
piece up changed nothing, because the heartbeat speaks only at two. The comment in the code said that no handler picks asthma over paralysis;
a grep of the door's callers shows that this was false.

**Cost.** One more eat with asthma up, so the pipe stays shut about 1.6 s longer (BASE herb balance).

**Tests.** `src_new/tests/test_leave_curing_2026_12_21.lua`: the rows of the log through the real advisor, door, heartbeat and triggers. Each
part of the fix was reverted once, and each time a test failed. Live check 819.

**For the checklists.** A new fact that the code knows ("we must leave") has readers that were written before it. When you add such a state,
grep what else decides on the same resource (here the herb balance) and ask each one whether the state changes its answer. When a resource has one door, put the rule in the door.
