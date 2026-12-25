--[[mudlet
type: script
name: Mnemosyne Explorer
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    MNEMOSYNE AUTO-EXPLORER  (mnem explore)
    ============================================================================
    Sweeps the per-ripple 4x4 room grid, clearing denizens in each room, and
    stops when the boon-selection screen appears (ripple complete). MVP: it
    sweeps to the boon screen then hands back -- you pick the boon and wade.

    Division of labour (reuses existing systems, no new combat logic):
      * COMBAT is the autobasher in MANUAL mode. Manual mode attacks whatever is
        in the room but never auto-moves (its auto-move is Mudlet-mapper based and
        can't work in the unmapped tower). Mnemosyne's no-flee/shield behaviour is
        already handled by ataxiaBasher.inMnemosyne.
      * NAVIGATION is this module. "Room clear" = ataxia.denizensHere empty of
        non-own denizens (GMCP ground truth). Movement is `queue addclear free
        <dir>` (the only thing that routes in an unmapped area). The 4x4 graph,
        unexplored-exit detection and BFS pathfinding are reused from the ripple
        map (005_Ripple_Map.lua, namespace MAP).

    Loop (event-driven): on each room-clear, step through an unexplored exit of
    the current room, or the first step toward the nearest visited room that
    still has one -- a DFS sweep with backtracking. Stop on the boon screen,
    leaving Mnemosyne, a fully-swept grid, or `mnem explore off`.

    Depends on 001 (echo), 002 (run state) and 005 (MAP). Loads after them.
    ============================================================================
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
local MAP = ataxia.mnemosyne.map

M.explore = M.explore or { on = false, moving = false, failed = {} }

local TICK_DELAY = 0.5 -- on ARRIVAL: let the new room's denizens (Char.Items) load before deciding, so we don't walk past a room whose mobs hadn't arrived yet
                       -- (after an ordinary step whose List came with the Room.Info: FAST_TICK, M._arrivalSettle, 2026-12-21)
local FAST_TICK = 0.15 -- on a DENIZEN change (a kill): denizensHere is already current, so react quickly -- snappier "killed the last mob -> move on"
local MOVE_TIMEOUT = 5 -- a move that produces no arrival -> retry / unstick
-- THE LOST POST-KILL STEP (2026-12-14, 07-explorer.md "Downtime between rooms"). A step queued off balance waits
-- in the free queue; a clear of that queue deletes it, and only MOVE_TIMEOUT re-sent it, 5.5 s after the send.
-- Now the step is watched: the game's "Added LVMOVE" line says it waits, "Running queued ... LVMOVE" says it ran.
-- Added, not run, and able to move for STEP_LOST_AFTER s: it was cleared, so the tick decides the step again.
local STEP_POLL = 0.25 -- s between two looks at a queued step
local STEP_LOST_AFTER = 1.5 -- s able to move (M._stepAble) with no run line: the step left the queue unrun
local STEP_LOST_MAX = 2 -- hand-backs per room; then the step keeps MOVE_TIMEOUT (a clear that repeats is no loop)
local STUN_POLL = 0.25 -- s between two looks while a stun holds the sweep's next step (v4.7.857)
local STEP_HASTY_WAIT = 0.5 -- s after "Now now, don't be so hasty!" before the tick decides the step again (M._stepQueueLine)
local function nowE() return (getEpoch and getEpoch()) or 0 end
-- A glance off balance or equilibrium gave no exits line and burned GLANCE_TIMEOUT (519 of 607 glance timeouts
-- in three decision logs of 2026-12-11 and 2026-12-14 had balance down). The step waits for both anyway, so
-- the glance waits for them too, up to GLANCE_DEFER_MAX s; then it goes as before.
local GLANCE_DEFER_POLL = 0.25
local GLANCE_DEFER_MAX = 4
local WALL_STREAK_STOP = 3 -- the same refused direction this many times with no arrival -> wallBreak (v4.7.605; no stop since 2026-12-04)
local WALL_REREAD_FOR = 60 -- s after a wall's `ql` in which the next third refusal leaves through a real exit
local WALL_HELD_WAIT = 5 -- s to wait when the only other doors hold greater elementals (v4.7.606)
local WALL_LOOK_SETTLE = 1.0 -- s for the `ql` answer (the exits line) to land before the next pick
local MOVE_RETRIES = 1 -- re-send a stalled move this many times before condemning the exit
local MOVE_QUEUE_WAIT = 30 -- s a step may wait in the server queue for equilibrium before it is re-decided, exit kept (2026-12-07)
local CLAMBER_GRACE = 10 -- a move that started a slow clamber over rubble: wait this long, do not re-send (v4.7.357)
local GLANCE_TIMEOUT = 1.0 -- a glance that yields no exits line (blind, darkness) -> move anyway
local WATCHDOG = 30 -- seconds of no progress (no arrival / no denizen change) before a soft nudge
local HAEMO_MOVE_HP = 90 -- Haemophiliac affix: hold navigation below this HP% (kills bleed thousands)
-- ...and below this mana% (the maintainer, 2026-12-21: "it doesnt hurt here to wait until we are at like 95 percent mana to move, as we
-- will bleed a lot"): 50 clots took his mana from 45% to 25%. MANA_STALL s with no rise, or MANA_HOLD_MAX s in all, let go: SSC sips mana only under its own line (70 to 80%), so the last
-- points can be regeneration alone.
local HAEMO_MOVE_MANA, MANA_STALL, MANA_HOLD_MAX = 95, 15, 30
-- THE BLEED RULE, in one place for every wait (M._bleedBars): "line" or "30".
-- "line" (the maintainer, 2026-12-15: "move on below 100 bleeding"): we go on under the game's clot line ("Clot at: 100 bleeding" in
--   his CURING STATUS). It changes his rule of 2026-12-11, "clot to 0 bleeding first before moving", only under that line: from
--   the line up the wait stays. Why: under it SSC makes no clot. 107 waits under 100 cost 544 s in the two sessions of 2026-12-14, two
--   of them the whole stall at an unchanged 49 and 70. And it is cheap: a tick takes the whole bleeding as health each 5.5 s, at most 18
--   health a second under 100, and the 522 chains that began at 80 to 99 in our logs took 99 health at the median and 348 at most
--   (07-explorer.md, "The bleed hold").
-- "30": the bar before that day, whatever the line is.
-- BLEED_START until the game has told us its line (M._bleedHold asks). BLEED_CAP: never more than this, whatever line is set.
local BLEED_RULE = "line"
local BLEED_START, BLEED_CAP = 30, 100
local CLOT_ASK_AGAIN = 60 -- s before the game is asked for its clot line again
local BLEED_STALL = 20 -- seconds without a new lowest bleed: SSC may be out of mana or not clotting
-- File locals, not fields of M: M is the saved ataxia.mnemosyne, and a saved field would outrank the
-- code after the merge (review 2026-12-11; as 018 K's ATTACK_GAP). M._bleedBars() reads them.
function M._bleedBars()
  local line = ataxia_clotLine and ataxia_clotLine()
  local bar = BLEED_START
  if BLEED_RULE == "line" and line then bar = math.max(BLEED_START, math.min(line, BLEED_CAP)) end
  return bar, BLEED_STALL, line
end
function M._bleedRule() return BLEED_RULE end
-- For the tests: put the other rule in, and get the old one back to restore it.
function M._setBleedRule(rule)
  local old = BLEED_RULE
  BLEED_RULE = rule
  return old
end

-- The bar waits for the game's line and it is not known: ask for it (basher/018 says when we may). True when a command went out.
function M._bleedAskLine()
  if BLEED_RULE ~= "line" or not ataxia_clotLine or ataxia_clotLine() then return false end
  return (ataxia_askCuringStatus(CLOT_ASK_AGAIN))
end

-- Why we wait, for the echoes: the bleeding, the line SSC clots from when we know it, and our bar when it is another number.
function M._bleedText(bleed)
  local bar, _, line = M._bleedBars()
  return "bleeding " .. tostring(bleed) .. "; " .. (line and ("SSC clots above " .. line) or "")
    .. (line == bar and "" or ((line and ", " or "") .. "we go on under " .. bar))
end
local FRACTURE_STALL = 20 -- Death's Demise fracture hold: release after this many seconds with no stack cured
local HIDDEN_HOLD_STALL = 20 -- a 90% hold while health is hidden: release after this many seconds with no rise of the estimate
local MAX_PATROL_LOOPS = 3 -- fruitless full patrol loops (hunting the boss) before giving up
-- The sweep-end pause (M._exploreSweptPause, v4.7.665) patrols the grid once more every SWEPT_REPATROL seconds,
-- at most SWEPT_REPATROL_MAX times in a ripple: a boss that spawns late, flees our room or stands where the
-- sweep did not look is found without the user, and a ripple whose boon screen we missed is not walked forever.
local SWEPT_REPATROL = 30
local SWEPT_REPATROL_MAX = 4
local MAX_ICE_SLIPS = 15 -- re-send a move this many times after slipping on ice before giving up on the exit
-- A TACTICAL move gets a far smaller budget (v4.7.243). 15 re-sends is defensible for an idle
-- sweep that has all day; under fire it is 13 seconds of standing in the room we are trying to
-- flee. The caves-beneath-Kuthalebak death log spent exactly that, slipping, while three
-- infested Vertani did ~2,150 HP/s to an ~18,700 pool.
local MAX_TACTICAL_ICE_SLIPS = 3
-- DIZZINESS (v4.7.426): "The ground seems to tilt and you fall with a thump." fails the move and
-- takes balance. The fall is OURS, not the door's, so it never condemns the exit -- the cap only
-- stops a runaway re-send loop. The grace covers the balance the fall took: the re-sent move waits
-- for it on the free queue, and a 5s timeout under it would cost a retry for nothing.
local MAX_DIZZY_FALLS = 12
local DIZZY_GRACE = 3
-- GRAVEHANDS (v4.7.593): "The hands of the grave grasp at your ankles and throw you off balance." fails
-- the move and takes 1.0 s of balance. They hold us at about 4 of 10 tries, by chance, so the exit is good.
local MAX_GRAVE_GRABS = 12
local GRAVE_GRACE = 1
-- Fields rather than locals so tests can tune them (v4.7.262).
M.LAVA_EPISODE_GAP = 6   -- seconds of silence that end one lava episode (matches M.roomLava)
M.LAVA_STRAY_TICKS = 1   -- mismatched struggle ticks discarded before we believe them

-- Check for STARTING: must be physically in the tower. This used to also require
-- gmcp.Room.Info.area == "" as direct proof, so a telemetry run that outlived your presence
-- (e.g. a missed /run_end) couldn't start a sweep in a real area off a stale map. But DEMENTIA
-- hallucinates a real area while we are still inside the tower, and that blocked the sweep
-- outright -- the explorer simply refused to start. ataxiaBasher.inMnemosyne (= MAP.inMnem) is
-- now SURVEY-verified rather than inferred from the area (see ataxiaBasher_mnemLeftMaybe):
-- SURVEY is free and still tells the truth while demented, and a stale flag now self-clears on
-- the next room change instead of lingering. So the verified flag is the better authority, and
-- the raw-area check only re-introduced the dementia blind spot.
local function canStart()
  return MAP and MAP.inMnem and MAP.inMnem()
end

-- Strict physical check for the RUNNING loop: the room-update clears
-- ataxiaBasher.inMnemosyne the instant you enter any real (mapped) area, so this
-- guarantees the explorer stops walking/fighting the moment you leave the tower.
local function inMnem()
  return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true
end

function M._exploreEcho(msg)
  M.echo("<gold>[explore]<reset> " .. tostring(msg))
end

-- WHY NAVIGATION IS SUSPENDED, or nil when it may proceed (v4.7.263). Reason-string form, like
-- M._stepRefusal and M._chaseRefusal -- a refusal that cannot name itself cannot be diagnosed
-- from a transcript, which is what cost three versions of guesswork on the lava edge.
--
-- The axis is NOT paused/not-paused. It is:
--   INITIATION      -- choosing to move for positional reasons (sweep, patrol, pull, re-entry,
--                      boss chase, map upkeep, wall melt)  ->  SUSPEND
--   COMPLETION      -- a move already in flight landing, failing, slipping, retrying
--                      ->  NEVER suspend; suspending it strands `moving`, swarmHold, S.state
--   SELF-PRESERVATION -- lava, the escape ladder, the panic tumble, the recovery loop, the
--                      tincture, a forced disengage  ->  NEVER suspend
--
-- SUSPENSION, NOT LIVENESS. This answers "is the sweep paused?", not "is the sweep running?".
-- Callers keep their own `explore.on` check: the boss chase deliberately works while the
-- explorer is OFF (manual bashing in the tower is a legitimate chase context), and folding
-- liveness in here would silently kill it.
--
-- Deliberately NOT folded in, each because it already has an owner and a DIFFERENT action:
--   inMnem()       -- leaving the tower must STOP, not suspend; _exploreTick owns it, above.
--   M.roomLava()   -- lava outranks every pause; _chaseRefusal already names it separately.
--   explore.moving -- "a move is in flight" wants WAIT, not refuse.
-- A guard that answers every question is a guard that refuses everything.
function M._navRefusal()
  local e = M.explore
  if e and e.pausedAtBoon then return "paused at the boon screen" end
  return nil
end

-- ---------------------------------------------------------------------------
-- Room state
-- ---------------------------------------------------------------------------

-- True if `name` is one of our own pets/summons (never a kill target). Guarded:
-- ataxiaBasher_isOwnDenizen indexes ataxiaBasher, so skip it if that's absent and
-- never let it error -- an unrecognised name safely counts as a real denizen.
local function isOwnDenizen(name)
  if not (ataxiaBasher and ataxiaBasher_isOwnDenizen) then return false end
  local ok, res = pcall(ataxiaBasher_isOwnDenizen, name)
  return ok and res == true
end

-- Ground truth: does the current room still hold denizens to kill? Own
-- denizens (pets/summons) don't count.
function M._roomHasDenizens()
  local dz = ataxia.denizensHere
  if type(dz) ~= "table" then return false end
  for _, name in pairs(dz) do
    if not isOwnDenizen(name) then return true end
  end
  return false
end

-- Count of killable denizens in the current room (progress echoes + the swarm
-- module's assess threshold -- public so 009 and the tests can read it).
function M._denizenCount()
  local n, dz = 0, ataxia.denizensHere
  if type(dz) == "table" then
    for id, name in pairs(dz) do
      -- Our own mount by id too (2026-12-14, Gemini review): a mount that came in by Items.Add was counted.
      if not isOwnDenizen(name) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then n = n + 1 end
    end
  end
  return n
end
local denizenCount = M._denizenCount

-- ---------------------------------------------------------------------------
-- Convocation boon: summon a denizen to us with the brazier tattoo
-- ---------------------------------------------------------------------------
-- "You may now use brazier tattoos on non-boss denizens, but your brazier tattoo incurs a 1
-- minutes cooldown." User rule (2026-11-20): when we hold the boon, touch brazier whenever the
-- tattoo is off cooldown and our room has no denizen. The keyword is the last word of the last
-- non-own denizen we fought in this ripple ("an elderly constable" -> "constable").
-- THE BACKSTOP, not the cooldown (review 2026-12-04): the game's ready line (trigger 113, M.onBrazierReady)
-- ends the cooldown. In five readings it came 58.6 to 60.9 s after the taxed line (OURS, each bracketed by
-- its prompts, kb/raw/live/2026-11-21_convocation_brazier_ready.txt), so a 60 s count could end before the
-- game's tattoo was ready and the touch went for nothing. 62 s is after every reading.
local BRAZIER_COOLDOWN = 62

-- The head noun of a denizen name, lower case; nil when none. The name is cut at its first comma
-- and at its first " of ", then the last word is taken (v4.7.508). The plain last word failed live:
-- "an acolyte of Life" gave `life`, which the game refused ("I do not recognise anything called
-- that here."). Now: "an acolyte of Life" -> acolyte, "Ironbeard, the Magnanimous" -> ironbeard,
-- "an elderly constable" -> constable.
local function brazierKeyword(name)
  if type(name) ~= "string" then return nil end
  local head = name:lower()
  head = head:match("^([^,]*)") or head
  head = head:match("^(.-)%s+of%s") or head
  local word
  for w in head:gmatch("[%a][%a'%-]*") do word = w end
  if not word then return nil end
  word = word:gsub("^[%-']+", ""):gsub("[%-']+$", "")
  if word == "" then return nil end
  return word
end
M._brazierKeyword = brazierKeyword

-- The ripple's boss (`M.run.boss`, from the Objective line)? STRICT: false when the boss is not
-- known, unlike M._isBossName, which allows an unknown boss for the chase. The brazier cannot take
-- a boss: the game answers with a "not found" line (OURS, 2026-11-21, Dr. Kortoxian, three tries,
-- kb/raw/live/2026-11-21_convocation_brazier_boss.txt), so its keyword is never learned (v4.7.509).
local function isRippleBoss(name)
  local boss = M.run and M.run.boss
  if type(boss) ~= "string" or boss == "" or type(name) ~= "string" or name == "" then return false end
  local a, b = name:lower(), boss:lower()
  return a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
end
M._brazierIsBoss = isRippleBoss

-- A KIND THAT HIT US HARD IS NOT SUMMONED (2026-12-14; deaths 2026-12-09 13:56:37 and 15:15:09). A basilisk's
-- room had taken 41% of our health in 6 s; 3.7 s after that basilisk died we summoned the next one into an empty
-- room, and it turned us to stone 12.6 s later. An undead colonel killed us at 15:12:53; at 15:14:42 we summoned
-- another, and it killed us too. OURS, every decision log of 2026-12-01 to 14: 183 pulls, 4 deaths within 60 s of
-- one, and all 4 in a ripple where a room had already met the rate bar (120 of the pulls; 0 deaths in the other 63).
-- So a kind is HARD for the rest of the ripple when it hit us in the 6 s that met the room-rate bar
-- (009 S.noteRoomHit), or when it killed us, or hit us in the last seconds before a death (M.exploreOnDeath).
-- A refused pull stops nothing: the sweep walks to what is left, as it does without the boon, and the hit and
-- run, the count rule and the escape ladder meet it there with a cleared room behind us.
-- Session state: ataxiaTemp.mnemHardKinds = { ripple, keys = { [keyword] = why } }. Ends with the ripple (004 M.onRipple, when
-- the number changes), at a new run and at the confirmed run end (004). THE RIPPLE IS THE MAP'S FIRST: `M.run.ripple` comes
-- late, from the tracker's answer (basher/001 ataxiaBasher_deathStareRipple, 004 M.tantrumArm).
local function hardKinds()
  local h = ataxiaTemp and ataxiaTemp.mnemHardKinds
  local r = tonumber((MAP and MAP._ripple) or (M.run and M.run.ripple)) or 0
  if type(h) ~= "table" or h.ripple ~= r or type(h.keys) ~= "table" then return nil, r end
  return h, r
end
-- `kinds`: denizen names or mob keys. Returns how many keywords are new on the list.
function M._brazierHardNote(kinds, why)
  if type(kinds) ~= "table" then return 0 end
  local h, r = hardKinds()
  local new = 0
  for _, name in ipairs(kinds) do
    local k = brazierKeyword(name)
    if k and k ~= "misadventure" then
      if not h then
        ataxiaTemp = ataxiaTemp or {}
        h = { ripple = r, keys = {} }
        ataxiaTemp.mnemHardKinds = h
      end
      if not h.keys[k] then h.keys[k] = tostring(why); new = new + 1 end
    end
  end
  return new
end
-- Why this keyword is not summoned in this ripple, or nil. Side-effect-free.
function M._brazierHardWhy(key)
  local h = hardKinds()
  return h and key and h.keys[key] or nil
end

-- Remember the keyword of the first non-own, non-boss denizen in the room (never a hard kind: a milder one
-- learned before stays).
function M._learnBrazierKey()
  local dz = ataxia.denizensHere
  if type(dz) ~= "table" then return end
  for _, name in pairs(dz) do
    if not isOwnDenizen(name) and not isRippleBoss(name) then
      local k = brazierKeyword(name)
      ataxiaTemp = ataxiaTemp or {}
      local bad = ataxiaTemp.mnemBrazierBadKeys
      if k and not (bad and bad[k]) and not M._brazierHardWhy(k) then
        ataxiaTemp.mnemBrazierKey = k
        return
      end
    end
  end
end

-- WHY A PULL WOULD NOT BE SAFE NOW, or nil (2026-12-04). A pull brings a denizen into our room, so it
-- starts a fight: never while we heal, kite, escape, retreat, hold a last stand or wait to go back in
-- after a lock retreat, and never at a health where the hit and run or the Magi kite would not go back
-- into a fight. Every answer is its owner's own predicate; no number here is ours. Nil-safe: 009 and
-- 018 load after this file, and a test may load without them. NOT side-effect-free: the owners' readers
-- apply their own bounds when asked. S.outActive ends an ESCAPE order that is over (with its own
-- record); ataxiaBasher_queueOwnedWhy ends a prone-shield hold past its end (ataxia_proneShieldHolding,
-- with its echo), drops a stale shield-pass marker (through ataxiaBasher_lastStandLive) and writes the
-- escape-check error counters (`escapeErrSince`, `escapeErrLast`, `escapeErrSaid`).
function M._brazierUnsafe()
  local sw, K = M.swarm, M.magiKite
  -- An escape leaving, a pull's hit due, a tumble or a retreat in flight, a queued last-stand shield,
  -- the player's ESCAPE waiting, DYING FAST, the panic floor with the shed ready: the one predicate that
  -- every optional equilibrium spender asks (009 ataxia_escapeOwnsEq). A touch costs equilibrium (0.85 s
  -- OURS when refused, kb/mechanics/mnemosyne-affixes.md, "Boon: Convocation").
  if ataxia_escapeOwnsEq then
    local okE, owns, why = pcall(ataxia_escapeOwnsEq)
    if okE and owns then return "the escape owns the equilibrium: " .. tostring(why) end
  end
  -- The Magi kite in any phase: the cast, the step out, the wait and heal next door, the way back in,
  -- the fly out (018). It runs with the explorer off.
  if K and K.active and K.active() then
    local k = ataxiaTemp and ataxiaTemp.magiKite
    return "the Magi kite is running (" .. tostring(type(k) == "table" and k.phase or "?") .. ")"
  end
  -- A last stand holds the attacks until health is back (basher/001; the live reader, not the field).
  if ataxiaBasher_lastStandLive and ataxiaBasher_lastStandLive() then return "a last stand holds" end
  -- A command of ours waits in the game's queue for the equilibrium (review 2026-12-04): the prone-shield
  -- hold's stand and shield, a queued shield in its window, a pull chain, the phial tree, a dissect, the
  -- kite's step or cast, a compose (basher/001 ataxiaBasher_queueOwnedWhy, the one list of them). A touch
  -- would take that equilibrium first.
  if ataxiaBasher_queueOwnedWhy then
    local okQ, owned = pcall(ataxiaBasher_queueOwnedWhy)
    if okQ and owned then return "a queued command comes first: " .. tostring(owned) end
  end
  if sw then
    -- The player's ESCAPE: leave, heal next door to 85% and cured, go back in (009).
    if sw.outActive and sw.outActive() then return "the player's ESCAPE is under way" end
    -- A lock retreat waits to go back into the room it left, for at most S.LOCK_RETURN_MAX (009).
    local lr = sw._lockReturn
    if type(lr) == "table" then
      local age = getEpoch() - (tonumber(lr.at) or 0)
      if age >= 0 and age <= (tonumber(sw.LOCK_RETURN_MAX) or 120) then
        return "a lock retreat waits to go back in"
      end
    end
    -- The player pressed HIT AND RUN for this room (009).
    if sw.hitRunForced then
      local forced = sw.hitRunForced()
      if forced then return forced end
    end
    -- The escape line or the panic floor: the hit and run never goes back in there, and the basher's
    -- last stand shields there (009 S._hitRunLadderWhy: the lines of ataxiaBasher_lastStandCritical).
    if sw._hitRunLadderWhy then
      local low = sw._hitRunLadderWhy()
      if low then return "too hurt to pull: " .. tostring(low) end
    end
  end
  -- The Magi kite's gate for going back in (018), read for every class: not dying fast, no attack of
  -- the last K.HIT_MEMORY s as big as our health, and not two of them (ataxiaBasher_blowMargin).
  if K and K.healthPermits then
    local okH, why = K.healthPermits()
    if not okH then return "the kite would not go back in: " .. tostring(why) end
    if ataxiaBasher_blowMargin then
      local kind, big, hp = ataxiaBasher_blowMargin(tonumber(K.HIT_MEMORY) or 30, true)
      if kind == "exposed" then
        return "the kite would not go back in: one hit took " .. tostring(big) .. " and we have "
          .. tostring(hp) .. " (two would kill)"
      end
    end
  end
  -- THE CLASS CURE GOES FIRST (review 2026-12-04): while the prompt heartbeat wants a class cure (three or
  -- more afflictions a random cure can take, the cure usable), a pull would take the balance and the
  -- equilibrium it needs. The heartbeat's own query (can(x)/003 ataxia_loadCureCommand; it records nothing).
  if ataxia_loadCureCommand then
    local okC, cure, _, waiting = pcall(ataxia_loadCureCommand)
    if okC and (cure or waiting) then return "the class cure goes first" end
  end
  return nil
end

-- The command to send, or nil plus the reason (every refusal names itself; shown by
-- `mnem explore why`). A success stamps the room as tried (`mnemBrazierTriedRoom`): without the
-- refusal lines (not yet captured) it is the only stop for a resend loop when no such denizen is near.
-- ONE TRY PER ROOM PER COOLDOWN (review 2026-12-04): the game's taxed line (the pull worked) and its
-- ready line (the cooldown is over) clear the stamp (004 M.onBrazierTaxed, M.onBrazierReady). Before,
-- nothing cleared it, so a room gave one pull per ripple: right for the explorer, which always moves on,
-- wrong for the basher with the explorer off, which stays in its room. Our refusal line ends it too
-- (004 M.onBrazierRefused: the bad key is dropped), and with the explorer off so does a new fight
-- (M.onBrazierTargets). A touch with no answer stops a repeat in this room until one of those.
function M._brazierPick()
  if mnemConvocation ~= true then return nil, "no Convocation boon" end
  -- Rimewrought makes every tattoo inert (v4.7.333): a touch would cost a send for nothing.
  if mnemRimewrought == true then return nil, "Rimewrought: tattoos inert" end
  -- WHO FIGHTS WHAT WE PULL (2026-12-04): the explorer, or the basher in the tower with the explorer
  -- off (the maintainer often wades that way; the kite and the hit and run run without the explorer).
  -- The basher's own flag (genrunning/004 ataxiaBasher_manual). Both off: we move and fight by hand.
  if not M.explore.on then
    local b = ataxiaBasher
    if not (b and b.enabled == true) then return nil, "explorer and basher off: you move by hand" end
    if b.paused then return nil, "explorer off and the basher paused: nothing would fight the pull" end
  end
  if not inMnem() then return nil, "not in Mnemosyne" end
  local nav = M._navRefusal()
  if nav then return nil, nav end
  if M.swarm and M.swarm.state and M.swarm.state ~= "idle" then
    return nil, "swarm " .. tostring(M.swarm.state)
  end
  if M._roomHasDenizens() then return nil, "denizens here" end
  ataxiaTemp = ataxiaTemp or {}
  -- THE ROOM CLEARED AROUND US, with the explorer off (review 2026-12-04). The explorer pulls only after
  -- its arrival settle; by hand, a prompt can come before the room's denizen list loads, or in a room we
  -- only walk through (a map-click walk queues its steps). So a pull needs denizens seen in THIS room
  -- since we arrived (`mnemBrazierFoughtRoom`, stamped by M.onBrazierTargets, dropped on a room change
  -- by M._brazierNoteRoom) and none now.
  if not M.explore.on then
    local fr = ataxiaTemp.mnemBrazierFoughtRoom
    if fr == nil or fr ~= MAP.current then
      return nil, "the room did not clear around us (no denizen seen here since we arrived)"
    end
  end
  local unsafe = M._brazierUnsafe()
  if unsafe then return nil, unsafe end
  local key = ataxiaTemp.mnemBrazierKey
  if not key then return nil, "no denizen fought yet this ripple (no keyword)" end
  local hard = M._brazierHardWhy(key)
  if hard then return nil, "not summoning " .. key .. ": " .. hard, "hard" end -- 2026-12-14, M._brazierHardNote
  local at = ataxiaTemp.mnemBrazierAt
  if at then
    local left = BRAZIER_COOLDOWN - (getEpoch() - at)
    if left > 0 then return nil, "tattoo on cooldown (" .. math.ceil(left) .. "s left)" end
  end
  -- IN FLIGHT (review 2026-12-04): our last touch has neither its taxed line nor its refusal yet. The
  -- same window the refusal trigger reads (004 M.BRAZIER_REFUSE_WINDOW); both answers clear the stamp.
  local sentAt, win = tonumber(ataxiaTemp.mnemBrazierSentAt), tonumber(M.BRAZIER_REFUSE_WINDOW)
  if sentAt and win then
    local age = getEpoch() - sentAt
    if age >= 0 and age < win then return nil, "the last touch has no answer yet" end
  end
  if ataxiaTemp.mnemBrazierTriedRoom == MAP.current then return nil, "already tried in this room" end
  local v = ataxia.vitals
  if not (v and v.bal and v.eq) then return nil, "no balance/equilibrium" end
  -- THE HOLDS BEFORE THE NEXT FIGHT, with the explorer off (2026-12-04: a pull is an engagement). The
  -- tick asks the same list (M._engageHold) before it calls; here it comes last, so the Hot Springs cast
  -- and the holds' stall clocks start only when a pull would otherwise go.
  if not M.explore.on then
    local hold, holdWhy = M._engageHold("in a cleared room before the brazier pull")
    if hold then return nil, holdWhy end
  end
  ataxiaTemp.mnemBrazierTriedRoom = MAP.current
  -- The send stamp lets the shared refusal trigger tell OUR brazier from any other command.
  ataxiaTemp.mnemBrazierSentAt, ataxiaTemp.mnemBrazierSentKey = getEpoch(), key
  return "touch brazier " .. key
end

-- ONE SEND PATH FOR THE BRAZIER (2026-12-04). Two callers ask: the explorer's tick ("explore", after
-- its holds) and, with the explorer off, the basher's room-clear point ("room clear",
-- M.onBrazierRoomClear below). The ready line only clears the stamps (004 M.onBrazierReady, review
-- 2026-12-04): a send from the trigger skipped every hold of the basher above its room-clear point, and
-- the prompt right after the line reaches that point anyway. The send is the one the explorer has
-- always made: a plain `send`, no queue. The pick has checked balance and equilibrium and an empty
-- room, so the command runs at once and the basher has no round queued whose `addclearfull` could
-- delete it. Returns the command, or nil and the reason. Every answer goes to `mnem explore why`
-- (M.explore._brazierWhy) and, while we hold the boon, to the decision log as a `brazier` record (no
-- boon is context, not a refusal: it would fill the log of every player with the explorer on).
local BRAZIER_SOURCES = { explore = "the explorer's tick", ["room clear"] = "the room is clear" }
function M.tryBrazier(source)
  source = tostring(source or "?")
  local label = BRAZIER_SOURCES[source] or source
  local cmd, why, kind
  if source ~= "explore" and M.explore.on then
    -- While the explorer runs, its tick decides: it asks after its holds (the Hot Springs heal,
    -- Haemophiliac, Last Word, the spawn-on-kill affixes, Death's Demise) and never while a move of the
    -- sweep is landing or the room's denizens are still loading. A send from here would skip them.
    why = "the explorer is on: its tick decides, after its holds"
  else
    cmd, why, kind = M._brazierPick()
  end
  M.explore._brazierWhy = why
  if not cmd then
    -- Said once for each kind and ripple: the player sees why the ready tattoo does not go.
    local h = kind == "hard" and hardKinds()
    if h and not (h.said and h.said[why]) then
      h.said = h.said or {}
      h.said[why] = true
      local text = "<cyan>Convocation<reset> -- " .. tostring(why) .. "; "
        .. (M.explore.on and "the sweep walks to what is left." or "you choose the next room.")
      if M.explore.on then M._exploreEcho(text) else M.echo(text) end
    end
    if mnemConvocation == true and ataxia_decision then
      ataxia_decision("brazier", "hold", label .. ": " .. tostring(why))
    end
    return nil, why
  end
  local key = ataxiaTemp.mnemBrazierKey
  if source == "explore" then
    M._exploreEcho("<cyan>Convocation<reset> -- summoning " .. tostring(key))
  else
    M.echo("<cyan>Convocation<reset> -- summoning " .. tostring(key) .. " (" .. label .. ")")
  end
  send(cmd, false)
  if ataxia_decision then
    ataxia_decision("brazier", cmd, label .. ": the tattoo is ready and the room is empty")
  end
  return cmd
end

-- THE BASHER'S ROOM-CLEAR POINT (2026-12-04): genrunning/004 ataxiaBasher_tryAttack, its "no target
-- here" branch in manual movement. The basher reaches it on every prompt and gmcp.Char.Vitals in an
-- empty room, below its own holds (a flee, a pause, escape mode, a queued pull, the phial and dissect
-- holds). With the explorer off that is the moment the room is clear, and the prompt that brings back
-- the balance and equilibrium of the killing blow asks again. Quiet (no record) without the boon, with
-- the explorer on (its tick asks, after its holds) and outside the tower.
function M.onBrazierRoomClear()
  if mnemConvocation ~= true or M.explore.on or not inMnem() then return nil end
  return M.tryBrazier("room clear")
end

-- A ROOM CHANGE DROPS THE FOUGHT-ROOM STAMP (review 2026-12-04): denizens seen in a room we have left
-- say nothing about the one we are in, also when we walk back into it. Called on every gmcp.Room.Info
-- (M._onExploreRoom, after 005 has set MAP.current; `roomInfo` true) and on every "targets updated".
-- UNDER DEMENTIA WITH THE EXPLORER OFF (second review 2026-12-04): MAP.current is the dead-reckoning
-- key, and only the explorer arms a step (MAP.drArm), so the key never changes ("dr:0,0" in every room)
-- and a room change cannot be seen. Then every gmcp.Room.Info drops the stamp: fail closed. A look after
-- the room cleared also stops the pull until the next fight there.
function M._brazierNoteRoom(roomInfo)
  local T = ataxiaTemp
  if not (T and T.mnemBrazierFoughtRoom ~= nil) then return end
  if T.mnemBrazierFoughtRoom ~= MAP.current then
    T.mnemBrazierFoughtRoom = nil
  elseif roomInfo and not M.explore.on and MAP.drActive and MAP.drActive() then
    T.mnemBrazierFoughtRoom = nil
  end
end

-- THE KEYWORD WITH THE EXPLORER OFF (2026-12-04). The explorer's tick learns it in a room with
-- denizens (M._learnBrazierKey); with the explorer off no tick runs, so the "targets updated" event
-- (the room's denizen list changed, raised on every Char.Items list, add and remove; its handler is at
-- the end of this file) learns it instead. A fight here also starts the holds' clear-room waits again,
-- as the tick does (M._fightResetsWaits), and stamps the room as one that cleared around us (the pick's
-- fought-room rule). A new fight also ends the room's one try (second review 2026-12-04): a touch with
-- no answer, or under dementia (one key for every room) any touch, must not block the pulls of the rooms
-- that clear after it. At most one touch per fight comes of it.
function M.onBrazierTargets()
  M._brazierNoteRoom()
  if mnemConvocation ~= true or M.explore.on or not inMnem() then return end
  if M._roomHasDenizens() then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.mnemBrazierFoughtRoom = MAP.current
    ataxiaTemp.mnemBrazierTriedRoom = nil
    M._fightResetsWaits()
    M._learnBrazierKey()
  end
end

-- Does the room have any planar (grid) exit? A room with NONE is the ripple's entry
-- holding room (only `down`), not part of the 4x4 -- never a sweep or patrol goal.
local function roomHasPlanarExit(num)
  local room = MAP.rooms and MAP.rooms[num]
  if not (room and room.exits) then return false end
  for d in pairs(room.exits) do
    if MAP.OFFSETS and MAP.OFFSETS[d] then return true end
  end
  return false
end

-- Unexplored exits of `num` the sweep can actually use: reported-but-unwalked,
-- not recorded as failed this session, and PLANAR (n/s/e/w + diagonals) -- the 4x4
-- is flat and there is no `up`/`in`/`out` in Mnemosyne. The ONE non-planar move
-- is the ripple's holding room's `down` into the grid, so `down` is allowed only
-- from a room that has no planar exit at all (the holding room); `up`/`in`/`out`
-- are never used, and a grid room's deeper `down` (alongside planar exits) is not
-- taken either. Used for both the current-room pick and backtrack candidacy.
-- WHY an exit cannot be swept, or nil when it can (v4.7.259).
--
-- The sweep used to refuse silently: four separate conditions collapsed into one boolean, and
-- when the answer came out "nothing to explore" the log said only "grid swept -- nowhere left
-- to patrol". A user hit exactly that in a room whose sole exit was an unwalked northeast, on
-- every ripple, and there was no way to tell WHICH gate had refused without reading the source
-- and guessing. Naming the reason is the same fix the boss chase got in v4.7.255.
--
-- Single source of truth on purpose: `usableUnexplored` and the `mnem explore why` diagnostic
-- both call this, so the explanation can never drift from the behaviour it explains.
function M._stepRefusal(num, d)
  local failed = (M.explore.failed and M.explore.failed[num]) or {}
  if failed[d] then return "condemned -- a previous move that way failed" end
  -- NAME THE SOURCE (v4.7.262). edgeIsLava is the OR of two independent facts with completely
  -- different repair paths -- a remembered inbound EDGE versus a DESTINATION room we burned in
  -- -- and collapsing them into one literal is why the live refusal could not be attributed from
  -- the transcript at all. Nothing branches on this string (callers use truthiness or print it),
  -- so splitting it costs nothing.
  local byEdge = (M.explore.lavaEdges[num] or {})[d]
  if byEdge then
    return "leads into lava (edge remembered"
      .. (type(byEdge) == "table" and (", ripple " .. tostring(byEdge.ripple or "?")) or "") .. ")"
  end
  if M.edgeIsLava and M.edgeIsLava(num, d) then
    return "leads into lava (destination " .. tostring(M._exitTarget and M._exitTarget(num, d))
      .. " is a known lava room)"
  end
  -- LAVA BY THE GRID'S CELL (2026-12-14, review of 7931f2a1). An exit the prose gave has no number, so a lava
  -- room next door was no lava to the two tests above, and at 90% health the sweep walked in as an ordinary
  -- step: no plan, no cap, no two-rooms check. Refused here, the door is a crossing's door like any other
  -- (M._lavaCrossFind asks the same M._lavaStep), with the gate, the cap and the onward check.
  -- Not the door a glance showed as lava while its own crossing is still open: the tick takes that one to the
  -- gate itself (M._lavaCrossGlanced), and it becomes a lava edge the moment that crossing is refused.
  if M._lavaStep and M._lavaStep(num, d) and not (M._lavaGlancedOpen and M._lavaGlancedOpen(num, d)) then
    return "leads into lava (its cell on the grid is lava by another record)"
  end
  local planar = MAP.OFFSETS and MAP.OFFSETS[d]
  if not planar then
    -- up/in/out are never swept; `down` only from the holding room (no planar exit at all),
    -- which is the ripple entry.
    if d ~= "down" then return "non-planar (never swept)" end
    if roomHasPlanarExit(num) then return "down, but this room has planar exits" end
    return nil
  end
  if MAP.exitFitsGrid and not MAP.exitFitsGrid(num, d) then return "would leave the 4x4 grid" end
  return nil
end

local function usableUnexplored(num)
  local out = {}
  for _, d in ipairs(MAP.unexploredExits(num) or {}) do
    if not M._stepRefusal(num, d) then out[#out + 1] = d end
  end
  return out
end

-- A path step (short dir, e.g. "n"/"u") we're willing to WALK during backtrack /
-- patrol: planar only. The grid is flat and planar-connected; the ONE non-planar
-- walked edge is the holding room's down/up (the ripple entry). MAP.path is BFS over
-- walked edges and happily returns the `up` back to the holding room -- climbing out
-- of the grid. That was the "explorer went up" bug. Reject u/d/in/out here (the
-- forward descent `down` is handled by usableUnexplored, not by a path step).
local function planarStep(shortD)
  local nd = MAP.normDir and MAP.normDir(shortD)
  return nd ~= nil and MAP.OFFSETS ~= nil and MAP.OFFSETS[nd] ~= nil
end

-- THE WALLS THE SERVER NAMED, a session belief (never on the saved `ataxia` table): `noExit[room]
-- [longDir]` from Room.WrongDir only, and the wall count `streak`. Cleared at each ripple reset,
-- resume and `mnem explore`; `noExit` also by the once-per-ripple failed-exit rescue.
local function wallState()
  ataxiaTemp = ataxiaTemp or {}
  local w = ataxiaTemp.mnemWalls
  if type(w) ~= "table" then w = {}; ataxiaTemp.mnemWalls = w end
  if type(w.noExit) ~= "table" then w.noExit = {} end
  return w
end
M._wallState = wallState -- for the tests

-- A SENT MOVE THAT FAILED OR WAS GIVEN UP LEAVES THE DEAD RECKONING UNARMED (v4.7.606). drArm is set
-- when a sweep move is sent and the first room event after it is credited as the step; a refused move
-- then a `ql` (wallBreak, the exits ask) would be credited as one cell INTO the wall, and every later
-- cell is off by one. Called at each give-up: WrongDir, the move timeout, the ice/wall caps, a cap of
-- falls or gravehands. A retry re-sends through _exploreMove, which arms again.
local function disarmReckoning()
  if MAP and MAP.drDisarm then MAP.drDisarm() end
end
M._disarmReckoning = disarmReckoning

-- The same for a move of the swarm: a tumble that has begun is still on its way, and its landing counts.
function M._tacticalDisarm()
  if not (M.swarm and M.swarm.moveLocked and M.swarm.moveLocked()) then disarmReckoning() end
end

-- A real door out of `num`, the refused `dir` and every condemned door aside: a door into a room we
-- have not entered first, else a door into a mapped one; the hazards of M._stepRefusal (lava, the grid
-- edge) count in the first pass only. A door a glance showed 2+ greater elementals behind
-- (M._greaterHeld, v4.7.431) is never taken, in either pass. Short form, or nil when the room lists no
-- other door; the second value is "held" when the only doors left are held ones (v4.7.606).
local function realExitOut(num, dir)
  local r = MAP.rooms and MAP.rooms[num]
  if not r then return nil end
  local nref = (MAP.normDir and MAP.normDir(dir)) or dir
  local heldSeen = false
  for pass = 1, 2 do
    local fresh, known = {}, {}
    for d, dest in pairs(r.exits or {}) do
      local ok = d ~= nref and MAP.OFFSETS and MAP.OFFSETS[d] ~= nil
        and not (wallState().noExit[num] or {})[d]
        and (pass == 2 or not M._stepRefusal(num, d))
        and not (M.edgeIsLava and M.edgeIsLava(num, d))
        and not (M._lavaStep and M._lavaStep(num, d)) -- lava by the grid's cell too (2026-12-14)
      if ok and M._greaterHeld(num, d) and not M._greaterOld(num, d) then ok = false; heldSeen = true end
      if ok then
        local to = (type(dest) == "number" and dest ~= 0) and MAP.rooms[dest] or nil
        if to and to.visited then known[#known + 1] = d else fresh[#fresh + 1] = d end
      end
    end
    table.sort(fresh); table.sort(known)
    local pick = fresh[1] or known[1]
    if pick then return (MAP.shortDir and MAP.shortDir(pick)) or pick end
  end
  return nil, heldSeen and "held" or nil
end
M._realExitOut = realExitOut -- for the tests

-- A STEP THE SERVER REFUSED IS NEVER ROUTED AGAIN (v4.7.605). The current room's own pick
-- (usableUnexplored -> M._stepRefusal) always read `explore.failed`; the backtrack and the patrol
-- took their first step from MAP.path / MAP.pathKnown, which did not. pathKnown also infers a link
-- from a neighbour's reported opposite exit, so the refused exit came back on every call. Live,
-- 2026-12-04, ripple 44: "room clear -> moving n." / "wall (n, server) -> condemned;
-- rerouting." again and again in a room with exits northeast and south only, in fire.
-- Both route functions take this test as `blocked`. It reads ONLY what Room.WrongDir wrote: the
-- server's own word that the exit does not exist. The other marks in `explore.failed` (the move
-- timeout, the wall line, the ice-slip cap) can stand on a real exit -- a queue wipe or lag times
-- a walked edge out -- so they keep their old reach, the room's own pick (deep review of v4.7.605:
-- a timeout on a walked edge cut a part of the grid off for the rest of the ripple).
local function condemnedStep(num, dir)
  local f = wallState().noExit[num]
  if not f then return false end
  local nd = (MAP.normDir and MAP.normDir(dir)) or dir
  return f[nd] == true
end
M._condemnedStep = condemnedStep -- for the tests

-- THE SAME WALL THREE TIMES IS COUNTED (v4.7.605; the maintainer, 2026-12-04: "It should've
-- realized that after sending the message 3 to 5 times"). Each wall the server names (Room.WrongDir)
-- and each pick of an exit that is already condemned here counts, while the direction stays the
-- same and no ARRIVAL AFTER A MOVE comes between them. A look does not clear the count: under dead
-- reckoning a look can re-invent the room's number, and the refused direction is then not
-- condemned in the "new" room, so condemnedStep alone would let the loop through. condemnedStep
-- is the fix; this count (wallStreak, below) is the backstop for that and for any chooser that does
-- not ask condemnedStep: at WALL_STREAK_STOP the caller runs wallBreak. wallStreak returns the count
-- with this one.
-- NO MANUAL MOVE (the maintainer, 2026-12-04: "All you have to do is LOOK or QL, identify the room
-- exits, identify the room you already mapped and move to the room you haven't. There should be no
-- manual movement really required"). v4.7.605 stopped the sweep at the third refusal ("move by
-- hand"). Now the third refusal sends `ql`: the exits line adds the doors the room lists
-- (MAP.onExitsLine only ADDS outside dementia, so a phantom door that gmcp pushes again stays; only
-- noExit keeps the step out from it), the count starts again, and the next tick picks. A third refusal
-- within WALL_REREAD_FOR s of that look leaves through a real door of the room (realExitOut): any
-- door but the refused one moves us on, and the arrival ends the count. The look is keyed on time,
-- not on the room: under dead reckoning a look gives the room a new number, but an ARRIVAL after a move
-- clears it (v4.7.606, so a look in room A never makes room B skip its own). Only a room that lists
-- no other door stops the sweep, with why; a door held for greater elementals waits instead.
-- The phase-2 step runs the tick's gates first (navRefusal, denizens) and keeps the phase when one holds.
-- Returns nothing; the caller returns after it.
local function wallBreak(dir, n, what)
  local w = wallState()
  local t = (getEpoch and getEpoch()) or 0
  local here = MAP and MAP.current
  local at = tonumber(w.rereadAt)
  if not (at and t - at >= 0 and t - at <= WALL_REREAD_FOR) then
    w.streak = nil
    w.rereadAt = t
    M._exploreEcho("<red>" .. what .. " " .. tostring(dir) .. " " .. n .. " times<reset>: reading this room's exits"
      .. " again (<cyan>QL<reset>), then taking a real one.")
    send("ql", false)
    M._scheduleTick(WALL_LOOK_SETTLE)
    return
  end
  local out, why
  if here then out, why = realExitOut(here, dir) end
  if out then
    -- The sweep's own gates first: this step skipped them (v4.7.606). Keep the phase and the count.
    local nav = M._navRefusal()
    local busy = (not nav) and M._roomHasDenizens()
    if nav or busy then
      M._exploreEcho("<yellow>" .. what .. " " .. tostring(dir) .. " again<reset>: not leaving by " .. out .. " yet ("
        .. (nav or "denizens here") .. ").")
      M._scheduleTick()
      return
    end
    w.streak = nil
    w.rereadAt = nil
    M._exploreEcho("<red>" .. what .. " " .. tostring(dir) .. " again<reset> after a fresh look: leaving through "
      .. out .. " (a real exit of this room) to break the loop.")
    M._exploreMove(out)
    return
  end
  if why == "held" then
    M._exploreEcho("<yellow>" .. what .. " " .. tostring(dir) .. " again<reset>: the only other doors hold greater"
      .. " elementals, a crowd or a deadly room (glance) -- waiting, not stopping.")
    M._scheduleTick(WALL_HELD_WAIT)
    return
  end
  w.streak, w.rereadAt = nil, nil
  local r = here and MAP.rooms and MAP.rooms[here]
  local read = r and (next(r.exits or {}) ~= nil or r.exitsTextZero)
  -- No data is not the same answer as no exits (v4.7.260).
  -- A pause, not a stop (v4.7.665): the same dead end as "nowhere left to patrol", in the tower, with the
  -- basher on; the timed re-patrol of the pause tries this room again with a fresh wall count.
  M._exploreSweptPause("the server refused " .. tostring(dir) .. (read and " and this room lists no other exit"
    or " and no exits were read for this room"), "deadend")
end

local function wallStreak(dir)
  -- Consecutive refused picks in the SAME ROOM, whatever the direction (v4.7.606): two condemned doors
  -- picked in turn never reached 3 when the count was per direction. The last direction is kept.
  local nd = (MAP.normDir and MAP.normDir(dir)) or tostring(dir)
  local w = wallState()
  local s = w.streak
  local room = MAP and MAP.current
  if s and s.room == room and s.n then
    s.n = s.n + 1
    s.dir = nd
  else
    s = { room = room, dir = nd, n = 1 }
    w.streak = s
  end
  return s.n
end

-- THE WAY DOWN IS TAKEN AGAIN (2026-12-21). A tower death puts us back in the holding room, and its `down` is walked by then: no new
-- ground, and the backtrack and the patrol take planar steps only. A sweep started there said ON, "grid swept", and stood (live
-- 2026-12-17 09:51:42 and 2026-12-07 09:51:22). True when the walked `down` of `cur` may be taken:
--   * only from a room with no planar exit, and not while the game says "There are no obvious exits." there: between two ripples it is
--     the same room with the old `down` still on the map, and the sweep must stay in its pause until GO (M.exploreOnGo resumes from it);
--   * a start room of lava (live 2026-12-14 14:17:32) through the crossing's gate: it is the only door, and M.onLava leaves that room.
--     While the gate is closed the second value says why, and M._wayDownWaits holds the sweep.
local function wayDown(cur)
  local room = MAP.rooms[cur]
  if not (room.exits and room.exits.down and room.edges and room.edges.down) then return false end
  if room.exitsTextZero or roomHasPlanarExit(cur) then return false end
  if not M._stepRefusal(cur, "down") then return true end
  if ((M.explore.failed or {})[cur] or {}).down then return false end
  local lava = (M.explore.lavaEdges[cur] or {}).down or (M.edgeIsLava and M.edgeIsLava(cur, "down"))
  if not lava then return false end
  local ok, why = M._lavaCrossGate()
  if ok or M._lavaCrossState().down == cur then return true end
  return false, why
end

-- Next single-step short direction to sweep the grid: a usable unexplored exit of
-- the current room, else the first step toward the nearest visited room that has
-- one. nil when the reachable grid is fully swept.
function M._nextExploreStep()
  if not (MAP and MAP.current and MAP.rooms and MAP.rooms[MAP.current]) then return nil end
  local cur = MAP.current

  -- A DOOR A GLANCE SHOWED 2+ GREATER ELEMENTALS BEHIND WAITS (v4.7.431, user: "skip it for now").
  -- Two passes: first everything except those doors, here and as backtrack targets; then, only if
  -- the first pass found nothing, those doors too -- so the rule delays a room and never strands
  -- the sweep (the v4.7.319 lesson: a soft filter must have a way out). Greaters roam, so by the
  -- time we come back the room may hold one; the record expires and the door is glanced again.
  -- A door into a room that panicked us twice this ripple waits the same way (M._panicHeld, 2026-12-04).
  local un = usableUnexplored(cur)
  local free = {}
  for _, d in ipairs(un) do
    if not M._doorHeld(cur, d) then free[#free + 1] = d end
  end
  if #free > 0 then return MAP.shortDir(free[1]) end
  if wayDown(cur) then return "d" end

  local step = M._backtrackStep(cur, true)
  if step then return step end
  -- Second value "greater" or "panic": the caller (the tick) says why; `mnem explore status` also
  -- calls this, so the function itself stays silent.
  if #un > 0 then
    return MAP.shortDir(un[1]), (M._lookHeld(cur, un[1]) and "greater" or "panic")
  end
  step = M._backtrackStep(cur, false)
  return step, step and (M._lookHeld(cur, step) and "greater" or M._panicHeld(cur, step) and "panic") or nil
end

-- The room behind the door `d` of room `num`: over a walked door, else by the listed exit; nil when we cannot tell.
local function walkedTo(num, nd)
  local r = MAP.rooms and MAP.rooms[num]
  return r and r.edges and r.edges[nd] or nil
end
local function behindDoor(num, d)
  local nd = (MAP.normDir and MAP.normDir(d)) or d
  return walkedTo(num, nd) or M._exitTarget(num, nd)
end

-- A room that waits for the others: it panicked us twice or is a room of our death (M._panicHeldRoom), or a look through a walked door holds it (M._lookHeldRoom).
local function roomWaits(num) return M._panicHeldRoom(num) or M._lookHeldRoom(num) end

-- A step that no route takes: the server refused it (condemnedStep), or it is a door that we never walked and that the sweep gave up on from there
-- (M.explore.failed: a wall that stands, the ice, two timeouts). MAP.pathKnown offers such a door as a link between two rooms that we know, and nothing ended it:
-- it was tried again for ever (review of v4.7.860). A walked door with that mark stays open: a timeout can stand on a real exit (condemnedStep, above). So such a
-- door can still be tried without end (old, ledger T153).
local function noStep(num, d)
  if condemnedStep(num, d) then return true end
  local nd = (MAP.normDir and MAP.normDir(d)) or d
  return ((M.explore.failed or {})[num] or {})[nd] == true and not walkedTo(num, nd)
end

-- THE WAY ROUND A ROOM THAT WAITS (v4.7.860): the steps that a route to `goal` leaves out while there is another way. Every door that the sweep gave up on, walked
-- or not, and each room that waits; `goal` itself may wait. Before, only the SHORTEST way was looked at: led it through such a room, then the ground beyond it
-- counted as out of reach, and the sweep went through the room although a way round it was open.
local function roundTo(goal)
  return function(num, d)
    local nd = (MAP.normDir and MAP.normDir(d)) or d
    if condemnedStep(num, d) or ((M.explore.failed or {})[num] or {})[nd] == true then return true end
    local to = behindDoor(num, nd)
    return to ~= goal and roomWaits(to)
  end
end

-- The route to `num`, or nil: the way round, else the shortest one. Second value true: it leads through a room that waits (`num` itself does not count).
--   * Never first by a step that is not planar: that is the way up to the holding room.
--   * The walked graph first, then the known one, so a gap in the walked graph (an edge dropped in the demented tower) can't strand a placed room.
--   * REFUSE A PATH THAT WALKS INTO LAVA ANYWHERE (v4.7.256 checked the FIRST step; v4.7.319 checks every step it can resolve). The first-step rule relied on
--     "every step is re-decided on arrival" -- true, but a target whose only route runs THROUGH lava is re-selected on every arrival too: the livelock of
--     M._backtrackStep with the lava one hop further away. A hop that cannot be resolved is accepted (unknown is not lava).
local function routeTo(cur, num)
  for _, blocked in ipairs({ roundTo(num), noStep }) do
    local steps = MAP.path(cur, num, blocked)
      or (MAP.pathKnown and MAP.pathKnown(cur, num, blocked))
    if steps and #steps > 0 and planarStep(steps[1]) and M._pathIsLavaFree(cur, steps) then
      local at, through = cur, false
      for _, s in ipairs(steps) do
        at = behindDoor(at, s)
        if at == nil or at == num then break end
        through = through or roomWaits(at)
      end
      return steps, through
    end
  end
  return nil
end

-- Backtrack: BFS (over walked edges) to the nearest room that still has a usable unexplored
-- exit; take the first step of that path. `skipHeld`: a room whose only unexplored doors are
-- greater-held does not count as a target, nor does a room that waits itself (roomWaits), nor one
-- that only such a room leads to. Without it those are taken too, and the last kind last.
function M._backtrackStep(cur, skipHeld)
  local function hasTarget(num)
    if skipHeld and roomWaits(num) then return false end
    for _, d in ipairs(usableUnexplored(num)) do
      if not (skipHeld and M._doorHeld(num, d)) then return true end
    end
    return false
  end
  local best, bestCost
  for num, r in pairs(MAP.rooms) do
    -- NEVER TARGET A LAVA ROOM (v4.7.319, deep review, probe-confirmed LIVELOCK). A lava room
    -- with an unwalked exit of its own was a valid backtrack target, refused only at the FIRST
    -- step -- so from two rooms away the sweep walked adjacent, refused, fell into the patrol
    -- (which v4.7.318 taught to skip lava), stepped away, and the sweep step reset the patrol
    -- counters: `E -n-> NE -s-> E -n-> ...` for 24 ticks, no HP lost, no stop, MAX_PATROL_LOOPS
    -- never accruing. v4.7.318's patrol filter made that the ONLY outcome where the patrol used
    -- to walk in and pay once. The lava room's own doors are not the sweep's to finish.
    if r.visited and num ~= cur and hasTarget(num)
       and not (M.roomIsLava and M.roomIsLava(num)) then
      local steps, through = routeTo(cur, num)
      if steps and not (skipHeld and through) then
        local cost = #steps + (through and 100 or 0) -- through a room that waits: after every other target
        if not best or cost < bestCost then best, bestCost = steps, cost end
      end
    end
  end
  if best then return best[1] end
  return nil
end

-- Does this route cross a known lava edge or enter a known lava room at any hop we can
-- resolve? Pure; used by the sweep backtrack and the patrol.
function M._pathIsLavaFree(fromNum, steps)
  local node = fromNum
  for _, s in ipairs(steps) do
    if M.edgeIsLava and M.edgeIsLava(node, s) then return false end
    local r = MAP.rooms and MAP.rooms[node]
    local nd = MAP.normDir and MAP.normDir(s)
    local nxt = r and nd and ((r.edges and r.edges[nd]) or (M._exitTarget and M._exitTarget(node, nd)))
    if not nxt then return true end -- cannot resolve the next hop; nothing more to check
    if M.roomIsLava and M.roomIsLava(nxt) then return false end
    node = nxt
  end
  return true
end

-- The route the patrol may take to `num`, or nil. FILTER FIRST, THEN COMPARE LENGTHS (2026-12-21): every route
-- that M._nextPatrolStep compares has passed this, so a short way through lava is never "the nearest room".
--   * A lava room is no target (v4.7.318). The sweep and the backtrack learned this in v4.7.256; the patrol
--     round-robined every visited room INCLUDING the lava one, and a denizen left standing in it made that
--     room the one the patrol kept returning to: 5,890 unblockable on entry before a single swing. A boss that
--     spawns in lava is the crossing's work, not the patrol's.
--   * The rest as for the backtrack (routeTo). Second value, the group of M._nextPatrolStep: 3 when the room itself waits, 4 when there is no way round another
--     one that does; else nil.
local function patrolRoute(cur, num)
  if M.roomIsLava and M.roomIsLava(num) then return nil end
  local steps, through = routeTo(cur, num)
  return steps, steps and (through and 4 or roomWaits(num) and 3) or nil
end

-- Patrol step (boss hunt). Once the grid is swept there are no unexplored exits,
-- but a boss ripple (every 5th) spawns the boss at the end in some already-cleared
-- room -- so we re-visit every visited room once a loop (a refilling queue) and
-- let the basher clear whatever we find. Returns the first walked-edge step toward
-- the next room to re-check, or nil if nothing is reachable. Bumps `patrolLoops`
-- each time the queue refills (a full loop), which caps the fruitless hunt.
--
-- THE NEAREST ROOM FIRST (2026-12-21). The queue was walked in order of the room NUMBER, which says nothing
-- about where a room stands: on a 4x4 grid one loop took about 50 steps, and only the queue's head was struck
-- off, so a room we walked through was visited again. Now:
--   * each room we stand in leaves the queue, wherever it stands in it;
--   * a new target is the room with the shortest allowed route (patrolRoute). The rooms beside known lava stay
--     the first group (2026-12-21: what stood in the lava walks out into one of them), ties go to the lower number;
--   * a room held as in the sweep (M._panicHeldRoom: two panics, or the hit and run refused the way back in; and
--     M._lookHeldRoom) comes after them, and a room that only such a one leads to is the LAST group. It is mostly the room next door, so "the
--     nearest" walked straight back into it (the replay of 2026-12-14 15:43:53). A target that gets the hold on our way to it is chosen again;
--   * the target (`queue.head`) is kept until we reach it. Choosing again at each step could swing between two
--     rooms when a route falls back from the walked graph to the known one;
--   * a target whose route is gone is dropped, as before, so each choice ends in a room struck off. A room that
--     has no allowed route from HERE stays in the queue (from another room it can have one) until none is left.
-- The route searches run once for each new target, not at each step.
-- A dementia that ends inside a ripple leaves both kinds of room key on the map: the game's numbers and "dr:x,y" (005). Lua cannot compare
-- a number with a string: the tick died there, the next one was never set, and each watchdog tick died the same way (2026-12-21).
local function roomKeyLess(a, b)
  if type(a) == type(b) then return a < b end
  return type(a) == "number"
end

function M._nextPatrolStep()
  if not (MAP and MAP.current and MAP.rooms) then return nil end
  local cur = MAP.current
  if not M.explore.patrolQueue or #M.explore.patrolQueue == 0 then
    local fresh = {}
    for num, r in pairs(MAP.rooms) do
      -- Only re-visit 4x4 grid rooms; skip the pure-vertical holding room (a boss
      -- never spawns there, and pathing to it is what tried to walk `up`).
      if r.visited and num ~= cur and roomHasPlanarExit(num) then fresh[#fresh + 1] = num end
    end
    table.sort(fresh, roomKeyLess)
    M.explore.patrolQueue = fresh
    M.explore.patrolLoops = (M.explore.patrolLoops or 0) + 1
  end
  local queue = M.explore.patrolQueue
  for i = #queue, 1, -1 do
    local t = queue[i]
    if t == cur or not (MAP.rooms[t] and MAP.rooms[t].visited) or (M.roomIsLava and M.roomIsLava(t)) then
      table.remove(queue, i) -- reached it / it's gone / lava
    end
  end
  if queue.head ~= nil and queue.head == queue[1] then
    local steps, held = patrolRoute(cur, queue[1])
    if not steps then table.remove(queue, 1)
    elseif queue.headHeld or not held then queue.stepped = true; return steps[1] end
  end
  local best, bestAt, bestRank -- rank 1 beside lava, 2 any other, 3 held, 4 only through a held one
  for i, t in ipairs(queue) do
    local rank = M._besideLava(t) and 1 or 2
    if not best or rank <= bestRank then
      local steps, held = patrolRoute(cur, t)
      rank = held or rank
      if steps and (not best or rank < bestRank
          or (rank == bestRank and (#steps < #best or (#steps == #best and roomKeyLess(t, queue[bestAt]))))) then
        best, bestAt, bestRank = steps, i, rank
      end
    end
  end
  if not best then
    M.explore.patrolQueue = { stepped = queue.stepped } -- nothing left that we can reach: the loop is over
    return nil
  end
  local t = table.remove(queue, bestAt)
  table.insert(queue, 1, t)
  queue.head, queue.headHeld, queue.stepped = t, bestRank >= 3, true
  return best[1]
end

-- ---------------------------------------------------------------------------
-- THE LAVA CROSSING (2026-12-14)
-- ---------------------------------------------------------------------------
-- The maintainer, 2026-12-14: "why did I have to MANUALLY move it through a lava room?" and "do what you
-- believe is best for lava rooms that achieves completing the wade without dying"
-- (kb/raw/live/explorer_lava_manual_2026-12-14.txt: unswept rooms behind lava, "every remaining exit was
-- refused ... leads into lava (destination 69222 is a known lava room)", and the sweep stopped).
--
-- ONE DECISION, AND NOTHING ELSE CHANGES. When no lava-free step reaches the work that is left, the sweep or
-- the patrol may take ONE step into ONE known lava room. The way OUT of the lava is the code that was there
-- before (M.onLava): this block only hands it the onward door, as the plan a glance already makes
-- (ataxiaTemp.mnemLavaPlan). No watch, no second send, no new stop: three rewrites of the way out each
-- brought about six HIGH faults (.claude/AGENTS.md, "A small change on a proven path").
--
-- THE RULES, each with its reason (.claude/projects/mnemosyne/07-explorer.md, "The lava crossing"):
--   1. Only a lava room whose exits we know, by an onward door that does not lead into known lava. Two lava
--      rooms in a row are refused: 09:09:55 and 09:09:56 cost 9292 of 13277 health in one second.
--   2. The gate, at the door: no denizen here, health not hidden, cured, bleeding under the bar (M._bleedBars), no fracture hold,
--      and health >= max(90%, escape line + one lava tick + 5%). The tick is this ripple's measured one
--      (basher/001, ataxiaTemp.lavaTickSeen), else 35% of our maximum health (lavaTick).
--   3. A gate not met in 60 s refuses that crossing for the ripple, with one echo; the sweep then pauses as
--      before (v4.7.665). A gap in the asking (a fight, a hold) starts the 60 s again.
--   4. At most two crossings a ripple. A crossing sent again from the same door before we splashed is the
--      same crossing.
--   5. Every decision is one echo and one decision-log row.
-- A FILE LOCAL, NEVER A FIELD OF M: M is ataxia.mnemosyne, which is saved, and a table of constants on it
-- comes back from the disk over the code's own values at the next load (review of 4f795175).
local LAVA_CROSS = { MAX = 2, WAIT = 60, HP = 90, MARGIN = 5, TICK = 5890, GAP = 5, POLL = 1.5 }
M._LAVA_CROSS = nil -- the first build put it there: off the saved table

-- One hit of the lava: this ripple's measured one, else 35% of our maximum health (OURS: 9614 of 27474, 9506 of 27165, 4646 of 13277, each
-- within 2 points of 0.35 x maximum; kb/mechanics/tower-lava.md). LAVA_CROSS.TICK only when the maximum is not known. Until v4.7.809 the fixed 5890 stood
-- for everyone: a small pool (8457) was refused every crossing, a large one was asked for too little.
local function lavaTick()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local max = tonumber(v and v.maxhp) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp)
  local seen = tonumber(ataxiaTemp and ataxiaTemp.lavaTickSeen)
  if seen then return seen, max end
  return max and max > 0 and math.floor(max * 0.35) or LAVA_CROSS.TICK, max
end

-- Session state of the ripple (never on the saved M.explore): n = crossings sent, refused[key] = why,
-- wait = { key, at, last }, sent = { key, at }, said = { ... }, glanced[key] = { via, dir } (each door a
-- glance showed as lava). Cleared by M.onRippleReset and at a load.
local function lavaCrossState()
  ataxiaTemp = ataxiaTemp or {}
  local c = ataxiaTemp.mnemLavaCross
  if type(c) ~= "table" then c = { n = 0 }; ataxiaTemp.mnemLavaCross = c end
  if type(c.refused) ~= "table" then c.refused = {} end
  if type(c.said) ~= "table" then c.said = {} end
  if type(c.glanced) ~= "table" then c.glanced = {} end
  c.n = tonumber(c.n) or 0
  return c
end
M._lavaCrossState = lavaCrossState -- for the tests

local function lavaCrossSay(action, text)
  M._exploreEcho("<indian_red>LAVA<reset> -- " .. text)
  if ataxia_decision then ataxia_decision("explore", action, "lava crossing: " .. text) end
end

-- IS THE CELL (x, y) OF THE GRID LAVA BY ANY RECORD? An exit the prose gave carries no room number (its
-- destination is 0), so a lava room next door is invisible to M.edgeIsLava and to the walked edges; the map's
-- own coordinates still place it (review of 4f795175: a crossing planned straight into a second known lava
-- room). The records: a lava room at that cell; a remembered lava edge that points into it; a door a glance
-- showed as lava that points into it. Returns true and which record, or false. Pure.
local function lavaAtCell(x, y)
  if x == nil or y == nil then return false end
  local rooms = MAP.rooms or {}
  for key in pairs(M.explore.lavaRooms or {}) do
    local r = rooms[key]
    if r and r.x == x and r.y == y then return true, "a lava room" end
  end
  local function pointsHere(from, d)
    local r, off = rooms[from], MAP.OFFSETS and MAP.OFFSETS[d]
    return r and off and r.x ~= nil and r.y ~= nil and r.x + off[1] == x and r.y + off[2] == y
  end
  for from, tbl in pairs(M.explore.lavaEdges or {}) do
    for d in pairs(tbl) do
      if pointsHere(from, d) then return true, "a lava edge" end
    end
  end
  local c = ataxiaTemp and ataxiaTemp.mnemLavaCross
  for _, g in pairs((type(c) == "table" and type(c.glanced) == "table" and c.glanced) or {}) do
    if pointsHere(g.via, g.dir) then return true, "a glanced lava door" end
  end
  return false
end
M._lavaAtCell = lavaAtCell -- for the tests

-- The room the map holds one step `dir` from `num`: the walked edge, the exit's own number, or (an exit of the
-- prose has none) the room at that cell of the grid. nil when the map holds none.
local function roomBeyond(num, dir)
  local r = MAP.rooms and MAP.rooms[num]
  if not r then return nil end
  local to = (r.edges and r.edges[dir]) or M._exitTarget(num, dir)
  if to ~= nil then return to end
  local off = MAP.OFFSETS and MAP.OFFSETS[dir]
  if not (off and r.x ~= nil and r.y ~= nil) then return nil end
  for key, o in pairs(MAP.rooms) do
    if o ~= r and o.x == r.x + off[1] and o.y == r.y + off[2] then return key end
  end
  return nil
end

-- Does this step put us in known lava? The remembered edge or a known lava destination (M.edgeIsLava), a
-- walked edge into a lava room, or the cell it leads to on the grid (lavaAtCell). A room with no coordinates
-- yet, or a step that is not planar, is "not known": the caller treats unknown as it did before.
local function lavaStep(num, dir)
  if M.edgeIsLava(num, dir) then return true end
  local r = MAP.rooms and MAP.rooms[num]
  local nd = (MAP.normDir and MAP.normDir(dir)) or dir
  local nb = r and r.edges and r.edges[nd]
  if nb ~= nil and M.roomIsLava(nb) then return true end
  local off = MAP.OFFSETS and MAP.OFFSETS[nd]
  if r and off and r.x ~= nil and r.y ~= nil then return (lavaAtCell(r.x + off[1], r.y + off[2])) end
  return false
end
M._lavaStep = lavaStep -- for the tests

-- A step the route to a crossing's door may not take: a wall the server named, known lava, and a door the
-- sweep gave up on from that room (M.explore.failed: the wall line, the ice-slip cap, the move timeout).
-- Without the last, a walk whose first step had just failed was chosen again on every tick (review of 4f795175).
-- A door a glance showed as lava whose crossing was not refused: the glanced flow owns it (M._lavaCrossGlanced).
function M._lavaGlancedOpen(num, dir)
  local c = ataxiaTemp and ataxiaTemp.mnemLavaCross
  if type(c) ~= "table" or type(c.glanced) ~= "table" then return false end
  local nd = (MAP.normDir and MAP.normDir(dir)) or dir
  -- WALKED: THE GLANCED FLOW IS OVER, the patrol's crossing owns the door (v4.7.830). Live, 2026-12-23 12:18:05: a retreat took us back out of
  -- lava room 68776, this door stayed "open" for a flow that takes only a door not walked yet, and room 68768 behind it was never asked for:
  -- five loops, then the pause, until the maintainer walked through by hand at 12:23:14.
  local r = MAP.rooms and MAP.rooms[num]
  if r and r.edges and r.edges[nd] ~= nil then return false end
  local key = tostring(num) .. ":" .. tostring(nd)
  return c.glanced[key] ~= nil and not (type(c.refused) == "table" and c.refused[key])
end

local function lavaFreeBlocked(num, dir)
  local nd = (MAP.normDir and MAP.normDir(dir)) or dir
  local failed = M.explore.failed and M.explore.failed[num]
  return condemnedStep(num, dir) or (failed and failed[nd] == true) or lavaStep(num, dir)
end

-- A walked, planar route that enters no known lava; {} when we stand there; nil when there is none. Round each room that waits, when there is such a way.
local function lavaFreePath(from, to)
  if from == to then return {} end
  local round = roundTo(to)
  local steps = MAP.path(from, to, function(num, dir) return lavaFreeBlocked(num, dir) or round(num, dir) end)
    or MAP.path(from, to, lavaFreeBlocked)
  if not steps then return nil end
  for _, s in ipairs(steps) do
    if not planarStep(s) then return nil end
  end
  return steps
end

local function sortedKeys(a, b)
  local out, seen = {}, {}
  for _, t in ipairs({ a or {}, b or {} }) do
    for k in pairs(t) do
      if not seen[k] then seen[k] = true; out[#out + 1] = k end
    end
  end
  table.sort(out, function(x, y) return tostring(x) < tostring(y) end)
  return out
end

-- The onward door of lava room `L`, entered from `A` by `d`. Returns the door (long), the room behind it
-- (or nil when its number is not known) and the kind of work there: "unswept" (a room we have not entered)
-- or, with `patrolToo`, "patrol" (a visited room that no lava-free route reaches). Else nil and, when the
-- crossing can never be taken, why. Pure.
function M._lavaCrossOnward(cur, A, d, L, patrolToo)
  local rL = (L ~= nil and MAP.rooms and MAP.rooms[L]) or nil
  local dirs = rL and sortedKeys(rL.exits) or {}
  if #dirs == 0 then return nil, nil, nil, "its exits are not known" end
  local back = MAP.OPPOSITE and MAP.OPPOSITE[d]
  local failed = (M.explore.failed and M.explore.failed[L]) or {}
  local lavaOn, patrolF, patrolB = {}, nil, nil
  for _, f in ipairs(dirs) do
    local B = roomBeyond(L, f)
    local isBack = (B ~= nil and B == A) or (B == nil and f == back)
    if MAP.OFFSETS and MAP.OFFSETS[f] and not isBack and not condemnedStep(L, f) and not failed[f]
       and not (MAP.exitFitsGrid and not MAP.exitFitsGrid(L, f)) then
      if lavaStep(L, f) then
        lavaOn[#lavaOn + 1] = MAP.shortDir(f)
      else
        local rB = (B ~= nil and MAP.rooms[B]) or nil
        if not (rB and rB.visited) then return f, B, "unswept" end
        if not patrolF and not M.roomIsLava(B) and not lavaFreePath(cur, B) then patrolF, patrolB = f, B end
      end
    end
  end
  if patrolF then
    if patrolToo then return patrolF, patrolB, "patrol" end
    return nil -- work for the patrol, not for the sweep: not refused
  end
  if #lavaOn > 0 then
    return nil, nil, nil, "two lava rooms in a row (its door " .. table.concat(lavaOn, ", ") .. " leads into lava too)"
  end
  return nil -- a dead end, or every room behind it is reached without lava: nothing to cross for
end

-- The nearest crossing from `cur`: a visited room `via` that a lava-free route reaches, its door `dir` into
-- the known lava room `lava`, and the onward door `fwd`. Returns the crossing (or nil) and the list of
-- crossings that can never be taken, each { key, via, dir, room, why }. Pure: the caller records and says.
function M._lavaCrossFind(cur, patrolToo)
  local refusals, best = {}, nil
  if not (cur ~= nil and MAP and MAP.rooms and MAP.rooms[cur]) then return nil, refusals end
  local st = lavaCrossState()
  for _, A in ipairs(sortedKeys(MAP.rooms)) do
    local rA = MAP.rooms[A]
    local steps = rA.visited and not M.roomIsLava(A) and lavaFreePath(cur, A) or nil
    if steps then
      local failed = (M.explore.failed and M.explore.failed[A]) or {}
      for _, d in ipairs(sortedKeys(rA.exits, rA.edges)) do
        local key = tostring(A) .. ":" .. tostring(d)
        if MAP.OFFSETS and MAP.OFFSETS[d] and not st.refused[key] and lavaStep(A, d)
           and not M._lavaGlancedOpen(A, d) and not condemnedStep(A, d) and not failed[d] then
          local L = roomBeyond(A, d)
          local fwd, beyond, kind, why = M._lavaCrossOnward(cur, A, d, L, patrolToo)
          if fwd then
            if not best or #steps < #best.steps then
              best = { key = key, via = A, dir = d, lava = L, fwd = fwd, beyond = beyond, kind = kind, steps = steps }
            end
          elseif why then
            refusals[#refusals + 1] = { key = key, via = A, dir = d, room = L, why = why }
          end
        end
      end
    end
  end
  return best, refusals
end

-- The health the gate asks for, in percent, and the parts of the sum. Over 100 means "never".
function M._lavaCrossNeed()
  local S = M.swarm
  local esc = tonumber(S and S.escapeLine and S.escapeLine()) or 35
  local tick, max = lavaTick()
  if not max or max <= 0 then return 101, "our maximum health is not known" end
  local tickPct = math.ceil(tick * 100 / max)
  -- A bleeding under the bar does not hold us, but its next tick lands in the lava with us.
  local bleed = (M._bleeding())
  local bleedPct = bleed > 0 and math.ceil(bleed * 100 / max) or 0
  local need = math.max(LAVA_CROSS.HP, esc + tickPct + bleedPct + LAVA_CROSS.MARGIN)
  return need, "escape line " .. esc .. "% + one lava tick " .. tickPct .. "% (" .. tick .. ") + "
    .. (bleedPct > 0 and ("one bleeding tick " .. bleedPct .. "% + ") or "") .. LAVA_CROSS.MARGIN .. "%"
end

-- THE GATE. May we step into lava from this room now? Pure. Returns true, nil and the health needed, or
-- false, why, the health needed and "never" when waiting cannot change the answer.
function M._lavaCrossGate()
  local need, sum = M._lavaCrossNeed()
  -- Never out of a lava room into another: two in a row is the one thing this block must not do.
  -- A lava ROOM under our feet is never. The burn of a splash 6 s ago is a wait: it ends by itself (M.roomLava), and the crossing's 60 s
  -- bound holds it. Refusing that as "never" refused the way back of an early crossing for the whole ripple (review of 122e002a).
  if MAP and M.roomIsLava(MAP.current) then return false, "we stand in lava", need, "never" end
  if M.roomLava() then return false, "the lava still burns us", need end
  if M._roomHasDenizens() then return false, "a denizen is here", need end
  if need > 100 then return false, "it needs " .. need .. "% health (" .. sum .. ")", need, "never" end
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then return false, "our health is hidden (" .. tostring(hidden) .. ")", need end
  local S = M.swarm
  local affs = (S and S._blockingAffs and S._blockingAffs()) or {}
  if #affs > 0 then return false, "not cured (" .. table.concat(affs, ", ") .. ")", need end
  local bleed, over = M._bleeding()
  if over then return false, "bleeding " .. bleed, need end
  if mnemDeathsDemise then
    local frac, list = M._fractureStacks()
    if frac > 0 then return false, "fractures not cured (" .. list .. ")", need end
  end
  local hp = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)
  if not hp or hp <= 0 then return false, "our health is not known", need end
  if hp < need then return false, "health " .. hp .. "% is under " .. need .. "% (" .. sum .. ")", need end
  return true, nil, need
end

-- The sweep's own step `dir` out of `here` leads into known lava (or into the lava a glance planned), and the
-- gate does not hold: why. Else nil. M._exploreMove asks it for every step that is not the swarm's, so a
-- retry of a crossing (the move timeout, an ice slip) never walks in at a health the first send was refused.
function M._lavaStepHeld(here, dir)
  local nd = MAP.normDir and MAP.normDir(dir)
  if not (here ~= nil and nd and MAP.OFFSETS and MAP.OFFSETS[nd]) then return nil end
  local plan = ataxiaTemp and ataxiaTemp.mnemLavaPlan
  local planned = plan and plan.room == here and plan.dir == nd
  if not (lavaStep(here, nd) or planned) then return nil end
  local ok, why = M._lavaCrossGate()
  if ok then return nil end
  -- The step is held, so the crossing that planned it is over for now: its own plan goes (a glance's plan
  -- stays; the glanced door is asked again on the next tick).
  if planned and plan.cross then ataxiaTemp.mnemLavaPlan = nil end
  return why
end

local function lavaCrossName(c)
  return "lava room " .. tostring(c.lava or c.room or "?") .. " (" .. MAP.shortDir(c.dir) .. " of " .. tostring(c.via) .. ")"
end

-- THE ONLY DOOR LEADS INTO LAVA AND THE GATE IS CLOSED (review 3 of v4.7.801). Without this the sweep used up its patrols in the
-- holding room in about 150 s, said "nowhere left to patrol" and stood: under Bravado, whose hidden health closes the gate for the whole
-- ripple, and with a maximum health of which one tick needs more than 100%. So it says why once and looks again. After LAVA_CROSS.WAIT s the
-- step goes when only the gate's own sum or a hidden number is in the way: cured, no bleeding over the bar, and LAVA_CROSS.HP % by the
-- number that the safeties read. We walked this door at the start of the ripple. True: a tick is scheduled.
function M._wayDownWaits()
  local cur = MAP and MAP.current
  if not (cur and MAP.rooms and MAP.rooms[cur]) then return false end
  local ok, why = wayDown(cur)
  local st = lavaCrossState()
  if ok or not why then st.downAt = nil; return false end
  if not st.downAt then
    st.downAt = nowE()
    lavaCrossSay("hold", "the way down is a lava room, the only door; waiting: " .. tostring(why) .. ".")
  end
  if nowE() - st.downAt >= LAVA_CROSS.WAIT and not M.roomLava() and not M._roomHasDenizens() then
    local affs = (M.swarm and M.swarm._blockingAffs and M.swarm._blockingAffs()) or {}
    local _, over = M._bleeding()
    local frac = mnemDeathsDemise and M._fractureStacks() or 0
    local hp = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp) or 0
    if #affs == 0 and not over and frac == 0 and hp >= LAVA_CROSS.HP then
      st.down, st.downAt = cur, nil
      lavaCrossSay("cross", "going down at " .. math.floor(hp) .. "%: it is the only door, and " .. tostring(why) .. ".")
      return false
    end
  end
  M._holdWait("lava")
  return true
end

-- Refuse this crossing for the ripple. A door a glance showed as lava is remembered as a lava edge from here
-- on, so the sweep's own pick (M._stepRefusal) leaves it alone, and its plan is dropped.
local function lavaCrossRefuse(c, why, quiet)
  local st = lavaCrossState()
  st.refused[c.key] = why
  if st.wait and st.wait.key == c.key then st.wait = nil end
  if c.glanced then
    M.explore.lavaEdges[c.via] = M.explore.lavaEdges[c.via] or {}
    M.explore.lavaEdges[c.via][c.dir] = { at = nowE(), cur = c.lava,
      ripple = tonumber(M.run and M.run.ripple) or 0, why = "glanced" }
  end
  -- The plan for this door goes with the crossing, glanced or not: left set, a later entry by the same door
  -- would take an onward door that was chosen before we knew more (review of 7931f2a1).
  local plan = ataxiaTemp.mnemLavaPlan
  if plan and plan.room == c.via and plan.dir == c.dir then ataxiaTemp.mnemLavaPlan = nil end
  if not quiet then
    lavaCrossSay("hold", "not crossing " .. lavaCrossName(c) .. " this ripple: " .. tostring(why) .. ".")
  end
end

-- Did we splash through this crossing's door since it was last sent? The lava room's own record when its
-- number is known; else the inbound edge that M.onLava writes on the splash ("walked in"), which needs no
-- number (a glanced door of the prose has none: review of 7931f2a1). nil when it was never sent.
local function lavaCrossSplashed(c)
  local st = lavaCrossState()
  local prev = st.sent
  if not (prev and prev.key == c.key) then return nil end
  local rec = c.lava ~= nil and M.explore.lavaRooms[c.lava] or nil
  if type(rec) == "table" and tonumber(rec.at) and rec.at >= prev.at then return true end
  local edge = (M.explore.lavaEdges[c.via] or {})[c.dir]
  if type(edge) == "table" and edge.why == "walked in" and tonumber(edge.at) and edge.at >= prev.at then return true end
  return false
end

-- At the door of a crossing: the cap, the gate and its 60 s, then the one step. Returns "moved", "wait" (a
-- tick is scheduled) or nil (refused for the ripple: the caller goes on as if there were no crossing).
function M._lavaCrossAtDoor(c)
  local st = lavaCrossState()
  local nowT = nowE()
  local cur = MAP.current
  local short = MAP.shortDir(c.dir)
  -- The same crossing sent again before we splashed (a lost step) is not a second crossing.
  local again = lavaCrossSplashed(c) == false
  if st.n >= LAVA_CROSS.MAX and not again then
    local quiet = st.said.cap
    st.said.cap = true
    lavaCrossRefuse(c, LAVA_CROSS.MAX .. " crossings this ripple already", quiet)
    return nil
  end
  local ok, why, need, never = M._lavaCrossGate()
  -- A STEP THAT CANNOT BE SENT NOW IS A REASON LIKE ANY OTHER (review of 4f795175: it came back as a silent
  -- "wait", with no echo and no bound): a tumble in flight waits in the same 60 s; a wall the server named or a
  -- door the sweep gave up on refuses the crossing.
  if ok then
    local S = M.swarm
    local failed = M.explore.failed and M.explore.failed[cur]
    if condemnedStep(cur, c.dir) or (failed and failed[c.dir]) then
      ok, why, never = false, "the door " .. short .. " did not let us through", "never"
    elseif S and S.moveLocked and S.moveLocked() then
      ok, why = false, "a tumble is in flight"
    end
  end
  if not ok then
    if never then
      lavaCrossRefuse(c, why)
      return nil
    end
    local w = st.wait
    if not (w and w.key == c.key and nowT - (tonumber(w.last) or 0) <= LAVA_CROSS.GAP) then
      w = { key = c.key, at = nowT }
      st.wait = w
      lavaCrossSay("hold", "the crossing through " .. lavaCrossName(c) .. " waits: " .. tostring(why)
        .. " (at most " .. LAVA_CROSS.WAIT .. " s).")
    end
    w.last = nowT
    if nowT - w.at >= LAVA_CROSS.WAIT then
      lavaCrossRefuse(c, tostring(why) .. ", for " .. LAVA_CROSS.WAIT .. " s")
      return nil
    end
    M._holdWait("lava") -- looks again after LAVA_CROSS.POLL s (1.5), and may sip toward the gate's health (030)
    return "wait"
  end
  st.wait = nil
  -- THE ONWARD DOOR GOES TO M.onLava AS THE PLAN (the mechanism of the glance, v4.7.318): matched there to
  -- this entry, checked against the lava room's real exits and against known lava, and spent on the splash.
  local glancedPlan = ataxiaTemp.mnemLavaPlan
  if not c.glanced then
    ataxiaTemp.mnemLavaPlan = { room = c.via, dir = c.dir, fwd = c.fwd, at = nowT, cross = true }
  end
  if M.explore.sweptPause then M._sweptPauseEnd("a lava crossing") end
  M._exploreMove(short)
  if not (M.explore.moving and M.explore.fromRoom == cur and M.explore.fromDir == short) then
    -- The sender still held the step (its own echo says why): nothing is counted, and this crossing is over.
    if not c.glanced then ataxiaTemp.mnemLavaPlan = glancedPlan end
    lavaCrossRefuse(c, "the step " .. short .. " was not sent")
    return nil
  end
  if not again then st.n = st.n + 1 end
  st.sent = { key = c.key, at = nowT }
  do -- the far side starts its own loop: a look that ended, a loop that walked belong to this side
    local lk = ataxiaTemp and ataxiaTemp.mnemLavaLook
    if type(lk) == "table" then lk.ended, lk.stepped = nil, nil end
  end
  if c.kind == "patrol" then -- the far side gets its own patrol before the way back is asked
    M.explore.patrolLoops, M.explore.patrolQueue = 0, nil
  end
  local hp = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)
  lavaCrossSay("cross", "crossing " .. st.n .. "/" .. LAVA_CROSS.MAX .. " through " .. lavaCrossName(c)
    .. ": in by " .. short .. ", out by " .. (c.fwd and MAP.shortDir(c.fwd) or "the way back (a dead end)")
    .. " (health " .. tostring(hp) .. "%, needed " .. tostring(need) .. "%; "
    .. (c.kind == "patrol" and "rooms no lava-free route reaches" or (c.glanced and "the sweep's next door" or "unswept rooms behind it"))
    .. ").")
  return "moved"
end

-- THE TICK'S QUESTION, asked only when no lava-free step is left: is there a crossing to take? `patrolToo`:
-- also one that only reaches visited rooms (asked where the patrol would otherwise pause). Returns "moved",
-- "wait" or nil (nothing to do here: the tick goes on as before).
function M._lavaCrossTick(patrolToo)
  local cur = MAP and MAP.current
  local st = lavaCrossState()
  local c, refusals = M._lavaCrossFind(cur, patrolToo)
  for _, r in ipairs(refusals) do lavaCrossRefuse(r, r.why) end
  if not c then return nil end
  if c.via ~= cur then
    -- The cap is asked BEFORE the walk: no walk to a door that will refuse us (review of 4f795175).
    if st.n >= LAVA_CROSS.MAX and lavaCrossSplashed(c) ~= false then
      local quiet = st.said.cap
      st.said.cap = true
      lavaCrossRefuse(c, LAVA_CROSS.MAX .. " crossings this ripple already", quiet)
      return nil
    end
    -- Walk to its door first, by the lava-free route; every arrival asks again.
    if st.said.plan ~= c.key then
      st.said.plan = c.key
      lavaCrossSay("walk", "no lava-free step is left; going to " .. tostring(c.via) .. " to cross "
        .. lavaCrossName(c) .. ".")
    end
    if M.explore.sweptPause then M._sweptPauseEnd("a lava crossing") end
    if M._walkPrepared(c.steps[1]) then return "wait" end
    M._exploreMove(c.steps[1])
    if not M.explore.moving then
      -- Not sent (a tumble in flight; a wall says so itself): say it once, and ask again.
      local nowT, wkey = nowE(), c.key .. "/walk"
      local w = st.wait
      if not (w and w.key == wkey and nowT - (tonumber(w.last) or 0) <= LAVA_CROSS.GAP) then
        w = { key = wkey, at = nowT }
        st.wait = w
        lavaCrossSay("hold", "the step " .. tostring(c.steps[1]) .. " toward " .. tostring(c.via)
          .. " was not sent; asking again (at most " .. LAVA_CROSS.WAIT .. " s).")
      end
      w.last = nowT
      if nowT - w.at >= LAVA_CROSS.WAIT then
        st.wait = nil
        lavaCrossRefuse(c, "the walk to its door was not sent for " .. LAVA_CROSS.WAIT .. " s")
        return nil
      end
      M._scheduleTick(LAVA_CROSS.POLL)
      return "wait"
    end
    return "moved"
  end
  return M._lavaCrossAtDoor(c)
end

-- The sweep's next door is one a glance showed as lava (the plan of M._glanceResolve): the same gate, cap and
-- 60 s as any crossing, instead of walking in at once at any health (v4.7.318). Returns as M._lavaCrossAtDoor.
function M._lavaCrossGlanced(plan)
  local c = { key = tostring(plan.room) .. ":" .. tostring(plan.dir), via = plan.room, dir = plan.dir,
    lava = roomBeyond(plan.room, plan.dir), fwd = plan.fwd, glanced = true, steps = {} }
  local st = lavaCrossState()
  st.glanced[c.key] = { via = c.via, dir = c.dir } -- a record of lava, for every later plan (lavaAtCell)
  if st.refused[c.key] then
    lavaCrossRefuse(c, st.refused[c.key], true)
    return nil
  end
  -- ITS EXITS MUST BE KNOWN (review of 7931f2a1). A glance that saw the lava line and timed out before the
  -- exits line leaves `fwd` nil, as a dead end does, and the two-rooms check below had nothing to check. Known
  -- means: this glance got its exits line (g.exits, also "no obvious exits"), or the map holds the room's
  -- exits. Else: glance once more (twice at most), then refuse the crossing, said.
  if not c.fwd then
    local g = M.explore.glance
    local seen = g and g.room == c.via and g.dir == c.dir and type(g.exits) == "table"
    local rL = c.lava ~= nil and MAP.rooms and MAP.rooms[c.lava] or nil
    local mapped = rL and rL.visited and next(rL.exits or {}) ~= nil
    if not (seen or mapped) then
      st.reglance = type(st.reglance) == "table" and st.reglance or {}
      local n = (tonumber(st.reglance[c.key]) or 0) + 1
      st.reglance[c.key] = n
      if n > 2 then
        lavaCrossRefuse(c, "its exits are not known (the glance gave no exits line " .. (n - 1) .. " times)")
        return nil
      end
      lavaCrossSay("hold", "the glance at " .. lavaCrossName(c) .. " gave no exits line; glancing again before any crossing.")
      ataxiaTemp.mnemLavaPlan = nil
      M.explore.glance = nil
      if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
      return nil
    end
  end
  -- THE ONWARD DOOR MUST NOT LEAD INTO LAVA BY ANY RECORD. The glanced room has no number when the exit came
  -- from the prose, so its cell is reckoned from ours: one step `dir`, then one step `fwd`.
  local onLava = c.fwd and c.lava ~= nil and lavaStep(c.lava, c.fwd)
  if c.fwd and not onLava then
    local r0 = MAP.rooms and MAP.rooms[c.via]
    local o1, o2 = MAP.OFFSETS and MAP.OFFSETS[c.dir], MAP.OFFSETS and MAP.OFFSETS[c.fwd]
    if r0 and o1 and o2 and r0.x ~= nil and r0.y ~= nil then
      onLava = (lavaAtCell(r0.x + o1[1] + o2[1], r0.y + o1[2] + o2[2]))
    end
  end
  if onLava then
    lavaCrossRefuse(c, "two lava rooms in a row (its door " .. MAP.shortDir(c.fwd) .. " leads into lava too)")
    return nil
  end
  return M._lavaCrossAtDoor(c)
end

-- ---------------------------------------------------------------------------
-- THE LOOK INTO THE LAVA (2026-12-21)
-- ---------------------------------------------------------------------------
-- The maintainer, live: "right now we are searching for the last mob in all of the rooms, but we know it is in the lava room ...
-- we can go next to the lava room and GLANCE in that direction and confirm". The raw record: the glance of 11:35:19 named an
-- accursed skeleton in lava room 65961, we forgot it, and the patrol walked 38 s through every other room.
--
-- WHEN: the grid is swept and a loop of the patrol starts, and once more when that loop found nothing. WHAT: walk by the lava-free route to the nearest room with a
-- door into each known lava room, GLANCE through it, and read the count (M._denizensInGlance).
--   Empty        -> say so, patrol, the rooms beside the lava first (what left the lava stood next door in at least 11 of 12 cases).
--   Denizens     -> wait beside the door, glance every EVERY s, at most WATCH s. We heal there, and what comes out is fought
--                   here as in any room. Still in the lava after that: said, one loop of the patrol, then the next look.
--   Seen in the lava, now gone, and not in a room beside it -> the crossing (M._lavaCrossTick, with its gate and its cap) is asked
--                   now and not after the whole loop: it can stand in a room that only the lava reaches (it did, 11:39:24).
-- WE NEVER FIGHT IN THE LAVA, AND M.onLava IS NOT TOUCHED. Measured, OURS (07-explorer.md, "The look into the lava"): one hit for
-- each entry, 35% of our health; 12 of 14 denizens seen in lava were found outside it later, 0 of 14 had to be killed in it.
local LAVA_LOOK = { WATCH = 45, EVERY = 4, WATCHES = 6, TRIES = 2, WALKS = 3, GAP = 6 }

-- Session state of the ripple: seen[id] = { n, what, gone }, looked[id] and tries[id] of this round, watch = { id, via, dir, lava,
-- n, at, last, next }, watches, walks, said; stepped/ended: the loop walked, its last look runs; crossing: a crossing of the patrol is
-- under way; crossed: the early one was asked. Cleared by M.onRippleReset and at a load.
local function lavaLookState()
  ataxiaTemp = ataxiaTemp or {}
  local k = ataxiaTemp.mnemLavaLook
  if type(k) ~= "table" then k = { watches = 0, walks = 0 }; ataxiaTemp.mnemLavaLook = k end
  for _, f in ipairs({ "seen", "looked", "tries", "said", "stale" }) do
    if type(k[f]) ~= "table" then k[f] = {} end
  end
  return k
end
M._lavaLookState = lavaLookState -- for the tests

local function lavaLookSay(action, text)
  M._exploreEcho("<indian_red>LAVA<reset> -- " .. text)
  if ataxia_decision then ataxia_decision("explore", action, "lava look: " .. text) end
end

-- One name for a lava room WHEREVER WE STAND: the number behind the door (the walked way, else the door's own), else the door. Nothing that is looked up on the
-- grid (its cell until v4.7.859; roomBeyond): the first room of a ripple is the rebirth's, which has only a way down, so the grid is laid out from the room that we
-- stand in (005 MAP.relayout), and after each step the cell had another name. Live 2026-12-23 12:18:27 the line of one walk came at each step of it; with TWO lava
-- rooms neither ever counted as looked at from the other one's door, and the look walked between the two without end: no patrol, no pause (the fourth reader of
-- v4.7.860, by a probe). A room with no number and two doors gets a look through each.
local function lavaRoomId(num, dir)
  return tostring(behindDoor(num, dir) or (tostring(num) .. ":" .. tostring(dir)))
end

-- What a glance said, as one key: the same words and the same count.
local function lavaKey(n, what)
  return tostring(n) .. "|" .. table.concat(what or {}, " ")
end

local function lavaWhat(n, what)
  local t = table.concat(what or {}, " "):gsub("[<>]", "")
  if #t > 160 then t = t:sub(1, 160) .. "..." end
  return n .. " denizen" .. (n == 1 and "" or "s") .. (t ~= "" and (" (" .. t .. ")") or "")
end

-- Is `num` a room we can stand in with a planar door into known lava? Pure; the patrol's order asks it.
function M._besideLava(num)
  local r = MAP.rooms and MAP.rooms[num]
  if not r or M.roomIsLava(num) then return false end
  for _, d in ipairs(sortedKeys(r.exits, r.edges)) do
    if MAP.OFFSETS and MAP.OFFSETS[d] and lavaStep(num, d) then return true end
  end
  return false
end

-- A hunt begins (the grid is swept, or a pause ends with one more patrol): every lava room is looked at again.
function M._lavaLookRound()
  local k = ataxiaTemp and ataxiaTemp.mnemLavaLook
  if type(k) ~= "table" then return end
  k.looked, k.tries, k.walks = {}, {}, 0
  k.watch, k.stepped, k.ended, k.crossing = nil, nil, nil, nil
end

-- A glance showed denizens in a lava room: remembered for the ripple (the sweep's own glance too).
function M._lavaSeen(num, dir, n, what)
  if (tonumber(n) or 0) < 1 then return end
  lavaLookState().seen[lavaRoomId(num, dir)] = { n = n, what = what }
end

-- A fight during the hunt: what we remember of the lava is old news. Look again before we act on it.
function M._lavaLookFought()
  local k = ataxiaTemp and ataxiaTemp.mnemLavaLook
  if type(k) == "table" then k.seen, k.watch, k.crossing, k.ended, k.stepped = {}, nil, nil, nil, nil end
end

-- The nearest door into a lava room that this round has not looked at yet, or nil. Pure.
local function lavaLookDoor(cur, looked)
  local best
  for _, A in ipairs(sortedKeys(MAP.rooms)) do
    local rA, steps = MAP.rooms[A], nil
    if rA.visited and not M.roomIsLava(A) then
      for _, d in ipairs(sortedKeys(rA.exits, rA.edges)) do
        if MAP.OFFSETS and MAP.OFFSETS[d] and lavaStep(A, d) and not condemnedStep(A, d) then
          local id = lavaRoomId(A, d)
          if not looked[id] then
            steps = steps or lavaFreePath(cur, A) or false
            if steps and (not best or #steps < #best.steps) then
              best = { id = id, via = A, dir = d, lava = roomBeyond(A, d), steps = steps }
            end
          end
        end
      end
    end
  end
  return best
end

-- What the glance of a look said (M._glanceResolve hands it over; the tick after it decides the next step).
function M._lavaLooked(g, why)
  local k, c, t = lavaLookState(), g.look, nowE()
  local a = ataxiaTemp.mnemAhead -- nil: no exits line, or no prose: that is no empty room
  local w = k.watch
  if w and w.id ~= c.id then w = nil end
  if not a then
    k.tries[c.id] = (tonumber(k.tries[c.id]) or 0) + 1
    if k.tries[c.id] >= LAVA_LOOK.TRIES then
      k.looked[c.id], k.watch = true, nil
      lavaLookSay("hold", "the glance into " .. lavaCrossName(c) .. " gave nothing " .. LAVA_LOOK.TRIES .. " times ("
        .. tostring(why) .. "); patrolling.")
    elseif w then
      w.next = t
    end
    return
  end
  k.tries[c.id] = nil
  if a.n < 1 then
    local s = k.seen[c.id]
    k.looked[c.id], k.watch = true, nil
    if s then s.gone = true end
    lavaLookSay("look", lavaCrossName(c) .. " is empty" .. (w and (", it walked out after " .. math.floor(t - w.at) .. " s") or "")
      .. "; patrolling, the rooms beside the lava first.")
    return
  end
  k.seen[c.id] = { n = a.n, what = a.what }
  -- A CROWD OR TWO GREATERS (v4.7.786 rules for a door): they would follow us out of the lava, and we wait beside it.
  local greaters = M._greatersInText(table.concat(g.rows or {}, " "))
  if a.n >= M._crowdDoor() or greaters >= 2 then
    k.looked[c.id], k.watch = true, nil
    lavaLookSay("look", lavaWhat(a.n, a.what) .. " in " .. lavaCrossName(c) .. ": "
      .. (greaters >= 2 and (greaters .. " greater elementals") or ("a crowd of " .. a.n))
      .. " would follow us out; not waiting beside the door; patrolling.")
    return
  end
  if w then
    w.next = t + LAVA_LOOK.EVERY
    if w.n ~= a.n then
      w.n = a.n
      lavaLookSay("look", "now " .. lavaWhat(a.n, a.what) .. " in " .. lavaCrossName(c) .. ".")
    end
    return
  end
  if k.watches >= LAVA_LOOK.WATCHES then
    k.looked[c.id] = true
    lavaLookSay("look", lavaWhat(a.n, a.what) .. " in " .. lavaCrossName(c) .. "; we waited there " .. LAVA_LOOK.WATCHES
      .. " times this ripple, so we patrol on.")
    return
  end
  -- THE SAME AFTER A WHOLE WAIT: no denizen that walks (an object's sentence, a thing that stands). Not waited for again this ripple.
  if k.stale[c.id] == lavaKey(a.n, a.what) then
    k.looked[c.id] = true
    lavaLookSay("look", lavaWhat(a.n, a.what) .. " in " .. lavaCrossName(c) .. " is the same as after the wait of " .. LAVA_LOOK.WATCH
      .. " s; not waiting for it again this ripple; patrolling.")
    return
  end
  k.watches = k.watches + 1
  k.watch = { id = c.id, via = c.via, dir = c.dir, lava = c.lava, n = a.n, at = t, last = t, next = t + LAVA_LOOK.EVERY }
  lavaLookSay("look", lavaWhat(a.n, a.what) .. " in " .. lavaCrossName(c) .. ". Not stepping in (one hit of "
    .. (lavaTick()) .. " for each entry); waiting here for it to come out, a glance every "
    .. LAVA_LOOK.EVERY .. " s, at most " .. LAVA_LOOK.WATCH .. " s.")
end

local function lavaLookGlance(c)
  if M._glanceDefers(MAP.shortDir(c.dir)) then return true end
  lavaLookState().walks = 0
  M._armWatchdog() -- a wait that looks is progress
  M._glanceStart(MAP.shortDir(c.dir), c)
  return true
end

-- THE TICK'S QUESTION at the start of each loop of the patrol. True: this tick is used (a step, a glance, or a wait with its tick
-- scheduled). False: go on with the patrol.
function M._lavaLookTick()
  local cur = MAP and MAP.current
  if not (cur ~= nil and MAP.rooms and MAP.rooms[cur]) then return false end
  if M.explore.patrolQueue and #M.explore.patrolQueue > 0 then return false end -- in the middle of a loop
  local g = M.explore.glance
  if g and g.look and not g.done then
    if g.room ~= cur then -- something moved us: that glance is about another room's door
      if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
      M._glanceLineOff()
      M.explore.glance = nil
    elseif nowE() - (tonumber(g.at) or 0) > GLANCE_TIMEOUT * 3 then
      M._glanceResolve("stale glance forced")
      return true
    else
      return true -- its exits line or its timeout ticks again
    end
  end
  local k, t = lavaLookState(), nowE()
  local w = k.watch
  if w and w.via ~= cur then k.watch, w = nil, nil end
  if w then
    -- A gap in the asking (a hold, a fight elsewhere) is not waiting.
    if t - w.last > LAVA_LOOK.GAP then w.at = w.at + (t - w.last) end
    w.last = t
    if t - w.at >= LAVA_LOOK.WATCH then
      k.looked[w.id], k.watch = true, nil
      local s = k.seen[w.id] or {}
      k.stale[w.id] = lavaKey(s.n or w.n, s.what)
      lavaLookSay("look", lavaWhat(w.n, s.what) .. " still in " .. lavaCrossName(w) .. " after " .. LAVA_LOOK.WATCH
        .. " s. We do not fight in lava: one loop of the other rooms, then another look.")
    elseif t < w.next then
      M._scheduleTick(math.max(0.1, math.min(w.next, w.at + LAVA_LOOK.WATCH) - t))
      return true
    else
      return lavaLookGlance(w)
    end
  end
  local c = lavaLookDoor(cur, k.looked)
  if c then
    local able, whyNot = M._glanceAble()
    if not able then
      if not k.said.unable then
        k.said.unable = true
        lavaLookSay("hold", "no look into " .. lavaCrossName(c) .. ": " .. tostring(whyNot) .. "; patrolling.")
      end
      return false
    end
    if c.via == cur then return lavaLookGlance(c) end
    if k.said.walk ~= c.id then
      k.said.walk = c.id
      lavaLookSay("walk", "the grid is swept; going to " .. tostring(c.via) .. " to look into " .. lavaCrossName(c) .. ".")
    end
    -- A room that waits is not entered for a look into the lava: the patrol takes it, last.
    if M._lookHeld(cur, c.steps[1]) then return false end
    if M._walkPrepared(c.steps[1]) then return true end
    M._exploreMove(c.steps[1])
    if M.explore.moving then return true end
    k.walks = (tonumber(k.walks) or 0) + 1
    if k.walks < LAVA_LOOK.WALKS then
      M._scheduleTick(LAVA_CROSS.POLL)
      return true
    end
    k.walks, k.looked[c.id] = 0, true
    lavaLookSay("hold", "the step " .. tostring(c.steps[1]) .. " toward " .. lavaCrossName(c) .. " was not sent "
      .. LAVA_LOOK.WALKS .. " times; patrolling.")
    return false
  end
  return false
end

-- The patrol's own step. nil: the loop is over (or there is nowhere to go). nil, true: it is over, and one more look goes first.
function M._lavaPatrolStep()
  local k = lavaLookState()
  if k.ended then k.ended = nil; return nil end -- that last look is done
  local step = M._nextPatrolStep()
  if step then
    k.looked, k.tries, k.stepped = {}, {}, true
    return step
  end
  if k.stepped then
    k.stepped = nil
    if M._lavaLookTick() then k.ended = true; return nil, true end
  end
  return nil
end

-- The patrol's crossing (rooms that only the lava reaches). It can take many ticks, a walk to the door and a wait at it: `crossing`
-- holds the patrol off until the step into the lava is sent. Before this the next tick refilled the queue and walked away from it.
function M._lavaCrossPatrol()
  local k, n = lavaLookState(), lavaCrossState().n
  local r = M._lavaCrossTick(true)
  local p = ataxiaTemp.mnemLavaPlan
  k.crossing = (r and lavaCrossState().n == n and not (p and p.cross)) or nil
  return r
end

-- Asked before each step of the patrol: go on with a crossing under way, or cross now because what we saw in the lava is gone from it
-- and no lava-free room beside it is left to look at. Once a ripple; the crossing at the end of the loop stays.
function M._lavaBehindTick()
  local k = lavaLookState()
  if k.crossing then return M._lavaCrossPatrol() end
  if k.crossed or k.watch or not M.explore.patrolQueue then return nil end
  local gone = false
  for _, s in pairs(k.seen) do
    if not s.gone then return nil end
    gone = true
  end
  if not gone then return nil end
  -- Any room the lava-free walk still reaches: what left the lava can stand in it (review of 122e002a: out to a room that is not
  -- beside the lava, the crossing swept the pocket behind and stranded us away from it).
  for _, num in ipairs(M.explore.patrolQueue) do
    if num ~= MAP.current and lavaFreePath(MAP.current, num) then return nil end
  end
  k.crossed = true
  return M._lavaCrossPatrol()
end

-- ---------------------------------------------------------------------------
-- A BOSS THAT RUNS AWAY (v4.7.255)
-- ---------------------------------------------------------------------------
-- User, 2026-08-11: "When fighting this boss, we need to follow him out and continue
-- attacking."
--
--   Lyaeus, the travelling bard flails in panic.
--   His fingers plucking a plaintive melody on his lyre, a satyri bard strolls out to the
--   southeast, the sorrowful music gradually fading in his wake.
--
-- Two lines, and they name him DIFFERENTLY: the panic line uses the boss's proper name and the
-- departure line uses the generic denizen description. Neither alone is enough -- the panic
-- line says WHO but not where, the departure line says WHERE but, under its generic name,
-- could be any wandering denizen. So the panic latches the identity and the next departure
-- within PANIC_WINDOW supplies the direction.
--
-- Boss ripples end when the boss dies, so a boss that walks out is not a fight we can decline:
-- leaving him alone means the ripple never closes. That is the opposite of every other "should
-- we move?" decision in this module, which is why it gets its own path rather than a flag on
-- the sweep.
local PANIC_WINDOW = 6   -- seconds a panic stays fresh enough to explain a departure
local MAX_CHASES = 4     -- per ripple; a boss kiting us across the grid is its own hazard

-- Do the panicking name and the ripple's Objective boss refer to the same creature? Loose on
-- purpose: the Objective line and the room line rarely word a denizen identically. When we do
-- not know the boss at all we allow it -- something we were fighting just panicked, and that
-- is the case the user is describing.
function M._isBossName(name)
  local boss = M.run and M.run.boss
  if type(boss) ~= "string" or boss == "" then return true end
  if type(name) ~= "string" or name == "" then return false end
  local a, b = name:lower(), boss:lower()
  return a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
end

function M.onDenizenPanic(name)
  if not inMnem() then return end
  if not M._isBossName(name) then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.bossPanicAt = (getEpoch and getEpoch()) or 0
  ataxiaTemp.bossPanicName = name
end

-- Should we follow something that just left in `dir`? Split out from the send so the decision
-- is unit-testable, and so every refusal has a nameable reason rather than a silent `return`.
function M._chaseRefusal(dir)
  if not inMnem() then return "not in the tower" end
  if not (ataxiaBasher and ataxiaBasher.enabled) then return "basher off" end
  if not (MAP.normDir and MAP.normDir(dir)) then return "no direction" end
  local at = ataxiaTemp and tonumber(ataxiaTemp.bossPanicAt)
  local nowT = (getEpoch and getEpoch()) or 0
  if not at or (nowT - at) > PANIC_WINDOW then return "nothing panicked recently" end
  -- NEVER chase while leaving. Escape mode, a swarm recovery and lava all mean the room we are
  -- standing in is already losing us the fight; adding a pursuit to that is how a retreat turns
  -- into a death. The boss keeps until we are fit.
  --
  -- NAVIGATION is the first of that group as of v4.7.263. The boon screen IS the ripple ending,
  -- so a boss cannot still be alive and fleeing -- and a chase spends the per-ripple budget,
  -- arms a 5s move lock that then collides with the GO resume, and walks us off the holding
  -- square while the user is reading a menu. Deliberately placed AFTER the panic-freshness check
  -- above so an ordinary wandering denizen still refuses silently.
  local nav = M._navRefusal()
  if nav then return nav end
  if ataxiaTemp.escapeMode then return "escaping" end
  if M.roomLava and M.roomLava() then return "lava" end
  if M.swarm and M.swarm.state == "recovering" then return "recovering" end
  -- Defaulted, not conditional: a guard that evaporates because the config is missing a key
  -- fails in the wrong direction -- it would chase a boss at crash HP on a fresh profile.
  -- 35 is the same escapeAt default the swarm ladder documents.
  local s = M._cfg and M._cfg()
  local esc = (s and s.swarm and tonumber(s.swarm.escapeAt)) or 35
  local hp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) -- the estimate while health is hidden (basher/018)
  if hp and hp <= esc then return "too hurt to chase" end
  if (tonumber(ataxiaTemp.bossChases) or 0) >= MAX_CHASES then return "chase budget spent" end
  return nil
end

-- Does the departure line itself name the creature that panicked? POSITIVE EVIDENCE ONLY, and the
-- asymmetry is the point: Celepharn's departure carries his proper name
-- ("...accompanies Celepharn as he departs east."), while Lyaeus's carries only a generic
-- description ("a satyri bard strolls out to the southeast"). So a match confirms; a non-match
-- proves NOTHING and must never veto, or the boss this whole path was written for stops being
-- followed. Compared on the FIRST WORD of the panicked name, since the panic line carries a
-- comma-title ("Celepharn, High Priest of Life") the room line does not repeat.
function M._fledLineNames(lineText)
  local name = ataxiaTemp and ataxiaTemp.bossPanicName
  if type(lineText) ~= "string" or type(name) ~= "string" then return false end
  local first = name:match("^([%a']+)")
  if not first or #first < 3 then return false end
  return lineText:lower():find(first:lower(), 1, true) ~= nil
end

function M.onDenizenFled(dir, lineText)
  local named = M._fledLineNames(lineText)
  local why = M._chaseRefusal(dir)
  if why then
    -- Only worth saying when we knew who ran: otherwise this fires on every wandering denizen.
    if ataxiaTemp and ataxiaTemp.bossPanicAt and why ~= "nothing panicked recently" then
      M._exploreEcho("<grey>" .. tostring(ataxiaTemp.bossPanicName or "the boss")
        .. " fled " .. tostring(dir) .. " -- not following (" .. why .. ").")
    end
    return
  end
  ataxiaTemp.bossChases = (tonumber(ataxiaTemp.bossChases) or 0) + 1
  ataxiaTemp.bossPanicAt = nil -- consumed: one departure per panic
  local short = MAP.shortDir(MAP.normDir(dir))
  M._queueMove({ "stand", short }) -- one entry (v4.7.515)
  M._tacticalArm(short) -- a lost chase times out without condemning a real exit
  M._exploreEcho("<gold>" .. tostring(ataxiaTemp.bossPanicName or "the boss")
    .. " fled<reset> -- following <cyan>" .. short .. "<reset> ("
    .. ataxiaTemp.bossChases .. "/" .. MAX_CHASES .. ")"
    -- Which evidence identified the runner. Worth printing because the two are not equally
    -- strong: a named departure is proof, a panic window is an inference, and when a chase goes
    -- to the wrong room that distinction is the first thing worth knowing.
    .. (named and "." or " <grey>[by panic window]<reset>."))
end

-- ---------------------------------------------------------------------------
-- LAVA -- THE ONE ROOM WE LEAVE BY ANY DOOR (v4.7.254)
-- ---------------------------------------------------------------------------
-- User, 2026-08-11: "We need to move rooms if the room is lava."
--
--   In the depths of a murky lake.
--   Molten lava bubbles and churns. ...
--   You see exits leading east and northwest.
--   You splash into boiling lava!
--   Health lost: 5890 (unblockable).
--   ... You continue to struggle in the boiling grasp of the lava as it eats away at your body.
--   Health lost: 5890 (unblockable).
--
-- FIVE THOUSAND EIGHT HUNDRED AND NINETY, UNBLOCKABLE, PER TICK, against the 10,939 HP in that
-- prompt. Those 10,939 were what was LEFT: a hit is 35% of the maximum (tower-lava.md), so three
-- from full health are a death (two from those 10,939), and "unblockable" means no shield, no barrier and no resistance changes it. Every other hazard in this module can be
-- fought through or healed against -- Ablaze is ~1,200 and only gates the hover. This one
-- cannot be traded with at all, so it gets the only unconditional "leave now" in the sweep.
--
-- THIS IS THE EXCEPTION TO THE VALIDATED-ROUTE RULE. The escape ladder deliberately refuses to
-- leave by an unvalidated exit (user decision, v4.7.243) because a wrong door there costs a
-- move and some HP. Here staying costs a third of the health pool per hit, so ANY door beats the
-- floor -- including one we have never walked.
M.explore.lavaRooms = M.explore.lavaRooms or {}
-- LAVA IS ALSO REMEMBERED AS AN EDGE (v4.7.256), and that is the half that actually saves us.
--
-- Marking the ROOM only helps if we can tell that an exit leads to it, and `_exitTarget` returns
-- nil whenever gmcp has not filled a destination id -- which is exactly the case for a
-- neighbour we have not visited. So "room 512 is lava" is unusable from the room next door.
--
-- At the instant we splash we know something better: which room we came FROM and which way we
-- walked. "From room P, going north, is lava" needs no destination id from anyone, and it is
-- the form both the sweep and the escape ladder can act on.
M.explore.lavaEdges = M.explore.lavaEdges or {}

-- EVERYTHING KEYED BY ROOM NUMBER DIES WITH THE RIPPLE (v4.7.260).
--
-- The tower draws each ripple's 4x4 from a POOL OF REAL ROOMS, and the same gmcp id comes back
-- on a later level with a different layout and different affixes. So a room number is only a
-- name for "this cell, this ripple" -- and every table below is keyed by one.
--
-- The bill: a user opened ripple 2 in a cavern whose sole exit was north, and `mnem explore why`
-- answered `north -> 65420 REFUSED: leads into lava`. We had never glanced north, let alone
-- stepped in it. The lava was remembered from an EARLIER ripple that happened to reuse the id,
-- and the only thing that had ever cleared it was a package reload. The sweep then reported
-- "grid swept -- nowhere left to patrol" and switched off with one room mapped.
--
-- `MAP.reset()` already draws exactly this line -- it is called on ripple change and on a fresh
-- tower entry, and it throws the whole room graph away. This hangs off it so there is ONE
-- definition of "the old level's room numbers mean nothing now", rather than two that drift.
--
-- `failed` is the same hazard and was carrying the same way: an exit condemned on the old level
-- (a wall, or an invented dementia exit) stayed condemned on a level where it is a real door.
--
-- WHAT LIES IN THE HOLDING ROOM OF THIS RIPPLE: ataxiaTemp.raidoRipple and hermitRipple, the ripple's number (`true` when nobody knows it), nil
-- when nothing is laid. They were fields of M, and the reset at a script load cleared them. OURS, 2026-12-22, wade 213, ripple 55: a package
-- reload at 09:26:32.762, then three panics at 16%, 12% and 14% health with no ride home. A reload moves nobody, so `why` == "load" keeps them in
-- the same ripple; every other reset is a new ripple or a new visit. A restart of Mudlet loses ataxiaTemp: nothing is laid as far as we know,
-- no return goes, and the next step down from the holding room lays again.
local function rippleNow()
  local n = tonumber(ataxiaTemp and ataxiaTemp.mnemVisitRipple) or tonumber(M.run and M.run.ripple) -- the game's word, else the tracker's
  return n and n > 0 and n or nil
end

function M.onRippleReset(why)
  -- THE FLYER LATCH IS PER RIPPLE (deep review, v4.7.321). S.grounded was cleared only by
  -- S.onRipple, which only the explorer's resume/on paths call -- a missed boon screen carried
  -- "no flying" into the whole next ripple. This is the genuine ripple boundary (MAP.reset).
  if M.swarm then M.swarm.grounded = nil end
  -- The rooms a slip proved icy (009 S.noteIce) are keyed by room number too (2026-12-14). A Tundral ripple stays icy:
  -- S._icyHere reads the affix.
  if M.swarm then M.swarm.icyRooms = {} end
  -- THE LOCK RETREAT IS PER RIPPLE TOO (2026-12-01). Its bound and its way back are keyed by room
  -- NUMBER, and the tower reuses numbers across ripples: same boundary, same reason as the latch.
  if M.swarm then M.swarm._lockRetreats, M.swarm._lockReturn = {}, nil end
  -- THE ESCAPE BOUND (2026-12-07, 009 S._escapeBoundState): its stalled returns are keyed by room number too.
  if ataxiaTemp then ataxiaTemp.escapeBound, ataxiaTemp.mnemSummoner, ataxiaTemp.mnemInfernoTick = nil, nil, nil end -- 009 S.onSummoned, S._fledDeadly
  -- The step watch and the glance wait (v4.7.666) are keyed by room number too.
  if ataxiaTemp then ataxiaTemp.mnemStep, ataxiaTemp.mnemGlanceDefer, ataxiaTemp.mnemStepLost = nil, nil, nil end
  M.explore.lavaRooms = {}
  M.explore.lavaEdges = {}
  M.explore.greaterEdges = {} -- a room number is not a place (v4.7.260): the record dies with the ripple
  M.explore.glance = nil
  if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
  if M._glanceLineOff then M._glanceLineOff() end
  if ataxiaTemp then ataxiaTemp.mnemLavaPlan, ataxiaTemp.mnemDeadlyAhead, ataxiaTemp.mnemDeadlyIn, ataxiaTemp.mnemSweptFrom = nil, nil, nil, nil end
  M.explore.failed = {}
  M.explore.fromRoom = nil
  M.explore.fromDir = nil
  -- A new ripple, a new holding room: the raido and the hermit are laid again (Gemini's review: only the resume cleared them, so an
  -- `explore on` without a resume kept the last ripple's).
  if ataxiaTemp then
    for _, k in ipairs({ "raidoRipple", "hermitRipple" }) do
      if not (why == "load" and ataxiaTemp[k] ~= nil and ataxiaTemp[k] == rippleNow()) then ataxiaTemp[k] = nil end
    end
  end
  M.explore._noExitLooks = nil
  M.explore._noExitHolds = nil
  M.explore._retriedFailed = nil
  -- A new ripple ends the sweep-end pause (v4.7.665): its grid is new ground. Said, because it moves us.
  M.explore._sweptTries = nil
  if M.explore.sweptPause and M._sweptPauseEnd then
    M._sweptPauseEnd("a new ripple")
    M.explore._goResumeDue = true -- GO still does the per-ripple resume (look, armour, swarm) (review 2 of v4.7.665)
  end
  M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue = false, 0, nil
  if ataxiaTemp then ataxiaTemp.mnemWalls = nil end -- the server's walls and the wall count
  if ataxiaTemp then ataxiaTemp.mnemPanicRooms = nil end -- the panics per room (M._panicHeld)
  if ataxiaTemp then ataxiaTemp.mnemPanicFrom = nil end -- the room the last panic fled (009 S._backInPanicRoom, 023 part 4)
  -- The Bravado clock (009 S._hitRunApplies) is per room AND per ripple: M.explore is saved and the tower reuses room
  -- numbers, so an old stamp in a room of the same number would start a cycle on arrival (review 2026-12-07).
  M.explore.fightingRoom, M.explore.fightingAt = nil, nil
  ataxiaTemp = ataxiaTemp or {}
  -- The bleed wait (M._bleedWaitReset): a watch of the last ripple must not release this ripple's bleed.
  -- 008 loads after 005's first MAP.reset, so the helper may not exist yet.
  if M._bleedWaitReset then M._bleedWaitReset() end
  -- MAX_CHASES is documented "per ripple" and was only ever reset on reload.
  ataxiaTemp.bossChases, ataxiaTemp.bossPanicAt = nil, nil
  -- The lava EPISODE is stateful as of v4.7.262 (anchor room, stray-tick count, chosen door).
  -- All three are about a specific room on a specific level, so they die with the ripple too.
  ataxiaTemp.mnemLavaAt, ataxiaTemp.mnemLavaRoom = nil, nil
  ataxiaTemp.mnemLavaStray, ataxiaTemp.mnemLavaDir = nil, nil
  -- The lava crossing (2026-12-14): its count, refusals and wait are per ripple, and so is the measured tick.
  ataxiaTemp.mnemLavaCross, ataxiaTemp.lavaTickSeen = nil, nil
  ataxiaTemp.mnemLavaLook = nil -- the look into the lava (2026-12-21)
  -- The gravehands once-per-room record is keyed on a room NUMBER, and the tower reuses numbers
  -- across ripples (MAP.reset says so) -- a reused room read as already summoned-in and was
  -- skipped, in exactly the rooms Graveborn wants covered (v4.7.351, deep review).
  ataxiaTemp.infTyrannyRoom, ataxiaTemp.gravehandsAt = nil, nil
  ataxiaTemp.gravehandsSeen, ataxiaTemp.gravehandsRetried = nil, nil
  if why ~= "load" then -- Timequake (basher/002) is once per room too; a load is no new ripple
    ataxiaTemp.dwDistortRooms, ataxiaTemp.dwDistortTry, ataxiaTemp.dwDistortRefusedAt = nil, nil, nil
  end
end

-- A MARK MUST CARRY ITS REASON (v4.7.262). Both lava tables stored a bare `true`, so when a
-- refusal turned out to be wrong there was nothing anywhere -- screen, memory or disk -- saying
-- WHEN it was recorded, on which ripple, or which room we were burning in at the time. The live
-- 67777 incident could only be attributed by reconstructing the module offline. The value is now
-- a record; every other predicate here was already a truthiness test, so this `== true` was the
-- only thing that had to change.
function M.roomIsLava(key)
  return key ~= nil and M.explore.lavaRooms[key] ~= nil
end

-- Would stepping `dir` out of `num` put us in lava? True on either the remembered edge or a
-- known destination room.
function M.edgeIsLava(num, dir)
  local nd = MAP.normDir and MAP.normDir(dir)
  if not (num ~= nil and nd) then return false end
  local byEdge = M.explore.lavaEdges[num]
  if byEdge and byEdge[nd] then return true end
  local tgt = M._exitTarget and M._exitTarget(num, nd)
  return M.roomIsLava(tgt)
end

-- Where an exit leads, as a room key, or nil when we cannot tell. Works in both worlds: with
-- honest ids the exit table carries the destination; under dementia the destination is an
-- invention but the dead-reckoned cell is computable from our own position.
function M._exitTarget(num, dir)
  local r = MAP.rooms and MAP.rooms[num]
  if not r then return nil end
  if MAP.drActive and MAP.drActive() then
    local off = MAP.OFFSETS and MAP.OFFSETS[dir]
    if not (off and r.x and r.y) then return nil end
    return MAP.drKey(r.x + off[1], r.y + off[2])
  end
  local dest = r.exits and r.exits[dir]
  if type(dest) == "number" and dest > 0 then return dest end
  return nil
end

-- The door to take out of lava. Ordered by what we KNOW rather than by what the sweep wants:
--   1. back the way we came -- we were just standing there, so it is provably not lava;
--   2. any planar exit whose destination is not a room we have already burned in;
--   3. any planar exit at all.
-- Non-planar is excluded for the usual reason (`up` climbs out of the grid), except that
-- `down` stays eligible if it is genuinely all there is -- drowning beats boiling.
-- HOW WE GOT INTO THE ROOM WE ARE STANDING IN -- returns fromKey, longDir, or nil plus the
-- REASON we cannot say (v4.7.262). A falsy guard carrying no reason is why the 67777 refusal
-- went unexplained for a whole session.
--
-- The preference order IS the fix. `MAP._lastArrival` is written by the single owner of arrivals
-- and is true for tumbles and drags as well as sweep steps. The explorer's armed pair is only a
-- fallback, and only where the MAP can prove it adjacent -- `from ~= cur`, the old guard, proves
-- nothing whatsoever, since every other room on the grid satisfies it.
function M._inbound()
  local cur = MAP and MAP.current
  if cur == nil then return nil, nil, "no current room" end
  local a = MAP._lastArrival
  if a and a.to == cur and a.from ~= nil and a.from ~= cur then
    local nd = MAP.normDir and MAP.normDir(a.dir)
    if nd then return a.from, nd, nil end
  end
  local from = M.explore.fromRoom
  local fdir = MAP.normDir and MAP.normDir(M.explore.fromDir)
  if from == nil or not fdir then return nil, nil, "no inbound movement recorded" end
  if from == cur then return nil, nil, "the armed move never left the room" end
  local r = MAP.rooms and MAP.rooms[from]
  if not r then return nil, nil, "armed anchor " .. tostring(from) .. " is not a known room" end
  if (r.edges and r.edges[fdir] == cur) or (r.exits and r.exits[fdir] == cur) then
    return from, fdir, nil
  end
  return nil, nil, "armed anchor " .. tostring(from) .. " " .. fdir .. " does not lead to "
    .. tostring(cur) .. " -- something moved us without arming"
end

-- Just the DIRECTION we came in by, for the escape chooser. Deliberately NOT gated on knowing
-- the room: "back the way we came is provably not lava" needs the direction, not the id.
function M._inboundDir()
  local _, d = M._inbound()
  if d then return d end
  local from, cur = M.explore.fromRoom, MAP and MAP.current
  if from ~= nil and cur ~= nil and from == cur then return nil end -- our own escape arm
  return MAP.normDir and MAP.normDir(M.explore.fromDir)
end

function M._lavaExit()
  local cur = MAP and MAP.current
  local r = cur and MAP.rooms and MAP.rooms[cur]
  if not r then return nil end
  -- THE ONE CHANGE TO THE WAY OUT (2026-12-14, review of 7931f2a1): a door is lava also when the CELL it
  -- leads to is lava by any record (M._lavaStep: an exit of the prose has no number, so M.edgeIsLava alone
  -- sent us from one lava room into the known one next door). Only the choice of the door: such a door is
  -- still taken when the room has no other (the last pass below), as a lava edge always was.
  local function lavaDoor(d)
    return M.edgeIsLava(cur, d) or (M._lavaStep ~= nil and M._lavaStep(cur, d)) or false
  end

  -- SORTED, not pairs order -- see the reasoning below; built once and reused by both the
  -- unexplored pass and the fallback pass.
  local dirs = {}
  for d in pairs(r.exits) do dirs[#dirs + 1] = d end
  table.sort(dirs)

  -- UNEXPLORED OUTRANKS THE PREVIOUS ROOM (user-directed, 2026-09-03, live log: exits north and
  -- west, "back" fell through to the alphabetical fallback and picked north -- the room we had
  -- JUST LEFT -- while west led into the grid we had not swept yet). A forced lava move that
  -- lands us back in an already-cleared room is a wasted sweep step; `MAP.unexploredExits` is
  -- the exact set the ordinary sweep already treats as progress, so re-using it here means the
  -- escape door and the sweep's own step selector agree. Still excludes a KNOWN lava
  -- destination -- an unexplored room CAN be lava, that is what "unexplored" means, but the
  -- worst case is one more tick of damage before the next struggle line re-picks a door, where
  -- refusing to explore never recovers the sweep.
  local unexplored = {}
  for _, d in ipairs(MAP.unexploredExits(cur) or {}) do unexplored[d] = true end
  for _, d in ipairs(dirs) do
    -- `edgeIsLava` here too (v4.7.319): an unexplored door cannot carry a lava edge by
    -- construction, so this changes nothing today -- but every other pass uses it and the
    -- documented rule is absolute; one exception invites the next.
    if MAP.OFFSETS[d] and unexplored[d] and not lavaDoor(d) then
      return MAP.shortDir(d)
    end
  end

  -- FORWARD BEATS BACK, EVEN WHEN FORWARD IS ALREADY WALKED (v4.7.318, user-directed, from a
  -- death). The entry damage is SUNK: "Once we enter the room, we already take the damage. So
  -- there is no point in leaving immediately." Retreating the way we came buys nothing against
  -- the hit already taken -- and it guarantees paying it AGAIN, because whatever drew us into
  -- this room (a denizen in it, or an exit beyond it) is still there, and the sweep or the
  -- patrol will route straight back in. The death log: enter, 5,890, retreat north, re-enter for
  -- the phantom grizzly, 5,890, retreat, re-enter... until dead. Passing THROUGH pays once.
  --
  -- The pass above only ranked UNEXPLORED forward doors ahead of back; in a room fought over
  -- many times (dozens of corpses in the log) every door has a walked edge, so it found nothing
  -- and fell through to "back". This pass ranks ANY forward door -- walked or not, planar, not
  -- known lava -- ahead of back. Back is now the last resort before the blind fallback: still
  -- provably not lava, but the door most likely to bring us straight back here.
  -- `edgeIsLava`, not `lavaRooms[_exitTarget(...)]` (deep review, v4.7.318): `_exitTarget`
  -- returns nil for a prose-sourced exit (destination 0), so a neighbour we previously splashed
  -- into FROM THIS ROOM is invisible to the room test -- but `lavaEdges[cur][d]` remembers that
  -- door, and edgeIsLava is the OR of both facts. Two adjacent lava rooms is exactly the case.
  local inbound = M._inboundDir()
  local backLong = inbound and MAP.OPPOSITE and MAP.OPPOSITE[inbound]
  for _, d in ipairs(dirs) do
    if MAP.OFFSETS[d] and d ~= backLong and not lavaDoor(d) then
      return MAP.shortDir(d)
    end
  end

  -- THE INBOUND DIRECTION, NOT THE LAST ARMED ONE (v4.7.262). onLava calls `_tacticalArm(dir)`
  -- with the ESCAPE direction, and the struggle line re-fires every tick -- so from tick 2 this
  -- read `fromDir` = the escape direction and took its OPPOSITE, turning us straight back INTO
  -- the room we were fleeing toward and abandoning the one door the comment below calls provably
  -- safe. Each send is `queue addclear`, which REPLACES the queued line, so the LAST tick before
  -- balance is the one that executed; and only tick 1 prints the banner, which is why the flip
  -- never appeared in any log. `_inboundDir` rejects an anchor equal to the current room --
  -- exactly what `_tacticalArm` writes -- so the read is now stable across ticks.
  local back = M._inboundDir()
  back = back and MAP.OPPOSITE and MAP.OPPOSITE[back]
  if back and r.exits[back] ~= nil and MAP.OFFSETS[back] then
    return MAP.shortDir(back)
  end

  -- Reuses the same sorted `dirs` built above -- an unordered scan means the same room could
  -- pick a different door on different runs, which makes the behaviour unreproducible in
  -- exactly the situation where we most want to be able to read the log afterwards, and it
  -- made the back-direction preference above untestable, because whether it mattered was a
  -- coin flip.
  local fallback
  for _, d in ipairs(dirs) do
    if MAP.OFFSETS[d] then
      -- Same edge-aware test as the forward pass above (deep review, v4.7.318); this pass had
      -- the room-only check since v4.7.254.
      if not lavaDoor(d) then return MAP.shortDir(d) end
      fallback = fallback or MAP.shortDir(d)
    elseif d == "down" then
      fallback = fallback or MAP.shortDir(d)
    end
  end
  return fallback
end

-- Fired by the lava lines (triggers mnemosyne/064). Idempotent per tick: the struggle line
-- repeats every tick and each one re-sends, because a move that was eaten must be retried --
-- there is no budget worth preserving when the alternative is dying in place.
function M.onLava(lineText)
  if not inMnem() then return end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or 0
  local cur = MAP and MAP.current
  local entry = type(lineText) == "string"
    and lineText:find("splash into boiling lava", 1, true) ~= nil
  local at = tonumber(ataxiaTemp.mnemLavaAt)
  local live = at ~= nil and (nowT - at) <= M.LAVA_EPISODE_GAP
  local anchor = ataxiaTemp.mnemLavaRoom

  -- A STRUGGLE TICK NAMING A ROOM WE HAVE LEFT IS A LINE ABOUT THE PAST (v4.7.262). The two
  -- patterns mean different things: the splash is the ENTRY and always speaks for the room we
  -- are in now, while the struggle is the TICK -- and a buffered tick can be processed AFTER the
  -- escape's gmcp.Room has already moved MAP.current. Acting on it marks a perfectly good room
  -- as lava, condemns the escape edge (the one door we had just proven safe by walking it), and
  -- queues yet another move out of the room we legitimately reached.
  --
  -- Bounded, and deliberately so. ONE stray line is the race. A SECOND identical tick means we
  -- really are burning in a new room and the entry line was missed, so we adopt it. That caps
  -- the cost of being wrong at ONE tick of damage; refusing forever would cost a death: this
  -- hazard kills in three from full health. Never raise LAVA_STRAY_TICKS above 1 -- two discarded hits are 70% of
  -- our maximum, unblockable -- and never apply this to the entry line.
  if (not entry) and live and anchor ~= nil and cur ~= nil and cur ~= anchor then
    local stray = (tonumber(ataxiaTemp.mnemLavaStray) or 0) + 1
    ataxiaTemp.mnemLavaStray = stray
    if stray <= M.LAVA_STRAY_TICKS then
      return M._exploreEcho("<indian_red>lava tick ignored<reset> -- it names "
        .. tostring(anchor) .. " and we are already in " .. tostring(cur)
        .. " (stray " .. stray .. "/" .. M.LAVA_STRAY_TICKS .. ").")
    end
    M._exploreEcho("<indian_red>second lava tick in " .. tostring(cur)
      .. "<reset> -- treating this room as lava too (entry line missed).")
  end
  ataxiaTemp.mnemLavaStray = nil

  -- THE BANNER RE-ARMS PER EPISODE. `first` was `not ataxiaTemp.mnemLavaAt`, and nothing ever
  -- nils that stamp except the lazy expiry inside M.roomLava, which nothing calls -- so every
  -- lava episode after the first in a session was completely SILENT. That is a large part of
  -- why phantom marking accumulated with no user-visible record of it happening.
  local first = (at == nil) or (nowT - at) > M.LAVA_EPISODE_GAP
  ataxiaTemp.mnemLavaAt = nowT
  ataxiaTemp.mnemLavaRoom = cur
  if cur then
    M.explore.lavaRooms[cur] = { at = nowT, cur = cur,
      ripple = tonumber(M.run and M.run.ripple) or 0,
      why = entry and "splashed in" or "struggle tick" }
  end

  -- Record the way IN, so the room next door can refuse the step even though it has no
  -- destination id for this room. The witness is the MAP's resolved arrival, NOT the pair the
  -- explorer armed -- see M._inbound. A refusal is ECHOED: an edge we declined to condemn is
  -- exactly the fact that was missing when a phantom refusal had to be diagnosed offline.
  local from, fdir, whyNot = M._inbound()
  if from and fdir then
    M.explore.lavaEdges[from] = M.explore.lavaEdges[from] or {}
    M.explore.lavaEdges[from][fdir] = { at = nowT, cur = cur,
      ripple = tonumber(M.run and M.run.ripple) or 0, why = "walked in" }
  elseif whyNot then
    M._exploreEcho("<indian_red>lava edge NOT recorded<reset> -- " .. whyNot .. ".")
  end

  -- Hold the attack dispatcher: every attack sends `queue addclearfull`, which would wipe the
  -- move we are about to queue. Same rule as every other queued non-attack action.
  if M.swarm and M.swarm.escapeOn then pcall(M.swarm.escapeOn, "LAVA") end

  -- Abandon any tactic in flight. A funnel or a pull is a plan for a room we can survive.
  if M.swarm and M.swarm.state and M.swarm.state ~= "idle" and M.swarm.reset then
    pcall(M.swarm.reset, "lava")
  end

  -- ONE DOOR PER EPISODE (v4.7.262). `_lavaExit` re-derives the exit on every struggle tick, and
  -- the ticks are not independent: `_tacticalArm` below overwrites explore.fromDir with the
  -- ESCAPE direction, so from tick 2 the "back the way we came" preference cannot resolve and
  -- the sorted planar scan answers instead -- a DIFFERENT door, chosen alphabetically. Since
  -- each send is `queue addclear` (it REPLACES the queued line), whichever tick lands last before
  -- balance is the one that executes, so alternating doors is not a cosmetic inconsistency: it is
  -- a coin flip over which way we actually leave, re-flipped every tick.
  --
  -- Remembering beats re-deriving. Re-validated against the room's exits each time so a stale
  -- direction can never strand us, and released when the episode ends.
  local dir
  -- THE PLANNED DOOR (v4.7.318). If a glance saw this room was lava before we stepped in, the
  -- forward door was chosen then; use it rather than deriving one under fire. Matched to THIS
  -- entry (same origin room and direction), validated against the room's real exits, and spent.
  -- GATED ON THE SPLASH, NOT ON THE EPISODE FLAG (v4.7.319, deep review, probe-confirmed).
  -- `first` is "no lava tick in the last LAVA_EPISODE_GAP seconds" -- episode TIMING. Escape
  -- lava room X, arrive clean, glance B, enter B within 6s of X's last tick: `first` is false,
  -- the plan for B was silently skipped and left unconsumed, and X's REMEMBERED door was sent
  -- into B, validated only by "that exit exists" -- in the probe, `n`, the way we came. The
  -- splash line IS a room entry; that is the event the plan was made for.
  -- AND LAVA-CHECKED (deep review x3): at glance time the neighbour's exits carry no ids, so the
  -- splash is the first moment `edgeIsLava` can be asked -- without it the plan sent us from one
  -- lava room straight into a KNOWN second one where `_lavaExit` would have chosen `w`.
  local plan = ataxiaTemp.mnemLavaPlan
  if entry and plan and from and fdir and plan.room == from and plan.dir == fdir then
    ataxiaTemp.mnemLavaPlan = nil
    local r = cur and MAP.rooms and MAP.rooms[cur]
    if plan.fwd and r and r.exits and r.exits[plan.fwd] ~= nil
       and not (M.edgeIsLava and M.edgeIsLava(cur, plan.fwd)) then
      -- The plan is spent here, and the vitals of this tick can still come: the step that S.lavaStepOwns (009) asks for (v4.7.808).
      ataxiaTemp.mnemLavaStep = { room = cur, at = nowT, fwd = plan.fwd, plan = plan }
      dir = MAP.shortDir(plan.fwd)
      M._exploreEcho("<indian_red>LAVA as glanced<reset> -- passing through by the planned door.")
    end
  end
  -- The remembered door is for the SAME room's struggle ticks (v4.7.262). Re-entering a
  -- different lava room inside the episode gap must not inherit it (v4.7.319): `anchor` is the
  -- episode's room as it stood BEFORE this line updated it. And it, too, is lava-checked now.
  local remembered = (not first) and anchor == cur and ataxiaTemp.mnemLavaDir or nil
  if remembered then
    local r = cur and MAP.rooms and MAP.rooms[cur]
    local nd = MAP.normDir and MAP.normDir(remembered)
    if r and r.exits and nd and r.exits[nd] ~= nil
       and not (M.edgeIsLava and M.edgeIsLava(cur, nd)) then dir = remembered end
  end
  dir = dir or M._lavaExit()
  ataxiaTemp.mnemLavaDir = dir
  if not dir then
    -- No exit we know of. Ask -- the exits line is parsed (005) and QL is free -- and say so,
    -- because this is the one situation where the sweep genuinely cannot save us.
    if (nowT - (tonumber(ataxiaTemp.mnemLavaQlAt) or 0)) >= 2 then
      ataxiaTemp.mnemLavaQlAt = nowT
      send("ql", false)
    end
    M._exploreEcho("<indian_red>LAVA and no exit known<reset> -- looking. <a_darkmagenta>MOVE MANUALLY.")
    return
  end

  M._queueMove({ "stand", dir }) -- one entry (v4.7.515)
  M._tacticalArm(dir) -- so a lost move times out without condemning a real exit
  if first then
    M._exploreEcho("<indian_red>BOILING LAVA<reset> (about " .. (lavaTick()) .. " a hit, unblockable) -- leaving by <cyan>"
      .. dir .. "<reset> immediately.")
  end
end

-- True while lava is still eating us. Lazy expiry like roomAblaze: leaving the room stops the
-- struggle line, and no "you climb out" line has ever been captured.
function M.roomLava()
  local at = ataxiaTemp and tonumber(ataxiaTemp.mnemLavaAt)
  if not at then return false end
  local nowT = (getEpoch and getEpoch()) or 0
  if (nowT - at) > 6 then ataxiaTemp.mnemLavaAt = nil; return false end
  return true
end

-- `mnem explore why` -- answer "why is the sweep not moving?" from the GAME's state rather
-- than from reading the source (v4.7.259).
--
-- Everything printed here is something a wrong answer would have made obvious at a glance:
-- whether we are even in the tower, whether the room is recorded at all, what exits gmcp gave
-- us versus which we have walked, the grid bounding box (a box already wider than GRID means
-- the coordinates are wrong and every geometric refusal below is suspect), and the reason each
-- individual exit was refused.
function M.exploreWhy()
  local cur = MAP and MAP.current
  M._exploreEcho("<white>why<reset> -- sweep diagnostics")
  cecho("\n  <NavajoWhite>in tower:   " .. (inMnem() and "<green>yes" or "<red>no")
    .. "   <NavajoWhite>explore: " .. (M.explore.on and "<green>on" or "<red>off")
    .. "   <NavajoWhite>moving: " .. (M.explore.moving and "<yellow>yes" or "<DimGrey>no"))
  cecho("\n  <NavajoWhite>dead reckoning: "
    .. ((MAP.drActive and MAP.drActive()) and "<yellow>ON (dementia)" or "<DimGrey>off"))
  cecho("\n  <NavajoWhite>" .. M._glanceLine())
  cecho("\n  <NavajoWhite>brazier:    <DimGrey>" .. (mnemConvocation == true
    and ("Convocation held; last pick: " .. tostring(M.explore._brazierWhy or "sent or not yet checked"))
    or "no Convocation boon"))
  if not cur then
    cecho("\n  <red>no current room<reset> -- nothing to decide from.\n")
    return
  end
  local r = MAP.rooms and MAP.rooms[cur]
  cecho("\n  <NavajoWhite>room:       <white>" .. tostring(cur)
    .. (r and (" <DimGrey>(" .. tostring(r.name or "?") .. ")") or " <red>NOT RECORDED"))
  if not r then cecho("\n"); return end

  local minx, maxx, miny, maxy = MAP.bounds()
  local n = 0
  for _ in pairs(MAP.rooms) do n = n + 1 end
  if minx then
    local w, h = maxx - minx + 1, maxy - miny + 1
    local g = tonumber(MAP.GRID) or 4
    cecho("\n  <NavajoWhite>grid:       <white>" .. w .. "x" .. h .. "<reset> over " .. n .. " rooms"
      .. ((w > g or h > g) and " <red>(LARGER THAN " .. g .. "x" .. g
          .. " -- coordinates are wrong, geometry refusals below are suspect)" or ""))
  else
    cecho("\n  <NavajoWhite>grid:       <DimGrey>nothing placed<reset> (" .. n .. " rooms)")
  end

  local any = false
  for d, dest in pairs(r.exits or {}) do
    any = true
    local walked = r.edges and r.edges[d]
    local why = M._stepRefusal(cur, d)
    cecho("\n    <white>" .. d .. "<reset> -> " .. tostring(dest)
      .. (walked and " <DimGrey>[walked]" or "")
      .. (walked and "" or (why and (" <red>REFUSED: " .. why) or " <green>USABLE")))
  end
  if not any then
    -- The case worth shouting about: the game printed exits in prose and gmcp gave us none.
    cecho("\n    <red>gmcp reported NO EXITS for this room<reset> -- if the room description"
      .. " listed some, that is the fault.")
  end

  -- THE LEDGER (v4.7.262). Every consumer of these tables printed only their EFFECT ("REFUSED:
  -- leads into lava"), so when the effect was wrong there was nothing left to inspect -- the
  -- live 67777 refusal had to be attributed by reconstructing the module offline. Print the
  -- facts themselves, with provenance, and print the two candidate answers to "how did we get
  -- here" side by side: the map's witnessed arrival, and the pair the explorer merely ARMED.
  -- Seeing those disagree is the whole diagnosis at a glance.
  local ibFrom, ibDir, ibWhy = M._inbound()
  cecho("\n  <NavajoWhite>inbound:    " .. (ibFrom and ("<white>" .. tostring(ibFrom) .. " " .. ibDir)
    or ("<red>unknown<reset> <DimGrey>(" .. tostring(ibWhy) .. ")")))
  cecho("\n  <NavajoWhite>armed pair: <DimGrey>" .. tostring(M.explore.fromRoom) .. " "
    .. tostring(M.explore.fromDir))
  local marks = 0
  for key, rec in pairs(M.explore.lavaRooms or {}) do
    marks = marks + 1
    cecho("\n    <indian_red>lava room " .. tostring(key) .. "<reset> <DimGrey>"
      .. (type(rec) == "table"
          and ("ripple " .. tostring(rec.ripple) .. ", " .. tostring(rec.why))
          or "legacy mark, no provenance"))
  end
  for anchor, tbl in pairs(M.explore.lavaEdges or {}) do
    for d, rec in pairs(tbl) do
      marks = marks + 1
      cecho("\n    <indian_red>lava edge " .. tostring(anchor) .. " " .. d .. "<reset> <DimGrey>"
        .. (type(rec) == "table"
            and ("-> " .. tostring(rec.cur) .. ", ripple " .. tostring(rec.ripple))
            or "legacy mark, no provenance"))
    end
  end
  if marks == 0 then cecho("\n    <DimGrey>no lava recorded this ripple") end
  cecho("\n")
end

-- ---------------------------------------------------------------------------
-- Movement + tick loop
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- GLANCE RECON (v4.7.318, user-directed): look before stepping into a room we have never
-- walked into.
--
--   Glancing to the south, you see:
--   A long corridor. (indoors)
--   Molten lava bubbles and churns. The nebulous form of a phantom grizzly bear lumbers here. ...
--   You see exits leading north and east.
--
-- GLANCE costs no balance but 0.33 s of equilibrium (OURS, 538 of 540 glances, 2026-12-21; kb/mechanics/elementals-and-glance.md),
-- and prints the neighbour's description AND its exits line. That is everything
-- the lava pass-through needs to know BEFORE paying the entry damage: that the room is lava, and
-- which door we will leave by. The user's rule is "enter and pass through" -- entry damage is
-- sunk either way, and a denizen in the lava is drawn out by us moving on -- so the glance never
-- refuses a room; it PLANS the exit, so that onLava fires the pre-chosen door on the splash line
-- instead of deriving one under fire. A dead-end lava room has no forward door; the plan is then
-- empty and onLava falls back to its own chooser (which will pick back), which the user accepted.
--
-- Only doors we have NEVER WALKED get a glance: a backtrack step is over a known edge and needs
-- no recon (but after a death of ours: M._walkedLook). The exits line arrives through the same one-shot glance token 005 already uses to
-- keep a neighbour's exits off our own room (v4.7.262), which now also PUBLISHES them here.
-- Bounded by GLANCE_TIMEOUT: while BLIND is up (the Monk/BM keeper, v4.7.315) the glance may
-- print nothing useful, and a recon that can stall the sweep is worse than no recon.
--
-- The denizens are counted since 2026-12-21 (M._denizensInGlance below). Greater elementals have their own reader since
-- v4.7.431. The lava fact is one phrase, "Molten lava bubbles and churns.", captured live 2026-09-18.
-- ---------------------------------------------------------------------------
M.explore.glance = M.explore.glance or nil -- { room, dir(long), at, done, lava, exits }

function M._glanceEnabled()
  local s = ataxia.settings and ataxia.settings.reporting
  return not (s and s.glance == false)
end

-- Can a glance show us anything now? Returns true, or false and why.
function M._glanceAble()
  if not M._glanceEnabled() then return false, "the glance is switched off" end
  -- SINGLE MINDED FOCUS: "you can no longer squint, glance, or observe". A glance then gets no exits line and the step waited
  -- GLANCE_TIMEOUT (1 s) at every door for nothing (stage 2 of the boon use, 2026-12-15).
  if mnemSingleMinded == true then return false, "Single Minded Focus" end
  -- NOTHING TO SEE WHILE BLIND (v4.7.319, deep review). The Monk/BM keeper (v4.7.315) holds
  -- BLIND up in the tower too; a glance then prints nothing we parse, and the only release is
  -- the timeout -- one wasted second per never-walked door, ~16-24 a ripple, silently. The same
  -- GMCP key the keeper reads.
  -- MINDSEYE RESTORES THE GLANCE (v4.7.432, user: "without blind and mindseye is the same
  -- thing"). Blind with no mindseye, the glanced room shows only "A mysterious entity abides."
  -- (live, 2026-10-21); with mindseye up it reads as if we were not blind, denizens included.
  -- The keeper in deffing/007 touches mindseye whenever we are blind, so this is the usual case.
  local d = ataxia.defences
  if d and d.blindness and not d.mindseye then return false, "we are blind without mindseye" end
  return true
end

-- Should we glance before stepping `dirShort` from the current room?
function M._glanceWanted(dirShort)
  local cur = MAP and MAP.current
  local nd = MAP.normDir and MAP.normDir(dirShort)
  if not (cur and nd) then return false end
  local r0 = MAP.rooms and MAP.rooms[cur]
  local walked = r0 and r0.edges and r0.edges[nd]
  if not (MAP.OFFSETS and MAP.OFFSETS[nd]) and not (walked and nd == "down") then return false end -- never down into a new ripple
  if not M._glanceAble() then return false end
  if walked then return M._walkedLook(cur, nd) end -- walked before: no recon needed, but after a death of ours
  -- A greater-elemental record that has EXPIRED earns a fresh look (v4.7.431): they roam, and
  -- the next glance decides whether the door still waits. So does an old look at a door that is held for longer.
  local rec = M._greaterRec(cur, nd)
  if rec and (M._greaterOld(cur, nd) or not M._greaterHeld(cur, nd)) then return true end -- the look clears the record, or holds the door again, longer
  local g = M.explore.glance
  if g and g.done and g.room == cur and g.dir == nd then return false end -- already looked
  return true
end

-- ---------------------------------------------------------------------------
-- GREATER ELEMENTALS BEHIND A DOOR (v4.7.431, user: "We can use glance and squint to identify
-- rooms with more than one in a greater elemental room")
-- ---------------------------------------------------------------------------
-- The glanced prose names its denizens, and two or more of one kind print as ONE sentence:
--   "There are 2 greater fire elementals here."   (World Tree log, 2026-10-19, line 15)
-- That sentence sits mid-paragraph and a server wrap can split it, so every row of the glanced
-- block is collected (only while the header token is armed for OUR direction -- the onLavaSeen
-- proof) and the joined text is read once, at the resolve. A door with 2+ greaters behind it is
-- recorded for GREATER_SKIP seconds; _nextExploreStep takes it only when nothing else is left.
--
-- NOT DETECTED (no sample yet): two greaters of DIFFERENT kinds, which print two singular long
-- descriptions. The swarm module still isolates them the moment we stand in their room.
-- SQUINT is not used either: its output has never been captured.
local GREATER_SKIP = 45
-- A CROWD BEHIND A DOOR WAITS THE SAME WAY (2026-12-21, from a death). The glance read "A lava wyrm ... There are 2 giant
-- centipedes here. There are 2 pit demons here. There are 2 hideous claw fiends here.": seven. We walked in, lost 7,529 of
-- 27,165 health on the first prompt, and all of them followed us out. OURS, 7,016 visits: from wade 30 on, 42.9% of the visits to a
-- room of five or more went bad (only 14 such visits), 10.5% at four (07-explorer.md, "The count rule"; without our own falcon, 2026-12-22:
-- 6 of 11, and 4 of 36 at four). They roam, so in 45 s the crowd can be
-- smaller; the door is glanced again then, and with nothing else left we go in as before.
local CROWD_DOOR = 5
function M._crowdDoor() return CROWD_DOOR end -- the look into the lava (above) asks the same count
M.explore.greaterEdges = M.explore.greaterEdges or {}

function M._greaterRec(num, dirLong)
  local t = M.explore.greaterEdges and M.explore.greaterEdges[num]
  return t and t[dirLong] or nil
end

-- Is the door `d` (long or short) out of room `num` one to leave for later?
function M._greaterHeld(num, d)
  local nd = (MAP.normDir and MAP.normDir(d)) or d
  local rec = M._greaterRec(num, nd)
  if not rec or (rec.deadly and not M._deadlyDoorOn()) then return false end
  local age = ((getEpoch and getEpoch()) or 0) - (tonumber(rec.at) or 0)
  return age >= 0 and age < (rec.wait or GREATER_SKIP)
end

-- Is the look that holds this door older than GREATER_SKIP? The second hold lasts longer than a look is worth: they roam.
function M._greaterOld(num, d)
  local rec = M._greaterRec(num, (MAP.normDir and MAP.normDir(d)) or d)
  return rec ~= nil and nowE() - (tonumber(rec.at) or 0) >= GREATER_SKIP
end

-- Holds the door of this look. Each further hold of one door lasts twice as long (45, 90, 180 s): when the walk round several held doors took longer than
-- 45 s, the first had always run out, so the sweep turned back to look at it and never went into any of them (review of 2026-12-24).
-- `rec.to`: the room behind a door that we walked before (M._walkedLook). It is held, whichever door leads there.
local function holdDoor(g, rec)
  local t = M.explore.greaterEdges
  t[g.room] = t[g.room] or {}
  local was = t[g.room][g.dir]
  rec.to = walkedTo(g.room, g.dir)
  rec.at, rec.wait = (getEpoch and getEpoch()) or 0, was and 2 * (was.wait or GREATER_SKIP) or GREATER_SKIP
  t[g.room][g.dir] = rec
  return rec.wait
end

-- The room `num`, that we walked into before: the look through one of its doors that holds it (M._walkedLook), or nil. The routes back and the patrol ask.
local function roomRec(num)
  if num == nil then return nil end
  for room, dirs in pairs(M.explore.greaterEdges or {}) do
    for d, rec in pairs(dirs) do
      if rec.to == num and M._greaterHeld(room, d) then return rec end
    end
  end
  return nil
end
function M._lookHeldRoom(num) return roomRec(num) ~= nil end

-- No door into the room `num` waits any more: we stand in it, or a newer look, through whichever door, found nothing to wait for.
local function freeRoom(num)
  if num == nil then return end
  for room, dirs in pairs(M.explore.greaterEdges or {}) do
    for d in pairs(dirs) do
      if behindDoor(room, d) == num then dirs[d] = nil end
    end
  end
end

-- A ROOM THAT PANICKED US TWICE WAITS LIKE A GREATER-HELD DOOR (2026-12-04, ripple 29: six walks
-- into 64329, five panic tumbles out, death on the sixth). S._maybePanic counts each panic out of
-- a room here (ataxiaTemp.mnemPanicRooms, a session belief that dies with the ripple). From the
-- second one on, the sweep takes every other door and backtrack target first, and goes back in
-- only when nothing else is left: "heal up and then go back in" (user, 2026-08-06) still holds.
local PANIC_HOLD = 2
function M._notePanicRoom(num)
  if num == nil then return 0 end
  ataxiaTemp = ataxiaTemp or {}
  local t = ataxiaTemp.mnemPanicRooms
  if type(t) ~= "table" then t = {}; ataxiaTemp.mnemPanicRooms = t end
  t[num] = (tonumber(t[num]) or 0) + 1
  return t[num]
end

function M._panicHeldRoom(num)
  local t = ataxiaTemp and ataxiaTemp.mnemPanicRooms
  return num ~= nil and type(t) == "table" and (tonumber(t[num]) or 0) >= PANIC_HOLD
end

-- Does the door `d` out of `num` lead into such a room?
function M._panicHeld(num, d) return M._panicHeldRoom(behindDoor(num, d)) end
-- The look that makes the door wait for greaters, a crowd or a deadly room: its own, or one through another door of the same room. Nil: it does not wait.
local function heldBy(num, d)
  if M._greaterHeld(num, d) then return M._greaterRec(num, (MAP.normDir and MAP.normDir(d)) or d) end
  return roomRec(behindDoor(num, d))
end
function M._lookHeld(num, d) return heldBy(num, d) ~= nil end

-- The two holds together: by a look, or it leads into a room that panicked us.
function M._doorHeld(num, d)
  return M._lookHeld(num, d) or M._panicHeld(num, d)
end

-- Count greaters named in glanced prose. Pure; unit-tested.
function M._greatersInText(text)
  if type(text) ~= "string" then return 0 end
  local S = M.swarm
  if not (S and S._isGreater) then return 0 end
  local n = 0
  for num, what in text:gmatch("There are (%d+) (.-) here%.") do
    if S._isGreater(what) then n = n + (tonumber(num) or 0) end
  end
  return n
end

-- HOW MANY DENIZENS STAND IN THE GLANCED ROOM (2026-12-21, user: "we need to glance so we understand what we are walking
-- into"). A glance prints the room's name, then one sentence for each thing in it: "A sleek, muscular cat hides in the shadows
-- nearby." or, for two and more of a kind, "There are 2 lean dirangis here.". Weather, ground, corpses, walls and pools are
-- sentences too and do not count. OURS, checked against the room list on arrival, wade of 2026-12-21: 285 glances,
-- 280 the same number, 2 one short (one read: a denizen walked in after the glance), 3 one over (kb/mechanics/elementals-and-glance.md).
-- A sentence not known as scenery COUNTS: one too many is a careful plan, one too few is a trap.
local SCENERY = {
  "^the sky ", "^the stars? ", "^the sun ", "^the moon ", "^the clouds? ", "^the air ", "^the ground ", "^the area is ",
  "^the rain ", "^the snow ", "^the wind ", "^the night ", "^rain ", "^snow ", "^clouds ", "^stars ", "^sunlight ", "^moonlight ",
  "^it is ", "^darkness ", "pool of blood", "wall of thorns", "wall of ice", "wall of stone", "firewall", "lightwall",
  "molten lava bubbles", "^there are %d+ corpses? of ", "^the corpses? of ", "golden sovereigns?", "^an? .-sigil ", "^there are %d+ .-sigils ", "^an? .-totem ",
  "has been sketched into the ground", "^you see ",
}
local function isScenery(s)
  for _, p in ipairs(SCENERY) do
    if s:find(p) then return true end
  end
  return false
end

-- Pure. `rows`: what onGlanceLine kept (the header, the room's name, the prose). Returns the count and the sentences.
function M._denizensInGlance(rows)
  local text, named = {}, false
  for _, r in ipairs(rows or {}) do
    if r:find("^Glancing ") then
      text, named = {}, false
    elseif not named then
      named = true -- the room's name: "Forked passageway. (indoors)"
    else
      text[#text + 1] = r
    end
  end
  local n, what = 0, {}
  for s in (table.concat(text, " ") .. " "):gmatch("(.-[%.!%?])%s+") do
    s = s:gsub("^%s+", "")
    if s ~= "" and not isScenery(s:lower())
      and not (s:find("^Ironbeard") and ataxiaBasher_isGiftGiver and ataxiaBasher_isGiftGiver(s)) then
      n = n + (tonumber(s:match("^There are (%d+) .- here")) or 1)
      what[#what + 1] = s
    end
  end
  return n, what
end

-- What the last glance of the door `dir` out of the room we stand in showed: the count and the sentences, or nil (no glance,
-- a glance that gave nothing, or another room or door). Session state (ataxiaTemp.mnemAhead), gone after AHEAD_MAX s: they roam.
local AHEAD_MAX = 10
function M.denizensAhead(dir)
  local a, cur = ataxiaTemp and ataxiaTemp.mnemAhead, MAP and MAP.current
  if type(a) ~= "table" or cur == nil or a.room ~= cur then return nil end
  if dir and (MAP.normDir and MAP.normDir(dir) or dir) ~= a.dir then return nil end
  local age = ((getEpoch and getEpoch()) or 0) - (tonumber(a.at) or 0)
  if age < 0 or age > AHEAD_MAX then return nil end
  return a.n, a.what
end

-- A DEADLY ROOM BEHIND A DOOR WAITS LIKE A CROWD (2026-12-24). OURS, 12 raw wade records of 2026-12-21 to 24 (kb/mechanics/deadly-rooms.md): at 1,461
-- entered doors the glance gave the number that then stood there in 1,444, and the sum of their blows within 15 points in 1,358. Below ripple 50 eight entered
-- doors showed 145% of our health in 10 s or more, and three of them killed us (2026-12-23 12:37, 12:45, 13:43): two, four and three denizens, so the count of
-- CROWD_DOOR saw none of them. Five of the eight, those three among them, had another room to take first. From ripple 50 on twelve such doors killed nobody
-- in that room (another class and a full set of boons), so there it only counts.
-- NOT PROVED: that waiting makes such a room milder. The denizens roam and we come later; the row of M._deadlyArrived is there to find out.
-- NO WAIT FOR HEALTH, MANA, THE SIP OR THE TREE BEFORE THE LAST ONE: at the doors we looked at they were full and ready (the same page), and the
-- bloodshield fills by kills, not by time.
-- The line is the swarm's own, S._knownDeadly: `swarm.leaveRate` % of our full health a second, every blow counted as a hit (14.5 / 13). 0 = off, here too.
local DEADLY_BELOW, DEADLY_LINE, DEADLY_LOG = 50, 13, 10

function M._deadlyDoorOn() return not (ataxia.settings and ataxia.settings.mnemDeadlyDoor == false) end

-- The line in % of our full health in 10 s, or nil (switched off with the swarm's own setting).
function M._deadlyLine()
  local S = M.swarm
  local rate = tonumber(S and S._cfg and S._cfg().leaveRate) or DEADLY_LINE
  return rate > 0 and rate * 145 / 13 or nil
end

-- The names of our record (020), the longest first: "greater fire elemental" before "fire elemental".
local nameCache = {}
local function knownNames()
  local data = ataxiaMobs and ataxiaMobs.data
  if type(data) ~= "table" then return {} end
  if nameCache.of ~= data then
    local list = {}
    for k in pairs(data) do list[#list + 1] = k end
    table.sort(list, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
    nameCache.of, nameCache.list = data, list
  end
  return nameCache.list
end
local function hasWords(text, words)
  local i, j = text:find(words, 1, true)
  while i do
    if not text:sub(i - 1, i - 1):find("%a") and not text:sub(j + 1, j + 1):find("%a") then return true end
    i, j = text:find(words, j + 1, true)
  end
  return false
end
-- "arcadian sentries" -> "arcadian sentry", "royal guards of zanzibaar" -> "royal guard of zanzibaar", and the game also writes "2 giant honey bee". nil:
-- the record has no such denizen.
local ONE_OF_MANY = { { "ies$", "y" }, { "men$", "man" }, { "ves$", "f" }, { "es$", "" }, { "s$", "" }, { "ae$", "a" } }
local function oneOf(many)
  local data = ataxiaMobs.data
  local head, rest = many:match("^(.-)( of .+)$")
  head, rest = head or many, rest or ""
  for _, p in ipairs(ONE_OF_MANY) do
    local word = head:gsub(p[1], p[2])
    if data[word .. rest] then return word .. rest end
  end
  return nil
end

-- Pure. `what`: the sentences of M._denizensInGlance. The names of the denizens in them that our record knows, and how many have none (a sentence often
-- paints a denizen without its name: "A mysterious entity abides."; 584 of the 1,820 sentences of our records).
function M._kindsInGlance(what)
  local kinds, unnamed = {}, 0
  if type(ataxiaMobs and ataxiaMobs.data) ~= "table" then return kinds, 0 end
  for _, s in ipairs(what or {}) do
    local low = s:lower()
    local num, many = low:match("^there are (%d+) (.-) here")
    local name
    if num then
      name = oneOf(many)
    else
      for _, k in ipairs(knownNames()) do
        if hasWords(low, k) then name = k break end
      end
    end
    for _ = 1, tonumber(num) or 1 do
      if name then kinds[#kinds + 1] = name else unnamed = unnamed + 1 end
    end
  end
  return kinds, unnamed
end

-- What these denizens deal in 10 s, in % of our full health, every blow counted as a hit: the measured ones by their own blows (S._knownRate), each other
-- one as the usual denizen at this ripple. nil when our health or the record is not known.
function M._roomSum(kinds, unnamed)
  local S, B = M.swarm, ataxiaMobs
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local max = tonumber(v and v.maxhp) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp) or 0
  if not (S and S._knownRate and B and B.expect and B.beat and B.level) or max <= 0 then return nil end
  local others = tonumber(unnamed) or 0
  for _, k in ipairs(kinds) do
    if not B.expect(k) then others = others + 1 end
  end
  local rip = tonumber(M.run and M.run.ripple) or 0
  local g = tonumber(B.GROWTH and B.GROWTH.other) or 0
  local usual = (tonumber(B.USUAL) or 0) * (1 + g * B.level(rip)) / (1 + g * (tonumber(B.REF) or 200)) / (B.beat(rip))
  -- What this player's armour and resistances let through (021): the types of an unknown denizen are not known, so the middle of both groups.
  local f = B.factor and ((B.factor("physical")) + (B.factor("other"))) / 2 or 1
  return S._knownRate(kinds) * 10 + others * usual * f * 1000 / max
end

-- The glance is read: is that room deadly? Notes the door for the step (M._deadlyStep) and returns the sum when the door has to wait. One note for each
-- door: the sweep looks at other doors while this one waits, and the first look stays in it (did waiting make the room milder?).
function M._deadlyAhead(g)
  local T, line = ataxiaTemp, M._deadlyLine()
  if type(T.mnemAhead) ~= "table" or g.lava or not line then return nil end -- no new reading: an old note stands, and its row says how old
  local kinds, unnamed = M._kindsInGlance(T.mnemAhead.what)
  local sum = M._roomSum(kinds, unnamed)
  if not sum then return nil end
  T.mnemDeadlyAhead = T.mnemDeadlyAhead or {}
  local key, pct, now = tostring(g.room) .. " " .. g.dir, math.floor(sum + 0.5), nowE()
  local walked = walkedTo(g.room, g.dir) ~= nil or nil
  local was = T.mnemDeadlyAhead[key]
  T.mnemDeadlyAhead[key] = nil
  if sum < line then
    if was and ataxia_decision then
      ataxia_decision("explore", "deadly door", string.format("the door %s of room %s showed %d%% of our health in 10 s, and %d%% now, %d s after the first look: under the line of %d%%",
        MAP.shortDir(g.dir), tostring(g.room), was.first, pct, now - was.firstAt, line))
    end
    return nil
  end
  local waits = M._deadlyDoorOn() and (tonumber(M.run and M.run.ripple) or 0) < DEADLY_BELOW
  T.mnemDeadlyAhead[key] = { room = g.room, dir = g.dir, sum = pct, n = T.mnemAhead.n, unnamed = unnamed, waits = waits, at = now, walked = walked,
                             first = was and was.first or pct, firstAt = was and was.firstAt or now }
  return waits and pct or nil
end

-- We go through that door now: the arrival (M._deadlyArrived) writes what the room did. The note stays until we are there (M._stepArrived), for a step can be
-- lost and sent again. A walked door counts only when it was walked already at the look (`walked`: after a death, M._walkedLook).
function M._deadlyStep(dir)
  local T = ataxiaTemp
  if not T then return end
  T.mnemDeadlyIn = nil
  local nd = MAP.normDir and MAP.normDir(dir) or dir
  local from = MAP.rooms and MAP.rooms[MAP.current]
  local d = T.mnemDeadlyAhead and T.mnemDeadlyAhead[tostring(MAP.current) .. " " .. tostring(nd)]
  if not d or (from and from.edges and from.edges[nd] and not d.walked) then return end
  T.mnemDeadlyIn = d
  if ataxia_decision then
    ataxia_decision("explore", "step " .. MAP.shortDir(d.dir), string.format("a deadly room%s, %d%% of our health in 10 s by the glance %d s ago (first look: %d%%, %d s ago): %s",
      d.walked and " behind a door that we had walked" or "", d.sum, nowE() - d.at, d.first, nowE() - d.firstAt,
      M._greaterHeld(d.room, d.dir) and "no other room is free" or d.dir == "down" and "there is no other way" or not M._deadlyDoorOn() and "the wait is switched off"
        or d.waits and "its wait is over" or "no wait from ripple " .. DEADLY_BELOW .. " on"))
  end
end

-- We are in: one row in the decision log DEADLY_LOG s later, with the sum of the glance, the sum of the room's own list and the health we lost, wherever we
-- stood by then (they follow). It decides nothing. The next count of the deadly rooms reads it (did waiting help?).
function M._deadlyArrived()
  local T, S = ataxiaTemp, M.swarm
  local d = T and T.mnemDeadlyIn
  if type(d) ~= "table" then return end
  T.mnemDeadlyIn = nil
  local room, at = MAP and MAP.current, nowE()
  local from = MAP and MAP.rooms and MAP.rooms[d.room]
  if not (from and from.edges and from.edges[d.dir] == room) then return end -- dragged, or a step typed by hand: this is another room
  if not (tempTimer and ataxia_decision) then return end
  local kinds = M._listFreshHere() and S and S._kindsHere and S._kindsHere() or nil
  local sum = kinds and M._roomSum(kinds, 0)
  -- No id is kept: a second deadly door within these seconds writes its own row beside this one.
  tempTimer(DEADLY_LOG, function()
    local lost, hits = 0, 0
    for _, h in ipairs(type(ataxiaTemp.mnemRoomHits) == "table" and ataxiaTemp.mnemRoomHits or {}) do
      local after = (tonumber(h.t) or 0) - at
      if after >= -0.05 and after <= DEADLY_LOG then lost, hits = lost + (tonumber(h.amount) or 0), hits + 1 end
    end
    local v = gmcp and gmcp.Char and gmcp.Char.Vitals
    local max = tonumber(v and v.maxhp) or 0
    -- 023 stamps a death that is confirmed; a slain line alone can be the save of Wrath and Righteousness.
    local died = tonumber(ataxiaTemp.mnemDiedAt) or -math.huge
    local how = died >= at and "it killed us" or ataxiaTemp.rfDeathHold and "a slain line is not judged yet"
      or (MAP and MAP.current) == room and "we still stand in it" or "we left it"
    ataxia_decision("explore", "deadly room", string.format("room %s: the glance said %d%% of our health in 10 s (%d there, %d without a name), the room's list %s; we lost %s in the first %d s (%d hits), and %s",
      tostring(room), d.sum, d.n, d.unnamed, sum and string.format("%d%% (%d there)", sum + 0.5, #kinds) or "came late", max > 0 and string.format("%d%%", lost * 100 / max) or tostring(lost),
      DEADLY_LOG, hits, how))
  end)
end

-- AFTER A DEATH OF OURS THE SWEEP LOOKS THROUGH THE DOORS THAT IT WALKED BEFORE, TOO (v4.7.860; below ripple 50; `mnem explore deadlydoor`). Who killed us
-- stands behind one of them, and not where we left him: 2026-12-23 12:37:52, 25 s after the death, our second step went through a walked door with no look.
-- Three giant honey bees had come there from the room next to it (244% of our health in 10 s), and 18 s later they had killed us again. OURS, the raw records
-- of 2026-12-21 to 24: after 7 of 8 deaths the first denizens that we met stood behind a walked door.
-- The answer counts as at a new door: a deadly room, a crowd or two greaters wait for the other rooms (M._lookHeldRoom), and the card and the bloodshield go
-- before the step (M._walkPrepared, M._newDoor). A look takes 0.42 s of equilibrium; after the 5 of those deaths below ripple 50 it would have been 50 looks.
-- THE ONLY DOOR: WE GO, AT ONCE. A wait beside it does not empty the room (kb/mechanics/denizen-chase.md, "Do they leave while we are away?"): of 113
-- denizens that had not come along with us 69 still stood there 25 to 180 s later, and 31 others had come in.
-- No look into the room that the sweep left less than AHEAD_MAX s ago (it was clear when the step went out), and none when our last look went through this very
-- door and is not older than that. A look elsewhere in between: this door is looked through again, for the card and the bloodshield know the last look only.
-- Off with the rule of the deadly door, also by `swarm.leaveRate` 0 (M._deadlyLine): the command's answer says so.
function M._looksAgain()
  local rip = tonumber(M.run and M.run.ripple)
  return rip ~= nil and rip < DEADLY_BELOW and tonumber(ataxiaTemp and ataxiaTemp.mnemDiedRipple) == rip and M._deadlyDoorOn() and M._deadlyLine() ~= nil
end
function M._walkedLook(cur, nd)
  if not M._looksAgain() then return false end
  local L = ataxiaTemp.mnemSweptFrom
  if type(L) == "table" and L.room == walkedTo(cur, nd) and nowE() - L.at < AHEAD_MAX then return false end
  local g = M.explore.glance
  return not (g and g.done and g.room == cur and g.dir == nd and nowE() - (tonumber(g.at) or 0) < AHEAD_MAX)
end

-- The way down from the rebirth's room is a walked door as well, and the only one: nothing to hold, so the answer is said and noted for the log.
local function lookedDown(ahead)
  local pct = M._deadlyAhead(M.explore.glance)
  local n = ahead and tonumber(ahead.n) or 0
  if n < 1 then return end
  M._exploreEcho("<cyan>glance d<reset>: <white>" .. n .. "<reset> denizen" .. (n == 1 and "" or "s") .. " below"
    .. (pct and (", <indian_red>a deadly room<reset> (" .. pct .. "% of your health in 10 s)") or "") .. "; there is no other way.")
end

-- We stand in a room (M._onExploreRoom), whatever brought us there: what the looks said about it is over. `swept`: the sweep's own step, so the room behind us
-- was clear a moment ago.
function M._stepArrived(swept)
  local cur, from = MAP and MAP.current, M.explore.fromRoom
  if swept and from ~= nil then ataxiaTemp.mnemSweptFrom = { room = from, at = nowE() } end
  freeRoom(cur)
  for key, d in pairs(ataxiaTemp.mnemDeadlyAhead or {}) do
    if behindDoor(d.room, d.dir) == cur then ataxiaTemp.mnemDeadlyAhead[key] = nil end
  end
end

function M._glanceLineOff()
  if M._glanceLineT then pcall(killTrigger, M._glanceLineT); M._glanceLineT = nil end
end

-- Every row while a glance is pending; kept only inside the glanced block (see above).
function M.onGlanceLine(text)
  local g = M.explore.glance
  if not (g and not g.done) or type(text) ~= "string" then return end
  local tok = MAP._glanceSkip
  local td = tok and MAP.normDir and MAP.normDir(tok.dir)
  if td ~= g.dir then return end
  g.rows = g.rows or {}
  if #g.rows < 30 then g.rows[#g.rows + 1] = text end
end

-- `look`: the door of a look into the lava (M._lavaLookTick); its answer goes to M._lavaLooked and plans no step. Or a function
-- (023, the look down after a death): it gets ataxiaTemp.mnemAhead, or nil when the glance gave nothing.
function M._glanceStart(dirShort, look)
  local nd = MAP.normDir(dirShort)
  M.explore.glance = { room = MAP.current, dir = nd, at = (getEpoch and getEpoch()) or 0,
                       done = false, lava = false, exits = nil, look = look }
  M._glanceLineOff()
  if tempRegexTrigger then
    M._glanceLineT = tempRegexTrigger("^(.*)$", function() M.onGlanceLine(line) end)
  end
  send("glance " .. nd, false)
  if M._glanceT then pcall(killTimer, M._glanceT) end
  M._glanceT = tempTimer(GLANCE_TIMEOUT, function()
    M._glanceT = nil
    M._glanceResolve("no exits line within " .. GLANCE_TIMEOUT .. "s")
  end)
end

-- Trigger: "Molten lava bubbles and churns." Only meaningful inside a glance; on our own room
-- the splash line (onLava) is the authority and arrives a moment later anyway.
function M.onLavaSeen()
  local g = M.explore.glance
  if not (g and not g.done) then return end
  -- ONLY A LINE INSIDE THE GLANCED BLOCK COUNTS (deep review, v4.7.318). The description line
  -- prints for our OWN room too -- on arrival, on LOOK, on the watchdog's ql -- and while a glance
  -- is pending any of those would have marked the NEIGHBOUR as lava. The glance header (trigger
  -- 071) arms MAP._glanceSkip for exactly one block and the exits line spends it; the description
  -- sits between the two, so "the token is armed for this direction" is the proof this line is
  -- the neighbour's and not ours.
  local tok = MAP._glanceSkip
  local td = tok and MAP.normDir and MAP.normDir(tok.dir)
  if td ~= g.dir then return end
  g.lava = true
end

-- From 005: the glanced neighbour's exits line was spent by the token.
function M._onGlanceExits(dirLong, exits)
  local g = M.explore.glance
  if not g or g.done then return end
  local nd = MAP.normDir and MAP.normDir(dirLong)
  if nd ~= g.dir then return end -- someone else's glance, or a header word that is no direction
  g.exits = exits or {}
  M._glanceResolve("exits line")
end

function M._glanceResolve(why)
  local g = M.explore.glance
  if not g or g.done then return end
  g.done = true
  if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
  M._glanceLineOff()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemAhead = nil
  if why == "exits line" and g.rows then
    local n, what = M._denizensInGlance(g.rows)
    ataxiaTemp.mnemAhead = { room = g.room, dir = g.dir, at = (getEpoch and getEpoch()) or 0, n = n, what = what }
    if M.roomPanel and M.roomPanel.noteGlance then pcall(M.roomPanel.noteGlance, g.room, g.dir, n, what) end -- the Room window (031)
    if g.lava and not g.look then M._lavaSeen(g.room, g.dir, n, what) end
    if n >= 1 and not g.look then
      M._exploreEcho("<cyan>glance " .. MAP.shortDir(g.dir) .. "<reset>: <white>" .. n .. "<reset> denizen" .. (n == 1 and "" or "s") .. " ahead.")
    end
  end
  if g.look then
    if type(g.look) == "function" then pcall(g.look, ataxiaTemp.mnemAhead) else M._lavaLooked(g, why) end
    if MAP and MAP.current == g.room then M._scheduleTick(0.1) end -- as at the end of this function
    return
  end
  -- Greaters behind the door (v4.7.431). A fresh look with fewer than two clears an old record.
  do
    local n = M._greatersInText(table.concat(g.rows or {}, " "))
    M.explore.greaterEdges = M.explore.greaterEdges or {}
    local ahead = ataxiaTemp.mnemAhead and ataxiaTemp.mnemAhead.n or 0
    local deadly = M._deadlyAhead(g)
    if deadly then
      local wait = holdDoor(g, { n = math.max(n, ahead), deadly = deadly })
      M._exploreEcho("<indian_red>glance " .. MAP.shortDir(g.dir) .. ": a deadly room<reset> -- " .. deadly .. "% of your health in 10 s ("
        .. ahead .. " denizen" .. (ahead == 1 and "" or "s") .. "); it waits while another room is free.")
      if ataxia_decision then
        ataxia_decision("explore", "hold", "the door " .. MAP.shortDir(g.dir) .. " of room " .. tostring(g.room) .. " shows " .. deadly .. "% of our health in 10 s ("
          .. ahead .. " there): it waits while another room is free, and a new look comes after " .. wait .. " s")
      end
    elseif n < 2 and ahead >= CROWD_DOOR and not g.lava then
      holdDoor(g, { n = ahead, crowd = true })
      M._exploreEcho("<yellow>glance " .. MAP.shortDir(g.dir) .. ": a crowd of " .. ahead .. "<reset> -- leaving that room for later.")
    elseif n >= 2 then
      holdDoor(g, { n = n })
      M._exploreEcho("<yellow>glance " .. MAP.shortDir(g.dir) .. ": " .. n .. " greater elementals<reset>"
        .. " -- leaving that room for later (one greater at a time).")
    else
      if M.explore.greaterEdges[g.room] then M.explore.greaterEdges[g.room][g.dir] = nil end
      if ataxiaTemp.mnemAhead then freeRoom(behindDoor(g.room, g.dir)) end
    end
  end
  -- The exits line is the normal end and needs no line of its own; anything else is the glance
  -- NOT working (blind, darkness, a wording change in the header) and is worth one line, since
  -- a timeout-resolved glance was otherwise indistinguishable from one that never happened.
  if why and why ~= "exits line" then
    M._exploreEcho("<DimGrey>glance " .. MAP.shortDir(g.dir) .. " gave nothing (" .. why .. ") -- moving anyway.")
  end
  ataxiaTemp = ataxiaTemp or {}
  if g.lava then
    -- Plan the pass-through: any planar door of the glanced room that is not the one we will
    -- enter by (its opposite of our step), sorted so the choice is reproducible in a log.
    local back = MAP.OPPOSITE and MAP.OPPOSITE[g.dir]
    local fwd
    -- MAP.parseExitsLine returns a SET keyed by long direction ({ north = true, ... }), not a
    -- list -- collect the keys, then sort.
    local dirs = {}
    for d in pairs(g.exits or {}) do dirs[#dirs + 1] = d end
    table.sort(dirs)
    for _, d in ipairs(dirs) do
      if MAP.OFFSETS[d] and d ~= back then fwd = d; break end
    end
    ataxiaTemp.mnemLavaPlan = { room = g.room, dir = g.dir, fwd = fwd,
                                at = (getEpoch and getEpoch()) or 0 }
    M._exploreEcho("<indian_red>glance " .. MAP.shortDir(g.dir) .. ": LAVA<reset> -- "
      .. (fwd and ("entering and passing through by <cyan>" .. MAP.shortDir(fwd) .. "<reset>.")
               or "dead end; entering and stepping straight back out."))
  end
  -- RE-TICK ONLY IF WE ARE STILL WHERE WE GLANCED FROM (deep review, v4.7.318). _scheduleTick is
  -- last-call-wins (v4.7.282): if a tumble, a drag or a denizen moved us mid-glance, the arrival
  -- has already scheduled its TICK_DELAY settle, and a 0.1s re-tick here would kill that timer
  -- and let the tick close the settle window before the new room's denizens have loaded -- the
  -- v4.7.125/245 "landing settles, never decides" class. In that case the arrival owns the clock.
  if MAP and MAP.current == g.room and M._scheduleTick then M._scheduleTick(0.1) end
end

-- ---------------------------------------------------------------------------
-- SENSELESS FLURRY: NUMB BEFORE THE DOOR (v4.7.512)
-- ---------------------------------------------------------------------------
-- User, 2026-11-23: "We should numb before entering a room, to save time. Waiting for a denizen
-- to be in room and then numbing gives them like 1 to 2 attacks to tank. When we should've done
-- it in the room prior."
--
-- The log behind it: arrival 11:24:20.9, NUMB 11:24:21.06 ("Equilibrium used: 2.55s"), first
-- combo 11:24:22.96. The combo needs the equilibrium that NUMB took, so for 2 s the denizen hit
-- us and we did not hit it. The 2.55 s must be paid somewhere; paid in the room we have cleared,
-- nothing hits us while we pay, and the first combo goes out on arrival.
--
-- WHICH DOORS. A door we have never walked: the room behind it is not cleared, so it is the one
-- that can hold a denizen. That is the same test the glance recon uses (M._glanceWanted). The
-- user's other idea, "glance to see if denizen is in next room", needs the glanced prose parsed
-- for denizens, and this file reads three facts from it (lava, the count of denizens, and "There are N greater
-- elementals here."); a room named as lava is passed through, not fought in, so it gets no numb.
-- A walked door leads back through rooms we cleared; a swarm-tactics move is a retreat.
--
-- The keeper decides the rest (ataxiaBasher_senselessFlurryNumb, basher/002): the boon, a Kaido
-- stance or Rain form, numbness down, its recovery over, and its 5 s attempt-hold (replayed for
-- its first 4 s, pieceDue). In the new room the numbness defence stops a second NUMB, not the hold.
local PRE_NUMB_WAIT = 3 -- s; NUMB is 3.00 s of equilibrium BASE, 2.55 s OURS (the diadem)

-- A DOOR WE HAVE NEVER WALKED (the numb's and the bloodshield's test, the first paragraph above). Not lava we only pass through. `shown` (the bloodshield): also
-- a walked one, when a look just now showed somebody behind it (after a death: M._walkedLook, and 023's look down).
function M._newDoor(dir, shown)
  if M.explore.tacticalMove then return false end
  local cur = MAP and MAP.current
  local nd = MAP and MAP.normDir and MAP.normDir(dir)
  if not (cur and nd) then return false end
  local r0 = MAP.rooms and MAP.rooms[cur]
  local ahead = shown and M.denizensAhead(nd) or 0
  if r0 and r0.edges and r0.edges[nd] and ahead < 1 then return false end -- walked: that room is cleared
  local plan = ataxiaTemp and ataxiaTemp.mnemLavaPlan
  if plan and plan.room == cur and plan.dir == nd then return false end -- lava: pass through
  return true
end

function M._preNumb(dir)
  if not ataxiaBasher_senselessFlurryNumb or not M._newDoor(dir) then return false end
  return ataxiaBasher_senselessFlurryNumb() ~= nil
end

-- SEND A MOVE AS ONE QUEUE ENTRY (v4.7.515). `cmds` is a list such as { "stand", "n" }. It goes
-- out as `setalias lvmove stand/n` and `queue addclear free lvmove` (ataxia_queueChain,
-- ataxia/003), so the step waits on the server for balance and equilibrium instead of going out
-- raw. Without the helper it goes the old way, raw. Returns true when it went by alias.
function M._queueMove(cmds)
  if M.swarm and M.swarm.rideReplaced then M.swarm.rideReplaced(cmds) end -- it deletes a return home that waited (009)
  if ataxia_queueChain then return (ataxia_queueChain("free", "lvmove", cmds)) end
  local sep = (ataxia.settings and ataxia.settings.separator) or ";"
  send("queue addclear free " .. table.concat(cmds, sep))
  return false
end

-- END A STEP'S WAIT FOR EQUILIBRIUM (2026-12-07): the step is no longer ours to watch; the exit is kept
-- (the door did not refuse us). The caller ticks. Says why; returns the reason.
function M._endQueueWait(why)
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  disarmReckoning()
  M.explore.moving = false
  M.explore.queueWaitAt, M.explore.queueWaitSaid = nil, nil
  M._exploreEcho("<indian_red>" .. tostring(why) .. "<reset> while the step waited for equilibrium -- re-deciding (exit kept).")
  return why
end

-- A STEP SENT INTO A STUN WALKS US AWAY FROM THE BOSS (v4.7.857). Ironbeard rams us out of the room, stuns us and stands beside us again within
-- a second. The sweep saw an empty room and queued a step; the free queue held it for the stun and ran it at its end, away from him and past his
-- blow for leaving: 4 times in one fight of 77 s, about 15 s of swings and 1,821 health (OURS, 2026-12-24 19:39). So: no new step while the stun
-- stands (M._exploreTick), and a step that waits is taken back when a denizen comes in (M._takeBackStep).
-- Does the stun stand? Only with its clock (ataxiaBasher_stunStart, basher/001), and no longer than its own failsafe: that timer can be lost, and
-- the sweep must not stand still for a flag that nobody ends (its end line can be hidden, in a blackout or by a dropped link).
function M._stunStands()
  if not (ataxia and ataxia.afflictions and ataxia.afflictions.stun) then return false, "not stunned" end
  local at = tonumber(ataxiaTemp and ataxiaTemp.stunAt)
  if not at then return false, "a stun with no clock" end
  local age = nowE() - at
  if age < 0 or age > (tonumber(ataxiaBasher_STUN_FAILSAFE) or 5) then return false, "an old stun flag" end
  return true
end

-- Take back the sweep's own step that still waits on the server. The game reads the alias when the entry runs, so `lvmove` becomes a bare
-- `stand` (009 does the same to a queued way back in) and nobody else's entry is touched; a queue clear would take what waits there too.
-- Only our own entry: not once the game said that it ran, not when anybody set `lvmove` after us (an escape, LEAVE, a chase, the lava exit,
-- a leap over a wall), not while the swarm or an escape owns the move, not in lava. Returns true, or false and why not.
function M._takeBackStep()
  local T = ataxiaTemp
  local q = T and T.mnemStepQ
  if type(q) ~= "table" then return false, "no step of ours waits" end
  if not q.alias or (T.chainAlias or {}).lvmove ~= q.alias then
    T.mnemStepQ = nil
    return false, "another move took the alias"
  end
  local owner = M._swarmOwnsMove()
  if owner then return false, owner end
  if M.roomLava() then return false, "standing in lava" end
  if not (ataxia_setChainAlias and ataxia_setChainAlias("lvmove", { "stand" })) then return false, "the alias was not set" end
  return true -- the alias is no longer the step's: a second call finds nothing
end

-- Every tick, before anything is decided: a step that must not run any more. In flight, only when a denizen came in (our own and the mount do not
-- count). Not in flight, it is a copy from the room that we were thrown out of, and it would run here. Returns true when it took one back.
function M._stunTakeBack()
  local e, T = M.explore, ataxiaTemp
  if e.tacticalMove or not (T and T.mnemStepQ) or not M._stunStands() then return false end
  if e.moving and not (MAP and MAP.current == e.fromRoom and M._denizenCount() > 0) then return false end
  local dir = tostring(T.mnemStepQ.dir)
  if not M._takeBackStep() then return false end
  local why = "the step " .. dir .. " of the room before may still wait for the end of a stun"
  if e.moving then
    why = "a denizen came in while the step " .. dir .. " waited for the end of a stun"
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    T.mnemStep = nil
    disarmReckoning()
    MAP._lastMoveDir = nil -- a step that never runs names no door of the map (as M.onWrongDir)
    e.moving = false
    e.queueWaitAt, e.queueWaitSaid = nil, nil
    M._exploreEcho("<goldenrod>" .. why .. "<reset> -- taken back, deciding again.")
  end
  if ataxia_decision then ataxia_decision("explore", "take back", why) end
  return true
end

function M._exploreMove(dir, isRetry)
  -- Never move while a tumble is in flight (v4.7.243): a walk between "You begin to tumble"
  -- and "You tumble out of the room." cancels it. The swarm's own machinery re-decides once
  -- the tumble resolves (S.onTumbleDone), so dropping the step here loses nothing.
  if M.swarm and M.swarm.moveLocked and M.swarm.moveLocked() then return end
  -- NEVER SEND A DIRECTION THE SERVER REFUSED FROM THIS ROOM (v4.7.605): see condemnedStep. A
  -- retry re-sends the move in flight and is not a new pick.
  local here = MAP and MAP.current
  -- NO STEP OF THE SWEEP INTO KNOWN LAVA WHILE THE CROSSING'S GATE DOES NOT HOLD (2026-12-14, M._lavaStepHeld):
  -- a first send has passed the gate in the tick; this is for the re-sends (the move timeout, an ice slip, a
  -- fall), which came here with no question asked. The move ends and the tick decides again.
  if not M.explore.tacticalMove and here then
    local lavaHeld = M._lavaStepHeld(here, dir)
    if lavaHeld then
      if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
      if ataxiaTemp then ataxiaTemp.mnemStep = nil end
      disarmReckoning()
      M.explore.moving = false
      M._exploreEcho("<indian_red>LAVA<reset> -- not moving " .. tostring(dir) .. ": it leads into lava and "
        .. tostring(lavaHeld) .. "; deciding again.")
      -- A first pick that only the grid's cell names as lava (an exit of the prose): remembered as a lava edge,
      -- so the sweep's own pick (M._stepRefusal) does not offer it again on the next tick, and the next.
      local ndl = MAP.normDir and MAP.normDir(dir)
      if not isRetry and ndl and not M.edgeIsLava(here, ndl) then
        M.explore.lavaEdges[here] = M.explore.lavaEdges[here] or {}
        M.explore.lavaEdges[here][ndl] = { at = nowE(), cur = nil,
          ripple = tonumber(M.run and M.run.ripple) or 0, why = "lava by another record" }
      end
      if ataxia_decision then
        ataxia_decision("explore", "hold", "lava crossing: step " .. tostring(dir) .. " not sent: " .. tostring(lavaHeld))
      end
      M._scheduleTick(1.5)
      return
    end
  end
  if not isRetry and not M.explore.tacticalMove and here and condemnedStep(here, dir) then
    local n = wallStreak(dir)
    if n >= WALL_STREAK_STOP then return wallBreak(dir, n, "the sweep chose the wall") end
    M._exploreEcho("<red>not moving " .. tostring(dir) .. "<reset>: the server said there is no exit "
      .. tostring(dir) .. " here; rerouting.")
    M._scheduleTick()
    return
  end
  M.explore.moving = true
  M.explore.fromRoom = MAP and MAP.current
  M.explore.fromDir = dir
  -- OUR OWN WALL STANDS ON THIS EDGE: LEAP IT (2026-12-07). The sweep sent a plain walk on every
  -- edge and left the wall to the "A wall blocks your way." reflex (M.onWallBlocked). In the
  -- Margam wade (kb/raw/live/2026-12-07_disrupted_eq_stuck_margam.txt) the melt gave up and the
  -- walk went west into our own icewall. A walk on the edge that S.wallRaised names is a leap
  -- from the start (mountjump from the saddle; a walk when `mnem swarm leap` is off).
  local step, jumpVerb, jumpShort, legNote = dir, nil, nil, nil
  do
    local S = M.swarm
    local walled = S and S.wallRaised and here and S.wallRaised[here]
    local wn = type(walled) == "string" and MAP and MAP.normDir and MAP.normDir(walled)
    local dn = MAP and MAP.normDir and MAP.normDir(dir)
    local leapOff = S and S._cfg and S._cfg().leap == false
    if wn and dn and wn == dn and not leapOff then
      local verb = (ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap")) or "leap"
      -- On foot the leap needs both legs ("Both of your legs must be free and unhindered to do that.",
      -- the raw file, Part A): with one out, walk, and say why (the wall line then hands it to onWallBlocked).
      if verb == "leap" and S._oneLegOut and S._oneLegOut() then
        legNote = "our wall stands there, a leg is out: no leap"
      else
        jumpVerb, jumpShort = verb, (MAP.shortDir and MAP.shortDir(dn)) or dir
        step = verb .. " " .. jumpShort
      end
    end
  end
  if not isRetry then
    M._deadlyStep(dir)
    M.explore.tries = 0
    M.explore.iceSlips = 0
    M.explore.dizzyFalls = 0
    M.explore.graveGrabs = 0
    M.explore.queueWaitAt, M.explore.queueWaitSaid = nil, nil
    if step ~= dir then
      M._exploreEcho("room clear -> moving <cyan>" .. dir .. "<reset> (our wall stands there: <cyan>" .. step .. "<reset>).")
    elseif legNote then
      M._exploreEcho("room clear -> moving <cyan>" .. dir .. "<reset> (" .. legNote .. ").")
    else
      M._exploreEcho("room clear -> moving <cyan>" .. dir .. "<reset>.")
    end
  end -- internal retries (timeout / ice) re-send silently
  -- Stand as part of the move: after clearing a room you're frequently prone, and
  -- a bare "free <dir>" would silently fail. Mirrors the basher's stand-first queue.
  local sep = (ataxia.settings and ataxia.settings.separator) or ";"
  -- HOMEBOUND boon (Runewarden, v4.7.163): "Returning to your raido cures you of all
  -- afflictions and restores you to full health. Not effective in the same location."
  -- The raido has to be laid somewhere we will NOT be standing, and the holding room is
  -- exactly that: we descend out of it and fight the whole 4x4 below. So sketch it on the
  -- ground in the holding room immediately before the descent -- the one `down` that
  -- leaves a room with no planar exits (see usableUnexplored). Once per ripple.
  local pre = ""
  -- THE DESCENT IS SENT AS "d" (M._nextExploreStep returns MAP.shortDir; our records: `setalias lvmove stand/d`). Both checks below
  -- compared `dir == "down"`, so neither the raido nor the hermit was ever laid by the sweep (Gemini's review, 2026-12-15).
  local isDown = (MAP and MAP.normDir and MAP.normDir(dir) or dir) == "down"
  -- A RETRY KEEPS THE SETUP (Kimi's review): a retry's `queue addclear free lvmove` deletes the first entry, and the flags below are already
  -- set, so the setup would be lost while the return believed it laid. It is re-sent with the step until a new step starts.
  ataxiaTemp = ataxiaTemp or {}
  if not isRetry then ataxiaTemp.mnemSetupPre = nil end
  -- LAID BY DEFAULT (the maintainer, 2026-12-15: "the raido is one of the best defence items in the game, and well worth the cost").
  -- SKETCH RAIDO costs 10 s of balance and a green ink, ACTIVATE HERMIT 2 s of equilibrium, here in the holding room before the first
  -- fight of the ripple; the worth and the cost in numbers: kb/mechanics/mnemosyne-boons.md, "Homebound and Seclusion: worth and cost".
  -- `mnem use homebound|seclusion off` lays nothing; `sketch` lays it and leaves the return to the player.
  local set = (ataxia and ataxia.settings) or {}
  local layRaido = set.homeboundReturn ~= false
  local layHermit = set.seclusionReturn ~= false
  if mnemHomebound and layRaido and isDown and not ataxiaTemp.raidoRipple then
    ataxiaTemp.raidoRipple = rippleNow() or true
    ataxiaTemp.raidoRoom = MAP and MAP.current -- "Not effective in the same location" (009 S._seclusionReady)
    ataxiaTemp.raidoUsed, ataxiaTemp.rideBacks = nil, nil
    pre = "sketch raido on ground" .. sep
    M._exploreEcho("<cyan>Homebound<reset> -- raido sketched in the holding room.")
  end
  -- SECLUSION boon (Jester, v4.7.385): "Returning to a hermit cures you of all afflictions and
  -- restores you to 200% of your maximum health. Not effective in the same location. This effect
  -- can only occur once per ripple." User: "do hermit in the room when we first enter the wade
  -- and go DOWN". ACTIVATE HERMIT (AB 608, 2s equilibrium) remembers this room; the swarm module's
  -- `S._maybeSeclusion` flings back to it at the panic floor. Same moment and shape as the raido.
  if mnemSeclusion and layHermit and isDown and not ataxiaTemp.hermitRipple then
    ataxiaTemp.hermitRipple = rippleNow() or true
    ataxiaTemp.seclusionRoom = MAP and MAP.current
    ataxiaTemp.seclusionUsed, ataxiaTemp.rideBacks = nil, nil
    pre = pre .. "activate hermit" .. sep
    M._exploreEcho("<cyan>Seclusion<reset> -- hermit activated in the holding room.")
  end
  -- SENSELESS FLURRY: NUMB BEFORE THE DOOR (v4.7.512, see M._preNumb). NUMB takes the equilibrium
  -- and a move needs it ("You are recovering equilibrium and cannot move yet."), so the move is
  -- its OWN queue entry: the game runs it when the equilibrium is back. One entry "numb;<dir>"
  -- would send the move at once, lose it, and wait for the move timeout.
  -- A SETUP THAT RAN IS NOT SENT AGAIN (tier 1 review of v4.7.696): its first piece goes as the LVMOVE entry, and the game's line
  -- "[System]: Running queued free command: LVMOVE" (M._stepQueueLine) says it ran; then a retry sends the step alone.
  if pre ~= "" then ataxiaTemp.mnemSetupPre, ataxiaTemp.mnemSetupRan = pre, nil
  elseif isRetry and ataxiaTemp.mnemSetupPre and not ataxiaTemp.mnemSetupRan then pre = ataxiaTemp.mnemSetupPre end
  -- The setup's own time (the raido: 10.00 s of balance BASE, ABADMIN 1150; the hermit: 2 s of equilibrium) goes on the move timeout,
  -- as the numb's does, or the timeout re-sends a step that only waits (Gemini's review).
  local setupWait = (pre:find("raido", 1, true) and 11) or (pre ~= "" and 3) or 0
  local numbFirst = (not isRetry) and pre == "" and M._preNumb(dir)
  local byAlias = false
  -- THE BLOODSHIELD BEFORE A NEW DOOR (v4.7.815): it blocks the first attack in there. Sent by itself, now; the step's queue entry waits the
  -- 0.71 s for the equilibrium. It stays up until an attack takes it, so a sweep through empty rooms pays once.
  if not isRetry and ataxiaBasher_bloodshieldQuiet and M._newDoor(dir, true) then
    pcall(ataxiaBasher_bloodshieldQuiet, "before the step " .. tostring(dir), "explore")
  end
  if numbFirst then
    M._exploreEcho("<cyan>Senseless Flurry<reset> -- numb first, then <cyan>" .. dir .. "<reset>.")
    M._queueMove({ "stand", "numb" }) -- one entry (v4.7.515)
    send("queue add free " .. step)
  elseif pre ~= "" then
    -- THE RAIDO AND THE HERMIT ARE EACH THEIR OWN ENTRY (stage 2 of the boon use, 2026-12-15; Gemini's review of v4.7.693). SKETCH RAIDO
    -- costs 10 s of balance (kb/raw/abadmin/runelore_raido_1150.txt) and ACTIVATE HERMIT 2 s of equilibrium; in one entry the next command
    -- ran right behind, was refused, and waited for the move timeout. Each goes in the free queue, which waits for balance and equilibrium.
    local pieces = {}
    for piece in pre:gmatch("[^" .. (sep:gsub("%p", "%%%0")) .. "]+") do pieces[#pieces + 1] = piece end
    M._queueMove({ "stand", pieces[1] })
    for i = 2, #pieces do send("queue add free " .. pieces[i]) end
    send("queue add free " .. step)
  else
    -- ONE ENTRY (v4.7.515): `stand;<dir>` queued only the stand and sent the step raw, which the
    -- game refused off equilibrium ("You are recovering equilibrium and cannot move yet.",
    -- kb/raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt rows 124-125).
    byAlias = M._queueMove({ "stand", step }) and true or false
  end
  -- Our entry in the queue, known by the alias that we just set (M._takeBackStep).
  ataxiaTemp.mnemStepQ = byAlias and not M.explore.tacticalMove
    and { dir = dir, alias = ataxiaTemp.chainAlias and ataxiaTemp.chainAlias.lvmove } or nil
  -- What we sent, for the refusal to recover (as M.onWallBlocked and the swarm do).
  if jumpVerb and ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(jumpShort, jumpVerb) end
  -- Arm the dead reckoning for exactly this one step (v4.7.251). Under dementia several room
  -- events arrive inside one move's window; without arming, each advanced the position again.
  if MAP.drArm and MAP.drActive and MAP.drActive() then MAP.drArm(dir) end
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  M.explore.clambered = false
  M._explMoveOnTimeout = function()
    M._explMoveT = nil
    if not (M.explore.on and M.explore.moving) then return end
    -- A MOVE THAT WAITED BEHIND A NUMB (v4.7.512, review). It sat in the queue for the numb's
    -- equilibrium; a denizen that walked in meanwhile made the basher attack, and that round's
    -- `queue addclearfull` took the move out. Re-sending it now would wipe the attack and walk
    -- away from the fight, so the room is decided again instead: the tick sees the denizen.
    if numbFirst and MAP and MAP.current == M.explore.fromRoom
       and M._roomHasDenizens and M._roomHasDenizens() then
      disarmReckoning()
      M.explore.moving = false
      M._exploreEcho("<yellow>a denizen came in while the move waited for the numb<reset> -- fighting here.")
      return M._exploreTick()
    end
    -- THE MOVE IS STILL IN THE SERVER'S QUEUE (2026-12-07). The step goes out as `queue addclear free
    -- lvmove`, which waits for equilibrium. In the Margam wade the equilibrium stayed down three
    -- minutes; every 5 s this timeout re-sent the same queued step (and every 10 s condemned the real
    -- exit and picked it again: "room clear -> moving w." 18 times), and said nothing about why. While
    -- the equilibrium is down the step has not failed: it waits. Say so once and wait again, up to
    -- MOVE_QUEUE_WAIT (longer than the equilibrium watch's three CONCENTRATEs, 014_Balance_Timers), then
    -- re-decide WITHOUT condemning the exit. Only the equilibrium: the basher keeps the balance down in
    -- every fight. A denizen in the room ends the wait at once (here and in M._exploreTick): while
    -- `moving` holds, the tick returns early and the swarm (S.onTick, hit and run) never decides.
    local vit = gmcp and gmcp.Char and gmcp.Char.Vitals
    local eqDown = vit and vit.eq ~= nil and tostring(vit.eq) ~= "1"
    -- WHILE A SETUP IS QUEUED THE BALANCE IS OURS TOO (tier 1 review of v4.7.696): SKETCH RAIDO spends 10 s of balance, and the step
    -- waits behind it in the free queue. Counted only with a setup: the basher keeps the balance down in every fight.
    local balDown = pre ~= "" and vit and vit.bal ~= nil and tostring(vit.bal) ~= "1"
    if (eqDown or balDown) and MAP and MAP.current == M.explore.fromRoom and M.explore.fromRoom then
      if M._roomHasDenizens and M._roomHasDenizens() then
        M._endQueueWait("a denizen is here")
        return M._exploreTick()
      end
      local nowT = getEpoch()
      M.explore.queueWaitAt = M.explore.queueWaitAt or nowT
      local waited = nowT - M.explore.queueWaitAt
      if waited < MOVE_QUEUE_WAIT then
        if not M.explore.queueWaitSaid then
          M.explore.queueWaitSaid = true
          M._exploreEcho("<goldenrod>WAIT<reset> -- the step " .. tostring(dir) .. " waits in the queue for our "
            .. (eqDown and "equilibrium" or "balance (the setup before it)") .. "; not re-sending it.")
        end
        M._explMoveT = tempTimer(MOVE_TIMEOUT, M._explMoveOnTimeout)
        return
      end
      M._endQueueWait(string.format("%s down %.0f s", eqDown and "equilibrium" or "balance", waited))
      return M._exploreTick()
    end
    -- Still in the room we left -> the move didn't take.
    if MAP and MAP.current == M.explore.fromRoom and M.explore.fromRoom then
      if (M.explore.tries or 0) < MOVE_RETRIES then
        M.explore.tries = (M.explore.tries or 0) + 1
        return M._exploreMove(dir, true) -- retry the same exit (lag / transient prone)
      end
      -- Give up on this exit for the session so we don't retry a wall forever --
      -- UNLESS this was a swarm-tactics move: those walk KNOWN edges (we just came
      -- through them), and condemning a real exit would poison the sweep. Nor while
      -- DIZZY (v4.7.426): a fall whose line we did not see is ours, not the door's.
      local nd = MAP.normDir and MAP.normDir(dir)
      local dizzy = ataxia.afflictions and ataxia.afflictions.dizziness
      if nd and not M.explore.tacticalMove and not dizzy then
        M.explore.failed[M.explore.fromRoom] = M.explore.failed[M.explore.fromRoom] or {}
        M.explore.failed[M.explore.fromRoom][nd] = true
      end
    end
    disarmReckoning()
    M.explore.moving = false
    if M.explore.tacticalMove then
      M.explore.tacticalMove = false
      if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed) end
    end
    M._exploreTick()
  end
  -- THE FIRST SEND OF A STEP BY ALIAS IS WATCHED (2026-12-14, see STEP_LOST_AFTER): M._stepPoll hands a step
  -- that the game took and never ran back to the tick, and hands over to the timeout below at MOVE_TIMEOUT.
  -- Session state on ataxiaTemp, not on the saved M (review of b9116afe).
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemGlanceDefer = nil -- a step was sent: any glance wait belonged to the decision before it
  local here2 = MAP and MAP.current
  local lost = ataxiaTemp.mnemStepLost
  local lostHere = (lost and lost.room == here2 and lost.n) or 0
  ataxiaTemp.mnemStep = nil
  if byAlias and not isRetry and not numbFirst and lostHere < STEP_LOST_MAX then
    ataxiaTemp.mnemStep = { sentAt = nowE(), room = here2, dir = dir }
    M._explMoveT = tempTimer(STEP_POLL, function() M._stepPoll() end) -- by name: a reload runs the new code
    return
  end
  -- The numb's equilibrium is part of this move: without the extra time the timeout would
  -- re-send a move that is only waiting, and spend the one retry.
  M._explMoveT = tempTimer(MOVE_TIMEOUT + (numbFirst and PRE_NUMB_WAIT or 0) + setupWait, M._explMoveOnTimeout)
end

-- Balance and equilibrium both up (gmcp Char.Vitals). No vitals: true, so the glance wait behaves as before.
-- The step watch asks M._stepAble instead: can a `free` entry run now? Balance, equilibrium, not bound, not
-- paralysed, not stunned (HELP 4.6.1, kb/raw/help/4.6.1_queueing.txt). That is the swarm's S._moveAble (009;
-- paralysis is in its FLY_BLOCKERS); the paralysis line below is for a session without the swarm (review of
-- b9116afe: a step held by paralysis is waiting, not lost).
function M._balEqUp()
  local vit = gmcp and gmcp.Char and gmcp.Char.Vitals
  if not vit or vit.bal == nil or vit.eq == nil then return true, "no vitals" end
  local b, e = tostring(vit.bal) == "1", tostring(vit.eq) == "1"
  if b and e then return true end
  if not b and not e then return false, "balance and equilibrium" end
  return false, b and "equilibrium" or "balance"
end

function M._stepAble()
  local S = M.swarm
  if S and S._moveAble then
    local ok, able, why = pcall(S._moveAble)
    if not ok then return false, "the swarm's move check failed" end
    if not able then return false, why end
  else
    local up, down = M._balEqUp()
    if not up then return false, "off " .. tostring(down) end
  end
  local a = ataxia and ataxia.afflictions or {}
  if a.paralysis then return false, "paralysed" end
  return true
end

-- Does the swarm or an escape own the move now? Then the sweep's step is not ours to send again.
function M._swarmOwnsMove()
  local T = ataxiaTemp or {}
  local S = M.swarm
  if T.escapeMode then return "an escape owns the move" end
  if T.swarmHold then return "the swarm holds the queue" end
  if T.seclusionSentAt then return "the Seclusion fling is on its way" end
  if T.tumbleDir then return "a tumble is in flight" end
  if S and S._moveWatch then return "the swarm watches its own move" end
  if S and S.state and S.state ~= "idle" then return "the swarm is " .. tostring(S.state) end
  return nil
end

-- The game's queue lines about our step (trigger mnemosyne/114): "[System]: Added LVMOVE to your free queue."
-- and "[System]: Running queued free command: LVMOVE". Only while a watched step waits. Returns true when used.
-- TWO REFUSALS (v4.7.846): "Now now, don't be so hasty!" (the step ran and was refused: too many moves within a second) and "[System]: Your queue is
-- full." (it was never added). Both waited out MOVE_TIMEOUT: 14 times and 59 s in the Serpent wade of 2026-12-23 (OURS), each with the way free.
function M._stepQueueLine(text)
  if type(text) == "string" and ataxiaTemp and text:find("^%[System%]: Running queued [%w! ]+ command: LVMOVE") then
    ataxiaTemp.mnemStepQ = nil -- it ran: nothing of ours waits (M._takeBackStep)
  end
  if type(text) == "string" and ataxiaTemp and ataxiaTemp.mnemSetupPre and not ataxiaTemp.mnemSetupRan
     and text:find("^%[System%]: Running queued [%w! ]+ command: LVMOVE") then
    ataxiaTemp.mnemSetupRan = true -- the setup's entry ran (M._exploreMove): a retry does not send it again
  end
  local st = ataxiaTemp and ataxiaTemp.mnemStep
  local e = M.explore
  if type(text) ~= "string" or not (st and e and e.moving) or e.tacticalMove then return false end
  if text:find("^%[System%]: Running queued [%w! ]+ command: LVMOVE") then
    st.ran, st.refused = nowE(), nil
    return true
  end
  if text:find("^%[System%]: Added LVMOVE to your ") then
    st.added, st.refused = nowE(), nil -- the full queue was another command's
    return true
  end
  if text:find("^Now now, don't be so hasty!") and st.ran then
    st.refused, st.goAt = "the game wants a slower step", nowE() + STEP_HASTY_WAIT
    return true
  end
  if text:find("^%[System%]: Your queue is full%.") and not st.added then
    st.refused, st.goAt = "the queue was full", nowE()
    return true
  end
  return false
end

-- Stop watching: the timeout of the old way takes the rest of MOVE_TIMEOUT, counted from the send. Says why.
local function stepWatchOff(st, why)
  ataxiaTemp.mnemStep = nil
  local left = MOVE_TIMEOUT - (nowE() - (tonumber(st and st.sentAt) or nowE()))
  M._explMoveT = tempTimer(math.max(0.1, left), M._explMoveOnTimeout)
  return false, why
end

-- THE STEP WATCH (2026-12-14). Every STEP_POLL s while a watched step is in flight. A step that ran, or one
-- whose Added line never came (the queue alerts are off), is left to the arrival and to MOVE_TIMEOUT, as
-- before. A step the game took and did not run, while the free queue could run it (M._stepAble) for
-- STEP_LOST_AFTER s, still in the room we left, was cleared from the queue (a `queue addclear free`, `cq all`
-- or an addclearfull round). It is NOT sent again from here (review of b9116afe): the move ends and the tick
-- decides again, so every hold (bleed, hidden health, fracture, Haemophiliac, spawn), the lava crossing's
-- gate, the pauses and the swarm see it first. That is no second move: the game said the first never ran,
-- and the next step is `queue addclear free lvmove`, which replaces any copy. While the swarm or an escape owns
-- the move the watch stops and leaves it to MOVE_TIMEOUT; so does the lava exit. At most STEP_LOST_MAX hand-backs
-- per room. A step that the game refused (`st.refused`, M._stepQueueLine) goes back the same way, at `st.goAt`. Returns what it did and why.
function M._stepPoll()
  M._explMoveT = nil
  local e = M.explore
  local st = ataxiaTemp and ataxiaTemp.mnemStep
  if not st then
    -- The watch was dropped under a live step (a reload of this session): the old timeout takes it.
    if e.on and e.moving and not e.tacticalMove and M._explMoveOnTimeout then
      M._explMoveT = tempTimer(MOVE_TIMEOUT, M._explMoveOnTimeout)
      return false, "no watched step: the move timeout takes it"
    end
    return false, "no watched step"
  end
  if not (e.on and e.moving) or e.tacticalMove then
    ataxiaTemp.mnemStep = nil
    return false, "the step is no longer the sweep's"
  end
  local nowT = nowE()
  if nowT - (tonumber(st.sentAt) or nowT) >= MOVE_TIMEOUT then
    ataxiaTemp.mnemStep = nil
    if M._explMoveOnTimeout then return M._explMoveOnTimeout() end
    disarmReckoning()
    e.moving = false
    M._exploreEcho("<yellow>the step " .. tostring(st.dir) .. " has no timeout<reset> -- deciding again.")
    return M._exploreTick()
  end
  local owner = M._swarmOwnsMove()
  if owner then return stepWatchOff(st, owner) end
  local stillHere = MAP and e.fromRoom ~= nil and MAP.current == e.fromRoom
  if stillHere and (st.refused or (st.added and not st.ran)) then
    if M._stepAble() then
      st.readyAt = st.readyAt or nowT
      if (st.refused and nowT >= st.goAt) or (not st.refused and nowT - st.readyAt >= STEP_LOST_AFTER) then
        local lava = M.lavaOwnsMove and M.lavaOwnsMove()
        if lava then return stepWatchOff(st, lava) end
        local lost = ataxiaTemp.mnemStepLost
        if not (lost and lost.room == MAP.current) then lost = { room = MAP.current, n = 0 } end
        lost.n = lost.n + 1
        ataxiaTemp.mnemStepLost = lost
        ataxiaTemp.mnemStep = nil
        disarmReckoning()
        e.moving = false
        M._exploreEcho(st.refused and ("<grey>the step " .. tostring(st.dir) .. " was refused (" .. st.refused .. ")<reset> -- deciding again.")
          or ("<goldenrod>the step " .. tostring(st.dir) .. " left the queue without running<reset> (a queue"
          .. " clear took it; able to move " .. string.format("%.1f", nowT - st.readyAt) .. " s) -- deciding again."))
        M._exploreTick()
        return true, "handed back to the tick"
      end
    else
      st.readyAt = nil
    end
  end
  M._explMoveT = tempTimer(STEP_POLL, function() M._stepPoll() end)
  return false, "watching"
end

-- Arm the in-flight machinery for a SWARM-TACTICS move whose actual send rides the
-- attack chain (or is sent by 009 itself). Same guards as _exploreMove -- one move in
-- flight, timeout recovery -- but flagged so no failure path ever condemns the walked
-- edge into explore.failed. `timeout` overrides MOVE_TIMEOUT for moves that wait on a
-- queued balance chain (the pull) so the hold isn't cleared under a still-live chain.
function M._tacticalArm(dir, timeout)
  M.explore.moving = true
  M.explore.tacticalMove = true
  M.explore.fromRoom = MAP and MAP.current
  M.explore.fromDir = dir
  M.explore.tries = 0
  M.explore.iceSlips = 0
  M.explore.dizzyFalls = 0
  M.explore.graveGrabs = 0
  -- Under dementia the swarm's steps count too (v4.7.803). They did not: the landing of a pull looked like a lost move, the step was sent
  -- again, and we walked on through real rooms while the map stood still.
  if MAP and MAP.drArm and MAP.drActive and MAP.drActive() then MAP.drArm(dir) end
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  M.explore.clambered = false
  M._explMoveOnTimeout = function()
    M._explMoveT = nil
    if not M.explore.moving then return end
    M.explore.moving = false
    M.explore.tacticalMove = false
    if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed, true) end -- true: the timer, not a line that says so
    M._scheduleTick()
  end
  M._explMoveT = tempTimer(timeout or MOVE_TIMEOUT, M._explMoveOnTimeout)
end

-- Cancel an in-flight move WITHOUT any failure/condemn callback: the swarm module is
-- seizing control (emergency escape at crash HP) and a stale `moving` flag would gate
-- every later tick -- including the recovery hover's own self-tick loop. A genuine
-- explorer move that gets disarmed is simply re-decided on the next decidable tick.
function M._disarmMove()
  M._tacticalDisarm()
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  M.explore.moving = false
  M.explore.tacticalMove = false
end

-- RUBBLE: "You begin to slowly clamber over the rubble that blocks your way." (v4.7.357,
-- trigger mnemosyne/104). Unlike the ice slip the move has NOT failed -- it is happening, slowly --
-- and the Psion's Earthquake boon now piles rubble on our own exits in every crowded room. Left
-- alone, MOVE_TIMEOUT (5s) would read a long clamber as a move that never took and RE-SEND it,
-- restarting the clamber, and after MOVE_RETRIES condemn a real exit (a tactical move would be
-- handed back to the swarm as failed instead). So the clamber line re-arms the pending timeout for
-- CLAMBER_GRACE: once per sent move (each arm resets `clambered`), and only for a move of ours in
-- flight. The timeout itself is unchanged -- if the grace runs out, it does what it always did.
function M.onClamber()
  if M.swarm and M.swarm.onSlowWalk then M.swarm.onSlowWalk(4) end -- a step of the swarm: not dead, only slow (009 S._checkMoveWatch)
  if not (M.explore.moving and M._explMoveT and M._explMoveOnTimeout) then return end
  if M.explore.clambered then return end
  M.explore.clambered = true
  pcall(killTimer, M._explMoveT)
  M._explMoveT = tempTimer(CLAMBER_GRACE, M._explMoveOnTimeout)
end

-- "You slip and fall on the ice as you try to leave." -- or, mounted (v4.7.368), "Your mount
-- slips and falls on the ice as you try to leave." An icy room fails the move
-- (you fall prone) but the EXIT is fine, so keep re-sending the stand+move until we
-- actually leave. Moving REQUIRES balance but a slip does not TAKE it (user, 2026-09-30), so the
-- re-send -- on the free queue, which waits for balance -- goes out at once. Keep re-sending until we
-- actually leave -- never count it against the exit as failed, and re-arm the move
-- timeout so it doesn't fire mid-struggle. Capped at MAX_ICE_SLIPS so a permanently
-- stuck exit still yields eventually.
function M.onIceSlip()
  -- Any slip proves THIS room is icy (we slip leaving it): tactical moves out of it tumble from
  -- now on (v4.7.370, user: "With ice, try tumbling instead").
  if M.swarm and M.swarm.noteIce then pcall(M.swarm.noteIce, MAP and MAP.current) end
  if not (M.explore.on and M.explore.moving and M.explore.fromDir) then return end
  -- A tumble in flight owns the movement (v4.7.243) -- do not count its slip or re-send under it.
  if M.swarm and M.swarm.moveLocked and M.swarm.moveLocked() then return end
  M.explore.iceSlips = (M.explore.iceSlips or 0) + 1
  -- TACTICAL moves get their own, much smaller budget (v4.7.243).
  local tactical = M.explore.tacticalMove and true or false
  local cap = tactical and MAX_TACTICAL_ICE_SLIPS or MAX_ICE_SLIPS
  if M.explore.iceSlips > cap then
    M._exploreEcho("<indian_red>stuck on the ice<reset> after " .. cap .. " tries -- skipping this exit.")
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    local nd = MAP.normDir and MAP.normDir(M.explore.fromDir)
    if nd and M.explore.fromRoom and not M.explore.tacticalMove then -- never condemn a walked tactical edge
      M.explore.failed[M.explore.fromRoom] = M.explore.failed[M.explore.fromRoom] or {}
      M.explore.failed[M.explore.fromRoom][nd] = true
    end
    disarmReckoning()
    M.explore.moving = false
    if M.explore.tacticalMove then
      M.explore.tacticalMove = false
      if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed) end
    end
    return M._exploreTick()
  end
  -- RE-SEND THE REAL COMMAND (v4.7.243). `_exploreMove` sends a bare `stand;<dir>` WALK. For a
  -- sweep step that is exactly right; for a tactical retreat it is the wrong command entirely --
  -- it discards the `leap`/`backflip` the escape was, and a walk into our own standing icewall
  -- silently fails. The death log shows this looping: "slipped on the ice -- up and going again"
  -- against a room reporting "An icewall is here, blocking passage to the north".
  --
  -- So hand tactical slips back to the swarm, which re-sends its OWN verb via `_tacticalGo`
  -- (bounded by S.PULL_RETRIES, hold re-armed, route anchor restored). `M.explore.moving` must
  -- be cleared first or S.onMoveFailed's re-arm would collide with the in-flight move it is
  -- replacing.
  if tactical then
    M._exploreEcho("<grey>slipped on the ice mid-retreat -- <cyan>re-sending the retreat<reset>.")
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    M.explore.moving = false
    M.explore.tacticalMove = false
    if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed) end
    return
  end
  M._exploreEcho("<grey>slipped on the ice -- up and going again.")
  M._exploreMove(M.explore.fromDir, true) -- re-send (silent; keeps tries, re-arms timeout)
end

-- A MOVE THAT FAILED AND TOOK OUR BALANCE, through an exit that is good: a dizzy fall, or gravehands.
-- Re-send the stand+move on the free queue, which waits for the balance, and give its timeout `t.grace`
-- more. NEVER condemn the exit, not even at the cap: the exit did not refuse us. Each cause has its own
-- counter in M.explore.
local function moveTripped(t)
  if not (M.explore.on and M.explore.moving and M.explore.fromDir) then return end
  -- A tumble in flight owns the movement (v4.7.243).
  if M.swarm and M.swarm.moveLocked and M.swarm.moveLocked() then return end
  local n = (M.explore[t.counter] or 0) + 1
  M.explore[t.counter] = n
  if M.explore.tacticalMove then
    -- The swarm re-sends its OWN verb (leap / backflip / mountjump / tumble), bounded by PULL_RETRIES.
    M._exploreEcho("<grey>" .. t.what .. " mid-retreat -- <cyan>re-sending the retreat<reset>.")
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    M.explore.moving = false
    M.explore.tacticalMove = false
    if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed) end
    return
  end
  if n > t.cap then
    M._exploreEcho("<indian_red>" .. t.what .. "<reset> " .. t.cap .. " times -- re-deciding (exit kept).")
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    disarmReckoning()
    M.explore.moving = false
    return M._exploreTick()
  end
  M._exploreEcho("<grey>" .. t.what .. " -- " .. t.again .. ".")
  M._exploreMove(M.explore.fromDir, true) -- re-send (silent; keeps tries)
  -- The re-sent move waits for the balance that this took: give its timeout that much longer.
  if M._explMoveT and M._explMoveOnTimeout then
    pcall(killTimer, M._explMoveT)
    M._explMoveT = tempTimer(MOVE_TIMEOUT + t.grace, M._explMoveOnTimeout)
  end
end

-- "The ground seems to tilt and you fall with a thump." (trigger mnemosyne/109, v4.7.426). DIZZINESS
-- fails the move, knocks us prone and takes balance -- and it can be uncurable (Poindexter: "permanent
-- dizziness"), so the falls repeat all run. The exit is fine: re-send the stand+move like the ice slip,
-- on the free queue, which waits for the balance the fall took (one `lvmove` entry since v4.7.515). NEVER condemn the exit, not even at the
-- cap -- a fall is a property of us, and a condemned real door can strand the sweep. Its own counter,
-- so a dizzy room on ice does not spend the ice budget twice.
-- The swarm's own move first (2026-12-04, as M.onGraveGrab): the Magi kite's step out of a fight room was
-- thrown from the saddle and answered with a 6.3 s tumble (kb/raw/live/fire_elementals_kite_death_2026-12-04.txt).
-- Trigger 109 also reads the mounted throw since then.
function M.onDizzyFall()
  if M.swarm and M.swarm.onDizzyFall and M.swarm.onDizzyFall() then return end
  return moveTripped({ counter = "dizzyFalls", cap = MAX_DIZZY_FALLS, grace = DIZZY_GRACE,
    what = "fell (dizzy)", again = "up and going again" })
end

-- "The hands of the grave grasp at your ankles and throw you off balance." (trigger mnemosyne/125,
-- v4.7.593). The affix Suffering of Abbadon puts gravehands in a room on a kill. The move fails and costs
-- 1.0 s of balance, but the explorer waited out its 5 s timeout, 32 times of 34 in the log of 2026-12-03,
-- and then gave up a good exit (kb/mechanics/mnemosyne-affixes.md). The swarm's own move first: its watch
-- has the verb (leap, tumble, the step back in).
function M.onGraveGrab()
  if M.swarm and M.swarm.onGraveGrab and M.swarm.onGraveGrab() then return end
  return moveTripped({ counter = "graveGrabs", cap = MAX_GRAVE_GRABS, grace = GRAVE_GRACE,
    what = "the hands of the grave held us", again = "going again when the balance is back" })
end

-- "A wall blocks your way." / "A wall bars your path." (trigger 025): an icewall --
-- ours from the swarm tactic, or any affix/denizen wall -- rejects a WALK but not a
-- chitin-greaves LEAP (user-directed: leap it). The exit is REAL, so like the ice
-- slip this must never condemn it: replace the in-flight move with a leap and let
-- the already-armed move timer keep watching (its walk-retry just earns another
-- wall line -> another leap). Shares the ice-slip budget so a wall that somehow
-- defeats the leap still yields eventually.
function M.onWallBlocked()
  if not (M.explore.on and M.explore.moving and M.explore.fromDir) then return end
  if M.swarm and M.swarm.moveLocked and M.swarm.moveLocked() then return end -- v4.7.243
  local w = M.swarm and M.swarm._moveWatch
  if M.swarm and M.swarm.onHurtWalkWalled and M.swarm.onHurtWalkWalled() then return end -- a leap is refused on a hurt leg: the tumble went
  if w then w.stepAt = nil end -- the leap below is the answer to it, not the same step again (009 S._checkMoveWatch)
  -- MOUNTJUMP while mounted (v4.7.345): the leap is refused from the saddle, and a refused
  -- wall-crossing here spends an ice-slip and then condemns a REAL exit. basher/013 owns which.
  local verb = (ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap")) or "leap"
  -- `mnem swarm leap off` (v4.7.568): this player crosses no wall, so 15 refused leaps change nothing. Take another way.
  local noLeap = verb == "leap" and M.swarm and M.swarm._cfg and M.swarm._cfg().leap == false
  M.explore.iceSlips = (M.explore.iceSlips or 0) + 1
  if noLeap or M.explore.iceSlips > MAX_ICE_SLIPS then
    M._exploreEcho("<indian_red>wall would not yield<reset> " .. (noLeap and "(`mnem swarm leap` is off)" or ("after " .. MAX_ICE_SLIPS .. " leaps"))
      .. " -- giving up on this exit.")
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    local nd = MAP.normDir and MAP.normDir(M.explore.fromDir)
    if nd and M.explore.fromRoom and not M.explore.tacticalMove then -- never condemn a walked tactical edge
      M.explore.failed[M.explore.fromRoom] = M.explore.failed[M.explore.fromRoom] or {}
      M.explore.failed[M.explore.fromRoom][nd] = true
    end
    disarmReckoning()
    M.explore.moving = false
    if M.explore.tacticalMove then
      M.explore.tacticalMove = false
      if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed) end
    end
    return M._exploreTick()
  end
  local nd = (MAP.normDir and MAP.normDir(M.explore.fromDir)) or M.explore.fromDir
  local short = (MAP.shortDir and MAP.shortDir(nd)) or M.explore.fromDir
  -- THE LEAP OVER A WALL INTO KNOWN LAVA ASKS THE CROSSING'S GATE TOO (review of 4f795175): this send does not
  -- go through M._exploreMove, so a bleed at the bar or a drop of health while the wall held us was not asked.
  if not M.explore.tacticalMove then
    local lavaHeld = M._lavaStepHeld(MAP and MAP.current, nd)
    if lavaHeld then
      if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
      if ataxiaTemp then ataxiaTemp.mnemStep = nil end
      disarmReckoning()
      M.explore.moving = false
      M._exploreEcho("<indian_red>LAVA<reset> -- not leaping the wall " .. tostring(short) .. ": it leads into lava and "
        .. tostring(lavaHeld) .. "; deciding again.")
      if ataxia_decision then
        ataxia_decision("explore", "hold", "lava crossing: leap " .. tostring(short) .. " not sent: " .. tostring(lavaHeld))
      end
      M._scheduleTick(1.5)
      return
    end
  end
  M._queueMove({ "stand", verb .. " " .. short }) -- one entry (v4.7.515)
  if ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(short, verb) end
  M._exploreEcho("<grey>a wall blocks the way -- <cyan>" ..
    (verb == "mountjump" and "mountjumping" or "leaping") .. " it<reset>.")
end

-- gmcp Room.WrongDir: the server tells us the direction we just tried does not exist -- an
-- AUTHORITATIVE wall signal. Condemn the exit immediately instead of waiting out MOVE_TIMEOUT
-- (~10s with the one retry), and PRUNE it from the reported-exit graph so MAP.pathKnown/relayout
-- stop routing through a dementia-faked exit (005 otherwise leaves faked exits in .exits and the
-- sweep dead-ends "nowhere left to patrol"). Only acts on an in-flight explorer move; the failed
-- direction comes straight from the server body, not our reconstructed move-dir. Distinct from an
-- ice slip (move failed but exit is real -> onIceSlip re-sends) -- WrongDir fires ONLY for a truly
-- nonexistent exit, so it's safe to condemn outright.
function M.onWrongDir(dir)
  if not (M.explore.on and M.explore.moving) then return end
  local nd = MAP and MAP.normDir and MAP.normDir(dir)
  if not nd then return end
  local from = M.explore.fromRoom or (MAP and MAP.current)
  if from and not M.explore.tacticalMove then -- a tactical move walks a KNOWN edge; never condemn it
    M.explore.failed[from] = M.explore.failed[from] or {}
    M.explore.failed[from][nd] = true
    local noExit = wallState().noExit -- the server's word: no route uses it again (v4.7.605)
    noExit[from] = noExit[from] or {}
    noExit[from][nd] = true
    if MAP.rooms and MAP.rooms[from] and MAP.rooms[from].exits then
      MAP.rooms[from].exits[nd] = nil -- drop the non-existent exit from the known graph
    end
  end
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  M.explore.moving = false
  disarmReckoning() -- the step was refused: a later look must not be credited as one (v4.7.606)
  if M.explore.tacticalMove then
    M.explore.tacticalMove = false
    if M.swarm and M.swarm.onMoveFailed then pcall(M.swarm.onMoveFailed) end
    M._exploreEcho("<red>wall<reset> (" .. tostring(dir) .. ", server) on a tactical move -- reassessing.")
  else
    local n = wallStreak(dir)
    if n >= WALL_STREAK_STOP then
      if MAP then MAP._lastMoveDir = nil end
      return wallBreak(dir, n, "the server refused")
    end
    M._exploreEcho("<red>wall<reset> (" .. tostring(dir) .. ", server) -> condemned; rerouting.")
  end
  if MAP then MAP._lastMoveDir = nil end
  M._scheduleTick()
end

-- delay defaults to TICK_DELAY (the arrival settle time). Pass FAST_TICK after a
-- denizen change, where denizensHere is already current and we want to move on fast.
function M._scheduleTick(delay)
  if ataxiaTemp then ataxiaTemp.mnemHoldOn = nil end -- another tick is due: M._holdWait sets it again
  if M._explTickT then pcall(killTimer, M._explTickT); M._explTickT = nil end
  if ataxiaTemp then ataxiaTemp.mnemTickDue = nowE() + (delay or TICK_DELAY) end
  M._explTickT = tempTimer(delay or TICK_DELAY, function()
    M._explTickT = nil
    M._exploreTick()
  end)
end

-- Stall nudge (extracted from the watchdog timer so it's unit-testable without a
-- live timer). Nothing has progressed for WATCHDOG seconds -- no arrival, no
-- denizen change. The usual cause is a STALE GMCP snapshot: we actually moved, or
-- the room actually cleared, but Achaea never pushed a fresh Room.Info /
-- Char.Items, so no event ever woke us. A QUICKLOOK forces the server to re-send
-- both -- that fires gmcp.Room / "targets updated", which re-arms us and re-ticks
-- on fresh data. ql is free (no balance) so it's cheap and safe to do every stall.
-- Then schedule a tick anyway, so we re-decide even if the ql yields no event.
function M._watchdogNudge()
  -- NAVIGATION: its whole purpose is to unstick the SWEEP with a ql. Nothing self-preserving
  -- reaches it. (Behaviour unchanged -- this moves ownership to M._navRefusal, v4.7.263.)
  if not M.explore.on or M._navRefusal() then return end
  -- A move / ice-slip is in flight: its own machinery owns this (MOVE_TIMEOUT for a
  -- lost move; onIceSlip's MAX_ICE_SLIPS cap for a stuck icy exit). A ql here would
  -- fire gmcp.Room, be mistaken for an arrival, clear `moving`, kill the ice-slip
  -- retry chain and reset its counter -- livelocking the sweep on one exit. Leave it.
  if M.explore.moving then return end
  if M._roomHasDenizens() then
    M._exploreEcho("no progress for " .. WATCHDOG .. "s -- <cyan>QL<reset> to refresh (basher may be mid-fight; <a_darkmagenta>mnem explore off<reset> if stuck).")
  else
    M._exploreEcho("<grey>no progress for " .. WATCHDOG .. "s -- <cyan>QL<reset> to refresh the room.")
  end
  send("ql")
  M._scheduleTick()
end

-- Stall watchdog: if nothing progresses for WATCHDOG seconds while running, refresh
-- the room (QL) and re-decide rather than sit silently forever -- a room that never
-- clears (a wandered-in unlearned mob, a hard affliction, the basher switched off
-- underneath) or a stale GMCP snapshot would otherwise park the sweep. Re-armed on
-- every progress event; never hard-stops on its own.
function M._armWatchdog()
  if M._explWatchT then pcall(killTimer, M._explWatchT); M._explWatchT = nil end
  M._explWatchT = tempTimer(WATCHDOG, function()
    M._explWatchT = nil
    if not M.explore.on or M._navRefusal() then return end
    -- A sweep-end pause owns its own timed tick (the re-patrol); held, it waits on purpose (review 2 of v4.7.665).
    if M.explore.sweptPause then return end
    M._watchdogNudge() -- ql-refresh + re-tick on fresh data
    M._armWatchdog()   -- keep watching
  end)
end

-- Haemophiliac affix pacing predicate: TRUE while post-clear navigation should hold --
-- the kill's bleed must be CLOTTED before moving on (user spec), not just outlasted:
-- SSC does the clotting, down from its clot line (M._bleedBars), spending the affix's +20%
-- mana; our job is to stand still while it works. `ataxia.vitals.bleed` is live per
-- prompt (gmcp charstats "Bleed: N"). Hold while bleeding OR while HP is still down.
-- Pure (globals only); unit-tested. The flag is set by trigger 029 via
-- onHaemophiliacSeen (004) and cleared on run start / confirmed run end.
-- Last Word affix pacing predicate ("Denizens explode on death!", user spec 2026-08-02):
-- move to the next room only at >= 90% HP. The explosion lands at the exact moment the room
-- goes quiet -- i.e. the moment the sweep wants to walk on -- so without this the next
-- fight starts on a pool the last corpse already bit into.
--
-- Shares HAEMO_MOVE_HP with the Haemophiliac hold because the user set both to 90, but does
-- NOT share the bleed clause: an explosion is instantaneous, so there is nothing for SSC to
-- clot down and nothing to wait on but regeneration. Pure (globals only); unit-tested. The
-- flag is set by trigger 056 via onLastWordSeen (004), reset on run start and cleared on the
-- confirmed run end.
function M._lastWordHold()
  if not mnemLastWord then return false end
  return (M._hpHoldWaits(HAEMO_MOVE_HP))
end

-- WHO THE CLEAR-ROOM HOLDS SPEAK FOR (review 2026-12-04). With the explorer on they hold its step; with
-- it off they hold the brazier pull (M._brazierPick through M._engageHold). One helper names the caller
-- in what the holds say themselves (the Hot Springs cast, the two stall releases): the echo's tag and the
-- decision log's system, what the hold comes before, what goes on after a release, and the release's
-- action in the decision log.
function M._holdVoice()
  if M.explore.on then
    return { tag = "explore", before = "moving on", step = "the step", goes = "moving on", act = "move on" }
  end
  return { tag = "brazier", before = "the brazier pull", step = "the brazier pull",
    goes = "the brazier pull goes", act = "release" }
end
function M._holdEcho(msg)
  if M.explore.on then return M._exploreEcho(msg) end
  M.echo("<gold>[brazier]<reset> " .. tostring(msg))
end

-- THE HEALTH CLAUSE OF A SWEEP HOLD (the Haemophiliac, Last Word and spawn-on-kill holds; 2026-12-04
-- review). TRUE while health (the estimate while it is hidden, basher/018) is under `bar`.
--
-- While health is hidden, these holds waited without end: out of combat the estimate rises only on a
-- heal line, and the sip floor holds it at the sip line (80), under the 90 bar, so the 1.5 s re-tick
-- of M._exploreTick ran forever. Two rules now:
--   1. The bar goes through ataxia_hiddenHealBar (018), the one rule the swarm's heal bars read too:
--      while the sip floor proves its line (80 or more), a bar above that line is the line.
--   2. A hold must always end, so it STALLS OUT, as the fracture hold does (FRACTURE_STALL): while
--      health is hidden, HIDDEN_HOLD_STALL s with no rise of the estimate (no heal line, no floor:
--      anorexia, curing paused, sipping off, a sip line under 80 or not known) release it for this room,
--      with the reason echoed. Any rise restarts the clock. The release is kept for the room
--      (`released`); a fight here or a room change starts a new wait.
-- While health is visible nothing changes: regeneration and every sip show on the prompt.
-- Second return when it lets go: "stalled".
-- The bar the 90% holds wait for, as their echo says it: 90, or the sip line that hidden health
-- proves (ataxia_hiddenHealBar, basher/018), which is what M._hpHoldWaits waits for.
function M._hpHoldBar()
  local need = ataxia_hiddenHealBar and ataxia_hiddenHealBar(HAEMO_MOVE_HP)
  return tonumber(need) or HAEMO_MOVE_HP
end

-- FONT OF CREATION (v4.7.819): mana is our life too, and it can stop short of the bar (no elixir, manaleech), so its wait is the one that lets go
-- (M._manaHoldWaits). `healthOnly`: the Haemophiliac hold has its own mana wait.
function M._hpHoldWaits(bar, healthOnly)
  local waits, why = M._healthHoldWaits(bar)
  if waits or healthOnly or not (ataxia_fontMana and ataxia_fontMana()) then return waits, why end
  return M._manaHoldWaits(bar)
end

function M._healthHoldWaits(bar)
  local hp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("health")) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) or 100 -- the estimate while health is hidden (basher/018)
  local need, barWhy = bar, nil
  if ataxia_hiddenHealBar then need, barWhy = ataxia_hiddenHealBar(bar) end
  need = tonumber(need) or bar
  if hp >= need then return false end
  local why = ataxia_healthHidden and ataxia_healthHidden()
  ataxiaTemp = ataxiaTemp or {} -- the wait is a session belief: on ataxiaTemp, never on the saved ataxia.mnemosyne
  if not why then
    ataxiaTemp.mnemHiddenWait = nil
    return true
  end
  local now = (getEpoch and getEpoch()) or os.time()
  local room = MAP and MAP.current
  local w = ataxiaTemp.mnemHiddenWait
  if not w or w.room ~= room then
    w = { room = room, at = now, best = hp }
    ataxiaTemp.mnemHiddenWait = w
  end
  if w.released then return false, "stalled" end
  if hp > w.best then w.best, w.at = hp, now end
  if now - w.at < HIDDEN_HOLD_STALL then return true end
  w.released = true
  local msg = "health is hidden (" .. tostring(why) .. "): no line raised the estimate (" .. hp .. "%) toward "
    .. need .. "% in " .. HIDDEN_HOLD_STALL .. "s" .. (barWhy and (" (" .. tostring(barWhy) .. ")") or "")
  local voice = M._holdVoice()
  M._holdEcho("<indian_red>Hidden health<reset> -- " .. msg .. "; " .. voice.goes .. ".")
  if ataxia_decision then ataxia_decision(voice.tag, voice.act, msg) end
  return false, "stalled"
end

-- Death's Demise fracture hold (v4.7.449, user: "If we have death's demise, we should wait until
-- we cure all fractures before moving on"). The boon takes away the death cape's life-steal, so
-- health comes from elixirs -- and the fractures are what spoil them: crackedribs cuts what an
-- elixir heals, skullfractures lengthens the elixir balance (and gives the periodic nausea that
-- costs a ferrum every few seconds). A clear room is where they get cured: nothing else wants
-- the elixir there, so SSC applies health even at the bash set's parked 20.
--
-- They cure SLOWLY by design: APPLY HEALTH TO <spot> takes ONE stack off, and SSC applies health
-- for them only above 70% HP ("Will cure fractures above 70%"). Fractures are STACK afflictions,
-- so ataxia.afflictions holds a NUMBER (skullfractures = 7), which is also why S._blockingAffs
-- (009, counts `v == true`) never saw them. A bare `true` counts as one stack.
M.FRACTURE_AFFS = { "crackedribs", "skullfractures", "wristfractures", "torntendons" }

function M._fractureStacks()
  local a = ataxia and ataxia.afflictions
  local total, parts = 0, {}
  if type(a) ~= "table" then return 0, "" end
  for _, k in ipairs(M.FRACTURE_AFFS) do
    local v = a[k]
    local n = (v == true and 1) or (type(v) == "number" and v > 0 and v) or 0
    if n > 0 then
      total = total + n
      parts[#parts + 1] = k .. " " .. n
    end
  end
  return total, table.concat(parts, ", ")
end

-- TRUE while the sweep should wait for the fractures. A hold must always end, so it STALLS OUT:
-- FRACTURE_STALL seconds with no stack cured (below 70% HP, out of elixir, the apply refused)
-- releases it for this room. Any cure restarts the clock. The release is kept for the room
-- (`released`) so the next tick does not take the hold straight back.
function M._fractureHold()
  if not mnemDeathsDemise then return false end
  local total = M._fractureStacks()
  local w = M.explore._fracWait
  if total <= 0 then
    M.explore._fracWait = nil
    return false
  end
  local now = (getEpoch and getEpoch()) or os.time()
  local room = MAP and MAP.current
  if not w or w.room ~= room then
    w = { room = room, total = total, at = now }
    M.explore._fracWait = w
  end
  if w.released then return false end
  if total < w.total then
    w.total, w.at = total, now
  elseif total > w.total then
    w.total = total -- a new stack is not progress; the clock keeps running
  end
  if now - w.at >= FRACTURE_STALL then
    w.released = true
    return false, "stalled"
  end
  return true
end

-- THE BLEED, ASKED WITHOUT WAITING (review 2026-12-11). Pure: no watch, no echo. Returns the bleed,
-- whether it is at the bar or over (M._bleedBars), and whether this wait's stall release is spent.
-- For text and for any caller that only describes; a decision to move on or go back in asks
-- M._bleedHold below. An ESCAPE never asks either (009 S._fitToEscape): it never waits on a bleed.
function M._bleeding()
  local v = ataxia and ataxia.vitals
  local bleed = tonumber(v and v.bleed) or 0
  local w = ataxiaTemp and ataxiaTemp.mnemBleedWait
  return bleed, bleed >= M._bleedBars(), (w and w.released) and true or false
end

-- The bleed wait starts again (review 2026-12-11): a fight in the room, a new ripple, a run start or
-- end, a death, the explorer stopped, a reload. An old watch must not release a new bleed at once.
function M._bleedWaitReset()
  if not ataxiaTemp then return end
  ataxiaTemp.mnemBleedWait = nil
  ataxiaTemp.mnemManaWait = nil -- the Haemophiliac hold's mana wait (M._manaHoldWaits) starts again at the same points
  ataxiaTemp.mnemBleedSaid = nil -- the sweep's "BLEED" echo, once per wait
end

-- One bleed gate for every wade: the sweep, brazier and swarm all wait on SSC. Death's Demise
-- disables the death cape, so waiting with that boon cannot cost its stack. Like the fracture
-- hold, release a stalled wait once and keep it released until the bleed is below the bar.
-- A rise followed by a fall is not progress unless it beats the lowest reading of this wait.
-- Returns hold, bleed, why; the watch is session-only, never saved with ataxia.mnemosyne.
-- The game's clot line is not known yet: it is asked here (M._bleedAskLine: CURING STATUS, its answer gagged). Until it comes the bar is BLEED_START, so we never move with more bleeding than the line allows.
-- STATEFUL: only a decision to MOVE ON or GO BACK IN, in a quiet room, calls it. `say` is the
-- caller's echo for the stall line (default M._holdEcho: the sweep's or the brazier's).
function M._bleedHold(say)
  local bleed, over = M._bleeding()
  ataxiaTemp = ataxiaTemp or {}
  if over then M._bleedAskLine() end
  if not over then
    ataxiaTemp.mnemBleedWait = nil
    return false, bleed, "clotted"
  end
  local now = getEpoch()
  local w = ataxiaTemp.mnemBleedWait
  if not w then
    w = { best = bleed, at = now }
    ataxiaTemp.mnemBleedWait = w
  end
  if w.released then return false, bleed, "stalled" end
  if bleed < w.best then w.best, w.at = bleed, now end
  if now - w.at >= BLEED_STALL then
    w.released = true
    local sayFn = say or M._holdEcho
    sayFn("<goldenrod>BLEED STALLED<reset> -- no lower bleeding in " .. BLEED_STALL
      .. "s (bleeding " .. bleed .. "); releasing the bleed hold (SSC may be out of mana or not clotting).")
    return false, bleed, "stalled"
  end
  return true, bleed, "clotting"
end

function M._haemoHold()
  if not mnemHaemophiliac then return false end
  if M._bleedHold() or M._hpHoldWaits(HAEMO_MOVE_HP, true) then
    if ataxiaTemp then ataxiaTemp.mnemManaWait = nil end -- the mana clock starts when these waits are over
    return true
  end -- the estimate while health is hidden, with its bound
  if M._manaHoldWaits(HAEMO_MOVE_MANA) then return true, "mana" end
  return false
end

local function manaPct()
  local mp, max = tonumber(ataxia.vitals and ataxia.vitals.mp), tonumber(ataxia.vitals and ataxia.vitals.maxmp)
  if not (mp and max and max > 0) then return nil end
  return math.floor(mp * 100 / max)
end
-- TRUE while mana is under `bar` and still rises. One wait for each room; a fight here starts it again (M._fightResetsWaits).
function M._manaHoldWaits(bar)
  local mp = manaPct()
  ataxiaTemp = ataxiaTemp or {}
  if not mp or mp >= bar then ataxiaTemp.mnemManaWait = nil; return false end
  local now, room, w = (getEpoch and getEpoch()) or os.time(), MAP and MAP.current, ataxiaTemp.mnemManaWait
  if not w or w.room ~= room then
    w = { room = room, since = now, at = now, best = mp }
    ataxiaTemp.mnemManaWait = w
  end
  if w.released then return false, "stalled" end
  if mp > w.best then w.best, w.at = mp, now end
  if now - w.at < MANA_STALL and now - w.since < MANA_HOLD_MAX then return true end
  w.released = true
  M._holdEcho("<goldenrod>Mana<reset> -- waited " .. math.floor(now - w.since) .. "s (" .. mp .. "% of " .. bar .. "%); " .. M._holdVoice().goes .. ".")
  return false, "stalled"
end

-- THE HOT SPRINGS HEAL BEFORE THE SWEEP WALKS ON (2026-11-29; user: "we should be using this in all
-- situations that we can"). The room is clear and the basher idle, so our equilibrium is free: a Magi
-- with the boon casts bloodboil here when ataxiaBasher_magiHotSpringsHeal (basher/001) says the heal is
-- worth a cast, and the sweep waits for that cast's equilibrium before it steps (a step waits for
-- equilibrium anyway; waiting here keeps MOVE_TIMEOUT from timing a step that sits behind the cast).
-- AT MOST ONE CAST PER CLEAR OF A ROOM (M.explore._boil; a fight here resets it), so a heal that never
-- lifts health (no boon effect, a pattern that never matches) cannot hold the sweep. Off balance or
-- equilibrium with the heal due, it waits for them up to BOIL_WAIT from its first look here. TRUE while
-- it holds the tick. No boon, another class, or the heal not due: false at once, and nothing changes.
-- `site` names the caller for the cast's decision record (default: the sweep's step; M._engageHold passes
-- the brazier pull's). Second return while it holds: what it waits for, for the brazier's refusal.
local BOIL_WAIT = 6 -- seconds: our bloodboil is about 3.4 s of equilibrium, with room for lag
function M._hotSpringsBeforeStep(site)
  if not (magiHotSprings and ataxiaBasher_magiHotSpringsCast and ataxiaBasher_magiHotSpringsHeal) then return false end
  local room = MAP and MAP.current
  local nowT = (getEpoch and getEpoch()) or os.time()
  local w = M.explore._boil
  if not w or w.room ~= room then
    w = { room = room, first = nowT }
    M.explore._boil = w
  end
  if w.at then
    -- Cast here: wait until gmcp shows the cast's equilibrium spent and back, at most BOIL_WAIT.
    local gv = gmcp and gmcp.Char and gmcp.Char.Vitals
    local busy = (ataxiaBasher_magiBloodboilPending and ataxiaBasher_magiBloodboilPending(w.at))
      or (type(gv) == "table" and tostring(gv.eq) ~= "1")
    if busy and (nowT - w.at) < BOIL_WAIT then
      M._scheduleTick(0.5)
      return true, "the bloodboil's equilibrium comes back first"
    end
    return false
  end
  local okB, cast, why = pcall(ataxiaBasher_magiHotSpringsCast, site or "in a cleared room before the sweep walks on")
  if okB and cast then
    w.at = nowT
    M._holdEcho("<cyan>bloodboil<reset> -- the Hot Springs heal before " .. M._holdVoice().before .. " (" .. tostring(why) .. ").")
    M._scheduleTick(0.5)
    return true, "bloodboil cast (" .. tostring(why) .. ")"
  end
  local due = ataxiaBasher_magiHotSpringsHeal()
  if okB and due and (why == "off equilibrium" or why == "off balance") and (nowT - w.first) < BOIL_WAIT then
    M._scheduleTick(0.5)
    return true, "the heal is due; bloodboil waits, " .. tostring(why)
  end
  if ataxia_decision and due then
    local voice = M._holdVoice()
    ataxia_decision(voice.tag, "hold", "no bloodboil before " .. voice.step .. ": " .. tostring(okB and why or cast))
  end
  return false
end

-- Health as the 90% holds say it: the estimate while it is hidden (basher/018), else the prompt's.
local function holdHp()
  return ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) or 0
end

-- A FIGHT IN THIS ROOM STARTS THE CLEAR-ROOM WAITS AGAIN: the fracture wait and its stall clock, the
-- hidden-health wait of the 90% holds (M._hpHoldWaits) and the Hot Springs cast of this room (one per
-- clear). The tick calls it in a room with denizens; with the explorer off, the "targets updated"
-- handler does (M.onBrazierTargets).
function M._fightResetsWaits()
  M.explore._fracWait = nil
  if ataxiaTemp then ataxiaTemp.mnemHiddenWait = nil end
  M.explore._boil = nil
  if ataxiaBoonUse then ataxiaBoonUse.fightHere() end
  M._bleedWaitReset()
end

-- THE HOLDS BEFORE THE NEXT FIGHT (2026-12-04), in the tick's order: the Hot Springs heal, bleed, Haemophiliac,
-- Last Word, the spawn-on-kill affixes (017 M._spawnHold), Death's Demise. Each keeps the next fight from
-- starting on a draining pool, a pool a corpse bit into, or fractures that spoil the elixirs. ONE list
-- for the two things that start a fight from a clear room: the sweep's step (M._exploreTick) and, with
-- the explorer off, the brazier pull (M._brazierPick; a pull is an engagement). Returns the hold that
-- applies and its reason, or nil: "hotsprings", "boonuse", "bleed", "haemo", "lastword", "spawn" (third return: the affix)
-- or "fracture". The echoes and the re-check timers stay the tick's; the Death's Demise stall announces
-- itself here, once, as the hidden-health stall does (M._hpHoldWaits). `site`: the Hot Springs cast's.
function M._engageHold(site)
  -- FORGEWEAVER (2026-12-19): the armour changes to full plate from the claim until the change is over, before the step
  -- (D into the wade) and before a brazier pull. armour/002 ataxia.armour.forgeweaverHold lets go by itself after 60 s.
  if ataxia.armour and ataxia.armour.forgeweaverHold then
    local okF, fw, fwWhy = pcall(ataxia.armour.forgeweaverHold)
    if okF and fw then return "forgeweaver", tostring(fwWhy) end
  end
  local boil, boilWhy = M._hotSpringsBeforeStep(site)
  if boil then return "hotsprings", "the Hot Springs heal comes first: " .. tostring(boilWhy) end
  -- A held boon whose command heals or cures (024 U.beforeStep), with its own bound for each clear of a room.
  if ataxiaBoonUse then
    local okU, use, useWhy = pcall(ataxiaBoonUse.beforeStep, site)
    if okU and use then
      M._scheduleTick(0.5)
      return "boonuse", "a boon's own command comes first: " .. tostring(useWhy)
    end
  end
  local bleedHold, bleed = M._bleedHold()
  if bleedHold then
    return "bleed", "clot the bleed first (" .. M._bleedText(bleed) .. ")"
  end
  local haemo, need = M._haemoHold()
  if haemo and need == "mana" then
    return "haemo", "Haemophiliac: mana to " .. HAEMO_MOVE_MANA .. "% first, clotting spends it (mana " .. manaPct() .. "%)"
  end
  if haemo then
    return "haemo", "Haemophiliac: heal to " .. M._hpHoldBar() .. "% first (health " .. holdHp() .. "%)"
  end
  if M._lastWordHold() then
    return "lastword", "Last Word: denizens explode on death; heal to " .. M._hpHoldBar()
      .. "% first (health " .. holdHp() .. "%)"
  end
  local spawnHold, spawnAffix, manaNow, manaBar = false, nil, nil, nil
  if M._spawnHold then spawnHold, spawnAffix, manaNow, manaBar = M._spawnHold() end
  if spawnHold and manaNow then
    return "spawn", tostring(spawnAffix) .. ": under half mana a corrupted priest kills at once; mana to " .. manaBar .. "% first (mana " .. manaNow .. "%)", spawnAffix
  end
  if spawnHold then
    return "spawn", tostring(spawnAffix) .. ": a kill can spawn an enemy; heal to " .. M._hpHoldBar()
      .. "% first (health " .. holdHp() .. "%)", spawnAffix
  end
  local fracHold, fracWhy = M._fractureHold()
  if fracHold then
    local _, list = M._fractureStacks()
    return "fracture", "Death's Demise: cure the fractures first (" .. list .. ")"
  end
  if fracWhy == "stalled" then
    local _, list = M._fractureStacks()
    M._holdEcho("<indian_red>Death's Demise<reset> -- no fracture cured in " .. FRACTURE_STALL
      .. "s; " .. M._holdVoice().goes .. " with " .. list .. " (SSC applies health only above 70% HP).")
  end
  return nil
end

-- A HOLD LOOKS AT EVERY PROMPT (2026-12-21, user: "the system waits for X but doesnt check for X that often"). The holds
-- for blood, health and mana looked again after 1.5 s; the vitals come every 0.35 s (median of that day's wade, OURS). So the
-- hold is noted, and the first vitals that meet its bar bring the tick forward. The 1.5 s stays as the backstop: it runs the
-- stall clocks, which release a wait that does not progress.
function M._holdWait(hold)
  M._scheduleTick(1.5)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemHoldOn = hold -- session state; any other scheduled tick clears it
  if M._waitSip then M._waitSip() end -- the sip in the wait (030)
  if M._askVitals then M._askVitals() end -- a quiet room sends no vitals: ask (030)
  if ataxiaBasher_bloodshieldQuiet then pcall(ataxiaBasher_bloodshieldQuiet, "in the wait " .. tostring(hold), "explore") end
end

-- Is what this hold waits for here? READS ONLY (no stall clock moves, nothing is sent); the tick decides.
function M._holdMet(hold)
  local _, bleeding = M._bleeding()
  if (hold == "bleed" or hold == "haemo") and bleeding then return false end
  if hold == "bleed" then return true end
  if hold ~= "haemo" and hold ~= "lastword" and hold ~= "spawn" then return false end
  if holdHp() < M._hpHoldBar() then return false end
  if hold == "spawn" and M.priest and M.priest.waits and M.priest.waits(true) then return false end
  return hold ~= "haemo" or (manaPct() or 100) >= HAEMO_MOVE_MANA
end

function M._holdOnVitals()
  local hold = ataxiaTemp and ataxiaTemp.mnemHoldOn
  if not hold or not M.explore.on or not M._holdMet(hold) then return end
  -- Under dementia the first Room.Info after a move counts as its landing: no step while the one of our ql (030) can be on its way.
  if M._lookOnItsWay and M._lookOnItsWay() then return end
  M._scheduleTick(0.05) -- clears the note: once for each wait
end

-- The glance's wait for balance and equilibrium (the reasons stand at its first caller, in the tick below). True: not yet, a tick
-- is scheduled.
function M._glanceDefers(dir, what, longest)
  what = what or "glance"
  local up, down = M._balEqUp()
  ataxiaTemp = ataxiaTemp or {}
  local gd = ataxiaTemp.mnemGlanceDefer
  if not up then
    local nowG = nowE()
    if not (gd and gd.room == MAP.current and gd.dir == dir and gd.what == what and nowG - (tonumber(gd.last) or 0) <= 1) then
      gd = { room = MAP.current, dir = dir, what = what, at = nowG }
      ataxiaTemp.mnemGlanceDefer = gd
      M._exploreEcho("<grey>" .. what .. " " .. tostring(dir) .. " waits for our " .. tostring(down) .. ".<reset>")
    end
    gd.last = nowG
    if nowG - gd.at < (longest or GLANCE_DEFER_MAX) then
      M._scheduleTick(GLANCE_DEFER_POLL)
      return true
    end
  end
  ataxiaTemp.mnemGlanceDefer = nil
  return false
end

-- THE BLOODSHIELD AFTER A GLANCE (v4.7.831). The glance takes 0.42 s of equilibrium (OURS) and the step went 0.1 s after its answer, so the raise in
-- M._exploreMove was refused at each glanced door: 29 of 30 raises were on the step down, which no glance precedes (OURS, 2026-12-22 and 23), and the
-- third death of 12-23 had none. So the step waits for the equilibrium, SHIELD_DEFER_MAX s at most. Not both in the free queue: the game runs every
-- entry that waits at once, and the step would be refused (kb/raw/logs/ours/2026-12-17_195720_Veera.log:6734-6738). True: not yet, a tick is scheduled.
local SHIELD_DEFER_MAX = 1
function M._shieldDefers(dir)
  if not (ataxiaBasher_bloodshieldQuiet and M._newDoor(dir, true)) then return false end
  local ok, may = pcall(ataxiaBasher_bloodshieldQuiet, "before the step", "explore", true)
  return ok and may == true and M._glanceDefers(dir, "bloodshield", SHIELD_DEFER_MAX)
end

-- THE SETTLE WHEN THE LIST IS ALREADY HERE (2026-12-21). TICK_DELAY (0.5 s) was there for the new room's Char.Items to
-- land. On a move the game sends that List BEFORE the Room.Info (OURS, the wade 2026-12-21_094634: 822 of 823 room
-- changes, 2 to 3 ms before), and the Room.Info claims it (update_stuff/003 ataxia_roomListClaim). So after an ordinary
-- step of the sweep, with that List claimed for this room, the first look is FAST_TICK: an empty arrival went on
-- after 0.52 to 0.67 s (the middle of 493 and 309 such arrivals in the two parts of that wade, OURS). Any Items.Add
-- while we settle re-arms the tick ("targets updated" below), so a denizen that comes in before the tick is seen.
-- THE COST, said: a denizen that walks in 0.15 to 0.5 s after an empty arrival is no longer waited for. In that wade
-- 2 of 910 empty arrivals had a NEW one so (a dream horror at 0.28 s, a sleek dirangi at 0.48 s; a pit demon at 0.15 s
-- is a race); 5 more were followers of the room before (a sentry, 4 manifested nightmares), and a follower comes after us into the next room.
-- Not the swarm's moves (a pull, the funnel, a re-entry, an escape): their clocks count from this tick, and their
-- windows were measured with TICK_DELAY in them. Not under dementia (room numbers invented): TICK_DELAY as before.
function M._listFreshHere()
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  local T = ataxiaTemp
  if type(T) ~= "table" then return false end
  if MAP and MAP.drActive and MAP.drActive() then return false end
  local cur = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  return cur ~= nil and T.denizensRoom == cur and T.denizensRoomClaimed == cur
end
function M._arrivalSettle()
  if M._listFreshHere() then return FAST_TICK end
  return TICK_DELAY
end
-- A LOOK IS NOT AN ARRIVAL (v4.7.831). After a kill the basher's QL (our queued swing found nobody) answers with a List and a Room.Info of the
-- room we stand in. It opened a new settle window: the glance of the next door went 0.51 s after that answer (the middle of 78 such looks in the
-- Serpent wade of 2026-12-23, 129 in a Runewarden's, OURS). The List of the look is this room's and just came, so the next decision is FAST_TICK.
-- Only for the sweep: not while a step or the settle of an arrival runs, not under dementia, not while the swarm acts (its clocks count from its tick).
function M._lookHere()
  local T, e = ataxiaTemp, M.explore
  if type(T) ~= "table" or e.moving or e.settling or e.tacticalMove then return false end
  if MAP and MAP.drActive and MAP.drActive() then return false end
  if M.swarm and M.swarm.state ~= nil and M.swarm.state ~= "idle" then return false end
  local cur = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  if cur == nil or T.mnemHereNum ~= cur or T.denizensRoom ~= cur then return false end
  local age = nowE() - (tonumber(T.denizensRoomAt) or 0)
  return age >= 0 and age <= 0.25
end

-- THE GLANCE GOES WHEN BALANCE COMES BACK (2026-12-21). M._glanceDefers looked every GLANCE_DEFER_POLL (0.25 s), so
-- the glance went on average about half of that after the balance line. Balance and equilibrium come back in a
-- prompt, and its gmcp.Char.Vitals says so: then the tick runs at once (0.05 s). The poll stays as the backstop.
function M._glanceDeferOnVitals()
  local gd = ataxiaTemp and ataxiaTemp.mnemGlanceDefer
  if type(gd) ~= "table" or gd.kicked or not M.explore.on or M.explore.moving then return end
  if gd.room ~= (MAP and MAP.current) then return end
  if not M._balEqUp() then return end
  gd.kicked = true
  M._scheduleTick(0.05)
end

-- What goes before a step of the sweep and of the patrol, each a tick of its own. True: this tick is used.
function M._lookFirst(dir)
  -- LOOK FIRST (v4.7.318). A door we have never walked (after a death: any door, M._walkedLook) gets one glance; the tick re-runs when
  -- the exits line lands or GLANCE_TIMEOUT expires, and by then _glanceWanted is false for
  -- this door, so the second pass moves. A pending glance holds the step.
  local g = M.explore.glance
  if g and not g.done and g.room ~= MAP.current then
    -- A GLANCE FOR A ROOM WE HAVE LEFT IS DROPPED, NOT WAITED FOR (v4.7.319, deep review,
    -- reproduced). v4.7.318 stopped the resolve re-ticking after a room change so it could
    -- not kill the arrival settle -- correct -- but the settle tick then hit THIS gate, saw a
    -- pending glance, and returned with nothing scheduled; the timeout resolved without a
    -- re-tick; only the 30s watchdog was left. The glance is about the old room's neighbour
    -- and its plan is keyed to the old room, so nothing is lost by discarding it here.
    if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
    M.explore.glance = nil
    g = nil
  end
  if g and not g.done then
    -- A WEDGED GLANCE MUST NOT HOLD THE SWEEP FOREVER (deep review, v4.7.318). The timeout
    -- timer is the normal release; if it was lost (killed, never armed, a mock without timers)
    -- this gate would return on every tick -- including the watchdog's -- with nothing left to
    -- clear it. Three times GLANCE_TIMEOUT is far beyond any real glance. (This gate only
    -- runs when a tick runs, so in a quiet room the real bound is the 30s watchdog.)
    local age = ((getEpoch and getEpoch()) or 0) - (tonumber(g.at) or 0)
    if age > GLANCE_TIMEOUT * 3 then
      M._glanceResolve("stale glance forced")
    else
      return true
    end
  end
  if M._glanceWanted(dir) then
    -- THE GLANCE WAITS FOR BALANCE AND EQUILIBRIUM (2026-12-14, see GLANCE_DEFER_MAX). Sent off them it
    -- brought no exits line and the sweep waited out GLANCE_TIMEOUT; the step waits for both anyway. Every
    -- glance still goes (lava, greater elementals): only later, at most GLANCE_DEFER_MAX s.
    -- The wait is one unbroken run of ticks for this room and door: a tick that did not come here within
    -- 1 s (a fight, a hold, a swarm turn) starts it again (review of b9116afe), and every step, arrival and
    -- ripple clears it. Session state: ataxiaTemp.mnemGlanceDefer.
    if M._glanceDefers(dir) then return true end
    local nd = MAP.normDir(dir)
    if walkedTo(MAP.current, nd) and ataxiaTemp.mnemLookAgainSaid ~= ataxiaTemp.mnemDiedAt then
      ataxiaTemp.mnemLookAgainSaid = ataxiaTemp.mnemDiedAt
      M._exploreEcho("<cyan>you died in this ripple<reset>: the sweep now looks through the doors that it walked before, too.")
      if ataxia_decision then ataxia_decision("explore", "look", "we died in this ripple: from now on also through the doors that we walked before") end
    end
    M._glanceStart(dir, nd == "down" and lookedDown or nil)
    return true
  end
  return false
end

-- A crowd behind this door (the glance): Seasone and Matic are drawn HERE, not under their attacks (basher/010, 3 s at most for each).
function M._cardFirst(dir)
  if not ataxiaBasher_ldeckBeforeDoor then return false end
  local ok, wait = pcall(ataxiaBasher_ldeckBeforeDoor, M.denizensAhead(dir))
  if not (ok and wait) then return false end
  M._scheduleTick(0.3)
  return true
end

-- This step goes into a room that waits, for no other is free: the line that says so.
function M._sayHeldStep(dir)
  local rec = heldBy(MAP.current, dir)
  if rec and rec.deadly then
    M._exploreEcho("<indian_red>a deadly room<reset> (" .. rec.deadly .. "% of your health in 10 s), and no other room is free -- going " .. tostring(dir) .. ".")
  elseif rec then
    M._exploreEcho("<yellow>only doors with greater elementals or a crowd behind them are left<reset> -- going " .. tostring(dir)
      .. ".")
  else
    M._exploreEcho("<yellow>only rooms that panicked us twice, or rooms of our death, are left<reset> -- going " .. tostring(dir) .. ".")
  end
end

-- After a death of ours (M._looksAgain) a step over walked ground goes as a step of the sweep does: the look, the bloodshield, the card, and the line at a room
-- that waits. For the patrol and the walks to a lava door. True: this tick is used.
function M._walkPrepared(dir)
  if not M._looksAgain() then return false end
  if M._lookFirst(dir) or M._shieldDefers(dir) or M._cardFirst(dir) then return true end
  if M._lookHeld(MAP.current, dir) then M._sayHeldStep(dir) end
  return false
end

function M._exploreTick()
  if not M.explore.on then return end
  if not inMnem() then return M._exploreStop("left Mnemosyne") end
  if ataxiaTemp then ataxiaTemp.mnemHoldOn = nil end -- this tick decides again
  -- A step that waits for equilibrium gives way to a denizen (2026-12-07): the swarm must decide.
  if M.explore.moving and M.explore.queueWaitAt and M._roomHasDenizens and M._roomHasDenizens() then
    M._endQueueWait("a denizen is here")
  end
  M._stunTakeBack() -- v4.7.857
  if M.explore.moving then return end -- awaiting arrival
  -- A tick ran in a decidable state, so the post-arrival settle window is over: the
  -- room's denizens have had the full TICK_DELAY of quiet to load (each load re-armed
  -- the tick while `settling`). From here, denizen changes (kills) may react fast.
  M.explore.settling = false
  -- Swarm tactics (009) get first look at every decidable tick: assess a crowded
  -- room, hold navigation while pulling/funneling, drive re-entry. Consumed tick =
  -- the sweep must neither announce nor navigate. Loads after us, hence the guard.
  if M.swarm and M.swarm.onTick then
    local ok, consumed = pcall(M.swarm.onTick)
    if ok and consumed then
      -- A swarm state that is deciding every tick IS progress (v4.7.389): a ground recovery
      -- re-checks every 2s and quicklooks every 5s, so the "no progress for 30s" nudge firing
      -- over it was noise. It still fires if the swarm stops ticking.
      if M.swarm.state ~= "idle" and not M._navRefusal() then M._armWatchdog() end
      return
    end
  end
  -- NAVIGATION SUSPENDED -- and this gate sits BELOW the swarm delegation deliberately (v4.7.263).
  --
  -- It used to be the third line of this function, above the delegation, and that was the bug:
  -- every swarm state machine self-ticks through M._scheduleTick, so pausing the sweep also
  -- froze the recovery loop, the funnel and the re-entry. At the boon screen the escape ladder
  -- would fire ONCE (S.onVitals is independent) and then disable itself -- S.onVitals returns
  -- early while state == "recovering", and only the tick can leave that state. Nothing landed,
  -- nothing re-sent an eaten `fly`, nothing enforced RECOVER_MAX, until GO unwedged it. Which
  -- needs the user at the keyboard, i.e. exactly the case a pause is supposed to survive.
  --
  -- Below the delegation: the swarm finishes what is in flight, the sweep starts nothing new.
  if M._navRefusal() then return end
  if M._roomHasDenizens() then
    -- basher is clearing this room; wait. Finding denizens is progress, so reset the
    -- boss-hunt counter. Announce once per room, not every tick.
    M.explore.patrolLoops = 0
    if M.explore.hunting then M._lavaLookFought() end
    M._fightResetsWaits() -- a fight restarts the fracture, hidden-health and Hot Springs waits
    if M.explore.fightingRoom ~= MAP.current then
      M.explore.fightingRoom = MAP.current
      M.explore.fightingAt = (getEpoch and getEpoch()) or os.time() -- the Bravado clock (swarm/009 S._hitRunApplies)
      M._exploreEcho("clearing this room (" .. denizenCount() .. " denizen(s)) -- basher on it.")
    end
    M._learnBrazierKey()
    return
  end
  M.explore.fightingRoom = nil

  -- THE HOLDS BEFORE THE NEXT FIGHT come from one list (M._engageHold), which the brazier pull also
  -- asks with the explorer off. Here each hold keeps its echo (once per wait) and its re-check timer.
  local hold, holdWhy, spawnAffix = M._engageHold()

  -- The Hot Springs heal before anything else in a cleared room (M._hotSpringsBeforeStep): the holds
  -- below wait for health too, and the step needs the equilibrium the cast takes. It schedules its own
  -- re-check.
  if hold == "hotsprings" or hold == "boonuse" then return end

  -- Forgeweaver: no step until the plate is on. Echo once for each hold; the release schedules a tick itself.
  if hold == "forgeweaver" then
    if not ataxiaTemp.mnemForgeWait then -- session state, not the saved M.explore
      ataxiaTemp.mnemForgeWait = true
      M._exploreEcho("<goldenrod>Forgeweaver<reset> -- " .. tostring(holdWhy) .. "; no step until it is done.")
    end
    M._scheduleTick(1)
    return
  end
  ataxiaTemp.mnemForgeWait = nil

  -- Every wade, even without Haemophiliac. The shared watch also bounds swarm recovery.
  -- Its echo-once flag is session state (ataxiaTemp): M.explore is saved with ataxia.mnemosyne.
  if hold == "bleed" then
    ataxiaTemp = ataxiaTemp or {}
    if not ataxiaTemp.mnemBleedSaid then
      ataxiaTemp.mnemBleedSaid = true
      M._exploreEcho("<goldenrod>BLEED<reset> -- " .. holdWhy .. ".")
    end
    M._holdWait(hold)
    return
  end
  if ataxiaTemp then ataxiaTemp.mnemBleedSaid = nil end

  -- Haemophiliac affix pacing (user-directed: "wade significantly slower"): the room
  -- is clear but the kill's bleed is still draining -- thousands of HP per kill.
  -- Charging into the next room mid-bleed stacks the next fight onto a draining
  -- pool, so hold navigation until HP recovers, re-checking on a short timer.
  if hold == "haemo" then
    local part = tostring(holdWhy):find("mana to", 1, true) and "mana" or "health" -- each half says itself once
    if M.explore._haemoWait ~= part then
      M.explore._haemoWait = part
      -- holdWhy opens with "Haemophiliac: " (the brazier's reason line needs the name); the tag has it here.
      M._exploreEcho("<goldenrod>Haemophiliac<reset> -- " .. tostring(holdWhy):gsub("^Haemophiliac: ", "") .. ".")
    end
    M._holdWait(hold)
    return
  end
  M.explore._haemoWait = nil

  -- Last Word affix pacing (user-directed, 2026-08-02): "Denizens explode on death!" -- the
  -- damage lands exactly as the room goes quiet, which is exactly when we would otherwise
  -- walk. Hold until 90% HP so the next room's fight does not open on a bitten-into pool.
  -- Checked AFTER the haemophiliac hold purely so its echo wins when both affixes are up;
  -- either one holding is sufficient, and both look again at each vitals event (M._holdWait).
  if hold == "lastword" then
    if not M.explore._lastWordWait then
      M.explore._lastWordWait = true
      M._exploreEcho("<indian_red>Last Word<reset> -- denizens explode on death; healing to " .. M._hpHoldBar() .. "% before moving on"
        .. " (at " .. holdHp() .. "%).")
    end
    M._holdWait(hold)
    return
  end
  M.explore._lastWordWait = nil

  -- Spawn-on-kill affixes (registry 017, v4.7.511): Deathmarked, Deathbound, Dreambound,
  -- Dreamcursed, Heretical, Suffering of Abbadon. A kill can bring an elite assassin, a
  -- nightmare spirit or a priest into this room, so the room going quiet is the wrong moment to
  -- walk at half health. Same 90% and 1.5s re-check as the Last Word hold.
  if hold == "spawn" then
    if not M.explore._spawnWait then
      M.explore._spawnWait = true
      M._exploreEcho("<indian_red>" .. tostring(spawnAffix) .. "<reset> -- a kill can spawn an enemy; healing to " .. M._hpHoldBar() .. "% before moving on"
        .. " (at " .. holdHp() .. "%).")
    end
    M._holdWait(hold)
    return
  end
  M.explore._spawnWait = nil

  -- Death's Demise (v4.7.449): cure every fracture before the next fight. Same shape and 1.5s
  -- re-check as the two affix holds above; it stalls out on its own (see M._fractureHold), and
  -- M._engageHold announces the stall.
  if hold == "fracture" then
    local w = M.explore._fracWait
    if w and not w.announced then
      w.announced = true
      local _, list = M._fractureStacks()
      M._exploreEcho("<indian_red>Death's Demise<reset> -- curing fractures before moving on (" .. list .. ").")
    end
    M._scheduleTick(1.5)
    return
  end

  -- Convocation: after every hold (a hold means "do not start a fight"), before choosing an exit.
  -- Plain send: the basher is idle in an empty room, so no addclearfull wipes it (M.tryBrazier).
  if M.tryBrazier("explore") then
    M._scheduleTick(2)
    return
  end

  -- NO STEP WHILE A SLAIN LINE IS BEING JUDGED (009 S.deathHold, 1.5 s with Wrath and Righteousness; review 3 of v4.7.801): it can be a
  -- death, and then we stand in the holding room. The step down took us out of it, and the basher went off in the grid.
  local dh = ataxiaTemp and ataxiaTemp.rfDeathHold
  if dh and nowE() - (tonumber(dh.at) or 0) <= 3 then M._scheduleTick(0.5) return end

  -- NO STEP, GLANCE OR PATROL WHILE THE STUN STANDS (v4.7.857, M._stunStands): it cannot run before the end anyway, and who comes in until then
  -- decides. Below the swarm, so its moves and the escapes do not ask. In lava the way out is not held.
  if M._stunStands() and not M.roomLava() then
    if not ataxiaTemp.mnemStunSaid then
      ataxiaTemp.mnemStunSaid = true
      if ataxia_decision then ataxia_decision("explore", "hold", "stunned: no step before the end of the stun") end
    end
    M._scheduleTick(STUN_POLL)
    return
  end
  if ataxiaTemp then ataxiaTemp.mnemStunSaid = nil end

  if M._wayDownWaits() then return end
  local dir, why = M._nextExploreStep()
  -- THE LAVA CROSSING (2026-12-14): no lava-free step reaches new ground. Is an unswept room behind ONE known
  -- lava room? Then walk to its door, wait for the gate, and take the one step (M._lavaCrossTick). Above the
  -- sweep-end pause: a crossing that waits or goes is the sweep's own walk, and a refused one falls through.
  if not dir and M._lavaCrossTick(false) then return end
  -- THE SWEEP-END PAUSE (v4.7.665): everything above ran as in a sweep -- the swarm, hit and run, the Bravado
  -- clock, the holds and the brazier -- because a sweep-end pause is not a navigation refusal. Only the
  -- sweep's own walk waits here: new ground ends the pause at once, and every SWEPT_REPATROL seconds the
  -- grid is patrolled once more (bounded); after the last one the pause holds until GO, the boon screen,
  -- a new ripple or `mnem explore on`.
  local sp = M.explore.sweptPause
  if sp then
    local tNow = (getEpoch and getEpoch()) or os.time()
    local tries = tonumber(M.explore._sweptTries) or 0
    if dir then
      M._sweptPauseEnd("new ground (" .. tostring(dir) .. ")")
    elseif tries >= SWEPT_REPATROL_MAX then
      if M._explWatchT then pcall(killTimer, M._explWatchT); M._explWatchT = nil end -- held: no QL every 30 s
      if not sp.held then
        sp.held = true
        M._exploreEcho("<cyan>paused<reset> -- " .. SWEPT_REPATROL_MAX .. " more patrols found nothing; waiting for GO or"
          .. " the boon screen (<a_darkmagenta>mnem explore on<reset> to patrol again).")
        -- The brazier still refuses the hard kinds here: name them, and how the player can call one (2026-12-14,
        -- M._brazierHardNote). From the list: mnemBrazierKey is nil or a milder kind when a hard one is what is left.
        local h = mnemConvocation == true and hardKinds()
        if h then
          local ks = {}
          for k in pairs(h.keys) do ks[#ks + 1] = k end
          table.sort(ks)
          M._exploreEcho("<cyan>Convocation<reset> -- not summoned, they hit us hard in this ripple: " .. table.concat(ks, ", ")
            .. ". If one of them is what is left, it is yours to call by hand with TOUCH BRAZIER and its name.")
        end
      end
      return
    elseif tNow - (tonumber(sp.at) or 0) >= SWEPT_REPATROL then
      M.explore._sweptTries = tries + 1
      M._sweptPauseEnd("patrol " .. (tries + 1) .. "/" .. SWEPT_REPATROL_MAX .. " after " .. SWEPT_REPATROL .. " s")
      -- ONE more loop of the grid: already hunting, at the cap, so the next refill is the last loop
      -- (a fight on the way resets the count, as in any patrol).
      M.explore.hunting = true
      M.explore.secondLoop = true
      M.explore.patrolLoops = MAX_PATROL_LOOPS
      M.explore.patrolQueue = nil
      M._lavaLookRound()
      M.explore._retriedFailed = nil
      M.explore._noExitLooks = nil
      M.explore._noExitHolds = nil
      -- THE HOLDS ARE ASKED AGAIN, WITH FRESH CLOCKS (review 2 of v4.7.665). The holds above ran on every tick of
      -- the pause, so their 20 s stall clocks (bleed, hidden health, fracture) could run out while we stood
      -- still and release a hold the moment the patrol wanted to walk. The maintainer's rule (2026-12-11, and 2026-12-15: "move on below
      -- 100 bleeding"): no step while we bleed at the bar or over. A fresh tick starts each wait anew; the step waits until it releases by its own rules.
      M._fightResetsWaits()
      return M._exploreTick()
    else
      M._scheduleTick(math.max(1, SWEPT_REPATROL - (tNow - (tonumber(sp.at) or 0))))
      return
    end
  end
  if dir then -- still sweeping new ground
    M.explore.hunting = false
    M.explore.patrolLoops = 0
    M.explore.patrolQueue = nil
    if M._lookFirst(dir) then return end
    -- A DOOR THE GLANCE SHOWED AS LAVA GOES THROUGH THE CROSSING'S GATE (2026-12-14). v4.7.318 walked in at
    -- once, at any health ("LAVA -- entering and passing through"): 09:09:48 in the raw file, at 65%.
    do
      local plan = ataxiaTemp and ataxiaTemp.mnemLavaPlan
      local ndl = MAP.normDir and MAP.normDir(dir)
      if plan and ndl and plan.room == MAP.current and plan.dir == ndl then
        if not M._lavaCrossGlanced(plan) then M._scheduleTick(0.1) end -- refused: the door is lava now; decide again
        return
      end
    end
    if M._shieldDefers(dir) or M._cardFirst(dir) then return end -- above the lines below: they are said once
    if why then M._sayHeldStep(dir) end
    return M._exploreMove(dir)
  end

  -- Grid fully swept. Don't stop: on a boss ripple (every 5th) the boss spawns at
  -- the end in some already-cleared room, so PATROL the grid to find + clear it and
  -- stop on the boon screen. Give up only after MAX_PATROL_LOOPS fruitless loops
  -- (reset whenever we find something to fight, so a real boss keeps us going).
  if not M.explore.hunting then
    M.explore.hunting = true
    M.explore.secondLoop = nil
    M.explore.patrolLoops = 0
    M.explore.patrolQueue = nil
    M._lavaLookRound()
    M._exploreEcho("grid swept -- patrolling for a boss / straggler until the boon screen.")
  end
  if M._lavaBehindTick() then return end
  -- ONLY BETWEEN TWO LOOPS (2026-12-21). The loop of a re-patrol is the one past the cap, and asked at every step it ended that loop
  -- after ONE step (11:35:58 "sweeping again (patrol 1/4 ...)", one move, 11:35:59 "swept (no boss ...)"; none of the 29 re-patrols in
  -- our decision logs walked further).
  -- Not while the last look of the loop runs (`ended`): the pause cut off a watch that had just begun. `ended` is cleared by the
  -- patrol step after that look, so this cannot repeat.
  if (M.explore.patrolLoops or 0) > MAX_PATROL_LOOPS and #(M.explore.patrolQueue or {}) == 0 and not lavaLookState().ended then
    if M._lavaCrossPatrol() then return end -- 2026-12-14: rooms that only a lava crossing reaches, before the pause
    return M._exploreSweptPause("no boss / straggler found after " .. MAX_PATROL_LOOPS .. " patrol loops")
  end
  if M._lavaLookTick() then return end -- 2026-12-21: what we search for can stand in the lava; look there first
  local pdir, looking = M._lavaPatrolStep()
  if looking then return end
  if pdir then
    if M._walkPrepared(pdir) then return end
    M._exploreMove(pdir)
  else
    -- Before giving up: if we've blacklisted any exits this ripple, give them ONE second
    -- chance (a spurious move-timeout / lingering prone shouldn't permanently strand a real
    -- exit). Clear the failed set and re-decide once per ripple; if it's a genuine wall it
    -- just re-fails and we quit next time.
    local hasFailed = false
    for _ in pairs(M.explore.failed or {}) do hasFailed = true; break end
    if hasFailed and not M.explore._retriedFailed then
      M.explore._retriedFailed = true
      if (M.explore.patrolQueue or {}).stepped then M.explore.secondLoop = true end -- the retry walks the second loop, not a third
      M.explore.failed = {}
      wallState().noExit = {} -- one more try for the server's walls too; the wall count stays
      M._exploreEcho("<grey>clearing failed exits and retrying before giving up.")
      return M._exploreTick()
    end
    -- NO DATA IS NOT THE SAME ANSWER AS NO EXITS (v4.7.260).
    --
    -- "Nowhere left to patrol" is a claim about the RIPPLE. If the room we are standing in has
    -- no exits recorded at all, it is really a claim about our own ignorance -- and stopping
    -- turns a missing reading into a finished sweep. That is the reported bug: the description
    -- said "You see a single exit leading northeast", the map held nothing, and we announced
    -- the grid was swept and switched off.
    --
    -- Note what else was closed at that moment: the failed-exit rescue above is skipped
    -- (nothing was ever attempted, which is exactly the case most deserving a second look), and
    -- _exploreStop kills the stall watchdog whose nudge would have sent the very `ql` that
    -- refills the exits. So every recovery path shut off together.
    --
    -- A quicklook is free (no balance) and re-prints the exits line, which now feeds the map in
    -- every state. Bounded by _noExitLooks so a room that genuinely has none still terminates.
    local r = MAP.rooms and MAP.current and MAP.rooms[MAP.current]
    local bare = true
    if r then for _ in pairs(r.exits or {}) do bare = false; break end end

    -- THE GAME ALREADY ANSWERED: ZERO (v4.7.263). "There are no obvious exits." is a positive
    -- statement, not silence, so asking again cannot change it -- and this branch is where the
    -- boon-screen storm ended up looping. HOLD rather than stop: `_exploreStop` restores the
    -- basher and clears `explore.on`, and `exploreOnGo` only UN-PAUSES (it needs pausedAtBoon),
    -- so stopping in the holding room kills the sweep for the rest of the run.
    --
    -- Note "no OBVIOUS exits" is not "no exits": the holding room prints this line and still has
    -- the `down` the sweep descends by. That is precisely why the marker never touches
    -- room.exits and is never consulted by unexploredExits / _stepRefusal / the stop decision.
    if r and bare and r.exitsTextZero then
      local held = (tonumber(M.explore._noExitHolds) or 0) + 1
      M.explore._noExitHolds = held
      if held <= 40 then -- x3s = 2 minutes, comfortably past a wave countdown
        if held == 1 then
          M._exploreEcho("<grey>the game reports NO exits from this room<reset>"
            .. " -- waiting for one to open (holding room before the descent?).")
        end
        return M._scheduleTick(3)
      end
    end

    -- Budget RESET ON A GENUINE ARRIVAL rather than per ripple (v4.7.263): as a single counter
    -- spanning the whole level, three bare rooms anywhere exhausted it and every later one was
    -- blind. Not keyed by room either -- a dead-reckoned cell is re-entered many times, and a
    -- spent-and-never-reset key would make that cell permanently unlookable.
    if r and bare and (tonumber(M.explore._noExitLooks) or 0) < 3 then
      M.explore._noExitLooks = (tonumber(M.explore._noExitLooks) or 0) + 1
      M._exploreEcho("<indian_red>no exits recorded for this room<reset> -- <cyan>QL<reset>"
        .. " and re-deciding (" .. M.explore._noExitLooks .. "/3).")
      send("ql", false)
      return M._scheduleTick(1.5)
    end
    if M._lavaCrossPatrol() then return end -- 2026-12-14: as above, before "nowhere left to patrol"
    -- TWO LOOPS BEFORE THE FIRST PAUSE (2026-12-21). A loop by room number took about 50 steps; with the nearest room first it
    -- takes about 24, and the 30 s pause would come after half of the search. What we look for roams, so the first loop that
    -- walked is followed by one more: the same number of steps as before. A re-patrol stays one loop.
    -- A flag of its own, not `patrolLoops`: a fight on the way sets that count back to 0.
    local q = M.explore.patrolQueue
    if q and q.stepped and #q == 0 and not M.explore.secondLoop then
      q.stepped, M.explore.secondLoop = nil, true
      return M._exploreTick()
    end
    -- SAY WHY, DO NOT JUST SAY "SWEPT" (v4.7.260). The reported stop printed "grid swept --
    -- nowhere left to patrol" in a room with one unwalked exit; the truth was a single refusal,
    -- and nothing on screen carried it. A stop that hides its reason costs a `mnem explore why`
    -- and a round trip to find out -- print the refusals with the stop instead.
    local refusals = {}
    for num in pairs(MAP.rooms or {}) do
      for _, d in ipairs(MAP.unexploredExits(num) or {}) do
        local why = M._stepRefusal(num, d)
        if why then refusals[#refusals + 1] = tostring(num) .. " " .. d .. ": " .. why end
      end
    end
    if #refusals > 0 then
      table.sort(refusals)
      M._exploreEcho("<indian_red>every remaining exit was refused<reset> --")
      for i = 1, math.min(#refusals, 6) do cecho("\n    <DimGrey>" .. refusals[i]) end
      cecho("\n")
    end
    M._exploreSweptPause("nowhere left to patrol")
  end
end

-- ---------------------------------------------------------------------------
-- Start / stop
-- ---------------------------------------------------------------------------

-- WEAR ARMOUR before a sweep starts (v4.7.175, user-directed). Diving a ripple without
-- armour is a silent, entirely avoidable damage multiplier, and armour comes off for all
-- sorts of ordinary reasons (a morph, a swap, a death). Cheap insurance: WEAR costs no
-- balance, so this rides any round, and re-wearing what is already on is a harmless no-op
-- ("You are already wearing this item.").
--
-- Sent DIRECTLY rather than queued: the basher rebuilds its command every prompt with
-- `queue addclearfull`, which wipes queued lines -- the same reason the hyena/falcon
-- passive orders and the disarm recovery bypass the queue.
function M._wearArmour()
  send("wear armour", false)
end

-- FURY ON AT EVERY DESCENT (v4.7.285, user: "every time we enter the wade (go down into the main
-- rooms) we should ensure we do FURY ON").
--
-- Fury of Ages makes FURY worth holding almost permanently -- 45 minutes of every hour, +4
-- strength and 20% faster balance -- and the wade entry is the natural moment to assert it: the
-- boon screen is a gap in which it can lapse, exactly like the armour and the Bard's performance
-- that this sits beside.
--
-- ASKING COSTS NOTHING BECAUSE THE REFUSAL IS AN ANSWER. If fury is already up the game says
-- "You're already raged with fury!", which trigger 056 reads as confirmation -- so the redundant
-- send is not waste, it is a free state probe. That is why this does not gate on
-- `ataxiaTemp.infFuryOn`: our flag is the thing being verified, and gating on it would make the
-- check believe itself.
--
-- CLASS-KEYED to the two that actually have fury (Runewarden, Infernal), listed explicitly rather
-- than via ataxia_isClass("knight"), which is true for all three knights. Sent DIRECTLY, like the
-- armour: `queue addclearfull` would wipe it.
function M._furyCheck()
  if not infFuryOfAges then return end
  if not (ataxia_isClass and (ataxia_isClass("runewarden") or ataxia_isClass("infernal") or ataxia_isClass("paladin")
      or ataxia_isClass("unnamable"))) then
    return
  end
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaBasher_furyHeld and ataxiaBasher_furyHeld() then return end -- the game refused it: basher/002 "THE LIMIT"
  ataxiaTemp.infFurySentAt = getEpoch() -- ours if the game's raise line follows (basher/002 ataxiaBasher_furyConfirmed)
  send("fury on", false)
end

-- BARD: confirm the bash performance survived the ripple (user, 2026-08-03: "after selecting
-- the boons, we should send the command PERFORMANCE to ensure we have our stuff up").
--
-- The boon screen is a natural gap -- the wave ends, you pick, you wade -- and a performance
-- can lapse across it with nothing on screen to say so. Everything else that knows about the
-- performance is REACTIVE: the fade line (trigger 002), the "not in fact performing" error
-- (005), the "already performing" refusal (006). All of them need something to go wrong first.
-- PERFORMANCE is the one cheap way to ASK, and the natural moment to ask is the same
-- per-ripple entry that re-wears armour.
--
-- Trigger 001 parses the answer ("Your grand performance shall last another N minutes.") and
-- clears the probe stamp. If nothing clears it inside the window the honest reading is "we are
-- not performing" -- whatever the game actually said -- so recompose. That covers the reply
-- wording we have never captured without guessing at it.
--
-- Sent DIRECTLY, like the armour: `queue addclearfull` would wipe it.
function M._bardPerformanceCheck()
  if (gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class) ~= "Bard" then return end
  if not (ataxiaBasher and ataxiaBasher.enabled) then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.bardPerfProbe = true
  -- `PERFORMANCE SHOW`, not bare `PERFORMANCE` (v4.7.209). The bare form is NOT a command --
  -- the game answers it with its syntax help: PERFORMANCE SHOW / END / SUSPEND / RESUME.
  --
  -- This was worse than a no-op. Trigger 001 never saw an answer, so the probe ALWAYS timed
  -- out and ALWAYS recomposed -- on every ripple entry, whether or not a performance was up.
  -- A check added to "ensure our stuff is up" was instead forcing a redundant recompose at
  -- every boon screen, and generating the "You are already performing" refusals that trigger
  -- 006 then had to absorb.
  --
  -- Galling because this is the SECOND time in one day, and I wrote the rule down after the
  -- first: v4.7.203 fixed exactly this in `M._relatchBoons` (bare `BOONS`, when the valid
  -- forms are BOON CLAIMED / OPTIONS / CLAIM / CONTEMPLATE), and the lesson recorded in
  -- AGENTS.md was "unexplained syntax help in a combat log is one of OUR commands being
  -- rejected -- for any command the package sends only once, check the verb form against its
  -- siblings". Then I shipped a bare-verb command in the very next feature.
  send("performance show", false)
  tempTimer(2, function()
    if not ataxiaTemp.bardPerfProbe then return end -- trigger 001 answered: performance is up
    ataxiaTemp.bardPerfProbe = nil
    if ataxiaBasher_bardCompose then ataxiaBasher_bardCompose() end
  end)
end

-- RE-LATCH THE BOON FLAGS (v4.7.188). Every boon flag (mnemRageFuelled, mnemThunderclap,
-- bardWarmarch, ...) is set by one of exactly two signals: the `BOON CLAIM` alias intercept
-- at the moment you take it, or that boon's row in the BOONS list. Neither fires for a boon
-- you ALREADY OWNED before its handling shipped, or when a claim happened outside the alias
-- -- so a boon could be active in the game and inert in the system, silently, with nothing
-- on screen to say so.
--
-- `BOONS` is authoritative for what we own, and every boon trigger latches off its rows, so
-- one send re-latches ALL of them at once. Fired once per run (not per ripple -- the flags
-- only reset at run start, so repeating it would be pure spam), from whichever explorer
-- entry point comes first.
--
-- Deliberately NOT latched from the boon's DESCRIPTION text, which would be the obvious
-- trick and is wrong here: descriptions also appear on the OFFER screen, listing boons we
-- were shown and did not take. That is the opposite of the affix parser, where the
-- ongoing-effects block only ever lists what is actually active.
-- The guard lives on ataxiaTemp, NOT on M (= ataxia.mnemosyne), and that is load-bearing.
-- `ataxia` is serialized wholesale (`table.save(file_loc, sanitizeForSave(ataxia))`,
-- 001_Save_Load_Settings:79) and deepMerge lets a non-table disk value overwrite
-- unconditionally (:239). The boon flags this exists to restore are bare globals that do NOT
-- persist -- so after a reload they come back nil while a guard stored on M would come back
-- TRUE from disk, the relatch would no-op, and the boons would stay inert. That is precisely
-- the bug this function exists to prevent, reappearing through the one path (reload
-- mid-run) where it matters most, and failing silently. Found by review, v4.7.192.
function M._relatchBoons()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.mnemBoonsRelatched then return end
  ataxiaTemp.mnemBoonsRelatched = true
  -- `BOON CLAIMED`, not `BOONS` (v4.7.203). `BOONS` is not a command -- the game answers it
  -- with its syntax help, which lists exactly four forms: BOON CLAIMED / OPTIONS /
  -- CLAIM <name> / CONTEMPLATE <name>. So this function has NEVER re-latched anything since
  -- it shipped in v4.7.188; it sent an invalid command once per run and printed a syntax
  -- block into the middle of combat. Caught from a live log, 2026-08-03.
  --
  -- Sobering, because the function was touched three times without anyone checking the
  -- command existed: shipped v4.7.188, "corrected" in v4.7.192 (its guard moved to
  -- ataxiaTemp -- a real bug, but in a no-op), and read by the Codex review. Every pass
  -- reasoned about WHEN to send and never about WHAT.
  --
  -- CLAIMED is the right form: it lists the boons we own as `<name>  <echoes>  <rarity>`,
  -- which is exactly the row `mnemosyne/013_Boons_List_Row` parses and the shape of every
  -- per-boon flag trigger (`^Songstep\s+\d+\s+\w+`). Every other boon command in the
  -- package already uses the `boon <verb>` form -- `boon claim`, `boon contemplate`.
  ataxiaTemp.mnemBoonsAsk = { n = 1, rows = 0, pages = 0, sent = getEpoch() }
  send("boon claimed", false)
end

-- OUR LIST IS LONGER THAN ONE PAGE (v4.7.813; OURS, 2026-12-22, ripple 53: "[Type MORE if you wish to continue reading. (88% shown)]",
-- 58 boons). Nobody asked for the rest, so after a restart the last boons stayed unknown until the maintainer typed MORE. MORE pages
-- the LAST long text: with ELIXSUM or STAT asked in the same moment our MORE turns their page. So when no row of the list comes
-- within BOON_PAGE_WAIT seconds, the list is asked once more. The break can also stand right after the last boon (only the closing line is on
-- the next page): then no row comes twice, and the message says what was read. Only for the ask of _relatchBoons: it ends when
-- its last page came, and after BOON_ASK_LIFE seconds (a list that the player asks for later is the player's).
local BOON_ASKS, BOON_PAGE_WAIT, BOON_ROW_FRESH, BOON_ASK_LIFE = 2, 2, 0.15, 15

-- One row of the list (trigger 013).
function M.onBoonListRow()
  local a = ataxiaTemp and ataxiaTemp.mnemBoonsAsk
  if a then a.rows, a.at = a.rows + 1, getEpoch() end
end

-- "[Type MORE if you wish ..." (trigger 161). Ours when it stands right under a row of the list.
function M.onBoonListMore()
  local a = ataxiaTemp and ataxiaTemp.mnemBoonsAsk
  if not (a and a.at) or getEpoch() - a.at > BOON_ROW_FRESH then return false end
  if getEpoch() - a.sent > BOON_ASK_LIFE then ataxiaTemp.mnemBoonsAsk = nil; return false end
  a.at, a.pages = nil, a.pages + 1
  local seen, page = a.rows, a.pages
  send("more", false)
  tempTimer(BOON_PAGE_WAIT, function()
    if ataxiaTemp.mnemBoonsAsk ~= a or a.pages ~= page then return end -- another run's ask, or a later page break looks itself
    if a.rows > seen then ataxiaTemp.mnemBoonsAsk = nil; return end -- the last page came: done
    if a.n >= BOON_ASKS then
      ataxiaTemp.mnemBoonsAsk = nil
      if M.echo then M.echo("your list of boons: " .. a.rows .. " read, and none after the page break. If one is missing, type BOON CLAIMED and then MORE.") end
      return
    end
    a.n, a.rows, a.sent = a.n + 1, 0, getEpoch()
    send("boon claimed", false)
  end)
  return true
end

-- Resume a paused sweep. Re-assert the explore-mode basher config (idempotent; guards a flag that
-- flickered during the pause -- notably inMnemosyne, missed between floors) and reset per-ripple
-- progress, mirroring the fresh-start path so the next ripple starts clean. _prevBasher is
-- deliberately NOT re-saved -- it still holds the original pre-sweep state for the eventual real stop.
function M._exploreResume(reason)
  ataxiaBasher = ataxiaBasher or {}
  ataxiaBasher.enabled = true
  ataxiaBasher.manual = true
  ataxiaBasher.areabash = false
  ataxiaBasher.autoLearn = true
  -- Through the shared setter, not a direct write: it owns the transition guard and raises
  -- "mnemosyne entered", which arms every tower-only mode. A direct write is silent, so a
  -- resume that is the FIRST thing to notice we are inside would arm none of them.
  if ataxiaBasher_mnemHere then ataxiaBasher_mnemHere("explore resume") else ataxiaBasher.inMnemosyne = true end
  M.explore.pausedAtBoon = false
  M.explore.sweptPause, M.explore._sweptTries, M.explore._goResumeDue = nil, nil, nil
  M.explore._noExitLooks, M.explore._noExitHolds = nil, nil -- a new ripple: the QL budget and the told-zero hold start again
  M.explore.moving = false
  -- A NEW SWEEP INHERITS NO ADJACENCY CLAIM (v4.7.262). fromRoom/fromDir describe the last move
  -- ARMED, which across a pause/resume or an off/on belongs to a context that no longer exists
  -- -- and onLava reading them as fact is how an edge on the far side of the grid got condemned.
  M.explore.fromRoom, M.explore.fromDir = nil, nil
  M.explore.failed = {}
  M.explore._retriedFailed = nil -- fresh one-shot failed-exit retry for this ripple
  if ataxiaTemp then ataxiaTemp.mnemWalls = nil end -- the server's walls and the wall count
  M.explore.hunting = false
  M.explore.patrolQueue = nil
  M.explore.patrolLoops = 0
  M.explore.iceSlips = 0
  M.explore.settling = true -- treat the current room like an arrival: let denizens settle first
  if ataxiaTemp then ataxiaTemp.raidoRipple, ataxiaTemp.hermitRipple = nil, nil end -- new ripple, new holding room: both are laid again
  -- Resume is the per-RIPPLE entry point (GO calls it after every boon screen), so this is
  -- also where armour gets re-checked before each dive -- not just on the first `explore on`.
  M._wearArmour()
  M._bardPerformanceCheck() -- per-ripple: a performance can lapse across the boon screen
  M._furyCheck()            -- ...nor un-furied, if the boon makes fury worth holding
  -- ONCE PER RUN, unlike its three neighbours: a baseline is a run-scoped fact, and the earlier
  -- it is taken the fewer boons are already priced into it (user: "in the very beginning").
  if M.auditBaselineOnWade then pcall(M.auditBaselineOnWade) end
  M._relatchBoons()   -- once per run: re-latch boon flags we may have owned before load
  if M.swarm and M.swarm.onRipple then pcall(M.swarm.onRipple) end -- fresh ripple: new pull budgets
  M._exploreEcho("<green>resuming<reset> the sweep" .. (reason and (" (" .. reason .. ")") or "") .. ".")
  M._scheduleTick()
  M._armWatchdog()
end

-- On GO (the new wave, after you pick a boon and wade), auto-resume a boon-screen pause: LOOK first
-- to establish the ripple's holding room (its only exit is `down` into the 4x4, and dementia can
-- otherwise leave a stale room around us), then resume the sweep. No-op unless paused at a boon.
function M.exploreOnGo()
  -- A sweep-end pause too (v4.7.665): GO after a boon screen we did not read is still the next ripple.
  if not (M.explore.pausedAtBoon or M.explore.sweptPause or M.explore._goResumeDue) then return end
  send("look")
  M._exploreResume("GO")
end

function M.exploreOn()
  if M.explore.on and M.explore.pausedAtBoon then
    return M._exploreResume() -- manual `mnem explore on` also un-pauses
  end
  if M.explore.on and M.explore.sweptPause then -- the sweep-end pause: patrol again now, with fresh tries
    M.explore._sweptTries = nil
    M._sweptPauseEnd("mnem explore on")
    M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue = false, 0, nil
    M.explore._retriedFailed, M.explore._noExitLooks, M.explore._noExitHolds = nil, nil, nil
    return M._scheduleTick()
  end
  if M.explore.on then return M._exploreEcho("already running.") end
  if not canStart() then
    return M.echo("<indian_red>[explore]<reset> not in Mnemosyne -- nothing to sweep.")
  end
  -- Drive combat with the autobasher in MANUAL mode (attacks in place, no
  -- mapper-move) + auto-learn (so Mnemosyne denizens populate targetList[""]) +
  -- no-flee. Save prior state to restore on stop.
  ataxiaBasher = ataxiaBasher or {}
  M.explore._prevBasher = {
    enabled = ataxiaBasher.enabled, manual = ataxiaBasher.manual,
    areabash = ataxiaBasher.areabash, autoLearn = ataxiaBasher.autoLearn,
  }
  M.explore._raisedBasher = not ataxiaBasher.enabled
  ataxiaBasher.enabled = true
  ataxiaBasher.manual = true
  ataxiaBasher.areabash = false
  ataxiaBasher.autoLearn = true
  if ataxiaBasher_mnemHere then ataxiaBasher_mnemHere("explore on") else ataxiaBasher.inMnemosyne = true end
  if M.explore._raisedBasher and raiseEvent then raiseEvent("basher enabled") end

  M.explore.on = true
  M.explore.moving = false
  M._bleedWaitReset() -- a new sweep: a watch from a manual fight must not release its bleed at once (review 2026-12-11)
  -- A NEW SWEEP INHERITS NO ADJACENCY CLAIM (v4.7.262). fromRoom/fromDir describe the last move
  -- ARMED, which across a pause/resume or an off/on belongs to a context that no longer exists
  -- -- and onLava reading them as fact is how an edge on the far side of the grid got condemned.
  M.explore.fromRoom, M.explore.fromDir = nil, nil
  M.explore.failed = {}
  M.explore._retriedFailed = nil
  if ataxiaTemp then ataxiaTemp.mnemWalls = nil end -- the server's walls and the wall count
  M.explore.hunting = false
  M.explore.patrolQueue = nil
  M.explore.patrolLoops = 0
  M.explore.iceSlips = 0
  M.explore.settling = true -- treat the starting room like an arrival: let its denizens settle first
  M._wearArmour()           -- never start a sweep undressed
  M._bardPerformanceCheck() -- ...nor unperforming
  M._furyCheck()            -- ...nor un-furied
  if M.auditBaselineOnWade then pcall(M.auditBaselineOnWade) end
  M._relatchBoons()   -- once per run: re-latch boon flags we may have owned before load
  if M.swarm and M.swarm.onRipple then pcall(M.swarm.onRipple) end -- fresh sweep: fresh tactics state
  M._exploreEcho("<green>ON<reset> -- sweeping the 4x4, clearing to the boon screen (patrols for the boss on boss ripples). (<a_darkmagenta>mnem explore off<reset> to stop)")
  M._scheduleTick()
  M._armWatchdog()
end

function M._exploreStop(reason)
  if not M.explore.on then return end
  if M.swarm and M.swarm.reset then pcall(M.swarm.reset, reason) end -- covers death + leave-tower
  M.explore.on = false
  M.explore.pausedAtBoon = false
  M.explore.sweptPause, M.explore._sweptTries, M.explore._goResumeDue = nil, nil, nil
  M.explore.moving = false
  M.explore.tacticalMove = false
  M.explore.fightingRoom, M.explore.fightingAt = nil, nil -- a restart stamps its own fight (the Bravado clock)
  M._bleedWaitReset()
  if M._explTickT then pcall(killTimer, M._explTickT); M._explTickT = nil end
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  if M._explWatchT then pcall(killTimer, M._explWatchT); M._explWatchT = nil end
  if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
  M.explore.glance = nil
  -- Restore the basher to how we found it.
  local p = M.explore._prevBasher
  if p and ataxiaBasher then
    ataxiaBasher.manual = p.manual
    ataxiaBasher.areabash = p.areabash
    ataxiaBasher.autoLearn = p.autoLearn
    if M.explore._raisedBasher then
      ataxiaBasher.enabled = p.enabled
      if raiseEvent then raiseEvent("basher disabled") end
    end
  end
  M.explore._prevBasher = nil
  M._exploreEcho("<grey>off<reset>" .. (reason and (" (" .. reason .. ")") or "") .. ".")
end

function M.exploreOff()
  -- A restart that waits after a death (023 part 4) is stopped too: `off` means off.
  if ataxia_afterDeathCancel and ataxia_afterDeathCancel() and not M.explore.on then
    return M._exploreEcho("the sweep does not start again after this death.")
  end
  if not M.explore.on then return M._exploreEcho("not running.") end
  M._exploreStop("stopped")
end

function M.exploreToggle()
  if M.explore.on then M.exploreOff() else M.exploreOn() end
end

-- One line for status/why: what the recon is doing right now.
function M._glanceLine()
  local g = M.explore.glance
  local on = M._glanceEnabled() and "on" or "off"
  if not g then return "glance recon: " .. on end
  return "glance recon: " .. on .. " -- " .. (g.done and "last" or "PENDING") .. " "
    .. tostring(MAP.shortDir and MAP.shortDir(g.dir) or g.dir) .. " from " .. tostring(g.room)
    .. (g.lava and " (LAVA)" or "")
end

function M.exploreStatus()
  M.echo("<gold>[explore]<reset> " .. (M.explore.on and (M.explore.pausedAtBoon and "<cyan>paused (boon screen)" or (M.explore.sweptPause and ("<cyan>swept, fighting what comes ("
      .. tostring(M.explore.sweptPause.why) .. "; patrols " .. (tonumber(M.explore._sweptTries) or 0) .. "/" .. SWEPT_REPATROL_MAX .. ")"))
      or "<green>ON") or "<grey>off")
    .. "<reset> inMnem=" .. tostring(inMnem())
    .. " denizens=" .. tostring(M._roomHasDenizens())
    .. " moving=" .. tostring(M.explore.moving) .. (M.explore.tacticalMove and " (tactical)" or "")
    .. " swarm=" .. tostring(M.swarm and M.swarm.state or "n/a")
    .. " next=" .. tostring(M._nextExploreStep()))
  M.echo("<gold>[explore]<reset> brazier: " .. tostring(mnemConvocation == true and (M.explore._brazierWhy or "ready or not yet checked") or "no Convocation boon"))
  -- A pending glance HOLDS the step and its send is echo-suppressed, so without this line a
  -- held sweep looked identical to a stalled one (v4.7.319, deep review).
  M.echo("<gold>[explore]<reset> " .. M._glanceLine())
  M.echo("<gold>[explore]<reset> " .. M._greaterLine())
  local waits = ataxia_afterDeathWaits and ataxia_afterDeathWaits()
  M.echo("<gold>[explore]<reset> after a death: " .. ((ataxia_afterDeathOn and ataxia_afterDeathOn()) and "<green>the sweep starts again<reset> "
    .. ataxia_afterDeathPause() .. " s after the rebirth, healed and cured, the rooms of the death last" or "<grey>off<reset> (the sweep stays off)")
    .. (waits and ("; <cyan>waiting now<reset>: " .. waits) or "") .. " (<a_darkmagenta>mnem explore afterdeath on|off|<seconds><reset>)")
end

-- Doors a glance showed 2+ greater elementals behind, and how long each still waits (v4.7.431).
function M._greaterLine()
  local out = {}
  local t = (getEpoch and getEpoch()) or 0
  for num, dirs in pairs(M.explore.greaterEdges or {}) do
    for d, rec in pairs(dirs) do
      if M._greaterHeld(num, d) then
        out[#out + 1] = tostring(num) .. " " .. tostring(MAP.shortDir and MAP.shortDir(d) or d)
          .. " (" .. tostring(rec.n) .. (rec.deadly and ", deadly " .. rec.deadly .. "%" or "") .. ", " .. math.floor((rec.wait or GREATER_SKIP) - (t - (tonumber(rec.at) or 0))) .. "s)"
      end
    end
  end
  table.sort(out)
  return "greater, crowded or deadly doors waiting: " .. (#out > 0 and table.concat(out, ", ") or "none")
end

-- The ripple is complete when the boon-offer screen appears. PAUSE the sweep (stop navigating so
-- you can pick a boon + wade) but leave the basher exactly as the sweep set it -- enabled + manual
-- + autoLearn + no-flee. We no longer stop/restore/disable the basher here: it stays on through the
-- boon pick and into the next ripple, and `mnem explore on` un-pauses to sweep again. `on` stays
-- true so the normal lifecycle (leave-tower, death, `mnem explore off`) still restores the basher on
-- the real stop, and `_prevBasher` is preserved so that restore uses the original pre-sweep state.
-- Called from the boon-offer trigger regardless of telemetry state.
function M.onBoonScreen()
  if not M.explore.on or M.explore.pausedAtBoon then return end
  if M.swarm and M.swarm.reset then pcall(M.swarm.reset, "boon screen") end -- every ripple ends here
  M.explore.pausedAtBoon = true
  M.explore.sweptPause, M.explore._sweptTries = nil, nil -- a sweep-end pause becomes the boon pause
  M.explore.moving = false
  M.explore.tacticalMove = false
  if M._explTickT then pcall(killTimer, M._explTickT); M._explTickT = nil end
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
  if M._explWatchT then pcall(killTimer, M._explWatchT); M._explWatchT = nil end
  M._exploreEcho("<green>boon screen up<reset> -- ripple swept. Pick a boon and wade; basher stays on (<a_darkmagenta>mnem explore on<reset> to resume, <a_darkmagenta>off<reset> to stop).")
end

-- THE END OF A SWEEP INSIDE THE TOWER IS A PAUSE, NOT A STOP (v4.7.665, 2026-12-14). The maintainer:
-- "the basher should be paused not turned off here". Live, v4.7.663: the boon screen had printed,
-- its trigger missed the new wording, the last kill left the grid empty, the patrol found nowhere
-- to go, and `_exploreStop("nowhere left to patrol")` restored the basher -- "basher disabled",
-- "Bashing finished", the armour swapped to pvp and pried out all three paragons, in the tower.
-- A swept grid is the end of the RIPPLE's walk, not of the run: what comes next is the boon screen or a
-- straggler, and both want the basher on.
--
-- ITS OWN STATE, NOT THE BOON PAUSE (review of e344efa7, Gemini). The first version set pausedAtBoon,
-- and M._navRefusal() then switched off what a fight in this pause needs: the Bravado clock, hit and run
-- (also the player's button), the swarm's pull and funnel, the retreat's return, the brazier and the
-- watchdog. `explore.sweptPause` is read by ONE place, the sweep step in _exploreTick; everything else
-- runs as in a sweep. A real stop stays `_exploreStop`: `mnem explore off`, death, leaving the tower
-- ("mnemosyne left", below, and the tick's own inMnem check), a reload.
-- `kind` "deadend" (the wall break, review 2 of v4.7.665): a room with no door out in the middle of a ripple is not a
-- swept grid, so it is not called one; it pauses the same way.
function M._exploreSweptPause(reason, kind)
  if not M.explore.on or M.explore.pausedAtBoon or M.explore.sweptPause then return end
  M.explore.sweptPause = { why = reason or "grid swept", at = (getEpoch and getEpoch()) or os.time(), kind = kind }
  M.explore.moving = false
  M.explore.tacticalMove = false
  if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end -- no move is in flight (v4.7.666 review)
  if ataxiaTemp then ataxiaTemp.mnemStep = nil end
  local left = SWEPT_REPATROL_MAX - (tonumber(M.explore._sweptTries) or 0)
  M._exploreEcho((kind == "deadend" and "<yellow>dead end<reset> -- no door out of this room (" or "<cyan>swept<reset> (")
    .. tostring(M.explore.sweptPause.why) .. ") -- the basher stays on and fights"
    .. " what comes; " .. (left > 0 and ("patrolling again in " .. SWEPT_REPATROL .. " s (" .. left .. " left)")
      or "no more patrols") .. ", the sweep goes on at GO (<a_darkmagenta>mnem explore on<reset> to patrol now,"
    .. " <a_darkmagenta>off<reset> to stop).")
  M._scheduleTick(SWEPT_REPATROL)
end

function M._sweptPauseEnd(why)
  if not M.explore.sweptPause then return end
  M.explore.sweptPause = nil
  M._exploreEcho("<green>sweeping again<reset> (" .. tostring(why) .. ").")
end

-- Leaving the tower is a real stop, also from a pause: a paused sweep schedules no tick, so the
-- tick's own "left Mnemosyne" check never runs. ataxiaBasher_mnemLeft clears inMnemosyne BEFORE
-- it raises the event, so the basher restore below reaches the out-of-tower handlers (armour, curing).
function M.exploreOnLeft()
  if not M.explore.on then return end
  M._exploreStop("left Mnemosyne")
end

-- Slain in the tower: death boots you out of the ripple (you respawn elsewhere),
-- so a running sweep must stop -- otherwise it keeps trying to walk/fight from the
-- wrong place. No-op if not sweeping. Called from the Mnemosyne death trigger.
function M.exploreOnDeath(killer)
  M._bleedWaitReset() -- explorer on or off: the brazier and the kite wait on it too
  -- Explorer on or off (death 2026-12-09 15:15:09 came with it off): what killed us is not summoned again this ripple.
  if type(killer) == "string" then M._brazierHardNote({ killer }, "one killed us in this ripple") end
  if M.swarm and M.swarm.roomHitters then
    local okH, kinds = pcall(M.swarm.roomHitters)
    if okH then M._brazierHardNote(kinds, "it hit us in the last seconds before a death in this ripple") end
  end
  if not M.explore.on then
    if ataxia_afterDeathAgain then pcall(ataxia_afterDeathAgain) end -- a second death in the pause: its clock starts again
    return
  end
  M._exploreEcho("<indian_red>slain" .. ((type(killer) == "string" and killer ~= "") and (" by " .. killer) or "") .. "<reset> -- stopping the sweep.")
  M._exploreStop("slain")
  -- `mnem explore afterdeath` (2026-12-17; on by default since 2026-12-21): after the rebirth and a pause the sweep starts again, the
  -- rooms of the death last (023 part 4). A tower death puts us back in the ripple's first room with its denizens alive (HELP 14.12).
  if ataxia_afterDeathWatch then pcall(ataxia_afterDeathWatch, killer) end
end

-- ---------------------------------------------------------------------------
-- Event hooks
-- ---------------------------------------------------------------------------

-- Arrival handler body (extracted so it's unit-testable). The map (005) records the
-- room first (loads earlier, registers first, so MAP.current is already updated when
-- we run), then we clear the moving flag and (debounced) decide the next step.
--
-- Only a REAL arrival -- the room actually changed -- ends a move. A same-room
-- Room.Info re-push must NOT be mistaken for an arrival: several things re-push the
-- current room without our having moved (our own stall-watchdog `ql`, the
-- target-not-here `ql` reflex, a stray server re-send). If we cleared `moving` on
-- those, an in-flight move -- specifically the ice-slip retry loop, the one thing
-- that keeps `moving` true past the move timeout -- would be aborted: onIceSlip's
-- `moving` guard would then drop subsequent slips and the next tick would re-issue
-- the exit as a fresh move, resetting the MAX_ICE_SLIPS counter and livelocking the
-- sweep on a stuck icy exit. So treat "moving AND still in the room we left" as
-- "not arrived yet" and leave the move/ice machinery alone.
function M._onExploreRoom()
  -- Every room change, explorer on or off: the brazier's fought-room stamp belongs to one room.
  M._brazierNoteRoom(true)
  -- The Seclusion hermit landing (009, v4.7.385) owns this event: it walks us back down.
  if M.swarm and M.swarm.onSeclusionRoom and M.swarm.onSeclusionRoom() then return end
  if not M.explore.on then return end
  -- The same Room.Info a second time (a handler that an import left behind, 001 dropIds): the first run has decided.
  local AT = ataxiaTemp and ataxiaTemp.mnemArrival
  if type(AT) == "table" and not M.explore.moving and gmcp and gmcp.Room and gmcp.Room.Info and AT.info == gmcp.Room.Info and nowE() - AT.at < 0.05 then return end
  if M._lookHere() then
    M.explore._noExitHolds = nil -- the room answered: the holding room's 2 minutes start again, as before. The three QLs stay counted.
    -- A nearer tick stands (the vitals that bring balance back ask for one in 0.05 s); a hold's wait is looked at again, as before.
    if not (M._explTickT and (tonumber(ataxiaTemp.mnemTickDue) or math.huge) <= nowE() + FAST_TICK) then M._scheduleTick(FAST_TICK) end
    if not M._navRefusal() then M._armWatchdog() end
    return
  end
  -- ARRIVAL DETECTION UNDER DEMENTIA (v4.7.250). The normal test is "the room number changed",
  -- which is worthless when the number is re-invented on every look: it reads TRUE for a plain
  -- `ql` and FALSE never. Under dead reckoning the question is answered by what WE did instead
  -- -- a gmcp.Room while a move is in flight is the arrival, because every way a move can fail
  -- (Room.WrongDir, the wall line, the ice slip, the move timeout) clears `moving` first.
  -- The recording and the reckoning belong to 005's handler, which fires first. All this
  -- needs to know is that the normal arrival test cannot be trusted here: "the room number
  -- changed" is worthless when the number is re-invented on every look -- it reads TRUE for a
  -- plain `ql` and never FALSE. Under dead reckoning a gmcp.Room while a move is in flight IS
  -- the arrival, because every way a move can fail (Room.WrongDir, the wall line, the ice
  -- slip, the move timeout) clears `moving` first.
  -- ARRIVAL UNDER DEMENTIA (v4.7.250, corrected v4.7.251). "The room number changed" is
  -- worthless when the number is re-invented: it reads TRUE for a plain look and never FALSE,
  -- so every event became an arrival, `moving` was cleared, and the tick issued ANOTHER move.
  -- The live log is that loop -- "room clear -> moving e" eight times in five seconds.
  --
  -- The reckoning's arm flag is the answer: it is set when a move is sent and consumed by the
  -- first event after it. While it is still armed we have not been credited with the step yet,
  -- so this IS the arrival; once consumed, further events are looks and must not end the move
  -- or re-decide.
  local dr = MAP and MAP.drActive and MAP.drActive()
  local sameRoom
  if dr then
    sameRoom = M.explore.moving and (MAP._drArmed ~= nil)
  else
    sameRoom = M.explore.moving and MAP and MAP.current ~= nil
      and MAP.current == M.explore.fromRoom
  end
  local ordinary = false
  if not sameRoom then -- a genuine arrival (or we weren't moving): end the move
    -- An ordinary step of the sweep (not the swarm's tactical move, the swarm idle): its settle may be short (M._arrivalSettle).
    ordinary = M.explore.moving == true and not M.explore.tacticalMove
      and not (M.swarm and M.swarm.state ~= nil and M.swarm.state ~= "idle")
    if ataxiaTemp then ataxiaTemp.mnemFastSettle, ataxiaTemp.mnemHereNum = ordinary or nil, gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num end
    if ordinary then ataxiaTemp.mnemArrival = { info = gmcp and gmcp.Room and gmcp.Room.Info, at = nowE() } end
    if ordinary then M._deadlyArrived() end -- not on a look after a step that failed
    if ataxiaTemp then M._stepArrived(ordinary) end
    -- An arrival after a move ends a wall count; a look (not moving) does not (v4.7.605).
    if M.explore.moving then
      local w = wallState()
      w.streak, w.rereadAt = nil, nil -- the look belongs to the room it was asked in (v4.7.606)
    end
    M.explore.moving = false
    M.explore.tacticalMove = false
    if M._explMoveT then pcall(killTimer, M._explMoveT); M._explMoveT = nil end
    if ataxiaTemp then ataxiaTemp.mnemStep, ataxiaTemp.mnemGlanceDefer = nil, nil end -- v4.7.666: per step and room
    -- Open the settle window: the new room's Char.Items (denizens) will land in a
    -- following "targets updated"; keep the full TICK_DELAY until they've settled
    -- (FAST_TICK after an ordinary step whose List came with the Room.Info: M._arrivalSettle).
    M.explore.settling = true
    -- ASK FOR THE EXITS (v4.7.251, user: "if needed the auto mapper should do a QL to see
    -- room exits"). Under dementia gmcp's exit table is keyed to invented room ids, so the
    -- prose line -- "You see exits leading northeast, southeast, and south." -- is the only
    -- honest reading, and QL is how we get it on demand. Free (no balance), and only when the
    -- cell has no exits recorded yet, so it costs one line per genuinely new cell.
    -- A GENUINE ARRIVAL REFILLS THE ASK BUDGET. Both counters are about the room we are
    -- standing in, and we are now standing somewhere else.
    M.explore._noExitLooks, M.explore._noExitHolds = nil, nil

    -- THE ARRIVAL NO LONGER ASKS FOR EXITS (v4.7.263). This is where the boon-screen ql storm
    -- was emitted from: no counter, no throttle, no token, and its own `ql` re-raised the very
    -- event that re-ran it. Two things made it non-terminating -- 005 rebuilt room.exits from
    -- the empty gmcp table on each push (fixed there), and the holding room genuinely reports
    -- no obvious exits, so the answer could never satisfy the question.
    --
    -- It was also redundant even when it worked: this handler runs BEFORE the room's own
    -- description has been processed, so it asked for exits the very next line was about to
    -- supply. Asking now belongs to the tick, 0.5s later, by which point the description has
    -- already fed the map -- see M._askExitsMaybe.
  end
  -- THE TICK IS KEPT WHILE PAUSED, DELIBERATELY (v4.7.263). It is a decision point, not an
  -- action -- _exploreTick refuses to navigate, below the swarm delegation -- and it is the
  -- ONLY clock S._beginEscape's indoor branch has: that branch sets state = "pulling", arms the
  -- hold, sends the retreat, and does NOT self-schedule. Suppress this and an indoor escape
  -- taken during the pause never reaches `recovering`, swarmHold self-clears at 8s, and the
  -- basher resumes swinging at crash HP with the recovery abandoned (the v4.7.235/252 family).
  M._scheduleTick(ordinary and M._arrivalSettle() or nil)
  -- The WATCHDOG is navigation-only -- it exists to `ql` the sweep unstuck -- so it does not
  -- re-arm while suspended. onBoonScreen killed the outstanding one, and both resume paths arm
  -- a fresh one, so nothing is lost.
  if not M._navRefusal() then M._armWatchdog() end
end

-- `gmcp.Room.Info`, NOT the `gmcp.Room` prefix (v4.7.263) -- and it MUST match 005's
-- registration. Mudlet raises the prefix for Room.Players / AddPlayer / RemovePlayer /
-- WrongDir too, and every one of those reached `sameRoom == false` here, i.e. was treated as a
-- genuine ARRIVAL: `moving` cleared, the move timeout killed, the settle window opened, all
-- while a move was still in flight. Another player entering the room was enough.
--
-- Moving 005 alone would not have been enough either: this handler is where the arrival
-- decision is actually made, so it has to decline the same events 005 declines.
if M._explRoomH then killAnonymousEventHandler(M._explRoomH) end
M._explRoomH = registerAnonymousEventHandler("gmcp.Room.Info", function() M._onExploreRoom() end)

-- Denizen change (killed / left / arrived): re-decide. The "killed the last mob ->
-- move on" case wants FAST_TICK -- denizensHere is already current. BUT arriving in a
-- room ALSO raises "targets updated" (the new room's Char.Items load), and a mob can
-- load a beat AFTER the room does; while `settling` (set on arrival, cleared by the
-- first tick) we must keep the full TICK_DELAY so we don't decide the room is empty
-- and walk past a late-loading denizen. Each load during settling re-arms TICK_DELAY,
-- so the tick only fires after the contents have been quiet for the settle window.
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.mnemHoldVitalsH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemHoldVitalsH) end
ataxiaTemp.mnemHoldVitalsH = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
  M._holdOnVitals()
  M._glanceDeferOnVitals()
end)

if M._explTgtH then killAnonymousEventHandler(M._explTgtH) end
M._explTgtH = registerAnonymousEventHandler("targets updated", function()
  -- The explorer off: learn the Convocation keyword here instead of in the tick (2026-12-04).
  if not M.explore.on then return M.onBrazierTargets() end
  -- Same split as the arrival handler: a denizen change is exactly what a ground recovery must
  -- react to, so the tick still fires; the watchdog is navigation and does not re-arm.
  M._scheduleTick(M.explore.settling and (ataxiaTemp and ataxiaTemp.mnemFastSettle and M._arrivalSettle() or TICK_DELAY)
    or FAST_TICK)
  if not M._navRefusal() then M._armWatchdog() end
end)

-- Server-authoritative wall: gmcp Room.WrongDir (body = the non-existent direction). Condemns
-- the exit instantly instead of waiting out MOVE_TIMEOUT and prunes it from the known graph.
if M._explWrongDirH then killAnonymousEventHandler(M._explWrongDirH) end
M._explWrongDirH = registerAnonymousEventHandler("gmcp.Room.WrongDir", function()
  M.onWrongDir(gmcp and gmcp.Room and gmcp.Room.WrongDir)
end)

-- The id is session state, so it lives on ataxiaTemp (M is saved to disk; CLAUDE.md, "Saved and session state").
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.mnemExplLeftH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemExplLeftH) end
ataxiaTemp.mnemExplLeftH = registerAnonymousEventHandler("mnemosyne left", function() M.exploreOnLeft() end)

-- Reload / auto-update: M (and M.explore) persist across an uninstall→install but
-- the timers don't, so a running sweep would be left half-alive with the basher
-- force-mutated. Start clean: mark it off (the user re-issues `mnem explore on`).
if M._explLoadH then killAnonymousEventHandler(M._explLoadH) end
M._explLoadH = registerAnonymousEventHandler("sysLoadEvent", function()
  M.explore.on = false
  M.explore.pausedAtBoon = false
  M.explore.sweptPause, M.explore._sweptTries = nil, nil
  M.explore.moving = false
  M.explore.tacticalMove = false
  M.explore.lavaRooms = {}
  M.explore.lavaEdges = {}
  M.explore.greaterEdges = {}
  M.explore._noExitLooks = nil
  M.explore.glance = nil
  if M._glanceT then pcall(killTimer, M._glanceT); M._glanceT = nil end
  -- The tick timer's id of the last session (review 2026-12-04): it sits on the saved ataxia.mnemosyne,
  -- and its timer did not survive the load. Forget it, never kill it: the same number can now name
  -- another timer, and M._scheduleTick kills the id it holds.
  M._explTickT = nil
  M._explMoveT = nil -- the same for the move timer (v4.7.666 review): forget the old id, never kill it
  M._glanceLineOff()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemStep, ataxiaTemp.mnemGlanceDefer, ataxiaTemp.mnemStepLost, ataxiaTemp.mnemStepQ = nil, nil, nil, nil
  ataxiaTemp.bossChases, ataxiaTemp.bossPanicAt = nil, nil
  ataxiaTemp.mnemLavaPlan = nil
  ataxiaTemp.mnemLavaLook = nil
  ataxiaTemp.mnemLavaCross, ataxiaTemp.lavaTickSeen = nil, nil -- its refusals name lava rooms that were just forgotten (above)
  M.explore._prevBasher = nil
  M._bleedWaitReset()
end)
-- A reload of this script (a package update in a running session keeps ataxiaTemp): no old bleed watch.
M._bleedWaitReset()
