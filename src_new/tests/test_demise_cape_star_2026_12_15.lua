-- 014, 021, 023 (2026-12-15): Star of Winter above all, Death's Demise against the cape that we can expect, Gravedigger after a death.
-- The maintainer: "I think picking Death's Demise and not getting echos is hurting us in longer wades"; "once you die in the later
-- wades, it is almost impossible to build up your cape which is why people choose death demise"; "Star of Winter is an incredible
-- boon because it gives us new ways to be defensive and stay alive and gain a life if we die". The screens are recorded ones (wades 3, 99,
-- 127, 199 and 209); the numbers: kb/items/talisman-deathcape.md, "Against Death's Demise".
require("mock_mudlet")
local saved = {}
local function set(name, value) saved[name] = { _G[name] }; _G[name] = value end
local clock = 5000
set("getEpoch", function() return clock end)
set("ataxia", { settings = {}, mnemosyne = {} })
set("ataxiaTemp", {})
set("ataxiaBasher", { inMnemosyne = true })
set("ataxiaCape", nil)
set("mnemDeathsDemise", false)
set("gmcp", { Char = { Status = { class = "Runewarden" }, Vitals = { hp = "9000", maxhp = "9374" } } })
set("ataxiaWades", { insights = function() return {} end, offence = function() return nil, 0 end })
set("ataxia_bracers", function() return true end)
set("tempTimer", function() return 1 end)
set("killTimer", function() return true end)
for _, g in ipairs({ "ataxia_rebornCuring", "ataxia_deathSignal", "ataxia_deathWasHeld", "ataxia_deathSaved", "ataxia_deathConfirmed",
                     "ataxia_curingOffWatch", "ataxia_curingOffSeen" }) do set(g, _G[g]) end
local before = {}
for k, v in pairs(_G) do before[k] = v end
local dir = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "010_Boon_Seed.lua", "004_Parsers.lua", "007_History.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua",
                     "021_Death_Cape.lua", "023_After_Death.lua" }) do
  dofile(dir .. f)
end
dofile("src_new/scripts/levi_ataxia/levi/ataxia/genrunning/001_Bashing_API.lua")
local M, C, W = ataxia.mnemosyne, ataxiaCape, ataxia.mnemosyne.BOON_WEIGHTS
M.history = { run = 280, boonLibrary = M.BOON_SEED }
M._heldBoons = function() return {} end
M._historySaveSoon = function() end
local CAT = { ["Death's Demise"] = "Defence", Gravedigger = "Defence", ["Star of Winter"] = "Defence", ["Resilience of Lessers"] = "Defence" }
M.boonInfo = function(n)
  local s = M.BOON_SEED[n]
  return s and { description = s.description, rarity = s.rarity, category = CAT[n] } or nil
end
local function ctx(held, cape, ripple)
  return { class = "Runewarden", held = held or {}, immune = {}, cats = {}, resists = {}, ripple = ripple or 12, hp = 95, cape = cape }
end
local function best(list, c, bands) return (M.recommendOf(M.rankOffer(list, c, W, bands))).name end
local function row(list, c, bands, name)
  for _, r in ipairs(M.rankOffer(list, c, W, bands)) do if r.name == name then return r end end
end
local function both(f) f(true); f(false) end

local W127 = { "Physical Mastery", "Antidexterous", "Death's Demise", "Restoration", "Star of Winter", "Electric Mastery", "Tantrum" }
local W209 = { "Strength of Lessers", "Resilience of Lessers", "Death's Demise", "Restoration", "Power Up" }
local W3 = { "Corrupted Breath", "Death's Demise", "Gravedigger", "Restoration" }
local W99 = { "Death's Demise", "Corrupted Mind", "Gravedigger", "Restoration", "Power Up" }
local W199 = { "Hammer and Nail", "Corrupted Cold", "Gravedigger", "Elixir Addict", "Providence", "Restoration" }

