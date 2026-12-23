# ADR-004: A local task ledger that reads the chats, not a list the model keeps

**Status:** Accepted (the tool is built and tested; installation of its hooks and its Windows task waits for the maintainer)
**Date:** 2026-12-18
**Decision by:** the maintainer's request of 2026-12-18 ("never lose context or memory, never forget a task"), with the displacement rules
he added at 12:21 the same day

## Context

Work is lost between chats. A compaction drops the list, a new chat starts empty, and a big push (the all-classes work of 2026-12-17) pushes
older requests out of sight: three requests of 2026-12-16 and one of 2026-12-10 were on no list that would bring them back. A list that a
model writes fails the same way as the memory it replaces: TAOM's own ledger missed 13 of the maintainer's messages because the model had to
remember to write each one. The maintainer asked for a system that runs on this machine, does not depend on one AI model, and does not rely on
a person or a model to do the capture.

## Options compared

| Option | Capture without a model | Survives compaction and a new chat | Catches the displaced task | Cost | Verdict |
|---|---|---|---|---|---|
| Do nothing (the hand-kept memory file `open-tasks.md`) | no | only when the model updated it | no | none | the failure that happened |
| The chat tool's own to-do list | no | not across chats | no | none | wrong scope |
| TAOM's shared board ledger | no: written by the model | yes | no | a second owner and a shared file | not used: the same failure, and another project's data |
| GitHub issues | no | yes | no | needs a model or a person to open each | too slow for each message; used only for audit findings |
| A program that reads the transcripts, plus a verdict that a hook forces, plus an audit outside the chat | yes | yes (the hook prints the brief) | yes (the guard and the audit) | one tool, about 3,000 lines, a Windows task | chosen |

## Decision

1. `tools/task_ledger.py` reads the Claude Code transcripts and writes every typed message as a row itself. A model gives only a verdict.
2. A Stop hook blocks the end of a chat while a message of that chat has no verdict. A SessionStart hook prints the open work after a
   compaction, a resume, a clear or a start. Both fail open: a broken hook must never block the chat.
3. The ledger is an append-only event log on `D:` with a dated backup on `C:`. The state is computed by replay, so a bug in a view cannot
   corrupt the data. His words stay out of git.
4. Displacement is a refusal in the tool, not a reminder: a new P0/P1 task or a program is refused until each older open task has a decision
   (keep, finish, park with a date and what it waits for). A parked task returns by its date with no job. The oldest open tasks always have a
   place in the brief.
5. The check is outside the chat: a 30-minute audit with no model, a board page, one GitHub issue for a finding older than a day, and a second
   age check in `tools/check_processes.py` that does not trust the audit.
6. Other AI tools: the readers are an adapter table. An adapter is added only where his typing exists locally and can be told apart from the
   messages our own tools send. None qualifies today except Claude (see `docs/reference/task-ledger.md`). `note` covers the rest.

## Consequences

- Capture no longer depends on anyone remembering. The cost moves to the verdict: each message needs one, and the stop hook enforces it.
- A message can wait at most until the end of its chat for a verdict; a message without any is a finding within 2 hours.
- The tool depends on the transcript format of Claude Code. A change of that format shows as an input gap (the newest typed message in the
  transcripts is newer than the newest in the ledger) in the audit, not as silence.
- The ledger holds private text: it is outside git, redacted for secrets, and the board shows at most 100 characters of a message.

## What would change this

- Claude Code keeps no transcripts, or changes the row shapes so the input gap is permanent: replace the reader.
- Another tool offers a local, interactive history with an origin flag that tells his typing from tool prompts: add its adapter.
- Over a month the stop hook is escaped or fails open more often than it holds: move the check to the audit alone.
- The verdict costs more of his time than the misses it prevents (measure: verdicts per day against findings per week): relax the guard to a warning.

## Not proven when this was written

The hooks and the Windows task are not installed. A real compaction, a real GitHub issue and the 07:50 `check_processes.py` rows have not run
against the installed system. The record of what was run is in the report of the build and in `docs/reference/task-ledger.md`, "What is not
proven".
