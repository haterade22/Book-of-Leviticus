--- test_opponent_predicted_landings.lua -- a landing that only a timer GUESSES must not train the live opponent model
--- (review M3, 2026-12-17). Three sites raise "tar afflicted" from a timer, not from a game line: the serpent hypnosis ticks
--- (serpent/002 trackTicks), the two-handed fracture relapses (ataxia/005) and the apostate nightmare (apostate/015). Each
--- site runs its REAL file; the model is the REAL ataxia/014 with its REAL event handler. Control in each case: the same
--- affliction raised straight from the event (a game-line landing) IS taken. Break-back: put `tarAffed(...)` back at a site
--- and its case fails. Every global is restored at the end.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local clock = 1000
getEpoch = function() return clock end
leviEcho = function() end
local handlers, nextId = {}, 0
registerAnonymousEventHandler = function(ev, fn)
  if type(fn) ~= "function" then return 0 end
  nextId = nextId + 1; handlers[nextId] = { ev = ev, fn = fn }; return nextId
end
killAnonymousEventHandler = function(id) handlers[id] = nil end
tempRegexTrigger = function() return 77 end
killTrigger = function() end
local timers = {}
tempTimer = function(_, fn) timers[#timers + 1] = fn; return #timers end
killTimer = function() end
local function raise(ev, ...) for _, h in pairs(handlers) do if h.ev == ev then h.fn(ev, ...) end end end
-- The tracker's own raise (ataxia/017:378): what 017 tarAffed does for the model.
local called = {}
tarAffed = function(a) called[#called + 1] = a; raise("tar afflicted", { a }) end

ataxia = { settings = { separator = ";" }, playersHere = {}, afflictions = {} }
ataxiaTemp, tAffs = {}, {}
ataxiaNDB_Exists, ataxiaNDB_getClass = nil, nil
target = "Saibel"
send = function() end
haveAff = function() return false end

assert(pcall(dofile, LEVI .. "ataxia/ataxia/001_Default_Curing_Prios.lua"))
assert(pcall(dofile, LEVI .. "ataxia/ataxia/013_Opponent_Data.lua"))
assert(pcall(dofile, LEVI .. "ataxia/ataxia/014_Opponent_Model.lua"))
local O = ataxiaOpponent
local savedModelOnly = ataxiaOpponent

local function gives()
  local st = O.state("Saibel")
  return st and st.gives or 0
end
local function runTimers()
  local t = timers
  timers = {}
  for _, fn in ipairs(t) do fn() end
end

describe("opponent model: a timer's guessed landing is no observation", function()
  it("control: a landing raised from the event is taken", function()
    ataxiaTemp.opponent = nil
    local g0 = gives()
    raise("tar afflicted", { "nausea" })
    expect(gives()).toBe(g0 + 1)
  end)

  it("the flag: set around the call, cleared after it, even when tarAffed fails", function()
    local g0 = gives()
    O.predicting(true)
    raise("tar afflicted", { "nausea" })
    O.predicting(false)
    expect(gives()).toBe(g0)
    local saved = tarAffed
    tarAffed = function() error("boom") end
    local okc = pcall(O.tarAffedGuess, "nausea")
    tarAffed = saved
    expect(okc).toBeFalse()
    expect(ataxiaTemp.opponentPredicting).toBeNil()
    raise("tar afflicted", { "asthma" })
    expect(gives()).toBe(g0 + 1)
  end)

  it("two-handed relapses (ataxia/005) raise through the guess: nothing learned, the tracker still told", function()
    dofile(LEVI .. "ataxia/ataxia/005_Affliction_Relapses_for_Two-handed.lua")
    twohanded_headHit, twohanded_armsHit, twohanded_torsoHit, twohanded_legsHit = function() end, function() end,
      function() end, function() end
    local g0 = gives()
    called = {}
    twohanded_skullRelapse(); twohanded_wristRelapse(); twohanded_torsoRelapse(); twohanded_legsRelapse()
    expect(table.concat(called, ",")).toBe("nausea,lethargy,sensitivity,clumsiness")
    expect(gives()).toBe(g0)
  end)

  it("serpent hypnosis ticks (serpent/002 trackTicks) raise through the guess", function()
    dofile(LEVI .. "levi_scripts/serpent/002_Serpent_Offense.lua")
    serpent.hypnosis.suggestions = { "hypochondria", "paralysis", "asthma" }
    timers = {}
    serpent.hypnosis.trackTicks()
    expect(#timers).toBe(3)
    local g0 = gives()
    called = {}
    runTimers()
    expect(#called).toBe(3)
    expect(gives()).toBe(g0)
  end)

  it("apostate nightmare (apostate/015) raises through the guess", function()
    dofile(LEVI .. "levi_scripts/apostate/015_CC_Apostate.lua")
    gmcp = { Char = { Status = { class = "Apostate" } } }
    demon = function() return "nightmare" end
    haveAff = function(a) return a == "hypersomnia" end
    local g0 = gives()
    called = {}
    nightmare()
    expect(called[1]).toBe("dementia")
    expect(gives()).toBe(g0)
    haveAff = function(a) return a == "hypersomnia" or a == "dementia" end
    called = {}
    nightmare()
    expect(called[1]).toBe("hellsight")
    expect(gives()).toBe(g0)
  end)

  it("a site is safe with no model loaded: tarAffed is called as before", function()
    ataxiaOpponent = nil
    called = {}
    twohanded_skullRelapse()
    ataxiaOpponent = savedModelOnly
    expect(called[1]).toBe("nausea")
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
