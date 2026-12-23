--- test_v3_reset_echo.lua -- one target change, one "[V3] States reset" (the Antoninus spar, 2026-12-17)
--
-- A target change runs resetStatesV3 three times in one pass (016 switchTarget, its targetresetafflictionslevi, the
-- "changed target" handler of 007), and the handler was registered again by every reload of 007: the spar printed the
-- line four times. The REAL tracker (affliction_tracking_core/007) runs here; every global it adds is removed after.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local V3 = "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua"

local echoes, handlers, killed, now

local function load()
  dofile(V3)
end

local function fresh()
  mock.reset()
  echoes, handlers, killed, now = {}, {}, {}, 100
  ataxiaTemp = {}
  ataxiaEcho = function(t) echoes[#echoes + 1] = t end
  getEpoch = function() return now end
  registerAnonymousEventHandler = function(ev, fn)
    handlers[#handlers + 1] = { ev = ev, fn = fn, id = #handlers + 1 }
    return #handlers
  end
  killAnonymousEventHandler = function(id) killed[#killed + 1] = id end
  load()
  affConfigV3.debugEcho = true
end

local function count(text)
  local n = 0
  for _, e in ipairs(echoes) do if tostring(e):find(text, 1, true) then n = n + 1 end end
  return n
end

local ok, err = pcall(function()

describe("[V3] States reset", function()
  it("three resets in one pass print one line", function()
    fresh()
    echoes = {}
    resetStatesV3(); resetStatesV3(); resetStatesV3()
    expect(count("States reset")).toBe(1)
  end)

  it("a reset a second later prints again", function()
    fresh()
    echoes = {}
    resetStatesV3()
    now = now + 1
    resetStatesV3()
    expect(count("States reset")).toBe(2)
  end)

  it("a denizen target is reset in silence by the target handler; a player's is echoed", function()
    fresh()
    local function changed()
      for _, h in ipairs(handlers) do
        if h.ev == "changed target" then h.fn("changed target") end
      end
    end
    local saved = target
    target = 392288
    echoes = {}
    afflictionStatesV3 = {{affs = {asthma = true}, prob = 1.0}}
    changed()
    expect(count("States reset")).toBe(0)
    expect(next(afflictionStatesV3[1].affs)).toBe(nil)
    target = "Armali"
    changed()
    expect(count("States reset")).toBe(1)
    target = saved
  end)

  it("its clock is the tracker's own, not a global (review of f994aa15e, LOW 6)", function()
    fresh()
    resetStatesV3()
    expect(rawget(_G, "resetEchoAtV3")).toBeNil()
  end)

  it("a reload of the tracker replaces its target handler, never adds a second", function()
    fresh()
    local first = ataxiaTemp.v3TargetHandler
    load()
    expect(killed[1]).toBe(first)
    expect(ataxiaTemp.v3TargetHandler ~= first).toBeTrue()
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
mock.reset()
if not ok then error(err) end
