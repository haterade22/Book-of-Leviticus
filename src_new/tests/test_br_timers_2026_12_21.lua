--- test_br_timers_2026_12_21.lua -- a battlerage cooldown timer of an earlier cast must not end a newer cooldown.
---
--- Our wade of 2026-12-21: "You can use Cullingblade again." came at about 22.7 s, we reaped at once, and the 24 s
--- timer of the first cast cleared the new cooldown. The game then refused REAP (10 times in that wade).
--- The real trigger bodies and the real ready-line script run here.

require("mock_mudlet")

local G = { "ataxia", "ataxiaBasher", "ataxiaTemp", "battleRage_Timers", "bashStats", "gmcp", "target", "line",
  "matches", "tempTimer", "killTimer", "partyrelay", "bashConsoleEcho", "bashConsoleEchom", "deleteFull" }
local saved = {}
for _, k in ipairs(G) do saved[k] = rawget(_G, k) end

-- Our own timer registry: `run(t)` fires what is due at time t, in order.
local now, timers, nextId
local function reset()
  now, timers, nextId = 0, {}, 0
  tempTimer = function(delay, cb) nextId = nextId + 1; timers[nextId] = { at = now + delay, cb = cb }; return nextId end
  killTimer = function(id) assert(type(id) == "number", "not a timer id"); timers[id] = nil end
  ataxia = { settings = { separator = ";" }, vitals = { rage = 100 }, afflictions = {}, defences = {} }
  ataxiaBasher = { enabled = false, battlerage = {} }
  ataxiaTemp, battleRage_Timers = {}, {}
  bashStats = { attacks = 0 }
  gmcp = { Char = { Status = { class = "Serpent" }, Vitals = {} }, Room = { Info = { area = "" } }, IRE = { Target = { Info = {} } } }
  target, partyrelay = 1, false
  bashConsoleEcho, bashConsoleEchom, deleteFull = function() end, function() end, function() end
end
local function run(t)
  while true do
    local id, first
    for i, tm in pairs(timers) do
      if tm.at <= t and (not first or tm.at < first.at) then id, first = i, tm end
    end
    if not id then now = t; return end
    timers[id], now = nil, first.at
    if type(first.cb) == "string" then assert(loadstring(first.cb))() else first.cb() end
  end
end

reset()
local B = "src_new/scripts/levi_ataxia/levi/ataxia/basher/"
dofile(B .. "001_Bashing_Functions.lua")
dofile(B .. "011_Battlerage_Ready_Lines.lua")

local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function body(file)
  local f = assert(io.open(T .. file)); local src = f:read("*a"); f:close()
  return assert(loadstring((src:match("%]%]%-%-(.*)$"))))
end
local blade = body("342_Culling_Blade.lua")
local function reap()
  line = "You swing the culling blade in a great arc, black energy leaping from the blade."
  matches = { line }
  blade()
end

describe("the Culling blade cooldown", function()
  it("the ready line kills the timer of the cast before", function()
    reset(); reap()
    run(22.7); ataxiaBasher_brReady("Cullingblade")
    expect(ataxiaTemp.bladeCooldown).toBe(nil)
    run(23); reap()
    run(24.5)
    expect(ataxiaTemp.bladeCooldown ~= nil).toBeTrue()
    run(47.5)
    expect(ataxiaTemp.bladeCooldown).toBe(nil)
  end)

  it("a second cast line without a ready line replaces the timer", function()
    reset(); reap()
    run(23); reap()
    run(24.5)
    expect(ataxiaTemp.bladeCooldown ~= nil).toBeTrue()
  end)
end)

describe("the shared slot cooldowns", function()
  local slots = {
    { file = "330_Battlerage_Small.lua", slot = "small", secs = 17 },
    { file = "331_Battlerage_Large.lua", slot = "large", secs = 24 },
    { file = "332_Battlerage_Special.lua", slot = "special", secs = 42 },
    { file = "333_BattleRage_Special_2.lua", slot = "special2", secs = 20, class = "Shaman" },
  }
  for _, s in ipairs(slots) do
    it("a new " .. s.slot .. " fire line kills the timer of the one before", function()
      reset()
      gmcp.Char.Status.class = s.class or "Serpent"
      local fire = body(s.file)
      line, matches = "x", { "x" }
      fire()
      run(s.secs - 2); fire()
      run(s.secs + 1)
      expect(battleRage_Timers[s.slot] ~= nil).toBeTrue()
      run(2 * s.secs)
      expect(battleRage_Timers[s.slot]).toBe(nil)
    end)
  end
end)

for _, k in ipairs(G) do rawset(_G, k, saved[k]) end
