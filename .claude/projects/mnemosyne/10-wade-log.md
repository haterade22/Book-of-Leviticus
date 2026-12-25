# The wade log and the wade analysis

The maintainer, 2026-12-03: *"I want a system to track our wades, our race, stats, class and tracks the boons selected,
tracks how many levels we got through, what did we die on (ripples), what did we die to? [...] We need to keep this in a
database locally [...] This process/system should be as automatic as possible and even on a timer to conduct analysis every
maybe 1 to 2 days automatically conduct analysis and recommend better solutions either to our system, our boon selections,
we died to this mob every time and maybe we need a different strategy."* And: *"when we die in the wade [...] automatically
capture the log from mudlet and then analysis why we died and fix the system. Automatic as possible."*

Six parts. Nothing has to be started by hand, except the release of a fix.

| Part | Where | What it does |
|---|---|---|
| The recorder | `mnemosyne/020_Wade_Log.lua` (global `ataxiaWades`), in the package | Writes facts, one JSON row per event, to `<profile>/wades/<start>.jsonl`. Concludes nothing |
| The raw record | `misc_scripts/026_Fight_Log.lua` (`ataxiaFight.wade`), `011_Lag.lua`, `tools/wade_raw.py` | Every line, prompt, send and gmcp change of a wade with its millisecond, and the lag (section "The raw wade record") |
| The database | `tools/wade_db.py` | Joins the rows into wades, adds the older history (`mnemosyne_history.lua` and the season archives `mnemosyne_archive_s<N>.jsonl`), writes `<repo>/../.wades/wades.db` (SQLite, beside the worktrees, outside git). Always rebuilt from its sources |
| The analysis | `tools/wade_stats.py`, `tools/wade_report.py` | The numbers, the advice, `report.html` and `insights.json` in `<profile>/wades/`, and a review by Claude |
| The deaths | `tools/wade_death.py` | For each death: its log, the cause against our code, and, when our code can be better, a tested fix on a local branch |
| What a denizen does | `tools/mob_db.py` | Every attack of every denizen, not only at a death: damage by type, its own afflictions, rhythm, and what the ongoing effects add (section "What each denizen does to us") |
| The denizens | `tools/denizen_deaths.py` | One record per denizen that killed us or hurt us: its attacks, afflictions, timing, damage types and counter-play (section "The denizens that kill us") |

## Commands

In the client: `wadelog` (is it recording, which file, how old is the analysis), `wadelog report` (opens the page in the
browser), `wadelog advice` (the advice again), `wadelog on` / `wadelog off` (saved). It is on by default and needs no
tracker token. `wadelog revel on` / `wadelog revel off` (this session only): the Revel pairing lines, below.

In the repository:

```bash
python tools/wade_report.py                  # rebuild, write the report, print the advice
python tools/wade_report.py review           # the same, and ask Claude now
python tools/wade_report.py deaths           # the same, explain each new death now, and make one fix now
python tools/wade_report.py done 2026-12-03_141240 "v4.7.587: ..."    # the change that this death asked for is released
python tools/wade_report.py fixes off        # the timer explains deaths, and changes no code
python tools/wade_report.py reviews off      # the timer asks Claude nothing at all (the report goes on)
python tools/wade_report.py faults on|off|report   # the fault detectors (below); default report = records only, no fix
python tools/wade_report.py faults exclude 2026-12-14_130945_flag <reason...>   # a test FLAG leaves the weekly counts and the hand-off; `include <id>` takes it back
python tools/wade_faults.py scan --days 3   # the detectors on the real data, printed, nothing written
python tools/live_proof.py check               # every Open row of docs/live-checks.md is classified in docs/live-checks-proof.json (below)
python tools/live_proof.py parked --log <record>   # the parked rows that this wade or fight can answer (`docs/live-checks.md`, "Parked rows")
python tools/live_proof.py scan --dry --out <folder>   # which rows the logs prove: a copy of state.json, nothing posted
python tools/wade_strategy.py run --dry --out <folder> # the decision of the week on the real database: nothing posted
python tools/wade_report.py strategy acted|declined|reopen <key> [note...]   # the maintainer's word on the weekly advice
python tools/wade_report.py install-task     # the Windows task "LEVI wade analysis"; remove-task takes it away
python tools/wade_db.py sql "select class, count(*), avg(last_ripple) from wades group by class"
```

**The task belongs to the desktop only** (the maintainer, 2026-12-21: "Desktop for the scheduled wade report"): never `install-task` on the laptop.
The task runs `wade_report.py auto` of the MAIN checkout every 15 minutes. Most runs find nothing to do, and end in a moment without a
word. A new death is explained at once. When the log has new rows, only the numbers are made again (2 s, no word in `auto.log`): the boon screen
has the counts of the running wade, and the advice is not said again. The report is made once a day, from 07:40 on (`install-task --at`). The review is made when the
last one is two days old AND the log has three more finished wades. What a run did is in `.wades/auto.log`; the reviews are in
`.wades/reviews/`, the last one also in the report. One run at a time (`.wades/lock`).

**Two computers, one profile folder (v4.7.845).** The Mudlet profiles are in OneDrive, so both computers write the same analysis. Found 2026-12-24: the
desktop's task ran tools from before v4.7.809 and replaced the laptop's file each day at 07:45 (and after each new wade), so the scores of Negotiator, Shattered Glass
and others had no numbers. Now: (1) the analysis goes out twice, as `insights.json` and as `insights-2.json` (`NEW_NAME`), which older tools never touch;
`020` and `player_stats.py` read the second first. (2) It names its `tools` version, and a run with older tools leaves the profile alone and says so in
`auto.log` (`newer_tools`). (3) `auto` takes the newest `main` before the report of the day, only as a fast-forward of a clean `main` (`self_update`),
and starts itself again with the new tools. A computer whose tools are older than v4.7.845 needs one `git pull` by hand.
While a run leaves the profile alone, `state.json` holds `left_alone` and `tools/check_processes.py` says LATE. Two limits: tools changes without a new
version look the same to it, and `insights-2.json` stays in front whatever its age, so who goes back to older tools for good deletes that file.

**Where the two files go** (`wade_report.is_live` / `publish`). Only a run with the default `--out` (`.wades` beside the worktrees)
writes `report.html` and `insights.json` into `<profile>/wades/`. Before `insights.json` there is replaced, the file from before
the run is kept as `insights.json.bak` (one copy; a file without `bstat` never replaces a copy that has it). A run with any other `--out` is a TRIAL: both files go into that folder, one
line says that the profile was left alone, no death log of the profile is pruned, no raw wade record leaves the client's folder
(`wade_raw.py store` refuses such a folder too) and no fix branch or worktree is made or dropped.
Incident 2026-12-21 16:26:58: `deaths --offline --out <scratch>` replaced the live files. A trial is still not free of effects:
`deaths`, `review` and `auto` can ask Claude, and `auto` can post to the PM session. The harmless form is `report --offline --out <folder>`.

`bstat` in `insights.json` is empty on purpose while the current season has fewer than 20 closed wades
(`wade_stats.MIN_SEASON_WADES`). When it goes from filled to empty, the run says so once, with that reason. An empty `bstat` still
means "the analysis runs here" for the boon bands trial (014 `M.bandRankOn`).

## Faults: the detectors, the flag, the hand-off, the weekly check (2026-12-14)

The maintainer approved on 2026-12-14 a system that acts on his goals by itself (charter: `docs/goals.md`). Code: `tools/wade_faults.py`, tests
`tools/test_faults.py` (CI step `faults-test`), registered processes `wade-faults`, `wade-flags`, `fault-handoff`, `wade-weekly`
(`docs/processes.md`). Until the main checkout is fast-forwarded the task does not run it.

**The setting** `wade_report.py faults on|off|report` (`state.json` `faults`, default `report`). `report` (the first week): each fault is a record and a post
to the PM session, and NO fix starts. `on`: the fault also becomes a row `fault_<id>` of `deaths` with `fix: wanted`, and `wade_death.fix_next` makes the fix
like a death's (the record is the analysis and the log; `wade_death.news` and the report's death list skip these rows). `off`: no detector. A flag is a
fault in every mode. A switch to `on` does not make fixes for the records of the week before; only for new ones.

**A record** `.wades/faults/<date>_<time>_<kind>.md`: kind, time, summary, mode, OBSERVED or INFERRED, the evidence as `path:line: text`, the false-positive risk.
Written once (the file is the once-only mark). The detectors start at the first run with no backfill (a client older than v4.7.665 would make one armour fault
for each ripple); the scan looks back 1 h over its last run. At most 3 records of a kind a run; the rest are counted in `auto.log` (`faults:` lines).

| Kind | Fires when | Source (read on the machine) | False-positive risk |
|---|---|---|---|
| `boon-screen` | a wade of 10+ minutes has `boons` rows with `how = claim` and no offer row (a combo grant is no claim) | `wades.db` `boons`, `offers` | LOW. The 2026-12-14 miss is not in the database, so this detector was NOT proven on that incident, only on its shape |
| `explorer-stop` | `E (MNEM): [explore] off (<reason>)` with a reason that is not `nowhere left to patrol`, `nothing left`, `slain`, `left Mnemosyne` and not the maintainer's own `stopped` (`mnem explore off`, the toggle), more than 3 s before its ripple ends, no death within 60 s | decision log `E` rows; ripple from `ripples.started + sec`; deaths from `deaths.t` | LOW-MEDIUM. In `src_new/` the only reason outside the normal ones is `stopped`, so today this fires on nothing; it is a net for a new reason |
| `explorer-stall` | explorer on (after `[explore] ON`), the ripple has 180+ s left, and for 180 s there is no D row and no mover echo; the maintainer's `off`, a new log header and a death in the gap end it | decision log; INFERRED | MEDIUM. A real stall (`sweptPause`, dead end, paused) prints no `off`. The longest gap in ~40,000 rows of 4 clean logs was 162 s, so 180 s fired 0 times there; never seen on a real stall: UNVERIFIED. A maintainer who walks away mid-ripple reads as one |
| `hand-move` | 3 room changes in 120 s with the explorer on (after `[explore] ON`, before `off`, reset at each log header and when no E row came for 60 s), each with no MOVER echo (`room clear -> moving`, `escape move`, `slipped on the ice`, hit-and-run and swarm lines; a refusal or a warning is none) and no `swarm`, `kite` or `explore` D row in the 8 s before it; `e xN` repeat rows count as the echo before them. The id is the first move of the cluster | decision log: `room=` of two D rows at most 10 s apart; the new ripple's first room is skipped | MEDIUM-HIGH. The decision log has no row for a move, only the room in the facts. Measured on real logs: a 2 s window flagged 55 of 700 moves in the clean log of 2026-12-14, 8 s flagged 0 of 700 there and 7 and 8 of 521 and 907 moves in the two logs of 2026-12-11. A hand move 8 s after an explorer row is missed. The spec's 2 s was too short. With the narrowed MOVER the 10 real Serpent logs of 2026-12-10 to 2026-12-14 give 0 hand-move faults, so there is no real positive either: UNVERIFIED |
| `armour-swap` | `E [Armour]: Basher disabled -- swapping to ...` inside the tower: a ripple, or the gap to the next ripple of the wade when it is at most 15 minutes (a longer gap is a pause outside), not in the last 5 s (the double line of one swap is one) | decision log `E` rows (`E` rows exist; the Mudlet log was not needed) | LOW since v4.7.665 (`armourHeldInTower`); older clients print it at every ripple end (48 in the log of 2026-12-14) |
| `downtime` | the median of (ripple sec - combat) of a FINISHED wade (`end_reason` not `open`: the `ended` of an open wade moves at every row) with 5+ done ripples is more than 1.5 x the median of the same class and the same band of 10 ripples in the 7 days before it (5+ ripples in the band, 20+ of the class) | `ripples.sec`, `ripples.combat` | MEDIUM, INFERRED: it counts the boon screen, healing, walking and a pause of the maintainer, not only explorer downtime (`07-explorer.md`, "Downtime between rooms") |

Dry run on the real data (`wade_faults.py scan --days 5`, after the review fixes): the `armour-swap` of clients before v4.7.665 and two `downtime`, no `hand-move`, no `explorer-stop`, no `explorer-stall`, no `boon-screen`.

