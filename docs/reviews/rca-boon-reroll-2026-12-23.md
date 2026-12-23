# Root cause: the first version of the automatic boon reroll (v4.7.832, before its release)

One independent reviewer ran the real scripts on 2026-12-23. Nothing of this reached a player.

| Severity | Finding | What was done |
|---|---|---|
| HIGH | After a boss screen with both picks claimed, the next ripple's screen read as "the second pick", so the last reroll went on a set that the rule keeps. `secondOpen` was set by "Claim another boon." and nothing ended it | The confirmed claim ends it (`mnemosyne/014` `M.pairOnClaimConfirmed`); GO!, a new climb and the end of a run clear it too |
| MEDIUM | In a wade that ranks by points, the RECOMMEND could fit our class while the reroll judged only the best option of the bands, and threw it away | `M.rerollAdvice` also asks the option that will be claimed |
| LOW | `mnem autopick on` while a reroll waited killed the timer that ends the wait | `A.decide` leaves it; `off` frees the screen |
| LOW | A set with a rarity that was not read could be rerolled, a legendary in it | It stays |
| LOW | The gain line showed "1 left" when the count was not known | It stays unknown until the next footer |

**Not taken:** a class boon that ranks under an immunity does not keep the set in the band order, because autopick would claim the immunity and not the class boon.
**Why the first version missed it:** the test of the boss screen stopped at GO!. A state that lives over a screen needs a test of the NEXT screen.
**What prevents it now:** four tests in `src_new/tests/test_auto_pick_2026_12_17.lua` and two in `test_boon_bands.lua`; each fails when its fix is taken out.
