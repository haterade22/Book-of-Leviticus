# Class threat matrix: an adaptive defence for every class

The maintainer's goal (2026-12-16): a fully adaptive PvP system for every class, never designed against
one opponent. Our curing and parry should raise only what the opponent's class can give.

## Step 1: the matrix (done in this branch, not wired in)

`tools/kb_threat_matrix.py` writes `kb/classes/threat-matrix.json` and `threat-matrix.md` (GENERATED).
Its docstring lists the sources and the grade each value carries; the rules are in the json (`rules`).
The gate `threat-matrix` (`tools/ci_steps.json`, quick tier) fails on a class with no row, a row with no
afflictions column, or stale files. Tests: `tools/test_kb_threat_matrix.py`.

- 48 rows: 26 classes (the 21 wiki classes, the four Elemental Lords, the Dragon) and 22 spec rows
  (Infernal, Paladin, Runewarden and Unnamable in DWC, DWB, 2H and SnB; Monk Tekura and Shikudo; Bard
  Sagas and Woe; Alchemist Formulation and Sublimation). A class row with specs is their union.
- Row keys are the code's names: `classDetect.state.attackerClass` ("Runewarden", "Shikudo") and
  `classDetect.state.attackerSpec` ("DWC", "DWB", "2H", "SnB"). Look up `rows[class .. "/" .. spec]`,
  then `rows[lookup[class] or class]` (`lookup.Shikudo` = "Monk/Shikudo").
- **Weaponry is open to all** (HELP 9.28; ABADMIN Weaponry Envenom, record 1467): every class can give
  any weapon venom, curare (paralysis) and euphorbia (nausea) among them. So no row may ever lower
  paralysis or nausea to nothing: they are in `universal_only` for a class without a route of its own.

### What the matrix does not prove yet

- The text classifier (`classify`, `entry_affs`) reads the game's own record text, name and syntax with
  word rules. First blind check (2026-12-16, 30 cells): the name and syntax were not read (56 pairs
  missing, 36 of them in `ignore`: the Evileye stares, the Hypnosis suggestions, Tarot LOVERS), a self
  stance gave (TwoArts ARASH 249), and "put ... to sleep" was missed (Crystalism LULLABY 776). Fixed,
  with fixture tests; a test now fails on any offensive ability whose name or syntax names an
  affliction its row does not raise (the one exception, Shindo BOUNDING 317, is a move: `BOUND
  <direction>`). Self-check after the fix (seed 20261218, 30 cells): precision 18 of 20 raised cells
  (wrong: Charnel EMBRACE read as giving aeon; Tarot DEATH read as giving paralysis, since fixed), and
  in 10 records that give, 4 of 5 given afflictions found (missed: Crystalism TREMORS, prone, since
  fixed) with one false give (Runelore ISAZ, a need, since fixed). Second blind check (40 cells): no
  wrong ignore; it found DWB fractures missing (EXPEND 2101: "fracture their wrist", "become
  lethargic"), Charnel EMBRACE read as giving aeon (a user immunity) and the wiki's names taken
  unread. Fixed: verb-form fractures, immunities and "condition:" headings read as no give, the wiki's
  text read by the same classifier (Runelore KENA "delivers impatience" stays a give: classlead 201/202,
  `.claude/classes/runewarden.md`; UNDERHAND 2067 "aims to crack the ribs" stays a give). A top-level
  `never_ignore` list (since 2026-12-18 also impatience and the three unweavings) with reasons; the DWB rows mark the Weaponmastery
  ENVENOM route doubtful (record 1467: an edged weapon).
- The Lords' skills are INFERRED (the record that holds the class cure of `class-cures.md`). The Lord
  dossiers name other skills (`.claude/classes/airlord.md`: Subjugation, Manifestation, Evocation).
- Paladin Devotion: ABADMIN has `devo_paladin` records, the wiki's Paladin has no Devotion (the row's
  `conflicts`).
- `kill.abilities` and `defences.strips` are keyword hits with their sentence: data for a reader, not
  for code.

## Step 2: wire it in

**Status 2026-12-18 (branch `adaptive-parry`):** items 1 and 3 are built: the generated table is `class_detect/003_Threat_Rows.lua`
(it holds the parry limbs only, a field goes in when code reads it), `LIMB_CLASSES` is gone, and the parry is the mixed one of
`.claude/projects/defense/README.md`, "The adaptive parry". The order of the kill limbs is in the row but not weighted (simulated:
no gain). The text below is the plan of 2026-12-16.

**Item 2 (curing) is closed without a new layer (2026-12-18).** The class rows that the data supports are the 28 (30 since 2026-12-21: paralysis on `knights` and `waterlord`) of
`ataxia/ataxia/011_Curing_Class_Rows.lua`. The two general moves were measured on our filed logs (`kb/raw/logs/ours`) and rejected:

