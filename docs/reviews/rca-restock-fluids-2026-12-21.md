# Root causes: fluids from the shops' tuns (`levi restock cures`), v4.7.788, 2026-12-21

For the next refresh of the checklists. An independent review read the first version (`7356eb737`, rebased as `99351a968`) and ran most of its cases in a
probe. All faults were corrected before the push and reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | DIRECTORY (2.9 s of balance each, up to 11 in a row) went out in the tower, while bashing and in a fight. `goBlocked` only turns GO into DRY, and DRY still asked | DRY was "asks only", and until this release every ask was free. The new ask costs balance, and nobody read the old guard again with that in mind | `busyWith`, asked before EACH DIRECTORY and by GO. Tests: "no DIRECTORY in the tower", "a fight that is on already" |
| 2 | HIGH | No limit on the price but the cap. (a) The line's price became the new price and the buying went on: listed 90, charged 2000, 25 fills for 50,000. (b) Sold out went on to the next shop at any price | "Count what the line says that we paid" was read as "accept it". The tests had a price 11% off, never a wild one | (a) over 1.25 times the listing ends the run after that fill; (b) over twice the cheapest listing is not bought, and the price is said and shown. Tests: "more than 25%", "more than twice" |
| 3 | MEDIUM | A fight or a disconnect while the plan was made did not stop GO: the run began after it | The guards were made in `startRun`. Making the plan took only ELIXSUM and IR before; with 11 DIRECTORYs it takes about 35 s | One `guard` for the plan and the run. Test: "while the plan is made" |
| 4 | MEDIUM | `stop` with a FILL on its way: the game still took 90 gold, and the note said that it was missing. **The test asserted the fault:** its game did not fill after the stop | The test's hook replaced the answer of the game with silence, to make "stop" easy to count | `stop` waits for the open GET, FILL or BUY; a fight does not wait, and the PUT's watch reads that answer. Tests: "stop in the middle", "a fight ends it at once" |
| 5 | MEDIUM | After the fills our rift table stayed stale (it had missed three fluids the same day) | It was fixed for our own reading and not for the other readers of `ataxiaTemp.riftContents` | `IRE.Rift.Request` at the end of a run that filled the rift. Test: "asked anew" |

Four LOW faults of the first version: two cells of a table ran together (`short 1453caloric`), and **the test matched the glued text**; one failed walk ended the run for every
shop; the late rows of one DIRECTORY could price the next fluid; a fill line cut into two rows was counted without a look at its fluid.

## What the fixes found besides

- **The event `attacker class detected` comes once for an attacker and his class** (`class_detect/001`: the same pair only refreshes the timeout). So it cannot say
  that a fight is on. The older GO guard rested on it alone, with the damage line as its only backstop.
- **The GET had the same fault as the FILL:** a stop while the gold was on its way left it in the hand with no note. It was found by the question "which other command
  has an answer on its way?".
- **"Nothing matching 'meat' was found."** was in our raw file since 2026-12-16. The first version did not read it and waited 5 s for a listing.

## The second review: the fixes themselves (`90bf24854`)

Another reviewer read the fixes and proved each fault with the tests' own game. Corrected before the push too.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | MEDIUM | `busyWith` was asked before a DIRECTORY and by GO, never in the run: 51 fills, 2 walks and a new GET with an attacker present, or with autobash on | The first fix found that the class event comes only once, and used that for the plan alone | `busyEnds` before each walk, GET, BUY and FILL. Test: "a fight with no class event, or autobash" |
| 2 | MEDIUM | **A regression of the first fixes** (LOW 7): `mstop` was not listened to, and the player's own `goto` counted as a failed walk; the run walked on to the next shop | "A failed walk goes on" was written for all three ways a walk can end. Before, each ended the run, so nobody had to ask who ended it | Only `mmapper failed path` goes on. Tests: "mstop, or the player's own goto", "our own stop of the walk" |
| 3 | LOW | A disconnect with a GET on its way: up to 50,000 gold in the hand, and no note | The note was written from answers only | The note says what can have happened (`also`). Test: "a disconnect with a GET" |
| 4 | LOW | A BUY on its way at a fight: a false note, no purchase record. It was named in the first report as "not covered" | A BUY has no line that we know, so it was left | GMCP shows it (its item, or the exact price). Test: "a BUY on its way" |
| 5 | LOW | An answer after more than 5 s was lost: the timeout cleared `r.open` before the ending read it | The tests' game answers in under 1 s or never | The timeout hands the open command to the ending. Test: "an answer after more than 5 s" |
| 6 | LOW | A reload while the PUT was on its way said "no put-back was confirmed" | The watch was dropped at load, and no test reloaded in that second | The watch is made anew. Test: "a reload while the PUT" |
| 7 | LOW | The handler of `player death` never ran: nothing raises that event. **The test raised it itself** | The file of trigger 407 says so in a comment; nobody looked for the sender | `ataxiaRestock_onDeath`, called by trigger 407; the tests run that file |
| 8 | LOW | `(n > 0) and save() or true` is always true: "The buys were not saved to disk" could not print | No test made the last save fail | `n == 0 or save()`. Test: "the last save fails" |

## What the author can do before the review

- **Before you listen to an event, find the line that raises it.** A test that raises the event itself proves nothing about the game.
- **When a fix turns "it ends" into "it goes on", list every cause that ended it,** and ask of each whether the player did it.
- **A slow answer is a third case,** beside an answer and none. Give the tests' game an answer that comes just after the limit.
- **`a and f() or true` cannot be false.**

- **A command that is no longer free: read again every guard that was written while it was.** "It only asks" is a reason only while asking costs nothing.
- **A step that gets longer needs the guards of the step after it.** Ask how long each phase takes now, and what can happen in it.
- **A price from outside gets a limit on the day it is first read.** Test it with a wild number, not with one near the right one.
- **A test's game must go on when we stop.** An answer that is already on its way still comes: a hook that swallows it proves the fault right.
- **Read the output of a table once by eye** before a test pins its text.
