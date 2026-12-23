--- test_v451_triggers.lua
-- v4.7.451: STRIKE TEMPLE gives dizziness on a broken head (Striking 270, 2026-10-23), and the
-- DWB flail expend trigger 011 (pattern type).
-- v4.7.687: STRIKE EYES gives hallucinations on a broken head only (the same post), and no flail
-- expend re-adds its affliction on a blind timer (Weaponmastery 93).

local L = require("trigger_lib")

local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local TEMPLE = T .. "striking/008_Stupidity_(temple).lua"
local EYES = T .. "striking/009_Hallucinations_(eyes).lua"
local ARMS2 = T .. "expend_afflictions/011_DWB_Arms_-_Affliction_2_-_Flails.lua"

local _before = {}
for k, v in pairs(_G) do _before[k] = v end
assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua"))

local _saved = { tarAffed = tarAffed, isTargeted = isTargeted, tempTimer = tempTimer,
  send = send, matches = matches, tAffs = tAffs, target = target, partyrelay = partyrelay }

local given, sent, timers
local function reset(head)
  given, sent, timers = {}, {}, {}
  tarAffed = function(a) given[#given + 1] = a end
  isTargeted = function() return true end
  send = function(c) sent[#sent + 1] = c end
  tempTimer = function(_, code) timers[#timers + 1] = code end
  tAffs, lb = { damagedhead = head or nil }, nil
  target, partyrelay = "Bob", false
  ataxia = ataxia or {}; ataxia.afflictions = ataxia.afflictions or {}
end
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

describe("STRIKE TEMPLE (v4.7.451)", function()
  it("gives stupidity only on an unbroken head", function()
    reset(false); matches = { "", "Bob" }
    dofile(TEMPLE)
    expect(has(given, "stupidity")).toBeTrue()
    expect(has(given, "dizziness")).toBeFalse()
  end)

  it("also gives dizziness on a broken head", function()
    reset(true); matches = { "", "Bob" }
    dofile(TEMPLE)
    expect(has(given, "stupidity")).toBeTrue()
    expect(has(given, "dizziness")).toBeTrue()
  end)

  it("relays both on a broken head, in the two-affliction party form", function()
    reset(true); partyrelay = true; matches = { "", "Bob" }
    dofile(TEMPLE)
    expect(has(sent, "pt Bob: stupidity and dizziness")).toBeTrue()
  end)
end)

describe("STRIKE EYES (v4.7.687)", function()
  it("a whole head: no hallucinations, and no party call for them", function()
    reset(false); partyrelay = true; matches = { "", "Bob" }
    dofile(EYES)
    expect(#given).toBe(0)
    expect(#sent).toBe(0)
  end)

  it("the limb counter knows a head that broke while a leg was broken (632 records the leg only)", function()
    reset(false); lb = { Bob = { hits = { head = 100, ["left leg"] = 100 } } }; matches = { "", "Bob" }
    dofile(EYES)
    expect(has(given, "hallucinations")).toBeTrue()
    reset(false); lb = { Bob = { hits = { head = 100 } } }; matches = { "", "Bob" }
    dofile(TEMPLE)
    expect(has(given, "dizziness")).toBeTrue()
    reset(false); lb = { Bob = { hits = { head = 99 } } }; matches = { "", "Bob" }
    dofile(EYES)
    expect(#given).toBe(0)
  end)

  it("a broken head, damaged or mangled: hallucinations, and the call", function()
    for _, level in ipairs({ "damagedhead", "mangledhead" }) do
      reset(false); tAffs = { [level] = true }; partyrelay = true; matches = { "", "Bob" }
      dofile(EYES)
      expect(has(given, "hallucinations")).toBeTrue()
      expect(has(sent, "pt Bob: hallucinations")).toBeTrue()
    end
  end)
end)

describe("DWB flail expend triggers (v4.7.451, v4.7.687)", function()
  -- Each row: the file, the affliction of the expend (ABADMIN 2101).
  local FLAILS = {
    { "006_DWB_Arms_-_Affliction_-_Flails.lua", "paralysis" }, { "007_DWB_Legs_-_Affliction_-_Flails.lua", "clumsiness" },
    { "008_DWB_Head_-_Affliction_-_Flails.lua", "healthleech" }, { "009_DWB_Torso_-_Affliction_-_Flails.lua", "asthma" },
    { "010_DWB_Torso_-_Affliction_2_-_Flails.lua", "asthma" }, { "011_DWB_Arms_-_Affliction_2_-_Flails.lua", "paralysis" },
    { "012_DWB_Head_-_Affliction_2_-_Flails.lua", "healthleech" },
  }
  -- The lines of 010, 011 and 012 show for any hit in the room (kb/raw/logs/ours/2026-10-27_112717_Tabethys.log:3370,
  -- 3488; 2026-11-03_102138_Tabethys.log:1533); 002 is 010's line with the morningstar. 006 to 009 are our own hits,
  -- built from their patterns.
  local LINES = {
    ["002_DWB_Torso_-_Affliction_-_Morningstars.lua"] = "%s doubles over as the morningstar savagely crunches into his ribcage.",
    ["006_DWB_Arms_-_Affliction_-_Flails.lua"] = "Your flail rips at the left arm of %s, leaving it a raw and bloody mess.",
    ["007_DWB_Legs_-_Affliction_-_Flails.lua"] = "Your blow smashes into the kneecaps of %s, sending him staggering wildly.",
    ["008_DWB_Head_-_Affliction_-_Flails.lua"] = "You feel your blow land with a brutal crunch to the side of %s's head.",
    ["009_DWB_Torso_-_Affliction_-_Flails.lua"] = "Your blow crunches home into the chest of %s.",
    ["010_DWB_Torso_-_Affliction_2_-_Flails.lua"] = "%s doubles over as the flail savagely crunches into his ribcage.",
    ["011_DWB_Arms_-_Affliction_2_-_Flails.lua"] = "The wet crunch of bone can be heard as the flail smashes into the left arm of %s.",
    ["012_DWB_Head_-_Affliction_2_-_Flails.lua"] = "%s staggers back as the flail catches him a glancing blow to the head.",
  }
  it("a hit on a bystander marks nothing on our target, through the real pattern", function()
    local saved = { twohanded_armsHit, twohanded_torsoHit, twohanded_headHit, ataxiaTemp }
    for file, text in pairs(LINES) do
      local path = T .. "expend_afflictions/" .. file
      expect(L.isLive(path)).toBeTrue()
      for _, who in ipairs({ "Ada", "Bob" }) do
        reset(); partyrelay = true
        isTargeted = function(n) return n == "Bob" end
        local hit = 0
        ataxiaTemp = { fractures = {} }
        twohanded_armsHit = function() hit = hit + 1 end
        twohanded_torsoHit, twohanded_headHit = twohanded_armsHit, twohanded_armsHit
        matches = assert(L.captures(L.patterns(path), text:format(who)), file)
        dofile(path)
        local marks = #given + #sent + hit
        if who == "Ada" and marks > 0 then error(file .. " marks our target on a bystander's hit") end
        if who == "Bob" and marks == 0 then error(file .. " says nothing about our own target") end
      end
    end
    twohanded_armsHit, twohanded_torsoHit, twohanded_headHit, ataxiaTemp = saved[1], saved[2], saved[3], saved[4]
  end)

  it("each of the seven gives its affliction once, and no timer gives it back", function()
    local saved = { twohanded_armsHit, twohanded_torsoHit, twohanded_headHit, ataxiaTemp }
    for _, row in ipairs(FLAILS) do
      reset(); matches = { "", "Bob" }
      ataxiaTemp = { fractures = {} }
      twohanded_armsHit = function() end; twohanded_torsoHit, twohanded_headHit = twohanded_armsHit, twohanded_armsHit
      dofile(T .. "expend_afflictions/" .. row[1])
      expect(has(given, row[2])).toBeTrue()
      expect(#timers).toBe(0)
    end
    twohanded_armsHit, twohanded_torsoHit, twohanded_headHit, ataxiaTemp = saved[1], saved[2], saved[3], saved[4]
  end)

  it("011's pattern is a regex trigger and matches its line", function()
    local pats = L.patterns(ARMS2)
    expect(pats[1].type).toBe(1)
    expect(L.matches(pats[1].pat, pats[1].type,
      "The wet crunch of bone can be heard as the flail smashes into the left arm of Bob.")).toBeTrue()
  end)
end)

tarAffed, isTargeted, tempTimer, send = _saved.tarAffed, _saved.isTargeted, _saved.tempTimer, _saved.send
matches, tAffs, target, partyrelay = _saved.matches, _saved.tAffs, _saved.target, _saved.partyrelay
for k in pairs(_G) do if _before[k] == nil then _G[k] = nil end end
for k, v in pairs(_before) do _G[k] = v end
