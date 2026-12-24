# The player data pipeline (ledger T90)

The maintainer, 2026-12-23: "how do players use the database and our analysis for their system that they get off of our github and how do we get their data
and analysis while asking them for it automatically? the whole pipeline".

**Step 1, state on 2026-12-23:** built: `tools/player_stats.py`, `data/levi-stats.json` in the package, the loader and its line on the boon screen, and since v4.7.843 the daily read of a newer file from
the public repository with `levi stats [on|off|now]` (`.claude/projects/mnemosyne/10-wade-log.md`, "The numbers for every other player"). Step 2 (the question, `levi share on|off`) is built in v4.7.841 with way A behind it: after a yes each wade ends with a link that writes the file, and the player sends it by hand. Step 3 (the import) is
built in its first half: `tools/player_import.py`, see "4. Merge". Step 4 (the receiver) is not started. The table below is the state before step 1.

## The state on 2026-12-23

| Step | Today |
|---|---|
| Record | Each player's LEVI writes its own wade journals (`<profile>/wades/*.jsonl`, `mnemosyne/020`). Works without us |
| Analyse | `tools/wade_report.py` writes `<profile>/wades/insights.json`. It needs Python and this repository, so only the maintainer has that file |
| Use | `R.insights()` (`mnemosyne/020`) feeds the boon scores, the rows on the boon screen and the damage shares. **For every other player it is empty**: they get the rules that we wrote into the code, and none of the measured numbers |
| Send | `levi share` writes one cleaned file; the player attaches it to an issue by hand (`misc_scripts/061`). Nobody is asked for it |
| Merge | Nothing reads such a file into a common database |

## The pipeline

```
player's wades -> levi share (cleaned, only after a yes) -> receiver -> import + checks -> common database
      ^                                                                                        |
      +---- LEVI reads it <- stats file in the public repository and in the package <- statistics
```

### 1. Down: our numbers reach every player

- `tools/player_stats.py` makes `data/levi-stats.json` from `insights.json`. A LIST OF WHAT MAY GO: `affn affw affs dmg off boon_usage procs focus shields resources stat_pools
  abil`. Never `top`, `news`, `head`, `waves` (they speak about one player's deaths) and never `armour` (our own armour). It carries a format number, its date and the sample sizes.
- The package holds that file, so a new install has it at once. LEVI also asks the public repository for a newer one, at most once a day; `levi stats off` stops that.
- Order of use in `R.insights()`: the player's own `insights.json`, then the newer of the downloaded and the packaged file. The boon screen says whose numbers it shows.
- It is data, never code: parsed as JSON, checked by type and size, and a bad file is ignored.

### 2. The ask: one question, one answer, kept

- After a finished wade LEVI asks once: what goes, what never goes, and three links: yes, no, show me the file. No answer = asked again after the next finished wade, three times at most.
  A no is final until the player types `levi share on`.
- Nothing leaves the computer without that yes. `levi share off` ends it at any time.

### 3. Up: the receiver

| Way | For the player | Cost and risk |
|---|---|---|
| A. An issue with the file attached (today) | a GitHub account and four clicks for each file | none; few will do it |
| **B. A small upload service (Cloudflare Worker + R2)** | nothing after the yes | free at our size; the maintainer needs a Cloudflare account; limits on size, rate and format against junk |
| C. A Discord webhook or a form | nothing | refused: the address is a secret in a public package, and anybody could write to it |
| **D. A Discord server of ours with one channel for the files** (the maintainer's idea, 2026-12-24) | two clicks and a drag for each file, with an account that most players have | free, no program to run and no secret in the package: LEVI holds only the invite link. Our file is 3 MB at most (`D.MAX_BYTES`), a free account may send 20 MB (WEB, 2026-08). By hand at first: the maintainer saves the files and runs `tools/player_import.py add`; later a bot on the maintainer's computer can fetch them, its token stays there |

The maintainer, 2026-12-24: "I have a cloudflare account., I'll look into it more. Maybe a discord or something." Open: which one.
Recommendation: D first, because it needs an invite link and one changed line in `misc_scripts/061`, and players can ask questions in the same place. B when more than a
few players send: it is the only way with nothing to do after the yes (free limits, WEB 2026-12-24: 100,000 requests a day, 10 GB stored). A stays as the way that always works.

### 4. Merge

- **Built (2026-12-23): `tools/player_import.py add FILE...` and `report`.** It takes only the rows and fields that `levi share` writes (it reads the lists KINDS and WHO from
  `misc_scripts/061`, so there is one list), checks type, size and depth of each value, the time, the ripple (0 to 200) and the class, and refuses a file with more than 2% bad rows.
  A sender gets a random id. The next file of a sender is known by the random number in its first line (v4.7.843) or by a `start` row that we have, and only its new rows are taken. The store is `%LOCALAPPDATA%/LEVI/players`, outside git
  and apart from our database. Tried with one file of our own: 6,252 rows, 21 wades, 0 dropped; the same file a second time added 0 rows. No file of another player has been read yet.
- **Open:** a limit on each single number (a hit under 200% of the health), the statistics over all senders, and the two rules below. They need real files of at least three senders.
- Each row keeps its source: OURS or ANOTHER PLAYER (rule 5 of the knowledge base: their artefacts are not known). One sender counts for at most 25% of a number, and a number is
  published only from three senders or from ours.
- Then the statistics are made again, and step 1 sends them out with the next release and into the public repository.

## Order of work

1. Down: done (v4.7.843).
2. The ask, and `levi share on|off`, with way A behind it.
3. The import, tested with our own share files.
4. The receiver, when the maintainer has chosen it (D or B above).
