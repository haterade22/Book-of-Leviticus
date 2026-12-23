# The fight corpus (`tools/fight_corpus.py`)

Every combat log in `kb/raw/logs` read whole, every row annotated, filtered by a lens, and turned into the tables that the
analyses and the simulators read. Design, the choice against doing nothing and the stage 2 list: `docs/plans/fight-corpus.md`.

## How it works

| Layer | Where | What |
|---|---|---|
| 1 RAW | `kb/raw/logs/*.txt`, `kb/raw/logs/ours/*.log` | the evidence; only read (a client's line stamp is cut off in memory) |
| 2 ANNOTATION | regenerated, never in git (`--annotate`, `--dump`, `--sqlite`) | one category per row, with side, actor, target, affliction, ability, time, and the `kb_attack_map` grade where it mapped the line; the event stream (version 2 of `kb_events`'s stream) |
| 3 LENS | `kb/sim/corpus_lens.json` | which categories, views and grades are useful, and each table's parameters; versioned data, not code |
| Output | `kb/sim/corpus.json`, `kb/sim/corpus.md` | the fights table, the census, `learned` (coverage, the UNKNOWN queue, candidates for `kb/CONFLICTS.md`) and `derived` (cadence, gives, cure orders, landing-to-eat, kills, intents joined to outcomes, affliction timing impact) |

The parsers it reuses (none is forked): `kb_timing.parse` (the one stamp rule, every client family), `kb_events.stream`
(version-1 events and the game's own affliction messages), `kb_replay.line_class` (the class signs) and the class triggers,
`opponent_model.learn_opponent` / `Learner` / `learned_order` (cure orders and landing-to-eat), `kb_attack_map`'s per-log
map (ability grades). Our recorder's own rows give `sent`, `gmcp` and `tracker` views.

## Commands

```bash
C:/Python314/python.exe -B tools/fight_corpus.py                  # write corpus.json and corpus.md (about 20 s)
C:/Python314/python.exe -B tools/fight_corpus.py --check          # current, and every row keeps the standard (CI: step fight-corpus-test)
C:/Python314/python.exe -B tools/fight_corpus.py --audit          # coverage, lowest logs, UNKNOWN top 20, facts not yet filed
C:/Python314/python.exe -B tools/fight_corpus.py --lens my.json --audit   # try another lens; writes nothing
C:/Python314/python.exe -B tools/fight_corpus.py --fights
C:/Python314/python.exe -B tools/fight_corpus.py --class Serpent --stat cadence     # or --stat gives
C:/Python314/python.exe -B tools/fight_corpus.py --opponent Aegoth --cure-order     # any curer: an opponent of ours or a logger
C:/Python314/python.exe -B tools/fight_corpus.py --annotate Z5cyffxx --unknown     # one fight's UNKNOWN rows
C:/Python314/python.exe -B tools/fight_corpus.py --dump Z5cyffxx --no-prompts      # one fight's events
C:/Python314/python.exe -B tools/fight_corpus.py --sqlite <your path outside git>   # tables fights, annotations, events
```

Fight ids are `kb_timing.load_all`'s: the export id for a client log (`Z5cyffxx`), `ours/<time>_<Opponent>` for a recording.

After new logs are filed (`fightlog_import.py`, `kb_log_import.py`): run the tool, commit both outputs, run `--audit`. If the
pooled landing-to-eat median moved, `sim-sources` names `opponent_model.react.fallback`: check it, then
`tools/check_sim_sources.py --stamp opponent_model.react.fallback --by <you>`.

**The rebase rule.** `corpus.json` and `corpus.md` are generated from every log: any branch that adds a log, changes a rule
input or the lens changes them, so `fight-corpus-test` goes red with the logs added or missing and the reason. Never hand-merge
`corpus.json` or resolve its conflict by hand: take either side, then `python -B tools/fight_corpus.py` (about 20 s), and
commit the result. The same after a rebase onto a main that filed new logs.

## The standard

Every log is read whole, and for each one the corpus says what it holds and what it does not know:

- Every row gets exactly one category from a rule that names its source. A row no rule knows is UNKNOWN: kept, grouped by
  shape (names X, numbers N) and ranked. That queue is the work list: a new rule here, or a game fact for `kb/`.
- A block (shield, rebounding, parry, dodge, reflection, miss, curseward, absorb) is never a cure: it outranks an attack or a
  cure on its row. The kinds mirror `ataxia_BLOCK_LINES` of the blocked-hits work (`017_Affliction_Management.lua`).
- Every fight and every derived number says whose log it came from: OURS or ANOTHER PLAYER. Another player's client echoes
  are `echo`, never game text; their log is evidence of what happened to them, not a rule.
- A system's echo is an INTENT, never noise: ours (`(LEVI)`, `(MNEM)`, `[Limb]`...) and theirs (`[Curing]: EAT MAGNESIUM`,
  `[Zax]: ...`). `derived.intents` joins each one to what the game lines show next (done, refused, blocked, nothing cured)
  and grades it right, wrong or open, per system and decision type (`docs/plans/fight-corpus.md`, "Intent and outcome").
- Every affliction's cost in time is measured, not assumed: `derived.impact`, per affliction, side (the logger, an
  opponent) and grade, with n, and thin under the lens's `impact.thin_n` (the method of foundations.md, "Tempo").
- "Useful" is the lens. Nothing is deleted: a changed lens derives every table again from layers 1 and 2.
- What each log taught: its coverage and UNKNOWN count (`learned.per_log`), and each timing that differs from a simulator's
  input (`learned.conflict_candidates`, filed when its key is in `kb/CONFLICTS.md`).
- Checked: `fight-corpus-test`: `--check` over every log, and the golden log Z5cyffxx end to end (raw row, category, time,
  lens, derived table, the opponent model's input; a new lens re-derives; a block labelled as a cure fails).

## Who reads it

| Reader | What | Since |
|---|---|---|
| `tools/opponent_model.py` `corpus_react` | `derived.react.pooled.median` (the opponents in our recordings, MODEL with n): an opponent's landing-to-eat time when his own logs give fewer than 3 (was ASSUMED 0.2 s) | 2026-12-17 |

## Measures (2026-12-17, the first build)

72 fights (34 OURS, 38 ANOTHER PLAYER; 63 with stamps), 76,486 events (intent rows included), 19 classes seen. Line coverage 69.3% overall
(OURS 61.4%, ANOTHER PLAYER 76.6%; `kb/sim/corpus.md`, "Coverage"); the UNKNOWN queue holds 10,146 shapes in 61,847 rows.
9 cadence candidates for `kb/CONFLICTS.md`, none filed. Numbers from `corpus.json` of that build; a rebuild replaces them
there, not here.
