-- test_class_leave_hold_2026_12_21.lua -- he or we leave the room: his curing set stays 12 s
--
-- OURS, UNCHECKED: 31 of 75 returns to normal went back to the same set within 15 s; in the 194 s duel against Proficy
-- (kb/raw/logs/ours/2026-12-18_133723_Proficy.log) the set changed 14 times. The real engine and the real knight triggers run here.
-- Every global this file changes is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableSave, tableLoad, ioExists, tableContains = table.save, table.load, io.exists, table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local DIR = "src_new/triggers/levi_ataxia/for_levi/leviticus/determine_class/"

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local TRIGGERS = {}
for _, f in ipairs({ "011_Knight_DWC_Class_Grab", "028_Knight_2H_Class_Grab", "029_Knight_SnB_Class_Grab",
  "030_Knight_DWB_Class_Grab", "032_Someone_Hit_Us" }) do
  local p = DIR .. f .. ".lua"
  TRIGGERS[#TRIGGERS + 1] = { name = f:sub(1, 3), pats = TL.patterns(p),
    body = assert(loadstring(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) }
end

local now, timers, danger, sent, rows
local function fresh(players)
  mock.reset()
  now, timers, danger, sent, rows = 1000, {}, {}, {}, {}
  local ids = 0
  getEpoch = function() return now end
  tempTimer = function(d, fn) ids = ids + 1; timers[ids] = { at = now + d, fn = fn }; return ids end
  killTimer = function(id) timers[id] = nil end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  raiseEvent = function() end
  send = function(c) sent[#sent + 1] = c end
  ataxia_decision = function(sys, act, why) rows[#rows + 1] = sys .. "|" .. act .. "|" .. tostring(why) end
  table.save, table.load = function() end, function() end
  io.exists = function() return false end
  table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
  cecho, ataxiaEcho, leviEcho, ataxia_boxEcho = function() end, function() end, function() end, function() end
  ataxia = { settings = { separator = ";" }, playersHere = {}, afflictions = {}, defences = {}, channels = {},
    vitals = { bal = true, eq = true }, curingprio = {} }
  ataxiaTemp = { class = "Apostate" }
  gmcp = { Char = { Status = { class = "Apostate" }, Vitals = { hp = "100" } }, Room = { Info = { num = 1 } } }
  classDetect, serpent, engaged, target = nil, nil, nil, nil
  ataxiaNDB = { players = players or {} }
  ataxiaDanger = { hit = function(n) danger[#danger + 1] = n end }
  ataxia_isFriend, ataxia_pveAttacked, ataxia_pveListOn, ataxia_reapplyDefencePriorities = nil, nil, nil, function() end
  ataxiaPrioSets, ataxia_inParty = nil, nil
  dofile(LEVI .. "ataxia/ataxia_ndb/003_ataxiaNDB_API.lua")
  dofile(LEVI .. "levi_scripts/class_detect/001_Class_Detect_Engine.lua")
  ataxia_switchCuringsetSend = function(name) send("curingset switch " .. name, false) end
  ataxia_bashProfileActive = function() return false end
  classDetect.config.apiLookupEnabled, classDetect.config.echoSwitches = false, false
end

-- One game line through every trigger here; returns the triggers that matched.
local function gameLine(text)
  local hit = {}
  for _, t in ipairs(TRIGGERS) do
    local m = TL.captures(t.pats, text)
    if m then
      line, matches = text, m
      t.body()
      hit[#hit + 1] = t.name
    end
  end
  return table.concat(hit, " ")
end
local function at(t)
  now = t
  for id, x in pairs(timers) do if x.at <= now then timers[id] = nil; x.fn() end end
end
local function set() return classDetect.state.currentCuringset end

local function switches()
  local out = {}
  for _, c in ipairs(sent) do local n = c:match("^curingset switch (%w+)$"); if n then out[#out + 1] = n end end
  return table.concat(out, " ")
end
local function walk(room) gmcp.Room.Info = { num = room }; classDetect.onRoomChanged() end
local function leaves(name) gmcp.Room.RemovePlayer = name; classDetect.onPlayerLeft(); gmcp.Room.RemovePlayer = nil end
local function cut(name) gameLine("The blade of " .. name .. " is a blur as he moves forward, slicing into your torso.") end
-- A duel: Proficy (Infernal) has struck us at 1000 in room 1.
local function duel()
  fresh({ Proficy = { class = "Infernal" }, Arcturus = { class = "Runewarden" } })
  walk(1)
  cut("Proficy")
  sent = {}
end

local ok, err = pcall(function()

describe("the leave hold", function()
  it("we leave or he leaves, and he strikes again after 5 s: no switch at all", function()
    for _, go in ipairs({ function() walk(2) end, function() leaves("Proficy") end }) do
      duel()
      at(1003); go()
      expect(classDetect.state.attackers.proficy).toBeNil()   -- out of the table at once
      expect(classDetect.state.hits.proficy).toBeNil()
      expect(classDetect.state.attackerSpec).toBe("DWC")      -- what the parry and the advice read stays
      at(1008); cut("Proficy")
      at(1030)                                                -- the hold's own end is long past
      expect(switches()).toBe("")
      expect(set()).toBe("infernal")
      at(1038)                                                -- 30 s after his last blow
      expect(switches()).toBe("normal")
    end
  end)

  it("no blow for 12 s: one switch to normal, never bash, and one decision row", function()
    duel()
    at(1003); walk(2)
    at(1014.9)
    expect(switches()).toBe("")
    at(1015)
    expect(switches()).toBe("normal")
    expect(classDetect.state.attackerClass).toBeNil()
    at(1100)
    expect(switches()).toBe("normal")
    expect(#rows).toBe(1)
    expect(rows[1]).toBe("class detect|hold|we left the room: the set infernal stays 12 s, he may follow")
  end)

  it("another man strikes after 3 s: the set is his at once, and the old hold does not end it", function()
    duel()
    at(1003); leaves("Proficy")
    at(1006); gameLine("Lightning-quick, Arcturus jabs your left leg with a Scimitar of Eagles.")
    expect(switches()).toBe("knights")                        -- one attacker, not two: never normal
    at(1030)
    expect(switches()).toBe("knights")
    expect(classDetect.state.attackerName).toBe("Arcturus")
  end)

  it("a chase does not make the hold longer: the time counts from the first step", function()
    duel()
    at(1003); walk(2)
    at(1008); walk(3)
    at(1013); walk(4)
    expect(switches()).toBe("")
    at(1015)
    expect(switches()).toBe("normal")
  end)

  it("a blow on no named limb after the step keeps the set (Arcturus, 09:03:57 to 09:05:01 of 2026-12-16)", function()
    fresh({ Arcturus = { class = "Runewarden" } })
    walk(1)
    gameLine("Arcturus swings a Scimitar of Eagles at your right leg with all his might.")   -- 09:03:50.159
    sent = {}
    at(1005.7); gameLine("Arcturus swings a Scimitar of Eagles at you with all his might.")  -- 09:03:55.896
    at(1007.7); walk(2)                                                                      -- 09:03:57.868: normal then
    at(1010.5); gameLine("Arcturus swings a Scimitar of Eagles at you with all his might.")  -- 09:04:00.664
    at(1012.6); gameLine("Arcturus slashes into you with a Scimitar of Eagles!")             -- 09:04:02.801
    at(1024.6); gameLine("Arcturus slashes into your left leg with a Scimitar of Eagles.")   -- 09:04:14.751
    expect(switches()).toBe("")
    expect(set()).toBe("knights")
  end)

  it("our death ends it at once, and the 30 s with no blow still do", function()
    duel()
    at(1003); walk(2)
    gmcp.Char.Vitals.hp = "0"; classDetect.onDeath()
    expect(switches()).toBe("normal")
    expect(classDetect.state.leaveTimer).toBeNil()
    at(1100)
    expect(switches()).toBe("normal")
    duel()
    at(1025); walk(2)                                         -- 5 s before the 30 s of his last blow
    at(1030)
    expect(switches()).toBe("normal")
    at(1037)
    expect(switches()).toBe("normal")
  end)

  it("a new target takes over the set, and the old hold does not take it away", function()
    duel()
    at(1003); walk(2)
    at(1006); target = "Arcturus"; classDetect.onTargetChanged()
    expect(switches()).toBe("knights")
    at(1016)                                                  -- 1003 + 12 is past
    expect(switches()).toBe("knights")
    at(1031)                                                  -- and the 30 s of the old man's last blow
    expect(switches()).toBe("knights")
    expect(classDetect.state.attackerName).toBe("Arcturus")
    expect(classDetect.state.attackerClass).toBe("Runewarden")
    duel()                                                    -- the man who left, targeted again: his set, as before the hold
    at(1003); leaves("Proficy")
    at(1006); target = "Proficy"; classDetect.onTargetChanged()
    at(1016)
    expect(set()).toBe("infernal")
  end)

  it("an observed class of our target takes over too", function()
    duel()
    target = "Arcturus"
    at(1003); walk(2)
    at(1006); classDetect.observeClass("Arcturus", "Runewarden", "honours")
    expect(switches()).toBe("knights")
    at(1031)
    expect(switches()).toBe("knights")
    expect(classDetect.state.attackerSpec).toBeNil()
    duel()                                                    -- the man who left is seen to be a Paladin
    target = "Proficy"
    at(1003); leaves("Proficy")
    at(1006); classDetect.observeClass("Proficy", "Paladin", "honours")
    expect(classDetect.state.attackerSpec).toBeNil()          -- DWC was the Infernal's
    at(1016)
    expect(switches()).toBe("paladin")
  end)

  it("the man who left is targeted again and then another one: the old 30 s timer does not reset the new set", function()
    duel()
    at(1003); leaves("Proficy")
    at(1005); target = "Proficy"; classDetect.onTargetChanged()
    expect(classDetect.state.attackerSpec).toBe("DWC")        -- the same man in the same class keeps his spec
    at(1006); target = "Arcturus"; classDetect.onTargetChanged()
    expect(classDetect.state.attackerSpec).toBeNil()
    at(1031)
    expect(switches()).toBe("knights")
  end)

  it("the man who left is targeted again and is stored as another class now: his old spec goes", function()
    duel()
    at(1003); leaves("Proficy")
    ataxiaNDB.players.Proficy.class = "Paladin"
    at(1005); target = "Proficy"; classDetect.onTargetChanged()
    expect(classDetect.state.attackerClass).toBe("Paladin")
    expect(classDetect.state.attackerSpec).toBeNil()
  end)

  it("a new target of the same class has none of the old man's spec, also after his first hit", function()
    fresh({ Proficy = { class = "Infernal" }, Arcturus = { class = "Infernal" } })
    walk(1)
    gameLine("Proficy comes around with a terrible swing of a bastard sword toward your left leg.")
    expect(classDetect.state.attackerSpec).toBe("2H")
    at(1003); walk(2)
    expect(classDetect.state.attackerSpec).toBe("2H")
    at(1006); target = "Arcturus"; classDetect.onTargetChanged()
    expect(classDetect.state.attackerName).toBe("Arcturus")
    expect(classDetect.state.attackerSpec).toBeNil()
    at(1008); line = "Arcturus orders his hyena to attack you."
    classDetect.setAttackerClass("Arcturus", "Infernal")      -- what trigger 012 does: it names no spec
    expect(classDetect.state.attackerSpec).toBeNil()
    expect(set()).toBe("infernal")
  end)

  it("the bash set in force: the reset is at once and sends nothing", function()
    duel()
    ataxia_bashProfileActive = function() return true end
    at(1003); walk(2)
    expect(classDetect.state.leaveTimer).toBeNil()
    expect(classDetect.state.attackerName).toBeNil()
    at(1100)
    expect(switches()).toBe("")
  end)

  it("a bash set that came during the hold is left alone", function()
    duel()
    at(1003); walk(2)
    ataxia_bashProfileActive = function() return true end
    at(1100)
    expect(switches()).toBe("")
    expect(classDetect.state.attackerName).toBeNil()
  end)

  it("nobody tracked, or on normal already: no hold", function()
    fresh({ Arcturus = { class = "Magi" } })
    walk(1)
    line = "Arcturus forms a lash of fire and strikes you."
    classDetect.setAttackerClass("Arcturus", "Magi")          -- no Magi set on the server: the set is normal
    walk(2)
    expect(classDetect.state.leaveTimer).toBeNil()
    expect(classDetect.state.attackerClass).toBeNil()
    walk(3)
    expect(classDetect.state.leaveTimer).toBeNil()
    expect(#rows).toBe(0)
  end)

  it("a reload in the middle of the hold: it still ends, once", function()
    duel()
    at(1003); walk(2)
    dofile(LEVI .. "levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    classDetect.config.echoSwitches = false
    at(1014)
    expect(switches()).toBe("")
    at(1015)
    expect(switches()).toBe("normal")
    at(1100)
    expect(switches()).toBe("normal")
  end)

  it("a man who was only targeted and never hit us: no hold, the reset is at once", function()
    fresh({ Proficy = { class = "Infernal" } })
    walk(1)
    target = "Proficy"; classDetect.onTargetChanged()
    expect(switches()).toBe("infernal")
    at(1010); walk(2)
    expect(switches()).toBe("infernal normal")
    expect(classDetect.state.leaveTimer).toBeNil()
    -- A blow of 31 s ago is no blow of this fight.
    at(1011)
    target = "Proficy"; classDetect.onTargetChanged()
    ataxiaTemp.playerHitAt = 980
    walk(1)
    expect(classDetect.state.leaveTimer).toBeNil()
    expect(set()).toBe("normal")
    at(1012)
    -- His blow whose line names no class (trigger 032, the player-hit clock of deffing/008) is a blow: the hold.
    target = "Proficy"; classDetect.onTargetChanged()
    ataxiaTemp.playerHitAt = 1005
    walk(3)
    expect(classDetect.state.leaveTimer ~= nil).toBeTrue()
    expect(set()).toBe("infernal")
  end)

  it("a login is no blow: with the real player-hit clock the reset of a man we only targeted is at once", function()
    fresh({ Proficy = { class = "Infernal" } })
    dofile(LEVI .. "ataxia/deffing/008_PvE_Defences.lua")
    ataxiaTemp.pveLoginAt = 999
    walk(1)
    target = "Proficy"; classDetect.onTargetChanged()
    at(1010)
    expect(classDetect.attackerRecent(30)).toBeTrue()         -- the bash set still waits for the login
    walk(2)
    expect(switches()).toBe("infernal normal")
    expect(classDetect.state.leaveTimer).toBeNil()
  end)

  it("the word ENGAGE still keeps the whole fight over a room change", function()
    duel()
    engaged = true
    at(1003); walk(2)
    expect(classDetect.state.attackers.proficy).toBeTrue()
    expect(classDetect.state.leaveTimer).toBeNil()
  end)
end)

-- Review of v4.7.800: the real bash profile (ataxia/008) and the real player-hit clock (deffing/008) beside the engine.
describe("a hunt that starts on the class set of a man who does not fight us", function()
  local function hunt()
    fresh({ Proficy = { class = "Infernal" }, Arcturus = { class = "Runewarden" } })
    ataxiaBasher = { enabled = false }
    ataxia.settings.bashcuring = { enabled = true, installed = true, prioRev = 99, setname = "bash", active = false }
    ataxia_curingsetHas = function() return true end
    ataxia_prioBashReleased, ataxia_expectSwitch = nil, nil -- 002's, from an earlier test file: its table is not here
    dofile(LEVI .. "ataxia/ataxia/008_Bash_Curing_Profile.lua")
    dofile(LEVI .. "ataxia/deffing/008_PvE_Defences.lua")
    ataxia_bashMigrationCmds = function() return {} end
    walk(1)
    target = "Proficy"; classDetect.onTargetChanged()
    expect(set()).toBe("infernal")
  end

  it("he was only targeted, we hunt elsewhere: the end of the hunt goes to normal, also inside a hold", function()
    for _, hold in ipairs({ false, true }) do
      hunt()
      if hold then classDetect.state.leaveTimer = tempTimer(12, function() classDetect.resetToNormal() end) end
      at(1005); ataxia_bashProfileOn()
      expect(ataxia.settings.bashcuring.active).toBeTrue()
      expect(ataxia.settings.bashcuring.restoreTo).toBe("normal")
      at(1010); walk(2)
      at(1300); ataxia_bashProfileOff()
      expect(set()).toBe("normal")
      expect(switches()).toBe("infernal bash normal")
    end
  end)

  it("the switch to his set was dropped (two targets inside 0.5 s): the set of the man before him is not saved", function()
    hunt()
    at(1000.3); target = "Arcturus"; classDetect.onTargetChanged()
    expect(set()).toBe("infernal")
    at(1005); ataxia_bashProfileOn()
    expect(ataxia.settings.bashcuring.restoreTo).toBe("normal")
    at(1010); walk(2)
    at(1300); ataxia_bashProfileOff()
    expect(set()).toBe("normal")
    expect(switches()).toBe("infernal bash normal")
  end)

  it("he is still here and still our target: his set comes back", function()
    hunt()
    at(1005); ataxia_bashProfileOn()
    at(1300); ataxia_bashProfileOff()
    expect(set()).toBe("infernal")
  end)

  it("the end of a hunt put his set on (he was targeted during it): the next hunt does not save it either", function()
    hunt()
    at(1010); walk(2)
    ataxia_bashProfileOn()
    target = "Arcturus"; classDetect.onTargetChanged()
    at(1300); ataxia_bashProfileOff()
    expect(set()).toBe("knights")
    ataxia_bashProfileOn()
    expect(ataxia.settings.bashcuring.restoreTo).toBe("normal")
  end)

  it("a set that the player chose himself is still the one to go back to", function()
    hunt()
    classDetect.state.currentCuringset = "slowcuring"
    at(1005); ataxia_bashProfileOn()
    expect(ataxia.settings.bashcuring.restoreTo).toBe("slowcuring")
    hunt()                                                    -- also after a dropped switch
    at(1000.3); target = "Arcturus"; classDetect.onTargetChanged()
    classDetect.state.currentCuringset = "slowcuring"
    at(1005); ataxia_bashProfileOn()
    expect(ataxia.settings.bashcuring.restoreTo).toBe("slowcuring")
  end)
end)

describe("a switch that the 0.5 s delay dropped", function()
  it("another man strikes 0.3 s after our last switch: his next blow brings his set", function()
    duel()
    at(1003); leaves("Proficy")
    at(1006); target = "Arcturus"; classDetect.onTargetChanged()
    at(1006.3); cut("Proficy")
    expect(set()).toBe("knights")
    at(1008.3); cut("Proficy")
    expect(set()).toBe("infernal")
    at(1010.3); cut("Proficy")
    expect(switches()).toBe("knights infernal")
    expect(classDetect.state.switchDropped).toBeNil()         -- the retry ends the mark: his next blows ask for nothing
    classDetect.state.currentCuringset = "slowcuring"
    at(1012.3); cut("Proficy")
    expect(switches()).toBe("knights infernal")
  end)

  it("two targets inside 0.5 s, then a blow that proves no class from the knight we track", function()
    fresh({ Proficy = { class = "Infernal" }, Arcturus = { class = "Runewarden" } })
    walk(1)
    target = "Arcturus"; classDetect.onTargetChanged()
    at(1000.3); target = "Proficy"; classDetect.onTargetChanged()
    expect(set()).toBe("knights")
    at(1002); expect(classDetect.refreshKnight("Proficy")).toBeTrue()
    expect(set()).toBe("infernal")
  end)

  it("nothing was dropped: a blow leaves a set that the player chose himself alone", function()
    duel()
    classDetect.state.currentCuringset = "slowcuring"
    at(1005); cut("Proficy")
    expect(switches()).toBe("")
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load, io.exists, table.contains = tableSave, tableLoad, ioExists, tableContains
mock.reset()
if not ok then error(err) end
