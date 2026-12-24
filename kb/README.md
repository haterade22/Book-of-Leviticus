# Achaea Knowledge Base

A reference to Achaea that is checked against the code, for people and for the AI working on
this package. **Afflictions and cures are the core**, because Achaean combat comes down to
giving afflictions and curing them. Start at [afflictions/README.md](afflictions/README.md).

Every page is listed in [INDEX.md](INDEX.md). Disagreements still to settle are in
[CONFLICTS.md](CONFLICTS.md).

## Layout

```
kb/
├── README.md          this file: how the KB works
├── INDEX.md           one line per page
├── CONFLICTS.md       open disagreements: game text vs game text, and game text vs code
├── _template.md       shape of a new entry
├── inbox/             ingest state (snapshot of the source file at the last ingest)
├── raw/               VERBATIM source text. Never edited. The evidence for every claim.
│   ├── help/          every HELP scroll of the game (1,182 since 2026-12-15), verbatim; index: `kb/help/INDEX.md`; `tools/kb_help.py`
│   ├── wiki/          Achaea wiki pages, raw wikitext (`tools/kb_wiki_skills.py`)
│   ├── lore/          lore: web/ (achaea.com pages), wiki/ (wikitext of the city, gods, peoples), events/ (Events board posts)
│   ├── live/          live command output: whatcures.txt (one WHATCURES line per capture), ...
│   ├── guides/        community guides (lower confidence than HELP)
│   ├── ab/            AB <skill> output        (add as pasted)
│   ├── announcements/ game announcements       (add as pasted)
│   ├── classleads/    CLASSLEAD SHOW reports, one file each, and pastes of the Discord decision channel
│   └── logs/          combat or death logs worth keeping
├── classes/           every class's skills and abilities (from the wiki, generated)
├── changes/           game announcements: one page per post, each change with its fight impact and code join
├── classleads/        players' change requests with the developers' decisions, and what each means for our code
├── combat/            classes as they look in real fights: every line, both sides (from logs)
├── afflictions/       THE CORE: the model, catalog, channels, class cures, locks, limb damage
├── curing/            curatives, server-side curing (incl. your live state)
├── defences/          defence names and upkeep
├── items/             talismans, legend deck cards, the sceptre. cards.json (+ cards.schema.json) is THE home of every
│                      talisman and card fact: effect, cost, lines, and when our systems use it. cards.md is generated
│                      from it, and `tools/kb_cards.py --check` (CI step `cards`) checks schema, sources, that each
│                      game line occurs in the kb/raw rows it cites, code anchors, ldm.db (a disagreement needs a
│                      conflict row that names the card) and the page; `--where` prints the line of each code anchor
├── mechanics/         balance, equilibrium, the server queue
└── lore/              the history and background of Achaea, Mhaldor and the Mnemosyne; the AF calendar (no mechanics)
```

New top-level topics (`classes/`, `mechanics/`, `mnemosyne/`, `items/`, ...) get created the
first time material for them arrives.

## Rules

1. **Raw is evidence and is never edited.** Each curated page lists its `sources:` in
   frontmatter. When a source turns out to be wrong, say so in the curated page and leave the
   raw file alone.
   **The one exception (2026-12-23):** personal data of a real person is replaced in place, never the game text around it: the login host line
   (`[removed]`), the rows of a private message list, and a user name in a path (`<user>`). The number of lines stays, because pages cite
   lines. Gate: `tools/check_secrets.py` (kinds login-host, inbox, user-path, own-name).
