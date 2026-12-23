# The fight corpus

The maintainer, 2026-12-17: "these logs should be stored and converted to something more effective and efficient to analyze
for us and used to improve our simulation system", and later the same day: "analyze these logs from all sides and
categories... Check each log fully, annotate everything we can possibly learn from it and then create a system that removes
the fluff or useless data and only analyzes the useful one. Useful may change to us so we can always go back and re
analyze it." Also: "these players only know what they know and YOU may know more": a top player's log is evidence of what
happened, not a rulebook.

How to use it: `.claude/projects/fight-corpus/README.md`. Code: `tools/fight_corpus.py`; tests `tools/test_fight_corpus.py`.

## The choice

| Option | What it gives | Cost | Verdict |
|---|---|---|---|
| Do nothing | Each tool keeps its own parser (kb_timing, kb_events on 4 Serpent logs, opponent_model on our recordings only, kb_attack_map). Client logs never reach the opponent model; simulator inputs stay hand-set | none now; every new analysis re-parses the raw text its own way | rejected: the ask is the opposite |
| Lighter: a manifest only | One table of fights (logger, classes, result) | small | rejected: no event, no timing, nothing a simulator can read |
| A stored event database in git (SQLite or JSONL per fight) | Everything queryable without a parse | 76,486 events (several MB of JSONL) that change with every rule change: a large diff for each improvement of a rule, a second copy of 17 MB of evidence | rejected for git; kept as `--sqlite <path>` for ad hoc SQL outside git |
| **Chosen: three layers, regenerated** | Raw logs (evidence) -> annotation of every row by cited rules -> a declarative lens -> small derived tables in git | about 20 s to rebuild everything; the derived tables (`kb/sim/corpus.json`, about 390 KB, and `corpus.md`) are checked in CI | chosen |

The stream extends `tools/kb_events.py`'s version 1 (every field keeps its meaning) instead of a second format: version 1
already carries side, kind, name, args, view and row, and needed only `actor`, new kinds and new views. kb_events itself is
untouched (its frozen census of the four Serpent logs is a gate of its own). What would change the choice: a rebuild that
takes minutes (then cache the annotations outside git), or a consumer that needs the events in git (then JSONL per fight).

## The three layers

1. **RAW** `kb/raw/logs`: kept for ever, never edited. The corpus reads every `*.txt` and `ours/*.log` that
   `kb_timing.load_all` reads; a client's line stamp is cut off in memory only (`prepare`).
2. **ANNOTATION**: every row of every log gets one category, with side, actor, target, affliction, ability, time and, where
   `tools/kb_attack_map.py` mapped the line, its ability grade. Categories (`CATEGORIES`): block, death, kill,
   attack-other, attack-self, hypnosis, cure-other, cure-self, aff-gain, aff-loss, venom, pet, defence, refused, balance,
   health, tracker, command-other, intent, prompt, command, note, chat, echo, system, movement, blank, UNKNOWN. The rules cite
   their sources: the class triggers (`src_new/.../determine_class/*.lua`), the cure triggers (`opponent_model.UNIVERSAL_LINES`),
   the game's own messages (`kb/afflictions/afflictions.json` through `kb_events`), the block lines of `ataxia_BLOCK_LINES`
   (branch blocked-hits), `kb_timing.OWN_COSTS`, and the row shapes counted over the logs. UNKNOWN rows are kept: grouped by
   shape and ranked, they are the learning queue.
3. **LENS** `kb/sim/corpus_lens.json`: which categories, views and grades are useful, and each table's parameters. It is data,
   versioned, and its hash is in `corpus.json`. `--lens <file>` derives everything through another lens without writing;
   nothing is imported again.

The derived tables (`corpus.json` `derived`): attack cadence per class (who, view, grade), what an attack on the logger gives,
each curer's order and landing-to-eat time (opponent_model's `learn_opponent` and `Learner`, not a fork), the pooled
landing-to-eat time, and the kills. `learned`: coverage per log and per grade, the UNKNOWN queue, and the candidates for
`kb/CONFLICTS.md`.

## Intent and outcome

