-- test_patrol_nearest_2026_12_21.lua -- the patrol for the last denizen takes the nearest room first (008 M._nextPatrolStep).
-- Until then the queue went by room number: about 50 steps for a loop of a 4x4 grid (our wade of 2026-12-21, by simulation).
-- The REAL map (005) and explorer (008) run; section 4 drives the real tick on a clock of its own.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, timers, timerId, said, onSend = 50000, {}, 0, {}, nil
getEpoch = function() return clock end
send = function(c) if onSend then onSend(tostring(c)) end end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function() end
tempTimer = function(t, fn) timerId = timerId + 1; timers[timerId] = { at = clock + t, fn = fn }; return timerId end
killTimer = function(id) if id then timers[id] = nil end return true end
tempRegexTrigger = function() return 1 end
killTrigger = function() return true end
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
local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "misc_scripts/038_Own_Items.lua", "basher/001_Bashing_Functions.lua",
                       "basher/003_Bash_Stats_Functions.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua",
                       "mnemosyne/009_Swarm_Tactics.lua" }) do dofile(SCR .. p) end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  M._cfg = function() return { swarm = { enabled = true, threshold = 3 } } end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._roomHasDenizens = function() return false end
  M._denizenCount = function() return 0 end

  local LONG = { n = "north", s = "south", e = "east", w = "west" }
  -- Two shuffles of 16 room numbers over the 4x4 grid (cell 1 is a corner, row by row).
  local SHUFFLE = {
    { 9, 2, 14, 5, 11, 7, 1, 16, 3, 13, 10, 4, 15, 6, 12, 8 },
    { 1, 9, 2, 10, 11, 3, 12, 4, 5, 13, 6, 14, 15, 7, 16, 8 },
  }
  local ROOMS
  local function grid(ids)
    ROOMS = {}
    local function at(x, y) if x >= 0 and x < 4 and y >= 0 and y < 4 then return ids[y * 4 + x + 1] end end
    for y = 0, 3 do for x = 0, 3 do
      ROOMS[at(x, y)] = { north = at(x, y + 1), south = at(x, y - 1), east = at(x + 1, y), west = at(x - 1, y) }
    end end
  end
  -- The grid is known, every door walked, and we stand in `here`.
  local function swept(here)
    S.onRipple(); MAP.reset(); M.onRippleReset()
    ataxiaTemp, timers, said, onSend = {}, {}, {}, nil
    M.run = { ripple = 9 }
    M.explore.on = false
    for n, ex in pairs(ROOMS) do MAP.onRoom(n, "R", ex) end
    for n, ex in pairs(ROOMS) do
      local e = {}
      for d, to in pairs(ex) do e[d] = to end
      MAP.rooms[n].edges = e
    end
    MAP.current = here
    M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue = false, 0, nil
    M.explore.failed, M.explore._retriedFailed, M.explore.sweptPause, M.explore._sweptTries = {}, nil, nil, nil
  end
  -- One loop of the patrol: the rooms entered, in order.
  local function loop()
    local trail = {}
    for _ = 1, 400 do
      local s = M._nextPatrolStep()
      if not s then return trail end
      MAP.current = ROOMS[MAP.current][LONG[s]]
      trail[#trail + 1] = MAP.current
    end
    error("the loop of the patrol does not end")
  end

  describe("1. the nearest room first", function()
    it("a loop of the 4x4 takes at most 24 steps and sees every room", function()
      for i, ids in ipairs(SHUFFLE) do
        grid(ids); swept(ids[6])
        local trail, seen = loop(), {}
        for _, n in ipairs(trail) do seen[n] = true end
        for n in pairs(ROOMS) do if n ~= ids[6] and not seen[n] then error("grid " .. i .. ": room " .. n .. " was not visited") end end
        if #trail > 24 then error("grid " .. i .. ": " .. #trail .. " steps") end
        expect(M.explore.patrolLoops).toBe(1)
      end
    end)
    it("a room we walk through leaves the queue; the target is kept until we stand in it", function()
      grid(SHUFFLE[1]); swept(9) -- cell 1
      M.explore.patrolQueue = { 14 } -- two steps east of 9, through 2
      expect(M._nextPatrolStep()).toBe("e")
      expect(M.explore.patrolQueue.head).toBe(14)
      table.insert(M.explore.patrolQueue, 2); table.insert(M.explore.patrolQueue, 7) -- 7 is one step from 2, as 14 is
      MAP.current = 2
      expect(M._nextPatrolStep()).toBe("e") -- still 14, not the lower number 7
      expect(table.concat(M.explore.patrolQueue, ",")).toBe("14,7") -- 2 was passed
      MAP.current = 14
      M._nextPatrolStep()
      expect(M.explore.patrolQueue[1]).toBe(7)
    end)
  end)

  describe("2. filter first, then compare lengths", function()
    it("the lava next door is no target, and no route goes through it", function()
      grid(SHUFFLE[1]); swept(9)
      M.explore.lavaRooms[2] = { at = clock, cur = 2 }
      expect(M.roomIsLava(2)).toBeTrue()
      for _, n in ipairs(loop()) do if n == 2 then error("walked into the lava") end end
    end)
    it("the rooms beside the lava come before a nearer one", function()
      grid(SHUFFLE[1]); swept(15) -- cell 13, a corner: 3 and 6 are next door
      M.explore.lavaRooms[2] = { at = clock, cur = 2 } -- beside it: 9, 14, 7
      M._nextPatrolStep()
      expect(M._besideLava(M.explore.patrolQueue[1])).toBeTrue()
      expect(M.explore.patrolQueue[1]).toBe(7) -- 3 steps, as 9 is: the lower number
    end)
    it("a door the server refused is not used, however near the room behind it", function()
      grid(SHUFFLE[1]); swept(9)
      M._wallState().noExit = { [9] = { east = true } }
      M.explore.patrolQueue = { 2, 13 } -- 2 is next door (refused: 3 steps round), 13 is 3 steps
      expect(M._nextPatrolStep()).toBe("n")
    end)
  end)

  describe("3. no route from here is not no route at all", function()
    it("the room stays in the queue while another room is left, and the loop still ends", function()
      grid(SHUFFLE[1]); swept(9)
      M.explore.patrolQueue = { 2, 99 }
      MAP.rooms[99] = { num = 99, visited = true, exits = { north = 0 }, edges = {} }
      expect(M._nextPatrolStep()).toBe("e")
      expect(#M.explore.patrolQueue).toBe(2)
      MAP.current = 2
      expect(M._nextPatrolStep()).toBeNil()
      expect(#M.explore.patrolQueue).toBe(0)
    end)
  end)

  -- The replay of 2026-12-14 15:43:53: the hit and run had just refused the way back into the room next door, which
  -- is also the nearest one (009 S._leaveRoomToSweep writes the mark that M._panicHeldRoom reads).
  describe("4. a held room is the last one", function()
    it("the room next door that we just refused comes after every other room, and it is still visited", function()
      grid(SHUFFLE[1]); swept(9)
      ataxiaTemp.mnemPanicRooms = { [2] = 2 }
      local trail = loop()
      expect(trail[1]).toBe(11) -- cell 5, the other door of 9
      for i = 1, #trail - 1 do if trail[i] == 2 then error("step " .. i .. " of " .. #trail .. " went into the held room") end end
      expect(trail[#trail]).toBe(2)
    end)
    it("a room behind the held one waits too", function()
      grid(SHUFFLE[1]); swept(9)
      ataxiaTemp.mnemPanicRooms = { [2] = 2 }
      M.explore.patrolQueue = { 14, 15 } -- 14 is two steps, only through 2; 15 is three steps north
      expect(M._nextPatrolStep()).toBe("n")
    end)
    it("a target that gets the hold on our way to it is chosen again", function()
      grid(SHUFFLE[1]); swept(9)
      M.explore.patrolQueue = { 14 } -- through 2
      expect(M._nextPatrolStep()).toBe("e")
      table.insert(M.explore.patrolQueue, 3) -- two steps north
      expect(M._nextPatrolStep()).toBe("e") -- kept
      ataxiaTemp.mnemPanicRooms = { [14] = 2 }
      expect(M._nextPatrolStep()).toBe("n")
      expect(M.explore.patrolQueue.head).toBe(3)
    end)
  end)

  describe("5. the real tick", function()
    local function twoLoops(fightAt, failed)
      grid(SHUFFLE[1]); swept(7)
      if failed then M.explore.failed = { [9] = { east = true } } end
      local steps, alias, atPause = 0, nil, nil
      onSend = function(c)
        alias = c:match("^setalias lvmove stand/(%a+)$") or alias
        if c == "queue addclear free lvmove" then
          steps = steps + 1
          if steps == fightAt then M.explore.patrolLoops = 0 end -- what a room with denizens does to the count
          local d, from = LONG[alias], MAP.current
          tempTimer(0.1, function() MAP.onRoom(ROOMS[from][d], "R", ROOMS[ROOMS[from][d]], d); M._onExploreRoom() end)
        end
      end
      M.explore.on = true
      M._exploreTick()
      local function run(t)
        local limit = clock + t
        for _ = 1, 5000 do
          local b
          for i, x in pairs(timers) do if x.at <= limit and (not b or x.at < timers[b].at or (x.at == timers[b].at and i < b)) then b = i end end
          if not b then clock = limit; return end
          local x = timers[b]
          timers[b] = nil
          clock = math.max(clock, x.at)
          x.fn()
          if M.explore.sweptPause then return end
        end
        error("the world does not come to rest")
      end
      run(200)
      expect(M.explore.sweptPause ~= nil).toBeTrue()
      expect(M.explore.patrolLoops).toBe(fightAt and 1 or 2)
      if steps < 30 or steps > 50 then error("the two loops took " .. steps .. " steps") end
      steps = 0
      M.explore.sweptPause.at = clock - 31
      M._exploreTick()
      run(200)
      expect(M.explore.patrolLoops).toBe(fightAt and 0 or 4)
      if steps < 15 or steps > 24 then error("the re-patrol took " .. steps .. " steps") end
    end
    it("two loops, about the 50 steps of one loop by number, then the pause; a re-patrol is one loop", function() twoLoops() end)
    it("a fight in the first loop does not take the second loop away", function() twoLoops(10) end)
    it("a door that failed once: its retry walks the second loop, not a third", function()
      twoLoops(nil, true)
      expect(next(M.explore.failed)).toBeNil()                -- the retry ran
    end)
    it("a loop with no step: the pause comes at once", function()
      grid(SHUFFLE[1]); swept(9)
      for n in pairs(ROOMS) do MAP.rooms[n].visited = n == 9 end
      for _, r in pairs(MAP.rooms) do for d in pairs(r.exits) do r.edges[d] = r.edges[d] or r.exits[d] end end
      M.explore.on = true
      M._exploreTick()
      expect(M.explore.sweptPause ~= nil).toBeTrue()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
if not ok then error(err, 0) end