2. **Tag confidence.** The levels, strongest first:
   - **CONFIRMED (live)**: game output we captured (`WHATCURES`, `AB`, a combat log line)
   - **CONFIRMED (HELP)**: an in-game HELP file. Can be stale. Live output wins.
   - **CONFIRMED-in-code**: the code does it and a test or changelog shows why
   - **guide**: a community write-up
   - **ASSUMED**: inferred and not checked. Never promote it silently.

   Pages built from the logs ([mechanics/foundations.md](mechanics/foundations.md) and the generated pages beside it) use three more:
   - **MEASURED**: counted from log rows. Boards are the loggers' beliefs, so this is a count and not a proof.
   - **READ**: stated in a file, and not tested here.
   - **INFERRED**: a reasoned reading of the rows, not proven.

   **How many sources back a fact (the maintainer, 2026-12-16).** Beside its level, a fact carries one grade:
   - **SOURCE**: read at the original (a captured game line, the HELP file, AB or ABADMIN, our own log row, the code line).
   - **CORROBORATED**: two or more INDEPENDENT accounts agree (e.g. two players' logs, or a guide and a classlead), and
     none copies another (a wiki page built from a guide counts once). It may be used for lessons and history, labelled as such.
   - **SINGLE**: one account only. It is shown as UNVERIFIED and never stated as fact.
   - **CONFLICT**: the accounts disagree. Both versions are shown, and the row goes into [CONFLICTS.md](CONFLICTS.md).
   - **MAINTAINER**: the maintainer's own player knowledge (for example "limb damage lasts about 3 minutes"). It is strong
     evidence for a plan and is used as such, but it is still a single account: a game capture or a log row raises it to SOURCE.

   Rules:
   - **Effort first.** Look for the original before you settle for less, and write where you looked. All 1,184 HELP files are in
     `raw/help/` (`help/INDEX.md`), and the ability records are in `raw/abadmin/`: grep them before you ask the game or a person.
     Drop to CORROBORATED only when the original cannot be reached.
   - **Facts behind code, money, safety or privacy need SOURCE.** A rule our code acts on (a cure, a priority, a timing, a line a
     trigger matches) never rests on CORROBORATED, SINGLE or MAINTAINER alone. Until a capture settles it, it gets a row in
     `docs/live-checks.md` or [CONFLICTS.md](CONFLICTS.md).
   - **AI output is never a source**, whether from a subagent, an outside model or a review. It is a claim, checked at one of the
     sources above (`docs/ai-includes/agent-brief.md`, "Numbers that back a decision").
   - A check that fails an ungraded new fact is planned as a steering control (the PM's dashboard, steering batch 2).
3. **Join to the code.** If a fact is something the code depends on (a cure, a priority, a
   fire line, a cooldown), name the file and say whether the code agrees. A disagreement goes
   into [CONFLICTS.md](CONFLICTS.md).
4. **The affliction database** (`afflictions/database.md` + `afflictions.json`) is GENERATED from
   `raw/live/affliction_show/` by `python tools/kb_affliction_db.py` (the importer runs it).
5. **Compare live state with the code.** `python tools/kb_prio_diff.py <captured CURING PRIORITY LIST>`
   shows where the server's priorities differ from `ataxia_defaultCuringPrios()`.
6. **Generated pages are not hand-edited.** [afflictions/catalog.md](afflictions/catalog.md)
   comes from `python tools/kb_catalog.py`. Re-run it after changing the raw cure table or
   the code's cure/priority tables.
7. **Pure ASCII in anything that becomes an echo string.** KB prose can use markdown freely.

## Adding material

1. Paste anything into `<Desktop>\Achaea Knowledge Base.txt`. Append
   to the end. A line of `=====` between pastes helps, but is optional.
2. In Claude Code, run **`/kb-ingest`**. It runs `python tools/kb_inbox.py status` to find
   what is new since the last ingest, files the raw text, updates or creates the curated
   pages, checks them against the code, reports conflicts, and then marks the file ingested.

### Adding combat logs

1. Put the Mudlet HTML export in `kb/raw/logs/`. Add as many as you like.
2. In the repo: **`python tools/kb_log_import.py`**. It writes one `.txt` per new fight beside the
   export and prints a manifest. It skips a copy of a fight that is already filed, and it never moves
   or edits the export. `--check` compares each export with its text, row by row.
3. Rename the new file when a read of the log shows the classes, and add it to the table in
   [raw/logs/README.md](raw/logs/README.md). The tool cannot tell classes.
4. Run **`python tools/kb_timing.py`**. It regenerates [mechanics/clocks.md](mechanics/clocks.md) and
   [mechanics/scoreboard.md](mechanics/scoreboard.md) from every filed log. CI runs it with `--check`, so a new log
   without this step fails the build. A log with a new prompt shape shows up as no family in `--counts`.
5. Run **`python tools/kb_replay.py`**. It regenerates [mechanics/replay.md](mechanics/replay.md), the test of the lock labels and
   the route rules against every death. CI runs it with `--check` too. Never change a rule in `RULES` to pass it: a rule
   changed after its result is POST-HOC and counts toward no bar. The next kill in a new log is the real test, so read this page after filing one.
6. Run **`python tools/kb_sim.py --check`**. If it prints STALE, run `python tools/kb_sim.py` (about 12 minutes). It regenerates
   [sim/forward.md](sim/forward.md). It goes stale when a Serpent log adds a board, or when a clock median moves by 0.01 s. CI runs the check. It
   needs `lupa`, and it runs on the Lua 5.1 inside it. If `test_kb_sim.py` fails on the gap inputs, copy the new DSTAB numbers from `clocks.md` into `kb_sim.py` and run it again.
7. Run **`python tools/kb_rules.py --check`**. If it prints STALE, run `python tools/kb_rules.py`: a new log moved a clock in
   `clocks.json`, or a file the rules read changed (`rules_hand.json`, `afflictions.json`, `venoms.yaml`, the default priorities,
   `001_Miscellaneous_Aff_Tracking_Methods.lua`, `008_V3_Integration.lua`, `003_Lock_breakers.lua`), so [sim/rules.md](sim/rules.md) changes. Then run `python -B tools/test_theorycraft.py`. If its golden text
   fails because a clock moved, read the new text of the example, then paste it into the test. Never change
   `tools/sim/gates_whole.json` to pass. `python tools/kb_events.py --check` reads only the four frozen Serpent logs, so a new
   log does not make it STALE. The next Serpent log from a VICTIM's seat is scored once against the frozen bars before any refit
   (see "A log from our own seat" below).

The HTML exports are git-ignored. The text files are the evidence. Our own recordings use a separate
tool: `python tools/fightlog_import.py` copies `<profile>/fightlogs/` into `kb/raw/logs/ours/`. In an `aconfig rounds alias` fight its
"commands we sent" row counts alias rewrites, and in a raw fight it counts presses. Add `--score` to print the round
delivery pass bars beside each log's numbers. Run steps 4 and 5 after this too, then 6 and 7, then `kb_attack_map.py`, `fight_corpus.py`
and `check_sim_sources.py` (it names each citation whose row moved). `tools/check_processes.py`, row `game-fightlog`, says how many logs are not filed.

**A log from our own seat is not the holdout.** The 2026-11-07 Serpent spar is one fight in two files:
`raw/logs/ours/2026-11-07_164635_Saibel.log` (the recording) and `raw/logs/2026-11-07_serpent-spar-saibel.txt` (the screen
log, with the echoes the recording leaves out; `kb_timing.SAME_FIGHT` keeps it out of every count). We attacked and Saibel
only cured, so it gives inputs about OUR seat: our own costs and round ([sim/rules.md](sim/rules.md), `attack.cost.own.*`,
`attack.gap.own`), the IMPULSE bite, and what her third-person lines show (potash on its own clock, CONFLICTS Resolved
2026-11-07). The user decided that no Saibel number becomes a victim default (`ssc.delay.gain.Saibel` is an alternative
only), and that the gates' holdout waits for the next log from a victim's seat. `tools/sim/gates_whole.json` is unchanged:
its note still says "the spar included", and this decision overrides it. The gate rows G1-G5 in
[mechanics/replay.md](mechanics/replay.md) did not change.

### Capturing straight from the game (`kbcapture`)

For anything the game will answer on request, let the package ask and record it instead of
copying by hand:

1. In Mudlet, somewhere quiet, with the basher off: **`kbcapture afflictions`**. It sends
   `AFFLICTION LIST`, then `AFFLICTION SHOW <aff>` and `WHATCURES <aff>` for every affliction our
   code knows (about 5 minutes, output hidden). `kbcapture help cures | help heal` captures any
   commands you list, separated by `|` (not `;`: Mudlet splits `;` before the alias sees it). `kbcapture stop` ends early, and `kbcapture` shows progress.
2. In the repo: **`python tools/kb_capture_import.py`**. It finds `kb_capture.txt` in your Mudlet
   profile, files every answer into `kb/raw/live/` (a full copy in `captures/`, one file per
   affliction in `affliction_show/`, new lines appended to `whatcures.txt`), renames the source
   file so the next run starts clean, regenerates the catalog, and lists any command that got no
   answer. Those are usually names the game spells differently from our code.

**HELP scrolls (`kbcapture help ...`).** Every HELP scroll is evidence in `kb/raw/help/<number>_<title>.txt`, filed by
`tools/kb_help.py` (`kb_capture_import.py` hands each `help` block to it). To refresh them all: `python -B tools/kb_help.py todo`
prints the `kbcapture help a | help b | ...` lines (one section: `todo --section 13.7`); run them in Mudlet, then
`python -B tools/kb_help.py import --file <the kb_capture.txt>` (add `--dry-run` first) and `python -B tools/kb_help.py index`.
The import prints each CHANGE of words against the file on record (that is how a changed rule is found: read it, then correct the
`kb/` pages that cite the old text; a different line wrapping alone prints "layout only", but it moves `file:line` citations, so
grep them), the scrolls that the capture did not hold (kept, never deleted) and the multiple-match lists with the sub-scroll that
still needs its own `help <keyword>`. The date of each capture is in `kb/raw/help/_manifest.json`; players who are online are
never filed. Search: `python -B tools/kb_help.py find <words>`. Gate: `kb_help.py index --check` (the index is current and no
scroll was edited by hand).

The capture records raw text only and the importer does the understanding, so a parser can be
improved and re-run without going back into the game.

The pastes that teach the most, best first:
- `WHATCURES <affliction>` and `AFFLICTION SHOW <affliction>` (live, beats HELP)
- `AB <skill>` for any class we fight or play
- `HELP <topic>` files
- Death logs and combat logs (they show what killed us and which cures fired)
- Game announcements that change mechanics

## Capture tools

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). The routes above say when to use each tool; this says what each one does.

| Chat tool | What it does |
|---|---|
| `fightlog` (`fightlog token <value>`, `shared`, `last`, `prompt on\|off`) | Records a PvP fight to `<profile>/fightlogs/`; at its end offers [Keep] [Delete] [Share]. Share uploads only the game's own rows to ada-young.com with the player's own token. `.claude/projects/fight-log/README.md`. |
| `levi flag [note]` | Writes one report file `<profile>/wades/flags/YYYY-MM-DD_HHMMSS.txt` (note, version, room, vitals, mnem state, class, afflictions, decision log path, last 200 console lines). Format: `.claude/projects/mnemosyne/10-wade-log.md`, "The flag files". Sends nothing to the game. |
| `levi chatlog [on\|off\|tells on\|tells off]` | Records selected GMCP chat to `<profile>/chatlog/YYYY-MM-DD.log`. No argument shows the folder and today's count. Tells start off; says stay off. |
| `python -B tools/chat_import.py [--dir <profile or chatlog folder>]` | Imports unique timestamp/channel/talker/text rows into `../.chat/chat.db`. Never files player chat under `kb/raw/`. |
| `python -B tools/chat_lessons.py candidates [--since YYYY-MM-DD]` | Writes daily conversations with affliction, ability or class matches under `../.chat/candidates/`. |
| `python -B tools/chat_lessons.py check <lessons.md>` | Checks exact Proof quotes under `kb/raw/`: PROVEN when all match, PLAYER with no Proof, BROKEN when a Proof fails. Returns failure for BROKEN. A reviewer must still check that the record supports the claim. |

Chat privacy and the review flow: [.claude/projects/chat-lessons/README.md](../.claude/projects/chat-lessons/README.md).

**The news watcher** (`tools/news_watch.py`) keeps the game's news boards (Announce, Changes, Classleads) in `.wades/news/` and lists the posts that nobody has filed in `news.md`. How it works, its limits and its tests: `.claude/projects/mnemosyne/10-wade-log.md`, "The news watcher". To file a post: its raw text goes to `kb/raw/announcements/<section>_<id>_<date>.txt` (new file, verbatim, with a source header), the change goes to a block of a page in `kb/changes/` with one verdict (`code-wrong`, `code-right`, `no-code`, `check-live`; every line of a Changes or Classleads post, the maintainer's rule of 2026-12-15; the first batch is `kb/changes/2026-12-15_news-since-october.md`), then `news_watch.py settle`. Before you change an offence or a defence, ask `news_watch.py find <words> --out <store>` what the developers changed about it.

