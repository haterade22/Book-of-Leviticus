-- test_font_of_creation_2026_12_22.lua -- v4.7.819: the five boons that the maintainer pasted (kb/raw/live/2026-12-22_divine_boons.txt): the rarity
-- "divine" scores as legendary, Font of Creation is blocked and a shrine that has it gets a warning, and held it makes our mana our life.
-- REAL code: 010, 004, 011, 014, 015 (the advisor), basher/016 (the health the safeties read), misc_scripts/004 and 005.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local sent, said = {}, {}
ataxia = { settings = { sipping = {} }, afflictions = {}, mnemosyne = {}, vitals = {} }
ataxiaTemp, ataxiaBasher, ataxiaWades = {}, { inMnemosyne = true, targetList = {} }, nil
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { maxhp = "27165", maxmp = "11893" } } }
local clock = 5000
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
ataxiaEcho = function(t) said[#said + 1] = t end
ataxia_decision, ataxia_hiddenHp = nil, nil
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() return true end
tempTimer = function() return 1 end
for _, f in ipairs({ "misc_scripts/005_Tower_Boons.lua", "misc_scripts/004_Retardation_Management.lua", "basher/016_Numb_Debt.lua" }) do dofile(SCR .. f) end
for _, f in ipairs({ "010_Boon_Seed", "004_Parsers", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos" }) do dofile(SCR .. "mnemosyne/" .. f .. ".lua") end
for _, f in ipairs({ "basher/001_Bashing_Functions", "basher/002_Class_Bashing", "mnemosyne/008_Explorer", "mnemosyne/009_Swarm_Tactics", "mnemosyne/028_Boon_Pull" }) do
  dofile(SCR .. f .. ".lua")
end
-- The real owner of the sip order and the real trigger 720; the game answers each order at once.
Algedonic = {}
dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
deleteLine = function() end
local T720 = "src_new/triggers/levi_ataxia/for_levi/leviticus/720_Health_Mana_Prio.lua"
ataxia_sendCuringPriority = function(cmd) sent[#sent + 1] = cmd; matches = { cmd, cmd:match("%a+$") }; dofile(T720) end
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
M.history = { boonLibrary = M.BOON_SEED }
M.boonInfo = function(name) return M.BOON_SEED[name] end
M.echo = function(t) said[#said + 1] = t end
M._quiet, M.decho = function() return true end, function() end
ataxia_numbDebt = function() return 0 end
local function ctx(extra)
  local c = { class = "Runewarden", held = {}, immune = {}, cats = {}, resists = {}, permanent = {}, ripple = 31 }
  for k, v in pairs(extra or {}) do c[k] = v end
  return c
end
local function reset(font, hp, mp)
  sent, said = {}, {}
  mnemFontOfCreation = font
  ataxiaTemp, ataxia.fontRaised, ataxia.retardation = {}, nil, false
  ataxia.settings.sipping, ataxia.settings.priohealth, ataxia.settings.sipOurs, ataxia.slowLinesOwed, ataxia.mossRaised = {}, true, nil, nil, nil
  gmcp.Char.Vitals = { hp = hp or 27165, maxhp = 27165, mp = mp or 11893, maxmp = 11893 }
  ataxia.vitals = { hp = hp or 27165, maxhp = 27165, hpp = math.floor((hp or 27165) / 27165 * 100), mp = mp or 11893, maxmp = 11893 }
end
local function joined() local t = table.concat(sent, "|"); sent = {}; return t end

describe("the five boons in the advisor (v4.7.819)", function()
  it("each is in the catalogue with the rarity (Arbiter: the tracker, the paste said legendary) and category", function()
    for name, want in pairs({ ["Pure Harmony"] = "legendary Defence", ["Arbiter of Justice"] = "divine Offence", ["Soulbleed"] = "divine Offence",
      ["Font of Creation"] = "divine Defence", ["Sin Eater"] = "divine Offence" }) do
      local r = M.BOON_SEED[name]
      expect(r.rarity .. " " .. r.category).toBe(want); expect(r.maxEchoes).toBe(0)
    end
  end)
  it("divine counts as legendary: the same points and the same band", function()
    M.history.boonLibrary["Arbiter of Justice"].rarity = "legendary" -- as the paste had it
    local soul, arbiter = M.scoreBoon("Soulbleed", ctx(), W), M.scoreBoon("Arbiter of Justice", ctx(), W)
    M.history.boonLibrary["Arbiter of Justice"].rarity = "divine"
    expect(soul.score).toBe(arbiter.score)
    local b1, i1 = M.bandOf(soul, ctx(), W); local b2, i2 = M.bandOf(arbiter, ctx(), W)
    expect(b1).toBe(4); expect(b2).toBe(4); expect(i1).toBe(i2)
  end)
  it("the tracker's catalogue keeps the word divine", function()
    local _, r = M.pull.row({ name = "Soulbleed", rarity = "Divine" }, {}); expect(r.rarity).toBe("divine")
  end)
  it("Sin Eater: our 0.7 afflictions at an attack, and 10 more for each permanent one", function()
    local function pts(c) for _, p in ipairs(M.scoreBoon("Sin Eater", c, W).parts) do if p.why:find("damage now", 1, true) then return p.pts end end end
    expect(pts(ctx())).toBe(6)                                             -- 7 x 0.8, rounded
    expect(pts(ctx({ permanent = { diminished = "x" } }))).toBe(14)          -- 17 x 0.8
  end)
  it("Font of Creation is blocked and says why, with our two maximums", function()
    local r = M.scoreBoon("Font of Creation", ctx(), W)
    expect(r.blocked ~= nil).toBeTrue(); expect((M.bandOf(r, ctx(), W))).toBe(0)
    expect(table.concat(r.flags, " "):find("11893 maximum mana, 27165 maximum health", 1, true) ~= nil).toBeTrue()
    expect(M.scoreBoon("Pure Harmony", ctx(), W).blocked).toBeNil()
  end)
end)

describe("Font of Creation at a shrine", function()
  it("the preview warns before the sanctify, and only for the boon that is blocked", function()
    reset(false)
    M._shrineWarn({ { name = "Soulbleed" }, { name = "Font of Creation" }, { name = "Sin Eater" } })
    expect(#said).toBe(1); expect(said[1]:find("DO NOT SANCTIFY", 1, true) ~= nil).toBeTrue()
    expect(said[1]:find("Font of Creation", 1, true) ~= nil).toBeTrue()
  end)
  it("a boon that is only useless to us is no reason against the shrine", function()
    reset(false)
    local real = M.scoreBoon
    M.scoreBoon = function() return { blocked = "conflicts with Etherwalk" } end
    M._shrineWarn({ { name = "Soulbleed" } }); expect(#said).toBe(0)
    M.scoreBoon = function() return { blocked = "no more walking", noMove = true } end
    M._shrineWarn({ { name = "Soulbleed" } }); expect(#said).toBe(1)
    M.scoreBoon = real
  end)
  it("a sanctify before the preview was read arms the boon with the preview", function()
    reset(false)
    local real = { M._inRun, M._heldRunOn }
    M._inRun, M._heldRunOn = function() return false end, function() return false end
    local shrine = { god = "Ugrach" }
    ataxiaTemp.mnemShrine = shrine
    M._onShrineSanctified(shrine, "Ugrach"); expect(mnemFontOfCreation).toBe(false)
    M._onShrineBoons({ { name = "Font of Creation", description = M.BOON_SEED["Font of Creation"].description, rarity = "divine" } }, shrine)
    expect(mnemFontOfCreation).toBeTrue()
    M._inRun, M._heldRunOn = real[1], real[2]
  end)
  it("the real preview path calls it, and a sanctify arms the boon at once", function()
    reset(false)
    M.history.claims = nil
    M._learnBoon, M._historySave = nil, nil
    local real = { M._inRun, M._heldRunOn, M.reportBoonsSelected }
    M._inRun, M._heldRunOn = function() return false end, function() return false end
    local shrine = { god = "Ugrach" }
    ataxiaTemp.mnemShrine = shrine
    M._onShrineBoons({ { name = "Font of Creation", description = M.BOON_SEED["Font of Creation"].description, rarity = "divine" } }, shrine, true)
    expect(said[1]:find("DO NOT SANCTIFY", 1, true) ~= nil).toBeTrue(); expect(joined()).toBe("")
    M._onShrineSanctified(shrine, "Ugrach")
    expect(mnemFontOfCreation).toBeTrue()
    expect(joined()).toBe("curing priority mana|curing sipmana 90")
    M._inRun, M._heldRunOn, M.reportBoonsSelected = real[1], real[2], real[3]
  end)
end)

describe("Font of Creation held: our mana is our life", function()
  it("the safeties read the lower share; without the boon, and surely outside, the health", function()
    reset(true, 27165, 2973)                  -- full health, 24% mana
    expect(ataxia_effHpp()).toBe(24); expect(ataxia_effHp()).toBe(6519)
    ataxiaTemp.mnemOutside = true
    expect(ataxia_effHpp()).toBe(100); expect(ataxia_effHp()).toBe(27165)
    reset(false, 27165, 2973); expect(ataxia_effHpp()).toBe(100); expect(ataxia_effHp()).toBe(27165)
  end)
  it("low health still counts, full mana reads full, and unknown stays unknown", function()
    reset(true, 8150, 11893); expect(ataxia_effHpp()).toBe(30); expect(ataxia_effHp()).toBe(8150)
    reset(true); expect(ataxia_effHpp()).toBe(100); expect(ataxia_effHp()).toBe(27165)
    reset(true, 27165, 0); expect(ataxia_effHpp()).toBe(1)
    reset(true); ataxia.vitals.hp, ataxia.vitals.hpp = 0, 0; expect(ataxia_effHpp()).toBe(0); expect(ataxia_effHp()).toBe(0)
    reset(true); ataxia.vitals.mp, gmcp.Char.Vitals.mp = nil, nil; expect(ataxia_effHpp()).toBe(100)
  end)
  it("the server sips mana first from 90%, once, and health first again on the way out", function()
    reset(true); ataxia_fontLines(); expect(joined()).toBe("curing priority mana|curing sipmana 90")
    ataxia_fontLines(); expect(joined()).toBe("")
    ataxiaTemp.mnemOutside, ataxiaBasher.inMnemosyne = true, false; ataxia_mossLines(); ataxiaBasher.inMnemosyne = true
    expect(joined()).toBe("curing priority health|curing sipmana 75"); expect(ataxia.fontRaised).toBeNil()
    ataxia_fontLines(); expect(joined()).toBe("")
  end)
  it("the player's own mana line wins when it is higher, and comes back after", function()
    reset(true); ataxia.settings.sipping = { chosen = { sipmana = 60 } }
    expect(ataxia_sipLine("sipmana")).toBe(90)
    ataxia.settings.sipping.chosen.sipmana = 95; expect(ataxia_sipLine("sipmana")).toBe(95)
    mnemFontOfCreation = false; ataxia.settings.sipping.chosen.sipmana = 60; expect(ataxia_sipLine("sipmana")).toBe(60)
  end)
  it("the order never becomes the player's saved choice; mana first by choice gets no order and stays", function()
    reset(true); ataxia_fontLines(); expect(ataxia.settings.priohealth).toBeTrue(); expect(ataxia.settings.sipOurs).toBeTrue()
    mnemFontOfCreation = false; ataxia_fontLines(); expect(ataxia.settings.priohealth).toBeTrue(); expect(ataxia.settings.sipOurs).toBeNil()
    reset(true); ataxia.settings.priohealth = false; ataxia_fontLines(); expect(joined()).toBe("curing sipmana 90")
    mnemFontOfCreation = false; ataxia_fontLines(); expect(joined()).toBe("curing sipmana 75"); expect(ataxia.settings.priohealth).toBe(false)
  end)
  it("hh gives health back, and after its 60 s a wade line asks for mana again", function()
    reset(true); ataxia_fontLines(); joined()
    Algedonic.sipToggle(); expect(joined()).toBe("curing priority health")
    ataxia_fontLines(); expect(joined()).toBe("")
    clock = clock + 61; ataxia_fontLines(); expect(joined()).toBe("curing priority mana")
  end)
  it("a login outside after a restart takes both back, also when a slow is owed", function()
    for _, owed in ipairs({ false, true }) do
      reset(false); ataxia.fontRaised, ataxia.settings.sipOurs, ataxia.slowLinesOwed = true, true, owed or nil
      ataxiaTemp.mnemOutside, ataxiaBasher.inMnemosyne = true, false
      ataxia_slowLinesAtLogin(); ataxiaBasher.inMnemosyne = true
      local out = joined()
      expect(out:find("curing priority health", 1, true) ~= nil).toBeTrue(); expect(out:find("curing sipmana 75", 1, true) ~= nil).toBeTrue()
      expect(ataxia.fontRaised).toBeNil(); expect(ataxia.settings.sipOurs).toBeNil()
    end
  end)
  it("a slow owns the sip line: only the order goes now", function()
    reset(true); ataxia.retardation = true; ataxia_fontLines(); expect(joined()).toBe("curing priority mana")
  end)
end)

describe("who reads our life, and who reads our health", function()
  it("the escape ladder of the swarm decides on the lower share, from the game's own payload", function()
    local S, seen = M.swarm, nil
    local real = { S._panicGateWhyNot, S._panicHpHit, S._dyingFast }
    S._panicGateWhyNot, S._panicHpHit, S._dyingFast = function() end, function(hp) seen = hp; return false end, function() return false end
    local function ladder(font, hp, mp) reset(font, hp, mp); ataxia.vitals.mp = 11893; S.panicFirst(); return seen end -- our own copy is one prompt old
    expect(ladder(true, 27165, 2973)).toBe(24); expect(ladder(false, 27165, 2973)).toBe(100); expect(ladder(true, 5433, 11893)).toBe(20)
    S._panicGateWhyNot, S._panicHpHit, S._dyingFast = real[1], real[2], real[3]
  end)
  it("a rule that heals health reads no mana: at full health and low mana it is not due", function()
    reset(true, 27165, 594)
    expect(ataxiaBasher_safeHpp()).toBe(4); expect(ataxiaBasher_safeHpp("health")).toBe(100); expect(ataxiaBasher_safeHp("health")).toBe(27165)
    local real = ataxiaBasher_shinNow; ataxiaBasher_shinNow = function() return 100 end
    expect((ataxiaBasher_bmPhoenixDue())).toBe(false); expect(select(2, ataxiaBasher_bmPhoenixDue())).toBe(100)
    ataxiaBasher_shinNow = real
    -- The other heals: the Monk's transmute, the Shaman's regeneration, the Psion's wrath, Hot Springs, Splendour, RESTORE, the uruz rune (wait and fight), the advisor;
    -- and what takes the blows on our health: Bulwark and Soulshield (ataxiaBasher_dyingNow), which bring no mana back.
    for file, n in pairs({ ["basher/002_Class_Bashing"] = 5, ["basher/001_Bashing_Functions"] = 2, ["can(x)/003_Lock_breakers"] = 1,
      ["mnemosyne/024_Boon_Use"] = 3, ["mnemosyne/014_Boon_Advisor"] = 1 }) do
      local f = assert(io.open(SCR .. file .. ".lua", "rb")); local s = f:read("*a"); f:close()
      local _, a = s:gsub('ataxiaBasher_safeHpp?%("health"%)', ""); local _, b = s:gsub('ataxiaBasher_safeHpp, "health"', "")
      expect(file .. " " .. (a + b)).toBe(file .. " " .. n)
    end
  end)
  it("the 90% hold waits for mana too, and lets go when mana stops rising", function()
    reset(true, 27165, 5946); M.map = { current = 7 }
    local real = M._holdEcho; M._holdEcho = function() end
    expect(M._hpHoldWaits(90)).toBe(true); expect(M._hpHoldWaits(90, true)).toBe(false)
    clock = clock + 40; expect(M._hpHoldWaits(90)).toBe(false)
    reset(false, 27165, 5946); expect(M._hpHoldWaits(90)).toBe(false)
    reset(true, 13582, 11893); expect(M._hpHoldWaits(90)).toBe(true)
    M._holdEcho = real
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