describe("Star of Winter is the top pick of every screen", function()
  it("above the first Death's Demise (wade 127, ripple 22), in both orders, with and without a cape", function()
    both(function(bands)
      expect(best(W127, ctx(), bands)).toBe("Star of Winter")
      expect(best(W127, ctx({}, { stack = 3, deaths = 2 }, 14), bands)).toBe("Star of Winter")
    end)
  end)
  it("above an echo of Death's Demise, and the echo is next", function()
    both(function(bands)
      local ranked = M.rankOffer({ "Unhurried", "(ECHO) Death's Demise", "Star of Winter", "Resilience of Lessers" },
        ctx({ ["Death's Demise"] = true }), W, bands)
      expect(ranked[1].name).toBe("Star of Winter")
      expect(ranked[2].name).toBe("Death's Demise")
    end)
  end)
  it("above Gravedigger", function()
    both(function(bands) expect(best({ "Gravedigger", "Star of Winter", "Restoration" }, ctx(), bands)).toBe("Star of Winter") end)
  end)
  it("not by its name when its text changed: no life, or a permanent cost (Season 3)", function()
    local info = M.boonInfo
    local function with(text, f)
      M.boonInfo = function(n) if n == "Star of Winter" then return { description = text, rarity = "legendary", category = "Defence" } end return info(n) end
      local ok, err = pcall(f)
      M.boonInfo = info
      if not ok then error(err, 0) end
    end
    with("Entering a new ripple restores 5% of your mana.", function()
      both(function(bands) expect(best(W127, ctx(), bands)).toBe("Death's Demise") end)
    end)
    with("Entering a new ripple grants you 1 additional life, but you are permanently afflicted with stuttering.", function()
      expect(M.harmOf(M.scoreBoon("Star of Winter", ctx(), W)) ~= nil).toBeTrue() -- the cost is read
      both(function(bands) expect(best(W127, ctx(), bands)).toBe("Death's Demise") end)
    end)
  end)
end)

describe("Death's Demise stays on top, and the screen says why", function()
  it("wade 209's screen before ripple 15: a full cape and no death", function()
    local c = ctx({}, { stack = 48, deaths = 0 }, 14)
    both(function(bands) expect(best(W209, c, bands)).toBe("Death's Demise") end)
    expect(M.anchorLine(row(W209, c, true, "Death's Demise"), c)).toBe(
      "Death's Demise: +33% for good. Your cape: +48%, 0 after a death. A 2nd copy is offered in 52% of wades from here.")
  end)
  it("after a death it names the kills that the cape needs", function()
    local c = ctx({}, { stack = 7, deaths = 1 }, 14)
    both(function(bands) expect(best(W209, c, bands)).toBe("Death's Demise") end)
    expect(M.anchorLine(row(W209, c, true, "Death's Demise"), c)).toBe(
      "You died once: your cape (+7%) needs 27 kills to pass +33%; recorded wades had 30 left. Death's Demise gives it now.")
    c = ctx({}, { stack = 45, deaths = 2 }, 14)
    expect(M.anchorLine(row(W209, c, true, "Death's Demise"), c)).toBe(
      "Death's Demise: +33% for good. You died 2 times: your cape is back at +45%, and the next death empties it.")
  end)
  it("the gain is the number of the boon's own text, not a constant", function()
    local list = { { name = "Death's Demise", description = "Your health is increased to 140% of its normal maximum, but you can no longer benefit." }, "Restoration" }
    local c = ctx({}, { stack = 10, deaths = 1 }, 14)
    local line = M.anchorLine(row(list, c, true, "Death's Demise"), c)
    expect(line:find("needs 31 kills to pass +40%", 1, true) ~= nil).toBeTrue()
  end)
  -- v4.7.784, the maintainer 2026-12-21: "Death's Demise needs to be taken before ripple 15 or else it isn't good for us".
  it("the first copy from ripple 15 on is no top pick: a defence boon is above it; ripple 14 and an echo keep the top", function()
    both(function(bands)
      expect(best(W209, ctx({}, nil, 14), bands)).toBe("Death's Demise")
      expect(best(W209, ctx({}, nil, 15), bands)).toBe("Resilience of Lessers")
      expect(best({ "(ECHO) Death's Demise", "Resilience of Lessers" }, ctx({ ["Death's Demise"] = true }, nil, 40), bands)).toBe("Death's Demise")
    end)
    -- "(ECHO)" is the game's own word that we hold it, also when our record missed the claim.
    both(function(bands) expect(best({ "(ECHO) Death's Demise", "Resilience of Lessers" }, ctx({}, nil, 20), bands)).toBe("Death's Demise") end)
    local c = ctx({}, { stack = 0, deaths = 1 }, 15)
    local r = row(W209, c, true, "Death's Demise")
    expect((select(1, M.bandOf(r, c, W)))).toBe(1)
    expect(M.anchorLine(r, c)).toBeNil()
    local said = false
    for _, p in ipairs(r.parts) do if tostring(p.why):find("only before ripple 15", 1, true) then said = true end end
    expect(said).toBeTrue()
  end)
  it("no cape: the same order and no line about a cape", function()
    local c = ctx()
    both(function(bands) expect(best(W209, c, bands)).toBe("Death's Demise") end)
    expect(M.anchorLine(row(W209, c, true, "Death's Demise"), c)).toBeNil()
  end)
  it("an echo of a held one is above everything but Star of Winter, whatever the state", function()
    both(function(bands)
      expect(best({ "Unhurried", "(ECHO) Death's Demise", "Resilience of Lessers" }, ctx({ ["Death's Demise"] = true }, nil, 45), bands)).toBe("Death's Demise")
    end)
  end)
  it("the chance of a second copy falls with the ripples left", function()
    expect(M.echoChance(2)).toBe(65)
    expect(M.echoChance(17)).toBe(46)
    expect(M.echoChance(50)).toBe(14)
    expect(M.echoChance(0)).toBeNil()
    expect(M.echoChance(nil)).toBeNil()
  end)
end)

