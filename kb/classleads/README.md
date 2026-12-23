---
topic: classleads
confidence: mixed (dev and player, tagged per claim)
sources:
  - kb/raw/classleads/reports/        # 457 reports, CLASSLEAD SHOW <n>, captured 2026-12-02 and 2026-12-17
  - kb/raw/classleads/discord/        # the decision channel, pasted by the maintainer
  - kb/raw/announcements/             # the change posts: "(207): ..." says report 207 is live
last_verified: 2026-12-17
---

# Classleads: what players ask, and what the developers answer

A classlead is a player's request to change a skill. The developers answer each one with a status and often
with a reason. The reason is the best source we have for how a class is meant to work, what is too strong today,
and what will change. The problem text often explains a kill route better than any help file.

| Page | What it is |
|---|---|
| [findings.md](findings.md) | What the reports mean for our code: each with a verdict, an action and a state. **Start here** |
| [class-notes.md](class-notes.md) | How the developers think (with exact quotes), and notes for each class |
| [register.md](register.md) | Every report by class, with the decision. First: what will change, and what can change |
| [go-live.md](go-live.md) | The go-live tracker: reports that went live and are not shipped, and the planned change of each coming report |
| [round-2026-12.md](round-2026-12.md) | The round of the capture of 2026-12-17: for each class (Pariah, Bard, Magi ... first) its coming and live changes and ours |

All five are GENERATED. Edit `findings.json`, then run `python tools/kb_classleads.py build`.

## How far to trust each part

| Part | Voice | Trust |
|---|---|---|
| Decision | the developers (`dev`) | Highest for intent. It can be vague ("some form of solution 3"), so the exact live behaviour still needs an `AB` text or a log |
| Problem, solutions | an anonymous player (`player`) | A claim. The player wants a change, so it can exaggerate. It can also describe the skill before a later change |
| Problem that the decision accepts | `both` | Strong |
| A line of a change post with the number | the game | The change is live, in those words |

**A status is not a fact about today's game.** `live` (Finalised) is in the game: each of the 27 reports that the
change posts of 2026-10-23 name has this status. `coming` (Approved) and `maybe` (Approved in Principle) are NOT in the
game. `rejected` means that the skill stays. `closed` (Archived) means that the report had no change of its own; often
another report answers it. `waiting` (Submitted) has no decision. The date of a capture says until when that is true.

**How the first findings were made (2026-12-02).** Eight agents, one for each class group, read all 353 reports whole and
compared them with the code at v4.7.558. The session then read ten of the high-value code claims again at their source,
and all ten were correct. v4.7.559 came before the push: the line
numbers are moved to it, and the findings whose subject it changed are corrected.
The others were not read a second time. So before you fix a finding, open the lines it names.
None was tested in the live game.

## The database

`<workspace>\.classleads\classleads.db` (SQLite, with full-text search). It is beside the
worktrees and outside git, so every session reads the same one. It is made from the text files in git, so a lost
database loses nothing: `build` makes it again. Only the reports with the status Unsubmitted live nowhere else
(`.classleads/drafts/`): they are other players' drafts, and this repository is public.

```bash
P="C:/Python314/python.exe -B tools/kb_classleads.py"
$P find "focus lock" --class Serpent      # full text: problem, solutions, decision (--stage coming, --any, --limit 50)
$P show 51 300                            # the whole report, older texts, the Discord verdicts, our findings
$P sql ".schema"                          # the tables; then any SELECT
$P sql "SELECT key, title FROM finding WHERE state='open' AND value='high'"
```

**Before you change the offense of a class or our defence against it, run `find` for the skill.** It takes one
second, and it says whether the developers plan to change the thing you build on.

## Keep it current

1. **New posts in the Discord channel.** Copy them, save them in a text file, and run
   `$P discord <file>`. It files the paste and prints the `kbcapture` line for the reports in it. The Discord copy has
   a time but no day, so the file name holds the day of the paste. Keep the pastes: the game shows only the LAST
   decision, and #300 was "Yes to impale and wrench" before it was rejected.
