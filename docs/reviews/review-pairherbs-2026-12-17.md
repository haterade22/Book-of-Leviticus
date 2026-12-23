# Review: pair across herbs (commit c4c9736d2, branch pair-herbs), 2026-12-17

Tier 1: the change touches the shared core (`affliction_tracking_core/007`) and the Serpent and Apostate offences. One
Opus reviewer, read-only. One blind outside pass first (Gemini `gemini-4-neon-high`, 568 s; its packet held the commit and the
maintainer's words, with no suspect list). Every claim it made was checked at its line; the section "Outside pass" gives the
result for each. Nothing here ran in Mudlet.

**Verdict: FIX FIRST.** Finding 1: the maintainer's lost round still ships. Finding 2: the rule drops the FITNESS
blocker. Finding 6: the branch does not merge onto main.

## Commands run in this review

| Command | Result row |
|---|---|
| `tools/run_lua_tests.py src_new/tests/test_pair_herbs.lua` | `Passed: 11  Failed: 0  Total: 11` |
| `tools/run_lua_tests.py src_new/tests/test_serpent_spar_fixes.lua` | `Passed: 248  Failed: 0  Total: 248` |
| `tools/run_lua_tests.py src_new/tests/test_serpent_adaptive.lua` | `Passed: 34  Failed: 0  Total: 34` |
| `tools/run_lua_tests.py src_new/tests/test_serpent_kill_routes.lua` | `Passed: 36  Failed: 0  Total: 36` |
| `tools/test_check_herb_pairs.py` | `Ran 5 tests ... OK` |
| `tools/check_herb_pairs.py --check` | `19 static pairs (buffer 1, cross 14, paralysis 3, same 1); 0 coin toss, 0 exempt: OK` |
| `serpent_sim.py --fork zzad --victim alchemist --seeds 200 --where in --set phi_uniform=1 --order kelp-first --set pair=0` / `pair=2` | `98%  28.6` / `96%  37.1` (MODEL, UNCHECKED) |
| the same with `--trace --seed 3`, kelp-first and bloodroot-last | traces quoted in finding 3 |
| a probe test of the real 007 + 001 (a scratch folder `<tmp>`, deleted) | `PROBE1 gecko soak`, `PROBE2 true buffer`, `PROBE3 true buffer` (cases below) |
| a probe of the gate on three literal pairs (a scratch folder `<tmp>`, deleted) | `dstab Bob kalmia xentio`: exit 0, `buffer 1` |
| `git merge-tree --write-tree --name-only HEAD origin/main` | `CONFLICT (content)` in `serpent/009_Kill_Routes.lua` and `serpent/002_Serpent_Offense.lua` |

## Findings, ranked

### 1. HIGH: the rule works in one direction only, so the lost round `kalmia xentio` still ships (and `impatience + stupid`)

`src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua:265`:

```lua
    if not ataxia_PAIR_LOCK[second] then return true, "buffer" end
```

Only the SECOND piece is tested for being a lock piece. After the DSTAB the target holds the same pair whichever slot carried
which venom. So `{asthma, clumsiness}` is refused as `xentio kalmia` and allowed as `kalmia xentio` (probe:
`ataxia_herbPairOk("asthma", "clumsiness")` = `true buffer`; `("impatience", "stupidity")` = `true buffer`).

- **Serpent, CONFIRMED by a passing test:** `src_new/tests/test_serpent_spar_fixes.lua:1132-1133` still assert
  `{ "Druid", "kalmia xentio" }` and `{ "Sentinel", "kalmia xentio" }` with paralysis up. Kalmia is their class venom
  (`serpent/002:1155-1156`), and xentio is then a "buffer". That is the exact round the maintainer lost to and named. Outdoors
  xentio also beats darkshade (a buffer outranks a cross pick), against "I would've rather of done darkshade and kalmia".
  Druid and Sentinel are FITNESS classes too (`kb/afflictions/class-cures.md:42`), and weariness never goes.
- **Serpent, PLAUSIBLE (read, not run):** `complete_truelock` and `complete_hardlock` set `v1 = "kalmia"` as a literal and then
  call `pickVenom(v1)`. Against a class that clumsiness affects, with clumsiness missing, the round is `kalmia xentio`.
- **Apostate, CONFIRMED by a passing test:** `test_pair_herbs.lua`, "the mental flood": `selectSecondaryCurseMental("impatience")`
  is `stupid`, which pairs impatience with stupidity on goldenseal.
- **Against the ruling of 2026-11-08** (`.claude/classes/serpent.md:154`): "Sending Asthma Weariness you now have to try and
  figure out if they have asthma or weariness when they eat kelp." The rule now calls `kalmia vernalius` a sanctioned buffer
  (Blademaster, Magi and Sylvan rows `test_serpent_spar_fixes.lua:1114-1126`; the Apostate's `asthma -> weariness`). The
  comment at `serpent/002` `pickVenomRelapse` says "kalmia + vernalius was one kelp eat's coin toss", but the rule still sends it.
- **The docs say the opposite.** `kb/mechanics/foundations.md` "Pair across herbs": "Asthma beside clumsiness, impatience beside
  stupidity: one eat decides which stays." The commit message and the new `.claude/AGENTS.md` entry call the lost round fixed.

The builder allowed "a buffer beside a lock piece" because of the simulator: the first draft (`--set pair=3`) fell from 88% to
44% against a victim who eats kelp first (MODEL, UNCHECKED). But `pair=3` changed two things at once: it dropped the soak
pass, and it put a cross pick before a buffer everywhere, the non-lock stack `xentio + vernalius` included. So it did not test
the variant that the maintainer's words describe: refuse a lock piece beside any other piece of its herb, in either slot; keep
the non-lock stack; keep the soak pass.

**Correction:** make `ataxia_herbPairOk` symmetric: refuse when either piece is a lock piece and both share a herb, and keep the
"fitness" exception. Make the same change in `tools/check_herb_pairs.py:117`, `tools/sim/serpent/serpent.lua` `pairOk` and
`tools/sim/apostate/apostate_sim.py` `pair_ok`. Update the Druid, Sentinel, Magi, Sylvan and Blademaster rows and the mental
test. Then simulate the symmetric variant on all five orders. If it loses against victims who eat kelp first, take the numbers
to the maintainer (the PM board). Two dated rulings say the opposite, so it must not ship silently. **Failing test:**
`ataxia_herbPairOk("asthma", "clumsiness")` is false, and Druid with paralysis up does not get `kalmia xentio`.

### 2. HIGH: against a FITNESS class the soak pass drops the weariness blocker, and the Monk specs miss the exception

`007:308-310`:

```lua
            if kind == "paralysis" or kind == "fitness" then return c, kind end
            ...
                if ataxia_herbOf(a) and firstAff and before(a, firstAff) == true then return c, "soak" end
```

- **CONFIRMED at the rule:** `ataxia_pairPick("asthma", { "vernalius", "gecko" }, ..., { fitness = true })` with our priorities
  returns `gecko soak` (probe PROBE1). The "fitness" kind covers only weariness first and asthma second. With asthma first,
  weariness is a mere "buffer", and pass 1 takes any bloodroot piece ahead of it (our priorities: slickness 3, asthma 7, from
  `001_Default_Curing_Prios.lua`). **Path, PLAUSIBLE:** the old group chain (`serpent/002:1424`
  `add(not haveAff_tactical("slickness"), "gecko")`, which is unconditional since the chain was flattened) and `engineVenom`
  give `kalmia gecko` where `kalmia vernalius` went before. The changed assertion at `test_serpent_spar_fixes.lua:1227` is that
  round, with no class set. Against a knight, Monk, Blademaster, Druid or Sentinel, FITNESS then cures the asthma
  (`kb/afflictions/class-cures.md:42`). That breaks the maintainer's "vs knights weariness before asthma" (2026-12-16).
- **The Monk specs, CONFIRMED by reading:** `ataxia/012_Group_Lock_Engine.lua:676` `G.FITNESS` (Serpent `pairOpts`, `serpent/002:1200`)
  and `apostate/015:841` `apostate.FITNESS_CLASSES` list Monk but not Shikudo or Tekura. `ataxia_targetClass()` returns the
  detector's spec (`ataxia/014_Opponent_Model.lua:91` already folds `shikudo`/`tekura` into `monk` for this reason). So the
  Apostate against a Shikudo refuses `weariness -> asthma` and sends impatience, where it sent asthma before. A Serpent against a
  Tekura outdoors sends `vernalius darkshade` where it sent `vernalius kalmia` before.
- **Untested:** neither `test_serpent_spar_fixes.lua`'s class rows nor `test_serpent_adaptive.lua` load `012` before those rows
  run, so `pairOpts().fitness` is false there. The Monk row `vernalius kalmia` passes through the fallback (finding 7), not through
  the exception (PLAUSIBLE).
- **A related case** (PLAUSIBLE, narrow): `ataxia_herbOf("slickness")` is bloodroot. But slickness is cured first by SMOKE
  valerian (`kb/afflictions/afflictions.json`), so a gecko with no asthma held or landing does not take his eat. `vernalius gecko`
  (group, kalmia resting) is then no soak at all.

**Correction:** against a FITNESS class, asthma and weariness are one unit in either order, and weariness outranks a soak. Fold
the specs into the class key (`shikudo`/`tekura` -> monk) in both lists or in one shared helper. Count a piece as a soak only
when its herb is its only cure in that state (slickness only with asthma held or in the same DSTAB).

### 3. MEDIUM: the soak pass feeds him the same filler every round (the cause of the Alchemist cells)

`007:310` (above): pass 1 takes the FIRST cross-herb candidate that he eats before the first piece, whatever it is worth.
Against a victim who eats kelp first, every kelp filler soaks every first piece that is not on kelp. So slot 2 is xentio round
after round: he eats it, the stack never grows past one, and asthma waits. Trace: Alchemist, kelp first, indoors, seed 3 (MODEL):

- off: `0.00 dstab curare aconite`, ..., `6.54 dstab xentio kalmia`, ..., `dead 26.99 ... first truelock 20.99`
- on: `0.00 dstab curare xentio`, then `dstab aconite xentio` in 9 of the next 11 rounds, the first kalmia at `19.59`,
  `dead 41.74 ... first truelock 35.74`

The soak also takes slot 2 from the class venom (`curare aconite` -> `curare xentio`). This is not an Alchemist trait. Of the
simulated victims, only the Alchemist has a class venom off kelp that goes in from the start: aconite is goldenseal
(`serpent/002:1153`); the Depthswalker's eurypteria waits for a lock; the Monk's vernalius and the Sentinel's kalmia are kelp.
Any such class meets the same rounds against a kelp-first eater. **No class exception, then:** limit the soak to a piece that
advances the lock (paralysis, a lock piece, the class venom), or skip the piece he cured since our last DSTAB. Then run the cells
again. The bloodroot-last cell (91% -> 85-88%, MODEL, UNCHECKED) has another cause in its seed-3 trace: `6.54 xentio aconite` and
`8.19 kalmia vernalius` instead of `xentio vernalius` and `vernalius aconite`, so the refused kalmia moves asthma one DSTAB later
(PLAUSIBLE, one seed).

### 4. MEDIUM: the single-venom flay now goes through the pair rule

`serpent/002:2340` `local cands = { pickVenom("kalmia") }` (`kalmiaFlayVenom`). This is ONE venom for the flay. The exclusion
only keeps the next round's kalmia bite open, but any `exclude` now enters the DSTAB pair block. Case (read): paralysis,
clumsiness and weariness held; asthma, darkshade and anorexia missing; outdoors with a darkshade clock; no class venom missing.
Before the change `pickVenom("kalmia")` fell through to curare (held), and the flay sent `slike` (`KALMIA_FLAY_FILL`, which keeps
him from eating the kelp that the reaction needs). Now the pair block adds darkshade outdoors and returns it. The hypnolock re-pick
(`serpent/002:2119`, `v1 = pickVenom(v1)`) is the same misuse for slot 1, and it is LOW. **Correction:** a parameter
`pickVenom(exclude, secondOf)`, or no pair block when the caller is not slot 2.

### 5. MEDIUM: the second slot's decision log and its silence

`engineVenom` calls `ataxia_pairPick` but never sets `serpent.state.pairWhy` (`serpent.md` says the decision log names the
pick). When every candidate is a coin toss, `ataxia_pairPick` returns nil and the callers send the old pick without a word.
This breaks the trap-sheet rule "Silence". Log both.

### 6. MEDIUM: the branch conflicts with v4.7.738, and its numbers come from before it

`git merge-tree` against `origin/main` (b77dedd74, v4.7.738 "curare always first again") conflicts in `serpent/002` (the
`curareByModel` line beside the new `pairHerbs` line) and in `serpent/009`. Main ships `curareByModel = false`, so the adaptive
kelp-first mode is off by default. Three things describe that mode as if it ran by default: the serpent.md row "kelp first (model
confident) ... `xentio curare`", the four changed `kalmia curare` assertions, and the simulator table (`zzad`, "what `zz`
ships"), which was measured with kelp first on. Rebase, then run the four test files and the simulator cells again.

### 7. LOW: the gate passes the lost round when it is written as a literal

`tools/check_herb_pairs.py:117` `return "coin" if a2 in LOCK else "buffer"` repeats finding 1:
`send("dstab Bob kalmia xentio")` and an Apostate `{ "impatience", "stupid" }` pass as `buffer` (probe).
`test_check_herb_pairs.py` tests only `xentio` before `kalmia`. The scope is static literals only, as its docstring says. It also
misses single-quoted strings, curse pairs in E3/E4, and the assignment `envenomListTwo = { pickVenom(...) }` (dynamic anyway). It
does not strip `--[[ ]]` block comments, so a pair inside one is a false failure. The dynamic second slots of every class except
Serpent and Apostate stay unchecked (the AGENTS.md entry: "a census row each (open)").

### 8. LOW: "paralysis wherever it stands" holds only when no soak or fitness pick comes first

`007:308-310` returns the first candidate whose kind is paralysis, fitness OR soak. `test_pair_herbs.lua` "Paralysis first,
wherever it stands" passes because its `before` is `no`. On the shipped paths curare is always the first candidate (`pickVenom` `pc[1]`,
`pickVenomRelapse`, the old group chain), so nothing changes in play. In `engineVenom` the engine's order decides, and the old
code returned the engine's first pick too, so this is no regression. Correct the docstring and the test name, or scan for
paralysis first.