-- The maintainer, 2026-12-22: "gravedigger is amazing at all levels".
describe("Gravedigger is a top pick at every ripple", function()
  it("an empty cape after a death changes neither its band nor its points", function()
    local fresh = M.scoreBoon("Gravedigger", ctx({}, { stack = 0, deaths = 0 }, 5), W).score
    for _, ripple in ipairs({ 1, 14, 29, 60, 100 }) do
      for _, cape in ipairs({ { stack = 0, deaths = 1 }, { stack = 5, deaths = 3 }, { stack = 21, deaths = 1 }, { stack = 50, deaths = 0 } }) do
        local c = ctx({}, cape, ripple)
        local r = M.scoreBoon("Gravedigger", c, W)
        expect(r.topTier).toBe(true)
        expect(r.tooLate).toBeNil()
        expect(r.score).toBe(fresh)
        expect((select(1, M.bandOf(r, c, W)))).toBe(5)
        both(function(bands) expect(best(W199, c, bands)).toBe("Gravedigger") end)
      end
    end
  end)
  it("from ripple 15 on it is above a first Death's Demise, also after a death (wades 3 and 99)", function()
    local c = ctx({}, { stack = 5, deaths = 1 }, 29)
    both(function(bands)
      expect(best(W99, c, bands)).toBe("Gravedigger")
      expect(best(W3, c, bands)).toBe("Gravedigger")
    end)
    expect(M.anchorLine(row(W99, c, true, "Gravedigger"), c)).toBe(
      "Gravedigger: your cape (+5%) passes +50% after 46 more kills, up to +100%, and a death no longer empties it.")
  end)
  it("beside a held Death's Demise it stays dead", function()
    local c = ctx({ ["Death's Demise"] = true }, nil, 29)
    expect((select(1, M.bandOf(M.scoreBoon("Gravedigger", c, W), c, W)))).toBe(0)
  end)
end)

