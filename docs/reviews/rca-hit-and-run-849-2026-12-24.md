# Root cause: two deaths at 88% health, and three faults in the first cut of v4.7.849, 2026-12-24

The branch `v849` added a second swing, an aimed way in and a budget that asks whether we can stand. Its review (4 readers and a gap reader on Opus, one on Sonnet for the tests, then refuters who tried each finding on the real scripts) ran before the push. No fault below reached a player. The deaths did.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | CRITICAL (a death, twice) | A corrupted priest's blow kills at any health while our mana is under half. Every guard of ours reads health, and the server's CLOT and FOCUS spent our mana down to 45% (with Savant one FOCUS took 11%) | The deaths looked like one large blow. The affix page had his line, his room name and his damage from 158 blows, all of them with mana over 92%, so nobody had a reason to look at mana. The boon Savant stood as a GAP of low worth | `mnemosyne/032`; the replays of both deaths; the lesson "A death at 87% health is a rule of the game" with the four steps of the search |
| 2 | HIGH | The last swing for a way in without a hit was the whole last round. In a plain fight that round carries a lightwall (4 s of equilibrium) or a rune (1.5 s of balance): the hit and the step out would wait for it in the room that we had left as deadly | The tests gave `mnemLastHit` a bare swing by hand. No test took it from a real round | `ataxiaBasher_swingOf` keeps the bare swing. The test runs the real rounds of the classes |
| 3 | HIGH (the refuter: MEDIUM) | An item's number in the text (`wield left staff569815`) counted as a third denizen, so a Magi's way in carried no hit | The rule was "a number of four digits or more is a denizen" | A number counts as another denizen only when we saw that id in the room. Test: "what is for one denizen only ..." |
| 4 | HIGH (the refuter: MEDIUM) | The second swing did not ask for the player's ESCAPE or another escape under way: it would have replaced the tumble that he ordered by a swing and the tumble | The list of what forbids it was made from dangers in the room, not from the orders that the tumble can come from | `S._againWhy` asks both first |
| 5 | MEDIUM | After its fourth budget the room was fought in place: the fallback that had killed us, a minute later | The author's text said "three more at the most" and stopped there | The sweep takes every other door first. The lesson "A spent budget needs a fallback ..." has this as its second half |
| 6 | MEDIUM | `CONFIG SEEBALANCES` off: no second swing, and nothing said so | All our own records have it on | `mnem swarm hitrun` says it |

The other findings (13 MEDIUM and LOW ones) are fixed with a test each. Each test was proved by taking its rule out: 82 rules, one run of the test file each (the script that took them out has 82 rows and two controls).

## The second review, of the corrupted-priest rule (the same day, before the push)

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 7 | HIGH (a finder: CRITICAL) | The floor bound the server's curing and not what WE cast: a Monk's TRANSMUTE went down to 30% mana, a stormhammer (1,200) from 57% to 49%, beside him | "What takes our mana" was measured on a Serpent and a Runewarden, who spend none. The question "who else spends it?" was not asked of the other classes | `ataxia_manaKeep` and `ataxia_manaMaySpend`, asked by each of our spenders that the tower uses; a test for each |
| 8 | HIGH | A hit that a hit and run keeps carried `transmute 3480` of an older moment into the room | The kept hit asks each ability again only for its cooldown | `ataxiaBasher_refreshHit` drops it: the amount belongs to one moment |
| 9 | HIGH | A recovery ended on health alone: the hover landed beside him at the same 47% mana that it had left with, and the way back in was then dropped, because that gate did ask for mana | Three gates lead back to a room; the wait stood in one of them | `S._recoverHealed` asks too; the refusals name the mana |
| 10 | HIGH | The Magi's kite went back in with low mana: next door and in the air our "life" is health alone | The kite has its own copies of the waits (`018`) | `manaWaits` beside `bleedWaits`, next door and before the landing |

MEDIUM and LOW, each fixed with a test: recklessness and a blackout opened the door that the wait held shut; a wait that let go once was free for good in that room; health cards, the tincture and the ride home went for mana; a stand behind a shield took the place of the step out; a step out of a crowd that would have followed;
the player's own typed line was lost or taken for ours; the notes were not on the disk before the order; an ordinary pull had no end. Proved again by taking each rule out: 75 rules in this round.

## The third review, of the fixes for the second (the same day, before the push)

