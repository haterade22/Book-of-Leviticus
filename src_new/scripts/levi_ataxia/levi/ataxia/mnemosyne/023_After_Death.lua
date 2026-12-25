--[[mudlet
type: script
name: After Death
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
    AFTER A TOWER DEATH: what a rebirth with lives left must not repeat (deaths 2026-12-10 17:36:56 and 2026-12-14 10:39:43).

    1. CURING COMES BACK ON after the rebirth. 17:35:55.596 "System has been paused."; slain 17:36:11.931; reborn 17:36:12.232
       with 8,683 health and "(paused)" on each prompt; no cure was sent, and the afflictions alone killed us at 17:36:56.011.
       The normal rebirth line (trigger 319) turns curing on; the tower prints "You have 1 life remaining." and nothing did.
    2. CURING IS OFF, AND WE ARE FALLING: a loud warning each 3 s. It only warns; the pause is the player's.
    3. THE DEATH ROOM: back by hand, with the explorer off, in the room that killed us. 10:39:37.860 landed (balance 1.0 s),
       10:39:38.9 the basher bit (2.8 s of balance), and 11,689 damage came in those 2.8 s. The first attack there waits once,
       at most 3 s, so that the player has the balance to leave. With the explorer on, its escape ladder decides as before.

    4. AFTER A DEATH, THE SWEEP COMES BACK (2026-12-17; `mnem explore afterdeath on|off`). ON by default since 2026-12-21, after a
       PAUSE: "it should pause for a period of time to allow the ripple mobs to reset back to their positions and stop chasing"
       (the maintainer; the ruling of 2026-12-17 had it OFF). Our 44 recorded deaths (OURS): 19 came in a ripple where the same
       wade had already died, and a death stops the sweep (008 M.exploreOnDeath). The rooms of the death (below) are held to the
       end of the sweep, the sweep starts again in the rebirth's room once the pause is over and we are healed and cured, and
       the death-room hold of part 3 covers every room of the death, with any number of denizens, for the rest of the ripple.

    All state is session state (ataxiaTemp). Nothing here acts outside the tower. Part 4 sends one GLANCE DOWN at the end of the
    pause (three more at most while denizens stand below), a DIAGNOSE when a hidden affliction alone holds it (one per 10 s), and starts the
    explorer (`mnem explore on`) when it was on at the death.
]]--

local REBORN_AFTER, REBORN_STEP, REBORN_TRIES = 2, 1, 15 -- s after the death, then each second while we still have no health
local ZERO_ANSWER = 5 -- s for the game's answer to our own `curing off` at 0 health (004 vitals). It was 1.5: an answer after 2 s of lag passed for the player's pause
local FALL_PCT, FALL_WINDOW, FALL_EVERY = 20, 6, 3
local ROOM_MEMORY, ROOM_LEAST, ROOM_HOLD = 120, 5, 3
local LIST_WAIT = 1                                      -- s the first attack waits for the room's denizen list
local SAME_ROUND = 0.05                                  -- s in which two questions are of one round
local SIGNAL_SAME = 5                                    -- s in which a second signal in the same room can be the same death
local WIDE_MEMORY = 600                                  -- s the hold remembers the rooms of a death with the setting on
local HIT_BEFORE = 30                                    -- s before a death in which a hit names a room of the death
local RESTART_STEP = 1                                   -- s between the checks of the restart
local RESTART_GATES = 180                                -- s on top of the pause in which we must be healed, cured and at peace
local FIGHT_QUIET = 5                                    -- s with no hit here and no attack round of ours before the restart (ASSUMED)
local MANA_BAR = 80                                      -- % of our mana before the restart (ASSUMED: the sweep has no mana gate)
-- THE PAUSE, from the rebirth, beside the other gates (not after them). NO RESET TIME IS KNOWN (39 deaths with lives left,
-- 2026-12-03 to 12-21, OURS; kb/mechanics/denizen-chase.md, "After a death"). Under 40 s is too short: the killers stood in the ripple's
-- start room at +15 s, or came to us at +38 and +39 s. The one clean case of a killer back in his own room was seen at +98 s.
-- Others were still out of place minutes later, so 120 is a judgement. No denizen came into the rebirth's room in any stay.
local PAUSE, PAUSE_MOST = 120, 600
-- Sanctioned Wade weakens us once each 30 s, there too: just over the 40 s, and one more look at most.
local PAUSE_SANCTIONED = 45
-- KILLED BY THE BOSS ALONE (v4.7.833): nobody else has to go back, and he heals while we wait. OURS, 2026-12-23: by our counted hits Chief Inspector
-- Wavel had about 54% of his health when we died and 79% when we came back 125 s later (0.2% a second), and he killed us again. Our defences
-- were up 14 s after that rebirth. A pause that the player set stays.
local PAUSE_BOSS = 20
-- Denizens below at the end of the pause: wait and look again, LOOK_MORE times at most (some live in that room), then go.
local LOOK_WAIT, LOOK_MORE, LOOK_ANSWER, LOOK_OLD, LOOK_BALANCE = 30, 3, 3, 10, 5

local function now() return (getEpoch and getEpoch()) or 0 end
local function inTower() return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true end
local function paused() return ataxia_paused ~= nil and ataxia_paused() or false end
local function health() return tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp) or 0 end
local function ripple() local M = ataxia and ataxia.mnemosyne; return M and M.run and tonumber(M.run.ripple) or nil end
local function roomNow() return gmcp and gmcp.Room and gmcp.Room.Info and tonumber(gmcp.Room.Info.num) or nil end
local function record(sys, action, reason) if ataxia_decision then ataxia_decision(sys, action, reason) end end
local function temp() ataxiaTemp = ataxiaTemp or {}; return ataxiaTemp end

