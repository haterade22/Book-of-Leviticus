# RCA: an echo of Fae-Lapse was worth nothing once our wades had measured it (2026-12-23, found before the release)

v4.7.838, `mnemosyne/014`, the denial part of `scoreBoon`. Found by the second review; never released.

| Severity | Fault | Why the author missed it | Fix and test |
|---|---|---|---|
| HIGH | An echo scored the share of the echo less the share of the held copy. The estimate reads the chance from the text (15% less 10%), but `denialFacts` takes a measured share as soon as one recorded ripple held the boon, and that share knows no chance: the two were equal and the step was 0 | The test had only the data of that day, `held_n = 0`. The other branch of the same function was not in it | The step is a part of the share, from the two stated chances. Test: "an echo adds a step also when our wades measured the boon, and Oracle reads the screen" |

## For the checklists

A question that would have found it: **the function has a measured and an estimated branch: does the new code hold in both, and which one will the
player be in tomorrow?** Data that grows with play moves a player from one branch to the other with no release.