The maintainer, 2026-12-17: a system's echo "can be useful to understand what they were trying to do in that situation, was
it right? Wrong? Is there a better way?" So a tagged client echo is never noise: it is an INTENT row (`intent_of`), with
its system (the tag: our `(LEVI)`, `(MNEM)`, `[Limb]`, `[TREE]`, `[LOCK]`; another player's `[Curing]`, `[Zax]`, `[AFF]`)
and a type from its words: `cure:<channel>`, tree, escape, route, priority, class, limb, defence, belief, other. The game's
`[System]: Running queued ...` is game text, not an intent. Our recorder's sent attacks are intents too (type `action`).

`derived.intents` joins each intent to the game lines of the next `intent.window_s` seconds (lens): done, refused,
blocked, died, not done, and for an eat, focus or tree "nothing cured" (no affliction lost in its packet). Graded right
(done and did something), wrong (refused, or nothing cured) or open, per owner (ours / theirs), system and type. The lens's
`intent.types` choose what is graded; the rest are counted as "not graded", never dropped. Better-option needs the state
of the moment and a model of the alternatives: stage 2.

## Affliction timing impact

The maintainer, 2026-12-17: "the impact to timing due to conditions like clumsiness, paralysis, etc. How does it impact
them and us." `derived.impact` generalises `kb/mechanics/foundations.md`, "Tempo: what a delay buys" (Claes, paralysed at
the balance recovery: 0.91 s median to the next attack against 0.00 s, MEASURED): for every recovery (balance,
equilibrium, eat, smoke, salve, sip, focus, tree) the gap to the next action it frees, with each affliction on the board at
the recovery and without (n, median, mean, p90). Side `self` is the logger (the client's board through
`kb_replay.read_terms`, our recorder's GMCP); side `opponent` is an opponent in our recordings, his attack gaps split by our
tracker's belief (a belief, not a fact). Rows with fewer than `impact.thin_n` samples are marked thin. Refusal and miss
lines are counted per grade. This is a simulator input (the cost of an affliction in seconds) and a fight-review input.
First build: paralysis at the balance recovery +0.73 s median (n=47, ANOTHER PLAYER: the direction of foundations.md's
0.91 s); anorexia at the eat recovery +1.33 s (n=8); paralysis at the smoke recovery +3.03 s (n=28).

## The standard

Every log is read whole. For each log the corpus must say:

- **Every row has exactly one category**, from a rule that names its source. A row no rule knows is UNKNOWN and stays in the
  queue; it is never dropped and never guessed.
- **A block is never a cure.** A shield, rebounding, parry, dodge, reflection, miss, curseward or absorb line is a block,
  and outranks an attack or a cure on the same row (the blocked-hits rule; `validate` fails otherwise, and a test proves it).
- **Whose log it is**: OURS or ANOTHER PLAYER on every fight and every derived number. Another player's log shows what
  happened to them; their client's echoes are never game text (they are `echo`).
- **What we learned**: its coverage, its UNKNOWN rows (and the shapes seen only in it), and each timing that differs from a
  number a simulator holds, as a candidate for `kb/CONFLICTS.md` (filed when its key is in that file).
- **Useful is a lens**, never a deletion: a changed lens re-derives everything from layers 1 and 2.
- **Current**: `fight-corpus-test` fails when a table differs from what the logs and the lens give, or a row breaks the
  standard (the same check as `fight_corpus.py --check`), and it runs the golden log end to end. The separate step
  `fight-corpus` was folded into it on 2026-12-21: both parsed every log.

## The bridge to the simulators (stage 1)

`opponent_model.corpus_react` reads `derived.react.pooled.median`: an opponent whose own logs give fewer than 3 landing-to-eat
values is modelled with the corpus median of the OPPONENTS in our recordings, a MODEL value with its n, instead of the ASSUMED
0.2 s. The pool is the lens's `react.pool` (lens version 2: `opponent OURS` only). The loggers' own curing is reported beside
it and not pooled: it was 97 of the first build's 109 values, mostly scripted curers near 0.15 s, while the value stands in
for an unknown opponent (tier-2 review, 2026-12-17, MEDIUM 2). Values under the lens's `react.min_s` (0.02 s: an eat in the
same packet as the landing) are dropped from every part. Lens version 2: n=11, median 1.60 s, p90 94.4 s (a thin pool with
outliers; stage 2, item 6). The ledger entry `opponent_model.react.fallback` cites the median, so a new median fails
`sim-sources` until reviewed.

What moved (`opponent_model` over all 26 recordings, 20 seeds), the replay column of the summary:

| Opponent | ASSUMED 0.2 s | Commit 91b5fde32 (all curers, 0.15 s) | Lens 2 (opponents, 1.60 s) |
|---|---|---|---|
| Proficy (Infernal) | 55.55 s, 2 of 20 seeds | 47.61 s, 2 of 20 | 11.9 s, 20 of 20 |
| Vrox | 11.9 s, 20 of 20 | 11.9 s, 20 of 20 | 7.94 s, 20 of 20 |

A slower modelled opponent is locked sooner: this number rests on 11 values and moves the replay a lot. Treat it as a
MODEL until more recordings of opponents curing are filed.

## The audit, ongoing

`python -B tools/fight_corpus.py --audit` prints coverage, the lowest logs, the UNKNOWN queue's top 20 and the facts not yet
filed. Proposed schedule (not installed; the PM installs it): run `--audit` in the existing nightly PM task right after
`fightlog_import.py` and `kb_log_import.py`, and on each import of new logs; the PM session files the top UNKNOWN shapes
(a rule here or a kb fact) and the open candidates. Owner: the PM session.

## Stage 2

1. The UNKNOWN queue: write rules for its top shapes (third-person affliction lines such as "Horror overcomes X's face",
   another person's attack on a third person, denizen attacks, ambient lines such as caravans and weather) until OURS
   coverage passes ANOTHER PLAYER's.
2. Abilities from `kb_attack_map` instead of the trigger-pattern labels, once its grades reach MEDIUM for most lines.
3. Timings for the 9 logs with no stamp (the eight 2026-12-16 pastes and o6UKnyyy): their prompts carry none, so only row
   order is possible; ask the senders for exports with timestamps on.
4. More bridges: `group_sim.period` MODEL values (Depthswalker, Bard, Psion, Monk, Infernal) from the corpus cadence; the
   Pariah `TRACE_GAP`; `parry_sim.DEFAULT_CLOCK`; the whole-fight engine's victim clocks from the corpus curers. Each one
   moves a simulator result: report it before and after.
5. The opponent model on ANOTHER PLAYER's logs as opponents (their attackers' cures as seen by the logger).
6. The landing-to-eat outliers of `opponent OURS` (max 170 s): a cap or a cause.
7. Intent: grade better-option (the state at the decision and the alternatives the model offers); file the decision-log
   rows (`why`, `tools/decision_import.py`) and join them; read our recorder's sent actions against the class's own
   landing lines (most classes have no first-person attack line in `OWN_COSTS`, so their sends stay "not done").
8. Impact: the `them` side from client logs (Mystor's target board, Nikita's `[x]` tracker) and an opponent's cure clocks
   by his afflictions; feed the cost per affliction into `tools/sim/victim.lua`'s clocks (a frozen-gate check first).
9. kb/raw/logs/README.md still says "No parser takes them" for the six 2026-12-16 pastes: the corpus now reads them in row
   order. That file is under kb/raw (evidence), so the PM decides how to correct it.
