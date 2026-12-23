# kb/raw/live/affliction_show: the game's AFFLICTION SHOW answers

Each `.txt` file is one answer of `AFFLICTION SHOW <name>`, as the game sent it, under a `#` line that names the
command and the time of the capture: evidence, never edited. `tools/kb_affliction_db.py` turns them into
`kb/afflictions/afflictions.json` and `database.md` (`--check` in CI).

## File names, and which file is in force

- `<name>.txt`: the first capture of a name (most of them 2026-10-10 and 2026-10-24, `kbcapture afflictions`).
- `<name>@YYYY-MM-DD.txt`: a later capture of a name whose answer the game has CHANGED. The date is the day of the
  capture.
- **The newest capture of a name is the record in force**: the latest date, and a name with no date is older than
  every dated one. The older files stay as history (`history` in `afflictions.json`); nothing is deleted or edited.
- A log keeps the line of its own day. So a message the game changed stays in `afflictions.json` as `older_msgs`,
  and the log parsers (`kb_replay.py`, `kb_events.py`, `opponent_model.py`) match it too: mycalium's cure line said
  "crystalise" until 2026-12-16, and `kb/mechanics/replay.md` lost 4 cures of old logs without it.
- `tools/kb_capture_import.py` follows the rule: an answer that is the same as the file in force writes nothing
  (the `#` line with its time and blank lines do not count, `kb_affliction_db.same_show`); a changed one gets a
  dated file. Tests: `tools/test_kb_affliction_db.py`, `tools/test_kb_capture_import.py`.

## The re-capture of 2026-12-16

Asked again on 2026-12-16 (about 19:00-20:30 Central, the maintainer's client, through Mudlet's MCP). **Each of
these files is a PARTIAL capture**, as its `#` line says: the record's last line (the CadmusCurse flag) was lost,
and so was any wrapped continuation line that the file does not show. Only the fields shown are filed.

| Name | What changed |
|---|---|
| airfisted | "A windy gale prevents parrying." (was: hinders attempts to parry, and the movements of Chaos orbs) |
| generosity | "causes your passive curing to be given to your allies in the room instead of yourself" (was: you give away your material possessions) |
| itching | the afflicted line is "A terrible urge to scratch yourself bloody comes over you." (was "to itch yourself") |
| mycalium | the cured line spells "crystallise" (was "crystalise") |
| tenderskin | applying salves causes health AND mana damage (was: mana damage) |
| ablaze, burning | spelling: "unsurprisingly" (`ablaze` still answers with the Burning record) |
| exhaustion (NEW) | lowers critical strike chance, stacks up to ten times, fades after a duration (Default time 30 s); no curative cures it, random and passive cures mitigate it |

The same evening, by the coordinator's report (the LIST capture itself is not filed here, and
`kb/raw/live/affliction_list.txt` is still the list of 2026-10-24, which has no `exhaustion`): nine old names are no
longer in AFFLICTION LIST: ablaze, bleeding, disfigurement, drowning, epidermal, freezing, nocaloric, stinky,
temperedhumours, and six of them no longer answer SHOW (which six is not filed). Six of them (bleeding, drowning, epidermal, nocaloric, stinky, temperedhumours) already answered
"There is no such affliction." in 2026-10 (`database.md`, "Names the game did not recognise"); ablaze, disfigurement
and freezing still answer with the record of burning, disloyalty and a frozen body.
