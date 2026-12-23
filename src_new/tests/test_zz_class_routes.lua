-- Gate: every class with a solo PvP dispatch in levi_scripts has a branch in `zz` (2026-12-16).
-- The Bard (bard.dispatchOne/dispatchTwo) and the Pariah (pariah.dispatch) offenses had no key at all: the
-- maintainer's live profile has no alias that calls them either (coordinator, 2026-12-16).
-- Discovery: each `function <name>.dispatch(`, `<name>.dispatch.run(` or `<name>.dispatchOne(` defined in
-- src_new/scripts/levi_ataxia/levi/levi_scripts. A name that is not a solo PvP round goes in EXEMPT with its reason.
-- Not discovered (legacy names, no test, so no key added; kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md):
-- Runewarden Dual Cutting `dwcattack` (dwc_runie/006), Runewarden SnB `snbsoftlock`/`snblimblock` (026_SNB, own
-- aliases in aliases/.../snb), Dragon `ragedragon` (rageblade/002, deleted 2026-12-18).
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local fileOk, fileErr = pcall(function()
local SCRIPTS = "src_new/scripts/levi_ataxia/levi/levi_scripts"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"

local EXEMPT = {
  ["ataxia.bars.dispatch"] = "the vital bars (build_windows/016), not a fight round",
  ["ataxia.armour.dispatch"] = "paragon armour swaps (gear_system/002), not a fight round",
  ["depthswalkerGroup.dispatch"] = "group round, on sr",
  ["psionGroup.dispatch"] = "group round, on sr",
  ["shikudoLock.dispatch"] = "group lock round, on sr",
  ["shikudoDmg.dispatch"] = "group damage round, on sr",
  ["tekura.dispatch.run"] = "Monk Tekura four-limb round, on xx; zz runs tekura6.dispatch.run",
}

local function slurp(p)
  local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s
end
local function aliasText(file)
  local s = assert(slurp(AL .. file):match("%]%]%-%-\r?\n(.*)$"), "no header: " .. file)
  return s
end
local function aliasBody(file)
  return assert(loadstring(aliasText(file), "=" .. file))
end
-- `name(` called in code, not inside a longer name, comments stripped.
local function calls(code, name)
  code = "\n" .. code:gsub("%-%-[^\n]*", "")
  local i = 1
  while true do
    local s, e = code:find(name .. "(", i, true)
    if not s then return false end
    if not code:sub(s - 1, s - 1):match("[%w_%.]") then return true end
    i = e + 1
  end
end

local function discover()
  local h = io.popen('find ' .. SCRIPTS .. ' -name "*.lua" 2>/dev/null || dir /b /s src_new\\scripts\\levi_ataxia\\levi\\levi_scripts\\*.lua 2>nul')
  local found, files = {}, 0
  for path in h:lines() do
    path = path:gsub("\r$", "")
    if path:match("%.lua$") then
      files = files + 1
      for name in slurp(path):gmatch("\nfunction ([%w_%.]+)%(") do
        if name:match("%.dispatch$") or name:match("%.dispatch%.run$") or name:match("%.dispatchOne$") then
          found[#found + 1] = name
        end
      end
    end
  end
  h:close()
  table.sort(found)
  return found, files
end

describe("zz gate: every solo PvP dispatch has a branch", function()
  -- Break-back: remove the Bard or the Pariah branch from 152_First_Attack and that name is listed here.
  it("each discovered dispatch is called by zz or exempt with a reason", function()
    local found, files = discover()
    expect(files > 50).toBeTrue() -- the listing worked (a dead listing would pass vacuously)
    expect(#found > 10).toBeTrue()
    local zz = aliasText("152_First_Attack_(All_Classes).lua")
    local missing = {}
    for _, name in ipairs(found) do
      if not EXEMPT[name] and not calls(zz, name) then missing[#missing + 1] = name end
    end
    expect(table.concat(missing, ", ")).toBe("")
  end)
  -- An exemption whose function is gone hides nothing; it must be removed.
  it("every exemption still names a discovered function", function()
    local found = discover()
    local set = {}
    for _, n in ipairs(found) do set[n] = true end
    for name in pairs(EXEMPT) do expect(name .. " " .. tostring(set[name] == true)).toBe(name .. " true") end
  end)
end)

describe("zz and xx route the Bard and the Pariah", function()
  local called, routed
  local function world(class)
    called, routed = {}, {}
    target = "Salisa"
    gmcp = { Char = { Status = { class = class } } }
    ataxia = { vitals = {} }
    ataxia_pvpPress, ataxia_pvpEnd = function() end, function() end
    ataxia_pvpRoute = function(name) routed[#routed + 1] = name end
    bard = {
      dispatchOne = function() called[#called + 1] = "bard.dispatchOne" end,
      dispatchTwo = function() called[#called + 1] = "bard.dispatchTwo" end,
    }
    pariah = { dispatch = function() called[#called + 1] = "pariah.dispatch" end }
  end
  -- Break-back: drop the Bard branch of zz.
  it("zz as Bard -> bard.dispatchOne, routed", function()
    world("Bard"); aliasBody("152_First_Attack_(All_Classes).lua")()
    expect(table.concat(called, ",")).toBe("bard.dispatchOne")
    expect(table.concat(routed, ",")).toBe("bard.dispatchOne")
  end)
  -- Break-back: drop the Bard branch of xx.
  it("xx as Bard -> bard.dispatchTwo, routed", function()
    world("Bard"); aliasBody("155_Second_Attack_(All_Classes).lua")()
    expect(table.concat(called, ",")).toBe("bard.dispatchTwo")
    expect(table.concat(routed, ",")).toBe("bard.dispatchTwo")
  end)
  -- Break-back: drop the Pariah branch of zz.
  it("zz as Pariah -> pariah.dispatch, routed", function()
    world("Pariah"); aliasBody("152_First_Attack_(All_Classes).lua")()
    expect(table.concat(called, ",")).toBe("pariah.dispatch")
    expect(table.concat(routed, ",")).toBe("pariah.dispatch")
  end)
  -- Break-back: drop the no-target guard (the Bard round threw on lb[nil]).
  it("zz and xx with no target send nothing and say why", function()
    local said = {}
    world("Bard"); target = nil
    leviEcho = function(_, text) said[#said + 1] = text end
    aliasBody("152_First_Attack_(All_Classes).lua")()
    world("Bard"); target = ""
    leviEcho = function(_, text) said[#said + 1] = text end
    aliasBody("155_Second_Attack_(All_Classes).lua")()
    expect(#called).toBe(0)
    expect(#said).toBe(2)
    expect(said[1]:find("no target", 1, true) ~= nil).toBeTrue()
  end)
  -- Break-back: an unconditional branch also fires for another class.
  it("zz as Druid calls neither", function()
    world("Druid"); aliasBody("152_First_Attack_(All_Classes).lua")()
    expect(#called).toBe(0)
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
if not fileOk then error("test_zz_class_routes.lua stopped early: " .. tostring(fileErr)) end