- **Lower what the class cannot give (`ignore`): no gain, and a real risk.** A priority orders only afflictions that are on us.
  In the 34 logs that name the attacker's class, 87 of the 1,015 afflictions we received were on that class's `ignore` list, and 49
  of the 87 were the Psion's own unweavings, the pieces of his kill. The list also held the Serpent's impatience. So the text
  classifier is not good enough to lower anything; all four are in `never_ignore` now, for a later reader of the matrix.
- **Raise nausea against a limb class: the wait is paralysis, not the order.** The one log with nausea in quantity (the Runewarden
  Arcturus, 2026-12-16, 532 s): nausea was on us for 97 s, for 50 of them together with paralysis. We ate 48 times in that time: 31 for
  paralysis, 12 for asthma (with slickness on 8), 3 for weariness and 2 for clumsiness. The maintainer's rule "paralysis and nausea
  first" already holds for paralysis. Nausea cannot go above asthma: that is a lock piece, and a lock killed us there. Above
  weariness and clumsiness it wins at most 5 eats x 1.6 s = 8 s of 532 (1.5% of the fight; MODEL: under half a swing to the first
  prep, where a parry shut 25% more costs about 7), and it costs 5 later cures of weariness or clumsiness.
- **What would reopen it:** a fight against a limb class in which nausea waits behind an eat that is not paralysis or a lock piece
  on more than 10% of his aimed swings.
- **Asked again on 2026-12-21 (finding curing-5: nausea to 3 on `infernal`), and not built.** The cost is real: 2026-12-18, Proficy (Infernal, sword and
  shield), 13:38:33.997 to 13:39:04.148: 12 torso cuts landed with the torso parried and nausea up, 8 of them with the row "bats your weak attempt"
  (OURS, UNCHECKED). But paralysis was up for much of that time and shuts the parry too, so the share that a faster nausea cure would save is
  not known. And the fix is wrong: on `infernal` asthma, weariness, clumsiness and healthleech stand at 3 and nausea at 4
  (`kb/raw/live/2026-12-16_curingsets-read.txt`), and at one priority the server took nausea first 13 times of 15 on `knights`, so nausea 3 would go before
  asthma, a lock piece. Most of the eats that competed came from the heartbeat's asthma order. **Condition to ask again:** after curing-1 (paralysis first at a
  LEAVE) and curing-2 (paralysis alone on top) are live, the next fight against a limb class passes the 10% test above. Live check 824.

1. **One generated Lua table.** The tool also writes `ataxiaThreat.rows` (raise, universal_only,
   ignore, parry order per row key) into one script in `class_detect/`, under the same `--check`.
   Code never parses the json at run time.
2. **Curing.** On `attacker class detected` (and when a spec trigger sets `attackerSpec`), read the row
   and apply it to the class curingset with `ataxia_setAffPrio`: `raise_cure` keeps its priority,
   `universal_only` goes to a middle band, `ignore` goes to a low band, never off ("lower, never zero",
   R-IGNORE). A multi-attacker fight stays on `normal`, as now.
3. **Parry.** Replace `LIMB_CLASSES` (`self_limb_tracking/003_Parrying.lua`:20-25, 11 names) with
   `#row.parry_targets > 0`, and seed the bias from the row's order before `ataxia_detectLimbFocus` has
   data. The matrix says 42 of 48 rows aim at a limb, against 11 names today (it adds Bard, Psion, Shaman,
   Dragon and others; venom-only limbs such as the Serpent's epteth need a ruling).
4. **What it replaces, counted 2026-12-16** (scope: `src_new/scripts`, `src_new/triggers`,
   `src_new/aliases`, no tests): the `LIMB_CLASSES` table (1 table, 11 names) and the 2 Shikudo and 2
   `attackerSpec == "2H"` tests in `003_Parrying.lua`; 16 direct class comparisons
   (`facingClass() ==` or `attackerClass ==`) in 9 files. NOT replaced: the 17 `Algedonic.Anti<Class>`
   swap functions and the 9 `Algedonic._preLock` picks (`algedonic_defense_1.0/001_Anti_Priorities.lua`)
   order cures inside a lock, which the matrix does not model; and the 27 per-class SSC curingsets of
   `classDetect.curingsetMap`, which step 2 fills from the matrix instead of by hand. Each Anti function
   is compared with its row before any is retired.
5. **Proof.** A replay test per row family on our filed logs (`tools/opponent_model.py` already reads
   class cures and clocks), and one live check per class family in `docs/live-checks.md` (owner: the PM
   session): the prios the game shows after the switch (`CURINGSET` read-back) match the row.
