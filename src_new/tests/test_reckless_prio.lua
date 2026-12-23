--- test_reckless_prio.lua -- recklessness is cured first while bashing (2026-11-20)
--
-- From a death (2026-11-20, a manifested nightmare, Mnemosyne): recklessness made the prompt and
-- GMCP read full health (15696/100% while ~2743/17% was true). `gotUnknownAff` predicted it, but the
-- bash set cured pacifism (prio 3) before recklessness (prio 6), so the truth came out only at 17%.
-- While the basher is on, a believed recklessness now sends `curing prioaff recklessness` (a one-shot
-- server reordering that stores nothing), at most once per RECKLESS_PRIO_GAP seconds.
--
-- Loads the real 004_Aff_gains_losses. Every global set here is put back at the end (one Lua state).

require("mock_mudlet")

local SAVED = {}
local function setGlobal(name, value)
  if SAVED[name] == nil then SAVED[name] = { v = _G[name] } end
  _G[name] = value
end

local clock = 1000
local sent = {}
setGlobal("getEpoch", function() return clock end)
setGlobal("send", function(cmd) sent[#sent + 1] = cmd end)
setGlobal("tempLineTrigger", function() end)
-- The one door, as a stub that records its send (the real one is algedonic_defense_1.0/001).
setGlobal("ataxia_prioAff", function(aff) send("curing prioaff " .. aff); return true end)
table.contains = table.contains or function(t, val)
  for _, v in pairs(t) do if v == val then return true end end
  return false
end

-- 004's dependencies, as test_afflictions.lua stubs them.
setGlobal("Algedonic", {
  ApplySwaps = function() end, RestoreSwaps = function() end, Prioritize = function() end,
  Stack_My_Affs = function() end, Count_My_Affs = function() return 0 end, AffCount = 0,
})
for name, fn in pairs({
  ataxiaNDB_getClass = function() return "" end,
  ataxia_lockBreak = function() end,
  ataxia_boxEcho = function() end,
  ataxia_isClass = function() return false end,
  ataxia_tryVultureTalon = function() end,
  ataxia_facingClass = function() return "" end,
  retardationOn = function() end,
  ataxiaEcho = function() end,
  checkDamnationThreat = function() end,
  raiseEvent = function() end,
}) do setGlobal(name, fn) end
for _, name in ipairs({ "zgui", "mnemTruthseeker", "RECKLESS_PRIO_GAP" }) do setGlobal(name, nil) end

setGlobal("ataxia", { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {} })
setGlobal("ataxiaBasher", { enabled = true })
setGlobal("ataxiaTemp", {})
setGlobal("ataxiaTables", {})
setGlobal("gmcp", { Char = { Afflictions = { Add = { name = "" } } } })

local okLoad, errLoad = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/004_Aff_gains_losses.lua")

local PRIO = "curing prioaff recklessness"
local function count(cmd)
  local n = 0
  for _, c in ipairs(sent) do if c == cmd then n = n + 1 end end
  return n
end
local function reset()
  sent = {}
  clock = clock + 100
  ataxiaTemp = {}
  ataxia.afflictions = {}
  ataxiaBasher.enabled = true
end
local function gain(name)
  gmcp.Char.Afflictions.Add = { name = name }
  gotAff()
end

describe("2026-11-20 -- recklessness is cured first while bashing", function()
  it("loads the real 004", function()
    if not okLoad then error(tostring(errLoad), 0) end
  end)

  it("a GMCP gain of recklessness prioritises its cure, once per gap", function()
    reset()
    gain("recklessness")
    expect(count(PRIO)).toBe(1)
    clock = clock + 1
    gain("recklessness")
    expect(count(PRIO)).toBe(1)
    clock = clock + 4
    gain("recklessness")
    expect(count(PRIO)).toBe(2)
  end)

  it("the full-vitals prediction prioritises it too", function()
    reset()
    ataxia.vitals = { hp = 15696, maxhp = 15696, mp = 9000, maxmp = 9000 }
    gotUnknownAff()
    expect(count("curing predict recklessness")).toBe(1)
    expect(count(PRIO)).toBe(1)
    -- Stamped for basher/018: a predicted recklessness hides health while the reading is full.
    expect(ataxiaTemp.recklessPredictedAt).toBe(clock)
    clock = clock + 0.5
    gotUnknownAff()                                       -- the next hidden affliction, 0.5 s later
    expect(count("curing predict recklessness")).toBe(1)  -- v4.7.766: one send in 3 s (the wade of 2026-12-19)
    expect(count(PRIO)).toBe(1)
  end)

  it("sends nothing with the basher off, and says why", function()
    reset()
    ataxiaBasher.enabled = false
    gain("recklessness")
    expect(count(PRIO)).toBe(0)
    local ok, why = ataxia_prioRecklessness("test")
    expect(ok).toBeFalse()
    expect(why).toBe("the basher is off")
  end)

  -- 2026-12-04, ripple 45: Bravado ("You are perpetually reckless ...", kb/raw/live/
  -- 2026-11-23_mnemosyne-affix-library.txt:10) cannot be cured; putting it first only delays the
  -- cures that can land.
  it("sends nothing while recklessness is permanent (Bravado), and says why", function()
    reset()
    setGlobal("ataxia_permanentAff", function(aff) return aff == "recklessness" and "Bravado" or nil end)
    gain("recklessness")
    expect(count(PRIO)).toBe(0)
    local ok, why = ataxia_prioRecklessness("test")
    expect(ok).toBeFalse()
    expect(why).toBe("recklessness is permanent this ripple (Bravado)")
    _G.ataxia_permanentAff = SAVED.ataxia_permanentAff.v
  end)

  it("other afflictions do not prioritise it", function()
    reset()
    gain("pacifism")
    expect(count(PRIO)).toBe(0)
  end)
end)

-- 2026-12-16 audit finding 6: the order goes through the one door and yields to paralysis.
describe("2026-12-16 -- recklessness prioaff goes through ataxia_prioAff, yielding", function()
  it("calls ataxia_prioAff('recklessness', true) and sends no bare prioaff itself", function()
    reset()
    local got = {}
    local real = _G.ataxia_prioAff
    _G.ataxia_prioAff = function(aff, yields) got[#got + 1] = { aff, yields }; return true end
    gain("recklessness")
    _G.ataxia_prioAff = real
    expect(#got).toBe(1)
    expect(got[1][1]).toBe("recklessness")
    expect(got[1][2]).toBe(true)
    expect(count(PRIO)).toBe(0)
  end)
end)
-- Review 2026-12-16 M2: a yield is deferred, so nothing is stamped or latched as if it had been sent.
describe("2026-12-16 -- a deferred order does not stamp the throttle or latch", function()
  it("recklessness: deferred behind paralysis -> no stamp, the next call asks again", function()
    reset()
    local real = _G.ataxia_prioAff
    local calls = 0
    _G.ataxia_prioAff = function() calls = calls + 1; return false, "deferred" end
    local ok = ataxia_prioRecklessness("test")
    ataxia_prioRecklessness("test")
    _G.ataxia_prioAff = real
    expect(ok).toBeFalse()
    expect(ataxiaTemp.recklessPrioAt).toBeNil()
    expect(calls).toBe(2)
  end)

  it("darkshade: the latch is set only when the order went out", function()
    reset()
    local timers, realTimer, realChosen = {}, _G.tempTimer, _G.ataxia_prioAffChosen
    _G.tempTimer = function(_, fn) timers[#timers + 1] = fn; return #timers end
    local how = "deferred"
    _G.ataxia_prioAffChosen = function() return false, how end
    ataxia.afflictions.darkshade = true
    gmcp.Char.Afflictions.Add = { name = "darkshade" }
    gotAff()
    expect(#timers > 0).toBeTrue()
    timers[#timers]()
    expect(ataxiaTemp.darkshadePrioritized).toBeNil()
    how = nil
    timers[#timers]()
    expect(ataxiaTemp.darkshadePrioritized).toBe(true)
    _G.tempTimer, _G.ataxia_prioAffChosen = realTimer, realChosen
  end)
end)
for name, rec in pairs(SAVED) do _G[name] = rec.v end
