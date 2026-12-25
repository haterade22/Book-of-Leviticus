--- test_tracker_followups.lua -- cross-file tracker follow-ups, 2026-11-08 deep review
--
-- tprio.switchTo (mage/006) does its own target switch, and it left the old target's chase running:
--   the 1.4 s TargetOutOfRoom ticks erased what we landed on the new target. It now stops the chase
--   and sets targetIshere from GMCP's room list, as switchTarget (016) does.
-- apostate.mentalReady (apostate/015) compared a summed V3 probability with >= 1.0, which a
--   renormalised split leaves a few ulps under 1.
--
-- The tests run the REAL functions on the REAL V3 tracker (007, 008). Every global the loaded files
-- create or change is restored at the end (one shared Lua state for all test files).

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains
local savedStarts = string.starts

-- The V3 files initialise these as `X = X or {...}`. Clear them, so the loads build fresh tables.
for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "tAffsV2", "tAffStacksV2" }) do
  _G[k] = nil
end
ataxiaTemp, tAffs, affTimers = {}, {}, {}
tprio, apostate = nil, nil

for _, f in ipairs({
  "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/002_System_Class_Functions.lua", -- ataxia_isClass
  "src_new/scripts/levi_ataxia/levi/ataxia/016_Targeting_Functions.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/curing/002_Wide_Groups.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/008_V3_Integration.lua",
  "src_new/scripts/levi_ataxia/levi/levi_scripts/mage/006_Target_Priority.lua",
  "src_new/scripts/levi_ataxia/levi/levi_scripts/apostate/015_CC_Apostate.lua",
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

-- apostate/015 registers its "changed target" handler last at load; world() resets the mock, so keep it here.
local apoTargetChanged = (mock.named_handlers["changed target"] or {})[#(mock.named_handlers["changed target"] or {})]
local DEADEYES = (function()
  local fh = assert(io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/462_NEW_DEADEYES.lua")); local src = fh:read("*a"); fh:close()
  return assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))
end)()

table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
string.starts = string.starts or function(s, p) return s:sub(1, #p) == p end

local timersOn, sent
local function world()
  mock.reset()
  timersOn, sent = { TargetOutOfRoom = true }, {}
  disableTimer = function(n) timersOn[n] = false; return true end
  enableTimer = function(n) timersOn[n] = true; return true end
  send = function(c) sent[#sent + 1] = c end
  getEpoch = function() return 1000 end
  raiseEvent, ataxiaEcho, zgui = function() end, function() end, nil
  checkTargetLocks = function() end
  gmcp = { Char = { Status = { class = "Serpent", name = "Leviticus" } } }
  ataxia = { settings = { separator = ";" }, playersHere = {} }
  ataxiaTemp = { tarAffTimers = {} }
  tAffs, affTimers = {}, {}
  tBals = { tree = true, focus = true, plant = true, timers = {} }
  target = "Oldtarget"
  targetIshere = false
  lb, magi, setafflictionstackslevi, targetresetafflictionslevi = nil, nil, nil, nil
  tprio.list, tprio.current, tprio.playersInRoom = {}, 0, {}
  affConfigV3.enabled = true
  resetStatesV3()
end

local ok, err = pcall(function()

describe("tprio.switchTo: the new target's presence (mage/006)", function()
  it("a listed new target: here, and the old target's chase stops", function()
    world()
    ataxia.playersHere = { "Bystander", "Saibel" }
    tprio.switchTo("saibel")
    expect(target).toBe("Saibel")
    expect(targetIshere).toBeTrue()
    expect(timersOn.TargetOutOfRoom).toBeFalse()
  end)

  it("an absent new target: not here, and the old target's chase still stops", function()
    world()
    targetIshere = true                 -- what the old target left behind
    ataxia.playersHere = { "Bystander" }
    tprio.switchTo("Saibel")
    expect(target).toBe("Saibel")
    expect(targetIshere).toBeFalse()
    expect(timersOn.TargetOutOfRoom).toBeFalse()
  end)

  it("no room list yet: not here, and it does not throw", function()
    world()
    ataxia.playersHere = nil
    tprio.switchTo("Saibel")
    expect(targetIshere).toBeFalse()
  end)

  it("a part name counts when a listed name starts with it", function()
    world()
    ataxia.playersHere = { "Saibel" }
    tprio.switchTo("sai")
    expect(target).toBe("Sai")
    expect(targetIshere).toBeTrue()
  end)

  it("never the reverse: Kaiden is not here because Kai is", function()
    world()
    ataxia.playersHere = { "Kai" }
    tprio.switchTo("Kaiden")
    expect(targetIshere).toBeFalse()
  end)

  it("the switch itself still happens (the settarget line goes out)", function()
    world()
    ataxia.playersHere = { "Saibel" }
    tprio.switchTo("Saibel")
    local found = false
    for _, c in ipairs(sent) do if c == "settarget Saibel" then found = true end end
    expect(found).toBeTrue()
  end)
end)

describe("apostate.mentalReady: impatience is confirmed when every branch holds it", function()
  local function branches(list)
    afflictionStatesV3 = list
    rebuildCacheV3()
  end

  it("branches that sum a few ulps under 1 are still confirmed", function()
    world()
    branches({
      { affs = { impatience = true, stupidity = true, dizziness = true, asthma = true }, prob = 0.7 },
      { affs = { impatience = true, stupidity = true, dizziness = true, slickness = true }, prob = 0.2 },
      { affs = { impatience = true, stupidity = true, dizziness = true }, prob = 0.1 },
    })
    expect(getAffProbabilityV3("impatience") < 1).toBeTrue()   -- the old >= 1.0 test failed here
    expect(apostate.mentalReady()).toBeTrue()
  end)

  it("a split impatience is not confirmed", function()
    world()
    branches({
      { affs = { impatience = true, stupidity = true, dizziness = true }, prob = 0.6 },
      { affs = { stupidity = true, dizziness = true }, prob = 0.4 },
    })
    expect(apostate.mentalReady()).toBeFalse()
  end)

  it("certain impatience with only one other mental piece is not ready", function()
    world()
    tarAffed("impatience", "stupidity")
    expect(apostate.mentalReady()).toBeFalse()
  end)

  it("certain impatience with two other mental pieces is ready", function()
    world()
    tarAffed("impatience", "stupidity", "vertigo")
    expect(apostate.mentalReady()).toBeTrue()
  end)
end)

-- 2026-12-16: "no smoke within 2.5 s of a manaleech" made asthma CERTAIN (collapseAffPresentV3), and after
-- a smoke that had proved asthma absent it put asthma back into every branch. It is weak evidence now:
-- weighAffV3 with apostate.NO_SMOKE_ASTHMA_LR (OURS: 9 of 11 targets without asthma did not smoke either).
describe("apostate.armAsthmaEvidence: no smoke is weak evidence, not a proof", function()
  local function half()
    world()
    afflictionStatesV3 = {
      { affs = { asthma = true, manaleech = true }, prob = 0.5 },
      { affs = { manaleech = true }, prob = 0.5 },
    }
    rebuildCacheV3()
    apostate.curses = { "manaleech", "paralysis" }
    ataxiaTemp.apoAsthmaTimer = nil
    apostate.debugEcho = function() end
    cecho = function() end
  end

  it("no smoke: asthma rises by the ratio, short of certain", function()
    half()
    apostate.armAsthmaEvidence()
    mock.fire_timers()
    local r = apostate.NO_SMOKE_ASTHMA_LR
    expect(math.abs(getAffProbabilityV3("asthma") - 0.5 * r / (0.5 * r + 0.5)) < 1e-9).toBeTrue()
    expect(isAffCertainV3("asthma")).toBeFalse()
  end)

  it("a smoke in the window proved asthma absent: it stays absent", function()
    half()
    apostate.armAsthmaEvidence()
    onSmokeCureV3()                      -- proves asthma absent, starts the pipe clock
    mock.fire_timers()
    expect(getAffProbabilityV3("asthma")).toBe(0)
  end)

  it("the sign alone never takes asthma past the ceiling (0.8)", function()
    half()
    for _ = 1, 10 do                     -- ten landings, each with no smoke after it
      apostate.armAsthmaEvidence()
      mock.fire_timers()
    end
    local p = getAffProbabilityV3("asthma")
    expect(p <= apostate.NO_SMOKE_ASTHMA_CEILING + 1e-9).toBeTrue()
    expect(p > 0.79).toBeTrue()
  end)

  it("a target change kills the pending step", function()
    half()
    apostate.armAsthmaEvidence()
    expect(ataxiaTemp.apoAsthmaTimer ~= nil).toBeTrue()
    expect(apoTargetChanged ~= nil).toBeTrue()
    apoTargetChanged("changed target")
    expect(ataxiaTemp.apoAsthmaTimer).toBeNil()
    mock.fire_timers()
    expect(math.abs(getAffProbabilityV3("asthma") - 0.5) < 1e-9).toBeTrue()
  end)

  it("one step per landing: a second landing replaces the pending step", function()
    half()
    apostate.armAsthmaEvidence()
    local first = ataxiaTemp.apoAsthmaTimer
    apostate.armAsthmaEvidence()
    expect(ataxiaTemp.apoAsthmaTimer ~= first).toBeTrue()
    mock.fire_timers()
    local r = apostate.NO_SMOKE_ASTHMA_LR
    expect(math.abs(getAffProbabilityV3("asthma") - 0.5 * r / (0.5 * r + 0.5)) < 1e-9).toBeTrue()  -- one step
  end)

  it("a reload of apostate/015 kills the pending step (its id is on ataxiaTemp)", function()
    half()
    apostate.armAsthmaEvidence()
    expect(ataxiaTemp.apoAsthmaTimer ~= nil).toBeTrue()
    local savedApo = apostate
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/apostate/015_CC_Apostate.lua")
    expect(ataxiaTemp.apoAsthmaTimer).toBeNil()
    mock.fire_timers()
    expect(math.abs(getAffProbabilityV3("asthma") - 0.5) < 1e-9).toBeTrue()
    apostate = savedApo
  end)

  it("not armed while we are clumsy: the stare line can come before a failed curse (CONFLICTS #86)", function()
    half()
    isTargeted = function(n) return n == target end
    partyrelay, tarInsomnia = false, true
    affed = function(a) return a == "clumsiness" end
    line = "Summoning up the curse of manaleech, you stare at Oldtarget, giving him the evil eye."
    matches = { line, "manaleech", "Oldtarget" }
    DEADEYES()
    affed = nil
    expect(ataxiaTemp.apoAsthmaTimer).toBeNil()
  end)

  it("it is armed on the manaleech LANDING line (462), not on the send", function()
    half()
    isTargeted = function(n) return n == target end
    partyrelay = false
    tarInsomnia = true
    line = "Summoning up the curse of manaleech, you stare at Oldtarget, giving him the evil eye."
    matches = { line, "manaleech", "Oldtarget" }
    DEADEYES()
    expect(ataxiaTemp.apoAsthmaTimer ~= nil).toBeTrue()
    half()                               -- another curse lands: nothing is armed
    matches = { line, "stupid", "Oldtarget" }
    DEADEYES()
    expect(ataxiaTemp.apoAsthmaTimer).toBeNil()
  end)
end)

end)

mock.reset()
table.contains = savedContains
string.starts = savedStarts
-- Restore the shared Lua state: drop every global the loaded files created and put back every
-- one they replaced.
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
