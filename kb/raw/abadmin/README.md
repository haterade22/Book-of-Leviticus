# kb/raw/abadmin: the game's ABADMIN SHOW records

Each `.txt` file is one answer of `ABADMIN SHOW <id>`, as the game sent it: evidence, never edited. How the
records are captured and what the fields mean: `kb/README.md`, "Capture tools" (`kbcapture abilities`).

## File names, and which file is in force

- `<skill>_<ability>_<id>.txt`: the first capture of an id. The full run of 2026-11-13 filed 3079 of them, and
  single captures were filed this way until 2026-12-16 (ids 3297-3308, commit `db2eda95`).
- `<skill>_<ability>_<id>@YYYY-MM-DD.txt`: a later capture of an id whose record the game has CHANGED (its text,
  its name or its skill). The date is the day of the capture.
- **The newest capture of an id is the record in force**: the latest date, and a name with no date is older than
  every dated one. The older files stay as history. Nothing is ever deleted or edited.
- Every reader of this folder takes one file per id through `tools/kb_abadmin.py` (`newest_files`, `load_records`):
  `kb_abadmin.py` itself (abadmin.json, abadmin-vs-wiki.md, battlerage.md, shield.md; abadmin.json names the
  older files in `history`), `kb_threat_matrix.py`, `kb_attack_map.py` and `kb_capture_import.py`. Tools that
  read `kb/classes/abadmin.json` (`kb_timing.py`, `opponent_model.py`, `boon_battlerage.py`) get the same choice.
  Tests: `tools/test_kb_abadmin.py`, `test_kb_capture_import.py`, `test_kb_attack_map.py`.
- `tools/kb_capture_import.py` follows the rule: a record that is the same as the file in force writes nothing; a
  changed one gets a dated file. Blank lines do not count (`kb_abadmin.same_record`): a capture through Mudlet's
  MCP drops them, `kbcapture` keeps them.
- The id is the one in the record's own first line (`Ability: <name> (Record #<id>)`), not the one in the name.
- `abadmin-vs-wiki.md`, "Records the game has changed", lists every id with more than one file.

## The re-capture of 2026-12-16

The whole list was asked again on 2026-12-16 (about 19:00-20:30 Central, the maintainer's client, through
Mudlet's MCP), and each record that differed was asked again alone to confirm it. 24 records had changed, and
each is filed with `@2026-12-16`:

| Ids | What changed |
|---|---|
| 523 Duality, 2082 Combination, 2098 Doublewhirl (Weaponmastery) | Skillpoints required: 8999, 8000, 8000 became 7999 |
| 737 Transfix, 1222 Scan, 2527 Yield, 3166 Harrying | spelling only |
| 2517 Discipline | "The true knight" became "The true warrior" |
| 1204 Darts (Woodlore) | the darts are now venom-tipped: each dart carries a venom of your choice, five darts, a vial of venom needed (the syntax already had ENVENOM DARTS) |
| 2753 Anoint (Zeal) | the ash is in the "Ruins of Targossas" (was "Ruins of the Dawnspear") |
| 3059 Connection (Anathema) | adds: power in Anathema is severely limited until the connection with the Eschaton is fully realised |
| 3170, 3174, 3175, 3176, 3182, 3183, 3184, 3186 (Composition songs) | each states "When refrained: ..." and "Finale: ..." (`kb/combat/bard-composition.md`) |
| 3230 Siege (Woe) | syntax `RECITE SIEGE <direction> [<direction> ...]`: aimed at a room up to 5 rooms away, outdoors, not sieged in the last 30 s; adjacent rooms take lesser damage. Was: a random room in the area with people in it, channelled |
| 3293-3296 | new Secretskill abilities, see below |

Ids 98 and 1871 looked changed in the sweep; asked again alone they were the same (another line had landed in
the capture). One line of our own client, `(LEVI): SYNTAX -- a command was rejected...`, came between the lines
of 3293 and is left out of its file: it is not the game's.

## Ids 3293-3296: empty slots that now hold new abilities

In the full run of 2026-11-13 these four ids were EMPTY SLOTS: `Ability:  (Record #3293)` with no name, no skill
and 0 skillpoints (`unknown_unnamed_3293.txt` to `unknown_unnamed_3296.txt`). They named no ability, so no
ability was taken away: the game filled the slots. Since 2026-12-16 they are Secretskill abilities of the
Rienhala, a spider companion (with 3297-3306, filed in `db2eda95`):

| Id | Ability | Skillpoints | Syntax |
|---|---|---|---|
| 3293 | Rienhala | 1 | (none in the record) |
| 3294 | Pala'nakh | 20999 | passive |
| 3295 | Skewer | 5999 | SPIDER SKEWER <target>: shatters a magical shield (aggressive, bypasses shield/prismatic) |
| 3296 | Lacerate | 15999 | SPIDER LACERATE <target>: bleeding, doubled with haemophilia (blocked by shield/prismatic) |

The ABADMIN LIST of 2026-12-16, about 17:25 Central (3,086 abilities up to id 3308; commit `db2eda95`), lists all
four under Secretskill. The old empty files stay as history; the generators read only the dated files, so no
page maps an empty slot to these ids (`test_kb_abadmin.py`, `test_a_reused_id_maps_only_to_the_new_ability`).
The cooldown lines of 3295 and 3296 end in `3.00 seconds of`, as the game sends them (as for 3297-3306).
