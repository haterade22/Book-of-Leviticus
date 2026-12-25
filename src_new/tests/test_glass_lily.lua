--- test_glass_lily.lua -- DROP LILY every hour (v4.7.367)
--
-- User: "We need to DROP LILY every hour." The hour is counted from the game's drop line, not from
-- the command, so a drop that never happened is retried instead of waiting out the hour.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

function ataxiaEcho() end
function ataxia_saveSettings() end
ataxia = ataxia or {}
ataxia.settings = ataxia.settings or {}
ataxia.settings.separator = ";"
ataxiaTemp = ataxiaTemp or {}

local NOW = 100000
local realEpoch, realSend = getEpoch, send
getEpoch = function() return NOW end
local sent = {}
send = function(c) sent[#sent + 1] = c end

dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/024_Glass_Lily.lua")

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/785_Glass_Lily_Dropped.lua"
local LINE = "You let a clouded glass lily fall to the ground, its fragile form crumbling into dust upon impact."

local function reset()
  sent = {}
  NOW = NOW + 100000
  ataxiaTemp.lilyDroppedAt, ataxiaTemp.lilyTriedAt = nil, nil
  ataxiaTemp.lilyMisses, ataxiaTemp.lilyOpen, ataxiaTemp.lilyFlyNoted = nil, nil, nil
  ataxiaTemp.lilyHoldUntil, ataxiaTemp.lilyStatueNoted = nil, nil
  ataxia.settings.lilyAuto, ataxia.settings.lilyCount, ataxia.settings.lilyDroppedAt = nil, nil, nil
end

describe("the glass lily: DROP LILY every hour", function()
  it("drops all three straight away on a fresh session -- directly, not queued", function()
    reset()
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("drop lily;drop lily;drop lily")
  end)

  it("the drop line starts the hour: nothing until 60 minutes have passed", function()
    reset()
    ataxia_lilyTick()
    dofile(TRIG)                          -- the trigger body calls ataxia_lilyDropped()
    NOW = NOW + 3599
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    NOW = NOW + 1
    ataxia_lilyTick()
    expect(#sent).toBe(2)
  end)

  it("an attempt the game never confirmed is retried after 5 minutes, not an hour", function()
    reset()
    ataxia_lilyTick()
    NOW = NOW + 299
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    NOW = NOW + 1
    ataxia_lilyTick()
    expect(#sent).toBe(2)
  end)

  it("off means off; `lily now` drops anyway", function()
    reset()
    ataxia.settings.lilyAuto = false
    ataxia_lilyTick()
    expect(#sent).toBe(0)
    ataxia_lilyDrop("manual", true)
    expect(#sent).toBe(1)
  end)

  it("drops as many as we carry", function()
    reset()
    ataxia.settings.lilyCount = 5
    ataxia_lilyTick()
    local _, n = sent[1]:gsub("drop lily", "")
    expect(n).toBe(5)
  end)

  it("the trigger matches the drop line as the server wraps it", function()
    local pats = TL.patterns(TRIG)
    for _, w in ipairs({ 80, 119 }) do
      expect(TL.anyMatches(pats, TL.wrap(LINE, w)[1])).toBeTrue()
    end
  end)

  it("flying: no drop, one echo, nothing stamped; the first prompt on the ground drops (v4.7.697)", function()
    reset()
    ataxiaTemp.lilyFlyNoted = nil
    local echoes = {}
    local realEcho = ataxiaEcho
    ataxiaEcho = function(t) echoes[#echoes + 1] = t end
    local realGmcp = gmcp
    gmcp = { Room = { Info = { name = "Flying above a quiet glade" } } }
    ataxia_lilyTick(); ataxia_lilyTick()
    expect(#sent).toBe(0)
    expect(#echoes).toBe(1)
    expect(echoes[1]:find("flying", 1, true) ~= nil).toBeTrue()
    expect(ataxiaTemp.lilyTriedAt).toBeNil()
    gmcp = { Room = { Info = { name = "A quiet glade" } } }
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    gmcp, ataxiaEcho = realGmcp, realEcho
  end)

  -- 2026-12-17 19:50:52.343, paralysed in a fight with Arcturus: three `drop lily`, three "You are paralysed and are
  -- unable to drop anything." (kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:5890-5892, 5896, 5899, 5902). The hourly
  -- drop waits while paralysed, with nothing stamped, and goes at the first prompt free of it.
  it("paralysed: no drop and nothing stamped; the first prompt without paralysis drops", function()
    reset()
    local realAffs = ataxia.afflictions
    ataxia.afflictions = { paralysis = true }
    local echoes = {}
    local realEcho = ataxiaEcho
    ataxiaEcho = function(t) echoes[#echoes + 1] = t end
    ataxiaTemp.lilyParaNoted = nil
    ataxia_lilyTick(); ataxia_lilyTick()
    expect(#sent).toBe(0)
    expect(#echoes).toBe(1)                       -- one echo for the wait, and it says why
    expect(echoes[1]:find("paralysed", 1, true) ~= nil).toBeTrue()
    expect(ataxiaTemp.lilyTriedAt).toBeNil()
    expect(ataxiaTemp.lilyMisses).toBeNil()
    ataxia.afflictions = {}
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    ataxiaEcho = realEcho
    ataxia.afflictions = realAffs
  end)

  -- T125: OURS, 2026-12-23 13:52:28: "You must regain balance first.", and the drop waits in the balance queue, where our next attack order deletes it.
  it("off balance or equilibrium: no drop and nothing stamped; the first prompt with both drops", function()
    reset()
    local g = gmcp
    gmcp = { Char = { Vitals = { bal = "0", eq = "1" } } }
    local ok, err = pcall(function()
      ataxia_lilyTick()
      gmcp.Char.Vitals = { bal = "1", eq = "0" }
      ataxia_lilyTick()
      expect(#sent).toBe(0)
      expect(ataxiaTemp.lilyTriedAt).toBeNil()
      expect(ataxiaTemp.lilyMisses).toBeNil()
      ataxia_lilyDrop("manual", true)       -- `lily now` is his word: it goes out
      expect(#sent).toBe(1)
      ataxiaTemp.lilyTriedAt = nil
      gmcp.Char.Vitals = { bal = "1", eq = "1" }
      ataxia_lilyTick()
      expect(#sent).toBe(2)
    end)
    gmcp = g
    if not ok then error(err, 0) end
  end)

  it("the game's refusal takes the attempt back: no miss, retry in 5 minutes, the hour unstarted", function()
    reset()
    local R = "src_new/triggers/levi_ataxia/for_levi/leviticus/813_Glass_Lily_Refused.lua"
    ataxia_lilyTick()
    expect(ataxiaTemp.lilyMisses).toBe(1)
    for _ = 1, 3 do dofile(R) end        -- one line per lily
    expect(ataxiaTemp.lilyMisses).toBe(0)
    expect(ataxiaTemp.lilyDroppedAt).toBeNil()
    NOW = NOW + 299; ataxia_lilyTick(); expect(#sent).toBe(1)
    NOW = NOW + 1;   ataxia_lilyTick(); expect(#sent).toBe(2)
    local pats = TL.patterns(R)
    expect(TL.anyMatches(pats, "You should be on the ground before dropping that.")).toBeTrue()
  end)

  it("a refusal long after our send is not the answer to it; trigger 813 is an exact line (type 3)", function()
    reset()
    ataxia_lilyTick()                       -- sent at NOW
    NOW = NOW + 60
    ataxia_lilyRefused()                    -- a later drop in the air, not ours
    expect(ataxiaTemp.lilyMisses).toBe(1)
    local f = io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/813_Glass_Lily_Refused.lua")
    local s = f:read("*a"); f:close()
    expect(s:find("%- pattern: You should be on the ground before dropping that%.\n  type: 3\n") ~= nil).toBeTrue()
  end)

  it("`lily now` in the air always says why", function()
    reset()
    local echoes = {}
    local realEcho, realGmcp = ataxiaEcho, gmcp
    ataxiaEcho = function(t) echoes[#echoes + 1] = t end
    gmcp = { Room = { Info = { name = "Flying above a quiet glade" } } }
    ataxia_lilyDrop("manual", true); ataxia_lilyDrop("manual", true)
    expect(#echoes).toBe(2)
    expect(#sent).toBe(0)
    gmcp, ataxiaEcho = realGmcp, realEcho
  end)

  -- 2026-12-21 09:46:34.907 our drop at the statue, .920 the wade's start line, 09:46:35.015 "You cease wading".
  it("at the shattered statue: no drop and nothing stamped; the next room drops", function()
    reset()
    local realGmcp, realEcho = gmcp, ataxiaEcho
    local echoes = {}
    ataxiaEcho = function(t) echoes[#echoes + 1] = t end
    gmcp = { Room = { Info = { num = 68155, name = "A shattered statue" } } }
    ataxia_lilyTick(); ataxia_lilyTick()
    expect(#sent).toBe(0)
    expect(#echoes).toBe(1)
    expect(ataxiaTemp.lilyTriedAt).toBeNil()
    expect(ataxiaTemp.lilyMisses).toBeNil()
    gmcp = { Room = { Info = { num = 71017, name = "Wading the Mnemosyne" } } }
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    gmcp, ataxiaEcho = realGmcp, realEcho
  end)

  it("the time of the last drop is saved: after a restart, 10 minutes later, nothing for 50 minutes", function()
    reset()
    ataxia_lilyTick(); dofile(TRIG)
    expect(ataxia.settings.lilyDroppedAt).toBe(NOW)
    local at = NOW
    ataxiaTemp = {}                          -- the restart
    NOW = at + 600; ataxia_lilyTick()
    NOW = at + 3599; ataxia_lilyTick()
    expect(#sent).toBe(1)
    NOW = at + 3600; ataxia_lilyTick()
    expect(#sent).toBe(2)
  end)

  it("a saved time in the future is ignored", function()
    reset()
    ataxia.settings.lilyDroppedAt = NOW + 500
    ataxia_lilyTick()
    expect(#sent).toBe(1)
  end)

  it('"You hold no \\"lily\\"." after our send waits 15 minutes; without our send it changes nothing', function()
    reset()
    local R = "src_new/triggers/levi_ataxia/for_levi/leviticus/838_Glass_Lily_None.lua"
    dofile(R)                                -- a hand-typed drop: no send of ours
    expect(ataxiaTemp.lilyHoldUntil).toBeNil()
    ataxiaTemp.lilyDroppedAt = NOW - 4000    -- he dropped one before; who never did stops for the day (test_new_player_2026_12_24)
    ataxia_lilyTick()
    for _ = 1, 3 do dofile(R) end
    NOW = NOW + 899; ataxia_lilyTick(); expect(#sent).toBe(1)
    NOW = NOW + 1;   ataxia_lilyTick(); expect(#sent).toBe(2)
    local f = io.open(R); local s = f:read("*a"); f:close()
    expect(s:find('%- pattern: You hold no "lily"%.\r?\n  type: 3\r?\n') ~= nil).toBeTrue()
    expect(TL.patterns(R)[1].pat).toBe('You hold no "lily".')
  end)

  it("starting the basher asks the clock instead of dropping three every time", function()
    local f = io.open("src_new/scripts/levi_ataxia/levi/ataxia/genrunning/003_Engaged_Disengage.lua")
    local s = f:read("*a"); f:close()
    expect(s:find('send("drop lily;drop lily;drop lily")', 1, true)).toBeNil()
    expect(s:find('ataxia_lilyDrop("bashing")', 1, true) ~= nil).toBeTrue()
  end)
end)

-- Restore shared state for whoever runs after us (test files share one Lua state).
if ataxia_lilyHandler then pcall(killAnonymousEventHandler, ataxia_lilyHandler) end
getEpoch, send = realEpoch, realSend
ataxiaTemp.lilyDroppedAt, ataxiaTemp.lilyTriedAt = nil, nil
ataxiaTemp.lilyMisses, ataxiaTemp.lilyOpen, ataxiaTemp.lilyFlyNoted = nil, nil, nil
ataxiaTemp.lilyHoldUntil, ataxiaTemp.lilyStatueNoted = nil, nil
ataxia.settings.lilyAuto, ataxia.settings.lilyCount, ataxia.settings.lilyDroppedAt = nil, nil, nil