One finding was reported as HIGH and refuted on the real code (at 45% health the spent budget was said to walk us on into the sweep; a landing sets the latch, and the next tick heals). None of the confirmed ones is HIGH.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 11 | MEDIUM (a death when it happens) | From 51 to 53% mana in a crowd LEVI stepped out, all of them came along, and it stepped again: 14 steps and dead in the simulator, where the version before tumbled and lived | "He alone or a crowd" was asked at the first step only. A step is right when he comes along alone and wrong when the crowd does | `S._priestStepFirst` takes the step once and reads the note of the last landing; the test plays the chase |
| 12 | MEDIUM | With no mana elixir the wait let go after 8 s, we went back in at the same 50%, and the first prompt sent us out again, without end | The wait had a bound, and the reason to leave that brought us back to it had none | `P.stuck`: mana without a step up in 12 s is a reason to leave him, and no other room |
| 13 | MEDIUM | Six more spenders of ours did not ask the floor: the belch, deepfreeze, the third stormhammer rung, a Dragon's summon, the deathaura, and the kept hit of a hit and run | The list of row 7 was made from the class files, and these stand in a boon's file, in a rung for a setting, or are a second cost inside another attack | A test for each. No gate finds the next one: a new attack that costs mana has to ask `ataxia_manaMaySpend` itself |
| 14 | MEDIUM to LOW | The player's own mana line was lost in four rare orders of events (a slow that ends first, an answer older than his word, two lost orders, a crash) | Each note was tested alone, not in a changed order | Each order of ours is marked where it is sent; a test for each sequence |

Proved again by taking each rule out: 36 new rules, and the 72 of the second round again.

## The fourth review, of the fixes for the third (the same day, before the push)

Three readers and a refuter for each; all ten findings were confirmed (two of them the same one).

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 15 | HIGH | The "once" of row 11 read any walk that had ended in this room. An old pull, minutes before, made the FIRST way out from a priest born there the 4 s tumble beside him: a kill in 9 of 36 simulated runs (one script, UNCHECKED), where the version before had none | The note `mnemWalkedOut` was written for another question and stands for the whole ripple. The test of row 11 made the note itself, always fresh and always from him | The note says that the step was one from him, 15 s at the most, and one of the others must have come along (`S._followedUs`). The same reading in the boss rule (v4.7.848) is corrected too |
| 16 | MEDIUM | Between 51.0 and 51.5% mana the second way out was the tumble, and two of his blows in its 4 s took us under half | The line was the price of one blow; a tumble takes two | The line is 51.5% |
| 17 | MEDIUM | A kept hit of a Dragon was not asked for its summons; and after a shield round it was a blast with no breath, which the game refuses, trip after trip | The list for the kept hit was made for the Magi. "A piece without its preparation" was a new shape that row 13 itself had made | `ataxiaBasher_dragonKept` makes the piece again from the breath and the mana of now |
| 18 | MEDIUM | A Dragon's refused blast fell through to INCANTATION (250 mana), and hellfumes, quake, flood and `crushbash` asked nothing | The fall-through of a refusal was not followed to its end | Each asks; a test for each rung under it |
| 19 | LOW | The player's mana line: a block asked for before his word, his own 56, an answer after a lost link (three orders of events); a false reason in the decision log | A time window ("10 s") stood where the count of what was sent was at hand | `P.statusRow` compares that count |

Proved by taking each rule out: 30 new rules, and the 14 older ones of the same functions again.

## For the checklists

- **A note that is read by a new rule:** when is it written, by whom, and how long does it stand? The test must let the real writer make it, for another reason and long before.
- **A refused rung falls to the next one:** follow it to the end, and ask the same question there.
- **A bound on a wait** needs the same bound on the reason that starts the wait again. Else the two make a loop of allowed steps.
- **A choice between two ways out** is asked again at the second one: what came along after the first decides it.

- **A death at high health:** list every vital and every affliction at the kill, not only health, and compare with the blows of the same enemy that did not kill.
- **A value that is kept from one situation for another** (the last hit, the last target): take it from the real writer in the test, in the worst situation that writes it.
- **A thing that replaces an order in the queue** must ask who gave that order.
- **A new floor or bar for a resource:** list everybody who spends it (the server, our own attacks for each class, a kept command) and every gate that leads back to the danger (the way back in, the end of a recovery, a class's own kite, the next room).
