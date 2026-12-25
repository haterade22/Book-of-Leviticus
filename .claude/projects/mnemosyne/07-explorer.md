# Auto-Explorer

`mnem explore` sweeps a Mnemosyne ripple hands-free: it walks the fixed 4×4 room grid, lets the autobasher clear the denizens in each room, and **pauses the instant the boon-selection screen appears** so you pick a boon and wade deeper. The pause keeps the basher fully on (`explore.on` stays `true`), and picking a boon + wading auto-resumes the sweep on the next wave (see [Boon-screen pause](#boon-screen-pause)). It writes no attack logic — it only navigates. One file: `008_Explorer.lua`, everything hanging off `ataxia.mnemosyne` (`local M`) and reusing the ripple map's graph API (`local MAP = ataxia.mnemosyne.map`).

## Division of labour

The explorer deliberately owns nothing about combat. Two existing systems do the fighting and the mapping; this module is only the glue that decides *when to step and where*.

| Concern | Owner | How |
|---------|-------|-----|
| **Combat** | the autobasher in **MANUAL** mode | Manual mode attacks whatever is in the room but never mapper-moves (its auto-move is Mudlet-mapper based and can't route the unmapped tower). No-flee/shield is already handled by `ataxiaBasher.inMnemosyne` — see the [basher no-flee doc](../basher/05-safety-systems.md#no-flee-areas) |
| **Mapping** | the ripple map (`005_Ripple_Map.lua`, `MAP`) | The 4×4 room graph, unexplored-exit detection and BFS pathfinding are all reused, not reimplemented — see [04-ripple-map.md](04-ripple-map.md) |
| **Navigation** | this module | One move per room-clear, toward the nearest unwalked exit; pause on the boon screen |

Depends on `001` (echo), `002` (run state) and `005` (`MAP`), and loads after them.

## Room-clear signal

"Room clear" is GMCP ground truth, not a text trigger: `M._roomHasDenizens()` scans `ataxia.denizensHere` and returns `true` if any entry is **not** one of your own pets/summons.

```
_roomHasDenizens():
  dz = ataxia.denizensHere
  for name in dz:
    if not isOwnDenizen(name): return true   -- a real kill target remains
  return false
```

`isOwnDenizen(name)` guards `ataxiaBasher_isOwnDenizen` in a `pcall` and treats an absent basher or any error as "not own" — so an unrecognised name safely counts as a real denizen and the sweep waits rather than walking off mid-fight.

## Movement command

Every step is ONE queue entry, by the server alias `lvmove` (v4.7.515, `M._queueMove`,
`008_Explorer.lua`, which calls `ataxia_queueChain` in `ataxia/003_Queueing_Related.lua`):

```lua
M._queueMove({ "stand", dir })
-- on the wire:  setalias lvmove stand/<dir>
--               queue addclear free lvmove
```

`queue addclear free` is the only routing that works in the unmapped tower. It **stands first** because you are frequently prone right after a fight. The game reads the alias body when the entry fires, so the stand AND the step wait on the server for what `free` waits for: balance, equilibrium, unbound, not paralysed, not stunned. Until v4.7.515 this was `send("queue addclear free stand;<dir>")`, and Mudlet splits `;`: only `stand` was queued and the step went out raw, into "You are recovering equilibrium and cannot move yet." when equilibrium was down (`kb/raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt` rows 124-125; the gag triggers delete the game's refusals and every `[System]` queue line). Every mover uses the same alias: the swarm's escapes (`S._queueMove`, 009), the chase, the lava escape, the wall leap, and the mount re-sends (`basher/013`). The Homebound and Seclusion prefixes ride inside it. The Senseless Flurry numb is `lvmove` = `stand/numb`, with the step as its own `queue add free <dir>` (v4.7.512's rule). The ripple map still sees the direction: the `setalias` line ends in it (`005_Ripple_Map.lua`, `sysDataSendRequest`). Trigger 800 gags the game's `Alias "lvmove" will now execute:` echo.

## State machine

The loop is event-driven, not polled. Handlers on `gmcp.Room` (arrival) and `targets updated` (a denizen killed / left / arrived) fire a **debounced** `_scheduleTick(delay)`, which waits `delay` and then runs the single decision function `_exploreTick`. The delay depends on the event: an **arrival** waits `TICK_DELAY` (0.5s) so the new room's `Char.Items` (denizens) can load before we decide — otherwise we could walk past a room whose mobs hadn't arrived (since 2026-12-21 an ordinary step whose List came with the Room.Info waits `FAST_TICK`: "The List comes first" below); a **denizen change** (the "killed the last mob → move on" case) uses `FAST_TICK` (0.15s), because `denizensHere` is already current when `targets updated` fires, so there's nothing to wait for.

```
gmcp.Room (arrival) ── _scheduleTick(TICK_DELAY 0.5s) ──▶  _exploreTick()
targets updated (kill) ── _scheduleTick(FAST_TICK 0.15s) ──▶  _exploreTick()
```

**A look is not an arrival (v4.7.831, `M._lookHere`).** The basher's QL after the last kill answers with a List and a Room.Info of the room we stand in. That
opened the settle again: the next glance went 0.51 s after the answer (the middle of 78 looks in a Serpent wade and 129 in a Runewarden's, OURS). Now the next
decision comes after `FAST_TICK`. The same Room.Info a second time (a handler that an import left behind) is ignored (`ataxiaTemp.mnemArrival`): it had put
0.5 s over the 0.15 s of an empty arrival in about 1,360 arrivals of 8 records (OURS; none under 0.3 s).

**Where a wade's time goes (OURS, raw records, 2026-12-22 and 23).** Serpent to ripple 8, 1,162 s: fight 50.4%, our own pause 19.9%, boon screens 14.8%, waiting for
balance 11.3%, steps 2.0%, glances 1.7%. Runewarden 12-23: 46.1 / 26.0 / 13.1 (boon) / 9.3 (balance).

```
_exploreTick():
  not explore.on            -> return
  not inMnem()              -> _exploreStop("left Mnemosyne")   -- leave-tower check runs BEFORE the pause gate
  explore.pausedAtBoon      -> return          -- paused at the boon screen; don't navigate
  explore.moving            -> return          -- one move per clear; await arrival
  _roomHasDenizens()        -> return          -- basher is clearing; wait
  dir = _nextExploreStep()
  if dir: _exploreMove(dir)
  else:   _exploreStop("grid fully swept")
```

The `explore.moving` flag is the **one-move-per-clear guard**: `_exploreMove` sets it, and it clears only on the `gmcp.Room` arrival (or the move timeout below), so a burst of `targets updated` events during a fight can't stack up steps.

### Move retry / timeout

**The step watch (v4.7.666, 2026-12-14).** The first send of a sweep step by `lvmove` is watched every
`STEP_POLL` (0.25 s) by `M._stepPoll`, from the game's queue lines (trigger `mnemosyne/114` ->
`M._stepQueueLine`): `[System]: Added LVMOVE to your free queue.` (it waits) and `[System]: Running queued free
command: LVMOVE` (it ran). Added, never run, still in `fromRoom`, and able to move (`M._stepAble`: the swarm's
`S._moveAble`, balance, equilibrium, not bound, paralysed or stunned) for `STEP_LOST_AFTER` (1.5 s): a clear of
the free queue took it (a `queue addclear free`, `cq all`, an `addclearfull` round). The move ends and the TICK
decides again (`the step <dir> left the queue without running ... -- deciding again.`), so every hold (the bleed,
hidden health, fracture, Haemophiliac, spawn), the lava crossing's gate, the pauses, a denizen and the swarm see it
first; the first version (b9116afe) re-sent the step past all of them (its Gemini review). The next step is no second
move: the game said the first never ran, and `queue addclear free lvmove` replaces any copy. While an escape or the
swarm owns the move (`M._swarmOwnsMove`: `escapeMode`, `swarmHold`, `seclusionSentAt`, `tumbleDir`, a swarm move
watch, a swarm state) the watch stops and the timeout below keeps the step; so does the lava exit; after
`STEP_LOST_MAX` (2) hand-backs in one room the next step is not watched. A step that ran, a step with no Added line
(queue alerts off), a retry and a numb-first step keep the timeout below, still counted from the send. The watch's
state is session state on `ataxiaTemp` (`mnemStep`, `mnemStepLost`), cleared on arrival, ripple, sweep-end pause
and load.

A step that produces no arrival within `MOVE_TIMEOUT` is retried, then condemned. `_exploreMove` records `fromRoom`/`fromDir` and arms `M._explMoveT`:

```
after MOVE_TIMEOUT:
  if MAP.current is still fromRoom:            -- the move didn't take
    if tries < MOVE_RETRIES: re-send same exit  -- lag / transient prone
    else: mark exit failed[fromRoom][normDir(dir)] = true   -- stop retrying a wall
  moving = false; _exploreTick()
```

A condemned exit is recorded per-room in `explore.failed` (keyed by canonical `MAP.normDir`). Every way a move
can fail writes it: `Room.WrongDir` (`M.onWrongDir`), the wall line, the move timeout.

**A step that waits for equilibrium has not failed (2026-12-07).** The timeout first reads GMCP
(`gmcp.Char.Vitals.eq`; not the balance, which the basher keeps down in every fight). While it is down and we
are still in `fromRoom`, the step sits in the server's `free` queue: the timeout says once `WAIT -- the step
<dir> waits in the queue for our equilibrium; not re-sending it.`, re-arms itself, and neither re-sends nor
condemns, up to `MOVE_QUEUE_WAIT` (30 s, longer than the equilibrium watch's tries); then `M._endQueueWait`
says `equilibrium down N s while the step waited for equilibrium -- re-deciding (exit kept).` and the sweep
decides again, with no condemned exit. A denizen in the room ends the wait at once, in the timeout and in
`M._exploreTick` (while `moving` holds the tick returns early, so the swarm's `S.onTick` and hit and run would
never decide). The step may still sit in the server queue; an attack's `queue addclearfull` replaces it. In the
Margam wade (`kb/raw/live/2026-12-07_disrupted_eq_stuck_margam.txt`) the equilibrium stayed down three minutes
and the explorer printed `room clear -> moving w.` every 10 s (one re-send, then a condemned real exit and the
same pick again), with no word of why. The equilibrium itself is the job of the equilibrium watch
(`.claude/projects/curing/README.md`, "The equilibrium watch").

**A walk on the edge our own wall stands on is a leap (2026-12-07).** `M._exploreMove` reads
`swarm.wallRaised[here]` (the walled edge's long direction): when the step goes through it, the step is
`leap <dir>` (`mountjump` from the saddle, through `ataxiaBasher_mountVerb`) from the start, and the echo says
`(our wall stands there: leap w)`, and `ataxiaBasher_jumpSent` records it. With `mnem swarm leap off` it stays a walk;
with a leg out on foot ("Both of your legs must be free and unhindered to do that.", the raw file) it walks and
the echo says `a leg is out: no leap`. Before, every sweep step was a
walk and the wall was left to the `A wall blocks your way.` reflex (`M.onWallBlocked`).

**A condemned exit is never routed or sent again (v4.7.605).** Until v4.7.602 only the current room's own pick
read `explore.failed` (`usableUnexplored` -> `M._stepRefusal`). The backtrack (`M._backtrackStep`) and the
patrol (`M._nextPatrolStep`) took their first step from `MAP.path` / `MAP.pathKnown`, which did not read it, and
`MAP.pathKnown` infers a link from a neighbour's reported opposite exit, so the refused exit came back on every
call. Live, 2026-12-04, ripple 44: "room clear -> moving n." and "wall (n, server) -> condemned; rerouting."
again and again, in a burning room whose exits were northeast and south only. Now:

- `MAP.path(from, to, blocked)` and `MAP.pathKnown(from, to, blocked)` (005) skip each step for which
  `blocked(room, longDir)` is true, also a link that only the reverse inference made. The explorer passes
  `condemnedStep` (008). It reads only `ataxiaTemp.mnemWalls.noExit`, which `M.onWrongDir` writes: the
  server's own word that the exit does not exist. The other marks in `explore.failed` (the move timeout,
  the wall line, the ice-slip cap) can stand on a real exit (a queue wipe or lag times a walked edge out),
  so they keep their old reach: the room's own pick only. The deep review of v4.7.605 found that a timeout
  mark on a walked edge, read by the routes, cut a part of the grid off for the rest of the ripple. The map
  window (006) calls `MAP.path` without `blocked`.
- **The room's own exit list decides its doors (v4.7.606).** `MAP.pathKnown` infers a reverse link from a
  neighbour's exit only by a direction that the room's own list has (`mayLeave`, 005): the neighbour's
  report says where a door leads, and never makes a door. A room whose list we never read (a stub, or a
  room crossed blind, with an empty list and no "There are no obvious exits.") keeps the old inference.
  This is the root of the ripple 44 loop: the room's exits line read northeast and south, and its northern
  neighbour's south gave it a north on every call.
- `M._exploreMove` refuses a new pick of a direction that is condemned from the current room. It sends
  nothing, echoes "not moving <dir>: the server said there is no exit <dir> here; rerouting." and re-ticks.
  A retry of the move in flight is not a new pick.
- **The backstop (the maintainer: "It should've realized that after sending the message 3 to 5 times"):**
  `ataxiaTemp.mnemWalls.streak` counts each `Room.WrongDir` and each refused pick in the SAME ROOM, whatever the
  direction (v4.7.606; two condemned doors in turn used to never reach 3), with no arrival after a move between them. An arrival after a move, each ripple reset, each resume and `mnem
  explore` clear the count. A look with no move in flight does not: under dead reckoning a look can give the
  room a new number, where the refused direction is not condemned. The once-per-ripple failed-exit rescue
  clears `noExit` but keeps the count.
- **A refusal that is not for our step (T130, v4.7.854; measured, not built; OURS, 12 raw records of 2026-12-21 to 24, one reader, UNCHECKED).** `Room.WrongDir` also comes for the random step of stupidity (2026-12-23 14:10:11.744) and for the step out of a chain "in, hit, out" whose step in did not go. 23 refusals in four days: the refused direction was no exit of the room in all 23, so the map never forgot a real one. Of 530 chains that ran, 18 had their step out refused, and in 7 the step in was a slow walk ("You limp slowly southwest", blisters or a hamstrung leg): the hit and the step out are then wasted in the old room, and we arrive 1.3 to 2.6 s later with nothing queued. That was 4 times in four days, 2,409 of 12,723 health at the worst before the next way out (7,602 of 27,474 once, with a tumble out that went).
- **No manual move (v4.7.606; the maintainer, 2026-12-04: "All you have to do is LOOK or QL, identify the room
  exits, identify the room you already mapped and move to the room you haven't. There should be no manual
  movement really required").** v4.7.605 stopped the sweep at the third refusal ("move by hand"). Now
  `wallBreak` (008) runs at `WALL_STREAK_STOP` (3): it sends `ql`, so the exits line adds the doors the room
  lists (outside dementia `MAP.onExitsLine` only ADDS: a phantom door that gmcp pushes again stays, and only
  `noExit` keeps the step out from it), and re-ticks after `WALL_LOOK_SETTLE` (1 s). A third refusal within `WALL_REREAD_FOR` (60 s) of that
  look leaves through a real door of the room (`realExitOut`: a door into a room not entered first, else a
  door into a mapped one; the refused and the condemned doors never; lava never; a door a glance showed 2+
  greater elementals behind never (`M._greaterHeld`, v4.7.606: if only held doors are left the sweep waits
  `WALL_HELD_WAIT` 5 s with an echo, it does not stop); a door into a room that panicked us twice this
  ripple last (`M._panicHeld`, v4.7.619: `S._maybePanic` counts each panic out of a room in
  `ataxiaTemp.mnemPanicRooms`, which `M.onRippleReset` clears; from the second panic the sweep and the
  backtrack take every other door and target first, go round that room where a way round is open (`routeTo`, v4.7.860), and go back in
  only when nothing else is left, with the echo "only doors into a room that panicked us twice are
  left". The death of 2026-12-04, ripple 29: six walks into room 64329, five panic tumbles out, death
  on the sixth); the hazards of `M._stepRefusal` in the first pass
  only). That step runs the tick's gates first (`M._navRefusal`, `M._roomHasDenizens`): a refusal or a
  denizen schedules a tick and keeps the phase. The arrival ends the count AND the look time (`rereadAt`, v4.7.606:
  a `ql` in room A must not make room B skip its own look). The look is keyed on time, not on the room, because
  under dead reckoning a look gives the room a new number. Only a room that lists no other door stops the sweep:
  "the server refused <dir> and this room lists no other exit", or "... no exits were read for this room" when
  the list is empty and no "no obvious exits" line came (no data is not no exits, v4.7.260).
- **Dead reckoning is disarmed at each give-up (v4.7.606).** `MAP.drArm` is set when a sweep move is sent and
  the first room event after it is credited as the step. A refused move left it armed, so wallBreak's `ql`
  moved the map one cell into the wall. `disarmReckoning()` (008) runs in `onWrongDir`, the move timeout (the
  give-up and the numb-wait branch), the ice and the wall caps and the fall/gravehands cap. A retry re-arms
  through `_exploreMove`. `M._disarmMove` (the swarm taking over) does not: its move may still land.

Tests: `test_mnemosyne.lua`, the cases after "pathKnown routes over the exit graph". Each part, reverted,
fails one of them (the patrol's `blocked`, the arrival reset, a reset on a look, a route that reads
`explore.failed`, the `noExit` write; v4.7.606: `mayLeave`, the `ql`, the step out, the last stop).

**Rubble (v4.7.357).** "You begin to slowly clamber over the rubble that blocks your way." means the
move is happening, slowly -- and the Psion's Earthquake boon now piles rubble on our own exits. Trigger
`mnemosyne/104_Rubble_Clamber` calls `M.onClamber()`, which kills the pending timeout and re-arms the
SAME callback for `CLAMBER_GRACE` (10s), once per sent move (`explore.clambered`, reset at each arm),
and only while a move of ours is in flight. Both `_exploreMove` and `_tacticalArm` store their callback
in `M._explMoveOnTimeout` for this. Without it the 5s timeout re-sent the step (restarting the clamber)
and, after `MOVE_RETRIES`, condemned a real exit; a tactical retreat was handed back as failed.

**Dizziness (v4.7.426).** "The ground seems to tilt and you fall with a thump." fails the move,
knocks us prone and TAKES balance (user, 2026-10-15), and the dizziness can be uncurable (Poindexter:
"permanent dizziness"). Before this, the timeout re-sent once and then condemned a real exit. Trigger
`mnemosyne/109_Dizzy_Fall` calls `M.onDizzyFall()`, the ice-slip shape: a sweep move is re-sent
(`stand/<dir>` as the `lvmove` entry on the free queue, which waits for the balance; before v4.7.515 only the stand waited) and its timeout is re-armed for
`MOVE_TIMEOUT + DIZZY_GRACE` (8s); a tactical move is handed to `S.onMoveFailed()`, which re-sends the
swarm's own verb. Since 2026-12-04 a WATCHED swarm or kite move is taken first by `S.onDizzyFall` ->
`S.onMoveTripped` (`mnemosyne/009`, the gravehands path): the same move again, bounded by `S.GRAVE_RESENDS`; the
mounted throw ("The world spins dizzyingly around you and you sway upon <mount>, ...", `Balance used: 2.1s.`, OURS,
`kb/raw/live/fire_elementals_kite_death_2026-12-04.txt`) is 109's second pattern. Its own counter `explore.dizzyFalls` (reset with `iceSlips`) is capped at
`MAX_DIZZY_FALLS` (12), and the cap only re-decides the step: **a dizzy fall never condemns the
exit**, because the fall is ours, not the door's. For the same reason the timeout does not write
`explore.failed` while `ataxia.afflictions.dizziness` is up, so a fall line we never saw costs no exit.

**Gravehands (v4.7.593).** "The hands of the grave grasp at your ankles and throw you off balance." (the
affix Suffering of Abbadon): the move fails by chance, about 4 of 10 tries, and takes 1.0 s of balance.
Trigger `mnemosyne/125_Gravehands_Grab` calls `M.onGraveGrab()`. The swarm's own move goes first:
`S.onGraveGrab()` sends the watched move again with the swarm's verb (the bullet "The watch", below). A sweep
move takes the same road as a dizzy fall (`moveTripped`, one function for both): the same step again on the
free queue, its timeout re-armed for `MOVE_TIMEOUT + GRAVE_GRACE` (6 s), its own counter
`explore.graveGrabs` with the cap `MAX_GRAVE_GRABS` (12), the retry not spent, and the exit never
condemned. Before this, 32 of 34 grabs cost the 5 s timeout, and the second one condemned the exit. A
thornwall needs nothing: it stops no move. The evidence: `kb/mechanics/mnemosyne-affixes.md`.

### `Room.WrongDir` — server-authoritative wall (v4.7.99)

The `MOVE_TIMEOUT` path above is the *fallback*. When the server knows the direction doesn't exist it sends `gmcp.Room.WrongDir` (body = the direction), and `M.onWrongDir(dir)` condemns it **instantly** instead of eating the ~10s timeout+retry: it marks `explore.failed[fromRoom][normDir(dir)] = true`, **prunes the exit from `MAP.rooms[fromRoom].exits`** (so `pathKnown`/relayout stop routing through a dementia-faked exit — the fragmentation behind "nowhere left to patrol"), kills `_explMoveT`, clears `moving`, and `_scheduleTick`s. It only acts on an in-flight explorer move (`explore.on and explore.moving`) and normalises the server's short-form direction (`"n"` → `"north"`). Because `WrongDir` fires *only* for a genuinely nonexistent exit, it never fires for an ice-slip/dizzy fall/prone/lag (which keep `onIceSlip`/`MOVE_TIMEOUT`), so condemning outright is safe. Handler registered reload-safe (`M._explWrongDirH`, kill-before-register).

## Navigation

`M._nextExploreStep()` returns the next single **short** direction to send, or `nil` when the reachable grid is fully swept. It is a DFS sweep with BFS backtracking:

```
_nextExploreStep():
  un = usableUnexplored(current)
  if #un > 0: return shortDir(un[1])            -- 1) unwalked exit here

  best = nil                                     -- 2) else backtrack
  for num, r in MAP.rooms:
    if r.visited and num ~= current and #usableUnexplored(num) > 0:
      steps = MAP.path(current, num)             -- BFS over WALKED edges
      if steps and (not best or #steps < #best): best = steps
  return best and best[1] or nil
```

`usableUnexplored(num)` is the filter that makes the sweep both correct and terminating. It takes `MAP.unexploredExits(num)` (reported but not yet walked) and keeps only exits that are:

| Kept | Rejected | Why |
|------|----------|-----|
| planar (`MAP.OFFSETS`: n/s/e/w + diagonals) | a non-planar `up`/`down`/`in`/`out` **when the room also has a planar exit** | A grid room's *deeper* vertical exit would walk off the level and skip the boon — the 4×4 is flat |
| a `down` exit from a room with **no planar exit at all** | any `up`/`in`/`out`, and any `down` from a room that *does* have a planar exit | The ripple's entry is a *holding room whose only exit is `down`* into the 4×4 — the one non-planar move in Mnemosyne. `up`/`in`/`out` don't exist here, so they're never taken |
| not in `explore.failed[num]` | condemned exits | So a timed-out wall isn't retried, and a room whose only unexplored exits are failed counts as swept (no infinite backtrack) |

The rule reduces to: **only `down`, and only from a pure-vertical room** (the holding room) — never `up`/`in`/`out`, and never a `down` from a 4×4 room (which always has planar exits). This closes a v4.7.56 bug where a room reporting a spurious `up` exit made the explorer loop on `moving u`. The same `usableUnexplored` gates both the current-room pick **and** backtrack candidacy, so "does this visited room still have somewhere to go?" has exactly one definition. Backtracking prefers `MAP.path` (BFS over **walked edges**, doors confirmed by walking), then falls back to **`MAP.pathKnown`** (BFS over the known-exit graph ∪ walked edges) — the walked graph can fragment (dementia fakes gmcp exits, so a move's direction isn't always determinable and its walked edge is dropped), leaving a *placed*, still-`?` room the walked BFS can't reach; `pathKnown` uses the same exit graph `relayout` places all rooms from, so it still routes there (a faked exit just fails the move and self-corrects). **Failed-exit one-shot (v4.7.95):** before quitting "nowhere left to patrol", if any exit was blacklisted this ripple, clear `explore.failed` and re-decide once (`explore._retriedFailed`) — a spurious move-timeout/prone shouldn't strand a real exit forever.

### Boss hunt (patrol)

On a **boss ripple** (every 5th) the boss spawns *at the end* — after the regular waves are cleared — in one of the already-swept rooms, so "no unexplored exit left" is **not** the end of the ripple. When `_nextExploreStep()` returns `nil`, the explorer therefore does **not** stop; it enters **patrol** (`explore.hunting`) and calls `M._nextPatrolStep()`:

```
_nextPatrolStep():
  if patrolQueue empty:
    refill with all visited grid rooms (!= current); patrolLoops += 1
  strike off the room we stand in (wherever it is in the queue), rooms that are gone, lava rooms
  target = queue.head, kept until we stand in it; dropped when its route is gone
  no target: of the rooms with an ALLOWED route (patrolRoute), beside known lava first, held rooms last,
             then the shortest route, then the lower number
  return the first step of that route; nil when no room of the queue has one
```

**The nearest room first (2026-12-21).** The queue went by room number, and only its head was struck off. On a 4x4 grid with shuffled
numbers a loop took 50 steps and now takes under 24 (`test_patrol_nearest_2026_12_21.lua`). OURS, UNCHECKED: 185 hunts of December took
2,971 steps; the saving is estimated at 18 to 30 s an hour. `patrolRoute` filters BEFORE lengths are compared: no lava room, no known lava
at any hop, no step the server refused, no way up to the holding room. A room without an allowed route from here stays in the queue
until no other is left (from another room it can have one). The route searches run once for each new target: about 1 ms for 40 rooms
on the walked graph, 5 ms when every route needs `MAP.pathKnown`; a tick with a kept target runs one search (measured 2026-12-21, Lua 5.1).

**A held room is the last one (2026-12-21).** The room that the hit and run refused (`S._leaveRoomToSweep`) or that panicked us twice
(`M._panicHeldRoom`) is mostly next door, so "the nearest" walked straight back into it: the replay of 2026-12-14 (15:43:53.907) showed
that before the release. Such a room, and a room that only such a one leads to, now waits until no other is left, as in the sweep. By number it was luck.

**The way round (v4.7.860, `routeTo`).** Until then the sweep and the patrol asked for the SHORTEST way and threw the target away when that way led through a held room. So the
ground beyond it counted as out of reach, and when nothing else was left the sweep walked through the held room, although a longer way round it was open. Now the search itself
leaves out the steps into held rooms and every door that the sweep gave up on (`MAP.path(from, to, roundTo(to))`); the goal itself may be held. Only when there is no such way does it
search again as before. Held means: two panics (`M._panicHeldRoom`; also the rooms of a death), or a look through a walked door (`M._lookHeldRoom`, "After a death of ours" below). The walks
to a lava door (`lavaFreePath`) do the same. In the patrol a held room is group 3, and a room that only a held one leads to is group 4.
**A door that never worked is no way round.** `MAP.pathKnown` offers a door that we never walked as a link between two known rooms. When the sweep had given up on it (`explore.failed`: a
wall that stands, the ice, two timeouts), nothing told the search, and the step was tried again without end: 39 times in the review's probe, 10 s each. Now no search takes such a door
(`noStep`), so the sweep reaches its one second chance for failed exits. A WALKED door with that mark stays open for the second search: a timeout can stand on a real exit.

**The first pause comes after two loops (2026-12-21).** The step is nil when the queue runs out, and the tick took that for "nowhere left
to patrol": the pause came after ONE loop that found nothing, and `MAX_PATROL_LOOPS` was not reached that way. A loop is now less than
half as long, so a first loop that walked is followed by one more: about the same number of steps (two times 24, before about 50) before
the 30 s pause. A re-patrol (30 s apart, four) is one loop, as before. The second loop has its own flag (`explore.secondLoop`): a fight on
the way sets `patrolLoops` back to 0, and with that count alone a fight in the first loop took the second one away. The one retry of the failed
exits after a walked loop counts as that second loop; without the flag it was a third (57 steps for 36 in the review's replay, OURS).

It re-visits the rooms and lets the basher clear whatever it finds (the boss, or a straggler). The **boon screen is still the real per-ripple terminus** (which now *pauses* rather than stops — see [Boon-screen pause](#boon-screen-pause)); the patrol is only capped at `MAX_PATROL_LOOPS` *fruitless* full loops — `patrolLoops` resets to `0` whenever a room has denizens (so a real boss fight keeps it going), and finding new ground to sweep exits patrol entirely.

The patrol queue is built from visited **grid** rooms only: `roomHasPlanarExit` excludes the pure-vertical entry **holding room** (its only exit is `down`), because the boss spawns in the 4×4, never there — and, crucially, `MAP.path` back to the holding room returns the `up` edge, which is how the sweep used to walk `up` out of the grid. As a second guard, both patrol and backtrack reject any path whose **first step is non-planar** (`planarStep`), so `up`/`in`/`out`/`down` are never *walked* as a routing step. (The one legitimate non-planar move — the initial `down` from the holding room into the grid — is a `usableUnexplored` pick, not a path step, so it's unaffected.)

## Stop conditions

| Trigger | Path | Notes |
|---------|------|-------|
| Left Mnemosyne | `_exploreTick` → `_exploreStop("left Mnemosyne")` | `inMnem()` is the **strict** check `ataxiaBasher.inMnemosyne == true`; the room-update clears that flag the instant you enter any real (mapped) area, so the sweep stops walking/fighting immediately |
| Left Mnemosyne while paused | `"mnemosyne left"` → `M.exploreOnLeft()` → `_exploreStop("left Mnemosyne")` | A paused sweep schedules no tick, so the tick's own check never runs; `ataxiaBasher_mnemLeft` clears `inMnemosyne` before it raises the event (v4.7.665) |
| Slain | `007_Death.lua` → `M.exploreOnDeath(killer)` → `_exploreStop("slain")` | Death boots you out of the ripple (you respawn elsewhere), so a running sweep would walk/fight from the wrong place. Fires **regardless of telemetry** (the sweep runs off `inMnemosyne`, not the tracked run); no-op if not sweeping |
| Manual off | `mnem explore off` → `M.exploreOff()` | |
| Reload / auto-update | `sysLoadEvent` handler marks it off | See [Reload safety](#reload-safety) |

The **boon screen is deliberately not in this table** — it *pauses*, it doesn't stop (see below). Since v4.7.665 (2026-12-14) **neither is the end of a sweep**: the patrol cap (`MAX_PATROL_LOOPS` fruitless loops), "nowhere left to patrol" and the wall break's dead end ("the server refused ...", `008` wallBreak) call `M._exploreSweptPause(reason)`, not `_exploreStop` (see [Sweep-end pause](#sweep-end-pause)).

**A told-zero room HOLDS, it does not stop** (v4.7.263). When the game has answered
`There are no obvious exits.` for the room we are standing in (`room.exitsTextZero`, see
[04-ripple-map.md](04-ripple-map.md)), the sweep waits — bounded, ~40 × 3s — instead of falling
through to the "nowhere left to patrol" end (a stop until v4.7.665, a pause since). Stopping there was unrecoverable for the
run: `_exploreStop` restores the basher and clears `explore.on`, and `exploreOnGo` only
*un-pauses* (it requires `pausedAtBoon`), so nothing would restart it. The holding room is exactly
that case — it prints the zero line every ripple and its `down` opens on GO.

**"Nowhere left to patrol" prints its refusals** (v4.7.260). The end used to state a conclusion
about the ripple when it was really reporting our own ignorance; it now lists each remaining exit
and why `_stepRefusal` declined it.

### Boon-screen pause

The boon-offer screen marks the ripple swept, but it no longer **stops** the sweep — it **pauses** it. `M.onBoonScreen()` (called straight from the boon-offer trigger **regardless of telemetry state**) sets `explore.pausedAtBoon = true`, clears `moving`, and kills the tick / move / watchdog timers — but it leaves `explore.on = true` and the basher exactly as the sweep set it (**enabled + manual + autoLearn + no-flee**). Nothing is restored or disabled here: the basher stays on through the boon pick and into the next ripple. `_prevBasher` is preserved so the eventual real stop still restores the *original* pre-sweep basher state.

### Sweep-end pause

**A re-patrol walks its whole loop (2026-12-21).** The cap (`patrolLoops > MAX_PATROL_LOOPS`) was asked at every step, and a re-patrol
starts at the cap: its queue was filled, one step was sent, and the next tick paused again (11:35:58 "sweeping again (patrol 1/4 ...)",
11:35:59 "swept (no boss ...)"). None of the 29 re-patrols in our decision logs (to 2026-12-21) walked more than one step. The cap is
now asked only when the queue is empty, which is between two loops. Test: `test_lava_glance_2026_12_21.lua`, section 5.

**The end of a sweep inside the tower is a pause, not a stop (v4.7.665, 2026-12-14).** The maintainer: "the basher should be paused not turned off here". Live on v4.7.663 (`kb/raw/live/explorer_stop_armour_swap_2026-12-14.txt`) the boon screen had printed, but trigger 004 missed the game's new wording ("may **aid** you", not "may aide you"); the last kill left the grid empty, the patrol found nowhere to go, and `_exploreStop("nowhere left to patrol")` restored the basher: "basher disabled", "Bashing finished", and the armour swapped to pvp mid-wade. Two fixes: 004 matches `flickers of power that may aide? you`, and `M._exploreSweptPause(reason)` replaces the three sweep-end stops (the patrol cap, "nowhere left to patrol", the wall break's dead end).

**Its own state, not the boon pause** (review of e344efa7). The first version set `pausedAtBoon`, and `M._navRefusal()` then switched off what a fight in that pause needs: the Bravado clock (`fightingRoom`/`fightingAt`), hit and run (also the player's button), the swarm's pull, funnel and retreat return (`S.onTick`), the brazier and the watchdog. `explore.sweptPause = { why, at }` is read in ONE place, just before the sweep step in `_exploreTick`; everything above it runs as in a sweep, and the basher stays on. In the pause: new ground (`_nextExploreStep` gives a door) ends it at once; every `SWEPT_REPATROL` (30) s the grid is patrolled once more, at most `SWEPT_REPATROL_MAX` (4) times per ripple (`explore._sweptTries`; each try gets the QL budget back), so a boss that spawns late, flees our room or stands where we did not look is found without the user; after the last try it holds and says so, and the watchdog sends no QL during the pause. Each re-patrol is ONE loop of the grid (`patrolLoops` starts at the cap) and first resets the hold waits (`M._fightResetsWaits`) and ticks again, so the bleed, hidden-health and fracture holds are asked with fresh 20 s stall clocks: the clocks ran during the pause, and an expired one let the patrol walk out bleeding (the maintainer's rule 2026-12-11: no step while bleeding 30+). A new ripple also resets `hunting` / `patrolLoops` / `patrolQueue` and leaves `_goResumeDue`, so GO still does the per-ripple resume. The wall break's dead end pauses with `kind = "deadend"` and says "dead end -- no door out of this room", not "swept". A new ripple (`M.onRippleReset`), GO, the boon screen (it becomes the boon pause) and `mnem explore on` (patrols now, fresh tries) end it. `mnem explore status` shows `swept, fighting what comes (<why>; patrols n/4)`. A real stop stays `_exploreStop`: `mnem explore off`, death, leaving the tower (`M.exploreOnLeft` on `"mnemosyne left"`, handler id `ataxiaTemp.mnemExplLeftH`), a reload. `_exploreResume` also resets `_noExitLooks` / `_noExitHolds`.

**The boon pause keeps its refusal** (checked in the same review): `S.onTick` returns at `_navRefusal()` above `_restoreRetreat`, `_lockGoBack` and `_outHold`, so at a boon screen a spent retreat is not given back and a lock retreat does not walk back in. That is right for a finished ripple: GO's `_exploreResume` calls `S.onRipple`, which clears `retreatSpentAt`, `_lockReturn` and the lock bound.

#### What a pause suspends — and what it must not (v4.7.263)

The axis is **not** paused/not-paused. Every site belongs to exactly one of three classes:

| Class | Examples | Rule |
|---|---|---|
| **INITIATION** | sweep step, backtrack, patrol, pull, funnel re-entry, boss chase, map upkeep, wall melt | **suspend** |
| **COMPLETION** | a move in flight landing, failing, slipping, being retried | **never suspend** — doing so strands `explore.moving`, `swarmHold` and `S.state` |
| **SELF-PRESERVATION** | lava, the escape ladder, the panic tumble, the recovery loop, the tincture, a forced disengage | **never suspend** |

`M._navRefusal()` is the single owner, returning a **reason string or nil** in the same shape as
`_stepRefusal` / `_chaseRefusal`. It answers *"is navigation suspended"*, deliberately **not**
*"is the sweep running"* — the boss chase legitimately works with the explorer off — and folds in
nothing else (`inMnem` means *stop*, not suspend; `roomLava` outranks every pause; `moving` means
*wait*, not refuse). A guard that answers every question refuses everything.

Consumers: `_exploreTick` (below the swarm delegation), `_watchdogNudge` and both watchdog re-arm
sites, `_chaseRefusal`, and the **idle assess** inside `S.onTick`.

**Two traps, both of which this code fell into before v4.7.263:**

1. **`S._enabled()` (009) is deliberately NOT pause-aware.** It gates `S.onVitals`, `S.disengage`
   *and* `S.onTick` together, so adding the pause there — the obvious one-line fix — kills the
   escape ladder, the panic tumble, the tincture and the forced disengage at a stroke: the
   reported bug with its sign flipped. The gate belongs on the idle assess, at its single call
   site, never inside `_beginPull` (which *stamps* `pulls`/`entrySnap`/`swarmPullDir`).
2. **The old gate was in the wrong place**, third line of `_exploreTick`, **above** the swarm
   delegation. Every swarm state machine self-ticks through `M._scheduleTick`, so pausing the
   sweep froze the recovery loop too: at the boon screen the escape ladder fired **once** and then
   disabled itself (`S.onVitals` returns early while `recovering`, and only the tick can leave that
   state). Nothing landed, nothing re-sent an eaten `fly`, nothing enforced `RECOVER_MAX`, until
   GO — which needs the user at the keyboard, i.e. exactly the case a pause exists to survive.

The gate now sits **below** the delegation, so the swarm finishes what is in flight and the sweep
starts nothing new.

**The arrival tick is still re-armed while paused, deliberately.** A tick under suspension is a
*decision point*, not an action, and it is the only clock `S._beginEscape`'s indoor branch has —
that branch sets `state = "pulling"`, arms the hold, sends the retreat and does **not**
self-schedule. Suppress it and an indoor escape taken during the pause never reaches `recovering`,
`swarmHold` self-clears at 8s, and the basher resumes swinging at crash HP with the recovery
abandoned (the v4.7.235 / v4.7.252 family). The **watchdog** is navigation-only and does not
re-arm; `onBoonScreen` killed the outstanding one, and both resume paths arm a fresh one.

The `inMnem()` leave-tower check stays **above** the nav gate, so leaving the tower, dying, or
`mnem explore off` during the pause still runs the normal lifecycle and restores the basher.

**Resume** is shared in `M._exploreResume(reason)`: it re-asserts the explore-mode basher config (idempotent — guards a flag that flickered during the pause, notably `inMnemosyne` missed between floors), clears `pausedAtBoon`, resets the per-ripple progress (`failed`, `hunting`, `patrolQueue`, `patrolLoops`, `iceSlips`) and opens the settle window, then schedules a tick and re-arms the watchdog — mirroring the fresh-start path so the next ripple starts clean. It does **not** re-save `_prevBasher`.

Two things resume:

| Path | Trigger | Behaviour |
|------|---------|-----------|
| **GO auto-resume** | `006_Go.lua` (`^GO!$`) → `M.exploreOnGo()` | No-op unless `pausedAtBoon`. Sends `look` first (to re-establish the ripple's holding room — its only exit is `down` into the 4×4, and dementia can otherwise leave a stale room around us), then `_exploreResume("GO")`. So picking a boon + wading continues the sweep hands-free |
| **Manual** | `mnem explore on` → `M.exploreOn()` | If already `on` **and** `pausedAtBoon`, it un-pauses via `_exploreResume()` instead of complaining "already running" |

### Start guard

`M.exploreOn()` refuses unless `canStart()` passes, which requires **both** `MAP.inMnem()` **and** `gmcp.Room.Info.area == ""`. Requiring the empty area directly means a telemetry run that outlived your presence (a missed `/run_end`) can't kick off a sweep in a real, mapped area off a stale map — you must physically be in the unmapped tower.

## Basher save/restore

To drive combat, `exploreOn` forces the basher into the right mode and remembers exactly what it changed so `_exploreStop` can put it back.

```
exploreOn saves _prevBasher = { enabled, manual, areabash, autoLearn }
           _raisedBasher = (not ataxiaBasher.enabled)   -- did WE turn it on?
  forces:  enabled=true  manual=true  areabash=false  autoLearn=true  inMnemosyne=true
           if _raisedBasher: raiseEvent("basher enabled")

_exploreStop restores manual / areabash / autoLearn
           if _raisedBasher: enabled=prev; raiseEvent("basher disabled")
```

`autoLearn=true` lets Mnemosyne denizens populate `targetList[""]`; `manual=true` keeps the basher attacking-in-place; `areabash=false` stops it trying to route. The **asymmetric enable** matters: it only raises `basher enabled` if the basher was off (`_raisedBasher`), and on stop only lowers it back if it was the one that raised it — so an already-running basher is left running when the sweep ends.

This save/restore is tied to the *real* stop only. The [boon-screen pause](#boon-screen-pause) restores **nothing** — it holds `_prevBasher` untouched and re-asserts the forced config on resume — so the basher keeps fighting across the boon pick and every ripple until the sweep truly stops.

## Safety extras

### Stall watchdog

`M._armWatchdog()` arms `M._explWatchT` for `WATCHDOG` seconds and is **re-armed on every progress event** (arrival, denizen change). If it ever actually fires, nothing progressed for that long — and the usual cause is a **stale GMCP snapshot**: we actually moved, or the room actually cleared, but Achaea never pushed a fresh `Room.Info` / `Char.Items`, so no event ever woke the machine. The fire body is extracted to `M._watchdogNudge()` (so it's unit-testable without a live timer), which:

- **no-ops while a move is in flight** (`M.explore.moving`) — the move machinery owns that: `MOVE_TIMEOUT` for a lost move, `onIceSlip`'s `MAX_ICE_SLIPS` cap for a stuck icy exit. A `ql` here would be seen by the arrival handler as an arrival and reset the ice-slip counter, livelocking the sweep on one exit (an adversarial-review finding);
- otherwise sends **`ql`** (quicklook — the codebase idiom for a room/denizen refresh, needs no balance) to force the server to re-push room + contents. That fires `gmcp.Room` / `"targets updated"` — the events the explorer already listens on — which re-arm and re-tick it on fresh data, unsticking a stale-GMCP park;
- calls `_scheduleTick()` directly too, so it re-decides even if the `ql` yields no event (clear-but-parked room → the tick moves on);
- if denizens are still present, also echoes the mid-fight hint (`mnem explore off` if stuck) — a wandered-in unlearned mob or a hard affliction can genuinely park a room.

It never hard-stops on its own; it re-arms and keeps watching.

The **arrival handler** (`M._onExploreRoom`, extracted for testing) closes the other half of that livelock: `gmcp.Room` fires for *any* room re-push, not just a move, so it only ends a move (`moving=false`, kills the move timeout) on a **genuine arrival** — "moving AND the room actually changed from `explore.fromRoom`". A same-room re-push (our watchdog `ql`, the target-not-here `ql`, a stray re-send) is treated as *not arrived yet*, leaving the in-flight move / ice-slip loop intact.

### Reload safety

`M` and `M.explore` persist across an uninstall→install, but the tempTimers do not — so a live sweep would be left half-alive with the basher still force-mutated. The `sysLoadEvent` handler zeroes `explore.on`/`explore.pausedAtBoon`/`explore.moving` and drops `_prevBasher`, so a reload never resurrects a partial sweep (or a leftover boon-screen pause); you re-issue `mnem explore on`.

### Progress echoes

The sweep narrates itself (`M._exploreEcho`, prefix `[explore]`) so you can follow it live:

- each step: `room clear -> moving <dir>.` (a stalled retry echoes `retrying <dir> (no arrival)`);
- once per occupied room (tracked by `explore.fightingRoom`, not every tick): `clearing this room (N denizen(s)) -- basher on it.` — `N` from `denizenCount()` (killable, own-denizen-excluded);
- the start / stop / boon-screen pause / resume / fully-swept transitions each announce themselves (the boon-screen echo says the basher stays on and to `mnem explore on` to resume; resume echoes `resuming the sweep (<reason>)`).

### Icy rooms

Some rooms are icy: leaving can print **"You slip and fall on the ice as you try to leave."** (mounted: **"Your mount slips and falls on the ice as you try to leave."** -- matched since v4.7.369; before that a mounted slip waited out the move timeout and condemned the exit). On ice, mounted or not, moving **requires** balance but a slip does not **take** it (user, 2026-09-30) -- so the free-queue re-send fires on the slip line — the move fails (you fall prone) but the *exit is fine*. Trigger `011_Ice_Slip.lua` calls `M.onIceSlip()`, which (while a sweep move is in flight) re-sends the stand+move and re-arms the move timeout, **without** touching the failed-exit budget — so the explorer keeps trying until it actually leaves rather than condemning a good exit. Capped at `MAX_ICE_SLIPS` re-sends (then the exit is marked failed, so a permanently stuck exit still yields). `explore.iceSlips` resets on each fresh move.

**A TACTICAL slip is a different problem (v4.7.243).** `_exploreMove` sends a bare `stand;<dir>` **walk**. That is exactly right for a sweep step and exactly wrong for a swarm retreat, which was a `leap`/`backflip` — and a walk into our own standing icewall fails *silently*. The caves-beneath-Kuthalebak death log shows the loop: `pull move lost -- retry 1 -> n`, then `You slip and fall on the ice as you try to leave`, then `slipped on the ice -- up and going again`, against a room reporting `An icewall is here, blocking passage to the north`. Fifteen of those is **thirteen seconds** standing in the room we are fleeing, at ~2,150 HP/s.

So when `M.explore.tacticalMove` is set, `onIceSlip` does **not** call `_exploreMove`. It clears `moving`, kills the move timer and hands back to `S.onMoveFailed()`, which restores the route anchor, re-arms the hold and re-sends the swarm's **own** verb via `_tacticalGo`, bounded by `S.PULL_RETRIES`. The budget is separate too: `MAX_TACTICAL_ICE_SLIPS = 3`, because fifteen re-sends is defensible for an idle sweep and indefensible under fire.

`onIceSlip`, `onWallBlocked` and `_exploreMove` all also refuse outright while `S.moveLocked()` — see the movement lock in the swarm section. A tactical slip under the lock is not even counted against the budget.

## Downtime between rooms (2026-12-14)

The maintainer, 2026-12-14: "do what is best to clean up the downtime in ripples". MEASURED, OURS:

| What | Number | Source |
|---|---|---|
| First step after a fight that took about 5.5 s (`MOVE_TIMEOUT` 5 + the silent retry) | 211 of about 411; 72 of 85 with balance down at the send, 0 of 7 with it up; about 10-14 s per ripple | the PM session's count over our wade of 2026-12-11 (81 ripples) and the decision logs (checked 2026-12-10 and 2026-12-14); not re-run here |
| A step from a room that had no fight that was slow | about 2% | the same count |
| Glance timeouts (`no exits line within 1s`) | up to about 6 s per ripple | the same count |
| The last decision row before a glance timeout | 519 of 607 balance down (eq=1 bal=0), 21 equilibrium down, 5 both, 62 both up | `decisions/2026-12-11_075038_Serpent.log`, `2026-12-11_103623_Serpent.log`, `2026-12-14_075051_Serpent.log` in the profile; a `facts` row can be up to a second older than the glance |

**The causes.** (1) The step waits in the `free` queue for balance after the kill; the gold trigger
(`clean-up/004`) sent `queue addclear free <gold>`, which deletes a waiting step, and nothing noticed until
`MOVE_TIMEOUT`. Any other clear of the free queue (`cq all`, an `addclearfull` round) does the same. (2) A glance
sent off balance gave no exits line. PLAUSIBLE that GLANCE needs balance: the decision logs only, no captured
refusal (the gags delete "You must regain balance first.").

**The fixes (v4.7.666).** The gold goes on the `eqbal` queue with a plain add, one entry at a time (`ataxia_queueGold`,
`misc_scripts/038`); the step watch above hands a step that the game took and never ran back to the tick, 1.5 s
after we can move; a glance waits for balance and equilibrium (the GLANCE recon table). Live check: `docs/live-checks.md` (v4.7.666).

## Tuning constants

| Constant | Value | Meaning |
|----------|-------|---------|
| `TICK_DELAY` | `0.5` | Debounce on **arrival**; let the new room's `Char.Items` (denizens) load before deciding. `FAST_TICK` after an ordinary step whose List the Room.Info claimed (`M._arrivalSettle`, 2026-12-21) |
| `FAST_TICK` | `0.15` | Debounce on a **denizen change** (a kill); `denizensHere` is already current, so react fast |
| `MOVE_TIMEOUT` | `5` | A move producing no arrival within this → retry / unstick |
| `STEP_POLL` | `0.25` | Seconds between two looks of the step watch (v4.7.666) |
| `STEP_LOST_AFTER` | `1.5` | Able to move this long, the step added and not run: it was cleared, the tick decides again (v4.7.666) |
| `STEP_LOST_MAX` | `2` | Hand-backs per room; then the step keeps `MOVE_TIMEOUT` (v4.7.666) |
| `GLANCE_DEFER_POLL` / `GLANCE_DEFER_MAX` | `0.25` / `4` | A glance off balance or equilibrium waits for both, re-ticking every 0.25 s, at most 4 s (v4.7.666); since 2026-12-21 the vitals that bring both back tick it at once (`M._glanceDeferOnVitals`, 0.05 s), the poll is the backstop |
| `MOVE_RETRIES` | `1` | Re-send a stalled move this many times before condemning the exit |
| `WATCHDOG` | `30` | Seconds of no progress before a soft nudge / notify |
| `MAX_PATROL_LOOPS` | `3` | Fruitless full boss-hunt patrol loops before giving up |
| `MAX_ICE_SLIPS` | `15` | Re-send a *sweep* move this many times after an ice slip before condemning the exit |
| `MAX_TACTICAL_ICE_SLIPS` | `3` | The same budget for a swarm retreat, where each attempt costs a second under fire (v4.7.243) |
| `MAX_DIZZY_FALLS` | `12` | Re-sends after a dizzy fall before re-deciding the step; the exit is never condemned (v4.7.426) |
| `DIZZY_GRACE` | `3` | Added to `MOVE_TIMEOUT` after a dizzy fall, for the balance the fall took (v4.7.426) |
| `MAX_GRAVE_GRABS` | `12` | Re-sends after gravehands stopped a step, before re-deciding it; the exit is never condemned (v4.7.593) |
| `GRAVE_GRACE` | `1` | Added to `MOVE_TIMEOUT` after a grab, for the 1.0 s of balance (v4.7.593) |

## Commands

Dispatched from `003_Commands.lua`; a bare `mnem explore` toggles.

| Command | Function | Effect |
|---------|----------|--------|
| `mnem explore on` | `M.exploreOn()` | Start (guarded by `canStart`), **or resume** if paused at a boon (`_exploreResume`) |
| `mnem explore off` | `M.exploreOff()` | Stop and restore the basher |
| `mnem explore status` | `M.exploreStatus()` | Echo `ON` / `paused (boon screen)` / `off`, `inMnem`, `denizens`, `moving`, `next` |
| `mnem explore why` | `M.exploreWhy()` | **Why is the sweep not moving?** Per-exit refusal reasons, the grid bounding box (a box wider than `GRID` means the coordinates are wrong and every geometric refusal is suspect), the nav-suspension state, the **lava ledger** with provenance, and the map's witnessed arrival beside the explorer's armed pair — seeing those two disagree *is* the diagnosis (v4.7.259, extended v4.7.262) |
| `mnem explore` | `M.exploreToggle()` | Flip on/off |

See [05-commands.md](05-commands.md) for the full `mnem` dispatch.

## Testing

The **pure logic** is unit-tested — `M._nextExploreStep` and `M._roomHasDenizens` are exercised directly against a mocked `MAP`/`ataxia.denizensHere`, locking in the pick-here-then-backtrack order, the planar/failed filtering, and the own-denizen guard. The **timer/event state machine** (debounced ticks, the `moving` guard, move timeout, watchdog) depends on live tempTimers and GMCP and is validated in-game.

**Every fix here must be broken back**: revert the hunk and confirm the named assertion fails.
This is not ceremony — three tests in this suite have passed against reverted code and had to be
rewritten (an assertion that was nil in both worlds; a helper that *reimplemented* the code under
test; an adjacency test whose anchor tripped an earlier guard instead of the one under test).

`test_swarm_tactics.lua` mocks `ataxia.mnemosyne` because 008 is not loaded there, so any predicate
009 consults needs a **faithful stand-in** in that mock (`roomIsLava`, `edgeIsLava`, `_navRefusal`).
Without one the tests pass while the guard is simply absent — the file says so in a comment, and it
is worth re-reading before adding a cross-module guard.

---

## Swarm tactics (multi-mob rooms) — `009_Swarm_Tactics.lua`

Deep ripples pack 3-4+ roaming denizens per room. On every decidable tick the explorer
delegates first to `ataxia.mnemosyne.swarm.onTick()` (a consumed tick = no navigation/announce
this tick). Stage 1 = the **pull & funnel** loop:

- **Assess** (idle, settled arrival): killable count (`M._denizenCount()`) >= threshold
  (`mnem swarm assess <n>`, default 3; optional depth scaling `mnem swarm deep <ripple> <n>`)
  AND a **validated back-route**: planar + adjacency-verified
  (`MAP.rooms[cur].exits[OPPOSITE[fromDir]] == fromRoom`) — never "up" out of the first grid
  room, never a stale `fromDir`. No route -> fight in place (room marked no-tactics).
- **Pull**: arm a ONE-SHOT decorator (`ataxiaTemp.swarmPullDir`); the next
  `ataxiaBasher_assembleAttack` send becomes `"<attack>;<backdir>"` — swing + step-out as one
  queued line, atomic on balance (the shape of the old manual RAGEPULL aliases, deleted in v4.7.591). Consumption arms
  `ataxiaTemp.swarmHold` (gates `ataxiaBasher_tryAttack` so the next `queue addclearfull`
  can't wipe the chain; self-clears after 5s), clears `found_target` (stale-target race) and
  kills `ataxiaTemp.mobshieldtimer` (cross-room re-settarget). If no swing comes within 2.5s
  (shield branch, no target), the fallback walks out plain.
- **Funnel**: arrival in the previous room -> hold navigation; the basher fights whatever
  follows (followers arrive via `Char.Items.Add` -> "targets updated"; one `ql` re-Lists for
  never-Listed spawns). Fighting refreshes the 4s follow window; when it expires empty ->
  **re-enter** and re-assess. `MAX_PULLS` (3) per room counts only UNPRODUCTIVE cycles —
  progress refunds the budget (hit-and-run continuation, v4.7.117 below) — then the room
  is fought in place. The escape cycle has its own bound, two stalled returns per room
  ("The escape bound", below, 2026-12-07).
- **Indoors route** (`swarm.icewall`, default on). It needs the player's OWN Bracers of Frost (`S._bracers("frost")`:
  the maintainer's setting, else the artefact list) and LEAP (`mnem swarm leap`); without one of them
  `S._icewallOn()` is false and the plain pull is used (v4.7.568; before, every other player's pull sent the
  maintainer's id). No Bracers of Flame: the wall is left standing. The first escape suffix is
  `point <bracersId> <LONG back>`, `leap <back>` — swing, WALL the door we came through, LEAP
  over our own wall. **Since v4.7.515 that is truly one queue entry:** `S.decorate` sets
  `lvmove` = `stand/point .../leap <back>` and appends one raw `queue addclear free lvmove` to the
  attack, so Mudlet sends it after the attack's `queue addclearfull` and the free entry fires at
  the next balance and equilibrium. Before, the suffix was `;point ...;leap <back>` on the attack:
  Mudlet split it, and the point and leap went out raw behind a swing that had just taken the
  balance (the malagma death: the swing ran and no point or leap line appeared). `S.wallRaised` is
  still set at send time; the game's own line for our wall going up writes it again (trigger 281, `S.onIcewall`). Hold behind the wall with the longer `WALL_WINDOW`. **The wall
  STAYS UP across cycles** (v4.7.119, user-confirmed: chitin-greaves LEAP clears our own
  wall in BOTH directions): re-entry is a single eq-gated `leap <fwd>` — no melt, no walk —
  and while `S.wallRaised[room]` is set, follow-up escapes go **leap-only** (skip the
  point), firing a full balance-round sooner. A broken/expired wall degrades leap-only to a
  plain unwalled pull — acceptable, since denizens walk through walls anyway without the
  boon. The wall is melted (`point <meltId> at icewall`) only when the room is DONE — the
  assess sees zero denizens, consumes the tick so the explorer's own `queue addclear free`
  move can't wipe the queued melt, arms a short `swarmHold` (a roamer's `addclearfull`
  can't wipe it either), and — review HIGH — clears the memory only on the melt
  CONFIRMATION line (trigger 026 → `onWallMelted`); unconfirmed melts re-send on later
  empty assesses, bounded at 4 tries, after which the wall is left standing. Since 2026-12-07 the give-up
  keeps `wallRaised[room]` only when the room's icewall line came at or after the first melt try
  (`S.wallSeenAt`, stamped by `highlighting/001_Icewall`, which since then also reads the sentence inside a
  full room description): `wallRaised` is also written on our own send, before the game confirms. Then the
  sweep's step on that edge is a leap (`M._exploreMove`); else the memory goes, as before. Either way
  `S._meltGaveUp[room]` stops the melt from starting again there. `onWallMelted` and a new ripple clear them.
  **One wall, two rooms (2026-12-21):** the room behind notes the same wall when its icewall line is read there, and the melt
  cleared our side only, so the next room began up to 4 melts of nothing (10:38:41 to 10:38:49; "Nothing can be seen here by that
  name."). `onWallMelted(dir)` now also clears the note of the room behind that door, only when that note names the door back to us.
  Our own room has the same guard: a note that names another door than the melt line stays (a room can have two icewalls).
  **The room's item list outranks the note (T123, 2026-12-24).** Why: 7 of 34 of our wall orders raised no wall, and 5 of 18 melts since
  v4.7.799 went at nothing and cost 4.6 to 6.2 s each (OURS, the raw wade records of 2026-12-21 to 12-24). The game lists "a large wall of ice"
  in a room for each icewall in it. `update_stuff/003` counts them (`ataxiaTemp.icewallsHere`; List, Add, Remove), and `S._wallNoteCheck` (on
  each `gmcp.Room.Info` and on "targets updated") forgets the note of our room when none is listed and either the note is from an EARLIER visit
  (`S.wallNotedAt`, `S.wallSeenAt` against `ataxiaTemp.mnemRoomEnteredAt`) or the last wall went after the note (`ataxiaTemp.icewallGoneAt`).
  The note of the room behind goes with it (`S._forgetWall`, which `onWallMelted` uses too). It does not judge an order of this visit (the
  wall can still wait in the queue), nothing under dementia, and nothing in the sky: the sky above a room has the room's number and lists no
  wall (37 of 37 takeoffs), its List comes 2 ms before the name that says so, and 7 of 37 landings bring no List. So a List counts only after
  the Room.Info that follows it, and the sky sets the count to nil (not known). In the same records a wall that left a ground list (29 times)
  was listed again only after somebody raised a new one (4 times). The decision row is `forget the wall`.
  **A later trip raises no new wall.** The false note had also kept the trips of a hit and run (in, hit, out) from ordering a wall, and the price
  (`S._wallCostWhy`) is asked only when a cycle begins. So `S.newWall` is false for a trip, and for a pull that began behind a standing wall: when the
  wall is gone the step in and the step out are plain (row `no wall`), also with two greaters in there. With Maklak's Promise a wall holds the followers,
  so there EACH trip asks again, at the price of the denizens that we saw in there (`S._maklakWallable(kinds)`, `S._greaterCount(kinds)`: the boss, the
  greaters and the ice of the swarm's room, not of the room next door where we ask), and so does a pull whose wall goes before our hit.
  An order in a trip's entry is written next door, before the arrival; the list does not judge it (`S._hitRun.inHitAt`).
  **An order that we delete ourselves takes its note with it** (`S._forgetUnraised`): the reset, a new tactical move, a lost entry and its re-send all put
  something in the place of the queued step out, and the way back in asks it too. No line of the game has shown the wall, so the `point` raised nothing. Until then an escape with a broken leg
  took an unexplored door, because it believed in a wall on the checked one. `docs/reviews/rca-wall-note-2026-12-24.md`.
  The order has its own record, `S.wallOrder` (room, direction, time): the game's line ends it (`S.onIcewall`; the wall is noted in the ORDER's room, also when
  our map is still next door, if that room's exits line came first), so does `There is already a wall present in that direction.` (`S.onWallStands`), and a wall that the
  room showed since the order stays noted (`S.wallSeenAt`). `Running queued ... LVMOVE` proves nothing: stupidity can eat the `point` behind it. Our vitals come before the text of the same packet,
  so the queue can have run the `point` already: the drop is remembered for 3 s (`ataxiaTemp.mnemWallDropped`), and the line puts note and move right.
  The way back in leaps only a wall that is noted (`S._leapsIn`); a "wall" cycle with no wall walks in. The same at the landing: `S._enterFunnel` waits behind a wall (8 s) only
  when one is noted on either side of our door (`S._wallBehindUs`), also after a re-send that had taken the order. A load ends the order with its note (`S._endWallOrder`).
  **Whoever picks a door asks `S._wallStands(room)`**, not `S.wallRaised`: a wall that is only ordered (`S._wallOnlyOrdered`) shuts no door, for a way out deletes the order
  (`S._backDir`, `S._clearedDoor`, `S._panicDir`, `S._wallOnDoor`, the way to the open sky, `K.outDir`), and `S.moveVerb` asks the same. When that wall rises after all,
  `S.onIcewall` sends the waiting step again as the move that crosses it, the panic's step too.
  **Does a crowd get a new wall at all?** `S._crowdWall`: yes by default (the maintainer, 2026-12-22). `mnem swarm icewall maklak`: only with Maklak's Promise,
  or before two greater elementals; a wall that stands is leapt either way. The count behind the setting: `kb/mechanics/walls-and-jumps.md`, "Does our icewall hold them?".
  `wallRaised` stores the walled edge's LONG dir (the panic tumble avoids it) and is wiped
  only on a GENUINE ripple change (`S._wallsRipple`) — a mid-ripple `mnem explore off/on`
  restart keeps it (review MEDIUM: walls are physical). ALL tactical moves LEAP
  (`_tacticalGo` sends `cq all` and the `lvmove` entry `stand/<jump> <dir>` — see *Which jump* below; review CRITICAL: the indoor low-HP retreat
  crosses the walled funnel edge — a plain walk livelocked the anti-death ladder). The way back IN is the one exception
  (`S._reentryWalks`, "The way back in is a walk" below).

**Wall-leap navigation** (`M.onWallBlocked`, trigger 025, v4.7.119, user-directed): "A
wall blocks your way." / "A wall bars your path." during an in-flight explorer move —
ANY wall, ours or an affix's — replaces the walk with the `lvmove` entry `stand/leap <dir>`. The exit is
real, so it is never condemned; the already-armed move timer keeps watching (its
walk-retry just earns another wall line → another leap), and the ice-slip budget bounds
it. `766_Wall`, the handler for a walk of ours outside the sweep, is gated off while exploring:
its jump would `addclearfull`-wipe the explorer's queue (`.claude/projects/basher/01-architecture.md`).
  **Live-validated 2026-07-26** (3-troll room, no deaths, melt-era cycle). Lines: leap "You
  bunch your powerful muscles and launch yourself in a majestic leap <dir>wards."; melt
  "You send a lash of fire to strike the icewall to the <dir>, and it quickly melts." NOT
  atomic: `point` fires on the NEXT balance, `leap` on equilibrium (~7s escape; the 8s
  swarmHold covered it; leap-only cycles are faster). **Without Maklak's Promise denizens
  WALK THROUGH icewalls** — the wall paces the fight rather than barring it; with the boon
  it should impede (seen once: `kb/mechanics/mnemosyne-affixes.md`, "Boons that cancel it"). Since 2026-12-01 the boon is flagged
  (`mnemMaklaksPromise`) and the hit and run walls its door with it at any count ("Followers
  and the boons that shed them", below); the ordinary pull's wall rule is unchanged.
- **Outdoors swarm-followed** (`swarm.kite`, default on): followers >= threshold in the
  funnel, and `S._canFly()` (see *When flight is not an option* below) → `fly`; the
  decorator turns every attack into `land;<attack>;fly` (ground contact
  only for the swing). Below threshold → `land` and finish grounded. If FLY needs balance the
  trailing fly is simply rejected that round — degrades to grounded fighting, never wedges.
  Flight is landed on every reset (boon screen / stop / death) so it can't leak into a wade.
  **Live-confirmed 2026-07-26** (ring of flying): fly line `The ring of shining metal carries
  you up into the skies.`; land lines `You begin to descend, the wind whistling past you...`
  + `You land easily, back on the ground again.` While airborne, melee cannot reach us and
  our passive psychic damage keeps ticking; the grounded swing window absorbs one round
  (observed: thrall hinder + treemite leg break) — the kite's designed price. Still open:
  whether the TRAILING fly fires after the swing consumes balance (watch for "carries you
  up" after every swing round; two consecutive grounded rounds = balance-gated → switch to
  the dispatch-gated fallback).
- **Low-HP escape** (`swarm.escape`, default on, `escapeAt` 35%, land at `recoverAt` 95%
  AND affliction-free — broken limbs are afflictions, so restoration finishes airborne;
  kept defences blindness/deafness/curseward/insomnia never hold the hover):
  HP-gated ONLY (a two-mob chip-down killed below the swarm threshold). Outdoors, and only
  where hovering is actually viable (`S._canHover()` — see *When flight is not an option*
  below) -> fly and hover (state `recovering`, attacks hold-gated, 2s re-checks, 60s cap) --
  flight works with every limb broken, unlike `touch shield`; land + resume when healed.
  **LIVE-VALIDATED
  end-to-end 2026-07-27** (Blazing mountainside: 19% -> fly -> hover-heal to 99% through the
  smoke -> land -> resume). **Landing settles, never decides** (v4.7.125): airborne gmcp
  Char.Items reflects the SKY (denizensHere empty), so the landing tick is CONSUMED and the
  arrival settle window opened -- the land's Room/Items re-push supplies real ground data;
  handing the tick back immediately walked out of a still-mob-filled room as "clear".
  Blazing affix: ~725 fire on grounded entry, ~511 asphyxiation per ~5s while hovering (the
  hover still out-heals it). Indoors -> plain
  retreat to the cleared room (no swing) and cure while fighting the trickle; no route ->
  shield-in-place remains. SLC's both-arms flee is inert in the tower (fixed-direction blind
  runs); the swarm module owns tower escapes.
- **Roll Hide only adds the tumble (v4.7.814).** From v4.7.223 to v4.7.813 the boon took the icewall away (`mode = "pull"` indoors) and the step out
  was always the tumble. Now a pull goes as without the boon: indoors the icewall and the leap (the maintainer, 2026-12-22: "We can also icewall and leap"; the wall paces them, for they walk
  through it without Maklak's Promise), else a walk. No new wall when it costs too much (`S._wallCostWhy`). **A pull WALKS (or walls and leaps) out and an
  escape TUMBLES** (the maintainer, 2026-12-22: "if we are trying to funnel, then walk out, else if we are trying to escape then tumble
  or whatever we have the boon for"). `S._outTumbles()` decides, asked by `S._escapeCmds`; the rows `walk out`, `wall and leap out` and `tumble out` of the
  decision log carry the reason.

  | The step out | Roll Hide held |
  |---|---|
  | A pull, or a hit and run for the count alone | a walk; a tumble when ONE round of all in there reaches the escape line |
  | A hit and run for hard hits (it runs to heal) | a walk; a tumble from a kind that is known to follow (`S.chases`), under `returnAt`, or when TWO rounds reach the escape line |
  | Either, with: out first and no hit, dying fast, a lock forming, Prey, a swarm that followed the last way out (`S._pursued`), a denizen that summons us back, hidden or unknown health | a tumble |
  | An escape (the panic, the ladder, the lock retreat, the player's ESCAPE) | always a tumble through the way back, also through our own icewall there (a leap sheds nobody), but a leap over a wall that Maklak's Promise makes a barrier (`S.moveVerb`; until v4.7.813 the ladder leapt unless Prey was on, and a leap sheds nobody) |

  **A walk does not use up the tumble (`S._tumbleUnused`).** The landing of a pull spends the one retreat, and three that follow stamp "the swarm follows every retreat". With the
  boon in hand both said no at 30% next door (found by the review, before the release: `docs/reviews/rca-walk-spends-the-tumble-2026-12-22.md`). So `S._noteLanding` records a
  pull's landing without a tumble (`ataxiaTemp.mnemWalkedOut`: room and ripple), and in that room, with a denizen there, `S._spentExemption` answers "shed" and
  `S._retreatBlock` does not refuse for "followed". The landing of the tumble ends it. An ESCAPE's landing gives none: what comes there we kill, as before.
  Not through the door back to the rest of them: `S._trackLeft` keeps the ids that were in the room of the pull, less each one slain and each one seen where we landed, and while one is
  left that door is refused (`S._doorToTheRest`: "the way out goes back to 3 that did not follow"). A cleared room next door is taken.

  Why: the tumble's balance is 5.5 s (48 of 49 tumbles of 2026-12-22, OURS, with Acrobat: we are out at once and pay next door), so a cycle was one hit in about 7 s.
  After a tumble the game's line "Your inelegant departure sends your pursuers reeling in confusion." (trigger `mnemosyne/162`, `S.onShed`)
  makes the funnel's window 0 (`S._shedHere`). Then we wait for our own balance, 8 s at the most (`S._shedBalanceWait`), and only then choose the way back in: an entry made at the landing cannot
  run before the balance, and it named its step out from the old health. The chase record now counts a walk under Roll Hide, and drops the landing of a tumble.

- **Roll Hide panic** (`swarm.panic`, default on, needs the `mnemRollHide` boon): at
  `swarm.panicAt`% HP (default **35** since v4.7.218 — the old 40 is migrated once, behind a
  persisted `panicAt35` marker so `mnem swarm panic 40` stays typeable) OR the absolute
  `panicHp` floor (3000), tumble out through a non-swarm exit — the boon sheds ALL pursuers.
  10s cooldown, except back in the room the last panic fled (2026-12-17, `S._backInPanicRoom`): once we have
  stood in another room since (`ataxiaTemp.mnemPanicFrom`, `away` set on arrival by `S.escapeCheckRoom`), the
  cooldown does not hold there for the panic floor, nor for a rate alarm made of a hit taken in this visit
  (`ataxiaTemp.attackHits` after `mnemRoomEnteredAt`). The warm memory of the old visit alone still waits out
  the cooldown, so a hit and run or a judged return is not tumbled straight back out. From the death of
  2026-12-15 11:58:59: back in the four robed dwarves 7.8 s after the panic out of them, at 100% with balance,
  the panic was refused ("the last panic was 7.8s ago (cooldown 10s)"), and we died 1.98 s later. The replay
  `src_new/tests/replay/scenarios/2026-12-15_115859.lua` (it needed `ownDenizens`: our falcon and phantom
  grizzly bear) now tumbles se on the first alarm after the volley (57.734, 67%); tests
  `src_new/tests/test_panic_back_in_room_2026_12_17.lua`; live check 450. The panic's row says "back in the room
  the last panic fled, N s after it: no cooldown".
  **Then it HEALS THERE (v4.7.218)** rather than dropping to `idle`. Until v4.7.218 the tumble
  handed straight back to the explorer and the `swarmHold` self-cleared in `HOLD_TIMEOUT`
  (~8s), so we navigated back into the room we had just fled, still at panic HP — the boon's
  entire value spent on an immediate return. It now enters `recovering` with
  `S.recoverGround = true`, held until `recoverAt`% AND affliction-free, then hands back for
  the next run-in. That is the hit-and-run cycle the boon exists for (user, 2026-08-06: "the
  denizens wont follow so we can use this to our advantage to heal up and then do hit and run
  tactics").
  A **ground** recovery is not a hover and differs in two ways: a denizen arriving ENDS it
  (standing attack-gated at panic HP while something hits us is worse than fighting it), and
  it never sends `land` — it never left the ground. `_maybePanic` also refuses while
  `state == "recovering"`: Roll Hide already shed them, so a repeat tumble sheds nothing and
  only walks us off the sweep (previously only the 10s cooldown stood between a slow heal and
  a tumble every ten seconds). Since v4.7.482 it also refuses, at any HP, once a retreat has
  landed, except the reckless reveal of v4.7.506 and the lethal-hit and arms-out exemptions of v4.7.514
  (see "One retreat, then we fight"). The lock retreat's exemption (2026-12-01) is not the panic's.
  Since 2026-11-30 it also fires on DYING FAST (now, or within `dyingFastMemory`) above the panic
  floor, in place of the mountjump; the basher's danger level asks it first (`S.panicFirst`); and it
  refuses while a last stand's shield is queued and not up (see "An escape waits for the
  equilibrium").
  **With the explorer off (v4.7.676, death 2026-12-14 15:25:38).** `S.panicFirst` and `ataxia_escapeOwnsEq`
  ask `S._panicGateWhyNot()`, not `S._enabled()`: swarm tactics on, the basher on in manual-movement mode,
  and in the tower (`ataxiaBasher.inMnemosyne`); the explorer may be off, as for the Magi kite (v4.7.543).
  Before, a player walking by hand into 2 fire elementals got "cannot leave this room -- the explorer is
  off" with Roll Hide and 2 exits ready, and the last stand's shield let the ash flare through. Only the
  basher's ask (`S.panicFirst`) starts the shed with the explorer off; with it off `S.onVitals` still keeps
  the dying-fast memory (`S._dyingFastAt`), the one-retreat latch (`S._handLatchCheck`: the room clear and
  fit, or a new ripple; `ataxiaTemp.mnemSpentRipple` is stamped when a retreat starts and lands
  (`S._noteRetreat`, `S._noteLanding`) and cleared with the latch; a retreat that never landed in 15 s is
  forgotten and spends no latch, as `S._checkPursuit` does with the explorer on) and the left-alive marks. The recovery after the tumble normally ends in `S.onTick`,
  which runs only from the explorer's tick; with the explorer off `_maybePanic` starts its own clock
  (`S._handRecoverTick`, every `RECOVER_TICK` s, the id on `ataxiaTemp.handRecoverT`, killed by `S.reset`).
  It holds the attacks, holds while our tumble is still leaving, and ends when healed (`S._recoverHealed`),
  at `RECOVER_MAX`, when company arrives (fought here), or when the gate closes; the explorer coming back on
  hands it to the explorer's tick. No confirming DIAGNOSE and no way back in: the player moves. With the
  explorer off the map's way back (`S._backDir`, from `explore.fromRoom`) is often not valid, so the door
  comes from the ranked scan.
  **A recovery that ends HEALED ends escape mode** (`S._recoverEndHolds`, v4.7.676): the explorer's recovery
  end, the affliction-stall landing (`S._recoverWatch`) and the hand recovery. A hover never changes the
  room, so escape mode stood until its 12 s timer, and on 2026-12-14 at 15:37:38 the basher held every
  attack at 100% for 7.7 s. At the cap, not healed, it stays.

- **Vitalising Tincture** (`S._maybeTincture`, v4.7.241, needs the boon): 33% of maximum
  health on a 20s cooldown -- the largest single heal in the system, ~6,000 at tower pools, and
  the ladder previously ignored it. Fires at `escapeAt` from `S.onVitals` **before** the
  flee/panic decision, because a third of our health back may mean the retreat is unnecessary.
  **`ataxia.mnemosyne.tinctureCmd` is nil by default** -- the command that imbibes a nutritional
  formulation is unconfirmed, and guessing commands is how bare `BOONS`/`PERFORMANCE` shipped
  broken. Inert until set.

- **Class cure at 3 afflictions** (`ataxia_loadCure*`, `can(x)/003`, v4.7.484): the bash round
  carries it, and during a recovery the prompt sends it, because attacks are held there and no
  round runs. It waits while we leave a room (`escapeMode`) and while a tumble is in the air or
  still queued (`S.moveLocked`, `S._retreatInFlight`): a `free` queue waits for equilibrium too, so
  a cure sent then would delay the tumble. The Miracle boon needs no code. A boon's permanent
  affliction does not count (v4.7.495, "A boon's permanent affliction must not hold a recovery"
  below). Full rule: `kb/afflictions/class-cures.md`.

- **Forced disengage** (`S.disengage(reason)`, v4.7.215): leave on a TACTICAL judgement rather
  than an HP reading. The ladder above is entirely reactive, which is useless against an enemy
  whose kill pattern is "apply an unsurvivable lock, then wait" — by the time HP crosses
  `escapeAt` we are locked, and a locked character cannot be relied on to execute an escape at
  all. Callers that can RECOGNISE a losing pattern get to leave while we can still obey.
  Everything downstream is the proven ladder (hover outdoors / pull back indoors) including
  the recovery gate, which is what makes it a real disengage: we do not return until the lock
  is gone. Returns **false** rather than pretending — disabled, on cooldown
  (`DISENGAGE_COOLDOWN` 10s), bound, indoors with no validated route, or with the one retreat
  already spent (v4.7.482) — and a FAILED attempt does not stamp the cooldown, so a caller that
  read the fight as lethal retries the moment a route exists. Returns **true** while a tumble is
  in the air (`S.moveLocked()`, v4.7.483), because that tumble IS the disengage. First consumer: Seasone's second phial burst (see 03-parsing-triggers). Second: the lock retreat (2026-12-01, "One retreat, then we fight" below), which leaves on our own lock stage and walks back in once healed.

**Re-entry readiness (`S._reenterReady`, v4.7.242)**: the funnel does NOT go back in just
because the trickle stopped. `_beginReenter` used to decide on one question -- *"did anything
follow?"* -- and **"nothing followed" is not the same fact as "we are ready"**: 0 followers means
the retreat worked perfectly, which it read as permission to undo it. A death log has it walking
back onto Seasone **two seconds** after a successful disengage, at 28% HP and still soft-locked.
Re-entry now needs `recoverAt`% AND affliction-free -- the SAME gate the hover uses -- and when
we are not ready it enters `recovering` (ground recovery: diagnose confirm, tumble-on-company,
`RECOVER_MAX` cap) rather than inventing a second wait.

Worth knowing why nothing else caught it: the low-HP ladder runs BEFORE the funnel branch and
would have fired at 28%, but `_beginEscape` needs a back-route and we were already standing in
the room it would have retreated to -- so it returned false and fell through. **The one moment
the ladder could not help was the one moment we walked back in.**

**The escape pull HOLDS the attack dispatcher (v4.7.235)**: `_beginEscape`'s hover branch always
armed the hold; the indoor pull branch did not, so the next attack's `queue addclearfull` --
which clears the FULL queue -- threw the queued escape away. A Seasone log shows three complete
attack rounds between the disengage and `pull move lost`. General rule for this module:
**anything we queue that is not an attack must hold the dispatcher.**

**The banner that was never true (v4.7.314)**: `_beginEscape` armed `escapeMode` and printed
`ESCAPE MODE -- attacks held until we are out` **before** resolving a route, and its no-route
branch then called `escapeOff()`, which un-mutes silently. `escapeOn` only prints when
`_escapeAnnounced` is falsy and only `escapeOff` clears it, so the death log's **six banners in
1.7s** were six arm/announce/release cycles -- each release a window the prompt dispatcher put a
full attack round through. Arming now happens only on a path that commits to leaving. The
regression test counts banners and reads `6` against the reverted code.

Three consequences of the same reasoning error, all fixed together:

- **`S.disengage` destroyed before it asked.** It called `S.reset()` -- `cq all`, tactic torn
  down -- and only then discovered `_beginEscape` could not leave. On a no-route room that is a
  destructive no-op *per prompt*. Now gated on the side-effect-free `S._escapeRouteReady()`. A
  fixed retry throttle was tried first and rejected: it delayed the documented contract that a
  failed attempt must not lock us out "the moment a route exists", and the existing test for that
  contract caught it.
- **The move could not spend the balance it needed.** The escape rides the FREE queue, a committed
  attack rides the STANDARD queue, and the attack takes balance first -- so `-> e` went out with
  nothing to backflip on. `_tacticalGo` now sends `cq all` first. **A hold stops the NEXT round
  being queued; it cannot retract one the server already holds.** Skipped in LAVA (that queued
  escape is keeping us alive) and never reached by the PULL path (whose escape rides the attack).
- **No route did not mean no exit.** `_backDir` returned nil whenever
  `explore.fromRoom == MAP.current` or the anchor is stale -- both normal after a pull, a tumble
  or a forced move (since v4.7.594 the first case asks the map, since the release after v4.7.798 the second too: "The way back while a
  pull waits", below) -- and the room had an east exit throughout. `S._escapeLastResort()` takes any
  planar non-lava exit when `S._dyingFast()` (the time-to-death watchdog, or the absolute
  `panicHp` floor -- **not** `_panicHpHit`, whose `panicAt` defaults to the same 35 as `escapeAt`
  and would make it fire always). Reuses `S._panicDir` as the scanner; echoes the downgrade
  loudly; sets `S.mode = "escape"`, not `"pull"`, since there is no verified way back in.

**One emergency, one clock (v4.7.314)**: `onTick`'s low-HP branch had no cooldown where
`onVitals` had `EMERGENCY_COOLDOWN`, so it re-entered the escape every tick. It now shares the
constant *and* `S._lastEmergencyAt`. Since v4.7.847 only an escape that was sent, or a tactic that was torn down, starts
the clock ("A refusal starts no clock", below).

**A lost move is RETRIED (v4.7.235)**: `onMoveFailed` used to go idle and rely on the next tick.
The tick is EVENT-driven, and in a stationary slugfest the gap measured **fourteen seconds**.
Bounded by `S.PULL_RETRIES`, hold re-armed on each retry.

**A leg tumble whose leg mends is sent again as a leap (v4.7.635)**: `S._tacticalGo` marks its watch
`legTumble` when it chose a tumble because a leg was out (`S.moveVerb`, "one leg out: tumble").
While the move cannot fire (off balance, stunned, bound), `S._legMendCheck` asks `S.moveVerb`
again (since 2026-12-14 on every prompt, on the queue's "Added LVMOVE" line and on the mend line; the 0.25 s watch tick is
the fallback; never once the "Running queued" line or a begun tumble says that the queue ran it); when no leg is out and the answer is no longer "tumble", it sends the move once more through
the same sender (`cq all`, then the leap or the mountjump; in Maklak's Promise wall mode it points the wall first, about 2.97 s of equilibrium, still faster than the 4 s tumble). That re-send spends none of the
`MOVE_RESENDS` and happens once. A tumble chosen for ice, Roll Hide under Prey or `leap = false`
stays a tumble. Why: the death of 2026-12-07 16:44, ripple 26: the leg healed at 23.1 while we were
off balance, the queued 4 s tumble still went out at 24.0, and two rounds in the room took 14,828 hp.
Test: `test_swarm_tactics.lua`, "a tumble from the ground whose leg mended goes out as a leap".

#### On one hurt leg the way out is a walk (v4.7.860)

`S.moveVerb` still answers `tumble` on a hurt leg, for the leap is refused there. But an escape that `S._tacticalGo` sends (state `pulling`) asks `S._hurtWalks(dir)` then, and
when it says yes the bare direction goes: about 1 s in the room and no balance, against 4 s and 5.5 to 8 s of balance (the numbers and their source:
`kb/mechanics/walls-and-jumps.md`, "On a hurt leg"). The pull's own step out walked already (`S._escapeCmds`).

| The tumble stays when | Why |
|---|---|
| both legs are out, or we lie on the ground | the walk, or the stand in front of it, is refused (the python death, v4.7.448) |
| the game refused our legs in the last 10 s (`swarmLegRefusedAt`) and we know of no hurt leg | more is hurt than our tracker knows. One leg that we know explains the line: the STAND prints it, and the walk behind it goes |
| we ride | no walk of a hurt rider is on record |
| Acrobat | the tumble is out at once |
| Roll Hide, and nothing else sheds them (`S._terrorSheds`) | the tumble sheds them, a walk does not |
| ice (`S._icyHere`), or a wall of ours on the door (`S._wallOnDoor`) | the walk slips, or is stopped |
| it is the re-send of a walk (lost, blocked by a denizen, thrown by dizziness, stopped by a wall that nobody had noted: `S.onHurtWalkWalled`, also for a pull's own step) | one walk for each order: the watch is marked `hurtWalk`, then `walkSpent` (`S._walkWatch`) |

- **While the walk waits in the queue** and we fall, the second leg breaks or our wall rises, `S._legMendCheck` sends the tumble in its place; that spends no re-send. A leg that mends
  changes nothing: the walk goes.
- **The explorer's timer** (8 s, as for a pull). When it ends and we are still off balance, stunned or bound, the walk was never tried, so the retry is the walk again and not the tumble
  (`S.onMoveFailed`; two retries, as for every move). While we hobble nothing goes into the walk, nor into a pull's own slow step.
- **A jump that waited while the leg broke** is refused by the game; on a way out the walk takes its place (`replaceRefusedJump`), and the tumble where the table says so.
- **The alarm before the transfix of an Echo of Nemuritoaure** (`S._tumbleOut`) counts the 4 s of a tumble only when the way out is one.
- **Not changed:** the way back in (a tumble in is priced, `S._tumbleInPrice`), and the Magi kite's step.
- **Counted and not built:** a plain step in place of the tumble that sheds (`10-wade-log.md`, "The tumble that sheds, without Acrobat").

Test: `test_hurt_leg_walks_2026_12_24.lua`. Live check 980.

#### Hamstrung: no jump, a tumble (2026-12-21)

The game refuses a jump while we are hamstrung: `You can not do that with your legs in their current state.` On 2026-12-19 (Bard, ripple 5,
Delosian guards) our escape sent the same `backflip` for 53 s, 90% to 16% health, with the attacks held, and two lives were lost in that ripple
(`docs/reviews/rca-hamstrung-righteous-fire-2026-12-21.md`). What is proven for which verb: `kb/mechanics/walls-and-jumps.md`, "Hamstrung".

| State | `S.moveVerb` |
|---|---|
| on foot, `hamstrung` is on us, or the line answered a jump of ours in the last 10 s | `tumble`, every class; an escape on two whole legs then walks (`S._hurtWalks`, above) |
| mounted, only the affliction | the mountjump as before: a refusal from the saddle was never seen, and it takes 1.0 s against a tumble's 4 |
| mounted, and the line answered a MOUNTJUMP of ours | `tumble`, until the hamstring ends |
| the way back in from the room next door | not the tumble: a walk goes while hamstrung (`S._reentryWalks`, also for a re-send) |

- **The line** (trigger `mnemosyne/160`, `S.onHamstrungRefusal`) counts only when a jump of ours is watched from this room. It re-sends once: a way out on
  two whole legs walks (v4.7.860), else the tumble goes, through the sender of the hurt leg (`resendLegEscape`). The replacement's own watch says "tumble", so a second line sends nothing.
- **The hamstring ends** (GMCP removal, the trigger's second line, or the prompt): a tumble still in the queue becomes the fast verb again
  (`legTumble`, `S._legMendCheck`); one that has started is never cancelled.
- **Our own icewall.** Hamstrung on foot we raise none (`S._escapeCmds`, `S._tacticalGo`, `S._escapeWall`). A door with our wall on it stays a door until
  the LINE came (`S._jumpRefused`); then `S._backDir` and `S._clearedDoor` take another one, as with a leg out. It is not part of `S._oneLegOut`.
- **A refused jump that nothing replaces ends its tactic** (`S._moveCannotGo`; also a hurt leg's refusal, and a re-send that is refused). Our wall is on the
  door, or the move was a way back in. The explorer's timer is down then, so nobody calls `S.onMoveFailed`: a pull stayed in `pulling` and a re-entry in
  `reenter`, and the sweep stood still for good (review, 2026-12-21, replay harness). Now the state is `idle`, the attack holds are off, the way we came is put
  back and a tick is scheduled. The watch stays, marked `lost`, for the escape ladder. The hit and run's queued entry goes back to `funnel`
  (`S._hitRunInLost`). A tumble in flight keeps its tactic. While the refusal is fresh (10 s, or until the hamstring or the leg mends) `S._backDir` gives no
  door with our wall on either side (`ataxiaTemp.backWallShut`): no pull now, and nothing is latched. On ice the move is a tumble, which crosses
  the wall, so there the door stays. Test: `test_refused_jump_tactic_2026_12_21.lua`.
- **Who reads "our wall shuts the way back" (second review, 2026-12-21).** `S._panicDir` gives no walled door back as its fallback: with one exit it
  did, the leap went out every 2 s at 14% health, and `S._escapeRouteReady` said "a route", so the last stand never raised the shield. The Roll Hide
  or Terror panic asks with `tumbles`, because it tumbles whatever stands there. `S._leftAliveSwapDoor` gives a cleared room next door. The
  player's ESCAPE waits within its `OUT_WAIT` (`S._outLeave`). `S._escapeLastResort` does not read it, on purpose: only a 4 s tumble (BASE) is left there.
- **From the saddle, both legs out, our wall on the door:** `S.moveVerb` answers the mountjump again, so each refusal sent one more on the next prompt.
  Now one goes again (the line can be the STAND's), and the second refusal in that room ends the tactic (`legsParked`, `S.onMoveRefusedBound`).
  Only the leg line counts (trigger 345); a web's refusal (trigger 107) parks the move again, because a tumble needs no legs.

**Every wait for a move has an end (`S._endUncarried`, second review, 2026-12-21).** `S.onTick` answers "move pending" in two states: `pulling` in the
swarm room (also the hit and run's entry, still next door) and `reenter` in the funnel room. One rule asks whether anything still carries the move, on every prompt, on
that tick, at each look of the move watch and at a failed tumble's hand back. With no carrier left it calls `S._moveCannotGo`.

| Carrier | What ends it |
|---|---|
| a tumble in flight | the landing, or `S._tumbleRetry`'s hand back after its re-sends; 1.5 s grace after a landing (`ARRIVE_SETTLE`: the room's message may be on its way) |
| the explorer's move timer | the arrival, or `S.onMoveFailed` (re-sends, then `idle`) |
| a move parked while bound (`S._pendingFree`) | the first free prompt, or 12 s (`BOUND_PENDING`) |
| the pull's swing (`ataxiaTemp.swarmPullDir`) | `S.decorate`, or `S._pullNoSwing` after 2.5 s |
| the move watch | a re-send, `lost`, or 12 s (`MOVE_WATCH_MAX`) |
| the last re-sent tumble, still in the server's queue at the hand back (`S._tumbleLeft`, `S._tumbleWaits`) | it begins (then the tumble in flight carries), 5 s able to move without it (`TUMBLE_CONFIRM`), any newer move, or 12 s (`BOUND_PENDING`): then `clearqueue free` takes it out |

Before, a park of more than 12 s, a third failed tumble with the timer spent, and a watch that expired with the timer down each left the state for good.
- **No rotation of verbs**, and no other verb for a move that is only late. **The cost:** a tumble keeps us about 4 s in the room; when the hamstring would
  have ended within a second, the jump was faster. We do not know the second it ends.

Test: `test_escape_timing_2026_12_14.lua`, section 6. Live checks 790 and 791.

**Tumble confirmation (v4.7.233/234)**: `"You begin to tumble agilely to the <dir>."` is the
START of a two-stage action, and now and then it never lands, with no line (the cause is not known;
paralysis, prone and a stun are NOT it: `kb/afflictions/limb-damage.md`). `"You tumble out of the room."` is the completion line (trigger
`misc_alerts/005`); the room-change fallback fires only after `S.TUMBLE_CONFIRM` = **5s**,
because a real tumble takes **4.0s** and the first version's 2s window would have re-sent a
tumble that was working. *A retry window must outlast the action it guards.*

**Which jump — `S.moveVerb(dir)` (v4.7.217)**: `_tacticalGo` sends **`backflip`** for a Bard
and **`leap`** for everyone else. Acrobatics BACKFLIP recovers quicker than the chitin-greaves
LEAP (user, 2026-08-06: "it is faster balance"), and every tactical move here is a retreat made
because something is going badly — the balance we get back is the balance we spend curing. The
normal sweep already WALKS (`_exploreMove` sends a bare direction), so there was never balance
to save there.

#### The way back in is a walk (2026-12-21)

A jump takes 1.0 s of balance on arrival, among the denizens, and a mountjump leaves us on foot; a walk takes none and keeps the
mount (OURS, counted in `kb/mechanics/balance-and-queueing.md`, "What a move costs"). In the wade of 2026-12-21, 45 ordinary re-entries
jumped. So `S._tacticalGo` asks `S._reentryWalks(dir, verb)` after `S.moveVerb`, and sends the bare direction when all of these hold:

| Test | Else |
|---|---|
| `S.state` is `reenter`, we stand in the funnel room, and the door is the one into the swarm room | a retreat, an escape and a pull's re-send are `pulling`: they jump, "never walk" |
| `S.moveVerb` answered a jump (mountjump, leap, backflip; also while hamstrung) | the tumble stays: ice, a leg out |
| the map knows that this door leads into the swarm room, and `S._wallOnDoor` knows no wall on either side of it | the jump |
| this is not the re-send of a lost move (`S._moveResendCarry`), or we are hamstrung | the jump |

It covers every way back in that `S._tacticalGo` sends: the ordinary re-entry, the lock retreat's, ESCAPE's. The wall mode's re-entry
still jumps its own wall (`S._beginReenter`), and the hit and run's entry walked already.

**When the walk fails.** At a wall we did not know the game says `A wall blocks your way.` (trigger `mnemosyne/025`) and
`M.onWallBlocked` jumps the same door at once. With no line at all the move watch finds it `S.MOVE_LOST_AFTER` (1.0 s) after we could
move, and its two re-sends are jumps. Dizziness or gravehands: the walk again. We stand in a quiet room meanwhile, so a failed
walk costs about a second and no health; that is why the retreat's rule does not apply here. Test:
`test_walk_back_in_2026_12_21.lua`; live check 789.

**LEAP is kept wherever a wall is known to stand** — `_escapeSuffix` wall-mode (both branches),
the wall-mode re-entry, and the explorer's "a wall blocks the way". Those jumps exist to clear
our OWN icewall, and greaves-LEAP is the ability confirmed to do that in both directions.
Whether BACKFLIP crosses an icewall is **not confirmed**, and guessing wrong is not a slow move
— it is a silent no-op in the indoor low-HP escape, i.e. the anti-death ladder livelocking at
crash HP, the exact failure the LEAP was introduced to fix. `moveVerb` disambiguates from
`wallRaised[room]` (the same field the panic tumble reads to avoid its own ice) and falls back
to LEAP when the wall state cannot be resolved — the conservative answer is the one that still
moves us. *If backflip turns out to clear icewalls, the wall branch can be dropped.*

**MOUNTED OUTRANKS ALL OF IT — `mountjump` (v4.7.345, user-directed)**: *"When mounted, we should
use mountjump instead of LEAP."* From the saddle the game refuses the leap **and** the backflip —
`You cannot do that while mounted.` — so the reasoning above never gets its chance. `S.moveVerb`
answers `mountjump` before it looks at the wall or the class; the four wall-crossing jumps ask
`ataxiaBasher_mountVerb("leap")` instead, deliberately, so that on foot the verb stays exactly
what it was. The evidence that mountjump crosses a wall: `kb/mechanics/walls-and-jumps.md`. (Until
v4.7.558 this page cited `766_Wall` for it; that handler chose the verb by class and name, not by the saddle.)

The belief lives in `basher/013_Mounts.lua` (`ataxiaBasher_isMounted`), taught by nine lines whose
triggers mostly already existed, and **taught in both directions by refusals as well as
successes** — so being wrong costs one refused command rather than a run. Every jump site also
records what it sent (`ataxiaBasher_jumpSent`), because the refusal does not merely latch the
state: `ataxiaBasher_jumpRefusedMounted` **re-issues the lost move as a mountjump**. Without that
the escape which queued the leap is still waiting on an arrival that will never come, and the
ladder stalls until its timeout — at crash HP, the death the jump exists to avoid. It re-issues
only a jump we sent, from the room we sent it in, within 4s, and never one already a mountjump:
the full set of commands that earn the line is unknown, so an older direction would be a move
nobody asked for, while an unknown sibling refusal costs the latch and nothing else.

**Both directions recover, and both defer (v4.7.351).** "You have no mount on which to jump."
re-sends a recorded MOUNTJUMP as `leap` -- a stale mounted belief (died in the saddle, the mount
killed) used to lose that escape. Neither recovery sends while a tumble is in flight (a jump
cancels it) or in lava (`M.onLava` owns the move); both still latch. `S.reset` clears the ledger,
and death sets the belief to *unknown*. The triggers are `783`/`784` now.

**TUMBLE goes through while mounted** (v4.7.346, user-corrected). v4.7.345 assumed the opposite
and flagged Roll Hide's panic tumble as a livelock waiting to happen — refused from the saddle,
`_tumbleRetry` would spend its budget on a command that could never land. It would not; the four
tumble sites need no conversion. The Bard's BACKFLIP is on the mountjump path as a **deliberate
default, not a confirmed refusal** — never observed either way, and mountjump works regardless,
whereas a refused backflip is a silent no-op in exactly this escape. *"Acrobatic" was our word,
not the game's.*

**Hit-and-run continuation (v4.7.117)**: the pull budget (`MAX_PULLS` 3) exists to stop
POINTLESS ping-pong — but the Putoran-wildcat log showed non-chasing mobs ("peak
followers: 0" every cycle) where each cycle was one free swing chipping the soldier
94→83→78→71% with a kill on cycle two. Doctrine: "continue hit and run until the room is
cleared or below 3 denizens." Each pull snapshots `entrySnap[room] = {n, id, hp}` (count +
focused-target hp via `S._targetHp()` — denizen-state `hpp` / `IRE.Target.Info.hpperc`,
the HUD mob-bar chain). On the next assess, count dropped OR same-target hp dropped →
`pulls[room] = 0` ("hit-and-run continues" echo). Only unproductive cycles spend budget —
denizens REGEN while we funnel ("a wildcat soldier ceases tending to his wounds"), so a
true stalemate still caps and fights in place, with the escape ladder as backstop.
**A bar on the refund was measured and refused (2026-12-21).** The question: a chip of 1% gives all 3 pulls back, so must a cycle take 8% of the
target to count? OURS, UNCHECKED, December: 541 refunds for a chip, 165 of them 5% or less; 154 of 1,234 pulled rooms went past 3 cycles
(9,554 s gross, the longest 22 cycles). Refused because (1) the doctrine above is the maintainer's own, and the bar would refuse two of the
three chips of its own example (5 and 7 points); (2) no net loss is shown: the boss medians that suggest one compare harder bosses with easier
ones; (3) the rooms with the smallest chips are the hardest hitters, and the bar would make us stand in exactly those. Also
learned: flying renames the GMCP room to "Flying above <room>" (same room otherwise —
watch that the room NUM stays stable for the kite/hover room guards).

**Vitals-driven emergency wake-up (`S.onVitals`, v4.7.116)**: the explorer tick is
EVENT-driven (arrivals, target-list changes, a 30s watchdog) — a stationary slugfest
generates almost none. The Pinnacle death (2026-07-26, 3 angelic razers + a roamed-in
inquisitor angel) crossed the 35% escape threshold and died ~3s later with the single
tick-driven evaluation landing on a potash heal bounce. A `gmcp.Char.Vitals` handler now
runs the panic/escape gates on EVERY prompt: reads HP fresh from the gmcp payload (the
shared `ataxia.vitals` may be one prompt stale — same event, registration order),
`hp <= 0` is treated as blackout-unknown (never "dying"), 2s cooldown between actions,
and — unlike the tick path — it acts even while a pull is in flight (the explorer
`moving` guard blinded the old path for the pull's full 8s): `M._disarmMove()` releases
the move machinery without condemning, the escape's reset `cq all`s the doomed chain.
The recovery hover also self-ticks now (`_scheduleTick(RECOVER_TICK)` at hover start,
not just in the loop) so landing never waits on an outside event.

**Pull retry after a lost move (v4.7.116)**: razer stupidity replaces queued commands
with involuntary actions ("You pull down your pants and moon the world" — that ate the
Pinnacle step-out). `_tacticalArm` clobbers `explore.fromRoom/fromDir` with the pull
itself, so a lost pull used to make the reassess find "no valid pull route" and latch
`noTactics` on exactly the room that most needs tactics. `onMoveFailed` now restores the
anchor from the tactic's own saved route (`S.funnelRoom`/`S.fwdShort`, only when still in
the swarm room; `_backDir` re-validates against the exit graph) so the reassess re-pulls;
`MAX_PULLS` still bounds it.

**Flight confirmation (v4.7.116)**: the escape's own fly can be eaten too. `S.flying` is
the MODE flag (optimistic); `S.flightConfirmed` is the last confirmed physical state, fed
by trigger `022_Flight_Lines` ("The ring of shining metal carries you up into the skies."
/ "You land easily, back on the ground again."). The recovery hover re-sends
the `lvmove` entry `stand/fly` each 2s tick until confirmed — grounded-but-gated is the
worst of both worlds. Since v4.7.321 the re-send also stops once gmcp names the room
"Flying above" -- only the ring's line is captured, so every other fly source used to re-send
on every tick of a hover that was already up -- and a fly with no airborne evidence at all ends
the hover after `FLY_CONFIRM_MAX` (10s) instead of riding to the 60s cap. Kiting flaps the flag
freely; the hover's re-send and `_hoverCompromised`'s land-or-flush choice consume it.

**The hover is not a sanctuary (v4.7.321, from a death).** The recovery hover holds every attack
for up to 60s on the premise that the sky is untouchable. Dream horrors flew up after us, knocked us
out of the sky, and we sat on the ground attack-gated for 52 seconds. The prompt trigger's "YOU ARE
FLYING" echo had stopped, and nothing in the swarm read it. The recovery tick now checks the
premise every tick -- but only once we are IN the air:

- **Airborne evidence for this hover** is gmcp's room name starting "Flying above" (the mapper
  strips it as a leading prefix; `S._gmcpFlying`), stamped as `S.hoverSeenUpAt` by the `gmcp.Room`
  handler at the rename itself (`S._noteAirborne`) and by the tick -- or the ring's fly line
  (`S.flightUpAt`, trigger 022) stamped after this hover's send. A fresh hover, including a kite
  converting to one, carries no earlier hover's evidence.
- **Before any evidence**, the only question is the budget: no evidence within `FLY_CONFIRM_MAX`
  (10s -- FLY needs balance, and one to two balances is 4-9s on the slower classes) means the fly
  was refused, eaten or bound. Not latched: every such cause is transient. But this room gets no other hover for
  `FLY_RETRY_AFTER` (10 s, v4.7.848, `S._canHover`), so "retreating on foot" is a door and not the same FLY again
  (OURS, 2026-12-19 16:45:36). In our raw wade records (2026-12-21 to 23, 38 emergency flights) 32 were up within 3.0 s, two waited
  5.3 and 7.7 s for the balance of the tumble before them, and four were replaced by a tumble.
- **From `ARRIVE_SETTLE` after the first evidence**: a hover SEEN up that gmcp no longer names
  "Flying above" was knocked, dragged or dropped out of the sky (skipped under dementia, where the
  name is an invention, and when gmcp names no room); company in `Char.Items` while gmcp says we are
  up is something in the air with us. Both latch `S.grounded` for the ripple.

The first cut timed the settle from the fly SEND, so at the first tick -- still on the ground,
waiting on balance -- the mobs we were fleeing read as "company in the air" and killed the hover
before takeoff. Trigger 091 accelerates the exit for the flyer lines. `S._hoverCompromised` releases
BOTH holds, `land`s if there is any evidence we are up or `cq all`s the still-queued fly if there is
none, and re-runs the ladder only if its conditions still hold, otherwise the basher fights; it
consumes the tick and opens the settle window like any landing. A stray flight nothing will land
(idle, not kiting, gmcp says "Flying above") gets a throttled `land` at the top of `S.onTick`.

**When flight is not an option (`S._canFly` / `S._canHover`)**: the escape ladder's outdoor
branch and the fly-kite both go UP, so both need to know when up is a trap. `S._canFly()` is
`fly ~= false`, no current-ripple Airborne affix, `not mnemDeluge`, no current-ripple Torrential affix (v4.7.732: its row says "All rooms are underwater"; the ripple 46 death of 2026-12-17 sent `fly` twice), `not S.grounded`, and
`not S._bound()`, and not everybody here comes up after us (`S._allComeUp`, v4.7.853) — flight must be enabled, possible, and useful;
`S._canHover()` is `_canFly()` and no fire under us (`S._overFire()`: `M.roomAblaze()`, or the affix Blazing), but Blazing's fire does not count here (2026-12-24) — over
one burning room a door is better than the air. The game's refusal "You cannot fly while under water." (trigger 153, `S.onUnderwaterRefused`) sets `mnemDeluge` for the ripple whatever the affix (an affix we do not know, or an empty affix set after a restart) and turns a waiting hover into the grounded retreat; `M.affixesOver` clears it with the ripple, and "fly again" (009) is then refused by `_canFly`. Airborne's handling is described in "Airborne and a refused leap" below.
The other environmental and affliction checks are:

- **Deluge** (affix, trigger 037, the whole ripple): all rooms are underwater, so FLY is simply
  rejected — the ladder and the kite take their grounded branches.
- **Dragged out of the air** (v4.7.168): *"A tentacle shoots up from the ground, wraps itself
  around you, and drags you back to earth."* A DENIZEN can pull us down. This is the third way
  flight fails, after Deluge and an eaten FLY, and the worst of the three because it was SILENT
  to the state machine: the recovery hover keeps `S.flying` optimistically true until a flight
  line confirms (the *Flight confirmation* guard above, which exists precisely because
  stupidity eats queued commands) — and after a drag that confirmation never comes, so the
  hover re-sent `fly` EVERY TICK while the tentacle yanked us straight back down, holding us
  attack-GATED at crash HP with the swarm still on us until `RECOVER_MAX` (60s) expired.
  Strictly worse than never having flown. `S.onDraggedDown()` (trigger `mnemosyne/050`,
  `inMnemosyne`-gated) latches `S.grounded`, clears both flight flags to correct the state,
  and — if a hover was already running — drops to `idle`, releases the attack hold and re-runs
  `_beginEscape()`, which now falls through to the grounded retreat (`pulling`, or the
  shield-in-place fallback with no route; a test that asserted it should land back in
  `recovering` was the thing that was wrong). (Since v4.7.854 the latch holds where one of the kinds stands that stood
  below, see "A boss who follows" at the end; a second drag holds everywhere.) **Per-ripple, not per-run** (user call): the
  denizen that dragged us lives on this ripple and will do it again, but the next ripple is a
  different room set — `S.onRipple` clears `S.grounded`, and since v4.7.321 so does
  `M.onRippleReset` (the genuine ripple boundary: `S.onRipple` is only called from the
  explorer's resume/on paths, so a missed boon screen carried "no flying" into the next ripple).
  **The same latch is set by flyers** (v4.7.321): trigger `mnemosyne/091`'s "flies up to your
  level from below" / "swoops down from the skies to land beside you", and a recovery hover
  compromised by a knock-down or by company in the air. Not by a fly that merely never took.
- **All of them come up after us** (v4.7.853, `S._allComeUp`): every hostile kind here is known to fly (CONSIDER "It can fly.", `denizenResist[kind].flyer`) AND to follow
  (`S.chases` is `true`, or the affix is Prey). One that stays below is reason enough to fly: the flight splits them. Under Prey no door is open either, so LEVI fights there: both flights of 2026-12-07 had a flyer up with us within a second, and LEVI landed again. Asked on the ground only. The line "<name> flies up to your level from below." teaches a kind as a
  flyer that follows (`ataxiaBasher_sawFlyer`, not under Airborne). ESCAPE says why it does not fly. The numbers: `kb/mechanics/denizen-chase.md`, "Every step out of four days".
- **Bound** (v4.7.321): `S._bound()` -- webbed, entangled, transfixation, impaled, paralysis,
  bound, daeggerimpale. The death this came from re-hovered at the cap while WEBBED: `fly` was
  refused ("Sticky strands of webbing prevent you from moving.") and the recovery state and its
  hold were armed anyway, for the last 17 seconds of the character's life. Bound also refuses
  the LEAP, so `_beginEscape` and `_escapeRouteReady` return false too, and the low-HP paths in
  `onVitals` and the tick arm, announce and flush nothing while it lasts: curing frees us and
  the next vitals re-decide.
- **Burning rooms** (v4.7.167): `The area is ablaze!` in the room text, then *"The roaring
  inferno engulfs you as you fight to find a way out."* for ~800 every few seconds,
  indefinitely — ~6% of max HP a tick on top of whatever the denizens are doing. `M.roomAblaze()`
  (fed by trigger `mnemosyne/049` -> `M.onAblazeBurn`, in `004_Parsers.lua`) latches on the
  **burn line, not the room description**: the description arrives mid-line ("The sky darkens
  with the onset of night. The area is ablaze!"), and more importantly the burn line is the
  thing that proves the fire is still hurting *us* — so a lazy `ABLAZE_STALE` (12s) expiry
  clears it when we leave, with no "the fire goes out" line, which we have never captured. It
  keeps the **hover** down over ONE burning room: a door gets us out of the fire. Under the affix
  Blazing the hover goes (next bullet). A **kite** does not START over any fire
  (2026-12-14, `S.onTick` asks `S._overFire`; death 2026-12-10 13:25): it lands for every swing, into the
  fire. One that already flies goes on, and converts to a hover in place (`_convertToHover`) unless Airborne
  has since been learned; that affix requires landing and the ground escape path below.
- **The hover under Blazing** (2026-12-24, `S._canHover`). The affix burns every room and prints the burn line of one
  burning room, so from v4.7.167 on the gate above refused the hover in every Blazing ripple, although the hover had been validated in one (2026-07-27, below). All 54
  "The ground is BURNING" lines of our 28 decision logs (2026-11-29 to 12-24) fall in ripples with Blazing or Volcanic: a single burning room is in none of them.
  Next door the fire takes about 6% of our maximum each 5 s, in the air the smoke about 4% (`kb/mechanics/mnemosyne-affixes.md`, "Blazing: what the fire does to a flyer").
  Counted (OURS, those logs, low-health emergencies with a way out, one for each 12 s). A second reader counted blind: Blazing 43, 2, 0 of 2 and 5 of 41, the same; without fire, with a
  stricter start of the ripple, 343, 216, 6 of 216, 14 of 127 and 15.1 / 10.8 s; the 54 lines are 51 under Blazing and 3 under Volcanic. The table is the first reader's:

  | | Emergencies | Took the hover first | Followed by a death in 30 s, hover | The same, on foot | Seconds to our next attack, mean, hover / foot |
  |---|---|---|---|---|---|
  | Ripples without fire | 350 | 221 | 6 of 221 | 15 of 129 | 15.3 / 11.9 |
  | Blazing (67 ripples) | 43 | 2 | 0 of 2 | 5 of 41 | too few |

  The hover and the way on foot do not stand in the same rooms (indoors there is no hover), so the table does not prove that the hover is safer. Two of the four deaths
  behind the "5 of 41" are the Bard's of 2026-12-19, 17:37:54 and 17:38:39 (ripple 5): hamstrung, his backflip was refused each time, and the ladder had no other answer.
  Between them he was in the air over that fire twice, hamstrung at the start: 34 to 87% health in 7 s (17:37:03) and 58 to 95% in 10 s (17:37:13), with no hit but the smoke. The first flight was not
  ours, and at 34% our own code ordered the landing ("airborne with no hover or kite running"): it asks the same gate. In a replay of both deaths the ladder now
  sends `stand/fly` at 63% and at 76%. What it costs: 36 of the 41 had no affix that takes the sky away, and where we may fly the hover takes 68% of the emergencies, so
  about 24 hovers in 67 ripples, about 3.4 s each until our next attack. A third death can be of this kind: 2026-12-11 10:16:22 (Serpent, ripple 33); whether the sky was open there is not known.
  **Volcanic (ripple 50 and up) stays as it was: no hover.** It burns every room too, but its row says "falling prone will deal damage to you", a flyer can be knocked down, and we have measured
  neither the fall nor the smoke. No emergency of the table is from its 4 ripples.
  **The swarm's fly-kite starts in no Blazing ripple**, also when no burn line came for 12 s: in the air only the smoke's line comes, `M.roomAblaze` forgets the fire, and after a long hover the
  kite could have started before the next burn (`S._overFire` asks the affix too; found by the review, not seen in a log). Live check 947; test: `test_hover_affix_fire_2026_12_24.lua`.

**The general rule** the drag cost us, worth carrying forward: *an optimistic state flag
cleared only by a CONFIRMATION line becomes a livelock the moment something makes that
confirmation impossible.* `S.flying` was right to be optimistic (a queued fly can be eaten)
and the re-send loop was right to keep trying — but between them they had no way to represent
"this will never confirm". Such a flag needs a third input: the line that says the thing can
never happen at all.

v4.7.321 is the same rule one level up. The recovery hover's HOLD was justified by a premise --
the sky is empty -- checked once, on entry, and then only the clock was consulted for 60 seconds.
**A hold justified by a premise must re-check the premise, not just the clock**, and must check it
from evidence that the premise has started (we are actually up), not from the command that was
meant to start it.

**Tactical moves never condemn exits**: `M._tacticalArm(dir)` sets `explore.moving` +
`explore.tacticalMove`; the three condemn paths (move-timeout give-up, ice-slip cap,
`Room.WrongDir`) skip the `explore.failed` write when the flag is up — these are WALKED edges,
condemning them would poison the sweep — and notify `swarm.onMoveFailed()` instead.
`M._disarmMove()` is the no-callback cancel (emergency escape owns the teardown).

**Resets** (`swarm.reset`): boon screen (every ripple ends there), `_exploreStop`
(death/leave-tower/off), `basher disabled`, `sysLoadEvent` (plus load-time clears of
`ataxiaTemp.swarmHold`/`swarmPullDir` — they'd otherwise survive a SYSUPDATE and silently gate
the basher). `swarm.onRipple` (exploreOn/_exploreResume) wipes per-ripple pull budgets and the
dragged-down `grounded` latch.

**Recon — Bloodscent (parsed) + Sleuth (raw)**: the **Bloodscent** boon ("You sense out
your prey upon entering a ripple.", flag `mnemBloodscent`) prints, unprompted per ripple
entry, one `You sense <mob> (#id) at <room>.` row per denizen (live-captured 2026-07-26 —
the parsed format the recon system was waiting for). Trigger 028 feeds
`swarm.onSenseStart/onSenseRow`; a 1.5s quiet window commits `swarm.recon = { mobs =
{{name,id,room}}, byRoom, rooms, ripple, at }` and echoes a summary with **crowded-room
callouts** (rooms holding >= the swarm threshold). Both handlers self-gate on
`ataxiaBasher.inMnemosyne`. With **Sleuth** (`mnemSleuth`), GO fires `fullsense` captured
raw via `_captureLines`; if its rows share the sense-line shape they feed the same parser.
`mnem sense` re-scans manually (denizens ROAM; recon is a snapshot — per-arrival assess
stays authoritative). Recon-driven ROUTING remains stage 3+. `mnemRollHide` (tumble sheds
pursuers) is captured for the panic abort.

**Haemophiliac pacing** (affix, v4.7.119, user-directed "wade significantly slower"): the
effect row "Defeating a denizen causes you to bleed significantly and your mana costs are
increased by 20%." (trigger 029 → `onHaemophiliacSeen`, Splinterbark's shape:
inMnemosyne-gated, transition-guarded, cleared run start/confirmed end) bleeds THOUSANDS
per kill. While `mnemHaemophiliac` is set, `_exploreTick` holds post-clear navigation
until the bleed is **CLOTTED** (user spec) — since 2026-12-15 `ataxia.vitals.bleed` under the game's clot line (`M._bleedBars()`,
the bar of every wade, see "The bleed hold" below; live per prompt
from gmcp charstats; SSC does the actual clotting, from its own line up, at the affix's
+20% mana cost — our job is standing still while it works) — AND `hpp >= 90`
(`M._haemoHold`, which asks `M._bleedHold()` first; 1.5s re-checks). The tick says the bleed half as its own
hold, "BLEED -- clot the bleed first (bleeding N; SSC clots above <the line>).", and the health half as
"Haemophiliac -- heal to 90% first (health N%).", each once per wait.
A missing bleed reading counts as 0, so the hold can never wedge. **Mid-fight, since v4.7.786** (a death, `kb/raw/live/2026-12-21_haemophiliac_death.txt`;
before it the fight was left alone on purpose): `S._bleedLeave` (009) makes `BLEED_LEAVE` (2,500, lasting 0.5 s; 5,000 at once) bleeding with a denizen here an escape like the
health line, with its own exemption from the one-retreat latch (once in 15 s), and it closes the shield stand, the reflection stand and the Magi kite; `ataxiaBasher_areaHeld` (basher/001) stops the area attacks at two or more denizens.
When `S._retreatBlock` still refuses (the swarm follows, or we are bound), `S._bleedStand`
holds our attacks for at most 8 s behind one shield, so that no kill adds to the bleeding.

Pure logic (threshold, `_backDir`, the state machine, decorator, resets) is unit-tested in
`test_swarm_tactics.lua`; timer-fired paths are validated in-game.

---

See also: [04-ripple-map.md](04-ripple-map.md) (the `MAP` graph API this reuses), [05-commands.md](05-commands.md) (`mnem` dispatch), [01-architecture.md](01-architecture.md) (run lifecycle / gating).


### The way back while a pull waits (v4.7.594)

Each move of ours writes `explore.fromRoom` = the room we stand in, at the moment when it is SENT (`M._tacticalArm`). So while a pull or an
escape waited for balance, `fromRoom` was the current room and `S._backDir` said "no way back". In seven sessions of decision logs, 24
emergencies said `NO VALIDATED ROUTE`. In 21 of them a pull was under way, and 4 of those 21 took an unexplored door. Health low but not dying fast:
the same gap said "no route out" and we stayed.

- **`S._backDir` asks `M._inbound()` then** (008, v4.7.262; it reads `MAP._lastArrival`, the arrival that the game confirmed). The other checks do
  not change: the edge must be proven, and not lava. It has a fourth return value, the room behind that door, for `S.funnelRoom`.
- **An anchor that is not next door** (2026-12-21). A forced move (fear, a drag) arms nothing, so `fromRoom` still names the room before the
  last one: fear ran us 65961 to 69193, the anchor said 65367, and the pull was refused for good in a room with a door back (OURS, one case,
  no life). `S._backDir` asks `M._inbound()` then too, once, and runs every check on the answer. One check is only for this case: when the
  room behind still holds a denizen that we know of (`S._heldBehind`: the ids of our last prompt there, `ataxiaTemp.mnemPrevRoomIds`,
  minus the slain ones and the ones that followed us), there is no way back for now, nothing is latched, and `S._clearedDoor` does not take
  that room either. A sweep clears a room before it leaves; a forced move does not. No record of the room: not known, so the door is open.
- **No escape through a door the room does not have** (2026-12-14, `S._doorListed`; death 2026-12-10 13:23:06). The map read the
  last word of the in-hit-out alias as our way in (fixed in v4.7.669, `005 MAP._captureSend`), so the way back was `ne` in a room
  with exits southwest, west and northwest, and the escape sent it seven times. The room's own exits now outrank our record of a
  walked edge: `S._backDir` refuses a way back that is not listed (the callers take a cleared or a ranked door), and `S._tacticalGo`,
  the one sender of a swarm move, sends nothing through an unlisted door. `refuseMove` ends every state that waits for the move
  (`pulling` and `reenter`), its holds, its watch and the explorer's arm, and wakes the explorer; each watch's re-send hands
  the refusal back, so the move is lost at once. `S._leftAliveSwapDoor` gives a cleared room next door for this reason too, and
  `S._beginEscape` and `S.safeRoom` ask the door before anything is spent or promised. No claim when the exits are not known, or
  were listed under dementia (also after the cure: a `dr:` room key). Replay: `scenarios/2026-12-10_132307.lua`.
- **Our own icewall in that door** is no way back while a leg is out: the game refuses the jump, and the code does not use the tumble there. The log says a tumble does cross an icewall (`kb/mechanics/walls-and-jumps.md`, "Open"); used on ice only so far. With good legs `S.moveVerb` jumps.
- **No new wall with a leg out** (`S._escapeCmds`, `S._tacticalGo`): the pull becomes a plain walk, and so does an escape (on the ground the tumble; "On one hurt leg the way out is a walk"). The reason is in the decision log
  ("a leg is out: no wall"). A wall costs 2.97 s of equilibrium before the jump (`kb/mechanics/walls-and-jumps.md`).
- **Not proven:** that this saves a life. In the death that showed it (2026-12-03 10:24, a nascent vampire, ripple 41) the leg broke again after the pull was sent,
  and that denizen follows through a door. Tests: `test_way_back_in_a_pull.lua`. Not yet seen in a fight.

### A lost escape move is found in a second; its refusals show (v4.7.515)

From the malagma death (2026-11-24): the escape sent `stand;leap ne` three times in 8.7 s, no game
line answered on screen, onVitals printed "the escape already under way has it" while nothing was
under way, and only the explorer's 5 s move timeout noticed ("pull move lost -- retry 1").

- **The watch** (`S._watchMove`, `S._checkMoveWatch`, `009_Swarm_Tactics.lua`). Every swarm move
  starts one: `_tacticalGo`, the pull's decorated suffix and its no-swing fallback, the wall
  re-entry leap, the panic tumble. Every 0.25 s it asks `S._moveAble()` (gmcp `Char.Vitals` bal and
  eq, the stun, sleep, `S._bound()`). Able for `S.MOVE_LOST_AFTER` (1.0 s) with no room change and
  no tumble begun: the move is lost, and the watch re-sends it (the sender's own function, so
  `_tacticalGo` picks the verb again), at most `S.MOVE_RESENDS` (2) times, with "escape move lost
  -- <cause>; re-sending n/2 <dir>." Then it is "lost": `S._escapeOwns()` stops holding the
  ladder (as it does 2 s or later after the leap when a denizen stands with us where we landed, v4.7.847), and onVitals prints "the escape move is LOST (...); acting again."
- **The "under way" line says what is true**: "(waiting: stunned)", "(pending: able for 0.4s)",
  "(moving: the tumble is under way)" (`S._escapeMoveState`).
- **Stops**: arrival (`S.escapeCheckRoom`, and the look itself), a tumble starting (the tumble chain
  owns it), `S.reset` (death, leaving the tower, the boon screen), "basher disabled",
  `S.MOVE_WATCH_MAX` (12 s). Not `M._disarmMove`: the panic path disarms right after its tumble.
- **The answers the gags delete** (trigger `mnemosyne/114_Escape_Move_Answer`, `S.onMoveLine`).
  `006_GAG` and `clean-up/002` delete "You must regain balance/equilibrium first.", `006_GAG` deletes
  every `[System]` line, `001`/`007` delete the holds. 114 deletes nothing; while a move is watched
  the swarm says them in its own words on `tempTimer(0)`: refused (the re-send then waits only
  `S.MOVE_REFUSED_GRACE`, 0.3 s, once we are able), held by the game for a recovery (waiting, not
  lost), queued, fired. With no watch it is silent.
- **Gravehands** (v4.7.593, `S.onGraveGrab`, called first by `M.onGraveGrab`). The step ran and the hands
  stopped it, so the move is not lost: it goes out again at once, and the two `S.MOVE_RESENDS` stay. At
  most `S.GRAVE_RESENDS` (6) in one watch; the next grab goes to `S.onMoveFailed`. A sweep step, another
  room and a lost watch are not its business.
- **Not seen in game yet**: a move inside a server alias. `free` waits for balance AND equilibrium,
  so a leap that needs only equilibrium now also waits for balance.

### Greater elementals one at a time (v4.7.431)

User doctrine: "When fighting elementals, we want to only fight one greater at a time." Before
this, every denizen counted 1 and the pull needed 3, so two greaters alone got no tactic.

- **Count.** `S._isGreater(name)` matches `S.GREATER_PATTERNS` (`"greater %a+ elemental"`, lowercase)
  plus `cfg.greaterExtra` (plain substrings, `mnem swarm greater add <name>`). `S._greaterCount()`
  reads `ataxia.denizensHere` and skips our own denizens. `cfg.greater = false` turns the rule off.
- **One owner.** `S._crowded(n)` returns `true, reason, g` when the room holds 2+ greaters OR
  `n >= S.threshold()`. The idle assess, the panic gate and `S._checkPursuit` all ask it.
- **Both follow = fight both (user choice).** Because `_checkPursuit` asks `_crowded`, two greaters
  that follow a pull stamp `pursuedAt`, and no new pull starts for `PURSUIT_MEMORY`.
- **Progress.** `entrySnap[room].g` holds the greater count at the pull; one greater fewer on
  re-entry refunds the pull budget, even when a lesser took its place.
- **Mode.** Unchanged: indoors icewall + leap, outdoors plain pull (fly-kite if the swarm follows),
  Roll Hide or ice = tumble.
- **GLANCE (008).** `_glanceStart` arms a short `tempRegexTrigger("^(.*)$")` that hands rows to
  `M.onGlanceLine`, kept only while the header token is armed for our direction (the
  `onLavaSeen` proof). `_glanceResolve` joins the rows and `M._greatersInText` reads
  "There are N <plural> here." (the wrap can split it). N >= 2 greaters records
  `M.explore.greaterEdges[room][dir] = { n, at }` for `GREATER_SKIP` (45 s).
- **How many are ahead (v4.7.785).** User, 2026-12-21: "we need to glance so we understand what we are walking into". `_glanceResolve`
  also counts every denizen in the prose (`M._denizensInGlance`: one sentence is one denizen, "There are N <plural> here." is N;
  `SCENERY` lists the sentences that are none: weather, ground, pools, walls, corpses). `M.denizensAhead(dir)` returns the count and
  the sentences for a door of the room we stand in, for `AHEAD_MAX` (10 s); nil means "not known", never "empty". The echo says
  `glance sw: 5 denizens ahead.`. Accuracy and the cost of a glance: `kb/mechanics/elementals-and-glance.md`. A door with `CROWD_DOOR` (5)
  or more behind it waits like a greater-held door (v4.7.786, `greaterEdges[..].crowd`). The pull count and the health bars come next
  (`docs/plans/wade-adaptive-waits.md`).
- **A deadly room behind the door (2026-12-24, `M._deadlyAhead`, `greaterEdges[..].deadly`).** The count of five missed the rooms that killed us below ripple 50: two,
  four and three denizens. So the sentences of the glance are read for names (`M._kindsInGlance`: every denizen of `020_Denizen_Blows_Data.lua`, in the plural too), and
  `M._roomSum` adds what they deal in 10 s: the measured ones by `S._knownRate`, each other one as the usual denizen of this ripple. At the line of `S._knownDeadly`
  (145% of our full health in 10 s; the player's `swarm.leaveRate` moves both) and below ripple 50 the door waits exactly as a crowd's does: the other rooms first, a new
  look after 45 s, and with nothing else left we go in at once. A denizen without a name counts with the middle of this player's two factors (021 `B.factor`).
  - *OURS, the shipped functions run over the 12 raw wade records of 2026-12-21 to 24 (one reader):* 1,461 entered doors with a denizen in the glance; the same number
    stood there on arrival in 1,444, the same sum within 15 points in 1,358. Below ripple 50 it names 8 of them, 3 of which killed us within 17 s (2026-12-23 12:37, 12:45,
    13:43); 5 of the 8, all three deaths among them, had another room that we could have taken first. From 50 on 12 doors and no death in there, so no wait.
  - *Not proved:* that a room is milder when we come later. Three rows of the decision log answer it at the next count, at every ripple and with the switch off too:
    `deadly door` (a new look shows less than the line: the first sum, the sum now, the seconds between), `step <dir>` (we go in: the last look and the first one, with
    their ages, and why: no other room is free, its wait is over, or no wait) and `deadly room` (10 s after the entry: the room, the sum of the glance, the sum of the room's own list, the health we lost wherever we stood, and
    "it killed us", "we still stand in it" or "we left it"). A death is the stamp of 023 (`ataxiaTemp.mnemDiedAt`, set when it is confirmed): a slain line alone can
    be the save of Wrath and Righteousness, and the signal itself is forgotten when we leave the tower. One note for each door (`ataxiaTemp.mnemDeadlyAhead["<room> <dir>"]`):
    a look at another door keeps it, and so does a step that was lost and sent again. An arrival in another room (a drag, a step typed by hand) writes nothing.
  - *Left out, measured:* a wait for health, mana, the health sip or the tree in front of the last such door. At the six doors named in full all four were there each time.
    The bloodshield fills by kills, not by time, and it was up at 47 of 53 doors with a denizen behind them on v4.7.847.
  - Switch: `mnem explore deadlydoor on|off` (`ataxia.settings.mnemDeadlyDoor`, only `false` is off). Tests: `test_deadly_door_2026_12_24.lua`.
- **After a death of ours the sweep looks through the doors that it walked before, too (v4.7.860, `M._walkedLook`; below ripple 50, the same switch).** A walked door had no look:
  "that room is cleared". After a death it is not: we left enemies alive, and they move. 2026-12-23, ripple 29: the first death at 12:37:27, down again at 12:37:51, and at 12:37:52.88 west
  through the landing's only door, walked before, with no look. Three giant honey bees stood there (244% of our health in 10 s); dead again at 12:38:11.
  - *When:* a confirmed death in this ripple (023 `ataxiaTemp.mnemDiedRipple`, not a slain line that a boon saved us from; gone when we leave the tower). The first look says so once for
    each death, with a decision row `look`.
  - *What the answer does:* the same as at a new door. A deadly room, a crowd or two greaters wait for the other rooms, for 45, 90, 180 s. The hold is on the ROOM (`rec.to`): each door into it
    waits, and the routes and the patrol go round it. The Seasone card and the bloodshield go before the step when the look shows somebody. The numb does not: it stays with the doors that
    we never walked (`M._newDoor`).
  - ***The only door: LEVI goes in, at once.*** It says `a deadly room (N% of your health in 10 s), and no other room is free -- going <dir>.`, and the row `step <dir>` names the walked door. No wait
    there: of 113 denizens 69 still stood in the same room 25 to 180 s later, and 31 others had come in (`kb/mechanics/denizen-chase.md`, "Do they leave while we are away?"). No second look
    either: the look is a second old.
  - *The way down* out of the rebirth's room is a walked door as well: one look, `N denizens below, a deadly room (...); there is no other way.`, and down. After the pause that look is the
    restart's own (023 `lookBelow`): its lines name the sum too, the row `step d` is written, and the sweep takes no second look.
  - *No look* into the room that the sweep left less than 10 s ago (it was clear when the step went out), and none when the last look went through this very door and is not older than that, also
    when it gave nothing. After a look elsewhere the door is looked through again: the card and the bloodshield know the last look only.
  - *The end of a hold:* we stand in that room, whatever brought us there; a newer look through any door finds nothing to wait for; the time; a new ripple.
  - *The patrol and the walks to a lava door* do the same after a death (`M._walkPrepared`): look, bloodshield, card, step. Without a death they are as before. A held room is not entered for a
    look into the lava: the patrol takes it, last.
  - *Off* with `mnem explore deadlydoor off`, and with `swarm.leaveRate` 0 (the command's answer says so).
  - *Cost and gain (OURS, 13 raw records of 2026-12-21 to 24, one reader, UNCHECKED):* 50 looks of 0.42 s after five deaths; 8 showed denizens of theirs, two a deadly room, both at the only door. So in those
    records the wait would have changed nothing; the gain there is the card, the bloodshield and the warning.
  - Tests: `test_walked_door_2026_12_24.lua` (the rooms, the prose and the health of 12:37:52).
- **Each new hold of one door lasts twice as long (2026-12-24): 45, 90, 180 s (`holdDoor`, `rec.wait`).** This is for all three kinds of held doors. When the walk from one
  held door to the other took longer than 45 s, the first hold had always run out: the sweep turned back to look, held the door again, and entered neither. The review of
  2026-12-24 found it, and the test drives the real sweep between two full rooms: with 45 s each time neither is entered in 200 steps, now both are. The look itself
  is still worth 45 s only (`M._greaterOld`): before we go in through a door that is held for longer, LEVI looks again, and the way out of a refused exit
  (`realExitOut`) may use such a door after 45 s, as before.
- **Skip for now (user choice).** `_nextExploreStep` takes, in order: a free unexplored door here;
  a backtrack to a room with a free door (`M._backtrackStep(cur, true)`); a held door here (second
  return value `"greater"`, which the tick echoes); a plain backtrack. So the rule only delays a
  room and never strands the sweep. An expired record earns a fresh glance (`_glanceWanted`); a
  fresh glance with fewer than 2 clears it, and so does one that gave nothing. `M.onRippleReset` and the load handler clear the table.
  The patrol only targets visited rooms: a door of a new room that waits is none of its business. After a death it can meet a walked one (above).
- **Not detected:** two greaters of DIFFERENT kinds (two singular long descriptions, no sample
  yet). The assess still isolates them on entry. SQUINT is not used (no sample).
- **Shown in:** `mnem swarm` (`greater=on(N here)`), `mnem explore status` (`greater, crowded or deadly
  doors waiting: ...`), Bloodscent recon (`<room> (N greaters)` in the crowded list).
- Tests: `test_swarm_tactics.lua` ("greater elementals one at a time"), `test_mnemosyne.lua`
  (end of "glance recon before a never-walked door").

### The swarm that follows, the U-turn, ice, and entanglement (v4.7.370)

From a death: every retreat was followed within a second, 15 of 30 seconds were spent attack-held,
the fighting that did happen was winning, and ice turned each retreat into several slips.

- **Pursuit.** `S._noteRetreat(room)` at every ground escape and pull; `S._checkPursuit()` on every
  prompt/tick: after landing, wait `PURSUIT_SETTLE` (1.5s: followers arrive after us, 0.65 to 0.94 s late for nightmares, OURS; the room's list itself is here 2 to 3 ms BEFORE its Room.Info, 822 of 823 changes, OURS 2026-12-21, and the Room.Info claims it),
  then a swarm (>= threshold) within `PURSUIT_WINDOW` (4s) stamps `S.pursuedAt`. While
  `S._pursued()` (`PURSUIT_MEMORY` 45s, cleared when the room empties or on a new ripple) the
  ground retreat, last resort, disengage and pulls are refused -- `S._retreatBlock()` says why.
  **A boss who came after us (v4.7.833, `S._loneFollower`):** `S._noteBoss` (every prompt) sees the ripple's boss, who stood in the room we left, beside us within 1.5 s of the landing
  (`ataxiaTemp.mnemBossFollows`). From then on, while he is alone with us in this ripple, no ground retreat goes, also not in a deadly room or before a lethal hit: he came again in 11 of 11
  (4 of 32 on a first exit; OURS, nine raw records). The lock retreat, the phial, a boon that sheds pursuers, the hover and the player's own escape still go. Other denizens: the old rules.
  **Not in a deadly room (v4.7.833, `S._roomDeadly`):** 13% of our full health a second by the blows taken here (`swarm.leaveRate`, 0 = off), or 14.5% by
  the known blows (15% until v4.7.847 gave 20 kinds their own beat), lifts this and the one-retreat latch for the retreat, the panic tumble and the big-hit hit and run. Prey, a summoner, the U-turn and the
  door to the rest of the swarm still refuse (`S._deadlyDoorNo`); so do the count-only hit and run, plain pulls, the Magi kite and the escape bound. Our records: they
  followed again in 20% of such exits (`docs/reviews/rca-deaths-below-50-2026-12-23.md`).
  **Not at low health with two or more here (2026-12-24, `S._lowCrowd`):** below ripple 50, at 45% or less (`swarm.leaveLow`, a setting with no command; 0 = off), it lifts both latches for the retreat and the panic tumble,
  with the same refusals (the hit and run still refuses when they followed us), but once in 15 s from the arrival (`ataxiaTemp.mnemLow`), so followers cannot walk us from room to room without an attack. **A lethal hit**
  (`S._lethalHit`) lifts the pursuit too, on every ripple (`S._pursuedLift`), and shares that pause. Where a last stand can protect us its shield goes first, and we leave
  when it is down (`S._shieldFirst`); where it cannot, the way out goes before our own swing (`S.ladderFirst`, asked by the basher's danger level).
  The door to those that stayed stays shut for it; the panic tumble goes through that door as before, unless only the low health lets it out (`S._deadlyRest`, `panic`).
  **After a tumble that shed them** only ids that stood in the room we left count as followers (`S._checkPursuit`, `r.shed`, `r.with`). The
  hover (outdoors) is not a ground retreat, so it stays. The Roll Hide panic tumble stayed too until v4.7.482,
  which made it read the one-retreat latch (see "One retreat, then we fight").
- **The U-turn.** `S._fled = { room, at }` at every ground escape. For `FLED_MEMORY` (30s), a
  retreat whose door leads back into that room (`exitDest`: `room.edges` / `room.exits`) needs
  `S._fitToEscape()` = `returnAt` (85, through `healBar`) AND aff-free, and nothing else: no bleed, no side
  effect, so an escape never waits on a bleed (review 2026-12-11). Its readers ask "may we flee this way, or
  fight on as usual": the U-turn rule of `S._spendExemption`, `S._maybeHitRun` and `S._retreatBlock`, the
  Magi kite's mid-fight end (`018`, cast phase) and the basher's shield-safe stand
  (`ataxiaBasher_shieldSafeRecovered`). **Going back in is a different question**: `S._mayReturn()` =
  `S._fitToEscape()` AND the bleed hold (`M._bleedHold`, "The bleed hold" below), asked only from a quiet
  room: `_reenterReady` (the trickle re-entry), `S._lockGoBack`, `S._outGoBack` / `S._outHold` (the player's
  ESCAPE), the landing of an escape (`S.onTick`, "escaped"), the empty-room recoveries before moving on, and
  the kite's clear fight room. When not ready the ground recovery ends at `S.recoverTarget` (85), not
  `recoverAt` (95), and `S._recoverHealed` waits for the bleed hold too.
- **Ice.** `M.onIceSlip` calls `S.noteIce(MAP.current)` on any slip (before its own guards).
  `S.moveVerb` then answers `tumble` out of that room (above the own-wall check since 2026-12-14, and above the mount);
  `_tacticalGo` arms `TUMBLE_ARM` (8s) and records no jump; `_escapeSuffix` tumbles the pull's
  step-out; the assess chooses the plain pull over the wall in an icy room. `S.icyRooms` resets
  per ripple. **Every reader asks `S._icyHere(room)`** (2026-12-14): a slip in that room, or the Tundral affix,
  which makes every room icy (`kb/mechanics/mnemosyne-affixes.md`, "Tundral"). Before that, the first move out of
  each Tundral room was a leap, and the hit and run put Maklak's wall on the door first (death 2026-12-14 10:29:18:
  15 of 15 leaps over our own wall slipped).
- **Ice comes before our own wall** (2026-12-14, any ripple). A tumble crosses an icewall (`kb/mechanics/walls-and-jumps.md`); we
  believed it did not, so `S.moveVerb` answered `leap` for a walled door for ever and nothing bounded the slips. Now
  `S.moveVerb`, `S._escapeCmds`, `S._beginReenter` (the way back over our wall), `S._clearedDoor` and `K.backVerb` take the
  tumble on ice, wall or not: the first slip is the last leap out of a room. `M.onRippleReset` clears `S.icyRooms` too; a Tundral
  ripple stays icy without it, because the affix is read.
- **A quiet funnel room heals at low health** (2026-12-14, `S.onTick`, the low-health branch). With the one retreat spent but an
  exemption up (a lethal hit, recklessness, both arms out, hidden health) the branch runs, and its `return false` (the cooldown, bound,
  "the swarm follows every retreat") gave the tick to the explorer: a step into a room never seen at 14%. With no denizen in the
  funnel room `S._recoverHere` heals there; outdoors the hover goes first when it can go now. A list of another room is waited
  for (`S._roomListFresh`). It ends healed and cured, at `RECOVER_MAX`, or when a denizen comes.
- **A wall of ours on the far side of the door** (`S._wallOnDoor`): the Bard leaps instead of the backflip, and the Magi kite's way
  back leaps instead of walking into it.
- **Bound.** onVitals: bound -> one line ("leaving the moment we are free"), no cooldown stamp;
  the first unbound prompt acts. "DYING FAST ... leaving." only when `_beginEscape` succeeds.
- **Refused move.** Trigger `mnemosyne/107` -> `S.onMoveRefusedBound()` parks `{dir, room}` (state
  pulling in the swarm room, or reenter in the funnel room), `M._disarmMove()`s the timeout, and
  `S._resendWhenFree()` re-sends via `_tacticalGo` on the first unbound prompt if we are still in
  that room, within `BOUND_PENDING` (12s). Bound for longer: the tactic ends (`S._endUncarried`) and the room decides again.

### Diagnose whenever we leave (v4.7.390)

User: "When we leave a room because of a swarm, etc. We can always use DIAGNOSE." DIAGNOSE costs equilibrium (BASE 1.00 s, AB 1380; OURS 0.78 s in the 2026-11-30 logs) and no balance (this said "free" until 2026-10-10);
the server answers with a full `Char.Afflictions.List` and `afflictionList()` (004) rebuilds
`ataxia.afflictions` from it, so a phantom affliction cannot hold a recovery.

- `S._diagnose()` sends it and stamps `S._diagAt`; it refuses while `S.moveLocked()` or in lava,
  and since 2026-11-30 while `ataxia_escapeOwnsEq()` holds ("no DIAGNOSE yet: <reason>"). The
  recovery's confirming DIAGNOSE waits the same way. The Dyissan death's arrival DIAGNOSE took the
  equilibrium 2.9 s before the death (above).
- Since v4.7.846 `_enterFunnel` sends it only when `S._blockingAffs()` is not empty: 169 of them in the wade of 2026-12-23 held a move for about
  45 s in all, and 1 of all 234 named a new affliction (OURS). A phantom that would hold the way back in is in that list, so it still gets one.
- Sent from `_enterFunnel`, `_recoverHere`, the refusing branch of `_beginReenter`, the first
  `_recoverWatch` tick of a recovery (unless one went out in the last 3s), and every
  `S.RECOVER_DIAG` (8s) while `_blockingAffs()` is non-empty.
- The stall release needs `S._diagAt >= rp.at` (sent after the last progress) and an age of at least
  `S.DIAG_SETTLE` (1.5s). In practice the release lands at about 10s, not 8.

### The end of a recovery does not wait for its clock (T113, 2026-12-24)

Measured in 12 raw records of 2026-12-21 to -24 (OURS, counted twice, the second time blind [checked: r-20261224170109-ba7afe10]): 141 recoveries took 593 s, a median 3.1 s, from the
moment at which we were fit (health at 95%, the last affliction off) to the landing. Four causes, four changes in 009:

| Cause | Now |
|---|---|
| The tick looks every 2 s (`RECOVER_TICK`), before the confirming DIAGNOSE and again after it; the answer comes in about 0.1 s | `S.onVitals` calls `S._recoverWake`: the first prompt that shows us fit brings the tick forward (0.05 s). The answer does the same (`S.onDiagnoseAnswer`, from `ataxia_diagnoseAnswer`). The 2 s stay as the backstop |
| A second DIAGNOSE less than 10 s after an answered one (72 of 125) | `S._recoverConfirmed`: an answer of THIS recovery, at most `S.CONFIRM_FRESH` (10 s) old, is the confirmation. The hidden count and the table hold what it said and everything since |
| The DYING FAST alarm (8 s) of the fight that we had left held the DIAGNOSE (21 recoveries, 89 s) | `S._alarmOver`: in a recovery, healed to the bar, with no denizen here and no lava, `ataxia_escapeOwnsEq` no longer answers "dying". A new alarm is stamped again by the next prompt |
| `You are in perfect health.` (280 of 1,307 answers) had no trigger, so nothing knew the moment of that answer | Trigger `unknown_checks/008` |

- **Only an answer from where we rest counts:** not one from before we came into this room, before the tumble ended, or before a hover was up. The blows of
  the seconds before we are away can bring an affliction that our table missed. Each recovery asks for itself (`S.recoverDiagnosed` is cleared at every start).
- **The hover ends when LAND can run** (`S._landWaits`): LAND needs balance and equilibrium, and the DIAGNOSE has just taken the equilibrium (0.85 s, OURS). So the
  hover goes on until both are back, `S.SKY_WAIT` (4 s) at the most, at the healed end, the cap and the stall release. Else the way back in deletes the queued LAND with
  its `cq all`, or the sweep walks on.
- **The sky is no cleared room:** the list up there is empty. `S.onTick` holds the sweep while gmcp says `Flying above` with no hover running (its own LAND can be
  refused too: OURS, 2026-12-23 12:41:27), `S.SKY_WAIT` at the most.
- Dehydrated no longer holds a recovery (`AFF_IGNORE`): only time cures it (45 s), so the 8 s stall release always came first (3 times on 2026-12-22 and -23, OURS).
  Icefisted and indifference are excused under their own affix only ("Three affixes do it in other words", below).
- The DIAGNOSE that the watch sent less than 1 s ago is the confirming one, not a second one.
- An import in the middle of a hover clears `S.flying`, so the next tick lands us; before, nothing did above the escape line. At or under it the hover goes on.
- `S._recoverFit` looks: health, `S._afflicted`, the bleed bar, the mana for a corrupted priest (`P.waits(true)`). The tick decides, with its own
  stall clocks, so a wake too many costs nothing. At most one wake each 0.5 s, none while a quicklook of dementia is on its way.
- **The gain, replayed on the same records:** the next step is free 250 to 310 s sooner in all, 1.8 to 2.2 s for each recovery (UNCHECKED). The low
  figure lets no earlier answer count. DIAGNOSE's own equilibrium is in it.
- **A refused LAND is queued by the game** and runs when the balance or the equilibrium is back, unless a `cq all` or an `addclearfull` of ours deletes it first
  (28 of 55: `kb/mechanics/launched-into-sky.md`, "Does LAND need balance?").
- Tests: `test_recovery_end_2026_12_24`.

### A recovery never sits silent (v4.7.389)

Live: "NOT going back in at 92% and still afflicted -- healing here first." then 30s of nothing until
the explorer watchdog's QL. The recovery was ticking every 2s, but HP was met and one affliction SSC
was not curing held `_mayReturn`; only "cured" or `RECOVER_MAX` (60s) could end it.

- `S._recoverWatch(s)` (009), called on every recovering tick below the company and hover-premise
  checks. Its record `S._rp` is keyed to `S.recoverStarted`, so every entry (ground, hover, tumble)
  starts fresh without each entry point resetting it; `S.reset` and the fixture clear it.
- **Progress** = an affliction from the last tick's set is gone, or HP rose while still below
  `recoverTarget`. HP above the bar is not progress.
- **Stall** = HP >= target, afflictions remain, no progress for `S.RECOVER_STALL` (8s): ends the
  recovery like the healed exit (land if up, clear hold, idle, settle + tick) and names the affs.
- **Status** every `S.RECOVER_ECHO` (6s); **ql** every `S.RECOVER_QL` (5s), ground only, not while
  `S.moveLocked()` or in lava.
- 008 `_exploreTick`: a consumed tick with `M.swarm.state ~= "idle"` re-arms the watchdog (not while
  paused).

### After an escape, and when the legs give out (v4.7.378, legs changed v4.7.513)

From a Monk death: the sweep walked on after an escape (twice, at 71%, blind, chased), the last
resort picked doors alphabetically into uncleared rooms, a pull overwrote the unjudged pursuit record,
a leap refused for broken legs left a false funnel and 8s of "escape under way", and the retreat line
said "LOW HP (100%)" for a damage-rate escape.

- **Heal where it lands.** `_beginEscape` (ground) sets `S._escaping`; the pulling branch, on landing
  anywhere but the swarm room or a real funnel, calls `S._recoverHere(why)` -- ground recovery with
  `S.recoverTarget = returnAt` -- unless `S._mayReturn()` already holds. Pulls are unaffected.
- **Best door.** `S._exitRank(dir)`: 1 visited and not just fled, 2 just fled / the swarm room, 3 unexplored
  (`exitDest` -> `MAP.rooms[dest].visited`), 4 a room an escape left this ripple with denizens alive (v4.7.676;
  the maintainer's ruling after the death of 2026-12-14 14:55:25: a KNOWN live denizen is worse than an
  unknown room). There, 59.6 s after a Roll Hide tumble out of a room with a fire elemental at 46%, the room
  ranked "cleared" (the rank-2 rule lasts only `FLED_MEMORY`) and DYING FAST tumbled back next to it.
  "Left alive" (`S._leftAlive`): `S._expectReturn` (each escape's start) notes the target it leaves
  (`leftId`; `S.LEFT_UNREAD` when GMCP lists denizens but the target has no reading) and the count
  (`leftCount`) on `ataxiaTemp.escapeBound.rooms[room]`. The mark counts only once we stand in another room
  within `S.LEFT_LAND_WINDOW` (15 s) of that start (`S._leftAliveWatch`, every prompt and room change, the
  explorer on or off); an escape that never left drops it, but not while we hover over the room nor for
  `ARRIVE_SETTLE` + `ENTRY_WAIT` after a landing (the escape bound judges the return first). It ends with the
  ripple; when we stand (not fly, settled) in that room and its own denizen list (`S._roomListProven`, stamped
  after the last arrival or landing: the sky's empty list is not the room's) is empty, landed or not; on a judged return (the escape bound,
  explorer on); or when that denizen is slain (trigger 340 -> `S.onSlain`) and it was the only one left.
  `mnem explore on` mid-ripple keeps the marks (`S.onRipple` keeps `escapeBound` in the same ripple).
  `S._backDir` refuses a way back into such a room (death 2026-12-14 15:38: the hit and run's step out
  tumbled back into 3 angels a DYING FAST tumble had left 23 s before). The escape route checks
  (`S._routeWhyNot`, `S._escapeRouteReady`, `S._beginEscape`, `S._retreatBlock`, and so `S.disengage`) then
  take a cleared room next door (`S._leftAliveSwapDoor`); the hit and run's refusal names the room
  (`S._backWhyNot`); a pull refused only by the mark fights in place without latching `S.noTactics`.
  `_panicDir` takes the lowest rank, sorted
  order breaking ties; `S._exitRankLabel` names it in the escape line. It shuts out the hit and
  run's forward door (`S.fwdShort`) only while we stand in `S.funnelRoom`, in every state
  (v4.7.598). That value is a door of the funnel room, and a re-entry that lands goes idle without
  `S.reset`, so it outlived its room: on 2026-12-03 at ripple 43 it shut out the cleared room
  behind us, and the tumble went into an unexplored room with two more dream horrors.
- **Pursuit record.** `S._noteRetreat` returns early while the current record has `landedAt`.
- **Legs (v4.7.513; crippled aliases added vNEXT).** `S._legsOut()`: crippled/broken/damaged/mangled, both sides. It no longer
  blocks a ground escape: the TUMBLE needs no legs (`kb/afflictions/limb-damage.md`, "Moving on bad
  legs"). v4.7.378 waited for a mend, and the Seasone death (2026-11-23) died in that wait at 23%.
  Any bad leg makes `S.moveVerb` return `tumble`; both legs out also make the Terror shed step
  (`S._shedCmd`) and the pull step-out (`S._escapeSuffix`) tumble. Each swarm tumble send stamps
  `ataxiaTemp.swarmTumbleSentAt` (`S._noteTumbleSent`; cleared by `S.onTumbleDone`). Trigger 345
  first feeds `S.onMoveLine`: a watched leap refused by the game is replaced immediately, even
  without a tracked leg affliction. A recent tumble keeps going when its STAND is refused.
  The old tracked-double-break fallback still calls `S.onMoveRefusedBound("both legs broken")`.
  A last resort sets `S.funnelRoom = nil`; the pulling branch requires `funnelRoom ~= swarmRoom`.
- **Refusal reasons (v4.7.513).** `S.disengage` returns `false, why`: `S._enabledWhyNot()` ("the
  explorer is off", ...), the cooldown, "bound", `S._routeWhyNot()` (the reason of
  `_escapeRouteReady`), or `S._escapeNo`. `ataxiaBasher_dangerLevel` prints "DANGER: cannot leave
  this room -- <why>." (5 s throttle per reason) and names it in the spike line. Before, it printed
  "no way out" when the swarm was only off: the explorer turns itself off on a death, so a manual
  re-engage ran with no escape at all.
- **Reason.** onVitals hands `_beginEscape` "DYING FAST (n%)" or "LOW HP (n%)" from `hppFresh`.

### Airborne and a refused leap (vNEXT, 2026-12-10)

The captured affix says "All denizens gain the ability to fly."
Our ring then takes us up, spends balance, and a magma elemental follows
(`kb/raw/live/2026-12-10_airborne_leap_death.txt:26`, `:461`, `:465`, `:476`).
`S._canFly` now calls `M.runHasAffix("Airborne")`, as `_preyAffix` does for Prey.
The registry matches the whole name, without case, for the current ripple
(`src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/017_Affix_Registry.lua`, `M.runHasAffix`).
The first attempted flight denied by Airborne says
`airborne affix: every denizen flies -- no fly this ripple`.
Its notice lives on `ataxiaTemp`, keyed by run and ripple (`009 S._canFly`).
The `fly == false` switch is checked first. Route/status queries pass the quiet argument
(`S._canFly(true)`, propagated by `_canHover`) and neither log nor consume this notice.
`017 M.AFFIX_REGISTRY` lists Airborne's response and names the shared flight gate.

Flight path audit, in `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/`:

| Path | Gate |
|---|---|
| Low-health hover and forced disengage | `009 S._beginEscape` asks `_canHover`, which asks `_canFly` |
| Followers outdoors | `009 S.onTick` asks `S._overFire` (no fire, Blazing's too, 2026-12-14) and `_canHover` after the outdoor, non-wall kite checks; a burning room is held on the ground and the line says `no fly-kite: the room is ablaze (the air burns)` |
| The kite's land/attack/fly wrapper | `009 S.decorate` asks `_canFly` before adding FLY |
| Converting the kite to a healing hover | `009 S._convertToHover` checks Airborne and uses the ground ladder |
| Late Airborne during `disengage`, `_outLeave`, or the low-health `onTick` / `onVitals` branches | Land, then continue through that caller's ground path. Disengage checks the route before reset and spends cooldown only on success; player ESCAPE retains its order, SAFE door and one-retreat exemption. Vitals checks the retreat block before reset, preserving the tactic and queue when blocked |
| Unconfirmed hover flight sent again | `009 S.onTick` asks `_canFly` before retrying. A newly learned Airborne affix also ends a confirmed hover |
| Magi cast exit, urgent exit, and flight retry | `K.flyWhyNot` returns `_canFly`'s reason; these action sites request the announcement, while status/eligibility calls stay quiet (`018 K.flyWhyNot`, `K.onCast`, `K.leaveNow`, `K.step`) |
| Magi stop requesting a hover | `018 K.stop` refuses the hand-off under Airborne, sends LAND and sets `M.explore.settling`; it does not claim the hover holds the air |

The prompt's `ll1` means a level-one left-leg affliction. Both `crippledleftleg` and
`brokenleftleg` print it (`src_new/scripts/levi_ataxia/levi/ataxia/008_Affliction_Colouring.lua:91`, `:96`).
The old swarm lookup omitted the crippled family. Both `legOut` copies now include it on both sides
(`009_Swarm_Tactics.lua`, `345_Broken_Legs_Block.lua`). The SLC's damage accumulator is a separate measurement, not the
prompt key (`.claude/projects/defense/README.md:143`); its level-one break handler resets damage
before marking the threshold broken (`src_new/triggers/levi_ataxia/for_levi/leviticus/038_Limb_Broken_L1.lua:78`).
It must not be used as proof that a leg can leap.

The game's refusal is enough even with an empty affliction table. Trigger 345 feeds it before
its old double-break gate. The sent verb lives on `S._moveWatch`, with its direction, room and
send time; stopping the watch, a room change or reset ends that evidence. A later plain walk
cannot inherit an earlier leap. Hit-and-run arrival uses the out verb recorded with its queued
chain; Magi retry callbacks update the watch with the verb they actually send.
`onEscapeLegRefusal` requires that recent watch in the same room. It records hurt legs on
`ataxiaTemp.swarmLegRefusedAt` until a leg-mend line, a new ripple, or `LEG_REFUSAL_MAX = 10`
seconds. Only a refused LEAP out is immediately replaced, once, with
`queue addclearfull free stand` and `queue add free tumble <dir>`, as separate sends
(`009 legRefusalActive`, `resendLegEscape`, `onEscapeLegRefusal`; trigger 345).
The replacement is watched like other escapes. `w.legHandled` is set before any send.
A watched TUMBLE's refusal is always the STAND: stamp it, log `stand refused`, and send nothing,
including after the 8-second tumble arm expires while the 12-second watch is still active.
A refused re-entry or any move toward the swarm becomes lost with a reason, never a tumble.
A known own icewall on either side of the edge also makes the watched move lost and disarms
the explorer; the retry sender checks the wall again. If a current-room wall makes `moveVerb`
choose LEAP while a leg is hurt, the retry refuses with a reason and sends nothing.
`S._checkMoveWatch` treats an explicit `false, why` resend result as lost immediately and
disarms the explorer, including the leg-mended resend path.
With the explorer off, a Magi escape's replacement never calls `M._tacticalArm`
(`009 onEscapeLegRefusal`, `resendLegEscape`). An idle swarm with an active Magi kite refreshes
`magiKiteHold` instead of enabling `escapeMode`; swarm-owned moves retain `S.escapeOn()`.
The existing panic door selection is unchanged (`009 S.panicTumbleReady`).

Tests are in `src_new/tests/test_mnemosyne.lua`, "Airborne and refused escape legs".
They isolate confirmed-hover loss from a Deluge-blocked unconfirmed retry, count the new
ripple's announcement, assert lost/disarmed wall refusals, and cover stale watches, delayed
tumble refusals, re-entry, explorer-off retries and late-Airborne caller contracts. AIR3 adds
vitals tactic preservation, Magi landing-settle and hold cleanup, current-room retry walls,
immediate lost-watch results, and queued hit-and-run verb propagation; the open-route tick
test checks its caller's reset reason as well as its final state.
Lua tests: NOT RUN for AIR3, as instructed; Claude runs them. Revert-to-fail behaviour
has been checked by tracing the assertions, not by executing mutations.
The in-game check is filed in `docs/live-checks.md`, `vNEXT (Airborne and escape legs)`.

### Wrath and Righteousness: def up and fight on (v4.7.372, changed v4.7.512 and by the release after v4.7.798)

"When you would die, the power of Righteous Fire will allow you to restore yourself to full health and
instantly slay the non-boss denizen that defeated you" (1h cooldown).

**The user's rule, 2026-11-23, replaces "escape the room" (v4.7.372):** "with boon wrath and
righteousness and we die, we need to continue to attack if more than one denizen in there. We usually
turn off all systems." So `S.onRighteousFire(how)` -> `systemDefup(ataxia.settings.defences.current)`,
then `ataxiaBasher_attack()` when a denizen is still here. It does not disengage. Before the defences it calls
clears `S._dyingFastAt` and, when a swarm move is under way that dying fast chose (`S._rfRateEscape`: the watchdog,
or its memory before any escape answered it), calls `S.reset("Righteous Fire: the DYING FAST escape is stale")` (death
2026-12-07_095040: a hit and run's step out, queued before the save, fired 30 ms after it into the room we had fled):
`cq all` (not in lava) drops the queued escape, escape mode and the pull end. It keeps everything, and says so, when
`S._rfKeeps` names an owner that full health does not answer: the player's ESCAPE order, a running Magi kite, a lock
retreat that has not landed (`S._lockReturn`) or a lock forming or the basilisk's gaze (`S._leaveStage`). A swarm move with no dying fast behind it
is kept too. `S.pursuedAt` and
`S._lastDisengageAt` are cleared and the one retreat is given back, so the ladder is free if the room
turns bad again.

**Detection.** The save's own line is CONFIRMED (the maintainer's paste, 2026-11-24,
`kb/raw/live/mnemosyne-righteous-fire-save_2026-11-24.txt`): "Fire surges about you, restoring you from
death's cold brink and bringing holy wrath down upon <name> in a brilliant conflagration." Trigger
`mnemosyne/115` (v4.7.518) matches its early phrase and calls `S.onRighteousFire("the fire line")`, which
drops a held death at once; it skips a save that the health jump ran in the last 3 s, unless a slain line is held. The backstop is
`S._checkRighteousFire(hp)` at the top of `S.onVitals`:
`mnemWrathRighteousness`, `RF_COOLDOWN` 3600s since the last, denizens present, and health up by
`RF_JUMP` (45) points to `RF_FULL` (95%) or more in one prompt. It reads the game's own health
(`hppRawFresh`), not health minus the numbness debt. **A jump is a candidate first** (`ataxiaTemp.rfJump`): it counts on a prompt 0.5 s
later (`RF_SETTLE`), and is dropped when our health is hidden (`ataxia_healthHidden`), in another room, when the reading fell back to where
it was, after 3 s, and while a slain line is held. On 2026-12-19 12:49:46.129 a reading of 54% to 100% counted at once; recklessness was
on us 3 ms later, and the 100% was its lie.

**The death signal that may be the save (`S.deathHold`).** "You have been slain by" turns everything
off: `ataxiaBasher_onDeath` (triggers 407, the "player death" event) disables the basher and clears the
queue, and trigger `mnemosyne/007` reports the death and stops the sweep. **The game prints that line at a save too**, and the fire line
after it: 0.00, 0.48 and 0.53 s later in the three saves on record (OURS, 2026-12-07 and 2026-12-19). So while the boon is held, inside
its hour too, each of those handlers asks `S.deathHold(key, fn)` first and waits. The fire line in that time is the save. Without it, after `RF_VERIFY` (1.5 s)
`S._resolveDeathHold()` judges by the state: ALIVE in the room we were slain in is the save (nothing is
turned off, and `S.onRighteousFire` runs if the detector has not run it); no health, or another room, is
a real death, and the held handlers run then. Not "at full health": we fight on during the hold.
**Two cases where only the fire line makes it a save** (`h.needLine`), because life in the same room proves nothing there: (1) inside the
boon's hour, where a rebirth is the likely answer; (2) when we entered this room less than 1 s before the line (`RF_REBIRTH`,
`ataxiaTemp.roomArrival`): at a death the rebirth's `Room.Info` can come before the slain line (2026-12-15 11:56:25).
Our hour is a belief, not a reason to skip the hold: on 2026-12-19 two real saves (12:49:49 and 16:46:14) came while it said "spent". Both
were handled as deaths, basher and explorer went off among the denizens, and each time a life was lost (`docs/reviews/rca-hamstrung-righteous-fire-2026-12-21.md`).
The one slain line of a save the detector already saw (in the last 3 s, and we are alive) is dropped with no
hold; a second slain line in those seconds is a new death and is held (`ataxiaTemp.rfSlainAt`). The hold is session state (`ataxiaTemp.rfDeathHold`, `rfDeathHoldT`), because `S` is saved to
disk; a hold older than 3 s has lost its timer and is given up. A starburst (trigger 406) is a real death at once
(`S.deathIsReal`), and calls `ataxiaBasher_onDeath(true)`, which is never held.

**Cost of the hold:** a real death inside the hour turns the basher and the explorer off 1.5 s later than before.

**Open:** what a boss kill does (the boon slays only a non-boss); the boon "can echo (max 8)", so its true cooldown can be shorter than our
hour. That matters only to the health jump now: inside our hour a jump alone is not read as a save. Outside the hour, a rebirth in the
very room of the death with no new `Room.Info` would still be read as a save; no such case is on record. Live checks 792 and 793.

### Senseless Flurry: numb before a never-walked door (v4.7.512)

User, 2026-11-23: "We should numb before entering a room, to save time. Waiting for a denizen to be in
room and then numbing gives them like 1 to 2 attacks to tank."

`M._exploreMove` asks `M._preNumb(dir)`. On a yes it sends two queue entries:
`queue addclear free stand;numb`, then `queue add free <dir>`. NUMB takes the equilibrium and a move
needs it, so one entry `numb;<dir>` would lose the move. The move timeout is 5 + `PRE_NUMB_WAIT` (3) s.
If that timeout finds us in the same room WITH a denizen, the move is not re-sent: a denizen walked in
while the move waited, the basher's round wiped the move, and a re-send would walk us out of the fight.
The room is decided again by the tick.

`M._preNumb` says yes when all of these hold: the door was never walked from this room (the same test
as the glance recon; a walked door leads to a cleared room); the glance did not name the room as lava
(`ataxiaTemp.mnemLavaPlan`); the move is not a swarm-tactics move, not a retry, and carries no raido or
hermit; and the keeper `ataxiaBasher_senselessFlurryNumb()` returns a numb (the boon, a Kaido stance or
Rain form, numbness down, its recovery over, the crowd gate, the 5 s attempt-hold, which this call arms and which replays the NUMB for its first 4 s).

**Why not "glance to see if a denizen is there"** (the user's other idea): the glance recon read two
facts from the glanced prose then, lava and "There are N greater elementals here."; since v4.7.785 it counts the
denizens too (`M.denizensAhead`), and the numb does not use that yet. A never-walked door is the test that needs no new parser.

**Not covered:** numbness that is still up from the last fight is not renewed before the move (whether
NUMB can be sent while it is up is not known), so it can fade early in the next room. A denizen that
walks in during the wait and does NOT make the basher attack before the equilibrium returns is left
behind by the move, as with any move.

### The movement lock (v4.7.243)

> "If we tumble and then leap or walk in a direction it cancels the tumble." — user, 2026-08-10

A tumble is a **two-stage action spanning ~4 seconds** (`You begin to tumble agilely to the <dir>.` → `You tumble out of the room.`), and any other movement inside that window cancels it. Five of our own paths could send one, so movement is now **serialised**:

```lua
function S.moveLocked()
  return (ataxiaTemp and ataxiaTemp.tumbleDir ~= nil) or false
end
```

It reads state that already existed — `ataxiaTemp.tumbleDir`, armed by `S.onTumbleStart` and released by `S.onTumbleDone` (the game's own completion line via `misc_alerts/005`, or the `S.TUMBLE_CONFIRM` = 5s fallback) — so there is no second lifecycle to keep in sync.

Guarded sites: `_tacticalGo`, `_beginPull`'s arm-timeout fallback, `_maybePanic`, `_beginEscape`'s hover branch, `_beginReenter`'s wall branch, and in the explorer `_exploreMove`, `onIceSlip`, `onWallBlocked`.

**`S.onVitals` is the one that mattered.** A Roll Hide pull tumble leaves `S.state == "pulling"`, and the only early return in `onVitals` is the `recovering` one — so two seconds into a four-second tumble it fired `cq all` + `_beginEscape` → `stand;leap <dir>`, throwing away a tumble that was about to land. It is also the single path independent of every existing hold, which is what makes it valuable *and* dangerous.

`_maybeTincture` sits **outside** the lock, deliberately: healing is not movement, and mid-tumble at crash HP is when it is worth most.

Also cleared on `sysLoadEvent` alongside `escapeMode` — both are timer-backed and the timers do not survive a reload.

### The tumble chain, and the line that says a tumble failed (v4.7.245)

> "Seems like tumble is a tad bit broken." — user, 2026-08-10

Live log: **four tumbles in nineteen seconds**, four rooms, while the Ablaze affix took ~1,200 per tick. HP 31% → 14% and stuck — *a recovery that keeps moving never recovers*. Two causes, neither of them the movement lock, which behaved correctly: these were **sequential** tumbles, not concurrent ones.

**Cause 1 — the mid-recovery tumble decided on a stale denizen list.** `M._roomHasDenizens()` reads `ataxia.denizensHere`, fed by gmcp `Char.Items`, which lags the room change. The recovery tick that fires *on arrival* therefore reads the room we just left. The arrival rooms in the log name no denizens at all ("Glowing pools of heat", "Upon a sluggish stream") — Roll Hide had shed the pursuers exactly as advertised, and we fled an empty room three times.

Same class as the v4.7.125 catch (airborne `Char.Items` reflects the sky, so a mob-filled ground room reads as clear), sign flipped. The explorer already carries a settle window for this; the swarm's recovery branch did not.

| Guard | Value | Why |
|---|---|---|
| `S.ARRIVE_SETTLE` | 1.5s from the tumble **resolving** (stamped in `onTumbleDone`) | inside it the tick is consumed and re-scheduled, not decided — the next look is at real data |
| `since >= 0` | — | a future-dated stamp cannot hold the settle open. Impossible on a monotonic clock, but the failure direction — a recovery tick that never decides again — is the one that hurts |

v4.7.245 also capped the chain at `S.RECOVER_TUMBLES` = 2 re-tumbles per recovery. v4.7.482 removed the re-tumble and the budget: each panic reset the budget, and the chain killed us. Company during a ground recovery now always hands back to the basher (see "One retreat, then we fight", below).

**Cause 2 — `You cease your tumbling.` was never wired to anything.** `misc_alerts/003` has printed a banner and sent `cq all` for a long time without ever telling the swarm. So a cancelled tumble was invisible to the only system that depends on tumbles landing: `ataxiaTemp.tumbleDir` stayed set until the `TUMBLE_CONFIRM` fallback expired — and since v4.7.243 made that state a **movement lock**, those were seconds in which nothing could move at all.

The log measures the cost: cancel at **11:40:41.115**, retry at **11:40:45.938**. Four and a half seconds at 14% HP in a burning room, waiting out a timer, while the line that said *this failed* was already on screen in a box.

`S.onTumbleCanceled()` retries immediately, sharing `S._tumbleRetry()` with the timer path so both honour `TUMBLE_RETRIES`. It is ordered **after** the trigger's existing `cq all` — that flush would otherwise wipe the retry it is about to queue — and is inert outside Mnemosyne and when no tumble is tracked, so the manual/PvP uses of the line are unaffected.

**A fallback timer is for when the game says NOTHING. When it names the failure, use it.**

### An escape waits for the equilibrium: nothing else may spend it (2026-11-30)

Two deaths of 2026-11-30, both Leviticus (Magi, v4.7.541) in the tower. Evidence:
`kb/raw/live/dyissan_swarm_death_2026-11-30.txt` (five Dyissans, 10:08) and
`kb/raw/live/tsoldasi_mystic_death_2026-11-30.txt` (one Tsol'dasi mystic, 11:12). The figures are
OURS (the death logs).

**The Dyissan death.** 10:08:19.8 "DYING FAST -- 66% ... bound". A potash heal 0.5 s later read
93%, the rate no longer counted, and the intent to leave was gone. The swarm pulled; the pull's hit
was the tower stormhammer ("Equilibrium used: 4.69s"), and the mountjump out waited for it at
65 -> 49%. All five followed. At 10:08:27.3 the arrival DIAGNOSE (0.78 s) and the class-cure
heartbeat's raw `cast bloodboil` (3.12 s, `can(x)/003 ataxia_loadCureHeartbeat`) took the
equilibrium in the room we landed in. At 28.6 the last stand queued `touch shield`; at 28.75 the
panic tumble's `cq all` (Roll Hide, on the reckless exemption) deleted it. Slain at 30.2 with the
equilibrium still down. The bloodboil printed no line and wrote no decision row: `send(cmd, false)`
has no echo, and its `cure` record folded into a twin 67 minutes old (below).

**The Tsol'dasi death.** At 13% the last stand queued the shield (11:12:58.44). Blackout had just
gone, so `004_Aff_gains_losses` sent `curing predict disrupted`, SSC concentrated, and the game
answered "You are already concentrating on regaining equilibrium." twice. Trigger 348 hides that
line and sent `cq all;diagnose`: each `cq all` deleted the queued shield, and each DIAGNOSE spent
0.78 s. The shield never rose. (ALLIES, sent on the same blackout cure, used no equilibrium in this
log: no "Equilibrium used" line follows it.)

The rules, approved by the maintainer 2026-11-30 ("proceed with your recommendations"):

1. **Dying fast outlives one heal** (three exceptions: "Healed before the tumble went", 2026-12-15; our own lava tick, "The MEMORY of
   that alarm", 2026-12-21; and a recovery that ended healed, `S._recoverEndHolds`, v4.7.847). `S.onVitals` stamps `S._dyingFastAt` on every prompt the
   damage watchdog fires (009:3351). For `swarm.dyingFastMemory` seconds (default 8, 009:216)
   `S.dyingFastRecent()` (009:2335) is true, unless an escape started since (`S.escapeOn` stamps
   `S._leftAt`, 009:2077). Within it: no pull starts (the `onTick` pull gate, 009:3137, says
   "DYING FAST Xs ago -- no pull hit: the escape goes first"), `onVitals` still leaves, `S._dyingFast()`
   counts staying as lethal (009:2346), and the basher's danger level still disengages (basher/001:787).
   **Not in a room with no denizen** (death 2026-12-07_090217, `S._rateAlarmHere`): a rate-only alarm (the
   watchdog or its memory; not the escape line, not the panic floor, not the `panicHp` floor) does not tumble
   or retreat when the room is PROVEN empty (`S._roomListProven`: a Char.Items.List for this room number came
   after the arrival, `ataxiaTemp.denizensRoomAt` >= `mnemRoomEnteredAt`, not under dementia). `onVitals` says
   "NOT leaving: the rate is from the room we left"; `S.panicFirst` refuses with the same reason. No stamp, the
   old room's List, a List older than the arrival: the alarm stands. `S._roomListFresh` (the hit and run's
   test, which fails open after 2 s) is not used for this.
2. **The pull's hit.** `S.pullHitPending()` (009:1340) is the decorator's own test. The Magi
   ladder's first rung is "pull hit" (basher/002:2991, `ataxiaBasher_magiPullHit` 002:3012). Since
   v4.7.545 (user, 2026-12-01) it is stormhammer at 3+ denizens with the mana, and the staffcast
   (1.56 s OURS) at 1-2 denizens or on low mana. Dying fast: no pull (point 1); the swarm leaves,
   heals to `returnAt`, and the next pull is the stormhammer. In v4.7.543 it was always the staffcast. Other classes are unchanged.
   A kept stormhammer or surge is counted again at each way in (v4.7.860, `ataxiaBasher_magiKeptCast`).
3. **Roll Hide (or Terror) first for a DYING FAST retreat.** `onVitals` hands a DYING FAST escape to
   `S._maybePanic(hp, true)` when the shed is ready (`shedOnRate`, 009:3471); the head reads "DYING
   FAST (66% hp)". The mountjump/leap stays the fallback. The shed is the same move as the panic: it
   spends the one retreat on its landing as the mountjump would, shares the 10 s panic cooldown, and
   the reckless, lethal and arms exemptions apply to it unchanged. It never replaces an escape of ours
   already under way (`S._escapeOwns`).
4. **Nothing spends the equilibrium while an escape waits.** One predicate,
   `ataxia_escapeOwnsEq(activeOnly)` (009:1873), returns the reason and a kind: `escape` (escape mode
   in the room it was armed in), `pull`, `tumble`, `retreat` (queued, not landed), `stand` (a
   last-stand shield queued and not up), then, unless `activeOnly`: `dying` (the memory) and `panic`
   (the panic floor with the shed ready). False while a recovery hover is up, while the kite runs,
   and with the swarm off. Who asks it: see `.claude/projects/basher/05-safety-systems.md`, "Nothing
   spends the equilibrium while an escape waits".
5. **One owner at the panic.** The basher's danger level asks the panic first (`S.panicFirst`,
   009:1839, from basher/001:774): a ready shed tumbles and the round waits, so no last stand starts
   behind it. When no shed is ready, a stand may start, and from then until its shield is up the
   stand owns the moment: `S._standOwnsMove()` (009:759) refuses the panic (`S.panicTumbleReady`,
   009:1723) and every other move of ours (`S._retreatBlock` 009:769, `_escapeRouteReady`,
   `_routeWhyNot`), because each opens with `cq all`. The losing path sends nothing and records a hold.

Tests: `src_new/tests/test_swarm_death_2026_11_30.lua` (cases a to g).

### One retreat, then we fight (v4.7.482)

> "We kept tumbling here from a room with 3 denizens into a room of 1 denizen. At this point. we should only tumble once. That is it. If there is a mob in that room. We have to kill it." — user, 2026-11-09

Live log (`kb/raw/live/mnemosyne-tumble-loop_2026-11-09.txt`): **seven retreats in 35 seconds** between the same two rooms, and a death. Three paths sent them, and none knew about the others: the panic tumble, the recovery re-tumble, and the escape ladder (the basher's disengage is the ladder too). Only the re-tumble had a budget, and each panic reset it.

Every ground retreat now reads one latch, `S.retreatSpentAt`.

| Question | Answer |
|---|---|
| When is it spent? | On the **landing**, in `S._noteLanding`. A refused leap or a lost tumble spends nothing. |
| What does it refuse, at any HP? (six exceptions: the reckless reveal, hidden health, a lethal hit, both arms out, the lock retreat's own disengage, and the start of a hit-and-run cycle, below) | The panic tumble (`_maybePanic`) and the DYING FAST shed (2026-11-30), the ground escape, the disengage (`S._retreatBlock`, which `_beginEscape`, `_escapeRouteReady`, `S.disengage` and both low-HP ladders read), and a new pull (the `onTick` pull gate). Since 2026-11-30 a queued last-stand shield refuses all of these too, exemption or not (above). |
| What stays allowed? | The outdoor recovery hover, the Seclusion fling, the lava escape (`M.onLava`) and a retry of the same tumble (`_tumbleRetry`). None is a walk into another room of the same fight. |
| What happens to a denizen in the landing room? | The normal basher fights it. |
| What gives it back? | The room is empty and `S._mayReturn()` holds (85% and cured), a recovery ends (healed, stalled or capped), a fit re-entry starts (`_beginReenter`), Righteous Fire, a reload (`S._restoreRetreat`). `S.onRipple` clears it for a new ripple or an explorer restart. |

**A Magi kites instead (v4.7.530).** Below the escape line a Magi in the tower does not take the ladder's one retreat: it casts, steps out on the cast line (outdoors it flies up instead, v4.7.531) and comes back (`mnemosyne/018`). The kite neither reads nor spends this latch; the pursuit, Prey, lethal and last-stand rules still stop it. See [08-magi-kite.md](08-magi-kite.md).

If the landing room empties and we are not fit, `S._recoverHere` heals there before the sweep moves on. Otherwise the sweep walks into the next room hurt, with no retreat left.

**The reckless reveal (v4.7.506).** "Once we cure recklessness and see our health is critical we need to leave." — user, 2026-11-20. Recklessness makes the prompt and GMCP read full health (`kb/afflictions/README.md`, "Recklessness hides our health"), so while it lasts no HP-gated escape can fire. The nightmare death (`kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt`) read 15696 HP until FITNESS cured it at 13:08:43:721 and the next prompt read 2743 (17%). The swarm then refused to leave: "LOW HP -- 17% -- NOT leaving: we already left one room". Now trigger `804_Recklessness_Cured` (`Prudence rules your psyche once again.`) stamps `ataxiaTemp.recklessCuredAt`. For 6 s after it, at critical health (`ataxiaBasher_lastStandCritical`: `escapeAt` % or `panicHp`), `S._recklessReveal` (`mnemosyne/009`:680) makes `S._spentRefuses` false, so the latch does not refuse ONE more ground retreat. `S._spendExemption` (009:765) uses it up in `_maybePanic` and `_beginEscape`. Pursued, Prey and the U-turn rule still refuse it. Tests: `test_swarm_tactics.lua`, the reckless-reveal cases.

**Hidden health (2026-12-04).** "We need to be more conservative because we cannot see our health." (the maintainer, 2026-12-04). Under the Bravado affix no cure ever reveals our health, so the reveal above never comes. While health is hidden, the decisions read an estimate (`basher/018_Hidden_Health.lua`; [the basher's safety doc](../basher/05-safety-systems.md), "Hidden health"). When that estimate is critical (`ataxiaBasher_lastStandCritical`), `S._spentExemption` returns `hidden`. That lifts the spent retreat ONCE per episode of hidden health. `S._spendExemption` uses it up and prints "HEALTH HIDDEN -- ...; leaving although we already left one room". Pursued, Prey and the U-turn rule still refuse it. The escape line is at least 50% while health is hidden (`S.escapeLine()`). This relaxes the user rule "One retreat, then we fight" (2026-11-09) by one retreat for each hidden episode, the same way v4.7.506 did. Tests: `test_hidden_health_2026_12_04.lua`.

**A lethal hit, and both arms out (v4.7.514).** (Since 2026-12-14 the lethal hit does not open a fled room whose own next hit kills us: "The escape timing", 5.) From the oryx death (2026-11-24, not filed in `kb/raw/`): one retreat spent, the only door a U-turn, and an ochre-necked oryx whose charge is one attack of two `Health lost:` lines (1020 + 2502 = 3522, then 1328 + 2879 = 4207 into 4207 health). For 12 s our health sat below one charge while the swarm said "what is in this one we kill", and from 10:09:11 both arms were broken, so our weapon round was refused.

- **Lethal hit.** `S._lethalHit` (009:703) is true when the biggest single attack in THIS room within `S.LETHAL_HIT_MEMORY` (30 s) is at least our health (`ataxiaBasher_safeHp`, health minus the numbness debt). The record is `ataxiaBasher_biggestHitHere` (`basher/001`:921), fed by `ataxiaBasher_noteAttackHit` (001:901) from every `Health lost:` line (trigger 351): lines within 0.25 s of each other in the same gmcp room are one attack. It lifts the spent retreat AND the U-turn rule (`_retreatBlock`, 009:1827): the room we fled is not certain death, this one is.
- **Both arms out.** `S._armsOut` (009:722) reads `ataxiaBasher_weaponRefused` (001:945): the game's refusal "You cannot do that because both of your arms must be whole and unbound." (trigger 344 stamps `ataxiaTemp.armsRefusedAt`; not while only a transfix refused the round, v4.7.662 (broken arms are stamped, transfixed or not, by `ataxia_selfArmsOut`): the game prints the same line after "You are transfixed and cannot do that. You must writhe to escape." with both arms whole) within 10 s, and `ataxia_selfArmsOut()` still true. It lifts the spent retreat only; the U-turn still needs 85% and cured. A class with an arm-free attack (Psion, Pariah) never gets that refusal, so it is not forced out.
- **One reader.** `S._spentExemption` (009:748) returns, in this order, `player` (only while the player's ESCAPE starts its move, 2026-12-04, "The SAFE room and the player's ESCAPE"), `lock` (only inside the lock retreat's own disengage, 2026-12-01, below), `hitrun` (only while a hit-and-run cycle starts, 2026-12-01, "Hit and run where the denizens hit hard"), `reckless`, `lethal`, `arms`, then `hidden` (2026-12-04, above). **Why `hidden` is last** (review of 2026-12-04): `lethal` and `arms` hold as long as their cause does, and `hidden` is good ONCE per episode of hidden health, spent by `S._spendExemption`. Asked before them, a lethal hit or both arms out under hidden health spent the one hidden exemption on a retreat the others carried anyway, and the next retreat had nothing left once the lethal hit aged out. `reckless` is also used up and is still asked before `lethal` (pinned by `test_swarm_tactics.lua`; not changed). `S._spentRefuses` (009:784) is `spent and no exemption`, and `_retreatBlock`, `_maybePanic` and the `onTick` ladder gate all read it. `S._spendExemption(dir)` prints why a ground retreat starts on an exemption ("LETHAL HIT -- ...", "BOTH ARMS OUT -- ..."). Pursued and Prey still refuse every exemption.
- **The bound line.** While bound, `onVitals` asks `_retreatBlock()` and prints "bound -- and free we still stay: <reason>." when the free prompt would refuse, instead of promising to leave (009:2864).

Tests: `test_swarm_tactics.lua`, "v4.7.514 -- a lethal hit or a refused weapon lifts the spent retreat"; `test_basher_noflee.lua`, the v4.7.514 cases.

**The lock retreat: leave before the lock closes, heal, go back in (2026-12-01).** "Please try and leave the room when getting close to hard lock and true lock (before this). Heal up and then go back in." — user, 2026-12-01. The log (not filed in `kb/raw/`): Dyissan archers in the tower; at 91% health the prompt read `Locks: PRE-LOCK 2/3` (asthma, slickness) for 1.5 s, the swarm and the basher said "cannot leave this room -- we already left one room -- what is in this one we kill", and the next volley's anorexia made it `Locks: soft, hard`. Health never fell, so no HP-gated path could see the lock coming.

| Question | Answer |
|---|---|
| When? | Our lock stage `ataxia_lockStage()` (`can(x)/003`:287, the prompt's `Locks:` tests) is 1 or more: two of asthma / slickness (or bloodfire) / anorexia ("PRE-LOCK 2/3"), or a soft, hard or true lock already closed. A denizen is here and the swarm is idle. `S._lockStage` (009:728) reads it. |
| Who asks? | `S.onVitals` on every prompt: when no HP emergency is wanted (009:3620), and after the panic before the HP ladder (009:3696, quiet: the ladder speaks next). `S._maybeLockRetreat` (009:782). |
| How does it leave? | `S.disengage("LOCK: <stage>")` (009:2745): the validated back route (a pull: funnel, then the re-entry gate), or else a door into a room we cleared (`S._escapeLastResort` in lock mode, 009:2559: `_panicDir` rank 1 only, never unexplored, never lava). Every refusal of the disengage still refuses: bound, a queued last-stand shield, followed, Prey, the U-turn, no route, the 10 s disengage cooldown. Bad legs tumble (v4.7.513). |
| The one-retreat latch? | Lifted for this disengage only: `S._lockLeaving` is set around the call, and `S._spentExemption` reads it before every other kind but the player's ESCAPE (kind `lock`), so the lock retreat never uses up a reckless reveal. `S._spendExemption` prints "LOCK -- ...; leaving although we already left one room (the lock retreat, user 2026-12-01)". No other path gets it. |
| The way back | `S._lockReturn` remembers the room we left. `S._lockGoBack` (009:842) walks back through the door to it (`S._doorTo`, walked edges first) in state `reenter` once `S._mayReturn()` holds (85% and cured): at the end of the recovery that follows the landing (009:3094), when the landing room is empty and we are fit (009:3288), and when we land already fit (009:3194). A pull's own re-entry counts too. Arrival back prints "back in the room we left for the lock" (`S._noteLockTrip`, 009:760). Not cured at the recovery's stall or cap, a lava door or room, no known door, two lost moves, or 120 s (`S.LOCK_RETURN_MAX`): the way back is dropped, the line says why, and the sweep goes on. |
| The bound | At most `S.LOCK_RETREAT_MAX` (2) LANDED lock retreats out of one room per ripple (`S._lockRetreats`, counted on the landing, cleared by `S.onRipple`, 009:4010, and by `M.onRippleReset`, 008:640, the real ripple boundary: the tower reuses room numbers); a lost move spends nothing. None out of the landing room before we have gone back: that room is fought, the v4.7.482 rule ("this is where the last lock retreat landed"). Each refusal is echoed once per 5 s and recorded (`swarm`, `hold`, skip `lock retreat`). |
| Outdoors | The disengage hovers (v4.7.215): the recovery flies up in the room and lands there, so there is no way back to walk. A hover counts against the bound at once. |
| Not covered | The explorer off (the swarm does not run), a pull's funnel or a recovery under way (the state is not idle: recorded, not echoed), and the basher's own danger check, which can still print "DANGER: cannot leave this room -- we already left one room" on the prompt before our handler leaves. |

Tests: `test_swarm_tactics.lua`, "2026-12-01 -- the lock retreat: leave at PRE-LOCK, heal, go back in" (14 cases, the real `ataxia_lockStage` loaded in its own environment; each guard was broken back and a case failed).

**The basilisk's gaze counts as a lock that forms (v4.7.853, `mnemosyne/033`, a precaution).** A shadowy basilisk killed us at 87% health with five afflictions of the mind on us
(`kb/mechanics/denizen-instant-kills.md`: one case, the rule is not known). With him here and four or more of them `S._leaveStage` says 1 with the words "THE BASILISK'S GAZE (n afflictions of the
mind: ...)", when no real lock stage stands. So the lock retreat goes at any health, with its cure next door and its way back. Live check 920. What differs from a lock:

- **Its own bound**: twice for each room, counted under `gaze <room>` in `S._lockRetreats`, so that it never takes a real lock's two.
- **A step and not a tumble** with Roll Hide (`S._gazeStepFirst`, read by `S._rollTumbles`, `S._shedCmd`, `S._outTumbles` and `S._noteRetreat`): a tumble stays 4 s and he acts every 2.1 s. When
  somebody came along with our last step into this room, the tumble goes, as from a boss. Acrobat and Prey tumble as always.
- **The way back waits for the mind** (`M.gaze.waits`): two or more curable ones hold every way back in to him, whatever rule of 009 took us out, and also the landing of a hover over his room. The
  hunting profile parks them, so `S._blockingAffs` counts them only then. His room is noted at each way out of 009, not at those of the Magi kite (018) (`M.gaze.mark`, `ataxiaTemp.mnemGazeRoom`: room, ripple, his ids, 120 s); his death or his
  arrival beside us ends the note. The wait is short: such an affliction stands 0.2 s (median), 1.6 s for nine of ten (OURS, 851 cures, 12 raw records). A hit and run waits 12 s at most, then
  the ordinary way back decides, with its stall release.
- **Where this retreat cannot go, nothing changes**: the hit and run and its way back in read `S._lockStage` (locks only), so they step out as before; FITNESS waits
  (`can(x)/003` `fitnessWaits`, `M.gaze.holds`) only while the step can go: tactics on, no two pieces of a lock, no refusal in this room in the last 3 s (`ataxiaTemp.mnemGazeNo`; while he stands with
  us in the funnel room or where we heal, that counts as a refusal).

**The escape bound: two stalled returns, then we fight (2026-12-07).** "we dont want a situation where we are being so defense that we cannot possibly kill the mob" (the maintainer). The escape ladder could leave a room, heal, and come back without end while the target regenerated ("tending his wounds") to full. Each way back in gives the one retreat back (`S._restoreRetreat`, called by `_lockGoBack`, `_hitRunGoIn`, `_beginReenter`, `_outGoBack`, the two ends of a recovery, the cleared room, Righteous Fire, and the reload). The pull cycle has `MAX_PULLS` and the lock retreat `LOCK_RETREAT_MAX`. This cycle had no bound, and outdoors `S._retreatBlock` answered before any latch was read. The review of the first version (2026-12-07, `docs/reviews/rca-escape-bound-2026-12-07.md`) found a refusal at critical health with no floor to catch us; the rows below are the fixed version.

| Question | Answer |
|---|---|
| Which leaving is counted? | An ESCAPE only. `S._noteEscape(room)` (009:993) arms the room (`S._expectReturn`, 009:980) and writes the retreat record (`S._noteRetreat`, 009:580). Its callers: the ground escape in `_beginEscape` (009:4233, so also every `S.disengage`: the basher's, the lock retreat's, the phial's) and the Roll Hide / Terror panic tumble (009:3532). The hover arms the room itself (009:4186). The Magi kite arms its fight room at each step out or fly when it was started for health (018:1003 `counted`, not for a kite started by the room's blows, `k.byRoom`, 018:641). NOT counted: a pull (`_beginPull`, 009:2891) and the hit and run's step out (009:1841) call `S._noteRetreat` alone. They hit on every visit and have their own bound (`MAX_PULLS` with `S._pullProgress`); counted, they armed this bound in the 4000+-hit rooms the hit and run is for (review finding C4). |
| What is an entry? | The next settled stand in an armed room, whatever brought us back: the escape's own return, a hover's landing, a walk of the sweep. `S._entryWatch` (009:1078) runs on every tick (009:4859) and every prompt (009:5529, above the hover's early return). It marks the armed rooms we are away from, or are above in the air. When we stand in one again, settled (`S.ARRIVE_SETTLE`, 1.5 s), on the ground and with a fresh reading, it judges the return ONCE and disarms the room: a later walk back is not judged until another escape arms it. In the room it also takes the baseline. A different target there (the old one died, or the basher took another) starts a new count. A return to an empty room starts a new count. A return with no fresh reading for `ENTRY_WAIT` (10 s) is not judged, says so ("... no fresh reading of the target since we came back for 10 s -- this return is not judged"), and disarms; the count stays. |
| What is measured? | `S._entryStall(cur, needFresh)` (009:1019). The target's id and hp% (`S._entryReading`, 009:970: `S._targetHp`, and only a target that is in this room) against the SERIES REFERENCE: the reading when the count last started (the baseline, the last progress, or a new target). A STALL is the same id not lower than the reference by `ESCAPE_PROGRESS_MIN` (5). Progress is hp at least 5 points under the reference, another id, or the target gone; the count goes back to 0 and the reference moves to that reading. So 60 -> 58 is a stall, and 80 -> 76 -> 72 is one stall and then progress (8 points under 80). The first version compared each entry with the previous one only, and called 80/76/72 two stalls: a steady one-blow chip armed the bound (review finding S2). The margin is our choice: about one of our blows. A cycle that `S._pullProgress` (009:1671) counts as progress (the hit and run's own comparator: fewer denizens, a greater gone, the target chipped) also starts the count again (`S._escapeBoundProgress`, 009:1001, called at 009:1680). |
| A fresh reading only | A return is judged only on a `gmcp.IRE.Target.Info` the game sent AFTER we arrived (`S._readingFresh`, 009:935), and on the health IN that message: `S._noteTargetInfo` (009:911) keeps its time, id and `hpperc` (`ataxiaTemp.targetInfoAt` / `targetInfoId` / `targetInfoHp`), and the judge reads that value when the id is our target's. The denizen state is copied from gmcp only on the prompt (`ataxia/010_Prompt_Running.lua:104`), so on the vitals event it can still hold the value we left the target at: 85% sent on our return read as the 50% we left, and a stall read as progress (review finding S3; the code path is confirmed, the game's timing is not). The handler is on the exact event (009:6158). `S._noteRoomArrival` (009:924) stamps each arrival: a new game room number, or a takeoff or landing (the hover renames the room), from the `gmcp.Room` handler (009:6148) and, as a backstop, from the watch. Until a fresh reading comes, the reading is unknown: no stall, no progress, and the count stays. |
| The bound | `ESCAPE_STALL_MAX` (2) stalled returns into one room this ripple: the next escape that room's fight would start is refused. `S._escapeBoundWhy()` (009:1158) is read by `S._retreatBlock` (009:2303) before its outdoor hover answer, by `S._routeWhyNot` (009:4150) and `S._escapeRouteReady` (009:4162) before theirs, and by the Magi kite before it starts (`K.wanted`, 018:592) and before each step out (`K.leaveNow`, 018:995: the kite ends, "NOT leaving -- the escape bound: ..."). So the hover is bounded too, and so are the basher's disengage and the last stand's question. We fight in place, as the pull and lock bounds do. The low-HP prompt says "NOT leaving: 2 stalled returns into room R this ripple: <name> (<id>) was at H% when we came back (F% when the count started) -- it healed while we were away, so we fight it here (the limit is 2)". The text holds no live value, so the basher's "DANGER: cannot leave this room -- ..." line, which prints again only when the reason changes, does not print every round (review finding C3). "it healed while we were away" only when the reading rose above the health we left it at (else above the last entry); otherwise "no progress since we came back" (review finding S5). The second stall prints and records "ESCAPE BOUND -- back in room R ...: the next escape from this room fights here instead." |
| Not bounded (the exemptions) | All read in `S._escapeBoundWhy` (009:1158). (1) The player's ESCAPE, an order (`outLeaving`). (2) The lock retreat (`S._lockLeaving`, set around its one `S.disengage`, 009:1295): it leaves at PRE-LOCK, before the lock closes, and has its own bound of 2 (`LOCK_RETREAT_MAX`), which still refuses in a bounded room. The first version refused it (review finding S1). (3) The Seasone phial disengage: `S.disengagePhial` (009:4362) sets the file local `phialLeaving` around its one `S.disengage`, and `M.onSeasonePhials` (004:1432) calls it. A repeat burst is a truelock one tattoo cannot answer twice. A refused phial disengage now prints the disengage's own reason ("PHIAL BURST #n -- NOT LEAVING: <reason>"), never "NO ESCAPE ROUTE" for every refusal (review finding C2). (4) A lethal hit here (`S._lethalHit`) and both arms out (`S._armsOut`): the causes that lift the one-retreat latch (review finding C1). (5) DYING FAST: the damage watchdog (`ataxiaBasher_isDamageRateExtreme`) or its memory (`S.dyingFastRecent`). (6) NO FLOOR: at or under the escape line, or raw health at the panic floor (`ataxiaBasher_lastStandCritical`, the stand's own test), when neither floor can act (`S._escapeFloorWhyNot`, 009:1130): no Roll Hide / Terror (or `mnem swarm panic off`), and no last stand: Bravado, Rimewrought, a shield breaker here, hits passed our shield in this room, prone on a bad leg, `bash laststand off`. Without this the first version refused the escape at 21% under Rimewrought and the basher attacked to death (review finding S1, CRITICAL). It reads the floor's gates directly; `ataxiaBasher_lastStandWanted` asks `S._escapeRouteReady`, which asks the bound. The Roll Hide panic tumble, the last stand and the Seclusion fling (`S._maybeSeclusion`, 009:3696, run first on every prompt at 009:5549: it heals and leaves at the panic floor, reads no bound and arms no room) are not bounded: they are the floor. The fly-kite's conversion into a hover (`S.flying`) is next door, not in the fight room. Each exempt escape's return still counts. |
| Reset | A new ripple: `S.onRipple` (009:5998), `M.onRippleReset` (008:1047), and the state's own ripple key. The target's death, another target in the room, progress, or the hit and run's progress. NOT the escape's own room change. |
| State | `ataxiaTemp.escapeBound` (`S._escapeBoundState`, 009:947), `ataxiaTemp.targetInfoAt` / `targetInfoId` / `targetInfoHp`, `ataxiaTemp.roomArrival`, and the handler id `ataxiaTemp.mnemTargetInfoH`, not `S`. `S` is `ataxia.mnemosyne.swarm`, which is saved to disk (`ataxia_saveSettings` saves all of `ataxia`, and the load's `deepMerge` writes each saved scalar over the code's). The limits are file locals (009:901: `ESCAPE_STALL_MAX` 2, `ESCAPE_PROGRESS_MIN` 5, `ENTRY_WAIT` 10; read them with `S.escapeBoundLimits()`): as `S.X = S.X or 2` the first save froze the number on the profile, and a later change never reached it. The old saved fields `S.ESCAPE_STALL_MAX`, `S.ESCAPE_PROGRESS_MIN`, `S.ENTRY_WAIT` and `S._targetInfoH` are set to nil at load and never read; the old handler id is cleared, never killed, because after a load it is an earlier session's number (review finding S6). |

Known limits: (a) A target change resets the count (009:1115, and the bound reads only while the counted target is our target here, 009:1167), so a room whose basher swaps targets between returns is never bounded; kept on purpose (review finding S4). (b) The first escape out of a room is judged only against a baseline taken in the room. If an escape left within 1.5 s of arriving, its first return becomes the baseline, and one more cycle runs before the bound. (c) UNVERIFIED: whether the game sends `gmcp.IRE.Target.Info` again when we come back, before the target is hit. If it does not, the first fresh reading is the one after our first blow, and every entry is measured about one blow in; the 5-point margin absorbs one ordinary blow. A return with no fresh reading in 10 s is not judged. (d) With no floor at critical health the bound stands down, so a regen loop can still run in a Bravado or Rimewrought room, or against a shield breaker: a loop is the price of not dying there. (e) The Seclusion fling does not count as a floor: when it is ready and nothing else is, the bound still stands down.
Tests: `test_escape_bound_2026_12_07.lua` (47 cases: the comparator, its margin and its series reference, the real ladder indoors through `_beginReenter` and outdoors through the hover's landing, a return with no fresh reading, the Target.Info value, the lock retreat's exemption and its own bound, a test per floor gate, dying fast, a lethal hit, both arms out, the room change, the target's death, the ripple, the player's ESCAPE, the hit and run not counted and its progress, the Magi kite, the phial disengage through the real `M.onSeasonePhials`, the saved fields; the S1 and S2 fixes were broken back and their cases failed).

**Known cost, accepted by the rule:** an unkillable hazard or a strong denizen in the landing room can kill us. There is no config switch. Since v4.7.486 the basher's last stand (below) shields at critical health when no retreat is left.

Three guards came with it:

- **`S._retreatInFlight()`.** A free-queued panic tumble can wait up to 5.5 s for balance, and we are still in the old room. Until it lands, or for at most `S.TUMBLE_ARM` (8 s), the recovery holds, because a hand-back lets the next attack's `queue addclearfull` wipe the tumble.
- **`noLadder` in `onTick`.** With the latch spent and no hover possible, the tick skips the low-HP branch. An early return there would skip the `pulling` and `funnel` branches that heal where an escape lands.
- **False landings.** `_noteRetreat` sits below the `MAX_PULLS` refusal in `_beginPull`, and `S._forgetUnlandedRetreat()` drops the record of a retreat that never left. Otherwise the next walk of the sweep reads as its landing.

`S.reset` does not touch the latch, because the panic and the ladder both reset on their way out.

**The landing is recorded by whoever asks first (v4.7.483).** "We tumble out, successfully and then tumble back IN????" — user, 2026-11-09 (`kb/raw/live/mnemosyne-tumble-back-in_2026-11-09.txt`). A landing's GMCP comes before its text. `gmcp.Room.Info` moves the map and lifts escape mode, then the basher's `gmcp.Char.Vitals` handler (registered before ours) can call `S.disengage`. When only `_checkPursuit` armed the latch, that disengage read it unarmed, its `S.reset` released the move lock, and its `_noteRetreat` wrote over the record of the tumble that had just landed. Our own `onVitals` then saw no landing and the panic tumbled back in. `S._noteLanding()` now does the recording, and `_retreatSpent`, `_noteRetreat`, `_forgetUnlandedRetreat` and `_checkPursuit` call it first. `S.disengage` also returns true while `S.moveLocked()`, and `S.onTumbleStart` restarts the record's 15 s "never left" clock.

### Prey blocks every ground retreat; the last stand shields (v4.7.486)

From a death (`kb/raw/live/mnemosyne-tashla-prey_2026-11-10.txt`, the profile still on v4.7.478):
the DYING FAST leap at 70% went into a room with a blood pool. Under **Prey** both tash'la arrived
0.6 s later, and under **Sanguine Restoration** the pool healed them twice. The U-turn rule then
refused the way back, and the only action left at 28% and 15% health was another attack. Facts and
lines: `kb/mechanics/mnemosyne-affixes.md`.

- **Prey.** `S._preyTracks()` (009:574) is true when this RIPPLE's affix list holds `Prey` (the whole
  name, case-blind) and neither Roll Hide nor Terror of the Skies is held. `S._retreatBlock` (009:589)
  then answers "Prey -- every denizen tracks a retreat, so we fight here", so the ground escape, the
  disengage and both low-HP ladders stay in the room, with nothing torn down (the v4.7.314 rule).
  The outdoor hover is not a ground retreat and still flies. Pulls are not affected.
- **The boons that cancel Prey (v4.7.581).** User, 2026-12-03: "Prey is canceled out by specific boons like roll hide,
  maklak's promise, etc." The boon works only with its own move, so the escape under Prey uses that move:

  | Boon | The escape (`S._beginEscape`) | It stays when |
  |---|---|---|
  | Roll Hide | a TUMBLE (`S.moveVerb`; before, the ladder leapt, which trackers follow) | never on Prey |
  | Terror of the Skies | the ordinary jump: any move sheds | a boss is here |
  | Maklak's Promise | mode `wall`: `point <bracers> <back>`, then a leap over it (`S._escapeWall`, `S._tacticalGo`) | a boss is here, a leg is broken (no leap), the room is icy, no bracers of frost, or no checked way back. The refusal line names the reason |

  Without Prey the escape is the bare jump, as before. If they follow through the wall, `S._pursued` refuses the next one.
- **The last stand** lives in the basher (`ataxiaBasher_lastStand`, basher/001:850): in a
  no-flee area, at `escapeAt` or `panicHp`, with `S._escapeRouteReady()` false, it sends
  `cq all` and `touch shield` (and, when prone, a queued stand: TOUCH SHIELD needs us standing,
  v4.7.521) even though `canShield()` says no, and holds every round from that
  send until 70% health (v4.7.490; before it, the next attack round deleted the queued shield;
  since v4.7.519, in a room of shield-safe denizens, until 85% and cured).
  Two sends with no shield end it, with a 10 s cooldown. Prone on a bad leg no stand starts, and
  one whose shield is not up ends, because the stand is refused (v4.7.521). A
  denizen that breaks the shield is learned and never trusted again. Full rules:
  `.claude/projects/basher/05-safety-systems.md`, "The last stand".

Not built (the user's choice, 2026-11-10): recording blood-pool rooms and keeping retreats out of them.

### A room of shield-safe denizens gets the shield, not the retreat (v4.7.519)

The maintainer (2026-11-24): "there are some mobs who cannot break shields... this has to be tracked
so we know when to touch shield instead of running". In the log
(`kb/raw/live/mnemosyne-shield-safe-mobs_2026-11-24.txt`) a savage boar and a fearsome lion only ever
hit our shield, and the stand let go at 72%.

- **The ladder asks first.** `S.onVitals` (009:3099), once it wants an escape or a panic (HP at
  `escapeAt`, `panicHp`, or the damage watchdog) and past the emergency cooldown, calls
  `ataxiaBasher_safeStandBegin(hp, cause)` (basher/001:1265) under `pcall`, ahead of the bound wait,
  the Roll Hide panic and the retreat. On true (every hostile denizen here is shield-safe and the
  shield can go up) it prints `<LOW HP|DYING FAST> -- <hp>% -- NOT leaving: every denizen here is
  shield-safe (<names>) -- shielding instead.` once per 5 s (`S._sayOnce("shieldsafe")`) and returns:
  nothing is reset and no move is sent. On false, or an error, the ladder runs exactly as before.
  Prone on a bad leg it returns false ("prone on a bad leg: the stand is refused, so no shield"),
  and ends a shield-safe stand whose shield is not up, so the ladder tumbles (v4.7.521).
- **The basher holds it.** The stand is the basher's last stand with `ataxiaTemp.lastStandSafe`: it
  holds every round until the explorer's return gate (`S._mayReturn()`: `returnAt` 85% and cured), up
  to 120 s, and ends at once (back to this ladder) when an unsafe denizen comes in or a hit passes the
  shield while a retreat is open. Rules, the saved record and its limits:
  `.claude/projects/basher/05-safety-systems.md`, "Shield-safe denizens".
- Under Prey nothing changes in the ladder (the retreat is refused anyway); the old last stand now
  holds to the same return gate when the room is shield-safe, instead of letting go at 70%.

Tests: `test_swarm_tactics.lua`, "the low-HP ladder asks for a shield-safe stand before it retreats"
(a spy for the basher function); the real function in `test_shield_safe.lua`.

### Hit and run where the denizens hit hard (2026-12-01)

**Stay and fight comes first (v4.7.842, `S._standsIn`).** Against one or two denizens no cycle starts while our health is over the escape line after the blows of the time that we
need to get out: 3 rounds for one, 4 for two, and 2 more when the way out is a tumble without Acrobat (4 s in the room). A round is the biggest blow of each this ripple
(`S._roomRound`), or 2 s at the room's own rate when that is more (`S._roomRateHard`), and each blow must be known by its own. Asked at each prompt, and next door before the way back in (`S._hitRunStill`: then the way in is a plain one, only at 85% and cured, never into a room left DYING FAST).
After a plain way in no `S._hitRunArrived` runs, so `S._maybeHitRun` itself asks `S._pullProgress` before each new cycle: else three cycles that make progress end hit and run in that room. Never in a crowd (`S._crowded`: also two greaters), with the boss (but for the room rate, next paragraph),
on the last life, under Bravado or hidden health, with a lock forming, dying fast or Prey; the player's press and the damage alarm go before it; three or more keep the count rule.
Why, and the numbers: `docs/plans/wade-adaptive-waits.md`, "Rooms of 1 and 2, decided". Tests: `test_stay_and_fight_2026_12_23.lua`. Live check 881.

**The ripple's boss, when the room rate is the only reason (2026-12-24, `S._standsIn(kinds, count, rateOnly)`, `S._bossStands`).** The rate (30% of our health in 6 s) is gross, so a boss alone reaches it in most fights:
16 of 19 boss fights below ripple 30 in 13 raw records (OURS, UNCHECKED). He may be stood against when he is alone, the ripple is below 30, our health is 75% or more and seen, and 4 rounds (6 with the slow tumble) leave us above the escape line. One of these rounds
is the biggest blow on record for his kind (`ataxiaMobs.expect`, `big`) when that is more than his round here: the weak point of the plain sum is a rare blow (Hildabroom, ripple 10, 2026-12-23 14:44: 11% known, then 22%). A boss with no biggest blow on record is not stood against: no row in the table (Hycanthus: 1,070 at most, then 4,356, OURS), or a `rough` row with his typical blow only (Beck, Quackers, Mhunna).
All other refusals stay. A big hit, a known deadly room, the player's press, the count rule and the alarm are asked as before; next door the same rule holds when no big hit sent us out (`hr.big`), and a boss that came after us is never stood against. The sentence begins with "the boss: ".
The numbers (OURS, UNCHECKED, one recount in Python, not the Lua): of 113 starts at a boss by the rate alone in December below ripple 30 the plain sum says stay in 52, step out in 34, and 27 cannot be told. After a yes in the raw records our health stayed at 67% or more for 15 s; a replay with no healing ended at 36.4% at the lowest.
Both deaths beside a boss below ripple 30 (Cloussoi, ripple 25, 2026-12-23) are a no from the first blow. The rare blow takes away 110 of 605 prompts that said stay (a second, simpler count of the same records), none of them at Giacinto and Hildabroom of ripple 10, where the steps out cost most (38 and 17 s).

**Tested and not built (2026-12-24): to forget the deadly rate of a room that we left** (`S.dyingFastRecent`, 8 s). It would save about 2 s a wade and take away 4 to 5 exits at 48 to 78% health (OURS). The memory stays.

> "Starting around level 30 (wades), the denizens start hitting very hard depending on your boons, when we see that it is better to do hit and run tactics. Hit, run, heal quickly, go back in hit, run, heal. Time for one sip and go back in." — user, 2026-12-01. The bar: "I mean 4K a hit here."

The screenshot behind the bar (OURS, 2026-12-01, `kb/raw/live/fire_elemental_hit_2026-12-01.txt`): "As a lesser fire elemental flares brightly, the area is blanketed with a thick cloud of ash and smoke, making it hard to breathe and causing your eyes to water." then `Health lost: 2364 (fire).` and `Health lost: 2631 (asphyxiation).`: one attack of 4995. Our maximum health is about 9-11K (OURS: the lava log of 2026-08-11 read 10,939, the Tsol'dasi death of 2026-11-30 read 9,400; not a figure the maintainer gave), so 4000 is about 35-45% of it, OURS.

The code: `S._maybeHitRun` (`mnemosyne/009`:997) and its helpers (009:890-1110), settings in `S._cfg()` (009:218), the command `mnem swarm hitrun [on|off|now|from <wade>|hit <health>|rate <pct>]` (`mnemosyne/003`:420). Since 2026-12-04 a room is also hard by the room rate, at any wade, and by the player's press ("The player's HIT AND RUN and the room rate", below); `S._hitRunWhy` (009:2283) is the one reader of the three; since 2026-12-14 also of the count rule ("The count rule: hit and run in a crowded room", below).

| Question | Answer |
|---|---|
| When does it start? | The explorer and swarm tactics on, the swarm idle, a denizen here, from wade `swarm.hitRunFrom` (30), and one attack in this room in the last `S.HIT_RUN_MEMORY` (30 s) took `swarm.hitRunHit` (4000) health or more (`S._hitRunApplies`, 009:936). One attack is the sum of its `Health lost:` lines (`ataxiaBasher_biggestHitHere`, `basher/001`:1627: lines within 0.25 s in one gmcp room). Asked by `onTick`'s assess at any denizen count (009:3609), by `S.onVitals` on every prompt that wants no emergency (009:3911), and by the dying-fast alarm (below). |
| Why this rule? | "Depending on your boons": the wade alone does not say a room is dangerous, the damage we take does. The record already feeds the lethal-hit rule (v4.7.514) and the Magi stands, so the cycle reads what is already measured. The threshold is absolute health, not a percentage, because the user named a number. Two separate 2500 attacks do not qualify; one 3500 attack does not. |
| The cycle | **Hit**: the next attack round carries the step out (`S.decorate`, `queue addclear free lvmove`), exactly as a pull (`S._beginPull`, 009:1664, prints "HIT AND RUN -- ..."). **Run**: into the room we came from (`_backDir`), only when it is rank 1 (cleared: never unexplored, never lava) and not a U-turn unless `S._mayReturn()`. A crowded indoor room with icewall on walls the door and leaps it, as any pull. **Heal**: in the funnel room, one health sip ("The elixir heals and soothes you.", `ataxiaTemp.healthSipAt`, `balances/002`), or one Hot Springs heal (`ataxiaTemp.hotSpringsHealAt`, `magi_offense_tracking/033`), or one sip clock (`S.HIT_RUN_SIP_CLOCK` 4.4 s, the ALL LOGS median in `kb/mechanics/foundations.md`) with neither, counted from the landing (009:1873). **Back in** (`S._beginReenter`, 009:1926; `S._hitRunReady`, 009:1082): that one heal, no lock forming, health above the escape line and the panic floor, and no attack of the last 30 s (any room) as big as our health (`ataxiaBasher_safeHp`): one blow in there must not kill; with two or more denizens one round of every one of them must leave us above the escape line (v4.7.669, "The crowd death" below). Not the ordinary 85%-and-cured bar. **Back in carries the hit and the step out** (2026-12-01, below: "In, hit, out"); without a recorded hit, back in the room the assess starts the next cycle while the hits stay hard. |
| Out first, no hit | When the next blow kills (`S._lethalHit`, 009:628) or we are dying fast and have not left since (`S.dyingFastRecent`, 009:2805): the step out goes at once with `cq all`, no attack round (`S._pullNoSwing(why, true)`, 009:1720). The user's v4.7.545 rule: "if we are dying fast, we should leave, heal up and then stormhammer once and run out of the room again". |
| The one-retreat latch (v4.7.482) | Not refused: an exemption of its own kind, `hitrun`, read by `S._spentExemption` (009:757) only while one cycle starts (`S._hitRunLeaving`, set around the call), as the lock retreat's. `S._spendExemption` (009:790) prints "HIT AND RUN -- ...; stepping out although we already left one room (hit and run, user 2026-12-01)". No other path gets it, and each re-entry gives the retreat back as every re-entry does. |
| Refusals, said and recorded | It does not start, and says why once per 5 s for each reason (`S._sayOnce("hitrun-<key>")`; under the dying-fast alarm it is asked once a second, `S._rowDue`, decision `hold`, skip `hit and run`), on: lava; a last stand or a shield-safe stand owning the room; bound; followed (pursued) with no boon that sheds or blocks followers (2026-12-01, below); Prey; no cleared room behind us; a back door that is not rank 1; a U-turn not yet allowed. It stays quiet (recorded only) where another owner speaks: the escape line or the panic floor, the swarm not idle, a lock forming, the Magi kite or the Magi reflection stand active, a tumble or retreat in flight, a room already given up (`noTactics`). Then we fight on. |
| What ends it | The room clear. The hits no longer hard (no attack that big in 30 s). The escape line or the panic floor (the ladder, the panic and the last stand own those). A lock forming (the lock retreat owns it). Followers WITHOUT a shedding boon: the funnel fights them, as for any pull, and a swarm that followed (`S._pursued`) refuses the next cycle; with Roll Hide, Terror of the Skies or Maklak's Promise (walled) they do not end it (below). `MAX_PULLS` (3) cycles with no progress, then `noTactics` and the room is fought in place (progress, a kill or a chip on the target, refunds the budget). No heal and safe way back within `S.HIT_RUN_WAIT_MAX` (12 s) next door: "hit and run ends here", and the ordinary re-entry (85% and cured) decides. A new ripple (`S.onRipple` -> `S.reset`), a reload (`S._hitRun` is cleared at load, 009:135), `mnem swarm hitrun off`. |

**Our last hit emptied the room (v4.7.829).** The step out rides the hit, so it goes also when the hit kills the last one in there. The cycle then waited next door
for a heal and went back in to nobody: 18 of 30 ways back in the wade 2026-12-22_165823 (OURS), one of them 13.5 s from the kill to the sweep's next step. Now
`S._hitRunEmptied()` reads the room's own fresh list of the last prompt in there (count 0, no kinds): the funnel waits for nobody ("nobody was left in there"), and
`S._beginReenter` ends the cycle at once (`S._hitRunDone`, row `go on`). The same tick then goes on as an idle one next door: under 85% or not cured it heals here
(`S._recoverHere`), fit it gives the one retreat back and the sweep goes on. The first cut returned to the sweep with the retreat spent
(`docs/reviews/rca-emptied-room-2026-12-23.md`). A list that was not fresh keeps the old way. A wall of ours that stands behind us stays; a walk that meets it leaps. Live check 856.

**The dying-fast alarm is the cycle's in its room.** One hard hit trips the damage watchdog by itself: `ataxiaBasher_isDamageRateExtreme` (`basher/001`:653) divides by at least `ataxiaBasher_dmgMinSpan` (3 s, 001:547), so 4995 reads 1665 a second, and 9,400 health lasts 5.6 s at that rate, under `dangerTTL` 6 s (001:657). Left alone, the basher's danger level would disengage, or the ladder would retreat to 85% and cured, on every hard hit: the opposite of "time for one sip". So, above the escape line and the panic floor, `S.hitRunOwnsAlarm` (009:1063) takes the alarm: a cycle already stepping out keeps stepping out (a hit not yet sent is dropped, out first), and an idle room starts a cycle with no hit. Two callers: the basher's danger level, before the panic and the disengage (`basher/001`:773, returns `wait` with decision `danger` / `hit and run`), and `S.onVitals` after the emergency cooldown and before the Roll Hide shed (009:3983). The back-in gate does not read the watchdog: it would still read the hit that made us leave.

**Precedence** (first that acts wins):

| Order | Owner | Over the hit and run when |
|---|---|---|
| 1 | Righteous Fire, a recovery under way, the tincture, the movement lock, Seclusion | always (the swarm is not idle, or `onVitals` returns earlier) |
| 2 | The Magi kite (`018`) and the Magi reflection stand (`017`) | while active: the cycle refuses quietly |
| 3 | The escape line (`escapeAt`) and the panic floor (`panicHp`): the shield-safe stand, the reflection stand, the kite start, the bound wait, the Roll Hide panic, the lock retreat, the HP ladder, the last stand | always: the cycle never acts at ladder health, and a cycle next door ends at it |
| 4 | The lock retreat (2026-12-01, above) | a lock forming (stage 1+): the cycle refuses and the lock retreat leaves |
| 5 | **The hit and run** | the dying-fast alarm above the escape line, and every quiet prompt and tick in a hard-hitting room |
| 6 | The Roll Hide shed on DYING FAST, the ladder on the alarm | only when the cycle refused the alarm (it says why) |

**Bound.** At most `MAX_PULLS` (3) unproductive cycles per room; at most 12 s next door per cycle; the latch exemption lives only while a cycle starts; every start, wait, end and refusal echoes (throttled) and records a decision row (`.claude/projects/decision-log/README.md`).

#### Followers and the boons that shed them (2026-12-01)

> "Denizens can follow us out, but if we have specific boons it will work out well. Roll Hide, Maklak's Promise, etc." — user, 2026-12-01.

`S._hitRunShedBy(noWall)` (009:2355) names the boon whose step out sheds or blocks the followers, or nil. With one, a swarm that followed a retreat (`S._pursued`) no longer refuses the cycle (`S._hitRunRefusal`, 009:968); without one, today's rule stands (v4.7.370: it fights here). The cycle's start row says it: "followers: <boon> sheds them".

| Boon | What the step out does | Followers |
|---|---|---|
| Terror of the Skies (dragon, `mnemTerrorSkies`) | a plain step (`S._shedCmd`) | shed, except the ripple's boss (`S._bossHere`) |
| Roll Hide (`mnemRollHide`) | a tumble when we need to get away, else a walk (`S._outTumbles`, v4.7.814) | shed by the tumble; they can follow the walk |
| Maklak's Promise (`mnemMaklaksPromise`, 2026-12-01) | the swarm's wall mode at ANY count, indoors or out (`S._maklakWallable`, 009:2344): `point <bracersId> <long back>`, then a leap over our own wall; later cycles leap only | impeded by the wall, except a boss (`S._maklakWalls`, 009:2338) |

**What Maklak's Promise is.** The boon's text: "Non-boss denizens can now be impeded by icewalls." (`mnemosyne/010_Boon_Seed.lua:215`; no game line of it is captured in `kb/`, and `kb/classes/abadmin.json` has only Glaciate's "A doom of Maklak's make."). It does nothing by itself: it makes OUR icewall a barrier instead of a pace (above, "Without Maklak's Promise denizens WALK THROUGH icewalls"). The wall is the Bracers of Frost (`swarm.bracersId`, default `bracers417868`), an item: any class that holds them. The Magi also has `CAST ICEWALL <direction>` (`kb/classes/magi.md`, BASE 3.00 s of equilibrium); the code does not use it. Latched like the other boons: `M.BOON_FLAGS` (`mnemosyne/004`:1479) from the BOON CLAIM and the BOONS list rows, cleared at run start and end. Not yet observed in a fight: whether the wall holds with the boon, and whether the bracers' wall rises outdoors.

**Not covered.** Out first (no hit) raises no new wall (the `point` costs a balance in the room), so Maklak sheds nobody then unless a wall already stands, and a followed swarm still refuses. Under Prey the same three boons let the step out go (v4.7.581, `S._hitRunShedBy`). A follower that comes anyway (a boss, a broken wall) is fought in the funnel, as before. A hit-and-run funnel waits `FOLLOW_WINDOW` (2 s) even behind a wall, not `WALL_WINDOW` (8 s): `S._funnelWindow` (009:2144), "time for one sip".

#### In, hit, out: the way back in carries the hit (2026-12-01)

> "Our hit lands first if you queue it like this, go directional;hit;go back out. However we have to monitor the go back out because we might get paralysed, entangled, etc. So we may have to keep trying to go out." — user, 2026-12-01.

`S._hitRunGoIn` (009:1275), called by `S._beginReenter` once the one heal is in (`S._hitRunReady`), sends ONE free-queue entry by the chain alias (v4.7.515):

```
cq all
setalias lvmove stand/<in>/<hit>/stand/<out>
queue addclear free lvmove
```

| Piece | What it is |
|---|---|
| `<in>` | the plain step (the user's "go directional"); `leap` (mountjump mounted) over our own wall on that edge; on a re-send, `S.moveVerb` (a leap). A tumble (ice, both legs out) is never followed in one entry (a move after it cancels it, v4.7.243): then the old way |
| `<hit>` | the class's part of the round that carried the last cycle's hit: `ataxiaBasher_assembleAttack` passes it to `S.decorate(command, sep, classCmd)` (`basher/001`:2463, 009:2063), which keeps it with its target id and the denizen ids here. For the Magi it includes the wield rule (`wield left .../wield right .../staff cast horripilation at <id>`) |
| `<out>` | `S._escapeCmds()`, the pull's own step out (plain; a leap over our wall; Roll Hide's tumble when `S._outTumbles` says so; both legs out, a tumble) |
| `activate bloodshield` | NOT a piece of the alias (v4.7.550): it costs equilibrium (0.71 to 0.78 s OURS), so it held every piece behind it. When the Blood Maiden cloak is full and no shield is up (`ataxiaBasher_bloodshieldReady`) `S._hitRunSendInHit` sends it alone after `cq all` and the `setalias`, before `queue addclear free lvmove`; the `free` entry waits for that equilibrium. Only with balance and equilibrium up (v4.7.815): off balance the game holds the shield and then runs it and the entry in one tick, and each piece of the entry is refused and held (OURS, 2026-12-22 09:50:37 and 10:07:39) |

**Why the order holds.** Mudlet splits `;`, so a `;` chain would queue the first command and send the rest at once (AGENTS.md, "A `;` chain is NOT one queue entry"): the step out would go first. Inside the alias the game runs the pieces in order when the entry fires (balance, equilibrium, not bound). The hit goes on arrival; it takes the balance, so the `stand` and the step out behind it are refused and HELD by the game until balance returns (`kb/mechanics/balance-and-queueing.md`, "An off-balance spender inside an alias is refused and then HELD"). UNVERIFIED in a live fight: that a plain step costs no balance (the user's own order says the hit lands first), and how a held leap behaves after a leap in.

**Nothing wipes it.** The swarm hold (`HOLD_TIMEOUT`, 8 s) from the send, re-armed on arrival, until we land next door (`S._enterFunnel` clears it); escape mode in each room. A held command survives `queue addclear`, not CLEARQUEUE ALL (same kb section).

**Keep trying to get out** is the pull's own machinery, armed on arrival (`S._hitRunArrived`, 009:1330; called from the gmcp room handler, every prompt and every tick, whichever sees the room first):

| Failure | What happens | Bound |
|---|---|---|
| Paralysed, webbed, entangled, transfixed, impaled, bound; stunned; asleep | the move watch waits (`S._moveAble`) and says once per reason "move s held -- bound (paralysis); re-sending the moment we can move" (decision `hold`, skip `move`, `S._checkMoveWatch` 009:1826); 1.0 s after we can move with no room change, `S._tacticalGo(back)`: `cq all`, `stand/leap s` (a tumble on a bad leg, v4.7.513) | `S.MOVE_RESENDS` (2) re-sends per watch; a watch lasts `S.MOVE_WATCH_MAX` (12 s) from its last send |
| "You are too tangled up to do that." (trigger `mnemosyne/107`) | `S.onMoveRefusedBound` parks the step out, `S._resendWhenFree` re-sends it on the first free prompt | `S.BOUND_PENDING` (12 s) |
| Prone | `stand` precedes the step out in the entry and in every re-send | - |
| The move never lands (stupidity ate it, a slip) | the explorer's timeout (`HOLD_TIMEOUT`) -> `S.onMoveFailed` re-sends it | `S.PULL_RETRIES` (2) |
| All of these spent | "pull move lost -- reassessing": the room's assess decides (a new cycle against `MAX_PULLS`, or the ladder at its health) | - |

Why bounded: a move that cannot go after these is not going to go by repeating it; the ladder, the last stand and the panic own the health below the escape line in any case. The paralysis refusal lines (`You are paralysed and unable to do that.`, `You are paralysed and cannot do that.`, 45 each in `kb/raw`) are not wired: which one answers a MOVE is not captured, and the watch does not need them (it reads the affliction).

**The hit's target was gone (v4.7.846, `S.onTargetMissing`, `S.onEntryExits`).** "Nothing can be seen here by that name." (trigger
denizen_attacks_misc_lines/003) clears `hr.hit`, so no re-send carries that hit. When the exits line of a room came before it and another one after it, within
0.3 s of "Running queued free command: LVMOVE", with balance up and the map still next door (not under dementia), we went in and out in one tick: the funnel
decides again at once (row `in and out`), the cycle is given back and is not counted as lost. OURS, 2026-12-23: 9 times a second entry went in for the same
missing target 1.1 to 1.9 s later. A refused step prints no exits line before the hit, so it keeps the re-send.

**No wait next door for a denizen's shield (2026-12-24, tested and not built).** The entry's hit rebounded off a shield that we had seen form 16 times in 13 raw records (OURS). The plan was to wait
until the shield is about 5.1 s old. But a shield that nobody breaks does not run out: 191 of 192 "The magical shield surrounding X fades away." lines came with an attack of X himself, and
the 4.9 to 5.2 s of the plan are our own way out and back plus his first blow. In all 10 arrivals 5.5 to 13.7 s after it formed that show it, the shield still stood (Giacinto, alone, at 7.2 s:
2026-12-24 20:14:37). So a wait costs its seconds and the hit rebounds all the same. What takes the shield is his attack while we are in there, or a round that razes. The Serpent's bite goes through it.

**The hit goes in without what is on its cooldown (v4.7.847, `S._hitRunHit`).** The entry's hit is the TEXT that `S.decorate` kept from the last cycle, so no rotation
asks its cooldowns. `ataxiaBasher_refreshHit` (basher/001) asks them again: the blade's REAP (its stamp and its rage), the free pet orders, each class's owned
battlerage rows and the shared slots. The Avatar's attack is chosen again for each trip (DEVOUR at 15% or less, a ready FRENZY, CLAW). An ability with no fire line of its own counts as used from our arrival inside (`S._hitRunArrived`). A Shikudo Monk's combo is made again for the form that stands now (2026-12-24: the kept one ended with a transition, and each trip after it
carried a combo that the game refuses). What is spent is left out and named in the decision ("; left out: ..."); `hr.hit` stays
whole, so the ability is back when it is ready. It takes out only; it never adds a fresh rage. It is the one place that replays an attack's text: the pull round and
the ordinary round are built by the rotation. OURS, raw records 2026-12-21 to 23 (counted by a script, UNCHECKED): 84 of 483 entries carried an ability that the
game refused. A refused battlerage took no rage and no balance; a refused FRENZY was the round's only attack, and 36 of the 38 entries with it did no damage.

**The entry never took us in** (the explorer's timeout, or `HOLD_TIMEOUT` with no arrival seen): `S._hitRunInLost` (009:1356) refunds the cycle and the funnel decides again, said ("in, hit, out lost"). Twice lost: the old way.

**The old way** (the plain step back in; the assess inside starts the next cycle) when: no hit was recorded (the last cycle left without one); the kept hit's only attack is on its cooldown (v4.7.847); the hit's target was not in the room when we left, or the basher's target changed; no attack of the bar in 30 s (the hits are no longer hard); the step in is a tumble; the door the step out names from next door leads to a room that is not cleared or is lava (if the step in fails, the step out runs from there); the entry cannot be one alias (`/`, `%`, `{`, over 138 characters); the entry was lost twice. Each is a `hold` row, skip `in, hit, out`. The cycle budget is the pull's: each entry counts one against `MAX_PULLS`, and progress seen on arrival (`S._pullProgress`, 009:1174) refunds it.

#### The bloodshield (2026-12-01)

> "Try reflections and stand, but if we are taking too much damage (they attack faster than our reflections) you can also try activate bloodshield (any class it is a talisman we have)." — user, 2026-12-01.

The Blood Maiden cloak (`bmc` on) is **reusable while we kill** (v4.7.815, the maintainer 2026-12-22: "This is an amazing thing we should use more the bloodshield"; `kb/defences/README.md`, "Bloodshield"). The explorer raises it before each step through a new door (since v4.7.831 also after a glance: `M._shieldDefers` waits for the glance's equilibrium, 1 s at most; before, 29 of 30 raises were on the step down), in its holds, in the recovery on the ground, in the wait next door and before the way back in, whenever none is up; on the hit and run's way in it is sent alone just before the entry above, never inside it. It goes with us from room to room and our own attacks do not end it. In a fight the basher's shield round raises it for a boss, 4+ denizens, a big blow, or low health against one or two. Rules and prices: `.claude/projects/basher/05-safety-systems.md`, "Blood Maiden Cloak".

**Risks, not settled by a log.** With Roll Hide the Roll Hide panic still owns the health floor. If the denizens always land their blow before ours on the way back in, cycles make no progress and `MAX_PULLS` ends them. For a Magi alone with one denizen the reflection stand and the kite own the room; their "exposed" wait is stricter than one sip. Dementia room numbers are the map's keys, as in the swarm.

Tests: `src_new/tests/test_hit_and_run_2026_12_01.lua` (50 cases: the real trigger 351 and the real sip trigger, the real basher round and danger level, `S.onVitals`, the real chain alias; every guard broken back). The Maklak flag: `test_mnemosyne.lua`, "Maklak's Promise latches through the boon registry".

### The player's HIT AND RUN and the room rate (2026-12-04)

> "Could be automatic too..." -- the maintainer, 2026-12-04, asking for a HIT AND RUN button.

**Why a room is fought hit and run** is answered by `S._hitRunWhy()` (009:1734), side-effect-free, in this order: the player's press (`S.hitRunForced`, 009:1704), the big hit (`S._hitRunApplies`, unchanged, because the basher's bloodshield reads it alone: `basher/001`:2823), the room rate (`S._roomRateHard`, 009:1672). `S._maybeHitRun` prints its answer ("HIT AND RUN -- this room took 34% of our health in 6 s, ..."), and the next door asks `S._hitRunStill` (009:1750) whether the cycle still holds.

**The press** (`S.hitRunToggle`, 009:1762; the map's HIT AND RUN button; `mnem swarm hitrun now`). This room is fought hit and run at any wade, whatever the hits, also with `mnem swarm hitrun off`. Every other refusal of the cycle still refuses and is said (the escape line, a lock forming, Prey, no way back). Refused and said: swarm tactics off, no room on the map, no denizen here. A second press ends it; so does leaving the room for good (not the cycle's own step out: its swarm room is still the pressed room) and a new ripple (`S._hitRunForceCheck`, 009:1714, on every prompt and `gmcp.Room.Info`). Session state: `ataxiaTemp.mnemHitRunForce = { room, ripple, at }`.

**The room rate** (`S.noteRoomHit`, 009:1628, called by trigger 351 "Health Lost By Type" for every `Health lost:` line with the amount and the damage type). The order of its questions:

1. **The Blazing inferno's tick is not a room hit** (009:1636). "The roaring inferno engulfs you as you fight to find a way out." (trigger 049; `basher/018` `ataxia_hiddenHpInferno` stamps `ataxiaTemp.infernoLineAt`) is followed by its own `Health lost: N (fire).` row (`kb/raw/live/blind_empty_room_surge_2026-12-03.txt` rows 21-22; `kb/raw/live/vampire_death_2026-12-03.txt` rows 23 and 25, with our own echo between). The first fire row (or a row with no type) within 0.5 s of the inferno line (`INFERNO_LINK`) is the inferno's, once per inferno line (`ataxiaTemp.mnemInfernoTaken`). **Why:** the line before that row (the inferno's, or our echo) names nobody, so with exactly one denizen in the room the tick was laid on that denizen (the vampire room had two at row 25, and there the row was already refused). The affix cost us 72,305 health in ripple 44 and follows us next door, so it is no reason to step out.
2. **Whose hit** (`S._roomHitSource`, 009:1591). The hit counts when the attack line before it (`ataxiaBasher_attackLineBefore`, `basher/001`:1871) names a hostile denizen of the room (its key or the last word of it, 4+ letters), or when the room holds exactly one denizen and the line is not a known hazard. A line seen with NO denizen in the room is a hazard (digits masked).
3. **A hazard is learned only after the room has settled.** A hit within 1 s (`HAZARD_SETTLE`, 009:1560) of the room's `gmcp.Room.Info` (stamped on `ataxiaTemp.mnemRoomInfoAt` by the order's room handler, 009:4305) teaches nothing: the denizen list may not be in yet, so "no denizen here" is not known. **Why:** a denizen's blow on the step in was learned as a hazard, and that denizen's hits never counted again.
4. **Hazards are kept per ripple** (`envLines`, 009:1578: `ataxiaTemp.mnemEnvLines = { ripple, lines }`). Until the review they were kept for the session, so a denizen of a later ripple whose attack line matched an old hazard never counted.

Hits are kept 12 s (`ROOM_HITS_KEEP`) in `ataxiaTemp.mnemRoomHits`. When the sum of this room's last 6 s (`HIT_RUN_RATE_WINDOW`) reaches the bar as a share of maximum health, the room is marked in `ataxiaTemp.mnemRateRooms` for 30 s (`S.HIT_RUN_MEMORY`) in this ripple. The bar: `mnem swarm hitrun rate <pct>`, `S._cfg().hitRunRate`, default **30** through `or` (009:1622; a new key, so the `or` is the whole migration); `0` or `hitrun off` turns it off.

**Hidden health says so** (`S._roomRateHard`, 009:1696). Under Bravado the game prints no `Health lost:` line (`kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt`: none in the whole log), so the rate reads nothing. A room with no reading now gives "health is hidden: the game prints no Health lost lines", not "no 6 s in this room took 30%", which called a room soft that could not be measured. A mark made before the health was hidden still holds.

**Under Bravado a clock stands for the hit (v4.7.619).** Reckless, we see no `Health lost:` line and the prompt reads 100%, so the 4000 bar, the dying-fast alarm and the escape line are all blind. In wade 45 of 2026-12-04 (Celepharn) three lives went into one boss fought in place, each dead 14-21 s after it went in. Under Bravado with no hit that big, `S._hitRunApplies` (009) starts the cycle when the explorer's stamp says we fought this room for `BRAVADO_CLOCK` (10 s, a file local: `S` is saved). The stamp is `M.explore.fightingRoom` and `M.explore.fightingAt` (008 `M._exploreTick`). The reason says "Bravado: health unknown, Ns in the room". Next door, `S._hitRunStill` cannot read "the hits are no longer hard", so the fought room stays a cycle ("Bravado: health unknown"). The cycle still ends as any other: the room clear, or `MAX_PULLS` with no progress. Tests: `src_new/tests/test_hit_and_run_2026_12_01.lua`, "hit and run: Bravado, blind, a lone boss".

**The numbers are file locals** (009:1546-1560): `HIT_RUN_RATE_WINDOW` (6), `ROOM_HITS_KEEP` (12), `INFERNO_LINK` (0.5), `HAZARD_SETTLE` (1). They were `S.X = S.X or ...`, and `S` is saved, so the first save froze them on the profile. The line `S.HIT_RUN_RATE_WINDOW, S.ROOM_HITS_KEEP = nil, nil` drops a value an older save carried. Another file reads the window through `S.hitRunRateWindow()` (009:1549). `mnemosyne/003_Commands.lua`:452 still reads `S.HIT_RUN_RATE_WINDOW or 6`; it prints 6, the same number, until the window changes.

**Why 6 s and 30% (OURS, the death windows of `wades/deaths/` in the profile, read 2026-12-04).** Six of the nine death windows have `Health lost:` lines (the three Bravado deaths of 2026-12-04 at ripple 45 have none: hidden health, which neither rule can see). Counting only the denizens' lines:

| Death window | Ripple, max health | First 6 s at or above 30% | What the big-hit rule did |
|---|---|---|---|
| 2026-12-03_140000, firestorm elementals | 17, 12,467 | 13:59:08.87, 39% (at 80% health), 53 s before the death | nothing: no attack reached 4,000 (largest 2,877), and wade 17 is under 30 |
| 2026-12-03_141240, firestorm elementals | 17, 12,467 | 14:11:09, 30%, 2 s after walking back in, 93 s before the death | nothing: largest attack of the last 120 s 2,486. At 35% the rule fires only 3.9 s before the death: the bar is 30 |
| 2026-12-03_194152, a dream horror | 43, 15,053 | 19:40:24.6, 33% | fired 22 s later, at the first 4,000+ attack (19:40:46.6) |
| 2026-12-03_103733, a manifested nightmare | 41, 21,066 | 10:33:48.6, 43% | fired about 4 s later (its only 4,000 attack); the rate fires again at 10:35:47 and 10:37:24, when no attack of the last 120 s reached 4,000 (largest 3,235) |
| 2026-12-03_102117 and _102442, nascent vampires | | | 4,000+ attacks were already there: no change |

So the rate would have changed the two firestorm deaths (no rule at all before) and started the cycle earlier in the dream horror and the nightmare. Caveat: both firestorm deaths ran under a stale Prey (fixed in v4.7.597), which refused every step out; in those logs the cycle would have been refused and said. How often the rate starts a cycle (OURS, the decision logs of December 2026, counted 2026-12-24): 1,227 starts, 1,119 of them at 75% health or more. For the boss alone below ripple 30 see "The ripple's boss, when the room rate is the only reason" above; for one or two others `S._standsIn` decides since v4.7.842. The 30% itself stays.

Tests: `src_new/tests/test_wade_map_escape_2026_12_04.lua` (the firestorm lines of `kb/raw/live/firestorm_elemental_deaths_2026-12-03.txt`, the inferno rows of the empty room and of the vampire death, through the real trigger 351's pattern and the real trigger 049 with a scroll buffer; each part broken back).

### The count rule: hit and run in a crowded room (2026-12-14)

> "implement a system that detects how many denizens are in the room, and tries a hit and run tactic instead of tanking all 4, unless absolutely neccessary" — the maintainer, 2026-12-14, a Serpent in the tower. His room (seen live 2026-12-14): "There are 3 lava wyrms here. A massive centipede is coiled tightly in a corner. An icewall is here, blocking passage to the east."

**The rule.** From wade `swarm.hitRunCountFrom` (20), a room with `swarm.hitRunCount` (3) or more hostile denizens (`M._denizenCount`: our own and listed pets left out, `ataxiaBasher_isOwnDenizen`) is fought hit and run from the first round: no 4000 hit and no room rate needed. `S._hitRunCountHard` (009:2401) is the rule; `S._hitRunWhy` (009:2440) asks it after the press, the big hit and the room rate; next door `S._hitRunStill` (009:2459) reads the count of that room when we last stood in it (`S._hitRun.count`). That count is LIVE (v4.7.669, the Gemini review): every prompt in the cycle's room writes it and the kinds (`S._hitRunNoteRoom`, 009:1642, from `S.onVitals` and the pulling tick), so a room thinned below 3 ends the cycle; next door it stays the last seen. A denizen list that is still the room we left starts nothing (`S._roomListFresh`, 009:1582: the room list stamps its room, `ataxiaTemp.denizensRoom`, `update_stuff/003`; gmcp.Room.Info lands before Char.Items.List). Our own mount is no denizen (by id, `ataxiaBasher_isMount`, in `M._denizenCount` 008:185 and the Items.Add branch of `update_stuff/003`; class pets that `ataxiaBasher_isOwnDenizen` does not list still count). Only in the tower (`ataxiaBasher.inMnemosyne`). `mnem swarm hitrun count <n>|off|from <wade>` (003:476) sets it; `hitrun off` turns it off with the other rules. The defaults (3, 20) are file locals (`S._hitRunCountBar`, `S.hitRunCountFrom`): `S._cfg()` writes no default into the saved settings, only a value the player sets.

**Why hit and run, not the pull.** The pull already starts at 3 denizens at every wade (`swarm.threshold`), but `onTick` asks the hit and run first (009:5711), so from wade 20 a crowded room is a hit-and-run cycle: the same step out and funnel (behind our wall the pull's 8 s `WALL_WINDOW`, not 2 s, when the count is the cycle's only reason: `S._funnelWindow`, 009:3597), then one heal and back in (not 85% and cured, the pull's bar), so less downtime. A pull is refused after one retreat ("we already left one room -- no pull, fighting in place"); the count rule refuses only the FIRST cycle after another retreat (below), and each cycle's re-entry gives the retreat back.

**The numbers (OURS).** Every room visit in `<profile>/decisions/*.log` from 2026-11-29 to 2026-12-14: 101,273 decision rows, 7,016 visits with a denizen in the tower, all classes. A visit is the rows with one `room=`; its count is the largest `den=` in its first 2 s; the wade from `.wades/wades.db` (`ripples.started`); "bad" = health under 30% (`hp=`) or a death within 15 s of the visit. Health lost per second is the sum of the drops of `hp=` between rows over the visit's seconds (net of heals: a lower bound).

| Wades | Denizens at the start | Visits | % health lost per s | Bad |
|---|---|---|---|---|
| 1-19 | 1 / 2 / 3 / 4 / 5+ | 1728 / 1237 / 450 / 125 / 36 | 1.22 / 1.53 / 1.86 / 2.39 / 3.67 | 0.2% / 0.1% / 0.2% / 0% / 0% |
| 20-29 | 1 / 2 / 3 / 4 / 5+ | 925 / 576 / 195 / 43 / 17 | 1.14 / 1.58 / 2.54 / 4.01 / 3.94 | 0.8% / 0.5% / 3.1% / 4.7% / 17.6% |
| 30+ | 1 / 2 / 3 / 4 / 5+ | 917 / 524 / 172 / 57 / 14 | 1.99 / 2.24 / 3.03 / 4.54 / 7.02 | 1.4% / 3.1% / 7.0% / 10.5% / 42.9% |

**CORRECTED 2026-12-22: `den=` counts our own pets, the rule does not.** With a Runewarden's falcon the "1" of the table is an empty room. Wades 30+ to
2026-12-21, Runewarden minus one: 1 denizen 20 of 1,033 bad (1.9%), 2 19 of 359 (5.3%), 3 12 of 139 (8.6%), 4 4 of 36, 5+ 6 of 11. Two is worse than
one there (p = 0.002), three is not clearly worse than two (p = 0.2). Wades 20-29 keep the step at three (0.6 / 0.8 / 3.4%). Whether the rule starts
at two from wade 30 is the maintainer's choice. Since v4.7.809 a decision row has `foes=`, the count of the rule itself.

From wade 20 a third denizen is the step: 4x the bad share of one (3.1% against 0.8%) and twice the damage rate. Below wade 20 no count is dangerous. So 3, from wade 20. Limits: rows after the last ripple in the database get that ripple's number (the newest wade's last ripples read low: the paste's room reads 31, the echo says 33); 116 crowded visits (3+, wade 20+) had no swarm row at all (the swarm or the explorer off, or the room left fast), 9 of them bad.

**The room of the paste (decision log 2026-12-14 10:38:54-10:39:08, room 62057, wade 33 by the hit-and-run echo, OURS).** The swarm did act on its first tick (0.33 s after arrival): a hit of 4253 had started the hit and run, and the pull would have started at 4. What cost the fight: (1) the step out was a leap over our own icewall, refused for balance and then for equilibrium, so we stood 8.3 s among the four (94% to 39%); (2) the cycle went back in after one sip at 87% and lost 64% in 0.73 s (5 denizens by then); (3) the low-health retreat went west, the crowd followed, and we died. v4.7.669 fixes all three (below, "The crowd death: the wall, the way back in, the retreat").

**Unless absolutely necessary.** A crowded room that cannot be fought hit and run says why ONCE a room and ripple, and records it (`S._countTank`, 009:2414: `<n> denizens here, no hit and run: <why>.`, decision `hold`, skip "hit and run"; a later, other reason in that room is recorded only): every refusal of the cycle that is not quiet (lava, a last stand, bound, Prey, a swarm that follows; a QUIET refusal of `S._hitRunRefusal` is another path's to say -- the escape ladder's health, a lock forming, the Magi kite or reflection, a tumble or retreat in flight, a room out of tactics -- and is recorded only, v4.7.669), no way back that we cleared (`_backDir` nil: lava, our wall with a leg out; `_exitRank` not 1; the U-turn), the boon screen (`M._navRefusal`), and the swarm, explorer or basher off (`S.onVitals`' disabled branch). Our own tactic running (the swarm pulling, in the funnel, recovering) is not a refusal and says nothing. **The one-retreat rule** stays for a room whose ONLY reason is the count: with the retreat spent it refuses ("we already left one room -- what is in this one we kill"); the big hit, the room rate and the press keep their exemption (`S._spendExemption`, "hitrun"). Every other guard is unchanged: the bleed hold and the lethal-blow check on the way back in (`S._hitRunReady`; since v4.7.669 also one round of every denizen there, below), hidden health, Bravado, the escape ladder, the last stand. Not covered: an icewall that is not ours in the way back (the plain step meets it; UNVERIFIED whether a refusal follows).

Tests: `src_new/tests/test_hit_and_run_count_2026_12_14.lua` (15, the paste's room verbatim); each rule fails with its code reverted. The review's fixes: `src_new/tests/test_hit_and_run_crowd_2026_12_14.lua` ("Gemini review of the count rule") and `test_send_capture_2026_12_14.lua` (mounts, the list's room).

### The List comes first, and a faster sweep (2026-12-21)

> The maintainer (2026-12-21) wants the sweep faster without a change to his doctrine. Four changes from his wade of that day
> (raw record `%LOCALAPPDATA%/LEVI/wades-raw/Leviticus Dom Profile/2026-12-21_094634_Runewarden.log` and `_part2.log`, not in git;
> decision log `<profile>/decisions/2026-12-21_093636_Runewarden.log`). All figures are OURS.

**1. The denizen list is this room's at once.** On a move the game sends the new room's `Char.Items.List` FIRST and its
`Room.Info` 2 to 3 ms later: 822 of 823 room changes in part 1, 541 of 542 in part 2; the gap at most 0.118 s, 99 of 100 under
0.035 s. The 2026-12-14 code assumed the other order, so `update_stuff/003` stamped the List with the room we were LEAVING,
`S._roomListFresh` refused the new room's list for 2 s ("no denizen list for this room in 2 s": 147 rows in the decision log
between 09:46 and 10:59, 215 that day), the old pull took the room, and the count rule rarely ran. Now a `Room.Info` of
another room, 0.25 s or less after a List with no `Room.Info` between, claims that List (`ataxia_roomListClaim`,
`update_stuff/003`): `ataxiaTemp.denizensRoom` is the new room, `denizensRoomAt` the claim, `denizensRoomClaimed` the room.
It runs on every `Room.Info` (its own handler) and first in each reader (`S._roomListFresh`, `S._roomListProven`, the
nightmare's `listIsThisRoom`, `023 ataxia_deathRoomHold`), because the order of Mudlet's handlers is not ours. `S.onRoomInfo`
and `S._noteRoomArrival` lift a claimed List's time to the arrival, so `S._roomListProven` holds too (a new room number only:
a landing in the same room still needs a List after it). A List that comes after the `Room.Info` (a look) stamps its room as
before; a List older than 0.25 s is not claimed; a revisit with no List is not proven; under dementia nothing is proven.
The cost: a look's List of the old room, then a move whose own List comes AFTER its `Room.Info` within 0.25 s, would count
here until the new List came (none in that wade).

**THE RISK, said: this switches the count rule on.** With the list refused for 2 s the count rule (3 or more from wade 20) rarely
started; now it starts on the arrival's first look, and its cycles return after one heal. So the heal next door counts as done when
the need is already met (`S._hitRunNeedMet`, read by `S._hitRunReady`): two or more in there, their round priced (`S._roomRound`),
no tumble in that costs more than our health, and our health at or above that round plus the escape line. Without it every cycle
would wait the 4.4 s sip clock for a heal that buys nothing. One denizen keeps "time for one sip"; a round we cannot price keeps
the heal; every later gate of `S._hitRunReady` still runs.

**2. The settle and the glance.** An ordinary step of the sweep (not the swarm's tactical move, the swarm idle) whose List the
`Room.Info` claimed settles `FAST_TICK` (0.15 s), not `TICK_DELAY` (0.5 s) (`M._arrivalSettle`, `M._listFreshHere`); an
`Items.Add` while we settle re-arms it. An empty arrival went on after 0.52 to 0.67 s (the median of 309 and 493 such arrivals
in the two parts). The swarm's moves keep 0.5 s (the funnel's and the re-entry's clocks count from this tick and were measured
with it); dementia keeps 0.5 s. **The cost:** a denizen that walks in 0.15 to 0.5 s after an empty arrival is not waited for:
2 of 910 empty arrivals had a NEW one so (a dream horror at 0.28 s, a sleek dirangi at 0.48 s; a pit demon at 0.15 s is a race),
5 more were followers of the room before (they come after us). The glance that waits for balance and equilibrium now goes on the
vitals that bring them back (`M._glanceDeferOnVitals`, a 0.05 s tick, once per wait); the 0.25 s poll is the backstop. The 0.1 s
re-tick after a glance's exits line is unchanged.

**3. The plain funnel window is 1.5 s when we are well** (`S._followShortWhyNot`, `S.FOLLOW_SHORT`). In every decision log of
2026-12-01 to 21, 301 followers were timed in a 2 s window: 279 seen by 1.2 s, 7 between 1.2 and 2 s, 15 later (a refreshed
window); the row is the tick after the follower came. So at or over the return bar (`swarm.returnAt`, 85) the window is 1.5 s (`max(1.2, CHASE_JUDGE_AT)`: the chase record judges the landing at 1.5 s, and a funnel that ended sooner would never write "stayed"),
and 2 s when: behind our wall, Haemophiliac, Dreambound or Dreamcursed, our last life or lives not known, the swarm follows,
health hidden, the kinds in there not known, or a kind there known to chase (`S.chases`). The walled window (8 s, with the early
way back in of v4.7.796) is unchanged. The "need is already met" heal skip next door (`S._hitRunNeedMet`) never applies while we are afflicted (`S._afflicted()`).

**Who stayed at an earlier step out is not waited for again: 0.9 s (2026-12-24, board q38)** (`S.FOLLOW_AGAIN`, `S._noteStayed`, `S._allStayed`).
The hit and run steps out of one room many times, and each time it waited for the same denizens. When a wait of 0.9 s or more ends with nobody,
each id that our record last saw in that room has stayed (`ataxiaTemp.mnemLeftRooms.stayed[room][id]`, for this ripple). When all who stand in
there have, the next wait is 0.9 s, and the early way back in behind our wall looks from 0.9 s on, not from 2 s; its other gates (balance, cured,
health for one round) stay. The whole window comes back for: a new id in there, one that we have seen in another room since, a nightmare that
formed in there, a kill in there that can have called a priest or an assassin (`S._leftSlain`, after a plain pull too), no list of who is in there, an affliction that we still carry, and each reason of the list above. One who stayed behind our wall
(it stood at the landing or at the end of the wait) has shown that only behind a wall. A wait that Roll Hide's shed ended says nothing. The first
step out of a room keeps 1.5 s. The chase record counts the short waits too (`S._chaseJudge(true)`, at 0.9 s): a wait that a follower ends is always
counted, so without them a kind that stays would lose that verdict (found by the review).
Why 0.9 s (OURS, the decision logs of December, one reader, UNCHECKED): 214 of 226 timed followers stood with us within 0.7 s of the landing. Of
819 waits after a step out of the same room that nobody followed, 783 had nobody and 36 a follower; 34 are timed: 24 by 0.9 s, 3 more by 1.5 s, 7
later. What it saves: at most 225 s in the 8 wades of 2026-12-21 to 24 (132 waits at 85% health or more), 41 s of it in the Blademaster wade of
2026-12-24 19:19; the logs do not say whether the same ids stood in there, or whether we were cured. Live check 946.

**Who chases, from CONSIDER (2026-12-21).** The game says of a kind "It will track foes who flee." and "It will block those who attempt to
flee."; trigger 771 learns both, and `S.chases` takes the first where our own record has no verdict and fewer than 3 steps out. Effects:
such a kind keeps the whole funnel window and is killed first (`basher/023`). A blocker is listed (`mnem swarm chases`), and since v4.7.836 its line "<name> stops you from moving that way." on a pull's step out queues the jump at once (`S.onStepBlocked`): before, the jump went 0.7 to 2.4 s after the balance (median 1.2). The lines,
the comparison with what those kinds did (18 of 20 steps out followed, 0 of 89 without the line; OURS, one wade) and the limits:
`kb/mechanics/denizen-chase.md`, "What CONSIDER says of a kind". No more CONSIDERs are sent than before.

**4. The stand rule, in shadow** (`S._standShadow`, nothing done). Where the count rule or the pull takes a room of 3 or 4 at
wades 20 and over, one decision-log row per visit says what a rule "stand and fight them" would say: `would stand` / `would not
stand` with the margin `health - 2.5 x S._roomRound - the escape line` (in health points), or `stand unknown` with every reason:
a blow priced by the biggest hit instead of its own, one of the ripple's first 3 rooms, wade 40 or more, the ripple's boss here,
Bravado, health hidden, our last life or lives not known, a permanent affliction. The logs will show whether it would have been
safe before anybody builds it.
*First reading (2026-12-24; OURS, the decision logs of 2026-12-21 to 23, the 48 rows of 129 that carry a margin; "low" is the lowest health in the 20 s after
the row, a death counts within 30 s).* Below wade 50: margin under -10,000: 11 rooms, 2 deaths, median low 46%; any better margin: 17 rooms, no
death, median lows 61% to 89%. From wade 50 on (20 rooms) no death, and the lows do not follow the margin. So the sum points the right way
below wade 50, on two deaths only. "Would stand" was said 3 times (median low 91%): too few to build standing on it. Read it again after more wades.
**Rooms of 1 and 2 are a second record (2026-12-21), not to be counted with it.** When the room rate or the big hit has started a cycle there
(wades 20 and over; not the player's press), `S._maybeHitRun` writes one row per visit after the step is on its way: `small room: stand` /
`small room: step out` / `small room: unknown`, text `SHADOW 1-2`, the same margin and the target's health. It sends nothing, and a fault in it
is caught (`pcall`). Since v4.7.847 the study's own limits (wade 40 or more, the first 3 rooms, the boss, our last life, a permanent affliction) are notes in a small row
("; with ...") and hide no verdict; "unknown" is left for a blow not known by its own, hidden health, Bravado and lives not known. The row also says what the live rule answered: "the stay rule: ..." (`S._standsIn`). Why: two counts of the same logs (6 s and 20 s slower stepping out against two) disagree, so no tactic was changed.

Tests: `src_new/tests/test_faster_sweep_2026_12_21.lua` (31; the game's order of events through the real `update_stuff/003`,
005, 008 and 009; each change fails with its code reverted). Live check: `docs/live-checks.md`.

### The crowd death: the wall, the way back in, the retreat (v4.7.669, 2026-12-14)

The death of 2026-12-14 (Serpent, wade 33, `<profile>/wades/deaths/2026-12-14_103943.txt`; decision log `2026-12-14_075051_Serpent.log` rows 5513-5545; OURS, seen live 2026-12-14). Room 62057: "There are 3 lava wyrms here. A massive centipede is coiled tightly in a corner."

**1. No new wall when the rounds that it costs would put us under the escape line** (`S._wallCostWhy`, 009:1624; asked by `S._maybeHitRun`, 009:1697, and by the pull in `onTick`, 009:5987). In the death the step out was `stand/point bracers417868 east/leap e`, and a round already sent (row 5513) fired first: bite 10:38:55.087, the cycle's own bite 10:38:57.761, the wall 10:39:00.523 ("Equilibrium used: 2.37s."), the leap 10:39:02.977 -- 8.3 s among four, 94% to 39%. The wyrms bit every 2.0-2.1 s (10:38:56.231, :58.257, :39:00.275, :02.351), so the wall's equilibrium (2.97 s OURS in 17 of 28, `kb/mechanics/walls-and-jumps.md`) is one more round of every denizen before the leap. **Since v4.7.848 the rounds are counted, not fixed at two:** the short swing's 1.7 s and the wall's 2.97 s divided by the ripple's beat (`WALL_STAY`): 2.0 rounds below ripple 25, 2.3 from 25, 3.1 from 50. A room's round is `S._roomRound` (009:1592): each denizen's own biggest attack this ripple (`K.knownBlow`, mnemosyne/018, filed for every class by `S.noteRoomHit`), else the room's biggest attack of 30 s. A NEW wall goes up only when health minus those rounds (the hit's balance and the wall's equilibrium) stays above the escape line; else the plain step through the open door at the hit's balance, said (`no new wall: it costs 2.97 s of equilibrium ...`, decision `no wall`). With no new wall, Maklak's Promise sheds nobody, and a followed swarm refuses the cycle as before (`S._hitRunShedBy(noWall)`). A wall that already stands is still leapt. Not changed: the round already sent before the cycle starts is not counted as the cycle's hit (the 10:38:55.087 bite), so the cycle still waits one more balance for its own.

**With no blow known this ripple the wall goes up without a price: counted, left so (2026-12-24, board q44).** The case: 2026-12-19 12:49:39.6, a Bard, ripple 42, five
denizens on arrival, both legs broken in the wall's equilibrium, a death. The proposal: price the room by our record (`ataxiaMobs.expect`) when no blow is known, and count the
swing's balance (5.4 s). OURS, the first reader's count (a second one, blind: 82 walls, 13.1%, 1, 1; 286 plain steps, 18.6%, 24, 4): the 28 decision logs from 2026-12-14 12:00 on (this rule's start), rooms of two or more that the proposal prices under the
escape line, each denizen taken as the target's kind, health read at the decision rows only:

| Way out | Orders | Lowest health in 30 s: mean loss | Under 35% in 30 s | Followed by a death in 30 s |
|---|---|---|---|---|
| A new wall | 81 | 12.5% | 1 | 1 |
| The plain step | 279 | 18.2% | 24 | 4 |

So the proposal takes away 81 walls for one death, and the plain step, which it would take instead, was no better in such rooms. The record counts every blow as a hit: it said about
60% for those seconds, the rooms took about 9%. Of the 36 icewalls in our 13 raw records it takes away one (2026-12-22 16:22:53, ripple 73, its three blows known, 62% at the lowest). The rooms
are not a random sample (this rule had already sent the hard ones with known blows to the plain step), so the table does not prove that a wall is safer.

**2. Back in only with one round of EVERY denizen there above the escape line** (`S._hitRunReady`, 009:1812). In the death: "one health sip (87%), one blow in there is not lethal: back in" (10:39:05.876), and five denizens took 64% in 0.73 s. Now the room's last seen count and kinds (`S._hitRun.count`, `.kinds`, live in the room) give one round; the need is that round plus the escape line's share of our maximum, capped at our maximum (full health goes in). The health is `ataxiaBasher_safeHp` (the estimate while hidden, held to the same bar). No blow known (Bravado prints no `Health lost:` line; the count rule's first round): the ordinary bar, `returnAt` and cured (`S._mayReturn`), and the cycle goes on. Both rules apply to a room of two or more: with one denizen its round is one blow, and the rules of 2026-12-01 stand (one blow must not kill; Maklak walls at any count). In the death the need was 3 x 2265 + 1315 + 4618 = 12728 against 11566. Not covered: a count that grew next door while we were out is not seen (nothing reads the swarm room from next door; the glance counts denizens since v4.7.785, but only at never-walked doors).

**3. A tumble in is several rounds** (`S._tumbleInWhy`, v4.7.676; death 2026-12-14 15:44). When the way in is a tumble (the verb the entry really sends, `S._hitRunInVerb`: a recorded hit walks in or leaps our wall; on ice or with both legs out the plain move, a tumble), the tumble takes the balance for `S.tumbleBalance()`, and there is no way out until it is back. **Since v4.7.808 that is read from our own tumbles** (`Balance used:` after `You begin to tumble`: trigger 825, `S.onBalanceUsed`, `ataxiaTemp.tumbleBal`), taken again when Acrobat comes or goes. Without Acrobat: the last one, 5.5 s before the first. With Acrobat the price moves from tumble to tumble, so the dearest of the last 3, and `S.HIT_RUN_TUMBLE_BAL` 7.8 s counts until there are 2. OURS: median 5.5 s without (29 tumbles, 3.5 to 6.3 s); with Acrobat 7.8 s on 2026-12-14 (the deaths of 15:38 and 15:44), 5.3 to 6.6 s on 2026-12-21 (18 tumbles). It was always 7.8 s, so a plain tumble was priced far above its cost. So the stay costs one round x ceil(balance / `S.roundSec()`), 4 rounds at 7.8 s (6 from ripple 50, where a round is 1.5 s: v4.7.847), NOT capped at our maximum, and above our health we do not go back in: "the way in is a tumble (7.8 s of balance, 4 rounds with no way out): ...". The price is judged against our MAXIMUM health (Gemini round 3): above it no heal helps, and the refusal is final; above our health now but not our maximum we heal first, to the share of our maximum the price needs. ONE choke point refuses the tumble: `S._tacticalGo`, which every way back into the swarm room passes (the ordinary re-entry, the hit and run's fallback when its entry is refused, its resend, the lock retreat's and the ESCAPE's way back), prices a tumble into `S.swarmRoom` (`S._tumbleInPrice`: the hit and run's kinds and count, else the room's count at the pull, `S.entrySnap`). Above our maximum the room is held for the sweep like a room that panicked us twice (`ataxiaTemp.mnemPanicRooms`, `M._panicHeld`) and the tactic ends (`S._leaveRoomToSweep`); above our health now it heals here (`S._recoverHere`, target the price's share). A refusal first drops a move of ours still armed (`S._stopMoveWatch`, `M._disarmMove`; no queue clear: `cq all` would take queued shields and cures, and nothing tells us reliably that our lvmove still waits) and returns false; above our maximum `S._leaveRoomToSweep` goes idle before `S.reset` (no `cq all`), drops `S._lockReturn` and schedules the explorer's tick, so a refusal from the move watch wakes the sweep too; `S._lockGoBack` (which drops `S._lockReturn`), `S._outGoBack` and `S._beginReenter` then return false, so the sweep goes on at once, or true while the recovery heals. The ordinary re-entry (`S._beginReenter`) folds that share into its recovery bar, so the price is judged after the heal and the cures (a mended leg leaps). A nightmare that forms in the swarm room while we wait next door is added to that count (v4.7.677, "A nightmare forms, or walks in", below).

**3. The low-health retreat takes a cleared room** (root cause in `mnemosyne/005`). The way in was ONE alias, `setalias lvmove stand/leap w/<the hit>/stand/leap e`; the send capture took the setalias line's LAST word, so the leap west (10:39:06.019) was recorded as a move east, with phantom edges. "Back the way we came" became west, an unexplored room: "LOW HP (23%) -- retreating to recover -> w." (10:39:06.695), and all five followed. Now: (a) a `setalias` names its first move piece, a `point` is no move (`MAP._captureSend`, 005:787); (b) an arrival whose captured direction the room we left has no exit for is decided by the exit lookups instead (005:457); (c) a door the escape chose (the way back or the last resort) that leads to a room we did not clear gives way to a cleared room next door (`S._clearedDoor`, 009:4671, in `S._beginEscape`, 009:4792): rank 1, never lava, the way we came first, then sorted; our own wall is no bar while we can leap it, with a leg out it is. It makes no route where none was (the shield-in-place fallback stands), and the one-ground-retreat rule, Prey and the U-turn rule still decide after it.

**The Gemini review of v4.7.669 (2026-12-14).** (a) When the hit and run's 12 s wait next door ends, the room's round still holds: `S._hitRunReady` keeps its need for the room (`ataxiaTemp.mnemRoundNeed`, this ripple), and `S._beginReenter` recovers to it (through the hidden-health bar, as every recovery) instead of the ordinary 85% re-entry. (b) A round counts only this ripple's blows (`K.knownBlow`'s ripple), and in the room only this room's biggest attack (`S._roomRound(..., anyRoom)`); next door the biggest of any room. (c) `S._wallCostWhy` keeps the wall with Maklak's Promise under Prey or a following swarm (the wall is what sheds them) and for two or more greater elementals. (d) `S._clearedDoor` takes no walled door (our wall on either side, `legEscapeWalled`) when the move over it is no leap: a leg out, ice, LEAP off, Roll Hide under Prey; and under Prey `S._beginEscape` keeps the door it chose (its wall needs the checked way back). (e) `MAP.onRoom` does not take a rejected direction back from the captured send; the rejection is skipped under dementia; a raw `point` is no move. (f) `S._roomListFresh` blocks at most 2 s in one room (then the list we have, said once), and under dementia does not read the stamp.

Tests: `src_new/tests/test_hit_and_run_crowd_2026_12_14.lua` (28) and `test_send_capture_2026_12_14.lua` (9); each fix and each review fix fails with its code reverted (25 reverts). Live check 110.

### A nightmare forms, or walks in (v4.7.677, 2026-12-14)

> "build the nightmare forms trigger" -- the maintainer, 2026-12-14, after the death of 15:44 (ripple 40, Dreambound).

Trigger `mnemosyne/143` (Nightmare Forms) reads two lines and calls `S.onSpawnFormed(how)` (`mnemosyne/009`), explorer
on or off: `^A twisted nightmare forms in the wake of fresh death` ("formed") and `^Pale vapour spills across the
ground as a manifested nightmare drifts silently into view` ("appeared": it may also print when one forms in our
room, so it is always here). Nothing is sent: the handler changes session
state and the decision log only, so it starts no panic or escape; the ladders decide on health as always.

**The form line comes to the killer, wherever he stands.** In the death of 15:44 our damage over time killed the razer
in 70035 after the hit and run had tumbled us to 69942, and the line reached us in 69942; the nightmare was in 70035
(`kb/mechanics/mnemosyne-affixes.md`, "The spawn line"). So `S._spawnPlace` places it by the VICTIM (the Opus review
of the first version, which guessed from our room list: a follower here put a kill next door here, and the last
follower killed here was put next door). The slain line comes 3 ms before the form line (04.470, 04.473):
`S.onSlain(id, name, away)` stamps `ataxiaTemp.mnemLastSlain = { id, at, here, cur, key, leftRoom }`. Two triggers call
it: 340 (Slain) on `..., retrieving the corpse.` (a kill here) with the dead one's own id (`ataxia_corpseId`, update_stuff/003: the
game's room remove of its corpse comes 0 to 7 ms before the line; with none, the basher's target), and `mnemosyne/144` (Slain
Away) with the basher's target on the short `You have slain <name>.`, a kill in another room (the 15:44 line; `away`: never "here"; and when
that target is in our live list or our room's saved ids it is one of this room, alive or killed here before, since the
basher's `target` outlives a kill: not the one that died, nothing is stamped, the guess decides). `key` is the victim's kind, `leftRoom` the
room whose left-alive mark the kill touched (`S.onSlain`'s own loop). `here` is our room when the id was in our
room's list at the kill or in our room's ids recorded on the last prompt (`S._noteRoomIds` in `S.onVitals`,
`ataxiaTemp.mnemRoomIds`: Char.Items.Remove can come before the slain line). A kill less than `SPAWN_VICTIM_WINDOW`
(1 s) before the form line places the spawn: here, when the victim was here; the hit and run's room, when it was in
`hr.seen` or was `hr.hitTarget`; the swarm room, when it was the target there at the last pull (`S.entrySnap`); the
room an escape left it in (`leftRoom`: after a panic tumble, a recovery, an idle state or the Magi kite there is no hit
and run and no swarm room); while we hover, the room below us, but not for a kill that the line puts in another room (trigger 144; register case A-009). Only without such a kill the room is guessed (Gemini
review: while we hover, here, since the list is the sky's): a manifested nightmare in THIS room's list (the List's room stamp,
`ataxiaTemp.denizensRoom`, must be the current room) = here; else, with the hit and run waiting next door and no denizen
here, its room; else, with the swarm not idle and no denizen here, the swarm room; else here when we fight here; else not
known (a `note` row). Every reason says which rule placed it (`victim: ...` or `guess: ...`). The walk-in line is always
here. The stamp: `ataxiaTemp.mnemSpawnFormed = { at, room, cur, how, why, ripple }`.
A kill in another room gives our target's id, not the dead one's (30 of 32 such lines in 13 raw records named our target's kind, OURS). The short line comes also for one
on the ground below us while we fly. Finding the dead one by his kind for the records of the escapes was built, taken out and measured: it does not pay
(docs/reviews/rca-wall-note-2026-12-24.md, rows 37 and 41 to 47). **The hit and run does hear of it (T142, `S._hitRunSlain`):** our target, whom we saw in the room of the cycle
and who is of the line's kind, is no aim of the next way in (`hr.gone`), and `hr.count` and `hr.kinds` go down by one. So the round in there is priced without him, and a room that he
leaves empty ends the cycle at once (`S._hitRunEmptied`). A nightmare of that kill is one more then, not one in the victim's place. **With an affix whose kill calls a priest, an
assassin or a Stormshaper (`M.killCallsUncounted`, 017) the count stays,** for no line of ours counts that one in, and he forms where the victim stood (the priest, OURS, 2026-12-22
16:22:59.859): the dead one is no aim, but the room is not called empty. **One who followed us and died beside us** is no aim either (`S._hitRunDeadHere`, the review of
4.7.858): the basher's `target` still named him. There `hr.count` stays, for `S._funnelAllDead` counts that death. Before, a way in went out with a blow at the dead
one after 17 of 31 such kills, 114 s in 15.2 h of raw records of 2026-12-21 to -24 (OURS; the list: %LOCALAPPDATA%/LEVI/analysis/2026-12-24-awaykill/trips2.txt).
**An entry that was queued before the kill and is then lost: counted, not built** (board q42, T148). Its re-send is aimed anew (`S._hitRunAim`), so it goes in as a plain step only when
we saw no other one in there. In the 13 raw records of 2026-12-21 to -24 (OURS, one reader, UNCHECKED) 551 entries with a hit went out; in 1 of them a denizen died after the order and
before the entry ran, that entry was lost (2026-12-23 16:32:13), and another one stood in there: no plain step for this reason at all. **What does lose an entry:** 39 ways in were
sent again at least once, 91 s from the first order to the room, about 71 s more than ways in that go at once (median 0.5 s): 25 because the hit's target was gone and we were in and out in one tick
(53 s; the rules of v4.7.846, 849 and 858 answer it, 2 of the 25 on 2026-12-24), 3 in and out in one tick with no such line (5 s), 5 by the hands of the grave (16 s), 4 a slow walk that we
took for lost (11 s, answered in v4.7.854), 1 by ruined tendons (5 s), 1 that waited for equilibrium (2 s). Scripts: %LOCALAPPDATA%/LEVI/analysis/2026-12-24-lostentry/ (raw.py, why.py).

| Where | What changes |
|---|---|
| The room the hit and run prices (`hr.room`), we next door | a `manifested nightmare` in `hr.kinds`, so `S._hitRunReady` and `S._tumbleInWhy` price its blow in the way back in (decision `count`). Placed by its victim, it takes the place of one of the victim's kind (else the first that is no nightmare): `hr.count` and the pull's count (`S.entrySnap[room].n`) stay. With no victim known, one more in both (the safe direction; `S._tumbleInPrice` reads the pull's count once the hit and run has ended). In that room itself the live list counts it (`S._hitRunNoteRoom`) |
| A room an escape left alive (`S._leftAlive`) | the kill may have cleared its mark (`S.onSlain`); only a mark whose escape landed (`leftLanded`); it stands again (`leftId = "spawn"`, or one more in a known `leftCount`; an unknown count stays unknown) |
| Our waiting room, not the swarm room: RECOVERING | nothing changes: a `note` row; the recovery's company check fights it when its list shows it ("company arrived mid-recovery") |
| Our waiting room: REENTER (the way back in queued) | a tumble under way (`S.moveLocked`) cannot be called back: a `note`. Else the queued entry runs `stand` alone (`ataxia_setChainAlias("lvmove", {"stand"})`; no queue clear, as the refusal in `S._tacticalGo`), the move watch and arm are dropped, escape mode ends, and the state is the funnel again, as below |
| Our waiting room: the funnel | the hit and run's one-heal way back ends (`S._hitRun = nil`); the funnel fights it from its list, the basher's spawn first targets it (`mnemosyne/017` `M.spawnHere`); decision `fight here`: "a nightmare formed (or appeared) here: the wait next door is over; fighting it here". While the list does not show it yet, `S._beginReenter` holds for `SPAWN_LIST_WAIT` (3 s; `S._spawnHoldsReentry`), then the ordinary gate (85% and cured, the room's round) decides |

The hold's stamp counts in its own ripple only (`sf.ripple`).
Tests: `src_new/tests/test_nightmare_forms.lua` (28; 22 reverts each fail their cases) and the replay of 15:44
(`src_new/tests/replay/scenarios/2026-12-14_154419.lua`: a pin puts the live second cycle in place for the line, the
slain razer's real line goes through trigger 144; the property, placed by its victim with the count kept at 2, fails with the handler or the victim rule
reverted). Live check 119.

### The escape timing: five deaths whose escape came too late (2026-12-14)

From the open death analyses (live checks 125 to 129). Tests: `test_escape_timing_2026_12_14.lua`, each on its log's own
times and health.

**1. DYING FAST counts down to the transfix, not to 0** (`009` `S.transfixAlarm`, read by `basher/001`
`ataxiaBasher_isDamageRateExtreme`; death 2026-12-11_143519). While we hold Echo of Nemuritoaure, 35% of our maximum is where we
stop acting, and a tumble keeps us in the room for 4 s.

| | 14:35:06.376 | 14:35:10.509 (live) |
|---|---|---|
| Health, rate | 13390 of 18320, about 2150 a second | 16106 |
| Time to 0 (plain alarm, 6 s) | 6.2 s: silent | fired |
| Time to 35% (the new test, 4 s) | 3.2 s: fires | |
| The tumble | would start at the balance of 07.643 and land near 11.7 | started 12.011, transfixed 15.524 (29%), landed 16.070 |

- The 55% escape line of v4.7.662 alone would not have saved us: we were at 66% when the tumble started.
- **The horizon is the tumble, not `dangerTTL`.** On the 43 death logs a 6 s horizon gave 53 alarms of 144 in fights where
  nothing followed; 4 s gave 22 of 121, and all 3 in the one ripple where we held the boon were right (health went on to 18%, 33%, 8%).
- **The damage must go on** (`ataxiaBasher_damageShape`, `basher/001`): samples that span 3 s or more, at least two attacks more than
  1 s apart, none with more than two thirds of the total, and a hit in the last 1.5 s. The rate divides by the time since the oldest
  sample, so one burst of 5900 and then nothing read as a rate 3 s later and fired at 75%. Measured again in the live order of events
  (GMCP before text): 19 unneeded alarms of 117 before this guard, 20 of 120 with it, so such bursts did not occur in the logs; the
  guard is for the two cases the reviews built. A 60% share would have delayed the alarm of this death from 06.376 to 08.962 (the
  kill's bleed was 66% of the window).
- **It asks first whether a tumble may go now** (`S._tumbleOut`: every gate of the panic for the Roll Hide shed; for ice, or a leg out when we cannot walk on it, a
  door that no rule refuses). When we cannot leave it is silent, so it does not stamp `S._dyingFastAt`, which holds the class
  cure and the DIAGNOSE for 8 s.
- It is silent too with Acrobat (the tumble lands at once), when the way out is a leap, and under 35% (the plain rules decide). Not
  covered: what waits in the room we land in.

**2. A stun does not cancel a tumble: no change** (death 2026-12-11_144044). The analysis asked for a re-send as soon as the stun
that cancelled the tumble ends. There was no stun: the prompt's `stu` is stupidity. Tumbles land on time through a stun, a
knockdown, paralysis, an impale, a transfixion and stupidity (`kb/afflictions/limb-damage.md`), so a re-send on any of
them would cancel a running tumble and pay a second balance. The cause of that one loss is not known. `S.TUMBLE_CONFIRM` stays at
5 s: at 4.5 s the re-send would have met the transfix in the same moment (40.97), and its tumble would have landed after the death (44.67).

**3. The leap goes out on the prompt that shows the mended leg** (`S._legMendCheck`; death 2026-12-10_133835). The re-pick of
v4.7.635 ran on the watch's 0.25 s tick:

| Time | What |
|---|---|
| 13:38:20.925 | the escape is queued as `tumble e` (right leg broken) |
| 20.951 | the prompt shows the leg mended: **the re-pick now runs here**, 241 ms before the balance |
| 21.091 | "Added LVMOVE to your free queue": the second moment |
| 21.176 | the old re-pick, 16 ms before the balance: too late for the way to the game |
| 21.198 | the old tumble ran: 7.4 s of balance (Acrobat), about 16,800 damage in it |

- **The order is not known before the send.** GMCP comes before the text: when the balance, the old tumble and the mend are one packet, we
  see "no balance, no leg out" and queue a leap behind a running tumble, and it would leap us out of the room we land in. So the
  re-send leaves a mark, and "You begin to tumble" or "Running queued ... LVMOVE" within 1.5 s sends `clearqueue free`
  (`S._unqueueMend`). That a clear does not stop a running tumble is INFERRED (HELP 4.6.1, AB Tumbling); live check 127.
- **"Able" is not "ran".** Only the "Running queued" line or a tumble begun stops the check. On the prompt of the balance the basher's
  swing goes out before our escape and takes the balance for 2.3 s, so a tumble queued while "able" still waits, and a mend
  during the swing must still make it a leap.
- **The mend ends the memory of a refused leap** (`swarmLegRefusedAt`, 10 s): the GMCP removal of `broken...leg` or `crippled...leg`
  (`S.onLegAffRemoved`), or either line, "Your right leg feels stronger and healthier." and "The bones in your right leg mend."
  (trigger 345). Not the removal of `damaged...leg`: GMCP removes it and then adds `broken...leg`.

**A denizen that summons us back is not left again** (`S.onSummoned`, trigger `mnemosyne/145`, `S._summonerHere`, read by
`S._pursued`). "You've been summoned by the power of a manifested nightmare." came 0.8 s after the tumble and 0.5 s after the next leap.
The kind is kept for the ripple; while one of it stands here, the ladder, the pull, the hit and run and the Magi kite read "the
swarm follows every retreat". The first retreat is free. Roll Hide and Terror of the Skies are exempt; Maklak's Promise is not (its wall
stops followers, not a summon), so the hit and run asks `S._summonerHere` by itself, next door with the kinds of the room it
goes back into. The record ends with the ripple (`M.onRippleReset`) and with the run (`M.clearBoonFlags`, at its start and end). The evidence is in
`kb/mechanics/mnemosyne-affixes.md`, "The manifested nightmare".

**4. Bound and dying fast: the queued wall pull goes out without its wall** (`S._dropPullWall`, the bound branch of `S.onVitals`;
death 2026-12-11_095124). The server runs the queued move on the cure itself, before our free prompt is answered. The queue held
"point the bracers nw, leap nw", so the cure of 11.609 fired the icewall (2.67 s of equilibrium) and the leap left at 14.422;
7,731 damage came in between, and the shades walked through the wall. Now the emergency prompt queues `stand/leap <back>` in its
place, forgets the wall that was never raised (`S.wallRaised`), and owns the escape (`S._escapeStartedAt`), so the free prompt sends no second leap.

- The wall stays when the pull has run ("Running queued ... LVMOVE"), when it stood already (the entry is the leap alone), with Maklak's Promise, and in every pull with no emergency.
- **The wall can have risen in the packet that bound us** (GMCP before text). Then the icewall's own line (trigger 281,
  `S.onIcewall`) puts `S.wallRaised` back. Our `cq all` took the leap that the game held; the leap we queued instead waits for the
  same equilibrium. A queued leap, mountjump or tumble stays: each crosses the wall (the tumble: v4.7.679, `S._icyHere`), and a tumble is
  there because a leg is hurt, where a leap is refused. A Bard's backflip is sent again as a leap.
- On ice there is no wall to drop: the step out is a tumble (`S._escapeCmds`, v4.7.679). A door the room does not list is not taken
  (`S._doorListed`), and nothing is marked as fled.
- The wall's price (`S._wallCostWhy`, v4.7.669) can refuse the same wall at the start of the pull. This rule is for a fight that
  turns after the pull was queued.

**5. A lethal hit does not open the way back into a room that kills us too** (`S._fledDeadly`; death 2026-12-11_101622). At 2717
health, after a vine of 4124, the lethal hit lifted the U-turn rule (v4.7.514) and we leapt back to two elementals whose biggest
attack was 2337, with a Blazing tick of 712: 3049. They did 4058 of the last 6676 damage.

- **The live flow was already prevented** by the mark of v4.7.676 (`S._leftAlive`): played again, the escape takes `nw`. Two gaps were left:
  the fled room is the only door, and the mark is gone (its target slain, or a new explorer start).
- The fled room is deadly when its biggest attack of the last 30 s (`ataxiaBasher_biggestHitIn`, `basher/001`), plus one fire tick
  in a Blazing ripple (the largest of this ripple, else 5% of our maximum), is at least our health. Then `S._backDir` and
  `S._exitRank` (rank 4) put any other door first, and `S._escapeLastResort` finds it with no damage-rate alarm too.
- **With no other door we stay only for a last stand that can hold** (`S._fledRefuses`, `ataxiaBasher_lastStandCannot`, `basher/001`). With a
  shield breaker or a shield-passing denizen here, hits that passed our shield, Bravado, Rimewrought or Reckless Rage, the stand off
  or cooling down, or prone on a bad leg, both rooms are compared and we go where the biggest attack is smaller. Without this the
  danger level answered "attack" and no move at 2717 health, with 9000 here and 2800 there.
- Under dementia the map's key is no room number, so `S._fled` keeps the game's number too (`num`); the hits are recorded by it.
- A fled room that leaves us standing stays open to a lethal hit, as v4.7.514 has it. No record of a hit in there counts as not deadly.

### Healed before the tumble went: the panic is taken back (2026-12-15)

Three times in one ripple 36 (Runewarden, one lesser water elemental in the room; deaths 2026-12-15_100638 and _100759, and the
fight of 10:12) the wave queued the DYING FAST tumble off balance, a sip healed us before the balance came, and the tumble ran
all the same: 6.2 s without balance (OURS, Acrobat) in the next room, with one or two elementals in it.

| | queued | healed | the tumble ran | then |
|---|---|---|---|---|
| 1 | 10:06:29.94, 72% | 31.18, 95% | 31.46 | two elementals at 31.94, 11,565 damage in two beats (34.17, 36.18), dead at 37.9 |
| 2 | 10:07:41.58, 63% | 41.83, 93% | 43.14 | the other elemental was there: 7,987 in 2 s, dead at 59.3 |
| 3 | 10:12:30.43, 72% | 31.49, 97% | 32.32 | the same: 13,089 to 5,930 in 1.7 s |

`S._panicTakeBack` (009, asked by `S.onVitals` on every prompt, the explorer on or off) sends `clearqueue free` and undoes the panic
(`S._undoPanic`: the recovery, both holds, the retreat's record, the armed return, the room's panic count, the panic's 10 s
clock). It stamps `S._leftAt`, so the memory of the old hits does not queue the tumble again; the next real alarm does, at once.

- **It narrows "dying fast outlives one heal"** (above; five denizens there), so every gate must hold: the rate alarm queued
  the tumble (never the panic floor, never a tumble on an exemption); exactly ONE denizen; our real health is known, fit (85%, cured)
  and the alarm is silent; its biggest attack (the larger of this room's record and the kind's own, `K.knownBlow`) leaves us standing
  TWICE with our bleeding and one fire tick (`S._infernoTick`) on top; no lock forming, no lava, no Echo of Nemuritoaure.
- **The player's own moves stay.** ESCAPE pressed while the tumble waits ends the take-back ("already on its way, and it stays"). So does any
  later command into the `free` queue (`S._freeQueueSent`, read from what is sent: a click on the map, a jump sent again for a mount,
  the player's aliases), because `clearqueue free` would delete it. A DIAGNOSE does not: the clear is noted there.
- **Why 85% and not 95%:** the second time we were at 93%.
- **Why not `S._roomListProven`:** in this recording the room's Char.Items.List came 2 ms BEFORE its Room.Info, so the stamp named the old
  room and the strict test refused for the whole fight ("no denizen list for this room in 2 s"). 1.5 s in the room is asked instead.
  (Since 2026-12-21 the Room.Info claims that List, "The List comes first" below, so the strict test would hold here now; the 1.5 s stays.)
- **The race.** In the first death the clear has 0.28 s; the game answers us in 0.06 s (median of 3,721 in that record; 0.17 s at 95%, 0.44 s at most). When it comes too late the game says
  "You begin to tumble", and `S.onTumbleStart` (`S._takeBackLate`, 1.5 s) takes the recovery, the holds and the record up again, and sends `cq all`:
  the attack round queued after the take-back would run where we land. That a clear does not stop a running tumble is inferred (live check 127).
- **The older deaths.** Played over the 48 timed panics of our logs it acts in 7, all with one denizen. In the six older replays it
  acts once (2026-12-14_153804 at 15:35:53.885), and the next blow queues the same tumble again 0.75 s later, 2.3 s before its balance: no change.
- **Not proven:** that we win the fight we stay in. The elemental was at 29%, about 7 s at our rate of the 18 s before, and its blows took
  about 920 health a second, most of it healed. The second elemental was roaming toward us and could have come there too.

**Looked at and left out** (an outside review proposed the first):

1. *No rate tumble into an unseen room out of a fight with one denizen.* It would have acted at 29.94, but not the second and the third time (the
   room was seen by then). Of the 154 panics like it (the rate alarm, one denizen) in our decision logs three were dead 20 s later: the two of this day, and 2026-12-14_145525 (the door into a room left alive, fixed in v4.7.676); and the refusal has to go into
   the ladder's last resort too (`S._escapeLastResort`), where v4.7.314 put the door for a reason. What would change it: a death where no heal came.
2. *A decision at the arrival* and *no cooldown on a lethal blow.* Neither could act: the tumble's balance was gone until 37.70, a shield and a
   move both need it, and the next tumble was in the queue from 34.63. The recovery's silence (31.94 to 34.45) cost nothing here.
3. *The last stand instead of the last tumble.* At 37.71 the queue ran a tumble into an unseen room at 1,929 health, and the third elemental there
   killed us. A shield would have gone at the same moment: 80 s later one took two attacks of the same kind without breaking. One sample,
   one denizen, and no wave came while it stood, so it stays open.

**The hit and run's step out is NOT covered**, and the same rule is not safe there as it is. The step rides in one queue entry with the hit,
so a clear takes the attack too; and it leaves because the room hits hard, not because health is low: of 37 "hit once and step out" starts against one
denizen with a text, 24 began at 85% or more, and 10 of the other 13 were healed to 85% before we left. "Healed" says nothing there. Only
"out first, no hit (DYING FAST)" is the same kind of move: 20 starts in all decision logs, 7 with a text, none healed before it left. Not built.

Tests: `src_new/tests/test_panic_take_back_2026_12_15.lua`, the replays `2026-12-15_100638.lua` and `2026-12-15_100759.lua`. Live checks 170 to 173.
Roll Hide and who comes after a shed: `kb/mechanics/mnemosyne-affixes.md`, "Roll Hide".

### The SAFE room and the player's ESCAPE (2026-12-04)

> "SO I press the button, it stops attacking and focuses on running to the safe room and healing up." -- the maintainer, 2026-12-04 ("fly, tumble, leap, icewall leap").

**The SAFE room** is `S.safeRoom()` (009:4007), the one source for the map's SAFE box (006) and for the ESCAPE button. It returns `{ room, dir, why }` or nil and why:

1. a pull, hit and run or escape running from this room: the room it steps back into (`S.funnelRoom` through `S.backShort`), visited and not lava;
2. else the validated way back (`S._backDir`, the door the escape ladder, the pull and the hit and run take) when it leads into a cleared room (`S._exitRank` 1: visited, not the room we just fled, not the swarm room, never lava);
3. else the panic's ranked scan (`S._panicDir`, the Roll Hide tumble's and the lock retreat's door) when it is a cleared room.

Else none ("no cleared room next to this one"), and the map marks nothing SAFE.

**The ESCAPE order** (`S.playerOut`, 009:4158; the map's ESCAPE button; `mnem out`):

1. **Attacks stop.** When the escape goes, `S._beginEscape` arms escape mode (it holds the basher's round, `basher/001`:201), and the ladder's move goes after `cq all` (our queued attack; curing is server-side and in neither queue). The press itself does NOT arm escape mode (review of 2026-12-04, 009:4187). It used to, before it knew it could leave, and that hold sits above the danger level. So a wait (bound, a stand's shield) also held the danger level's flee and shield and the last stand's re-send for 10 s, broke "BOUND IS NOT AN ESCAPE" (`S._beginEscape`), and stamped `S._leftAt`, the dying-fast memory's "an escape started", for an escape that never started.
2. **Out by the ladder's own move to the SAFE door.** `S._outLeave` (009:4096) sets the file local `outLeaving = { dir, room }` for one call of `S._beginEscape`, which takes that door through `S._escapeDoor` (009:4033, call site 009:3811) instead of `_backDir`. The move is the ladder's: a leap, a tumble on ice or a bad leg, a mountjump, and under Prey with Maklak's Promise the wall and the leap. Outdoors with flight it is the ladder's hover (heal in the air to `returnAt`, then the order ends). Already flying: the hover takes over. A retreat already queued (`S._retreatInFlight`) counts as leaving.
3. **The order waits, and holds the attacks only.** It waits while we are bound, while a last stand's shield is queued, while a ride home or a Seclusion fling is in flight (`S.rideInFlight()`: its last send is less than `S.SECLUSION_WAIT` old, or `S.rideWaits()` while it waits for our balance: it takes us home and heals) and while the phial tree and its shield are queued (`ataxiaTemp.phialHold`, the lock answer). The last two were added in the review, because our escape's `cq all` deleted them. Since 2026-12-21 it also waits while our own icewall shuts the only safe door and the game refuses the leap (hamstrung). The wait lasts up to 10 s (`OUT_WAIT`), and the order leaves the moment it can (`S._outTick`, 009:4263, on every prompt and room change), or ends and says so. While it waits, `ataxia_playerOutWaits()` (009:4076, side-effect-free) gives the reason ("bound (webbed) (0 of 10 s)"). Two places read it:
   - the basher's round, which holds BELOW the danger level (`basher/001`:291), so the flee, the shield and the last stand's re-send still go;
   - `ataxia_escapeOwnsEq` (009:3228), as kind `player`, so the optional equilibrium spenders wait too. `activeOnly` callers do not count it.
4. **The one-retreat rule does not limit it.** `S._spentExemption` returns `player` while `outLeaving` is set (009:750), and `S._spendExemption` records "ESCAPE -- the player pressed ESCAPE; leaving although we already left one room (a press is the player's order, not an automatic retreat)" (decision `retreat anyway`). Pursued, Prey without the wall, a queued stand shield and the U-turn rule still refuse, and say why. `outLeaving` is a FILE LOCAL (009:743) and lives for one call: everything between its set and its clear runs in one `pcall` (009:4129), and it is cleared on every path, in `S._outCancel` and in `S.outForget`. It used to be `S._outLeaving`, on the saved `S`: a call that died between the set and the clear left it set, which exempted every later escape and gave it the door of an old room. `S._outLeaving = nil` (009:4004) drops a value an older save carried.
5. **Heal next door to 85% and cured** (`returnAt`, the lock retreat's bar). The landing goes into the recovery even when we land fit (the landing branch, 009:4733), and the quiet-room assess holds for the order (`S._outHold`, 009:4251, call site 009:4835).
6. **Back in** (`S._outGoBack`, 009:4220, called where the recovery ends, 009:4412 and 009:4625): through `S._doorTo(from)` as the lock retreat's way back (state `reenter`, the retreat given back). Refused and said: not healed, no known door, the way back is lava, the move lost twice. Arriving back ends the order ("back in the room we left -- fighting on").

**No move: heal here.** With no denizen in the room the press heals here (no move), and in the funnel room next to the fight it then goes back in. The funnel room heals in place ONLY while no denizen is here (009:4174, review of 2026-12-04). Followers in it are a fight, and "heal here" stood still among them. With denizens here the press leaves, as anywhere.

**Refusals and the end of an order.** Refused and said: swarm tactics off, no room on the map, standing in lava (the lava escape owns the move), already healing. A **second press cancels** (`S._outCancel`, 009:4209): the order ends, the tactic is reset, the basher fights where we stand. An order lives at most 180 s (`OUT_MAX`) and ends on a new ripple. Two more ends came with the review (`S.outForget`, 009:4061), each with a `hold` row "ESCAPE order ends: <why>":
- **A swarm reset** that is not the order's own (`S.reset`, 009:5494). In 009 these are a new ripple, the basher off, the panic tumble, Seclusion, the low-HP escape, a disengage, lost mid-pull or mid-reenter. In other files: the boon screen and the explorer's stop (`mnemosyne/008`:2608 and 2525), lava (008:970) and the Magi kite (`mnemosyne/018`:387). Each of these is a new owner of the move, so the order's plan (this door, heal there, back in) no longer holds. Before the review the order lived on behind them, up to its 180 s. The order's own reset in `S._outLeave` sets `outOwnReset` and keeps it. `S._beginEscape` resets nothing, so the order's own escape keeps it too.
- **A death** (`ataxiaBasher_onDeath`, `genrunning/001`:167). Before this, an order lived its 180 s past a death and walked a rebirth back toward a dead fight.

`OUT_WAIT` and `OUT_MAX` are file locals (009:4001); they were `S.X = S.X or ...` on the saved `S`. Session state: `ataxiaTemp.mnemOut = { from, at, ripple, stage = leaving|out|back, waitWhy }`; the handler ids are on `ataxiaTemp` too (`S` is saved). Every step is a decision row `player escape` (or `hold` for an end or a refusal).

UNVERIFIED in the live game: the button press itself (Geyser), a press while a pull's move is in flight, the hover path of the order.

### Boiling lava - the only unconditional "leave now" (v4.7.254, hardened v4.7.256)

**Changed 2026-12-14:** the sweep may now CROSS one known lava room ("The lava crossing" below). Once in a lava room
we leave at once, as this section says; a stay to fight there was built and deferred ("DEFERRED: the lava budget").

```
Molten lava bubbles and churns. ...
You splash into boiling lava!
Health lost: 5890 (unblockable).
You continue to struggle in the boiling grasp of the lava as it eats away at your body.
```

**5,890 unblockable per tick with 10,939 left** - 35% of the maximum (`kb/mechanics/tower-lava.md`; it was read as 54% until 2026-12-22), three hits from full health are a death, two from those 10,939,
and *unblockable* means no shield, no barrier, no resistance. Ablaze is ~1,200 and merely gates
the hover; this cannot be traded with at all.

**It is the exception to the validated-route rule.** The escape ladder refuses unvalidated exits
by user decision (v4.7.243) because a wrong door costs a move and some HP. Here staying costs
a third of the pool per hit, so any door beats the floor - including one we have never walked.

| | |
|---|---|
| Exit order | any UNEXPLORED planar exit not into known lava (v4.7.297) -> any FORWARD planar exit not a known lava edge (v4.7.318) -> back the way we came (last resort) -> any planar -> `down` |
| Attack hold | escape mode, so the next `queue addclearfull` cannot wipe the move |
| Tactics | any swarm tactic in flight is reset - a funnel is a plan for a room we can survive |
| Repeat | re-sends every tick; an eaten move must be retried against a two-tick death |
| No exit known | `ql` (the exits line is parsed) and **MOVE MANUALLY** - the one case the sweep cannot save us from |

Both lines are used: the splash is entry, the struggle is the tick, and the tick fires without
an entry line when we were already standing in it.

#### v4.7.256 - the death, and why marking the room was not enough

Marking the lava room caught the unexplored-exit chooser. **Three other paths still led back
in**, and the log shows all of them inside twenty seconds:

| Path | Why |
|---|---|
| Sweep **backtrack** | once the room was walked, its exits stopped counting as unexplored - but the unexplored exit *beyond* it made lava the shortest path, and `MAP.path` has no hazard filter |
| `S._backDir` | the room we came from is normally the safest square on the grid |
| `S._panicDir` | avoided icewalls and the forward edge, not lava |

**Remember the EDGE, not just the room.** Room-keyed marking is unusable from the room next
door: `_exitTarget` returns nil whenever gmcp has not filled a destination id, which is exactly
the case for a neighbour we have not visited. At the instant we splash we know which room we
came *from* and which way we walked - `M.explore.lavaEdges[from][dir]` needs no id from anyone.
Shared predicates `M.roomIsLava` / `M.edgeIsLava` now feed all four consumers.

The backtrack checks only the **first step**: every step is re-decided on arrival, so a route we
never enter is a route we never traverse. `S._backDir` returning nil drops the ladder to
shield-in-place - bad, and not fatal. **"We walked through it" is not the same fact as "it is
survivable."**

Both exit scans are **sorted**, because an unordered choice makes the log unreadable *and* made
the guards untestable.

#### The witness, not the intent (v4.7.262)

The `from ~= cur` guard shipped in v4.7.256 was **not an adjacency check** — every other room on
the grid satisfies it — and the bill arrived as a phantom refusal:
`67777 northwest: leads into lava`, on a door the user glanced through and found an ordinary room.
There had never been lava there.

`M.explore.fromRoom` / `fromDir` are a record of the move we last **ARMED**. Nothing on any arrival
path confirms, rewrites or clears them, so after any *unarmed* room change — panic tumble,
drag, forced move, and the lava escape itself — they name a room we are not next to, and
the next lava tick condemns an edge out of *that* room permanently.

The map already knew the truth and never published it. `MAP.onRoom` resolves the traversed
direction for **every** arrival however caused (it survives a tumble because `MAP._lastMoveDir` is
captured from `sysDataSendRequest`, which sees `...;tumble ne` exactly as it sees `...;nw`) and
then *proves* adjacency by writing the edge both ways. It now publishes `MAP._lastArrival`, and
**`M._inbound()` is the single owner of "how did we get into this room"**: prefer the witnessed
arrival, accept the armed pair only where the map can corroborate it, and return the **reason**
when it cannot — echoed in red at the moment the edge is declined.

Four more faults surfaced in the same code, all confirmed by executing the real modules:

- **A trailing struggle tick spoke for a room we had already left.** The splash is the ENTRY, the
  struggle is the TICK, and they shared one script with no way to tell them apart — so a buffered
  tick processed after the escape's `gmcp.Room` marked the *safe* room we had just reached and
  condemned the escape edge. Trigger 064 now passes `line`. Bounded at **one** discarded tick: a
  second identical tick means we really are burning and the entry line was missed, so it is
  adopted. **Never raise `LAVA_STRAY_TICKS` above 1** — two discarded ticks is 11,780 unblockable.
- **The escape flipped direction mid-episode.** `_tacticalArm` overwrites `fromDir` with the
  *escape* direction, so from tick 2 "back the way we came" resolved to its OPPOSITE. Since each
  send is `queue addclear` (it *replaces* the queued line), the last tick before balance is the one
  that executed — a coin flip over which way we left, re-flipped every tick, and invisible because
  only tick 1 prints a banner. The door is now chosen **once per episode** and re-validated.
- **The banner never re-armed** (`first` was `not ataxiaTemp.mnemLavaAt`, and nothing nils that
  stamp), so every lava episode after the first in a session was silent — a large part of why
  phantom marks accumulated unnoticed.
- **`_beginPull` armed a move it then never sent** — the arm ran *before* the `moveLocked()` bail.
  A bail must precede the state it would strand.

**Marks are records, not booleans** (`at`, `ripple`, `cur`, `why`), `_stepRefusal` names *which* of
the two independent lava facts fired (a remembered inbound edge, or a known lava destination room —
different repair paths), and `mnem explore why` prints the whole ledger.

#### Ripple-scoped, because a room number is not a place (v4.7.260)

The tower draws each ripple's 4×4 from a **pool of real rooms**, so the same gmcp id returns on a
later level with a different layout and different affixes. `lavaRooms`, `lavaEdges`, `failed` and
the boss-chase counter are all keyed by room number and were cleared **only on a package reload** —
so lava learned on one level condemned that id for the rest of the session.

`M.onRippleReset()` hangs off `MAP.reset()`, which already draws exactly that line (ripple change +
fresh tower entry). **When you add a table keyed by an id, name the scope in which that id means
something, and clear it there.**

**Until 2026-12-14:** if a lava room was the only route to unexplored territory the sweep refused, so a ripple could
end partially swept. Now it crosses one known lava room under a gate ("The lava crossing", below).

#### v4.7.318 - the entry damage is sunk, so forward beats back; the patrol; GLANCE recon

User, from a death: *"Once we enter the room, we already take the damage. So there is no point
in leaving immediately... We died because we kept leaving, and going back into the room."*

```
Molten lava bubbles and churns. The nebulous form of a phantom grizzly bear lumbers here.
[dozens of corpses]
You see exits leading north and east.
You splash into boiling lava!
(MNEM): [explore] BOILING LAVA (about 5890 a hit, unblockable) -- leaving by n immediately.
```

**Forward beats back, walked or not.** v4.7.297 ranked *unexplored* doors ahead of the way we
came; in a well-fought room every door has a walked edge, so it found nothing and fell to
"back" -- and the entry hit was already paid. Retreating buys nothing against it and guarantees
paying it again, because whatever drew us in (the denizen, an exit beyond) is still there and
the sweep or patrol routes straight back. Passing THROUGH pays once. `_lavaExit` now has a
forward pass between the unexplored pass and back; both it and the final fallback use
`edgeIsLava` (edge OR room), because `_exitTarget` is nil for a prose exit and only the EDGE
remembers a neighbour we splashed into from here.

**The patrol had no lava filter at all.** The sweep and backtrack learned it in v4.7.256;
`_nextPatrolStep`'s only test was `planarStep`, so once the grid was swept it round-robined the
lava room forever. It now skips a known lava TARGET and a known lava first-step EDGE. The target
check is not redundant: a prose exit stores `0`, unresolvable by `_exitTarget`, and `lavaEdges`
only knows the door we SPLASHED through -- a lava room reached by any other door is invisible to
the edge check (the room-keyed complement of "remember the EDGE").

**GLANCE recon** (user-directed: glance every never-walked door; always enter and pass through).
GLANCE costs no balance but 0.33 s of equilibrium (`kb/mechanics/elementals-and-glance.md`; about 0.2 s more at a door than a step without
one, OURS, UNCHECKED), and prints the neighbour's description AND exits line before we step. No rule skips it: the maintainer asked for the look.

| | |
|---|---|
| When | before any door we have never walked (a backtrack is over a known edge and gets none, but after a death of ours below ripple 50: `M._walkedLook`) |
| Wait first (v4.7.666) | off balance or equilibrium the glance is not sent yet: the tick comes back every 0.25 s and sends it when both are up, after at most 4 s of unbroken waiting (`glance <dir> waits for our balance.`; a tick that did not come within 1 s, a step, an arrival or a ripple starts the wait again: `ataxiaTemp.mnemGlanceDefer`). Sent off balance it gave no exits line (the downtime section below) |
| Hold | the step waits for the glanced exits line, or `GLANCE_TIMEOUT` (1s) -- BLIND is up on Monk/BM now, and a glance that prints nothing must not stall the sweep; a glance older than 3x the timeout is force-resolved at the gate |
| Never refuses for lava alone | entry damage is sunk either way, and a denizen in the lava is drawn out by us moving on -- a dead-end lava room is still entered, then we step straight back out (the user's choice). Since 2026-12-14 the step waits for the crossing's gate (90% and cured, at most 60 s, two crossings a ripple: `M._lavaCrossGlanced`, "The lava crossing"); a door refused there is a lava edge for the rest of the ripple |
| Plans | "Molten lava bubbles and churns." inside the glanced block (trigger `mnemosyne/090`, one sample) -> `ataxiaTemp.mnemLavaPlan = {room, dir, fwd}`, `fwd` = any planar exit of the glanced room other than the one we enter by, sorted; `onLava` fires it on the splash instead of deriving a door under fire |
| Block proof | `onLavaSeen` counts the line only while the header token (`MAP._glanceSkip`, armed by 071, spent by the exits line) is armed for the pending direction -- the same line prints for OUR room on arrival/LOOK/ql |
| The exits reach 008 | 005's glance token existed to DISCARD a neighbour's exits line (v4.7.262); it now also publishes it (`M._onGlanceExits`, guarded) |
| Re-tick | only if still in the room we glanced from: `_scheduleTick` is last-call-wins and would otherwise kill an arrival settle if something moved us mid-glance |
| Off | `mnem explore glance off` (v4.7.319; persisted as `ataxia.settings.reporting.glance`) |
| Blind | skipped while `ataxia.defences.blindness` is up AND `mindseye` is down (v4.7.319; mindseye exception v4.7.432) -- blind without mindseye, the glance shows only "A mysterious entity abides."; with mindseye up it reads as if sighted (user), and the keeper touches mindseye whenever we are blind |
| Left the room | a glance still pending for a room we have left is DROPPED at the gate (v4.7.319) -- not waited for, which stalled the sweep until the 30s watchdog |

Parsed since v4.7.431: ONE denizen sentence, "There are N <plural> here.", for greater
elementals only (see "Greater elementals one at a time"); no other denizen prose is read. Not used:
SQUINT. Open: a boss that spawns in lava is unreachable by the patrol
(honest MOVE MANUALLY); a denizen that does not follow us out is waited for beside the door ("The look into the lava"), never fought
in the lava (deferred: "DEFERRED: the lava budget").

**v4.7.319 -- what the full review found in the above.** (1) **Livelock.** A lava room with its own
unwalked exit was still a sweep *backtrack target*, refused only at the first step; the sweep walked
adjacent, refused, the patrol stepped away, the sweep step reset the patrol counters -- forever.
The backtrack now never targets a lava room, and backtrack AND patrol check the whole route
(`M._pathIsLavaFree`), since a clean target whose only route crosses lava is the same loop one hop
further out. (2) **The plan skipped itself.** It was gated on `first` (episode timing), so a second
lava room entered within `LAVA_EPISODE_GAP` ignored its plan and inherited the first room's
remembered door -- the way we came. Gated on `entry` now; the remembered door is scoped to the
episode's anchor room. (3) **Neither door was lava-checked** -- the plan cannot know at glance
time; both are `edgeIsLava`-checked at the splash. (4) **A look moved us** -- 005's send capture
took `glance south`'s last word as the last move direction; look verbs are excluded now.

### The lava crossing (2026-12-14)

The maintainer, 2026-12-14: *"why did I have to MANUALLY move it through a lava room?"* and *"do what you believe is
best for lava rooms that achieves completing the wade without dying"*. The log: `kb/raw/live/explorer_lava_manual_2026-12-14.txt`
(unswept rooms behind lava; `every remaining exit was refused ... leads into lava (destination 69222 is a known lava room)`;
the sweep stopped). OURS: maximum health 13277, one lava tick 4646 (35%).

**One decision was added; the way out of lava is the code that was there before** (`M.onLava`, byte for byte, its plan
`ataxiaTemp.mnemLavaPlan`, the re-send on each struggle tick), with ONE change to the choice of the door: `M._lavaExit`
(the chooser `onLava` uses when it has no plan) counts a door as lava also when the CELL it leads to is lava by any
record (`M._lavaStep`), so it no longer leaves one lava room by an exit of the prose into the known one next door. Such a
door is still taken when the room has no other. Three rewrites of the way out on the branch `lava-pass`
each brought about six HIGH faults in review and were abandoned (`.claude/AGENTS.md`, "A small change on a proven path
beats a rewrite of a survival path"). Tests: `src_new/tests/test_lava_crossing_2026_12_14.lua`.

**The one tick of a crossing is expected (v4.7.808).** A tick took 35 to 45% at once, the ladder read it as DYING FAST and sent us back into the
room we came from: a second tick, and the crossing was spent. `S.lavaStepOwns(hp)` holds the rate rule, the panic's first step and the basher's
danger branch for 3 s (`LAVA_STEP`) after we enter a lava room by a plan with a door out. It never holds at the escape line or the panic floor, while
we bleed, or when anything but the lava hit us IN THAT ROOM (`ataxiaBasher_rateHasOther(since)`; since v4.7.830 a hit of the room we left does not count, and
while the step owns the tick `S._noteRate` keeps no memory of it). The echo ends with `NOT going back: out by X as planned`.

**A glanced door that was walked belongs to the patrol's crossing (v4.7.830).** OURS, 2026-12-23, ripple 19: at 12:18:04.787 the sweep entered lava room 68776
by a door that the glance had shown as lava. A hit of 903 one second before the step made the tick an alarm, and the retreat went back out. `M._lavaGlancedOpen`
still said "the glanced flow owns this door", but that flow takes only a door not walked yet. So nobody asked for room 68768 behind the lava: five loops, then the
pause at 12:21:28, until the maintainer walked through at 12:23:14 and found the last denizens. Now a walked door is not "open", and the next tick crosses (2 of 2).

| Rule | Where | Why |
|---|---|---|
| Asked only when no lava-free step is left: at the sweep's step choice when `M._nextExploreStep` returns nothing (unswept rooms behind lava come before the patrol), and where the patrol would pause (`M._lavaCrossTick(true)`: also visited rooms that no lava-free route reaches, for a boss or a straggler) | `M._exploreTick`, `M._lavaCrossTick` | The lava-free work costs nothing and may bring the boon screen without a crossing |
| ONE step into ONE known lava room whose exits we know, by an onward door that does not lead into known lava; the nearest door by the lava-free walked route (`MAP.path` with lava steps, the server's walls and the doors of `M.explore.failed` blocked) | `M._lavaCrossFind`, `M._lavaCrossOnward` | Two lava rooms in a row cost 9292 of 13277 health in one second (09:09:55 and 09:09:56) |
| "Known lava" is lava by ANY record: a lava room or lava edge by number (`M.edgeIsLava`), a walked edge into a lava room, and the CELL of the grid the step leads to (`lavaAtCell`: a lava room there, a lava edge that points there, a door a glance showed as lava that points there). A room whose number the exit does not carry is found by its cell (`roomBeyond`). A cell with no record is unknown, and unknown is allowed as before: `onLava` handles it | `lavaStep`, `lavaAtCell`, `roomBeyond` | An exit of the prose has destination 0, so a lava neighbour was invisible and a crossing could be planned straight into it (review of `4f795175`) |
| Two lava rooms in a row, or a lava room whose exits are not known: refused for the ripple, one echo with the room and the reason | `M._lavaCrossTick` -> `lavaCrossRefuse` | A refusal that is not said cannot be read from a log |
| The sweep's own pick refuses a door into a lava CELL too (`M._stepRefusal`: "its cell on the grid is lava by another record"; also the wall-break's `realExitOut`), so it is a crossing's door with the gate, the cap and the onward check, never an ordinary step. The exception is a door a glance showed as lava while its crossing is open (`M._lavaGlancedOpen`): the tick takes that one to the gate itself | `M._stepRefusal`, `M._lavaCrossFind` | At 90% health the gate is open, and the sweep walked through a prose exit into a known lava room with no plan and no two-rooms check (review of `7931f2a1`) |
| The gate at the door: we do not stand in lava (never out of one lava room into another); no denizen here; health not hidden; cured (`S._blockingAffs`); bleeding under the bar (`M._bleedBars`); with Death's Demise no fracture; health >= max(90%, escape line + one lava tick + the next tick of our bleeding + 5%). The tick is the ripple's measured one (`ataxiaTemp.lavaTickSeen`, basher/001), else 35% of our maximum health (`lavaTick`; 5890 only when the maximum is not known). The holds of `M._engageHold` ran before it in the same tick; the gate asks the bleed and the fractures again because a hold that stalled out is "released" and the bleed is still there | `M._lavaCrossGate`, `M._lavaCrossNeed` | We land behind the lava above the escape line with a margin, in a room we may not know |
| A gate not met for 60 s refuses that crossing for the ripple (one echo); a need over 100% refuses at once. A gap of 5 s in the asking (a fight, a hold) starts the 60 s again. A tumble in flight is a reason of the same wait; a door the server refused or the sweep gave up on, and a step the sender still held, refuse the crossing, said | `M._lavaCrossAtDoor` | A wait must end; a fight is not waiting; no return without a reason |
| At most two crossings a ripple; the same crossing sent again before we splashed (a lost step) is one crossing: the splash is read from the lava room's record or, for a door with no room number, from the "walked in" edge `M.onLava` writes (`lavaCrossSplashed`). The cap is said once, and is asked before the walk to the door; a walk that is not sent waits the same 60 s at most | `M._lavaCrossAtDoor`, `M._lavaCrossTick` | A bound on the health a ripple may spend on lava |
| The onward door goes to `M.onLava` as the plan a glance already made: `mnemLavaPlan = { room, dir, fwd }`, set just before the step (`cross = true`). `onLava` matches it to the entry, checks it against the lava room's real exits and against known lava, and spends it on the splash. A crossing that is held or refused takes its plan with it | `M._lavaCrossAtDoor` | No second mechanism on the survival path |
| A door the glance showed as lava (v4.7.318 walked in at once, at any health: 09:09:48, at 65%) goes through the same cap, gate and 60 s. Refused, it becomes a lava edge (`why = "glanced"`), so the sweep's own pick leaves it alone. A glanced dead end is still entered (the choice of v4.7.318), now at the gate's health. A glance that saw the lava line and got NO exits line (the timeout) is not a dead end: the exits must be known (this glance's exits line, or the map), so it glances again, twice at most, then refuses the crossing, said | `M._lavaCrossGlanced` | The same rule for the same lava |
| No step of the sweep into known or planned lava is sent while the gate does not hold, re-sends included (the move timeout, an ice slip, a fall) and the leap over a wall: the move ends and the tick decides again. A first pick held this way becomes a lava edge, so the sweep does not offer it again. A swarm-tactics move never comes this way | `M._exploreMove`, `M.onWallBlocked` -> `M._lavaStepHeld` | The first send passed the gate; a re-send 5 s later came with no question asked |
| Every decision is one echo (`LAVA -- ...`) and one decision-log row (`explore`: `walk`, `hold`, `cross`) | `lavaCrossSay` | |

State, all of the session and of one ripple: `ataxiaTemp.mnemLavaCross = { n, refused, wait, sent, said, glanced }`,
cleared by `M.onRippleReset` and at a load, with the measured tick. The constants are a file local (`LAVA_CROSS`), never a
field of `M`: `M` is saved, and a table on it comes back from the disk over the code's values.

**Our own lava tick is no DYING FAST in the room after the lava** (`basher/001`, `ataxiaBasher_lavaOnlyRate`). One tick
of 4646 read as 1549 a second (the 3 s minimum span), 5.6 s to live at 65%, and the ladder sent us back east into the
lava (09:09:48). The alarm is off only when ALL of this holds: (1) the 5 s window holds exactly ONE `Health lost:` sample,
the tick of a splash (the first typed line within 1 s after "You splash into boiling lava!", type `unblockable`; trigger
`mnemosyne/064` marks it) -- two splashes are 70% of the pool and the alarm stands; (2) every drop of our health in the
window lies within 1 s of that tick and together they are no more than it, so a later drop that no line explains (a
bleed) keeps the alarm also when a heal made the first drop smaller; (3) our health is above the escape line + one more
tick. The measured tick is the largest of the ripple (`ataxiaTemp.lavaTickSeen`).

**THE RULE DECIDES NOTHING AT OUR NUMBERS (2026-12-14), and the alarm of 09:09:48 is NOT fixed.** One tick of 4646 fires
the alarm at 9292 health or less (2 ticks: 1549 a second x 6 s); clause (3), from the review of `4f795175`, lets the
rule hold only above 9293 (35% of 13277 + 4646). The incident's 65% keeps its alarm, and so does every crossing at our
pool: in at 90%, out at 55%, "DYING FAST" in the room behind the lava. The rule decides only where one tick is more
than the escape line's share of the pool AND health is back above line + tick (a pool of 10939 with a tick of 5890, as 2026-08-11 was read then:
healed to 89% or more). Open: `docs/live-checks.md`, row 106, asks what the ladder does behind a crossing.

**The MEMORY of that alarm goes with the first heal (2026-12-21, `S._noteRate`, 009).** The alarm of one tick ends at the first heal, but each prompt
before it had stamped `S._dyingFastAt`, and that memory lasts 8 s: a retreat at 99 to 100% health out of the next room, 4 times (OURS,
2026-12-14 to 12-21, no death; one crossing took 50 s more). Now, when the alarm is quiet and `ataxiaBasher_lavaOnlyRate` says that the window
holds one splash and nothing else, the stamp that the tick made is taken back. A real alarm is not forgotten: `ataxiaTemp.dyingFastReal` is
the last stamp that had any other hit, drop or tick behind it (`ataxiaBasher_rateHasOther`), and the memory falls back to that one. Not built: a
hold of the escape inside a lava room that holds a denizen; there the alarm of the splash prompt still turns us round.

**What it does not do.** A room behind the lava that we have not entered can itself be lava: `onLava` then leaves it by
its own chooser, and the gate's margin is what we have. A boss or a denizen that stands in a lava room and does not
come out is not fought there (the look finds it and waits beside the door, next section; the stay is deferred, below). The tick's size is taken per ripple; whether it grows with
the wade is not known (5890 on 2026-08-11, 6874 in an earlier death (`CHANGELOG.md`, "splash 6874"), 4646 on 2026-12-14).

### The look into the lava (2026-12-21)

The maintainer, live: *"right now we are searching for the last mob in all of the rooms, but we know it is in the lava room ... we can go
next to the lava room and GLANCE in that direction and confirm"*. The record (raw, 2026-12-21, 11:35 to 11:39): the glance of 11:35:19
named an accursed skeleton in lava room 65961, we splashed, left it there and forgot it; the patrol walked every other room for 38 s
and paused, and the skeleton died behind the lava at 11:39. **What lava does and how denizens in it behave, measured:
`kb/mechanics/tower-lava.md`.** Tests: `src_new/tests/test_lava_glance_2026_12_21.lua`. Live check: `docs/live-checks.md`, row 780.

**We never fight in the lava, and `M.onLava` is not touched.** What stood in lava came out by itself in 12 of 14 cases (OURS), and one
sample of a stay (6.0 s) is no proof for an automatic fight. The player gets an echo that says where the denizen stands.

| Step | Where |
|---|---|
| The memory: a glance of the sweep through a lava door that shows denizens is kept for the ripple (`seen`). A fight during the hunt clears it: old news | `M._lavaSeen`, `M._lavaLookFought` |
| WHEN: the grid is swept (before the first loop of the patrol), once more when a loop found nothing, and at each re-patrol after the sweep-end pause. Never in the middle of a loop | `M._lavaLookTick`, `M._lavaPatrolStep`, `M._lavaLookRound` |
| WHERE: the nearest visited room with a door into each known lava room, by the lava-free walked route (`lavaFreePath`); one look for each lava room: the number behind the door names it (the walked way, else the door's own), a room with no number the door. Nothing from the grid, which changes with each step of ours (v4.7.860): with two lava rooms the look walked between their doors without end | `lavaLookDoor`, `lavaRoomId` |
| The GLANCE waits for balance and equilibrium like the sweep's (`M._glanceDefers`), and its answer goes to `M._lavaLooked`: no plan, no step, no crowd record | `M._glanceStart(dir, look)`, `M._glanceResolve` |
| Empty: said; the patrol goes on, and its queue starts with the rooms beside the lava (`M._besideLava`) | `M._lavaLooked`, `M._nextPatrolStep` |
| Denizens in it: said once; we wait beside the door, a glance every `EVERY` (4) s, at most `WATCH` (45) s. What comes out is an ordinary fight, and it ends the watch. Still there after that: said, one loop of the other rooms, the next look. At most `WATCHES` (6) waits a ripple, then we patrol on. **Not waited for:** a crowd (`M._crowdDoor()`, 5 or more) or two greater elementals (the rules of a door, v4.7.786): said with the reason, `looked`, patrol. **The same words and the same count after a whole wait** (`k.stale`): an object's sentence or a thing that stands; not waited for again this ripple | `M._lavaLookTick`, `M._lavaLooked` |
| Seen in the lava, now gone, and NO lava-free reachable room left in the queue (any room, not only the ones beside the lava: what left the lava can stand in any of them, review of 122e002a): the crossing is asked at once, once a ripple. Its gate, its cap of two and its 60 s are the ones below. The gate says "never" only for a lava ROOM under our feet; the burn of a splash (`M.roomLava()`, 6 s) is a wait inside the 60 s. A crossing sent, or a fight, clears `ended` and `stepped` | `M._lavaBehindTick`, `M._lavaCrossGate`, `M._lavaLookFought` |
| The cap of the patrol loops (the pause) is not asked while the last look of a loop runs (`ended`): it cut off a watch that had just begun and still used one of the six waits | `M._exploreTick` |
| A crossing of the patrol that needs a walk or a wait is not left by the patrol's next step (`crossing`) | `M._lavaCrossPatrol` |
| No look: the glance off, Single Minded Focus, blind without mindseye (one echo a ripple); no answer twice (never read as "empty"); the step not sent 3 times. Each is said and the patrol goes on | `M._glanceAble`, `M._lavaLooked` |

State: `ataxiaTemp.mnemLavaLook = { seen, looked, tries, said, stale, watch, watches, walks, stepped, ended, crossing, crossed }`, cleared by
`M.onRippleReset` and at a load. The constants are the file local `LAVA_LOOK`. Each decision is one echo (`LAVA -- ...`) and one row of
the decision log (`explore`, "lava look: ...").

**What it does not do.** It does not kill a denizen that stays in the lava, and it does not enter for it: after six waits the hunt ends
in the sweep-end pause, and the player decides. `M.onLava` leaves a lava room also with the explorer off, so a player who walks in by
hand is taken out as well. The 45 s and the six waits are our choice, not measured.

### DEFERRED: the lava budget, a stay in a lava room for an objective (2026-12-14)

The maintainer, 2026-12-14: *"It is okay to stand in lava for a time to accomplish an objective because we have ways to
LEAVE the room when we need to!"* It was built the same day (commit `4f795175`: `M.onLava` sent nothing while
health - one lava tick - the other damage of the last tick interval stayed above the escape line + 5%, asked again on
every lava line, damage line and vitals update) and **removed again before any release**, by the PM session's decision.
`M.onLava` is main's again, byte for byte: with or without a denizen, a lava room is left at once.

**Why it was removed.** (1) At our numbers it buys nothing: a tick of 35% and an escape line of 35% need more than 75%
health AFTER a tick to stay for the next, so from full health the first tick ends every stay. (2) The review of
`4f795175` found five HIGH faults in it: the budget read our health before the tick's vitals had come; a refused or
tripped exit had no re-send until the next tick; its recheck could cancel a panic tumble started on the same prompt;
and `M.roomLava()` was true with no exit queued, which the swarm reads as "the lava escape owns the move" (no `cq all`,
no `mnem out`, no flush before a shield).

**What would bring it back.** (a) The lava tick interval, measured. Known since 2026-12-21 (OURS, `kb/mechanics/tower-lava.md`): one hit for
each entry, and no second hit in the one stay of 6.0 s; no log of ours holds a struggle line with a time (`docs/live-checks.md`, row 108). (b) A lava room worth fighting in: a tick that is a small part of the
pool, or a boss that stands in lava and does not come out. (c) A design that keeps `M.roomLava()` meaning "the lava
exit is queued", for example its own state that the swarm's lava tests read, and that reads health from
`gmcp.Char.Vitals` after the tick.

### A boss that runs away (v4.7.255)

```
Lyaeus, the travelling bard flails in panic.
His fingers plucking a plaintive melody on his lyre, a satyri bard strolls out to the southeast...
```

**The two lines name him differently** - proper name on the panic, generic denizen description
on the departure. Neither suffices alone: the panic says *who*, the departure says *where*, and
they are paired within `PANIC_WINDOW` (6s). A boss ripple only ends when the boss dies, so a
boss that walks out is not a fight we can decline - the opposite of every other "should we
move?" decision here.

`M._chaseRefusal(dir)` is split from the send so the decision is testable and every refusal is
named: `nothing panicked recently`, `escaping` / `recovering` / `lava`, `too hurt to chase`,
`chase budget spent` (4/ripple), `basher off`, `not in the tower`. **Never chase while leaving**
- adding a pursuit to a retreat is how a retreat becomes a death. The HP guard is **defaulted**
(35) rather than conditional, because a guard that evaporates on a missing config key would
chase at crash HP on a fresh profile.

**Two grammars** (v4.7.272). `out to the <direction>` was Lyaeus's wording, not a shared one:
`Celepharn, High Priest of Life` departs as `The muted rustling of fabric accompanies Celepharn as
he departs east.` -- a different syntactic FRAME, so the panic latched, the departure never matched
and the boss walked. The pattern is now `(?:out to the|departs?(?: to the)?)\s+<dir>`. **One boss is
not a sample** -- the generalisation held on the verb axis and failed on the frame axis.

The line is passed to `M.onDenizenFled(dir, line)` as corroboration that can only STRENGTHEN:
Celepharn's departure names him, Lyaeus's names nobody ("a satyri bard"), so a match proves identity
and a non-match proves nothing and is still followed. `M._fledLineNames` compares the FIRST WORD of
the panicked name, since the panic line carries a comma-title the room line does not repeat. The
follow echo reports which evidence fired -- proof by name, or inference from the 6s window.

Trigger `mnemosyne/066` matches the **fragment** with the directions
enumerated - every denizen words its exit differently ("strolls", "prowls", "stomps"), and
enumerating verbs gives a trigger that works for the boss you captured and silently misses the
next. Safe because it decides nothing on its own.

### A tumble in flight is not "nowhere to go" (v4.7.252)

*v4.7.482 removed the re-tumble. Its lesson stays as `S._retreatInFlight`: a tumble that has not landed holds the recovery.*

The mid-recovery re-tumble computed its direction as

```lua
local dir = (not S.moveLocked()) and (spent < budget) and mnemRollHide and S._panicDir()
```

and the fall-through below treated a falsy `dir` as *we cannot leave* — handing back to the
basher. So while a tumble was **mid-air** the v4.7.243 move lock made `dir` falsy and the
recovery was abandoned, the attack hold cleared, and we fought on with the escape still
resolving. The log times it: tumble east at 13.736, "nowhere to go — handing back" at 14.841,
two attack rounds, then "You tumble out of the room."

Four conditions were `and`-ed into one value and the else-branch gave them all the same meaning
— but **"already leaving" means WAIT and "no route" means GIVE UP**. The lock now consumes the
tick and re-schedules; a genuine dead end still hands back, because standing attack-gated while
something hits us is the one thing worse than trading.

### Truthseeker: phantom `?` wedge the same gate (v4.7.257)

`S._afflicted()` also reads `ataxia.afflictions.unknown > 0` as a real affliction. That counter
only ever went **up** in `gotUnknownAff` -- until 2026-12-16 nothing decremented it (now a cure's gmcp Remove and
the DIAGNOSE answer do, and `S._askHidden` asks when it is the only hold: `.claude/projects/basher/README.md`,
"The hidden count") -- and under the **Truthseeker**
boon ("perceive the truth of all hidden afflictions") there are no hidden afflictions, so every
increment is a phantom. A live screenshot showed ~20 banked: `S._reenterReady()` could never
pass and every hover burned its full 60s cap for the rest of the run.

Same failure as manaleech below, reached by a different field, which is the point -- this gate
has now been wedged shut twice by inputs that were never real afflictions. Fixed at the
**source** (`gotUnknownAff` returns before even arming its next-line capture) rather than in the
gate, because the boon means the input is wrong and the prompt and the `diagnose` trigger read
it too. The flag-setting paths also clear what is already banked, since they are how the flag
returns after a reload or mid-run re-latch.

### Manaleech must not hold a recovery (v4.7.252)

`manaleech` is a real affliction at PvP priority 13 — under the PARKED floor, so `parkedAff`
did not excuse it. While it was up `S._afflicted()` was permanently TRUE, `S._reenterReady()`
could never pass, and **every hover burned its full 60s cap**. In the tower it is re-applied
faster than it is cured, so that is not a wait that ends.

It is now in `AFF_IGNORE` beside the kept defences, and the reasoning generalises: the cost runs
the *opposite* way from every other affliction there. Blindness or a broken limb is a state that
waiting **fixes**; a leech is a state that waiting **pays for**. Only the first belongs in a gate
whose action is "stand still longer" — especially as mana is a kill condition for several routes.

### A boon's permanent affliction must not hold a recovery (v4.7.495)

Sprightly ("...but you suffer permanent clumsiness."), Meathead (confusion), Snowflake
(sensitivity), Corrupted Cold (indifference; dehydration and tenderskin until Changes 427) and the other "permanent" boons put an
affliction on us that no cure takes. `S._blockingAffs()` (`009_Swarm_Tactics.lua`) skips any
affliction for which `ataxia_permanentAff(k)` names a boon (`004_Parsers.lua`: this run's claims,
less our immunities, nil outside the tower). Without the skip it was the manaleech wedge again:
`S._afflicted()` stays true and every hover burns its full cap. The same reader keeps the class cure
and the blackout tree from spending on it (`kb/afflictions/class-cures.md`). Test:
`test_swarm_tactics.lua`, "_blockingAffs skips a boon's permanent affliction".

**Three affixes do it in other words (2026-12-21).** Apathetic (indifference), Rimewrought (icefisted) and Feeble Spirit (diminished)
keep an affliction on us from GO! to the last kill, and `M._permanentAffsFrom` read none of them, so recoveries ended with
"afflictions not clearing (indifference)" or "(icefisted)" after 10.7 to 12.7 s at full health. Each now has a `wholeRipple` row
in `M.AFFIX_REGISTRY` (`017_Affix_Registry.lua`): the affix's own name AND a phrase of its own sentence, so no other affix and no boon
can match. Nothing here changes the server's curing. Outside its affix the affliction holds a recovery as before, and so do
hypochondria, shadowmadness and depression under it. The evidence: `kb/mechanics/mnemosyne-affixes.md`, "Permanent afflictions".
Test: `test_walk_back_in_2026_12_21.lua`.

### Escape mode (v4.7.243)

> "We should've stopped attacking here and put a priority on leaving the room." — user, 2026-08-10

Before this there were three ad-hoc holds — `swarmHold` (8s), `bardComposeHold` (3s), `phialHold` (4s) — armed inconsistently, and `_beginReenter` and `_beginPull`'s fallback armed nothing at all. Each really means "protect *this* queued command", not "we are leaving".

`ataxiaTemp.escapeMode` is the single authoritative answer, read by **both** `ataxiaBasher_attack()` and `ataxiaBasher_tryAttack()`. (`tryAttack` was also missing `bardComposeHold`/`phialHold` entirely: `attack()` returns immediately for them, but reaching it still burns the 0.3s re-queue cooldown — which is what makes the next real dispatch late.)

| Armed at | Why |
|---|---|
| `S._tacticalGo` | the choke point **every** tactical move passes through — escape, retry, re-entry |
| `S._maybePanic` | the Roll Hide tumble |
| `_beginPull`'s no-swing fallback | this branch armed nothing at all before |
| `S._onPullSent` | the pull chain is now queued and another `addclearfull` would wipe it |

| Cleared by | Why |
|---|---|
| `S.escapeCheckRoom` on `gmcp.Room` | the room number changing is the **only** real proof we got out |
| `S.reset` | the tactic is over either way; a new escape re-arms it |
| `S.ESCAPE_MODE_MAX` (12s) | a wedged escape must never mute the basher indefinitely |
| `_beginEscape`'s no-route branch | fighting in place is then the best answer available |

Two placements are load-bearing:

- **It arms at `_onPullSent`, never `_beginPull`.** A pull's escape *rides* the next attack — `ataxiaTemp.swarmPullDir` decorates the assembled round into `<attack>;<backdir>` as one queued line. Gating attacks at arm time would starve the very swing carrying the step-out, and every pull would degrade to its timeout fallback. A guard that disables the feature it protects.
- **`_beginEscape` clears it when `_backDir()` returns nil.** Indoors with no validated route back, shield-in-place is the fallback and muting the basher there would be lethal.

The room-change handler is registered on `gmcp.Room` in 009 itself, **not** inside the explorer's handler, which is gated on `M.explore.on`: a flag that mutes the basher must not depend on a second subsystem still running in order to be released.

### The danger alarm now runs here too (v4.7.243)

`ataxiaBasher_isDamageRateExtreme()` is called from `S.onVitals` (as well as from `dangerLevel()` for non-tower bashing). `onVitals` runs on every prompt and reads none of the holds, so the alarm keeps working while an escape is in flight — which is exactly when it went silent before. It ORs with the HP gate: the HP gate answers "we are nearly dead", this answers "we will be dead in six seconds", and at ~2,150 HP/s that fires at ~12,000 HP rather than at 1,024. See `basher/05-safety-systems.md` for the rewrite itself.

### The thrall grasp lines (v4.7.243)

`As the thrall draws near, it wildly grasps at your arms and legs, disrupting your focus.` and `A mindless thrall hurls itself at you in a frenzy, disrupting your countermeasures.` matched **nothing** in the package until now — the mechanic eating our escapes was invisible in the logs. Both come from the **Necromantic** affix ("Denizens may revive as mindless thralls"), captured in v4.7.196 and deliberately left unhandled pending observation.

Trigger `denizen_attacks_misc_lines/025_Thrall_Move_Disruption` stamps `ataxiaTemp.moveDisruptedAt` and echoes while a tactic is running. It **re-sends nothing**: with the movement lock, a disruption landing mid-tumble must wait for the lock to resolve, and a reflexive re-send is exactly the tumble-cancelling move the lock exists to prevent.

### The icewall we could not see (v4.7.243)

`An icewall is here, blocking passage to the <dir>.` was **highlight-only**, and `S.wallRaised` was written in exactly one place: optimistically, from our own `_escapeSuffix` send. So a wall we did not place — an affix's, a denizen's, or one of ours that survived a reload — was invisible to both consumers: `S.moveVerb` (which decides BACKFLIP vs LEAP, and only LEAP is confirmed to clear an icewall) and `S._panicDir` (which avoids tumbling into a walled edge).

`highlighting/001_Icewall` now captures the direction and writes `S.wallRaised[MAP.current] = <long dir>`. Keyed on the Mnemosyne map's current room, which is nil outside the tower — that is what keeps real-world rooms out of the table without a second area check.

## Re-latching boon flags (v4.7.188, guard corrected v4.7.192)

`M._relatchBoons()` sends `BOONS` once per run so every owned boon flag re-latches from the
list rows. It exists because the two normal latch signals -- the `BOON CLAIM` alias and a
BOONS row -- both miss a boon that was already owned before its handling shipped.

Called from `M.onRipple` **and** both explorer entry points. The onRipple call is what covers
manual-mode users, who never touch `mnem explore` and would otherwise never re-latch.

The once-per-run guard is on **`ataxiaTemp`**. It was originally on `ataxia.mnemosyne`, which
is serialized -- so after a reload the guard came back `true` from disk while the bare-global
boon flags came back `nil`, and the relatch silently no-opped on precisely the path it was
built for.

**The list has more than one page (v4.7.813, OURS, 2026-12-22, ripple 53, 58 boons).** The game stops at "[Type MORE if you wish to continue reading. (88% shown)]"
and `MORE` answers "[File continued via MORE]" and the rest. For the ask of `_relatchBoons` only (`ataxiaTemp.mnemBoonsAsk`), trigger 161 sends `more` when that line
stands within 0.15 s under a row of the list (`M.onBoonListMore`). `MORE` pages the LAST long text, so another long answer in the same moment can take it: with no new row
in 2 s the list is asked once more, then LEVI says how many it read (a break right after the last boon leaves only the closing line for the next page). The ask ends when its last
page came, and after 15 s, so a list that the player asks for later gets no `more` from us.

## Wearing armour before a dive (v4.7.175)

`M._wearArmour()` sends `WEAR ARMOUR`, and is called from **both** explorer entry points:

- `M.exploreOn()` — the explicit `mnem explore on`.
- `M._exploreResume()` — the **per-ripple** entry. `GO` calls it after every boon screen.

The second is the one that earns its keep. A run is 5–25 ripples, so wiring only the explicit
turn-on would have covered a small fraction of the actual exposure. **General rule for this
module: a start-of-work safety belongs on both — `exploreOn` is the session start,
`_exploreResume` is the loop.**

Sent **directly, not queued**: the basher rebuilds its command every prompt with
`queue addclearfull`, which wipes queued lines — the same reason the hyena/falcon passive
orders and the disarm recovery bypass the queue. `WEAR` costs no balance, so it rides any
round.

Deliberately **not** gated on a "already wearing?" check. There is no reliable worn-state to
read, and the failure mode of guessing wrong — skipping the wear because we believe armour is
on — is exactly the situation this exists to prevent. An unconditional free command is the
better trade.

Consequence: `"You are already wearing this item."` prints once per ripple in the common
case. Left **ungagged** — it is a real refusal line, and silencing it would also bury the
pre-existing login-path double-send found in the v4.7.167 audit.


## Post-clear pacing holds (v4.7.196)

**The bleed hold (2026-12-11, every wade).** The maintainer's wade (ripple 40, Bravado, Haemophiliac,
prompt `[ bld(2711) rec ]`, health shown as 100%) left a trickle fight and re-entered the next room bleeding
2647: "We are in a wade with Bravado, recklessness, bleeding for 1000's and we are moving to fight? ... clot
to 0 bleeding first before moving, especially if we have death's demise boon." One gate, `M._bleedHold()`
(`008_Explorer.lua`), returns `hold, bleed, why`: it holds while the bleeding is at the bar or over (`M._bleedBars()`, next paragraph).
A wait with no new lowest bleed for `BLEED_STALL` (20 s) is released once with a "BLEED STALLED" echo and
stays released until the bleed drops under the bar (the watch is `ataxiaTemp.mnemBleedWait`, session only).

**The bar is the game's clot line: the maintainer, 2026-12-15, "move on below 100 bleeding".** It changes his rule of 2026-12-11 above only under the
line: from the line up, "clot to 0 bleeding first before moving" stays, and the wait ends when the bleeding is under it. One switch,
`BLEED_RULE` in `008` (`"line"`; `"30"` is the bar before that day; a file local, because a field of `M` is saved and would outrank the code; read with
`M._bleedRule()`, the tests set it with `M._setBleedRule`). The bar was 30, the number that install sends. The maintainer's CURING STATUS says
`Clot at: 100 bleeding` (`kb/raw/live/2026-12-04_curing-status.txt`), so from 30 to 99 SSC made no clot and the hold waited for nothing. The bar
is now `ataxia_clotLine()` (`basher/018`: the CURING STATUS row, or the last `curing clotat N` sent, the newer wins), never under 30 and never
over 100; under corruption it is the player's number from before, not our 9999. Not known yet: 30, and the claim of a boon or `M._bleedHold` asks CURING
STATUS (`M._bleedAskLine`; when we may ask: `../basher/05-safety-systems.md`, "The clot line").
The Wade Stones gate (`022`) and the Magi kite read the same bar.

*Why 100 is safe, and why it is the cap.* All from our decision logs (2026-11-29 to 2026-12-15; "You bleed N health." is echoed as `[[ BLEED N ]]`):
- a tick takes the whole bleeding as health, once each 5.5 s. So 99 bleeding is at most 18 health a second, 1.2% of 8,457 (the lowest maximum
  of a recorded wade) a tick;
- it falls by itself, with no clot: in a quiet room the next tick was 0.36 of the one before from 80 to 99 (54 pairs), 0.19 from 50 to 79 (67),
  0.61 from 30 to 49 (52). 522 chains that began at 80 to 99 and did not rise took 99 health at the median, 171 at the 90th percentile and
  348 at most;
- the cost of the wait: 107 waits under 100 in the two sessions of 2026-12-14, 544 s together, 15 of them over 10 s. At 49 (12:17) and at 70
  (12:44) the bleeding did not fall at all for the whole 20 s, with health at 100% and 89%: the stall release ended them;
- nothing else leans on the 30: Haemophiliac holds for 90% health as well (a kill's bleed is 1,600 to 2,800, far over the bar), and an escape never
  asks. A line over 100 set by a player is capped, because there is no data of ours for walking on with more.
The lava crossing counts the bleeding's next tick in the health it asks for (`M._lavaCrossNeed`). No manual CLOT is sent (his decision of 2026-12-14, for mana under 45%).

*A query and a hold (review 2026-12-11).* `M._bleeding()` is the pure query: `bleed, over, released`, no
watch, no echo; it only describes (the " and bleeding N" of the "not going back in" lines, `S._bleedWords`).
`M._bleedHold(say)` is stateful (it starts, advances and releases the watch; `say` is the caller's echo for
the stall line, so the swarm's says `[swarm]` and the kite's `[kite]`, never `[brazier]`). Only a decision
to MOVE ON or GO BACK IN, in a quiet room, calls it: `M._engageHold` (kind `bleed`: the sweep tick's
"BLEED" echo, once per wait on `ataxiaTemp.mnemBleedSaid`, and the brazier pull), `M._haemoHold`, the
swarm's `S._mayReturn` and `S._recoverHealed`, `S._hitRunReady`, `S._recoverWatch` (the affliction
timeout cannot release an active bleed hold), and the Magi kite's way back in next door ("away") and its
landing ("air"; `018` `bleedWaits`: it waits where it is, said once; past `K.AIR_MAX` up, the recovery
hover takes the flight). An escape never waits on a bleed: see "The U-turn" (`S._fitToEscape`).

*The watch starts again* (`M._bleedWaitReset()`, so an old watch cannot release a new bleed at once): a fight
in the room (`M._fightResetsWaits`, the swarm's funnel fight, the kite's cast phase with denizens), a new
ripple (`M.onRippleReset`), a run start and end (`004` `M.onRunStart`, `M.onRunEnd`), a death
(`M.exploreOnDeath`, explorer on or off), the explorer started or stopped (`M.exploreOn`, `M._exploreStop`), a Magi kite started (`018` `K.start`), and a reload (the load
of `008` and its `sysLoadEvent` handler).

Two affixes make the moment a room goes quiet the *worst* moment to walk, so `_exploreTick`
carries two post-clear holds. Both re-check at each `gmcp.Char.Vitals` (v4.7.785, `M._holdWait`, `M._holdMet`: the first vitals that meet
the bar bring the tick forward; before it was a 1.5 s timer only) and every 1.5s as the backstop, both echo once on engaging, and both
gate on 90% HP (`HAEMO_MOVE_HP`). Either one holding is sufficient; Haemophiliac is evaluated
first only so its echo wins when both are up.

| affix | predicate | waits on |
|---|---|---|
| Bleed (every wade, 2026-12-11) | `M._bleedHold()` | bleed under the game's clot line (`M._bleedBars()`: 30 to 100), or no lower bleed for 20 s (`BLEED_STALL`) |
| Haemophiliac | `M._haemoHold()` | the bleed hold above **AND** HP >= 90 **AND** mana >= 95 % (v4.7.783, the maintainer; `M._manaHoldWaits` lets go after 15 s with no rise, or 30 s in all) |
| Last Word | `M._lastWordHold()` | HP >= 90 only |
| Spawn on kill (v4.7.511): Deathmarked, Deathbound, Dreambound, Dreamcursed, Heretical, Suffering of Abbadon, Thunderous (v4.7.846) | `M._spawnHold()` (017) | HP >= 90 only |

**The sip in the wait (v4.7.796, `mnemosyne/030_Wait_Sip.lua`, `M._waitSip`; the maintainer, 2026-12-21: "it should just do the math").**
The bars stay (90% health, 95% mana). The server sips health only under 80% and mana under 75% (`curing siphealth`, `sipmana`), so from
there to the bar nobody sipped: 42 health waits took 212 s with 2 sips in them, 17 mana waits 274 s (OURS, UNCHECKED, wade 2026-12-21_094634).
Now a wait sends one `sip health` (health under the bar), else one `sip mana`, on the sip balance. It never sends a `curing` command and
never queues.

| It sips in | The bar |
|---|---|
| Haemophiliac (`mnemHoldOn` "haemo") | 90% health, then 95% mana |
| Last Word, spawn on kill | 90% health |
| The lava's door (`M._lavaCrossAtDoor`) | the health of that gate (`M._lavaCrossNeed`) |
| The recovery on the ground (`S._recoverHere`) | the recovery's own target |
| The hit and run's "one heal" next door (`S._beginReenter`) | 90%, or one round of that room if that is more |
| Behind our wall when only health is missing (`S._funnelEarly`) | the health it needs to go back in |

It does NOT sip in the hover (the denizen list shows the sky), in the bleed hold, or in the Death's Demise fracture hold.

*It refuses, with the reason in the decision log (`hold`, once for each reason):* a denizen here; not in the tower; lava; a move, a tumble,
a pull, an escape or a stand under way, queued or parked (`ataxia_escapeOwnsEq`, `S._pendingFree`); the Magi kite; a nightmare that just
formed; the player's own ESCAPE; curing paused; sipping off; anorexia, aeon, retardation, stun, sleep, unconscious; kkractlebrand or
latched (`balances/003` sips by itself there); a fracture (the applied elixir uses the same balance); hidden health (it has its own sip since v4.7.853, `M._hiddenSip`:
[the basher's safety doc](../basher/05-safety-systems.md), "Told or not"); no elixir of that kind
left (`029`; an unknown count is no reason); two sends with no answer (30 s); the boon Stone Stomach (no health or mana drinks). With no
row: sip balance down (a balance nobody has seen yet, nil after a login, is no refusal), 1.5 s since the last send, and health or mana under
the server's own line (it sips itself there; a mana line not yet read from CURING STATUS is the game's 75%, kb/raw/live/2026-12-04_curing-status.txt:19).

*When it looks:* when the wait starts, at each of its re-checks, 0.05 s after each vitals event, and 0.05 s after "You may drink another
health or mana elixir." (`balances/003`: a quiet room sent no vitals for up to 11 s). The 0.05 s: the vitals of the server's own sip come
before its line, and without the pause we sent a second one. Tests: `test_wait_sip_2026_12_21.lua`.

**The ql in the wait (v4.7.813, `M._askVitals` in `030`; the maintainer, 2026-12-22: "it didnt QL to update its stats ... so we sat there for a long time").**
`gmcp.Char.Vitals` comes only together with other output. In a quiet room under Haemophiliac nothing came from 09:10:14 to 09:10:25; a typed `l` brought mana 11893
(it was 11008) and the explorer moved 0.6 s later (OURS). So the bar was met and nobody knew. With the explorer on, a look at the hold (`mnemHoldOn`: haemo, bleed, lastword, spawn, lava; each 1.5 s), at the recovery on the ground
or at the wait next door that finds vitals older than 1.4 s sends one `ql`, at most one in 1.9 s (5 s under dementia). Its `Room.Info` also brings the tick, 0.5 s later. Not with a move on its way, a tumble
(anything sent stops it), lava, aeon or retardation; not in the hover and not in the fracture hold (it waits for a cure). Under dementia a look can count as our step, so for 0.6 s after the `ql` no vitals start one.

**One list (2026-12-04).** These three holds, the Hot Springs cast and the Death's Demise hold (both
below) come from one function, `M._engageHold(site)` (`008:2380`), in this order: the Hot Springs cast,
the bleed (every wade, 2026-12-11), Haemophiliac, Last Word, spawn on kill, Death's Demise. It returns the first hold that applies and its
reason. The tick (`008:2460`) keeps each hold's echo (once per wait) and its 1.5 s re-check. With the
explorer off, the brazier pull asks the same list ("The Convocation brazier step"). A fight in the
room starts the waits again (the fracture wait, the hidden-health wait, the Hot Springs cast of the
room): `M._fightResetsWaits()` (`008:2366`), called by the tick in a room with denizens and, with the
explorer off, by the "targets updated" handler (`M.onBrazierTargets`). The Death's Demise stall is
announced inside `M._engageHold`, as the hidden-health stall announces itself in `M._hpHoldWaits`.

The HP clause of all three is one function, `M._hpHoldWaits(bar)` (`008:2208`, 2026-12-04 review).
While health is hidden it reads the estimate, lowers the 90 bar to the sip line that the sip floor
proves (`ataxia_hiddenHealBar`, `basher/018`), and lets go after 20 s with no rise of the estimate
(`HIDDEN_HOLD_STALL`, `008:62`), with the reason echoed: before, these holds waited without end. The
rule and its reasons: [the basher's safety doc](../basher/05-safety-systems.md), "Hidden health",
"The sweep's 90% holds". While health is visible nothing changed.

The spawn hold comes after the Last Word hold and has the same shape: a kill can bring an elite
assassin, a nightmare spirit or a priest into the room, so the moment the room goes quiet is the
wrong moment to walk at half health. The list is the `spawnsOnKill` rows of `M.AFFIX_REGISTRY`.
A row with a `spawnName` (Dreambound, Dreamcursed: `manifested nightmare`, v4.7.662; the assassin, the priest and the Stormshaper, v4.7.846) also changes the target order,
explorer on or off: the basher attacks the spawn before any normal denizen ([the basher's README](../basher/README.md),
"The spawn first").

The Last Word flag has two sources: the status screen row (trigger 056) and the explosion line itself
(trigger 117). The line is `The corpse of <denizen> erupts in a violent explosion!`, then
`Health lost: N (unblockable).` One capture of OURS shows 2050 for a steel-encased Death Knight
(`kb/raw/live/mnemosyne_last_word_explosion_2026-12-02.txt`). UNCONFIRMED: whether N changes with the
denizen or the ripple. A death during a fight explodes too. With 2 or more denizens here (our own not counted), the escape
line, the panic line and the panic floor keep one explosion in reserve (`S.boomReserve`,
`S.escapeLine`, `S.panicLine`, `S.panicFloor`, `009`). The size is the last one trigger 118 read, and
2050 before that. The ladder, the panic, the hit-and-run refusal, the tincture, the last stand
(basher/001) and the Magi kite read these lines. The boss chase (`008`) and the Jester badjoke guard
(basher/002) still read `escapeAt`.

**One reserve, decided 2026-12-02.** The live buffer of that day holds 3 explosions, all OURS, all
steel-encased Death Knights, each 2050 and each after one kill
(`kb/raw/live/mnemosyne_last_word_explosions_buffer_2026-12-02.txt`). Our health in that stretch was
about 15,500, so one explosion was about 13% and the escape line became about 49%. No two explosions
arrived together. Three reserves (a stormhammer that kills three) would put the line near 75% and end
most crowd fights, with no capture that shows the need. Look at this again if a log shows two
explosions in one round. There is no switch for the reserve. UNCONFIRMED: other denizens and deeper
ripples may explode for another amount; trigger 118 reads it.

The difference is the damage's shape, and it matters: haemophiliac damage is a **bleed** that
SSC clots down (from its clot line up), so standing still is doing work. A Last Word explosion is
**instantaneous** -- there is nothing to clot, only HP to regain, so waiting on a bleed reading
would just idle the sweep. At 95% HP with 900 bleed the haemophiliac hold holds and the Last
Word hold does not.

### The Hot Springs cast before the step (2026-11-29)

Before the holds above, a Magi with the Hot Springs boon casts bloodboil in a cleared room when `ataxiaBasher_magiHotSpringsHeal` (`basher/001`) says the heal is worth a cast (`M._hotSpringsBeforeStep`, `008`): at most one cast per clear of a room (`M.explore._boil`; a fight there resets it), and the sweep waits for the cast's equilibrium, at most 6 s (`BOIL_WAIT`), so `MOVE_TIMEOUT` never times a step that sits behind the cast. The swarm's recovery (hover and ground) and the funnel's empty wait cast it too (`S._hotSpringsWait`, `009`). The rule and every site: `.claude/classes/magi.md`, "The Hot Springs heal".

### The Death's Demise fracture hold (v4.7.449)

A third post-clear hold, after the two affix holds, keyed on a BOON (`mnemDeathsDemise`, latched
through `M.BOON_FLAGS`). User: "If we have death's demise, we should wait until we cure all
fractures before moving on". Death's Demise removes the death-cape life-steal, so health comes
from elixirs, and the fractures spoil elixirs (crackedribs cuts the heal, skullfractures slows the
elixir balance and gives periodic nausea).

| boon | predicate | waits on |
|---|---|---|
| Death's Demise | `M._fractureHold()` | `crackedribs`, `skullfractures`, `wristfractures`, `torntendons` all at 0 |

- The fractures are STACK afflictions: `ataxia.afflictions.skullfractures = 7`, a number.
  `M._fractureStacks()` counts a number as that many stacks and `true` as one. (`S._blockingAffs`
  in 009 counts only `v == true`, so no recovery gate ever saw a fracture.)
- They cure slowly by design: `APPLY HEALTH` removes one stack, and SSC applies health for them
  only above 70% HP. See `kb/afflictions/cure-channels.md`.
- **Stall release:** `FRACTURE_STALL` (20 s) with no stack cured releases the hold for that room
  and echoes why. A cure restarts the clock; a new stack does not. `M.explore._fracWait` holds
  `{ room, total, at, released, announced }`; a new room or a fight (denizens present) resets it.


### The Convocation brazier step

Boon `mnemConvocation` (via `M.BOON_FLAGS`): "use brazier tattoos on non-boss denizens, 1 minute
cooldown". User rule (2026-11-20): touch brazier whenever it is off cooldown and the room has no
denizen. `M._brazierPick()` (008:324) returns `touch brazier <key>` or nil plus a reason (shown by
`mnem explore why` and `mnem explore`).

**Two callers, one send path (2026-12-04).** Live, 2026-12-04 (v4.7.614, ripple 33): the boon held,
the explorer off, so the pick answered "explorer off"; its only caller was the explorer's tick, and
the tattoo was never touched. The maintainer often wades with the explorer off and the basher on (the
kite and the hit and run run that way, v4.7.543). Now every caller goes through `M.tryBrazier(source)`
(008:398):

| Caller | Where | Why that moment |
|---|---|---|
| `"explore"` | `_exploreTick` (008:2544), after the holds before the next fight (`M._engageHold`: the Hot Springs cast, Haemophiliac, Last Word, spawn on kill, Death's Demise), before the sweep picks an exit; re-ticks after 2 s on a send | a hold means "do not start a fight", and a pull starts one |
| `"room clear"` | `M.onBrazierRoomClear` (008:436), called by the basher's "no target here" branch in manual movement (`genrunning/004` `ataxiaBasher_tryAttack`, 004:221), after that gate's decision frame closes | the basher reaches it on every prompt and `gmcp.Char.Vitals` in an empty room, below its own holds (flee, pause, flee return, system pause, the hard afflictions, skip room, swarm hold, escape mode, the compose, phial and dissect holds). So the prompt that brings back the balance and equilibrium of the killing blow asks again; the "targets updated" event alone came while we were still off balance. No new timer. Not in area bashing (`ataxiaBasher.manual` false: the basher walks on), not outside the tower, not without the boon: quiet, no record |

- **The ready line sends nothing** (review 2026-12-04). Trigger 113 (`Power returns to your brazier
  tattoo in a muted flash.`) calls `M.onBrazierReady` (004_Parsers.lua:1638), which only clears the
  stamps (below). A send from the trigger skipped every basher hold above the room-clear point; the
  prompt right after the line reaches that point, below all of them. With the explorer on, the tick
  decides as before.
- **The explorer decides while it runs.** With the explorer on, the room-clear point says nothing, and
  `M.tryBrazier` from any caller but the tick answers "the explorer is on: its tick decides, after its
  holds". A send from there would skip the holds above and could go while a move of the sweep lands or
  a room's denizens still load (the arrival settle).
- **The send** is the explorer's own: `send(cmd, false)`, no queue. The pick has checked balance,
  equilibrium and an empty room, so the command runs at once and no queued round can delete it. It
  echoes "Convocation -- summoning <key>" (with the caller, outside the tick).
- **The decision log**: a `brazier` record (`.claude/projects/decision-log/README.md`): the command
  with "<caller>: the tattoo is ready and the room is empty", or `hold` with "<caller>: <reason>".
  Without the boon nothing is recorded (context, not a refusal).
- **The keyword with the explorer off**: the "targets updated" handler (008:3148) calls
  `M.onBrazierTargets` (008:466), which learns it from a room with denizens as the tick does, stamps
  the room as one that cleared around us, starts the holds' clear-room waits again
  (`M._fightResetsWaits`), and ends the room's one try (`mnemBrazierTriedRoom`, second review
  2026-12-04).

**The stamps, and what ends each** (all on `ataxiaTemp`, session state):

| Stamp | Set by | Cleared by | What it gates |
|---|---|---|---|
| `mnemBrazierAt` (the cooldown) | the taxed line, trigger 112 (`M.onBrazierTaxed`), not the send | the ready line (`M.onBrazierReady`); run start. Never on a ripple change: the tattoo cooldown is game state | "tattoo on cooldown (<n>s left)" for at most `BRAZIER_COOLDOWN` = **62 s** (008:184), the backstop. The game's own cooldown is about 60 s: the ready line came 58.6 to 60.9 s after the taxed line in five readings (OURS, prompt brackets, `kb/raw/live/2026-11-21_convocation_brazier_ready.txt`), so a 60 s count could end before the tattoo was ready (review 2026-12-04) |
| `mnemBrazierTriedRoom` (one try) | the pick's send | **the taxed line and the ready line** (review 2026-12-04); **our refusal** (`M.onBrazierRefused`: the bad key is dropped, so it cannot repeat) and, **with the explorer off, a new fight** (`M.onBrazierTargets` seeing denizens; second review 2026-12-04); run start, run end, ripple change | "already tried in this room": one try per room until one of those. A touch with no answer (no taxed line, no refusal) stops a repeat in that room until the next ready line or, with the explorer off, the next fight there; at most one touch per fight comes of it. Before the second review a refusal ended nothing: a refused room stayed blocked even for a new keyword, and under dementia (every room one key, below) one refused or unanswered touch blocked every pull of the ripple. Before the review nothing cleared it, so a room gave one pull per ripple: right for the explorer, which always moves on, wrong for the basher, which stays (`docs/reviews/rca-brazier-2026-12-04.md`) |
| `mnemBrazierSentAt` (in flight) | the pick's send | the taxed line; our refusal (`M.onBrazierRefused`); run start, run end, ripple change | "the last touch has no answer yet" for `M.BRAZIER_REFUSE_WINDOW` = 3 s (004_Parsers.lua:1609, the window the refusal trigger reads), in any room |
| `mnemBrazierFoughtRoom` (explorer off) | `M.onBrazierTargets`: denizens in the current room | a room change (`M._brazierNoteRoom`, 008:448, on every `gmcp.Room.Info` and every "targets updated"); **under dementia with the explorer off, every `gmcp.Room.Info`** (second review 2026-12-04: the room key does not change then, see below); run start, run end, ripple change | "the room did not clear around us (no denizen seen here since we arrived)" |

**Gates of the pick, in order** (each refusal names itself; `M._brazierPick`, 008:324): the flag; not
Rimewrought (tattoos inert); **the explorer on, or the basher on** (`ataxiaBasher.enabled`, the
autobash flag of `ataxiaBasher_manual`; 008:331). Both off: "explorer and basher off: you move by
hand"; the basher paused: "explorer off and the basher paused: nothing would fight the pull". Then: in
Mnemosyne; no `_navRefusal`; swarm idle ("swarm <state>": a pull, the funnel and the hit and run's
heal next door, a recovery, a re-entry); no denizen here; **with the explorer off, the room cleared
around us** (008:349, review 2026-12-04: by hand a prompt can come before the room's denizen list loads,
or in a room a map-click walk only passes through; the explorer has its arrival settle instead); **not
unsafe** (`M._brazierUnsafe`, below); a keyword known; the cooldown; not in flight (008:369); not
already tried in this room (the stop for a resend loop while the refusal lines are uncaptured); balance
and equilibrium; **with the explorer off, no hold before the next fight** (`M._engageHold`, 008:377,
below).

**Never a kind that hit us hard in this ripple** (2026-12-14, `M._brazierHardNote` / `M._brazierHardWhy`, after "a keyword
known"). Deaths 2026-12-09 13:56:37 (a basilisk summoned 3.7 s after its kin, whose room took 41% in 6 s) and 15:15:09 (a
colonel summoned 1:48 after a colonel killed us). OURS, all decision logs of 2026-12-01 to 14: 183 pulls, 4 deaths within
60 s of one, all 4 in a ripple where a room had met the rate bar (at most 120 of the pulls; none in the other 63). A keyword
is hard until the ripple ends when its kind hit us in the 6 s that met the room-rate bar (`S.noteRoomHit`, the kinds from
`S.roomHitters`), killed us, or hit us in the last 6 s before a death (`M.exploreOnDeath`, explorer on or off). A kind that
only stood beside it is not. The refusal is "not summoning <key>: <why>", echoed once a kind and ripple; `M._learnBrazierKey`
keeps an older, milder keyword. Nothing waits for the pull: the same tick goes on to the next door, and at the end of the
sweep the patrols run as without the boon. When they are spent, the held pause names every hard kind from the list, to
call by hand. State: `ataxiaTemp.mnemHardKinds`, keyed by the MAP's ripple (`M.run.ripple` comes late from the tracker); it ends at
the next ripple number, a new run (not a resume) and the confirmed run end. A death ends no run, so the marks outlive it.

**Never pull while unsafe** (`M._brazierUnsafe`, 008:243, 2026-12-04). A pull brings a denizen into our
room: a new fight. Each refusal is its owner's own predicate; no number in it is ours. In order:

| Refusal (the reason text) | Owner |
|---|---|
| "the escape owns the equilibrium: <why>" | `ataxia_escapeOwnsEq()` (009), the predicate every optional equilibrium spender asks: escape mode, a pull's hit due, a tumble or a retreat in flight, a queued last-stand shield, the player's ESCAPE waiting, DYING FAST, the panic floor with the shed ready |
| "the Magi kite is running (<phase>)" | `K.active()` (018): cast, out, away (healing next door), back, up, air, down |
| "a last stand holds" | `ataxiaBasher_lastStandLive()` (basher/001): the stand with its shield up |
| "a queued command comes first: <why>" | `ataxiaBasher_queueOwnedWhy()` (basher/001, review 2026-12-04): the prone-shield hold's stand and shield, a queued shield in its 4 s window, a pull chain, the phial tree, a dissect, the kite's step or cast, a compose; a touch would take their equilibrium first |
| "the player's ESCAPE is under way" | `S.outActive()` (009) |
| "a lock retreat waits to go back in" | `S._lockReturn` (009), for at most `S.LOCK_RETURN_MAX` (120 s) |
| "the player pressed HIT AND RUN for this room" | `S.hitRunForced()` (009) |
| "too hurt to pull: <why>" | `S._hitRunLadderWhy()` (009): the escape line or the panic floor, where the hit and run never goes back in and the basher's last stand shields (the lines of `ataxiaBasher_lastStandCritical`) |
| "the kite would not go back in: <why>" | `K.healthPermits()` (018: dying fast, or one attack of the last 30 s as big as our health), then `ataxiaBasher_blowMargin(K.HIT_MEMORY, true) == "exposed"` (two such attacks would kill): the Magi kite's own gate before it steps back in, read for every class |
| "the class cure goes first" | `ataxia_loadCureCommand()` (can(x)/003, review 2026-12-04): the prompt heartbeat's own query (it records nothing). It answers a command while three or more afflictions a random cure can take are up and the cure is usable; a pull would take the balance and equilibrium it needs. Also while FITNESS waits its second for a new asthma (v4.7.810) |

**The holds before the next fight, with the explorer off** (2026-12-04: a pull is an engagement). The
pick asks the explorer's own list, `M._engageHold("in a cleared room before the brazier pull")`, last,
after every gate above, so a Hot Springs cast and the holds' stall clocks start only when a pull would
otherwise go. With the explorer on the tick has asked the same list before it calls, and the pick does
not ask again. Each refusal is recorded like the others (`brazier` `hold`, "<caller>: <reason>"):

| Hold (the reason text) | Predicate |
|---|---|
| "the Hot Springs heal comes first: bloodboil cast (<why>)", then "...: the bloodboil's equilibrium comes back first" or "...: the heal is due; bloodboil waits, off equilibrium" | `M._hotSpringsBeforeStep(site)` (008:2332): a Magi with the boon casts bloodboil when `ataxiaBasher_magiHotSpringsHeal` says the heal is worth it, once per clear of a room, and waits at most 6 s for its equilibrium. The cast's decision record names the site "in a cleared room before the brazier pull" |
| "clot the bleed first (bleeding <n>; SSC clots above <line>)" (kind `bleed`, every wade) | `M._bleedHold()`: bleed at the clot line (30 to 100) or more and not stalled |
| "Haemophiliac: heal to <bar>% first (health <hp>%)" | `M._haemoHold()`: health under the bar (its bleed half is the row above) |
| "Haemophiliac: mana to 95% first, clotting spends it (mana <mp>%)" | `M._haemoHold()`: health is back, mana is not |
| "Last Word: denizens explode on death; heal to <bar>% first (health <hp>%)" | `M._lastWordHold()` |
| "<affix>: a kill can spawn an enemy; heal to <bar>% first (health <hp>%)" | `M._spawnHold()` (017) |
| "Death's Demise: cure the fractures first (<stacks>)" | `M._fractureHold()`: stalls out after 20 s with no stack cured, with its echo, and the pull goes |

The bar is 90, or the sip line that hidden health proves (`M._hpHoldBar`); the 90% holds stall out
after 20 s while health is hidden (`M._hpHoldWaits`). Left out of the list, because only the explorer
has them: a move of the sweep in flight (`explore.moving`) and the arrival settle (`explore.settling`;
with the explorer off the fought-room rule stands in for it); the swarm's tick (it runs only with the
explorer on, and the pick already refuses a swarm that is not idle).

**Who the holds speak for** (`M._holdVoice`, `M._holdEcho`, 008:2188, review 2026-12-04). The Hot
Springs cast echo and the three stall releases (Death's Demise, hidden health, and the bleed when the sweep
or the brazier asks; the swarm and the kite pass their own echo to `M._bleedHold`) say `[explore] ... moving
on` with the explorer on, as before, and `[brazier] ... the brazier pull` / `the brazier pull goes` with
it off. The hidden-health release is a `brazier` `release` record then (an `explore` `move on` record
with the explorer on), and a Hot Springs heal that is due but not cast is a `brazier` `hold` "no
bloodboil before the brazier pull".

**Under dementia with the explorer off** (the Dementia boon, Creville's Legacy; second review
2026-12-04). `MAP.current` is the dead-reckoning key, and only the explorer arms a step (`MAP.drArm`,
008:1809; 005's `MAP.drArrive` moves the reckoning only when armed), so every room is `dr:0,0` and a
room change cannot be seen. So every `gmcp.Room.Info` drops the fought-room stamp (`M._brazierNoteRoom`
with `MAP.drActive()`, 008:448). This fails closed: a look (`ql`) after the room cleared stops the pull
until the next fight there. A new fight ends the tried-room stamp, so one touch does not block the rooms
after it.

Not covered: the boon screen with the explorer off (`pausedAtBoon` is the explorer's). UNVERIFIED: a
stale `Char.Items` event of the old room and the new room's `gmcp.Room.Info` handled in one read could
stamp the new room with the old list; a GMCP capture of a move would settle it. Not yet seen in a wade.

Not fixed, reported by the 2026-12-04 review: the `BRAZIER` alias sends `clearqueue all;touch brazier`
(a `cq all` deletes a queued shield or move); the `M._expl*H` handler ids sit on the saved
`ataxia.mnemosyne`.

Tests: `src_new/tests/test_mnem_brazier.lua` (91 cases; the 2026-12-04 blocks run the real trigger 113,
the real `ataxiaBasher_tryAttack`, the real 009, 018 and basher/001 predicates, the real 008 and 017
holds, the explorer's real `gmcp.Room.Info`, "targets updated" and `sysLoadEvent` handlers, and under
dementia 005's real `gmcp.Room.Info` handler before 008's; each of 22 changes, 13 changes for the holds,
18 changes of the review fixes and 6 changes of the second review was broken back and a case failed.
The dementia case "a refused touch, then a new key learned in the next room" fails only when both the
refusal's and the fight's end of the tried room are taken out: with the explorer off every new key comes
from a fight).

- **Keyword** (`ataxiaTemp.mnemBrazierKey`): the head noun, lower case, of the first non-own denizen
  seen in a room with denizens (`M._learnBrazierKey`): the name is cut at its first comma and first
  " of ", then the last word is taken ("an acolyte of Life" -> `acolyte`; v4.7.508, because the
  plain last word gave `life` and the game refused it in every room). Re-learned from the summon
  line (`onBrazierSummon`, trigger 111). Cleared at run start, run end and ripple change. The
  ripple's boss (`M.run.boss`) is skipped (v4.7.509): the brazier cannot take a boss. The check is
  strict (`M._brazierIsBoss`, false when no boss is known), unlike `M._isBossName` for the chase.
- **Refused keyword** (v4.7.508): `I do not recognise anything called that here.` within 3 s of our
  send (`ataxiaTemp.mnemBrazierSentAt`) calls `M.onBrazierRefused` from the shared trigger
  `denizen_attacks_misc_lines/003_Target_Not_Here`. It drops the key and adds it to
  `ataxiaTemp.mnemBrazierBadKeys`, which `_learnBrazierKey` skips until the ripple changes. The send
  stamp is the gate because that line answers every targeted command.
- **Cooldown stamp** (`mnemBrazierAt`): set by the taxed line (trigger 112), not by the send. The
  ready line (trigger 113, `M.onBrazierReady`, v4.7.510) clears it, so the game line ends the
  cooldown; the 62 s count is the backstop (the stamps table above). It is also cleared at run start,
  never on a ripple change (the tattoo cooldown is game state).
- Lines and the UNCONFIRMED ones: `kb/mechanics/mnemosyne-affixes.md`, "Boon: Convocation".


---

## The funnel window owns its own clock (v4.7.282)

```
13:12:26.370  [swarm] in the funnel room -- fighting what follows (window 2s).
13:12:34      [swarm] trickle over (peak followers: 0) -- leaping our wall back in -> n.
```

**Peak followers: 0** -- nothing came, nothing was fought, and we stood in an empty room for eight
seconds of a two second window. Six seconds off every unproductive hit-and-run cycle.

Two faults:

1. **`S._enterFunnel` stamped `funnelAt` and scheduled nothing.** Every recovery state in `009`
   self-ticks on `RECOVER_TICK` -- eight call sites -- because v4.7.116 already learned that an
   event-driven tick starves in a quiet room. The funnel never got the same treatment. It does send
   a `ql`, which *usually* produces a room event and therefore a tick; with nothing following there
   is no combat, no arrival and no target change, so "usually" was the bug.
2. **`M._scheduleTick` is LAST-CALL-WINS.** It kills the pending timer and arms a new one, so even
   once the funnel branch computed `remain + 0.1`, another caller could push it out -- the explorer
   alone re-arms at 1.5s (the no-exit `ql`) and 3s (the told-zero hold). Chained, 2s becomes 8.

> **A shared single-slot timer where every caller assumes it owns the schedule cannot hold a
> deadline.**

Fixed with a DEDICATED `S._funnelT` -- armed at birth in `_enterFunnel`, re-armed whenever combat
refreshes the window, killed in `S.reset` -- rather than changing tick semantics globally to
"earliest wins", which would let an early tick undercut every deliberate deferral in the explorer
(the told-zero hold, the arrival settle, the no-exit `ql`). `_exploreTick` still re-decides
everything when it fires; the timer only guarantees that it fires.

**Note the two windows**: `FOLLOW_WINDOW` is 2s, `WALL_WINDOW` is 8s (behind our own icewall,
leakers trickle slower). An 8s wait in wall mode is correct, not this bug.

**Back in early behind our wall (v4.7.796, `S._funnelEarly`, `S._funnelWholeWhy`, `S._funnelLook`).** 19 of the 26 windows of 8 s in the wade
2026-12-21_094634 had no follower, and all 7 followers came within 1.1 s (OURS, UNCHECKED). So the funnel looks at 2 s (`S.FUNNEL_EARLY_AT`)
and then each half second, and goes back in when no denizen is here, balance and equilibrium are up, nothing is left to cure, we do not bleed,
and health is at least 85%, at least the escape line plus one round of the room we left (`S._roomRound`), and at least the need that
`S._beginReenter` applies itself (`S._reenterPct`: the room's round bar `mnemRoundNeed`, and on ice the tumble's price). When only health is
missing it sips. `S._beginReenter` keeps every gate of its own. Decision row: `back in early`, with the sum.

The whole 8 s stay: under Haemophiliac, Dreambound or Dreamcursed; on the last life, or when our lives are not known; when the swarm followed a retreat; when a kind in that
room is known to chase (`S.chases`); when the kinds or one round are not known; while health is hidden. The short windows (2 s, and 1.5 s when
every kind stays) are as they were. Since v4.7.846 each such window has a row with its reason (`S._funnelSayWhole`: `hold`, "the whole 8 s next door: ...").

**All of them followed us and died here (v4.7.846, `S._funnelDeath`, `S._funnelAllDead`).** The slain lines in the funnel room are counted by kind. When every
denizen that stood in the room we left (`hr.kinds`, or `S.entrySnap` without a cycle) has died here, the window is 0 and `S._beginReenter` ends the cycle as for
an emptied room (`S._hitRunDone`). OURS, 2026-12-23 17:23: the third of three died at 17:23:35.4, and 5.6 s later we leaped back into an empty room. By kind
and not by the basher's target, which was another spider than the one that died. A stranger, a nightmare or a kill in another room counts for nobody.

## After a tower death (2026-12-14, `mnemosyne/023_After_Death.lua`)

**Curing after ANY rebirth (v4.7.823, `ataxia_curingAfterRebirth`).** LEVI sends `curing off` at 0 health. With each vitals: alive, curing paused, and the pause is our own
(`ataxiaTemp.curingOffSeen.ours`) -> `curing on`, again after 3 s when no answer came. It counts outside the tower too: the last death of a wade lets us rise in our city with a text
that trigger 319 does not know. While the check after a tower rebirth is open (part 1 below), that one decides (it spares only a pause made after the death). A pause that the player or another system made stays here.

A death with lives left puts us in "Wading the Mnemosyne", the room above the ripple's start room, about 0.3 s after the slain line ("You have 1 life remaining."). Three rules,
all inside the tower only, all on session state:

- **Curing comes back on.** The normal rebirth lines turn it on (trigger 319); the tower prints none of them. On 2026-12-10 curing was paused at
  17:35:55.596, we died at 17:36:11.931, were reborn with 8,683 health, and died 44 s later with no denizen near: no cure was sent for
  depression, masochism and the rest. `ataxiaBasher_onDeath` now starts a 2 s timer (also with the basher off); when it ends and we
  have health, are in the tower and are paused: `curing on`, the banner `CURING WAS OFF - TURNED ON` and one line. Not when the pause line came
  after the death: that pause is the player's. Our own `curing off` at 0 health (`update_stuff/004`) is undone: its sends are counted, each
  covers one answer within 5 s (1.5 s until v4.7.823; one death gave 5 to 8 answers in our logs), and "Curing activated." ends them. While a SURVEY asks whether
  we left (`ataxiaTemp.mnemLeftTimer`) it asks again each second, 15 times at most; with the climb paused (`M.run.paused`, WADE STILL) it stops.
  The death's room and time come from its first slain line. A new death is told from the same one by the room, by a Righteous Fire
  save after the line (`S._rfAt`), or by the end of the last death's check: not by 5 s alone.
- **CURING IS OFF, and we fall.** While we are paused in the tower and health falls 20 points of the maximum in 6 s: a banner and a line, each
  3 s. It sends nothing. It reads the health of the safeties (`ataxiaBasher_safeHp`: the estimate while recklessness or Bravado hides
  ours, minus a numbness debt), and the samples start again when the estimate begins or ends, and (2026-12-21) when the maximum health changes: at a wade entry 20494 of 9425, then 20494 of 20494, was "a fall of 117%". In that death it would have come at 17:35:59.11, 12.8 s before the end.
- **The death room.** (The numbers here are those with `mnem explore afterdeath off`; on, the default since v4.7.801, see "The hold covers them" below.) The first attack in the room of a death less than 120 s ago, with the explorer OFF and 5 or more denizens there, waits once,
  3 s at most, with `DEATH ROOM - 6 DENIZENS - GO BACK east`. On 2026-12-14 we leapt back by hand 29 s after a death; balance came back 1.0 s after
  the landing, the bite took 2.8 s of it, and 11,689 damage came in that time. The question stands in `ataxiaBasher_assembleAttack` above the
  diagnose wait, so the flee, the shield, the escapes, the wand of reflection and the Magi reflection go on in the hold, and so do the bloodshield and the card
  layer's Maran (20%) and Morimbuul (bound); no other card (one picked before the hold and not sent goes after it). No DIAGNOSE of the round goes out
  in the hold or in the round that ends it, so a DIAGNOSE adds no wait to the 3 s. The bash key pressed in the hold attacks at once. Judged once for each room of the death, at
  the first attack there; then the fight is the player's. An attack with the explorer on is that first attack: its escape ladder decides, and
  no hold starts when it goes off later. Until the room's own denizen list is here (`ataxiaTemp.denizensRoom`) the attack waits and nothing is
  judged, 1 s at most; with no list by then it attacks and no hold follows. The room is forgotten when the ripple changes and when we leave the tower. It helps only a player who leaves within about 2 s: NOT proven to save that death.

Tests: `src_new/tests/test_after_death_2026_12_14.lua`. Live checks 122 and 123. Two reviews of the first version (2026-12-14) found the hold
above the rescues, the stale denizen list and the raw health; each point has its test there.

- **Killed by the ripple's boss alone: 20 s, not 120 (v4.7.833, `PAUSE_BOSS`).** The pause is for denizens that must go back; a boss alone only heals in it (0.2% a second, OURS). No waiting for the
  room below either. An own length (`mnem explore afterdeath <seconds>`) stays.
- **The death's room can be the rebirth's room.** At the first death of 2026-12-15 (11:56:25) the rebirth's Room.Info (67405, the room above the start)
  came at .825, before "You have slain yourself." at .826 (`src_new/tests/replay/scenarios/2026-12-15_115625.lua`), so the first signal, and
  the hold's room, was the rebirth's room, not the dead end 69056 nor the dwarves' room 69024. Not changed with the setting off; with it on the
  hold covers the rooms below, and the rebirth's room is taken out of them once the rebirth is seen.
- **After a death: a pause, then the sweep comes back (2026-12-17; ON by default since v4.7.801; `mnem explore afterdeath on|off|<seconds>`).**
  The maintainer, 2026-12-21: "it should pause for a period of time to allow the ripple mobs to reset back to their positions and stop
  chasing." (His ruling of 2026-12-17 had it off.) `ataxia.settings.mnemAfterDeath`: only `false` is off, so a save with no setting is on;
  `mnem status` and `mnem explore status` say which, and what a running wait waits for. Part 4 of 023:
  - **The pause** (`ataxia_afterDeathPause`): 120 s from the rebirth, in the rebirth's room ("Wading the Mnemosyne", one exit down), BESIDE the
    gates below, not after them. 120 is a judgement: **no reset time is known** (`kb/mechanics/denizen-chase.md`, "After a death"). Under Sanctioned
    Wade (a stack of font weaken each 30 s, in that room too) 45 s at most. `mnem explore on` goes at once; the rooms of the death come
    last then too.
  - **The look down** (`lookBelow`): when the pause is over and the gates pass, one `glance down` (008 `M._glanceStart` with a function as its
    `look`). Denizens in the start room: 30 s more and another look, 3 times at most (once under Sanctioned Wade), then we go: some live there.
    It waits for balance and equilibrium (5 s at most). A glance that gives nothing is sent once more; then, or with none possible, we go. The `explore restart` row says what the look showed: the data for a better number.
  - **The rooms of the death** (`ataxia_deathRooms`, at the confirmed death): the room of the death, every room where an attack hit us in
    the 30 s before it (`ataxiaTemp.attackHits`, the game's room number), and the room the last panic of this ripple fled
    (`ataxiaTemp.mnemPanicFrom.num`) if that panic came in the same 30 s (its `at`; the record is cleared by `M.onRippleReset` and on
    leaving the tower). The rebirth's room is dropped at the rebirth check (part 1), and so is the death's own room when it IS the
    rebirth's (the live order of 11:56:25), so a hand attack in the rebirth's room does not spend the hold (review of 0103825a4).
    A second death in the same ripple within 600 s keeps the rooms of the first.
  - **The hold covers them** (read again at each attack: the setting turned off makes it the old hold at once), with ONE denizen or more (not 5), for 600 s (not 120) or the rest of the ripple, once for each ROOM of the death (v4.7.801: one denizen next door used up the hold of the room that killed us),
    3 s at most, only with the explorer off; its box line says `DEATH ROOM - 4 DENIZENS - GO BACK <dir>`, its text "you were hit here or
    fled from here before your death" in a room that is not the death's, and it writes a `bash hold` decision row. The second death of
    2026-12-15 (4 dwarves, the room next to the first death, 143 s later) would have been held.
  - **The sweep starts again** when the explorer was ON at the death (008 `M.exploreOnDeath` calls `ataxia_afterDeathWatch` after
    `_exploreStop("slain")`). Each second, the pause + 180 s at most (300 s; the extra looks come on top): it waits while we are dead or the rebirth check runs, takes the rebirth's room,
    then waits for curing (not paused), no fight (no denizen in the room, no `Health lost:` line here and no attack round of ours,
    `queue addclearfull ...`, in the last 5 s: trigger 351 and a `sysDataSendRequest` handler stamp them, with the basher on or off),
    the swarm's own end of a recovery (`S._recoverHealed`: `recoverAt` 95%, cured, no bleed hold) and 80% mana (ASSUMED; the sweep has
    no mana gate of its own; a mana that is not known yet waits too, and the hit and attack stamps of the death's own fight are cleared at the death and when we leave the tower). A restart that gives up says what it last waited for.
    **A hidden affliction alone: LEVI asks** (2026-12-24). The explorer and the basher are off after a death, so 009 `S._askHidden` called the
    decision "played by hand" and nobody sent the DIAGNOSE that ends such a hold. Each look of the wait now asks (`S._askHidden(..., true)`): only when the
    hidden count is the one affliction left and our health meets the recovery's line, one DIAGNOSE per 10 s, none while the bleed hold holds. The wait names what holds it, `not cured: unknown(1)`.
    OURS, 2026-12-23 13:43:28.190 (Serpent, v4.7.829): the venom's confusion line 2 ms after the rebirth, 300 s at full health, then no restart; it went on by hand
    6 min 38 s after the end of the pause. The one such rebirth of 7 in the raw records.
    Then the rooms of the death become rooms that panicked us twice (`ataxiaTemp.mnemPanicRooms` = 2, 008 `M._panicHeld`: every other
    door and backtrack target first, those rooms only when nothing else is left), and it calls `M.exploreOn()`, the same as `mnem explore
    on`: no other command.
    **The way down is taken although it is walked** (008 `M._nextExploreStep`, v4.7.801): the rebirth's room is the holding room we came down from, and
    `unexploredExits` drops a walked door, so before that a sweep started there said ON and `grid swept` and stood (live 2026-12-17 09:51:42 and
    2026-12-07 09:51:22; `docs/reviews/rca-after-death-sweep-2026-12-21.md`). `wayDown` says no while the room prints "There are no obvious exits.":
    between two ripples it is the SAME room (one number for a whole climb), and the sweep must stay in its pause until GO. A start room of lava
    (live 2026-12-14 14:17:32) is entered through the lava crossing's gate (health, cures): it is the only door. It does not start when the player types `mnem explore off`, moves out of the rebirth's room (not judged by the number under dementia), turns the setting off, starts the sweep
    himself (no line), pauses the climb, a new ripple comes, or the time is over; one line at the death, one at the start of the pause, one for each extra look, one at the end. With the
    explorer off at the death nothing starts (the player was fighting by hand); the hold above still covers him.
  - **The doors that we walked before get a look again** for the rest of the ripple (v4.7.860, below ripple 50): "After a death of ours the sweep looks through the doors that it walked before, too", above.
    It does not need the restart: a sweep that the player starts by hand looks too (the death of 12:38:11 on 2026-12-23 came after such a start).
  - **A second death in the pause** starts the pause and the time limit again (`ataxia_afterDeathAgain`).
  - **Under dementia** the rebirth is the origin of the dead reckoning again (`MAP.drResetPos` in the rebirth check), or the sweep would count the
    walked doors of the death's cell as its own and leave a part of the grid unwalked (simulated in the review, not seen live).
  - **Not covered:** under dementia only the cell of the death itself is held, not the other rooms that hit us; the pull rule
    of the plan (enter a room of the death only by a pull) is not built: the sweep's own fitness gate (`returnAt`) applies.
    **While the only door is lava and its gate is closed** `M._wayDownWaits` says why and looks again each 1.5 s. After 60 s it goes at 90% health
    or more, cured, when only a hidden number (Bravado) or a need over 100% is in the way. No step at all while a slain line is judged
    (`ataxiaTemp.rfDeathHold`, 009 `S.deathHold`).
    **The holding room's exits line** ("You see a single exit leading down.") is the proof of where we stand (005): no planar edge into that room is
    kept, so a step that died with us does not count the door of the death room as walked. Under dementia, within 5 s of the slain line, the reckoning goes to
    the origin before the line is written, and `MAP.drLeft` keeps the cell of the death, which comes last. The new sweep has its two lava crossings again.
  Tests: `src_new/tests/test_after_death_2026_12_14.lua` ("after a death the sweep comes back"), `src_new/tests/test_mnemosyne.lua` (the
  008 call and the command), `test_after_death_sweep_2026_12_21.lua` (death, pause and walk on the real explorer and map), `test_restart_asks_2026_12_24.lua` (the DIAGNOSE). Live checks 451 to 453, 837 and 934.

- **No walk back after a tower death (2026-12-15).** `ataxiaBasher_onDeath` walked to "the room before" two seconds after any death
  (`mmp.previousroom`). In the tower that is the fight: "Moving to safe room (v69024)" after the second death of ripple 52 named the room
  of four robed dwarves, and "v69087" after the third the room of two; the mapper knew no path either time. In the tower the rebirth's
  room (above the start room, which is not safe) is the safe room (no hit in 2 and 10 minutes of waiting there), so there is no walk, and a decision row says why. The
  mapper is un-paused 2 s after the death as before (the walk's timer did that).
- **"You have slain yourself." is a death (2026-12-15).** Our own salve killed us at the first death of ripple 52 (the tender-salve rule,
  `.claude/projects/curing/README.md`). Triggers 407 and mnemosyne/007 matched only "You have been slain by", so that death started none of
  the rules above, the explorer went on ("landing and resuming"), and trigger 401 called "Slain yourself" to the party. Both death
  triggers take the line now (killer "yourself"); 401 and 144 skip it. Tests: `src_new/tests/test_self_slain_2026_12_15.lua`.

### The three Roll Hide tumbles of ripple 52 (2026-12-15): a verdict, nothing built

One robed dwarf to a room at the start, about 95,000 health each, and they walk and gather (`kb/mechanics/mnemosyne-affixes.md`,
"Tenderised Flesh: every salve hurts").
- **First death, 11:56:14.67, DYING FAST at 67%, one dwarf at 66% here.** Our rate on her was 32,755 in 5.1 s, so about 10 s to the kill.
  Her damage without our salves about 1,270 a second, with them about 1,770; our healing about 930. Staying without the salve pain
  ends the kill at roughly 5,000 to 7,600 health (30 to 46%); with it, near 0. The tumble s (the only door, unexplored) took 6.2 s of
  balance and landed beside a fresh dwarf at 100% (about 15 s to kill): about 21 s against one dwarf instead of 10. Worse.
- **Second death, 11:58:49.55, DYING FAST at 82%, four dwarves.** The tumble se went at once (11:58:49.687) and landed in the empty dead
  end 69056; we were at 100% at 11:58:56.3. It worked. `queue addclear free nw`, sent three times with no decision row of ours
  (11:58:54.320, 55.631, 57.208), ran when the 7.8 s of balance came back (57.372) and took us back into the four; the panic was then
  refused by its 10 s cooldown ("the last panic was 7.8s ago"). Dead in 1.98 s. (Fixed 2026-12-17: no cooldown back in the room
  the last panic fled, `S._backInPanicRoom`, above under "Roll Hide panic".)
- **Third death, 12:09:41.49, DYING FAST at 70%, one dwarf at 83% here (dead end, one door).** The tumble s landed beside two dwarves:
  8,037 in one packet. Staying: about 12 s to kill her. Worse to leave.
- **Count:** with ONE denizen here, both tumbles (and the three of the water elemental deaths of the same morning, v4.7.690) landed beside
  more of its kind; with four, the one tumble found an empty room. What a stay would have done is not in any log (a replay judges the
  decision, not the fight after it). The candidate rule, for the maintainer because it narrows his "Roll Hide first for a dying-fast
  retreat" (2026-11-30): a DYING FAST shed (not the panic floor) against exactly one denizen waits while its kill is nearer than the
  panic line. Not built.

## The fly-kite that becomes the hover (v4.7.830)

Only a kite that the game shows in the air (`kiteUp`: `S._gmcpFlying()` or `S.flightConfirmed`) becomes the hover in place (`S._convertToHover`). A kite on the ground takes the normal
ladder (`S._beginEscape`): it flies at once, or leaves on foot, and asks first about a web, a fire, a queued shield and the escape bound. Before, "staying airborne" sent nothing and the first look
came 2 s later. The first build of this release flew from inside the conversion and skipped those questions: `docs/reviews/rca-ground-kite-2026-12-23.md`. Why a kite can stand on the ground, with the numbers: `kb/mechanics/flight-in-the-tower.md`.

## The way out, corrected from one wade (v4.7.846)

All of it is OURS: the Serpent wade of 2026-12-23 (raw record `2026-12-23_142055`, ripples 1 to 54, about 30,800 health, Roll Hide and Acrobat held). Two readers
found each case, a third read it again in the raw record. Tests: `test_escape_answers_2026_12_24.lua`, `test_explorer_downtime_2026_12_14.lua`.

| What happened | What it cost | The rule now (`mnemosyne/009` where nothing else is named) |
|---|---|---|
| **Our hit killed the last one, and the tumble queued behind it ran all the same.** 26 of 160 tumbles left an empty room; in 23 the kill came 0.74 to 4.8 s before the tumble | 8.3 s of balance each, about 120 s with the stays of v4.7.842 already counted | `S._emptyLook`: 0.15 s after the prompt that shows nobody (a nightmare can form 36 ms after the slain line) the queue is cleared and the sweep goes on here; the one retreat stays ours. Not for a wall pull, nor in lava, nor once the tumble began. A clear that comes too late clears again where the tumble lands (`S._emptyBackLate`) |
| **A sweep step that the game refused** ("Now now, don't be so hasty!", 10 times; "[System]: Your queue is full.", 4 times) | 59 s: each waited out the 5 s move timeout | `008` `M._stepQueueLine`: the tick decides again after 0.5 s, or when the balance is back. The refusal comes at the 4th step within 0.86 to 0.98 s; about 77 other runs of 4 steps in a second went through |
| **DYING FAST while a walk out still waited for the hit's balance** (17:11:49, 85%; prone; the walk went at 53%, all three followed, the panic at 19%) | the lowest health of that ripple | `S._walkToTumble`: with Roll Hide and Acrobat the waiting walk becomes the tumble, with no hit in front, once a cycle. Without Acrobat the tumble keeps us 4 s in the room, so the walk stays |
| **An alarm that was only held started the 2 s clock of an emergency**, and that clock refused the panic where the walk landed, at 42% and at 24% | two alarms in 0.5 s | the third value of `S.hitRunOwnsAlarm`: held is not started |
| **Dragged out of the air** (17:35:25, an elite Quisalis assassin): the second fly still waited and ran; "the room is clear -- healing here" twice, on the empty list of the sky; the one retreat was spent | two garrotes, 11,371 health | `S.onDraggedDown`: `cq all`, one `ql`, no decision on the sky's list until the room's own is in or 1.5 s are over (`S._skyList`), and the drag opens the one retreat once a ripple (`S._draggedBack`), because the hover never took us away |
| **The way out led to the room where we had left a hard hitter alive** 15 s before (17:35:30, 44% health) | we landed beside it with 8.3 s of balance to wait | `S._stayedLately`: another cleared room first; with none, a healthy cycle does not start, and one that is dying fast goes there all the same. `S._leftHereNow` keeps the record true on each prompt that we stand in such a room; it ends after 120 s |
| **A stun or a web ate the step out** (8 times: the queue ran the direction itself, the next line refused it) | 0.5 to 1.2 s each | `S.onMoveLine`: it goes again on "You are no longer stunned." or "You have writhed free of your ...", at most `S.GRAVE_RESENDS` (6) times in a row |
| **The step out went twice** (2026-12-24 20:07:45: the old queue's `s` ran into a stun 0.09 s before our leap was added; the freeing line sent the leap again, both ran) | one room too far; 1 of 29 eaten steps in 13 raw records (OURS) | `S.onMoveLine`: "Added LVMOVE to your ... queue" marks the watch (`w.waits`) until the queue runs it. While it waits, a direction that runs or is eaten is the old queue's, and nothing is sent. An entry that is lost after that line is found by the watch, 1 s after we can move |
| **The ride home waited behind another escape's clock** (wade 213, ripple 47: Homebound held, the rune laid, 6% health) | the death | `S._maybeSeclusion` is asked on each prompt, not behind the 2 s. Since the review `S._maybePanic` asks it too, because the basher's danger level and the tick start a tumble before `S.onVitals` has its turn; a tumble that a rate alarm queued and that still waits for the balance gives way to the ride at the panic floor (`S._rideNotTumble`); while the ride is under way (`S.rideInFlight`) `S.panicFirst`, `S.disengage`, `S._emptyBackLate` and `S._takeBackLate` send no `cq all` |

**Not covered:** the live game (live checks 885 to 890). The names of the rules in the decision log: `stay` (step out), `tumble out` (walk out), `hold` (escape, step out), `retreat anyway` with DRAGGED DOWN,
`resend move`.

## A refusal starts no clock, and a landed escape lets go (v4.7.847)

All of it is OURS: decision logs of 2026-12-15 to -23, each finding read by one reader and checked by a second. Test: `test_escape_clock_2026_12_24.lua`. All in `mnemosyne/009`.

| What happened | The rule now |
|---|---|
| **"NOT leaving: ..." started the 2 s emergency clock**, and the next alarm was held at much lower health: 20 of 152 clocks cost 10 or more points of health while held, 10 of them with a way out within 3 s. 2026-12-22 09:28:13.855 refused at 38%, alarms at 44, 40 and 30% held, the leap at 15.866. None of the three deaths first named for it was caused by it | `S.onVitals` and `S.onTick` give the old stamp back where this call sent nothing and tore nothing down: a block (`S._retreatBlock`), an escape that owns the moment (`S._escapeOwns`), no escape wanted. "No route out" keeps the clock: `S.reset` has sent `cq all` by then (v4.7.314). Such a refusal is asked on each prompt, so its row is written once a second (`S._rowDue`) |
| **One round of the denizens was priced at 2 s**, but from ripple 50 they attack every 1.5 s: a tumble of 5.5 s is 4 rounds there, not 3 | `S.roundSec()`: the smaller of 2 s and `ataxiaMobs.beat(ripple)`, 2 with no ripple or no table, so a price can only rise. Two readers: the way back in by a tumble (`S._tumbleInWhy`) and the Serpent's pull hit (`basher/002` `knownRoundPct`). Never the table's 2.5 to 3.0 s below ripple 25: our medians there are 2.1 to 2.5 s |
| **"Fully recovered (100%)", and up again at once**: the watchdog still fires in the first seconds of a hover, so its 8 s memory was younger than the escape. 11 take-offs at 99 to 100% within 1.6 s, 3.7 s each (2026-12-23 12:25:36.454 and 36.526) | `S._recoverEndHolds(true)` clears `S._dyingFastAt` and `ataxiaTemp.dyingFastReal`, not in lava. Beside a denizen a real alarm is back on the next prompt: `S._noteRate` stamps while the 5 s window is extreme |
| **An escape that had landed owned the next room for the rest of its 8 s**: 2026-12-23 14:11:52.233 the leap, the boss beside us at 52.935, held at 55.040 (55%) and 57.192 (45%) | `S._landedInCompany`: from 2 s after the start, with a denizen on this room's OWN list, it owns nothing. A leap in the queue and a quiet room keep it. Landed among denizens through a last-resort door it starts no recovery either (a recovery asks no way out for 2 s: the ride home went at 3.0 s, not at 1.6 s); the player's own ESCAPE does |

**Why not simply at the landing.** In a quiet room the rate of the room we left, and both arms out, still say "leave", and the ownership is what keeps us there: with a plain end in `S._noteLanding` the test left a quiet room
at 30% health through the next door. And `S.disengage` starts no clock, so in the first 2 s the next prompt would have sent a second escape.

**What each reader of `S._escapeOwns` protects.** `S.onVitals` (the ladder, and the dying-fast tumble), `S.onTick` and `S.panicFirst`: no second escape over ours. `S._outLeave` and `S._outTick`: the player's ESCAPE uses the one under way.
`ataxiaBasher_safeStandBegin` (`basher/001`): no shield, with its `cq all`, over a queued leap. None of them needs it once we stand in another room with a denizen.

**The tick reads a landing before the ladder.** An escape that landed (state `pulling`, another room) goes to the funnel or heals at once, also at the escape line. Before, the ladder answered "false" in the first 2 s, so the sweep got the tick,
and "true" after that, and nobody healed. In a quiet funnel room the hover does not go while the escape still owns the moment: we heal on the ground.

**Not covered:** the live game. `S._standsIn` still counts its own rounds (3, and 2 more for a tumble without Acrobat, "a blow each 2 s"): they were measured in blows, not in seconds, in a wade to ripple 54.
Measured again for ripples 50 to 76 (2026-12-24, OURS, UNCHECKED, 11 raw records): in the 6 s after a hard hit (4 rounds of 1.5 s) a stay beside one cost 0.78 rounds (median), 2.10 (worst twentieth), 3.31 at most, over 3 in 1 of 47;
beside two 1.00, 2.86 and 3.06, over 4 in 0 of 37. Stays that we broke off are not in it. So the rule counts no round more there.

## The first swing carries the way out (v4.7.848)

The numbers, the death and the ideas not built are in `kb/mechanics/deadly-rooms.md`. All in `mnemosyne/009` but the call in `basher/001`. Tests: `test_first_swing_2026_12_24.lua`, replay scenario `2026-12-23_134328`.

| What happened | The rule now |
|---|---|
| **The tick decided the pull 0.5 s after the arrival, the first attack had gone out after 7 ms**, so the pull hit a second time before its step: 3.3 s in the room instead of 1.5 | `S._arrivalPull` in `S.onVitals`: once a visit, in its first second (`ARRIVAL_LOOK`), idle, on this room's own list, with nothing that refuses a hit and run, and with a way back known. The pull itself is `S._maybePull`, the same code that the tick calls |
| **The way back in ended at the tick too**, so its first swing had no step behind it (67 of 67, 115 of 119) | `S._landBackIn`, on the first prompt that has the room's own list. A cycle that ended there is decided afresh |
| **Our vitals do not always come between the room and the first attack** (26 of 72) | `S.firstLook`, asked by `attackRound` (`basher/001`) before the round is built, below the danger level: the same questions, once a visit. When the step went without a hit, there is no round ("the swarm leaves without a hit") |
| **A deadly room below ripple 20 was no hit and run** (2026-12-23 13:43:23, ripple 19) | `S._knownDeadly`: 145% of our maximum in 10 s by the known blows of who stands here, at every ripple. A reason of `S._hitRunWhy` behind the big hit and the room rate and before the count; `S._standsIn` is asked first; not with the ripple's boss here, not for the alarm, not with `swarm.leaveRate 0`. Next door `S._hitRunStill` asks it by the kinds that stood there |
| **The pull remembered the last room's target** when it was decided before the basher had picked | `S.decorate` writes the target that the swing really hits into the pull's snapshot, so a chip on it counts as progress. With no health read yet it stands at 100% |
| **No rider while a pull's hit is the next round**, and now the pull starts first: Death Stare would never go in a crowd that is pulled at each visit (found by the review) | `ataxiaBasher_pullHitRider` (`basher/001`): the blow on the room IS the pull's hit. Death Stare always; the belch (not within 60 s in a room where our own gas lies, `ataxiaBasher_ownGasHere`: a refusal would cost the whole trip; the 60 s are ASSUMED) and the deepfreeze (3.40 s) when `S.hitMayCost` says that their seconds leave us above the escape line. Only with balance and equilibrium up. The card, Nicator, the soulstorm and the bloodshield hit nobody and wait. The way back in does not repeat it |
| **A tumble without Acrobat stays 4 s in the room that we leave because it is deadly** | `S._outTumbles`: from a known-deadly room we walk. The reasons to get away (no hit, dying fast, a lock, Prey, a swarm that followed, a summoner, hidden health) still tumble |
| **The cycle of a deadly crowd** lost the pull's wall and its 8 s behind it, because its reason was no longer the count | `countOnly` holds for a crowd that is known to be deadly. The one-retreat rule does not stop such a cycle (a deadly room is left again, v4.7.833) |

**Roll Hide and a boss alone with us: the step first (v4.7.848).** `S._bossStepFirst(kinds)`: Roll Hide without Acrobat, the ripple's boss alone, no Prey, he has not followed us in this ripple (`ataxiaTemp.mnemBossFollows`) nor summoned us back (`mnemSummoner`), and `S.chases`
does not know his kind as a follower. Then the way out is a step: a tumble without Acrobat stays 4 s beside him, and a boss came along on 4 of 32 first ways out without a tumble (OURS, raw wade records; after he had done it once, 11 of 11).
**It chooses the verb only**: `S._shedCmd`, `S.moveVerb`, `S._standsIn` and `S._outTumbles` (after the summoner, before the other reasons) read it, or `S._rollTumbles`. `S._shedsPursuers` and every other reader still count the boon as held, so no way out is taken away.
Ice and legs that are out keep the tumble. Our own wall on the door: the panic tumbles through it, the ladder leaps over it.
**One step for each room.** The step's record says `bossStep`, and `S._noteLanding` then keeps `mnemWalkedOut` for an escape too (`boss = true`, he is the one who is left there). While that record names the room we stand in, `S._bossStepFirst` is false: whoever is beside us there gets the tumble, soon or late.
It is read from the landing itself, because the basher asks before `S._checkPursuit`, and with the explorer off nothing calls that. The panic's 10 s pause belongs to a tumble, so it does not hold after a step (`S._afterPanicStep`), nor does the recovery that the step began.
**Who came after us does not close the last way out** (v4.7.855, `S._stayedIn(room, true)`, asked by `S._deadlyRest` only). The record of who we left behind (`ataxiaTemp.mnemLeftRooms`) keeps a denizen until it dies or we stand in
that room again. One that walked after us and went away again still closed the first door: on 2026-12-22 at 09:28:15 that refused the last tumble, at 30% health with three beside us. Now `T.seen` holds the last room in which a proven list
showed each of them, and for the way out of a room that kills us those seen elsewhere since do not count: one perhaps there is better than three here. **Each other door is judged as before**, because a denizen goes home (2026-12-23 17:24:31, a zombie
that came after us and was back in its room when we were). All count, also for the last way out: under a list that is not this room's, in dementia (made-up room keys), where a nightmare formed (`rec.spawned`), and while a summoner is known, whom the record leaves out.
The first cut let this rule speak for every door (`S._leftAlive`, `S._exitRank`, `S._stayedLately`) too: two reviews found five ways into a room with a known live denizen.

**He came along, so the room behind us is empty** (`S._cameAlong(room)`): each rule that refuses the way back asks it first (`S._isUTurn`, `S._fledDeadly`, `S._deadlyDoorNo`, `S._leftAlive`). They were made for a tumble, after which he is still in there; in a room with one door they left us beside him. Only for a step from a boss alone; a pull's walk from others keeps its rules.
OPEN: changes 394 (2026-07-02) say "Boons that lose trackers and similar no longer work on bosses.", but name no boon, and in our records no boss followed a tumble (two tumbles only): live check 908. If a tumble does not lose him, the step and then the tumble cost up to 7 s more beside him than the tumble alone (the simulator).
**Before you change a way out, run `tools/escape_matrix.py`** (5 to 40 s): it asks the version on main and yours in 21,504 states and 896 sequences (256 of them with a boss who summons us back), and fails when a way out is lost. `--trace soon,xoff` prints one sequence line by line. After a push name an older `--base`. Why: `docs/reviews/rca-lone-boss-848-2026-12-24.md`.

**Why a room with no way back is not written off at the arrival.** `S._maybePull` marks a room without a route (`S.noTactics`); at the arrival the exits can still be on their way. So `S._arrivalPull` asks
`S._backDir` first and leaves such a room to the tick.

**A fly that never took (OURS, 2026-12-19 16:45:36).** After 10 s with no proof of flight LEVI said "retreating on foot" and sent the same FLY again. Now that room gets no hover for `S.FLY_RETRY_AFTER` (10 s), but only while a
retreat on foot can go (`S._footGoes`: a door, and nothing that blocks it, asked with no door named, because the ladder may take the cleared door instead). The player's ESCAPE asks its SAFE door in place of that (`S._canHover(quiet, foot)`): with no door the FLY is the only way out and stays. The boiling lava's ripple clears it.

## One more swing, the aimed way in, the spent budget and the corrupted priest (v4.7.849)

The numbers and the death behind them: `kb/mechanics/deadly-rooms.md`, "What a visit costs". All in `mnemosyne/009`. Tests: `test_hit_and_run_2026_12_01.lua` (the second swing; "the budget, the aim and the hard blows ..."),
`test_funnel_and_swing_2026_12_24.lua` (a target that is missing), `test_first_swing_2026_12_24.lua` (summoned back), `test_hit_and_run_count_2026_12_14.lua` (the command). Live checks 911 to 913.

**One more swing before the tumble out** (`S._againWhy`, `S._againArm`, `S._againNow`, `S._againLate`). The rule of 2026-12-01 was one hit for each way in. With Roll Hide and Acrobat the tumble out takes 8.3 s of balance, so a garrote of 1.1 s cost 10.3 s.
The game's own `Balance used:` line starts it: 0.5 s before that balance is back we look at our health, and put `stand/<the hit>/stand/tumble <back>` in place of the waiting tumble. Asked again after each swing, up to 3 more (`mnem swarm hitrun again <n>`).
It needs the game's balance times (`CONFIG SEEBALANCES ON`, by `aconfig seebalances on`): with them off there is no such line and no second swing, and `mnem swarm hitrun` says so. A line of the swing before the pull can come after our round went out (38 of 231 such rounds, OURS): then the game says `... was added to your balance queue.`
and the look is taken back (`S.onHitWaits`, trigger 001). On the way in the line can come before the room's message (20 of 455): `S._hitRunArrived` starts the look then (`hr.usedEarly`).
Only when the step that waits is a tumble that costs more than two swings, at 80% health or more, with the blow of each one in there known, and when the rounds until we are out leave us above the escape line. Never: the player's ESCAPE or another escape under way, the basher off or paused, the boss, our last life, Bravado or hidden health, dying fast, a lock forming, Prey,
a room known to be deadly, a next blow that kills, lava, stunned or bound, nobody left. The reason goes into the decision log (`hold`, skip `hit again`). A line that comes after the tumble began is taken out of the queue again (`S._againLate`).
A walk or a leap out gets no second swing: it costs no balance, and there the followers are the plan.

**The way in carries the hit at whoever is in there** (`S._hitRunAim`, `reaim`). Until now it carried the last cycle's hit only at the last cycle's target; when he was dead, or the basher had turned to another one, we walked in with nothing queued. The order: the basher's target, when we saw him in there; the last target;
the choice of `basher/023`, a spawned one first. `hr.seen` and `hr.names` are renewed on each prompt in that room. With no hit of this cycle the last swing of 120 s serves (`ataxiaTemp.mnemLastHit`, written by `S.decorate` for each class and kept for that class only). What is for one denizen only does not go to another: BISECT (not under Thunderclap, where it is the ordinary swing), DEVOUR, a shield strip, a text that names a third denizen.
**The last swing is the bare swing** (`basher/001` `ataxiaBasher_swingOf`): the attack and what it needs in the hand or on the fang. A round of a plain fight carries riders that a pull leaves out: a lightwall costs 4 s of equilibrium, a rune 1.5 s of balance, and the hit and the step out would wait for them in the room that we left as deadly.
**A round with no blow at a denizen is no hit** (`hr.hitBlank`, v4.7.859): a dance, WEAVE SECONDSKIN, TAILSWEEP and TRAMPLE, the summoned hands (TYRANNY, SUMMON HANDS OF THE GRAVE), a Shaman's weave or regeneration. `ataxiaBasher_noBlow` (basher/001) holds the list, and a round that it does not know is a hit; the last swing goes in its place;
with no last swing the round itself goes, as before. Until then it went in on each of up to 12 ways and nothing hit (`docs/reviews/rca-ready-depthswalker-2026-12-24.md`).

**A strip is a round that was built against a shield** (`hr.hitStrip`, `ataxiaBasher.shielded` at that moment), not a list of verbs: most classes strip with their ordinary swing plus battlerage. When that shield is gone the last swing goes in its place.
Only a denizen that the basher would attack is chosen: on the area's target list, or a spawn, and not ignored (`onTheList`).
"You cannot see that being here" (`S.onTargetMissing`) now strikes that one denizen off (`hr.gone`) and keeps the hit for the others. A later list of that room that names him takes him back in: the same line comes when a refused step ran the hit next door.

**A spent budget is no reason to stand where we cannot stand** (`S._budgetSpent`). Three pulls or cycles without progress used to mean "fight that room in place" (`S.noTactics`), whatever stood there. Now the budget asks what "Stay and fight" asks (`S._cannotStand`, `standRounds`, `roundsLeave`: 3 rounds, one more for each further denizen, 2 more for a slow tumble):
when they put us under the escape line the cycles go on ("... cycles made no progress, but we cannot stand in there (...)"), three budgets more. After those the sweep takes every other door first (`S._leaveRoomToSweep`, "12 cycles made no progress, and we cannot stand in there"), and when that room is the last one it gets new budgets.
It is never fought in place: the first cut did that after the fourth budget, which was the same death a minute later (its review). When we can stand, or a blow is not known, the room is fought in place as before.
And a room fought in place that we had to flee gets its cycles back (`S._noteEscape`), so the next way in is not the same mistake. An escape that never left takes that back (`S._undoPanic`).

**Progress is also a target that is gone** while another stands in its place (`S._pullProgress`; the list must be this room's). The snapshot names the denizen that the hit really goes to (`hr.aim`), with his health as we last saw it.

**A room stays hard while one in there has hit us that hard in this ripple** (`S._hitRunStill`). Before, 30 s without such a blow made it "no longer hard", and a cycle takes 10 s of which we stand 1.7 s in the room.

**Summoned back after a step** (`S._tumbleUnused`, `mnemWalkedOut.at`). When we stepped away from a boss and he summoned us back into that room, the tumble is still unused. It goes only at the last stand's health and when no last stand holds him: his summons may beat a tumble too, and then a shield is better.
No record shows a boss who summons. `tools/escape_matrix.py` plays it (sequence kind `summons`): 28 of 896 sequences leave earlier than v4.7.848, none later.

**The corrupted priest and our mana** (`mnemosyne/032_Priest_Mana.lua`, `M.priest`; triggers 176 and 177). His blow kills at any health while our mana is under half: two deaths at 88% and 84% health on 2026-12-24. The evidence and what takes our mana: `kb/mechanics/mnemosyne-affixes.md`, "The corrupted priest kills at once".
It works while a priest can come (`P.may()`): his affix is on (Heretical, Iconoclast), or one was seen in this ripple.

| What | When | Where |
|---|---|---|
| The server spends no mana on CLOT or FOCUS under 56% (65% with Savant) | he can come | `P.floor`, `P.sync`; `.claude/projects/curing/README.md`, "The mana line where corrupted priests come" |
| Mana is sipped before health | under 60%, until 66%; health under 50% goes first, except when his next blow kills | `P.sipFirst` |
| The way back in, the end of a recovery (also the landing beside him), the hit and run, the Magi's kite and the next room wait for 60% mana | he can come; at most 30 s, and it lets go after 8 s without a rise; each arrival in a room starts a new wait | `P.waits`: `S._mayReturn`, `S._recoverHealed`, `S._hitRunReady`, `018` `manaWaits`, `M._spawnHold` |
| Our own attacks leave the same 56% (65%): a Monk's TRANSMUTE and mind crush, a stormhammer (each of its three rungs), Simultaneity, deepfreeze, the breathstorm, a Dragon's blast with its summon and his incantation (else rend or gut, or the jab or whip that he chose; a shield is still blasted), a Magi's hellfumes, quake and flood, a Monk's `crushbash` (else the combo of his spec), the hands of the grave, the deathaura, a belch, a lightwall | he can come, or the affixes are not known yet and our line is up (`P.holds`) | `basher/002` `ataxia_manaKeep`, `ataxia_manaMaySpend`; `basher/014` |
| A Monk's TRANSMUTE leaves 62%, one FOCUS over the bar of the waits, or it would start that wait itself (v4.7.859); down to 56% only for health under 50% | the same, and no denizen is here | `P.restKeep`; `ataxiaBasher_monkTransmute` |
| The hit that a hit and run keeps asks the mana again when it goes: a stormhammer becomes the staffcast (since v4.7.860 also when we simply do not have its 1200), a Dragon's blast brings the summons that it needs NOW and is gut when they do not fit (`ataxiaBasher_dragonKept`), a belch, Simultaneity, deepfreeze or the hands of the grave stay out (a mind crush stays in: 1% of our mana, and it is the whole hit); and it carries no TRANSMUTE of an older moment | the mana: he can come; TRANSMUTE: always | `ataxiaBasher_refreshHit`, `noManaFor` |
| A boon's own command (RESTORE and the like) keeps the same reserve | he can come | `024` |
| Our "life" is what our mana has above half, ten for one (60% and more: 100) | he is here; or, three points lower, with his affix on and denizens to kill, while our mana can rise (`P.stuck`: no step up of 2 points in 12 s, then only he himself is a reason to leave) | `P.life` through `basher/016` `ataxia_manaIsLife`: each reader of `ataxiaBasher_safeHpp` (panic, retreat, last stand, danger level) |
| The lethal hit says "a corrupted priest is here and our mana is N%" | under 53% | `S._lethalHit` |
| The way out is a step and not the 4 s tumble | Roll Hide without Acrobat, he is here, mana (not health) is the reason; with others here only under 53% mana, where his next blow kills; and from 51.5 to 53% once: when one of the others came along with our last step away from him (15 s at the most, `S._followedUs`) the next way out is the tumble, which sheds them; not under Prey, over ice, through our own wall or with both legs out | `S._priestStepFirst` in `S._rollTumbles`, `S._outTumbles`, `S._shedCmd` |
| No stand behind a shield or a reflection takes the place of the way out | he is here, mana is the reason or under 53% | `ataxiaBasher_safeStandBegin`, `ataxiaBasher_safeStand`, `ataxiaBasher_magiReflectHolds` |
| What heals health or stops blows is NOT spent for mana: the legend deck's health cards, the tincture, a bloodshield in a fight, the ride home (that one goes when he is here) | always | the kind `"blows"` of `ataxia_effHpp`; `S._rideWorth` |

After his own line (`Blinding light flashes across your vision, the sacred flames ...`) he counts as here for one second before the room's list names him: his first blow comes within 0.3 s.
**Hidden mana** (recklessness told or only predicted, a blackout): the last mana that we saw counts for 10 s more (`HIDE_KEEP`), so an affliction does not open a door that the wait holds shut. After that only the server's line, the boons' reserve, the floor of our own attacks and the order of the sips stay; the escapes read nothing.
With Bravado the mana is hidden all the time, and the message at the start says so.
**An ordinary pull ends too** (`S._spentLeave`): it starts in the room, so it never asked the budget from next door, and went in 40 times of 40. After the last budget that one step takes us out, and the sweep has the room.
Replays of both deaths: `test_first_swing_2026_12_24.lua`, section 8. The rules: `test_priest_mana_2026_12_24.lua`. OPEN: whether a shield stops the blow; what the game answers to `curing manathreshold` (live check 914).

**Looked at and left alone: the dying-fast tumble at high health** (OURS, decision logs 2026-12-21 to 24, 81 of them). Decided at 85% or more: 14; the lowest health in the next 6 s was 71%, nobody died, and it costs 8 s of balance next door. Decided at 70 to 84%: 22, five of them went under 60% and one died.
The high ones are too few to be worth a rule that could hold a needed one back: the bleeding that set one off (2026-12-24 15:13:21, 10,288) took 8% in the next second.

## A boss who follows: the rest in the air (v4.7.854)

`mnemosyne/034_Sky_Rest.lua`, with hooks in 009. Tests: `test_sky_rest_2026_12_24.lua` (both deaths played again). Evidence: `kb/mechanics/denizen-chase.md` ("The bosses: the line decides"), `kb/mechanics/flight-in-the-tower.md`,
`docs/reviews/rca-deaths-below-50-2026-12-23.md`. Live checks 922 to 925.

**The deaths (OURS, 2026-12-23, ripple 25, 14:12:02 and 14:14:28).** Chief Inspector Wavel stood beside us 0.40 to 1.04 s after each of three ways out. He needed about 41 s at our 1,357 damage a second, and we lived 28 and 21 s. A step on foot is lost against such a boss
(v4.7.833 is right), so LEVI fought on without any rest. The courtyard with the open sky was two steps and one step away, and nothing looked for it: the hover was asked only where we stood, and one drag 88 s before had forbidden flying for the ripple.

| Question | Answer | Where |
|---|---|---|
| Against whom? | The ripple's boss, here, whose kind follows (`S.chases`: CONSIDER, or our own count) or who came along once in this ripple. Others may stand with him. Not when anyone here can fly (`denizenResist[key].flyer`) or drags us down (`S._drags`) | `S._skyBoss` |
| From when? | 55% health (`SKY_LINE`), and at each alarm of the ladder. The 55% line starts nothing on foot: when the sky does not answer, we fight on as before | `S._skyLine`, `S.onVitals` |
| Where to? | Outdoors: up, where we stand. Indoors: a room of this ripple that we saw without "indoors", at most 2 known steps (`SKY_STEPS`), through no lava, no wall of ours (one that is only ordered is none: `S._wallStands`), no room with somebody left alive | `S._noteSky`, `S._skyDoor` |
| How? | A WALK: it costs no balance, so the FLY has it. The jump, when a wall of ours stands on that door after all. Blocked, it goes again as the jump. Lost three times: the tactic ends on that prompt, this room's way to the sky rests 10 s, and the ladder on foot decides | `S._skyVerb`, `S._skyLost`, `S._skyFailed` |
| And there? | The next step or the FLY goes on the message of the room itself (GMCP comes before the text), not at the next prompt | `S._skyArrived` |
| What stands back? | The Roll Hide tumble (4 s beside him, and he was beside us 0.06 s after one), the hit and run's one heal next door, the last stand. Only while the rest can start now: `closed()` in 034 is one list for indoors and outdoors (escapes off, the explorer off, a last stand, a tumble in flight, bound by the last tactic), and the tumble only while the ladder's clocks let anybody send it (`S._ladderMay`) | `S.panicTumbleReady`, `S.hitRunOwnsAlarm`, `S._escapeRouteReady` |

**The one retreat is not spent** by the way to the sky: it is no second room to fight in.

**A drag is laid on who stood below** (`S._blameDrag`, `S._blameList`, `S._dragClear`). 7 of 37 flights were dragged down, always within 1.3 s of the take-off (OURS). Until now one drag forbade flying for the ripple. Now it forbids it where one of the kinds stands that stood below: who was there when the FLY was sent, and who stands there
when our `ql` after the drag is answered (the game sends no list with a drag, and the one in hand is the empty list of the sky: only a list younger than the drag counts). One kind alone is learned for good (`ataxiaBasher.dragKinds`, saved). A second drag, a flyer who comes up or a knock-down: no more flying in this ripple (`S._skyUnsafe`).

**OPEN:** whether Wavel drags. In the model of this fight the rest wins 98 of 100 when he cannot and 1 of 100 when he can; then it is learned at the first drag, and the ladder is as before. The Wyrm Lord and Ironbeard follow too, and both can fly: this rule is not for them.
A crowd in which every kind follows and none flies would profit as well; not built, for the constable and the detective of 14:10:34 were such a crowd and one of the two dragged us down.

## The landing that our own escape deleted, and a step that ran (v4.7.854)

**LAND waits for balance, and our own clear deleted it (T118; OURS, 2026-12-23 12:40:21).** A honey bee flew up to our hover 1.0 s after the FLY. `land` waited for the FLY's 2.0 s of balance, the escape's `cq all` deleted it, and 20 leaps were refused in the air ("You find no firm ground from which to launch."): 66.7 s, 58,695 health.
- A step out while we are still up is one entry with the landing in front: `stand/land/leap se` (`S._stillUp`, `S._queueMove`). LAND costs neither balance nor equilibrium, so the step runs right behind it. The game's own line above proves "still up" where gmcp does not say it.
- With no way out the landing waits in the free queue and holds our attack until gmcp names the ground (`S._landHeld`): the next round's `queue addclearfull` would delete it too. The hold is the landing's as long as its timer is (`S._landHolds`), so whoever takes the hold over ends the wait. No hit and run starts up there. Looked at after 3 s and then each second: while the LAND cannot go (a FLY took 4.0 s of balance once, a web, a stun) it waits on, 8 s at the most. The sweep takes no step in that time (`S.onTick`).
- `S.reset` clears first and lands after it; it was the other way round.

**A step that ran and left us standing goes again after 0.35 s, not after 1 s (T114, T116).** Stupidity eats a queued step without a word. OURS, 12 raw records: 0.3 s after "Running queued free command: LVMOVE" with no change of room a leap was dead 46 times of 46, a tumble 26 of 28, a walk 79 of 110.
The other 31 walks had said that they are slow ("You slowly hobble", "You limp slowly", "You begin moving your frozen body slowly", "You struggle to move, the very air rebelling"): those get 2.5 s, and a climb over rubble (trigger 104, 2.1 s on our one record) gets 4 s. Three such re-sends at once (`MOVE_DEAD_TRIES`), then the 1 s and the two re-sends of a lost move. `S._checkMoveWatch`, `MOVE_DEAD_AFTER`, `MOVE_SLOW`, `S.onSlowWalk`.
**Not under aeon.** "You move sluggishly into action." says that each command takes about a second and that the next one replaces it (3 of 3 such steps in the 12 records): a re-send at 0.35 s would never let one arrive, so the old 1 s holds.
**The run line of the step before is not this one's.** The room's GMCP stands in front of the text, we answer it at once, and then the old run line comes: 20 of 6,508 run lines came within 0.05 s of our own send (OURS). `RUN_STALE`, 0.03 s.
"[System]: Your queue is full." (16 times in the 12 records) clears the queues, and a step of the swarm that waited there goes again behind the clear (`S.onQueueCleared`).

## A step sent into a stun (v4.7.857)

**The fault (OURS, the raw wade record of 2026-12-24, 19:39, Ironbeard in ripple 5).** He rammed us out of the room 8 times in a fight of 77 s, stunned us and stood beside us again 0.07 to 1.0 s later. The sweep saw an empty room and queued a step; the free queue holds a step for the stun and runs it at its end.
So we walked away from him 4 times (956 and 865 health for his blow at a leaver, about 15 s of swings lost), and a fifth step was refused for torn tendons.

| Part | What it does | Where |
|---|---|---|
| No new step | While the stun stands the sweep sends no step, no glance and no patrol, and looks again every 0.25 s. The step could not run before the end anyway | `M._exploreTick`, below the swarm's own look and the holds |
| The step already sent | LEVI knows of a stun by "You are too stunned to be able to do anything.", and a step can go milliseconds before it. When a denizen comes in while we are stunned, the step is taken back and the tick decides again; so is a copy that still waits when we were thrown into another room | `M._stunTakeBack`, `M._takeBackStep` |

- **Taken back without a queue clear.** The game reads the alias when the entry runs, so `setalias lvmove stand` leaves only a STAND of our step. A DIAGNOSE, a shield or a phial in the queue stays. The game took a `setalias` while we were stunned (19:39:13.984 in that record).
- **Only our own entry** (`ataxiaTemp.mnemStepQ`): not once the game said that it ran, not when another move has set `lvmove` since, not while the swarm or an escape owns the move (`M._swarmOwnsMove`), not a tactical move, not in lava. A step with NUMB or a holding-room setup in front is more than one entry and is left alone.
- **Our own denizens and the mount do not count** (`M._denizenCount`).
- **A stun flag that nobody ends** (its end line hidden in a blackout, the timer lost) holds the sweep 5 s at most: `M._stunStands` reads the clock of `ataxiaBasher_stunStart` itself.
- **OPEN:** the ram's own line does not set the stun flag: 25 rams in 13 raw records, 21 with an end-of-stun line within 6 s (OURS, UNCHECKED). A step that goes out before the first refusal line, with him back only as the stun ends, still runs.

Tests: `test_ram_step_2026_12_24.lua` (both rams played again on a model of the free queue).
