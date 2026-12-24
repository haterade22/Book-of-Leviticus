# A shared store for the laptop and the desktop (ledger T9)

The maintainer, 2026-12-21: "Maybe we should put those computer resources on onedrive or google drive or something you can reach
regardless of if we are on a laptop, or computer or desktop". State: the copy tool is BUILT (`tools/shared_store.py`, test
`tools/test_shared_store.py`), with the databases and the analysis files since 2026-12-23. The databases and analysis part has
run on test folders only.

## What was already shared

The Mudlet profile is in OneDrive on both computers, so the decision logs and the databases in it need no tool.

## What the tool shares

Store: env `LEVI_SHARE`, else `<OneDrive>/LEVI`. One folder per computer, and a computer writes only into its own, so OneDrive has no
two writers of one file.

| In `<store>/<computer>/` | From |
|---|---|
| `tasks/ledger.jsonl` | the task ledger (`LEVI_TASKS`), up to its last whole line |
| `memory/*.md` (another start folder: `memory/<folder>/*.md`) | the Claude memory folders of this project |
| `wades-raw/<profile>/<name>.log.gz` | closed records in the client's folder (`%LOCALAPPDATA%/LEVI/wades-raw/`) |
| `wades-raw/stored/<name>.log.gz` | closed records that `tools/wade_raw.py` had already moved to `.wades/raw/` beside the worktrees |
| `db/<name>.db.gz` | every `*.db` directly in `.wades/` beside the worktrees (`LEVI_WADES`) and in `%LOCALAPPDATA%/LEVI/db/`; one name in both: `.wades` wins, and a line says so |
| `reports/...`, `analysis/...` | the files under `%LOCALAPPDATA%/LEVI/reports/` and `%LOCALAPPDATA%/LEVI/analysis/`, same paths |
| `manifest.json` | size and sha256 of each file, and when the push ran; for a database also its unpacked size and when the copy was written |

```
python -B tools/shared_store.py push [--dry-run]     # copy ours; deletes nothing in the store
python -B tools/shared_store.py status               # each computer, its last push and open tasks; what of ours waits
python -B tools/shared_store.py tasks [computer]     # the other computer's open tasks, read only
python -B tools/shared_store.py get wades            # their records into %LOCALAPPDATA%/LEVI/wades-shared/<computer>/<profile>/
python -B tools/shared_store.py get db               # their databases into %LOCALAPPDATA%/LEVI/shared/<computer>/db/
python -B tools/shared_store.py get analysis         # their files into %LOCALAPPDATA%/LEVI/shared/<computer>/reports/ and analysis/
python -B tools/shared_store.py get all [--dry-run]  # all three
```

It refuses a store inside a git work tree and a OneDrive folder that is not there, skips a file over 100 MB, and `status` names OneDrive
conflict copies and leftover temporary files in our folder. A source that cannot be read gives exit 1. A ledger that does not continue
the stored one is written only after the stored one was saved as `tasks/ledger-replaced-<time>.jsonl`, and an empty note never goes over
a note with text. An unchanged wade record is not read again (its source size and time are in `manifest.json`).

## Databases and analysis

**A copy, not the live file in OneDrive.** A SQLite database is more than one file while it is written (`-wal`, `-journal`), and
OneDrive syncs each file on its own, at any moment: the other computer can get a mix that does not open, and two computers that
write make conflict copies, not a merge. So each computer keeps its database at home and pushes a snapshot.

- The snapshot is SQLite's backup API from a read-only connection into a temporary folder outside the store, then
  `PRAGMA quick_check`. A writer at work does not spoil it: committed rows are in it, open ones are not.
- A file that is empty, is not a database, or stays locked for 2 s is `not read` (exit 1), and the stored copy stays.
- Limits: 1 GB for the database, 100 MB for the packed copy. Over either: a line, and no copy.
- A database is not snapshotted again while its size and time are as before and no `-wal` with content is beside it. With such
  a `-wal`, each `push` and `status` takes a snapshot to compare.
- Reports and analysis: only `.html .md .json .jsonl .csv .py .lua .sh .sql .txt`, nothing that starts with `.`, and no file or
  folder whose name has `token`, `secret`, `password`, `credential`, `.env`, `.key` or `.pem` (named in a line; the same for a
  database). The NAME is what is checked, not the content.
- `get` writes only under `wades-shared/` and `shared/`, never over this computer's own databases. A fetched database must pass
  `quick_check` before it replaces the older copy. `shared/` is a read copy: a change made there is lost at the next `get`.

## Open

- Databases outside the two folders are not shared (`.chat/`, `.classleads/` beside the worktrees; the ones in the Mudlet
  profile are in OneDrive already).
- A push that is killed can leave a snapshot in the temporary folder of the system (`levi-db-*`).
- The first real `push` on each computer (start with `--dry-run`). The raw records can be up to 2 GB a computer of OneDrive space.
- Nothing runs `push` by itself: no timer, no hook, no call from `wadelog`.
- A merge of the two ledgers is not built: each computer keeps its own, and `tasks` only reads the other. Memory notes are copied,
  never merged back: a rule written on one computer is copied to the other by hand.
- `tools/wade_report.py` makes its wade numbers from this computer's copy of the profile only. The readers of the raw records (`mob_db`, `minmax_db`,
  `live_proof`, `supply_use`, `food_use`) read `wades-shared/` too (`wade_raw.every_record`, 2026-12-24).
- Old records stay in the store after the local limit deletes them: the store only grows.
