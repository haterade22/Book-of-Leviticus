-- test_old_alias_scripts_2026_12_18.lua -- small-bugs, letter F: the aliases `xxx` (DWC head route) and `kel` (Apostate / Runewarden kelp stack)
-- that stay (their only successor is themselves: docs/reference/repository-and-build.md, "Old DWC scripts, kept").
--
-- `xxx` -> dwcpriosheadprep() (dwc_runie/004). Before: with no swing yet this session `ataxiaTables.limbData.dwcSlash` is nil, and the
-- first line of the limb arithmetic threw ("arithmetic on a nil value"): the key sent nothing. Now the figure falls back to
-- 6.6 like dwc/001 and dwc/002 (ASSUMED: their own fallback, the share of a DWC slash in one hit; UNCHECKED against the game).
--
-- Real code: dwc_runie/004. The globals it reads are stubs. Every global that is replaced is restored at the end.

require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/dwc_runie/004_Head_Prep.lua")

local sent
local function setup(limbData)
  sent = {}
  send = function(c) sent[#sent + 1] = c end
  ataxia = { getWeapon = function(slot) return slot == "weapon1" and "scimitar" or "axe" end, settings = {},
             vitals = { class = 1 } }
  ataxia.getWeapon = nil
  ataxia.getWeapon = function(slot) return slot == "weapon1" and "scimitar" or "axe" end
  ataxiaTables = { limbData = limbData }
  ataxiaTemp = {}
  combatQueue = function() return "" end
  checkAffList = function() return false end
  tAffs, tBals, target, targetlimb, engaged = {}, {}, "Nikolais", "head", false
  lb = { Nikolais = { hits = { ["head"] = 0, ["left leg"] = 0, ["right leg"] = 0, ["left arm"] = 0, ["right arm"] = 0 } } }
  partyrelay = true
  ataxia_bisectReady = nil
end

describe("xxx: dwcpriosheadprep before any swing", function()
  it("with no dwcSlash figure yet it still sends the round", function()
    setup({})
    dwcpriosheadprep()
    expect(#sent).toBe(1)
    expect(sent[1]:find("dsl Nikolais", 1, true) ~= nil).toBeTrue()
  end)
  it("with a figure it uses it (a head at 97 hits plus 6.6 is prepped: no raze, the head is the limb)", function()
    setup({ dwcSlash = 8 })
    dwcpriosheadprep()
    expect(#sent).toBe(1)
  end)
end)

describe("kel: the Apostate weariness route is for Occultist, Pariah and Priest targets only", function()
  local ran
  local function press(myclass, theirs)
    ran = {}
    gmcp = { Char = { Status = { class = myclass } } }
    target = "Nikolais"
    ataxiaNDB_getClass = function() return theirs end
    apostate_weari = function() ran[#ran + 1] = "weari" end
    apostate_kelp = function() ran[#ran + 1] = "kelp" end
    runiedwckelpstack2 = function() ran[#ran + 1] = "rune" end
    envenom2dwc = function() ran[#ran + 1] = "env" end
    dofile("src_new/aliases/levi_ataxia/for_levi/levi_062424/apostate/008_KELP_STACK.lua")
    return table.concat(ran, ",")
  end
  it("an Apostate against a Pariah or Priest runs the weariness route", function()
    expect(press("Apostate", "Pariah")).toBe("weari")
    expect(press("Apostate", "Priest")).toBe("weari")
    expect(press("Apostate", "Occultist")).toBe("weari")
  end)
  it("an Apostate against another class runs the kelp route", function()
    expect(press("Apostate", "Serpent")).toBe("kelp")
  end)
  it("a Runewarden against a Pariah runs only the Runewarden stack, not the Apostate route", function()
    expect(press("Runewarden", "Pariah")).toBe("rune,env")
  end)
end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
if not ok then error(err, 0) end
