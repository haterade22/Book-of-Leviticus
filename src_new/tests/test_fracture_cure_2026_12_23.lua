-- test_fracture_cure_2026_12_23.lua -- the elixir for a fracture or for our health (ataxia/016_Fracture_Cure, v4.7.830).
-- The maintainer, 2026-12-23: "if we have skull fractures and our health is good, cure skull fractures"; skull first, then ribs.
-- REAL code: ataxia/001, 002, 008, 016. The game is a small fake server with one priority table per set. Every global is restored.

require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local ioExists = io.exists

local ok, err = pcall(function()
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local clock, sent, rows, handlers = 1000, {}, {}, {}
local game, deaf = {}, false
getEpoch = function() return clock end
tempTimer = function() return 1 end
killTimer = function() end
io.exists = function() return false end
registerAnonymousEventHandler = function(ev, fn) if ev == "gmcp.Char.Vitals" then handlers[#handlers + 1] = fn end return #handlers end
killAnonymousEventHandler = function() end
ataxiaEcho = function() end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. "|" .. action .. "|" .. tostring(why) end
send = function(cmd)
  sent[#sent + 1] = cmd
  if deaf then return end
  for aff, n in (tostring(cmd):match("^curing priority (.+)$") or ""):gmatch("(%a+%d*) (%d+)") do
    game[aff] = tonumber(n)
    ataxia_bashSetConfirmed(aff, n) -- trigger 719
  end
end
local dens, hpp, ttl = 0, 100, nil
ataxia = { settings = { bashcuring = { enabled = true, installed = true, active = true, setname = "bash", restoreTo = "normal" } },
           vitals = { hpp = 100 }, afflictions = {}, mnemosyne = { _denizenCount = function() return dens end, swarm = { state = "idle" } } }
ataxiaTemp, ataxiaBasher, gmcp = {}, { inMnemosyne = true }, { Char = { Vitals = {} } }
ataxia_healthHidden, classDetect, affed = nil, nil, nil
ataxiaBasher_safeHpp = function() return hpp end
ataxiaBasher_secondsToLive = function() return ttl end
for _, f in ipairs({ "001_Default_Curing_Prios", "002_Prio_Management", "008_Bash_Curing_Profile", "016_Fracture_Cure" }) do dofile(SCR .. "ataxia/" .. f .. ".lua") end

local function reset(affs)
  sent, rows, game, deaf = {}, {}, {}, false
  dens, hpp, ttl, clock = 2, 100, nil, clock + 100
  ataxia.afflictions = affs or {}
  ataxia.settings.bashcuring.swaps, ataxia.settings.bashcuring.active = {}, true
  ataxia.mnemosyne.swarm.state = "idle"
  ataxiaTemp.fractureCure, ataxia_healthHidden = nil, nil
  ataxia.prioThrottle.commands, ataxia.prioThrottle.sentThisSecond, ataxia.prioThrottle.windowStart = {}, 0, 0
end
local function prompt(h, t, s) if h then hpp = h end; ttl = t; clock = clock + (s or 3); for _, fn in ipairs(handlers) do fn("gmcp.Char.Vitals") end end

describe("fractures: the elixir goes where our health lets it", function()
  it("the order of the bash set: skull, ribs, then the two that only annoy; PvP is not touched", function()
    local b, d = ataxia_bashCuringPrios(), ataxia_defaultCuringPrios()
    expect(b.skullfractures < b.crackedribs and b.crackedribs < b.torntendons and b.torntendons == b.wristfractures).toBeTrue()
    expect(b.skullfractures >= ataxiaBashProfile.PARKED).toBeTrue()
    expect(d.skullfractures < d.crackedribs).toBeTrue()
  end)

  it("a fight with good health writes nothing: the server cures them", function()
    reset({ skullfractures = 2 }); prompt(95, 40); prompt(82, 16)
    expect(#sent).toBe(0)
  end)

  it("a fight that hurts: the elixir heals; good again: the skull is cured", function()
    reset({ skullfractures = 2, crackedribs = 1 }); prompt(74, 20)
    expect(sent[1]).toBe("curing priority skullfractures 26 crackedribs 26")
    expect(#sent).toBe(1)
    prompt(79, 30); expect(#sent).toBe(1)                    -- under the line where it starts again
    prompt(81, 30); expect(#sent).toBe(2)
    expect(game.skullfractures).toBe(20)
    expect(game.crackedribs).toBe(21)
    prompt(76, 13); expect(#sent).toBe(2)                    -- it ends under 75% or 12 s only
    prompt(76, 11); expect(game.skullfractures).toBe(26)
  end)

  it("100% health and 8 s to live is not good", function()
    reset({ skullfractures = 1 }); prompt(100, 8)
    expect(game.skullfractures).toBe(26)
    expect(rows[1]:find("8 s to live", 1, true) ~= nil).toBeTrue()
  end)

  it("tendons and wrists wait for more: 90% and 30 s", function()
    reset({ skullfractures = 1, wristfractures = 1 }); prompt(84, 20)
    expect(sent[1]).toBe("curing priority torntendons 26 wristfractures 26")
    expect(game.skullfractures).toBeNil()
  end)

  it("the fight is over: all are cured, at any health; a tactic that runs is still a fight", function()
    reset({ skullfractures = 1, torntendons = 1 }); prompt(60, 9)
    expect(game.skullfractures).toBe(26); expect(game.torntendons).toBe(26)
    dens, ataxia.mnemosyne.swarm.state = 0, "recovering"; prompt(60)
    expect(game.skullfractures).toBe(26)
    ataxia.mnemosyne.swarm.state = "idle"; prompt(60)
    expect(game.skullfractures).toBe(20); expect(game.torntendons).toBe(22)
    expect(next(ataxia.settings.bashcuring.swaps)).toBeNil()
  end)

  it("no fracture: nothing is ignored, and what we ignored comes back after the fight", function()
    reset(); prompt(40, 4); expect(#sent).toBe(0)
    reset({ skullfractures = 1 }); prompt(40, 4); ataxia.afflictions = {}; dens = 0; prompt(90)
    expect(game.skullfractures).toBe(20)
  end)

  it("hidden health in a fight is not good; another curing set is never written", function()
    reset({ skullfractures = 1 }); ataxia_healthHidden = function() return true end; prompt(100)
    expect(game.skullfractures).toBe(26)
    reset({ skullfractures = 1 }); ataxia.settings.bashcuring.active = false; prompt(40, 4)
    expect(#sent).toBe(0)
  end)

  it("a game that does not answer the way back is asked three times, then once in 30 s", function()
    reset({ skullfractures = 1 }); prompt(40, 4); dens, deaf = 0, true
    for _ = 1, 9 do prompt(90) end
    expect(#sent).toBe(4)
    prompt(90, nil, 30); expect(#sent).toBe(5)
  end)
end)
end)

io.exists = ioExists
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