**`kbcapture afflictions`** (in Mudlet, `misc_scripts/025_KB_Capture.lua`) asks the game `AFFLICTION LIST`, then `AFFLICTION SHOW` + `WHATCURES` for every affliction our code knows AND every one the game lists (203 on 2026-10-10; separate ad-hoc commands with `|`, never `;`) and writes the raw answers to `<profile>/kb_capture.txt`; `python tools/kb_capture_import.py` files them into `kb/raw/live/`. Capture records, the repo parses. **`kbcapture abilities [from[-to]]`** (v4.7.494, record shape fixed v4.7.496) asks `ABADMIN SHOW <n>` for every id (default 1-4000, about 0.7 s each; it stops after 300 ids in a row with no record, and the done line gives the id to resume from). A record starts `Ability: <name> (Record #<n>)` then `Associated skill: <skill>`; a pointer record adds only `Maps to record <n> (<NAME>).`; an id with no ability answers `No such record.`, and both first lines are its EXPECT shape. **v4.7.494 looked for `ABADMIN ID: <n>`, the header of the `AB` command**, so its first run counted all 287 records as misses and stopped at id 300: never take an answer's layout from a sibling command; capture one answer first. The importer files each record as `kb/raw/abadmin/<skill>_<ability>_<id>.txt` by the id in its own first line; a record the game has changed since is filed as `..._<id>@YYYY-MM-DD.txt` and the old file stays, and every reader takes the newest file of an id (`kb/raw/abadmin/README.md`; `kb/raw/ab/` holds `AB` answers, a different layout, and is not touched), and `tools/kb_abadmin.py` turns `kb/raw/abadmin/` into `kb/classes/abadmin.json` + `abadmin-vs-wiki.md` + `battlerage.md` + `shield.md` (`--check` in CI; `abilities.json` is not changed). Since 2026-11-13 `kb_timing.py` takes a stated cost from `abadmin.json` first and from `abilities.json` only where no record states a number, so a new capture changes `clocks.md`. **The full run (2026-11-13) filed 3079 records, ids 1-3296** (ids 3293-3296 were empty slots, `Ability:  (Record #3293)`, and hold Secretskill abilities since 2026-12-16; id 73, asked again, has no record). The page compares only a value that both sides state. The game corrects Serpent BITE to 1.90 s (the wiki: 4.00), and a record can contradict itself (FREEZE: Cooldown 2.20 s, Extra info 3.00 s targeted). **A record with no `Pre checks` value shows the DEFAULT flags** (arms 0, legs 0, entangled No, paralysed No: 2456 of 2576 such records, and none says paralysed Yes), so a `Useable paralysed: No` there is no evidence; check a flag against a log before code reads it (`abadmin-vs-wiki.md`, "Pre checks and the flags"; `kb/CONFLICTS.md` #82). **`Aggression type: non-aggressive` is a default too** (2457 of those 2576; DSTAB says it), so only the two `aggressive` values are statements: Hypnosis IMPULSE says it bypasses a shield, which the simulator does not follow (`kb/CONFLICTS.md` #83); the shield breakers say `bypasses` too, and `shield.md` lists every class's values. `Requires arms: 0` is a default as well (no Monk, Serpent or Blademaster record states an arm); a stated `1` means the attacker needs at least one unbroken arm (the user, 2026-11-13), so two broken arms stop Psion Weaving and Emulation and most Pariah attacks. With both of OUR arms out (`ataxia_selfArmsOut`, `self_limb_tracking/002`: broken, damaged or mangled), the Psion offence sends Psionics only (v4.7.499, `psion.armsOut`) and the Pariah offence sends VIRULENCE only, or nothing (v4.7.500). `ataxia_selfLimbBroken` (the SLC both-arms flee) reads only damaged and mangled, not the game's level-1 `brokenleftarm`, and that stays (the user, 2026-11-13: one apply cures a broken arm at once, so two broken arms are very low priority). **`kbcapture artefacts`** asks `ARTEFACT POWER LIST OWNED`, saves our powers (the same as `aconfig artefact scan`), then `ARTEFACT POWER SHOW <p>` for each; they go to `kb/raw/live/artefact_power_list_owned.txt` and `kb/raw/artefacts/<p>.txt`. A power record gives the levels, "Owner only", "Must be worn", the owned item and the price, and **no effect size** (`docs/my-artefacts.md`, "The game's power records").

