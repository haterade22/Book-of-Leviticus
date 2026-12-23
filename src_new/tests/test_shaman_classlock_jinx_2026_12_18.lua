-- test_shaman_classlock_jinx_2026_12_18.lua -- small-bugs, letter D: the classlock jinx against a class whose blocker is voyria.
--
-- Before: shaman/028 (classlock, jinx charged) sent `jinx <classAff> plague <t>` with classAff = the curse word of the blocker.
-- For voyria that word is "plague" (getLockingAffliction: Apostate, Pariah, Bard, Priest), so the round was `jinx plague plague`:
-- one affliction in two slots. Now the second slot is the first affliction of GROUP_PRIORITY the target lacks. The other classes
-- keep `jinx <blocker> plague`. `JINX <curse1> <curse2> <target>` combines two curses (kb/classes/shaman.md:120).
--
-- Real code: the Shaman offense (shaman/028) and the group engine (ataxia/012). Files share ONE Lua state: every global is restored.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains
table.contains = table.contains or function(t, v)
  for _, x in pairs(t or {}) do if x == v then return true end end
  return false
end

local ENGINE = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua"
local SHAMAN = "src_new/scripts/levi_ataxia/levi/levi_scripts/shaman/028_Shaman_Offense.lua"

local ok, err = pcall(function()

ataxiaGroupLock, shamanOffense = nil, nil
ataxiaTemp = {}
getEpoch = function() return 100 end
ataxiaEcho = function() end
registerAnonymousEventHandler = nil
assert(pcall(dofile, ENGINE))

local affs
local function setup(have, word, name)
  shamanOffense = nil
  assert(pcall(dofile, SHAMAN))
  target = "Nikolais"
  affs = {}
  for _, a in ipairs(have) do affs[a] = true end
  tAffs, tBals = { bleed = 0 }, {}
  affConfigV3, haveAffV3, getAffProbabilityV3 = nil, nil, nil
  haveAff = function(a) return affs[a] and true or false end
  getLockingAffliction = function(kind) return kind == "name" and name or word end
  combatQueue = function() return "" end
  curseCharge = 0
  ataxiaTemp = { canJinx = true, relapse = true }
  ataxia = { playersHere = { "Nikolais" }, settings = {}, afflictions = {} }
  gmcp = nil
  shaman = { spiritisbound = function() return false end }
  shamanOffense.state.mode = "lock"
  shamanOffense.state.strategy = "lock"
  shamanOffense.state.dollTarget = "Nikolais"
  shamanOffense.state.swiftFired, shamanOffense.state.jinxUsedThisCycle = false, false
  ataxia_isFriend, ataxiaNDB_getClass, ataxiaNDB_getCitizenship = nil, nil, nil
  send = function() end
end
local TRUELOCK = { "asthma", "anorexia", "slickness", "impatience", "paralysis" }
local function plus(list, extra)
  local out = {}
  for _, a in ipairs(list) do out[#out + 1] = a end
  for _, a in ipairs(extra or {}) do out[#out + 1] = a end
  return out
end

describe("Shaman classlock jinx: the second slot", function()
  it("a voyria class (blocker word plague): the jinx pairs plague with the first affliction the target lacks", function()
    setup(TRUELOCK, "plague", "voyria")
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("classlock")
    expect(shamanOffense.buildAttack()).toBe("stand;jinx plague weariness Nikolais")
    setup(plus(TRUELOCK, { "weariness", "clumsiness" }), "plague", "voyria")
    shamanOffense.computeStrategy()
    expect(shamanOffense.buildAttack()).toBe("stand;jinx plague stupid Nikolais")
  end)
  it("another class (weariness): the jinx is the blocker and plague, as before", function()
    setup(TRUELOCK, "weariness", "weariness")
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("classlock")
    expect(shamanOffense.buildAttack()).toBe("stand;jinx weariness plague Nikolais")
  end)
end)

end)

table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