## The questions of the brief

1. **Are both rules honoured?** No (finding 1). The rule against a coin toss holds in one direction only. The deliberate stack
   (`xentio + vernalius`, no lock piece) is allowed, which is correct. `ataxia_PAIR_LOCK` holds paralysis, asthma, slickness,
   impatience and anorexia, which matches the truelock pieces. Clumsiness is correctly a filler. Weariness should count as a
   lock piece against a FITNESS class in both orders, and it does not (finding 2).
2. **Is curare ever displaced?** No, on every path read. Slot 1 never goes through the rule. In slot 2, `pickVenom` puts
   `curare` first in `pc` while paralysis is missing, and its "paralysis" kind returns at once. `pickVenomRelapse` and the old
   group chain list curare first. `engineVenom` keeps the engine's order, as before.
3. **`ataxia_curedBefore`:** correct. `ataxiaOpponent.rank` returns `i, conf, src`, and `src` is `"MODEL"` only when
   `O.confident` holds (`ataxia/014_Opponent_Model.lua:748-763`). Otherwise it reads `ataxia_defaultCuringPrios`. A lower rank
   is cured first.
4. **Apostate FITNESS and the mental route:** the exception is right for the classes it lists. It misses the Monk specs
   (finding 2). `stupid -> dizzy` is a goldenseal buffer, as intended, but dizziness is also cured by FOCUS MIND
   (`kb/afflictions/afflictions.json`), so it may not take his eat. `impatience -> stupid` is finding 1.