**Classleads** use the plain `kbcapture <cmd | cmd>` form: `python tools/kb_classleads.py refresh` prints the line (`classlead list`, then `classlead show <n>` for each report that can still change). `kb_capture_import.py` files each answer by the number in its own first line, and `kb_classleads.py build` makes the database and the pages (`classleads/README.md`). The first run (2026-12-02) asked 1-450 in about 5 minutes with no timeout: 353 submitted reports, 44 drafts (kept outside git), the last number 397; for every skill the count equals `classlead list`.

**The live-first gate and the nightly refresh (2026-12-17; the maintainer: "We shouldve updated that graph with live data since you had the mcp ... You shouldve search for any changes to the class you were working on, immediately fixes immediately and keep ongoing").** Every class job starts with `python -B tools/class_fresh.py <class>`: it lists the class's skills with the newest ABADMIN record date we hold, prints ONE `kbcapture ab <skill> | ... | classlead show <n> ...` line to run in Mudlet, lists the Changes and Classleads news lines since the newest capture that name a skill or ability of the class (from the news store of `tools/news_watch.py`), and ends with FRESH or STALE and each reason. STALE is the default for missing evidence (no capture date, no news store, an ABADMIN capture older than 8 days, a classlead list or a news store older than 2 days, a news line after the capture, posts that the news store has not read yet). An unchanged record leaves no dated file, so a sweep that found nothing new is written into `kb/classes/abadmin-sweeps.txt` (`class_fresh.py --note-sweep YYYY-MM-DD "<note>"`). Tests: `tools/test_class_fresh.py` (gate `class-fresh-test`).

