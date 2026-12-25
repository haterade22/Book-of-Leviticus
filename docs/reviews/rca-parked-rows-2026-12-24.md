# Root cause: a parked live check did not come back from a stored wade record, 2026-12-24

One reviewer (Opus) read the tools of the parked rows (`tools/live_proof.py`, `tools/fightlog_import.py`) before the push. Nothing of it reached main. The rule: a row that only a wade or a fight with one class can
show does not count against the cap, and it comes back by itself when such a play is read (`docs/live-checks.md`, "Parked rows"). Without the second half a parked row is a forgotten row.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The tool read the first line of a wade record as plain text. The scheduled job first puts a closed record into the store as `.log.gz` (`tools/wade_raw.py`) and then asks for the proof, so no parked row came back from any wade | The test wrote a plain `.log`, the shape that the client writes. That the job packs it first was in no test | `first_line` reads through `wade_raw.lines_of`, which knows both shapes. A test has a stored record. A record that cannot be read hides no other one |
| 2 | MEDIUM | A misspelled class parked its row for good: the cap did not count it, and no play has that class | The pattern took any word as a class | The class must be one of the game's (`tools/player_import.py` `CLASSES`). Else the row counts as open, and `live_proof.py check` names it |
| 3 | MEDIUM | Each row `a fight against <class>` came back after every fight | The author had written that no log names the opponent's class, and had not looked: 38 of our 71 stored fights name it in their first line (`attacked by Magi`) | The first line is read for both classes. When it names no attacker, each such row still comes back |

## Why each checklist missed this

`tests-and-tools.md` asks "can this gate pass a broken state?", and the reviewer found all three with it. The author's own pass did not. Two questions for the author:

- **A tool that reads a file: which steps of the job touch that file before it?** Take the test's file from the place, and in the shape, in which the job leaves it.
- **A sentence "no log says X": which command showed it?** Count it on the logs, and write the number.