5. **The Alchemist cells:** finding 3. No class exception.
6. **The gate:** finding 7.
7. **The changed assertions:** 11 changed lines, and none of them asserted a behaviour that the maintainer asked for:
   - `kalmia vernalius` -> `kalmia curare` (4, adaptive): asthma beside weariness, his 2026-11-08 objection, and no paralysis,
     his 2026-12-17 one.
   - `xentio kalmia` -> `xentio vernalius` (5): the lost pair.
   - `kalmia vernalius` -> `kalmia gecko` (1, group): right for a class without FITNESS (asthma and slickness in one DSTAB), wrong
     for a FITNESS class (finding 2).
   - the alias regex (1).

   The defects sit in the rows that did NOT change: Druid, Sentinel, Magi, Sylvan and Blademaster (finding 1).

## Outside pass (Gemini, blind), each claim checked

| Gemini | Result |
|---|---|
| 1 HIGH: soak or fitness returns before paralysis | Partly true, LOW (finding 8): no shipped path puts curare behind them |
| 2 HIGH: the FITNESS exception misses Shikudo, Tekura and Unnamable; Serpent's FITNESS path is untested | Confirmed for Shikudo and Tekura (finding 2). Unnamable: not in `class-cures.md:42`, so UNVERIFIED |
| 3 HIGH: the flattened old group chain lets gecko in without asthma; slickness counts as a soak when it can be smoked | Confirmed in part (finding 2). `kalmia gecko` lands asthma in the same DSTAB, so smoking is blocked. The real harm is the dropped FITNESS blocker, which Gemini named as a side note |
| 4 HIGH: `curare gecko` refused, so `curare slike` goes | REFUTED as a defect. `slike` is a candidate only behind `slikeGateMet()` (`serpent/002:1172-1176`: impatience held, or focus off balance with asthma). Anorexia then blocks the bloodroot eat that would cure paralysis. This is the existing lockdown pair "curare + slike seal the lock" (`serpent/002:2013`, post-gecko lockdown). `curare gecko` is a lock-piece coin toss, which the rule exists to stop |
| 5 HIGH: the rule is one-way (`kalmia xentio` for Druid and Sentinel; the gate) | Confirmed (findings 1 and 7) |
| 6 MEDIUM: `kalmiaFlayVenom` and hypnolock go through the pair rule | Confirmed (finding 4) |
| 7 MEDIUM: the gate's blind spots | Confirmed, LOW (finding 7) |
| 8 LOW: no `pairWhy` in `engineVenom`; Apostate `sicken` without `pairOk`; test gaps | `pairWhy` confirmed (finding 5). `sicken`: Gemini itself calls it unreachable; not checked further. Test gaps: in findings 2 and 8 |