2. **The full text.** In Mudlet, in a quiet place with the basher off, run the printed line. `$P refresh` prints the line
   for every report that can still change and for the next 20 numbers. A session with the Mudlet MCP can start it, after
   the maintainer says yes.
3. `python tools/kb_capture_import.py`, then `$P build`. The importer says which reports are new and which changed.
   The text that a capture replaces goes to an `old` folder under `kb/raw/classleads/` (made by the first replacement), so the history stays.
4. **Read what changed.** A report that went from `coming` to `live` can make our code wrong: look at the findings that
   name it (`$P show <n>`). Add a finding for each new thing that a report means for us. **Every new or changed report gets a
   verdict** (a row of `verdicts` in `findings.json`, the maintainer's rule of 2026-12-15 and 2026-12-17): what it changes, the stage when
   judged, and `code-wrong` / `code-right` / `no-code` (with the grep that was run) / `plan` (a coming report that touches our code:
   the change, with `file:line`, ready for its live day) / `watch` (no decision yet). `--check` fails on a coming, maybe or waiting
   report that has no verdict row (a finding does not count), because the tracker below walks the verdicts only. A verdict has the day
   it was judged (`judged`): a post dated before that day does not make the report live, because it was about an earlier change.
5. When a finding is done, set `"state": "done"` and `"done_in": "v4.7.xxx"`. When a log disproves it, set `"dropped"` and
   say why in `evidence`. Do not delete rows: the next reader would find the same thing again.

CI runs `tools/kb_classleads.py --check`. It fails when a page is old, when a finding names a report or a file that does
not exist, when a doctrine quote is not in that decision word for word, or when a draft is in git.

## Shipping a coming change on its live day

The maintainer, 2026-12-17: "Classleads also get implemented so we need ensure we are kept up to date on when so we can change our systems
to what is in achaea in present time."

**How we learn that a report is live.** Two signals, either is enough:

1. its `classlead show` status turns `Finalised` (the next capture, `$P refresh`, shows it, and `kb_capture_import.py` lists it as changed);
2. a post of the Classleads or Changes board names it: `* (207): New ability: OVERLOAD.` under the skill heading. The number in the first
   brackets of a line is the report id. The news watcher (`tools/news_watch.py`, the 15-minute task) holds those posts.

**What then happens by itself.** For each verdict whose stage when judged was `coming`, `maybe` or `waiting`, and which has no `done_in`:

- `news.md` (in the news folder beside the wade analysis) starts with `WENT LIVE: #id skill ability, planned change: ...`, and so do
  the `news_watch.py status` line and the weekly faults page (`tools/wade_faults.py`, one line from `news_watch.weekly_line`);
- `python tools/kb_classleads.py golive` prints the same lines and the pending ones that moved (`MOVED: #id was coming, is rejected`),
  `--check` prints each as a `NOTICE` (never a failure: an unrelated push must not go red for it), and [go-live.md](go-live.md) lists
  them after `build`.

**Who ships it: the PM session.** It owns the list, and a live day is an ordinary release request:

1. Read the report again (`$P show <n>`): the decision can differ from the plan. A `MOVED` line means the plan may be moot.
2. Capture what the plan needs from the game (`/ask-the-game`: `AB <skill>`, the new line), because most plans start with a line that
   no log has. A row with `breaks: true` (the page says "Our code breaks on the live day") is first: it is code that stops working at once.
3. Build the change by the release rules of `CLAUDE.md` (a worktree, tests, a version, the full `ci_local.py`), then set the verdict's
   `done_in` to the version (or to `no change` when the check found nothing to do). That removes it from every list.
4. When the plan closes a finding, set that finding's state too.

**What this does not prove.** A change that went live while the news watcher or the capture did not run shows up late: the tracker is
as current as the last capture or the last post held. The next safe check is the weekly page (`News posts not settled ... Classleads that
went live and are not shipped: N`): N above 0 for a week is a missed day, and the PM session owes a note about it.
