--- test_knight_lines_2026_12_21.lua -- a knight's blows that no class trigger read
--
-- OURS: kb/raw/logs/ours/2026-12-16_085948_Arcturus.log (Runewarden, two scimitars) and 2026-12-18_133723_Proficy.log
-- (Infernal, sword and shield). The slash and the swing on a named limb, the throat, the temple and the ribs matched nothing; the
-- blows on no named limb said only "somebody is on us". Their real rows run through the real triggers and the real engine.
-- An attacker whose class the player database does not have is never stored as a knight by these lines.
-- Every global this file changes is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableSave, tableLoad, ioExists, tableContains = table.save, table.load, io.exists, table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local DIR = "src_new/triggers/levi_ataxia/for_levi/leviticus/determine_class/"
local LOGS = "kb/raw/logs/ours/"

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local TRIGGERS = {}
for _, f in ipairs({ "011_Knight_DWC_Class_Grab", "028_Knight_2H_Class_Grab", "029_Knight_SnB_Class_Grab",
  "030_Knight_DWB_Class_Grab", "032_Someone_Hit_Us" }) do
  local p = DIR .. f .. ".lua"
  TRIGGERS[#TRIGGERS + 1] = { name = f:sub(1, 3), pats = TL.patterns(p),
    body = assert(loadstring(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) }
end

local now, timers, danger
local function fresh(players)
  mock.reset()
  now, timers, danger = 1000, {}, {}
  local ids = 0
  getEpoch = function() return now end
  tempTimer = function(d, fn) ids = ids + 1; timers[ids] = { at = now + d, fn = fn }; return ids end
  killTimer = function(id) timers[id] = nil end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  raiseEvent = function() end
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

local LIMB = {
  { "Arcturus slashes into your head with a Scimitar of Eagles.", "Arcturus", "DWC" },
  { "Arcturus swings a Scimitar of Eagles at your left leg with all his might.", "Arcturus", "DWC" },
  { "Proficy drives the edge of his shield into your throat, cutting off your air supply.", "Proficy", "SnB" },
  { "Proficy swings his shield around, smashing your temple with a backhanded blow.", "Proficy", "SnB" },
  { "Proficy draws a blackened cavalry shield with ivory accents back, then lunges forward with a savage strike to your ribs.", "Proficy", "SnB" },
}
local NOLIMB = {
  "Arcturus slashes into you with a Scimitar of Eagles!",
  "Arcturus swings a Scimitar of Eagles at you with all his might.",
  "Lightning-quick, Arcturus jabs you with a Scimitar of Eagles.",
  "The blade of Arcturus is a blur as he moves forward, slicing into you.",
}

local ok, err = pcall(function()

describe("the knight lines of 2026-12-21", function()
  it("each new line names the class that the player database has, with the spec", function()
    for _, row in ipairs(LIMB) do
      for class, want in pairs({ Runewarden = "knights", Infernal = "infernal", Paladin = "paladin", Unnamable = "unnamable" }) do
        fresh({ [row[2]] = { class = class } })
        gameLine(row[1])
        expect(classDetect.state.attackerName).toBe(row[2])
        expect(classDetect.state.attackerClass).toBe(class)
        expect(classDetect.state.attackerSpec).toBe(row[3])
        expect(set()).toBe(want)
      end
    end
  end)

  it("an attacker with no knight's class on record gets none: nothing stored, no set, still an attacker", function()
    for _, row in ipairs(LIMB) do
      for _, stored in ipairs({ "none", "Unknown", "Magi" }) do
        fresh(stored ~= "none" and { [row[2]] = { class = stored } } or {})
        gameLine(row[1])
        local rec = ataxiaNDB.players[row[2]]
        expect(rec and rec.class or "none").toBe(stored)
        expect(rec and rec.classAt).toBeNil()
        expect(classDetect.state.attackerClass).toBeNil()
        expect(set()).toBe("normal")
        expect(danger[1]).toBe(row[2])
        expect(#danger).toBe(1)
      end
    end
  end)

  it("a blow on no named limb keeps the timer and the set of the knight we track, and stores nothing", function()
    for _, text in ipairs(NOLIMB) do
      fresh({ Arcturus = { class = "Runewarden" } })
      gameLine("Lightning-quick, Arcturus jabs your left leg with a Scimitar of Eagles.")
      local stamp = ataxiaNDB.players.Arcturus.classAt
      expect(set()).toBe("knights")
      at(1025)
      expect(gameLine(text)).toBe("032")
      at(1050)                                              -- 50 s after the class line, 25 s after the blow
      expect(set()).toBe("knights")
      expect(classDetect.state.attackerClass).toBe("Runewarden")
      expect(classDetect.state.attackerSpec).toBe("DWC")
      expect(ataxiaNDB.players.Arcturus.classAt).toBe(stamp)
      at(1056)
      expect(set()).toBe("normal")
    end
  end)

  it("the same blow of somebody else changes nothing but the count of who is on us", function()
    for _, text in ipairs(NOLIMB) do
      fresh({ Proficy = { class = "Infernal" }, Arcturus = { class = "Runewarden" } })
      gameLine("The blade of Proficy is a blur as he moves forward, slicing into your torso.")
      at(1025)
      danger = {}
      gameLine(text)
      expect(danger[1]).toBe("Arcturus")
      expect(classDetect.state.attackerName).toBe("Proficy")
      at(1031)                                              -- Proficy's own 30 s
      expect(set()).toBe("normal")
    end
  end)

  it("a tracked attacker who is no knight is not refreshed by a knight's line", function()
    fresh({ Arcturus = { class = "Serpent" } })
    line = "Arcturus quickly pricks you with his dirk."
    classDetect.setAttackerClass("Arcturus", "Serpent")
    expect(classDetect.refreshKnight("Arcturus")).toBeFalse()
    expect(classDetect.refreshKnight(nil)).toBeFalse()
    at(1025)
    gameLine("Arcturus slashes into you with a Scimitar of Eagles!")
    at(1031)
    expect(set()).toBe("normal")
  end)

  it("an ally's victim is not us: the same lines on somebody else match nothing", function()
    fresh({ Proficy = { class = "Infernal" } })
    for _, text in ipairs({
      "Arcturus slashes into Tabethys with a Scimitar of Eagles.",
      "Arcturus swings a Scimitar of Eagles at Akri with all his might.",
      "Proficy swings his shield around, smashing the temple of Akri with a backhanded blow.",
      "Proficy draws a driftwood shield back, then lunges forward with a savage strike to the ribs of Maldrantus.",
      "Proficy drives the edge of a timeless Mhaldorian buckler into the throat of Akri.",
      "The blade of Proficy is a blur as he moves forward, slicing into Akri.",
    }) do expect(gameLine(text)).toBe("") end
  end)

  it("in both logs every blade and shield row of these forms is read now", function()
    fresh({ Arcturus = { class = "Runewarden" }, Proficy = { class = "Infernal" } })
    local forms = {
      { "2026-12-16_085948_Arcturus.log", "^Arcturus slashes into you" }, { "2026-12-16_085948_Arcturus.log", "^Arcturus swings .* at you" },
      { "2026-12-18_133723_Proficy.log", "^The blade of Proficy is a blur .* into you" },
      { "2026-12-18_133723_Proficy.log", "^Proficy drives the edge of .* into your throat" },
      { "2026-12-18_133723_Proficy.log", "^Proficy swings his shield around, smashing your temple" },
      { "2026-12-18_133723_Proficy.log", "^Proficy draws .* strike to your ribs" },
    }
    local want, texts = { 122, 133, 67, 8, 5, 11 }, {}
    for i, f in ipairs(forms) do
      texts[f[1]] = texts[f[1]] or read(LOGS .. f[1])
      local n = 0
      for text in texts[f[1]]:gmatch("[%d:.]+ | ([^\r\n]+)") do
        if text:find(f[2]) then
          n = n + 1
          if gameLine(text) == "" then error("no trigger reads: " .. text) end
        end
      end
      expect(n).toBe(want[i])
    end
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