describe("the cape and our deaths, for the advisor (021, 023)", function()
  local function kill(maxhp) gmcp.Char.Vitals.maxhp = tostring(maxhp); C.onVitals(); clock = clock + 2; C.onKill() end
  it("no cape kill this session: no outlook", function()
    ataxiaTemp = {}
    expect(C.outlook()).toBeNil()
    expect(M._advisorContext().cape).toBeNil()
  end)
  it("the stack, then a death: 0, and one death counted for its repeated signals", function()
    ataxiaTemp, M.history.deaths = {}, nil
    gmcp.Char.Vitals.maxhp = "10000"; C.onVitals()
    for i = 1, 12 do kill(10000 + i * 100) end
    expect(M._advisorContext().cape.stack).toBe(12)
    expect(M._advisorContext().cape.deaths).toBe(0)
    C.onDeath()
    for _ = 1, 3 do ataxia_rebornCuring(clock) end
    local o = M._advisorContext().cape
    expect(o.stack).toBe(0)
    expect(o.deaths).toBe(1)
    clock = clock + 60
    ataxia_rebornCuring(clock)
    expect(C.deaths()).toBe(2)
  end)
  -- Review 2026-12-15: after a restart in mid climb the first reading is taken as the standard, and the stack read +2 for +43.
  it("a standard that may hold an old stack gives no outlook; a death makes the next standard sure", function()
    ataxiaTemp, M.history.deaths = {}, { run = M.history.run, n = 1 }
    gmcp.Char.Vitals.maxhp = "14000"; C.onVitals()
    for i = 1, 3 do kill(14000 + i * 100) end
    expect(C.outlook()).toBeNil()
    both(function(bands) expect(best(W99, ctx({}, C.outlook(), 29), bands)).toBe("Gravedigger") end) -- the old order
    C.onDeath()
    gmcp.Char.Vitals.maxhp = "10000"; C.onVitals()
    for i = 1, 4 do kill(10000 + i * 100) end
    expect(C.outlook().stack).toBe(4)
  end)
  it("a held Gravedigger is neither too late nor explained again", function()
    local c = ctx({ Gravedigger = true }, { stack = 5, deaths = 1 }, 29)
    local r = M.scoreBoon("(ECHO) Gravedigger", c, W)
    expect(r.tooLate).toBeNil()
    expect(M.anchorLine(r, c)).toBeNil()
  end)
  -- The real death path: genrunning/001, with and without the hold for Wrath and Righteousness.
  it("ataxiaBasher_onDeath counts a death once, three signals or a held one, and saves it", function()
    local saves, saveSoon = 0, M._historySaveSoon
    M._historySaveSoon = function() saves = saves + 1 end
    ataxiaTemp, M.history.deaths = {}, nil
    ataxiaBasher.enabled = false
    gmcp.Room = { Info = { num = 100 } }
    clock = clock + 1000
    for _ = 1, 3 do ataxiaBasher_onDeath() end
    expect(C.deaths()).toBe(1)
    expect(saves).toBe(1)
    local late
    M.swarm = { deathHold = function(_, f) late = f return true end }
    clock = clock + 300
    ataxiaTemp.rebornFrom, gmcp.Room.Info.num = nil, 200
    ataxiaBasher_onDeath()
    expect(C.deaths()).toBe(1) -- held: not yet a death
    clock = clock + 1.5
    late()
    expect(C.deaths()).toBe(2)
    M.swarm, M._historySaveSoon = nil, saveSoon
  end)
  it("a new climb starts at no death; the count needs the tower", function()
    M.history.run = 281
    expect(C.deaths()).toBe(0)
    expect(C.countDeath()).toBe(1) -- not the third
    M.history.deaths = nil
    ataxiaBasher.inMnemosyne = false
    ataxiaTemp = {}
    ataxia_rebornCuring(clock + 500)
    expect(C.deaths()).toBe(0)
    ataxiaBasher.inMnemosyne = true
  end)
  it("the confirmed end of the climb forgets its deaths, a pause does not", function()
    M.history.deaths = { run = M.history.run, n = 2 }
    C.onRunEdge("the run paused", 0)
    expect(C.deaths()).toBe(2)
    C.onRunEdge("the run ended", 2.5)
    expect(C.deaths()).toBe(0)
  end)
  it("with Death's Demise held there is no cape to compare", function()
    ataxiaTemp = { cape = { count = 10, ring = {}, lastKill = clock } }
    mnemDeathsDemise = true
    expect(C.outlook()).toBeNil()
    mnemDeathsDemise = false
  end)
end)

it("the offer screen prints the line, and the margin names the life", function()
  local out, echo = {}, M.echo
  M.echo = function(t) out[#out + 1] = (tostring(t):gsub("<[%w_:, ]+>", "")) end
  mnemDeathsDemise = false
  ataxiaTemp = { cape = { count = 48, ring = {}, lastKill = clock, maxhp = 14800, standard = 10000 } }
  M.run, ataxia.settings.mnemBandRank = { active = true, ripple = 14, lastOffered = W209 }, false
  local ok, err = pcall(function()
    M.offerSummary(W209)
    local text = table.concat(out, "\n")
    expect(text:find("Your cape: +48%, 0 after a death. A 2nd copy is offered in 52% of wades from here.", 1, true) ~= nil).toBeTrue()
    out = {}
    M.offerSummary(W127)
    text = table.concat(out, "\n")
    expect(text:find("RECOMMEND Star of Winter", 1, true) ~= nil).toBeTrue()
    expect(text:find("as +3 lives, above every other kind", 1, true) ~= nil).toBeTrue()
  end)
  M.echo, ataxia.settings.mnemBandRank = echo, nil
  if not ok then error(err, 0) end
end)

it("every line fits the screen (118 columns and the tag)", function()
  for _, held in ipairs({ {}, { ["Star of Winter"] = true } }) do
    for _, cape in ipairs({ { stack = 50, deaths = 0 }, { stack = 12, deaths = 3 }, { stack = 49, deaths = 3 } }) do
      for _, n in ipairs({ "Death's Demise", "Gravedigger", "Star of Winter" }) do
        local c = ctx(held, cape, 2)
        local text = M.anchorLine(M.scoreBoon(n, c, W), c)
        if text then expect(#text <= 124).toBeTrue() end
      end
    end
  end
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
for name, v in pairs(saved) do _G[name] = v[1] end
