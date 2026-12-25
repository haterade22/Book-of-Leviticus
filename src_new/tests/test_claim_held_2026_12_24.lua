--- test_claim_held_2026_12_24.lua -- a boon that would lock or kill us is not claimed by hand at the first try (v4.7.859).
---
--- Census of the deaths below ripple 50 (2026-12-24, OURS): Meathead was claimed by hand on 2026-12-10 14:07:45 against the advice, and both lives of
--- 15:49 and 17:36 ended with an equilibrium that its permanent confusion had locked.
---
--- Real code here: mnemosyne/001-004, 007, 010, 011, 014, 015 and the real BOON CLAIM alias (002).

local mock = require("mock_mudlet")
local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/mnemosyne/002_Boon_Claim.lua"

local SAVED = {}
local function setGlobal(name, value)
  if SAVED[name] == nil then SAVED[name] = { v = _G[name] } end
  _G[name] = value
end

local clock, sent, said = 10000, {}, {}
setGlobal("getEpoch", function() return clock end)
setGlobal("send", function(cmd) sent[#sent + 1] = cmd end)
setGlobal("cecho", function(t) said[#said + 1] = tostring(t) end)
setGlobal("decho", function(t) said[#said + 1] = tostring(t) end)
setGlobal("yajl", { to_string = function() return "JSON" end, to_value = function() return {} end })
setGlobal("postHTTP", function() end)
setGlobal("getHTTP", function() end)
setGlobal("ataxia", { settings = { separator = ";", reporting = { enabled = false }, mnemBandRank = false } })
setGlobal("ataxiaBasher", { inMnemosyne = true })
setGlobal("ataxiaTemp", {})
for _, g in ipairs({ "ataxiaWades", "ataxiaStones", "ataxiaCape", "ataxiaAutoPick", "matches", "line" }) do setGlobal(g, nil) end
setGlobal("bashStats", {})
setGlobal("ataxiaEcho", function(t) said[#said + 1] = tostring(t) end)
setGlobal("leviEcho", function(_, t) said[#said + 1] = tostring(t) end)
setGlobal("ataxia_saveSettings", function() end)
setGlobal("ataxia_decision", function() end)
setGlobal("zgui", {})
setGlobal("gmcp", { Char = { Vitals = {}, Status = { class = "Serpent" } } })
local realSave, realLoad = table.save, table.load
table.save, table.load = nil, nil
for _, f in ipairs({ "001_HTTP_Client.lua", "002_Reporter_API.lua", "003_Commands.lua", "004_Parsers.lua", "007_History.lua",
                     "010_Boon_Seed.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua" }) do
  dofile(DIR .. f)
end
local M = ataxia.mnemosyne
M._historySave = function() end

-- The screen of the claim: 2026-12-10 14:07:30, ripple 11 (decisions/2026-12-10): Antimagic Shell was the RECOMMEND, Meathead the last of six.
local SCREEN = { "Antimagic Shell", "Meathead", "Boulder", "Font of Creation", "Iron Throat" }
local function reset(claims)
  clock, sent, said, ataxiaTemp = 10000, {}, {}, {}
  M.history.run, M.history.claims = 300, claims or {}
  M.run = { active = true, ripple = 11, pendingMonsters = {}, lastOffered = SCREEN }
end
local function claim(text)
  matches = { "boon claim " .. text, text }
  dofile(ALIAS)
  matches = nil
end
local function told(text)
  for _, t in ipairs(said) do if t:find(text, 1, true) then return true end end
  return false
end

describe("a claim that the advisor calls a danger asks once", function()
  it("Meathead: the first claim is not sent and says why; the same claim within 10 s goes", function()
    reset()
    claim("Meathead")
    expect(#sent).toBe(0)
    expect(told("NOT CLAIMED YET")).toBeTrue()
    expect(told("equilibrium until death")).toBeTrue()
    clock = clock + 10
    claim("Meathead")
    expect(sent[1]).toBe("boon claim Meathead")
    expect(#sent).toBe(1)
  end)

  it("too late, or another danger in between: it asks again", function()
    reset()
    claim("Meathead"); clock = clock + 10.1; claim("Meathead")
    expect(#sent).toBe(0)
    claim("Boulder"); expect(#sent).toBe(0)
    claim("Meathead"); expect(#sent).toBe(0)
    claim("Meathead"); expect(#sent).toBe(1)
  end)

  it("the number of the row and the beginning of the name are the same claim", function()
    reset()
    claim("2"); expect(#sent).toBe(0)
    claim("meat"); expect(#sent).toBe(1)
  end)

  it("no more walking (Boulder) and mana as life (Font of Creation) ask too", function()
    reset()
    claim("boulder"); claim("font")
    expect(#sent).toBe(0)
  end)

  it("a claim that has no danger goes at once, also one that nobody can place on the screen", function()
    reset()
    claim("Iron Throat"); claim("antimagic"); claim("something else")
    expect(#sent).toBe(3)
    expect(told("NOT CLAIMED YET")).toBeFalse()
  end)

  it("with the immunity held Meathead costs nothing, so nothing is asked", function()
    reset({ { run = 300, ripple = 9, name = "Hyperfixate", rarity = "rare" } })
    claim("Meathead")
    expect(#sent).toBe(1)
  end)

  it("an advisor that fails never holds a claim", function()
    reset()
    local was = M.scoreBoon
    M.scoreBoon = function() error("x") end
    claim("Meathead")
    M.scoreBoon = was
    expect(#sent).toBe(1)
  end)
end)

table.save, table.load = realSave, realLoad
for name, s in pairs(SAVED) do _G[name] = s.v end
