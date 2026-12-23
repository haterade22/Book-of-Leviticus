# Root causes: the Magi adaptive offense before v4.7.718, 2026-12-17

For the next refresh of the checklists. The change was the branch `magifork`:
- `xx` runs the adaptive Magi offense;
- every Magi round is one queue entry through the round alias;
- a new trigger counts the target's dissonance hums.

Four reviewers read it before the push: state, commands and triggers (Opus), and tests-and-tools (Sonnet). Two HIGH faults were
confirmed; the triggers reviewer found the first one too, rated MEDIUM. Both were corrected before the push and reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | `magi.offense.noteGoldenseal` (`004_Magi_Offense.lua`) cleared the dissonance count when the target ate goldenseal or plumbum and the tracker showed no other goldenseal affliction. Two triggers match the eat line. `herbs/002_Goldenseal_(Madness)` comes first in tree order and had already removed the cured affliction from V3 (`ataxia_randomCureV3`). So any eat that cured the target's only other goldenseal affliction (the game always cures dissonance last) wiped a stage-3 count. In the captured drill, Aegoth ate 6 plumbum flakes between 4 hums, so convergence could stay out of reach for a whole fight | The builder's test ran trigger 042 alone, so 002 never ran first. The builder read the tracker as it was when the eat line arrived, not as it was after the earlier trigger had changed it. `.claude/AGENTS.md` already says "An ordering test must exercise a case where the order actually differs" | `noteGoldenseal` reads the state from before the eat (`ataxiaTemp.lastRandomCure.before`, read and not consumed). GOLDENSEAL_OTHERS now lists unweavingmind, shadowmadness and mycalium too. The test runs the real 002, then 042, on one plumbum row, and expects the stage to stay at 4 (`test_magi_adaptive_2026_12_16.lua`) |
| 2 | HIGH | The adaptive hold ("three sends with no answer") ended only when the state signature changed. The signature had nothing for "the target is here". So when the target walked in after the hold, `xx` sent nothing and said nothing. The reviewer's run: 0 rounds and 0 echoes in the 300 s after the hold | The stress test pressed through the hold but asserted only "no command 5 times", so a hold that never ended passed it. The trap sheet's "a guarded start needs a guarded stop" and "silence is not an answer" were not applied to the new hold | The hold says so once (`leviEcho("magi", ...)`) and, after `adaptiveHoldFor` (6 s, MODEL CHOICE), sends the least-sent round. Tests: 30 s of presses inside a hold sends a round; the 120 s stress run counts the rounds after the hold |

The MEDIUM faults fixed in the same batch:
- The signature held the ASSESS time stamp, so the three-send limit never applied with Health Inspector.
- With both arms broken, the spells that need an arm were still sent.
- The 30 s dissonance expiry was shorter than the hum spacing captured in the drill log.
- The simulator's adaptive picker (F7) differed from the shipped order without a test to show it.
- Six rungs of the shipped picker had no test.

## Why each checklist missed this

The checklists did not miss these faults; `state.md` and `triggers.md` found fault 1, and `commands.md` found fault 2. The author missed
them:
- Fault 1 is about two triggers on one line in tree order. The builder never asked which other trigger reads the eat line and what
  it changes first. `triggers.md` item 4 ("who else reads the row") is what caught it.
- Fault 2 is a new guard with no end of its own. `commands.md`'s question "does the hold ever release" caught it.

Both match lessons already on the trap sheet. For the refresh, a possible check: when a handler reads shared tracker state that
another trigger of the same line may already have changed, what did that trigger do first?
