-- test_prioaff_defer_2026_12_16.lua -- the REAL door (algedonic_defense_1.0/001) while paralysed (review 2026-12-16, M2, M3, LOW a-c)
--
-- A prioaff that yields to paralysis is DEFERRED, not dropped: it goes out when paralysis is cured, if the affliction is still
-- on. A deliberate choice keeps its old send against a player and yields only while bashing. The Bravado line takes back the
-- recklessness order. All test files share one Lua state: every global replaced here is put back.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local realContains = table.contains
table.contains = function(t, val)
  for _, v in pairs(t) do if v == val then return true end end
  return false
end

local SCRIPT = "src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua"
local sent, now
local function fresh(affs, bashing)
  sent, now = {}, 1000
  ataxia = { afflictions = affs or {}, defences = {} }
  ataxiaTemp = {}
  ataxiaBasher = { enabled = bashing and true or false }
  -- The REAL rule of v4.7.708 (deffing/008), driven by the bash set's state.
  ataxia.settings = { bashcuring = { active = bashing and true or false, setname = "bash" } }
  ataxia_curingsetHas = function() return true end
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/008_PvE_Defences.lua")
  Algedonic = { whatcures = { ash = { "confusion" }, goldenseal = { "impatience", "recklessness" } } }
  registerAnonymousEventHandler = function() return 1 end
  killAnonymousEventHandler = function() end
  getEpoch = function() return now end
  affed = function(a) return ataxia.afflictions[a] end
  send = function(c, echo) sent[#sent + 1] = { c, echo } end
  dofile(SCRIPT)
end
local function cmds()
  local t = {}
  for _, s in ipairs(sent) do t[#t + 1] = s[1] end
  return table.concat(t, "|")
end

local ok, err = pcall(function()
describe("a deliberate choice, while bashing, paralysed: deferred, then sent quiet", function()
  it("sends nothing while paralysed, and the order after the cure", function()
    fresh({ paralysis = true, impatience = true }, true)
    local s, how = ataxia_prioAffChosen("impatience", true)
    expect(how).toBe("deferred")
    expect(#sent).toBe(0)
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(cmds()).toBe("curing prioaff impatience")
    expect(sent[1][2]).toBe(false) -- quiet, as the handler sent it before (LOW b)
  end)

  it("forgets the order when its own affliction is cured first", function()
    fresh({ paralysis = true, impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
    ataxia.afflictions.impatience = nil
    ataxia_prioDeferredCured("impatience")
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
  end)

  it("drops an order older than the wait limit, and one whose affliction is gone", function()
    fresh({ paralysis = true, impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
    now = now + 31
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
  end)

  it("not paralysed: goes out at once, quiet", function()
    fresh({ impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
    expect(cmds()).toBe("curing prioaff impatience")
    expect(sent[1][2]).toBe(false)
  end)
end)

describe("the PvE rule is ataxia_pveListOn, not the basher flag (v4.7.708)", function()
  it("basher on, but the server is away on another set: the old bare send, no deferral", function()
    fresh({ paralysis = true, impatience = true }, true)
    ataxia.settings.bashcuring.away = "normal"
    ataxia_prioAffChosen("impatience", true)
    expect(cmds()).toBe("curing prioaff impatience")
  end)
end)

describe("the deferred order is checked again at send time (review 2026-12-16, LOW)", function()
  it("not in PvE any more: nothing goes out", function()
    fresh({ paralysis = true, impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
    ataxia.settings.bashcuring.active = false
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
  end)
  it("a class rule took the slot after the cure: nothing goes out", function()
    fresh({ paralysis = true, impatience = true, asthma = true }, true)
    ataxia_prioAffChosen("impatience", true)
    ataxiaTemp.prioSlot = { aff = "asthma", yields = false, ours = true }
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
  end)
  it("paralysis's own order in the slot is no holder", function()
    fresh({ paralysis = true, impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
    ataxiaTemp.prioSlot = { aff = "paralysis", yields = false, ours = true }
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(cmds()).toBe("curing prioaff impatience")
  end)
  it("death, login and reload clear the waiting orders", function()
    fresh({ paralysis = true, impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
    ataxia_prioDeferredClear()
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
    fresh({ paralysis = true, impatience = true }, true)
    ataxia_prioAffChosen("impatience", true)
        dofile(SCRIPT) -- a reload of the file
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
  end)
  it("the death and the login call it", function()
    local function body(path, pat)
      local fh = assert(io.open(path, "rb")); local t = fh:read("*a"); fh:close()
      return t:match(pat)
    end
    local base = "src_new/scripts/levi_ataxia/levi/ataxia/"
    local d = body(base .. "genrunning/001_Bashing_API.lua", "function ataxiaBasher_onDeath%(verified%).-\nend\n")
    expect(d:find("ataxia_prioDeferredClear", 1, true) ~= nil).toBeTrue()
    local l = body(base .. "login/001_Login_Function.lua", "function levilogin%(%).-ataxiaToggle")
    expect(l:find("ataxia_prioDeferredClear", 1, true) ~= nil).toBeTrue()
  end)
  it("a deferred recklessness order stamps the throttle", function()
    fresh({ paralysis = true, recklessness = true }, true)
    ataxia_prioAff("recklessness", true, nil, { defer = true })
    now = now + 2
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(cmds()).toBe("curing prioaff recklessness")
    expect(ataxiaTemp.recklessPrioAt).toBe(now)
  end)
end)

describe("Bravado with a PREDICTED recklessness (no flag): the release still goes out", function()
  it("prioRelease(aff, true) sends prioaff none although the affliction is not in the table", function()
    fresh({}, true)
    ataxia_prioAff("recklessness", true)
    ataxia_prioRelease("recklessness", true)
    expect(cmds()).toBe("curing prioaff recklessness|curing prioaff none")
  end)
  it("without the flag it would stay silent (the old rule), and the handler passes it", function()
    fresh({}, true)
    ataxia_prioAff("recklessness", true)
    ataxia_prioRelease("recklessness")
    expect(cmds()).toBe("curing prioaff recklessness")
    local fh = assert(io.open("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/004_Parsers.lua", "rb"))
    local t = fh:read("*a"); fh:close()
    expect(t:find('ataxia_prioRelease("recklessness", true)', 1, true) ~= nil).toBeTrue()
  end)
end)

describe("against a player the deliberate choice keeps its old send (LOW a)", function()
  it("paralysed, not bashing: the bare quiet send goes at once", function()
    fresh({ paralysis = true, impatience = true }, false)
    ataxia_prioAffChosen("impatience", true)
    expect(cmds()).toBe("curing prioaff impatience")
    expect(sent[1][2]).toBe(false)
  end)
  it("darkshade keeps its echo", function()
    fresh({ paralysis = true, darkshade = true }, false)
    ataxia_prioAffChosen("darkshade", false)
    expect(cmds()).toBe("curing prioaff darkshade")
    expect(sent[1][2]).toBeNil()
  end)
end)

describe("the Bravado line takes back the recklessness order (M3)", function()
  it("a sent order is released; a waiting one is dropped", function()
    fresh({ recklessness = true }, true)
    ataxia_prioAff("recklessness", true, nil, { defer = true })
    expect(cmds()).toBe("curing prioaff recklessness")
    ataxia_prioDeferredDrop("recklessness")
    ataxia_prioRelease("recklessness")
    expect(cmds()).toBe("curing prioaff recklessness|curing prioaff none")
    fresh({ paralysis = true, recklessness = true }, true)
    ataxia_prioAff("recklessness", true, nil, { defer = true })
    ataxia_prioDeferredDrop("recklessness")
    ataxia.afflictions.paralysis = nil
    ataxia_prioDeferredCured("paralysis")
    expect(#sent).toBe(0)
  end)
  it("the Bravado handler makes both calls", function()
    local fh = assert(io.open("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/004_Parsers.lua", "rb"))
    local text = fh:read("*a"); fh:close()
    local body = text:match("function M%.onBravadoSeen%(%).-\nend\n")
    expect(body:find('ataxia_prioRelease("recklessness", true)', 1, true) ~= nil).toBeTrue()
    expect(body:find('ataxia_prioDeferredDrop("recklessness")', 1, true) ~= nil).toBeTrue()
  end)
end)
end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.contains = realContains
if not ok then error(err, 0) end
