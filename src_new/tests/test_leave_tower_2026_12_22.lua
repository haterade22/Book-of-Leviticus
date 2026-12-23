-- test_leave_tower_2026_12_22.lua -- v4.7.817, the maintainer (2026-12-22): "when we leave wade we also need go switch to pvp and turn off
-- basher so we dont kill pets, etc outside of wades". The record of that leave: 10:32:51, the basher ran until he pressed the key at 10:33:03.
-- REAL code: basher/001, genrunning/004, mnemosyne/008 (the explorer's stop) and 009, trigger mnemosyne/163 with its pattern.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local clock, sent, rows, echoes = 50000, {}, {}, {}

getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
leviEcho, bashConsoleLine, bashConsoleEcho, deleteFull, expandAlias = cecho, cecho, cecho, cecho, cecho
ataxiaEcho = function(t) echoes[#echoes + 1] = tostring(t) end
fg, bg, setBold, resetFormat, deselect = cecho, cecho, cecho, cecho, cecho
selectString = function() return 1 end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
tempTimer = function() return 1 end
killTimer = function() return true end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() return true end
affed = function(a) local v = ataxia.afflictions[a]; return v ~= nil and v ~= false and v ~= 0 end
ataxiaBasher_isMount, ataxiaBoonUse, ataxiaWades, ataxiaTargetPrio, ataxiaSupplies, ataxia_escapeOwnsEq = nil, nil, nil, nil, nil, nil
ataxiaCureWatch, retardDropDetectionTimer, mnemRollHide, mnemBravado, mnemRecklessRage = nil, nil, nil, nil, nil
mnemHomebound, mnemSeclusion, mnemSenselessFlurry = nil, nil, nil
target = nil

gmcp = { Room = { Info = { area = "", num = 100, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = {}, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", sipping = {}, reporting = {}, defences = { current = "" } }, vitals = {}, afflictions = {},
           defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = false, manual = true, inMnemosyne = true, targetList = {} }
ataxiaTemp = {}


local TL = dofile("src_new/tests/trigger_lib.lua")
local LEFT = "The Mnemosyne relinquishes memory's grip upon you."
local events = {}
mmp = { pause = function() end, paused = false, speedWalkCounter = 0 }

local ok, err = pcall(function()

for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/001_Bashing_Functions.lua", "genrunning/004_Autobashing_Functions.lua",
                     "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do dofile(SCR .. p) end
local M = ataxia.mnemosyne
M.echo, M._exploreEcho = function() end, function() end
raiseEvent = function(ev, why)
  events[#events + 1] = ev .. (why and ("|" .. why) or "") .. "|" .. tostring(ataxiaBasher.enabled)
  if ev == "mnemosyne left" then M.exploreOnLeft() end
end
local function count(what) local n = 0 for _, e in ipairs(events) do if e:find(what, 1, true) == 1 then n = n + 1 end end return n end
-- In the tower, the sweep on. `was`: the basher before the sweep began.
local function sweeping(was)
  sent, echoes, events = {}, {}, {}
  ataxiaTemp = {}
  ataxiaBasher = { enabled = true, manual = true, areabash = false, autoLearn = true, inMnemosyne = true, targetList = {} }
  M.explore.on = true
  M.explore._prevBasher = { enabled = was, manual = was, areabash = false, autoLearn = true }
  M.explore._raisedBasher = not was
  target, secondTarget, found_target = 440918, "a nascent vampire", true
end
local function letGo() line = LEFT; matches = { LEFT }; dofile(TRIG .. "mnemosyne/163_Mnemosyne_Let_Us_Go.lua") end

describe("out of the tower the basher goes off (v4.7.817)", function()
  it("the pattern is the game's whole line", function()
    expect(TL.captures(TL.patterns(TRIG .. "mnemosyne/163_Mnemosyne_Let_Us_Go.lua"), LEFT) ~= nil).toBeTrue()
  end)
  it("on before the sweep: off at the game's line, one 'basher disabled', out of the tower first", function()
    sweeping(true); letGo()
    expect(ataxiaBasher.inMnemosyne).toBeFalse()
    expect(ataxiaBasher.enabled).toBeFalse(); expect(ataxiaBasher.manual).toBeFalse()
    expect(M.explore.on).toBeFalse()
    expect(count("mnemosyne left|the Mnemosyne let us go")).toBe(1)
    expect(count("basher disabled")).toBe(1)
    expect(events[#events]).toBe("basher disabled|false")
    expect(target).toBe(440918)                       -- never no target: many attack commands fail with none
  end)
  it("the queue is cleared, before the handlers of the leave run", function()
    sweeping(true)
    local before2 = raiseEvent
    raiseEvent = function(ev, why) if ev == "mnemosyne left" then sent[#sent + 1] = "EVENT" end before2(ev, why) end
    letGo(); raiseEvent = before2
    expect(sent[1]).toBe("cq all"); expect(sent[2]).toBe("EVENT")
  end)
  it("off before the sweep: off as well, and 'basher disabled' comes once", function()
    sweeping(false); letGo()
    expect(ataxiaBasher.enabled).toBeFalse(); expect(count("basher disabled")).toBe(1)
  end)
  it("the SURVEY answer and the confirmed end do the same; the game's line after them does nothing", function()
    sweeping(true); ataxiaTemp.mnemSurveyPending = true
    ataxiaBasher_mnemLeftFor("Prime Material Plane")
    expect(ataxiaBasher.enabled).toBeFalse(); expect(count("basher disabled")).toBe(1)
    letGo(); expect(count("mnemosyne left")).toBe(1)
    sweeping(true); ataxiaBasher_mnemLeft("wade ended"); expect(ataxiaBasher.enabled).toBeFalse()
  end)
  it("a guess keeps it on, and the queue too: we can be in a fight inside; the sure answer then stops it", function()
    sweeping(true); ataxiaBasher_mnemLeft("no SURVEY reply")
    expect(ataxiaBasher.enabled).toBeTrue(); expect(target).toBe(440918); expect(#sent).toBe(0)
    letGo()
    expect(ataxiaBasher.enabled).toBeFalse(); expect(sent[1]).toBe("cq all")
  end)
  it("our flag said 'outside' already: the game's line outranks it, and the basher goes off", function()
    sweeping(true); ataxiaBasher.inMnemosyne = false; letGo()
    expect(ataxiaBasher.enabled).toBeFalse(); expect(sent[1]).toBe("cq all")
    expect(count("basher disabled")).toBe(1); expect(count("mnemosyne left")).toBe(0)
    letGo(); expect(#sent).toBe(1); expect(count("basher disabled")).toBe(1)   -- off already: nothing more
  end)
  it("without the mapper package it goes off as well", function()
    local m = mmp
    for _, v in ipairs({ false, {} }) do
      mmp = v or nil; sweeping(true); letGo(); mmp = m
      expect(ataxiaBasher.enabled).toBeFalse(); expect(count("basher disabled")).toBe(1)
    end
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