**What a live `AB <skill>` list hides (2026-12-17, the B3 capture from a Pariah).** AB shows a player only what their own class
can see, so a list that is shorter than our ABADMIN records is not, alone, a change of the game: Kaido TRANSITION is missing from
`kb/raw/live/other/ab_kaido.txt`, and `AB KAIDO TRANSITION` answers "You know of no such ability", yet `ABADMIN SHOW 2354` still
holds it with `Skill specialisation: tekura_monk` (`kb/raw/live/other/ab_kaido_transition.txt`; the record, unchanged, `kb/raw/abadmin/kaido_transition_2354.txt`). The
same holds for Terminus and Sublimation (12 and 6 of 42 and 27: research and field sub-lists), and Dragoncraft (an empty list:
only a Dragon sees it). A pointer record (`Maps to record <n>`) is never in an AB list. So a removal is proved only by ABADMIN
(the record is gone, or its text changed), never by an AB list taken on another class.

**The nightly refresh (`misc_scripts/052_Nightly_Refresh.lua`, `levi refresh nightly on|off|default|status|hour <0-23>|weekday <sun..sat>`).** Shipped Lua, **ON by default only for the maintainer's own character** (`ataxia_isMaintainer()`, the own-items pattern of `misc_scripts/038`); OFF for every other player until they type `on` (a saved on or off beats the default). At the set hour (default 05:00 local) it runs one `kbcapture`: EVERY day `classlead list` and `classlead show` of every number up to the highest known + 20 (about 5 minutes; since v4.7.847 the open reports and the new numbers first, newest first, then the approved ones, then the rest: the status of each answer is remembered in the saved setting, and the script ships the 52 Submitted ones as the starting list), and ON ONE WEEKDAY (default Sunday, or 8 days after the last sweep, or the day after a stopped sweep) also the whole ABADMIN sweep (`abadmin show 1-4000`, about 45 minutes). It starts only when the switch is on, a run is due, the hour is reached, we are logged in, the last send of the player's is 20 minutes old (ANY send counts as the player's, an alias, a key and a speedwalk included: Mudlet does not send the typed text when an alias matches, the alias calls `send`; only the capture's own sends and the known automatic senders carry a mark, `ataxiaTemp.sendMark`, set around their send: the Bard compose timer, the Battlefury perceive timer, the NDB honours, the horn of plenty and our gold pickup, listed with their files in `052`; an unknown send always counts as the player), `ataxia_curingSyncIdle()` says idle (no bashing, wade, attacker, affliction, queued writes), and no fight (also damage TAKEN), wade or basher. WHILE IT RUNS it looks at each answer and each minute and stops after the current answer on a fight, a wade, the basher, a link marked down, a disconnect, a reconnect or login, GMCP gone, two answers in a row that timed out (a command that always answers), `levi refresh nightly off`, a curing idle check that fails, or any send that is not the capture's own (a `classlead show` that times out is a missing report, not a lost link). A sweep that reaches the end of the id list (300 empty ids) is DONE, not stopped. **Why it did not run (2026-12-21):** the decision log gets one row `refresh | hold <reason>` when the reason that holds it changes (the minutes do not count as a change; at most 20 a day), so read that before you change the idle time. The main window shows two `[kb]` lines (start, end) and nothing between. **Who imports, and when (the PM session):** on the next session start after a `[kb] REFRESH DONE` line, read `<profile>/kb_capture.txt`, run `python tools/kb_capture_import.py --dry-run`, then without the flag, then `python tools/kb_abadmin.py`, `python tools/kb_classleads.py build`, `python tools/kb_threat_matrix.py`, `python tools/kb_venom_gaps.py`, and after a full sweep `python tools/class_fresh.py --note-sweep <date of the capture> "nightly"` (it refuses a future or non-calendar date and writes no line twice); commit the changed `kb/` files and read each changed record before code acts on it. The importer keeps the ABADMIN, classlead and HELP blocks out of `kb/raw/live/captures/` (a record that did not change writes no file; a weekly sweep would otherwise add ~3,300 blocks a week) and deletes `kb_capture.imported-*.txt` in the profile folder after 7 days (the newest stays as the only whole copy for a week, so a parser fault can be re-run with `--file`). **A stopped run goes on where it stopped** (v4.7.847) after the next 20 idle minutes, at most 3 starts a day (`kbcapture stop` ends it for the day); what is left is in the saved setting, so a sweep also goes on the next day at its next id, for at most 7 days. The sweep is marked for a retry when it starts and cleared only by a run that ends DONE, so a stop or a crash leaves it due the next day. A `REFRESH STOPPED` line means a partial file: import it the same way and note no sweep date. When the `REFRESH DONE` line says "The first part of this sweep is of <date>", note THAT date with `--note-sweep`. The first live run is a check only the live game can prove (`docs/live-checks.md`, rows 320-329 are this branch's block): the PM session adds it. Tests: `src_new/tests/test_nightly_refresh.lua`, `test_kb_capture.lua`, `tools/test_kb_capture_import.py`.