**State and hand-off safety (review 2026-12-14).** Every write of `state.json` is under `Lock` (the CLI commands too); each write has its own temp file; `state_load` looks four times and then raises `StateError` (the task run stops with a line in `auto.log`; a missing file is still `{}`); the hand-off baseline marks each fault record and each ready death fix that exists as posted, before the flags are picked up; `faults_seen` keeps the ids of what was found, so the cap's drops and the 1 h look-back never write a record twice; a post says its mode. `fix_next` makes a fix for a `fault_*` row only while `faults` is `on`, and the fix is given the record without the flag's console lines (other players' text).

**The flag.** `levi flag <note>` (another change) writes `<profile>/wades/flags/<YYYY-MM-DD_HHMMSS>.txt`: `LEVI FLAG v1`, `key: value` lines (time, epoch,
version, note, room, vitals, mnem, class, affs, decisions), `--- last 200 lines ---`, console lines. Each run of `auto` (also when nothing else is due) reads each new file
once (a file younger than 10 s waits; `state.json` `flags_seen` remembers it) and writes `.wades/faults/<stem>_flag.md` with the note, the header and the last 40 lines. A file in
another format is still a record.

**The hand-off.** For each new record, and each new death fix branch (`fix: ready`), ONE post: `mailbox.py post --from "LEVI wade analysis" --to "PM Achaea" --type RESULT
--text "FAULT: <summary> Evidence: <path>"`. The type is RESULT because `mailbox.py` has no FAULT type and refuses a RESULT with no "Evidence:" part; the PM session
should say if it wants another type (`MAILBOX_TYPE`). The words that the mailbox files as a report that needs a person (fail, hold, doubt, decision) are reworded. The sent-list is
`state.json` `posted` (`ok`, `tries`, `last`); a refused post is tried at the next run, 3 tries, then `FAIL` in `fault-handoff` and a line in `auto.log`. At most 5 posts a run. The death
fixes that were ready when the hand-off was installed are marked posted without a post. NOT proven live: the first real post is the first fault or flag after the main checkout runs this.

**The weekly check** `.wades/weekly/<date>.md`, every 7 days from the first run: wades, deaths per wade, deepest ripple, downtime per ripple (median, p90; INFERRED as above), faults found,
flags (counted as first from the maintainer), and the hours from each fault to the release whose CHANGELOG entry names its id (the tag's commit time; UNKNOWN when no entry names it).
A measure with no data says UNKNOWN. Whether a detector fault was also flagged is UNKNOWN: nothing links them.

**The exclusion list** (assurance F3, 2026-12-14; narrowed after the Gemini review the same day). `wade_report.py faults exclude <id> <reason...>` puts
`{id, reason, at}` into `state.json` `faults_excluded`, under `Lock`; `faults include <id>` takes it out. Only a flag (an id that ends in `_flag`) whose record
`.wades/faults/<id>.md` exists can be excluded, and only with a reason; each change is a `faults:` line in `auto.log`. An excluded record stays on disk as
evidence, but the weekly "Faults found" and "came first from the maintainer (flags)" counts, the hours to a release (`fault_times`), the hand-off (`outbox`)
and the hand-off judge (`check_processes.py`, `fault-handoff`, also its 3-refusals FAIL) skip it. The weekly page has a row "Test flags excluded" and the
judge says "N excluded", so nothing is hidden without a count. Test: `tools/test_faults.py`, class `Exclusion`.

## The raw wade record (v4.7.684)

The maintainer, 2026-12-15: *"build a full system that is more aware and can conduct analysis and self improve over time ... factors in other
variables like lag, latency"*, and on the open live checks: *"we collect data anyways so the system should be checking for this automatically to answer
it's own questions"*. Before it, a wade had our choices (the decision log), one row an event (`020`) and the window's text before a death. Nothing had every line.

**One recorder, two reasons to run.** `026_Fight_Log.lua` records a PvP fight, and since v4.7.684 a wade too, in a file of its own. Not a second script: the line
trigger, the clock, the stamp, the buffer, the timer and the handlers are the same. What starts it, what ends it and the extra rows are in the head of
`026` ("THE WADE RECORD"), with the row kinds. The fight log's format did not change, except for two new kinds (`L`, `S`); `tools/kb_timing.py` passes them by.

| Question | Answer, and why |
|---|---|
| Where | `%LOCALAPPDATA%/LEVI/wades-raw/<profile name>/`, not the profile. **The maintainer's profile is in OneDrive** (`<home>/.config` is a junction to `OneDrive/.config2`, read 2026-12-15), so a file in it leaves the machine, again at each write. With no such variable: `<profile>/wades/raw` |
| Chat | Left out, ours too: a `C <channel>` row stands in its place, and the last row says how many lines went. In doubt a line goes, a denizen's speech too (a masked player looks like one). Two ways find it and either is enough: the words of gmcp `Comm.Channel.Text` (a wrapped piece, before or after the message: rows wait 3 s in memory for that; our own command that holds the words goes too), and the line itself (any `(Channel): `, any quote that is not a fixed sentence of the game, the lists that messages, TELLS, HISTORY, news, letters, books and the logs of an organisation print: after such a command everything goes for 5 s at least, and up to the next prompt, also when a queue or an alias runs it, and after MORE). `026`, "CHAT IS LEFT OUT", has the rules and what can still pass |
| Only the tower | `ataxiaBasher.inMnemosyne` is saved and can be old after a logout. When only that flag says "tower" (a reload, a room), after a lost link, and after a `left` that can be wrong, the rows wait in memory ("limbo"). A line that only the tower prints sends them to the file; without one they are thrown away and no file is made. A new wade is always a new record. When a paused wade goes on, what waited before its line is from outside and is thrown away |
| Who | On for the maintainer, off for everybody else until `wadelog raw on`. `wadelog raw` shows the state; `wadelog off` stops it too |
| Cost | 11.4 microseconds a line in the Lua test run (five runs of 194,660 lines: the real lines of the deaths of 2026-12-14, with gmcp, sends, lag, the talk filter and the file); no line took 10 ms. At the 6.5 lines a second of our deaths that is under 0.1 ms a second. What Mudlet itself takes for one more trigger a line is NOT in it |
| The file stays open | Opening and closing it at each tick had pauses of 0.1 to 4.7 s on the maintainer's machine (`.claude/AGENTS.md`, "An open and close at each tick") |
| Size | About 65 bytes a row: 13.2 MB for 250,000 rows, about a seventh of it compressed (our fight logs: 6 to 7 to 1). A wade of 5.5 h in ripples is about 130,000 lines: 10 to 15 MB, about 2 MB stored. ESTIMATED from the deaths; no wade is recorded yet |
| Limits | A part closes at 8 MB, so the store takes it during the wade; a part is left only when its last row is on the disk. One wade stops at 160 MB and says so. The store keeps 2 GB and deletes the OLDEST record first, with all its parts, never the newest 20 and never a record with a name in `raw/keep.txt` |
| A disk that refuses | Asked again after 4, 8 ... 64 s, not at each tick. Half a block on the disk is continued at its last byte, so no row is there twice. Nothing is lost up to 20,000 rows; then the record ends |
| Faults | Each entry in `pcall`; five faults of one part (fight, wade, lag) switch that part off for the session and it says so once |

**The store** (`tools/wade_raw.py`, process `wade-raw`). `wade_report.py auto` takes each closed file (its last row is `# stopped: ...`, or nothing wrote for 12 h), writes
a new file beside `.wades/raw/<name>.gz`, reads it back, compares the bytes, puts it in its place, and only then deletes the client's copy. A stored file is never opened for writing. The limit
is applied also after a disk error. `wade_raw.py store` by hand takes the lock of the scheduled run. It refuses a folder inside a git work tree, and
`tools/fightlog_import.py` refuses a wade record, so no tool puts one into `kb/raw`. `python -B tools/wade_raw.py list | show <name> --from --to --kinds | lag <name> | sips <name>`. `sips` (2026-12-22) gives the server's sip line and the seconds under 80% health with the sip free, also before each death: read it for each wade.

**One list for every reader (2026-12-24).** `wade_raw.every_record(profile, stores)` gives each raw record that this computer can read, one entry a name: the client's own file, else the stored one, else the other
computer's (`wades-shared/`). `supply_use.py`, `food_use.py`, `live_proof.py`, `mob_db.py` and `minmax_db.py` use it. Before that only `minmax_db.py` read the other computer's, and `supply_use.py` did not see the client's folder.

**The other computer.** `tools/shared_store.py push` copies the closed records (these stored files too) to OneDrive, and `get wades` there unpacks them into `wades-shared/`, never into `wades-raw/` (`docs/plans/shared-store.md`).

### Lag

`misc_scripts/011_Lag.lua` measures while the recorder runs, and sends nothing. Its head has the definitions; `ataxiaLag` (never saved) has `last`, `median`, `p95`, `n`, `spike`,
`any`, `stall`, `thrown`, `mudlet`. **No rule reads it yet.** It replaced `ataxia_getPing`, which nobody read.

- **`getNetworkLatency()` is not the lag of a command.** Mudlet 5.1.1 (`src/ctelnet.cpp`, read 2026-12-15) times the first write that waits against the next data of ANY kind. A write that the
  game does not answer is timed against the next line that happens to come: 50 ms, then 1,869 ms on an idle client. A reading across a stall of more than 0.25 s is dropped and the old
  number stays. And `sysDataSendRequest` comes before the write, so its handlers read the send before. We keep it only as a note.
- **The first line after a send is not the answer either.** In our fight logs 6,400 of 17,003 came within 20 ms, and no answer is that fast. It is in the record as `any`.
- **The answer of the command itself is**: `queue add ...` -> `[System]: Added ... to your free queue.`, `curing prioaff`, `curing priority`. In the same logs: `queue add` median 97 ms (n 2,577,
  p95 187), alone 76 ms, in a burst of our sends 137 ms. It needs `CONFIG SHOWQUEUEALERTS ON`.
- **Our own client is kept apart** (`busy`): the time from the first event of a packet to the next turn of the event loop, and a beat of 50 ms that comes late while we wait. What stays unseen: a stall under
  70 ms between two beats.
- **An answer that we cannot prove is thrown away** (`L not <why>`, `thrown`): two commands with the same words wait, our client was busy, the game went on talking while this one waited (the link was fine), the clock
  was set, or it is the first of its kind. A spike comes only from an answer: an unanswered command in a quiet room proves no lag.

### What a replay of a whole wade needs

The harness (`src_new/tests/replay/harness.lua`) can read these rows: 15 rows of a record, as events, ran with no error (2026-12-15). What is missing is in its
[README](../../../src_new/tests/replay/README.md), "A whole wade from a raw record".

## The live proof collector (2026-12-14)

The maintainer approved this role on 2026-12-14: the PM had checked a wade log by hand (row 101 proven, row 102 partly), and the tool does that read for each open row of
`docs/live-checks.md` whose proof is a literal game or echo line. Code `tools/live_proof.py`, data `docs/live-checks-proof.json`, tests `tools/test_live_proof.py`
(CI step `live-proof-test`), process `live-proof` (`docs/processes.md`). It runs in `wade_report.py auto` right after the fault detectors, in its own try block: a fault in it
is one line `live_proof: the live proof step broke` in `auto.log` and never stops the run.

**The data.** `docs/live-checks-proof.json`: `rows` = `{id, release, all: [regex], any: [regex], none: [regex], human, scope: "one log"}` and `manual` = `{id, why}`. Every Open row
is in one of the two lists (`live_proof.py check` says which are not; the run writes the same into `auto.log`). A pattern is a Python regex searched in the text of a line after its time
stamp and its row kind (`E (MNEM): [explore] ...` is searched as `(MNEM): [explore] ...`), derived from the row's own text and written strictly. A row with `human` can only reach LINES-SEEN.
A row that needs the eye, or a place where no recorder runs, is `manual`, with the reason why no record can answer it. A new open row has no entry until the PM or the session that files it adds one.

**Orders of rows (`steps`, v4.7.684).** A row can be an order in ONE wade record or fight log: "we sent X, within 3 s the game said Y, and Z did not come". The keys (`re`, `did`, `k`, `within`,
`not`, `absent`, `take`) are in the head of `tools/live_proof.py`. The record is read together with the decision logs of its time, because both stamp with `getEpoch()`. `did` is our command as the game ran it: a
raw send that the game answers with "... was added to your balance queue." or a refusal (the list is from our fight logs, by frequency) did not run, and neither did a run line with no answer. The name of one of our aliases stands for its body. `take` collects the game's next lines, for an answer that nobody has seen yet; after a raw send it starts at 40 ms, because
our shortest answer took 45. With this 72 of the 82 manual rows got patterns on 2026-12-15, and 22 of them lost them again the same day: an ordinary event looked the same. **The question for each row: which event that
does NOT prove it would also match?** 50 stay, each with a part for a person. An `absent` time counts only while the record goes on and we are still there.

**No private words (v4.7.684).** Fight logs hold what people said, and the evidence goes to `state.json`, the page and the mailbox. A line with a quote, a `(Channel): ` in front, the shape of a tell, or from a list of old talk is
never matched and never taken (`is_talk`, `hide_talk`; the verbs are read from `026`). Row 36 alone reads a party call (`talk`), and keeps the name in it.

**A better record (v4.7.684).** LINES-SEEN waits for a person, who can find that the lines do not show it. So a newer record with the lines takes the place of the old one on the page; it is posted again when it shows more lines than any post of the row did (v4.7.687; before, more than the LAST record), else a day after the last post. A PROVEN row stays. PvP rows are answered from the fight logs when a fight comes.

**Which lines count.** Only lines written after the row's release was LOADED. The header of a log holds the version at the START of the log, and the maintainer reimports during
a session, so, in this order: (1) the header version is the release or higher: the whole log (rule `header`); (2) the first `# reloaded, version X` note or `System package vX has been
successfully installed.` echo with X at or above the release: from its time (`reload line`); (3) only after the commit time of the git tag `v<release>` (`tag time`); none when the tag is
missing. A death text carries the version of its death in line 1 (`# ripple 40, slain by ..., Serpent, v4.7.675`): the whole text counts at the release or higher, none of it below
(`death header`). The page names the rule used for each row.

**The verdict, by ONE log.** PROVEN: every `all` pattern and one `any` pattern match and no `none` pattern matches. LINES-SEEN: the same, for a row with a `human` part (the PM checks it). PARTIAL:
some patterns, in the best log; the page lists what is missing and where else a missing line was seen (another log: NOT proof). BLOCKED: everything matched and a `none` pattern too. A
`none` pattern is read in the whole log after the release, so it can only make a verdict stricter, never looser.

**Once only.** `state.json` `live_proof`: each row's status, its evidence lines and the post (`ok`, `tries`). PROVEN and LINES-SEEN: ONE mailbox RESULT per row to "PM Achaea" with the file,
line, time and the lines (reworded where the mailbox would refuse a word; verbatim in the page), at most 3 posts a run, 3 tries each. PARTIAL and BLOCKED: `.wades/live_proof.md` and one `auto.log` line,
again only when more patterns match. A row is never downgraded (a log that scrolls away does not un-prove it). The tool NEVER edits `docs/live-checks.md`: the PM reads the lines and moves
the row by hand. A row that is not in the Open table is skipped. The scan runs only when a log, the JSON or the Open table changed (a per-file cache `.wades/live_proof_cache.json`).

**After a refused post.** Each post is saved at once (a later fault cannot repeat it); a state row whose spec row is gone is skipped with a log line. After 3 refusals the judge says FAIL: the PM reads `.wades/live_proof.md`, then runs `wade_report.py liveproof retry <row>` (tries back to 0, posted at the next run).

**Dry run.** `python -B tools/live_proof.py scan --dry --out <folder>`: the real logs, a COPY of `state.json`, nothing posted, everything written only into the folder.

**Not covered.** What happens in a quiet room outside a wade and a fight (no recorder runs: `fightlog on <name>` by hand makes a record); the wade journal and the database; screens and
files outside the logs. It reads the newest 12 stored parts and 30 fight logs. False PROVEN risks: a pattern that matches a different situation than the row's (a PROVEN is a reading of lines, not a check of the row's behaviour; the `human` field
names what a person still checks); a `header` rule on a log of a newer client that proves a release only by being newer.

## The news watcher (2026-12-15)

The maintainer, 2026-12-15: LEVI keeps up with the game's news by itself. `tools/news_watch.py` (tests `tools/test_news_watch.py`, CI step `news-watch-test`, process `news-watch` in `docs/processes.md`) runs in
`wade_report.py auto` after the live proof collector, in its own try block: a fault in it is one line `news_watch: the news step broke` in `auto.log` and never stops the run. It reads the public API
(no login): `https://api.achaea.com/news.json` (each section's total) and `https://api.achaea.com/news/<section>/<id>.json` for **announce**, **changes** and **classleads**.

**Politeness.** A generic User-Agent, a 15 s timeout, 0.5 s between calls, at most 40 posts a run, and at most one call set an hour from the 15-minute task (`state.json` `call_at`, stamped before the first call, so a
failing run is not repeated at the next 15 minutes). `update --force` ignores the hour. When the 40 posts end first, `state.json` `unread` holds how many posts of each section are not read yet, also of a
section that the run never reached (2026-12-24). `status`, `news.md` and `auto.log` say it, and `tools/class_fresh.py` says STALE while one stands. It is no error, and `ok_at` is set as before.

**The place.** `.wades/news/posts/<section>_<id>.json`: one post, written once, atomically (a temp file in the same folder, then a rename). The disk is the place: the next id is the highest held plus one (the first run starts at
announce 5852, changes 441, classleads 176), so a lost `state.json` loses no post. A network error stops that section for the run and is stated (`errors` in `state.json`, one line in `auto.log`); the next run asks for the same id.
A hole (the API answers 403 or 404 "That article does not exist." for an id at or below the section total) is stated, kept under `holes` and asked for again at each run (at most 5 a section); it never blocks the ids above it.

**The rule (the maintainer, 2026-12-15: "Every post in changes and classleads will touch our system in some form or fashion. PvP or PvE.").** Changes and Classleads have NO relevance filter and no "no match" class.
Each post is owed work and is settled LINE BY LINE: `news.md` shows every change line of an unsettled post with its state, and `settle changes <id> <line|3-5|all> "<verdict>: <note>"` records one verdict for it:
`code-wrong` (our code does the wrong thing now: file:line), `code-right` (it already fits: file:line), `no-code` (what it means for our play, PvP or PvE, or that no part of LEVI reads it, **and the grep that was run**),
`check-live` (the one thing only the live game shows). A post is settled only when every line has a verdict. The vocabulary match (skills and abilities of our classes from `kb/classes/`, boon names of
`mnemosyne/010_Boon_Seed.lua`, a word list) is a HINT: it marks and sorts lines, and it is the triage for **Announce** only (one note settles an Announce post; a post with no match is still listed). Single-word ability
names match in capitals only; a term that hits more than 35% of the held posts (from 20 posts) is dropped; measured 2026-12-15 on 54 posts, nothing had to be dropped (`news_watch.py noise --posts <folder>`).

**Backfill and find.** `update --backfill` fetches ALL posts of Changes and Classleads (both are public), newest first, 0.5 s apart, at most 1000 a run, resumable (the disk is the place; an id that never existed is kept under `gone`
and not asked again). Posts before the first judged post (changes 1-440, classleads 1-175) are `old: not judged`: one count line in `news.md`. `find <words...>` searches every line of every held post for all the words and prints
`section id (date) #line [verdict] text`, newest first: ask it before you change an offence or a defence ("what did the developers change about X, and when").

**The older posts are in the tree.** The 615 posts before the first judged post are filed as one verbatim file for each board and year, `kb/raw/announcements/old_<board>_<year>.txt` (17 files, about 610 KB;
a block `=====POST <board> <id> <epoch> {from, to, subject}` and the message unedited). `find` reads them when there is no store (or the store lacks the post), so a fresh checkout answers "what did the developers change
about X". `news_watch.py old-files --out <store>` compares the store with the files (exit 1 on a difference), `--write` writes them; `tools/test_news_watch.py` checks the committed files (parse, rewrite equal, 615 posts).

**What a run is not allowed to do (the review of 2026-12-15).** A 403 or 404 is a hole only when the body is the API's own "does not exist"; any other refusal is a network error. Every request, a miss too, spends the
40-post budget, the whole call of the hook has 90 s (`HOOK_SECONDS`), a body is cut at 2 MB, and `http.client` errors are network errors. Holes are asked in rotation (fewest tries first). `state.json` is read again under a
lock file (`.lock`, milliseconds, never during a request) before each write, `call_at` is saved before the first request, and a state file that exists but does not read is never replaced (the run stops with that error).
A post file counts as held only when it reads back. No totals, a total that is not believable (over 200000) or one that shrank is an error, not "OK". A bad `date` in one post stops nothing. The 15-minute task
calls the watcher also when no wade is due (`wade_report.py auto`, light branch) and not with `--offline`. Not done, by choice: a post that the game edits after we hold it is not fetched again (a held post is
immutable here); the hourly check reads no file when it is not due.

**The verdicts.** `.wades/news/state.json` and the tracked `docs/news-settled.json` (`posts`: Announce notes; `lines`: one `<verdict>: <note>` for every line of changes 441-465 and classleads 176-178, 226 lines). The page
`kb/changes/2026-12-15_news-since-october.md` shows them as one table made by `news_watch.py lines-md`; `tools/test_news_watch.py` fails when the page, the JSON or the raw files in `kb/raw/announcements/` disagree, or when a
`no-code` row names no search. `status` prints one line; the weekly page (`wade_faults.weekly`) has "News posts not settled: N (M change lines without a verdict)".

**How a post is filed:** `kb/README.md` ("Capture tools"). **Not covered:** the other boards (Public, Poetry, Events, Dauntless); a post that the API changes after we hold it (a held post is never rewritten); the live run of the
Windows task (UNVERIFIED until the first `news_watch:` line is in `auto.log` and `.wades/news/news.md` exists: owner the PM session, next safe check at the next 15-minute run after this release is installed).

## The strategy analyst (2026-12-14)

Once a week, the same day as `.wades/weekly/<date>.md` (the weekly page sets `weekly_at`; the analyst runs once for each value of it, `strategy_for`), `tools/wade_strategy.py` picks ONE choice
from `.wades/wades.db` and the statistics of `wade_stats.analyse` (the data behind `insights.json`), writes `.wades/weekly/<date>_strategy.md` ("Decision of the week") and posts ONE RESULT to
"PM Achaea", so that the PM gives it to the maintainer with a recommendation and a prediction. ADVICE ONLY: it changes no client, code or setting. Tests `tools/test_wade_strategy.py` (CI step `strategy-test`),
process `wade-strategy`.

**Candidates**, each with evidence strength (strong / some / insufficient), effect, sample and whether it was acted on: the class that goes deepest against the class of the last wade
(strong when its range is above the other's); a boon kind with a verdict (strong at |z| >= 3.5); a boon to think twice about or to take more often (the `wade_report.advice` rules, 20+ offers); the wade stones
(wades with `stones: the <pool> stone is cast` against wades without, by depth: INSUFFICIENT until 10 wades each side, so it is never picked today; `kb/mechanics/wade-stones.md`); the denizens that killed
us (2+ deaths, strong at 3+). **The pick:** the strongest evidence, then the largest effect (a relative change in depth or wade ends, or a share of the deaths: not strictly comparable), then the sample,
among those not acted on. **The page:** the choice, the numbers, the confidence, what would change it, the cost of waiting (INFERRED from this week's wades), and every candidate in a table.

**The history** (`state.json` `strategy_history`). `advised`: the tool picked it and the mailbox took the post; it is passed over for 28 days, so the next week gives the next-best, and it can come again.
`acted` / `declined`: the word of the maintainer or the PM, never picked again until `reopen`. The tool never assumes that a choice was acted on. Command:
`wade_report.py strategy acted|declined|reopen <key> [note...]` (the key is on the page; a note is needed for acted and declined).

**Write before post.** The week (`strategy_for`) and the `advised` history are saved BEFORE the post; a refused post removes the `advised` mark and is recorded as not posted, so the next weekly page may pick it again (one retry a week, never on every run). A database that cannot be read is logged (`strategy: the stones comparison could not read ...`).

**Dry run.** `python -B tools/wade_strategy.py run --dry --out <folder>`: the real database (read only), a COPY of `state.json`, nothing posted.

**"A rule of the swarm code refused" (2026-12-17).** The advice counts a death when a `hold` row of the swarm ladder stood in its last 15 s
AND that row is a rule's refusal (`wade_report.refusal_rule`). An escape already running is no refusal (`NOT_A_REFUSAL`): the 2 s
emergency clock ("an emergency started 0.4s ago (cooldown 2s)"), "the escape already under way has it (<state>: ...)", parked or bound until
we can move, a TUMBLE in flight (an attack's "a compose is in flight" still counts), a retreat still leaving, the hit and run that has it, a
DIAGNOSE that waits for the escape. The bare "the escape already under way has it." (no move state; the malagma death printed it with nothing
under way) is its own rule, "with no move state (check it)". The line names the rules (digits
as N), for example "we already left one room". On `wades.db` of 2026-12-17 (OURS, 44 recorded deaths): a hold row of "escape" before 24, a
rule before 11, so the line (40% at least) no longer shows. Tests: `tools/test_wade_analysis.py`.

**Not covered.** The strength of a class or boon verdict is wade_stats' (its two traps are in "The numbers, and what they do not say"); a candidate is a link in past wades, not a proof of a
future one; the maintainer's word is only what he or the PM records.

## What comes back into the game

`020` reads `insights.json`, or without one the packaged `levi-stats.json` (at most once in five minutes; "The numbers for every other
player" below):

- the advice, once per new report, when a wade starts;
- short lines in cadet blue under an option of the boon screen. **One short line a fact** (the maintainer, 2026-12-04: "We can be short
  and concise"): the name, the one number, and its base in brackets; a count of ripples is never called wades. The details (how many times,
  past ripple 30, a whole health bar, the aimed hits) stay out of the screen: they are in the report's tables, and for the afflictions and
  the damage types also in the long texts of `insights.json` (`affs[aff][1]`, `dmg[i].text`), which the screen no longer prints. Four kinds:
  - `confusion: 5% of ripples (40)`: the share of the recorded ripples in which the tower gave us what an immunity boon stops (below; the
    third value of `affs[aff]`, read from the long text in a file older than it). The score uses the rate, the second value: the higher of all
    ripples and the ripples past 30, so the number on the screen can be lower than the one that scores. It is shown
    from 10 recorded ripples on, and **from 30 ripples of 3 wades on it is scored** (the wades since v4.7.600: the ripples of one wade are one tower,
    not a sample of it): the +20 for a new immunity (`immunityNew`; 8 until 2026-12-08, the maintainer: "immunity boons should be weighted higher, they are very important") is multiplied by the rate / 20%, at least 0.25 and at most 1.5 (`immunityShare` and its neighbours
    in `M.BOON_WEIGHTS`, 014). Rarity weighs 0/5/12/20/40/50 (common to mythical) since 2026-12-08, and divine 40 since v4.7.819: a legendary outweighs every category (defence 30). `focusCure` stays 8.
    Each immunity boon held in 3+ wades also has its own wade-end line on the screen (`wade_report.insights`, "not sure" without a verdict). An immunity to an affliction that a BOON of this run gives us for good (`M.runPermanentAffs`, 004: Outlaw after
    Corrupted Mind) does not use the rate: it gets `immunityEndsPermanent`, 35, the same as the charge for taking that cost (v4.7.600). An affix's
    permanent affliction (Outcast, Tenderised Flesh) is left out: the affix ends with its ripple. NOT SEEN LIVE: that an immunity claimed later ends
    a permanent affliction that we already carry. The class cure assumes it too (v4.7.495). To settle it: hold Corrupted Mind, claim Outlaw, and
    read guilt in the prompt through the next ripple;
  - `fire: 17% of damage taken (46 ripples)`, or `(23 ripples from ripple 21)` for a deeper row: how much of our damage a resistance
    type is (`damage_types` in `wade_stats.py`, v4.7.600). Each ripple counts in health bars of its wade, so a heavy ripple weighs more; unblockable
    and raw damage count only in the total. It is shown from 10 recorded ripples on, and **from 30 ripples of 3 wades on it is scored**: the per-% weight of a
    resistance or a weakness is multiplied by the share / (1/3), at least 0.25 and at most 2.0 (`resistShare` and its neighbours). Three types of
    a third each make all damage, so the scale stays that of `resistAllPerPct` (3). A type that ranks in our top 4 by share in the same row (`ataxiaWades.dmgRank`) and is 10% of our damage or more counts 3 times on top (`resistTopN`, `resistTopLeast`, `resistTop`; the maintainer, 2026-12-07: a reduction to our top types "reduces the most damage we take ... a lot throughout a wade"). Battle-Scarred (10% physical, physical 40%) went from 12 points to 36. There is one row for each start ripple (1, 11, 21, 31); the screen
    takes the deepest one at or below its ripple that has 30 ripples of 3 wades, because a boon taken now pays from now on. **A class with 30 ripples but fewer wades
    uses its own row all the same (2026-12-24)**, and the line says so: `physical: 46% of damage taken (58 ripples from ripple 11, 2 wades)`. Until then every type weighed the same for it. **A class
    with no row, or with a row of fewer than 30 ripples, reads the pool of all classes** (v4.7.857), from 30 ripples of 3 wades on, and the line ends with
    `all classes`: `physical: 48% of damage taken (824 ripples, all classes)`. The share is what came
    through our resistances: a resistance that we held makes its type look smaller, and 014 also cuts a type that we resist 30% or more
    (`resistSaturated`), so such a type counts low twice;
  - `wade ends: 24% MORE per "..." boon held (310 wades)` (its kind; the base is the wades of the analysis), or `wade ends: 20% fewer while
    held (12 wades)` (the boon; the base is the wades that held it): only with a verdict (below); and `parried: 9% of hits (22 hits, 31
    ripples)` for Legacy of the Scrula. Built in `wade_report.insights`. The kind line and the parry line are shown and **not scored**: a
    link in our own data is not a proof of a cause. The boon's own line **is scored since v4.7.673** (the maintainer, 2026-12-14, on Acrobat:
    "Acrobat should be weighted higher as it allows us to stay alive easier"): 014 `M.survivalFacts`, only with a verdict, from 30 wades held
    and 30 without (the current season's closed wades, `bstat` elements 6 and 5), 2 points a percent within +-40 (the mnemosyne reference, "A MEASURED SURVIVAL EFFECT");
  - our hits under an offence boon, how often we used the skill that a boon changes, and how often a proc boon fired: [Our hits](#our-hits)
    (2026-12-04). Shown and **not scored**;
- one line at `GO!` when the wave that comes has killed us before;
- what killed us in the last death, what we can do, and whether a fix is ready: once, at the next boon screen or start, never in a
  fight (`news`). `wadelog advice` says it again.

## Resource pools and stat claims

`020_Wade_Log.lua` reads `gmcp.Char.Vitals` for mana (`mp/maxmp`), willpower (`wp/maxwp`) and
endurance (`ep/maxep`). Each `rip.pools` entry has `min` (lowest sampled percent), `low` (a sample
strictly below 90%), `below90` (combat seconds below that threshold), and `observed` (combat
seconds covered by valid samples). The clock is `bashStats.combatTime`, the same counter as `cbt`.
The preceding reading holds until the next reading or the end of the ripple. It is an estimate
between GMCP samples. Exactly 90% is not below 90%. Missing vitals or a reset of the combat clock
mark the pool `missing`; they never become full pools or zero time. Old ripples are not backfilled.

The kill hook that counts `nk` also sums `tireless = {wp, ep, kills, wpKills, epKills}`.
Each valid pool sample contributes `min(2, 100 - pct)`, in percentage points of a full pool.
The stated amount comes from `010_Boon_Seed.lua:342`. `wpKills` and `epKills` count sampled kills;
`kills` counts all kills. The pre-kill estimate uses the last completed prompt, or the GO! snapshot
before the first prompt. GMCP can precede the kill text, so reading its current value there can
see the refill already. Kills before the same prompt share a sample. This is useful refill
capacity, whether the boon was held or not. It is not a measured proc or a simulation of a whole
wade with Tireless removed. Exact pre-kill ordering and batches remain a live check.

`thirst = {deficit, kills}` holds the sum of mana deficits at sampled kills. Thirst for Power
states damage above 90% mana, with no refill amount (`010_Boon_Seed.lua:336`). There is no invented
mana refill. Sharp Mind's stated critical-strike refill is separate (`010_Boon_Seed.lua:298`);
its screen gets mana exposure, not a refill estimate from kill counts.

`tools/wade_db.py` writes `resources` per class, ripple and pool. Its `migrate` command adds empty
resource tables to an old database without changing its records. Old JSONL still imports, with
unknown resource coverage. A resumed ripple with any unrecorded piece is excluded for that pool.
`wade_stats.resource_pools` uses complete, non-partial sampled ripples of the current season.
It excludes a ripple with no combat time and no kills, even if GO started it.
It gives the share below 90%, the median lowest percentage, and mean and median combat seconds
below 90% per ripple. Tireless also gets useful, empty-pool potential and wasted refill per kill
and per ripple. Per-kill rates use sampled kills. Per-ripple refill uses only ripples whose kills
were all sampled. Those denominators travel with the numbers in `insights.json.resources` and
the report. No sample is reported as zero use.

Each confirmed claim records its own send's maximum pools and boon name. `claim_pools` records
the next vitals and time since confirmation. No other claim may be sent or confirmed between
those snapshots. Each send and confirmation invalidates other waiting samples. Vitals between
confirmations do not make an older send's snapshot valid again. The after-snapshot must be inside
the tower; the death logger's leave grace period does not qualify.

`004_Parsers.lua:onBoonClaim` trims the name and skips blank input before notifying the logger.
It passes the resolved name and the queue object. The logger matches that object, so equal names
sent in the same epoch tick keep their own snapshots. Refusals and timeouts remove their requests.
A confirmation without its own send snapshot records a reason and no measured gain. Combo grants
also have no send snapshot. Neither path borrows maximum pools from a prompt.

The pre-command reading allows GMCP to arrive before confirmation text. Claims without confirmation
have no measurement. `020_Wade_Log.lua:finishClaims` requires a send no older than 2 s at confirmation
and next vitals within 2 s after it. These windows are recorder rules, not game cooldowns.
Overlaps, class changes and late samples retain rejection reasons. Missing maxima exclude that pool.
**A stat boon takes effect at the next GO!, not at the claim** (OURS, 2026-12-21: Indomitable claimed at 09:52:29.884, the maxima rose at
09:52:41.963, 2 ms before `GO!`; the same on 2026-12-20). So each sample of the first 2 s said "no change". Since v4.7.808 `finishGoClaims`
writes a claim that has no reason a second time, after GO!: `"go":true`, the same `before`, `dt` over 2 s. At the first vitals until 2026-12-24, 2 s after GO! since then
(`GO_SETTLE`): the new maximum came 0.70 to 0.86 s after GO! in 4 of 4 records. `stat_pool_claims` leaves out a pool that did not change. Two or more claims on
one screen share the change: `overlapping claims`. `wade_stats.stat_pool_claims` counts these rows only.
Start, end, pause, leave, rearm and reload clear all logger claim state and cached pool readings.
Pending confirmations get rejected rows before the lifecycle row closes the wade. No later vitals
can finish those samples in another wade.

`wade_stats.stat_boons` reads signed stat amounts from `010_Boon_Seed.lua`, including
conditional and multi-stat boons. `stat_pool_claims` reports the median maximum-pool change per
stated point, per boon and class, in `insights.json.stat_pools`. Echo amounts use the extra points
above the base text, following `011_Bonuses.lua`'s replacement wording. Each pool uses its own stat:
constitution for maximum health and recorded maximum endurance, intelligence for maximum mana.
Strength and dexterity have no pool row (HELP 4.20, `kb/raw/help/4.20_character-statistics.txt:10-14`).
Elusive Foolery's constitution loss uses its signed constitution amount (`010_Boon_Seed.lua:379`).
Dual constitution/intelligence boons show both pools. An echo with no extra constitution shows no
health row. Dividing a pool loss by a negative stat amount gives the change per positive stat point;
the display multiplies by the offered signed amount to show the loss.
The cape and other percentage-health effects can change the same maxima inside the window.
These are measured associations, not a formula for constitution or intelligence.

`014_Boon_Advisor.lua` shows pool exposure under Tireless, Thirst for Power and Sharp Mind, even
without attack data. These rows are added to the existing offence and proc rows, including the proc
fallback and line-width limit. Missing measurements say `no data yet`. Pool-stat boons show the measured
change at the offered point amount, its percentage of the current GMCP maximum, and the claim
count. With no claims they say `health per point: not measured yet` (mana for intelligence).
Strength/dexterity-only boons say `no pool effect`.
These rows do not change any score.

UNVERIFIED: no willpower or endurance refusal line was found in `kb/raw` or `kb/afflictions`,
including `kb/raw/help`. No trigger was added. Capture the actual refusal before adding a counter.
UNVERIFIED: the event order and stat attribution need the live check in `docs/live-checks.md`.

## A death, from the log to a fix

1. **The log.** Three seconds after a real death, `020` saves the text of the main window from the last `GO!` (at most 4,000 lines), with
   the clock time of each line, in `<profile>/wades/deaths/<date>.txt`. The death row names the file. Channels, tells and shouts
   are left out: they are other people's words. A line that a denizen says stays. The newest 200 logs of each kind (tower, outside) are kept. The death row also keeps our
   defences (`defs`, the names that were up) and our mana (`mp`) at the last hit. A death outside the tower writes only a log (`wade_death.py` does not explain it; `denizen_deaths.py` reads it),
   `deaths/out_<date>.txt` (the last 600 lines; the client keeps the newest 50 of them, `R.OUT_KEEP`), with a `#json` header row (killer, room, area, denizens, afflictions, defences, vitals), and no journal row.
2. **The cause, for every death.** "The limit should be 1, we should investigate every death and understand why it happened, how do we improve?" (the
   maintainer, 2026-12-03). So there is no number for each day (until then 4 in 24 hours, and the fifth death of that day was not examined).
   `claude -p` gets the log, the recorded last 30 seconds, the boons, the affixes, the decision log, the way to this fight (`way` in `wade_death.py`: the last
   boon screens with what was offered and taken, the last ripples, the damage types of this ripple with the boons against them, what this ripple and this
   killer did in our other wades), and the verdicts of the earlier
   deaths. It can read our code and do nothing else. It writes the time line, the first moment where another choice would have
   saved the wade, the code that made the choice (`path:line`), and one `VERDICT` line: the cause, its kind (`code`, `tactic`, `boon`, `player`,
   `chance`), whether a change of our code would help, and `improve`.
   - **`improve` is never empty**: one to three changes, each with who makes it (our code, a boon pick, the player) and a proof (a time or a
     number of this log, or "not proven" and what to measure). An answer without one is no answer. `chance` needs numbers that show that no choice in
     the ripple would have saved us; its improvement is then before the fight.
   - A call with no answer (a usage limit) is made again after 1, 2, 4, 8 and 16 hours. A death that is not explained says why in the report. A log that is
     older than 14 days is explained only with `tools/wade_report.py deaths`, so that a lost `state.json` does not start 200 calls.
   - **Where to read it:** the report, "Why we died, and how we improve": first the changes, with the number of deaths that each one covers (an explanation
     repeats the text of an earlier change word for word when it would have helped too), then each death. In the game, the cause and the changes of the last death
     (`wadelog advice` says them again). The whole text is in `.wades/deaths/<date>.md`.
3. **The fix.** Only when a change of our code would have helped, it breaks no rule of the maintainer and no earlier fix covers it. It waits until
   the wade log was quiet for 10 minutes, because the tests take the processor. A second `claude -p` edits a fresh worktree
   (`lv-auto-death-<date>`, from origin/main). It has no shell, no web and no MCP. The tool then checks:
   - only files of the package, its tests and its documents changed (`ALLOWED`), and no added line reaches outside the client (`OUTSIDE`);
   - the new test passes with the change and FAILS without it (the tool puts the old code back and runs it);
   - `tools/ci_local.py` says "Ready to push: YES".

   What fails goes back with its output, at most twice. What passes is one commit on the local branch `death/<date>`; the worktree is deleted. What
   does not pass is thrown away, and its diff is in `.wades/deaths/<date>.failed.diff`. With three fixes waiting, no more are made.

**It never pushes and never releases.** A release goes to every player, the log holds text that the game and other people wrote, and a wrong
escape rule costs a wade. That step is one sentence of the maintainer: "release the wade fixes".

### Release a fix

For the session that gets that sentence:

1. `git branch --list "death/*"`, then for each: read `.wades/deaths/<date>.md` and `git show death/<date>`. The commit message is the writer's own
   claim: read the changed function and the rule comments around it, and the log (`<profile>/wades/deaths/<date>.txt`) at the cited times.
2. Two fixes for one cause, or a fix that fights a rule: take the better one, or none. Delete the branch of a fix that you do not take.
   A DEATH FIX STARTS WITH ITS REPLAY (the maintainer, 2026-12-14; `src_new/tests/replay/README.md`): generate the draft
   (`tools/death_replay.py <id> --from <a quiet moment>`), write its anchor and its properties from WHERE IT WAS LOST and THE CHANGE,
   see each property reproduce the death on the code without the fix (listed in `src_new/tests/replay/known_open.lua`), then apply the
   fix and see it pass, and delete its `known_open.lua` entry in the same commit. A fix whose replay still reproduces the death is not
   taken. The first four (2026-12-14_145525, _152538, _153804, _154419) reproduce on v4.7.675.
3. In your own worktree: `git cherry-pick death/<date>` for each one that you take, correct the document that the message names, then the normal
   release (version, change log, full check, push, tag: `docs/ai-includes/git-and-release.md`).
   **Before the full check, bring the table of blows up to date:** `python -B tools/mob_db.py export` (it merges), then `python -B tools/mob_db.py --check` shows no
   `WARNING`; commit `kb/mechanics/denizen-blows.json`, `.md` and `basher/020` together. Nobody did it from 2026-12-22 to 2026-12-24: 100 of 199 denizens were behind.
4. Read the list "Why we died, and how we improve" in the report. An `[open]` change of our code has no branch: the tool could not prove it with a
   test, or a rule of the maintainer is in the way. Examine the first ones (they cover most deaths), make those that are right, and ask the maintainer
   about a rule. After the release, close each one: `tools/wade_report.py done <date> "v<version>: <what>"`. Do the same for a change that you made outside
   this list, because a later analysis reads what was released.
5. `git branch -D death/<date>`. When the branch is gone, the game stops to say "a fix is ready", and the state of that fix is `done` (`settle`): a later
   death knows that the change was released or dropped, and the analysis reads the code that is there.

The first run (2026-12-03) explained the three deaths of one wade. It made one fix (one silent SURVEY is not "we left"), which is in v4.7.566
after a review: the review corrected one comment and no code. From the third explanation came a second fix, made by hand.

### Reviewed deaths: Serpent, Airborne, 2026-12-10 (vNEXT)

These explanations accompany the deaths list described above. The source is our own client,
Leviticus, Serpent, v4.7.651. Both saved logs name ripple 38. The excerpts and original line
ranges are in `kb/raw/live/2026-12-10_airborne_leap_death.txt:1`; the original death headers are at `:8` and `:585`.

- **13:23:06.985, errant magma elemental, file `2026-12-10_132307.txt`. HIGH: an untreated leg
  refusal.** The game says "Both of your legs must be free and unhindered to do that."
  beside `ll1`, then repeats the refusal; the death follows (`raw:48`, `:49`, `:204`, `:246`).
  This has the same missed-refusal failure as the later death. The old `legOut` omitted
  `crippled*`, and trigger 345 required both legs to appear in its broken/damaged/mangled
  lookup (HEAD `009:599`, `345:78`, quoted in `<scratch>/air_head_source (scratch log, not kept):1`).
  The prompt cannot prove which internal key was present: both left-leg aliases print `ll1`
  (`008_Affliction_Colouring.lua:91`, `:96`). That exact tracker cause is UNVERIFIED.
- **13:25:22.251, unbound magma elemental, file `2026-12-10_132522.txt`. HIGH: unsafe flight,
  followed by another untreated leg refusal.** Airborne says "All denizens gain the ability
  to fly" (`raw:26`). The client chooses FLY-KITE (`raw:365`), the ring takes us up (`raw:461`),
  the game prints `Balance used: 2.0s.` (`raw:465`), and the elemental flies up after us
  (`raw:476`). The later southward escape prints its decision (`raw:504`), receives the leg
  refusal beside `ll1` (`raw:546`, `:548`), and the elemental kills us (`raw:564`).
  HEAD `_canFly` checked Deluge, binding, configuration and the grounded latch, but not Airborne
  (`009:4066`, quoted in `<scratch>/air_head_source (scratch log, not kept)`).

Here `raw` means `kb/raw/live/2026-12-10_airborne_leap_death.txt`; source filenames beginning
`009` and `008_Affliction` are under `src_new/scripts/levi_ataxia/levi/ataxia/` (009 in
`mnemosyne/`), and `345` is under `src_new/triggers/levi_ataxia/for_levi/leviticus/`.

The capture corrects the supplied decision-log account: the northward DISENGAGE is followed
by a successful leap, not a leg refusal (`raw:273`, `:307`). Its later "we already left one
room" therefore has a real landing behind it (`raw:330`). A landing after the failed hover
is not confirmed: the prompt still says `YOU ARE FLYING` after the late leg refusal (`raw:549`).
UNVERIFIED: the exact queued command text and the first flight's prone/webbed state. The saved
window logs and excerpts were checked; the separate decision log was not supplied. Whether
the new tumble would have saved either life is also UNVERIFIED; neither log contains that run.

**How we improve:** our code rejects Airborne before choosing flight (`009:4167`), recognises
the crippled-leg aliases (`009:599`), and lets the game's refusal replace a watched leap at
once (`009:2924`). The mend or the 10-second bound clears the temporary evidence (`009:613`,
`:2958`), and the own-icewall guard stays in place. The regression scenarios are in
`src_new/tests/test_mnemosyne.lua:11621`; their before/after execution is pending because the
runner cannot import `lupa` (`<scratch>/air_regressions_head (scratch log, not kept):1`). The maintainer's next
live check is the `vNEXT (Airborne and escape legs)` row in `docs/live-checks.md`.

## The wade of 2026-12-24: where the time went (Serpent, ripples 55 to 60)

Raw record `2026-12-24_144354_Serpent.log`, decision log `2026-12-24_144249_Serpent.log` (both outside git), all OURS. The wade began on
v4.7.839; v4.7.847 was loaded at 14:47:31. The verdict of each live check is in its row of `docs/live-checks.md`. "Checked" = a second counter
got the same from the raw files without seeing our number (`tools/repeats.py`, control `rederive`).

| Where the 2,644 s went | Seconds |
|---|---|
| Fighting | 784 |
| Next door after a tumble | 780 |
| From the last kill of a room to the next step of the sweep | 423 |
| The two rests of 120 s after a death (`mnemosyne/023` `PAUSE`, on purpose) | 252 |
| Before the first descent | 178 |
| Boon screens and the game's own countdown | 112 |
| Empty rooms on the way, and next door after a plain step out | 115 |

**What to build from it**

| Finding | Measured cost | Ledger |
|---|---|---|
| **The curseward (Mind Palace) holds the next step of the sweep.** 54 casts of 3.40 s of equilibrium; all 54 wards were broken by our own first attack, a median 0.17 s after we came in. Four wards repelled anything (16 afflictions, 12 of them in one visit in which we were transfixed and could not swing) | 130 s if each wait that something else also held counts as free, 205 s at most. Checked | T112 |
| **We tumble out at good health.** 45 of 75 trips began their tumble at 90% health or more, 63 at 70% or more; each tumble is 8.3 s of balance | 407 s next door for the 45, 549 s for the 63. Checked | T102 (v4.7.849) |
| **Two vampires held us** (noblewoman and vampiress, room 66204, ripple 57): 13.7 s and 8.1 s, one attack of ours in each visit, about 11 s and 5 s of it transfixed or stunned | 36,025 and 31,224 health; down to 6,874 and 11,927. Checked | T104: a price for the hold does not pay; T114 for the late step |
| **The end of a recovery** waits for the 2 s tick after the DIAGNOSE has said that we are clean, or asks a second time | 21.5 s in 12 of 17 landings. Checked | T113 |
| **A queued step out is lost** after a transfixion, and by our own queue clear | 1.09 s at 38% health, 0.67 s | T114 |

**Looked at, and nothing to build**

- **The lightwall of Searing Light pays:** 25 casts of 3.40 s, 2.1 targets each on average, a median of 9,990 damage a second against 3,582 for the bite (critical hits included).
- **The reap goes at 76 rage and above** (16 times): the rage floor of 40 for the 23% damage bonus plus its cost of 36. That is the setting, not a fault.
- **The bloodshield cannot go up earlier:** the game refuses it off balance.
- **Volcanic inferno** took 185,393 health at ripples 59 and 60 (105 ticks, about 1,859 every 5 s in every room): only fewer seconds help.
- **The waits of ripple 58** are the rule for Haemophiliac (mana back to 95%).

## Seconds beside an enemy without an attack (wades of 2026-12-22 afternoon to 2026-12-24)

Question: while a hostile denizen is in our room, which seconds does no attack of ours cover, and what took them? An attack covers the balance or the
equilibrium that it costs, from its own line on. Nine raw records, two classes (Runewarden and Serpent), 37,028 s of wade, all OURS, counted once (UNCHECKED). The scripts and
their rows: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-idle/`.

11,434 s beside an enemy: 9,173 s covered, 2,261 s not.

| What the uncovered seconds were | Seconds | Health lost in them | What it is |
|---|---|---|---|
| Free, the first attack is not out yet | 511 | 826,660 | Most of it is the way to the game and back: 0.05 to 0.3 s in each room. The health is their opening blows, which land as we come in |
| Free, between two attacks | 373 | 205,005 | 2,300 pieces under 0.15 s make 91 s; the long ones are stuns and a move that was refused and sent again (T114, T116) |
| Balance of a step (`lvmove`) | 211 | 238,760 | The way in and out of hit and run |
| SKETCH | 108 | 76,698 | Runes in a room with an enemy |
| Balance of the tumble out | 107 | 202,727 | T102 (v4.7.849) swings again before it |
| Held by a transfixion | 96 | 112,800 | T104: no price on it pays |
| TOUCH BRAZIER | 82 | 49,592 | |
| The bloodshield | 80 | 96,678 | It blocks the next attack |
| Equilibrium of a step | 71 | 139,414 | |
| STAND | 68 | 89,515 | |
| DIAGNOSE | 60 | 57,811 | The recovery's share is T113 |
| FLAY | 52 | 15,521 | It strips their shield |
| Impaled | 40 | 88,930 | T104 |

Stuns are about 56 s of the two "free" rows. Every other cause is under 40 s.

**What to build from it:** no cause is both large and without an owner. The one new thing is small: the first attack lands a median 0.18 s after we
come in, 227 s over 1,250 rooms, because the sweep steps in, reads the room and then attacks. The way back in of hit and run carries its attack in the
same queue entry since v4.7.849. The sweep could do that for a room that a glance has shown to hold one or two known denizens (T119, at most 2% of the time beside an enemy). **Not built (2026-12-24):** the attack would leave with the step, so before LEVI has seen the room; since v4.7.848 the first swing waits for exactly that look, because it carries the way out of a crowd. 0.18 s a room does not pay for a blind swing. Open it again only with a glance that proves to be right each time.

## Small gaps of the swarm code, measured (2026-12-24)

Five gaps that reviews had left open. All numbers: OURS, the raw records and decision logs of 2026-12-21 to -24, counted once (UNCHECKED) unless the
row says more. The scripts: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-gaps/`.

| Gap | What it cost | Result |
|---|---|---|
| One point of the target's health counts as progress, so hit and run goes on (`S._pullProgress`) | 326 times "progress" by the target's health: 1 point 6 times, 2 points 15 times. 2 of 140 chains had 3 cycles or more with 3 points a cycle or less (13 s and 17 s) | Nothing to build |
| The slain line has no id, so our target was taken for the dead one (`S.onSlain`) | Another denizen was the dead one in 226 of 2,766 kills [checked: rederive]. 1 of 38 rooms that an escape left alive ranked as cleared while that denizen lived; it stood beside us, so no harm. 10 of 50 times the number left there went down for one that lived. No wound and no second came from it in these four days: the reason to build is the way out, which trusts these marks | Built: the id of the corpse (`ataxia_corpseId`) |
| A step refused by "don't be so hasty" waits | 18 refusals, each in the sweep, none beside a denizen. Since v4.7.846 the step goes again after 0.56 s (4.9 s before) | Nothing to build |
| The two rows of a boon pair must not move alone (`holdUnderPlaced`): no test | No pair of today's boons has a boon that this rule moves | Two tests. Without the guard of the push, the boon with the cost stood first, without its immunity |
| `swarm.leaveRate` (13% a second; 0 = off) has no command | No case in the logs where another value was wanted | Nothing to build: `lua ataxia.settings.reporting.swarm.leaveRate = 15` sets it |

## Grievous wounds: measured, nothing to build (2026-12-24)

Question (board row q23): our tracking does not count grievous wounds. How often do they stand on us, and what do they cost? **Never, in all the logs that we have.** The game's three lines ("Blood
flows freely from a grievous wound.", "The flow of blood stops as your wounds close.", "suffering from ... grievous wounds.") stand 0 times in the 12 raw records of 2026-12-21 to -24
(1,119,086 lines), 0 times in 71 fight logs and 0 times in the 88 logs of `kb/raw/logs/` (OURS and other players', one count). So there is no cost to our healing to measure, and no rule to build.
The cure order knows the affliction: priority 3 (`ataxia/001_Default_Curing_Prios.lua`, `grievouswounds`), and `CURING PRIORITY LIST` of 2026-12-21 11:58:02 shows it at 3 on the server too.

What would open the question again: the boon Ultimate Wounding (each blow gives a wound instead of damage; held in no wade of season 3, and once in season 2 as Pain
Procrastinator, claimed at ripple 8 of a wade that was lost at ripple 10 and has no log), or a player with the skill Undeath: SOULBLEED REAVE gives up to three wounds
a strike, and SOULBLEED CONSUME kills at 15 (BASE, `kb/raw/abadmin/undeath_reave_3124.txt`, `undeath_consume_3133.txt`).

## Our own ways under the mana line: measured, nothing to build (2026-12-24)

Question (board row q22): the server stops CLOT and FOCUS at its mana line, but not a CLOT that the player types, nor what LEVI sends. Under half mana a corrupted priest kills at once
(`mnemosyne/032_Priest_Mana.lua`). Which of our own ways go under the raised line (56%, with Savant 65%), and which did? Twelve raw records of 2026-12-21 to -24, every drop of 0.3% of our
maximum or more, OURS, one count (UNCHECKED). The scripts: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-own-mana/`.

| Drops that ended under 65% mana | The 4 ripples with a priest's affix (65, 71, 73 as Runewarden; 60 as Serpent) | Ripple 45 and up, no priest |
|---|---|---|
| FOCUS of the server | 10 drops, 103% of our maximum | 28 drops, 705% |
| CLOT of the server | none | 590 drops, 11,308% |
| CLOT that the player typed (and the server's in the 3 s after it) | **none** | 22 drops, 323% |
| Everything else: their mana burns, CURSEWARD, SATIATION | 5 drops, 3% | 110 drops, 417% |

- **With a priest about, only the server's FOCUS went under it,** and since v4.7.849 the raised line stops that. LEVI sends no CLOT and no FOCUS itself (`git grep` in `src_new`: none), and its costly
  attacks ask the floor since v4.7.849 (`ataxia_manaMaySpend`, basher/002). CURSEWARD costs about 1%.
- **The typed CLOT is a habit at the line:** 17 times `clot 1000`, 12 of them at 45.0% to 45.3% (where the server had just stopped) and 5 within 2.2 s after another one. One command clots at most 50 times,
  2,400 mana, 20% of a Runewarden's maximum. With a priest about the server now stops at 56% or 65%, so the same key there ends at 36% to 45%, under his kill line. It has not happened: those
  four ripples bled little. If a wade shows one, the place for a warning is `032_Priest_Mana.lua`.

## A blow that bounces off a shield, visit after visit: measured, nothing to build (2026-12-24, board q40)

13 raw wade records of 2026-12-21 to -24, 15.2 h (OURS, counted once; the script: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-bounce/runs.py`). A blow bounced in 35 of 923 ways in
of a hit and run. Visits of one room in a row with a bounce: 82 times one, 7 times two, 2 times three, once four. **A shield that we remember through the step out would seldom be the one
that we meet:** in most of these rows the denizen attacked while we still stood there, its shield fell (the fade line), and it had a new one when we came back. With the shield still up we
left 6 times and came back: 3 bounced again, 2 visits had no blow, and once the shield fell first. Two of the three are the tumbaga malagma of 20:09:26 to 20:09:42 (four
visits). A raze carried in by the memory would have saved two visits there, about 10 s, and it costs a visit of its own whenever the shield has fallen. So nothing is remembered.

## Ready and not used when our health fell under half: a card drawn too late (2026-12-24)

Question (board row q26): in the 5 s before our health fell under 50%, which tool was ready and stayed in the bag? Twelve raw records of 2026-12-21 to -24, OURS, one count (UNCHECKED); the scripts:
`%LOCALAPPDATA%/LEVI/analysis/2026-12-24-ready/`. 94 falls, 19 of them with a death within 15 s. From 2026-12-23 on: 49 falls, 13 with a death; in the 5 s we lost a median 65% of our maximum health,
and the biggest single blow was a median 19%.

| Tool | What the records say | Built |
|---|---|---|
| Health sip, potash | Idle for whole 5 s windows in both wades of 2026-12-22: the server's line stood at "Sip health at: 30%" until 16:59:04 (`curing siphealth 80`). After that practically never idle | the rest is v4.7.853 (hidden health) |
| Bloodshield | Up in 9 of the 49 falls, it blocked a blow in 14; in 17 no rule asked for it (as a rule three denizens). It needs balance and equilibrium (0 of 663 raises went with the balance down), so it takes the time of a swing: in a crowd 0.71 s costs about what one blocked blow saves | nothing |
| Icosse (a reflection) | 18 draws, each 1.4 to 2.8 s of balance; the reflection was gone after 0.1 to 1.7 s, one blow. While off balance we lost 11.6% of our health on average | nothing: about even |
| Maran | 2 draws, no balance. It stands behind the 20% line, a rule of the maintainer | nothing |
| **Seasone** (health elixirs 10% stronger for 5 minutes) | **Used at the wrong moment.** The only rule was 35% health: 10 orders in 6 emergencies, 5 drawn, 1.4 to 2.4 s of balance each, in which we lost 1 to 69% of our health; 2 of the 5 and 3 orders that never ran were in the last seconds of a death (2026-12-22 10:28:46, 2026-12-23 12:37:23 to :26 and 14:12:00). Each order is a `queue addclearfull`: at 12:23:51 it took the place of an attack. All that wade its 3 charges lay full | **yes, below** |

**The rule since v4.7.856** (`basher/010`, `DOOR_CARDS`): next door to a crowd (the glance shows as many denizens as Matic's number, 3) Seasone is drawn before Matic, with nobody here to hit us, and
the step waits for its answer, 3 s at most. The bloodshield goes up first, when the cloak is full: the draw takes the balance that the raise needs
(`docs/reviews/rca-card-before-door-2026-12-24.md`). Not while it is up (the defence `seasonelegend`, 305 s), not twice in 300 s, not with `aconfig seasone` off. The same records replayed with that rule (three
charges, one back each hour): 34 draws in 12 records, 311 of 1,150 health sips under it, about 9 sips a draw, each about 2% of our maximum better. At 4 of the 10 emergency orders the card would
have been up already, the three of the death of 12:37 among them; at 2 of them (one emergency) the doors would have spent the last charge, and at 4 one or two charges were left (a second count). The draw at 35% stays behind it, because it is
the maintainer's own rule; whether it should go is his decision (T135; `mnem cards seasone 5` nearly ends it). A door's draw that gets no answer holds the door rule for 300 s, not the draw at 35%.

## A way out that our own queue clear deletes: measured, nothing to build (2026-12-24)

Question: does a `cq all`, a `clearqueue` or an attack's `queue addclearfull` of ours delete a step, a leap, a tumble or a fly that still waits in the
free queue, with nothing in its place? The 13 raw records of 2026-12-21 to 24 (OURS; Runewarden, Serpent, Blademaster), counted from the game's own lines
(`Added LVMOVE to your free queue`, `Running queued free command: LVMOVE`, `All queued commands cleared`, `Queued free commands cleared`):

| Queued moves (`lvmove`) | Count |
|---|---|
| added | 7,742 |
| ran | 7,537 |
| replaced at once by a newer one | 145 |
| deleted with no new one | 60 (0.8%) |

Of the 60, the lowest health at the moment was 10,226, and the two lowest stand in one chase of a boss at which nobody wanted to flee
(2026-12-22 17:34:08 and 17:34:09). No death and no emergency has one. The largest single group (5) is a Serpent's attack round after a step at full
health. So no sender gets a new guard for this. Script and rows: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-queueclear`.

## A direction that the game refuses: measured, nothing to build (2026-12-24)

Question (board row q20, T130): `gmcp Room.WrongDir` also comes for the random step of stupidity. How often does our map then forget a real exit (`mnemosyne/008`, `M.onWrongDir`)? **Never.** Twelve raw
records of 2026-12-21 to -24 beside the decision logs, OURS, one count (UNCHECKED); the scripts: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-wrongdir/`.

- "There is no exit in that direction." came 81 times; 22 of them reached our handler (its echo names the direction). In all 22 the room really had no such exit, so nothing true was taken from
  the map: 2 of the sweep's own steps, and 20 tactical moves, which never condemn an exit.
- **3 of the 20 are stupidity** (2026-12-22 09:10:26 and 09:28:16, 2026-12-23 14:10:11): another direction than the one we sent. Each used up one try of the way back in; too few for a rule.
- **17 are a pull whose step in did not go,** so its step back ran in the old room. That is 17 of 236 pulls: 6 times a slow step ("You limp slowly", "You slowly hobble": the step takes about a
  second and the rest of the entry runs before it), 5 times our own bloodshield had the equilibrium (all in the wade with v4.7.820, none since), 4 times "The hands of the grave" threw us off balance,
  2 times the refusal came with the arrival line of another room. We then stood beside the enemy without a step back. The health lost in the 5 s after it: 12% in the mean for the bloodshield
  (lowest 73%), 9% for the slow step (lowest 86%), against 5% for the other pulls. No case became dangerous.
- The other 59 did not concern the sweep: a second copy of a step that had already gone, and keys of the player.

## The tumble that sheds, without Acrobat: measured, not built (2026-12-24, board q47)

The question of the death census: in a room that deals a quarter of our health in 4 s, is a plain step better than the tumble of Roll Hide (`S._shedCmd`)? The case: Magi, ripple 27,
2026-12-04 12:59:50, 32% health, dead inside the tumble. The rule tried on paper: without Acrobat, known blows x 4 s at or over our health in percent, then the step.
OURS, the decision logs of December and the raw records of 2026-12-21 to 24; one reader, UNCHECKED.

| Count | Result |
|---|---|
| Tumbles that shed, in December | 494; 216 of them slow (3.9 s), all below ripple 50 where the ripple is known (133) |
| Slow ones for which the known blows can be summed | 207 (189 with the count of denizens from a row, 18 with a guess) |
| The rule fires | 8: one death in the tumble (12:59:50), six that landed (at 11, 23, 44, 72, 74 and 100% health), one whose end is not known |
| Deaths in or right after a slow shed tumble | 4; the rule fires in one of them |
| Steps and leaps under the same condition, below ripple 50, without Roll Hide | 6: three were followed and all three died within 13 s, three were not followed and lived |

- **Not built.** The step would have been tried 8 times for one death, and where somebody came along after such a step we died 3 times of 3. After a shed tumble nobody came along.
- **What the same count carried** is the other slow tumble, the one on a hurt leg that sheds nobody: `07-explorer.md`, "On one hurt leg the way out is a walk".
- **How to repeat it:** `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-slowout/` (`est.py` the 207, `cmp.py` the steps, `legs.py` and `ladder.py` the hurt leg).

## Near deaths below ripple 50: how low we fell and lived (2026-12-25, board q51)

The death census counts the deaths. This counts the falls to 25% health or less that we lived through, and asks what would have stopped them earlier. OURS: the decision logs of
2026-11-29 to 12-20 and the raw records of 12-21 to 24. Today's code is BY READING unless it says REPLAYED (the real scripts on the state of that prompt).

| Health fell to | Raw records: falls / with a death within 30 s | Decision logs from 12-03: fights / deaths |
|---|---|---|
| 50% | 24 / 9 | 181 / 48 |
| 35% | 12 / 8 | 91 / 40 |
| 25% | 8 / 8 (7 deaths) | 61 / 34 |
| 15% | not counted | 36 / 25 |

Read whole: 34 tower fights with a fall to 25% or less, 22 lived and 12 died. What saved the 22: a way out of ours 15, a heal in the room 2, the kill 2, a shield 1, the player's own
hand 1, not shown 1. The ripple of 12 of the 34 is not known.

| Common cause | Lived / died | Today |
|---|---|---|
| The Magi's reflection stand is asked before a ready Roll Hide tumble | 2 / 1 | OPEN, REPLAYED: ledger T154, a question to the maintainer; `../basher/05-safety-systems.md`, "The stand and a ready shed tumble" |
| Two latches: "we already left one room", "the swarm follows every retreat" | 3 / 2 | board q45 |
| The explorer is off, so no way out on foot goes | 2 / 1 | ledger T150, a question to the maintainer. The shed and the Magi kite go without the explorer |
| The way out is slow: a tumble of about 4 s without Acrobat | 4 / 0 | the section above: a plain step was no better |
| The way back into a room that just hurt us | 2 / 0 | priced since; one fight each |
| A tumble or a hover that ended beside a living denizen | 4 / 0 | solved (v4.7.676, 690, 846) |
| Prey of an EARLIER ripple refused every way out | 1 / 4, perhaps 2 more | solved (v4.7.597) |
| One fight each: a reflection that did not stop the blows, aeon before the shed, a refusal that started the clock, the lightwall in the first round | 4 / 0 | the last two solved; no rule for the others |
| One hard hitter against the stand and the spent retreat | 0 / 2 | one leaves a prompt earlier now (REPLAYED) |

- **Not covered:** what hit us (the decision logs hold our decisions, not the game's lines), and the live game.
- **How to repeat it:** `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-near-deaths/` (`nd1.py` to `nd7.py` the falls, `st1.py` to `st3.py` the stands, `test_nd_replay.lua` the replays, `ref/` the
  independent reader).

## What holds an ordered way out (2026-12-24)

Question (board row q8): in 5 of 15 replayed deaths something held us before the step out went (`kb/mechanics/deadly-rooms.md`, "The deaths of season 3"). What
holds a way out, for how long, and what would a rule save? Twelve raw records of 2026-12-21 to -24, Runewarden and Serpent: 1,120 ways out that were ordered beside a
living denizen and went, from the order to the exit. An order that waits for the swing in front of it counts from the arrival. OURS, one reader (UNCHECKED) unless marked. "Bars" = health lost
in those seconds, in units of our maximum. The scripts: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-held/`.

| What held it | All 1,120: seconds, bars | The 59 in which our health fell to 50% or less: seconds, bars |
|---|---|---|
| The balance of the entry itself: its swing, its step, its wall | 1,108 s, 63.6 | 50 s, 5.9 |
| The balance of an attack sent before it | 868 s, 51.1 | 35 s, 6.3 |
| Nothing visible: the way to the game and back, a lost order, a denizen that blocks the door | 167 s, 11.0 | 21 s, 2.9 |
| The balance of an earlier way out | 102 s, 6.4 | 16 s, 1.8 |
| Impaled, transfixed, roped or webbed | 116 s, 9.0 | 41 s, 4.8 |
| A cure, a card or an item | 62 s, 4.8 | 4 s, 0.7 |
| Stunned | 53 s, 0.7 | 8 s, 0.3 |
| Frozen (a step still goes, about 1 s slower: 5 cases) | 25 s, 5.6 | 3 s, 1.2 |
| Paralysis, aeon, a broken leg | 16 s, 2.5 | 5 s, 0.4 |

- **Our own swing is the hold.** It takes more than all bindings together, also in the bad exits. A shorter swing in front of the step is the lever: board row q13 (the
  Serpent's bite of 2.8 s against the garrote).
- **The bindings have no rule left to build.** In 29 of 44 such exits the binding came while the order already waited for our balance, so an earlier step helps and a faster cure does not: the
  game writhes for us from the first moment. A price on the denizens that bind was measured before and saves next to nothing (T104, `kb/mechanics/denizen-behaviours.md`).
- **The five deaths:** impaled twice (12-24 14:58, 12-22 16:42), paralysed (12-19 16:46), a burning room (12-19 17:38), our own icewall with both legs broken (12-19 12:49, a Bard). The last two are ours: under Blazing our own rule kept the hover down until 2026-12-24 (`07-explorer.md`, "The hover under Blazing").
- **A denizen that blocks the door** ("<name> stops you from moving that way.") cost 24 exits a median of 1.2 s after our balance. The jump goes at once since v4.7.836.

**The icewall in front of the jump: open, not changed.** Exits from a room with exactly three denizens [checked: rederive]:

| Way out | Exits | Until we are out, median | Health lost until then, mean | Health lost in the 10 s after, mean |
|---|---|---|---|---|
| Icewall, then the jump | 26 | 4.9 s | 34% | 20% |
| Walk | 62 | 2.4 s | 19% | 25% |
| Tumble (with Roll Hide) | 56 | 1.4 s | 14% | 10% |

The wall costs 2.5 s and 15 points of health before we are out. Whether it gives them back is not proved: where we stayed next door for 4 s or more, 27% of them came along behind a wall and
41% after a walk (17 and 23 exits), and the health before and after adds up to 54% and 55%. The rooms were not the same, and Maklak's Promise was held in none of the 26. Counted again by denizen in `kb/mechanics/walls-and-jumps.md` (the session of branch `wallpays`): the build decision is there.

## Which damage type kills us, and the cheapest answer (2026-12-24)

OURS: the 12 raw wade records of 2026-12-21 to 24 (Runewarden in full plate, Serpent in scale mail; 173 ripples, 16 deaths). One reader, UNCHECKED
by a second. A "health bar" is our maximum health at the moment of the hit. The game's own rows "Health lost: N (type)" are counted.

**What we take**

| Class | Ripples | Counted | Health bars a ripple | Physical | The largest types |
|---|---|---|---|---|---|
| Runewarden | 1-25 | 35 | 3.2 | 70% | cutting 40%, blunt 31%, unblockable 8%, fire 7% |
| Runewarden | 26-50 | 30 | 3.6 | 49% | cutting 36%, blunt 13%, psychic 9%, fire 9%, unblockable 9% |
| Runewarden | 51+ | 24 | 4.8 | 34% | cutting 24%, fire 18%, psychic 12%, unblockable 10%, blunt 10% |
| Serpent | 1-25 | 50 | 2.9 | 69% | cutting 38%, blunt 31%, unblockable 6%, fire 5% |
| Serpent | 26-50 | 25 | 3.3 | 38% | cutting 20%, blunt 18%, unblockable 15%, fire 11%, cold 9% |
| Serpent | 51+ | 9 | 9.5 | 24% | asphyxiation 19%, cutting 15%, poison 15%, unblockable 14%, fire 13% |

**What killed us: no one type.** In the last 10 s before the 16 deaths physical damage was more than half in five (ripples 29, 30, 47, 55, 55). Of the seven
deaths below ripple 51 it was three, and two were cold and fire (Chief Inspector Wavel). The largest group in the nine deaths from ripple 51 on: physical, electricity
and fire twice each; magical, psychic and poison once each.

**What each answer would have given.** At the rate of those last 10 s:

| Answer | Later by |
|---|---|
| 15% physical resistance (Physical Mastery, Earthen Will) | 0.0 to 1.3 s; at the seven deaths below ripple 51: 0.9, 0.8, 1.3, 1.0, 0.5, 0.0, 0.2 s |
| 12% resistance to all damage (Third Skin) | 1.4 s at each of them |

**What is used up already**
- Armour: both suits are Empowered with the runes Gebo and Gebu ([armour.md](../../../kb/mechanics/armour.md)). Full plate for the Serpent needs the boon Forgeweaver.
- The Shield of Absorption (11% cutting and blunt) is in our hand in both classes: `You begin to wield a Shield of Absorption in your right hand.` stands in the records
  of both (Serpent 2026-12-23 12:55:29, beside the whip).
- The five resistances that we keep up (fire, cold, electricity, magic, poison) were up 96 to 100% of the time in a fight, and 3 s before 15 of the 16 deaths.
- The advisor (014) weighs a resistance by the share of its type in the damage that we take: 15% physical at a share of 50% scores 0.62 times 12% to all damage,
  and by the damage it is 0.625 times (read in the code, not run).

**Recommendation: change no setting for a damage type.** Where both are offered, a resistance to all damage of 11% or more beats 15% physical at every depth
(15% x 70% = 10.5% in ripples 1 to 25; 5.7 to 7.4% in 26 to 50), and the advisor does that already. No resistance gives more than about a second and a half, so
the lives below ripple 51 are in leaving sooner and killing faster ([rca-deaths-below-50](../../../docs/reviews/rca-deaths-below-50-2026-12-23.md)).

**OPEN:** what the trait Nimble costs. `TRAIT INFO` says "less resistance to damage" without a number, and the 12 records do not name our traits, so they cannot show it.

## What only the round sends when our health is low (2026-12-24)

OURS: the 12 raw wade records of 2026-12-21 to 24 (Runewarden, Serpent; 173 ripples, 16 deaths). One reader, UNCHECKED by a second. The fix is v4.7.858,
[basher/05-safety-systems.md](../basher/05-safety-systems.md), "The rescues that go while no round goes".

**No round goes when we need one.** Our health fell to 35% or less in a fight 59 times; in 49 of them no round went out before it was over. In 12 of the 16 deaths there were 1.3 to 6.6 s from
35% to the end, and a round went out in 2 of those 12. So a heal or a card that only the round sends is silent in most emergencies.

**Webs and ropes** (webbed, entangled, constricted, snared, roped). 101 spells. While bound we lost 1,585% of our maximum health (all spells added up). The Morimbuul card stops new ones for 300 s
([cards.md](../../../kb/items/cards.md)). When to draw it, replayed on those spells with 4 charges, one back an hour:

| Draw when a binding ends | Draws | Times with no charge | Spells under the card | Health lost in those spells |
|---|---|---|---|---|
| always | 14 | 19 | 68 (164 s) | 1,001% |
| at 90% health or less | 13 | 6 | 63 | 1,002% |
| at 75% or less | 6 | 0 | | 499% |
| at 60% or less | 3 | 0 | | 324% |
| from ripple 26 on | 8 | | | 873% |

Built: always, the simplest rule with the same cover as 90%. The last column is what we lost while bound, NOT what the card saves: a denizen that does not web us still hits.
Under the card we fought 630 s with no web and no rope, where about 2 were to be expected: that proves nothing yet (live check 955). A transfixation came 0.24 s after a draw, so the card does not stop
that one, and it is off the default list.

**Maran** (the barrier takes 25% of the damage, up to 5,000). At 20% health: 10 draws, 4 times empty, median 5% of our health for a draw, and before the deaths the draw came 0.1 to 1.7 s before the end.
At 35%: 14 draws, 15 times empty. It stays at 20%.

**Bulwark** (Runewarden battlerage) works off balance (118 of 171 uses), but it was ready in 2 of the 39 falls to 35% as a Runewarden (25 times no rage, 6 times on its cooldown, 6 times up already), and at no death. Not built.

**The other way round: an order that holds the way out.** With Healing Metabolism LEVI sends `satiation` below 75% health (4.00 s of equilibrium BASE, median 2.4 s OURS). It asked for the equilibrium only.
Off balance the game refused it 70 times and kept it in the balance queue; 29 of the 49 that ran came from there. In 6 cases a step or tumble that was ordered already then waited 2.2 to 3.6 s. At no death
was that the cause: before the one of 2026-12-22 16:42:51 the tumble did not run with the equilibrium up either. Since v4.7.858 it waits until both balances
have been up for 0.5 s, for the escape, and for a rescue that is due. In the Blademaster wade of 2026-12-24 (19:19) the old rule sent it 6 times, each time off balance, and the defence came up 0 times. Replayed, the new rule sends it 3 times;
in the other 3 the health was back at 75% within 0.2 s (OURS, one reader, UNCHECKED).

## The denizens that kill us

The maintainer, 2026-12-07: *"Make a local system that captures and stores the denizens we die to and why so that we can analysis how to play
against these denizens. Annotate their typicaly attacks, afflictions, given, timing, etc."* `tools/denizen_deaths.py` does this. `wade_report.py`
calls it after `wade_db.build`, so the task of 15 minutes keeps it current. A fault in it prints `denizens: failed: ...` and the report goes on.

```bash
python tools/denizen_deaths.py                          # build .wades/denizens.db and .wades/denizens.md
python tools/denizen_deaths.py --show "undead colonel"  # one denizen's section
python tools/denizen_deaths.py --json "undead colonel"  # its record as JSON (for a danger model)
```

- **What it reads.** The `deaths` and `hits` rows of `wades.db`, every death log (`deaths/<date>.txt` in the tower, `deaths/out_<date>.txt`
  outside it), the explanation of each death (`.wades/deaths/<date>.md`, its bold first line) and the game's affliction records
  (`kb/afflictions/afflictions.json`, `afflicted_msg` and `cures`).
- **An attack** is a game row that names a known denizen and says "you" or "your", or the row right before a damage row that names one ("... sending a wave of
  freezing spray in all directions." never says "you"; such a blow had no owner until 2026-12-15). The rows after it, up to the next attack or our prompt, belong
  to it: damage and its type, the afflictions whose game line shows, an immunity that stopped one, a hidden venom, limb damage ("has dealt 30.0%
  damage to your head"). Not attacks: our own actions ("As you point ...", "your attack ..."), a corpse in our inventory, a blow on our
  reflection (counted as `reflected`). Our own pets are no denizens: the tool reads their keywords from the basher code
  (`ataxiaBasher.ownDenizens` seed and `ataxiaBasher_CLASS_PETS`).
- **A death** keeps the last 30 s (`--window`): each attack, our health at each prompt, what our system echoed, the worst 5 s of damage
  (`burst5`), the damage of the last 10 s, the game's list "You were afflicted with ... when you died", and our defences (the `- ( def X ) -`
  rows of the log, else the death row's `defs`). Our maximum health is the highest prompt of that log: boons raise it in the tower, so
  `wades.maxhp` is only the fallback.
- **It grows.** `denizens.db` keeps the events and deaths of a log that is gone (the client keeps the newest 200 logs of each kind); a log
  that is there is read again. Each denizen's record (its deaths, top attacks, afflictions given, immunity stops, limb damage, median gap between
  its attacks, damage by type over every ripple, counter-play) is made new from the stored events at each run.
- **Counter-play** is INFERRED from our numbers, never the game's word: the share of its main damage type (no resistance cuts unblockable or
  raw), health to keep above its worst 5 s, the cure of each affliction it gives, the immunities that held, a limb it hits 3 times or more,
  how often it attacks, and the summary of each death it caused.
- **Not a denizen:** "misadventure", and a player (a death outside the tower by one capitalised word). A death to a player is listed
  under "Deaths to players" and stays out of the records.
- **Known gaps.** The three Celepharn logs of 2026-12-04 09:45 to 09:49 have no `Health lost` rows, so those deaths have no damage per
  attack. Deaths recorded before the release that added `defs` (claim denizen-deaths, 2026-12-07) have none in the death row; only some logs have the `def` rows. Several
  denizens of one name in a room make its gap shorter; the record says how many were there.

## What each denizen does to us

The maintainer, 2026-12-15, after a death to two lesser water elementals: *"we may need to conduct analysis and create a database of each mob and what they afflict and
typical damage they inflict (type). Like we die to Elementals a lot"*. And the same day: *"You need to also account for the wade ongoing effects because they denizens
may just be afflicting us due to those"*. `tools/mob_db.py` does this; its head has every rule. `wade_report.py` calls it at each run that rebuilds the database
(measured 2026-12-15: 1.9 s with nothing new, 4.0 s with one new raw record; it reads new files for at most 60 s and leaves the rest for the next run).
A run by hand (`python -B tools/mob_db.py`, `export`) takes the lock of the scheduled run; `show` reads the last numbers and builds nothing. A fault in it prints `mobs: failed: ...` and the report goes on.

```bash
python -B tools/mob_db.py                                  # build .wades/mobs.db and .wades/mobs/*.md
python -B tools/mob_db.py show lesser water elemental      # one denizen
python -B tools/mob_db.py export                           # kb/mechanics/denizen-blows.* and the table of the package (basher/020)
```

**The export merges (2026-12-22).** Each computer has its own records: a plain export from the laptop added 33 denizens, but made 15 that the desktop had measured rough again and dropped 4. So for each denizen the better row
stays (`merged`: measured before rough, then more blows). `--replace` writes this computer's data alone. With no `.wades` on the laptop: `wade_report.py report --offline --out <folder>`, then `mob_db.py export --db <folder>/wades.db`.

| Question | Answer |
|---|---|
| Where does it read? | The raw wade records first (the open one too), then the death logs whose minutes no record has, then `hits` of `wades.db` for the fit and the totals |
| What does it keep? | `mobs.db`: one row for each attack, with the effects of its ripple (`fx`) and the effects whose own line stood beside it (`marks`); `hazards` (damage with no denizen's line); `loose` (afflictions with no denizen's line, or with two attackers). They stay when the file is gone. Everything else is made new |
| Whose damage? | The line right before `Health lost:`. A hazard (the inferno, thorns, the ceiling, a corpse) has its own line and is never a denizen's |
| Whose affliction? | The one attacker of the block, and then only with the effects out. **own**: 3 times and one attack in five with no effect that can explain it (no such effect in the ripple, or its line is not there). **effect**: only with it. **not known**: we never saw enough attacks without it. The page shows each count |
| How often? | Attacks while ONE of that name stands in the room. A death log does not know who stands there, so it gives no rhythm. The beat goes in steps with the speed row: 2.0 s from +5 to +9, 1.5 s from +10 (ripple 50), 2.5 s from +2 to +4 and 3.0 s at +1. In Season 2 the 1.5 s began at ripple 40, so records of ripples 40-49 from before 2026-12-19 are left out (`old_beat`). A FAST kind (`fast`, v4.7.847) keeps 2.0 s below +5: 8 lone gaps or more at +1 to +4, their middle at 2.25 s or under, two fast ones for each ordinary one. Its gaps there are not scaled, and its row has `"fast": true` (Lua `q=true`). In the merge the beat and the mark stay together; a row with no `fast` is from before v4.7.847 |
| Which cells of `hits`? | Not the type of a hazard of that ripple (`HAZARD_TYPE`: Blazing and Volcanic fire, Agoraphobic electricity, Claustrophobic blunt, Last Word unblockable, Suffering of Abbadon cutting): the wade log credits a tick of the inferno to the only denizen in the room ("elite mhun keeper", 13 fire hits of 871 under Blazing; the inferno's were 873). A ripple from 5 on whose effects nobody wrote down counts as having all of them |
| How good is the level? | `.wades/mobs/README.md`, "How a blow grows with the level": about +0.4% of the level-0 blow for each level for the types that are not physical; for cutting and blunt UNVERIFIED (0.0004 from totals, 0.0034 from the attacks of one wade), so the table uses none |
| The blow that killed us | Left out: it shows the health that was left, not its size |

**The page for a person** is `.wades/mobs/README.md` (the top list), one page for each family, and `effects.md` (what each ongoing effect adds, and who killed us under it).
The wade report has the top 20. **The package's table** is written by `export` at a release, not by the scheduled run (it is in git); the report says for how many
denizens it is behind. The gate `mobs` (`--check`) compares the Lua, the kb page and the JSON, and refuses a name of ours in them. On a computer that has a `.wades/mobs.db` its row
also says `WARNING: the table is behind ...` (never a failure) when more than 20 denizens are behind, or when one that dealt us 100,000 damage has no row (v4.7.846; `stale`).

**Known gaps.** The rhythm, following and healing need raw records: one wade has one (2026-12-15). A denizen's number is what came through OUR armour and boons; a wade with other
boons moves it. "Whole room" is what the line says: we wade alone, so nobody else shows it. Under Mysterious the names are equal, and a blow can be under the wrong one (not handled).

## The rows

The list of rows and fields is in the header of `020`. The points that are not visible there:

- **One wade can be several pieces.** A pause, a restart of the client or a missed start line cuts it. The recorder does not
  try to join them: a wrong join there would be in the record for good. `wade_db.continues` joins: a piece goes on with
  the open wade when its first ripple is not below the last one (and is above 1, unless we paused on ripple 1).
  Without a start line only a WADE STATUS row with a lower number opens a new wade; any other row can only be late.
- **The end.** `died`: an end line within 120 s of a recorded death. `left`: an end line without one. `not seen`: the next
  wade began and we saw no end. `open`: the last wade, still going. A death that costs a life and not the wade is a row in
  `deaths`, and the wade goes on.
- **"mnemosyne left" with no end line is in doubt for 120 s** (`R.LEAVE_WAIT`), except after a pause. The basher can be wrong in the middle of a
  fight: on 2026-12-03 a SURVEY that we sent while stunned had no answer, the tower flag went off, and a manifested nightmare killed us
  45 s later. In that time hits and a death still go into the wade. If nothing comes, the ripple ends at the moment of the event.
- **A death is read at the slain line and written when it is real.** Trigger 007 can hold a death for the Wrath and
  Righteousness save (`S.deathHold`). GMCP comes before the text, so at the line the room can be empty already: the denizens and
  afflictions in the row are the snapshot of the last hit. The row has the last 30 s: hits with their lines, health, and
  each choice and refusal of the swarm ladder (`S._why`, also with `why off`), with the first and the last time of it.
- **A claim counts when the game confirms it** ("A fulgent eddy falls still."). The sent command alone is `ok: false`.
- **The weapon spec of a knight** (v4.7.684): `who.knight` in each `who` block ("Two Handed", "Sword and Shield", "Dual Cutting", "Dual Blunt", from charstats), and a `spec` row when it changes
  inside a ripple. `who.spec` is another thing: the gmcp word ("Champion"). In the database `ripples.spec`, `wades.spec` (two specs: "A + B", in their order) and `wades.spec_src`: `log`; `derived` for a wade of
  an older client, from the attacks that the basher sent (`SPEC_VERBS`: `slaughter`, `dsl`, `razeslash`, `doublewhirl`, `combination`); or null. `combination` is also what the basher
  sends when it does not know the spec, so it counts only in a ripple with kills. `python tools/wade_db.py migrate` adds the columns to an old database; a rebuild fills them.
  `s.knight` ends with the wade, so the next one cannot show a change that never was. The five Runewarden wades of 2026-12-07 to 12-09 are Two Handed (derived). The report splits a class "By weapon spec" when two are known.
- **The class of a ripple** (2026-12-24): `ripples.class`, the class that fought it, from the last `who` of that ripple. A wade can be paused as a Bard and go on as a
  Runewarden (OURS, 2026-12-19: ripples 1 to 14 and 15 to 19), and `wades.class` is only the last one. `wade_stats.class_at` gives it to each count of a class. Still by the class
  of the wade: two tables of `wade_report.py`, and all of `class_metrics.py`, `denizen_deaths.py`, `mob_db.py`, `supply_use.py`, `wade_faults.py` and `wade_death.py`.
- **The boon bands trial** (v4.7.644): a `band` row for each screen that the advisor judged (arm, the band RECOMMEND, today's RECOMMEND, `how`
  trial or setting). Like an offer, the first screen's row waits for the wade's first number. The wade's arm is its first row's
  (`wades.band_arm`, `band_how`); `band_screens` keeps one row a screen (the last, when a screen is judged twice); the pick is
  `offers.taken`. The report's "Boon bands trial" section compares the arms: [README.md](README.md), "The boon advisor's kind bands".
  `band_trial` counts the ripple of a WADE LEAVE as faced (a quit in ripple 1 is one end in one ripple), and an override
  only on a trial screen whose two tops differ, are both alive, and where no pick is the arm's own RECOMMEND.
- **The number of WADE STATUS moves on at the boon screen.** A reroll or a second pick after that has the next number and still belongs to the
  ripple that was beaten. `at` on a screen and on a claim is that ripple (0 at the start of a wade). With no tracker token nobody asks for
  the status there, so `GO!` counts up by itself and the next status corrects it.
- **Only a ripple that we stood in counts** (`apply_row`: a `rip` row, a death, a status after `GO!`). `wades.last_end` says what became of the last
  one: `lost`, `beaten`, or nothing (WADE LEAVE in the middle, an end that we did not see, a wade that goes on). Only `lost` is a failure.
- **Limbs.** `parry`: the parry line. `aim`: a hit with limb damage that we did not parry. `broke`: "Your left leg breaks with a loud crack.", which
  venoms and bites also cause. `through`: `aim` or `broke` on the limb that we were parrying at that moment.
- **Afflictions** (`aff`, since v4.7.572): `[landed, stopped, seconds]` for each. Landed: the game's own list (GMCP `Char.Afflictions`), so also what a
  DIAGNOSE finds. Stopped: "Your immunity shields you from haemophilia." (trigger 124). One line of that kind has no name in it ("...from that which would
  bring you harm."); it is `not named`. Seconds: how long we had it in this ripple. One that was there at `GO!` has seconds and did not land: a boon's
  own permanent affliction never counts as the tower's. A higher stack ("burning (1)" goes, "burning (2)" comes) is not a new one. `hid`: venoms with
  no name ("You are confused as to the effects of the venom."). A row without `hid` is from an older client, and is not in any rate.
- **Who hit us** is the one denizen that the line before `Health lost:` names (`ataxiaBasher_shieldHitWho`, the shield
  ledger's own reading). With none, the line itself is the source, with `~` before it and the digits masked: room
  hazards and affixes show up by name that way. When that line is our own text (the prompt, an echo), the database says `not named` (`OURS` in `wade_db.py`).
- **Between the boon screen and `GO!`** nothing is counted for a ripple.
- **STAT** is sent once in ten ripples, after `GO!`. It is the only command the recorder sends, and it costs no balance.
- **The fault rule.** Each entry runs in `pcall`, so a fault never reaches the fight. It costs the row that it hit and is said ("it goes on after a fault in ...");
  the fifth one in a session turns the recorder off (`R.MAX_FAULTS`), until a reimport or `wadelog on`. Until v4.7.579 the first one did, and the wade of
  2026-12-03 has no fight rows for the ripples 7 to 15. After a stop the old ripple number is forgotten: picks wait for the next WADE STATUS.
  Session state is `ataxiaTemp.wadeLog`; saved is only `ataxia.settings.wadelog = { on, seen, news }`.
- **A partial ripple** (a reimport in the middle) keeps its hits and kills, and is in no rate. One with no fight at all is a boon screen: only "beaten" counts.

## Revel in Slaughter

The captured line is `Slaughter drives impurity from your body.` (`kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt:91,103,842`).
It names no affliction. The adjacent text at `:86-106` and `:836-848` gives no named cure to pair with it.
`020_Wade_Log.lua` registers an exact whole-line trigger at load. Its existing exact `gmcp.Char.Afflictions.Remove` handler
is the sole owner of the ordered remove buffer, `ataxiaTemp.wadeLog.revelRemoves`. The trigger and event IDs are on the same
session state and are killed before replacement on reload. `004_Aff_gains_losses.lua:490-492` has only the latest stamp per
name, so it cannot preserve repeated removes or their order. Names use its `ataxia_stackAff(raw) or raw:lower()` rule.

Each new ripple has `revel = {lines = 0, cured = 0, none = 0, affs = {}}`. The `rip` JSONL row writes that field beside `aff`
and `out`. Each exact line adds to `lines`. It consumes the oldest unused remove in the preceding `REVEL_WINDOW` (0.25 s,
`020`, next to `revelRemove`), adding to `cured` and `affs[name]`. With no match it adds to `none` and waits in
`revelOpen`: a remove within the next 0.25 s pairs with it and moves the count from `none` to `cured`. So both orders pair. Separate lines stay separate
even in one packet. The buffer holds at most `REVEL_KEEP` (32) entries, an implementation limit. The recorder uses the normal
ripple gate, so nothing counts outside a run or between the boon screen and `GO!`. Pending pairs clear at ripple boundaries
and reload. An active ripple begun before this counter stays without `revel`.

**UNVERIFIED:** the window is a pairing allowance, not a game cooldown. `.claude/AGENTS.md` ("Do not depend on the order of
GMCP and text") saw GMCP first in one log and warns against depending on the order, so the code pairs both orders. A normal cure or a stack change in the window can be attributed to Revel. A late or missing remove
can leave a real cure unpaired. Whether the line comes when no affliction is present is also UNVERIFIED. `none` therefore
means **no paired cure**, not proof that no cure happened. Cures of afflictions already present at `GO!` need not have a landed
event in that ripple (`aff`, above), so the cure/landed ratio is a comparison of totals, not proof of which gains were cured.

**The proof lines (`wadelog revel on`, v4.7.658, live check 85).** A Mudlet log has no GMCP, so the pairing cannot be read
from it. With `wadelog revel on` the recorder writes one `[wade:debug]` line per counted remove and per Revel line, with
the client time in ms: `Revel 13:40:02.114 remove prone: no line waiting; kept 0.25 s for one`, `Revel 13:40:02.201 line:
paired with remove prone 0.087 s before`, `line: no remove in the last 0.25 s; waiting 0.25 s for one`, `remove asthma:
paired with the line 0.050 s before`. A remove that no line takes is a cure by something else (SSC, a sip, a stack change).
The flag is `ataxiaTemp.revelEcho`, so a restart turns it off; it changes no count. The first wade log with GMCP times
(2026-12-11 07:51, 71 ripples): 799 lines, 252 paired (32%); we held an affliction for at most 51% of the combat time, so the
rate is inside the bound and not yet shown to be a pairing fault.

`tools/wade_db.py` stores `ripples.revel_lines`, `revel_cured`, `revel_none` and `revel(wade, ripple, aff, n)`. Pieces of one
ripple add up. A ripple with any piece lacking the field stays unknown (nullable counters, no `revel` rows), so its full
landed total is not compared with a partial cure count. Old JSONL still imports. The normal rebuild writes the new schema;
`python -B tools/wade_db.py migrate --out <database-folder>` adds it to an existing DB without replacing rows. It can run again.
The report can also read an old DB without migrating it.

`wade_stats.revel_rates` uses the current season's complete, counted ripples in which the boon was held. Zero-count ripples
are included; missing and partial records are excluded. The same ripples supply cures and afflictions landed, excluding
immunity stops. `wade_report.revel_lines` shows cures per ripple held, cured versus landed, and kills with no paired cure.
It lists the most-cured afflictions with the share of those ripples containing a cure and the number of cures. The report
also gives totals per wade over the counted ripples. `insights.json` uses the existing `procs[class]["Revel in Slaughter"]`
text path, read by `020`'s `procLine` and `014`'s `offenceRows`. The offer row says `Revel in Slaughter: no data yet` when that
class has no number, even without an insights file or recorded attacks. These counts do not change the boon score.

Tests: `src_new/tests/test_wade_log.lua`, "Revel in Slaughter cure records" and its offer-screen case;
`C:/Python314/python.exe -B tools/run_lua_tests.py src_new/tests/test_wade_log.lua`.
Python: `C:/Python314/python.exe -B tools/test_wade_analysis.py Revel` (import, migration, report, old DB, season).
The live check is in `docs/live-checks.md`, "Revel in Slaughter", filed for vNEXT.

A better way to validate the window is the existing Fight Log: it writes text (`misc_scripts/026_Fight_Log.lua:140-143`)
and GMCP removes (`:215-221`) together. Cost: log space and a live capture to inspect. Undo: `fightlog off` (`:326-335`).
This needs no extra recorder or schema. The requested vNEXT live check tracks that capture.

## The old wades (before 2026-12-03)

The run history has each boon offered and claimed since July 2026. It is in two kinds of file.
`mnemosyne_history.lua` (007) holds the runs that are not archived yet, normally the current run.
`mnemosyne_archive_s<N>.jsonl` holds the closed runs of season N, one block for each run, and it only grows.
`wade_db.read_archive` and `combine_history` join them: a run with a complete archive block comes from the archive only.
`wade_db.history_wades` makes wades of the result, and the two sources do not overlap (`cut`).
Each wade has a season: the season of its run, or 2 when the run has no season. It is `wades.season`.
The boon statistics of the report cover the current season only, from 20 finished wades of it on (`wade_stats.analyse`, `season`; `MIN_SEASON_WADES`). The parries use the current season without that minimum.
`tools/boon_facts.py` lists where the code names a boon. What the old data cannot say: **why a wade ended, what killed us, times and stats.**

- **Class and race are inferred** from boons that only one class or race gets. The tracker's public list
  (`/boons/export`, read once, then kept in `.wades/boons_export.json`) says which classes each boon was offered to.
  `wades.class_src` is `log` or `boons`. 189 of the 193 wades got a class.
- **The ripple of a claim changed its meaning.** The screen after ripple n has the stamp n. Its claim has n in the oldest runs
  and n + 1 in later ones, because the number had moved on by then. `history_wades` finds out which of the two a run uses.
  In the database `offers.ripple` is the ripple that was beaten, and `boons.ripple` is the first ripple faced with the boon.
  The screen at the start and the screen after ripple 1 both have the stamp 1.
- Hours, kills and gold per class come from the experience database of the client (`Database_expdb.db`, rows with an empty
  area name). Its experience column is wrong for tower visits and is not used.

## Which class for the time we have (2026-12-20)

The maintainer, 2026-12-20: "We need to track those measurements and metrics and keep it in our database. [...] If I only
have time to do X. Do it with this class because it is the most benefiticul to your time constraints."

`tools/class_metrics.py` keeps one row per class and measure in the table `class_metrics` of `.wades/wades.db`, written
again at each `tools/wade_report.py` run (`run`, a try that never stops the report). The measures, all OURS:

| Measure | From |
|---|---|
| `wade_ripple_avg`, `_median`, `_best` | `wades.last_ripple`, one sample per wade |
| `ripple_minutes`, `deaths_per_10_ripples` | `ripples.sec` and `ripples.deaths`, only ripples with a time (Runewarden, Serpent, Bard, Magi on 2026-12-20) |
| `bash_xp_per_hour`, `bash_gold_per_hour`, `bash_kills_per_hour` | `visits` (bashing visits); `n` is tenths of an hour |

`python -B tools/class_metrics.py --minutes 60 [--goal depth|xp|gold]` prints the table and the pick. Depth: the ripples
the time reaches (minutes / minutes a ripple), capped at the class's median depth. XP and gold: the bashing rate times
the time. A class with fewer than 10 wades (and, for depth, 10 timed ripples), or under 1 h bashed, is listed but never
picked (`MIN_N`, a model choice). The depth pick shows deaths per 10 ripples in its reason but does not score them.

What it does not say: bashing rates mix areas and levels (a class bashed at a better area looks better), the bashing
class names keep their spec labels (`Run - S&B` apart from `Runewarden`), and most wades before Season 3 have no ripple
times. Test: `tools/test_class_metrics.py` (CI step `class-metrics-test`).

## The numbers, and what they do not say

- **Class.** The depth of a wade, corrected for the trend over time, and pulled toward the average as much as the class has
  few wades (empirical Bayes). The range is 80%. We did not choose a class by lot: a class that we played with better gear, or only
  on good days, looks better than it is.
- **Boons.** "Wades with boon X went deeper" is true of almost every boon, because deep wades hold more of them. So the unit
  is a ripple faced: did the wade end in it, with the boon against without it, at the same class and the same ripple. (The
  first version compared inside bands of five ripples. The last ripples of a band hold more boons and are more dangerous, so
  every boon looked worse than it is.) The spread of all boons says how much is chance, and each boon is pulled to "no effect" by
  that. A verdict needs 90%. Checked on made-up wades where the truth is known (`many` in the test file, 12 sets): a boon that
  triples the risk was found 12 times, a harmless boon that only deep wades can hold never got a verdict, and harmless boons
  got a false one in 14 of 240 cases. With 341 boons, some verdicts in the report are still chance.
- **Kinds of boon** (`KINDS`, by the boon's own text). One boon has few wades behind it, its kind has many. The number is the
  change of the risk for each boon of the kind that we hold. The table also has the last 50 wades alone: our code and our
  choices change, and an old effect can be gone.
- **A boon that only does something in one situation** needs a count of that situation. Example: Legacy of the Scrula (a parry covers all
  limbs). The maintainer, 2026-12-03: *"How many times do we actually parry a mob in a wade?"* The table "Parries and broken limbs" answers it from now on; with 10
  recorded ripples its counts are also the `parried:` line of that boon on the boon screen.
- **Afflictions** (`wade_stats.afflictions`, the table "which immunity is worth a pick"). An affliction came in a ripple when it landed or when an immunity
  stopped it, so to hold the boon does not hide the rate. The rate for the score is the higher one of two: all ripples, and the ripples past 30 (from ten
  of them on), because most wades end there. The maintainer, 2026-12-03, at a screen that recommended Hyperfixate and showed "24% MORE wades end"
  below it: *"How many times did we actually get delivered confusion or haemophilia? Maybe it was 2 percent out of all of our wades and we need
  to pick a better boon?"* The rate says nothing about how bad an affliction is: paralysis and shyness count the same.
- **The wall** is the span of four ripples in which the largest share of the wades that reach it ends.
- **Killers, waves, affixes, damage** come from the log only. The rules of the advice have minimum counts
  (`wade_report.advice`), and the page shows the counts.

**First reading, 2026-12-03, 193 wades** (a snapshot: run the report for today's numbers). Runewarden reaches about ripple 33
(28 wades, best 54), Blademaster 31 (39), Monk and Bard 30 (29 and 22), Magi 23 (10), Serpent 22 (23). Of 44 wades that reached
ripple 40, 29 ended before ripple 44; ripples 41 and 42 took the most (11 of 37, and 9 of 26). The old data does not say if
that is a death or WADE LEAVE.

**Legacy of the Scrula has no effect that we can see.** 1,083 ripples were faced with it and 64 wades ended there, where the same class and
ripple predict 64.4. At ripple 40 and above: 26 ends in 116 ripples, 25.3 predicted. In the window of one Magi wade (2026-12-03,
ripples 36 to 41) were about 320 hits: 6 had limb damage, and none was parried. The advisor (014) still ranks it as a rare defence boon (52 points since v4.7.638; 46 before, with the rare weight 6 instead of 12): one log
of one class is not enough to change a weight, and the new counter will say more.
**The maintainer's ruling, 2026-12-21:** "Parrying attacks should be weighted higher, as it reduces damage and afflictions. great defence boon".
Since v4.7.780 it earns `strongPick` (50) more: 102 as a rare Defence boon where we hold fewer of those. On that day the screen
showed `parried: 1% of hits (8238 hits, 88 ripples)`: that counts one parried limb, all wades together, with or without the boon.
Only a hit that is aimed at a limb can be parried ("aimed" in the report), so the boon's own effect is still not measured.

**THE MAINTAINER'S RULING (2026-12-17): this link is not the immunities' effect.** "As you get stronger the wades get stronger. Nothing
to do with immunities. Some is a defensive test, some are offensive dps checks (nightmares, thralls, priests spawning)". The proposal to move
immunities down a band (`docs/plans/season-3-improvements.md`, item 5) is REJECTED. Since then `wade_report.advice` shows a kind's link as a
NOTE, "Held "<kind>" boons and wade ends: a link, not the boons' effect", with its numbers and the sentence that it is confounded by our
progression; the per-boon lines (Take more often, Think twice about) carry the same sentence. The weekly strategy page still lists the kind
as a candidate: the PM records the ruling with `wade_report.py strategy declined "kind:immunity to an affliction:bad" <note>`.

**Boons that make us immune to one affliction go with worse wades (the link, as measured; see the ruling above):** 24% more wade ends for each one held (32 boons, z = 4.8).
It stays when only the same ripple is compared, inside each of 4, 8 and 16 periods of the data, in each of the six classes with
the most wades, and at the same total number of boons. In the last 50 wades it is 12%. All other kinds are neutral or slightly
good (constitution and health -16%, speed -14%, damage -8% for each one held; none of them is certain). The likely reason is
what we did not take: each immunity is a pick that was no health, damage or resistance. The advisor (014) already scores
them low (Statuesque 12 + 6 + 8 = 26 points, a 25% resistance 55), so no weight was changed for this.

**The first count of afflictions**, from the text of the main window (2026-12-03, 09:36 to 11:28, Magi, 15 ripples: 36 to 41 of one wade, 1 to 9 of the
next; the recorder did not count yet, so these numbers are not in the database). Confusion came in 2 of 15 ripples (12 landed, 8 stopped), haemophilia
in 4 (28 stopped). Others: paralysis 4, anorexia 3, asthma 3, stupidity 5 (33 landed, 40 stopped), sensitivity 3 (21 stopped), darkshade 2,
clumsiness 2 (26 stopped). Prone came in each ripple. Of 448 venoms with no name, 396 came in ripple 41 alone: the tower gives most of its
afflictions in a few deep waves.

**Afflictions grow faster than damage, and the elemental types come in spikes** (2026-12-03, 46 recorded ripples of two Magi wades; the
maintainer: "Do we receive more specific damage type or get more impacted by affliction over the course of a wade?"). Afflictions landed for each
ripple of wade 195: 29 at ripples 1 to 10, 29 at 11 to 20, 63 at 21 to 30, 97 at 31 to 43 (x3.3). Damage for each ripple, in health bars: 2.1, 6.6,
4.4, 5.5 (x2.7, and not steady). Physical is the steady base: 43% of all damage, and 40% to 44% from each start ripple on. The other types come
from one denizen kind at a time: at ripple 17 the firestorm elementals did 89% fire and the frost elementals 82% cold, at ripple 40 a ripple was 49%
psychic. In the hardest quarter of the ripples fire was 20% and cold 14%; in the mean ripple 7% to 8%. Two of the three recorded deaths were fire.
From ripple 21 on, psychic is 12% to 14%, poison 7% to 10%, and fire and cold 4% to 6% (13 to 23 ripples: not yet scored).

**The Corrupted boons** (+66% to one type, and a permanent affliction; texts in `010_Boon_Seed.lua`). Only three of their costs have an immunity
boon: guilt (Outlaw), nausea (Plaguewalker, Mhun only) and dehydration (Fluid Form). Itching, tenderskin, manaleech, indifference and fulmination (the affliction `fulminated`) have none.
SSC seems not to cure a permanent affliction ([class-cures.md](../../../kb/afflictions/class-cures.md), INFERRED), so the price is the effect:
itching takes balance at random, guilt makes FOCUS give a mental affliction, tenderskin makes each salve cost health and mana (the record of 2026-12-16), manaleech drains mana
([database.md](../../../kb/afflictions/database.md)). With the shares above, +66% fire is worth 33 points (not 66), psychic 17, cold 20, the others
16: without the immunity each Corrupted boon scores below zero, and Corrupted Mind with Outlaw held about 45. These counts come from 2 wades, so the
score uses them only from the third (v4.7.600). Not measured: how much balance
itching takes, how resistances add up, and what a permanent affliction costs in a wade (no recorded wade held a Corrupted boon; history: Corrupted
Flesh offered 155 times and taken 0, Corrupted Mind 160 and 9).

**Forgeweaver and full plate** (updated 2026-12-10). The maintainer: *"we will always switch to fullplate with this boon"*
(`<scratch>/fix_mix (scratch file, not kept):26`). Forgeweaver permits that armour and costs 10% magic resistance. Our captured full plate stops 51% of
physical cutting and blunt (WP ARMOUR, [armour.md](../../../kb/mechanics/armour.md)). `wade_stats.armour_swap` now returns a block
per class with recorded hits. The report, "Forgeweaver: full plate against what we wear", and `insights.json.armour/<class>`
carry those blocks. Advisor 014 uses the current class's block, independently of whether it has recorded outgoing attacks.

`ARMOUR_NOW` is per class. Serpent scale mail is captured (28% cutting, 25% blunt, WP ARMOUR of 2026-12-10, armour.md): its
block is one measured row, about 19% less damage over 30 ripples and 16% from ripple 21. Magi cloth is `None`, NOT CAPTURED:
each of its columns is an assumed resistance, not a reading. `NOW_RANGE` gives the range while a capture is missing. Magi keeps its Shield of Absorption; Serpent has no shield
on either side in this model; it does hold one (OURS, 2026-12-23, armour.md), which changes neither side against the other. Other classes have an unknown armour and an unchanged shield
assumption, labelled UNVERIFIED. No class borrows Magi's damage mix. The layers and magic-loss model remain assumptions in armour.md.

Magi, historical snapshot: 15 wades with recorded hits, 112 ripples on 2026-12-07. Change of the damage that we take:

| from ripple | ripples | physical share | magical share | cloth 0% | cloth 10% | cloth 20% | cloth 30% | cloth 40% |
|---|---|---|---|---|---|---|---|---|
| 1 | 112 | 48% | 3% | -24% | -21% | -18% | -14% | -9% |
| 21 | 50 | 43% | 3% | -22% (-2.0 bars a ripple) | -19% | -16% (-1.5) | -13% | -8% (-0.7) |
| 31 | 21 | 39% | 1% | -20% (-2.0 bars) | -18% | -15% | -11% | -7% |
| the ripples we died in | 4 | 20% | 2% | -10% (-2.2 bars) | -9% | -8% | -6% | -4% |

Serpent, OURS: wade 203 through ripple 17, 2026-12-10. Source: `../.wades/wades.db`, `hits`, normalised by this wade's max health
16,126; the bounded calculation is in `<scratch>/fix_mix_ripple17 (scratch log, not kept)`. Physical cutting is 38.2%, physical blunt 24.6%, magical 5.2%.
The database now extends past that cutoff; this table deliberately uses only the task's first 17 ripples.

| ripples | scale mail 0% | scale mail 10% | scale mail 20% | scale mail 30% | scale mail 40% | scale mail 51% |
|---|---|---|---|---|---|---|
| 17 | -31% | -28% | -24% | -18% | -11% | +1% |

The screen's example is `full plate: -24% damage taken if scale mail stops 20% (17 ripples)`, followed by the range and
NOT CAPTURED. The 20% column is a named scenario, not a default resistance. After a WP capture it shows the measured baseline
instead of the range. Serpent's paragon paste is described in armour.md; its absorption effect supplies no resistance percentage.

**Score rule, implemented in v4.7.838 (`M.forgeweaverCut`, `mnemosyne/014`; an armour that was not captured counts as one that stops 40% already):** value the net fraction of incoming damage prevented on this class's own mix,
`-change` from `armour_swap`, on the same score scale as other damage reduction. This includes the magic penalty once. A future
score that uses that net number must replace the separate Forgeweaver magic-loss charge, not charge it again. Until the baseline
armour and resistance stacking are captured, report the range rather than invent a single measured value. `M.forgeweaverSynergy`
stays as it was. Owed: each class's WP ARMOUR outside a wade, the target suit after the swap,
how the layers stack, and the existing magic resistance used to price the loss.

## Our hits

The maintainer, 2026-12-04: "It would be cool to understand the impact of stacking critical hit, chance, etc. We average X number of hits,
and this would make a Y increase in damage or critical hit or even this boon would clear the wades X percent faster." Then: "HOW many times
do we actually use this skill in a wade? Is it worth it?", "Expand out to all skills", and "How many times ... have these boons activated?
In how many attacks?" The path: `020` (`out` on a `rip` row) -> `wade_db.py` (tables `offence`, `picks`; `decisions.sent`) ->
`wade_stats.py` (`offence`, `crit_check`, `abilities`, `procs`) -> `insights.json` (`off`, `abil`, `procs`, `wade_report.hits_export`) ->
`020` (`R.offence`, `R.ability`, `R.procLine`) -> `014` (`M.offenceRows`). The crit tiers and the open crit question:
`kb/mechanics/critical-hits.md`.

**The recorder** (`020_Wade_Log.lua`, the header "OUR HITS" and the entries from `onDealt`; in the tower only, between `GO!` and the end of
the ripple):

- **An attack** is the damage rows (trigger 350, "Damage dealt: 41234 (physical blunt).") and a crit line (334) up to a cost line (trigger
  `curing_bals/014`, "Equilibrium used: 2.49s." / "Balance used: 1.0s."). Damage that the prompt (318) closes with no cost line is
  **passive**: burn ticks, pets, and every battlerage or boon strike, which costs no balance. A cost line with no damage before it (a
  miss, a heal, a move) is no attack. A crit line comes before its damage rows; an attack with several crits counts its highest tier.
- **The cost lines need CONFIG SEEBALANCES** (`aconfig seebalances on`; the package default is off, `.claude/projects/defense/README.md`).
  Without them every damage row reads as passive: a ripple with damage and no cost line writes no `out` (`finish`;
  `wade_stats.recorded` also drops an offence row with damage and 0 attacks), and the boon screen says `our hits: not recorded (aconfig
  seebalances on)` while no ripple is recorded and the setting is off. The game keeps its own setting: off here can be on there.
- **The pick** of an attack is stamped when the game RUNS the round's command, not when the round is sent (review of v4.7.610). `034` `closeF`
  calls `R.onRound(pick, sent)`: a round sent with equilibrium and balance up (`gmcp.Char.Vitals`) labels at once, because the game runs
  it at once; every round also waits in `s.rounds` (at most `R.MAX_ROUNDS`, 4) for the game's `[System]: Running queued <kind> command:
  <CMD>` (trigger `clean-up/001`, after `queue_Scan`, calls `R.onRan`), which labels it when CMD is the last command of its chain (the
  attack; the game prints one run line for each command of a chain, `kb/mechanics/balance-and-queueing.md`). The first round that matches
  wins and the rounds before it are done. Why: GMCP comes before the text of its packet, so a round that the vitals start is sent before
  the rows of the attack that is landing, and `queue addclearfull` runs it only at the next equilibrium: the first draft of v4.7.610 (never released) gave that attack the
  new round's pick. A label older than `R.PICK_TTL` (5 s) is dropped, and `newRip` clears it. With the decision log off (`why off`) no
  round comes: every attack is `other`.
- **A proc** is one call of `R.onProc("<boon>")` from the boon's own trigger (`R.BOON_LINES`, kind `proc`; `R.PROC_LINES` is its derived view), and **counts once an attack**
  (review of v4.7.610; its first draft counted each line: Sharp Mind printed 3 in one stormhammer, the cleave line came 43 times in 42 attacks). The line is
  held in the open block and counts when a cost line closes the block as an attack, or at once when it comes after that cost line and
  before the prompt. A proc in a passive block (the culling blade, a battlerage strike) is not counted. For kind `proc`, the counter is the number of attacks
  in which the boon fired, at most `atk`. The kill/cure/ripple kinds below count individual lines. Baron's Bro's line wraps into two rows, a pattern each: one block, one proc.
- **Fae-Lapse** (`highlighting/078`): "<denizen> blinks his|her|its eyes as he|she|it forgets what he|she|it was doing." (9 rows
  in `kb/raw/live/2026-12-07_fae_lapse_oracle_lines.txt`; "5% to give the denizen we attack amnesia, once in 5 s"; Season 3 raises it to 10% (classleads 179 (2026-12-19), BASE)). An on-attack proc, so it
  counts in `out.procs` over our attacks like the others. UNVERIFIED: that no other denizen line prints "forgets what he was doing".
  Known limit (review of v4.7.626, PLAUSIBLE, not captured): the pattern matches the line for any denizen, so a
  groupmate's Fae-Lapse proc that arrives inside our attack block counts as ours (at most 1 per attack). The count is an
  upper bound in a group.
- **Oracle** (`highlighting/079`, `R.onForesight`, `R.DODGE_LINES`): "Foresight alerts you to an imminent assault, and by the moon's will,
  the attack no longer is." ("3% for an attack against us to fully miss"). It is NOT an on-attack proc: its base is the attacks that came at
  us. The rip row has `dodge` (always, 0 too; the database column `ripples.dodge` is null for an older client's ripple, and
  `wade_stats.dodges` leaves such a ripple out). The base is `dodge` plus the ripple's landed hits (the sum of its `hits` rows: every
  "Health lost:" line with damage, a burn tick too), so the rate is a floor of the true share. The screen row (014 `procRow` through
  `R.procLine`, the `procs` key of `insights.json`) reads `Oracle: dodged 4 of 212 hits and dodges (1.9%, 12 ripples)`.
- **Flow State / Serpent's Grace** (`highlighting/082`, `R.onForesight`, `R.DODGE_LINES`, name with "/"): "You effortlessly evade the efforts of
  <denizen>." (the Bard acrobatics and the weaving 10% dodge; `kb/raw/live/2026-12-17_flow-state-dodge.txt`). Counted as `dodge` like Oracle's
  line; `wade_stats.dodges` gives it to the one of the two that the ripple held (the maintainer holds Flow State), and only from client 4.7.730 on, the first with the
  trigger (`SHARED_DODGE_SINCE`, 2026-12-24: an older wade read "dodged 0 of 1213"). UNVERIFIED: that no other
  source prints this line.
- **Sohtanate's Suffering** (`R.FOCUS_BOONS`; the maintainer, 2026-12-07: "How many times have we focused overall and cured two
  afflictions? Whats the usuage of this boon? Does that impact the weight, I think it should"; "How many times regardless of the
  negatives did that boons conditional(s) trigger"). Two lines, both captured (`kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt:103-105`
  and `:197-199`, a wade that held the boon): "You focus your mind intently on curing your mental maladies." is one FOCUS (the existing
  trigger `balances/009` calls `R.onFocus`; no second trigger has this pattern), and "Your intense focus lifts another malady from your
  mind." comes with EVERY FOCUS while the boon is held (`highlighting/080`, `R.onFocusExtra`): 100 of 100 in the raw record of 2026-12-21, with a
  second mental cure in 34 (corrected 2026-12-22; until then this page called it the extra cure). The rip row has `focus` and `focusx` (always, 0 too; the
  database columns `ripples.focus` and `ripples.focusx` are null for an older client's ripple, and `wade_stats.focus_rates` leaves it
  out). Screen row: `Sohtanate's Suffering: we FOCUS 2.7 times a ripple (304 in 112 ripples); held 1 ripple, 2 FOCUS in it`. **It scores** (014, `W.focusCure` = 8 for each extra cure a ripple, `W.focusStupidity` = 15
  at a stupidity share of `immunityShare`): the gain is the FOCUS rate times 8; the cost "stupidity" is not the flat charge of a
  permanent affliction but 15 times how often stupidity comes (`ataxiaWades.affRate`, the immunity rule, 0.25 to 1.5 times), both from
  30 recorded ripples of 3 wades (`R.focusRate`, the `focus` key of `insights.json`). The gain counts only the FOCUS that got the
  extra cure: the boon cures one more only when a second mental affliction is there. The share is a fixed `W.focusShareGuess` = 0.34
  (OURS, 34 of 100 FOCUS, one Runewarden wade), and the reason says "one wade". Never `focusx / focus`: that is always 100%. A boon already held (an echo) gets no gain. Without the data the score is as for any boon with a cost.
  **The limit:** the count is on the FOCUS line, not on its outcome; the variants (Scrambledbrains, Fulminated) are UNVERIFIED.
  Also UNVERIFIED: the size of both weights, and what "muddled further" does to stupidity.
- **Legacy, Necrotic Aura and the cleave see only the basher's attacks**: their triggers (`denizen_attacks_misc_lines/021`, `024`, `026`)
  sit in the folder "Denizen Attacks / Misc Lines", which is on only while the basher is (`genrunning/003`). An attack made with the
  basher off counts in `nb`, and `wade_stats.procs` takes their base as `atk - nb` (`FOLDER_GATED`).
- **Evocation of Water and Air count nothing** (`R.PROC_UNCAPTURED`, v4.7.610): their triggers (`magi_offense_tracking/029`, `035`) match a
  wording INFERRED from Fire and Earth, and still paint it and stamp the basher's 30 s clock. A count from a guessed line is no data; the
  screen and the report say `no count (its proc line is not captured)`. A filed capture removes the boon from `R.PROC_UNCAPTURED` and enables its `R.BOON_LINES` row.
- **`lines`**: the first crit line of each tier in a client session, as the game wrote it. Our logs have none: 334 deletes the line while
  the basher runs. Read the `lines` column to capture "shattering" and "plane".
- **Cost**: each damage row and each prompt does a few table reads; the prompt does one read when no block is open. Every entry runs in
  `pcall` (the fault rule above).
- **Trigger 350 read no two-word type before 2026-12-04** (`\((\w+)\)`): "physical blunt" and "physical cutting", 70 of the 626 dealt rows in
  kb/raw, our quake among them, never reached `bashStats`, the DPS or this recorder. Now `\(([^)]+)\)`, as 351 reads its types.

**The data contract** (`out`, keys as `enc` sorts them): `atk`, `eq`, `bal` (attacks, and those that a cost line of equilibrium / balance
ended); `dmg` {type: damage of the attacks}; `crit`, `cdmg`, `pdmg` (crit attacks, their damage, the damage of the others); `tier`
{"2".."128": crit attacks by highest tier; "?": a tier word that we do not know}; `pas` {type: passive damage}; `tv` (2: the client knows the 128x tier and `?`; absent before v4.7.682); `pcrit` (crit lines in passive blocks); `sec` (fight seconds,
the growth of `bashStats.combatTime`); `pk` {pick: [attacks, damage, crits]}, at most `R.MAX_PICKS` (24) names; `lines` {tier: line};
`procs` {boon: attacks in which it fired}; `nb` (attacks made with the basher off; only when there is one). A ripple that an older
version began has no `out` after a reload.

**The database** (`wade_db.py`): `offence` (one row per wade and ripple: the numbers above, `t2`..`t128`, `tq` (tier not known; both null from a client without `tv`), `passive`, `fight`, and JSON in
`types`, `ptypes`, `lines`, `procs`, and `nb`; several rows of one ripple, cut by a reimport, add up) and `picks` (wade, ripple, pick, atk,
dmg, crit).
The database is rebuilt from its sources on each run, so a new table needs no migration.

**The analysis** (`wade_stats.py`; a ripple counts when it has seconds, is not partial, and has an `out` that is not damage with 0
attacks). `speed` takes the damage dealt a fight second only from ripples with an `out` (`dps_n` of them; the report's column says it):
before v4.7.610 trigger 350 read no two-word damage type, so an older ripple's `dout` is short. The figure is BASE damage since v4.7.830 (`wade_stats.base_dealt`): exact from the row's `dbase`,
else an estimate from the crit tiers, marked `~`. Against our raw records the estimate gave 0.90 of the true sum (86 ripples, Runewarden).

- `offence`: per class and start ripple (1, 11, 21, 31): attacks a ripple, kills a ripple (table `kills`), attacks a kill, `p` = crit attacks /
  attacks, the tier counts, `unknown` (no known tier: `?`, and the "2x" of a client before v4.7.682 (`t128` null) under Worldreaver), `m` = the mean multiplier of the known ones (`TIER_MULT`: HELP 13.8), `ratio` = mean crit attack / mean plain
  attack (a check of `m`, report only), `a` = the attacks' share of the damage that we dealt, `eq` = the share of attacks that equilibrium
  ended, `f` = fight seconds / ripple seconds, `share` per resistance type of our dealt damage.
- `crit_check`: the crit rate without and with crit-chance points held, and what +points and xfactor predict. In the report from 30 ripples
  on each side (`CRIT_CHECK_LEAST`).
- `ability_map` / `abilities`: a boon's skill comes from the round's own skip reason ("gust: no Evocation of Air boon"; a reason with a
  parenthesis names no boon: "no heal (no Hot Springs boon)"), or, for "Your <skill> deals N% increased damage", from a pick of that name or
  a command word that only one pick sends. Per pick: uses a ripple and a minute (a use is one D record; its R repeats are rounds that
  decided the same again while the queued command waited, not new uses), share of rounds, attacks recorded, share of our damage, damage an
  attack; per boon the same over the ripples where we held it. First numbers (2026-12-04, a database built from the profile; 59 Magi
  ripples with decision rows): QUAKE 4.3 uses a ripple while Evocation of Earth was held (44 ripples), 1.0 a minute; FLOOD 3.8 (Evocation of
  Water, 20 ripples), 0.8 a minute; ELEMENTAL SURGE and SUMMON ASHBEAST 22.2 (Aspect of Kkractle, 5 ripples); BLOODBOIL 8.8 (Hot Springs, 15
  ripples); Evocation of Air, Evocation of Fire, Master of Four and Winter's Heart were never held. Counting the R repeats as uses gave QUAKE
  5.3 and SURGE 60.0: a repeat is not a use. The one Magi boon of that kind in the library, Boon of the Lord Dragon
  (firelash +100%), names a skill that our basher never picks or sends (2026-12-04, all decision logs), so it gets no skill row; others
  name Psion shatter, Depthswalker degenerate and deteriorate, Jester bop, Alchemist wrack and the dragon's blast.
- `procs`: per class and proc boon, over the ripples where we held it: procs, attacks, crit attacks, procs per 100 attacks (per 100 crits
  when only a crit fires it: "When you critically strike"), procs a minute, and the chance and cooldown that its text states. A "/" line
  goes to the boon that we held. `counted` is False for a proc boon with no trigger (`PROC_COUNTED`, which a test keeps equal to
  `R.PROC_LINES`) and for one whose line is inferred (`PROC_UNCAPTURED` = `R.PROC_UNCAPTURED`), also when an older record names it.
  The base of Legacy, Necrotic Aura and the cleave is `atk - nb` (`FOLDER_GATED`, above).
- `focus_rates`: per class the FOCUS cures a ripple, and for each `FOCUS_COUNTED` boon (= `R.FOCUS_BOONS`, a test keeps them equal) the
  ripples that held it, their FOCUS (no count of extra cures: `focusx` comes with every FOCUS).
- `shield_rates`: per class the ripples with a decision row, the wades, and the ripples with a shield pick (`SHIELD_PICKS`: basher
  shield and bloodshield, danger last stand and shield-safe stand), and the rate. The Maran card has no decision row, so it is not
  counted. Export key `shields` (`n`, `w`, `u`, `rate`), read by `R.shieldRate`. It scores a boon that takes shields away
  (014, `W.shieldsLostBase` 20 + rate x `W.shieldsLostPerShare` 200, at most 90; under 20 ripples or 3 wades of the class the guess 50 =
  Magi and Runewarden together, 17 of 116 ripples (15%), 4 wades, 2026-12-08; not charged for an echo of a boon we hold). The rate
  leaves out the cells where the basher refuses a shield by design (Reckless Rage held, Bravado, Rimewrought) and a wade whose recorded
  ripples have a gap (`join_decisions` folds the decisions of an unrecorded ripple into the latest recorded one). UNVERIFIED size. Why: the advisor recommended Reckless Rage at ripple 4 of wade
  198 for its +10% damage and charged nothing for the shields; the wade died at ripple 40 (2026-12-07).
- `dodges`: per class and dodge boon (`DODGE_COUNTED` = `R.DODGE_LINES`, a test keeps them equal): dodges, landed hits, attacks against us, rate.
- **The export** (`wade_report.hits_export`, `insights.json`) always has `off` (empty when nothing is recorded: the screen then tells "none
  recorded" from "an analysis older than our hits") and **no JSON null anywhere** (`no_null`): Mudlet's yajl reads a null as a userdata,
  which is TRUE in Lua, and the first draft of v4.7.610 (never released) read a missing `boost` as one (014 reads `tonumber(ab.boost)`).

**The screen** (`014`, `M.offenceRows`, under an option; nothing when `insights.json` has no `off`; the class is the wade log's own key,
`M.offenceClass`: 002 `M._charInfo`, so an Elemental Lord's "Earth Lord" reads the rows of "Earth"). One short line a fact, as the
other lines of the boon screen (above, "What comes back into the game"): the attacks a kill always, then each measured number that the
boon's effect acts on, then what the boon does, with its assumptions in the brackets. The ability and proc lines are built in
`wade_report.ability_line` / `proc_line`; the report keeps the long `ability_text` / `proc_text` (a minute, the chance that the text
states). The dps has one decimal below 10%; a gain from one boost to one type or skill says how it comes ("15% of 8%"). Lady Luck's
Legacy, Fulcrum's Legacy, Boon of the Lord Dragon and Arcane Mastery on the test file of 45 Magi ripples, then the other forms:

    attacks a kill: 3.2 (45 ripples)
    crits: 42% of our attacks (45 ripples)
    with it: ripples 2% faster (+4.1% dps, if it adds 3 points)
    equilibrium: 95% of our attacks (45 ripples)
    with it: ripples 6% faster (+13% dps, if the rate is x1.20)
    FIRELASH: 4.2 uses a ripple while held (45)
    FIRELASH: 12% of our damage (45 ripples)
    with it: ripples 5% faster (+12% dps: 100% of 12%)
    magical: 8% of our damage (45 ripples)
    with it: ripples 1% faster (+1.2% dps: 15% of 8%)
    Legacy: 9.5% of our attacks (42)
    Baron's Bro: 0.0% of our crits (3)
    our hits: 6 ripples recorded (10 needed)
    with it: +19% dps (+25% damage, -5% speed, if the rate is x0.95; from the text)
    with it: +6.0% dps (+3% crit chance, if it adds 3 points; Magi crits: 42% at x13.0, 45 ripples)
    our hits: not recorded (aconfig seebalances on)
    GUST: no count yet (never held in 55 ripples)
    Baron's Bro: no count yet (never held in a recorded ripple)
    Haskor's Bravado: no count (its proc line is not captured)
    Evocation of Water: no count (its proc line is not captured)
    while you possess the chrono blur defence: no number (it depends on that)

The model, from the row of the deepest start ripple at or below ours with 10 ripples (`OFFENCE_LEAST`, a local of 014): crit chance +c is **ASSUMED to add
c points**: dD = a (p' - p)(M - 1) / (1 + p(M - 1)), p' = p + c/100 at most 1; p already holds the crit boons that we have, so each further
one gains less. Crit damage +y% is ASSUMED to multiply a crit hit: dD = a p M y / (1 + p(M - 1)). Damage +x% counts only when it holds
always: dD = x/100; one type: x/100 x our share of it; one skill: x/100 x that skill's share. Speed +x% is ASSUMED to be a rate of x
(1 + x/100) for the resource that our attacks wait on: dS = a r x/100, r the share of attacks that it ends. A condition gives no number.
dR = (1 + dD)(1 + dS) - 1; fights are shorter by s = 1 - 1/(1 + dR), a ripple by f s (the `with it:` line), and a kill takes K/(1 + dD)
attacks (in `M.offenceGain`, `apk`; no longer on the screen). A slower speed ("recover 5% slower", Slow And Steady) is x = -5, a
rate of x0.95 (v4.7.621; before, the boon's speed half was not read). **With fewer than 10 ripples of the class we play** (the
maintainer, 2026-12-07: "calculate how much they increases our DPS", on a Runewarden screen with none), `textGain` (014) still gives
the `with it:` dps, from the text: all damage as attacks (a = 1), a speed only when it names both resources, no type or skill share
(those are the class's own), and a crit with the p and M of the class that has the most ripples recorded in all (a tie: the first class name), named on the row (crits come
with our level and gear more than with the class; an ASSUMPTION). No such class: a crit gives no number. **The score does not change** (test "the score never moves"): a score needs one
scale for health saved and time saved, and these numbers are its first half.

**One exception: a boost to one damage type moves the score** (the masteries; the maintainer, 2026-12-04: "these should state that and be
prioritized based on the class we currently are and the damage we do"). `M.typeDamageGain` (014) is the one rule: dD = x/100 x our share
of that type in the damage that we deal, from the row of the class that we play now (`M.offenceClass`) with 10 recorded ripples (`M.dealtShares`).
The screen shows dD on the `with it:` row and `M.scoreBoon` scores it as always-on damage of that size (`damagePerPct`, 0.8 a point:
+15% of 8% = 1.2 points). With fewer ripples of the class the old flat `damageTypePerPct` (0.3 a point: 15% = 4.5) stays, and the screen
says `our hits: N ripples recorded (10 needed)`. A class that deals none of the type keeps only the resistance half. The mastery family and
which boon word is which dealt type: `kb/mechanics/mnemosyne-boons.md`, "The masteries".

**After an attack switch (2026-12-10):** `ATTACK_SWITCHES` in 014 and `wade_stats` maps boon names to class, attack and damage type.
Toxicologist selects poison BITE. Serpent's Maw selects unblockable BITE, even with Toxicologist also held. These are separate
groups; the full measured mix of each group supplies every type boost, not just poison. The basher's proof is
`002_Class_Bashing.lua`, the v4.7.381 branch; `.claude/classes/serpent.md`, `venom_boons`, gives our measured change.
Warmarch also has a row: the Bard branch changes FLICK NOMOS to FLICK PAEAN and names psychic damage. Recorded mixes include
the other attacks in those ripples, including the Bard's punctuate overrides; they do not assume every hit uses the named attack.

020 snapshots the class and held boons when a ripple starts. Its completed `out.dmg` and `out.pas` stay in
`ataxiaTemp.wadeLog.mixRows` for this run, including across a pause, and clear on a fresh start or confirmed end. Partial rows and
damage without recorded attacks supply no mix. 014 uses matching live rows first, otherwise historical `off/<class>/<band>/mix`.
The historical groups come from the held-boon cells and `offence.types + ptypes`; they sum damage before taking shares. Live and
historical counts are not added, since the report may already contain this run. A resumed ripple counts once in the live group.

The score and screen both use `M.dealtShares`, including a switch boon being scored. Matching switch rows need no ten-ripple
wait; their actual count is shown: `poison: 5% of our damage (14 ripples); with BITE 92% (2 ripples)` is the task's example.
With no matching rows, `no bite ripples yet` replaces the gain and the type boost earns no estimated damage points. There is no
assumed BITE percentage. Without a known switch the existing class-wide rule and its minimum remain.

**What it does not say.** `a` is low for a class whose battlerage or boon strikes hit hard: on 2026-12-04 the culling blade was all of our
unblockable damage, 448,452 of 1,642,115 in rows A and C of `kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt` (42 attacks, all by
equilibrium; 25 passive blocks by a separate count, 24 by the coordinator's). Legacy fires "in the wake of your strike", also of the
culling blade: 2 of its 4 lines in that log came with it, and from v4.7.610 those are not counted (the cleave: 29 attacks of 42, from 43
lines). A pick that the round chose but the game refused keeps its label until the next round runs, or `R.PICK_TTL`. Proc boons with no
counted line: Antidexterous, Fae-Lapse, Child of Chaos, Haskor's Bravado, Might of Minia, Singed Flesh,
Siren's Song, Temporal Anomaly, Celestial, Blade of Celestia, Echoing Hydra, the kill procs (Abundance, Paean, Crystal Blue Protection,
Timeless Speed), the dragon blast procs, Organ Piercer, Disembowel, Pustules, Motley Bop, Scar of Creation, The Justice That Is; and
Dulkurio-ma, whose line is captured ("Memories of the hero Matic Ridley flood your thoughts, ...", the bravado log) and has no trigger;
and Evocation of Water and Air, whose lines are INFERRED (above).

## What the system decided: the decision log in the database

`wade_db.py` reads every `<profile>/decisions/*.log` (copied to `.wades/decisions/`, like the journal) and joins each row to the wade whose
time holds it: from the wade's first row to its last row + `TAIL` (30 s, for the death's last rows). Inside the wade a row goes to the ripple with
the latest start <= t (the first ripple when none has started). A row in no wade is dropped; `meta` keeps `decision_rows`/`decision_joined` and
`echo_rows`/`echo_joined`. The parser is `decision_import.parse` (D, R, E, e and # rows; `seq` has them in file order).

- **The clock.** The date is the day in the header (`started`, local time, as `getEpoch()` is on this machine). A row more than 12 hours before
  the row before it is on the next day. A small step back is not: an R row is written after the row that follows its run, so the times are
  not strictly in order (a strict "earlier = next day" put 33,000 rows in the wrong months). Part files go on from one another.
- **`decisions`** (wade, ripple, t, sys, kind, what, why, n, sec, sent): one row per D record. `sent` (2026-12-04): what the round sent,
  digits masked, at most `SENT_CUT` (200) characters; [Our hits](#our-hits) finds a skill by the command word in it. `kind` is `pick`, `hold`, or `none`. `what` is the text before the first
  ": " outside brackets (`afflicted: webbed (no action is possible)` -> `afflicted` / `webbed (...)`; `no target here (manual mode: staying)` has no
  split); swarm holds are one sentence and stay in `what`. `n` is the rounds in all (R `x14` is 14, not 15); `sec` is the span of that R row, 0 without one.
- **`skips`** (wade, ripple, sys, name, why, n): the skip fields summed, `why` with digits masked, `n` counts R repeats.
- **`echoes`** (wade, ripple, t, text, n, sec): one row per E row, with its `e` run. Empty until a client of the release that writes E rows has run.
- **`wade_stats.decisions`** (`analyse()["decisions"]`): `held` (system, what, why masked: rounds, sec, per band of `DMG_FROM`), `aff_cost` (rounds and seconds
  held by `afflicted`, rounds that the danger hold waited on it, times landed in the same wades from `affs`, rounds per landing; stun, impaled and
  transfixation are not in `affs`, so they have no landing count), `key` (per wade, the swarm and basher picks of `KEY_PICKS`), `silent` (skips whose reason starts "not taken": the
  gaps in our callouts), `echoes` (counts by prefix and the 20 top texts). Seconds are only the repeat runs, so they undercount.
- **The report section** "What the system decided, and what held us" (`wade_report.decision_section`) shows every row and says how many records and wades
  it comes from. Without decision rows in a wade it says so.
- First numbers (2026-12-03 and -04, 2 recorded wades): the biggest holds were "no target here (manual mode)", "swarm hold: a pull chain is queued",
  and "DYING FAST but an emergency started 0.0 s ago"; webbed held 958 rounds (102 s) for 46 landings.

## The flag files (`levi flag`, v4.7.671)

The maintainer types `levi flag <note>` (`misc_scripts/050_Flag.lua`, alias `207_Flag.lua`) when something goes wrong, instead of
pasting logs. It writes ONE file, `<profile>/wades/flags/<YYYY-MM-DD_HHMMSS>.txt` (a second flag in the same second gets
`_2`, `_3`), and the 15-minute task reads it. It only reads the client: nothing goes to the game, and a failed write echoes
`FAILED` (it never raises). Format v1, ASCII, `\n` line ends, in this order:

```
LEVI FLAG v1
time: 2026-12-14T11:52:03          local ISO
epoch: 1796000000                  getEpoch(), whole seconds
version: 4.7.999                   ataxiaVersion
note: the lock broke               one line, control characters turned into spaces, non-ASCII -> ?; "no note" when empty
room: 1234 A dark hall             gmcp.Room.Info num and name ("? ?" when absent)
vitals: 3000/4000 2500/3500        hp/maxhp mp/maxmp
mnem: ripple=14 inTower=true explore=on paused=false
class: Magi
affs: asthma,burning,slickness     ataxia.afflictions, sorted; "none" when empty
decisions: C:/.../decisions/<file>.log   ataxiaWhy.state().path; empty when no file yet
--- last 200 lines ---
<the last 200 lines of the main console, one per row: control characters (also \r) removed, non-ASCII -> ?, spaces kept>
```

A reader splits at the first `--- last 200 lines ---`: above it are `key: value` rows (split at the first `: `), below it the console.
`mnem` reads `ataxia.mnemosyne.run.ripple`, `ataxiaBasher.inMnemosyne`, `ataxia.mnemosyne.explore.on` and `ataxia.mnemosyne.run.paused`.
Tests: `src_new/tests/test_flag.lua`. The live check is row "levi flag" of `docs/live-checks.md`.

## Data from other players (`levi share`, v4.7.833)

`misc_scripts/061_Share_Data.lua`, alias `218_Share_Data.lua`. The maintainer, 2026-12-23: "make an option for the players who use our system to send us
logs and data if they want to". **Nothing is sent by the package.** The command writes one file, `<profile>/levi-share/levi-wades.txt` (written over), and
shows three links: the file, its folder, and a new issue in the public repository, where the player drags the file in.

- **What goes is a list** (`KINDS`, `WHO`): a new field of the wade log stays out until it is named there. Out: the character's name, gold, room names, the
  game's lines, the free text of our reasons, the names of the death files. A source that our denizen table does not know goes only as a name of two to six words in small letters that the records themselves hold as a denizen, a kill or a boss (`D.denizens`, 2026-12-24: small letters alone also fit another player's full name with a title; the rule costs 3 of 8,360 entries of our own 21 files). A denizen's name with a capital vouches for nothing unless our table knows it or it is the boss ("an effigy of <player>"; 0 of 18,668 names lost). Every other one becomes `?`
  (one word, a possessive, a capital, or `~` and the start of a game line: 020 `onHit`); so does a claim that names no boon we know; the character's own name becomes `me`.
- **The question (v4.7.841).** 020 `onEnd` gives the last ripple to `D.onWadeEnd`. From ripple 5 on, 15 s later and not inside the next wade, LEVI asks: Yes, No, Show me the file.
  Three times at most; a no is final until `levi share on`; after a yes each such wade ends with one link that writes the file (not by itself: the write holds Mudlet for 1 to 3 s, and a fight can have begun). The maintainer is never asked. Saved in `ataxia.settings.share`.
- **The random number (v4.7.843).** The file's first line has `id`: 12 hex digits, made once from the clock, a table's address and `math.random`, kept in
  `ataxia.settings.share.id`, forgotten by `levi share off`, and named in the question. It ties two files of one player that share no row (more than 3 MB recorded between them).
  It is no proof: the page is public, so anyone can copy it, as they can copy the rows. No settings loaded = no number.
- **Size:** the newest records up to 3 MB (`D.MAX_BYTES`). 2.7 MB of ours took 3.4 s under lupa.
- **Read such a file:** `tools/player_import.py add FILE...` checks it and keeps its new rows in `%LOCALAPPDATA%/LEVI/players/<random id>/wades/`, apart from our
  database; `report` prints each sender's classes, wades, deepest ripple and deaths. For the full database of one sender: `tools/wade_db.py --profile
  <that sender's folder> --out <other folder> --offline`. It is data from ANOTHER PLAYER: their artefacts are not known. Tests: `tools/test_player_import.py`.
- Tests: `src_new/tests/test_share_data_2026_12_23.lua`. Live check 867.

## The numbers for every other player (`levi-stats.json`, 2026-12-23)

`insights.json` needs Python and this repository, so until this step only the maintainer's client had measured numbers. The plan:
`docs/plans/player-data-pipeline.md`, step 1 (built whole since v4.7.843).

- **Made by** `python -B tools/player_stats.py` (the newest `<profile>/wades/insights.json`, or `--from`): `data/levi-stats.json`,
  `format` 1, `made`, `wades`, `ripples` (the recorded ripples of the damage rows from ripple 1) and the keys of `ALLOWED`: `affn affw affs
  dmg off boon_usage procs focus shields resources stat_pools abil`. A new key of `insights.json` stays out until it is named there.
  Never `top`, `news`, `head`, `waves`, `armour`; also not `boons` and `bstat`, so the wade-end lines, the survival score and the band
  trial stay with the player's own analysis. A personal text inside an allowed key stops the run. **Run it and commit the file to publish
  newer numbers**; CI checks the file (`--check`), not its age.
- **Gets to the player** in the package: `tools/convert_to_muddler.py` copies it to `src/resources`, Mudlet unpacks it to
  `<profile>/Book_of_Leviticus/levi-stats.json`.
- **Read** by `R.insights()` (020): the player's own `insights.json` when it parses to a table with content, else `R.teamStats()`, the newer of the packaged and the downloaded file.
  Nothing is merged. A packaged file that does not parse, has another `format` or is 2 MB or more is ignored, with one decision row.
  `R.insightsSource()` is `"own"`, `"shipped"` or nil.
- **Newer than the package (v4.7.843):** `misc_scripts/062_Fresh_Numbers.lua` (`ataxiaStats`). A minute after a start of Mudlet, at most once in 24 h (`ataxia.settings.stats.at`; a failed read does not count), and the first time after a notice and one more minute (`.told`), it reads
  `data/levi-stats.json` from the public repository into `<profile>/wades/levi-stats.part`. `R.readStats` checks it (under 2 MB, JSON, `format` 1, `made` a date); newer than what is in use = it becomes
  `<profile>/wades/levi-stats.json`, else it is deleted. `R.teamStats()` gives the newer of the two files, so a newer package goes first again. Not for a player with an own analysis, so never in the
  maintainer's profile. A plain read of a public address: nothing about the player is in it; GitHub sees the internet address. The old file steps aside as `.old` during the swap and comes back when the swap fails. **A correction needs a new date:** a file of the same `made` is not taken. `levi stats [on|off|now]`; off keeps the file that is here. **To publish newer numbers:** `tools/player_stats.py`, commit, `tools/publish_public.py`.
- **On the screen:** with `"shipped"` and a measured number on the boon screen, one grey line: `numbers: 215 wades of the LEVI team`.
  `wadelog` says it too. The older rows keep their words ("our damage", "we FOCUS"): there they mean the team.
- Tests: `src_new/tests/test_shipped_stats_2026_12_23.lua`, `tools/test_player_stats.py`.

## The review by Claude

`claude -p --restricted --strict-mcp-config --tools Read,Grep,Glob --permission-prompts none` (`wade_death.ask`), in the main checkout, with a
budget and a time limit (the constants at the top of `wade_death.py`). It can read the repository, the raw rows and the
decision log, and the explanation of each death. It has no shell, no web and no MCP, and it writes nothing: the tool stores its text. The
prompt names the captured game text as data. It gets the last review too, and says whether the numbers moved. Its two `TOP:`
lines go into the game's advice with `review:` before them. A change of our code stays a decision of the maintainer and a
normal session.

**A finding of the review is a hypothesis.** The first one (2026-12-03, 44 seconds) found the immunity pattern above in the
numbers, which the tool did not test as a group at that time. The same finding said that the advisor gives Statuesque about 44 points,
because it took the boon for a defence boon. Read the cited line before you act on it.

Tests: `src_new/tests/test_wade_log.lua` (real triggers, real lines), `tools/test_wade_analysis.py` (in CI).

See also: [06-history.md](06-history.md) (the older history), [the decision log](../decision-log/README.md) (every round of the same minutes).

## Tagged boon lines (TASK L, 2026-12-10)

A boon line is tagged to its boon, or it is lost data. `020_Wade_Log.lua` owns
`R.BOON_LINES`; `tools/wade_stats.py` has the same names, trigger paths and kinds.
`tools/test_wade_analysis.py` compares them. The old `PROC_LINES`, `DODGE_LINES`
and `FOCUS_BOONS` are derived views, so their callers still work.

| Boon tag | Trigger | Kind | Capture state |
|---|---|---|---|
| Legacy | `denizen_attacks_misc_lines/021` | `proc` | Filed in kb/raw |
| Necrotic Aura | `denizen_attacks_misc_lines/024` | `proc` | UNCAPTURED |
| Cleave/Hammer and Nail | `denizen_attacks_misc_lines/026` | `proc` | Filed in kb/raw |
| Sharp Mind | `highlighting/040` | `proc` | Filed in kb/raw |
| Full Mettle Alchemist | `highlighting/047` | `proc` | UNCAPTURED |
| Timequake | `highlighting/048` | `proc` | UNCAPTURED |
| Baron's Bro | `highlighting/057` | `proc` | Filed in kb/raw |
| The Human Spirit | `highlighting/058` | `proc` | Filed in kb/raw |
| Evocation of Fire | `magi_offense_tracking/020` | `proc` | Filed in kb/raw |
| Evocation of Earth | `magi_offense_tracking/027` | `proc` | Filed in kb/raw |
| Master of Four | `magi_offense_tracking/032` | `proc` | Filed in kb/raw |
| Searing Light | `mnemosyne/088` | `proc` | Filed in kb/raw |
| Fae-Lapse | `highlighting/078` | `proc` | Filed in kb/raw |
| Oracle | `highlighting/079` | `dodge` | Filed in kb/raw |
| Flow State/Serpent's Grace | `highlighting/082` | `dodge` | Filed in kb/raw |
| Sohtanate's Suffering | `highlighting/080` | `focus` | Filed in kb/raw |
| Revel in Slaughter | `mnemosyne/132` | `kill` | Filed in kb/raw |
| Master of Harmony | `mnemosyne/133` | `kill` | Filed in kb/raw |
| Tireless | `mnemosyne/134` | `kill` | Filed in kb/raw |
| Expansive Mind | `mnemosyne/135` | `kill` | Filed in kb/raw |
| Bodybuilder | `mnemosyne/136` | `kill` | Filed in kb/raw |
| Rage-Fuelled | `mnemosyne/137` | `kill` | Filed in kb/raw |
| Shattered Glass | `mnemosyne/138` | `kill` | Filed in kb/raw. Its worth is the second counter, `Shattered Glass wasted` (`R.onShieldWaste`, v4.7.840): razes and blows in vain on its shield |
| Dulled Senses | `mnemosyne/139` | `ripple` | Filed in kb/raw |
| Miracle | `mnemosyne/140` | `cure` | Filed in kb/raw |
| Ankh's Blessing | `mnemosyne/141` | `ripple` | PROBABLE attribution |

`tools/check_boon_lines.py` checks every trigger call to `onProc`, `onRevel`,
`onForesight`, `onFocus` and `onFocusExtra`. A general call must name its boon.
The old no-argument entries are tagged by their registry trigger; `balances/009`
counts the FOCUS denominator for the `focus` kind, but cannot own its boon counter.
Each registry row must have an active trigger whose own file calls a valid counter
entry for that kind. Exact patterns must occur verbatim in a raw physical line;
legacy regex patterns must match a raw physical line. Clocks and ANSI colours are
removed for matching. The gate runs in local CI and the build workflow.

The uncaptured allowance is explicit. Evocation of Air and Water still have no
filed lines. The gate also found no raw capture for Necrotic Aura, Full Mettle
Alchemist or Timequake. Their older trigger comments cite captures, but searches
of `kb/raw/` and the profile's death logs found none. Their registry entries stay
for callers, and `onProc` refuses them with `boon line is uncaptured`. The report
and offer screen say no count. File evidence before removing the exception.

The new lines and their source clocks are in
`kb/raw/live/2026-12-10_boon_lines.txt:1`. The common Mnemosyne triggers count
Miracle for every class; `magi_offense_tracking/034` remains a highlight only.
Kill, cure and ripple kinds count each matching line. They do not use the attack
block or deduplicate simultaneous kills. Their zero counters are seeded only for
boons held when the ripple starts, in `out.procs`. Missing keys remain unknown;
a reload does not backfill an old ripple. When pieces merge, `wade_db.py` drops a
line-counted key if any non-empty piece lacked it, including pieces without `out`.
An explicit zero retains coverage; an empty boon-screen reimport does not remove it.
A partial ripple is excluded. If cost
lines are off, these counters survive in `out`; the existing attack analysis
still excludes a damage-only row with no attacks. `boon_lines()` reads the tagged
counters independently, over the complete recorded ripples held.

Kill rows on the offer screen and report read
`<boon>: N a ripple held (M kills a ripple)`. Both numbers use the same ripples.
Revel keeps its separate GMCP cure pairing and adds this line-rate row beside its
cure details. No new database column is needed: the existing importer preserves
`out.procs`. The client reads the report through the existing `insights.procs`
and `R.procLine` path. The legacy-view readers checked were `014_Boon_Advisor.lua`,
`020_Wade_Log.lua`, `tools/wade_stats.py`, and `tools/test_wade_analysis.py`.

Ankh's Blessing remains PROBABLE. The shared vitality line counts only while the
boon is held and `0 <= getEpoch() - goAt <= R.ANKH_WINDOW`. The window is an
attribution rule, not a measured cooldown (`020` sets `R.ANKH_WINDOW = 5`). A
later GO opens a new window. A vitality from another source inside it is still
indistinguishable; the report labels this limit.

Rage-Fuelled now arms `ataxiaTemp.brFreeCharge` from trigger `mnemosyne/137`,
independent of the recorder setting. Inside the tower, its game line also restores
`mnemRageFuelled = true` even when bookkeeping was false or absent; outside the tower
it refuses with `outside tower`. `340_Slain.lua` no longer guesses the
charge from a kill. The existing battlerage consumer still spends it.

Live verification is tracked in `docs/live-checks.md`, TASK L. Offline pattern
replay does not prove live Mudlet delivery or the vitality source.
