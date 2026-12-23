# kb/raw/help: the game's HELP scrolls

Each `.txt` file is one HELP scroll as the game sent it: evidence, never edited. Filing, the manifest
(`_manifest.json`: capture date, command, sha256) and the generated index (`kb/help/INDEX.md`) are described in
`tools/kb_help.py`.

## File names, and which file is in force

- `<number>_<slug>.txt`: the first capture of a scroll.
- `<number>_<slug>@YYYY-MM-DD.txt`: a later capture of a scroll whose WORDS the game has changed. The date is the
  day of the capture. A different line wrapping is not a change.
- **The newest dated file of a scroll wins; the older file stays as history.** `tools/kb_help.py` (`in_force`,
  `file_date`) lists, indexes, searches and asks again only for the file in force, and `import` files a changed
  scroll as a new dated file. Same rule as `kb/raw/abadmin/` (`tools/kb_abadmin.py`, `file_date`).
- A dated file has the scroll's own first line, like every other file; its source is in its manifest row.
- A capture noise line (a death, "Kill breakdown for ...", a ship sinking, a prompt) is not part of the scroll and
  is left out before filing. Other players' names in such lines stay out of git.

Re-capture of 2026-12-16: `kb/changes/2026-12-16_help-recapture.md`.