Gemini ran no command: the permission policy blocked Python. Its game facts cite `kb/` lines; the two that decided a verdict
(class-cures row 42, slickness cured by smoke) were read here. The dispatcher printed "working tree changed": that was this review
file, written during the run. `git status` shows only this file.

## Not covered

Mudlet and the live game. The CI run. A full `tools/ci_local.py`: only the steps listed above ran. The Apostate simulator.
Serpent cells other than the two Alchemist ones. The regenerated `kb/classes/dossiers.json`. Linux paths.

## Re-review of commit 299de75fe (narrow), 2026-12-17

Read-only except this section. Nothing ran in Mudlet. Commands run in this re-review:

| Command | Result row |
|---|---|
| `run_lua_tests.py` test_pair_herbs / test_serpent_spar_fixes / test_serpent_adaptive / test_serpent_kill_routes | `14/0`, `248/0`, `38/0`, `36/0` (Passed/Failed) |
| every other `*group*`, `*apostate*`, `*serpent*`, `*pariah*` test file | no row with `Failed` above 0 |
| `tools/check_herb_pairs.py --check`, `tools/test_check_herb_pairs.py` | `19 static pairs ... 0 coin toss, 0 exempt: OK`, `Ran 6 tests ... OK` |
| break-back 1, copy `<tmp>` (deleted): `007` buffer test made one-way (`not pairLock(second)` only) | test_pair_herbs `Failed: 6`, spar_fixes `Failed: 12`, adaptive `Failed: 1` |
| break-back 2a: weariness no longer a lock piece (`wearinessLock` removed) | pair_herbs `Failed: 1`, spar_fixes `Failed: 1` |
| break-back 2b: soak pass ahead of the fitness pass in `ataxia_pairPick` | pair_herbs `Failed: 1` |
| break-back 2c: Shikudo/Tekura out of `G.FITNESS` and `apostate.FITNESS_CLASSES` | pair_herbs `Failed: 1`, spar_fixes `Failed: 2` |

