-- test_chase_record_2026_12_21.lua -- who chases a step out (the maintainer, 2026-12-21, a high-level basher: "Kiting mobs
-- that chase away from other mobs is big. Learning the mobs matters.")
--   1. S.chases(name): true / false / nil with the reason, from the seed (OURS, wade 2026-12-21_094634) and the saved record;
--   2. the learner: a retreat notes the denizens with us by id, and 1.5 s after the landing the record says who stood with us;
--   3. the gate: a hit and run's funnel wait is 0.5 s when every kind there is known to stay (mnemosyne/009 S._funnelWindow);
--   4. the shield breakers built in: a robed dwarf and a hideous claw fiend (basher/001).
-- REAL code: basher/001 and mnemosyne/009. One shared Lua state: every global is restored at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 70000
getEpoch = function() return clock end
local echoes = {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
function leviEcho(_, m) echoes[#echoes + 1] = tostring(m) end
cecho = function() end
send = function() end
expandAlias = function() end
tempTimer = function() return 1 end
killTimer = function() end
ataxia_decision = function() end
ataxiaWhy = setmetatable({ on = function() return false end, live = function() return false end },
  { __index = function() return function() end end })

gmcp = { Room = { Info = { area = "", num = 300, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = { hp = 18000, maxhp = 18000, bal = "1", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";", sipping = {}, defences = { current = "" } },
           vitals = { hpp = 100, hp = 18000, maxhp = 18000 }, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, inMnemosyne = true, noShieldBreak = { mobs = {} } }
ataxiaTemp = {}
local cfg = { swarm = { enabled = true, threshold = 3 } }
ataxia.mnemosyne = {
  map = { current = 300, rooms = {} }, run = { ripple = 20, active = true },
  explore = { on = false, lavaRooms = {}, lavaEdges = {} },
  _cfg = function() return cfg end, _scheduleTick = function() end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end, _quiet = function() return false end,
}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, p in ipairs({ "basher/001_Bashing_Functions.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do
  local okL, errL = pcall(dofile, SCR .. p)
  if not okL then error("failed to load " .. p .. ": " .. tostring(errL), 0) end
end
local M = ataxia.mnemosyne
local S = M.swarm
local MAP = M.map

local function reset()
  clock = clock + 100
  echoes = {}
  ataxiaTemp = {}
  ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = nil, nil
  ataxia.denizensHere = {}
  gmcp.Room.Info.num = 300
  MAP.current = 300
  S._retreat, S._chasePend, S.pursuedAt, S._hitRun, S.wallRaised, S.retreatSpentAt = nil, nil, nil, nil, {}, nil
end

-- A step out of room 300 with `here` (id -> name) and a landing in 301 where `there` stands.
local function stepOut(here, there, wait, afterNote)
  ataxia.denizensHere = here
  S._noteRetreat(300)
  if afterNote then afterNote() end
  MAP.current = 301
  ataxia.denizensHere = {}
  S._checkPursuit()                          -- the landing is read
  ataxia.denizensHere = there
  clock = clock + (wait or 1.6)
  S._checkPursuit()
end

local ok, err = pcall(function()

describe("S.chases: seed (OURS, one wade) plus the saved record", function()
  it("a kind that stayed in every one of 15 steps out does not chase", function()
    reset()
    local c, why = S.chases("an iron malagma")
    expect(c).toBe(false)
    expect(why:find("0 of 15", 1, true) ~= nil).toBeTrue()
  end)

  it("a manifested nightmare chases", function()
    reset()
    expect(S.chases("a manifested nightmare")).toBe(true)
  end)

  it("a kind with no record, or under 3 steps out, is unknown with the reason", function()
    reset()
    local c, why = S.chases("a pit demon")
    expect(c).toBeNil()
    expect(why:find("only 0 steps out", 1, true) ~= nil).toBeTrue()
    ataxiaBasher.chaseRecordV = 1
    ataxiaBasher.chaseRecord = { ["pit demon"] = { left = 1, followed = 1 } }
    expect(S.chases("a pit demon")).toBeNil()
    ataxiaBasher.chaseRecord["pit demon"] = { left = 2, followed = 2 }
    expect(S.chases("a pit demon")).toBe(true)          -- two of two is enough for "chases"
    ataxiaBasher.chaseRecord["pit demon"] = { left = 3, followed = 1 }
    expect(S.chases("a pit demon")).toBeNil()           -- a third of three: mixed
  end)

  it("the saved record adds to the seed, and a mixed kind is unknown", function()
    reset()
    ataxiaBasher.chaseRecordV = 1
    ataxiaBasher.chaseRecord = { ["iron malagma"] = { left = 10, followed = 10 } }  -- 10 of 25
    local c, why = S.chases("an iron malagma")
    expect(c).toBeNil()
    expect(why:find("mixed", 1, true) ~= nil).toBeTrue()
  end)

  it("stays needs 8 steps out: 6 of 6 is unknown so far, 8 of 8 stays", function()
    reset()
    local c, why = S.chases("a sleek dirangi")           -- the seed has 6 of 6 steps out without a follower
    expect(c).toBeNil()
    expect(why:find("8 steps out needed", 1, true) ~= nil).toBeTrue()
    ataxiaBasher.chaseRecordV = 1
    ataxiaBasher.chaseRecord = { ["sleek dirangi"] = { left = 2, followed = 0 } }
    expect(S.chases("a sleek dirangi")).toBe(false)
  end)

  it("kinds seen as one or two ids are not in the seed; dream horror and lava wyrm (2 of 2) chase", function()
    reset()
    for _, n in ipairs({ "a steel malagma", "an Arcadian sentry", "a Tsol'dasi warrior", "a watch spiderling" }) do
      expect(S.chases(n)).toBeNil()
    end
    expect(S.chases("a dream horror")).toBe(true)
    expect(S.chases("a lava wyrm")).toBe(true)
  end)

  it("a saved record with no version, or an older one, is not read, and the next write replaces it", function()
    reset()
    ataxiaBasher.chaseRecord = { ["pit demon"] = { left = 5, followed = 5 } }
    expect(S.chases("a pit demon")).toBeNil()
    stepOut({ [11] = "a lean dirangi" }, {})
    expect(ataxiaBasher.chaseRecord["pit demon"]).toBeNil()
    expect(ataxiaBasher.chaseRecord["lean dirangi"].left).toBe(1)
    expect(ataxiaBasher.chaseRecordV).toBe(1)
  end)

  it("CONSIDER answers for a kind our record does not know, and what we saw outranks it", function()
    reset()
    ataxiaBasher.denizenResist = {}
    expect(S.chases("a glass golem")).toBeNil()
    ataxiaBasher_considerOther("A glass golem", "It will track foes who flee.")
    local c, why = S.chases("a glass golem")
    expect(c).toBe(true)
    expect(why:find("known to track who flees", 1, true) ~= nil).toBeTrue()
    ataxiaBasher.chaseRecordV = 1
    ataxiaBasher.chaseRecord = { ["glass golem"] = { left = 2, followed = 1 } }   -- no verdict of ours yet
    expect(S.chases("a glass golem")).toBe(true)
    ataxiaBasher.chaseRecord = { ["glass golem"] = { left = 8, followed = 0 } }   -- it stayed eight times
    expect(S.chases("a glass golem")).toBe(false)
    ataxiaBasher.chaseRecord = { ["glass golem"] = { left = 4, followed = 1 } }   -- mixed
    expect(S.chases("a glass golem")).toBeNil()
    ataxiaBasher.denizenResist = nil
  end)

  it("a kind that only blocks: listed, no verdict; the kinds of our logs are built in", function()
    reset()
    ataxiaBasher.denizenResist = {}
    ataxiaBasher_considerOther("A glass golem", "It will block those who attempt to flee.")
    expect(S.chases("a glass golem")).toBeNil()
    expect(S.chases("a Delosian guard")).toBe(true)
    local golem, guard, malagma
    for _, l in ipairs(S.chaseLines()) do
      if l:find("glass golem", 1, true) then golem = l end
      if l:find("delosian guard", 1, true) then guard = l end
      if l:find("iron malagma", 1, true) then malagma = l end
    end
    expect(golem:find("^unknown") ~= nil and golem:find("it blocks who tries to flee", 1, true) ~= nil).toBeTrue()
    expect(guard:find("^chases") ~= nil and guard:find("it blocks who tries to flee", 1, true) ~= nil).toBeTrue()
    expect(malagma:find("blocks", 1, true)).toBeNil()
    ataxiaBasher.denizenResist = nil
  end)

  it("mnem swarm chases lists the kinds; reset clears what was seen, not the seed", function()
    reset()
    stepOut({ [11] = "a pit demon" }, { [11] = "a pit demon" })
    local text = table.concat(S.chaseLines(), "\n")
    expect(text:find("pit demon", 1, true) ~= nil).toBeTrue()
    expect(text:find("iron malagma", 1, true) ~= nil).toBeTrue()
    S.chaseReset()
    expect(ataxiaBasher.chaseRecord).toBeNil()
    expect(S.chases("an iron malagma")).toBe(false)
  end)

  it("no name is unknown", function()
    reset()
    expect(S.chases(nil)).toBeNil()
  end)
end)

describe("the learner: who stood with us after a step out", function()
  it("records a follower and a stayer, once each", function()
    reset()
    stepOut({ [11] = "a lean dirangi", [12] = "a pit demon" }, { [12] = "a pit demon" })
    local r = ataxiaBasher.chaseRecord
    expect(r["pit demon"].left).toBe(1)
    expect(r["pit demon"].followed).toBe(1)
    expect(r["lean dirangi"].left).toBe(1)
    expect(r["lean dirangi"].followed).toBe(0)
  end)

  it("a kind of two ids counts once, followed when either followed", function()
    reset()
    stepOut({ [11] = "a pit demon", [12] = "a pit demon" }, { [12] = "a pit demon" })
    expect(ataxiaBasher.chaseRecord["pit demon"].left).toBe(1)
    expect(ataxiaBasher.chaseRecord["pit demon"].followed).toBe(1)
  end)

  it("waits 1.5 s before it judges", function()
    reset()
    stepOut({ [11] = "a pit demon" }, { [11] = "a pit demon" }, 0.5)
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)

  it("an icewall on the room left: no record (the wall stopped them, not their nature)", function()
    reset()
    S.wallRaised[300] = "north"
    stepOut({ [11] = "a lean dirangi" }, {})
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)

  it("the wall raised AFTER the retreat was noted (S._escapeCmds does it later) is read at the landing", function()
    reset()
    stepOut({ [11] = "a lean dirangi" }, {}, nil, function() S.wallRaised[300] = "north" end)
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)

  it("a wall in the landing room also stops the record", function()
    reset()
    stepOut({ [11] = "a lean dirangi" }, {}, nil, function() S.wallRaised[301] = "south" end)
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)

  it("a wall raised between the landing and the judging stops it too", function()
    reset()
    ataxia.denizensHere = { [11] = "a lean dirangi" }
    S._noteRetreat(300)
    MAP.current = 301
    ataxia.denizensHere = {}
    S._checkPursuit()
    S.wallRaised[300] = "north"
    clock = clock + 1.6
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)

  it("a denizen slain after the note is no stayer", function()
    reset()
    stepOut({ [11] = "a lean dirangi", [12] = "a pit demon" }, { [12] = "a pit demon" }, nil, function()
      S.onSlain(11, "a lean dirangi")
    end)
    expect(ataxiaBasher.chaseRecord["lean dirangi"]).toBeNil()
    expect(ataxiaBasher.chaseRecord["pit demon"].followed).toBe(1)
  end)

  it("a denizen slain in the landing room before the judging is no stayer either", function()
    reset()
    ataxia.denizensHere = { [11] = "a lean dirangi" }
    S._noteRetreat(300)
    MAP.current = 301
    ataxia.denizensHere = {}
    S._checkPursuit()
    S.onSlain(11, "a lean dirangi")
    clock = clock + 1.6
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)

  it("a follower that arrives after the judging, while we stand there, corrects 'stayed' to 'followed' once", function()
    reset()
    stepOut({ [11] = "a manifested nightmare" }, {})            -- judged at 1.6 s: stayed
    expect(ataxiaBasher.chaseRecord["manifested nightmare"].followed).toBe(0)
    ataxia.denizensHere = { [11] = "a manifested nightmare" }
    clock = clock + 1                                           -- 2.6 s after the landing
    S._checkPursuit()
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord["manifested nightmare"].left).toBe(1)
    expect(ataxiaBasher.chaseRecord["manifested nightmare"].followed).toBe(1)
  end)

  it("an arrival after 5 s is not read as a follower", function()
    reset()
    stepOut({ [11] = "a manifested nightmare" }, {})
    clock = clock + 4                                           -- 5.6 s: the watch has ended
    S._checkPursuit()
    ataxia.denizensHere = { [11] = "a manifested nightmare" }
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord["manifested nightmare"].followed).toBe(0)
  end)

  it("the judging waits for the landing room's list (Room.Info before Items.List, a stamp of the room we left)", function()
    reset()
    ataxia.denizensHere = { [11] = "a lean dirangi", [12] = "a pit demon" }
    S._noteRetreat(300)
    MAP.current = 301
    gmcp.Room.Info.num = 301                                    -- the landing's Room.Info came first
    ataxiaTemp.denizensRoom = 300                               -- the list on hand is the old room's
    S._checkPursuit()
    clock = clock + 1.6
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord).toBeNil()                  -- no verdict on a stale list
    ataxia.denizensHere = { [12] = "a pit demon" }
    ataxiaTemp.denizensRoom = 301                               -- Items.List of the landing room
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord["pit demon"].followed).toBe(1)
    expect(ataxiaBasher.chaseRecord["lean dirangi"].followed).toBe(0)
  end)

  it("the kind that summoned us this ripple is left out", function()
    reset()
    ataxiaTemp.mnemSummoner = { key = "manifested nightmare", name = "a manifested nightmare", ripple = 20, at = clock }
    stepOut({ [11] = "a manifested nightmare", [12] = "a pit demon" }, { [11] = "a manifested nightmare" })
    expect(ataxiaBasher.chaseRecord["manifested nightmare"]).toBeNil()
    expect(ataxiaBasher.chaseRecord["pit demon"].followed).toBe(0)
  end)

  it("a move on before the judging gives no verdict", function()
    reset()
    ataxia.denizensHere = { [11] = "a pit demon" }
    S._noteRetreat(300)
    MAP.current = 301
    S._checkPursuit()
    MAP.current = 302
    clock = clock + 2
    S._checkPursuit()
    expect(ataxiaBasher.chaseRecord).toBeNil()
  end)
end)

describe("the funnel wait of a hit and run (mnemosyne/009 S._funnelWindow)", function()
  it("is 1.5 s when every kind there is known to stay", function()
    reset()
    S._hitRun = { kinds = { "iron malagma", "arcadian archer" } }
    local w, why = S._funnelWindow()
    expect(w).toBe(1.5)
    expect(why:find("no kind there follows", 1, true) ~= nil).toBeTrue()
  end)

  it("keeps the full wait for one kind that is unknown, or that chases", function()
    reset()
    S._hitRun = { kinds = { "iron malagma", "pit demon" } }
    expect(S._funnelWindow()).toBe(2)
    S._hitRun = { kinds = { "manifested nightmare" } }
    expect(S._funnelWindow()).toBe(2)
  end)

  it("keeps the full wait with no kinds recorded, with no hit and run, and after a followed retreat", function()
    reset()
    S._hitRun = { kinds = {} }
    expect(S._funnelWindow()).toBe(2)
    S._hitRun = nil
    expect(S._funnelWindow()).toBe(2)
    S._hitRun = { kinds = { "iron malagma" } }
    S.pursuedAt = clock
    expect(S._funnelWindow()).toBe(2)
  end)
end)

describe("a fault in the chase judging never stops the pursuit check (mnemosyne/009 S._checkPursuit)", function()
  it("S._checkPursuit still judges a followed retreat when S._chaseJudge raises", function()
    reset()
    local real = S._chaseJudge
    S._chaseJudge = function() error("boom") end
    local okRun = pcall(function()
      ataxia.denizensHere = {}
      S._retreat = { from = 300, at = clock }
      MAP.current = 301
      S._checkPursuit()
    end)
    S._chaseJudge = real
    expect(okRun).toBeTrue()
    expect(S._retreat.landedAt ~= nil).toBeTrue()
  end)
end)

describe("the tick through the funnel wait, with a late follower (mnemosyne/009 S.onTick)", function()
  it("the tick judges the stayer after 1.5 s, and a follower that comes at 2.6 s corrects it", function()
    reset()
    M.explore.on, ataxiaBasher.manual = true, true          -- S._enabled(): the tick runs
    S.state, S.swarmRoom, S.funnelRoom = "funnel", 300, 301
    S._hitRun = { room = 300, kinds = { "iron malagma" }, hit = true }
    ataxia.denizensHere = { [11] = "an iron malagma" }
    S._noteRetreat(300)
    MAP.current = 301
    ataxia.denizensHere = {}
    S._checkPursuit()                                      -- the landing is read
    S.funnelAt = clock
    expect((S._funnelWindow())).toBe(1.5)
    local okTick, errTick = pcall(S.onTick)
    expect(okTick).toBeTrue()
    clock = clock + 1.6
    okTick, errTick = pcall(S.onTick)
    expect(okTick).toBeTrue()
    expect(ataxiaBasher.chaseRecord["iron malagma"].followed).toBe(0)   -- judged at the top of the tick
    ataxia.denizensHere = { [11] = "an iron malagma" }
    clock = clock + 1
    pcall(S.onTick)
    expect(ataxiaBasher.chaseRecord["iron malagma"].followed).toBe(1)
    S.state, S._hitRun = "idle", nil
    M.explore.on, ataxiaBasher.manual = false, nil
  end)
end)

describe("shield breakers built in (basher/001)", function()
  it("a robed dwarf and a hideous claw fiend break the shield; a pit demon does not", function()
    expect(ataxiaBasher_breaksShields("a robed dwarf")).toBeTrue()
    expect(ataxiaBasher_breaksShields("a hideous claw fiend")).toBeTrue()
    expect(ataxiaBasher_breaksShields("a pit demon")).toBeFalse()
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