-- The setting of part 4 (`mnem explore afterdeath on|off`). Only `false` is off: a save with no setting is on (2026-12-21).
function ataxia_afterDeathOn()
  return ataxia ~= nil and type(ataxia.settings) == "table" and ataxia.settings.mnemAfterDeath ~= false
end

local function sanctioned()
  local M = ataxia and ataxia.mnemosyne
  return M ~= nil and M.runHasAffix ~= nil and M.runHasAffix("Sanctioned Wade") == true
end

-- The pause in s: `mnem explore afterdeath <seconds>`, else PAUSE; under Sanctioned Wade PAUSE_SANCTIONED at most. The second
-- value is the setting without the affix.
function ataxia_afterDeathPause()
  local set = tonumber(ataxia and type(ataxia.settings) == "table" and ataxia.settings.mnemAfterDeathPause)
  set = set and math.max(0, math.min(PAUSE_MOST, math.floor(set))) or PAUSE
  return sanctioned() and math.min(set, PAUSE_SANCTIONED) or set, set
end

-- ----------------------------------------------------------------------------------------------------------------------
-- 1. Curing after the rebirth
-- ----------------------------------------------------------------------------------------------------------------------

-- Our own `curing off` at 0 health (update_stuff/004). It goes out on each vitals until the first answer, so the sends are
-- counted: our logs have 5 to 8 answers to one death.
function ataxia_curingOffAtZero()
  local t = temp()
  local z = t.curingOffAtZero
  t.curingOffAtZero = { at = now(), n = (z and now() - z.at <= ZERO_ANSWER and z.n or 0) + 1 }
end

-- Trigger 317, on the game's line "Curing disabled." / "Curing activated.". One answer uses up one send of ours; an `off` with
-- no send of ours left is the player's, and "activated" ends what we sent before it.
function ataxia_curingPauseSeen(off)
  local t = temp()
  if not off then t.curingOffSeen, t.curingOffFall, t.curingOffAtZero = nil, nil, nil; return end
  local z, ours = t.curingOffAtZero, nil
  if z then
    if now() - z.at <= ZERO_ANSWER then ours = true; z.n = z.n - 1 end
    if not ours or z.n <= 0 then t.curingOffAtZero = nil end
  end
  t.curingOffSeen = { at = now(), ours = ours }
end

local rebornCheck
local function rebornLater(wait)
  local t = temp()
  if t.rebornTimer then pcall(killTimer, t.rebornTimer) end
  t.rebornTimer = tempTimer(wait, function() temp().rebornTimer = nil; rebornCheck() end)
end

-- Returns true when curing was turned on, else false and the reason.
function rebornCheck()
  local t = temp()
  local d = t.rebornFrom
  if not d then return false, "no death is open" end
  local why
  local run = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.run
  if not inTower() then why = "we left the tower"
  elseif run and run.paused then why = "the climb is paused (WADE STILL): we are on the way out"
  elseif health() <= 0 or t.mnemLeftTimer then -- still dead, or a SURVEY asks whether we left (basher/001 ataxiaBasher_mnemLeftMaybe)
    d.tries = d.tries + 1
    if d.tries <= REBORN_TRIES then rebornLater(REBORN_STEP); return false, "still dead, or not sure that we are inside" end
    why = "no rebirth inside the tower was seen"
  elseif not paused() then why = "curing is on"
  else
    local off = t.curingOffSeen
    if off and not off.ours and off.at > d.at then why = "the player paused curing after the death" end
  end
  -- Reborn inside (part 4): the rebirth's room is no room of the death. Its Room.Info can come before the slain line (2026-12-15
  -- 11:56:25.825, room 67405, then "You have slain yourself." at .826), so the last hit names it, and so does the death's own room:
  -- both go (review of 0103825a4: with one denizen enough, a hand attack in the start room spent the hold, and the killers' room
  -- 69024 was not held 143 s later).
  local dr = t.deathRoom
  if inTower() and health() > 0 and not t.mnemLeftTimer and dr and type(dr.rooms) == "table" and roomNow() then
    dr.rooms[roomNow()] = nil
    if dr.room == roomNow() then dr.room = nil end
  end
  t.rebornFrom = nil -- before the map's calls: an error there must not leave this check open, for part 1b waits for it
  -- Under dementia the map counts our steps from the ripple's start: the rebirth is there, not in the cell where we died (as for the
  -- hermit's landing, 009 S.onSeclusionRoom).
  local MAP = inTower() and health() > 0 and ataxia.mnemosyne and ataxia.mnemosyne.map
  if MAP and MAP.drActive and MAP.drResetPos and MAP.drActive() then MAP.drResetPos() end
  if why then
    record("cure", "leave curing as it is", "after the tower death: " .. why)
    return false, why
  end
  ataxiaToggle("on")
  record("cure", "curing on", "reborn in the tower with curing paused")
  if ataxia_boxEcho then ataxia_boxEcho("CURING WAS OFF - TURNED ON", "red") end
  if leviEcho then
    leviEcho("cure", "<indian_red>CURING WAS OFF<reset> when you died, and the tower's rebirth does not turn it on: "
      .. "turned on now. `pp` pauses it again.")
  end
  return true
end

