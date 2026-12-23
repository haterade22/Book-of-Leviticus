# Review: Serpent against a Dragon, and the spar's refused commands (A11), 2026-12-18

Branch `serpent-dragon`, commit d3d3365b8 plus the fix round. Tier 2 (`ci_local`: shipped files outside the shared core).

## Who read it
- Gemini (gemini-4-neon-high), first share, per the standing rule of 2026-12-08 (`docs/outside-models.md`): 5 findings.
- One Opus reviewer (`deep-review`, lenses: state, triggers, tests-and-tools, commands and saved-data): 1 MEDIUM, 3 LOW,
  13 mutants, of which 12 were caught.
- The PM checked each finding at its line before the fix.

## Findings and verdicts
| # | Finding | From | Verdict | Fix |
|---|---|---|---|---|
| 1 | The Dragon wait counted rounds that never sent eurypteria (a flay, an impulse, "Target not in room!"), so the close went without it | both (Gemini HIGH, Opus MEDIUM, reproduced by a probe) | CONFIRMED | count at send, only for a DSTAB carrying eurypteria (`serpent.dragonHoldSent`) |
| 2 | The wait count never reset except on a target change | Opus LOW | CONFIRMED | the close clears it |
| 3 | While riding the adder, any non-snake room Add/Remove cleared the adder belief | Gemini HIGH | CONFIRMED (code read) | only the last snake's Remove clears it, and not while riding |
| 4 | `reset()` dropped the SNAP rest on a same-target mode switch | Gemini MEDIUM | CONFIRMED | `restWho` |
| 5 | `classCureUnused` missed "Black Dragon" | Gemini LOW | CONFIRMED | `lockKey` |
| 6 | Rest skip row written in modes that would not hypnotise | Opus LOW | CONFIRMED | moved into the owed and rider branches |
| 7 | The adder clear on target change had no failing test | Opus LOW | CONFIRMED | A -> B -> A test |
| 8 | The default-order wield skip trusts `ataxiaTemp.wieldedItems`; a missing un-wield GMCP update on a one-handed swap would skip a needed wield | Gemini MEDIUM (PLAUSIBLE) | UNVERIFIED (Opus found the writer current) | none; live check 652 |

Each fix has a test that fails when the fix alone is reverted (the fix agent's break-back rows; the PM's rerun before
the release is in the release log).

## What the reviewers missed
- Opus missed #3: its state lens checked that the adder belief clears when the adder leaves, but not that it clears
  when other items change while we ride the adder. That is a read of the "else" branch for every key.
- Gemini rated #1 HIGH and Opus rated it MEDIUM, with the same scenario. The PM ruled HIGH: it repeats the failure the
  change exists to fix.

## Not covered
The live game (live checks 650-654), the group press (`sr`, `srd`) against a Dragon, and the simulator gates beyond
`ci_local`.
