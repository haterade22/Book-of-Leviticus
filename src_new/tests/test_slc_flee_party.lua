--- test_slc_flee_party.lua -- 2026-12-18: the self limb counter's both-arms flee does not start in a party.
---
--- Survival-first debate v3 ("Related fixes"): a flee of a FIXED direction takes us out of the room while the group fights on.
--- In a party (classDetect.groupHere(); its own test is in test_serpent_auto_evade.lua) handleBothArmsBrokenFlee says so in ONE line and sends nothing.
--- Runs the real script (self_limb_tracking/004_Defensive_Reactions.lua) through its real event handler, which is caught at
--- load time (the mock's killAnonymousEventHandler is a no-op, so a raiseEvent would also run copies left by other loads).

require("mock_mudlet")

local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/004_Defensive_Reactions.lua"
local GLOBALS = { "send", "tempTimer", "registerAnonymousEventHandler", "selfLimbDamage", "cecho", "leviEcho",
  "ataxiaEcho", "ataxia_selfLimbBroken", "classDetect" }
local ATAXIA = { "afflictions", "defences", "mnemosyne", "parrying" }

local sent, said, handler, saved, broken, party

local function begin(inParty)
  saved = { g = {}, a = {} }
  ataxia = ataxia or {}
  for _, k in ipairs(GLOBALS) do saved.g[k] = _G[k] end
  for _, k in ipairs(ATAXIA) do saved.a[k] = ataxia[k] end
  sent, said, handler = {}, {}, nil
  broken = { ["left arm"] = true, ["right arm"] = true }
  party = inParty
  selfLimbDamage = {
    config = { enabled = true, autoShield = false, shieldCooldown = 4, fleeDir = "n", fleeRooms = 2, fleeBurstDelay = 1,
      fleeRepeatInterval = 4, sscPriority = false, partyCallout = false, classDefenses = false, bothArmsFlee = true },
    reactions = { sscPrioSent = {} },
  }
  registerAnonymousEventHandler = function(event, fn)
    if event == "self limb threshold" then handler = fn end
    return 1
  end
  local okLoad, errLoad = pcall(dofile, SCRIPT)
  if not okLoad then error(tostring(errLoad)) end
  send = function(c) sent[#sent + 1] = c end
  tempTimer = function() return 1 end
  cecho = function() end
  ataxiaEcho = function() end
  leviEcho = function(tag, text) said[#said + 1] = tag .. "|" .. text end
  ataxia_selfLimbBroken = function(limb) return broken[limb] == true end
  classDetect = { groupHere = function() return party end }
  ataxia.afflictions, ataxia.defences, ataxia.mnemosyne, ataxia.parrying = {}, {}, nil, nil
end

local function finish()
  for _, k in ipairs(GLOBALS) do _G[k] = saved.g[k] end
  for _, k in ipairs(ATAXIA) do ataxia[k] = saved.a[k] end
end

local function run(inParty, fn)
  begin(inParty)
  local ok, err = pcall(fn)
  finish()
  if not ok then error(err, 0) end
end

describe("the both-arms flee and a party (2026-12-18)", function()
  it("alone: both arms broken starts the flee (a tumble goes out)", function()
    run(false, function()
      handler("self limb threshold", "right arm", "broken", 0)
      expect(selfLimbDamage.bothArmsFlee).toBe(true)
      expect(#said).toBe(0)
    end)
  end)

  it("in a party: no flee, nothing sent, ONE line that says why", function()
    run(true, function()
      handler("self limb threshold", "right arm", "broken", 0)
      expect(selfLimbDamage.bothArmsFlee == true).toBeFalse()
      expect(#sent).toBe(0)
      expect(#said).toBe(1)
      expect(said[1]:find("^slc|") ~= nil).toBeTrue()
      expect(said[1]:find("in a party", 1, true) ~= nil).toBeTrue()
      expect(said[1]:match("^[\1-\127]*$") ~= nil).toBeTrue()
      -- the left arm breaks again in the same fight: still one line
      handler("self limb threshold", "left arm", "broken", 0)
      expect(#said).toBe(1)
    end)
  end)

  it("in a party, an arm heals and breaks again: the line comes again", function()
    run(true, function()
      handler("self limb threshold", "right arm", "broken", 0)
      broken["right arm"] = false
      handler("self limb threshold", "right arm", "safe", 99)
      broken["right arm"] = true
      handler("self limb threshold", "right arm", "broken", 0)
      expect(#said).toBe(2)
    end)
  end)

  it("in a party but one arm only: nothing said", function()
    run(true, function()
      broken["left arm"] = false
      handler("self limb threshold", "right arm", "broken", 0)
      expect(#said).toBe(0)
    end)
  end)
end)
