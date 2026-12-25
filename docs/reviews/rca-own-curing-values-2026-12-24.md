# RCA: one cure wrote LEVI's values over the player's own curing values (2026-12-24)

**Severity: HIGH** (a player's settings on the server changed with no command and no line; every version with the swaps, also the
public ones). Found by the second fresh reader of the public pages, who checked the sentence "until then your order stays".

**What happened.** On the curing set `normal`, `ataxia_defaultPrioAff` answered from the package's table for every row. The swap
code (`Algedonic.RestoreSwaps`) asks after each cure whether the server's value equals that answer, and writes it when it does
not. Played in the whole package as a new player with four values of their own (OURS, mock client): the sync said "6 priorities
differ from the package and were LEFT as they are"; one cure of clumsiness wrote impatience 12 -> 4 and slickness 14 -> 3; a cure
of paralysis 9 -> 3, of asthma 13 -> 7. No swap had been up. With nothing read yet the value counted as 0, so the write went out too.

**Why it stood.** The rule "a set's own values answer a restore" was built for the class sets, where the maintainer had values of
his own. On `normal` his values ARE the package's (0 rows differ in his save), so for him the two are the same and no log could
show it. The curing sync (2026-12-16) then promised "never a blind overwrite" for its own writes; nobody asked who else writes.

**The fix.** `normal` follows the rule of the class sets (`ownSet`, `restoreValue` in `ataxia/002_Prio_Management.lua`): the list
that the game printed in this session holds the set's own values. The login reads it, hidden; before it nothing is written.
Tests: "the player's own values on normal" in `test_curing_sync_2026_12_16.lua`.

**The first fix was wrong, and a review found it before a release** (one Opus reader, 2 HIGH, 5 MEDIUM). It left `normal` a special
case and let the sync's report in the SAVE name the player's rows. (1) That report is as old as the last sync: a player who had
taken the package's order with `reset prios` since then got the old values back. (2) A number typed on another set, after a
`curingset switch` typed by hand, went into the report of `normal` and into the save. (3) An `apply` that a fight stopped, a list read at
a class switch, a swap whose value equals the row's own: each left the report and the server apart. The rule that the
class sets had needed none of these patches; (2) was open there too and is closed for all sets (`ataxia_prioSwitchSeen`, trigger 815).

**The second form had a CRITICAL fault, and the second review found it, also before a release** (one Opus reader: 1 CRITICAL, 2 HIGH, 3 MEDIUM,
4 LOW, all reproduced on the bench). To follow a switch that the player types, 002 asked "did we send this one?", and the answer came
from ONE mark that the first line used up. `classDetect` sends two switches inside one round trip (54 ms apart, the answers 96 and 104 ms
after their commands: `kb/raw/logs/ours/2026-12-17_194826_Arcturus.log`:4279-4378). Our own first line then counted as typed: a swap in that gap was booked on
the set that we had left, and the read that follows a typed switch took the raised number for the other set's own value, for good. A swap on its way during a really typed switch
ended the same way. I had seen the two switches when I read the code again before that review, and called the case rare and harmless
without a test. **The rule that closes all of them:** the game answers in the order of the commands, so each command that
has no answer yet belongs behind the line that just came. Each switch has its own mark, and a write without an answer is
booked on the set that the line names (`landedIn`). The other findings: a class set that does not exist made each wanted swap ask
for the list again and print it (12 lists in 120 s; a new player has none of the maintainer's class sets, so this was his every fight), a typed
switch did not stop `reset prios`, and a swap ended by the player's own number hid each later number.

**The third review found that the rule was not applied everywhere** (one Opus reader: 1 HIGH, 5 MEDIUM, 5 LOW, also before a release;
OURS, bench). The HIGH: the player types a switch to the SAME set just before ours. The line was matched to our mark by its name
alone, although the restores that left with our switch had no answer yet, so it could not be ours. The reader's random search had 52
wrong end states in 1600 runs with a typed switch and 0 in 800 without one. After the first repair 5 were left: an expected line was
picked by its kind and not by its age. With the oldest first, the same search has 0 in 1600. Three of the MEDIUM ones are older than
this work: a mark with no swap behind it undid a typed number, and a switch typed during a curing sync or a hunt sent
rows into the typed set (58 rows in the reader's case; 0 in the same case now).

**The re-check of that repair found one more HIGH in it** (a short reading, 1 HIGH, 2 MEDIUM, 2 LOW). "The oldest first" needs every write
to get its line. A restore that the game had refused left an expected line behind; the next restore's line was given to it, our own switch
counted as typed, and in a set not read yet the player's 12 was lost to the table's 4. Now a write that is 10 s old, or that was out
when the game refused one, stands behind the others, and a listed value that we never wrote is the player's.

**The rule itself, counted** (OURS, 2026-12-25): in 38 fight logs with 566 priority rows and 205 switches, 771 answers came, and none of
them before the answer to an earlier command. 11 switches went out while another one had no answer. The median lag is 0.13 s, the longest
3.1 s. No refused write is in these logs.

**Why the tests did not see it.** The bench had a queue, and each test emptied it before the next step. So the state between two answers,
where all of these faults sit, was never entered. The new cases deliver the queue line by line (`upTo`).

**What would have found it sooner.** (1) A promise in a text ("your values stay") needs a list of every writer of that value, not
the one module that makes the promise. (2) A default that equals the maintainer's own setting hides the fault from him: a test of a
setting needs a player whose value is another one. (3) Before a second rule is built beside a first one that works, ask why the first
one does not fit. "The maintainer should see no new command" was the only reason here, and it cost one hidden list a login.
(4) A race that one sees while reading is a test to write, not a likelihood to judge: our own logs held it twice in one minute.
(5) Code that asks "was this line ours?" needs the list of ALL commands on their way, and a test in which two are.
(6) When a rule closes a class of faults, go through each place that matches a line to a command and ask whether it follows the rule:
two of them still matched by name or by kind. (7) A random search over the order of commands and answers, with the end state of
the server as the judge, found in under two minutes what two readings had missed. It belongs to the first test of such code.

## The review of the merged state (2026-12-25, before v4.7.861 went out)

| Fault | What it cost | Why it was missed |
|---|---|---|
| HIGH: with a `config pagelength` shorter than the list (10, 20, 27; the list has 28 rows) the read ended at "[Type MORE", so there was no list, and a swap on `normal` now needs one | no emergency swap at all, for a player with a short page length (bench: 0 writes; that the game pages this list is not captured, live check 994) | the maintainer's page length is 60; the same trap was row 1 of `rca-new-player-2026-12-24.md`, and nobody asked which other answers of the game we read |
| MEDIUM: after an import while we play there was no list until the first swap asked for it | the first swaps of that fight waited for the next affliction | the login was the only reader |

The repair waits for the next page through a prompt and lines of the fight (`readLine`, `read.moreAt`): the reviewer's proposal ended the read at the prompt that the game prints between two pages.
`ataxia_prioImportRead` reads the list after an import. A number that the player types while our swap of that affliction is up is lost when the swap goes back; the changelog says so.

The second look at that repair found two more: a line "You have set ..." between two pages is newer than the list, and the end of the list wrote the old value over it, so a
swap stayed up for good (HIGH, only with a short page length); and a list whose last page began in a blackout was taken with rows missing. An answer that comes in parts is a
picture of the moment of the question: note what is heard while it arrives, and let that win (`read.heard`, `read.own`, `ataxia_prioListEnd`).
