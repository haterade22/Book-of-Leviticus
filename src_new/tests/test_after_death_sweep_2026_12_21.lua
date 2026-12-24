-- test_after_death_sweep_2026_12_21.lua -- a tower death, the pause, and the sweep that WALKS again (mnemosyne/023 part 4 with 008).
-- The review of v4.7.801 found that the restarted sweep said ON and never left the rebirth's room: the test of 023 replaced
-- M.exploreOn with a counter. Here the REAL map (005), explorer (008), swarm (009), basher (001) and 023 run on a clock, in a small
-- world: 67405 is the holding room ("Wading the Mnemosyne", exit down to 68131) of 2026-12-15; the grid below it is made up, with the killers in 69024.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, said, timers, timerId, onSend = 50000, {}, {}, 0, nil
getEpoch = function() return clock end
send = function(c) if onSend then onSend(tostring(c)) end end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
leviEcho = function(_, t) said[#said + 1] = tostring(t) end
ataxia_boxEcho = nil
ataxia_isMaintainer = function() return true end
ataxia_decision = function() end
raiseEvent = function() end
local roomEvent -- 005's own Room.Info handler
registerAnonymousEventHandler = function(name, fn)
  if name == "gmcp.Room.Info" and type(fn) == "function" and debug.getinfo(fn, "S").source:find("005_Ripple_Map", 1, true) then roomEvent = fn end
  return 1
end
killAnonymousEventHandler = function() return true end
tempTimer = function(t, fn) timerId = timerId + 1; timers[timerId] = { at = clock + t, fn = fn }; return timerId end
killTimer = function(id) if id then timers[id] = nil end return true end
tempRegexTrigger = function() return 1 end
killTrigger = function() return true end
function get_Battlerage() end
mnemSingleMinded, mnemHaemophiliac, mnemConvocation, mnemDeathsDemise = false, false, false, false
gmcp = { Room = { Info = { num = 67405, details = {} } }, Char = { Vitals = { hp = "20000", maxhp = "20000", bal = "1", eq = "1" }, Defences = {}, Status = {} } }
ataxia = { settings = { separator = ";", reporting = {} }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
bashStats = {}
ataxia_paused = function() return false end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "misc_scripts/038_Own_Items.lua", "basher/001_Bashing_Functions.lua",
                       "basher/003_Bash_Stats_Functions.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua",
                       "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/023_After_Death.lua" }) do dofile(SCR .. p) end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  M._cfg = function() return { swarm = { enabled = true, threshold = 3 } } end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  local HUB, START, KILLERS = 67405, 68131, 69024
  local ROOMS = {
    [HUB] = { down = START },
    [START] = { east = KILLERS, south = 69087 },
    [KILLERS] = { west = START, north = 70000 }, [70000] = { south = KILLERS }, [69087] = { north = START, east = 69088 }, [69088] = { west = 69087 },
  }
  local LONG = { down = "down", n = "north", s = "south", e = "east", w = "west", d = "down" }
  local visits, glances, alias, beforeDeath, twice
  local pos, demented = HUB, false -- the room we really stand in; under dementia the map gets no true number
  local lavaStart = false -- the ripple's start room is boiling lava
  M._roomHasDenizens = function() return false end
  M._denizenCount = function() return 0 end

  local function exitsLine(num)
    if num == HUB then return "You see a single exit leading down." end
    local list = {}
    for d in pairs(ROOMS[num]) do list[#list + 1] = d end
    if #list == 1 then return "You see a single exit leading " .. list[1] .. "." end
    return "You see exits leading " .. table.concat(list, " and ") .. "."
  end
  local function arrive(num, dir)
    pos = num
    if demented then
      gmcp.Room.Info.num = 900000 + #visits
      MAP.drArrive({})
      if twice and num == HUB then MAP.drArrive({}) end
    else
      gmcp.Room.Info.num = num
      MAP.onRoom(num, num == HUB and "Wading the Mnemosyne." or ("Room " .. num .. "."), ROOMS[num], dir)
    end
    visits[#visits + 1] = num
    M._onExploreRoom()
    MAP.onExitsLine(exitsLine(num))
    if lavaStart and num == START then M.onLava("You splash into boiling lava!") end
  end
  local function answer(c)
    alias = c:match("^setalias lvmove stand/(%a+)$") or c:match("^setalias lvmove stand/%a+ (%a+)$") or alias
    if c == "queue addclear free lvmove" then
      local d, from = LONG[alias], pos
      tempTimer(0.1, function() if pos == from and ROOMS[from][d] then arrive(ROOMS[from][d], d) end end)
    end
    local g = c:match("^glance (%a+)$")
    if g then
      glances[#glances + 1] = g
      local from = pos
      tempTimer(0.05, function()
        if not ROOMS[from][g] then return end
        MAP.onGlance(g)
        M.onGlanceLine("Glancing to the " .. g .. ", you see:")
        M.onGlanceLine("Barren desert. (indoors)")
        local ex = {}
        for d in pairs(ROOMS[ROOMS[from][g]]) do ex[d] = true end
        M._onGlanceExits(g, ex)
        MAP._glanceSkip = nil
      end)
    end
  end
  local function run(t)
    local limit = clock + t
    for _ = 1, 20000 do
      local best
      for i, x in pairs(timers) do
        if x.at <= limit and (not best or x.at < timers[best].at or (x.at == timers[best].at and i < best)) then best = i end
      end
      if not best then clock = limit; return end
      local x = timers[best]
      timers[best] = nil
      clock = math.max(clock, x.at)
      x.fn()
    end
    error("the world does not come to rest: a loop with no time in it")
  end
  -- Down from the holding room, east into the killers; dead there; the rebirth's Room.Info; the sweep was on.
  local function dead()
    visits, glances, said, timers, alias = {}, {}, {}, {}, nil
    ataxiaTemp = {}
    ataxia.settings = { separator = ";", reporting = {} }
    ataxia.vitals = { hpp = 100, hp = 20000, maxhp = 20000, mp = 100, maxmp = 100, bleed = 0, bal = true, eq = true }
    M.explore.on = false
    S.onRipple(); MAP.reset(); M.onRippleReset()
    M.run = { ripple = 52 }
    onSend = nil
    for _, w in ipairs({ { HUB }, { START, "down" }, { KILLERS, "east" } }) do
      if demented and w[2] then MAP.drArm(w[2]) end
      arrive(w[1], w[2]); clock = clock + 1
    end
    timers = {}
    M.explore.on = true
    if beforeDeath then beforeDeath() end
    ataxia_deathConfirmed()
    M.exploreOnDeath("a robed dwarf")
    ataxia_rebornCuring(clock)
    arrive(HUB)
    visits, onSend = {}, answer
  end
  local function first(num) for i, v in ipairs(visits) do if v == num then return i end end end

  describe("a tower death, the pause, and the sweep walks again (review of v4.7.801)", function()
    it("from the holding room it goes down although that door is walked, and takes the killers' room last", function()
      dead()
      expect(M.explore.on).toBeFalse()
      run(115)
      expect(#visits).toBe(0)
      expect(M.explore.on).toBeFalse()
      run(60)
      expect(M.explore.on).toBeTrue()
      expect(glances[1]).toBe("down")
      expect(visits[1]).toBe(START)
      expect(first(69087) ~= nil and first(69088) ~= nil).toBeTrue()
      local k = first(KILLERS)
      expect(k == nil or k > first(69088)).toBeTrue()
      for _, v in ipairs(visits) do expect(v == HUB).toBeFalse() end -- never back up
    end)

    it("the way down: only from a room with no planar exit, not when the server refused it, and new ground comes first", function()
      dead()
      expect(M._nextExploreStep()).toBe("d")
      M._wallState().noExit[HUB] = { down = true }
      M.explore.failed = { [HUB] = { down = true } }
      expect(M._nextExploreStep()).toBeNil()
      M.explore.failed = {}
      arrive(START, "down")
      expect(M._nextExploreStep()).toBe("s")
      arrive(69087, "south"); arrive(69088, "east") -- a grid room with a walked `down` into lava: never taken, whatever the gate says
      local r = MAP.rooms[69088]
      r.exits.down, r.edges.down = HUB, HUB
      M.explore.lavaEdges[69088] = { down = { at = clock } }
      clock = clock + 10
      expect(M._nextExploreStep() ~= "d").toBeTrue()
    end)

    it("a start room of lava is the only way on: taken through the crossing's gate, and not under its health", function()
      lavaStart = true
      dead()
      expect(M._stepRefusal(HUB, "down"):find("lava", 1, true) ~= nil).toBeTrue()
      clock = clock + 10 -- the burn is over
      expect(M._nextExploreStep()).toBe("d")
      ataxia.vitals.hpp, ataxia.vitals.hp = 60, 12000
      expect(M._nextExploreStep()).toBeNil()
      dead()
      run(180)
      lavaStart = false
      expect(visits[1]).toBe(START)
      expect(first(69087) ~= nil).toBeTrue()
    end)

    it("between two ripples the same room says `There are no obvious exits.`: no step, and GO resumes from the pause", function()
      dead()
      ataxiaTemp.afterDeathSweep = nil
      MAP.onNoExits()
      expect(M._nextExploreStep()).toBeNil()
      M.exploreOn()
      run(5)
      expect(#visits).toBe(0)
      expect(M.explore.sweptPause ~= nil).toBeTrue()
      local resumed, real = 0, M._exploreResume
      M._exploreResume = function() resumed = resumed + 1 end
      M.exploreOnGo()
      M._exploreResume = real
      expect(resumed).toBe(1)
      MAP.onExitsLine("You see a single exit leading down.") -- the line after a rebirth
      expect(M._nextExploreStep()).toBe("d")
      M._exploreStop("test")
    end)

    it("under dementia the rebirth is the origin of the reckoning; without it the reckoning is left alone", function()
      for _, on in ipairs({ true, false }) do
        dead()
        MAP.dr.x, MAP.dr.y = 2, 1
        MAP.drForce = on
        run(4)
        MAP.drForce = nil
        expect(MAP.dr.x).toBe(on and 0 or 2)
      end
    end)

    it("under dementia the sweep goes back to the room of the death, last, also when a step died with us", function()
      for i, step in ipairs({ false, "north", "north" }) do
        demented, MAP.drForce, twice = true, true, i == 3 -- 3: the server sends the rebirth's Room.Info two times
        beforeDeath = function() if step then MAP.drArm(step) end end
        dead()
        beforeDeath, twice = nil, false
        local cells = {}
        for k in pairs(MAP.rooms) do cells[#cells + 1] = k end
        table.sort(cells)
        expect(table.concat(cells, " ")).toBe("dr:0,0 dr:1,0") -- no cell for a step that never was
        expect(MAP.rooms["dr:1,0"].exits.north).toBe(0)
        expect(MAP.rooms["dr:1,0"].edges.north).toBeNil()
        expect(MAP.rooms["dr:1,0"].exits.down).toBeNil()
        run(400)
        demented, MAP.drForce = false, nil
        expect(first(KILLERS) ~= nil and first(70000) ~= nil).toBeTrue()
        expect(first(69088) < first(KILLERS)).toBeTrue()
        expect(ataxiaTemp.mnemPanicRooms["dr:1,0"]).toBe(2)
      end
    end)

    it("under dementia a step that landed just before the death is not undone: its exits line was read", function()
      demented, MAP.drForce = true, true
      dead()
      M.explore.on = true
      S.onRipple(); MAP.reset(); M.onRippleReset()
      timers, visits, alias = {}, {}, nil
      arrive(HUB)
      clock = clock + 1; MAP.drArm("down"); arrive(START, "down")
      clock = clock + 1; MAP.drArm("east"); arrive(KILLERS, "east")
      clock = clock + 0.1
      local real = ataxia_deathJustNow
      ataxia_deathJustNow = function() return true end
      arrive(HUB)
      ataxia_deathJustNow = real
      demented, MAP.drForce = false, nil
      M._exploreStop("test")
      expect(MAP.rooms["dr:1,0"] ~= nil).toBeTrue()
      expect(MAP.rooms["dr:0,0"].edges.east).toBe("dr:1,0")
      expect(MAP.drLeft and MAP.drLeft.key).toBe("dr:1,0")
      expect(MAP.current).toBe("dr:0,0")
    end)

    -- Demented in the killers' room dr:1,0, two steps from the holding room, nothing in flight.
    local function inKillers()
      demented, MAP.drForce = true, true
      dead()
      S.onRipple(); MAP.reset(); M.onRippleReset()
      ataxiaTemp = {}
      M.explore.on, M.explore.moving = true, false
      arrive(HUB)
      clock = clock + 1; MAP.drArm("down"); arrive(START, "down")
      clock = clock + 1; MAP.drArm("east"); arrive(KILLERS, "east")
      clock = clock + 1
      timers, visits, said, alias = {}, {}, {}, nil
    end
    local function wake()
      demented, MAP.drForce = false, nil
      S.onTumbleDone(); S.reset("test")
      M._exploreStop("test")
    end
    local DEAD, HOLD = "You have slain yourself.", "You see a single exit leading down."
    local function rebirth(order) -- the events of one death, in this order
      local real, slain = ataxia_deathJustNow, false
      ataxia_deathJustNow = function() return slain end
      for _, e in ipairs(order) do
        if e == DEAD then slain = true elseif e == HOLD then MAP.onExitsLine(HOLD) else MAP.drArrive({}) end
      end
      ataxia_deathJustNow = real
    end

    it("under dementia the cell of the death is right in every order of the rebirth's lines, with a step or a fling in flight", function()
      for _, w in ipairs({
        { "room", DEAD, HOLD }, { DEAD, "room", HOLD }, { "room", DEAD, "room", HOLD }, { DEAD, HOLD, "room" },
        { "room", HOLD, DEAD, "room", HOLD },
      }) do
        for _, step in ipairs({ false, "north" }) do
          inKillers()
          if step then MAP.drArm(step) end
          rebirth(w)
          expect(MAP.current).toBe("dr:0,0")
          expect(MAP.drLeft and MAP.drLeft.key).toBe("dr:1,0")
          expect(MAP.rooms["dr:1,0"] ~= nil).toBeTrue()
          expect(MAP.rooms["dr:1,1"]).toBeNil()
          expect(MAP.rooms["dr:1,0"].edges.north).toBeNil()
          expect(MAP.rooms["dr:0,0"].edges.north).toBeNil()
          expect(MAP.rooms["dr:0,0"].edges.east).toBe("dr:1,0")
          wake()
        end
      end
      -- The hermit was flung, then we were slain: the rebirth's room was taken for the landing.
      inKillers()
      MAP.drArrive({}); MAP.drHome()
      rebirth({ "room", DEAD, HOLD })
      expect(MAP.drLeft and MAP.drLeft.key).toBe("dr:1,0")
      inKillers()
      MAP.drArrive({}); MAP.drHome()
      clock = clock + 6 -- a real landing, and a death in the next room long after
      rebirth({ "room", DEAD, HOLD })
      expect(MAP.drLeft).toBeNil()
      wake()
    end)

    it("a look in the room we flung from is no landing, also while a slain line is judged", function()
      dead()
      arrive(KILLERS, "east")
      ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionFrom, ataxiaTemp.swarmHold = clock, KILLERS, true
      ataxiaTemp.rfDeathHold = { at = clock }
      expect(S.onSeclusionRoom()).toBeFalse()
      expect(ataxiaTemp.swarmHold).toBeTrue()
      expect(ataxiaTemp.seclusionSentAt).toBe(clock)
      wake()
    end)

    it("a fling's landing while a slain line is judged ends the fling's hold, not the hold of an escape armed since", function()
      for _, later in ipairs({ false, true }) do
        dead()
        arrive(KILLERS, "east")
        ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionFrom, ataxiaTemp.swarmHold = clock, KILLERS, true
        ataxiaTemp.seclusionRoom = HUB -- only home is a landing (2026-12-24)
        S._holdT = tempTimer(8, function() end)
        ataxiaTemp.seclusionOwn = { hold = S._holdT, esc = S._escapeT }
        ataxiaTemp.rfDeathHold = { at = clock }
        if later then S._holdT = tempTimer(8, function() end) end
        MAP.current = HUB
        expect(S.onSeclusionRoom()).toBeFalse()
        expect(ataxiaTemp.swarmHold).toBe(later and true or nil)
        wake()
      end
    end)

    it("under dementia a pull of the swarm is a step: the landing ends it, and nothing is sent again", function()
      inKillers()
      local sent = {}
      onSend = function(c) sent[#sent + 1] = c; answer(c) end
      S.swarmRoom, S.funnelRoom, S.backShort, S.fwdShort, S.state = "dr:1,0", "dr:0,0", "w", "e", "pulling"
      S._tacticalGo("w", "test")
      expect(MAP._drArmed).toBe("west")
      expect(MAP.lookWouldStep()).toBeTrue()
      run(0.2)
      local at, armed, moves = MAP.current, MAP._drArmed, 0
      run(8)
      for _, c in ipairs(sent) do if c == "queue addclear free lvmove" then moves = moves + 1 end end
      onSend = nil
      local lost = table.concat(said, " "):find("move lost", 1, true)
      wake()
      expect(at).toBe("dr:0,0")
      expect(armed).toBeNil()
      expect(MAP.rooms["dr:1,0"].exits.south).toBeNil() -- the funnel room's exits are not written into the swarm room
      expect(lost).toBeNil()
      expect(visits[1]).toBe(START)
    end)

    it("under dementia a lost move of the swarm is no step, and a tumble that began still is", function()
      inKillers()
      M._tacticalArm("w"); S.onMoveFailed()
      expect(MAP._drArmed).toBeNil()
      M._tacticalArm("w"); M._disarmMove()
      expect(MAP._drArmed).toBeNil()
      S.onTumbleStart("west") -- the panic's tumble: no M._tacticalArm
      expect(MAP._drArmed).toBe("west")
      M._disarmMove() -- S.onVitals, right after the panic
      expect(MAP._drArmed).toBe("west")
      S.onTumbleCanceled()
      expect(MAP._drArmed).toBeNil()
      wake()
      inKillers()
      S.onTumbleStart("west"); ataxiaTemp.tumbleTries = S.TUMBLE_RETRIES
      S._tumbleRetry("never landed", true) -- given up: the recovery's own QL comes next
      expect(MAP._drArmed).toBeNil()
      MAP._ripple = 52
      MAP.drArm("w"); MAP.onRipple(53)
      expect(MAP._drArmed).toBeNil()
      wake()
      M._tacticalArm("w"); S.onTumbleStart("west") -- without dementia nothing is armed
      expect(MAP._drArmed).toBeNil()
      expect(MAP.lookWouldStep()).toBeFalse()
      wake()
    end)

    it("under dementia `Target is gone` looks only when no step is on its way", function()
      local sent = {}
      for i, armed in ipairs({ true, false }) do
        inKillers()
        sent[i] = 0
        onSend = function(c) if c == "ql" then sent[i] = sent[i] + 1 end end
        if armed then M._tacticalArm("w") end
        ataxiaBasher._targetGoneQL = nil
        dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/denizen_attacks_misc_lines/003_Target_Not_Here.lua")
        onSend = nil
        wake()
      end
      ataxiaBasher._targetGoneQL = nil
      expect(sent[1]).toBe(0)
      expect(sent[2]).toBe(1)
    end)

    it("under dementia the third surge that hits nothing looks only when no step is on its way", function()
      dofile(SCR .. "basher/002_Class_Bashing.lua")
      for _, armed in ipairs({ true, false }) do
        inKillers()
        local looks = 0
        onSend = function(c) if c == "ql" then looks = looks + 1 end end
        if armed then M._tacticalArm("w") end
        for _ = 1, 3 do ataxiaBasher_magiSurgeCast() end
        onSend = nil
        wake()
        expect(looks).toBe(armed and 0 or 1)
      end
    end)

    it("a dementia that ends with a step in flight leaves nothing armed for the next one", function()
      inKillers()
      M._tacticalArm("w")
      MAP.drForce, demented, MAP._wasInMnem = nil, false, true
      gmcp.Room.Info.num, gmcp.Room.Info.exits = START, ROOMS[START]
      roomEvent()
      expect(MAP.current).toBe(START)
      expect(MAP._drArmed).toBeNil()
      wake()
    end)

    it("a dementia that ended leaves two kinds of room key: the patrol goes on", function()
      dead()
      arrive(START, "down")
      MAP.rooms["dr:1,0"] = { num = "dr:1,0", visited = true, exits = { west = 0 }, edges = {} }
      MAP.rooms["dr:2,0"] = { num = "dr:2,0", visited = true, exits = { west = 0 }, edges = {} }
      -- As near as 69024: the tie compares a number with a string.
      MAP.rooms["dr:0,1"] = { num = "dr:0,1", visited = true, exits = { south = 0 }, edges = { south = START } }
      MAP.rooms[START].exits.north, MAP.rooms[START].edges.north = 0, "dr:0,1"
      M.explore.patrolQueue = nil
      expect(M._nextPatrolStep()).toBe("e") -- 69024: the numbers first
      expect(MAP.rooms[START].edges.east).toBe(KILLERS)
    end)

    it("under dementia the hermit's landing is the origin of the map too, and a slain line being judged holds the step down", function()
      for i, judged in ipairs({ false, true, false }) do -- 3: a step of the sweep was in flight when the hermit landed
        demented, MAP.drForce = true, true
        dead()
        ataxiaTemp = {}
        MAP.drArm("down"); arrive(START, "down")
        MAP.drArm("east"); arrive(KILLERS, "east")
        timers, visits, alias, MAP.drLeft = {}, {}, nil, nil -- dead() left the cell of its own death
        M.explore.on, M.explore.moving = true, false
        ataxiaTemp.seclusionSentAt = clock
        if judged then ataxiaTemp.rfDeathHold = { at = clock } end
        ataxiaTemp.swarmHold = true
        if i == 3 then clock = clock + 1; MAP.drArm("north") end
        arrive(HUB)
        local held = ataxiaTemp.swarmHold
        run(0.3)
        demented, MAP.drForce = false, nil
        M._exploreStop("test")
        expect(visits[2]).toBe(not judged and START or nil)
        expect(held).toBeNil() -- the fling's hold ends with its landing, judged or not
        if not judged then
          expect(MAP.rooms["dr:1,0"].edges.down).toBeNil()
          expect(MAP.rooms["dr:0,0"].edges.up).toBeNil()
          expect(MAP.current).toBe("dr:0,0")
          expect(MAP.rooms["dr:1,1"]).toBeNil()
          expect(MAP.rooms["dr:1,0"].edges.north).toBeNil()
          expect(MAP.rooms["dr:1,0"].exits.north).toBe(0) -- still a door to walk
          expect(MAP.drLeft).toBeNil() -- no death
        end
      end
    end)

    it("a new ripple under dementia is not seeded with the game's invented number", function()
      dead()
      MAP.drForce, MAP._ripple = true, 52
      gmcp.Room.Info.num = 912345
      MAP.onRipple(53)
      MAP.drForce = nil
      expect(MAP.rooms[912345]).toBeNil()
      expect(MAP.current).toBe("dr:0,0")
    end)

    it("a line that names `down` alone moves the reckoning only just after a death", function()
      dead()
      MAP.drForce = true
      MAP.dr.x, MAP.dr.y = 1, 0
      clock = clock + 6
      MAP.onExitsLine("You see a single exit leading down.")
      expect(MAP.dr.x).toBe(1)
      MAP.drForce = nil
    end)

    it("a step that died with us is not the way into the holding room: the room behind that door is still swept", function()
      for _, step in ipairs({ "north", "west" }) do
        beforeDeath = function() MAP._lastMoveDir = step end
        dead()
        beforeDeath = nil
        expect(MAP.rooms[KILLERS].edges.north).toBeNil()
        expect(MAP.rooms[KILLERS].edges.west).toBe(START) -- the true edge is back
        expect(MAP.rooms[HUB].edges.south).toBeNil()
        expect(MAP.rooms[HUB].edges.east).toBeNil()
        expect(MAP.rooms[HUB].edges.down).toBe(START)
        run(400)
        expect(first(70000) ~= nil).toBeTrue()
      end
    end)

    it("while a slain line is being judged no step leaves the holding room; a hold whose timer was lost does not stop the sweep", function()
      dead()
      ataxiaTemp = { rfDeathHold = { at = clock } }
      timers = {}
      M.explore.on, M.explore.moving = true, false
      M._scheduleTick(0.1)
      run(2.5)
      expect(#visits).toBe(0)
      run(5)
      expect(visits[1]).toBe(START)
      M._exploreStop("test")
    end)

    it("the only door is lava and the gate stays closed: it says why, and goes after 60 s when only the number is hidden", function()
      lavaStart = true
      local real = ataxia_healthHidden
      ataxia_healthHidden = function() return "Bravado" end
      dead()
      run(170)
      expect(#visits).toBe(0)
      local s = table.concat(said, "|")
      expect(s:find("the only door; waiting: our health is hidden", 1, true) ~= nil).toBeTrue()
      expect(s:find("nowhere left to patrol", 1, true)).toBeNil()
      run(60)
      expect(visits[1]).toBe(START)
      -- Under 90% it waits on, and still looks: the gate's own answer ends the wait.
      dead()
      run(124)
      ataxia.vitals.hpp, ataxia.vitals.hp = 60, 12000
      run(400)
      expect(#visits).toBe(0)
      ataxia.vitals.hpp, ataxia.vitals.hp = 100, 20000
      ataxia_healthHidden = real
      run(5)
      expect(visits[1]).toBe(START)
      lavaStart = false
    end)

    it("the lava crossings of the ripple are given back with the new sweep", function()
      dead()
      ataxiaTemp.mnemLavaCross = { n = 2, refused = { ["1:east"] = "2 crossings" }, glanced = { a = { via = 1, dir = "east" } } }
      run(140)
      local st = M._lavaCrossState()
      expect(st.n).toBe(0)
      expect(st.refused["1:east"]).toBeNil()
      expect(st.glanced.a ~= nil).toBeTrue()
    end)

    it("`on` and `off` within one second in the pause: the sweep is off", function()
      dead()
      run(20)
      M.exploreOn()
      M.exploreOff()
      expect(M.explore.on).toBeFalse()
      run(300)
      expect(M.explore.on).toBeFalse()
      expect(#visits).toBe(0)
      expect(ataxiaTemp.mnemPanicRooms[KILLERS]).toBe(2)
    end)

    it("`mnem explore off` in the pause: off means off, and it says so; without a wait it says `not running` as before", function()
      dead()
      run(20)
      said = {}
      M.exploreOff()
      expect(said[#said]:find("does not start again", 1, true) ~= nil).toBeTrue()
      run(600)
      expect(M.explore.on).toBeFalse()
      expect(#visits).toBe(0)
      M.exploreOff()
      expect(said[#said]:find("not running", 1, true) ~= nil).toBeTrue()
    end)

    it("a second death in the pause: the pause starts again after that rebirth", function()
      dead()
      run(44) -- 2026-12-10 17:36:11 to 17:36:56
      ataxia_deathConfirmed()
      M.exploreOnDeath("your afflictions")
      ataxia_rebornCuring(clock)
      run(110)
      expect(M.explore.on).toBeFalse()
      run(20)
      expect(M.explore.on).toBeTrue()
      expect(ataxiaTemp.mnemPanicRooms[KILLERS]).toBe(2)
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