**`fightlog`** (v4.7.418, `misc_scripts/026_Fight_Log.lua`) records our PvP fights to `<profile>/fightlogs/`: every game
line as the game sent it (gagged or not), prompts, every command we sent (echoed or not), our GMCP afflictions and
defences, and our tracker's changes to the target, each with a millisecond timestamp. It starts on its own (a player
attacks us, or we queue a command, or send a raw attack, naming our target while the target is a player in the room:
a Serpent round queues only its first piece and sends the attack raw, `F.isAttack` in `026_Fight_Log.lua`) and
stops after a kill, a death, an arena verdict or 60 s with nothing naming the opponent. Its header ends with
` | rounds raw|alias`; on a Serpent (v4.7.479) ` | serpent attackfirst on|off` comes just before it, so a log says
which round order it holds (`F.start`). Since v4.7.684 it has the rows `L` (how long the game took to answer a command)
and `S` (our own client was busy): `python tools/wade_raw.py lag <file>`. The same script records a whole wade, in a file that never comes into `kb/`
(`.claude/projects/mnemosyne/10-wade-log.md`, "The raw wade record"). `python tools/fightlog_import.py` copies the logs
into `kb/raw/logs/ours/` and summarises them; it reads the Mudlet profiles on this machine, so run it before
analysing one of the user's fights. Row format: `kb/raw/logs/README.md`.

**The fight corpus** (`tools/fight_corpus.py`) reads every log in `kb/raw/logs`, gives every row a category (the UNKNOWN rows are the learning queue), filters them through the lens `kb/sim/corpus_lens.json` and derives `kb/sim/corpus.json` (cadence, gives, cure orders, landing-to-eat, kills) for the analyses and the simulators: `.claude/projects/fight-corpus/README.md`.

**`why`** (the decision log, v4.7.535, `misc_scripts/034_Decision_Log.lua`) records what our systems chose and why, one row per new decision, to `<profile>/decisions/<date>_<time>_<Class>.log` (never into a fight log). `python tools/decision_import.py` copies those files unedited into the folder `decisions` under `kb/raw/logs/` (made by the first import) and prints, per system, the records, picks, holds, skips by reason, the holds that say "nothing was sent and no reason was given" and the repeat runs; `--fight <fight log>` prints the decision rows and the fight rows of that fight in time order. Row format and API: `.claude/projects/decision-log/README.md`.
