# The simulators, and how they stay in step with the knowledge base

The maintainer, 2026-12-16: "Ensure that we are updating our simulation with everything we learned and keep ongoing
and audit it."

## The simulators

| Simulator | Engine and inputs | Output |
|---|---|---|
| Forward (asthma + weariness boards) | `tools/sim/forward.lua` (FROZEN: its bytes feed the page's hash), driven by `tools/kb_sim.py` (`BASE_ENV`, `SWEEP`) | `kb/sim/forward.md`, `forward.json` |
| Whole fight | `tools/sim/victim.lua`, `attackers.lua`, `fight.lua`, driven by `tools/theorycraft.py` | a run on the console |
| Its rules | `kb/sim/rules_hand.json` (by hand) and the rules `tools/kb_rules.py` reads from `clocks.json`, `afflictions.json`, `venoms.yaml` and the priorities | `kb/sim/rules.json`, `rules.md` |
| The Serpent census | `tools/kb_events.py` on the four frozen Serpent logs | `kb/sim/events.*` |
| Parry | `tools/parry_sim.py` (`ROUTES`, `PARRY_LAG_S`) | a run on the console |
| The learned opponent | `tools/opponent_model.py`, class `Opponent` and `build_opponent_spec` | a run on the console |
| The fight corpus (an input, no simulator) | `tools/fight_corpus.py` over every log in `kb/raw/logs`, through the lens `kb/sim/corpus_lens.json`; read by `opponent_model.corpus_react` (`.claude/projects/fight-corpus/README.md`) | `kb/sim/corpus.json`, `corpus.md` |
| Group truelock | `tools/sim/group/group_sim.py` with `group.lua` (a policy attacker of `fight.lua`: N allies and our seat) and the REAL engine `ataxia/012_Group_Lock_Engine.lua`; numbers in `tools/sim/group/params.json` (not yet registered in the gate) | a truelock and kill table on the console (`.claude/projects/group-lock/README.md`, "The simulation") |
| Bard forks | `tools/sim/bard/bard_sim.py`, its numbers in `tools/sim/bard/params.json` (rows `bard_sim.*` of the gate, registered by anchor: the scan does not read this folder) and victims in `victims.json`; the victim cures by `kb/sim/rules.json`; test `tools/test_bard_sim.py` | a kill and truelock table and a fork win table on the console (`.claude/classes/bard.md`, "Adaptive offense") |
| Apostate forks | `tools/sim/apostate/apostate_sim.py`, its numbers in `tools/sim/apostate/params.json` (rows `apostate_sim.*`, registered by anchor) and victims in `victims.json` (the Runewarden row calibrated to the Arcturus log: `--calibrate`); the forks read a belief built from the lines we would see, never the true state; `--stress` is the 120 s run with no landing lines; `--group RATE` adds allies' venoms (forks `group_now`, `group`); `shipped` ports 015 after phase 2, and the phase 3 forks (`probe_only`, `loop_only`, `para_only`, `para_rev`, `fork`, `fork_para`) add the asthma check, the LOCK/MENTAL loop and DEMON CORRUPT (`corrupt_affs`, an ASSUMPTION); the finish forks (`fin_today` = v4.7.745, `fin_block` and `grp_block` = what ships, `fin_elim` and others) put SHRIVEL, TRAMPLE, BEHEAD or ELIMINATE after the lock, `--order` gives him another cure order; test `tools/test_apostate_sim.py` | a kill and truelock table per seed set on the console (`.claude/classes/apostate.md`, "Adaptive offense", "Phase 3" and "The finish") |

**Pair across herbs in every class simulator (2026-12-18).** `tools/sim/pair_rule.py` cuts the REAL rule out of
`affliction_tracking_core/007` and loads it into a simulator's Lua runtime; the class code asks the rule only when it is loaded,
so `--pair 0` is the round before it and `--pair 1` the round that ships. `shaman_sim.py` and `psion_sim.py` take `--pair`,
`--order` (the five cure orders of `serpent_sim.py`) and `--phi-uniform`; `pariah_sim.py` takes `--knob pairHerbs=0|1` and the
same orders as `--knob order=`. The classes where the rule lost were measured with a patch that is not kept in git: the numbers
are in `kb/mechanics/foundations.md`, "The census of the other classes".

The bars of the whole-fight engine are frozen in `tools/sim/gates_whole.json`. A change to that file or to `forward.lua`
needs the maintainer's written word.

## The gate: `sim-sources`

`tools/check_sim_sources.py` (CI step `sim-sources`, quick tier; tests `tools/test_check_sim_sources.py`). Its ledger is
`tools/sim/sources.json`.

- **Every parameter names its kb source.** A rule of `rules_hand.json` names it in its own `source` (a path, then `:` and
  lines, or a JSON key). A constant of a simulator file has an entry in the ledger: its site, an anchor (text with its
  value, so a changed value breaks it) and its sources. A source counts as kb under `kb/`, `.claude/classes/` and
  `.claude/projects/`. Code is hashed too, but it is no kb source.
- **A model choice says why.** A rule tagged ASSUMED, WIKI or PLAYER with alternatives is one by its tag (its note is the
  reason). Any other parameter with no kb source needs `model` (a constant) or `rule_model` (a rule) in the ledger.
- **A changed passage fails.** The ledger keeps the hash of each parameter's cited passages, and for a rule its value and
  source text, from its last review. A changed line, a line that moved because text went in above it, or a changed value
  fails as CHANGED and names the parameter. The scan of the simulator files fails a new constant with no entry (UNLISTED).
- **Not covered:** the rules `kb_rules.py` generates (418 on 2026-12-16; step `rules` keeps them current from their
  input files), literals inside a function that no entry names, and a NEW fact in a passage that no parameter cites yet.
  The last one is what the weekly audit below is for.

After a re-check: correct the parameter if the passage now says something else (a fact, its source line, its
alternatives), then record the review:

```bash
C:/Python314/python.exe -B tools/check_sim_sources.py --stamp <id> [<id> ...] --by <you>
C:/Python314/python.exe -B tools/check_sim_sources.py --list      # every parameter, its class, its sources
```

## The recurring audit

| Who | What | When |
|---|---|---|
| Any session whose change fails `sim-sources` | re-checks the named parameter against its passage, corrects it, regenerates (`kb_rules.py`, and `kb_sim.py` when a `BASE_ENV` or `SWEEP` value moved), stamps it | at the failure, before the push |
| The PM session | the weekly audit: (1) run the gate; (2) list the facts filed since the last audit, `git log --since=<last audit> --stat -- kb .claude/classes .claude/projects` and the new rows of `kb/CONFLICTS.md`; (3) for each, name the simulator site it touches (a rule, a constant, the frozen `forward.lua`) or "none"; (4) change and cite each one, or write the frozen-file change for the maintainer; (5) record the run | weekly, inside the repeat read (`docs/processes.md`, rows `repeats-read` and `sim-audit`, which shows a missed week): the first is due 2026-12-23. Debate A's checkpoint reads of 2026-12-30 and 2027-01-06 (its FINAL, section 8) are two of these |

The record of step 5:

```bash
C:/Python314/python.exe -B tools/repeats.py run --control sim-audit --result pass --detail "sim-sources OK; <n> new facts, <n> sites changed"
```

## The audit of 2026-12-16

Each fact learned that day, the simulator site that held the old belief, and what changed. Sources are the kb pages named;
facts 1 to 3 came to main with v4.7.707. The re-check after it (same day): 8 parameters failed as CHANGED. Real text
changes, values kept: `ssc.phi` and `kb_sim.BASE_ENV.phi` (item 6 now "looks random", the aurum rows withdrawn; 0.6 stays,
the count is open), `ssc.smoke_pick` (CONFLICTS #107 now says V3 splits a smoke by pipe). Line shifts: `channel.eat.lungs_items`
(:33 to :35), the parry lag (:151-154 to :161-164). Citations too wide: `attack.impulse.suggestions` (a whole code file, now
`002_Serpent_Offense.lua:223-227`), `defence.shield.cost` (the whole generated `rules.json`, now no source: a model choice by
its tag).

| Fact | Site | Wrong? | Change |
|---|---|---|---|
| 1. An herb eat cures a RANDOM held affliction of its herb (`kb/afflictions/README.md` section 3, CONFLICTS #107) | rule `ssc.phi` = 0.6 (foundations.md item 6); `victim.lua` `V.pickEat`; frozen `forward.lua` `M.pickEat` (:132); `kb_sim.py` `BASE_ENV.phi` | Contested, not refuted: the two-affliction counts (16 of 27, 17 of 31) cannot tell 0.6 from 1/2 | Alternative `uniform` in `ssc.phi`, `V.pickEat`, `theorycraft --phi uniform`. `forward.lua` cannot run it (frozen) |
| 2. A smoke splits by pipe, then evenly (UNVERIFIED); a salve keeps its order | `victim.lua` `V.target`: a smoke took the top priority | Unknown | New rule `ssc.smoke_pick` (ASSUMED, alternative `pipe`), `V.pickSmoke`, `theorycraft --smoke-pick pipe` |
| 3. An apply works while paralysed (`cure-channels.md`, OURS 4 of 53 windows) | `channel.salve.blocked_by` = slickness only; `opponent_model` reads the same table | No | none |
| 4. Every class can ENVENOM curare and euphorbia (`kb/raw/abadmin/weaponry_envenom_1467.txt`) | `parry_sim.py` bypass share (ASSUMED 0.3) | No; the share stays unmeasured | the reason now names it |
| 5. Confusion doubles equilibrium recovery (`kb/afflictions/database.md`:277) | `victim.lua` shield and class-cure equilibrium | Yes | rule `aff.confusion.eq` (READ, 2.0), `V.eqCost` |
| 6. Parry lag median 0.14 s, p90 1.22 s (opponent-model README, "The parry lag, measured") | `parry_sim.py` default lag 0 | Yes | default = the median in swings; `--scenarios` runs no lag and the p90 |
| 7. The bash curing audit (priority followed in 1,235 of 1,442 eats) | rule `ssc.order` | Not in kb (a handover file, UNCHECKED) | none until it is filed |
| 8. The Bard route: Sunset = head + adjacent arm | `parry_sim.py` `ROUTES` had no Bard | Missing | `ROUTES["Bard"]` = head, left arm |
| Found by the gate: the game's EKANELIA list (`raw/logs/ours/2026-11-23_083421_Xylarys.log`:2911-2921) | rules `reaction.monkshood`, `reaction.loki` were ASSUMED; kalmia and aconite missing | Yes | both READ; `reaction.kalmia`, `reaction.aconite` added |
| Found by the gate: moved lines | `class.dagaz` (:174 is now the Bard), `label.true`, `defence.shield.while_paralysed`, `focus.order` (no kb source), `parry_sim` Runewarden route (runewarden.md :766 moved) | Yes | sources corrected |
