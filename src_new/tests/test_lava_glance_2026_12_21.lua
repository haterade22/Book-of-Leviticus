-- test_lava_glance_2026_12_21.lua -- the look into the lava (008 M._lavaLookTick and its helpers).
-- The maintainer, live, 2026-12-21: "right now we are searching for the last mob in all of the rooms, but we know it is in the lava
-- room and we have to go and kill it ... we can go next to the lava room and GLANCE in that direction and confirm".
-- The rooms, their numbers and doors and the glanced prose are from our raw wade record of that day (11:35 to 11:39); the grid is that
-- ripple's, smaller. The REAL map (005), explorer (008), swarm (009), basher (001, 003) and trigger 064 run. The world below answers
-- each `setalias lvmove` + `queue addclear free lvmove` and each `glance`, on a clock of its own.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, sent, said, timers, rows, timerId = 90000, {}, {}, {}, {}, 0
local onSend
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = { at = clock, c = tostring(c) }; if onSend then onSend(tostring(c)) end end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = { sys = sys, action = action, why = tostring(why) } end
tempTimer = function(t, fn) timerId = timerId + 1; timers[timerId] = { at = clock + t, fn = fn }; return timerId end
killTimer = function(id) if id then timers[id] = nil end return true end
tempRegexTrigger = function() return 1 end
killTrigger = function() return true end
selectString = function() return 1 end
setBold, fg, deselect, resetFormat = function() end, function() end, function() end, function() end
function get_Battlerage() end
mnemSingleMinded, mnemHaemophiliac, mnemConvocation, mnemDeathsDemise = false, false, false, false
gmcp = { Room = { Info = { num = 100, details = {} } }, Char = { Vitals = { hp = "27465", maxhp = "27465", bal = "1", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";", reporting = {} }, vitals = { hpp = 100, hp = 27465, maxhp = 27465, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
bashStats = {}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local SKELETON = "Clutching two rusty rapiers is an accursed skeleton."

local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "misc_scripts/038_Own_Items.lua", "basher/001_Bashing_Functions.lua",
                       "basher/003_Bash_Stats_Functions.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua",
                       "mnemosyne/009_Swarm_Tactics.lua" }) do dofile(SCR .. p) end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  M._cfg = function() return { swarm = { enabled = true, threshold = 3 } } end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  -- The world: the mob stands in one room (nil: nowhere). A room with it is a fight; the test says how it ends.
  local ROOMS = {
    [69193] = { south = 65961, west = 65912 }, [65912] = { east = 69193 },
    [65961] = { north = 69193, southwest = 64939 }, -- the lava
    [64939] = { northeast = 65961, southwest = 64783 }, [64783] = { northeast = 64939, northwest = 41619 },
    [41619] = { east = 64786, southeast = 64783 }, [64786] = { southeast = 64895, southwest = 41454, west = 41619 },
    [41454] = { northeast = 64786 }, [64895] = { northwest = 64786 },
  }
  local LAVA = 65961
  local LAVA2 = 68776 -- only in the world of section 7
  local LONG = { n = "north", s = "south", e = "east", w = "west", ne = "northeast", nw = "northwest", se = "southeast", sw = "southwest" }
  local mob, mute, glances, visits, alias, dry, mobProse -- mobProse: a function, what the glance says of the mob (nil: the skeleton); dry: the same rooms, and 65961 is an ordinary one
  M._roomHasDenizens = function() return mob ~= nil and mob == MAP.current end
  M._denizenCount = function() return M._roomHasDenizens() and 1 or 0 end

  local function saidCount(frag)
    local n = 0
    for _, c in ipairs(said) do if c:find(frag, 1, true) then n = n + 1 end end
    return n
  end
  local function trigger(path, text)
    local l, m = line, matches
    line, matches = text, { text }
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/" .. path)
    line, matches = l, m
  end
  local noNumber = {} -- [room] = { direction = true }: a door that only the prose names, so its room has no number (section 7)
  local function arrive(num, dir)
    local exits = {}
    for d, to in pairs(ROOMS[num]) do exits[d] = (noNumber[num] or {})[d] and 0 or to end
    MAP.onRoom(num, "Room " .. num .. ".", exits, dir)
    visits[#visits + 1] = { at = clock, room = num }
    M._onExploreRoom()
    if (num == LAVA or num == LAVA2) and not dry then
      trigger("mnemosyne/064_Lava.lua", "You splash into boiling lava!") -- seen live 2026-12-21 11:35:19.896
      ataxia.vitals.hpp = 65
      tempTimer(1, function() ataxia.vitals.hpp = 100 end) -- the sip and the potash (11:35:20.057)
    end
  end
  local function answer(c)
    alias = c:match("^setalias lvmove stand/(%a+)$") or alias
    if c == "queue addclear free lvmove" then
      local d, from = LONG[alias], MAP.current
      tempTimer(0.1, function() if MAP.current == from and ROOMS[from][d] then arrive(ROOMS[from][d], d) end end)
    end
    local g = c:match("^glance (%a+)$")
    if g then
      glances[#glances + 1] = { at = clock, from = MAP.current, dir = g }
      if mute then return end
      local to = ROOMS[MAP.current][g]
      tempTimer(0.05, function()
        M._onExploreRoom() -- the game sends Room.Info for our own room with each glance (11:35:19.532)
        MAP.onGlance(g)
        M.onGlanceLine("Glancing to the " .. g .. ", you see:")
        M.onGlanceLine("Dark stretch of corridor. (indoors)")
        local molten = (to == LAVA or to == LAVA2) and not dry
        local prose = (molten and "Molten lava bubbles and churns." or "") .. (mob == to and (" " .. (mobProse and mobProse() or SKELETON)) or "")
        if prose ~= "" then M.onGlanceLine(prose) end
        if molten then M.onLavaSeen() end
        local ex = {}
        for d in pairs(ROOMS[to]) do ex[d] = true end
        M._onGlanceExits(g, ex)
        MAP._glanceSkip = nil
      end)
    end
  end
  -- Run the clock to `t` seconds from now, or until `stop()`.
  local function run(t, stop)
    local limit = clock + t
    for _ = 1, 5000 do
      if stop and stop() then return true end
      local best
      for i, x in pairs(timers) do
        if x.at <= limit and (not best or x.at < timers[best].at or (x.at == timers[best].at and i < best)) then best = i end
      end
      if not best then clock = limit; return false end
      local x = timers[best]
      timers[best] = nil
      clock = math.max(clock, x.at)
      x.fn()
    end
    error("the world does not come to rest: a loop with no time in it")
  end
  -- Every room was walked once, the lava too; we stand in 64895 with the grid swept.
  local WALK = { { 69193 }, { 65912, "west" }, { 69193, "east" }, { 65961, "south" }, { 64939, "southwest" }, { 64783, "southwest" },
                 { 41619, "northwest" }, { 64786, "east" }, { 41454, "southwest" }, { 64786, "northeast" }, { 64895, "southeast" } }
  local function swept(mobAt, noLava, walk)
    dry, mobProse = noLava, nil
    onSend = nil
    S.onRipple(); MAP.reset(); M.onRippleReset()
    M.run = { ripple = 49 }
    ataxiaTemp, timers, rows, visits, glances, mob, mute, alias = {}, {}, {}, {}, {}, nil, false, nil
    ataxia.vitals = { hpp = 100, hp = 27465, maxhp = 27465, bleed = 0 }
    ataxia.afflictions, ataxia.defences, ataxia.settings.reporting = {}, {}, {}
    gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
    M.explore.on = false
    for _, w in ipairs(walk or WALK) do
      arrive(w[1], w[2]); clock = clock + 1
    end
    for i in pairs(timers) do timers[i] = nil end
    for _, k in ipairs({ "escapeMode", "swarmHold", "mnemLavaAt", "mnemLavaRoom", "mnemLavaPlan", "mnemStep", "lavaTickSeen" }) do ataxiaTemp[k] = nil end
    ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
    ataxia.vitals.hpp = 100
    S.state = "idle"
    M.explore.on, M.explore.moving, M.explore.tacticalMove, M.explore.settling = true, false, false, false
    M.explore.pausedAtBoon, M.explore.sweptPause, M.explore._sweptTries = false, nil, nil
    M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue, M.explore.glance, M.explore.failed = false, 0, nil, nil, {}
    M.explore.fightingRoom, M.explore._retriedFailed = nil, nil
    clock = clock + 30
    sent, said, rows, visits, glances, mob, onSend = {}, {}, {}, {}, {}, mobAt, answer
  end
  local function inLava() local n = 0; for _, v in ipairs(visits) do if v.room == LAVA then n = n + 1 end end return n end

  describe("1. the grid is swept: the lava room is looked into before the other rooms", function()
    it("walks by the lava-free route to the nearest door, glances, and names what stands there", function()
      swept(LAVA)
      M._exploreTick()
      expect(run(20, function() return #glances > 0 end)).toBeTrue()
      expect(glances[1].from).toBe(64939)
      expect(glances[1].dir).toBe("northeast")
      expect(#visits).toBe(4) -- 64786, 41619, 64783, 64939: no other room
      expect(saidCount("going to 64939 to look into lava room 65961 (ne of 64939)")).toBe(1)
      run(1)
      expect(saidCount("1 denizen (" .. SKELETON .. ") in lava room 65961 (ne of 64939). Not stepping in")).toBe(1)
      expect(saidCount("entering and passing through")).toBe(0)
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
      expect(rows[#rows].action).toBe("look")
    end)
    it("a glance of the sweep that showed denizens in lava is remembered for the ripple, and forgotten with it", function()
      swept(nil)
      MAP.current = 69193
      mob = LAVA
      M._glanceStart("s")
      run(0.06)
      local _, s = next(M._lavaLookState().seen)
      expect(s and s.n).toBe(1)
      expect(saidCount("<white>1<reset> denizen ahead")).toBe(1) -- the sweep's own echo stays
      expect(ataxiaTemp.mnemLavaPlan ~= nil).toBeTrue()
      M.onRippleReset()
      expect(ataxiaTemp.mnemLavaLook).toBeNil()
    end)
    it("the look down after a death (023): the real block goes to its function, not to the lava look; nothing is echoed or planned", function()
      swept(nil)
      MAP.current = 69193
      local real = send
      send = function() end
      for _, o in ipairs({ { prose = nil, n = 0 }, { prose = "There are 2 lava wyrms here.", n = 2 }, { silent = true } }) do
        local calls, got = 0, nil
        M._glanceStart("down", function(a) calls, got = calls + 1, a end)
        if not o.silent then -- 2026-12-14 10:39:25.198, from the rebirth's room
          MAP.onGlance("down")
          M.onGlanceLine("Glancing to the down, you see:")
          M.onGlanceLine("Before the blood geyser. (indoors)")
          if o.prose then M.onGlanceLine(o.prose) end
          MAP.onExitsLine("You see a single exit leading south.")
        end
        run(1.2)
        expect(calls).toBe(1)
        expect(got and got.n).toBe(o.n)
      end
      send = real
      expect(saidCount("ahead")).toBe(0)
      expect(saidCount("moving anyway")).toBe(0)
      expect(ataxiaTemp.mnemLavaPlan).toBeNil()
    end)
    it("a ripple with no lava patrols as before", function()
      swept(nil, true)
      M._exploreTick()
      run(3)
      expect(#glances).toBe(0)
      expect(#visits > 1).toBeTrue()
    end)
  end)

  describe("2. it stands in the lava: we wait beside the door", function()
    it("a glance every 4 s, no step into the lava; it comes out to us and is fought here", function()
      swept(LAVA)
      M._exploreTick()
      run(20, function() return #glances > 0 end)
      local t0 = clock
      run(18)
      expect(#glances >= 4 and #glances <= 6).toBeTrue()
      expect(inLava()).toBe(0)
      expect(MAP.current).toBe(64939)
      expect(saidCount("Not stepping in")).toBe(1) -- one echo, not one for each glance
      mob = 64939
      M._scheduleTick(0.05)
      run(1)
      expect(M.explore.fightingRoom).toBe(64939)
      expect(clock - t0 < 20).toBeTrue()
    end)
    it("45 s and it is still there: said once, then the other rooms, then another look", function()
      swept(LAVA)
      M._exploreTick()
      run(20, function() return #glances > 0 end)
      run(44)
      expect(saidCount("still in lava room 65961")).toBe(0)
      expect(#visits).toBe(4)
      run(1.5)
      expect(saidCount("still in lava room 65961 (ne of 64939) after 45 s")).toBe(1)
      local n = #glances
      expect(run(60, function() return #glances > n end)).toBeTrue()
      expect(#visits > 8).toBeTrue()
      expect(inLava()).toBe(0)
    end)
    it("at most six waits a ripple, and the whole hunt ends in the pause", function()
      swept(LAVA)
      M._exploreTick()
      local n = 0
      mobProse = function() n = n + 1; return "An accursed skeleton number " .. math.floor(n / 3) .. " stands here." end -- it changes: no wait is skipped as the same
      run(2500)
      expect(saidCount("Not stepping in")).toBe(6)
      expect(saidCount("after 45 s")).toBe(6) -- each of the six ran its 45 s: none was cut off by the cap
      expect(M.explore.sweptPause ~= nil and M.explore.sweptPause.held).toBeTrue()
      local n = #sent
      run(300)
      expect(#sent).toBe(n)
    end)
    it("a fight ends the watch and what we knew of the lava", function()
      swept(LAVA)
      M._exploreTick()
      run(20, function() return ataxiaTemp.mnemLavaLook.watch ~= nil end)
      mob = MAP.current
      M._exploreTick()
      expect(ataxiaTemp.mnemLavaLook.watch).toBeNil()
      expect(next(ataxiaTemp.mnemLavaLook.seen)).toBeNil()
    end)
  end)

  describe("3. the lava is empty", function()
    it("said, and the rooms beside the lava come first in the patrol", function()
      swept(nil)
      M._exploreTick()
      run(20, function() return saidCount("is empty") > 0 end)
      expect(saidCount("lava room 65961 (ne of 64939) is empty; patrolling, the rooms beside the lava first.")).toBe(1)
      M._nextPatrolStep()
      expect(M._besideLava(M.explore.patrolQueue[1]) or M.explore.patrolQueue[1] == 64783).toBeTrue() -- the nearest room
      MAP.current, M.explore.patrolQueue = 64895, nil
      M._nextPatrolStep()
      expect(M.explore.patrolQueue[1]).toBe(64939) -- beside the lava; 41454 is the lowest number
    end)
    it("seen in it, gone from it, no lava-free room left in the queue: the crossing goes, to the room behind (11:39:24)", function()
      swept(LAVA)
      M._exploreTick()
      run(20, function() return ataxiaTemp.mnemLavaLook.watch ~= nil end)
      mob = 69193
      local t0 = clock
      expect(run(90, function() return M.explore.fightingRoom == 69193 end)).toBeTrue()
      expect(saidCount("it walked out after")).toBe(1)
      expect(inLava()).toBe(1)
      expect(clock - t0 < 40).toBeTrue() -- the live hunt took 98 s from the patrol to here; the loop of the rooms first
    end)
    it("never seen in it: the whole loop first, one more look, then the crossing", function()
      swept(nil)
      M._exploreTick()
      run(200, function() return inLava() > 0 end)
      expect(#glances).toBe(2)
      expect(inLava()).toBe(1)
      local seen = {}
      for _, v in ipairs(visits) do seen[v.room] = true end
      expect(seen[41454] and seen[64895]).toBeTrue()
    end)
    it("a crossing with a longer walk to its door is not lost to the next loop of the patrol", function()
      swept(nil)
      M._exploreTick()
      run(200, function() return saidCount("no lava-free step is left") > 0 end)
      local from = #visits
      run(200, function() return inLava() > 0 end)
      expect(#visits - from <= 5).toBeTrue()
    end)
  end)

  describe("4. a look that cannot be made", function()
    it("no answer twice: said, and the patrol goes on", function()
      swept(LAVA)
      mute = true
      M._exploreTick()
      run(30, function() return saidCount("gave nothing 2 times") > 0 end)
      expect(#glances).toBe(2)
      expect(saidCount("is empty")).toBe(0) -- silence is not an empty room
      local n = #visits
      run(5)
      expect(#visits > n).toBeTrue()
    end)
    it("blind without mindseye, or the glance switched off: one echo, and the patrol", function()
      for _, how in ipairs({ "blind", "off" }) do
        swept(LAVA)
        if how == "blind" then ataxia.defences = { blindness = true } else ataxia.settings.reporting.glance = false end
        M._exploreTick()
        run(10)
        expect(#glances).toBe(0)
        expect(saidCount("no look into lava room 65961")).toBe(1)
        expect(#visits > 3).toBeTrue()
      end
    end)
    it("off balance the glance waits, as the sweep's does", function()
      swept(LAVA)
      MAP.current = 64939
      gmcp.Char.Vitals.bal = "0"
      M._exploreTick()
      run(1)
      expect(#glances).toBe(0)
      gmcp.Char.Vitals.bal = "1"
      run(1)
      expect(#glances).toBe(1)
    end)
    it("something moves us during the glance: it is dropped, and the look starts again from there", function()
      swept(LAVA)
      M._exploreTick()
      mute = true
      run(20, function() return #glances > 0 end)
      mute = false
      arrive(64783, "southwest")
      expect(run(5, function() return #glances > 1 end)).toBeTrue()
      expect(glances[2].from).toBe(64939)
    end)
  end)

  describe("5. the re-patrol after the pause walks its loop", function()
    it("more than the one step it took live (11:35:58 to 11:35:59)", function()
      swept(nil, true)
      M._exploreTick()
      expect(run(200, function() return M.explore.sweptPause ~= nil end)).toBeTrue()
      local n = #visits
      run(31)
      expect(run(100, function() return M.explore.sweptPause ~= nil end)).toBeTrue()
      expect(#visits - n >= 6).toBeTrue()
    end)
    it("and it looks into the lava again before its first step", function()
      swept(nil)
      M._exploreTick()
      expect(run(300, function() return M.explore.sweptPause ~= nil end)).toBeTrue()
      local n, v = #glances, #visits
      expect(run(40, function() return #glances > n end)).toBeTrue()
      expect(#visits).toBe(v)
    end)
  end)
  describe("6. the review of 122e002a", function()
    it("1. seen in the lava, then out to a room NOT beside it: no early crossing; the loop finds it", function()
      swept(LAVA)
      M._exploreTick()
      run(20, function() return ataxiaTemp.mnemLavaLook.watch ~= nil end)
      mob = 64895
      expect(run(80, function() return M.explore.fightingRoom == 64895 end)).toBeTrue()
      expect(inLava()).toBe(0)
      expect(saidCount("crossing 1/")).toBe(0)
    end)
    it("1. the gate: the burn of a splash 6 s ago is a wait, a lava room under our feet is never", function()
      swept(nil)
      MAP.current = 64939
      ataxiaTemp.mnemLavaAt = clock
      ataxia.vitals.hpp = 100
      local ok1, why1, _, never1 = M._lavaCrossGate()
      expect(ok1).toBeFalse()
      expect(never1).toBeNil()
      clock = clock + 7
      local _, why2 = M._lavaCrossGate()
      expect(why2 ~= "we stand in lava").toBeTrue()
    end)
    it("2. a fight and a crossing clear `ended` and `stepped`: the far side patrols at once", function()
      swept(nil)
      MAP.current = 64939
      local k = M._lavaLookState()
      k.ended, k.stepped = true, true
      M._lavaLookFought()
      expect(k.ended).toBeNil()
      expect(k.stepped).toBeNil()
      k.ended, k.stepped = true, true
      expect(M._lavaCrossTick(true)).toBe("moved")
      expect(inLava() >= 0).toBeTrue()
      expect(k.ended).toBeNil()
      expect(k.stepped).toBeNil()
    end)
    it("3. the last look of a re-patrol is not cut off by the cap: its glance goes out, and no pause before it", function()
      swept(LAVA)
      MAP.current = 64939
      M._lavaCrossState().n = 2 -- no crossing is left to ask
      M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue = true, 4, {}
      M._lavaLookState().ended = true
      M._exploreTick()
      expect(M.explore.sweptPause).toBeNil()
      expect(run(5, function() return #glances > 0 end)).toBeTrue()
      run(1)
      expect(M.explore.sweptPause).toBeNil()
      expect(M._lavaLookState().watch ~= nil).toBeTrue()
    end)
    it("4. seven denizens in the lava: not waited for, said with the reason, the patrol goes on", function()
      swept(LAVA)
      mobProse = function() return "There are 7 giant centipedes here." end
      M._exploreTick()
      run(20, function() return #glances > 0 end)
      run(2)
      expect(saidCount("Not stepping in")).toBe(0)
      expect(saidCount("a crowd of 7")).toBe(1)
      expect(M._lavaLookState().watch).toBeNil()
      local n = #visits
      run(10)
      expect(#visits > n).toBeTrue()
    end)
    it("4. two greater elementals in the lava: the same", function()
      swept(LAVA)
      mobProse = function() return "There are 2 greater fire elementals here." end
      M._exploreTick()
      run(20, function() return #glances > 0 end)
      run(2)
      expect(saidCount("Not stepping in")).toBe(0)
      expect(saidCount("2 greater elementals")).toBe(1)
    end)
    it("5. the same words and the same count after a whole wait: the next look does not wait for them again", function()
      swept(LAVA)
      M._exploreTick()
      run(20, function() return #glances > 0 end)
      run(50)
      expect(saidCount("after 45 s")).toBe(1)
      run(400)
      expect(saidCount("Not stepping in")).toBe(1)
      expect(saidCount("the same as after the wait")).toBeGreaterThan(0)
    end)
  end)

  -- A real ripple starts in the room of the rebirth, which has only a way down: no cell of the grid can be counted from it, so the map counts from the room that we
  -- stand in. Until v4.7.859 a lava room was named by its cell, so its name changed with each step. The worlds above start in a room of the grid and never showed it.
  describe("7. a ripple that starts in the holding room (v4.7.860)", function()
    local function fromAbove(second)
      ROOMS[72000] = { down = 69193 }
      ROOMS[64895] = { northwest = 64786, east = second and LAVA2 or nil }
      ROOMS[LAVA2] = second and { west = 64895 } or nil
      local w = { { 72000 } }
      for i, s in ipairs(WALK) do w[#w + 1] = { s[1], i == 1 and "down" or s[2] } end
      if second then w[#w + 1] = { LAVA2, "east" }; w[#w + 1] = { 64895, "west" } end
      swept(nil, nil, w)
    end
    local function below() ROOMS[72000], ROOMS[LAVA2], ROOMS[64895], noNumber = nil, nil, { northwest = 64786 }, {} end
    it("the way to one lava room is said once, not at each step (live 2026-12-23 12:18:27)", function()
      fromAbove(false)
      M._exploreTick()
      expect(run(20, function() return #glances > 0 end)).toBeTrue()
      expect(#visits).toBe(4)
      expect(saidCount("to look into lava room 65961")).toBe(1)
      below()
    end)
    it("two lava rooms: one look into each, then the other rooms", function()
      fromAbove(true)
      M._exploreTick()
      expect(run(30, function() return #glances > 1 end)).toBeTrue()
      expect(glances[1].from).toBe(64895)
      expect(glances[2].from).toBe(64939)
      run(0.5)
      local n = #visits
      expect(run(30, function() return visits[#visits].room == 41454 end)).toBeTrue()
      expect(#glances).toBe(2)
      expect(#visits - n < 9).toBeTrue()
      expect(run(400, function() return M.explore.sweptPause ~= nil end)).toBeTrue() -- the hunt ends, as in a ripple with one
      below()
    end)
    it("a door with no number behind it: named by the door, and each is looked through once", function()
      fromAbove(true)
      for _, d in ipairs({ { 64895, "east" }, { 64939, "northeast" }, { 69193, "south" } }) do
        local r = MAP.rooms[d[1]]
        r.exits[d[2]], r.edges[d[2]] = 0, nil
        noNumber[d[1]] = { [d[2]] = true }
      end
      MAP.rooms[LAVA], MAP.rooms[LAVA2] = nil, nil
      ataxiaTemp.mnemLavaCross = { n = 2, glanced = { a = { via = 64895, dir = "east" }, b = { via = 64939, dir = "northeast" } } }
      M._exploreTick()
      expect(run(30, function() return saidCount("is empty") > 1 end)).toBeTrue() -- the patrol's first step clears `looked`
      expect(M._lavaLookState().looked["64895:east"]).toBeTrue()
      expect(M._lavaLookState().looked["64939:northeast"]).toBeTrue()
      expect(run(40, function() return visits[#visits].room == 41454 end)).toBeTrue()
      expect(#glances).toBe(2)
      below()
    end)
    it("the name does not depend on where we stand, also when the map is in two parts and only one of them shows the lava", function()
      fromAbove(false)
      for _, d in ipairs({ { 64939, "northeast" }, { 64939, "southwest" }, { 64783, "northeast" } }) do -- the way between the parts, and the door into the lava
        MAP.rooms[d[1]].exits[d[2]], MAP.rooms[d[1]].edges[d[2]] = 0, nil
      end
      ataxiaTemp.mnemLavaLook = nil
      for _, here in ipairs({ 64895, 64939, 69193 }) do
        MAP.current = here
        MAP.relayout()
        M._lavaSeen(64939, "northeast", 1, { "a skeleton" })
      end
      local names = {}
      for id in pairs(M._lavaLookState().seen) do names[#names + 1] = id end
      expect(table.concat(names, " ")).toBe("64939:northeast")
      below()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
