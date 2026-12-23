# Root causes: the Avatar round of v4.7.781, 2026-12-21

Two HIGH findings of the review of v4.7.781 (CLAW in every round of the Hunter's Avatar), corrected before the push. One fault that no review
found, corrected in v4.7.783. For the next refresh of the checklists.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | With CLAW in every round, a denizen's shield was never broken: the class round razes it, and the Avatar round returned before that | The Avatar round had handed most rounds to the class, so the class's duties were still done. The change took that way out and nobody listed what went through it | `ataxiaBasher_lycanRound` returns nil while `ataxiaBasher.shielded`; `test_lupus_avatar_2026_12_19.lua`, "a denizen shield" |
| 2 | HIGH | The Runewarden, the Psion and the Depthswalker lost their own battlerage and the Culling Blade: only the common `assembleBattlerage` went in front | The test stubs `assembleBattlerage` and had no class set, so all classes looked the same | `lycRiders` calls the class's own function; the test runs the three classes and the knights' FURY keeper |
| 3 | MEDIUM, found by measuring | FRENZY's 30 s started when the round was built. The next prompt replaced the round in 10 of 33 cases, and FRENZY waited 30 s more | The trap sheet has the rule ("Stamp on the confirmation line"), and the first version (v4.7.760) and two reviews did not apply it. The tests asserted the stamp at build | The stamp is on FRENZY's line, and the game's ready line ends it; the test builds four rounds and expects FRENZY in each |
| 4 | HIGH, in the fix of 2 (review of v4.7.783) | `lycRiders` called the Psion's battlerage bare. The class round wraps it in `ataxiaBasher_brCommit`, which spends the Rage-Fuelled charge; without it the charge stays and each round picks an ability that the rage cannot pay for (the v4.7.192 leak again) | The author copied the function's name and not its call site; the test stubbed the function and held no charge | `brCommit(own(sp))`; the test holds a charge and sees it spent, and kept when nothing was picked |

## The question for the checklists

When a new branch goes IN FRONT of an old round and starts to win always: list every duty of the old round (shield, execute, battlerage,
endurance, class switches) and say for each who does it now. When a second caller is added for a function, read
how the FIRST caller calls it: a wrapper there is part of the contract.
