--- test_shield_other_players_2026_12_18.lua -- a line about SOMEBODY ELSE's shield must not change the belief about our
--- target's shield (small-bugs, letter B).
---
--- Before: 335 ("The magical shield surrounding (.+) fades away."), 489 ("\w+ is not surrounded by a magical shield.") and
--- undead/003 ("The magical shield surrounding (\w+) shatters beneath the relentless hammering.") erased the target's shield
--- on any name; illusions/005 had a second pattern "Illusion" that matched any line with that word (a chat line too).
---
--- Real code: the three trigger bodies and their real patterns (trigger_lib), isTargeted (016). erAff is a recorder: what
--- matters here is whether the trigger calls it. Game lines: 335's fade line verbatim from kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt:266
--- (a mob), 489's from kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:129; the chat line of 005 is from
--- kb/raw/logs/ (a board listing, "Illusion policy change"; a chat line is the same case). The names of the players are CONSTRUCTED.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local LEVI = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local RAZED, NOSHIELD = LEVI .. "335_Mob_Razed.lua", LEVI .. "489_No_Shield.lua"
local ILLUSION, UNDEAD = LEVI .. "illusions/005_Illusion.lua", LEVI .. "undead/003_Shield.lua"

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedStarts = string.starts
string.starts = string.starts or function(s, p) return s:sub(1, #p) == p end
dofile("src_new/scripts/levi_ataxia/levi/ataxia/016_Targeting_Functions.lua")

local erased
local function fresh(target_)
  erased = {}
  erAff = function(what) erased[#erased + 1] = what end
  ataxia = { settings = {}, playersHere = {} }
  ataxiaTemp = {}
  ataxiaBasher = { enabled = false, shielded = true }
  ataxiaBasher_shieldDropped = nil
  gmcp = { Room = { Players = {} } }
  ataxiaEcho, tempTrigger, killTrigger = function() end, function() return 1 end, function() end
  getEpoch = function() return 1000 end
  tAffs, tshield, trebounding = { shield = true }, true, true
  target = target_
  -- a fresh "full name already named" state: a full-name target is matched by exact name only
end

-- The body of a trigger, run on a line, with the capture table Mudlet would build from the real patterns.
local function run(path, l)
  local caps = TL.captures(TL.patterns(path), l)
  if not caps then return false end
  matches, line = caps, l
  local fh = assert(io.open(path, "r")); local src = fh:read("*a"); fh:close()
  assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$"), "=" .. path))()
  matches, line = nil, nil
  return true
end
local function erasedShield()
  for _, w in ipairs(erased) do if w == "shield" then return true end end
  return false
end

local okAll, errAll = pcall(function()

describe("335: 'The magical shield surrounding X fades away.'", function()
  local FADE = "The magical shield surrounding Kaiden fades away."
  it("names somebody else: our target's shield and the basher's belief stay as they are", function()
    fresh("Agathon")
    expect(run(RAZED, FADE)).toBeTrue()
    expect(erasedShield()).toBeFalse()
    expect(ataxiaBasher.shielded).toBeTrue()
    expect(ataxiaTemp.ignoreCrits).toBeNil()
  end)
  it("names our target (the case is ignored): the shield is gone", function()
    fresh("Agathon")
    expect(run(RAZED, "The magical shield surrounding Agathon fades away.")).toBeTrue()
    expect(erasedShield()).toBeTrue()
    expect(ataxiaBasher.shielded).toBeFalse()
    fresh("agathon")
    run(RAZED, "The magical shield surrounding Agathon fades away.")
    expect(erasedShield()).toBeTrue()
  end)
  it("a mob's shield with a mob (number) target goes on as before: the belief of the basher drops", function()
    fresh(471967)
    run(RAZED, "The magical shield surrounding an undead colonel fades away.")
    expect(ataxiaBasher.shielded).toBeFalse()
  end)
  it("the gale line and the 'no more defences' line follow the same rule", function()
    for _, form in ipairs({ "The protective shield surrounding %s is blown away by the gale-force winds.", "%s has no more defences." }) do
      fresh("Agathon")
      expect(run(RAZED, form:format("Kaiden"))).toBeTrue()
      expect(erasedShield()).toBeFalse()
      expect(ataxiaBasher.shielded).toBeTrue()
      fresh("Agathon")
      run(RAZED, form:format("Agathon"))
      expect(erasedShield()).toBeTrue()
    end
  end)
  it("our own lines (a raze at the target) still erase", function()
    fresh("Agathon")
    run(RAZED, "You raze Agathon's magical shield with a mace.")
    expect(erasedShield()).toBeTrue()
  end)
end)

describe("489: 'X is not surrounded by a magical shield.'", function()
  it("somebody else: nothing is erased; our target: the shield is erased", function()
    fresh("Anzerloi")
    expect(run(NOSHIELD, "Kaiden is not surrounded by a magical shield.")).toBeTrue()
    expect(erasedShield()).toBeFalse()
    expect(run(NOSHIELD, "Anzerloi is not surrounded by a magical shield.")).toBeTrue() -- kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:129
    expect(erasedShield()).toBeTrue()
  end)
end)

describe("undead/003: 'The magical shield surrounding X shatters beneath the relentless hammering.'", function()
  it("somebody else: nothing is erased; our target: the shield is erased", function()
    fresh("Agathon")
    run(UNDEAD, "The magical shield surrounding Kaiden shatters beneath the relentless hammering.")
    expect(erasedShield()).toBeFalse()
    run(UNDEAD, "The magical shield surrounding Agathon shatters beneath the relentless hammering.")
    expect(erasedShield()).toBeTrue()
  end)
  it("the trigger is live (its folders are on)", function()
    expect((TL.isLive(UNDEAD))).toBeTrue()
    expect((TL.isLive(NOSHIELD))).toBeTrue()
    expect((TL.isLive(RAZED))).toBeTrue()
    expect((TL.isLive(ILLUSION))).toBeTrue()
  end)
end)

-- A multiline trigger: Mudlet gives its captures in `multimatches` and leaves `matches` as it was.
describe("illusions/004: an illusion of a shield", function()
  local SHIELD_ILL = LEVI .. "illusions/004_Shield_Illusion.lua"
  local function shown(who)
    local l = "A nearly invisible magical shield forms around " .. who .. "."
    local pats = TL.patterns(SHIELD_ILL)
    matches, multimatches = { "x", "Agathon" }, { { "** Illusion **" }, assert(TL.captures({ pats[2] }, l)) }
    local fh = assert(io.open(SHIELD_ILL, "r")); local src = fh:read("*a"); fh:close()
    assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))()
    matches, multimatches = nil, nil
  end
  -- Break-back: the two lines after the check (the shield was erased for any name).
  it("on somebody else: our target's shield stays", function()
    fresh("Agathon")
    shown("Kaiden")
    expect(erasedShield()).toBeFalse()
  end)
  -- Break-back: `matches[2]` in place of `multimatches[2][2]`.
  it("on our target: the shield is taken off", function()
    fresh("Kaiden")
    shown("Kaiden")
    expect(erasedShield()).toBeTrue()
  end)
end)

describe("illusions/005: only the game's own '** Illusion **' line", function()
  it("the marker line matches; a chat line or a skill list with the word does not", function()
    local pats = TL.patterns(ILLUSION)
    expect(TL.anyMatches(pats, "** Illusion **")).toBeTrue()
    expect(TL.anyMatches(pats, "Tecton the Terraformer         Illusion policy change")).toBeFalse()
    expect(TL.anyMatches(pats, "Illusion             Create an illusion of your choosing.")).toBeFalse()
    expect(TL.anyMatches(pats, "Kaiden says, \"Illusion!\"")).toBeFalse()
  end)
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
string.starts = savedStarts
if not okAll then error(errAll, 0) end
