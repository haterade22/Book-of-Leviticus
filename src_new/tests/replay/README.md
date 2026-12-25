# Death replays

Each analysed wade death becomes a scenario that runs the REAL tower code on the death's own log and states what a correct
system does at the moment the analysis says the fight was lost. A death fix must make its replay pass, and a reviewer can
attack the replay instead of reading paths between states (role "death replay engineer", the maintainer, 2026-12-14).

| File | What it is |
|---|---|
| `harness.lua` | Loads the real code, feeds a timeline, fires the code's own timers on a fake clock, records every `send()` and decision row. |
| `scenarios/<id>.lua` | One death: its timeline and its properties. `<id>` is the death's name (`.wades/deaths/<id>.md`). |
| `known_open.lua` | The properties that fail on this branch because their death is not fixed yet (below). |
| `../test_death_replays.lua` | Runs every scenario in the Lua suite (`tools/run_lua_tests.py`, CI step `unit`). |
| `tools/death_replay.py` | Makes a DRAFT scenario from the three logs of a death. Its tests: `tools/test_death_replay.py`. |

## What runs, and what is mocked

Real: `ataxia/003` (the queue alias), `basher/001`, `002`, `003`, `008`, `020` and `021` (the denizens' blows, since v4.7.848: the sum of a deadly room), `genrunning/004` (the round and its dispatcher),
`basher/016` and `018` (the health that the safeties read, the estimate while recklessness hides it), `genrunning/002` (its helpers), `misc_scripts/002` and `005`, `update_stuff/003` (the
room's list), `mnemosyne/030` (our own sip in a wait), `032` (the corrupted priest: mana as life, v4.7.849), `033` (the shadowy basilisk's gaze) and `034` (a boss who follows: the rest in the air, v4.7.854), `mnemosyne/005` (the map), `008` (the explorer), `009` (the swarm), `018` (the Magi kite), and the
bodies of the triggers in `harness.lua` `H.TRIGGERS` (`Health lost:`, the tumble, the ice slip, the flight lines, the
move answers). Event handlers run in load order, as in Mudlet: the basher's `gmcp.Char.Vitals` dispatch before the
swarm's `S.onVitals`.

The two functions of the sip order (`Algedonic.sipMana`, `sipWanted`) are cut out of `algedonic_defense_1.0/001` and run as they are (`H.sipDoor`); the rest of the curing is not loaded, so a sip or a FOCUS comes only from the log.

Mocked: the game (our sends are recorded, never executed: what the game did comes from the timeline), the decision log
writer (a recorder with the same entry points), the saved settings (`M._cfg`: the scenario's `swarm` table, the rest are
the code's defaults), the echo functions, and `search_targets` (the target is the timeline's, the one the live code picked).

So a replay shows the decisions our code makes on the evidence it got. It cannot show what the game would have done after a
different decision: a property is judged at the decision, not on the fight after it.

## A scenario

```lua
return {
  id = "<id>", death = "HH:MM:SS.mmm", start = "HH:MM:SS.mmm", stop = "HH:MM:SS.mmm",
  init = { class = "Serpent", ripple = 39, maxhp = 13192, room = 70012, explore = true,
           walk = "log", globals = { mnemRollHide = true }, swarm = { enabled = true, threshold = 3 } },
  walked = { { 70012, "east", { "north", "west" } }, ... },   -- the ripple's rooms before the window (the map)
  timeline = { { at = "HH:MM:SS.mmm", <one or more events> }, ... },
  properties = { { name = "...", at = "HH:MM:SS.mmm", anchor = true?, check = function(rec, ctx) return ok, detail end } },
}
```

Events: `room` (+ `dir`, `exits`, `indoors`: the arrival, gmcp `Room.Info` then the exits line), `vit = { hp, bal, eq }` (gmcp
vitals: the swarm and basher handlers run), `prompt = true` (the prompt line: the basher's round), `hit = { n, type }` (the
`Health lost:` trigger), `line = "..."` (any line through `H.TRIGGERS`), `den = { [id] = name }` (`Char.Items`, then
"targets updated"), `items = { op = "List", list = { { id, name }, ... } }` (or `op = "Add"` / `"Remove"`, id, name: the room's list as the game sends it, through the real handler; on a move it
stands BEFORE its `room`), `mp` and `maxmp` in `vit`, `def`, `predict = "recklessness"` (our tracker's word that our health is hidden), `target = { id, hp, name }`, `aff`, `explore`, `basher`, `walk` (below), `tick` and `pin` (below).

`init.boons = { names }` sets the global of each boon as the shipped code names it, `init.affixes` the ripple's affixes, `init.run = { lives, boss }` what WADE STATUS said.

`indoors = true` (on `init` and on a `room`) says that the room is under a roof, so no FLY goes there. `tools/death_replay.py` writes it from the room's own text; it was missing until
v4.7.848, and a replay had flown out of an indoor room.

`env = "Nothing"` (on `init` and on a `room`) is the environment of the tower's own hall: it has no roof and no sky, and without it the replay walked to the hall for its rest in the air.
`init.sky = { rooms }` names the rooms of this ripple with an open sky that we saw before the window (the real `034` `S._noteSky` reads them). `tools/death_replay.py --raw` writes both.
`init.flight = true` says that we own an artefact that flies.

GMCP COMES BEFORE THE TEXT. A prompt's vitals and the room's `Room.Info` are placed at the time of the first game line of
their packet, before its `Health lost:` lines: the live code decided on them first (2026-12-14_145525 at 14:54:06.397).

A property with `at` is judged during the replay, right after the events up to that time, with the live state (`ctx.S`,
`ctx.M`, `ctx.MAP`); without `at`, after the last event. Its check returns `pass, reason, context`: the REASON is one
sentence, why it passed or failed (the first refusal, the first round, the move sent); the CONTEXT is the rows and sends
around it, for a reader. `known_open.lua` matches its phrase against the reason only. Readers: `H.moves(rec, from, to)`
(the `lvmove` bodies queued), `H.movesThrough(rec, from, to, room, dir)` (every send that moves us through a door, in any
form: a step, a verb, a queued line, the alias), `H.between` (sends), `H.rows` (decision rows), `H.echoes`. A property
that says "we did not do X" also requires that the code decided something in its window: a stalled replay is no fix. An ANCHOR passes on every branch: it proves that the replay
reached the live situation (a panic at the live time, a landing, a wait next door). A scenario without an anchor proves
nothing about faithfulness.

## Where the log is not enough, said in the scenario

- **The explorer's route** (`init.walk = "log"`): which door the sweep takes reads the whole ripple's map and glances. The
  route is the live one (the `walk` events, from "room clear -> moving <dir>"); the rest of the tick is real. A stub, listed.
  A `walk` also proves a tick at that time: when the replay's explorer has not stepped yet, its tick runs then, and
  a step that waits is armed as the live one was. Without this the replay does not know how it came in and refuses every way back ("no validated way back"): that reason is the first sign of it.
- **A tick's phase** (`tick = true`): the explorer's tick is a timer chain whose phase the log does not carry. Where a live
  row only a tick makes (a recovery's "land and resume") is the moment under test, the scenario puts the tick there. A pin.
- **`pin = function(ctx) ... end, why = "..."`**: a state the log proves but the replay cannot reach. Every pin and stub is
  in `rec.pins`; prefer none.
- **Our own creatures** (`init.basher.ownDenizens`): a saved setting the log does not carry. Without it the replay counts the player's
  falcon or bear as company and ends no recovery (2026-12-15_115859 diverged 4 s after its anchor, "company here, but our retreat is
  still leaving", until the live save's list was put in). Read it from the live save (Mudlet MCP, read-only) and say so in the scenario.
- **The balance in a draft without `--raw` is wrong in 13 of 100 values** (OURS, 2,775 values of the 12 deaths since 2026-12-21 against the raw record; UNCHECKED by a second
  reader): it comes from the last decision row. The death text's own balance lines alone are worse (18.6%), the newer of the two is better (9.4%). So a new death always gets
  `--raw`. The ten scenarios of 2026-12-10 to 12-15 that have a death text were run once with the newer value (141 values changed): 63 of 65 statements held, and in the two others the corrected value was
  the wrong one (the game had not started our queued tumble). Look at the balance bars of the text before you trust one value.
- Not modelled: sip and balance timers of curing (a hit and run's "sip clock" can differ by a second), the DIAGNOSE answer
  (`Char.Afflictions.List`), class boons that only change the attack's text (`mnemToxicologist` etc.), lines with no
  trigger in `H.TRIGGERS` (kept in `rec.unmatched`).

## A death from the raw wade record (`--raw`, since 2026-12-21)

`tools/death_replay.py <id> --raw --from HH:MM:SS` fills in what the death text does not have: denizens with their ids, exits, mana, afflictions, defences, and the boons, affixes and lives from the wade log. No TODO is left in the
timeline; you still write the anchor and the properties. The comments `-- <time> ours:` and `-- <time> live row:` are there to compare with: delete them when the scenario is finished.
Start the window one or two visits before the fatal one: the budgets, "we left them alive there" and "he follows us" are made there. The proof is that the replay's rows then match the live ones to a few ms.

## A whole wade from a raw record (not built)

`tools/wade_raw.py` `rows(path)` gives a recorded wade as (epoch, line, kind, text). Checked on 2026-12-15 with 15 rows through `H.run`: no error, and the map stood in the right room. The way in:
`V` -> `vit` (and `bal`, `eq`), `R` -> `room`, `I list` -> `den` (items with `m` in `attrib`), `T` -> `target`, `+aff`/`-aff` -> `aff`, `|` -> `line`, `P` -> `prompt`. Missing for a whole wade:

1. **The triggers.** `H.TRIGGERS` has 8 files, with their patterns rewritten for Lua. A wade needs every active trigger with its own PCRE pattern, in Mudlet's order. This is most of the work.
2. **The gmcp handlers.** The events are set as finished tables here (`den`, `target`). A wade has to raise `gmcp.Char.Items.Add` and the others with the recorded payload, so that our own handlers read it.
   `R` has the exits; the exits LINE is an ordinary `|` row, whose trigger is one of those in point 1.
3. **Who sent it.** A `>` row does not say whether our code or a hand at the keyboard sent it. A replay has to feed the second and compare the first. The decision log's `sent` names most of the first kind.
4. **The settings and the boons at the start.** `# state` has the ripple, the explorer, the basher and the target. `ataxia.settings`, `ataxiaBasher` and the boon flags are not in it; the boons are in the wade log (`held`, `claim`).
5. **Left out on purpose:** the players in the room, and chat. A rule that reads a party call cannot be replayed from a wade.
6. **Timers.** The phase of a timer chain is not recorded. The `D` rows of the decision log show where a tick ran (`tick`, above).

## A death fix starts with its replay

1. `C:/Python314/python.exe -B tools/death_replay.py <id> --from HH:MM:SS` writes `scenarios/<id>.lua` as a DRAFT: the
   timeline of the window (default: 90 s before the death), the map of the ripple before it, our own sends as `-- ours`
   comments, and a TODO for each line of the analysis' WHERE IT WAS LOST and THE CHANGE. Start the window at a quiet
   moment (a landing, a cleared room) before the cycle that leads to the death: state from before the window is lost.
2. Fill the TODOs (room ids the log could not name, denizens it does not list), write an ANCHOR and the properties from the
   analysis, delete `draft = true`. The test fails on a draft.
3. Run it: `C:/Python314/python.exe -B tools/run_lua_tests.py src_new/tests/test_death_replays.lua`. The anchor must pass
   and each property must FAIL the way the death went (the same door, the same hold). Add each property to
   `known_open.lua` with a phrase of that failure. A property that passes here, or fails for another reason, means the
   replay is not faithful yet: fix the scenario (a later window start, a missing line), not the code.
4. Then fix the code. The property passes: delete its entry from `known_open.lua` in the same commit ("When the fix
   lands" below). The anchor must still pass.

## When the fix lands

The test reports a known-open property as `OPEN (reproduces the death)` and counts it as a pass only while it fails with its
phrase. When a fix makes it pass, the test FAILS with "now passes ... delete this entry": delete the entry, and the property
is an ordinary test from then on. A branch with the fix and the entry still listed is red, so the list cannot hide a fix,
and a property that stops reproducing (fails with another reason) is red too.

## Privacy

Only what the code needs goes into a scenario: room ids, exits, denizen ids and the names of mobs (from our own target
rows; a name starts with a, an or the), numbers and time stamps. Never a player's name, a channel, a tell or a line of
another player. `tools/death_replay.py` drops such lines on the way in and refuses to write a draft in which one is left
(exit 3); `tools/test_death_replay.py` holds both rules. The logs themselves stay outside git.
