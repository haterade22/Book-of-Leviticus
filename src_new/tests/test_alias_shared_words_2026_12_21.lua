-- test_alias_shared_words_2026_12_21.lua -- two aliases with one word: Mudlet runs both, so one press must act once.
-- The real alias bodies and the real ataxia_isClass (misc_scripts/002). Every global is restored.

require("mock_mudlet")
local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"

local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local did = {}

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function alias(file)
  local src = read(A .. file)
  return { regex = src:match("\nregex: ([^\r\n]+)"), run = assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$"), "=" .. file)) }
end

dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/002_System_Class_Functions.lua")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/038_Own_Items.lua")

local function press(a, b, cls, name)
  did = {}
  gmcp = { Char = { Status = { class = cls, name = name } } }
  ataxiaBasher = { jabBash = true }
  ataxiaEcho, ataxia_saveSettings = function() end, function() end
  ataxiaTemp = { class = cls }
  target = "Someone"
  send = function(c) did[#did + 1] = c end
  expandAlias = function(c) did[#did + 1] = c end
  apostate_lock = function() did[#did + 1] = "apostate_lock" end
  ataxia_nextPropagation = function() did[#did + 1] = "propagate" end
  tprio = { list = { "a" }, previous = function() did[#did + 1] = "previous" end }
  alias(a).run()
  alias(b).run()
  return table.concat(did, "|")
end

describe("one word, two aliases: one press acts once", function()
  it("gr: Psion upheaval, Infernal and Apostate gravehands", function()
    local u, g = "emulation/002_Upheaval.lua", "oppression/001_Gravehands.lua"
    expect(press(u, g, "Psion")).toBe("enact upheaval")
    expect(press(u, g, "Infernal")).toBe("summon infestation;tyranny")
    expect(press(u, g, "Apostate")).toBe("summon hands of the grave")
    expect(press(u, g, "Red Dragon")).toBe("")
  end)

  it("cath: Psion excise, Apostate lock", function()
    local p, a = "psionics/006_Catheris.lua", "apostate/011_cath.lua"
    expect(press(p, a, "Psion")).toBe("queue addclear free psi excise Someone")
    expect(press(p, a, "Apostate")).toBe("apostate_lock")
  end)

  it("prop: Runewarden totem, Sylvan propagations", function()
    local r, s = "134_PROP.lua", "sylvan_things/003_Do_Propagations.lua"
    expect(press(r, s, "Runewarden")).toBe("cq all;dismount;wield totem;stand totem")
    expect(press(r, s, "Sylvan")).toBe("propagate")
  end)

  it("gu: the dragon's gut, else the egg", function()
    local d, e = "043_GUT.lua", "egghunt/001_GET_EGG.lua"
    expect(press(d, e, "Blue Dragon", "Leviticus")).toBe("kconfig bashing attackcommand stand/wield shield/gut &tar")
    expect(press(d, e, "Blue Dragon", "Somebody")).toBe(""); expect(ataxiaBasher.jabBash).toBeFalse() -- the basher's own setting
    expect(press(d, e, "Bard")).toBe("queue addclear free get tumtum")
  end)

  it("tb is the brazier and nothing else; the previous target is tprev", function()
    expect(alias("024_BRAZIER.lua").regex).toBe("^tb$")
    expect(alias("targetting/006_Target_Previous.lua").regex).toBe("^tprev$")
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
