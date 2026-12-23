--- test_darkshade_clock.lua -- the darkshade clock (ataxia/023, 2026-12-17) and what reads it: our defence (ataxia/004:
--- the threshold, the one-shot migration of the saved 17, the sunlight tick count of trigger 818) and the group engine's
--- darkshade route (ataxia/012). The Serpent routes are in test_serpent_kill_routes.lua.
---
--- The evidence (kb/afflictions/locks.md, the Darkshade row): ANOTHER PLAYER logs show a sunlight tick every 2.0 s in a
--- room with a lightwall (indoors too) and every 6.0 s by day without, and the 7th tick paralyses; three arena players
--- put the kill at about 22 s with a wall and 60 s without. Every global this file touches is restored at its end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local ok, err = pcall(function()

table.contains = table.contains or function(t, val)
  for _, v in pairs(t) do if v == val then return true end end
  return false
end

Algedonic = { ApplySwaps = function() end, RestoreSwaps = function() end, Prioritize = function() end,
  Stack_My_Affs = function() end, Count_My_Affs = function() return 0 end, AffCount = 0 }
ataxiaNDB_getClass = function() return "" end
ataxia_lockBreak, ataxia_isClass, ataxia_tryVultureTalon = function() end, function() return false end, function() end
retardationOn, retardationOff, getdirectionn, expandAlias = function() end, function() end, function() end, function() end
local boxes = {}
ataxia_boxEcho = function(t) boxes[#boxes + 1] = t end
ataxia_prioAffChosen, serpent, serpentRoutes, ataxiaGroupLock = nil, nil, nil, nil
ataxia = { afflictions = {}, vitals = { hp = 5000, maxhp = 5000, mp = 4000, maxmp = 4000 } }
ataxiaBasher = { enabled = false, treeblackout = false }
ataxiaTemp = {}
gmcp = { Char = { Afflictions = { Add = { name = "" }, Remove = { "" }, List = {} } } }

dofile("src_new/scripts/levi_ataxia/levi/ataxia/004_Aff_gains_losses.lua")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/023_Darkshade_Clock.lua")
local TL = dofile("src_new/tests/trigger_lib.lua")
local TRIGGER = "src_new/triggers/levi_ataxia/for_levi/leviticus/818_Darkshade_Sunlight_Tick.lua"

local function room(details, wall, daynight)
  gmcp.Room = details and { Info = { details = details } } or nil
  ataxia.lightwall = wall
  ataxia.time = daynight and { daynight = daynight } or nil
end

local function gain()
  ataxia.afflictions = {}
  gmcp.Char.Afflictions.Add = { name = "darkshade" }
  gotAff()
  ataxia.afflictions.darkshade = true
  return mock.active_timers[ataxiaTemp.darkshadeTimer].delay
end

local function prioSends()
  local n = 0
  for _, c in ipairs(mock.sent_commands) do if c == "curing prioaff darkshade" then n = n + 1 end end
  return n
end

describe("the darkshade clock (ataxia/023)", function()
  it("a lightwall in the room: 22 s, the paralysis at 14 s, a tick every 2 s, indoors and at night too", function()
    local k, p, t, why = ataxia_darkshadeClock({ lightwall = true, outdoors = true })
    expect(k).toBe(22); expect(p).toBe(14); expect(t).toBe(2); expect(why).toBe("a lightwall in the room")
    expect((ataxia_darkshadeClock({ lightwall = true, outdoors = false }))).toBe(22)
    expect((ataxia_darkshadeClock({ lightwall = true, outdoors = true, night = true }))).toBe(22)
  end)
  it("outdoors with no wall: 60 s, the 7th tick at 42 s; night is not known and taken as day", function()
    local k, p, t = ataxia_darkshadeClock({ outdoors = true, night = false })
    expect(k).toBe(60); expect(p).toBe(42); expect(t).toBe(6)
    local k2, _, _, why = ataxia_darkshadeClock({ outdoors = true, night = true })
    expect(k2).toBe(60); expect(why).toContain("not known: taken as day")
  end)
  it("indoors with no wall: no kill (the allergy rests); a room not read counts as outdoors by day", function()
    local k, p, _, why = ataxia_darkshadeClock({ outdoors = false })
    expect(k).toBeNil(); expect(p).toBeNil(); expect(why).toContain("rests")
    local k2, _, _, why2 = ataxia_darkshadeClock({})
    expect(k2).toBe(60); expect(why2).toContain("not read")
  end)
  it("reads the room: the lightwall flag, GMCP's indoors detail, an IRE.Time word", function()
    room({ "indoors" }, false)
    expect((ataxia_darkshadeClock())).toBeNil()
    room({ "indoors" }, true)
    expect((ataxia_darkshadeClock())).toBe(22)
    room({}, false, "night")
    local c = ataxiaDarkshade.liveCond()
    expect(c.outdoors).toBeTrue(); expect(c.night).toBeTrue(); expect(c.lightwall).toBeFalse()
    room({}, false, 42)                 -- a form we have not captured: not read
    expect(ataxiaDarkshade.liveCond().night).toBeNil()
    room(nil, nil)
    expect(ataxiaDarkshade.liveCond().outdoors).toBeNil()
  end)
end)

describe("our defence reads the clock (ataxia/004)", function()
  it("the threshold: 11 s with a wall, 39 s without, 39 s indoors (we can walk out), the setting moves the kill", function()
    expect(ataxia_darkshadeThreshold({ lightwall = true })).toBe(11)
    expect(ataxia_darkshadeThreshold({ outdoors = true })).toBe(39)
    expect(ataxia_darkshadeThreshold({ outdoors = false })).toBe(39)
    serpent = { config = { darkshadeKill = 20 } }
    expect(ataxia_darkshadeThreshold({ outdoors = true })).toBe(11)
    serpent = nil
  end)
  it("the tracker's own init writes no threshold (it wrote 17 into every profile until 2026-12-17)", function()
    ataxia.darkshadeTracker = nil
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/004_Aff_gains_losses.lua")
    expect(ataxia.darkshadeTracker.threshold).toBeNil()
  end)
  -- The review of ov-int (2026-12-17): with the tracker made by the script's OWN load (not nil, as test_afflictions
  -- sets it), `srroutes darkshade` must still reach our cure. Break-back: the init's `threshold = 17` fails this.
  it("a tracker made by the load: `srroutes darkshade 20` moves our cure to 11 s", function()
    mock.reset(); ataxiaTemp = {}
    room({}, false)
    ataxia.darkshadeTracker = nil
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/004_Aff_gains_losses.lua")
    expect(ataxia.darkshadeTracker ~= nil).toBeTrue()
    serpent = { config = { darkshadeKill = 20 } }
    expect(gain()).toBe(11)
    serpent = nil
    expect(gain()).toBe(39)
  end)
  it("one-shot migration: a saved 17 (the old default) is cleared once, behind a saved marker", function()
    mock.reset(); ataxiaTemp = {}
    room({}, false)
    ataxia.darkshadeTracker = { threshold = 17, timerId = nil, prioritized = false }
    expect(gain()).toBe(39)
    expect(ataxia.darkshadeTracker.threshold).toBeNil()
    expect(ataxia.darkshadeTracker.clockMigrated).toBeTrue()
    -- A 17 the user sets AFTER the migration is his choice and stays.
    ataxia.darkshadeTracker.threshold = 17
    expect(gain()).toBe(17)
    expect(ataxia.darkshadeTracker.threshold).toBe(17)
  end)
  it("the migration keeps any other saved value", function()
    mock.reset(); ataxiaTemp = {}
    ataxia.darkshadeTracker = { threshold = 12 }
    expect(gain()).toBe(12)
    expect(ataxia.darkshadeTracker.threshold).toBe(12)
  end)
  it("the timer is the backstop: at the threshold it prioritises the cure once", function()
    mock.reset(); ataxiaTemp = {}; boxes = {}
    room({}, true)
    ataxia.darkshadeTracker = { clockMigrated = true }
    expect(gain()).toBe(11)
    mock.fire_timers()
    expect(prioSends()).toBe(1)
    expect(ataxiaTemp.darkshadePrioritized).toBeTrue()
    expect(boxes[1]).toContain("Darkshade persisting - prioritizing cure")
  end)
end)

describe("the sunlight ticks lead (trigger 818, ataxia_darkshadeTick)", function()
  local function body()
    local fh = assert(io.open(TRIGGER, "r"))
    local src = fh:read("*a"); fh:close()
    return assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))
  end
  local function logLine(path, needle)
    for ln in io.lines(path) do
      ln = ln:gsub("\r$", "")
      if ln:find(needle, 1, true) then return ln end
    end
  end
  local NIKITA = "kb/raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt"

  it("its two patterns match the game's lines as captured (ANOTHER PLAYER log, :1181 and :1520)", function()
    local pats = TL.patterns(TRIGGER)
    expect(#pats).toBe(2)
    local tick = logLine(NIKITA, "Sunlight shines down upon you mercilessly")
    local para = logLine(NIKITA, "The sun has rendered you too weak")
    expect(tick).toBe("Sunlight shines down upon you mercilessly, rippling across your skin like fire.")
    expect(TL.matches(pats[1].pat, pats[1].type, tick)).toBeTrue()
    expect(TL.matches(pats[2].pat, pats[2].type, para)).toBeTrue()
    -- The observer's scream (trigger 421) is not ours.
    expect(TL.matches(pats[1].pat, pats[1].type, "Thato lets out a piercing scream, as if wounded by the very sunlight.")).toBeFalse()
  end)
  it("four ticks wait; the 5th prioritises the cure, once", function()
    mock.reset(); ataxiaTemp = {}
    room({}, false)
    ataxia.darkshadeTracker = { clockMigrated = true }
    gain()
    local fire = body()
    matches = { "Sunlight shines down upon you mercilessly, rippling across your skin like fire." }
    for _ = 1, 4 do fire() end
    expect(prioSends()).toBe(0)
    fire()
    expect(prioSends()).toBe(1)
    fire()
    expect(prioSends()).toBe(1)
  end)
  it("the paralysing line prioritises at once", function()
    mock.reset(); ataxiaTemp = {}
    gain()
    matches = { "The sun has rendered you too weak to move a muscle." }
    body()()
    expect(prioSends()).toBe(1)
    expect(ataxiaTemp.darkshadeTicks).toBe(7)
  end)
  it("a cure ends the count; a new darkshade starts at zero", function()
    mock.reset(); ataxiaTemp = {}
    gain()
    for _ = 1, 3 do ataxia_darkshadeTick("tick") end
    gmcp.Char.Afflictions.Remove = { "darkshade" }
    lostAff()
    expect(ataxiaTemp.darkshadeTicks).toBeNil()
    gain()
    expect(ataxiaTemp.darkshadeTicks).toBe(0)
    for _ = 1, 4 do ataxia_darkshadeTick("tick") end
    expect(prioSends()).toBe(0)
  end)
end)

describe("the group engine's darkshade route reads the lightwall (ataxia/012)", function()
  it("indoors with a lightwall the route is live; without one it is not; the pick names the kill time", function()
    ataxiaGroupLock = nil
    registerAnonymousEventHandler = nil
    getEpoch = function() return 100 end
    assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua"))
    local G = ataxiaGroupLock
    local spec = { pieces = { asthma = { cmd = "kalmia" } },
      universal = { darkshade = { cmd = "darkshade" }, addiction = { cmd = "vardrax" } } }
    local held = { haemophilia = 1, nausea = 1, asthma = 1 }
    local plan = G.choose(spec, { held = held, outdoors = false, lightwall = true })
    expect(plan.picks[1] and plan.picks[1].aff).toBe("darkshade")
    expect(plan.picks[1].why).toContain("kills after 22 s")
    plan = G.choose(spec, { held = held, outdoors = false, lightwall = false })
    expect(plan.picks[1]).toBeNil()
    plan = G.choose(spec, { held = held, outdoors = true })
    expect(plan.picks[1].why).toContain("kills after 60 s")
    expect(G.UNIVERSAL.darkshade.killSeconds).toBeNil()
  end)
end)

end)

table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