### Findings 0-8

(The file has no finding 0; it is the verdict header, which this section replaces.)

| # | Status | Where |
|---|---|---|
| 1 | PARTLY | Rule, gate and Apostate are two-way: `007` `ataxia_herbPairOk` (buffer only if NEITHER is a lock piece), `check_herb_pairs.py:132`, apostate `wearinessLock`. But the Serpent default (`serpent/002:327` `pairHerbs = true`) adds the "stack" exception (`007` `o.paraHeld`): `kalmia xentio` for Druid/Sentinel (`test_serpent_spar_fixes.lua:1147-1148`) and `xentio kalmia` for a Serpent target (`:1032`) still go while paralysis is "held". Documented, and `srroutes pair strict` is the review's variant, but see New 1. |
| 2 | PARTLY | Shikudo/Tekura added (`012:677`, `apostate/015:846`); fitness outranks soak (`007` pairPick, `fit` before `soak`); a soak must advance the lock, slickness only with smoke shut. Weariness is a lock piece only with `wearinessLock`: Apostate always (`015:506`), Serpent only in `strict` (`serpent/002:1214`). Serpent default against Druid/Sentinel/Shikudo: `kalmia xentio`, no weariness blocker (the old behaviour; test rows 1147-1150 show `strict` differs). |
| 3 | FIXED | `007` pairPick: `advances = pairLock(a) or o.useful[a]`; a filler never soaks; `pairSecond` keeps the caller's pick (the class venom) while allowed. Simulator cells NOT re-run here. |
| 4 | FIXED | `pickVenom(exclude, single)`: `serpent/002:1242` guard `not single`; callers `:2148` (hypnolock) and `:2369` (kalmia flay) pass `true`. |
| 5 | FIXED | `pairSecond` (`serpent/002:1224-1237`) sets `pairWhy` for a change and for the "coin" case; cleared per round at `:4128`, read at `:4132`. engineVenom, old group chain and relapse all go through it. |
| 6 | FIXED | Merged; `curareByModel = false` at `serpent/002:324`; four test files pass on it. Simulator table re-run NOT checked. |
| 7 | FIXED | `verdict()` two-way; new test `test_the_lost_round_the_other_way_round_fails`; blind spots listed in the docstring. Gate applies the strict rule, so a static kalmia+xentio pair fails even where the runtime stack would allow it (conservative, fine). |
| 8 | FIXED | `pairPick` returns on `paralysis` at once and only collects fit/soak/buffer/cross, so paralysis wins wherever it stands. |