-- genrunning/001 ataxiaBasher_onDeath, once the death is real. One death calls it up to three times: the first one counts.
-- Curing can be on at this point: our own switch at 0 health is answered after the slain line.
function ataxia_rebornCuring(at)
  if not inTower() then return false, "not in the tower" end
  local t = temp()
  at = tonumber(at) or now()
  if t.rebornFrom and t.rebornFrom.at == at then return false, "already waiting for this rebirth" end
  t.rebornFrom = { at = at, tries = 0 } -- a second death in the wait starts it again
  if ataxiaCape and ataxiaCape.countDeath then pcall(ataxiaCape.countDeath) end -- one count a death, for the boon advisor
  rebornLater(REBORN_AFTER)
  return true
end

-- ----------------------------------------------------------------------------------------------------------------------
-- 2. Curing is off and our health falls
-- ----------------------------------------------------------------------------------------------------------------------

-- OUR OWN PAUSE ENDS WITH THE DEATH, whatever the rebirth prints (v4.7.823). 2026-12-22 16:42:51 the last life of a wade ended; 16:45:21 we rose in
-- our city with a text that trigger 319 does not know (it has 3), and 9 minutes later curing was still off. The tower's own rebirth is part 1,
-- so this waits while that check is open. A pause that the player or another system made is not ours, and stays. Each Char.Vitals.
local REBIRTH_SEND = 3 -- s between two sends
function ataxia_curingAfterRebirth()
  local t = temp()
  local off = t.curingOffSeen
  if not (off and off.ours) or not paused() then return false, "no pause of ours" end
  if health() <= 0 then return false, "still dead" end
  if t.rebornFrom then return false, "the tower's rebirth check is open" end
  if t.rebirthSentAt and now() - t.rebirthSentAt >= 0 and now() - t.rebirthSentAt < REBIRTH_SEND then return false, "sent already" end
  t.rebirthSentAt = now()
  ataxiaToggle("on")
  record("cure", "curing on", "alive again, and the pause was ours (0 health)")
  if leviEcho and not off.told then leviEcho("cure", "ALIVE AGAIN -- curing was off since the death: turned on.") end
  off.told = true -- the send goes again until the game answers, the words come once
  return true
end

