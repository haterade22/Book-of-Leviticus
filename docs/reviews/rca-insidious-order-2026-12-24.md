# Root cause: the special took the rage of the big hit, in the first cut of the Insidious order (T107), 2026-12-24

The change was the branch `data-t107`: with the boon Insidious ("Your battlerage attacks deal 500% increased base damage.") the battlerage attacks that hit go before the special.
One reviewer (Opus, `commands.md`) ran the real rotation for an hour of steady fighting and found it before the push. It reached no player, and it costs damage only.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The order was small hit, big hit (36 rage), special (14 to 32 rage). While the rage climbs, the special is payable first, so it took the rage each time that the small hit was on its cooldown. The Shaman and the Black Dragon never threw the big hit (0 in an hour, the same as before the change), and the Serpent threw fewer than before (48 against 62 in an hour, MODEL) | The test asked for the order at 100 rage only. An order of abilities that share one pool is a question of time: which one is payable first, not which one stands first | `ataxiaBasher_hitsFirstOrder` (basher/001): the big hit first, and the special waits while the big hit is off its cooldown and can be paid at all. Tests at 30, 32 and 34 rage: "while the rage climbs the special waits for the big hit", "no wait for a big hit that can never be paid" |

The same review found that the Bard never charmed or trilled with the boon (nothing asked again after both hits), and that a free charge paid for the cheapest hit.

Two more reviewers (Opus: `triggers.md`, and a re-check of the fixes) found no CRITICAL and no HIGH, and five MEDIUM. Two of them were new with the first fixes:

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 2 | MEDIUM | `_avatarBoons` took every list of a shrine's boons for the whole avatar. A preview that was cut after one boon switched the others off, although we had them | The test gave whole lists only | `M._newAvatar` takes the old boons off on the game's sanctify line, and a list only adds. Test: "a preview read in part takes nothing off" |
| 3 | MEDIUM | The merge put the season mark of a file's text beside an older text of ours. The run tracker's list then never corrected it | The list of marks was made from the fields that the case at hand had | All season fields are marks (`TEXT_MARKS`), and the rank of a text asks for its season. Test: "an old text of ours is not marked as seen this season" |
| 4 | MEDIUM | The seed's rarity still went to the run tracker on a normal boon screen: the screen's text is learned before the post, and that ended the guard | The test called `_enrichOffer` alone. In the game `_learnBoon` runs first | The guard asks each field (`M.boonSeedGuess`). The test learns the text first, as the screen does |
| 5, 6 | MEDIUM | "bonus resistance to all damage" (Chiliad) and "Gain N% increased damage" (Matter Over Mind) were read by nothing | The fix of one wording (Sapwise) was not looked for in the reader beside it | Tests "wordings that no pattern read" |

A third reader (Opus) read the fixes above and the new gate `alone-1..3`: no CRITICAL, no HIGH, two MEDIUM and six LOW, all fixed with a test.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 7 | MEDIUM | After a sanctify the boons of the old shrine go, but the list was asked once for each run, so nobody asked for the rows of the new shrine | The fix of row 2 looked at what goes away, not at who brings the new rows | `M._newAvatar` ends the mark `mnemBoonsRelatched`, so the next ripple asks. Test: "a sanctify takes the boons off that only the BOONS list gave" |
| 8 | MEDIUM | The gate `lua_tests_alone.py` said OK when it had found no test file | Its tests always gave it files | It says NOT RUN and ends with 2. Test: "no file to run is not run and never ok" |

## Why each checklist missed this

`commands.md` found it. The author's own check was the unit test. A question for the next change of an order: **at which rage does each ability of this order become payable, and which one
is payable first while the pool fills?** Every rotation that has an ability for less rage than the one it wants has this fault unless something waits.
