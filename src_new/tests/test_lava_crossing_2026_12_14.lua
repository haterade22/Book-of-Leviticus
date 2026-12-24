-- test_lava_crossing_2026_12_14.lua -- the lava crossing and the lava tick's rate. (The lava budget, a stay
-- in lava, was built and removed again the same day: .claude/projects/mnemosyne/07-explorer.md, "DEFERRED".)
-- The maintainer, 2026-12-14: "why did I have to MANUALLY move it through a lava room?", "do what you believe
-- is best for lava rooms that achieves completing the wade without dying", and "It is okay to stand in lava for
-- a time to accomplish an objective because we have ways to LEAVE the room when we need to!"
-- The game lines are verbatim from kb/raw/live/explorer_lava_manual_2026-12-14.txt (seen live 2026-12-14);
-- the numbers are its own: maximum health 13277, one lava tick 4646 (35%).
-- The REAL map (005), explorer (008), swarm (009), basher (001, 003) and the triggers 064 and 351 run; only the
-- world (vitals, sends, timers) is stubbed.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, sent, said, timers, ticks, rows = 90000, {}, {}, {}, {}, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = { sys = sys, action = action, why = tostring(why) } end
tempTimer = function(t, fn) timers[#timers + 1] = { t = t, fn = fn }; return #timers end
killTimer = function() return true end
selectString = function() return 1 end
setBold, fg, deselect, resetFormat = function() end, function() end, function() end, function() end
function get_Battlerage() end
gmcp = { Room = { Info = { num = 100, details = {} } },
         Char = { Vitals = { hp = "12613", maxhp = "13277", bal = "1", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 95, hp = 12613, maxhp = 13277, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {} -- fresh tables: the suite's own are not touched
bashStats = {}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function load(path)
  local okL, errL = pcall(dofile, SCR .. path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end

local function count(frag)
  local n = 0
  for _, c in ipairs(sent) do if c:find(frag, 1, true) then n = n + 1 end end
  return n
end
local function saidCount(frag)
  local n = 0
  for _, c in ipairs(said) do if c:find(frag, 1, true) then n = n + 1 end end
  return n
end
local function rowCount(frag)
  local n = 0
  for _, r in ipairs(rows) do if r.why:find(frag, 1, true) then n = n + 1 end end
  return n
end

-- Run one trigger file with `line`/`matches` set, and put the globals back.
local function runTrigger(path, text, caps)
  local realL, realM = line, matches
  line, matches = text, caps or { text }
  local okT, errT = pcall(dofile, TRG .. path)
  line, matches = realL, realM
  if not okT then error(errT, 0) end
end

local SPLASH = "You splash into boiling lava!"                              -- seen live 2026-12-14
local STRUGGLE = "You continue to struggle in the boiling grasp of the lava as it eats away at your body."
local LAVA_HIT = "Health lost: 4646 (unblockable)."                         -- seen live 2026-12-14
local KNIGHT_HIT = "Health lost: 1373 (physical cutting)."                  -- seen live 2026-12-14
local GLANCE_LAVA = "Molten lava bubbles and churns. The sun shines brightly overhead." -- seen live 2026-12-14
local GLANCE_EXITS = "You see exits leading north and east."                -- seen live 2026-12-14

local function splash() runTrigger("mnemosyne/064_Lava.lua", SPLASH) end
local function struggle() runTrigger("mnemosyne/064_Lava.lua", STRUGGLE) end
local function healthLost(text)
  local n, t = text:match("^Health lost: (%d+) %(([^)]+)%)%.?$")
  assert(n, "not a Health lost line: " .. text)
  runTrigger("351_Health_Lost_By_Type.lua", text, { text, n, t })
end

local ok, err = pcall(function()
  load("ataxia/003_Queueing_Related.lua")
  load("misc_scripts/038_Own_Items.lua")
  load("basher/001_Bashing_Functions.lua")
  load("basher/003_Bash_Stats_Functions.lua")
  load("mnemosyne/005_Ripple_Map.lua")
  load("mnemosyne/008_Explorer.lua")
  load("mnemosyne/009_Swarm_Tactics.lua")
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._scheduleTick = function(d) ticks[#ticks + 1] = d or 0.5 end
  local denizens = 0
  M._roomHasDenizens = function() return denizens > 0 end
  M._denizenCount = function() return denizens end

  local function health(pct)
    ataxia.vitals.hpp = pct
    ataxia.vitals.hp = math.floor(13277 * pct / 100)
    gmcp.Char.Vitals.hp = tostring(ataxia.vitals.hp)
  end

  local function fresh()
    S.onRipple()
    MAP.reset()
    M.onRippleReset()
    M.run = { ripple = 7 }
    ataxiaTemp = {}
    ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
    sent, said, timers, ticks, rows = {}, {}, {}, {}, {}
    clock = 90000
    denizens = 0
    gmcp.Room.Info.num = 100
    gmcp.Char.Vitals = { hp = "12613", maxhp = "13277", bal = "1", eq = "1" }
    ataxia.vitals = { hpp = 95, hp = 12613, maxhp = 13277, bleed = 0 }
    ataxia.afflictions = {}
    ataxiaBasher.enabled = true
    M.explore.on, M.explore.moving, M.explore.tacticalMove = true, false, false
    M.explore.pausedAtBoon, M.explore.sweptPause, M.explore._sweptTries = false, nil, nil
    M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue = false, 0, nil
    M.explore.glance, M.explore.failed = nil, {}
    M.explore.lavaRooms, M.explore.lavaEdges = {}, {}
    M.explore.fightingRoom = nil
    ataxia.settings.reporting = { glance = false }
    S.state = "idle"
  end

  -- The quiet state after a lava room was walked: back in the clean room, nothing in flight, the log empty.
  local function settle()
    if M._explMoveT then M._explMoveT = nil end
    M.explore.moving, M.explore.tacticalMove = false, false
    ataxiaTemp.escapeMode, ataxiaTemp.swarmHold = nil, nil
    ataxiaTemp.mnemLavaAt, ataxiaTemp.mnemLavaLeaving, ataxiaTemp.mnemLavaStay = nil, nil, nil
    ataxiaTemp.mnemLavaPlan, ataxiaTemp.mnemStep, ataxiaTemp.lavaTickSeen = nil, nil, nil
    ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
    S.state = "idle"
    sent, said, timers, ticks, rows = {}, {}, {}, {}, {}
  end

  -- The map of the incident, small: 100 is clean; its south door leads into lava room 200, which we walked
  -- into once (the real splash) and left again; 200 has the exits north (back) and `onward`.
  --   onward = { east = 300 }: an unswept room behind the lava.
  local function lavaSouth(onward)
    fresh()
    MAP.onRoom(100, "Echoes of tall oaks.", { south = 200 }, nil)
    local exits = { north = 100 }
    for d, n in pairs(onward or { east = 300 }) do exits[d] = n end
    MAP.onRoom(200, "Echoes of tall oaks.", exits, "south")
    splash()                                        -- the real M.onLava marks room 200 and the edge 100 south
    clock = clock + 1
    MAP.onRoom(100, "Echoes of tall oaks.", { south = 200 }, "north")
    clock = clock + 30
    settle()
  end

  describe("1. the crossing: one step into one known lava room, when no lava-free step is left", function()
    it("the real splash marked the room and the door", function()
      lavaSouth()
      expect(M.roomIsLava(200)).toBeTrue()
      expect(M.edgeIsLava(100, "south")).toBeTrue()
      expect(M._stepRefusal(100, "south") ~= nil).toBeTrue()
    end)

    it("at 95% and cured it takes the step, hands the onward door to the lava exit, and says so once", function()
      lavaSouth()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan.room).toBe(100)
      expect(ataxiaTemp.mnemLavaPlan.dir).toBe("south")
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("east")
      expect(M._lavaCrossState().n).toBe(1)
      expect(saidCount("crossing 1/2 through lava room 200 (s of 100): in by s, out by e")).toBe(1)
      expect(rowCount("crossing 1/2 through lava room 200")).toBe(1)
      expect(M.explore.sweptPause).toBeNil()
    end)

    it("the lava exit that was there before takes the planned door on the splash, and spends the plan", function()
      lavaSouth({ east = 300, west = 400 })
      M._exploreTick()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300, west = 400 }, "south")
      sent, said = {}, {}
      splash()
      expect(saidCount("LAVA as glanced<reset> -- passing through by the planned door.")).toBe(1)
      expect(count("setalias lvmove stand/e")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
    end)

    it("unswept rooms behind the lava come before the patrol of the rooms we have seen", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      MAP.onRoom(101, "Echoes of tall oaks.", { south = 100 }, "north")
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, "south")
      settle()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)      -- into the crossing, not north on patrol
      expect(count("setalias lvmove stand/n")).toBe(0)
      expect(M.explore.hunting).toBeFalse()
    end)

    it("from another room it walks to the door first, by the lava-free route, and counts nothing yet", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      MAP.onRoom(101, "Echoes of tall oaks.", { south = 100 }, "north")
      settle()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)      -- 101 -> 100
      expect(M._lavaCrossState().n).toBe(0)
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
      expect(saidCount("going to 100 to cross lava room 200 (s of 100)")).toBe(1)
    end)
  end)

  describe("2. the gate before the step", function()
    it("at 80% nothing is sent; it waits with one echo and one row, and goes at 92%", function()
      lavaSouth()
      health(80)
      for _ = 1, 4 do M._exploreTick(); clock = clock + 1.5 end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("the crossing through lava room 200 (s of 100) waits: health 80% is under 90%")).toBe(1)
      expect(rowCount("waits: health 80% is under 90%")).toBe(1)
      expect(ticks[#ticks]).toBe(1.5)
      expect(M.explore.sweptPause).toBeNil()
      health(92)
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)
    end)

    it("the health needed is the escape line + one lava tick + 5%, never under 90%", function()
      lavaSouth()
      expect(S.escapeLine()).toBe(35)
      expect((M._lavaCrossNeed())).toBe(90)                 -- 35 + 35 (no hit seen: 35% of the maximum) + 5 = 75
      ataxiaTemp.lavaTickSeen = 4646
      expect((M._lavaCrossNeed())).toBe(90)                 -- 35 + 35 + 5 = 75
      ataxiaTemp.lavaTickSeen = nil
      gmcp.Char.Vitals.maxhp = "8457"                       -- our Serpent's pool at a start: the fixed 5890 asked 110%, "never"
      expect((M._lavaCrossNeed())).toBe(90)
      ataxiaTemp.lavaTickSeen, gmcp.Char.Vitals.maxhp = 5890, "10939"
      expect((M._lavaCrossNeed())).toBe(94)                 -- 35 + 54 + 5
      ataxia.vitals.hpp = 92
      M._exploreTick()
      expect(count("lvmove")).toBe(0)
      expect(saidCount("health 92% is under 94%")).toBe(1)
      ataxia.vitals.bleed = 99                              -- under the clot line, so no wait: its next tick comes with us
      expect((M._lavaCrossNeed())).toBe(95)                 -- + 99 of 10939 = 1
      ataxia.vitals.bleed = 0
      local realLine = S.escapeLine                         -- a raised line: the estimate asks what a real hit asks, 100 and not 101 ("never")
      S.escapeLine = function() return 60 end
      ataxiaTemp.lavaTickSeen, gmcp.Char.Vitals.maxhp = nil, "27474"
      local guess = M._lavaCrossNeed()
      ataxiaTemp.lavaTickSeen = 9614
      local real = M._lavaCrossNeed()
      S.escapeLine = realLine
      expect(guess).toBe(100)
      expect(real).toBe(100)
    end)

    it("an affliction, a bleed of 30 and hidden health each hold the step at full health", function()
      lavaSouth()
      health(100)
      ataxia.afflictions = { paralysis = true }
      M._exploreTick()
      expect(count("lvmove")).toBe(0)
      expect(saidCount("waits: not cured (paralysis)")).toBe(1)
      lavaSouth()
      health(100)
      ataxia.vitals.bleed = 30
      local okG, whyG = M._lavaCrossGate()
      expect(okG).toBeFalse()
      expect(whyG).toBe("bleeding 30")
      ataxia.vitals.bleed = 0
      local realHidden = ataxia_healthHidden
      ataxia_healthHidden = function() return "Bravado" end
      local okH, whyH = M._lavaCrossGate()
      ataxia_healthHidden = realHidden
      expect(okH).toBeFalse()
      expect(whyH).toBe("our health is hidden (Bravado)")
      expect((M._lavaCrossGate())).toBeTrue()
    end)

    it("60 s without the gate: refused for the ripple with ONE echo, and the sweep pauses as before", function()
      lavaSouth()
      health(80)
      for _ = 1, 39 do M._exploreTick(); clock = clock + 1.5 end       -- 57 s
      expect(saidCount("not crossing")).toBe(0)
      expect(M.explore.sweptPause).toBeNil()
      for _ = 1, 4 do M._exploreTick(); clock = clock + 1.5 end
      expect(saidCount("not crossing lava room 200 (s of 100) this ripple: health 80% is under 90%")).toBe(1)
      expect(saidCount("for 60 s")).toBe(1)
      expect(rowCount("not crossing lava room 200")).toBe(1)
      expect(M.explore.sweptPause ~= nil).toBeTrue()
      expect(count("lvmove")).toBe(0)
      health(100)                                            -- healed later: the refusal stands for the ripple
      for _ = 1, 3 do M._exploreTick(); clock = clock + 1.5 end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("not crossing")).toBe(1)
      M.onRippleReset()                                      -- a new ripple forgets it
      expect(ataxiaTemp.mnemLavaCross).toBeNil()
    end)

    it("a fight in between starts the 60 s again", function()
      lavaSouth()
      health(80)
      for _ = 1, 30 do M._exploreTick(); clock = clock + 1.5 end       -- 45 s of waiting
      denizens = 1
      clock = clock + 20                                     -- a fight; the tick returns above the crossing
      M._exploreTick()
      denizens = 0
      M.explore.fightingRoom = nil
      M._exploreTick()
      expect(saidCount("not crossing")).toBe(0)
      expect(M._lavaCrossState().wait.at).toBe(clock)
    end)
  end)

  describe("3. never two lava rooms in a row, and at most two crossings a ripple", function()
    it("an onward door into known lava: refused once, with the room and the reason; nothing sent", function()
      lavaSouth()
      M.explore.lavaRooms[300] = { at = clock, cur = 300, ripple = 7, why = "splashed in" }
      for _ = 1, 3 do M._exploreTick(); clock = clock + 1.5 end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("not crossing lava room 200 (s of 100) this ripple: two lava rooms in a row (its door e leads into lava too)")).toBe(1)
      expect(M.explore.sweptPause ~= nil).toBeTrue()
    end)

    it("with a second, clean onward door it crosses by that one", function()
      lavaSouth({ east = 300, west = 400 })
      M.explore.lavaRooms[300] = { at = clock, cur = 300, ripple = 7, why = "splashed in" }
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("west")
    end)

    it("after two crossings: not a third, said once", function()
      lavaSouth()
      M._lavaCrossState().n = 2
      for _ = 1, 3 do M._exploreTick(); clock = clock + 1.5 end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("not crossing lava room 200 (s of 100) this ripple: 2 crossings this ripple already")).toBe(1)
    end)

    it("the same crossing sent again before we splashed is not counted twice", function()
      lavaSouth()
      M._exploreTick()
      expect(M._lavaCrossState().n).toBe(1)
      M.explore.moving = false                               -- the step was lost; the tick decides again
      clock = clock + 2
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(2)
      expect(M._lavaCrossState().n).toBe(1)
    end)
  end)

  describe("4. the patrol: rooms that only a crossing reaches, before it pauses", function()
    it("a visited room behind the lava, nothing else to patrol: it crosses", function()
      lavaSouth()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      MAP.onRoom(300, "Echoes of tall oaks.", { west = 200 }, "east")
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "west")
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200 }, "north")
      settle()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("east")
      expect(saidCount("rooms no lava-free route reaches")).toBe(1)
    end)
  end)

  describe("5. a door the glance showed as lava goes through the same gate", function()
    local function glancedLava(pct)
      fresh()
      ataxia.settings.reporting = { glance = true }
      MAP.onRoom(100, "Echoes of tall oaks.", { west = 0 }, nil)
      health(pct)
      M._exploreTick()                                       -- sends the glance
      MAP.onGlance("west")                                   -- "Glancing to the west, you see:"
      runTrigger("mnemosyne/090_Lava_Seen.lua", GLANCE_LAVA)
      MAP.onExitsLine(GLANCE_EXITS)
    end

    it("the trigger file of the glanced lava line exists and calls M.onLavaSeen", function()
      glancedLava(95)
      expect(M.explore.glance.lava).toBeTrue()
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("north")
    end)

    it("at 65% (09:09:48 in the raw file) it does not walk in; at 91% it does", function()
      glancedLava(65)
      sent = {}
      for _ = 1, 3 do M._exploreTick(); clock = clock + 1.5 end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("waits: health 65% is under 90%")).toBe(1)
      health(91)
      M._exploreTick()
      expect(count("setalias lvmove stand/w")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("north")
      expect(M._lavaCrossState().n).toBe(1)
    end)

    it("refused after 60 s: the door is a lava edge from then on, and the sweep does not pick it again", function()
      glancedLava(65)
      sent = {}
      for _ = 1, 45 do M._exploreTick(); clock = clock + 1.5 end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("not crossing")).toBe(1)
      expect(M.edgeIsLava(100, "west")).toBeTrue()
      expect(M.explore.lavaEdges[100].west.why).toBe("glanced")
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
      expect(M._nextExploreStep()).toBeNil()
    end)
  end)

  describe("6. a re-send of a step into lava asks the gate too", function()
    it("the move timeout's retry at 60% is not sent; at 95% it is", function()
      lavaSouth()
      health(60)
      M.explore.moving, M.explore.fromRoom, M.explore.fromDir = true, 100, "s"
      M._exploreMove("s", true)
      expect(count("lvmove")).toBe(0)
      expect(M.explore.moving).toBeFalse()
      expect(saidCount("not moving s: it leads into lava and health 60% is under 90%")).toBe(1)
      health(95)
      M._exploreMove("s", true)
      expect(count("setalias lvmove stand/s")).toBe(1)
    end)

    it("a step that leads into no lava is sent at any health", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      health(20)
      M._exploreMove("n")
      expect(count("setalias lvmove stand/n")).toBe(1)
    end)
  end)

  describe("7. our own lava tick is no DYING FAST in the room after the lava", function()
    -- 09:09:44 the splash and "Health lost: 4646 (unblockable)."; 09:09:48, in the clean room:
    -- "DYING FAST (65%) -- retreating to recover -> e", back into the lava.
    -- `pct`: our health after the tick. `net`: the drop as the vitals feed saw it on the splash prompt.
    local function afterLava(pct, net)
      lavaSouth()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      splash()
      healthLost(LAVA_HIT)
      health(pct)
      ataxiaBasher_recordDamage(net or 4646)
      clock = clock + 1
      MAP.onRoom(300, "Echoes of tall oaks.", { west = 200 }, "east")
      clock = clock + 2
    end

    it("ONE splash, and health above the escape line + one more tick: lava-only; the tick is measured", function()
      afterLava(80)                                          -- 10621 > 35% of 13277 (4647) + 4646
      expect(ataxiaTemp.lavaTickSeen).toBe(4646)
      expect(ataxiaBasher_lavaOnlyRate()).toBeTrue()
      expect(ataxiaBasher_isDamageRateExtreme()).toBeFalse()
      expect(S._dyingFast()).toBeFalse()
    end)

    -- WHERE THE RULE DECIDES. At 13277 / 4646 the alarm of one tick fires at 9292 health or less (1549 a second,
    -- 6 s) and the rule holds only above 9293: it changes nothing there. It decides where one tick is more than
    -- the escape line's share of the pool: the pool of the first capture (2026-08-11), 10939, tick 5890.
    it("the first capture's pool (10939, tick 5890), healed to 95% after the tick: no alarm from the tick alone", function()
      lavaSouth()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      gmcp.Char.Vitals.maxhp = "10939"
      ataxia.vitals = { hpp = 95, hp = 10392, maxhp = 10939, bleed = 0 }   -- 10392 > 35% (3829) + 5890
      splash()
      healthLost("Health lost: 5890 (unblockable).")         -- 07-explorer.md, "Boiling lava", captured 2026-08-11
      ataxiaBasher_recordDamage(5890)
      clock = clock + 3
      expect(ataxiaBasher_lavaOnlyRate()).toBeTrue()
      expect(ataxiaBasher_isDamageRateExtreme()).toBeFalse() -- 1963 a second would be 5.3 s to live
    end)

    it("health not above the escape line + one more tick (65%, the incident): the alarm stands", function()
      afterLava(65)                                          -- 8630 <= 9293
      expect(ataxiaBasher_lavaOnlyRate()).toBeFalse()
      expect(ataxiaBasher_isDamageRateExtreme()).toBeTrue()
    end)

    it("TWO splashes in the window (09:09:55 and 09:09:56) are never lava-only", function()
      lavaSouth()
      health(95)
      splash(); healthLost(LAVA_HIT)
      clock = clock + 1
      splash(); healthLost(LAVA_HIT)
      clock = clock + 1
      expect(#ataxiaBasher_incSamples).toBe(2)
      expect(ataxiaBasher_lavaOnlyRate()).toBeFalse()
      health(30)                                             -- 9292 of 13277 gone
      expect(ataxiaBasher_isDamageRateExtreme()).toBeTrue()
    end)

    it("one line of a denizen in the window keeps the alarm", function()
      afterLava(80)
      healthLost(KNIGHT_HIT)
      expect(ataxiaBasher_lavaOnlyRate()).toBeFalse()
      health(60)
      expect(ataxiaBasher_isDamageRateExtreme()).toBeTrue()
    end)

    it("an unblockable line with no splash before it keeps the alarm", function()
      lavaSouth()
      health(95)
      healthLost(LAVA_HIT)
      clock = clock + 3
      expect(ataxiaBasher_lavaOnlyRate()).toBeFalse()        -- at any health: it is not the tick of a splash
      health(65)
      expect(ataxiaBasher_isDamageRateExtreme()).toBeTrue()
    end)

    it("a struggle tick keeps the alarm: we are still in the lava", function()
      lavaSouth()
      health(65)
      struggle()
      healthLost(LAVA_HIT)
      clock = clock + 3
      expect(ataxiaBasher_lavaOnlyRate()).toBeFalse()
      expect(ataxiaBasher_isDamageRateExtreme()).toBeTrue()
    end)

    it("a heal on the splash prompt does not hide a later drop that no line explains (a bleed)", function()
      afterLava(80, 2146)                                    -- 4646 lost, 2500 healed on the same prompt
      expect(ataxiaBasher_lavaOnlyRate()).toBeTrue()
      ataxiaBasher_recordDamage(2400)                        -- 3 s after the tick; 2146 + 2400 is under 4646
      expect(ataxiaBasher_lavaOnlyRate()).toBeFalse()
    end)

    it("the measured tick is the largest of the ripple: a smaller unblockable hit does not shrink it", function()
      lavaSouth()
      splash(); healthLost(LAVA_HIT)
      clock = clock + 10
      splash(); healthLost("Health lost: 1373 (unblockable).")   -- a denizen's line took the splash's place
      expect(ataxiaTemp.lavaTickSeen).toBe(4646)
    end)
  end)

  -- 2026-12-21 11:35:19.885 (OURS): the vitals of the splash, its text 11 ms later, the first heal 172 ms after the vitals, a bleed of
  -- 10 at +2.55 s, and then a retreat at 100% health out of the next room: the memory of DYING FAST was still running.
  describe("7b. the memory of DYING FAST that one lava tick made goes with the first heal", function()
    -- In room `num` with `n` denizens, and the game's list for it: with none the alarm does not leave (S._rateAlarmHere).
    local function stand(num, n)
      gmcp.Room.Info.num, denizens = num, n
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt, ataxiaTemp.mnemRoomEnteredAt = num, clock, clock
    end
    -- `before()`: what hit us before the splash. `healed`: our health on the first heal prompt.
    local function crossed(healed, before, after)
      lavaSouth()
      S._dyingFastAt, S._leftAt, S.pursuedAt, S.retreatSpentAt, S._retreat = nil, nil, nil, nil, nil
      S.pulls, S.noTactics = {}, {}
      stand(100, 0)
      health(95); S.onVitals()
      if before then before() end
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      stand(200, 0)
      health(60); ataxiaBasher_recordDamage(4646)            -- the vitals first: a drop that nothing explains yet
      S.onVitals()
      expect(S.dyingFastRecent()).toBeTrue()                 -- the alarm of the splash prompt
      clock = clock + 0.011
      splash(); healthLost(LAVA_HIT)
      if after then after() end
      expect(S.dyingFastRecent()).toBeFalse()                -- the way out of the lava answered it (S.escapeOn) ...
      clock = clock + 0.04
      S.onVitals()                                           -- ... and the next prompt, before the heal, stamps it again
      expect(S.dyingFastRecent()).toBeTrue()
      clock = clock + 0.121
      health(healed); S.onVitals()
    end
    local function nextRoom(pct)
      clock = clock + 2
      ataxiaBasher_recordDamage(10)                          -- the bleed
      settle()
      M.explore.fromRoom, M.explore.fromDir = 200, "east"
      MAP.onRoom(300, "Echoes of tall oaks.", { west = 200, north = 400 }, "east")
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200 }, nil)
      MAP.current = 300
      stand(300, 1)
      health(pct)
      S.onVitals()
    end

    it("healed: no memory, and no escape out of the next room at 100%", function()
      crossed(98)
      expect(S._dyingFastAt).toBeNil()
      expect(S.dyingFastRecent()).toBeFalse()
      nextRoom(100)
      expect(S._dyingFast()).toBeFalse()
      expect(S.state).toBe("idle")
      expect(#sent).toBe(0)
    end)

    it("the same with the explorer off: the shared memory goes too", function()
      local real = S._enabled
      S._enabled = function() return false end
      local gate = S._panicGateWhyNot
      S._panicGateWhyNot = function() return nil end
      local okC, errC = pcall(crossed, 98)
      S._enabled, S._panicGateWhyNot = real, gate
      if not okC then error(errC, 0) end
      expect(S._dyingFastAt).toBeNil()
    end)

    it("a denizen's hit with the tick: the memory stays, and we leave", function()
      crossed(98, nil, function() healthLost(KNIGHT_HIT) end)
      expect(S.dyingFastRecent()).toBeTrue()
      nextRoom(100)
      expect(S.state == "idle").toBeFalse()
      expect(#sent > 0).toBeTrue()
    end)

    it("a denizen's hit after the last alarm, on the heal prompt: the memory stays too", function()
      crossed(60)
      clock = clock + 0.1
      healthLost(KNIGHT_HIT)
      health(98); S.onVitals()
      expect(ataxiaTemp.dyingFastReal).toBeNil()             -- no alarm saw this hit: the window itself keeps the memory
      expect(S.dyingFastRecent()).toBeTrue()
    end)

    it("health at 40% after the tick: the memory stays", function()
      crossed(40)
      expect(S.dyingFastRecent()).toBeTrue()
    end)

    it("a real DYING FAST before the lava is not forgotten, also when its hits have left the 5 s window", function()
      local realAt
      crossed(98, function()
        ataxiaBasher_recordDamage(4000); clock = clock + 1.2
        ataxiaBasher_recordDamage(4500); health(45); S.onVitals()
        expect(S._dyingFast()).toBeTrue()
        realAt = clock
        settle(); health(95)
        clock = clock + 6                                    -- the memory is 8 s, the window 5 s
      end)
      expect(S._dyingFastAt).toBe(realAt)                    -- the memory is the old alarm's again, with its own time
      S._leftAt = nil                                        -- (the way out of the lava had answered it, as before)
      expect(S.dyingFastRecent()).toBeTrue()
    end)

    it("a hit that is still in the window at the alarm, and gone at the heal, keeps the memory", function()
      crossed(60, function() ataxiaBasher_recordDamage(3000); clock = clock + 3 end)
      expect(ataxiaTemp.dyingFastReal).toBe(S._dyingFastAt)
      clock = clock + 2.5                                    -- the 3000 has left the window, the tick has not
      health(98); S.onVitals()
      expect(ataxiaBasher_lavaOnlyRate()).toBeTrue()
      expect(S.dyingFastRecent()).toBeTrue()
    end)

    it("the last second of the window is not used, and a stamp from before the tick is not the tick's", function()
      crossed(60)
      clock = clock + 4
      health(98)
      expect(ataxiaBasher_lavaOnlyRate()).toBeTrue()
      S.onVitals()
      expect(S.dyingFastRecent()).toBeTrue()
      crossed(98)
      S._dyingFastAt = clock - 3
      S.onVitals()
      expect(S._dyingFastAt).toBe(clock - 3)
    end)

    it("what counts as another cause: an old drop, a typed hit, a second tick; not the drop of this second", function()
      local function has(inc, dmg)
        ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = inc, dmg
        return ataxiaBasher_rateHasOther()
      end
      fresh()
      expect(has({}, { { clock - 0.2, 4646 } })).toBeFalse()
      expect(has({ { clock - 3, 4646, true } }, { { clock - 3.01, 4646 } })).toBeFalse()
      expect(has({}, { { clock - 1.5, 10 } })).toBeTrue()
      expect(has({ { clock, 500, false } }, {})).toBeTrue()
      expect(has({ { clock - 1, 4646, true }, { clock, 4646, true } }, {})).toBeTrue()
      expect(has({ { clock - 6, 500, false } }, { { clock - 6, 500 } })).toBeFalse()
      ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
    end)
  end)

  -- 2026-12-21 11:35:19 (OURS, room 65961): the step into the lava, the vitals of the tick (19.885), the alarm, `mountjump n` (19.886), the
  -- splash and the planned `sw` (19.896), and the game ran the first: back in the room we came from, 9,614 health for nothing.
  describe("7c. the one tick of a crossing does not turn it", function()
    local function stand(num, n)
      gmcp.Room.Info.num, denizens = num, n
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt, ataxiaTemp.mnemRoomEnteredAt = num, clock, clock
    end
    -- Into the lava room 200 with the plan of the crossing, a denizen in it, and the vitals of the tick at `pct`.
    local function intoLava(pct, before)
      lavaSouth({ east = 300 })
      S._dyingFastAt, S._leftAt, S.pursuedAt, S.retreatSpentAt, S._retreat, S._lastEmergencyAt = nil, nil, nil, nil, nil, nil
      S.pulls, S.noTactics = {}, {}
      stand(100, 0)
      health(95); S.onVitals()
      M._exploreTick()
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("east")
      clock = clock + 0.25
      if before then before() end
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      stand(200, 1)
      sent, said, rows = {}, {}, {}
      health(pct); ataxiaBasher_recordDamage(math.floor(13277 * (95 - pct) / 100))
      if pct < 90 then expect(ataxiaBasher_isDamageRateExtreme()).toBeTrue() end
    end

    it("the vitals before the splash's text: no retreat, the reason said once; the splash sends the planned door", function()
      intoLava(60)
      S.onVitals()
      expect(count("lvmove")).toBe(0)
      expect(count("cq all")).toBe(0)
      expect(S.state).toBe("idle")
      expect(saidCount("the one tick of the lava room we cross")).toBe(1)
      clock = clock + 0.011
      splash(); healthLost(LAVA_HIT)
      expect(count("setalias lvmove stand/e")).toBe(1)
      clock = clock + 0.04
      S.onVitals()                                           -- the next prompt, still in the lava, before the heal
      expect(count("setalias lvmove")).toBe(1)
      expect(count("cq all")).toBe(0)
    end)

    -- The other order (the review of v4.7.808): the splash's text first, then the vitals of its tick. The splash spends the plan.
    for _, c in ipairs({ { 100, 69 }, { 95, 64 } }) do
      it("the splash's text before the vitals, " .. c[1] .. "% to " .. c[2] .. "%: only the planned door", function()
        intoLava(c[1])
        ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
        splash(); healthLost(LAVA_HIT)
        expect(ataxiaTemp.mnemLavaPlan).toBeNil()
        clock = clock + 0.011
        health(c[2]); ataxiaBasher_recordDamage(4646)
        S.onVitals()
        clock = clock + 0.04
        S.onVitals()
        expect(count("setalias lvmove")).toBe(1)
        expect(count("setalias lvmove stand/e")).toBe(1)
        expect(count("cq all")).toBe(0)
        expect(S.state).toBe("idle")
      end)
    end

    it("the basher's own danger check waits too: no shed, no disengage, no shield", function()
      intoLava(60)
      local realDis, asked = S.disengage, 0
      S.disengage = function() asked = asked + 1; return false, "asked" end
      ataxiaBasher.inMnemosyne = true
      local okD, level = pcall(ataxiaBasher_dangerLevel)
      S.disengage = realDis
      if not okD then error(level, 0) end
      expect(level).toBe("wait")
      expect(asked).toBe(0)
      expect((S.panicFirst(60))).toBeFalse()
    end)

    it("another hit in the window, a second tick, the escape line, 3 s: each leaves as before", function()
      intoLava(60, function() healthLost(KNIGHT_HIT) end)
      expect(S.lavaStepOwns(60)).toBeFalse()
      S.onVitals()
      expect(count("lvmove") > 0).toBeTrue()

      intoLava(60)
      expect(S.lavaStepOwns(60)).toBeTrue()
      expect(S.lavaStepOwns(S.escapeLine())).toBeFalse()
      splash(); healthLost(LAVA_HIT)
      expect(S.lavaStepOwns(60)).toBeTrue()
      clock = clock + 1
      splash(); healthLost(LAVA_HIT)
      expect(S.lavaStepOwns(60)).toBeFalse()

      intoLava(60)
      expect(S.lavaStepOwns(60)).toBeTrue()
      clock = clock + 3.1
      expect(S.lavaStepOwns(60)).toBeFalse()
    end)

    -- The third review of v4.7.808: the ride home waits for our balance, and the explorer's own move (the lava's way out) writes the same alias.
    it("the lava's way out replaces a ride home that waits: the landing next door is no landing at home", function()
      local keep = { mnemHomebound, ataxiaTemp.raidoRipple, ataxiaTemp.raidoRoom, ataxiaTemp.raidoUsed }
      intoLava(60)
      mnemHomebound, ataxiaTemp.raidoRipple, ataxiaTemp.raidoRoom, ataxiaTemp.raidoUsed = true, true, 1, nil
      gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "0", "1"
      M.explore.moving = true                                -- a step of the sweep in flight
      expect(S._maybeSeclusion(20)).toBeTrue()
      expect(count("setalias lvmove stand/say ride home")).toBe(1)
      expect(M.explore.moving).toBeFalse()                   -- its timeout may not send it over the ride
      expect(ataxiaTemp.seclusionSentAt ~= nil).toBeTrue()
      clock = clock + 0.011
      splash()
      expect(count("setalias lvmove stand/e")).toBe(1)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      MAP.current = 300
      expect(S.onSeclusionRoom()).toBeFalse()
      gmcp.Char.Vitals.bal = "1"
      mnemHomebound, ataxiaTemp.raidoRipple, ataxiaTemp.raidoRoom, ataxiaTemp.raidoUsed = keep[1], keep[2], keep[3], keep[4]
    end)

    -- Live, 2026-12-23: "Health lost: 903 (physical cutting)." at 12:18:04.125 in 64787, the lava room at 12:18:05.078, and the retreat went back.
    it("a hit of the room we left does not turn the crossing, and leaves no memory of dying fast", function()
      intoLava(60, function() healthLost("Health lost: 903 (physical cutting)."); ataxiaBasher_recordDamage(903); clock = clock + 0.953 end)
      expect(ataxiaBasher_rateHasOther()).toBeTrue()
      expect(S.lavaStepOwns(60)).toBeTrue()
      S.onVitals()
      expect(count("lvmove")).toBe(0)
      expect(S._dyingFastAt).toBeNil()
      splash(); healthLost(LAVA_HIT)
      expect(count("setalias lvmove stand/e")).toBe(1)
      clock = clock + 0.5
      healthLost(KNIGHT_HIT)                                 -- a hit in the lava room itself: as before
      expect(S.lavaStepOwns(60)).toBeFalse()
    end)

    -- The review of v4.7.830: with no splash line the first look is a later alarm; the clock of the step started there, and a hit in between was "old".
    it("a hit in the lava room before the first look counts, and so do the 3 s", function()
      intoLava(60)
      ataxiaTemp.mnemRoomEnteredAt = clock
      clock = clock + 1
      healthLost(KNIGHT_HIT)
      clock = clock + 0.2
      expect(S.lavaStepOwns(60)).toBeFalse()
      intoLava(60)
      ataxiaTemp.mnemRoomEnteredAt = clock - 3.1
      expect(S.lavaStepOwns(60)).toBeFalse()
      ataxiaTemp.mnemRoomEnteredAt = nil
    end)

    it("a room that no plan led to is not the crossing's, and the next room is not either", function()
      intoLava(60)
      ataxiaTemp.mnemLavaPlan.dir = "west"
      expect(S.lavaStepOwns(60)).toBeFalse()
      intoLava(60)
      expect(S.lavaStepOwns(60)).toBeTrue()
      MAP.onRoom(300, "Echoes of tall oaks.", { west = 200 }, "east")
      expect(S.lavaStepOwns(60)).toBeFalse()
    end)
  end)

  -- 2026-12-23 12:18:05 to 12:23:14 (OURS, ripple 19): a glanced door was walked, the retreat came back, and nobody asked for the room behind it.
  describe("7c2. a glanced door that was walked belongs to the patrol's crossing", function()
    it("turned back at the splash: the next tick crosses again, 2 of 2", function()
      lavaSouth({ east = 300 })
      local st = M._lavaCrossState()
      st.glanced["100:south"], st.n = { via = 100, dir = "south" }, 1
      expect(M._lavaGlancedOpen(100, "south")).toBeFalse()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)
      expect(saidCount("crossing 2/2 through lava room 200 (s of 100): in by s, out by e")).toBe(1)
    end)
    it("a glanced door that was not walked stays with the glance", function()
      fresh()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200 }, nil)
      M._lavaCrossState().glanced["100:south"] = { via = 100, dir = "south" }
      expect(M._lavaGlancedOpen(100, "south")).toBeTrue()
      expect((M._lavaCrossFind(100, true))).toBeNil()
    end)
  end)

  -- 2026-12-21 11:35:20.044 (OURS): `mountjump n` ran, `sw` was sent 10 ms after it: the map wrote southwest.
  describe("7d. two moves in flight: the room numbers outrank the direction that was captured last", function()
    it("the game's rooms: 65961 left by n, sw captured, arrival in 69193", function()
      fresh()
      MAP.onRoom(69193, "A narrow passage", { south = 65961, west = 65912 }, nil)
      MAP.onRoom(65961, "Dark stretch of corridor", { north = 69193, southwest = 64939 }, "south")
      MAP._lastMoveDir = "sw"
      MAP.onRoom(69193, "A narrow passage", { south = 65961, west = 65912 }, "sw")
      expect(MAP._lastArrival.dir).toBe("north")
      expect(MAP.rooms[65961].edges.southwest).toBeNil()
      expect(MAP.rooms[69193].edges.northeast).toBeNil()
      expect(MAP.rooms[65961].edges.north).toBe(69193)
    end)

    it("the door we came by has no number yet, ours names that room, and the captured door names a third one", function()
      fresh()
      MAP.onRoom(500, "A", { north = 0, southwest = 600 }, nil)
      MAP.onRoom(501, "B", { south = 500 }, "sw")
      expect(MAP._lastArrival.dir).toBe("north")
    end)

    it("a captured door without a number stays the witness, also with no number anywhere", function()
      fresh()
      MAP.onRoom(500, "A", { north = 0, east = 0 }, nil)
      MAP.onRoom(501, "B", { west = 0 }, "east")
      expect(MAP._lastArrival.dir).toBe("east")
    end)
  end)

  describe("8. the review of 4f795175: lava by ANY record, and the walk to the door", function()
    -- 100 at the centre; east 101, and south of 101 the lava room 300; south of 100 the lava room 200, whose
    -- east door came from the prose (no number, 0) and leads to the cell of 300.
    local function proseNeighbour()
      fresh()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, east = 101 }, nil)
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 0 }, "south")
      splash()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, east = 101 }, "north")
      settle()
      MAP.onRoom(101, "Echoes of tall oaks.", { west = 100, south = 300 }, "east")
      MAP.onRoom(300, "Echoes of tall oaks.", { north = 101, west = 0 }, "south")
      splash()
      MAP.onRoom(101, "Echoes of tall oaks.", { west = 100, south = 300 }, "north")
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, east = 101 }, "west")
      clock = clock + 30
      settle()
    end

    it("an onward door of the prose into the cell of a known lava room: no crossing is planned", function()
      proseNeighbour()
      expect(M._exitTarget(200, "east")).toBeNil()           -- the prose gave no number
      expect(MAP.rooms[300].x).toBe(MAP.rooms[200].x + 1)
      expect(MAP.rooms[300].y).toBe(MAP.rooms[200].y)
      expect(M._lavaStep(200, "east")).toBeTrue()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(0)       -- not into 200; the patrol may walk east to 101
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
      expect(M._lavaCrossState().n).toBe(0)
      expect(saidCount("not crossing lava room 200 (s of 100) this ripple: two lava rooms in a row (its door e leads into lava too)")).toBe(1)
    end)

    it("a glanced lava room whose onward door leads to the cell of a known lava room: refused", function()
      fresh()
      MAP.onRoom(100, "Echoes of tall oaks.", { west = 0, north = 102 }, nil)
      MAP.onRoom(102, "Echoes of tall oaks.", { south = 100, west = 103 }, "north")
      MAP.onRoom(103, "Echoes of tall oaks.", { east = 102 }, "west")
      splash()                                               -- 103 is lava: north-west of 100
      MAP.onRoom(102, "Echoes of tall oaks.", { south = 100, west = 103 }, "east")
      MAP.onRoom(100, "Echoes of tall oaks.", { west = 0, north = 102 }, "south")
      clock = clock + 30
      settle()
      ataxia.settings.reporting = { glance = true }
      M._exploreTick()                                       -- the glance west
      MAP.onGlance("west")
      runTrigger("mnemosyne/090_Lava_Seen.lua", GLANCE_LAVA)
      MAP.onExitsLine(GLANCE_EXITS)                          -- north and east: the plan goes on north
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBe("north")
      sent = {}
      M._exploreTick()
      expect(count("lvmove")).toBe(0)
      expect(saidCount("two lava rooms in a row (its door n leads into lava too)")).toBe(1)
      expect(M.edgeIsLava(100, "west")).toBeTrue()
    end)

    it("the gate never opens while we stand in a lava room", function()
      lavaSouth()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      health(100)
      local okG, whyG, _, never = M._lavaCrossGate()
      expect(okG).toBeFalse()
      expect(whyG).toBe("we stand in lava")
      expect(never).toBe("never")
    end)

    it("a route to the door whose first step the sweep gave up on is no route for the crossing", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      MAP.onRoom(101, "Echoes of tall oaks.", { south = 100 }, "north")
      settle()
      M.explore.failed[101] = { south = true }               -- "wall would not yield -- giving up on this exit"
      expect(M._lavaCrossFind(101, false)).toBeNil()
      expect(M._lavaCrossTick(false)).toBeNil()              -- no walk, no "moved": the tick goes on as before
      expect(count("lvmove")).toBe(0)
      expect(saidCount("going to 100 to cross")).toBe(0)
    end)

    it("the cap is asked before the walk to the door", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      MAP.onRoom(101, "Echoes of tall oaks.", { south = 100 }, "north")
      settle()
      M._lavaCrossState().n = 2
      for _ = 1, 3 do expect(M._lavaCrossTick(false)).toBeNil() end
      expect(count("lvmove")).toBe(0)
      expect(saidCount("going to 100 to cross")).toBe(0)
      expect(saidCount("2 crossings this ripple already")).toBe(1)
    end)

    it("a wall on the crossing's door: the leap asks the gate again", function()
      lavaSouth()
      M._exploreTick()
      expect(count("setalias lvmove stand/s")).toBe(1)
      health(60)                                             -- hit while the wall held us
      sent = {}
      M.onWallBlocked()                                      -- "A wall blocks your way."
      expect(count("leap")).toBe(0)
      expect(M.explore.moving).toBeFalse()
      expect(saidCount("not leaping the wall s: it leads into lava and health 60% is under 90%")).toBe(1)
    end)

    it("a tumble in flight at the door: said once, nothing counted, bounded by the same 60 s", function()
      lavaSouth()
      local realLocked = S.moveLocked
      S.moveLocked = function() return true end
      local okT, errT = pcall(function()
        for _ = 1, 4 do M._lavaCrossTick(false); clock = clock + 1.5 end
        expect(count("lvmove")).toBe(0)
        expect(M._lavaCrossState().n).toBe(0)
        expect(saidCount("waits: a tumble is in flight (at most 60 s)")).toBe(1)
        for _ = 1, 40 do M._lavaCrossTick(false); clock = clock + 1.5 end
        expect(saidCount("this ripple: a tumble is in flight, for 60 s")).toBe(1)
      end)
      S.moveLocked = realLocked
      if not okT then error(errT, 0) end
    end)

    it("a first pick that only the grid names as lava is held, and is a lava edge from then on", function()
      proseNeighbour()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 0 }, "south")
      settle()
      ataxiaTemp.mnemLavaAt = nil
      health(60)
      expect(M.edgeIsLava(200, "east")).toBeFalse()
      M._exploreMove("e")
      expect(count("lvmove")).toBe(0)
      expect(M.edgeIsLava(200, "east")).toBeTrue()
      expect(M._stepRefusal(200, "east") ~= nil).toBeTrue()
    end)

    it("the constants are not on the saved table", function()
      expect(M._LAVA_CROSS).toBeNil()
    end)

    it("M.onLava is main's: with a denizen in the lava room it leaves at once", function()
      lavaSouth()
      MAP.onRoom(200, "Echoes of tall oaks.", { north = 100, east = 300 }, "south")
      denizens = 1
      health(95)
      sent, said = {}, {}
      splash()
      expect(count("setalias lvmove stand/e")).toBe(1)
      expect(ataxiaTemp.escapeMode).toBeTrue()
      expect(saidCount("leaving by <cyan>e<reset> immediately")).toBe(1)
      expect(saidCount("staying")).toBe(0)
    end)
  end)
  describe("9. the review of 7931f2a1: the grid's lava in the sweep's own pick and in the way out", function()
    -- 102 is clean; its east door came from the prose (0) and leads to the cell of lava room 300, whose own
    -- east door (0) leads to the cell of lava room 400. Both were entered from the row south of them.
    local function lavaRow()
      fresh()
      MAP.onRoom(102, "Echoes of tall oaks.", { east = 0, south = 110 }, nil)
      MAP.onRoom(110, "Echoes of tall oaks.", { north = 102, east = 111 }, "south")
      MAP.onRoom(111, "Echoes of tall oaks.", { west = 110, north = 300, east = 112 }, "east")
      MAP.onRoom(300, "Echoes of tall oaks.", { south = 111, west = 0, east = 0 }, "north")
      splash()
      MAP.onRoom(111, "Echoes of tall oaks.", { west = 110, north = 300, east = 112 }, "south")
      settle()
      MAP.onRoom(112, "Echoes of tall oaks.", { west = 111, north = 400 }, "east")
      MAP.onRoom(400, "Echoes of tall oaks.", { south = 112, west = 0 }, "north")
      splash()
      MAP.onRoom(112, "Echoes of tall oaks.", { west = 111, north = 400 }, "south")
      MAP.onRoom(111, "Echoes of tall oaks.", { west = 110, north = 300, east = 112 }, "west")
      MAP.onRoom(110, "Echoes of tall oaks.", { north = 102, east = 111 }, "west")
      MAP.onRoom(102, "Echoes of tall oaks.", { east = 0, south = 110 }, "north")
      clock = clock + 30
      settle()
    end

    it("at 95%, cured, no glance: the prose door into the lava cell is no ordinary step of the sweep", function()
      lavaRow()
      health(95)
      expect(M._exitTarget(102, "east")).toBeNil()
      expect(MAP.rooms[300].x).toBe(MAP.rooms[102].x + 1)
      expect(MAP.rooms[300].y).toBe(MAP.rooms[102].y)
      expect((M._lavaCrossGate())).toBeTrue()                -- the gate is open: the review's case
      expect(M._stepRefusal(102, "east")).toBe("leads into lava (its cell on the grid is lava by another record)")
      expect(M._nextExploreStep()).toBeNil()
      expect(M._realExitOut(102, "south")).toBeNil()         -- nor the wall-break's "real exit out"
      for _ = 1, 3 do M._exploreTick(); clock = clock + 1.5; M.explore.moving = false end
      expect(count("setalias lvmove stand/e")).toBe(0)       -- never east into 300 (and on into 400)
      expect(M._lavaCrossState().n).toBe(0)
      expect(saidCount("not crossing lava room 300 (e of 102) this ripple: two lava rooms in a row (its door e leads into lava too)")).toBe(1)
    end)

    it("the way out of a lava room never takes a door into a lava cell while another door exists", function()
      lavaRow()
      MAP.onRoom(110, "Echoes of tall oaks.", { north = 102, east = 111 }, "south")
      MAP.onRoom(111, "Echoes of tall oaks.", { west = 110, north = 300, east = 112 }, "east")
      MAP.onRoom(300, "Echoes of tall oaks.", { south = 111, west = 0, east = 0 }, "north")
      expect(M.edgeIsLava(300, "east")).toBeFalse()          -- by number it is no lava: main took it (sorted first)
      expect(M._lavaExit()).toBe("w")                        -- the unexplored door into the clean cell of 102
      MAP.rooms[300].exits.west = nil
      expect(M._lavaExit()).toBe("s")                        -- else back, never east into 400
      MAP.rooms[300].exits.south = nil
      expect(M._lavaExit()).toBe("e")                        -- the only door: taken, as a lava edge always was
    end)

    local function glanceTimedOut(pct)
      fresh()
      ataxia.settings.reporting = { glance = true }
      MAP.onRoom(100, "Echoes of tall oaks.", { west = 0 }, nil)
      health(pct)
      M._exploreTick()                                       -- sends the glance
      MAP.onGlance("west")
      runTrigger("mnemosyne/090_Lava_Seen.lua", GLANCE_LAVA)
      M._glanceResolve("no exits line within 1s")            -- GLANCE_TIMEOUT, before the exits line
    end

    it("a glance that saw lava and got no exits line: no step; it glances again, then refuses, said", function()
      glanceTimedOut(95)
      expect(ataxiaTemp.mnemLavaPlan.fwd).toBeNil()
      expect(M.explore.glance.exits).toBeNil()
      M._exploreTick()
      expect(count("lvmove")).toBe(0)
      expect(saidCount("gave no exits line; glancing again before any crossing")).toBe(1)
      for _ = 1, 2 do
        M._exploreTick()                                     -- the glance again
        MAP.onGlance("west")
        runTrigger("mnemosyne/090_Lava_Seen.lua", GLANCE_LAVA)
        M._glanceResolve("no exits line within 1s")
        M._exploreTick()
      end
      expect(count("glance west")).toBe(3)
      expect(count("lvmove")).toBe(0)
      expect(saidCount("this ripple: its exits are not known (the glance gave no exits line 2 times)")).toBe(1)
      expect(M.edgeIsLava(100, "west")).toBeTrue()
    end)

    it("a glanced crossing whose step was lost is the same crossing (the door has no room number)", function()
      fresh()
      ataxia.settings.reporting = { glance = true }
      MAP.onRoom(100, "Echoes of tall oaks.", { west = 0 }, nil)
      M._exploreTick()
      MAP.onGlance("west")
      runTrigger("mnemosyne/090_Lava_Seen.lua", GLANCE_LAVA)
      MAP.onExitsLine(GLANCE_EXITS)
      M._exploreTick()
      expect(count("setalias lvmove stand/w")).toBe(1)
      expect(M._lavaCrossState().n).toBe(1)
      M.explore.moving = false                               -- the queue lost the step; the tick decides again
      clock = clock + 2
      M._exploreTick()
      expect(count("setalias lvmove stand/w")).toBe(2)
      expect(M._lavaCrossState().n).toBe(1)
      -- once we did splash through that door (M.onLava's "walked in" edge), a later send is a new crossing
      M.explore.lavaEdges[100] = { west = { at = clock, cur = 500, ripple = 7, why = "walked in" } }
      M._lavaCrossState().refused = {}
      M.explore.moving = false
      clock = clock + 2
      M._lavaCrossAtDoor({ key = "100:west", via = 100, dir = "west", fwd = "north", glanced = true, steps = {} })
      expect(M._lavaCrossState().n).toBe(2)
    end)

    it("the cap before the walk knows a crossing that was made: no walk back to its door", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      MAP.onRoom(101, "Echoes of tall oaks.", { south = 100 }, "north")
      settle()
      local st = M._lavaCrossState()
      st.n = 2
      st.sent = { key = "100:south", at = clock - 10 }
      M.explore.lavaRooms[200].at = clock - 9                -- we splashed after that send: it was made
      expect(M._lavaCrossTick(false)).toBeNil()
      expect(count("lvmove")).toBe(0)
      expect(saidCount("going to 100 to cross")).toBe(0)
    end)

    it("a walk to the door that is not sent waits 60 s at most, then the crossing is refused, said", function()
      lavaSouth()
      MAP.onRoom(100, "Echoes of tall oaks.", { south = 200, north = 101 }, nil)
      MAP.onRoom(101, "Echoes of tall oaks.", { south = 100 }, "north")
      settle()
      local realLocked = S.moveLocked
      S.moveLocked = function() return true end
      local okT, errT = pcall(function()
        for _ = 1, 39 do expect(M._lavaCrossTick(false)).toBe("wait"); clock = clock + 1.5 end
        expect(saidCount("was not sent; asking again (at most 60 s)")).toBe(1)
        for _ = 1, 3 do M._lavaCrossTick(false); clock = clock + 1.5 end
        expect(saidCount("this ripple: the walk to its door was not sent for 60 s")).toBe(1)
        expect(M._lavaCrossTick(false)).toBeNil()
      end)
      S.moveLocked = realLocked
      if not okT then error(errT, 0) end
    end)

    it("the plan of a crossing goes when its step is held, and when the crossing is refused", function()
      lavaSouth()
      M._exploreTick()
      expect(ataxiaTemp.mnemLavaPlan.cross).toBeTrue()
      health(70)
      M._exploreMove("s", true)                              -- the re-send, held by the gate
      expect(count("setalias lvmove stand/s")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()

      lavaSouth()
      health(80)
      ataxiaTemp.mnemLavaPlan = { room = 100, dir = "south", fwd = "east", at = clock, cross = true }
      for _ = 1, 43 do M._exploreTick(); clock = clock + 1.5 end
      expect(saidCount("not crossing lava room 200 (s of 100) this ripple")).toBe(1)
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
