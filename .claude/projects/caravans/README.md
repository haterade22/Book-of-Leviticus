# Caravans: the pillage loop

The maintainer, 2026-12-16: "I want to do it manually with aliases, scripts and triggers. I press a button and it does it until I stop it or it is pillaged fully."
Game facts: `kb/mechanics/caravans.md` ("Pillage"). The alert (departure, crossing, preparation) is `misc_alerts/010_Caravan.lua`.

## Commands (alias `src_new/aliases/levi_ataxia/for_levi/levi_062424/209_Pillage.lua`)

`pillage` starts, `pillage stop` stops, `pillage status` shows the run (takes and sums), `pillage fight on|off` the fight guard (default ON, this session only).

## How it works (`misc_scripts/051_Caravan_Pillage.lua`; trigger `misc_alerts/011_Caravan_Pillage.lua`)

- One cycle: `queue add bal caravan pillage` (the game holds it until balance; never `addclearfull`, it wipes the queue), the line
  "You begin rifling through the caravan's cargo.", about 20 s later "You make off with ... from the caravan's cargo", then the next cycle.
- State is `ataxiaTemp.caravan` (session only). Takes are summed per item for the run.
- Each stop gives one `[caravan]` echo with its reason: an empty husk line, `pillage stop`, the GMCP room number changes (the room is
  seeded at the start; with none known the first Room.Info only sets it), the FIGHT GUARD, the watchdog (no begin or take line 30 s after
  a send, which is also how an uncaptured refusal ends), or a script reload.
- The fight guard (`pillage fight off` turns it off): PRIMARY, the event `attacker class detected` that `026_Fight_Log.lua` starts a
  fight on (`F.onAttacker`; raised by the class-detect engine); BACKSTOP, a loss of 15% of max health or more within 10 s (the peak of
  the window minus now, from `gmcp.Char.Vitals`; one 5% hit never stops it). The stop message names which one fired.
- A stop with a send still waiting in the game's queue says so: that one pillage may run once (it is not cleared, `clearqueue` would wipe other entries).
- Test: `src_new/tests/test_caravan_pillage.lua`. Open live checks: `docs/live-checks.md` rows 224 to 226. A stop before the begin line leaves a pillage queued: the next `pillage` sends none for 25 s.
