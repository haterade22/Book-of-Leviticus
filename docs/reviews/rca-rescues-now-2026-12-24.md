# Root cause: a refused rescue card was booked as drawn, 2026-12-24

The first cut of v4.7.858 (rescues that go while no round goes, `basher/024`). It reached nobody. Three readers (state, commands, triggers and saved data), each with a second reader who tried to refute: 15 findings, 14 confirmed, one
refuted. Several name the same fault.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH (one refuter), MEDIUM and LOW (the others) | A direct `ldeck draw` that the game refused (a second web, a balance just taken) got no answer. After 4 s the round or the door rule ended the record as "it may have landed": Morimbuul off for 300 s, Maran for 65 s, no charge gone. Until then the round's own, safe order of the same card was held back | The record of a draw had one reading for "no answer": hold the interval. That is right for a draw in the queue, which is repeated for 4 s. The new kind of draw went once, and its three tries were counted inside the same record, which others end too | A direct draw with no answer after 1 s is over and leaves no interval (`pendingDraw`); the tries have their own count with 10 s of rest. Tests "a draw that a second web refused costs nothing ...", "no answer: twice more ..." |
| 2 | MEDIUM | The direct order raced the queue. GMCP says `bal=1` some ms before the queued command that takes the balance again. The first cut knew this for a queued copy of the same order only, not for a queued attack or a step out | Each order had its own small settle rule, made from the one case in mind | One rule for all: `ataxiaBasher_queueRested`, balances up and the body free for 0.5 s. While rounds go, the round carries Morimbuul for 10 s after a web |
| 3 | MEDIUM | Each repeat of an unanswered heal restarted the second that Maran waits for it: 5 s with INTONE THI, 6 s with the phoenix. In 12 of our 16 deaths there were 1.3 to 6.6 s between 35% health and the end | The test "goes when it gave nothing" took the word balance and the mana away before the second reading, so the repeat never ran in it | The wait counts from the first try (`HEAL_AGAIN`); the test lets the heal repeat |
| 4 | MEDIUM | A rescue set aside another card's draw that was on its way. For a tower joker that means "no answer", and it is off for the session | The code came from the death room's hold, where it ran once a room. The new caller asks on each reading | Any draw younger than 1 s gets its answer first. Test "a joker's draw that the queue runs in this moment ..." |
| 5 | MEDIUM | An import of the package wiped the Depthswalker's list of words, and INTONE THI was off without a word until the next login | The list lives in a table that the script makes new at each load | The table keeps its words over a load; no list means "try" |
| 6 | LOW | The 8 hours of THI were lost at a restart; health around the line started the five tries again; a card that LDECK LIST did not show was drawn; Morimbuul went before Maran | | The hour is saved; the count ends by its own clock; the list is asked; Maran is first. A test each |

The refuted one: a second Maran draw would have spent an hourly charge. Our record has that case (2026-12-23 12:45:28.262): "This location is already protected by the power of such a legend.", and no charge was gone. No trigger read that
line; 011 does now.

## The second review: the fix round (two readers, a second reader for each)

Eleven findings, ten confirmed, one refuted (and one of the ten refuted later); two pairs name the same fault. Cause of the first: the fix of fault 1 mended the new way to send and not the old one, which has the same record.

| # | Severity | What was wrong | What prevents it now |
|---|---|---|---|
| 7 | HIGH | Fault 1 was still there for the ROUND's own draw of Morimbuul and Maran. A `cq all` deletes it, and 4 s later the round booked it as drawn. 2026-12-22 09:58:40.848: the draw, 42.342 `cq all`, then 12 more entanglements within the 300 s, with 3 of 3 charges there | No answer: 10 s of rest and no interval, for both ways to send. A pick that never went out keeps nothing, for every card |
| 8 | MEDIUM | The 0.5 s were judged only at a reading. In a silent hold the next line is the next blow | A timer asks at the end of the rest. An exception for Maran (at once) was measured and dropped: it wins 0.5 s in one of 22 falls to 20% health |
| 9 | MEDIUM, then refuted | "The round wants Morimbuul also with a broken arm, and the game refuses each draw." I built a stop for every card with one arm out. The third reader found three draws in our records: one went with one arm broken, one with both, one was refused | The stop is out again. An arm was out at 1 of 21 falls to 20% health (2026-12-22 09:57:36.640, 9%) |
| 10 | MEDIUM and LOW | The round picked Morimbuul before Maran, and a card that LDECK LIST did not show | The order of the rows, and the same question as the direct draw |
| 11 | MEDIUM | `satiation` took the equilibrium before a heal that was due in the same moment | It asks the rescues first |
| 12 | LOW | `satiation` went at the first `bal=1`, when the queue runs | `ataxiaBasher_queueRested` |
| 13 | LOW | The direct `transmute` has no limit of tries when the game refuses it without a line that we know | Left: the round has always done the same, and it costs no balance |

**From another session's readiness check of the Monk**, in the same function: the Hunter's Avatar round had no `transmute` (HIGH: the next round always waits in the queue, so the direct order never has its turn there), and with Font of
Creation it spent the mana that is our life (LOW). Both mended here.

## The third review: the second fix round (one reader; its findings read at the source)

One MEDIUM (fault 9 above, and the false game fact behind it, which stood in two documents) and two LOW, all mended: a rescue that set the other rescue card aside gave it 10 s of rest; and "ldeck draw X" was echoed every 4 s for a pick that waited
behind a shut gate, because the old interval stamp no longer stopped it. It is told now when the draw goes out.

**Found beside it:** `satiation` (Healing Metabolism) asked for the equilibrium only. 29 of the 49 that ran came late, out of the balance queue, and 6 held a step or tumble that was ordered already for 2.2 to 3.6 s
(OURS, raw records of 2026-12-21 to 24).

## For the checklists

- **A new way to send an old order: read every place that ends its record, and ask what "no answer" means there.** Refused, eaten and landed are three facts.
- **A test that says "and when it gave nothing, the next one goes" must let the first one repeat.** Taking its means away in the test hides the repeat.
- **A fault in what ends a record is a fault for every sender of that record.** Count the senders and the enders before the fix, not after the second review.
- **A rule "wait N seconds" that is asked only when the game speaks can wait for ever.** Give it a timer.
- **One refusal of one card is not a rule for all cards.** Before a stop is built on a refusal, search the records for the same order that went through in that state.
- **GMCP's `bal=1` is not "free to act".** The game's queue goes first. An order beside the queue waits until the queue has run.
- **A script that makes a table new at load: who fills it, and when does that happen again?** An import is a load without a login.