-- Each Char.Vitals (update_stuff/004). Samples only while we are paused in the tower, so a fall from before the pause, which
-- the player saw, does not count. The health is the one that the safeties read (basher/016 ataxia_effHp): the estimate while recklessness or
-- Bravado hides our health, minus a numbness debt. The raw number stands at full then. When the source changes between the game's
-- number and the estimate, the samples start again: the step between the two is no fall. They start again too when the
-- maximum health changes: at a wade entry it goes from 9425 to 20494, and 20494 of each was "a fall of 117%" (9 false
-- alarms, 2026-12-15 to 12-21). In the wade record of 2026-12-21 it changes about once in 2 minutes, so the samples
-- still build up.
-- Returns the fall in points of our maximum when it warned, else false and the reason.
function ataxia_curingOffWatch()
  local t = temp()
  ataxia_curingAfterRebirth()
  if not inTower() or not paused() then t.curingOffFall = nil; return false, "curing is on, or not in the tower" end
  local hidden = ataxia_hiddenHp ~= nil and ataxia_hiddenHp() ~= nil
  local hp = tonumber(ataxiaBasher_safeHp and ataxiaBasher_safeHp() or health()) or 0
  local max = tonumber(ataxia.vitals.maxhp) or 0
  if hp <= 0 or max <= 0 then t.curingOffFall = nil; return false, "no health to judge" end
  local pct, at = 100 * hp / max, now()
  local f = t.curingOffFall or { seen = {} }
  if f.hidden ~= hidden or f.max ~= max then f.seen, f.hidden, f.max = {}, hidden, max end
  t.curingOffFall = f
  -- The newest sample from before the window stays: it is our health at the window's start (a hit each 2.5 s leaves few samples).
  local keep, top = {}, pct
  for i, s in ipairs(f.seen) do
    local newer = f.seen[i + 1]
    if at - s.at <= FALL_WINDOW or newer == nil or at - newer.at < FALL_WINDOW then
      keep[#keep + 1] = s
      top = math.max(top, s.pct)
    end
  end
  keep[#keep + 1] = { at = at, pct = pct }
  f.seen = keep
  local fall = top - pct
  if fall < FALL_PCT then return false, "no fall of " .. FALL_PCT .. "% in " .. FALL_WINDOW .. " s" end
  if f.saidAt and at - f.saidAt < FALL_EVERY then return false, "said less than " .. FALL_EVERY .. " s ago" end
  f.saidAt = at
  record("cure", "warn", string.format("curing is off and health fell %d%% in %d s", fall, FALL_WINDOW))
  if ataxia_boxEcho then ataxia_boxEcho("CURING IS OFF", "red") end
  if leviEcho then
    leviEcho("cure", string.format("<indian_red>CURING IS OFF<reset>: health fell %d%% in %d s, now %d%%. `pp on` turns it on.",
      fall, FALL_WINDOW, pct))
  end
  return fall
end

-- ----------------------------------------------------------------------------------------------------------------------
-- 3. The death room
-- ----------------------------------------------------------------------------------------------------------------------

-- The first signal of a death (a slain line can be held 1-2 s for Wrath and Righteousness, and the rebirth changes the room).
-- A death has up to three signals in one pass, in one room. It is a NEW death when the room changed, when a save answered
-- the last signal (S._rfAt, mnemosyne/009), or when the last death's rebirth check is over (reviews 2026-12-14: the old room and
-- time stayed for 5 s).
function ataxia_deathSignal()
  if not inTower() then return end
  local t = temp()
  local s = t.deathSignal
  if s and s.held then return end
  if s and now() - s.at < SIGNAL_SAME and s.room == roomNow() then
    local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
    local saved = (tonumber(S and S._rfAt) or -math.huge) >= s.at
    local over = s.confirmed and not t.rebornFrom
    if not saved and not over then return end
  end
  t.deathSignal = { at = now(), room = roomNow(), ripple = ripple() }
end

-- The hold of the last signal gave up (genrunning/001): that signal is this death, and the room can be the rebirth's by now.
function ataxia_deathWasHeld()
  local s = temp().deathSignal
  if s then s.held = true end
end

-- The signal was a save whose jump in health came before its slain line.
function ataxia_deathSaved() temp().deathSignal = nil end

-- Were we slain in the last seconds? The map asks at an exits line that names `down` alone (005 MAP.drHome).
function ataxia_deathJustNow()
  local s = temp().deathSignal
  return s ~= nil and now() - s.at >= 0 and now() - s.at <= SIGNAL_SAME
end

-- The death is real: remember the room. Returns the time of the death.
function ataxia_deathConfirmed()
  if not inTower() then return now() end
  ataxia_deathSignal()
  local t = temp()
  local d = t.deathSignal
  d.confirmed, d.held = true, nil
  t.mnemDiedAt = d.at -- stays when we leave the tower (008 M._deadlyArrived)
  t.mnemDiedRipple = d.ripple -- the sweep looks through the doors that it walked before, too (008 M._walkedLook)
  if d.room and not (t.deathRoom and t.deathRoom.at == d.at) then
    local old = t.deathRoom
    t.deathRoom = { at = d.at, room = d.room, ripple = d.ripple }
    if ataxia_afterDeathOn() then
      t.deathRoom.rooms = ataxia_deathRooms(t.deathRoom)
      -- A second death in the ripple keeps the rooms of the first: its killers still stand there (2026-12-10 17:36:56 came 44 s after
      -- the first, in the rebirth's room, with every hit of the fight older than HIT_BEFORE).
      if old and type(old.rooms) == "table" and old.ripple == d.ripple and d.at - old.at < WIDE_MEMORY then
        for r in pairs(old.rooms) do t.deathRoom.rooms[r] = true end
      end
    end
  end
  return d.at
end

-- THE ROOMS OF A DEATH (part 4): the room we died in; every room where an attack hit us in the HIT_BEFORE s before it (the
-- attack record, basher/001 ataxiaBasher_noteAttackHit, keyed by the game's room number); and the room the last panic of this
-- ripple fled (009 ataxiaTemp.mnemPanicFrom). The death of 2026-12-15 11:56:25 came in a dead end one room from the four robed
-- dwarves that had hit us (69024): the room of the death alone missed the killers. A set: { [room number] = true }.
function ataxia_deathRooms(d)
  local t, out = temp(), {}
  if type(d) ~= "table" then return out end
  local at = tonumber(d.at) or now()
  if tonumber(d.room) then out[tonumber(d.room)] = true end
  if type(t.attackHits) == "table" then
    for _, h in ipairs(t.attackHits) do
      local last, room = tonumber(type(h) == "table" and h.last), tonumber(type(h) == "table" and h.room)
      if last and room and last <= at + 0.5 and at - last <= HIT_BEFORE then out[room] = true end
    end
  end
  -- The panic only within HIT_BEFORE s of the death, as a hit (review of 0103825a4: an old panic of the ripple counted at any age).
  local pf, pat = t.mnemPanicFrom, tonumber(type(t.mnemPanicFrom) == "table" and t.mnemPanicFrom.at)
  if type(pf) == "table" and tonumber(pf.num) and (d.ripple == nil or pf.ripple == d.ripple)
     and pat and pat <= at + 0.5 and at - pat <= HIT_BEFORE then
    out[tonumber(pf.num)] = true
  end
  return out
end

local function roomsText(set)
  local list = {}
  for r in pairs(set or {}) do list[#list + 1] = r end
  table.sort(list)
  for i, r in ipairs(list) do list[i] = tostring(r) end
  return table.concat(list, ", ")
end

local function wayBack()
  local M = ataxia and ataxia.mnemosyne
  local MAP = M and M.map
  if not (MAP and M._inboundDir and MAP.OPPOSITE) then return nil end
  local ok, dir = pcall(M._inboundDir)
  dir = ok and dir and MAP.normDir and MAP.normDir(dir)
  return dir and MAP.OPPOSITE[dir] or nil
end

-- Must this attack wait? Returns the reason, or nil. The attack round asks (basher/001 ataxiaBasher_assembleAttack), below the
-- flee, the shield, the escapes and the rescues, so those go on. Judged once for each room of the death (d.judged; 2026-12-21: one
-- denizen in the room next door used up the hold of the room that killed us), at the first attack in it:
-- after that the fight is the player's. The second value is true in the round in which a wait ends (the round asks twice): that
-- round attacks, with no DIAGNOSE before it.
function ataxia_deathRoomHold()
  local t = temp()
  local d = t.deathRoom
  local at, rip = now(), ripple()
  if not d then return nil end
  if d.done then return nil end
  -- With the setting on (part 4) the hold covers every room of the death (ataxia_deathRooms), for WIDE_MEMORY s: the second
  -- death of 2026-12-15 walked back into the killers' room 143 s after the first, the room next to the death room.
  local wide = type(d.rooms) == "table" and ataxia_afterDeathOn() -- turned off: the hold is the old one at once (review of 0103825a4)
  if not inTower() or at - d.at >= (wide and WIDE_MEMORY or ROOM_MEMORY) or (rip and d.ripple and rip ~= d.ripple) then
    t.deathRoom = nil -- the next ripple can use the same room numbers
    return nil
  end
  local here = roomNow()
  d.judged = d.judged or {}
  for r, k in pairs(d.judged) do
    if r ~= here then
      k.listFrom = nil
      if k.heldAt then k.done = true end -- the player left: the hold did its work
    end
  end
  if here == nil or not (here == d.room or (wide and d.rooms[here])) then return nil end
  local j = d.judged[here] or {}
  d.judged[here] = j
  if j.done then return nil, j.overAt ~= nil and at - j.overAt < SAME_ROUND end
  local M = ataxia and ataxia.mnemosyne
  -- The explorer's escape ladder decides, and its attack is the first one here: turned off later, the fight goes on.
  if M and M.explore and M.explore.on == true then j.done = true; return nil end
  if j.heldAt then
    if at - j.heldAt < ROOM_HOLD then return "the room of your death: the first attack waits so that you can leave" end
    j.done, j.overAt = true, at
    return nil, true
  end
  -- Until the room's Char.Items.List is stamped with this room, the denizens are those of the room we left (update_stuff/003
  -- stamps the list's room; on a move the List comes just BEFORE the Room.Info, and the Room.Info claims it, 2026-12-21).
  -- Not S._roomListFresh (009): it waits 2 s, and its wait is the hit and run's own state.
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  if t.denizensRoom ~= nil and tonumber(t.denizensRoom) ~= here then -- here: the room of the death, or (part 4) another of its rooms
    if not j.listFrom then
      j.listFrom = at
      tempTimer(LIST_WAIT + 0.05, function()
        if t.deathRoom == d and not d.done and not j.done and not j.heldAt and ataxiaBasher_requeueNow then ataxiaBasher_requeueNow("no list came") end
      end)
    end
    if at - j.listFrom < LIST_WAIT then return "the room of your death: its denizen list is not here yet" end
    j.done, j.overAt = true, at -- no list in time: attack, and no hold in the middle of that fight
    return nil, true
  end
  local n = M and M._denizenCount and M._denizenCount() or 0
  -- 4 robed dwarves killed us on 2026-12-15 (11:58:59): with the setting on, one denizen is enough.
  if n < (wide and 1 or ROOM_LEAST) then j.done = true; return nil end
  j.heldAt = at
  local back = wayBack()
  local where = here == d.room and "you died here" or "you were hit here or fled from here before your death"
  if ataxia_boxEcho then
    ataxia_boxEcho("DEATH ROOM - " .. n .. " DENIZENS - " .. (back and ("GO BACK " .. back) or "LEAVE"), "red")
  end
  if leviEcho then
    leviEcho("bash", string.format("<indian_red>DEATH ROOM<reset>: %s %d s ago, and %d denizens are here. %s "
      .. "Your first attack waits %d s at most, so that you have the balance to leave; the bash key attacks now.",
      where, at - d.at, n, back and ("The way back is " .. back .. ".") or "The way back is not known.", ROOM_HOLD))
  end
  record("bash", "hold", string.format("the death room hold: room %s (%s), %d denizens, %d s after the death",
    tostring(here), where, n, at - d.at))
  -- A quiet room sends no prompt: ask for the round when the hold ends.
  tempTimer(ROOM_HOLD + 0.05, function()
    if t.deathRoom == d and not d.done and not j.done and ataxiaBasher_requeueNow then ataxiaBasher_requeueNow("the death room hold ended") end
  end)
  return "the room of your death: the first attack waits so that you can leave"
end

-- The bash key, pressed while the hold is on: the player decided to fight.
function ataxia_deathRoomRelease()
  local d = temp().deathRoom
  local j = d and not d.done and d.judged and d.judged[roomNow() or false]
  if not (j and j.heldAt and not j.done) then return false end
  j.done, j.overAt = true, now()
  return true
end

-- ----------------------------------------------------------------------------------------------------------------------
-- 4. After a death, a pause, then the sweep comes back (setting `mnem explore afterdeath`, on by default)
-- ----------------------------------------------------------------------------------------------------------------------

local restartCheck
local function restartLater()
  local t = temp()
  if t.afterDeathSweepT then pcall(killTimer, t.afterDeathSweepT) end
  t.afterDeathSweepT = tempTimer(RESTART_STEP, function() temp().afterDeathSweepT = nil; restartCheck() end)
end

-- Healed enough to sweep: the swarm's own end of a recovery (009 S._recoverHealed: recoverAt, 95%, cured, no bleed hold), or,
-- without the swarm, 95% and no affliction. False comes with what holds us.
-- A HIDDEN AFFLICTION ALONE: WE ASK (2026-12-24). After a death the explorer and the basher are off, so nobody sent the DIAGNOSE that ends such a hold.
-- OURS, 2026-12-23 13:43:28.190: "You are confused as to the effects of the venom." 2 ms after the rebirth, then 300 s at full health and `the sweep does
-- not start again`; it went on by hand at 13:52:08, 6 min 38 s after the end of the pause. The one such rebirth of 7 in the raw records.
local NOT_HEALED = "health under the recovery's line, bleeding or mana"
local function healed()
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and S._recoverHealed then
    local ok, yes = pcall(S._recoverHealed)
    if ok and yes == true then return true end
    local bar = tonumber(S.recoverTarget) or S._cfg and tonumber(S._cfg().recoverAt) or 95 -- the health line of S._recoverHealed
    -- Not while we bleed: the bleeding holds us too, so no answer lets us go (009 S._mayReturn asks the same).
    if S._askHidden and not (S._bleedWords and S._bleedWords() ~= "") then pcall(S._askHidden, "the sweep after the death", bar, true) end
    local affs = S._blockingAffs and S._blockingAffs() or {}
    return false, affs[1] and "not cured: " .. table.concat(affs, ", ") or NOT_HEALED
  end
  local hp, max = health(), tonumber(ataxia.vitals and ataxia.vitals.maxhp) or 0
  local aff = next(ataxia.afflictions or {})
  if aff ~= nil then return false, "not cured: " .. tostring(aff) end
  return max > 0 and hp * 100 / max >= 95, NOT_HEALED
end

-- A fight goes on here (review of 0103825a4): `M.exploreOn()` mid-fight forces the basher's settings and resets the tactics. Denizens
-- in the room, a hit taken in this room, or an attack round of ours (ataxia_afterDeathNoteSend) in the last FIGHT_QUIET s. The reason,
-- or nil.
local function fighting()
  local M = ataxia.mnemosyne
  local n = M and M._denizenCount and tonumber(M._denizenCount()) or 0
  if n > 0 then return n .. " denizen" .. (n == 1 and "" or "s") .. " in the room" end
  local t, here, at = temp(), roomNow(), now()
  local h = t.afterDeathHit
  if type(h) == "table" and h.room == here and at - h.at >= 0 and at - h.at < FIGHT_QUIET then
    return "a hit here " .. FIGHT_QUIET .. " s ago or less"
  end
  local sent = tonumber(t.afterDeathAttackAt)
  if sent and at - sent >= 0 and at - sent < FIGHT_QUIET then return "an attack of ours " .. FIGHT_QUIET .. " s ago or less" end
  return nil
end

-- Every `Health lost:` line (trigger 351), with the basher on or off: after a death the basher is off, and a fight by hand fills no attack
-- record (basher/001 ataxiaBasher_recordIncoming returns with the basher off).
function ataxia_afterDeathNoteHit()
  temp().afterDeathHit = { at = now(), room = roomNow() }
end

-- Every send (sysDataSendRequest, below): an attack round of the basher is `queue addclearfull <queue> ...` (basher/001, the bash key too).
function ataxia_afterDeathNoteSend(cmd)
  if type(cmd) == "string" and cmd:lower():find("^%s*queue%s+addclearfull%s") then temp().afterDeathAttackAt = now() end
end

local function manaPct()
  local mp, max = tonumber(ataxia.vitals and ataxia.vitals.mp), tonumber(ataxia.vitals and ataxia.vitals.maxmp)
  if not (mp and max and max > 0) then return nil end
  return mp * 100 / max
end

-- Was the ripple's known boss the only denizen there, and the killer? The game can send an empty room list before the slain line (5 of 13 deaths,
-- 7 to 66 ms, OURS), so an empty list asks when the boss last stood alone with us (009 S._noteBoss).
local ALONE_MEMORY = 5
local function bossAlone(killer)
  local M = ataxia.mnemosyne
  local S = M and M.swarm
  if not (S and S._kindsHere and S._isBoss) or not S._isBoss(killer) then return false end
  local n, at = #S._kindsHere(), tonumber(temp().mnemBossAloneAt)
  if n == 0 then return at ~= nil and now() - at >= 0 and now() - at <= ALONE_MEMORY end
  return n == 1 and S._bossHere() == true
end

-- 008 M.exploreOnDeath, when the explorer was on at the death (it stops the sweep right after). Returns true when the restart
-- waits, else false and the reason. One echo when it starts to wait, one when it ends.
function ataxia_afterDeathWatch(killer)
  if not ataxia_afterDeathOn() then return false, "the setting is off (mnem explore afterdeath)" end
  if not inTower() then return false, "not in the tower" end
  local t = temp()
  t.afterDeathHit, t.afterDeathAttackAt = nil, nil -- the fight that killed us is not a fight after the rebirth
  local pause = ataxia_afterDeathPause()
  local boss = tonumber(ataxia.settings.mnemAfterDeathPause) == nil and bossAlone(killer)
  if boss then pause = math.min(pause, PAUSE_BOSS) end
  -- `max`: how long we wait to be ready. The looks below (LOOK_MORE x LOOK_WAIT) come on top of it.
  t.afterDeathSweep = { at = now(), ripple = ripple(), killer = killer, pause = pause, max = pause + RESTART_GATES, looks = 0,
    more = boss and 0 or sanctioned() and 1 or LOOK_MORE, boss = boss or nil }
  record("explore", "wait", "after the death the sweep starts again " .. pause .. " s after the rebirth, when we are healed and cured (at most "
    .. t.afterDeathSweep.max .. " s)")
  if leviEcho then
    leviEcho("bash", "<cyan>after the death<reset>: the sweep starts again " .. pause .. " s after the rebirth, when you are healed and "
      .. "cured (at most " .. t.afterDeathSweep.max .. " s)" .. (boss and "; the boss alone killed you, and he heals while we wait" or "") .. "; the rooms of the death come last. `mnem explore afterdeath off` stops this.")
  end
  restartLater()
  return true
end

-- The rooms of the death wait like a room that panicked us twice (008 M._panicHeld): every other door and backtrack first.
-- Returns their numbers as a text.
local function holdRoomsLast()
  local t = temp()
  local d = t.deathRoom
  local rooms = (d and type(d.rooms) == "table") and d.rooms or ((d and d.room) and { [d.room] = true }) or {}
  -- The two lava crossings of the ripple were spent on the way to the death: the new sweep starts on the first side again.
  if type(t.mnemLavaCross) == "table" then t.mnemLavaCross = { n = 0, glanced = t.mnemLavaCross.glanced } end
  if type(t.mnemPanicRooms) ~= "table" then t.mnemPanicRooms = {} end
  for r in pairs(rooms) do t.mnemPanicRooms[r] = math.max(tonumber(t.mnemPanicRooms[r]) or 0, 2) end
  -- Under dementia those numbers are inventions: the map's own cell of the death is the one that the sweep asks for.
  local MAP = ataxia.mnemosyne and ataxia.mnemosyne.map
  local l = MAP and MAP.drActive and MAP.drActive() and MAP.drLeft
  if l and now() - l.at < WIDE_MEMORY then
    t.mnemPanicRooms[l.key] = math.max(tonumber(t.mnemPanicRooms[l.key]) or 0, 2)
    return "the map's cell " .. tostring(l.key):gsub("^dr:", "")
  end
  return roomsText(rooms)
end

local function pauseLeft(w)
  return w.reborn and math.max(0, math.ceil(w.reborn + w.pause - now())) or w.pause
end

-- `mnem status` and `mnem explore status`: what waits now, or nil.
function ataxia_afterDeathWaits()
  local w = temp().afterDeathSweep
  if not w then return nil end
  return (w.waiting or "not reborn yet") .. (w.reborn and pauseLeft(w) > 0 and ("; the pause has " .. pauseLeft(w) .. " s left") or "")
end

-- `mnem explore off` (008 M.exploreOff) while the restart waits. Returns true when there was one.
function ataxia_afterDeathCancel()
  local t = temp()
  if not t.afterDeathSweep then return false end
  if t.afterDeathSweep.reborn then holdRoomsLast() end -- for a sweep that he starts later in this ripple
  t.afterDeathSweep = nil
  if t.afterDeathSweepT then pcall(killTimer, t.afterDeathSweepT); t.afterDeathSweepT = nil end
  record("explore", "no restart", "after the death: mnem explore off")
  return true
end

-- 008 M.exploreOnDeath with the explorer off: a death while the restart waits. The pause and the time limit start again.
function ataxia_afterDeathAgain()
  local t = temp()
  local w = t.afterDeathSweep
  if not (w and w.reborn) then return false end -- another signal of the same death
  w.at, w.looks = now(), 0
  w.reborn, w.room, w.waiting, w.look, w.nextLook, w.below, w.blank, w.offFrom = nil, nil, nil, nil, nil, nil, nil, nil
  record("explore", "wait", "a second death in the pause: the pause starts again after this rebirth")
  return true
end

-- Did we leave the rebirth's room? Under dementia the room's number is a new one at each look (005), so it proves nothing then:
-- the room is taken again, also at the first check after the cure and at the first change after that (the true number comes with the next look). A walk out
-- by hand is not seen in that time.
local function movedAway(w)
  local MAP = ataxia.mnemosyne and ataxia.mnemosyne.map
  local dr = MAP ~= nil and MAP.drActive ~= nil and MAP.drActive() == true
  if dr or w.dr == true then w.room, w.dr = roomNow(), dr or "cured"; return false end
  if roomNow() == w.room then return false end
  if w.dr then w.room, w.dr = roomNow(), nil; return false end
  return true
end

-- The end of the pause: GLANCE DOWN from the rebirth's room into the ripple's start room (it works from there, OURS, 2026-12-14
-- 10:39:25). Denizens stood in that room at many of our returns. Returns what we wait for, or nil: go.
local function lookBelow(w)
  local M = ataxia.mnemosyne
  local at = now()
  if w.nextLook and at < w.nextLook then return w.below .. " in the room below: looking again in " .. math.ceil(w.nextLook - at) .. " s" end
  if not (M and M._glanceStart and M._glanceAble and M._glanceAble()) then w.below = nil; return nil end
  local l = w.look
  if not l or at - l.at > LOOK_OLD then
    -- Off balance or equilibrium a glance shows nothing (008 GLANCE_DEFER_MAX): wait for them, a few seconds at most.
    if M._balEqUp and not M._balEqUp() then
      w.offFrom = w.offFrom or at
      if at - w.offFrom < LOOK_BALANCE then return "balance or equilibrium for the look at the room below" end
    end
    w.offFrom = nil
    l = { at = at }
    w.look, w.nextLook, w.below = l, nil, nil
    -- 008 M._glanceResolve calls this with the count, or nil when the glance gave nothing. A deadly room is noted for the step down and its row (M._deadlyStep).
    M._glanceStart("down", function(ahead)
      l.done, l.n = true, ahead and tonumber(ahead.n) or nil
      l.deadly = M._deadlyAhead and M._deadlyAhead(M.explore.glance)
    end)
  end
  if not l.done and at - l.at < LOOK_ANSWER then return "the glance at the room below" end
  if not l.n and not w.blank then -- no answer: once more, then we go
    w.blank, w.look = true, nil
    return "a second glance at the room below"
  end
  if not l.n or l.n < 1 then return nil end
  w.below = l.n .. " denizen" .. (l.n == 1 and "" or "s") .. (l.deadly and " (" .. l.deadly .. "% of your health in 10 s)" or "")
  if w.looks >= w.more then return nil end
  w.looks, w.look, w.nextLook = w.looks + 1, nil, at + LOOK_WAIT
  record("explore", "wait", "after the death: " .. w.below .. " in the room below; look " .. w.looks .. " of " .. w.more)
  if leviEcho then
    leviEcho("bash", "<yellow>after the death<reset>: " .. w.below .. " in the room below; waiting " .. LOOK_WAIT .. " s more ("
      .. w.looks .. " of " .. w.more .. " at most).")
  end
  return w.below .. " in the room below"
end

-- Returns true when it started the sweep, else false and the reason (nil when it waits on).
function restartCheck()
  local t = temp()
  local w = t.afterDeathSweep
  if not w then return false, "no restart waits" end
  local M = ataxia.mnemosyne
  local run = M and M.run
  local why, quiet
  if not ataxia_afterDeathOn() then why = "the setting was turned off"
  elseif not inTower() then why, quiet = "we left the tower", true
  elseif run and run.paused then why = "the climb is paused (WADE STILL)"
  elseif M and M.explore and M.explore.on then
    why, quiet = "the sweep is on again", true
    if health() > 0 then holdRoomsLast() end -- started by hand in the pause: the rooms of the death still come last
  elseif w.ripple and ripple() and ripple() ~= w.ripple then why = "a new ripple"
  elseif now() - w.at > w.max + w.looks * LOOK_WAIT then
    why = "not ready in " .. (w.max + w.looks * LOOK_WAIT) .. " s (" .. (w.waiting or "not reborn") .. ")"
  else
    local wait
    if health() <= 0 or t.rebornFrom or t.mnemLeftTimer or not roomNow() then wait = "not reborn yet" -- or the rebirth's own check still runs
    elseif w.room == nil then
      w.room = roomNow() -- the rebirth's room: "Wading the Mnemosyne", one exit down into the ripple's start room
      w.reborn = now()
      movedAway(w) -- notes a dementia that is on us now
      wait = "reborn: waiting to heal"
      if w.pause > 0 and leviEcho then
        leviEcho("bash", "<cyan>after the death<reset>: pausing " .. w.pause .. " s here, " .. (w.boss and "for our defences. "
          or "so that the denizens can go back and stop chasing. ") .. "No denizen has come into this room in our logs. `mnem explore on` goes at once.")
      end
    elseif movedAway(w) then why = "you moved: the sweep stays off"
    elseif paused() then wait = "curing is paused"
    else
      local fight = fighting()
      local mp = manaPct()
      local fit, held
      if not fight then fit, held = healed() end
      if fight then wait = "a fight: " .. fight
      elseif not fit then wait = held
      elseif not mp then wait = "mana is not known yet" -- an unknown mana is not a full one
      elseif mp < MANA_BAR then wait = string.format("mana %d%% under %d%%", mp, MANA_BAR)
      elseif pauseLeft(w) > 0 then wait = "the denizens go back"
      else wait = lookBelow(w) end
    end
    if wait then w.waiting = wait; restartLater(); return nil, wait end
  end
  t.afterDeathSweep = nil
  if why then
    record("explore", "no restart", "after the death: " .. why)
    if leviEcho and not quiet then leviEcho("bash", "<grey>after the death<reset>: the sweep does not start again: " .. why .. ".") end
    return false, why
  end
  local held = holdRoomsLast()
  record("explore", "restart", string.format("after the death: reborn, healed and cured, %d s after the rebirth; the sweep starts again%s%s",
    math.floor(now() - w.reborn), w.below and ("; " .. w.below .. " still in the room below") or ((w.look and w.look.n == 0) and "; the room below is empty" or "; the room below was not seen"),
    held ~= "" and ("; the rooms of the death come last: " .. held) or ""))
  if leviEcho then
    leviEcho("bash", "<green>after the death<reset>: healed and cured, the sweep starts again"
      .. (w.below and ("; " .. w.below .. " still in the room below") or "")
      .. (held ~= "" and ("; the rooms of the death come last (" .. held .. ")") or "") .. ".")
  end
  if M and M.exploreOn then M.exploreOn() end
  return true
end

-- Our attack rounds, for the fight gate of part 4. A send in a pcall: a fault here must never stop a send.
temp()
if ataxiaTemp.afterDeathSendH then pcall(killAnonymousEventHandler, ataxiaTemp.afterDeathSendH) end
ataxiaTemp.afterDeathSendH = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) pcall(ataxia_afterDeathNoteSend, cmd) end)

-- Out of the tower: no room and no signal of this climb stays.
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.afterDeathLeftH then pcall(killAnonymousEventHandler, ataxiaTemp.afterDeathLeftH) end
ataxiaTemp.afterDeathLeftH = registerAnonymousEventHandler("mnemosyne left", function()
  local t = temp()
  t.deathRoom, t.deathSignal, t.mnemDiedRipple = nil, nil, nil -- the next climb has the same ripple numbers
  t.afterDeathHit, t.afterDeathAttackAt = nil, nil -- the fight gate's stamps are of this climb only
  t.mnemPanicFrom = nil -- 009's panic record: no room of this climb stays (review of 0103825a4)
  if t.afterDeathSweep then t.afterDeathSweep = nil; record("explore", "no restart", "after the death: we left the tower") end
end)
