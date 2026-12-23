# RCA: autopick could have replaced the avatar that we are (v4.7.834, found before the release)

**What the review found (2 HIGH).** `shrine sanctify` replaces the avatar of a god. The first version of the rule (e9325760b) sent it whenever our records named no
avatar in this climb. (1) `M._avatar` looked for the word "divine" in the catalogue, but trigger 013 keeps that word only on the claim row, so a real avatar was not
seen. (2) "No avatar known" counted as "no avatar": a climb that opened on a shrine, or a sanctify row that we could not read, led to a second sanctify.

**Why we made it.** The absence of a record was read as a fact about the game. The rule needed a proof that this is the first shrine, and it had only a lack of
evidence against it.

**Why the tests did not catch it.** The test wrote `rarity = "divine"` into the catalogue by hand, a state that the real trigger never makes. Six guards could be
removed with every test still green.

**The fix.** The depth is the proof: a sanctify goes out only up to ripple 40, by the game's own ripple line of this visit (`ataxiaTemp.mnemVisitRipple`,
`M._notFirstShrine`). The re-check broke a first version of that too: it read `M.run.ripple`, which the tracker's answer writes and which can be late, and its bound of 49
had no margin for one missed line. Each other doubt (a cut preview, an advisor error, a permanent harm, a shrine from before GO!) waits for the player with its reason.
The tests now feed the claim row through trigger 013, and each guard was removed in turn to see a test fail (`src_new/tests/test_shrine_boons_2026_12_21.lua`).

**The rule.** An automatic action that cannot be undone needs positive proof of its condition, from the game's own line. "Our records do not say otherwise" is not a proof.

**Also found while proving the guards:** the ripple line that shows a new climb behind a stilled one cleared the depth that it had just set.
