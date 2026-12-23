--- test_sip_assess_2026_12_18.lua -- trigger 394 (a sip) raises the last health reading by 21 (small-bugs, letter C).
---
--- Before: the reading rose past 100 (a target at 90% sipping: 111), and a reading of ANOTHER player was raised when our
--- target sipped (the reading is per name: ataxiaTemp.lastAssessWho). What the line cannot tell stays as it was: "X takes a
--- drink from an oaken vial." (kb/raw/logs, 678 lines of the same form) does not name the elixir, so a mana or speed sip
--- raises the reading too (documented: .claude/classes/runewarden.md, "so a mana sip also counts"). 21 is the old model
--- value (UNCHECKED: no source in the repository).
---
--- Real code: the trigger body and its real pattern (trigger_lib), isTargeted (016). The other globals the body touches are stubs.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local PATH = "src_new/triggers/levi_ataxia/for_levi/leviticus/394_Sipped_Something.lua"

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedStarts = string.starts
string.starts = string.starts or function(s, p) return s:sub(1, #p) == p end
dofile("src_new/scripts/levi_ataxia/levi/ataxia/016_Targeting_Functions.lua")

local function fresh(tgt, reading, who)
  erAff, haveAff, tempTimer = function() end, function() return false end, function() return 1 end
  passiveFailsafe, restorePassiveCure, rw2h, pariah = nil, nil, nil, nil
  ataxia = { settings = {}, playersHere = {} }
  gmcp = { Room = { Players = {} } }
  ataxiaEcho, tempTrigger, killTrigger = function() end, function() return 1 end, function() end
  getEpoch = function() return 1000 end
  ataxiaTemp = { lastAssess = reading, lastAssessWho = who }
  target = tgt
end
local function sip(who)
  local l = who .. " takes a drink from an oaken vial."
  matches, line = TL.captures(TL.patterns(PATH), l), l
  assert(matches, "the line did not match")
  local fh = assert(io.open(PATH, "r")); local src = fh:read("*a"); fh:close()
  assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$"), "=" .. PATH))()
  matches, line = nil, nil
end

local okAll, errAll = pcall(function()

describe("394: a sip raises the last health reading", function()
  it("by 21 for the target's own reading", function()
    fresh("Agathon", 50, "Agathon"); sip("Agathon")
    expect(ataxiaTemp.lastAssess).toBe(71)
  end)
  it("never over 100", function()
    fresh("Agathon", 90, "Agathon"); sip("Agathon")
    expect(ataxiaTemp.lastAssess).toBe(100)
    fresh("Agathon", 100, "Agathon"); sip("Agathon")
    expect(ataxiaTemp.lastAssess).toBe(100)
  end)
  it("not when the reading is of somebody else (the old target's)", function()
    fresh("Agathon", 30, "Kaiden"); sip("Agathon")
    expect(ataxiaTemp.lastAssess).toBe(30)
  end)
  it("not when somebody else sips", function()
    fresh("Agathon", 30, "Agathon"); sip("Kaiden")
    expect(ataxiaTemp.lastAssess).toBe(30)
  end)
  it("a reading with no name (an older writer) is raised as before; no reading stays none", function()
    fresh("Agathon", 40, nil); sip("Agathon")
    expect(ataxiaTemp.lastAssess).toBe(61)
    fresh("Agathon", nil, nil); sip("Agathon")
    expect(ataxiaTemp.lastAssess).toBeNil()
  end)
end)

-- The target's other heals raised the bare `php` alone, so a finisher fired on a target that had just healed (2026-12-18).
-- Break-back: put `php = php + n` back into one of the three triggers.
describe("potash, VIGOUR and vitality raise the reading the finishers trust", function()
  local LEV = "src_new/triggers/levi_ataxia/for_levi/leviticus/target_health/"
  local function heal(file, l)
    matches, line = TL.captures(TL.patterns(LEV .. file), l), l
    assert(matches, "the line did not match: " .. l)
    local fh = assert(io.open(LEV .. file, "r")); local src = fh:read("*a"); fh:close()
    assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$"), "=" .. file))()
    matches, line = nil, nil
  end
  local HEALS = {
    { "002_Add_Health_to_Not_Bisect_-_Potash.lua", "%s eats a potash crystal.", 8 },
    { "004_Apostate_Vigour.lua", "%s flings his arms up to the heavens, and a booming laugh echoes from his mighty frame.", 20 },
    { "005_Vitality.lua", "%s swoons for a moment then rises again, flushed but strong.", 40 },
  }
  it("the target's own reading goes up, its time stays, and 100 is the top", function()
    for _, h in ipairs(HEALS) do
      fresh("Agathon", 30, "Agathon"); php = 30
      ataxiaTemp.lastAssessAt, ataxiaTemp.lastAssessHp, ataxiaTemp.lastAssessMax = 995, 1500, 5000
      heal(h[1], h[2]:format("Agathon"))
      expect(ataxiaTemp.lastAssess).toBe(30 + h[3])
      expect(ataxiaTemp.lastAssessHp).toBe(1500 + 50 * h[3])
      expect(ataxiaTemp.lastAssessAt).toBe(995)
      expect(php).toBe(30 + h[3])
      fresh("Agathon", 95, "Agathon"); php = 95
      heal(h[1], h[2]:format("Agathon"))
      expect(ataxiaTemp.lastAssess).toBe(100)
      expect(php).toBe(100)
    end
  end)
  it("not somebody else's heal, and not the old target's reading", function()
    for _, h in ipairs(HEALS) do
      fresh("Agathon", 30, "Agathon"); php = 30
      heal(h[1], h[2]:format("Kaiden"))
      expect(ataxiaTemp.lastAssess).toBe(30); expect(php).toBe(30)
      fresh("Agathon", 30, "Kaiden")
      heal(h[1], h[2]:format("Agathon"))
      expect(ataxiaTemp.lastAssess).toBe(30)
    end
  end)
end)

-- Issue #179: the two triggers that write the reading stamp whose it is and when, and only for our target.
describe("698 and 703: a health reading is of one person at one time", function()
  local LEV = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local function see(file, l)
    matches, line = TL.captures(TL.patterns(LEV .. file), l), l
    assert(matches, "the line did not match")
    deleteLine, cecho, ataxia_isClass = function() end, function() end, function() return false end
    local fh = assert(io.open(LEV .. file, "r")); local src = fh:read("*a"); fh:close()
    assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$"), "=" .. file))()
    matches, line = nil, nil
  end
  it("703: the hyena's reading carries the name and the time, so the finishers count it", function()
    fresh("Agathon", 90, "Kaiden")
    see("703_HYENA_SCENT.lua", "Agathon is at the crossroads on 1500 out of 5000.")
    expect(ataxiaTemp.lastAssess).toBe(30)
    expect(ataxiaTemp.lastAssessWho).toBe("Agathon")
    expect(ataxiaTemp.lastAssessAt).toBe(1000)
    expect(ataxiaTemp.lastAssessMax).toBe(5000)
    fresh("Agathon", 90, "Agathon")
    see("703_HYENA_SCENT.lua", "Kaiden is at the crossroads on 1500 out of 5000.")
    expect(ataxiaTemp.lastAssess).toBe(90)
  end)
  it("698: a look at a bystander leaves our target's health (php) alone", function()
    fresh("Agathon", 90, "Agathon"); php = 90
    see("698_Assess.lua", "You glance over Kaiden and see that his health is at 1500/5000")
    expect(php).toBe(90)
    see("698_Assess.lua", "You glance over Agathon and see that her health is at 1500/5000")
    expect(php).toBe(30)
    expect(ataxiaTemp.lastAssessWho).toBe("Agathon")
  end)
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
string.starts = savedStarts
if not okAll then error(errAll, 0) end
