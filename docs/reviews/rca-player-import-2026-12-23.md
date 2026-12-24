# Root cause: one stranger's file stopped the report for all, in the first cut of `tools/player_import.py`, 2026-12-23

One reviewer (Sonnet, tier 2) read the branch before the push and showed each fault by running the code. It reached no one: no player's file had been read.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | A row of the right kind with a value of the wrong type (a ripple of 2.5, `kills` as a text) was stored, and each later `report` ended with an error for every sender; the error could print the file's text | The checks asked for size, and the author's tests used rows of the right types. The reader of our own journals trusts its rows | `add` reads the rows as wades before it stores them; `report` takes each sender apart. Tests: "what cannot be read as wades is not stored" |
| 2 | HIGH | The class list said "Gold Dragon"; the game says "Golden Dragon". Each row with `who` was dropped, so the whole file was refused | The list was typed from memory and not looked up in the code, which has the name six times | The list, and a test with the names. A file of the shipped `levi share` now runs through the import in a test |

Also corrected: a number that made the reader build a list without end, a whole number of 400 digits, the same rows taken twice when a denizen got a name, a file with a byte order mark.

Known limits, written in the tool: more than 3 MB of records between two files gives a player a second id, and a copy of a public file joins its sender.

## For the checklists

`tests-and-tools.md` found it. The question for a tool that reads a stranger's file: **does every later command still work after the worst file that this one accepts?**