### New findings

**New 1, MEDIUM: the stack's "paralysis held" is the 0.30 guess, not a confirmed or likely paralysis.**
`serpent/002:1214` `paraHeld = (not strict) and haveAff("paralysis")`, and `haveAff` is `haveAffV3(what)` at 0.30
(`017:753`, `007:1066`). The file's own comment (`serpent/002:100-120`) says a bloodroot eat over paralysis + slickness leaves a
piece at 0.667 or 0.33, and that 0.30 "called the piece up" where the lock's 0.70 called it down. So after one bloodroot eat the
stack opens on a paralysis that is a coin toss itself, and `xentio kalmia` / `kalmia xentio` (the maintainer's lost round) goes.
Not reached: two lock pieces of one herb (`both lock` refuses it in `herbPairOk`). **Fix:** `paraHeld = (not strict) and haveAff_tactical("paralysis")`
(0.70, defined at `:104`, before `pairOpts`); add a test with paralysis at about 0.5 that expects no stack. Not run: I did not execute this
case; it is read from the thresholds.

**New 2, LOW: "never two lock pieces of one herb" fails on the coin fallback.**
`ataxia_pairSecond` returns the caller's pick with kind "coin" when every candidate is refused (`007`), and `pairSecond` sends it
unless a `lastResort` exists; the lastResort is skipped when it equals `exclude` (`serpent/002:1228`, `exclude == "curare"`), and engineVenom
and `oldGroupChain` pass none. So `curare gecko` (paralysis + slickness, bloodroot) goes when gecko is the only candidate. It is logged
(`pairWhy`), so not silent, and it is the old behaviour. **Fix:** none needed now; say so in the serpent.md row, or send a non-herb filler.

### The questions of the brief

- (a) Default `srroutes pair on`: no two lock pieces of one herb through the stack (verified in `herbPairOk`, test "the stack ... never two
  lock pieces"); "paralysis held" is a guess at 0.30: New 1.
- (b) Curare never displaced: slot 1 never enters the rule; slot 2 returns curare first while paralysis is missing
  (`serpent/002:1248`, `pc[1] = "curare"` at `:1303`), and `herbPairOk` returns "paralysis" for it. The lastResort adds curare, never removes it. OK.
- (c) The class venom keeps slot 2: `pairSecond` returns `"kept"` while the rule allows it; it is replaced only when it is a coin toss. OK.
- (d) Curare on a held paralysis (lastResort): reached only when every candidate is a coin toss. If the tracker wrongly believes paralysis
  held, curare is the right send; if it is truly held, the slot is wasted against a guaranteed lock-piece landing (the maintainer's Tempo
  rule chose it). v4.7.736 take-backs drop the belief, so the next round takes the ordinary curare-first path. No new defect.
- (e) Other readers: `G.FITNESS` is read at `012:715` (`view.fitness`) and `012:411`; `apostate.FITNESS_CLASSES` only by
  `apostate.fitnessClass()` (`015:459`, `:506`). Pariah has its own list (`pariah/001:77`). `ataxiaNDB_getClass` names classes, so the new
  keys matter for the Serpent's `targetClass()` spec path only; harmless otherwise. All group, apostate, serpent and pariah tests pass.
- (f) `serpent.config` is rebuilt as a fresh table at each load (`serpent/002:198`) and never saved, so `pairHerbs` needs no migration; it is
  session-only, as the alias text says (`aliases/.../009_Kill_Routes.lua:42-47`). `apostate.config.pairHerbs` is nil = on. OK.

### Verdict: FIX FIRST (one line)

Change `serpent/002:1214` to the tactical 0.70 threshold with a test (New 1). Then SHIP. Which default (stack or strict) ships is the
maintainer's decision through the PM, as the code says; this review does not settle it. Not covered: the simulators, the live game, a full `ci_local.py`.
