# Root causes: the logout save and the ids in the player database, 2026-12-21

For the next refresh of the checklists. Found by the log review of 2026-12-21 (v4.7.798 loaded) and checked by a second reader with Mudlet 5.1.2's own registration code. The first
fault can lose a player's data, the second can stop a reader of ours without a word. No loss was shown in a log: on 2026-12-20 the last hunt had saved 15 s before.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The logout save (`001_Save_Load_Settings.lua`) was a ONE-SHOT handler. Each reimport added one, so the first logout saved N + 1 times (OURS: 6 saves in 2.2 s on 2026-12-21, 8 on 2026-12-14 and 2026-12-15), and every later disconnect of that Mudlet session saved nothing (2026-12-20, 13:15:17) | The third argument looks like "once per logout". Mudlet finds a handler again by its name, but it wraps a one-shot in a new closure, which has none. Our mock keeps every handler and knows no one-shot, and no test raised the event | Registered by name, with no third argument. Test: `test_settings.lua`, "the logout save runs once at each disconnect", with Mudlet's rules in `src_new/tests/mudlet_events.lua` |
| 2 | MEDIUM | The repeats also made the `.bak` a copy of the file: after two saves in a row both hold the same data, so there was one generation of settings and not two | The rotation is right for one save; nobody counted the saves | The same fix |
| 3 | LOW | A link that dropped before the game had named the character raised an error in the "Nap time" line, after the save | The line read `gmcp.Char.Name.name` with only `gmcp` checked | The guard, and the second test of the same block |
| 4 | MEDIUM | The player database saved one highlight trigger id for each player: 2,523 of them, 56 KB in every save. The login of the next session killed whatever had those numbers then. No dead trigger was seen: the triggers made at load have lower numbers than the saved ones today (about 2,549 to 2,584, saved from 2,718 up) | The comment at the end of `ataxia_ndb/004` names the hazard for a handler id, and nobody asked it of the table 100 lines above. Check 3 of `tools/check_orphans.py` read plain fields of `ataxia` and `ataxiaBasher` only: not `ataxiaNDB`, not `[who] =` | `ndbData` leaves them out of the file and drops them at the load. Check 3 reads all three tables, an index and `X = X or ...`. Tests: "the name database keeps no trigger, timer or stopwatch id", `tools/test_check_orphans.py` |
| 5 | LOW | Found with it by the wider check: `_honoursQueueTimer` and `_refreshPollTimer`. The first is also a latch: a save in its 2 s would have stopped the automatic honours for every later session. And a stopwatch id (`_watcher`, 4 in the live file) that started another system's stopwatch and that nothing read | The same | The same list; the stopwatch is deleted |

## What to ask in a review

- **Three tables are saved whole: `ataxia`, `ataxiaBasher` and `ataxiaNDB`.** An id under any of them needs an answer, in every form of assignment.

- **A handler that a script registers when it loads: what does the second load do, and what does the second event do?** One-shot, closure and name give three different answers.
- **Raise the event twice in the test.** Once proves only the first time.
- **A one-shot is right inside a function** that waits for one event and keeps the id (the Setup Wizard's earring fill, `misc_scripts/020`; the double click of `extra_code/001`). Those two are the
  only other one-shots in `src_new`, and neither is at file scope.

## Looked at and left

- `affliction_tracking_core/008_V3_Integration.lua` and `misc_scripts/021_Auto_Update.lua` (`sysLoadEvent`) register a closure at load and keep no id, so a reimport adds one. The first repeats a reset,
  the second a check for a second package: both give the same result however often they run.
